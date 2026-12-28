-- Offline stress suite: no live APIs or SavedVariables, no timing-based PASS gate.
local root=(arg and arg[1] or "addon/DuelsReimagined").."/Core/"
local ns={}
for _,name in ipairs({"CompetitiveScope","PeerAgreement","ResultConfirmation","MatchLedger","PersonalHistory","CompetitiveStorage","CompetitiveRules","SeasonRules","RatingEngine","LeaderboardSync","CompetitiveManifest","CompetitiveIntegrity","SyncProtocol"}) do
    assert(loadfile(root..name..".lua"))("DuelsReimagined",ns)
end
-- Actual challenge projection is part of the production local write transaction.
assert(loadfile(root.."Challenges.lua"))("DuelsReimagined",ns)
assert(ns.CompetitiveScope.RunSelfTest==nil,"scope self-tests must not ship")
local lifecycleTests=assert(loadfile("tools/community/fixtures/CompetitiveLifecycleSelfTests.lua"))("DuelsReimagined",ns)
local sp,sf=lifecycleTests.CompetitiveScope(print)
assert(sp==7 and sf==0,"competitive population QA")
assert(ns.CompetitiveStorage.RunPopulationSelfTest==nil,"storage self-tests must not ship")
local storageTests=assert(loadfile("tools/community/fixtures/CompetitiveStorageSelfTests.lua"))("DuelsReimagined",ns)
local pp,pf=storageTests.RunPopulationSelfTest(print)
assert(pp==9 and pf==0,"scoped ranked storage and wire QA")
-- Reuse the isolated tournament model in the existing CI runner.
ns.Client={Kind=function()return "forever" end,IsSupported=function()return true end}
assert(loadfile(root.."TournamentState.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."TournamentRecovery.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."TournamentRegistration.lua"))("DuelsReimagined",ns)
local cp,cf=ns.TournamentState.RunCalendarSelfTest(print)
assert(cp==5 and cf==0,"calendar scheduling QA")
local tp,tf=ns.TournamentRegistration.RunSelfTest(print)
assert(tp==17 and tf==0,"tournament registration QA")
local ep,ef=ns.TournamentRegistration.RunExchangeSelfTest(print)
assert(ep==10 and ef==0,"tournament exchange QA")
local jp,jf=ns.TournamentRegistration.RunRecoverySelfTest(print)
assert(jp==10 and jf==0,"tournament recovery QA failed")
assert(loadfile(root.."TournamentBracket.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."TournamentGameplay.lua"))("DuelsReimagined",ns)
-- Minimal inert host for loading the detector; every gameplay case uses its own sandbox.
local oldFrame,oldClock=CreateFrame,GetTime
local oldAfter,oldHook=C_Timer,hooksecurefunc
local oldGroup=ns.Group;ns.Group={ReadPlayerIdentity=function()end}
CreateFrame=function()return {RegisterEvent=function()end,UnregisterAllEvents=function()end,SetScript=function()end}end
GetTime=function()return 0 end;C_Timer={After=function()end};hooksecurefunc=function()end
assert(loadfile(root.."RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."DuelDetection.lua"))("DuelsReimagined",ns)
CreateFrame,GetTime,C_Timer,hooksecurefunc=oldFrame,oldClock,oldAfter,oldHook
ns.Group=oldGroup
local recoveryLines={}
local hp,hf=ns.TournamentRegistration.RunHostRecoverySelfTest(function(line)
    recoveryLines[#recoveryLines+1]=line;print(line)
end)
assert(hp==72 and hf==0,"tournament host recovery QA failed")
-- Exercise the same cases through the diagnostic cooperative path, not only
-- the synchronous runner. Every assertion and report must remain identical.
local cooperativeLines,caseSlices={},{}
local recoveryTask=coroutine.create(function()
    return ns.TournamentRegistration.RunHostRecoverySelfTest(function(line)
        cooperativeLines[#cooperativeLines+1]=line
    end,coroutine.yield)
end)
local resumes=0
while true do
    local ok,a,b=coroutine.resume(recoveryTask)
    assert(ok,a)
    resumes=resumes+1;assert(resumes<5000,"cooperative recovery did not terminate")
    if coroutine.status(recoveryTask)=="dead" then
        assert(a==hp and b==hf,"cooperative recovery counts differ")
        break
    end
    assert(type(a)=="string","recovery slice missing case label")
    caseSlices[a]=(caseSlices[a] or 0)+1
end
assert(#cooperativeLines==#recoveryLines,"cooperative recovery report count differs")
for i,line in ipairs(recoveryLines) do assert(cooperativeLines[i]==line,"cooperative recovery report differs") end
for _,client in ipairs({"forever","retail"}) do
    local label=client.." bracket reports persist atomically and cannot be forged by organizer"
    assert((caseSlices[label] or 0)>=15,"atomic report fixture lost cooperative boundaries")
end
print("Cooperative host recovery: all 72 reports match synchronous execution")
local bp,bf=ns.TournamentBracket.RunSelfTest(print)
assert(bp==24 and bf==0,"tournament bracket QA failed")
local function Equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function Measure(fn)
    collectgarbage("collect");local start=os.clock();local value=fn()
    return value,(os.clock()-start)*1000
end
-- Offline CPU/retained Lua heap measurement. Not a peak-heap or in-game
-- frame-time guarantee. GC is excluded from timed intervals.
local function Profile(label,fn)
    collectgarbage("collect")
    local before=collectgarbage("count")
    local start=os.clock()
    local value=fn()
    local ms=(os.clock()-start)*1000
    local uncollected=collectgarbage("count")
    collectgarbage("collect")
    local retained=collectgarbage("count")
    print(string.format("CAPACITY PROFILE | %s | CPU %.2f ms | net heap before GC %+.1f KiB | net retained heap %+.1f KiB",
        label,ms,uncollected-before,retained-before))
    return value
end
assert(loadfile("tools/community/fixtures/GlickoTests.lua"))(ns,Profile,Equal)
local epoch=100000
-- Keep the original full 8,192-ID replay, page, correction and rollback
-- benchmarks comparable. Exercise the expanded PEER limit separately.
local limit=ns.MatchLedger.GetCapacity("SIMULATED")
assert(limit==8192 and ns.PersonalHistory.GetCapacity()==32768 and ns.LeaderboardSync.GetPageLimit()==8192)
local function Record(client,i)
    local a="Player-1-"..string.format("%03d",(i-1)%64+1)
    local b="Player-1-"..string.format("%03d",(i+math.floor((i-1)/64))%64+1)
    if a==b then b="Player-1-065" end
    if a>b then a,b=b,a end
    local s="a-"..i..":b-"..i;local win=i%3~=0
    return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..a.."|"..b.."|"..s,
        player1=a,player2=b,winner=win and a or b,loser=win and b or a,endType="knockout",rankEligible=false,
        statement1=table.concat({"1",client,s,a,b,win and "won" or "lost","1"},"|"),
        statement2=table.concat({"1",client,s,b,a,win and "lost" or "won","1"},"|")}
end
for _,client in ipairs({"forever","retail"}) do
    local sourceLedger=assert(ns.MatchLedger.OpenSimulated(client));local clocks={}
    for i=1,limit do local r=Record(client,i);assert(sourceLedger.Insert(r));local t=epoch+i*4000;clocks[r.id]={{t,t}} end
    local saved={version=1,scope="SIMULATED",client=client,rule=ns.CompetitiveRules.ID,ledger=sourceLedger.Save(),clocks=clocks}
    do
        local times={}
        for id,pair in pairs(clocks) do times[id]=pair[1][1] end
        local g=Profile(client.." / 8192 Glicko full replay",function()
            return assert(ns.RatingEngine.ReplaySimulated(client,saved.ledger,times,ns.SeasonRules.GLICKO_ID,
                {epoch=epoch,asOf=epoch+limit*4000}))
        end)
        assert(g.matched==limit and g.history[1] and g.rule==ns.SeasonRules.GLICKO_ID)
        local build
        for i=1,100 do
            local name,v=debug.getupvalue(ns.CompetitiveStorage.ReadPeerView,i)
            if name=="BuildCompetitiveView" then build=v;break end
        end
        local me=Record(client,1).player1
        local view=Profile(client.." / 8192 Glicko read model",function()
            return assert(build(client,me,{},g,g.schedule.asOf,{}))
        end)
        local summary=Profile(client.." / 8192 Glicko profile",function()return view.ProfileSummary(me,1)end)
        assert(summary.stats.games==g.history[1].players[me].games)
    end
    local source=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch,saved))
    -- Exercise the exact segmented PEER disk adapter at the existing cap.
    -- These are synthetic claims only, never actual peer observations.
    do
        local peer=assert(ns.MatchLedger.OpenPeer(client))
        local a,b="Player-1-AAA","Player-2-BBB"
        local population=assert(ns.CompetitiveScope.Key({client=client,region="EU",ruleset=client=="retail" and "retail" or "pvp",faction="Alliance"}))
        local prefix=assert(ns.CompetitiveScope.TokenPrefix(population,client))
        local function Claim(i,reverse)
            local session=prefix.."a-"..i..":"..prefix.."b-"..i
            local t=epoch+i*4000
            return assert(ns.ResultConfirmation.DecodePeerStatements(client,
                table.concat({"2",client,session,a,b,reverse and "lost" or "won",i,t},"|"),
                table.concat({"2",client,session,b,a,reverse and "won" or "lost",i,t},"|")))
        end
        for i=1,limit do assert(peer.Insert(Claim(i))) end
        assert(peer.Insert(Claim(1,true)))
        local disk=Profile(client.." / "..limit.." peer IDs / segmented encode",function()return peer.SaveSegmented() end)
        assert(disk.count==limit)
        local reopen=Profile(client.." / "..limit.." peer IDs / segmented reopen",function()
            return assert(ns.MatchLedger.OpenSegmentedPeer(client,disk,limit))
        end)
        assert(Equal(peer.SaveCompact(),reopen.SaveCompact()))
        local ok,why=reopen.Insert(Claim(limit+1));assert(not ok and why=="capacity")
        assert(Equal(disk,reopen.SaveSegmented()))
        local node=Profile(client.." / "..limit.." peer IDs / scoped node reopen",function()
            return assert(ns.LeaderboardSync.OpenCompactSeasonPeer(client,epoch,disk,population,true,limit))
        end)
        local evidence=Profile(client.." / "..limit.." peer IDs / evidence view",function()
            local rows,clocks=node.ReadEvidence()
            return {rows=rows,clocks=clocks}
        end)
        assert(#evidence.rows.matched==limit-1 and #evidence.rows.disputed==1 and evidence.clocks[Claim(1).id])
        local summary=Profile(client.." / "..limit.." peer IDs / cold delta summary",function()return assert(node.DeltaSummary()) end)
        local warm=Profile(client.." / "..limit.." peer IDs / warm delta summary",function()return assert(node.DeltaSummary()) end)
        assert(Equal(summary,warm))
        local opts={epoch=epoch,asOf=epoch+limit*4000}
        local replay=Profile(client.." / "..limit.." peer IDs / seasonal replay",function()return assert(node.ReplaySeasonPeer(opts)) end)
        assert(replay.knownMatched==limit-1 and replay.disputed==1)
        -- A peer page containing a legitimate correction and a new ID at
        -- capacity must reject the entire page, including its clocks.
        local old=Claim(2,true)
        local extra=Claim(limit+1)
        local donor=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,population))
        assert(donor.Observe(old,old.time1,old.time2))
        assert(donor.Observe(extra,extra.time1,extra.time2))
        local page=assert(donor.ExportPage("overflow",1))
        local before,revision=node.Save(),node.GetEvidenceRevision()
        local accepted,reason=node.Receive(page,a,a,"overflow")
        assert(not accepted and reason=="capacity")
        assert(node.GetEvidenceRevision()==revision and Equal(node.Save(),before))
        assert(Equal(node.DeltaSummary(),warm))
        -- The same correction by itself remains admissible even at capacity.
        assert(node.Observe(old,old.time1,old.time2))
        assert(node.GetEvidenceRevision()==revision+1)
        local after=node.Save();local afterRevision=node.GetEvidenceRevision()
        assert(node.Observe(old,old.time1,old.time2))
        assert(node.GetEvidenceRevision()==afterRevision and Equal(node.Save(),after))
        print(client..": full scoped peer page atomic refusal and correction deduplication PASS")
        local corrected=Profile(client.." / "..limit.." peer IDs / late correction replay",function()return assert(node.ReplaySeasonPeer(opts)) end)
        assert(corrected.knownMatched==limit-2 and corrected.disputed==2)
        print(string.format("%s: %d scoped PEER fixture IDs, exact segmented reopen and full-capacity rejection PASS",client,limit))
        -- Use actual scoped PEER adapters with isolated fixture evidence.
        -- Drop a fragment, reject a competing sender, expire, retry using
        -- a fresh token and deliver out of order. Never call WoW transport.
        do
            local source=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,population))
            local target=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,population))
            for i=1,3 do local r=Claim(i);assert(source.Observe(r,r.time1,r.time2))end
            local q=assert(ns.SyncProtocol.NewCatchupPeer(client,target,"peer-retry",a,"audit"))
            local responder=assert(ns.SyncProtocol.NewResponder(client,source))
            local empty=target.Save()
            local request=assert(q.Poll(0))
            assert(responder.Begin(request,b,b,0))
            local busy,why=responder.Begin(request,b,b,0)
            assert(not busy and why=="busy")
            local first=assert(responder.Next(0))
            local ok,reason=q.Receive(first,"Player-3-OTHER",0)
            assert(not ok and reason=="sender_or_packet")
            assert(q.Receive(first,a,0))
            ok,reason=q.Receive(first,a,0);assert(ok and reason=="duplicate")
            assert(Equal(target.Save(),empty))
            responder.Cancel()
            local body,status=q.Poll(120)
            assert(not body and status=="backoff" and q.GetStatus().restarts==1)
            assert(not q.Receive(first,a,121))
            request=assert(q.Poll(122))
            assert(responder.Begin(request,b,b,122))
            local packets,at={},122
            while true do
                local fragment=responder.Next(at)
                if not fragment then break end
                assert(#fragment+3<=240);packets[#packets+1]=fragment;at=at+.5
            end
            assert(#packets>1)
            assert(not q.Receive(first,a,at) and Equal(target.Save(),empty))
            for i=#packets,1,-1 do assert(q.Receive(packets[i],a,at))end
            assert(q.GetStatus().state=="audit_received" and q.GetStatus().restarts==1)
            assert(q.GetStatus().completeness=="unknown" and Equal(source.Save(),target.Save()))
            local before=target.Save();q.Cancel()
            assert(not q.Receive(packets[1],a,at+1) and Equal(before,target.Save()))
            print(client..": scoped PEER interrupted transfer, sender/token fencing, busy responder and retry convergence PASS")
        end
    end
    local asOf=epoch+limit*4000
    local opts={epoch=epoch,asOf=asOf}
    local replay,replayMS=Measure(function()return assert(source.ReplaySeasonSimulated(opts))end)
    assert(replay.matched==limit and replay.history[1] and replay.season==math.floor(limit*4000/ns.SeasonRules.DURATION)+1 and not replay.rankEligible)
    local old,oldMS=Measure(function()
        return assert(source.Export("stress"))
    end)
    local new,newMS=Measure(function()
        local pages={};for i=1,limit/16 do pages[i]=assert(source.ExportPage("stress",i))end;return pages
    end)
    assert(Equal(old,new),"page parity")
    local receiver=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch));local frames,bytes=0,0
    local _,syncMS=Measure(function()
        local q=assert(ns.SyncProtocol.NewRequester(client,receiver,"stress"));local r=assert(ns.SyncProtocol.NewResponder(client,source))
        local a,b="Player-1-AAA","Player-2-BBB";local t=0
        for page=math.floor(limit/16),1,-1 do
            assert(r.Begin(assert(q.Begin(a,page,t)),b,b,t));local packets={}
            while true do local msg=r.Next(t);if not msg then break end;assert(#msg+3<=240);packets[#packets+1]=msg;frames=frames+1;bytes=bytes+#msg+3;t=t+0.5 end
            for i=#packets,1,-1 do local ok,why=q.Receive(packets[i],a,t);assert(ok,why);if i==1 then assert(why=="page_complete")end end
            t=t+2
        end
    end)
    assert(Equal(source.Save(),receiver.Save()) and Equal(replay,receiver.ReplaySeasonSimulated(opts)),"full capacity convergence")
    local r=Record(client,limit+1);local ok,why=receiver.Observe(r,asOf,asOf)
    assert(not ok and why=="capacity" and Equal(source.Save(),receiver.Save()),"capacity must reject without loss")
    -- Five missing records: actual simulated summary/group packets, including
    -- request bytes and tag allowance. No real network timing or delivery.
    local partial=source.Save()
    for i=1,5 do local id=Record(client,i).id;partial.ledger.entries[id]=nil;partial.clocks[id]=nil end
    local behind=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch,partial))
    local q=assert(ns.SyncProtocol.NewRequester(client,behind,"delta-stress"))
    local r=assert(ns.SyncProtocol.NewResponder(client,source))
    local a,b="Player-1-AAA","Player-2-BBB"
    local t,deltaFrames,deltaBytes=0,0,0
    local function Transfer(msg,status)
        assert(#msg+3<=240);deltaBytes=deltaBytes+#msg+3;deltaFrames=deltaFrames+1
        assert(r.Begin(msg,b,b,t))
        local packets={}
        while true do
            local body=r.Next(t);if not body then break end
            assert(#body+3<=240);packets[#packets+1]=body
            deltaFrames=deltaFrames+1;deltaBytes=deltaBytes+#body+3;t=t+0.5
        end
        local value
        for i=#packets,1,-1 do
            local ok,why,v=q.Receive(packets[i],a,t);assert(ok,why)
            if i==1 then assert(why==status);value=v end
        end
        t=t+2;return value
    end
    -- Exercise budgeted cold preparation on both full-size ledgers before
    -- the wire operation. The existing synchronous fallback is retained.
    local function Prepare(node,expected)
        local calls,work=0,0
        while true do
            local ready,used=node.PrepareDelta(32)
            assert(type(ready)=="boolean" and used<=32)
            calls=calls+1;work=work+used
            if ready then break end
            assert(used>0 and calls<=1024)
        end
        -- The old separate per-ID repartition pass is no longer needed.
        assert(work==expected)
        local counters=node.GetDeltaWork()
        assert(counters.records==expected and counters.indexed==expected)
        return calls
    end
    local sourceCalls=Prepare(source,limit)
    local behindCalls=Prepare(behind,limit-5)
    print(string.format("%s: segment-based cold preparation %d/%d calls, 32 record hashes max per call; PASS",client,sourceCalls,behindCalls))
    local plan=Transfer(assert(q.BeginSummary(a,t)),"summary_complete")
    assert(plan.different>=1 and plan.different<=5)
    local cold=behind.GetDeltaWork();assert(cold.records==limit-5)
    local compared=0
    for _,g in ipairs(plan.pulls) do
        compared=compared+g.expected.count
        for i=g.pages,1,-1 do Transfer(assert(q.BeginDelta(a,g.group,g.expected,i,t)),"page_complete") end
    end
    assert(compared>=5 and compared<limit and Equal(source.Save(),behind.Save()))
    local final=Transfer(assert(q.BeginSummary(a,t)),"summary_complete")
    assert(final.different==0 and #final.pulls==0 and Equal(replay,behind.ReplaySeasonSimulated(opts)))
    local warm=behind.GetDeltaWork()
    assert(warm.groups-cold.groups==plan.different and warm.records-cold.records==compared)
    local fresh=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch,behind.Save()))
    assert(Equal(fresh.DeltaSummary(),behind.DeltaSummary()))
    assert(behind.GetDeltaWork().records==warm.records)
    print(string.format("%s: incremental comparison rehashed %d of %d records across %d groups; cold rebuild parity PASS",client,warm.records-cold.records,limit,warm.groups-cold.groups))
    -- Delta includes requests and final summary; full bytes are response-only,
    -- so this comparison is conservative.
    assert(deltaBytes<bytes)
    print(string.format("%s: five missing matches; %d differing groups; %d logical records; %d delta packets / %d bytes versus full response-only %d bytes; exact convergence PASS",client,plan.different,compared,deltaFrames,deltaBytes,bytes))
    -- Exercise durable private roots at the expanded capacity, not just node memory.
    local owner="Player-1-AAA"
    local roots={version=2,kind="account",scope="SIMULATED",clients={[client]={probe=0,ledger=saved.ledger,
        season={version=1,rule=ns.SeasonRules.BALANCED_ID,epoch=epoch,clocks=saved.clocks}}}}
    local char=nil
    local writes=0
    local function OpenStorage()
        local d=ns.CompetitiveStorage.NewSimulated(function()return roots,char end,
            function(a,c)roots=a;char=c;writes=writes+1 end,function()return client end,function()return owner end)
        d.MarkLoaded();return d
    end
    local d=OpenStorage()
    local stored=assert(d.ReadSeasonArchive(asOf));stored.character=nil;assert(Equal(stored,replay),"large archive reopen")
    local function Observation(i)
        return {scope="SIMULATED",client=client,id=i,kind="standard",opponent={guid="Player-2-BBB"},
            acceptedAt=i,endedAt=i+1,outcome="won",endType="knockout",reason="matching_result_and_finish",
            outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
    end
    local personal=ns.PersonalHistory.GetCapacity()
    assert(d.UpdateRecords(true,function(_,h,run)
        for i=1,personal do assert(h.Observe(run,Observation(i))) end
        local ok,why=h.Observe(run,Observation(personal+1));assert(not ok and why=="capacity")
        return true
    end))
    local stats=assert(OpenStorage().ReadRecords());assert(stats.history.overall.wins==personal and #stats.history.history==personal)
    local first=Record(client,1)
    first.winner,first.loser=first.loser,first.winner
    first.statement1,first.statement2=first.statement1:gsub("|won|","|lost|"),first.statement2:gsub("|lost|","|won|")
    assert(OpenStorage().UpdateSeasonEvidence(epoch,first,epoch+4000,epoch+4000))
    local corrected=assert(OpenStorage().ReadSeasonArchive(asOf))
    assert(corrected.disputed==1 and corrected.matched==limit-1 and corrected.history[1] and #corrected.changes==limit-1)
    assert(corrected.changes[1].id~=first.id and writes==2)
    assert(#assert(OpenStorage().ReadRecords()).history.history==personal)
    local savedAccount,savedChar=roots,char
    assert(not OpenStorage().UpdateSeasonEvidence(epoch,Record(client,limit+1),asOf,asOf) and roots==savedAccount and char==savedChar and writes==2)
    -- Lossless compact representation at maximum fixture size. Estimate a
    -- consistent serialized table payload, not WoW's actual disk or heap bytes.
    local function Size(v)
        if type(v)=="string" then return #string.format("%q",v) end
        if type(v)~="table" then return #tostring(v) end
        local n=2
        for k,x in pairs(v) do n=n+Size(k)+Size(x)+4 end
        return n
    end
    -- Local history is independent of the shared evidence budget. Exercise
    -- exact compact local history roundtrip at the full character limit.
    do
        local localHistory=assert(ns.PersonalHistory.OpenLocal(client,owner))
        local function LocalObservation(i)
            local r=Observation(i);r.scope="LOCAL";r.observedAt=epoch+i
            r.opponent.display="Rival"
            return r
        end
        for i=1,personal-1 do
            assert(localHistory.Observe("run-1",LocalObservation(i)))
        end
        -- Exercise the actual LOCAL storage transaction at the last slot,
        -- not just the detached history engine. All roots are injected;
        -- no production SavedVariables or peer traffic.
        do
            local account={version=2,kind="account",scope="LOCAL",clients={[client]={probe=0}}}
            local character={version=2,kind="character",scope="LOCAL",owner=owner,
                clients={[client]={probe=0,runCounter=1,sessionStartIndex=personal-1,
                    localHistory=localHistory.SavePaged()}}}
            local commits=0
            local function OpenLocal()
                local s=ns.CompetitiveStorage.NewPrivateTournamentFixture(function()return account,character end,
                    function(a,c)account,character=a,c;commits=commits+1 end,
                    function()return client end,function()return owner end)
                s.MarkLoaded();return s
            end
            local s=OpenLocal()
            local cap=assert(s.ReadLocalCapacity())
            assert(cap.history.used==personal-1 and cap.history.state=="near_capacity")
            assert(cap.ledger.used==0 and cap.ledger.state=="available" and commits==0)
            local r=LocalObservation(personal)
            assert(s.RecordLocalObservation("run-1",r))
            assert(commits==1 and account.clients[client].challengeProgress.day.wins==1)
            local savedA,savedC=account,character
            local full=assert(s.ReadLocalCapacity())
            assert(full.history.used==personal and full.history.state=="full" and full.ledger.used==0)
            local ok,why=s.RecordLocalObservation("run-1",r)
            assert(not ok and why=="duplicate")
            ok,why=s.RecordLocalObservation("run-1",LocalObservation(personal+1))
            assert(ok and why=="xp_only" and commits==2)
            assert(Equal(account,savedA))
            assert(Equal(character.clients[client].localHistory,savedC.clients[client].localHistory))
            assert(s.ReadDuelProgression().totalXP==(personal+1)*125)
            savedA,savedC=account,character
            -- Reopen independently; overflow cannot alter session progress,
            -- accepted challenge credit or existing archive rows.
            s=OpenLocal()
            local snap=assert(s.ReadLocalHistory())
            assert(snap.overall.total==personal and snap.overall.wins==personal)
            assert(snap.history[1].id=="run-1:1" and snap.history[personal].id=="run-1:"..personal)
            assert(s.ReadSessionStats(epoch+personal).wins==1)
            assert(s.ReadLocalCapacity().history.state=="full")
            ok,why=s.RecordLocalObservation("run-1",LocalObservation(personal+1))
            assert(not ok and why=="duplicate" and account==savedA and character==savedC and commits==2)
            local progress=assert(s.ReadDuelProgression())
            assert(progress.historyFull and progress.completed==personal+1 and progress.totalXP==(personal+1)*125)
            assert(account.clients[client].challengeProgress.day.wins==1)
            print(client..": production local capacity transaction PASS (last slot, duplicate, overflow, challenge/session preservation and reopen)")
        end
        assert(localHistory.Observe("run-1",LocalObservation(personal)))
        local plain,packed=localHistory.Save(),localHistory.SaveCompact()
        local reopened=assert(ns.PersonalHistory.OpenLocal(client,owner,packed))
        assert(Equal(plain,reopened.Save()) and Equal(localHistory.Snapshot(),reopened.Snapshot()))
        assert(Size(packed)<Size(plain))
        local paged=Profile(client.." / "..personal.." local observations / paged encode",function()return reopened.SavePaged() end)
        local pageSize=ns.PersonalHistory.GetPageSize()
        assert(paged.count==personal and #paged.pages==math.ceil(personal/pageSize))
        local fromPages=Profile(client.." / "..personal.." local observations / paged reopen",function()
            return assert(ns.PersonalHistory.OpenLocal(client,owner,paged))
        end)
        assert(Equal(plain,fromPages.Save()) and Equal(localHistory.Snapshot(),fromPages.Snapshot()))
        local snap=Profile(client.." / "..personal.." local observations / full statistics",function()return fromPages.Snapshot() end)
        local last=Profile(client.." / "..personal.." local observations / last page",function()
            return assert(fromPages.ReadLocalPage(#paged.pages))
        end)
        assert(#last.history==personal-(#paged.pages-1)*pageSize)
        local one=assert(fromPages.ReadLocalRow(personal))
        assert(Equal(one,snap.history[personal]) and Equal(one,fromPages.FindLocalRow(one.id)))
        one.outcome="tampered"
        assert(Equal(fromPages.FindLocalRow(one.id),snap.history[personal]))
        assert(Equal(fromPages.ReadLocalRow(1),snap.history[1]))
        assert(not fromPages.ReadLocalRow(0) and not fromPages.ReadLocalRow(personal+1)
            and not fromPages.FindLocalRow("missing") and not fromPages.FindLocalRow({}))
        local seen=0
        for p=1,#paged.pages do
            local page=assert(fromPages.ReadLocalPage(p))
            for _,row in ipairs(page.history) do seen=seen+1;assert(Equal(row,snap.history[seen])) end
        end
        assert(seen==personal and not fromPages.ReadLocalPage(#paged.pages+1))
        assert(Size(paged)<Size(plain))
        local extra=Observation(personal+1);extra.scope="LOCAL"
        local pok,pwhy=fromPages.Observe("run-1",extra);assert(not pok and pwhy=="capacity")
        local ok,why=reopened.Observe("run-1",extra);assert(not ok and why=="capacity")
        print(string.format("%s: local history estimated serialized payload %d -> %d bytes; %d observations exact flat/compact/paged roundtrip PASS",
            client,Size(plain),Size(packed),personal))
    end
    local expandedBytes=Size(roots.clients[client].ledger)
    assert(OpenStorage().CompactEvidence() and writes==3)
    local compactBytes=Size(roots.clients[client].ledger)
    assert(compactBytes<expandedBytes and roots.clients[client].ledger.version==2)
    assert(Equal(corrected,OpenStorage().ReadSeasonArchive(asOf)))
    local view=assert(OpenStorage().OpenCompetitiveView(asOf))
    local profile=assert(view.Profile(first.player1))
    local summary=assert(view.ProfileSummary(first.player1))
    assert(profile.stats.games==summary.stats.games and summary.stats.progression==nil)
    local p=view.Progression(first.player1,corrected.season,0,100)
    assert(p.total==#profile.stats.progression)
    local board=view.Leaderboard(corrected.season,0,100,"","wins")
    assert(board.total==board.knownRanked and Equal(board,view.Leaderboard(corrected.season,0,100,"","wins")))
    assert(view.Personal().overall.wins==personal and writes==3)
    print(string.format("%s: compact ledger estimated serialized payload %d -> %d bytes; full replay parity and paginated read view PASS",client,expandedBytes,compactBytes))
    print(string.format("%s: %d records; %d personal observations; %d pages; %d frames; %d bytes; full export once %.2f ms; all requested pages %.2f ms; replay %.2f ms; wire processing %.2f ms; archive reopen and historical correction PASS",client,limit,personal,limit/16,frames,bytes,oldMS,newMS,replayMS,syncMS))
end

-- Multiple independent peers with disjoint histories and late corrections.
-- Each catch-up is driven through the real simulated packet lifecycle.
for _,client in ipairs({"forever","retail"}) do
    local function Node() return assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch)) end
    local a,b,c=Node(),Node(),Node()
    for i=1,384 do
        local r=Record(client,i);local t=epoch+i*4000
        local node=({a,b,c})[(i-1)%3+1];assert(node.Observe(r,t,t))
    end
    -- B knows a conflicting outcome for a match owned by A. C has a
    -- conflicting clock for one owned by B. Neither is a trusted authority.
    local first=Record(client,1)
    first.winner,first.loser=first.loser,first.winner
    first.statement1,first.statement2=first.statement1:gsub("|won|","|lost|"),first.statement2:gsub("|lost|","|won|")
    assert(b.Observe(first,epoch+4000,epoch+4000))
    assert(c.Observe(Record(client,2),epoch+8001,epoch+8001))
    local tick,seq,packetCount=0,0,0
    local from,to="Player-1-AAA","Player-2-BBB"
    local function Pull(source,target,mode)
        seq=seq+1
        local q=assert(ns.SyncProtocol.NewCatchupSimulated(client,target,"multi-"..seq,from,mode))
        local r=assert(ns.SyncProtocol.NewResponder(client,source))
        for _=1,10000 do
            local st=q.GetStatus()
            if st.state~="working" then
                assert(st.state=="summary_agrees" or st.state=="differences_remaining" or st.state=="audit_received",st.state)
                assert(st.restarts==0 and st.completeness=="unknown")
                return st
            end
            local msg,why=q.Poll(tick)
            if msg then
                assert(#msg+3<=240);packetCount=packetCount+1
                assert(r.Begin(msg,to,to,tick))
                local packets={}
                while true do
                    local body=r.Next(tick);if not body then break end
                    assert(#body+3<=240);packets[#packets+1]=body
                    packetCount=packetCount+1;tick=tick+0.5
                end
                for i=#packets,1,-1 do assert(q.Receive(packets[i],from,tick)) end
                tick=tick+2
            else
                assert(why=="preparing" or why=="backoff",why)
                tick=tick+2
            end
        end
        error("multi-peer catch-up exceeded fixture step limit")
    end
    Pull(a,b,"delta");Pull(b,c,"delta");Pull(c,a,"audit");Pull(c,b,"delta")
    assert(Equal(a.Save(),b.Save()) and Equal(b.Save(),c.Save()),"multi-peer union")
    local opts={epoch=epoch,asOf=epoch+384*4000}
    local result=assert(a.ReplaySeasonSimulated(opts))
    assert(result.knownMatched==383 and result.disputed==1 and result.timeDisputed==1 and result.matched==382)
    assert(Equal(result,b.ReplaySeasonSimulated(opts)) and Equal(result,c.ReplaySeasonSimulated(opts)))
    local steady=Pull(a,b,"delta");assert(steady.state=="summary_agrees" and steady.pages==0 and steady.requests==1)
    local audit=Pull(a,b,"audit");assert(audit.state=="audit_received" and audit.pages==24)
    assert(Equal(a.Save(),b.Save()))
    print(string.format("%s: three peers, 384 unique matches, late outcome/clock disputes, relay, steady-state and exact audit; %d simulated packets; PASS",client,packetCount))
end
assert(loadfile("tools/community/fixtures/RankedCapacity.lua"))(ns,Equal)
