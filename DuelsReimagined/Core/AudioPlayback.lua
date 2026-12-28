local _,ns=...
-- One owner for addon playback handles. Feature owners still choose cues,
-- enforce preferences and own their existing visual/timing lifecycles.
local A={};ns.AudioPlayback=A
local policies={
    interface={lane="interface",priority=1,seconds=1,fade=40},
    preview={lane="main",priority=1,seconds=10,fade=0,sample=true},
    -- Actual-position samples share the same priority/lane as Studio,
    -- but only their own lifecycle can stop their sound.
    countdownPreview={lane="main",priority=1,seconds=5,fade=0,sample=true},
    resultPreview={lane="main",priority=1,seconds=5.85,fade=0,sample=true},
    notificationPreview={lane="main",priority=1,seconds=10,fade=100,sample=true},
    notification={lane="main",priority=2,seconds=10,fade=100},
    rankReveal={lane="main",priority=2,seconds=7.5,fade=80},
    rankPreview={lane="main",priority=1,seconds=7.5,fade=80,sample=true},
    ceremonyPreview={lane="main",priority=1,seconds=4,fade=100,sample=true},
    ceremony={lane="main",priority=2,seconds=4,fade=100},
    countdown={lane="main",priority=3,seconds=1,fade=0},
    fight={lane="main",priority=3,seconds=5,fade=0},
    victory={lane="main",priority=3,seconds=5.85,fade=0},
    defeat={lane="main",priority=3,seconds=5.85,fade=0},
    warning={lane="alert",priority=1,seconds=2,fade=100},
    boundary={lane="alert",priority=2,seconds=5,fade=0},
}
local slots={}
-- Playback rejection is not proof of a missing file: client sound options,
-- channel availability and transient errors also affect the native API.
-- Bound retries in the existing owner, not in each individual feature.
local failures={}
local MAX_FAILURES,RETRY_SECONDS=64,30
local observed,rejected,suppressed=0,0,0
local function Increment(n)return math.min(1000000,n+1)end
local function Readable(value)
    if type(issecretvalue)~="function" then return true end
    local ok,secret=pcall(issecretvalue,value)
    return ok and not secret
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok and Readable(value) then return value end
end
local function Number(v)return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function Clock()
    local now=Read(GetTime)
    if Number(now) then return now end
end
local function FailureKey(fn,path,channel)
    if fn~=PlaySoundFile or not Readable(path) or not Readable(channel) or type(path)~="string"
        or #path==0 or #path>512 or type(channel)~="string" or #channel>32 then return nil end
    return path.."\0"..channel
end
local function RememberFailure(key,now)
    if not key or not now then return end
    local count,oldest,oldTime=0,nil,nil
    for k,v in pairs(failures)do
        if now>=v.untilTime or now<v.at then failures[k]=nil
        else
            count=count+1
            if not oldTime or v.at<oldTime then oldest,oldTime=k,v.at end
        end
    end
    if not failures[key] and count>=MAX_FAILURES and oldest then failures[oldest]=nil end
    failures[key]={at=now,untilTime=now+RETRY_SECONDS}
end
function A.GetMediaHealth()
    local now=Clock()
    local pending=0
    if now then
        for _,v in pairs(failures)do if now>=v.at and now<v.untilTime then pending=pending+1 end end
    end
    return {observed=observed,rejected=rejected,suppressed=suppressed,pending=pending}
end
function A.ClearMediaFailures()
    -- A changed media catalogue gets one fresh opportunity. Totals remain
    -- session evidence; no new native calls, timers or playback are started.
    failures={}
end
local function Active(entry)
    if not entry then return false end
    if entry.handle then
        local playing=Read(C_Sound and C_Sound.IsPlaying,entry.handle)
        if type(playing)~="boolean" then playing=Read(IsSoundHandlePlaying,entry.handle) end
        if type(playing)=="boolean" then return playing end
    end
    -- Older clients and handle-less playback use a bounded estimate, not
    -- an additional timer, and never query secret values as plain numbers.
    local now=Clock()
    return not now or not entry.expires or now<entry.expires
end
local function Stop(entry,except,fade)
    if entry and entry.limitTimer then
        local timer=entry.limitTimer;entry.limitTimer=nil
        pcall(timer.Cancel,timer)
    end
    if entry and entry.handle and entry.handle~=except and type(StopSound)=="function" then
        pcall(StopSound,entry.handle,fade or policies[entry.owner].fade)
    end
end
-- Only standalone Studio samples and explicitly bounded custom sounds need
-- a deadline here; the existing world effects retain their lifecycle timers.
-- Identity, not the numerical native handle, protects replacement sounds.
local function ArmLimit(lane,entry,duration)
    if not entry.handle or type(StopSound)~="function" or
        not C_Timer or type(C_Timer.NewTimer)~="function" then return end
    local ok,timer=pcall(C_Timer.NewTimer,duration,function()
        if slots[lane]~=entry then return end
        entry.limitTimer=nil;slots[lane]=nil;Stop(entry)
    end)
    if ok and timer then entry.limitTimer=timer end
end
function A.GetDiagnosticResources()
    local timers=0
    for _,entry in pairs(slots)do if entry.limitTimer then timers=timers+1 end end
    return {timers=timers}
end
function A.Stop(owner,fade)
    local policy=policies[owner]
    local entry=policy and slots[policy.lane]
    if entry and entry.owner==owner then
        -- Only result presentation may supply its exit duration. Other
        -- features and cancellation keep their existing stopping policies.
        local result=owner=="victory" or owner=="defeat" or owner=="resultPreview"
        fade=result and Number(fade) and math.max(0,math.min(1000,fade)) or nil
        slots[policy.lane]=nil;Stop(entry,nil,fade)
    end
end
function A.HasHandle(owner)
    local policy=policies[owner]
    local entry=policy and slots[policy.lane]
    return entry~=nil and entry.owner==owner and entry.handle~=nil
end
function A.CanPlay(owner)
    local policy=policies[owner]
    if not policy then return false end
    local entry=slots[policy.lane]
    if entry and policies[entry.owner].priority>policy.priority and Active(entry) then return false end
    if (policy.sample or owner=="notification" or owner=="ceremony" or owner=="rankReveal") and Active(slots.alert) then return false end
    return true
end
function A.Play(owner,fn,path,channel,seconds,bounded)
    if type(fn)~="function" or not A.CanPlay(owner) then return false end
    local policy=policies[owner]
    local key=FailureKey(fn,path,channel)
    local stamp=key and Clock()
    local prior=key and failures[key]
    -- Only nonessential interface feedback is rate-limited. Live duel,
    -- warning, notification and deliberate preview cues may recover on
    -- their next legitimate request. A rejection never proves missing media.
    if owner=="interface" and prior and stamp and stamp>=prior.at and stamp<prior.untilTime then
        suppressed=Increment(suppressed);return false
    end
    local ok,played,handle=pcall(fn,path,channel)
    if key then observed=Increment(observed) end
    if not ok or not Readable(played) or played~=true then
        if key and (not ok or (Readable(played) and played==false)) then
            rejected=Increment(rejected);if owner=="interface" then RememberFailure(key,stamp) end
        end
        return false
    end
    if key then failures[key]=nil end
    if not Readable(handle) or not Number(handle) then handle=nil end
    local now=Clock()
    -- Result originals include clips slightly longer than ten seconds.
    -- Only the preview/result owners may use that longer bound. The
    -- world result still fades through its existing visual lifecycle.
    local limit=(owner=="preview" or owner=="victory" or owner=="defeat" or owner=="resultPreview") and 12 or 10
    local duration=Number(seconds) and math.max(.05,math.min(limit,seconds)) or policy.seconds
    local old=slots[policy.lane]
    local entry={owner=owner,handle=handle,expires=now and now+duration or nil}
    slots[policy.lane]=entry
    Stop(old,handle)
    if owner=="preview" or bounded==true then ArmLimit(policy.lane,entry,duration) end
    -- An alert can interrupt a preview/celebration, but it never cuts a
    -- real countdown, fight or result. Interface feedback has its own lane.
    if policy.lane=="alert" then
        local primary=slots.main
        if primary and (policies[primary.owner].sample or primary.owner=="notification" or primary.owner=="ceremony" or primary.owner=="rankReveal") then
            slots.main=nil;Stop(primary,handle)
        end
    end
    return true
end
