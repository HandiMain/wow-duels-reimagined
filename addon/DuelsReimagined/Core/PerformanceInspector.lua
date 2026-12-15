local _,ns=...
-- Session-only, opt-in measurement of explicitly registered addon scripts.
-- No global hooks, network, persistent data, or idle sampling driver.
local P={};ns.PerformanceInspector=P
local entries,session={},nil
local stoppedObserver
local MAX_ENTRIES,MAX_ROWS,MAX_SPIKES,SECONDS=32,128,64,60
local function Plain(v)
    if type(issecretvalue)=="function" then local ok,s=pcall(issecretvalue,v);if not ok or s then return nil end end
    return v
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...);if ok then return Plain(v)end
end
local function Number(v)return type(v)=="number" and v==v and v>=0 and v<math.huge and v or nil end
-- Forever/older clients may return nil (or 1) rather than a boolean.
local function CombatState()
    if type(InCombatLockdown)~="function" then return nil end
    local ok,v=pcall(InCombatLockdown)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local readable,secret=pcall(issecretvalue,v);if not readable or secret then return nil end
    end
    return v~=false and v~=nil
end
local function Clock()return Number(Read(debugprofilestop))end
local function Now()return Number(Read(GetTime))end
-- Read only. Never stop, restart, step or force the shared collector.
local function Heap()return Number(Read(collectgarbage,"count"))end
local function HeapAdd(row,delta)
    row.heapSamples=(row.heapSamples or 0)+1
    if delta>0 then row.heapUp=(row.heapUp or 0)+delta
    elseif delta<0 then
        row.heapDown=(row.heapDown or 0)-delta
        row.heapDrops=(row.heapDrops or 0)+1
    end
end
local function Get(e)
    local ok,fn=pcall(e.frame.GetScript,e.frame,e.script)
    local safety=ns.RuntimeSafety
    if not ok or not safety or not safety.Accessible(fn) or (fn~=nil and type(fn)~="function") then return nil,false end
    return fn,true
end
local function Set(e,fn)return pcall(e.frame.SetScript,e.frame,e.script,fn)end
local function Forget(e)e.wrapper,e.original,e.token=nil,nil,nil end
local function Restore(e)
    if not e.wrapper then return true end
    local current,readable=Get(e)
    -- An unreadable slot is not evidence that the owner's script changed.
    if not readable then return false end
    if current==e.wrapper and not Set(e,e.original) then return false end
    Forget(e);return true
end
local function Row(s,key,owner)
    local r=s.rows[key]
    if not r then
        if s.rowCount>=MAX_ROWS then key="Other events";r=s.rows[key] end
        if not r then
            r={name=key,owner=owner,calls=0,total=0,self=0,peak=0,errors=0}
            s.rows[key]=r;s.rowCount=s.rowCount+1
        end
    end
    return r
end
local function Add(r,ms,own,ok)
    r.calls=r.calls+1;r.total=r.total+ms;r.self=r.self+own;r.peak=math.max(r.peak,ms)
    if not ok then r.errors=r.errors+1 end
end
local function Measure(e,fn,...)
    local s=session
    if not s or not s.active then return fn(...)end
    local heap0
    if s.heapAvailable then heap0=Heap() end
    local t0=Clock()
    if not t0 then s.missing=s.missing+1;return fn(...)end
    local parent=s.current
    local call={child=0};s.current=call
    local phase
    if not parent then
        local combat=CombatState()
        phase=combat==true and "Combat" or combat==false and "Out of combat" or "Unknown combat state"
    end
    -- Native frame script return values are not consumed. Preserve failures:
    -- never swallow them or store their text (which may include player data).
    local ok,err=pcall(fn,...)
    local t1=Clock();s.current=parent
    local heap1
    if heap0 then heap1=Heap() end
    if t1 and t1>=t0 and session==s then
        local ms=t1-t0;local own=math.max(0,ms-call.child)
        if parent then parent.child=parent.child+ms end
        local event=e.script=="OnEvent" and Plain(select(2,...)) or nil
        local name=e.owner.." / "..e.script
        if type(event)=="string" and #event<=64 and event:match("^[A-Z][A-Z0-9_]+$")then name=e.owner.." / "..event end
        local row=Row(s,name,e.owner)
        Add(row,ms,own,ok)
        local owner=s.owners[e.owner]
        if not owner then owner={name=e.owner,calls=0,total=0,self=0,peak=0,errors=0};s.owners[e.owner]=owner end
        Add(owner,ms,own,ok)
        if heap0 and heap1 then
            local delta=heap1-heap0
            HeapAdd(row,delta);HeapAdd(owner,delta)
            -- Only outermost observations form the session total. Nested
            -- handler intervals overlap and must never be summed as bytes.
            if not parent then HeapAdd(s,delta) end
        else
            s.heapMissing=s.heapMissing+1
        end
        if phase then
            local r=s.phases[phase] or {calls=0,total=0};s.phases[phase]=r
            r.calls=r.calls+1;r.total=r.total+ms
        end
        if ms>=2 then
            s.spikeTotal=s.spikeTotal+1
            s.spikes[(s.spikeTotal-1)%MAX_SPIKES+1]={name=name,ms=ms,own=own}
        end
    else s.missing=s.missing+1 end
    if not ok then error(err,0)end
    -- Watch callbacks use their first return value to retire themselves.
    -- Native frame script return values are still ignored as before.
    if e.script=="Animation" then return err end
end
local animationOwners={}
for _,owner in ipairs({"Countdown Effects","Confrontation Effects","Duel Result Effects","Cinematic Camera",
    "Notification Effects","Studio Preview","Living Surfaces","Studio Accent","Spectator Intro","Tournament Ceremony"})do
    animationOwners[owner]={owner=owner,script="Animation"}
end
local function SampleAnimation(owner,fn,key,value)
    local e=animationOwners[owner]
    if e then return Measure(e,fn,key,value) end
    return fn(key,value)
end
-- Motion reads this once per active driver tick. No timing calls, wrappers,
-- per-callback records, or new driver when a recording is not running.
function P.GetAnimationSampler()
    if session and session.active then return SampleAnimation end
end
local function Install(e,fn)
    if not fn then if not Set(e,nil)then return false end;Forget(e);return true end
    -- A refused restore must not retain an entire completed report or
    -- measure a later recording through a stale wrapper.
    local token=session.token
    local wrapped=function(...)
        if not session or not session.active or session.token~=token then return fn(...)end
        return Measure(e,fn,...)
    end
    if not Set(e,wrapped)then return false end
    e.original,e.wrapper,e.token=fn,wrapped,token;return true
end
function P.Register(frame,script,owner)
    if not frame or type(owner)~="string" or (script~="OnEvent" and script~="OnUpdate")then return nil end
    for _,e in ipairs(entries)do if e.frame==frame and e.script==script then return e end end
    if #entries>=MAX_ENTRIES then return nil end
    local e={frame=frame,script=script,owner=owner};entries[#entries+1]=e;return e
end
-- Use only at the two dynamic script owners' existing assignment sites.
-- While off, the actual handler is installed directly, not a trampoline.
function P.Bind(frame,script,owner,fn)
    local e=P.Register(frame,script,owner)
    if not e then return frame:SetScript(script,fn)end
    if session and session.active then
        if e.original==fn and e.wrapper and e.token==session.token and Get(e)==e.wrapper then return end
        if Install(e,fn)then return end
        session.bindFailures=session.bindFailures+1
    end
    local result=frame:SetScript(script,fn)
    Forget(e);return result
end
function P.IsActive()return session~=nil and session.active==true end
function P.HasReport()return session~=nil end
-- UI scope counters exist only inside the current recording. No player data.
function P.RecordRefresh(key,metric,value)
    local s=session;if not s or not s.active then return end
    s.refresh=s.refresh or {}
    local row=s.refresh[key] or {};s.refresh[key]=row
    row[metric]=(row[metric] or 0)+value
    if metric=="milliseconds" then row.peak=math.max(row.peak or 0,value)end
end
function P.SetStoppedObserver(fn)stoppedObserver=type(fn)=="function" and fn or nil end
function P.Stop(reason)
    local s=session
    if not s or not s.active then return false,"No active recording."end
    s.active=false;s.finished=Now();s.reason=reason=="limit" and "60-second limit" or "Stopped manually"
    if s.timer then pcall(s.timer.Cancel,s.timer);s.timer=nil end
    for _,e in ipairs(entries)do
        -- Retain the identity of a wrapper that could not be removed.
        -- Never overwrite any newer script installed by its owner.
        if not Restore(e) then s.restoreFailures=s.restoreFailures+1 end
    end
    if stoppedObserver then pcall(stoppedObserver)end
    return true,"Recording finished. Open Recording Report to inspect the results."
end
function P.Start()
    if P.IsActive()then return false,"Recording already active."end
    if ns.Diagnostics and ns.Diagnostics.IsRunning and ns.Diagnostics.IsRunning()then return false,"Finish the scan first."end
    if CombatState()~=false then return false,"Start recording outside combat."end
    local now=Now()
    if not now or not Clock() or not C_Timer or type(C_Timer.NewTimer)~="function"then return false,"Timing API unavailable on this client."end
    local s={active=true,token={},started=now,rows={},owners={},phases={},rowCount=0,spikes={},spikeTotal=0,missing=0,bindFailures=0,restoreFailures=0,installed=0}
    s.heapAvailable=Heap()~=nil;s.heapMissing=0
    session=s
    for _,e in ipairs(entries)do
        -- Retry cleanup before measuring this slot again; never wrap a
        -- previous recording's still-installed wrapper.
        if not Restore(e) then s.bindFailures=s.bindFailures+1
        else
            local fn,readable=Get(e)
            if not readable then s.bindFailures=s.bindFailures+1
            elseif fn then
                if Install(e,fn)then s.installed=s.installed+1 else s.bindFailures=s.bindFailures+1 end
            end
        end
    end
    if s.installed==0 then P.Stop();return false,"No eligible handlers available."end
    local ok,t=pcall(C_Timer.NewTimer,SECONDS,function()if session==s and s.active then P.Stop("limit")end end)
    if not ok or not t then P.Stop();return false,"Recording timer unavailable."end
    s.timer=t
    return true,"Recording for 60 seconds. Close Diagnostics and play; reopen to stop or copy the report."
end
local function Sorted(map)
    local out={};for _,r in pairs(map)do out[#out+1]=r end
    table.sort(out,function(a,b)if a.self==b.self then return a.name<b.name end;return a.self>b.self end)
    return out
end
-- Read-only projection of an existing explicitly started recording.
-- Registration names are code-owned; the export layer still allowlists them.
function P.GetDiagnosticSummary()
    local s=session
    if not s then return {state="not_recorded",registered=#entries} end
    local owners={}
    for i,r in ipairs(Sorted(s.owners))do
        if i>32 then break end
        owners[i]={name=r.name,calls=r.calls,total=r.total,self=r.self,peak=r.peak,errors=r.errors,heapSamples=r.heapSamples or 0,heapUp=r.heapUp or 0,heapDown=r.heapDown or 0,heapDrops=r.heapDrops or 0}
    end
    return {state=s.active and "recording" or "stopped",registered=#entries,installed=s.installed,
        missing=s.missing,bindFailures=s.bindFailures,restoreFailures=s.restoreFailures,spikes=s.spikeTotal,owners=owners,
        heapAvailable=s.heapAvailable,heapSamples=s.heapSamples or 0,heapUp=s.heapUp or 0,heapDown=s.heapDown or 0,heapDrops=s.heapDrops or 0,heapMissing=s.heapMissing or 0}
end
function P.Report()
    local s=session
    if not s then return "No performance recording yet. Click Record 60s."end
    local span=math.max(0,(s.finished or Now() or s.started)-s.started)
    local lines={"PERFORMANCE INSPECTOR | LOCAL / "..(s.active and "RECORDING" or "STOPPED"),
        string.format("Elapsed: %.1fs | %s | Registered scripts: %d | Initially timed: %d",span,s.active and "Active" or s.reason,#entries,s.installed),
        "Measured addon callbacks only; not total addon CPU. Inclusive time includes nested calls; own time subtracts timed children. Timing overhead is included. Named animation rows cover driver updates only; immediate draws and unlabelled transitions remain outside those rows.",
        "No player names, event arguments, or error messages collected.",
        string.format("Unavailable readings: %d | Bind failures: %d | Restore failures: %d",s.missing,s.bindFailures,s.restoreFailures),
        "", "SYSTEMS — calls | own total ms | inclusive total ms | avg inclusive ms | peak ms | errors"}
    local function Line(r)
        return string.format("%s: %d | %.3f | %.3f | %.3f | %.3f | %d",r.name,r.calls,r.self,r.total,r.total/math.max(1,r.calls),r.peak,r.errors)
    end
    for _,r in ipairs(Sorted(s.owners))do lines[#lines+1]=Line(r)end
    if not next(s.owners)then lines[#lines+1]="No eligible callbacks observed."end
    lines[#lines+1]="";lines[#lines+1]="COMBAT CONTEXT — outermost observed callbacks, not duel-only time"
    for _,key in ipairs({"Combat","Out of combat","Unknown combat state"})do
        local r=s.phases[key];if r then lines[#lines+1]=string.format("%s: %d callbacks | %.3f ms | %.3f ms/callback",key,r.calls,r.total,r.total/r.calls)end
    end
    lines[#lines+1]="";lines[#lines+1]="HANDLERS / EVENTS — same units as above"
    for _,r in ipairs(Sorted(s.rows))do lines[#lines+1]=Line(r)end
    lines[#lines+1]="";lines[#lines+1]=string.format("SPIKES >= 2 ms — %d observed; last %d retained",s.spikeTotal,math.min(s.spikeTotal,MAX_SPIKES))
    for i=0,math.min(s.spikeTotal,MAX_SPIKES)-1 do
        local r=s.spikes[(s.spikeTotal-1-i)%MAX_SPIKES+1]
        lines[#lines+1]=string.format("%s: %.3f ms (own %.3f ms)",r.name,r.ms,r.own)
    end
    lines[#lines+1]="";lines[#lines+1]="LUA HEAP — inclusive net changes (KiB), NOT allocated bytes"
    lines[#lines+1]="Shared Lua heap; includes nested work and instrumentation. Negative changes may indicate collection. Do not sum overlapping owner or handler intervals; no leak conclusion."
    if not s.heapAvailable then lines[#lines+1]="Heap count unavailable; CPU recording unaffected."
    else
        local function HeapLine(r)
            return string.format("%s: %d samples | +%.3f KiB | -%.3f KiB | %d decreases",r.name or "Outermost intervals",r.heapSamples or 0,r.heapUp or 0,r.heapDown or 0,r.heapDrops or 0)
        end
        lines[#lines+1]=HeapLine(s)..string.format(" | unavailable callback readings: %d",s.heapMissing)
        for _,r in ipairs(Sorted(s.owners))do lines[#lines+1]=HeapLine(r)end
        lines[#lines+1]="HANDLER HEAP — overlapping intervals"
        for _,r in ipairs(Sorted(s.rows))do lines[#lines+1]=HeapLine(r)end
    end
    lines[#lines+1]="";lines[#lines+1]="UI REFRESH — sampled scoped presentation only"
    local keys={};for key in pairs(s.refresh or {})do keys[#keys+1]=key end;table.sort(keys)
    if #keys==0 then lines[#lines+1]="No instrumented refresh activity observed."end
    for _,key in ipairs(keys)do
        local r=s.refresh[key]
        local timing=r.milliseconds~=nil and string.format("total %.3f ms | peak %.3f ms",r.milliseconds,r.peak or 0) or "timing not sampled"
        lines[#lines+1]=string.format("%s: requests %d | executed %d | combined %d | hidden %d | cancelled %d | unchanged %d | partial %d | full %d | rows painted %d | rows skipped %d | layouts skipped %d | %s | errors %d",key,r.requested or 0,r.actual or 0,r.coalesced or 0,r.hidden or 0,r.cancelled or 0,r.unchanged or 0,r.partial or 0,r.full or 0,r.rowsPainted or 0,r.rowsSkipped or 0,r.layoutSkipped or 0,timing,r.errors or 0)
    end
    lines[#lines+1]="";lines[#lines+1]="Use existing Performance / Sample Memory / Full Scan for native aggregate CPU, cached memory and resource counts. Timers, unregistered scripts and secure hooks are not separately attributed. Reload discards recording."
    return table.concat(lines,"\n")
end
