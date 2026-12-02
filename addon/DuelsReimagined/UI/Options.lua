local _, ns = ...
local Style, Widgets, Motion = ns.Style, ns.Widgets, ns.Motion
local C, Settings = Style.color, ns.Settings
local Theme, Window, Fonts = ns.Theme, ns.Window, ns.Fonts

local Options = { settingTargets = {} }
ns.Options = Options

-- One scroll owner per Options page. Only section cards get outlines; the
-- scroll content itself is transparent, so separate groups do not blend into
-- one giant panel. The same shared thumb supports smaller window sizes.
local function Page(contentHeight)
    local scroll = CreateFrame("ScrollFrame", nil, Window.content)
    -- Leave a comfortable gap below the page subtitle, even with a short card.
    scroll:SetPoint("TOPLEFT", Window.content, "TOPLEFT", 26, -153)
    scroll:SetPoint("BOTTOMRIGHT", Window.content, "BOTTOMRIGHT", -26, 17)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(690, contentHeight)
    scroll:SetScrollChild(content)
    local function Clamp()
        local maxScroll = math.max(0, content:GetHeight() - scroll:GetHeight())
        if scroll:GetVerticalScroll() > maxScroll then
            scroll:SetVerticalScroll(maxScroll)
        end
    end
    local bar = Widgets.ScrollBar(scroll,
        function()
            return scroll:GetHeight(), content:GetHeight(),
                scroll:GetVerticalScroll()
        end,
        function(value)
            scroll:SetVerticalScroll(value)
        end,{})
    scroll:SetScript("OnSizeChanged", function(_, width)
        content:SetWidth(math.max(1, width or 1))
        if content.Relayout then content:Relayout(content:GetWidth()) end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        Clamp()
        bar:Refresh()
    end)
    scroll:SetScript("OnVerticalScroll", function() bar:Refresh() end)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxScroll,
            self:GetVerticalScroll() - delta * 48)))
        bar:Refresh()
        Widgets.CloseChoices()
    end)
    scroll:HookScript("OnShow", function()
        if content.Relayout then content:Relayout(content:GetWidth()) end
        Clamp()
        bar:Refresh()
    end)
    scroll:Hide()
    content.scrollOwner, content.scrollBar = scroll, bar
    return content
end

-- The approved gold icon/title/subtitle/motif artwork now has genuinely
-- cleaned alpha. A brown source strip ALSO exists inside the original
-- cardBody 9-slice's upper edge. Card() masks only its interior inset while
-- leaving the perimeter texture and its corners intact; no separate banner
-- backdrop or stretched center slice is needed.

local function Card(page, y, height)
    local card = CreateFrame("Frame", nil, page)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -y)
    card:SetPoint("TOPRIGHT", page, "TOPRIGHT", -18, -y)
    card:SetHeight(height)
    Style.Plate(card, "cardBody", { corner=15 })

    -- The brown band was baked into the top of the cardBody 9-slice atlas,
    -- NOT into the old banner gradient alone. The shared plate retains the
    -- approved copper outer rim, but this inset, near-black underlay hides
    -- the source's sepia top fill without covering those outside gold edges.
    -- BORDER sublevel 5 draws above cardBody's sublevel 4 and below ALL
    -- interactive rows, titles, icons and gold decorative text.
    local cleanTop = card:CreateTexture(nil, "BORDER", nil, 5)
    cleanTop:SetColorTexture(unpack(C.window))
    cleanTop:SetPoint("TOPLEFT", card, "TOPLEFT", 5, -5)
    cleanTop:SetPoint("TOPRIGHT", card, "TOPRIGHT", -5, -5)
    cleanTop:SetHeight(21)

    -- The banner is inset past the card's existing gold rim. It has NO
    -- baked strokes: only artwork/title/subtitle/motif can paint here.
    local headingBand = CreateFrame("Frame", nil, card)
    headingBand:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -6)
    headingBand:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -6)
    headingBand:SetHeight(72)
    headingBand:EnableMouse(false)
    -- The fixed artwork includes full-height glyphs and subtitle descenders;
    -- clipping this frame cuts letters at some render scales.
    if headingBand.SetClipsChildren then headingBand:SetClipsChildren(false) end
    card.optionsBand = headingBand

    -- A single native divider links the banner to the real settings body.
    -- The frame's existing 9-slice alone owns all four outside edges.
    local divider = Style.Fill(card, C.goldDim, "ARTWORK")
    divider:ClearAllPoints()
    divider:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -82)
    divider:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -82)
    divider:SetHeight(1)
    divider:SetAlpha(0.60)
    card.scrollOwner, card.scrollTop = page.scrollOwner, y
    return card
end

local appearance = Page(130)
local interface = Page(740)
local widgetPage = Page(480)
local combatVisuals = Page(180)
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Options / Appearance",appearance.scrollOwner) end
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Options / Interface",interface.scrollOwner) end

-- Four subcategories, one Options owner and one responsive layout.
local appearanceCard = Card(appearance, 0, 165)
local behaviorCard = Card(interface, 0, 100)
local gameAccessCard = Card(interface, 108, 100)
local accessCard = Card(interface, 216, 174)
local typographyCard = Card(interface, 398, 143)
local notificationsCard = Card(interface, 549, 100)
local hudCard = Card(widgetPage, 0, 290)
local hudNotificationsCard = Card(widgetPage, 298, 340)
local boundaryCard = Card(widgetPage, 646, 380)
local preparationCard = Card(widgetPage, 1040, 360)
local countdownCard = Card(combatVisuals, 0, 180)
local resultCard = Card(combatVisuals, 188, 210)
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Options / Combat Visuals",combatVisuals.scrollOwner) end
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Options / Widget",widgetPage.scrollOwner) end

local availability
-- Banner-only state stays local to the section construction pass.
do
local BANNER_ART = "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelOptionsBanner.png"
local COMPLETE_PALETTE = "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelPaletteMarks.tga"
local BANNER_ATLAS_W, BANNER_ATLAS_H = 2048, 256
local BANNER_CELL_W, BANNER_CELL_H = 640, 80
local BANNER_LEFT, BANNER_RIGHT = 112, 160
local BANNER_REFERENCE_WIDTH = 598 -- retain original artwork scale, not its lettering
local bannerIndices = {
    appearance = 0,
    motion = 1,
    access = 2,
    minimap = 3,
    typography = 4,
    notifications = 5,
    widget = 0,
    widgetNotifications = 0,
    countdown = 0,
    result = 0,
}
local bannerSubtitles = {
    appearance="FONT MATCHING & VISUAL IDENTITY",
    motion="MOVEMENT, BEHAVIOR & PERFORMANCE",
    access="GAME MENU & ADDON INTEGRATION",
    minimap="MINIMAP & FLOATING ACCESS ICON",
    typography="INTERFACE FONT & TEXT STYLING",
    notifications="TOOLTIPS, REMINDERS & GUIDANCE",
    widget="POSITION, SIZE & BEHAVIOR",
    widgetNotifications="ALERTS, SOUNDS & PREVIEWS",
    countdown="DUEL START & COUNTDOWN",
    result="VICTORY, DEFEAT & SCREEN EFFECTS",
}
-- One header renderer for all Options pages: live font labels, gold icon
-- art and motifs, without a separate backdrop.
local function Section(card, key, title, help, extra)
    local index = assert(bannerIndices[key], "Unknown Duels Options banner")
    local band = card.optionsBand
    local header = CreateFrame("Frame", nil, band)
    header:SetAllPoints(band)
    header:EnableMouse(true)

    local spriteX = (index % 2) * BANNER_CELL_W
    local spriteY = math.floor(index / 2) * BANNER_CELL_H
    local function Slice(fromX, toX)
        local piece = header:CreateTexture(nil, "ARTWORK", nil, 4)
        piece:SetTexture(BANNER_ART)
        piece:SetTexCoord(
            (spriteX + fromX) / BANNER_ATLAS_W,
            (spriteX + toX) / BANNER_ATLAS_W,
            spriteY / BANNER_ATLAS_H,
            (spriteY + BANNER_CELL_H) / BANNER_ATLAS_H)
        if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(piece) end
        return piece
    end
    -- Use only the icon and decorative motif slices. Never draw the old
    -- atlas lettering: all eight titles/subtitles are live shared fonts.
    local left = Slice(0, BANNER_LEFT)
    local right = Slice(BANNER_CELL_W - BANNER_RIGHT, BANNER_CELL_W)
    local isAppearance = key == "appearance"
    local nativeWidget = key == "widget" or key == "widgetNotifications" or key == "minimap" or key == "countdown" or key == "result"
    local nativeMotif
    if isAppearance then
        left:Hide()
        local palette = header:CreateTexture(nil, "ARTWORK", nil, 6)
        palette:SetTexture(COMPLETE_PALETTE)
        palette:SetSize(37, 37)
        palette:SetPoint("CENTER", header, "LEFT", 50, 0)
        local motifPalette = header:CreateTexture(nil, "ARTWORK", nil, 6)
        motifPalette:SetTexture(COMPLETE_PALETTE)
        motifPalette:SetSize(33, 33)
        motifPalette:SetPoint("CENTER", header, "RIGHT", -69, 0)
        ns.Chrome.Sharp(palette);ns.Chrome.Sharp(motifPalette)
        card.appearancePalette, card.appearanceMotifPalette = palette, motifPalette
    elseif nativeWidget then
        left:Hide();right:Hide()
        local kind=key=="widgetNotifications" and "notifications" or key=="minimap" and "launcher" or (key=="countdown" or key=="result") and "countdown" or "widget"
        local nativeIcon=ns.Chrome.WidgetGlyph(header,kind,34)
        nativeIcon:SetPoint("CENTER",header,"LEFT",50,0)
        nativeMotif=ns.Chrome.WidgetGlyph(header,kind,46)
        nativeMotif:SetPoint("RIGHT",header,"RIGHT",-19,0)
        nativeMotif:SetAlpha(.38)
    end
    left:SetPoint("LEFT", header, "LEFT", 0, 0)
    right:SetPoint("RIGHT", header, "RIGHT", 0, 0)

    local name = Style.Text(header, title, 20, C.pale)
    local sub = Style.Text(header, bannerSubtitles[key], 10, C.muted)
    name:SetWordWrap(false);sub:SetWordWrap(false)
    name:SetShadowColor(0,0,0,.85);name:SetShadowOffset(1,-1)
    sub:SetShadowColor(0,0,0,.8);sub:SetShadowOffset(1,-1)
    name:SetPoint("TOPLEFT",header,"TOPLEFT",88,-10)
    sub:SetPoint("TOPLEFT",header,"TOPLEFT",88,-42)
    card.optionsTitle,card.optionsSubtitle=name,sub

    local function FitSlices(self)
        local width = math.max(1, self:GetWidth())
        local height = math.max(1, self:GetHeight())
        local scale = math.min(math.max(1, height - 8) / BANNER_CELL_H,
            math.max(0.01, (width - 24) / BANNER_REFERENCE_WIDTH))
        left:SetSize(math.max(1, BANNER_LEFT * scale),
            math.max(1, BANNER_CELL_H * scale))
        right:SetSize(math.max(1, BANNER_RIGHT * scale),
            math.max(1, BANNER_CELL_H * scale))
        local motifWidth=nativeWidget and 75 or math.max(100,BANNER_RIGHT*scale)
        local showMotif=width-88-motifWidth>=190
        right:SetShown(not nativeWidget and showMotif)
        if nativeMotif then nativeMotif:SetShown(showMotif) end
        if isAppearance then card.appearanceMotifPalette:SetShown(showMotif) end
        local room=math.max(1,width-88-(showMotif and motifWidth or 8))
        name:SetSize(room,30);sub:SetSize(room,19)
        Style.ConstrainText(name,room,30,9)
        Style.ConstrainText(sub,room,19,7)
    end
    header:SetScript("OnSizeChanged", FitSlices)
    FitSlices(header)

    -- All live headings retain their original tooltips.
    -- No fake row controls; do not attach handlers to texture regions.
    ns.Tooltips.Bind(header, {
        title = title,
        detail = help .. (extra and (" " .. extra) or ""),
        anchor = "RIGHT",
    })
    card.optionsHeading = header
    return header
end

local appearanceDescription = Section(appearanceCard, "appearance", "Appearance",
    "Duel Hall is our permanent design; optional font matching is available.")
availability = Style.Text(appearanceCard, "", 12, C.muted)
availability:SetJustifyH("LEFT")
availability:SetWordWrap(true)
availability:SetPoint("TOPLEFT", appearanceCard, "TOPLEFT", 20, -131)
Section(behaviorCard, "motion", "Window & Motion",
    "Control how Duels moves, fades and responds while you play.",
    "Hold the eye to Peek. Fold leaves the header visible.")
Section(gameAccessCard, "access", "Game Access",
    "Choose where to open Duels from Blizzard's interface.",
    "The Escape menu button uses Blizzard's normal look unless EllesmereUI skins it.")
Section(accessCard, "minimap", "Minimap & Launcher",
    "Choose your minimap button or floating access icon.",
    "Drag either icon to move it. If both are hidden, type /duels to open this window.")
Section(typographyCard, "typography", "Typography",
    "Choose text appearance independently of window scale.",
    "Font matching is controlled under Appearance.")
Section(notificationsCard, "notifications", "Notifications & Help",
    "Choose which hints and notifications Duels shows.",
    "Patch reminders and shared addon tooltips.")
Section(hudCard, "widget", "Duel Widget",
    "Customize the independent duel companion.")
Section(hudNotificationsCard, "widgetNotifications", "Notifications",
    "Choose the notifications attached to your duel companion.",
    "Notification audio follows Blizzard's Effects volume.")
Section(boundaryCard,"widget","Boundary Assistant","Estimated duel area and native boundary warnings.","Distance is approximate; Blizzard warnings take priority.")
Section(preparationCard,"widget","Duel Preparation","Personal readiness reminders before a duel.","Optional, silent and advisory; click-to-cast only out of combat.")
Section(countdownCard,"countdown","Duel Countdown",
    "Show a cinematic countdown when a duel begins.",
    "The fight cue follows the observed Blizzard countdown; reduced motion is respected.")
Section(resultCard,"result","Duel Result",
    "Show the outcome of a completed duel. Previews are sample data only.",
    "The screen-edge glow fades automatically and never takes control of your character.")
end -- Options banner scope

local unavailable = "Enable EllesmereUI and its third-party skinning support to use this setting."
local rows = {}

local function MarkPosition(row, card, top)
    row.optionsScroll, row.optionsY = card.scrollOwner, card.scrollTop - top
    return row
end

-- Search must reveal the target in scrollable pages, not merely select a page
-- while the relevant row remains below the viewport.
local function RegisterOption(key, name, detail, pageKey, widget, available)
    local function Reveal()
            if ns.Navigation and ns.Navigation.SelectKey then
                ns.Navigation.SelectKey("options", pageKey)
            end
            if widget and widget.optionsScroll then
                local sf, top = widget.optionsScroll, widget.optionsY or 0
                local current, height = sf:GetVerticalScroll(), sf:GetHeight()
                if top < current + 18 or top + widget:GetHeight() > current + height - 18 then
                    local maxScroll = math.max(0,
                        sf:GetScrollChild():GetHeight() - height)
                    sf:SetVerticalScroll(math.max(0,
                        math.min(maxScroll, top - 46)))
                end
                if widget.hover then
                    Motion.Stop(widget.hover, 0.34)
                    Motion.Fade(widget.hover, 0, 0.72)
                end
            end
            -- our earlier addon's 2-pulse destination outline: it follows the same
            -- real widget/search target and cancels the previous pulse.
            if widget and ns.Feedback then ns.Feedback.PulseTarget(widget) end
    end
    Options.settingTargets[key]=Reveal
    ns.Search.Register("setting:" .. key, name,
        "Options / " .. (pageKey == "options" and "Appearance" or pageKey == "widget" and "Widget" or pageKey == "combatvisuals" and "Combat Visuals" or "Interface"),
        detail, Reveal, available)
end

local function AddToggle(card, pageKey, key, name, detail, top, requiresEllesmere, available)
    local row = Widgets.ToggleRow(card, name, detail,
        function(value) Settings.Set(key, value) end,
        function() Settings.Reset(key) end)
    row:SetPoint("TOPLEFT", card, "TOPLEFT", 20, top)
    row:SetPoint("TOPRIGHT", card, "TOPRIGHT", -20, top)
    MarkPosition(row, card, top)
    rows[#rows + 1] = { key = key, widget = row, needsEllesmere = requiresEllesmere }
    RegisterOption(key, name, detail, pageKey, row, available)
    return row
end

local matchFontRow = AddToggle(appearanceCard, "options", "matchFont", "Match EllesmereUI font",
    "Use your selected EllesmereUI interface font.", -61, true)
local profileModelRow=AddToggle(appearanceCard,"options","profileShowModel","Live character model",
    "Display your character in 3D where available; otherwise show a portrait or class emblem.",-118,false)
local profileBackdropRow=AddToggle(appearanceCard,"options","profileFactionBackdrop","Faction profile background",
    "Use your faction colors behind the character instead of a neutral bronze background.",-170,false)
local shareProfileRow=AddToggle(appearanceCard,"options","shareDuelistProfile","Share my Duelist Profile (test)",
    "Account-wide. Share your equipped cosmetics and showcase with your private test partner.",-222,false)
local autoPeekRow = AddToggle(behaviorCard, "interface", "autoPeekMoving", "Automatic Peek while moving",
    "Fade the window during movement; restore it when you stop.", -64, false)
local reduceMotionRow = AddToggle(behaviorCard, "interface", "reduceMotion", "Reduce motion",
    "Shorten or skip UI animation while retaining visual feedback.", -119, false)
local hudEnabledRow=AddToggle(hudCard,"widget","duelHUDEnabled","Show Duel Widget",
    "Show the independent duel companion, separate from the floating access icon.",-90,false)
local hudLockRow=AddToggle(hudCard,"widget","duelHUDLocked","Lock position",
    "Prevent moving the duel companion by its header.",-119,false)
local hudAdaptiveRow=AddToggle(hudCard,"widget","duelHUDAdaptive","Adaptive layout",
    "Automatically resize as the duel state changes. Off keeps a fixed height.",-148,false)
local hudStatsRow=AddToggle(hudCard,"widget","duelHUDSessionStats","Show session statistics",
    "Show recorded duels, wins, losses and confirmed rating changes. Live recording must be enabled.",-178,false)
local rematchRow=AddToggle(hudCard,"widget","duelHUDRematch","Show Quick Rematch",
    "Offer a rematch after an observed duel with the same selected opponent.",-200,false)
local showdownConsentRow=AddToggle(hudCard,"widget","showdownConsent","Showdowns (private test)",
    "Allow invitations and series messages with a compatible previous duel opponent. No ranking or rewards.",-200,false)
local showdownCountdownRow=AddToggle(hudCard,"widget","showdownCountdown","Showdown countdown",
    "Use the exclusive Showdown animation for an assigned series round.",-200,false)
local showdownPreviewButton=Style.Action(hudCard,"Preview Showdowns","footer")
showdownPreviewButton:SetHeight(30);MarkPosition(showdownPreviewButton,hudCard,-200)
showdownPreviewButton:SetScript("OnClick",function()
    local ok,why=ns.ShowdownUI.Preview("widget")
    if ok then
        -- The independent widget is below the main DIALOG window.
        if Window.frame:IsShown() then Window.Toggle() end
    elseif ns.Feedback then ns.Feedback.Toast(why,showdownPreviewButton)end
end)
RegisterOption("previewShowdowns","Preview Showdowns","Inspect the simulated widget, invitation, scoreboard and result. Live series are not enabled.","widget",showdownPreviewButton)
local instanceRows={}
instanceRows[1]=AddToggle(hudCard,"widget","duelHUDHideInstances","Automatically hide in instances","Temporarily hide the regular Duel Widget; restore it when you leave.",-210,false)
instanceRows[2]=AddToggle(hudCard,"widget","duelHUDInstanceNotice","Show instance visibility notification","Show a brief silent notice when the widget hides automatically.",-240,false)
instanceRows[3]=AddToggle(hudCard,"widget","duelHUDHideDungeon","Hide in dungeons","Temporarily hide in dungeon instances.",-270,false)
instanceRows[4]=AddToggle(hudCard,"widget","duelHUDHideRaid","Hide in raids","Temporarily hide in raids.",-300,false)
instanceRows[5]=AddToggle(hudCard,"widget","duelHUDHideBattleground","Hide in battlegrounds","Temporarily hide in battlegrounds.",-330,false)
instanceRows[6]=AddToggle(hudCard,"widget","duelHUDHideArena","Hide in arenas","Temporarily hide in arenas; War Games controls are unaffected.",-360,false)
local preparationRows,preparationEntries={},{}
do
    local definitions={
        {"prepEnabled","Enable preparation checks","Show relevant warnings while preparing to challenge another player."},
        {"prepClickCast","Click to cast","Cast supported, learned preparation spells when you click a warning outside combat."},
        {"prepHealth","Low health","Warn below 90% health."},
        {"prepMana","Low mana","Warn below 80% mana on mana-using characters."},
        {"prepDurability","Low durability","Warn if a readable equipped item is below 25% durability."},
        {"prepFortitude","Power Word: Fortitude","Remind you to apply this learned buff.",true},
        {"prepInnerFire","Inner Fire","Remind you to apply this learned Forever buff.",true},
        {"prepShadowform","Shadowform","Remind you to activate your applicable learned form.",true},
        {"prepIntellect","Arcane Intellect","Remind you to apply this learned buff.",true},
        {"prepMark","Mark of the Wild","Remind you to apply this learned buff.",true},
        {"prepShout","Battle Shout","Remind you to apply this learned buff.",true},
        {"prepSkyfury","Skyfury","Remind you to apply this learned buff.",true},
        {"prepBronze","Blessing of the Bronze","Remind you to apply this learned buff.",true},
        {"prepLethalPoison","Lethal poison","Remind you to choose a learned lethal poison.",true},
        {"prepUtilityPoison","Utility poison","Remind you to choose a learned utility poison.",true},
        {"prepWeapon","Weapon enhancement","Remind you if the main hand has no readable temporary enchant.",true},
        {"prepPet","Pet readiness","Remind you about missing or dead pets in supported builds.",true},
    }
    for i,def in ipairs(definitions) do
        local key,title,help,classSpecific=def[1],def[2],def[3],def[4]
        local visible=classSpecific and function()return ns.DuelPreparation.ChecksForClass()[key]==true end or nil
        local row=AddToggle(preparationCard,"widget",key,title,help,-90-(i-1)*30,false,visible)
        preparationRows[#preparationRows+1]={key=key,row=row}
        preparationEntries[#preparationEntries+1]={widget=row,visible=visible}
    end
    for _,def in ipairs({{"checkPreparation","Check preparation now",false},{"previewPreparation","Preview preparation warnings",true}}) do
        local key,title,sample=def[1],def[2],def[3]
        local button=Style.Action(preparationCard,title,"footer")
        button:SetHeight(30);MarkPosition(button,preparationCard,-360)
        button:SetScript("OnClick",function()
            local ok,why=ns.DuelPreparation.Request(sample)
            if not ok and ns.Feedback then ns.Feedback.Toast(why,button) end
        end)
        RegisterOption(key,title,sample and "Show sample warnings; no spells are cast." or "Check your character without selecting an opponent.","widget",button)
        preparationEntries[#preparationEntries+1]={widget=button,height=30}
    end
end
local boundaryRows={}
boundaryRows[1]=AddToggle(boundaryCard,"widget","boundaryEnabled","Enable boundary assistant","Guide you during ordinary outdoor duels.",-90,false)
boundaryRows[2]=AddToggle(boundaryCard,"widget","boundaryCompass","Attach compass to widget","Off: move the independent compass during preview. Its position is saved.",-120,false)
boundaryRows[6]=AddToggle(boundaryCard,"widget","boundaryShowCompass","Show compass","Show the compass, attached or independently positioned.",-120,false)
boundaryRows[3]=AddToggle(boundaryCard,"widget","boundaryMinimap","Minimap boundary ring","Show an estimated area when the minimap scale is readable.",-150,false)
boundaryRows[4]=AddToggle(boundaryCard,"widget","boundaryVignette","Screen-edge warning","Show a restrained glow near the estimated edge or outside.",-180,false)
boundaryRows[5]=AddToggle(boundaryCard,"widget","boundarySound","Boundary warning sound","Play an Effects-channel warning on Blizzard's out-of-bounds event.",-210,false)
boundaryRows[7]=AddToggle(boundaryCard,"widget","boundaryPredictive","Movement-aware warnings","Warn earlier when measured outward movement suggests the estimated edge is close.",-240,false)
boundaryRows[8]=AddToggle(boundaryCard,"widget","boundaryReturnGuidance","Estimated return distance","Outside the boundary, show an estimated return distance with a safety margin.",-270,false)
boundaryRows[9]=AddToggle(boundaryCard,"widget","boundaryReturnFlash","Return confirmation","Briefly celebrate a native in-bounds event.",-300,false)
boundaryRows[10]=AddToggle(boundaryCard,"widget","boundaryDynamicRing","Distance gauge","Fill the compass segments as you approach the estimated edge.",-330,false)
local boundarySliders={}
for i,entry in ipairs({
    {"boundaryScale","Compass size","Scale relative to the Duel Widget.",.75,1.25},
    {"boundaryRingOpacity","Minimap ring opacity","Adjust visibility of the estimated ring.",.2,1},
    {"boundaryWarningIntensity","Warning intensity","Adjust the screen-edge warning glow.",.1,1},
    {"boundaryOpacity","Compass opacity","Adjust compass transparency.",.3,1},
    {"boundaryResponsiveness","Arrow responsiveness","Higher values turn the arrow more quickly.",.5,2},
    {"boundaryGlow","Compass glow","Adjust the breathing glow, or turn it off.",0,1},
    {"boundaryRingThickness","Minimap ring thickness","Adjust the width of the minimap boundary markers.",.5,2},
}) do
    local key,title,help=entry[1],entry[2],entry[3]
    local row=Widgets.SliderRow(boundaryCard,title,help,entry[4],entry[5],.05,
        function(v)Settings.Set(key,v)end,function()Settings.Reset(key)end,
        function(v)return math.floor(v*100+.5).."%"end,true)
    MarkPosition(row,boundaryCard,-240-(i-1)*36)
    RegisterOption(key,title,help,"widget",row)
    boundarySliders[i]={row,key}
end
local boundaryChoiceRows={}
do
    local colors={{"default","Palette default"},{"green","Green"},{"blue","Blue"},{"teal","Teal"},{"gold","Gold"},{"orange","Orange"},{"red","Red"},{"violet","Violet"},{"white","Warm white"}}
    for _,def in ipairs({
        {"boundaryDistanceUnit","Distance unit","Display-only conversion; estimates are unchanged.",{{"yards","Yards"},{"meters","Meters"}}},
        {"boundaryDistanceMode","Distance display","Show center distance, remaining edge distance, or both (C / E).",{{"center","To center"},{"edge","To boundary"},{"both","Both"}}},
        {"boundaryVisibility","Compass visibility","Choose when the compass appears; native outside warnings take priority.",{{"always","Always"},{"adaptive","Adaptive fade"},{"warning","Warning only"},{"emergency","Emergency only"}}},
        {"boundaryPreviewScenario","Preview scenario","Select a labeled sample situation; no live position reads.",{{"auto","Automatic cycle"},{"safe","Inside area"},{"near","Approaching edge"},{"outside","Out of bounds"},{"return","Returned in bounds"}}},
        {"boundaryPalette","Warning palette","Classic green/amber/red or high-contrast blue/gold/orange.",{{"classic","Classic"},{"accessible","Colorblind-friendly"}}},
        {"boundarySafeColor","Inside color","Override the palette for the inside state.",colors},
        {"boundaryNearColor","Approaching color","Override the palette for the estimated edge state.",colors},
        {"boundaryOutsideColor","Outside color","Override the palette for a native outside warning.",colors},
    }) do
        local key,title,help=def[1],def[2],def[3]
        local choices={}
        for _,item in ipairs(def[4]) do choices[#choices+1]={key=item[1],label=item[2]} end
        local row=Widgets.ChoiceRow(boundaryCard,title,help,function(v)Settings.Set(key,v)end,
            function()Settings.Reset(key)end,false)
        MarkPosition(row,boundaryCard,-350)
        RegisterOption(key,title,help,"widget",row)
        boundaryChoiceRows[#boundaryChoiceRows+1]={row,key,choices}
    end
end
local boundarySoundChoice=Widgets.ChoiceRow(boundaryCard,"Boundary warning sound effect",
    "Choose the default warning or a registered SharedMedia sound.",
    function(key)Settings.Set("boundarySoundPack",key)end,
    function()Settings.Reset("boundarySoundPack")end,false,false,true)
local function RefreshBoundarySound()
    local key=Settings.Get("boundarySoundPack")
    boundarySoundChoice:SetChoices(ns.CountdownAudio.GetBoundarySoundChoices(key),key)
end
boundarySoundChoice.BeforeOpen=RefreshBoundarySound
MarkPosition(boundarySoundChoice,boundaryCard,-350)
RegisterOption("boundarySoundPack","Boundary warning sound effect","Select a Blizzard or SharedMedia warning sound.","widget",boundarySoundChoice)
local boundarySoundPreview=Style.Action(boundaryCard,"Preview warning sound","footer")
boundarySoundPreview:SetHeight(30);MarkPosition(boundarySoundPreview,boundaryCard,-380)
boundarySoundPreview:SetScript("OnClick",function()
    local ok,why=ns.DuelBoundary.PreviewSound()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,boundarySoundPreview) end
end)
RegisterOption("previewBoundarySound","Preview boundary warning sound","Listen to the selected sound.","widget",boundarySoundPreview)
local resetBoundaryPosition=Style.Action(boundaryCard,"Reset detached compass position","footer")
resetBoundaryPosition:SetHeight(30);MarkPosition(resetBoundaryPosition,boundaryCard,-410)
resetBoundaryPosition:SetScript("OnClick",function()
    local x,y=Settings.DefaultVisualLayout("boundaryCompass")
    Settings.SetVisualLayout("boundaryCompass",x,y,1);ns.DuelBoundary.Refresh()
    if ns.Feedback then ns.Feedback.ConfirmAction(resetBoundaryPosition,"Position restored") end
end)
RegisterOption("resetBoundaryPosition","Reset detached compass position","Restore independent compass position.","widget",resetBoundaryPosition)
local boundaryPreview=Style.Action(boundaryCard,"Preview boundary assistant","footer")
boundaryPreview:SetHeight(30)
MarkPosition(boundaryPreview,boundaryCard,-348)
boundaryPreview:SetScript("OnClick",function()
    local ok,why=ns.DuelBoundary.TogglePreview()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,boundaryPreview) end
end)
RegisterOption("previewBoundary","Preview boundary assistant","Show sample compass and minimap states; drag detached compass to save its position.","widget",boundaryPreview)
local countdownRow=AddToggle(countdownCard,"combatvisuals","duelCountdownVisual","Show duel countdown",
    "Animate the numbers and FIGHT! when a duel starts. Works independently of the Duel Widget.",-90,false)
local introLighting=AddToggle(countdownCard,"combatvisuals","duelIntroLighting","Duel introduction glow",
    "Brief edge lighting for ranked duels, Showdown rounds and tournament finals. Never replaces boundary or result warnings.",-120,false)
local countdownChoice=Widgets.ChoiceRow(countdownCard,"Animation style",
    "Choose a different entrance, impact and exit animation.",
    function(key) Settings.Set("duelCountdownStyle",key) end,
    function() Settings.Reset("duelCountdownStyle") end,false)
MarkPosition(countdownChoice,countdownCard,-125)
RegisterOption("duelCountdownStyle","Animation style","Choose a cinematic countdown style","combatvisuals",countdownChoice)
local countdownFont=Widgets.ChoiceRow(countdownCard,"Countdown font",
    "Choose a Blizzard or shared font for the countdown only. Interface font matching never overrides it.",
    function(key) Settings.Set("duelCountdownFont",key) end,
    function() Settings.Reset("duelCountdownFont") end,false,true)
MarkPosition(countdownFont,countdownCard,-196)
RegisterOption("duelCountdownFont","Countdown font","Choose a separate Blizzard or shared font for combat visuals","combatvisuals",countdownFont)
local countdownSounds=AddToggle(countdownCard,"combatvisuals","duelCountdownSounds","Countdown sounds",
    "Play a sound for each of the three numbers. FIGHT! has separate settings.",-267,false)
local soundPack=Widgets.ChoiceRow(countdownCard,"Countdown sound",
    "Choose a game voice pack, a built-in cue or a SharedMedia sound repeated for 3, 2 and 1.",
    function(key) Settings.Set("duelCountdownSoundPack",key) end,
    function() Settings.Reset("duelCountdownSoundPack") end,false,false,true)
soundPack.BeforeOpen=function()
    local key=Settings.Get("duelCountdownSoundPack")
    soundPack:SetChoices(ns.CountdownAudio.GetChoices(key),key)
end
MarkPosition(soundPack,countdownCard,-303)
RegisterOption("duelCountdownSoundPack","Countdown sound","Choose a grouped countdown voice or sound pack","combatvisuals",soundPack)
local audioChannel=Widgets.ChoiceRow(countdownCard,"Sound volume channel",
    "Use the selected Blizzard audio slider. Does not change any Blizzard sound settings.",
    function(key) Settings.Set("duelCountdownAudioChannel",key) end,
    function() Settings.Reset("duelCountdownAudioChannel") end,false)
MarkPosition(audioChannel,countdownCard,-374)
RegisterOption("duelCountdownAudioChannel","Sound volume channel","Choose Effects, Master, Ambience, Music or Dialog","combatvisuals",audioChannel)
local fightSounds=AddToggle(countdownCard,"combatvisuals","duelFightSounds","FIGHT! sound",
    "Play a separate sound when the FIGHT! effect appears.",-445,false)
local fightPack=Widgets.ChoiceRow(countdownCard,"FIGHT! sound effect",
    "Choose an announcer voice, sword effect or SharedMedia sound, independently of countdown sounds.",
    function(key) Settings.Set("duelFightSoundPack",key) end,
    function() Settings.Reset("duelFightSoundPack") end,false,false,true)
fightPack.BeforeOpen=function()
    local key=Settings.Get("duelFightSoundPack")
    fightPack:SetChoices(ns.CountdownAudio.GetFightChoices(key),key)
end
MarkPosition(fightPack,countdownCard,-480)
RegisterOption("duelFightSoundPack","FIGHT! sound effect","Choose the duel start sound","combatvisuals",fightPack)
local fightChannel=Widgets.ChoiceRow(countdownCard,"FIGHT! volume channel",
    "Use a Blizzard volume slider independently of the three countdown numbers.",
    function(key) Settings.Set("duelFightAudioChannel",key) end,
    function() Settings.Reset("duelFightAudioChannel") end,false)
MarkPosition(fightChannel,countdownCard,-551)
RegisterOption("duelFightAudioChannel","FIGHT! volume channel","Choose the Blizzard audio channel for FIGHT!","combatvisuals",fightChannel)
local countdownPreview=Style.Action(countdownCard,"Preview countdown","footer")
countdownPreview:SetHeight(30)
MarkPosition(countdownPreview,countdownCard,-622)
countdownPreview:SetScript("OnClick",function()
    local ok,why=ns.DuelCountdown.Preview()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,countdownPreview) end
end)
RegisterOption("previewDuelCountdown","Preview countdown","Play the countdown animation without starting a duel","combatvisuals",countdownPreview)
local rankedPreview=Style.Action(countdownCard,"Preview ranked confrontation","footer")
rankedPreview:SetHeight(30)
rankedPreview:SetScript("OnClick",function()
    local ok,why=ns.DuelCountdown.PreviewRanked()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,rankedPreview) end
end)
RegisterOption("previewRankedConfrontation","Preview ranked confrontation","Preview the ranked countdown with simulated players","combatvisuals",rankedPreview)
local editLayout=Style.Action(countdownCard,"Edit layout","footer")
editLayout:SetHeight(30)
MarkPosition(editLayout,countdownCard,-657)
editLayout:SetScript("OnClick",function()
    local ok,why=ns.EditMode.Open("countdown")
    if not ok and ns.Feedback then ns.Feedback.Toast(why,editLayout) end
end)
RegisterOption("editCountdownLayout","Edit countdown layout","Move and resize the entire countdown effect","combatvisuals",editLayout)
local editTournamentHUD=Style.Action(hudCard,"Edit tournament HUD","footer")
editTournamentHUD:SetHeight(30)
editTournamentHUD:SetScript("OnClick",function()
    local ok,why=ns.EditMode.Open("tournamentHUD")
    if not ok and ns.Feedback then ns.Feedback.Toast(why,editTournamentHUD) end
end)
RegisterOption("editTournamentHUD","Edit tournament HUD","Move and scale the tournament scoreboard","widget",editTournamentHUD)
local resultVisual=AddToggle(resultCard,"combatvisuals","duelResultVisual","Show duel result",
    "Reveal the victory or defeat banner after a locally observed duel result.",-90,false)
local resultVignette=AddToggle(resultCard,"combatvisuals","duelResultVignette","Screen-edge glow",
    "Fade gold around the edges for victory, crimson for defeat.",-125,false)
local victorySounds=AddToggle(resultCard,"combatvisuals","duelVictorySounds","Victory sounds",
    "Play a sound when the victory banner appears.",-161,false)
local defeatSounds=AddToggle(resultCard,"combatvisuals","duelDefeatSounds","Defeat sounds",
    "Play a sound when the defeat banner appears.",-338,false)
local function ResultAudio(kind,title,prefix,top,enabled)
    local packKey,channelKey=prefix.."SoundPack",prefix.."AudioChannel"
    local pack=Widgets.ChoiceRow(resultCard,title.." sound effect","Choose a sound pack or SharedMedia sound.",
        function(key) Settings.Set(packKey,key) end,function() Settings.Reset(packKey) end,false,false,true)
    local function RefreshChoices()
        local key=Settings.Get(packKey)
        pack:SetChoices(ns.CountdownAudio.GetResultChoices(kind,key),key)
    end
    pack.BeforeOpen=RefreshChoices
    MarkPosition(pack,resultCard,top-35)
    RegisterOption(packKey,title.." sound effect","Choose the "..kind.." sound","combatvisuals",pack)
    local channel=Widgets.ChoiceRow(resultCard,title.." volume channel","Use the selected Blizzard audio slider.",
        function(key) Settings.Set(channelKey,key) end,function() Settings.Reset(channelKey) end,false)
    MarkPosition(channel,resultCard,top-106)
    RegisterOption(channelKey,title.." volume channel","Choose the Blizzard volume channel","combatvisuals",channel)
    return {enabled=enabled,pack=pack,channel=channel,refresh=RefreshChoices,prefix=prefix,packKey=packKey,channelKey=channelKey}
end
local victoryAudio=ResultAudio("victory","Victory","duelVictory",-161,victorySounds)
local defeatAudio=ResultAudio("defeat","Defeat","duelDefeat",-338,defeatSounds)
local function ResultPreview(label,outcome,y)
    local button=Style.Action(resultCard,label,"footer")
    button:SetHeight(30);MarkPosition(button,resultCard,y)
    button:SetScript("OnClick",function()
        local ok,why=ns.DuelResult.Preview(outcome)
        if not ok and ns.Feedback then ns.Feedback.Toast(why,button) end
    end)
    RegisterOption("previewResult"..outcome,label,"Preview the duel-end banner using sample data","combatvisuals",button)
    return button
end
local victoryPreview=ResultPreview("Preview victory","won",-515)
local defeatPreview=ResultPreview("Preview defeat","lost",-550)
local consentRow
if ns.CompetitiveStorage and ns.CompetitiveStorage.PeerEpoch() then
    consentRow = AddToggle(behaviorCard,"interface","competitiveConsent","Allow competitive duel exchange",
        "Opt in to compatible peer agreements before the countdown. Never accepts a duel automatically.",-229,false)
end
local warConsentRow
if ns.WarGames and ns.WarGames.PeerTestingEnabled() then
    warConsentRow=AddToggle(behaviorCard,"interface","warGamesConsent","War Games captain exchange",
        "Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges.",-284,false)
end
local tooltipsRow = AddToggle(notificationsCard, "interface", "showTooltips", "Show addon tooltips",
    "Show helpful descriptions when hovering over Duels controls.", -64, false)
local reminderRow = AddToggle(notificationsCard, "interface", "patchNotesReminder", "New patch reminder",
    "Show a subtle unread dot on Patch Notes when a new update is published.",
    -119, false)
local notifyRow=AddToggle(hudNotificationsCard,"widget","notificationEnabled","Show notifications",
    "Show cards while the Duel HUD is visible or folded. Hiding the HUD disables notifications. Never interrupts duels or combat.",-174,false)
local notifySoundRow=AddToggle(hudNotificationsCard,"widget","notificationSounds","Notification sounds",
    "Play your notification sound through Blizzard's Effects channel.",-230,false)
local notifyPreview=Style.Action(hudNotificationsCard,"Preview update notification","footer")
notifyPreview:SetHeight(30)
MarkPosition(notifyPreview,hudNotificationsCard,-284)
notifyPreview:SetScript("OnClick",function()
    if ns.Notifications then
        local ok,why=ns.Notifications.Preview()
        if not ok and ns.Feedback then ns.Feedback.Toast(why,notifyPreview) end
    end
end)
RegisterOption("previewUpdateNotification","Preview update notification",
    "Preview the update card and its sound without inventing a real release.","widget",notifyPreview)
local promotionPreview=Style.Action(hudNotificationsCard,"Preview rank promotion","footer")
promotionPreview:SetHeight(30)
MarkPosition(promotionPreview,hudNotificationsCard,-322)
promotionPreview:SetScript("OnClick",function()
    if ns.Notifications then
        local ok,why=ns.Notifications.PreviewPromotion()
        if not ok and ns.Feedback then ns.Feedback.Toast(why,promotionPreview) end
    end
end)
RegisterOption("previewRankPromotion","Preview rank promotion",
    "Simulate a promotion without changing ranks, rating or duel history.","widget",promotionPreview)
local achievementPreview=Style.Action(hudNotificationsCard,"Preview achievement notification","footer")
achievementPreview:SetHeight(30)
MarkPosition(achievementPreview,hudNotificationsCard,-360)
achievementPreview:SetScript("OnClick",function()
    if ns.Notifications then
        local ok,why=ns.Notifications.PreviewAchievement()
        if not ok and ns.Feedback then ns.Feedback.Toast(why,achievementPreview) end
    end
end)
RegisterOption("previewAchievement","Preview achievement notification",
    "Preview the achievement card, included reward names and sound without awarding points.","widget",achievementPreview)
local warningPreview=Style.Action(hudNotificationsCard,"Preview warning notification","footer")
warningPreview:SetHeight(30)
MarkPosition(warningPreview,hudNotificationsCard,-398)
warningPreview:SetScript("OnClick",function()
    if ns.Notifications then
        local ok,why=ns.Notifications.PreviewWarning()
        if not ok and ns.Feedback then ns.Feedback.Toast(why,warningPreview) end
    end
end)
RegisterOption("previewWarning","Preview warning notification",
    "Preview the compact warning card without changing duel results.","widget",warningPreview)
local recordNotify=AddToggle(hudNotificationsCard,"widget","personalRecordNotifications","Personal record notifications",
    "Celebrate genuine improvements. Multiple records from a duel are grouped.",-436,false)
local recordSound=Widgets.ChoiceRow(hudNotificationsCard,"Personal record sound",
    "Choose a celebration sound, SharedMedia sound or no sound.",
    function(key)Settings.Set("personalRecordNotificationSound",key)end,
    function()Settings.Reset("personalRecordNotificationSound")end,false,false,true)
local function RefreshRecordSound()
    local key=Settings.Get("personalRecordNotificationSound")
    recordSound:SetChoices(ns.CountdownAudio.GetRecordNotificationChoices(key),key)
end
recordSound.BeforeOpen=RefreshRecordSound
MarkPosition(recordSound,hudNotificationsCard,-492)
RegisterOption("personalRecordNotificationSound","Personal record sound","Choose the record celebration sound.","widget",recordSound)
local recordPreview=Style.Action(hudNotificationsCard,"Preview personal record notification","footer")
recordPreview:SetHeight(30);MarkPosition(recordPreview,hudNotificationsCard,-562)
recordPreview:SetScript("OnClick",function()
    if ns.Notifications then
        local ok,why=ns.Notifications.PreviewPersonalRecord()
        if not ok and ns.Feedback then ns.Feedback.Toast(why,recordPreview) end
    end
end)
RegisterOption("previewPersonalRecord","Preview personal record notification","Preview without changing records.","widget",recordPreview)
local gameMenuRow = AddToggle(gameAccessCard, "interface", "showGameMenuButton", "Show Escape menu button",
    "Add Duels Reimagined to Blizzard's Escape menu. Uses Blizzard's normal look unless EllesmereUI skins that menu.",
    -64, false)

local fontChoice = Widgets.ChoiceRow(typographyCard, "Interface font",
    "Blizzard by default; includes fonts registered with SharedMedia.",
    function(key) Settings.Set("fontChoice", key) end,
    function() Settings.Reset("fontChoice") end, false,true)
fontChoice:SetPoint("TOPLEFT", typographyCard, "TOPLEFT", 20, -64)
fontChoice:SetPoint("TOPRIGHT", typographyCard, "TOPRIGHT", -20, -64)
MarkPosition(fontChoice, typographyCard, -64)
RegisterOption("fontChoice", "Interface font",
    "Choose a Blizzard or LibSharedMedia font for the addon", "interface", fontChoice)

local fontScale = Widgets.SliderRow(typographyCard, "Text size",
    "Adjust text size without changing the menu scale.",
    Settings.MIN_FONT_SCALE, Settings.MAX_FONT_SCALE, Settings.FONT_SCALE_STEP,
    function(v) Settings.Set("fontScale", v) end,
    function() Settings.Reset("fontScale") end)
fontScale:SetPoint("TOPLEFT", typographyCard, "TOPLEFT", 20, -131)
fontScale:SetPoint("TOPRIGHT", typographyCard, "TOPRIGHT", -20, -131)
MarkPosition(fontScale, typographyCard, -131)
RegisterOption("fontScale", "Text size",
    "Change interface font scale between 75 and 150 percent", "interface", fontScale)

local outlineChoices = {
    { key = "default", label = "Default" },
    { key = "none", label = "None" },
    { key = "outline", label = "Outline" },
    { key = "thick", label = "Thick Outline" },
}
local fontOutline = Widgets.ChoiceRow(typographyCard, "Text outline",
    "Use the original style, or choose a clearer outline.",
    function(key) Settings.Set("fontOutline", key) end,
    function() Settings.Reset("fontOutline") end, true)
fontOutline:SetPoint("TOPLEFT", typographyCard, "TOPLEFT", 20, -202)
fontOutline:SetPoint("TOPRIGHT", typographyCard, "TOPRIGHT", -20, -202)
MarkPosition(fontOutline, typographyCard, -202)
RegisterOption("fontOutline", "Text outline",
    "Choose default, none, outline or thick outline", "interface", fontOutline)

-- our earlier addon access behavior: one shared owner controls minimap and widget.
local accessModes = {
    { key = "minimap", label = "Minimap" },
    { key = "widget", label = "Widget" },
    { key = "both", label = "Both" },
    { key = "none", label = "Hidden" },
}
local iconMode = Widgets.ChoiceRow(accessCard, "Icon mode",
    "Show a minimap button, movable widget, both, or neither.",
    function(value) Settings.Set("iconMode", value) end,
    function() Settings.Reset("iconMode") end, true)
iconMode:SetPoint("TOPLEFT", accessCard, "TOPLEFT", 20, -64)
iconMode:SetPoint("TOPRIGHT", accessCard, "TOPRIGHT", -20, -64)
MarkPosition(iconMode, accessCard, -64)
RegisterOption("iconMode", "Icon mode",
    "Choose minimap, floating widget, both, or hidden", "interface", iconMode)
RegisterOption("minimapButton", "Minimap button",
    "Configure minimap button and floating widget", "interface", iconMode)

local function HasMinimap()
    local mode = Settings.Get("iconMode")
    return mode == "minimap" or mode == "both"
end
local function HasWidget()
    local mode = Settings.Get("iconMode")
    return mode == "widget" or mode == "both"
end
local minimapSize = Widgets.SliderRow(accessCard, "Minimap icon size",
    "Resize the minimap icon (24 to 64 pixels).",
    Settings.MIN_MINIMAP_SIZE, Settings.MAX_MINIMAP_SIZE, Settings.MINIMAP_SIZE_STEP,
    function(value) Settings.Set("minimapSize", value) end,
    function()
        Settings.Reset("minimapSize")
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end,
    function(value) return math.floor(value + 0.5) .. " px" end, true)
MarkPosition(minimapSize, accessCard, -131)
RegisterOption("minimapSize", "Minimap icon size",
    "Resize the minimap button live.", "interface", minimapSize, HasMinimap)
local minimapTransparency = Widgets.SliderRow(accessCard, "Minimap transparency",
    "Fade the minimap icon when you are not hovering over it.",
    0, Settings.MAX_MINIMAP_TRANSPARENCY, 0.05,
    function(value) Settings.Set("minimapTransparency", value) end,
    function()
        Settings.Reset("minimapTransparency")
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end, nil, true)
MarkPosition(minimapTransparency, accessCard, -200)
RegisterOption("minimapTransparency", "Minimap transparency",
    "Set idle opacity of the minimap icon.", "interface", minimapTransparency, HasMinimap)

local widgetSize = Widgets.SliderRow(accessCard, "Floating icon size",
    "Size of the movable floating icon (24 to 128 pixels).",
    Settings.MIN_WIDGET_SIZE, Settings.MAX_WIDGET_SIZE, Settings.WIDGET_SIZE_STEP,
    function(value) Settings.Set("widgetSize", value) end,
    function()
        Settings.Reset("widgetSize")
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end,
    function(value) return math.floor(value + 0.5) .. " px" end, true)
widgetSize:SetPoint("TOPLEFT", accessCard, "TOPLEFT", 20, -131)
widgetSize:SetPoint("TOPRIGHT", accessCard, "TOPRIGHT", -20, -131)
MarkPosition(widgetSize, accessCard, -131)
RegisterOption("widgetSize", "Floating icon size",
    "Resize the floating access widget; hover to show a live widget preview",
    "interface", widgetSize, HasWidget)

local hudScale=Widgets.SliderRow(hudCard,"Widget scale",
    "Resize the duel companion, from 80% to 120%.",
    .8,1.2,.05,function(v) Settings.Set("duelHUDScale",v) end,
    function() Settings.Reset("duelHUDScale") end,
    function(v) return math.floor(v*100+.5).."%" end,true)
MarkPosition(hudScale,hudCard,-178)
RegisterOption("duelHUDScale","Duel Widget scale","Size of the duel companion","widget",hudScale)
local hudOpacity=Widgets.SliderRow(hudCard,"Widget opacity",
    "Set idle opacity (30–100%). Hovering or dueling restores full visibility.",
    .3,1,.05,function(v) Settings.Set("duelHUDOpacity",v) end,
    function() Settings.Reset("duelHUDOpacity") end,nil,true)
MarkPosition(hudOpacity,hudCard,-210)
RegisterOption("duelHUDOpacity","Duel Widget opacity","Set the idle transparency of the duel companion","widget",hudOpacity)
local resetHUD=Style.Action(hudCard,"Reset widget position","footer")
resetHUD:SetHeight(30)
MarkPosition(resetHUD,hudCard,-248)
resetHUD:SetScript("OnClick",function()
    Settings.ResetDuelHUDPosition()
    if ns.Feedback then ns.Feedback.ConfirmAction(resetHUD,"Position restored") end
end)
RegisterOption("resetDuelHUDPosition","Reset Duel Widget position","Restore the duel companion's position","widget",resetHUD)
local sessionPreviewButton=Style.Action(hudCard,"Preview session statistics","footer")
sessionPreviewButton:SetHeight(30)
MarkPosition(sessionPreviewButton,hudCard,-280)
sessionPreviewButton:SetScript("OnClick",function()
    local ok,why=ns.DuelHUD.ToggleSessionPreview()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,sessionPreviewButton) end
end)
RegisterOption("previewSessionStats","Preview session statistics","Show simulated session numbers without recording a duel","widget",sessionPreviewButton)
local resetSession=Style.Action(hudCard,"Reset session statistics","footer")
resetSession:SetHeight(30)
MarkPosition(resetSession,hudCard,-312)
resetSession:SetScript("OnClick",function()
    local ok,why=ns.DuelHUD.ResetSession()
    if ok and ns.Feedback then ns.Feedback.ConfirmAction(resetSession,"Session reset")
    elseif ns.Feedback then ns.Feedback.Toast(why,resetSession) end
end)
ns.Tooltips.Bind(resetSession,{title="Reset session statistics",detail="Start a new session without deleting match history.",disabled="Duel recording not enabled yet."})
RegisterOption("resetSessionStats","Reset session statistics","Start a new session without deleting history","widget",resetSession,function() return ns.CompetitiveStorage.LocalRecordingEnabled() end)
local widgetTransparency = Widgets.SliderRow(accessCard, "Floating icon transparency",
    "Fade the floating widget when you are not hovering over it.",
    0, Settings.MAX_WIDGET_TRANSPARENCY, 0.05,
    function(value) Settings.Set("widgetTransparency", value) end,
    function()
        Settings.Reset("widgetTransparency")
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end, nil, true)
widgetTransparency:SetPoint("TOPLEFT", accessCard, "TOPLEFT", 20, -200)
widgetTransparency:SetPoint("TOPRIGHT", accessCard, "TOPRIGHT", -20, -200)
MarkPosition(widgetTransparency, accessCard, -200)
RegisterOption("widgetTransparency", "Floating icon transparency",
    "Set idle opacity of the floating access icon", "interface", widgetTransparency, HasWidget)
-- Miniatures are anchored to our own window, without changing any setting
-- or intercepting the live slider. Both rows can show the same preview.
if ns.Feedback then
    ns.Feedback.BindWidgetPreview(widgetSize)
    ns.Feedback.BindWidgetPreview(widgetTransparency)
    ns.Feedback.NewBadge(widgetSize, "widget-preview-v1", true)
end

local compartmentToggle = AddToggle(gameAccessCard, "interface",
    "showInCompartment", "Show in AddOn Compartment",
    "Include Duels in Blizzard's AddOn Compartment list (requires /reload).",
    -119, false)
-- Not every WoW client provides the compartment. Hide the action in that
-- case, and explain its unavailable state through the existing row tooltip.
rows[#rows].needsCompartment = true

local resetAccess = Style.Action(accessCard, "Reset icon positions")
resetAccess:SetSize(200, 34)
resetAccess:SetPoint("BOTTOMRIGHT", accessCard, "BOTTOMRIGHT", -22, 16)
resetAccess:SetScript("OnClick", function()
    Settings.ResetAccessPositions()
    if ns.Feedback then
        ns.Feedback.ConfirmAction(resetAccess, "Positions restored")
    end
end)
ns.Tooltips.Bind(resetAccess, {
    title = "Reset icon positions",
    detail = "Restore the minimap button angle and the floating widget's position."
})
RegisterOption("resetIconPositions", "Reset icon positions",
    "Return the minimap and floating widget to their default locations",
    "interface", resetAccess)
MarkPosition(resetAccess, accessCard, -332)
-- Layout-only state is retained by the existing page callbacks.
do
-- One responsive card-layout owner. Keep all controls inside their original
-- section card; change the number of CARDS per row, never the settings order
-- inside a card. At compact widths stack complete cards. At wider widths,
-- two Interface cards fit side by side; Appearance's lone card stays full width.
-- other UI addons's section-height measurement informed this approach; no source
-- copied, and all Settings/Search/scroll/tooltip owners remain unchanged.
local CARD_BREAKPOINT = 720
local CARD_GAP, SECTION_GAP, ROW_GAP = 14, 8, 1
local BANNER_HEIGHT = 72
local ROW_TOP = 90

local function LayoutPage(page, groups, width)
    width = math.max(1, width or page:GetWidth())
    if width <= 1 then return end
    local largeText = (Settings.Get("fontScale") or 1) > 1.20
    -- Each half-card must still be wide enough for a label AND its control.
    -- A page with only one card (Appearance) always uses the full width.
    local twoCards = #groups > 1 and
        width >= (largeText and 1080 or CARD_BREAKPOINT)
    local columns = twoCards and 2 or 1
    local fullWidth = math.max(1, width - 18)
    local cardWidth = columns == 2 and
        math.floor((fullWidth - CARD_GAP) / 2) or fullWidth
    local usable = math.max(1, cardWidth - 40)
    local sectionY, tallest = 0, 0
    local isAppearance = page == appearance
    -- Native, artwork-extracted banners follow the same compact/stacked grid.
    local rowGap = largeText and 4 or (isAppearance and 4 or ROW_GAP)

    for index, group in ipairs(groups) do
        local column = (index - 1) % columns
        if index > 1 and column == 0 then
            sectionY = sectionY + tallest + SECTION_GAP
            tallest = 0
        end
        local card = group.card
        local cardX = column * (cardWidth + CARD_GAP)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", page, "TOPLEFT", cardX, -sectionY)
        card:SetWidth(cardWidth)
        -- At 125-150% text, trade density for fully readable rows.
        if card.optionsBand then
            card.optionsBand:SetHeight(BANNER_HEIGHT)
        end

        local y = largeText and 104 or ROW_TOP
        for _, entry in ipairs(group.entries) do
            local widget = entry.widget
            local visible = not entry.visible or entry.visible()
            widget:SetShown(visible)
            if visible then
            widget:ClearAllPoints()
            widget:SetPoint("TOPLEFT", card, "TOPLEFT", 20, -y)
            widget:SetWidth(usable)
            -- Appearance's font-status explanation grows with font size.
            if widget == availability then
                entry.height = math.max(26,
                    math.ceil(widget:GetStringHeight() or 18) + 8)
            end
            -- Keep one setting per line in each intact card. Large fonts
            -- fall back to the original descriptive row layout.
            if widget.LayoutForWidth then
                widget:LayoutForWidth(usable, not largeText)
            elseif entry.height then
                widget:SetHeight(entry.height)
            end
            if isAppearance and not largeText then
                widget:SetHeight(widget:GetHeight() + 6)
            end
            if widget.optionsScroll then
                -- Search follows the card into its new grid row on resize.
                widget.optionsY = sectionY + y
            end
            y = y + widget:GetHeight() + rowGap
            end
        end
        if group.footer then y = group.footer(card, sectionY, y, usable) end
        local cardHeight = y + (isAppearance and 10 or 6)
        card:SetHeight(cardHeight)
        tallest = math.max(tallest, cardHeight)
    end

    local contentHeight = sectionY + tallest + 6
    -- Avoid a full-height phantom scrollbar from fractional UI scaling.
    local viewHeight = page.scrollOwner:GetHeight()
    page:SetHeight(contentHeight > viewHeight + 1 and contentHeight or
        math.max(1, viewHeight - 0.5))
    if page.scrollOwner.UpdateScrollChildRect then
        page.scrollOwner:UpdateScrollChildRect()
    end
    -- A wide layout can become shorter than the previous narrow scroll
    -- extent; reset only out-of-bounds scroll, not the chosen page.
    local maxScroll = math.max(0,
        page:GetHeight() - page.scrollOwner:GetHeight())
    if page.scrollOwner:GetVerticalScroll() > maxScroll then
        page.scrollOwner:SetVerticalScroll(maxScroll)
    end
    page.scrollBar:Refresh()
end

local appearanceGroups = {
    { card = appearanceCard, entries = {
        { widget = matchFontRow },
        { widget = availability, height = 26 },
        { widget = profileModelRow }, { widget = profileBackdropRow },
        { widget = shareProfileRow },
    }},
}
local handbookButton=Style.Action(behaviorCard,"Open Tutorial","footer")
handbookButton:SetHeight(30)
handbookButton:SetScript("OnClick",function()
    local ok,why=ns.Handbook.Open()
    if not ok and ns.Feedback then ns.Feedback.Toast(why,handbookButton) end
end)
RegisterOption("openHandbook","Open Tutorial","Read the Duelist's Handbook.","interface",handbookButton)
local interfaceGroups = {
    { card = behaviorCard, entries = {
        { widget = autoPeekRow }, { widget = reduceMotionRow }, { widget = handbookButton, height=30 },
    }},
    { card = gameAccessCard, entries = {
        { widget = gameMenuRow }, { widget = compartmentToggle },
    }},
    { card = accessCard, entries = {
        { widget = iconMode },
        { widget = minimapSize, visible = HasMinimap },
        { widget = minimapTransparency, visible = HasMinimap },
        { widget = widgetSize, visible = HasWidget },
        { widget = widgetTransparency, visible = HasWidget },
    }, footer = function(card, sectionY, y, usable)
        local buttonY = y + 4
        resetAccess:ClearAllPoints()
        resetAccess:SetPoint("TOPRIGHT", card, "TOPRIGHT", -20, -buttonY)
        resetAccess.optionsY = sectionY + buttonY
        resetAccess:SetWidth(math.min(190, usable))
        return buttonY + resetAccess:GetHeight()
    end },
    { card = typographyCard, entries = {
        { widget = fontChoice }, { widget = fontScale },
        { widget = fontOutline },
    }},
    { card = notificationsCard, entries = {
        { widget = tooltipsRow }, { widget = reminderRow },
    }},
}
local widgetGroups = {
    { card = hudCard, entries = {
        { widget = hudEnabledRow }, { widget = hudLockRow }, { widget = hudAdaptiveRow },
        { widget = hudScale }, { widget = hudOpacity }, { widget = resetHUD, height=30 },
        { widget = hudStatsRow }, { widget = sessionPreviewButton, height=30 }, { widget = resetSession, height=30 },
        { widget = rematchRow }, { widget = showdownConsentRow }, { widget = showdownCountdownRow }, { widget = showdownPreviewButton, height=30 },
        { widget = instanceRows[1] }, { widget = instanceRows[2] },
        { widget = instanceRows[3] }, { widget = instanceRows[4] }, { widget = instanceRows[5] }, { widget = instanceRows[6] },
        { widget = editTournamentHUD, height=30 },
    }},
    { card = preparationCard, entries = preparationEntries },
    { card = boundaryCard, entries = {
        {widget=boundaryRows[1]}, {widget=boundaryRows[6]}, {widget=boundaryRows[2]},
        {widget=boundaryChoiceRows[4][1]}, {widget=boundaryPreview,height=30},
        {widget=boundaryChoiceRows[1][1]}, {widget=boundaryChoiceRows[2][1]}, {widget=boundaryChoiceRows[3][1]},
        {widget=boundaryRows[7]}, {widget=boundaryRows[8]}, {widget=boundaryRows[9]}, {widget=boundaryRows[10]},
        {widget=boundarySliders[1][1]}, {widget=boundarySliders[4][1]}, {widget=boundarySliders[5][1]}, {widget=boundarySliders[6][1]},
        {widget=resetBoundaryPosition,height=30},
        {widget=boundaryChoiceRows[5][1]}, {widget=boundaryChoiceRows[6][1]}, {widget=boundaryChoiceRows[7][1]}, {widget=boundaryChoiceRows[8][1]},
        {widget=boundaryRows[3]}, {widget=boundarySliders[2][1]}, {widget=boundarySliders[7][1]},
        {widget=boundaryRows[4]}, {widget=boundarySliders[3][1]},
        {widget=boundaryRows[5]}, {widget=boundarySoundChoice}, {widget=boundarySoundPreview,height=30},
    }},
    { card = hudNotificationsCard, entries = {
        { widget = notifyRow }, { widget = notifySoundRow }, { widget = notifyPreview, height=30 },
        { widget = promotionPreview, height=30 }, { widget = achievementPreview, height=30 }, { widget = warningPreview, height=30 },
        { widget = recordNotify }, { widget = recordSound }, { widget = recordPreview, height=30 },
    }},
}
if consentRow then interfaceGroups[1].entries[#interfaceGroups[1].entries+1]={widget=consentRow} end
if warConsentRow then interfaceGroups[1].entries[#interfaceGroups[1].entries+1]={widget=warConsentRow} end
function appearance:Relayout(width) LayoutPage(self, appearanceGroups, width) end
function interface:Relayout(width) LayoutPage(self, interfaceGroups, width) end
function widgetPage:Relayout(width) LayoutPage(self, widgetGroups, width) end
local combatGroups={{card=countdownCard,entries={{widget=countdownRow},{widget=introLighting},{widget=countdownChoice},{widget=countdownFont},{widget=countdownSounds},{widget=soundPack},{widget=audioChannel},{widget=fightSounds},{widget=fightPack},{widget=fightChannel},{widget=countdownPreview,height=30},{widget=rankedPreview,height=30},{widget=editLayout,height=30}}},
    {card=resultCard,entries={{widget=resultVisual},{widget=resultVignette},{widget=victoryAudio.enabled},{widget=victoryAudio.pack},{widget=victoryAudio.channel},{widget=defeatAudio.enabled},{widget=defeatAudio.pack},{widget=defeatAudio.channel},{widget=victoryPreview,height=30},{widget=defeatPreview,height=30}}}}
function combatVisuals:Relayout(width) LayoutPage(self,combatGroups,width) end
appearance:Relayout(appearance:GetWidth())
interface:Relayout(interface:GetWidth())
widgetPage:Relayout(widgetPage:GetWidth())
    combatVisuals:Relayout(combatVisuals:GetWidth())
end -- Options layout scope

-- During a live slider drag repaint only its reset/modified indicator.
-- A full Refresh would programmatically reassign the active thumb.
function Options.RefreshAccessModified()
    minimapSize:SetModified(Settings.IsModified("minimapSize"))
    minimapTransparency:SetModified(Settings.IsModified("minimapTransparency"))
    widgetSize:SetModified(Settings.IsModified("widgetSize"))
    widgetTransparency:SetModified(Settings.IsModified("widgetTransparency"))
    -- The widget sliders already update live. Repaint only the noninteractive
    -- miniature; never replace an in-progress thumb/slider value.
    if ns.Feedback then ns.Feedback.RefreshWidgetPreview() end
end

function Options.RefreshHUDModified()
    for _,entry in ipairs({{hudScale,"duelHUDScale"},{hudOpacity,"duelHUDOpacity"}}) do
        local row,key=entry[1],entry[2]
        if not row:IsDragging() then row:SetValue(Settings.Get(key)) end
        row:SetModified(Settings.IsModified(key))
    end
    if Options.PreviewDock then Options.PreviewDock.Refresh() end
end

function Options.RefreshBoundaryModified()
    for _,entry in ipairs(boundarySliders) do
        local row,key=entry[1],entry[2]
        if not row:IsDragging() then row:SetValue(Settings.Get(key)) end
        row:SetModified(Settings.IsModified(key));row:RefreshColors()
    end
end

function Options.Refresh()
    Options.RefreshBoundaryModified()
    local ready = Theme.IsAvailable()
    local compartmentAvailable = AddonCompartmentFrame and
        type(AddonCompartmentFrame.RegisterAddon) == "function"
    if not ready then
        availability:SetText("Duel Hall colors are fixed. Font matching requires EllesmereUI.")
    elseif Settings.Get("matchFont") then
        availability:SetText("Using EllesmereUI's font. Duel Hall colors and artwork stay unchanged.")
    else
        availability:SetText("Duel Hall colors are fixed. Enable font matching to use EllesmereUI's font.")
    end
    availability:SetTextColor(unpack(C.muted))
    for _, entry in ipairs(rows) do
        local widget = entry.widget
        widget:RefreshColors()
        local canUse = (not entry.needsEllesmere or ready) and
            (not entry.needsCompartment or compartmentAvailable)
        widget:SetAvailable(canUse,
            entry.needsEllesmere and unavailable or
            (entry.needsCompartment and not compartmentAvailable and
                "The AddOn Compartment is unavailable on this WoW client." or nil))
        widget:SetChecked(Settings.Get(entry.key))
        widget:SetModified(Settings.IsModified(entry.key))
    end
    showdownConsentRow:SetAvailable(ns.ShowdownSession and ns.ShowdownSession.IsTestBuild(),"Private Showdown testing is not enabled in this build.")
    for _,row in ipairs({instanceRows[2],instanceRows[3],instanceRows[4],instanceRows[5],instanceRows[6]}) do
        row:SetAvailable(Settings.Get("duelHUDHideInstances"),"Enable automatic instance hiding first.")
    end
    for _,entry in ipairs(preparationRows) do
        if entry.key~="prepEnabled" then entry.row:SetAvailable(Settings.Get("prepEnabled"),"Enable preparation checks first.") end
    end
    local boundaryOn=Settings.Get("boundaryEnabled")
    for i=2,#boundaryRows do boundaryRows[i]:SetAvailable(boundaryOn,"Enable the boundary assistant first.") end
    boundaryRows[2]:SetAvailable(boundaryOn and Settings.Get("boundaryShowCompass"),"Enable the compass first.")
    for _,entry in ipairs(boundaryChoiceRows) do
        local row,key,choices=entry[1],entry[2],entry[3]
        row:SetChoices(choices,Settings.Get(key))
        row:SetAvailable(boundaryOn,"Enable the boundary assistant first.")
        row:SetModified(Settings.IsModified(key));row.resetIcon:SetVertexColor(unpack(C.gold))
    end
    RefreshBoundarySound()
    boundarySoundChoice:SetAvailable(boundaryOn and Settings.Get("boundarySound"),"Enable boundary warning sound first.")
    boundarySoundChoice:SetModified(Settings.IsModified("boundarySoundPack"))
    boundarySoundChoice.resetIcon:SetVertexColor(unpack(C.gold))
    recordNotify:SetAvailable(Settings.Get("notificationEnabled"),"Enable notifications first.")
    RefreshRecordSound()
    recordSound:SetAvailable(Settings.Get("notificationEnabled") and Settings.Get("notificationSounds") and Settings.Get("personalRecordNotifications"),"Enable notifications, sounds and personal records first.")
    recordSound:SetModified(Settings.IsModified("personalRecordNotificationSound"))
    recordSound.resetIcon:SetVertexColor(unpack(C.gold))
    countdownChoice:SetChoices(Settings.GetCountdownStyles(),Settings.Get("duelCountdownStyle"))
    countdownChoice:SetAvailable(true)
    countdownChoice:SetModified(Settings.IsModified("duelCountdownStyle"))
    countdownChoice.resetIcon:SetVertexColor(unpack(C.gold))
    countdownFont:SetChoices(Fonts.GetChoices(Settings.Get("duelCountdownFont"),true),Settings.Get("duelCountdownFont"))
    countdownFont:SetAvailable(true)
    countdownFont:SetModified(Settings.IsModified("duelCountdownFont"))
    countdownFont.resetIcon:SetVertexColor(unpack(C.gold))
    local resultOn=Settings.Get("duelResultVisual")
    resultVignette:SetAvailable(resultOn,"Enable the duel result first.")
    for _,audio in ipairs({victoryAudio,defeatAudio}) do
        audio.enabled:SetAvailable(resultOn,"Enable the duel result first.")
        local on=resultOn and Settings.Get(audio.prefix.."Sounds")
        audio.refresh()
        audio.pack:SetAvailable(on,"Enable the duel result and its sound first.")
        audio.pack:SetModified(Settings.IsModified(audio.packKey))
        audio.pack.resetIcon:SetVertexColor(unpack(C.gold))
        audio.channel:SetChoices(Settings.GetCountdownChannels(),Settings.Get(audio.channelKey))
        audio.channel:SetAvailable(on,"Enable the duel result and its sound first.")
        audio.channel:SetModified(Settings.IsModified(audio.channelKey))
        audio.channel.resetIcon:SetVertexColor(unpack(C.gold))
    end
    local visualOn=Settings.Get("duelCountdownVisual")
    introLighting:SetAvailable(visualOn and not Settings.Get("reduceMotion"),"Enable the countdown and turn off Reduce Motion first.")
    local soundOn=visualOn and Settings.Get("duelCountdownSounds")
    countdownSounds:SetAvailable(visualOn,"Enable the duel countdown first.")
    soundPack:SetChoices(ns.CountdownAudio.GetChoices(Settings.Get("duelCountdownSoundPack")),Settings.Get("duelCountdownSoundPack"))
    soundPack:SetAvailable(soundOn,"Enable the duel countdown and countdown sounds first.")
    soundPack:SetModified(Settings.IsModified("duelCountdownSoundPack"))
    soundPack.resetIcon:SetVertexColor(unpack(C.gold))
    audioChannel:SetChoices(Settings.GetCountdownChannels(),Settings.Get("duelCountdownAudioChannel"))
    audioChannel:SetAvailable(soundOn,"Enable the duel countdown and countdown sounds first.")
    audioChannel:SetModified(Settings.IsModified("duelCountdownAudioChannel"))
    audioChannel.resetIcon:SetVertexColor(unpack(C.gold))
    local fightOn=visualOn and Settings.Get("duelFightSounds")
    fightSounds:SetAvailable(visualOn,"Enable the duel countdown first.")
    fightPack:SetChoices(ns.CountdownAudio.GetFightChoices(Settings.Get("duelFightSoundPack")),Settings.Get("duelFightSoundPack"))
    fightPack:SetAvailable(fightOn,"Enable the duel countdown and FIGHT! sound first.")
    fightPack:SetModified(Settings.IsModified("duelFightSoundPack"))
    fightPack.resetIcon:SetVertexColor(unpack(C.gold))
    fightChannel:SetChoices(Settings.GetCountdownChannels(),Settings.Get("duelFightAudioChannel"))
    fightChannel:SetAvailable(fightOn,"Enable the duel countdown and FIGHT! sound first.")
    fightChannel:SetModified(Settings.IsModified("duelFightAudioChannel"))
    fightChannel.resetIcon:SetVertexColor(unpack(C.gold))
    local matching = ready and Settings.Get("matchFont")
    fontChoice:SetChoices(Fonts.GetChoices(), Settings.Get("fontChoice"),
        matching and "Managed by EllesmereUI" or nil)
    fontChoice:SetAvailable(not matching,
        "Disable Match EllesmereUI font under Appearance to choose a manual font.")
    fontChoice:SetModified(Settings.IsModified("fontChoice"))
    fontChoice.resetIcon:SetVertexColor(unpack(C.gold))
    fontScale:SetValue(Settings.Get("fontScale"))
    fontScale:SetModified(Settings.IsModified("fontScale"))
    fontScale:RefreshColors()
    fontOutline:SetChoices(outlineChoices, Settings.Get("fontOutline"))
    fontOutline:SetAvailable(true)
    fontOutline:SetModified(Settings.IsModified("fontOutline"))
    fontOutline.resetIcon:SetVertexColor(unpack(C.gold))
    iconMode:SetChoices(accessModes, Settings.Get("iconMode"))
    iconMode:SetAvailable(true)
    iconMode:SetModified(Settings.IsModified("iconMode"))
    minimapSize:SetValue(Settings.Get("minimapSize"))
    minimapSize:SetModified(Settings.IsModified("minimapSize"))
    minimapSize:RefreshColors()
    minimapTransparency:SetValue(Settings.Get("minimapTransparency"))
    minimapTransparency:SetModified(Settings.IsModified("minimapTransparency"))
    minimapTransparency:RefreshColors()
    widgetSize:SetValue(Settings.Get("widgetSize"))
    widgetSize:SetModified(Settings.IsModified("widgetSize"))
    widgetSize:RefreshColors()
    widgetTransparency:SetValue(Settings.Get("widgetTransparency"))
    widgetTransparency:SetModified(Settings.IsModified("widgetTransparency"))
    widgetTransparency:RefreshColors()
    Options.RefreshHUDModified()
    hudScale:RefreshColors();hudOpacity:RefreshColors()
    if ns.Feedback then ns.Feedback.RefreshWidgetPreview() end
    local hasWidget, hasMinimap = HasWidget(), HasMinimap()
    minimapSize:SetAvailable(hasMinimap)
    minimapTransparency:SetAvailable(hasMinimap)
    widgetSize:SetAvailable(hasWidget)
    widgetTransparency:SetAvailable(hasWidget)
    -- Disabled sliders must still explain how to make them available.
    widgetSize.description:SetText(hasWidget and
        "Size of the movable floating icon (24 to 128 pixels)." or
        "Choose Widget or Both in Icon mode to change widget size.")
    widgetTransparency.description:SetText(hasWidget and
        "Fade the floating widget when you are not hovering over it." or
        "Choose Widget or Both in Icon mode to change transparency.")
    resetAccess:SetEnabled(true)
    resetSession:SetEnabled(ns.CompetitiveStorage.LocalRecordingEnabled())
    -- Font scaling can change the one/two-column breakpoint without
    -- changing window dimensions. Keep the adaptive layout in sync.
    for _,page in ipairs({appearance,interface,widgetPage,combatVisuals}) do
        local width=page:GetWidth()
        page:Relayout(width)
        -- LayoutPage already refreshes the scrollbar for usable widths.
        -- Retain the fallback when the frame has not been sized yet.
        if width<=1 then page.scrollBar:Refresh() end
    end
end

-- Navigation only requests positions; this module remains the single owner
-- of both Options scroll frames, and clamps restored offsets after reflow.
local function ScrollPage(key)
    if key == "options" then return appearance end
    if key == "interface" then return interface end
    if key == "widget" then return widgetPage end
    if key == "combatvisuals" then return combatVisuals end
end
function Options.GetPageScroll(pageKey)
    local page = ScrollPage(pageKey)
    return page and page.scrollOwner:GetVerticalScroll() or 0
end
function Options.SetPageScroll(pageKey, offset)
    local page = ScrollPage(pageKey)
    if not page or type(offset) ~= "number" then return end
    local owner = page.scrollOwner
    page:Relayout(page:GetWidth())
    local limit = math.max(0, page:GetHeight() - owner:GetHeight())
    owner:SetVerticalScroll(math.max(0, math.min(limit, offset)))
    page.scrollBar:Refresh()
end


-- Optional settings sample, never a second HUD or a second gameplay preview
-- owner. Keep its references inside this scope to protect Lua 5.1 local limits.
do
    local D={};Options.PreviewDock=D
    local host=Window.content
    local pane=CreateFrame("Frame",nil,host)
    pane:SetWidth(222);pane:Hide()
    Style.Skin(pane,C.nav,{corner=10,edge=C.goldDim,shine=.10,shade=.18,rim=.78})
    local button=Style.Action(host,"Live preview","footer",{tooltip=false})
    button:SetSize(125,24);button:SetPoint("TOPRIGHT",host,"TOPRIGHT",-96,-25);button:Hide()
    ns.Tooltips.Bind(button,function()
        local fits=host:GetWidth()>=720 and host:GetHeight()>=525
        return {title="Live settings preview",detail=fits and "Open a sample beside your settings. Click a highlighted part to find its setting." or "Enlarge the Options window to make room for the preview."}
    end)
    local open=false
    local pageKey,layoutPage
    local entrance={}
    local function Put(f,p,x,y,w,h)
        f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
    end
    local function Text(p,value,size,color,x,y,w,h)
        local f=Style.Text(p,value,size,color);f:SetJustifyH("CENTER");f:SetWordWrap(true)
        Put(f,p,x,y,w,h);return f
    end
    local function Block(p,x,y,w,h)
        local f=CreateFrame("Frame",nil,p);Put(f,p,x,y,w,h)
        Style.Skin(f,C.window,{corner=8,edge=C.goldDim,shine=.10,shade=.12,rim=.65})
        return f
    end
    local function Hotspot(parent,region,key,label)
        local hit=CreateFrame("Button",nil,parent)
        hit:SetAllPoints(region);hit:SetFrameLevel(parent:GetFrameLevel()+5)
        local edge=Style.Skin(hit,{0,0,0,0},{corner=4,edge=C.gold,shine=0,shade=0,rim=.9})
        hit:SetAlpha(0)
        hit:SetScript("OnEnter",function(self) self:SetAlpha(1) end)
        hit:SetScript("OnLeave",function(self) self:SetAlpha(0) end)
        hit:SetScript("OnHide",function(self) self:SetAlpha(0) end)
        hit:SetScript("OnClick",function()
            local reveal=Options.settingTargets[key]
            if reveal then reveal() end
        end)
        ns.Tooltips.Bind(hit,{title=label,detail="Click to find this setting.",anchor="LEFT"})
        return hit
    end
    Text(pane,"LIVE PREVIEW",15,C.gold,8,7,206,23)
    Text(pane,"Sample only · Click a part to edit",11,C.muted,8,32,206,25)
    local widget=CreateFrame("Frame",nil,pane);widget:SetAllPoints(pane);widget:Hide()
    local combat=CreateFrame("Frame",nil,pane);combat:SetAllPoints(pane);combat:Hide()
    local hudBox=Block(widget,9,65,204,168)
    local hud=CreateFrame("Frame",nil,hudBox);hud:SetSize(154,108);hud:SetPoint("CENTER",hudBox,"CENTER",0,10)
    Style.Skin(hud,C.body,{corner=8,edge=C.goldDim,shine=.18,shade=.16,rim=1})
    local hudTitle=Text(hud,"DUEL WIDGET",11,C.gold,5,4,144,18)
    Text(hud,"00:32",21,C.pale,5,23,144,25)
    for i,cl in ipairs({"PRIEST","MAGE"}) do
        local x=9+(i-1)*76
        local icon=hud:CreateTexture(nil,"ARTWORK")
        icon:SetTexture("Interface\\Icons\\ClassIcon_"..cl);icon:SetTexCoord(.07,.93,.07,.93)
        Put(icon,hud,x+16,50,24,24)
        local track=hud:CreateTexture(nil,"BACKGROUND");track:SetColorTexture(.12,.10,.08,1)
        Put(track,hud,x,78,60,8)
        local fill=hud:CreateTexture(nil,"ARTWORK")
        fill:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDHealthFill.png")
        Put(fill,hud,x,78,i==1 and 46 or 26,8)
        Text(hud,i==1 and "76%" or "43%",9,C.text,x,88,60,14)
    end
    local hudScaleInfo=Text(hudBox,"",11,C.text,5,139,92,24)
    local hudOpacityInfo=Text(hudBox,"",11,C.text,107,139,92,24)
    Hotspot(hud,hudTitle,"duelHUDEnabled","Show Duel Widget")
    Hotspot(hudBox,hudScaleInfo,"duelHUDScale","Widget scale")
    Hotspot(hudBox,hudOpacityInfo,"duelHUDOpacity","Widget opacity")
    local noticeBox=Block(widget,9,241,204,105)
    local noticeArt=noticeBox:CreateTexture(nil,"BACKGROUND")
    noticeArt:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\NotificationArt.png")
    noticeArt:SetTexCoord(8/1024,800/1024,8/512,364/512);Put(noticeArt,noticeBox,6,6,192,87)
    local noticeIcon=noticeBox:CreateTexture(nil,"ARTWORK")
    noticeIcon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png");Put(noticeIcon,noticeBox,20,28,31,31)
    Text(noticeBox,"Notification",13,C.pale,58,18,135,24)
    local noticeBody=Text(noticeBox,"",11,C.text,58,45,135,40)
    Hotspot(noticeBox,noticeArt,"notificationEnabled","Show notifications")
    local countdownBox=Block(combat,9,65,204,144)
    local effect=countdownBox:CreateTexture(nil,"ARTWORK")
    effect:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelCountdownEffects.tga")
    effect:SetTexCoord(0,.5,0,1);effect:SetVertexColor(1,.69,.27,.68);effect:SetBlendMode("ADD")
    Put(effect,countdownBox,38,5,128,100)
    local glyph=countdownBox:CreateFontString(nil,"OVERLAY")
    glyph:SetJustifyH("CENTER");glyph:SetTextColor(1,.81,.45);Put(glyph,countdownBox,5,6,194,92)
    local styleLabel=Text(countdownBox,"",12,C.pale,5,100,194,20)
    local countdownState=Text(countdownBox,"",10,C.muted,5,120,194,20)
    Hotspot(countdownBox,glyph,"duelCountdownFont","Countdown font")
    Hotspot(countdownBox,styleLabel,"duelCountdownStyle","Animation style")
    Hotspot(countdownBox,countdownState,"duelCountdownVisual","Show duel countdown")
    local resultBox=Block(combat,9,217,204,129)
    local resultArt=resultBox:CreateTexture(nil,"ARTWORK")
    resultArt:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelResultBanner.tga");Put(resultArt,resultBox,4,7,196,57)
    local resultEdge=resultBox:CreateTexture(nil,"BACKGROUND")
    resultEdge:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelResultVignette.tga")
    resultEdge:SetVertexColor(.95,.58,.14,.55);resultEdge:SetAllPoints(resultBox)
    local resultText=Text(resultBox,"VICTORY",20,C.gold,6,20,192,26)
    local resultState=Text(resultBox,"",11,C.text,4,66,196,24)
    local edgeState=Text(resultBox,"",11,C.muted,4,94,196,23)
    Hotspot(resultBox,resultText,"duelResultVisual","Show duel result")
    Hotspot(resultBox,resultState,"duelResultVisual","Show duel result")
    Hotspot(resultBox,edgeState,"duelResultVignette","Screen-edge glow")
    function D.Refresh()
        if not pane:IsVisible() then return end
        if pageKey=="widget" then
            local scale,opacity=Settings.Get("duelHUDScale"),Settings.Get("duelHUDOpacity")
            hud:SetScale(scale*.9);hud:SetAlpha(Settings.Get("duelHUDEnabled") and opacity or .22)
            hudScaleInfo:SetText(string.format("Scale %d%%",math.floor(scale*100+.5)))
            hudOpacityInfo:SetText(string.format("Opacity %d%%",math.floor(opacity*100+.5)))
            local enabled=Settings.Get("notificationEnabled")
            noticeArt:SetAlpha(enabled and 1 or .25);noticeIcon:SetAlpha(enabled and 1 or .25)
            noticeBody:SetText(enabled and "Example notification" or "Notifications off")
        elseif pageKey=="combatvisuals" then
            local font=Fonts.Resolve(Settings.Get("duelCountdownFont")) or "Fonts\\MORPHEUS.TTF"
            local ok,applied=pcall(glyph.SetFont,glyph,font,60,"OUTLINE")
            if not ok or not applied then glyph:SetFont("Fonts\\FRIZQT__.TTF",60,"OUTLINE") end
            glyph:SetText("3")
            local style=Settings.Get("duelCountdownStyle")
            for _,choice in ipairs(Settings.GetCountdownStyles()) do if choice.key==style then style=choice.label;break end end
            styleLabel:SetText(style)
            local on=Settings.Get("duelCountdownVisual")
            glyph:SetAlpha(on and 1 or .25);effect:SetAlpha(on and .8 or .15)
            countdownState:SetText(on and "Countdown enabled" or "Countdown off")
            local resultOn=Settings.Get("duelResultVisual")
            resultArt:SetAlpha(resultOn and 1 or .20);resultText:SetAlpha(resultOn and 1 or .25)
            resultState:SetText(resultOn and "Result enabled" or "Result off")
            local edgeOn=Settings.Get("duelResultVignette")
            resultEdge:SetShown(resultOn and edgeOn)
            edgeState:SetText(edgeOn and "Screen-edge glow on" or "Screen-edge glow off")
        end
    end
    local function Restore()
        if not layoutPage then return end
        local sf=layoutPage.scrollOwner
        sf:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",-26,17)
        layoutPage=nil
    end
    local function Anchor(offset)
        pane:ClearAllPoints()
        pane:SetPoint("TOPRIGHT",host,"TOPRIGHT",-26+offset,-153)
        pane:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",-26+offset,17)
    end
    local function Layout(animate)
        local supported=pageKey=="widget" or pageKey=="combatvisuals"
        local fits=host:GetWidth()>=720 and host:GetHeight()>=525
        button:SetShown(supported);button:SetEnabled(fits)
        local visible=supported and fits and open
        local target=visible and ScrollPage(pageKey) or nil
        local changed=layoutPage~=target
        if changed then Restore() end
        if target and changed then
            target.scrollOwner:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",-260,17)
            layoutPage=target
        end
        button.label:SetText(visible and "Hide preview" or "Live preview")
        widget:SetShown(visible and pageKey=="widget");combat:SetShown(visible and pageKey=="combatvisuals")
        if not visible then Motion.Stop(entrance);pane:Hide();return end
        local wasShown=pane:IsShown()
        pane:Show();D.Refresh()
        if animate and not wasShown and not Settings.Get("reduceMotion") then
            Anchor(8);pane:SetAlpha(0)
            Motion.Value(entrance,0,1,.18,function(_,v)
                if Settings.Get("reduceMotion") then Motion.Stop(entrance);v=1 end
                Anchor(8*(1-v));pane:SetAlpha(v)
            end)
        elseif not wasShown or changed then
            Motion.Stop(entrance);Anchor(0);pane:SetAlpha(1)
        end
    end
    button:SetScript("OnClick",function() open=not open;Layout(true) end)
    function D.ShowPage(key)
        pageKey=key;Layout(false)
    end
    host:HookScript("OnSizeChanged",function()Layout(false)end)
    pane:HookScript("OnShow",D.Refresh)
    Window.frame:HookScript("OnHide",function()Motion.Stop(entrance);Anchor(0);pane:SetAlpha(1)end)
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Options / Live Preview",pane) end
end

function Options.Show(pageKey)
    Widgets.CloseChoices()
    appearance.scrollOwner:SetShown(pageKey == "options")
    interface.scrollOwner:SetShown(pageKey == "interface")
    widgetPage.scrollOwner:SetShown(pageKey == "widget")
    combatVisuals.scrollOwner:SetShown(pageKey == "combatvisuals")
    local page=ScrollPage(pageKey)
    if Options.PreviewDock then Options.PreviewDock.ShowPage(pageKey) end
    if page then Options.Refresh() end
end

Window.frame:HookScript("OnHide", Widgets.CloseChoices)
Theme.Refresh()
