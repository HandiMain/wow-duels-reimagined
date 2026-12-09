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
        for _,path in ipairs({"Core/CompetitiveScope.lua","Core/PersonalHistory.lua","Core/Challenges.lua",
            "Core/CompetitiveStorage.lua","Core/CompetitiveLifecycle.lua"}) do
            assert(loadfile(base..path))("DuelsReimagined",ns)
        end
        local S,L=ns.CompetitiveStorage,ns.CompetitiveLifecycle
        assert(S.LocalRecordingEnabled() and S.PeerEpoch()==1798156800 and ns.CompetitiveScope.RankedReady())
        -- Explicitly exercise the disabled build contract in this offline namespace.
        S.PeerEpoch=function()return nil end
        S.MarkLoaded()
        L.Initialize();L.Initialize()
        assert(#callbacks==1 and #frames==1)
        frames[1].onEvent(frames[1],"PLAYER_ENTERING_WORLD",initial,reloading)
        assert(L.GetSnapshot().localRecording and not L.CanCommunicate())
        assert(L.GetDiagnosticResources().subscriptions==1 and L.GetDiagnosticResources().timers==0)
        return S,L,callbacks[1]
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
    local S,L,cb=Open(true,false,me)
    assert(S.ReadLocalHistory().overall.total==0 and S.ReadSessionStats().total==0)
    local c={time=1,direction="outgoing",kind="standard",opponent={guid=peer,key="rival",display="Rival"}}
    cb({scope="LOCAL",state="challenge",challenge=c})
    cb({scope="LOCAL",state="accepted",active={id=1}})
    Finish(cb,Result(1));Finish(cb,Result(1))
    local h=assert(S.ReadLocalHistory())
    assert(h.overall.total==1 and h.overall.wins==1 and h.history[1].rankReason=="native_unranked")
    assert(h.history[1].duelMode=="practice" and not h.history[1].matchID)
    assert(S.ReadSessionStats(now).wins==1 and S.ReadSessionStats(now).rating==nil)
    local p=DuelsReimaginedCompetitiveDB.clients[client].challengeProgress
    assert(p.day.duels==1 and p.day.wins==1 and S.ReadChallenges(now).available)
    Finish(cb,Result(2,"tournament"))
    local death=Result(3);death.kind="death";death.reason="death_duel_excluded";Finish(cb,death)
    assert(S.ReadLocalHistory().overall.total==1)
    Finish(cb,Result(4,nil,"unknown"))
    h=assert(S.ReadLocalHistory());assert(h.overall.total==2 and h.overall.unknown==1 and h.overall.wins==1)
    assert(DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==1)
    local run="run-"..DuelsReimaginedCharacterDB.clients[client].runCounter
    local beforeA,beforeC=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
    local ok,why=S.RecordLocalObservation(run,Result(5),{scope="PEER"})
    assert(not ok and why=="peer_disabled" and beforeA==DuelsReimaginedCompetitiveDB and beforeC==DuelsReimaginedCharacterDB)
    assert(not S.OpenPeerNode())
    -- Reload retains the session boundary and allocates a different run.
    S,L,cb=Open(false,true,me)
    assert(S.ReadSessionStats(now).total==2)
    Finish(cb,Result(1,nil,"lost"))
    h=assert(S.ReadLocalHistory());assert(h.overall.total==3 and h.overall.losses==1)
    assert(h.history[1].id~=h.history[3].id)
    assert(S.ReadSessionStats(now).total==3)
    -- Separate character root, same account progression; returning restores history.
    local saved=DuelsReimaginedCharacterDB
    DuelsReimaginedCharacterDB=nil
    S,L,cb=Open(true,false,"Player-3-ALT")
    assert(S.ReadLocalHistory().overall.total==0 and S.ReadSessionStats(now).total==0)
    assert(DuelsReimaginedCompetitiveDB.clients[client].challengeProgress.day.wins==1)
    DuelsReimaginedCharacterDB=saved
    S,L,cb=Open(true,false,me)
    assert(S.ReadLocalHistory().overall.total==3 and S.ReadSessionStats(now).total==0)
    assert(not DuelsReimaginedCompetitiveDB.clients[client].peerPopulations)
end
print("Local recording: PASS (both mocked clients, native unranked, duplicates, tournament/death exclusion, unknown outcome, challenge progress, peer gate, reload and character isolation)")

-- Exercise the exact configured verification calendar in an isolated offline
-- namespace. No simulated evidence or controls are present in the player UI.
for _,client in ipairs({"forever","retail"}) do
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=nil,nil
    local epoch=1798156800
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
    now=1797292800 -- 2026-12-15 private verification day
    assert(not S.CurrentPeerSchedule() and not L.CanCommunicate(),
        "private verification date must not open the launch calendar")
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
    assert(a==originalA and c==originalC and writes==0,"wrong owner must not rewrite either root")
    -- Explicit external development reset only; no automatic recovery on failure.
    a,c=nil,nil
    assert(S.Snapshot().state=="ready" and not S.Snapshot().prepared and writes==0)
    assert(S.Prepare() and S.Snapshot().prepared and c.owner==current and writes==1)
    assert(S.ReadLocalHistory().overall.total==0)
end
print("Empty development storage shape, owner mismatch isolation and explicit reset: PASS")
