local _,ns=...
-- Explicit public appearance requests by observed identity/address. No progression or storage writes.
local P={};ns.PublicProfile=P
local SESSION,WAIT,TTL,GAP,CACHE_TTL=600,8,60,3,300
local TAG="V2"
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    if type(canaccessvalue)=="function" then
        local ok,allowed=pcall(canaccessvalue,v)
        if not ok or allowed~=true then return nil end
    end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Plain(v) end
end
local function Token(v,max)
    v=Plain(v)
    return type(v)=="string" and #v>0 and #v<=max and v:match("^[%w%-]+$") and v or nil
end
local function Guid(v)
    v=Token(v,64);return v and v:match("^Player%-%w") and v or nil
end
local function Copy(v)
    if type(v)~="table" then return v end
    local out={};for k,x in pairs(v) do out[k]=Copy(x) end;return out
end
local kinds={"background","border","effect"}
local function Encode(model,client)
    if type(model)~="table" then return nil end
    local title=model.title or "-"
    if title~="-" and (not Token(title,32) or not ns.DuelistTitles.IsKnown(title)) then return nil end
    local fields={title}
    for _,kind in ipairs(kinds) do
        local id=model[kind]
        if not Token(id,32) or not ns.DuelistCollections.IsSupported(kind,id,client) then return nil end
        fields[#fields+1]=id
    end
    local pins=ns.AchievementShowcase.Validate(model.pins)
    if not pins then return nil end
    for i=1,3 do
        local id=pins[i] or "-"
        if not Token(id,32) then return nil end
        fields[#fields+1]=id
    end
    return table.concat(fields,"|")
end
local function Decode(fields,client)
    local p={title=fields[6]~="-" and fields[6] or nil,background=fields[7],
        border=fields[8],effect=fields[9],pins={}}
    local empty=false
    for i=10,12 do
        if fields[i]=="-" then empty=true
        elseif empty then return nil
        else p.pins[#p.pins+1]=fields[i] end
    end
    if not Encode(p,client) then return nil end
    return p
end
-- Optional public aggregate, explicitly negotiated via the request nonce.
-- Older V2 peers still receive/return the original appearance-only packet.
-- No individual observations, opponent identities or timestamps travel.
local HISTORY_LIMIT=ns.PersonalHistory and ns.PersonalHistory.GetCapacity() or 32768
local function Counts(w,l,u)
    local function Valid(n)return type(n)=="number" and n>=0 and n<=HISTORY_LIMIT and n==math.floor(n) end
    if not Valid(w) or not Valid(l) or not Valid(u) or w+l+u>HISTORY_LIMIT then return nil end
    return {wins=w,losses=l,unknown=u,total=w+l+u,winRate=w+l>0 and w/(w+l) or nil}
end
local function EncodeCounts(data,nonce)
    if type(data.stats)~="table" then return nil end
    local stats=Counts(data.stats.wins,data.stats.losses,data.stats.unknown)
    if not stats or stats.total>8192 and nonce:sub(1,17)~="s1-e2-r1-u1-d1-h-" then return nil end
    return (stats.total>8192 and "H" or "")..table.concat({stats.wins,stats.losses,stats.unknown},",")
end
local function DecodeCounts(value,nonce)
    if type(value)~="string" or #value>18 then return nil end
    local w,l,u=value:match("^H?(%d+),(%d+),(%d+)$")
    local stats=Counts(tonumber(w),tonumber(l),tonumber(u))
    if stats and EncodeCounts({stats=stats},nonce)==value then return stats end
end
-- Extended aggregates are opt-in through a backwards-compatible s1 nonce.
-- A dash means not observed/available; no individual records or identifiers.
local detailKeys={"signedStreak","bestStreak","worstStreak","averageDuration","fastest","longest","dailyWins","dailyDuels","rival","days"}
local function Details(value)
    if type(value)~="table" then return nil end
    local out={}
    for i,key in ipairs(detailKeys) do
        local n=value[key]
        if n~=nil then
            local min=i==1 and -HISTORY_LIMIT or 0
            local max=i>=4 and i<=6 and 86400 or HISTORY_LIMIT
            if type(n)~="number" or n~=n or n<min or n>max or n~=math.floor(n) then return nil end
            out[key]=n
        end
    end
    if out.bestStreak and out.signedStreak and out.signedStreak>out.bestStreak then return nil end
    if out.worstStreak and out.signedStreak and -out.signedStreak>out.worstStreak then return nil end
    if out.fastest and out.longest and out.fastest>out.longest then return nil end
    if out.dailyWins and out.dailyDuels and out.dailyWins>out.dailyDuels then return nil end
    return out
end
local function EncodeDetails(value)
    local detail=Details(value)
    if not detail or not next(detail) then return nil end
    local fields={}
    for i,key in ipairs(detailKeys) do fields[i]=detail[key]~=nil and tostring(detail[key]) or "-" end
    return table.concat(fields,",")
end
local function DecodeDetails(value)
    if type(value)~="string" or #value>64 then return nil end
    local fields,n={},0
    for field in (value..","):gmatch("([^,]*),") do
        n=n+1;if n>#detailKeys then return nil end
        if field~="-" then
            if not field:match("^%-?%d+$") then return nil end
            fields[detailKeys[n]]=tonumber(field)
        end
    end
    if n~=#detailKeys or not next(fields) then return nil end
    return Details(fields)
end
local function ReadDetails(data)
    local p=data.personal
    if type(p)~="table" then return nil end
    local values={}
    for _,key in ipairs({"signedStreak","bestStreak","worstStreak","averageDuration"}) do
        local n=p[key]
        if type(n)=="number" and n==n and n<math.huge and n>-math.huge then values[key]=math.floor(n+.5) end
    end
    if ns.PersonalRecords and ns.PersonalRecords.Evaluate then
        local records=ns.PersonalRecords.Evaluate(data,"All Duels").values
        for _,key in ipairs({"fastest","longest","dailyWins","dailyDuels","rival","days"}) do
            local n=records[key]
            if type(n)=="number" and n==n and n>=0 and n<math.huge then values[key]=math.floor(n+.5) end
        end
    end
    return Details(values)
end
-- Optional display-only current-season snapshot. Never enters ranked evidence.
-- Older peers understand s1-e2 and r1. The u1 capability explicitly
-- distinguishes no earned rank from an unavailable rating.
local function Int(v,min,max)return type(v)=="number" and v>=min and v<=max and v==math.floor(v) end
local function RatingReport(value)
    if type(value)~="table" then return nil end
    local season,rating,peak,placed=value.season,value.rating,value.peak,value.placed
    if not Int(season,1,64) or not Int(rating,1,1000000000) or not Int(peak,rating,1000000000)
        or not Int(placed,0,1) then return nil end
    return {season=season,rating=rating,peak=peak,placed=placed}
end
local function EncodeRating(value)
    local r=RatingReport(value)
    if r then return table.concat({r.season,r.rating,r.peak,r.placed},",") end
end
local function DecodeRating(value)
    if type(value)~="string" or #value>27 then return nil end
    local s,r,p,b=value:match("^(%d+),(%d+),(%d+),([01])$")
    return RatingReport({season=tonumber(s),rating=tonumber(r),peak=tonumber(p),placed=tonumber(b)})
end
local function ReadRating(data)
    if not data.peerEvidence or not data.me or type(data.current)~="number" or data.current<1
        or not data.view or not data.view.ProfileSummary then return nil end
    local p=data.view.ProfileSummary(data.me,data.current)
    if not p or type(p.rank)~="table" or type(p.rank.provisional)~="boolean" then return nil end
    -- Glicko has no public peak before reveal. A pending placement is
    -- still known Unranked, even with no numeric report to serialize.
    if p.rank.provisional then return nil,true end
    return RatingReport({season=data.current,rating=p.rating,peak=p.peakRating,placed=1})
end
local function ReadRankStatus(data)
    local report,placing=ReadRating(data)
    if placing then return nil,true end
    local unranked=false
    if not data.storageReason and not report then
        unranked=data.peerReason=="disabled" or data.peerReason=="no_evidence"
        if data.peerEvidence and data.me and type(data.current)=="number" and data.current>0
            and data.view and data.view.ProfileSummary then
            local own=data.view.ProfileSummary(data.me,data.current)
            unranked=own==nil or own.state=="inactive" and own.rating==nil
        end
    end
    return report,unranked
end
-- Both profile presenters consume exactly the same validated display projection.
-- This never writes evidence or treats a missing report as a placed rank.
function P.DisplayRank(value)
    if type(value)~="table" or not ns.SeasonRules then return nil end
    local r=RatingReport(value.rating)
    local rules=ns.SeasonRules
    if r and r.placed==0 then return rules.Rank(rules.START,0,0) end
    if r then
        return rules.Rank(r.rating,r.placed==1 and rules.PLACEMENT_CREDIT or 0,r.placed==1 and rules.MIN_RIVALS or 0),r.rating,r.peak,r.season
    end
    if value.rating==nil and value.unranked==true then return rules.Rank(rules.START,0,0) end
end
function P.ValidReceipt(snapshot,expectedId)
    local shared=type(snapshot)=="table" and snapshot.profile
    return shared and shared.scope=="PUBLIC_PROFILE" and shared.source=="PEER_REPORTED"
        and shared.peer and (expectedId==nil or shared.peer.guid==expectedId)
        and type(snapshot.remaining)=="number" and snapshot.remaining>0 and shared or nil
end
local function Build(api)
    local function Evidence(code) if api.evidence then pcall(api.evidence,code) end end
    local D={}
    local session,pending,received,cached
    local state,seq,lastRequest,lastReply="off",0,-math.huge,-math.huge
    local function Clock()
        local n=api.now()
        if type(n)=="number" and n==n and n>=0 and n<math.huge then return n end
    end
    local function Address(p,observed)
        if type(p)~="table" or not Guid(p.guid) or type(p.fullName)~="string" then return end
        local route=p.fullName
        if #route==0 or #route>160 or route:find("[%c|]") then return end
        if api.kind=="retail" and not route:find("-",1,true) then
            -- Only a confirmed realm from the identity reader or the saved
            -- observation may qualify a Retail name. Never guess after a failed read.
            local home=p.realm
            if type(home)~="string" or home=="" then return end
            route=route.."-"..home
        end
        if api.kind=="forever" and not observed and not route:find(" ",1,true) then return end
        local key=api.normalize(route)
        if key then return {guid=p.guid,route=route,key=key} end
    end
    local function Identity(unit) return Address(api.identity(unit,true),true) end
    -- Explicit stop / world or combat transitions clear the bounded session.
    -- Target changes alone do not invalidate an explicitly addressed request.
    function D.EndTargetSession()
        session,pending,received=nil,nil,nil;state="off"
    end
    function D.Stop()
        D.EndTargetSession();cached=nil
    end
    local function CacheFor(id)
        if not cached or (id~=nil and cached.profile.peer.guid~=id) then return nil end
        local now,me=Clock(),Identity("player")
        if not now or now>=cached.untilTime or not me or me.guid~=cached.viewer.guid
            or me.key~=cached.viewer.key or not api.available() then cached=nil;return nil end
        return cached,now
    end
    function D.HasCached(id)
        return Guid(id)~=nil and CacheFor(id)~=nil or false
    end
    function D.Cached(id)
        if id~=nil and not Guid(id) then return nil end
        local entry,now=CacheFor(id)
        if not entry then return nil end
        return {profile=Copy(entry.profile),remaining=entry.untilTime-now,cached=true,
            age=now-entry.receivedAt}
    end
    local function Active(now)
        if not session then return false end
        if not now or not api.available() then D.Stop();return false end
        if now>=session.untilTime then D.EndTargetSession();return false end
        local me=Identity("player")
        if not me or me.guid~=session.me.guid or me.key~=session.me.key then D.Stop();return false end
        if pending and now>=pending.deadline then pending=nil;state="no_reply";Evidence("profile_no_reply") end
        if received and now>=received.expires then received=nil;if state=="received" then state="expired" end end
        return true
    end
    local function AddressPair(id,known)
        if not Guid(id) or not api.available() then return end
        local me=Identity("player")
        local peer=Identity("target")
        if not peer or peer.guid~=id then peer=Address(known,false) end
        if me and peer and peer.guid==id and me.guid~=peer.guid and me.key~=peer.key then return me,peer end
    end
    local function Begin(id,now,known)
        local me,peer=AddressPair(id,known)
        if not now or not me then return false end
        D.EndTargetSession()
        session={me=me,peer=peer,untilTime=now+SESSION};state="ready"
        return true
    end
    local function Request()
        local now=Clock()
        if not Active(now) then return false,"Player address unavailable or communication restricted." end
        if pending or now-lastRequest<GAP then return false,"Please wait before sending again." end
        seq=seq+1
        local nonce="s1-e2-r1-u1-d1-h-"..api.prefix.."-"..seq
        if not Token(nonce,40) then return false,"Request identity unavailable." end
        local msg=table.concat({"R",nonce,api.kind,session.me.guid,session.peer.guid},"|")
        lastRequest=now;received=nil
        pending={nonce=nonce,deadline=now+WAIT};state="checking";Evidence("profile_request")
        local ok,sent=pcall(api.send,msg,session.peer.route)
        if not ok or sent~=true then pending=nil;state="refused";Evidence("profile_refused");return false,"Blizzard did not accept the request." end
        return true,"Profile requested. Check status after the reply."
    end
    -- Eligibility is read-only. An explicitly selected, observed or retained
    -- full address is required; no guessing a historical character's realm.
    function D.CanRequest(id,known)
        return AddressPair(id,known)~=nil
    end
    function D.RequestFor(id,known)
        if not D.CanRequest(id,known) then return false,"Player address unavailable or communication restricted." end
        local now=Clock()
        if not Active(now) or session.peer.guid~=id then
            -- Do not discard a valid in-flight reply for a click that cannot send.
            if now and now-lastRequest<GAP then return false,"Please wait before sending again." end
            if not Begin(id,now,known) then return false,"Profile unavailable." end
        end
        if pending then return true,"Profile request pending." end
        if received then return true,"Profile already received." end
        return Request()
    end
    function D.Receive(body,sender)
        local now=Clock()
        body,sender=Plain(body),Plain(sender)
        if not now or not api.available() or type(body)~="string" or #body>237
            or body:find("%c") or type(sender)~="string" then return end
        local key=api.normalize(sender);if not key then return end
        local fields={}
        for field in (body.."|"):gmatch("([^|]*)|") do fields[#fields+1]=field end
        local mode,nonce,client,from,to=unpack(fields)
        if not Token(nonce,40) or client~=api.kind or not Guid(from) or not Guid(to) then return end
        -- A display field is negotiated independently of rating and stats.
        local duelLevel
        if mode=="A" and #fields>=13 and fields[#fields]:sub(1,1)=="D" then
            local digits=fields[#fields]:match("^D([1-9]%d*)$")
            if not digits or #digits>8 or nonce:sub(1,15)~="s1-e2-r1-u1-d1-" then return end
            duelLevel=tonumber(digits)
            fields[#fields]=nil
        end
        if mode=="R" and #fields==5 then
            -- A public request receives only public appearance and negotiated aggregates. The event's
            -- sender is the reply destination; the claimed requester GUID is
            -- an echoed correlation field, NOT authenticated identity evidence.
            local me=Identity("player")
            if not me or to~=me.guid or from==me.guid or key==me.key then return end
            -- When the sender is currently observable, reject a conflicting
            -- GUID. Otherwise do not require targeting or trust its claim.
            local observed=Identity("target")
            if observed and (observed.key==key or observed.guid==from) and
                (observed.key~=key or observed.guid~=from) then return end
            if now-lastReply<GAP then return end
            lastReply=now
            local data=api.read()
            local encoded=Encode(data,api.kind)
            if not encoded then return end
            local response=table.concat({"A",nonce,api.kind,me.guid,from,encoded},"|")
            local suffix=""
            if nonce:sub(1,15)=="s1-e2-r1-u1-d1-" and Int(data.duelLevel,1,99999999) then
                suffix="|D"..data.duelLevel
                if #response+#suffix>237 then suffix="" end
            end
            local budget=237-#suffix
            local baseResponse=response
            local aggregate=EncodeCounts(data,nonce)
            if nonce:sub(1,3)=="s1-" then
                if aggregate then
                    local extra=response.."|"..aggregate
                    if #extra<=budget then
                        response=extra
                        if nonce:sub(1,6)=="s1-e2-" then
                            local detail=EncodeDetails(data.details)
                            if detail and #response+#detail+1<=budget then response=response.."|"..detail end
                        end
                    end
                end
            end
            if nonce:sub(1,9)=="s1-e2-r1-" then
                local rating=EncodeRating(data.rating)
                if not rating and data.rating==nil and data.unranked==true and nonce:sub(1,12)=="s1-e2-r1-u1-" then rating="U" end
                if rating then
                    local counts=aggregate or "-"
                    local detail=aggregate and EncodeDetails(data.details) or "-"
                    local extended=table.concat({baseResponse,counts,detail,rating},"|")
                    if #extended<=budget then response=extended
                    else
                        -- Optional detailed statistics must not crowd out rank.
                        extended=table.concat({baseResponse,counts,"-",rating},"|")
                        if #extended<=budget then response=extended end
                    end
                end
            end
            response=response..suffix
            if #response<=237 then pcall(api.send,response,sender) end
        elseif mode=="A" and (#fields==12 or #fields==13 and nonce:sub(1,3)=="s1-" or #fields==14 and nonce:sub(1,6)=="s1-e2-" or #fields==15 and nonce:sub(1,9)=="s1-e2-r1-") and Active(now) and pending and pending.nonce==nonce
            and from==session.peer.guid and to==session.me.guid and key==session.peer.key then
            local model=Decode(fields,api.kind)
            if not model then return end
            local stats,rating,unranked
            if #fields>=13 and not (#fields==15 and fields[13]=="-") then
                stats=DecodeCounts(fields[13],nonce);if not stats then return end
            end
            if #fields>=14 and not (#fields==15 and fields[14]=="-") then
                if not stats then return end
                stats.details=DecodeDetails(fields[14]);if not stats.details then return end
            end
            if #fields==15 then
                if fields[15]=="U" and nonce:sub(1,12)=="s1-e2-r1-u1-" then unranked=true
                else rating=DecodeRating(fields[15]);if not rating then return end end
            end
            if rating and rating.placed==0 then rating=nil;unranked=true end
            pending=nil
            received={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer=Copy(session.peer),appearance=model,duelLevel=duelLevel,stats=stats,rating=rating,unranked=unranked,expires=now+TTL}
            -- Only a validated reply populates this single session-local
            -- entry. No SavedVariables, refresh-on-read, or competitive evidence writes.
            local archived=Copy(received);archived.expires=nil
            cached={profile=archived,viewer=Copy(session.me),receivedAt=now,untilTime=now+CACHE_TTL}
            state="received";Evidence("profile_reply")
            return true
        end
    end
    function D.Snapshot()
        local now=Clock()
        Active(now)
        local remaining=received and session and math.max(0,math.min(received.expires,session.untilTime)-now) or nil
        local waitRemaining=pending and session and math.max(0,math.min(pending.deadline,session.untilTime)-now) or nil
        return {state=state,enabled=session~=nil,profile=Copy(received),remaining=remaining,
            peer=session and Copy(session.peer) or nil,waitRemaining=waitRemaining}
    end
    -- List rendering may ask about many IDs. Do not copy the receipt or
    -- consult the client unless the requested GUID matches the held receipt.
    -- This lookup never sends a packet.
    function D.HasReceipt(id)
        if not Guid(id) or not received or received.peer.guid~=id then return false end
        return Active(Clock()) and received~=nil and received.peer.guid==id
    end
    function D.ResourceCounts()
        return {pending=pending and 1 or 0,receipts=received and 1 or 0,sessions=session and 1 or 0,cached=cached and 1 or 0}
    end
    function D.CanCommunicate()
        local hadSession=session~=nil
        local now=Clock()
        local ok=Active(now)
        return now~=nil and api.available()==true,hadSession and not ok
    end
    return D
end
function P.NewSimulated(api)return Build(api) end
local function ReadProfile(compact)
    local preview=ns.CompetitivePreview
    if not preview or preview.IsActive() then return nil end
    local ok,result=pcall(function()
        local data=preview.Local()
        if not data or data.scope~="LOCAL" then return nil end
        local awards=ns.Achievements.Current(data)
        local showcase=ns.AchievementShowcase.Model(awards)
        local pins={}
        for _,id in ipairs(showcase.saved) do if showcase.byId[id] then pins[#pins+1]=id end end
        local personal=data.personal
        local stats=not data.storageReason and type(personal)=="table" and Counts(personal.wins,personal.losses,personal.unknown) or nil
        local report,unranked=ReadRankStatus(data)
        local duelLevel=data.duelLevel and data.duelLevel.level
        if compact then
            return {scope="LOCAL",guid=data.me,duelLevel=duelLevel,rating=report,unranked=unranked,stats=stats,
                levelXP=data.duelLevel and data.duelLevel.levelXP,nextLevelXP=data.duelLevel and data.duelLevel.nextLevelXP,
                appearance={pins=pins},showcase=showcase}
        end
        local titles=ns.DuelistTitles.Model(awards)
        local collections=ns.DuelistCollections.Model(awards,titles)
        return {duelLevel=duelLevel,rating=report,unranked=unranked,title=titles.equipped,background=collections.equipped.background,
            border=collections.equipped.border,effect=collections.equipped.effect,pins=pins,stats=stats,
            details=stats and not data.recordingDisabled and ReadDetails(data) or nil}
    end)
    return ok and result or nil
end
-- Read-only projection for our own character companion; no packet or cache.
function P.LocalSummary() return ReadProfile(true) end
-- Temporary design rehearsal. Both endpoints are private in-memory instances
-- of the real protocol; no live owner, transport, cache or evidence is used.
function P.NewInspectionPreview(identity,model,kind,home)
    if type(identity)~="table" or not Guid(identity.guid) or type(identity.fullName)~="string"
        or type(model)~="table" or (kind~="retail" and kind~="forever") then return nil end
    local peer=Copy(identity)
    if kind=="retail" and not peer.fullName:find("-",1,true) then
        if type(home)~="string" or home=="" then return nil end
        peer.fullName=peer.fullName.."-"..home
    end
    local viewer={guid="Player-0-00000000",fullName=kind=="retail" and "DuelistPreview-Preview" or "Duelist Preview"}
    local normalize=ns.OpponentDiscovery.NormalizeSender
    if peer.guid==viewer.guid or normalize(peer.fullName)==normalize(viewer.fullName) then return nil end
    local sample=Copy(model)
    sample.rating=sample.rating or {season=1,rating=1745,peak=1810,placed=1}
    sample.stats={wins=12,losses=8,unknown=1}
    sample.details={signedStreak=-2,bestStreak=4,worstStreak=3,averageDuration=72,fastest=18,longest=120,dailyWins=6,dailyDuels=9,rival=4,days=3}
    local a,b
    local function Endpoint(me,target,send,read)
        return Build({kind=kind,prefix="preview",now=function()return 100 end,
            home=function()return home end,identity=function(unit)return unit=="player" and me or target end,
            normalize=normalize,available=function()return true end,read=read,send=send})
    end
    a=Endpoint(viewer,peer,function(body) b.Receive(body,viewer.fullName);return true end)
    b=Endpoint(peer,viewer,function(body) a.Receive(body,peer.fullName);return true end,function()return sample end)
    if not a.RequestFor(peer.guid) then return nil end
    local snapshot=a.Snapshot()
    a.Stop();b.Stop()
    return snapshot.state=="received" and snapshot.profile and snapshot or nil
end
function P.InspectionPreview()
    if Call(InCombatLockdown)~=false then return nil end
    local identity=Call(ns.Group.ReadPlayerIdentity,"player")
    local model=ReadProfile()
    return P.NewInspectionPreview(identity,model,ns.Client.Kind(),Call(GetNormalizedRealmName))
end
local function Available()
    return ns.CompetitivePreview and not ns.CompetitivePreview.IsActive()
        and Call(InCombatLockdown)==false and ns.Communication.IsAvailable()==true
end
local live=Build({evidence=function(code) if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer",code) end end,
    kind=ns.Client.Kind(),now=function()return Call(GetTime)end,
    home=function()return Call(GetNormalizedRealmName)end,identity=ns.Group.ReadPlayerIdentity,
    normalize=ns.OpponentDiscovery.NormalizeSender,available=Available,read=ReadProfile,
    prefix=string.format("%x-%x",math.floor(Call(GetServerTime) or 0),math.floor((Call(GetTime) or 0)*1000)%4294967296),
    send=function(body,target)return ns.Communication.Send(TAG,body,"WHISPER",target)end})
local listeners={}
function P.Subscribe(fn)
    if type(fn)~="function" then return function()end end
    listeners[fn]=true
    return function()listeners[fn]=nil end
end
local function Notify()
    if not next(listeners) then return end
    for fn in pairs(listeners) do pcall(fn,live.Snapshot()) end
end
function P.Stop()live.Stop();Notify()end
P.Snapshot=live.Snapshot
P.HasReceipt=live.HasReceipt
P.HasCached=live.HasCached
P.Cached=live.Cached
P.CanRequest=live.CanRequest
function P.RequestFor(id,known)
    local ok,why=live.RequestFor(id,known)
    if ok or why~="Please wait before sending again." then Notify() end
    return ok,why
end
function P.CanCommunicate()
    local ok,ended=live.CanCommunicate()
    if ended then Notify() end
    return ok
end
function P.GetDiagnosticResources()
    local r=live.ResourceCounts();r.subscriptions=0
    for _ in pairs(listeners) do r.subscriptions=r.subscriptions+1 end
    return r
end
ns.Communication.Subscribe(TAG,function(body,channel,sender)
    -- Invalid, unrelated and repeated packets must not repaint an open
    -- profile or restart its UI timer. Notify only for an accepted reply.
    if channel=="WHISPER" and live.Receive(body,sender) then Notify() end
end)
local frame=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED"}) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent",function() P.Stop() end)
