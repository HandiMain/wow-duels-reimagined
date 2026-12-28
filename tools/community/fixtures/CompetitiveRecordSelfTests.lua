local _,ns=...
-- Offline-only regression fixtures against the actual shipped engines.
-- Access private rating helpers using ordinary Lua 5.1 debug introspection
-- in CI only. No production test hooks, alternate rating engine or live writes.
local T={}
local function Upvalue(fn,want)
    for i=1,255 do
        local name,value=debug.getupvalue(fn,i)
        if not name then break end
        if name==want then return value end
    end
    error("Missing offline test upvalue: "..want)
end
local function Copy(t)
    local out={}
    for k,v in pairs(t) do out[k]=type(v)=="table" and Copy(v) or v end
    return out
end
local function EqualSaved(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not EqualSaved(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end

function T.Rating(emit)
    local P=assert(ns.RatingEngine)
    local Replay=assert(Upvalue(P.ReplaySimulated,"Replay"))
    local Player=assert(Upvalue(Replay,"Player"))
    local Step=assert(Upvalue(Replay,"Step"))
    local Expected=assert(Upvalue(Step,"Expected"))
    local K=assert(Upvalue(Step,"K"))
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local a,b,c="Player-1-AAA","Player-2-BBB","Player-3-CCC"
    local function Equal(x,y)
        if type(x)~=type(y) then return false end
        if type(x)~="table" then return x==y end
        for k,v in pairs(x) do if not Equal(v,y[k]) then return false end end
        for k in pairs(y) do if x[k]==nil then return false end end
        return true
    end
    for _,client in ipairs({"forever","retail"}) do
        local function Record(n,w,l)
            local x,y=w,l;if y<x then x,y=y,x end
            local s="a-"..n..":b-"..n
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..x.."|"..y.."|"..s,
                player1=x,player2=y,winner=w,loser=l,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,x,y,x==w and "won" or "lost","1"},"|"),
                statement2=table.concat({"1",client,s,y,x,y==w and "won" or "lost","2"},"|")}
        end
        local function Fixture()
            local l=assert(ns.MatchLedger.OpenSimulated(client));local t={}
            local function Add(r,at) assert(l.Insert(r));t[r.id]=at end
            local function Replay() return assert(P.ReplaySimulated(client,l.Save(),t)) end
            return l,t,Add,Replay
        end
        Case(client.." empty ledger no fabricated players",function()
            local _,_,_,replay=Fixture();local s=replay();assert(#s.standings==0 and s.matched==0 and not s.rankEligible)
        end)
        Case(client.." equal rating win and loss",function()
            local _,_,add,replay=Fixture();add(Record(1,a,b),10);local s=replay()
            assert(s.players[a].rating==1520 and s.players[b].rating==1480 and s.changes[1].expectedWin==5000)
        end)
        Case(client.." stronger opponent gives larger reward",function()
            local w,l=Player(),Player();w.rating=1300;l.rating=1700
            local g,d,p=Step(w,l);assert(g==36 and d==36 and p==909)
            w,l=Player(),Player();w.rating=1700;l.rating=1300;g,d=Step(w,l);assert(g==4 and d==4)
        end)
        Case(client.." placement adjustment ends after ten",function()
            local w,l=Player(),Player();w.games=9;l.games=10;local g,d=Step(w,l);assert(g==20 and d==12)
            assert(K(w.games)==24 and K(l.games)==24)
            local _,_,add,replay=Fixture();for i=1,10 do add(Record(i,a,b),i) end
            local s=replay();assert(s.players[a].games==10 and not s.standings[1].provisional)
        end)
        Case(client.." chronology and tie-break independent of insertion",function()
            local _,_,x,rx=Fixture();local _,_,y,ry=Fixture();local r1,r2,r3=Record(1,a,b),Record(2,b,c),Record(3,c,a)
            x(r1,20);x(r2,10);x(r3,20);y(r3,20);y(r2,10);y(r1,20)
            local s=rx();assert(Equal(s,ry()) and s.changes[1].id==r2.id and s.changes[2].id<s.changes[3].id)
        end)
        Case(client.." delayed earlier match triggers full replay",function()
            local _,_,add,replay=Fixture();local early,late=Record(1,a,b),Record(2,b,c)
            add(late,20);local before=replay();add(early,10);local after=replay()
            assert(after.changes[1].id==early.id and before.changes[1].winnerBefore~=after.changes[2].winnerBefore)
            local _,_,add2,replay2=Fixture();add2(early,10);add2(late,20);assert(Equal(after,replay2()))
        end)
        Case(client.." disputed match removed on replay",function()
            local l,_,add,replay=Fixture();local r=Record(1,a,b);add(r,10);add(Record(2,b,c),20)
            assert(l.Insert(Record(1,b,a)));local s=replay();assert(s.disputed==1 and s.matched==1 and s.players[a]==nil and s.players[b].rating==1520)
        end)
        Case(client.." missing invalid or unknown chronology rejected",function()
            local l,t,add=Fixture();local r=Record(1,a,b);add(r,10);local saved=l.Save()
            assert(not P.ReplaySimulated(client,saved,{}));t[r.id]=0;assert(not P.ReplaySimulated(client,saved,t))
            t[r.id]=1.5;assert(not P.ReplaySimulated(client,saved,t));t[r.id]=math.huge;assert(not P.ReplaySimulated(client,saved,t))
            t[r.id]=10;t.extra=20;assert(not P.ReplaySimulated(client,saved,t))
        end)
        Case(client.." duplicate ledger input cannot increase rating",function()
            local l,_,add,replay=Fixture();local r=Record(1,a,b);add(r,10);local s=replay();assert(not l.Insert(r) and Equal(s,replay()))
        end)
        Case(client.." scope client and corrupted evidence rejected",function()
            local l,t,add=Fixture();local r=Record(1,a,b);add(r,10);local saved=l.Save()
            assert(not P.ReplaySimulated(client=="forever" and "retail" or "forever",saved,t))
            saved.scope="LOCAL";assert(not P.ReplaySimulated(client,saved,t));saved.scope="SIMULATED"
            saved.entries[r.id][1].winner=b;assert(not P.ReplaySimulated(client,saved,t))
        end)
        Case(client.." replay snapshots and source independent",function()
            local l,t,add,replay=Fixture();local r=Record(1,a,b);add(r,10);local saved=l.Save();local s=assert(P.ReplaySimulated(client,saved,t))
            s.players[a].rating=999;s.changes[1].gain=0;assert(Equal(replay(),assert(P.ReplaySimulated(client,saved,t))))
        end)
        Case(client.." integer expectation symmetry and bounds",function()
            local last=0
            for d=-1000,1000 do local p=Expected(d,0);assert(p>=last and p+Expected(0,d)==10000 and p>=99 and p<=9901);last=p end
        end)
    end
    Case("live rating remains disabled",function()local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)end)
    return passed,failed
end

function T.Ledger(emit)
    local P=assert(ns.MatchLedger)
    local Open=P.OpenSimulated
    emit=type(emit)=="function" and emit or function() end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local function Record(client,n,reverse,cycle)
        local a,b="Player-1-AAA","Player-2-BBB"
        local session="alpha-"..n..":beta-"..n
        local x,y=reverse and "lost" or "won",reverse and "won" or "lost"
        local r={scope="SIMULATED",version="1",client=client,session=session,
            id=client.."|"..a.."|"..b.."|"..session,player1=a,player2=b,
            winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
            statement1=table.concat({"1",client,session,a,b,x,tostring(cycle or 7)},"|"),
            statement2=table.concat({"1",client,session,b,a,y,"12"},"|")}
        return assert(ns.ResultConfirmation.ValidateSimulatedRecord(r))
    end
    local function Equal(a,b)
        if type(a)~=type(b) then return false end
        if type(a)~="table" then return a==b end
        for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
        for k in pairs(b) do if a[k]==nil then return false end end
        return true
    end
    for _,client in ipairs({"forever","retail"}) do
        Case(client.." insert and canonical data",function()
            local d=assert(Open(client));local r=Record(client,1);assert(d.Insert(r))
            local s=d.Snapshot();assert(#s.matched==1 and #s.disputed==0 and Equal(s.matched[1],r) and not s.rankEligible)
        end)
        Case(client.." duplicate insert idempotent",function()
            local d=assert(Open(client));local r=Record(client,1);assert(d.Insert(r));local ok,why=d.Insert(r)
            assert(not ok and why=="duplicate" and #d.Snapshot().matched==1)
        end)
        Case(client.." late conflicting record excludes match",function()
            local d=assert(Open(client));local r=Record(client,1);assert(d.Insert(r));assert(d.Insert(Record(client,1,true)))
            local s=d.Snapshot();assert(#s.matched==0 and #s.disputed==1 and #s.disputed[1].evidence==2)
            assert(not d.Insert(r));assert(#d.Snapshot().disputed==1)
        end)
        Case(client.." deterministic merge order and bounded disputes",function()
            local a,b,c=Record(client,1),Record(client,1,true),Record(client,1,false,8)
            local x,y=assert(Open(client)),assert(Open(client));x.Insert(a);x.Insert(b);x.Insert(c)
            y.Insert(c);y.Insert(b);y.Insert(a);assert(Equal(x.Save(),y.Save()))
            assert(#x.Snapshot().disputed[1].evidence==2)
        end)
        Case(client.." save reopen and duplicate protection",function()
            local d=assert(Open(client));local r=Record(client,1);d.Insert(r);d.Insert(Record(client,2))
            d.Insert(Record(client,2,true));local saved=d.Save();local reopened=assert(Open(client,saved))
            assert(Equal(saved,reopened.Save()) and not reopened.Insert(r));assert(#reopened.Snapshot().disputed==1)
        end)
        Case(client.." corrupt or future storage preserved",function()
            local d=assert(Open(client));d.Insert(Record(client,1));local saved=d.Save();saved.version=2
            local before=Copy(saved);assert(not Open(client,saved) and Equal(saved,before))
            saved.version=1;saved.entries.bad={};before=Copy(saved);assert(not Open(client,saved) and Equal(saved,before))
        end)
        Case(client.." corrupted statements and derived fields rejected",function()
            local d=assert(Open(client));local r=Record(client,1);r.winner=r.loser;assert(not d.Insert(r))
            r=Record(client,1);r.statement2=r.statement1;assert(not d.Insert(r));assert(#d.Snapshot().matched==0)
        end)
        Case(client.." live and cross client isolation",function()
            local d=assert(Open(client));local other=client=="forever" and "retail" or "forever"
            assert(not d.Insert(Record(other,1)));local r=Record(client,1);r.scope="LOCAL";assert(not d.Insert(r))
            local q=assert(Open(other));q.Insert(Record(other,1));assert(not Open(client,q.Save()))
        end)
        Case(client.." snapshot and storage alias isolation",function()
            local d=assert(Open(client));local r=Record(client,1);d.Insert(r);r.winner="changed"
            local saved=d.Save();local reopened=assert(Open(client,saved));saved.entries[r.id][1].winner="changed"
            local s=reopened.Snapshot();s.matched[1].winner="changed";assert(reopened.Snapshot().matched[1].winner~= "changed")
            assert(d.Snapshot().matched[1].winner~= "changed")
        end)
        Case(client.." capacity rejects without eviction",function()
            local d=assert(Open(client,nil,1));d.Insert(Record(client,1));local before=d.Save()
            local ok,why=d.Insert(Record(client,2));assert(not ok and why=="capacity" and Equal(before,d.Save()))
            assert(d.Insert(Record(client,1,true)) and #d.Snapshot().disputed==1)
        end)
        Case(client.." stable listing across insert order",function()
            local a,b=Record(client,1),Record(client,2);local x,y=assert(Open(client)),assert(Open(client))
            x.Insert(a);x.Insert(b);y.Insert(b);y.Insert(a);assert(Equal(x.Snapshot(),y.Snapshot()))
            -- Multiple segments: flat save/compact parity, targeted ID lists,
            -- cross-segment rejected batch and late correction stay atomic.
            local rows={}
            for i=3,130 do rows[#rows+1]=Record(client,i) end
            assert(x.MergeBatch(rows))
            for i=#rows,1,-1 do assert(y.Insert(rows[i])) end
            assert(Equal(x.Save(),y.Save()) and Equal(x.SaveCompact(),y.SaveCompact()))
            local before=x.Save()
            local all,used={},0
            for g=1,P.GetSegmentCount() do
                local ids=assert(x.ListSegmentIDs(g))
                if #ids>0 then used=used+1 end
                for _,id in ipairs(ids) do
                    local h=1
                    for i=1,#id do h=(h*131+id:byte(i))%2147483647 end
                    assert(g==((h*131)%2147483647)%128+1 and not all[id])
                    all[id]=true
                end
                ids[1]="changed" -- no mutable index escapes
            end
            assert(used>1 and #x.ListIDs()==130 and not x.ListSegmentIDs(0))
            for _,id in ipairs(x.ListIDs()) do assert(all[id]) end
            local compact=assert(P.OpenCompactSimulated(client,x.SaveCompact()))
            assert(Equal(before,compact.Save()))
            local capped=assert(Open(client,before,131))
            local ok,why=capped.MergeBatch({Record(client,1,true),Record(client,131),Record(client,132)})
            assert(not ok and why=="capacity" and Equal(capped.Save(),before))
            assert(capped.MergeBatch({Record(client,1,true),Record(client,131)}))
            assert(#capped.Snapshot().disputed==1 and #capped.ListIDs()==131)
            assert(Equal(capped.ReadVariants(a.id),assert(Open(client,capped.Save())).ReadVariants(a.id)))
        end)
        Case(client.." invalid persisted variant order rejected",function()
            local d=assert(Open(client));local r=Record(client,1);d.Insert(r);d.Insert(Record(client,1,true))
            local saved=d.Save();local v=saved.entries[r.id];v[1],v[2]=v[2],v[1];assert(not Open(client,saved))
        end)
    end
    Case("live ledger remains disabled",function()
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
        s.state="changed";assert(P.GetSnapshot().state=="disabled")
    end)
    return passed,failed
end

function T.History(emit)
    local P=assert(ns.PersonalHistory)
    local PAGE=128
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    for _,client in ipairs({"forever","retail"}) do
        local a,b,c="Player-1-AAA","Player-2-BBB","Player-3-CCC"
        local function Fixture(cap)
            local ledger=assert(ns.MatchLedger.OpenSimulated(client))
            return assert(P.OpenSimulated(client,a,ledger,nil,cap)),ledger
        end
        local function R(n,out,peer)
            return {scope="SIMULATED",client=client,id=n,kind="standard",opponent=peer and {guid=peer} or nil,
                acceptedAt=10,endedAt=20,outcome=out,endType=(out=="fled" or out=="they_fled") and "retreat" or "knockout",
                reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
        end
        local function Agreement(n)
            return {scope="SIMULATED",state="candidate",candidate=true,rankEligible=false,session="alpha-"..n..":beta-"..n}
        end
        local function Record(n,reverse,cycle)
            local ag=Agreement(n);local x,y=reverse and "lost" or "won",reverse and "won" or "lost"
            local s=ag.session
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,a,b,x,tostring(cycle or n)},"|"),
                statement2=table.concat({"1",client,s,b,a,y,"12"},"|")}
        end
        Case(client.." empty history has no invented win rate",function()
            local d=Fixture();local s=d.Snapshot();assert(s.overall.total==0 and s.overall.winRate==nil and s.categories.ranked.total==0)
        end)
        Case(client.." ordinary duels need no peer addon",function()
            local d=Fixture();assert(d.Observe("run",R(1,"won",b)));assert(d.Observe("run",R(2,"lost",b)))
            local s=d.Snapshot();assert(s.overall.wins==1 and s.overall.losses==1 and s.overall.winRate==0.5 and s.categories.unranked.total==2)
        end)
        Case(client.." explicit practice is isolated and durable",function()
            local d,l=Fixture();local r=R(1,"won",b);r.duelMode="practice";r.rankReason="practice_selected"
            assert(not d.Observe("run",r,Agreement(1)))
            assert(d.Observe("run",r));local saved=d.Save()
            local reopened=assert(P.OpenSimulated(client,a,l,saved))
            local snap=reopened.Snapshot()
            assert(snap.categories.practice.wins==1 and snap.overall.total==1 and not snap.history[1].matchID)
            assert(snap.history[1].rankReason=="practice_selected")
        end)
        Case(client.." retreats and unknown outcomes",function()
            local d=Fixture();d.Observe("run",R(1,"they_fled",b));d.Observe("run",R(2,"fled",b))
            local r=R(3,"won",b);r.finishObserved=false;d.Observe("run",r);local s=d.Snapshot().overall
            assert(s.total==3 and s.wins==1 and s.losses==1 and s.unknown==1 and s.fled==1 and s.theyFled==1 and s.winRate==0.5)
        end)
        Case(client.." streaks stop at losses and uncertainty",function()
            local d=Fixture();for i,out in ipairs({"won","won","lost","won","unknown","won"}) do d.Observe("run",R(i,out,b)) end
            local s=d.Snapshot().overall;assert(s.currentStreak==1 and s.bestStreak==2)
        end)
        Case(client.." GUID head to head and unresolved identity",function()
            local d=Fixture();d.Observe("run",R(1,"won",b));d.Observe("run",R(2,"lost",c));d.Observe("run",R(3,"won"))
            local s=d.Snapshot();assert(s.overall.total==3 and s.opponents[b].wins==1 and s.opponents[c].losses==1)
        end)
        Case(client.." cycle duplicate and separate runs",function()
            local d=Fixture();local r=R(1,"won",b);assert(d.Observe("run1",r));assert(not d.Observe("run1",r))
            assert(not d.Observe("run1",R(1,"lost",b)));assert(d.Observe("run2",r));assert(d.Snapshot().overall.total==2)
        end)
        Case(client.." matched candidate never double counted",function()
            local d,l=Fixture();assert(d.Observe("run",R(1,"won",b),Agreement(1)));assert(d.Snapshot().categories.pending.total==1)
            assert(l.Insert(Record(1)));local s=d.Snapshot();assert(s.categories.matched.total==1 and s.overall.total==1 and s.categories.ranked.total==0)
            assert(not d.Observe("other",R(1,"won",b),Agreement(1)))
        end)
        Case(client.." late dispute reclassifies without rewriting local observation",function()
            local d,l=Fixture();d.Observe("run",R(1,"won",b),Agreement(1));l.Insert(Record(1));l.Insert(Record(1,true))
            local s=d.Snapshot();assert(s.categories.disputed.total==1 and s.categories.matched.total==0 and s.overall.wins==1 and s.categories.ranked.total==0)
        end)
        Case(client.." unmatched statement cannot claim confirmation",function()
            local d,l=Fixture();d.Observe("run",R(1,"won",b),Agreement(1));l.Insert(Record(1,false,2))
            assert(d.Snapshot().categories.disputed.total==1)
        end)
        Case(client.." client, character and scope isolation",function()
            local d,l=Fixture();d.Observe("run",R(1,"won",b));local other=assert(P.OpenSimulated(client,c,l));assert(other.Snapshot().overall.total==0)
            local r=R(2,"won",b);r.scope="LOCAL";assert(not d.Observe("run",r));r.scope="SIMULATED";r.client=client=="forever" and "retail" or "forever";assert(not d.Observe("run",r))
        end)
        Case(client.." death duels and invalid durations excluded",function()
            local d=Fixture();local r=R(1,"won",b);r.kind="death_duel";assert(not d.Observe("run",r));r.kind="standard";r.endedAt=1;assert(not d.Observe("run",r));assert(d.Snapshot().overall.total==0)
        end)
        Case(client.." copy isolation and capacity",function()
            local d=Fixture(1);local r=R(1,"won",b);d.Observe("run",r);r.outcome="lost";local s=d.Snapshot();s.history[1].outcome="lost";s.overall.wins=0
            assert(not d.Observe("run",R(2,"lost",b)));assert(d.Snapshot().overall.wins==1 and d.Snapshot().history[1].outcome=="won")
            assert(not d.SaveCompact())
            local localHistory=assert(P.OpenLocal(client,a,nil,3))
            local r1=R(1,"won",b);r1.scope="LOCAL";r1.observedAt=1000
            r1.opponent.display="Rival";r1.opponent.metadata={scope="LOCAL",guid=b,name="Rival",fullName="Rival-Realm",realm="Realm",class="MAGE",faction="Alliance"}
            local ag=Agreement(1);ag.scope="PEER"
            assert(localHistory.Observe("run-1",r1,ag))
            local r2=R(2,"fled",b);r2.scope="LOCAL";r2.duelMode="practice";r2.rankReason="practice_selected"
            assert(localHistory.Observe("run-1",r2))
            local r3=R(1,"won");r3.scope="LOCAL";r3.finishObserved=false;r3.endReason="finish_not_observed"
            assert(localHistory.Observe("run-2",r3))
            local plain,packed=localHistory.Save(),localHistory.SaveCompact()
            assert(packed.version==2 and packed.observations[1].session==ag.session and not packed.observations[1].result.scope)
            assert(plain.observations[1].agreement and plain.observations[1].result.opponent.metadata)
            local reopened=assert(P.OpenLocal(client,a,packed,3))
            assert(EqualSaved(plain,reopened.Save()) and EqualSaved(localHistory.Snapshot(),reopened.Snapshot()))
            local before=reopened.Snapshot()
            assert(before.overall.total==3 and before.overall.wins==1 and before.overall.losses==1 and before.overall.unknown==1)
            assert(before.categories.pending.total==1 and before.history[1].statement and before.history[1].class=="MAGE")
            assert(before.history[1].realm==(client=="retail" and "Realm" or nil))
            local ok,why=reopened.Observe("run-1",r1,ag);assert(not ok and why=="duplicate")
            ok,why=reopened.Observe("run-3",r1,ag);assert(not ok and why=="duplicate_session")
            ok,why=reopened.Observe("run-3",r2);assert(not ok and why=="capacity")
            assert(not P.OpenLocal(client,c,packed) and not P.OpenLocal(client,a,packed,2))
            assert(not P.OpenSimulated(client,a,assert(ns.MatchLedger.OpenSimulated(client)),packed))
            packed.observations[1].result.scope="LOCAL";assert(not P.OpenLocal(client,a,packed))
            packed=reopened.SaveCompact();packed.observations[2].session=ag.session;assert(not P.OpenLocal(client,a,packed))
            packed=reopened.SaveCompact();packed.observations[2]=nil;assert(not P.OpenLocal(client,a,packed))
            packed=reopened.SaveCompact();packed.observations[1].result.extra=true;assert(not P.OpenLocal(client,a,packed))
            packed=reopened.SaveCompact();packed.observations[1].result.opponent.metadata.extra=true;assert(not P.OpenLocal(client,a,packed))
            assert(EqualSaved(plain,reopened.Save()))
            local paged=reopened.SavePaged()
            local p=assert(P.OpenLocal(client,a,paged,3))
            assert(EqualSaved(plain,p.Save()) and EqualSaved(before,p.Snapshot()))
            assert(EqualSaved(p.ReadLocalPage(1).history,before.history) and not p.ReadLocalPage(2))
            assert(p.GetCount()==3 and p.GetRunAt(3)=="run-2" and not p.GetRunAt(4))
            assert(not P.OpenLocal(client,c,paged) and not P.OpenLocal(client,a,paged,2))
            assert(not P.OpenSimulated(client,a,assert(ns.MatchLedger.OpenSimulated(client)),paged))
            paged.count=4;assert(not P.OpenLocal(client,a,paged))
            paged=p.SavePaged();paged.pages[2]={};assert(not P.OpenLocal(client,a,paged))
            paged=p.SavePaged();paged.pages[1][2]=nil;assert(not P.OpenLocal(client,a,paged))
            paged=p.SavePaged();paged.pages[1][1].extra=true;assert(not P.OpenLocal(client,a,paged))
            paged=p.SavePaged();paged.pages[1][1].result.scope="LOCAL";assert(not P.OpenLocal(client,a,paged))
            local empty=assert(P.OpenLocal(client,a))
            assert(empty.SavePaged().count==0 and #empty.SavePaged().pages==0)
            assert(assert(P.OpenLocal(client,a,empty.SavePaged())).ReadLocalPage(1).total==0)
            -- A winning streak and a session can cross page boundaries.
            local many=assert(P.OpenLocal(client,a,nil,PAGE+1))
            for i=1,PAGE+1 do
                local x=R(i,"won",b);x.scope="LOCAL"
                assert(many.Observe(i==PAGE+1 and "run-2" or "run-1",x))
            end
            local full=many.SavePaged()
            assert(#full.pages==2 and #full.pages[1]==PAGE and #full.pages[2]==1)
            local reopenedMany=assert(P.OpenLocal(client,a,full,PAGE+1))
            assert(EqualSaved(many.Snapshot(),reopenedMany.Snapshot()))
            assert(reopenedMany.Snapshot().overall.bestStreak==PAGE+1)
            local tail=assert(reopenedMany.ReadLocalPage(2))
            assert(#tail.history==1 and tail.history[1].run=="run-2")
            tail.history[1].outcome="lost";assert(reopenedMany.ReadLocalPage(2).history[1].outcome=="won")
            full.pages[2][1]=full.pages[1][1];assert(not P.OpenLocal(client,a,full))
        end)
    end
    Case("live history remains disabled",function()
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible);s.state="changed";assert(P.GetSnapshot().state=="disabled")
    end)
    return passed,failed
end

return T
