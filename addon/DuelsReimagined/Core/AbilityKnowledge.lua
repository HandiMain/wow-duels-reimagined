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
