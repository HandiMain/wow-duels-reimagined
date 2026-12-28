local ns={Style={color={gold={1,.8,.2,1},goldDim={.5,.4,.3,1},nav={.1,.1,.1,1},pale={1,.9,.8,1}}},Tooltips={Bind=function()end}}
assert(loadfile("addon/DuelsReimagined/UI/CompetitorCards.lua"))("DR",ns)
local R=ns.CompetitorCards
RAID_CLASS_COLORS={MAGE={r=.25,g=.78,b=.92}}
CLASS_ICON_TCOORDS={MAGE={.25,.5,.5,.75}}
local frame={}
function frame:CreateTexture()
    local t={}
    for _,m in ipairs({"SetAllPoints","SetPoint","SetWidth","SetHeight","SetSize"}) do t[m]=function()end end
    function t:SetColorTexture(...) self.color={...};for _,n in ipairs(self.color) do assert(type(n)=="number") end end
    function t:SetAlpha(a) self.alpha=a;assert(type(a)=="number")end
    function t:SetTexture(p) self.path=p end
    function t:SetTexCoord(...) self.uv={...}end
    function t:SetVertexColor(...) self.vertex={...}end
    return t
end
function ns.Style.Skin(_,face,opts)
    local groups={}
    for i=1,4 do
        local t=frame:CreateTexture()
        groups[i]={regions={t}}
    end
    return {groups=groups}
end
local card=R.New(frame)
R.Paint(card,"MAGE",false,false);assert(card.face[1]<card.face[3] and card.accent.alpha==.8)
R.Paint(card,nil,false,true);assert(card.face[1]>card.face[2] and card.accent.color[1]==.91)
R.Paint(card,nil,true,false);assert(card.accent.color[1]==1 and card.accent.alpha==1)
R.Paint(card,"MAGE",false,false);assert(card.face[1]<card.face[3] and card.accent.alpha==.8)
R.Paint(card,nil,false,false,{.55,.94,.36,1});assert(card.face[2]>card.face[1] and card.accent.alpha==.65)
R.Paint(card,"MAGE",false,false);assert(card.face[1]<card.face[3] and card.accent.alpha==.8)
local icon=frame:CreateTexture();R.Icon(icon,"MAGE");assert(icon.uv[1]==.25);R.Icon(icon,nil);assert(icon.uv[1]==0 and icon.path:find("QuestionMark"))
local composition=R.Composition({{classFile="MAGE"},{class="MAGE"},{},{class="bogus"}})
assert(composition:find("Mage 2",1,true) and composition:find("Unknown 2",1,true))
assert(R.RoleLabel(nil)=="Not reported" and R.RoleLabel("DAMAGER")=="DPS")
assert(R.ClassLabel(nil)=="Unknown class" and R.Composition({})=="")
assert(R.RoleIcon(nil,16)=="" and R.RoleIcon("HEALER",16):find("20:39:1:20",1,true))
R.StatusIcon(icon,"confirmed");assert(icon.path:find("ReadyCheck-Ready",1,true));R.StatusIcon(icon,"unknown");assert(icon.path:find("QuestionMark",1,true))
function CreateFrame()
    local f={CreateTexture=frame.CreateTexture}
    for _,m in ipairs({"SetPoint","SetSize","ClearAllPoints","EnableMouse"})do f[m]=function()end end
    function f:SetShown(v)self.shown=v end
    function f:Show()self.shown=true end
    return f
end
function ns.Style.Text()return {SetPoint=function()end,SetText=function(self,x)self.text=x end}end
local strip=R.NewCompositionStrip(frame)
assert(R.PaintCompositionStrip(strip,{{classFile="MAGE"},{classFile="PRIEST"},{}},150,80));assert(#strip.chips==3)
assert(R.PaintCompositionStrip(strip,{{classFile="MAGE"}},150,80));assert(strip.chips[1].shown and not strip.chips[2].shown)
assert(not R.PaintCompositionStrip(strip,{{classFile="MAGE"},{classFile="PRIEST"}},44,26));assert(not strip.shown and not strip.chips[1].shown)
print("H21 shared card paint, recycle, role/status icons, composition strip and compact fallback: PASS (Lua mock)")
