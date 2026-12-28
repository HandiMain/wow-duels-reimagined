local _,ns=...
-- Offline-only storage regression tests. Inspect actual private functions
-- in ordinary Lua 5.1; never register test hooks or touch player data.
local P=assert(ns.CompetitiveStorage)
local function Upvalue(fn,want)
    for i=1,255 do
        local name,value=debug.getupvalue(fn,i)
        if not name then break end
        if name==want then return value end
    end
    error("Missing offline storage test upvalue: "..want)
end
local Build=assert(Upvalue(P.NewSimulated,"Build"))
local Root=assert(Upvalue(Build,"Root"))
local OpenPeerEvidence=assert(Upvalue(Root,"OpenPeerEvidence"))
local SavePeerEvidence=assert(Upvalue(Root,"SavePeerEvidence"))
local TournamentJournal=assert(Upvalue(Root,"TournamentJournal"))
local PeerEvidenceCount=assert(Upvalue(Build,"PeerEvidenceCount"))
local SessionStats=assert(Upvalue(Build,"SessionStats"))
-- Independent expected schema version and numeric boundary.
local VERSION,MAX=2,2147483647
local T={}
function T.RunPopulationSelfTest(emit)
    emit=type(emit)=="function" and emit or function() end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local function Equal(x,y)
        if type(x)~=type(y) then return false end
        if type(x)~="table" then return x==y end
        for k,v in pairs(x) do if not Equal(v,y[k]) then return false end end
        for k in pairs(y) do if x[k]==nil then return false end end
        return true
    end
    local epoch=1000
    local a,b="Player-1-AAA","Player-2-BBB"
    local S=ns.CompetitiveScope
    for _,client in ipairs({"retail","forever"}) do
        local mode=client=="retail" and "retail" or "pvp"
        local function Key(region,faction,ruleset) return assert(S.Key({client=client,region=region,ruleset=ruleset or mode,faction=faction})) end
        local one,two,three=Key("EU","Horde"),Key("US","Horde"),Key("EU","Alliance")
        local function Node(key) return assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,key)) end
        local function Record(key,n)
            local prefix=assert(S.TokenPrefix(key,client))
            local session=prefix.."a-"..n..":"..prefix.."b-"..n
            local x=table.concat({"2",client,session,a,b,"won",n,epoch+n},"|")
            local y=table.concat({"2",client,session,b,a,"lost",n,epoch+n},"|")
            return assert(ns.ResultConfirmation.DecodePeerStatements(client,x,y))
        end
        local function Add(node,key,n) assert(node.Observe(Record(key,n),epoch+n,epoch+n)) end
        Case(client.." scoped results reject region and faction mixing atomically",function()
            local x=Node(one);Add(x,one,1)
            local rev=x.GetEvidenceRevision()
            for _,key in ipairs({two,three}) do
                assert(not x.Observe(Record(key,2),epoch+2,epoch+2))
                local y=Node(key);Add(y,key,2)
                assert(not x.MergeSaved(y.Save()))
                assert(not x.Receive(y.ExportPage("p-1",1),b,b,"p-1"))
                local forged=y.ExportPage("p-1",1);forged.population=one
                assert(not x.Receive(forged,b,b,"p-1"))
                assert(not x.PlanDelta(y.DeltaSummary()))
            end
            assert(x.GetEvidenceRevision()==rev)
            assert(x.ReplaySeasonPeer({epoch=epoch,asOf=epoch+3}).knownMatched==1)
        end)
        Case(client.." exact compact persistence preserves other populations and legacy records",function()
            local x,y=Node(one),Node(two);Add(x,one,1);Add(y,two,2)
            -- A disputed match with a different timestamp pair must survive
            -- v3 roundtrip and remain disputed; no new result is inferred.
            Add(x,one,4)
            local disputed=Record(one,4)
            local sx=table.concat({"2",client,disputed.session,a,b,"lost",4,epoch+5},"|")
            local sy=table.concat({"2",client,disputed.session,b,a,"won",4,epoch+5},"|")
            local other=assert(ns.ResultConfirmation.DecodePeerStatements(client,sx,sy))
            assert(x.Observe(other,other.time1,other.time2))
            local legacy=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch))
            local lx=table.concat({"2",client,"a-3:b-3",a,b,"won",3,epoch+3},"|")
            local ly=table.concat({"2",client,"a-3:b-3",b,a,"lost",3,epoch+3},"|")
            assert(legacy.Observe(assert(ns.ResultConfirmation.DecodePeerStatements(client,lx,ly)),epoch+3,epoch+3))
            local raw={version=VERSION,scope="LOCAL",kind="account",clients={[client]={probe=7,
                peerEvidence=assert(SavePeerEvidence(client,legacy)),
                peerPopulations={[one]=assert(SavePeerEvidence(client,x,one,2)),[two]=assert(SavePeerEvidence(client,y,two,2))}}}}
            local clean=assert(Root(raw,"account",nil,"LOCAL"))
            local part=clean.clients[client]
            assert(Equal(raw,clean) and part.probe==7 and part.peerEvidence.version==1 and part.peerPopulations[one].version==2)
            local r=assert(OpenPeerEvidence(client,part.peerPopulations[one],one))
            assert(r.GetPopulation()==one and Equal(r.Save(),x.Save()))
            local before=r.ReplaySeasonPeer({epoch=epoch,asOf=epoch+6})
            assert(before and before.knownMatched==1)
            local old=part.peerPopulations[one]
            local packed=assert(SavePeerEvidence(client,r,one,3))
            assert(packed.version==3 and packed.clocks==nil and Equal(packed.ledger,old.ledger))
            local reopened=assert(OpenPeerEvidence(client,packed,one))
            assert(Equal(reopened.Save(),x.Save()))
            assert(Equal(before,reopened.ReplaySeasonPeer({epoch=epoch,asOf=epoch+6})))
            assert(not OpenPeerEvidence(client,packed,two) and not OpenPeerEvidence(client,packed))
            packed.clocks=old.clocks
            assert(not OpenPeerEvidence(client,packed,one)) -- reject redundant or forged clock fields
            packed.clocks=nil
            local bad=assert(SavePeerEvidence(client,x,one,2))
            bad.clocks[disputed.id]=nil
            assert(not OpenPeerEvidence(client,bad,one)) -- older envelopes still validate every clock
            part.peerPopulations[one]=packed
            local migrated=assert(Root(clean,"account",nil,"LOCAL"))
            assert(Equal(migrated.clients[client].peerPopulations[two],raw.clients[client].peerPopulations[two]))
            assert(Equal(migrated.clients[client].peerEvidence,raw.clients[client].peerEvidence))
            assert(Equal(migrated.clients[client].peerPopulations[one],packed))
            local segmented=assert(SavePeerEvidence(client,reopened,one))
            assert(segmented.version==4 and segmented.clocks==nil and segmented.ledger.version==3 and segmented.ledger.count==2)
            local exact=assert(OpenPeerEvidence(client,segmented,one))
            assert(Equal(exact.Save(),x.Save()) and Equal(exact.ReplaySeasonPeer({epoch=epoch,asOf=epoch+6}),before))
            assert(Equal(exact.DeltaSummary(),x.DeltaSummary()) and Equal(exact.Export("segment"),x.Export("segment")))
            -- Both compact loaders and the old flat entry point must own
            -- detached records, not retain mutable input or share node state.
            for _,version in ipairs({3,4}) do
                local input=assert(SavePeerEvidence(client,x,one,version))
                local a1=assert(OpenPeerEvidence(client,input,one))
                local a2=assert(OpenPeerEvidence(client,input,one))
                local entry=version==4 and input.ledger.segments[ns.MatchLedger.SegmentForID(disputed.id)][disputed.id] or input.ledger.entries[disputed.id]
                entry[1]="corrupt"
                assert(not OpenPeerEvidence(client,input,one))
                assert(Equal(a1.Save(),x.Save()) and Equal(a2.Save(),x.Save()))
                Add(a1,one,7)
                assert(not Equal(a1.Save(),a2.Save()) and Equal(a2.Save(),x.Save()))
                local foreign=assert(SavePeerEvidence(client,y,two,version))
                foreign.population=one
                assert(not OpenPeerEvidence(client,foreign,one))
            end
            local flat=x.Save()
            local flatNode=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,flat,one))
            flat.ledger.entries[disputed.id][1].winner="corrupt"
            flat.clocks[disputed.id][1][1]=0
            assert(Equal(flatNode.Save(),x.Save()) and not ns.LeaderboardSync.OpenSeasonPeer(client,epoch,flat,one))
            -- Both live read paths use these format-independent projections.
            -- v3/v4 have no persisted clocks and v4 has no flat entries.
            assert(PeerEvidenceCount(nil)==0 and PeerEvidenceCount(part.peerEvidence)==1)
            for _,rawEvidence in ipairs({old,packed,segmented}) do
                local node=assert(OpenPeerEvidence(client,rawEvidence,one))
                local evidence,clocks=node.ReadEvidence()
                assert(PeerEvidenceCount(rawEvidence)==2 and #evidence.matched==1 and #evidence.disputed==1)
                assert(Equal(clocks,x.Save().clocks))
                assert(Equal(evidence,assert(ns.MatchLedger.OpenPeer(client,x.Save().ledger)).Snapshot()))
                local direct=assert(SavePeerEvidence(client,node,one,rawEvidence.version,true))
                assert(Equal(direct,rawEvidence))
                local disk,clockCopy=node.SaveDiskEvidence(rawEvidence.version==4,true)
                clockCopy[disputed.id][1][1]=0
                local bucket=rawEvidence.version==4 and disk.segments[ns.MatchLedger.SegmentForID(disputed.id)] or disk.entries
                bucket[disputed.id][1]="corrupt"
                assert(Equal(node.Save(),x.Save()))
                evidence.matched[1].winner="changed";clocks[disputed.id][1][1]=0
                local freshEvidence,freshClocks=node.ReadEvidence()
                assert(freshEvidence.matched[1].winner~="changed" and Equal(freshClocks,x.Save().clocks))
            end
            assert(not OpenPeerEvidence(client,segmented,two))
            local malformed=assert(SavePeerEvidence(client,reopened,one))
            malformed.ledger.count=3;assert(not OpenPeerEvidence(client,malformed,one))
            malformed=assert(SavePeerEvidence(client,reopened,one));malformed.version=3
            assert(not OpenPeerEvidence(client,malformed,one))
            malformed=assert(SavePeerEvidence(client,reopened,one));malformed.ledger=packed.ledger
            assert(not OpenPeerEvidence(client,malformed,one))
            malformed=assert(SavePeerEvidence(client,reopened,one));malformed.clocks=old.clocks
            assert(not OpenPeerEvidence(client,malformed,one))
            local g=ns.MatchLedger.SegmentForID(disputed.id)
            local wrong=g%ns.MatchLedger.GetSegmentCount()+1
            malformed=assert(SavePeerEvidence(client,reopened,one))
            malformed.ledger.segments[wrong]=malformed.ledger.segments[wrong] or {}
            malformed.ledger.segments[wrong][disputed.id]=malformed.ledger.segments[g][disputed.id]
            assert(not OpenPeerEvidence(client,malformed,one))
            malformed=assert(SavePeerEvidence(client,reopened,one))
            malformed.ledger.segments[g][disputed.id][2]="invalid"
            assert(not OpenPeerEvidence(client,malformed,one))
            part.peerPopulations[one]=segmented
            local again=assert(Root(clean,"account",nil,"LOCAL"))
            assert(Equal(again.clients[client].peerPopulations[one],segmented))
            assert(Equal(again.clients[client].peerPopulations[two],raw.clients[client].peerPopulations[two]))
            assert(Equal(again.clients[client].peerEvidence,raw.clients[client].peerEvidence))
            -- Evidence on either side of rollover, then a late contradiction.
            -- Chronology/carry and pair budgets must match the old encoding.
            local seasonal=Node(one)
            local boundary=ns.SeasonRules.DURATION
            for _,n in ipairs({boundary-3,boundary-2,boundary-1,boundary}) do Add(seasonal,one,n) end
            local opts={epoch=epoch,asOf=epoch+boundary+10}
            local baseline=assert(seasonal.ReplaySeasonPeer(opts))
            assert(baseline.season==2 and baseline.history[1] and baseline.changes[4].weight==2)
            local oldSeason=assert(OpenPeerEvidence(client,assert(SavePeerEvidence(client,seasonal,one,3)),one))
            local newSeason=assert(OpenPeerEvidence(client,assert(SavePeerEvidence(client,seasonal,one)),one))
            assert(Equal(baseline,newSeason.ReplaySeasonPeer(opts)))
            local prev=Record(one,boundary-1)
            local sx2=table.concat({"2",client,prev.session,a,b,"lost",boundary-1,epoch+boundary},"|")
            local sy2=table.concat({"2",client,prev.session,b,a,"won",boundary-1,epoch+boundary},"|")
            local correction=assert(ns.ResultConfirmation.DecodePeerStatements(client,sx2,sy2))
            assert(correction.id==prev.id)
            assert(oldSeason.Observe(correction,correction.time1,correction.time2))
            assert(newSeason.Observe(correction,correction.time1,correction.time2))
            local corrected=assert(newSeason.ReplaySeasonPeer(opts))
            assert(corrected.disputed==1 and Equal(corrected,oldSeason.ReplaySeasonPeer(opts)))
            local final=assert(SavePeerEvidence(client,newSeason,one))
            assert(#final.ledger.segments[ns.MatchLedger.SegmentForID(prev.id)][prev.id]==4)
            assert(Equal(corrected,assert(OpenPeerEvidence(client,final,one)).ReplaySeasonPeer(opts)))
            assert(not OpenPeerEvidence(client,part.peerEvidence,one))
            assert(not OpenPeerEvidence(client,part.peerPopulations[two],one))
            part.peerPopulations[three]=part.peerPopulations[one]
            assert(not Root(clean,"account",nil,"LOCAL"))
            assert(raw.clients[client].peerPopulations[three]==nil and raw.clients[client].peerEvidence.version==1)
        end)
        Case(client.." scoped request and response are bound to the exact community",function()
            local x,y,z=Node(one),Node(one),Node(two);Add(y,one,1);Add(z,two,2)
            local q=assert(ns.SyncProtocol.NewRequester(client,x,"test"))
            local good=assert(ns.SyncProtocol.NewResponder(client,y))
            local wrong=assert(ns.SyncProtocol.NewResponder(client,z))
            local req=assert(q.Begin(b,1,0))
            assert(not wrong.Begin(req,a,a,0))
            local legacy=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch))
            assert(not ns.SyncProtocol.NewRequester(client,legacy,"test"))
            assert(good.Begin(req,a,a,0))
            local t=0
            while true do
                local packet,why=good.Next(t)
                if not packet then assert(why=="idle");break end
                assert(q.Receive(packet,b,t));t=t+1
            end
            assert(x.ReplaySeasonPeer({epoch=epoch,asOf=epoch+3}).knownMatched==1)
            assert(x.PlanDelta(y.DeltaSummary()).different==0)
        end)
        Case(client.." scoped handshake rejects a foreign token and accepts matching peer",function()
            local messages={}
            local function send(body) messages[#messages+1]=body;return true end
            local x=ns.PeerAgreement.NewPeer(client,S.TokenPrefix(one,client).."test",function()return 0 end,function()return true end,send,one)
            assert(x.Begin({state="challenge",direction="incoming",kind="standard",me=a,peer=b},
                {state="compatible",protocol="1",guid=b,key="peer",expiresAt=8},true,"R"))
            local wrong=S.TokenPrefix(two,client).."remote-1"
            local right=S.TokenPrefix(one,client).."remote-1"
            x.Receive(table.concat({"O","2",client,b,a,wrong,"-","R"},"|"),"peer")
            assert(#messages==0)
            x.Receive(table.concat({"O","2",client,b,a,right,"-","R"},"|"),"peer")
            assert(#messages==1)
        end)
    end
    Case("local recording and launch calendar configured",function()
        assert(P.LocalRecordingEnabled() and P.PeerEpoch()==1798416000 and S.RankedReady())
        assert(not P.ActivePeerSchedule(1798415999))
        assert(P.ActivePeerSchedule(1798416000).season==1)
        assert(P.ActivePeerSchedule(1798416001).season==1)
        assert(P.ActivePeerSchedule(1798416000+84*86400-1).season==1)
    end)
    return pass,fail
end

function T.RunSessionSelfTest()
    local h={scope="LOCAL",client="retail",character="Player-1-AAA",history={{outcome="won"},{outcome="lost",matchID="a",statement="own-a"},{outcome="they_fled"},{outcome="unknown"},{outcome="won",matchID="b",statement="own-b"}}}
    local replay={scope="PEER",client="retail",changes={{id="a",weight=1,loser=h.character,loss=15},{id="b",weight=1,winner=h.character,gain=30},{id="b",weight=1,winner=h.character,gain=30},{id="unlinked",weight=1,winner=h.character,gain=99}}}
    local evidence={scope="PEER",client="retail",matched={{id="a",player1=h.character,statement1="own-a"},
        {id="b",player2=h.character,statement2="own-b"},{id="unlinked",player1=h.character,statement1="other"}}}
    local v=assert(SessionStats(h,1,replay,evidence));assert(v.total==4 and v.wins==2 and v.losses==1 and v.unknown==1 and math.abs(v.winRate-2/3)<.001 and v.rating==15)
    assert(SessionStats(h,1,replay).rating==nil)
    replay.changes[1].loserRankBefore="Unranked"
    replay.changes[1].loserRankAfter="Aspirant"
    assert(SessionStats(h,1,replay,evidence).rating==30)
    for i=2,3 do replay.changes[i].winnerRankAfter="Unranked" end
    assert(SessionStats(h,1,replay,evidence).rating==nil)
    for i=2,3 do replay.changes[i].winnerRankAfter=nil end
    replay.changes[1].loserRankBefore=nil;replay.changes[1].loserRankAfter=nil
    evidence.matched[2].statement2="foreign";assert(SessionStats(h,1,replay,evidence).rating==-15)
    evidence.matched[1].statement1="foreign";assert(SessionStats(h,1,replay,evidence).rating==nil)
    evidence.matched[1].statement1="own-a";evidence.matched[2].statement2="own-b"
    evidence.client="forever";assert(SessionStats(h,1,replay,evidence).rating==nil)
    evidence.client="retail"
    v=assert(SessionStats(h,5));assert(v.total==0 and v.winRate==nil and v.rating==nil)
    assert(not SessionStats(h,6));replay.scope="SIMULATED";assert(SessionStats(h,1,replay).rating==nil)
    h.scope="SIMULATED";assert(not SessionStats(h,0));assert(P.LocalRecordingEnabled())
    -- Both encodings must preserve run counters and the exact session row
    -- boundary, including through a storage-owner write.
    for _,client in ipairs({"forever","retail"}) do
        local me="Player-1-AAA"
        local hist=assert(ns.PersonalHistory.OpenLocal(client,me))
        local function R(n,out)
            return {scope="LOCAL",client=client,id=n,kind="standard",opponent={guid="Player-2-BBB",display="Rival"},
                acceptedAt=1,endedAt=2,outcome=out,endType="knockout",reason="matching_result_and_finish",
                outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
        end
        assert(hist.Observe("run-1",R(1,"won")));assert(hist.Observe("run-2",R(1,"lost")))
        for _,raw in ipairs({hist.Save(),hist.SaveCompact(),hist.SavePaged()}) do
            local a,c,writes=nil,{version=VERSION,kind="character",owner=me,scope="LOCAL",clients={
                [client]={probe=0,runCounter=2,sessionStartIndex=1,localHistory=raw}}},0
            local d=Build(function()return a,c end,function(x,y)a=x;c=y;writes=writes+1 end,
                function()return client end,function()return me end)
            d.MarkLoaded()
            local snap=assert(d.ReadLocalHistory())
            assert(snap.overall.total==2 and SessionStats(snap,1).losses==1)
            assert(d.ReadLocalCapacity().history.used==2 and writes==0)
            -- Cached read projections cannot escape as mutable aliases.
            snap.history[1].outcome="lost";snap.overall.wins=0
            local cap=d.ReadLocalCapacity();cap.history.used=0
            assert(d.ReadLocalHistory().overall.wins==1 and d.ReadLocalCapacity().history.used==2 and writes==0)
            -- A changed root with identical table identity must not be trusted.
            local part0=c.clients[client];part0.runCounter=0
            assert(not d.ReadLocalHistory() and not d.ReadLocalCapacity() and writes==0)
            part0.runCounter=2
            assert(d.ReadLocalHistory().overall.total==2 and d.ReadLocalCapacity().history.used==2)
            assert(d.Probe() and writes==1)
            local part=c.clients[client]
            assert(part.localHistory.version==raw.version and part.sessionStartIndex==1 and part.runCounter==2)
            assert(d.ReadLocalHistory().overall.wins==1)
            assert(not d.RecordLocalObservation("run-1",R(2,"won")) and writes==1)
            assert(not d.RecordLocalObservation("run-2",R(2,"won"),{scope="PEER"}) and writes==1)
            part.runCounter=1;assert(d.Snapshot().state=="unavailable" and not d.Probe() and writes==1)
            part.runCounter=2;part.sessionStartIndex=3;assert(d.Snapshot().state=="unavailable" and writes==1)
        end
    end
    return true
end
function T.RunTournamentTestStorageSelfTest()
    if P.TournamentTestEnabled() then return nil,"Private test gate enabled." end
    local owner,client="Player-1-TESTSTORAGE","retail"
    local a,c,writes=nil,nil,0
    local d=Build(function()return a,c end,function(x,y)a=x;c=y;writes=writes+1 end,
        function()return client end,function()return owner end)
    d.MarkLoaded()
    local journal=assert(TournamentJournal(client,owner,nil))
    assert(not d.ReadTournamentTestJournal() and not d.CommitTournamentTestJournal(0,journal,"query") and writes==0)
    c={version=VERSION,kind="character",owner=owner,scope="LOCAL",clients={
        retail={probe=0,runCounter=0,tournamentTestJournal={scope="PRIVATE_TEST",version=1,journal=journal}}}}
    assert(d.Snapshot().state=="ready")
    assert(d.Probe() and writes==1 and c.clients.retail.tournamentTestJournal.scope=="PRIVATE_TEST")
    c.clients.retail.tournamentTestJournal.scope="SIMULATED"
    assert(d.Snapshot().state=="unavailable" and not d.Probe() and writes==1)
    return true
end
function T.RunSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    Case("session statistics projection and local recording isolation",T.RunSessionSelfTest)
    local me,alt="Player-1-AAA","Player-2-BBB"
    for _,client in ipairs({"forever","retail"}) do
        local other=client=="forever" and "retail" or "forever"
        local function Fixture()
            local f={client=client,owner=me,writes=0}
            function f.open(load)
                local d=Build(function()return f.a,f.c end,function(a,c)f.a=a;f.c=c;f.writes=f.writes+1 end,
                    function()return f.client end,function()return f.owner end)
                if load~=false then d.MarkLoaded() end
                return d
            end
            return f
        end
        Case(client.." before load and read-only defaults",function()
            local f=Fixture();local d=f.open(false);assert(d.Snapshot().reason=="not_loaded" and not d.Probe())
            d.MarkLoaded();local s=d.Snapshot();assert(s.state=="ready" and s.accountProbe==0 and s.characterProbe==0 and f.writes==0 and f.a==nil and f.c==nil)
        end)
        Case(client.." explicit probe and simulated reload",function()
            local f=Fixture();local d=f.open();assert(d.Probe());local s=f.open().Snapshot();assert(s.accountProbe==1 and s.characterProbe==1 and f.writes==1)
            assert(f.open().Probe());s=d.Snapshot();assert(s.accountProbe==2 and s.characterProbe==2)
        end)
        Case(client.." character switching and return",function()
            local f=Fixture();local d=f.open();assert(d.Probe());local saved=f.c;f.c=nil;f.owner=alt
            local s=f.open().Snapshot();assert(s.accountProbe==1 and s.characterProbe==0)
            assert(f.open().Probe());f.c=saved;f.owner=me;s=f.open().Snapshot();assert(s.accountProbe==2 and s.characterProbe==1)
        end)
        Case(client.." fresh character with existing account and no history",function()
            local f=Fixture();local d=f.open();local s=d.Snapshot()
            assert(s.state=="ready" and s.validation.account=="empty" and s.validation.character=="empty"
                and s.validation.history=="empty" and s.validation.migration=="roundtrip_pass" and f.writes==0)
            assert(d.Prepare());local shared=f.a;f.c=nil;f.owner=alt
            s=f.open().Snapshot()
            assert(s.state=="ready" and s.validation.account=="valid_current" and s.validation.character=="empty"
                and s.validation.history=="empty" and f.a==shared and f.c==nil and f.writes==1)
            assert(f.open().StartSession(true))
            s=f.open().Snapshot()
            assert(s.state=="ready" and s.validation.history=="empty")
            f.a.clients[client]={probe=0,challengeProgress={version=999}}
            f.c=nil
            local old=f.a;local before=f.writes
            s=f.open().Snapshot()
            assert(s.reason=="invalid_or_unsupported_storage" and s.validation.account=="invalid_challenge_progress"
                and s.validation.character=="empty",tostring(s.reason).."/"..tostring(s.validation.account).."/"..tostring(s.validation.character))
            assert(not f.open().Prepare() and f.a==old and f.c==nil and f.writes==before,"invalid account must preserve roots")
        end)
        Case(client.." mismatched character root rejected",function()
            local f=Fixture();local d=f.open();d.Probe();local a,c=f.a,f.c;f.owner=alt
            local s=d.Snapshot();assert(s.validation.account=="valid_current" and s.validation.character=="owner_mismatch")
            assert(not d.Probe() and s.state=="unavailable" and f.a==a and f.c==c and f.writes==1)
        end)
        Case(client.." client partition separation",function()
            local f=Fixture();local d=f.open();d.Probe();f.client=other;local s=d.Snapshot();assert(s.accountProbe==0 and s.characterProbe==0)
            d.Probe();d.Probe();f.client=client;s=d.Snapshot();assert(s.accountProbe==1 and s.characterProbe==1)
            f.client=other;s=d.Snapshot();assert(s.accountProbe==2 and s.characterProbe==2)
        end)
        Case(client.." unknown schema preserved",function()
            local f=Fixture();local d=f.open();d.Probe();f.a.version=3;local a,c=f.a,f.c
            assert(not d.Probe() and f.a==a and f.c==c and f.a.version==3 and f.writes==1)
        end)
        Case(client.." corrupt character refuses both writes",function()
            local f=Fixture();local d=f.open();d.Probe();f.c.clients[client].probe=-1;local a,c=f.a,f.c
            assert(not d.Probe() and f.a==a and f.c==c and f.a.clients[client].probe==1 and f.writes==1)
        end)
        Case(client.." unknown fields not silently stripped",function()
            local f=Fixture();local d=f.open();d.Probe();f.a.clients[client].records={}
            assert(not d.Probe() and type(f.a.clients[client].records)=="table" and f.writes==1)
        end)
        Case(client.." unavailable identity and unsupported client",function()
            local f=Fixture();local d=f.open();f.owner=nil;assert(not d.Probe());f.owner=me;f.client="unsupported"
            assert(not d.Probe() and f.writes==0)
        end)
        Case(client.." bounded counters and independent snapshots",function()
            local f=Fixture();local d=f.open();d.Probe();local s=d.Snapshot();s.accountProbe=99;assert(d.Snapshot().accountProbe==1)
            f.c.clients[client].probe=MAX;assert(not d.Probe() and f.a.clients[client].probe==1 and f.writes==1)
        end)
    end
    Case("live SavedVariables untouched by isolated storage QA",function()
        -- The fixture engine never uses the live writer.
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.rankEligible==false)
    end)
    return passed,failed
end

function T.RunRecordSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local me,peer,alt="Player-1-AAA","Player-2-BBB","Player-3-CCC"
    for _,client in ipairs({"forever","retail"}) do
        local function Fixture(scope)
            local f={owner=me,client=client,writes=0}
            function f.open()
                local d=Build(function()return f.a,f.c end,function(a,c)f.a=a;f.c=c;f.writes=f.writes+1 end,
                    function()return f.client end,function()return f.owner end,scope or "SIMULATED")
                d.MarkLoaded();return d
            end
            return f
        end
        local function Observation(n,out)
            return {scope="SIMULATED",client=client,id=n,kind="standard",opponent={guid=peer},acceptedAt=10,endedAt=20,
                outcome=out or "won",endType="knockout",reason="matching_result_and_finish",outcomeObserved=true,
                finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
        end
        local function Agreement()
            return {scope="SIMULATED",state="candidate",candidate=true,rankEligible=false,session="a-1:b-1"}
        end
        local function Record(reverse)
            local session=Agreement().session
            local x,y=reverse and "lost" or "won",reverse and "won" or "lost"
            return {scope="SIMULATED",version="1",client=client,session=session,id=client.."|"..me.."|"..peer.."|"..session,
                player1=me,player2=peer,winner=reverse and peer or me,loser=reverse and me or peer,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,session,me,peer,x,"1"},"|"),statement2=table.concat({"1",client,session,peer,me,y,"2"},"|")}
        end
        Case(client.." v1 migration preserves counters / explicit prepare",function()
            local f=Fixture("LOCAL");f.a={version=1,kind="account",clients={[client]={probe=4}}}
            f.c={version=1,kind="character",owner=me,clients={[client]={probe=2}}}
            local d=f.open();assert(not d.Snapshot().prepared and f.writes==0);assert(d.Prepare());assert(d.Prepare())
            local s=f.open().Snapshot();assert(s.prepared and s.version==2 and s.accountProbe==4 and s.characterProbe==2 and f.writes==1)
        end)
        Case(client.." record roundtrip / local run IDs survive reopen",function()
            local f=Fixture();local d=f.open();assert(d.UpdateRecords(true,function(l,h,run) assert(run=="run-1");return h.Observe(run,Observation(1),Agreement()) end))
            assert(f.open().UpdateRecords(false,function(l,h,run) assert(run=="run-1" and not h.Observe(run,Observation(1),Agreement()));return l.Insert(Record()) end))
            local s=f.open().ReadRecords();assert(s.history.categories.matched.total==1 and s.history.overall.total==1 and #s.ledger.matched==1)
            assert(f.open().UpdateRecords(true,function(l,h,run) assert(run=="run-2");return h.Observe(run,Observation(1,"lost")) end))
            s=f.open().ReadRecords();assert(s.runCounter==2 and s.history.overall.total==2 and s.history.overall.winRate==0.5)
        end)
        Case(client.." late dispute persists across reopen",function()
            local f=Fixture();assert(f.open().UpdateRecords(true,function(l,h,run) assert(h.Observe(run,Observation(1),Agreement()));return l.Insert(Record()) end))
            assert(f.open().UpdateRecords(false,function(l)return l.Insert(Record(true)) end))
            local s=f.open().ReadRecords();assert(#s.ledger.disputed==1 and s.history.categories.disputed.total==1 and s.history.categories.matched.total==0 and s.history.overall.wins==1)
        end)
        Case(client.." account ledger shared / character history isolated",function()
            local f=Fixture();assert(f.open().UpdateRecords(true,function(l,h,run)assert(h.Observe(run,Observation(1),Agreement()));return l.Insert(Record())end))
            local saved=f.c;f.c=nil;f.owner=alt;local s=f.open().ReadRecords();assert(#s.ledger.matched==1 and s.history.overall.total==0 and s.runCounter==0)
            f.c=saved;f.owner=me;assert(f.open().ReadRecords().history.overall.total==1)
        end)
        Case(client.." invalid saved evidence and rejected edit preserve roots",function()
            local f=Fixture();assert(f.open().UpdateRecords(true,function(l,h,run)return h.Observe(run,Observation(1))end))
            local a,c=f.a,f.c;assert(not f.open().UpdateRecords(true,function()error("fixture")end));assert(f.a==a and f.c==c and f.writes==1)
            c.clients[client].history.observations[1].result.extra=true
            assert(not f.open().ReadRecords() and not f.open().UpdateRecords(true,function()return true end) and f.c==c and f.a==a)
        end)
        Case(client.." live gate rejects fixtures and record operations",function()
            local f=Fixture("LOCAL");local d=f.open();assert(d.Prepare());assert(not d.ReadRecords() and not d.UpdateRecords(true,function()error("must not run")end))
            local sim=Fixture();assert(sim.open().UpdateRecords(true,function(l,h,run)return h.Observe(run,Observation(1))end))
            f.a=sim.a;f.c=sim.c;assert(d.Snapshot().state=="unavailable" and not d.Prepare() and f.writes==1)
        end)
        Case(client.." invalid run token and unknown outcome roundtrip",function()
            local f=Fixture();assert(not f.open().UpdateRecords(true,function(l,h)return h.Observe("run-99",Observation(1))end));assert(f.writes==0)
            assert(f.open().UpdateRecords(true,function(l,h,run)local r=Observation(1);r.finishObserved=false;return h.Observe(run,r)end))
            local s=f.open().ReadRecords();assert(s.history.overall.unknown==1 and s.history.overall.wins==0)
        end)
    end
    Case("live status remains non-ranking",function()assert(P.GetSnapshot().rankEligible==false)end)
    return passed,failed
end

function T.RunArchiveSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local me,b,c,d="Player-1-AAA","Player-2-BBB","Player-3-CCC","Player-4-DDD"
    local epoch=100;local boundary=epoch+ns.SeasonRules.DURATION
    for _,client in ipairs({"forever","retail"}) do
        local function Fixture(scope)
            local f={owner=me,client=client,writes=0}
            function f.open()
                local x=Build(function()return f.a,f.c end,function(a,z)f.a=a;f.c=z;f.writes=f.writes+1 end,
                    function()return f.client end,function()return f.owner end,scope or "SIMULATED")
                x.MarkLoaded();return x
            end
            return f
        end
        local function Record(n,w,l)
            local x,y=w,l;if y<x then x,y=y,x end;local s="a-"..n..":b-"..n
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..x.."|"..y.."|"..s,
                player1=x,player2=y,winner=w,loser=l,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,x,y,x==w and "won" or "lost","1"},"|"),
                statement2=table.concat({"1",client,s,y,x,y==w and "won" or "lost","2"},"|")}
        end
        local function Add(f,n,w,l,t) local r=Record(n,w,l);assert(f.open().UpdateSeasonEvidence(epoch,r,t,t));return r end
        Case(client.." archive absent read only and live gate",function()
            local f=Fixture();local r,why=f.open().ReadSeasonArchive(epoch);assert(not r and why=="no_archive" and f.writes==0)
            local live=Fixture("LOCAL");assert(not live.open().ReadSeasonArchive(epoch) and not live.open().UpdateSeasonEvidence(epoch,Record(1,me,b),epoch,epoch) and live.writes==0)
        end)
        Case(client.." archive reload rollover and rating progression",function()
            local f=Fixture();for i=1,3 do Add(f,i,me,b,epoch+i) end;Add(f,4,me,c,105);Add(f,5,me,d,106)
            local s=assert(f.open().ReadSeasonArchive(106));local rating=s.players[me].rating;local peak=s.players[me].peakRating
            assert(s.players[me].wins==5 and not s.players[me].rank.provisional and s.character==me)
            Add(f,6,me,b,boundary);s=assert(f.open().ReadSeasonArchive(boundary));local p=s.history[1].players[me]
            assert(s.season==2 and p.rating==rating and p.peakRating==peak and p.wins==5 and #s.changes==6 and s.changes[6].season==2 and s.players[me].credit==4)
            local writes=f.writes;s.history[1].players[me].rating=99999;s.changes[1].gain=0
            local again=assert(f.open().ReadSeasonArchive(boundary));assert(again.history[1].players[me].rating==rating and again.changes[1].gain==100 and f.writes==writes)
        end)
        Case(client.." late evidence rebuilds archived ratings",function()
            local f=Fixture();Add(f,2,me,c,boundary);local before=assert(f.open().ReadSeasonArchive(boundary));assert(not before.history[1])
            Add(f,1,me,b,epoch);local after=assert(f.open().ReadSeasonArchive(boundary));assert(after.history[1].players[me].rating==1100 and after.changes[2].winnerBefore~=before.changes[1].winnerBefore)
            assert(f.open().UpdateSeasonEvidence(epoch,Record(1,b,me),epoch,epoch));local disputed=assert(f.open().ReadSeasonArchive(boundary));assert(disputed.disputed==1 and not disputed.history[1] and disputed.changes[1].winnerBefore==1000)
        end)
        Case(client.." missing and disputed clocks persist",function()
            local f=Fixture();local r=Record(1,me,b);assert(f.open().UpdateSeasonEvidence(epoch,r));local s=assert(f.open().ReadSeasonArchive(boundary));assert(s.missingTime==1 and #s.changes==0)
            assert(f.open().UpdateSeasonEvidence(epoch,r,epoch,epoch));s=assert(f.open().ReadSeasonArchive(boundary));assert(s.history[1].players[me].rating==1100)
            assert(f.open().UpdateSeasonEvidence(epoch,r,epoch+1,epoch+1));s=assert(f.open().ReadSeasonArchive(boundary));assert(s.timeDisputed==1 and not s.history[1] and #s.changes==0)
        end)
        Case(client.." duplicate and schedule mismatch do not write",function()
            local f=Fixture();local r=Add(f,1,me,b,epoch);local a,z=f.a,f.c
            local ok,why=f.open().UpdateSeasonEvidence(epoch,r,epoch,epoch);assert(ok and why=="unchanged" and f.writes==1 and f.a==a and f.c==z)
            assert(not f.open().UpdateSeasonEvidence(epoch+1,r,epoch,epoch) and not f.open().UpdateSeasonEvidence(epoch,r,epoch,epoch+6) and not f.open().ReadSeasonArchive(epoch-1) and f.writes==1)
        end)
        Case(client.." account ledger shared and client partition isolated",function()
            local f=Fixture();Add(f,1,me,b,epoch);local old=f.c;f.c=nil;f.owner=c
            local s=assert(f.open().ReadSeasonArchive(boundary));assert(s.character==c and s.history[1].players[c]==nil and s.history[1].players[me].rating==1100)
            f.client=client=="forever" and "retail" or "forever";assert(not f.open().ReadSeasonArchive(boundary));f.client=client;f.owner=me;f.c=old;assert(f.open().ReadSeasonArchive(boundary).character==me)
        end)
        Case(client.." existing records shared and malformed archive preserved",function()
            local f=Fixture();local r=Add(f,1,me,b,epoch);assert(f.open().UpdateRecords(false,function(l)return l.Insert(Record(2,me,c))end))
            local s=assert(f.open().ReadSeasonArchive(boundary));assert(s.missingTime==1 and #s.changes==1 and #f.open().ReadRecords().ledger.matched==2)
            local a,z,writes=f.a,f.c,f.writes;local part=a.clients[client];part.season.clocks.fake={{epoch,epoch}}
            assert(not f.open().ReadSeasonArchive(boundary) and not f.open().UpdateSeasonEvidence(epoch,r,epoch,epoch) and f.a==a and f.c==z and f.writes==writes)
        end)
    end
    Case("archive live data remains disabled",function()assert(P.GetSnapshot().scope=="LOCAL" and not P.GetSnapshot().rankEligible)end)
    return passed,failed
end

function T.RunCompetitiveViewSelfTest(emit,checkpoint)
    emit=type(emit)=="function" and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
        if checkpoint then checkpoint() end
    end
    local me,b,c,d="Player-1-AAA","Player-2-BBB","Player-3-CCC","Player-4-DDD"
    local epoch=1000;local boundary=epoch+ns.SeasonRules.DURATION
    for _,client in ipairs({"forever","retail"}) do
        local function Fixture(scope)
            local f={owner=me,client=client,writes=0}
            function f.open()
                local x=Build(function()return f.a,f.c end,function(a,z)f.a=a;f.c=z;f.writes=f.writes+1 end,
                    function()return f.client end,function()return f.owner end,scope or "SIMULATED")
                x.MarkLoaded();return x
            end
            return f
        end
        local function Record(n,w,l)
            local x,y=w,l;if y<x then x,y=y,x end;local s="a-"..n..":b-"..n
            return {scope="SIMULATED",version="1",client=client,session=s,id=client.."|"..x.."|"..y.."|"..s,
                player1=x,player2=y,winner=w,loser=l,endType="knockout",rankEligible=false,
                statement1=table.concat({"1",client,s,x,y,x==w and "won" or "lost","1"},"|"),
                statement2=table.concat({"1",client,s,y,x,y==w and "won" or "lost","2"},"|")}
        end
        local function Add(f,n,w,l,t) assert(f.open().UpdateSeasonEvidence(epoch,Record(n,w,l),t,t)) end
        local function Seed(f)
            for i=1,3 do Add(f,i,me,b,epoch+i) end
            Add(f,4,me,c,epoch+4);Add(f,5,me,d,epoch+5)
        end
        local function Observe(f,n,out,peer)
            assert(f.open().UpdateRecords(true,function(_,h,run)
                return h.Observe(run,{scope="SIMULATED",client=client,id=n,kind="standard",
                    opponent={guid=peer},acceptedAt=0,endedAt=10*n,outcome=out,endType="knockout",
                    reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,
                    resultObserved=true,conflict=false,rankEligible=false})
            end))
        end
        Case(client.." empty view and separate storage capacity",function()
            local f=Fixture();local x=f.open();local v=assert(x.OpenCompetitiveView(epoch))
            assert(v.Status().state=="no_archive" and not v.Profile(me) and not v.Leaderboard())
            local p=v.Personal();assert(p.overall.total==0 and p.overall.winRate==nil and p.overall.averageDuration==nil)
            local cap=x.ReadCapacity();assert(cap.ledger.used==0 and cap.history.used==0 and cap.policy=="preserve_evidence" and f.writes==0)
            local live=Fixture("LOCAL").open();assert(not live.OpenCompetitiveView(epoch) and not live.ReadCapacity())
        end)
        Case(client.." private observation statistics and no fabricated remote identity",function()
            local f=Fixture()
            for i,out in ipairs({"won","lost","lost","won","unknown"}) do Observe(f,i,out,b) end
            local v=assert(f.open().OpenCompetitiveView(epoch))
            local p=v.Personal();assert(p.overall.wins==2 and p.overall.losses==2 and p.overall.unknown==1)
            assert(p.overall.signedStreak==0 and p.overall.worstStreak==2 and p.overall.averageDuration==30)
            assert(p.opponents[b].winRate==0.5 and not v.Profile(b))
            local cap=f.open().ReadCapacity();assert(cap.history.used==5 and cap.ledger.used==0)
            p.overall.wins=99;assert(v.Personal().overall.wins==2)
        end)
        Case(client.." seasonal profile agrees with replay and separates practice",function()
            local f=Fixture();Seed(f)
            -- Three further same-pair matches consume reduced weights, then a
            -- zero-weight match after seven positive-weight same-pair games.
            for i=6,10 do Add(f,i,me,b,epoch+i) end
            local v=assert(f.open().OpenCompetitiveView(epoch+10))
            local r=assert(f.open().ReadSeasonArchive(epoch+10))
            local p=assert(v.Profile(me));local stats=p.stats
            assert(p.rating==r.players[me].rating and p.peakRating==r.players[me].peakRating and not p.rank.provisional)
            assert(stats.games==r.players[me].games and stats.wins==r.players[me].wins and stats.losses==0)
            assert(stats.practiceWins==r.restricted and r.restricted>0 and #stats.progression==stats.games)
            assert(stats.opponents[b].wins+stats.opponents[b].practiceWins==8 and p.position==1)
            assert(p.name==nil and p.class==nil and p.personal==nil and not p.rankEligible)
        end)
        Case(client.." ranked board pagination filter and provisional exclusion",function()
            local f=Fixture();Seed(f)
            local v=assert(f.open().OpenCompetitiveView(epoch+6))
            local board=assert(v.Leaderboard(1,0,1,"","wins"))
            assert(board.total==1 and board.knownRanked==1 and board.rows[1].id==me and board.rows[1].position==1)
            assert(#v.Leaderboard(1,1,1).rows==0 and v.Leaderboard(1,0,5,"bbb").total==0)
            assert(v.Leaderboard(1,0,5,"aaa").total==1 and not v.Leaderboard(1,-1,10) and not v.Leaderboard(1,0,101))
            assert(v.Profile(b).rank.provisional and v.Profile(b).position==nil)
            board.rows[1].rating=0;assert(v.Leaderboard().rows[1].rating>0)
        end)
        Case(client.." archive rollover and late dispute refresh without private history rewrite",function()
            local f=Fixture();Seed(f);Observe(f,1,"won",b)
            Add(f,6,me,b,boundary)
            local before=assert(f.open().OpenCompetitiveView(boundary))
            local old=assert(before.Profile(me,1));assert(old.stats.games==5 and not old.rank.provisional)
            assert(before.Profile(me,2).rank.provisional and #before.Profile(me,2).seasons==2)
            for _,point in ipairs(old.stats.progression) do
                assert(point.placement and not point.rating and not point.delta)
            end
            local fresh=before.ProfileSummary(me,2)
            assert(fresh.credit>0 and fresh.rivalCount==1 and not fresh.rating and not fresh.peakRating)
            assert(not fresh.seasons[2].rating and not fresh.seasons[2].peakRating)
            assert(fresh.seasons[1].rating==old.rating and old.rating>0)
            Add(f,1,b,me,epoch+1)
            local after=assert(f.open().OpenCompetitiveView(boundary))
            assert(after.Profile(me,1).stats.games==4 and after.Profile(me,1).rank.provisional)
            assert(not after.Profile(me,1).rating and not after.Profile(me,1).peakRating)
            assert(not after.Profile(me,2).seasons[1].rating)
            assert(before.Profile(me,1).stats.games==5 and after.Status().evidence.disputed==1)
            assert(after.Personal().overall.wins==1 and after.Leaderboard(1).total==0)
            local writes=f.writes;after.Profile(me,1);after.Personal();assert(f.writes==writes)
        end)
        Case(client.." durable imported evidence is idempotent and context bound",function()
            local f=Fixture();local src=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch))
            assert(src.Observe(Record(1,me,b),epoch,epoch))
            local page=assert(src.ExportPage("import",1))
            local descriptor=assert(ns.CompetitiveIntegrity.SeasonDescriptor(client,epoch))
            local x=f.open();assert(not x.ImportSeasonPage(epoch,"wrong",page,b,b,"import"))
            assert(not x.ImportSeasonPage(epoch,descriptor,page,b,c,"import") and f.writes==0)
            assert(x.ImportSeasonPage(epoch,descriptor,page,b,b,"import") and f.writes==1)
            local a,z=f.a,f.c;local ok,why=f.open().ImportSeasonPage(epoch,descriptor,page,b,b,"import")
            assert(ok and why=="unchanged" and f.a==a and f.c==z and f.writes==1)
            assert(f.open().OpenCompetitiveView(epoch).Profile(me).stats.wins==1)
            assert(f.open().ReadCapacity().ledger.used==1)
            local live=Fixture("LOCAL").open();assert(not live.ImportSeasonPage(epoch,descriptor,page,b,b,"import"))
        end)
        Case(client.." client and character isolation with durable account records",function()
            local f=Fixture();Seed(f);Observe(f,1,"won",b)
            local original=f.c;f.c=nil;f.owner=c
            local v=assert(f.open().OpenCompetitiveView(epoch+5));assert(v.Personal().overall.total==0 and v.Profile(me).stats.wins==5)
            f.client=client=="forever" and "retail" or "forever"
            assert(f.open().OpenCompetitiveView(epoch+5).Status().state=="no_archive")
            f.client=client;f.owner=me;f.c=original
            assert(f.open().OpenCompetitiveView(epoch+5).Personal().overall.wins==1)
        end)
    end
    Case("competitive views remain simulation only",function()
        assert(P.GetSnapshot().scope=="LOCAL" and not P.GetSnapshot().rankEligible)
        assert(P.OpenCompetitiveView==nil and P.ImportSeasonPage==nil)
    end)
    return pass,fail
end

function T.RunFoundationSelfTest(emit,checkpoint)
    emit=type(emit)=="function" and emit or function()end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
        if checkpoint then checkpoint() end
    end
    local a,b,c,d="Player-1-AAA","Player-2-BBB","Player-3-CCC","Player-4-DDD"
    local epoch=1000
    local function Equal(x,y)
        if type(x)~=type(y) then return false end
        if type(x)~="table" then return x==y end
        for k,v in pairs(x) do if not Equal(v,y[k]) then return false end end
        for k in pairs(y) do if x[k]==nil then return false end end
        return true
    end
    for _,client in ipairs({"forever","retail"}) do
        local function Fixture(scope)
            local f={writes=0,client=client,owner=a}
            function f.open()
                local x=Build(function()return f.a,f.c end,function(aa,cc)f.a=aa;f.c=cc;f.writes=f.writes+1 end,
                    function()return f.client end,function()return f.owner end,scope or "SIMULATED")
                x.MarkLoaded();return x
            end
            return f
        end
        local function R(n,w,l)
            local x,y=w,l;if x>y then x,y=y,x end
            local s="a-"..n..":b-"..n
            local p=table.concat({"1",client,s,x,y,x==w and "won" or "lost","1"},"|")
            local q=table.concat({"1",client,s,y,x,y==w and "won" or "lost","2"},"|")
            return assert(ns.ResultConfirmation.DecodeStatementsSimulated(client,p,q))
        end
        local function Seed(f)
            local x=f.open()
            for i,peer in ipairs({b,b,b,c,d}) do assert(x.UpdateSeasonEvidence(epoch,R(i,a,peer),epoch+i,epoch+i)) end
        end
        local function I(guid,name,time)
            return {scope="SIMULATED",client=client,guid=guid,name=name,
                fullName=client=="forever" and name.." Smith" or name.."-Home",
                realm=client=="retail" and "Home" or nil,class="PRIEST",faction="Alliance",observedAt=time}
        end
        Case(client.." lossless compact roundtrip and late correction",function()
            local f=Fixture();Seed(f)
            local x=f.open();local before=x.ReadSeasonArchive(epoch+6);local raw=x.ReadRecords()
            assert(x.CompactEvidence());local writes=f.writes
            assert(f.a.clients[client].ledger.version==2 and x.ReadCapacity().ledgerEncoding=="compact")
            assert(Equal(before,f.open().ReadSeasonArchive(epoch+6)) and Equal(raw,f.open().ReadRecords()))
            assert(f.open().CompactEvidence() and f.writes==writes)
            assert(f.open().UpdateSeasonEvidence(epoch,R(1,b,a),epoch+1,epoch+1))
            local after=f.open().ReadSeasonArchive(epoch+6)
            assert(after.disputed==1 and after.players[a].games==4 and f.a.clients[client].ledger.version==2)
            assert(f.open().UpdateRecords(false,function(l)return l.Insert(R(6,a,c))end))
            assert(f.a.clients[client].ledger.version==2 and f.open().ReadCapacity().ledger.used==6)
        end)
        Case(client.." malformed compact evidence rejected without overwrite",function()
            local f=Fixture();Seed(f);assert(f.open().CompactEvidence())
            local raw=f.a;local row=raw.clients[client].ledger.entries[R(1,a,b).id]
            row[1]="invalid";local n=f.writes
            assert(not f.open().ReadRecords() and not f.open().CompactEvidence() and not f.open().UpdateSeasonEvidence(epoch,R(7,a,c),epoch,epoch))
            assert(f.a==raw and f.writes==n)
            local l=assert(ns.MatchLedger.OpenSimulated(client));assert(l.Insert(R(1,a,b)));assert(l.Insert(R(1,b,a)))
            local compact=l.SaveCompact();local variants=compact.entries[R(1,a,b).id]
            variants[1],variants[2],variants[3],variants[4]=variants[3],variants[4],variants[1],variants[2]
            assert(not ns.MatchLedger.OpenCompactSimulated(client,compact))
        end)
        Case(client.." observed identity search and no effect on ratings",function()
            local f=Fixture();Seed(f);local x=f.open();local before=x.ReadSeasonArchive(epoch+6)
            assert(x.ObserveIdentity(I(a,"Alpha",epoch+6)))
            local v=assert(f.open().OpenCompetitiveView(epoch+6))
            assert(v.Profile(a).identity.name=="Alpha" and v.Leaderboard(1,0,10,"alpha").rows[1].id==a)
            assert(v.Leaderboard(1,0,10,client=="forever" and "smith" or "home").total==1)
            assert(v.Profile(b).identity==nil and Equal(before,f.open().ReadSeasonArchive(epoch+6)))
            local p=v.Profile(a);p.identity.name="bad";assert(v.Profile(a).identity.name=="Alpha")
        end)
        Case(client.." identity stale conflicting unknown and invalid updates refuse writes",function()
            local f=Fixture();Seed(f);local x=f.open();local v=I(a,"Alpha",epoch+6)
            assert(x.ObserveIdentity(v));local n=f.writes
            assert(x.ObserveIdentity(v) and f.writes==n)
            assert(not x.ObserveIdentity(I(a,"Old",epoch+5)) and not x.ObserveIdentity(I(a,"Conflict",epoch+6)))
            assert(not x.ObserveIdentity(I("Player-9-UNKNOWN","Fake",epoch+6)))
            local bad=I(a,"Bad|Name",epoch+7);assert(not x.ObserveIdentity(bad) and f.writes==n)
            local newer=I(a,"Renamed",epoch+7);newer.class=nil;assert(x.ObserveIdentity(newer))
            local view=assert(f.open().OpenCompetitiveView(epoch+7))
            assert(view.Profile(a).identity.name=="Renamed" and view.Profile(a).identity.class==nil)
            assert(view.Leaderboard(1,0,5,"alpha").total==0)
        end)
        Case(client.." compact import and snapshot query parity",function()
            local f=Fixture();Seed(f);local x=f.open();assert(x.CompactEvidence())
            local node=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch))
            assert(node.Observe(R(6,a,b),epoch+6,epoch+6))
            local desc=assert(ns.CompetitiveIntegrity.SeasonDescriptor(client,epoch))
            assert(x.ImportSeasonPage(epoch,desc,node.ExportPage("pack",1),b,b,"pack"))
            assert(f.a.clients[client].ledger.version==2)
            local v=assert(f.open().OpenCompetitiveView(epoch+6))
            local full=v.Profile(a);local summary=v.ProfileSummary(a)
            assert(full.stats.games==summary.stats.games and summary.stats.opponents==nil and summary.stats.progression==nil)
            local pages={}
            for i=0,#full.stats.progression-1,2 do
                local p=v.Progression(a,1,i,2)
                assert(p.total==#full.stats.progression)
                for _,r in ipairs(p.rows) do pages[#pages+1]=r end
            end
            assert(Equal(pages,full.stats.progression) and not v.Progression(a,1,-1,2))
            local first=v.Leaderboard(1,0,1,"","wins");first.rows[1].rating=0
            assert(v.Leaderboard(1,0,1,"","wins").rows[1].rating>0)
        end)
        Case(client.." identity partition and live gates",function()
            local f=Fixture();Seed(f);assert(f.open().ObserveIdentity(I(a,"Alpha",epoch+6)))
            f.client=client=="forever" and "retail" or "forever"
            assert(f.open().OpenCompetitiveView(epoch+6).Status().state=="no_archive")
            f.client=client;f.owner=c;f.c=nil
            assert(f.open().OpenCompetitiveView(epoch+6).Profile(a).identity.name=="Alpha")
            local localStore=Fixture("LOCAL").open()
            assert(not localStore.ObserveIdentity(I(a,"Alpha",epoch+6)) and not localStore.CompactEvidence())
        end)
    end
    Case("final data foundation remains simulation only",function()
        assert(P.GetSnapshot().scope=="LOCAL" and not P.GetSnapshot().rankEligible)
        assert(P.CompactEvidence==nil and P.ObserveIdentity==nil)
    end)
    return pass,fail
end
return T
