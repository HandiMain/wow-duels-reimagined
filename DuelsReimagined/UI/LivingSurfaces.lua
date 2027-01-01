local _,ns=...
-- Cosmetic surface controller. Motion owns the only animation driver.
-- No gameplay observations, saved settings, network, or clickable overlays.
local L={};ns.LivingSurfaces=L
local M=ns.Motion
local abs,min=math.abs,math.min
local controllers=setmetatable({},{__mode="k"})
local settled={}
local guard,guardRegistered
local GLOW="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Landing\\LandingArenaGlow.png"
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,s=pcall(issecretvalue,v);if not ok or s~=false then return nil end
    end
    if type(canaccessvalue)=="function" then
        local ok,s=pcall(canaccessvalue,v);if not ok or s~=true then return nil end
    end
    return v
end
local function Num(v)
    v=Plain(v);if type(v)=="number" and v==v and abs(v)<math.huge then return v end
end
local function Read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b=pcall(fn,...)
    if ok then return Plain(a),Plain(b)end
end
function L.IsAllowed()
    return ns.Settings and ns.Settings.Get("reduceMotion")~=true
        and Read(InCombatLockdown)==false
end
-- Settled hover layers sleep without losing the combat safety reset.
-- One event-only guard exists only while at least one layer is settled.
local function Unguard(d)
    settled[d]=nil
    if guardRegistered and not next(settled) then
        guard:UnregisterEvent("PLAYER_REGEN_DISABLED")
        guardRegistered=false
    end
end
local function Guard(d)
    if not guard then
        guard=CreateFrame("Frame")
        guard:SetScript("OnEvent",function()
            local list={}
            for owner in pairs(settled) do list[#list+1]=owner end
            for _,owner in ipairs(list)do owner.Stop() end
        end)
    end
    if not guardRegistered then
        if type(guard.RegisterEvent)~="function" or type(guard.UnregisterEvent)~="function" then return false end
        local ok,result=pcall(guard.RegisterEvent,guard,"PLAYER_REGEN_DISABLED")
        if not ok or result==false then return false end
        guardRegistered=true
    end
    settled[d]=true
    return true
end
function L.Refresh()
    if L.IsAllowed() then return end
    for d in pairs(controllers)do if d.IsActive() or settled[d] then d.Stop() end end
end
function L.GetDiagnosticResources()
    local a,b=0,0
    for d in pairs(controllers)do if d.IsActive() then a=a+1 end end
    for _ in pairs(settled)do b=b+1 end
    return {active=a,settled=b,subscriptions=guardRegistered and 1 or 0}
end
-- Stationary layers: only opacity responds to native hover events.
-- No cursor coordinate reads, parallax offsets, or moving sheen.
function L.Attach(surface,render,opts)
    opts=opts or {}
    local key={}
    local intro,hover,lastIntro,lastHover,lastZone=1,0
    local active=false
    local inputs={}
    local zone
    local D={}
    controllers[D]=true
    local function Safe()
        return L.IsAllowed() and Read(surface.IsVisible or surface.IsShown,surface)==true
    end
    local function HoverZone()
        if opts.interactive==false then return nil end
        for i=#inputs,1,-1 do
            local input=inputs[i]
            if Read(input.frame.IsMouseOver,input.frame)==true then return input.zone or true end
        end
    end
    local function Draw(force)
        if force or not lastIntro or abs(intro-lastIntro)>.002 or abs(hover-lastHover)>.002 or zone~=lastZone then
            lastIntro,lastHover,lastZone=intro,hover,zone
            render(intro,hover,zone)
        end
    end
    function D.Stop()
        Unguard(D);M.Stop(key);active=false;intro,hover,zone=1,0,nil
        Draw(true)
    end
    local function Tick(_,dt)
        if not Safe() then D.Stop();return false end
        local target=HoverZone()
        local k=1-math.exp(-dt*12)
        hover=hover+((target and 1 or 0)-hover)*k
        intro=min(1,intro+dt/(opts.duration or .65))
        if abs(hover-(target and 1 or 0))<.002 then hover=target and 1 or 0 end
        if target then zone=target elseif hover==0 then zone=nil end
        Draw(false)
        -- No per-frame hover check after settling if the event guard is
        -- available. Native hover events wake the same watch on changes.
        if intro==1 and ((not target and hover==0) or (target and hover==1 and Guard(D))) then
            active=false;Draw(true);return false
        end
        return true
    end
    function D.Wake()
        if not Safe() then D.Stop();return end
        if not active then Unguard(D);active=true;M.Watch(key,1/30,Tick,"Living Surfaces",D.Stop)end
    end
    function D.Show()
        if not Safe()then D.Stop();return end
        intro=0;Draw(true);D.Wake()
    end
    function D.IsActive()return active end
    function D.HookInput(frame,hoverZone)
        inputs[#inputs+1]={frame=frame,zone=hoverZone}
        frame:HookScript("OnEnter",D.Wake)
        frame:HookScript("OnLeave",D.Wake)
    end
    if opts.motionOnly and type(surface.EnableMouseMotion)=="function" then
        surface:EnableMouseMotion(true)
    end
    if opts.interactive~=false then D.HookInput(surface)end
    surface:HookScript("OnShow",D.Show)
    surface:HookScript("OnHide",D.Stop)
    if Read(surface.IsVisible or surface.IsShown,surface)==true then D.Show()else D.Stop()end
    return D
end
-- Reuse the authored light texture. This is a soft illumination, not a
-- fabricated 3D normal map. Does not move artwork, text, or hitboxes.
function L.Accent(surface,anchor,opts)
    opts=opts or {}
    local light=surface:CreateTexture(nil,"ARTWORK",nil,opts.sublevel or 1)
    light:SetTexture(GLOW);light:SetBlendMode("ADD");light:SetVertexColor(1,.70,.30)
    if light.EnableMouse then light:EnableMouse(false)end
    light:SetAlpha(0)
    light:SetPoint("CENTER",anchor,"CENTER",0,0)
    local lastW,lastH
    local function Paint(p,hover)
        local alpha=(math.sin(p*math.pi)*.09+hover*.065)*(opts.strength or 1)
        if alpha<=.001 or Read(anchor.IsVisible or anchor.IsShown,anchor)~=true then light:SetAlpha(0);return end
        local w,h=Num(Read(anchor.GetWidth,anchor)),Num(Read(anchor.GetHeight,anchor))
        if not w or not h or w<=0 or h<=0 then light:SetAlpha(0);return end
        if w~=lastW or h~=lastH then
            light:SetSize(w*.82,h*.82);lastW,lastH=w,h
        end
        light:SetAlpha(alpha)
    end
    return L.Attach(surface,Paint,{motionOnly=opts.motionOnly,interactive=opts.interactive,duration=.6})
end

-- One-shot accents own only their paint. Replacing a pass settles the old
-- one before starting another, including when a pooled row is rebound.
function L.Pass(host)
    local key,finish={},nil
    local function stop()
        if not finish then return end
        local done=finish
        finish=nil
        M.Stop(key)
        done()
    end
    local function play(seconds,draw,done)
        stop()
        if not L.IsAllowed() or not host:IsVisible() then done();return end
        finish=done
        M.Value(key,0,1,seconds,function(_,p)
            if p>=1 or not L.IsAllowed() or not host:IsVisible() then stop();return end
            draw(p)
        end,"Interface accents",stop)
    end
    host:HookScript("OnHide",stop)
    return play,stop
end

local fxRoot="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RankReveal\\"
function L.Light(host,file,layer)
    local light=host:CreateTexture(nil,layer or "OVERLAY",nil,2)
    light:SetTexture(fxRoot..file..".png")
    light:SetVertexColor(1,.76,.35)
    light:SetBlendMode("ADD")
    light:SetAlpha(0)
    return light
end

function L.TabRail(parent)
    local play,stop=L.Pass(parent)
    local beam=L.Light(parent,"Bloom")
    local pin=L.Light(parent,"Glint")
    local from,x,target,width,y
    local function place(p)
        local phase=1-(1-p)*math.cos(p*1.95)
        x=from+(target-from)*phase
        beam:ClearAllPoints();beam:SetPoint("CENTER",parent,"TOPLEFT",x,-y)
        pin:ClearAllPoints();pin:SetPoint("CENTER",parent,"TOPLEFT",x,-y)
        beam:SetSize(width*.88,7);pin:SetSize(22,12)
        beam:SetAlpha(.9);pin:SetAlpha(.65+.3*math.sin(math.pi*p))
    end
    local function settle()place(1)end
    parent:HookScript("OnHide",function()x=nil end)
    return function(index,w,baseline)
        local to=(index-1)*(w+6)+w*.5
        if x and to==target and w==width and baseline==y then return end
        local prior=x
        local travel=prior and target~=to and math.abs(width-w)<52
        stop()
        from,target,width,y=prior or to,to,w,baseline
        if travel then play(.27,place,settle) else settle() end
    end
end

function L.PageLight(parent)
    local play=L.Pass(parent)
    local edge=L.Light(parent,"Bloom")
    local function clear()edge:SetAlpha(0)end
    local function paint(p)
        edge:SetSize(parent:GetWidth()*(.12+.87*p),14)
        edge:SetAlpha(.85*math.sin(math.pi*p))
    end
    edge:SetPoint("TOP",parent,"TOP",0,3)
    parent:HookScript("OnShow",function()play(.41,paint,clear)end)
end
