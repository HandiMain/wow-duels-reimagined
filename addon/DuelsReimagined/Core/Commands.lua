local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end
-- One public command catalogue supplies both dispatch and chat help.
-- Only registered player commands are dispatched.
local commands, ordered = {}, {}
local function Register(name, group, description, action, available)
    assert(not commands[name], "Duplicate slash command")
    local entry={name=name,group=group,description=description,action=action,available=available}
    commands[name]=entry;ordered[#ordered+1]=entry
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
    if SafeOpen() then ns.DiagnosticsUI.Open() end
end)
Register("hall","Competition","Open the Hall.",Page("hall","overview"))
Register("profile","Competition","Open your Duelist Profile.",function()
    if SafeOpen() and EnsureWindow() and not ns.CompetitiveUI.OpenMyProfile() then Tell(L("Your profile is unavailable right now.")) end
end)
Register("titles","Competition","Browse your Duelist Titles.",function()
    if SafeOpen() and EnsureWindow() and not ns.CompetitiveUI.OpenMyTitles() then Tell(L("Your titles are unavailable right now.")) end
end)
Register("collections","Competition","Browse your Duelist Collections.",function()
    if SafeOpen() and EnsureWindow() and not ns.CompetitiveUI.OpenMyCollections() then Tell(L("Your collections are unavailable right now.")) end
end)
Register("leaderboard","Competition","View the leaderboard.",Page("leaderboard","standings"))
Register("history","Competition","View your match history.",Page("matchhistory","history"))
Register("review","Competition","Open Combat Review.",Page("review","combat-review"))
-- TEMPORARY S24 RESEARCH: remove when live evidence has been gathered.
if ns.DuelMeterResearch then
    Register("meter research","Research","Arm or stop the temporary post-duel meter experiment.",function()
        local probe=ns.DuelMeterResearch
        if probe.IsActive() then probe.Stop();return end
        if not SafeOpen() then return end
        local ok,message=probe.Arm(function()
            Tell(L("Meter research ended. Open Diagnostics, run Scan, then Technical details. Copy the S24 research section."))
        end)
        Tell(L(message))
    end)
end
Register("achievements","Competition","View your achievements.",Page("achievements","achievements"))
Register("tournaments","Competition","Open tournaments.",Page("tournaments","overview"))
Register("champions","Competition","Open the Hall of Champions.",Page("tournaments","champions"))
Register("wargames","Competition","Open War Games.",Page("wargames","player"),function()return ns.Client.IsRetail() end)
-- Temporary solo broadcast rehearsal.
if ns.SpectatorPreview then
    local function Preview(size)
        if not SafeOpen() then return end
        local ok,started=pcall(ns.SpectatorPreview.Start,size)
        if not ok or not started then ns.SpectatorPreview.Stop();Tell(L("Unavailable here.")) end
    end
    Register("spectest","Research","SOLO PREVIEW - SIMULATED",function()
        if ns.SpectatorPreview.IsActive() then ns.SpectatorPreview.Stop() else Preview(5) end
    end)
    for size=1,5 do
        local n=size
        Register("spectest "..n,"Research","Preview",function() Preview(n) end)
    end
    Register("spectest stop","Research","Stop preview",function() ns.SpectatorPreview.Stop() end)
    Register("spectest pause","Research","Preview",function() ns.SpectatorPreview.TogglePause() end)
end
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
}
for id,entry in pairs(bindings) do
    local globalName="BINDING_NAME_DR_"..id
    if ns.Localization and ns.Localization.BindBindingName then
        ns.Localization.BindBindingName(globalName,entry[1])
    else _G[globalName]=entry[1] end
end
function DuelsReimagined_InvokeBinding(id)
    local entry=bindings[id]
    if not entry or not SafeOpen() then return end
    if type(GetCurrentKeyBoardFocus)=="function" then
        local ok,focus=pcall(GetCurrentKeyBoardFocus)
        if not ok or (type(issecretvalue)=="function" and issecretvalue(focus)) or focus~=nil then return end
    end
    Dispatch(entry[2])
end
