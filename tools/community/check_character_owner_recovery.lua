-- Real production storage adapter with mocked local roots; no player data.
local function Check(value,label)assert(value,label)end
for _,client in ipairs({"forever","retail"})do
    local current,old="Player-1-NEW","Player-1-OLD"
    local function Boot()
        local ns={Client={Kind=function()return client end},Group={ReadPlayerIdentity=function()return {guid=current}end}}
        assert(loadfile("addon/DuelsReimagined/Core/Challenges.lua"))("DuelsReimagined",ns)
        assert(loadfile("addon/DuelsReimagined/Core/CompetitiveStorage.lua"))("DuelsReimagined",ns)
        local S=ns.CompetitiveStorage;S.MarkLoaded();return S
    end
    local function Original()
        return {version=2,scope="LOCAL",kind="character",owner=old,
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
    Check(S.GetOwnerRecoveryState()=="records_preserved","populated status")
    DuelsReimaginedCharacterDB,DuelsReimaginedCharacterRecovery=Original(),oldRoot
    local other=DuelsReimaginedCharacterDB
    S=Boot()
    Check(not S.StartSession(false) and DuelsReimaginedCharacterDB==other and DuelsReimaginedCharacterRecovery==oldRoot,"existing archive never overwritten")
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
print("Character owner recovery: PASS (empty metadata only, preserved original, reload, populated/invalid roots and existing backup protected)")
