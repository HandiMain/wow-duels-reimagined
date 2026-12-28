local _,ns=...
-- Bounded agreement engine. The lifecycle owns transport, native acceptance and rank writes.
local P={}
ns.PeerAgreement=P
local WAIT,ACCEPT_WAIT,VERSION=8,90,"1"
function P.GetSnapshot()
    return {scope="LOCAL",state="disabled",reason="multiplayer_not_enabled",rankEligible=false}
end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end

local function Token(v)
    return type(v)=="string" and #v<=32 and v:match("^[%w%-]+$")~=nil
end
local function Guid(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil
end
local function Build(client,prefix,now,available,send,scope,population)
    scope=scope or "SIMULATED"
    local D,s,seq={},nil,0
    local wire=scope=="PEER" and "2" or VERSION
    local function Valid()
        return s and now()<(s.state=="agreed" and s.acceptUntil or s.deadline) and available()
    end
    local function Send(op,a,b)
        if not Valid() then return false end
        local fields={op,wire,client,s.me,s.peer,a,b}
        if scope=="PEER" then fields[#fields+1]=s.mode end
        return send(table.concat(fields,"|"),s.key)==true
    end
    function D.Snapshot()
        local state=s and s.state or "idle"
        if s and not s.frozen and not Valid() then state="unranked" end
        return {scope=scope,state=state,rankEligible=false,
            candidate=state=="candidate",practice=state=="practice",
            session=state=="candidate" and s.session or nil,
            practiceSession=state=="practice" and s.session or nil,
            requestedMode=s and s.mode or nil}
    end
    function D.Reset() s=nil end
    function D.Begin(c,d,consent,mode)
        if s or not available() or consent~=true or not c or not d then return false end
        -- The actual detector marks outgoing attempts unclassified until more evidence arrives.
        local outgoing=c.direction=="outgoing" and (c.kind=="unclassified" or c.kind=="standard")
        local incoming=c.direction=="incoming" and c.kind=="standard"
        if scope=="PEER" and outgoing and mode~="R" and mode~="P" then return false end
        if outgoing and c.practiceOnly and mode~="P" then return false end
        if not (outgoing or incoming) or c.state~="challenge" or not Guid(c.me) or not Guid(c.peer)
            or c.me==c.peer or d.state~="compatible" or d.protocol~=VERSION
            or d.guid~=c.peer or type(d.key)~="string" or d.key=="" or d.expiresAt<=now() then return false end
        seq=seq+1
        local token=prefix.."-"..seq
        if not Token(token) or (population and not ns.CompetitiveScope.TokenMatches(population,client,token)) then return false end
        s={state=outgoing and "offer" or "waiting",me=c.me,peer=c.peer,key=d.key,
            token=token,mode=mode or "R",practiceOnly=c.practiceOnly==true,deadline=math.min(now()+WAIT,d.expiresAt)}
        if scope=="PEER" and incoming then s.mode=nil end
        s.acceptUntil=scope=="PEER" and math.min(now()+ACCEPT_WAIT,(c.time or now())+ACCEPT_WAIT) or s.deadline
        s.retryAt=now()+.5
        if outgoing and not Send("O",token,"-") then s.state="unranked";return false end
        return true
    end
    -- Only a still-open native invite may retry. Reuse its original tokens.
    -- A repeated acknowledgement also recovers a lost final confirmation.
    function D.Retry()
        if scope~="PEER" or not Valid() or s.frozen or s.retried or now()<s.retryAt then return end
        if s.state=="offer" then s.retried=true;Send("O",s.token,"-")
        elseif s.state=="ack" then s.retried=true;Send("A",s.remote,s.token) end
    end
    function D.Receive(body,sender)
        if not Valid() or s.frozen or sender~=s.key or type(body)~="string"
            or #body>220 or body:find("%c") then return end
        local op,rev,kind,from,to,a,b,mode
        if scope=="PEER" then
            op,rev,kind,from,to,a,b,mode=body:match("^([OAC])|(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)|([RP])$")
        else
            op,rev,kind,from,to,a,b=body:match("^([OAC])|(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
            mode="R"
        end
        if rev~=wire or kind~=client or from~=s.peer or to~=s.me or not Token(a) or not Token(b) then return end
        if population and (not ns.CompetitiveScope.TokenMatches(population,client,a) or (b~="-" and not ns.CompetitiveScope.TokenMatches(population,client,b))) then return end
        if s.practiceOnly and mode~="P" then return end
        if op=="O" and s.state=="waiting" and b=="-" and a~="-" then
            s.remote=a;s.mode=mode;s.state="ack";s.retryAt=now()+.5
            if not Send("A",a,s.token) then s.state="unranked" end
        elseif op=="A" and s.state=="offer" and a==s.token and b~="-" and mode==s.mode then
            s.remote=b;s.state="unranked"
            if Send("C",a,b) then s.state="agreed";s.session=a..":"..b end
        elseif scope=="PEER" and op=="A" and s.state=="agreed" and not s.resentConfirmation
            and a==s.token and b==s.remote and mode==s.mode and now()<s.deadline then
            s.resentConfirmation=true;Send("C",a,b)
        elseif op=="C" and s.state=="ack" and a==s.remote and b==s.token and mode==s.mode then
            s.state="agreed";s.session=a..":"..b
        end
    end
    function D.Freeze(peer,ordinary)
        if not s or s.frozen then return end
        -- Countdown is a hard boundary: no packet can promote this duel afterward.
        if Valid() and s.state=="agreed" and peer==s.peer and ordinary==true then
            s.state=s.mode=="P" and "practice" or "candidate"
        else s.state="unranked" end
        s.frozen=true
    end
    return D
end

function P.NewSimulated(client,prefix,now,available,send)
    return Build(client,prefix,now,available,send,"SIMULATED")
end
-- Candidate only; the live adapter owns consent and actual sender checks.
function P.NewPeer(client,prefix,now,available,send,population)
    return Build(client,prefix,now,available,send,"PEER",population)
end

