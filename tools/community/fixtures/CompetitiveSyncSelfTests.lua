local _,ns=...
-- Offline-only regression fixtures against the shipped synchronization APIs.
-- No game transport or persistent player data.
local T={}

T.LeaderboardSync={}
do
local P=assert(ns.LeaderboardSync)
local RULE="elo-trial-2"
local GROUPS,LIMIT=ns.MatchLedger.GetSegmentCount(),ns.MatchLedger.GetCapacity()
-- Same shared segment mapping used by the production synchronization engine.
local Group=assert(ns.MatchLedger.SegmentForID)
local function Open(client,saved,epoch)
    if epoch~=nil then return P.OpenSeasonSimulated(client,epoch,saved) end
    return P.OpenSimulated(client,saved)
end
local function Equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function T.LeaderboardSync.RunSelfTest(emit,checkpoint)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
        if checkpoint then checkpoint() end
    end
    local a,b,c="Player-1-AAA","Player-2-BBB","Player-3-CCC"
    for _,client in ipairs({"forever","retail"}) do
        local function Record(n,w,l)
            w=w or a;l=l or b;local x,y=w,l;if y<x then x,y=y,x end
            local s="a-"..n..":b-"..n
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..x.."|"..y.."|"..s,
                player1=x,player2=y,winner=w,loser=l,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,x,y,x==w and "won" or "lost","1"},"|"),
                statement2=table.concat({"1",client,s,y,x,y==w and "won" or "lost","2"},"|")}
        end
        local function Node() return assert(Open(client)) end
        local function Send(src,dst,peer)
            for _,page in ipairs(assert(src.Export("request-1"))) do assert(dst.Receive(page,peer,peer,"request-1")) end
        end
        Case(client.." offline catch-up via third peer / convergence",function()
            local x,y,z=Node(),Node(),Node();x.Observe(Record(1),10,11);y.Observe(Record(2,b,c),20,20);z.Observe(Record(3,c,a),30,31)
            Send(x,y,a);Send(y,z,b);Send(z,y,c);Send(y,x,b)
            assert(Equal(x.Save(),y.Save()) and Equal(y.Save(),z.Save()) and Equal(x.Replay(),z.Replay()) and x.Replay().matched==3)
        end)
        Case(client.." duplicates and reverse page delivery",function()
            local x,y=Node(),Node();for i=1,33 do assert(x.Observe(Record(i),i,i))end
            local pages=x.Export("q");assert(#pages==3 and #pages[1].entries==16)
            for i=#pages,1,-1 do assert(y.Receive(pages[i],a,a,"q"));local ok,why=y.Receive(pages[i],a,a,"q");assert(ok and why=="unchanged")end
            assert(Equal(x.Save(),y.Save()) and Equal(x.Replay(),y.Replay()))
        end)
        Case(client.." missing page / later retry repairs",function()
            local x,y=Node(),Node();for i=1,17 do x.Observe(Record(i),i,i)end
            local pages=x.Export("q");assert(y.Receive(pages[2],a,a,"q"));assert(y.Replay().knownMatched==1 and y.Replay().completeness=="unknown")
            assert(y.Receive(pages[1],a,a,"q"));assert(Equal(x.Save(),y.Save()))
        end)
        Case(client.." snapshot pages frozen and isolated",function()
            local x,y=Node(),Node();x.Observe(Record(1),10,10);local pages=x.Export("q");x.Observe(Record(2),20,20)
            assert(y.Receive(pages[1],a,a,"q"));pages[1].entries[1].records[1].winner="bad";assert(y.Replay().matched==1 and x.Replay().matched==2)
        end)
        Case(client.." timestamp agreement and missing evidence",function()
            local x=Node();local r=Record(1);assert(x.Observe(r));assert(x.Replay().missingTime==1 and x.Replay().matched==0)
            assert(not x.Observe(r,10,16) and not x.Observe(r,10) and not x.Observe(r,10.5,11))
            assert(x.Observe(r,10,15));local s=x.Replay();assert(s.matched==1 and s.changes[1].time==15 and s.missingTime==0)
        end)
        Case(client.." conflicting clocks converge and exclude rating",function()
            local x,y,z=Node(),Node(),Node();local r=Record(1);x.Observe(r,20,21);y.Observe(r,10,11);z.Observe(r,30,30)
            Send(x,y,a);Send(y,z,b);Send(z,x,c);Send(x,y,a)
            assert(Equal(x.Save(),y.Save()) and Equal(x.Save(),z.Save()) and x.Replay().timeDisputed==1 and x.Replay().matched==0)
            assert(#x.Save().clocks[r.id]==2)
        end)
        Case(client.." outcome disputes relay even when offline",function()
            local x,y,z=Node(),Node(),Node();x.Observe(Record(1),10,10);y.Observe(Record(1,b,a),10,10)
            Send(x,y,a);Send(y,z,b);Send(z,x,c);assert(Equal(x.Save(),z.Save()) and x.Replay().disputed==1 and z.Replay().matched==0)
        end)
        Case(client.." delayed earlier match replays identically",function()
            local x,y=Node(),Node();x.Observe(Record(1),10,10);y.Observe(Record(2,b,c),20,20)
            local before=y.Replay();Send(x,y,a);Send(y,x,b);local after=y.Replay()
            assert(before.changes[1].winnerBefore~=after.changes[2].winnerBefore and Equal(x.Replay(),after))
        end)
        Case(client.." incompatible sender token client or rule refused",function()
            local x,y=Node(),Node();x.Observe(Record(1),10,10);local p=x.Export("q")[1];local before=y.Save()
            assert(not y.Receive(p,b,a,"q") and not y.Receive(p,a,a,"old"));p.rule="unknown";assert(not y.Receive(p,a,a,"q"));p.rule=RULE
            p.client=client=="forever" and "retail" or "forever";assert(not y.Receive(p,a,a,"q"));p.client=client;p.scope="LOCAL"
            assert(not y.Receive(p,a,a,"q") and Equal(before,y.Save()))
        end)
        Case(client.." malformed or oversized page atomic rejection",function()
            local x,y=Node(),Node();x.Observe(Record(1),10,10);x.Observe(Record(2),20,20);local p=x.Export("q")[1];local before=y.Save()
            p.entries[2].records[1].winner=c;assert(not y.Receive(p,a,a,"q") and Equal(before,y.Save()))
            p=x.Export("q")[1];p.entries[2].clocks={{10,99}};assert(not y.Receive(p,a,a,"q") and Equal(before,y.Save()))
            p=x.Export("q")[1];p.entries[17]=p.entries[1];assert(not y.Receive(p,a,a,"q") and Equal(before,y.Save()))
        end)
        Case(client.." saved snapshot reopen and strict validation",function()
            local x=Node();x.Observe(Record(1),10,11);local s=x.Save();local y=assert(Open(client,s));assert(Equal(x.Replay(),y.Replay()))
            s.version=2;assert(not Open(client,s));s.version=1;s.clocks.extra={{1,1}};assert(not Open(client,s));s=x.Save();s.ledger.entries[Record(1).id][1].extra=true;assert(not Open(client,s))
            assert(Equal(x.Replay(),y.Replay()))
        end)
        Case(client.." no live writes or global completeness claims",function()
            local x,y=Node(),Node();Send(x,y,a);assert(y.Replay().completeness=="unknown" and not y.Replay().rankEligible and #y.Replay().standings==0)
        end)
    end
    Case("live sync remains disabled",function()local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)end)
    return passed,failed
end

function T.LeaderboardSync.RunPageSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    for _,client in ipairs({"forever","retail"}) do
        local function Record(n,reverse)
            local s="a-"..n..":b-"..n
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,a,b,reverse and "lost" or "won","1"},"|"),
                statement2=table.concat({"1",client,s,b,a,reverse and "won" or "lost","2"},"|")}
        end
        Case(client.." single pages equal full export and isolated copies",function()
            local x=assert(Open(client));for i=1,17 do assert(x.Observe(Record(i),i,i)) end
            local pages=assert(x.Export("q"));assert(#pages==2)
            for i=1,#pages do assert(Equal(pages[i],x.ExportPage("q",i))) end
            local p=x.ExportPage("q",1);p.entries[1].records[1].winner="bad";p.entries[1].clocks[1][1]=0
            assert(Equal(pages[1],x.ExportPage("q",1)) and not x.ExportPage("q",3))
        end)
        Case(client.." page order updates after insertion and conflict",function()
            local x=assert(Open(client));assert(x.Observe(Record(2),2,2));local old=x.ExportPage("q",1)
            assert(x.Observe(Record(1),1,1));local current=x.ExportPage("q",1);assert(#old.entries==1 and #current.entries==2 and current.entries[1].id==Record(1).id)
            assert(x.Observe(Record(1,true),1,1));assert(#x.ExportPage("q",1).entries[1].records==2 and #current.entries[1].records==1)
            assert(Equal(x.Export("q")[1],x.ExportPage("q",1)))
        end)
        Case(client.." empty and invalid requests preserve evidence",function()
            local x=assert(Open(client));local old=x.Save();local p=x.ExportPage("q",1)
            assert(p.total==1 and #p.entries==0 and Equal(p,x.Export("q")[1]))
            for _,i in ipairs({0,2,1.5,"1"}) do assert(not x.ExportPage("q",i)) end
            assert(not x.ExportPage("bad|token",1) and not x.ExportPage("q",nil) and Equal(old,x.Save()))
        end)
    end
    Case("page optimization stays simulation only",function()local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)end)
    return passed,failed
end

function T.LeaderboardSync.RunMergeSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    for _,client in ipairs({"forever","retail"}) do
        local function Record(n,reverse,cycle)
            local s="a-"..n..":b-"..n
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,a,b,reverse and "lost" or "won",tostring(cycle or 1)},"|"),
                statement2=table.concat({"1",client,s,b,a,reverse and "won" or "lost","2"},"|")}
        end
        Case(client.." atomic batch equals sequential canonical insertion",function()
            local l=assert(ns.MatchLedger.OpenSimulated(client));local other=assert(ns.MatchLedger.OpenSimulated(client))
            local records={Record(1),Record(2),Record(1,true),Record(1,false,3),Record(2)}
            for _,r in ipairs(records)do other.Insert(r)end
            assert(l.MergeBatch(records));assert(Equal(l.Save(),other.Save()))
            local ok,why=l.MergeBatch(records);assert(ok and why=="unchanged")
            records[1].winner="bad";local saved=l.Save();assert(not l.MergeBatch(records) and Equal(saved,l.Save()))
        end)
        Case(client.." capacity and malformed batch rollback",function()
            local l=assert(ns.MatchLedger.OpenSimulated(client,nil,2));assert(l.Insert(Record(1)));local saved=l.Save()
            local ok,why=l.MergeBatch({Record(1,true),Record(2),Record(3)});assert(not ok and why=="capacity" and Equal(saved,l.Save()))
            assert(not l.MergeBatch({Record(2),[3]=Record(1,true)}) and Equal(saved,l.Save()))
            assert(l.MergeBatch({Record(1,true),Record(2)}));assert(#l.Snapshot().disputed==1 and #l.Snapshot().matched==1)
            local rows=l.ReadVariants(Record(1).id);rows[1].winner="bad";local ids=l.ListIDs();ids[1]="bad"
            assert(l.ReadVariants(Record(1).id)[1].winner~="bad" and l.ListIDs()[1]~="bad")
        end)
        Case(client.." clock-only merge, duplicate and dispute preserve replay",function()
            local x=assert(Open(client));local r=Record(1);assert(x.Observe(r));local saved=x.Save()
            local ok,why=x.Observe(r,100,100);assert(ok and why=="merged" and x.Replay().matched==1)
            ok,why=x.Observe(r,100,100);assert(ok and why=="unchanged")
            assert(x.Observe(r,101,101));assert(x.Replay().timeDisputed==1 and x.Replay().matched==0)
            assert(x.Observe(Record(1,true),100,100));assert(x.Replay().disputed==1)
            local reopened=assert(Open(client,x.Save()));assert(Equal(x.Save(),reopened.Save()) and Equal(x.Replay(),reopened.Replay()))
            assert(saved.clocks[r.id]==nil and #saved.ledger.entries[r.id]==1)
        end)
    end
    Case("batch merge stays simulation only",function()local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)end)
    return passed,failed
end

function T.LeaderboardSync.RunDeltaSelfTest(emit,checkpoint)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
        if checkpoint then checkpoint() end
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    local epoch=1000
    for _,client in ipairs({"forever","retail"}) do
        local function Node() return assert(Open(client,nil,epoch)) end
        local function Record(i,reverse)
            local s="a-"..i..":b-"..i
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,a,b,reverse and "lost" or "won","1"},"|"),
                statement2=table.concat({"1",client,s,b,a,reverse and "won" or "lost","2"},"|")}
        end
        local function Pull(source,target)
            local plan=assert(target.PlanDelta(source.DeltaSummary()))
            local count=0
            for _,g in ipairs(plan.pulls) do
                for i=g.pages,1,-1 do
                    local page=assert(source.ExportDeltaPage("delta",g.group,g.expected,i))
                    count=count+#page.entries
                    assert(target.Receive(page,a,a,"delta"))
                end
            end
            return plan,count
        end
        Case(client.." equal histories need no pulls; copied summaries isolated",function()
            local x,y=Node(),Node()
            for i=1,24 do assert(x.Observe(Record(i),epoch+i,epoch+i)) end
            for i=24,1,-1 do assert(y.Observe(Record(i),epoch+i,epoch+i)) end
            local summary=x.DeltaSummary();assert(Equal(summary,y.DeltaSummary()))
            local p=assert(y.PlanDelta(summary));assert(p.different==0 and #p.pulls==0 and p.completeness=="unknown" and not p.rankEligible)
            summary.groups[1].a=0;assert(Equal(x.DeltaSummary(),y.DeltaSummary()))
        end)
        Case(client.." missing evidence converges with fewer records",function()
            local x,y=Node(),Node()
            for i=1,128 do
                local r=Record(i);assert(x.Observe(r,epoch+i,epoch+i))
                if i~=3 and i~=97 then assert(y.Observe(r,epoch+i,epoch+i)) end
            end
            local p,n=Pull(x,y)
            assert(p.different>=1 and p.different<=2 and n>=2 and n<128)
            assert(Equal(x.Save(),y.Save()) and #assert(y.PlanDelta(x.DeltaSummary())).pulls==0)
            assert(Equal(x.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+128}),y.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+128})))
        end)
        Case(client.." equal counts with corrected outcomes and clocks detected",function()
            local x,y=Node(),Node();local r=Record(1)
            assert(x.Observe(r,epoch,epoch));assert(y.Observe(r,epoch,epoch))
            local old=x.DeltaSummary()
            assert(x.Observe(Record(1,true),epoch,epoch))
            assert(y.Observe(r,epoch+1,epoch+1))
            local plan=assert(y.PlanDelta(x.DeltaSummary()));assert(plan.different==1 and #plan.pulls==1)
            local g=plan.pulls[1]
            local stale,why=x.ExportDeltaPage("delta",g.group,old.groups[g.group],1)
            assert(not stale and why=="stale_group")
            Pull(x,y);Pull(y,x);assert(Equal(x.Save(),y.Save()))
            local replay=assert(x.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+1}));assert(replay.disputed==1 and replay.matched==0)
        end)
        Case(client.." incompatible malformed and stale summaries fail closed",function()
            local x,y=Node(),Node();assert(x.Observe(Record(1),epoch,epoch))
            local old=x.DeltaSummary();local plan=assert(y.PlanDelta(old));local g=plan.pulls[1]
            assert(not x.ExportDeltaPage("bad|token",g.group,g.expected,1))
            assert(not x.ExportDeltaPage("delta",g.group,g.expected,2))
            local remote=assert(Open(client,nil,epoch+1));assert(not remote.PlanDelta(old))
            local invalid=x.DeltaSummary();invalid.groups[1].count=LIMIT+1;assert(not y.PlanDelta(invalid))
            invalid=x.DeltaSummary();invalid.groups[1].extra=true;assert(not y.PlanDelta(invalid))
            invalid=x.DeltaSummary();invalid.groups[GROUPS]=nil;assert(not y.PlanDelta(invalid))
            invalid=x.DeltaSummary();invalid.context=invalid.context.."x";assert(not y.PlanDelta(invalid))
            assert(x.Observe(Record(1),epoch+1,epoch+1))
            assert(not x.ExportDeltaPage("delta",g.group,g.expected,1))
            assert(#assert(y.PlanDelta(x.DeltaSummary())).pulls==1)
            assert(#y.Save().ledger.entries==0 and next(y.Save().ledger.entries)==nil)
        end)
    end
    Case("delta comparisons remain isolated season simulations",function()
        local x=assert(Open("retail"))
        assert(not x.DeltaSummary() and not x.PlanDelta({}) and not x.ExportDeltaPage("delta",1,{count=1,a=1,b=1},1))
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
    end)
    return passed,failed
end

function T.LeaderboardSync.RunDeltaCacheSelfTest(emit,checkpoint)
    emit=type(emit)=="function" and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
        if checkpoint then checkpoint() end
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    local epoch=1000
    for _,client in ipairs({"forever","retail"}) do
        local function Record(i,reverse)
            local s="a-"..i..":b-"..i
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,a,b,reverse and "lost" or "won","1"},"|"),
                statement2=table.concat({"1",client,s,b,a,reverse and "won" or "lost","2"},"|")}
        end
        local function Node()
            local x=assert(Open(client,nil,epoch))
            for i=1,32 do assert(x.Observe(Record(i),epoch+i,epoch+i)) end
            return x
        end
        local function Parity(x)
            local fresh=assert(Open(client,x.Save(),epoch))
            assert(Equal(x.DeltaSummary(),fresh.DeltaSummary()))
            return x.GetDeltaWork()
        end
        Case(client.." warm summaries and duplicate merges perform no rehash",function()
            local x=Node();assert(x.GetDeltaWork().records==0)
            x.DeltaSummary();local initial=x.GetDeltaWork();assert(initial.records==32 and initial.groups>0)
            assert(x.Observe(Record(1),epoch+1,epoch+1))
            Parity(x);assert(Equal(initial,x.GetDeltaWork()))
            local copy=x.GetDeltaWork();copy.records=0;assert(Equal(initial,x.GetDeltaWork()))
        end)
        Case(client.." corrections and insertion rehash only affected groups",function()
            local x=Node();local before=x.DeltaSummary();local w=x.GetDeltaWork()
            local g=Group(Record(1).id)
            assert(x.Observe(Record(1),epoch+2,epoch+2))
            local after=x.DeltaSummary();local v=x.GetDeltaWork()
            assert(v.groups-w.groups==1 and v.records-w.records==before.groups[g].count)
            for i=1,GROUPS do if i~=g then assert(Equal(before.groups[i],after.groups[i])) end end
            assert(not Equal(before.groups[g],after.groups[g]))
            assert(x.Observe(Record(1,true),epoch+1,epoch+1))
            local u=Parity(x);assert(u.groups-v.groups==1 and u.records-v.records==after.groups[g].count)
            local new=Record(33);local ng=Group(new.id);local old=x.DeltaSummary().groups[ng].count
            assert(x.Observe(new,epoch+33,epoch+33))
            local z=Parity(x);assert(z.groups-u.groups==1 and z.records-u.records==old+1)
            assert(x.DeltaSummary().groups[ng].count==old+1)
        end)
        Case(client.." targeted exports and rejected pages preserve unaffected cache",function()
            local x=Node();local summary=x.DeltaSummary()
            local g=Group(Record(1).id)
            local cold=Node()
            assert(Equal(cold.ExportDeltaPage("cache",g,summary.groups[g],1),
                x.ExportDeltaPage("cache",g,summary.groups[g],1)))
            local cw=cold.GetDeltaWork()
            assert(cw.groups==1 and cw.indexed==summary.groups[g].count and cw.records==summary.groups[g].count)
            assert(Equal(cold.DeltaSummary(),summary))
            local other
            for i=2,32 do local k=Group(Record(i).id);if k~=g then other=i;break end end
            assert(other)
            local h=Group(Record(other).id)
            assert(x.Observe(Record(1,true),epoch+1,epoch+1))
            assert(x.Observe(Record(other,true),epoch+other,epoch+other))
            local w=x.GetDeltaWork()
            local page,why=x.ExportDeltaPage("cache",g,summary.groups[g],1)
            assert(not page and why=="stale_group")
            local v=x.GetDeltaWork();assert(v.groups-w.groups==1 and v.records-w.records==summary.groups[g].count)
            local saved=x.Save()
            assert(not x.Receive({},a,a,"cache"))
            assert(Equal(saved,x.Save()) and Equal(v,x.GetDeltaWork()))
            local z=Parity(x);assert(z.groups-v.groups==1 and z.records-v.records==summary.groups[h].count)
            local after=x.DeltaSummary();assert(x.ExportDeltaPage("cache",g,after.groups[g],1))
            assert(Equal(z,x.GetDeltaWork()))
        end)
    end
    Case("delta work is isolated and live gate unchanged",function()
        local x=assert(Open("retail"));assert(not x.DeltaSummary())
        assert(x.GetDeltaWork().records==0 and x.GetDeltaWork().groups==0)
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
    end)
    return pass,fail
end

function T.LeaderboardSync.RunPreparationSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    local epoch=1000
    for _,client in ipairs({"forever","retail"}) do
        local function Record(i,reverse)
            local s="a-"..i..":b-"..i
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,a,b,reverse and "lost" or "won","1"},"|"),
                statement2=table.concat({"1",client,s,b,a,reverse and "won" or "lost","2"},"|")}
        end
        local function Node(n)
            local x=assert(Open(client,nil,epoch))
            for i=1,n do assert(x.Observe(Record(i),epoch+i,epoch+i)) end
            return x
        end
        local function Finish(x,budget)
            for _=1,256 do
                local before=x.GetDeltaWork()
                local ready,used=x.PrepareDelta(budget)
                local after=x.GetDeltaWork()
                assert(type(ready)=="boolean" and used<=budget and used==after.records-before.records)
                if ready then return end
                assert(used>0)
            end
            error("preparation did not finish")
        end
        Case(client.." bounded cold preparation and warm parity",function()
            local x=Node(32);assert(not x.PrepareDelta(0) and not x.PrepareDelta(65))
            Finish(x,7)
            local w=x.GetDeltaWork();assert(w.indexed==32 and w.records==32)
            local fresh=assert(Open(client,x.Save(),epoch))
            assert(Equal(x.DeltaSummary(),fresh.DeltaSummary()) and Equal(w,x.GetDeltaWork()))
            local ready,used=x.PrepareDelta(1);assert(ready and used==0)
        end)
        Case(client.." mutations during indexing and hashing preserve exact parity",function()
            local first=Record(1);local g=Group(first.id)
            local same,extra,other
            for i=2,2048 do
                local r=Record(i)
                if Group(r.id)==g then
                    if not same then same=i elseif not extra then extra=i end
                elseif not other then other=i end
                if same and extra and other then break end
            end
            assert(same and extra and other)
            local x=Node(1);assert(x.Observe(Record(same),epoch+same,epoch+same))
            local ready,used=x.PrepareDelta(1);assert(not ready and used==1)
            local w=x.GetDeltaWork()
            assert(w.indexed==2 and w.records==1 and w.groups==0)
            -- Discard a partially hashed group, including new members and clocks.
            assert(x.Observe(Record(1,true),epoch+1,epoch+1))
            assert(x.Observe(Record(extra),epoch+extra,epoch+extra))
            assert(x.Observe(Record(other),epoch+other,epoch+other))
            assert(x.Observe(Record(same),epoch+same+1,epoch+same+1))
            Finish(x,1)
            local fresh=assert(Open(client,x.Save(),epoch))
            assert(Equal(x.DeltaSummary(),fresh.DeltaSummary()))
            assert(x.GetDeltaWork().records==5 and x.GetDeltaWork().indexed==6)
            -- Mutate a completed group after preparation has returned.
            assert(x.Observe(Record(1),epoch+2,epoch+2))
            Finish(x,1)
            fresh=assert(Open(client,x.Save(),epoch))
            assert(Equal(x.DeltaSummary(),fresh.DeltaSummary()))
        end)
        Case(client.." evidence revision changes only after accepted canonical mutation",function()
            local x=Node(1);local r=x.GetEvidenceRevision()
            local ok,why=x.Observe(Record(1),epoch+1,epoch+1);assert(ok and why=="unchanged")
            assert(x.GetEvidenceRevision()==r and not x.Receive({},a,a,"prep"))
            assert(x.GetEvidenceRevision()==r)
            assert(x.Observe(Record(1),epoch+2,epoch+2) and x.GetEvidenceRevision()==r+1)
            assert(x.Observe(Record(1,true),epoch+1,epoch+1) and x.GetEvidenceRevision()==r+2)
        end)
    end
    Case("preparation remains fixture-only",function()
        local x=assert(Open("retail"));assert(not x.PrepareDelta(1))
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
    end)
    return pass,fail
end
end

T.SyncProtocol={}
do
local P=assert(ns.SyncProtocol)
local GAP,TTL,MAX_PARTS=0.5,120,128
local MAX_PAGE=ns.LeaderboardSync.GetPageLimit()
function T.SyncProtocol.RunSelfTest(emit)
    emit=type(emit)=='function' and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit('DR | SIMULATED | '..(ok and 'PASS ' or 'FAIL ')..label..(ok and '' or ': '..tostring(err)))
    end
    local a,b='Player-1-AAA','Player-2-BBB'
    for _,client in ipairs({'forever','retail'}) do
        local function R(i,reverse)
            local s='a-'..i..':b-'..i;local w,l=reverse and b or a,reverse and a or b
            return {scope='SIMULATED',version='1',client=client,session=s,id=client..'|'..a..'|'..b..'|'..s,
                player1=a,player2=b,winner=w,loser=l,endType='knockout',rankEligible=false,
                statement1=table.concat({'1',client,s,a,b,reverse and 'lost' or 'won','1'},'|'),
                statement2=table.concat({'1',client,s,b,a,reverse and 'won' or 'lost','2'},'|')}
        end
        local function Fixture(n)
            local x,y=assert(ns.LeaderboardSync.OpenSimulated(client)),assert(ns.LeaderboardSync.OpenSimulated(client))
            for i=1,n do assert(x.Observe(R(i),i,i))end
            return x,y,P.NewRequester(client,y,'run'),P.NewResponder(client,x)
        end
        local function Request(q,r,page,at)
            local msg=assert(q.Begin(a,page,at));assert(r.Begin(msg,b,b,at));return msg
        end
        local function Drain(r,at)
            local frames={};while true do local m,peer=r.Next(at);if not m then break end;assert(peer==b and #m+3<=240);frames[#frames+1]=m;at=at+GAP end;return frames
        end
        local function Deliver(q,frames,at)
            local ok,why,total;for _,m in ipairs(frames)do ok,why,total=q.Receive(m,a,at);assert(ok,why)end;assert(why=='page_complete');return total
        end
        Case(client..' bounded packet roundtrip and ratings',function()
            local x,y,q,r=Fixture(16);Request(q,r,1,0);local f=Drain(r,0);assert(#f>1);assert(Deliver(q,f,40)==1)
            assert(y.Replay().matched==16 and y.Replay().players[a].rating==x.Replay().players[a].rating)
        end)
        Case(client..' reverse delivery and duplicates',function()
            local _,y,q,r=Fixture(16);Request(q,r,1,0);local f=Drain(r,0)
            for i=#f,1,-1 do assert(q.Receive(f[i],a,40));if i>1 then local ok,why=q.Receive(f[i],a,40);assert(ok and why=='duplicate')end end
            assert(y.Replay().matched==16 and not q.Receive(f[1],a,41))
        end)
        Case(client..' partial timeout and fresh retry',function()
            local _,y,q,r=Fixture(16);Request(q,r,1,0);local f=Drain(r,0);assert(q.Receive(f[1],a,40));assert(y.Replay().matched==0)
            assert(q.Status(120)=='expired');Request(q,r,1,121);assert(not q.Receive(f[2],a,122));Deliver(q,Drain(r,121),161);assert(y.Replay().matched==16)
        end)
        Case(client..' wrong peer or version cannot merge',function()
            local _,y,q,r=Fixture(1);Request(q,r,1,0);local f=Drain(r,0)
            assert(not q.Receive(f[1],b,1) and not q.Receive(f[1]:gsub('^R|1|','R|2|'),a,1));assert(y.Replay().matched==0);Deliver(q,f,2)
        end)
        Case(client..' conflicting duplicate aborts without mutation',function()
            local _,y,q,r=Fixture(16);Request(q,r,1,0);local f=Drain(r,0);assert(q.Receive(f[1],a,40));local m=f[1]:sub(1,-2)..(f[1]:sub(-1)=='X' and 'Y' or 'X')
            assert(not q.Receive(m,a,40) and q.Status(40)=='idle' and y.Replay().matched==0)
        end)
        Case(client..' two pages require explicit requests',function()
            local _,y,q,r=Fixture(17);Request(q,r,2,0);assert(Deliver(q,Drain(r,0),20)==2);assert(y.Replay().matched==1)
            Request(q,r,1,30);Deliver(q,Drain(r,30),70);assert(y.Replay().matched==17 and y.Replay().completeness=='unknown')
        end)
        Case(client..' outcome and clock disputes survive wire',function()
            local x,y,q,r=Fixture(2);assert(x.Observe(R(1,true),1,1));assert(x.Observe(R(2),3,3));Request(q,r,1,0);Deliver(q,Drain(r,0),10)
            local s=y.Replay();assert(s.disputed==1 and s.timeDisputed==1 and s.matched==0)
        end)
        Case(client..' malformed page atomic rejection',function()
            local _,y,q,r=Fixture(1);Request(q,r,1,0);local f=Drain(r,0);f[#f]=f[#f]:sub(1,-2)..'!';local ok
            for _,m in ipairs(f) do ok=q.Receive(m,a,5)end;assert(not ok and y.Replay().matched==0)
        end)
        Case(client..' pacing busy cancel and frozen response',function()
            local x,y,q,r=Fixture(16);local m=Request(q,r,1,0);assert(not r.Begin(m,b,b,0) and not q.Begin(a,1,0));local first=assert(r.Next(0));assert(not r.Next(0.1));assert(x.Observe(R(17),17,17))
            local f=Drain(r,0.5);table.insert(f,1,first);Deliver(q,f,40);assert(y.Replay().matched==16);q.Cancel();r.Cancel();assert(not r.Next(50))
        end)
        Case(client..' invalid size request sender and expiry',function()
            local _,y,q,r=Fixture(16);local m=assert(q.Begin(a,1,0));assert(not r.Begin(m,b,a,0));assert(not r.Begin(m..string.rep('X',240),b,b,0));assert(r.Begin(m,b,b,0));assert(not r.Next(120));assert(not q.Receive(string.rep('X',238),a,1));assert(y.Replay().matched==0)
        end)
        Case(client..' empty page no invented standings',function()
            local _,y,q,r=Fixture(0);Request(q,r,1,0);Deliver(q,Drain(r,0),1);assert(#y.Replay().standings==0 and not y.Replay().rankEligible)
        end)
    end
    Case('live protocol remains disabled',function()local s=P.GetSnapshot();assert(s.scope=='LOCAL' and s.state=='disabled' and not s.rankEligible)end)
    return pass,fail
end

function T.SyncProtocol.RunSeasonSelfTest(emit)
    emit=type(emit)=='function' and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit('DR | SIMULATED | '..(ok and 'PASS ' or 'FAIL ')..label..(ok and '' or ': '..tostring(err)))
    end
    local a,b='Player-1-AAA','Player-2-BBB'
    local epoch=1000
    for _,client in ipairs({'forever','retail'}) do
        local function Node(start) return assert(ns.LeaderboardSync.OpenSeasonSimulated(client,start or epoch)) end
        local function Fixture()
            local x,y=Node(),Node()
            local s='a-1:b-1';local r={scope='SIMULATED',version='1',client=client,session=s,id=client..'|'..a..'|'..b..'|'..s,
                player1=a,player2=b,winner=a,loser=b,endType='knockout',rankEligible=false,
                statement1=table.concat({'1',client,s,a,b,'won','1'},'|'),statement2=table.concat({'1',client,s,b,a,'lost','1'},'|')}
            assert(x.Observe(r,epoch+1,epoch+2))
            return x,y,assert(P.NewRequester(client,y,'season')),assert(P.NewResponder(client,x))
        end
        local function Replay(node) return assert(node.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+2})) end
        local function FramesFor(req,res)
            local request=assert(req.Begin(a,1,0));assert(#request+3<=240 and request:match('^Q|2|'))
            assert(res.Begin(request,b,b,0));local frames,t={},0
            while true do local msg=res.Next(t);if not msg then break end;assert(#msg+3<=240 and msg:match('^R|2|'));frames[#frames+1]=msg;t=t+GAP end
            return frames
        end
        Case(client..' balanced descriptor validates exact calendar',function()
            local I=ns.CompetitiveIntegrity;local d=assert(I.SeasonDescriptor(client,epoch))
            local function Check(body,state) local s=I.CompareSeasonSimulated(client,epoch,body);assert(s.state==state and s.compatible==(state=='compatible') and not s.originVerified and not s.rankEligible) end
            Check(d,'compatible');Check(nil,'unknown');Check(I.Descriptor(client),'invalid')
            Check(I.SeasonDescriptor(client,epoch+1),'schedule_mismatch');Check(I.SeasonDescriptor(client=='forever' and 'retail' or 'forever',epoch),'client_mismatch')
            Check((d:gsub('elo%-season%-2','elo-season-1')),'rule_mismatch');Check((d:gsub('|1000|','|01000|')),'invalid')
            local last=d:sub(-1);Check(d:sub(1,-2)..(last=='0' and '1' or '0'),'build_mismatch')
        end)
        Case(client..' season packet roundtrip and balanced replay',function()
            local x,y,q,r=Fixture();local frames=FramesFor(q,r);assert(#frames>1)
            for i=#frames,1,-1 do assert(q.Receive(frames[i],a,10)) end
            local s=Replay(y);assert(s.matched==1 and s.players[a].rating==1100 and s.players[b].rating==909 and not s.rankEligible and s.completeness=='unknown')
            assert(Replay(x).players[a].rating==s.players[a].rating and not y.Replay() and not y.ReplaySeasonSimulated({epoch=epoch+1,asOf=epoch+2}))
        end)
        Case(client..' mismatched season and build refused before response',function()
            local _,y,q,r=Fixture();local msg=assert(q.Begin(a,1,0))
            local wrong=assert(P.NewResponder(client,Node(epoch+1)));assert(not wrong.Begin(msg,b,b,0))
            local last=msg:sub(-1);assert(not r.Begin(msg:sub(1,-2)..(last=='0' and '1' or '0'),b,b,0));assert(Replay(y).matched==0)
            assert(r.Begin(msg,b,b,0))
        end)
        Case(client..' tampered response context cannot partially merge',function()
            local _,y,q,r=Fixture();local frames=FramesFor(q,r)
            frames[1]=frames[1]:gsub('|1000|','|1001|',1);assert(frames[1]:find('|1001|',1,true))
            for i=1,#frames-1 do assert(q.Receive(frames[i],a,10));assert(Replay(y).matched==0) end
            local ok,why=q.Receive(frames[#frames],a,10);assert(not ok and why=='season_context' and Replay(y).matched==0)
        end)
        Case(client..' no legacy downgrade and exact sender',function()
            local _,y,q,r=Fixture();local msg=assert(q.Begin(a,1,0));local legacy=assert(ns.LeaderboardSync.OpenSimulated(client))
            assert(not P.NewResponder(client,legacy).Begin(msg,b,b,0))
            local old=assert(P.NewRequester(client,legacy,'old'));assert(not r.Begin(assert(old.Begin(a,1,0)),b,b,0))
            assert(r.Begin(msg,b,b,0));local body=assert(r.Next(0));assert(not q.Receive(body,b,0));assert(not q.Receive(body:gsub('^R|2|','R|1|'),a,0));assert(Replay(y).matched==0)
        end)
        Case(client..' invalid epoch and absent compatibility fail closed',function()
            assert(not ns.LeaderboardSync.OpenSeasonSimulated(client,nil) and not ns.LeaderboardSync.OpenSeasonSimulated(client,0))
            assert(not ns.CompetitiveIntegrity.SeasonDescriptor(client,0));local bad={GetSeasonEpoch=function()return 0 end}
            assert(not P.NewRequester(client,bad,'x') and not P.NewResponder(client,bad))
        end)
    end
    Case('season wire remains disabled live',function()local s=P.GetSnapshot();assert(s.scope=='LOCAL' and s.state=='disabled' and not s.rankEligible)end)
    return pass,fail
end

function T.SyncProtocol.RunCapacitySelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    Case("bounded capacities and page count agree",function()
        assert(ns.MatchLedger.GetCapacity()==131072 and ns.PersonalHistory.GetCapacity()==32768 and MAX_PAGE==8192)
    end)
    for _,client in ipairs({"forever","retail"}) do
        Case(client.." expanded page addressing remains bounded",function()
            local n=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,1000))
            local q=assert(P.NewRequester(client,n,"capacity"))
            assert(not q.Begin(a,MAX_PAGE+1,0) and not q.Begin(a,0,0))
            local msg=assert(q.Begin(a,MAX_PAGE,0));assert(#msg+3<=240 and msg:find("|"..MAX_PAGE.."|",1,true))
            local r=assert(P.NewResponder(client,n))
            assert(not r.Begin(msg,b,b,0)) -- no invented page at an empty source
            q.Cancel();assert(q.Begin(a,1,1))
        end)
        Case(client.." invalid capacities refused and prior empty stores reopen",function()
            local l=assert(ns.MatchLedger.OpenSimulated(client))
            local h=assert(ns.PersonalHistory.OpenSimulated(client,a,l))
            for _,cap in ipairs({0,-1,1.5,32769,math.huge,"8192",false}) do
                assert(not ns.MatchLedger.OpenSimulated(client,nil,cap))
                assert(not ns.PersonalHistory.OpenSimulated(client,a,l,nil,cap))
            end
            assert(not ns.MatchLedger.OpenSimulated(client,nil,8193))
            assert(not ns.MatchLedger.OpenPeer(client,nil,131073))
            assert(ns.MatchLedger.OpenSimulated(client,l.Save()))
            assert(ns.PersonalHistory.OpenSimulated(client,a,l,h.Save()))
            assert(P.GetSnapshot().state=="disabled" and not P.GetSnapshot().rankEligible)
        end)
    end
    return passed,failed
end

function T.SyncProtocol.RunDeltaWireSelfTest(emit)
    emit=type(emit)=='function' and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit('DR | SIMULATED | '..(ok and 'PASS ' or 'FAIL ')..label..(ok and '' or ': '..tostring(err)))
    end
    local a,b='Player-1-AAA','Player-2-BBB'
    local epoch=1000
    for _,client in ipairs({'forever','retail'}) do
        local function Fixture()
            local x=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch))
            local y=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch))
            local s='a-1:b-1'
            local r={scope='SIMULATED',version='1',client=client,session=s,id=client..'|'..a..'|'..b..'|'..s,
                player1=a,player2=b,winner=a,loser=b,endType='knockout',rankEligible=false,
                statement1=table.concat({'1',client,s,a,b,'won','1'},'|'),statement2=table.concat({'1',client,s,b,a,'lost','2'},'|')}
            assert(x.Observe(r,epoch,epoch))
            return x,y,assert(P.NewRequester(client,y,'delta')),assert(P.NewResponder(client,x)),r
        end
        local function FramesFor(res,msg,t)
            assert(#msg+3<=240)
            local ok,why=res.Begin(msg,b,b,t);assert(ok,why)
            local frames={}
            while true do
                local body,peer=res.Next(t);if not body then break end
                assert(peer==b and #body+3<=240)
                frames[#frames+1]=body;t=t+GAP;assert(#frames<=MAX_PARTS)
            end
            return frames,t
        end
        local function Deliver(q,frames,t,status)
            local value
            for i=#frames,1,-1 do
                local ok,why,v=q.Receive(frames[i],a,t);assert(ok,why)
                if i==1 then assert(why==status);value=v end
            end
            return value
        end
        local function Summary(q,res,t)
            local frames,finish=FramesFor(res,assert(q.BeginSummary(a,t)),t)
            return Deliver(q,frames,finish,'summary_complete'),finish+2
        end
        Case(client..' summary and differing group wire roundtrip',function()
            local x,y,q,res=Fixture()
            local plan,t=Summary(q,res,0);assert(plan.different==1 and #plan.pulls==1 and next(y.Save().ledger.entries)==nil)
            local g=plan.pulls[1]
            local frames,finish=FramesFor(res,assert(q.BeginDelta(a,g.group,g.expected,1,t)),t)
            assert(Deliver(q,frames,finish,'page_complete')==1)
            assert(y.ReplaySeasonSimulated({epoch=epoch,asOf=epoch}).matched==1)
            local nextPlan=Summary(q,res,finish+2);assert(nextPlan.different==0 and #nextPlan.pulls==0 and nextPlan.completeness=='unknown')
        end)
        Case(client..' interrupted summary rejects late fragments and retries',function()
            local _,y,q,res=Fixture()
            local frames=FramesFor(res,assert(q.BeginSummary(a,0)),0)
            assert(#frames>1 and not q.Receive(frames[1],b,1))
            local ok,why=q.Receive(frames[1],a,1);assert(ok and why=='partial')
            assert(q.Status(TTL)=='expired' and not q.Receive(frames[2],a,TTL))
            local fresh,finish=FramesFor(res,assert(q.BeginSummary(a,TTL+1)),TTL+1)
            assert(not q.Receive(frames[1],a,finish))
            local plan=Deliver(q,fresh,finish,'summary_complete');assert(#plan.pulls==1 and next(y.Save().ledger.entries)==nil)
        end)
        Case(client..' stale group and wrong response mode refuse merge',function()
            local x,y,q,res,r=Fixture();local plan,t=Summary(q,res,0);local g=plan.pulls[1]
            assert(x.Observe(r,epoch+1,epoch+1))
            local stale=assert(q.BeginDelta(a,g.group,g.expected,1,t))
            local ok,why=res.Begin(stale,b,b,t);assert(not ok and why=='stale_group')
            local refusal='N'..stale:sub(2)
            assert(not q.Receive(refusal,b,t) and not q.Receive(refusal..'1',a,t))
            assert(q.Status(t)=='waiting' and next(y.Save().ledger.entries)==nil)
            local exact,reason=q.Receive(refusal,a,t)
            assert(exact and reason=='delta_changed' and not q.Receive(refusal,a,t))
            assert(next(y.Save().ledger.entries)==nil)
            q.Cancel();plan,t=Summary(q,res,t+2);g=plan.pulls[1]
            local msg=assert(q.BeginDelta(a,g.group,g.expected,1,t))
            local wrong=msg:gsub('|D|[%d,]+','',1)
            assert(wrong~=msg)
            local frames,finish=FramesFor(res,wrong,t)
            for i=#frames,1,-1 do
                local good,reason=q.Receive(frames[i],a,finish)
                if i==1 then assert(not good and reason=='delta_context') else assert(good) end
            end
            assert(next(y.Save().ledger.entries)==nil)
            local retry,done=FramesFor(res,assert(q.BeginDelta(a,g.group,g.expected,1,finish+2)),finish+2)
            Deliver(q,retry,done,'page_complete')
            assert(y.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+1}).timeDisputed==1)
        end)
        Case(client..' delta binding and full fallback remain bounded',function()
            local x,y,q,res=Fixture();local plan,t=Summary(q,res,0);local g=plan.pulls[1]
            assert(not q.BeginDelta(a,0,g.expected,1,t) and not q.BeginDelta(a,g.group,g.expected,2,t))
            local page=assert(x.ExportDeltaPage('fixture',g.group,g.expected,1))
            assert(ns.LeaderboardSync.ValidateDeltaPage(g.group,g.expected,page))
            assert(not ns.LeaderboardSync.ValidateDeltaPage(g.group%ns.LeaderboardSync.GetGroupCount()+1,g.expected,page))
            page.entries={};assert(not ns.LeaderboardSync.ValidateDeltaPage(g.group,g.expected,page))
            local frames,finish=FramesFor(res,assert(q.Begin(a,1,t)),t)
            Deliver(q,frames,finish,'page_complete')
            assert(y.ReplaySeasonSimulated({epoch=epoch,asOf=epoch}).matched==1)
            local legacy=assert(ns.LeaderboardSync.OpenSimulated(client))
            local old=assert(P.NewRequester(client,legacy,'old'))
            assert(not old.BeginSummary(a,0) and not old.BeginDelta(a,g.group,g.expected,1,0))
        end)
    end
    Case('delta wire remains simulation only',function()
        local s=P.GetSnapshot();assert(s.scope=='LOCAL' and s.state=='disabled' and not s.rankEligible)
    end)
    return pass,fail
end

function T.SyncProtocol.RunRecoverySelfTest(emit)
    emit=type(emit)=='function' and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit('DR | SIMULATED | '..(ok and 'PASS ' or 'FAIL ')..label..(ok and '' or ': '..tostring(err)))
    end
    local a,b='Player-1-AAA','Player-2-BBB'
    local epoch=1000
    for _,client in ipairs({'forever','retail'}) do
        local function Node() return assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch)) end
        local function Record(i,reverse)
            local s='a-'..i..':b-'..i
            return {scope='SIMULATED',version='1',client=client,session=s,id=client..'|'..a..'|'..b..'|'..s,
                player1=a,player2=b,winner=reverse and b or a,loser=reverse and a or b,endType='knockout',rankEligible=false,
                statement1=table.concat({'1',client,s,a,b,reverse and 'lost' or 'won','1'},'|'),
                statement2=table.concat({'1',client,s,b,a,reverse and 'won' or 'lost','2'},'|')}
        end
        local function Source(n)
            local x=Node()
            for i=1,n do assert(x.Observe(Record(i),epoch+i,epoch+i)) end
            return x
        end
        local function Drive(q,res,t,hook)
            for _=1,4096 do
                local status=q.GetStatus()
                if status.state~='working' then return status,t end
                local msg,why=q.Poll(t)
                if msg then
                    assert(#msg+3<=240)
                    local skip=hook and hook(msg,status,t)
                    if not skip then
                        local ok,err=res.Begin(msg,b,b,t)
                        if ok then
                            local packets={}
                            while true do
                                local body=res.Next(t);if not body then break end
                                assert(#body+3<=240);packets[#packets+1]=body;t=t+GAP
                            end
                            for i=#packets,1,-1 do assert(q.Receive(packets[i],a,t)) end
                            t=t+2
                        else
                            assert(err=='stale_audit' or err=='stale_group',err);t=t+TTL
                        end
                    else t=t+TTL end
                elseif why=='waiting' then t=t+TTL
                else t=t+2 end
            end
            error('catch-up did not terminate')
        end
        Case(client..' exact audit restarts after source changes and preserves merged pages',function()
            local x,y=Source(17),Node()
            local q=assert(P.NewCatchupSimulated(client,y,'audit',a,'audit'))
            local r=assert(P.NewResponder(client,x));local mutated=false
            local status=Drive(q,r,0,function(_,st)
                if st.pages==1 and not mutated then
                    mutated=true;assert(x.Observe(Record(18),epoch+18,epoch+18))
                end
            end)
            assert(mutated and status.state=='audit_received' and status.restarts==1 and status.pages==3)
            assert(y.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+18}).matched==18)
            assert(y.PlanDelta(x.DeltaSummary()).different==0 and status.completeness=='unknown')
        end)
        Case(client..' lost delta request retries and reverse reconciliation works',function()
            local x,y=Source(3),Node()
            assert(y.Observe(Record(4),epoch+4,epoch+4))
            local q=assert(P.NewCatchupSimulated(client,y,'pull',a,'delta'))
            local r=assert(P.NewResponder(client,x));local dropped=false
            local status,t=Drive(q,r,0,function()
                if not dropped then dropped=true;return true end
            end)
            assert(dropped and status.restarts==1 and status.state=='differences_remaining')
            local review=assert(ns.CompetitiveIntegrity.NewReview(client,'ranked',tostring(epoch),'SIMULATED'))
            assert(review.Observe(status,t))
            assert(review.Snapshot(y.GetEvidenceRevision(),t).different==1)
            assert(y.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+4}).matched==4)
            local reverse=assert(P.NewCatchupSimulated(client,x,'reverse',a,'delta'))
            local other=assert(P.NewResponder(client,y))
            local done=Drive(reverse,other,t);assert(done.state=='summary_agrees')
            assert(x.PlanDelta(y.DeltaSummary()).different==0)
            local recovered=assert(ns.CompetitiveIntegrity.NewReview(client,'ranked',tostring(epoch),'SIMULATED'))
            assert(recovered.Observe(done,t))
            assert(recovered.Snapshot(x.GetEvidenceRevision(),t).matching==1)
            assert(x.Observe(Record(5),epoch+5,epoch+5))
            assert(recovered.Snapshot(x.GetEvidenceRevision(),t).state=='unconfirmed')
        end)
        Case(client..' retry budget and cancellation stop requests',function()
            local x=Node();local q=assert(P.NewCatchupSimulated(client,x,'drop',a,'delta'))
            local r=assert(P.NewResponder(client,Source(1)))
            local status,t=Drive(q,r,0,function()return true end)
            assert(status.state=='retry_exhausted' and status.requests==3 and status.restarts==3)
            assert(not q.Poll(t+1) and next(x.Save().ledger.entries)==nil)
            local c=assert(P.NewCatchupSimulated(client,x,'cancel',a,'audit'))
            assert(c.Poll(0));c.Cancel();assert(c.GetStatus().state=='cancelled' and not c.Poll(1))
        end)
        Case(client..' audit binding rejects foreign sessions and changed generations',function()
            local x,y=Source(17),Node()
            local q=assert(P.NewRequester(client,y,'binding'));local r=assert(P.NewResponder(client,x))
            local msg=assert(q.BeginAudit(a,0));assert(r.Begin(msg,b,b,0));local t=0;local info
            while true do
                local body=r.Next(t);if not body then break end
                local ok,why,v=q.Receive(body,a,t);assert(ok,why)
                if why=='audit_page_complete' then info=v end
                t=t+GAP
            end
            assert(info and info.total==2 and info.index==1)
            local msg2=assert(q.BeginAuditPage(a,info,2,t+2))
            assert(not r.Begin(msg2,a,a,t+2))
            local newResponder=assert(P.NewResponder(client,x));assert(not newResponder.Begin(msg2,b,b,t+2))
            assert(x.Observe(Record(1,true),epoch+1,epoch+1))
            local ok,why=r.Begin(msg2,b,b,t+2);assert(not ok and why=='stale_audit')
            q.Cancel();assert(next(y.Save().ledger.entries)~=nil)
        end)
    end
    Case('catch-up requires season-bound simulations',function()
        local x=assert(ns.LeaderboardSync.OpenSimulated('retail'))
        assert(not P.NewCatchupSimulated('retail',x,'invalid',a,'audit'))
        local s=P.GetSnapshot();assert(s.scope=='LOCAL' and s.state=='disabled' and not s.rankEligible)
    end)
    return pass,fail
end
end

return T
