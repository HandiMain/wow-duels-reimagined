-- Isolated lifecycle, scale and identity contract; no native visual evidence.
local ns={}
local textures={}
local function Frame(parent)
    local f={parent=parent,visible=true,rect={0,0,800,600},scale=1,events={},scripts={}}
    function f:GetRect()return unpack(self.rect)end
    function f:GetEffectiveScale()return self.scale end
    function f:GetParent()return self.parent end
    function f:GetFrameStrata()return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
    function f:SetFrameStrata(v)self.strata=v end
    function f:SetFrameLevel(v)self.level=v end
    function f:IsVisible()return self.visible and (not self.parent or self.parent:IsVisible())end
    function f:Hide()self.visible=false end
    function f:Show()self.visible=true end
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:CreateTexture()
        local t=Frame(self);textures[#textures+1]=t;return t
    end
    for _,k in ipairs({"SetAllPoints","EnableMouse","SetPoint","SetHeight","SetWidth",
        "SetBlendMode","SetColorTexture","SetVertexColor","ClearAllPoints"})do f[k]=function()end end
    function f:SetTexture(v)self.asset=v end
    function f:SetVertexColor(r,g,b)self.tint={r,g,b}end
    function f:SetColorTexture(r,g,b,a)self.tint={r,g,b,a}end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetAlpha(a)self.alpha=a end
    function f:GetFrameLevel()return self.level or 1 end
    return f
end
unpack=unpack or table.unpack
UIParent=Frame()
local built
CreateFrame=function(_,_,parent)local f=Frame(parent);if parent==UIParent then built=f end;return f end
local combat,inside,idle,reduced=false,false,true,false
InCombatLockdown=function()return combat end
IsInInstance=function()return inside end
ns.Client={IsSupported=function()return true end}
ns.DuelDetection={IsIdleForPresentation=function()return idle end}
ns.Settings={Get=function()return reduced end}
local tick,duration
ns.Motion={Stop=function()tick=nil end,Value=function(_,_,_,d,fn)duration=d;tick=fn end}
local timer
C_Timer={NewTimer=function(_,fn)timer={fn=fn,Cancel=function(self)self.cancelled=true end};return timer end}
local errors=0
ns.Diagnostics={Record=function()errors=errors+1 end}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/ConnectedInterface.lua"))("DuelsReimagined",ns)
local C=ns.ConnectedInterface
local src=Frame(UIParent);src.rect={100,100,50,50};src.scale=2
local source=C.CaptureSource(src);assert(source.x==200 and source.w==100)
local list=Frame(UIParent);list.rect={400,200,300,300}
local row=Frame(list);row.rect={420,240,240,100}
local icon=Frame(row);icon.rect={430,250,70,70}
local target=row
local function Resolve()return target,icon,list end
local painted=0
local function Paint()painted=painted+1 end
assert(C.Play(source,Resolve,Paint) and painted==1 and tick)
assert(C.GetDiagnosticResources().active==1 and built.events.PLAYER_REGEN_DISABLED)
assert(built:GetFrameStrata()=="FULLSCREEN_DIALOG" and built:GetFrameLevel()==1)
local function Count(asset)
    local n=0
    for _,t in ipairs(textures)do
        if t.asset and t.asset:find(asset,1,true) and t:IsVisible() and (t.alpha or 0)>.005 then n=n+1 end
    end
    return n
end
local allocated=#textures
assert(duration==1.35 and allocated==44,"bounded ribbon, halo, ring and badge pool")
tick(nil,.4)
assert(Count("ProfileEffectGlow.tga")>=10 and Count("ProfileEffectSpark.tga")>=9,"visible layered tail in flight")
tick(nil,.68)
assert(Count("BoundaryHalo.tga")==1 and Count("ProfileEffectSpark.tga")>0,"landing pulse and lingering tail")
tick(nil,.9)
assert(Count("ProfileEffectSpark.tga")==0 and Count("BoundaryHalo.tga")==1,"tail fades before arrival")
tick(nil,1)
assert(C.GetDiagnosticResources().active==0 and not tick and not next(built.events))
assert(Count("ProfileEffectGlow.tga")==0 and Count("BoundaryHalo.tga")==0)
-- Model the raised inspection/profile window, then move the same target
-- back into a lower-strata main window. Reuse the same overlay in both.
list:SetFrameStrata("FULLSCREEN_DIALOG")
row:SetFrameStrata("DIALOG") -- ancestor still controls the highest layer
assert(C.Play(source,Resolve,Paint) and built:GetFrameStrata()=="TOOLTIP")
assert(built:GetFrameLevel()==1 and #textures==allocated)
list:SetFrameStrata("DIALOG")
C.Validate();assert(not tick and C.GetDiagnosticResources().active==0)
assert(C.Play(nil,Resolve,Paint) and painted==2 and #textures==allocated)
assert(built:GetFrameStrata()=="FULLSCREEN_DIALOG")
C.Cancel()
list:SetFrameStrata("TOOLTIP")
assert(not C.Play(source,Resolve,Paint) and C.GetDiagnosticResources().active==0)
list:SetFrameStrata("DIALOG")
assert(C.Play(nil,Resolve,Paint) and painted==2 and #textures==allocated)
assert(Count("ProfileEffectGlow.tga")==0 and Count("ProfileEffectSpark.tga")==0)
target=nil;C.Validate();assert(not tick and C.GetDiagnosticResources().active==0)
target=row;row.rect={390,240,240,100};assert(not C.Play(source,Resolve,Paint))
row.rect={420,240,240,100};assert(C.Play(source,Resolve,Paint))
combat=true;built.scripts.OnEvent();assert(not tick and not C.Play(source,Resolve,Paint));combat=false
reduced=true;assert(C.Play(source,Resolve,Paint) and not tick)
assert(#textures==allocated and Count("ProfileEffectGlow.tga")==0 and Count("BoundaryHalo.tga")==0)
assert(C.GetDiagnosticResources().timers==1);local old=timer
target=nil;C.Validate();assert(old.cancelled and C.GetDiagnosticResources().timers==0)
target=row;assert(C.Play(source,Resolve,Paint));old.fn();assert(C.GetDiagnosticResources().active==1)
timer.fn();assert(C.GetDiagnosticResources().active==0)
reduced=false;assert(not C.Play(source,Resolve,function()error("test failure")end))
assert(errors==1 and not tick and C.GetDiagnosticResources().active==0)
src.visible=false;assert(not C.CaptureSource(src))
idle=false;assert(not C.Play(source,Resolve,Paint))
print("Connected Interface: PASS (scale, exact visible target, completion, cancellation, reduced motion, stale timer, failure cleanup)")
idle=true
local function RankPaint(t) t:SetTexture("rank-test");t:Show() end
local function Glow()
    for _,t in ipairs(textures)do
        if t.asset and t.asset:find("ProfileEffectGlow.tga",1,true) then return t end
    end
end
assert(C.Play(source,Resolve,RankPaint,{rank=true,color={.45,.79,1},prestige=true}))
local rankAllocated=#textures
assert(rankAllocated==allocated+1 and Glow().tint[1]==.45 and Glow().tint[3]==1)
tick(nil,.4);assert(Count("ProfileEffectGlow.tga")>=10)
C.Cancel();assert(not tick and Count("ProfileEffectGlow.tga")==0)
assert(C.Play(source,Resolve,RankPaint,{rank=true,color={1,.65,.28}}))
assert(#textures==rankAllocated and Glow().tint[3]==.28)
C.Cancel()
assert(C.Play(source,Resolve,Paint) and Glow().tint[1]==1 and Glow().tint[2]==.59 and Glow().tint[3]==.13)
assert(#textures==rankAllocated)
C.Cancel()
reduced=true
assert(C.Play(source,Resolve,RankPaint,{rank=true,color={.45,.79,1}}) and not tick)
assert(#textures==rankAllocated and Count("ProfileEffectGlow.tga")==0)
C.Cancel();reduced=false
assert(loadfile("addon/DuelsReimagined/UI/NotificationContent.lua"))("DuelsReimagined",ns)
local match=ns.NotificationContent.RankArrivalMatches
local earned={name="Duelist",division=4,label="Duelist IV",provisional=false}
assert(match(earned,2,earned,2,2))
assert(not match(earned,2,earned,1,2))
assert(not match(earned,2,earned,2,3))
assert(not match(earned,2,{name="Duelist",division=3,label="Duelist III",provisional=false},2,2))
assert(not match(earned,2,{name="Unranked",provisional=true},2,2))
assert(not match(earned,nil,earned,2,2))
print("Connected rank: PASS (rank palette, gold reset, separate reusable crest, reduced motion and season/division identity)")

-- Phase 2: exercise the actual private title and collections page owners,
-- including the recycled target, filters and locked-sample distinction.
local function Widget(parent)
    local f=Frame(parent);f.w=780;f.h=560
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:SetShown(v)if v then self:Show() else self:Hide() end end
    function f:Hide()self.visible=false;if self.scripts.OnHide then self.scripts.OnHide(self)end end
    function f:HookScript(k,fn)
        local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;fn(...)end
    end
    function f:CreateTexture()return Widget(self)end
    for _,k in ipairs({"SetJustifyH","SetJustifyV","SetWordWrap","SetText","SetTextColor","EnableMouseWheel",
        "SetEnabled","SetClipsChildren","SetTexCoord","SetDesaturated","SetColorTexture"})do f[k]=function()end end
    return f
end
CreateFrame=function(_,_,parent)return Widget(parent)end
local colors=setmetatable({},{__index=function()return {1,1,1,1}end})
ns.Style={color=colors,Skin=function()end,Text=function(parent)return Widget(parent)end,
    Action=function(parent)local f=Widget(parent);f.label=Widget(f);return f end}
ns.Widgets={ScrollBar=function()return {Refresh=function()end}end,
    ChoiceControl=function(parent)return Widget(parent),Widget(parent)end,CloseChoices=function()end}
ns.AchievementUI={PaintAchievementIcon=function()end}
ns.PlayerShowcase={PaintPortrait=function()end,CreateBorder=function()return {}end,PaintBackdrop=function()end,
    PaintBorder=function()end,PaintBackdropMark=function()end,
    CreateEffectLayer=function()return {Paint=function()end,Stop=function()end}end}
ns.DuelistCollections={Groups=function()return {{key="All",label="All"}}end,
    InGroup=function()return true end,Art=function()return nil end}
assert(loadfile("addon/DuelsReimagined/UI/DuelistTitleUI.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/DuelistCollectionsUI.lua"))("DuelsReimagined",ns)
local host=Widget(UIParent)
local function NoWrite()error("reward transition must never equip or write preferences")end
local title=ns.DuelistTitleUI.Create(host,NoWrite);title:Show()
local tm={scope="LOCAL",rows={},byId={},earned=1,total=12}
for i=1,12 do
    local row={id="title"..i,name="Title",description="Sample",target=1,progress=0,available=true,earned=i==10}
    tm.rows[i]=row;tm.byId[row.id]=row
end
title.Paint(tm,"player",{})
assert(not title.GetConnectedTarget("title10"))
assert(title.RevealConnectedReward("title10")=="title10")
local tr,ti,tl=title.GetConnectedTarget("title10")
assert(tr and ti and tl and tr.item.id=="title10")
assert(not title.RevealConnectedReward("title2"))
assert(title.RevealConnectedReward("title2",true)=="title2")
assert(not title.GetConnectedTarget("title10") and not tm.byId.title2.earned)
assert(title.GetConnectedTarget("title2",true) and not title.GetConnectedTarget("title2",false))
title:Hide();assert(not title.GetConnectedTarget("title2",true))
local coll=ns.DuelistCollectionsUI.Create(host,{titles=NoWrite,changed=NoWrite,preview=function()end});coll:Show()
local cm={scope="LOCAL",rows={},byKind={background={},border={},effect={}},equipped={},saved={},
    counts={background={earned=1,total=12},border={earned=1,total=1},effect={earned=0,total=1},title={earned=0,total=0}},
    total=14,earned=2,editable=false,effectEditable=false}
for i=1,12 do
    local row={id="bg"..i,kind="background",name="Backdrop",requirement="Sample",achievement="a"..i,
        earned=i==11,available=true,progress=0,target=1}
    cm.rows[#cm.rows+1]=row;cm.byKind.background[row.id]=row
end
local border={id="border",kind="border",name="Border",requirement="Sample",achievement="a11",earned=true,available=true,progress=1,target=1}
local effect={id="effect",kind="effect",name="Effect",requirement="Sample",achievement="sample",earned=false,available=true,progress=0,target=1}
for _,row in ipairs({border,effect})do cm.rows[#cm.rows+1]=row;cm.byKind[row.kind][row.id]=row end
coll.Paint(cm,"player",{})
assert(not coll.GetConnectedTarget("background","bg11"))
local k,id=coll.RevealConnectedReward("a11")
assert(k=="background" and id=="bg11","one exact reward in catalogue order")
assert(coll.GetConnectedTarget(k,id) and not coll.GetConnectedTarget("border","border"))
assert(not coll.RevealConnectedReward("sample"))
k,id=coll.RevealConnectedReward("sample",true)
assert(k=="effect" and id=="effect" and not effect.earned)
assert(coll.GetConnectedTarget(k,id,true) and not coll.GetConnectedTarget(k,id,false))
assert(not coll.GetConnectedTarget("background","bg11"))
coll:Hide();assert(not coll.GetConnectedTarget(k,id,true))
print("Connected rewards: PASS (actual title/collection pane reveal, locked rejection, sample isolation, catalogue priority and stale target rejection)")
