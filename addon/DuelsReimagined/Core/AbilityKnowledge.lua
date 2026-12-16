local _,ns=...
-- Small, curated, client-scoped ability catalogue. Describes an ability,
-- not the outcome of an observed event. No API queries, persistence or scoring.
local K={};ns.AbilityKnowledge=K
local DATE="2026-11-29"
local entries={retail={},forever={}}
local names={offense="Offensive",defense="Defensive",healing="Healing",control="Crowd control",utility="Utility",automatic="Automatic attack",secondary="Secondary effect candidate",noncombat="Non-combat",unknown="Unknown",interrupt="Interrupt",mobility="Mobility",dispel="Dispel",escape="Escape",major="Major cooldown"}
local function Add(client,key,class,category,purpose,focus,source,variants)
    assert(entries[client] and names[category[1]] and type(source)=="string")
    for _,v in ipairs(variants) do
        local id,rank=v[1],v[2]
        assert(not entries[client][id],"Duplicate ability ID")
        entries[client][id]={id=id,key=key,class=class,tags=category,purpose=purpose,focus=focus,source=source,rank=rank,client=client,checked=(source:find("EllesmereUI 9.9.6",1,true) or source:find("Polestar 0.4.5",1,true)) and "2026-12-15" or DATE}
    end
end
local function Retail(id,key,class,tags,purpose,focus)
    Add("retail",key,class,tags,purpose,focus,"https://www.wowhead.com/spell="..id,{{id}})
end
local function Forever(key,class,tags,purpose,focus,variants)
    for _,v in ipairs(variants) do
        Add("forever",key,class,tags,purpose,focus,"https://www.wowhead.com/forever/spell="..v[1],{v})
    end
end
Retail(589,"shadow-word-pain","Priest",{"offense"},"Applies periodic Shadow damage.","Review your damage-over-time setup. Cast events alone do not measure uptime.")
Retail(8092,"mind-blast","Priest",{"offense"},"Direct Shadow damage spell.","Review completed and interrupted casts. Damage dealt is not measured here.")
Retail(17,"power-word-shield","Priest",{"defense"},"Creates a damage-absorbing shield.","Consider whether shielding preceded incoming pressure; the recording cannot measure absorption.")
Retail(2061,"flash-heal","Priest",{"healing"},"A direct healing spell.","Review the timing of healing casts. Healing amount and target are not observed here.")
Retail(19236,"desperate-prayer","Priest",{"healing","defense"},"A self-preservation ability that restores health.","Review when you used this recovery tool. Your health at that moment is not recorded.")
Retail(47585,"dispersion","Priest",{"defense"},"Reduces damage taken during a defensive window.","Consider the enemy pressure you were responding to. Effectiveness is not observed.")
Retail(8122,"psychic-scream","Priest",{"control","utility"},"Fear-based crowd control around the caster.","Review when you attempted to create space or control an opponent. Fear application is not observed.")
Retail(15487,"silence","Priest",{"control","utility"},"Restricts an opponent's spellcasting.","Consider which spellcasting opportunity you intended to deny. A successful interrupt is not established.")
Retail(228260,"voidform","Priest",{"offense"},"An offensive transformation associated with increased spell pressure.","Review the spells observed around this setup. The actual buff window is not recorded.")
Retail(1242173,"void-volley","Priest",{"offense"},"A barrage of Shadow damage.","Review its timing alongside your other offensive events. The source of each cast is not established.")
Retail(1227280,"tentacle-slam","Priest",{"offense"},"An area Shadow-damage attack.","Review its place among other offensive events. Hits and resource changes are not observed.")
Retail(335467,"shadow-word-madness","Priest",{"offense"},"A Shadow damage spell that spends Insanity in the researched version.","Review the sequence of offensive casts; resource availability is not recorded.")
Retail(263165,"void-torrent","Priest",{"offense"},"A channeled Shadow-damage spell in the referenced spell record.","Review observed channel events. An unpaired stop does not establish a completed channel or its cause.")
Retail(211522,"psyfiend","Priest",{"offense","utility"},"Summons a creature that pressures the target and can impair healing.","Review the summon timing. Creature attacks and healing reduction are not measured.")
Retail(1706,"levitate","Priest",{"utility"},"Movement utility for floating and slow falling.","Keep utility events distinct from direct offensive casts.")
Retail(336126,"gladiators-medallion","Shared",{"utility","defense"},"A PvP crowd-control escape ability.","Review the control effect you intended to escape; that effect is not observed by this recorder.")
Retail(1251903,"voidstone-barrier","Item effect",{"defense"},"A damage-absorbing barrier effect.","The event does not establish a manual activation, shield amount or absorbed damage.")
Retail(1242805,"recharge","Unassigned",{"unknown"},"A spell record with a server-side scripted effect; its duel role is not established.","Retain the observation without interpreting it as an intentional action.")
-- Known broad roles, not a complete class spellbook or an eligibility list.
Retail(100,"charge","Warrior",{"utility"},"A gap-closing movement ability associated with Rage generation.","Review your engagement timing. Position and resource changes are not recorded.")
Retail(335097,"crushing-blow","Warrior",{"offense"},"An offensive attack associated with Fury Warrior talents.","Review offensive sequences without treating separate effects as confirmed inputs.")
Retail(376079,"champions-spear","Warrior",{"offense","control"},"An area attack associated with restricting enemy movement.","Review the setup timing; enemy movement and tether application are not recorded.")
Retail(385059,"odyns-fury","Warrior",{"offense"},"An area damage ability.","Review its timing among other offensive observations. Damage and hits are not measured.")
-- Retail spell records cross-checked after the Arms live review; no variant
-- inference or raw event changes.
Retail(167105,"colossus-smash","Warrior",{"offense"},"An attack that increases damage pressure.","Review its timing with your other attacks.")
Retail(12294,"mortal-strike","Warrior",{"offense"},"A direct weapon attack.","Review the timing of your attacks.")
Retail(772,"rend","Warrior",{"offense"},"Applies a bleeding effect.","Review the timing of the application; uptime is not recorded.")
Retail(227847,"bladestorm","Warrior",{"offense"},"A spinning area attack.","Recorded events are not necessarily separate casts.")
Retail(163201,"execute","Warrior",{"offense"},"A finishing attack.","Review the timing of your attacks.")
Retail(280735,"execute","Warrior",{"offense"},"An Execute-family attack.","Review the timing of your attacks.")
-- A same-name secondary spell is not another verified manual activation.
Add("retail","bladestorm-effect","Warrior",{"secondary"},"A Bladestorm-related damage event.","Recorded events are not necessarily separate casts.","https://www.wowhead.com/spell=50622; https://drustvar.com/pvp-spells/warrior",{{50622}})
-- Reference candidates retained rather than merged into primary ability events.
Add("retail","charge-related","Warrior",{"secondary"},"A Charge-related event marked as a candidate secondary effect.","Do not count this as an additional verified player input.","TrufiGCD Modules/Settings/InnerBlocklist.lua; local Warrior probe",{{126664}})
Add("retail","odyns-fury-related","Warrior",{"secondary"},"An Odyn's Fury-related event marked as a candidate secondary effect.","Keep this observation separate from confirmed casts and do not infer a button press.","TrufiGCD Modules/Settings/InnerBlocklist.lua; local Warrior probe",{{385060},{385061},{385062}})
-- Exact Forever entries only; distinct rank IDs share a family, not a numeric value.
Forever("shadow-word-pain","Priest",{"offense"},"Applies periodic Shadow damage.","Review the application sequence. Actual damage and uptime are not observed.",{{589,1},{594,2},{970,3},{992,4},{2767,5},{10892,6},{10893,7},{10894,8}})
Forever("power-word-shield","Priest",{"defense"},"Absorbs damage and protects casting from damage-related disruption while the shield holds.","Review the shield's timing; remaining absorption is not measured.",{{17,1},{592,2},{600,3},{3747,4},{6065,5},{6066,6},{10898,7},{10899,8},{10900,9},{10901,10}})
Forever("renew","Priest",{"healing"},"Restores health over time.","Review when you began recovery; actual healing and target are not recorded.",{{139,1}})
Forever("mind-blast","Priest",{"offense"},"A direct Shadow damage spell.","Review completed casts and interruptions, not inferred damage or enemy actions.",{{8092,1},{8102,2},{8103,3},{8104,4},{8105,5},{8106,6},{10945,7},{10946,8},{10947,9}})
-- Rank IDs cross-checked against the Forever spell rank listing:
-- https://questing.wiki/wow-forever/spells/10797/ (beta data; live duration not assumed).
Forever("starshards","Priest",{"offense"},"An Arcane damage ability listed as channeled in Forever spell data.","Review observed channel start and end events; actual duration and effects depend on the recording.",{{10797,1},{19296,2},{19299,3},{19302,4},{19303,5},{19304,6},{19305,7}})
Forever("shoot","Shared",{"offense","automatic"},"A repeatable wand attack.","Repeated attack events are not evidence of repeated button presses.",{{5019}})
Forever("psychic-scream","Priest",{"control","utility"},"Fear-based control around the caster.","Review the attempted control; application and duration are not recorded.",{{8122,1},{8124,2},{10888,3},{10890,4}})
Forever("devouring-plague","Priest",{"offense","healing"},"Periodic Shadow pressure with a recovery component.","Review when the spell was used; damage and healing are not measured.",{{2944,1},{19276,2},{19277,3},{19278,4},{19279,5},{19280,6}})
Forever("shadow-word-death","Priest",{"offense"},"Direct Shadow damage with possible backlash.","Consider your health before using it. Damage, kill and backlash are not observed here.",{{1309595,1},{1309633,2},{1309635,3},{1309636,4}})
-- Additional broad role facts; exact IDs from reference versions. No cooldown numbers, specialization eligibility or effect outcomes imported.
Add("retail","kick","Rogue",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{1766}})
Add("retail","counterspell","Mage",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{2139}})
Add("retail","pummel","Warrior",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{6552}})
Add("retail","disrupting-shout","Warrior",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{386071}})
Add("retail","spell-lock","Warlock",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{19647}})
Add("retail","spell-lock","Warlock",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{132409}})
Add("retail","axe-toss","Warlock",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{89766}})
Add("retail","mind-freeze","Death Knight",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{47528}})
Add("retail","wind-shear","Shaman",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{57994}})
Add("retail","solar-beam","Druid",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{78675}})
Add("retail","skull-bash","Druid",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{106839}})
Add("retail","rebuke","Paladin",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{96231}})
Add("retail","avengers-shield","Paladin",{"offense","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{31935}})
Add("retail","spear-hand-strike","Monk",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{116705}})
Add("retail","counter-shot","Hunter",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{147362}})
Add("retail","muzzle","Hunter",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{187707}})
Add("retail","disrupt","Demon Hunter",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{183752}})
Add("retail","quell","Evoker",{"control","interrupt"},"A spellcasting disruption ability.","Review the casting opportunity. A landed interrupt is not established.","EllesmereUI 9.9.6 KickData.lua (12.1.5)",{{351338}})
Add("retail","divine-shield","Paladin",{"defense","major"},"A major protective immunity.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets",{{642}})
Add("retail","recklessness","Warrior",{"offense","major"},"A major offensive empowerment.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 BuffPresets",{{1719}})
Add("retail","adrenaline-rush","Rogue",{"offense","major"},"An offensive resource and tempo cooldown.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 BuffPresets",{{13750}})
Add("retail","berserker-rage","Warrior",{"utility","escape"},"A control-escape ability.","Review control and recovery timing; removal is not established.","EllesmereUI 9.9.6 BuffPresets",{{18499}})
Add("retail","bestial-wrath","Hunter",{"offense","major"},"An offensive pet-related cooldown.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 BuffPresets",{{19574}})
Add("retail","barkskin","Druid",{"defense","major"},"A damage-reduction defensive.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets",{{22812}})
Add("retail","aspect-of-the-turtle","Hunter",{"defense","major"},"A protective defensive ability.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 MacroFactory",{{186265}})
Add("retail","pillar-of-frost","Death Knight",{"offense","major"},"An offensive empowerment.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 MacroFactory",{{51271}})
Add("retail","metamorphosis","Demon Hunter",{"offense","major"},"An offensive transformation.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 MacroFactory",{{191427}})
Add("retail","dragonrage","Evoker",{"offense","major"},"An offensive empowerment.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 MacroFactory",{{375087}})
Add("retail","blink","Mage",{"utility","mobility"},"A short-distance movement ability.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 MovementAlert",{{1953}})
Add("retail","blink","Mage",{"utility","mobility"},"A Blink-family movement variant.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 CDM HookDecorate",{{212653}})
Add("retail","disengage","Hunter",{"utility","mobility"},"A movement ability on Retail.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 MovementAlert",{{781}})
Add("retail","roll","Monk",{"utility","mobility"},"A movement ability.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 MovementAlert",{{109132}})
Add("retail","roll","Monk",{"utility","mobility"},"A Roll-family movement variant.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 MovementAlert",{{115008}})
Add("retail","shadowstep","Rogue",{"utility","mobility"},"A movement ability toward a target.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 MovementAlert",{{36554}})
Add("retail","aspect-of-the-cheetah","Hunter",{"utility","mobility"},"A movement-speed ability.","Review positioning; actual movement is not recorded.","EllesmereUI 9.9.6 MovementAlert",{{186257}})
Add("forever","pummel","Warrior",{"control","interrupt"},"Interrupts spellcasting.","Review the casting opportunity. A landed interrupt is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{6552,1}})
Add("forever","shield-bash","Warrior",{"control","interrupt"},"A shield-based interruption ability.","Review the casting opportunity. A landed interrupt is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{72,1}})
Add("forever","shield-wall","Warrior",{"defense","major"},"A damage-reduction defensive.","Review pressure around this activation; actual protection is not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{871}})
Add("forever","recklessness","Warrior",{"offense","major"},"An offensive empowerment.","Review pressure around this activation; actual effects are not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1719}})
Add("forever","berserker-rage","Warrior",{"utility","escape"},"A control-escape ability.","Review control and recovery timing; removal is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{18499}})
Add("forever","divine-shield","Paladin",{"defense","major"},"A protective immunity.","Review pressure around this activation; actual protection is not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{642,1}})
Add("forever","blessing-of-protection","Paladin",{"defense","major"},"Protection against physical attacks.","Review pressure around this activation; actual protection is not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1022,1}})
Add("forever","blessing-of-freedom","Paladin",{"utility","escape","mobility"},"A movement-control escape or prevention tool.","Review positioning; actual movement is not recorded.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1044}})
Add("forever","polymorph","Mage",{"control"},"A crowd-control spell.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{118,1},{12824,2},{12825,3}})
Add("forever","frost-nova","Mage",{"control"},"A nearby rooting ability.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{122,1},{865,2},{6131,3},{10230,4}})
Add("forever","counterspell","Mage",{"control","interrupt"},"Interrupts spellcasting.","Review the casting opportunity. A landed interrupt is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{2139}})
Add("forever","blink","Mage",{"utility","mobility"},"A movement ability.","Review positioning; actual movement is not recorded.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1953}})
Add("forever","kick","Rogue",{"control","interrupt"},"Interrupts spellcasting.","Review the casting opportunity. A landed interrupt is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1766,1},{1767,2},{1768,3},{1769,4}})
Add("forever","vanish","Rogue",{"utility","escape"},"A stealth-related escape ability.","Review control and recovery timing; removal is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1856,1},{1857,2}})
Add("forever","evasion","Rogue",{"defense","major"},"A defensive avoidance ability.","Review pressure around this activation; actual protection is not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{5277}})
Add("forever","blind","Rogue",{"control"},"A crowd-control ability.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{2094}})
Add("forever","gouge","Rogue",{"control"},"A crowd-control ability.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1776,1}})
Add("forever","kidney-shot","Rogue",{"control"},"A stun ability.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{408,1},{8643,2}})
Add("forever","fear","Warlock",{"control"},"Fear-based crowd control.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{5782,1},{6213,2},{6215,3}})
Add("forever","death-coil","Warlock",{"control","healing"},"A horror and recovery ability.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{6789,1},{17925,2},{17926,3}})
Add("forever","howl-of-terror","Warlock",{"control"},"Fear-based area control.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{5484,1},{17928,2}})
Add("forever","freezing-trap","Hunter",{"control"},"A crowd-control trap.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1499,1},{14310,2},{14311,3}})
Add("forever","concussive-shot","Hunter",{"control"},"A movement-slowing shot.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{5116}})
Add("forever","feign-death","Hunter",{"utility","escape"},"A feigned-death utility ability.","Review control and recovery timing; removal is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{5384}})
Add("forever","barkskin","Druid",{"defense","major"},"A defensive ability.","Review pressure around this activation; actual protection is not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{22812}})
Add("forever","dash","Druid",{"utility","mobility"},"A movement-speed ability.","Review positioning; actual movement is not recorded.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{1850,1},{9821,2}})
Add("forever","entangling-roots","Druid",{"control"},"A rooting spell.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{339,1},{1062,2},{5195,3},{5196,4},{9852,5},{9853,6}})
Add("forever","earth-shock","Shaman",{"offense","interrupt"},"A damage spell with spellcasting disruption.","Review the casting opportunity. A landed interrupt is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{8042,1},{8044,2},{8045,3},{8046,4},{10412,5},{10413,6},{10414,7}})
Add("forever","frost-shock","Shaman",{"offense","control"},"A damage spell with slowing utility.","Review control timing; application and duration are unknown.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{8056,1},{8058,2},{10472,3},{10473,4}})
Add("forever","grounding-totem","Shaman",{"defense","utility"},"A spell-protection totem.","Review pressure around this activation; actual protection is not observed.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{8177}})
Add("forever","dispel-magic","Priest",{"utility","dispel"},"A magic dispel ability.","Review control and recovery timing; removal is not established.","Polestar 0.4.5 ClassSpells.lua; Forever rank research",{{527,1},{988,2}})
Add("retail","ice-block","Mage",{"defense","major"},"A major protective immunity.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{45438}})
Add("retail","cloak-of-shadows","Rogue",{"defense","major","escape"},"A defensive against harmful magic.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{31224}})
Add("retail","icebound-fortitude","Death Knight",{"defense","major"},"A damage-reduction defensive.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{48792}})
Add("retail","astral-shift","Shaman",{"defense","major"},"A damage-reduction defensive.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{108271}})
Add("retail","unending-resolve","Warlock",{"defense","major"},"A major defensive against pressure.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{104773}})
Add("retail","fortifying-brew","Monk",{"defense","major"},"A major protective defensive.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{115203}})
Add("retail","netherwalk","Demon Hunter",{"defense","major"},"A major protective ability.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{196555}})
Add("retail","obsidian-scales","Evoker",{"defense","major"},"A damage-reduction defensive.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{363916}})
Add("retail","blessing-of-protection","Paladin",{"defense","major"},"Protection against physical attacks.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{1022}})
Add("retail","evasion","Rogue",{"defense","major"},"A defensive avoidance ability.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{5277}})
Add("retail","vanish","Rogue",{"utility","escape"},"A stealth-related escape ability.","Review control and recovery timing; removal is not established.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{1856}})
Add("retail","blind","Rogue",{"control"},"A crowd-control ability.","Review control timing; application and duration are unknown.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{2094}})
Add("retail","purify","Priest",{"utility","dispel"},"A magic dispel ability.","Review control and recovery timing; removal is not established.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{527}})
Add("retail","divine-protection","Paladin",{"defense","major"},"A damage-reduction defensive.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{498}})
Add("retail","combustion","Mage",{"offense","major"},"A major offensive empowerment.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{190319}})
Add("retail","avenging-wrath","Paladin",{"offense","major"},"A major offensive empowerment.","Review pressure around this activation; actual effects are not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{31884}})
Add("retail","dark-pact","Warlock",{"defense","major"},"A protective defensive ability.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{108416}})
Add("retail","crimson-vial","Rogue",{"healing","defense"},"A self-recovery ability.","Review pressure around this activation; actual protection is not observed.","EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference",{{185311}})
-- Class training coverage: selected active families cross-checked against
-- Polestar 0.4.5 ClassSpells.lua and Jdru ClassCodex 1.3.1 Data/Abilities.lua.
-- IDs and broad roles only; no source descriptions, learned levels or effects.
-- Existing researched entries always win. See docs/ABILITY_CATALOGUE.md.
do
    local families=[[
WARRIOR=o:78,284,285,1608,11564,11565,11566,11567,25286;m:100,6178,11578;o:772,6546,6547,6548,11572,11573,11574;o:6343,8198,8204,8205,11580,11581;c:1715,7372,7373;o:7384,7887,11584,11585;o:402927;o:12294,21551,21552,21553;u:6673,5242,6192,11549,11550,11551;u:1160,6190,11554,11555,11556;o:845,7369,11608,11609,20569;o:1240193,1464,8820,11604,11605;c:5246;o:5308,20658,20660,20661,20662;m:20616,20617;o:1680;i:6552,6554;o:23881,23892,23893,23894;i:72,1671,1672;o:6572,6574,7379,11600,11601;d:2565;c:676;d:871;o:23922,23923,23924,23925
PALADIN=h:635,639,647,1026,1042,3472,10328,10329,25292;h:633,2800,10310;u:19742,19850,19852,19853,19854;o:26573,20116,20922,20923,20924;o:879,5614,5615,10312,10313,10314;h:19750,19939,19940,19941,19942,19943;c:2878,5627,10326;h:20473,20929,20930;h:1311590,1311595;u:4987;o:24275,24274,24239;o:2812,10318;u:25894,25918;d:498,5573;c:853,5588,5589,10308;d:1022,5599,10278;m:1044;u:20217;d:20927,20928;d:642,1020;d:6940,20729;u:679,678,1866,680,2495,5569,10332,10333
HUNTER=u:13163;h:136,3111,3661,3662,13542,13543,13544;c:1513,14326,14327;m:5118;m:13159;o:1978,13549,13550,13551,13552,13553,13554,13555;o:3044,14281,14282,14283,14284,14285,14286,14287;u:1130,14323,14324,14325;c:5116;o:2643;o:19434,20900,20901,20902,20903,20904;u:1543;o:1310785,1310786;o:1510,14294,14295;o:14260,14261,14262,14263,14264,14265,14266;c:2974,14267,14268;o:13795,14302,14303,14304,14305;o:1495,14269,14270,14271;m:781,14272,14273;c:1499,14310,14311;c:1242634,20909,20910;c:13809;d:5384;o:13813,14316,14317
ROGUE=o:6760,6761,6762,8623,8624,11299,11300;o:703,8631,8632,8633,11289,11290;o:8676,8724,8725,11267,11268,11269;o:1943,8639,8640,11273,11274,11275;c:1833;c:408,8643;o:399956,1241582,1241584;o:1757,1758,1759,1760,8621,11293,11294;o:53,2589,2590,2591,8721,11279,11280,11281;c:1776,1777,8629,11285,11286;d:5277;m:2983,8696,11305;i:1766,1767,1768,1769;d:1966,6768,8637,11303;u:1784,1785,1786,1787;c:6770,2070,11297;u:1725;d:1856,1857;u:1842;c:2094
PRIEST=u:1243,1244,1245,2791,10937,10938;d:17,592,600,3747,6065,6066,10898,10899,10900,10901;d:588,7128,602,1006,10951,10952;u:527,988;d:19271,19273,19274,19275;c:9484,9485,10955;o:8129,8131,10874,10875,10876;h:1240720,1240721,1316995;h:2052,2053;o:591,598,984,1004,6060,10933,10934;h:139,6074,6075,6076,6077,6078,10927,10928,10929;u:528;h:2054,2055,6063,6064;d:6346;h:2061,9472,9473,9474,10915,10916,10917;o:14914,15262,15263,15264,15265,15266,15267,15261;o:15430,15431,27799,27800,27801;h:596,996,10960,10961;h:2060,10963,10964,10965;h:1240826,1240827;o:589,594,970,992,2767,10892,10893,10894;d:586,9578,9579,9592,10941,10942;o:8092,8102,8103,8104,8105,8106,10945,10946,10947;c:8122,8124,10888,10890;o:2944,19276,19277,19278,19279,19280;o:17311,17312,17313,17314,18807;c:605,10911,10912;o:1309595,1309633,1309635,1309636
SHAMAN=o:529,548,915,943,6041,10391,10392,15207,15208;i:8044,8045,8046,10412,10413,10414;c:2484;d:5730,6390,6391,6392,10427,10428;o:8050,8052,8053,10447,10448;o:6363,6364,6365,10437,10438;o:408341,408342,408343,408344,408345;u:370,8012;c:8056,8058,10472,10473;o:8190,10585,10586,10587;o:421,930,2860,10605;d:8154,8155,10406,10407,10408;m:2645;d:8177;d:15107,15111,15112;h:332,547,913,939,959,8005,10395,10396;u:526;u:8143;h:6375,6377,10462,10463;h:8004,8008,8010,10466,10467,10468;u:8170;h:1064,10622,10623;h:1239242,1239243
MAGE=o:5143,5144,5145,8416,8417,10211,10212;c:118,12824,12825,12826;o:1449,8437,8438,8439,10201,10202;u:475;o:1239696,1239697,1239699,1239700;m:1953;d:1463,8494,8495,10191,10192,10193;i:2139;o:143,145,3140,8400,8401,8402,10148,10149,10150,10151;o:2136,2137,2138,8412,8413,10197,10199;o:2120,2121,8422,8423,10215,10216;d:543,8457,8458,10223,10225;o:12505,12522,12523,12524,12525,12526,18809;o:2948,8444,8445,8446,10205,10206,10207;o:13018,13019,13020,13021;o:401502,1237312,1237313;o:116,205,837,7322,8406,8407,8408,10179,10180,10181;c:122,865,6131,10230;o:10,6141,8427,10185,10186,10187;o:400640,1240044,1240045,1240046,1240047;d:6143,8461,8462,10177;c:120,8492,10159,10160,10161;d:13031,13032,13033
WARLOCK=o:172,6222,6223,7648,11671,11672;o:980,1014,6217,11711,11712,11713;c:5782,6213,6215;o:1120,8288,8289,11675;o:689,699,709,7651,11699,11700;o:18879,18880,18881;c:5484,17928;c:6789,17925,17926;o:603;c:710,18647;d:6229,11739,11740;o:348,707,1094,2941,11665,11667,11668;o:695,705,1088,1106,7641,11659,11660,11661;o:5676,17919,17920,17921,17922,17923;o:5740,6219,11677,11678;o:18867,18868,18869,18870,18871;o:1293818,17962,18930,18931,18932;o:1949,11683,11684;o:1293812,1293813;o:6353,17924
DRUID=o:5177,5179,5180,6780,8905,9912;o:8921,8925,8926,8927,8928,8929,9833,9834,9835;c:1062,5195,5196,9852,9853;c:16810,16811,16812,16813,17329;u:770,778,9749,9907;c:2637,18657,18658;o:2912,8949,8950,8951,9875,9876;o:24974,24975,24976,24977;o:16914,17401,17402;d:22812;o:6808,6809,8972,9745,9880,9881;c:6798,8983;o:779,780,769,9754,9908;o:3029,5201,9849,9850;o:9492,9493,9752,9894,9896;o:5221,6800,8992,9829,9830;o:22568,22827,22828,22829;o:1822,1823,1824,9904;o:414644,1235826,1235827;m:1850,9821;m:783;o:6785,6787,9866,9867;d:22842;c:9005,9823,9827;o:1238069,1238070;h:5188,5189,6778,8903,9758,9888,9889;h:774,1430,2090,2091,3627,8910,9839,9840,9841;h:8938,8939,8940,8941,9750,9856,9857,9858;u:2782;u:2893;h:1238214,1238215
]]
    local roles={o={"offense"},d={"defense"},h={"healing"},c={"control"},u={"utility"},m={"utility","mobility"},i={"control","interrupt"}}
    for class,line in families:gmatch("([A-Z]+)=([^\n]+)") do
        for role,ids in line:gmatch("([a-z]):([%d,]+)") do
            local tags=roles[role]
            local family="training-"..class:lower().."-"..ids:match("^%d+")
            local known,conflict
            for token in ids:gmatch("%d+") do
                local e=entries.forever[tonumber(token)]
                if e then
                    if e.tags[1]~=tags[1] or known and known~=e.key then conflict=true end
                    known=e.key
                end
            end
            if known and not conflict then family=known end
            for token in ids:gmatch("%d+") do
                local id=tonumber(token)
                if not entries.forever[id] then
                    local copy={};for i,v in ipairs(tags)do copy[i]=v end
                    Add("forever",family,class,copy,names[tags[1]],"Recorded events are not necessarily separate casts.","Forever training catalogue; see ability catalogue documentation",{{id}})
                end
            end
        end
    end
end
-- Selected active abilities: broad roles, not a complete learned-spell list.
-- Existing researched entries retain precedence and exact family identities.
do
    local groups=[[
Warrior|o:107574,436358,1464,1680,23881,85288,6343,5308,845,23922,6572,20243,184367,7384;d:118038,184364,97462,871,23920,2565,12975,190456;h:202168,34428;c:236077,5246,46968,107570,1715,12323;u:3411,6544,6673,57755
Rogue|o:315341,360194,51690,385627,280719,121471,185313,1752,53,8676,196819,1943,703,1329,32645,185438,193315,195452;d:1966;c:1833,1776,408,6770,207777,212182;u:195457,2983,5938,1784
Death Knight|d:48707,51052,49028,49039,55233;h:48743,327574,49998;c:221562,207167,108199,47476,49576;o:42650,152279,63560,279302,439843,196770,49206,49020,49143,47541,55090,85948,43265;u:48265
Demon Hunter|d:198589,196718,203720,204021,187827;c:179057,217832,204834,207684,202137;o:258860,198013,212084,390163,370965,162243,201427,188499,228477;u:278326,213241,189110,198793
Druid|o:106951,194223,391528,274837,205636,202770,102543,102560,5217,5176,8921,93402,22568,1822,5221,1079,78674;d:102342,61336;h:22842,203651,740,774,8936,18562,33763,48438;c:33786,339,99,22570,102359,5211,102793,132469;u:29166,88423,2782,77764,102401
Evoker|d:360827,378464,374348,357170,378441;h:370960,360995,363534,355913,361469,367226,364343;o:403631,357210,395152,370553,396286,357208,362969,356995,359073;c:358385,360806;u:358267,360823,374251,370665
Hunter|o:288613,260243,19434,185358,257044,34026,217200,193455,53351,186270,259387,212436,320976;d:5384,53480,264735;h:109304;c:109248,187650,19577,213691,187698,5116;u:190925,53271,19801,1543
Mage|o:365350,390612,84714,205021,321507,133,11366,30451,5143,1449,116,30455,44614,257537,108853;d:342246,235313,235219,11426,414659,414660,55342,235450;c:31661,122,383121,113724,389794,118;u:110959,475
Monk|o:443028,123904,392983,100780,100784,107428,113656,101546;d:122278,122783,116849,122470;h:388615,115310,322118,325197,116670,115151,124682;c:119381,115078,116844,198898;u:115450,101545,116841,119996,233759
Paladin|o:375576,343527,427453,255937,35395,20271,85256,184575,24275,53595,26573;d:31850,31821,210256,204018,86659,184662,6940,403876;h:633,85673,200652,19750,82326;c:115750,853;u:1044,4987,213644,190784
Priest|o:391109,200174,375901,10060,32379,194249,585,15407,14914,129250,204197,34914;d:47788,33206,62618,15286,586;h:64843,472433,289666,2050,440678,139,2060,596,2052,34861;c:88625,64044;u:73325,32375,213634
Shaman|o:114051,114050,384352,51533,198067,191634,188196,188389,51505,8042,188443,17364,60103,187874,115356;d:98008;h:114052,108280,8004,77472,1064,61295;c:192058,51485,51514,305483,51490;u:51886,196884,378773,204336,77130,58875,79206,8143
Warlock|o:267171,111898,48181,442726,205180,265187,1122,686,348,172,980,30108,116858,29722,105174,264178,104316;d:212295,410598;h:452930;c:5782,5484,6789,30283,212459;u:48020,80240,19505
]]
    local roles={o="offense",d="defense",h="healing",c="control",u="utility"}
    for class,line in groups:gmatch("([^|\n]+)|([^\n]+)") do
        for role,ids in line:gmatch("([a-z]):([%d,]+)") do
            local tag=roles[role]
            for token in ids:gmatch("%d+") do
                local id=tonumber(token)
                if not entries.retail[id] then
                    Add("retail","active-"..id,class,{tag},names[tag],"Recorded events are not necessarily separate casts.","Retail active ability catalogue; see ability catalogue documentation",{{id}})
                end
            end
        end
    end
end
-- Explicit racial activation candidates. Keep client variants distinct;
-- do not import cooldowns, aura providers, or character eligibility.
do
    local source="Client-scoped racial ability catalogue; see ability catalogue documentation"
    local function R(client,key,tags,ids)
        for _,id in ipairs(ids)do
            if not entries[client][id] then
                Add(client,key,"Shared",tags,names[tags[1]],"Recorded events are not necessarily separate casts.",source,{{id}})
            end
        end
    end
    for _,client in ipairs({"retail","forever"})do
        R(client,"will-of-the-forsaken",{"utility","escape"},{7744})
        R(client,"war-stomp",{"control"},{20549})
        R(client,"blood-fury",{"offense"},{20572})
        R(client,"stoneform",{"defense","dispel"},{20594})
        R(client,"escape-artist",{"utility","escape"},{20589})
    end
    R("retail","blood-fury",{"offense"},{33697,33702})
    R("retail","berserking",{"offense"},{26297})
    R("forever","berserking",{"offense"},{20554})
    R("retail","shadowmeld",{"utility"},{58984})
    R("forever","shadowmeld",{"utility"},{20580})
    R("retail","will-to-survive",{"utility","escape"},{59752})
    R("forever","will-to-survive",{"utility"},{1259718})
    R("forever","read-ley-line",{"utility"},{1259705})
    R("forever","skysight",{"utility"},{1259686})
    R("retail","arcane-torrent",{"utility","dispel"},{202719,50613,25046,69179,80483,155145,129597,232633,28730})
    R("retail","gift-of-the-naaru",{"healing"},{28880,59543,59545,121093,59544,59547,59548,59542})
    R("retail","fireblood",{"defense","dispel"},{265221})
    R("retail","bull-rush",{"control","mobility"},{255654})
    R("retail","darkflight",{"utility","mobility"},{68992})
    R("retail","rocket-jump",{"utility","mobility"},{69070})
    R("retail","quaking-palm",{"control"},{107079})
    R("retail","lights-judgement",{"offense"},{255647})
    R("retail","wing-buffet",{"control"},{357214})
end
local specificCounterplay={
    ["ice-block"]="Review whether you held major offensive cooldowns around this protective activation; its actual end is not observed.",
    ["divine-shield"]="Review whether you held major offensive cooldowns until the protection was no longer relevant; its actual end is not observed.",
    ["shield-wall"]="Review your pressure before and after this defensive activation; damage reduction is not measured.",
    ["barkskin"]="Review whether you could change the timing of your pressure around this defensive activation.",
    ["dispersion"]="Review whether you could preserve offensive resources during this defensive activation.",
    ["aspect-of-the-turtle"]="Review which offensive actions you committed around this protection; actual prevention is not established.",
    ["blink"]="Review whether you retained a way to reposition after this movement ability.",
    ["vanish"]="Review what positioning or detection options you had around this escape; successful concealment is not observed.",
    ["polymorph"]="Review whether you had a safe way to avoid or break the attempted control; application is not established.",
    ["frost-nova"]="Review distance and movement options around this root attempt.",
    ["freezing-trap"]="Review your positioning around the trap placement; triggering and control are not observed.",
    ["grounding-totem"]="Review the timing of important targeted spells around this totem; redirection is not established.",
    ["blessing-of-freedom"]="Review whether a movement-control attempt was appropriate around this activation; immunity and removal are not established.",
    ["gladiators-medallion"]="Review the next control opportunity after this recorded activation; do not assume cooldown availability.",
    ["kick"]="Review how you timed subsequent casts; a landed interruption or lockout is not established.",
    ["counterspell"]="Review whether you could create a safer casting opportunity after this activation; lockout is not established.",
    ["pummel"]="Review whether you could vary cast timing or create distance; a successful interruption is not established.",
    ["recklessness"]="Review your defensive resources around this offensive empowerment; its duration is not recorded.",
    ["dragonrage"]="Review whether you could create space or preserve a defensive around this offensive activation.",
    ["spell-lock"]="Review the next casting opportunity without assuming a pet interrupt or lockout landed.",
}
for _,client in ipairs({"retail","forever"})do
    for _,entry in pairs(entries[client])do
        entry.counterplay=specificCounterplay[entry.key]
        if entry.key=="gladiators-medallion" then entry.tags={"utility","defense","escape"}
        elseif entry.key=="silence" then entry.tags={"control","utility","interrupt"}
        elseif entry.key=="charge" then entry.tags={"utility","mobility"}
        elseif entry.key=="dispersion" then entry.tags={"defense","major"}
        elseif entry.key=="voidform" then entry.tags={"offense","major"}
        end
    end
end
-- No fallback across clients or spell names. Return a detached copy.
function K.Get(client,id)
    if type(client)~="string" or type(id)~="number" or id~=id or id<1 or id%1~=0 then return nil end
    local row=entries[client] and entries[client][id]
    if not row then return nil end
    local out={};for k,v in pairs(row) do if k~="tags" then out[k]=v end end
    out.tags={};for i,v in ipairs(row.tags) do out.tags[i]=v end
    return out
end
function K.PrimaryRole(client,id)
    if type(client)~="string" or type(id)~="number" or id~=id or id<1 or id%1~=0 then return nil end
    local row=entries[client] and entries[client][id]
    if not row then return nil end
    for _,tag in ipairs(row.tags)do
        if tag=="secondary" or tag=="noncombat" or tag=="automatic" or tag=="unknown" then return nil end
    end
    return row.tags[1]
end
-- Exact-ID exclusions only. Unknown spells stay in the normal view.
-- These labels describe observations, not proof of their causal parent cast.
function K.NonActivationLabel(client,row)
    if row.category=="noncombat" then return names.noncombat end
    if row.category=="secondary_candidate" then return names.secondary end
    local entry=entries[client] and entries[client][row.id]
    for _,tag in ipairs(entry and entry.tags or {}) do
        if tag=="secondary" or tag=="automatic" or tag=="noncombat" then return names[tag] end
    end
end
function K.CategoryText(entry,translate)
    translate=translate or function(v)return v end
    if not entry then return translate("Unknown") end
    local out={};for _,v in ipairs(entry.tags) do out[#out+1]=translate(names[v] or "Unknown") end
    return table.concat(out," / ")
end
function K.Family(client,id)
    local e=entries[client] and entries[client][id]
    return e and (client..":"..e.key) or (client..":id:"..tostring(id))
end
function K.Matches(client,row,category)
    if not category or category=="all" then return true end
    local e=entries[client] and entries[client][row.id]
    local classified=e and e.tags[1]~="unknown"
    if category=="unknown" then return not classified end
    if row.category=="secondary_candidate" or row.category=="noncombat" or not classified then return false end
    for _,tag in ipairs(e.tags)do
        if tag=="secondary" or tag=="automatic" or tag=="noncombat" or tag=="unknown" then return false end
    end
    for _,tag in ipairs(e.tags)do
        if tag==category or category=="important" and (tag=="major" or tag=="defense" or tag=="control" or tag=="interrupt" or tag=="escape" or tag=="dispel") then return true end
    end
    return false
end
function K.Coverage(record)
    local out={known=0,unknown=0,unavailable=0,restricted=0,omitted=0}
    if type(record)~="table" or type(record.rows)~="table" then return out end
    local seen={}
    for _,row in ipairs(record.rows)do
        if not seen[row.id] then
            seen[row.id]=true
            if K.Matches(record.client,row,"unknown") then out.unknown=out.unknown+1 else out.known=out.known+1 end
        end
    end
    out.unavailable=record.unavailable or 0;out.restricted=record.restricted or 0;out.omitted=record.omitted or 0
    return out
end
function K.Count(client)
    local n=0;for _ in pairs(entries[client] or {}) do n=n+1 end;return n
end
function K.RunSelfTest()
    for client,rows in pairs(entries) do for id,e in pairs(rows) do
        assert(e.client==client and e.id==id and #e.tags>0 and #e.purpose>0 and #e.focus>0 and #e.source>0)
        local expected=e.tags[1]
        for _,tag in ipairs(e.tags)do
            if tag=="secondary" or tag=="noncombat" or tag=="automatic" or tag=="unknown" then expected=nil;break end
        end
        assert(K.PrimaryRole(client,id)==expected)
        for _,tag in ipairs(e.tags) do assert(names[tag]) end
    end end
    local a,b=K.Get("forever",8092),K.Get("forever",8106)
    assert(a.key==b.key and a.rank==1 and b.rank==6)
    assert(K.Get("retail",8092).rank==nil and K.Get("retail",594)==nil and K.Get("forever",47585)==nil)
    assert(K.Get("retail",126664).tags[1]=="secondary" and K.Get("forever",5019).tags[2]=="automatic")
    assert(K.Get("retail",1242805).tags[1]=="unknown")
    assert(K.Get("forever",19305).key=="starshards" and K.Get("forever",19305).rank==7)
    assert(K.Get("invalid",8092)==nil and K.Get("retail",0/0)==nil and K.Get("retail","8092")==nil)
    a.tags[1]="unknown";a.purpose="changed";assert(K.Get("forever",8092).tags[1]=="offense" and K.Get("forever",8092).purpose~="changed")
    return true
end
if ns.Diagnostics then ns.Diagnostics.Register("Combat Review / ability knowledge","health",function()
    if ns.Client and ns.Client.CombatReviewEnabled==false then return "SKIP","Disabled" end
    local ok,result=pcall(K.RunSelfTest)
    return ok and result and "PASS" or "FAIL",ok and (K.Count("retail").." Retail / "..K.Count("forever").." Forever spell IDs; data checks only") or "Ability catalogue validation failed"
end) end


