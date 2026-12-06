-- Offline event accounting contract, not live duel proof.
local ns={}
assert(loadfile("addon/DuelsReimagined/Core/EventAudit.lua"))("DuelsReimagined",ns)
local A=ns.EventAudit
ns.CompetitiveLifecycle={GetEventExpectation=function(r)return r.duelMode~="tournament"end}
ns.CombatRecorder={GetEventExpectation=function(r)return r.armed and true or nil end}
ns.DuelResult={GetEventExpectation=function(r)return r.visual==true end}
local function Begin(id,extra)
    local r=extra or {};r.id=id;r.scope="LOCAL";A.Begin(r)
end
local function Done(id,k) A.Mark(id,k,"attempted");A.Mark(id,k,"completed")end
assert(A.Check("history")=="SKIP")
A.Begin({id=1,scope="SIMULATED"});assert(#A.GetSnapshot()==0)
Begin(1,{armed=true,visual=true})
Done(1,"history");Done(1,"review");Done(1,"result");A.End(1)
assert(A.Check("history")=="PASS" and A.Check("review")=="PASS" and A.Check("result")=="PASS")
A.Display(1);assert(A.Check("dispatch")=="PASS")
A.Display(1);assert(A.Check("dispatch")=="WARN")
Begin(2,{duelMode="tournament"})
Done(2,"history");A.End(2)
local state,detail=A.Check("history")
assert(state=="WARN" and detail:find("unexpected operation",1,true))
assert(A.Check("review")=="PASS")
Begin(3,{armed=true,visual=true})
A.Mark(3,"history","attempted")
Done(3,"result");Done(3,"result")
A.End(3)
local _,history=A.Check("history");assert(history:find("attempt did not complete",1,true))
local _,review=A.Check("review");assert(review:find("missing attempt",1,true))
local _,result=A.Check("result");assert(result:find("duplicate operation",1,true))
Begin(3);assert(A.Check("dispatch")=="WARN")
Begin(4,{visual=true});Done(4,"history");Done(4,"result");A.End(4)
A.Mark(4,"result","completed")
assert(A.GetSnapshot()[4].operations.result.completed==1,"late stale marking ignored")
-- Deferred display is not automatically expected; no false missing claim.
assert(A.GetSnapshot()[4].displays==0)
for i=5,40 do Begin(i);Done(i,"history");A.End(i) end
local s=A.GetSnapshot();assert(#s==24 and s[1].id==17)
s[1].operations.history.completed=0
assert(A.GetSnapshot()[1].operations.history.completed==1)
A.Display(1);assert(A.Check("dispatch")=="PASS")
ns.CompetitiveLifecycle.GetEventExpectation=function()error("unknown fixture")end
Begin(41);A.End(41)
assert(A.Check("history")=="PASS")
print("Event audit: PASS (scope, missing, duplicate, incomplete, unexpected, unknown, bounded history, deferred display)")
