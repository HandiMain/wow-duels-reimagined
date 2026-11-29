local root=arg and arg[1] or "addon/DuelsReimagined/Core/CombatCapabilities.lua"
local function Fixture()
    local frame={events={}};local s={state="idle",scope="LOCAL"};local listen,timer;local combat=false
    local secret={};local api={CreateFrame=function()return frame end,issecretvalue=function(v)return v==secret end,
        canaccessvalue=function(v)return v~=secret end,InCombatLockdown=function()return combat end,
        UnitHealth=function()return combat and secret or 100 end,UnitHealthMax=function()return 100 end,
        UnitPower=function()return 30 end,UnitPowerMax=function()return 100 end}
    function frame:SetScript(k,fn) self[k]=fn end
    function frame:RegisterUnitEvent(e,u)assert(u=="player");self.events[e]=true end
    function frame:RegisterEvent(e)self.events[e]=true end
    function frame:UnregisterAllEvents()self.events={}end
    api.C_Timer={NewTimer=function(n,fn)assert(n==300);timer={fn=fn,Cancel=function(self)self.cancelled=true end};return timer end}
    local det={GetSnapshot=function()return s end,Subscribe=function(fn)listen=fn;return function()listen=nil end end}
    local function publish(v)s=v;if listen then listen(v) end end
    return api,det,frame,secret,publish,function(v)combat=v end,function()return listen,timer end
end
local api,det,f,secret,publish,setCombat,resources=Fixture()
_G.CreateFrame=api.CreateFrame
local ns={DuelDetection=det,Client={Kind=function()return "retail" end},Diagnostics={Register=function()end}}
assert(loadfile(root))("DR",ns)
local P=ns.CombatCapabilities.NewSandbox(api,det,function()return "retail" end)
assert(P.GetReport():find("NOT OBSERVED",1,true));assert(P.Start());assert(not P.Start())
publish({scope="SIMULATED",state="accepted",active={id=99}})
assert(P.GetReport():find("countdown: NOT OBSERVED",1,true))
publish({scope="LOCAL",state="accepted",active={id=1}})
setCombat(true);f.OnEvent(f,"PLAYER_REGEN_DISABLED")
f.OnEvent(f,"UNIT_SPELLCAST_SUCCEEDED","player",nil,123)
f.OnEvent(f,"UNIT_SPELLCAST_SUCCEEDED","player",nil,secret)
assert(P.GetReport():find("readable=1, restricted=1",1,true))
assert(P.GetReport():find("player health: restricted=",1,true))
publish({scope="LOCAL",state="idle",last={id=1,outcomeObserved=true}})
assert(P.IsActive());setCombat(false);f.OnEvent(f,"PLAYER_REGEN_ENABLED")
assert(not P.IsActive() and next(f.events)==nil)
local listener,timer=resources();assert(not listener and timer.cancelled)
assert(P.GetReport():find("Completed",1,true) and not P.GetReport():find("123",1,true))
assert(P.Start());P.Stop();assert(not P.IsActive() and next(f.events)==nil)
assert(P.Start());local _,t=resources();t.fn();assert(not P.IsActive() and next(f.events)==nil)
print("Combat capability probe: PASS (isolated event lifecycle, restricted values, simulated isolation, cleanup and timeout)")
