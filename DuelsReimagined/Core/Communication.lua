local _, ns = ...

-- Duels Reimagined's single addon-message transport owner for BOTH clients.
-- Presence and future gameplay protocols share this prefix and this event.
local Comm = {}
ns.Communication = Comm
Comm.PREFIX = "DuelsReimagined"

local receivers = {}
local registered = false
local sendStats={}
local function SendResult(ok,reason,detail)
    local key=detail or reason or "accepted"
    sendStats[key]=math.min(1000000000,(sendStats[key] or 0)+1)
    return ok,reason,detail
end
-- Session-only, fixed categories; never retain packet contents or identities.
function Comm.GetSendDiagnostics()
    local result={}
    for k,v in pairs(sendStats) do result[k]=v end
    return result
end

local Readable=ns.RuntimeSafety.Accessible
-- Both native address boundaries use the same bounded text contract.
-- Do not normalize here: individual protocols own sender/roster identity.
local function Address(v)
    return Readable(v) and type(v)=="string" and #v>=1 and #v<=160
        and not v:find("[%c|]")
end

function Comm.Register()
    if registered then return true end
    local c = C_ChatInfo
    if not c or type(c.RegisterAddonMessagePrefix) ~= "function" then
        return false
    end
    local ok, result = pcall(c.RegisterAddonMessagePrefix, Comm.PREFIX)
    -- The modern enum returns 0 for success and 1 for already registered.
    -- Older clients may return true or nil.
    registered = ok and Readable(result) and (result == nil or result == true
        or result == 0 or result == 1)
    return registered
end

local function ChatRestricted()
    local restrictions = C_RestrictedActions
    local kind = Enum and Enum.AddOnRestrictionType
    if restrictions and kind and kind.Chat ~= nil and
        type(restrictions.IsAddOnRestrictionActive) == "function" then
        local ok, active = pcall(restrictions.IsAddOnRestrictionActive, kind.Chat)
        if not ok or not Readable(active) then return true end
        if active then return true end
    end
    -- Retail's active arena/BG chat restrictions can reject addon messages;
    -- never even attempt a presence handshake in that environment.
    if ns.Client and ns.Client.IsRetail and ns.Client.IsRetail()
        and type(IsInInstance) == "function" then
        local ok, inside, kindOfInstance = pcall(IsInInstance)
        if not ok or not Readable(inside) or not Readable(kindOfInstance) then
            return true
        end
        if inside and (kindOfInstance == "arena" or kindOfInstance == "pvp") then
            return true
        end
    end
    return false
end

-- Retail 12.1.7 and Forever 1.60.1 prohibit outgoing addon messages
-- on Starter and Veteran trial accounts. Use public account predicates;
-- never send a test packet to discover whether a restriction is active.
local function TrialRestricted()
    for _,name in ipairs({"IsTrialAccount","IsVeteranTrialAccount"}) do
        local fn=_G[name]
        if type(fn)=="function" then
            local ok,value=pcall(fn)
            if not ok or not Readable(value) then return true end
            if value==true then return true end
            if value~=false and value~=nil then return true end
        end
    end
    return false
end

local function ContextAvailable()
    if ns.Client and ns.Client.IsSupported and not ns.Client.IsSupported() then
        return false, "unsupported"
    end
    if TrialRestricted() or ChatRestricted() then return false, "restricted" end
    if not C_ChatInfo or type(C_ChatInfo.SendAddonMessage)~="function" then
        return false, "unavailable"
    end
    return true
end

-- Pure status query: never registers a prefix or sends a test packet.
function Comm.GetAvailability()
    local ok,why=ContextAvailable()
    if not ok then return false,why end
    if not registered then return false,"not_registered" end
    return true
end
function Comm.IsAvailable()
    local ok,why=ContextAvailable()
    if not ok then return false,why end
    if not Comm.Register() then return false,"unavailable" end
    return true
end

-- Message tags are uppercase letters plus a numeric protocol revision,
-- for example P1 (presence) or a future W1 (retail War Games).
function Comm.GetDiagnosticResources()
    local n=0
    for _,callbacks in pairs(receivers) do
        for _ in pairs(callbacks) do n=n+1 end
    end
    return {subscriptions=n}
end
function Comm.Subscribe(tag, callback)
    if type(tag) ~= "string" or not tag:match("^[A-Z]%d$") or
        type(callback) ~= "function" then return function() end end
    local callbacks = receivers[tag]
    if not callbacks then callbacks = {}; receivers[tag] = callbacks end
    callbacks[callback] = true
    return function() callbacks[callback] = nil end
end

-- Whisper protocols are individually gated; tournament registration is
-- private-test only, with a current group-bound sender/recipient adapter.
local function ChannelAllowed(tag,channel)
    if tag=="U1" then return channel=="WHISPER" or channel=="GUILD" end
    if tag=="D1" then return channel=="WHISPER" end
    if tag=="J1" then return false end -- obsolete private-test protocol
    if tag=="J2" then return channel=="WHISPER" and ns.DualReview and ns.DualReview.CanCommunicate() end
    if tag=="X1" then return false end -- obsolete private-test protocol
    if tag=="X2" then return channel=="WHISPER" and ns.ShowdownSession and ns.ShowdownSession.CanCommunicate() end
    if tag=="V1" then return false end -- obsolete private-test protocol
    if tag=="V2" then return channel=="WHISPER" and ns.PublicProfile and ns.PublicProfile.CanCommunicate() end
    if tag=="B1" then return channel=="WHISPER" and ns.TournamentSpectator and ns.TournamentSpectator.CanCommunicate() end
    if tag=="T1" then return false end -- obsolete private-test protocol
    if tag=="T2" then
        return channel=="WHISPER" and ns.TournamentSession and ns.TournamentSession.CanCommunicate()
    end
    if tag=="W1" then
        return channel=="WHISPER" and ns.WarGames and ns.WarGames.CanCommunicate()
    end
    if tag=="A1" or tag=="R1" or tag=="S1" then
        return channel=="WHISPER" and ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.CanCommunicate()
    end
    return channel=="PARTY" or channel=="RAID"
end
function Comm.Send(tag, body, channel, target)
    if not Readable(tag) or not Readable(body) or not Readable(channel) or
        type(tag) ~= "string" or not tag:match("^[A-Z]%d$") or
        type(body) ~= "string" or type(channel) ~= "string" or
        not ChannelAllowed(tag,channel) or
        #tag + #body + 1 > 240 then return false, "invalid" end
    if channel=="WHISPER" then
        if not Address(target) then return false,"invalid_target" end
    elseif target~=nil then return false,"invalid_target" end
    local allowed, reason = Comm.IsAvailable()
    if not allowed then return SendResult(false,reason) end
    local fn = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if type(fn) ~= "function" then return false, "unavailable" end
    local ok, result
    if channel=="WHISPER" then
        ok,result=pcall(fn,Comm.PREFIX,tag.."|"..body,channel,target)
    else
        ok,result=pcall(fn,Comm.PREFIX,tag.."|"..body,channel)
    end
    if not ok then return SendResult(false,"refused","api_error") end
    if not Readable(result) then return SendResult(false,"refused","unreadable_result") end
    local outcomes = Enum and Enum.SendAddonMessageResult
    local success = outcomes and outcomes.Success or 0
    if result ~= nil and result ~= true and result ~= success then
        local detail="rejected"
        if outcomes then
            for _,name in ipairs({"AddonMessageThrottle","Throttle","InvalidTarget","InvalidChatType","NotInGroup","NotInRaid","InvalidPrefix","ChatRestricted"}) do
                if outcomes[name]~=nil and result==outcomes[name] then detail=name;break end
            end
        end
        return SendResult(false,"refused",detail)
    end
    -- Success means only Blizzard accepted the outgoing request, NOT that
    -- another player received or answered it.
    return SendResult(true)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent", function(_, event, prefix, payload, channel, sender)
    if event == "PLAYER_ENTERING_WORLD" then
        Comm.Register()
        return
    end
    if not Readable(prefix) or not Readable(payload) or
        not Readable(channel) or not Address(sender) or
        prefix ~= Comm.PREFIX or type(payload) ~= "string" or
        #payload > 240 or type(channel) ~= "string" then return end
    local tag, body = payload:match("^([A-Z]%d)|(.+)$")
    if not tag or not ChannelAllowed(tag,channel) then return end
    if channel=="WHISPER" and ChatRestricted() then return end
    local callbacks = receivers[tag]
    if not callbacks then return end
    -- Freeze dispatch so subscription changes do not alter this iteration.
    local batch={}
    for fn in pairs(callbacks) do batch[#batch+1]=fn end
    for _,fn in ipairs(batch) do
        if callbacks[fn] then
        -- A bad feature cannot disable the whole message transport.
        local ok, err = pcall(fn, body, channel, sender)
        if not ok and ns.Diagnostics and ns.Diagnostics.Record then
            -- Do not retain raw packets or sender identities in diagnostics.
            pcall(ns.Diagnostics.Record,"Communication callback","Protocol "..tag.." callback failed")
        end
        end
    end
end)

if ns.PerformanceInspector then ns.PerformanceInspector.Register(frame,"OnEvent","Communication") end
