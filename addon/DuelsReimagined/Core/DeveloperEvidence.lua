local _,ns=...
-- Structured support evidence; no packet bodies, identities, or arbitrary
-- strings cross the export boundary. Session-only, no polling or saved writes.
-- Reference: Polestar Core/Init.lua (288-357,400-449), UI/Report.lua (490-520);
-- Cinematic Diagnostics.lua (79-108). Independent bounded implementation.
local E={};ns.DeveloperEvidence=E
local function Set(s)
    local out={};for v in s:gmatch("%S+")do out[v]=true end;return out
end
local files=Set([[Core/RuntimeSafety.lua
Core/Localization.lua
Locales/ltLT.lua
Locales/deDE.lua
Locales/frFR.lua
Locales/ruRU.lua
Locales/esES.lua
Locales/esMX.lua
Locales/itIT.lua
Locales/ptBR.lua
Locales/koKR.lua
Locales/zhCN.lua
Locales/zhTW.lua
Core/Client.lua
Core/PerformanceInspector.lua
Core/CompetitiveScope.lua
Core/Settings.lua
Core/AudioPlayback.lua
Core/SoundPacks.lua
Core/CountdownAudio.lua
Core/InterfaceAudio.lua
Core/Group.lua
Core/EventAudit.lua
Core/DuelDetection.lua
Core/DuelBoundary.lua
Core/PreparationRules.lua
Core/DuelReadiness.lua
Core/DuelPreparation.lua
Core/DiagnosticTriage.lua
Core/Diagnostics.lua
Core/CombatReviewMetrics.lua
Core/BurstReview.lua
Core/CombatRecorder.lua
Core/LoadoutEvolution.lua
Core/AbilityKnowledge.lua
Core/CombatReviewAnalysis.lua
Core/DiagnosticAudit.lua
Core/Communication.lua
Core/Presence.lua
Core/UpdateNotices.lua
Core/OpponentDiscovery.lua
Core/DualReview.lua
Core/PeerAgreement.lua
Core/ResultConfirmation.lua
Core/MatchLedger.lua
Core/PersonalHistory.lua
Core/PersonalRecords.lua
Core/Rivalries.lua
Core/ClassMatchups.lua
Core/HistoryRecap.lua
Core/Challenges.lua
Core/Objectives.lua
Core/CompetitiveStorage.lua
Core/CompetitiveRules.lua
Core/SeasonRules.lua
Core/RatingEngine.lua
Core/LeaderboardSync.lua
Core/SyncProtocol.lua
Core/CompetitiveManifest.lua
Core/CompetitiveIntegrity.lua
Core/CompetitiveLifecycle.lua
Core/Achievements.lua
Core/CareerMilestones.lua
Core/DuelistTitles.lua
Core/AchievementShowcase.lua
Core/DuelistCollections.lua
Core/TournamentState.lua
Core/TournamentRecovery.lua
Core/TournamentRegistration.lua
Core/TournamentBracket.lua
Core/TournamentGameplay.lua
Core/TournamentSession.lua
Core/TournamentCeremonyData.lua
Core/TournamentSpectator.lua
Core/TournamentLobby.lua
Core/CommunitySharing.lua
Core/Showdown.lua
Core/ShowdownSession.lua
Core/FeatureCapabilities.lua
UI/Fonts.lua
UI/Style.lua
UI/Narrative.lua
UI/Motion.lua
UI/RefreshQueue.lua
UI/LivingSurfaces.lua
UI/Tooltips.lua
UI/Chrome.lua
UI/Widgets.lua
UI/Theme.lua
UI/Window.lua
UI/CommunitySharing.lua
UI/HandbookContent.lua
UI/Handbook.lua
UI/Feedback.lua
UI/Search.lua
UI/Header.lua
UI/PatchNotesData.lua
UI/CompetitorCards.lua
UI/AddonStatus.lua
UI/Diagnostics.lua
UI/SpectatorBroadcast.lua
UI/SpectatorIntro.lua
UI/SpectatorPreview.lua
UI/CompetitivePreview.lua
Core/PublicProfile.lua
UI/PlayerShowcase.lua
UI/DuelistTitleUI.lua
UI/AchievementShowcaseUI.lua
UI/DuelistCollectionsUI.lua
UI/ObjectiveUI.lua
UI/ChallengesUI.lua
UI/RivalriesUI.lua
UI/ClassMatchupsUI.lua
UI/PersonalRecordsUI.lua
UI/HistoryRecapUI.lua
UI/HistoryScroll.lua
UI/CareerMilestonesUI.lua
UI/InfoPanel.lua
UI/CompetitiveUI.lua
UI/ProfileMenu.lua
UI/PlayerDuelTooltip.lua
UI/AchievementUI.lua
UI/BracketView.lua
UI/TournamentOverview.lua
UI/TournamentBrowse.lua
UI/TournamentMeetingMap.lua
UI/TournamentHost.lua
UI/TournamentOrganizer.lua
UI/TournamentPlayer.lua
UI/TournamentJourney.lua
UI/TournamentChampions.lua
UI/TournamentLobby.lua
UI/TournamentUI.lua
UI/TournamentHUD.lua
UI/DuelHUD.lua
UI/DuelBoundaryUI.lua
UI/PreparationUI.lua
UI/VersusClash.lua
UI/DuelCountdown.lua
UI/DuelResult.lua
UI/TournamentCeremony.lua
UI/ShowdownUI.lua
UI/EditMode.lua
UI/LayoutRecovery.lua
UI/BurstReviewUI.lua
UI/CombatReviewUI.lua
UI/CombatMetricsUI.lua
UI/CombatComparisonUI.lua
UI/LoadoutEvolution.lua
UI/CombatReviewDashboard.lua
UI/CombatReviewPage.lua
UI/Navigation.lua
Community/Credits.lua
UI/Community.lua
UI/EffectColorUI.lua
UI/OptionsPreview.lua
UI/Options.lua
UI/PatchNotes.lua
UI/Footer.lua
UI/NotificationContent.lua
UI/Notifications.lua
UI/GameMenu.lua
Core/Commands.lua
UI/QuickActions.lua
UI/AccessIcons.lua
UI/BlizzardSettings.lua
UI/Controller.lua
UI/ActionWheel.lua]])
files["Core/DeveloperEvidence.lua"]=true
files["Core/BuildIdentity.lua"]=true
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v);if not ok or secret then return nil end
    end
    if type(canaccessvalue)=="function" then
        local ok,allowed=pcall(canaccessvalue,v);if not ok or not allowed then return nil end
    end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...);if ok then return Plain(v) end
end
local function Int(v,min,max)
    v=Plain(v)
    return type(v)=="number" and v==v and v>=min and v<=max and v%1==0
end
local function Num(v,min,max)
    return type(v)=="string" and v:match("^%d+$") and Int(tonumber(v),min,max) and tostring(tonumber(v))==v
end
local function Enum(v,list)
    v=Plain(v)
    return type(v)=="string" and list[v] and v or nil
end
local function Flag(v)
    v=Plain(v);return v==true and "true" or v==false and "false" or "unknown"
end
local flags=Set("true false unknown")
local phases=Set("loading addon_loaded logged_in world")
local eventKeys=Set("startup_begin addon_loaded player_login entering_world scan_complete scan_issues protected_action lua_warning native_error external_error duel_listener competitive_incident showdown_incident scan_incident other_incident")
for key in ([[duel_observed duel_unobserved duel_conflict discovery_attempt discovery_compatible discovery_incompatible discovery_no_reply discovery_send_refused rank_candidate rank_agreement_timeout rank_missing_evidence rank_epoch_mismatch rank_observation_refused rank_saved rank_store_failed tournament_sync_complete tournament_sync_timeout tournament_sync_rejected tournament_send_refused showdown_archive_saved showdown_archive_failed profile_request profile_refused profile_reply profile_no_reply review_submitted review_received review_interrupted review_refused review_conflict recorder_saved recorder_save_failed recorder_incomplete]]):gmatch("%S+")do eventKeys[key]=true end
local errorKinds=Set("lua_warning native_error external_error blocked forbidden check_error")
local errorTypes=Set("syntax nil_value secret_value protected_call other unknown")
local captureStates=Set("active off external external_unknown replaced unknown")
local kindMap={LUA_WARNING="lua_warning",["Native Lua error"]="native_error",BugGrabber="external_error",
    ADDON_ACTION_BLOCKED="blocked",ADDON_ACTION_FORBIDDEN="forbidden",["Health check error"]="check_error"}
local phase="loading"
local ring,errors={},{}
local serial=0
local function Step()
    serial=math.min(1000000000,serial+1);return serial
end
function E.Observe(key)
    if not Enum(key,eventKeys) then return end
    local last=ring[#ring]
    if last and last.key==key and last.phase==phase then
        last.count=math.min(1000000,last.count+1);last.seq=Step();return
    end
    ring[#ring+1]={key=key,phase=phase,seq=Step(),count=1}
    if #ring>32 then table.remove(ring,1)end
end
E.Observe("startup_begin")
local function ValidLocation(s)
    if s=="unavailable" then return true end
    local path,line=s:match("^([%w_/%-]+%.lua):(%d+)$")
    return path and files[path] and Num(line,1,99999)
end
local function Location(s)
    for path,line in s:gmatch("DuelsReimagined/([%w_/%-]+%.lua)[\"%]]*:(%d+)")do
        if files[path] and Int(tonumber(line),1,99999) then return path..":"..tonumber(line) end
    end
    return "unavailable"
end
function E.RecordIncident(kind,message)
    local category=kindMap[kind]
    if not category then return end
    local value=Plain(message)
    if type(value)~="string" then value="" end
    value=value:sub(1,1800):gsub("\\","/")
    local source=Location(value)
    local lower=value:lower()
    local class=(category=="blocked" or category=="forbidden") and "protected_call"
        or (lower:find("unexpected symbol",1,true) or lower:find("syntax error",1,true) or lower:find("unfinished string",1,true)) and "syntax"
        or lower:find("secret",1,true) and "secret_value"
        or lower:find("nil value",1,true) and "nil_value"
        or source~="unavailable" and "other" or "unknown"
    local seq=Step()
    for i,item in ipairs(errors)do
        if item.kind==category and item.site==source and item.class==class and item.phase==phase then
            item.count=math.min(1000000,item.count+1);item.last=seq
            table.remove(errors,i);errors[#errors+1]=item;return
        end
    end
    errors[#errors+1]={kind=category,site=source,class=class,phase=phase,count=1,first=seq,last=seq}
    if #errors>16 then table.remove(errors,1)end
end
-- Before Diagnostics.lua exists, capture only the native warning event.
-- DiagnosticAudit remains the sole owner of optional native error capture.
if type(CreateFrame)=="function" then
    local f=CreateFrame("Frame")
    for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","LUA_WARNING"})do
        pcall(f.RegisterEvent,f,event)
    end
    f:SetScript("OnEvent",function(self,event,arg)
        if event=="ADDON_LOADED" and Plain(arg)=="DuelsReimagined" then
            phase="addon_loaded";E.Observe("addon_loaded");self:UnregisterEvent(event)
        elseif event=="PLAYER_LOGIN" then
            phase="logged_in";E.Observe("player_login");self:UnregisterEvent(event)
        elseif event=="PLAYER_ENTERING_WORLD" then
            phase="world";E.Observe("entering_world")
        elseif event=="LUA_WARNING" and not ns.Diagnostics then
            arg=Plain(arg)
            if type(arg)=="string" and arg:lower():find("duelsreimagined",1,true) then
                E.RecordIncident("LUA_WARNING",arg);E.Observe("lua_warning")
            end
        end
    end)
end
local dependencies={
    Header={"Search","Style","Widgets","Window"},
    Options={"Search","Header","Navigation","Widgets","Settings"},
    DiagnosticsUI={"Header","Style","Widgets"},
    Navigation={"Search","Header","Window"},
}
local availability=Set("ready restricted unsupported unavailable not_registered unknown")
local visibility=Set("shown hidden unknown")
local hudReasons=Set("disabled instance spectator combat none unknown")
local outcomes=Set("accepted restricted unsupported unavailable not_registered api_error unreadable_result rejected AddonMessageThrottle Throttle InvalidTarget InvalidChatType NotInGroup NotInRaid InvalidPrefix ChatRestricted")
local integrationKeys=Set("DynamicCam EllesmereUI HorizonSuite ConsolePort BugGrabber")
local snapshots={
    Search={entries="number",matches="number",route="route"},
    Settings={migration="preference_migration"},
    CompetitiveStorage={owner_recovery="owner_recovery"},
    DuelHUD={enabled="flag",folded="flag",instance_hidden="flag",temporary_hidden="flag",visible="visibility",subscriptions="number",timers="number",reason="hudreason"},
    Notifications={enabled="flag",queued="number",timers="number",subscriptions="number",blocked="flag"},
    ActionWheel={subscriptions="number",updates="number",visible="flag",selected="number"},
    Studio={visible="flag",playing="flag",effect="effect"},
    CompetitiveLifecycle={pending="number",timers="number",subscriptions="number",peer_enabled="flag",recording="flag"},
    DualReview={sessions="number",timers="number",sending="flag",incoming="number",receipts="number"},
    Communication={availability="availability",subscriptions="number"},
    TournamentSession={active="flag",subscriptions="number",timers="number",pending="number"},
    ShowdownSession={engaged="flag",subscriptions="number",timers="number",pending="number"},
    CombatRecorder={subscriptions="number",timers="number",automaticSubscriptions="number",active="flag"},
    DuelResult={cameraActive="flag",cameraQueued="flag",cameraStatus="camera",subscriptions="number",timers="number"},
    SpectatorBroadcast={live="flag",enabled="flag",activeRows="number",activeScore="flag"},
}
local routeStates=Set("opened rejected unavailable unknown")
local studioEffects=Set("countdown showdown result ranked notification boundary flow wheel unknown")
local cameraStates=Set("idle moving observed blocked restoring restore_unsafe restore_failed finished interrupted unknown")
local preferenceMigration=Set("not_loaded migrated ready root_unreadable schema_unreadable account_unreadable unknown")
local ownerRecovery=Set("not_attempted account_blocked unverified_original records_preserved backup_present empty_root_archived initialization_failed unknown")
local function ValidSnapshot(owner,key,value)
    local kind=snapshots[owner] and snapshots[owner][key]
    if kind=="number" then return Num(value,0,1000000000)
    elseif kind=="flag" then return flags[value]
    elseif kind=="visibility" then return visibility[value]
    elseif kind=="availability" then return availability[value]
    elseif kind=="hudreason" then return hudReasons[value]
    elseif kind=="owner_recovery" then return ownerRecovery[value]
    elseif kind=="preference_migration" then return preferenceMigration[value]
    elseif kind=="route" then return routeStates[value]
    elseif kind=="effect" then return studioEffects[value]
    elseif kind=="camera" then return cameraStates[value] end
end
local function ValidOwner(kind,key)
    local D=ns.Diagnostics
    return D and D.ValidOwnerToken and D.ValidOwnerToken(kind,key)==true
end
local function SortedKeys(t)
    local out={};for k in pairs(t)do out[#out+1]=k end;table.sort(out);return out
end
local function ValidBuild(v)
    return v=="unavailable" or (#v==40 and v:match("^[0-9a-f]+$")~=nil)
end
local function ValidLine(line)
    line=Plain(line)
    if type(line)~="string" or #line>240 or line:find("[%c]") then return false end
    local build,stage,coverage=line:match("^Build evidence | ([%w]+) | ([%w_]+) | ([%w_]+)$")
    if build then return ValidBuild(build) and phases[stage] and captureStates[coverage] end
    local kind,key=line:match("^Owner | ([%w_]+) | ([%w_.]+)$")
    if kind then return ValidOwner(kind,key) end
    local owner,required=line:match("^Dependency candidate | (%w+) | (%w+)$")
    if owner then
        for _,v in ipairs(dependencies[owner] or {})do if v==required then return true end end
        return false
    end
    local a,b,c,d,e,f,g=line:match("^Error | ([%w_]+) | ([%w_]+) | ([%w_]+) | ([%w_/%-%.:]+) | (%d+) | (%d+) | (%d+)$")
    if a then return errorKinds[a] and errorTypes[b] and phases[c] and ValidLocation(d)
        and Num(e,1,1000000) and Num(f,1,1000000000) and Num(g,tonumber(f),1000000000) end
    local seq,event,p,count=line:match("^Event | (%d+) | ([%w_]+) | ([%w_]+) | (%d+)$")
    if seq then return Num(seq,1,1000000000) and eventKeys[event] and phases[p] and Num(count,1,1000000) end
    local o,k,v=line:match("^Snapshot | (%w+) | ([%w_]+) | ([%w_]+)$")
    if o then return ValidSnapshot(o,k,v) end
    local outcome,n=line:match("^Transport local outcome | ([%w_]+) | (%d+)$")
    if outcome then return outcomes[outcome] and Num(n,0,1000000000) end
    local name,state=line:match("^Integration overlap | (%w+) | (%w+)$")
    if name then return integrationKeys[name] and flags[state] end
    return line=="Peer delivery: NOT OBSERVED by transport counters" or line=="Evidence coverage: unavailable"
end
local HEADER="Developer evidence (structured):"
function E.ValidateLines(lines,first,last)
    if type(lines)~="table" or lines[first]~=HEADER or last-first<1 or last-first>180 then return false end
    local seen={}
    for i=first+1,last do
        if not ValidLine(lines[i]) or seen[lines[i]] then return false end
        seen[lines[i]]=true
    end
    return true
end
function E.ShareLines(rows)
    if type(rows)=="table" and E.ValidateLines(rows,1,#rows) then return rows end
    return {HEADER,"Evidence coverage: unavailable"}
end
function E.Collect()
    local out={HEADER}
    local seen={}
    local function Add(line)
        if #out<181 and not seen[line] and ValidLine(line) then
            seen[line]=true;out[#out+1]=line
        end
    end
    local A=ns.DiagnosticAudit
    local capture=Enum(Call(A and A.CaptureState),captureStates) or "unknown"
    local build=ns.BuildIdentity and Plain(ns.BuildIdentity.sourceFingerprint)
    if type(build)~="string" or not ValidBuild(build) then build="unavailable" end
    Add("Build evidence | "..build.." | "..phase.." | "..capture)
    local D=ns.Diagnostics
    local rows=Call(D and D.GetOwnershipEvidence)
    local missing={}
    if type(rows)=="table" then
        for _,v in ipairs(rows)do
            if type(v)=="table" and ValidOwner(v.kind,v.key) then
                Add("Owner | "..v.kind.." | "..v.key)
                if v.kind~="unexpected_owner" then missing[v.key:match("^([%w_]+)")]=true end
            end
        end
    end
    for _,owner in ipairs(SortedKeys(dependencies))do
        for _,required in ipairs(dependencies[owner])do
            if missing[required] then Add("Dependency candidate | "..owner.." | "..required) end
        end
    end
    for _,v in ipairs(errors)do Add(table.concat({"Error",v.kind,v.class,v.phase,v.site,v.count,v.first,v.last}," | ")) end
    for _,v in ipairs(ring)do Add(table.concat({"Event",v.seq,v.key,v.phase,v.count}," | ")) end
    local function Snapshot(o,k,v)
        if type(v)=="string" and ValidSnapshot(o,k,v) then Add(table.concat({"Snapshot",o,k,v}," | ")) end
    end
    local S,H,N=ns.Settings,ns.DuelHUD,ns.Notifications
    Snapshot("Settings","migration",Enum(Call(S and S.GetPreferenceMigrationState),preferenceMigration) or "unknown")
    local store=ns.CompetitiveStorage
    Snapshot("CompetitiveStorage","owner_recovery",Enum(Call(store and store.GetOwnerRecoveryState),ownerRecovery) or "unknown")
    local function Pref(k)return Call(S and S.Get,k)end
    local function Bool(o,k,v)Snapshot(o,k,Flag(v))end
    local search=ns.Search
    if search and type(search.order)=="table" then Snapshot("Search","entries",tostring(#search.order)) end
    local searchState=Call(search and search.GetDiagnosticSnapshot)
    if type(searchState)=="table" then
        if Int(searchState.matches,0,1000000000) then Snapshot("Search","matches",tostring(searchState.matches)) end
        Snapshot("Search","route",Enum(searchState.route,routeStates) or "unknown")
    end
    local studio=Call(ns.Options and ns.Options.GetDiagnosticStudio)
    if type(studio)=="table" then
        Bool("Studio","visible",studio.visible);Bool("Studio","playing",studio.playing)
        Snapshot("Studio","effect",Enum(studio.effect,studioEffects) or "unknown")
    end
    local lifecycle=Call(ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.GetSnapshot)
    if type(lifecycle)=="table" then
        Bool("CompetitiveLifecycle","peer_enabled",lifecycle.peerEnabled)
        Bool("CompetitiveLifecycle","recording",lifecycle.localRecording)
    end
    Bool("DuelHUD","enabled",Pref("duelHUDEnabled"))
    Bool("DuelHUD","folded",Call(H and H.IsFolded))
    Bool("DuelHUD","instance_hidden",Call(H and H.IsInstanceHidden))
    Bool("DuelHUD","temporary_hidden",Call(H and H.IsTemporarilyHidden))
    local anchor=Call(H and H.GetRegularNotificationAnchor)
    local shown=anchor and Call(anchor.IsShown,anchor)
    Snapshot("DuelHUD","visible",shown==true and "shown" or shown==false and "hidden" or "unknown")
    Snapshot("DuelHUD","reason",Enum(Call(H and H.GetDiagnosticVisibilityReason),hudReasons) or "unknown")
    Bool("Notifications","enabled",Pref("notificationEnabled"))
    Bool("Notifications","blocked",Call(N and N.GetDiagnosticBlocked))
    local C,T,L,V=ns.Communication,ns.TournamentSession,ns.ShowdownSession,ns.SpectatorBroadcast
    local ok,ready,why
    if C and type(C.GetAvailability)=="function" then ok,ready,why=pcall(C.GetAvailability) end
    Snapshot("Communication","availability",ok and Plain(ready)==true and "ready" or Enum(why,availability) or "unknown")
    Bool("TournamentSession","active",Call(T and T.IsActive))
    Bool("ShowdownSession","engaged",Call(L and L.IsEngaged))
    if V then Bool("SpectatorBroadcast","live",Call(V.IsLive));Bool("SpectatorBroadcast","enabled",Call(V.IsEnabled)) end
    for _,owner in ipairs(SortedKeys(snapshots))do
        local obj=ns[owner]
        local data=Call(obj and (owner=="CombatRecorder" and obj.GetResources or obj.GetDiagnosticResources))
        if type(data)=="table" then
            for _,key in ipairs(SortedKeys(snapshots[owner]))do
                if snapshots[owner][key]=="number" and Int(data[key],0,1000000000) then
                    Snapshot(owner,key,tostring(data[key]))
                elseif snapshots[owner][key]=="flag" and type(Plain(data[key]))=="boolean" then
                    Bool(owner,key,data[key])
                elseif snapshots[owner][key]=="camera" then
                    Snapshot(owner,key,Enum(data[key],cameraStates) or "unknown")
                end
            end
        end
    end
    local send=Call(C and C.GetSendDiagnostics)
    if type(send)=="table" then
        for _,key in ipairs(SortedKeys(outcomes))do
            if Int(send[key],0,1000000000) then Add("Transport local outcome | "..key.." | "..send[key]) end
        end
    end
    Add("Peer delivery: NOT OBSERVED by transport counters")
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    for _,name in ipairs(SortedKeys(integrationKeys))do Add("Integration overlap | "..name.." | "..Flag(Call(loaded,name))) end
    return out
end

-- This copy surface has no dependence on our custom UI. It is not a second
-- scanner: use the existing scanner when available, otherwise label partial.
local fallback
function E.OpenFallback()
    if type(InCombatLockdown)=="function" and Call(InCombatLockdown)~=false then return false end
    local D=ns.Diagnostics
    local report
    if D and D.Run and D.BuildShareReport then
        local r=Call(D.Run)
        if r then
            local value=Call(D.BuildShareReport,r)
            if type(value)=="string" and Call(D.IsShareReport,value)==true then report=value end
        end
    end
    if not report then
        local rows=Call(E.Collect)
        report="Duels Reimagined emergency evidence | partial\n"..table.concat(E.ShareLines(rows),"\n")
    end
    if not fallback then
        local f=CreateFrame("Frame","DuelsReimaginedEmergencyReport",UIParent)
        f:SetSize(640,420);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:EnableMouse(true);f:SetClampedToScreen(true)
        local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(f);bg:SetColorTexture(.045,.035,.025,.98)
        local title=f:CreateFontString(nil,"ARTWORK","GameFontNormalLarge");title:SetPoint("TOPLEFT",16,-14);title:SetText("Duels Reimagined - Support report")
        local close=CreateFrame("Button",nil,f,"UIPanelCloseButton");close:SetPoint("TOPRIGHT")
        local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",16,-48);scroll:SetPoint("BOTTOMRIGHT",-32,50)
        local box=CreateFrame("EditBox",nil,scroll);box:SetMultiLine(true);box:SetAutoFocus(false)
        box:SetFontObject(ChatFontNormal);box:SetWidth(570);box:SetHeight(320)
        scroll:SetScrollChild(box)
        box:SetScript("OnEscapePressed",function()f:Hide()end)
        local select=CreateFrame("Button",nil,f,"UIPanelButtonTemplate");select:SetSize(190,26);select:SetPoint("BOTTOMLEFT",16,12);select:SetText("Select report (Ctrl+C)")
        select:SetScript("OnClick",function()box:SetFocus();box:HighlightText()end)
        f.box=box;fallback=f
        if type(UISpecialFrames)=="table" then UISpecialFrames[#UISpecialFrames+1]=f:GetName() end
    end
    fallback.box:SetText(report);fallback:Show();fallback.box:SetFocus();fallback.box:HighlightText()
    return true
end
if type(SlashCmdList)=="table" then
    SLASH_DUELSREIMAGINEDEMERGENCY1="/duelsdiagnostics"
    SlashCmdList.DUELSREIMAGINEDEMERGENCY=function()E.OpenFallback()end
end
