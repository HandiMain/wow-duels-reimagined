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
Style.FooterDockSurface(beta,beta,"button","BACKGROUND",0)
local betaLabel = Style.Text(beta, "BETA", 11, C.gold)
betaLabel:SetPoint("CENTER", beta, "CENTER")
betaLabel:SetJustifyH("CENTER")
beta:SetShown(not public)

local discord = CreateFrame("Button", nil, footer)
discord:SetSize(28, 28)
discord:SetPoint("LEFT", public and version or beta, "RIGHT", 11, 0)
discord:RegisterForClicks("LeftButtonUp")
local discordIcon = discord:CreateTexture(nil, "ARTWORK")
local _,discordAspect=Style.RecordsPageGlyph(discordIcon,"discord")
discordIcon:SetSize(25,25/discordAspect)
discordIcon:SetPoint("CENTER",discord,"CENTER")
discordIcon:SetVertexColor(1,1,1)
discord:SetScript("OnEnter", function()
    discordIcon:SetVertexColor(1,.95,.82)
end)
discord:SetScript("OnLeave", function()
    discordIcon:SetVertexColor(1,1,1)
end)
ns.Widgets.PressFeedback(discord, nil, {
    corner=8, clickAlpha=0.34,
})
ns.Tooltips.Bind(discord, function() return {
    title = L("Duels Reimagined Discord"),
    detail = L("Community invite is coming soon."),
} end)

local function FooterButton(label, width, detail)
    local button=CreateFrame("Button",nil,footer)
    button:SetSize(width,34)
    if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
    local visual=Style.MenuButton(button,"reset",label,{footerDock=true,utility=true,
        emblemTexture=iconBase.."reset.tga",tint=C.gold})
    button.title=visual.label
    if ns.Localization then ns.Localization.Bind(visual.label,label) end
    ns.Tooltips.Bind(button,function(self)
        return {title=L(label),detail=L(self:IsEnabled() and detail or
            (label=="Reload UI" and "No setting currently requires a reload." or
            "Window size and Menu Scale are already at their defaults."))}
    end)
    return button
end

local function UtilityAction(label,glyph,title,detail)
    local button=CreateFrame("Button",nil,footer)
    button:SetSize(108,34)
    Style.MenuButton(button,glyph,label,{footerDock=true,utility=glyph=="move"})
    if ns.Localization then ns.Localization.Bind(button.label,label) end
    ns.Tooltips.Bind(button,function()return {title=L(title),detail=L(detail)}end)
    return button
end
local handbook=UtilityAction("Handbook","book","Duelist's Handbook","Open the tutorial.")
local function OpenHandbook()
    if not ns.Handbook then return end
    local ok,why=ns.Handbook.Open()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,handbook) end
end
handbook:SetScript("OnClick",OpenHandbook)
ns.Search.Register("footer:handbook","Duelist's Handbook","Footer","Open the tutorial",OpenHandbook)

local edit = UtilityAction("Edit Mode","move","Edit Mode","Arrange and align all duel visuals in one layout editor.")
local function OpenEdit()
    local ok,why=ns.EditMode.Open()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,edit)end
end
edit:SetScript("OnClick",OpenEdit)
ns.Search.Register("footer:edit-mode","Edit Mode","Footer","Arrange and align duel visuals",OpenEdit)

local reset = FooterButton("Reset window", 132,
    "Restore default dimensions and 100% Menu Scale.")
reset:SetScript("OnClick", function()
    if not Window.IsDefault() then
        Window.ResetWindow()
        if ns.Feedback then ns.Feedback.Toast(L("Window layout restored"), reset) end
    end
end)

local reload = FooterButton("Reload UI", 110, "Apply a setting that requires a reload.")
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

-- One responsive placement owner for the dock. The existing buttons
-- retain their handlers, labels, tooltips and availability predicates.
local destinations=Window.footerDestinations
local groups={
    {buttons={handbook,destinations.community,destinations.patchnotes,destinations.addonstatus},weights={104,116,112,124}},
    {buttons={edit,reset,reload},weights={110,118,108}},
}
local separators={}
for i,group in ipairs(groups) do
    local anchor=CreateFrame("Frame",nil,footer)
    anchor:EnableMouse(false);anchor:SetSize(100,48);group.anchor=anchor
    Style.FooterDockSurface(footer,anchor,"group","ARTWORK",-2)
    if i==1 then Style.FooterDockHighlight(footer,anchor) end
    local rule=Style.Fill(footer,C.goldDim,"ARTWORK")
    rule:ClearAllPoints();rule:SetSize(1,30);rule:SetAlpha(.65)
    separators[i]=rule
end
local function FitFooter()
    local w=footer:GetWidth()
    if w<=0 then return end
    local leftPad=math.min(22,w*.016)
    local rightPad=46 -- integrated resize grip exclusion zone
    local leftWidth=math.min(250,w*.19)
    local gap=math.min(24,math.max(3,w*.014))
    local pad=math.min(7,math.max(2,w*.004))
    local inner=math.min(5,math.max(1,w*.0035))
    local versionWidth=math.max(1,leftWidth-(public and 0 or 57)-39)
    version:ClearAllPoints();version:SetPoint("LEFT",footer,"LEFT",leftPad,0)
    version:SetWidth(versionWidth);version:SetJustifyH("LEFT")
    version:SetShown(versionWidth>=44)
    Style.ConstrainText(version,versionWidth,20,8)
    local groupCount=#groups
    local slots=0
    for _,g in ipairs(groups) do slots=slots+#g.buttons end
    local available=math.max(1,w-leftPad-leftWidth-rightPad-gap*groupCount-pad*2*groupCount-inner*(slots-groupCount))
    local weight=0
    for _,g in ipairs(groups) do for _,v in ipairs(g.weights) do weight=weight+v end end
    local factor=math.min(1.05,available/weight)
    local spare=math.max(0,available-weight*factor)
    local x=leftPad+leftWidth
    for i,g in ipairs(groups) do
        if i==groupCount then x=x+spare end
        separators[i]:ClearAllPoints();separators[i]:SetPoint("CENTER",footer,"LEFT",x+gap/2,0)
        x=x+gap
        local groupWidth=pad*2+inner*(#g.buttons-1)
        for _,v in ipairs(g.weights) do groupWidth=groupWidth+v*factor end
        g.anchor:ClearAllPoints();g.anchor:SetPoint("LEFT",footer,"LEFT",x,0)
        g.anchor:SetSize(groupWidth,48)
        local offset=pad
        for j,button in ipairs(g.buttons) do
            local width=g.weights[j]*factor
            button:ClearAllPoints();button:SetPoint("LEFT",footer,"LEFT",x+offset,0)
            button:SetSize(width,34)
            offset=offset+width+inner
        end
        x=x+groupWidth
    end
end
footer:HookScript("OnSizeChanged",FitFooter)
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
