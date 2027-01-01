local _, ns = ...

-- One shared animation driver. It runs only while at least one value changes.
local Motion = {}
ns.Motion = Motion

local driver = CreateFrame("Frame")
local active = {}
local tickKeys,tickTweens={},{}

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

-- Only failures enter diagnostics. The existing bounded incident ledger
-- groups repeats; neither raw callback errors nor animation keys are retained.
local function Report(owner,stage,err)
    local evidence=ns.DeveloperEvidence
    local message="Shared animation / "..stage
    if evidence and evidence.DescribeAnimationFailure then
        local ok,value=pcall(evidence.DescribeAnimationFailure,owner,stage,err)
        if ok and type(value)=="string" then message=value end
    end
    local diagnostics=ns.Diagnostics
    if diagnostics and diagnostics.Record then
        pcall(diagnostics.Record,"Animation callback",message)
    elseif evidence and evidence.RecordIncident then
        pcall(evidence.RecordIncident,"Animation callback",message)
    end
end
local function Failed(key,tween,owner,cleanup,err,stage,detached)
    -- A callback may replace its own animation before failing. Never retire
    -- the replacement or run the old owner's cleanup against that new work.
    local owned=active[key]==tween and (tween~=nil or detached)
    if owned then active[key]=nil end
    Report(owner,stage,err)
    if owned and type(cleanup)=="function" then
        local ok,cleanupError=pcall(cleanup,key)
        if not ok then Report(owner,"cleanup",cleanupError) end
    end
end
local function Invoke(key,tween,value,sample,stage)
    local ok,result
    if sample and tween.owner then ok,result=pcall(sample,tween.owner,tween.apply,key,value)
    else ok,result=pcall(tween.apply,key,value) end
    if not ok then Failed(key,tween,tween.owner,tween.cleanup,result,stage,false) end
    return ok,result
end
local function Immediate(key,apply,value,owner,cleanup)
    local ok,err=pcall(apply,key,value)
    if not ok then Failed(key,nil,owner,cleanup,err,"immediate",true) end
    if not next(active) then SetProfiledUpdate(nil) end
    if not ok then return false end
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
                tween.elapsed=tween.elapsed+elapsed
                local due=tween.elapsed+(tween.carry or 0)
                if due>=tween.interval or Reduced() then
                    -- Opt-in frame pacing. Preserve fractional deadlines without
                    -- double-counting elapsed time or replaying a stalled frame.
                    if tween.carry then
                        -- Advance by one even step above the target rate. On
                        -- slower clients consume the entire frame in one pass.
                        tween.carry=elapsed<tween.interval and math.max(0,due-tween.interval) or 0
                    end
                    local dt=math.min(.1,due-(tween.carry or 0));tween.elapsed=0
                    local ok,keep=Invoke(key,tween,dt,sample,"watch")
                    if ok and keep==false and active[key]==tween then active[key]=nil end
                end
            elseif tween.loop then
                if Reduced() then
                    active[key]=nil
                    local ok,result
                    if sample and tween.owner then ok,result=pcall(sample,tween.owner,tween.apply,key,.35)
                    else ok,result=pcall(tween.apply,key,.35) end
                    if not ok then Failed(key,nil,tween.owner,tween.cleanup,result,"loop",true) end
                else
                    tween.elapsed=(tween.elapsed+elapsed)%tween.duration
                    Invoke(key,tween,tween.elapsed/tween.duration,sample,"loop")
                end
            else
                tween.elapsed=tween.elapsed+elapsed
                local progress=math.min(1,tween.elapsed/tween.duration)
                local value=tween.from+(tween.to-tween.from)*Smooth(progress)
                Invoke(key,tween,value,sample,"value")
                if progress>=1 and active[key]==tween then active[key]=nil end
            end
        end
    end
    if not next(active) then SetProfiledUpdate(nil) end
end

-- Optional cleanup is called only on failure, never on a normal stop,
-- completion or retarget. Owners retain responsibility for their resources.
function Motion.Value(key,from,target,duration,apply,owner,cleanup)
    if not key or type(apply)~="function" then return end
    if active[key] then active[key]=nil end
    if Reduced() then duration=0 end
    if not duration or duration<=0 or math.abs(from-target)<.001 then
        return Immediate(key,apply,target,owner,cleanup)
    end
    active[key]={from=from,to=target,duration=duration,elapsed=0,apply=apply,owner=owner,cleanup=cleanup}
    SetProfiledUpdate(Tick)
end
function Motion.Loop(key,duration,apply,owner,cleanup)
    if not key or type(apply)~="function" or type(duration)~="number" or duration<=0 then return end
    if Reduced() then
        Motion.Stop(key);return Immediate(key,apply,.35,owner,cleanup)
    end
    local old=active[key]
    if old and old.loop and old.apply==apply and old.duration==duration then return end
    local tween={loop=true,elapsed=0,duration=duration,apply=apply,owner=owner,cleanup=cleanup}
    active[key]=tween
    local ok=Invoke(key,tween,0,nil,"start")
    SetProfiledUpdate(next(active) and Tick or nil)
    if not ok then return false end
end
function Motion.Watch(key,interval,apply,owner,cleanup,pace)
    if not key or type(apply)~="function" or type(interval)~="number" or interval<1/60 then return end
    if Reduced() then Motion.Stop(key);return end
    if active[key] and active[key].watch then return end
    active[key]={watch=true,interval=interval,elapsed=0,apply=apply,owner=owner,cleanup=cleanup,
        carry=pace and 0 or nil}
    SetProfiledUpdate(Tick)
end
local function ApplyAlpha(region,value)
    region:SetAlpha(value)
end
function Motion.Fade(region,target,duration)
    if not region then return end
    if Reduced() then duration=0 end
    Motion.Value(region,region:GetAlpha(),target,duration,ApplyAlpha)
end
function Motion.Stop(region,value)
    if active[region] then active[region]=nil end
    if value~=nil then region:SetAlpha(value) end
    if not next(active) then SetProfiledUpdate(nil) end
end
function Motion.HasActive(key)return active[key]~=nil end
function Motion.GetRuntimeState()
    local count=0
    for _ in pairs(active) do count=count+1 end
    return {active=count,driver=driver:GetScript("OnUpdate")~=nil}
end
