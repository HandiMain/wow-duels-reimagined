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
-- Probe 3.0: temporary cast-bar sampling, raw event totals, candidate sessions.
local a,d,fr,hidden,pub,sc=Fixture()
local now=100;local phase=0;local target="peer";local ticker;local meterCalls=0;local listMode="unique"
a.GetTime=function()return now end
a.UnitGUID=function(u)return u=="player" and "own" or target end
a.UnitCastingInfo=function(u)assert(u=="target");return "Enemy Cast","Enemy Cast",100,101000,103000,false,"cast",false,777 end
a.UnitChannelInfo=function()return "Enemy Channel","Enemy Channel",100,101000,104000,false,false,hidden end
a.C_Timer.NewTicker=function(interval,fn)assert(interval==.2);ticker={fn=fn,Cancel=function(self)self.cancelled=true end};return ticker end
a.C_DamageMeter.GetAvailableCombatSessions=function()
    if phase==0 then return {{sessionID=4,durationSeconds=9}} end
    if listMode=="ambiguous" then return {{sessionID=4},{sessionID=5},{sessionID=6}} end
    if listMode=="partial" then return {{sessionID=hidden},{sessionID=5}} end
    return {{sessionID=4,durationSeconds=9},{sessionID=5,durationSeconds=11}}
end
a.C_DamageMeter.GetCombatSessionFromID=function(id,kind)assert(phase==2 and id==5);meterCalls=meterCalls+1;return {durationSeconds=11}end
a.C_DamageMeter.GetCombatSessionSourceFromType=function(sessionType,kind,guid)assert(phase==2 and guid=="own");return {combatSpells={{spellID=123,totalAmount=hidden},{spellID=hidden,totalAmount=20}}}end
a.C_DamageMeter.GetCombatSessionSourceFromID=function(id,kind,guid)assert(phase==2 and id==5 and guid=="own");return {totalAmount=10,combatSpells={{spellID=456,totalAmount=10},{spellID=789,totalAmount=hidden}}}end
local v=ns.CombatCapabilities.NewSandbox(a,d,function()return "retail"end)
assert(v.Start());assert(not ticker)
pub({scope="LOCAL",state="accepted",active={id=5,opponent={guid="peer"}}});assert(ticker)
phase=1;sc(true);ticker.fn();ticker.fn()
assert(v.GetReport():find("distinct readable cast/channel starts: 1",1,true))
assert(v.GetReport():find("opponent bar channel spell ID: restricted=3",1,true))
target="other";ticker.fn();assert(v.GetReport():find("cast bar target: matched=3, not matched=1",1,true));target="peer"
a.UnitCastingInfo=function()return hidden end;ticker.fn();assert(v.GetReport():find("opponent bar cast query: readable=3, restricted=1",1,true))
fr.OnEvent(fr,"UNIT_SPELLCAST_SUCCEEDED","player","same-cast",123)
fr.OnEvent(fr,"UNIT_SPELLCAST_SUCCEEDED","player","same-cast",123)
for i=1,50 do fr.OnEvent(fr,"UNIT_SPELLCAST_FAILED","player",nil,99) end
assert(v.GetReport():find("Player successful cast events (combat): readable=2",1,true))
assert(v.GetReport():find("excluded from examples: 50 (not mistakes). Exact repeated event/GUID examples excluded: 1",1,true))
assert(not v.GetReport():find("| spell 99 |",1,true))
now=114;pub({scope="LOCAL",state="idle",last={id=5,outcomeObserved=true}});assert(ticker.cancelled and v.IsActive())
phase=2;sc(false);fr.OnEvent(fr,"PLAYER_REGEN_ENABLED");assert(not v.IsActive() and meterCalls==3)
local report=v.GetReport();assert(report:find("New archived session IDs: 1",1,true) and report:find("Single new candidate duration: 11.00s; detector elapsed (includes countdown): 14.00s",1,true))
assert(report:find("meter current DamageDone breakdown amount: readable=1, restricted=1",1,true))
assert(report:find("meter candidate DamageDone breakdown spell ID: readable=2",1,true))
assert(report:find("meter candidate DamageDone breakdown: total=10.00; readable rows=1; unreadable rows=1; list=complete",1,true))
assert(report:find("spell 456 | session amount 10.00",1,true))
assert(not report:find("spell 789 | session amount",1,true))
assert(report:find("meter current DamageDone breakdown: total=unavailable; readable rows=0; unreadable rows=2; list=complete",1,true))
assert(report:find("SESSION ONLY; NOT VERIFIED DUEL DAMAGE",1,true))
assert(report:find("New archived sessions before countdown: 0",1,true))
assert(report:find("Meter read delay after detector finish: 0.00s",1,true))
assert(#report<16384)
for _,mode in ipairs({"ambiguous","partial"}) do
    listMode=mode;phase=0;assert(v.Start());pub({scope="LOCAL",state="accepted",active={id=6,opponent={guid="peer"}}});phase=2;pub({scope="LOCAL",state="idle",last={id=6}});assert(not v.IsActive() and meterCalls==3)
    assert(v.GetReport():find(mode=="ambiguous" and "New archived session IDs: 2" or "New archived session IDs: unavailable / incomplete lists",1,true))
    assert(not v.GetReport():find("meter candidate DamageDone breakdown: total=",1,true))
end
phase=0;assert(v.Start());pub({scope="LOCAL",state="accepted",active={id=7,opponent={guid="peer"}}});v.Stop();assert(ticker.cancelled and not v.IsActive() and next(fr.events)==nil)
print("Probe 3.0: PASS (cast-bar samples, secret values, target filtering, exact duplicate examples, unique/ambiguous/incomplete sessions, breakdowns, timer cleanup)")
