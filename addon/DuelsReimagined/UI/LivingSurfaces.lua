local _,ns=...
-- Cosmetic surface controller. Motion owns the only animation driver.
-- No gameplay observations, saved settings, network, or clickable overlays.
local L={};ns.LivingSurfaces=L
local M=ns.Motion
local abs,min,max=math.abs,math.min,math.max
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
local function Clamp(v)return max(-1,min(1,v))end
function L.IsAllowed()
    return ns.Settings and ns.Settings.Get("reduceMotion")~=true
        and Read(InCombatLockdown)==false
end
function L.Cursor(surface)
    local x,y=Read(GetCursorPosition)
    local cx,cy=Read(surface.GetCenter,surface)
    local scale=Num(Read(surface.GetEffectiveScale,surface))
    local w,h=Num(Read(surface.GetWidth,surface)),Num(Read(surface.GetHeight,surface))
    x,y,cx,cy=Num(x),Num(y),Num(cx),Num(cy)
    if not x or not y or not cx or not cy or not scale or scale<=0 or not w or w<=0 or not h or h<=0 then return end
    x,y=(x/scale-cx)*2/w,(y/scale-cy)*2/h
    if abs(x)>1 or abs(y)>1 then return end
    return Clamp(x),Clamp(y)
end
-- Explicit geometry, not a cursor sensor overlay. Hosts may already own
-- mouse input. Motion-only input is opt-in and never replaces click scripts.
function L.Attach(surface,render,opts)
    opts=opts or {}
    local key={}
    local x,y,intro,hover,lastX,lastY,lastIntro,lastHover=0,0,1,0
    local active=false
    local D={}
    local function Safe()
        return L.IsAllowed() and Read(surface.IsVisible or surface.IsShown,surface)==true
    end
    local function Draw(force)
        if force or not lastX or abs(x-lastX)>.002 or abs(y-lastY)>.002 or abs(intro-lastIntro)>.002 or abs(hover-lastHover)>.002 then
            lastX,lastY,lastIntro,lastHover=x,y,intro,hover
            render(x,y,intro,hover)
        end
    end
    function D.Stop()
        M.Stop(key);active=false;x,y,intro,hover=0,0,1,0
        Draw(true)
    end
    local function Tick(_,dt)
        if not Safe() then D.Stop();return false end
        local tx,ty
        if opts.interactive~=false then tx,ty=L.Cursor(surface)end
        local inside=tx~=nil
        local k=1-math.exp(-dt*12)
        x=x+((tx or 0)-x)*k;y=y+((ty or 0)-y)*k
        hover=hover+((inside and 1 or 0)-hover)*k
        intro=min(1,intro+dt/(opts.duration or .65))
        if abs(x-(tx or 0))<.002 then x=tx or 0 end
        if abs(y-(ty or 0))<.002 then y=ty or 0 end
        if abs(hover-(inside and 1 or 0))<.002 then hover=inside and 1 or 0 end
        Draw(false)
        if not inside and x==0 and y==0 and hover==0 and intro==1 then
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
    function D.HookInput(frame)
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
    local function Paint(x,y,p,hover)
        local alpha=(math.sin(p*math.pi)*.09+hover*.065)*(opts.strength or 1)
        if alpha<=.001 or Read(anchor.IsVisible or anchor.IsShown,anchor)~=true then light:SetAlpha(0);return end
        local w,h=Num(Read(anchor.GetWidth,anchor)),Num(Read(anchor.GetHeight,anchor))
        if not w or not h or w<=0 or h<=0 then light:SetAlpha(0);return end
        light:SetSize(w*.82,h*.82)
        light:ClearAllPoints();light:SetPoint("CENTER",anchor,"CENTER",x*w*.13,y*h*.13)
        light:SetAlpha(alpha)
    end
    return L.Attach(surface,Paint,{motionOnly=opts.motionOnly,interactive=opts.interactive,duration=.6})
end
