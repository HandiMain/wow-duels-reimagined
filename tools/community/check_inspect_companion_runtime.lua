-- Pure scaled geometry and integration detection. No native frames moved.
local noop=function()end
local registered={}
CreateFrame=function()return {RegisterEvent=function(_,e)registered[e]=true end,SetScript=noop,UnregisterEvent=noop}end
local retail=true
local loaded={EllesmereUIBlizzardSkin=true,ChonkyCharacterSheet=true,Narcissus=true}
C_AddOns={IsAddOnLoaded=function(n)return loaded[n]==true end}
local ns={Style={color={}},Client={IsRetail=function()return retail end}}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/InspectCompanion.lua"))("DuelsReimagined",ns)
local I=ns.InspectCompanion
local function box(l,b,r,t)return {l=l,b=b,r=r,t=t}end
local function frame(x,y,w,h,scale)return {GetRect=function()return x,y,w,h end,GetEffectiveScale=function()return scale end}end
local q=assert(I.Rect(frame(100,200,600,400,.8),1))
assert(q.l==80 and q.b==160 and q.r==560 and q.t==480)
assert(not I.Rect(frame(100,200,600,400,0),1))
assert(not I.Rect(frame(100,200,0,400,1),1))
local area=box(0,0,1400,850);local inspect=box(250,220,750,720)
local x,y=I.FindDock(area,inspect,{inspect},242,308)
assert(x==758 and y==412,"right side preferred")
local leftAnchor=box(330,220,830,720);local talent=box(832,220,1390,720)
x,y=I.FindDock(area,leftAnchor,{leftAnchor,talent},242,308)
assert(x==80 and y==412,"avoid talent tree on the left")
local area2=box(0,0,900,550);local big=box(195,10,700,540)
assert(not I.FindDock(area2,big,{big},242,308))
x,y=I.FindDock(area2,big,{big},178,34)
assert(x==708 or x==9)
local full=box(0,0,900,550)
assert(not I.FindDock(area2,full,{full},178,34),"never overlay a full-screen inspect")
for _,scale in ipairs({.65,.8,1,1.25,1.5})do
    local a=assert(I.Rect(frame(100,100,617,479,scale),1))
    local side=assert(I.Rect(frame(717,100,660,640,scale),1))
    local screen=box(0,0,1920,1080)
    local px,py=I.FindDock(screen,a,{a,side},242,308)
    if px then
        assert(px>=8 and py>=8 and px+242<=1912 and py+308<=1072)
        for _,r in ipairs({a,side})do
            assert(px+242<=r.l-4 or px>=r.r+4 or py+308<=r.b-4 or py>=r.t+4)
        end
    end
end
assert(I.IntegrationStatus().ellesmere=="Loaded" and I.IntegrationStatus().chonky=="Loaded" and I.IntegrationStatus().narcissus=="Loaded")
retail=false;assert(I.IntegrationStatus().narcissus=="Unavailable")
loaded.ChonkyCharacterSheet=false;assert(I.IntegrationStatus().chonky=="Not loaded")
assert(registered.PLAYER_REGEN_DISABLED and registered.PLAYER_ENTERING_WORLD)
-- The personal sheet is eligible only on the equipment/character tab.
local function visible(value)return {IsVisible=function()return value end}end
CharacterFrame=visible(true);PaperDollFrame=visible(true)
assert(I.CharacterVisible())
ReputationFrame=visible(true);assert(not I.CharacterVisible())
ReputationFrame=visible(false);TokenFrame=visible(true);assert(not I.CharacterVisible())
TokenFrame=visible(false);assert(I.CharacterVisible())
PaperDollFrame=visible(false);assert(not I.CharacterVisible())
PaperDollFrame=visible(true);CharacterFrame=visible(false);assert(not I.CharacterVisible())
local selfSheet=box(12,180,550,660)
local mythic=box(558,180,1218,820)
x,y=I.FindDock(box(0,0,1800,900),selfSheet,{selfSheet,mythic},242,308)
assert(x==1226 and y==352,"self sheet avoids independently scaled Mythic+ side panel")
-- Main-window visibility cannot alter the companion's character-relative dock.
local function liveFrame(x,y,w,h,shown)
    local f=frame(x,y,w,h,1)
    f.IsVisible=function()return shown end
    f.GetWidth=function()return w end;f.GetHeight=function()return h end
    return f
end
UIParent=liveFrame(0,0,1400,850,true)
CharacterFrame=liveFrame(12,180,538,480,true)
ns.Window={frame=liveFrame(100,50,1200,750,true)}
local a,b,obstacles=I.Bounds(CharacterFrame)
local px,py=I.FindDock(a,b,obstacles,242,308)
assert(px==558 and py==352,"main window covers without moving the companion")
ns.Window.frame.IsVisible=function()return false end
a,b,obstacles=I.Bounds(CharacterFrame)
local nx,ny=I.FindDock(a,b,obstacles,242,308)
assert(nx==px and ny==py,"closing main window restores the same dock")
print("Inspect companion geometry and provider detection: PASS")
-- Run the real companion driver with independent simulated character sheets.
-- No calls into an installed addon and no writes to real client settings.
do
    local pane=box(0,0,230,460)
    local first,last=box(57,405,91,440),box(139,405,173,440)
    local right,left=box(175,405,228,440),box(1,405,54,440)
    local x,y,w=I.FindTabSlot(pane,first,last,{first,last})
    assert(x==178 and y==439.5 and w==34)
    assert(I.FindTabSlot(pane,first,last,{right})==18,"try free left edge")
    assert(not I.FindTabSlot(pane,first,last,{left,right}),"never overlap")
    assert(I.FindTabSlot(pane,first,last,{left,box(209,405,230,440)})==178,"shrink to fit")
end
local function SheetTest(forever)
    local noop=function()end
    local driver,tab,card,combat,enabled,opened,reads=nil,nil,nil,false,true,0,0
    local function Frame(parent,x,y,w,h,scale)
        local f={parent=parent,x=x,y=y,w=w,h=h,scale=scale or parent and parent.scale or 1,
            children={},shown=true,scripts={},points={}}
        if parent then parent.children[#parent.children+1]=f end
        function f:GetChildren()return (unpack or table.unpack)(self.children) end
        function f:GetRect()return self.x,self.y,self.w,self.h end
        function f:GetWidth()return self.w end
        function f:GetHeight()return self.h end
        function f:GetEffectiveScale()return self.scale end
        function f:GetFrameLevel()return 4 end
        function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible()) end
        function f:IsShown()return self.shown end
        function f:SetShown(on)self.shown=on end
        function f:Show()self.shown=true end
        function f:Hide()self.shown=false end
        function f:SetWidth(w)self.w=w end
        function f:SetScale(s)self.scale=s end
        function f:SetSize(w,h)self.w,self.h=w,h end
        function f:SetScript(k,fn)self.scripts[k]=fn end
        function f:HookScript(k,fn)assert(not self.scripts[k]);self.scripts[k]=fn end
        function f:SetPoint(...)self.points={...} end
        function f:GetPoint()return (unpack or table.unpack)(self.points) end
        function f:CreateTexture()return Frame(self) end
        function f:SetText(s)self.text=s end
        function f:SetTexture(s)self.texture=s end
        for _,k in ipairs({"ClearAllPoints","SetFrameLevel","SetFrameStrata","EnableMouse","SetEnabled",
            "SetTexCoord","SetBlendMode","SetVertexColor","SetColorTexture","EnableMouseWheel",
            "SetWordWrap","SetJustifyH","SetJustifyV","RegisterEvent","UnregisterEvent","SetAllPoints"})do f[k]=noop end
        return f
    end
    UIParent=Frame(nil,0,0,1600,900)
    CharacterFrame=Frame(UIParent,10,200,630,488)
    local sheet=CharacterFrame
    local strip=Frame(sheet,640,200,55,488)
    sheet.ModeTabs=strip;strip.Tabs={}
    sheet.LeftPaneHost=Frame(sheet,10,200,396,460)
    for i=1,6 do strip.Tabs[i]=Frame(strip,640,656-i*56,54,54) end
    PaperDollFrame=Frame(sheet,10,200,398,456)
    ReputationFrame,TokenFrame,InspectFrame=nil,nil,nil
    InCombatLockdown=function()return combat end
    local pane=Frame(sheet,408,200,232,forever and 456 or 405)
    CharacterFrameInsetRight=nil
    if forever then sheet.RightPaneHost=pane else CharacterFrameInsetRight=pane end
    PaperDollSidebarTabs=Frame(pane,408,605,232,51)
    for i=1,3 do
        local b=Frame(PaperDollSidebarTabs,466+40*(i-1),615,34,35)
        b.HasScript=function(_,name)return name=="OnClick"end
        b.IsObjectType=function(_,kind)return kind=="Button"end
        _G["PaperDollSidebarTab"..i]=b
    end
    local xp=125
    CreateFrame=function(kind,_,parent)
        local f=Frame(parent)
        if not parent then driver=f
        elseif parent==sheet and kind=="Button" then assert(not tab);tab=f
        elseif parent==sheet then card=f end
        return f
    end
    local function Action(parent)
        local f=Frame(parent);f.label=Frame(f);return f
    end
    local n={RuntimeSafety=ns.RuntimeSafety,Client={IsForever=function()return forever end,
        IsRetail=function()return not forever end,IsSupported=function()return true end},
        Settings={Get=function()return enabled end},CompetitivePreview={IsActive=function()return false end},
        Group={ReadCompetitiveIdentity=function()return {guid="mine",name="Handi"} end},
        PublicProfile={LocalSummary=function()reads=reads+1;return {scope="LOCAL",guid="mine",duelLevel=1,levelXP=xp,nextLevelXP=500,stats={wins=0}} end,DisplayRank=noop},
        Style={color={},Fill=noop,Skin=function(f)card=f end,Plate=noop,Text=function(p)return Frame(p) end,ProfileMark=function(p)return Frame(p) end,Action=Action},
        PersonalRecordsUI={ProfileSkin={Surface=function(p)return Frame(p)end}},
        CompetitiveUI={CreateRankEmblem=function(p)local f=Frame(p);f.Paint=noop;return f end,
            IsPlayerCardOpen=function()return false end,OpenMyProfile=function()opened=opened+1 end}}
    assert(loadfile("addon/DuelsReimagined/UI/InspectCompanion.lua"))("DR",n)
    driver.scripts.OnEvent(driver,"PLAYER_LOGIN")
    local function Tick()driver.scripts.OnUpdate(driver,.5)end
    local function Press()tab.scripts.OnClick(tab,"LeftButton")end
    assert(tab and tab:IsShown() and tab.Icon.texture:find("DuelsDRIcon.png",1,true))
    assert(not card and reads==0 and tab.points[4]==575 and tab.w==34)
    local book=Frame(strip,640,264,54,54)
    Tick();assert(tab.points[4]==575 and #strip.Tabs==6 and not book.points[1])
    pane.x=10408;Tick();assert(not tab:IsShown(),"ignore an off-screen replacement pane")
    pane.x=408;Tick();assert(tab:IsShown())
    if not forever then
        local old=C_AddOns
        pane.w=274;pane.h=455
        for i=1,3 do _G["PaperDollSidebarTab"..i].y=659 end
        for _,skin in ipairs({"ChonkyCharacterSheet","EllesmereUIBlizzardSkin"}) do
            C_AddOns={IsAddOnLoaded=function(name)return name==skin end}
            Tick();assert(tab:IsShown() and tab.points[4]==575 and tab.w==34)
        end
        C_AddOns=old;pane.w=232;pane.h=405
        for i=1,3 do _G["PaperDollSidebarTab"..i].y=615 end
        Tick()
    end
    local nested=Frame(PaperDollSidebarTab3,585,615,34,35)
    Tick();assert(tab.points[4]==417)
    nested:Hide();Tick();assert(tab.points[4]==575)
    local follower=Frame(PaperDollSidebarTabs,604,615,10,35)
    follower:SetPoint("LEFT",tab,"RIGHT",3,0)
    Tick();assert(tab.points[4]==575)
    follower:Hide()
    local other=Frame(sheet,1170,1230,76,70,.5)
    Tick();assert(tab.points[4]==417 and not other.points[1])
    local extra=Frame(PaperDollSidebarTabs,410,615,46,35)
    extra.IsObjectType=PaperDollSidebarTab1.IsObjectType
    Tick();assert(not tab:IsShown() and not card)
    other:Hide();Tick();assert(tab:IsShown() and tab.points[4]==575)
    Press()
    assert(card and card.parent==sheet and card.points[2]==sheet and card:IsShown() and tab.glow:IsShown())
    local body=card.body
    assert(card.points[4]+sheet.x>pane.x and card.points[4]+sheet.x+card.w<pane.x+pane.w)
    assert(sheet.y+sheet.h+card.points[5]<=615-8 and sheet.y+sheet.h+card.points[5]-card.h>=pane.y)
    assert(body.w*body.scale<=card.w and body.h*body.scale<=card.h)
    assert(body.name.text=="Duel Level 1" and body.metrics[1].value.text=="0")
    assert(body.metrics[2].value.text=="—" and body.record.text=="Duel Record" and #body.slots==3)
    assert(body.progress.w==27.5 and body.action.label.text=="Open My Profile")
    body.action.scripts.OnClick();assert(opened==1)
    for _=1,30 do Tick()end
    assert(reads==1,"tab layout checks must not reload history")
    xp=0;n.InspectCompanion.InvalidateLocal();Tick()
    assert(not body.progress:IsShown() and body.track:IsShown())
    xp=nil;n.InspectCompanion.InvalidateLocal();Tick()
    assert(not body.track:IsShown() and not body.progress:IsShown())
    Press();assert(not card:IsShown() and not tab.glow:IsShown())
    Press();PaperDollSidebarTab1.scripts.OnClick();assert(not card:IsShown())
    Press();extra.scripts.OnMouseUp();assert(not card:IsShown())
    Press();pane:Hide();Tick();assert(not tab:IsShown() and not card:IsShown())
    pane:Show();Tick();assert(tab:IsShown() and not card:IsShown())
    Press();other:Show();Tick();assert(not card:IsShown() and not tab:IsShown())
    other:Hide();Tick()
    Press();PaperDollFrame:Hide();PaperDollFrame.scripts.OnHide()
    assert(not tab:IsShown() and not card:IsShown() and not driver.scripts.OnUpdate)
    PaperDollFrame:Show();PaperDollFrame.scripts.OnShow()
    Press();combat=true;driver.scripts.OnEvent(driver,"PLAYER_REGEN_DISABLED")
    assert(not card:IsShown() and not tab:IsShown() and not driver.scripts.OnUpdate)
    combat=false;driver.scripts.OnEvent(driver,"PLAYER_REGEN_ENABLED")
    assert(tab:IsShown() and not card:IsShown())
    -- Inspect always uses the existing external dock and explicit request action.
    Press()
    InspectFrame=Frame(UIParent,740,200,400,480);InspectFrame.unit="target"
    n.Group.ReadPlayerIdentity=function()return {guid="mine"} end
    n.Group.ReadCompetitiveIdentity=function(unit)
        if unit=="target" then return {guid="other",fullName="Rival-Realm",name="Rival"} end
        return {guid="mine",name="Handi"}
    end
    n.PublicProfile.Snapshot=function()return {}end
    n.PublicProfile.ValidReceipt=noop;n.PublicProfile.Cached=noop
    n.PublicProfile.CanRequest=function()return true end
    local mine=card
    driver.scripts.OnEvent(driver,"ADDON_LOADED","Blizzard_InspectUI")
    driver.scripts.OnEvent(driver,"INSPECT_READY","other")
    assert(not tab:IsShown() and not mine:IsShown() and card.parent==UIParent)
    assert(card:IsShown() and card.action.label.text=="Request profile")
    local requests,views=0,0
    n.PublicProfile.RequestFor=function(id,observed)
        assert(id=="other" and observed.guid==id);requests=requests+1;return true
    end
    card.action.scripts.OnClick()
    assert(requests==1)
    n.PublicProfile.Cached=function(id)return {profile={peer={guid=id},stats={wins=3}}} end
    n.PublicProfile.ValidReceipt=function(s,id)return s and s.profile and s.profile.peer.guid==id and s.profile end
    n.AchievementShowcase={PeerModel=function()return {byId={}}end}
    n.CompetitiveUI.OpenCachedProfile=function(id)assert(id=="other");views=views+1 end
    Tick();Tick()
    assert(card.source.text=="CACHED • NOT LIVE" and card.metrics[1].value.text=="3")
    card.action.scripts.OnClick()
    assert(views==1 and requests==1,"viewing the labelled cached copy must not send another whisper")
    InspectFrame:Hide();InspectFrame.scripts.OnHide(InspectFrame)
    assert(not card:IsShown() and not mine:IsShown() and tab:IsShown())
    card=mine
    Press();enabled=false;n.InspectCompanion.Refresh()
    assert(not tab:IsShown() and not card:IsShown() and not driver.scripts.OnUpdate)
    enabled=true;n.InspectCompanion.Refresh();Press()
    sheet:Hide();sheet.scripts.OnHide()
    assert(not driver.scripts.OnUpdate and not card:IsShown())
end
SheetTest(false);SheetTest(true)
print("Retail and Forever profile tabs: PASS (spacing, late addons, scales, XP, sheet, Inspect, combat, settings)")
