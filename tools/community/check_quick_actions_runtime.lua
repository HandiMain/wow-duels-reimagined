-- Exercise actual access icon click and lifecycle routes; shared popup
-- selection is separately represented by its explicit contract here.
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
    function f:RegisterForClicks(...)self.clicks={...}end
    for _,k in ipairs({"SetTexture","SetBlendMode","SetVertexColor","SetColorTexture","SetRotation","EnableMouse","SetFrameStrata","RegisterForDrag","SetMovable","SetClampedToScreen","RegisterEvent","StartMoving","StopMovingOrSizing"})do f[k]=function()end end
    return f
end
local oldFrame,oldParent,oldMap,oldCompartment,oldSecret,oldCombat=CreateFrame,UIParent,Minimap,AddonCompartmentFrame,issecretvalue,InCombatLockdown
UIParent=Frame(nil,"UIParent");UIParent:SetSize(1920,1080)
Minimap=Frame(UIParent,"Minimap");Minimap:SetSize(140,140)
AddonCompartmentFrame=nil;issecretvalue=nil
local combat=false
InCombatLockdown=function()return combat end
CreateFrame=function(_,name,p)local f=Frame(p,name);frames[#frames+1]=f;return f end
local prefs={iconMode="both",minimapSize=36,widgetSize=42,minimapTransparency=.25,widgetTransparency=.15,minimapAngle=225,reduceMotion=true,showInCompartment=false}
ns.Settings={Get=function(k)return prefs[k]end,GetWidgetPosition=function()return 0,0 end,RegisterReloadRequired=function()end}
ns.Tooltips={Bind=function()end,Hide=function()end}
local window=Frame(UIParent,"Window");window:Hide()
local toggles,profile,route,closed=0,0,nil,0
ns.Window={frame=window,Toggle=function()toggles=toggles+1;window:SetShown(not window:IsShown())end}
ns.CompetitiveUI={OpenMyProfile=function()profile=profile+1;return true end,ClosePlayerCard=function()end}
ns.Search={entries={},Open=function(entry)route=entry.id;return true end}
for _,id in ipairs({"page:matchhistory:history","page:review:combat-review","page:tournaments:overview","page:options:options"})do ns.Search.entries[id]={id=id,available=function()return true end}end
local menu
ns.Widgets={
    OpenChoices=function(anchor,choices,selected,callback,owner,presentation)
        assert(owner==UIParent and presentation=="launcher" and #choices==5 and not selected)
        for _,choice in ipairs(choices) do assert(type(choice.label)=="string" and choice.emblem==nil) end
        menu={anchor=anchor,choices=choices,callback=callback}
    end,
    CloseChoicesFor=function(anchor)if menu and menu.anchor==anchor then menu=nil;closed=closed+1 end end,
}
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/AccessIcons.lua"))("DuelsReimagined",ns)
local A=ns.AccessIcons
local mini,widget=A.minimapButton,A.widgetButton
local events=frames[#frames];events:Fire("OnEvent","PLAYER_LOGIN")
assert(mini.clicks[2]=="RightButtonUp" and #widget.clicks==1)
mini:Fire("OnClick","RightButton");assert(menu and not window:IsShown() and toggles==0)
assert(menu.choices[1].key=="profile" and menu.choices[5].key=="page:options:options")
local choose=menu.callback;ns.Widgets.CloseChoicesFor(mini);choose("profile")
assert(window:IsShown() and profile==1 and toggles==1)
mini:Fire("OnClick","RightButton");choose=menu.callback;ns.Widgets.CloseChoicesFor(mini)
choose("page:review:combat-review");assert(route=="page:review:combat-review" and toggles==1)
mini:Fire("OnClick","RightButton");choose=menu.callback
combat=true;events:Fire("OnEvent","PLAYER_REGEN_DISABLED");assert(not menu)
choose("page:options:options");assert(route=="page:review:combat-review")
mini:Fire("OnClick","RightButton");assert(not menu)
combat=false
widget:Fire("OnClick","RightButton");assert(not menu)
mini:Fire("OnClick","RightButton");assert(menu)
prefs.iconMode="none";A.Refresh();assert(not menu and not mini:IsShown())
prefs.iconMode="both";A.Refresh()
mini:Fire("OnMouseDown","LeftButton");mini:Fire("OnClick","LeftButton");assert(not window:IsShown() and toggles==2)
mini.duelsDraggedThisPress=true;mini:Fire("OnClick","LeftButton");assert(toggles==2)
CreateFrame,UIParent,Minimap,AddonCompartmentFrame,issecretvalue,InCombatLockdown=oldFrame,oldParent,oldMap,oldCompartment,oldSecret,oldCombat
print("Quick actions routes: PASS (minimap only, five destinations, profile/page, combat, hidden icon, left click, drag suppression)")
