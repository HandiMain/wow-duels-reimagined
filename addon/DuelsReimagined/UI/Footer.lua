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
Style.FooterCommandBadge(beta)
local betaLabel = Style.Text(beta, "BETA", 11, C.gold)
betaLabel:SetPoint("CENTER", beta, "CENTER")
betaLabel:SetJustifyH("CENTER")
beta:SetShown(not public)

-- The approved rail omits the dedicated Discord shortcut.
-- The existing dialog remains reachable through the registered Search action.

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

-- One responsive placement owner for the approved three-zone footer.
-- Version/build at left; one featured four-action dock; flat tools at right.
local destinations=Window.footerDestinations
local groups={
    {buttons={handbook,destinations.community,destinations.patchnotes,destinations.addonstatus},weights={1,1,1,1}},
    {buttons={edit,reset,reload},weights={1,1.12,1}},
}
local dock=CreateFrame("Frame",nil,footer)
dock:EnableMouse(false);dock:SetSize(100,62)
Style.FooterCommandRail(footer,dock)
local rules={}
for i=1,3 do
    local rule=footer:CreateTexture(nil,"OVERLAY")
    rule:SetColorTexture(.47,.32,.21,i==3 and .70 or .26)
    rule:SetSize(1,i==3 and 24 or 20)
    rules[i]=rule
end
local function FitFooter()
    local w=footer:GetWidth()
    if w<=0 then return end
    local rightPad=46 -- Existing resize hitbox exclusion zone.
    local leftPad=math.min(30,w*.022)
    local dockX,dockW=w*.215,w*.49
    local dockH=62
    dock:ClearAllPoints();dock:SetPoint("LEFT",footer,"LEFT",dockX,0)
    dock:SetSize(dockW,dockH)
    local cap=Style.FooterCommandMetrics(dockW,dockH)
    local contentX,contentW=dockX+cap,dockW-2*cap
    -- Badge is the only left-hand ornament. No duplicated navigation.
    local badgeW=math.min(48,w*.065)
    local versionW=math.max(1,math.min(132,dockX-leftPad-(public and 0 or badgeW+10)-12))
    version:ClearAllPoints();version:SetPoint("LEFT",footer,"LEFT",leftPad,0)
    version:SetWidth(versionW);version:SetJustifyH("LEFT")
    version:SetShown(versionW>=32)
    Style.ConstrainText(version,versionW,20,8)
    beta:ClearAllPoints();beta:SetPoint("LEFT",footer,"LEFT",leftPad+versionW+8,0)
    beta:SetSize(badgeW,math.min(24,badgeW*28/59))
    local function Place(group,x,width)
        local total=0
        for _,v in ipairs(group.weights) do total=total+v end
        local cursor=x
        for i,button in ipairs(group.buttons) do
            local bw=width*group.weights[i]/total
            button:ClearAllPoints();button:SetPoint("LEFT",footer,"LEFT",cursor,0)
            button:SetSize(bw,34)
            cursor=cursor+bw
        end
    end
    Place(groups[1],contentX,contentW)
    for i=1,2 do
        rules[i]:ClearAllPoints()
        rules[i]:SetPoint("CENTER",footer,"LEFT",contentX+contentW*(i==1 and .25 or .75),0)
    end
    local gap=math.min(24,w*.015)
    local toolsX=dockX+dockW+gap
    rules[3]:ClearAllPoints();rules[3]:SetPoint("CENTER",footer,"LEFT",toolsX-gap*.5,0)
    Place(groups[2],toolsX,math.max(1,w-rightPad-toolsX))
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
