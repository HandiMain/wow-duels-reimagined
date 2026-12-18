local _,ns=...
-- Discovery only. A compatible response is not duel confirmation, consent,
-- rank eligibility, or proof of honest client data.
local P={}
ns.OpponentDiscovery=P
local WAIT,GAP,TTL,RENEW_BEFORE=8,3,60,10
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
-- Display-only rank projection; a missing/invalid store is not an unranked player.
local function RankFields(value)
    if type(value)~="string" or #value>17 then return end
    local s,r,p=value:match("^(%d+),(%d+),([01])$")
    s,r,p=tonumber(s),tonumber(r),tonumber(p)
    if not s or s<1 or s>64 or not r or r>1000000000 or r==0 and p~=0 then return end
    return s,r,p
end
function P.ProjectLocalRank(view,season,guid,own,reason)
    if not Guid(guid) then return end
    local p=view and season and view.ProfileSummary(guid,season)
    if p and p.rank and type(p.rating)=="number" then return p.rank,p.rating end
    if own and (reason=="no_evidence" or reason=="disabled" or view and season and
        (not p or p.state=="inactive" and p.rating==nil)) then
        return {name="Unranked",label="Unranked",provisional=true}
    end
end
local function LocalRankWire()
    local store=ns.CompetitiveStorage
    local time=Call(GetServerTime)
    local me=ns.Group.ReadPlayerIdentity("player")
    if not store or not time or not me then return end
    local data,why,schedule=store.ReadPeerView(time)
    local season=data and data.replay and data.replay.season or schedule and schedule.season
    if not season then return end
    local rank,rating=P.ProjectLocalRank(data and data.view,season,me.guid,true,why)
    if not rank or type(rank.provisional)~="boolean" then return end
    local wire=table.concat({season,rating or 0,rank.provisional and 0 or 1},",")
    if RankFields(wire) then return wire end
end
local function Build(api)
    local D={}
    local state={state="idle",reason="no_probe",revision=0,scope=api.scope,rankEligible=false}
    local pending,lastProbe,lastReply,seq=nil,-math.huge,-math.huge,0
    local listeners={}
    local confirmed,requester
    local watched,renewalTimer
    local ArmRenewal
    local function CancelRenewal()
        if renewalTimer then renewalTimer:Cancel();renewalTimer=nil end
    end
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
    local function Change(status,why,who,rev,untilTime,offer,rankDisplay)
        state={state=status,reason=why,revision=state.revision+1,scope=api.scope,
            rankEligible=false,opponent=who,protocol=rev,expiresAt=untilTime,rankOffer=offer,rankDisplay=rankDisplay}
        for fn in pairs(listeners) do pcall(fn) end
        if ArmRenewal then ArmRenewal() end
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
            local q=pending
            pending=nil
            if q.renewal then
                -- An unanswered refresh cannot extend the prior verified lifetime.
                Evidence("discovery_renewal_no_reply")
            else
                Change("unknown","no_reply",q.peer)
                Evidence("discovery_no_reply")
            end
        end
        if state.expiresAt and now>=state.expiresAt then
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
            out.state="unknown";out.reason=pending and not pending.renewal and "no_reply" or "confirmation_expired"
        end
        return out
    end
    function D.GetDiagnosticResources()
        local n=0;for _ in pairs(listeners) do n=n+1 end
        return {pending=pending and 1 or 0,subscriptions=n,timers=renewalTimer and 1 or 0}
    end
    function D.Reset()
        CancelRenewal();watched=nil
        pending,confirmed,requester=nil,nil,nil
        Change("idle","reset")
    end
    function D.Probe(unit,expectedGuid,force,renewal)
        local now=Clock()
        if not now then return false,"clock_unavailable" end
        Expire(now)
        local me,peer=Identity("player"),Identity(unit)
        if not me or not peer or me.guid==peer.guid or me.key==peer.key or
            (expectedGuid and peer.guid~=expectedGuid) then return false,"identity_unavailable" end
        local recent=state.state=="compatible" and state.opponent and state.opponent.guid==peer.guid
            and state.expiresAt and now<state.expiresAt
        if not force and recent then return true,"recent_reply" end
        if pending or now-lastProbe<GAP then return false,"cooldown" end
        -- Only a still-valid confirmation for the watched target can be renewed silently.
        renewal=renewal==true and recent and confirmed~=nil and watched==peer.guid
        local available,why=api.available()
        if not available then
            if renewal then Evidence("discovery_renewal_refused")
            else Change("unknown",why or "restricted",peer) end
            return false,why
        end
        seq=seq+1
        local nonce=(api.rankStatus and "r1-" or "")..api.noncePrefix.."-"..seq
        local msg=table.concat({"H",nonce,api.kind,PROTOCOL,me.guid,peer.guid},"|")
        lastProbe=now -- refused attempts also throttle
        if not renewal then confirmed=nil end
        pending={peer=peer,nonce=nonce,deadline=now+WAIT,me=me.guid,renewal=renewal}
        if not renewal then Change("checking","request_sent",peer,nil,now+WAIT) end
        Evidence(renewal and "discovery_renewal_attempt" or "discovery_attempt")
        local sent,reason=api.send(msg,peer.route)
        if not sent then
            pending=nil
            if renewal then Evidence("discovery_renewal_refused")
            else Change("unknown",reason or "send_refused",peer);Evidence("discovery_send_refused") end
            return false,reason
        end
        local request=pending
        if request then api.after(WAIT,function()
            if pending==request then local t=Clock();if t then Expire(t) end end
        end) end
        return true
    end
    -- A single cancellable wake, only while the widget watches a confirmed
    -- idle target. No frame polling and no periodic probes for unknown peers.
    ArmRenewal=function()
        if renewalTimer or not watched or not confirmed or confirmed.renewalAttempted or
            confirmed.peer.guid~=watched or not api.timer then return end
        local now=Clock()
        if not now or now>=confirmed.expires then return end
        local q=confirmed
        renewalTimer=api.timer(math.max(.1,q.expires-RENEW_BEFORE-now,lastProbe+GAP-now),function()
            renewalTimer=nil
            if confirmed~=q or watched~=q.peer.guid or q.renewalAttempted then return end
            local current=Identity("target")
            if not current or current.guid~=watched then return end
            q.renewalAttempted=true
            D.Probe("target",q.peer.guid,true,true)
        end)
    end
    function D.SetRenewalTarget(guid)
        guid=Guid(guid)
        if watched==guid then return end
        CancelRenewal();watched=guid
        if not guid then return end
        local now=Clock()
        -- Returning from a challenge/combat/hidden state may require one
        -- fresh probe, but a failed/unknown peer is never repeatedly polled.
        if now and api.timer and state.opponent and state.opponent.guid==guid and
            (state.reason=="confirmation_expired" or
                state.state=="compatible" and state.expiresAt and now>=state.expiresAt) then
            renewalTimer=api.timer(math.max(.1,lastProbe+GAP-now),function()
                renewalTimer=nil
                if watched~=guid then return end
                local current=Identity("target")
                if current and current.guid==guid then D.Probe("target",guid,false) end
            end)
        else ArmRenewal() end
    end
    local function Offer()
        if type(api.rankOffer)~="function" then return nil end
        local ok,v=pcall(api.rankOffer)
        if ok and type(v)=="string" then return v end
    end
    local function Advertise(q,now)
        local offer=Offer()
        local rank
        if offer and q.rankCapable and api.rankStatus then
            local ok,v=pcall(api.rankStatus)
            if ok and RankFields(v) then rank=v end
        end
        local reply=q.reply
        if offer and #reply+#offer+1<=237 then
            reply=reply.."|"..offer
            if rank and #reply+#rank+2<=237 then reply=reply.."|S"..rank else rank=nil end
        else rank=nil end
        if q.advertised==offer and q.advertisedRank==rank and q.sent then return true end
        lastReply=now
        if api.send(reply,q.route) then q.advertised=offer;q.advertisedRank=rank;q.sent=true;return true end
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
        -- Only negotiated A replies may append the bounded numeric display
        -- field. Strip it before the unchanged compatibility parser.
        local rankDisplay
        local bare,rank=body:match("^(A|r1%-[^%c]+)|S([^|]+)$")
        if bare then
            if not RankFields(rank) then return end
            body,rankDisplay=bare,rank
        end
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
        if rankDisplay and not offer then return end
        if not kind or #nonce>40 or #rev>3 or not Guid(from) or not Guid(to) or
            (client~="forever" and client~="retail") then return end
        local now,me=Clock(),Identity("player")
        if not now or not me or me.guid~=to or from==to then return end
        local key=Name(sender,api.kind,api.home())
        if not key or key==me.key then return end
        Expire(now)
        if not api.available() then return end
        if kind=="H" then
            -- Only reply to the actual event sender. Optional public rank
            -- summary only; no history, chat text or reply loops.
            if now-lastReply<GAP then return end
            lastReply=now
            local q={reply=table.concat({"A",nonce,api.kind,PROTOCOL,me.guid,from},"|"),
                route=sender,expires=now+TTL,rankCapable=nonce:match("^r1%-")~=nil}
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
            if state.rankOffer~=offer or state.rankDisplay~=rankDisplay then
                Change("compatible","preference_updated",q.peer,rev,q.expires,offer,rankDisplay)
            end
            return
        end
        if q.nonce~=nonce or q.peer.guid~=from or q.me~=to or q.peer.key~=key then return end
        pending=nil
        local compatible=client==api.kind and rev==PROTOCOL
        Evidence(compatible and "discovery_compatible" or "discovery_incompatible")
        if q.renewal then Evidence(compatible and "discovery_renewal_reply" or "discovery_renewal_incompatible") end
        CancelRenewal()
        q.expires=now+TTL;confirmed=compatible and q or nil
        Change(compatible and "compatible" or "incompatible",
            compatible and "matching_reply" or "protocol_or_client_mismatch",q.peer,rev,q.expires,compatible and offer or nil,compatible and rankDisplay or nil)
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
    rankStatus=LocalRankWire,
    send=function(body,target) return ns.Communication.Send("D1",body,"WHISPER",target) end,
    after=function(delay,fn) if C_Timer and C_Timer.After then C_Timer.After(delay,fn) end end,
    timer=function(delay,fn) if C_Timer and C_Timer.NewTimer then return C_Timer.NewTimer(delay,fn) end end,
})
P.GetSnapshot=live.GetSnapshot
-- Remote rank is a display hint only, scoped to the current compatible
-- rules/population/season. Never exposes a rating to the competitive ledger.
function P.PeerDisplayRank(guid)
    local d=live.GetSnapshot()
    if d.state~="compatible" or not d.opponent or d.opponent.guid~=guid or
        not d.rankDisplay or not d.rankOffer then return end
    local lifecycle=ns.CompetitiveLifecycle
    local own=lifecycle and lifecycle.GetRankOffer and lifecycle.GetRankOffer()
    if not own or own:sub(2)~=d.rankOffer:sub(2) then return end
    local season,rating,placed=RankFields(d.rankDisplay)
    local store=ns.CompetitiveStorage
    local schedule=store and store.ActivePeerSchedule(Call(GetServerTime))
    if not schedule or season~=schedule.season or not ns.SeasonRules then return end
    local rules=ns.SeasonRules
    local rank=rules.Rank(rating,placed==1 and rules.PLACEMENT_CREDIT or 0,placed==1 and rules.MIN_RIVALS or 0)
    return rank,rating>0 and rating or nil
end
P.GetDiagnosticResources=live.GetDiagnosticResources
P.Subscribe=live.Subscribe
P.SetRenewalTarget=live.SetRenewalTarget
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
        local function Probe(unit)
            local p=ns.Group.ReadPlayerIdentity(unit)
            if p and p.guid==o.guid then live.Probe(unit,o.guid);return true end
        end
        for _,unit in ipairs({"target","focus","mouseover","softfriend","softenemy"}) do
            if Probe(unit) then return end
        end
        if type(o.display)=="string" and Probe(o.display) then return end
        -- The accepting player may never have targeted the challenger.
        for i=1,40 do if Probe("nameplate"..i) then return end end
    end
end)
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent",live.Reset)
