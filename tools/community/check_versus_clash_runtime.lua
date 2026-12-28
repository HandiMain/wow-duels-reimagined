-- Presentation-only isolated mocks; no client or saved data.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local function Region(parent)
    local t={parent=parent,visible=true,enabled=true,alpha=1,children={},hooks={},scripts={}}
    function t:CreateTexture()local c=Region(self);self.children[#self.children+1]=c;return c end
    function t:IsVisible()return self.visible and (not self.parent or self.parent:IsVisible()) end
    function t:Hide()self.visible=false;if self.hooks.OnHide then self.hooks.OnHide()end end
    function t:Show()self.visible=true end
    function t:SetShown(v)if v then self:Show()else self:Hide()end end
    function t:SetEnabled(v)self.enabled=v end
    function t:SetAlpha(v)self.alpha=v end
    function t:SetText(v)self.text=v end
    function t:SetTexture(v)self.texture=v end
    function t:SetTexCoord(...)self.uv={...}end
    function t:SetSize(w,h)self.w,self.h=w,h end
    function t:SetWidth(w)self.w=w end
    function t:SetPoint(...)self.point={...}end
    function t:HookScript(k,v)self.hooks[k]=v end
    function t:SetScript(k,v)self.scripts[k]=v end
    function t:Click()if self.enabled then self.scripts.OnClick()end end
    function t:SetColorTexture()end
    function t:SetBlendMode()end
    function t:SetVertexColor()end
    function t:ClearAllPoints()end
    function t:SetJustifyH()end
    return t
end
CreateFrame=function(_,_,parent)return Region(parent)end
local reduced=false
local ns={Settings={Get=function()return reduced end}}
assert(loadfile(base.."UI/VersusClash.lua"))("DuelsReimagined",ns)
local parent,emblem=Region(),Region();local c=ns.VersusClash.New(parent,emblem)
assert(#parent.children==11 and emblem.alpha==1)
c.Draw(0);local a,b,glow=parent.children[1],parent.children[2],parent.children[3]
assert(a.visible and b.visible and emblem.alpha==0 and a.point[4]==-58 and b.point[4]==58 and not glow.visible)
c.Draw(.5);assert(a.point[4]>-15 and b.point[4]<15 and glow.visible and parent.children[4].visible)
c.Draw(.8);assert(emblem.alpha>0 and emblem.alpha<1)
c.Draw(1);assert(emblem.alpha==1);for _,t in ipairs(parent.children)do assert(not t.visible)end
c.Draw(.5);reduced=true;c.Draw(.6);assert(emblem.alpha==1 and not glow.visible)
reduced=false;c.Draw(.5);parent:Hide();assert(emblem.alpha==1);for _,t in ipairs(parent.children)do assert(not t.visible)end
print("Versus clash: PASS (keyframes, cleanup, Reduce Motion)")
