local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end
local Style, Motion, Settings, Window = ns.Style, ns.Motion, ns.Settings, ns.Window
local C, footer, frame = Style.color, Window.footer, Window.frame
local Footer = {}
ns.Footer = Footer
local iconBase = "Interface\\AddOns\\DuelsReimagined\\Media\\Controls\\"

local installed,public
if ns.UpdateNotices and ns.UpdateNotices.GetBuildPresentation then
    installed,public=ns.UpdateNotices.GetBuildPresentation(ns.PatchNotesData and ns.PatchNotesData[1])
end
local version = Style.Text(footer, installed and ("v"..installed) or "Version Test Build", 11, C.footerMuted)
if not installed and ns.Localization then ns.Localization.Bind(version,"Version Test Build") end
version:SetPoint("LEFT", footer, "LEFT", 22, 0)
local beta = CreateFrame("Frame", nil, footer)
beta:SetSize(48, 22)
beta:SetPoint("LEFT", version, "RIGHT", 9, 0)
Style.Fill(beta, C.header)
Style.Border(beta, C.goldDim)
local betaLabel = Style.Text(beta, "BETA", 11, C.gold)
betaLabel:SetPoint("CENTER", beta, "CENTER")
betaLabel:SetJustifyH("CENTER")
beta:SetShown(not public)

local discord = CreateFrame("Button", nil, footer)
discord:SetSize(28, 28)
discord:SetPoint("LEFT", public and version or beta, "RIGHT", 11, 0)
discord:RegisterForClicks("LeftButtonUp")
local discordIcon = discord:CreateTexture(nil, "ARTWORK")
discordIcon:SetAllPoints(discord)
discordIcon:SetTexture(iconBase .. "discord.tga")
discordIcon:SetVertexColor(0.345, 0.396, 0.949)
ns.Chrome.Sharp(discordIcon)
discord:SetScript("OnEnter", function()
    discordIcon:SetVertexColor(0.52, 0.57, 1)
end)
discord:SetScript("OnLeave", function()
    discordIcon:SetVertexColor(0.345, 0.396, 0.949)
end)
ns.Widgets.PressFeedback(discord, nil, {
    corner=8, clickAlpha=0.34,
})
ns.Tooltips.Bind(discord, function() return {
    title = L("Duels Reimagined Discord"),
    detail = L("Community invite is coming soon."),
} end)

local function FooterButton(label, width, detail)
    local button = CreateFrame("Button", nil, footer)
    button:SetSize(width, 30)
    button:RegisterForClicks("LeftButtonUp")
    if button.SetMotionScriptsWhileDisabled then
        button:SetMotionScriptsWhileDisabled(true)
    end
    local hover = Style.FeedbackOverlay(button, {
        corner=9, fill=C.goldDim, edge=C.gold, shine=0.58, rim=0.74,
    })
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(15, 15)
    icon:SetTexture(iconBase .. "reset.tga")
    icon:SetPoint("LEFT", button, "LEFT", 4, 0)
    ns.Chrome.Sharp(icon)
    local title = Style.Text(button, label, 12, C.footerText)
    if ns.Localization then ns.Localization.Bind(title,label) end
    Style.ConstrainButtonLabel(button, title, 25, 9, 9)
    title:SetJustifyH("LEFT")
    button.icon, button.hover, button.title = icon, hover, title
    button:SetScript("OnEnter", function(self)
        if self:IsEnabled() then Motion.Fade(hover, 0.28, 0.13) end
     end)
    button:SetScript("OnLeave", function(self)
        Motion.Fade(hover, 0, 0.13)
    end)
    ns.Widgets.PressFeedback(button, hover, {
        corner=9, hoverAlpha=0.24, clickAlpha=0.43,
    })
    ns.Tooltips.Bind(button, function(self)
        return { title = L(label),
            detail = L(self:IsEnabled() and detail or
                (label == "Reload UI" and "No setting currently requires a reload." or
                 "Window size and Menu Scale are already at their defaults.")) }
    end)
    return button
end

-- Match the existing bronze navigation buttons exactly: one shared
-- plate, live localized label, gold native glyph and press/hover owner.
local function UtilityAction(label,glyph,title,detail)
    local button=CreateFrame("Button",nil,footer)
    button:SetSize(108,30)
    Style.MenuButton(button,glyph,label,{glyph=glyph,compactBelow=82})
    if ns.Localization then ns.Localization.Bind(button.label,label) end
    ns.Tooltips.Bind(button,function()return {title=L(title),detail=L(detail)}end)
    return button
end
local handbook=UtilityAction("Handbook","book","Duelist's Handbook","Open the tutorial.")
handbook:SetPoint("LEFT",discord,"RIGHT",8,0)
local function OpenHandbook()
    if not ns.Handbook then return end
    local ok,why=ns.Handbook.Open()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,handbook) end
end
handbook:SetScript("OnClick",OpenHandbook)
ns.Search.Register("footer:handbook","Duelist's Handbook","Footer","Open the tutorial",OpenHandbook)

local edit = UtilityAction("Edit Mode","move","Edit Mode","Arrange and align all duel visuals in one layout editor.")
edit:SetPoint("LEFT",handbook,"RIGHT",6,0)
local function OpenEdit()
    local ok,why=ns.EditMode.Open()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,edit)end
end
edit:SetScript("OnClick",OpenEdit)
ns.Search.Register("footer:edit-mode","Edit Mode","Footer","Arrange and align duel visuals",OpenEdit)

local reset = FooterButton("Reset window", 132,
    "Restore default dimensions and 100% Menu Scale.")
reset:SetPoint("LEFT", edit, "RIGHT", 6, 0)
reset:SetScript("OnClick", function()
    if not Window.IsDefault() then
        Window.ResetWindow()
        if ns.Feedback then ns.Feedback.Toast(L("Window layout restored"), reset) end
    end
end)

local reload = FooterButton("Reload UI", 110, "Apply a setting that requires a reload.")
reload:SetPoint("LEFT", reset, "RIGHT", 12, 0)
reload:SetScript("OnClick", function()
    if Settings.NeedsReload() and type(ReloadUI) == "function" then ReloadUI() end
end)

-- A real in-addon popup, but never an invented external invite.
local modal = CreateFrame("Frame", "DuelsReimaginedDiscordPopup", frame)
modal:SetAllPoints(frame)
modal:SetFrameLevel(frame:GetFrameLevel() + 65)
modal:EnableMouse(true)
Style.Fill(modal, { 0.015, 0.019, 0.025, 0.79 })
local dialog = CreateFrame("Frame", nil, modal)
dialog:SetSize(416, 202)
dialog:SetPoint("CENTER", frame, "CENTER")
dialog:SetFrameLevel(modal:GetFrameLevel() + 1)
dialog:EnableMouse(true)
Style.Fill(dialog, C.nav)
Style.Border(dialog, C.goldDim)
local logo = dialog:CreateTexture(nil, "ARTWORK")
logo:SetTexture(iconBase .. "discord.tga")
logo:SetSize(33, 33)
logo:SetPoint("TOP", dialog, "TOP", 0, -22)
logo:SetVertexColor(0.345, 0.396, 0.949)
ns.Chrome.Sharp(logo)
local heading = Style.Text(dialog, "Duels Reimagined Discord", 18, C.pale)
heading:SetPoint("TOP", logo, "BOTTOM", 0, -10)
heading:SetJustifyH("CENTER")
local message = Style.Text(dialog, "COMING SOON", 14, C.gold)
message:SetPoint("TOP", heading, "BOTTOM", 0, -7)
message:SetWidth(380)
message:SetJustifyH("CENTER")
message:SetWordWrap(true)

-- One existing popup owner now supports a safe, selectable GitHub URL.
-- The WoW client cannot open browsers or set the OS clipboard directly.
local linkText = ""
local copyBox = CreateFrame("EditBox", nil, dialog)
copyBox:SetSize(378, 32)
copyBox:SetAutoFocus(false)
copyBox:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
Style.BindFont(copyBox, 12)
copyBox:SetTextColor(unpack(C.text))
copyBox:SetJustifyH("CENTER")
copyBox:SetPoint("TOP", message, "BOTTOM", 0, -16)
copyBox:SetMaxLetters(256)
Style.Fill(copyBox, C.body)
Style.Border(copyBox, C.goldDim)
copyBox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
copyBox:SetScript("OnTextChanged", function(self, userInput)
    if userInput and self:GetText() ~= linkText then self:SetText(linkText) end
end)
copyBox:Hide()
local close = Style.Action(dialog, "Close", "footer")
if ns.Localization then ns.Localization.Bind(close.label,"Close") end
close:SetSize(112, 30)
close:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 16)
function Footer.ClosePopup()
    copyBox:ClearFocus()
    Motion.Stop(modal, 1)
    modal:Hide()
    ns.Tooltips.Hide(nil, true)
end
local function OpenDialog()
    if ns.Header and ns.Header.IsFolded and ns.Header.IsFolded() then return false end
    ns.Tooltips.Hide(nil, true)
    modal:SetAlpha(0)
    modal:Show()
    Motion.Fade(modal, 1, Motion.Duration("quick"))
    return true
end
function Footer.ShowPopup()
    dialog:SetHeight(202)
    logo:Show()
    heading:SetText(L("Duels Reimagined Discord"))
    heading:ClearAllPoints()
    heading:SetPoint("TOP", logo, "BOTTOM", 0, -10)
    message:SetText(L("COMING SOON"))
    copyBox:Hide()
    OpenDialog()
end
function Footer.ShowCommunityLink(title, url)
    if type(title) ~= "string" or type(url) ~= "string" then return end
    -- Only explicit public URLs belonging to this repository are allowed.
    local prefix = "https://github.com/HandiMain/wow-duels-reimagined/issues/new?template="
    if url ~= prefix .. "bug-report.yml" and
       url ~= prefix .. "feature-request.yml" and
       url ~= "https://github.com/HandiMain/wow-duels-reimagined/releases" then return end
    dialog:SetHeight(218)
    logo:Hide()
    heading:SetText(L(title))
    heading:ClearAllPoints()
    heading:SetPoint("TOP", dialog, "TOP", 0, -30)
    message:SetText(L("Select the link, press Ctrl+C, then paste it into your browser."))
    copyBox:Show()
    linkText = url
    copyBox:SetText(url)
    if OpenDialog() then
        copyBox:SetFocus()
        copyBox:HighlightText()
        return true
    end
    return false
end
function Footer.ShowReleaseLink()
    return Footer.ShowCommunityLink("Duels Reimagined releases",
        "https://github.com/HandiMain/wow-duels-reimagined/releases")
end
copyBox:SetScript("OnEscapePressed", Footer.ClosePopup)
copyBox:SetScript("OnEnterPressed", Footer.ClosePopup)
close:SetScript("OnClick", Footer.ClosePopup)
ns.Tooltips.Bind(close, function() return {
    title = L("Close dialog"),
    detail = L("Return to Duels Reimagined."),
} end)
modal:SetScript("OnMouseDown", Footer.ClosePopup)
modal:Hide()
frame:HookScript("OnHide", function() modal:Hide() end)
if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, "DuelsReimaginedDiscordPopup")
end
discord:SetScript("OnClick", Footer.ShowPopup)

-- Responsive room for Addon Status + Community + Patch Notes + Options.
-- Preserve all existing controls even on the smallest supported window.
local function FitFooter()
    -- Navigation fits its existing right group first. Allocate only the
    -- remaining width between Discord and that group, including the actual
    -- localized version label. Never change any right-hand destination.
    local available=footer:GetWidth()-187-Window.utility:GetWidth()-8
        -(22+version:GetWidth()+(public and 0 or 57)+11+28+8)
    local compact=available<458
    local resetWidth,reloadWidth=compact and 47 or 132,compact and 51 or 110
    local actionWidth=math.min(108,math.max(28,(available-resetWidth-reloadWidth-18)/2))
    if available<172 then
        -- Extreme compact text/font combinations keep all four actions,
        -- with the shared bronze pair in icon mode and smaller utilities.
        resetWidth=math.max(28,math.min(47,(available-74)/2))
        reloadWidth=resetWidth
        actionWidth=math.min(108,math.max(28,(available-resetWidth-reloadWidth-18)/2))
    end
    handbook:SetWidth(actionWidth)
    edit:SetWidth(actionWidth);edit:ClearAllPoints();edit:SetPoint("LEFT",handbook,"RIGHT",6,0)
    reset:SetWidth(resetWidth)
    reload:SetWidth(reloadWidth)
    for _,b in ipairs({reset,reload})do
        b.icon:SetShown(not compact)
        b.title:ClearAllPoints()
        b.title:SetPoint("LEFT",b,"LEFT",compact and 3 or 25,0)
        b.title:SetPoint("RIGHT",b,"RIGHT",-3,0)
        b.title:SetJustifyH(compact and "CENTER" or "LEFT")
        local caption=b==reset and (compact and "Reset" or "Reset window") or (compact and "Reload" or "Reload UI")
        if ns.Localization then ns.Localization.Bind(b.title,caption) else b.title:SetText(caption) end
        Style.ConstrainText(b.title,b:GetWidth()-(compact and 6 or 28),25,9)
    end
    reset:ClearAllPoints();reset:SetPoint("LEFT",edit,"RIGHT",6,0)
    reload:ClearAllPoints();reload:SetPoint("LEFT",reset,"RIGHT",6,0)
end
frame:HookScript("OnSizeChanged", FitFooter)
Window.utility:HookScript("OnSizeChanged",FitFooter)
if type(hooksecurefunc)=="function" then
    pcall(hooksecurefunc,version,"SetText",FitFooter)
    pcall(hooksecurefunc,version,"SetFont",FitFooter)
end
FitFooter()

function Footer.Refresh()
    local resetReady, reloadReady = not Window.IsDefault(), Settings.NeedsReload()
    reset:SetEnabled(resetReady)
    reload:SetEnabled(reloadReady)
    reset:SetAlpha(resetReady and 1 or 0.36)
    reload:SetAlpha(reloadReady and 1 or 0.36)
    reset.icon:SetVertexColor(unpack(C.gold))
    reload.icon:SetVertexColor(unpack(C.gold))
    if not resetReady then Motion.Stop(reset.hover, 0) end
    if not reloadReady then Motion.Stop(reload.hover, 0) end
end
Footer.Refresh()
ns.Theme.Refresh()

-- Search uses the same enabled gates as the corresponding footer buttons.
ns.Search.Register("footer:discord", "Discord community", "Footer",
    "Open the Coming Soon community dialog", Footer.ShowPopup)
ns.Search.Register("footer:reset-window", "Reset window", "Footer",
    "Restore window dimensions and menu scale defaults", function()
        if reset:IsEnabled() then
            Window.ResetWindow()
            if ns.Feedback then ns.Feedback.Toast(L("Window layout restored"), reset) end
        end
    end, function() return reset:IsEnabled() end)
ns.Search.Register("footer:reload-ui", "Reload UI", "Footer",
    "Reload only when a setting needs it", function()
        if reload:IsEnabled() and type(ReloadUI) == "function" then ReloadUI() end
    end, function() return reload:IsEnabled() end)
ns.Search.Register("setting:menuScale", "Menu Scale", "Header",
    "Change size between 65 and 120 percent; right click to reset", function()
        Window.HighlightMenuScale()
    end)
