local driver
CreateFrame=function()
    driver={scripts={},SetScript=function(self,k,v)self.scripts[k]=v end,GetScript=function(self,k)return self.scripts[k]end}
    return driver
end
local reduced=false
local records={}
local ns={Settings={Get=function()return reduced end},Diagnostics={Record=function(kind,message) records[#records+1]={kind,message} end}}
assert(loadfile(arg[1] or 'addon/DuelsReimagined/UI/Motion.lua'))('DuelsReimagined',ns)
local M=ns.Motion
local function Tick(dt) local fn=driver:GetScript('OnUpdate');assert(fn);fn(driver,dt) end
local function Idle() local s=M.GetRuntimeState();assert(s.active==0 and not s.driver) end
local a,b={},{}
local clean,healthy=0,0
local function Bad()error('PRIVATE_PAYLOAD')end
local function Cleanup(key)assert(key==a);clean=clean+1 end
M.Value(a,0,1,1,Bad,'Studio Preview',Cleanup)
M.Watch(b,1/30,function()healthy=healthy+1;return healthy<2 end)
Tick(.05);assert(not M.HasActive(a) and M.HasActive(b) and clean==1 and healthy==1)
Tick(.05);Idle();assert(healthy==2 and #records==1 and not records[1][2]:find('PRIVATE_PAYLOAD',1,true))
M.Value(a,0,1,0,Bad,nil,Cleanup);Idle();assert(clean==2)
assert(M.Loop(a,1,Bad,nil,Cleanup)==false);Idle();assert(clean==3)
M.Loop(a,1,function(_,v)if v>0 then Bad() end end,nil,Cleanup);Tick(.1);Idle();assert(clean==4)
M.Loop(a,1,function(_,v)if v>0 then Bad() end end,nil,Cleanup);reduced=true;Tick(.1);Idle();assert(clean==5)
M.Value(a,0,1,1,Bad,nil,Cleanup);Idle();assert(clean==6);reduced=false
-- Owner cleanup cannot abort unrelated effects even if cleanup itself fails.
M.Watch(a,1/30,Bad,nil,function()error('CLEANUP_PAYLOAD')end)
M.Watch(b,1/30,function()healthy=healthy+1;return false end)
Tick(.05);Idle();assert(healthy==3 and records[#records][2]:find('cleanup',1,true))
-- Self-replacement survives a failing old callback; old cleanup is skipped.
M.Value(a,0,1,1,function()M.Watch(a,1/30,function()return false end);Bad()end,nil,Cleanup)
Tick(.05);assert(M.HasActive(a) and clean==6);Tick(.05);Idle()
-- A cleanup may start one independent recovery watch, including same key.
M.Watch(a,1/30,Bad,nil,function()M.Watch(a,1/30,function()return false end)end)
Tick(.05);assert(M.HasActive(a));Tick(.05);Idle()
-- Stop and completion do not invoke error cleanup.
M.Value(a,0,1,1,function()end,nil,Cleanup);M.Stop(a);Idle()
M.Value(a,0,1,1,function(_,v)assert(v==1)end,nil,Cleanup);Tick(1);Idle();assert(clean==6)
-- Sampling errors are isolated without changing false watch return values.
ns.PerformanceInspector={Bind=function(f,k,_,fn)f:SetScript(k,fn)end,GetAnimationSampler=function()return function(_,fn,k,v)return fn(k,v)end end}
M.Watch(a,1/30,Bad,'Studio Preview',Cleanup)
M.Watch(b,1/30,function()return false end,'Studio Preview');Tick(.05);Idle();assert(clean==7)
-- Diagnostics failures must not kill the driver or cleanup.
ns.Diagnostics.Record=function()error('report failed')end
M.Watch(a,1/30,Bad,nil,Cleanup);Tick(.05);Idle();assert(clean==8)
print('Motion failure isolation: PASS (retirement, healthy sibling, immediate, loop, reduced, cleanup, replacement, recovery, profiler, diagnostics, idle)')
-- Synthetic dispatch cost only: no WoW frame or API timing claims.
local function Measure(protected)
    local n=0;local function fn(_,v)n=n+v end
    local start=os.clock()
    if protected then for i=1,1000000 do pcall(fn,a,1)end else for i=1,1000000 do fn(a,1)end end
    assert(n==1000000);return (os.clock()-start)*1000
end
local direct,protected={},{}
for i=1,7 do direct[i]=Measure(false);protected[i]=Measure(true)end
table.sort(direct);table.sort(protected)
print(string.format('Synthetic 1M calls median direct %.3f ms, protected %.3f ms',direct[4],protected[4]))
