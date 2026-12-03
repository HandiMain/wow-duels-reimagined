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
        assert(S.LocalRecordingEnabled() and not S.PeerEpoch() and not ns.CompetitiveScope.RankedReady())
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
