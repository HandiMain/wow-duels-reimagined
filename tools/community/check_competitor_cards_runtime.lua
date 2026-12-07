local ns={Style={color={gold={1,.8,.2,1},goldDim={.5,.4,.3,1}}}}
assert(loadfile("addon/DuelsReimagined/UI/CompetitorCards.lua"))("DR",ns)
local R=ns.CompetitorCards
RAID_CLASS_COLORS={MAGE={r=.25,g=.78,b=.92}}
CLASS_ICON_TCOORDS={MAGE={.25,.5,.5,.75}}
local frame={}
function frame:CreateTexture()
    local t={}
    for _,m in ipairs({"SetAllPoints","SetPoint","SetWidth","SetHeight"}) do t[m]=function()end end
    function t:SetColorTexture(...) self.color={...};for _,n in ipairs(self.color) do assert(type(n)=="number") end end
    function t:SetAlpha(a) self.alpha=a;assert(type(a)=="number")end
    function t:SetTexture(p) self.path=p end
    function t:SetTexCoord(...) self.uv={...}end
    return t
end
local card=R.New(frame)
R.Paint(card,"MAGE",false,false);assert(card.tint.color[1]==.25 and card.accent.alpha==.9)
R.Paint(card,nil,false,true);assert(card.tint.color[1]==.55 and card.accent.alpha==.45)
R.Paint(card,nil,true,false);assert(card.accent.color[1]==1 and card.accent.alpha==.9)
R.Paint(card,"MAGE",false,false);assert(card.tint.color[1]==.25 and card.accent.alpha==.9)
local icon=frame:CreateTexture();R.Icon(icon,"MAGE");assert(icon.uv[1]==.25);R.Icon(icon,nil);assert(icon.uv[1]==0 and icon.path:find("QuestionMark"))
local composition=R.Composition({{classFile="MAGE"},{class="MAGE"},{},{class="bogus"}})
assert(composition:find("Mage 2",1,true) and composition:find("Unknown 2",1,true))
assert(R.RoleLabel(nil)=="Not reported" and R.RoleLabel("DAMAGER")=="DPS")
assert(R.ClassLabel(nil)=="Unknown class" and R.Composition({})=="")
print("H21 shared card paint/recycle/icon/unknown composition: PASS (Lua mock)")
