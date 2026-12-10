local _,ns=...
-- Discovery only. A compatible response is not duel confirmation, consent,
-- rank eligibility, or proof of honest client data.
local P={}
ns.OpponentDiscovery=P
local WAIT,GAP,TTL=8,3,60
local PROTOCOL="1"
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Plain(v) end
end
local function Text(v)
    v=Plain(v)
    if type(v)=="string" and #v>0 and #v<=160 and not v:find("[%c|]") then return v end
end
-- Protocol bodies deliberately contain delimiters; identity fields do not.
local function Packet(v)
    v=Plain(v)
    if type(v)=="string" and #v>0 and #v<=237 and not v:find("%c") then return v end
end
local function Guid(v)
    v=Text(v)
    if v and #v<=64 and v:match("^Player%-%w[%w%-]*$") then return v end
end
local function Name(v,kind,home)
    v=Text(v)
    if not v then return nil end
    if kind=="forever" then
        -- Sender may include a realm suffix; preserve the actual surname.
        v=v:match("^([^%-]+)") or v
        return v:gsub("%s+"," "):lower()
    end
    local first,realm=v:match("^([^%-]+)%-(.+)$")
    if not first then first,realm=v,home end
    if not Text(realm) then return nil end
    return first:lower().."-"..realm:lower():gsub("[%s%-]","")
end
local function Build(api)
    local D={}
    local state={state="idle",reason="no_probe",revision=0,scope=api.scope,rankEligible=false}
    local pending,lastProbe,lastReply,seq=nil,-math.huge,-math.huge,0
    local listeners={}
    local confirmed,requester
    function D.Subscribe(fn)
        if type(fn)~="function" then return function()end end
        listeners[fn]=true;return function()listeners[fn]=nil end
    end
    local Expire
    local function Evidence(key)
        if api.scope=="LOCAL" and ns.Diagnostics and ns.Diagnostics.ObserveHistory then
            pcall(ns.Diagnostics.ObserveHistory,key)
        end
    end
    local function Change(status,why,who,rev,untilTime,offer)
        state={state=status,reason=why,revision=state.revision+1,scope=api.scope,
            rankEligible=false,opponent=who,protocol=rev,expiresAt=untilTime,rankOffer=offer}
        for fn in pairs(listeners) do pcall(fn) end
        if untilTime and status~="checking" then
            local revision=state.revision
            local now=api.now()
            api.after(type(now)=="number" and math.max(0,untilTime-now) or TTL,function()
                if state.revision==revision then local t=api.now();if type(t)=="number" then Expire(t) end end
            end)
        end
    end
    local function Clock()
        local v=api.now()
        if type(v)=="number" and v==v and v>=0 and v<math.huge then return v end
    end
    local function Identity(unit)
        local p=api.identity(unit)
        if not p then return end
        local guid=Guid(p.guid)
        local route=Text(p.fullName)
        local home=api.home()
        if route and api.kind~="forever" and not route:find("-",1,true) and Text(home) then
            route=route.."-"..home
        end
        local name=Name(route,api.kind,home)
        if guid and name then return {guid=guid,route=route,key=name} end
    end
    Expire=function(now)
        if pending and now>=pending.deadline then
            local who=pending.peer
            pending=nil
            Change("unknown","no_reply",who)
            Evidence("discovery_no_reply")
        elseif state.expiresAt and now>=state.expiresAt then
            confirmed=nil;Change("unknown","confirmation_expired",state.opponent)
        end
    end
    function D.GetSnapshot()
        local now=Clock()
        -- Snapshot reads are pure, including when an expiry timer is late.
        local out={}
        for k,v in pairs(state) do
            if k=="opponent" and v then out[k]={guid=v.guid,route=v.route,key=v.key}
            else out[k]=v end
        end
        if now and state.expiresAt and now>=state.expiresAt then
            out.state="unknown";out.reason=pending and "no_reply" or "confirmation_expired"
        end
        return out
    end
    function D.GetDiagnosticResources()
        local n=0;for _ in pairs(listeners) do n=n+1 end
        return {pending=pending and 1 or 0,subscriptions=n}
    end
    function D.Reset()
        pending,confirmed,requester=nil,nil,nil
        Change("idle","reset")
    end
    function D.Probe(unit,expectedGuid,force)
        local now=Clock()
        if not now then return false,"clock_unavailable" end
        Expire(now)
        local me,peer=Identity("player"),Identity(unit)
        if not me or not peer or me.guid==peer.guid or me.key==peer.key or
            (expectedGuid and peer.guid~=expectedGuid) then return false,"identity_unavailable" end
        if pending or now-lastProbe<GAP then return false,"cooldown" end
        if not force and state.state=="compatible" and state.opponent and state.opponent.guid==peer.guid
            and state.expiresAt and now<state.expiresAt then return true,"recent_reply" end
        local available,why=api.available()
        if not available then Change("unknown",why or "restricted",peer);return false,why end
        seq=seq+1
        local nonce=api.noncePrefix.."-"..seq
        local msg=table.concat({"H",nonce,api.kind,PROTOCOL,me.guid,peer.guid},"|")
        lastProbe=now -- refused attempts also throttle
        confirmed=nil
        pending={peer=peer,nonce=nonce,deadline=now+WAIT,me=me.guid}
        Change("checking","request_sent",peer,nil,now+WAIT)
        Evidence("discovery_attempt")
        local sent,reason=api.send(msg,peer.route)
        if not sent then pending=nil;Change("unknown",reason or "send_refused",peer);Evidence("discovery_send_refused");return false,reason end
        local request=pending
        if request then api.after(WAIT,function()
            if pending==request then local t=Clock();if t then Expire(t) end end
        end) end
        return true
    end
    local function Offer()
        if type(api.rankOffer)~="function" then return nil end
        local ok,v=pcall(api.rankOffer)
        if ok and type(v)=="string" then return v end
    end
    local function Advertise(q,now)
        local offer=Offer()
        if q.advertised==offer and q.sent then return true end
        local reply=q.reply
        if offer and #reply+#offer+1<=237 then reply=reply.."|"..offer end
        lastReply=now
        if api.send(reply,q.route) then q.advertised=offer;q.sent=true;return true end
    end
    function D.PublishOffer()
        local q,now=requester,Clock()
        if not q or not now or now>=q.expires or not api.available() then return end
        if now-lastReply<GAP then
            if not q.queued then
                q.queued=true
                api.after(GAP-(now-lastReply),function()
                    q.queued=false
                    if requester==q then D.PublishOffer() end
                end)
            end
            return
        end
        Advertise(q,now)
    end
    function D.Receive(body,sender)
        body,sender=Packet(body),Text(sender)
        if not body or not sender then return end
        local kind,nonce,client,rev,from,to=body:match("^([HA])|([%w%-]+)|(%a+)|(%d+)|([^|]+)|([^|]+)$")
        local offer
        if not kind then
            kind,nonce,client,rev,from,to,offer=body:match("^(A)|([%w%-]+)|(%a+)|(%d+)|([^|]+)|([^|]+)|([RU]|%d+|[0-9a-f]+|[eu][snprb][ah])$")
            if not kind then kind,nonce,client,rev,from,to,offer=body:match("^(A)|([%w%-]+)|(%a+)|(%d+)|([^|]+)|([^|]+)|([RU]|%d+|[0-9a-f]+)$") end
            if offer then
                local mode,epoch,fp=offer:match("^([RU])|(%d+)|([0-9a-f]+)|[eu][snprb][ah]$")
                if not mode then mode,epoch,fp=offer:match("^([RU])|(%d+)|([0-9a-f]+)$") end
                if not mode or #fp~=64 or #epoch>10 then return end
            end
        end
        if not kind or #nonce>40 or #rev>3 or not Guid(from) or not Guid(to) or
            (client~="forever" and client~="retail") then return end
        local now,me=Clock(),Identity("player")
        if not now or not me or me.guid~=to or from==to then return end
        local key=Name(sender,api.kind,api.home())
        if not key or key==me.key then return end
        Expire(now)
        if not api.available() then return end
        if kind=="H" then
            -- Only reply to the actual event sender. No player stats, no
            -- chat text, no reply loops, globally bounded response rate.
            if now-lastReply<GAP then return end
            lastReply=now
            local q={reply=table.concat({"A",nonce,api.kind,PROTOCOL,me.guid,from},"|"),
                route=sender,expires=now+TTL}
            if Advertise(q,now) then requester=q end
            return
        end
        local q=pending
        if not q then
            -- A changed preference may refresh only the exact previously
            -- verified request, within its original lifetime. No unsolicited
            -- discovery or lifetime extension; final agreement is authoritative.
            q=confirmed
            if not q or now>=q.expires or q.nonce~=nonce or q.peer.guid~=from or
                q.me~=to or q.peer.key~=key or client~=api.kind or rev~=PROTOCOL then return end
            if state.rankOffer~=offer then Change("compatible","preference_updated",q.peer,rev,q.expires,offer) end
            return
        end
        if q.nonce~=nonce or q.peer.guid~=from or q.me~=to or q.peer.key~=key then return end
        pending=nil
        local compatible=client==api.kind and rev==PROTOCOL
        Evidence(compatible and "discovery_compatible" or "discovery_incompatible")
        q.expires=now+TTL;confirmed=compatible and q or nil
        Change(compatible and "compatible" or "incompatible",
            compatible and "matching_reply" or "protocol_or_client_mismatch",q.peer,rev,q.expires,compatible and offer or nil)
    end
    return D
end

-- Explicit sandbox only; never returns or dispatches to the live receiver.
function P.NewSimulated(api)
    if type(api)~="table" or api.scope~="SIMULATED" then return nil end
    return Build(api)
end
local function Home() return Call(GetNormalizedRealmName) end
function P.NormalizeSender(sender) return Name(sender,ns.Client.Kind(),Home()) end
local function NoncePrefix()
    local t=Call(GetTime) or 0
    local epoch=Call(GetServerTime) or 0
    return tostring(math.floor(epoch)).."-"..tostring(math.floor(t*1000))
end
local live=Build({
    scope="LOCAL",kind=ns.Client.Kind(),now=function() return Call(GetTime) end,
    home=Home,noncePrefix=NoncePrefix(),
    identity=ns.Group.ReadPlayerIdentity,
    available=ns.Communication.IsAvailable,
    rankOffer=function()
        local lifecycle=ns.CompetitiveLifecycle
        return lifecycle and lifecycle.GetRankOffer and lifecycle.GetRankOffer()
    end,
    send=function(body,target) return ns.Communication.Send("D1",body,"WHISPER",target) end,
    after=function(delay,fn) if C_Timer and C_Timer.After then C_Timer.After(delay,fn) end end,
})
P.GetSnapshot=live.GetSnapshot
P.GetDiagnosticResources=live.GetDiagnosticResources
P.Subscribe=live.Subscribe
P.PublishOffer=live.PublishOffer
function P.ProbeTarget(force) return live.Probe("target",nil,force==true) end
ns.Communication.Subscribe("D1",function(body,channel,sender)
    if channel=="WHISPER" then live.Receive(body,sender) end
end)
-- Automatic discovery only for a positively identified visible opponent.
-- Never substitute an unrelated target when the challenge identity is unknown.
ns.DuelDetection.Subscribe(function(s)
    if s.scope~="LOCAL" or s.state~="challenge" then return end
    local o=s.challenge and s.challenge.opponent
    if o and Guid(o.guid) then
        for _,unit in ipairs({"target","focus","mouseover"}) do
            local p=ns.Group.ReadPlayerIdentity(unit)
            if p and p.guid==o.guid then live.Probe(unit,o.guid);return end
        end
    end
end)
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent",live.Reset)
