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
assert(R.Label(nil,30,"meters")=="Within ~28 m")
assert(R.Label(35,nil,"yards")=="Beyond ~35 yd")
assert(R.Label(nil,nil,"yards")=="Range unavailable")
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

-- Isolated presentation fixture: interval endpoints, explicit unknown,
-- separate visible-only eight-Hz cadence, preview and option lifecycle.
local frames={}
local methods={}
function methods:SetPoint(...)self.point={...}end
function methods:ClearAllPoints()self.point=nil end
function methods:SetSize(w,h)self.w,self.h=w,h end
function methods:GetWidth()return self.w end
function methods:SetAllPoints()end
function methods:SetColorTexture(...)self.color={...}end
function methods:EnableMouse()end
function methods:SetJustifyH()end
function methods:SetWordWrap()end
function methods:SetText(v)self.text=v;self.writes=(self.writes or 0)+1 end
function methods:SetTextColor(...)self.textColor={...}end
function methods:SetAlpha(v)self.alpha=v end
function methods:Show()self.shown=true end
function methods:Hide()self.shown=false end
function methods:SetShown(v)self.shown=v end
function methods:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
local function new(parent)
    local f=setmetatable({parent=parent,shown=true},{__index=methods})
    frames[#frames+1]=f;return f
end
function methods:CreateTexture()return new(self)end
CreateFrame=function(_,_,parent)return new(parent)end
local enabled=true
ns.Settings={Get=function(key)if key=="duelHUDRange" then return enabled end return "yards" end}
ns.Style={color={muted={.5,.5,.5},pale={1,.8,.5}},Text=function(p,v)local f=new(p);f:SetText(v);return f end,ConstrainText=function()end}
local parent=new()
local count,l,h=0,10,20
R.Sample=function(g,u)assert(g=="peer" and u=="target");count=count+1;return l,h end
assert(loadfile(root.."UI/OpponentRangeUI.lua"))("DuelsReimagined",ns)
local U=ns.OpponentRangeUI
assert(U.Layout(parent,336,248,"peer",false)==290 and count==1)
local p=frames[2];local value,band,left,right=p.value,p.band,p.leftCap,p.rightCap
assert(value.text=="~10–20 yd" and left.shown and right.shown and band.shown)
local writes=value.writes
U.Tick(.06);assert(count==1)
U.Tick(.065);assert(count==2 and value.writes==writes)
l,h=nil,30;U.Tick(.125);assert(count==3 and value.text=="Within ~30 yd" and not left.shown and right.shown)
l,h=35,nil;U.Tick(.125);assert(value.text=="Beyond ~35 yd" and left.shown and not right.shown)
l,h=nil,nil;U.Tick(.125);assert(value.text=="Range unavailable" and not band.shown and not left.shown and not right.shown)
parent:Hide();local before=count;U.Tick(3);assert(count==before);parent:Show()
assert(U.Layout(parent,336,232,nil,true)==274 and value.text=="~15–20 yd")
U.Tick(2.5);assert(value.text=="Within ~30 yd")
U.Tick(2.5);assert(value.text=="Beyond ~35 yd")
U.Tick(2.5);assert(value.text=="Range unavailable" and not band.shown and count==before)
enabled=false;assert(U.Layout(parent,336,232,nil,true)==232 and not p.shown)
U.Tick(3);assert(count==before)
enabled=true;assert(U.Layout(parent,336,232,"peer",false)==274 and count==before+1)
U.Hide();U.Tick(3);assert(count==before+1 and not p.shown)
print("Opponent range presentation contracts passed")
