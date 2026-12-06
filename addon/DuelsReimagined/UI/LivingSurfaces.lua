local _,ns=...
-- Cosmetic surface controller. Motion owns the only animation driver.
-- No gameplay observations, saved settings, network, or clickable overlays.
local L={};ns.LivingSurfaces=L
local M=ns.Motion
local abs,min=math.abs,math.min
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
        M.Stop(key);active=false;intro,hover,zone=1,0,nil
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
        -- Retain the existing inexpensive visibility/reduced-motion guard
        -- while hovered, but settled layers never rewrite their geometry.
        if not target and hover==0 and intro==1 then
            active=false;Draw(true);return false
        end
        return true
    end
    function D.Wake()
        if not Safe() then D.Stop();return end
        if not active then active=true;M.Watch(key,1/30,Tick)end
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
