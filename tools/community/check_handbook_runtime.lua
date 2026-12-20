-- Isolated shared font and handbook lifecycle contract, not live WoW rendering.
local root=(arg and arg[1]) or "addon/DuelsReimagined"
local function Region(parent)
    local r={parent=parent,w=1,h=1,alpha=1,shown=true,events={},scripts={},hooks={},children={},enabled=true,level=1}
    if parent then parent.children[#parent.children+1]=r end
    for _,k in ipairs({"SetAllPoints","SetTexture","SetTexCoord","SetColorTexture","SetVertexColor","SetBlendMode","SetJustifyH","SetJustifyV","SetWordWrap","SetFrameStrata","SetToplevel","SetClampedToScreen","EnableMouse","RegisterForClicks","RegisterForDrag","Raise"}) do r[k]=function()end end
    function r:SetPoint(...)self.point={...}end
    function r:ClearAllPoints()self.point=nil end
    function r:SetTexture(path)self.texture=path end
    function r:SetTexCoord(...)self.uv={...}end
    function r:SetSize(w,h)self.w,self.h=w,h;for _,fn in ipairs(self.hooks.OnSizeChanged or {}) do fn(self)end end
    function r:SetWidth(w)self.w=w end
    function r:SetHeight(h)self.h=h end
    function r:GetWidth()return self.w end
    function r:GetHeight()return self.h end
    function r:SetAlpha(a)self.alpha=a end
    function r:GetAlpha()return self.alpha end
    function r:SetFont(p,s,flags)self.face,self.size,self.flags=p,s,flags;return true end
    function r:GetFont()return self.face,self.size,self.flags end
    function r:SetText(t)self.text=t end
    function r:SetTextColor(...)self.color={...}end
    function r:GetUnboundedStringWidth()return #(self.text or "")*(self.size or 10)*.45 end
    function r:NaturalHeight()
        local width=math.max(self.w,1)
        local lines=math.max(1,math.ceil(self:GetUnboundedStringWidth()/width))
        return lines*(self.size or 10)
    end
    function r:GetStringHeight()
        local natural=self:NaturalHeight()
        return self.h>0 and math.min(self.h,natural) or natural
    end
    function r:IsTruncated()return self.h>0 and self:NaturalHeight()>self.h end
    function r:CreateTexture()return Region(self)end
    function r:CreateFontString()local child=Region(self);child.isText=true;return child end
    function r:SetScript(k,fn)self.scripts[k]=fn end
    function r:GetScript(k)return self.scripts[k] end
    function r:HookScript(k,fn)self.hooks[k]=self.hooks[k] or {};table.insert(self.hooks[k],fn)end
    function r:Fire(k,...)if self.scripts[k] then self.scripts[k](self,...)end;for _,fn in ipairs(self.hooks[k] or {}) do fn(self,...)end end
    function r:Show()self.shown=true;self:Fire("OnShow")end
    function r:Hide()self.shown=false;self:Fire("OnHide")end
    function r:IsShown()return self.shown end
    function r:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible()) end
    function r:SetEnabled(v)self.enabled=v end
    function r:IsEnabled()return self.enabled end
    function r:RegisterEvent(e)self.events[e]=true end
    function r:UnregisterAllEvents()self.events={}end
    function r:SetScale(v)self.scale=v end
    function r:GetFrameLevel()return self.level end
    function r:SetFrameLevel(v)self.level=v end
    function r:SetMovable(v)self.movable=v end
    function r:StartMoving()assert(self.movable);self.moving=true end
    function r:StopMovingOrSizing()self.moving=false end
    return r
end
UIParent=Region();UIParent:SetSize(1920,1080)
UISpecialFrames={}
local driver
local standalone,timers={},{}
CreateFrame=function(_,_,parent)
    local r=Region(parent)
    if not parent then standalone[#standalone+1]=r;if not driver then driver=r end end
    return r
end
C_Timer={After=function(delay,fn)assert(delay==.75);timers[#timers+1]=fn end}
local function Wake()
    local pending=timers;timers={}
    for _,fn in ipairs(pending)do fn() end
end
local combat,cinematic=false,false
InCombatLockdown=function()return combat end
InCinematic=function()return cinematic end
local scale,outline=1,"none"
local reduced=true
local tutorialState="pending"
local ns={Client={IsRetail=function()return true end},Settings={Get=function(k)return k=="fontScale" and scale or k=="fontOutline" and outline or k=="reduceMotion" and reduced or nil end},
    Widgets={PressFeedback=function()end}}
ns.Settings.PrepareHandbook=function()return tutorialState=="pending" end
ns.Settings.AcknowledgeHandbook=function()tutorialState="acknowledged" end
assert(loadfile(root.."/UI/Motion.lua"))("DuelsReimagined",ns)
local function Tick(dt)local fn=driver:GetScript("OnUpdate");if fn then fn(driver,dt)end end
local function Idle()local s=ns.Motion.GetRuntimeState();assert(s.active==0 and not s.driver,"handbook animation leaked")end
assert(loadfile(root.."/UI/Style.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/UI/HandbookContent.lua"))("DuelsReimagined",ns)
local retail,forever=ns.HandbookChapters(true),ns.HandbookChapters(false)
assert(#retail==12 and #forever==11 and retail[11].key=="wargames" and forever[11].key=="options")
local seen={}
for _,c in ipairs(retail)do
    assert(not seen[c.key] and c.art>=1 and c.art<=12 and #c.spreads==2);seen[c.key]=true
    for _,s in ipairs(c.spreads)do
        assert(#s.intro>100 and #s.steps==3 and #s.note>0 and #s.tip>0)
        for _,step in ipairs(s.steps)do assert(#step[1]>0 and #step[2]>50 and #step[2]<=170)end
        local prose=table.concat({s.title,s.right,s.intro,s.note,s.tip,s.steps[1][2],s.steps[2][2],s.steps[3][2]}," "):lower()
        assert(not prose:find("private test",1,true) and not prose:find("locked build",1,true) and not prose:find("planned ranking",1,true))
    end
end
assert(loadfile(root.."/UI/Handbook.lua"))("DuelsReimagined",ns)
assert(not ns.Handbook.frame)
ns.Style.ApplyTheme("MatchedFont")
local login=standalone[#standalone]
assert(login.events.PLAYER_ENTERING_WORLD)
combat=true;login:Fire("OnEvent","PLAYER_ENTERING_WORLD",true,false);Wake()
assert(not ns.Handbook.frame and tutorialState=="pending" and login.events.PLAYER_REGEN_ENABLED)
combat=false;cinematic=true;login:Fire("OnEvent","PLAYER_REGEN_ENABLED");Wake()
assert(not ns.Handbook.frame and tutorialState=="pending" and login.events.CINEMATIC_STOP)
cinematic=false;login:Fire("OnEvent","CINEMATIC_STOP");Wake()
local frame=assert(ns.Handbook.frame)
assert(frame:IsShown() and tutorialState=="acknowledged" and not next(login.events))
local function CheckBookCenter()
    local art
    for _,child in ipairs(frame.children) do
        if child.texture and child.texture:find("Book.tga",1,true) and child.h==frame.h then art=child end
    end
    local point=frame.point
    assert(point[1]=="CENTER" and point[2]==UIParent and point[3]=="CENTER")
    local left=UIParent.w/2+(point[4]-frame.w/2)*frame.scale
    local spine=left+(art.point[4]+art.w/2)*frame.scale
    assert(math.abs(spine-UIParent.w/2)<.01,"book spine must center independently of bookmarks")
    assert(left>=15.99 and left+frame.w*frame.scale<=UIParent.w-15.99,"bookmark frame must fit")
end
CheckBookCenter()
UIParent:SetSize(1024,768);frame:Fire("OnEvent","DISPLAY_SIZE_CHANGED");CheckBookCenter()
UIParent:SetSize(1920,1080);frame:Fire("OnEvent","UI_SCALE_CHANGED");CheckBookCenter()
assert(not ns.Handbook.MaybeOpen())
frame:Fire("OnEvent","CINEMATIC_START")
assert(not frame:IsShown() and tutorialState=="acknowledged")
assert(ns.Handbook.Open())
local function Find(region,condition)
    if condition(region)then return region end
    for _,r in ipairs(region.children)do local found=Find(r,condition);if found then return found end end
end
local function Text(t)return Find(frame,function(r)return r.isText and r.text==t end)end
-- V04 moved shared MenuButton art into a mouse-disabled visual child.
local function Control(label)
    local r=label
    while r and not r.scripts.OnClick do r=r.parent end
    return assert(r,"missing real button for "..tostring(label.text))
end
local title=assert(Text("Welcome, Duelist"))
assert(title.face=="MatchedFont")
local first=assert(Text("Your First Duel"));assert(first.face=="MatchedFont")
local welcomeTab=assert(Text("Welcome")).parent
assert(welcomeTab.selected:GetAlpha()==1 and first.parent.selected:GetAlpha()==0)
assert(welcomeTab.selected.texture:find("HandbookTabs.png",1,true))
Control(first):Fire("OnClick");assert(Text("Your First Duel") and Text("Chapter 2/12  |  1/2"))
assert(welcomeTab.selected:GetAlpha()==0 and first.parent.selected:GetAlpha()==1)
local nextControl=assert(Text("Next  >"));Control(nextControl):Fire("OnClick");assert(Text("Inside the Circle") and Text("Chapter 2/12  |  2/2"))
Control(nextControl):Fire("OnClick");assert(Text("Choosing Your Mode") or Text("Ranked & Unranked"))
local back=assert(Text("<  Back"));Control(back):Fire("OnClick");assert(Text("Inside the Circle"))
assert(ns.Handbook.Open())
for i,c in ipairs(retail)do
    for n,s in ipairs(c.spreads)do
        assert(Text(s.title) and Text("Chapter "..i.."/12  |  "..n.."/2"))
        for _,step in ipairs(s.steps) do local label=assert(Text(step[2]));assert(not label:IsTruncated(),"clipped body: "..step[1]) end
        local button=assert(Text(i==12 and n==2 and "Finish" or "Next  >"));Control(button):Fire("OnClick")
    end
end
assert(not frame:IsShown() and tutorialState=="acknowledged")
assert(not ns.Handbook.MaybeOpen());assert(ns.Handbook.Open())
local grip=assert(Find(frame,function(r)return r.scripts.OnDragStart~=nil end))
grip:Fire("OnDragStart");assert(frame.moving)
grip:Fire("OnDragStop");assert(not frame.moving)
scale=1.2;outline="outline";ns.Style.ApplyTheme("NewMatchedFont")
local probe=ns.Style.Text(frame,string.rep("long text ",12),18,{1,1,1,1})
probe:SetSize(200,45);ns.Style.ConstrainText(probe,200,45,9,true)
ns.Style.RefreshFontRegion(probe)
assert(probe:GetHeight()==45 and not probe:IsTruncated(),"natural height measurement failed")
assert(title.face=="NewMatchedFont" and title.flags=="OUTLINE")
grip:Fire("OnDragStart");assert(frame.moving)
combat=true;frame:Fire("OnEvent","PLAYER_REGEN_DISABLED")
assert(not frame.moving and not frame:IsShown() and not next(frame.events))
assert(not ns.Handbook.Open())
combat=false;assert(ns.Handbook.Open());assert(ns.Handbook.frame==frame and Text("Welcome, Duelist"))
assert(#UISpecialFrames==1)
local skip=assert(Text("Skip Tutorial"));Control(skip):Fire("OnClick")
assert(not frame:IsShown() and not next(frame.events))
-- Exercise the real event-driven Motion driver, not a synchronous tween stub.
reduced=false
assert(ns.Handbook.Open());assert(frame:GetAlpha()==0 and frame:IsShown())
Tick(.12);assert(frame:GetAlpha()>0 and frame:GetAlpha()<1);CheckBookCenter()
Tick(.13);assert(frame:GetAlpha()==1);Idle()
local nextButton=Control(assert(Text("Next  >")))
nextButton:Fire("OnClick")
assert(Text("Chapter 1/12  |  1/2")) -- no content jump before the fold
Tick(.10);assert(Text("Chapter 1/12  |  1/2"))
local curved=assert(Find(frame,function(r)return #r.children>=96 and r.children[1].texture and r.children[1].texture:find("Book.tga",1,true) end))
assert(curved:IsShown() and curved:GetAlpha()==1)
local narrow,wide=math.huge,0
for _,r in ipairs(curved.children) do if r.texture and r.texture:find("Book.tga",1,true) then narrow=math.min(narrow,r:GetWidth());wide=math.max(wide,r:GetWidth()) end end
assert(wide>narrow,"page edge must bend")
Tick(.11);assert(Text("Chapter 1/12  |  2/2"))
Tick(.20);Idle();assert(not curved:IsShown())
-- Backward turn, then rapid retarget: complete the earlier destination
-- before accepting the next command. No queued or stale callbacks.
Control(assert(Text("<  Back"))):Fire("OnClick");Tick(.08)
nextButton:Fire("OnClick");Tick(.40)
assert(Text("Chapter 1/12  |  2/2"));Idle()
nextButton:Fire("OnClick");Tick(.08)
frame:Fire("OnEvent","UI_SCALE_CHANGED")
assert(Text("Chapter 2/12  |  1/2"));Idle()
nextButton:Fire("OnClick");Tick(.08);reduced=true;Tick(.02)
assert(Text("Chapter 2/12  |  2/2"));Idle()
reduced=false
nextButton:Fire("OnClick");Tick(.08);combat=true
frame:Fire("OnEvent","PLAYER_REGEN_DISABLED")
assert(not frame:IsShown() and frame:GetAlpha()==1 and not next(frame.events));Idle()
combat=false;assert(ns.Handbook.Open());Tick(.25)
assert(Text("Welcome, Duelist"));Idle()
Control(assert(Text("Skip Tutorial"))):Fire("OnClick");Tick(.09)
assert(frame:IsShown() and frame:GetAlpha()>0 and frame:GetAlpha()<1)
-- Reopening mid-close cancels the old hide callback.
assert(ns.Handbook.Open());Tick(.25);assert(frame:IsShown() and frame:GetAlpha()==1);Idle()
Control(assert(Text("Skip Tutorial"))):Fire("OnClick");Tick(.19)
assert(not frame:IsShown() and frame:GetAlpha()==1);Idle()
assert(ns.Handbook.Open());Tick(.05);frame:Hide() -- native Escape path
assert(not frame:IsShown() and not next(frame.events));Idle()
reduced=true
-- Fresh mock client, no shared frame names in this isolated fixture.
ns.Client.IsRetail=function()return false end
UISpecialFrames={}
assert(loadfile(root.."/UI/Handbook.lua"))("DuelsReimagined",ns)
assert(ns.Handbook.Open());frame=ns.Handbook.frame
assert(not Text("War Games"))
assert(Text("Options & Commands")).parent:Fire("OnClick")
assert(Text("Chapter 11/11  |  1/2"))
Control(assert(Text("Next  >"))):Fire("OnClick")
Control(assert(Text("Finish"))):Fire("OnClick")
assert(not frame:IsShown())
Idle()
print("Handbook: illustrated tabs, all spreads, both clients, fonts, drag, directional turns, reopen/close and motion cleanup contracts passed")

-- Actual render-boundary fixture: a translated catalog is loaded before
-- the lazy constructor, but chapter identities and source prose remain stable.
GetLocale=function()return "deDE" end
assert(loadfile(root.."/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/Core/Localization.lua"))("DuelsReimagined",ns)
local original=ns.HandbookChapters(false)[1].spreads[1]
local langPrefs={}
local oldGet=ns.Settings.Get
ns.Settings.Get=function(k)
    if k=="addonLanguage" or k=="handbookLanguage" then return langPrefs[k] end
    return oldGet(k)
end
ns.Settings.Set=function(k,v)langPrefs[k]=v;return true end
assert(ns.Localization.Initialize())
assert(ns.Localization.Register("deDE",{
    ["The Duelist's"]="Das Duellantenbuch",
    ["Welcome"]="Willkommen",
    ["Welcome, Duelist"]="Willkommen, Duellant",
    ["Skip Tutorial"]="Tutorial überspringen",
    ["Next  >"]="Weiter  >",
    ["Chapter %d/%d  |  %d/%d"]="Kapitel %d/%d  |  %d/%d",
    [original.intro]="Einführung",
    [original.steps[1][1]]="Addon öffnen",
    [original.steps[1][2]]="Benutze /duels",
}))
assert(ns.Localization.Register("ltLT",{
    ["The Duelist's"]="Dvikovininko",["Handbook"]="Vadovas",["Welcome"]="Sveiki atvykę",
    ["Welcome, Duelist"]="Sveikas, dvikovininke!",["Chapter %d/%d  |  %d/%d"]="Skyrius %d/%d  |  %d/%d",
    ["Next  >"]="Toliau  >",["Skip Tutorial"]="Praleisti vadovą"
}))
-- The real Handbook callback owns repaint and preserves its spread. The
-- shared chooser is tested separately; use an inert selection adapter here.
ns.Widgets.LanguageSelector=function(parent,owner,scope,changed)
    assert(scope=="handbook" and parent==owner)
    local b=CreateFrame("Button",nil,parent)
    function b.Choose(key)
        assert(ns.Localization.SetPreference(scope,key));changed()
    end
    return b
end
UISpecialFrames={}
assert(loadfile(root.."/UI/Handbook.lua"))("DuelsReimagined",ns)
assert(ns.Handbook.Open());frame=ns.Handbook.frame
assert(Text("Das Duellantenbuch") and Text("Willkommen") and Text("Willkommen, Duellant"))
assert(Text("Einführung") and Text("Addon öffnen") and Text("Benutze /duels"))
assert(Text("Kapitel 1/11  |  1/2") and Text("Weiter  >"))
assert(ns.HandbookChapters(false)[1].key=="welcome" and original.title=="Welcome, Duelist")
Control(assert(Text("Weiter  >"))):Fire("OnClick")
assert(Text("Kapitel 1/11  |  2/2"))
ns.Handbook.languageButton.Choose("ltLT")
assert(Text("Skyrius 1/11  |  2/2") and Text("Dvikovininko") and Text("Sveiki atvykę"))
assert(ns.Localization.GetLocale()=="deDE" and ns.Localization.GetHandbookLocale()=="ltLT")
ns.Handbook.languageButton.Choose("auto")
assert(Text("Kapitel 1/11  |  2/2") and Text("Willkommen"))
Control(assert(Text("Tutorial überspringen"))):Fire("OnClick")
assert(not frame:IsShown());Idle()
print("Handbook localized render boundary: PASS (static controls, chapter prose, counter, stable source data)")
