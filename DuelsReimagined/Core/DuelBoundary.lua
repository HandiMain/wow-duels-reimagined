local _,ns=...
-- Read-only estimate for one observed supported local duel. No packets or saved positions.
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
    local safety=ns.RuntimeSafety
    if not safety or type(safety.Plain)~="function" or type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    return safety.Plain(v,nil,"boolean")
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
-- Display conversion never feeds position, radius or crossing math.
function B.DistanceText(s,unit,mode,returnGuide,format,translate)
    local d=Num(s.distance)
    local r=Num(s.radius)
    if not d or not r or r<=0 then return "—","POSITION UNAVAILABLE" end
    local suffix=unit=="meters" and "m" or "yd"
    if translate then suffix=translate(suffix) end
    format=format or string.format
    local factor=unit=="meters" and .9144 or 1
    local function F(v)return "~"..math.floor(math.max(0,v)*factor+.5) end
    if s.outside and returnGuide then
        -- A native warning can contradict the estimated circle. Do not
        -- promise that walking zero yards will return the player to safety.
        if d<r-1 then return "—","RETURN NOW" end
        return format("%s %s",F(d-r+8),suffix),"EST. RETURN"
    end
    if mode=="both" then
        return format("C%s E%s %s",F(d),F(r-d),suffix),"CENTER / EDGE"
    elseif mode=="edge" then
        return format("E %s %s",F(r-d),suffix),d>r and "EST. EDGE PASSED" or "EST. EDGE"
    end
    return format("%s %s",F(d),suffix),"EST. CENTER"
end
function B.Visible(mode,s)
    if s.preview then return true,1 end
    if s.outside or s.stage=="outside" or s.returned then return true,1 end
    if mode=="emergency" then return false,0 end
    if mode=="warning" then return s.stage=="near",1 end
    if mode=="adaptive" and s.stage=="inside" then return true,.28 end
    return true,1
end
local function Build(api)
    local D={}
    local cycle,center,radius,observed,outside,stage
    local previousTime,previousDistance,velocity,returnedUntil
    local sample={}
    function D.Stop()
        cycle,center,radius,observed,outside,stage=nil,nil,nil,nil,nil,nil
        previousTime,previousDistance,velocity,returnedUntil=nil,nil,nil,nil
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
        sample.trend,sample.predicted,sample.seconds,sample.returned=nil,false,nil,false
        local now=api.clock and api.clock()
        sample.returned=not outside and now and returnedUntil and now<returnedUntil and (not api.returnFlash or api.returnFlash()) or false
        if center then
            local n,w,map=api.position("player")
            if n and map~=center.map then center=nil end
            if center and n and map==center.map then
                local dn,dw=center.n-n,center.w-w
                local d=math.sqrt(dn*dn+dw*dw)
                local facing=api.facing()
                sample.distance=d;sample.north=dn;sample.west=dw;sample.facing=facing
                if facing and d>=1 then sample.angle=B.Wrap(Bearing(dw,dn)-facing) end
                if now and previousTime and previousDistance then
                    local dt=now-previousTime
                    if dt>0 and dt<=.6 then
                        local v=(d-previousDistance)/dt
                        if math.abs(v)<=40 then velocity=velocity and velocity*.55+v*.45 or v
                        else velocity=nil end
                    elseif dt<0 or dt>.6 then velocity=nil end
                end
                if now and (not previousTime or now~=previousTime) then
                    previousTime,previousDistance=now,d
                end
                if velocity then
                    sample.trend=velocity>1.5 and "outward" or velocity< -1.5 and "inward" or "steady"
                    if velocity>=2 and d>=radius*.5 and d<radius then
                        sample.seconds=(radius-d)/velocity
                        sample.predicted=sample.seconds<=2.5
                    end
                end
                local predictive=not api.predictive or api.predictive()
                if not predictive then sample.predicted=false end
                if d>=radius*.80 or stage=="near" and d>=radius*.73 or sample.predicted then stage="near" else stage="inside" end
                sample.stage=outside and "outside" or stage
                if sample.returned then sample.stage="returned" end
            end
        end
        if not sample.distance then previousTime,previousDistance,velocity=nil,nil,nil end
        if sample.returned then sample.stage="returned" end
        return sample
    end
    function D.Cross(out)
        if not cycle or (outside==true)==out then return false end
        outside=out
        local now=api.clock and api.clock()
        returnedUntil=not out and now and now+1.6 or nil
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
local live=Build({position=Position,match=Match,facing=function()return Num(Call(GetPlayerFacing))end,
    clock=function()return Num(Call(GetTime))end,predictive=function()return ns.Settings.Get("boundaryPredictive")==true end,
    returnFlash=function()return ns.Settings.Get("boundaryReturnFlash")~=false end})
local frame=CreateFrame("Frame")
local presenter,seen,previewTime,elapsed,lastSound
local function Simulated() return ns.CompetitivePreview and ns.CompetitivePreview.IsActive() end
local function InstanceHidden()
    return ns.DuelHUD and ns.DuelHUD.IsInstanceHidden and ns.DuelHUD.IsInstanceHidden()
end
local function Enabled()
    return ns.Client.IsSupported() and ns.Settings.Get("boundaryEnabled")==true and not InstanceHidden()
end
local function Any()
    return ns.Settings.Get("boundaryShowCompass") or ns.Settings.Get("boundaryMinimap")
        or ns.Settings.Get("boundaryVignette") or ns.Settings.Get("boundarySound")
        or (ns.Settings.Get("notificationEnabled")==true and ns.Settings.Get("notificationOutOfBounds")==true)
end
local function Outdoor()return Flag(IsInInstance)==false end
local function Paint(s)if presenter then presenter(s) end end
local shortPreview
local function Halt(completed)
    if live.Active() or previewTime then
        if ns.CountdownAudio then ns.CountdownAudio.Stop("boundary") end
    end
    if live.Active() and ns.Notifications and ns.Notifications.SetBoundaryWarning then
        ns.Notifications.SetBoundaryWarning(nil)
    end
    live.Stop();previewTime=nil;elapsed=0
    frame:SetScript("OnUpdate",nil);frame:UnregisterAllEvents()
    Paint(nil)
    if shortPreview then
        shortPreview=nil
        local studio=ns.OptionsPreview
        if studio then
            local finish=completed==true and studio.WorldPreviewFinished or studio.WorldPreviewCancelled
            if finish then finish("boundary") end
        end
    end
end
local function PaintPreview()
    local t=(previewTime*(shortPreview and 2.5 or 1))%15
    local choice=ns.Settings.Get("boundaryPreviewScenario") or "auto"
    local automatic=shortPreview or choice=="auto"
    if automatic then choice=t<5 and "safe" or t<9 and "near" or t<12 and "outside" or "return" end
    local stage=choice=="outside" and "outside" or choice=="near" and "near" or choice=="return" and ns.Settings.Get("boundaryReturnFlash")~=false and "returned" or "inside"
    local d=choice=="outside" and 88 or choice=="near" and 61 or choice=="return" and 67 or 26
    if automatic then
        d=t<5 and 26+30*t/5 or t<9 and 56+24*(t-5)/4 or t<12 and 80+8*math.sin((t-9)*math.pi/3) or 80-54*(t-12)/3
    end
    Paint({preview=true,short=shortPreview,stage=stage,radius=80,distance=d,angle=t*.4,
        outside=stage=="outside",returned=stage=="returned",
        trend=choice=="near" and "outward" or choice=="return" and "inward" or "steady",
        predicted=choice=="near" and ns.Settings.Get("boundaryPredictive")==true,seconds=choice=="near" and 2 or nil})
end
local function Tick(_,dt)
    if not Enabled() or not Any() or Simulated() then Halt();return end
    elapsed=(elapsed or 0)+dt
    if previewTime then
        previewTime=previewTime+dt
        if previewTime>=(shortPreview and 6 or 30) then Halt(true);return end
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
    -- Native outgoing/countdown-only duels may be unclassified. Boundary
    -- guidance needs an observed accepted local cycle, not ranked eligibility.
    -- The detector intentionally does not support duels to the death.
    if not a or a.kind=="death_duel" then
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
        if live.Cross(true) then
            if ns.Notifications and ns.Notifications.SetBoundaryWarning then
                ns.Notifications.SetBoundaryWarning(live.Active())
            end
            if ns.Settings.Get("boundarySound") then
                local now=Num(Call(GetTime))
                if now and (not lastSound or now-lastSound>=3) then
                    lastSound=now
                    if ns.CountdownAudio then ns.CountdownAudio.PlayBoundary() end
                end
            end
        end
    elseif event=="DUEL_INBOUNDS" then
        if live.Cross(false) and ns.Notifications and ns.Notifications.SetBoundaryWarning then
            ns.Notifications.SetBoundaryWarning(nil)
        end
    end
    Paint(live.Sample())
end)
function B.SetPresenter(fn) presenter=fn end
function B.StopForInstance() Halt() end
function B.Refresh()
    if not Enabled() or not Any() or Simulated() then Halt()
    elseif live.Active() then
        if not Outdoor() then Halt() else Paint(live.Sample()) end
    elseif previewTime then PaintPreview()
    else Paint(nil) end
end
function B.TogglePreview(short)
    if previewTime then Halt();if short~=true then return true end end
    local s=ns.DuelDetection.GetSnapshot()
    if InstanceHidden() then return false,"The Duel Widget is hidden in this instance." end
    if not Enabled() or not Any() then return false,"Enable Boundary Assistant first." end
    if s.state~="idle" or s.active or s.challenge or Simulated() or Flag(InCombatLockdown)~=false then
        return false,"Finish your duel or combat first."
    end
    -- Sample only: map geometry is supplied by the UI, never player position.
    Halt();shortPreview=short==true;previewTime=0;StartDriver(true);PaintPreview();return true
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
