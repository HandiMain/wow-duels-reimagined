local _,ns=...
-- One temporary presentation. No new tournament authority, history, awards,
-- camera control or permanent polling. Every real result comes from the archive
-- or the existing organizer-authenticated read-only spectator channel.
local A={};ns.TournamentCeremony=A
local S,C,M,D=ns.Style,ns.Style.color,ns.Motion,ns.TournamentCeremonyData
local W,H=1672,941
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\TournamentCeremonyStage.png"
local GOLD={1,.84,.42,1};local SILVER={.86,.89,.98,1}
local root,parts,current,pending,retry,expiry,unsubscribe,driver
local seen,seenOrder={},{}
local motionKey={}
local function Tr(v)return ns.Localization.Text(v)end
local function Fmt(v,...)return ns.Localization.Format(v,...)end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...);if ok then return ns.RuntimeSafety.Plain(v) end
end
local function Now()return Read(GetServerTime)end
local function Block(preview)
    if not ns.Client.IsSupported() or not C_Timer or type(C_Timer.NewTimer)~="function" then return "Preview unavailable" end
    if Read(InCombatLockdown)~=false or Read(UnitAffectingCombat,"player")~=false then return "Finish combat before opening Duels." end
    if not preview and Read(IsInInstance)~=false then return "Tournament ceremony requires an outdoor zone." end
    if ns.EditMode and ns.EditMode.IsActive() then return "Finish editing your layout first." end
    if ns.ShowdownUI and ns.ShowdownUI.IsActive() then return "Close the Showdown preview first." end
    if ns.SpectatorBroadcast and ns.SpectatorBroadcast.IsLive() then return "Leave War Games spectating first." end
    local d=ns.DuelDetection.GetSnapshot()
    if not d or d.state~="idle" or d.active or d.challenge then return "Duel detector is not idle. Finish any duel or challenge first." end
    if ns.DuelResult and ns.DuelResult.BlocksNotifications() then return "Wait for the current duel result." end
end
local function Safe(preview)return Block(preview)==nil end
local function Cancel(t)if t then t:Cancel()end end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Label(p,x,y,w,h,size,color,align)
    local t=S.Text(p,"",size,color or C.text,true);t:SetJustifyH(align or "CENTER");t:SetJustifyV("MIDDLE")
    At(t,p,x,y,w,h);S.ConstrainText(t,w,h,math.min(12,size),false);return t
end
local function Texture(p,x,y,w,h,layer)
    local t=p:CreateTexture(nil,layer or "ARTWORK");At(t,p,x,y,w,h);return t
end
local function SetLabel(t,v)t:SetText(v or "")end
local function Reduced()return ns.Settings.Get("reduceMotion")==true end
local function SetModelAlpha(row)
    if row.model then row.model:SetAlpha(row.ready and row.reveal or 0) end
    row.fallback:SetAlpha(row.ready and 0 or row.reveal)
    row.unavailable:SetAlpha(row.ready and 0 or row.reveal)
end
local function ClearModel(row)
    row.unit,row.guid,row.ready,row.played=nil,nil,nil,nil
    if row.model then
        row.model:SetAlpha(0);row.model:Hide();pcall(row.model.ClearModel,row.model)
    end
    row.fallback:SetAlpha(0);row.unavailable:SetAlpha(0)
end
local function AnimateModel(row)
    if not row.ready or row.played or row.reveal<.75 or not current then return end
    row.played=true
    if row.model then pcall(row.model.SetAnimation,row.model,Reduced() and 0 or row.animation) end
end
local function ModelReady(row)
    if not current or not row.model or not row.unit or Read(UnitGUID,row.unit)~=row.guid
        or Read(UnitIsVisible,row.unit)~=true then return end
    local id=Read(row.model.GetModelFileID,row.model)
    local path=not ns.Client.IsRetail() and Read(row.model.GetModel,row.model)
    if not (type(id)=="number" and id>0) and not (type(path)=="string" and path~="") then return end
    row.ready=true;SetModelAlpha(row);AnimateModel(row)
end
local function Resolve(guid)
    local me=ns.Group.ReadCompetitiveIdentity("player")
    if me and me.guid==guid then return {unit="player",class=me.class} end
    local b=ns.TournamentHUD
    return b and b.ResolveObservedPlayer and b.ResolveObservedPlayer(guid) or nil
end
local function BindModel(row,guid,sampleClass)
    ClearModel(row)
    local observed=guid and Resolve(guid)
    local class=observed and observed.class or sampleClass
    if type(class)~="string" or not class:match("^[A-Z]+$") then class=nil end
    row.fallback:SetTexture(class and "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.unavailable:SetText(Tr("Character unavailable"))
    local unit=observed and observed.unit
    if not unit or Read(UnitGUID,unit)~=guid or Read(UnitIsVisible,unit)~=true
        or (C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret and Read(C_Secrets.ShouldUnitIdentityBeSecret,unit)~=false) then return end
    if not row.model then
        local ok,model=pcall(CreateFrame,"PlayerModel",nil,row.frame)
        if not ok or not model then return end
        row.model=model;model:SetAllPoints(row.frame);model:EnableMouse(false)
        pcall(model.SetScript,model,"OnModelLoaded",function()pcall(ModelReady,row)end)
    end
    row.unit,row.guid=unit,guid
    local model=row.model
    local ok=pcall(function()
        model:SetAlpha(0);model:Show();model:ClearModel();model:SetUnit(unit)
        if model.SetCamera then pcall(model.SetCamera,model,0) end
        pcall(model.SetPortraitZoom,model,0);pcall(model.SetCamDistanceScale,model,.98)
        pcall(model.SetFacing,model,row.animation==68 and -.10 or .25)
        if model.SetPosition then pcall(model.SetPosition,model,0,0,0)end
        ModelReady(row)
    end)
    if not ok then ClearModel(row) end
end
local function Layout()
    if not root then return end
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if type(w)=="number" and type(h)=="number" and w>0 and h>0 then
        root:SetScale(math.min(w/W,h/H)*.96)
    end
end
local Pump,Close
local function Listen(on)
    if not driver then return end
    if on and unsubscribe then return end
    driver:UnregisterAllEvents()
    if unsubscribe then unsubscribe();unsubscribe=nil end
    if not on then return end
    for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_LEAVING_WORLD","PLAYER_ENTERING_WORLD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","GROUP_ROSTER_UPDATE","NAME_PLATE_UNIT_REMOVED","UNIT_NAME_UPDATE","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED"})do
        pcall(driver.RegisterEvent,driver,e)
    end
    unsubscribe=ns.DuelDetection.Subscribe(function(d)
        if d.state~="idle" or d.active or d.challenge then if current then Close()end
        elseif pending and not retry then
            retry=C_Timer.NewTimer(.1,function()retry=nil;Pump()end)
        end
    end)
end
local function ClearVisual()
    if not current then return end
    local owner=current.model.scope=="SIMULATED" and "ceremonyPreview" or "ceremony"
    current=nil
    Cancel(expiry);expiry=nil
    M.Stop(motionKey)
    if ns.AudioPlayback then ns.AudioPlayback.Stop(owner) end
    if parts then ClearModel(parts.runner);ClearModel(parts.winner) end
    if not pending then Listen(false) end
end
Close=function()
    if root and root:IsShown() then root:Hide() else ClearVisual() end
end
function A.Close()Close()end
local function OpenArchive(event)
    local window=ns.Window
    if window and window.frame and not window.frame:IsShown() then window.Toggle() end
    if not ns.Navigation or not ns.Navigation.SelectKey("tournaments","champions") then return end
    if event and ns.TournamentUI and ns.TournamentUI.OpenResult then ns.TournamentUI.OpenResult(event) end
end
local function EnsureDriver()
    if driver then return end
    driver=CreateFrame("Frame")
    driver:SetScript("OnEvent",function(_,e,unit)
        if e=="PLAYER_REGEN_DISABLED" or e=="PLAYER_LEAVING_WORLD" or e=="PLAYER_ENTERING_WORLD" then
            if e~="PLAYER_REGEN_DISABLED" then pending=nil;Cancel(retry);retry=nil end
            Close();if not pending then Listen(false)end
        elseif e=="PLAYER_REGEN_ENABLED" then if pending then Pump()end
        elseif e=="UI_SCALE_CHANGED" or e=="DISPLAY_SIZE_CHANGED" then Layout()
        elseif current and parts then
            -- Never keep a stale model of a recycled or invisible player.
            for _,row in ipairs({parts.winner,parts.runner})do
                if row.unit and (e=="NAME_PLATE_UNIT_REMOVED" and unit==row.unit or Read(UnitGUID,row.unit)~=row.guid or Read(UnitIsVisible,row.unit)~=true)then
                    ClearModel(row);SetModelAlpha(row)
                end
            end
        end
    end)
end
local function Build()
    if root then return end
    root=CreateFrame("Frame","DuelsReimaginedTournamentCeremony",UIParent)
    root:SetSize(W,H);root:SetPoint("CENTER",UIParent,"CENTER");root:SetFrameStrata("DIALOG")
    root:EnableMouse(false);root:Hide()
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Tournament ceremony",root) end
    if type(UISpecialFrames)=="table" then UISpecialFrames[#UISpecialFrames+1]="DuelsReimaginedTournamentCeremony" end
    local bg=Texture(root,0,0,W,H,"BACKGROUND");bg:SetTexture(ART);bg:SetTexCoord(0,W/2048,0,H/1024)
    parts={stage=bg}
    -- Reuse the existing glow atlas. The flare lives behind the actual
    -- model and fades completely before the summary is presented.
    parts.flare=Texture(root,540,236,600,330,"ARTWORK")
    parts.flare:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorIntroMetalwork.png")
    parts.flare:SetTexCoord(800/2048,1056/2048,190/1024,318/1024)
    parts.flare:SetVertexColor(1,.70,.24);parts.flare:SetBlendMode("ADD");parts.flare:SetAlpha(0)
    parts.title=Label(root,610,35,450,50,37,C.text)
    parts.subtitle=Label(root,590,86,490,30,20,GOLD)
    parts.headline=Label(root,385,176,895,45,43,GOLD)
    parts.personal=Label(root,565,228,540,28,18,GOLD)
    local function Row(x,y,w,h,px,py,pw,ph,color,animation)
        local f=CreateFrame("Frame",nil,root);At(f,root,x,y,w,h);f:EnableMouse(false)
        local row={frame=f,animation=animation,reveal=0,x=x,y=y,w=w,h=h}
        local size=math.min(w*.50,h*.50)
        row.fallback=Texture(f,(w-size)/2,(h-size)/2,size,size,"ARTWORK")
        row.unavailable=Label(f,0,h*.77,w,35,15,C.muted)
        row.name=Label(root,px,py,pw,ph,animation==68 and 33 or 26,color)
        row.rank=Label(root,px,py+ph,pw,29,18,color)
        return row
    end
    -- Coordinate layout follows the actual blank artwork, not a second VS UI.
    parts.runner=Row(245,254,355,331,332,611,190,29,SILVER,113)
    parts.winner=Row(588,221,432,346,716,601,234,37,GOLD,68)
    parts.summary=CreateFrame("Frame",nil,root);At(parts.summary,root,1170,246,331,430)
    parts.summary:EnableMouse(false)
    Label(parts.summary,8,7,315,38,23,GOLD):SetText(Tr("Tournament Summary"))
    Label(parts.summary,8,229,315,30,21,GOLD):SetText(Tr("Champion Stats"))
    parts.lines={}
    local rows={{"Format",52},{"Region",86},{"Mode",120},{"Rules",154},{"Completed",200},
        {"Played series won",264},{"Forfeit advances",296},{"Scored games (W–L)",328},{"Final score",360},{"Unbeaten in scored games",392}}
    for i,entry in ipairs(rows) do
        local label=Label(parts.summary,13,entry[2],164,30,17,C.pale,"LEFT");label:SetText(Tr(entry[1]))
        local value=Label(parts.summary,177,entry[2],141,30,17,C.text,"RIGHT")
        if i==4 then S.ConstrainText(value,141,42,11,true);value:SetWordWrap(true);value:SetHeight(42)end
        parts.lines[i]=value
    end
    parts.hall=S.Action(root,Tr("Hall of Champions"),"community-art");At(parts.hall,root,508,760,302,52)
    parts.details=S.Action(root,Tr("Tournament Details"),"community-art");At(parts.details,root,858,760,302,52)
    parts.close=S.Action(root,"×","footer");At(parts.close,root,1493,67,41,38)
    parts.hall:SetScript("OnClick",function()if Safe() then Close();OpenArchive()end end)
    parts.details:SetScript("OnClick",function()
        if not current or not Safe() then return end
        local event=current.model.scope=="TOURNAMENT" and current.model.id or nil
        if event then Close();OpenArchive(event)end
    end)
    parts.close:SetScript("OnClick",Close)
    parts.source=Label(root,395,854,882,31,16,C.muted)
    root:SetScript("OnHide",ClearVisual)
    EnsureDriver()
end
local function Date(stamp)
    return ns.Localization.Date and ns.Localization.Date("%b %d, %Y",stamp) or Tr("Date unavailable")
end
local function Mode(v)
    local modes={normal="PvE",pvp="PvP",rp="RP",["rp-pvp"]="RP-PvP",retail="Retail"}
    return Tr(modes[v] or "Unavailable")
end
local function Phase(owner,p)
    if current~=owner then return end
    local function Clamp(x)return math.min(1,math.max(0,x))end
    parts.stage:SetAlpha(Clamp(p/.14))
    local burst=Clamp((p-.37)/.35)
    parts.flare:SetAlpha(Reduced() and 0 or math.sin(burst*math.pi)*.56)
    parts.runner.reveal=Clamp((p-.12)/.28);parts.winner.reveal=Clamp((p-.36)/.34)
    if Reduced() then parts.runner.reveal,parts.winner.reveal=1,1 end
    for _,row in ipairs({parts.runner,parts.winner})do
        -- Short rising reveal, then exact resting alignment on the pedestal.
        At(row.frame,root,row.x,row.y+(1-row.reveal)*20,row.w,row.h)
        row.name:SetAlpha(row.reveal);row.rank:SetAlpha(row.reveal);SetModelAlpha(row);AnimateModel(row)
    end
    parts.headline:SetAlpha(Clamp((p-.35)/.32));parts.personal:SetAlpha(parts.headline:GetAlpha())
    parts.summary:SetAlpha(Clamp((p-.66)/.34))
    if p>=.60 and not owner.cue then
        owner.cue=true
        if ns.Settings.Get("notificationSounds")==true and ns.AudioPlayback and SOUNDKIT then
            local sound=SOUNDKIT.UI_LEGENDARY_LOOT_TOAST or SOUNDKIT.ACHIEVEMENT_MENU_OPEN
            if type(sound)=="number" then ns.AudioPlayback.Play(owner.model.scope=="SIMULATED" and "ceremonyPreview" or "ceremony",PlaySound,sound,"SFX",4) end
        end
    end
end
local function Remember(id)
    if seen[id] then return false end
    seen[id]=true;seenOrder[#seenOrder+1]=id
    if #seenOrder>256 then seen[table.remove(seenOrder,1)]=nil end
    return true
end
local function Show(model)
    if not Safe(model.scope=="SIMULATED") then return false end
    Build();if current then Close()end
    local owner={model=model};current=owner;Layout()
    local me=ns.Group.ReadPlayerIdentity("player")
    SetLabel(parts.title,model.title);SetLabel(parts.subtitle,Tr("Tournament Finale"))
    SetLabel(parts.headline,Tr("Tournament Champion"))
    local personal=model.scope=="SIMULATED" and Tr("SIMULATED — visual test only") or me and me.guid==model.championGuid and Tr("You are the Champion!")
        or me and me.guid==model.runnerGuid and Tr("You placed 2nd")
        or model.placement and Fmt("Your placement: Top %d",model.placement) or model.hosted and Tr("Tournament completed") or ""
    SetLabel(parts.personal,personal)
    SetLabel(parts.winner.name,model.champion);SetLabel(parts.winner.rank,Tr("Tournament Champion"))
    SetLabel(parts.runner.name,model.runner);SetLabel(parts.runner.rank,Tr("Runner-up"))
    local unbeaten=D.Unbeaten(model)
    local values={Fmt("1v1 (%d players)",model.count),model.region or "—",Mode(model.ruleset),model.rules==nil and Tr("Not received") or model.rules=="" and Tr("None specified") or model.rules,
        Date(model.finishedAt),tostring(model.seriesWon),tostring(model.forfeitWins),Fmt("%d – %d",model.gameWins,model.gameLosses),
        model.finalForfeit and Fmt("%d – %d (forfeit)",model.scoreA,model.scoreB) or Fmt("%d – %d (Bo%d)",model.scoreA,model.scoreB,model.bestOf),
        unbeaten==nil and Tr("Unavailable") or Tr(unbeaten and "Yes" or "No")}
    for i,v in ipairs(values)do SetLabel(parts.lines[i],v)end
    SetLabel(parts.source,model.scope=="SIMULATED" and Tr("No real results or rewards are changed.")
        or model.scope=="PUBLIC_SPECTATOR" and Tr("Organizer-reported finalized result") or Tr("Finalized tournament result"))
    parts.details:SetEnabled(model.scope=="TOURNAMENT")
    parts.runner.reveal,parts.winner.reveal=0,0
    BindModel(parts.runner,model.runnerGuid,model.runnerClass);BindModel(parts.winner,model.championGuid,model.championClass)
    root:Show();Listen(true)
    if Reduced() then Phase(owner,1) else Phase(owner,0);M.Value(motionKey,0,1,3.8,function(_,p)Phase(owner,p)end,"Tournament Ceremony",function()if current==owner then Close()end end)end
    if model.scope~="SIMULATED" and not model.replay then
        expiry=C_Timer.NewTimer(24,function()if current==owner then Close()end end)
    end
    return true
end
Pump=function()
    Cancel(retry);retry=nil
    local m=pending;if not m then return end
    local n=Now()
    if type(n)~="number" or n<m.finishedAt or n-m.finishedAt>120 then
        pending=nil;if not current then Listen(false)end;return
    end
    if current and current.model.scope~="SIMULATED" or not Safe() then
        retry=C_Timer.NewTimer(1.5,function()retry=nil;Pump()end);return
    end
    pending=nil
    if not Show(m) then pending=m;retry=C_Timer.NewTimer(1.5,function()retry=nil;Pump()end)end
end
local function Offer(m)
    local n=Now()
    if not C_Timer or type(C_Timer.NewTimer)~="function" or not m or m.scope=="SIMULATED" or type(n)~="number" or n<m.finishedAt or n-m.finishedAt>120 or not Remember(m.id) then return false end
    EnsureDriver();pending=m;Listen(true);Pump();return true
end
function A.OfferArchive(event)
    return Offer(D.FromArchive(event))
end
function A.OfferPublic(model,scope)
    return Offer(D.Public(model,scope))
end
function A.Replay(event)
    if pending or current and current.model.scope~="SIMULATED" then return false,"Finish your current activity first." end
    local why=Block();if why then return false,why end
    local m=D.FromArchive(event)
    if not m then return false,"Finalized tournament unavailable." end
    m.replay=true;return Show(m)
end
function A.Preview()
    if pending or current and current.model.scope~="SIMULATED" then return false,"Finish your current activity first." end
    local why=Block(true);if why then return false,why end
    local me=ns.Group.ReadCompetitiveIdentity("player");local other=ns.Group.ReadCompetitiveIdentity("target")
    local n=Now();if not me or type(n)~="number" then return false,"Preview unavailable" end
    if other and other.guid==me.guid then other=nil end
    local scope=ns.CompetitiveScope.GetCurrent() or {}
    return Show({scope="SIMULATED",id="ceremony-preview",title="Iron Ring Cup",finishedAt=n,
        champion=me.fullName,championGuid=me.guid,championClass=me.class,
        runner=other and other.fullName or Tr("Test finalist"),runnerGuid=other and other.guid,runnerClass=other and other.class or "MAGE",
        bestOf=3,scoreA=2,scoreB=1,count=16,seriesWon=4,forfeitWins=0,gameWins=8,gameLosses=1,
        finalForfeit=false,rules=Tr("None specified"),region=scope.region,ruleset=scope.ruleset})
end
function A.StopPreview()
    if current and current.model.scope=="SIMULATED" then Close();return true end
    return false
end
function A.GetDiagnosticResources()
    local models,activeModels=0,0
    if parts then
        for _,row in ipairs({parts.winner,parts.runner})do
            if row.model then models=models+1 end
            if row.unit then activeModels=activeModels+1 end
        end
    end
    return {timers=(retry and 1 or 0)+(expiry and 1 or 0),subscriptions=unsubscribe and 1 or 0,visible=root and root:IsShown() or false,models=models,activeModels=activeModels}
end
