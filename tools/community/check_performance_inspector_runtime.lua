-- Pure mock: original script identity, nested inclusive/self time, bounded
-- automatic session, dynamic replacement, error propagation, privacy.
local ns={};local t,now,combat=0,0,false
debugprofilestop=function()return t end
GetTime=function()return now end
InCombatLockdown=function()return combat end
issecretvalue=function()return false end
local timer
C_Timer={NewTimer=function(seconds,fn)
    assert(seconds==60);timer={fn=fn,Cancel=function(self)self.cancelled=true end};return timer
end}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/PerformanceInspector.lua"))("DuelsReimagined",ns)
local P=ns.PerformanceInspector
local function Frame()
    return {scripts={},SetScript=function(self,k,v)self.scripts[k]=v end,GetScript=function(self,k)return self.scripts[k]end}
end
local a,b,c=Frame(),Frame(),Frame()
local inner=function()t=t+3 end
local outer=function()t=t+1;b.scripts.OnEvent(b,"UNIT_HEALTH","PRIVATE_NAME");t=t+2 end
a:SetScript("OnEvent",outer);b:SetScript("OnEvent",inner)
P.Register(a,"OnEvent","Outer");P.Register(b,"OnEvent","Inner")
assert(not P.IsActive() and a:GetScript("OnEvent")==outer)
combat=true;assert(not P.Start());combat=nil
local stopped=0;P.SetStoppedObserver(function()stopped=stopped+1 end)
assert(P.Start() and P.IsActive() and not P.Start())
a.scripts.OnEvent(a,"PLAYER_TARGET_CHANGED","PRIVATE_NAME")
local report=P.Report()
assert(report:find("Outer: 1 | 3.000 | 6.000",1,true))
assert(report:find("Inner: 1 | 3.000 | 3.000",1,true))
assert(not report:find("PRIVATE_NAME",1,true))
local tick=function()t=t+1 end
P.Bind(c,"OnUpdate","Dynamic",tick)
assert(c:GetScript("OnUpdate")~=tick);c.scripts.OnUpdate(c,.1)
P.Bind(c,"OnUpdate","Dynamic",nil);assert(not c:GetScript("OnUpdate"))
P.Bind(c,"OnUpdate","Dynamic",tick)
local bad=function()error("PRIVATE_ERROR")end
P.Bind(c,"OnUpdate","Dynamic",bad)
assert(not pcall(c.scripts.OnUpdate,c,.1));assert(not P.Report():find("PRIVATE_ERROR",1,true))
P.Bind(c,"OnUpdate","Dynamic",tick)
for i=1,100 do a.scripts.OnEvent(a,"PLAYER_TARGET_CHANGED")end
assert(P.Report():find("last 64 retained",1,true))
local replacement=function()end
a:SetScript("OnEvent",replacement)
now=60;timer.fn()
assert(not P.IsActive() and timer.cancelled and stopped==1)
assert(a:GetScript("OnEvent")==replacement and b:GetScript("OnEvent")==inner and c:GetScript("OnUpdate")==tick)
assert(P.Report():find("60-second limit",1,true))
combat=false;assert(P.Start());assert(P.Stop());assert(not P.IsActive() and stopped==2)
assert(a:GetScript("OnEvent")==replacement)
P.Bind(c,"OnUpdate","Dynamic",nil);assert(not c:GetScript("OnUpdate"))
print("Performance Inspector: PASS (off identity, nested timing, opt-in, auto stop, bounded spikes, error propagation, no payload retention)")

-- A failed restoration cannot cause nested wrappers or a stale recording
-- to participate in the next session. The original handler still runs.
local d,e=Frame(),Frame()
local calls=0
local original=function()calls=calls+1;t=t+4 end
d:SetScript("OnEvent",original);e:SetScript("OnEvent",original)
P.Register(d,"OnEvent","Restore retry");P.Register(e,"OnEvent","Unreadable slot")
local setD,getE=d.SetScript,e.GetScript
local denySet,denyGet=false,false
d.SetScript=function(self,k,v)
    if denySet then error("restore refused") end
    return setD(self,k,v)
end
e.GetScript=function(self,k)
    if denyGet then error("read refused")end
    return getE(self,k)
end
assert(P.Start())
local oldD,oldE=d:GetScript("OnEvent"),e:GetScript("OnEvent")
assert(oldD~=original and oldE~=original)
denySet,denyGet=true,true
assert(P.Stop() and not P.IsActive())
assert(P.Report():find("Restore failures: 2",1,true))
assert(d.scripts.OnEvent==oldD and e.scripts.OnEvent==oldE)
oldD(d,"UNIT_HEALTH");oldE(e,"UNIT_HEALTH")
assert(calls==2 and not P.Report():find("Restore retry: 1",1,true))
assert(P.Start())
assert(d.scripts.OnEvent==oldD and e.scripts.OnEvent==oldE)
assert(P.Report():find("Bind failures: 2",1,true))
oldD(d,"UNIT_HEALTH");oldE(e,"UNIT_HEALTH")
assert(calls==4 and not P.Report():find("Restore retry: 1",1,true))
-- A newer owner-installed script is never overwritten by retry cleanup.
local newer=function()calls=calls+10 end
denySet,denyGet=false,false
e:SetScript("OnEvent",newer)
assert(P.Stop())
assert(d:GetScript("OnEvent")==original and e:GetScript("OnEvent")==newer)
assert(P.Start())
d.scripts.OnEvent(d,"UNIT_HEALTH")
assert(calls==5 and P.Report():find("Restore retry: 1 | 4.000 | 4.000",1,true))
-- Late stale callbacks run the old original only, never the active probe.
oldD(d,"UNIT_HEALTH");assert(calls==6)
assert(P.Report():find("Restore retry: 1 | 4.000 | 4.000",1,true))
assert(P.Stop() and d:GetScript("OnEvent")==original and e:GetScript("OnEvent")==newer)
print("Performance Inspector restoration retry: PASS (refused writes, unreadable slots, stale callbacks, next recording and newer owner identity)")

-- Named animations share the existing recording and driver. In particular
-- a false watch return must still retire its owner, and child timing cannot
-- be counted again as the parent's own time.
local driver
CreateFrame=function()driver=Frame();return driver end
ns.Settings={Get=function()return false end}
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
local M=ns.Motion
assert(P.GetAnimationSampler()==nil)
assert(P.Start())
local key={}
M.Watch(key,1/30,function()t=t+3;return false end,"Studio Preview")
driver.scripts.OnUpdate(driver,.04)
assert(not M.HasActive(key) and not driver:GetScript("OnUpdate"))
local report=P.Report()
assert(report:find("Studio Preview: 1 | 3.000 | 3.000",1,true))
assert(report:find("Animations: 1 | 0.000 | 3.000",1,true))
M.Value(key,0,1,1,function()t=t+2 end,"Countdown Effects")
driver.scripts.OnUpdate(driver,1)
assert(P.Report():find("Countdown Effects: 1 | 2.000 | 2.000",1,true))
assert(not M.HasActive(key))
M.Watch(key,1/30,function()error("PRIVATE_ANIMATION_ERROR")end,"Studio Preview")
assert(pcall(driver.scripts.OnUpdate,driver,.04))
assert(not M.HasActive(key) and not driver:GetScript("OnUpdate"))
assert(not P.Report():find("PRIVATE_ANIMATION_ERROR",1,true))
M.Stop(key)
assert(P.Stop() and P.GetAnimationSampler()==nil)
M.Watch(key,1/30,function()return false end,"Studio Preview")
driver.scripts.OnUpdate(driver,.04)
assert(not M.HasActive(key) and not driver:GetScript("OnUpdate"))
print("Named animation profiling: PASS (off state, nested attribution, false watch return, isolated animation errors, idle cleanup)")

-- Controlled heap readings: no actual collector action is permitted.
local nativeGC=collectgarbage
local heap,reads,deny=100,0,false
collectgarbage=function(action)
    assert(action=="count","Profiler must never control garbage collection")
    reads=reads+1
    if deny then error("unavailable")end
    return heap
end
local f,g=Frame(),Frame()
f:SetScript("OnEvent",function()
    heap=heap+4;t=t+1;g.scripts.OnEvent(g,"UNIT_HEALTH");heap=heap+1;t=t+1
end)
g:SetScript("OnEvent",function()heap=heap-2;t=t+1 end)
P.Register(f,"OnEvent","Heap parent");P.Register(g,"OnEvent","Heap child")
assert(P.Start());f.scripts.OnEvent(f,"UNIT_HEALTH")
local data=P.GetDiagnosticSummary()
assert(data.heapAvailable and data.heapSamples==1 and data.heapUp==3 and data.heapDown==0)
local byName={};for _,owner in ipairs(data.owners)do byName[owner.name]=owner end
assert(byName["Heap child"].heapSamples==1 and byName["Heap child"].heapDown==2 and byName["Heap child"].heapDrops==1)
assert(byName["Heap parent"].heapSamples==1 and byName["Heap parent"].heapUp==3)
assert(P.Report():find("NOT allocated bytes",1,true))
deny=true;f.scripts.OnEvent(f,"UNIT_HEALTH");assert(P.GetDiagnosticSummary().heapMissing==2)
assert(P.Stop());local before=reads;f.scripts.OnEvent(f,"UNIT_HEALTH");assert(reads==before)
assert(P.Start());assert(not P.GetDiagnosticSummary().heapAvailable);f.scripts.OnEvent(f,"UNIT_HEALTH");assert(P.Stop())
collectgarbage=nativeGC
print("Performance Inspector heap: PASS (inclusive nested changes, outermost totals, unsupported API, no collector control, idle)")
