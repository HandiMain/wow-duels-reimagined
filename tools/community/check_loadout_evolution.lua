local ns={}
assert(loadfile("addon/DuelsReimagined/Core/LoadoutEvolution.lua"))("DR",ns)
local E=ns.LoadoutEvolution
local function item(id,extra)return {id=id,link="|Hitem:"..id..":"..(extra or 0).."|h[Test]|h",level=10}end
local function record()
    local r={client="forever",scope="LOCAL",loadout={gear={},talents={{id=1,tree=1,rank=1,spell=42}},talentRead=true}}
    for _,s in ipairs(E.slots)do r.loadout.gear[s[1]]=item(s[1])end
    return r
end
local a,b=record(),record()
assert(E.Compare(a,b).same)
b.loadout.gear[11],b.loadout.gear[12]=b.loadout.gear[12],b.loadout.gear[11]
b.loadout.gear[5]=item(5,99);b.loadout.gear[1]=nil;b.loadout.gear[16]=item(99)
b.loadout.talents[1].rank=2
local m=E.Compare(a,b)
assert(m.counts.moved==2 and m.counts.modified==1 and m.counts.unknown==1 and m.counts.replaced==1)
assert(m.talentKnown and #m.talents==1 and not m.same)
local e,f=record(),record()
e.loadout.gear[5].link="|Hitem:5:0:0:0:0:0:0|h[Test]|h"
f.loadout.gear[5].link="|Hitem:5:21:17:0:0:0:0|h[Test]|h"
local detail=E.Compare(e,f).gear[5].detail
assert(detail:find("Enchant field changed",1,true) and detail:find("Gem field changed",1,true))
b.loadout.talentPartial=true;assert(not E.Compare(a,b).talentKnown)
b.scope="LOCAL_TEST";assert(not E.Compare(a,b));b.scope="LOCAL";b.loadout=nil;assert(not E.Compare(a,b))
local c,d=record(),record();c.client="retail";d.client="retail";c.loadout.pvpRead=true;d.loadout.pvpRead=true;c.loadout.pvp={{id=7}};d.loadout.pvp={{id=8}}
assert(#E.Compare(c,d).pvp==2)
print("Loadout Evolution: PASS (identical, replacement, swap, variant, unknown, talents, PvP, scope isolation)")
