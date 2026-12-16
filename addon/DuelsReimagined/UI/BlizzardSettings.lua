local _, ns = ...
local Style, Chrome, Motion = ns.Style, ns.Chrome, ns.Motion
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) end
    return region
end

-- Native Blizzard Settings launcher. Approved arena artwork (2026-12-01).
-- Scenic art, branding, empty button plates and native input stay separate.
local Landing = {}
ns.BlizzardLanding = Landing
local panel = CreateFrame("Frame", "DuelsReimaginedBlizzardSettingsPanel")
panel.name = "Duels Reimagined"
panel:Hide()
Landing.panel = panel
-- Blizzard needs the registered canvas at login, not its art or controls.
-- The first OnShow builds the approved composition and installs its handlers.
local function Build()
local BASE_W, BASE_H = 624, 357.5
local media = "Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Landing\\"
local LANDING_TEXT = { 248/255, 235/255, 208/255, 1 }
local surface = CreateFrame("Frame", nil, panel)
surface:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -12)
surface:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 12)
-- The source scenery already has soft alpha edges and gilded corner detail.
-- Do not put a second rectangular border or a different theme over it.
local layout = CreateFrame("Frame", nil, surface)
layout:SetSize(BASE_W, BASE_H)
layout:SetPoint("CENTER", surface, "CENTER", 0, 0)
local function SourceImage(filename, x, y, width, height, layer, sublevel)
    local tex = layout:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or 0)
    tex:SetTexture(media .. filename)
    tex:SetSize(width, height)
    tex:SetPoint("TOPLEFT", layout, "TOPLEFT", x, -y)
    tex:EnableMouse(false)
    Chrome.Sharp(tex)
    return tex
end
SourceImage("LandingArena.png", 0, 0, BASE_W, BASE_H, "BACKGROUND")
-- Positions are derived from the approved composition, at half source scale.
local crest = SourceImage("LandingArenaCrest.png", 260, 13, 103, 72.5)
SourceImage("LandingArenaWordmark.png", 173, 86.5, 277, 26)
SourceImage("LandingArenaRule.png", 190, 120, 245.5, 16)
SourceImage("LandingArenaRuleWide.png", 150, 237.5, 320, 17)

-- Live text follows the shared face; wordmark and scenery are artwork.
local function Label(text, x, y, width, height, size, face, color)
    local label = layout:CreateFontString(nil, "OVERLAY")
    if Style.BindFont then Style.BindFont(label,size,false,color or LANDING_TEXT)
    else label:SetFont(face or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"") end
    label:SetTextColor(unpack(color or LANDING_TEXT))
    label:SetSize(width, height)
    label:SetPoint("CENTER", layout, "TOPLEFT", x, -y)
    label:SetJustifyH("CENTER")
    label:SetJustifyV("MIDDLE")
    label:SetWordWrap(false)
    label:SetText(text)
    return BindText(label,text)
end
Label("Your dueling hub in World of Warcraft.", 312, 150.5, 285, 20, 13,
    nil, { .95, .88, .75, 1 })
Label("Commands", 312, 268, 95, 14, 10, nil, { .98, .86, .61, 1 })
-- Real public commands only. Coach remains a deferred Academy/debug route.
-- These are plain FontStrings: not buttons, not executable chat links.
local commandLabels = {
    Label("|cffffd35e/duels|r - Open addon", 143, 284, 150, 16, 10),
    Label("|cffffd35e/duels help|r - List commands", 312, 284, 160, 16, 10),
    Label("|cffffd35e/duels profile|r - View profile", 481, 284, 160, 16, 10),
}
-- Measure actual text, not three equal columns. Keep one shared font size
-- and a consistent gap on either side of both real divider textures.
local commandDividers = {}
local COMMAND_GAP, COMMAND_LINE, COMMAND_ROOM = 12, .75, 500
for i, x in ipairs({ 226, 398 }) do
    local line = layout:CreateTexture(nil, "ARTWORK", nil, 2)
    line:SetColorTexture(.65, .56, .42, .65)
    line:SetSize(COMMAND_LINE, 11)
    line:SetPoint("CENTER", layout, "TOPLEFT", x, -284)
    line:EnableMouse(false)
    commandDividers[i] = line
end
local function FitCommands()
    local widths, total = {}, 0
    local scale = Style.BindFont and (ns.Settings.Get("fontScale") or 1) or 1
    local size = 10*scale
    while true do
        total = #commandDividers * (2 * COMMAND_GAP + COMMAND_LINE)
        for i, label in ipairs(commandLabels) do
            local face, _, flags = label:GetFont()
            if not face then return end
            label:SetFont(face, size, flags or "")
            local measure = label.GetUnboundedStringWidth or label.GetStringWidth
            local oldWidth = label:GetWidth()
            -- Some clients only expose the bounded measurement API.
            if not label.GetUnboundedStringWidth then label:SetWidth(0) end
            local width = measure and measure(label)
            if not label.GetUnboundedStringWidth then label:SetWidth(oldWidth) end
            if type(width) ~= "number" or width <= 0 then return end
            widths[i] = width + 4
            total = total + widths[i]
        end
        if total <= COMMAND_ROOM or size <= 7 then break end
        size = size - .5
    end
    -- Keep the group inside the artwork even with an unexpectedly wide font.
    if total > COMMAND_ROOM then
        local spacing = #commandDividers * (2 * COMMAND_GAP + COMMAND_LINE)
        local factor = (COMMAND_ROOM - spacing) / (total - spacing)
        for i, width in ipairs(widths) do widths[i] = width * factor end
        total = COMMAND_ROOM
    end
    local x = (BASE_W - total) / 2
    for i, label in ipairs(commandLabels) do
        local width = widths[i]
        label:SetWidth(width)
        label:ClearAllPoints()
        label:SetPoint("CENTER", layout, "TOPLEFT", x + width / 2, -284)
        x = x + width
        local line = commandDividers[i]
        if line then
            x = x + COMMAND_GAP
            line:ClearAllPoints()
            line:SetPoint("CENTER", layout, "TOPLEFT", x + COMMAND_LINE / 2, -284)
            x = x + COMMAND_LINE + COMMAND_GAP
        end
    end
end

Landing.RefreshFonts=FitCommands
-- Reuse the shared Action label/input owner and the approved silhouettes.
local function PlatedButton(caption, art, x, y, width, height)
    local button = Style.Action(layout, caption, "landing-art")
    BindText(button.label,caption)
    button:SetSize(width, height)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", layout, "TOPLEFT", x, -y)
    local plate = button:CreateTexture(nil, "ARTWORK", nil, 3)
    plate:SetTexture(media .. art)
    plate:SetAllPoints(button)
    plate:EnableMouse(false)
    Chrome.Sharp(plate)
    local glow = button:CreateTexture(nil, "OVERLAY", nil, 1)
    glow:SetTexture(media .. art)
    glow:SetAllPoints(button)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, .73, .40, 1)
    glow:SetAlpha(0)
    glow:EnableMouse(false)
    Chrome.Sharp(glow)
    button:SetScript("OnEnter", function() Motion.Fade(glow, .23, Motion.Duration("normal")) end)
    button:SetScript("OnLeave", function() Motion.Fade(glow, 0, Motion.Duration("normal")) end)
    button:HookScript("OnMouseDown", function(_, mouse)
        if mouse == "LeftButton" then Motion.Stop(glow, .42) end
    end)
    button:HookScript("OnMouseUp", function(self, mouse)
        if mouse == "LeftButton" then Motion.Fade(glow, self:IsMouseOver() and .23 or 0, Motion.Duration("quick")) end
    end)
    button:HookScript("OnHide", function() Motion.Stop(glow, 0) end)
    if button.label then
        button.label:SetTextColor(unpack(LANDING_TEXT))
        button.label:SetDrawLayer("OVERLAY", 3)
    end
    return button
end
local open = PlatedButton("Open Addon", "LandingArenaPrimary.png", 157, 184, 152, 35)
local profile = PlatedButton("My Profile", "LandingArenaSecondary.png", 317.5, 184, 149.5, 35)
local diagnostics = PlatedButton("Diagnostics", "LandingArenaSecondary.png", 268, 220, 88, 18.5)
local share = PlatedButton("Share Addon", "LandingArenaSecondary.png", 248, 305, 128, 26)

-- The frame and arena backdrop are baked together: keep them fixed.
-- All artwork stays fixed. Lighting and reflections change opacity only.
local living,ambient
if ns.LivingSurfaces then
    local shadow=SourceImage("LandingArenaCrest.png",260,14.5,103,72.5,"BACKGROUND",4)
    shadow:SetVertexColor(0,0,0);shadow:SetAlpha(0)
    local reflection=SourceImage("LandingArenaGlow.png",281,13,60,72.5,"ARTWORK",2)
    reflection:SetBlendMode("ADD");reflection:SetVertexColor(1,.76,.38);reflection:SetAlpha(0)
    -- Native alpha mask when supported. Fall back to an additive crest
    -- duplicate; never spill a square highlight over text or the background.
    local masked=false
    if type(layout.CreateMaskTexture)=="function" and type(reflection.AddMaskTexture)=="function" then
        masked=pcall(function()
            local mask=layout:CreateMaskTexture()
            assert(mask and mask.SetTexture and mask.SetAllPoints)
            mask:SetTexture(media.."LandingArenaCrest.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(crest);reflection:AddMaskTexture(mask)
        end)
    end
    if not masked then reflection:SetTexture(media.."LandingArenaCrest.png");reflection:SetSize(103,72.5);reflection:ClearAllPoints();reflection:SetPoint("TOPLEFT",layout,"TOPLEFT",260,-13)end
    local light=SourceImage("LandingArenaGlow.png",190,5,244,142,"BACKGROUND",1)
    light:SetBlendMode("ADD");light:SetVertexColor(1,.57,.20);light:SetAlpha(0)
    local zones={{157+76,184+17.5,open},{317.5+74.75,184+17.5,profile},{312,229.25,diagnostics}}
    for _,z in ipairs(zones)do
        local influence=SourceImage("LandingArenaGlow.png",z[1]-75,z[2]-40,150,80,"BACKGROUND",1)
        influence:SetBlendMode("ADD");influence:SetVertexColor(1,.58,.22);influence:SetAlpha(0)
        z[4]=influence
    end
    local function Paint(p,h,zone)
        local reveal=math.sin(p*math.pi)
        shadow:SetAlpha(h*.22+reveal*.08)
        reflection:SetAlpha((masked and .30 or .11)*reveal+h*.09)
        light:SetAlpha(h*.085+reveal*.10)
        for i,z in ipairs(zones)do z[4]:SetAlpha(zone==i and h*.18 or 0)end
    end
    -- Layout is an empty backdrop behind the three existing native buttons.
    -- Motion-only input on modern clients, with the older frame fallback.
    if type(layout.EnableMouseMotion)=="function" then layout:EnableMouseMotion(true)
    else layout:EnableMouse(true)end
    living=ns.LivingSurfaces.Attach(layout,Paint,{duration=.72})
    for i,z in ipairs(zones)do living.HookInput(z[3],i)end
    ambient={}
    for i,x in ipairs({54,566})do
        local t=SourceImage("LandingArenaGlow.png",x-55,252-65,110,110,"BACKGROUND",1)
        t:SetBlendMode("ADD");t:SetVertexColor(1,.52,.18);t:SetAlpha(0);ambient[i]=t
    end
end

-- One existing Motion loop for both braziers. No dedicated OnUpdate, timer,
-- or model/particle system. Stops when hidden and honors reduced motion.
local flames, sparks = {}, {}
local torchX, torchY = { 54, 566 }, 252
for i = 1, 2 do
    local glow = SourceImage("LandingArenaGlow.png", torchX[i]-21, torchY-24, 42, 42, "BACKGROUND", 2)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0)
    flames[i] = glow
    for n = 1, 2 do
        local spark = SourceImage("LandingArenaGlow.png", torchX[i], torchY, 2.5, 2.5, "BACKGROUND", 3)
        spark:SetBlendMode("ADD")
        spark:SetAlpha(0)
        sparks[#sparks+1] = {tex=spark, x=torchX[i], phase=(i-1)*.27+(n-1)*.46}
    end
end
local fireKey = {}
local function StopFire()
    Motion.Stop(fireKey)
    for _, glow in ipairs(flames) do glow:SetAlpha(0) end
    for _, spark in ipairs(sparks) do spark.tex:SetAlpha(0) end
    for _, glow in ipairs(ambient or {})do glow:SetAlpha(0)end
end
local function Fire(_, phase)
    if ns.Settings and ns.Settings.Get("reduceMotion") == true or ns.LivingSurfaces and not ns.LivingSurfaces.IsAllowed() then StopFire();return end
    for i, glow in ipairs(flames) do
        local p = phase*math.pi*2+i*1.7
        local intensity=.13 + .045*math.sin(p*4) + .035*math.sin(p*7)
        glow:SetAlpha(intensity)
        if ambient then ambient[i]:SetAlpha(intensity*.45)end
    end
    for _, spark in ipairs(sparks) do
        local p = (phase+spark.phase)%1
        spark.tex:ClearAllPoints()
        spark.tex:SetPoint("CENTER", layout, "TOPLEFT", spark.x+math.sin(p*5+spark.phase*4)*6, -(torchY-5-p*22))
        spark.tex:SetAlpha(math.sin(p*math.pi)*.32)
    end
end
local function Fit()
    local w, h = surface:GetWidth(), surface:GetHeight()
    if not w or not h or w <= 0 or h <= 0 then return end
    -- Surface dimensions are in its own coordinate space. All child art,
    -- fonts and hitboxes inherit the same Blizzard effective scale; do not
    -- multiply by UIParent scale or the addon's separate menu scale again.
    layout:SetScale(math.min(w/BASE_W, h/BASE_H))
    FitCommands()
end
surface:SetScript("OnSizeChanged", Fit)
local refitQueued = false
local function ScaleChanged()
    if not panel:IsVisible() then return end
    Fit()
    -- Blizzard can finish reanchoring Settings after the scale event. One
    -- coalesced next-frame refit reads final geometry, without a ticker.
    if not refitQueued and C_Timer and type(C_Timer.After) == "function" then
        refitQueued = true
        C_Timer.After(0, function()
            refitQueued = false
            if panel:IsVisible() then Fit() end
        end)
    end
end
panel:SetScript("OnEvent", ScaleChanged)

local function Notice(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffcf84Duels Reimagined:|r " .. Tr(msg))
    end
end
local function InCombat()
    if type(InCombatLockdown) ~= "function" then return true end
    local ok, value = pcall(InCombatLockdown)
    if not ok then return true end
    if type(issecretvalue)=="function" then
        local readable, secret=pcall(issecretvalue,value)
        if not readable or secret then return true end
    end
    return value ~= false and value ~= nil
end
local function Later(fn)
    if C_Timer and type(C_Timer.After) == "function" then C_Timer.After(0, fn) else fn() end
end
local function Handoff(action)
    if InCombat() then Notice("Close Blizzard Settings after combat, then use /duels.");return end
    if ns.EditMode and ns.EditMode.IsActive() then Notice("Finish editing your layout first.");return end
    Later(function()
        if InCombat() or (ns.EditMode and ns.EditMode.IsActive()) then return end
        local settings = _G.SettingsPanel
        if settings and settings.IsShown and settings:IsShown() then
            if type(HideUIPanel) ~= "function" then Notice("Close Blizzard Settings, then use /duels.");return end
            HideUIPanel(settings)
        end
        local menu = _G.GameMenuFrame
        if menu and menu.IsShown and menu:IsShown() and type(HideUIPanel) == "function" then HideUIPanel(menu) end
        Later(function()
            if InCombat() or (ns.EditMode and ns.EditMode.IsActive()) then return end
            if settings and settings.IsShown and settings:IsShown() then Notice("Close Blizzard Settings, then use /duels.");return end
            action()
        end)
    end)
end
local function OpenDuels(openProfile,openShare)
    Handoff(function()
        if not ns.Window or not ns.Window.frame then return end
        if not ns.Window.frame:IsShown() then ns.Window.Toggle() else ns.Window.frame:Raise() end
        if not ns.Window.frame:IsShown() then return end
        if ns.Header and ns.Header.IsFolded and ns.Header.IsFolded() then ns.Header.Fold(false) end
        if openShare then
            if ns.CommunitySharing then ns.CommunitySharing.OpenAddon() end
        elseif openProfile then
            if not ns.CompetitiveUI or not ns.CompetitiveUI.OpenMyProfile or not ns.CompetitiveUI.OpenMyProfile() then
                Notice("Your profile is unavailable right now.")
            end
        end
    end)
end
open:SetScript("OnClick", function() OpenDuels(false) end)
profile:SetScript("OnClick", function() OpenDuels(true) end)
share:SetScript("OnClick", function() OpenDuels(false,true) end)
diagnostics:SetScript("OnClick", function()
    Handoff(function()
        if ns.DiagnosticsUI and ns.DiagnosticsUI.Open then ns.DiagnosticsUI.Open() end
    end)
end)
panel:SetScript("OnShow", function()
    panel:RegisterEvent("UI_SCALE_CHANGED")
    panel:RegisterEvent("DISPLAY_SIZE_CHANGED")
    if ns.Theme and ns.Theme.Refresh then ns.Theme.Refresh() end
    Fit()
    Motion.Stop(surface, .8)
    Motion.Fade(surface, 1, Motion.Duration("gentle"))
    if not (ns.Settings and ns.Settings.Get("reduceMotion") == true) and (not ns.LivingSurfaces or ns.LivingSurfaces.IsAllowed()) then Motion.Loop(fireKey, 6, Fire) end
    if living then living.Show()end
end)
panel:SetScript("OnHide", function()
    panel:UnregisterEvent("UI_SCALE_CHANGED")
    panel:UnregisterEvent("DISPLAY_SIZE_CHANGED")
    StopFire()
    if living then living.Stop()end
    Motion.Stop(surface, 1)
    ns.Tooltips.Hide(nil, true)
end)
end
panel:SetScript("OnShow", function(self)
    Build()
    -- Build installs the normal OnShow handler. Run it for this first visit,
    -- so native registration, fit and motion behave just like later visits.
    local show=self:GetScript("OnShow")
    if show then show(self) end
end)
local registered = false
local function RegisterCategory()
    if registered then return end
    local api = _G.Settings
    if api and type(api.RegisterCanvasLayoutCategory) == "function" and type(api.RegisterAddOnCategory) == "function" then
        local ok, category = pcall(api.RegisterCanvasLayoutCategory, panel, "Duels Reimagined")
        if ok and category and pcall(api.RegisterAddOnCategory, category) then
            Landing.category = category;registered = true;return
        end
    end
    if type(InterfaceOptions_AddCategory) == "function" then InterfaceOptions_AddCategory(panel);registered = true end
end
local event = CreateFrame("Frame")
event:RegisterEvent("PLAYER_LOGIN")
event:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    RegisterCategory()
end)
