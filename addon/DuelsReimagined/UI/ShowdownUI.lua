local _,ns=...
-- Explicit local previews. No native challenges, peer sends, detector events,
-- persistence, achievements or rank writes are reachable from this renderer.
local U={};ns.ShowdownUI=U
local S,C=ns.Style,ns.Style.color
local root,fields,stage,widget,bestOf,expires,timer,unsubscribe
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
    return ns.Client.IsSupported() and SafeRead(InCombatLockdown)==false and d.state=="idle" and not d.active and not d.challenge
        and not (ns.DuelHUD and ns.DuelHUD.IsInstanceHidden and ns.DuelHUD.IsInstanceHidden())
        and not (ns.DuelHUD and ns.DuelHUD.IsTournamentHUDActive and ns.DuelHUD.IsTournamentHUDActive())
        and not (ns.TournamentSession and ns.TournamentSession.IsActive and ns.TournamentSession.IsActive())
        and not (ns.TournamentRegistration and ns.TournamentRegistration.PreviewHasBracket and ns.TournamentRegistration.PreviewHasBracket())
        and not (ns.TournamentHUD and ns.TournamentHUD.IsEditing())
        and not (ns.CompetitivePreview and ns.CompetitivePreview.IsActive())
        and not (ns.EditMode and ns.EditMode.IsActive())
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
    local repaint=widget
    stage=nil;widget=nil;expires=nil
    StopTimer()
    if unsubscribe then unsubscribe();unsubscribe=nil end
    events:UnregisterAllEvents()
    if root then ns.Motion.Stop(root);root:Hide();root:SetAlpha(1)end
    if ns.TournamentHUD and ns.TournamentHUD.HideShowdownPreview then ns.TournamentHUD.HideShowdownPreview()end
    if ns.DuelCountdown and ns.DuelCountdown.CancelShowdownPreview then ns.DuelCountdown.CancelShowdownPreview()end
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
        local name=Text(f,0,0,58,16,10,C.muted);name:SetText("ROUND "..i)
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
    local label=Text(root,20,315,510,16,10,C.muted)
    label:SetText("SOLO PREVIEW - SIMULATED · no duel or peer data")
end
local function Buttons(a,fn,b,other)
    fields.primary.label:SetText(a);fields.primary:SetScript("OnClick",fn)
    fields.secondary.label:SetText(b);fields.secondary:SetScript("OnClick",other or function()U.Stop()end)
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
    fields.line3:SetText("Invitation expires in "..remaining.." seconds")
    fields.progress:SetValue(remaining)
    if remaining==0 then U.Stop();return end
    if C_Timer and C_Timer.NewTimer then timer=C_Timer.NewTimer(1,function()timer=nil;ArmExpiry()end)end
end
local function ShowPanel(kind)
    Build()
    fields.left:SetText("Test Priest");fields.right:SetText("Gåsens")
    fields.format:SetText("BEST OF "..bestOf.."  ·  UNRANKED")
    fields.line1:Show();fields.line2:Show();fields.line3:Show();fields.progress:Hide()
    for _,chip in ipairs(fields.chips)do chip.frame:Hide()end
    if kind=="invite" then
        fields.heading:SetText("SHOWDOWN INVITATION")
        fields.score:SetText("VS");fields.detail:SetText("Gåsens has challenged you!")
        fields.line1:SetText("First to "..((bestOf+1)/2).." victories · both players use the addon")
        fields.line2:SetText("A new series begins at 0 - 0")
        fields.progress:Show()
        local now=SafeRead(GetTime);if type(now)=="number" then expires=now+30;ArmExpiry()else fields.line3:SetText("Invitation timer unavailable")end
        Buttons("Accept",function()U.Preview("prepare",bestOf)end,"Decline")
    elseif kind=="prepare" then
        local score,other,round=bestOf==5 and 2 or 1,1,bestOf==5 and 4 or 3
        Scoreboard(score,other,round,score==other and "FINAL SHOWDOWN" or "MATCH POINT")
        fields.heading:SetText("PREPARE FOR ROUND "..round)
        fields.score:SetText(score.." - "..other);fields.detail:SetText("Round "..(round-1).." complete")
        fields.line1:SetText("|cff99e079You: Ready|r     |cffffc56bGåsens: Preparing...|r")
        fields.line2:SetText("Sample preparation status · no live buff inspection")
        fields.line3:SetText("Both players must confirm before the next duel.")
        Buttons("Ready / preview round",function()U.Preview("countdown",bestOf)end,"Leave preview")
    else
        local won=kind=="victory"
        local score,other=(bestOf+1)/2,1
        fields.heading:SetText(won and "|cffffd987VICTORY|r" or "|cffe28c83DEFEAT|r")
        fields.score:SetText(won and (score.." - "..other) or (other.." - "..score))
        fields.detail:SetText("SHOWDOWN RESULT · ROUND TIMELINE")
        fields.line1:Hide();fields.line2:Hide()
        local outcomes=bestOf==5 and {"Win","Loss","Win","Win"} or {"Win","Loss","Win"}
        for i,chip in ipairs(fields.chips)do
            chip.frame:SetShown(i<=bestOf)
            local value=outcomes[i]
            if value and not won then value=value=="Win" and "Loss" or "Win"end
            chip.result:SetText(value and (value=="Win" and "|cff9fe57dWIN|r" or "|cfff17a70LOSS|r") or "—")
        end
        fields.line3:SetText("Damage / healing: not observed in preview")
        Buttons("Rematch series",function()U.Preview("invite",bestOf)end,"Close")
    end
    if stage~=kind then return end
    root:SetAlpha(1);root:Show()
    if not ns.Settings.Get("reduceMotion") then root:SetAlpha(0);ns.Motion.Fade(root,1,.20)end
end
function U.Preview(kind,best)
    if not Safe() then return false,"Finish combat, your duel or the current preview first."end
    kind=kind or "widget";best=best==3 and 3 or 5
    if kind~="widget" and kind~="invite" and kind~="prepare" and kind~="scoreboard" and kind~="countdown" and kind~="victory" and kind~="defeat" then return false,"Unknown Showdown preview."end
    if kind=="widget" and (not ns.Settings.Get("duelHUDEnabled") or ns.DuelHUD.IsFolded())then return false,"Show and unfold the Duel Widget first."end
    local repaint=widget
    U.Stop(true);stage=kind;bestOf=best
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA"})do pcall(events.RegisterEvent,events,event)end
    unsubscribe=ns.DuelDetection.Subscribe(function(d)if d.state~="idle" or d.active or d.challenge then U.Stop()end end)
    if kind=="widget" then widget=true;ns.DuelHUD.Refresh();return true end
    if repaint then ns.DuelHUD.Refresh()end
    if kind=="scoreboard" or kind=="countdown" then
        local score,round=best==5 and 2 or 1,best==5 and 4 or 3
        if not Scoreboard(score,1,round,score==1 and "FINAL SHOWDOWN" or "MATCH POINT")then U.Stop();return false,"Scoreboard unavailable."end
        if kind=="countdown" then
            local ok,why=ns.DuelCountdown.PreviewShowdown(round)
            if not ok then U.Stop();return false,why end
        end
    else ShowPanel(kind)end
    return true
end
function U.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,timers=timer and 1 or 0,previews=stage and 1 or 0}
end
