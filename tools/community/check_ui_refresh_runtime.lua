-- Detached production scheduler, no live data or gameplay.
local ns={RuntimeSafety={}}
function CreateFrame()return {RegisterEvent=function()end,SetScript=function()end}end
assert(loadfile("addon/DuelsReimagined/UI/RefreshQueue.lua"))("DR",ns)
local Q=ns.UIRefresh
local safe,visible=true,true
local timers,stats={},{}
local paints,other=0,0
local A=Q.New({safe=function()return safe end,schedule=function(fn)
    local t={fn=fn};function t:Cancel()self.cancelled=true end
    timers[#timers+1]=t;return t
end,record=function(k,m,n)stats[m]=(stats[m] or 0)+n end})
A.Register("one",function()return visible end,function()paints=paints+1 end)
A.Register("two",function()return true end,function()other=other+1 end)
for i=1,100 do A.Request("one")end
assert(#timers==1 and paints==0 and stats.coalesced==99)
timers[1].fn();assert(paints==1)
timers[1].fn();assert(paints==1)
A.Request("one");A.Request("two");A.Cancel("one");timers[2].fn();assert(paints==1 and other==1)
A.Request("one");A.Run("one");assert(paints==2 and timers[3].cancelled);timers[3].fn();assert(paints==2)
visible=false;A.Request("one");assert(#timers==3 and stats.hidden==1)
visible=true;A.Request("one");safe=false;A.Suspend();assert(timers[4].cancelled);timers[4].fn();assert(paints==2)
A.Request("one");safe=true;A.Resume();timers[5].fn();assert(paints==3)
assert(Q.Same({name="a",status="ready"},{name="a",status="ready"},{"name","status"}))
assert(not Q.Same({name="a",status="ready"},{name="a",status="offline"},{"name","status"}))
-- New requests during a flush must wait for the next frame.
local B;local n=0
B=Q.New({safe=function()return true end,schedule=function(fn)local t={fn=fn};function t:Cancel()end;timers[#timers+1]=t;return t end})
B.Register("nested",function()return true end,function()n=n+1;if n==1 then B.Request("nested")end end)
B.Request("nested");timers[#timers].fn();assert(n==1);timers[#timers].fn();assert(n==2)
print("H27 queue: 100 requests -> 1 paint; cancel, stale callback, hide, combat, reentrant request and equality")

-- One failing view (including its error reporter) must not prevent siblings.
do
    local callbacks,reported,okPaint={},0,0
    local C=Q.New({safe=function()return true end,schedule=function(fn)
        callbacks[#callbacks+1]=fn;return {Cancel=function()end}
    end,error=function()reported=reported+1;error("reporter failure")end})
    C.Register("bad",function()return true end,function()error("paint failure")end)
    C.Register("good",function()return true end,function()okPaint=okPaint+1 end)
    C.Request("bad");C.Request("good");callbacks[1]()
    assert(reported==1 and okPaint==1)
end
print("H27 error isolation: PASS")

-- Exercise the exact production competitive and tournament refresh entry
-- points with minimal presentation stubs. The live modules are not loaded.
local function Source(path)
    local file=assert(io.open(path,"r"));local value=file:read("*a");file:close();return value
end
local function Extract(s,first,last)
    local a=assert(s:find(first,1,true))
    local b=last and assert(s:find(last,a+1,true)) or #s+1
    return s:sub(a,b-1)
end
local compile=loadstring or load
local root="addon/DuelsReimagined/UI/"
local competitive=Source(root.."CompetitiveUI.lua")
local tournament=Source(root.."TournamentUI.lua")
do
    local setup=[[
local U={};local ns={};local active="history";local shown=true;local opened=false
local preview={scope="LOCAL",me="self",current=1};local tournamentCard,privateCard
local pages={history={IsVisible=function()return shown end}}
local rank,paint,requests,cancels=0,0,0,0
local profile={Render=function()paint=paint+1 end};local profileId="self"
local card={Hide=function()opened=false end}
function U.IsPlayerCardOpen()return opened end
function RenderActive(force)assert(force==true);paint=paint+1;U.dataDirty=false end
function EnsureData()paint=paint+1 end
ns.Window={frame={IsShown=function()return shown end}}
ns.DuelHUD={InvalidateRank=function()rank=rank+1 end}
ns.CompetitivePreview={IsActive=function()return false end}
ns.UIRefresh={Register=function()end,Cancel=function()cancels=cancels+1 end,
 Request=function()requests=requests+1 end,Mark=function()end}
]]
    local verify=[[
U.RequestRefresh();assert(rank==1 and requests==1 and paint==0 and U.dataDirty)
U.PaintRefresh();assert(paint==1 and not U.dataDirty)
shown=false;U.RequestRefresh();assert(rank==2 and requests==1 and preview==nil and U.dataDirty)
shown=true;U.Refresh();assert(rank==3 and paint==2 and not U.dataDirty)
preview={scope="LOCAL",me="self",current=1};opened=true;privateCard=true
U.RequestRefresh();assert(rank==4 and paint==3 and requests==1)
]]
    assert(compile(setup..Extract(competitive,"function U.PaintRefresh()")..verify,"competitive refresh contract"))()
end
do
    local setup=[[
local U={};local ns={};local active="browse";local shown=true;local available=true
local root={IsVisible=function()return shown end,IsShown=function()return shown end}
local T={IsPageAvailable=function()return available end}
local layout,requests,nav,switches,maps=0,0,0,0,0
local function Layout()layout=layout+1 end
local function Switch()switches=switches+1 end
ns.TournamentSession={IsActive=function()return true end,PageFlags=function()return {browse=true}end}
ns.TournamentMeetingMap={Refresh=function()maps=maps+1 end}
ns.Navigation={RefreshSelection=function()nav=nav+1 end}
ns.UIRefresh={Register=function()end,Cancel=function()end,Mark=function()end,
 Request=function()requests=requests+1 end,Run=function()Layout()end}
]]
    local verify=[[
U.RequestRefresh();assert(requests==1 and layout==0 and nav==1 and maps==1)
U.RequestRefresh();assert(requests==2 and nav==1)
active="manage";U.RequestRefresh();assert(layout==1 and requests==2)
active="browse";U.RefreshActive();assert(layout==2 and requests==2)
shown=false;U.RequestRefresh();assert(layout==2 and requests==2)
shown=true;available=false;U.RequestRefresh();assert(switches==1 and requests==2)
]]
    assert(compile(setup..Extract(tournament,"local navSignature\n","function U.GetPageScroll()")..verify,"tournament refresh contract"))()
end
print("H27 production refresh routing: PASS (immediate rank/profile/navigation/actions, hidden/read-only paths)")

-- Visibility failures must not strand unrelated scopes or future requests.
local failVisible=false
local goodPaint=0
local jobs={}
local F=Q.New({safe=function()return true end,schedule=function(fn)local t={fn=fn};function t:Cancel()end;jobs[#jobs+1]=t;return t end})
F.Register("bad",function()if failVisible then error("visibility")end;return true end,function()error("unexpected paint")end)
F.Register("good",function()return true end,function()goodPaint=goodPaint+1 end)
F.Request("bad");F.Request("good");failVisible=true;jobs[1].fn();assert(goodPaint==1)
F.Request("good");jobs[2].fn();assert(goodPaint==2 and F.GetDiagnosticResources().pending==0)

-- A transient safety failure at flush must not strand a coalesced request.
do
    local ready=true;local jobs={};local count=0
    local C=Q.New({safe=function()return ready end,schedule=function(fn)local t={fn=fn};function t:Cancel()end;jobs[#jobs+1]=t;return t end})
    C.Register("page",function()return true end,function()count=count+1 end)
    C.Request("page");ready=false;jobs[1].fn();assert(count==0)
    ready=true;C.Request("page");assert(#jobs==2)
    jobs[2].fn();assert(count==1 and C.GetDiagnosticResources().pending==0)
end
