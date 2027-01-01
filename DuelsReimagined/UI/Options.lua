local _, ns = ...
local Style, Widgets, Motion = ns.Style, ns.Widgets, ns.Motion
local C, Settings = Style.color, ns.Settings
local Theme, Window, Fonts = ns.Theme, ns.Window, ns.Fonts
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) else region:SetText(source) end
    return region
end
local function ChoiceLabels(choices)
    return Widgets.LocalizedChoices and Widgets.LocalizedChoices(choices) or choices
end

local Options = {}
ns.Options = Options

-- One scroll owner for the entire Options page; rows retain their native controls.
local function Page(contentHeight)
    local scroll = CreateFrame("ScrollFrame", nil, Window.content)
    -- Leave a comfortable gap below the page subtitle, even with a short card.
    scroll:SetPoint("TOPLEFT", Window.content, "TOPLEFT", 18, -76)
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
        end,{command=true})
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

-- Compact full-width sections use existing copper plate art, with live
-- labels and native controls. No flattened settings image.
local function Card(page, y, height)
    local card=CreateFrame("Frame",nil,page)
    card:SetPoint("TOPLEFT",page,"TOPLEFT",0,-y)
    card:SetPoint("TOPRIGHT",page,"TOPRIGHT",-18,-y)
    card:SetHeight(height)
    card.optionsPlate=Style.Plate(card,"studioCard",{corner=10})
    local band=CreateFrame("Button",nil,card)
    band:SetPoint("TOPLEFT",card,"TOPLEFT",1,-1)
    band:SetPoint("TOPRIGHT",card,"TOPRIGHT",-1,-1)
    band:SetHeight(34)
    band:EnableMouse(false)
    -- The card alone owns its outside rim. The header has a borderless
    -- inset face and one bottom divider, never another nine-slice outline.
    local face=card:CreateTexture(nil,"BORDER",nil,5)
    face:SetPoint("TOPLEFT",card,"TOPLEFT",4,-4)
    face:SetPoint("BOTTOMRIGHT",band,"BOTTOMRIGHT",-3,1)
    face:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\StudioPlates.png")
    face:SetTexCoord(.56,.69,.03125,.10)
    local seam=band:CreateTexture(nil,"ARTWORK")
    seam:SetColorTexture(.79,.55,.26,.82)
    seam:SetPoint("BOTTOMLEFT",band,"BOTTOMLEFT",3,0)
    seam:SetPoint("BOTTOMRIGHT",band,"BOTTOMRIGHT",-3,0)
    seam:SetHeight(Style.Pixel(band,1))
    card.optionsBand=band
    card.optionsFace=face
    card.optionsSeam=seam
    card.scrollOwner,card.scrollTop=page.scrollOwner,y
    return card
end

local appearance=Page(150)
local previewPanel
local installStudio
local activePage
-- Options and Studio share the same preference widgets, not a split window.
local function LayoutPreview()
    if not previewPanel then return end
    local width,height=Window.content:GetWidth(),Window.content:GetHeight()
    if width<=1 or height<=1 then return end
    local studio=activePage=="studio"
    appearance.scrollOwner:SetShown(activePage=="options")
    if studio then
        previewPanel:ClearAllPoints()
        previewPanel:SetPoint("TOPLEFT",Window.content,"TOPLEFT",18,-12)
        previewPanel:SetPoint("BOTTOMRIGHT",Window.content,"BOTTOMRIGHT",-18,17)
        previewPanel:Show();previewPanel.Layout()
    else previewPanel:Hide() end
end
local function OpenPreview(kind,state)
    if activePage~="studio" then
        if not ns.Navigation or not ns.Navigation.SelectKey("studio","studio") then return end
    end
    if previewPanel then previewPanel.Select(kind,state) end
end
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Options",appearance.scrollOwner) end
-- Each named category has exactly one visible card. Keep existing row
-- construction owners compatible; shared audio rows are reparented once.
local typographyCard=Card(appearance,0,130)
local behaviorCard=Card(appearance,0,130)
local accessCard=Card(appearance,0,220)
local gameAccessCard=accessCard
local hudCard=Card(appearance,0,250)
local preparationCard=Card(appearance,0,90)
local boundaryCard=Card(appearance,0,400)
local countdownCard=Card(appearance,0,200)
local combatVisuals={rankedCard=countdownCard}
local hudNotificationsCard=Card(appearance,0,150)
local notificationsCard=Card(appearance,0,300)
local appearanceCard=Card(appearance,0,110)
local availability
if ns.Client.IsRetail() then appearance.warGamesCard=Card(appearance,0,130) end
do
    -- One original 128x128 alpha atlas, ten distinct 32px cells.
    -- All glyphs share the same stroke width, optical size and gold tint.
    local iconAtlas="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelOptionsIcons.tga"
    local iconSlots={appearance=0,window=1,access=2,duel=3,preparation=4,
        boundary=5,combat=6,notifications=7,sounds=8,integrations=9}
    local function Section(card,title,icon,help)
        local header=card.optionsBand
        local slot=assert(iconSlots[icon],"Unknown Options category glyph")
        local mark=Style.TintedImage(header,iconAtlas,C.gold,"ARTWORK")
        local x,y=slot%4,math.floor(slot/4)
        mark:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
        mark:SetSize(28,28)
        card.optionsIcon=mark
        mark:SetPoint("LEFT",header,"LEFT",12,0)
        ns.Chrome.Sharp(mark)
        local name=BindText(Style.Text(header,title,20,C.pale),title)
        name:SetPoint("LEFT",header,"LEFT",61,0)
        name:SetPoint("RIGHT",header,"RIGHT",-15,0)
        name:SetJustifyH("LEFT");name:SetWordWrap(false)
        card.optionsTitle=name
        card.optionsHelp=help
        card.optionsCategory=title
        header:EnableMouse(true)
        ns.Tooltips.Bind(header,function()return {title=Tr(title),detail=Tr(help)}end)
    end
    Section(typographyCard,"Appearance","appearance","Choose the interface font and text styling.")
    Section(behaviorCard,"Window Behavior","window","Control movement, motion and tooltips.")
    Section(accessCard,"Addon Access","access","Choose where to open Duels Reimagined.")
    Section(hudCard,"Duel Widget","duel","Customize your duel companion.")
    Section(preparationCard,"Duel Preparation","preparation","Automatic readiness checks.")
    Section(boundaryCard,"Boundary Assistant","boundary","Estimated boundary guidance and native warnings.")
    Section(countdownCard,"Combat Visuals","combat","Countdown, Showdown and duel result effects.")
    Section(hudNotificationsCard,"Notifications","notifications","Choose which notifications are displayed.")
    Section(notificationsCard,"Sounds","sounds","All interface, combat and warning audio settings.")
    Section(appearanceCard,"Integrations","integrations","Optional third-party addon integration.")
    if appearance.warGamesCard then
        Section(appearance.warGamesCard,"War Games","combat","Customize your spectator interface.")
    end
    availability=Style.Text(appearanceCard,"",12,C.muted)
    availability:SetJustifyH("LEFT");availability:SetWordWrap(true)
    availability:SetPoint("TOPLEFT",appearanceCard,"TOPLEFT",20,-80)
    appearanceCard.integrationStatus={}
    for _,key in ipairs({"ellesmere","consoleport","consoleDetail","horizon","horizonDetail","ellesmereInspect","chonkyInspect","narcissusInspect","capture","captureDetail"}) do
        local detail=key:match("Detail$")~=nil
        local label=Style.Text(appearanceCard,"",detail and 12 or 15,detail and C.muted or C.text)
        label:SetJustifyH("LEFT");label:SetWordWrap(true)
        appearanceCard.integrationStatus[key]=label
    end
end

local unavailable = "Enable EllesmereUI and its third-party skinning support to use this setting."
local rows = {}

local function MarkPosition(row, card, top, caption)
    if Widgets.LocalizeRow then Widgets.LocalizeRow(row) end
    if caption and row.label then BindText(row.label,caption) end
    row.optionsScroll, row.optionsY = card.scrollOwner, card.scrollTop - top
    return row
end

-- Search must reveal the target in scrollable pages, not merely select a page
-- while the relevant row remains below the viewport.
local function RegisterOption(key, name, detail, pageKey, widget, available)
    -- Preserve old search keys while routing every visual sample to the one panel.
    local visualPreviews={previewBoundary={"boundary"},previewDuelCountdown={"countdown"},previewRankedConfrontation={"ranked"},previewResultwon={"result","won"},previewResultlost={"result","lost"},previewUpdateNotification={"notification","update"},previewRankPromotion={"notification","promotion"},previewAchievement={"notification","achievement"},previewWarning={"notification","warning"}}
    local route=visualPreviews[key]
    if route then
        ns.Search.Register("setting:"..key,name,"Options / Live Preview",detail,function()
            OpenPreview(route[1],route[2])
        end)
        if widget then widget:Hide() end
        return
    end
    local parent=widget and widget:GetParent()
    local category=parent and parent.optionsCategory or "Options"
    if key=="prepEnabled" then category="Duel Widget"
    elseif key=="showTooltips" or key=="playerTooltipEnabled" then category="Window Behavior"
    elseif key=="showdownCountdown" then category="Combat Visuals"
    elseif key=="notificationSounds" or key=="previewBoundarySound" or key=="boundarySoundPack" or key=="boundarySound" or key=="interfaceSoundChannel"
        or key:find("Sound",1,true) or key:find("AudioChannel",1,true) then category="Sounds" end
    if key~="interfaceSounds" and key~="interfaceSoundChannel" and (category=="Combat Visuals" or category=="Sounds" or category=="Boundary Assistant" or category=="Notifications") then category="Customization Studio" end
    local context=key:match("^showdownCountdown") or key:match("^showdownFight")
    local contextLabel=context and "Showdown" or
        (key:match("^rankedCountdown") or key:match("^rankedFight")) and "Ranked" or
        (key:match("^duelCountdown") or key:match("^duelFight")) and "Unranked"
    if contextLabel then category="Customization Studio" end
    ns.Search.Register("setting:" .. key, name,
        "Options / " .. category .. (contextLabel and " / "..contextLabel or ""),
        detail, function()
            if ns.Navigation and ns.Navigation.SelectKey and category~="Customization Studio" then
                ns.Navigation.SelectKey("options", "options")
            end
            if widget and widget.optionsReveal then widget.optionsReveal() end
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
        end, function()
            if available and not available() then return false end
            return not widget or not widget.optionsVisible or widget.optionsVisible()==true
        end)
    if widget and ns.Search.BindValue then
        ns.Search.BindValue("setting:"..key,function()
            if widget.GetSearchValue then return widget:GetSearchValue(Settings.Get(key)) end
            if widget.displayOverride then return widget.displayOverride end
            for _,choice in ipairs(widget.allChoices or widget.choices or {}) do
                if choice.key==widget.selected and not choice.heading then
                    return choice.displayLabel or choice.label
                end
            end
        end)
    end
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
    "Use your selected EllesmereUI interface font.", -61, true, function()return Theme.IsAvailable()end)
behaviorCard.inspectToggle=AddToggle(behaviorCard,"interface","inspectCompanionEnabled","Inspect companion","Add the DR tab to your Character window and show profiles beside Inspect.",-90,false)
behaviorCard.autoPeekRow = AddToggle(behaviorCard, "interface", "autoPeekMoving", "Automatic Peek while moving",
    "Fade the window during movement; restore it when you stop.", -64, false)
behaviorCard.rankToggle=AddToggle(behaviorCard,"interface","rankCinematic","Rank cinematic",
    "Celebrate a new rank on screen. Turn off for a short notice.",-150,false)
behaviorCard.reduceMotionRow = AddToggle(behaviorCard, "interface", "reduceMotion", "Reduce motion",
    "Shorten or skip UI animation while retaining visual feedback.", -119, false)
typographyCard.diagnosticHistoryRow=AddToggle(typographyCard,"interface","diagnosticHistoryEnabled","Keep local diagnostics",
    "Keep recent technical counts on this device. Nothing is sent; turning this off clears them.",-119,false)
hudCard.hudEnabledRow=AddToggle(hudCard,"widget","duelHUDEnabled","Show Duel Widget",
    "Show the independent duel companion, separate from the floating access icon.",-90,false)
hudCard.hudLockRow=AddToggle(hudCard,"widget","duelHUDLocked","Lock position",
    "Prevent moving the duel companion by its header.",-119,false)
hudCard.growthRow=AddToggle(hudCard,"widget","duelHUDGrowUp","Grow upward",
    "Expand above the bottom edge instead of below the top edge.",-149,false)
hudCard.levelRow=AddToggle(hudCard,"widget","duelHUDLevels","Show Duel Levels",
    "Show your XP bar and your opponent's Duel Level in the widget.",-178,false)
hudCard.familiarRow=AddToggle(hudCard,"widget","duelHUDFamiliar","Familiar opponents",
    "Show your local head-to-head history when targeting a previously dueled player.",-178,false)
hudCard.hudStatsRow=AddToggle(hudCard,"widget","duelHUDSessionStats","Show session statistics",
    "Show recorded duels, wins, losses and confirmed rating changes. Live recording must be enabled.",-178,false)
hudCard.instanceRow=AddToggle(hudCard,"widget","duelHUDHideInstances","Automatically hide in instances","Hide the Duel Widget in dungeons, raids, battlegrounds and arenas; restore it when you leave.",-210,false)
hudCard.hideCombatRow=AddToggle(hudCard,"widget","duelHUDHideCombat","Hide during unrelated combat","Temporarily hide during combat outside your duels and Showdowns.",-240,false)
hudCard.autoExpandRow=AddToggle(hudCard,"widget","duelHUDAutoExpand","Expand when challenged","Temporarily unfold for a duel, then restore your saved minimized state after recovery.",-270,false)
hudCard.hideSpectatorRow=AddToggle(hudCard,"widget","duelHUDHideSpectator","Hide while spectating","Hide ordinary duel controls in native War Games spectator mode.",-300,false,function()return ns.Client.IsRetail() end)
preparationCard.preparationRow=AddToggle(preparationCard,"widget","prepEnabled","Enable preparation checks","Automatically check relevant buffs, pets, health, mana and equipment before dueling. Click a supported reminder to cast outside combat.",-90,false)
local boundaryRows={}
boundaryRows[1]=AddToggle(boundaryCard,"widget","boundaryEnabled","Enable boundary assistant","Guide you during ordinary outdoor duels.",-90,false)
boundaryRows[2]=AddToggle(boundaryCard,"widget","boundaryCompass","Attach compass to widget","Off: move the independent compass during preview. Its position is saved.",-120,false)
boundaryRows[6]=AddToggle(boundaryCard,"widget","boundaryShowCompass","Show compass","Show the compass, attached or independently positioned.",-120,false)
boundaryRows[3]=AddToggle(boundaryCard,"widget","boundaryMinimap","Minimap boundary ring","Show an estimated area when the minimap scale is readable.",-150,false)
boundaryRows[4]=AddToggle(boundaryCard,"widget","boundaryVignette","Screen-edge warning","Show a restrained glow near the estimated edge or outside.",-180,false)
boundaryRows[5]=AddToggle(boundaryCard,"widget","boundarySound","Boundary warning sound","Play an Effects-channel warning on Blizzard's out-of-bounds event.",-210,false)
local boundarySliders={}
for i,entry in ipairs({
    {"boundaryScale","Compass size","Scale relative to the Duel Widget.",.75,1.25},
    {"boundaryRingOpacity","Minimap ring opacity","Adjust visibility of the estimated ring.",.2,1},
    {"boundaryWarningIntensity","Warning intensity","Adjust the screen-edge warning glow.",.1,1},
    {"boundaryOpacity","Compass opacity","Adjust compass transparency.",.3,1},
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
local boundarySoundPreview=Style.StudioAction(boundaryCard,"",7,false)
boundarySoundPreview:SetHeight(30);MarkPosition(boundarySoundPreview,boundaryCard,-380)
boundarySoundPreview:SetScript("OnClick",function()
    local ok,why=ns.CountdownAudio.PreviewCue("boundary"),"Enable boundary sound and finish any duel or combat first."
    if not ok and ns.Feedback then ns.Feedback.Toast(Tr(why),boundarySoundPreview) end
end)
RegisterOption("previewBoundarySound","Preview boundary warning sound","Listen to the selected sound.","widget",boundarySoundPreview)
local resetBoundaryPosition=Style.Action(boundaryCard,"Reset detached compass position","footer")
resetBoundaryPosition:SetHeight(30);MarkPosition(resetBoundaryPosition,boundaryCard,-410,"Reset detached compass position")
resetBoundaryPosition:SetScript("OnClick",function()
    local x,y=Settings.DefaultVisualLayout("boundaryCompass")
    Settings.SetVisualLayout("boundaryCompass",x,y,1);ns.DuelBoundary.Refresh()
    if ns.Feedback then ns.Feedback.ConfirmAction(resetBoundaryPosition,Tr("Position restored")) end
end)
RegisterOption("resetBoundaryPosition","Reset detached compass position","Restore independent compass position.","widget",resetBoundaryPosition)
RegisterOption("previewBoundary","Preview boundary assistant","Inspect sample compass and minimap states.","widget",nil)
local countdownRow=AddToggle(countdownCard,"combatvisuals","duelCountdownVisual","Show duel countdown",
    "Animate the numbers and FIGHT! when a duel starts. Works independently of the Duel Widget.",-90,false)
local countdownChoice=Widgets.ChoiceRow(countdownCard,"Animation style",
    "Choose a different entrance, impact and exit animation.",
    function(key) Settings.Set("duelCountdownStyle",key);if previewPanel then previewPanel.PreviewStyle("countdown") end end,
    function() Settings.Reset("duelCountdownStyle") end,false)
MarkPosition(countdownChoice,countdownCard,-125)
RegisterOption("duelCountdownStyle","Animation style","Choose a cinematic countdown style","combatvisuals",countdownChoice)
local countdownFont=Widgets.ChoiceRow(countdownCard,"Countdown font",
    "Follow the interface font or choose a separate countdown font.",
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
RegisterOption("previewDuelCountdown","Preview countdown","Inspect the selected countdown animation.","combatvisuals",nil)
RegisterOption("previewRankedConfrontation","Preview ranked confrontation","Inspect the ranked introduction.","combatvisuals",nil)
local resultVisual=AddToggle(countdownCard,"combatvisuals","duelResultVisual","Show duel result",
    "Reveal the victory or defeat banner after a locally observed duel result.",-90,false)
local resultVignette=AddToggle(countdownCard,"combatvisuals","duelResultVignette","Screen-edge glow",
    "Fade gold around the edges for victory, crimson for defeat.",-125,false)
local victorySounds=AddToggle(countdownCard,"combatvisuals","duelVictorySounds","Victory sounds",
    "Play a sound when the victory banner appears.",-161,false)
local defeatSounds=AddToggle(countdownCard,"combatvisuals","duelDefeatSounds","Defeat sounds",
    "Play a sound when the defeat banner appears.",-338,false)
local function ResultAudio(kind,title,prefix,top,enabled)
    local packKey,channelKey=prefix.."SoundPack",prefix.."AudioChannel"
    local packCaption=kind=="victory" and "Victory sound effect" or "Defeat sound effect"
    local channelCaption=kind=="victory" and "Victory volume channel" or "Defeat volume channel"
    local pack=Widgets.ChoiceRow(countdownCard,packCaption,"Choose a sound pack or SharedMedia sound.",
        function(key) Settings.Set(packKey,key) end,function() Settings.Reset(packKey) end,false,false,true)
    local function RefreshChoices()
        local key=Settings.Get(packKey)
        pack:SetChoices(ns.CountdownAudio.GetResultChoices(kind,key),key)
    end
    pack.BeforeOpen=RefreshChoices
    MarkPosition(pack,countdownCard,top-35)
    RegisterOption(packKey,packCaption,kind=="victory" and "Choose the victory sound" or "Choose the defeat sound","combatvisuals",pack)
    local channel=Widgets.ChoiceRow(countdownCard,channelCaption,"Use the selected Blizzard audio slider.",
        function(key) Settings.Set(channelKey,key) end,function() Settings.Reset(channelKey) end,false)
    MarkPosition(channel,countdownCard,top-106)
    RegisterOption(channelKey,channelCaption,"Choose the Blizzard volume channel","combatvisuals",channel)
    return {enabled=enabled,pack=pack,channel=channel,refresh=RefreshChoices,prefix=prefix,packKey=packKey,channelKey=channelKey}
end
local victoryAudio=ResultAudio("victory","Victory","duelVictory",-161,victorySounds)
local defeatAudio=ResultAudio("defeat","Defeat","duelDefeat",-338,defeatSounds)
RegisterOption("previewResultwon","Preview victory","Duel Result","combatvisuals",nil)
RegisterOption("previewResultlost","Preview defeat","Duel Result","combatvisuals",nil)
local warConsentRow
if ns.Client.IsRetail() and ns.WarGames and ns.WarGames.PeerTestingEnabled() then
    warConsentRow=AddToggle(behaviorCard,"interface","warGamesConsent","War Games captain exchange",
        "Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges.",-284,false)
end
-- The category and search registrations do not exist on Forever.
if appearance.warGamesCard then
    local card=appearance.warGamesCard
    card.enabledRow=AddToggle(card,"interface","spectatorBroadcastEnabled","Enable spectator visuals",
        "Use the custom spectator interface.",-48,false)
    card.introRow=AddToggle(card,"interface","spectatorIntroEnabled","Enable match introduction",
        "Reveal both teams during the final 10-second countdown.",-75,false)
    -- Only actual slider commits/reset clicks start the settings rehearsal.
    -- Programmatic SetValue calls do not invoke these callbacks.
    local function Change(key,value)
        if value==nil then Settings.Reset(key) else Settings.Set(key,value) end
        if appearance.scrollOwner:IsVisible() and ns.SpectatorPreview then
            ns.SpectatorPreview.ShowOptions()
        end
    end
    card.scaleRow=Widgets.SliderRow(card,"Spectator card scale",
        "Resize the spectator player cards.",
        Settings.MIN_SPECTATOR_SCALE,Settings.MAX_SPECTATOR_SCALE,Settings.SPECTATOR_SCALE_STEP,
        function(v) Change("spectatorCardScale",v) end,
        function() Change("spectatorCardScale") end,
        function(v) return math.floor(v*100+.5).."%" end,true)
    MarkPosition(card.scaleRow,card,-100)
    RegisterOption("spectatorCardScale","Spectator card scale","Resize the spectator player cards.","interface",card.scaleRow)
    card.spacingRow=Widgets.SliderRow(card,"Spectator card spacing",
        "Spread the player cards vertically along the screen edges.",
        0,1,.05,function(v) Change("spectatorCardSpacing",v) end,
        function() Change("spectatorCardSpacing") end,
        function(v) return math.floor(v*100+.5).."%" end,true)
    MarkPosition(card.spacingRow,card,-145)
    RegisterOption("spectatorCardSpacing","Spectator card spacing","Spread the player cards vertically along the screen edges.","interface",card.spacingRow)
    card.scoreRow=Widgets.SliderRow(card,"Spectator scoreboard scale",
        "Resize the spectator scoreboard.",
        .60,1,.05,function(v) Change("spectatorScoreScale",v) end,
        function() Change("spectatorScoreScale") end,
        function(v) return math.floor(v*100+.5).."%" end,true)
    MarkPosition(card.scoreRow,card,-190)
    RegisterOption("spectatorScoreScale","Spectator scoreboard scale","Resize the spectator scoreboard.","interface",card.scoreRow)
end
local tooltipsRow = AddToggle(notificationsCard, "interface", "showTooltips", "Show addon tooltips",
    "Show helpful descriptions when hovering over Duels controls.", -64, false)
-- Keep this small extension scoped; do not extend the Options chunk's
-- long-lived local register set. The Settings owner persists both values.
notificationsCard.featureHints=AddToggle(notificationsCard,"interface","showFeatureHints","Show feature hints",
    "Discover useful features as your dueling history grows. Hints appear only when opening Duels.",-119,false)
notificationsCard.interfaceAudio={}
notificationsCard.interfaceAudio.toggle=AddToggle(notificationsCard,"interface","interfaceSounds","Interface sounds",
    "Play optional paper sounds for deliberate menu actions.",-174,false)
notificationsCard.interfaceAudio.channel=Widgets.ChoiceRow(notificationsCard,"Interface sound channel",
    "Use the selected Blizzard audio channel without changing its volume.",
    function(key)Settings.Set("interfaceSoundChannel",key)end,
    function()Settings.Reset("interfaceSoundChannel")end,false)
MarkPosition(notificationsCard.interfaceAudio.channel,notificationsCard,-210)
RegisterOption("interfaceSoundChannel","Interface sound channel","Choose Effects, Master, Ambience, Music or Dialog.","interface",notificationsCard.interfaceAudio.channel)
typographyCard.playerTooltipEnabled=AddToggle(typographyCard,"interface","playerTooltipEnabled","Player duel summary",
    "Show your recorded duel history in native player tooltips. No network requests on hover.",-120,false)

local notifyRow=AddToggle(hudNotificationsCard,"widget","notificationEnabled","Show notifications",
    "Show alerts after combat. Only the out-of-bounds warning appears during combat.",-174,false)
local notifyBoundaryRow=AddToggle(hudNotificationsCard,"widget","notificationOutOfBounds","Out-of-bounds notification",
    "Warn immediately when leaving the duel area. Clears when you return or the duel ends.",-208,false)
local notifySoundRow=AddToggle(hudNotificationsCard,"widget","notificationSounds","Notification sounds",
    "Play your notification sound through Blizzard's Effects channel.",-230,false)
RegisterOption("previewUpdateNotification","Preview update notification","Inspect a sample update notification.","widget",nil)
RegisterOption("previewRankPromotion","Preview rank promotion","Inspect a sample rank promotion.","widget",nil)
RegisterOption("previewAchievement","Preview achievement notification","Inspect a sample achievement notification.","widget",nil)
RegisterOption("previewWarning","Preview warning notification","Inspect a sample warning notification.","widget",nil)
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
local resetHUD=Style.UtilityAction(hudCard,"Reset widget position")
MarkPosition(resetHUD,hudCard,-248,"Reset widget position")
resetHUD:SetScript("OnClick",function()
    Settings.ResetDuelHUDPosition()
    if ns.Feedback then ns.Feedback.ConfirmAction(resetHUD,Tr("Position restored")) end
end)
RegisterOption("resetDuelHUDPosition","Reset Duel Widget position","Restore the duel companion's position","widget",resetHUD)
local resetSession=Style.UtilityAction(hudCard,"Reset session statistics")
MarkPosition(resetSession,hudCard,-312,"Reset session statistics")
resetSession:SetScript("OnClick",function()
    local ok,why=ns.DuelHUD.ResetSession()
    if ok and ns.Feedback then ns.Feedback.ConfirmAction(resetSession,Tr("Session reset"))
    elseif ns.Feedback then ns.Feedback.Toast(why,resetSession) end
end)
ns.Tooltips.Bind(resetSession,function()return {title=Tr("Reset session statistics"),detail=Tr("Start a new session without deleting match history."),disabled=Tr("Duel recording not enabled yet.")}end)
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

local resetAccess = Style.UtilityAction(accessCard, "Reset icon positions")
resetAccess:SetPoint("BOTTOMRIGHT", accessCard, "BOTTOMRIGHT", -22, 16)
resetAccess:SetScript("OnClick", function()
    Settings.ResetAccessPositions()
    if ns.Feedback then
        ns.Feedback.ConfirmAction(resetAccess, Tr("Positions restored"))
    end
end)
ns.Tooltips.Bind(resetAccess, function()return {
    title = Tr("Reset icon positions"),
    detail = Tr("Restore the minimap button angle and the floating widget's position.")
}end)
RegisterOption("resetIconPositions", "Reset icon positions",
    "Return the minimap and floating widget to their default locations",
    "interface", resetAccess)
MarkPosition(resetAccess, accessCard, -332,"Reset icon positions")
-- A single ordered layout, independent from setting creation order.
-- Shared rows retain their callbacks, tooltips, reset and sound owners.
do
    local function E(widget,visible) return {widget=widget,visible=visible} end
    local function A(widget,visible) return {widget=widget,action=true,visible=visible} end
    local function Sub(card,label)
        local title=BindText(Style.Text(card,label,13,C.gold),label)
        title:SetJustifyH("LEFT")
        return {widget=title,subheading=true,sourceLabel=label}
    end
    local function Enabled(key) return function() return Settings.Get(key)==true end end
    local function Detached() return Settings.Get("boundaryCompass")==false and Settings.Get("boundaryShowCompass")==true end
    local function Compartment() return AddonCompartmentFrame and type(AddonCompartmentFrame.RegisterAddon)=="function" end
    local function Boundary() return Settings.Get("boundaryEnabled")==true end
    local function Compass() return Boundary() and Settings.Get("boundaryShowCompass")==true end
    local function Ring() return Boundary() and Settings.Get("boundaryMinimap")==true end
    local function Vignette() return Boundary() and Settings.Get("boundaryVignette")==true end
    do
        local choices={}
        local function Preference(card,key,title,help,list,gate)
            local row=Widgets.ChoiceRow(card,title,help,function(v)Settings.Set(key,v)end,function()Settings.Reset(key)end,false)
            MarkPosition(row,card,-320)
            RegisterOption(key,title,help,"widget",row)
            choices[#choices+1]={row=row,key=key,values=list,gate=gate}
            return row
        end
        local durations={{key="short",label="Short"},{key="normal",label="Normal"},{key="extended",label="Extended"}}
        hudCard.records=Preference(hudCard,"recordFrequency","Personal record alerts",
            "Choose how often to celebrate rising counts. Time and rating records still appear unless alerts are off.",
            {{key="all",label="Every record"},{key="five",label="Every 5"},{key="off",label="Off"}},"notificationEnabled")
        hudCard.achievements=AddToggle(hudCard,"widget","achievementNotices","Achievement alerts",
            "Show newly earned achievements. Turning this off keeps your progress and rewards.",-350)
        hudCard.invite=AddToggle(hudCard,"widget","showDuelInvite","Duel invite label",
            "Show the requested duel mode below Blizzard's invite when the Duel Widget is enabled.",-380)
        hudCard.totals=AddToggle(hudCard,"widget","showCombatTotals","Damage and healing report",
            "Show damage dealt, damage taken and healing below the duel result when available.",-410)
        countdownCard.reading=Preference(countdownCard,"resultDuration","Result duration",
            "Choose how long to read a duel result or Showdown final score. Time starts when the numbers arrive.",durations,"duelResultVisual")
        hudNotificationsCard.reading=Preference(hudNotificationsCard,"noticeDuration","Notification duration",
            "Choose how long timed alerts stay visible. Important warnings always have a minimum reading time.",durations,"notificationEnabled")
        function Options.RefreshReadingChoices()
            for _,entry in ipairs(choices) do
                local row,key=entry.row,entry.key
                row:SetChoices(ChoiceLabels(entry.values),Settings.Get(key))
                row:SetAvailable(Settings.Get(entry.gate)==true,entry.gate=="duelResultVisual" and "Enable the duel result first." or "Enable notifications in Studio first.")
                row:SetModified(Settings.IsModified(key));row.resetIcon:SetVertexColor(unpack(C.gold))
            end
            hudCard.achievements:SetAvailable(Settings.Get("notificationEnabled")==true,"Enable notifications in Studio first.")
            hudCard.invite:SetAvailable(Settings.Get("duelHUDEnabled")==true,"Enable the Duel Widget first.")
            hudCard.totals:SetAvailable(Settings.Get("duelResultVisual")==true,"Enable the duel result first.")
        end
    end
    local groups={
        {card=typographyCard,name="Interface",entries={Sub(typographyCard,"Appearance"),E(fontChoice),E(fontScale),E(fontOutline),
            Sub(typographyCard,"Window Behavior"),E(behaviorCard.autoPeekRow),E(behaviorCard.reduceMotionRow),E(behaviorCard.rankToggle),E(tooltipsRow),E(typographyCard.playerTooltipEnabled),E(behaviorCard.inspectToggle),E(notificationsCard.featureHints),
            Sub(typographyCard,"Support"),E(typographyCard.diagnosticHistoryRow),
            Sub(typographyCard,"Addon Access"),E(gameMenuRow),E(compartmentToggle,Compartment),E(iconMode),
            E(minimapSize,HasMinimap),E(minimapTransparency,HasMinimap),E(widgetSize,HasWidget),E(widgetTransparency,HasWidget),
            A(resetAccess,function()return HasWidget() or HasMinimap()end),
            Sub(typographyCard,"Interface Sounds"),E(notificationsCard.interfaceAudio.toggle),E(notificationsCard.interfaceAudio.channel)}},
        {card=hudCard,entries={Sub(hudCard,"Duel Widget"),E(hudCard.hudEnabledRow),E(hudCard.hudLockRow),E(hudCard.growthRow),E(hudScale),E(hudOpacity),A(resetHUD),
            E(hudCard.levelRow),E(hudCard.hudStatsRow),A(resetSession,Enabled("duelHUDSessionStats")),E(hudCard.familiarRow),
            Sub(hudCard,"Automatic Visibility"),E(hudCard.instanceRow),E(hudCard.hideCombatRow),E(hudCard.autoExpandRow),E(hudCard.hideSpectatorRow,function()return ns.Client.IsRetail()end),
            Sub(hudCard,"Duel Preparation"),E(preparationCard.preparationRow),
            Sub(hudCard,"Invites and results"),E(hudCard.invite),E(hudCard.totals),
            Sub(hudCard,"Personal alerts"),E(hudCard.records),E(hudCard.achievements)}},
        {card=appearanceCard,entries={Sub(appearanceCard,"Integrations"),E(appearanceCard.integrationStatus.ellesmere),E(matchFontRow),E(availability),
            E(appearanceCard.integrationStatus.consoleport),E(appearanceCard.integrationStatus.consoleDetail),
            E(appearanceCard.integrationStatus.horizon),E(appearanceCard.integrationStatus.horizonDetail),
            Sub(appearanceCard,"Inspect companion"),
            E(appearanceCard.integrationStatus.ellesmereInspect),E(appearanceCard.integrationStatus.chonkyInspect),E(appearanceCard.integrationStatus.narcissusInspect),
            Sub(appearanceCard,"Compatibility protection"),
            E(appearanceCard.integrationStatus.capture),E(appearanceCard.integrationStatus.captureDetail)}},
    }
    if appearance.warGamesCard then
        local card=appearance.warGamesCard
        local entries={Sub(card,"War Games"),E(card.enabledRow),E(card.introRow),E(card.scaleRow),E(card.spacingRow),E(card.scoreRow)}
        if warConsentRow then table.insert(entries,E(warConsentRow)) end
        table.insert(groups,{card=card,name="War Games",entries=entries})
    end
    local countdownVisual={E(countdownRow),E(countdownChoice),E(countdownFont)}
    local countdownSound={E(countdownSounds),E(soundPack),E(audioChannel),Sub(countdownCard,"FIGHT!"),E(fightSounds),E(fightPack),E(fightChannel)}
    -- Every context receives independent preference rows through one factory.
    -- The existing Options widgets, sound catalogs and reset behavior remain shared.
    local scopedStudio={}
    local function BuildCountdownEditor(context)
        local cfg={visual={},sound={},choices={},audio={}}
        scopedStudio[context]=cfg
        local function Key(base)return Settings.CountdownKey(context,base)end
        local function Toggle(lane,base,label,detail)
            local key=Key(base)
            local row=AddToggle(countdownCard,"combatvisuals",key,label,detail,-90,false)
            cfg[lane][#cfg[lane]+1]=E(row)
            return row,key
        end
        local function Choice(lane,base,label,detail,source,font,grouped,gate)
            local key=Key(base)
            local row=Widgets.ChoiceRow(countdownCard,label,detail,
                function(v)
                    Settings.Set(key,v)
                    if base=="duelCountdownStyle" and previewPanel then previewPanel.PreviewStyle(context) end
                end,function()Settings.Reset(key)end,false,font,grouped)
            MarkPosition(row,countdownCard,-125)
            RegisterOption(key,label,detail,"combatvisuals",row)
            local function RefreshChoices()
                local value=Settings.Get(key)
                row:SetChoices(source(value),value)
            end
            if grouped then row.BeforeOpen=RefreshChoices end
            cfg.choices[#cfg.choices+1]={row=row,key=key,refresh=RefreshChoices,gate=gate}
            cfg[lane][#cfg[lane]+1]=E(row)
            return row
        end
        local function VisualOn()return Settings.Get(Key("duelCountdownVisual"))==true end
        Toggle("visual","duelCountdownVisual",context=="showdown" and "Showdown countdown" or "Show duel countdown",
            "Animate the numbers and FIGHT! when a duel starts. Works independently of the Duel Widget.")
        local function Animation()
            Choice("visual","duelCountdownStyle","Animation style","Choose a different entrance, impact and exit animation.",
                function()return ChoiceLabels(Settings.GetCountdownStyles(context))end)
        end
        Animation()
        Choice("visual","duelCountdownFont","Countdown font","Follow the interface font or choose a separate countdown font.",
            function(v)return Fonts.GetCountdownChoices(v)end,true,false)
        local function Audio(prefix,cue,enabledLabel,enabledHelp,packLabel,packHelp,channelLabel,channelHelp,source)
            local toggle,key=Toggle("sound",prefix.."Sounds",enabledLabel,enabledHelp)
            local function On()return VisualOn() and Settings.Get(key)==true end
            local pack=Choice("sound",prefix.."SoundPack",packLabel,packHelp,source,false,true,On)
            Choice("sound",prefix.."AudioChannel",channelLabel,channelHelp,
                function()return ChoiceLabels(Settings.GetCountdownChannels())end,false,false,On)
            cfg.audio[#cfg.audio+1]={row=pack,toggle=toggle,key=key,cue=cue,visualOn=VisualOn}
        end
        Audio("duelCountdown","countdown","Countdown sounds",
            "Play a sound for each of the three numbers. FIGHT! has separate settings.",
            "Countdown sound","Choose a game voice pack, a built-in cue or a SharedMedia sound repeated for 3, 2 and 1.",
            "Sound volume channel","Use the selected Blizzard audio slider. Does not change any Blizzard sound settings.",
            function(v)return ns.CountdownAudio.GetChoices(v)end)
        cfg.sound[#cfg.sound+1]=Sub(countdownCard,"FIGHT!")
        Audio("duelFight","fight","FIGHT! sound","Play a separate sound when the FIGHT! effect appears.",
            "FIGHT! sound effect","Choose an announcer voice, sword effect or SharedMedia sound, independently of countdown sounds.",
            "FIGHT! volume channel","Use a Blizzard volume slider independently of the three countdown numbers.",
            function(v)return ns.CountdownAudio.GetFightChoices(v)end)
        return cfg
    end
    local function RefreshScopedStudio()
        for _,cfg in pairs(scopedStudio) do
            for _,entry in ipairs(cfg.choices) do
                entry.refresh()
                entry.row:SetAvailable(not entry.gate or entry.gate(),"Enable the duel countdown first.")
                entry.row:SetModified(Settings.IsModified(entry.key))
                entry.row.resetIcon:SetVertexColor(unpack(C.gold))
            end
            for _,entry in ipairs(cfg.audio) do
                entry.toggle:SetAvailable(entry.visualOn(),"Enable the duel countdown first.")
            end
        end
    end
    Options.RefreshScopedStudio=RefreshScopedStudio
    BuildCountdownEditor("showdown")
    BuildCountdownEditor("ranked")
    local resultVisuals={E(resultVisual),E(resultVignette),E(countdownCard.reading)}
    local resultSounds={E(victoryAudio.enabled),E(victoryAudio.pack),E(victoryAudio.channel),E(defeatAudio.enabled),E(defeatAudio.pack),E(defeatAudio.channel)}
    resultSounds[4].gapBefore=5
    countdownSound[4].gapBefore=5
    -- Context supplies the effect name; retain full setting names in search and tooltips.
    BindText(victoryAudio.pack.name,"Victory effect");BindText(victoryAudio.channel.name,"Victory channel")
    BindText(defeatAudio.pack.name,"Defeat effect");BindText(defeatAudio.channel.name,"Defeat channel")
    local notificationAudio={}
    local notificationSounds={E(notifySoundRow)}
    for _,spec in ipairs({
        {"update","Update notification sound"},{"promotion","Rank promotion sound"},
        {"achievement","Achievement notification sound"},{"record","Personal record sound"},
        {"tournament","Tournament notification sound"},{"warning","Warning notification sound"},
    })do
        local kind,label=spec[1],spec[2]
        local key=Settings.GetNotificationSoundKey(kind)
        local help="Choose the sound for this notification."
        local row=Widgets.ChoiceRow(hudNotificationsCard,label,help,
            function(v)Settings.Set(key,v)end,function()Settings.Reset(key)end,false,false,true)
        local function RefreshChoices()
            local value=Settings.Get(key)
            row:SetChoices(ns.CountdownAudio.GetNotificationChoices(kind,value),value)
            row:SetModified(Settings.IsModified(key))
            row:SetAvailable(Settings.Get("notificationEnabled") and Settings.Get("notificationSounds"),
                "Enable notifications and notification sounds first.")
            row.resetIcon:SetVertexColor(unpack(C.gold))
        end
        row.BeforeOpen=RefreshChoices
        MarkPosition(row,hudNotificationsCard,-260)
        RegisterOption(key,label,help,"widget",row)
        notificationAudio[#notificationAudio+1]={row=row,kind=kind,refresh=RefreshChoices}
        notificationSounds[#notificationSounds+1]=E(row)
    end
    function Options.RefreshNotificationAudio()
        for _,entry in ipairs(notificationAudio)do entry.refresh() end
    end
    local studioGroups={
        countdown={visual=countdownVisual,sound=countdownSound},
        showdown=scopedStudio.showdown,
        ranked=scopedStudio.ranked,
        result={visual=resultVisuals,sound=resultSounds},
        notification={visual={E(notifyRow),E(notifyBoundaryRow),E(hudNotificationsCard.reading)},sound=notificationSounds},
        boundary={visual={E(boundaryRows[1]),E(boundaryRows[6],Boundary),E(boundaryRows[2],Compass),
            E(boundaryChoiceRows[1][1],Compass),E(boundaryChoiceRows[2][1],Compass),E(boundaryChoiceRows[3][1],Compass),
            E(boundarySliders[1][1],Compass),E(boundarySliders[4][1],Compass),A(resetBoundaryPosition,function()return Compass() and Detached()end),
            E(boundaryRows[3],Boundary),E(boundarySliders[2][1],Ring),E(boundarySliders[5][1],Ring),
            E(boundaryRows[4],Boundary),E(boundarySliders[3][1],Vignette),E(boundaryChoiceRows[4][1],Boundary),
            E(boundaryChoiceRows[5][1],Boundary),E(boundaryChoiceRows[6][1],Boundary),E(boundaryChoiceRows[7][1],Boundary)},
            sound={E(boundaryRows[5],Boundary),E(boundarySoundChoice,Boundary)}},
    }
    do
        local title="Show duel introduction"
        local help="Show both players beside the countdown. Turn off for just the numbers."
        countdownCard.quickDraw={}
        for _,context in ipairs({"ranked","showdown"}) do
            local function change(value)
                ns.QuickDraw.Set(value,context)
                Options.Refresh()
            end
            local toggle=Widgets.ToggleRow(countdownCard,title,help,change,function()change(true)end)
            table.insert(studioGroups[context].visual,2,E(toggle))
            countdownCard.quickDraw[context]=toggle
            RegisterOption(context.."CountdownIntro",title,help,"combatvisuals",toggle)
        end
    end
    do
        local list=studioGroups.notification.visual
        local title="Detach notifications"
        local help="Show alerts even when the Duel Widget is off. Move and resize them in Edit Mode."
        local function SetDetached(value)
            ns.NotificationLayout.SetDetached(value)
            Options.Refresh()
        end
        local detach=Widgets.ToggleRow(hudNotificationsCard,title,help,SetDetached,function()SetDetached(false)end)
        hudNotificationsCard.detach=detach
        RegisterOption("notificationDetached",title,help,"widget",detach)
        table.insert(list,2,E(detach))
        local toggle=Widgets.ToggleRow(hudNotificationsCard,"Rank cinematic",
            "Celebrate a new rank on screen. Turn off for a short notice.",
            function(v)Settings.Set("rankCinematic",v)end,function()Settings.Reset("rankCinematic")end)
        rows[#rows+1]={key="rankCinematic",widget=toggle}
        list[#list+1]=E(toggle)
    end
    -- Full Duel Flow is a sample of the saved settings, never another editor.
    studioGroups.flow={visual={},sound={}}
    studioGroups.wheel={visual={},sound={}}
    -- Unused construction cards are no longer part of the visible page.
    behaviorCard:Hide();accessCard:Hide();notificationsCard:Hide();countdownCard:Hide()
    hudNotificationsCard:Hide();boundaryCard:Hide();preparationCard:Hide()
    local soundActions={}
    local function AudioAction(row,kind,key,context,state)
        local button=Style.StudioAction(notificationsCard,"",7,false)
        button:SetScript("OnClick",function()
            if row.available~=true then return end
            if not ns.CountdownAudio.PreviewCue(kind,state,context) and ns.Feedback then ns.Feedback.Toast(Tr("Enable this sound and finish any duel or combat first."),button)end
        end)
        ns.Tooltips.Bind(button,function()return {title=Tr("Preview sound"),detail=Tr("Listen to the selected sound.")}end)
        soundActions[row]={button=button,enabled=function()return Settings.Get(key)==true end}
    end
    AudioAction(soundPack,"countdown","duelCountdownSounds")
    AudioAction(fightPack,"fight","duelFightSounds")
    for context,cfg in pairs(scopedStudio) do
        for _,entry in ipairs(cfg.audio) do
            AudioAction(entry.row,entry.cue,entry.key,context)
        end
    end
    AudioAction(victoryAudio.pack,"victory","duelVictorySounds")
    AudioAction(defeatAudio.pack,"defeat","duelDefeatSounds")
    for _,entry in ipairs(notificationAudio)do
        AudioAction(entry.row,"notification","notificationSounds",nil,entry.kind)
        soundActions[entry.row].enabled=function()
            return Settings.Get("notificationEnabled")==true and Settings.Get("notificationSounds")==true
        end
    end
    boundarySoundPreview:SetParent(notificationsCard)
    boundarySoundPreview.optionsVisible=function()return Boundary() and Settings.Get("boundarySound")==true end
    soundActions[boundarySoundChoice]={button=boundarySoundPreview,enabled=boundarySoundPreview.optionsVisible}
    local cardsByName={}
    local selected=groups[1]
    local categoryMotion={}
    local editorCards,editorEntries,studioKind
    local function BindEntry(entry,parent,owner,reveal)
        local widget=entry.widget
        widget:SetParent(parent);widget.optionsScroll=owner
        widget.optionsVisible=entry.visible
        widget.optionsReveal=reveal
        widget.optionsDense=true
        if widget.name then Style.ResizeText(widget.name,14) end
        if widget.UseStudioChrome then widget:UseStudioChrome() end
        if not entry.subheading and widget~=availability then
            local line=parent:CreateTexture(nil,"ARTWORK",nil,0);line:SetColorTexture(.75,.60,.37,.11);line:SetHeight(1)
            entry.line=line
        end
        local audio=soundActions[widget]
        if audio then
            audio.button:SetParent(parent)
            audio.button.optionsScroll=owner;audio.button.optionsReveal=reveal
            audio.button.optionsVisible=function()return (not entry.visible or entry.visible()==true) and audio.enabled() end
        end
    end
    local function LayoutEntries(entries,parent,width,top,offset,inspector)
        local scale=Settings.Get("fontScale") or 1
        local padding=12
        local usable=math.max(1,width-2*padding)
        local y=top
        for _,entry in ipairs(entries) do
            local widget=entry.widget
            local visible=not entry.visible or entry.visible()==true
            widget:SetShown(visible)
            if entry.line then entry.line:SetShown(visible) end
            local audio=soundActions[widget]
            local soundAction=audio and visible and widget.available==true and audio.enabled()
            if audio then audio.button:SetShown(soundAction==true) end
            if visible then
                y=y+(entry.gapBefore or 0)
                widget:ClearAllPoints()
                if entry.action then
                    widget:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-padding,-y)
                    if widget.LayoutUtility then widget:LayoutUtility(usable,scale)
                    else widget:SetSize(math.min(245,usable),scale>1.2 and 36 or 30) end
                else
                    widget:SetPoint("TOPLEFT",parent,"TOPLEFT",padding,-y)
                    local rowWidth=soundAction and math.max(1,usable-34) or usable
                    widget:SetWidth(rowWidth)
                    if inspector and widget.LayoutInspector then
                        widget:LayoutInspector(rowWidth)
                    elseif widget.LayoutForWidth then
                        widget:LayoutForWidth(rowWidth,true,true)
                        if widget.name and widget.name.GetStringHeight then
                            local label=widget.name
                            label:SetWidth(math.max(45,label:GetWidth()-14));label:SetWordWrap(true)
                            if inspector then
                                label:SetHeight(0)
                                local labelH=math.max(math.ceil(17*scale),math.ceil(label:GetStringHeight() or 0))
                                label:SetHeight(labelH)
                                label:ClearAllPoints();label:SetPoint("LEFT",widget,"LEFT",1,0)
                                widget:SetHeight(math.max(widget:GetHeight(),labelH+16,math.ceil(38*scale)))
                            else
                                widget:SetHeight(math.max(widget:GetHeight(),math.ceil(label:GetStringHeight() or 0)+12,math.ceil(30*scale)))
                            end
                        end
                    elseif widget==availability or widget==appearanceCard.integrationStatus.consoleDetail or widget==appearanceCard.integrationStatus.horizonDetail or widget==appearanceCard.integrationStatus.captureDetail then widget:SetHeight(math.max(26,(widget:GetStringHeight() or 18)+8))
                    elseif widget==appearanceCard.integrationStatus.ellesmere or widget==appearanceCard.integrationStatus.consoleport or widget==appearanceCard.integrationStatus.horizon or widget==appearanceCard.integrationStatus.capture
                        or widget==appearanceCard.integrationStatus.ellesmereInspect or widget==appearanceCard.integrationStatus.chonkyInspect or widget==appearanceCard.integrationStatus.narcissusInspect then
                        widget:SetHeight(math.max(28,(widget:GetStringHeight() or 18)+8))
                    elseif entry.subheading then widget:SetHeight(scale>1.2 and 30 or 25) end
                end
                if soundAction then
                    local button=audio.button
                    button:ClearAllPoints();button:SetSize(28,28)
                    if inspector and widget.LayoutInspector and widget.control then
                        button:SetPoint("LEFT",widget.control,"RIGHT",10,0)
                    else
                        button:SetPoint("RIGHT",parent,"TOPRIGHT",-padding,-y-widget:GetHeight()/2)
                    end
                    button.optionsY=offset+y
                end
                widget.optionsY=offset+y
                y=y+widget:GetHeight()+(inspector and 9 or 3)
                if entry.line then
                    entry.line:ClearAllPoints();entry.line:SetPoint("TOPLEFT",parent,"TOPLEFT",padding,-y)
                    entry.line:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-padding,-y)
                end
            end
        end
        return y+6
    end
    -- One vertical category rail, illustrated banner and shared viewport.
    local categoryIcons={Interface=0,["Duel Widget"]=3,Integrations=9,["War Games"]=6}
    local categoryHelp={Interface="Configure the look and core interface settings."}
    local categoryArtwork={
        ["Duel Widget"]="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Backgrounds\\coliseum-showcase.blp",
        Integrations="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Backgrounds\\ulduar-showcase.blp",
        ["War Games"]="Interface\\AddOns\\DuelsReimagined\\Media\\Arenas\\WarGamesArenaFallback.png",
    }
    local rail=Style.CategoryRail(appearance)
    local settingsCard=CreateFrame("Frame",nil,appearance)
    local hero=Style.CategoryBanner(settingsCard)
    hero:SetPoint("TOPLEFT",settingsCard,"TOPLEFT")
    hero:SetPoint("TOPRIGHT",settingsCard,"TOPRIGHT")
    local settingsScroll=CreateFrame("ScrollFrame",nil,settingsCard)
    settingsScroll:SetPoint("TOPLEFT",hero,"BOTTOMLEFT",0,-12)
    settingsScroll:SetPoint("BOTTOMRIGHT",settingsCard,"BOTTOMRIGHT",-12,0)
    settingsScroll:EnableMouseWheel(true)
    local settingsBody=CreateFrame("Frame",nil,settingsScroll)
    settingsBody:SetSize(1,1);settingsScroll:SetScrollChild(settingsBody)
    local settingsBar=Widgets.ScrollBar(settingsScroll,
        function()return settingsScroll:GetHeight(),settingsBody:GetHeight(),settingsScroll:GetVerticalScroll()end,
        function(v)settingsScroll:SetVerticalScroll(v)end,{command=true})
    appearance.settingsOwner,appearance.settingsBar=settingsScroll,settingsBar
    local function ClampSettings()
        if settingsScroll.UpdateScrollChildRect then settingsScroll:UpdateScrollChildRect()end
        local limit=math.max(0,settingsBody:GetHeight()-settingsScroll:GetHeight())
        settingsScroll:SetVerticalScroll(math.max(0,math.min(limit,settingsScroll:GetVerticalScroll())))
        settingsBar:Refresh()
    end
    settingsScroll:SetScript("OnVerticalScroll",function()settingsBar:Refresh()end)
    settingsScroll:SetScript("OnMouseWheel",function(sf,delta)
        local limit=math.max(0,settingsBody:GetHeight()-sf:GetHeight())
        sf:SetVerticalScroll(math.max(0,math.min(limit,sf:GetVerticalScroll()-delta*48)))
        settingsBar:Refresh();Widgets.CloseChoices()
    end)
    local function PaintSelection()
        for _,g in ipairs(groups) do
            local on=g==selected
            g.button:SetSelected(on)
            g.body:SetShown(on)
            if not on then g.body:SetAlpha(1)end
        end
        hero:SetCategory(selected.name,categoryHelp[selected.name] or selected.card.optionsHelp,categoryIcons[selected.name],categoryArtwork[selected.name])
    end
    local function SelectGroup(g,immediate)
        Widgets.CloseChoices()
        local changed=g~=selected
        Motion.Stop(categoryMotion)
        selected=g
        if g.name~="War Games" and ns.SpectatorPreview then ns.SpectatorPreview.StopOptions() end
        PaintSelection()
        appearance:Relayout(appearance:GetWidth())
        if changed then settingsScroll:SetVerticalScroll(0);settingsBar:Refresh()end
        g.body:SetAlpha(1)
        if changed and not immediate and not Settings.Get("reduceMotion") and settingsScroll:IsVisible() then
            g.body:SetAlpha(.55)
            Motion.Value(categoryMotion,.55,1,.14,function(_,v)g.body:SetAlpha(v)end)
        end
    end
    local function RevealGroup(g)SelectGroup(g,true)end
    for _,g in ipairs(groups) do
        g.name=g.name or g.card.optionsCategory
        cardsByName[g.name]=g
        g.card:Hide()
        local label=g.name
        g.button=Style.CategoryButton(rail,label,categoryIcons[g.name])
        BindText(g.button.label,label)
        g.button:SetScript("OnClick",function()
            if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click") end
            SelectGroup(g,false)
        end)
        g.body=CreateFrame("Frame",nil,settingsBody)
        g.body:SetPoint("TOPLEFT",settingsBody,"TOPLEFT")
        g.body:SetPoint("TOPRIGHT",settingsBody,"TOPRIGHT")
        g.body:SetHeight(1);g.body:Hide()
        g.blocks={}
        local block
        local blockIcons={Appearance=0,["Window Behavior"]=1,["Addon Access"]=2,["Interface Sounds"]=8,
            ["Duel Widget"]=3,["Duel Preparation"]=4,Integrations=9,["War Games"]=6}
        for _,entry in ipairs(g.entries)do
            if entry.subheading or not block then
                local card=Card(g.body,0,100)
                Style.CommandCardSkin(card,card.optionsBand)
                local label=entry.subheading and entry.sourceLabel or g.name
                local glyph=Style.CategoryGlyph(card.optionsBand,blockIcons[label] or categoryIcons[g.name],30,false)
                glyph:SetPoint("LEFT",card.optionsBand,"LEFT",12,0)
                local heading=BindText(Style.Text(card.optionsBand,label,18,C.pale),label)
                heading:SetPoint("LEFT",card.optionsBand,"LEFT",48,0)
                heading:SetPoint("RIGHT",card.optionsBand,"RIGHT",-9,0)
                heading:SetJustifyH("LEFT");heading:SetWordWrap(false)
                block={card=card,entries={},heading=heading};g.blocks[#g.blocks+1]=block
                if entry.subheading then entry.widget:Hide() end
            end
            if not entry.subheading then
                block.entries[#block.entries+1]=entry
                BindEntry(entry,block.card,settingsScroll,function()RevealGroup(g)end)
                if entry.widget.name then Style.ResizeText(entry.widget.name,15) end
            end
        end
    end
    for _,old in ipairs({"Appearance","Window Behavior","Addon Access","Sounds","Interface Sounds"}) do cardsByName[old]=cardsByName.Interface end
    -- Legacy preparation links continue to reveal the same real setting.
    cardsByName["Duel Preparation"]=cardsByName["Duel Widget"]
    cardsByName["Preparation"]=cardsByName["Duel Widget"]
    local function CategoryGeometry(width,height,scale,count)
        local cw=math.max(1,width-8)
        local railWidth=math.min(246,math.max(138,math.floor(cw*.205)))
        -- Smaller game windows remain scrollable without collapsing the rail.
        railWidth=math.min(railWidth,math.max(1,cw*.34))
        local bh=math.ceil(57*math.max(1,scale))
        local heroHeight=math.max(106,math.min(146,math.floor((cw-railWidth-16)*.142)))
        heroHeight=math.max(heroHeight,math.ceil(102*math.max(1,scale)))
        local ph=math.max(heroHeight+150,count*(bh+5)+18,height-4)
        return cw,railWidth,bh,heroHeight,ph
    end
    function appearance:Relayout(width)
        if not width or width<=1 then return end
        local scale=Settings.Get("fontScale") or 1
        local owner=appearance.scrollOwner
        local cw,railWidth,bh,heroHeight,ph=CategoryGeometry(width,owner:GetHeight(),scale,#groups)
        rail:ClearAllPoints();rail:SetPoint("TOPLEFT",appearance,"TOPLEFT",0,-10)
        rail:SetSize(railWidth,ph-10);rail:Layout(railWidth,ph-10)
        for i,g in ipairs(groups) do
            g.button:ClearAllPoints()
            g.button:SetPoint("TOPLEFT",rail,"TOPLEFT",5,-(5+(i-1)*(bh+5)))
            g.button:SetSize(math.max(1,railWidth-10),bh)
        end
        local contentWidth=math.max(1,cw-railWidth-16)
        settingsCard:ClearAllPoints()
        settingsCard:SetPoint("TOPLEFT",appearance,"TOPLEFT",railWidth+16,0)
        settingsCard:SetSize(contentWidth,ph)
        hero:SetHeight(heroHeight);hero:Layout(contentWidth,heroHeight)
        local bodyWidth=math.max(1,contentWidth-12)
        settingsBody:SetWidth(bodyWidth)
        local total
        local two=#selected.blocks>1 and bodyWidth>=math.ceil(660*math.max(1,scale))
        local laneWidth=two and (bodyWidth-12)/2 or bodyWidth
        local heights={0,0}
        for i,block in ipairs(selected.blocks)do
            local lane=two and (selected.name=="Interface" and (i<=2 and 1 or 2) or i%2==1 and 1 or 2) or 1
            local x=(lane-1)*(laneWidth+12)
            local y=heights[lane]
            local card=block.card
            card:ClearAllPoints();card:SetPoint("TOPLEFT",selected.body,"TOPLEFT",x,-y);card:SetWidth(laneWidth)
            card.optionsBand:SetHeight(scale>1.2 and 44 or 35)
            Style.ConstrainText(block.heading,laneWidth-58,card.optionsBand:GetHeight()-4,10,false)
            local h=LayoutEntries(block.entries,card,laneWidth,card.optionsBand:GetHeight()+8,y)
            card:SetHeight(h);heights[lane]=y+h+10
        end
        total=math.max(1,math.max(heights[1],heights[2])-10)
        selected.body:SetHeight(math.max(1,total))
        settingsBody:SetHeight(math.max(1,total))
        ClampSettings()
        appearance:SetHeight(math.max(ph+3,owner:GetHeight()))
        if owner.UpdateScrollChildRect then owner:UpdateScrollChildRect()end
        local limit=math.max(0,appearance:GetHeight()-owner:GetHeight())
        if owner:GetVerticalScroll()>limit then owner:SetVerticalScroll(limit)end
        appearance.scrollBar:Refresh()
    end
    PaintSelection()
    function Options.JumpSection(name)
        -- Legacy navigation resolves directly to the single effect editor.
        if name=="Combat Visuals" or name=="Visuals & Effects" or name=="Customization Studio" then
            OpenPreview("countdown");return true
        end
        if name=="Notifications" then OpenPreview("notification");return true end
        if name=="Boundary Assistant" then OpenPreview("boundary");return true end
        local g=cardsByName[name]
        if not g then return false end
        RevealGroup(g)
        return true
    end
    for name in pairs(cardsByName) do
        local label=name
        ns.Search.Register("options:section:"..label,label,"Options","Jump to this settings section.",function()
            if ns.Navigation then ns.Navigation.SelectKey("options","options") end
            Options.JumpSection(label)
        end)
    end
    for _,name in ipairs({"Combat Visuals","Visuals & Effects","Customization Studio","Notifications","Boundary Assistant"}) do
        local label=name
        ns.Search.Register("options:section:"..label,label,"Options / Customization Studio","Open the visual and sound editor",function()
            Options.JumpSection(label)
        end)
    end
    installStudio=function(panel)
        local host=panel.editorBody;host.scrollOwner=panel.editorScroll
        local visual=Card(host,0,100);local sound=Card(host,0,100)
        local function StudioHeading(card,label)
            card.optionsFace:SetAlpha(1)
            card.optionsFace:SetTexCoord(.56,.69,.03125,.10)
            Style.CommandCardSkin(card,card.optionsBand)
            local icon=Style.StudioGlyph(card.optionsBand,label=="Visuals" and 5 or 6,25)
            icon:SetPoint("LEFT",card.optionsBand,"LEFT",10,0)
            local title=BindText(Style.Text(card.optionsBand,label,19,C.pale),label);title:SetPoint("LEFT",card.optionsBand,"LEFT",40,0)
        end
        StudioHeading(visual,"Visuals");StudioHeading(sound,"Sounds")
        editorCards={visual=visual,sound=sound}
        editorEntries={}
        for _,kind in ipairs({"countdown","showdown","ranked","result","notification","boundary"}) do
            for _,lane in ipairs({"visual","sound"}) do
                local card=editorCards[lane]
                for _,entry in ipairs(studioGroups[kind][lane]) do
                    local widget=entry.widget
                    if not editorEntries[widget] then
                        local target=kind
                        BindEntry(entry,card,panel.editorScroll,function()OpenPreview(target)end)
                        editorEntries[widget]=entry
                    end
                end
            end
        end
        boundarySoundPreview.optionsReveal=function()OpenPreview("boundary")end
        function panel.OnEditorLayout(kind,state,width)
            if width<=1 then return end
            local active=studioGroups[kind]
            if not active then return end
            if studioKind~=kind then
                for widget,e in pairs(editorEntries) do
                    widget:Hide();if e.line then e.line:Hide()end
                    if soundActions[widget] then soundActions[widget].button:Hide()end
                end
                studioKind=kind
            end
            local scale=Settings.Get("fontScale") or 1
            local two=width>=math.ceil(510*math.max(1,scale))
            local cw=two and (width-10)/2 or width
            local y,maxHeight=0,0
            for _,lane in ipairs({"visual","sound"}) do
                local card=editorCards[lane]
                local entries=active[lane]
                local show=#entries>0
                card:SetShown(show)
                if show then
                    local x=two and lane=="sound" and #active.visual>0 and cw+10 or 0
                    local cardWidth=cw
                    if #active.visual==0 or #active.sound==0 then cardWidth=width end
                    card:ClearAllPoints();card:SetPoint("TOPLEFT",host,"TOPLEFT",x,-y);card:SetWidth(cardWidth)
                    card.optionsBand:SetHeight(scale>1.2 and 44 or 35)
                    local h=LayoutEntries(entries,card,cardWidth,scale>1.2 and 54 or 46,y,true)
                    card:SetHeight(h);maxHeight=math.max(maxHeight,y+h)
                    if not two then y=y+h+13 end
                end
            end
            if two and #active.visual>0 and #active.sound>0 then
                visual:SetHeight(maxHeight);sound:SetHeight(maxHeight)
            end
            host:SetHeight(math.max(1,maxHeight+5,panel.editorScroll:GetHeight()-.5))
        end
        panel.Layout()
    end
    appearance:Relayout(appearance:GetWidth())
    appearance.scrollOwner:HookScript("OnHide",function()Motion.Stop(categoryMotion);selected.body:SetAlpha(1)end)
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

function Options.RefreshSpectatorScale()
    local card=appearance.warGamesCard
    if not card then return end
    for _,entry in ipairs({{card.scaleRow,"spectatorCardScale"},{card.spacingRow,"spectatorCardSpacing"},{card.scoreRow,"spectatorScoreScale"}}) do
        local row,key=entry[1],entry[2]
        local enabled=Settings.Get("spectatorBroadcastEnabled")
        row:SetAvailable(enabled)
        BindText(row.description,enabled and row.sourceDetail or "Enable spectator visuals first.")
        if not row:IsDragging() then row:SetValue(Settings.Get(key)) end
        row:SetModified(Settings.IsModified(key))
        row:RefreshColors()
    end
end

function Options.RefreshHUDModified()
    for _,entry in ipairs({{hudScale,"duelHUDScale"},{hudOpacity,"duelHUDOpacity"}}) do
        local row,key=entry[1],entry[2]
        if not row:IsDragging() then row:SetValue(Settings.Get(key)) end
        row:SetModified(Settings.IsModified(key))
    end
end

function Options.RefreshBoundaryModified(skipPreview)
    if previewPanel and not skipPreview then previewPanel.Refresh() end
    for _,entry in ipairs(boundarySliders) do
        local row,key=entry[1],entry[2]
        if not row:IsDragging() then row:SetValue(Settings.Get(key)) end
        row:SetModified(Settings.IsModified(key));row:RefreshColors()
    end
end

do
local function RefreshCombatVisuals()
    countdownChoice:SetChoices(ChoiceLabels(Settings.GetCountdownStyles()),Settings.Get("duelCountdownStyle"))
    countdownChoice:SetAvailable(true)
    countdownChoice:SetModified(Settings.IsModified("duelCountdownStyle"))
    countdownChoice.resetIcon:SetVertexColor(unpack(C.gold))
    countdownFont:SetChoices(Fonts.GetCountdownChoices(Settings.Get("duelCountdownFont")),Settings.Get("duelCountdownFont"))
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
        audio.channel:SetChoices(ChoiceLabels(Settings.GetCountdownChannels()),Settings.Get(audio.channelKey))
        audio.channel:SetAvailable(on,"Enable the duel result and its sound first.")
        audio.channel:SetModified(Settings.IsModified(audio.channelKey))
        audio.channel.resetIcon:SetVertexColor(unpack(C.gold))
    end
    local visualOn=Settings.Get("duelCountdownVisual")
    local soundOn=visualOn and Settings.Get("duelCountdownSounds")
    countdownSounds:SetAvailable(visualOn,"Enable the duel countdown first.")
    soundPack:SetChoices(ns.CountdownAudio.GetChoices(Settings.Get("duelCountdownSoundPack")),Settings.Get("duelCountdownSoundPack"))
    soundPack:SetAvailable(soundOn,"Enable the duel countdown and countdown sounds first.")
    soundPack:SetModified(Settings.IsModified("duelCountdownSoundPack"))
    soundPack.resetIcon:SetVertexColor(unpack(C.gold))
    audioChannel:SetChoices(ChoiceLabels(Settings.GetCountdownChannels()),Settings.Get("duelCountdownAudioChannel"))
    audioChannel:SetAvailable(soundOn,"Enable the duel countdown and countdown sounds first.")
    audioChannel:SetModified(Settings.IsModified("duelCountdownAudioChannel"))
    audioChannel.resetIcon:SetVertexColor(unpack(C.gold))
    local fightOn=visualOn and Settings.Get("duelFightSounds")
    fightSounds:SetAvailable(visualOn,"Enable the duel countdown first.")
    fightPack:SetChoices(ns.CountdownAudio.GetFightChoices(Settings.Get("duelFightSoundPack")),Settings.Get("duelFightSoundPack"))
    fightPack:SetAvailable(fightOn,"Enable the duel countdown and FIGHT! sound first.")
    fightPack:SetModified(Settings.IsModified("duelFightSoundPack"))
    fightPack.resetIcon:SetVertexColor(unpack(C.gold))
    fightChannel:SetChoices(ChoiceLabels(Settings.GetCountdownChannels()),Settings.Get("duelFightAudioChannel"))
    fightChannel:SetAvailable(fightOn,"Enable the duel countdown and FIGHT! sound first.")
    fightChannel:SetModified(Settings.IsModified("duelFightAudioChannel"))
    fightChannel.resetIcon:SetVertexColor(unpack(C.gold))
end

-- Read-only integration status; provider owners remain authoritative.
function Options.RefreshIntegrations()
    local status=appearanceCard.integrationStatus
    local function Status(label,state,tone)
        local color=tone=="ready" and "|cff78d98a" or tone=="caution" and "|cffe0b66e" or "|cffa6a6a6"
        return Tr(label).."    "..color..Tr(state).."|r"
    end
    -- Addon presence and feature readiness are different facts. All provider
    -- rows use the same presence labels and colors; details describe readiness.
    local function ProviderStatus(label,state)
        state=state=="Loaded" and "Loaded" or state=="Not loaded" and "Not loaded" or "Unavailable"
        return Status(label,state,state=="Loaded" and "ready" or state=="Unavailable" and "caution" or nil)
    end
    local loaded=Theme.IsLoaded()
    local ready=Theme.IsAvailable()
    local matched=ready and Settings.Get("matchFont") and Theme.GetMatchedFont and Theme.GetMatchedFont()
    status.ellesmere:SetText(ProviderStatus("EllesmereUI",loaded and "Loaded" or "Not loaded"))
    if not loaded then
        availability:SetText(Tr("Install and enable EllesmereUI to match its font."))
    elseif not ready then
        availability:SetText(Tr("Enable EllesmereUI's third-party skinning support to match its font."))
    elseif matched then
        availability:SetText(Tr("Using EllesmereUI's font. Duel Hall colors and artwork stay unchanged."))
    elseif Settings.Get("matchFont") then
        availability:SetText(Tr("Font matching is enabled, but the provider font is unavailable. The normal font remains in use."))
    else
        availability:SetText(Tr("Duel Hall colors are fixed. Enable font matching to use EllesmereUI's font."))
    end
    availability:SetTextColor(unpack(C.muted))
    matchFontRow:SetAvailable(ready,unavailable)
    matchFontRow:SetChecked(Settings.Get("matchFont"))
    matchFontRow:SetModified(Settings.IsModified("matchFont"))
    local provider=ns.Controller and ns.Controller.Provider and ns.Controller.Provider() or "NONE"
    local present=provider=="CONSOLEPORT" or provider=="CONSOLEPORT_PENDING"
    status.consoleport:SetText(ProviderStatus("ConsolePort",present and "Loaded" or "Not loaded"))
    if provider=="CONSOLEPORT" then
        status.consoleDetail:SetText(Tr("Controller navigation is handled automatically by ConsolePort. Configure your controls in ConsolePort."))
    elseif provider=="CONSOLEPORT_PENDING" then
        status.consoleDetail:SetText(Tr("ConsolePort is loaded. Its interface cursor is not available yet. Enable it in ConsolePort if needed."))
    elseif provider=="FOREVER_NATIVE" then
        status.consoleDetail:SetText(Tr("Using native Forever controller support when available. ConsolePort is optional."))
    else
        status.consoleDetail:SetText(Tr("Install and enable ConsolePort to use controller navigation in Duels."))
    end
    local h=ns.PlayerDuelTooltip and ns.PlayerDuelTooltip.HorizonStatus() or {installed=false}
    status.horizon:SetText(ProviderStatus("Horizon Suite",h.loaded and "Loaded" or "Not loaded"))
    status.horizonDetail:SetText(Tr(h.active and "Insight enabled. Duel summaries inherit Horizon tooltip styling." or h.loaded and "Loaded. Insight is disabled or unavailable; native tooltip summary remains available." or h.installed and "Installed but not loaded. Native tooltip summary remains available." or "Optional. Install Horizon Suite to use its Insight tooltip styling."))
    local inspect=ns.InspectCompanion and ns.InspectCompanion.IntegrationStatus() or {}
    status.ellesmereInspect:SetText(ProviderStatus("EllesmereUI — Inspect Sheet",inspect.ellesmere))
    status.chonkyInspect:SetText(ProviderStatus("Chonky Character Sheet",inspect.chonky))
    status.narcissusInspect:SetText(ProviderStatus("Narcissus — Talents",inspect.narcissus))
    local audit=ns.DiagnosticAudit
    local capture=audit and audit.CaptureState and audit.CaptureState() or "unknown"
    local captureLabels={external="Delegated",external_unknown="Unavailable",active="Active",off="Unavailable",replaced="Replaced",unknown="Unavailable"}
    local captureText={
        external="BugGrabber's error reader is available. Duels reads its cache without replacing the error handler.",
        external_unknown="An external error collector is present but its reader is unavailable. Duels leaves its handler untouched.",
        active="Duels is capturing attributable Lua errors and forwarding them to the previous handler.",
        off="Error capture status is unavailable.",
        replaced="Another addon replaced the error handler. Duels will not take it back automatically.",
        unknown="Error capture status is unavailable.",
    }
    status.capture:SetText(Status("Lua error capture",captureLabels[capture] or "Unavailable",(capture=="external" or capture=="active") and "ready" or (capture=="replaced" or capture=="external_unknown") and "caution" or nil))
    status.captureDetail:SetText(Tr(captureText[capture] or captureText.unknown))
    if appearance.scrollOwner:IsShown() then appearance:Relayout(appearance:GetWidth()) end
end

function Options.Refresh()
    if ns.QuickDraw then
        for context,row in pairs(countdownCard.quickDraw) do
            local enabled=ns.QuickDraw.Enabled(context)
            row:RefreshColors();row:SetChecked(enabled);row:SetModified(not enabled)
        end
    end
    -- Refresh the existing Studio once, after all preference controls settle.
    Options.RefreshBoundaryModified(true)
    local detach=hudNotificationsCard.detach
    if detach and ns.NotificationLayout then
        local value=ns.NotificationLayout.Detached()
        detach:RefreshColors();detach:SetChecked(value);detach:SetModified(value)
    end
    local ready = Theme.IsAvailable()
    local compartmentAvailable = AddonCompartmentFrame and
        type(AddonCompartmentFrame.RegisterAddon) == "function"
    Options.RefreshIntegrations()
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
    do
        local audio=notificationsCard.interfaceAudio
        local available=ns.InterfaceAudio and ns.InterfaceAudio.Available()
        audio.toggle:SetAvailable(available==true,"Bundled interface sounds are unavailable.")
        audio.channel:SetChoices(ChoiceLabels(Settings.GetCountdownChannels()),Settings.Get("interfaceSoundChannel"))
        audio.channel:SetAvailable(available==true and Settings.Get("interfaceSounds")==true,"Enable Interface sounds first.")
        audio.channel:SetModified(Settings.IsModified("interfaceSoundChannel"))
        audio.channel.resetIcon:SetVertexColor(unpack(C.gold))
    end
    local boundaryOn=Settings.Get("boundaryEnabled")
    for i=2,#boundaryRows do boundaryRows[i]:SetAvailable(boundaryOn,"Enable the boundary assistant first.") end
    boundaryRows[2]:SetAvailable(boundaryOn and Settings.Get("boundaryShowCompass"),"Enable the compass first.")
    for _,entry in ipairs(boundaryChoiceRows) do
        local row,key,choices=entry[1],entry[2],entry[3]
        row:SetChoices(ChoiceLabels(choices),Settings.Get(key))
        row:SetAvailable(boundaryOn,"Enable the boundary assistant first.")
        row:SetModified(Settings.IsModified(key));row.resetIcon:SetVertexColor(unpack(C.gold))
    end
    RefreshBoundarySound()
    boundarySoundChoice:SetAvailable(boundaryOn and Settings.Get("boundarySound"),"Enable boundary warning sound first.")
    boundarySoundChoice:SetModified(Settings.IsModified("boundarySoundPack"))
    boundarySoundChoice.resetIcon:SetVertexColor(unpack(C.gold))
    RefreshCombatVisuals()
    Options.RefreshScopedStudio()
    Options.RefreshReadingChoices()
    Options.RefreshNotificationAudio()
    local matching = ready and Settings.Get("matchFont") and Theme.GetMatchedFont and Theme.GetMatchedFont()~=nil
    fontChoice:SetChoices(Fonts.GetChoices(), Settings.Get("fontChoice"),
        matching and Tr("Managed by EllesmereUI") or nil)
    fontChoice:SetAvailable(not matching,
        "Disable Match EllesmereUI font under Integrations to choose a manual font.")
    fontChoice:SetModified(Settings.IsModified("fontChoice"))
    fontChoice.resetIcon:SetVertexColor(unpack(C.gold))
    fontScale:SetValue(Settings.Get("fontScale"))
    fontScale:SetModified(Settings.IsModified("fontScale"))
    fontScale:RefreshColors()
    fontOutline:SetChoices(ChoiceLabels(outlineChoices), Settings.Get("fontOutline"))
    fontOutline:SetAvailable(true)
    fontOutline:SetModified(Settings.IsModified("fontOutline"))
    fontOutline.resetIcon:SetVertexColor(unpack(C.gold))
    iconMode:SetChoices(ChoiceLabels(accessModes), Settings.Get("iconMode"))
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
    Options.RefreshSpectatorScale()
    if appearance.warGamesCard then
        appearance.warGamesCard.introRow:SetAvailable(Settings.Get("spectatorBroadcastEnabled"),"Enable spectator visuals first.")
    end
    hudScale:RefreshColors();hudOpacity:RefreshColors()
    if ns.Feedback then ns.Feedback.RefreshWidgetPreview() end
    local hasWidget, hasMinimap = HasWidget(), HasMinimap()
    minimapSize:SetAvailable(hasMinimap)
    minimapTransparency:SetAvailable(hasMinimap)
    widgetSize:SetAvailable(hasWidget)
    widgetTransparency:SetAvailable(hasWidget)
    -- Disabled sliders must still explain how to make them available.
    BindText(widgetSize.description,hasWidget and
        "Size of the movable floating icon (24 to 128 pixels)." or
        "Choose Widget or Both in Icon mode to change widget size.")
    BindText(widgetTransparency.description,hasWidget and
        "Fade the floating widget when you are not hovering over it." or
        "Choose Widget or Both in Icon mode to change transparency.")
    resetAccess:SetEnabled(true)
    resetSession:SetEnabled(ns.CompetitiveStorage.LocalRecordingEnabled())
    -- Font scaling can change the one/two-column breakpoint without
    -- changing window dimensions. Keep the adaptive layout in sync.
    appearance:Relayout(appearance:GetWidth())
    if previewPanel then previewPanel.Refresh() end
end

end -- options refresh scope

-- Legacy keys remain accepted by callers, but share the same scroll owner.
local function ScrollPage(key)
    if key=="options" or key=="interface" or key=="widget" or key=="combatvisuals" then return appearance end
end
function Options.GetPageScroll(pageKey)
    if pageKey=="studio" then return previewPanel and previewPanel.editorScroll:GetVerticalScroll() or 0 end
    local page = ScrollPage(pageKey)
    return page and (page.settingsOwner or page.scrollOwner):GetVerticalScroll() or 0
end
function Options.SetPageScroll(pageKey, offset)
    if pageKey=="studio" then
        if previewPanel and type(offset)=="number" then
            local sf=previewPanel.editorScroll
            sf:SetVerticalScroll(math.max(0,math.min(offset,previewPanel.editorBody:GetHeight()-sf:GetHeight())))
            previewPanel.editorBar:Refresh()
        end
        return
    end
    local page = ScrollPage(pageKey)
    if not page or type(offset) ~= "number" then return end
    local owner = page.settingsOwner or page.scrollOwner
    page:Relayout(page:GetWidth())
    local limit = math.max(0, owner:GetScrollChild():GetHeight() - owner:GetHeight())
    owner:SetVerticalScroll(math.max(0, math.min(limit, offset)))
    local bar=page.settingsBar or page.scrollBar
    bar:Refresh()
end

previewPanel=ns.OptionsPreview.Create(Window.content,function()
    if ns.Navigation then ns.Navigation.SelectKey("options","options") end
end)
if installStudio then installStudio(previewPanel) end
for _,effect in ipairs({
    {"countdown","Unranked"},{"showdown","Showdown"},{"result","Duel Result"},
    {"ranked","Ranked"},{"notification","Notifications"},
    {"boundary","Boundary Assistant"},{"flow","Full Duel Flow"},
})do
    local key,label=effect[1],effect[2]
    ns.Search.Register("studio:effect:"..key,label,"Customization Studio","Open the visual and sound editor",function()OpenPreview(key)end)
end
ns.Search.Register("studio:rank-reveal","Rank cinematic","Customization Studio","Preview",function()OpenPreview("notification","placement")end)
ns.Search.Register("studio:action-wheel","Action Wheel","Customization Studio","Customize the shortcuts in your Action Wheel.",function()OpenPreview("wheel")end)
ns.Search.Register("studio:effect-colors","Effect colors","Customization Studio","Customize countdown, FIGHT and introductory lighting",function()
    OpenPreview("countdown");if previewPanel:IsVisible() then previewPanel.OpenColors()end
end)
Window.content:HookScript("OnSizeChanged",LayoutPreview)
function Options.GetDiagnosticStudio()
    return previewPanel and previewPanel.GetDiagnosticSnapshot and previewPanel.GetDiagnosticSnapshot() or {visible=false,playing=false,effect="unknown"}
end
function Options.Show(pageKey)
    Widgets.CloseChoices()
    activePage=pageKey=="studio" and "studio" or ScrollPage(pageKey) and "options" or nil
    LayoutPreview()
    if activePage then Options.Refresh() end
end

appearance.scrollOwner:HookScript("OnHide",function()
    ns.CountdownAudio.Stop("preview")
    if ns.SpectatorPreview then ns.SpectatorPreview.StopOptions() end
end)
Window.frame:HookScript("OnHide", Widgets.CloseChoices)
Theme.Refresh()
