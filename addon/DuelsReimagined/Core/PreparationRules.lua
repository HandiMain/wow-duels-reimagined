local _,ns=...
-- Client-separated seed rules. Only a positively learned spell can become a
-- reminder. Forever ranks are candidates, not a claim that every rank exists.
local R={};ns.PreparationRules=R
local function Buff(key,class,ids,auras,spec)
    return {key=key,class=class,ids=ids,auras=auras or ids,spec=spec,kind="aura"}
end
R.retail={
    Buff("prepFortitude","PRIEST",{21562}),
    Buff("prepShadowform","PRIEST",{232698},{232698,15473},258),
    Buff("prepIntellect","MAGE",{1459}),
    Buff("prepMark","DRUID",{1126}),
    Buff("prepShout","WARRIOR",{6673}),
    Buff("prepSkyfury","SHAMAN",{462854},{462854,204330}),
    Buff("prepBronze","EVOKER",{364342},{381732,381741,381746,381748,381749,381750,381751,381752,381753,381754,381755,381756,381757,381758}),
    {key="prepLethalPoison",class="ROGUE",kind="choiceAura",ids={315584,8679,2823,381664},label="Lethal poison missing"},
    {key="prepUtilityPoison",class="ROGUE",kind="choiceAura",ids={3408,381637,5761},label="Utility poison missing"},
    {key="prepPet",class="HUNTER",kind="pet",ids={883,83242,83243,83244,83245},specs={[253]=true,[255]=true},revive=982},
    {key="prepPet",class="WARLOCK",kind="pet",ids={30146},specs={[266]=true}},
}
R.forever={
    Buff("prepFortitude","PRIEST",{1243,1244,1245,2791,10937,10938},{1243,1244,1245,2791,10937,10938,21562,21564}),
    Buff("prepInnerFire","PRIEST",{588,7128,602,1006,10951,10952}),
    Buff("prepShadowform","PRIEST",{15473}),
    Buff("prepIntellect","MAGE",{1459,1460,1461,10156,10157},{1459,1460,1461,10156,10157,23028}),
    Buff("prepMark","DRUID",{1126,5232,6756,5234,8907,9884,9885},{1126,5232,6756,5234,8907,9884,9885,21849,21850}),
    Buff("prepShout","WARRIOR",{6673,5242,6192,11549,11550,11551,25289}),
    {key="prepWeapon","",class="ROGUE",kind="weapon",ids={8681,8687,8691,8696,11341,11342,2823,2835,2837,11357,11358,3408}},
    {key="prepWeapon",class="SHAMAN",kind="weapon",ids={8017,8018,8019,10399,16314,16315,16316,8024,8027,8030,16339,16341,16342,8033,8038,10456,16355,16356,16357,8232,8235,10486,16362}},
    {key="prepPet",class="HUNTER",kind="pet",ids={883},revive=982},
    {key="prepPet",class="WARLOCK",kind="pet",ids={688,697,712,691}},
}
function R.ForClient(kind)
    if kind=="retail" then return R.retail elseif kind=="forever" then return R.forever end
    return {}
end
