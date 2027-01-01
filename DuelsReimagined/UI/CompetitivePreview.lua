local _,ns=...
-- Read-only view of validated character-local history and peer evidence.
local P={}
ns.CompetitivePreview=P
-- Compatibility for existing callers; the player build has no simulation session.
function P.TestEnabled() return false end
function P.IsActive() return false end
-- This read-only source never opens a simulated store or invents a season,
-- rating, participant or match. Personal observations stay character-local.
function P.Local()
    local client=ns.Client.Kind()
    local storage=ns.CompetitiveStorage
    local snapshot,why=storage.ReadLocalHistory()
    local level=snapshot and storage.ReadDuelProgression and storage.ReadDuelProgression()
    local me=ns.Group.ReadPlayerIdentity("player")
    local asOf
    if type(GetServerTime)=="function" then
        local ok,t=pcall(GetServerTime)
        if ok and (not issecretvalue or not issecretvalue(t)) and type(t)=="number"
            and t>=1 and t<=4102444800 and t==math.floor(t) then asOf=t end
    end
    local view={}
    function view.ProfileSummary() return nil end
    function view.Profile() return nil end
    function view.Leaderboard() return {rows={},total=0} end
    function view.Progression() return {rows={},total=0} end
    local peer,peerReason,emptySeason
    if snapshot and asOf then
        if storage.ReadPlayerPeerView then peer,peerReason,emptySeason=storage.ReadPlayerPeerView(asOf)
        else peer,peerReason,emptySeason=storage.ReadPeerView(asOf) end
    end
    if peer and peer.view then view=peer.view else peer=nil end
    local matched,disputed,changes={},{},{}
    if peer then
        for _,record in ipairs(peer.evidence.matched) do matched[record.id]=record end
        for _,record in ipairs(peer.evidence.disputed) do disputed[record.id]=true end
        for _,change in ipairs(peer.replay.changes) do changes[change.id]=change end
    end
    local matches,reveal={},nil
    if snapshot then
        for i=#snapshot.history,1,-1 do
            local row=snapshot.history[i]
            local identity=row.name and {name=row.name,fullName=row.fullName or row.name,
                realm=row.realm,class=row.class,faction=row.faction} or nil
            local category,confirmed,before,after,delta="Unranked",false
            local placement,rankChanged,matchSeason=false,false,nil
            if row.matchID then
                local record=matched[row.matchID]
                local own=record and me and (record.player1==me.guid and record.statement1 or
                    record.player2==me.guid and record.statement2)
                local change=changes[row.matchID]
                local clocks=peer and peer.clocks[row.matchID]
                if disputed[row.matchID] or (record and own~=row.statement) or (clocks and clocks[2]) then
                    category="Disputed"
                elseif record and me and own and own==row.statement and change then
                    category=change.weight>0 and "Ranked" or "Rating capped"
                    confirmed=true
                    matchSeason=change.season
                    local event
                    placement,before,after,event=storage.DisplayChange(change,me.guid,reveal~=nil or change.season~=peer.replay.season)
                    rankChanged=event~=nil
                    if not reveal and event and event.season==peer.replay.season
                        and (event.kind=="placement" or event.kind=="promotion") then reveal=event end
                    if before and after then delta=after-before end
                elseif ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.IsResultPending and ns.CompetitiveLifecycle.IsResultPending(row.matchID) then
                    category="Pending"
                else category="Unconfirmed" end
            end
            matches[#matches+1]={id=row.id,identity=identity,peer=row.opponent,opponentClass=row.class,
                category=category,placement=placement,rankChanged=rankChanged,kind=row.kind,observedKind=row.observedKind,outcome=row.outcome,duration=row.duration,confirmed=confirmed,
                milestoneID=rankChanged and row.matchID or nil,
                before=before,after=after,delta=delta,time=row.time,season=matchSeason,rankReason=row.rankReason,endReason=row.endReason}
        end
    end
    local capacity=storage.ReadLocalCapacity()
    -- Achievements need rank names and outcomes, never the underlying estimates.
    local awards
    if peer and me then
        awards={scope=peer.replay.scope,client=client,season=peer.replay.season,changes={},history={}}
        for _,r in ipairs(peer.replay.changes) do
            if r.winner==me.guid or r.loser==me.guid then
                awards.changes[#awards.changes+1]={id=r.id,time=r.time,weight=r.weight,winner=r.winner,loser=r.loser,
                    winnerRankBefore=r.winnerRankBefore,loserRankBefore=r.loserRankBefore,
                    winnerRankAfter=r.winnerRankAfter,loserRankAfter=r.loserRankAfter}
            end
        end
        for n,archive in pairs(peer.replay.history or {}) do
            local player=archive.players[me.guid]
            if player and player.peakRank then awards.history[n]={players={[me.guid]={peakRank=player.peakRank}}} end
        end
    end
    return {scope="LOCAL",client=client,rankEligible=false,me=me and me.guid,rankReveal=reveal,duelLevel=level,
        current=peer and peer.replay.season or emptySeason and emptySeason.season or 0,
        epoch=peer and peer.epoch or emptySeason and emptySeason.epoch,asOf=asOf,
        view=view,identities=peer and peer.identities or {},personal=snapshot and snapshot.overall or {},
        latestRival=snapshot and snapshot.opponents and matches[1] and snapshot.opponents[matches[1].peer] or nil,
        matches=matches,storageReason=why,peerReason=peerReason,peerEvidence=peer~=nil,
        capacity=capacity,recordingDisabled=not storage.LocalRecordingEnabled(),achievementReplay=awards}
end
function P.Get() return P.Local() end
