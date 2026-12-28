-- Shared premium tooltip: native region mocks, not live graphics.
local ns={}
local frames={}
local function Frame(parent)
    local f={parent=parent,shown=true,visible=true,alpha=1,scale=1,w=300,h=50,points={},scripts={},textures={},texts={}}
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetWidth(w)self.w=w end
    function f:SetHeight(h)self.h=h end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:SetScale(s)self.scale=s end
    function f:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1)end
    function f:SetAlpha(a)self.alpha=a end
    function f:GetAlpha()return self.alpha end
    function f:SetPoint(...)self.points[#self.points+1]={...}end
    function f:ClearAllPoints()self.points={}end
    function f:SetText(s)self.text=s end
    function f:GetStringHeight()return math.max(16,math.ceil(#(self.text or "")/math.max(1,math.floor(self.w/7)))*16)end
    function f:SetTexture(t)self.texture=t end
    function f:GetTexture()return self.texture end
    function f:SetTexCoord(...)self.uv={...}end
    function f:GetTexCoord()return unpack(self.uv or {0,0,0,1,1,0,1,1})end
    function f:SetVertexColor(...)self.vertex={...}end
    function f:SetColorTexture(...)self.color={...}end
    function f:SetGradient(direction,lo,hi)self.gradient={direction,lo,hi}end
    function f:SetShown(v)if v then self:Show()else self:Hide()end end
    function f:IsShown()return self.shown end
    function f:IsVisible()return self.shown and self.visible and (not self.parent or self.parent:IsVisible())end
    function f:Show()self.shown=true end
    function f:Hide()local was=self.shown;self.shown=false;if was then self:Fire("OnHide")end end
    function f:IsEnabled()return self.enabled~=false end
    function f:GetLeft()return self.left end
    function f:GetRight()return self.right end
    function f:GetTop()return self.top end
    function f:GetBottom()return self.bottom end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    function f:HookScript(k,v)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;v(...)end end
    function f:Fire(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
    function f:CreateTexture()local r=Frame(self);self.textures[#self.textures+1]=r;return r end
    for _,k in ipairs({"SetFrameStrata","SetFrameLevel","SetClampedToScreen","EnableMouse","SetJustifyH","SetWordWrap","SetSpacing"})do f[k]=function()end end
    return f
end
local oldFrame,oldParent,oldSecret,oldAccess,oldColor=CreateFrame,UIParent,issecretvalue,canaccessvalue,CreateColor
CreateColor=function(...)return {...}end
UIParent=Frame();UIParent.w=1200;UIParent.h=800;UIParent.left=0;UIParent.right=1200;UIParent.top=800;UIParent.bottom=0
CreateFrame=function(_,_,p)local f=Frame(p);frames[#frames+1]=f;return f end
local secret={}
issecretvalue=function(v)return v==secret end
canaccessvalue=function(v)return v~=secret end
local reduced,enabled=false,true
ns.Settings={Get=function(k)if k=="reduceMotion" then return reduced elseif k=="showTooltips" then return enabled end end}
local C={nav={},goldDim={},window={},pale={},muted={},gold={.85,.64,.29,1}}
ns.Style={color=C,Skin=function(f,fill,opts)f.skinned=true;f.skinOpts=opts end,
    Plate=function(f,kind,opts)
        f.plateCalls=(f.plateCalls or 0)+1;f.plateKind=kind;f.plateOpts=opts
    end,
    Fill=function(f)return f:CreateTexture()end,
    PaintRankArt=function(t,slot,compact,size)
        t:SetTexture("mock/rank/"..slot);t:SetSize(size,size);t.compact=compact;t:Show();return true
    end,
    Text=function(f)local r=Frame(f);f.texts[#f.texts+1]=r;return r end}
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/Tooltips.lua"))("DuelsReimagined",ns)
local driver,tip=frames[1],frames[2]
local gradient,divider,badge,track,fill=unpack(tip.textures)
local heading,body=tip.texts[1],tip.texts[2]
local function tick(dt)local fn=driver:GetScript("OnUpdate");if fn then fn(driver,dt)end end
local a=Frame(UIParent);a.left=20;a.right=100;a.top=790;a.bottom=740
ns.Tooltips.Bind(a,{title="War Games",detail="Available only on Retail.",disabled="Not available here.",iconRegion=function()error("Removed icons must not be resolved")end,anchor="LEFT"})
a.enabled=false;a:Fire("OnEnter")
assert(tip.shown and tip.skinned and heading.text=="War Games" and body.text=="Not available here.")
assert(#tip.textures==5 and gradient.shown and divider.shown)
assert(tip.plateCalls==1 and tip.plateKind=="shellCopper")
assert(tip.plateOpts.corner==18 and tip.plateOpts.center==false and tip.plateOpts.layer=="BORDER")
assert(tip.skinOpts.rim==0,"no duplicate procedural border")
assert(gradient.points[1][4]==4 and gradient.points[1][5]==-4)
assert(gradient.points[2][4]==-4 and gradient.points[2][5]==4)
assert(not badge.shown and not track.shown and not fill.shown)
assert(gradient.color[4]==1 and gradient.gradient[1]=="VERTICAL")
assert(gradient.gradient[2][1]<gradient.gradient[3][1] and gradient.gradient[2][4]==1 and gradient.gradient[3][4]==1)
assert(heading.points[1][4]==16 and heading.w==tip.w-32,"logo-free heading uses full width")
assert(tip.points[1][1]=="LEFT","left-edge tooltip should flip right")
assert(tip.alpha==0 and ns.Motion.GetRuntimeState().active==1)
tick(.20);assert(tip.alpha==1 and not ns.Motion.GetRuntimeState().driver)
a:Fire("OnLeave");assert(not tip.shown and not ns.Motion.GetRuntimeState().driver)
local b=Frame(UIParent);b.left=550;b.right=650;b.top=790;b.bottom=740
local context=ns.Tooltips.Context
local function Contains(value,part)assert(value:find(part,1,true),part)end
Contains(context.Ranked(true).detail,"Both players must agree")
Contains(context.Ranked(true).detail,"Ranked availability confirmed")
Contains(context.Ranked(false,"Opponent prefers Unranked").detail,"Opponent prefers Unranked")
Contains(context.Ranked(false,"Ranked unlocks at Duel Level 3").detail,"Ranked unlocks at Duel Level 3")
Contains(context.Ranked(false,"Opponent needs Duel Level 3").detail,"Opponent needs Duel Level 3")
Contains(context.Ranked(false,"Addon not confirmed").detail,"No reply does not mean")
Contains(context.Ranked(false,"Competitive storage full").detail,"reached its limit")
Contains(context.Ranked(false,"unknown").detail,"has not been confirmed")
Contains(context.Unranked().detail,"without affecting your rating")
Contains(context.Bookmark(false).detail,"latest five")
Contains(context.Bookmark(true).detail,"Saved notes still protect")
Contains(context.Review("Comparison").detail,"same game client")
Contains(context.Review("Dual Review").detail,"when available")
Contains(context.History("profile",false).detail,"No accessible profile")
Contains(context.History("rival",true).detail,"head-to-head")
Contains(context.History("review",true).detail,"exact duel")
Contains(context.Section("matchhistory","Match History").detail,"completed Showdowns")
assert(context.Section("unknown","Title").detail==nil)
function b:SetMotionScriptsWhileDisabled(value)self.disabledHover=value end
b.enabled=false
ns.Tooltips.Bind(b,function()return context.History("profile",b:IsEnabled())end,true)
assert(b.disabledHover==true)
b:Fire("OnEnter");assert(heading.text=="View Opponent Profile");Contains(body.text,"No accessible profile")
b:Fire("OnLeave");b.enabled=true
b:Fire("OnEnter");Contains(body.text,"available Duelist Profile");b:Fire("OnLeave")
reduced=true
ns.Tooltips.Show(b,"Title only")
assert(tip.shown and tip.alpha==1 and gradient.shown and not divider.shown and not body.shown)
assert(tip.points[1][1]=="TOP","top-edge tooltip should flip down")
assert(not ns.Motion.GetRuntimeState().driver)
local shortHeight=tip.h
assert(shortHeight>=2*tip.plateOpts.corner,"short tooltip fits fixed corners")
ns.Tooltips.Show(b,{title="Long tooltip",detail=string.rep("A longer explanation. ",20)})
assert(tip.h>shortHeight and tip.plateCalls==1,"same border follows resized tooltip")
ns.Tooltips.Hide(b,true)
ns.Tooltips.Show(b,{title="Duelist IV",detail="Rating: 2200",rankBadge=3,progress=.5})
assert(badge.shown and track.shown and fill.shown and badge.texture=="mock/rank/3" and badge.compact==true)
assert(heading.points[1][4]==60 and heading.w==tip.w-32-44)
assert(math.abs(fill.w-track.w*.5)<.001)
ns.Tooltips.Show(b,{title="Duelist IV",rankBadge=3,progress=0})
assert(badge.shown and track.shown and not fill.shown)
ns.Tooltips.Show(b,{title="Invalid optional art",rankBadge=99,progress=2})
assert(not badge.shown and not track.shown and not fill.shown and heading.w==tip.w-32)
ns.Tooltips.Hide(b,true)
b.scale=.5;b.left=2180;b.right=2380;b.top=800;b.bottom=700
ns.Tooltips.Show(b,{title="Scaled owner",detail="Details",anchor="RIGHT"})
assert(tip.points[1][1]=="RIGHT" and tip.scale==.5,"scaled right-edge tooltip should flip left")
ns.Tooltips.Hide(b,true)
b.scale=1;b.left=550;b.right=650;b.top=400;b.bottom=350
ns.Tooltips.Bind(b,{title="New"})
local hook=b.scripts.OnEnter
ns.Tooltips.Bind(b,{title="Rebound",detail=function()return secret end})
assert(hook==b.scripts.OnEnter)
b:Fire("OnEnter");assert(heading.text=="Rebound" and not body.shown)
b:Fire("OnHide");assert(not tip.shown)
b.visible=false;ns.Tooltips.Show(b,"Hidden owner");assert(not tip.shown)
b.visible=true;enabled=false;ns.Tooltips.Show(b,"Disabled setting");assert(not tip.shown)
enabled=true;ns.Window={frame={IsShown=function()return false end}}
ns.Tooltips.Show(b,"Window closed");assert(not tip.shown)
ns.Tooltips.Show(b,{title="Launcher",outsideWindow=true});assert(tip.shown)
ns.Tooltips.Hide(nil,true);assert(not tip.shown)
assert(#frames==2,"one shared tooltip and existing motion driver")
assert(ns.Tooltips.PreviewNext==nil,"no shipped tooltip preview API")
-- Without native gradients the opaque skin remains and the decorative
-- region stays hidden; the tooltip must still show readable text.
CreateColor=nil
assert(loadfile("addon/DuelsReimagined/UI/Tooltips.lua"))("DuelsReimagined",ns)
local fallback=frames[3]
ns.Tooltips.Show(b,{title="Fallback",outsideWindow=true})
assert(fallback.shown and fallback.skinned and not fallback.textures[1].shown)
assert(fallback.plateKind=="shellCopper" and fallback.skinOpts.rim==0)
ns.Tooltips.Hide(nil,true)
-- Production Lithuanian tooltip context and rendering, not generic name translation.
local previousSettings,previousLocale=ns.Settings,GetLocale
ns.Settings={Get=function(k)if k=="addonLanguage" then return "ltLT" end return previousSettings.Get(k)end}
GetLocale=function()return "enUS" end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",ns)
assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",ns)
assert(ns.Localization.Initialize())
ns.Window=nil
assert(loadfile("addon/DuelsReimagined/UI/Tooltips.lua"))("DR",ns)
local translatedTip=frames[4]
local contextLT=ns.Tooltips.Context
local section=contextLT.Section("matchhistory","Match History")
assert(section.title=="Dvikovų istorija" and section.detail:find("pavienes dvikovas",1,true))
local ranked=contextLT.Ranked(false,"Opponent prefers Unranked")
assert(ranked.title=="Reitinginės dvikovos" and ranked.detail:find("Varžovas renkasi",1,true))
local review=contextLT.Review("Timeline")
assert(review.title=="Laiko juosta" and review.detail:find("chronologine",1,true))
ns.Tooltips.Show(b,section)
assert(translatedTip.texts[1].text=="Dvikovų istorija" and translatedTip.texts[2].text==section.detail)
ns.Tooltips.Show(b,{title="Wins",detail="Player name remains literal"})
assert(translatedTip.texts[1].text=="Wins")
ns.Tooltips.Hide(nil,true)
GetLocale=previousLocale;ns.Settings=previousSettings
CreateFrame,UIParent,issecretvalue,canaccessvalue,CreateColor=oldFrame,oldParent,oldSecret,oldAccess,oldColor
print("Premium tooltips: PASS (one frame, gradient and fallback, no logos, disabled help, edge anchors, scale, lifecycle, Reduce Motion, unavailable values)")
