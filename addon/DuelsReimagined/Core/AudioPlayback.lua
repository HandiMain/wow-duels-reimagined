local _,ns=...
-- One owner for addon playback handles. Feature owners still choose cues,
-- enforce preferences and own their existing visual/timing lifecycles.
local A={};ns.AudioPlayback=A
local policies={
    interface={lane="interface",priority=1,seconds=1,fade=40},
    preview={lane="main",priority=1,seconds=10,fade=0},
    notification={lane="main",priority=2,seconds=10,fade=100},
    countdown={lane="main",priority=3,seconds=1,fade=0},
    fight={lane="main",priority=3,seconds=5,fade=0},
    victory={lane="main",priority=3,seconds=5.85,fade=0},
    defeat={lane="main",priority=3,seconds=5.85,fade=0},
    warning={lane="alert",priority=1,seconds=2,fade=100},
    boundary={lane="alert",priority=2,seconds=5,fade=0},
}
local slots={}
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
local function Stop(entry,except)
    if entry and entry.handle and entry.handle~=except and type(StopSound)=="function" then
        pcall(StopSound,entry.handle,policies[entry.owner].fade)
    end
end
function A.Stop(owner)
    local policy=policies[owner]
    local entry=policy and slots[policy.lane]
    if entry and entry.owner==owner then
        slots[policy.lane]=nil;Stop(entry)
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
    if (owner=="preview" or owner=="notification") and Active(slots.alert) then return false end
    return true
end
function A.Play(owner,fn,path,channel,seconds)
    if type(fn)~="function" or not A.CanPlay(owner) then return false end
    local policy=policies[owner]
    local ok,played,handle=pcall(fn,path,channel)
    if not ok or not Readable(played) or played~=true then return false end
    if not Readable(handle) or not Number(handle) then handle=nil end
    local now=Clock()
    local duration=Number(seconds) and math.max(.05,math.min(10,seconds)) or policy.seconds
    local old=slots[policy.lane]
    slots[policy.lane]={owner=owner,handle=handle,expires=now and now+duration or nil}
    Stop(old,handle)
    -- An alert can interrupt a preview/celebration, but it never cuts a
    -- real countdown, fight or result. Interface feedback has its own lane.
    if policy.lane=="alert" then
        local primary=slots.main
        if primary and (primary.owner=="preview" or primary.owner=="notification") then
            slots.main=nil;Stop(primary,handle)
        end
    end
    return true
end
