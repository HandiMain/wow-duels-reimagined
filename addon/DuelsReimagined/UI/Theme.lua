local _, ns = ...
local Style = ns.Style
local Settings = ns.Settings

local Theme = {}
ns.Theme = Theme

local skin
local registered

function Theme.IsLoaded()
    local query=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(query)=="function" then
        local ok,loaded=pcall(query,"EllesmereUI")
        if ok and (not issecretvalue or not issecretvalue(loaded)) then return loaded==true end
    end
    return type(_G.EllesmereUI)=="table" and type(_G.EllesmereUI.RegisterSkin)=="function"
end

function Theme.IsAvailable()
    if type(skin) ~= "table" then return false end
    if type(skin.IsEnabled) == "function" then
        local ok, enabled = pcall(skin.IsEnabled)
        if not ok or not enabled then return false end
    end
    return true
end

-- Shared optional match resolution; cosmetic renderers may preserve their
-- own font choice when matching is disabled or the provider is unavailable.
function Theme.GetMatchedFont()
    if Theme.IsAvailable() and Settings.Get("matchFont") and type(skin.GetFont)=="function" then
        local ok,path=pcall(skin.GetFont)
        if ok and (not issecretvalue or not issecretvalue(path)) and type(path)=="string" and path~="" then return path end
    end
end

function Theme.Refresh()
    local font=Theme.GetMatchedFont()

    -- EllesmereUI's active match takes priority over the saved manual pick.
    -- With no matching provider, the user's chosen SharedMedia font applies;
    -- otherwise Style falls back to Blizzard's locale-appropriate default.
    if not font and ns.Fonts and type(ns.Fonts.Resolve) == "function" then
        font = ns.Fonts.Resolve(Settings.Get("fontChoice"))
    end
    if ns.LivingSurfaces and ns.LivingSurfaces.Refresh then ns.LivingSurfaces.Refresh() end
    Style.ApplyTheme(font)
    if ns.Chrome then ns.Chrome.Refresh() end
    if ns.Window and ns.Window.RefreshTheme then ns.Window.RefreshTheme() end
    if ns.Navigation and ns.Navigation.RefreshSelection then
        ns.Navigation.RefreshSelection()
    end
    if ns.Options and ns.Options.Refresh then
        ns.Options.Refresh()
    end
    if ns.AddonStatus and ns.AddonStatus.Refresh then
        ns.AddonStatus.Refresh()
    end
    if ns.WarGamesUI and ns.WarGamesUI.Refresh then
        ns.WarGamesUI.Refresh()
    end
    if ns.CompetitiveUI and ns.CompetitiveUI.Refresh then ns.CompetitiveUI.Refresh() end
    if ns.Footer and ns.Footer.Refresh then ns.Footer.Refresh() end
end

-- Register only through the documented, optional third-party appearance API.
-- Never call S.Shell: it would remove the original Duels window artwork.
local function RegisterEllesmere()
    local eui = _G.EllesmereUI
    if registered or not eui or type(eui.RegisterSkin) ~= "function" then return end
    registered=true
    local ok=pcall(eui.RegisterSkin, "DuelsReimagined", function(S)
        if type(S) ~= "table" then return end
        skin = S
        if type(S.OnLooksChanged) == "function" then
            pcall(S.OnLooksChanged, function()
                Theme.Refresh()
            end)
        end
        Theme.Refresh()
    end)
    if not ok then registered=nil end
end
RegisterEllesmere()
-- A late-loaded provider must register once and repaint its real availability.
local integrationLoader=CreateFrame("Frame")
integrationLoader:RegisterEvent("ADDON_LOADED")
integrationLoader:SetScript("OnEvent",function(self,_,name)
    if name~="EllesmereUI" then return end
    RegisterEllesmere()
    if ns.Options and ns.Options.RefreshIntegrations then ns.Options.RefreshIntegrations() end
    if registered then self:UnregisterEvent("ADDON_LOADED") end
end)
if registered then integrationLoader:UnregisterEvent("ADDON_LOADED") end
