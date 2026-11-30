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
