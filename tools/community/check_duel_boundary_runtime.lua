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
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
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
-- Accepted native cycles do not depend on classification or peer agreement.
for i,case in ipairs({
    {kind="unclassified",direction="outgoing"},
    {kind="unclassified",direction="unknown"},
    {kind="standard",direction="incoming"},
    {kind="unclassified",rankedWidget=true},
    {kind="unclassified",duelMode="showdown"},
    {kind="unclassified",duelMode="tournament"},
    {kind="standard",duelMode="tournament"},
}) do
    local id=200+i
    case.id=id;case.opponent={guid="Player-1-A"}
    State({scope="PEER",state="accepted",active=case})
    assert(not f.scripts.OnUpdate and not paint,"remote duel cannot activate local guidance")
    State({scope="LOCAL",state="requested",challenge=case})
    assert(not f.scripts.OnUpdate and not paint,"request is not an accepted duel")
    State({scope="LOCAL",state="accepted",active=case})
    assert(f.scripts.OnUpdate and paint and paint.cycle==id and paint.distance==4)
    local reads=posReads
    case.kind="standard"
    State({scope="LOCAL",state="accepted",active=case})
    assert(posReads==reads,"reclassification must not move the estimated center")
    State({scope="LOCAL",state="idle"})
    assert(not paint and not f.scripts.OnUpdate and not next(f.events))
end
Accept(2);assert(paint.distance==4 and math.abs(paint.angle-math.pi/2)<.0001)
n,w=0,70;Tick();assert(paint.stage=="near" and paint.distance==66)
Event("DUEL_OUTOFBOUNDS");assert(paint.outside and paint.stage=="outside" and paint.radius==66)
w=0;Tick();assert(paint.stage=="outside","native warning overrides estimated distance")
Event("DUEL_INBOUNDS");assert(not paint.outside and paint.stage=="returned" and paint.returned)
now=102;Tick();assert(paint.stage=="inside" and not paint.returned)
local before=posReads
Accept(2);assert(posReads==before,"same cycle never recaptures center")
n=secret;Tick();assert(paint.distance==nil and paint.angle==nil and paint.stage=="unavailable")
Event("DUEL_OUTOFBOUNDS");assert(paint.stage=="outside" and paint.distance==nil)
n=0;map=2;Tick();assert(paint.distance==nil)
map=1;Tick();assert(paint.distance==nil,"map mismatch invalidates center permanently")
State({scope="LOCAL",state="finishing",active={id=2}});assert(not paint and not f.scripts.OnUpdate and not next(f.events))
State({scope="LOCAL",state="idle"})
-- Every native flag must be an accessible boolean. Unknown is not false.
local combatAPI,instanceAPI,accessAPI=InCombatLockdown,IsInInstance,canaccessvalue
local soundCalls=0
prefs.boundarySound=true
ns.CountdownAudio={PlayBoundary=function()soundCalls=soundCalls+1;return true end,Stop=function()end}
local function BlockedCombat()
    assert(not B.TogglePreview() and not B.IsPreviewing() and not f.scripts.OnUpdate)
    assert(not B.PreviewSound() and soundCalls==0,"unsafe combat state must not start preview or sound")
end
local function BlockedInstance()
    local reads=posReads
    Accept(100)
    assert(posReads==reads and not paint and not f.scripts.OnUpdate and not next(f.events),
        "unsafe instance state must not sample positions or start a driver")
    State({scope="LOCAL",state="idle"})
end
for _,fn in ipairs({
    function()return true end,function()return nil end,function()return 0 end,
    function()return "false" end,function()return secret end,function()error("unreadable flag")end
})do
    InCombatLockdown=fn;BlockedCombat()
    IsInInstance=fn;BlockedInstance()
end
InCombatLockdown=nil;BlockedCombat()
IsInInstance=nil;BlockedInstance()
InCombatLockdown,IsInInstance=combatAPI,instanceAPI
canaccessvalue=function(v)return v~=false end
BlockedCombat();BlockedInstance()
canaccessvalue=accessAPI
local safety=ns.RuntimeSafety;ns.RuntimeSafety=nil
BlockedCombat();BlockedInstance()
ns.RuntimeSafety=safety
assert(B.PreviewSound() and soundCalls==1,"readable false restores sound preview")
prefs.boundarySound=nil;ns.CountdownAudio=nil
-- Losing instance evidence stops an already active driver, including an
-- explicit refresh between ticks and a native boundary notification.
for index,check in ipairs({Tick,B.Refresh,function()Event("DUEL_OUTOFBOUNDS")end})do
    Accept(100+index);assert(f.scripts.OnUpdate and paint)
    IsInInstance=function()return nil end
    local reads=posReads;check()
    assert(posReads==reads and not paint and not f.scripts.OnUpdate and not next(f.events),
        "lost instance evidence must release the live sampler without another position read")
    IsInInstance=instanceAPI
    State({scope="LOCAL",state="idle"})
end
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

-- Independent movement samples: estimates do not require opponent data, and
-- a lost position, teleport or stale sample never yields predicted guidance.
local time,dist,valid,predict,flash=0,0,true,true,true
local model=B.NewModel({position=function()if valid then return dist,0,1 end end,
    match=function()end,facing=function()return 0 end,clock=function()return time end,
    predictive=function()return predict end,returnFlash=function()return flash end})
model.Begin(100);model.Sample()
time=.5;dist=48;assert(not model.Sample().predicted,"large position jump is not movement")
time=1;dist=58;local movement=model.Sample()
assert(movement.predicted and movement.trend=="outward" and movement.stage=="near" and movement.seconds<2.5)
predict=false;assert(not model.Sample().predicted)
predict=true;valid=false;assert(not model.Sample().predicted)
valid=true;time=2;dist=50;assert(not model.Sample().predicted,"never reuse stale movement")
time=2.5;dist=43;assert(model.Sample().trend=="inward")
time=3;dist=42;assert(not model.Sample().predicted)
assert(model.Cross(true));assert(model.Sample().outside and model.Sample().stage=="outside")
assert(model.Cross(false));assert(model.Sample().returned)
flash=false;assert(not model.Sample().returned)
flash=true;time=5;assert(not model.Sample().returned)
model.Stop();assert(not model.Sample())
assert(B.DistanceText({distance=28,radius=80},"meters","center",true)=="~26 m")
assert(B.DistanceText({distance=56,radius=80},"meters","both",true)=="C~51 E~22 m")
assert(B.DistanceText({distance=56,radius=80},"yards","edge",true)=="E ~24 yd")
assert(B.DistanceText({distance=88,radius=80,outside=true},"yards","center",true)=="~16 yd")
assert(B.DistanceText({distance=20,radius=80,outside=true},"yards","center",true)=="—")
assert(B.DistanceText({},"meters","both",true)=="—")
local function LocalFormat(key,...)
    return string.format(key=="C%s E%s %s" and "C%s R%s %s" or key,...)
end
local translated,canonical=B.DistanceText({distance=56,radius=80},"meters","both",true,LocalFormat,function(unit)return unit end)
assert(translated=="C~51 R~22 m" and canonical=="CENTER / EDGE")
local shown,opacity=B.Visible("adaptive",{stage="inside"});assert(shown and opacity==.28)
assert(not B.Visible("emergency",{stage="near"}))
assert(B.Visible("emergency",{stage="outside",outside=true}))
assert(B.Visible("warning",{stage="near"}) and not B.Visible("warning",{stage="inside"}))
assert(B.Visible("emergency",{preview=true,stage="inside"}))
print("Duel boundary prediction/distance: PASS (velocity, jump, stale data, native re-entry, display units, visibility)")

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
assert(U.GetDiagnosticResources().gaugeSegments==24)
prefs.boundaryPreviewScenario="outside";prefs.boundaryDistanceUnit="meters";B.Refresh()
local function Text(value)
    for _,v in ipairs(widgets) do if v.parent==compass and v.text==value then return true end end
end
assert(Text("~15 m") and Text("PREVIEW • OUTSIDE"))
prefs.boundaryPreviewScenario="return";B.Refresh();assert(Text("PREVIEW • RETURNED"))
prefs.boundaryPreviewScenario="safe";prefs.boundaryDistanceMode="both";B.Refresh()
assert(Text("C~24 E~49 m") and Text("PREVIEW • INSIDE"))
assert(geographicReads==0)
prefs.boundaryPreviewScenario="auto";prefs.boundaryDistanceUnit="yards";prefs.boundaryDistanceMode="center";B.Refresh()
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
prefs.boundaryVisibility="emergency";Accept(6);assert(not compass.shown and not caption.shown and geographicReads>0)
Event("DUEL_OUTOFBOUNDS");assert(compass.shown and not compass.mouse)
Event("DUEL_INBOUNDS");assert(compass.shown)
now=now+2;Tick();assert(not compass.shown)
State({scope="LOCAL",state="idle"})
assert(not compass.shown and not mapOverlay.shown and not f.scripts.OnUpdate)
-- Live unclassified tournament round: visible active HUD, then hidden
-- HUD fallback, then normal attachment, with no saved layout writes.
prefs.boundaryVisibility="always";prefs.boundaryCompass=true
local tournament=Widget(UIParent)
ns.DuelHUD.GetNotificationAnchor=function()return tournament end
State({scope="LOCAL",state="accepted",active={id=300,kind="unclassified",duelMode="tournament",opponent={guid="Player-1-A"}}})
assert(compass.shown and compass.parent==tournament and not compass.mouse and mapOverlay.shown)
tournament:Hide();Tick()
assert(compass.shown and compass.parent==UIParent and not compass.mouse and mapOverlay.shown)
assert(prefs.boundaryCompass==true and saves==1)
hud:Show();ns.DuelHUD.GetNotificationAnchor=function()return hud end;Tick()
assert(compass.shown and compass.parent==hud and not compass.mouse)
prefs.boundaryMinimap=false;B.Refresh()
assert(compass.shown and not mapOverlay.shown)
prefs.boundaryMinimap=true;B.Refresh()
assert(compass.shown and mapOverlay.shown)
prefs.boundaryShowCompass=false;B.Refresh()
assert(not compass.shown and mapOverlay.shown)
prefs.boundaryShowCompass=true;B.Refresh()
assert(compass.shown and mapOverlay.shown)
State({scope="LOCAL",state="idle"})
assert(not compass.shown and not mapOverlay.shown and not f.scripts.OnUpdate)
print("Duel boundary UI mock: PASS (detached preview drag, saved reattach, map sample, no geographic reads, live click-through, all live HUD anchors, cleanup)")

-- The detached preview cannot survive an automatic instance hide or
-- restart until the ordinary visibility policy permits it again.
local hidden=false
ns.DuelHUD.IsInstanceHidden=function()return hidden end
assert(B.TogglePreview() and compass.shown and mapOverlay.shown)
hidden=true;B.StopForInstance()
assert(not compass.shown and not mapOverlay.shown and not B.IsPreviewing() and not f.scripts.OnUpdate)
assert(not B.TogglePreview())
hidden=false;B.Refresh()
assert(not compass.shown and not mapOverlay.shown and not f.scripts.OnUpdate)
assert(B.TogglePreview());assert(B.TogglePreview())
print("Boundary instance suppression mock: PASS (detached preview cleanup, no restart while suppressed)")

-- The native crossing owns notifications even with all other channels off.
do
    prefs.notificationEnabled=true;prefs.notificationOutOfBounds=true
    prefs.boundaryShowCompass=false;prefs.boundaryMinimap=false;prefs.boundaryVignette=false;prefs.boundarySound=false
    local notices={}
    ns.Notifications={SetBoundaryWarning=function(cycle)notices[#notices+1]=cycle or false end}
    Accept(400,"unclassified")
    assert(f.scripts.OnUpdate)
    Event("DUEL_OUTOFBOUNDS");Event("DUEL_OUTOFBOUNDS")
    assert(#notices==1 and notices[1]==400)
    Event("DUEL_INBOUNDS");assert(#notices==2 and notices[2]==false)
    Event("DUEL_OUTOFBOUNDS");assert(#notices==3 and notices[3]==400)
    State({scope="LOCAL",state="idle"})
    assert(#notices==4 and notices[4]==false and not f.scripts.OnUpdate)
    prefs.boundaryVignette=true
    local loopDuration,apply
    ns.Motion.Loop=function(_,duration,fn)loopDuration=duration;apply=fn end
    Accept(401,"unclassified");Event("DUEL_OUTOFBOUNDS")
    assert(loopDuration==.6 and apply)
    local vignette
    for _,v in ipairs(widgets) do
        if v.shown and v.parent==UIParent and type(v.texture)=="table" then vignette=v end
    end
    assert(vignette,"visible warning vignette")
    apply(nil,.25);local high=vignette.alpha
    apply(nil,.75);assert(high>vignette.alpha and high>=.65)
    prefs.reduceMotion=true;B.Refresh()
    assert(math.abs(vignette.alpha-.65*.90)<.0001)
    State({scope="LOCAL",state="idle"})
    assert(not vignette.shown)
end
print("Boundary warning: PASS (native crossing, duplicate suppression, independent notification, stronger pulse, reduced motion)")
