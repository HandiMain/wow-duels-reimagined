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
    local ok,result=pcall(K.RunSelfTest)
    return ok and result and "PASS" or "FAIL",ok and (K.Count("retail").." Retail / "..K.Count("forever").." Forever spell IDs; data checks only") or "Ability catalogue validation failed"
end) end


