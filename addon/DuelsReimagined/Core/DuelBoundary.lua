local _,ns=...
-- Read-only estimate for one observed standard duel. No packets or saved positions.
local B={};ns.DuelBoundary=B
local pi=math.pi
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,s=pcall(issecretvalue,v);if not ok or s then return nil end
    end
    return v
end
local function Num(v)
    v=Plain(v)
    if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...);if ok then return Plain(v) end
end
local function Flag(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v)
        if not good or secret then return nil end
    end
    return v==true
end
local function Position(unit)
    if type(UnitPosition)~="function" then return end
    local ok,n,w,_,map=pcall(UnitPosition,unit)
    if not ok then return end
    n,w,map=Num(n),Num(w),Num(map)
    if n and w and map then return n,w,map end
end
local function Bearing(w,n)
    if math.atan2 then return math.atan2(w,n) end
    if n>0 then return math.atan(w/n) end
    if n<0 then return math.atan(w/n)+(w>=0 and pi or -pi) end
    return w>=0 and pi/2 or -pi/2
end
function B.Wrap(a)return (a+pi)%(2*pi)-pi end
function B.Project(n,w,facing)
    local c,s=math.cos(facing or 0),math.sin(facing or 0)
    return -(w*c-n*s),n*c+w*s
end
local function Build(api)
    local D={}
    local cycle,center,radius,observed,outside,stage
    local sample={}
    function D.Stop()
        cycle,center,radius,observed,outside,stage=nil,nil,nil,nil,nil,nil
        for k in pairs(sample) do sample[k]=nil end
    end
    function D.Begin(id,peer)
        D.Stop();cycle=id;radius=80
        local n,w,map=api.position("player")
        if not n then return end
        local unit=peer and api.match(peer)
        local on,ow,om
        if unit then on,ow,om=api.position(unit) end
        -- Matched nearby peer midpoint if the client exposes it; own
        -- start otherwise. Neither is an authoritative flag coordinate.
        if on and om==map and (on-n)^2+(ow-w)^2<=30^2 then
            n,w=(n+on)/2,(w+ow)/2
        end
        center={n=n,w=w,map=map}
    end
    function D.Sample()
        if not cycle then return nil end
        sample.cycle=cycle;sample.radius=radius;sample.outside=outside==true
        sample.distance,sample.angle,sample.north,sample.west,sample.facing=nil,nil,nil,nil,nil
        sample.stage=outside and "outside" or "unavailable"
        if center then
            local n,w,map=api.position("player")
            if n and map~=center.map then center=nil end
            if center and n and map==center.map then
                local dn,dw=center.n-n,center.w-w
                local d=math.sqrt(dn*dn+dw*dw)
                local facing=api.facing()
                sample.distance=d;sample.north=dn;sample.west=dw;sample.facing=facing
                if facing and d>=1 then sample.angle=B.Wrap(Bearing(dw,dn)-facing) end
                if d>=radius*.80 or stage=="near" and d>=radius*.73 then stage="near" else stage="inside" end
                sample.stage=outside and "outside" or stage
            end
        end
        return sample
    end
    function D.Cross(out)
        if not cycle or (outside==true)==out then return false end
        outside=out
        local s=D.Sample()
        local d=s and s.distance
        -- A crossing provides a new radius estimate relative to our
        -- approximate center. No persistent or exact calibration claim.
        if d and d>=35 and d<=120 then
            radius=observed and (radius*.75+d*.25) or d;observed=true
        end
        return true
    end
    function D.Active()return cycle end
    return D
end
B.NewModel=Build
local units={"target","focus","mouseover"}
local function Match(guid)
    if type(guid)~="string" or not ns.Group or not ns.Group.ReadPlayerIdentity then return end
    for _,unit in ipairs(units) do
        local p=ns.Group.ReadPlayerIdentity(unit)
        if p and p.guid==guid then return unit end
    end
end
local live=Build({position=Position,match=Match,facing=function()return Num(Call(GetPlayerFacing))end})
local frame=CreateFrame("Frame")
local presenter,seen,previewTime,elapsed,lastSound
local function Simulated() return ns.CompetitivePreview and ns.CompetitivePreview.IsActive() end
local function Enabled() return ns.Client.IsSupported() and ns.Settings.Get("boundaryEnabled")==true end
local function Any()
    return ns.Settings.Get("boundaryShowCompass") or ns.Settings.Get("boundaryMinimap")
        or ns.Settings.Get("boundaryVignette") or ns.Settings.Get("boundarySound")
end
local function Outdoor()return Flag(IsInInstance)==false end
local function Paint(s)if presenter then presenter(s) end end
local function Halt()
    if live.Active() or previewTime then
        if ns.CountdownAudio then ns.CountdownAudio.Stop("boundary") end
    end
    live.Stop();previewTime=nil;elapsed=0
    frame:SetScript("OnUpdate",nil);frame:UnregisterAllEvents()
    Paint(nil)
end
local function PaintPreview()
    local t=previewTime%15
    Paint({preview=true,stage=t>=10 and "outside" or t>=6 and "near" or "inside",
        radius=80,distance=20+60*math.min(1,t/11),angle=t*.4})
end
local function Tick(_,dt)
    if not Enabled() or not Any() or Simulated() then Halt();return end
    elapsed=(elapsed or 0)+dt
    if previewTime then
        previewTime=previewTime+dt
        if previewTime>=30 then Halt();return end
    end
    if elapsed<.05 then return end
    elapsed=0
    if previewTime then
        PaintPreview()
    elseif live.Active() then
        if not Outdoor() then Halt();return end
        Paint(live.Sample())
    else Halt() end
end
local function StartDriver(preview)
    elapsed=0
    pcall(frame.RegisterEvent,frame,"PLAYER_ENTERING_WORLD")
    if preview then pcall(frame.RegisterEvent,frame,"PLAYER_REGEN_DISABLED")
    else
        pcall(frame.RegisterEvent,frame,"DUEL_INBOUNDS")
        pcall(frame.RegisterEvent,frame,"DUEL_OUTOFBOUNDS")
    end
    frame:SetScript("OnUpdate",Tick)
end
local function Receive(s)
    if s.scope~="LOCAL" then return end
    local a=s.state=="accepted" and s.active
    if not a or a.kind~="standard" then
        if live.Active() or previewTime and s.state~="idle" then Halt() end
        if not s.active then seen=nil end
        return
    end
    if seen==a.id then return end
    seen=a.id;Halt()
    if not Enabled() or not Any() or Simulated() or not Outdoor() then return end
    live.Begin(a.id,a.opponent and a.opponent.guid)
    StartDriver(false);Paint(live.Sample())
end
frame:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_DISABLED" then Halt();return end
    if not live.Active() or not Enabled() or Simulated() or not Outdoor() then Halt();return end
    if event=="DUEL_OUTOFBOUNDS" then
        if live.Cross(true) and ns.Settings.Get("boundarySound") then
            local now=Num(Call(GetTime))
            if now and (not lastSound or now-lastSound>=3) then
                lastSound=now
                if ns.CountdownAudio then ns.CountdownAudio.PlayBoundary() end
            end
        end
    elseif event=="DUEL_INBOUNDS" then live.Cross(false) end
    Paint(live.Sample())
end)
function B.SetPresenter(fn) presenter=fn end
function B.Refresh()
    if not Enabled() or not Any() or Simulated() then Halt()
    elseif live.Active() then Paint(live.Sample())
    elseif previewTime then PaintPreview()
    else Paint(nil) end
end
function B.TogglePreview()
    if previewTime then Halt();return true end
    local s=ns.DuelDetection.GetSnapshot()
    if not Enabled() or not Any() then return false,"Enable Boundary Assistant first." end
    if s.state~="idle" or s.active or s.challenge or Simulated() or Flag(InCombatLockdown)~=false then
        return false,"Finish your duel or combat first."
    end
    -- Sample only: map geometry is supplied by the UI, never player position.
    Halt();previewTime=0;StartDriver(true);PaintPreview();return true
end
function B.IsPreviewing() return previewTime~=nil end
function B.ExtendPreview()
    if previewTime then previewTime=previewTime%15 end
end
function B.PreviewSound()
    local s=ns.DuelDetection.GetSnapshot()
    if not Enabled() or not ns.Settings.Get("boundarySound") then return false,"Enable boundary warning sound first." end
    if s.state~="idle" or s.active or s.challenge or Simulated() or Flag(InCombatLockdown)~=false then
        return false,"Finish your duel or combat first."
    end
    if ns.CountdownAudio and ns.CountdownAudio.PlayBoundary() then return true end
    return false,"Sound unavailable or another cue is playing."
end
function B.GetDiagnosticResources()
    return {subscriptions=1,timers=frame:GetScript("OnUpdate") and 1 or 0,
        sessions=live.Active() and 1 or 0,previews=previewTime and 1 or 0}
end
ns.DuelDetection.Subscribe(Receive)
