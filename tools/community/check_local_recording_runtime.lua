-- Offline-only lifecycle and real LOCAL storage contract. Mock client events,
-- never use player SavedVariables or treat fixtures as game evidence.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local now=1796250000
GetServerTime=function()return now end
local me,peer="Player-1-AAA","Player-2-BBB"
for _,client in ipairs({"forever","retail"}) do
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    local function Open(initial,reloading,owner)
        local ns={Client={Kind=function()return client end,IsSupported=function()return true end},
            Group={ReadPlayerIdentity=function()return {guid=owner} end},
            Settings={Get=function()return false end}}
        local callbacks,frames={},{}
        ns.DuelDetection={
            GetSnapshot=function()return {scope="LOCAL",state="idle"}end,
            Subscribe=function(fn)callbacks[#callbacks+1]=fn end}
        ns.Communication={Subscribe=function()error("ranked subscription while disabled")end}
        CreateFrame=function()
            local frame={RegisterEvent=function()end,UnregisterAllEvents=function()end,
                SetScript=function(self,_,fn)self.onEvent=fn end}
            frames[#frames+1]=frame
            return frame
        end
        for _,path in ipairs({"Core/CompetitiveScope.lua","Core/ResultConfirmation.lua","Core/MatchLedger.lua",
            "Core/PersonalHistory.lua","Core/Challenges.lua",
            "Core/CompetitiveStorage.lua","Core/CompetitiveLifecycle.lua","Core/Achievements.lua",
            "Core/DuelistTitles.lua","Core/PersonalRecords.lua","Core/Rivalries.lua","Core/ClassMatchups.lua","UI/CompetitivePreview.lua"}) do
            assert(loadfile(base..path))("DuelsReimagined",ns)
        end
        local S,L=ns.CompetitiveStorage,ns.CompetitiveLifecycle
        assert(S.LocalRecordingEnabled() and S.PeerEpoch()==1798416000 and ns.CompetitiveScope.RankedReady())
        -- Explicitly exercise the disabled build contract in this offline namespace.
        S.PeerEpoch=function()return nil end
        S.MarkLoaded()
        L.Initialize();L.Initialize()
        assert(#callbacks==1 and #frames==1)
        frames[1].onEvent(frames[1],"PLAYER_ENTERING_WORLD",initial,reloading)
        assert(L.GetSnapshot().localRecording and not L.CanCommunicate())
        assert(L.GetDiagnosticResources().subscriptions==1 and L.GetDiagnosticResources().timers==0)
        return S,L,callbacks[1],ns
    end
    local function Result(id,mode,outcome)
        local out=outcome or "won"
        local r={scope="LOCAL",client=client,id=id,kind="standard",duelMode=mode,
            opponent={guid=peer,display="Rival"},acceptedAt=1,endedAt=31,
            outcome=out,endType="knockout",reason="matching_result_and_finish",
            outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
        if out=="unknown" then
            r.reason="result_not_observed";r.endType=nil;r.outcomeObserved=false;r.resultObserved=false
        end
        return r
    end
    local function Finish(cb,r)cb({scope="LOCAL",state="idle",last=r})end
    local S,L,cb,ns=Open(true,false,me)
    do
        local P=ns.PersonalHistory
        local h=assert(P.OpenLocal(client,me,nil))
        local expected=0
        for i,v in ipairs({{-40,25},{-10,25},{-9,50},{-7,50},{-6,75},{-5,75},{-3,100},{-2,125},{0,125},{2,125},{6,125},{7,150},{10,150},{100,150}}) do
            local r=Result(i);r.levelGap=v[1]
            assert(h.Observe("run-1",r))
            expected=expected+v[2]
            assert(h.ReadDuelProgression().totalXP==expected)
            assert(P.PossibleTotal(i,expected))
        end
        local reload=assert(P.OpenLocal(client,me,h.SavePaged()))
        assert(reload.ReadDuelProgression().totalXP==expected)
        assert(reload.ReadDuelProgression(nil,14).totalXP==14*125)
        assert(P.OverflowXP({wins=2,winXP=175,losses=1})==275)
        local invalid=Result(15);invalid.levelGap=255
        assert(not reload.Observe("run-1",invalid))
    end
    assert(S.ReadLocalHistory().overall.total==0 and S.ReadSessionStats().total==0)
    local initialProgress=assert(S.ReadDuelProgression())
    assert(initialProgress.totalXP==0 and initialProgress.level==1 and not initialProgress.meetsUnlockLevel)
    assert(initialProgress.completed==0 and not initialProgress.historyFull)
    local c={time=1,direction="outgoing",kind="standard",opponent={guid=peer,key="rival",display="Rival"}}
    cb({scope="LOCAL",state="challenge",challenge=c})
    cb({scope="LOCAL",state="accepted",active={id=1}})
    local native=Result(1);native.kind="unclassified"
    native.opponent.metadata={scope="LOCAL",guid=peer,name="Rival",class="MAGE"}
    Finish(cb,native);Finish(cb,native)
    local h=assert(S.ReadLocalHistory())
    local progress=assert(S.ReadDuelProgression())
    assert(progress.totalXP==125 and progress.completed==1 and progress.levelXP==125)
    progress.totalXP=99999
    assert(S.ReadDuelProgression().totalXP==125,"projection must be detached")
    assert(h.overall.total==1 and h.overall.wins==1 and h.history[1].rankReason=="native_unranked")
    assert(h.history[1].duelMode=="practice" and not h.history[1].matchID)
    assert(h.history[1].kind=="standard" and h.history[1].observedKind=="unclassified","confirmed native knockout reaches shared progression")
    assert(DuelsReimaginedCharacterDB.clients[client].localHistory.pages[1][1].result.kind=="unclassified","saved raw classification unchanged")
    assert(S.ReadSessionStats(now).wins==1 and S.ReadSessionStats(now).rating==nil)
    local p=DuelsReimaginedCompetitiveDB.clients[client].challengeProgress
    assert(p.day.duels==1 and p.day.wins==1 and S.ReadChallenges(now).available)
    local model=ns.CompetitivePreview.Local()
    assert(model.matches[1].observedKind=="unclassified" and model.matches[1].category=="Unranked")
    local achievements=ns.Achievements.Current(model)
    local earned={};for _,row in ipairs(achievements.rows) do earned[row.id]=row.earned end
    assert(earned.begin and earned.first,"confirmed native win earns both first-duel awards")
    local titles=ns.DuelistTitles.Model(achievements)
    assert(titles.byId.begin.earned and titles.byId.first.earned)
    assert(ns.PersonalRecords.Evaluate(model,"All Duels").count==1)
    assert(ns.PersonalRecords.Evaluate(model,"Ranked").count==0)
    assert(ns.Rivalries.Evaluate(model,"All Duels").byId[peer].wins==1)
    assert(ns.Rivalries.FamiliarIndex(h)[peer].wins==1)
    assert(ns.ClassMatchups.Evaluate(model,"All Duels").byClass.MAGE.wins==1)
    Finish(cb,Result(2,"tournament"))
    local death=Result(3);death.kind="death";death.reason="death_duel_excluded";Finish(cb,death)
    assert(S.ReadLocalHistory().overall.total==1)
    Finish(cb,Result(4,nil,"unknown"))
    h=assert(S.ReadLocalHistory());assert(h.overall.total==2 and h.overall.unknown==1 and h.overall.wins==1)
    assert(DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==1)
    assert(S.ReadDuelProgression().totalXP==125 and S.ReadDuelProgression().historyUsed==2)
    local run="run-"..DuelsReimaginedCharacterDB.clients[client].runCounter
    local beforeA,beforeC=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
    local ok,why=S.RecordLocalObservation(run,Result(5),{scope="PEER"})
    assert(not ok and why=="peer_disabled" and beforeA==DuelsReimaginedCompetitiveDB and beforeC==DuelsReimaginedCharacterDB)
    assert(not S.OpenPeerNode())
    -- Reload retains the session boundary and allocates a different run.
    S,L,cb=Open(false,true,me)
    assert(S.ReadSessionStats(now).total==2)
    local incoming=Result(1,nil,"lost");incoming.direction="incoming"
    incoming.opponent.metadata={scope="LOCAL",guid=peer,name="Rival",class="MAGE"}
    cb({scope="LOCAL",state="challenge",challenge={time=1,direction="incoming",kind="standard",opponent=incoming.opponent}})
    cb({scope="LOCAL",state="accepted",active={id=1,opponent=incoming.opponent}})
    Finish(cb,incoming)
    h=assert(S.ReadLocalHistory());assert(h.overall.total==3 and h.overall.losses==1)
    local familiar=ns.Rivalries.FamiliarIndex(h)[peer]
    assert(familiar.wins==1 and familiar.losses==1,"accepting player's loss is linked to familiar opponent")
    model=ns.CompetitivePreview.Local()
    assert(ns.ClassMatchups.Evaluate(model,"All Duels").byClass.MAGE.losses==1,"defender class metadata projected")
    assert(h.history[1].id~=h.history[3].id)
    assert(S.ReadSessionStats(now).total==3)
    assert(S.ReadDuelProgression().totalXP==175 and S.ReadDuelProgression().completed==2)
    -- Separate character root, same account progression; returning restores history.
    local saved=DuelsReimaginedCharacterDB
    DuelsReimaginedCharacterDB=nil
    S,L,cb=Open(true,false,"Player-3-ALT")
    assert(S.ReadLocalHistory().overall.total==0 and S.ReadSessionStats(now).total==0)
    assert(DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==1)
    assert(S.ReadDuelProgression().totalXP==0,"account challenges must not unlock an alt")
    DuelsReimaginedCharacterDB=saved
    S,L,cb=Open(true,false,me)
    assert(S.ReadLocalHistory().overall.total==3 and S.ReadSessionStats(now).total==0)
    assert(not DuelsReimaginedCompetitiveDB.clients[client].peerPopulations)
    assert(S.ReadDuelProgression().totalXP==175)
    local account,character=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
    local part=character.clients[client]
    local old=part.runCounter;part.runCounter=0
    assert(not S.ReadDuelProgression(),"invalid in-place root must invalidate cached XP")
    part.runCounter=old
    assert(S.ReadDuelProgression().totalXP==175 and account==DuelsReimaginedCompetitiveDB
        and character==DuelsReimaginedCharacterDB,"read and recovery never write")

    local H=ns.PersonalHistory
    for _,v in ipairs({{0,1,0,500},{499,1,499,500},{500,2,0,1500},
        {1999,2,1499,1500},{2000,3,0,1750},{2001,3,1,1750},{3749,3,1749,1750},{3750,4,0,2000},
        {5750,5,0,2250},{19500,10,0,3500},{1335750,100,0,26000}}) do
        local p=assert(H.ProjectDuelLevel(v[1]))
        assert(p.level==v[2] and p.levelXP==v[3] and p.nextLevelXP==v[4]
            and p.meetsUnlockLevel==(v[1]>=2000))
    end
    assert(not H.ProjectDuelLevel(-1) and not H.ProjectDuelLevel(0/0)
        and not H.ProjectDuelLevel(math.huge) and not H.ProjectDuelLevel(1.5))
    local history=assert(H.OpenLocal(client,me,nil,22))
    for i=1,20 do
        local result=Result(i,nil,"lost")
        result.opponent=nil -- no addon identity is required for native completion XP
        assert(history.Observe("run-1",result))
    end
    assert(history.ReadDuelProgression().totalXP==1000 and not history.ReadDuelProgression().meetsUnlockLevel)
    local flee=Result(21,nil,"fled");flee.endType="retreat"
    assert(history.Observe("run-1",flee))
    local conflict=Result(22);conflict.conflict=true
    assert(history.Observe("run-1",conflict))
    assert(not history.Observe("run-1",Result(23)) and not history.Observe("run-1",Result(1,nil,"lost")))
    assert(history.ReadDuelProgression().totalXP==1000 and history.ReadDuelProgression().historyFull)
    for _,stored in ipairs({history.Save(),history.SaveCompact(),history.SavePaged()}) do
        local reopened=assert(H.OpenLocal(client,me,stored,22))
        assert(reopened.ReadDuelProgression().totalXP==1000 and reopened.ReadDuelProgression().historyFull)
        assert(not H.OpenLocal(client,"Player-3-ALT",stored,22))
    end
    -- Upgrade an old character without revaluing pre-update losses or retreats.
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    S,L,cb,ns=Open(true,false,me)
    local oldRun=S.BeginLocalRun()
    local oldPart=DuelsReimaginedCharacterDB.clients[client]
    oldPart.localHistory=history.SavePaged()
    assert(S.ReadDuelProgression().totalXP==2000 and oldPart.legacyLevelCount==nil)
    assert(S.RecordLocalObservation(oldRun,Result(23,nil,"lost")))
    assert(S.ReadDuelProgression().totalXP==2050)
    local updatedPart=DuelsReimaginedCharacterDB.clients[client]
    assert(updatedPart.legacyLevelCount==22)
    updatedPart.legacyLevelCount=24
    assert(not S.ReadDuelProgression())
    updatedPart.legacyLevelCount=22
    S,L,cb,ns=Open(false,true,me)
    assert(S.ReadDuelProgression().totalXP==2050)
    local pending=assert(H.OpenLocal(client,me))
    local agreement={scope="PEER",state="candidate",candidate=true,rankEligible=false,session="rp-a:rp-b"}
    local rankedResult=Result(1);rankedResult.observedAt=1798416000
    assert(pending.Observe("run-1",rankedResult,agreement))
    assert(pending.ReadLocalRow(1).category=="pending" and pending.ReadDuelProgression().totalXP==125)
    local duplicate=Result(2);duplicate.observedAt=1798416001
    assert(not pending.Observe("run-1",duplicate,agreement) and pending.ReadDuelProgression().totalXP==125)
    assert(H.OpenLocal(client,me,pending.SavePaged()).ReadDuelProgression().totalXP==125)
    local sim=assert(H.OpenSimulated(client,me,nil))
    assert(not sim.ReadDuelProgression())
    local maximum=H.GetCapacity()
    assert(maximum==32768)
    do
        -- A full old save with two credited XP-only cycles has room again.
        DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
        S,L,cb,ns=Open(true,false,me)
        local old=assert(H.OpenLocal(client,me,nil,8192))
        for i=1,8192 do assert(old.Observe("run-1",Result(i))) end
        local first=S.BeginLocalRun()
        local part=DuelsReimaginedCharacterDB.clients[client]
        part.localHistory=old.SavePaged()
        part.levelOverflow={wins=1,losses=1,run=1,cycle=8194}
        assert(not S.RecordLocalObservation(first,Result(8194)))
        local before=8192*125+225
        assert(S.ReadDuelProgression().totalXP==before and not S.ReadDuelProgression().historyFull)
        assert(S.RecordLocalObservation(first,Result(8195,nil,"lost")))
        S,L,cb,ns=Open(false,true,me)
        assert(S.ReadDuelProgression().totalXP==before+50 and #S.ReadLocalHistory().history==8193)
    end
    local full=assert(H.OpenLocal(client,me))
    for i=1,H.GetCapacity() do assert(full.Observe("run-1",Result(i))) end
    local maxed=full.ReadDuelProgression()
    assert(maxed.totalXP==maximum*125 and maxed.completed==maximum and maxed.historyFull)
    assert(not full.Observe("run-1",Result(maximum+1)))
    local reopened=assert(H.OpenLocal(client,me,full.SavePaged()))
    assert(reopened.ReadDuelProgression().totalXP==maxed.totalXP)

    for _,i in ipairs({1,7,97,99997,1000000}) do
        local xp=2000+125*i*(i+13)
        assert(H.ProjectDuelLevel(xp-1).level==i+2)
        assert(H.ProjectDuelLevel(xp).level==i+3 and H.ProjectDuelLevel(xp).levelXP==0)
    end
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    S,L,cb,ns=Open(true,false,me)
    local run=S.BeginLocalRun()
    local part=DuelsReimaginedCharacterDB.clients[client]
    part.localHistory=full.SavePaged()
    assert(S.ReadDuelProgression().totalXP==maxed.totalXP)
    local ok,why=S.RecordLocalObservation(run,Result(maximum+1))
    assert(ok and why=="xp_only")
    assert(not S.RecordLocalObservation(run,Result(maximum+1)))
    assert(not S.RecordLocalObservation(run,Result(maximum)))
    assert(not S.RecordLocalObservation(run,flee))
    assert(S.RecordLocalObservation(run,Result(maximum+2,nil,"lost")))
    assert(S.ReadDuelProgression().totalXP==maxed.totalXP+175)
    local retreat=Result(maximum+3,nil,"they_fled");retreat.endType="retreat"
    assert(S.RecordLocalObservation(run,retreat) and not S.RecordLocalObservation(run,retreat))
    local surrendered=Result(maximum+4,nil,"fled");surrendered.endType="retreat"
    assert(not S.RecordLocalObservation(run,surrendered))
    assert(S.ReadDuelProgression().totalXP==maxed.totalXP+200)
    S,L,cb,ns=Open(false,true,me)
    assert(S.ReadDuelProgression().totalXP==maxed.totalXP+200)
    assert(S.RecordLocalObservation(S.BeginLocalRun(),Result(1)))
    assert(S.ReadDuelProgression().totalXP==maxed.totalXP+325)
    assert(#S.ReadLocalHistory().history==maximum)
    local extra=DuelsReimaginedCharacterDB.clients[client].levelOverflow
    extra.retreatWins=-1
    assert(not S.ReadDuelProgression())
    extra.retreatWins=1;extra.defeats=0.5
    assert(not S.ReadDuelProgression())
    extra.defeats=nil;extra.retreatWins=nil;extra.losses=1
    assert(S.ReadDuelProgression().totalXP==maxed.totalXP+350,"old overflow losses retain 100 XP")
    extra.wins=-1
    assert(not S.ReadDuelProgression())
    -- Real LOCAL observation path, no peer identity, no transport, no live data.
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    S,L,cb,ns=Open(true,false,me)
    local notices=0
    ns.Notifications={RankedUnlocked=function() notices=notices+1 end}
    for i=1,40 do
        local loss=Result(i,nil,"lost")
        loss.opponent=nil
        Finish(cb,loss);Finish(cb,loss)
        local xp=assert(L.ReadDuelProgression())
        assert(xp.totalXP==50*i and xp.completed==i and xp.meetsUnlockLevel==(i==40))
        assert(notices==(i==40 and 1 or 0) and L.GetRematchMode(i)=="unranked")
    end
    S,L,cb,ns=Open(false,true,me)
    ns.Notifications={RankedUnlocked=function() notices=notices+1 end}
    local win=Result(1);win.opponent=nil
    Finish(cb,win)
    local progress=assert(ns.CompetitivePreview.Local().duelLevel)
    assert(progress.level==3 and progress.levelXP==125 and notices==1)
    local function Retreat(i,out)
        local r=Result(i,nil,out);r.endType="retreat";return r
    end
    local gaveUp=Retreat(2,"fled")
    Finish(cb,gaveUp);Finish(cb,gaveUp)
    assert(L.ReadDuelProgression().levelXP==125)
    local otherLeft=Retreat(3,"they_fled");otherLeft.kind="unclassified";otherLeft.opponent=nil
    Finish(cb,otherLeft);Finish(cb,otherLeft)
    assert(L.ReadDuelProgression().levelXP==150)
    for i,reason in ipairs({"world_transition","finish_not_observed","result_not_observed","conflicting_result"}) do
        local partial=Retreat(i+3,"they_fled")
        partial.reason=reason;partial.outcomeObserved=false;partial.conflict=reason=="conflicting_result"
        Finish(cb,partial)
        assert(L.ReadDuelProgression().levelXP==150)
    end
    S,L,cb,ns=Open(false,true,me)
    assert(L.ReadDuelProgression().totalXP==2150 and notices==1)
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    S,L,cb,ns=Open(true,false,me)
    ns.Notifications={RankedUnlocked=function() notices=notices+1 end}
    for i=1,15 do Finish(cb,Result(i)) end
    for i=16,17 do Finish(cb,Result(i,nil,"lost")) end
    assert(L.ReadDuelProgression().totalXP==1975 and not L.ReadDuelProgression().meetsUnlockLevel)
    local last=Retreat(18,"they_fled")
    Finish(cb,last);Finish(cb,last)
    assert(L.ReadDuelProgression().totalXP==2000 and L.ReadDuelProgression().meetsUnlockLevel and notices==2)
    assert(L.GetRematchMode(18)=="unranked")
    assert(not L.CanCommunicate() and not DuelsReimaginedCompetitiveDB.clients[client].peerPopulations)
end
print("Lifetime Duel Level: PASS (real LOCAL storage adapter in isolated fixtures, both client profiles)")
print("Local recording: PASS (both mocked clients, native unranked, duplicates, tournament/death exclusion, unknown outcome, challenge progress, peer gate, reload and character isolation)")

-- Exercise the exact configured verification calendar in an isolated offline
-- namespace. No simulated evidence or controls are present in the player UI.
for _,client in ipairs({"forever","retail"}) do
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    local epoch=1798416000
    now=epoch-1
    GetServerTime=function()return now end
    GetCurrentRegion=function()return 3 end
    UnitFactionGroup=function()return "Alliance" end
    Enum={GameRule={PvPRuleset=213,RPRuleset=214,HardcoreRuleset=10}}
    C_GameRules={IsGameRuleActive=function()return false end}
    local consent=true
    local ns={Client={Kind=function()return client end,IsSupported=function()return true end},
        Group={ReadPlayerIdentity=function()return {guid=me} end},
        Settings={Get=function(k)return k=="competitiveConsent" and consent end}}
    local subs=0
    ns.DuelDetection={GetSnapshot=function()return {scope="LOCAL",state="idle"}end,Subscribe=function()end}
    ns.Communication={Subscribe=function()subs=subs+1 end,Send=function()error("calendar test must not transmit")end}
    CreateFrame=function()return {RegisterEvent=function()end,UnregisterAllEvents=function()end,SetScript=function()end}end
    for _,name in ipairs({"CompetitiveScope","ResultConfirmation","MatchLedger","PersonalHistory",
        "CompetitiveRules","SeasonRules","RatingEngine","LeaderboardSync","CompetitiveManifest",
        "CompetitiveIntegrity","SyncProtocol","Challenges","CompetitiveStorage","CompetitiveLifecycle"}) do
        assert(loadfile(base.."Core/"..name..".lua"))("DuelsReimagined",ns)
    end
    assert(loadfile(base.."UI/CompetitivePreview.lua"))("DuelsReimagined",ns)
    local S,L,V=ns.CompetitiveStorage,ns.CompetitiveLifecycle,ns.CompetitivePreview
    assert(S.PeerEpoch()==epoch and not S.CurrentPeerSchedule())
    S.MarkLoaded();L.Initialize()
    assert(subs==3 and not L.CanCommunicate(),"future season must not exchange evidence")
    now=epoch-2
    assert(not S.CurrentPeerSchedule() and not L.CanCommunicate(),
        "before Season 1 must not open ranked exchange")
    assert(not S.OpenPeerNode())
    now=epoch-1
    local node,why=S.OpenPeerNode()
    assert(not node and why=="season_unavailable")
    local ok,reason=S.CommitPeerNode(nil)
    assert(not ok and reason=="season_unavailable")
    assert(V.Local().current==0)
    now=epoch
    assert(L.CanCommunicate() and S.CurrentPeerSchedule().season==1)
    local beforeA,beforeC=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
    local peer,why,schedule=S.ReadPeerView(now)
    assert(not peer and why=="no_evidence" and schedule.season==1 and schedule.epoch==epoch)
    local view=V.Local()
    assert(view.current==1 and view.epoch==epoch and not view.peerEvidence
        and not view.view.ProfileSummary(me,1) and view.view.Leaderboard(1,0,10,"","rating").total==0
        and #view.matches==0 and DuelsReimaginedCompetitiveDB==beforeA and DuelsReimaginedCharacterDB==beforeC,
        "empty active calendar is read-only and has no invented rating")
    now=epoch+ns.SeasonRules.DURATION
    assert(V.Local().current==2)
    consent=false;assert(not L.CanCommunicate());consent=true
    local readClock=GetServerTime
    GetServerTime=function()error("unavailable")end
    assert(not S.CurrentPeerSchedule() and not L.CanCommunicate() and not S.OpenPeerNode())
    GetServerTime=readClock
    issecretvalue=function(v)return v==now end
    assert(not S.CurrentPeerSchedule() and not L.CanCommunicate())
    issecretvalue=nil
    node=assert(S.OpenPeerNode())
    assert(S.CommitPeerNode(node))
    assert(S.ReadPeerView(now))
    local savedA,savedC=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
    assert(S.CheckPeerIntegrity(now)=="PASS")
    assert(DuelsReimaginedCompetitiveDB==savedA and DuelsReimaginedCharacterDB==savedC)
    local savedTime=now
    assert(loadfile("tools/community/fixtures/PracticeEvidenceTests.lua"))(ns,me,"Player-2-BBB",epoch,function(t)now=t end)
    now=savedTime
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=savedA,savedC
    local legacyA={version=1,kind="account",clients={[client]={probe=3}}}
    local legacyC={version=1,kind="character",owner=me,clients={[client]={probe=7}}}
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=legacyA,legacyC
    assert(S.GetSnapshot().prepared==false and DuelsReimaginedCompetitiveDB==legacyA)
    assert(S.PrepareSchema())
    local stagedA,stagedC=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
    assert(stagedA.version==2 and stagedC.version==2 and stagedA.clients[client].probe==3 and stagedC.clients[client].probe==7)
    assert(S.PrepareSchema() and DuelsReimaginedCompetitiveDB==stagedA and DuelsReimaginedCharacterDB==stagedC)
    DuelsReimaginedCharacterDB={version=1,kind="character",owner="Player-3-ALT",clients={}}
    local wrong=DuelsReimaginedCharacterDB
    assert(not S.PrepareSchema() and DuelsReimaginedCharacterDB==wrong and DuelsReimaginedCompetitiveDB==stagedA)
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=savedA,savedC
    -- Model a distinct future public calendar only in this offline namespace.
    epoch=epoch+1
    S.PeerEpoch=function()return epoch end
    peer,why,schedule=S.ReadPeerView(now)
    assert(not peer and why=="schedule_mismatch" and not schedule)
    node,why=S.OpenPeerNode();assert(not node and why=="schedule_mismatch")
    assert(S.ReadLocalCapacity().peerEpoch==epoch-1)
    local foreign=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,ns.CompetitiveScope.Key(ns.CompetitiveScope.GetCurrent())))
    ok,reason=S.CommitPeerNode(foreign)
    assert(not ok and reason=="schedule_mismatch" and DuelsReimaginedCompetitiveDB==savedA
        and DuelsReimaginedCharacterDB==savedC,"wrong epoch must preserve saved roots")
    view=V.Local();assert(view.current==0 and view.peerReason=="schedule_mismatch" and not view.peerEvidence)
end
print("Ranked calendar: PASS (offline configured epoch, both clients, future start, consent, unavailable clock, read-only empty season, rollover and saved epoch mismatch)")

-- Minimal legacy development root shape, reproduced without player IDs or
-- private SavedVariables. A zero session index with no history is valid.
for _,client in ipairs({"forever","retail"}) do
    local owner="Player-1-EMPTY"
    local a={version=2,kind="account",scope="LOCAL",clients={[client]={probe=1}}}
    local c={version=2,kind="character",scope="LOCAL",owner=owner,
        clients={[client]={probe=1,sessionStartIndex=0,runCounter=0}}}
    local writes=0
    local current=owner
    local ns={}
    for _,name in ipairs({"PersonalHistory","CompetitiveStorage"}) do
        assert(loadfile(base.."Core/"..name..".lua"))("DuelsReimagined",ns)
    end
    local S=ns.CompetitiveStorage.NewPrivateTournamentFixture(function()return a,c end,
        function(aa,cc)a,c=aa,cc;writes=writes+1 end,function()return client end,function()return current end)
    S.MarkLoaded()
    assert(S.Snapshot().state=="ready" and S.Snapshot().prepared and writes==0)
    assert(S.ReadLocalHistory().overall.total==0 and S.Prepare() and writes==0)
    current="Player-1-OTHER"
    local originalA,originalC=a,c
    assert(S.Snapshot().reason=="invalid_or_unsupported_storage" and not S.Prepare())
    assert(not S.ReadDuelProgression(),"reused name with wrong GUID must not inherit XP")
    assert(a==originalA and c==originalC and writes==0,"wrong owner must not rewrite either root")
    -- Explicit external development reset only; no automatic recovery on failure.
    a,c=nil,nil
    assert(S.Snapshot().state=="ready" and not S.Snapshot().prepared and writes==0)
    assert(S.Prepare() and S.Snapshot().prepared and c.owner==current and writes==1)
    assert(S.ReadLocalHistory().overall.total==0)
end
print("Empty development storage shape, owner mismatch isolation and explicit reset: PASS")


-- Fresh-install lifecycle across all four actual SavedVariables owners,
-- using the real Settings ADDON_LOADED callback rather than manually
-- marking storage or initializing competitive recording.
do
    local names={"DuelsReimaginedDB","DuelsReimaginedCharacterPreferences",
        "DuelsReimaginedCompetitiveDB","DuelsReimaginedCharacterDB",
        "GetLocale","GetBuildInfo","GetServerTime","CreateFrame","issecretvalue","canaccessvalue"}
    local prior={};for _,key in ipairs(names)do prior[key]=_G[key]end
    issecretvalue=nil;canaccessvalue=nil
    now=1797000000 -- before the player season
    GetServerTime=function()return now end
    GetLocale=function()return "deDE" end
    for _,client in ipairs({"forever","retail"})do
        DuelsReimaginedDB,DuelsReimaginedCharacterPreferences,
            DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil,nil,nil
        local function Boot(owner,initial,reloading)
            local ns={Group={ReadPlayerIdentity=function()return {guid=owner}end}}
            local frames,callbacks,tags={},{},{}
            GetBuildInfo=function()
                return client=="forever" and "1.60.1" or "12.1.7","fixture","fixture",
                    client=="forever" and 16001 or 120107
            end
            CreateFrame=function()
                local f={events={}}
                function f:RegisterEvent(event)self.events[event]=true end
                function f:UnregisterEvent(event)self.events[event]=nil end
                function f:UnregisterAllEvents()self.events={}end
                function f:SetScript(_,fn)self.onEvent=fn end
                frames[#frames+1]=f;return f
            end
            ns.DuelDetection={GetSnapshot=function()return {scope="LOCAL",state="idle"}end,
                Subscribe=function(fn)callbacks[#callbacks+1]=fn end}
            ns.Communication={Subscribe=function(tag,fn)assert(not tags[tag]);tags[tag]=fn end,
                Send=function()error("fresh installation must not send a ranked test packet")end}
            for _,path in ipairs({"Core/RuntimeSafety.lua","Core/Localization.lua","Locales/deDE.lua","Locales/ltLT.lua",
                "Core/Client.lua","Core/CompetitiveScope.lua","Core/Settings.lua","Core/ResultConfirmation.lua",
                "Core/MatchLedger.lua","Core/PersonalHistory.lua","Core/CompetitiveRules.lua","Core/SeasonRules.lua",
                "Core/RatingEngine.lua","Core/LeaderboardSync.lua","Core/CompetitiveManifest.lua",
                "Core/CompetitiveIntegrity.lua","Core/SyncProtocol.lua",
                "Core/Challenges.lua","Core/CompetitiveStorage.lua","Core/CompetitiveLifecycle.lua",
                "Core/Achievements.lua","Core/DuelistTitles.lua","Core/DuelistCollections.lua",
                "Core/PersonalRecords.lua","Core/CareerMilestones.lua","Core/Objectives.lua","UI/CompetitivePreview.lua"})do
                assert(loadfile(base..path))("DuelsReimagined",ns)
            end
            local S,C,L=ns.Settings,ns.CompetitiveStorage,ns.CompetitiveLifecycle
            local loader=frames[1]
            assert(loader.events.ADDON_LOADED and not C.GetSnapshot().prepared and C.GetSnapshot().reason=="not_loaded")
            assert(S.GetStorageHealth()=="SKIP" and not L.GetSnapshot().localRecording)
            loader.onEvent(loader,"ADDON_LOADED","OtherAddon")
            assert(loader.events.ADDON_LOADED and C.GetSnapshot().reason=="not_loaded")
            loader.onEvent(loader,"ADDON_LOADED","DuelsReimagined")
            assert(not loader.events.ADDON_LOADED and #callbacks==1 and tags.A1 and tags.R1 and tags.S1)
            assert(ns.Client.Kind()==client and L.GetSnapshot().localRecording and not L.CanCommunicate())
            assert(S.GetStorageHealth()=="PASS" and C.GetSnapshot().state=="ready")
            for _,f in ipairs(frames)do
                if f.events.PLAYER_ENTERING_WORLD then f.onEvent(f,"PLAYER_ENTERING_WORLD",initial,reloading)end
            end
            assert(C.GetSnapshot().prepared and C.ReadSessionStats(now).state=="ready")
            return ns,callbacks[1]
        end
        local n,cb=Boot(me,true,false)
        local S,C=n.Settings,n.CompetitiveStorage
        assert(n.Localization.GetLocale()=="deDE" and S.Get("addonLanguage")=="auto")
        assert(S.Get("duelHUDEnabled")==true and S.Get("prepEnabled")==true)
        assert(C.ReadLocalHistory().overall.total==0 and C.ReadSessionStats(now).total==0)
        assert(#S.GetAcademyReviewIDs(false)==0 and #S.GetAcademyReviewIDs(true)==0)
        assert(DuelsReimaginedCharacterPreferences.preferenceV1 and DuelsReimaginedCharacterPreferences.academyReviews==nil,"empty review read must not create review data")
        local function Progress(n)
            local data=n.CompetitivePreview.Local()
            local awards=n.Achievements.Current(data)
            local byID={};for _,a in ipairs(awards.rows)do byID[a.id]=a end
            local titles=n.DuelistTitles.Read(data)
            local collections=n.DuelistCollections.Model(awards,titles)
            local records=n.PersonalRecords.Evaluate(data,"All Duels")
            local career=n.CareerMilestones.Project(data,awards)
            return data,awards,byID,titles,collections,records,career
        end
        local data,awards,byID,titles,collections,records,career=Progress(n)
        assert(data.scope=="LOCAL" and #data.matches==0 and awards.earned==0 and awards.points==0)
        assert(not byID.first.earned and not byID.begin.earned and byID.placement.unavailable)
        assert(titles.earned==0 and not collections.byKind.effect.frostfall.earned and records.count==0 and #career.rows==0)
        -- The character preference schema is initialized on login. A denied
        -- reward must not change that root or create an equipped reward.
        local rewardPrefs=DuelsReimaginedCharacterPreferences
        local preferenceSchema=rewardPrefs.preferenceV1
        assert(rewardPrefs.equippedTitle==nil and rewardPrefs.profileEffect==nil)
        local titleSetter,cosmeticSetter=S.SetCharacterTitle,S.SetCharacterCosmetic
        local attemptedWrites=0
        S.SetCharacterTitle=function(...)attemptedWrites=attemptedWrites+1;return titleSetter(...)end
        S.SetCharacterCosmetic=function(...)attemptedWrites=attemptedWrites+1;return cosmeticSetter(...)end
        assert(not n.DuelistTitles.Equip("first") and not n.DuelistCollections.Equip("effect","frostfall"))
        S.SetCharacterTitle,S.SetCharacterCosmetic=titleSetter,cosmeticSetter
        assert(attemptedWrites==0 and DuelsReimaginedCharacterPreferences==rewardPrefs
            and rewardPrefs.preferenceV1==preferenceSchema
            and rewardPrefs.equippedTitle==nil and rewardPrefs.profileEffect==nil,
            "locked rewards must not write equipped choices")
        local objective=n.Objectives.AchievementKey("first")
        assert(S.SetObjectiveBookmarks({objective}))
        assert(not n.Objectives.Model().rows[1].complete)
        assert(S.PrepareHandbook());S.SetWorkspace("hall","overview",0)
        assert(S.PrepareHandbook(),"opening workspace must not acknowledge tutorial")
        S.AcknowledgeHandbook();assert(not S.PrepareHandbook())
        S.Set("duelHUDEnabled",false);assert(S.Set("addonLanguage","ltLT"))
        assert(n.Localization.GetLocale()=="deDE" and S.NeedsReload())
        local r={scope="LOCAL",client=client,id=1,kind="standard",opponent={guid=peer,display="Rival"},
            acceptedAt=1,endedAt=31,outcome="won",endType="knockout",reason="matching_result_and_finish",
            outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
        -- Exercise the same existing cache invalidation boundary used by the
        -- real CompetitiveUI -> DuelHUD refresh, without constructing frames.
        local refreshes=0
        n.CompetitiveUI={Refresh=function()error("background refresh must use RequestRefresh")end,
            RequestRefresh=function()refreshes=refreshes+1;n.Objectives.Invalidate()end}
        cb({scope="LOCAL",state="idle",last=r});cb({scope="LOCAL",state="idle",last=r})
        assert(refreshes==1,"one accepted observation must invalidate objectives through the refresh boundary")
        assert(C.ReadLocalHistory().overall.total==1 and C.ReadSessionStats(now).wins==1)
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(#data.matches==1 and data.matches[1].category=="Unranked" and not data.matches[1].confirmed)
        assert(data.current==0 and not data.peerEvidence and byID.placement.unavailable)
        assert(awards.earned==2 and awards.points==10 and byID.begin.earned and byID.first.earned)
        assert(not byID.double.earned and titles.earned==2 and collections.byKind.effect.frostfall.earned)
        assert(records.count==1 and records.values.fastest==30 and records.values.streak==1)
        assert(#career.rows==1 and career.rows[1].recordID==data.matches[1].id)
        assert(n.Objectives.Model().rows[1].complete==true)
        assert(n.DuelistTitles.Equip("first") and n.DuelistCollections.Equip("effect","frostfall"))
        assert(not n.DuelistCollections.Equip("effect","embers"))
        assert(DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==1)
        n=Boot(me,false,true);S,C=n.Settings,n.CompetitiveStorage
        assert(not S.Get("duelHUDEnabled") and not S.NeedsReload() and n.Localization.GetLocale()=="ltLT")
        assert(not S.PrepareHandbook() and S.GetWorkspace()=="hall")
        assert(C.ReadLocalHistory().overall.total==1 and C.ReadSessionStats(now).wins==1)
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(awards.earned==2 and titles.equipped=="first" and collections.equipped.effect=="frostfall")
        assert(n.Objectives.Model().rows[1].complete==true and records.count==1)
        local firstCharacter,firstPreferences=DuelsReimaginedCharacterDB,DuelsReimaginedCharacterPreferences
        DuelsReimaginedCharacterDB,DuelsReimaginedCharacterPreferences=nil,nil
        n=Boot("Player-3-ALT",true,false);S,C=n.Settings,n.CompetitiveStorage
        assert(C.ReadLocalHistory().overall.total==0 and C.ReadSessionStats(now).total==0)
        assert(S.Get("duelHUDEnabled") and n.Localization.GetLocale()=="ltLT" and S.PrepareHandbook(),
            "a new character must not inherit the first character's handbook acknowledgement")
        S.AcknowledgeHandbook();assert(not S.PrepareHandbook())
        assert(C.ReadChallenges(now).available and DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==1)
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(awards.earned==0 and not titles.equipped and not collections.byKind.effect.frostfall.earned)
        assert(#S.GetObjectiveBookmarks()==0 and records.count==0)
        DuelsReimaginedCharacterDB,DuelsReimaginedCharacterPreferences=firstCharacter,firstPreferences
        n,cb=Boot(me,true,false);S,C=n.Settings,n.CompetitiveStorage
        assert(C.ReadLocalHistory().overall.total==1 and C.ReadSessionStats(now).total==0)
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(titles.equipped=="first" and collections.equipped.effect=="frostfall")
        -- A second completed knockout earns the existing two-win reward;
        -- an unknown result breaks the streak and grants no extra win.
        now=now+1
        local second={};for k,v in pairs(r)do second[k]=v end
        cb({scope="LOCAL",state="idle",last=second})
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(#data.matches==2 and byID.double.earned and collections.byKind.effect.embers.earned)
        assert(records.count==2 and records.values.streak==2)
        local unknown={};for k,v in pairs(r)do unknown[k]=v end
        unknown.id=2;unknown.outcome="unknown";unknown.reason="result_not_observed"
        unknown.resultObserved=false;unknown.outcomeObserved=false;unknown.endType=nil
        cb({scope="LOCAL",state="idle",last=unknown})
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(#data.matches==3 and byID.first.earned and byID.double.earned and not byID.spree.earned)
        assert(records.count==2 and C.ReadLocalHistory().overall.wins==2)
        assert(DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==2)
        local preserved=DuelsReimaginedCharacterDB
        DuelsReimaginedCharacterDB={version=999}
        data,awards,byID,titles,collections,records,career=Progress(n)
        assert(data.storageReason and not byID.first.earned and not titles.equipped)
        assert(not n.DuelistTitles.Equip("first") and not n.DuelistCollections.Equip("effect","frostfall"))
        assert(DuelsReimaginedCharacterPreferences==firstPreferences)
        DuelsReimaginedCharacterDB=preserved
        assert(not DuelsReimaginedCompetitiveDB.clients[client].peerPopulations)
    end
    for _,key in ipairs(names)do _G[key]=prior[key]end
end
print("Player first-install and progression integration: PASS (actual lifecycle, both clients, empty views, language, tutorial, first duel, duplicate exclusion, records, achievements, titles, collections, objectives, career, reload, character isolation and invalid storage)")
