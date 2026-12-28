-- Mock the actual HUD controller, no live game APIs or saved data.
local frames={}
local noop=function()end
local methods={}
function methods:SetSize(w,h)self.w=w;self.h=h end
function methods:SetHeight(h)self.h=h end
function methods:GetWidth()return self.w or 0 end
function methods:GetHeight()return self.h or 0 end
function methods:GetParent()return self.parent end
function methods:SetPoint(...)self.point={...}end
function methods:ClearAllPoints()self.point=nil end
function methods:SetScript(k,f)self.scripts[k]=f end
function methods:GetScript(k)return self.scripts[k] end
function methods:HookScript(k,f)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;f(...)end end
function methods:SetShown(v)if v then self:Show()else self:Hide()end end
function methods:Show()local old=self.shown;self.shown=true;if not old and self.scripts.OnShow then self.scripts.OnShow(self)end end
function methods:Hide()local old=self.shown;self.shown=false;if old and self.scripts.OnHide then self.scripts.OnHide(self)end end
function methods:IsShown()return self.shown end
function methods:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function methods:SetText(t)self.text=t end
function methods:SetTextColor(...)self.textColor={...}end
function methods:SetAlpha(v)self.alpha=v end
function methods:GetAlpha()return self.alpha or 1 end
function methods:IsMouseOver()return self.mouseOver==true end
function methods:SetStatusBarTexture(t)self.barTexture=t end
function methods:SetMinMaxValues(lo,hi)self.low,self.high=lo,hi end
function methods:SetValue(v)self.value=v end
function methods:SetTexture(t)self.texture=t end
function methods:SetColorTexture(...)self.color={...}end
function methods:SetVertexColor(...)self.vertex={...}end
function methods:SetScale(v)self.scale=v end
function methods:GetScale()return self.scale or 1 end
function methods:GetEffectiveScale()return self.scale or 1 end
function methods:GetFrameLevel()return self.level or 1 end
function methods:SetFrameLevel(level)self.level=level end
function methods:SetEnabled(enabled)self.enabled=enabled end
function methods:SetHighlightTexture(texture)self.highlight=texture end
function methods:RegisterForClicks(...)self.clicks={...}end
function methods:GetCenter()return self.point[4],self.point[5]+(self.point[1]=="BOTTOM" and self.h/2 or -self.h/2) end
function methods:RegisterEvent(e)self.events[e]=true end
function methods:UnregisterAllEvents()self.events={}end
local function Frame(parent)
    local f=setmetatable({parent=parent,scripts={},events={},shown=true}, {__index=function(_,k)return methods[k] or (type(k)=="string" and k:match("^[A-Z]") and noop or nil) end})
    frames[#frames+1]=f;return f
end
function methods:CreateTexture()return Frame(self)end
function methods:CreateFontString()return Frame(self)end
CreateFrame=function(_,name,parent)local f=Frame(parent);if name then _G[name]=f end;return f end
UIParent=Frame(nil);UIParent:SetSize(1440,900)
local now=100
GetTime=function()return now end
local pendingTimers={}
C_Timer={NewTimer=function(delay,fn)local t={delay=delay,fn=fn};function t:Cancel()self.cancelled=true end;pendingTimers[#pendingTimers+1]=t;return t end}
local function FlushTimers()local list=pendingTimers;pendingTimers={};for _,t in ipairs(list)do if not t.cancelled then t.fn() end end end
local inCombat=false
InCombatLockdown=function()return inCombat end
local C=setmetatable({}, {__index=function(t,k)local v={1,1,1,1};rawset(t,k,v);return v end})
local prefs={duelHUDEnabled=true,duelHUDLocked=false,duelHUDScale=1}
local px,py,positionFormat=.4,.5,nil
local fits,anchors,subscribers=0,0,0
local fitted={}
local snap={state="idle"}
local target="target"
local duelListener,discoveryListener
local discovery={state="idle"}
local watchedOpponent
local rankAvailable,rankReason,rankSelectable=false,"Ranked testing disabled",false
local probes=0
local probeCooldown=false
local inspected={}
local profilePreview=false
local challengeAvailable,challengeReason,challengeCode=true,nil,nil
local allowedLaunch,launches=false,{}
StartDuel=function()error("HUD mock must not invoke native duel")end
local function ID(unit)
    local name=unit=="target" and target or unit~="target" and unit or nil
    if not name or name=="NPC" then return nil end
    return {guid="Player-1-"..name,name=name}
end
UnitGUID=function(unit)local id=ID(unit);return id and id.guid end
local function Subscribe()subscribers=subscribers+1;return function()subscribers=subscribers-1 end end
local ns={
    Style={color=C,Text=function(p,t)local f=Frame(p);f:SetText(t);return f end,
        ConstrainText=function(label,w,h)assert(w>0 and h>0);fits=fits+1;fitted[label]=true end,
        Plate=noop,FeedbackOverlay=function(p)return Frame(p)end},
    Settings={Get=function(k)return prefs[k] end,GetDuelHUDPosition=function()return px,py,positionFormat end,
        Set=function(k,v)prefs[k]=v end,
        SetDuelHUDPosition=function(x,y,anchor)px,py,positionFormat=x,y,anchor end},
    Motion={Fade=function(f,a)f.alpha=a end,Duration=function()return .1 end,Stop=noop,Value=function(key,from,to,_,apply)apply(key,(from+to)/2);apply(key,to)end},Widgets={PressFeedback=noop},
    Chrome={Sharp=function(t)return t end},
    Header={CreateHUDButton=function(p,name,size)
        local b=Frame(p);b:SetSize(size,size);b.art=Frame(b);b.chosen=Frame(b)
        b.headerControl=name
        function b:SetGlyph(glyph)self.art:SetTexture(glyph..".png")end
        b:SetGlyph(name)
        return b
    end},
    Client={IsSupported=function()return true end},
    Group={ReadCompetitiveIdentity=ID},
    CompetitiveLifecycle={RankedAvailability=function()return rankAvailable,rankReason,rankSelectable end,GetDuelMode=function()return nil end,GetSnapshot=function()return {}end},
    CompetitivePreview={IsActive=function()return profilePreview end},
    CompetitiveUI={CreateRankEmblem=function(p)local f=Frame(p);f.Paint=noop;return f end,
        OpenContextProfile=function(guid)inspected[#inspected+1]=guid end},
    DuelDetection={GetSnapshot=function()return snap end,Subscribe=function(fn)duelListener=fn;return Subscribe()end,GetChallengeAvailability=function(guid)
        local id=ID("target");assert(id and (not guid or guid==id.guid),"availability must use current target")
        return challengeAvailable,challengeReason,challengeCode
    end,LaunchWidgetChallenge=function(mode,guid)
        assert(allowedLaunch,"blocked challenge must not launch")
        assert(guid==ID("target").guid)
        launches[#launches+1]=mode and "ranked" or "unranked";return true
    end},
    OpponentDiscovery={SetRenewalTarget=function(guid)watchedOpponent=guid end,
        ProjectLocalRank=function(_,_,guid,own,reason)
            if own and reason=="no_evidence" then return {name="Unranked",label="Unranked",provisional=true} end
        end,
        PeerDisplayRank=function(guid)
            if discovery.state=="compatible" and discovery.opponent and discovery.opponent.guid==guid then return discovery.displayRank,discovery.displayRating end
        end,Subscribe=function(fn)discoveryListener=fn;return Subscribe()end,GetSnapshot=function()return discovery end,ProbeTarget=function()probes=probes+1;if probeCooldown then return false,"cooldown" end;return true end},
    TournamentRegistration={PreviewHasBracket=function()return false end,SubscribePreview=function()return noop end},
    TournamentHUD={IsEditing=function()return false end,Project=function()return nil end,CancelLocalSpectator=noop,GetLocalSpectatorModel=function()return nil end,GetDiagnosticResources=function()return {timers=0} end},
    Notifications={Reanchor=function()anchors=anchors+1 end,Refresh=noop,OnTournamentProgress=noop,ClearTournamentPreview=noop}
}
assert(loadfile("addon/DuelsReimagined/UI/InfoPanel.lua"))("DuelsReimagined",ns)
local levelView={level=3,levelXP=700,nextLevelXP=1750,meetsUnlockLevel=true}
ns.CompetitiveLifecycle.ReadDuelProgression=function()return levelView end
assert(loadfile("addon/DuelsReimagined/UI/DuelHUD.lua"))("DuelsReimagined",ns)
local H=ns.DuelHUD;local root=H.GetNotificationAnchor()
for _,f in ipairs(frames)do if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f,"PLAYER_LOGIN");break end end
assert(root:IsShown() and root:GetHeight()==288 and not H.IsFolded() and subscribers==2)
assert(root:GetScript("OnUpdate") and fits>=12)
local arrow,ranked,header
local upper,foldTrim,controls={},nil,0
local title,foldBacking,foldFace,expandedFace
for _,f in ipairs(frames)do
    if f.texture and f.texture:find("FoldUp.png",1,true)then arrow=f.parent end
    if f.text=="Ranked"then ranked=f end
    if f.scripts.OnDragStart then header=f end
    if f.headerControl then controls=controls+1 end
    if f.parent==root and f.h==42 and f~=arrow and f.scripts.OnDragStart==nil and not f:IsShown() then foldTrim=f end
end
assert(arrow and ranked and ranked:IsVisible() and header and controls==3 and foldTrim)
for _,f in ipairs(frames) do
    if f.text=="Duels Reimagined" then title=f end
    if f.parent==foldTrim and f.color and f.color[4]==1 then foldBacking=f end
    if f.parent==foldTrim and f.texture and f.texture:find("DuelHUDFabricBlend.tga",1,true) and f.w==312 and f.h==30 then foldFace=f end
    if f.parent and f.parent.parent==root and f.parent~=foldTrim and f.texture
        and f.texture:find("DuelHUDFabricBlend.tga",1,true) and f.w==312 and f.h==39 then expandedFace=f end
end
assert(title and foldBacking and foldFace and expandedFace)
-- The current shared shell has fixed-size sculpted corners, not a
-- stretched old rectangular background. Both shells must retain all four.
local function CheckCorners(shell)
    local corners=0
    for _,f in ipairs(frames)do
        if f.parent==shell and f.texture and f.texture:find("DuelHUDSculptedClean.png",1,true)
            and f.w==20 and f.h==20 then corners=corners+1 end
    end
    assert(corners==4,"each HUD shell retains four fixed corners")
end
CheckCorners(foldTrim);CheckCorners(expandedFace.parent)
for _,f in ipairs(frames) do if f.headerControl then assert(f.w==22 and f.h==22 and f.point[5]==-6) end end
assert(foldBacking.w==296 and foldBacking.h==2 and not foldBacking:IsVisible())
assert(expandedFace:IsVisible() and title.point[5]==-4)
local top=root.point[5];local frameCount=#frames
arrow.scripts.OnClick()
assert(H.IsFolded() and prefs.duelHUDFolded==true and root:IsShown() and root:GetHeight()==42 and root.point[5]==top)
assert(not ranked:IsVisible() and arrow:IsVisible() and not root:GetScript("OnUpdate") and subscribers==2)
assert(foldTrim:IsVisible() and arrow.chosen.alpha==.42)
assert(foldBacking:IsVisible() and foldFace:IsVisible() and not expandedFace:IsVisible())
assert(title.point[5]==-8 and arrow.point[5]==-10)
for _,f in ipairs(frames) do if f.headerControl then assert(f.point[5]==-10) end end
assert(arrow.art.texture=="FoldDown.png")
-- Moving while folded stores the expanded centre, not the tiny header centre.
header.scripts.OnDragStart();root.point[4]=720;root.point[5]=650
header.scripts.OnDragStop()
assert(math.abs(px-.5)<.0001 and math.abs(py-(650-155)/900)<.0001)
arrow.scripts.OnClick()
assert(not H.IsFolded() and prefs.duelHUDFolded==false and root:GetHeight()==288 and math.abs(root.point[5]-650)<.001)
assert(ranked:IsVisible() and root:GetScript("OnUpdate") and subscribers==2)
assert(not foldTrim:IsShown() and arrow.chosen.alpha==0)
assert(expandedFace:IsVisible() and title.point[5]==-4 and arrow.point[5]==-6)
assert(arrow.art.texture=="FoldUp.png")
H.Fold(true);prefs.duelHUDEnabled=false;H.Refresh()
assert(not root:IsShown() and subscribers==0 and not root:GetScript("OnUpdate"))
prefs.duelHUDEnabled=true;H.Refresh()
assert(root:IsShown() and H.IsFolded() and root:GetHeight()==42 and subscribers==2)
H.Fold(false)
assert(#frames==frameCount and anchors>3 and ranked:IsVisible())
print("Duel HUD fold mock: PASS (stable top, body visibility, dragging, polling, subscriptions and font registration)")
local function VisibleText(t)
    for _,f in ipairs(frames)do if f.text==t and f:IsVisible() then return true end end
end
local function Select(name)
    target=name;root.scripts.OnEvent(root,"PLAYER_TARGET_CHANGED")
end
local function Publish(s)snap=s;duelListener(s)end
-- Both identity panels are complete, distinct click targets above the
-- native health text. Use the actual profile route and current identity.
do
    local left,right
    for _,f in ipairs(frames) do
        if f.w==142 and f.h==78 and f.scripts.OnClick and f.point[5]==-122 then
            if f.point[4]==12 then left=f elseif f.point[4]==182 then right=f end
        end
    end
    assert(left and right and left.parent==right.parent)
    for _,f in ipairs({left,right}) do
        assert(f.clicks[1]=="LeftButtonUp" and #f.clicks==1 and f.enabled and f:IsVisible())
        assert(not f.highlight,"identity click target must not add visible artwork")
        local foundHealth=false
        for _,child in ipairs(frames) do
            assert(child.parent~=f,"identity click target must not add decorative regions")
            if child.parent==f.parent and child.w==142 and child.h==19
                and child.point and child.point[4]==f.point[4] and child.point[5]==-181 then
                foundHealth=true;assert(f:GetFrameLevel()>child:GetFrameLevel())
            end
        end
        assert(foundHealth,"profile hitbox covers native health overlay")
    end
    local start=#inspected
    left.scripts.OnClick();right.scripts.OnClick()
    assert(#inspected==start+2 and inspected[start+1]==ID("player").guid and inspected[start+2]==ID("target").guid)
    Select("profilePeer");right.scripts.OnClick()
    assert(inspected[#inspected]==ID("target").guid and #inspected==start+3)
    inCombat=true;left.scripts.OnClick();right.scripts.OnClick()
    assert(#inspected==start+3,"combat cannot open profiles")
    inCombat=false;profilePreview=true;right.scripts.OnClick()
    assert(#inspected==start+3,"competitive preview cannot open profiles")
    profilePreview=false;H.TogglePreview()
    assert(not left.enabled and not right.enabled)
    left.scripts.OnClick();right.scripts.OnClick();assert(#inspected==start+3)
    H.TogglePreview()
    Select(nil);FlushTimers();assert(not left:IsVisible() and not right:IsVisible())
    Select("target");assert(left.enabled and right.enabled)
    H.Fold(true);assert(not left:IsVisible() and not right:IsVisible());H.Fold(false)
    assert(left:IsVisible() and right:IsVisible() and #frames==frameCount)
    print("Widget profile hitbox: PASS (both panels, layering, current identity, combat, preview, target loss and fold)")
end

local accents={}
for _,f in ipairs(frames) do
    if type(f.texture)=="string" and f.texture:find("ProfileEffectGlow.tga",1,true) then accents[#accents+1]=f end
end
assert(#accents==3 and accents[1].alpha==0 and not accents[1]:IsShown())
local function Accent(alpha,r,g,b)
    assert(math.abs(accents[1].alpha-alpha)<.001)
    if alpha>0 then
        local c=accents[1].vertex
        assert(accents[1]:IsShown() and c and c[1]==r and c[2]==g and c[3]==b)
    else assert(not accents[1]:IsShown()) end
end
local top=root.point[5]
Select(nil);assert(ranked:IsVisible() and VisibleText("Select a player to duel"))
assert(root:GetHeight()==288,"idle resize is debounced")
Select("second");FlushTimers();assert(root:GetHeight()==288 and ranked:IsVisible())
Select("NPC");FlushTimers();assert(root:GetHeight()==158 and root.point[5]==top and not root:GetScript("OnUpdate"))
Select("player");assert(root:GetHeight()==158)
Select("rival");assert(root:GetHeight()==288 and ranked:IsVisible())
local rival=ID("target")
assert(watchedOpponent==rival.guid,"idle selected opponent watched")
H.UpdateGain({totalXP=125})
assert(not H.gain:IsShown())
H.UpdateGain({totalXP=275})
assert(H.gain.text=="+150 XP" and not H.gain:IsShown())
H.UpdateGain({totalXP=275});assert(not H.gain:IsShown())
do
    prefs.reduceMotion=true
    H.UpdateGain({totalXP=400})
    local prior=H.gainTimer
    assert(prior and prior.delay==1.8 and H.gain:IsShown() and H.gain.text=="+125 XP")
    H.UpdateGain({totalXP=450});prior.fn()
    assert(prior.cancelled and H.gain:IsShown() and H.gain.text=="+50 XP")
    H.gainTimer.fn();assert(not H.gain:IsShown() and not H.gainTimer)
    prefs.reduceMotion=false
end
Publish({state="requested",challenge={direction="outgoing",kind="unclassified",requestConfirmed=true}})
assert(VisibleText("rival") and H.nativeView.unit.guid==rival.guid and not watchedOpponent)
Select("bystander");assert(VisibleText("rival") and not VisibleText("bystander"))
Publish({state="idle"});Select("rival");assert(not H.nativeView)
Publish({state="requested",challenge={direction="outgoing",opponent=rival,requestConfirmed=true}})
assert(root:GetHeight()==244 and VisibleText("Challenge pending") and VisibleText("Cancel Request") and not ranked:IsVisible() and watchedOpponent==nil)
Select("bystander");assert(VisibleText("rival") and not VisibleText("bystander"))
Publish({state="idle"});assert(root:GetHeight()==288 and watchedOpponent==ID("target").guid)
Publish({state="requested",challenge={direction="incoming",opponent=rival}})
assert(root:GetHeight()==212 and not VisibleText("Cancel Request") and VisibleText("rival") and watchedOpponent==nil)
Accent(.38,1,.73,.32)
prefs.reduceMotion=true;H.RefreshReactiveAccent();Accent(.38,1,.73,.32)
prefs.reduceMotion=false
now=110
Publish({state="accepted",active={id=1,opponent=rival,acceptedAt=110,countdown=3},trace={{cycle=1,reason="countdown_observed",time=110}}})
assert(root:GetHeight()==256 and VisibleText("3") and VisibleText("rival") and not VisibleText("Damage Done") and watchedOpponent==nil)
Accent(.27,1,.75,.39)
now=115;root:GetScript("OnUpdate")(root,.3);assert(VisibleText("00:02"))
do
    local original,calls=ForfeitDuel,0
    ForfeitDuel=function()calls=calls+1 end
    H.Refresh()
    for _,f in ipairs(frames) do
        if f.text=="Forfeit" and f:IsVisible() then
            assert(f.parent.usable)
            f.parent.scripts.OnClick()
        end
    end
    assert(calls==1 and VisibleText("rival") and not VisibleText("Defeat"),"wait for the native result")
    ForfeitDuel=original
    H.Refresh()
end
Accent(.17,.95,.58,.23)
H.Fold(true);Select(nil);assert(root:GetHeight()==42 and not root:GetScript("OnUpdate"))
Accent(0)
now=117;H.Fold(false);assert(root:GetHeight()==256 and VisibleText("00:04") and VisibleText("rival"))
local rematchQueries=0
ns.Showdown={GetRematchState=function()rematchQueries=rematchQueries+1 end}
now=120;Publish({state="idle",last={id=1,outcome="won",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,reason="matching_result_and_finish",endedAt=120}})
assert(root:GetHeight()==160 and VisibleText("Victory") and VisibleText("00:07") and VisibleText("Rating not confirmed") and watchedOpponent==nil)
Accent(.40,1,.79,.34)
assert(rematchQueries==0,"rematch controls hidden while result timer frozen")
ns.CompetitiveLifecycle.GetResultRating=function(cycle)if cycle==1 then return "confirmed",100,1100 end end
H.Refresh();assert(VisibleText("+100 Rating") and rematchQueries==0)
Select("newtarget");assert(root:GetHeight()==160 and VisibleText("Victory"))
-- Simulate the real banner owner extending its reading hold for late totals.
local oldResult=ns.DuelResult
local heldCycle,held=1,true
ns.DuelResult={GetWidgetResultHold=function(cycle)if cycle==heldCycle then return held end end}
now=127;root:GetScript("OnUpdate")(root,.3)
assert(root:GetHeight()==160 and VisibleText("Victory") and VisibleText("00:07"))
now=130;root:GetScript("OnUpdate")(root,.3)
assert(root:GetHeight()==160 and VisibleText("00:07"))
held=false;now=131;root:GetScript("OnUpdate")(root,.3)
assert(root:GetHeight()==288 and VisibleText("newtarget") and watchedOpponent==ID("target").guid)
assert(rematchQueries>0,"rematch controls evaluated after result hold ends")
ns.Showdown=nil
ns.CompetitiveLifecycle.GetResultRating=nil
ns.DuelResult=oldResult
Accent(0)
now=132;Publish({state="accepted",active={id=2,opponent=rival,acceptedAt=132,countdown=3},trace={{cycle=2,reason="countdown_observed",time=132}}})
now=140;Publish({state="idle",last={id=2,outcome="lost",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,reason="matching_result_and_finish",endedAt=140}})
Accent(.32,.94,.18,.12)
now=147;root:GetScript("OnUpdate")(root,.3);Accent(0)
now=148;Publish({state="accepted",active={id=3,opponent=rival,acceptedAt=148}})
now=150;Publish({state="idle",last={id=3,outcome="won",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=true,reason="matching_result_and_finish",endedAt=150}})
Accent(0)
now=157;root:GetScript("OnUpdate")(root,.3);Accent(0)
Select(nil);H.Fold(true);FlushTimers();assert(root:GetHeight()==42 and watchedOpponent==nil)
H.Fold(false);assert(root:GetHeight()==158)
Select("target");assert(root:GetHeight()==288 and root.point[5]==top and #frames==frameCount)
print("Adaptive HUD mock: PASS (idle/invalid/selected/pending/incoming/active/result, debounce, target lock, timer, fold, anchor, no new frames)")

do
    local oldTop=root.point[5]
    local oldBottom=oldTop-root:GetHeight()
    prefs.duelHUDGrowUp=true;H.ApplyGrowthDirection()
    assert(root.point[1]=="BOTTOM" and math.abs(root.point[5]-oldBottom)<.001 and positionFormat=="BOTTOM")
    assert(arrow.art.texture=="FoldDown.png")
    Select(nil);FlushTimers();assert(root:GetHeight()==158 and root.point[5]==oldBottom)
    Select("target");assert(root:GetHeight()==288 and root.point[5]==oldBottom)
    H.Fold(true);assert(prefs.duelHUDFolded and root:GetHeight()==42 and root.point[5]==oldBottom)
    assert(arrow.art.texture=="FoldUp.png")
    H.Fold(false);assert(not prefs.duelHUDFolded and root:GetHeight()==288 and root.point[5]==oldBottom)
    header.scripts.OnDragStart();root.point[4]=720;root.point[5]=290;header.scripts.OnDragStop()
    assert(positionFormat=="BOTTOM" and math.abs(py-290/900)<.001 and root.point[1]=="BOTTOM")
    assert(math.abs(root.point[5]-290)<.001)
    local upTop=root.point[5]+root:GetHeight()
    prefs.duelHUDGrowUp=false;H.ApplyGrowthDirection()
    assert(root.point[1]=="TOP" and positionFormat=="TOP" and math.abs(root.point[5]-upTop)<.001)
    assert(arrow.art.texture=="FoldUp.png" and #frames==frameCount)
    prefs.duelHUDGrowUp=true;H.ApplyGrowthDirection()
    H.Fold(true);prefs.duelHUDEnabled=false;H.Refresh()
    assert(not root:IsShown() and prefs.duelHUDFolded)
    local x,y,anchor=px,py,positionFormat
    prefs.duelHUDEnabled=true;H.Refresh()
    assert(H.IsFolded() and root:GetHeight()==42 and root.point[1]=="BOTTOM")
    assert(px==x and py==y and positionFormat==anchor)
    H.Fold(false);prefs.duelHUDGrowUp=false;H.ApplyGrowthDirection()
    print("Widget direction and fold persistence: PASS (saved intent, fixed edge, re-pin, drag, visibility, glyphs)")
end

-- Presentation and click recheck use the detector availability contract, not a second range owner.
local challengeButton
for _,f in ipairs(frames) do if f.text=="Challenge Unranked" and f:IsVisible() then challengeButton=f.parent;break end end
assert(challengeButton and challengeButton.usable and VisibleText("Ready to challenge"))
for _,fixture in ipairs({{false,"Player is in combat","target_combat"},
    {nil,"Player combat status unavailable","target_combat_unknown"},
    {false,"Move closer to target","range"},{nil,"Duel range unavailable","range"}}) do
    challengeAvailable,challengeReason,challengeCode=fixture[1],fixture[2],fixture[3]
    root:GetScript("OnUpdate")(root,.3)
    assert(not challengeButton.usable and VisibleText(challengeReason),"blocked challenge presentation")
    challengeButton.scripts.OnClick()
    assert(not challengeButton.usable and VisibleText(challengeReason),"blocked challenge click")
end
challengeAvailable,challengeReason,challengeCode=true,nil,nil
root:GetScript("OnUpdate")(root,.3)
assert(challengeButton.usable and VisibleText("Ready to challenge") and #frames==frameCount)
print("HUD challenge availability mock: PASS (combat, unknown state, range, blocked clicks and recovery)")
local function Recognition(t,color)
    for _,f in ipairs(frames) do
        if f.text==t and f:IsVisible() then
            assert(f.textColor and math.abs(f.textColor[1]-color[1])<.001 and math.abs(f.textColor[2]-color[2])<.001 and math.abs(f.textColor[3]-color[3])<.001,t)
            return true
        end
    end
    error("Missing recognition label: "..t)
end
local green,amber,grey,red={.46,.85,.44},{.96,.71,.25},{.62,.64,.68},{1,.43,.38}
local function Reply(status,reason,who,offer,rank,rating)
    discovery={state=status,reason=reason,opponent=who,rankOffer=offer,displayRank=rank,displayRating=rating};discoveryListener()
end
local peer=ID("target")
local before=probes
assert(Recognition("Opponent not checked",grey))
Reply("checking","request_sent",peer);assert(Recognition("Checking opponent...",amber))
Reply("unknown","no_reply",peer);assert(Recognition("Addon not detected (no reply)",grey))
Reply("unknown","confirmation_expired",peer);assert(Recognition("Addon confirmation expired",grey))
Reply("unknown","restricted",peer);assert(Recognition("Addon check unavailable",grey))
Reply("incompatible","protocol_or_client_mismatch",peer);assert(Recognition("Incompatible addon version",red))
Reply("compatible","matching_reply",peer);assert(Recognition("Addon detected - Ranked testing disabled",amber))
rankReason="Ranked compatibility not confirmed"
Reply("compatible","matching_reply",peer);assert(Recognition("Addon detected - Ranked unconfirmed",amber))
Reply("compatible","matching_reply",peer,"R|1000|"..string.rep("a",64));assert(Recognition("Incompatible ranked rules",red))
local practiceButton
for _,f in ipairs(frames)do
    if f.text=="Unranked" and f.parent.scripts.OnClick and f.parent.w==130 then practiceButton=f.parent;break end
end
local rankButton=ranked.parent
do
    local previous=levelView
    levelView={level=2,levelXP=350,nextLevelXP=1500,meetsUnlockLevel=false}
    H.InvalidateRank()
    assert(VisibleText("Duel Level 2") and VisibleText("350 / 1,500 XP"))
    assert(VisibleText("Ranked unlocks at Duel Level 3") and rankButton.lock:IsVisible())
    assert(not rankButton.usable and practiceButton.selected and VisibleText("Challenge Unranked"))
    discovery.duelLevel=42;discoveryListener()
    assert(VisibleText("Lv. 42"))
    prefs.duelHUDLevels=false;H.Refresh()
    assert(not VisibleText("Lv. 42") and not VisibleText("Duel Level 2") and not VisibleText("350 / 1,500 XP"))
    assert(VisibleText("Ranked unlocks at Duel Level 3") and rankButton.lock:IsVisible())
    prefs.duelHUDLevels=true;H.Refresh()
    assert(VisibleText("Lv. 42") and VisibleText("Duel Level 2"))
    Reply("unknown","no_reply",peer)
    assert(not VisibleText("Lv. 42"))
    local old=prefs.practiceDuels
    rankButton.scripts.OnClick()
    assert(prefs.practiceDuels==old)
    Select(nil);FlushTimers()
    assert(root:GetHeight()==174 and VisibleText("Duel Level 2") and rankButton.lock:IsVisible())
    assert(VisibleText("Select a player to duel") and not VisibleText("Challenge Unranked"))
    levelView=nil;H.InvalidateRank()
    assert(VisibleText("Duel Level unavailable") and not VisibleText("350 / 1,500 XP"))
    levelView=previous;H.InvalidateRank();Select("target");FlushTimers()
    assert(not rankButton.lock:IsVisible() and VisibleText("Duel Level 3"))
    before=probes
end
assert(practiceButton and not rankButton.usable and not rankButton.selected and practiceButton.selected and not prefs.practiceDuels,
    "unconfirmed peer temporarily disables Ranked and preserves preference")
rankReason="Opponent needs Duel Level 3"
Reply("compatible","matching_reply",peer,"L|1000|"..string.rep("a",64))
assert(not rankButton.usable and rankButton.lock:IsVisible() and not rankButton.selected)
assert(practiceButton.usable and practiceButton.selected and VisibleText("Challenge Unranked"))
assert(VisibleText("Opponent needs Duel Level 3") and not prefs.practiceDuels)
practiceButton.scripts.OnClick();H.Refresh();rankButton.scripts.OnClick()
assert(prefs.practiceDuels==true,"Unranked stays clickable with a locked opponent")
prefs.practiceDuels=false
rankReason="Opponent prefers Unranked";rankSelectable=true;rankAvailable=true
Reply("compatible","preference_updated",peer,"U|1000|"..string.rep("a",64))
assert(Recognition("You chose Ranked. They prefer Unranked.",amber))
assert(rankButton.selected and rankButton.usable and VisibleText("Challenge Ranked"))
practiceButton.scripts.OnClick();H.Refresh()
assert(prefs.practiceDuels==true and practiceButton.selected and not rankButton.selected)
rankAvailable=true;rankReason="Ranked available"
Reply("compatible","preference_updated",peer,"R|1000|"..string.rep("a",64))
assert(prefs.practiceDuels==true and practiceButton.selected and VisibleText("Challenge Unranked"),
    "remote ranked preference cannot change our unranked selection")
assert(Recognition("You chose Unranked. They prefer Ranked.",green))
rankAvailable=true;rankReason="Opponent prefers Unranked";rankSelectable=true
Reply("compatible","preference_updated",peer,"U|1000|"..string.rep("a",64))
rankButton.scripts.OnClick();H.Refresh()
assert(prefs.practiceDuels==false and rankButton.selected and not practiceButton.selected
    and VisibleText("Challenge Ranked"),"local ranked challenge remains ranked while opponent prefers unranked")
-- The displayed ranked action stays ranked across compatible preferences.
-- An already displayed Ranked action cannot launch after eligibility is lost.
rankAvailable=true;rankReason="Ranked available"
allowedLaunch=true;challengeButton.scripts.OnClick();allowedLaunch=false
assert(#launches==1 and launches[1]=="ranked")
now=now+6
Reply("compatible","preference_updated",peer,"R|1000|"..string.rep("a",64))
assert(Recognition("Ranked available",green) and rankButton.selected and VisibleText("Challenge Ranked"))
rankAvailable=false;rankReason="Ranked compatibility not confirmed"
challengeButton.scripts.OnClick()
assert(#launches==1 and VisibleText("Challenge Unranked"),"stale ranked action must not launch")
rankAvailable=true;rankReason="Ranked available"
Reply("compatible","preference_updated",peer,"R|1000|"..string.rep("a",64))
allowedLaunch=true;challengeButton.scripts.OnClick();allowedLaunch=false
assert(#launches==2 and launches[2]=="ranked")
-- Local gates do not change the stored preference or the mode highlight.
rankAvailable=false;rankSelectable=false;rankReason="Ranked testing disabled";H.Refresh()
practiceButton.scripts.OnClick();H.Refresh();rankButton.scripts.OnClick();H.Refresh()
assert(prefs.practiceDuels==true and not rankButton.selected and not rankButton.usable
    and VisibleText("Challenge Unranked"))
print("Independent duel preferences: PASS (remote changes, local selection, explicit fallback, stale launch guards)")
rankAvailable=true;rankSelectable=true;rankReason="Ranked available";H.Refresh()
Reply("compatible","matching_reply",peer,nil,{name="Unranked",label="Unranked",provisional=true})
assert(VisibleText("Unranked"),"confirmed peer unranked")
Reply("compatible","matching_reply",peer,nil,{name="Contender",label="Contender II",division=2,provisional=false},1600)
assert(VisibleText("Contender II") and VisibleText("1600"),"peer rank and rating")
prefs.practiceDuels=true;H.Refresh();assert(Recognition("Ranked available - Unranked selected",green))
prefs.practiceDuels=false
assert(probes==before and root:GetHeight()==288 and #frames==frameCount,"status paint must not probe, resize or create frames")
rankAvailable=false;rankReason="Checking opponent";rankSelectable=false
Select("different");assert(Recognition("Opponent not checked",grey))
Reply("compatible","matching_reply",peer);assert(Recognition("Opponent not checked",grey))
Select(nil);FlushTimers();assert(not VisibleText("Opponent not checked") and root:GetHeight()==158)
rankReason="Ranked testing disabled";Select("target");assert(Recognition("Addon detected - Ranked testing disabled",amber))
Reply("compatible","matching_reply",peer)
Publish({state="challenge",challenge={direction="incoming",opponent=peer}})
assert(not VisibleText("Addon detected - Ranked testing disabled") and VisibleText("Waiting for Blizzard countdown"))
prefs.practiceDuels=true
StaticPopup_FindVisible=function(key)if key=="DUEL_REQUESTED" then return UIParent end end
Publish({state="challenge",challenge={kind="standard",direction="incoming",time=now,opponent=peer}})
assert(H.requestBadge:IsShown() and VisibleText("Checking opponent...") and not VisibleText("Incoming Unranked Duel"))
assert(H.InviteFallback({time=now-9},{state="unranked"})=="Incoming Unranked Duel")
assert(H.InviteFallback({time=now},{peerState="settling"})=="Previous result pending")
ns.CompetitiveLifecycle.GetChallengeMode=function()return "Ranked"end
ns.CompetitiveLifecycle.GetSnapshot=function()return {peerState="challenge"}end
H.Refresh()
assert(VisibleText("Waiting for Ranked") and not VisibleText("Ranked ready"))
ns.CompetitiveLifecycle.GetChallengeMode=function()return "Ranked"end
ns.CompetitiveLifecycle.GetSnapshot=function()return {peerState="ready",requestedMode="Ranked"}end
H.Refresh()
assert(H.requestBadge:IsShown() and VisibleText("Ranked ready"))
prefs.showDuelInvite=false;H.Refresh();assert(not H.requestBadge:IsShown())
prefs.showDuelInvite=true;H.Refresh();assert(H.requestBadge:IsShown())
assert(VisibleText("Incoming Ranked Duel") and prefs.practiceDuels==true,"incoming ranked request ignores preference")
ns.CompetitiveLifecycle.GetChallengeMode=function()return "Unranked"end
H.Refresh();assert(VisibleText("Incoming Unranked Duel"))
prefs.practiceDuels=false
StaticPopup_FindVisible=nil
ns.CompetitiveLifecycle.GetChallengeMode=nil
ns.CompetitiveLifecycle.GetSnapshot=function()return {}end
Publish({state="idle"})
assert(not H.requestBadge:IsShown())
assert(root:GetHeight()==288 and #frames==frameCount)
print("Opponent recognition mock: PASS (exact peer, no reply, expiry, local gates, incompatibility, advisory preference, incoming mode, no extra probes or frames)")
prefs.duelHUDAdaptive=false;H.Refresh();Select(nil);FlushTimers()
assert(root:GetHeight()==288 and ranked:IsVisible() and VisibleText("Select a player to duel"))
H.Fold(true);assert(root:GetHeight()==42);H.Fold(false);assert(root:GetHeight()==288)
prefs.duelHUDAdaptive=true;H.Refresh();FlushTimers();assert(root:GetHeight()==158)
prefs.duelHUDOpacity=.4;H.ApplyOpacity();assert(root.alpha==.4)
root.scripts.OnEnter(root);assert(root.alpha==1)
root.scripts.OnLeave(root);assert(root.alpha==.4)
Select("target")
local opponent=ID("target")
Publish({state="challenge",challenge={direction="incoming",opponent=opponent}})
assert(root.alpha==1)
Publish({state="idle"});assert(root.alpha==.4)
prefs.duelHUDOpacity=1;H.ApplyOpacity();assert(root.alpha==1)
assert(root:GetHeight()==288 and #frames==frameCount)
print("HUD customization mock: PASS (fixed/adaptive layout, manual fold, idle opacity, hover, engaged opacity, same frames)")
prefs.duelHUDSessionStats=true;H.Refresh()
assert(root:GetHeight()==392 and VisibleText("CURRENT SESSION") and VisibleText("Session data unavailable"))
Select(nil);FlushTimers();assert(root:GetHeight()==262 and VisibleText("CURRENT SESSION"))
assert(H.ToggleSessionPreview==nil and not VisibleText("SESSION PREVIEW - SIMULATED"))
Select("target");assert(root:GetHeight()==392 and VisibleText("CURRENT SESSION"))
Publish({state="challenge",challenge={direction="incoming",opponent=ID("target")}})
assert(root:GetHeight()==212 and not VisibleText("SESSION PREVIEW - SIMULATED") and not VisibleText("CURRENT SESSION"))
Publish({state="idle"});assert(root:GetHeight()==392 and VisibleText("CURRENT SESSION"))
prefs.duelHUDSessionStats=false;H.Refresh()
assert(root:GetHeight()==288 and not VisibleText("CURRENT SESSION") and #frames==frameCount)
print("Session HUD mock: PASS (opt-in, resize, no simulation, pending cancellation, no added frames during play)")
-- Rapid target changes keep at most one retry and cancel it on fold/hide.
probeCooldown=true
for i=1,25 do Select("peer"..i) end
local liveRetries=0
for _,timer in ipairs(pendingTimers) do if not timer.cancelled and timer.delay==3.1 then liveRetries=liveRetries+1 end end
assert(liveRetries==1 and H.GetDiagnosticResources().timers==2)
local beforeRetry=probes
H.Fold(true);FlushTimers();assert(probes==beforeRetry and H.GetDiagnosticResources().timers==0)
probeCooldown=false;H.Fold(false)
root.scripts.OnEvent(root,"PLAYER_REGEN_DISABLED")
assert(not VisibleText("SESSION PREVIEW - SIMULATED"))
H.TogglePreview();assert(VisibleText("SOLO PREVIEW - SIMULATED"))
Publish({state="challenge",challenge={direction="incoming",opponent=ID("target")}})
assert(not VisibleText("SOLO PREVIEW - SIMULATED") and VisibleText("Challenge pending"))
Publish({state="accepted",active={id=2,opponent=ID("target"),acceptedAt=now}})
Publish({state="idle",last={id=2,outcome="won",outcomeObserved=true,endedAt=now+1}})
assert(VisibleText("Result unknown") and not VisibleText("Victory"))
now=now+8;root:GetScript("OnUpdate")(root,.3)
assert(root:GetHeight()==288 and #frames==frameCount)
print("HUD lifecycle regression: PASS (bounded retry, fold cleanup, combat preview exit, incoming challenge, incomplete result)")

local function HealthText(t)
    for _,f in ipairs(frames) do
        if f.text==t and f:IsVisible() then assert(not fitted[f],"health text must not have measurement hook");return true end
    end
end
local barCount=0
for _,f in ipairs(frames) do
    if f.barTexture and f.barTexture:find("DuelHUDHealthFill.png",1,true) then barCount=barCount+1 end
end
assert(barCount==2)
local hp,max=73,100
UnitHealth=function()return hp end;UnitHealthMax=function()return max end
root.scripts.OnEvent(root,"UNIT_HEALTH","player")
assert(HealthText("73%"))
hp=0;root.scripts.OnEvent(root,"UNIT_HEALTH","player");assert(HealthText("0%"))
hp=100;root.scripts.OnEvent(root,"UNIT_HEALTH","player");assert(HealthText("100%"))
-- Mock protected values that cannot be treated as numbers in Lua.
local secretHealth,secretMax,secretPct={},{},{}
issecretvalue=function(v)return v==secretHealth or v==secretMax or v==secretPct end
hp,max=secretHealth,secretMax
CurveConstants={ScaleTo100={}}
UnitHealthPercent=function(unit,predicted,curve)
    assert(unit=="player" and predicted==false and curve==CurveConstants.ScaleTo100)
    return 62
end
root.scripts.OnEvent(root,"UNIT_HEALTH","player");assert(HealthText("62%"))
function methods:SetFormattedText(format,v)
    assert(format=="%.0f%%" and v==secretPct)
    self.text="48%"
end
UnitHealthPercent=function()return secretPct end
root.scripts.OnEvent(root,"UNIT_HEALTH","player");assert(HealthText("48%"))
UnitHealthPercent=function()error("restricted percent unavailable")end
root.scripts.OnEvent(root,"UNIT_HEALTH","player");assert(not HealthText("48%"))
for _,f in ipairs(frames) do
    if f.barTexture and f.value==secretHealth then assert(f:IsShown() and f.high==secretMax) end
end
max=0;hp=0;root.scripts.OnEvent(root,"UNIT_HEALTH","player")
assert(HealthText("Unavailable"))
print("Duel HUD health mock: PASS (two native pill bars, readable percent, protected display, refusal and empty state)")
-- Actual visibility controller remains subscribed when the ordinary HUD
-- sleeps. Instance state is session-only; preferences and geometry survive.
local visibilityDriver
for _,f in ipairs(frames)do if f.events.PLAYER_ENTERING_WORLD and f.events.ZONE_CHANGED_NEW_AREA then visibilityDriver=f end end
assert(visibilityDriver and visibilityDriver~=root)
local inside,kind,id=false,"none",0
local unknown=false
IsInInstance=function()
    if unknown then error("instance data temporarily unavailable") end
    return inside,kind
end
GetInstanceInfo=function()return "Test",kind,1,"Normal",5,0,false,id end
prefs.duelHUDEnabled=true;prefs.duelHUDHideInstances=true;prefs.duelHUDInstanceNotice=true
for _,k in ipairs({"Dungeon","Raid","Battleground","Arena"})do prefs["duelHUDHide"..k]=true end
local notices,clears,boundaryStops=0,0,0
local lastKind
ns.Notifications.ShowInstanceNotice=function(k)notices=notices+1;lastKind=k;return true end
ns.Notifications.HideInstanceNotice=function()clears=clears+1 end
ns.DuelBoundary={StopForInstance=function()boundaryStops=boundaryStops+1 end}
local function Zone(i,k,v,event)
    inside,kind,id=i,k,v
    visibilityDriver.scripts.OnEvent(visibilityDriver,event or "PLAYER_ENTERING_WORLD")
end
H.Fold(true);local oldX,oldY,oldScale=px,py,root:GetScale()
Zone(true,"party",100)
assert(H.IsInstanceHidden() and not root:IsShown() and subscribers==0 and not root:GetScript("OnUpdate"))
assert(prefs.duelHUDEnabled==true and notices==1 and lastKind=="party" and boundaryStops==1)
Zone(true,"party",100,"ZONE_CHANGED_NEW_AREA");H.Refresh()
assert(notices==1 and boundaryStops==1)
unknown=true;H.Refresh();assert(H.IsInstanceHidden() and not root:IsShown() and notices==1);unknown=false
Zone(false,"none",0)
assert(not H.IsInstanceHidden() and root:IsShown() and H.IsFolded() and root:GetHeight()==42 and subscribers==2)
assert(px==oldX and py==oldY and root:GetScale()==oldScale)
Zone(true,"party",100);assert(notices==2 and boundaryStops==2)
Zone(true,"party",101);assert(notices==3)
prefs.duelHUDEnabled=false;H.Refresh()
Zone(false,"none",0);assert(not root:IsShown() and prefs.duelHUDEnabled==false)
Zone(true,"raid",102);assert(notices==3)
Zone(false,"none",0);prefs.duelHUDEnabled=true;H.Refresh();H.Fold(false)
prefs.duelHUDHideArena=false
Zone(true,"arena",103);assert(root:IsShown() and not H.IsInstanceHidden())
prefs.duelHUDHideArena=true;H.Refresh();assert(not root:IsShown() and notices==4 and lastKind=="arena")
prefs.duelHUDHideInstances=false;H.Refresh();assert(root:IsShown() and not H.IsInstanceHidden())
prefs.duelHUDHideInstances=true;prefs.duelHUDInstanceNotice=false;H.Refresh()
assert(not root:IsShown() and notices==4)
Zone(false,"none",0);prefs.duelHUDInstanceNotice=true
Zone(true,"pvp",104);assert(not root:IsShown() and notices==5 and lastKind=="pvp")
Zone(false,"none",0);Zone(true,"scenario",105);assert(root:IsShown() and not H.IsInstanceHidden())
-- Dedicated tournament projection is not suppressed by this regular policy.
local tournamentFrame=Frame(UIParent)
tournamentFrame:Hide()
local projected=true
ns.TournamentHUD.Project=function()if projected then return {scope="SIMULATED",key="test"} end end
ns.TournamentHUD.Frame=function()return tournamentFrame end
ns.TournamentHUD.Show=function()tournamentFrame:Show();return tournamentFrame end
ns.TournamentHUD.Hide=function()tournamentFrame:Hide()end
snap={state="idle"}
Zone(true,"raid",106)
assert(H.IsInstanceHidden() and H.IsTournamentHUDActive() and tournamentFrame:IsShown() and not root:IsShown() and notices==5)
projected=false;H.Refresh()
assert(not H.IsTournamentHUDActive() and not tournamentFrame:IsShown() and not root:IsShown() and notices==6)
Zone(false,"none",0);assert(root:IsShown() and not H.IsInstanceHidden() and subscribers==2)
assert(not visibilityDriver:GetScript("OnUpdate") and clears>0)
print("Duel HUD instance visibility mock: PASS (four types, deduplication, separate visits, unknown state, fold/geometry, saved intent, tournament exemption, cleanup)")

-- Full-controller C30 transition regression (native frames are still mocked).
do
    local savedCombat=InCombatLockdown
    local fighting=false
    InCombatLockdown=function()return fighting end
    prefs.duelHUDHideCombat=true;prefs.duelHUDAutoExpand=true
    H.Fold(true)
    local function Edge(event)visibilityDriver.scripts.OnEvent(visibilityDriver,event);FlushTimers()end
    fighting=true;Edge("PLAYER_REGEN_DISABLED")
    assert(not root:IsShown() and H.IsTemporarilyHidden() and subscribers==1 and not root:GetScript("OnUpdate"))
    assert(prefs.duelHUDFolded and prefs.duelHUDEnabled)
    local opponent=ID("target") or rival
    local request={state="requested",challenge={direction="incoming",opponent=opponent}}
    Publish(request);FlushTimers()
    assert(root:IsShown() and not H.IsFolded() and prefs.duelHUDFolded and subscribers==2)
    Publish({state="idle"});FlushTimers()
    assert(not root:IsShown() and H.IsTemporarilyHidden() and subscribers==1)
    fighting=false;Edge("PLAYER_REGEN_ENABLED")
    assert(root:IsShown() and H.IsFolded() and subscribers==2 and not H.IsTemporarilyHidden())
    Publish(request);assert(not H.IsFolded())
    H.Fold(true);Publish(request);assert(H.IsFolded() and prefs.duelHUDFolded)
    Publish({state="idle"});Publish(request);assert(not H.IsFolded())
    prefs.duelHUDAutoExpand=false;H.Refresh();assert(H.IsFolded())
    Publish({state="idle"});H.Fold(false)
    fighting=true;Edge("PLAYER_REGEN_DISABLED")
    prefs.duelHUDEnabled=false;H.Refresh()
    assert(not root:IsShown() and not H.IsTemporarilyHidden() and subscribers==0)
    fighting=false;Edge("PLAYER_ALIVE");assert(not root:IsShown())
    prefs.duelHUDEnabled=true;H.Refresh();assert(root:IsShown())
    local spectating=false
    ns.SpectatorBroadcast={IsLive=function()return spectating end}
    prefs.duelHUDHideSpectator=true;spectating=true;Edge("COMMENTATOR_ENTER_WORLD")
    assert(not root:IsShown() and H.IsTemporarilyHidden() and subscribers==0)
    spectating=false;Edge("COMMENTATOR_PLAYER_UPDATE")
    assert(root:IsShown() and not H.IsTemporarilyHidden() and subscribers==2)
    prefs.duelHUDHideSpectator=false;prefs.duelHUDHideCombat=false;prefs.duelHUDAutoExpand=false
    ns.SpectatorBroadcast=nil;InCombatLockdown=savedCombat
    H.Refresh()
    print("C30 full HUD transitions: PASS (combat wake, automatic/manual fold, preference disable, native spectator)")
end


-- Execute the actual shared Style helper through its public font registration.
-- A secret-like object would throw on comparison, matching the reported fault.
local sf={}
local widthSecret=setmetatable({}, {__lt=function()error("secret comparison")end,__le=function()error("secret comparison")end})
issecretvalue=function(v)return v==widthSecret end
local onSetText,fitHooks=nil,0
hooksecurefunc=function(label,key,fn)if key=="SetText" then onSetText=fn;fitHooks=fitHooks+1 end end
local measured=widthSecret
local fontSize
local label={}
function label:SetFont(_,size)fontSize=size;return true end
function label:GetFont()return "mock",fontSize,"" end
function label:SetText()if onSetText then onSetText()end end
function label:GetUnboundedStringWidth()if measured=="refuse" then error("measurement refused")end;return measured end
function label:SetTextColor()end
function label:SetJustifyH()end
function label:SetJustifyV()end
local parent={CreateFontString=function()return label end}
local sty={Settings={Get=function()return 1 end}}
assert(loadfile("addon/DuelsReimagined/UI/Style.lua"))("DuelsReimagined",sty)
-- Identical skin group/alpha contract with no invisible native slices.
local skinParent=Frame(nil)
local nativeBefore=#frames
local skin=sty.Style.Skin(skinParent,sty.Style.color.body,{shine=0,shade=0,rim=0})
assert(#frames-nativeBefore==9 and #skin.groups==4)
skin:SetAlpha(.4);assert(skin:GetAlpha()==.4 and skin.groups[1]:GetAlpha()==.4)
assert(skin.groups[2]:GetAlpha()==0 and skin.groups[3]:GetAlpha()==0 and skin.groups[4]:GetAlpha()==0)
nativeBefore=#frames
local normal=sty.Style.Skin(skinParent,sty.Style.color.body,{})
assert(#frames-nativeBefore==36)
normal:SetAlpha(.5);assert(math.abs(normal.groups[2]:GetAlpha()-.2)<.0001)
nativeBefore=#frames
local smooth=sty.Style.Skin(skinParent,sty.Style.color.body,{smooth=true})
assert(#frames-nativeBefore==20 and smooth.groups[2]:GetAlpha()==0 and smooth.groups[3]:GetAlpha()==0)
print("Shared skin resource regression: PASS (invisible masks omitted, live layer alpha retained)")

-- Late-created profile / deferred tab labels inherit the active theme.
-- Use an isolated Style namespace to avoid altering the rest of the harness.
do
    local config={fontScale=1.2,fontOutline="outline"}
    local deferred={Settings={Get=function(key)return config[key] end}}
    assert(loadfile("addon/DuelsReimagined/UI/Style.lua"))("DuelsReimagined",deferred)
    local function Font()
        local fs={}
        function fs:SetFont(path,size,flags)self.face,self.size,self.flags=path,size,flags;return true end
        function fs:GetFont()return self.face,self.size,self.flags end
        function fs:SetTextColor()end
        function fs:SetJustifyH()end
        function fs:SetJustifyV()end
        function fs:SetText()end
        return fs
    end
    local host={CreateFontString=function()return Font() end}
    local early=deferred.Style.Text(host,"Earlier",15)
    deferred.Style.ApplyTheme("MockEllesmereFont.ttf")
    local late=deferred.Style.Text(host,"Profile",20,nil,nil,"display")
    local ordinary=deferred.Style.Text(host,"Overview",12)
    assert(early.face=="MockEllesmereFont.ttf" and early.size==18)
    assert(late.face==early.face and late.size==24 and late.flags=="OUTLINE")
    assert(ordinary.face==early.face and math.abs(ordinary.size-14.4)<.0001)
    local bound=Font();deferred.Style.BindFont(bound,10,nil)
    assert(bound.face==early.face and bound.size==12)
    deferred.Style.ApplyTheme("AnotherFont.ttf")
    assert(early.face=="AnotherFont.ttf" and late.face==early.face and ordinary.face==early.face and bound.face==early.face)
    deferred.Style.ApplyTheme(nil)
    local expected=STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    assert(early.face==expected and late.face==expected and ordinary.face==expected and bound.face==expected,
        "display, ordinary and bound labels share the client default when no override is selected")
    assert(late.size==24 and ordinary.size==12*config.fontScale and bound.flags=="OUTLINE",
        "unified family retains size and outline policy")
    print("Deferred shared font registration: PASS (late profile, native labels, bound font, live theme switch, default)")
end


do
    local panel=Frame(nil);panel:SetSize(500,180)
    local n=#frames
    local depth=sty.Style.Skin(panel,sty.Style.color.body,{shine=.1,shade=.1,rim=.65})
    assert(#frames-n==36,"depth must not allocate extra masks")
    assert(math.abs(depth.groups[2]:GetAlpha()-.24)<.0001)
    assert(math.abs(depth.groups[3]:GetAlpha()-.24)<.0001)
    assert(math.abs(depth.groups[4]:GetAlpha()-.82)<.0001)
    local legacy=sty.Style.Skin(panel,sty.Style.color.body,{depth=false,shine=.1,shade=.1,rim=.65})
    assert(legacy.groups[2]:GetAlpha()==.1 and legacy.groups[3]:GetAlpha()==.1 and legacy.groups[4]:GetAlpha()==.65)
    n=#frames
    local scene=sty.Style.Atmosphere(panel,"activity",{top=38})
    assert(#frames-n==1 and scene.texture:IsShown())
    assert(scene.texture.texture=="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Atmosphere\\HallActivity.png")
    assert(scene.sourceAspect==4 and math.abs(scene.texture:GetAlpha()-.52)<.0001)
    scene:SetPopulated(true);assert(math.abs(scene.texture:GetAlpha()-.52*.44)<.0001)
    scene:SetPopulated(false);assert(math.abs(scene.texture:GetAlpha()-.52)<.0001)
    scene:SetShown(false);assert(not scene.texture:IsShown())
    scene:SetShown(true);assert(scene.texture:IsShown())
    panel:SetSize(0,0);panel.scripts.OnSizeChanged(panel);assert(not scene.texture:IsShown())
    panel:SetSize(300,140);panel.scripts.OnSizeChanged(panel);assert(scene.texture:IsShown())
    assert(sty.Style.Atmosphere(panel,"missing")==scene and #frames-n==1 and not scene.texture:IsShown())
    scene:SetScene("progression");assert(scene.texture:IsShown() and #frames-n==1)
    assert(scene.sourceAspect==8 and math.abs(scene.texture:GetAlpha()-.47)<.0001)
    scene:SetScene("bronze");assert(not scene.texture:IsShown(),"old profile scene must not be a fallback")
    scene:SetScene("leaderboard");assert(scene.texture:IsShown() and scene.sourceAspect==4 and #frames-n==1)
    assert(not panel:GetScript("OnUpdate"))
    print("S10 shared depth and atmospheric layer: PASS (allocation, opt-out, resize, fallback, reuse)")
    -- A milestone card keeps the illustration's subject visible on the
    -- right without taking the date/action column or allocating new art.
    local card=Frame(nil);card:SetSize(620,68)
    local create=card.CreateTexture
    function card:CreateTexture(...)
        local t=create(self,...)
        function t:SetWidth(w)self.w=w end
        function t:SetTexCoord(...)self.uv={...}end
        return t
    end
    n=#frames
    local illustration=sty.Style.Atmosphere(card,"careerFirst",{fit="right",top=4,inset=4,right=112})
    assert(#frames-n==1 and illustration.texture:IsShown())
    assert(illustration.texture:GetWidth()==240 and illustration.texture.uv[1]==0 and illustration.texture.uv[2]==1)
    card:SetSize(236,68);card.scripts.OnSizeChanged(card)
    assert(illustration.texture:GetWidth()==120 and illustration.texture.uv[1]==.5 and illustration.texture.uv[2]==1)
    for _,key in ipairs({"careerBattle","careerStreak","careerLegacy","careerRank","careerChampion"}) do
        illustration:SetScene(key);assert(illustration.texture:IsShown() and #frames-n==1)
    end
    illustration:SetScene("unrecorded");assert(not illustration.texture:IsShown())
    illustration:SetScene("careerFirst")
    card:SetSize(110,68);card.scripts.OnSizeChanged(card);assert(not illustration.texture:IsShown())
    card:SetSize(620,68);card.scripts.OnSizeChanged(card);assert(illustration.texture:IsShown())
    assert(not card:GetScript("OnUpdate"))
    print("S11 milestone art: PASS (right fit, crop, all scene keys, missing scene, narrow card, reuse)")
    local hero=Frame(nil);hero:SetSize(602,204)
    local create=hero.CreateTexture
    function hero:CreateTexture(...)
        local t=create(self,...)
        function t:SetTexCoord(...)self.uv={...}end
        function t:AddMaskTexture(m)self.mask=m end
        return t
    end
    function hero:CreateMaskTexture()return Frame(self) end
    n=#frames
    local hd=sty.Style.Atmosphere(hero,"placement",{fit="left",top=2,inset=2,integrated=true,tint=1})
    assert(#frames-n==2 and hd.texture.mask==hd.mask and hd.mask~=nil)
    assert(hd.mask.texture=="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Atmosphere\\PanelFadeMask.png")
    assert(hd.texture.texture=="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelPlacementPanel.png")
    assert(hd.sourceAspect==3 and math.abs(hd.texture:GetAlpha()-.94)<.0001)
    assert(hd.texture.uv[1]==0 and hd.texture.uv[2]<1)
    hero:SetSize(804,204);hero.scripts.OnSizeChanged(hero)
    assert(hd.texture.uv[1]==0 and hd.texture.uv[2]==1 and hd.texture.uv[3]>0)
    hd:SetScene("leaderboard");assert(math.abs(hd.texture:GetAlpha()-.52)<.0001)
    assert(#frames-n==2 and not hero:GetScript("OnUpdate"))
    print("S13 integrated scenery: PASS (single feather mask, HD scene, aspect crop, reuse, ordinary opacity)")
    local badge=Frame(nil)
    function badge:SetTexCoord(...)self.uv={...}end
    local names={"Unranked","Aspirant","Contender","Veteran","Duelist","Master","Grandmaster"}
    for i,name in ipairs(names) do
        assert(sty.Style.PaintRankArt(badge,i-1,false,150))
        assert(badge.texture:find("Media\\Artwork\\Ranks\\"..name..".png",1,true))
        assert(badge:GetWidth()==150 and badge:GetHeight()==150 and badge.uv[4]==1)
        assert(sty.Style.PaintRankArt(badge,i-1,true,19))
        assert(badge.uv[4]<.8 and math.max(badge:GetWidth(),badge:GetHeight())<=19.0001)
    end
    assert(not sty.Style.PaintRankArt(badge,7,false,150) and not badge:IsShown())
    print("S13 shared rank art: PASS (seven textures, full UVs, compact aspect fit, invalid slot)")


end

sty.Style.Text(parent,"x",11)
sty.Style.ConstrainText(label,100,20,8)
assert(fontSize==11)
label:SetText("restricted")
assert(fontSize==11)
measured="refuse";label:SetText("refused");assert(fontSize==11)
measured=130;label:SetText("long");assert(fontSize==8)
measured=30;label:SetText("short");assert(fontSize==11)
measured=130;sty.Style.ConstrainText(label,70,20,8);assert(fontSize==8)
sty.Style.ConstrainText(label,200,20,8);assert(fontSize==11)
for _=1,20 do sty.Style.ConstrainText(label,200,20,8) end
assert(fitHooks==1,"responsive bounds must not stack SetText hooks")
print("Shared font fitting: PASS (secret width, refusal, shrink/restore, repeatable responsive bounds)")

-- Exercise the actual animation owner, including same-key retargeting from completion.
local driver
local oldCreate=CreateFrame
CreateFrame=function(...)driver=oldCreate(...);return driver end
local animNS={Settings={Get=function()return false end}}
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",animNS)
CreateFrame=oldCreate
local Motion=animNS.Motion
local key,last={},nil
Motion.Value(key,0,1,.1,function(_,v)if v==1 then Motion.Value(key,1,2,.1,function(_,n)last=n end) end end)
driver.scripts.OnUpdate(driver,.1)
assert(Motion.GetRuntimeState().active==1)
driver.scripts.OnUpdate(driver,.1)
assert(last==2 and not Motion.GetRuntimeState().driver)
-- A completion can clear itself and unrelated entries, then start a
-- different tween. Lua 5.1 must not traverse a mutated hash table.
local first,other,replacement,absent={},{},{},{}
local delivered
Motion.Loop(other,3,function()end)
Motion.Value(first,0,1,.1,function(_,v)
    if v==1 then
        Motion.Stop(first);Motion.Stop(other);Motion.Stop(absent)
        Motion.Value(replacement,0,1,.2,function(_,n)delivered=n end)
    end
end)
driver.scripts.OnUpdate(driver,.1)
assert(Motion.GetRuntimeState().active==1 and delivered==nil)
driver.scripts.OnUpdate(driver,.2)
assert(delivered==1 and not Motion.GetRuntimeState().driver)
Motion.Loop(first,1,function()Motion.Stop(first)end)
assert(Motion.GetRuntimeState().active==0 and not Motion.GetRuntimeState().driver)
print("Shared motion regression: PASS (retarget, cross-key cleanup, new tween, self-stopping loop and driver release)")

-- S12: exercise the installed views with the actual shared Motion driver.
-- These records exist ONLY in this offline harness; no player data is used.
do
    local reduced=false
    local viewNS={
        Motion=Motion,Settings={Get=function()return reduced end},
        Style={color=sty.Style.color,Skin=noop,Plate=noop,
            Text=function(p,t)local f=Frame(p);f:SetText(t);return f end,
            Action=function(p,t)local f=Frame(p);f.label=Frame(f);f.label:SetText(t);return f end},
        Chrome={Sharp=noop},
        Widgets={ScrollBar=function(p)local f=Frame(p);f.Refresh=noop;return f end},
    }
    -- The driver reads its own settings namespace.
    animNS.Settings.Get=function()return reduced end
    assert(loadfile("addon/DuelsReimagined/Core/CareerMilestones.lua"))("DuelsReimagined",viewNS)
    assert(loadfile("addon/DuelsReimagined/UI/CareerMilestonesUI.lua"))("DuelsReimagined",viewNS)
    local parent=Frame(nil)
    local before=#frames
    local journey=viewNS.CareerMilestonesUI.New(parent,noop)
    local spine
    for i=before+1,#frames do
        local t=frames[i];local c=t.color
        if c and c[1]==.77 and c[2]==.52 and c[3]==.21 then spine=t;break end
    end
    assert(spine,"journey connector missing")
    local data={scope="LOCAL",asOf=1000,matches={}}
    local awards={scope="LOCAL",rows={{id="first",earned=true,earnedAt=100},{id="tested",earned=true,earnedAt=200},{id="seasoned",earned=true,earnedAt=300}}}
    journey:Show();journey.Paint(data,awards,620,450)
    assert(not spine:IsShown() and Motion.GetRuntimeState().active==1)
    driver.scripts.OnUpdate(driver,.30)
    assert(spine:IsShown() and spine:GetHeight()>0 and spine:GetHeight()<148)
    local height=spine:GetHeight()
    journey.Paint(data,awards,580,420)
    assert(spine:GetHeight()==height and Motion.GetRuntimeState().active==1)
    driver.scripts.OnUpdate(driver,.30)
    assert(spine:GetHeight()==148 and not Motion.GetRuntimeState().driver)
    journey.Paint(data,awards,620,450)
    assert(not Motion.GetRuntimeState().driver,"refresh must not replay the connector")
    journey:Hide();assert(not spine:IsShown())
    journey:Show();journey.Paint(data,awards,620,450)
    assert(Motion.GetRuntimeState().active==1)
    reduced=true;driver.scripts.OnUpdate(driver,.05)
    assert(spine:GetHeight()==148 and not Motion.GetRuntimeState().driver)
    journey:Hide();journey:Show();journey.Paint(data,awards,620,450)
    assert(spine:GetHeight()==148 and not Motion.GetRuntimeState().driver)
    reduced=false;journey:Hide();journey:Show();journey.Paint(data,awards,620,450)
    assert(Motion.GetRuntimeState().active==1)
    journey.Reset();assert(not spine:IsShown() and not Motion.GetRuntimeState().driver)
    journey.Paint(data,{scope="LOCAL",rows={}},620,450)
    assert(not spine:IsShown() and not Motion.GetRuntimeState().driver)
    journey:Hide()
    print("S12 career trace: PASS (real projection, resize, one reveal, reduced motion, reset, empty)")
    -- Native bracket geometry and actual new-advancement trace lifecycle.
    local oldH,oldV=methods.GetHorizontalScroll,methods.GetVerticalScroll
    local oldSH,oldSV=methods.SetHorizontalScroll,methods.SetVerticalScroll
    methods.GetHorizontalScroll=function(f)return f.hs or 0 end
    methods.GetVerticalScroll=function(f)return f.vs or 0 end
    methods.SetHorizontalScroll=function(f,v)f.hs=v end
    methods.SetVerticalScroll=function(f,v)f.vs=v end
    assert(loadfile("addon/DuelsReimagined/UI/BracketView.lua"))("DuelsReimagined",viewNS)
    before=#frames
    local bracket=viewNS.BracketView.New(parent)
    local view={slots={"A","B","C","D"},rounds={
        {{id="r1a",a="A",b="B",state="ready",wins={0,0}},{id="r1b",a="C",b="D",state="ready",wins={0,0}}},
        {{id="final",state="waiting",wins={0,0}}}}}
    local p={scope="LOCAL",bracket=view,event={id="e",draft={name="Offline bracket",bestOf=3}},names={}}
    assert(bracket.Show(p,900,520))
    assert(not Motion.GetRuntimeState().driver,"opening an existing bracket must not animate")
    view.rounds[1][1].state="done";view.rounds[1][1].winner="A";view.rounds[2][1].a="A"
    assert(bracket.Show(p,900,520) and Motion.GetRuntimeState().active==1)
    local strips={}
    for i=before+1,#frames do
        local c=frames[i].color
        if c and c[1]==1 and c[2]==.68 and c[3]==.26 then strips[#strips+1]=frames[i] end
    end
    assert(#strips==3,"one advancement owns three pooled trace strips")
    driver.scripts.OnUpdate(driver,.25)
    assert(strips[1]:IsShown() and strips[1]:GetAlpha()>0)
    assert(bracket.Show(p,840,480) and Motion.GetRuntimeState().active==1)
    driver.scripts.OnUpdate(driver,.50)
    assert(not Motion.GetRuntimeState().driver)
    for _,strip in ipairs(strips)do assert(not strip:IsShown())end
    assert(bracket.Show(p,840,480) and not Motion.GetRuntimeState().driver)
    view.rounds[1][2].state="done";view.rounds[1][2].winner="C";view.rounds[2][1].b="C"
    assert(bracket.Show(p,840,480) and Motion.GetRuntimeState().active==1)
    reduced=true;driver.scripts.OnUpdate(driver,.05)
    assert(not Motion.GetRuntimeState().driver)
    reduced=false;bracket.Hide()
    assert(not Motion.GetRuntimeState().driver)
    assert(bracket.Show(p,840,480) and not Motion.GetRuntimeState().driver)
    bracket.Hide()
    methods.GetHorizontalScroll,methods.GetVerticalScroll=oldH,oldV
    methods.SetHorizontalScroll,methods.SetVerticalScroll=oldSH,oldSV
    animNS.Settings.Get=function()return false end
    print("S12 tournament trace: PASS (observed advancement, pooled geometry, refresh, reduced motion, reopen)")
end


-- The real press feedback owner allocates its uniquely layered mask only
-- after a valid press; it retains the same alpha/motion contract.
sty.Motion=Motion;sty.Chrome={}
assert(loadfile("addon/DuelsReimagined/UI/Widgets.lua"))("DuelsReimagined",sty)
local press=Frame(nil)
function press:IsEnabled()return self.enabled~=false end
local pressBefore=#frames
sty.Widgets.PressFeedback(press,nil)
assert(#frames==pressBefore and press._duelsPressFlash:GetAlpha()==0)
press.scripts.OnMouseDown(press,"RightButton")
press.enabled=false;press.scripts.OnMouseDown(press,"LeftButton")
press.scripts.OnMouseUp(press,"LeftButton")
assert(#frames==pressBefore)
press.enabled=true;press.scripts.OnMouseDown(press,"LeftButton")
assert(#frames-pressBefore==9 and press._duelsPressFlash:GetAlpha()==.44)
press.scripts.OnMouseUp(press,"LeftButton")
press.scripts.OnHide(press)
assert(press._duelsPressFlash:GetAlpha()==0 and not Motion.GetRuntimeState().driver)
press.scripts.OnMouseDown(press,"LeftButton");press.scripts.OnHide(press)
assert(#frames-pressBefore==9 and not Motion.GetRuntimeState().driver)
print("Deferred press mask: PASS (no idle or disabled allocation, exact first-press alpha, reuse and cleanup)")

do
    local f=assert(io.open("addon/DuelsReimagined/UI/DuelHUD.lua","r"))
    local source=f:read("*a");f:close()
    assert(not source:find("Check Preparation",1,true) and not source:find("prepButton",1,true))
    assert(source:find("prepUI.Layout(root,content,kind",1,true),"automatic preparation remains")
    assert(source:find("Place(challenge,38,204+offset+extra,WIDTH-76,25)",1,true),"challenge follows reminder height")
    print("Widget preparation cleanup: PASS (structural guard)")
end

