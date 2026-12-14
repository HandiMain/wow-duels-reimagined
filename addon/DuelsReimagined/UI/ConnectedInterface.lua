local _,ns=...
-- Presentation only. One reusable, non-interactive overlay and one Motion
-- key. The caller owns navigation, reward evidence and destination identity.
local C={};ns.ConnectedInterface=C
local M,S=ns.Motion,ns.RuntimeSafety
local root,highlight,flight,badge,trail,active,timer
local key={}
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga"
local function Read(fn,...)
    local ok,v=S.ReadFive(fn,...)
    if ok then return v end
end
local function Safe()
    return ns.Client.IsSupported() and Read(InCombatLockdown)==false
        and Read(IsInInstance)==false
        and Read(ns.DuelDetection.IsIdleForPresentation)==true
        and not (ns.EditMode and ns.EditMode.IsActive())
end
local function Number(v)return type(v)=="number" and v==v and math.abs(v)<math.huge end
-- Native coordinates are in each region's effective scale. Normalize into
-- UIParent units before drawing across separately scaled addon windows.
local function Rect(f,screen)
    if not f or Read(f.IsVisible,f)~=true then return end
    local ok,x,y,w,h=S.ReadFive(f.GetRect,f)
    local scale=Read(f.GetEffectiveScale,f)
    if not ok or not Number(x) or not Number(y) or not Number(w) or not Number(h)
        or not Number(scale) or scale<=0 or w<=0 or h<=0 then return end
    local q=scale/screen.scale
    return {x=x*q-screen.x,y=y*q-screen.y,w=w*q,h=h*q}
end
local function Screen()
    local ok,x,y,w,h=S.ReadFive(UIParent.GetRect,UIParent)
    local scale=Read(UIParent.GetEffectiveScale,UIParent)
    if ok and Number(x) and Number(y) and Number(w) and Number(h)
        and Number(scale) and scale>0 and w>0 and h>0 then
        return {x=x,y=y,w=w,h=h,scale=scale}
    end
end
local function Inside(a,b)
    return a and b and a.x>=b.x-.5 and a.y>=b.y-.5
        and a.x+a.w<=b.x+b.w+.5 and a.y+a.h<=b.y+b.h+.5
end
local function Same(a,b)
    return a and b and math.abs(a.x-b.x)<=.5 and math.abs(a.y-b.y)<=.5
        and math.abs(a.w-b.w)<=.5 and math.abs(a.h-b.h)<=.5
end
function C.CaptureSource(region)
    local screen=Screen()
    if not screen then return end
    local r=Rect(region,screen)
    if Inside(r,{x=0,y=0,w=screen.w,h=screen.h}) then return r end
end
local function Target(resolve)
    local screen=Screen()
    if not screen then return end
    local row,icon,clip=resolve()
    if not row or not icon or not clip then return end
    local r,i,c=Rect(row,screen),Rect(icon,screen),Rect(clip,screen)
    if not Inside(r,c) or not Inside(i,r) or not Inside(r,{x=0,y=0,w=screen.w,h=screen.h}) then return end
    return row,r,i,screen
end
local function Build()
    if root then return end
    local f=CreateFrame("Frame",nil,UIParent);f:Hide();f:SetAllPoints(UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG");f:EnableMouse(false)
    local h=CreateFrame("Frame",nil,f);h:EnableMouse(false);h:Hide()
    local fill=h:CreateTexture(nil,"ARTWORK");fill:SetAllPoints(h);fill:SetColorTexture(1,.70,.29,.07)
    for i,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"})do
        local t=h:CreateTexture(nil,"OVERLAY");t:SetColorTexture(1,.76,.35,.85)
        if i<=2 then
            t:SetPoint(edge.."LEFT",h,edge.."LEFT",0,0);t:SetPoint(edge.."RIGHT",h,edge.."RIGHT",0,0);t:SetHeight(2)
        else
            t:SetPoint("TOP"..edge,h,"TOP"..edge,0,0);t:SetPoint("BOTTOM"..edge,h,"BOTTOM"..edge,0,0);t:SetWidth(2)
        end
    end
    local sparks={}
    for i=1,6 do
        local t=f:CreateTexture(nil,"ARTWORK");t:SetTexture(ART);t:SetBlendMode("ADD")
        t:SetVertexColor(1,.72,.28,1);t:Hide();sparks[i]=t
    end
    local carrier=CreateFrame("Frame",nil,f);carrier:EnableMouse(false);carrier:Hide()
    carrier:SetFrameLevel(h:GetFrameLevel()+2)
    local icon=carrier:CreateTexture(nil,"ARTWORK");icon:SetAllPoints(carrier)
    root,highlight,flight,badge,trail=f,h,carrier,icon,sparks
    f:SetScript("OnEvent",function()C.Cancel()end)
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Connected Interface",f) end
end
function C.Cancel()
    active=nil;M.Stop(key)
    local old=timer;timer=nil
    if old then old:Cancel() end
    if root then
        root:UnregisterAllEvents();root:Hide()
        highlight:Hide();highlight:ClearAllPoints()
        flight:Hide();flight:ClearAllPoints()
        for _,t in ipairs(trail)do t:Hide();t:ClearAllPoints() end
    end
end
local function Valid()
    if not active or not Safe() then return false end
    local row,r,i=Target(active.resolve)
    return row==active.row and Same(r,active.rect) and Same(i,active.icon)
end
local function Failed()
    C.Cancel()
    if ns.Diagnostics and ns.Diagnostics.Record then ns.Diagnostics.Record("Connected Interface","Transition rendering failed") end
end
function C.Validate()
    if not active then return end
    local ok,valid=pcall(Valid)
    if not ok then Failed() elseif not valid then C.Cancel() end
end
local function Clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
local function Arc(a,t)
    local u=1-t
    return u*u*a.x0+2*u*t*a.cx+t*t*a.x1,u*u*a.y0+2*u*t*a.cy+t*t*a.y1
end
local function Draw(a,p)
    if active~=a then return end
    if not Valid() or ns.Settings.Get("reduceMotion") or p>=1 then C.Cancel();return end
    if a.travel and p<.48 then
        local t=p/.48
        local x,y=Arc(a,t)
        local size=38+8*math.sin(math.pi*t)
        flight:ClearAllPoints();flight:SetPoint("CENTER",root,"BOTTOMLEFT",x,y);flight:SetSize(size,size)
        flight:SetAlpha(1-.12*t);flight:Show()
        for j,spark in ipairs(trail)do
            local q=t-j*.055
            if q>=0 then
                local sx,sy=Arc(a,q);local s=24-j*2
                spark:ClearAllPoints();spark:SetPoint("CENTER",root,"BOTTOMLEFT",sx,sy);spark:SetSize(s,s)
                spark:SetAlpha((1-j/7)*.65);spark:Show()
            else spark:Hide() end
        end
    else
        flight:Hide()
        for _,t in ipairs(trail)do t:Hide()end
        local q=a.travel and (p-.48)/.52 or p
        highlight:SetAlpha((1-q)*.88);highlight:Show()
    end
end
local function Start(source,resolve,paint)
    C.Cancel()
    if not Safe() then return false end
    local row,r,i,screen=Target(resolve)
    if not row then return false end
    local reduced=ns.Settings.Get("reduceMotion")==true
    if reduced and (not C_Timer or type(C_Timer.NewTimer)~="function") then return false end
    Build()
    local a={resolve=resolve,row=row,rect=r,icon=i}
    active=a
    highlight:SetAllPoints(row)
    root:RegisterEvent("PLAYER_REGEN_DISABLED");root:RegisterEvent("PLAYER_ENTERING_WORLD")
    root:RegisterEvent("PLAYER_LEAVING_WORLD");root:RegisterEvent("UI_SCALE_CHANGED")
    root:RegisterEvent("DISPLAY_SIZE_CHANGED");root:Show()
    if reduced then
        highlight:SetAlpha(.75);highlight:Show()
        timer=C_Timer.NewTimer(.65,function()if active==a then timer=nil;C.Cancel() end end)
        if not timer then C.Cancel();return false end
        return true
    end
    if source and type(paint)=="function" then
        a.x0,a.y0=source.x+source.w/2,source.y+source.h/2
        a.x1,a.y1=i.x+i.w/2,i.y+i.h/2
        local dx,dy=a.x1-a.x0,a.y1-a.y0
        local dist=math.sqrt(dx*dx+dy*dy)
        a.travel=dist>=28 and screen.w>=48 and screen.h>=48
        if a.travel then
            a.x0,a.x1=Clamp(a.x0,24,screen.w-24),Clamp(a.x1,24,screen.w-24)
            a.y0,a.y1=Clamp(a.y0,24,screen.h-24),Clamp(a.y1,24,screen.h-24)
            a.cx=(a.x0+a.x1)/2
            a.cy=Clamp(math.max(a.y0,a.y1)+math.min(100,dist*.18),24,screen.h-24)
            paint(badge,flight)
        end
    end
    Draw(a,0)
    if active~=a then return false end
    M.Value(key,0,1,a.travel and .82 or .55,function(_,p)
        local ok=pcall(Draw,a,p);if not ok then Failed() end
    end,"Connected Interface")
    return true
end
function C.Play(source,resolve,paint)
    if type(resolve)~="function" then return false end
    local ok,result=pcall(Start,source,resolve,paint)
    if not ok then Failed();return false end
    return result
end
function C.GetDiagnosticResources()
    return {active=active and 1 or 0,timers=timer and 1 or 0}
end
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterDeferredUIRoot("Connected Interface") end
