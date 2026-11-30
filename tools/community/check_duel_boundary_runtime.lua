-- Isolated shipped boundary lifecycle adapter, never live WoW.
local frames,callback,paint={},nil,nil
local now=100;local n,w,map=0,0,1
local posReads=0;local secret={}
issecretvalue=function(v)return v==secret end
UnitPosition=function(unit)
    posReads=posReads+1
    if unit=="player" then return n,w,0,map end
    return 0,8,0,map
end
GetPlayerFacing=function()return 0 end
GetTime=function()return now end
IsInInstance=function()return false end
InCombatLockdown=function()return false end
CreateFrame=function()
    local f={events={},scripts={}}
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    frames[#frames+1]=f;return f
end
local prefs={boundaryEnabled=true,boundaryCompass=true,boundaryShowCompass=true,boundaryMinimap=true,boundaryVignette=true}
local snapshot={scope="LOCAL",state="idle"}
local ns={Client={IsSupported=function()return true end},Settings={Get=function(k)return prefs[k]end},
    DuelHUD={GetRegularNotificationAnchor=function()return {IsShown=function()return true end}end},
    DuelDetection={Subscribe=function(fn)callback=fn end,GetSnapshot=function()return snapshot end},
    Group={ReadPlayerIdentity=function(unit)return unit=="target" and {guid="Player-1-A"} or nil end}}
assert(loadfile("addon/DuelsReimagined/Core/DuelBoundary.lua"))("DuelsReimagined",ns)
local B=ns.DuelBoundary;local f=frames[1]
B.SetPresenter(function(s)paint=s end)
local function State(s)snapshot=s;callback(s)end
local function Accept(id,kind)
    State({scope="LOCAL",state="accepted",active={id=id,kind=kind or "standard",opponent={guid="Player-1-A"}}})
end
local function Tick()f.scripts.OnUpdate(f,.1)end
local function Event(e)assert(f.events[e]);f.scripts.OnEvent(f,e)end
assert(posReads==0 and not f.scripts.OnUpdate)
Accept(1,"death_duel");assert(not f.scripts.OnUpdate and posReads==0)
Accept(2);assert(paint.distance==4 and math.abs(paint.angle-math.pi/2)<.0001)
n,w=0,70;Tick();assert(paint.stage=="near" and paint.distance==66)
Event("DUEL_OUTOFBOUNDS");assert(paint.outside and paint.stage=="outside" and paint.radius==66)
w=0;Tick();assert(paint.stage=="outside","native warning overrides estimated distance")
Event("DUEL_INBOUNDS");assert(not paint.outside and paint.stage=="inside")
local before=posReads
Accept(2);assert(posReads==before,"same cycle never recaptures center")
n=secret;Tick();assert(paint.distance==nil and paint.angle==nil and paint.stage=="unavailable")
Event("DUEL_OUTOFBOUNDS");assert(paint.stage=="outside" and paint.distance==nil)
n=0;map=2;Tick();assert(paint.distance==nil)
map=1;Tick();assert(paint.distance==nil,"map mismatch invalidates center permanently")
State({scope="LOCAL",state="finishing",active={id=2}});assert(not paint and not f.scripts.OnUpdate and not next(f.events))
State({scope="LOCAL",state="idle"})
assert(B.TogglePreview());before=posReads;Tick();assert(paint.preview and posReads==before)
Event("PLAYER_REGEN_DISABLED");assert(not paint and not f.scripts.OnUpdate)
Accept(3);Event("PLAYER_ENTERING_WORLD");assert(not paint and not next(f.events))
State({scope="LOCAL",state="idle"});prefs.boundaryEnabled=false;Accept(4)
assert(not f.scripts.OnUpdate)
prefs.boundaryEnabled=true;B.Refresh();Accept(4);assert(not f.scripts.OnUpdate,"no late recapture on enable")
State({scope="LOCAL",state="idle"});Accept(5);assert(f.scripts.OnUpdate)
prefs.boundaryEnabled=false;B.Refresh();assert(not f.scripts.OnUpdate and not next(f.events))
local x,y=B.Project(10,0,0);assert(x==0 and y==10)
x,y=B.Project(0,10,math.pi/2);assert(math.abs(x)<.001 and math.abs(y-10)<.001)
assert(math.abs(B.Wrap(2*math.pi+.1)-.1)<.001)
print("Duel boundary model/lifecycle: PASS (scope, estimate, native priority, secrets, map, preview, cleanup)")

-- Shipped renderer: one frame follows either parent, free layout saves only
-- after a deliberate preview drag, sample minimap draws without location APIs.
local widgets={}
local noop=function()end
local function Widget(parent)
    local f={parent=parent,shown=true,scripts={},scale=1,w=124,h=124,alpha=1}
    setmetatable(f,{__index=function(_,k)return type(k)=="string" and k:match("^[A-Z]") and noop or nil end})
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetParent()return self.parent end
    function f:SetParent(v)self.parent=v end
    function f:GetFrameLevel()return 1 end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:SetScale(v)self.scale=v end
    function f:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1)end
    function f:GetRight()return 500 end
    function f:SetPoint(...)self.point={...}end
    function f:GetCenter()return self.cx or 450,self.cy or 210 end
    function f:Show()self.shown=true end
    function f:Hide()self.shown=false end
    function f:IsShown()return self.shown end
    function f:SetShown(v)self.shown=v end
    function f:EnableMouse(v)self.mouse=v end
    function f:StartMoving()self.moving=true end
    function f:StopMovingOrSizing()self.moving=false end
    function f:SetText(v)self.text=v end
    function f:SetAlpha(v)self.alpha=v end
    function f:CreateTexture()return Widget(self)end
    widgets[#widgets+1]=f;return f
end
UIParent=Widget();UIParent:SetSize(1000,600)
Minimap=Widget(UIParent);Minimap:SetSize(160,160)
local hud=Widget(UIParent)
CreateFrame=function(_,_,parent)return Widget(parent)end
ns.DuelHUD.GetRegularNotificationAnchor=function()return hud end
ns.Style={Text=function(parent,text)local f=Widget(parent);f:SetText(text);return f end}
ns.Motion={Stop=noop,Fade=function(f,v)f:SetAlpha(v)end,Value=function(k,_,v,_,apply)apply(k,v)end,Loop=function(k,_,apply)apply(k,.3)end}
local savedX,savedY,saves=.45,.35,0
ns.Settings.GetVisualLayout=function(key)assert(key=="boundaryCompass");return savedX,savedY,1 end
ns.Settings.ClampVisualLayout=function(x,y,scale,w,h,bw,bh)
    assert(w==1000 and h==600 and bw==124 and bh==138);return x,y,scale
end
ns.Settings.SetVisualLayout=function(key,x,y,scale)
    assert(key=="boundaryCompass" and scale==1);savedX,savedY=x,y;saves=saves+1
end
local geographicReads=0
C_Minimap={GetViewRadius=function()geographicReads=geographicReads+1;return 100 end}
GetCVar=function()geographicReads=geographicReads+1;return "0"end
prefs.boundaryEnabled=true;prefs.boundaryScale=1
State({scope="LOCAL",state="idle"})
assert(loadfile("addon/DuelsReimagined/UI/DuelBoundaryUI.lua"))("DuelsReimagined",ns)
assert(B.TogglePreview())
local U=ns.DuelBoundaryUI
local compass,mapOverlay,caption
for _,v in ipairs(widgets) do
    if v.parent==hud and v.scripts.OnDragStart then compass=v end
    if v.parent==Minimap then mapOverlay=v end
end
assert(compass and compass.shown and not compass.mouse and mapOverlay and mapOverlay.shown)
local visibleDots=0
for _,v in ipairs(widgets) do
    if v.parent==mapOverlay and v.text=="PREVIEW" then caption=v
    elseif v.parent==mapOverlay and v.shown then visibleDots=visibleDots+1 end
end
assert(caption and caption.shown and visibleDots>10 and geographicReads==0)
prefs.boundaryCompass=false;B.Refresh()
assert(compass.parent==UIParent and compass.shown and compass.mouse)
compass.scripts.OnDragStart();assert(compass.moving)
compass.cx,compass.cy=650,270
Tick();assert(compass.moving and saves==0)
compass.scripts.OnDragStop()
assert(not compass.moving and saves==1 and savedX==.65 and savedY==.45)
B.Refresh();assert(compass.point[4]==650 and compass.point[5]==270)
prefs.boundaryCompass=true;B.Refresh();assert(compass.parent==hud and not compass.mouse)
prefs.boundaryCompass=false;B.Refresh();assert(compass.point[4]==650 and compass.point[5]==270)
compass.scripts.OnDragStart()
Event("PLAYER_REGEN_DISABLED")
assert(not compass.shown and not compass.mouse and not compass.moving and saves==1 and not mapOverlay.shown)
assert(U.GetDiagnosticResources().dragging==0 and U.GetDiagnosticResources().visible==0)
hud:Hide();assert(B.TogglePreview());assert(compass.shown and compass.parent==UIParent)
prefs.boundaryShowCompass=false;B.Refresh();assert(not compass.shown and mapOverlay.shown)
prefs.boundaryShowCompass=true;B.Refresh()
assert(B.TogglePreview() and not mapOverlay.shown and not compass.shown)
Accept(6);assert(compass.shown and not compass.mouse and not caption.shown and geographicReads>0)
State({scope="LOCAL",state="idle"})
assert(not compass.shown and not mapOverlay.shown and not f.scripts.OnUpdate)
print("Duel boundary UI mock: PASS (detached preview drag, saved reattach, map sample, no geographic reads, live click-through, cleanup)")
