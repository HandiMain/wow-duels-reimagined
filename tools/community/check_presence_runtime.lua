-- Retail/Forever addon detection: local mocks only, no real peers or WoW.
local function Check(value, msg) if not value then error(msg, 2) end end
local frames, timerQueue, outbound = {}, {}, {}
local now = 100
local HIDDEN = {}
issecretvalue = function(value) return value == HIDDEN end
GetTime = function() return now end
IsInInstance = function() return false, "none" end
C_Timer = { After = function(delay, callback)
    timerQueue[#timerQueue + 1] = { at = now + delay, call = callback }
end }
local function Advance(seconds)
    now = now + seconds
    local waiting, fired = timerQueue, {}
    timerQueue = {}
    for _, timer in ipairs(waiting) do
        if timer.at <= now then fired[#fired + 1] = timer.call
        else timerQueue[#timerQueue + 1] = timer end
    end
    for _, fn in ipairs(fired) do fn() end
end
CreateFrame = function()
    local frame = { handlers={}, events={} }
    function frame:RegisterEvent(name) self.events[name] = true end
    function frame:SetScript(name, fn) self.handlers[name] = fn end
    frames[#frames + 1] = frame
    return frame
end
local registerCount, registerResult, sendResult = 0, 0, 0
C_ChatInfo = {
    RegisterAddonMessagePrefix = function(prefix)
        registerCount = registerCount + 1
        Check(prefix == "DuelsReimagined", "one owned addon prefix")
        return registerResult
    end,
    SendAddonMessage = function(prefix, message, channel,target)
        outbound[#outbound + 1] = { prefix=prefix, message=message, channel=channel,target=target }
        return sendResult
    end,
}
Enum = { SendAddonMessageResult={ Success=0 },
    AddOnRestrictionType={ Chat=5 } }
local locked = false
C_RestrictedActions = { IsAddOnRestrictionActive = function()
    return locked
end }
GetAddOnMetadata = function() return nil end
local mine = {unit="player", name="Alpha", fullName="Alpha-Home",
    guid="GUID-A", online=true, isLeader=false}
local beta = {unit="party1", name="Beta", fullName="Beta-Other",
    guid="GUID-B", online=true, isLeader=true}
local gamma = {unit="party2", name="Gamma", fullName="Gamma-Else",
    guid="GUID-C", online=true, isLeader=false}
local group = {mode="solo", complete=true, stale=false, members={mine}}
local groupListeners = {}
local G = {
    GetSnapshot = function() return group end,
    Subscribe = function(fn)
        groupListeners[#groupListeners + 1] = fn
        return function() end
    end,
}
UnitIsUnit = function(a, b) return a == b end
UnitGUID = function(unit) return unit == "player" and "GUID-A" or nil end
local ns = { Group=G, Client={IsRetail=function() return true end,
    IsSupported=function() return true end} }
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Communication.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/UpdateNotices.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Presence.lua"))("DuelsReimagined",ns)
Check(#frames == 2, "one communication frame and one restriction-event frame")
local Comm, Presence = ns.Communication, ns.Presence
local commFrame, presenceFrame = frames[1], frames[2]
local function Message(payload, sender, channel, prefix)
    commFrame.handlers.OnEvent(commFrame,"CHAT_MSG_ADDON",
        prefix or Comm.PREFIX,payload,channel or "PARTY",sender)
end
local function SetGroup(mode, members, complete)
    group = {mode=mode, complete=complete ~= false, members=members or {}}
    for _, fn in ipairs(groupListeners) do fn(group) end
end
local callbacks = 0
local disconnect = Presence.Subscribe(function(s)
    callbacks = callbacks + 1
    if s.members[1] then s.members[1].name = "tampered" end
end)
Check(Presence.GetSnapshot().mode == "solo", "solo snapshot")
Check(#outbound == 0, "solo must never send presence messages")
SetGroup("party",{mine,beta})
Check(#outbound == 1 and outbound[1].message == "P1|H|?"
    and outbound[1].channel == "PARTY", "party hello with unknown version")
Check(registerCount == 1, "prefix registered once")
local snap = Presence.GetSnapshot()
Check(snap.complete and #snap.members == 2, "presence wraps shared roster")
Check(snap.members[1].status == "self" and snap.members[1].name == "Alpha",
    "self must not be marked a remote peer")
Check(snap.members[2].status == "checking", "sent request is not a confirmed peer")
Check(snap.members[2].version == nil, "do not invent an addon version")
Check(snap.transport == "ready", "transport reported ready")

Message("P1|A|1.2.3","Stranger-Realm")
Message("P1|A|1.2.3","Beta-Other","GUILD")
Message("P1|A|1.2.3","Beta-Other","PARTY","WrongPrefix")
Message("P1|A|1.2.3",HIDDEN)
Message("P1|A|invalid|extra","Beta-Other")
Check(Presence.GetSnapshot().members[2].status == "checking",
    "untrusted or malformed messages never confirm presence")
Message("P1|A|1.2.3","Beta-Other")
snap = Presence.GetSnapshot()
Check(snap.members[2].status == "confirmed"
    and snap.members[2].version == "1.2.3", "roster-bound version confirmation")
Check(snap.members[2].name == "Beta", "caller cannot mutate stored roster")

local before = #outbound
Message("P1|H|1.2.4","Beta-Other")
Check(#outbound == before + 1 and outbound[#outbound].message == "P1|A|?",
    "hello must generate one bounded answer")
before = #outbound
Message("P1|H|1.2.4","Beta-Other")
Check(#outbound == before, "repeated hello must be throttled")
Check(Presence.GetSnapshot().members[2].version == "1.2.4",
    "valid new reported version replaces old version")
Advance(9)
Check(Presence.GetSnapshot().members[2].status == "confirmed",
    "expiry must not clear confirmed users")
Check(not Presence.CheckNow(), "manual recheck respects cooldown")
Advance(7)
Check(Presence.CheckNow(), "manual recheck succeeds after cooldown")

local copy = Presence.GetSnapshot()
Message("P1|A|1.2.4-dev","Beta-Other")
Check(Presence.GetSnapshot().members[2].version=="1.2.4" and Presence.GetSnapshot().members[2].channel=="dev","dev channel is distinct from release")
Message("P1|A|1.2.4-beta","Beta-Other")
Check(Presence.GetSnapshot().members[2].channel=="beta","channel-only change is observed")
Message("P1|A|1.2.4-release","Beta-Other")
Check(Presence.GetSnapshot().members[2].channel=="release","explicit peer release claim")
Message("P1|A|1.2.4","Beta-Other")
Check(Presence.GetSnapshot().members[2].channel=="unknown","legacy version cannot imply release")
copy.members[2].version = "mutated"
Check(Presence.GetSnapshot().members[2].version == "1.2.4",
    "presence snapshots must be detached")
local others = {unit="party1", name="Beta", fullName="Beta-DifferentRealm",
    guid="GUID-D", online=true}
SetGroup("party",{mine,others})
snap = Presence.GetSnapshot()
Check(snap.members[2].status ~= "confirmed",
    "replacement with same short name may not inherit confirmation")
Message("P1|A|1.2.4","Beta-Other")
Check(Presence.GetSnapshot().members[2].status ~= "confirmed",
    "departed sender is not current group member")

SetGroup("party",{mine,beta,gamma})
Message("P1|A|2.1.0","Gamma-Else")
Check(Presence.GetSnapshot().members[3].status == "confirmed",
    "three-member group presence")
gamma.online = false
SetGroup("party",{mine,beta,gamma})
Check(Presence.GetSnapshot().members[3].status == "offline",
    "offline group member is not current confirmation")
gamma.online = true
SetGroup("party",{mine,beta,gamma})
Check(Presence.GetSnapshot().members[3].status == "confirmed",
    "same member may recover live session confirmation")
SetGroup("solo",{mine})
Check(#Presence.GetSnapshot().members == 1 and #outbound >= 2,
    "solo group transition clears roster")
SetGroup("party",{mine,beta})
Check(Presence.GetSnapshot().members[2].status ~= "confirmed",
    "new party session must not retain old confirmations")

locked = true
Advance(20)
before = #outbound
local sent, why = Presence.CheckNow()
Check(not sent and why == "restricted" and #outbound == before,
    "chat restriction blocks sending without fabricating a result")
Check(Presence.GetSnapshot().transport == "restricted",
    "UI can explain restriction without claiming addon absent")
locked = false
sendResult = 11
sent, why = Comm.Send("P1", "H|?", "PARTY")
Check(not sent and why == "refused", "refused Blizzard result is not a success")
sendResult = 0
local unblocked = Presence.CheckNow()
Check(unblocked == true, "failed attempt never starts cooldown")
Check(#outbound > before, "transport recovers after restrictions")
before = callbacks
SetGroup("raid",{mine,beta})
Check(callbacks > before, "raid roster refreshes existing subscribers")
Check(Presence.GetSnapshot().mode == "raid", "raid mode supported")
Advance(16)
Check(Presence.CheckNow(), "raid check after cooldown")
Check(outbound[#outbound].channel == "RAID", "raid check uses RAID channel")
Message("P1|A|3.0","Beta-Other","PARTY")
Check(Presence.GetSnapshot().members[2].status ~= "confirmed",
    "cross-channel messages are refused")
Message("P1|A|3.0","Beta-Other","RAID")
Check(Presence.GetSnapshot().members[2].status == "confirmed",
    "raid replies are accepted")

disconnect()
before = callbacks
SetGroup("solo",{mine})
Check(callbacks == before, "unsubscribe prevents future changes")
SetGroup("unknown",{},false)
Check(#Presence.GetSnapshot().members == 0
    and Presence.GetSnapshot().complete == false,
    "incomplete roster cannot leak stale confirmations")
print("Addon communication and presence runtime contracts: PASS")

-- Direct traffic shares the transport but cannot cross group protocol routes.
local n=#outbound
Check(not Comm.Send("P1","H|?","WHISPER","Beta-Other"),"group tag cannot whisper")
Check(not Comm.Send("D1","probe","PARTY"),"discovery cannot broadcast")
Check(not Comm.Send("D1","probe","WHISPER"),"missing target rejected")
Check(#outbound==n,"invalid routes did not send")
Check(Comm.Send("D1","probe","WHISPER","Beta-Other"),"direct send supported by mock")
Check(outbound[#outbound].target=="Beta-Other","exact target forwarded")
local count=0
Comm.Subscribe("D1",function()count=count+1 end)
Message("D1|reply","Beta-Other","PARTY")
Message("D1|reply","Beta-Other","WHISPER")
Check(count==1,"only direct message delivered")
locked=true
Message("D1|reply","Beta-Other","WHISPER")
Check(count==1 and not Comm.Send("D1","probe","WHISPER","Beta-Other"),"restricted direct messages blocked")
locked=false
print("Direct message routing contracts: PASS")

-- 12.1.7/1.60.1: trial and veteran accounts may not send addon messages.
local originalSend=C_ChatInfo.SendAddonMessage
local beforeTrial=#outbound
IsTrialAccount=function()return true end
local allowed,reason=Comm.IsAvailable()
Check(not allowed and reason=="restricted","trial transport must not advertise ready")
Check(not Comm.Send("P1","H|?","PARTY") and not Comm.Send("D1","probe","WHISPER","Beta-Other"),"trial group/direct send blocked")
IsTrialAccount=function()return false end
IsVeteranTrialAccount=function()return true end
Check(not Comm.IsAvailable() and not Comm.Send("P1","H|?","PARTY"),"veteran trial restricted")
IsVeteranTrialAccount=function()return HIDDEN end
Check(not Comm.IsAvailable(),"secret account restriction fails closed")
IsVeteranTrialAccount=function()error("account API unavailable")end
Check(not Comm.IsAvailable(),"failed account query fails closed")
IsVeteranTrialAccount=function()return false end
Check(#outbound==beforeTrial,"no packets sent during restriction")
C_ChatInfo.SendAddonMessage=nil
Check(not Comm.IsAvailable(),"missing send API not advertised ready")
C_ChatInfo.SendAddonMessage=originalSend
sendResult=HIDDEN
Check(not Comm.Send("D1","probe","WHISPER","Beta-Other"),"secret send result is not success")
sendResult=0
Check(Comm.Send("D1","probe","WHISPER","Beta-Other"),"normal transport recovers")
print("Retail 12.1.7 account and transport restrictions: PASS")

-- Cancellation and classified outcomes preserve the legacy transport contract.
local modernTimers={}
C_Timer.NewTimer=function(delay,callback)
    local t={call=callback,cancelled=false}
    function t:Cancel()self.cancelled=true end
    modernTimers[#modernTimers+1]=t
    return t
end
Advance(20)
SetGroup("party",{mine,beta})
Check(#modernTimers==1 and Presence.GetDiagnosticResources().timers==1,"one active presence expiry")
local old=modernTimers[1]
SetGroup("solo",{mine})
Check(old.cancelled and Presence.GetDiagnosticResources().timers==0,"leaving roster cancels expiry")
old.call()
Check(Presence.GetDiagnosticResources().timers==0,"late expiry cannot affect new generation")
Advance(20)
SetGroup("party",{mine,beta})
Message("P1|A|4.0","Beta-Other")
Check(Presence.GetSnapshot().members[2].status=="confirmed","new roster confirms")
presenceFrame.handlers.OnEvent(presenceFrame,"PLAYER_ENTERING_WORLD")
Check(Presence.GetSnapshot().members[2].status~="confirmed","world transition clears old peer evidence")
Check(modernTimers[2].cancelled,"world transition cancels old expiry")
Enum.SendAddonMessageResult.AddonMessageThrottle=12
sendResult=12
local ok,why,detail=Comm.Send("D1","probe","WHISPER","Beta-Other")
Check(not ok and why=="refused" and detail=="AddonMessageThrottle","explicit throttle category, legacy refusal unchanged")
Check(Comm.GetSendDiagnostics().AddonMessageThrottle==1,"bounded category counter")
sendResult=0

-- A malformed native sender must not reach any feature callback. Keep
-- valid surname/realm and UTF-8 routes intact, on both client profiles.
do
    local previousRetail=ns.Client.IsRetail
    local delivered=0
    local stop=Comm.Subscribe("D1",function(body,channel,sender)
        Check(body=="safe" and channel=="WHISPER","valid body unchanged")
        Check(sender=="Beta-Other" or sender=="Beta Moon" or sender=="Élan-Realm","valid native route unchanged")
        delivered=delivered+1
    end)
    local before=#outbound
    for _,retail in ipairs({true,false})do
        ns.Client.IsRetail=function()return retail end
        local n=delivered
        for _,sender in ipairs({"",string.rep("x",161),"Beta|Other","Beta\nOther","Beta\000Other",HIDDEN})do
            Message("D1|safe",sender,"WHISPER")
            Check(not Comm.Send("D1","safe","WHISPER",sender),"same malformed outbound address refused")
        end
        Check(delivered==n and #outbound==before,"malformed addresses never dispatched or sent")
        Message("D1|safe",retail and "Beta-Other" or "Beta Moon","WHISPER")
        Message("D1|safe","Élan-Realm","WHISPER")
        Check(delivered==n+2,"valid client names preserved")
    end
    stop();ns.Client.IsRetail=previousRetail
    local previous=ns.Diagnostics
    local records={}
    ns.Diagnostics={Record=function(kind,detail)records[#records+1]={kind,detail}end}
    local detach=Comm.Subscribe("D1",function()error("PRIVATE_PACKET_AND_PLAYER")end)
    Message("D1|PRIVATE_PACKET_AND_PLAYER","PrivateSender-Realm","WHISPER")
    Check(#records==1 and records[1][1]=="Communication callback"
        and records[1][2]=="Protocol D1 callback failed","transport diagnostic strips identity/payload/error")
    detach();ns.Diagnostics=previous
end
print("Transport native address and callback privacy: PASS (both client profiles, invalid/secret routes, unchanged valid addresses, sanitized error)")
