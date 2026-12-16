local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end
local Style, Chrome, Motion = ns.Style, ns.Chrome, ns.Motion
local C, Window = Style.color, ns.Window

-- Navigation owns shared gameplay and utility destinations, not game state.
local sections = {
    { key = "hall", label = "Hall", icon = "Hall", pages = {
        { key = "overview", label = "Overview", title = "Welcome to the Hall",
          subtitle = "Your dueling journey starts here.", competitive = true,
          emptyTitle = "No duels recorded yet",
          emptyDetail = "Your recent activity will appear here." },
    } },
    { key = "leaderboard", label = "Leaderboard", icon = "Hall", pages = {
        { key = "standings", label = "Leaderboard", title = "Leaderboard", subtitle = "Compete. Climb. Earn your rank.", competitive = true },
    } },
    { key = "matchhistory", label = "Match History", icon = "Hall", pages = {
        { key = "history", label = "Match History", title = "Match History", subtitle = "Your dueling journey, one match at a time.", competitive = true },
    } },
    { key = "review", label = "Combat Review", icon = "Hall", pages = {
        { key = "combat-review", label = "Combat Review", title = "Combat Review", subtitle = "Personal duel recordings.", combatReview = true },
    } },
    { key = "achievements", label = "Achievements", icon = "Hall", pages = {
        { key = "achievements", label = "Achievements", title = "Achievements", subtitle = "Dueling accomplishments", achievements = true },
    } },
    { key = "tournaments", label = "Tournaments", icon = "Hall", pages = {
        { key = "overview", label = "Overview", tournament = true, title = "Tournaments", subtitle = "Community 1v1 duel tournaments." },
        { key = "browse", label = "Browse", tournament = true, subtitle = "Discover 1v1 duel tournaments." },
        { key = "my-tournament", label = "My Tournament", tournament = true, subtitle = "Your tournament and next match." },
        { key = "brackets", label = "Brackets", tournament = true, subtitle = "Follow tournament progression." },
        { key = "host", label = "Host Tournament", tournament = true, subtitle = "Create a duel tournament." },
        { key = "manage", label = "Manage Tournament", tournament = true, subtitle = "Manage your existing tournament." },
        { key = "champions", label = "Hall of Champions", tournament = true, subtitle = "Tournament champions and results." },
        { key = "lobby", label = "Tournament Lobby", tournament = true, subtitle = "Organizer and registered players only." },
    } },
    { key = "wargames", label = "War Games", icon = "Hall", pages = {
        { key = "player", label = "Players", warGames = true,
          title = "War Games: Players",
          subtitle = "Challenge another team to a private arena match." },
        { key = "host", label = "Host / Spectate", warGames = true,
          title = "War Games: Host / Spectate",
          subtitle = "Organize a private arena match as a spectator." },
    } },
    { key = "addonstatus", label = "Addon Status", icon = "Community", pages = {
        { key = "status", label = "Addon Status", addonStatus = true,
          title = "Addon Status",
          subtitle = "See which party or raid members are using Duels Reimagined." },
    } },
    { key = "community", label = "Community", icon = "Community", pages = {
        { key = "community", label = "The Duelist's Circle", community = true,
          title = "The Duelist's Circle", subtitle = "The people shaping Duels Reimagined." },
        { key = "contributors", label = "Contributors", community = true,
          title = "Contributors", subtitle = "Merged GitHub pull requests." },
        { key = "bug-hunters", label = "Bug Hunters", community = true,
          title = "Bug Hunters", subtitle = "Reports that led to verified fixes." },
        { key = "community-ideas", label = "Community Ideas", community = true,
          title = "Community Ideas", subtitle = "Suggestions that made it into the addon." },
        { key = "special-thanks", label = "Special Thanks", community = true,
          title = "Special Thanks", subtitle = "People we appreciate." },
    } },
    { key = "patchnotes", label = "Patch Notes", icon = "PatchNotes", pages = {} },
    { key = "options", label = "Options", icon = "Options", pages = {
        { key = "options", label = "Options", title = "Options",
          subtitle = "Configure the addon to your preference." },
    } },
    { key = "studio", label = "Studio", icon = "Options", pages = {
        { key = "studio", label = "Customization Studio", title = "Customization Studio",
          subtitle = "Customize visuals and sounds together.", studio = true },
    } },
}

-- Register the direct Review destination only when its page owner is loaded.
if not ns.CombatReviewPage then
    for i = #sections, 1, -1 do
        if sections[i].key == "review" then table.remove(sections, i) end
    end
end

-- The version list is authored once in PatchNotesData.lua. Adding a version
-- creates a searchable sidebar subcategory without editing this module.
for _, section in ipairs(sections) do
    if section.key == "patchnotes" then
        for index, release in ipairs(ns.PatchNotesData or {}) do
            section.pages[#section.pages + 1] = {
                key = release.key,
                label = release.candidate and release.navTitle or release.version .. " — " .. release.navTitle,
                patchNotes = true, title = release.title,
                subtitle = release.demo and ("DEMO: " .. release.summary) or release.summary,
                newest = index == 1,
            }
        end
    end
end

-- Resolve the authored navigation labels once, before the existing shared
-- renderer constructs the controls. Keep the original search aliases and
-- stable routing keys; the catalog is loaded before this module.
for _,section in ipairs(sections) do
    section.sourceLabel=section.label
    section.label=L(section.sourceLabel)
    for _,page in ipairs(section.pages) do
        page.sourceLabel=page.label
        page.label=L(page.sourceLabel)
    end
end

-- Gameplay remains the upper navigation group. Options and Studio use
-- the same sidebar renderer in a separate lower group, not footer copies.
local primaryKeys = { hall = true, leaderboard = true, matchhistory = true, achievements = true, tournaments = true, wargames = true, review = true }
local lowerRailKeys = {options=true,studio=true}
local railButtons, primaryButtons, lowerRailButtons, subButtons = {}, {}, {}, {}
local patchDot, patchPulse
local profileShortcut
-- The page heading now belongs to Window.content, not the subcategory bar.

local currentSection, currentPage
local FitSubTabs
local subBuilders={}
local function EnsureSubTabs(index)
    local build=subBuilders[index]
    if build then
        local pages=build()
        subButtons[index]=pages;subBuilders[index]=nil
    end
end
local function PageAvailable(section, page)
    if not section or not page then return false end
    if section.key == "wargames" then return ns.Client.IsRetail() end
    if page.tournament then return ns.TournamentState.IsPageAvailable(page.key) end
    return true
end
local history, backButton = {}, nil
-- The last real page persists, but Back history stays session-only.
-- Scroll ownership remains with the actual Options/Community/Patch Notes page.
local workspaceReady = false
local scrollMemory = {}
local function ScrollOwner(page)
    if not page then return nil end
    if page.key == "options" or page.key == "interface" or page.key == "widget" or page.key == "combatvisuals" then return ns.Options end
    if page.studio then return ns.Options end
    if page.combatReview then return ns.CombatReviewPage end
    if page.competitive then return ns.CompetitiveUI end
    if page.achievements then return ns.AchievementUI end
    if page.warGames then return ns.WarGamesUI end
    if page.tournament then return ns.TournamentUI end
    if page.addonStatus then return ns.AddonStatus end
    if page.community then return ns.Community end
    if page.patchNotes then return ns.PatchNotes end
end
local function PageId(sectionIndex, pageIndex)
    local section = sections[sectionIndex]
    local page = section and section.pages[pageIndex]
    return section, page, section and page and (section.key .. ":" .. page.key)
end
local function CapturePage()
    local section, page, id = PageId(currentSection, currentPage)
    if not id then return end
    local owner = ScrollOwner(page)
    local offset = owner and owner.GetPageScroll and owner.GetPageScroll(page.key) or 0
    if type(offset) ~= "number" or offset ~= offset then offset = 0 end
    scrollMemory[id] = offset
    if workspaceReady then
        ns.Settings.SetWorkspace(section.key, page.key, offset)
    end
end
local function RestoreScroll(sectionIndex, pageIndex)
    local _, page, id = PageId(sectionIndex, pageIndex)
    if not id then return end
    local owner = ScrollOwner(page)
    if owner and owner.SetPageScroll then
        owner.SetPageScroll(page.key, scrollMemory[id] or 0)
    end
end

local sweep = Style.Fill(Window.nav, C.gold, "OVERLAY")
sweep:SetSize(48, 2)
sweep:Hide()
local function SweepPage()
    if ns.Settings.Get("reduceMotion") or not Window.frame:IsShown() then return end
    Motion.Stop(sweep, 0)
    sweep:Show()
    Motion.Value(sweep, 0, 1, 0.35, function(region, progress)
        region:ClearAllPoints()
        region:SetPoint("BOTTOMLEFT", Window.nav, "BOTTOMLEFT",
            6 + progress * math.max(40, Window.nav:GetWidth() - 70), 0)
        region:SetAlpha(math.sin(math.pi * progress) * 0.55)
        if progress >= 1 then region:Hide() end
    end)
end

local function FadeSelection(item, active)
    Motion.Fade(item.selected, active and (item.activeAlpha or 0.94) or 0, 0.18)
    Motion.Fade(item.hover, 0, 0.13)
end

-- Navigation is the single selection owner. Reuse the plate's alpha as
-- the only animation channel; the artwork and emblem stay in place.
local function PaintRailSelection(item,active,immediate)
    local target=active and item.activeAlpha or 0
    local changed=item.selectionActive~=active
    item.selectionActive=active
    if immediate or ns.Settings.Get("reduceMotion") or not Window.frame:IsShown() then
        Motion.Stop(item.selected,target)
    elseif changed then
        if active then
            local from=item.selected:GetAlpha()
            Motion.Value(item.selected,0,1,.36,function(_,p)
                if ns.Settings.Get("reduceMotion") then
                    Motion.Stop(item.selected,target);return
                end
                -- Brief ignition, then a clearly lit static resting state.
                item.selected:SetAlpha(math.min(1,from+(target-from)*p+.48*math.sin(math.pi*p)))
            end)
        else
            Motion.Fade(item.selected,0,.18)
        end
    end
end

local function CanReturn()
    local _,page=PageId(currentSection,currentPage)
    return #history>0 or (page and (page.achievements or ((page.competitive or page.tournament) and page.key~="overview"))) or false
end
local function UpdateBack()
    if not backButton then return end
    local section,page=PageId(currentSection,currentPage)
    local can=CanReturn()
    -- Hall reserves a dedicated top-right action row; other pages retain their existing anchor.
    backButton:ClearAllPoints()
    backButton:SetPoint("TOPRIGHT",Window.content,"TOPRIGHT",-24,section and section.key=="hall" and -39 or -25)
    backButton:SetShown(can or (page and (page.competitive or page.achievements or page.tournament)) or false)
    backButton:SetEnabled(can)
    backButton:SetAlpha(can and 1 or .48)
end
local function Select(sectionIndex, pageIndex, noMotion, repaintOnly, isBack)
    local section = sections[sectionIndex]
    if not section or not section.pages[pageIndex] then return end
    -- War Games stays visible but unavailable in Forever. Guard every
    -- entry point, including workspace restoration and Search navigation.
    if section.key == "wargames" and not ns.Client.IsRetail() then return end
    if section.key == "tournaments" and not PageAvailable(section,section.pages[pageIndex]) then
        if not PageAvailable(section,section.pages[1]) then return end
        pageIndex=1
        repaintOnly=false
    end
    local priorSection, priorPage = currentSection, currentPage
    local changed = priorSection ~= sectionIndex or priorPage ~= pageIndex
    if not repaintOnly and priorSection then CapturePage() end
    if changed and not repaintOnly and not isBack and priorSection then
        if #history >= 12 then table.remove(history, 1) end
        history[#history + 1] = { section = priorSection, page = priorPage }
    end
    currentSection, currentPage = sectionIndex, pageIndex

    -- A theme repaint must NOT close Search, modal dialogs or reset pages.
    if not repaintOnly and ns.Header and ns.Header.CloseSearch then
        ns.Header.CloseSearch(true)
    end
    local section, page = sections[sectionIndex], sections[sectionIndex].pages[pageIndex]
    -- Patch Notes versions live in their own scrollable rail, never in the
    -- horizontal subcategory strip (which would overflow with new releases).
    local visibleCount=0
    for _,candidate in ipairs(section.pages) do
        if PageAvailable(section,candidate) then visibleCount=visibleCount+1 end
    end
    local showTabs=visibleCount > 1 and section.key ~= "patchnotes" and not page.competitive and not page.combatReview
    if showTabs then EnsureSubTabs(sectionIndex) end
    Window.nav:SetShown(showTabs)
    UpdateBack()

    for i, item in ipairs(railButtons) do
        local on = i == sectionIndex
        PaintRailSelection(item,on,noMotion or repaintOnly)
        if not noMotion and not repaintOnly then Motion.Fade(item.hover,0,.13) end
        item.label:SetTextColor(unpack(on and C.tabText or C.tabMuted))
        -- Keep the Hall's blue/red faction accents intact.
        if item.icon.SetVertexColor then item.icon:SetVertexColor(1, 1, 1, 1) end
        item.icon:SetAlpha(on and 1 or 0.92)
    end
    for i, group in ipairs(subButtons) do
        for j, item in ipairs(group) do
            local visible = i == sectionIndex and PageAvailable(sections[i],sections[i].pages[j])
            item.button:SetShown(visible)
            local active = visible and j == pageIndex
            if noMotion then
                item.selected:SetAlpha(active and (item.activeAlpha or 0.94) or 0)
            else
                FadeSelection(item, active)
            end
            item.bar:SetColorTexture(unpack(C.red))
            -- The selected gold plate already includes the underline.
            item.bar:SetShown(false)
            if item.plate then item.plate:SetStyle(active and "gold" or "dark") end
            item.label:SetTextColor(unpack(active and C.tabText or C.text))
        end
    end
    if FitSubTabs then FitSubTabs(Window.nav,Window.nav:GetWidth()) end
    if repaintOnly then return end
    if changed and not noMotion then SweepPage() end
    if ns.Feedback then
        ns.Feedback.HidePreview()
        if changed and ns.Feedback.HideDiscovery then ns.Feedback.HideDiscovery() end
    end
    if ns.Footer and ns.Footer.ClosePopup then ns.Footer.ClosePopup() end
    if ns.CommunitySharing then ns.CommunitySharing.Close() end
    if ns.Tooltips then ns.Tooltips.Hide(nil, true) end
    Window.ShowPage(page)
    RestoreScroll(sectionIndex, pageIndex)
    if workspaceReady then
        local _, _, id = PageId(sectionIndex, pageIndex)
        ns.Settings.SetWorkspace(section.key, page.key,
            id and scrollMemory[id] or 0)
    end
end

local function AddOverlay(button, primary)
    -- Selected glow and hover are OVER the extracted plate, not below it.
    -- Persistent choice uses a warm rim; pointer hover is a quicker sheen.
    local selected = Style.FeedbackOverlay(button, {
        corner=primary and 14 or 10, inset=2,
        fill=C.goldDim, edge=C.gold, shine=0.46, rim=0.86,
    })
    local hover = Style.FeedbackOverlay(button, {
        corner=primary and 14 or 10, inset=2,
        fill=C.gold, edge=C.gold, shine=0.67, rim=0.75,
    })
    return selected, hover
end

-- Keep the gameplay tab compact; primary tabs can still shrink if the
-- available width becomes constrained.
local HALL_BUTTON_WIDTH, HALL_BUTTON_HEIGHT = 214, 54
local refreshStudioAccent
-- A single visible-only cosmetic loop uses the shared Motion owner.
-- Quantize the phase to avoid repainting nine-slice regions each frame.
local function StudioAccent(button,visual)
    local accent,border,sweep,surface=visual.accent,visual.studioBorder,visual.studioSweep,visual.surface
    if not accent or not border or not sweep or not surface then return function() end end
    local key={}
    local last
    local function Stop()
        Motion.Stop(key);last=nil
        accent:SetAlpha(0);border:SetAlpha(0);sweep:SetAlpha(0)
    end
    local function Paint(_,p)
        -- Motion may invoke a final callback when reduced motion changes.
        -- Retire our entire cosmetic state, not the normal selected layer.
        if ns.Settings.Get("reduceMotion") or not Window.frame:IsVisible() or not button:IsVisible() then
            Stop();return
        end
        local phase=math.floor(p*120)
        if phase==last then return end
        last=phase
        local t=phase/120
        local pulse=(1-math.cos(t*math.pi*2))*.5
        border:SetAlpha(.10+.30*pulse)
        accent:SetAlpha(.04+.20*pulse)
        local travel=math.max(0,math.min(1,(t-.12)/.76))
        local width=surface:GetWidth()
        local inset=math.min(12,width*.08)
        local span=math.max(0,width-2*inset-sweep:GetWidth())
        sweep:ClearAllPoints()
        sweep:SetPoint("BOTTOMLEFT",surface,"BOTTOMLEFT",inset+span*travel,2)
        sweep:SetAlpha(.88*math.sin(math.pi*travel))
    end
    local function Refresh()
        if not Window.frame:IsVisible() or not button:IsVisible() or ns.Settings.Get("reduceMotion") then Stop();return end
        Motion.Loop(key,4,Paint,"Studio Accent",Stop)
    end
    button:HookScript("OnShow",Refresh)
    button:HookScript("OnHide",Stop)
    Window.frame:HookScript("OnShow",Refresh)
    Window.frame:HookScript("OnHide",Stop)
    Window.rail:HookScript("OnShow",Refresh)
    Window.rail:HookScript("OnHide",Stop)
    Refresh()
    return Refresh
end
for index, section in ipairs(sections) do
    local isLower = lowerRailKeys[section.key] == true
    local isPrimary = primaryKeys[section.key] == true or isLower
    local parent = isPrimary and Window.rail or Window.utility
    local button = CreateFrame("Button", nil, parent)

    if isPrimary then
        -- Both sidebar groups share native rows; FitTabs owns placement.
        button:SetSize(HALL_BUTTON_WIDTH, HALL_BUTTON_HEIGHT)
        button:SetPoint("TOP", Window.rail, "TOP", 0, -31)
    else
        button:SetSize(112, 34)
        Window.footerDestinations[section.key]=button
    end

    local menuOpts={primary=isPrimary,selectionGlow=true,recordsSidebar=isPrimary,footerDock=not isPrimary}
    local visual=Style.MenuButton(button, section.key, section.label, menuOpts)
    local selected,hover,icon,label=visual.selected,visual.hover,visual.icon,visual.label
    if section.key=="studio" then refreshStudioAccent=StudioAccent(button,visual) end

    if section.key == "patchnotes" then
        -- Preserve the unread animation, not the old mismatched bitmap.
        label:SetText(section.label)
        patchDot = CreateFrame("Frame", nil, button)
        patchDot:SetSize(9, 9)
        patchDot:SetPoint("TOPRIGHT", button, "TOPRIGHT", -6, -5)
        -- Round unread jewel; existing visibility and pulse still own it.
        local jewel=patchDot:CreateTexture(nil,"OVERLAY")
        jewel:SetAllPoints(patchDot)
        jewel:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\FooterMedallions.tga")
        jewel:SetTexCoord(.75,1,0,1)
        ns.Chrome.Sharp(jewel)
        patchPulse = patchDot:CreateAnimationGroup()
        patchPulse:SetLooping("BOUNCE")
        local breathe = patchPulse:CreateAnimation("Alpha")
        breathe:SetFromAlpha(0.46)
        breathe:SetToAlpha(1)
        breathe:SetDuration(0.92)
        patchDot:SetScript("OnShow", function()
            if ns.Settings.Get("reduceMotion") then
                patchPulse:Stop()
                patchDot:SetAlpha(1)
            else
                patchPulse:Play()
            end
        end)
        patchDot:SetScript("OnHide", function()
            patchPulse:Stop()
            patchDot:SetAlpha(1)
        end)
        patchDot:Hide()
    end

    button:SetScript("OnClick", function()
        if ns.InterfaceAudio and PageAvailable(sections[index],sections[index].pages[1]) then
            ns.InterfaceAudio.UserClick((currentSection~=index or currentPage~=1) and "page" or "click")
        end
        Select(index,1)
    end)
    local unavailable = section.key == "wargames" and
        not ns.Client.IsRetail()
    ns.Tooltips.Bind(button,function()
        return ns.Tooltips.Context.Section(section.key,section.label)
    end)
    if unavailable then
        button:SetEnabled(false)
        button:SetAlpha(0.42)
        -- Disabled buttons are not consistently hoverable on both clients.
        -- A non-interactive-to-navigation overlay owns the explanation.
        local help = CreateFrame("Frame", nil, button)
        help:SetAllPoints(button)
        help:EnableMouse(true)
        ns.Tooltips.Bind(help, function()return { title=L("War Games — Retail only"),
            detail=L("Private arena challenges and spectator matches are not available in WoW Forever.") }end)
    end

    local item = {
        button = button, primary = isPrimary,
        activeAlpha = isPrimary and 1 or 0.58,
        selected = selected, hover = hover, icon = icon, label = label,
    }
    railButtons[index] = item
    if isPrimary then
        item.key=section.key
        local group=isLower and lowerRailButtons or primaryButtons
        group[#group+1]=item
        if ns.Feedback and ns.Feedback.RegisterDiscoveryAnchor then
            ns.Feedback.RegisterDiscoveryAnchor(section.key,button)
        end
    end

    subButtons[index] = {}
    if section.key ~= "patchnotes" and section.key ~= "addonstatus" and not section.pages[1].competitive and not section.pages[1].achievements and not section.pages[1].combatReview then
    subBuilders[index]=function()
    local pages = {}
    for pageIndex, page in ipairs(section.pages) do
        local sub = CreateFrame("Button", nil, Window.nav)
        sub:RegisterForClicks("LeftButtonUp")
        sub:SetSize(174, 35)
        sub:SetPoint("LEFT", Window.nav, "LEFT", 6 + (pageIndex - 1) * 182, 0)
        -- Single extracted tab plate replaces the old stacked backdrop/rim.
        local plate = Style.Plate(sub, "dark", { corner=10 })
        local subSelected, subHover = AddOverlay(sub, false)
        local subBar = sub:CreateTexture(nil, "OVERLAY")
        subBar:SetColorTexture(unpack(C.gold))
        subBar:SetPoint("BOTTOMLEFT", sub, "BOTTOMLEFT", 8, 0)
        subBar:SetPoint("BOTTOMRIGHT", sub, "BOTTOMRIGHT", -8, 0)
        subBar:SetHeight(2)
        local text = Style.Text(sub, page.label, 15, C.text)
        text:SetWordWrap(false)
        if page.key == "options" or page.key == "interface" then
            -- Bold gold symbols designed to read at 28px: a sparkle for
            -- Appearance and a clean window for Interface. No busy medallions.
            -- The actual button, selected and hover states remain unchanged.
            local glyph = sub:CreateTexture(nil, "OVERLAY", nil, 4)
            glyph:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelTabIcons.tga")
            glyph:SetSize(28, 28)
            glyph:SetPoint("LEFT", sub, "LEFT", 12, 0)
            if page.key == "options" then
                glyph:SetTexCoord(0, .5, 0, 1)
            else
                glyph:SetTexCoord(.5, 1, 0, 1)
            end
            Style.ConstrainButtonLabel(sub, text, 46, 10, 10)
            text:SetJustifyH("LEFT")
        elseif page.key == "widget" or page.key == "combatvisuals" then
            local glyph=Chrome.WidgetGlyph(sub,page.key=="combatvisuals" and "countdown" or "widget",25)
            glyph:SetPoint("LEFT",sub,"LEFT",12,0)
            Style.ConstrainButtonLabel(sub,text,46,10,10)
            text:SetJustifyH("LEFT")
        elseif section.key == "community" then
            -- The artwork uses a small dedicated gold glyph on EACH tab,
            -- not duplicated full-size category preview cards below them.
            -- Source is our existing shared Community art: one icon owner.
            -- These are the approved real gold tab icons, not earlier
            -- placeholders: Circle people, crossed tools, bug, bulb, heart.
            local icons = { [1]=0, [2]=8, [3]=1, [4]=2, [5]=3 }
            local slot = icons[pageIndex] or 0
            local x, y = slot % 8, math.floor(slot / 8)
            local glyph = sub:CreateTexture(nil, "ARTWORK", nil, 5)
            glyph:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\CommunityIcons.png")
            glyph:SetTexCoord(x / 8, (x + 1) / 8, y / 2, (y + 1) / 2)
            glyph:SetSize(23, 23)
            glyph:SetPoint("LEFT", sub, "LEFT", 8, 0)
            if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(glyph) end
            Style.ConstrainButtonLabel(sub, text, 34, 8, 10)
            text:SetJustifyH("LEFT")
        else
            Style.ConstrainButtonLabel(sub, text, 9, 9, 9)
            text:SetJustifyH("CENTER")
        end
        sub:SetScript("OnClick", function()
            if ns.InterfaceAudio and PageAvailable(sections[index],sections[index].pages[pageIndex]) then
                ns.InterfaceAudio.UserClick("click")
            end
            Select(index,pageIndex)
        end)
        sub:SetScript("OnEnter", function()
            local chosen = currentSection == index and currentPage == pageIndex
            Motion.Fade(subHover, chosen and 0.16 or 0.42,
                Motion.Duration("quick"))
        end)
        sub:SetScript("OnLeave", function() Motion.Fade(subHover, 0, 0.20) end)
        ns.Widgets.PressFeedback(sub, subHover, {
            corner=11, hoverAlpha=0.25, clickAlpha=0.52,
        })
        ns.Tooltips.Bind(sub, function()return {
            title = L(page.label),
            detail = L(page.subtitle)
        }end)
        pages[#pages + 1] = {
            button = sub, selected = subSelected, hover = subHover,
            bar = subBar, label = text, plate = plate, activeAlpha = 0.13
        }
    end
    return pages
    end
    end -- Patch Notes uses its own vertical selector; no hidden horizontal buttons.
end

-- My Profile uses the existing profile action until its dedicated main
-- window page is designed. Do not persist a popup as a workspace page.
do
    local button=CreateFrame("Button",nil,Window.rail)
    button:SetSize(HALL_BUTTON_WIDTH,HALL_BUTTON_HEIGHT)
    local visual=Style.MenuButton(button,"profile",L("My Profile"),{primary=true,selectionGlow=true,recordsSidebar=true})
    profileShortcut={key="profile",button=button,label=visual.label}
    table.insert(primaryButtons,2,profileShortcut)
    button:SetScript("OnClick",function()
        if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("page") end
        ns.CompetitiveUI.OpenMyProfile()
    end)
    ns.Tooltips.Bind(button,function()return ns.Tooltips.Context.Section("profile",L("My Profile"))end)
    if ns.Feedback and ns.Feedback.RegisterDiscoveryAnchor then
        ns.Feedback.RegisterDiscoveryAnchor("profile",button)
    end
end

-- Compact Back control belongs to the content header, not the Hall rail.
-- Navigation remains the sole owner of its state and history.
backButton = Style.BackButton(Window.content, L("Back"))
backButton:SetPoint("TOPRIGHT", Window.content, "TOPRIGHT", -24, -25)
backButton:SetFrameLevel(Window.content:GetFrameLevel() + 9)
ns.Tooltips.Bind(backButton, function()return { title = L("Back"),
    detail = L("Return to the previous page. History clears when you close Duels.") }end)
backButton:SetScript("OnClick",function()
    if ns.Navigation.Back() and ns.InterfaceAudio then ns.InterfaceAudio.Play("page") end
end)
backButton:Hide()
Window.frame:HookScript("OnHide", function()
    -- Finish the selected plate in place when closing; no hidden tween.
    for i,item in ipairs(railButtons) do
        Motion.Stop(item.selected,i==currentSection and item.activeAlpha or 0)
    end
    if workspaceReady then CapturePage() end
    -- Back history is ephemeral presentation state, not SavedVariables.
    for i = #history, 1, -1 do history[i] = nil end
    backButton:Hide()
    Motion.Stop(sweep, 0)
    sweep:Hide()
end)

-- Footer owns the single responsive layout; Navigation owns destinations.
Style.RecordsRail(Window.rail)
local function FitTabs(self, width)
    local w=(type(width)=="number" and width>0) and width or self:GetWidth()
    local h=self:GetHeight()
    if h<=0 or w<=0 then return end
    -- Keep the original banner full-height. Both row groups live on it.
    local buttonWidth=math.max(1,math.min(HALL_BUTTON_WIDTH,w*.95))
    -- The same row boundary owns the hit rectangle, separator and relief.
    -- Do not cap the row independently of its pitch: that leaves a gap.
    local pitch=h*.060
    local height=pitch
    local first=h*.095
    for i,item in ipairs(primaryButtons) do
        item.button:ClearAllPoints()
        item.button:SetPoint("CENTER",self,"TOP",0,-(first+(i-1)*pitch))
        item.button:SetSize(buttonWidth,height)
    end
    -- Reserve the bottom taper and crest; pin tools to the bottom
    -- of the usable straight cloth, inside the SAME full-height banner.
    local bottomInset=h*.325
    for i,item in ipairs(lowerRailButtons) do
        item.button:ClearAllPoints()
        item.button:SetPoint("CENTER",self,"BOTTOM",0,bottomInset+(#lowerRailButtons-i+.5)*pitch)
        item.button:SetSize(buttonWidth,height)
    end
end
Window.rail:SetScript("OnSizeChanged", FitTabs)
FitTabs(Window.rail,Window.rail:GetWidth())

FitSubTabs = function(self, width)
    local w = (type(width) == "number" and width > 0) and width or self:GetWidth()
    for sectionIndex, group in ipairs(subButtons) do
        local count = #group
        if sections[sectionIndex].key=="tournaments" then
            count=0
            for j in ipairs(group) do
                if PageAvailable(sections[sectionIndex],sections[sectionIndex].pages[j]) then count=count+1 end
            end
        end
        if count > 0 then
            local tabWidth = math.max(76, math.min(174,
                (math.max(80, w) - 12 - 8 * (count - 1)) / count))
            local rowStart = 6
            -- Community's 940px design canvas is centered on oversized
            -- windows; align its fixed-width tab strip with that canvas.
            -- Normal/compact sizes and all other sections remain unchanged.
            if sections[sectionIndex].key == "community" and w > 1000 then
                local rowWidth = count * tabWidth + (count - 1) * 8
                rowStart = math.max(6, (w - rowWidth) / 2)
            end
            local slot=0
            for j, item in ipairs(group) do
                if sections[sectionIndex].key~="tournaments" or PageAvailable(sections[sectionIndex],sections[sectionIndex].pages[j]) then
                    item.button:ClearAllPoints()
                    item.button:SetPoint("LEFT", self, "LEFT",
                        rowStart + slot * (tabWidth + 8), 0)
                    item.button:SetWidth(tabWidth)
                    slot=slot+1
                end
            end
        end
    end
end
Window.nav:SetScript("OnSizeChanged", FitSubTabs)
FitSubTabs(Window.nav, Window.nav:GetWidth())

ns.Navigation = {
    Back = function()
        local _,page=PageId(currentSection,currentPage)
        if page and page.tournament and page.key=="champions" and ns.TournamentUI and ns.TournamentUI.BackFromResult() then return true end
        if #history==0 and page and page.tournament and page.key~="overview" then Select(currentSection,1,false,false,true);return true end
        if #history==0 and page and (page.achievements or (page.competitive and page.key~="overview")) then Select(1,1,false,false,true);return true end
        if #history == 0 then return false end
        local previous = table.remove(history)
        Select(previous.section, previous.page, false, false, true)
        if ns.Feedback then ns.Feedback.Acknowledge("navigation-back-v1") end
        return true
    end,
    CanGoBack = CanReturn,
    -- Controller tab changes use the same navigation and availability owner.
    StepTab = function(direction)
        local section=sections[currentSection]
        if not section or (direction~=1 and direction~=-1) then return false end
        local count=#section.pages
        if count>1 then
            for i=1,count-1 do
                local index=((currentPage-1+direction*i)%count)+1
                if PageAvailable(section,section.pages[index]) then Select(currentSection,index);return true end
            end
        end
        for i=1,#sections-1 do
            local index=((currentSection-1+direction*i)%#sections)+1
            local candidate=sections[index]
            for j,page in ipairs(candidate.pages) do
                if PageAvailable(candidate,page) then Select(index,j);return true end
            end
        end
        return false
    end,
    ResumeWorkspace = function()
        -- ADDON_LOADED has already seeded SavedVariables when the player
        -- opens Duels; don't mark a hidden Patch Notes page read on login.
        if workspaceReady then return end
        workspaceReady = true
        local sectionKey, pageKey, offset = ns.Settings.GetWorkspace()
        -- Migrate old Academy destinations without touching recorded duels.
        if sectionKey=="academy" then
            offset=pageKey=="combat-review" and offset or 0
            sectionKey,pageKey="review","combat-review"
        end
        if sectionKey=="options" and pageKey=="combatvisuals" then sectionKey,pageKey,offset="studio","studio",0 end
        local oldOptionsSection=sectionKey=="options" and ({interface="Window Behavior",widget="Duel Widget"})[pageKey]
        if oldOptionsSection then pageKey,offset="options",0 end
        if sectionKey and pageKey and
            not (sectionKey == "wargames" and not ns.Client.IsRetail()) then
            for i, section in ipairs(sections) do
                if section.key == sectionKey then
                    for j, page in ipairs(section.pages) do
                        if page.key == pageKey or (sectionKey=="leaderboard" and pageKey=="profile" and page.key=="standings") then
                            scrollMemory[sectionKey .. ":" .. page.key] = pageKey=="profile" and 0 or offset
                            Select(i, j, true, false, true)
                            if oldOptionsSection and ns.Options then ns.Options.JumpSection(oldOptionsSection) end
                            return
                        end
                    end
                end
            end
        end
        Select(currentSection or 1, currentPage or 1, true, false, true)
    end,
    RefreshLanguage = function()
        for i,section in ipairs(sections) do
            section.label=L(section.sourceLabel)
            if railButtons[i] then railButtons[i].label:SetText(railButtons[i].primary and string.upper(section.label) or section.label) end
            for j,page in ipairs(section.pages) do
                page.label=L(page.sourceLabel)
                if subButtons[i] and subButtons[i][j] then subButtons[i][j].label:SetText(page.label) end
            end
        end
        if profileShortcut then profileShortcut.label:SetText(string.upper(L("My Profile"))) end
        if backButton and backButton.label then backButton.label:SetText(L("Back")) end
        -- ResumeWorkspace uses the normal page renderer on first open.
    end,
    SetPatchUnread = function(unread)
        if not patchDot then return end
        patchDot:SetShown(unread == true)
        if unread and patchDot:IsVisible() then
            if ns.Settings.Get("reduceMotion") then
                patchPulse:Stop()
                patchDot:SetAlpha(1)
            elseif not patchPulse:IsPlaying() then
                patchPulse:Play()
            end
        end
    end,
    RefreshSelection = function()
        if currentSection and currentPage then
            Select(currentSection, currentPage, true, true)
        end
        if refreshStudioAccent then refreshStudioAccent() end
    end,
    SelectKey = function(sectionKey, pageKey)
        -- Compatibility for old direct-review links only; removed lessons stay removed.
        if sectionKey=="academy" and pageKey=="combat-review" then sectionKey="review" end
        if sectionKey=="options" and pageKey=="combatvisuals" then sectionKey,pageKey="studio","studio" end
        local oldOptionsSection=sectionKey=="options" and ({interface="Window Behavior",widget="Duel Widget"})[pageKey]
        if oldOptionsSection then pageKey="options" end
        for sectionIndex, section in ipairs(sections) do
            if section.key == sectionKey then
                for pageIndex, page in ipairs(section.pages) do
                    if page.key == pageKey then
                        if not PageAvailable(section,page) then return false end
                        Select(sectionIndex, pageIndex)
                        if oldOptionsSection and ns.Options then ns.Options.JumpSection(oldOptionsSection) end
                        return true
                    end
                end
            end
        end
        return false
    end,
}

Window.frame:HookScript("OnShow",UpdateBack)

-- Like every other real action, Back participates in the ONE Search registry.
-- It is unavailable until the player actually has somewhere to return.
ns.Search.Register("navigation:back", "Back", "Navigation",
    "Return to your previous Duels page", function()
        return ns.Navigation.Back()
    end, function()
        return ns.Navigation.CanGoBack()
    end)

-- Persist the current scroll on /reload/relog even if the user didn't
-- navigate away or close the window before the interface was torn down.
local logout = CreateFrame("Frame")
logout:RegisterEvent("PLAYER_LOGOUT")
logout:SetScript("OnEvent", function()
    if workspaceReady then CapturePage() end
end)

-- Every visible page registers itself, so new pages join search automatically.
for sectionIndex, section in ipairs(sections) do
    for pageIndex, page in ipairs(section.pages) do
        local si, pi = sectionIndex, pageIndex
        ns.Search.Register("page:" .. section.key .. ":" .. page.key,
            page.sourceLabel, section.sourceLabel,
            (page.title or "") .. " " .. (page.subtitle or ""),
            function() Select(si, pi) end,
            function() return PageAvailable(section,page) end)
    end
end

Select(1, 1, true)
