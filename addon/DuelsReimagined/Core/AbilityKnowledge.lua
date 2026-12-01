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
  abilityPage={checked="2026-12-01",default=8092,sources={"https://www.icy-veins.com/wow/shadow-priest-pvp-rotation-and-playstyle","https://www.icy-veins.com/wow/shadow-priest-pvp-talents-and-builds","https://www.icy-veins.com/wow/shadow-priest-pve-dps-rotation-cooldowns-abilities","https://warcraft.wiki.gg/wiki/12.0","https://www.wowhead.com/spell=335467/shadow-word-madness"},groups={
   {name="Damage",lessons={
    {id=34914,name="Vampiric Touch",role="Periodic damage",summary="Vampiric Touch is a casted damage-over-time effect. It lets you maintain damage during movement, defense and periods when you cannot safely cast.",use="Establish it early if you have distance. If a Rogue is already in Kick range, consider Tentacle Slam instead when available. Refresh as the effect nears expiration, or restore it after a dispel; a long hardcast is not always worth the risk.",synergy="Misery applies Shadow Word: Pain alongside Vampiric Touch when selected. Tentacle Slam offers another way to apply Touch. Maintain these effects before committing your offensive cooldowns.",mistake="Do not repeatedly hardcast Touch into an opponent waiting to interrupt you. Do not refresh it at the cost of surviving an immediate burst."},
    {id=589,name="Shadow Word: Pain",role="Periodic damage",summary="An instant Shadow damage-over-time spell that keeps the opponent under pressure while you move, shield or prepare a cast.",use="Apply it while moving away from melee, or when you cannot afford a cast. If the opponent removes it, decide whether to reapply immediately or exploit the global they spent on the dispel.",synergy="Misery can apply Pain through Vampiric Touch. Shadowy Insight, when selected, gives Pain a chance to enable an instant Mind Blast. Recognize the proc and take advantage of movement or interrupt pressure.",mistake="Avoid manually refreshing a long-duration Pain just before casting Touch with Misery. Do not assume instant casts are available during a Shadow school lockout."},
    {id=8092,name="Mind Blast",role="Direct damage • Insanity generation",summary="Mind Blast deals direct Shadow damage and builds Insanity. Unlike periodic effects, it delivers pressure as the cast lands and helps prepare your next spender.",use="If an enemy is holding an interrupt, start a cast and cancel deliberately to try to bait it. If they waste the interrupt, use the opening to land Blast. A Shadowy Insight proc is valuable when you must move or cannot risk a normal cast.",synergy="Shadowy Insight can make Blast instant. Mind Devourer can enable a free, stronger Shadow Word: Madness. Spend that proc when it creates useful pressure; if already near the Insanity cap, plan the spender before generating more.",mistake="Do not cast repeatedly into ready interrupts or waste resource generation at the cap. A proc is not a reason to ignore a dangerous enemy attack."},
    {id=335467,name="Shadow Word: Madness",role="Insanity spender",summary="Shadow Word: Madness is the Insanity spender, delivering initial Shadow damage followed by periodic damage. It turns resource generation into meaningful kill pressure.",use="Use after building enough Insanity, especially once enemy protection has ended. Against a dispelling opponent, look for a window after they use their removal spell or while Silence denies their response. Spend before overcapping rather than waiting indefinitely for a perfect burst.",synergy="Mind Devourer can remove the resource cost and increase damage. Voidweaver's Collapsing Void can strengthen an active Entropic Rift through Madness casts when selected. Do not assume hero talents are shared between builds.",mistake="Avoid wasting generated Insanity, spending into immunity or assuming every Madness cast will heal you for a fixed amount. The researched guide and spell records disagree on healing details."},
    {id=15407,name="Mind Flay",role="Channeled damage",summary="A channeled filler that generates Insanity as its ticks occur. Completing a channel requires time and a position from which the opponent cannot easily stop you.",use="When your DoTs are established and Mind Blast is unavailable, channel to build the next spender. If an enemy closes the gap or begins a dangerous cast, stop the channel to move, use control or defend.",synergy="Shattered Psyche is linked to Mind Flay in the current PvP guide; empowered Mind Flay: Insanity is build-dependent. Prioritize a meaningful empowered channel over ordinary filler if it is available and safe.",mistake="Do not finish every channel at all costs. Do not replace an available important spender or urgent defensive response with low-priority filler."},
    {id=32379,name="Shadow Word: Death",role="Finishing damage",summary="An instant finishing attack whose value rises against weakened enemies; a failed kill can expose you to backlash.",use="Look for it after Mind Blast or a spender has pushed the enemy low. Check absorbs and immunity before committing. You can use instant damage while moving, but only if the Shadow school is available.",synergy="Pair with existing periodic pressure and a real finishing opening; an execute-enhancing talent, if learned, changes the attack's value. Backlash can be relevant to breakable control, but exact current interactions are not verified here.",mistake="Do not press it simply because it lights up when your own health is critical. Do not assume a low-health target is guaranteed to die."},
    {id=1227280,name="Tentacle Slam",role="Damage • DoT setup",summary="Tentacle Slam combines direct pressure with instant Vampiric Touch application. It is especially valuable when a conventional Touch cast would expose you to an interrupt.",use="Use to restore Touch while moving or when an opponent is guarding your casting school. If Touch is already healthy, consider saving Slam until you need to reapply rather than spending every available global.",synergy="The current PvP guide links Slam to Insanity generation and DoT application. Additional Pain application depends on the selected interactions; verify Misery and your actual tooltip.",mistake="Do not spend it only for cosmetic burst if you need it shortly to restore pressure. Do not assume every nearby target or every talent build receives identical effects."},
    {id=228260,name="Void Eruption",role="Offensive transformation",summary="Void Eruption opens a Voidform offensive period when the talent is available. The transformation is a window for pressure, not a defensive escape.",use="Prepare DoTs and a useful Insanity reserve first. Try to make the opponent commit an interrupt or major protection before entering. Use the window to pressure with your available offensive spells rather than spending most of it on setup.",synergy="Hero talents change the offensive sequence. Cascading Horrors is a PvP talent tied to Voidform entry; use its control only when available. Coordinate Power Infusion or the appropriate hero ability with a genuine attack window.",mistake="Do not start into Ice Block or a similar immunity, or activate just before you must retreat. Do not assume Voidform provides interrupt immunity."},
    {id=120517,name="Halo",role="Archon offensive tool",summary="Halo is a talent-dependent wave of magic; Archon Shadow builds use it as an offensive component and a source of Insanity.",use="Look for a position where the wave can reach your opponent and you have enough time to use follow-up damage. Pair the opening with established DoTs rather than spending all your burst on a target already protected.",synergy="Archon enhances Halo; do not plan around Voidweaver's Entropic Rift in the same build. The current guide also places Halo in shorter offensive windows between larger cooldowns.",mistake="Avoid using it immediately before losing control of your character. Do not assume it reaches every target at every position or that all Shadow builds have it."},
    {id=263165,name="Void Torrent",role="Voidweaver channel",summary="Void Torrent is a Voidweaver-associated damage channel that generates Insanity and creates Entropic Rift in the researched hero tree.",use="Set up periodic pressure first, then channel when an opponent's interrupt is spent or control has created space. Use the resulting window to follow with available Rift-enhanced spells and spend Insanity.",synergy="Collapsing Void rewards Madness casts during an active Rift. Void Blast and other replacement abilities depend on the actual hero talents and spellbook; use the available versions, not a fixed sequence from another build.",mistake="Avoid opening the Rift into immunity or starting the channel while a melee opponent is free to interrupt. Do not sacrifice survival just to complete it."},
   }},
   {name="Survival",lessons={
    {id=47585,name="Dispersion",role="Major defensive",summary="Dispersion is a major damage-reduction cooldown that can be used while stunned according to the current Retail PvP guide. Normal offensive casting is unavailable while dispersed.",use="Use when an opponent commits burst that your smaller defensives cannot cover, including a dangerous stun sequence. During the defensive window, reposition and plan what you will do when normal spell use returns.",synergy="Intangibility modifies Dispersion if selected. Consider smaller responses such as Shield or Fade before spending it, but do not delay against lethal pressure.",mistake="Do not combine every defensive automatically. Do not expect to keep casting damage during Dispersion or treat it as a complete immunity."},
    {id=17,name="Power Word: Shield",role="Absorption",summary="Power Word: Shield provides absorption and can buy time to reposition. It is a proactive survival tool rather than a replacement for a major defensive.",use="Apply when the enemy is closing distance or when you expect a burst. If Shadow casts are locked out, consider Shield if its own school is available instead of repeatedly attempting a blocked spell.",synergy="Hallucinations can generate Insanity from a successful Shield when talented. Shield can give space for a subsequent recovery cast; opponents may remove eligible magical shields.",mistake="Do not wait until all the incoming damage has already landed. Do not confuse an absorb effect with protection against Kick or similar dedicated interrupts."},
    {id=19236,name="Desperate Prayer",role="Personal recovery",summary="Desperate Prayer is immediate personal recovery and temporarily increases your health capacity. It is useful when there is no time for a normal healing cast.",use="Use when your current health makes the next enemy attack dangerous, especially if a hardcast heal would be interrupted. Reassess after the recovery; use that breathing room to shield, move or control.",synergy="It complements a staged defensive plan: Shield for anticipated damage, Prayer for immediate recovery, Dispersion for heavier pressure. This is a decision framework, not a mandatory order.",mistake="Avoid pressing it at full health with no incoming threat just because it is available. Do not delay until you are already unable to act."},
    {id=2061,name="Flash Heal",role="Direct healing",summary="Flash Heal provides direct cast-based recovery. Its healing school offers an alternative to Shadow offense, but it still requires a successful cast.",use="Create space with fear or after the enemy spends an interrupt. If your Shadow school is locked, consider healing if the Holy school is free and the enemy cannot stop the cast with other control.",synergy="Use Shield before a vulnerable recovery cast when helpful. Do not assume damage-linked healing talents or buffs are active; actual healing depends on your build and PvP modifiers.",mistake="Do not repeatedly hardcast into the enemy's interrupt. If a heal would expose you to a lethal follow-up, choose immediate protection instead."},
    {id=586,name="Fade",role="Defensive utility",summary="Fade can be a short defensive response when supported by the relevant talents. Its ordinary threat effect alone is not a PvP defensive immunity.",use="With Phase Shift active, time Fade just before a recognizable incoming attack or control attempt rather than after it lands. Use the resulting space to move away or prepare a cast.",synergy="Phantasm can remove slows, Translucent Image reduces damage, and Phase Shift adds brief avoidance when selected. These are separate talent effects; confirm which are active in your duel.",mistake="Do not spend a short avoidance window too early or assume untalented Fade has all three effects. A successful dodge requires timing."},
    {id=15286,name="Vampiric Embrace",role="Damage-linked recovery",summary="Vampiric Embrace turns eligible Shadow damage into recovery during its effect. Unlike an immediate heal, its benefit depends on damage you can actually deliver.",use="Activate when you are losing health but still have a credible offensive window. Establish pressure and use safe damage spells during the effect; if you cannot attack, use a different survival response.",synergy="Vampiric Touch and Mind Flay are among the damage tools highlighted in current PvP guidance. Hallucinations can generate Insanity from a successful activation if talented.",mistake="Do not rely on Embrace while fully controlled, out of range or facing immunity. It is not a substitute for emergency damage reduction."},
   }},
   {name="Control",lessons={
    {id=8122,name="Psychic Scream",role="Nearby fear",summary="Psychic Scream is close-range fear. It can stop a melee attack sequence or provide distance for a recovery or offensive cast.",use="When a melee opponent reaches you, fear if they are susceptible, then move or begin a valuable cast. Against a caster, only move into fear range if the benefit outweighs giving up your distance.",synergy="Existing DoTs can shorten breakable fear. Check fear immunity, trinkets and control reduction; an offensive Silence after fear may deny a recovery attempt if appropriate.",mistake="Do not run into melee just to use Scream on cooldown. Do not plan several uninterrupted casts on the assumption the full fear duration is guaranteed."},
    {id=15487,name="Silence",role="Casting denial",summary="Silence denies enemy spellcasting for a limited window, giving you control over a caster's recovery or pressure.",use="Against a caster, use when an important attack, heal or control spell is being attempted. If you have driven the enemy low, Silence can deny a healing response while your damage continues.",synergy="Combine with established DoTs and an offensive window. Scream can create distance first; stagger control rather than overlap it without purpose. Exact school-lock and immunity rules depend on the target.",mistake="Avoid using it on a target with no meaningful spells to deny. Do not waste the entire silence window preparing damage that could have been established earlier."},
   }},
   {name="Utility",lessons={
    {id=528,name="Dispel Magic",role="Offensive magic dispel",summary="Dispel Magic removes an eligible beneficial magical effect from an enemy. It is an offensive utility tool, not a universal cleanse of all effects.",use="Use when removing a shield or important removable buff would make subsequent damage effective. If the target has several buffs, weigh the cost of additional dispels against continuing pressure.",synergy="Hallucinations can turn a successful dispel into Insanity generation if talented. Mass Dispel serves different purposes and may handle certain effects this spell cannot.",mistake="Do not spam it into an opponent with no eligible buff. Do not expect an offensive magic dispel to remove bleeds or every form of immunity."},
    {id=32375,name="Mass Dispel",role="Area magic dispel",summary="Mass Dispel is an area magic-removal spell with special interactions for certain immunities. It requires talent availability and a safe cast.",use="If an opponent uses an immunity that the spell can remove, consider casting it instead of wasting burst into protection. Position the effect carefully and ensure you can survive the cast.",synergy="Mass Dispel has its own eligibility and cast requirements; Hallucinations can add resource value when talented. Follow a successful removal with pressure while the opportunity lasts.",mistake="Do not assume it removes all defensive cooldowns. Do not commit the cast merely because an enemy has a buff icon."},
    {id=10060,name="Power Infusion",role="Offensive haste",summary="Power Infusion increases haste, enabling faster offensive or recovery actions. Its value depends on how much of the window you can actually use.",use="In a duel, use on yourself after preparing your effects and identifying a safe attack window. A wasted enemy interrupt or a well-timed control effect can create that opportunity.",synergy="Coordinate it with Voidform or the appropriate hero-talent pressure window if the build permits. Twins of the Sun Priestess concerns allied targeting and is not a reason to change a solo-duel plan.",mistake="Do not activate into immunity, long crowd control or an unavoidable retreat. Haste does not make hardcasts immune to interruption."},
    {id=211522,name="Psyfiend",role="PvP talent • Healing reduction",summary="Psyfiend is a PvP-talent summon that attacks and applies healing pressure. Its channel can be stopped by destroying the summon.",use="Use when an opponent is likely to rely on healing to survive your damage. Place the summon during an opening when you can follow with meaningful pressure or deny healing through Silence.",synergy="Coordinate with DoTs, a spender or the appropriate hero offensive window. The PvP talent guide identifies healing reduction; actual value and uptime depend on activation and survival.",mistake="Do not assume a summoned Psyfiend is protected or that it will finish its channel. Avoid using it when you have no pressure to capitalize on the healing reduction."},
    {id=1706,name="Levitate",role="Movement utility",summary="Levitate provides floating and slow-fall utility, useful primarily for movement and terrain rather than direct combat power.",use="Consider before crossing permitted water or uneven terrain, or to avoid fall damage while repositioning. In a flat duel area it is usually a low-priority global.",synergy="Its usefulness depends on terrain and whether damage removes the effect in the current client. It does not replace movement tools or fear.",mistake="Do not spend a valuable offensive or survival global on it without a terrain-related purpose. Never use terrain to violate duel rules."},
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
  abilityPage={checked="2026-12-01",default=8092,sources={"https://mobalytics.gg/wow-forever/classes/hydra-s-shadow-pvp-guide","https://warcraftforever.games/classes/priest/spells","https://wow-forever.gg/db/spells/15407-mind-flay/","https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-november-25-2026","https://wow-forever.gg/talents/priest/","https://wow-forever.gg/db/spells/1309595-shadow-word-death/","https://wow-forever.gg/db/spells/1309636-shadow-word-death/","https://talentsforever.com/hotfixes/2026-11-02"},groups={
   {name="Damage",lessons={
    {id=589,name="Shadow Word: Pain",role="Periodic damage • Mana",summary="Shadow Word: Pain is instant periodic Shadow damage, allowing you to apply pressure without a stationary cast. Different trained ranks have different costs and damage.",use="Apply while moving to maintain distance. Let the damage accumulate while you defend against a stronger melee opening. Reapply after removal when the cost is justified.",synergy="Blackout can trigger from eligible Shadow spells when talented; the Forever PvP guide discusses low-rank Pain for proc opportunities. Lower ranks also have weaker scaling, so compare real damage per mana rather than using rank 1 automatically.",mistake="Do not repeatedly refresh a healthy effect or assume a low-rank proc strategy always beats meaningful damage."},
    {id=8092,name="Mind Blast",role="Direct damage • Mana",summary="Mind Blast is direct casted Shadow damage and a core part of your burst, using mana rather than Insanity in Forever.",use="Establish Pain and Plague first if practical. After fear or an enemy interrupt has been spent, land Blast to pressure the target. Consider Death only if their remaining health and your own health make the follow-up worthwhile.",synergy="Improved Mind Blast reduces its cooldown if selected. Dark Inspiration grants a Spirit buff through Blast or a completed Mind Flay channel. Shadowform changes damage and mana efficiency.",mistake="Do not blindly chain Blast into Death against a healthy opponent. Do not stand in melee interrupt range with no plan for a stopped cast."},
    {id=2944,name="Devouring Plague",role="Periodic damage • Disease",summary="Devouring Plague is a disease that deals periodic Shadow damage and contributes recovery. It is available to Priests in Forever rather than only the original Classic racial group.",use="Apply during sustained pressure while keeping sufficient mana for Shield and control. Against a Priest or another disease-removal opponent, watch for the removal before committing to a fresh application.",synergy="Devouring Contagion reduces mana cost if talented; its spread-on-death component is usually irrelevant in a pure 1v1. Shadowform also improves Shadow spell efficiency.",mistake="Do not confuse disease removal with ordinary magic dispel. Repeatedly paying for an immediately removed effect can lose the mana contest."},
    {id=15407,name="Mind Flay",role="Channeled damage • Slow",summary="Mind Flay is a talent-based Shadow channel that slows the opponent while damage ticks occur. The instant start is not equivalent to instant full damage.",use="When you already have distance and DoTs are active, channel to maintain pressure and slow a pursuing enemy. Stop to shield, fear or move if they reach you or begin an important action.",synergy="Improved Mind Flay makes successive ticks stronger. Dark Inspiration triggers on a fully completed channel (also through Mind Blast). Full channels therefore have value, but survival still comes first.",mistake="Do not cancel every safe channel after the first tick. Equally, do not remain stationary in dangerous melee range just to earn a completed-channel bonus.",rankIDs={15407,17311,17312,17313,17314,18807}},
    {id=1309595,name="Shadow Word: Death",role="Finishing damage • Backlash",summary="An instant finisher introduced in Forever. Later pre-launch notes and updated rank records specify backlash of 30% of maximum health if the hit does not kill. Older records still show 10%; confirm your current rank tooltip.",use="Use after Mind Blast and periodic pressure put an opponent within a credible kill range. Account for absorbs, resistance and possible recovery. If the enemy may survive and your health cannot cover backlash plus their next hit, save Death.",synergy="Early Demise increases Death's critical chance against targets at or below 20% health when talented. That threshold is not a guaranteed kill. Shadowform affects its critical damage and mana cost.",mistake="Never treat it as a routine damage button at low personal health. A nonlethal hit can turn a winning position into a loss. Do not assume Shield guarantees safety from backlash."},
    {id=10797,name="Starshards",role="Night Elf • Arcane channel",summary="Starshards is a Night Elf racial Arcane damage channel, not a conventional one-hit instant attack. Its activation can be immediate while damage is delivered over time.",use="Use when you have space to channel and Arcane damage offers a useful alternative. Consider it during a Shadow-school lockout only if the Arcane school is available; verify the exact client behavior.",synergy="Twin Disciplines was corrected to benefit Starshards. Its Arcane school means it should not be treated as a Shadow spell for every talent. Existing rank previews are not proof you know the spell.",mistake="Do not assume it is available to other races. Do not interpret the instant start as full damage already delivered or stand still through dangerous pressure."},
    {id=5019,name="Shoot",role="Wand attack",summary="Shoot uses an equipped wand for repeated damage without spending mana on a normal offensive spell. It trades other actions for steady low-cost pressure.",use="If mana is becoming the limiting resource, the enemy cannot punish you and DoTs are already active, wand attacks can contribute while you preserve mana for a decisive cast or recovery.",synergy="Wand stats and the target's resistance affect its output. It works alongside periodic effects but is not part of a fixed burst sequence.",mistake="Stop when you need to shield, control, move or cast. Do not assume wand shots offer the same pressure as your main Shadow burst."},
   }},
   {name="Survival",lessons={
    {id=17,name="Power Word: Shield",role="Absorption • Mana",summary="Power Word: Shield absorbs damage and reduces damage-induced casting pushback while the shield remains. It can be used in Shadowform.",use="Shield before an expected melee attack or before a vulnerable cast. Against magic-removing opponents, watch whether the absorb is removed; repeated expensive shields can become a mana problem.",synergy="Improved Power Word: Shield increases protection if talented. Equal-or-higher-rank replacement was fixed before launch, but ordinary recast restrictions still apply. Compare rank and mana cost.",mistake="Do not confuse prevention of damage pushback with immunity to Kick, Counterspell or other interrupts. Avoid assuming a lower rank will replace a stronger active shield."},
    {id=139,name="Renew",role="Periodic healing • Mana",summary="Renew heals periodically rather than immediately. It needs time to deliver value and may require leaving Shadowform under the actual healing rules.",use="Use when fear, distance or a lull in pressure gives you time to recover. If incoming damage threatens to end the duel immediately, prioritize an appropriate shield or immediate recovery instead.",synergy="Compare learned ranks, mana costs and healing. A low rank may also serve as an expendable buff against removal, but it is not automatically efficient healing.",mistake="Do not wait until critically low health and expect the first ticks to save you. Do not leave form at an unsafe moment just to apply Renew.",rankIDs={139,6074,6075,6076,6077,6078,10927,10928,10929}},
    {id=2061,name="Flash Heal",role="Direct healing • Mana",summary="Flash Heal is a faster cast-based recovery option at the expense of mana. Unlike damage-linked recovery, it can heal without dealing damage to the opponent.",use="Use after creating enough distance or control to leave Shadowform safely if required and land the cast. Decide whether the gained health is worth the lost offensive time and mana.",synergy="Shield helps against damage pushback but not dedicated interrupts. Compare learned rank tooltips and consider the mana needed to return to Shadowform and resume offense.",mistake="Avoid repeated panic heals while the enemy can interrupt or keep you pinned. Do not assume group-oriented healing talents increase your own self-cast in the same way.",rankIDs={2061,9472,9473,9474,10915,10916,10917}},
    {id=588,name="Inner Fire",role="Armor protection",summary="Inner Fire provides armor protection, making it especially relevant against physical attackers. It is a preparation tool and can be vulnerable to eligible dispels.",use="Apply an appropriate learned rank before a duel. Against a melee opponent, maintain meaningful armor when the effect is lost and you have a spare action; against a caster, weigh its value against other preparation.",synergy="Improved Inner Fire is a defensive talent option highlighted in the anti-melee build research. Armor complements Shadowform's physical mitigation but does not reduce every kind of damage.",mistake="Do not assume armor protects against all magical attacks. Do not spend precious mana reapplying a buff at a moment when a shield or control spell is more urgent.",rankIDs={588,7128,602,1006,10951,10952}},
    {id=15286,name="Vampiric Embrace",role="Damage-linked recovery",summary="Vampiric Embrace converts qualifying Shadow damage into healing. Blizzard's November 16 maintenance notes reduced the group coefficient but doubled the caster's benefit, preserving the previous solo result.",use="Apply early when you expect a sustained exchange and can keep damage going. Use your DoTs and safe direct damage to support recovery rather than abandoning all pressure at the first sign of lost health.",synergy="Blizzard's published base coefficients imply 20% personal recovery from eligible Shadow damage before applicable modifiers; actual healing is not guaranteed. Embrace healing no longer critically strikes per pre-launch notes.",mistake="Do not read the group coefficient as the caster's solo value. Do not rely on Embrace to recover without eligible damage or through an enemy immunity."},
    {id=6346,name="Fear Ward",role="Fear protection",summary="Fear Ward protects against an eligible fear effect. Forever makes it available beyond the original Classic racial restrictions; actual availability depends on level and training.",use="Apply before facing opponents with meaningful fear abilities, such as a Priest mirror. If the ward is consumed or removed, reassess before relying on it again.",synergy="Blizzard's November 9 hotfix allows Fear Ward without leaving Shadowform. Pair it with awareness of the enemy's control and available dispels.",mistake="Do not assume the ward stops stuns, roots or every other control effect. Do not unnecessarily leave Shadowform to apply it."},
   }},
   {name="Control",lessons={
    {id=8122,name="Psychic Scream",role="Nearby fear • Mana",summary="Psychic Scream fears nearby susceptible enemies. It is a powerful way to recover momentum when a melee opponent has already closed the distance.",use="Use to stop a dangerous exchange, then choose a recovery cast, reposition or prepare burst. If your DoTs break fear early, adapt immediately rather than insisting on the planned cast.",synergy="Improved Psychic Scream reduces cooldown when talented. Rank selection can conserve mana when the target-count difference is irrelevant; inspect actual learned ranks. Blackout is proc-based, not an on-demand replacement.",mistake="Do not approach an opponent unnecessarily just to fear. Never assume a full duration against existing DoTs, immunity or control-reduction effects."},
    {id=15487,name="Silence",role="Talent • Casting denial",summary="Silence is a Shadow talent that prevents casting and also has an interrupt component according to the current Forever talent record.",use="Use to deny an important spell, particularly a heal as your pressure becomes threatening. If you need space to cast yourself, use it when the opponent can meaningfully disrupt that plan through spells.",synergy="The current talent record lists a 5-second silence and 3-second interrupt effect; PvP rules and target immunities can change actual results. Combine with Mind Blast or recovery after establishing the opening.",mistake="Do not spend it on an opponent without meaningful casting opportunities. Do not overlap your entire fear window with Silence unnecessarily."},
    {id=605,name="Mind Control",role="Channeled control",summary="Mind Control is a casted, channeled humanoid control spell. Its activation and duration are situational in PvP.",use="Consider when a normal damage race is unfavorable and a successful channel could buy time for cooldowns. It requires a vulnerable cast; keep enough distance or control to attempt it safely.",synergy="Hydra's Forever guide identifies Mind Control as an occasional interrupt bait or delay for Psychic Scream. A Gnome's Confounding Flash can create a setup when learned, but existing DoTs may break that control.",mistake="Do not treat it as reliable instant control. Avoid using a long cast when a simpler fear or defensive action is more useful.",rankIDs={605,10911,10912}},
   }},
   {name="Utility",lessons={
    {id=527,name="Dispel Magic",role="Magic dispel • Mana",summary="Dispel Magic removes eligible harmful magic from a friendly target or beneficial magic from an enemy. Its learned ranks affect removal capability.",use="Use on yourself to remove a removable magical root when escape matters, or on an enemy to strip an important shield before burst. Compare the mana spent against the value gained.",synergy="Higher learned ranks can remove more effects. Use Abolish Disease for eligible diseases instead; neither handles every effect type. Opponents may use extra buffs to make targeted removal less reliable.",mistake="Do not spam dispel into curses, bleeds or undispellable effects. Do not expect a specific buff to be removed every time when several eligible effects are present.",rankIDs={527,988}},
    {id=552,name="Abolish Disease",role="Disease removal",summary="Abolish Disease removes eligible diseases and provides ongoing disease removal according to its spell behavior. It is particularly relevant in Priest mirrors.",use="Use when Devouring Plague or another dangerous eligible disease is active, or when repeated disease application makes ongoing removal valuable. Choose the appropriate removal tool for the threat.",synergy="The November pre-launch fix prevents Cure Disease and Abolish Disease from breaking Shadowform. This lets you keep offensive form while handling eligible diseases.",mistake="Do not use it to remove ordinary magical buffs, curses or bleeds. Do not leave Shadowform solely because older Classic descriptions suggested a restriction."},
    {id=8129,name="Mana Burn",role="Resource pressure",summary="Mana Burn attacks the mana of an eligible opponent, adding resource denial to your normal damage plan.",use="Consider a healer or caster duel that is turning into a long resource contest. Cast when you have distance or after their interrupt is spent. Against a non-mana target, prioritize other actions.",synergy="Improved Mana Burn can shorten the cast when talented. Combine mana pressure with DoTs and meaningful dispels, but compare the cost of your rank against the mana you can deny.",mistake="Do not burn mana when a direct attack could secure the duel or when your own survival depends on conserving mana. Do not repeatedly cast into interrupts.",rankIDs={8129,8131,10874,10875,10876}},
    {id=15473,name="Shadowform",role="Talent • Offensive stance",summary="Shadowform improves Shadow damage, halves Shadow spell mana costs, increases their critical damage bonus and reduces incoming physical damage in the current talent record. Normal healing spells remain restricted.",use="Stay in form for most offensive exchanges when learned. Leave only when a necessary healing action justifies losing those advantages, preferably after creating distance or control.",synergy="Shield and Fear Ward are usable in form; disease removal no longer breaks it under the documented fixes. Vampiric Embrace provides damage-linked recovery without ordinary healing casts.",mistake="Do not copy original Classic form restrictions or Retail Insanity mechanics into Forever. Do not leave form repeatedly for small heals without accounting for the mana and lost protection."},
    {id=1243,name="Power Word: Fortitude",role="Preparation buff",summary="Power Word: Fortitude increases stamina, providing a larger health buffer for your duel. Ranks differ in cost and benefit.",use="Use an appropriate learned rank during preparation. If removed in combat, decide whether reapplying provides more value than an immediate offensive or survival action.",synergy="Improved Fortitude increases its benefit when talented. Some PvP players use cheaper expendable buffs against dispel-heavy opponents; this is situational, not a guarantee of protecting key buffs.",mistake="Do not use a low-rank buff as your primary preparation when a meaningful higher rank is available. Do not assume every buff remains active throughout the duel.",rankIDs={1243,1244,1245,2791,10937,10938}},
    {id=1706,name="Levitate",role="Movement utility",summary="Levitate provides floating and slow-fall movement utility. Its duel value is highly dependent on terrain and the rules of the location.",use="Use before an eligible movement situation where floating or preventing fall damage matters. In a normal flat duel, preserve your mana and actions for relevant spells.",synergy="Check learned availability, reagent requirements and whether damage removes the effect. It does not substitute for Psychic Scream, slowing an opponent or direct protection.",mistake="Do not try to exploit terrain outside the permitted duel area. Do not spend a combat action on Levitate without a concrete movement benefit."},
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

-- Build guidance is separate from observed combat event classifications.
-- Retail profiles are situational advice, not certified loadouts.
local buildGuides={
 retail={
  checked="2026-12-01",
  sources={"https://www.icy-veins.com/wow/shadow-priest-pvp-talents-and-builds","https://www.icy-veins.com/wow/shadow-priest-pvp-rotation-and-playstyle","https://murlok.io/priest/shadow/solo","https://murlok.io/priest/shadow/archon/solo","https://www.icy-veins.com/wow/shadow-priest-pvp-stat-priority-gear-and-trinkets","https://www.icy-veins.com/wow/shadow-priest-pvp-best-races-and-racials","https://warcraft.wiki.gg/wiki/Macro_conditionals"},
  profiles={
   {name="Voidweaver",icon=263165,subtitle="Rift-based pressure",summary="A researched offensive direction: establish DoTs, create a casting opening and use the Voidweaver window to spend Insanity. Published arena and Blitz guidance is not proof of optimal solo dueling.",strength="Entropic Rift and its follow-up talents reward a safe offensive window. Tentacle Slam restores pressure when hardcasting is unsafe.",swap="When targeted, consider Fade-based avoidance and Intangibility. Against healing, consider Psyfiend instead of a less relevant PvP talent.",hero="Voidweaver"},
   {name="Archon",icon=120517,subtitle="Halo-based pressure",summary="Alternative hero path that uses Halo and Archon interactions rather than Entropic Rift. Compare how easily you can maintain pressure against the opponent.",strength="Halo contributes damage and Insanity; sustained pressure matters when long casts are repeatedly disrupted.",swap="Choose the hero path in Blizzard Talents. Do not mix Voidweaver-only mechanics into this build.",hero="Archon"},
   {name="Versatile duel",icon=17,subtitle="Situational guidance",summary="Build around a reliable defensive plan, DoT application and meaningful control. This is a decision profile, not an exact talent allocation.",strength="Retain tools for casting disruption, recovery and pressure.",swap="Review Phase Shift, Psyfiend and Mind Trauma according to your opponent."},
   {name="Anti-melee",icon=47585,subtitle="Survival and spacing",summary="Prioritize surviving sustained physical pressure and creating space before committing to a long cast. No fixed loadout is asserted.",strength="Dispersion and Intangibility cover dangerous burst; Fade-based avoidance and Psychic Scream may help regain space.",swap="Consider Driven to Madness when its melee-trigger condition applies; assess Phase Shift and Cascading Horrors against the actual opponent."},
   {name="Anti-caster",icon=15487,subtitle="Control and dispels",summary="Protect casting opportunities and deny key enemy spells. Choose talent options according to dispellable protections and enemy healing.",strength="Silence, offensive Dispel Magic and eligible Mass Dispel interactions can open pressure windows.",swap="Psyfiend can pressure recovery; Mind Trauma rewards relevant completed casts. Never assume every immunity is dispellable."},
  },
  talents={
   {"Class","Fade",586,"Survival","With the right talents, Fade offers defensive value. Time it for a meaningful incoming threat, not simply on cooldown."},
   {"Class","Mass Dispel",32375,"Counterplay","Use against an eligible magical immunity when you have time to cast. Do not assume it removes every defensive."},
   {"Class","Power Infusion",10060,"Offense","Commit haste when you can use the window, not immediately before unavoidable control."},
   {"Class","Twin Disciplines",nil,"Stats","A passive stat option. Compare actual current tooltip and your defensive needs."},
   {"Shadow","Dispersion",47585,"Survival","Major mitigation, usable in some control situations. Avoid stacking defensives without reason."},
   {"Shadow","Intangibility",nil,"Survival","Improves Dispersion's recovery/cooldown in the reviewed guide. Useful when focused."},
   {"Shadow","Tentacle Slam",1227280,"Pressure","Instant Vampiric Touch application avoids a vulnerable hardcast when available."},
   {"Shadow","Mind Devourer",nil,"Pressure","A proc can make the next Shadow Word: Madness free and stronger. Plan resources rather than wasting generation."},
   {"Shadow","Void Apparitions",nil,"Pressure","Midnight Apex talent. Review the current tooltip; do not import historical talent trees."},
   {"Hero","Void Torrent",263165,"Voidweaver","Channel to create Rift during a safe opening; not an Archon talent.","Voidweaver"},
   {"Hero","Collapsing Void",nil,"Voidweaver","Spending Madness during Rift can strengthen that window if selected.","Voidweaver"},
   {"Hero","Halo",120517,"Archon","Use Halo when you can follow up with pressure.","Archon"},
   {"PvP","Phase Shift",nil,"Survival","Brief avoidance tied to Fade when the PvP talent is active. Anticipate a telegraphed attack."},
   {"PvP","Psyfiend",211522,"Anti-healing","Deploy when enemy recovery matters and you can exploit the window. It can be destroyed."},
   {"PvP","Driven to Madness",nil,"Anti-melee","Conditional Insanity from melee attacks outside Voidform; compare opportunity cost with other options."},
   {"PvP","Cascading Horrors",nil,"Control","Adds a control/damage effect on entering Voidform in the reviewed guide. Check current activation and range."},
   {"PvP","Mind Trauma",nil,"Haste","Relevant completed casts can steal Haste. Value depends on whether the opponent allows those casts."},
  },
  sections={
   Stats={{"Intellect","Primary offensive scaling. Compare PvP item levels rather than only the item's ordinary item level."},{"Haste and Versatility","Haste helps use casting openings and maintain pressure; Versatility improves output and reduces damage taken. Reviewed guides disagree on exact order. There is no verified universal 1v1 weight."},{"Mastery and critical strike","Compare with actual effects and build choices. Do not treat arena averages or a fixed percentage as a required duel target."}},
   Gear={{"Competitive PvP equipment","Use current-season PvP gear as the comparison baseline. Compare PvP item level, secondary stats and set effects in native item tooltips."},{"Weapon, armor and accessories","Weapon throughput matters; armor slots and accessories should support your Haste/Versatility and survival goals. A full slot-by-slot verified item list is not yet available."},{"Trinkets","A crowd-control escape can be essential in matchups decided by a stun or silence. Compare offensive and defensive alternatives with duel rules. Arena popularity is a reference, not a proven duel ranking."}},
   Enhancements={{"Gems and enchants","Favor relevant Haste/Versatility options where eligible. Check native socket and enchant requirements; exact current-season item IDs and effect values remain under review."},{"Other upgrades","Embellishments and Omnium Folio are patch-specific. Do not assume a PvE or group-oriented effect activates in a duel; verify the tooltip and PvP rules before recommending a specific upgrade."}},
   Racials={{"Human","Will to Survive can remove a stun; account for shared cooldown restrictions with other control escapes."},{"Dwarf","Stoneform is a defensive option against eligible harmful effects, useful when physical or removable periodic damage matters."},{"Undead","Will of the Forsaken is a situational escape from eligible fear, charm and sleep; compare shared cooldown rules."},{"Night Elf","Shadowmeld can deny a predictable targeted action when timed correctly. It is not a guaranteed combat reset."},{"Other races","No universally best duel race is established. Review the current race's native abilities and opponent-specific value."}},
   Macros={{"Self shield","Keep the opponent targeted while casting Power Word: Shield on yourself.","#showtooltip Power Word: Shield\n/cast [@player] Power Word: Shield"},{"Self heal","Keep the opponent targeted during an intentional healing cast.","#showtooltip Flash Heal\n/cast [@player] Flash Heal"},{"Focus Silence","Only useful when you explicitly set a hostile focus; in a pure duel your current target is often enough.","#showtooltip Silence\n/cast [@focus,harm,nodead] Silence"}},
  },
 },
 forever={
  checked="2026-12-01",
  sources={"https://talentsforever.com/priest/builds","https://conquestcapped.com/guides/wow-forever/shadow-priest-pvp-talents/","https://conquestcapped.com/guides/wow-forever/shadow-priest-pvp-stats/","https://conquestcapped.com/guides/wow-forever/shadow-priest-pvp-gear/","https://conquestcapped.com/guides/wow-forever/shadow-priest-pvp-enchants/","https://talentsforever.com/priest/60/00530020133-3-45002221201312051-12","https://talentsforever.com/priest/60/023310101222-3-45002221201312051-12","https://talentsforever.com/priest/60/00530020133001--45002221201312251-12","https://warcraft.wiki.gg/wiki/Macro_conditionals"},
  notes={
   [14747]="Improved Inner Fire: stronger armor and more charges against repeated physical hits. Compare this against Early Demise for finishing pressure.",
   [15326]="Blackout: eligible Shadow spells can proc a stun. It is not an on-demand control button; full investment opens Improved Psychic Scream.",
   [15392]="Improved Psychic Scream: reduces the cooldown, not the fear duration. Useful when repeated melee engagements decide survival.",
   [15487]="Silence: deny an important cast or a healing response. Avoid overlapping control without a purpose.",
   [15473]="Shadowform: improves Shadow offense and mana efficiency with physical mitigation; plan safe recovery when leaving form.",
   [1310076]="Early Demise: improves Death's critical chance against low-health targets. It does not remove backlash risk.",
   [14523]="Silent Resolve: reduces duration of certain incoming controls in Forever. Valuable when losing casts to control.",
   [14531]="Martyrdom: Focused Casting after qualifying critical hits improves casting resilience; not guaranteed interrupt immunity.",
   [14748]="Improved Shield: larger absorbs buy time; shielding does not stop dedicated interrupts.",
   [14521]="Meditation: casting-time mana regeneration helps longer exchanges; compare with shorter burst-oriented alternatives.",
   [14751]="Inner Focus: use a free spell window intentionally, such as a meaningful Mind Blast or recovery cast.",
   [14750]="Improved Mana Burn: consider when a caster matchup becomes a resource contest.",
   [1309950]="Devouring Contagion: cheaper Plague is useful in sustained fights. Spread on death is not important in a pure 1v1.",
   [1225139]="Improved Mind Flay: rewards completing useful channels; move or defend if continuing becomes unsafe.",
   [1326159]="Dark Inspiration: rewards Mind Blast or completed Flay with Spirit. A group-oriented benefit is not necessarily the best duel choice.",
   [15286]="Vampiric Embrace: damage-linked recovery can sustain pressure when you can deal eligible Shadow damage.",
   [15260]="Shadow Focus: helps Shadow hit reliability. Check your actual PvP hit needs; no fixed cap is asserted.",
   [14913]="Twilight Focus: helps resist damage-induced cast disruption, not all interrupts.",
   [402000]="Soul Warding: shield-related talent; use its current native tooltip to assess the benefit against repeated pressure.",
   [15273]="Improved Mind Blast: more frequent direct pressure trades points away from other early talents.",
   [17322]="Shadow Reach: spacing can create safer casting windows against melee or short-range control.",
  },
  sections={
   Stats={{"Stamina","A larger health buffer can let you survive an opening and create a recovery window. Compare against damage gained from alternative gear."},{"Spell damage","Improves meaningful damage per cast and tick. Shadow damage is useful when your main offensive spells are Shadow; compare with general spell damage if recovery matters."},{"Mana and regeneration","Intellect, Spirit and mana effects matter when a duel becomes a long resource contest. Meditation and rank choice affect efficiency."},{"Hit and critical strike","Hit improves reliability; crit can contribute burst and interacts with Shadowform. Actual PvP hit requirements and optimal weights are not established here."}},
   Gear={{"Rare PvP armor","Research candidates include the damage-oriented Premier Voidcloth (Alliance) and Premier Satin (Horde) sets. Confirm faction item names and rank requirements in the current client."},{"Set bonuses","Published rare-set bonuses include spell damage/healing, a Psychic Scream duration bonus and stamina at different set thresholds. Compare actual tooltips before breaking a set; epic sets use different thresholds."},{"Weapon and accessories","Prioritize accessible spell-damage weapons, then balance stamina, mana and useful control or escape effects. Compare rank gear and pre-raid options; no verified universal BiS list is asserted."}},
   Enhancements={{"Chest","Major Stamina is a researched survival option; compare Mystic Rugged Armor Kit's armor and spell-power trade-off against your opponent."},{"Other armor and weapon slots","Choose eligible stamina, spell damage or movement enhancements based on your actual gear and rules. Exact full slot list is pending."},{"Consumables and profession tools","Potions and engineering can alter duels considerably. Check the duel or tournament rules rather than assuming every item is permitted."}},
   Racials={{"Dwarf","Stoneform is relevant against eligible bleeds, poisons and diseases; Chastise and Desperate Prayer have their own restrictions."},{"Undead","Will of the Forsaken counters eligible fear, charm and sleep. Touch of Weakness helps against melee; Dark Sacrifice trades health for mana, risky under pressure."},{"Troll","Hex of Weakness can reduce healing and melee attack power. Shadowguard adds reactive pressure; consider Berserking during a safe window."},{"Night Elf","Starshards is an Arcane channel. Elune's Grace offers physical avoidance under its current rules."},{"Gnome","Confounding Flash is breakable nearby control; DoTs may end it early. Check whether Contingency Plan can target you before relying on it."},{"Human","Feedback can punish enemy mana users. Divine Grace is ally-only in the reviewed record; do not treat it as a self-heal. Will to Survive is situational stun removal."}},
   Macros={{"Self shield","Keep your hostile target while casting a learned Shield rank on yourself.","#showtooltip Power Word: Shield\n/cast [@player] Power Word: Shield"},{"Self dispel","Remove eligible magic effects from yourself without switching target.","#showtooltip Dispel Magic\n/cast [@player] Dispel Magic"},{"Self heal","A deliberate healing cast; check Shadowform and available spell ranks first.","#showtooltip Flash Heal\n/cast [@player] Flash Heal"}},
  },
 },
}
function K.GetBuildGuide(client,class,spec)
    if class~="PRIEST" or spec~=258 then return nil end
    local g=buildGuides[client];return g and Copy(g)
end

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
