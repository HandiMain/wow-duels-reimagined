local root="addon/DuelsReimagined/"
local ns={Client={IsSupported=function()return true end}}
assert(loadfile(root.."Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/OpponentRange.lua"))("DuelsReimagined",ns)
local R=ns.OpponentRange
local function bounds(values)
    local p={}
    for _,v in ipairs(values) do p[#p+1]={range=v[1],answer=v[2]} end
    return R.Bounds(p,function(q)return q.answer end)
end
local lo,hi,status=bounds({{10,false},{20,true},{30,true},{15,nil}})
assert(lo==10 and hi==20 and status=="estimated")
lo,hi,status=bounds({{10,true},{20,false}})
assert(lo==nil and hi==nil and status=="conflict")
lo,hi,status=bounds({{10,nil},{20,nil}})
assert(lo==nil and hi==nil and status=="unavailable")
lo,hi=bounds({{10,false}});assert(lo==10 and hi==nil)
lo,hi=bounds({{20,true}});assert(lo==nil and hi==20)
assert(R.Label(10,20,"yards")=="~10–20 yd")
assert(R.Label(10,20,"meters")=="~9–19 m")
assert(R.Label(nil,nil,"yards")=="Unavailable")
local target,combat,inside,attack="peer",false,false,true
local calls,scans=0,0
local hidden={}
issecretvalue=function(v)return v==hidden end
IsInInstance=function()return inside end
UnitGUID=function()return target end
InCombatLockdown=function()return combat end
UnitCanAttack=function()return attack end
UnitCanAssist=function()return not attack end
Enum={SpellBookSpellBank={Player=0},SpellBookItemType={Spell=1}}
C_SpellBook={
    GetNumSpellBookSkillLines=function()scans=scans+1;return 1 end,
    GetSpellBookSkillLineInfo=function()return {itemIndexOffset=0,numSpellBookItems=4}end,
    GetSpellBookItemInfo=function(i)return {spellID=i,itemType=1,isPassive=false,isOffSpec=false}end,
}
C_Spell={
    GetSpellInfo=function(id)return {minRange=id==3 and 5 or 0,maxRange=id==1 and 10 or id==2 and 20 or id==3 and 40 or 30}end,
    IsSpellHarmful=function(id)return id~=4 end,
    IsSpellHelpful=function(id)return id==4 end,
    IsSpellInRange=function(id)calls=calls+1;assert(id~=3,"minimum range spell probed")
        if id==1 then return false elseif id==2 then return true else return hidden end
    end,
}
lo,hi=R.Sample("peer","target");assert(lo==10 and hi==20 and scans==1 and calls==2)
lo,hi=R.Sample("peer","target");assert(lo==10 and hi==20 and scans==1 and calls==4)
target="other";lo,hi=R.Sample("peer","target");assert(lo==nil and hi==nil and calls==4)
target="peer";inside=true;R.Sample("peer","target");assert(calls==4);inside=false
combat=true;attack=false;R.Sample("peer","target");assert(calls==4)
attack=true;R.Invalidate();R.Sample("peer","target");assert(calls==4 and scans==1)
combat=false;attack=false;lo,hi=R.Sample("peer","target");assert(lo==nil and hi==nil and scans==2 and calls==5)
C_Spell.IsSpellInRange=function()error("restricted")end
attack=true;lo,hi=R.Sample("peer","target");assert(lo==nil and hi==nil)
print("Opponent range evidence contracts passed")
