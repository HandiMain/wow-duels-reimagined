local _,ns=...
-- Presentation projection only. The existing replay-validated bracket and
-- tournament archive remain the sole owners of winners and placements.
local D={};ns.TournamentCeremonyData=D
local function Whole(v,lo,hi)return type(v)=="number" and v>=lo and v<=hi and v%1==0 end
local function Text(v,max)return type(v)=="string" and #v>0 and #v<=max and not v:find("[%c|]") and v:find("%S")~=nil end
local function Guid(v)return Text(v,64) and v:match("^Player%-%w[%w%-]*$")~=nil end
local function Event(v)
    if not Text(v,96) then return false end
    local owner,stamp,serial=v:match("^(Player%-%w[%w%-]*):(%d+):(%d+)$")
    return Guid(owner) and Whole(tonumber(stamp),1,4102444800) and Whole(tonumber(serial),1,2147483647)
end
local function Best(v)return v==1 or v==3 or v==5 end
local function Score(a,b,best,forfeit)
    if not Best(best) then return false end
    local need=math.floor(best/2)+1
    if not Whole(a,0,need) or not Whole(b,0,need-1) then return false end
    if forfeit then return a<need end
    return a==need
end
function D.Project(board,finishedAt,placement,hosted)
    if type(board)~="table" or board.scope~="TOURNAMENT" or type(board.event)~="table"
        or type(board.bracket)~="table" or type(board.names)~="table" or not Whole(finishedAt,1,4102444800) then return nil end
    local ad,b,names=board.event,board.bracket,board.names
    if not Event(ad.id) or not Guid(ad.owner) or ad.id:sub(1,#ad.owner+1)~=ad.owner..":" or type(ad.draft)~="table" or not Text(ad.draft.name,60) or b.event~=ad.id
        or b.state~="completed" or not Guid(b.champion) or type(b.rounds)~="table" or not Whole(#b.rounds,1,6)
        or type(b.slots)~="table" or not Best(b.bestOf) or b.bestOf~=ad.draft.bestOf then return nil end
    local final=b.rounds[#b.rounds] and b.rounds[#b.rounds][1]
    local champion=b.champion
    if type(final)~="table" or final.state~="done" or final.bye or final.winner~=champion or (final.a~=champion and final.b~=champion) then return nil end
    local runner=final.a==champion and final.b or final.a
    if not Guid(runner) or runner==champion or not Text(names[champion],128) or not Text(names[runner],128) then return nil end
    local count,seen=0,{}
    for _,guid in pairs(b.slots) do
        if type(guid)=="string" then
            if not Guid(guid) or seen[guid] then return nil end
            seen[guid]=true;count=count+1
        elseif guid~=false then return nil end
    end
    if not seen[champion] or not seen[runner] or not Whole(count,2,64) then return nil end
    local series,forfeits,won,lost=0,0,0,0
    for _,round in ipairs(b.rounds) do
        if type(round)~="table" then return nil end
        for _,m in ipairs(round) do
            if type(m)~="table" then return nil end
            if m.state=="done" and not m.bye and (m.a==champion or m.b==champion) then
                local i=m.a==champion and 1 or 2
                if type(m.wins)~="table" then return nil end
                local x,y=m.wins[i],m.wins[3-i]
                if m.winner~=champion or not Score(x,y,b.bestOf,not not m.forfeit) then return nil end
                won=won+x;lost=lost+y
                if m.forfeit then forfeits=forfeits+1 else series=series+1 end
            end
        end
    end
    if not Whole(series+forfeits,1,math.min(#b.rounds,count-1)) then return nil end
    local i=final.a==champion and 1 or 2
    return {scope="TOURNAMENT",id=ad.id,title=ad.draft.name,finishedAt=finishedAt,
        champion=names[champion],championGuid=champion,runner=names[runner],runnerGuid=runner,
        bestOf=b.bestOf,scoreA=final.wins[i],scoreB=final.wins[3-i],finalForfeit=not not final.forfeit,
        count=count,seriesWon=series,forfeitWins=forfeits,gameWins=won,gameLosses=lost,
        region=ad.region,ruleset=ad.ruleset,rules=Text(ad.draft.rules,160) and ad.draft.rules or "",
        placement=Whole(placement,1,64) and placement or nil,hosted=hosted==true}
end
function D.FromArchive(event)
    if not Event(event) then return nil end
    local rows,scope=ns.TournamentRegistration.ReadPersonalArchive()
    if scope~="TOURNAMENT" then return nil end
    for _,r in ipairs(rows or {}) do
        if r.id==event and r.scope==scope then return D.Project(r.board,r.finishedAt,r.placement,r.hosted) end
    end
end
-- Public viewers receive the organizer's read-only summary, not an archive
-- or independently verified result. Reject impossible scores/stat totals.
function D.Public(m,scope)
    if type(m)~="table" or type(scope)~="string" or not Event(m.id) or not Text(m.title,60)
        or not Guid(m.championGuid) or not Guid(m.runnerGuid) or m.championGuid==m.runnerGuid
        or not Text(m.champion,128) or not Text(m.runner,128)
        or not Whole(m.finishedAt,1,4102444800) or not Whole(m.count,2,64)
        or type(m.finalForfeit)~="boolean" or not Score(m.scoreA,m.scoreB,m.bestOf,m.finalForfeit)
        or not Whole(m.seriesWon,0,6) or not Whole(m.forfeitWins,0,6)
        or not Whole(m.seriesWon+m.forfeitWins,1,math.min(6,m.count-1))
        or not Whole(m.gameWins,m.scoreA,18) or not Whole(m.gameLosses,m.scoreB,12)
        or m.rules~=nil and m.rules~="" and not Text(m.rules,160) then return nil end
    local need=math.floor(m.bestOf/2)+1
    if m.gameWins<m.seriesWon*need or m.gameWins>m.seriesWon*need+m.forfeitWins*(need-1)
        or m.gameLosses>(m.seriesWon+m.forfeitWins)*(need-1)
        or m.finalForfeit and m.forfeitWins==0 or not m.finalForfeit and m.seriesWon==0 then return nil end
    local _,region,ruleset=scope:match("^([^:]+):([^:]+):([^:]+):[^:]+$")
    if not region or not ruleset then return nil end
    local out={};for k,v in pairs(m) do out[k]=v end
    out.scope="PUBLIC_SPECTATOR";out.region=region;out.ruleset=ruleset
    out.placement=nil;out.hosted=false
    return out
end
-- Only confirmed scored games are counted. A bye or a forfeit is not a duel
-- win; an empty record cannot prove an unbeaten run.
function D.Unbeaten(m)
    if m.gameLosses>0 then return false end
    if m.gameWins>0 then return true end
    return nil
end
