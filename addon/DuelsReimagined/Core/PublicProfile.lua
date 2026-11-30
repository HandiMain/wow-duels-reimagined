local _,ns=...
-- Private, target-bound profile transport rehearsal. No progression or storage writes.
local P={};ns.PublicProfile=P
local SESSION,WAIT,TTL,GAP,CACHE_TTL=600,8,60,3,300
local TAG="V1"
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
local function Build(api)
    local D={}
    local session,pending,received,cached
    local state,seq,lastRequest,lastReply="off",0,-math.huge,-math.huge
    local function Clock()
        local n=api.now()
        if type(n)=="number" and n==n and n>=0 and n<math.huge then return n end
    end
    local function Identity(unit)
        local p=api.identity(unit)
        if type(p)~="table" or not Guid(p.guid) or type(p.fullName)~="string" then return end
        local route=p.fullName
        if api.kind=="retail" and not route:find("-",1,true) then
            local home=api.home();if type(home)~="string" or home=="" then return end
            route=route.."-"..home
        end
        local key=api.normalize(route)
        if key then return {guid=p.guid,route=route,key=key} end
    end
    -- A target change ends all communication but retains one previously
    -- accepted receipt for display only. Explicit stop clears both.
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
        local me,peer=Identity("player"),Identity("target")
        if not me or not peer or me.guid~=session.me.guid or peer.guid~=session.peer.guid
            or me.key~=session.me.key or peer.key~=session.peer.key then
            if not me or me.guid~=session.me.guid or me.key~=session.me.key then D.Stop()
            else D.EndTargetSession() end
            return false
        end
        if pending and now>=pending.deadline then pending=nil;state="no_reply" end
        if received and now>=received.expires then received=nil;if state=="received" then state="expired" end end
        return true
    end
    function D.Start()
        D.Stop()
        local now,me,peer=Clock(),Identity("player"),Identity("target")
        if not now or not me or not peer or me.guid==peer.guid or me.key==peer.key or not api.available() then
            return false,"Target the other tester outside combat and stop any solo simulation."
        end
        session={me=me,peer=peer,untilTime=now+SESSION};state="ready"
        return true,"Private profile test enabled for the current target (10 minutes)."
    end
    function D.Request()
        local now=Clock()
        if not Active(now) then return false,"Enable the private profile test on both accounts first." end
        if pending or now-lastRequest<GAP then return false,"A request is pending or cooling down." end
        seq=seq+1
        local nonce=api.prefix.."-"..seq
        if not Token(nonce,40) then return false,"Request identity unavailable." end
        local msg=table.concat({"R",nonce,api.kind,session.me.guid,session.peer.guid},"|")
        lastRequest=now;received=nil
        pending={nonce=nonce,deadline=now+WAIT};state="checking"
        if not api.send(msg,session.peer.route) then pending=nil;state="refused";return false,"Blizzard did not accept the request." end
        return true,"Profile requested. Check status after the reply."
    end
    -- Explicit player clicks only; never start a session, switch targets,
    -- or issue another packet while an exact request/receipt is current.
    function D.CanRequest(id)
        if not Guid(id) or not session or session.peer.guid~=id then return false end
        return Active(Clock()) and session.peer.guid==id
    end
    function D.RequestFor(id)
        if not D.CanRequest(id) then return false,"No private test session for this player." end
        if pending then return true,"Profile request pending." end
        if received then return true,"Profile already received." end
        return D.Request()
    end
    function D.Receive(body,sender)
        local now=Clock()
        body,sender=Plain(body),Plain(sender)
        if type(body)~="string" or #body>237 or body:find("%c") or type(sender)~="string" or not Active(now) then return end
        if api.normalize(sender)~=session.peer.key then return end
        local fields={}
        for field in (body.."|"):gmatch("([^|]*)|") do fields[#fields+1]=field end
        local mode,nonce,client,from,to=unpack(fields)
        if not Token(nonce,40) or client~=api.kind or from~=session.peer.guid or to~=session.me.guid then return end
        if mode=="R" and #fields==5 then
            -- Opt-in is independent of viewing and of the temporary session.
            -- Check before reading progression or constructing a reply.
            if Call(api.canShare)~=true then return end
            if now-lastReply<GAP then return end
            lastReply=now
            local data=api.read()
            local encoded=Encode(data,api.kind)
            if not encoded then return end
            local response=table.concat({"A",nonce,api.kind,session.me.guid,session.peer.guid,encoded},"|")
            if #response<=237 then api.send(response,sender) end
        elseif mode=="A" and #fields==12 and pending and pending.nonce==nonce then
            local model=Decode(fields,api.kind)
            if not model then return end
            pending=nil
            received={scope="PRIVATE_TEST",source="PEER_REPORTED",peer=Copy(session.peer),appearance=model,expires=now+TTL}
            -- Only a validated reply populates this single session-local
            -- entry. No SavedVariables, refresh-on-read, or rank data.
            local archived=Copy(received);archived.expires=nil
            cached={profile=archived,viewer=Copy(session.me),receivedAt=now,untilTime=now+CACHE_TTL}
            state="received"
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
        local ok=Active(Clock())
        return ok,hadSession and not ok
    end
    return D
end
function P.NewSimulated(api)return Build(api) end
local function ReadProfile()
    local preview=ns.CompetitivePreview
    if not preview or preview.IsActive() then return nil end
    local ok,result=pcall(function()
        local data=preview.Local()
        if not data or data.scope~="LOCAL" then return nil end
        local awards=ns.Achievements.Current(data)
        local titles=ns.DuelistTitles.Model(awards)
        local collections=ns.DuelistCollections.Model(awards,titles)
        local showcase=ns.AchievementShowcase.Model(awards)
        local pins={}
        for _,id in ipairs(showcase.saved) do if showcase.byId[id] then pins[#pins+1]=id end end
        return {title=titles.equipped,background=collections.equipped.background,
            border=collections.equipped.border,effect=collections.equipped.effect,pins=pins}
    end)
    return ok and result or nil
end
function P.IsSharingEnabled()
    return ns.Settings~=nil and Call(ns.Settings.Get,"shareDuelistProfile")==true or false
end
local function Available()
    return ns.CompetitivePreview and not ns.CompetitivePreview.IsActive()
        and Call(InCombatLockdown)==false and ns.Communication.IsAvailable()==true
end
local live=Build({kind=ns.Client.Kind(),now=function()return Call(GetTime)end,
    home=function()return Call(GetNormalizedRealmName)end,identity=ns.Group.ReadPlayerIdentity,
    normalize=ns.OpponentDiscovery.NormalizeSender,available=Available,read=ReadProfile,
    canShare=P.IsSharingEnabled,
    prefix=tostring(math.floor(Call(GetServerTime) or 0)).."-"..tostring(math.floor((Call(GetTime) or 0)*1000)),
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
function P.Start()
    local ok,why=live.Start()
    if ok and not P.IsSharingEnabled() then
        why=why.." Your own profile is private; enable Share my Duelist Profile (test) in Options to reply."
    end
    Notify();return ok,why
end
function P.Stop()live.Stop();Notify()end
function P.Request()local ok,why=live.Request();Notify();return ok,why end
P.Snapshot=live.Snapshot
P.HasReceipt=live.HasReceipt
P.HasCached=live.HasCached
P.Cached=live.Cached
P.CanRequest=live.CanRequest
function P.RequestFor(id)local ok,why=live.RequestFor(id);Notify();return ok,why end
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
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_TARGET_CHANGED","PLAYER_REGEN_DISABLED"}) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_TARGET_CHANGED" then live.EndTargetSession();Notify()
    else P.Stop() end
end)
function P.Command(command)
    if command=="on" then return P.Start()
    elseif command=="off" then P.Stop();return true,"Private profile test disabled."
    elseif command=="request" then return P.Request()
    elseif command=="open" then
        local ui=ns.CompetitiveUI
        local s=live.Snapshot()
        if s.peer and ui and ui.OpenPlayerCard and ui.OpenPlayerCard(s.peer.guid) then
            return true,"Opened your test partner's profile."
        end
        return false,"Enable a private profile test with your target first."
    elseif command=="view" then
        local ui=ns.CompetitiveUI
        if ui and ui.OpenPrivateProfile and ui.OpenPrivateProfile() then
            return true,"Showing the received private-test profile."
        end
        return false,"No current profile reply. Request the profile first."
    elseif command=="cached" then
        local ui=ns.CompetitiveUI
        if ui and ui.OpenCachedProfile and ui.OpenCachedProfile() then
            return true,"Showing the last received test profile (not live)."
        end
        return false,"No cached test profile available."
    elseif command=="status" then
        local s=live.Snapshot();local a=s.profile and s.profile.appearance
        if a then
            return true,"PRIVATE TEST / PEER REPORTED: title="..(a.title or "none").."; background="..a.background
                .."; border="..a.border.."; effect="..a.effect.."; showcase="..(#a.pins>0 and table.concat(a.pins,", ") or "empty")
        end
        return true,"Private profile test: "..s.state..(P.IsSharingEnabled() and " | Sharing permitted during test." or " | Sharing off.")
    end
    return false,"Use /duels profile test on, open, request, status, view, cached or off."
end
