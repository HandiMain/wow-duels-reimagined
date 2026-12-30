local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end
local Style, Motion, Settings, Window = ns.Style, ns.Motion, ns.Settings, ns.Window
local C, footer, frame = Style.color, Window.footer, Window.frame
local Footer = {}
ns.Footer = Footer
local iconBase = "Interface\\AddOns\\DuelsReimagined\\Media\\Controls\\"

local installed,public,buildChannel
if ns.UpdateNotices and ns.UpdateNotices.GetBuildPresentation then
    installed,public,buildChannel=ns.UpdateNotices.GetBuildPresentation()
end
local version = Style.Text(footer, installed and ("v"..installed) or "Version Test Build", 11, C.footerMuted)
if not installed and ns.Localization then ns.Localization.Bind(version,"Version Test Build") end
version:SetPoint("LEFT", footer, "LEFT", 22, 0)
local beta = CreateFrame("Frame", nil, footer)
beta:SetSize(48, 22)
beta:SetPoint("LEFT", version, "RIGHT", 9, 0)
Style.FooterCommandBadge(beta)
local betaLabel = Style.Text(beta, buildChannel=="beta" and "BETA" or "DEV", 11, C.gold)
betaLabel:SetPoint("CENTER", beta, "CENTER")
betaLabel:SetJustifyH("CENTER")
beta:SetShown(not public)

-- Restore the original blue-purple Discord shortcut and existing popup.
local discord = CreateFrame("Button", nil, footer)
discord:SetSize(28, 28)
discord:RegisterForClicks("LeftButtonUp")
local discordIcon=discord:CreateTexture(nil,"ARTWORK")
discordIcon:SetAllPoints(discord)
discordIcon:SetTexture(iconBase.."discord.tga")
discordIcon:SetVertexColor(.345,.396,.949)
ns.Chrome.Sharp(discordIcon)
discord:SetScript("OnEnter",function()discordIcon:SetVertexColor(.52,.57,1)end)
discord:SetScript("OnLeave",function()discordIcon:SetVertexColor(.345,.396,.949)end)
ns.Widgets.PressFeedback(discord,nil,{corner=5,clickAlpha=.34})
ns.Tooltips.Bind(discord,function()return {
    title=L("Duels Reimagined Discord"),
    detail="Handi’s Tavern • "..ns.CommunitySharing.DiscordInvite(),
}end)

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

-- Shared copy dialog for the fixed community destinations.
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
local message = Style.Text(dialog, "", 14, C.gold)
message:SetPoint("TOP", heading, "BOTTOM", 0, -7)
message:SetWidth(380)
message:SetJustifyH("CENTER")
message:SetWordWrap(true)

-- Only show links from the fixed list below.
-- The WoW client cannot open browsers or set the OS clipboard directly.
local linkText = ""
local copyBox = CreateFrame("EditBox", nil, dialog)
copyBox:SetSize(378, 32)
copyBox:SetAutoFocus(false)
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
local function SelectLink(url)
    linkText=url
    copyBox:SetText(url)
    copyBox:SetFocus()
    copyBox:HighlightText()
end
-- Both destinations are fixed locally. Version reports cannot supply a URL.
local function ReleaseChoice(label,offset,getUrl)
    local button=Style.Action(dialog,label,"footer")
    button:SetSize(174,30)
    button:SetPoint("TOP",dialog,"TOP",offset,-104)
    button:SetScript("OnClick",function() SelectLink(getUrl()) end)
    button:Hide()
    return button
end
local curse=ReleaseChoice("CurseForge",-93,function() return ns.CommunitySharing.DownloadPage() end)
local github=ReleaseChoice("GitHub Releases",93,function() return ns.CommunitySharing.ProjectPage().."/releases/latest" end)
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
    return Footer.ShowCommunityLink("Handi’s Tavern", ns.CommunitySharing.DiscordInvite())
end
function Footer.ShowCommunityLink(title, url)
    if type(title) ~= "string" or type(url) ~= "string" then return end
    local share=ns.CommunitySharing
    local prefix=share.ProjectPage().."/issues/new?template="
    local isDiscord=url==share.DiscordInvite()
    if not isDiscord and url ~= prefix .. "bug-report.yml" and
       url ~= prefix .. "feature-request.yml" and
       url ~= share.DownloadPage() then return end
    local downloads=url==share.DownloadPage()
    dialog:SetHeight(downloads and 256 or isDiscord and 272 or 232)
    curse:SetShown(downloads)
    github:SetShown(downloads)
    copyBox:ClearAllPoints()
    if downloads then copyBox:SetPoint("TOP",dialog,"TOP",0,-148)
    else copyBox:SetPoint("TOP",message,"BOTTOM",0,-16) end
    logo:SetShown(isDiscord)
    heading:SetText(isDiscord and "Handi’s Tavern  •  Discord" or L(title))
    heading:ClearAllPoints()
    if isDiscord then heading:SetPoint("TOP", logo, "BOTTOM", 0, -10)
    else heading:SetPoint("TOP", dialog, "TOP", 0, -30) end
    message:SetText(L("Select the link, press Ctrl+C, then paste it into your browser."))
    copyBox:Show()
    if OpenDialog() then
        SelectLink(url)
        return true
    end
    return false
end
function Footer.ShowReleaseLink()
    return Footer.ShowCommunityLink("Get update",
        ns.CommunitySharing.DownloadPage())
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
modal:SetScript("OnHide", function() copyBox:ClearFocus() end)
frame:HookScript("OnHide", function() modal:Hide() end)
if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, "DuelsReimaginedDiscordPopup")
end

discord:SetScript("OnClick",Footer.ShowPopup)

-- One responsive placement owner. Positions follow the source artwork
-- rather than sizing a separate center panel on top of the footer.
local destinations=Window.footerDestinations
local groups={
    {buttons={handbook,destinations.community,destinations.patchnotes,destinations.addonstatus},weights={1,1,1,1}},
    {buttons={edit,reset,reload},weights={1,1.12,1}},
}
Style.FooterCommandRail(footer)
local rules={}
for i=1,2 do
    local rule=footer:CreateTexture(nil,"OVERLAY")
    rule:SetColorTexture(.47,.32,.21,.70)
    rule:SetSize(1,24)
    rules[i]=rule
end
local function FitFooter()
    local w=footer:GetWidth()
    if w<=0 then return end
    local rightPad=46 -- Existing resize hitbox exclusion zone.
    local leftPad=w*.018
    local versionW=math.min(132,w*.082)
    local badgeW=math.min(48,w*.033)
    version:ClearAllPoints();version:SetPoint("LEFT",footer,"LEFT",leftPad,0)
    version:SetWidth(versionW);version:SetJustifyH("LEFT")
    version:SetShown(versionW>=32)
    Style.ConstrainText(version,versionW,20,8)
    beta:ClearAllPoints();beta:SetPoint("LEFT",footer,"LEFT",w*.105,0)
    beta:SetSize(badgeW,math.min(24,badgeW*28/59))
    local discordSize=math.min(28,w*.038)
    discord:ClearAllPoints();discord:SetPoint("CENTER",footer,"LEFT",w*.170,0)
    discord:SetSize(discordSize,discordSize)
    rules[1]:ClearAllPoints()
    rules[1]:SetPoint("CENTER",footer,"LEFT",w*.149,0)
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
    local contentX,contentW=w*.305,w*.383
    Place(groups[1],contentX,contentW)
    local toolsX=w*.778
    rules[2]:ClearAllPoints()
    rules[2]:SetPoint("CENTER",footer,"LEFT",w*.768,0)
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
    "Handi’s Tavern • Discord", Footer.ShowPopup)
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
