local _,ns=...
-- Presentation only. One reusable, non-interactive overlay and one Motion
-- key. The caller owns navigation, reward evidence and destination identity.
local C={};ns.ConnectedInterface=C
local M,S=ns.Motion,ns.RuntimeSafety
local root,highlight,flight,badge,trail,headGlow,arrivalRing,active,timer
local rankFlight,rankBadge,highlightFill,highlightEdges
local key={}
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local ART=MEDIA.."ProfileEffectGlow.tga"
local SPARK=MEDIA.."ProfileEffectSpark.tga"
local RING=MEDIA.."BoundaryHalo.tga"
local TRAIL_COUNT,FLIGHT_END=18,.65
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
-- Resolve layering from the actual destination and its ancestors, never
-- from a named profile window. A raised FULLSCREEN_DIALOG player card
-- can cover a sibling at that same strata. Use the next strata only when
-- needed; the effect stays non-interactive and below our own tooltips.
local strata={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
local function LayerFor(row)
    local top=0
    local f=row
    for _=1,32 do
        if not f or f==UIParent then break end
        local rank=strata[Read(f.GetFrameStrata,f)]
        if not rank then return end
        top=math.max(top,rank)
        f=Read(f.GetParent,f)
    end
    if f and f~=UIParent then return end
    if top>=8 or top==0 then return end
    return top>=7 and "TOOLTIP" or "FULLSCREEN_DIALOG"
end
local function ApplyLayer(layer)
    root:SetFrameStrata(layer);root:SetFrameLevel(1)
    highlight:SetFrameStrata(layer);highlight:SetFrameLevel(2)
    flight:SetFrameStrata(layer);flight:SetFrameLevel(3)
    if rankFlight then rankFlight:SetFrameStrata(layer);rankFlight:SetFrameLevel(3) end
end
local function Build()
    if root then return end
    local f=CreateFrame("Frame",nil,UIParent);f:Hide();f:SetAllPoints(UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG");f:EnableMouse(false)
    local h=CreateFrame("Frame",nil,f);h:EnableMouse(false);h:Hide()
    local fill=h:CreateTexture(nil,"ARTWORK");fill:SetAllPoints(h);fill:SetColorTexture(1,.70,.29,.07)
    highlightFill=fill;highlightEdges={}
    for i,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"})do
        local t=h:CreateTexture(nil,"OVERLAY");t:SetColorTexture(1,.76,.35,.85)
        highlightEdges[i]=t
        if i<=2 then
            t:SetPoint(edge.."LEFT",h,edge.."LEFT",0,0);t:SetPoint(edge.."RIGHT",h,edge.."RIGHT",0,0);t:SetHeight(2)
        else
            t:SetPoint("TOP"..edge,h,"TOP"..edge,0,0);t:SetPoint("BOTTOM"..edge,h,"BOTTOM"..edge,0,0);t:SetWidth(2)
        end
    end
    -- A fixed pair of overlapping glows and bright cores per sample.
    -- The same path is evaluated independently of frame rate.
    local function Light(asset,sub,r,g,b)
        local t=f:CreateTexture(nil,"ARTWORK",nil,sub)
        t:SetTexture(asset);t:SetBlendMode("ADD");t:SetVertexColor(r,g,b,1);t:Hide()
        return t
    end
    local sparks={}
    for i=1,TRAIL_COUNT do
        sparks[i]={glow=Light(ART,0,1,.59,.13),core=Light(SPARK,1,1,.88,.53)}
    end
    headGlow=Light(ART,2,1,.72,.25)
    arrivalRing=Light(RING,3,1,.78,.34)
    local carrier=CreateFrame("Frame",nil,f);carrier:EnableMouse(false);carrier:Hide()
    carrier:SetFrameLevel(h:GetFrameLevel()+2)
    local icon=carrier:CreateTexture(nil,"ARTWORK");icon:SetAllPoints(carrier)
    root,highlight,flight,badge,trail=f,h,carrier,icon,sparks
    f:SetScript("OnEvent",function()C.Cancel()end)
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Connected Interface",f) end
end
-- Separate lazy crest carrier prevents an achievement's mask/rim from
-- leaking into a rank transition. Same overlay, path and animation key.
local function RankCarrier(layer)
    if not rankFlight then
        local f=CreateFrame("Frame",nil,root);f:EnableMouse(false);f:Hide()
        local t=f:CreateTexture(nil,"ARTWORK");t:SetPoint("CENTER",f,"CENTER")
        rankFlight,rankBadge=f,t
    end
    rankFlight:SetFrameStrata(layer);rankFlight:SetFrameLevel(3)
    return rankFlight,rankBadge
end
local function Palette(color)
    local r,g,b
    if type(color)=="table" then
        r,g,b=color[1],color[2],color[3]
        if not Number(r) or not Number(g) or not Number(b)
            or r<0 or r>1 or g<0 or g>1 or b<0 or b>1 then r=nil end
    end
    if r then
        for _,pair in ipairs(trail)do
            pair.glow:SetVertexColor(r,g,b,1)
            pair.core:SetVertexColor(.35+.65*r,.35+.65*g,.35+.65*b,1)
        end
        headGlow:SetVertexColor(r,g,b,1);arrivalRing:SetVertexColor(r,g,b,1)
        highlightFill:SetColorTexture(r,g,b,.07)
        for _,t in ipairs(highlightEdges)do t:SetColorTexture(r,g,b,.85)end
    else
        -- Exact approved achievement palette, reset on every new effect.
        for _,pair in ipairs(trail)do
            pair.glow:SetVertexColor(1,.59,.13,1);pair.core:SetVertexColor(1,.88,.53,1)
        end
        headGlow:SetVertexColor(1,.72,.25,1);arrivalRing:SetVertexColor(1,.78,.34,1)
        highlightFill:SetColorTexture(1,.70,.29,.07)
        for _,t in ipairs(highlightEdges)do t:SetColorTexture(1,.76,.35,.85)end
    end
end
function C.Cancel()
    active=nil;M.Stop(key)
    local old=timer;timer=nil
    if old then old:Cancel() end
    if root then
        root:UnregisterAllEvents();root:Hide()
        highlight:Hide();highlight:ClearAllPoints()
        flight:Hide();flight:ClearAllPoints()
        if rankFlight then rankFlight:Hide();rankFlight:ClearAllPoints() end
        for _,pair in ipairs(trail)do
            pair.glow:Hide();pair.glow:ClearAllPoints()
            pair.core:Hide();pair.core:ClearAllPoints()
        end
        headGlow:Hide();headGlow:ClearAllPoints()
        arrivalRing:Hide();arrivalRing:ClearAllPoints()
    end
end
local function Valid()
    if not active or not Safe() then return false end
    local row,r,i=Target(active.resolve)
    return row==active.row and Same(r,active.rect) and Same(i,active.icon)
        and LayerFor(row)==active.layer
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
local function PlaceLight(t,x,y,size,alpha)
    if alpha<=.005 then t:Hide();return end
    t:ClearAllPoints();t:SetPoint("CENTER",root,"BOTTOMLEFT",x,y);t:SetSize(size,size)
    t:SetAlpha(alpha);t:Show()
end
local function DrawTrail(a,t,fade)
    for j,pair in ipairs(trail)do
        local weight=1-(j-1)/TRAIL_COUNT
        local q=t-j*a.tail/TRAIL_COUNT
        if q>=0 and fade>.005 then
            local x,y=Arc(a,q)
            -- Large overlapping soft light for the ribbon, separate warm
            -- white sparks for its readable core on bright game scenery.
            PlaceLight(pair.glow,x,y,27+43*weight,fade*(.16+.76*weight))
            PlaceLight(pair.core,x,y,8+14*weight,fade*(.12+.78*weight))
        else pair.glow:Hide();pair.core:Hide() end
    end
end
local function Draw(a,p)
    if active~=a then return end
    if not Valid() or ns.Settings.Get("reduceMotion") or p>=1 then C.Cancel();return end
    if a.travel and p<FLIGHT_END then
        local t=p/FLIGHT_END
        local x,y=Arc(a,t)
        local size=(a.rank and 52 or 42)+10*math.sin(math.pi*t)
        local carrier=a.carrier
        DrawTrail(a,t,1)
        PlaceLight(headGlow,x,y,size*2.35,.88)
        arrivalRing:Hide()
        carrier:ClearAllPoints();carrier:SetPoint("CENTER",root,"BOTTOMLEFT",x,y);carrier:SetSize(size,size)
        carrier:SetAlpha(1);carrier:Show()
    else
        if a.carrier then a.carrier:Hide() end
        local q=a.travel and (p-FLIGHT_END)/(1-FLIGHT_END) or p
        if a.travel then
            -- The tail dissolves into the actual destination rather than
            -- disappearing in the same frame as the travelling emblem.
            DrawTrail(a,1,math.max(0,1-q*2.8))
            local landingSize=math.min(a.prestige and 148 or 112,math.max(48,a.icon.w*(a.prestige and 1.05 or .85)))
            PlaceLight(headGlow,a.x1,a.y1,landingSize*(1+.45*q),.95*(1-q)^2)
            PlaceLight(arrivalRing,a.x1,a.y1,landingSize*(.65+q*.85),.82*(1-q))
        end
        highlight:SetAlpha((1-q)*.95);highlight:Show()
    end
end
local function Start(source,resolve,paint,appearance)
    C.Cancel()
    if not Safe() then return false end
    local row,r,i,screen=Target(resolve)
    if not row then return false end
    local layer=LayerFor(row)
    if not layer then return false end
    local reduced=ns.Settings.Get("reduceMotion")==true
    if reduced and (not C_Timer or type(C_Timer.NewTimer)~="function") then return false end
    Build()
    ApplyLayer(layer)
    local rank=type(appearance)=="table" and appearance.rank==true
    Palette(rank and appearance.color or nil)
    local a={resolve=resolve,row=row,rect=r,icon=i,layer=layer,rank=rank,
        prestige=rank and appearance.prestige==true}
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
            a.cy=Clamp(math.max(a.y0,a.y1)+math.min(150,dist*.23),24,screen.h-24)
            -- Keep the visible tail long enough on long routes, yet broad
            -- enough to extend outside the badge even for short journeys.
            a.tail=Clamp(300/math.max(1,dist),.20,.92)
            local carrier,art=flight,badge
            if rank then carrier,art=RankCarrier(layer) end
            a.carrier=carrier
            paint(art,carrier)
        end
    end
    Draw(a,0)
    if active~=a then return false end
    M.Value(key,0,1,a.travel and 1.35 or .55,function(_,p)
        local ok=pcall(Draw,a,p);if not ok then Failed() end
    end,"Connected Interface")
    return true
end
function C.Play(source,resolve,paint,appearance)
    if type(resolve)~="function" then return false end
    local ok,result=pcall(Start,source,resolve,paint,appearance)
    if not ok then Failed();return false end
    return result
end
function C.GetDiagnosticResources()
    return {active=active and 1 or 0,timers=timer and 1 or 0}
end
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterDeferredUIRoot("Connected Interface") end
