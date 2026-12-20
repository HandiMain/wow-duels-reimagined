local _,ns=...
-- Character-local observations and separately gated competitive peer persistence.
local P={}
ns.CompetitiveStorage=P
local VERSION,MAX=2,2147483647
-- Player-build local recording is independent of the ranked peer epoch.
-- Only canonical LOCAL observations reach the character history.
local LOCAL_RECORDING_ENABLED=true
-- Separate production journal and transport from historical QA.
local TOURNAMENT_TEST_ENABLED=false
local TOURNAMENT_ENABLED=true
function P.TournamentTestEnabled() return TOURNAMENT_TEST_ENABLED end
function P.TournamentEnabled() return TOURNAMENT_ENABLED end
-- Temporary develop-only ranked rehearsal, approved for ordinary installation.
-- Restore 2026-12-25 00:00 UTC before release; never import rehearsal evidence.
local PEER_TEST_ENABLED=true
local PEER_EPOCH=1797292800 -- 2026-12-15 00:00 UTC (rehearsal)
function P.LocalRecordingEnabled() return LOCAL_RECORDING_ENABLED end
function P.PeerEpoch()
    if LOCAL_RECORDING_ENABLED and PEER_TEST_ENABLED and ns.CompetitiveScope and ns.CompetitiveScope.RankedReady() then return PEER_EPOCH end
end
-- One calendar contract for read, write and transport. A configured
-- epoch is not permission to exchange evidence before the season starts.
function P.ActivePeerSchedule(asOf)
    local epoch=P.PeerEpoch()
    if not epoch then return nil,"disabled" end
    local rules=ns.SeasonRules
    local schedule=rules and rules.Schedule(epoch,asOf)
    if not schedule then return nil,"season_unavailable" end
    return schedule
end
function P.CurrentPeerSchedule()
    if not P.PeerEpoch() then return nil,"disabled" end
    if type(GetServerTime)~="function" then return nil,"season_unavailable" end
    local ok,stamp=pcall(GetServerTime)
    if not ok then return nil,"season_unavailable" end
    if type(issecretvalue)=="function" then
        local safe,secret=pcall(issecretvalue,stamp)
        if not safe or secret then return nil,"season_unavailable" end
    end
    if type(canaccessvalue)=="function" then
        local safe,allowed=pcall(canaccessvalue,stamp)
        if not safe or allowed~=true then return nil,"season_unavailable" end
    end
    return P.ActivePeerSchedule(stamp)
end
local function Client(k) return k=="forever" or k=="retail" end
local function Guid(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil
end
local function Count(v)
    return type(v)=="number" and v>=0 and v<=MAX and v==math.floor(v)
end
local function OpenLedger(client,raw)
    if type(raw)=="table" and raw.version==2 then return ns.MatchLedger.OpenCompactSimulated(client,raw) end
    return ns.MatchLedger.OpenSimulated(client,raw)
end
local function SaveLedger(node,previous)
    if type(previous)=="table" and previous.version==2 then return node.SaveCompact() end
    return node.Save()
end
local function Text(v,max)
    return type(v)=="string" and #v>0 and #v<=max and not v:find("[%c|]")
        and v:match("%S")~=nil
end
-- Local fixture metadata, not proof of a player's identity or class in a duel.
-- Never relayed or used in rating calculations. Latest whole observation wins.
local function Identity(client,v)
    if type(v)~="table" or v.scope~="SIMULATED" or v.client~=client or not Guid(v.guid)
        or not Text(v.name,64) or not Text(v.fullName,128)
        or type(v.observedAt)~="number" or v.observedAt<1 or v.observedAt>4102444800
        or v.observedAt~=math.floor(v.observedAt) then return nil end
    if v.realm~=nil and not Text(v.realm,64) then return nil end
    if v.class~=nil and (not Text(v.class,24) or not v.class:match("^[A-Z]+$")) then return nil end
    if v.faction~=nil and v.faction~="Alliance" and v.faction~="Horde" and v.faction~="Neutral" then return nil end
    local clean={scope="SIMULATED",client=client,guid=v.guid,name=v.name,fullName=v.fullName,
        observedAt=v.observedAt,realm=v.realm,class=v.class,faction=v.faction}
    for k in pairs(v) do if clean[k]==nil then return nil end end
    return clean
end
local function KnownPlayers(ledger)
    local known={}
    if ledger then
        local snap=ledger.Snapshot()
        for _,r in ipairs(snap.matched) do known[r.player1]=true;known[r.player2]=true end
        for _,e in ipairs(snap.disputed) do local r=e.evidence[1];known[r.player1]=true;known[r.player2]=true end
    end
    return known
end
-- One persisted ledger; season metadata adds only calendar and clock evidence.
local function SeasonNode(client,ledger,season)
    local rules=ns.SeasonRules
    if type(season)~="table" or season.version~=1 or season.rule~=rules.BALANCED_ID
        or not rules.Schedule(season.epoch,season.epoch) or type(season.clocks)~="table" or type(ledger)~="table" then return nil end
    for k in pairs(season) do if k~="version" and k~="rule" and k~="epoch" and k~="clocks" then return nil end end
    if ledger.version==2 then
        local opened=OpenLedger(client,ledger);if not opened then return nil end
        ledger=opened.Save()
    end
    return ns.LeaderboardSync.OpenSeasonSimulated(client,season.epoch,{version=1,scope="SIMULATED",client=client,
        rule=ns.CompetitiveRules.ID,ledger=ledger,clocks=season.clocks})
end
-- Exact, compact peer evidence. No simulation ledger is allowed here.
local function OpenPeerEvidence(client,raw,population)
    if population~=nil and not (ns.CompetitiveScope and ns.CompetitiveScope.Code(population,client)) then return nil end
    if type(raw)~="table" or raw.population~=population or raw.scope~="PEER" or
        not ns.SeasonRules.Schedule(raw.epoch,raw.epoch) then return nil end
    local derived=population~=nil and (raw.version==3 or raw.version==4)
    if not derived and (raw.version~=(population and 2 or 1) or type(raw.clocks)~="table") then return nil end
    for k in pairs(raw) do
        if k~="version" and k~="scope" and k~="epoch" and k~="ledger" and k~="population"
            and not (k=="clocks" and not derived) then return nil end
    end
    if derived then return ns.LeaderboardSync.OpenCompactSeasonPeer(client,raw.epoch,raw.ledger,population,raw.version==4) end
    local ledger=ns.MatchLedger.OpenCompactPeer(client,raw.ledger)
    if not ledger then return nil end
    return ns.LeaderboardSync.OpenSeasonPeer(client,raw.epoch,{version=1,scope="PEER",client=client,
        rule=ns.CompetitiveRules.ID,ledger=ledger.Save(),clocks=raw.clocks,population=population},population)
end
-- Only called on validated account roots. v4 counts are checked by the
-- segmented ledger decoder; older compact envelopes have flat entries.
local function PeerEvidenceCount(raw)
    if not raw then return 0 end
    if raw.version==4 then return raw.ledger.count end
    local n=0
    for _ in pairs(raw.ledger.entries) do n=n+1 end
    return n
end
local function SavePeerEvidence(client,node,population,version,validated)
    if not node or node.GetScope()~="PEER" or node.GetPopulation()~=population then return nil end
    -- Explicit writes to a scoped population use v4. Validated reads of older
    -- envelopes retain their encoding, including unrelated population data.
    version=version or (population and 4 or 1)
    if version~=(population and 2 or 1) and not (population and (version==3 or version==4)) then return nil end
    local packed,clocks
    if validated then
        -- Only Root supplies this flag, immediately after successful Open.
        packed,clocks=node.SaveDiskEvidence(version==4,version<=2)
    else
        local data=node.Save()
        local ledger=ns.MatchLedger.OpenPeer(client,data.ledger)
        if not ledger then return nil end
        packed=version==4 and ledger.SaveSegmented() or ledger.SaveCompact()
        if version<=2 then clocks=data.clocks end
    end
    if not packed then return nil end
    return {version=version,scope="PEER",epoch=node.GetSeasonEpoch(),ledger=packed,population=population,clocks=clocks}
end
-- Private character commitment journal; the tournament domain validates its shape.
local function TournamentJournal(client,owner,raw,private,validator)
    local r=ns.TournamentRecovery
    return r and (validator or r.Validate)(client,owner,raw,private)
end
-- Only called on roots already validated by PersonalHistory.OpenLocal.
-- Compact completed-series index, inside the existing character/client root.
-- No copies of duel payloads, rankings, timestamps or peer statements.
local function ShowdownKey(id)
    if type(id)~="string" or #id>40 then return nil end
    local run,cycle=id:match("^run%-(%d+):(%d+)$")
    run,cycle=tonumber(run),tonumber(cycle)
    if Count(run) and Count(cycle) and run>0 and cycle>0 and id=="run-"..run..":"..cycle then return run,cycle end
end
local function ShowdownArchive(raw,owner,maxRun)
    if raw==nil then return {} end
    if type(raw)~="table" or #raw>4096 then return nil end
    local out,used={},{}
    local n=0
    for k in pairs(raw) do n=n+1;if not Count(k) or k<1 or k>#raw then return nil end end
    if n~=#raw then return nil end
    for _,v in ipairs(raw) do
        if type(v)~="table" or not Guid(v.peer) or v.peer==owner or type(v.token)~="string"
            or #v.token>32 or not v.token:match("^%d+%-%d+$")
            or (v.bestOf~=3 and v.bestOf~=5) or type(v.rounds)~="table"
            or #v.rounds<(v.bestOf+1)/2 or #v.rounds>v.bestOf then return nil end
        local clean={peer=v.peer,token=v.token,bestOf=v.bestOf,rounds={}}
        for k in pairs(v) do if k~="peer" and k~="token" and k~="bestOf" and k~="rounds" then return nil end end
        local count=0;for k in pairs(v.rounds) do count=count+1;if not Count(k) or k<1 or k>#v.rounds then return nil end end
        if count~=#v.rounds then return nil end
        local wins,losses,previousRun,previousCycle=0,0,nil,nil
        local need=(v.bestOf+1)/2
        for i,row in ipairs(v.rounds) do
            if type(row)~="table" or (row.outcome~="won" and row.outcome~="lost") then return nil end
            local run,cycle=ShowdownKey(row.id)
            if not run or run>maxRun or used[row.id] or (previousRun and (run~=previousRun or cycle<=previousCycle)) then return nil end
            for k in pairs(row) do if k~="id" and k~="outcome" then return nil end end
            if wins==need or losses==need then return nil end
            if row.outcome=="won" then wins=wins+1 else losses=losses+1 end
            previousRun,previousCycle=run,cycle;used[row.id]=true
            clean.rounds[i]={id=row.id,outcome=row.outcome}
        end
        if wins~=need and losses~=need then return nil end
        out[#out+1]=clean
    end
    return out
end
P.ValidateShowdownArchive=ShowdownArchive
local function LocalHistoryCount(raw)
    if not raw then return 0 end
    return raw.version==3 and raw.count or #raw.observations
end
local function Root(raw,kind,owner,scope,validator)
    local clean={version=VERSION,kind=kind,owner=owner,scope=scope,clients={}}
    if raw==nil then return clean end
    -- Fixed diagnostic tokens only. Validation and preservation rules are unchanged.
    if type(raw)~="table" then return nil,"invalid_root_type" end
    if raw.version~=1 and raw.version~=VERSION then return nil,"unsupported_schema" end
    if raw.kind~=kind then return nil,"kind_mismatch" end
    if raw.owner~=owner then return nil,"owner_mismatch" end
    if type(raw.clients)~="table" then return nil,"invalid_clients" end
    local legacy=raw.version==1
    if (legacy and raw.scope~=nil) or (not legacy and raw.scope~=scope) then return nil,"scope_mismatch" end
    for k in pairs(raw) do
        if k~="version" and k~="kind" and k~="owner" and k~="clients" and k~="scope" then return nil,"unexpected_root_field" end
    end
    for k,v in pairs(raw.clients) do
        if not Client(k) or type(v)~="table" or not Count(v.probe) then return nil,"invalid_client_part" end
        local part={probe=v.probe}
        if kind=="character" then
            if not legacy and not Count(v.runCounter) then return nil,"invalid_run_counter" end
            part.runCounter=legacy and 0 or v.runCounter
        end
        for field in pairs(v) do
            if field~="probe" and not (not legacy and kind=="character" and field=="runCounter")
                and not (not legacy and scope=="SIMULATED" and ((kind=="account" and (field=="ledger" or field=="season" or field=="identities"))
                    or (kind=="character" and (field=="history" or field=="tournamentJournal"))))
                and not (not legacy and scope=="LOCAL" and kind=="character" and (field=="localHistory" or field=="levelOverflow" or field=="legacyLevelCount" or field=="sessionStartIndex" or field=="tournamentTestJournal" or field=="tournamentLiveJournal" or field=="showdownHistory"))
                and not (not legacy and scope=="LOCAL" and kind=="account" and (field=="peerEvidence" or field=="peerPopulations" or field=="challengeProgress")) then return nil,"unexpected_client_field" end
        end
        if scope=="SIMULATED" and not legacy and kind=="character" and v.tournamentJournal~=nil then
            part.tournamentJournal=TournamentJournal(k,owner,v.tournamentJournal)
            if not part.tournamentJournal then return nil,"invalid_tournament_journal" end
        end
        -- Preserve old test journals; never promote them to real history.
        if scope=="LOCAL" and not legacy and kind=="character" then
            for _,field in ipairs({"tournamentTestJournal","tournamentLiveJournal"}) do
                local envelope=v[field]
                if envelope~=nil then
                    local tag=field=="tournamentLiveJournal" and "TOURNAMENT" or "PRIVATE_TEST"
                    if type(envelope)~="table" or envelope.scope~=tag or envelope.version~=1 then return nil,"invalid_tournament_envelope" end
                    for key in pairs(envelope) do if key~="scope" and key~="version" and key~="journal" then return nil,"invalid_tournament_envelope" end end
                    if type(envelope.journal)~="table" then return nil,"invalid_tournament_journal" end
                    local journal=TournamentJournal(k,owner,envelope.journal,true,validator)
                    if not journal then return nil,"invalid_tournament_journal" end
                    part[field]={scope=tag,version=1,journal=journal}
                end
            end
        end
        -- Only private simulation roots can contain simulated records.
        if scope=="SIMULATED" and not legacy then
            if kind=="account" and v.ledger~=nil then
                local ledger=OpenLedger(k,v.ledger)
                if not ledger then return nil,"invalid_simulated_ledger" end
                part.ledger=SaveLedger(ledger,v.ledger)
            elseif kind=="character" and v.history~=nil then
                local empty=ns.MatchLedger.OpenSimulated(k)
                local history=ns.PersonalHistory.OpenSimulated(k,owner,empty,v.history)
                if not history then return nil,"invalid_simulated_history" end
                part.history=history.Save()
                for _,src in ipairs(part.history.observations) do
                    local n=tonumber(src.run:match("^run%-(%d+)$"))
                    if not Count(n) or n==0 or n>part.runCounter or src.run~="run-"..n then return nil,"invalid_run_reference" end
                end
            end
        end
        if scope=="LOCAL" and not legacy and kind=="character" and v.localHistory~=nil then
            local history=ns.PersonalHistory.OpenLocal(k,owner,v.localHistory)
            if not history then return nil,"invalid_local_history" end
            -- Keep the original encoding during ordinary validation; only
            -- an explicit new observation writes the compact representation.
            if v.localHistory.version==3 then part.localHistory=history.SavePaged()
            elseif v.localHistory.version==2 then part.localHistory=history.SaveCompact()
            else part.localHistory=history.Save() end
            for i=1,history.GetCount() do
                local run=history.GetRunAt(i)
                local n=tonumber(run:match("^run%-(%d+)$"))
                if not Count(n) or n==0 or n>part.runCounter or run~="run-"..n then return nil,"invalid_run_reference" end
            end
        end
        if scope=="LOCAL" and not legacy and kind=="character" and v.legacyLevelCount~=nil then
            if not Count(v.legacyLevelCount) or v.legacyLevelCount>=LocalHistoryCount(part.localHistory) then
                return nil,"invalid_level_boundary"
            end
            part.legacyLevelCount=v.legacyLevelCount
        end
        if scope=="LOCAL" and not legacy and kind=="character" and v.levelOverflow~=nil then
            local x=v.levelOverflow
            local function Whole(n)return type(n)=="number" and n>=0 and n<=90071992547409 and n==math.floor(n) end
            if LocalHistoryCount(part.localHistory)~=ns.PersonalHistory.GetCapacity()
                or type(x)~="table" or not Whole(x.wins) or not Whole(x.losses)
                or (x.defeats~=nil and not Whole(x.defeats)) or (x.retreatWins~=nil and not Whole(x.retreatWins))
                or not Count(x.run) or x.run<1 or x.run>part.runCounter
                or not Count(x.cycle) or x.cycle<1 then return nil,"invalid_level_overflow" end
            local count=x.wins+x.losses+(x.defeats or 0)+(x.retreatWins or 0)
            if count<1 or count>(x.run-1)*MAX+x.cycle
                or not ns.PersonalHistory.ProjectDuelLevel(ns.PersonalHistory.OverflowXP(x)+ns.PersonalHistory.GetCapacity()*125)
                then return nil,"invalid_level_overflow" end
            for key in pairs(x) do
                if key~="wins" and key~="losses" and key~="defeats" and key~="retreatWins"
                    and key~="run" and key~="cycle" then return nil,"invalid_level_overflow" end
            end
            part.levelOverflow={wins=x.wins,losses=x.losses,defeats=x.defeats,retreatWins=x.retreatWins,run=x.run,cycle=x.cycle}
        end
        if scope=="LOCAL" and not legacy and kind=="character" and v.showdownHistory~=nil then
            part.showdownHistory=ShowdownArchive(v.showdownHistory,owner,part.runCounter)
            if not part.showdownHistory then return nil,"invalid_showdown_history" end
        end
        if scope=="LOCAL" and not legacy and kind=="character" and v.sessionStartIndex~=nil then
            if not Count(v.sessionStartIndex) or v.sessionStartIndex>LocalHistoryCount(part.localHistory) then return nil,"invalid_session_boundary" end
            part.sessionStartIndex=v.sessionStartIndex
        end
        if scope=="LOCAL" and not legacy and kind=="account" and v.challengeProgress~=nil then
            part.challengeProgress=ns.Challenges.Validate(v.challengeProgress)
            if not part.challengeProgress then return nil,"invalid_challenge_progress" end
        end
        if scope=="LOCAL" and not legacy and kind=="account" and v.peerEvidence~=nil then
            local node=OpenPeerEvidence(k,v.peerEvidence)
            if not node then return nil,"invalid_peer_evidence" end
            part.peerEvidence=SavePeerEvidence(k,node,nil,1,true)
            if not part.peerEvidence then return nil,"invalid_peer_encoding" end
        end
        if scope=="LOCAL" and not legacy and kind=="account" and v.peerPopulations~=nil then
            if type(v.peerPopulations)~="table" then return nil,"invalid_peer_populations" end
            part.peerPopulations={}
            for key,rawEvidence in pairs(v.peerPopulations) do
                local node=OpenPeerEvidence(k,rawEvidence,key)
                if not node then return nil,"invalid_peer_population" end
                part.peerPopulations[key]=SavePeerEvidence(k,node,key,rawEvidence.version,true)
                if not part.peerPopulations[key] then return nil,"invalid_peer_encoding" end
            end
        end
        if scope=="SIMULATED" and not legacy and kind=="account" and v.season~=nil then
            local node=SeasonNode(k,part.ledger,v.season)
            if not node then return nil,"invalid_simulated_season" end
            part.season={version=1,rule=v.season.rule,epoch=v.season.epoch,clocks=node.Save().clocks}
        end
        if scope=="SIMULATED" and not legacy and kind=="account" and v.identities~=nil then
            if type(v.identities)~="table" then return nil,"invalid_simulated_identities" end
            local known=KnownPlayers(OpenLedger(k,part.ledger))
            local ids,n={},0
            for id,rawIdentity in pairs(v.identities) do
                n=n+1;if n>2*ns.MatchLedger.GetCapacity() or not known[id] then return nil,"invalid_simulated_identities" end
                local cleanIdentity=Identity(k,rawIdentity)
                if not cleanIdentity or cleanIdentity.guid~=id then return nil,"invalid_simulated_identities" end
                ids[id]=cleanIdentity
            end
            part.identities=ids
        end
        clean.clients[k]=part
    end
    return clean
end
-- Exact comparison against a validated, detached tree. Recursion follows
-- only the bounded canonical tree, never arbitrary untrusted nesting.
local function SameEvidence(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not SameEvidence(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
-- Injected storage access for isolated tests. Never retain SavedVariables aliases.
local BuildCompetitiveView
-- Project only the existing, append-only personal history. The session
-- boundary is a character-local row index, never a second match database.
local function SessionStats(history,start,replay,evidence)
    if type(history)~="table" or history.scope~="LOCAL" or type(history.history)~="table"
        or not Count(start) or start>#history.history then return nil end
    local out={scope="LOCAL",state="ready",total=0,wins=0,losses=0,unknown=0}
    local ids={}
    for i=start+1,#history.history do
        local row=history.history[i]
        out.total=out.total+1
        if row.outcome=="won" or row.outcome=="they_fled" then out.wins=out.wins+1
        elseif row.outcome=="lost" or row.outcome=="fled" then out.losses=out.losses+1
        else out.unknown=out.unknown+1 end
        if row.matchID and type(row.statement)=="string" then ids[row.matchID]=row.statement end
    end
    if out.wins+out.losses>0 then out.winRate=out.wins/(out.wins+out.losses) end
    -- Only locally linked, peer-confirmed, rating-bearing replay entries.
    -- No subtraction of snapshots across seasons or unrelated sync changes.
    if type(replay)=="table" and replay.scope=="PEER" and replay.client==history.client
        and type(evidence)=="table" and evidence.scope=="PEER" and evidence.client==history.client then
        local matched={}
        for _,record in ipairs(evidence.matched or {}) do
            local own=record.player1==history.character and record.statement1 or
                record.player2==history.character and record.statement2
            if own and ids[record.id]==own then matched[record.id]=true end
        end
        local seen={}
        for _,row in ipairs(replay.changes or {}) do
            if matched[row.id] and not seen[row.id] and type(row.weight)=="number" and row.weight>0 then
                local delta=row.winner==history.character and row.gain or row.loser==history.character and -row.loss
                if type(delta)=="number" then out.rating=(out.rating or 0)+delta;seen[row.id]=true end
            end
        end
    end
    return out
end
local function Build(read,write,client,identity,scope,privateFixture)
    scope=scope or "LOCAL"
    local D,loaded={},false
    local archiveValidator
    local function ValidateArchive(...)
        if not archiveValidator then archiveValidator=ns.TournamentRecovery.NewJournalValidator() end
        return archiveValidator(...)
    end
    -- One detached read-only validation memo per storage owner. Exact
    -- equality detects even in-place edits; no hash, TTL or reference-only
    -- trust. Transactions and explicit diagnostics always validate afresh.
    local readMemo
    function D.MarkLoaded() loaded=true;readMemo=nil end
    local function Pair(readOnly)
        if not loaded then readMemo=nil;return nil,nil,nil,"not_loaded" end
        local k=client();if not Client(k) then readMemo=nil;return nil,nil,nil,"unsupported_client" end
        local owner=identity();if not Guid(owner) then readMemo=nil;return nil,nil,nil,"identity_unavailable" end
        local a,c=read()
        local prepared=type(a)=="table" and a.version==VERSION and type(c)=="table" and c.version==VERSION
        local memo=readOnly and scope=="LOCAL" and readMemo
        if memo and memo.owner==owner and memo.client==k
            and ((memo.emptyA and a==nil) or (not memo.emptyA and SameEvidence(memo.account,a)))
            and ((memo.emptyC and c==nil) or (not memo.emptyC and SameEvidence(memo.character,c))) then
            return memo.account,memo.character,k,nil,prepared
        end
        readMemo=nil
        local okA,aa,whyA=pcall(Root,a,"account",nil,scope)
        local okC,cc,whyC=pcall(Root,c,"character",owner,scope,ValidateArchive)
        local function State(ok,clean,why,raw)
            if not ok then return "validation_exception" end
            if not clean then return why or "validation_rejected" end
            return raw==nil and "empty" or raw.version==VERSION and "valid_current" or "valid_legacy"
        end
        local accountState=State(okA,aa,whyA,a)
        local characterState=State(okC,cc,whyC,c)
        if not okA or not okC or not aa or not cc then
            return nil,nil,nil,"invalid_or_unsupported_storage",nil,accountState,characterState,"not_checked"
        end
        -- A legacy or empty root is staged, never overwritten until the
        -- canonical result can itself be reopened without further changes.
        if not prepared then
            local okAA,aa2=pcall(Root,aa,"account",nil,scope)
            local okCC,cc2=pcall(Root,cc,"character",owner,scope,ValidateArchive)
            if not okAA or not okCC or not aa2 or not cc2 or not SameEvidence(aa,aa2) or not SameEvidence(cc,cc2) then
                return nil,nil,nil,"migration_validation_failed",nil,
                    accountState,characterState,"roundtrip_failed"
            end
        end
        -- Noncanonical/legacy input is still readable when Root accepts it,
        -- but is never memoized as an exact match for another input.
        if readOnly and scope=="LOCAL" and (a==nil or SameEvidence(aa,a)) and (c==nil or SameEvidence(cc,c)) then
            readMemo={owner=owner,client=k,account=aa,character=cc,emptyA=a==nil,emptyC=c==nil}
        end
        return aa,cc,k,nil,prepared,accountState,characterState,prepared and "not_needed" or "roundtrip_pass"
    end
    local function CurrentPopulation(k)
        local s=ns.CompetitiveScope and ns.CompetitiveScope.GetCurrent()
        if s and s.client==k then return ns.CompetitiveScope.Key(s) end
    end
    local function ScopedEvidence(part,key)
        return key and part and part.peerPopulations and part.peerPopulations[key] or nil
    end
    local function N(root,k) return root.clients[k] and root.clients[k].probe or 0 end
    function D.Snapshot()
        local a,c,k,why,prepared,accountState,characterState,migration=Pair()
        -- Never expose names, owner GUIDs, raw roots or history contents.
        local evidence={account=accountState or "not_checked",character=characterState or "not_checked",
            migration=migration or "not_checked",history="not_checked"}
        if not a then return {scope=scope,state="unavailable",reason=why,rankEligible=false,validation=evidence} end
        local history=c.clients[k] and c.clients[k].localHistory
        evidence.history=LocalHistoryCount(history)==0 and "empty" or "present"
        return {scope=scope,state="ready",version=VERSION,prepared=prepared,client=k,accountProbe=N(a,k),characterProbe=N(c,k),rankEligible=false,validation=evidence}
    end
    function D.Probe()
        local a,c,k,why=Pair()
        if not a then return false,why end
        local x,y=N(a,k),N(c,k)
        if x>=MAX or y>=MAX then return false,"capacity" end
        a.clients[k]=a.clients[k] or {probe=0};c.clients[k]=c.clients[k] or {probe=0,runCounter=0}
        a.clients[k].probe=x+1;c.clients[k].probe=y+1
        -- Both roots validated first. No changes on rejection; replace only
        -- our two dedicated roots, never the existing preferences database.
        write(a,c)
        return true
    end
    function D.Prepare()
        local a,c,k,why,prepared=Pair()
        if not a then return false,why end
        if not prepared then write(a,c) end
        return true
    end
    -- Injected simulation stores only; no live adapter or new SavedVariables.
    function D.ReadTournamentJournal()
        if scope~="SIMULATED" then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        return TournamentJournal(k,c.owner,c.clients[k] and c.clients[k].tournamentJournal)
    end
    function D.CommitTournamentJournal(expected,candidate,action)
        if scope~="SIMULATED" then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local cp=c.clients[k] or {probe=0,runCounter=0}
        local old=TournamentJournal(k,c.owner,cp.tournamentJournal)
        if not old or old.revision~=expected then return nil,"stale_revision" end
        local clean=TournamentJournal(k,c.owner,candidate)
        if not clean or not ns.TournamentRecovery.Transition(old,clean,action) then return nil,"invalid_transition" end
        cp.tournamentJournal=clean;c.clients[k]=cp
        local checked=Root(c,"character",c.owner,scope,ValidateArchive)
        if not checked then return nil,"invalid_storage" end
        write(a,checked)
        return TournamentJournal(k,c.owner,checked.clients[k].tournamentJournal)
    end
    function D.ReadTournamentTestJournal()
        if scope~="LOCAL" or not (TOURNAMENT_TEST_ENABLED or privateFixture==true) then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local part=c.clients[k];local envelope=part and part.tournamentTestJournal
        return TournamentJournal(k,c.owner,envelope and envelope.journal,true,ValidateArchive)
    end
    function D.CommitTournamentTestJournal(expected,candidate,action)
        if scope~="LOCAL" or not (TOURNAMENT_TEST_ENABLED or privateFixture==true) then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local part=c.clients[k] or {probe=0,runCounter=0}
        local envelope=part.tournamentTestJournal
        local old=TournamentJournal(k,c.owner,envelope and envelope.journal,true,ValidateArchive)
        if not old or old.revision~=expected then return nil,"stale_revision" end
        local clean=TournamentJournal(k,c.owner,candidate,true,ValidateArchive)
        if not clean or not ns.TournamentRecovery.Transition(old,clean,action,true) then return nil,"invalid_transition" end
        part.tournamentTestJournal={scope="PRIVATE_TEST",version=1,journal=clean}
        c.clients[k]=part
        local checked=Root(c,"character",c.owner,scope,ValidateArchive)
        if not checked then return nil,"invalid_storage" end
        write(a,checked)
        return TournamentJournal(k,c.owner,checked.clients[k].tournamentTestJournal.journal,true,ValidateArchive)
    end
    -- Production history has no fallback to test evidence.
    function D.ReadTournamentLiveJournal()
        if scope~="LOCAL" or not TOURNAMENT_ENABLED then return nil,"disabled" end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local part=c.clients[k];local envelope=part and part.tournamentLiveJournal
        return TournamentJournal(k,c.owner,envelope and envelope.journal,true,ValidateArchive)
    end
    function D.CommitTournamentLiveJournal(expected,candidate,action)
        if scope~="LOCAL" or not TOURNAMENT_ENABLED then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local part=c.clients[k] or {probe=0,runCounter=0}
        local envelope=part.tournamentLiveJournal
        local old=TournamentJournal(k,c.owner,envelope and envelope.journal,true,ValidateArchive)
        if not old or old.revision~=expected then return nil,"stale_revision" end
        local clean=TournamentJournal(k,c.owner,candidate,true,ValidateArchive)
        if not clean or not ns.TournamentRecovery.Transition(old,clean,action,true) then return nil,"invalid_transition" end
        part.tournamentLiveJournal={scope="TOURNAMENT",version=1,journal=clean}
        c.clients[k]=part
        local checked=Root(c,"character",c.owner,scope,ValidateArchive)
        if not checked then return nil,"invalid_storage" end
        write(a,checked)
        return TournamentJournal(k,c.owner,checked.clients[k].tournamentLiveJournal.journal,true,ValidateArchive)
    end
    -- Local observations use the character root only. No shared ledger,
    -- rating, simulated record, or account competitive data is imported.
    function D.ReadLocalHistory()
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local cp=c.clients[k] or {probe=0,runCounter=0}
        local h=ns.PersonalHistory.OpenLocal(k,c.owner,cp.localHistory)
        if not h then return nil,"invalid_history" end
        return h.Snapshot()
    end
    -- Reuse the validated character owner
    -- and exact-root memo; no extra write, SavedVariables, event or rank gate.
    function D.ReadDuelProgression()
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local memo=readMemo
        local view=memo and memo.character==c and memo.progression or nil
        if not view then
            local cp=c.clients[k] or {}
            local h=ns.PersonalHistory.OpenLocal(k,c.owner,cp.localHistory)
            if not h then return nil,"invalid_history" end
            view=h.ReadDuelProgression(cp.levelOverflow,cp.legacyLevelCount or h.GetCount())
            if memo and memo.character==c then memo.progression=view end
        end
        local copy={};for key,value in pairs(view) do copy[key]=value end
        return copy
    end
    function D.ReadShowdownHistory()
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local part=c.clients[k] or {runCounter=0}
        return ShowdownArchive(part.showdownHistory,c.owner,part.runCounter)
    end
    function D.CommitShowdownHistory(series,owner)
        if scope~="LOCAL" or not LOCAL_RECORDING_ENABLED or type(series)~="table"
            or series.scope~="SHOWDOWN" or series.rankEligible~=false
            or (series.state~="complete" and series.state~="disputed") or type(series.peer)~="table"
            or type(series.rounds)~="table" or #series.rounds<1 or #series.rounds>5 then return false,"invalid_series" end
        local a,c,k,why=Pair();if not a then return false,why end
        if owner~=c.owner then return false,"wrong_character" end
        local part=c.clients[k];if not part then return false,"history_unavailable" end
        local first=series.rounds[1] and series.rounds[1].historyID
        if not ShowdownKey(first) then return false,"round_unlinked" end
        local archive=ShowdownArchive(part.showdownHistory,owner,part.runCounter)
        if not archive then return false,"invalid_series_archive" end
        for i,old in ipairs(archive) do
            if old.rounds[1].id==first then
                if old.token~=series.id or old.peer~=series.peer.guid then return false,"series_conflict" end
                if series.state=="complete" then return true,"already_saved" end
                -- A late conflicting acknowledgement revokes the completed
                -- summary. The underlying observed duels remain untouched.
                table.remove(archive,i);part.showdownHistory=archive;write(a,c);return true
            end
        end
        if series.state~="complete" then return true,"not_saved" end
        if #archive>=4096 then return false,"capacity" end
        local candidate={token=series.id,peer=series.peer.guid,bestOf=series.bestOf,rounds={}}
        for i,row in ipairs(series.rounds) do
            candidate.rounds[i]={id=row.historyID,outcome=row.outcome}
        end
        archive[#archive+1]=candidate
        local clean=ShowdownArchive(archive,owner,part.runCounter)
        if not clean then return false,"invalid_series" end
        local history=ns.PersonalHistory.OpenLocal(k,owner,part.localHistory)
        if not history then return false,"history_unavailable" end
        local wins,losses=0,0
        for _,round in ipairs(candidate.rounds) do
            local row=history.FindLocalRow(round.id)
            if not row or row.opponent~=candidate.peer or row.outcome~=round.outcome
                or row.rankReason~="practice_agreed" or row.duelMode~="practice" or row.matchID then
                return false,"round_evidence_unavailable"
            end
            if round.outcome=="won" then wins=wins+1 else losses=losses+1 end
        end
        if wins~=series.score or losses~=series.opponentScore then return false,"score_conflict" end
        part.showdownHistory=clean
        write(a,c);return true
    end
    function D.StartSession(reset)
        if scope~="LOCAL" or not LOCAL_RECORDING_ENABLED then return false,"disabled" end
        local a,c,k,why=Pair();if not a then return false,why end
        local cp=c.clients[k] or {probe=0,runCounter=0}
        if cp.sessionStartIndex~=nil and not reset then return true end
        cp.sessionStartIndex=LocalHistoryCount(cp.localHistory)
        c.clients[k]=cp
        local clean=Root(c,"character",c.owner,scope,ValidateArchive)
        if not clean then return false,"invalid_history" end
        write(a,clean);return true
    end
    function D.ReadSessionStats(asOf)
        if scope~="LOCAL" or not LOCAL_RECORDING_ENABLED then return {scope="LOCAL",state="disabled"} end
        local a,c,k=Pair(true)
        local cp=c and c.clients[k]
        if not cp or cp.sessionStartIndex==nil then return {scope="LOCAL",state="unavailable"} end
        local history=ns.PersonalHistory.OpenLocal(k,c.owner,cp.localHistory)
        if not history then return {scope="LOCAL",state="unavailable"} end
        local peer=P.PeerEpoch() and asOf and D.ReadPeerView(asOf)
        return SessionStats(history.Snapshot(),cp.sessionStartIndex,peer and peer.replay,peer and peer.evidence)
            or {scope="LOCAL",state="unavailable"}
    end
    function D.BeginLocalRun()
        if scope~="LOCAL" or not LOCAL_RECORDING_ENABLED then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local cp=c.clients[k] or {probe=0,runCounter=0}
        if cp.runCounter>=MAX then return nil,"capacity" end
        cp.runCounter=cp.runCounter+1;c.clients[k]=cp
        local clean=Root(c,"character",c.owner,scope,ValidateArchive)
        if not clean then return nil,"invalid_history" end
        write(a,clean);return "run-"..cp.runCounter
    end
    function D.ReadChallenges(asOf)
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local part=a.clients[k]
        return ns.Challenges.Model(part and part.challengeProgress,asOf,k,not LOCAL_RECORDING_ENABLED)
    end
    function D.RecordLocalObservation(run,r,agreement)
        if scope~="LOCAL" or not LOCAL_RECORDING_ENABLED then return false,"disabled" end
        if agreement~=nil and not P.PeerEpoch() then return false,"peer_disabled" end
        local a,c,k,why=Pair();if not a then return false,why end
        local cp=c.clients[k]
        if not cp or cp.runCounter==0 or run~="run-"..cp.runCounter then return false,"stale_run" end
        local h=ns.PersonalHistory.OpenLocal(k,c.owner,cp.localHistory)
        if not h then return false,"invalid_history" end
        local ok,reason=h.Observe(run,r,agreement)
        if not ok and reason=="capacity" and not agreement then
            -- Preserve all exact evidence. Reuse the normal result validator
            -- and store only qualifying overflow counts plus a replay cursor.
            -- Run counters advance on reload and cycle IDs increase per run.
            local x=cp.levelOverflow or {wins=0,losses=0}
            if x.run==cp.runCounter and r.id<=x.cycle then return false,"duplicate" end
            local one=ns.PersonalHistory.OpenLocal(k,c.owner,nil,1)
            if not one.Observe(run,r) then return false,reason end
            local outcome=one.ReadLocalRow(1).outcome
            if outcome=="won" then x.wins=x.wins+1
            -- losses is the immutable count of old 100 XP losses.
            elseif outcome=="lost" then x.defeats=(x.defeats or 0)+1
            elseif outcome=="they_fled" then x.retreatWins=(x.retreatWins or 0)+1
            else return false,reason end
            x.run,x.cycle=cp.runCounter,r.id
            cp.levelOverflow=x
            local clean=Root(c,"character",c.owner,scope,ValidateArchive)
            if not clean then return false,"invalid_history" end
            write(a,clean);return true,"xp_only"
        end
        if not ok then return false,reason end
        -- Freeze the old award boundary only on a successful new append.
        -- Never rewrite history or change an unlock on login.
        if cp.legacyLevelCount==nil then cp.legacyLevelCount=h.GetCount()-1 end
        cp.localHistory=h.SavePaged()
        local clean=Root(c,"character",c.owner,scope,ValidateArchive)
        if not clean then return false,"invalid_history" end
        -- Account progress follows only the newly accepted canonical row.
        -- No separate duel observer, simulated data or historical backfill.
        local row=h.ReadLocalRow(h.GetCount())
        local ap=a.clients[k] or {probe=0}
        local progress=row and ns.Challenges.Observe(ap.challengeProgress,row,c.owner,k)
        if progress then ap.challengeProgress=progress;a.clients[k]=ap end
        write(a,clean);return true
    end
    -- Single live owner obtains a detached node, then commits only its
    -- validated compact source. No derived rating is written to SavedVariables.
    function D.OpenPeerNode()
        if scope~="LOCAL" then return nil,"disabled" end
        local schedule,reason=P.CurrentPeerSchedule()
        if not schedule then return nil,reason end
        local epoch=schedule.epoch
        local a,c,k,why=Pair();if not a then return nil,why end
        local key=CurrentPopulation(k)
        if not key then return nil,"population_unavailable" end
        local raw=ScopedEvidence(a.clients[k],key)
        if raw and raw.epoch~=epoch then return nil,"schedule_mismatch" end
        if raw then return OpenPeerEvidence(k,raw,key) end
        return ns.LeaderboardSync.OpenSeasonPeer(k,epoch,nil,key)
    end
    function D.CommitPeerNode(node)
        if scope~="LOCAL" then return false,"disabled" end
        local schedule,reason=P.CurrentPeerSchedule()
        if not schedule then return false,reason end
        local epoch=schedule.epoch
        local a,c,k,why=Pair();if not a then return false,why end
        local key=CurrentPopulation(k)
        if not key or not node or node.GetScope()~="PEER" or node.GetSeasonEpoch()~=epoch or node.GetPopulation()~=key then return false,"context" end
        local ap=a.clients[k] or {probe=0}
        local existing=ScopedEvidence(ap,key)
        if existing and existing.epoch~=epoch then return false,"schedule_mismatch" end
        local proposed=node.Save()
        local raw=SavePeerEvidence(k,node,key)
        local reopened=raw and OpenPeerEvidence(k,raw,key)
        if not reopened then return false,"invalid_evidence" end
        -- Exact canonical evidence, including clocks, must survive the disk
        -- encoding. Counts and advertised hashes alone cannot establish this.
        if not SameEvidence(reopened.Save(),proposed) then return false,"evidence_roundtrip_mismatch" end
        if existing then
            local prior=OpenPeerEvidence(k,existing,key)
            if not prior or not prior.MergeSaved(proposed) or not SameEvidence(prior.Save(),proposed) then
                return false,"stale_or_incomplete_evidence"
            end
        end
        ap.peerPopulations=ap.peerPopulations or {};ap.peerPopulations[key]=raw;a.clients[k]=ap
        local clean=Root(a,"account",nil,scope)
        if not clean then return false,"invalid_evidence" end
        write(clean,c);return true
    end
    -- Explicit read-only integrity check. Reuse the canonical ledger,
    -- existing digest summary and rating replay; never request peer data here.
    function D.CheckPeerIntegrity(asOf)
        if scope~="LOCAL" then return "SKIP","Private fixture scope." end
        local schedule,reason=P.ActivePeerSchedule(asOf)
        if not schedule then return "SKIP","Competitive season not available." end
        local a,c,k,why=Pair(true)
        if not a then return "WARN","Competitive storage unavailable; evidence preserved." end
        local key=CurrentPopulation(k)
        if not key then return "SKIP","Competitive population unavailable." end
        local raw=ScopedEvidence(a.clients[k],key)
        if not raw then return "SKIP","No saved peer evidence for the current population." end
        if raw.epoch~=schedule.epoch then return "SKIP","Saved season differs; previous evidence preserved." end
        local node=OpenPeerEvidence(k,raw,key)
        if not node then return "WARN","Peer evidence cannot be reopened; original storage preserved." end
        local saved=node.Save()
        local ledger,clocks=node.ReadEvidence()
        local replay=node.ReplaySeasonPeer(schedule)
        if not replay or replay.scope~="PEER" or replay.client~=k or replay.population~=key
            or replay.knownMatched~=#ledger.matched then
            return "WARN","Canonical evidence or rating reconstruction inconsistent; no changes made."
        end
        local encoded=SavePeerEvidence(k,node,key)
        local reopened=encoded and OpenPeerEvidence(k,encoded,key)
        if not reopened or not SameEvidence(reopened.Save(),saved) then
            return "WARN","Evidence encoding round-trip differs; no changes made."
        end
        local summary=node.DeltaSummary()
        if not summary or not SameEvidence(summary,reopened.DeltaSummary()) then
            return "WARN","Canonical peer summary differs after encoding; no changes made."
        end
        local disputed=#ledger.disputed
        return disputed>0 and "WARN" or "PASS",
            #ledger.matched.." matched; "..disputed.." disputed; "..replay.missingTime.." missing clock; "..replay.timeDisputed..
            " clock disputes. Local reconstruction and existing peer summary verified; origin and completeness unknown. No cheating determination."
    end
    function D.ReadLocalCapacity()
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local ap,cp=a.clients[k] or {},c.clients[k] or {}
        local raw=ScopedEvidence(ap,CurrentPopulation(k))
        local n=PeerEvidenceCount(raw)
        local function Cap(used,limit)
            return {used=used,limit=limit,state=used>=limit and "full" or used>=limit*.9 and "near_capacity" or "available"}
        end
        return {scope="LOCAL",policy="preserve_exact_evidence",history=Cap(LocalHistoryCount(cp.localHistory),ns.PersonalHistory.GetCapacity()),
            ledger=Cap(n,ns.MatchLedger.GetCapacity()),peerEpoch=raw and raw.epoch}
    end
    function D.ReadPeerView(asOf)
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local schedule,reason=P.ActivePeerSchedule(asOf)
        if not schedule then return nil,reason end
        local a,c,k,why=Pair(true);if not a then return nil,why end
        local key=CurrentPopulation(k)
        if not key then return nil,"population_unavailable" end
        local raw=ScopedEvidence(a.clients[k],key)
        if not raw then return nil,"no_evidence",schedule end
        if raw.epoch~=schedule.epoch then return nil,"schedule_mismatch" end
        local node=OpenPeerEvidence(k,raw,key)
        if not node then return nil,"invalid_evidence" end
        local replay,err=node.ReplaySeasonPeer(schedule)
        if not replay then return nil,err end
        local cp=c.clients[k] or {}
        local history=ns.PersonalHistory.OpenLocal(k,c.owner,cp.localHistory)
        if not history then return nil,"invalid_history" end
        local personal=history.Snapshot()
        local identities={}
        -- Only locally observed metadata; relayed claims never invent names.
        for _,row in ipairs(personal.history) do
            if row.opponent and row.name then
                identities[row.opponent]={guid=row.opponent,name=row.name,fullName=row.fullName or row.name,
                    realm=row.realm,class=row.class,faction=row.faction}
            end
        end
        local me=ns.Group.ReadCompetitiveIdentity and ns.Group.ReadCompetitiveIdentity("player")
        if me and me.guid==c.owner then identities[c.owner]=me end
        local view=BuildCompetitiveView(k,c.owner,personal,replay,asOf,identities,"PEER")
        local evidence,clocks=node.ReadEvidence()
        return {view=view,replay=replay,epoch=raw.epoch,population=key,identities=identities,evidence=evidence,
            clocks=clocks}
    end
    -- Private fixture transaction: reopen from validated data every time;
    -- write only canonical record sources after successful edit. No live path.
    local function Records(a,c,k)
        local ap=a.clients[k] or {probe=0}
        local cp=c.clients[k] or {probe=0,runCounter=0}
        local ledger=OpenLedger(k,ap.ledger)
        if not ledger then return end
        local history=ns.PersonalHistory.OpenSimulated(k,c.owner,ledger,cp.history)
        if not history then return end
        return ledger,history,ap,cp
    end
    function D.ReadRecords()
        if scope~="SIMULATED" then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local l,h,_,cp=Records(a,c,k);if not l then return nil,"invalid_records" end
        return {scope=scope,ledger=l.Snapshot(),history=h.Snapshot(),runCounter=cp.runCounter}
    end
    function D.UpdateRecords(newRun,edit)
        if scope~="SIMULATED" then return false,"disabled" end
        local a,c,k,why=Pair();if not a then return false,why end
        local l,h,ap,cp=Records(a,c,k);if not l then return false,"invalid_records" end
        if newRun then
            if cp.runCounter>=MAX then return false,"capacity" end
            cp.runCounter=cp.runCounter+1
        end
        local run=cp.runCounter>0 and "run-"..cp.runCounter or nil
        local ok,accept=pcall(edit,l,h,run)
        if not ok or accept~=true then return false,"edit_rejected" end
        ap.ledger=SaveLedger(l,ap.ledger);cp.history=h.Save();a.clients[k]=ap;c.clients[k]=cp
        local aa,cc=Root(a,"account",nil,scope),Root(c,"character",c.owner,scope,ValidateArchive)
        if not aa or not cc then return false,"invalid_records" end
        write(aa,cc);return true,run
    end
    -- Same canonical transaction for local fixtures and received logical pages.
    local function UpdateSeason(epoch,edit)
        if scope~="SIMULATED" then return false,"disabled" end
        local rules=ns.SeasonRules
        if not rules.Schedule(epoch,epoch) then return false,"invalid_schedule" end
        local a,c,k,why=Pair();if not a then return false,why end
        local ap=a.clients[k] or {probe=0}
        if ap.season and ap.season.epoch~=epoch then return false,"schedule_mismatch" end
        local ledger=ap.ledger or assert(ns.MatchLedger.OpenSimulated(k)).Save()
        local season=ap.season or {version=1,rule=rules.BALANCED_ID,epoch=epoch,clocks={}}
        local node=SeasonNode(k,ledger,season);if not node then return false,"invalid_season" end
        local ok,status=edit(node);if not ok then return false,status end
        if ap.season and status=="unchanged" then return true,status end
        local saved=node.Save()
        if ledger.version==2 then
            ap.ledger=assert(OpenLedger(k,saved.ledger)).SaveCompact()
        else ap.ledger=saved.ledger end
        ap.season={version=1,rule=season.rule,epoch=epoch,clocks=saved.clocks};a.clients[k]=ap
        local aa,cc=Root(a,"account",nil,scope),Root(c,"character",c.owner,scope,ValidateArchive)
        if not aa or not cc then return false,"invalid_records" end
        write(aa,cc);return true,status
    end
    function D.UpdateSeasonEvidence(epoch,record,t1,t2)
        return UpdateSeason(epoch,function(node) return node.Observe(record,t1,t2) end)
    end
    -- Only an explicitly compatible simulated source page. This is not a
    -- transport receiver and cannot authenticate the injected sender.
    function D.ImportSeasonPage(epoch,context,page,sender,expected,token)
        if scope~="SIMULATED" then return false,"disabled" end
        return UpdateSeason(epoch,function(node)
            local k=client()
            local descriptor=ns.CompetitiveIntegrity.SeasonDescriptor(k,epoch)
            if not descriptor or context~=descriptor then return false,"season_context" end
            return node.Receive(page,sender,expected,token)
        end)
    end
    -- Explicit, lossless conversion of the one account evidence store.
    -- Old builds cannot open compact evidence. No automatic migration.
    function D.CompactEvidence()
        if scope~="SIMULATED" then return false,"disabled" end
        local a,c,k,why=Pair();if not a then return false,why end
        local ap=a.clients[k]
        if not ap or not ap.ledger then return false,"no_ledger" end
        if ap.ledger.version==2 then return true,"unchanged" end
        local ledger=OpenLedger(k,ap.ledger);if not ledger then return false,"invalid_ledger" end
        ap.ledger=ledger.SaveCompact()
        local aa,cc=Root(a,"account",nil,scope),Root(c,"character",c.owner,scope,ValidateArchive)
        if not aa or not cc then return false,"invalid_records" end
        write(aa,cc);return true,"compacted"
    end
    function D.ObserveIdentity(v)
        if scope~="SIMULATED" then return false,"disabled" end
        local a,c,k,why=Pair();if not a then return false,why end
        local clean=Identity(k,v);if not clean then return false,"invalid_identity" end
        local ap=a.clients[k]
        if not ap or not ap.ledger or not KnownPlayers(OpenLedger(k,ap.ledger))[clean.guid] then return false,"not_observed" end
        ap.identities=ap.identities or {}
        local old=ap.identities[clean.guid]
        if old then
            if clean.observedAt<old.observedAt then return false,"stale_identity" end
            if clean.observedAt==old.observedAt then
                for field,value in pairs(clean) do if old[field]~=value then return false,"identity_conflict" end end
                for field,value in pairs(old) do if clean[field]~=value then return false,"identity_conflict" end end
                return true,"unchanged"
            end
        end
        ap.identities[clean.guid]=clean
        local aa,cc=Root(a,"account",nil,scope),Root(c,"character",c.owner,scope,ValidateArchive)
        if not aa or not cc then return false,"invalid_records" end
        write(aa,cc);return true,"observed"
    end
    function D.ReadCapacity()
        if scope~="SIMULATED" then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local ap,cp=a.clients[k] or {},c.clients[k] or {}
        local n=0
        for _ in pairs(ap.ledger and ap.ledger.entries or {}) do n=n+1 end
        local h=cp.history and #cp.history.observations or 0
        local function Capacity(used,limit)
            return {used=used,limit=limit,remaining=limit-used,state=used>=limit and "full" or used>=limit*0.9 and "near_capacity" or "available"}
        end
        return {scope="SIMULATED",client=k,rankEligible=false,policy="preserve_evidence",
            ledger=Capacity(n,ns.MatchLedger.GetCapacity()),history=Capacity(h,ns.PersonalHistory.GetCapacity()),
            ledgerEncoding=ap.ledger and ap.ledger.version==2 and "compact" or "expanded"}
    end
    function D.ReadSeasonArchive(asOf)
        if scope~="SIMULATED" then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local ap=a.clients[k];if not ap or not ap.season then return nil,"no_archive" end
        local node=SeasonNode(k,ap.ledger,ap.season);if not node then return nil,"invalid_season" end
        local result,err=node.ReplaySeasonSimulated({epoch=ap.season.epoch,asOf=asOf})
        if not result then return nil,err end
        result.character=c.owner;return result
    end
    -- Build one private read snapshot per refresh. Derived queries reuse it;
    -- no duplicate persisted ratings or cache across storage transactions.
    function D.OpenCompetitiveView(asOf)
        if scope~="SIMULATED" then return nil,"disabled" end
        local a,c,k,why=Pair();if not a then return nil,why end
        local l,h,ap=Records(a,c,k);if not l then return nil,"invalid_records" end
        local replay
        if ap.season then
            local node=SeasonNode(k,ap.ledger,ap.season);if not node then return nil,"invalid_season" end
            replay,why=node.ReplaySeasonSimulated({epoch=ap.season.epoch,asOf=asOf})
            if not replay then return nil,why end
        end
        return BuildCompetitiveView(k,c.owner,h.Snapshot(),replay,asOf,ap.identities or {})
    end
    return D
end
-- Read model uses authoritative replay changes, not a second rating formula.
-- Private: called only with validated snapshots from the storage owner.
local function CopyView(v)
    if type(v)~="table" then return v end
    local out={};for k,x in pairs(v) do out[k]=CopyView(x) end;return out
end
local function Stat()
    return {wins=0,losses=0,games=0,practiceWins=0,practiceLosses=0,
        currentStreak=0,bestStreak=0,worstStreak=0,opponents={},progression={}}
end
local function TallyCompetitive(s,peer,won,row,rating)
    local o=s.opponents[peer] or {wins=0,losses=0,practiceWins=0,practiceLosses=0}
    s.opponents[peer]=o
    if row.weight>0 then
        local field=won and "wins" or "losses"
        s[field]=s[field]+1;o[field]=o[field]+1;s.games=s.games+1
        s.currentStreak=won and math.max(0,s.currentStreak)+1 or math.min(0,s.currentStreak)-1
        s.bestStreak=math.max(s.bestStreak,s.currentStreak)
        s.worstStreak=math.max(s.worstStreak,-s.currentStreak)
        s.progression[#s.progression+1]={id=row.id,time=row.time,rating=rating,season=row.season,
            delta=won and row.gain or -row.loss}
    else
        local field=won and "practiceWins" or "practiceLosses"
        s[field]=s[field]+1;o[field]=o[field]+1
    end
end
local function FinishStat(s)
    if s.games>0 then s.winRate=s.wins/s.games end
    for _,o in pairs(s.opponents) do
        if o.wins+o.losses>0 then o.winRate=o.wins/(o.wins+o.losses) end
    end
end
BuildCompetitiveView=function(client,me,personal,replay,asOf,identities,viewScope)
    viewScope=viewScope or "SIMULATED"
    local D,bySeason,byPlayer,boards={},{},{},{}
    local current=replay and replay.season
    if not Count(asOf) or asOf==0 then
        -- Replay permits UTC through 2100, beyond the run-counter bound.
        if type(asOf)~="number" or asOf<1 or asOf>4102444800 or asOf~=math.floor(asOf) then return nil,"invalid_time" end
    end
    local function Stats(id,season)
        local rows=bySeason[season] or {};bySeason[season]=rows
        local s=rows[id]
        if not s then
            s=Stat();rows[id]=s
            local all=byPlayer[id] or {};byPlayer[id]=all;all[season]=s
        end
        return s
    end
    if replay then
        for _,row in ipairs(replay.changes) do
            TallyCompetitive(Stats(row.winner,row.season),row.loser,true,row,row.winnerAfter)
            TallyCompetitive(Stats(row.loser,row.season),row.winner,false,row,row.loserAfter)
        end
        for _,seasons in pairs(byPlayer) do for _,s in pairs(seasons) do FinishStat(s) end end
    end
    local function Players(season)
        if not replay then return nil end
        if season==current then return replay.players end
        local h=replay.history[season];return h and h.players
    end
    local function ValidSeason(season)
        return current and type(season)=="number" and season>=1 and season<=current and season==math.floor(season)
    end
    local function Board(season)
        if boards[season] then return boards[season] end
        local rows={}
        for id,p in pairs(Players(season) or {}) do
            if p.rank and not p.rank.provisional and p.credit>0 then
                rows[#rows+1]={id=id,rating=p.rating,rank=CopyView(p.rank),games=p.games,wins=p.wins,
                    losses=p.losses,winRate=p.games>0 and p.wins/p.games or nil,
                    peakRating=p.peakRating,credit=p.credit}
            end
        end
        table.sort(rows,function(a,b) if a.rating~=b.rating then return a.rating>b.rating end;return a.id<b.id end)
        local positions={}
        for i,row in ipairs(rows) do row.position=i;positions[row.id]=i end
        for _,row in ipairs(rows) do row.identity=CopyView(identities[row.id]) end
        boards[season]={rows=rows,positions=positions,sorts={rating=rows}}
        return boards[season]
    end
    function D.Status()
        return {scope=viewScope,client=client,character=me,season=current,asOf=asOf,
            state=replay and "ready" or "no_archive",rankEligible=false,completeness="unknown",
            evidence=replay and {matched=replay.matched,rated=replay.rated,practice=replay.restricted,
                disputed=replay.disputed,missingTime=replay.missingTime,timeDisputed=replay.timeDisputed} or nil}
    end
    function D.Personal() return CopyView(personal) end
    -- Latest local identity observation is not historical class/faction proof.
    -- Private personal history never appears in competitive profiles.
    local function Profile(id,season,summaryOnly)
        if not Guid(id) then return nil,"identity" end
        if season==nil then season=current end
        if not ValidSeason(season) then return nil,"no_season" end
        if not byPlayer[id] then return nil,"not_observed" end
        local p=(Players(season) or {})[id]
        local s=byPlayer[id][season]
        local out={scope=viewScope,client=client,id=id,season=season,rankEligible=false,completeness="unknown",
            state=p and p.credit>0 and "observed" or "inactive",stats={},seasons={},
            identity=CopyView(identities[id])}
        for k,v in pairs(s or Stat()) do
            if not summaryOnly or (k~="opponents" and k~="progression") then out.stats[k]=CopyView(v) end
        end
        if p and p.credit>0 then
            out.rating=p.rating;out.peakRating=p.peakRating;out.rank=CopyView(p.rank);out.peakRank=CopyView(p.peakRank)
            out.credit=p.credit;out.rivalCount=p.rivalCount
            out.position=Board(season).positions[id]
        end
        for n=1,current do
            local prior=(Players(n) or {})[id]
            if prior and prior.credit>0 then
                out.seasons[#out.seasons+1]={season=n,rating=prior.rating,peakRating=prior.peakRating,
                    rank=CopyView(prior.rank),games=prior.games,wins=prior.wins,losses=prior.losses}
            end
        end
        return out
    end
    function D.Profile(id,season) return Profile(id,season,false) end
    function D.ProfileSummary(id,season) return Profile(id,season,true) end
    function D.Progression(id,season,offset,limit)
        season=season or current;offset=offset or 0;limit=limit or 25
        if not ValidSeason(season) or not Guid(id) or not Count(offset) or not Count(limit) or limit<1 or limit>100 then
            return nil,"invalid_query"
        end
        local stats=byPlayer[id] and byPlayer[id][season]
        local rows=stats and stats.progression or {}
        local out={scope=viewScope,client=client,rankEligible=false,completeness="unknown",total=#rows,offset=offset,rows={}}
        for i=offset+1,math.min(offset+limit,#rows) do out.rows[#out.rows+1]=CopyView(rows[i]) end
        return out
    end
    function D.Leaderboard(season,offset,limit,query,sort)
        season=season or current;offset=offset or 0;limit=limit or 25;query=query or "";sort=sort or "rating"
        if not ValidSeason(season) then return nil,"no_season" end
        if not Count(offset) or not Count(limit) or limit<1 or limit>100 or type(query)~="string" or #query>128
            or query:find("%c") or (sort~="rating" and sort~="wins" and sort~="winRate" and sort~="games") then return nil,"invalid_query" end
        local board=Board(season)
        local ordered=board.sorts[sort]
        if not ordered then
            ordered={};for i,row in ipairs(board.rows) do ordered[i]=row end
            table.sort(ordered,function(a,b)
                if a[sort]~=b[sort] then return a[sort]>b[sort] end
                return a.position<b.position
            end)
            board.sorts[sort]=ordered
        end
        query=query:lower()
        local out={scope=viewScope,client=client,season=season,rankEligible=false,completeness="unknown",
            total=0,knownRanked=#board.rows,offset=offset,rows={}}
        -- This view owns immutable board rows for one evidence snapshot.
        -- Empty queries need only a slice; retain one filtered ordering per
        -- season for scrolling. A fresh view cannot inherit stale matches.
        local matches=ordered
        if query=="" then
            board.search=nil
        else
            local cached=board.search
            if cached and cached.query==query and cached.ordered==ordered then
                matches=cached.rows
            else
                matches={}
                for _,row in ipairs(ordered) do
                    local v=row.identity
                    if row.id:lower():find(query,1,true) or (v and
                        (v.name:lower():find(query,1,true) or v.fullName:lower():find(query,1,true)
                         or (v.realm and v.realm:lower():find(query,1,true)))) then
                        matches[#matches+1]=row
                    end
                end
                board.search={query=query,ordered=ordered,rows=matches}
            end
        end
        out.total=#matches
        for i=offset+1,math.min(offset+limit,#matches) do
            out.rows[#out.rows+1]=CopyView(matches[i])
        end
        return out
    end
    return D
end
-- Injected private roots only. No production adapter.
function P.NewSimulated(read,write,client,identity)
    return Build(read,write,client,identity,"SIMULATED")
end
-- Injected roots for private-test journal QA; never exposes the real roots.
function P.NewPrivateTournamentFixture(read,write,client,identity)
    return Build(read,write,client,identity,"LOCAL",true)
end
local live=Build(function() return _G.DuelsReimaginedCompetitiveDB,_G.DuelsReimaginedCharacterDB end,
    function(a,c) _G.DuelsReimaginedCompetitiveDB=a;_G.DuelsReimaginedCharacterDB=c end,
    function() return ns.Client.Kind() end,
    function()
        local id=ns.Group and ns.Group.ReadPlayerIdentity("player")
        return id and id.guid
    end)
P.MarkLoaded=live.MarkLoaded
P.GetSnapshot=live.Snapshot
P.RunPersistenceProbe=live.Probe
P.PrepareSchema=live.Prepare
P.ReadLocalHistory=live.ReadLocalHistory
P.ReadDuelProgression=live.ReadDuelProgression
P.ReadShowdownHistory=live.ReadShowdownHistory
P.CommitShowdownHistory=live.CommitShowdownHistory
P.ReadChallenges=live.ReadChallenges
P.ReadTournamentTestJournal=live.ReadTournamentTestJournal
P.CommitTournamentTestJournal=live.CommitTournamentTestJournal
P.ReadTournamentLiveJournal=live.ReadTournamentLiveJournal
P.CommitTournamentLiveJournal=live.CommitTournamentLiveJournal
P.BeginLocalRun=live.BeginLocalRun
P.RecordLocalObservation=live.RecordLocalObservation
P.OpenPeerNode=live.OpenPeerNode
P.CommitPeerNode=live.CommitPeerNode
P.ReadLocalCapacity=live.ReadLocalCapacity
P.CheckPeerIntegrity=live.CheckPeerIntegrity
P.ReadPeerView=live.ReadPeerView
local ownerRecovery="not_attempted"
function P.GetOwnerRecoveryState()return ownerRecovery end
-- A reused character name can load a deleted character's saved file.
-- Validate against its ORIGINAL GUID; archive the exact root, never rebind it.
-- Unknown or noncanonical data remains untouched. Keep the existing format/cap.
local function RecoveryRoot(old)
    if type(old)~="table" or not Guid(old.owner) or type(old.clients)~="table" then
        return false,"unverified_original"
    end
    local ok,clean=pcall(Root,old,"character",old.owner,"LOCAL")
    if not ok or not clean or not SameEvidence(old,clean) then return false,"unverified_original" end
    local populated=false
    for _,part in pairs(old.clients)do
        if part.localHistory or part.showdownHistory or part.tournamentTestJournal or part.tournamentLiveJournal then populated=true end
    end
    return true,populated and "records_archived" or "empty_root_archived"
end
local function ArchiveCharacter(old,backup)
    if backup==nil then return old end
    local roots={}
    if RecoveryRoot(backup) then
        roots[1]=backup
    elseif type(backup)=="table" and backup.version==1 and type(backup.roots)=="table" then
        for k in pairs(backup)do if k~="version" and k~="roots" then return nil end end
        local n=#backup.roots
        if n<2 or n>8 then return nil end
        local count=0
        for k,v in pairs(backup.roots)do
            if not Count(k) or k<1 or k>n or not RecoveryRoot(v) then return nil end
            count=count+1
        end
        if count~=n then return nil end
        for i=1,n do roots[i]=backup.roots[i] end
    else return nil end
    -- Exact duplicates are already preserved. Never evict an older archive.
    for _,root in ipairs(roots)do if SameEvidence(root,old) then return backup end end
    if #roots>=8 then return nil end
    roots[#roots+1]=old
    return {version=1,roots=roots}
end
local function RecoverCharacter()
    local snapshot=live.Snapshot()
    if not snapshot.validation or snapshot.validation.character~="owner_mismatch" then return false end
    if snapshot.validation.account~="valid_current" and snapshot.validation.account~="valid_legacy"
        and snapshot.validation.account~="empty" then ownerRecovery="account_blocked";return false end
    local old=_G.DuelsReimaginedCharacterDB
    local valid,why=RecoveryRoot(old)
    if not valid then ownerRecovery=why;return false end
    local archive=ArchiveCharacter(old,_G.DuelsReimaginedCharacterRecovery)
    if not archive then ownerRecovery="backup_present";return false end
    _G.DuelsReimaginedCharacterRecovery=archive
    _G.DuelsReimaginedCharacterDB=nil
    ownerRecovery=why
    return true
end
function P.StartSession(reset)
    local ok,why=live.StartSession(reset)
    if ok or why~="invalid_or_unsupported_storage" then return ok,why end
    local account,original,backup=_G.DuelsReimaginedCompetitiveDB,_G.DuelsReimaginedCharacterDB,_G.DuelsReimaginedCharacterRecovery
    if not RecoverCharacter() then return ok,why end
    local called,recovered,reason=pcall(live.StartSession,reset)
    if not called or not recovered then
        _G.DuelsReimaginedCompetitiveDB=account
        _G.DuelsReimaginedCharacterDB=original
        _G.DuelsReimaginedCharacterRecovery=backup
        ownerRecovery="initialization_failed"
        if not called then error(recovered,0) end
        return recovered,reason
    end
    return recovered,reason
end
P.ReadSessionStats=live.ReadSessionStats
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
