-- Detached production scheduler, no live data or gameplay.
local ns={RuntimeSafety={}}
function CreateFrame()return {RegisterEvent=function()end,SetScript=function()end}end
assert(loadfile("addon/DuelsReimagined/UI/RefreshQueue.lua"))("DR",ns)
local Q=ns.UIRefresh
local safe,visible=true,true
local timers,stats={},{}
local paints,other=0,0
local A=Q.New({safe=function()return safe end,schedule=function(fn)
    local t={fn=fn};function t:Cancel()self.cancelled=true end
    timers[#timers+1]=t;return t
end,record=function(k,m,n)stats[m]=(stats[m] or 0)+n end})
A.Register("one",function()return visible end,function()paints=paints+1 end)
A.Register("two",function()return true end,function()other=other+1 end)
for i=1,100 do A.Request("one")end
assert(#timers==1 and paints==0 and stats.coalesced==99)
timers[1].fn();assert(paints==1)
timers[1].fn();assert(paints==1)
A.Request("one");A.Request("two");A.Cancel("one");timers[2].fn();assert(paints==1 and other==1)
A.Request("one");A.Run("one");assert(paints==2 and timers[3].cancelled);timers[3].fn();assert(paints==2)
visible=false;A.Request("one");assert(#timers==3 and stats.hidden==1)
visible=true;A.Request("one");safe=false;A.Suspend();assert(timers[4].cancelled);timers[4].fn();assert(paints==2)
A.Request("one");safe=true;A.Resume();timers[5].fn();assert(paints==3)
assert(Q.Same({name="a",status="ready"},{name="a",status="ready"},{"name","status"}))
assert(not Q.Same({name="a",status="ready"},{name="a",status="offline"},{"name","status"}))
-- New requests during a flush must wait for the next frame.
local B;local n=0
B=Q.New({safe=function()return true end,schedule=function(fn)local t={fn=fn};function t:Cancel()end;timers[#timers+1]=t;return t end})
B.Register("nested",function()return true end,function()n=n+1;if n==1 then B.Request("nested")end end)
B.Request("nested");timers[#timers].fn();assert(n==1);timers[#timers].fn();assert(n==2)
print("H27 queue: 100 requests -> 1 paint; cancel, stale callback, hide, combat, reentrant request and equality")
