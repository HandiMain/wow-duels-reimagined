local _,ns=...
-- Client-separated seed rules. Only a positively learned spell can become a
-- reminder. Forever ranks are candidates, not a claim that every rank exists.
local R={};ns.PreparationRules=R
local function Buff(key,class,ids,auras,spec)
    return {key=key,class=class,ids=ids,auras=auras or ids,spec=spec,kind="aura"}
end
-- Choice groups recognize any supported aura; never auto-select a build.
local function Choice(key,class,ids,label,detail,auras)
    return {key=key,class=class,ids=ids,auras=auras or ids,kind="choiceAura",label=label,detail=detail}
end
-- Separate category toggles feed a single Retail poison picker.
R.extraPoisonTalent=381801 -- Dragon-Tempered Blades
-- Forever consumables, highest rank last within each family. Never use
-- the poison crafting spell as the action that coats a weapon.
R.poisonItems={
    {6947,6949,6950,8926,8927,8928}, -- Instant
    {2892,2893,8984,8985,20844}, -- Deadly
    {10918,10920,10921,10922}, -- Wound
    {3775,3776}, -- Crippling
    {5237,6951,9186}, -- Mind-numbing
}
R.retail={
    Choice("prepPaladinAura","PALADIN",{465,317920},"Paladin aura missing","Activate your preferred aura"),
    Choice("prepShield","SHAMAN",{192106,52127},"Elemental shield missing","Activate your preferred shield"),
    Buff("prepFortitude","PRIEST",{21562}),
    Buff("prepShadowform","PRIEST",{232698},{232698,15473},258),
    Buff("prepIntellect","MAGE",{1459}),
    Buff("prepMark","DRUID",{1126}),
    Buff("prepShout","WARRIOR",{6673}),
    Buff("prepSkyfury","SHAMAN",{462854},{462854,204330}),
    Buff("prepBronze","EVOKER",{364342},{381732,381741,381746,381748,381749,381750,381751,381752,381753,381754,381755,381756,381757,381758}),
    {key="prepLethalPoison",class="ROGUE",kind="poison",ids={315584,8679,2823,381664},label="Lethal"},
    {key="prepUtilityPoison",class="ROGUE",kind="poison",ids={3408,381637,5761},label="Non-lethal"},
    {key="prepPet",class="HUNTER",kind="pet",ids={883,83242,83243,83244,83245},specs={[253]=true,[255]=true},revive=982},
    {key="prepPet",class="WARLOCK",kind="pet",ids={30146},specs={[266]=true}},
}
R.forever={
    Buff("prepSpirit","PRIEST",{14752,14818,14819,27841},{14752,14818,14819,27841,27681}),
    Buff("prepShadowProtection","PRIEST",{976,10957,10958},{976,10957,10958,27683}),
    Buff("prepThorns","DRUID",{467,782,1075,8914,9756,9910}),
    Choice("prepArmor","MAGE",{168,7300,7301,7302,7320,10219,10220,6117,22782,22783},"Mage armor missing","Activate your preferred armor"),
    Choice("prepArmor","WARLOCK",{687,696,706,1086,11733,11734,11735},"Warlock armor missing","Activate your preferred armor"),
    Choice("prepAspect","HUNTER",{13165,14318,14319,14320,14321,14322,13163,13161,20043,20190},"Hunter aspect missing","Activate your preferred aspect"),
    Choice("prepPaladinAura","PALADIN",{465,10290,643,10291,1032,10292,10293,7294,10298,10299,10300,10301,19746,19876,19895,19896,19888,19897,19898,19891,19899,19900},"Paladin aura missing","Activate your preferred aura"),
    Choice("prepBlessing","PALADIN",{19740,19834,19835,19836,19837,19838,19742,19850,19852,19853,19854,20217,19977,19978,19979},"Paladin blessing missing","Apply your preferred blessing",{19740,19834,19835,19836,19837,19838,19742,19850,19852,19853,19854,20217,19977,19978,19979,25782,25916,25894,25918,25898,25890}),
    Buff("prepShield","SHAMAN",{324,325,905,945,8134,10431,10432}),
    Buff("prepFortitude","PRIEST",{1243,1244,1245,2791,10937,10938},{1243,1244,1245,2791,10937,10938,21562,21564}),
    Buff("prepInnerFire","PRIEST",{588,7128,602,1006,10951,10952}),
    Buff("prepShadowform","PRIEST",{15473}),
    Buff("prepIntellect","MAGE",{1459,1460,1461,10156,10157},{1459,1460,1461,10156,10157,23028}),
    Buff("prepMark","DRUID",{1126,5232,6756,5234,8907,9884,9885},{1126,5232,6756,5234,8907,9884,9885,21849,21850}),
    Buff("prepShout","WARRIOR",{6673,5242,6192,11549,11550,11551,25289}),
    {key="prepWeapon",class="ROGUE",kind="poisonItem",ids={2842,8681,2835,3420,5763,13220}},
    {key="prepWeapon",class="SHAMAN",kind="weapon",ids={8017,8018,8019,10399,16314,16315,16316,8024,8027,8030,16339,16341,16342,8033,8038,10456,16355,16356,16357,8232,8235,10486,16362}},
    {key="prepPet",class="HUNTER",kind="pet",ids={883},revive=982},
    {key="prepPet",class="WARLOCK",kind="pet",ids={688,697,712,691}},
}
function R.ForClient(kind)
    if kind=="retail" then return R.retail elseif kind=="forever" then return R.forever end
    return {}
end
