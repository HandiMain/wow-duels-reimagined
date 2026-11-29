local root=arg and arg[1] or "addon/DuelsReimagined/Core/CombatCapabilities.lua"
local function Fixture()
    local frame={events={}};local s={state="idle",scope="LOCAL"};local listen,timer;local combat=false
    local secret={};local api={CreateFrame=function()return frame end,issecretvalue=function(v)return v==secret end,
        canaccessvalue=function(v)return v~=secret end,InCombatLockdown=function()return combat end,
        UnitHealth=function()return combat and secret or 100 end,UnitHealthMax=function()return 100 end,
        UnitPower=function()return 30 end,UnitPowerMax=function()return 100 end,
        GetTime=function()return 10 end,UnitGUID=function()return "peer" end,
        C_Spell={GetSpellInfo=function()return {name="Test Spell",iconID=1234} end,
            GetSpellCooldown=function()return {startTime=secret,duration=5}end,
            GetSpellCharges=function()return {currentCharges=1,maxCharges=2}end},
        C_Secrets={ShouldAurasBeSecret=function()return combat end},
        Enum={DamageMeterSessionType={Current=1},DamageMeterType={DamageDone=0,DamageTaken=7,HealingDone=2}},
        C_DamageMeter={GetCombatSessionFromType=function()assert(not combat);return {durationSeconds=9,combatSources={{isLocalPlayer=true,totalAmount=secret}}} end}}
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
publish({scope="LOCAL",state="accepted",active={id=1,opponent={guid="peer"}}})
setCombat(true);f.OnEvent(f,"PLAYER_REGEN_DISABLED")
f.OnEvent(f,"UNIT_SPELLCAST_SUCCEEDED","player",nil,123)
f.OnEvent(f,"UNIT_SPELLCAST_SUCCEEDED","player",nil,secret)
assert(P.GetReport():find("readable=1, restricted=1",1,true))
f.OnEvent(f,"UNIT_SPELLCAST_INTERRUPTED","player",nil,456,secret)
f.OnEvent(f,"UNIT_SPELLCAST_START","target",nil,789)
f.OnEvent(f,"UNIT_AURA","player",secret)
assert(P.GetReport():find("player aura payload: restricted=1",1,true))
assert(P.GetReport():find("opponent UNIT_SPELLCAST_START: readable=1",1,true))
api.UnitGUID=function()return "other"end
f.OnEvent(f,"UNIT_SPELLCAST_START","target",nil,999)
assert(P.GetReport():find("unattributed target events: skipped=1",1,true))
assert(P.GetReport():find("cooldown startTime: restricted=1",1,true))
assert(P.GetReport():find("player interrupt source field: restricted=1",1,true))
setCombat(false)
f.OnEvent(f,"UNIT_AURA","player",{addedAuras={{spellId=123,duration=secret,expirationTime=9,isHarmful=true}},removedAuraInstanceIDs={1}})
assert(P.GetReport():find("player aura duration: restricted=1",1,true))
assert(P.GetReport():find("player aura removed: readable=1",1,true))
setCombat(true)
assert(P.GetReport():find("player health: restricted=",1,true))
publish({scope="LOCAL",state="idle",last={id=1,outcomeObserved=true}})
assert(P.IsActive());setCombat(false);f.OnEvent(f,"PLAYER_REGEN_ENABLED")
assert(not P.IsActive() and next(f.events)==nil)
local listener,timer=resources();assert(not listener and timer.cancelled)
assert(P.GetReport():find("Completed",1,true) and P.GetReport():find("spell 123",1,true) and not P.GetReport():find("spell 999",1,true) and P.GetReport():find("meter DamageDone own amount: restricted=1",1,true))
assert(P.Start());P.Stop();assert(not P.IsActive() and next(f.events)==nil)
assert(P.Start());local _,t=resources();t.fn();assert(not P.IsActive() and next(f.events)==nil)
-- Unsupported optional events and missing APIs do not disable original probe.
local a,d,fr,_,pub,sc=Fixture()
a.C_Spell=nil;a.C_DamageMeter=nil;a.C_Secrets=nil;a.Enum=nil
local old=fr.RegisterUnitEvent
function fr:RegisterUnitEvent(e,u)if e=="UNIT_SPELLCAST_EMPOWER_START" then error("unsupported") end;old(self,e,u)end
local q=ns.CombatCapabilities.NewSandbox(a,d,function()return "forever"end)
assert(q.Start());pub({scope="LOCAL",state="accepted",active={id=2}})
sc(true);for i=1,50 do fr.OnEvent(fr,"UNIT_SPELLCAST_SUCCEEDED","player",nil,100+i) end
assert(q.GetReport():find("Additional readable events omitted: 26",1,true))
assert(q.GetReport():find("UNIT_SPELLCAST_EMPOWER_START: unavailable",1,true))
assert(q.GetReport():find("player spell name: missing=50",1,true))
q.Stop();assert(next(fr.events)==nil)
print("Combat capability probe: PASS (isolated event lifecycle, restricted values, simulated isolation, cleanup and timeout)")
