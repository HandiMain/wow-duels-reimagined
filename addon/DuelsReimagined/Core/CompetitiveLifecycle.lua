local _,ns=...
-- One lifecycle owner for local recording, separately gated peer exchange and QA.
-- The live adapter never enters the simulation stores or awards authority
-- to a peer claim.
local P={}
ns.CompetitiveLifecycle=P
local Store=ns.CompetitiveStorage
local initialized,run,lastSeen,seq=false,nil,0,0
local match,known,node,catchup,responder,replyActive,syncDeadline
local integrityReview
local timerArmed,generation=false,0
local subscriptions=0
local status="disabled"
-- Preference is captured once per observed challenge; never retroactively
-- convert a completed loss, or change the mode of an accepted duel.
local intent,lastRematchMode,lastRematchID,lastRequestedMode
local lastRankPresentation
local lastSettlement
local publishUnlock=false
-- Reuse the existing bounded result timer. A received exact echo is an
-- acknowledgment, not a second result or proof of a player's identity.
local RESULT_TIMEOUT,RESULT_RETRY,RESULT_ATTEMPTS,RESULT_GRACE=12,2,3,.75
-- Exact frozen agreement, not the character's preferred challenge mode.
function P.GetRankedCountdownCycle()
    if match and match.phase=="accepted" and match.candidate then return match.cycle end
end
-- Presentation reads only the currently completed cycle. A candidate is not
-- a rating, and a delayed settlement for another cycle cannot label this one.
function P.GetResultRating(id)
    if id==nil or id~=lastRematchID then return end
    if lastRematchMode=="unranked" then return "unranked" end
    local r=lastRankPresentation
    if r and r.cycle==id and r.placement then return "placement" end
    if r and r.cycle==id and r.delta~=nil then return "confirmed",r.delta,r.rating end
    if match and match.cycle==id and match.phase=="settling" then
        return "pending",nil,nil,match.deadline
    end
    return "unconfirmed"
end
function P.GetRematchMode(id)
    if id==lastRematchID then return lastRematchMode end
end
function P.GetLastRequestedMode(id)
    if id==lastRematchID then return lastRequestedMode end
end
local function PreferredMode()
    return ns.Settings and ns.Settings.Get("practiceDuels")==true and "P" or "R"
end
function P.GetPreferredMode() return PreferredMode()=="P" and "Unranked" or "Ranked" end
-- Native outgoing invitations never qualify, even with Ranked selected.
-- Incoming invitations still require the initiator's R offer and both results.
local function ChallengeMode(c)
    if c.direction=="outgoing" then return c.rankedWidget==true and "R" or "P" end
    -- An incoming mode is unknown until a validated offer is received.
    if c.direction=="incoming" then return nil end
    return "P"
end
function P.IsResultPending(matchID)
    return type(matchID)=="string" and match~=nil and match.phase=="settling"
        and match.matchID==matchID and status=="pending"
end
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Plain(v) end
end
local function Now()
    local n=Read(GetTime)
    if type(n)=="number" and n>=0 and n<math.huge then return n end
end
local function EpochNow()
    local n=Read(GetServerTime)
    if type(n)=="number" and n>=1 and n<=4102444800 and n==math.floor(n) then return n end
end
local function Guid(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil
end
local function InCombat()
    if type(InCombatLockdown)~="function" then return false end
    local ok,v=pcall(InCombatLockdown)
    return not ok or (v~=nil and Plain(v)==nil) or v==true
end
local function Note(reason)
    if ns.Diagnostics and ns.Diagnostics.Record then
        ns.Diagnostics.Record("Competitive lifecycle",reason)
    end
end
local function Refresh()
    -- The existing competitive view refresh invalidates the HUD. The
    -- independent result banner only needs an exact-cycle label refresh.
    if lastRematchID and ns.DuelResult and ns.DuelResult.Refresh then
        local ok=pcall(ns.DuelResult.Refresh)
        if not ok then Note("Duel result refresh failed") end
    end
    if ns.CompetitiveUI and ns.CompetitiveUI.Refresh then
        local ok=pcall(ns.CompetitiveUI.RequestRefresh or ns.CompetitiveUI.Refresh)
        if not ok then Note("Competitive view refresh failed") end
    end
    if ns.AchievementUI and ns.AchievementUI.Refresh then
        local ok=pcall(ns.AchievementUI.Refresh)
        if not ok then Note("Achievement view refresh failed") end
    end
end
local function PopulationKey()
    local scope=ns.CompetitiveScope
    return scope and scope.Key(scope.GetCurrent())
end
function P.CanCommunicate()
    if not initialized or ns.Settings.Get("competitiveConsent")~=true or not Store.CurrentPeerSchedule() then return false end
    local key=PopulationKey()
    return key~=nil and (not node or node.GetPopulation()==key) and (not match or match.population==key)
end
local function Available()
    return P.CanCommunicate() and ns.Communication.IsAvailable()
end
function P.GetChallengeMode()
    return intent and (intent.mode=="R" and "Ranked" or intent.mode=="P" and "Unranked") or nil
end
function P.GetDuelMode()
    if not intent then return end
    if intent.reason=="candidate" then return "Ranked candidate" end
    if intent.cycle or intent.mode=="P" or intent.practice then return "Unranked" end
    return "Awaiting agreement"
end
function P.GetSnapshot()
    return {scope="LOCAL",state=status,rankEligible=false,
        localRecording=initialized and Store.LocalRecordingEnabled(),
        peerEnabled=P.CanCommunicate(),peerState=match and match.phase,
        syncState=catchup and catchup.GetStatus().state,completeness="unknown",
        integrityReview=P.CanCommunicate() and integrityReview and node and integrityReview.Snapshot(node.GetEvidenceRevision(),Now()) or nil,
        preferredMode=P.GetPreferredMode(),duelMode=P.GetDuelMode(),
        duelReason=intent and intent.reason,requestedMode=P.GetChallengeMode(),
        lastRequestedMode=lastRequestedMode,lastCountdownMode=lastRematchMode=="ranked" and "Ranked candidate" or lastRematchMode=="unranked" and "Unranked" or nil,
        lastSettlementSeconds=lastSettlement and lastSettlement.seconds,lastSettlementPath=lastSettlement and lastSettlement.path}
end
function P.GetDiagnosticResources()
    return {pending=(match and 1 or 0)+(catchup and 1 or 0)+(replyActive and 1 or 0),
        subscriptions=subscriptions,timers=timerArmed and 1 or 0}
end
local function EnsureRun()
    if run then return run end
    local why
    run,why=Store.BeginLocalRun()
    if not run then Note("Local run unavailable: "..tostring(why)) end
    return run
end
-- The local history owner supplies the same stable identity to a completed
-- automatic review. Never allocate a separate review run or match by time.
function P.ReviewHistoryIdentity(result)
    if not initialized or not Store.LocalRecordingEnabled() or type(result)~="table"
        or result.scope~="LOCAL" or result.client~=ns.Client.Kind()
        or result.duelMode=="tournament" or result.kind~="standard" and result.kind~="unclassified"
        or result.reason=="death_duel_excluded" or type(result.id)~="number"
        or result.id<1 or result.id>2147483647 or result.id%1~=0 then return end
    local snapshot=ns.DuelDetection.GetSnapshot()
    if not snapshot or snapshot.scope~="LOCAL" or snapshot.state~="idle"
        or not snapshot.last or snapshot.last.id~=result.id then return end
    local me=ns.Group.ReadCompetitiveIdentity("player")
    if not me or not Guid(me.guid) then return end
    local id=EnsureRun()
    if id then return id..":"..result.id,me.guid end
end
local function Prefix()
    if not EnsureRun() or seq>=999999 then return nil end
    seq=seq+1
    return "r"..(run:match("^run%-(%d+)$") or "0").."-"..seq
end
local function CancelSync()
    if catchup then catchup.Cancel() end
    if responder then responder.Cancel() end
    catchup,responder,replyActive,syncDeadline=nil,nil,nil,nil
end
local function RecordCall(method,...)
    local n=ns.Notifications
    if not n or type(n[method])~="function" then return nil end
    local ok,value=pcall(n[method],...)
    if not ok then Note("Personal record notification unavailable");return nil end
    return value
end
local function FlushRecord(x,settled)
    if not x or not x.recordNotice then return end
    local notice=x.recordNotice;x.recordNotice=nil
    RecordCall("EmitRecordNotice",notice,settled==true)
end
local function ResetPeer()
    FlushRecord(match,false)
    match,known,node=nil,nil,nil
    integrityReview=nil
    CancelSync()
    generation=generation+1;timerArmed=false
end
local function AbortExchange()
    -- Revoking consent cancels transport immediately. Preserve the frozen
    -- candidate as local evidence, not as permission to keep sending.
    local frozen=match and match.phase=="accepted" and match or nil
    local pending=status=="pending"
    ResetPeer();match=frozen
    if pending then status="unconfirmed";Refresh() end
end
local function RefreshCommittedRating()
    local r=lastRankPresentation
    if not r or r.cycle~=lastRematchID then return end
    r.delta,r.rating,r.placement=nil,nil,nil
    -- The same authoritative replay that builds Hall/history. Never derive
    -- a delta by comparing current standings or applying another formula.
    local schedule=Read(Store.CurrentPeerSchedule)
    local replay=schedule and node and Read(node.ReplaySeasonPeer,schedule)
    if not replay then return end
    for _,row in ipairs(replay.changes or {}) do
        if row.id==r.matchID and row.season==replay.season then
            local delta,rating
            if row.winner==r.me and row.loser==r.peer then delta,rating=row.gain,row.winnerAfter
            elseif row.loser==r.me and row.winner==r.peer and type(row.loss)=="number" then delta,rating=-row.loss,row.loserAfter end
            if type(delta)=="number" and delta==math.floor(delta) and type(rating)=="number" and rating==math.floor(rating) then
                r.placement=(row.winner==r.me and row.winnerRankAfter=="Unranked")
                    or (row.loser==r.me and row.loserRankAfter=="Unranked")
                if not r.placement then r.delta,r.rating=delta,rating end
            end
            return
        end
    end
end
local function CommitNode()
    local ok,why=Store.CommitPeerNode(node)
    if not ok then
        Note("Peer evidence commit refused: "..tostring(why))
        node=nil;integrityReview=nil;CancelSync()
        return false
    end
    RefreshCommittedRating()
    Refresh()
    return true
end
local function EnsureNode()
    if node then return node end
    local why
    node,why=Store.OpenPeerNode()
    if not node then Note("Peer store unavailable: "..tostring(why))
    else integrityReview=ns.CompetitiveIntegrity.NewReview(ns.Client.Kind(),"ranked",node.GetPopulation()..":"..tostring(node.GetSeasonEpoch()),"PEER") end
    return node
end
local Tick
local function Arm()
    if timerArmed or not C_Timer or type(C_Timer.After)~="function" then return end
    if (not match or (match.phase=="accepted" or match.phase=="ready")) and not catchup and not replyActive then return end
    local g=generation
    timerArmed=true
    C_Timer.After(.5,function()
        if g~=generation then return end
        timerArmed=false
        local ok=pcall(Tick)
        if not ok then Note("A scheduled competitive callback failed");ResetPeer();return end
        Arm()
    end)
end
local function ValidPeer(sender,peer)
    return peer and ns.OpponentDiscovery.NormalizeSender(sender)==peer.key
end
local function Send(tag,body,peer)
    if not Available() or not peer or not peer.route then return false end
    return ns.Communication.Send(tag,body,"WHISPER",peer.route)==true
end
local function Capacity()
    local c=Store.ReadLocalCapacity()
    if not c then return false,"Competitive storage unavailable" end
    if c.peerEpoch and c.peerEpoch~=Store.PeerEpoch() then return false,"Ranked history belongs to another calendar" end
    if c.history.state=="full" or c.ledger.state=="full" then return false,"Competitive storage full" end
    return true
end
-- The competitive offer carries only eligibility. Display levels never authorize Ranked.
-- The competitive fingerprint versions the R/U (eligible), L and X states.
function P.ReadDuelProgression()
    local v=Store.ReadDuelProgression and Store.ReadDuelProgression()
    if type(v)=="table" and v.scope=="LOCAL" and v.state=="ready" and v.policy==1
        and type(v.meetsUnlockLevel)=="boolean" then return v end
end
local function LevelGate()
    local v=P.ReadDuelProgression()
    if not v then return false,"Duel Level unavailable","X" end
    if not v.meetsUnlockLevel then return false,"Ranked unlocks at Duel Level 3","L" end
    return true
end
local function LocalRankReady()
    if ns.TournamentSession and ns.TournamentSession.IsActive() then return false,"Tournament session active" end
    if not P.CanCommunicate() then return false,"Ranked exchange unavailable" end
    if ns.ShowdownSession and ns.ShowdownSession.IsEngaged() then return false,"Showdown active"end
    if InCombat() or not Available() then return false,"Communication unavailable" end
    if match and match.phase=="settling" then return false,"Previous result pending" end
    local epoch=Store.PeerEpoch()
    local stamp=EpochNow()
    local fp=ns.CompetitiveManifest and ns.CompetitiveManifest.fingerprint
    if not epoch or not stamp or stamp<epoch or type(fp)~="string" or #fp~=64 then
        return false,"Competitive season unavailable"
    end
    local eligible,why,flag=LevelGate()
    if not eligible then return false,why,epoch,fp,flag end
    local capacity,reason=Capacity()
    if not capacity then return false,reason,epoch,fp,"X" end
    return true,nil,epoch,fp
end
function P.GetRankOffer()
    local ok,_,epoch,fp,flag=LocalRankReady()
    if not ok and not flag then return nil end
    local code=ns.CompetitiveScope.Code(PopulationKey(),ns.Client.Kind())
    if code then return (flag or (PreferredMode()=="R" and "R" or "U")).."|"..epoch.."|"..fp.."|"..code end
end
function P.RankedAvailability(guid)
    if not Guid(guid) then return false,"Select a player",false end
    local me=ns.Group.ReadPlayerIdentity("player")
    if not me or me.guid==guid then return false,"Select another player",false end
    local ok,why,epoch,fp=LocalRankReady()
    if not ok then return false,why,false end
    return P.EvaluateRankOffer(ns.OpponentDiscovery.GetSnapshot(),guid,epoch,fp,ns.CompetitiveScope.Code(PopulationKey(),ns.Client.Kind()))
end
-- A matching R or U advertises eligibility; its first field is advice only.
function P.EvaluateRankOffer(d,guid,epoch,fp,code)
    if not d or not d.opponent or d.opponent.guid~=guid or d.state=="checking" then
        return false,"Checking opponent",false
    end
    if d.state~="compatible" then
        return false,d.state=="incompatible" and "Incompatible addon" or "Addon not confirmed",false
    end
    local suffix="|"..epoch.."|"..fp..(code and "|"..code or "")
    if d.rankOffer=="L"..suffix then return false,"Opponent needs Duel Level 3",false end
    if d.rankOffer=="X"..suffix then return false,"Opponent progression unavailable",false end
    if d.rankOffer=="U"..suffix then return true,"Opponent prefers Unranked",true end
    if d.rankOffer~="R"..suffix then return false,"Ranked compatibility not confirmed",false end
    return true,"Ranked available",true
end
local TryAgreement
local function StartChallenge(s)
    if ns.TournamentSession and ns.TournamentSession.IsActive() then return end
    local c=s.challenge
    if c and (c.duelMode=="tournament" or c.duelMode=="showdown") then return end
    if not c or not c.opponent or not Guid(c.opponent.guid) then return end
    if match and match.challengeAt==c.time and match.peer.guid==c.opponent.guid and (c.direction=="incoming" or match.mode==(intent and intent.mode)) then return end
    ResetPeer()
    -- Only a ready character can take part in the ranked handshake.
    -- The detector still owns the ordinary invitation and local observation.
    if not LocalRankReady() then return end
    if not EnsureNode() then if intent then intent.reason="storage_unavailable" end;return end
    if not (c.direction=="outgoing" and (c.kind=="standard" or c.kind=="unclassified")
        or c.direction=="incoming" and c.kind=="standard") then return end
    local me=ns.Group.ReadPlayerIdentity("player")
    local now,epoch,prefix=Now(),EpochNow(),Prefix()
    local population=PopulationKey()
    local populationPrefix=ns.CompetitiveScope.TokenPrefix(population,ns.Client.Kind())
    if not populationPrefix or not prefix then return end
    prefix=populationPrefix..prefix
    local key=ns.OpponentDiscovery.NormalizeSender(c.opponent.display)
    if not me or not Guid(me.guid) or me.guid==c.opponent.guid or not now or not epoch
        or epoch<Store.PeerEpoch() or not prefix or not key then return end
    match={phase="challenge",challengeAt=c.time,deadline=now+8,me=me.guid,
        peer={guid=c.opponent.guid,key=key},direction=c.direction,kind=c.kind,
        prefix=prefix,population=population,helloAt=now,hellos=0,mode=intent and intent.mode}
    status="checking";TryAgreement(match,now);Arm()
end
local function UpdateAgreement(x)
    if not x.agreement then return end
    local snap=x.agreement.Snapshot()
    local changed=false
    if intent and x.direction=="incoming" and snap.requestedMode and intent.mode~=snap.requestedMode then
        intent.mode=snap.requestedMode;changed=true
    end
    if snap.state=="agreed" and x.phase=="challenge" then
        x.phase="ready";status="ready";changed=true
    end
    if changed and ns.DuelHUD and ns.DuelHUD.Refresh then ns.DuelHUD.Refresh() end
end
TryAgreement=function(x,now)
    local d=ns.OpponentDiscovery.GetSnapshot()
    if d.state~="compatible" or not d.opponent or d.opponent.guid~=x.peer.guid
        or d.opponent.key~=x.peer.key or not d.expiresAt or d.expiresAt<=now then return end
    if not x.eligible then
        local ok,_,epoch,fp=LocalRankReady()
        local code=ns.CompetitiveScope.Code(x.population,ns.Client.Kind())
        if not ok or not code or not P.EvaluateRankOffer(d,x.peer.guid,epoch,fp,code) then return end
        x.eligible=true
    end
    x.peer.route=d.opponent.route
    local desc=ns.CompetitiveIntegrity.ScopedSeasonDescriptor(ns.Client.Kind(),Store.PeerEpoch(),x.population)
    if not desc then return end
    if now>=x.helloAt and x.hellos<4 then
        Send("A1","V|"..desc.."|D1",x.peer)
        x.hellos=x.hellos+1;x.helloAt=now+1.5
    end
    if not x.compatible or x.agreement then UpdateAgreement(x);return end
    local agreement=ns.PeerAgreement.NewPeer(ns.Client.Kind(),x.prefix,Now,Available,
        function(body) return Send("A1",body,x.peer) end,x.population)
    if not agreement.Begin({state="challenge",me=x.me,peer=x.peer.guid,direction=x.direction,kind=x.kind,time=x.challengeAt},
        {state=d.state,protocol=d.protocol,guid=d.opponent.guid,key=d.opponent.key,expiresAt=d.expiresAt},true,x.mode) then
        x.phase="unranked";return
    end
    x.agreement=agreement
    if x.offer then agreement.Receive(x.offer,x.peer.key);x.offer=nil end
    UpdateAgreement(x)
end
local function Freeze(s)
    local x=match
    if not x or (x.phase~="challenge" and x.phase~="ready") or not s.active or x.cycle then return end
    local a=s.active
    if a.duelMode=="tournament" then match=nil;status="tournament";return end
    if a.duelMode=="showdown" then match=nil;status="showdown";return end
    x.cycle=a.id
    if (x.direction=="outgoing" and not a.rankedWidget and x.mode=="R")
        or not x.agreement or not a.opponent or a.opponent.guid~=x.peer.guid then
        match=nil;status="unranked";return
    end
    -- The incoming peer must have observed an ordinary challenge. No
    -- late handshake can upgrade an already accepted duel.
    x.agreement.Freeze(a.opponent.guid,a.kind=="standard" or a.kind=="unclassified")
    local candidate=x.agreement.Snapshot()
    if candidate.practice then
        if intent then intent.practice=true;intent.reason="practice_agreed" end
        match=nil;status="practice";return
    end
    if not candidate.candidate or not ns.CompetitiveScope.SessionMatches(x.population,ns.Client.Kind(),candidate.session) then
        if intent then intent.reason="not_agreed" end
        match=nil;status="unranked";return
    end
    -- Recheck the local owner and any newer peer refusal before freezing.
    -- An agreement survives ordinary discovery expiry during native acceptance.
    local d=ns.OpponentDiscovery.GetSnapshot()
    local owner=ns.Group.ReadPlayerIdentity("player")
    if not x.eligible or not x.compatible or not owner or owner.guid~=x.me or not LevelGate()
        or not Capacity() or (d.state=="compatible" and d.opponent and d.opponent.guid==x.peer.guid
        and not P.EvaluateRankOffer(d,x.peer.guid,Store.PeerEpoch(),ns.CompetitiveManifest.fingerprint,
            ns.CompetitiveScope.Code(x.population,ns.Client.Kind()))) then
        match=nil;status="unranked";return
    end
    x.rankFrozen=true
    x.candidate=candidate
    x.collector=ns.ResultConfirmation.NewPeer(ns.Client.Kind(),candidate.session,x.me,x.peer.guid)
    x.phase="accepted";status="candidate"
    if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_candidate") end
    if intent then intent.reason="candidate" end
end
local function ReceiveResult(body,sender)
    local x=match
    local peer=x and x.peer or known
    if not ValidPeer(sender,peer) or type(body)~="string" then return end
    local stamp=body:match("|(%d+)$")
    local t=tonumber(stamp);local now=EpochNow()
    if not t or not now or stamp~=tostring(t) or t<1 or math.abs(now-t)>60 then return end
    if x then
        -- An exact echo from the frozen peer acknowledges receipt of our
        -- full local statement, including session, cycle, outcome and clock.
        -- Never feed an echo to the collector as an opponent observation.
        if x.phase=="settling" and body==x.body then
            x.ackAt=x.ackAt or Now()
            return
        end
        if x.collector and x.collector.Receive(body,x.peer.guid) then
            x.peerTime=t;x.peerBody=body
        end
        return
    end
    -- Only the last directly settled session, within its bounded receive
    -- window. No arbitrary relayed R1 claims or work during another duel.
    local at=Now()
    if not peer.settledRecord or not at or at>=peer.expires or at>=peer.resultUntil
        or not Available() or InCombat() or ns.DuelDetection.GetSnapshot().state~="idle" then return end
    local me=ns.Group.ReadPlayerIdentity("player")
    if not me or me.guid~=peer.settledLocal then return end
    local record=peer.settledRecord
    local localBody=record.player1==me.guid and record.statement1 or record.statement2
    if body==localBody then return end -- delayed acknowledgment, not a new claim
    local alternative,reason=ns.ResultConfirmation.ReviewLatePeerStatement(record,body,peer.guid)
    -- If an acknowledgment was lost, answer an exact retransmission only
    -- inside the original settlement window, with the original send budget.
    -- No new timer and never echo an acknowledgment back.
    if reason=="duplicate" and peer.echoUntil and at<peer.echoUntil
        and (peer.echoAttempts or 0)<RESULT_ATTEMPTS and at>=(peer.nextEcho or 0) then
        peer.echoAttempts=(peer.echoAttempts or 0)+1;peer.nextEcho=at+RESULT_RETRY
        Send("R1",body,peer)
    end
    if not alternative then
        if reason=="incompatible_claim" and not peer.lateReviewNoted then
            peer.lateReviewNoted=true
            Note("Late incompatible result claim requires durable evidence review")
        end
        return
    end
    local epoch=Store.PeerEpoch()
    if not epoch or alternative.time1<epoch or alternative.time2<epoch or not EnsureNode() then return end
    local ok,why=node.Observe(alternative,alternative.time1,alternative.time2)
    if not ok then Note("Late result evidence refused: "..tostring(why));return end
    if why=="merged" and CommitNode() then P.StartSync() end
end
local function StartSync()
    local now=Now()
    if not Available() or InCombat() or not now or not known or now>=known.expires
        or match or ns.DuelDetection.GetSnapshot().state~="idle" or not EnsureNode() then return false,"not_ready" end
    if catchup then return false,"busy" end
    local prefix=Prefix()
    if not prefix then return false,"prefix" end
    catchup=ns.SyncProtocol.NewCatchupPeer(ns.Client.Kind(),node,prefix,known.guid,"delta")
    if not catchup then return false,"sync_unavailable" end
    responder=responder or ns.SyncProtocol.NewResponder(ns.Client.Kind(),node)
    syncDeadline=now+300
    Arm();return true
end
P.StartSync=StartSync
-- Independent pre-dispatch expectation; no identity or storage mutation.
function P.GetEventExpectation(r)
    return initialized and Store.LocalRecordingEnabled() and r.duelMode~="tournament"
        and (r.kind=="standard" or r.kind=="unclassified") and r.reason~="death_duel_excluded" or false
end
local function AuditHistory(id,phase)
    local a=ns.EventAudit;if a then pcall(a.Mark,id,"history",phase)end
end
local function FinalizeObservation(r)
    if not r or r.id<=lastSeen then return end
    lastSeen=r.id
    local choice=intent;intent=nil
    lastRematchMode,lastRematchID,lastRequestedMode=nil,nil,nil
    lastRankPresentation=nil
    local showdown=r.duelMode=="showdown"
    -- A frozen tournament cycle never enters ordinary history or rank settlement.
    if r.duelMode=="tournament" then
        if not (match and match.phase=="settling" and match.cycle~=r.id) then match=nil;status="tournament" end
        Refresh();return
    end
    if r.kind~="standard" and r.kind~="unclassified" or r.reason=="death_duel_excluded" then return end
    local stamp=EpochNow()
    r.observedAt=stamp
    local x=match
    local earlier=x and x.phase=="settling" and x.cycle~=r.id
    local candidate=x and x.rankFrozen and x.cycle==r.id and x.candidate or nil
    if showdown then
        -- Record only the ordinary local observation as unranked practice if
        -- recording is separately enabled. Series claims never enter rating.
        r.duelMode="practice";r.rankReason="practice_agreed";candidate=nil
    elseif choice and choice.cycle==r.id and (choice.mode=="P" or choice.practice) then
        r.duelMode="practice";r.rankReason=choice.reason=="native_unranked" and "native_unranked"
            or choice.practice and "practice_agreed" or choice.reason=="practice_selected" and "practice_selected" or "not_agreed"
        candidate=nil
    elseif not candidate then
        r.rankReason=choice and choice.cycle==r.id and choice.reason~="candidate" and choice.reason or "not_agreed"
    end
    if r.outcome=="unknown" then
        local observed={world_transition=true,conflicting_result=true,result_not_observed=true,finish_not_observed=true}
        r.endReason=observed[r.reason] and r.reason or "not_observed"
    end
    if not showdown then
        lastRematchID=r.id;lastRematchMode=candidate and "ranked" or "unranked"
        if choice and choice.cycle==r.id then
            lastRequestedMode=choice.mode=="R" and "Ranked" or choice.mode=="P" and "Unranked" or nil
        end
    end
    local body
    if candidate and stamp and Store.ActivePeerSchedule(stamp) then
        body=ns.ResultConfirmation.MakePeerStatement({scope="PEER",client=ns.Client.Kind(),
            me=x.me,peer=x.peer.guid,cycle=r.id,agreement=candidate},r)
        if body and #body>237 then body=nil end
    end
    if candidate and not body then
        r.rankReason=r.endType=="retreat" and "retreat" or r.outcome=="unknown" and "unknown_result" or "confirmation_unavailable"
    end
    -- If another duel completes before settlement, emit the earlier local
    -- improvements now; do not attach a late rating popup to the wrong duel.
    if earlier then FlushRecord(x,false) end
    local baseline
    if (r.kind=="standard" or r.kind=="unclassified") and (r.outcome=="won" or r.outcome=="lost") then
        baseline=RecordCall("CaptureRecordBaseline")
    end
    AuditHistory(r.id,"attempted")
    local id=EnsureRun()
    local ok,why
    local prior=id and Read(P.ReadDuelProgression)
    if id then ok,why=Store.RecordLocalObservation(id,r,body and candidate or nil) end
    if ok and why~="xp_only" then
        AuditHistory(r.id,"completed")
        if ns.PlayerDuelTooltip then ns.PlayerDuelTooltip.InvalidateHistory()end
    end
    if not ok then
        Note("Local observation refused: "..tostring(why or "run_unavailable"))
        if not earlier then status="local_record_failed";match=nil end;return
    end
    -- Reuse the combat-safe, throttled discovery update only at a possible
    -- level boundary. Ranked still unlocks exactly once at the original gate.
    if prior and (not prior.meetsUnlockLevel or prior.levelXP and prior.nextLevelXP
        and prior.levelXP+125>=prior.nextLevelXP) then
        local updated=Read(P.ReadDuelProgression)
        local unlocked=updated and not prior.meetsUnlockLevel and updated.meetsUnlockLevel
        if unlocked then RecordCall("RankedUnlocked") end
        if updated and (unlocked or updated.level~=prior.level) then
            publishUnlock=true
            P.PublishUnlock()
        end
    end
    if why=="xp_only" then
        if not earlier then match=nil;status="xp_only" end
        Refresh()
        return
    end
    local notice
    if baseline then
        notice=RecordCall("PrepareRecordNotice",baseline,RecordCall("CaptureRecordBaseline"),r.outcome)
    end
    if body and Available() and x.collector.Receive(body,x.me) then
        local now=Now()
        if now then
            x.localTime=stamp;x.body=body
            local a,b=x.me,x.peer.guid;if b<a then a,b=b,a end
            x.matchID=ns.Client.Kind().."|"..a.."|"..b.."|"..candidate.session
            x.phase="settling";x.settlementStarted=now;x.deadline=now+RESULT_TIMEOUT;x.nextResult=now;x.sends=0
            x.nextEcho=now;x.echoAttempts=0
            known={guid=x.peer.guid,key=x.peer.key,route=x.peer.route,expires=now+600}
            x.recordNotice=notice;notice=nil
            status="pending";Arm()
        else match=nil;status="unranked" end
    elseif not earlier then
        match=nil;status=body and "unconfirmed" or r.duelMode=="practice" and "practice_recorded" or "local_recorded"
    end
    if notice then RecordCall("EmitRecordNotice",notice,false) end
    Refresh()
end
local function Settle(x,early)
    x.collector.Close()
    local evidence=x.collector.Snapshot()
    match=nil
    if not x.rankFrozen or not evidence.record or not x.localTime or not x.peerTime
        or not EnsureNode() then if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_missing_evidence") end;status="unconfirmed";FlushRecord(x,false);Refresh();return end
    local t1,t2=x.localTime,x.peerTime
    if evidence.record.player1~=x.me then t1,t2=t2,t1 end
    if t1<Store.PeerEpoch() or t2<Store.PeerEpoch() then if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_epoch_mismatch") end;status="unconfirmed";FlushRecord(x,false);Refresh();return end
    local ok,why=node.Observe(evidence.record,t1,t2)
    if not ok then if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_observation_refused") end;status="unconfirmed";Note("Peer observation refused: "..tostring(why));FlushRecord(x,false);Refresh();return end
    if x.cycle==lastRematchID then
        lastRankPresentation={cycle=x.cycle,matchID=x.matchID,me=x.me,peer=x.peer.guid}
    end
    if CommitNode() then
        status="peer_evidence_saved"
        local finished=Now()
        if finished and x.settlementStarted and finished>=x.settlementStarted then
            lastSettlement={seconds=finished-x.settlementStarted,path=early and "acknowledged" or "timeout"}
        end
        if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_saved") end
        -- Keep only this direct pair in memory for the existing R1 freshness
        -- window. Any accepted alternative uses the same durable ledger.
        local at=Now()
        if known and at and known.guid==x.peer.guid then
            known.settledRecord=evidence.record;known.settledLocal=x.me
            known.resultUntil=math.min(known.expires,at+60)
            if early then
                known.echoUntil=x.deadline;known.echoAttempts=x.echoAttempts;known.nextEcho=x.nextEcho
            end
        end
        FlushRecord(x,true)
        StartSync()
    else if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_store_failed") end;status="unconfirmed";FlushRecord(x,false);Refresh() end
end
-- A successful API send alone is not delivery. Early completion needs
-- complementary validated statements, the peer's exact acknowledgment of
-- ours, and an accepted send of our acknowledgment of theirs. Keep a short
-- grace for any conflicting claim already in flight; otherwise retain the
-- full timeout and the existing post-settlement evidence review.
local function TickSettlement(x,now)
    if now>=x.deadline then Settle(x,false);return end
    if now>=x.nextResult and x.sends<RESULT_ATTEMPTS then
        Send("R1",x.body,x.peer);x.sends=x.sends+1;x.nextResult=now+RESULT_RETRY
    end
    if not x.peerTime or not x.peerBody or x.collector.Snapshot().state~="matched" then return end
    if now>=(x.nextEcho or 0) and (x.echoAttempts or 0)<RESULT_ATTEMPTS and not (x.ackAt and x.echoSentAt) then
        x.echoAttempts=(x.echoAttempts or 0)+1;x.nextEcho=now+RESULT_RETRY
        if Send("R1",x.peerBody,x.peer) then x.echoSentAt=x.echoSentAt or now end
    end
    if x.ackAt and x.echoSentAt and now>=math.max(x.ackAt,x.echoSentAt)+RESULT_GRACE then
        Settle(x,true)
    end
end
Tick=function()
    local now=Now()
    if not now or not P.CanCommunicate() then AbortExchange();return end
    if match then
        local x=match
        if not Available() then
            AbortExchange()
            if x.phase=="challenge" or x.phase=="ready" then status="unranked" end
        elseif x.phase=="challenge" then
            if now>=x.deadline then
                if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer","rank_agreement_timeout") end
                match=nil;status="unranked"
                if ns.DuelHUD and ns.DuelHUD.Refresh then ns.DuelHUD.Refresh() end
            else
                TryAgreement(x,now)
            end
        elseif x.phase=="unranked" then
            match=nil;status="unranked"
        elseif x.phase=="settling" then
            TickSettlement(x,now)
        end
    end
    -- No persistent polling during an accepted duel. It resumes only on
    -- terminal evidence or an explicit bounded sync session.
    if match and (match.phase=="accepted" or match.phase=="ready") then return end
    if (catchup or replyActive) and (InCombat() or not Available() or
        not known or now>=known.expires or (syncDeadline and now>=syncDeadline)) then CancelSync();return end
    local sent=false
    if replyActive and responder then
        local body,peer=responder.Next(now)
        if body then
            sent=true
            if peer~=known.guid or not Send("S1",body,known) then responder.Cancel();replyActive=nil end
        elseif peer~="paced" then replyActive=nil end
    end
    if catchup and not sent then
        local body,why=catchup.Poll(now)
        if body then
            if not Send("S1",body,known) then CancelSync() end
        elseif catchup.GetStatus().state~="working" then catchup=nil end
    end
    if not catchup and not replyActive then syncDeadline=nil end
end
local function OnAgreement(body,_,sender)
    local x=match
    if not P.CanCommunicate() or not x or x.phase~="challenge" or not ValidPeer(sender,x.peer) then return end
    if body:sub(1,2)=="V|" then
        local expected=ns.CompetitiveIntegrity.ScopedSeasonDescriptor(ns.Client.Kind(),Store.PeerEpoch(),x.population)
        local first=not x.compatible
        x.compatible=expected~=nil and body:sub(3)==expected.."|D1"
        if not x.compatible then x.agreement=nil;x.offer=nil
            if intent and x.direction=="incoming" then intent.mode=nil end
        else
            local now=Now()
            if now and now<x.deadline then
                -- The initial V may precede the peer's native request event.
                -- Echo compatibility once, before sending the actual offer.
                if first then x.helloAt=now end
                TryAgreement(x,now)
            end
        end
    elseif x.agreement then x.agreement.Receive(body,x.peer.key);UpdateAgreement(x)
    elseif body:sub(1,2)=="O|" and not x.offer then x.offer=body end
end
local function OnSync(body,_,sender)
    local now=Now()
    if not Available() or InCombat() or match or not now or not known or now>=known.expires
        or ns.DuelDetection.GetSnapshot().state~="idle"
        or not ValidPeer(sender,known) or not EnsureNode() then return end
    if body:sub(1,2)=="Q|" then
        responder=responder or ns.SyncProtocol.NewResponder(ns.Client.Kind(),node)
        if responder and responder.Begin(body,known.guid,known.guid,now) then
            replyActive=true;syncDeadline=syncDeadline or now+300;Arm()
        end
    elseif body:sub(1,2)=="R|" and catchup then
        local revision=node.GetEvidenceRevision()
        local ok=catchup.Receive(body,known.guid,now)
        if ok and node.GetEvidenceRevision()~=revision and not CommitNode() then return end
        if ok and integrityReview and node and catchup then
            local receipt=catchup.GetStatus()
            if receipt.comparedRevision==node.GetEvidenceRevision() then integrityReview.Observe(receipt,now) end
        end
    end
end
function P.PublishUnlock()
    if not publishUnlock or InCombat() or not P.CanCommunicate()
        or ns.DuelDetection.GetSnapshot().state~="idle" then return end
    publishUnlock=false
    if ns.OpponentDiscovery and ns.OpponentDiscovery.PublishOffer then
        pcall(ns.OpponentDiscovery.PublishOffer)
    end
end
function P.PreferenceChanged()
    if not P.CanCommunicate() then AbortExchange() end
end
function P.Initialize()
    if initialized or not Store.LocalRecordingEnabled() then return end
    initialized=true;status="local_ready"
    -- Initial character entry resets the boundary; /reload restores it.
    local sessionLogin=CreateFrame("Frame")
    sessionLogin:RegisterEvent("PLAYER_ENTERING_WORLD")
    sessionLogin:SetScript("OnEvent",function(self,_,initial,reloading)
        self:UnregisterAllEvents()
        Store.StartSession(Plain(initial)==true and Plain(reloading)~=true)
        Refresh()
    end)
    local before=ns.DuelDetection.GetSnapshot()
    lastSeen=before.last and before.last.id or 0
    ns.DuelDetection.Subscribe(function(s)
        if s.scope~="LOCAL" then return end
        local marked=s.challenge or s.active
        if marked and marked.duelMode=="showdown" then
            intent=nil
            if not (match and match.phase=="settling") then match=nil;status="showdown"end
            return
        end
        if marked and marked.duelMode=="tournament" then
            intent=nil
            if not (match and match.phase=="settling") then match=nil;status="tournament" end
            return
        end
        if s.state=="challenge" and s.challenge then
            local c=s.challenge
            if not intent or intent.time~=c.time or intent.direction~=c.direction
                or intent.key~=(c.opponent and c.opponent.key) or intent.widget~=c.rankedWidget or intent.widgetChallenge~=c.widgetChallenge then
                intent={time=c.time,direction=c.direction,key=c.opponent and c.opponent.key,widget=c.rankedWidget,widgetChallenge=c.widgetChallenge,
                    mode=ChallengeMode(c),reason="not_agreed"}
                if c.direction=="outgoing" and not c.widgetChallenge then
                    intent.reason="native_unranked"
                elseif c.direction=="outgoing" and not c.rankedWidget then
                    intent.reason="practice_selected"
                end
            end
            -- A new challenge must not silently replace an earlier settling
            -- match. Keep its bounded confirmation; the new duel is local.
            if P.CanCommunicate() and not (match and match.phase=="settling") then StartChallenge(s) end
        elseif s.state=="accepted" and s.active then
            if not intent then intent={mode="P",reason="not_agreed"} end
            if not intent.cycle then intent.cycle=s.active.id end
            if P.CanCommunicate() then Freeze(s) end
        elseif s.state=="idle" then
            if s.last and s.last.id>lastSeen then FinalizeObservation(s.last)
            else
                intent=nil
                if match and (match.phase=="challenge" or match.phase=="ready") then match=nil;status="unranked" end
            end
        end
    end)
    subscriptions=1
    if Store.PeerEpoch() then
        ns.Communication.Subscribe("A1",OnAgreement)
        ns.Communication.Subscribe("R1",function(body,_,sender) if P.CanCommunicate() then ReceiveResult(body,sender) end end)
        ns.Communication.Subscribe("S1",OnSync)
        subscriptions=4
        local frame=CreateFrame("Frame")
        frame:RegisterEvent("PLAYER_ENTERING_WORLD")
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:SetScript("OnEvent",function(_,event)
            if event=="PLAYER_ENTERING_WORLD" then
                local pending=status=="pending";ResetPeer()
                -- Detector owns the terminal world-transition observation.
                -- Its callback clears intent, regardless of event ordering.
                if pending then status="unconfirmed";Refresh() end
            elseif event=="PLAYER_REGEN_ENABLED" then P.PublishUnlock()
            else CancelSync() end
        end)
    end
end

