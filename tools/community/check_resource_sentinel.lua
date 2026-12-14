-- Offline resource accounting. No WoW API or memory-leak verdict.
local ns={Client={Kind=function()return "forever" end,IsRetail=function()return false end}}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/DiagnosticAudit.lua"))("DuelsReimagined",ns)
local A=ns.DiagnosticAudit
local t,combat,inside,shown,profiler=100,false,false,false,false
local groupRevision=1
local timers,active,subs,regions=1,0,2,10
local unavailable=false
local scans=0
local memoryCalls=0
GetTime=function()return t end
InCombatLockdown=function()return combat end
IsInInstance=function()return inside end
UpdateAddOnMemoryUsage=function()memoryCalls=memoryCalls+1 end
GetAddOnMemoryUsage=function()return 10000 end
ns.Diagnostics={IsRunning=function()return scans>0 end}
ns.PerformanceInspector={IsActive=function()return profiler end}
ns.DuelDetection={GetSnapshot=function()return {scope="LOCAL",state="idle"}end,
    GetDiagnosticResources=function()return {timers=timers,subscriptions=subs}end}
ns.Group={GetSnapshot=function()return {complete=true,mode="solo",revision=groupRevision}end,
    GetDiagnosticResources=function()return {subscriptions=1}end}
ns.Motion={GetRuntimeState=function()return {active=active,driver=active>0}end}
ns.CombatRecorder={GetResources=function()
    if unavailable then error("fixture owner unavailable") end
    return {active=false,timers=0,automaticSubscriptions=1,subscriptions=0}
end}
local function Node()
    return {IsShown=function()return shown end,IsVisible=function()return false end,
        GetNumRegions=function()return regions end,GetChildren=function()end}
end
DuelsReimaginedWindow=Node()
A.RegisterUIRoot("Studio",DuelsReimaginedWindow)
local v,complete,c=A.Resources()
assert(v["DuelDetection.timers"]==1 and v["Motion.active"]==0 and v["CombatRecorder.automaticSubscriptions"]==1)
assert(not complete and c.uiKey and c.pageCounts["UI/Studio.regions"]==10)
assert(A.ResourceHealth()=="SKIP" and memoryCalls==0)
combat=true;assert(not A.TakeResourceSnapshot());combat=false
inside=true;assert(not A.TakeResourceSnapshot());inside=false
shown=true;assert(not A.TakeResourceSnapshot());shown=false
profiler=true;assert(not A.TakeResourceSnapshot());profiler=false
scans=1;assert(not A.TakeResourceSnapshot());scans=0
assert(A.TakeResourceSnapshot())
assert(not A.TakeResourceSnapshot(),"sample throttle")
regions=12;timers=2;active=1;t=t+15
assert(A.TakeResourceSnapshot());assert(A.ResourceHealth()=="SKIP","one comparison is inconclusive")
regions=14;timers=3;t=t+15
assert(A.TakeResourceSnapshot())
local status,detail=A.ResourceHealth()
assert(status=="WARN" and detail:find("repeated allocation growth",1,true)
    and detail:find("DuelDetection.timers",1,true) and detail:find("retained above warm baseline",1,true))
assert(detail:find("UI/Studio.regions",1,true))
assert(memoryCalls==0,"no implicit memory refresh")
-- A cold root changes coverage; never compare it as repeated growth.
DuelsReimaginedPlayerCard=Node()
timers=1;active=0;t=t+15
assert(A.TakeResourceSnapshot())
local status,detail=A.ResourceHealth()
assert(status=="SKIP" and detail:find("Constructed UI scope changed",1,true))
assert(not detail:find("repeated allocation growth",1,true))
unavailable=true;t=t+15
assert(A.TakeResourceSnapshot());assert(A.ResourceReport():find("CombatRecorder",1,true))
groupRevision=2;t=t+15;assert(not A.TakeResourceSnapshot(),"group context changed")
A.ResetResourceSentinel();assert(A.ResourceHealth()=="SKIP")
assert(A.TakeResourceSnapshot())
-- One-time pool allocation does not produce a repeated-growth warning.
regions=18;t=t+15;assert(A.TakeResourceSnapshot())
t=t+15;assert(A.TakeResourceSnapshot())
local status,detail=A.ResourceHealth()
assert(status=="SKIP" and detail:find("allocation plateau",1,true))
for i=1,8 do t=t+15;assert(A.TakeResourceSnapshot())end
assert(A.ResourceReport():find("Snapshots retained: 5/5",1,true))
assert(A.ResourceReport():find("allocation plateau",1,true),"warm baseline retained")
assert(memoryCalls==0)
assert(A.SampleResourceMemory() and memoryCalls==1)
assert(not A.SampleResourceMemory(),"reuse memory sample throttle")
assert(A.ResourceReport():find("No leak verdict",1,true))
-- Standalone registered UI roots must count, including hidden effects.
A.RegisterUIRoot("Standalone effect",Node())
local counts,_,coverage=A.Resources()
assert(coverage.pageCounts["UI/Standalone effect.frames"]==1)
assert(counts.frames>=2)
local models,activeModels,tickets,updates=0,0,0,0
ns.SpectatorIntro={GetDiagnosticResources=function()return {models=models,activeModels=activeModels,maskedRows=0}end}
ns.OptionsPreview={GetDiagnosticResources=function()return {returnTickets=tickets,animation=0}end}
ns.ActionWheel={GetDiagnosticResources=function()return {updates=updates,visible=false}end}
A.ResetResourceSentinel();t=t+15;assert(A.TakeResourceSnapshot())
models=2;t=t+15;assert(A.TakeResourceSnapshot())
t=t+15;assert(A.TakeResourceSnapshot())
local state,detail=A.ResourceHealth()
assert(state=="SKIP" and detail:find("SpectatorIntro.models",1,true) and detail:find("allocation plateau",1,true))
activeModels,tickets,updates=1,1,1;t=t+15;assert(A.TakeResourceSnapshot())
t=t+15;assert(A.TakeResourceSnapshot())
state,detail=A.ResourceHealth()
assert(state=="WARN" and detail:find("OptionsPreview.returnTickets",1,true)
    and detail:find("ActionWheel.updates",1,true) and detail:find("SpectatorIntro.activeModels",1,true))
print("Resource sentinel: PASS (scope, quiet gates, warm baseline, repeated growth, pool plateau, unavailable owner, bounds, separate memory)")
