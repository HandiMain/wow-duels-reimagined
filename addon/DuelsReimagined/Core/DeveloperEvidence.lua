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
UI/MyProfile.lua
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
files["Core/WarGames.lua"]=true
files["UI/WarGames.lua"]=true
files["UI/WarGamesArenaPicker.lua"]=true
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
local eventKeys=Set("startup_begin addon_loaded player_login entering_world combat_enter combat_leave search_opened search_rejected search_unavailable wheel_opened wheel_closed wheel_dispatched wheel_refused scan_complete scan_issues protected_action lua_warning native_error external_error duel_listener competitive_incident showdown_incident scan_incident other_incident")
for key in ([[duel_observed duel_unobserved duel_conflict discovery_attempt discovery_compatible discovery_incompatible discovery_no_reply discovery_send_refused discovery_renewal_attempt discovery_renewal_reply discovery_renewal_no_reply discovery_renewal_refused discovery_renewal_incompatible rank_candidate rank_agreement_timeout rank_missing_evidence rank_epoch_mismatch rank_observation_refused rank_saved rank_store_failed tournament_sync_complete tournament_sync_timeout tournament_sync_rejected tournament_send_refused showdown_archive_saved showdown_archive_failed profile_request profile_refused profile_reply profile_no_reply review_submitted review_received review_interrupted review_refused review_conflict recorder_saved recorder_save_failed recorder_incomplete]]):gmatch("%S+")do eventKeys[key]=true end
local errorKinds=Set("lua_warning native_error external_error blocked forbidden check_error animation_error")
local errorTypes=Set("syntax nil_value secret_value protected_call other unknown")
local captureStates=Set("active off external external_unknown replaced unknown")
local kindMap={LUA_WARNING="lua_warning",["Native Lua error"]="native_error",BugGrabber="external_error",
    ADDON_ACTION_BLOCKED="blocked",ADDON_ACTION_FORBIDDEN="forbidden",["Health check error"]="check_error",["Animation callback"]="animation_error"}
local phase="loading"
local ring,errors={},{}
local eventEvictions,errorEvictions=0,0
local MAX_EVENTS,MAX_ERRORS,MAX_EXPORT=64,24,340
local started=Call(GetTime)
local function Elapsed()
    local now=Call(GetTime)
    if type(now)=="number" and type(started)=="number" and now>=started and now-started<=604800 then
        return tostring(math.floor((now-started)*1000))
    end
    return "unknown"
end
local function ValidElapsed(v)return v=="unknown" or Num(v,0,604800000) end
local serial=0
local function Step()
    serial=math.min(1000000000,serial+1);return serial
end
function E.Observe(key)
    if not Enum(key,eventKeys) then return end
    local last=ring[#ring]
    if last and last.key==key and last.phase==phase then
        last.count=math.min(1000000,last.count+1);last.seq=Step();last.elapsed=Elapsed();return
    end
    ring[#ring+1]={key=key,phase=phase,seq=Step(),count=1,elapsed=Elapsed()}
    if #ring>MAX_EVENTS then table.remove(ring,1);eventEvictions=math.min(1000000000,eventEvictions+1) end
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
-- Animation errors are caught before Blizzard's error handler. Keep only a
-- known owner, the callback stage and a validated addon source/class; never
-- pass the error payload, frame, player name or key into the incident ledger.
local animationLabels={
    ["Countdown Effects"]=true,["Confrontation Effects"]=true,["Duel Result Effects"]=true,
    ["Notification Effects"]=true,["Studio Preview"]=true,
    ["Living Surfaces"]=true,["Studio Accent"]=true,["Spectator Intro"]=true,["Tournament Ceremony"]=true,
}
local animationStages=Set("watch loop value start immediate cleanup")
function E.DescribeAnimationFailure(owner,stage,err)
    owner=Enum(owner,animationLabels) or "Shared UI"
    stage=Enum(stage,animationStages) or "unknown"
    err=Plain(err)
    local site,class="unavailable","callback failure"
    if type(err)=="string" then
        local value=err:sub(1,1800):gsub("\\","/")
        site=Location(value)
        local lower=value:lower()
        if lower:find("secret",1,true) then class="secret value"
        elseif lower:find("nil value",1,true) then class="nil value"
        elseif lower:find("syntax error",1,true) then class="syntax error" end
    end
    return owner.." / "..stage.." / "..class..(site~="unavailable" and " / DuelsReimagined/"..site or "")
end
local actions=Set("UNKNOWN Show Hide SetPoint ClearAllPoints SetAttribute SetParent SetSize SetWidth SetHeight SetScale SetAlpha Enable Disable SetBinding SetBindingClick ClearOverrideBindings SetOverrideBinding SetOverrideBindingClick UseAction CastSpellByName CastSpellByID TargetUnit ClearTarget AssistUnit AcceptDuel CancelDuel StartDuel PickupAction PlaceAction UseItemByName UseInventoryItem InteractUnit CameraZoomIn CameraZoomOut MoveViewLeftStart MoveViewRightStart MoveViewLeftStop MoveViewRightStop")
local function Action(v)
    v=Plain(v)
    if type(v)~="string" then return "unknown" end
    v=v:match("^([%w_]+)%(%s*%)$") or v
    return actions[v] and v or "unknown"
end
local function Sites(value)
    local out,seen={},{}
    for path,line in value:gmatch("DuelsReimagined/([%w_/%-]+%.lua)[\"%]]*:(%d+)")do
        local site=path..":"..tostring(tonumber(line))
        if path~="Core/Diagnostics.lua" and path~="Core/DiagnosticAudit.lua" and ValidLocation(site) and not seen[site] then
            seen[site]=true;out[#out+1]=site
            if #out>=4 then break end
        end
    end
    return #out>0 and table.concat(out,",") or "unavailable"
end
local incidentEvents=Set("protected_action lua_warning native_error external_error duel_listener competitive_incident showdown_incident scan_incident other_incident")
local function RecentActivity()
    local items,prior={},"unknown"
    for i=#ring,1,-1 do
        local v=ring[i]
        if not incidentEvents[v.key] then
            if prior=="unknown" then prior=v.key end
            table.insert(items,1,v.key.."@"..v.elapsed)
            if #items>=5 then break end
        end
    end
    return #items>0 and table.concat(items,",") or "unavailable",prior
end
local function ValidActivity(v)
    if v=="unavailable" then return true end
    local items={}
    for part in v:gmatch("[^,]+")do
        local key,stamp=part:match("^([%w_]+)@(%w+)$")
        if not key or not eventKeys[key] or incidentEvents[key] or not ValidElapsed(stamp) or #items>=5 then return false end
        items[#items+1]=part
    end
    return #items>0 and table.concat(items,",")==v
end
function E.ValidateIncidentTrace(value)
    value=Plain(value)
    if type(value)~="string" or #value>600 then return false end
    local kind,class,stage,site,action,combat,activity=value:match("^([%w_]+)~([%w_]+)~([%w_]+)~([%w_/%-%.:]+)~([%w_]+)~(%w+)~(.+)$")
    return kind and errorKinds[kind] and errorTypes[class] and phases[stage] and ValidLocation(site)
        and (action=="unknown" or actions[action]) and flags[combat] and ValidActivity(activity) or false
end
function E.ClearIncidents()
    errors={};errorEvictions=0
end
function E.RecordIncident(kind,message,amount,action)
    local category=kindMap[kind]
    if not category then return end
    local value=Plain(message)
    if type(value)~="string" then value="" end
    value=value:sub(1,1800):gsub("\\","/")
    local source=Location(value)
    local sites=Sites(value)
    action=Action(action)
    if category=="blocked" or category=="forbidden" then source=sites:match("^[^,]+") or "unavailable" end
    amount=Int(amount,1,1000000) and amount or 1
    local elapsed=category=="external_error" and "unknown" or Elapsed()
    local combat=category=="external_error" and "unknown" or Flag(Call(InCombatLockdown))
    local activity,previousEvent=RecentActivity()
    if category=="external_error" then activity,previousEvent="unavailable","unknown" end
    local lower=value:lower()
    local class=(category=="blocked" or category=="forbidden") and "protected_call"
        or (lower:find("unexpected symbol",1,true) or lower:find("syntax error",1,true) or lower:find("unfinished string",1,true)) and "syntax"
        or lower:find("secret",1,true) and "secret_value"
        or lower:find("nil value",1,true) and "nil_value"
        or source~="unavailable" and "other" or "unknown"
    local seq=Step()
    for i,item in ipairs(errors)do
        if item.kind==category and item.site==source and item.class==class and item.phase==phase and item.sites==sites and item.action==action then
            item.count=math.min(1000000,item.count+amount);item.last=seq;item.lastTime=elapsed;item.combat=combat;item.previousEvent=previousEvent;item.activity=activity
            table.remove(errors,i);errors[#errors+1]=item;return
        end
    end
    errors[#errors+1]={kind=category,site=source,class=class,phase=phase,count=amount,first=seq,last=seq,sites=sites,action=action,firstTime=elapsed,lastTime=elapsed,combat=combat,previousEvent=previousEvent,activity=activity}
    -- Only new groups are persisted; reuse the character-scoped seven-day
    -- technical history and its opt-out rather than creating another store.
    local S=ns.Settings
    if S and S.RecordDiagnosticTrace then
        local trace=table.concat({category,class,phase,source,action,combat,activity},"~")
        if E.ValidateIncidentTrace(trace) then pcall(S.RecordDiagnosticTrace,"incident",trace) end
    end
    if #errors>MAX_ERRORS then table.remove(errors,1);errorEvictions=math.min(1000000000,errorEvictions+1) end
end
-- Before Diagnostics.lua exists, capture only the native warning event.
-- DiagnosticAudit remains the sole owner of automatic native error capture.
if type(CreateFrame)=="function" then
    local f=CreateFrame("Frame")
    for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","LUA_WARNING"})do
        pcall(f.RegisterEvent,f,event)
    end
    f:SetScript("OnEvent",function(self,event,arg)
        if event=="ADDON_LOADED" and Plain(arg)=="DuelsReimagined" then
            phase="addon_loaded";E.Observe("addon_loaded");self:UnregisterEvent(event)
        elseif event=="PLAYER_LOGIN" then
            phase="logged_in";E.Observe("player_login");self:UnregisterEvent(event)
        elseif event=="PLAYER_ENTERING_WORLD" then
            phase="world";E.Observe("entering_world")
        elseif event=="PLAYER_REGEN_DISABLED" then E.Observe("combat_enter")
        elseif event=="PLAYER_REGEN_ENABLED" then E.Observe("combat_leave")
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
local integrationKeys=Set("DynamicCam Cinematic EllesmereUI HorizonSuite ConsolePort BugGrabber BugSack ElvUI WeakAuras Details Plater OmniCD OmniCC Bartender4 Dominos ShadowedUnitFrames PitBull4 MoveAnything EditModeExpanded BigWigs DBM-Core Leatrix_Plus Narcissus Polestar")
local environmentEnums={
    locale=Set("enUS enGB deDE frFR esES esMX itIT ptBR ruRU koKR zhCN zhTW unknown"),
    combat=flags,
    instance=Set("none party raid pvp arena scenario unknown"),
}
local environmentLimits={fps=1000,home_ms=600000,world_ms=600000,width=32768,height=32768,ui_scale_milli=10000,session_ms=604800000,class_id=100,level=1000}
local prefKeys=Set("reduceMotion autoPeekMoving showTooltips showGameMenuButton showInCompartment diagnosticHistoryEnabled showFeatureHints duelHUDEnabled notificationEnabled matchFont menuScale fontScale duelHUDScale duelHUDOpacity minimapSize minimapTransparency widgetSize widgetTransparency spectatorCardScale spectatorCardSpacing spectatorScoreScale")
local auditKeys=Set("registered scalar_checked saved missing_defaults normalized type_mismatch unavailable legacy_account_copies modified")
local function EnvironmentValid(k,v)
    return (environmentEnums[k] and environmentEnums[k][v]) or (environmentLimits[k] and (v=="unknown" or Num(v,0,environmentLimits[k])))
end
local function ValidSites(s)
    if s=="unavailable" then return true end
    local items={}
    for site in s:gmatch("[^,]+")do if not ValidLocation(site) or #items>=4 then return false end;items[#items+1]=site end
    return #items>0 and table.concat(items,",")==s
end
local snapshots={
    DuelDetection={subscriptions="number",timers="number"},
    Group={subscriptions="number"},
    Presence={subscriptions="number",timers="number"},
    WarGames={subscriptions="number",pending="number",timers="number",refreshTimers="number",requestTimers="number"},
    Controller={driver="number",capture="number"},
    LivingSurfaces={active="number",settled="number",subscriptions="number"},
    OptionsPreview={timers="number",subscriptions="number",animation="number",returnTickets="number"},
    TournamentSpectator={timers="number",sessions="number"},
    TournamentCeremony={timers="number",subscriptions="number",visible="flag",models="number",activeModels="number"},
    DuelCountdown={timers="number",subscriptions="number",models="number",activeModels="number"},
    SpectatorIntro={models="number",activeModels="number",maskedRows="number",active="flag",driver="flag"},
    DuelBoundary={subscriptions="number",timers="number",sessions="number",previews="number"},
    DuelPreparation={sessions="number",previews="number",timers="number",warnings="number"},
    AudioPlayback={timers="number"},
    Motion={active="number",driver="flag"},
    UIRefresh={scopes="number",pending="number",timers="number"},
    Search={entries="number",matches="number",route="route"},
    Settings={migration="preference_migration"},
    CompetitiveStorage={owner_recovery="owner_recovery"},
    DuelHUD={enabled="flag",folded="flag",instance_hidden="flag",temporary_hidden="flag",visible="visibility",subscriptions="number",timers="number",reason="hudreason"},
    Notifications={enabled="flag",queued="number",timers="number",subscriptions="number",blocked="flag"},
    ActionWheel={subscriptions="number",updates="number",visible="flag",selected="number"},
    Studio={visible="flag",playing="flag",effect="effect"},
    AbilityKnowledge={retailIDs="number",foreverIDs="number",latestAvailable="flag",knownIDs="number",unknownIDs="number",restricted="number",omitted="number",unavailable="number",cacheEntries="number",cacheCapacity="number"},
    CompetitiveLifecycle={pending="number",timers="number",subscriptions="number",peer_enabled="flag",recording="flag"},
    DualReview={sessions="number",timers="number",sending="flag",incoming="number",receipts="number"},
    Communication={availability="availability",subscriptions="number"},
    TournamentSession={active="flag",subscriptions="number",timers="number",pending="number"},
    ShowdownSession={engaged="flag",subscriptions="number",timers="number",pending="number"},
    CombatRecorder={subscriptions="number",timers="number",automaticSubscriptions="number",active="flag"},
    DuelResult={presentationStatus="presentation",subscriptions="number",timers="number"},
    SpectatorBroadcast={live="flag",enabled="flag",activeRows="number",activeScore="flag"},
}
local resourceOwners=Set("Controller LivingSurfaces OptionsPreview TournamentSpectator TournamentCeremony DuelCountdown SpectatorIntro DuelDetection Group Presence WarGames DuelBoundary DuelPreparation AudioPlayback Motion UIRefresh DuelHUD Notifications ActionWheel CompetitiveLifecycle DualReview Communication TournamentSession ShowdownSession CombatRecorder DuelResult SpectatorBroadcast")
local resourceStates=Set("available unavailable not_applicable")
local function VersionToken(v)
    v=Plain(v)
    return type(v)=="string" and #v<=32 and v:match("^v?%d[%d%.]*$") and v or "unavailable"
end
local routeStates=Set("opened rejected unavailable unknown")
local studioEffects=Set("countdown showdown result ranked notification boundary flow wheel unknown")
local cameraStates=Set("idle moving observed blocked restoring restore_unsafe restore_failed finished interrupted unknown")
local presentationStates=Set("not_observed not_eligible detected queued displayed cancelled expired failed unknown")
local preferenceMigration=Set("not_loaded migrated ready root_unreadable schema_unreadable account_unreadable unknown")
local ownerRecovery=Set("not_attempted account_blocked unverified_original records_preserved records_archived backup_present empty_root_archived initialization_failed unknown")
local function ValidSnapshot(owner,key,value)
    local kind=snapshots[owner] and snapshots[owner][key]
    -- Legacy v8 reports remain readable; these fields are never collected now.
    if owner=="DuelResult" and not kind then
        if key=="cameraActive" or key=="cameraQueued" then kind="flag"
        elseif key=="cameraStatus" then kind="camera"
        elseif key=="movementEvents" then kind="number" end
    end
    if kind=="number" then return Num(value,0,1000000000)
    elseif kind=="flag" then return flags[value]
    elseif kind=="visibility" then return visibility[value]
    elseif kind=="availability" then return availability[value]
    elseif kind=="hudreason" then return hudReasons[value]
    elseif kind=="owner_recovery" then return ownerRecovery[value]
    elseif kind=="preference_migration" then return preferenceMigration[value]
    elseif kind=="route" then return routeStates[value]
    elseif kind=="effect" then return studioEffects[value]
    elseif kind=="camera" then return cameraStates[value]
    elseif kind=="presentation" then return presentationStates[value] end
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
local choiceKeys={
    addonLanguage=Set("auto enUS ltLT deDE frFR ruRU esES esMX itIT ptBR koKR zhCN zhTW"),
    handbookLanguage=Set("auto enUS ltLT deDE frFR ruRU esES esMX itIT ptBR koKR zhCN zhTW"),
    iconMode=Set("minimap widget both none"),fontOutline=Set("default none outline thick"),
}
local style=Set("impact slash forge arcane thunder cinematic shatter pulse minimal showdown")
local channel=Set("SFX Master Ambience Music Dialog")
local mediaKeys=Set("fontChoice duelCountdownFont duelCountdownSoundPack duelFightSoundPack duelVictorySoundPack duelDefeatSoundPack boundarySoundPack notificationUpdateSoundPack notificationPromotionSoundPack notificationAchievementSoundPack notificationRecordSoundPack notificationTournamentSoundPack notificationWarningSoundPack")
for _,context in ipairs({"duel","showdown","ranked"})do
    choiceKeys[context.."CountdownStyle"]=style
    choiceKeys[context.."CountdownAudioChannel"]=channel
    choiceKeys[context.."FightAudioChannel"]=channel
    mediaKeys[context.."CountdownFont"]=true
    mediaKeys[context.."CountdownSoundPack"]=true
    mediaKeys[context.."FightSoundPack"]=true
end
choiceKeys.duelVictoryAudioChannel=channel;choiceKeys.duelDefeatAudioChannel=channel;choiceKeys.interfaceSoundChannel=channel
local mediaKinds=Set("default builtin bundled shared custom unavailable")
local paletteContexts=Set("duel showdown ranked")
local paletteScopes=Set("all countdown fight intro")
local layouts=Set("countdown tournamentHUD boundaryCompass duelResult")
local languages=choiceKeys.addonLanguage
local statuses=Set("PASS WARN FAIL SKIP")
local compareStates=Set("initial compared context_changed unavailable")
local profileStates=Set("not_recorded recording stopped unavailable")
local profileNames=Set("Duel_Detection Animations Duel_Widget Notifications Combat_Recorder Communication Tournament Showdown War_Games UI_Refresh Main_Window Presence Group Duel_Boundary Duel_Preparation Preparation_Reminders Action_Wheel Spectator Countdown_Effects Confrontation_Effects Duel_Result_Effects Cinematic_Camera Notification_Effects Studio_Preview Living_Surfaces Studio_Accent Spectator_Intro Tournament_Ceremony")
local featureKeys=Set("duel_history duel_result combat_review media ranked profiles tournament wargames peer_delivery peer_reply")
local observationStates=Set("observed not_observed unavailable not_applicable waiting")
local transientKeys=Set("timers subscriptions automaticSubscriptions active driver pending queued sessions previews refreshTimers requestTimers capture settled animation returnTickets activeModels maskedRows movementEvents updates")
local function ValidHealth(k)
    return ns.Diagnostics and ns.Diagnostics.ValidShareLabel and ns.Diagnostics.ValidShareLabel(k)==true
end
local function Decimal(v,limit)
    if type(v)~="string" or not v:match("^%d+%.%d%d%d$") or #v>16 then return false end
    local n=tonumber(v)
    return n and n>=0 and n<=limit and string.format("%.3f",n)==v
end
local function SafeColor(v)
    return v=="default" or (type(v)=="string" and #v==6 and v:match("^[0-9A-F]+$")~=nil)
end
local function PreferenceUnit(key)
    if key=="minimapAngle" then return "degrees",1 end
    if key=="widgetSize" or key=="minimapSize" then return "px",1 end
    if key:match("Scale$") or key:match("Opacity$") or key:match("Transparency$") or key:match("Spacing$") then return "percent",100 end
    return "value",1
end
local function PreferenceValueLine(kind,key,scope,value)
    if value=="true" or value=="false" then return table.concat({kind,key,scope,value}," | ") end
    local n=tonumber(value)
    if not n then return nil end
    local unit,factor=PreferenceUnit(key)
    return string.format("Preference value | %s | %s | %s | %.3f %s",kind=="Preference change" and "changed" or "effective",key,scope,n*factor/1000,unit)
end
local function NewLine(line)
    local seq,ms,outcome,step,lock,fight,motion,mouse=line:match("^Camera trace | (%d+) | (%d+) | (%w+) | ([%w_]+) | (%w+) | (%w+) | (%w+) | (%w+)$")
    if seq then
        return Num(seq,1,1000000) and Num(ms,0,60000) and (outcome=="won" or outcome=="lost")
            and (" result request not_requested start_attempt disabled reduce_motion api_unavailable start_rejected zoom_or_hooks guard_speed_unknown guard_moving guard_mouse guard_conflict guard_edit guard_combat_unknown guard_player_combat guard_cycle guard_lockdown guard_duel_busy started zoom_observed native_failed restore_started input_movement input_camera driver_failed event_regen event_flags event_stop_move event_start_move cancel_combat cancel_death cancel_world cancel_duel result_clear grace_expired wait_cancelled blocked restore_unsafe restore_failed finished interrupted "):find(" "..step.." ",1,true)~=nil
            and flags[lock] and flags[fight] and flags[motion] and flags[mouse] or false
    end
    local mode,key,scope,n,unit=line:match("^Preference value | (%w+) | (%w+) | (%w+) | ([%d%.]+) (%w+)$")
    if mode then
        local S=ns.Settings
        local kind,expected
        if S and S.GetDiagnosticPreferenceType then kind,expected=S.GetDiagnosticPreferenceType(key) end
        local u,factor=PreferenceUnit(key)
        return (mode=="changed" or (mode=="effective" and prefKeys[key])) and kind=="number" and scope==expected and unit==u and Decimal(n,1000*factor) or false
    end
    local camera,name=line:match("^Camera compatibility | (%w+) | (%w+)$")
    if camera then
        local known=name=="DynamicCam" or name=="Cinematic" or name=="CameraPlus" or name=="ActionCam"
        return (camera=="clear" and name=="none") or (camera=="protected" and known)
            or (camera=="unknown" and (known or name=="none")) or false
    end
    local capture=line:match("^Error coverage | ([%w_]+)$")
    if capture then return captureStates[capture] or false end
    local k,v=line:match("^Preference choice | (%w+) | ([%w_]+)$")
    if k then return choiceKeys[k] and choiceKeys[k][v] or false end
    k,v=line:match("^Media selection | (%w+) | (%w+)$")
    if k then return mediaKeys[k] and mediaKinds[v] or false end
    local c,s,letter,glow,linked,n=line:match("^Effect palette | (%w+) | (%w+) | (%w+) | (%w+) | (%w+) | (%d+)$")
    if c then return paletteContexts[c] and paletteScopes[s] and SafeColor(letter) and SafeColor(glow) and (linked=="true" or linked=="false") and Num(n,0,100) or false end
    c,v=line:match("^Effect shared | (%w+) | (%w+)$")
    if c then return paletteContexts[c] and (v=="true" or v=="false") or false end
    local x,y,z
    k,x,y,z,v=line:match("^Layout | (%w+) | ([%d%.]+) | ([%d%.]+) | ([%d%.]+) | (%w+)$")
    if k then return layouts[k] and Decimal(x,1) and Decimal(y,1) and Decimal(z,2) and tonumber(z)>=.5 and (v=="saved" or v=="default") or false end
    local locale,book,pending,count,bad,fallback=line:match("^Localization | (%w+) | (%w+) | (%w+) | (%d+) | (%d+) | (%d+)$")
    if locale then return languages[locale] and languages[book] and flags[pending] and Num(count,0,1000000) and Num(bad,0,tonumber(count)) and Num(fallback,0,1000000) or false end
    local i,kb,age,ms=line:match("^Memory sample | (%d+) | ([%d%.]+) | ([%w_]+) | ([%w%.]+)$")
    if i then return Num(i,1,8) and Decimal(kb,1000000000) and (age=="unknown" or Num(age,0,604800)) and (ms=="unknown" or Decimal(ms,100000)) or false end
    if line=="Memory coverage | not_sampled" or line=="Memory coverage | unavailable" or line=="Memory coverage | sampled" then return true end
    local state,registered,installed,missing,bind,restore,spikes=line:match("^Profile summary | ([%w_]+) | (%d+) | (%d+) | (%d+) | (%d+) | (%d+) | (%d+)$")
    if state then return profileStates[state] and Num(registered,0,32) and Num(installed,0,tonumber(registered)) and Num(missing,0,1000000000) and Num(bind,0,1000000000) and Num(restore,0,1000000000) and Num(spikes,0,1000000000) or false end
    if line=="Profile heap coverage | unavailable" or line=="Profile heap coverage | not_recorded" then return true end
    local samples,up,down,drops,miss=line:match("^Profile heap outermost KiB | (%d+) | ([%d%.]+) | ([%d%.]+) | (%d+) | (%d+)$")
    if samples then return Num(samples,0,1000000000) and Decimal(up,1000000000) and Decimal(down,1000000000) and Num(drops,0,tonumber(samples)) and Num(miss,0,1000000000) or false end
    local heapOwner
    heapOwner,samples,up,down,drops=line:match("^Profile heap inclusive KiB | ([%w_]+) | (%d+) | ([%d%.]+) | ([%d%.]+) | (%d+)$")
    if heapOwner then return profileNames[heapOwner] and Num(samples,1,1000000000) and Decimal(up,1000000000) and Decimal(down,1000000000) and Num(drops,0,tonumber(samples)) or false end
    local withheld=line:match("^Profile owners withheld | (%d+)$")
    if withheld then return Num(withheld,0,32) end
    local owner,calls,own,total,peak,err=line:match("^Profile owner | ([%w_]+) | (%d+) | ([%d%.]+) | ([%d%.]+) | ([%d%.]+) | (%d+)$")
    if owner then return profileNames[owner] and Num(calls,1,1000000000) and Decimal(own,1000000000) and Decimal(total,1000000000) and Decimal(peak,1000000000) and tonumber(own)<=tonumber(total) and tonumber(peak)<=tonumber(total) and Num(err,0,tonumber(calls)) or false end
    local label,before,after=line:match("^Check change | (.-) | (%u+) | (%u+)$")
    if label then return ValidHealth(label) and statuses[before] and statuses[after] and before~=after or false end
    state=line:match("^Scan comparison | ([%w_]+)$")
    if state then return compareStates[state] or false end
    state=line:match("^Resource comparison | ([%w_]+)$")
    if state then return compareStates[state] or false end
    owner,k,before,after=line:match("^Resource change | (%w+) | (%w+) | (%d+) | (%d+)$")
    if owner then return resourceOwners[owner] and (snapshots[owner][k]=="number" or owner=="DuelResult" and k=="movementEvents") and transientKeys[k] and Num(before,0,1000000000) and Num(after,0,1000000000) and before~=after or false end
    k,v=line:match("^Observation | ([%w_]+) | ([%w_]+)$")
    if k then return featureKeys[k] and observationStates[v] or false end
    local ms1,ms2=line:match("^Scan timing | ([%d%.]+) | ([%d%.]+)$")
    if ms1 then return Decimal(ms1,100000) and Decimal(ms2,100000) and tonumber(ms2)<=tonumber(ms1) or false end
    if line=="Scan timing | unavailable" then return true end
    return nil
end
local function ValidLine(line)
    line=Plain(line)
    if type(line)~="string" or #line>240 or line:find("[%c]") then return false end
    local extra=NewLine(line)
    if extra~=nil then return extra end
    local build,stage,coverage=line:match("^Build evidence | ([%w]+) | ([%w_]+) | ([%w_]+)$")
    if build then return ValidBuild(build) and phases[stage] and captureStates[coverage] end
    local channel=line:match("^Build channel | (%a+)$")
    if channel then return channel=="beta" or channel=="dev" or channel=="release" or channel=="unknown" end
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
    local id,combat,first,last,action,prior=line:match("^Incident context | (%d+) | (%w+) | (%w+) | (%w+) | ([%w_]+) | ([%w_]+)$")
    if id then return Num(id,1,1000000000) and flags[combat] and ValidElapsed(first) and ValidElapsed(last)
        and (action=="unknown" or actions[action]) and (prior=="unknown" or eventKeys[prior]) end
    local sid,sites=line:match("^Incident sites | (%d+) | ([%w_/%-%.:,]+)$")
    if sid then return Num(sid,1,1000000000) and ValidSites(sites) end
    local aid,activity=line:match("^Incident activity | (%d+) | (.+)$")
    if aid then return Num(aid,1,1000000000) and ValidActivity(activity) end
    if line=="Evidence units: incident/session times ms; numeric preferences and UI scale thousandths; cached error context unknown." then return true end
    local env,val=line:match("^Environment | ([%w_]+) | ([%w_]+)$")
    if env then return EnvironmentValid(env,val) end
    local pk,scope,pv=line:match("^Preference | (%w+) | (%w+) | ([%w_]+)$")
    if pk then return prefKeys[pk] and (scope=="account" or scope=="character" or scope=="fixed")
        and (flags[pv] or Num(pv,0,1000000)) end
    local ck,cs,cv=line:match("^Preference change | (%w+) | (%w+) | ([%w_]+)$")
    if ck then
        local S=ns.Settings
        local kind,scope
        if ck=="duelFinaleCamera" then kind,scope="boolean","character"
        elseif S and S.GetDiagnosticPreferenceType then kind,scope=S.GetDiagnosticPreferenceType(ck) end
        return scope==cs and ((kind=="boolean" and (cv=="true" or cv=="false")) or (kind=="number" and Num(cv,0,1000000)))
    end
    local ak,av=line:match("^Preference audit | ([%w_]+) | (%d+)$")
    if ak then return auditKeys[ak] and Num(av,0,1000000) end
    local ev,er,om=line:match("^Evidence limits | event_evictions=(%d+) | error_evictions=(%d+) | omitted_rows=(%d+)$")
    if ev then return Num(ev,0,1000000000) and Num(er,0,1000000000) and Num(om,0,1000000000) end
    local seq,event,p,count=line:match("^Event | (%d+) | ([%w_]+) | ([%w_]+) | (%d+)$")
    if seq then return Num(seq,1,1000000000) and eventKeys[event] and phases[p] and Num(count,1,1000000) end
    local o,k,v=line:match("^Snapshot | (%w+) | ([%w_]+) | ([%w_]+)$")
    if o then return ValidSnapshot(o,k,v) end
    local ro,rs=line:match("^Resource coverage | (%w+) | ([%w_]+)$")
    if ro then return resourceOwners[ro] and resourceStates[rs] end
    local installed,scanned,loaded,unreadable=line:match("^Addon inventory | installed=(%d+) | scanned=(%d+) | loaded=(%d+) | unreadable=(%d+)$")
    if installed then return Num(installed,0,1000000) and Num(scanned,0,512) and tonumber(scanned)<=tonumber(installed)
        and Num(loaded,0,tonumber(scanned)) and Num(unreadable,0,tonumber(scanned)-tonumber(loaded)) end
    if line=="Addon inventory | unavailable" then return true end
    local iv,version=line:match("^Integration version | ([%w_%-]+) | ([%w%.]+)$")
    if iv then return integrationKeys[iv] and (version=="unavailable" or VersionToken(version)==version) end
    local work=line:match("^Evidence collection work | (%d+)$")
    if work then return Num(work,0,1000000) end
    if line=="Evidence collection work | unavailable" then return true end
    local outcome,n=line:match("^Transport local outcome | ([%w_]+) | (%d+)$")
    if outcome then return outcomes[outcome] and Num(n,0,1000000000) end
    local name,state=line:match("^Integration overlap | ([%w_%-]+) | (%w+)$")
    if name then return integrationKeys[name] and flags[state] end
    return line=="Peer delivery: NOT OBSERVED by transport counters" or line=="Evidence coverage: unavailable"
end
local HEADER="Developer evidence (structured):"
function E.ValidateLines(lines,first,last,legacy,previousFormat)
    if type(lines)~="table" or lines[first]~=HEADER or last-first<1 or last-first>(legacy and 180 or previousFormat and 220 or MAX_EXPORT) then return false end
    local seen={}
    for i=first+1,last do
        if not ValidLine(lines[i]) or seen[lines[i]] then return false end
        if (legacy or previousFormat) and NewLine(lines[i])~=nil then return false end
        if legacy and (lines[i]:match("^Incident ") or lines[i]:match("^Environment ") or lines[i]:match("^Preference ") or lines[i]:match("^Evidence units:") or lines[i]:match("^Evidence limits") or lines[i]:match("^Resource coverage") or lines[i]:match("^Addon inventory") or lines[i]:match("^Integration version") or lines[i]:match("^Evidence collection work")) then return false end
        seen[lines[i]]=true
    end
    return true
end
function E.ShareLines(rows)
    if type(rows)=="table" and E.ValidateLines(rows,1,#rows) then return rows end
    return {HEADER,"Evidence coverage: unavailable"}
end
-- Collect validated candidates once, then retain high-value evidence first.
-- Preserve the original section order in the exported text.
local function RetentionPriority(line)
    local prefix=line:match("^([^|]+) | ")
    if prefix=="Build evidence" or prefix=="Build channel" or prefix=="Error coverage" or prefix=="Error"
        or prefix=="Incident context" or prefix=="Incident sites" or prefix=="Incident activity"
        or prefix=="Owner" or prefix=="Check change" or prefix=="Scan timing" then return 1 end
    if prefix=="Dependency candidate" or prefix=="Resource change" or prefix=="Scan comparison"
        or prefix=="Resource comparison" or prefix=="Observation" or prefix=="Transport local outcome"
        or prefix=="Profile summary" or prefix=="Profile owner" or prefix=="Profile heap coverage" or prefix=="Profile heap outermost KiB" or prefix=="Profile heap inclusive KiB" or prefix=="Event"
        or line=="Peer delivery: NOT OBSERVED by transport counters" then return 2 end
    if prefix=="Environment" or prefix=="Preference audit" or prefix=="Preference change"
        or line:match("^Preference value | changed | ") or prefix=="Localization"
        or prefix=="Memory coverage" or prefix=="Memory sample" or prefix=="Resource coverage"
        or prefix=="Addon inventory" or prefix=="Profile owners withheld"
        or line:match("^Evidence units:") or line:match("^Integration overlap | .+ | true$")
        then return 3 end
    return 4
end
local function Retain(rows)
    local kept,selected,bytes,omitted={HEADER},{},#HEADER,0
    local buckets={{},{},{},{}}
    for i=2,#rows do
        local b=buckets[RetentionPriority(rows[i])]
        b[#b+1]=i
    end
    local count=0
    for _,bucket in ipairs(buckets)do
        for _,i in ipairs(bucket)do
            local size=#rows[i]+1
            -- Reserve two final rows and their byte allowance for timing
            -- and omission counters, even under maximum evidence pressure.
            if count<MAX_EXPORT-2 and bytes+size<=36000-160 then
                selected[i]=true;count=count+1;bytes=bytes+size
            else omitted=omitted+1 end
        end
    end
    for i=2,#rows do if selected[i] then kept[#kept+1]=rows[i] end end
    return kept,omitted
end
-- Collect bounded environment and preference sections in report order.
local function CollectEnvironment(Add)
    local function Env(k,v)
        if not EnvironmentValid(k,v) then v="unknown" end
        Add("Environment | "..k.." | "..v)
    end
    local function Metric(k,v,multiplier)
        v=Plain(v)
        local n=type(v)=="number" and v==v and v>=0 and v<=environmentLimits[k] and math.floor(v*(multiplier or 1)+.5)
        Env(k,n and tostring(n) or "unknown")
    end
    local locale=Call(GetLocale)
    Env("locale",Enum(locale,environmentEnums.locale) or "unknown")
    Env("combat",Flag(Call(InCombatLockdown)))
    Metric("fps",Call(GetFramerate))
    Env("session_ms",Elapsed())
    if type(IsInInstance)=="function" then
        local ok,_,kind=pcall(IsInInstance)
        Env("instance",ok and Enum(kind,environmentEnums.instance) or "unknown")
    else Env("instance","unknown") end
    if type(GetNetStats)=="function" then
        local ok,_,_,home,world=pcall(GetNetStats)
        Metric("home_ms",ok and home or nil);Metric("world_ms",ok and world or nil)
    else Metric("home_ms");Metric("world_ms") end
    if type(GetPhysicalScreenSize)=="function" then
        local ok,w,h=pcall(GetPhysicalScreenSize)
        Metric("width",ok and w or nil);Metric("height",ok and h or nil)
    else Metric("width");Metric("height") end
    Metric("ui_scale_milli",UIParent and Call(UIParent.GetEffectiveScale,UIParent),1000)
    if type(UnitClass)=="function" then
        local ok,_,_,id=pcall(UnitClass,"player");Metric("class_id",ok and id or nil)
    else Metric("class_id") end
    Metric("level",Call(UnitLevel,"player"))
end

local function CollectPreferences(Add)
    local prefs=ns.Settings
    local audit=Call(prefs and prefs.GetDiagnosticPreferenceAudit)
    if type(audit)=="table" then
        for _,k in ipairs(SortedKeys(auditKeys))do
            if Int(audit[k],0,1000000) then Add("Preference audit | "..k.." | "..audit[k]) end
        end
        for _,v in ipairs(type(audit.changed)=="table" and audit.changed or {})do
            local line=PreferenceValueLine("Preference change",v.key,v.scope,v.value)
            if line then Add(line) end
        end
    end
    for _,k in ipairs(SortedKeys(prefKeys))do
        local v=Call(prefs and prefs.Get,k)
        local scope=Call(prefs and prefs.GetPreferenceScope,k)
        if scope=="account" or scope=="character" or scope=="fixed" then
            local val=type(v)=="boolean" and Flag(v)
                or type(v)=="number" and v==v and v>=0 and v<=1000 and tostring(math.floor(v*1000+.5))
            if val then
                local line=PreferenceValueLine("Preference",k,scope,val)
                if line then Add(line) end
            end
        end
    end
    -- Only fixed enum values or media categories; never user-provided asset names.
    for _,k in ipairs(SortedKeys(choiceKeys))do
        local value=Enum(Call(prefs and prefs.Get,k),choiceKeys[k])
        if value then Add("Preference choice | "..k.." | "..value) end
    end
    for _,k in ipairs(SortedKeys(mediaKeys))do
        local value=Call(prefs and prefs.Get,k)
        if type(value)=="string" then
            local kind=value=="default" and "default" or value:match("^lsm:") and "shared"
                or value:match("^builtin:") and "builtin"
                or (value:match("^pack:") or value:match("^fight:") or value:match("^notification:") or value:match("^victory:") or value:match("^defeat:")) and "bundled" or "custom"
            Add("Media selection | "..k.." | "..kind)
        end
    end
    for _,c in ipairs(SortedKeys(paletteContexts))do
        local colors=Call(prefs and prefs.GetEffectColors,c)
        if type(colors)=="table" and type(colors.shared)=="boolean" and type(colors.palettes)=="table" then
            Add("Effect shared | "..c.." | "..Flag(colors.shared))
            for _,s in ipairs(SortedKeys(paletteScopes))do
                local v=colors.palettes[s]
                if type(v)=="table" and SafeColor(v.letter) and SafeColor(v.glow) and type(v.linked)=="boolean" and Int(v.intensity,0,100) then
                    Add(table.concat({"Effect palette",c,s,v.letter,v.glow,Flag(v.linked),v.intensity}," | "))
                end
            end
        end
    end
    for _,k in ipairs(SortedKeys(layouts))do
        if prefs and type(prefs.GetVisualLayout)=="function" then
            local ok,x,y,z,saved=pcall(prefs.GetVisualLayout,k)
            x,y,z=Plain(x),Plain(y),Plain(z)
            if ok and type(x)=="number" and x>=0 and x<=1 and type(y)=="number" and y>=0 and y<=1 and type(z)=="number" and z>=.5 and z<=2 then
                Add(string.format("Layout | %s | %.3f | %.3f | %.3f | %s",k,x,y,z,saved==true and "saved" or "default"))
            end
        end
    end
end

function E.Collect(report,previous)
    local startedWork=Call(debugprofilestop)
    local out={HEADER}
    local seen={}
    local omitted=0
    local function Add(line)
        if seen[line] then return end
        if ValidLine(line) then
            seen[line]=true;out[#out+1]=line
        else omitted=math.min(1000000000,omitted+1) end
    end
    local A=ns.DiagnosticAudit
    local capture=Enum(Call(A and A.CaptureState),captureStates) or "unknown"
    local build=ns.BuildIdentity and Plain(ns.BuildIdentity.sourceFingerprint)
    if type(build)~="string" or not ValidBuild(build) then build="unavailable" end
    Add("Build evidence | "..build.." | "..phase.." | "..capture)
    local channel="unknown"
    if ns.UpdateNotices and ns.UpdateNotices.GetBuild then
        local ok,_,c=pcall(ns.UpdateNotices.GetBuild)
        if ok and (c=="beta" or c=="dev" or c=="release") then channel=c end
    end
    Add("Build channel | "..channel)
    Add("Error coverage | "..capture)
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
    -- Preserve incident summaries ahead of optional context and snapshots.
    for _,v in ipairs(errors)do Add(table.concat({"Error",v.kind,v.class,v.phase,v.site,v.count,v.first,v.last}," | ")) end
    for i=#errors,1,-1 do
        local v=errors[i]
        Add(table.concat({"Incident context",v.first,v.combat,v.firstTime,v.lastTime,v.action,v.previousEvent}," | "))
        Add(table.concat({"Incident sites",v.first,v.sites}," | "))
        Add(table.concat({"Incident activity",v.first,v.activity}," | "))
    end
    Add("Evidence units: incident/session times ms; numeric preferences and UI scale thousandths; cached error context unknown.")
    CollectEnvironment(Add)
    CollectPreferences(Add)
    local L=ns.Localization
    local loc=Call(L and L.GetDiagnosticSummary)
    if type(loc)=="table" and languages[loc.locale] and languages[loc.handbook] and Int(loc.catalog,0,1000000) and Int(loc.formatMismatch,0,loc.catalog) and Int(loc.formatFallbacks,0,1000000) then
        Add(table.concat({"Localization",loc.locale,loc.handbook,Flag(loc.pending),loc.catalog,loc.formatMismatch,loc.formatFallbacks}," | "))
    end
    local memory=Call(A and A.GetDiagnosticMemory)
    if type(memory)~="table" then Add("Memory coverage | unavailable")
    elseif #memory==0 then Add("Memory coverage | not_sampled")
    else
        Add("Memory coverage | sampled")
        for i=1,math.min(8,#memory)do
            local v=memory[i]
            if type(v)=="table" and type(v.kb)=="number" and v.kb>=0 and v.kb<=1000000000 then
                local age=type(v.age)=="number" and v.age>=0 and v.age<=604800 and tostring(math.floor(v.age)) or "unknown"
                local ms=type(v.ms)=="number" and v.ms>=0 and v.ms<=100000 and string.format("%.3f",v.ms) or "unknown"
                Add(string.format("Memory sample | %d | %.3f | %s | %s",i,v.kb,age,ms))
            end
        end
    end
    local P=ns.PerformanceInspector
    local prof=Call(P and P.GetDiagnosticSummary)
    if type(prof)=="table" and profileStates[prof.state] and Int(prof.registered,0,32) then
        Add(table.concat({"Profile summary",prof.state,prof.registered,prof.installed or 0,prof.missing or 0,prof.bindFailures or 0,prof.restoreFailures or 0,prof.spikes or 0}," | "))
        if prof.heapAvailable==true then
            Add(string.format("Profile heap outermost KiB | %d | %.3f | %.3f | %d | %d",prof.heapSamples,prof.heapUp,prof.heapDown,prof.heapDrops,prof.heapMissing))
        else Add("Profile heap coverage | "..(prof.state=="not_recorded" and "not_recorded" or "unavailable"))end
        local withheld=0
        for _,v in ipairs(prof.owners or {})do
            local name=type(v.name)=="string" and v.name:gsub(" ","_")
            if name and profileNames[name] then
                Add(string.format("Profile owner | %s | %d | %.3f | %.3f | %.3f | %d",name,v.calls,v.self,v.total,v.peak,v.errors))
                if Int(v.heapSamples,1,1000000000) then
                    Add(string.format("Profile heap inclusive KiB | %s | %d | %.3f | %.3f | %d",name,v.heapSamples,v.heapUp,v.heapDown,v.heapDrops))
                end
            else withheld=withheld+1 end
        end
        Add("Profile owners withheld | "..withheld)
    else Add("Profile summary | unavailable | 0 | 0 | 0 | 0 | 0 | 0") end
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
    do
        local K=ns.AbilityKnowledge
        if K and K.Count then
            Snapshot("AbilityKnowledge","retailIDs",tostring(K.Count("retail")))
            Snapshot("AbilityKnowledge","foreverIDs",tostring(K.Count("forever")))
            local record=Call(S and S.GetAcademyReview)
            Bool("AbilityKnowledge","latestAvailable",type(record)=="table")
            if type(record)=="table" and K.Coverage then
                local coverage=Call(K.Coverage,record)
                if type(coverage)=="table" then
                    for key,v in pairs({knownIDs=coverage.known,unknownIDs=coverage.unknown,restricted=coverage.restricted,omitted=coverage.omitted,unavailable=coverage.unavailable})do
                        if Int(v,0,1000000000) then Snapshot("AbilityKnowledge",key,tostring(v))end
                    end
                end
            end
            if ns.ReviewSpellInfo and ns.ReviewSpellInfo.Stats then
                local n,cap=ns.ReviewSpellInfo.Stats()
                Snapshot("AbilityKnowledge","cacheEntries",tostring(n));Snapshot("AbilityKnowledge","cacheCapacity",tostring(cap))
            end
        end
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
        local method=obj and (owner=="CombatRecorder" and obj.GetResources or owner=="Motion" and obj.GetRuntimeState or obj.GetDiagnosticResources)
        local data=Call(method)
        local observed=0
        if type(data)=="table" then
            for _,key in ipairs(SortedKeys(snapshots[owner]))do
                if snapshots[owner][key]=="number" and Int(data[key],0,1000000000) then
                    Snapshot(owner,key,tostring(data[key]));observed=observed+1
                elseif snapshots[owner][key]=="flag" and type(Plain(data[key]))=="boolean" then
                    Bool(owner,key,data[key]);observed=observed+1
                elseif snapshots[owner][key]=="presentation" then
                    local v=Plain(data[key])
                    Snapshot(owner,key,type(v)=="string" and ValidSnapshot(owner,key,v) and v or "unknown");observed=observed+1
                end
            end
        end
        if resourceOwners[owner] then
            local client=Call(ns.Client and ns.Client.Kind)
            local state=owner=="WarGames" and client=="forever" and "not_applicable" or observed>0 and "available" or "unavailable"
            Add("Resource coverage | "..owner.." | "..state)
        end
    end
    local send=Call(C and C.GetSendDiagnostics)
    if type(send)=="table" then
        for _,key in ipairs(SortedKeys(outcomes))do
            if Int(send[key],0,1000000000) then Add("Transport local outcome | "..key.." | "..send[key]) end
        end
    end
    Add("Peer delivery: NOT OBSERVED by transport counters")
    -- Compare only completed scans from this session and the same build.
    -- Resource comparisons are descriptive, never a leak verdict.
    local function SameBuild()
        local x,y=report and report.metadata,previous and previous.metadata
        return type(x)=="table" and type(y)=="table" and report.client==previous.client
            and x.build==y.build and x.manifest==y.manifest and x.version==y.version
    end
    if report then
        if type(report.ms)=="number" and type(report.peakSlice)=="number" then
            Add(string.format("Scan timing | %.3f | %.3f",report.ms,report.peakSlice))
        else Add("Scan timing | unavailable") end
        if not previous then Add("Scan comparison | initial")
        elseif not SameBuild() then Add("Scan comparison | context_changed")
        else
            Add("Scan comparison | compared")
            local old={}
            for _,r in ipairs(previous.rows or {})do old[r.id]=r.status end
            for _,r in ipairs(report.rows or {})do
                if ValidHealth(r.id) and statuses[old[r.id]] and statuses[r.status] and old[r.id]~=r.status then
                    Add(table.concat({"Check change",r.id,old[r.id],r.status}," | "))
                end
            end
        end
        local observed,assessed={},{ }
        for _,r in ipairs(report.rows or {})do
            local n=type(r.detail)=="string" and r.detail:match(": (%d+) assessed cycle")
            if n then assessed[r.id]=true;if tonumber(n)>0 then observed[r.id]=true end end
            if r.id=="Health / Media playback evidence" then
                local count=type(r.detail)=="string" and r.detail:match("^(%d+) native file playback")
                assessed[r.id]=count~=nil;observed[r.id]=count and tonumber(count)>0
            end
        end
        for _,v in ipairs({{"duel_history","Local history events"},{"duel_result","Result card events"},{"combat_review","Combat Review events"},{"media","Media playback evidence"}})do
            local id="Health / "..v[2]
            Add("Observation | "..v[1].." | "..(observed[id] and "observed" or assessed[id] and "not_observed" or "unavailable"))
        end
        local peerObserved={}
        for _,v in ipairs(ring)do
            if v.key=="rank_saved" then peerObserved.ranked=true end
            if v.key=="profile_reply" then peerObserved.profiles=true end
            if v.key=="tournament_sync_complete" then peerObserved.tournament=true end
            if v.key=="profile_reply" or v.key=="review_received" or v.key=="discovery_compatible" or v.key=="tournament_sync_complete" then peerObserved.peer_reply=true end
        end
        for _,k in ipairs({"ranked","profiles","tournament","wargames","peer_delivery","peer_reply"})do
            local state=peerObserved[k] and "observed" or k=="wargames" and report.client=="forever" and "not_applicable" or "not_observed"
            if not peerObserved[k] and (k=="ranked" or k=="profiles") and report.featureDetail and report.featureDetail:find(k.."=waiting",1,true) then state="waiting" end
            Add("Observation | "..k.." | "..state)
        end
        local detector=Call(ns.DuelDetection and ns.DuelDetection.GetSnapshot)
        local group=Call(ns.Group and ns.Group.GetSnapshot)
        local main=_G.DuelsReimaginedWindow
        local active=Call(ns.PerformanceInspector and ns.PerformanceInspector.IsActive)
        local quiet=Flag(Call(InCombatLockdown))=="false" and Call(IsInInstance)==false
            and type(detector)=="table" and detector.state=="idle" and not detector.active and not detector.challenge
            and type(group)=="table" and group.complete==true and Int(group.revision,0,1000000000)
            and (group.mode=="solo" or group.mode=="party" or group.mode=="raid")
            and main and Call(main.IsShown,main)==false and active==false
            and Call(ns.TournamentSession and ns.TournamentSession.IsActive)==false
            and Call(ns.ShowdownSession and ns.ShowdownSession.IsEngaged)==false
        local context=quiet and (group.mode..":"..group.revision) or nil
        local metrics={}
        for _,line in ipairs(out)do
            local o,k,v=line:match("^Snapshot | (%w+) | (%w+) | (%d+)$")
            if o and resourceOwners[o] and transientKeys[k] then metrics[o.."."..k]=v end
        end
        report.comparisonContext=context
        if not context then Add("Resource comparison | unavailable")
        elseif not previous then Add("Resource comparison | initial")
        elseif not SameBuild() or previous.comparisonContext~=context then Add("Resource comparison | context_changed")
        else
            local matched,changes=0,{}
            for _,line in ipairs(previous.developerEvidence or {})do
                local o,k,v=line:match("^Snapshot | (%w+) | (%w+) | (%d+)$")
                if o and metrics[o.."."..k] then
                    matched=matched+1
                    if metrics[o.."."..k]~=v then
                        changes[#changes+1]=table.concat({"Resource change",o,k,v,metrics[o.."."..k]}," | ")
                    end
                end
            end
            Add("Resource comparison | "..(matched>0 and "compared" or "unavailable"))
            for _,line in ipairs(changes)do Add(line) end
        end
    end
    local api=C_AddOns or {}
    local loaded=api.IsAddOnLoaded or IsAddOnLoaded
    local meta=api.GetAddOnMetadata or GetAddOnMetadata
    local info=api.GetAddOnInfo or GetAddOnInfo
    local installed=Call(api.GetNumAddOns or GetNumAddOns)
    if Int(installed,0,1000000) and type(info)=="function" and type(loaded)=="function" then
        local scanned,active,unreadable=math.min(installed,512),0,0
        for i=1,scanned do
            local name=Call(info,i)
            local state=type(name)=="string" and Call(loaded,name)
            if state==true then active=active+1 elseif state~=false or type(name)~="string" then unreadable=unreadable+1 end
        end
        Add("Addon inventory | installed="..installed.." | scanned="..scanned.." | loaded="..active.." | unreadable="..unreadable)
    else Add("Addon inventory | unavailable") end
    for _,name in ipairs(SortedKeys(integrationKeys))do
        -- The retired camera integrations remain valid only in historical reports.
        if name~="DynamicCam" and name~="Cinematic" then
            local folder=name=="BugGrabber" and "!BugGrabber" or name
            Add("Integration overlap | "..name.." | "..Flag(Call(loaded,folder)))
            Add("Integration version | "..name.." | "..VersionToken(Call(meta,folder,"Version")))
        end
    end
    -- Newest activity is retained first if the export budget is reached.
    for i=#ring,1,-1 do local v=ring[i];Add(table.concat({"Event",v.seq,v.key,v.phase,v.count}," | ")) end
    local retained,trimmed=Retain(out)
    omitted=math.min(1000000000,omitted+trimmed)
    local endedWork=Call(debugprofilestop)
    local cost=type(startedWork)=="number" and type(endedWork)=="number" and endedWork>=startedWork and endedWork-startedWork<=100000 and tostring(math.floor((endedWork-startedWork)*10+.5))
    retained[#retained+1]="Evidence collection work | "..(cost or "unavailable")
    retained[#retained+1]="Evidence limits | event_evictions="..eventEvictions.." | error_evictions="..errorEvictions.." | omitted_rows="..omitted
    return retained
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
        -- The emergency copy surface must also work if Style failed to load.
        if ns.Style and ns.Style.BindFont then
            pcall(ns.Style.BindFont,title,18,false)
            pcall(ns.Style.BindFont,box,13,false)
        end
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
