local _,ns=...
-- Pure result validation for isolated simulation and unverified peer claims.
-- The lifecycle owns actual transport, settlement and persistence.
local P={}
ns.ResultConfirmation=P
local VERSION="1"
local function WireVersion(scope,session)
    if scope=="PRACTICE" then return "3" end
    if scope=="PEER" and type(session)=="string" then
        local a,b=session:match("^([^:]+):([^:]+)$")
        if a and (a:match("^%a%a%a%-g%d+r") or b:match("^%a%a%a%-g%d+r")) then
            local pattern="^(%a%a%a)%-g1r%d+%-%d+%-%d+$"
            local code=a:match(pattern)
            if code and code==b:match(pattern) then return "4" end
            return nil
        end
    end
    return scope=="PEER" and "2" or VERSION
end
local function Timed(scope) return scope=="PEER" or scope=="PRACTICE" end
function P.IsCurrentRankedSession(session) return WireVersion("PEER",session)=="4" end
function P.GetSnapshot()
    return {scope="LOCAL",state="disabled",rankEligible=false}
end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
local function Guid(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil
end
local function Session(v)
    if type(v)~="string" or #v>65 then return false end
    local a,b=v:match("^([%w%-]+):([%w%-]+)$")
    return a~=nil and #a<=32 and #b<=32 and a~="-" and b~="-"
end
local function Cycle(v)
    return type(v)=="number" and v>=1 and v<=2147483647 and v==math.floor(v)
end
local function Stamp(v)
    return type(v)=="number" and v>=1 and v<=4102444800 and v==math.floor(v)
end
local function Context(c,scope)
    if type(c)~="table" or c.scope~=scope or not Guid(c.me) or not Guid(c.peer)
        or c.me==c.peer or not Cycle(c.cycle) or (c.client~="forever" and c.client~="retail") then return end
    local a=c.agreement
    if scope=="PRACTICE" then
        if type(a)~="table" or a.scope~="PEER" or a.state~="practice" or a.practice~=true
            or a.requestedMode~="P" or a.candidate~=false or a.session~=nil
            or a.rankEligible~=false or not Session(a.practiceSession) then return end
        return {client=c.client,me=c.me,peer=c.peer,cycle=c.cycle,session=a.practiceSession}
    end
    if type(a)~="table" or a.scope~=scope or a.state~="candidate" or a.candidate~=true
        or a.rankEligible~=false or not Session(a.session) then return end
    return {client=c.client,me=c.me,peer=c.peer,cycle=c.cycle,session=a.session}
end
local function Statement(c,r,scope)
    c=Context(c,scope)
    if not c or type(r)~="table" or r.scope~=((Timed(scope) or scope=="PRIVATE_TEST") and "LOCAL" or "SIMULATED") or r.client~=c.client or r.id~=c.cycle
        or type(r.opponent)~="table" or r.opponent.guid~=c.peer or r.rankEligible~=false
        or (r.duelMode=="practice")~=(scope=="PRACTICE") or r.duelMode=="showdown" or (scope=="PEER" and r.duelMode=="tournament") or r.kind=="death_duel" or (r.kind~="standard" and r.kind~="unclassified")
        or r.reason~="matching_result_and_finish" or r.outcomeObserved~=true or r.finishObserved~=true
        or r.resultObserved~=true or r.conflict~=false or r.endType~="knockout"
        or (r.outcome~="won" and r.outcome~="lost") then return end
    if scope=="PRIVATE_TEST" and (r.duelMode~="tournament" or r.tournamentSession~=c.session) then return nil end
    local rev=WireVersion(scope,c.session)
    if not rev then return end
    local fields={rev,c.client,c.session,c.me,c.peer,r.outcome,tostring(c.cycle)}
    if Timed(scope) then
        if not Stamp(r.observedAt) then return end
        fields[#fields+1]=tostring(r.observedAt)
    end
    return table.concat(fields,"|")
end
-- One bounded collector per simulated match. Exact sender is provided by the
-- fixture; a future live adapter must resolve actual event sender independently.
local function Build(client,session,a,b,scope)
    scope=scope or "SIMULATED"
    assert((client=="forever" or client=="retail") and Session(session) and Guid(a) and Guid(b) and a~=b)
    if b<a then a,b=b,a end
    local D,slots,conflict,closed={}, {},false,false
    function D.Receive(body,sender)
        if closed or (sender~=a and sender~=b) or type(body)~="string" or #body>240 or body:find("%c") then return false end
        local rev,k,id,from,to,out,cycle,stamp
        if Timed(scope) then
            rev,k,id,from,to,out,cycle,stamp=body:match("^(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|(%a+)|(%d+)|(%d+)$")
            if not Stamp(tonumber(stamp)) or stamp~=tostring(tonumber(stamp)) then return false end
        else
            rev,k,id,from,to,out,cycle=body:match("^(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|(%a+)|(%d+)$")
        end
        if not rev or rev~=WireVersion(scope,session) or k~=client or id~=session or from~=sender or to~=(sender==a and b or a)
            or (out~="won" and out~="lost") or not Cycle(tonumber(cycle)) or cycle~=tostring(tonumber(cycle)) then return false end
        if slots[sender] then
            if slots[sender].body~=body then conflict=true end
            return false
        end
        slots[sender]={body=body,outcome=out,cycle=tonumber(cycle),time=tonumber(stamp)}
        if slots[a] and slots[b] then
            if slots[a].outcome==slots[b].outcome then conflict=true end
            if Timed(scope) and math.abs(slots[a].time-slots[b].time)>5 then conflict=true end
        end
        return true
    end
    function D.Close() closed=true end
    function D.Snapshot()
        local x,y=slots[a],slots[b]
        local state=conflict and "disputed" or x and y and "matched" or closed and "unconfirmed" or "pending"
        local s={scope=scope,state=state,rankEligible=false,closed=closed}
        -- A matched snapshot is not final settlement. Only explicit close can
        -- export a candidate record; future ledger handles late conflicts.
        if state=="matched" and closed then
            local winner=x.outcome=="won" and a or b
            s.record={scope=scope,version=WireVersion(scope,session),client=client,session=session,
                id=client.."|"..a.."|"..b.."|"..session,player1=a,player2=b,
                winner=winner,loser=winner==a and b or a,endType="knockout",rankEligible=false,
                statement1=x.body,statement2=y.body}
            if Timed(scope) then s.record.time1=x.time;s.record.time2=y.time end
            if scope=="PRACTICE" then s.record.id="P|"..s.record.id end
        end
        return s
    end
    return D
end
-- Reconstruct a simulated canonical record from its statements. The ledger
-- never trusts derived fields or a caller-supplied status. Not proof of origin.
function P.NewSimulated(client,session,a,b) return Build(client,session,a,b,"SIMULATED") end
function P.NewPeer(client,session,a,b) return Build(client,session,a,b,"PEER") end
function P.NewPractice(client,session,a,b) return Build(client,session,a,b,"PRACTICE") end
function P.MakePracticeStatement(c,r) return Statement(c,r,"PRACTICE") end
function P.MakeSimulatedStatement(c,r) return Statement(c,r,"SIMULATED") end
function P.MakePeerStatement(c,r) return Statement(c,r,"PEER") end
function P.MakePrivateTournamentStatement(c,r) return Statement(c,r,"PRIVATE_TEST") end
-- Shared reconstruction from canonical statement pairs; no derived input
-- fields or transport identity are trusted by this storage/codec helper.
local function Decode(client,a,b,scope)
    if type(a)~="string" or type(b)~="string" or #a>240 or #b>240 then return nil end
    local pattern=Timed(scope) and "^(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|%a+|%d+|%d+$"
        or "^(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|%a+|%d+$"
    local rev,k,session,x,y=a:match(pattern)
    if not rev or rev~=WireVersion(scope,session) or k~=client or (client~="forever" and client~="retail")
        or not Session(session) or not Guid(x) or not Guid(y) or x>=y then return nil end
    local d=Build(client,session,x,y,scope)
    if not d.Receive(a,x) or not d.Receive(b,y) then return nil end
    d.Close();return d.Snapshot().record
end
local function Validate(r,scope)
    if type(r)~="table" or r.scope~=scope or not r.version or r.version~=WireVersion(scope,r.session) or r.rankEligible~=false
        or (r.client~="forever" and r.client~="retail") or not Session(r.session)
        or not Guid(r.player1) or not Guid(r.player2) or r.player1>=r.player2 then return end
    local d=Build(r.client,r.session,r.player1,r.player2,scope)
    if not d.Receive(r.statement1,r.player1) or not d.Receive(r.statement2,r.player2) then return end
    d.Close()
    local clean=d.Snapshot().record
    if not clean then return end
    for k,v in pairs(clean) do if r[k]~=v then return end end
    if Timed(scope) then for k in pairs(r) do if clean[k]==nil then return end end end
    return clean
end
function P.DecodeStatementsSimulated(client,a,b) return Decode(client,a,b,"SIMULATED") end
function P.DecodePeerStatements(client,a,b) return Decode(client,a,b,"PEER") end
-- Lossless PEER storage and transport. The immutable match ID already
-- contains client, both players and session. Preserve both clocks and cycles.
-- Reconstruct through the normal statement parser, including disputed pairs.
function P.PackPeer(variants)
    local out={}
    for i,r in ipairs(variants) do
        local c1=r.statement1:match("|(%d+)|%d+$")
        local c2=r.statement2:match("|(%d+)|%d+$")
        out[i]=table.concat({r.version,r.winner==r.player1 and "1" or "2",c1,r.time1,c2,r.time2},",")
    end
    return table.concat(out,";")
end
function P.UnpackPeer(client,id,body)
    if type(id)~="string" or #id>220 or type(body)~="string" or #body>100 then return end
    local k,a,b,session=id:match("^(%a+)|([^|]+)|([^|]+)|([^|]+)$")
    if k~=client or not Guid(a) or not Guid(b) or a>=b or not Session(session) then return end
    local rows={}
    for part in (body..";"):gmatch("([^;]*);") do
        local ver,won,x,t,y,u=part:match("^(%d+),([12]),(%d+),(%d+),(%d+),(%d+)$")
        if not ver or #rows>=2 then return end
        local r=Decode(client,table.concat({ver,k,session,a,b,won=="1" and "won" or "lost",x,t},"|"),
            table.concat({ver,k,session,b,a,won=="1" and "lost" or "won",y,u},"|"),"PEER")
        if not r or r.id~=id then return end
        rows[#rows+1]=r
    end
    if #rows<1 or P.PackPeer(rows)~=body then return end
    return rows
end
function P.DecodePracticeStatements(client,a,b) return Decode(client,a,b,"PRACTICE") end
function P.ValidatePracticeRecord(r) return Validate(r,"PRACTICE") end
function P.ValidateSimulatedRecord(r) return Validate(r,"SIMULATED") end
function P.ValidatePeerRecord(r) return Validate(r,"PEER") end
-- A late direct claim may form another exact canonical record with the
-- original counterparty's statement. Never invent a complementary claim.
-- Sender identity and the recent-session window belong to the lifecycle.
function P.ReviewLatePeerStatement(record,body,sender)
    local clean=Validate(record,"PEER")
    if not clean or (sender~=clean.player1 and sender~=clean.player2)
        or type(body)~="string" then return nil,"invalid_statement" end
    local first=sender==clean.player1
    if body==(first and clean.statement1 or clean.statement2) then return nil,"duplicate" end
    local d=Build(clean.client,clean.session,clean.player1,clean.player2,"PEER")
    assert(d.Receive(clean.statement1,clean.player1) and d.Receive(clean.statement2,clean.player2))
    d.Receive(body,sender)
    if d.Snapshot().state~="disputed" then return nil,"invalid_statement" end
    local alternative=Decode(clean.client,first and body or clean.statement1,
        first and clean.statement2 or body,"PEER")
    if alternative then return alternative,"conflicting_record" end
    return nil,"incompatible_claim"
end
