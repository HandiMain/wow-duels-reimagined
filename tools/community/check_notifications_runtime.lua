-- Isolated mock for evidence and notification presentation. No WoW/network.
local root="addon/DuelsReimagined/"
local frames,buttons,timers,expiry={}, {}, {}, {}
local function Frame(kind,name,parent)
    local f={kind=kind,name=name,parent=parent,shown=true,alpha=1,scale=1,scripts={},events={},width=410,height=218}
    local function noop() end
    function f:SetSize(w,h) self.width,self.height=w,h end
    function f:GetHeight() return self.height end
    function f:GetFrameLevel() return self.level or 1 end
    function f:SetFrameLevel(v) self.level=v end
    function f:SetShown(v) if v then self:Show() else self:Hide() end end
    function f:GetWidth() return self.width end
    function f:SetScale(v) self.scale=v end
    function f:GetScale() return self.scale end
    function f:GetEffectiveScale() return self.scale end
    function f:GetTop() return 600 end
    function f:GetBottom() return 290 end
    function f:SetAlpha(v) self.alpha=v end
    function f:GetAlpha() return self.alpha end
    function f:SetPoint(...) self.point={...} end
    function f:ClearAllPoints() self.point=nil end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:IsShown() return self.shown end
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:HookScript(k,v) local old=self.scripts[k];self.scripts[k]=function(...) if old then old(...) end;v(...) end end
    function f:RegisterEvent(k) self.events[k]=true end
    function f:UnregisterEvent(k) self.events[k]=nil end
    function f:CreateTexture() return Frame("Texture") end
    function f:SetText(v) self.text=v end
    function f:SetTextColor(...) self.color={...} end
    for _,k in ipairs({"SetFrameStrata","SetClampedToScreen","EnableMouse","SetTexture","SetTexCoord",
        "SetVertexColor","SetColorTexture","SetAllPoints","SetJustifyH","SetWordWrap","RegisterForClicks"}) do f[k]=noop end
    function f:SetTexture(v) self.texture=v end
    function f:SetTexCoord(...) self.uv={...} end
    frames[#frames+1]=f
    return f
end
_G.CreateFrame=Frame
_G.UIParent=Frame("Root");UIParent:SetSize(1920,1080)
local hud=Frame("HUD")
local now,combat,duel,version,channel=100,false,"idle",nil,"release"
_G.GetTime=function()return now end
_G.GetServerTime=function()return 1700000000+now end
_G.InCombatLockdown=function()return combat end
_G.IsInInstance=function()return false end
_G.C_AddOns={GetAddOnMetadata=function(_,key)if key=="Version" then return version elseif key=="X-DR-Channel" then return channel end end}
_G.C_Timer={After=function(_,fn)timers[#timers+1]=fn end,NewTimer=function(seconds,fn)
    local t={seconds=seconds,fn=fn};function t:Cancel() self.cancelled=true end
    expiry[#expiry+1]=t;return t
end}
local played,stopped,lastPlayedPath=0,0,nil
_G.PlaySoundFile=function(path,channel)
    assert((path:find("General.mp3",1,true) or path:find("RankPromotion.mp3",1,true) or path:find("Achievement.mp3",1,true) or path:find("Warning.mp3",1,true) or path:find("Record.mp3",1,true) or path:find("Tournament.mp3",1,true)) and channel=="SFX")
    lastPlayedPath=path;played=played+1;return true,played
end
_G.StopSound=function()stopped=stopped+1 end
local prefs={notificationEnabled=true,notificationSounds=true,personalRecordNotifications=true,personalRecordNotificationSound="achievement"}
local simulation=false;local simulatedMatches={}
local localEnabled=false;local localMatches={}
local snoozed,pc,dc,links
links=0
local ns={
    Client={IsSupported=function()return true end},
    AchievementUI={PaintAchievementIcon=function(f,id)f.achievementID=id end},
    PersonalRecordsUI={PaintIcon=function(f,index)f.recordIndex=index end},
    CompetitiveStorage={LocalRecordingEnabled=function()return localEnabled end},
    CompetitivePreview={IsActive=function()return simulation end,Get=function()return {scope=simulation and "SIMULATED" or "LOCAL",matches=simulation and simulatedMatches or localMatches}end},
    CompetitiveUI={CreateRankEmblem=function(parent)
        local f=Frame("Rank",nil,parent);f.Paint=function(r)f.rank=r end;return f
    end},
    Style={Plate=function()end,color={pale={1,1,1},text={1,1,1}},Text=function(parent,value)
        local f=Frame("Text");f.text=value
        if parent.kind=="Button" then buttons[value]=parent end
        return f
    end},
    Motion={Stop=function()end,Value=function(key,_,to,_,apply)apply(key,to)end},
    Settings={Get=function(k)return prefs[k] end,
        GetNotificationSoundKey=function(kind)return "notification:"..kind end,
        GetDuelHUDPosition=function()return .3,.52 end,
        IsUpdateSnoozed=function(v)return snoozed==v end,SnoozeUpdate=function(v)snoozed=v end},
    DuelHUD={GetNotificationAnchor=function()return hud end,
        GetRegularNotificationAnchor=function()return hud end,GetNotificationScale=function()return hud:GetScale() end,
        IsTournamentHUDActive=function()return false end,IsSwitchingNotificationAnchor=function()return false end},
    DuelDetection={GetState=function()return duel end,GetSnapshot=function()return {state=duel} end,
        Subscribe=function(fn)dc=fn;return function()end end},
    Presence={Subscribe=function(fn)pc=fn;return function()end end,
        GetSnapshot=function()return {complete=true,members={}} end},
    Window={frame=Frame("Main"),Toggle=function()end},
    Footer={ShowReleaseLink=function()links=links+1;return true end}
}
assert(loadfile(root.."Core/UpdateNotices.lua"))("DuelsReimagined",ns)
local U=ns.UpdateNotices
local function R(a,b,id)
    return {complete=true,members={{guid="A",status="confirmed",version=a,channel="release"},{guid=id or "B",status="confirmed",version=b,channel="release"}}}
end
assert(U.Compare("0.1.10","0.1.9")==1)
do
    local v,p=U.GetBuildPresentation({id="release-1.0.0",version="v1.0.0",demo=false})
    assert(v==nil and p==false,"missing version remains a development build")
    version="1.0.0"
    v,p=U.GetBuildPresentation({id="release-1.0.0",version="v1.0.0",demo=false,candidate=true})
    assert(v=="1.0.0" and not p,"candidate cannot become public through metadata alone")
    v,p=U.GetBuildPresentation({id="release-0.9.0",version="v0.9.0",demo=false})
    assert(v=="1.0.0" and not p,"old release note cannot authorize presentation")
    v,p=U.GetBuildPresentation({id="release-1.0.0",version="v1.0.0",demo=false})
    assert(v=="1.0.0" and p,"matching released version uses public presentation")
    channel="beta";v,p=U.GetBuildPresentation({id="release-1.0.0",version="v1.0.0",demo=false})
    assert(v=="1.0.0" and not p and U.PresenceToken()=="1.0.0-beta","beta cannot advertise a release")
    channel="dev";assert(U.PresenceToken()=="1.0.0-dev")
    channel="release";assert(U.PresenceToken()=="?","release without matching catalogue fails closed")
    ns.PatchNotesData={{id="release-1.0.0",version="v1.0.0",demo=false}}
    assert(U.PresenceToken()=="1.0.0-release")
    ns.PatchNotesData=nil
    version="invalid";v,p=U.GetBuildPresentation({version="invalid",demo=false})
    assert(v==nil and not p)
    version=nil
end
for _,v in ipairs({"dev","0.1.1-rc1","01.1.0","1.2","99.1000.0","1.2.3.4"}) do assert(not U.Parse(v)) end
assert(U.Select("0.1.0",R("0.1.1","0.1.1"))=="0.1.1")
assert(not U.Select("0.1.0",R("0.1.1","0.1.1","A")))
assert(not U.Select("0.1.0",R("0.1.1","0.1.2")))
assert(not U.Select("0.1.0",R("9.9.9","9.9.9")))
local stale=R("0.1.1","0.1.1");stale.stale=true;assert(not U.Select("0.1.0",stale))
for _,nonrelease in ipairs({"dev","beta","unknown"}) do
    local mixed=R("0.1.1","0.1.1");mixed.members[2].channel=nonrelease
    assert(not U.Select("0.1.0",mixed),"non-release claims cannot vote for updates")
end
local latest=U.LatestPublished({{id="candidate",version="v2.0.0",candidate=true,demo=false},
    {id="release-1.0.0",version="v1.0.0",demo=false},{id="release-0.9.0",version="v0.9.0",demo=false}})
assert(latest.id=="release-1.0.0","candidate does not replace release reminders")
U.Observe(R("0.1.1","0.1.1"));assert(not U.GetNotice())
assert(loadfile(root.."Core/SeasonRules.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/Achievements.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/DuelistTitles.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/DuelistCollections.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."UI/NotificationContent.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/AudioPlayback.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/CountdownAudio.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."UI/Notifications.lua"))("DuelsReimagined",ns)
local card,events
for _,f in ipairs(frames) do
    if f.name=="DuelsReimaginedNotificationCard" then card=f end
    if f.events.PLAYER_LOGIN then events=f end
end
local function fire(event) events.scripts.OnEvent(events,event) end
local function flush() while #timers>0 do table.remove(timers,1)() end end
fire("PLAYER_LOGIN");flush()
local N=ns.Notifications
-- Studio embedded samples later register their own identically labelled
-- buttons in the mock's lookup table. Keep the actual live card controls.
local liveGotIt=buttons["Got it"]
assert(N.Preview() and card:IsShown() and played==1)
assert(card.point[2]==hud and card.point[3]=="TOP")
assert(not N.Preview())
buttons["What's new"].scripts.OnClick();flush()
assert(not card:IsShown() and links==1 and not snoozed)
now=110;combat=true;version="0.1.0"
ns.PatchNotesData={{id="release-0.1.0",version="v0.1.0",demo=false}}
channel="dev";U.Observe(R("0.1.1","0.1.1"));assert(not U.GetNotice())
channel="release"
pc(R("0.1.1","0.1.1"));assert(not card:IsShown() and played==1)
combat=false;fire("PLAYER_REGEN_ENABLED");assert(card:IsShown() and played==2)
duel="accepted";dc();assert(not card:IsShown())
duel="idle";dc();assert(card:IsShown() and played==2)
buttons["Got it"].scripts.OnClick();flush();assert(snoozed=="0.1.1" and not card:IsShown())
hud:Hide();hud.scripts.OnHide();assert(not N.Preview() and not N.PreviewPromotion())
assert(not card:IsShown() and N.GetDiagnosticResources().queued==0)
hud:Show();hud.scripts.OnShow()
pc(R("0.1.1","0.1.1"));assert(not card:IsShown())
now=120;prefs.notificationSounds=false;assert(N.Preview() and played==2)
prefs.notificationEnabled=false;N.Refresh();assert(not card:IsShown() and not N.Preview())
print("Update notification mock: PASS (versions, queue, preview, SFX, defer, snooze, anchor, disable)")
prefs.notificationEnabled=true;prefs.notificationSounds=true;hud:Show();now=130
assert(N.PreviewPromotion() and card:IsShown() and played==3)
assert(lastPlayedPath:find("RankPromotion.mp3",1,true))
assert(card.point[2]==hud and card.point[3]=="TOP")
assert(not buttons["Got it"]:IsShown() and not buttons["What's new"]:IsShown())
assert(math.abs(expiry[#expiry].seconds-10.04)<.001 and not N.Preview())
local rank
for _,f in ipairs(frames) do if f.kind=="Rank" then rank=f.rank end end
assert(rank.label=="Duelist IV")
local foundTransition,foundColor=false,false
for _,f in ipairs(frames) do
    if f.text=="Veteran I > Duelist IV" then foundTransition=true end
    if f.text=="Duelist IV" and f.color and f.color[3]==1 and f.color[1]<.6 then foundColor=true end
end
assert(foundTransition and foundColor)
now=133;combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not card:IsShown() and expiry[#expiry].cancelled)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(card:IsShown() and played==3 and math.abs(expiry[#expiry].seconds-7.04)<.001)
expiry[#expiry].fn();flush()
assert(not card:IsShown() and snoozed=="0.1.1")
now=145;assert(N.Preview() and card:IsShown() and played==4)
assert(buttons["Got it"]:IsShown() and buttons["What's new"]:IsShown())
buttons["Got it"].scripts.OnClick();flush()
assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
now=160;assert(N.PreviewPromotion() and card:IsShown())
local activeExpiry=expiry[#expiry];local previousStops=stopped
hud:SetSize(336,42);N.Reanchor();assert(card:IsShown() and card.point[2]==hud)
assert(not activeExpiry.cancelled)
hud:Hide();hud.scripts.OnHide()
assert(not card:IsShown() and activeExpiry.cancelled and stopped==previousStops+1)
assert(N.GetDiagnosticResources().queued==0 and not N.Preview())
hud:Show();hud.scripts.OnShow();assert(not card:IsShown())
assert(N.PreviewPromotion() and card:IsShown())
prefs.notificationEnabled=false;N.Refresh();assert(not card:IsShown())
print("Rank promotion mock: PASS (shared folded anchor, hide clears queue/audio/expiry, no stale preview, update restoration)")

prefs.notificationEnabled=true;now=180;assert(N.PreviewAchievement() and card:IsShown())
assert(lastPlayedPath:find("Achievement.mp3",1,true) and math.abs(expiry[#expiry].seconds-8.426094)<.001)
assert(card:GetHeight()==172 and not buttons["Got it"]:IsShown())
local foundIcon,foundPoints=false,false
for _,f in ipairs(frames) do
    if f.achievementID=="first" then foundIcon=true end
    if f.text=="+5" then foundPoints=true end
end
assert(foundIcon and foundPoints)
local rewardText=false
for _,f in ipairs(frames) do
    if type(f.text)=="string" and f.text:find("Unlocked: Effect: Frostfall; Title: The Blooded",1,true) then rewardText=true end
end
assert(rewardText and N.GetDiagnosticResources().queued==0,"preview combines achievement and rewards")
expiry[#expiry].fn();flush();assert(not card:IsShown())
simulation=true;simulatedMatches={};N.ResetAchievementPreview();N.CheckAchievements()
now=190;simulatedMatches={{id="a",kind="standard",outcome="won"}}
N.CheckAchievements();assert(card:IsShown() and N.GetDiagnosticResources().queued==1)
N.CheckAchievements();assert(N.GetDiagnosticResources().queued==1)
now=199;expiry[#expiry].fn();flush();assert(card:IsShown() and N.GetDiagnosticResources().queued==0)
N.ResetAchievementPreview();assert(not card:IsShown())
simulation=false
localEnabled=true;localMatches={{id="old",kind="standard",outcome="won"}}
N.CheckAchievements();assert(not card:IsShown(),"existing achievements must not replay")
now=210;table.insert(localMatches,1,{id="new",kind="standard",outcome="won"});N.CheckAchievements()
assert(card:IsShown() and N.GetDiagnosticResources().queued==0,"one notification per achievement")
local unlocked=false
for _,f in ipairs(frames) do if type(f.text)=="string" and f.text:find("Unlocked:",1,true) and f.text:find("The Rising Blade",1,true) then unlocked=true end end
assert(unlocked,"combined live title reward missing")
N.CheckAchievements();assert(N.GetDiagnosticResources().queued==0)
expiry[#expiry].fn();flush();assert(not card:IsShown(),"no separate reward or title notification")
hud:Hide();hud.scripts.OnHide();assert(not card:IsShown() and N.GetDiagnosticResources().queued==0)
hud:Show();hud.scripts.OnShow();N.CheckAchievements();assert(not card:IsShown())
now=230;assert(N.PreviewPromotion() and card:GetHeight()==218);prefs.notificationEnabled=false;N.Refresh()
assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
print("Achievement notification mock: PASS (asset selection, duration, queue, baseline, reset, visibility, shared size restore)")

prefs.notificationEnabled=true;now=250;local beforeWarningSound=played
assert(N.PreviewWarning() and card:IsShown())
assert(card:GetWidth()==320 and card:GetHeight()==86 and card.point[2]==hud)
assert(not buttons["Got it"]:IsShown() and not buttons["What's new"]:IsShown())
assert(played==beforeWarningSound+1 and lastPlayedPath:find("Warning.mp3",1,true))
assert(math.abs(expiry[#expiry].seconds-4.227750)<.001 and not N.PreviewWarning())
-- Actual lifetime pause, resumed with the unused remainder. Stale timer
-- callbacks cannot dismiss a replacement or decrement the active counter.
local paused=expiry[#expiry]
now=251;card.scripts.OnEnter(card)
assert(paused.cancelled and card:IsShown())
now=252;card.scripts.OnLeave(card)
assert(math.abs(expiry[#expiry].seconds-3.227750)<.001)
paused.fn();assert(card:IsShown())
now=252;combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not card:IsShown() and expiry[#expiry].cancelled)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(card:IsShown() and played==beforeWarningSound+1 and math.abs(expiry[#expiry].seconds-3.227750)<.001)
hud:Hide();hud.scripts.OnHide();assert(not card:IsShown() and not N.PreviewWarning())
hud:Show();hud.scripts.OnShow()
now=260;assert(N.PreviewWarning() and card:IsShown())
assert(played==beforeWarningSound+2 and lastPlayedPath:find("Warning.mp3",1,true))
expiry[#expiry].fn();flush();assert(not card:IsShown())
now=264;prefs.notificationSounds=false;assert(N.PreviewWarning() and card:IsShown())
assert(played==beforeWarningSound+2 and math.abs(expiry[#expiry].seconds-4.227750)<.001)
expiry[#expiry].fn();flush();assert(not card:IsShown())
prefs.notificationSounds=true
now=270;assert(N.PreviewAchievement() and card:GetWidth()==410 and card:GetHeight()==172)
prefs.notificationEnabled=false;N.Refresh();assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
print("Warning notification mock: PASS (compact layout, original SFX, sound preference, expiry, no replay on resume, visibility, shared size restore)")


-- Organizer-reported interruption clears only the matching outstanding warning.
prefs.notificationEnabled=true;now=300
local projection={event={id="test-cup"},names={["Player-1-00000001"]="Test participant"}}
ns.TournamentSession={GetProjection=function()return projection end}
local grace={scope="PRIVATE_TEST",event="test-cup",match="R1M1",player="Player-1-00000001",sequence=1700000300,notice="started",reported=true}
N.OnPrivateTournamentGrace(grace);assert(card:IsShown())
N.ClearPrivateTournamentGrace("other-cup",grace.match,grace.sequence);assert(card:IsShown())
projection=nil;grace.notice="interrupted"
N.OnPrivateTournamentGrace(grace);assert(not card:IsShown() and N.GetDiagnosticResources().queued==0)
now=310;assert(N.PreviewWarning() and card:IsShown())
N.ClearPrivateTournamentGrace(grace.event,grace.match,grace.sequence);assert(card:IsShown())
prefs.notificationEnabled=false;N.Refresh();assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
print("Private tournament grace notification mock: PASS (exact dismissal, no projection required, unrelated popup preserved)")

-- Personal records use the existing shared presentation and queue.
prefs.notificationEnabled=true;now=330
localEnabled=false
assert(not N.CaptureRecordBaseline(),"locked live recording must stay locked")
local beforeRecordSound=played
assert(N.PreviewPersonalRecord() and card:IsShown())
assert(card:GetWidth()==410 and card:GetHeight()==218 and card.point[2]==hud)
assert(played==beforeRecordSound+1 and lastPlayedPath:find("Record.mp3",1,true))
assert(expiry[#expiry].seconds==7 and not N.PreviewPromotion())
local icon,arrow,oldValue,newValue,extra
local function RecordAtlas(f)
    return f.texture and f.texture:find("RecordNotificationEmblems.png",1,true)
end
for _,f in ipairs(frames) do
    if RecordAtlas(f) and f.uv[3]==.5/512 then icon=f end
    if RecordAtlas(f) and f.uv[3]==256.5/512 then arrow=f end
    if f.text=="12.6s" then oldValue=f end
    if f.text=="8.4s" then newValue=f end
    if f.text=="+2 more records" then extra=f end
end
assert(icon and arrow and oldValue and newValue and extra)
assert(icon:IsShown() and arrow:IsShown())
assert(icon.uv[1]==.5/512 and icon.uv[2]==127.5/512 and icon.uv[4]==127.5/512)
now=332;combat=true;fire("PLAYER_REGEN_DISABLED")
assert(not card:IsShown() and expiry[#expiry].cancelled)
combat=false;fire("PLAYER_REGEN_ENABLED")
assert(card:IsShown() and expiry[#expiry].seconds==5 and played==beforeRecordSound+1)
expiry[#expiry].fn();flush();assert(not card:IsShown())
prefs.personalRecordNotificationSound="silent";now=340
assert(N.PreviewPersonalRecord() and played==beforeRecordSound+1)
prefs.personalRecordNotifications=false;N.Refresh()
assert(not card:IsShown() and not N.PreviewPersonalRecord())
prefs.personalRecordNotifications=true
prefs.personalRecordNotificationSound="achievement"
now=350
local old={me="Player-1-A",client="retail",count=4,values={streak=3,fastest=12.6},row={id="old"}}
local new={me=old.me,client=old.client,count=5,values={streak=5,fastest=8.4},row={id="new-record",kind="standard",outcome="won"}}
assert(not N.PrepareRecordNotice(old,new,"lost"))
local notice=assert(N.PrepareRecordNotice(old,new,"won"))
assert(not N.EmitRecordNotice(notice,false),"live recording is locked")
localEnabled=true;simulation=true
assert(not N.EmitRecordNotice(notice,false),"simulation never emits live records")
simulation=false
assert(N.EmitRecordNotice(notice,false) and card:IsShown())
assert(not N.EmitRecordNotice(notice,false))
local grouped=false
for _,f in ipairs(frames) do if f.text=="+1 more record" then grouped=true end end
assert(grouped)
expiry[#expiry].fn();flush();assert(not card:IsShown())
assert(not N.EmitRecordNotice(notice,false))
-- Every record maps to the matching transparent emblem; no rank icon or
-- font arrow is reused. The shared rank view hides both new textures.
for i,row in ipairs(ns.PersonalRecords.Rows) do
    now=360+i*10
    local before,after=10,20
    if row.key=="fastest" then before,after=20,10 end
    assert(N.EmitRecordNotice({id="art-fixture-"..i,before={[row.key]=before},after={[row.key]=after}},false))
    local x,y=(i-1)%4*128,math.floor((i-1)/4)*128
    assert(icon.uv[1]==(x+.5)/512 and icon.uv[2]==(x+127.5)/512)
    assert(icon.uv[3]==(y+.5)/512 and icon.uv[4]==(y+127.5)/512)
    assert(icon:IsShown() and arrow:IsShown())
    expiry[#expiry].fn();flush()
end
now=450;assert(N.PreviewPromotion() and card:IsShown())
assert(not icon:IsShown() and not arrow:IsShown())
prefs.notificationEnabled=false;N.Refresh()
assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
print("Personal record notification mock: PASS (locked recording, grouped improvements, custom icon, shared anchor and expiry, silence, disable, duplicate suppression and rank restore)")

-- System visibility notice is separate from the HUD-dependent queue.
-- Verify no sound, no mouse capture, expiry and cancellation.
ns.Style.Plate=function()end
prefs.duelHUDInstanceNotice=true;hud:Hide()
local before=played
assert(N.ShowInstanceNotice("party"))
local notice
for _,f in ipairs(frames)do if f.name=="DuelsReimaginedInstanceNotice" then notice=f end end
assert(notice and notice:IsShown() and notice.parent==UIParent and not card:IsShown())
assert(played==before and expiry[#expiry].seconds==5 and N.GetDiagnosticResources().instanceNotice==1)
local first=expiry[#expiry]
assert(N.ShowInstanceNotice("raid") and first.cancelled)
first.fn();assert(notice:IsShown(),"old timer must not hide a new notice")
expiry[#expiry].fn();assert(not notice:IsShown() and N.GetDiagnosticResources().timers==0)
assert(N.ShowInstanceNotice("pvp"));local latest=expiry[#expiry]
N.HideInstanceNotice();assert(latest.cancelled and not notice:IsShown() and N.GetDiagnosticResources().timers==0)
prefs.duelHUDInstanceNotice=false;assert(not N.ShowInstanceNotice("arena") and played==before)
print("Instance notice mock: PASS (independent anchor, no audio, single timer, stale timer rejection, disable)")

-- Actual shared notification view, with inert actions and no real queue.
do
    local before=N.GetDiagnosticResources()
    local original=card:IsShown()
    local audio=played
    local sample=N.CreateEmbedded(UIParent)
    for _,state in ipairs({"update","promotion","placement","record","achievement","legendary","advancement","warning"}) do
        sample.Paint(state,0);sample.Paint(state,.5);sample.Paint(state,1)
    end
    local after=N.GetDiagnosticResources()
    assert(card:IsShown()==original and played==audio)
    assert(before.queued==after.queued and before.timers==after.timers and before.subscriptions==after.subscriptions)
    print("Embedded notification renderer: PASS (eight states, no queue or sound changes)")
end

-- Detached content, FIFO priorities, exact promotion evidence and adaptive
-- fitting use the shipped helper. No mock result is installed in the addon.
do
    local C=ns.NotificationContent
    local q={}
    assert(C.Insert(q,{id="update",version="0.1.1"}))
    assert(C.Insert(q,{id="award1",kind="achievement"}))
    assert(C.Insert(q,{id="award2",kind="achievement"}))
    assert(C.Insert(q,{id="promotion",kind="promotion"}))
    assert(C.Insert(q,{id="warning",kind="warning"}))
    assert(q[1].id=="warning" and q[2].id=="promotion" and q[3].id=="award1" and q[4].id=="award2" and q[5].id=="update")
    local a={id="a",kind="achievement",achievement={id="tested",earned=true,category="Dueling",description="Complete 50 duels.",points=10,target=50,earnedAt=123},rewardText="Title: Test",rewardTarget="titles"}
    local snap=C.Snapshot(a);a.achievement.title="changed";assert(not snap.achievement.title)
    local choices,full=C.Words(snap);assert(full:find("You've completed 50 duels.",1,true) and full:find("Title: Test",1,true))
    local label={SetText=function(self,text)self.text=text end,IsTruncated=function(self)return #self.text>25 end}
    C.Fit(label,{"Long wording that must not fit","Short alternative"},100,20,8,true);assert(label.text=="Short alternative")
    assert(C.Destination(snap,true)=="titles")
    local route,id=C.Destination(snap);assert(route=="achievement" and id=="tested")
    snap.preview=true;assert(not C.Destination(snap));snap.preview=nil
    local batch={};C.Relate(batch,snap)
    local b=C.Snapshot(snap);b.id="b";b.achievement.id="second";C.Relate(batch,b)
    assert(#batch==1 and #batch[1].related==1 and batch[1].combinedPoints==20)
    assert(C.Duration({kind="warning",body=string.rep("x",500)},3)==7)
    local rank=ns.SeasonRules.Rank
    local notice={id="exact",me="Player-1-A",client="retail",rankBefore=C.RankSnapshot({rating=2188,rank=rank(2188,20,3),peakRating=2188,peakRank=rank(2188,20,3),stats={games=10}},1)}
    local latest={me=notice.me,client=notice.client,row={id="exact",kind="standard",outcome="won",category="Ranked",confirmed=true,before=2188,after=2212,delta=24},
        rank=C.RankSnapshot({rating=2212,rank=rank(2212,20,3),peakRating=2212,peakRank=rank(2212,20,3),stats={games=11}},1)}
    local p=assert(C.Promotion(notice,latest));assert(p.gain==24 and p.rating==2212 and p.rankContext=="New season rating peak!")
    latest.row.id="other";assert(not C.Promotion(notice,latest));latest.row.id="exact"
    latest.rank.season=2;assert(not C.Promotion(notice,latest));latest.rank.season=1
    latest.row.confirmed=false;assert(not C.Promotion(notice,latest));latest.row.confirmed=true
    latest.rank.games=12;assert(not C.Promotion(notice,latest))
    -- First rank on a settled loss is a placement milestone, not a promotion
    -- for a demotion or an unconfirmed match.
    notice.rankBefore=C.RankSnapshot({rating=1234,rank=rank(1234,0,3),stats={games=10}},1)
    latest.rank=C.RankSnapshot({rating=1210,rank=rank(1210,20,3),stats={games=11}},1)
    latest.row.before=1234;latest.row.after=1210;latest.row.delta=-24;latest.row.outcome="lost"
    local first=assert(C.Promotion(notice,latest));assert(first.placement and C.RatingText(first)=="1210 rating total")
    notice.rankBefore.rank=rank(1234,20,3);assert(not C.Promotion(notice,latest))
    notice.rankBefore.rank=rank(1234,0,3);latest.row.confirmed=false;assert(not C.Promotion(notice,latest))
    assert(C.Intensity({kind="promotion",placement=true})==3 and C.Intensity({kind="promotion"})==2)
    assert(C.Intensity({kind="achievement",achievement={rarity=1}})==1)
    assert(C.Intensity({kind="achievement",achievement={rarity=3}})==2)
    assert(C.Intensity({kind="achievement",achievement={rarity=5}})==3)
    assert(C.Intensity({kind="warning"})==1 and C.Intensity({kind="record"})==2)
    local p={scope="TOURNAMENT",role="player",state="competing",member={guid="A"},
        bracket={state="running",rounds={{{id="r1",a="A",b="B",state="done",winner="A"}},
            {{id="r2",a="A",b="C",state="done",winner="A"}},{{id="r3",a="A",b="D",state="ready"}}}}}
    local rows=C.Advancements(p);assert(#rows==2 and rows[1].label=="Semifinal qualified" and rows[2].label=="Final qualified")
    p.bracket.rounds[1][1].bye=true;assert(#C.Advancements(p)==1)
    p.bracket.rounds[2][1].winner="C";assert(#C.Advancements(p)==0)
    p.bracket.rounds[2][1].winner="A";p.state="eliminated";assert(#C.Advancements(p)==0)
    p.state="competing";p.scope="SIMULATED";assert(#C.Advancements(p)==0)
    assert(C.Priority({kind="tournament",advancement=rows[1],personalTournament=true})<C.Priority({kind="tournament",personalTournament=true}))
    print("Intelligent notification content: PASS (detached facts, priority, fit, grouped rewards, destination, duration, settlement evidence)")
end

-- B01: use the real notification queue, actual award producer and a
-- detached result reservation. Previews never enter the held queue.
do
    prefs.notificationEnabled=false;N.Refresh();flush()
    -- Earlier instance-notice tests intentionally hid the regular HUD.
    hud:Show();hud.scripts.OnShow();version=nil
    prefs.notificationEnabled=true;prefs.notificationSounds=true
    local reserved=false
    ns.DuelResult={BlocksNotifications=function()return reserved end}
    now=600;assert(N.PreviewPromotion() and card:IsShown())
    reserved=true;N.PresentationChanged(true)
    assert(not card:IsShown() and not N.PreviewPromotion(),"preview cannot overlap a live result")
    reserved=false;N.PresentationChanged(false);flush();assert(not card:IsShown())
    -- A real update notice is queued while the result owns presentation.
    version="0.1.0";snoozed=nil
    now=620;reserved=true
    pc(R("0.1.9","0.1.9"));assert(not card:IsShown() and N.GetDiagnosticResources().queued>=1)
    local soundBefore=played
    reserved=false;N.PresentationChanged(false);flush()
    assert(card:IsShown() and played==soundBefore+1,"result release pumps queued notice")
    -- Another result pauses that notice. Its existing sound never replays.
    reserved=true;N.PresentationChanged(true);assert(not card:IsShown())
    reserved=false;N.PresentationChanged(false);flush()
    assert(card:IsShown() and played==soundBefore+1)
    prefs.notificationEnabled=false;N.Refresh();flush()
    assert(not card:IsShown() and N.GetDiagnosticResources().queued==0 and N.GetDiagnosticResources().timers==0)
    ns.DuelResult=nil
    print("B01 notification handoff: PASS (reservation, preview isolation, deferred wake, preserved audio, cleanup)")
end

-- R03: real producer and queue, with isolated tournament projections. These
-- fixtures never use SavedVariables or network; no preview command ships.
do
    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;prefs.notificationSounds=true
    ns.UpdateNotices.GetNotice=function()return nil end
    local function Ready(event,assignment)
        return {scope="TOURNAMENT",role="player",state="competing",event={id=event},
            bracket={state="running",revision=1},match={id="R1M1"},selected="R1M1",
            seat="armed",readyAssignment=assignment,assignmentStatus="Both players ready",
            names={["Player-1-00000001"]="Test participant"}}
    end
    local function Quiet()
        assert(not card:IsShown() and N.GetDiagnosticResources().queued==0
            and N.GetDiagnosticResources().timers==0,"obsolete ready notice leaked")
    end
    local function Enter()
        combat=true;fire("PLAYER_REGEN_DISABLED")
    end
    local function Leave()
        combat=false;fire("PLAYER_REGEN_ENABLED");flush()
    end
    local function Progress(visible)
        N.OnTournamentProgress(projection,visible~=false);flush()
    end
    now=700;projection=Ready("r03-cup","t1-R1M1-1-0:1")
    Enter();local sounds=played;Progress()
    assert(not card:IsShown() and N.GetDiagnosticResources().queued==1)
    N.ClearTournamentPreview(true)
    assert(N.GetDiagnosticResources().queued==1,"temporary HUD switch lost valid notice")
    projection.assignmentStatus="Awaiting result confirmation"
    Leave();Quiet();assert(played==sounds,"stale notification played audio")
    -- An undisplayed, discarded notice can be queued again if it is valid.
    projection.assignmentStatus="Both players ready";now=710;Progress()
    assert(card:IsShown() and played==sounds+1)
    local shownTimer=expiry[#expiry]
    projection.bracket.revision=2;Progress()
    assert(card:IsShown() and N.GetDiagnosticResources().queued==0 and expiry[#expiry]==shownTimer,
        "unrelated bracket revision duplicated the same seat notice")
    now=712;Enter();assert(not card:IsShown() and shownTimer.cancelled)
    N.ClearTournamentPreview(true)
    Leave();assert(card:IsShown() and played==sounds+1,"valid notice failed to resume or replayed sound")
    projection.held=true;Progress(false);Quiet()
    projection.held=false;Progress();Quiet() -- shown assignment stays deduplicated
    -- A later assignment of the same match is a different action.
    now=725;projection.readyAssignment="t1-R1M1-2-0:3";Progress()
    assert(card:IsShown())
    projection.readyAssignment="t1-R1M1-2-1:4";now=735;Progress()
    assert(card:IsShown() and N.GetDiagnosticResources().queued==0,"new seat didn't replace obsolete one")
    projection.broadcast=true;Progress(false);Quiet()
    -- Each state invalidates a deferred notice, even without a progress
    -- callback: PLAYER_REGEN_ENABLED must read the authoritative projection.
    local cases={
        function(p) p.bracket.state="completed" end,
        function(p) p.state="eliminated" end,
        function(p) p.seat="reported" end,
        function(p) p.selected="R1M2" end,
        function(p) p.offline={match="R1M1",remaining=20} end,
        function(p) p.observedDuel=true end,
        function(p) p.role="host" end,
        function(p) p.event.id="different-cup" end,
        function(p) p.readyAssignment="replacement-seat" end,
        function() projection=nil end,
    }
    for i,change in ipairs(cases) do
        now=750+i*10;projection=Ready("r03-cup-"..i,"t1-R1M1-1-0:"..i)
        Enter();Progress();assert(N.GetDiagnosticResources().queued==1)
        sounds=played;change(projection);Leave();Quiet();assert(played==sounds)
    end
    -- A valid queued action still arrives after a temporary block.
    now=870;projection=Ready("r03-valid","t1-R1M1-1-0:20")
    Enter();Progress();sounds=played;Leave()
    assert(card:IsShown() and played==sounds+1)
    -- A real warning can interrupt the held match-ready card. If the
    -- assignment is obsolete when the result hold ends, it must not return.
    local reserved=true
    ns.DuelResult={BlocksNotifications=function()return reserved end}
    N.PresentationChanged(true);assert(not card:IsShown())
    now=880
    local g={scope="TOURNAMENT",event=projection.event.id,match="R1M1",
        player="Player-1-00000001",sequence=1700000880,notice="started",reported=true}
    N.OnPrivateTournamentGrace(g)
    assert(card:IsShown() and N.GetDiagnosticResources().queued==1,"ready card not held behind warning")
    projection.assignmentStatus="Waiting for organizer"
    N.ClearPrivateTournamentGrace(g.event,g.match,g.sequence)
    reserved=false;N.PresentationChanged(false);flush();Quiet()
    ns.DuelResult=nil
    -- Ordinary completion notices and studio previews are not readiness
    -- notices; they retain their existing notification behavior.
    now=900;projection=Ready("r03-finish","t1-R1M1-1-0:30")
    projection.bracket.state="completed";projection.bracket.champion="Player-1-00000001"
    projection.finalized=true;Progress();assert(card:IsShown(),"completion notice suppressed")
    prefs.notificationEnabled=false;N.Refresh();flush();Quiet()
    prefs.notificationEnabled=true;now=920;projection=nil
    assert(N.PreviewWarning() and card:IsShown(),"unrelated preview suppressed")
    prefs.notificationEnabled=false;N.Refresh();flush();Quiet()
    print("R03 match-ready freshness: PASS (queued/current/held, combat switch, exact seat identity, valid resume, stale drop, dedup and unrelated notices)")
end

-- C06 world previews use the ordinary queue without live evidence or audio
-- when Studio's Sync sounds is off. Qualification comes from an observed
-- own bracket win, not readiness or a historical projection on login.
do
    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;prefs.notificationSounds=true;prefs.personalRecordNotifications=true
    hud:Show();hud.scripts.OnShow();now=1000
    local audio=played
    local returns,cancels=0,0
    ns.OptionsPreview={WorldPreviewFinished=function(owner)assert(owner=="notification");returns=returns+1 end,
        WorldPreviewCancelled=function(owner)assert(owner=="notification");cancels=cancels+1 end}
    for _,state in ipairs({"update","placement","record","legendary","advancement"}) do
        assert(N.PreviewInGame(state,false) and card:IsShown())
        assert(played==audio and not N.PreviewInGame(state,false))
        expiry[#expiry].fn();flush();assert(not card:IsShown())
    end
    assert(returns==5 and cancels==0,"only completed in-game samples request a Studio return")
    assert(N.PreviewInGame("update",false) and card:IsShown())
    prefs.notificationEnabled=false;N.Refresh();flush()
    assert(returns==5 and cancels==1 and not card:IsShown(),"interrupted notification must not return")
    prefs.notificationEnabled=true;N.Refresh();flush()
    ns.OptionsPreview=nil
    combat=true;assert(not N.PreviewInGame("advancement",true));combat=false
    prefs.personalRecordNotifications=false;assert(not N.PreviewInGame("record",false));prefs.personalRecordNotifications=true
    local p={scope="TOURNAMENT",role="player",state="competing",event={id="milestone-test"},
        member={guid="A"},bracket={state="running",rounds={
            {{id="r1",a="A",b="B",state="done",winner="A"}},
            {{id="r2",a="A",b="C",state="ready"}},{{id="r3",a="D",b="E",state="waiting"}}}}}
    N.OnTournamentProgress(p,true);flush()
    assert(not card:IsShown(),"do not replay historical qualification")
    p.bracket.rounds[2][1].state="done";p.bracket.rounds[2][1].winner="A"
    N.OnTournamentProgress(p,true);flush();assert(card:IsShown(),"new confirmed qualification")
    local found=false
    for _,f in ipairs(frames) do if f.text=="Final qualified" then found=true end end
    assert(found)
    N.OnTournamentProgress(p,true);flush();assert(N.GetDiagnosticResources().queued==0)
    expiry[#expiry].fn();flush();assert(not card:IsShown())
    N.OnTournamentProgress(p,true);flush();assert(not card:IsShown())
    N.OnTournamentProgress(nil,false);flush()
    prefs.notificationEnabled=false;N.Refresh();flush()
    print("C06 milestone presentation: PASS (eight sample types, sound sync, eligibility, baseline and confirmed qualification deduplication)")
end

-- Ascension effects use a fixed pool per view. Inspect real renderer
-- regions at intermediate phases, then drive the actual live queue through
-- a mid-celebration combat interruption. No game state is written.
do
    local function IsFX(f)
        return f.texture and (f.texture:find("ProfileEffectGlow.tga",1,true)
            or f.texture:find("BoundaryHalo.tga",1,true)
            or f.texture:find("ProfileEffectSpark.tga",1,true)
            or f.texture:find("ProfileEffectArc.tga",1,true))
    end
    local function CountFX(first,last,asset)
        local n=0
        for i=first,last do
            local f=frames[i]
            if IsFX(f) and f:IsShown() and (not asset or f.texture:find(asset,1,true)) then n=n+1 end
        end
        return n
    end
    local first=#frames+1
    local sample=N.CreateEmbedded(UIParent)
    local last=#frames
    local function Rest()
        assert(CountFX(first,last)==0,"transient FX leaked")
    end
    assert(math.abs(N.GetPreviewDuration("promotion")-3.32)<.001)
    assert(math.abs(N.GetPreviewDuration("placement")-4.32)<.001)
    assert(math.abs(N.GetPreviewDuration("record")-2.12)<.001)
    assert(math.abs(N.GetPreviewDuration("legendary")-2.52)<.001)
    assert(math.abs(N.GetPreviewDuration("warning")-1.82)<.001)
    sample.Paint("promotion",.43)
    assert(CountFX(first,last,"ProfileEffectSpark.tga")==12)
    sample.Paint("placement",.43)
    assert(CountFX(first,last,"ProfileEffectSpark.tga")==16)
    sample.Paint("legendary",.43)
    assert(CountFX(first,last,"ProfileEffectSpark.tga")==16)
    sample.Paint("achievement",.43);Rest()
    sample.Paint("warning",.43);assert(CountFX(first,last)>0)
    sample.Paint("warning",1);Rest()
    prefs.reduceMotion=true;sample.Paint("warning",.45);Rest();prefs.reduceMotion=false
    sample.Paint("record",.60);assert(CountFX(first,last)>0)
    prefs.reduceMotion=true;sample.Paint("record",.61);Rest()
    prefs.reduceMotion=false
    sample.Paint("advancement",.55);assert(CountFX(first,last)>0)
    sample.scripts.OnHide(sample);Rest()
    local count=#frames
    for _=1,10 do
        for _,state in ipairs({"promotion","placement","record","legendary","advancement","warning"}) do
            sample.Paint(state,.45);sample.Paint(state,.72);sample.Paint(state,1);Rest()
        end
    end
    assert(#frames==count,"FX pool grows on replay")

    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;prefs.notificationSounds=true
    hud:Show();hud.scripts.OnShow();now=1100
    local value,stop=ns.Motion.Value,ns.Motion.Stop
    local pending={}
    ns.Motion.Value=function(key,from,to,seconds,apply)
        if seconds==1.8 or seconds==2.2 or seconds==3 or seconds==4 or seconds==1.5 then
            pending[key]={apply=apply,seconds=seconds,started=now}
        else value(key,from,to,seconds,apply) end
    end
    ns.Motion.Stop=function(key)pending[key]=nil;stop(key)end
    local function Phase(p)
        local key,t=next(pending)
        assert(key and t,"missing celebration tween")
        now=t.started+t.seconds*p
        t.apply(key,p)
    end
    assert(N.PreviewInGame("promotion",false) and card:IsShown())
    Phase(.46);assert(CountFX(1,first-1)>0)
    combat=true;fire("PLAYER_REGEN_DISABLED")
    assert(not card:IsShown() and CountFX(1,first-1)==0 and not next(pending))
    combat=false;fire("PLAYER_REGEN_ENABLED")
    assert(card:IsShown() and CountFX(1,first-1)==0 and not next(pending),"combat resume replayed FX")
    expiry[#expiry].fn();flush()
    assert(not card:IsShown())
    now=1120;assert(N.PreviewInGame("legendary",false))
    Phase(.46);assert(CountFX(1,first-1)>0)
    prefs.reduceMotion=true;N.Refresh()
    assert(CountFX(1,first-1)==0 and not next(pending))
    prefs.reduceMotion=false
    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;now=1140
    assert(N.PreviewInGame("warning",false) and card:IsShown())
    Phase(.25);assert(CountFX(1,first-1)>0)
    Phase(.50);Phase(.75)
    Phase(1);assert(CountFX(1,first-1)==0,"warning pulse did not settle")
    expiry[#expiry].fn();flush();assert(not card:IsShown())
    prefs.notificationEnabled=false;N.Refresh();flush()
    ns.Motion.Value=value;ns.Motion.Stop=stop
    assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
    print("C06 ascension FX: PASS (bounded pool, rarity, eight states, mid-animation reduced motion, combat cancellation and no replay)")
end

-- Idle result changes need no wake. A real queued or visible presentation
-- still gets exactly one deferred callback, even after scheduling fails.
do
    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;N.Refresh();flush()
    local after=C_Timer.After
    local baseline=N.GetDiagnosticResources().timers
    assert(not card:IsShown() and #timers==0)
    N.PresentationChanged(false);N.PresentationChanged(true)
    assert(#timers==0 and N.GetDiagnosticResources().timers==baseline,"enabled idle presentation must stay quiet")
    now=1150
    assert(N.PreviewInGame("promotion",false) and card:IsShown())
    baseline=N.GetDiagnosticResources().timers
    C_Timer.After=function()error("scheduler unavailable")end
    N.PresentationChanged(false)
    assert(#timers==0 and N.GetDiagnosticResources().timers==baseline,"failed scheduling releases the latch")
    C_Timer.After=after
    N.PresentationChanged(false);N.PresentationChanged(false)
    assert(#timers==1 and N.GetDiagnosticResources().timers==baseline+1)
    local callback=table.remove(timers,1)
    callback();callback()
    assert(card:IsShown() and #timers==0 and N.GetDiagnosticResources().timers==baseline)
    prefs.notificationEnabled=false;N.Refresh();flush()
    assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
end
print("Notification deferred callback ownership: PASS")

-- C18 custom clip duration changes only an accepted cue's card lifetime.
do
    local C=ns.NotificationContent
    assert(C.AudioBase(7,nil)==7 and C.AudioBase(7,2)==7 and C.AudioBase(7,9)==11)
    assert(C.AudioBase(7,math.huge)==7 and C.AudioBase(7,-1)==7 and C.AudioBase(7,100)==12)
    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;prefs.notificationSounds=true
    hud:Show();hud.scripts.OnShow()
    local originalPacks,originalPlay=ns.SoundPacks,PlaySoundFile
    local selected="notification:record"
    local custom="notification:duration_test"
    local rejected=false
    ns.SoundPacks={version=1,notifications={record={{key="duration_test",label="Duration test",duration=9}}}}
    PlaySoundFile=function(path,channel)
        if path:find("duration_test.ogg",1,true) then
            assert(channel=="SFX")
            if rejected then return false end
            played=played+1;lastPlayedPath=path;return true,played
        end
        return originalPlay(path,channel)
    end
    prefs[selected]=custom
    now=1200
    assert(N.PreviewInGame("record",true) and card:IsShown())
    local soundLimit,cardLimit=expiry[#expiry-1],expiry[#expiry]
    assert(soundLimit.seconds==9 and cardLimit.seconds==11)
    assert(ns.AudioPlayback.GetDiagnosticResources().timers==1)
    soundLimit.fn()
    assert(card:IsShown() and ns.AudioPlayback.GetDiagnosticResources().timers==0)
    cardLimit.fn();flush();assert(not card:IsShown())
    now=1220;rejected=true
    assert(N.PreviewInGame("record",true) and card:IsShown())
    assert(expiry[#expiry].seconds==7 and ns.AudioPlayback.GetDiagnosticResources().timers==0)
    expiry[#expiry].fn();flush();assert(not card:IsShown())
    now=1240;rejected=false
    assert(N.PreviewInGame("record",false) and card:IsShown())
    assert(expiry[#expiry].seconds==7 and ns.AudioPlayback.GetDiagnosticResources().timers==0)
    expiry[#expiry].fn();flush();assert(not card:IsShown())
    prefs[selected]=nil;ns.SoundPacks=originalPacks;PlaySoundFile=originalPlay
    prefs.notificationEnabled=false;N.Refresh();flush()
    print("C18 custom notice duration: PASS (accepted, rejected, muted, original timings)")
end

-- C37: quiet disabled presentation does not schedule result wake callbacks.
do
    prefs.notificationEnabled=false;N.Refresh();flush()
    local before,resources=#timers,N.GetDiagnosticResources().timers
    for i=1,20 do N.PresentationChanged(false);N.PresentationChanged(true) end
    assert(#timers==before and N.GetDiagnosticResources().timers==resources)
    prefs.notificationEnabled=true;N.Refresh()
end

-- Only native cycle-scoped boundary notices may bypass the combat gate.
do
    prefs.notificationEnabled=false;N.Refresh();flush()
    prefs.notificationEnabled=true;prefs.notificationOutOfBounds=true;prefs.boundaryEnabled=true
    prefs.notificationSounds=false
    hud:Show();hud.scripts.OnShow()
    local getSnapshot=ns.DuelDetection.GetSnapshot
    local cycle=911
    ns.DuelDetection.GetSnapshot=function()return {scope="LOCAL",state=duel,active=duel=="accepted" and {id=cycle} or nil}end
    -- Prior tournament fixtures intentionally replace GetNotice with a
    -- nil-returning stub. Use a fresh real producer for this isolated case.
    local previousUpdates=ns.UpdateNotices
    assert(loadfile(root.."Core/UpdateNotices.lua"))("DuelsReimagined",ns)
    now=1300;duel="idle";combat=false
    version="0.1.0";channel="release";snoozed=nil
    ns.PatchNotesData={{id="release-0.1.0",version="v0.1.0",demo=false}}
    pc(R("0.1.77","0.1.77"))
    assert(ns.UpdateNotices.GetNotice().version=="0.1.77","real producer fixture must be eligible")
    assert(card:IsShown() and card:GetHeight()==218 and liveGotIt:IsShown(),"ordinary update shown before combat")
    duel="accepted";combat=true;dc();fire("PLAYER_REGEN_DISABLED")
    assert(not card:IsShown(),"ordinary update blocked")
    local before=played
    N.SetBoundaryWarning(cycle+1);assert(not card:IsShown(),"wrong cycle cannot bypass combat")
    N.SetBoundaryWarning(cycle)
    assert(card:IsShown() and card:GetHeight()==86 and not liveGotIt:IsShown(),"live boundary warning uses shared compact card")
    local count=#expiry
    N.SetBoundaryWarning(cycle);dc();fire("PLAYER_REGEN_ENABLED")
    assert(card:IsShown() and #expiry==count and played==before,"no expiry timer or duplicate alert")
    assert(not N.PreviewWarning(),"ordinary warning previews remain blocked")
    N.SetBoundaryWarning(nil);assert(not card:IsShown(),"return clears warning immediately")
    N.SetBoundaryWarning(cycle);assert(card:IsShown(),"new crossing can show once")
    prefs.notificationOutOfBounds=false;N.Refresh();assert(not card:IsShown())
    N.SetBoundaryWarning(cycle);assert(not card:IsShown(),"specific preference prevents warning")
    prefs.notificationOutOfBounds=true;N.Refresh()
    N.SetBoundaryWarning(cycle);assert(card:IsShown())
    duel="idle";combat=false;dc();fire("PLAYER_REGEN_ENABLED")
    assert(card:IsShown() and played==before,"held update resumes without replay")
    assert(card:GetWidth()==410 and card:GetHeight()==218 and liveGotIt:IsShown(),"ordinary live card restored, no stale boundary warning")
    prefs.notificationEnabled=false;N.Refresh();flush()
    assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
    ns.DuelDetection.GetSnapshot=getSnapshot
    ns.UpdateNotices=previousUpdates
end
print("Native boundary notification: PASS (exact cycle, combat-only exception, independent disable, re-entry, held card, cleanup)")

-- No update buttons, duplicate, or combat bypass for the Level 3 transition.
do
    prefs.notificationEnabled=true
    combat=true;fire("PLAYER_REGEN_DISABLED")
    assert(N.RankedUnlocked() and not N.RankedUnlocked() and not card:IsShown())
    combat=false;fire("PLAYER_REGEN_ENABLED")
    local label=false
    for _,f in ipairs(frames) do if f.text=="Ranked unlocked" then label=true end end
    assert(card:IsShown() and label and not liveGotIt:IsShown() and not N.RankedUnlocked())
    prefs.notificationEnabled=false;N.Refresh();flush()
    assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
end
print("Duel Level unlock: PASS (one notice, combat hold, shared cleanup)")

-- Retire only old run/cycle IDs. A late repeat cannot start a second popup.
do
    prefs.notificationEnabled=true;N.Refresh()
    assert(not N.EmitRecordNotice({id="quiet",before={streak=3},after={streak=4}},false))
    prefs.recordFrequency="all";prefs.noticeDuration="short";now=now+10
    assert(N.EmitRecordNotice({id="low",before={streak=2},after={streak=3}},false))
    assert(expiry[#expiry].seconds==5 and N.SampleReadingTime("record")==5)
    assert(N.EmitRecordNotice({id="waiting",before={streak=3},after={streak=4}},false))
    prefs.recordFrequency="off";N.Refresh()
    assert(not card:IsShown() and N.GetDiagnosticResources().queued==0)
    assert(not N.EmitRecordNotice({id="muted",before={streak=4},after={streak=5}},false))
    prefs.recordFrequency="five";prefs.noticeDuration="extended";now=now+10
    assert(N.EmitRecordNotice({id="cross",before={dailyDuels=4},after={dailyDuels=6}},false))
    assert(expiry[#expiry].seconds==10 and N.SampleReadingTime("record")==10)
    expiry[#expiry].fn();flush()
    prefs.noticeDuration="normal";prefs.achievementNotices=false
    assert(not N.PreviewInGame("achievement",false) and not card:IsShown())
    prefs.achievementNotices=true
    assert(N.PreviewInGame("achievement",false) and card:IsShown())
    prefs.achievementNotices=false;N.Refresh();assert(not card:IsShown())
    prefs.achievementNotices=true
    local notice={before={streak=4},after={streak=5}}
    for i=1,130 do
        now=now+6;notice.id="run-1:"..i
        assert(N.EmitRecordNotice(notice,false) and card:IsShown())
        expiry[#expiry].fn();flush()
    end
    notice.id="run-1:1";assert(not N.EmitRecordNotice(notice,false))
    notice.id="run-1:130";assert(not N.EmitRecordNotice(notice,false))
    -- A second record hits the live sound throttle, then a quick duel
    -- interrupts it. Only the resumed card may play its delayed cue.
    prefs.notificationSounds=true;prefs.personalRecordNotificationSound="achievement"
    now=now+10;notice.id="run-1:131"
    local before=played
    assert(N.EmitRecordNotice(notice,false) and played==before+1)
    notice.id="run-1:132";assert(N.EmitRecordNotice(notice,false))
    now=now+1;expiry[#expiry].fn();flush()
    assert(card:IsShown() and played==before+1)
    local stale=expiry[#expiry-1]
    assert(stale.seconds>3 and stale.seconds<3.2)
    duel="accepted";dc()
    assert(stale.cancelled and not card:IsShown())
    now=now+1;duel="idle";dc()
    stale.fn();assert(played==before+1)
    local resumed=expiry[#expiry-1]
    now=now+resumed.seconds;resumed.fn()
    assert(played==before+2 and lastPlayedPath:find("Record.mp3",1,true))
    expiry[#expiry].fn();flush()
    assert(not card:IsShown() and N.GetDiagnosticResources().timers==0)
end
