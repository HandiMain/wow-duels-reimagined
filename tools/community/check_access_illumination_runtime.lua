-- Real launcher lifecycle and shared Motion, with geometry-only frames.
local ns={}
local frames={}
local function Frame(parent,name)
    local f={parent=parent,name=name,shown=true,w=36,h=36,alpha=1,scale=1,level=1,scripts={},points={}}
    function f:GetName()return self.name or "Mock" end
    function f:GetParent()return self.parent end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetScale(s)self.scale=s end
    function f:GetScale()return self.scale end
    function f:GetEffectiveScale()return 1 end
    function f:SetAlpha(a)self.alpha=a end
    function f:GetAlpha()return self.alpha end
    function f:SetFrameLevel(v)self.level=v end
    function f:GetFrameLevel()return self.level end
    function f:SetPoint(...)self.points={...}end
    function f:GetPoint()return unpack(self.points)end
    function f:ClearAllPoints()self.points={}end
    function f:Show()local was=self.shown;self.shown=true;if not was then self:Fire("OnShow")end end
    function f:Hide()local was=self.shown;self.shown=false;if was then self:Fire("OnHide")end end
    function f:SetShown(v)if v then self:Show()else self:Hide()end end
    function f:IsShown()return self.shown end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    function f:HookScript(k,v)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;v(...)end end
    function f:Fire(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
    function f:CreateTexture(name)return Frame(self,name)end
    for _,k in ipairs({"SetTexture","SetBlendMode","SetVertexColor","SetColorTexture","SetRotation","EnableMouse","SetFrameStrata","RegisterForClicks","RegisterForDrag","SetMovable","SetClampedToScreen","RegisterEvent","StartMoving","StopMovingOrSizing"})do f[k]=function()end end
    return f
end
local oldFrame,oldParent,oldMap,oldCompartment,oldSecret=CreateFrame,UIParent,Minimap,AddonCompartmentFrame,issecretvalue
UIParent=Frame(nil,"UIParent");UIParent:SetSize(1920,1080)
Minimap=Frame(UIParent,"Minimap");Minimap:SetSize(140,140)
AddonCompartmentFrame=nil;issecretvalue=nil
CreateFrame=function(_,name,p)local f=Frame(p,name);frames[#frames+1]=f;return f end
local prefs={iconMode="both",minimapSize=36,widgetSize=42,minimapTransparency=.25,widgetTransparency=.15,minimapAngle=225,reduceMotion=false,showInCompartment=false}
ns.Settings={Get=function(k)return prefs[k]end,GetWidgetPosition=function()return 0,0 end,RegisterReloadRequired=function()end}
ns.Tooltips={Bind=function()end,Hide=function()end}
local window=Frame(UIParent,"Window");window:Hide()
ns.Window={frame=window,Toggle=function()window:SetShown(not window:IsShown())end}
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/AccessIcons.lua"))("DuelsReimagined",ns)
local A=ns.AccessIcons
local mini,widget=A.minimapButton,A.widgetButton
local driver=frames[1]
local function tick(dt)local fn=driver:GetScript("OnUpdate");if fn then fn(driver,dt)end end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a).." != "..tostring(b))end
frames[#frames]:Fire("OnEvent","PLAYER_LOGIN")
tick(1)
local function resting(b,active)
    near(b.duelsFace.glow:GetAlpha(),active and .24 or .035)
    near(b.duelsFace.highlight:GetAlpha(),active and .32 or .02)
end
resting(mini,false);resting(widget,false)
local miniAlpha=mini:GetAlpha()
local faceAlpha=mini.duelsFace.face:GetAlpha()
local widgetAlpha=widget:GetAlpha()
window:Show();resting(mini,true);resting(widget,true)
assert(not ns.Motion.GetRuntimeState().driver,"active light must be static")
near(miniAlpha,mini:GetAlpha());near(faceAlpha,mini.duelsFace.face:GetAlpha());near(widgetAlpha,widget:GetAlpha())
mini:Fire("OnEnter");tick(1)
near(mini.duelsFace.glow:GetAlpha(),.32);near(mini.duelsFace.highlight:GetAlpha(),.46)
mini:Fire("OnMouseDown","LeftButton");mini:Fire("OnMouseUp","LeftButton");tick(1)
near(mini.duelsFace.highlight:GetAlpha(),.46)
mini:Fire("OnLeave");tick(1);resting(mini,true)
-- A live patch pulse uses the old ring channel, independent of status light.
A.NotifyPatchNotes(true);assert(ns.Motion.GetRuntimeState().active==1)
window:Hide();resting(mini,false);resting(widget,false)
assert(ns.Motion.GetRuntimeState().active==1,"window state must not cancel patch ring")
tick(1);assert(not ns.Motion.GetRuntimeState().driver)
prefs.reduceMotion=true
window:Show();resting(mini,true);resting(widget,true)
mini:Fire("OnEnter");assert(not mini.duelsFace.sweep:IsShown())
mini:Fire("OnLeave");resting(mini,true);assert(not ns.Motion.GetRuntimeState().driver)
prefs.iconMode="none";A.Refresh();assert(not mini:IsShown() and not widget:IsShown())
prefs.iconMode="both";A.Refresh();resting(mini,true);resting(widget,true)
mini:Fire("OnMouseDown","LeftButton");mini:Fire("OnMouseUp","LeftButton");mini:Fire("OnClick","LeftButton")
assert(not window:IsShown());resting(mini,false);resting(widget,false)
CreateFrame,UIParent,Minimap,AddonCompartmentFrame,issecretvalue=oldFrame,oldParent,oldMap,oldCompartment,oldSecret
print("Active launcher illumination: PASS (window lifecycle, both launchers, hover/press, opacity, patch ring, Reduce Motion, visibility)")
