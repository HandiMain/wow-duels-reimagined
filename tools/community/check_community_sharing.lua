local ns={}
local root="addon/DuelsReimagined/"
assert(loadfile(root.."Core/RuntimeSafety.lua"))("DR",ns)
assert(loadfile(root.."Core/CompetitiveScope.lua"))("DR",ns)
assert(loadfile(root.."Core/CommunitySharing.lua"))("DR",ns)
local S=ns.CommunitySharing
local function event()
    return {scope="TOURNAMENT",role="host",now=1900,event={id="E",state="open",client="retail",region="EU",ruleset="retail",faction="Alliance",organizer="Host-Realm",count=13,
        draft={name="Twilight Cup",location="Elwynn Forest",startUTC="2026-12-12 20:00",startAt=2000,registrationClosesAt=1950,capacity=16,bestOf=3,minLevel=0,maxLevel=0,rules="No consumables"}}}
end
local p=event()
local m=assert(S.FromProjection(p))
assert(S.HasChoice(m,"registration") and S.HasChoice(m,"spots") and S.HasChoice(m,"soon"))
local a=assert(S.Build(m,"registration","chat","Join us"))
assert(#a<=S.CHAT_BYTES and a:find("Duels Reimagined",1,true) and a:find("Host-Realm",1,true) and a:find("Tournaments > Browse",1,true))
assert(S.Build(m,"registration","discord",""):find("<t:2000:F>",1,true))
local rich=assert(S.Build(m,"registration","discord","Join us"))
assert(rich:find("https://github.com/HandiMain/wow-duels-reimagined",1,true))
assert(#rich>700 and rich:find("**Event details**",1,true) and rich:find("**How to register**",1,true))
assert(rich:find("🎟️",1,true) and rich:find("<t:1950:F>",1,true) and rich:find("No consumables",1,true))
assert(rich:find("Host",1,true) and rich:find("Join us",1,true))
-- Read the published record on every projection; no invented default rules.
do
    local actual=event()
    local function message()
        return assert(S.Build(assert(S.FromProjection(actual)),"registration","discord",""))
    end
    assert(message():find("Character eligibility: Any level",1,true))
    actual.event.draft.rules=""
    local empty=message()
    assert(empty:find("No additional rules set by the organizer.",1,true))
    assert(not empty:find("No consumables",1,true))
    actual.event.draft.rules="Potions allowed; no outside buffs"
    assert(message():find("Organizer rules: Potions allowed; no outside buffs",1,true))
    for _,v in ipairs({{40,60,"Levels 40 - 60"},{60,0,"Level 60 or above"},{0,59,"Level 59 or below"},{60,60,"Level 60 only"}})do
        actual.event.draft.minLevel=v[1];actual.event.draft.maxLevel=v[2]
        assert(message():find("Character eligibility: "..v[3],1,true))
    end
    actual.event.draft.minLevel=nil;actual.event.draft.rules=nil
    local unknown=message()
    assert(unknown:find("Level requirements unavailable",1,true))
    assert(unknown:find("Organizer rules unavailable",1,true))
    assert(not unknown:find("Any level",1,true) and not unknown:find("No additional rules set",1,true))
    assert(unknown:find("Rating: Tournament matches do not affect ranked rating.",1,true))
end
local longAddon=assert(S.Build(S.Addon(),"addon","chat",""))
local shortAddon=assert(S.Build(S.Addon(),"addon","short",""))
local richAddon=assert(S.Build(S.Addon(),"addon","discord",""))
do
    assert(S.DiscordInvite()=="https://discord.gg/8uCBydNasK")
    assert(S.ProjectPage()=="https://github.com/HandiMain/wow-duels-reimagined")
    assert(S.DownloadPage()=="https://www.curseforge.com/wow/addons/duels-reimagined")
    local promo=assert(S.Build(m,"registration","addon",string.rep("x",80)))
    for _,text in ipairs({longAddon,shortAddon,richAddon,rich,promo}) do
        for _,url in ipairs({S.DownloadPage(),S.ProjectPage(),S.DiscordInvite()}) do
            local _,last=assert(text:find(url,1,true))
            assert(not text:find(url,last+1,true))
        end
    end
    assert(not longAddon:find("Combat Review",1,true) and not richAddon:find("Combat Review",1,true))
    assert(#shortAddon<=175 and #richAddon<2000 and #rich<2000)
    assert(a:find(S.DownloadPage(),1,true))
end
assert(#longAddon>=195 and #longAddon<=S.CHAT_BYTES and #longAddon>#shortAddon)
assert(#richAddon>850 and richAddon:find("🏆",1,true) and richAddon:find("**Competitive duels**",1,true))
for _,format in ipairs({"chat","short","discord","addon"}) do
    for _,choice in ipairs(m.options) do
        local v=assert(S.Build(m,choice.key,format,string.rep("é",40)))
        if format~="discord" then assert(#v<=S.CHAT_BYTES and not v:find("[%c|]")) end
    end
end
p.event.count=16;m=assert(S.FromProjection(p));assert(not S.HasChoice(m,"registration") and not S.HasChoice(m,"spots"))
p.now=2050;m=assert(S.FromProjection(p));assert(S.HasChoice(m,"scheduled"))
p.event.state="cancelled";m=assert(S.FromProjection(p));assert(S.HasChoice(m,"cancelled") and not S.HasChoice(m,"registration"))
assert(not S.Build(m,"cancelled","discord",""):find("How to register",1,true))
p.role="player";assert(not S.FromProjection(p))
p=event();p.scope="SIMULATED";assert(not S.FromProjection(p));p.scope="PRIVATE_TEST";assert(not S.FromProjection(p))
p=event();p.event.draft.name=string.rep("é",30);p.event.draft.location=string.rep("é",50)
m=assert(S.FromProjection(p));a=assert(S.Build(m,"registration","chat",string.rep("é",40)))
assert(#a<=S.CHAT_BYTES and a:find("Host-Realm",1,true) and not a:find("|",1,true))
p=event();m=assert(S.FromListing(p.event,p.now));assert(m.reported and S.Build(m,"spots","chat",""):find("reported",1,true))
p.bracket={state="running",rounds={{{a="A",b="B",state="ready"}}}};p.names={A="Frostblade",B="Ashwarden"}
m=assert(S.FromProjection(p));assert(S.HasChoice(m,"final") and S.Build(m,"final","chat",""):find("Frostblade vs Ashwarden",1,true))
p.held=true;assert(not S.FromProjection(p));p.held=false
p.bracket.state="completed";p.bracket.champion="A";assert(not S.FromProjection(p))
p.finalized=true;m=assert(S.FromProjection(p));assert(S.HasChoice(m,"champion"))
local win=assert(S.Build(m,"champion","discord",""));assert(win:find("🏆",1,true) and win:find("Frostblade",1,true) and not win:find("How to register",1,true))
assert(S.FromArchive({scope="TOURNAMENT",board={scope="TOURNAMENT",event=p.event,bracket=p.bracket,names=p.names}}))
assert(not S.FromArchive({scope="SIMULATED",board={scope="TOURNAMENT",event=p.event,bracket=p.bracket,names=p.names}}))
assert(S.Build(S.Addon(),"addon","discord",""):find("Project:",1,true))
local combat,locked,draft,opened=false,false,nil,0
InCombatLockdown=function()return combat end
C_ChatInfo={InChatMessagingLockdown=function()return locked end,SendChatMessage=function()error("Must never send")end}
ChatFrameUtil={GetActiveWindow=function()return draft end,OpenChat=function(text)opened=opened+1;assert(text=="Duels Reimagined: test")end}
assert(S.OpenChat("Duels Reimagined: test") and opened==1)
draft={};assert(not S.OpenChat("Duels Reimagined: test") and opened==1);draft=nil
combat=true;assert(not S.OpenChat("Duels Reimagined: test"));combat=false
locked=true;assert(not S.OpenChat("Duels Reimagined: test"));locked=false
assert(not S.OpenChat("/say test") and not S.OpenChat("a\nb") and not S.OpenChat(string.rep("x",241)))
ChatFrameUtil=nil;ChatEdit_GetActiveWindow=function()return nil end;ChatFrame_OpenChat=function()opened=opened+1 end
assert(S.OpenChat("Duels Reimagined: test") and opened==2)
ChatEdit_GetActiveWindow=nil;assert(not S.OpenChat("Duels Reimagined: test"))
print("Community sharing: PASS (scope, event status, reports, byte bounds, native draft, combat/lockdown, no sends)")

-- Native UI mock: validates one lazy dialog, preview selection, close/escape,
-- draft refusal/recovery, event refresh and cleanup. Not live frame evidence.
do
    local nodes={}
    local function Frame(kind,name,parent)
        local f={kind=kind,name=name,parent=parent,shown=true,enabled=true,scripts={},events={},width=570,height=470,text=""}
        nodes[#nodes+1]=f
        local function nop()end
        for _,k in ipairs({"SetPoint","SetAllPoints","SetFrameLevel","EnableMouse","SetScale","SetFont","SetTextColor","SetTextInsets","SetMaxLetters","SetAutoFocus","SetMultiLine","SetJustifyH","SetJustifyV","SetWordWrap","SetScrollChild","EnableMouseWheel","SetTexture"})do f[k]=nop end
        function f:GetFrameLevel()return 10 end
        function f:SetSize(w,h)self.width=w;self.height=h end
        function f:GetWidth()return self.width end
        function f:GetHeight()return self.height end
        function f:SetHeight(h)self.height=h end
        function f:SetScript(k,fn)self.scripts[k]=fn end
        function f:HookScript(k,fn)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;fn(...)end end
        function f:Fire(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
        function f:Hide()if self.shown then self.shown=false;self:Fire("OnHide")end end
        function f:Show()self.shown=true end
        function f:IsShown()return self.shown end
        function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
        function f:SetShown(v)if v then self:Show()else self:Hide()end end
        function f:SetEnabled(v)self.enabled=not not v end
        function f:Disable()self.enabled=false end
        function f:SetText(s)self.text=s;self:Fire("OnTextChanged",false)end
        function f:GetText()return self.text end
        function f:ClearFocus()self.focus=false end
        function f:SetFocus()self.focus=true;self:Fire("OnEditFocusGained")end
        function f:HighlightText()self.selected=true end
        function f:SetVerticalScroll(v)self.offset=v end
        function f:GetVerticalScroll()return self.offset or 0 end
        function f:GetVerticalScrollRange()return 100 end
        function f:RegisterEvent(v)self.events[v]=true end
        function f:UnregisterEvent(v)self.events[v]=nil end
        function f:CreateTexture()return Frame("Texture",nil,self)end
        return f
    end
    CreateFrame=Frame
    local parent=Frame("Frame","main");parent:SetSize(940,690)
    ns.Window={frame=parent}
    local c={1,1,1,1}
    ns.Style={color={text=c,pale=c,muted=c,body=c,nav=c,goldDim=c,gold=c},Fill=function()end,Border=function()end,BindFont=function()end,
        Text=function(p,text)local f=Frame("Text",nil,p);f:SetText(text);return f end,
        Action=function(p,text)local f=Frame("Button",nil,p);f.label=Frame("Text",nil,f);f.label:SetText(text);return f end}
    ns.Chrome={Sharp=function()end}
    ns.Widgets={CloseChoices=function()end};ns.Tooltips={Hide=function()end}
    UISpecialFrames={}
    local blocked,chatDraft,chatOpened=false,nil,nil
    InCombatLockdown=function()return blocked end
    C_ChatInfo={InChatMessagingLockdown=function()return false end,SendChatMessage=function()error("No sends")end}
    ChatFrameUtil={GetActiveWindow=function()return chatDraft end,OpenChat=function(text)chatOpened=text end}
    assert(loadfile(root.."UI/CommunitySharing.lua"))("DR",ns)
    assert(S.OpenAddon())
    local popup,copyButton,chatButton,box,discord
    for _,f in ipairs(nodes)do
        if f.name=="DuelsReimaginedSharingPopup" then popup=f end
        if f.kind=="EditBox" and f:GetWidth()==516 then box=f end
        if f.label then
            if f.label.text=="Select to Copy" then copyButton=f
            elseif f.label.text=="Open in Chat" then chatButton=f
            elseif f.label.text=="Discord" then discord=f end
        end
    end
    assert(popup and box and copyButton and chatButton and discord)
    assert(popup:IsShown() and #UISpecialFrames==1 and popup.events.PLAYER_REGEN_DISABLED)
    copyButton:Fire("OnClick");assert(box.focus and box.selected)
    discord:Fire("OnClick");assert(not chatButton.enabled and box.text:find("Project:",1,true))
    S.Close();assert(not popup:IsShown() and not box.focus and box.text=="" and not next(popup.events))
    chatDraft={};assert(S.OpenAddon());assert(chatButton.enabled)
    chatButton:Fire("OnClick");assert(not chatOpened and popup:IsShown())
    chatDraft=nil;chatButton:Fire("OnClick");assert(chatOpened and not popup:IsShown())
    local p=event()
    assert(S.Open(function()return S.FromProjection(p)end))
    p.event.count=16
    copyButton:Fire("OnClick");assert(not box.focus and box.text:find("Scheduled start",1,true))
    copyButton:Fire("OnClick");assert(box.focus)
    p.scope="SIMULATED";S.RefreshIfOpen();assert(not copyButton.enabled and not chatButton.enabled and box.text=="")
    popup:Fire("OnEvent","PLAYER_REGEN_DISABLED");assert(not popup:IsShown())
    local fake=event();fake.scope="SIMULATED"
    assert(not S.FromProjection(fake) and not S.FromRehearsal)
    blocked=true;assert(not S.OpenAddon());blocked=false
    assert(S.OpenAddon());parent:Hide();assert(not popup:IsShown())
    assert(#UISpecialFrames==1)
    print("Community sharing UI: PASS (one modal, copy selection, draft guard, stale source, combat and hide cleanup)")
end
