local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end
-- One public command catalogue supplies both dispatch and chat help.
-- Only registered player commands are dispatched.
local commands, ordered = {}, {}
local function Register(name, group, description, action, available, hidden)
    assert(not commands[name], "Duplicate slash command")
    local entry={name=name,group=group,description=description,action=action,available=available}
    commands[name]=entry;if not hidden then ordered[#ordered+1]=entry end
end
local function Chat(line)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(line)
    else print(line) end
end
local function Tell(message)
    Chat("|cffd8b36aDuels Reimagined|r |cffc4c4c4"..message.."|r")
end
local function Combat()
    if type(InCombatLockdown)~="function" then return false end
    local ok,value=pcall(InCombatLockdown)
    if not ok or (type(issecretvalue)=="function" and issecretvalue(value)) then return true end
    return value~=false and value~=nil
end
local function SafeOpen()
    if Combat() then Tell(L("Finish combat before opening Duels."));return false end
    if ns.EditMode and ns.EditMode.IsActive() then Tell(L("Finish editing your layout first."));return false end
    return true
end
local function EnsureWindow()
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    return ns.Window.frame:IsShown()
end
local function Destination(id)
    return function()
        if not SafeOpen() then return end
        local item=ns.Search.entries[id]
        if not item then Tell(L("This page is unavailable."));return end
        if item.available then
            local ok,available=pcall(item.available)
            if not ok or available~=true then Tell(L("This page is unavailable right now."));return end
        end
        if EnsureWindow() then ns.Search.Open(item) end
    end
end
local function Page(section,page) return Destination("page:"..section..":"..page) end
local function Setting(key) return Destination("setting:"..key) end
local function Help()
    Chat("|cffd8b36a"..L("Duels Reimagined - Available Commands").."|r")
    local group
    for _,entry in ipairs(ordered) do
        if not entry.available or entry.available() then
            if group~=entry.group then
                group=entry.group;Chat("|cffd8b36a"..L(group).."|r")
            end
            local suffix=entry.name=="" and "" or " "..entry.name
            Chat("  |cffffdc80/duels"..suffix.."|r  |cffbfbfbf"..L(entry.description).."|r")
        end
    end
end
Register("","General","Open or close the addon.",function()
    if ns.Window.frame:IsShown() or SafeOpen() then ns.Window.Toggle() end
end)
Register("help","General","Display available commands.",Help)
Register("options","General","Open addon settings.",Page("options","options"))
Register("handbook","General","Open the Duelist's Handbook.",function()
    if SafeOpen() then local ok,why=ns.Handbook.Open();if not ok then Tell(L(why or "Handbook unavailable.")) end end
end)
Register("status","General","Open Addon Status.",Page("addonstatus","status"))
Register("diagnostics","General","Open diagnostics.",function()
    if SafeOpen() then
        local ok=ns.DiagnosticsUI and type(ns.DiagnosticsUI.Open)=="function" and pcall(ns.DiagnosticsUI.Open)
        if not ok and ns.DeveloperEvidence then ns.DeveloperEvidence.OpenFallback() end
    end
end)
-- Explicit opt-in; the existing inspector owns its timer, wrappers and cleanup.
Register("diagnostics record","General","Start or stop a 60-second performance recording.",function()
    if not SafeOpen() then return end
    local P=ns.PerformanceInspector
    if not P or type(P.Start)~="function" or type(P.Stop)~="function" then
        Tell(L("Performance recording is unavailable."));return
    end
    if P.IsActive() then
        local ok,why=P.Stop()
        Tell(L(ok and "Recording stopped. Run a diagnostics scan to include the results." or why or "Performance recording is unavailable."))
    else
        local ok,why=P.Start()
        Tell(L(ok and "Recording for 60 seconds. Reproduce the issue, then run a diagnostics scan." or why or "Performance recording is unavailable."))
    end
end)
-- Present only when the offline test harness supplies a diagnostic adapter.
if ns.DuelMeterResearch then
Register("diagnostics meter","General",nil,function()
    if not SafeOpen() then return end
    local _,channel
    if ns.UpdateNotices then _,channel=ns.UpdateNotices.GetBuild() end
    local P=ns.DuelMeterResearch
    if (channel~="beta" and channel~="dev") or not P then
        Tell("Meter diagnosis is unavailable on this build.");return
    end
    if P.IsActive() then P.Stop();return end
    local ok,why=P.Arm(function()
        local report=P.GetReport()
        if type(report)=="string" then
            for line in report:gmatch("[^\n]+") do Tell(line) end
        end
    end)
    Tell(why or (ok and "Meter diagnosis armed." or "Meter diagnosis unavailable."))
end,nil,true)
end
Register("hall","Competition","Open the Hall.",Page("hall","overview"))
Register("profile","Competition","Open your Duelist Profile.",function()
    if SafeOpen() and EnsureWindow() and not ns.CompetitiveUI.OpenMyProfile() then Tell(L("Your profile is unavailable right now.")) end
end)
-- Public builds keep live spectator commands but no developer simulations.
local function TestingBuild()
    if not ns.UpdateNotices or not ns.UpdateNotices.GetBuild then return false end
    local _,channel=ns.UpdateNotices.GetBuild()
    return channel=="dev" or channel=="beta"
end
if TestingBuild() then
    -- Read only the last automatic capture. Never arm a probe.
    Register("diagnostics meter status","General",nil,function()
        if not SafeOpen() then return end
        local _,channel
        if ns.UpdateNotices then _,channel=ns.UpdateNotices.GetBuild() end
        local P=ns.DuelMeter
        if (channel~="beta" and channel~="dev") or not P then Tell("Meter diagnosis is unavailable on this build.");return end
        Tell("Automatic meter: "..P.GetAutomaticStatus())
        if ns.DuelResult and ns.DuelResult.GetMeterPresentationStatus then
            Tell("Result fields: "..ns.DuelResult.GetMeterPresentationStatus())
        end
        local report=P.GetReport()
        if type(report)=="string" then
            local latest
            for line in report:gmatch("[^\n]+") do
                if line:find("^Attempt ") then latest=line
                elseif line:find("^Observed combat span:") or line:find("^Source above category:") or line:find("^DamageDone:") or line:find("^DamageTaken:") then Tell(line) end
            end
            if latest then Tell(latest) end
        end
    end,nil,true)
    Register("inspect test","Competition",nil,function()
        if SafeOpen() and EnsureWindow() then
            if not ns.CompetitiveUI.OpenInspectionPreview or not ns.CompetitiveUI.OpenInspectionPreview() then Tell(L("Preview unavailable")) end
        end
    end,nil,true)
end
Register("titles","Competition","Browse your Duelist Titles.",function()
    if SafeOpen() and EnsureWindow() and not ns.CompetitiveUI.OpenMyTitles() then Tell(L("Your titles are unavailable right now.")) end
end)
Register("collections","Competition","Browse your Duelist Collections.",function()
    if SafeOpen() and EnsureWindow() and not ns.CompetitiveUI.OpenMyCollections() then Tell(L("Your collections are unavailable right now.")) end
end)
Register("leaderboard","Competition","View the leaderboard.",Page("leaderboard","standings"))
Register("history","Competition","View your match history.",Page("matchhistory","history"))
if not ns.Client or ns.Client.CombatReviewEnabled~=false then
    Register("review","Competition","Open Combat Review.",Page("review","combat-review"))
end
Register("achievements","Competition","View your achievements.",Page("achievements","achievements"))
Register("tournaments","Competition","Open tournaments.",Page("tournaments","overview"))
-- Temporary C08 development commands. All samples use the existing HUD
-- selector; neither selection nor rehearsal joins a tournament.
local function SpectatorCommand(mode)
    return function()
        if not SafeOpen() then return end
        local ok,why=ns.TournamentHUD.StartLocalSpectator(mode)
        if not ok then Tell(L(why or "Preview unavailable")) end
    end
end
if TestingBuild() then
    Register("spectate test","Competition","Start a simulated tournament spectator match.",SpectatorCommand("test"))
    Register("spectate replay","Competition","Restart the simulated spectator match.",SpectatorCommand("test"))
end
Register("spectate watch","Competition","Observe two manually selected players (target and focus).",SpectatorCommand("watch"))
Register("spectate tournament","Competition","Watch the targeted tournament organizer.",function()
    if not SafeOpen() then return end
    local ok,why=ns.TournamentSpectator.Start();Tell(L(why or "Tournament spectator unavailable right now."))
end)
Register("spectate stop","Competition","Stop watching or testing.",function()
    if ns.TournamentSpectator.Stop() then return end
    if ns.TournamentHUD.CancelLocalSpectator() then ns.DuelHUD.Refresh() end
end)

if TestingBuild() then
    Register("finale test","Competition","Preview the tournament awards ceremony.",function()
        if not SafeOpen() then return end
        local ok,why=ns.TournamentCeremony.Preview()
        if not ok then Tell(L(why or "Preview unavailable")) end
    end)
    Register("finale stop","Competition","Close the temporary ceremony preview.",function()
        ns.TournamentCeremony.StopPreview()
    end)
end
Register("champions","Competition","Open the Hall of Champions.",Page("tournaments","champions"))
Register("wargames","Competition","Open War Games.",Page("wargames","player"),function()return ns.Client.IsRetail() end)
Register("hud","Interface","Toggle the Duel HUD.",function()
    if Combat() then Tell(L("Finish combat before changing the Duel HUD."));return end
    local enabled=not ns.Settings.Get("duelHUDEnabled")
    ns.Settings.Set("duelHUDEnabled",enabled)
    Tell(L(enabled and "Duel HUD enabled." or "Duel HUD disabled."))
end)
Register("hud reset","Interface","Reset the Duel HUD position and scale.",function()
    if not SafeOpen() then return end
    ns.Settings.ResetDuelHUDPosition();ns.Settings.Reset("duelHUDScale")
    Tell(L("Duel HUD position and scale reset."))
end)
Register("edit","Interface","Edit the countdown layout.",function()
    if ns.EditMode.IsActive() then ns.EditMode.Cancel(true);return end
    local ok,why=ns.EditMode.Open("countdown")
    if not ok then Tell(L(why or "Layout unavailable.")) end
end)
Register("countdown","Interface","Open countdown settings.",Setting("duelCountdownVisual"))
Register("notifications","Interface","Open notification settings.",Setting("notificationEnabled"))
Register("sounds","Interface","Open combat sound settings.",Setting("duelCountdownSoundPack"))
Register("community","Community","Open the community page.",Page("community","community"))
Register("share","Community","Share Duels Reimagined.",function()
    if SafeOpen() and EnsureWindow() then
        if ns.Header and ns.Header.IsFolded and ns.Header.IsFolded() then ns.Header.Fold(false) end
        if ns.CommunitySharing then ns.CommunitySharing.OpenAddon() end
    end
end)
Register("patchnotes","Community","Read the latest patch notes.",function()
    local latest=ns.PatchNotesData and ns.PatchNotesData[1]
    if latest then Page("patchnotes",latest.key)() else Tell(L("Patch notes are unavailable.")) end
end)
local function Dispatch(message)
    message=(type(message)=="string" and message or ""):lower():gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," ")
    local entry=commands[message]
    if entry then
        if entry.available and not entry.available() then
            Tell(L("This command is unavailable on your client."));return
        end
        entry.action();return
    end
    Tell(L("Unknown command. Type /duels help for available commands."))
end

SLASH_DUELSREIMAGINED1="/duels"
SlashCmdList.DUELSREIMAGINED=Dispatch

-- Native assignments belong to Blizzard; reuse existing command actions.
BINDING_HEADER_DUELSREIMAGINED="Duels Reimagined"
local bindings={
    TOGGLE={"Open / Close Duels Reimagined",""},
    HALL={"Open Duel Hall","hall"},
    PROFILE={"Open Duelist Profile","profile"},
    LEADERBOARD={"Open Leaderboard","leaderboard"},
    HISTORY={"Open Match History","history"},
    REVIEW={"Open Combat Review","review"},
    ACHIEVEMENTS={"Open Achievements","achievements"},
    TOURNAMENTS={"Open Tournaments","tournaments"},
    CHAMPIONS={"Open Hall of Champions","champions"},
    WARGAMES={"Open War Games (Retail only)","wargames"},
    HUD={"Show / Hide Duel Widget","hud"},
    OPTIONS={"Open Options","options"},
    HANDBOOK={"Open Duelist's Handbook","handbook"},
    WHEEL={"Duelist Action Wheel (hold)"},
}
if ns.Client and ns.Client.CombatReviewEnabled==false then bindings.REVIEW=nil end
for id,entry in pairs(bindings) do
    local globalName="BINDING_NAME_DR_"..id
    if ns.Localization and ns.Localization.BindBindingName then
        ns.Localization.BindBindingName(globalName,entry[1])
    else _G[globalName]=entry[1] end
end
function DuelsReimagined_InvokeBinding(id,phase)
    -- Always deliver release to the wheel, including when a safety gate
    -- changed after key-down. The wheel revalidates before dispatch.
    if id=="WHEEL" then
        if ns.ActionWheel then ns.ActionWheel.HandleBinding(phase,DuelsReimagined_InvokeBinding) end
        return
    end
    local entry=bindings[id]
    if not SafeOpen() then return end
    if type(GetCurrentKeyBoardFocus)=="function" then
        local ok,focus=pcall(GetCurrentKeyBoardFocus)
        if not ok or (type(issecretvalue)=="function" and issecretvalue(focus)) or focus~=nil then return end
    end
    if entry then Dispatch(entry[2]);return end
    local wheel=ns.ActionWheel
    if not wheel or not wheel.GetDispatch then return end
    local kind,value=wheel.GetDispatch(id)
    if kind=="route" then Destination(value)()
    elseif kind=="command" then Dispatch(value)
    elseif kind=="quick" then ns.QuickActions.Open({key=value,group="shortcuts"})
    elseif kind=="review" then
        local row=ns.QuickActions.GetLatestReview()
        if row then ns.QuickActions.Open(row) end
    end
end
