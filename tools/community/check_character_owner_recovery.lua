-- Real production storage adapter with mocked local roots; no player data.
local function Check(value,label)assert(value,label)end
for _,client in ipairs({"forever","retail"})do
    local current,old="Player-1-NEW","Player-1-OLD"
    local function Boot(identity)
        identity=identity or function()return current end
        local ns={Client={Kind=function()return client end},Group={ReadPlayerIdentity=function()return {guid=identity()}end}}
        assert(loadfile("addon/DuelsReimagined/Core/PersonalHistory.lua"))("DuelsReimagined",ns)
        assert(loadfile("addon/DuelsReimagined/Core/Challenges.lua"))("DuelsReimagined",ns)
        assert(loadfile("addon/DuelsReimagined/Core/CompetitiveStorage.lua"))("DuelsReimagined",ns)
        local S=ns.CompetitiveStorage;S.MarkLoaded();return S
    end
    local function Original(owner)
        return {version=2,scope="LOCAL",kind="character",owner=owner or old,
            clients={[client]={probe=0,runCounter=0,sessionStartIndex=0}}}
    end
    local function Account()
        return {version=2,scope="LOCAL",kind="account",clients={[client]={probe=0}}}
    end
    local oldRoot=Original()
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=Account(),oldRoot,nil
    local S=Boot()
    Check(S.GetSnapshot().validation.character=="owner_mismatch","mismatched root blocked before startup transaction")
    Check(DuelsReimaginedCharacterRecovery==nil and DuelsReimaginedCharacterDB==oldRoot,"scan is read only")
    Check(S.StartSession(false),"empty mismatch recovery")
    Check(DuelsReimaginedCharacterRecovery==oldRoot and oldRoot.owner==old,"exact original preserved")
    Check(DuelsReimaginedCharacterDB.owner==current and DuelsReimaginedCharacterDB~=oldRoot,"fresh root only")
    Check(S.GetSnapshot().state=="ready" and S.GetSnapshot().validation.history=="empty","new character ready")
    Check(S.GetOwnerRecoveryState()=="empty_root_archived","recovery status")
    S=Boot()
    Check(S.StartSession(false) and DuelsReimaginedCharacterRecovery==oldRoot,"reload preserves archive")
    local populated=Original()
    populated.clients[client].localHistory={unknown="preserve"}
    DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=populated,nil
    S=Boot()
    Check(not S.StartSession(false) and DuelsReimaginedCharacterDB==populated and not DuelsReimaginedCharacterRecovery,"populated or unverified history never overwritten")
    Check(S.GetOwnerRecoveryState()=="unverified_original","invalid history status")
    -- Build a genuine, nonempty old-character root with the production writer.
    DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=nil,nil
    S=Boot(function()return old end)
    Check(S.StartSession(false),"old owner starts")
    local function Result(id,outcome)
        return {scope="LOCAL",client=client,id=id,kind="standard",opponent={guid="Player-2-RIVAL",display="Rival"},
            acceptedAt=1,endedAt=31,outcome=outcome,endType="knockout",reason="matching_result_and_finish",
            outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
    end
    local run=S.BeginLocalRun()
    Check(S.RecordLocalObservation(run,Result(1,"won")),"old owner records win")
    local populatedOld=DuelsReimaginedCharacterDB
    Check(S.ReadLocalHistory().overall.wins==1,"old win readable")
    local progress=DuelsReimaginedCompetitiveDB.clients[client].challengeProgress
    S=Boot()
    Check(S.StartSession(false),"populated mismatched root recovers")
    Check(S.GetOwnerRecoveryState()=="records_archived","populated recovery status")
    Check(DuelsReimaginedCharacterRecovery==populatedOld and populatedOld.owner==old,"old root exactly archived")
    Check(S.ReadLocalHistory().overall.total==0 and DuelsReimaginedCharacterDB.owner==current,"no inherited history")
    Check(S.ReadSessionStats().total==0,"fresh session")
    run=S.BeginLocalRun()
    Check(S.RecordLocalObservation(run,Result(1,"lost")),"new character records own defeat")
    Check(S.ReadLocalHistory().overall.total==1 and S.ReadLocalHistory().overall.losses==1,"new history isolated")
    Check(DuelsReimaginedCharacterRecovery==populatedOld,"writing new results preserves old archive")
    S=Boot()
    Check(S.StartSession(false) and S.ReadLocalHistory().overall.losses==1,"new history survives reload")
    Check(DuelsReimaginedCharacterRecovery==populatedOld,"archive survives reload")
    -- Another name reuse must preserve both validated roots, including records.
    local secondPopulated=DuelsReimaginedCharacterDB
    S=Boot(function()return "Player-1-NEXT" end)
    Check(S.StartSession(false) and S.ReadLocalHistory().overall.total==0,"second populated recovery")
    Check(DuelsReimaginedCharacterRecovery.roots[1]==populatedOld and DuelsReimaginedCharacterRecovery.roots[2]==secondPopulated,"both populated roots preserved")
    DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=Original("Player-1-SECOND"),oldRoot
    local other=DuelsReimaginedCharacterDB
    S=Boot()
    Check(S.StartSession(false),"second empty mismatch recovery")
    local archive=DuelsReimaginedCharacterRecovery
    Check(archive.version==1 and #archive.roots==2 and archive.roots[1]==oldRoot and archive.roots[2]==other,"both exact originals preserved")
    Check(DuelsReimaginedCharacterDB.owner==current and S.GetSnapshot().state=="ready","second recovery ready")
    S=Boot()
    Check(S.StartSession(false) and DuelsReimaginedCharacterRecovery==archive,"reload keeps archive")
    DuelsReimaginedCharacterDB=Original()
    S=Boot()
    Check(S.StartSession(false) and DuelsReimaginedCharacterRecovery==archive,"exact duplicate already archived")
    local third=Original("Player-1-THIRD")
    DuelsReimaginedCharacterDB=third
    local account=DuelsReimaginedCompetitiveDB
    local reads=0
    S=Boot(function()reads=reads+1;if reads<=2 then return current end end)
    Check(not S.StartSession(false) and DuelsReimaginedCharacterDB==third and DuelsReimaginedCharacterRecovery==archive
        and DuelsReimaginedCompetitiveDB==account and S.GetOwnerRecoveryState()=="initialization_failed","rollback retains all roots")
    S=Boot()
    Check(S.StartSession(false) and #DuelsReimaginedCharacterRecovery.roots==3
        and DuelsReimaginedCharacterRecovery.roots[3]==third,"third distinct empty root preserved")
    local badBackup=Original()
    badBackup.clients[client].localHistory={unknown="preserve"}
    DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=Original(),badBackup
    local blocked=DuelsReimaginedCharacterDB
    S=Boot()
    Check(not S.StartSession(false) and DuelsReimaginedCharacterRecovery==badBackup and DuelsReimaginedCharacterDB==blocked,"unverified backup protected")
    local full={version=1,roots={}}
    for i=1,8 do full.roots[i]=Original("Player-1-ARCHIVE"..i) end
    DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=Original(),full
    blocked=DuelsReimaginedCharacterDB
    S=Boot()
    Check(not S.StartSession(false) and DuelsReimaginedCharacterRecovery==full and DuelsReimaginedCharacterDB==blocked,"full archive never evicts")
    local invalid=Account();invalid.version=999
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=invalid,Original(),nil
    S=Boot()
    Check(not S.StartSession(false) and DuelsReimaginedCompetitiveDB==invalid and DuelsReimaginedCharacterRecovery==nil,"invalid account blocks recovery")
    DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB=Account(),nil
    DuelsReimaginedCompetitiveDB.clients[client].challengeProgress={version=999}
    S=Boot()
    local state=S.GetSnapshot()
    Check(state.reason=="invalid_or_unsupported_storage" and state.validation.account=="invalid_challenge_progress" and state.validation.character=="empty",
        "real invalid challenge root classification: "..tostring(state.reason).."/"..tostring(state.validation.account).."/"..tostring(state.validation.character))
end
print("Character owner recovery: PASS (repeated empty and populated recovery, isolated new results, exact archives, rollback, reload and invalid roots protected)")
