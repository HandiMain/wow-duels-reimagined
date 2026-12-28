local _, ns = ...
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end

-- Adapted from Handi's previous addon minimap/access-widget architecture.
-- ONE owner for both entry points; saved values live only in Core/Settings.
-- Minimap shortcuts reuse the existing choice popup and navigation owners.
-- Patch Notes still only has its brief visual unread update ring.
local Settings, Motion, Tooltips = ns.Settings, ns.Motion, ns.Tooltips
local Access = {}
ns.AccessIcons = Access

-- One user-approved gold DR badge, shared by minimap, floating widget,
-- AddOn Compartment, and TOC AddOns-list icon. Fixed color (not theme-tinted).
-- Preserve the existing access, drag, tooltip and motion machinery.
local ICON = "Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png"
local EDGE = 8
-- Independent tween key: face scaling and opacity must never cancel each
-- other's animation in the shared Motion driver.
local minimapOpacityKey = {}
local loginReady = false
local iconMode
local miniButton, widgetButton
local draggingMinimap, pendingMinimapAngle
local placedX, placedY
local compartmentRegistered = false
local pendingPatchPing, patchPingPlayed = false, false

local SHAPE = {
    ROUND = {true,true,true,true},
    SQUARE = {false,false,false,false},
    ["CORNER-TOPLEFT"] = {false,false,false,true},
    ["CORNER-TOPRIGHT"] = {false,false,true,false},
    ["CORNER-BOTTOMLEFT"] = {false,true,false,false},
    ["CORNER-BOTTOMRIGHT"] = {true,false,false,false},
    ["SIDE-LEFT"] = {false,true,false,true},
    ["SIDE-RIGHT"] = {true,false,true,false},
    ["SIDE-TOP"] = {false,false,true,true},
    ["SIDE-BOTTOM"] = {true,true,false,false},
    ["TRICORNER-TOPLEFT"] = {false,true,true,true},
    ["TRICORNER-TOPRIGHT"] = {true,false,true,true},
    ["TRICORNER-BOTTOMLEFT"] = {true,true,false,true},
    ["TRICORNER-BOTTOMRIGHT"] = {true,true,true,false},
}

local function SafeNumber(value)
    return type(value) == "number" and value == value and
        (not issecretvalue or not issecretvalue(value))
end

local function Mode()
    return Settings.Get("iconMode") or "minimap"
end

local function SmoothStep(t)
    return t * t * (3 - 2 * t)
end

-- Shared animation driver is UI/Motion.lua. Never create an OnUpdate loop
-- for hovering, clicking or idling; only the minimap drag briefly polls.
local function AnimateScale(root, target, duration)
    Motion.Value(root, root:GetScale(), target, duration,
        function(region, value) region:SetScale(value) end)
end

local function BuildFace(button)
    local face = CreateFrame("Frame", nil, button)
    face:SetPoint("CENTER", button, "CENTER")
    face:SetSize(button:GetWidth(), button:GetHeight())
    face:EnableMouse(false)
    face:SetFrameLevel(button:GetFrameLevel() + 1)

    local glow = face:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(ICON)
    glow:SetPoint("CENTER")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(0.88, 0.59, 0.34)
    glow:SetAlpha(0.035)

    local ring = face:CreateTexture(nil, "BORDER")
    ring:SetTexture(ICON)
    ring:SetPoint("CENTER")
    ring:SetBlendMode("ADD")
    ring:SetVertexColor(0.82, 0.62, 0.38)
    ring:SetAlpha(0.10)

    local mark = face:CreateTexture(button:GetName() .. "Icon", "ARTWORK")
    mark:SetPoint("CENTER")
    mark:SetTexture(ICON)
    button.Icon = mark

    local highlight = face:CreateTexture(nil, "OVERLAY")
    highlight:SetPoint("CENTER")
    highlight:SetTexture(ICON)
    highlight:SetBlendMode("ADD")
    highlight:SetVertexColor(1, 0.77, 0.52)
    highlight:SetAlpha(0.02)

    -- Reuse earlier project's masked one-shot sweep when masks are supported.
    local sweep = face:CreateTexture(nil, "OVERLAY")
    sweep:SetColorTexture(1, 0.89, 0.70, 1)
    sweep:SetSize(7, 42)
    sweep:SetBlendMode("ADD")
    if sweep.SetRotation then sweep:SetRotation(math.rad(-18)) end
    sweep:SetAlpha(0)
    sweep:Hide()
    local mask
    if face.CreateMaskTexture and sweep.AddMaskTexture then
        mask = face:CreateMaskTexture()
        mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        mask:SetPoint("CENTER")
        mask:SetSize(30, 30)
        sweep:AddMaskTexture(mask)
    end

    local style = {
        face = face, glow = glow, ring = ring, icon = mark,
        highlight = highlight, sweep = sweep,
    }
    local function Size(size)
        face:SetSize(size, size)
        glow:SetSize(size * 1.48, size * 1.48)
        ring:SetSize(size * 1.22, size * 1.22)
        local glyph = math.max(18, math.floor(size * 0.82 + 0.5))
        mark:SetSize(glyph, glyph)
        highlight:SetSize(glyph, glyph)
        sweep:SetSize(math.max(3, size * 7 / 42), size)
        if mask then mask:SetSize(glyph, glyph) end
    end
    style.Size = Size
    Size(button:GetWidth())
    return style
end

local function Sweep(style)
    local sweep = style.sweep
    Motion.Stop(sweep, 0)
    sweep:Show()
    Motion.Value(sweep, 0, 1, 0.28, function(region, progress)
        local v = SmoothStep(progress)
        region:ClearAllPoints()
        local width = style.face:GetWidth()
        region:SetPoint("CENTER", style.face, "CENTER", width * (v - 0.5), 0)
        region:SetAlpha(math.sin(math.pi * progress) * 0.40)
        if progress >= 1 then region:Hide() end
    end)
end

local function Hover(button, on)
    local style = button.duelsFace
    button.duelsHovering = on and true or false
    AnimateScale(style.face, on and 1.08 or 1, 0.18)
    Motion.Fade(style.glow, on and 0.18 or 0.035, 0.18)
    Motion.Fade(style.ring, on and 0.30 or 0.10, 0.18)
    Motion.Fade(style.highlight, on and 0.30 or 0.02, 0.18)
    if on then Sweep(style) end
end

local function Press(button, on)
    local style = button.duelsFace
    AnimateScale(style.face, on and 0.95 or
        (button.duelsHovering and 1.08 or 1), 0.08)
    if not on then
        Motion.Stop(style.highlight, 0.34)
        Motion.Fade(style.highlight, button.duelsHovering and 0.30 or 0.02, 0.28)
    end
end

-- Fade our entire artwork face, never the external owner's button alpha.
-- The separate tween key leaves the existing scale/press animation intact.
local function MinimapOpacity(forceOpaque, immediate)
    if not miniButton then return end
    local button = miniButton
    local face = button.duelsFace.face
    local target = (forceOpaque or button.duelsHovering or button.duelsDragging)
        and 1 or (1 - Settings.Get("minimapTransparency"))
    if immediate then
        Motion.Stop(minimapOpacityKey)
        face:SetAlpha(target)
    else
        Motion.Value(minimapOpacityKey, face:GetAlpha(), target, 0.18,
            function(_, value) face:SetAlpha(value) end)
    end
end

local function Wake(button)
    if button == miniButton then MinimapOpacity(true)
    else Motion.Fade(button, 1, 0.16) end
end

local function WidgetOpacity()
    if not widgetButton then return end
    local button = widgetButton
    local target = (button.duelsHovering or button.duelsDragging) and 1
        or (1 - (Settings.Get("widgetTransparency") or 0))
    Motion.Fade(button, target, 0.18)
end

local function Toggle()
    if ns.Tooltips then ns.Tooltips.Hide(nil, true) end
    if ns.Window and ns.Window.Toggle then ns.Window.Toggle() end
end

-- Only the five approved destinations. Reuse actual Search entries and
-- the existing profile opener; never manufacture a second navigation path.
local shortcuts={
    {key="profile",label="My Profile"},
    {key="page:matchhistory:history",label="Match History"},
    {key="page:review:combat-review",label="Combat Review"},
    {key="page:tournaments:overview",label="Tournaments"},
    {key="page:options:options",label="Options"},
}
local function QuickAllowed()
    if type(InCombatLockdown)=="function" then
        local ok,value=pcall(InCombatLockdown)
        if not ok or (issecretvalue and issecretvalue(value)) or value then return false end
    end
    return not (ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive())
end
local function OpenShortcut(key)
    if not QuickAllowed() then return end
    local entry=key~="profile" and ns.Search and ns.Search.entries[key]
    if key~="profile" then
        if not entry then return end
        if entry.available then
            local ok,available=pcall(entry.available)
            if not ok or (issecretvalue and issecretvalue(available)) or available~=true then return end
        end
    end
    if not ns.Window or not ns.Window.frame then return end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() then return end
    if key=="profile" then
        if ns.CompetitiveUI and ns.CompetitiveUI.OpenMyProfile then
            if not ns.CompetitiveUI.OpenMyProfile() then print("DR | Your profile is unavailable right now.") end
        end
    else
        if ns.CompetitiveUI and ns.CompetitiveUI.ClosePlayerCard then ns.CompetitiveUI.ClosePlayerCard() end
        ns.Search.Open(entry)
    end
end
local function OpenQuickActions(button)
    if not QuickAllowed() or not button:IsShown() then return end
    Tooltips.Hide(nil,true)
    -- The enhanced launcher uses the same transient-popup coordinator.
    -- Keep the original route for isolated clients without the provider.
    if ns.QuickActions and ns.Widgets.OpenSmartLauncher then
        ns.Widgets.OpenSmartLauncher(button,ns.QuickActions,UIParent)
    else
        ns.Widgets.OpenChoices(button,shortcuts,nil,OpenShortcut,UIParent,"launcher")
    end
end

local function ConnectClick(button, isWidget)
    if isWidget then button:RegisterForClicks("LeftButtonUp")
    else button:RegisterForClicks("LeftButtonUp","RightButtonUp") end
    button:RegisterForDrag("LeftButton")
    button:EnableMouse(true)
    button:SetScript("OnEnter", function(self)
        Wake(self)
        Hover(self, true)
        if isWidget then WidgetOpacity() end
    end)
    button:SetScript("OnLeave", function(self)
        Hover(self, false)
        if isWidget then WidgetOpacity() else MinimapOpacity() end
    end)
    button:SetScript("OnMouseDown", function(self, mouse)
        if mouse ~= "LeftButton" then return end
        self.duelsDraggedThisPress = false
        Press(self, true)
    end)
    button:SetScript("OnMouseUp", function(self, mouse)
        if mouse == "LeftButton" then Press(self, false) end
    end)
    button:SetScript("OnClick", function(self, which)
        if which=="RightButton" and not isWidget and not self.duelsDragging then
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            OpenQuickActions(self);return
        end
        if which ~= "LeftButton" or self.duelsDraggedThisPress then return end
        Toggle()
    end)
    button:HookScript("OnHide", function(self)
        if not isWidget then ns.Widgets.CloseChoicesFor(self) end
        local face = self.duelsFace
        -- The collector may have hidden our minimap button with SetAlpha(0).
        -- Never reset its root alpha in OnHide; widget alpha remains ours.
        if isWidget then
            Motion.Stop(self, 1)
        else
            Motion.Stop(minimapOpacityKey)
        end
        Motion.Stop(face.face, 1)
        face.face:SetScale(1)
        Motion.Stop(face.glow, 0.035)
        Motion.Stop(face.ring, 0.10)
        Motion.Stop(face.highlight, 0.02)
        Motion.Stop(face.sweep, 0)
        face.sweep:Hide()
        self.duelsHovering = false
        self.duelsDragging = false
    end)
    -- Bind after all explicit hover handlers; SetScript after HookScript
    -- previously replaced the shared tooltip hook.
    Tooltips.Bind(button, function()
        local opened = ns.Window and ns.Window.frame and ns.Window.frame:IsShown()
        return {
            title = "Duels Reimagined",
            detail = Tr(opened and "Left-click: Close the window." or "Left-click: Open the window.") .. "\n" ..
                (not isWidget and (Tr("Right-click: Quick actions.").."\n") or "") ..
                Tr(isWidget and "Drag: Move the floating widget." or "Drag: Move around the minimap."),
            outsideWindow = true,
            anchor = "LEFT",
        }
    end)
end

-- Independent minimap icon: UIParent owns the
-- frame and Minimap only anchors its position. EllesmereUI collects
-- direct Minimap children and cannot sweep this button into its flyout.
miniButton = CreateFrame("Button", "DuelsReimaginedMinimapButton", UIParent)
miniButton:SetSize(Settings.Get("minimapSize"), Settings.Get("minimapSize"))
miniButton:SetFrameStrata("MEDIUM")
miniButton:SetFrameLevel((Minimap and Minimap:GetFrameLevel() or 1) + 8)
miniButton.duelsFace = BuildFace(miniButton)
ConnectClick(miniButton, false)
-- Initial display state is set after PositionMinimap is defined.

-- The movable access widget can be shown instead of, or alongside, Minimap.
widgetButton = CreateFrame("Button", "DuelsReimaginedAccessWidget", UIParent)
widgetButton:SetSize(42, 42)
widgetButton:SetFrameStrata("MEDIUM")
widgetButton:SetFrameLevel(35)
widgetButton:SetMovable(true)
widgetButton:SetClampedToScreen(true)
widgetButton.duelsFace = BuildFace(widgetButton)
ConnectClick(widgetButton, true)
widgetButton:Hide()

Access.minimapButton = miniButton
Access.widgetButton = widgetButton

local function RoundedQuadrant(shape, c, s)
    local entries = SHAPE[shape] or SHAPE.ROUND
    local quadrant = c >= 0 and (s > 0 and 3 or 1)
        or (s > 0 and 4 or 2)
    return entries[quadrant]
end

local function OwnsMinimapPlacement()
    if not Minimap or miniButton:GetParent() ~= UIParent then return false end
    if placedX == nil then return true end
    local point, relative, relativePoint, x, y = miniButton:GetPoint(1)
    return point == "CENTER" and relative == Minimap and
        relativePoint == "CENTER" and SafeNumber(x) and SafeNumber(y)
        and math.abs(x - placedX) < 1 and math.abs(y - placedY) < 1
end

local function PositionMinimap(angle)
    if not Minimap or
        (not draggingMinimap and not OwnsMinimapPlacement()) then return end
    angle = angle or Settings.Get("minimapAngle") or 225
    local r = math.rad(angle)
    local c, s = math.cos(r), math.sin(r)
    local w, h = Minimap:GetWidth(), Minimap:GetHeight()
    if not SafeNumber(w) or w <= 0 then w = 140 end
    if not SafeNumber(h) or h <= 0 then h = w end
    local hx, hy = w / 2 + EDGE, h / 2 + EDGE
    local shape = "ROUND"
    if type(GetMinimapShape) == "function" then
        local ok, value = pcall(GetMinimapShape)
        if ok and type(value) == "string" then shape = string.upper(value) end
    end
    local x, y
    if RoundedQuadrant(shape, c, s) then
        x, y = c * hx, s * hy
    else
        local d = math.max(math.abs(c) / hx, math.abs(s) / hy, 0.001)
        x, y = c / d, s / d
    end
    miniButton:ClearAllPoints()
    miniButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
    placedX, placedY = x, y
end

-- Independent UIParent children don't auto-hide when Minimap is hidden.
-- Access.Refresh owns visibility after login; initialize from the same intent.
PositionMinimap()
local initialMode = Mode()
miniButton:SetShown(Minimap and Minimap:IsShown() and
    (initialMode == "minimap" or initialMode == "both"))

function Access.FitWidgetPosition(x,y,screenW,screenH,width)
    if SafeNumber(screenW) and SafeNumber(screenH) and screenW>0 and screenH>0 and SafeNumber(width) then
        local halfW = math.max(width / 2, screenW / 2)
        local halfH = math.max(width / 2, screenH / 2)
        x = math.max(-halfW + width / 2, math.min(halfW - width / 2, x))
        y = math.max(-halfH + width / 2, math.min(halfH - width / 2, y))
    end
    return x,y
end
local function WidgetPosition()
    local x,y=Settings.GetWidgetPosition()
    x,y=Access.FitWidgetPosition(x,y,UIParent:GetWidth(),UIParent:GetHeight(),widgetButton:GetWidth())
    widgetButton:ClearAllPoints()
    widgetButton:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

local function CursorAngle()
    if not Minimap or not GetCursorPosition then return nil end
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not SafeNumber(mx) or not SafeNumber(my) or
        not SafeNumber(cx) or not SafeNumber(cy) or
        not SafeNumber(scale) or scale <= 0 then return nil end
    local atan = math.atan2
    if not atan then return nil end
    return math.deg(atan(cy / scale - my, cx / scale - mx)) % 360
end

miniButton:SetScript("OnDragStart", function(self)
    if not OwnsMinimapPlacement() then return end
    ns.Widgets.CloseChoicesFor(self)
    self.duelsDragging = true
    self.duelsDraggedThisPress = true
    pendingMinimapAngle = Settings.Get("minimapAngle")
    Wake(self)
    Press(self, false)
    Tooltips.Hide(self, true)
    draggingMinimap = true
    self:SetScript("OnUpdate", function()
        local angle = CursorAngle()
        if angle then
            pendingMinimapAngle = angle
            PositionMinimap(angle)
        end
    end)
end)
miniButton:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    draggingMinimap = false
    self.duelsDragging = false
    if pendingMinimapAngle then Settings.SetMinimapAngle(pendingMinimapAngle) end
    pendingMinimapAngle = nil
    PositionMinimap()
    MinimapOpacity()
end)
miniButton:HookScript("OnHide", function(self)
    self:SetScript("OnUpdate", nil)
    draggingMinimap = false
end)

widgetButton:SetScript("OnDragStart", function(self)
    self.duelsDragging = true
    self.duelsDraggedThisPress = true
    Wake(self)
    Tooltips.Hide(self, true)
    Press(self, false)
    self:StartMoving()
    WidgetOpacity()
end)
widgetButton:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self.duelsDragging = false
    local x, y = self:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if SafeNumber(x) and SafeNumber(y) and
        SafeNumber(cx) and SafeNumber(cy) then
        Settings.SetWidgetPosition(x - cx, y - cy)
    end
    WidgetPosition()
    WidgetOpacity()
end)
widgetButton:HookScript("OnHide", function(self)
    if self.duelsDragging then self:StopMovingOrSizing() end
end)

function Access.Refresh()
    ns.Widgets.CloseChoicesFor(miniButton)
    iconMode = Mode()
    local miniSize = Settings.Get("minimapSize")
    miniButton:SetSize(miniSize, miniSize)
    miniButton.duelsFace.Size(miniSize)
    widgetButton:SetSize(Settings.Get("widgetSize"), Settings.Get("widgetSize"))
    widgetButton.duelsFace.Size(Settings.Get("widgetSize"))
    PositionMinimap()
    WidgetPosition()
    -- Independent visibility owner; no collector handshake or polling.
    local miniWanted = loginReady and Minimap and Minimap:IsShown() and
        (iconMode == "minimap" or iconMode == "both")
    miniButton:SetShown(miniWanted and true or false)
    widgetButton:SetShown(loginReady and
        (iconMode == "widget" or iconMode == "both"))
    if miniWanted then MinimapOpacity(false, true) end
    WidgetOpacity()
    if pendingPatchPing then Access.NotifyPatchNotes(true) end
end

-- Optional one-shot update animation on our independent DR button or widget.
-- Never touch its root alpha/parent: EllesmereUI compatibility stays intact.
function Access.NotifyPatchNotes(unread)
    pendingPatchPing = unread == true
    if not pendingPatchPing or patchPingPlayed or not loginReady or
        Settings.Get("reduceMotion") then return end
    local target = miniButton:IsShown() and miniButton or
        (widgetButton:IsShown() and widgetButton or nil)
    if not target or not target.duelsFace then return end
    patchPingPlayed = true
    local ring = target.duelsFace.ring
    Motion.Stop(ring, 0.10)
    Motion.Value(ring, 0, 1, 1.0, function(region, progress)
        -- Two quick warm pulses, then exactly the previous idle ring alpha.
        region:SetAlpha(0.10 + 0.37 * math.sin(progress * math.pi * 2)^2)
        if progress >= 1 then region:SetAlpha(0.10) end
    end)
end

function Access.ResetPositions()
    Settings.ResetAccessPositions()
end

function Access.GetRuntimeState()
    return {
        mode = Mode(), minimapShown = miniButton:IsShown(),
        widgetShown = widgetButton:IsShown(),
        minimapSize = Settings.Get("minimapSize"),
        minimapTransparency = Settings.Get("minimapTransparency"),
        widgetSize = Settings.Get("widgetSize"),
        widgetTransparency = Settings.Get("widgetTransparency"),
        minimapAngle = Settings.Get("minimapAngle"),
        animationOwner = "UI/Motion.lua", leftClick = "Window.Toggle",
        rightClickMenu = true, patchNotes = false,
        collectorOwned = Minimap and not OwnsMinimapPlacement() or false,
        placementMode = "independent",
        compartmentEnabled = Settings.Get("showInCompartment"),
        compartmentRegistered = compartmentRegistered,
    }
end

-- Applies only on login after SavedVariables load. No unsupported runtime
-- unregister; toggling this preference requires Reload UI (previous addon pattern).
Settings.RegisterReloadRequired("showInCompartment")
local function RegisterCompartment()
    if compartmentRegistered or not Settings.Get("showInCompartment") or
        not AddonCompartmentFrame or
        not AddonCompartmentFrame.RegisterAddon then return end
    local okay = pcall(function()
        AddonCompartmentFrame:RegisterAddon({
            text = "Duels Reimagined", icon = ICON,
            notCheckable = true,
            func = function() Toggle() end,
        })
    end)
    compartmentRegistered = okay
end

if Minimap and Minimap.HookScript then
    -- A UIParent-owned button must follow the map's real visibility state.
    Minimap:HookScript("OnHide", function() if loginReady then Access.Refresh() end end)
    Minimap:HookScript("OnShow", function() if loginReady then Access.Refresh() end end)
    Minimap:HookScript("OnSizeChanged", function()
        if loginReady and not draggingMinimap then PositionMinimap() end
    end)
end

if ns.Window and ns.Window.frame then
    ns.Window.frame:HookScript("OnShow",function()ns.Widgets.CloseChoicesFor(miniButton)end)
    ns.Window.frame:HookScript("OnHide",function()ns.Widgets.CloseChoicesFor(miniButton)end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(_, event)
    if event=="PLAYER_REGEN_DISABLED" then ns.Widgets.CloseChoicesFor(miniButton);return end
    if event == "PLAYER_LOGIN" then
        loginReady = true
        RegisterCompartment()
    end
    if loginReady then Access.Refresh() end
end)
