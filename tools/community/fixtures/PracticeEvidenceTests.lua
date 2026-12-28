-- Offline LOCAL storage fixture. The caller supplies synthetic character roots.
local ns,me,peer,epoch,clock=...
local S,R=ns.CompetitiveStorage,ns.ResultConfirmation
local client=ns.Client.Kind()
local key=ns.CompetitiveScope.Key(ns.CompetitiveScope.GetCurrent())
local prefix=ns.CompetitiveScope.TokenPrefix(key,client)
local run=assert(S.BeginLocalRun())
local original=DuelsReimaginedPracticeDB
DuelsReimaginedPracticeDB=nil
local day=86400
local endTime=epoch+125*day
clock(endTime)
local function Result(id,other,t,ranked,modern)
    local marker=prefix..(modern and "g1r" or "r")
    local session=marker.."1-"..id.."-1:"..marker.."2-"..id.."-1"
    local a={scope="PEER",rankEligible=false,candidate=ranked==true}
    local r={scope="LOCAL",client=client,id=id,kind="standard",rankEligible=false,observedAt=t,
        opponent={guid=other},acceptedAt=id,endedAt=id+1,outcome="lost",endType="knockout",
        reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}
    if ranked then a.state="candidate";a.session=session
    else
        a.state="practice";a.practice=true;a.practiceSession=session;a.requestedMode="P"
        r.duelMode="practice";r.rankReason="practice_agreed"
        local ok,why=S.RecordLocalObservation(run,r,a)
        assert(not ok and why=="practice_cannot_rank")
    end
    assert(S.RecordLocalObservation(run,r,ranked and a or nil))
    local make=ranked and R.MakePeerStatement or R.MakePracticeStatement
    local scope=ranked and "PEER" or "PRACTICE"
    local one=assert(make({scope=scope,client=client,cycle=id,agreement=a,me=me,peer=other},r))
    r.outcome="won";r.opponent={guid=me};r.id=id+30
    local two=assert(make({scope=scope,client=client,cycle=r.id,agreement=a,me=other,peer=me},r))
    assert(me<other)
    if ranked then
        assert(not R.DecodePracticeStatements(client,one,two))
        return assert(R.DecodePeerStatements(client,one,two))
    end
    assert(not R.DecodePeerStatements(client,one,two))
    assert(not R.DecodePracticeStatements(client,one,two:gsub("|won|","|lost|")))
    assert(not R.DecodePracticeStatements(client,one,two:gsub("|%d+$","|"..(t+6))))
    return assert(R.DecodePracticeStatements(client,one,two))
end
local function Commit(r,id)
    return S.CommitPractice(r,run..":"..id,me,key)
end
local first=Result(1,peer,endTime-120*day)
assert(not Commit(first,2) and not S.CommitPractice(first,run..":1",peer,key))
assert(not S.CommitPractice(first,run..":1",me,key.."X"))
local beforeA,beforeC=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
assert(Commit(first,1))
local ok,why=Commit(first,1)
assert(ok and why=="duplicate" and S.ReadPractice().entries[1].agePercent==25)
assert(DuelsReimaginedCompetitiveDB==beforeA and DuelsReimaginedCharacterDB==beforeC)
assert(S.ReadDuelProgression().totalXP==50 and S.ReadLocalCapacity().ledger.used==0)
local saved=DuelsReimaginedPracticeDB
saved.version=9
assert(not S.ReadPractice() and not Commit(first,1) and DuelsReimaginedPracticeDB==saved)
assert(S.ReadDuelProgression().totalXP==50)
saved.version=1
saved.entries[1][3]=first.statement1
assert(not S.ReadPractice() and not Commit(first,1))
saved.entries[1][3]=first.statement2
local ages={121,120,91,90,61,60,31,30,0}
local percentages={0,25,25,50,50,75,75,100,100}
local records={}
for i,days in ipairs(ages) do
    records[i]=Result(i+1,"Player-3-"..i,endTime-days*day)
end
for i=#records,1,-1 do assert(Commit(records[i],i+1)) end
for i,r in ipairs(records) do
    local percent=0
    for _,v in ipairs(S.ReadPractice().entries) do if v.record.id==r.id then percent=v.agePercent end end
    assert(percent==percentages[i])
end
for id=11,32 do
    local r=Result(id,"Player-4-"..id,endTime-100+id)
    assert(Commit(r,id))
end
for id=33,38 do assert(Commit(Result(id,peer,endTime-100+id),id)) end
local view=assert(S.ReadPractice())
assert(#view.entries==20 and view.entries[2].historyID==run..":38" and view.entries[3].historyID==run..":37")
assert(view.entries[4].historyID==run..":32" and S.ReadLocalCapacity().ledger.used==0)
view.entries[1].record.statement1="edited"
S.MarkLoaded()
assert(S.ReadPractice().entries[1].record.statement1~="edited")
local pending=Result(39,"Player-5-LATE",endTime-61)
local ranked=Result(40,peer,endTime-60,true)
assert(not S.ReadPractice().cutoff and not Commit(ranked,40))
local node=assert(S.OpenPeerNode())
assert(node.Observe(ranked,ranked.time1,ranked.time2) and S.CommitPeerNode(node))
assert(S.ReadPractice().cutoff==endTime-60 and #S.ReadPractice().entries==19)
assert(Commit(pending,39) and #S.ReadPractice().entries==20)
local after=Result(41,peer,endTime)
local frozen=DuelsReimaginedPracticeDB
ok,why=Commit(after,41)
assert(ok and why=="outside_window" and DuelsReimaginedPracticeDB==frozen)
clock(endTime+130*day)
assert(S.ReadPractice().entries[1].historyID==run..":39" and S.ReadPractice().entries[1].agePercent==100)
assert(S.ReadLocalCapacity().ledger.used==1 and S.ReadDuelProgression().totalXP==41*50)
-- The original evidence is still Elo. A verified Glicko result must survive
-- compact disk, history linking, warm reads, caller edits and a full reload.
clock(endTime+10)
local old=assert(S.ReadPeerView(endTime))
assert(old.replay.players[me].rating==909)
local fresh=Result(42,peer,endTime+5,true,true)
assert(fresh.version=="4" and R.IsCurrentRankedSession(fresh.session))
assert(node.Observe(fresh,fresh.time1,fresh.time2) and S.CommitPeerNode(node))
assert(S.ReadPeerView(endTime).replay.matched==1)
local current=assert(S.ReadPeerView(endTime+10))
assert(current.replay.matched==2 and current.replay.players[me].credit==8)
assert(current.replay.changes[2].loserBefore==909 and current.replay.players[me].rd)
assert(current.replay.changes[1].loserAfter==909 and current.replay.changes[1].rule==ns.SeasonRules.BALANCED_ID)
local expected=current.replay.players[me].rating
current.replay.players[me].rating=1;current.evidence.matched[1].statement1="edited"
local warm=assert(S.ReadPeerView(endTime+11))
assert(warm.replay.players[me].rating==expected and warm.replay.schedule.asOf==endTime+11)
assert(warm.evidence.matched[1].statement1~="edited")
assert(S.ReadPeerView(endTime).replay.matched==1)
S.MarkLoaded()
assert(S.ReadPeerView(endTime+10).replay.players[me].rating==expected)
assert(S.CheckPeerIntegrity(endTime+10)=="PASS")
assert(S.ReadPeerView(endTime+130*day).replay.history[2].players[me].rating==expected)
assert(S.ReadDuelProgression().totalXP==42*50)
-- Simulate an upgrade with nonempty, history-linked ranked and practice data.
-- Even post-launch timestamps from an old build must stay out of Season 1.
local testEpoch=1797292800
local oldAccount=DuelsReimaginedCompetitiveDB
local oldGroup=oldAccount.clients[client].peerPopulations[key]
oldGroup.epoch=testEpoch
DuelsReimaginedPracticeDB.epoch=testEpoch
S.MarkLoaded()
assert(S.ReadDuelProgression().totalXP==42*50)
assert(S.ReadLocalCapacity().ledger.used==0 and not S.ReadPeerView(endTime+10))
assert(#S.ReadPractice().entries==0 and S.ReadPractice().cutoff==nil)
local launch=assert(S.OpenPeerNode())
assert(launch.Count()==0 and DuelsReimaginedCompetitiveDB==oldAccount)
assert(S.CommitPeerNode(launch))
local account=DuelsReimaginedCompetitiveDB.clients[client]
assert(account.rehearsalPopulations[key].epoch==testEpoch and account.peerPopulations[key].epoch==epoch)
local practice=Result(43,peer,endTime+6)
assert(Commit(practice,43))
assert(DuelsReimaginedPracticeDB.rehearsal.epoch==testEpoch)
local liveResult=Result(44,peer,endTime+8,true,true)
assert(launch.Observe(liveResult,liveResult.time1,liveResult.time2) and S.CommitPeerNode(launch))
S.MarkLoaded()
assert(S.ReadPeerView(endTime+10).replay.matched==1 and S.ReadDuelProgression().totalXP==44*50)
assert(#S.ReadPractice().entries==1 and S.ReadLocalCapacity().ledger.used==1)
print("Season 1 upgrade: PASS ("..client..", isolated test rating and practice, XP preserved, first new result and reload)")
DuelsReimaginedPracticeDB=original
print("Practice evidence: PASS ("..client..", isolated disk, exact history links, aging, caps, late correction and first Ranked loss)")
