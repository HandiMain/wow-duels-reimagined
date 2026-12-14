local _, ns = ...

-- One shared animation driver. It runs only while at least one value changes.
local Motion = {}
ns.Motion = Motion

local driver = CreateFrame("Frame")
local active = {}
local tickKeys,tickTweens={},{}

-- Reduced-motion behavior uses our existing single
-- tween owner. Never create a second animator or a permanent polling loop.
Motion.Presets = { quick = 0.12, normal = 0.17, gentle = 0.22 }
function Motion.Duration(kind)
    return Motion.Presets[kind] or Motion.Presets.normal
end
local function Reduced()
    return ns.Settings and ns.Settings.Get("reduceMotion") == true
end

local function Smooth(p)
    return p * p * (3 - 2 * p)
end

local function SetProfiledUpdate(fn)
    if ns.PerformanceInspector then return ns.PerformanceInspector.Bind(driver,"OnUpdate","Animations",fn) end
    return driver:SetScript("OnUpdate",fn)
end
local function Tick(_, elapsed)
    local profiler=ns.PerformanceInspector
    local sample=profiler and profiler.GetAnimationSampler and profiler.GetAnimationSampler()
    -- Completion callbacks may start, retarget or stop any animation.
    -- Snapshot identities before invoking callbacks; never mutate a table
    -- while Lua 5.1's next() is traversing it. Reuse the scratch arrays.
    local count=0
    for key,tween in pairs(active) do
        count=count+1;tickKeys[count]=key;tickTweens[count]=tween
    end
    for i=1,count do
        local key,tween=tickKeys[i],tickTweens[i]
        tickKeys[i],tickTweens[i]=nil,nil
        if active[key]==tween then
        if tween.watch then
            -- A bounded presentation observer shares this driver. It owns
            -- neither input events nor a second animation clock.
            tween.elapsed=tween.elapsed+elapsed
            if tween.elapsed>=tween.interval or Reduced() then
                local dt=math.min(.1,tween.elapsed);tween.elapsed=0
                local keep
                if sample and tween.owner then keep=sample(tween.owner,tween.apply,key,dt)
                else keep=tween.apply(key,dt) end
                if keep==false and active[key]==tween then active[key]=nil end
            end
        elseif tween.loop then
            if Reduced() then
                active[key]=nil
                if sample and tween.owner then sample(tween.owner,tween.apply,key,.35)
                else tween.apply(key,.35) end
            else
                tween.elapsed=(tween.elapsed+elapsed)%tween.duration
                if sample and tween.owner then sample(tween.owner,tween.apply,key,tween.elapsed/tween.duration)
                else tween.apply(key,tween.elapsed/tween.duration) end
            end
        else
            tween.elapsed = tween.elapsed + elapsed
            local progress = math.min(1, tween.elapsed / tween.duration)
            local value = tween.from + (tween.to - tween.from) * Smooth(progress)
            if sample and tween.owner then sample(tween.owner,tween.apply,key,value)
            else tween.apply(key,value) end
            if progress >= 1 and active[key] == tween then
                active[key] = nil
            end
        end
        end
    end
    if not next(active) then SetProfiledUpdate( nil) end
end

-- Numeric interpolation for shared components such as sliding toggles.
-- Retargeting a value replaces its existing tween, never stacks a second one.
function Motion.Value(key, from, target, duration, apply, owner)
    if not key or type(apply) ~= "function" then return end
    if active[key] then active[key] = nil end
    -- Reduced motion snaps movement/slider transitions; opacity fades are
    -- still handled as brief fades in Motion.Fade.
    if Reduced() then duration = 0 end
    if not duration or duration <= 0 or math.abs(from - target) < 0.001 then
        apply(key, target)
        if not next(active) then SetProfiledUpdate( nil) end
        return
    end

    local tween = { from = from, to = target, duration = duration,
        elapsed = 0, apply = apply, owner = owner }
    active[key] = tween
    SetProfiledUpdate( Tick)
end

-- A visible cosmetic owns one repeating phase, not a second driver.
function Motion.Loop(key,duration,apply,owner)
    if not key or type(apply)~="function" or type(duration)~="number" or duration<=0 then return end
    if Reduced() then
        Motion.Stop(key);apply(key,.35);return
    end
    local old=active[key]
    if old and old.loop and old.apply==apply and old.duration==duration then return end
    active[key]={loop=true,elapsed=0,duration=duration,apply=apply,owner=owner}
    apply(key,0)
    SetProfiledUpdate(next(active) and Tick or nil)
end

-- Only while a caller has an active, visible interaction. Returning false
-- retires the watch. No per-surface OnUpdate or repeating native timer.
function Motion.Watch(key,interval,apply,owner)
    if not key or type(apply)~="function" or type(interval)~="number" or interval<1/60 then return end
    if Reduced() then Motion.Stop(key);return end
    if active[key] and active[key].watch then return end
    active[key]={watch=true,interval=interval,elapsed=0,apply=apply,owner=owner}
    SetProfiledUpdate(Tick)
end

local function ApplyAlpha(region, value)
    region:SetAlpha(value)
end

function Motion.Fade(region, target, duration)
    if not region then return end
    -- Keep a tiny opacity transition for readability in reduced-motion mode.
    -- Callers retain their existing animations otherwise.
    if Reduced() then duration = 0 end
    Motion.Value(region, region:GetAlpha(), target, duration, ApplyAlpha)
end

function Motion.Stop(region, value)
    if active[region] then active[region] = nil end
    if value ~= nil then region:SetAlpha(value) end
    if not next(active) then SetProfiledUpdate( nil) end
end

-- Read-only diagnostic probe; never expose or alter the active tween table.
function Motion.HasActive(key)return active[key]~=nil end
function Motion.GetRuntimeState()
    local count=0
    for _ in pairs(active) do count=count+1 end
    return {active=count,driver=driver:GetScript("OnUpdate")~=nil}
end
