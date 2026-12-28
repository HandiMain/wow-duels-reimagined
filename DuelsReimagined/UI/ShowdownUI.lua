local _,ns=...
local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Fmt(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
-- The approved preview and live projections share one renderer.
-- ShowdownSession owns every live action and all network / result state.
local U={};ns.ShowdownUI=U
local S,C=ns.Style,ns.Style.color
local root,fields,stage,widget,bestOf,expires,timer,unsubscribe
local livePanel,liveBoard,liveKey,dismissed
local finaleKey
local HideLive
local function SafeRead(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v)
        if not good or secret then return nil end
    end
    return v
end
local function Safe()
    local d=ns.DuelDetection.GetSnapshot()
    if not ns.Client.IsSupported() then return false,"Showdown preview is unavailable on this client." end
    if SafeRead(InCombatLockdown)~=false or not d or d.state~="idle" or d.active or d.challenge then
        return false,"Finish combat or your duel first."
    end
    if ns.DuelHUD and ns.DuelHUD.IsInstanceHidden and ns.DuelHUD.IsInstanceHidden() then return false,"Leave the instance or enable its Duel Widget visibility." end
    if (ns.DuelHUD and ns.DuelHUD.IsTournamentHUDActive and ns.DuelHUD.IsTournamentHUDActive())
        or (ns.TournamentSession and ns.TournamentSession.IsActive and ns.TournamentSession.IsActive())
        or (ns.TournamentRegistration and ns.TournamentRegistration.PreviewHasBracket and ns.TournamentRegistration.PreviewHasBracket()) then
        return false,"Close the active tournament or tournament preview first."
    end
    if (ns.TournamentHUD and ns.TournamentHUD.IsEditing()) or (ns.EditMode and ns.EditMode.IsActive()) then return false,"Exit Edit Mode first." end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive() then return false,"Close the competitive data preview first." end
    if ns.ShowdownSession and ns.ShowdownSession.IsEngaged() then return false,"Finish the current Showdown first." end
    return true
end
local events=CreateFrame("Frame")
local function StopTimer()if timer then timer:Cancel();timer=nil end end
function U.IsActive()return stage~=nil end
function U.WidgetProjection()
    if stage=="widget" and widget and Safe() then
        return {guid="SIMULATED",name="Gåsens",canRematch=true,showdown=true,preview=true,reason="Compatible addon · preview"}
    end
end
function U.Stop(quiet)
    if not stage then return end
    local repaint=widget
    stage=nil;widget=nil;expires=nil
    StopTimer()
    if unsubscribe then unsubscribe();unsubscribe=nil end
    events:UnregisterAllEvents()
    if root then ns.Motion.Stop(root);root:Hide();root:SetAlpha(1)end
    if ns.TournamentHUD and ns.TournamentHUD.HideShowdownPreview then ns.TournamentHUD.HideShowdownPreview()end
    if ns.DuelCountdown and ns.DuelCountdown.CancelShowdownPreview then ns.DuelCountdown.CancelShowdownPreview()end
    if ns.DuelResult and ns.DuelResult.CancelShowdownFinale then ns.DuelResult.CancelShowdownFinale() end
    if repaint and not quiet and ns.DuelHUD then ns.DuelHUD.Refresh()end
end
events:SetScript("OnEvent",function()U.Stop()end)
local function At(f,parent,x,y,w,h)
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Text(parent,x,y,w,h,size,color)
    local f=S.Text(parent,"",size,color)
    f:SetJustifyH("CENTER");f:SetWordWrap(false);At(f,parent,x,y,w,h)
    if S.ConstrainText then S.ConstrainText(f,w,h,9)end
    return f
end
local function Bar(parent,x,y,w)
    local t=parent:CreateTexture(nil,"ARTWORK");At(t,parent,x,y,w,1);t:SetColorTexture(.55,.35,.16,.9)
end
local function Icon(parent,x,y,class)
    local f=CreateFrame("Frame",nil,parent);At(f,parent,x,y,44,44)
    S.Plate(f,"shellCopper",{corner=9})
    local t=f:CreateTexture(nil,"ARTWORK");At(t,f,4,4,36,36)
    f.icon=t
    local path="Interface\\Icons\\ClassIcon_"..class
    if not SetPortraitToTexture or not pcall(SetPortraitToTexture,t,path)then t:SetTexture(path)end
    return f
end
local function Build()
    if root then return end
    root=CreateFrame("Frame","DuelsReimaginedShowdownPreview",UIParent)
    root:SetSize(550,340);root:SetPoint("CENTER",UIParent,"CENTER",0,10)
    root:SetFrameStrata("DIALOG");root:SetClampedToScreen(true);root:EnableMouse(true);root:Hide()
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Showdown preview",root)end
    S.Fill(root,{.055,.043,.033,.98},"BACKGROUND")
    S.Plate(root,"shellCopper",{corner=20,layer="ARTWORK"})
    local glow=root:CreateTexture(nil,"ARTWORK")
    glow:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelCountdownEffects.tga")
    glow:SetTexCoord(.5,1,0,1);glow:SetBlendMode("ADD");glow:SetVertexColor(.85,.49,.15,.38)
    At(glow,root,70,20,410,105)
    local emblem=root:CreateTexture(nil,"OVERLAY")
    emblem:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDArt.png")
    emblem:SetTexCoord(410.5/512,439.5/512,.5/512,29.5/512)
    At(emblem,root,251,8,48,48)
    fields={}
    fields.heading=Text(root,20,47,510,26,23,C.gold)
    fields.format=Text(root,20,75,510,18,12,C.pale)
    Bar(root,26,97,498)
    fields.leftIcon=Icon(root,36,108,"PRIEST");fields.rightIcon=Icon(root,470,108,"WARRIOR")
    fields.left=Text(root,84,108,130,44,18,C.pale)
    fields.right=Text(root,336,108,130,44,18,C.pale)
    fields.score=Text(root,209,102,132,52,32,C.gold)
    Bar(root,26,160,498)
    fields.detail=Text(root,20,166,510,23,14,C.pale)
    fields.chips={}
    for i=1,5 do
        local f=CreateFrame("Frame",nil,root);At(f,root,112+(i-1)*67,196,58,40)
        S.Fill(f,{.11,.08,.045,.95},"BACKGROUND");S.Plate(f,"dark",{corner=7})
        local name=Text(f,0,0,58,16,10,C.muted);name:SetText(Fmt("ROUND %d",i))
        local result=Text(f,0,15,58,23,12,C.text)
        fields.chips[i]={frame=f,result=result}
    end
    fields.line1=Text(root,20,195,510,20,13,C.text)
    fields.line2=Text(root,20,217,510,20,13,C.muted)
    fields.line3=Text(root,20,241,510,20,12,C.pale)
    fields.progress=CreateFrame("StatusBar",nil,root)
    At(fields.progress,root,85,263,380,5)
    fields.progress:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    fields.progress:SetStatusBarColor(.82,.53,.18,1);fields.progress:SetMinMaxValues(0,30)
    fields.primary=S.Action(root,"Accept","footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    fields.secondary=S.Action(root,"Decline","footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    At(fields.primary,root,95,278,170,32);At(fields.secondary,root,285,278,170,32)
    fields.label=Text(root,20,315,510,16,10,C.muted)
    fields.label:SetText(Tr("SOLO PREVIEW - SIMULATED · no duel or peer data"))
end
local function Buttons(a,fn,b,other)
    fields.primary.label:SetText(Tr(a));fields.primary:SetScript("OnClick",fn)
    fields.secondary.label:SetText(Tr(b));fields.secondary:SetScript("OnClick",other or function()U.Stop()end)
    fields.primary:SetShown(true);fields.primary:SetEnabled(fn~=nil);fields.secondary:SetShown(true);fields.secondary:SetEnabled(true)
end
local function PaintIcon(f,class)
    local path=type(class)=="string" and class:match("^[A-Z]+$") and "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark"
    if not SetPortraitToTexture or not pcall(SetPortraitToTexture,f.icon,path)then f.icon:SetTexture(path)end
end
local function Scoreboard(score,opponentScore,round,status)
    if not ns.TournamentHUD or not ns.TournamentHUD.ShowShowdownPreview then return false end
    return ns.TournamentHUD.ShowShowdownPreview(bestOf,score,opponentScore,round,status)
end
local function ArmExpiry()
    StopTimer()
    if not expires then return end
    local now=SafeRead(GetTime)
    if type(now)~="number" or not Safe() then U.Stop();return end
    local remaining=math.max(0,math.ceil(expires-now))
    fields.line3:SetText(Fmt("Invitation expires in %d seconds",remaining))
    fields.progress:SetValue(remaining)
    if remaining==0 then U.Stop();return end
    if C_Timer and C_Timer.NewTimer then timer=C_Timer.NewTimer(1,function()timer=nil;ArmExpiry()end)end
end
local function ShowPanel(kind)
    Build()
    PaintIcon(fields.leftIcon,"PRIEST");PaintIcon(fields.rightIcon,"WARRIOR")
    fields.label:SetText(Tr("SOLO PREVIEW - SIMULATED · no duel or peer data"))
    fields.left:SetText("Test Priest");fields.right:SetText("Gåsens")
    fields.format:SetText(Fmt("BEST OF %d  ·  UNRANKED",bestOf))
    fields.line1:Show();fields.line2:Show();fields.line3:Show();fields.progress:Hide()
    for _,chip in ipairs(fields.chips)do chip.frame:Hide()end
    if kind=="invite" then
        fields.heading:SetText(Tr("SHOWDOWN INVITATION"))
        fields.score:SetText("VS");fields.detail:SetText(Fmt("%s has challenged you!","Gåsens"))
        fields.line1:SetText(Fmt("First to %d victories · both players use the addon",(bestOf+1)/2))
        fields.line2:SetText(Tr("A new series begins at 0 - 0"))
        fields.progress:Show()
        local now=SafeRead(GetTime);if type(now)=="number" then expires=now+30;ArmExpiry()else fields.line3:SetText(Tr("Invitation timer unavailable"))end
        Buttons("Accept",function()U.Preview("prepare",bestOf)end,"Decline")
    elseif kind=="prepare" then
        local score,other,round=bestOf==5 and 2 or 1,1,bestOf==5 and 4 or 3
        Scoreboard(score,other,round,score==other and "FINAL SHOWDOWN" or "MATCH POINT")
        fields.heading:SetText(Fmt("PREPARE FOR ROUND %d",round))
        fields.score:SetText(score.." - "..other);fields.detail:SetText(Fmt("Round %d complete",round-1))
        fields.line1:SetText("|cff99e079You: Ready|r     |cffffc56bGåsens: Preparing...|r")
        fields.line2:SetText(Tr("Sample preparation status · no live buff inspection"))
        fields.line3:SetText(Tr("Both players must confirm before the next duel."))
        Buttons("Ready / preview round",function()
            local ok,why=U.Preview("countdown",bestOf)
            if not ok and ns.Feedback then ns.Feedback.Toast(why or "Countdown unavailable.",root) end
        end,"Leave preview")
    else
        local won=kind=="victory"
        local score,other=(bestOf+1)/2,1
        fields.heading:SetText(won and ("|cffffd987"..Tr("VICTORY").."|r") or ("|cffe28c83"..Tr("DEFEAT").."|r"))
        fields.score:SetText(won and (score.." - "..other) or (other.." - "..score))
        fields.detail:SetText(Tr("SHOWDOWN RESULT · ROUND TIMELINE"))
        fields.line1:Hide();fields.line2:Hide()
        local outcomes=bestOf==5 and {"Win","Loss","Win","Win"} or {"Win","Loss","Win"}
        for i,chip in ipairs(fields.chips)do
            chip.frame:SetShown(i<=bestOf)
            local value=outcomes[i]
            if value and not won then value=value=="Win" and "Loss" or "Win"end
            chip.result:SetText(value and (value=="Win" and ("|cff9fe57d"..Tr("WIN").."|r") or ("|cfff17a70"..Tr("LOSS").."|r")) or "—")
        end
        fields.line3:SetText(Tr("Damage / healing: not observed in preview"))
        Buttons("Rematch series",function()U.Preview("invite",bestOf)end,"Close")
    end
    if stage~=kind then return end
    root:SetAlpha(1);root:Show()
    if not ns.Settings.Get("reduceMotion") then root:SetAlpha(0);ns.Motion.Fade(root,1,.20)end
end
function U.Preview(kind,best)
    local safe,reason=Safe()
    if not safe then return false,reason end
    kind=kind or "widget";best=best==3 and 3 or 5
    if kind~="widget" and kind~="invite" and kind~="prepare" and kind~="scoreboard" and kind~="countdown" and kind~="victory" and kind~="defeat" then return false,"Unknown Showdown preview."end
    if kind=="widget" and (not ns.Settings.Get("duelHUDEnabled") or ns.DuelHUD.IsFolded())then return false,"Show and unfold the Duel Widget first."end
    local repaint=widget
    if HideLive then HideLive()end
    U.Stop(true);stage=kind;bestOf=best
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA"})do pcall(events.RegisterEvent,events,event)end
    unsubscribe=ns.DuelDetection.Subscribe(function(d)if d.state~="idle" or d.active or d.challenge then U.Stop()end end)
    if kind=="widget" then
        widget=true
        if not ns.DuelHUD.BeginShowdownWidgetPreview or not ns.DuelHUD.BeginShowdownWidgetPreview() then
            U.Stop(true);return false,"The Duel Widget could not display the Showdown preview."
        end
        return true
    end
    if repaint then ns.DuelHUD.Refresh()end
    if kind=="scoreboard" or kind=="countdown" then
        local score,round=best==5 and 2 or 1,best==5 and 4 or 3
        if not Scoreboard(score,1,round,score==1 and "FINAL SHOWDOWN" or "MATCH POINT")then U.Stop();return false,"Scoreboard unavailable."end
        if kind=="countdown" then
            local function Finished()
                if stage=="countdown" and Safe() then U.Preview("victory",best) end
            end
            if not ns.Settings.GetCountdown("showdown","duelCountdownVisual") then
                return U.Preview("victory",best)
            end
            local ok,why=ns.DuelCountdown.PreviewShowdown(round,Finished)
            if not ok then U.Stop();return false,why end
        end
    elseif kind=="victory" or kind=="defeat" then
        local R=ns.DuelResult
        local function Recap()
            if stage==kind and Safe() then ShowPanel(kind) end
        end
        if not R or not R.PreviewShowdownFinale or not R.PreviewShowdownFinale(kind=="victory" and "won" or "lost",best,Recap) then Recap() end
    else ShowPanel(kind)end
    return true
end
-- Live presentation never uses the sample names, health or round results.
local liveEvents=CreateFrame("Frame")
local boardEvents={"UNIT_HEALTH","UNIT_MAXHEALTH","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UPDATE_MOUSEOVER_UNIT","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}
local function SetBoard(on)
    if on==liveBoard then return end
    liveBoard=on
    liveEvents:UnregisterAllEvents()
    if on then
        for _,event in ipairs(boardEvents)do pcall(liveEvents.RegisterEvent,liveEvents,event)end
    elseif ns.TournamentHUD and ns.TournamentHUD.HideShowdownLive then ns.TournamentHUD.HideShowdownLive()end
end
liveEvents:SetScript("OnEvent",function(_,event,unit)
    if not liveBoard then return end
    if event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
        if type(unit)=="string" and (type(issecretvalue)~="function" or not issecretvalue(unit)) then ns.TournamentHUD.RefreshObservedHealth(unit)end
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then ns.TournamentHUD.Relayout()
    else ns.TournamentHUD.RefreshObservedHealth()end
end)
HideLive=function()
    if finaleKey and ns.DuelResult and ns.DuelResult.CancelShowdownFinale then ns.DuelResult.CancelShowdownFinale() end
    finaleKey=nil
    if livePanel and root then ns.Motion.Stop(root);root:Hide();root:SetAlpha(1)end
    livePanel=nil;liveKey=nil;SetBoard(false)
end
local liveLabels={
    incoming="Showdown invitation",offered="Invitation sent",accepting="Confirming invitation",
    preparing="Prepare for the next round",arming="Confirming readiness",armed="Ready to duel",
    fighting="Duel in progress",confirming="Confirming round result",paused="Showdown paused",
    complete="Showdown complete",ended="Showdown ended",disputed="Result disputed"
}
local reasons={
    peer_not_reachable="Opponent connection lost.",message_unavailable="The game could not send a message.",
    peer_not_confirmed="Opponent confirmation timed out.",connection_unavailable="Communication unavailable.",
    conflicting_results="The two clients reported different results.",different_duel="A different duel was observed.",
    result_not_confirmed="The result could not be confirmed.",round_not_confirmed="The assigned round could not be confirmed.",
    challenge_not_accepted="The duel request was not accepted.",world_transition="You changed areas.",
    communication_disabled="Showdown communication is disabled.",opponent_left="Your opponent left the series.",
    left_series="You left the series.",declined="The invitation was declined.",invitation_expired="The invitation expired.",
    unsafe_recovery="This round cannot be safely resumed.",not_ready="Both players must be ready.",
    checking_compatibility="Checking your opponent's addon. Try again after confirmation.",
    select_previous_opponent="Select your previous opponent.",select_previous_opponent_in_range="Select your opponent and move into duel range.",
    waiting_for_opponent="Waiting for your opponent.",finish_duel_first="Finish combat or your duel first."
}
local function CallAction(name,id,...)
    local L=ns.ShowdownSession
    local s=L and L.GetSnapshot()
    if not s or s.id~=id or not L[name] then return end
    local ok,why=L[name](...)
    if not ok and ns.Feedback then ns.Feedback.Toast(Tr(reasons[why] or "Showdown action unavailable."),root)end
end
local function Status(s)
    if s.state=="fighting" then
        if s.score==s.needed-1 and s.opponentScore==s.needed-1 then return "FINAL SHOWDOWN"end
        if s.score==s.needed-1 or s.opponentScore==s.needed-1 then return "MATCH POINT"end
    end
    return liveLabels[s.state] or "Showdown"
end
local function Dismiss(s)
    dismissed=s.id..":"..s.state
    HideLive()
end
function U.TickLive(s)
    if not livePanel or not fields or not root:IsShown() or not s or not s.id then return end
    if s.state=="incoming" or s.state=="offered" or s.state=="accepting" then
        local now=SafeRead(GetTime)
        if type(now)=="number" and type(s.deadline)=="number" then
            local remaining=math.max(0,math.ceil(s.deadline-now))
            fields.line3:SetText(Fmt("Invitation expires in %d seconds",remaining))
            fields.progress:SetValue(math.min(30,remaining))
        end
    end
end
function U.RefreshLive(s)
    if stage then return end
    local L=ns.ShowdownSession
    if not L or not L.IsEnabled() or not s or s.scope~="SHOWDOWN" or not s.id or not s.peer or not s.me
        or not ns.Settings.Get("duelHUDEnabled") or (ns.DuelHUD and ns.DuelHUD.IsInstanceHidden())
        or (ns.DuelHUD and ns.DuelHUD.IsTournamentHUDActive())
        or (ns.TournamentSession and ns.TournamentSession.IsActive())
        or (ns.TournamentRegistration and ns.TournamentRegistration.PreviewHasBracket())
        or (ns.TournamentHUD and ns.TournamentHUD.IsEditing())
        or (ns.CompetitivePreview and ns.CompetitivePreview.IsActive())
        or (ns.EditMode and ns.EditMode.IsActive()) then HideLive();return end
    local key=s.id..":"..s.state
    if dismissed==key then HideLive();return end
    local d=ns.DuelDetection.GetSnapshot()
    local combat=SafeRead(InCombatLockdown)~=false
    local duel=d.active or d.challenge
    local assigned=duel and duel.duelMode=="showdown" and duel.showdownSession==s.id
    local board=(s.state=="preparing" or s.state=="arming" or s.state=="armed" or s.state=="fighting" or s.state=="confirming" or s.state=="paused")
        and (not combat and not duel or assigned)
    if board and ns.TournamentHUD.ShowShowdownLive(s,Status(s)) then SetBoard(true)else SetBoard(false)end
    if (combat and s.state~="complete") or duel or s.state=="fighting" or s.state=="confirming" then
        if livePanel and root then root:Hide()end;livePanel=nil;liveKey=nil;return
    end
    local R=ns.DuelResult
    if s.state=="complete" and R and R.ShowShowdownFinale then
        if finaleKey==key and R.IsShowdownFinaleVisible() then return end
        if finaleKey~=key then
            local function Recap()
                if finaleKey==key then U.RefreshLive(L.GetSnapshot()) end
            end
            finaleKey=key
            if R.ShowShowdownFinale(Recap) then
                if root then ns.Motion.Stop(root);root:Hide() end
                livePanel=nil;liveKey=nil
                return
            end
        end
    elseif finaleKey then
        if R and R.CancelShowdownFinale then R.CancelShowdownFinale() end
        finaleKey=nil
    end
    if combat then HideLive();return end
    Build()
    if s.state=="preparing" or s.state=="arming" or s.state=="armed" then
        key=s.id..":ready:"..tostring(s.round)
    end
    local changed=liveKey~=key
    livePanel=true;liveKey=key
    PaintIcon(fields.leftIcon,s.me.class);PaintIcon(fields.rightIcon,s.peer.class)
    fields.left:SetText(s.me.name or Tr("You"));fields.right:SetText(s.peer.name or Tr("Opponent"))
    fields.heading:SetText(Tr((liveLabels[s.state] or "Showdown"):upper()))
    fields.format:SetText(Fmt("BEST OF %d  ·  UNRANKED",s.bestOf))
    fields.score:SetText(s.score.." - "..s.opponentScore)
    fields.detail:SetText(Fmt("Round %d · First to %d",s.round,s.needed))
    fields.line1:Show();fields.line2:Show();fields.line3:Show();fields.progress:Hide()
    fields.line1:SetText("");fields.line2:SetText("");fields.line3:SetText("")
    fields.label:SetText(Tr("UNRANKED · no series rewards"))
    for _,chip in ipairs(fields.chips)do chip.frame:Hide()end
    local function Act(name,...)local args={...};return function()CallAction(name,s.id,unpack(args))end end
    if s.state=="incoming" or s.state=="offered" or s.state=="accepting" then
        fields.score:SetText("0 - 0")
        fields.detail:SetText(s.state=="incoming" and Fmt("%s has challenged you!",s.peer.name) or Tr("Waiting for mutual confirmation"))
        fields.line1:SetText(Tr("Both players use compatible versions of Duels Reimagined."))
        fields.line2:SetText(Tr("A new series begins at 0 - 0"))
        fields.progress:Show();U.TickLive(s)
        if s.state=="incoming" then Buttons("Accept",Act("Accept"),"Decline",Act("Decline"))
        else Buttons("Waiting…",nil,"Cancel",Act("Leave"))end
    elseif s.state=="preparing" or s.state=="arming" or s.state=="armed" then
        fields.line1:SetText((s.ready and "|cff99e079"..Tr("You: Ready") or "|cffffc56b"..Tr("You: Preparing")).."|r     "..(s.peerReady and "|cff99e079"..Tr("Opponent: Ready") or "|cffffc56b"..Tr("Opponent: Preparing")).."|r")
        fields.line2:SetText(Tr("Use the preparation checks in the Duel Widget."))
        if s.state=="arming" then
            fields.line3:SetText(Tr("Waiting for your opponent's confirmation."))
            Buttons("Waiting…",nil,"Leave series",Act("Leave"))
        elseif s.state=="armed" then
            fields.line3:SetText(Tr(s.initiator and "Select your opponent and start the duel." or "Accept the normal Blizzard duel request when it arrives."))
            Buttons(s.initiator and "Start duel" or "Waiting for duel",s.initiator and Act("StartRound") or nil,"Leave series",Act("Leave"))
        elseif not s.ready then
            fields.line3:SetText(Tr("Confirm when you are ready for this round."))
            Buttons("Ready",Act("Ready"),"Leave series",Act("Leave"))
        elseif s.peerReady and s.initiator then
            fields.line3:SetText(Tr("Both ready. Confirming the round…"))
            Buttons("Waiting…",nil,"Leave series",Act("Leave"))
        else
            fields.line3:SetText(Tr("Waiting for your opponent."))
            Buttons("Ready",nil,"Leave series",Act("Leave"))
        end
    elseif s.state=="paused" or s.state=="disputed" or s.state=="ended" then
        fields.detail:SetText(Tr(reasons[s.reason] or "The series cannot continue yet."))
        fields.line1:SetText(Tr("Last agreed score preserved."))
        fields.line2:SetText(Tr("No additional round is awarded."))
        if s.state=="paused" then
            fields.line3:SetText(Tr(s.recoverable and "Reconnect and confirm the same score to resume." or "This round cannot be safely resumed."))
            Buttons(s.recovering and "Reconnecting…" or "Resume",s.recoverable and not s.recovering and Act("Resume") or nil,"Leave series",Act("Leave"))
        else Buttons("Close",function()Dismiss(s)end,"Close",function()Dismiss(s)end);fields.secondary:Hide()end
    elseif s.state=="complete" then
        local won=s.score==s.needed
        fields.heading:SetText(won and ("|cffffd987"..Tr("VICTORY").."|r") or ("|cffe28c83"..Tr("DEFEAT").."|r"))
        fields.detail:SetText(Tr("SHOWDOWN RESULT · ROUND TIMELINE"))
        fields.line1:Hide();fields.line2:Hide()
        for i,chip in ipairs(fields.chips)do
            chip.frame:SetShown(i<=s.bestOf)
            local row=s.rounds[i]
            chip.result:SetText(row and (row.outcome=="won" and ("|cff9fe57d"..Tr("WIN").."|r") or ("|cfff17a70"..Tr("LOSS").."|r")) or "—")
        end
        fields.line3:SetText(Tr("Both local duel observations agree · unranked"))
        Buttons("Rematch series",Act("Invite",s.peer.guid,s.bestOf),"Close",function()Dismiss(s)end)
    else HideLive();return end
    if changed then
        root:SetAlpha(1);root:Show()
        if not ns.Settings.Get("reduceMotion") then root:SetAlpha(0);ns.Motion.Fade(root,1,.20)end
    else root:Show()end
    U.TickLive(s)
end
function U.GetDiagnosticResources()
    return {subscriptions=(unsubscribe and 1 or 0)+(liveBoard and 1 or 0),timers=timer and 1 or 0,previews=stage and 1 or 0}
end
