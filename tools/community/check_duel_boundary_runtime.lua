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
local prefs={boundaryEnabled=true,boundaryCompass=true,boundaryMinimap=true,boundaryVignette=true}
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
