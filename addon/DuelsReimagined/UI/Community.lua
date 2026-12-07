local _, ns = ...

-- The Duelist's Circle. One passive view over bundled GitHub-generated data:
-- zero networking, no guessed achievements, and no duplicate data owners.
local Window, Style, Chrome = ns.Window, ns.Style, ns.Chrome
local Widgets, Search = ns.Widgets, ns.Search
local C = Style.color
local Community = {}
ns.Community = Community
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) end
    return region
end

local GITHUB = "https://github.com/HandiMain/wow-duels-reimagined/issues/new?template="
local LINKS = {
    bug = GITHUB .. "bug-report.yml",
    idea = GITHUB .. "feature-request.yml",
}

local definitions = {
    { key = "contributors", title = "CONTRIBUTORS",
      hint = "Merged GitHub pull requests.", field = "contributors",
      empty = "No contributors credited yet." },
    { key = "bug-hunters", title = "BUG HUNTERS",
      hint = "Reports that led to verified fixes.", field = "bugHunters",
      empty = "No verified reports yet." },
    { key = "community-ideas", title = "COMMUNITY IDEAS",
      hint = "Ideas that made it into the addon.", field = "ideas",
      empty = "No implemented ideas yet." },
    { key = "special-thanks", title = "SPECIAL THANKS",
      hint = "People we appreciate.", field = "specialThanks",
      empty = "No acknowledgements yet." },
}
local byKey = {}
for _, data in ipairs(definitions) do byKey[data.key] = data end

local function Entries(data)
    local source = ns.CommunityCredits or {}
    local list = source[data.field]
    if type(list) ~= "table" then return {} end
    return list
end

local function Entry(item)
    if type(item) == "string" then return item, nil end
    if type(item) ~= "table" or type(item.name) ~= "string" then return nil end
    if type(item.prs) == "number" then
        return item.name, Fmt(item.prs==1 and "%d PR" or "%d PRs",item.prs)
    elseif type(item.reports) == "number" then
        return item.name, Fmt(item.reports==1 and "%d report" or "%d reports",item.reports)
    elseif type(item.ref) == "number" then
        return item.name, "#" .. item.ref
    end
    return item.name, nil
end

local root = CreateFrame("Frame", nil, Window.content)
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Community",root) end
root:SetAllPoints(Window.content)
root:EnableMouse(false)
root:Hide()

-- Approved shared Community heading. The generic Window page heading is
-- deliberately hidden for custom pages, so the page owner must draw this.
local communityIcon = Chrome.Icon(root, "Community")
communityIcon:SetSize(34, 34)
communityIcon:SetPoint("TOPLEFT", root, "TOPLEFT", 23, -16)
local communityHeading = BindText(Style.Text(root, "Community", 26, C.pale, nil, "display"),"Community")
communityHeading:SetPoint("TOPLEFT", root, "TOPLEFT", 64, -16)
local communityTagline = BindText(Style.Text(root, "The people shaping Duels Reimagined.", 13, C.text),"The people shaping Duels Reimagined.")
communityTagline:SetPoint("TOPLEFT", communityHeading, "BOTTOMLEFT", 0, -3)

-- Artwork was previously stretched across every available width. Restrict the
-- approved design to its original proportions, then reflow narrow windows.
-- Resize events own layout; no permanent OnUpdate or second resize engine.
local DESIGN_WIDTH, CARD_BREAKPOINT = 940, 930
local ReflowCommunity
local selectedKey = "community"

local scroll = CreateFrame("ScrollFrame", nil, root)
scroll:SetPoint("TOPLEFT", root, "TOPLEFT", 19, -131)
scroll:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -22, 16)
scroll:EnableMouseWheel(true)
local canvas = CreateFrame("Frame", nil, scroll)
canvas:SetSize(900, 532)
scroll:SetScrollChild(canvas)

-- The canvas fills the scroll viewport so the child can be centered even
-- when the window grows far wider than the approved Community composition.
local stage = CreateFrame("Frame", nil, canvas)
stage:SetPoint("TOP", canvas, "TOP", 0, 0)
stage:SetSize(DESIGN_WIDTH, 460)

local bar = Widgets.ScrollBar(scroll, function()
    return scroll:GetHeight(), canvas:GetHeight(), scroll:GetVerticalScroll()
end, function(position)
    scroll:SetVerticalScroll(position)
end)
local function ClampScroll()
    local maxScroll = math.max(0, canvas:GetHeight() - scroll:GetHeight())
    scroll:SetVerticalScroll(math.max(0,
        math.min(maxScroll, scroll:GetVerticalScroll())))
    bar:Refresh()
end
scroll:SetScript("OnMouseWheel", function(self, delta)
    local maxScroll = math.max(0, canvas:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0,
        math.min(maxScroll, self:GetVerticalScroll() - delta * 43)))
    bar:Refresh()
end)
scroll:SetScript("OnVerticalScroll", function() bar:Refresh() end)
scroll:SetScript("OnSizeChanged", function(_, width)
    canvas:SetWidth(math.max(1, (width or 900) - 14))
    if ReflowCommunity then ReflowCommunity() end
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    ClampScroll()
end)
scroll:HookScript("OnShow", ClampScroll)

-- Approved artwork art is extracted from the supplied reference image.
-- Only static decorative content is baked; dynamic stats and clickable buttons
-- stay owned by the existing Community/UI and GitHub-credit systems.
local mediaRoot = "Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\"
local heroImage = mediaRoot .. "CommunityHero.png"
local titleImage = mediaRoot .. "CommunityTitle.png"
local buttonImages = mediaRoot .. "CommunityButtons.png"
local tabIcons = mediaRoot .. "CommunityIcons.png"
local function ExactSymbol(parent, slot, size)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    tex:SetTexture(tabIcons)
    local x = slot % 8
    local y = math.floor(slot / 8)
    tex:SetTexCoord(x / 8, (x + 1) / 8, y / 2, (y + 1) / 2)
    tex:SetSize(size, size)
    tex:EnableMouse(false)
    return Chrome.Sharp(tex)
end

-- One subdued rim encloses the banner; the label/action hitboxes remain in
-- the same canvas above it and are never baked into a screenshot.
local hero = CreateFrame("Frame", nil, stage)
-- A fixed source-ratio design plane. Narrow windows scale the entire hero
-- uniformly, including textures, lettering and true button hitboxes.
hero:SetPoint("TOP", stage, "TOP", 0, 0)
hero:SetSize(DESIGN_WIDTH - 8, 158)
Style.Skin(hero, C.window, { corner=8, edge=C.goldDim,
    smooth=true, rim=0.48 })

-- Real, user-approved hero banner pixels. The transparent center gives
-- native title/action hit targets clean ownership without image duplicates.
local heroBackdrop = hero:CreateTexture(nil, "BACKGROUND", nil, 4)
heroBackdrop:SetTexture(heroImage)
heroBackdrop:SetAllPoints(hero)
heroBackdrop:SetTexCoord(0, 1, 0, 352 / 512)
heroBackdrop:EnableMouse(false)
Chrome.Sharp(heroBackdrop)

-- The title and ornament are static approved branding, never gameplay data.
local heroTitle = hero:CreateTexture(nil, "ARTWORK", nil, 3)
heroTitle:SetTexture(titleImage)
heroTitle:SetSize(418, 77)
heroTitle:SetTexCoord(0, 518 / 1024, 0, 93 / 128)
heroTitle:SetPoint("TOP", hero, "TOP", -24, -10)
heroTitle:EnableMouse(false)
Chrome.Sharp(heroTitle)

local function SelectableURL(kind)
    if not ns.Footer or not ns.Footer.ShowCommunityLink then return end
    local heading = kind == "bug" and "Report a Bug on GitHub" or "Suggest an Idea on GitHub"
    ns.Footer.ShowCommunityLink(heading, LINKS[kind])
end

local function Action(kind, heading, xOffset)
    local btn = Style.Action(hero, heading, "community-art")
    btn:SetSize(242, 42)
    btn:SetPoint("TOP", hero, "TOP", xOffset, -103)
    btn:SetScript("OnClick", function() SelectableURL(kind) end)
    -- Exact approved illustration, lettering and gold frame; the native
    -- Style.Action still owns click, hover, press, focus and tooltips.
    if btn.label then btn.label:Hide() end
    local artTex = btn:CreateTexture(nil, "ARTWORK", nil, 4)
    artTex:SetTexture(buttonImages)
    artTex:SetAllPoints(btn)
    local x = kind == "bug" and 0 or 512
    -- The approved button frame extends beyond the previous 295x55 crop.
    -- Include the full outline/corners with a small transparent safety edge.
    artTex:SetTexCoord(x / 1024, (x + 308) / 1024, 0, 60 / 128)
    artTex:EnableMouse(false)
    Chrome.Sharp(artTex)
    btn.englishArt,btn.localeHeading,btn.localeOffset=artTex,heading,x
    ns.Tooltips.Bind(btn, function()return {
        title=Tr(heading),
        detail=Tr(kind=="bug" and "Get a link to report a bug on GitHub. Copy the URL with Ctrl+C, then open it in your browser." or "Get a link to suggest an improvement. Copy the URL with Ctrl+C, then open it in your browser."),
    }end)
    return btn
end

-- These two native controls belong to the overview only. Detail tabs use
-- the same hero artwork but never show redundant call-to-action buttons.
local bugAction = Action("bug", "REPORT A BUG", -133)
local ideaAction = Action("idea", "SUGGEST AN IDEA", 133)

-- The approved Community landing page: one quiet GitHub statistics strip and
-- two readable information panels. Its five existing subcategory tabs remain
-- the ONLY destinations for detailed contributor, bug, idea and thanks lists.
-- All counters come from the same bundled generated GitHub data as those lists.
local overviewPieces = {}

local statsPanel = CreateFrame("Frame", nil, stage)
statsPanel:SetPoint("TOPLEFT", stage, "TOPLEFT", 12, -163)
statsPanel:SetPoint("TOPRIGHT", stage, "TOPRIGHT", -12, -163)
statsPanel:SetHeight(58)
-- The statistic strip is only 58px tall; use short native relief here,
-- not the 112px fades intended for large card backgrounds.
Style.Skin(statsPanel, C.window, { corner=9, edge=C.goldDim,
    shine=0.09, shade=0.08, rim=0.96 })
overviewPieces[#overviewPieces + 1] = statsPanel

local statDefs = {
    { label="Contributors", field="contributors", icon=0,
      tooltip="Distinct authors of merged GitHub pull requests, excluding the project owner and bots." },
    { label="Bug Reports", field="bugReports", icon=8,
      tooltip="GitHub issues marked bug, including reports not yet verified or fixed." },
    { label="Community Ideas", field="communityIdeas", icon=9,
      tooltip="Submitted GitHub issues marked enhancement, not only ideas already implemented." },
    { label="Special Thanks", field="specialThanks", icon=3,
      tooltip="People explicitly acknowledged in the reviewed community credits file." },
}
local statCells = {}
local statsColumns = 4
for i, def in ipairs(statDefs) do
    local cell = CreateFrame("Frame", nil, statsPanel)
    cell:SetHeight(58)
    cell:EnableMouse(true)
    local icon = ExactSymbol(cell, i - 1, 40)
    icon:SetPoint("LEFT", cell, "LEFT", 52, 0)
    local value = Style.Text(cell, "—", 23, C.gold)
    value:SetPoint("TOPLEFT", cell, "TOPLEFT", 104, -8)
    value:SetPoint("TOPRIGHT", cell, "TOPRIGHT", -8, -8)
    local label = BindText(Style.Text(cell, def.label, 12, C.text),def.label)
    label:SetPoint("TOPLEFT", cell, "TOPLEFT", 104, -34)
    label:SetPoint("TOPRIGHT", cell, "TOPRIGHT", -8, -34)
    label:SetWordWrap(false)
    ns.Tooltips.Bind(cell, function()return { title=Tr(def.label),
        detail=Fmt("%s Counts come from the GitHub snapshot bundled with this addon build.",Tr(def.tooltip)) }end)
    if i > 1 then
        local separator = Style.Fill(cell, C.goldDim, "ARTWORK")
        separator:ClearAllPoints()
        separator:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, -12)
        separator:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 0, 12)
        separator:SetWidth(1)
        separator:SetAlpha(0.60)
    end
    statCells[i] = { frame=cell, value=value, field=def.field }
end
local function FitStats(_, width)
    width = math.max(1, width or statsPanel:GetWidth())
    local cellWidth = width / statsColumns
    for i, item in ipairs(statCells) do
        local column = (i - 1) % statsColumns
        local line = math.floor((i - 1) / statsColumns)
        item.frame:ClearAllPoints()
        item.frame:SetPoint("TOPLEFT", statsPanel, "TOPLEFT",
            column * cellWidth, -line * 58)
        item.frame:SetSize(cellWidth, 58)
    end
end
statsPanel:SetScript("OnSizeChanged", FitStats)
FitStats(statsPanel, statsPanel:GetWidth())

-- Both cards contain explanatory, static text, never live statistics.
-- The screenshot's exact gold lettering, icons, borders and body spacing
-- are one approved visual texture each. Live, actionable subcategories
-- continue to exist as the five native tabs and detail lists above.
local function InfoPanel(left)
    local panel = CreateFrame("Frame", nil, stage)
    panel:SetHeight(203)
    if left then
        panel:SetPoint("TOPLEFT", stage, "TOPLEFT", 12, -233)
        panel:SetPoint("TOPRIGHT", stage, "TOP", 20, -233)
    else
        panel:SetPoint("TOPLEFT", stage, "TOP", 38, -233)
        panel:SetPoint("TOPRIGHT", stage, "TOPRIGHT", -12, -233)
    end
    -- Shared background remains, but the original artwork crop is the one
    -- border/text paint owner (avoid two overlapping copper rims).
    Style.Skin(panel, C.window, { corner=10, edge=C.goldDim,
        smooth=true, rim=0 })
    local artTex = panel:CreateTexture(nil, "ARTWORK", nil, 4)
    artTex:SetTexture(mediaRoot .. "CommunityCards.png")
    artTex:SetAllPoints(panel)
    if left then
        artTex:SetTexCoord(0, 633 / 2048, 0, 255 / 512)
    else
        artTex:SetTexCoord(768 / 2048, 1362 / 2048, 0, 255 / 512)
    end
    artTex:EnableMouse(false)
    Chrome.Sharp(artTex)
    panel.englishArt=artTex
    overviewPieces[#overviewPieces + 1] = panel
    return panel
end

local creditsPanel = InfoPanel(true)
local helpPanel = InfoPanel(false)

-- Non-English artwork must never show the baked English text behind its
-- translated labels. Preserve the approved English presentation and use
-- only text-free slices of the same art when a locale catalog is present.
-- All native button hitboxes, routes, hover feedback and stats stay shared.
local function Slice(parent,file,aw,ah,x1,y1,x2,y2,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK",nil,4)
    t:SetTexture(file)
    t:SetTexCoord((x1+.5)/aw,(x2-.5)/aw,(y1+.5)/ah,(y2-.5)/ah)
    t:EnableMouse(false);Chrome.Sharp(t)
    return t
end
local function Strip(parent,file,aw,ah,y1,y2,a,b,c,d,e,f,lw,rw,layer)
    local left=Slice(parent,file,aw,ah,a,y1,b,y2,layer)
    local center=Slice(parent,file,aw,ah,c,y1,d,y2,layer)
    local right=Slice(parent,file,aw,ah,e,y1,f,y2,layer)
    left:SetPoint("TOPLEFT");left:SetPoint("BOTTOMLEFT");left:SetWidth(lw)
    right:SetPoint("TOPRIGHT");right:SetPoint("BOTTOMRIGHT");right:SetWidth(rw)
    center:SetPoint("TOPLEFT",left,"TOPRIGHT");center:SetPoint("BOTTOMRIGHT",right,"BOTTOMLEFT")
end
local function Overlay(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetAllPoints(parent);f:SetFrameLevel(parent:GetFrameLevel());f:EnableMouse(false)
    return f
end
local function ArtText(parent,source,size,color,x,y,w,h,align,wrap,role)
    local label=Style.Text(parent,Tr(source),size,color,nil,role)
    label:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);label:SetSize(w,h)
    label:SetJustifyH(align or "LEFT");label:SetJustifyV("MIDDLE")
    label:SetWordWrap(wrap==true)
    if Style.ConstrainText then Style.ConstrainText(label,w,h,8,wrap==true) end
    return label
end
local function LocalizedHero()
    if hero.localizedArt then return end
    local f=Overlay(hero)
    hero.localizedArt=f
    -- The backdrop also contains the original title and both button captions.
    -- Keep its side banners; fill the center with a narrow, text-free strip.
    Strip(f,heroImage,2048,512,0,352,0,480,1508,1513,1514,2048,
        (DESIGN_WIDTH-8)*480/2048,(DESIGN_WIDTH-8)*534/2048,"BACKGROUND")
    local center=(DESIGN_WIDTH-8)/2-24
    ArtText(f,"THE DUELIST’S CIRCLE",25,C.pale,center-209,12,418,34,"CENTER",false,"display")
    local rule=Slice(f,titleImage,1024,128,24,51,503,72)
    rule:SetSize(386,17);rule:SetPoint("TOP",f,"TOP",-24,-53)
    ArtText(f,"The people shaping Duels Reimagined.",13,C.text,center-209,72,418,18,"CENTER",true)
end
local function LocalizedButton(btn)
    if btn.localizedArt then return end
    local f=Overlay(btn);btn.localizedArt=f
    local x=btn.localeOffset
    -- The original plate's icon, arrow and gold frame are reused. The
    -- center samples only the unlettered gap before the English caption.
    Strip(f,buttonImages,1024,128,0,60,x,x+82,x+82,x+92,x+260,x+308,64,38)
    ArtText(f,btn.localeHeading,15,C.pale,64,4,140,34,"CENTER",true)
end
local creditCopy={
    {"The Duelist's Circle","Community hub, updates, and ways to get involved."},
    {"Contributors","People who have directly contributed to the addon."},
    {"Bug Hunters","Players who reported and helped verify fixes."},
    {"Community Ideas","Player suggestions that help shape the addon."},
    {"Special Thanks","Additional credits and community appreciation."},
}
local helpCopy={
    {"Report bugs","Help us find and fix issues."},
    {"Share ideas","Suggest features or improvements."},
    {"Test builds","Try new changes and report what you find."},
    {"Give feedback","Share your thoughts and experiences."},
}
local function LocalizedCard(panel,left)
    if panel.localizedArt then return end
    local f=Overlay(panel);panel.localizedArt=f
    local x=left and 63 or 74
    local file=mediaRoot.."CommunityCards.png"
    -- Reuse the unlettered left icon column, dividers and outer gold edge.
    if left then Strip(f,file,2048,512,0,255,0,80,81,88,600,633,x,24)
    else Strip(f,file,2048,512,0,255,768,864,868,875,1330,1362,x,24) end
    local head=ArtText(f,left and "COMMUNITY CREDITS" or "HOW TO HELP",16,C.pale,x+7,17,260,20,nil,false,"display")
    local desc=ArtText(f,left and "A quick guide to the community pages and what they're for."
        or "Simple ways to support and improve Duels Reimagined.",11,C.text,x+7,37,260,20,nil,true)
    local labels={}
    for i,entry in ipairs(left and creditCopy or helpCopy) do
        local y=66+(i-1)*27
        labels[i]={
            ArtText(f,entry[1],11,C.gold,x+7,y,110,25,nil,true),
            ArtText(f,entry[2],11,C.text,x+127,y,130,25,nil,true),
        }
    end
    local function Fit()
        local w=panel:GetWidth()
        if not w or w<=0 then return end
        local available=math.max(1,w-x-33)
        head:SetWidth(available);desc:SetWidth(available)
        if Style.ConstrainText then
            Style.ConstrainText(head,available,20,8,false)
            Style.ConstrainText(desc,available,20,8,true)
        end
        local first=math.max(1,math.floor(available*.37))
        local rest=math.max(1,available-first-10)
        for i,pair in ipairs(labels) do
            pair[1]:SetWidth(first);pair[2]:ClearAllPoints()
            pair[2]:SetPoint("TOPLEFT",f,"TOPLEFT",x+7+first+10,-(66+(i-1)*27))
            pair[2]:SetWidth(rest)
            if Style.ConstrainText then
                Style.ConstrainText(pair[1],first,25,8,true)
                Style.ConstrainText(pair[2],rest,25,8,true)
            end
        end
    end
    panel:HookScript("OnSizeChanged",Fit);Fit()
end
function Community.LocalizeArtwork(overview)
    local loc=ns.Localization
    local enabled=loc and loc.GetLocale()~="enUS" and loc.CatalogStatus(loc.GetLocale())=="partial"
    if enabled then
        LocalizedHero()
        if overview then
            LocalizedButton(bugAction);LocalizedButton(ideaAction)
            LocalizedCard(creditsPanel,true);LocalizedCard(helpPanel,false)
        end
    end
    heroBackdrop:SetShown(not enabled);heroTitle:SetShown(not enabled)
    if hero.localizedArt then hero.localizedArt:SetShown(enabled==true) end
    for _,owner in ipairs({bugAction,ideaAction,creditsPanel,helpPanel}) do
        owner.englishArt:SetShown(not enabled)
        if owner.localizedArt then owner.localizedArt:SetShown(enabled==true) end
    end
end


-- No Community Tools row: Patch Notes and Options are already available
-- in the permanent footer. Duplicating those buttons would add no value.
-- A generated snapshot is not a live GitHub connection. Missing stats
-- must never masquerade as zero; the automation publishes verified numbers.
local function UpdateOverview()
    local source = ns.CommunityCredits or {}
    local stats = source.stats
    for _, item in ipairs(statCells) do
        local count = type(stats) == "table" and stats[item.field] or nil
        if type(count) == "number" and count >= 0 and count == math.floor(count) then
            item.value:SetText(tostring(count))
        else
            item.value:SetText("—")
        end
    end
end

-- A single reusable detail list, rather than creating four separate panels.
local listing = CreateFrame("Frame", nil, stage)
listing:SetPoint("TOPLEFT", stage, "TOPLEFT", 22, -175)
listing:SetPoint("TOPRIGHT", stage, "TOPRIGHT", -22, -175)
listing:SetHeight(245)
Style.Skin(listing, C.nav, { corner=11, edge=C.border, shine=0.25, shade=0.26 })
local listTitle = Style.Text(listing, "", 19, C.gold)
listTitle:SetPoint("TOPLEFT", listing, "TOPLEFT", 20, -15)
local listHint = Style.Text(listing, "", 13, C.muted)
listHint:SetPoint("TOPLEFT", listTitle, "BOTTOMLEFT", 0, -5)
local listRule = Chrome.Divider(listing, 285, 12)
listRule:SetPoint("TOP", listing, "TOP", 0, -60)
local listEmpty = Style.Text(listing, "", 14, C.muted)
listEmpty:SetPoint("TOP", listing, "TOP", 0, -133)
listEmpty:SetJustifyH("CENTER")
local rows = {}
local function Row(i)
    if rows[i] then return rows[i] end
    local name = Style.Text(listing, "", 14, C.text)
    name:SetPoint("TOPLEFT", listing, "TOPLEFT", 25, -88 - (i - 1) * 30)
    name:SetPoint("RIGHT", listing, "RIGHT", -113, 0)
    local count = Style.Text(listing, "", 12, C.muted)
    count:SetPoint("TOPRIGHT", listing, "TOPRIGHT", -25, -88 - (i - 1) * 30)
    rows[i] = { name = name, value = count }
    return rows[i]
end
listing:Hide()

local function UpdateList(data)
    local entries = Entries(data)
    listTitle:SetText(Tr(data.title))
    listHint:SetText(Tr(data.hint))
    listEmpty:SetText(Tr(data.empty))
    listEmpty:SetShown(#entries == 0)
    for i = 1, math.max(#entries, #rows) do
        local r = Row(i)
        local name, value = Entry(entries[i])
        r.name:SetText(name or "")
        r.value:SetText(value or "")
        r.name:SetShown(name ~= nil)
        r.value:SetShown(name ~= nil and value ~= nil)
    end
    local h = math.max(245, 116 + #entries * 30)
    listing:SetHeight(h)
end

-- At default size this resolves to the approved 940x460 composition.
-- Wider windows center it without stretching bitmap lettering or faction
-- graphics. At compact sizes the hero scales as one piece, statistic cells
-- reflow into two readable rows, and both art-backed cards stack at their
-- full readable width with natural vertical scrolling.
ReflowCommunity = function()
    local width = math.max(1, math.min(DESIGN_WIDTH, canvas:GetWidth()))
    local compact = width < CARD_BREAKPOINT
    stage:SetWidth(width)

    -- The page heading belongs to the same centered composition as the
    -- banner. Preserve its original left alignment at normal window size.
    local centerInset = math.max(0, (canvas:GetWidth() - width) / 2)
    communityIcon:ClearAllPoints()
    communityIcon:SetPoint("TOPLEFT", root, "TOPLEFT",
        23 + centerInset, -16)
    communityHeading:ClearAllPoints()
    communityHeading:SetPoint("TOPLEFT", root, "TOPLEFT",
        64 + centerInset, -16)

    local heroScale = math.min(1, width / DESIGN_WIDTH)
    hero:SetScale(heroScale)
    local heroHeight = 158 * heroScale
    local statsTop = heroHeight + 5
    local statsHeight = compact and 116 or 58
    local cardsTop = statsTop + statsHeight + 12

    statsColumns = compact and 2 or 4
    statsPanel:ClearAllPoints()
    statsPanel:SetPoint("TOPLEFT", stage, "TOPLEFT", 12, -statsTop)
    statsPanel:SetSize(math.max(1, width - 24), statsHeight)
    FitStats(statsPanel, math.max(1, width - 24))

    creditsPanel:ClearAllPoints()
    helpPanel:ClearAllPoints()
    local contentBottom
    if compact then
        -- Never compress fixed-image text into narrow half-width cards.
        local cardWidth = math.min(510, math.max(1, width - 24))
        creditsPanel:SetSize(cardWidth, 203)
        helpPanel:SetSize(cardWidth, 203)
        creditsPanel:SetPoint("TOP", stage, "TOP", 0, -cardsTop)
        helpPanel:SetPoint("TOP", stage, "TOP", 0, -(cardsTop + 213))
        contentBottom = cardsTop + 213 + 203
    else
        -- Keep the original asymmetrical (credits slightly wider) design
        -- without fighting a previous compact frame width constraint.
        creditsPanel:SetSize(width / 2 + 8, 203)
        helpPanel:SetSize(width / 2 - 50, 203)
        creditsPanel:SetPoint("TOPLEFT", stage, "TOPLEFT", 12, -cardsTop)
        helpPanel:SetPoint("TOPLEFT", stage, "TOP", 38, -cardsTop)
        contentBottom = cardsTop + 203
    end

    local listingTop = heroHeight + 17
    listing:ClearAllPoints()
    listing:SetPoint("TOPLEFT", stage, "TOPLEFT", 22, -listingTop)
    listing:SetWidth(math.max(1, width - 44))

    local height
    if selectedKey == "community" then
        height = contentBottom + 24
    else
        height = listingTop + listing:GetHeight() + 20
    end
    stage:SetHeight(height)
    canvas:SetHeight(height)
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
    ClampScroll()
end
ReflowCommunity()

function Community.GetPageScroll(key)
    if key ~= "community" and not byKey[key] then return 0 end
    return scroll:GetVerticalScroll()
end
function Community.SetPageScroll(key, offset)
    if (key ~= "community" and not byKey[key]) or
        type(offset) ~= "number" then return end
    local limit = math.max(0, canvas:GetHeight() - scroll:GetHeight())
    scroll:SetVerticalScroll(math.max(0, math.min(limit, offset)))
    bar:Refresh()
end

function Community.Show(key)
    local active = type(key) == "string" and
        (key == "community" or byKey[key] ~= nil)
    root:SetShown(active)
    if not active then return end
    local overview = key == "community"
    selectedKey = key
    -- Every Community tab keeps the same decorative Alliance/Horde banner.
    -- Only the Circle overview shows its two actions, statistics and panels.
    hero:Show()
    Community.LocalizeArtwork(overview)
    bugAction:SetShown(overview)
    ideaAction:SetShown(overview)
    for _, item in ipairs(overviewPieces) do item:SetShown(overview) end
    listing:SetShown(not overview)
    if overview then
        UpdateOverview()
    else
        UpdateList(byKey[key])
    end
    ReflowCommunity()
    scroll:SetVerticalScroll(0)
    ClampScroll()
end

-- Search actions have one owner and never claim a browser was opened.
Search.Register("community:report-bug", "Report a Bug", "Community / GitHub",
    "Open a copyable link to the GitHub bug report form", function()
        if ns.Navigation then ns.Navigation.SelectKey("community", "community") end
        SelectableURL("bug")
    end)
Search.Register("community:suggest-idea", "Suggest an Idea", "Community / GitHub",
    "Open a copyable link to suggest a Duels Reimagined improvement", function()
        if ns.Navigation then ns.Navigation.SelectKey("community", "community") end
        SelectableURL("idea")
    end)
