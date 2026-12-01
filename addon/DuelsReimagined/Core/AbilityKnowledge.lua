local _,ns=...
-- Small, curated, client-scoped ability catalogue. Describes an ability,
-- not the outcome of an observed event. No API queries, persistence or scoring.
local K={};ns.AbilityKnowledge=K
local DATE="2026-11-29"
local entries={retail={},forever={}}
local names={offense="Offensive",defense="Defensive",healing="Healing",control="Crowd control",utility="Utility",automatic="Automatic attack",secondary="Secondary effect candidate",noncombat="Non-combat",unknown="Unknown"}
local function Add(client,key,class,category,purpose,focus,source,variants)
    assert(entries[client] and names[category[1]] and type(source)=="string")
    for _,v in ipairs(variants) do
        local id,rank=v[1],v[2]
        assert(not entries[client][id],"Duplicate ability ID")
        entries[client][id]={id=id,key=key,class=class,tags=category,purpose=purpose,focus=focus,source=source,rank=rank,client=client,checked=DATE}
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
-- No fallback across clients or spell names. Return a detached copy.
function K.Get(client,id)
    if type(client)~="string" or type(id)~="number" or id~=id or id<1 or id%1~=0 then return nil end
    local row=entries[client] and entries[client][id]
    if not row then return nil end
    local out={};for k,v in pairs(row) do if k~="tags" then out[k]=v end end
    out.tags={};for i,v in ipairs(row.tags) do out.tags[i]=v end
    return out
end
function K.CategoryText(entry)
    if not entry then return "Unknown" end
    local out={};for _,v in ipairs(entry.tags) do out[#out+1]=names[v] or "Unknown" end
    return table.concat(out," / ")
end
function K.Count(client)
    local n=0;for _ in pairs(entries[client] or {}) do n=n+1 end;return n
end
function K.RunSelfTest()
    for client,rows in pairs(entries) do for id,e in pairs(rows) do
        assert(e.client==client and e.id==id and #e.tags>0 and #e.purpose>0 and #e.focus>0 and #e.source>0)
        for _,tag in ipairs(e.tags) do assert(names[tag]) end
    end end
    local a,b=K.Get("forever",8092),K.Get("forever",8106)
    assert(a.key==b.key and a.rank==1 and b.rank==6)
    assert(K.Get("retail",8092).rank==nil and K.Get("retail",594)==nil and K.Get("forever",47585)==nil)
    assert(K.Get("retail",126664).tags[1]=="secondary" and K.Get("forever",5019).tags[2]=="automatic")
    assert(K.Get("retail",1242805).tags[1]=="unknown")
    assert(K.Get("forever",19305).key=="starshards" and K.Get("forever",19305).rank==7)
    assert(#K.HandbookRanks("forever",10797)==7)
    assert(K.Get("invalid",8092)==nil and K.Get("retail",0/0)==nil and K.Get("retail","8092")==nil)
    a.tags[1]="unknown";a.purpose="changed";assert(K.Get("forever",8092).tags[1]=="offense" and K.Get("forever",8092).purpose~="changed")
    return true
end
if ns.Diagnostics then ns.Diagnostics.Register("Academy / ability knowledge","health",function()
    local ok,result=pcall(K.RunSelfTest);return ok and result and "PASS" or "FAIL",ok and (K.Count("retail").." Retail / "..K.Count("forever").." Forever spell IDs; data checks only") or tostring(result)
end) end


-- Handbook content belongs to the same knowledge owner as recorded ability roles.
-- Source-reviewed pilot, not live verification; no learned-spell claim.
local classSpecs={
 WARRIOR={{71,"Arms"},{72,"Fury"},{73,"Protection"}},
 PALADIN={{65,"Holy"},{66,"Protection"},{70,"Retribution"}},
 HUNTER={{253,"Beast Mastery"},{254,"Marksmanship"},{255,"Survival"}},
 ROGUE={{259,"Assassination"},{260,"Outlaw"},{261,"Subtlety"}},
 PRIEST={{256,"Discipline"},{257,"Holy"},{258,"Shadow"}},
 SHAMAN={{262,"Elemental"},{263,"Enhancement"},{264,"Restoration"}},
 MAGE={{62,"Arcane"},{63,"Fire"},{64,"Frost"}},
 WARLOCK={{265,"Affliction"},{266,"Demonology"},{267,"Destruction"}},
 DRUID={{102,"Balance"},{103,"Feral"},{104,"Guardian"},{105,"Restoration"}},
 DEATHKNIGHT={{250,"Blood"},{251,"Frost"},{252,"Unholy"}},
 DEMONHUNTER={{577,"Havoc"},{581,"Vengeance"},{1480,"Devourer"}},
 MONK={{268,"Brewmaster"},{270,"Mistweaver"},{269,"Windwalker"}},
 EVOKER={{1467,"Devastation"},{1468,"Preservation"},{1473,"Augmentation"}},
}
local classNames={WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",DRUID="Druid",DEATHKNIGHT="Death Knight",DEMONHUNTER="Demon Hunter",MONK="Monk",EVOKER="Evoker"}
local foreverClasses={WARRIOR=true,PALADIN=true,HUNTER=true,ROGUE=true,PRIEST=true,SHAMAN=true,MAGE=true,WARLOCK=true,DRUID=true}
local function Copy(value)
    if type(value)~="table" then return value end
    local out={};for key,item in pairs(value) do out[key]=Copy(item) end;return out
end
function K.ClassName(class)return classNames[class] end
function K.Specs(client,class)
    local result={}
    if client~="retail" and client~="forever" then return result end
    if client=="forever" and not foreverClasses[class] then return result end
    for _,v in ipairs(classSpecs[class] or {}) do
        if client~="forever" or v[1]~=104 then
            result[#result+1]={id=v[1],name=client=="forever" and v[1]==260 and "Combat" or v[2]}
        end
    end
    return result
end
function K.Classes(client)
    local out={}
    for token,name in pairs(classNames) do
        if #K.Specs(client,token)>0 then out[#out+1]={key=token,label=name} end
    end
    table.sort(out,function(a,b)return a.label<b.label end);return out
end
local retailSources={
 "https://www.icy-veins.com/wow/shadow-priest-pvp-rotation-and-playstyle",
 "https://www.icy-veins.com/wow/shadow-priest-pvp-talents-and-builds",
 "https://www.icy-veins.com/wow/shadow-priest-pvp-stat-priority-gear-and-trinkets",
 "https://www.skill-capped.com/wowarticles/guides/shadow-priest-pvp-guide/",
 "https://www.icy-veins.com/wow/arms-warrior-pvp-guide",
}
local foreverSources={
 "https://www.skill-capped.com/wowarticles/forever/guides/shadow-priest-pvp-guide/",
 "https://warcraftforever.games/classes/priest/spells",
 "https://warcraftforever.games/classes/priest",
 "https://eu.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-november-25-2026/639885",
}
local guides={
 retail={PRIEST={[258]={
  title="Shadow Priest",theme={.65,.36,.91},tagline="RANGED DAMAGE  •  PRESSURE  •  CONTROL",
  overview="Make space for your Shadow casts while periodic effects continue to threaten the opponent. Keep a defensive answer available rather than trading every cooldown together.",
  win="Create pressure, draw a defensive response, then use a safe casting opportunity to threaten a finish.",
  featured={{589,"Shadow Word: Pain"},{8092,"Mind Blast"},{47585,"Dispersion"}},
  -- Overview-specific education does not alter combat-recorder classification.
  overviewPage={
   title="Master the Void",iconID=47585,
   checked="2026-12-01",
   overview="Shadow combines persistent damage and control with powerful casting windows. Limited mobility and interrupts make sustained melee pressure challenging.",
   win="Keep Vampiric Touch and Shadow Word: Pain active, draw out enemy protection, then spend Insanity and commit damage during a safe opening.",
   featured={{34914,"Vampiric Touch","Keep this periodic effect active so damage continues when you reposition or defend."},{8092,"Mind Blast","Build Insanity and direct pressure when the opponent cannot easily interrupt you."},{47585,"Dispersion","Use against serious incoming burst; survive the exchange before returning to offense."}},
   steps={{"Build pressure","Maintain Vampiric Touch and Pain; spend Insanity on Shadow Word: Madness."},{"Find a window","Bait an interrupt by cancelling a cast; exploit the opening if it is wasted."},{"Threaten a finish","Use Voidform when safe, after major enemy protection expires."}},
   mistakes={"Wasting Insanity by reaching its cap.","Casting predictably into ready interrupts.","Committing burst into enemy immunity.","Overlapping major defensives unnecessarily."},
   reminders={"Psychic Scream can create casting space.","Save Silence for a meaningful enemy cast.","Archon uses Halo; Voidweaver uses Void Torrent when talented.","Keep Dispersion for dangerous pressure."},
   community="October-November discussions praise spread damage and Blitz gameplay, but describe difficulty casting under focus and finishing 1v1 fights. Separate PTR feedback asks for more mobility, healing and control.",
   communityContext="Retail Midnight Season 2, October-November 2026. Selected live PvP discussions and separate PTR/general feedback; predates 12.1.7. Reviewed December 1, 2026. Not a representative survey or balance verdict.",
   communityDetail="In a Reddit PvP discussion, some players enjoy Shadow's spread damage in Battleground Blitz and find it rewarding when they have time to cast. Others describe being repeatedly targeted in Arena, choosing gear or talents to survive rather than maximize damage, and struggling to secure kills in 1v1. One contributor reports switching to another specialization. The thread contains differing opinions on hero talents and team compositions.\n\nIn a separate Blizzard PTR discussion, contributors ask for improved movement, stronger personal healing and the return of lost control tools. Much of that discussion concerns PvE or general class design; one contributor explicitly says they have not played Shadow since returning. These are requests and personal opinions, not observations of the current live patch.\n\nFor duelists, our teaching takeaway is to practice creating casting opportunities and managing defensive cooldowns. This is our interpretation, not a community ranking or proof of a winning strategy.",
   communitySources={{"Reddit - r/worldofpvp: Spriest","October 2026 | live PvP, Arena, Blitz and 1v1 discussion","https://www.reddit.com/r/worldofpvp/comments/1wzckmr/spriest/"},{"Blizzard Forums - Shadow Priest Improvements","October 30-November 2026 | PTR and general class feedback, not exclusively PvP","https://us.forums.blizzard.com/en/wow/t/shadow-priest-improvements/2396567"}},
   sources={"https://www.wowhead.com/spell=34914/vampiric-touch"},
  },
  abilityPage={checked="2026-12-01",default=8092,sources={"https://www.icy-veins.com/wow/shadow-priest-pvp-rotation-and-playstyle","https://www.icy-veins.com/wow/shadow-priest-pvp-talents-and-builds","https://www.icy-veins.com/wow/shadow-priest-pve-dps-rotation-cooldowns-abilities","https://warcraft.wiki.gg/wiki/12.0"},groups={
   {name="Damage",lessons={
    {id=34914,name="Vampiric Touch",role="Periodic damage",summary="Establish persistent Shadow pressure.",use="Apply when you can cast safely; refresh as expiration approaches.",synergy="Tentacle Slam can apply it when talented; Misery can affect Pain application.",mistake="Forcing a cast while an interrupt is ready."},
    {id=589,name="Shadow Word: Pain",role="Periodic damage",summary="Keeps pressure active while moving or defending.",use="Refresh near expiration; use the instant cast when repositioning.",synergy="Misery, if selected, can apply Pain through Vampiric Touch.",mistake="Repeatedly refreshing a healthy effect instead of taking a useful cast."},
    {id=8092,name="Mind Blast",role="Direct damage • Insanity generation",summary="Build Insanity and apply direct pressure during safe casting windows.",use="When you have room to cast or the opponent has spent their interrupt.",synergy="Mind Devourer can make your next Shadow Word: Madness free and more powerful, when talented.",mistake="Forcing a cast into an available interrupt."},
    {id=335467,name="Shadow Word: Madness",role="Insanity spender",summary="Converts Insanity into immediate and periodic Shadow damage.",use="Spend before reaching the resource cap; prioritize a useful pressure window.",synergy="A Mind Devourer proc changes its cost and damage if talented.",mistake="Capping Insanity or spending burst into immunity."},
    {id=15407,name="Mind Flay",role="Channeled damage",summary="Fills safe casting time with Shadow pressure.",use="Channel when higher-priority spells are unavailable and you can maintain the cast.",synergy="Talent effects can change the channel or replace it; consult your spellbook.",mistake="Standing still to finish a channel when survival requires movement."},
    {id=32379,name="Shadow Word: Death",role="Finishing damage",summary="An instant offensive option against weakened enemies.",use="Use when a meaningful finishing opportunity appears and the backlash risk is acceptable.",synergy="Check learned talents and native tooltip for execute and backlash rules.",mistake="Using it automatically at unsafe health."},
    {id=1227280,name="Tentacle Slam",role="Damage • DoT setup",summary="Applies Vampiric Touch through an instant attack when available.",use="Use to establish or restore pressure without a vulnerable hardcast.",synergy="Other talents may also apply Pain or add damage; inspect the current build.",mistake="Assuming every build applies the same effects."},
    {id=228260,name="Void Eruption",role="Offensive transformation",summary="Opens a Voidform offensive window if selected.",use="Prepare periodic pressure and look for a safe opening before committing.",synergy="Archon and Voidweaver alter the way your offensive windows work.",mistake="Starting a burst window into enemy immunity."},
    {id=120517,name="Halo",role="Archon offensive tool",summary="A build-dependent source of damage and recovery.",use="Coordinate with safe offensive opportunities rather than pressing into immunity.",synergy="Archon talents enhance Halo; actual eligibility and effects depend on the tree.",mistake="Treating Halo as a universal spell for every build."},
    {id=263165,name="Void Torrent",role="Voidweaver channel",summary="A talent-dependent Shadow channel that establishes Entropic Rift.",use="Look for room to channel before spending your offensive resources.",synergy="Voidweaver Rift and replacement-spell interactions depend on your talents.",mistake="Committing to a channel while an interrupt is ready."},
   }},
   {name="Survival",lessons={
    {id=47585,name="Dispersion",role="Major defensive",summary="Reduces incoming damage during dangerous pressure.",use="When the opponent commits a threatening burst window.",synergy="Intangibility, when selected, modifies Dispersion.",mistake="Using it against minor pressure or stacking every defensive."},
    {id=17,name="Power Word: Shield",role="Absorption",summary="Absorbs incoming damage.",use="Use when expecting pressure or preparing to reposition.",synergy="Shield-related talents can change strength or availability.",mistake="Confusing absorption with immunity to interrupts."},
    {id=19236,name="Desperate Prayer",role="Personal recovery",summary="Supports survival through emergency recovery.",use="Use when immediate recovery helps survive the next exchange.",synergy="Check current talents and the native tooltip for its effect.",mistake="Waiting until there is no safe opportunity to act."},
    {id=2061,name="Flash Heal",role="Direct healing",summary="A cast-based recovery option.",use="Heal when the opponent cannot easily punish the cast.",synergy="Check defensive talents and available spell schools after an interrupt.",mistake="Repeatedly hardcasting heals into enemy interruption."},
    {id=586,name="Fade",role="Defensive utility",summary="A short utility window with defensive talent options.",use="Anticipate a dangerous incoming attack if your build supports avoidance.",synergy="Phase Shift can add avoidance when selected; Improved Fade changes protection.",mistake="Assuming untalented Fade always prevents damage."},
    {id=15286,name="Vampiric Embrace",role="Damage-linked recovery",summary="Supports recovery while dealing applicable Shadow damage.",use="Use when you can safely continue offense.",synergy="Check current talent and tooltip; recovery depends on eligible damage.",mistake="Expecting substantial recovery while unable to deal damage."},
   }},
   {name="Control",lessons={
    {id=8122,name="Psychic Scream",role="Nearby fear",summary="Creates breathing room against susceptible opponents.",use="Use to interrupt momentum or make space for a useful cast.",synergy="Damage can break fear; enemy immunities and control reduction matter.",mistake="Assuming fear lasts its full duration."},
    {id=15487,name="Silence",role="Casting denial",summary="Prevents an opponent from freely casting for a window.",use="Save it for meaningful damage, healing or control opportunities.",synergy="Consider the opponent's school access, immunities and your selected talents.",mistake="Spending Silence when the target has no important cast to deny."},
   }},
   {name="Utility",lessons={
    {id=528,name="Dispel Magic",role="Offensive magic dispel",summary="Removes an eligible beneficial magic effect from an enemy.",use="Use against meaningful shields or other removable buffs.",synergy="Identify the effect type; this is not a universal removal tool.",mistake="Wasting globals and mana trying to remove an undispellable effect."},
    {id=32375,name="Mass Dispel",role="Area magic dispel",summary="A talent-dependent answer to certain magical effects.",use="Consider eligible immunities when it is safe to cast.",synergy="Check the current tooltip and talent availability; not every immunity is dispellable.",mistake="Assuming all immunities can be removed."},
    {id=10060,name="Power Infusion",role="Offensive haste",summary="Supports a faster casting window when learned.",use="Use during an opening when you can actually cast.",synergy="Coordinate with available offensive cooldowns.",mistake="Using it just before a long control or defensive window."},
    {id=211522,name="Psyfiend",role="PvP talent • Healing reduction",summary="Summons pressure that can reduce enemy healing.",use="Consider it when the opponent is relying on recovery.",synergy="Requires the applicable PvP talent; the summon can be attacked.",mistake="Assuming the summon will survive or always affect the intended target."},
    {id=1706,name="Levitate",role="Movement utility",summary="Supports floating and slow falling.",use="Use for terrain-related movement where permitted.",synergy="Damage and client rules may affect its availability or persistence.",mistake="Treating it as a dependable combat escape."},
   }},
  }},
  abilities={
   {"Offensive",{589,"Shadow Word: Pain"},{8092,"Mind Blast"},{335467,"Shadow Word: Madness"}},
   {"Defensive",{17,"Power Word: Shield"},{47585,"Dispersion"},{19236,"Desperate Prayer"},{2061,"Flash Heal"}},
   {"Crowd Control",{8122,"Psychic Scream"},{15487,"Silence"}},
   {"Utility",{1706,"Levitate"},{211522,"Psyfiend"}},
  },
  steps={{"Build pressure","Use available periodic damage and direct spells when safe."},{"Find a window","Watch for enemy interrupts and defensive cooldowns."},{"Close the duel","Commit pressure while retaining a way to survive a counterattack."}},
  mistakes={"Casting predictably into an available interrupt.","Spending protection before the opponent commits meaningful pressure.","Assuming a talent-dependent ability is always available."},
  reminders={"Keep a defensive plan.","Look for safe casting opportunities.","Check current talents and tooltips."},
  talents={{"Phase Shift","If selected, Fade can briefly avoid attacks and spells; check the current tooltip."},{"Psyfiend","Consider its pressure and healing-reduction role when learned; do not assume the summon survives."},{"Build selection","Full duel-specific build and validated talent-tree preview are not yet available. Arena builds are not automatically duel builds."}},
  stats="Intellect is a primary damage stat. Both reviewed PvP guides prioritize Haste and Versatility among secondary stats, but one guide's prose conflicts with its listed order. Treat the two as priorities to compare, not fixed duel weights.",
  rotation={{"Opening pressure",{589,"Shadow Word: Pain"},{8092,"Mind Blast"},"A situational pair, not a guaranteed opener. Apply pressure when safe; choose direct casts around interrupts."},{"Defensive response",{17,"Power Word: Shield"},{47585,"Dispersion"},"These are alternative defensive options, not a required sequence. Choose according to pressure and learned talents."}},
  tips={{"Casting windows","Use existing pressure to avoid forcing a vulnerable cast."},{"Resource planning","Spend Insanity according to your learned abilities and available opportunities; no fixed threshold is prescribed."},{"Control","Nearby fear can help create space, but do not assume it applies or lasts for its full tooltip duration."}},
  matchups={WARRIOR={[71]={title="Against Arms Warrior",strategy="Maintain pressure without offering predictable casts to the Warrior. Reassess when they commit mobility or protection.",threats="Charge closes distance; Pummel threatens casting; Spell Reflection can punish a spell. Check current enemy talents.",response="Plan protection before heavy pressure, use space when available, and wait out reflection rather than committing a valuable spell.",opportunity="If an interrupt has actually been spent, look for a safer cast. This is general counterplay derived from the two spec guides, not a tested duel result."}}},
  sources=retailSources,
 }}},
 forever={PRIEST={[258]={
  title="Shadow Priest",theme={.65,.36,.91},tagline="RANGED DAMAGE  •  MANA  •  CONTROL",
  overview="Combine persistent Shadow pressure with careful mana use. Protection, dispels and fear can create casting opportunities; race, level and talent choices change your available tools.",
  win="Keep meaningful pressure while protecting your ability to cast and conserving enough mana for recovery.",
  featured={{589,"Shadow Word: Pain"},{8092,"Mind Blast"},{17,"Power Word: Shield"}},
  overviewPage={
   title="Master Shadow Magic",iconID=15407,
   checked="2026-12-01",
   overview="Shadowform, periodic damage, protection and control support sustained pressure. Unlike Retail, Forever requires careful mana and spell-rank choices; race and talents change your options.",
   win="Maintain Pain and Devouring Plague when learned, use fear to create a casting window, and preserve mana and health for the counterattack.",
   featured={{589,"Shadow Word: Pain","Keep periodic damage active; compare learned ranks and mana costs."},{8092,"Mind Blast","Use direct Shadow damage when you have a safe casting opportunity."},{17,"Power Word: Shield","Absorb pressure and reduce damage-related cast disruption, not enemy interrupts."}},
   steps={{"Prepare","Check Inner Fire, Fortitude and Fear Ward if learned."},{"Create pressure","Maintain Pain and Devouring Plague; cast Mind Blast in safe windows."},{"Manage the finish","Use Psychic Scream or Silence when available, and judge the risk of Shadow Word: Death."}},
   mistakes={"Assuming a shield prevents interrupts.","Ignoring mana and learned spell ranks.","Expecting fear to always last its full duration.","Ignoring nonlethal Shadow Word: Death backlash."},
   reminders={"Compare rank costs and effects; lower is not always better.","Fear Ward can be cast in Shadowform.","Use Vampiric Embrace for sustain if available.","Dispel eligible magic and disease with the appropriate spell."},
   community="November discussions highlight powerful DoTs, finishing burst and physical durability. Some players call the damage excessive; others note crowd control vulnerability and high damage across Forever PvP.",
   communityContext="Forever, November 2026 launch-period discussions. Selected 1v1 and general PvP reports; experiences differ with level, gear and opponent. Reviewed December 1, 2026. Not a representative survey or balance verdict.",
   communityDetail="A German Blizzard forum discussion begins with a Shadow Priest describing unusually strong 1v1 results and frequent fear opportunities. Other contributors describe the specialization as a dangerous opponent, discuss its self-healing and consider gear and level important. One reply challenges the idea that a short fear cooldown guarantees survival when the Priest is controlled.\n\nIn a late-November Reddit discussion, players and opponents highlight persistent damage, powerful Mind Blast and Shadow Word: Death hits, shielding, healing and durability against physical attacks. Some describe these as excessive; another points out that high burst is common across other Forever classes as well. These experiences do not establish numerical tuning or a universal matchup advantage.\n\nFor duelists, our teaching takeaway is to balance damage with mana, control and protection, rather than assuming strong pressure guarantees a win. Reports from lower levels or different gear brackets should not be treated as level-60 test results.",
   communitySources={{"Blizzard Forums (DE) - WTF?! Shadow Priester PvP - OP :D","November 18-19, 2026 | 1v1 and launch-period discussion","https://eu.forums.blizzard.com/de/wow/t/wtf-shadow-priester-pvp-op-d/339239"},{"Reddit - r/wowforever: Shadow priest PvP","Late November 2026 | player and opponent experiences, general PvP","https://www.reddit.com/r/wowforever/comments/1y7lda7/shadow_priest_pvp/"}},
   sources={"https://mobalytics.gg/wow-forever/classes/hydra-s-shadow-pvp-guide","https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-november-25-2026"},
  },
  abilityPage={checked="2026-12-01",default=8092,sources={"https://mobalytics.gg/wow-forever/classes/hydra-s-shadow-pvp-guide","https://warcraftforever.games/classes/priest/spells","https://wow-forever.gg/db/spells/15407-mind-flay/","https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-november-25-2026"},groups={
   {name="Damage",lessons={
    {id=589,name="Shadow Word: Pain",role="Periodic damage • Mana",summary="Keeps pressure active while you move, defend or control.",use="Choose a learned rank that fits the damage needed and mana available.",synergy="Improved Pain and other Shadow talents change its value.",mistake="Refreshing too early or using an expensive rank without purpose."},
    {id=8092,name="Mind Blast",role="Direct damage • Mana",summary="Applies direct Shadow pressure when you have a safe cast.",use="Use after creating room through protection or control.",synergy="Improved Mind Blast and Shadowform can change its value; compare ranks.",mistake="Casting predictably into interrupts or ignoring mana."},
    {id=2944,name="Devouring Plague",role="Periodic damage • Disease",summary="Adds sustained Shadow pressure and a recovery component.",use="Use when the opponent can be meaningfully pressured and mana permits.",synergy="Disease removal can counter it; Shadowform and learned ranks matter.",mistake="Spending mana without considering disease removal."},
    {id=15407,name="Mind Flay",role="Channeled damage • Slow",summary="Deals Shadow damage while slowing the opponent.",use="Use safe channels to maintain pressure or slow a pursuing target.",synergy="Requires the applicable Shadow talent; compare rank costs in Shadowform.",mistake="Treating an instant channel start as a completed channel.",rankIDs={15407,17311,17312,17313,17314,18807}},
    {id=1309595,name="Shadow Word: Death",role="Finishing damage • Backlash",summary="An instant Shadow attack that can damage you if it fails to kill.",use="Use when the finishing opportunity justifies the risk to your health.",synergy="Check the actual rank tooltip; the current exact backlash value has conflicting sources.",mistake="Using it routinely while your own health is low."},
    {id=10797,name="Starshards",role="Night Elf • Arcane channel",summary="Race-specific damage that starts immediately and channels.",use="Use a safe channel when learned and when Shadow casts are not the best option.",synergy="Night Elf availability and channel behavior are client-specific; inspect rank tooltip.",mistake="Assuming an instant start means all damage has already been dealt."},
    {id=5019,name="Shoot",role="Wand attack",summary="Offers repeatable wand damage without a normal spell cast.",use="Consider it when mana conservation matters and positioning permits.",synergy="Requires an appropriate wand; wand damage depends on equipment.",mistake="Continuing a wand attack when you need control or protection."},
   }},
   {name="Survival",lessons={
    {id=17,name="Power Word: Shield",role="Absorption • Mana",summary="Absorbs pressure and reduces damage-related casting disruption.",use="Prepare for incoming damage or a vulnerable casting window.",synergy="Improved Power Word: Shield can increase absorption when talented.",mistake="Treating a shield as immunity to dedicated interrupts."},
    {id=139,name="Renew",role="Periodic healing • Mana",summary="Provides gradual healing rather than instant recovery.",use="Use during a safe healing opportunity outside Shadowform as required.",synergy="Rank and form restrictions matter; healing talents can change effectiveness.",mistake="Waiting for periodic healing to rescue you from immediate lethal pressure.",rankIDs={139,6074,6075,6076,6077,6078,10927,10928,10929}},
    {id=2061,name="Flash Heal",role="Direct healing • Mana",summary="A direct recovery cast.",use="Create space or control before leaving Shadowform to heal when needed.",synergy="Compare learned ranks and mana cost; check form restrictions.",mistake="Leaving yourself exposed to an interrupt with no defensive plan.",rankIDs={2061,9472,9473,9474,10915,10916,10917}},
    {id=588,name="Inner Fire",role="Armor protection",summary="A self-buff that helps against physical pressure.",use="Check before a duel and refresh when needed.",synergy="Improved Inner Fire is a possible anti-melee talent choice.",mistake="Assuming armor protects equally against magical damage.",rankIDs={588,7128,602,1006,10951,10952}},
    {id=15286,name="Vampiric Embrace",role="Damage-linked recovery",summary="Converts eligible Shadow damage into recovery.",use="Use when learned and able to sustain Shadow pressure.",synergy="The November maintenance change distinguishes caster and group healing; use current tooltip.",mistake="Assuming group healing values describe your own solo recovery."},
    {id=6346,name="Fear Ward",role="Fear protection",summary="Protects against an eligible fear effect.",use="Prepare before fighting an opponent with meaningful fear control.",synergy="Blizzard hotfix allows casting it in Shadowform.",mistake="Treating it as immunity to all crowd control."},
   }},
   {name="Control",lessons={
    {id=8122,name="Psychic Scream",role="Nearby fear • Mana",summary="Disrupts susceptible enemies and creates space.",use="Use to escape melee pressure or prepare a cast.",synergy="Improved Psychic Scream and rank choice affect use; fear can break early.",mistake="Planning a cast around guaranteed full fear duration."},
    {id=15487,name="Silence",role="Talent • Casting denial",summary="Denies a meaningful enemy casting window.",use="Save it for important damage, healing or control.",synergy="Requires the Shadow talent and enough mana; check range and current tooltip.",mistake="Using it when the opponent has no meaningful cast to deny."},
    {id=605,name="Mind Control",role="Channeled control",summary="A situational humanoid control spell.",use="Consider only when rules, range and a safe cast permit.",synergy="Target eligibility and PvP control rules affect duration.",mistake="Assuming it is a guaranteed long-duration duel control.",rankIDs={605,10911,10912}},
   }},
   {name="Utility",lessons={
    {id=527,name="Dispel Magic",role="Magic dispel • Mana",summary="Removes eligible magic effects from friend or enemy.",use="Use against meaningful buffs or harmful effects on yourself.",synergy="Rank choice changes the number of eligible effects removed.",mistake="Trying to dispel bleeds, curses or diseases with a magic dispel.",rankIDs={527,988}},
    {id=552,name="Abolish Disease",role="Disease removal",summary="Helps remove eligible disease effects.",use="Consider against disease-based pressure such as Devouring Plague.",synergy="Check learned ability and current tooltip for periodic removal behavior.",mistake="Confusing disease removal with magic dispel."},
    {id=8129,name="Mana Burn",role="Resource pressure",summary="Attacks the mana pool of an eligible opponent.",use="Consider in longer fights when there is time to cast and mana denial matters.",synergy="Improved Mana Burn is a talent option; compare rank costs.",mistake="Spending your own mana on a cast with little strategic value.",rankIDs={8129,8131,10874,10875,10876}},
    {id=15473,name="Shadowform",role="Talent • Offensive stance",summary="Shapes Shadow damage, mana costs and physical protection.",use="Use for Shadow offense when learned; plan recovery before changing form.",synergy="Form rules restrict certain healing spells; Fear Ward is a documented exception.",mistake="Assuming every healing spell can be cast while in form."},
    {id=1243,name="Power Word: Fortitude",role="Preparation buff",summary="Increases stamina.",use="Check your learned buff before an eligible duel.",synergy="Improved Fortitude can strengthen it when talented.",mistake="Ignoring pre-duel protection or assuming buffs cannot be dispelled.",rankIDs={1243,1244,1245,2791,10937,10938}},
    {id=1706,name="Levitate",role="Movement utility",summary="Supports floating and slow falling.",use="Consider when terrain makes it useful and rules permit.",synergy="Check current reagent and learned-spell requirements.",mistake="Relying on it as guaranteed escape from damage."},
   }},
  }},
  abilities={
   {"Offensive",{589,"Shadow Word: Pain"},{8092,"Mind Blast"},{2944,"Devouring Plague"},{1309595,"Shadow Word: Death"}},
   {"Defensive",{17,"Power Word: Shield"},{139,"Renew"}},
   {"Crowd Control",{8122,"Psychic Scream"}},
   {"Utility",{5019,"Shoot"},{10797,"Starshards"}},
  },
  steps={{"Create pressure","Choose learned damage ranks that fit the situation."},{"Protect your cast","Use a shield or control to create space; shielding does not prevent every interrupt."},{"Manage the finish","Watch mana and health. Shadow Word: Death can have backlash when it fails to kill."}},
  mistakes={"Treating a shield as interrupt immunity.","Spending high-cost ranks without considering mana.","Assuming another race or talent tree has the same abilities."},
  reminders={"Compare learned rank tooltips.","Plan protection and recovery.","Treat fear duration as situational."},
  talents={{"Mind Flay","A Shadow talent; check that it is learned before planning around it."},{"Silence","A talent-based control option. Confirm the current tree and tooltip."},{"Shadowform","A Shadow talent that shapes your offensive and recovery choices; check available spell schools."},{"Build selection","Full duel build and stat ordering remain under review. Do not copy a leveling build as a duel recommendation."}},
  stats="Compare spell damage, mana pool, recovery and survivability on your actual gear. A ranked duel stat list has not been verified for Forever.",
  rotation={{"Opening pressure",{589,"Shadow Word: Pain"},{8092,"Mind Blast"},"Use appropriate learned ranks and cast when safe. This is an example of pressure, not a fixed sequence."},{"Defensive response",{17,"Power Word: Shield"},{8122,"Psychic Scream"},"Choose protection or control as appropriate; neither guarantees a safe cast."}},
  tips={{"Intentional rank choice","A lower rank may cost less and produce less effect. Compare actual learned tooltips instead of treating rank choice as an error."},{"Mana planning","Balance offensive expenditure against shielding and recovery."},{"Starshards","Published cast descriptions disagree. A player reports casting; the exact cast/channel behavior remains under review."}},
  matchups={MAGE={[64]={title="Against Frost Mage",strategy="Expect roots and casting disruption. Use your own sustained pressure and create room for safe casts.",threats="Frost Nova can restrict movement; Counterspell can disrupt casting. Do not assume every effect or talent behaves like original Classic.",response="Skill Capped identifies self-dispelling Frost Nova as a useful response. Check learned Dispel Magic and current effect type before relying on it.",opportunity="Reassess after control or an observed interrupt is spent. Specific duel outcomes and exact timings are not verified."}}},
  sources=foreverSources,
 }}},
}
function K.GetHandbook(client,class,spec)
    local byClass=guides[client] and guides[client][class]
    local g=byClass and byClass[spec];if not g then return nil end
    local out=Copy(g);out.checked=DATE;out.status="Research preview - not live verified"
    return out
end
function K.HandbookRanks(client,id)
    local row=K.Get(client,id);local out={}
    if not row then return out end
    for _,v in pairs(entries[client] or {}) do
        if v.key==row.key then out[#out+1]={id=v.id,rank=v.rank} end
    end
    table.sort(out,function(a,b)return (a.rank or 0)<(b.rank or 0) end)
    return out
end
-- Handbook rank preview only; never expand the recorder classification table.
function K.LessonRanks(client,lesson)
    if type(lesson)~="table" or client~="forever" then return {} end
    if lesson.rankIDs then
        local out={}
        for i,id in ipairs(lesson.rankIDs) do out[i]={id=id,rank=i} end
        return out
    end
    return K.HandbookRanks(client,lesson.id)
end
function K.RunHandbookTest()
    local n,m=0,0
    for _,c in ipairs(K.Classes("retail")) do n=n+#K.Specs("retail",c.key) end
    for _,c in ipairs(K.Classes("forever")) do m=m+#K.Specs("forever",c.key) end
    assert(n==40 and m==27)
    assert(#K.Specs("forever","EVOKER")==0 and #K.Specs("unsupported","PRIEST")==0)
    assert(K.GetHandbook("retail","MAGE",258)==nil and K.GetHandbook("forever","PRIEST",257)==nil)
    local r,f=K.GetHandbook("retail","PRIEST",258),K.GetHandbook("forever","PRIEST",258)
    assert(r.featured[3][1]==47585 and f.featured[3][1]==17)
    assert(#K.HandbookRanks("forever",8092)==9 and #K.HandbookRanks("retail",8092)==1)
    for client,classes in pairs(guides) do for class,tracks in pairs(classes) do for id,g in pairs(tracks) do
        local supported=false
        for _,s in ipairs(K.Specs(client,class)) do if s.id==id then supported=true end end
        assert(supported and K.GetHandbook(client,class,id))
        for _,group in ipairs(g.abilities) do for i=2,#group do assert(K.Get(client,group[i][1])) end end
        for _,v in ipairs(g.featured) do assert(K.Get(client,v[1])) end
        assert(#g.sources>=2 and #g.steps==3)
    end end end
    for _,pair in ipairs({{"retail",r},{"forever",f}}) do
        local client,g=pair[1],pair[2];local page=g.abilityPage
        assert(#page.groups==4 and #page.sources>=3)
        local seen,count={},0
        for _,group in ipairs(page.groups) do
            assert(type(group.name)=="string" and #group.lessons>0)
            for _,lesson in ipairs(group.lessons) do
                assert(type(lesson.id)=="number" and not seen[lesson.id])
                seen[lesson.id]=true;count=count+1
                for _,key in ipairs({"name","role","summary","use","synergy","mistake"}) do assert(type(lesson[key])=="string" and #lesson[key]>0) end
                for index,rank in ipairs(K.LessonRanks(client,lesson)) do assert(rank.rank==index or rank.rank==nil) end
            end
        end
        assert(count>=20 and seen[page.default])
        assert((client=="retail" and seen[335467] and not seen[2944]) or (client=="forever" and seen[2944] and not seen[335467]))
    end
    assert(r.overviewPage.featured[1][1]==34914 and f.overviewPage.featured[1][1]==589)
    assert(r.overviewPage.featured[3][1]==47585 and f.overviewPage.featured[3][1]==17)
    assert(r.overviewPage.community~=f.overviewPage.community)
    for _,classes in pairs(guides) do for _,tracks in pairs(classes) do for _,g in pairs(tracks) do
        local o=g.overviewPage
        assert(type(o.title)=="string" and #o.title>0)
        assert(#o.featured==3 and #o.steps==3 and #o.mistakes==4 and #o.reminders==4 and #o.sources>=1 and #o.community>0 and #o.communityContext>0)
        assert(type(o.communityDetail)=="string" and #o.communityDetail>#o.community)
        assert(#o.communitySources>=2)
        for _,entry in ipairs(o.communitySources) do
            assert(type(entry[1])=="string" and #entry[1]>0 and type(entry[2])=="string" and #entry[2]>0)
            assert(type(entry[3])=="string" and entry[3]:match("^https://"))
        end
    end end end
    assert(r.overviewPage.communityDetail~=f.overviewPage.communityDetail)
    assert(r.overviewPage.communitySources[1][3]~=f.overviewPage.communitySources[1][3])
    r.overviewPage.communitySources[1][1]="changed"
    assert(K.GetHandbook("retail","PRIEST",258).overviewPage.communitySources[1][1]~="changed")
    r.overviewPage.featured[1][2]="changed"
    assert(K.GetHandbook("retail","PRIEST",258).overviewPage.featured[1][2]=="Vampiric Touch")
    r.theme[1]=0;assert(K.GetHandbook("retail","PRIEST",258).theme[1]>.5)
    return true
end
if ns.Diagnostics then ns.Diagnostics.Register("Academy / handbook data","health",function()
    local ok,result=pcall(K.RunHandbookTest)
    return ok and result and "PASS" or "FAIL",ok and "67 tracks mapped; two pilot guides; data only" or tostring(result)
end) end
