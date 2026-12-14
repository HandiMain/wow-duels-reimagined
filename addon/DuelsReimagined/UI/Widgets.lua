local _, ns = ...
local Style, Chrome, Motion = ns.Style, ns.Chrome, ns.Motion
local C = Style.color

-- Shared option and icon-button widgets; one owner for all related behavior.
local Widgets = {}
ns.Widgets = Widgets

local texPath = "Interface\\AddOns\\DuelsReimagined\\Media\\Textures\\"
local SLIDE_TIME = 0.16
-- The switch uses the same two native textures and slide owner as before.
-- The approved art supplies both track states and both knob states.
local SWITCH_ART = "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SharedControls.png"
local TOGGLE_W, TOGGLE_H, TOGGLE_KNOB, TOGGLE_PAD = 52, 23, 21, 2
local OFF = { 0.60, 0.59, 0.62 }
local DISABLED = { 0.30, 0.32, 0.35 }

local function PaintToggle(key, position)
    local row = key.owner
    local p = math.max(0, math.min(1, position))
    row.progress = p

    -- Select the art cell as the thumb crosses the midpoint.
    -- No new regions, frame hooks or animation channels are needed.
    local on = p >= .5
    local tone = row.available and 1 or .78
    if row.trackUsesArt then
        local x = on and 264 or 8
        row.track:SetTexCoord(x/512,(x+208)/512,8/256,100/256)
        row.track:SetVertexColor(tone,tone,tone,1)
    else
        local start = row.available and OFF or DISABLED
        local finish = row.available and {1,.66,.16} or DISABLED
        local r = start[1] + (finish[1] - start[1]) * p
        local g = start[2] + (finish[2] - start[2]) * p
        local b = start[3] + (finish[3] - start[3]) * p
        row.track:SetVertexColor(r,g,b,1)
    end
    if row.thumbUsesArt then
        local x = on and 112 or 8
        row.thumb:SetTexCoord(x/512,(x+84)/512,120/256,204/256)
    end
    row.thumb:SetVertexColor(tone,tone,tone,1)

    row.thumb:ClearAllPoints()
    local travel = TOGGLE_W - TOGGLE_KNOB - TOGGLE_PAD * 2
    row.thumb:SetPoint("LEFT", row.track, "LEFT", TOGGLE_PAD + travel * p, 0)
end

local methods = {}
function methods:SetChecked(value, immediate)
    local state = value and true or false
    if self.initialized and self.checked == state then
        PaintToggle(self.slideKey, self.progress)
        return
    end
    self.checked = state
    local dest = state and 1 or 0
    Motion.Value(self.slideKey, self.progress or 0, dest,
        (not self.initialized or immediate) and 0 or SLIDE_TIME, PaintToggle)
    self.initialized = true
end

function methods:SetAvailable(value, reason)
    local available = value and true or false
    self.available = available
    self.unavailableReason = reason
    self:SetAlpha(available and 1 or 0.58)
    Motion.Stop(self.hover, 0)
    PaintToggle(self.slideKey, self.progress)
    self.resetButton:SetEnabled(self.modified and available)
    self.resetButton:SetAlpha(available and 1 or 0.42)
end

function methods:SetModified(value)
    self.modified = value and true or false
    self.modDot:SetShown(self.modified)
    self.resetButton:SetShown(self.modified)
    self.resetButton:SetEnabled(self.modified and self.available)
    self.resetButton:SetAlpha(self.available and 1 or 0.42)
end

function methods:RefreshColors()
    -- Always repaint from the central theme, including mid-transition.
    PaintToggle(self.slideKey, self.progress)
    self.divider:SetColorTexture(unpack(C.goldDim))
    self.divider:SetAlpha(0.24)
    self.name:SetTextColor(unpack(C.text))
    self.resetIcon:SetVertexColor(unpack(C.gold))
    self.description:SetTextColor(unpack(C.muted))
end

local function ToggleEnter(row)
    if row.available then
        Motion.Fade(row.hover, 0.22, 0.14)
    end
end

local function ToggleLeave(row)
    Motion.Fade(row.hover, 0, 0.18)
end

-- Explicit opt-in for authored Options/Studio captions. These helpers
-- never translate provider names, choice keys or arbitrary FontStrings.
function Widgets.LocalizeRow(row)
    if not row or not row.sourceCaption then return row end
    row.localizedCaptions=true
    if ns.Localization then
        ns.Localization.Bind(row.name,row.sourceCaption)
        ns.Localization.Bind(row.description,row.sourceDetail)
    end
    return row
end
local function RowText(row,source)
    return row.localizedCaptions and ns.Localization and ns.Localization.Text(source) or source
end
local function RowFormat(row,template,...)
    local f=row.localizedCaptions and ns.Localization and ns.Localization.Format or string.format
    return f(template,...)
end
function Widgets.LocalizedChoices(choices)
    -- Only call with addon-authored options, never SharedMedia choices.
    local out={}
    for i,choice in ipairs(choices or {}) do
        local copy={}
        for k,v in pairs(choice) do copy[k]=v end
        if ns.Localization then
            copy.label=ns.Localization.Text(copy.label)
            if copy.displayLabel then copy.displayLabel=ns.Localization.Text(copy.displayLabel) end
        end
        out[i]=copy
    end
    return out
end

function Widgets.ToggleRow(parent, label, description, onToggle, onReset)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(54)
    row:RegisterForClicks("LeftButtonUp")
    row.available = true
    row.checked = false
    row.progress = 0
    row.onToggle = onToggle
    row.onReset = onReset
    row.sourceCaption,row.sourceDetail=label,description
    row.slideKey = { owner = row }

    row.hover = Chrome.Texture(row, "Selection", 0, "BACKGROUND")
    row.divider = row:CreateTexture(nil, "ARTWORK")
    row.divider:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT")
    row.divider:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT")
    row.divider:SetHeight(1)

    row.name = Style.Text(row, label, 15, C.text)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -7)
    row.description = Style.Text(row, description, 12, C.muted)
    row.description:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.description:SetPoint("RIGHT", row, "RIGHT", -105, 0)
    row.description:SetJustifyH("LEFT")

    row.track = row:CreateTexture(nil, "ARTWORK")
    row.trackUsesArt = row.track:SetTexture(SWITCH_ART) ~= false
    if not row.trackUsesArt then row.track:SetTexture(texPath .. "ToggleTrack.tga") end
    row.track:SetSize(TOGGLE_W, TOGGLE_H)
    row.track:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    Chrome.Sharp(row.track)

    row.thumb = row:CreateTexture(nil, "OVERLAY")
    row.thumbUsesArt = row.thumb:SetTexture(SWITCH_ART) ~= false
    if not row.thumbUsesArt then row.thumb:SetTexture(texPath .. "ToggleThumb.tga") end
    row.thumb:SetSize(TOGGLE_KNOB, TOGGLE_KNOB)
    Chrome.Sharp(row.thumb)

    row.modDot = Style.Text(row, "•", 14, C.gold)
    row.modDot:SetPoint("RIGHT", row.name, "LEFT", -5, 0)
    row.modDot:Hide()
    local reset = CreateFrame("Button", nil, row)
    reset:SetSize(19, 19)
    reset:SetPoint("RIGHT", row.track, "LEFT", -9, 0)
    reset:RegisterForClicks("LeftButtonUp")
    local icon = reset:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(reset)
    icon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Controls\\reset.tga")
    Chrome.Sharp(icon)
    row.resetButton, row.resetIcon = reset, icon
    reset:Hide()
    reset:SetScript("OnClick", function()
        if row.onReset and row.available then
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("confirm") end
            row.onReset()
        end
    end)
    ns.Tooltips.Bind(reset, function()
        return { title = RowFormat(row,"Reset %s",RowText(row,label)),
            detail = RowText(row,"Restore the default value for this setting."),anchor="RIGHT" }
    end)

    for name, fn in pairs(methods) do row[name] = fn end
    row:SetScript("OnClick", function(self)
        if self.available and self.onToggle then
            local value=not self.checked
            self.onToggle(value)
            if ns.InterfaceAudio then ns.InterfaceAudio.Play(value and "on" or "off") end
        end
    end)
    row._duelsInterfaceSoundSilent=true
    row:SetScript("OnEnter", ToggleEnter)
    row:SetScript("OnLeave", ToggleLeave)
    Widgets.PressFeedback(row, row.hover)
    ns.Tooltips.Bind(row, function()
        return {
            title = RowText(row,label),
            detail = RowText(row,row.available and description or
                (row.unavailableReason or description)),
            anchor = "RIGHT",
        }
    end)
    -- Layout changes only the presentation; the toggle remains the same
    -- full-row click target, SavedVariables owner and animation.
    function row:LayoutForWidth(width, compact, fullWidth)
        -- other UI addons-like dense compact rows: title and toggle are always
        -- visible, while its full explanation remains available on hover.
        self:SetHeight(compact and (self.optionsDense and 30 or 28) or 54)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", self, "TOPLEFT", 1, compact and -6 or -7)
        self.name:SetWidth(math.max(70, width - (compact and 78 or 105)))
        self.description:ClearAllPoints()
        self.description:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -3)
        self.description:SetWidth(math.max(70, width - 105))
        self.description:SetHeight(29)
        self.description:SetShown(not compact)
    end
    row:RefreshColors()
    row:SetModified(false)
    return row
end
 

-- One interactive-state owner for all addon buttons, based on other UI addons's
-- short mouse-depth response. Uses our ONE Motion driver (event-driven only).
-- Hover/selected layers are owned by the caller; this creates a separate
-- temporary gold sheen for press/release so selected state never flickers.
function Widgets.PressFeedback(button, hover, opts)
    if not button or button._duelsPressBound then return end
    opts = opts or {}
    button._duelsPressBound = true
    if ns.InterfaceAudio then ns.InterfaceAudio.Bind(button) end
    local painted
    local flash={alpha=0}
    function flash:GetAlpha()return self.alpha end
    function flash:SetAlpha(v)
        self.alpha=math.max(0,math.min(1,v or 0))
        if not painted and self.alpha>0 then
            painted=opts.flashFactory and opts.flashFactory() or
                Style.SkinMask(button,C.gold,"shine","OVERLAY",-1,opts.corner or 9,opts.inset or 2)
        end
        if painted then painted:SetAlpha(self.alpha) end
    end
    button._duelsPressFlash = flash
    local down = false
    -- Optional physical feedback belongs to the existing press lifecycle.
    local pressKey,pressAmount={},0
    local function Reduced()
        return ns.Settings and ns.Settings.Get("reduceMotion")==true
    end
    local function PaintPress(_,amount)
        pressAmount=Reduced() and 0 or amount
        if opts.pressVisual then opts.pressVisual(pressAmount) end
    end
    local function ResetPress()
        if not opts.pressVisual then return end
        Motion.Stop(pressKey)
        PaintPress(nil,0)
    end
    local function Compress()
        if not opts.pressVisual then return end
        if Reduced() then ResetPress();return end
        Motion.Value(pressKey,pressAmount,1,.075,PaintPress)
    end
    local function Release()
        if not opts.pressVisual then return end
        if Reduced() or math.abs(pressAmount)<.001 then ResetPress();return end
        local from=pressAmount
        Motion.Value(pressKey,0,1,.19,function(_,phase)
            -- A soft, bounded rebound; always lands exactly at zero.
            PaintPress(nil,from*(1-phase)*math.cos(phase*math.pi*1.25))
        end)
    end
    local function Enabled(self)
        return self.available ~= false and
            (not self.IsEnabled or self:IsEnabled())
    end
    button:HookScript("OnMouseDown", function(self, mouse)
        if mouse ~= "LeftButton" or not Enabled(self) then return end
        down = true
        Compress()
        Motion.Stop(flash, opts.downAlpha or 0.44)
        if hover then Motion.Fade(hover, opts.downHover or 0.40, 0.06) end
    end)
    button:HookScript("OnMouseUp", function(self, mouse)
        if mouse ~= "LeftButton" then return end
        if down then Release() end
        down = false
        Motion.Fade(flash, 0, Motion.Duration("normal"))
        if hover then
            local over = Enabled(self) and self.IsMouseOver and self:IsMouseOver()
            Motion.Fade(hover, over and (opts.hoverAlpha or 0.24) or 0,
                Motion.Duration("quick"))
        end
    end)
    button:HookScript("OnClick", function(self, mouse)
        if mouse ~= "LeftButton" or not Enabled(self) or
            (self.IsVisible and not self:IsVisible()) then return end
        -- A brief release glint is visible AFTER the completed click. A
        -- distinct highlight persists only where selection owns it.
        Motion.Stop(flash, opts.clickAlpha or 0.50)
        Motion.Fade(flash, 0, Motion.Duration("gentle"))
    end)
    button:HookScript("OnLeave", function()
        if down then
            down = false
            Release()
            Motion.Fade(flash, 0, Motion.Duration("quick"))
        end
    end)
    button:HookScript("OnHide", function()
        down = false
        ResetPress()
        Motion.Stop(flash, 0)
        if hover then Motion.Stop(hover, 0) end
    end)
    if opts.pressVisual then
        button:HookScript("OnDisable",function()
            down=false
            ResetPress()
            Motion.Stop(flash,0)
            if hover then Motion.Stop(hover,0) end
        end)
    end
end

-- A light-weight universal reset affordance for future non-toggle widgets.
function Widgets.AttachModified(row, anchor, onReset)
    local dot = Style.Text(row, "•", 14, C.gold)
    dot:SetPoint("RIGHT", row.name, "LEFT", -5, 0)
    dot:Hide()
    local reset = CreateFrame("Button", nil, row)
    reset:SetSize(19, 19)
    reset:SetPoint("RIGHT", anchor, "LEFT", -10, 0)
    reset:RegisterForClicks("LeftButtonUp")
    local tex = reset:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(reset)
    tex:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Controls\\reset.tga")
    Chrome.Sharp(tex)
    reset:SetScript("OnClick", function()
        if row.available and onReset then
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("confirm") end
            onReset()
        end
    end)
    ns.Tooltips.Bind(reset, function()
        return {title=RowFormat(row,"Reset %s",row.name:GetText() or RowText(row,"setting")),
            detail=RowText(row,"Restore the default value for this setting."),anchor="RIGHT"}
    end)
    reset:Hide()
    row.modDot, row.resetButton, row.resetIcon = dot, reset, tex
    function row:SetModified(changed)
        self.modified = changed and true or false
        dot:SetShown(self.modified)
        reset:SetShown(self.modified)
        reset:SetEnabled(self.modified and self.available)
        reset:SetAlpha(self.available and 1 or 0.4)
    end
    row:SetModified(false)
end

local openChoicePopup
local choiceCounter = 0
local clickCatcher
function Widgets.CloseChoices()
    if openChoicePopup then openChoicePopup:Hide(); openChoicePopup = nil end
    if clickCatcher then clickCatcher:Hide() end
end
function Widgets.CloseChoicesFor(anchor)
    if openChoicePopup and openChoicePopup._duelsAnchor==anchor then Widgets.CloseChoices() end
end
local function ChoiceCatcher(owner,strata)
    local parent=owner or ns.Window.frame
    if not clickCatcher then
        clickCatcher=CreateFrame("Button",nil,parent)
        clickCatcher:EnableMouse(true)
        clickCatcher:SetScript("OnMouseDown",Widgets.CloseChoices)
        clickCatcher:Hide()
    end
    clickCatcher:SetParent(parent)
    clickCatcher:ClearAllPoints()
    clickCatcher:SetAllPoints(parent)
    clickCatcher:SetFrameStrata(strata or parent:GetFrameStrata())
    clickCatcher:SetFrameLevel(parent:GetFrameLevel()+54)
    return clickCatcher
end

-- Search-derived glass chrome for every standard closed choice field.
-- State is visual only: existing popup and setting owners remain in charge.
function Widgets.GlassChoiceField(control,opts)
    local plate=Style.Plate(control,"glassDropdownPanel",{cornerX=20,cornerY=9,layer="BACKGROUND",sublevel=1})
    local hover,press={alpha=0},{alpha=0}
    local opened=false
    local function Paint()
        local h,p=hover.alpha,press.alpha
        if not control:IsEnabled() then
            plate:SetTint(.60,.60,.60)
        elseif opened then
            plate:SetTint(1,.90,.77)
        else
            local light=.78+.22*math.min(1,h*4)
            plate:SetTint(light,light*(1-.09*p),light*(1-.16*p))
        end
    end
    local function Bind(channel)
        function channel:GetAlpha()return self.alpha end
        function channel:SetAlpha(value)
            self.alpha=math.max(0,math.min(1,value or 0))
            Paint()
        end
    end
    Bind(hover);Bind(press)
    function control:SetChoiceOpen(value)
        opened=value==true
        Paint()
    end
    local arrow=control:CreateTexture(nil,"ARTWORK")
    arrow:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Header\\FoldDown.png")
    arrow:SetSize(17,17)
    arrow:SetPoint("RIGHT",control,"RIGHT",-7,0)
    Chrome.Sharp(arrow)
    control.arrow=arrow
    local feedback={}
    for k,v in pairs(opts or {}) do feedback[k]=v end
    feedback.flashFactory=function()return press end
    control:SetScript("OnEnter",function()
        if control:IsEnabled() then Motion.Fade(hover,feedback.hoverAlpha or .24,Motion.Duration("quick")) end
    end)
    control:SetScript("OnLeave",function()
        Motion.Fade(hover,0,Motion.Duration("quick"))
    end)
    Widgets.PressFeedback(control,hover,feedback)
    local function Reset()
        opened=false
        Motion.Stop(hover,0)
        if control._duelsPressFlash then Motion.Stop(control._duelsPressFlash,0) end
        Paint()
    end
    control:HookScript("OnDisable",Reset)
    control:HookScript("OnEnable",Paint)
    control:HookScript("OnHide",Reset)
    Paint()
    return plate
end

-- Selection and transient hover share the search's existing burgundy plate.
-- The check is independent so hovered but unselected rows stay unambiguous.
function Widgets.GlassChoiceItem(button)
    local selection,flash=Style.GlassDropdownSelection(button)
    local selected,over=false,false
    local mark=button:CreateTexture(nil,"OVERLAY")
    mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    mark:SetVertexColor(unpack(C.pale))
    mark:SetSize(15,15);mark:SetPoint("RIGHT",button,"RIGHT",-7,0)
    mark:Hide()
    local line=button:CreateTexture(nil,"ARTWORK")
    line:SetColorTexture(.74,.67,.59,.12)
    line:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",8,0)
    line:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-8,0)
    line:SetHeight(1)
    local function Paint()
        selection:SetAlpha(selected and 1 or (over and .65 or 0))
        mark:SetShown(selected)
    end
    local state={}
    function state:SetSelected(value)
        selected=value==true
        over=false
        Paint()
    end
    button:SetScript("OnEnter",function()
        if button:IsEnabled() then over=true;Paint() end
    end)
    button:SetScript("OnLeave",function()over=false;Paint()end)
    button:HookScript("OnHide",function()over=false;Paint()end)
    Widgets.PressFeedback(button,nil,{flashFactory=function()return flash end})
    return state
end

-- Reuse the exact Options dropdown plate, arrow and motion in War Games
-- without adding another style or a second scrolling engine.
function Widgets.ChoiceControl(parent, width, opts)
    opts = opts or {}
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(width or 226, 30)
    control:RegisterForClicks("LeftButtonUp")
    local valueText = Style.Text(control, "", opts.fontSize or 12, C.text)
    valueText:SetPoint("LEFT", control, "LEFT", 9, 0)
    valueText:SetPoint("RIGHT", control, "RIGHT", -25, 0)
    valueText:SetJustifyH("LEFT")
    valueText:SetWordWrap(false)
    Widgets.GlassChoiceField(control,opts.feedback)
    control.label = valueText
    return control, valueText
end

-- One shared popup for transient picks such as an arena or Battle.net
-- captain. Looks and scrolls like the Options > Interface font menu.
-- Rows may carry an optional boolean .online; unknown shows no indicator.
-- Reserve the scrollbar gutter only while the virtual list overflows.
-- Reuse the Options skin and drag owner, but keep the rail inside the glass.
local function ChoicePopupInset(count,visible)
    return count>visible and 21 or 6
end
local function ChoicePopupScrollBar(popup,metrics,setOffset)
    local bar=Widgets.ScrollBar(popup,metrics,setOffset,{command=true})
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-3,-6)
    bar:SetPoint("BOTTOMRIGHT",popup,"BOTTOMRIGHT",-3,6)
    return bar
end

local warChoiceMenu
function Widgets.OpenChoices(anchor, choices, selected, onChoose, owner, presentation)
    if not anchor or type(choices) ~= "table" or
        type(onChoose) ~= "function" then return end
    if not warChoiceMenu then
        choiceCounter = choiceCounter + 1
        local name = "DuelsReimaginedChoicePopup" .. choiceCounter
        local popup = CreateFrame("Frame", name, ns.Window.frame)
        if type(UISpecialFrames) == "table" then
            table.insert(UISpecialFrames, name)
        end
        popup:SetFrameLevel(ns.Window.frame:GetFrameLevel()+55)
        popup:SetSize(274, 229)
        popup:SetClampedToScreen(true)
        popup:EnableMouse(true)
        popup:EnableMouseWheel(true)
        Style.GlassDropdownPanel(popup,{compact=true})
        local rowHeight, visible = 31, 7
        local entries, offset = {}, 0
        local options, selectedKey, callback, currentAnchor = {}, nil, nil, nil
        local scrollbar, actionMenu, title, rule, separator

        local function Render()
            local n = #options
            offset = math.max(0, math.min(offset, math.max(0, n-visible)))
            local inset=ChoicePopupInset(n,visible)
            for i, row in ipairs(entries) do
                local y=-6-(i-1)*rowHeight-(actionMenu and (34+(i>=5 and 6 or 0)) or 0)
                row.button:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-inset,y)
                local option = options[offset+i]
                row.button:SetShown(option ~= nil)
                if option then
                    row.option = option
                    row.label:SetText(option.label or "")
                    row.label:SetTextColor(unpack(option.key == selectedKey
                        and C.pale or C.text))
                    row.glass:SetSelected(not actionMenu and option.key==selectedKey)
                    local status = option.online
                    row.dot:SetShown(not actionMenu and type(status) == "boolean")
                    if type(status) == "boolean" then
                        if status then row.dot:SetColorTexture(0.31, 0.83, 0.38)
                        else row.dot:SetColorTexture(0.82, 0.30, 0.30) end
                    end
                    row.button:SetEnabled(not option.disabled)
                    row.button:SetAlpha(option.disabled and 0.48 or 1)
                else
                    row.option = nil
                    row.glass:SetSelected(false)
                end
            end
            popup:SetHeight(12+math.max(1,math.min(visible,n))*rowHeight+(actionMenu and 40 or 0))
            if scrollbar then
                scrollbar:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-3,actionMenu and -40 or -6)
                scrollbar:Refresh()
            end
        end

        for i=1,visible do
            local button = CreateFrame("Button", nil, popup)
            button:SetHeight(29)
            button:SetPoint("TOPLEFT",popup,"TOPLEFT",6,-6-(i-1)*rowHeight)
            button:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-6,-6-(i-1)*rowHeight)
            button:RegisterForClicks("LeftButtonUp")
            local dot = button:CreateTexture(nil, "ARTWORK")
            dot:SetSize(8,8)
            dot:SetPoint("LEFT",button,"LEFT",7,0)
            dot:Hide()
            local label = Style.Text(button,"",12,C.text)
            label:SetPoint("LEFT",dot,"RIGHT",8,0)
            label:SetPoint("RIGHT",button,"RIGHT",-6,0)
            label:SetWordWrap(false)
            local glass=Widgets.GlassChoiceItem(button)
            button:SetScript("OnClick",function()
                local option=options[offset+i]
                if not option or option.disabled then return end
                local fn=callback
                Widgets.CloseChoices()
                if fn then fn(option.key) end
            end)
            button:EnableMouseWheel(true)
            button:SetScript("OnMouseWheel",function(_, delta)
                local handler=popup:GetScript("OnMouseWheel")
                if handler then handler(popup,delta) end
            end)
            ns.Tooltips.Bind(button,function()
                local option=options[offset+i]
                if not option then return end
                local detail=option.detail
                if type(option.online)=="boolean" then
                    local service=option.onlineSource or "Battle.net"
                    detail=(option.online and "Online" or "Offline") ..
                        " ("..service..")"
                end
                return { title=option.label or "Selection",
                         detail=detail or "Choose this option.",
                         anchor="LEFT" }
            end)
            entries[i]={button=button,label=label,dot=dot,glass=glass}
        end
        popup:SetScript("OnMouseWheel",function(_, delta)
            local n=#options
            offset=math.max(0,math.min(math.max(0,n-visible),
                offset-(delta>0 and 2 or -2)))
            Render()
        end)
        scrollbar=ChoicePopupScrollBar(popup,function()
            local n=#options
            return math.min(visible,n)*rowHeight,n*rowHeight,offset*rowHeight
        end,function(value)
            offset=math.max(0,math.min(math.max(0,#options-visible),
                math.floor(value/rowHeight+0.5)))
            Render()
        end)
        popup:SetScript("OnHide",function()
            if openChoicePopup==popup then openChoicePopup=nil end
            if clickCatcher then clickCatcher:Hide() end
            if currentAnchor and currentAnchor.SetChoiceOpen then currentAnchor:SetChoiceOpen(false) end
            currentAnchor=nil
            popup._duelsAnchor=nil
            Motion.Stop(popup,1)
        end)
        function popup:Open(target, list, key, action, owner, presentation)
            if currentAnchor==target and popup:IsShown() then
                Widgets.CloseChoices()
                return
            end
            Widgets.CloseChoices()
            local host=owner or ns.Window.frame
            popup:SetParent(host)
            actionMenu=presentation=="launcher"
            local strata=actionMenu and "FULLSCREEN_DIALOG" or host:GetFrameStrata()
            popup:SetFrameStrata(strata)
            popup:SetFrameLevel(host:GetFrameLevel()+55)
            popup:SetWidth(actionMenu and 244 or 274)
            if actionMenu and not title then
                title=Style.Text(popup,"Duels Reimagined",15,C.pale)
                title:SetPoint("TOPLEFT",popup,"TOPLEFT",12,-8)
                title:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-12,-8)
                title:SetHeight(25)
                rule=Style.Fill(popup,C.goldDim,"ARTWORK")
                rule:ClearAllPoints()
                rule:SetPoint("TOPLEFT",popup,"TOPLEFT",12,-35)
                rule:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-12,-35)
                rule:SetHeight(1)
                separator=Style.Fill(popup,C.goldDim,"ARTWORK")
                separator:ClearAllPoints()
                separator:SetHeight(1)
                separator:SetAlpha(.6)
            end
            if title then
                title:SetShown(actionMenu);rule:SetShown(actionMenu);separator:SetShown(actionMenu)
                separator:ClearAllPoints()
                separator:SetPoint("TOPLEFT",popup,"TOPLEFT",12,-(42+4*rowHeight))
                separator:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-12,-(42+4*rowHeight))
            end
            for i,row in ipairs(entries) do
                local y=-6-(i-1)*rowHeight-(actionMenu and (34+(i>=5 and 6 or 0)) or 0)
                row.button:ClearAllPoints()
                row.button:SetPoint("TOPLEFT",popup,"TOPLEFT",6,y)
                row.button:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-ChoicePopupInset(#list,visible),y)
                row.label:ClearAllPoints()
                if actionMenu then row.label:SetPoint("LEFT",row.button,"LEFT",6,0)
                else row.label:SetPoint("LEFT",row.dot,"RIGHT",8,0) end
                Style.SetRegisteredFontSize(row.label,actionMenu and 14 or 12)
                row.label:SetPoint("RIGHT",row.button,"RIGHT",actionMenu and -6 or -25,0)
            end
            options=list
            selectedKey=key
            callback=action
            currentAnchor=target
            popup._duelsAnchor=target
            offset=0
            Render()
            popup:ClearAllPoints()
            local bottom=target:GetBottom()
            local right=target:GetRight()
            local limit=host:GetRight()
            local rightAlign=not right or not limit or right+15>limit-popup:GetWidth()
            if bottom and bottom<popup:GetHeight()+16 then
                popup:SetPoint(rightAlign and "BOTTOMRIGHT" or "BOTTOMLEFT",
                    target,rightAlign and "TOPRIGHT" or "TOPLEFT",0,4)
            else
                popup:SetPoint(rightAlign and "TOPRIGHT" or "TOPLEFT",
                    target,rightAlign and "BOTTOMRIGHT" or "BOTTOMLEFT",0,-4)
            end
            openChoicePopup=popup
            ChoiceCatcher(host,strata):Show()
            popup:Show()
            if target.SetChoiceOpen then target:SetChoiceOpen(true) end
            if actionMenu then
                popup:SetAlpha(0)
                Motion.Fade(popup,1,.14)
            end
        end
        warChoiceMenu=popup
        popup:Hide()
        if ns.Controller then ns.Controller.RegisterWindow(popup) end
    end
    warChoiceMenu:Open(anchor,choices,selected,onChoose,owner,presentation)
end


-- One flag picker for the main header and Handbook. It participates in the
-- existing choice-popup/catcher lifecycle; no second modal or keyboard owner.
do
    local popup
    local atlas="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\LanguageFlags.tga"
    local relief="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\LanguagePickerArt.tga"
    local function Art(t,x,y,w,h)
        t:SetTexture(relief)
        t:SetTexCoord((x+.5)/128,(x+w-.5)/128,(y+.5)/128,(y+h-.5)/128)
        if Chrome and Chrome.Sharp then Chrome.Sharp(t) end
    end
    local function Flag(b,choice)
        local t=b.flag
        if b.command then
            local width
            if choice.key=="auto" then
                Style.RecordsCommandGlobe(t)
                width=15
            else
                local x,y=(choice.cell%4)*64,math.floor(choice.cell/4)*64
                t:SetTexture(atlas)
                t:SetTexCoord((x+6.5)/256,(x+57.5)/256,(y+16.5)/256,(y+47.5)/256)
                width=20
                t:SetSize(width,width*31/51)
            end
            -- Center the combined visible icon + dropdown cue. Recompute
            -- when switching from automatic language to a wider flag.
            local gap,arrowWidth=5,8
            t:ClearAllPoints()
            t:SetPoint("CENTER",b,"CENTER",-(gap+arrowWidth)/2,0)
            b.commandArrow:ClearAllPoints()
            b.commandArrow:SetPoint("CENTER",b,"CENTER",(width+gap)/2,0)
            if Chrome and Chrome.Sharp then Chrome.Sharp(t) end
            return
        end
        if choice.key=="auto" then
            -- The original globe and laurel plaque is independent artwork.
            Art(t,0,64,76,40)
            t:SetSize(b.faceW,math.min(b.faceH,b.faceW*40/76))
            b.bezel:Hide()
        else
            local x,y=(choice.cell%4)*64,math.floor(choice.cell/4)*64
            t:SetTexture(atlas)
            -- Sample only the national flag face, not the old flat bezel.
            t:SetTexCoord((x+6.5)/256,(x+57.5)/256,(y+16.5)/256,(y+47.5)/256)
            t:SetSize(b.faceW*.82,b.faceH*.72)
            b.bezel:Show()
        end
        if Chrome and Chrome.Sharp then Chrome.Sharp(t) end
    end
    local function Allowed(owner)
        if not owner or not owner:IsVisible() then return false end
        if type(InCombatLockdown)=="function" then
            local ok,v=pcall(InCombatLockdown)
            if not ok then return false end
            if ns.RuntimeSafety then v=ns.RuntimeSafety.Plain(v,nil,"boolean") end
            if v~=false then return false end
        end
        return true
    end
    local function Tooltip(scope,choice,button)
        local L=ns.Localization
        local language=choice.key
        local automatic=language=="auto"
        if automatic then language=scope=="main" and L.GetClientLocale() or L.GetLocale() end
        local Text=scope=="handbook" and L.HandbookText or L.Text
        local title=automatic and Text(scope=="main" and "Follow game language" or "Follow addon language") or choice.name
        local detail=automatic and L.GetChoice(language).name or ""
        local status=L.CatalogStatus(language)
        if status=="missing" then
            detail=detail..(detail~="" and "\n" or "")..Text("Translation not yet available. English fallback.")
        elseif status=="partial" then
            detail=detail..(detail~="" and "\n" or "")..Text("Translation coverage not yet verified.")
        end
        if scope=="main" and button and L.HasPendingLanguage() then
            detail=detail..(detail~="" and "\n" or "")..Text("Use Reload UI to apply the selected language.")
        elseif scope=="main" and not button then
            detail=detail..(detail~="" and "\n" or "")..Text("Use Reload UI after changing language.")
        end
        return {title=title,detail=detail,outsideWindow=true}
    end
    local function Tile(parent,w,h,flagW,flagH,command)
        local b=CreateFrame("Button",nil,parent)
        b:SetSize(w,h);b:RegisterForClicks("LeftButtonUp")
        -- Only the closed main-header picker uses the new shared face.
        -- The handbook and choice grid retain their own existing style.
        if command then
            b.command=true
            b.flag=b:CreateTexture(nil,"ARTWORK",nil,2)
            local arrow=b:CreateTexture(nil,"ARTWORK",nil,2)
            Style.RecordsCommandGlyph(arrow,"FoldDown",8)
            b.commandArrow=arrow
            if Chrome and Chrome.Sharp then Chrome.Sharp(arrow) end
            local hover,chosen,flash=Style.RecordsCompactButton(b,"language")
            b.selected,b.hover=chosen,hover
            b:HookScript("OnEnter",function() Motion.Fade(hover,.55,Motion.Duration("quick")) end)
            b:HookScript("OnLeave",function() Motion.Fade(hover,0,Motion.Duration("gentle")) end)
            Widgets.PressFeedback(b,hover,{hoverAlpha=.55,clickAlpha=.65,
                flashFactory=function() return flash end})
            return b
        end
        -- Concept-derived metal bezel, live flag image and independent
        -- illumination are layered on a native clickable button.
        b.faceW,b.faceH=flagW,flagH
        b.flag=b:CreateTexture(nil,"ARTWORK",nil,2)
        b.flag:SetPoint("CENTER")
        b.bezel=b:CreateTexture(nil,"ARTWORK",nil,3)
        Art(b.bezel,64,0,60,42)
        b.bezel:SetSize(flagW,flagH);b.bezel:SetPoint("CENTER")
        local function Light(layer)
            local tex=b:CreateTexture(nil,"OVERLAY",nil,layer)
            Art(tex,64,0,60,42)
            tex:SetSize(flagW,flagH);tex:SetPoint("CENTER")
            if tex.SetBlendMode then tex:SetBlendMode("ADD") end
            if tex.SetVertexColor then tex:SetVertexColor(1,.72,.28,1) end
            local state={alpha=0}
            function state:SetAlpha(v) self.alpha=v;tex:SetAlpha(v) end
            function state:GetAlpha()return self.alpha end
            state:SetAlpha(0)
            return state
        end
        b.selected=Light(3);b.hover=Light(4)
        Widgets.PressFeedback(b,b.hover,{hoverAlpha=.38,clickAlpha=.65,
            flashFactory=function()return Light(5)end})
        return b
    end
    local function Build(owner)
        choiceCounter=choiceCounter+1
        local name="DuelsReimaginedChoicePopup"..choiceCounter
        local p=CreateFrame("Frame",name,owner)
        p:SetSize(284,202);p:SetClampedToScreen(true);p:EnableMouse(true);p:Hide()
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,name) end
        -- A dedicated nine-slice of the approved sculpted frame; the
        -- material, emblems and buttons remain independently positioned.
        local body=p:CreateTexture(nil,"BACKGROUND")
        Art(body,80,68,24,24)
        body:SetPoint("TOPLEFT",p,"TOPLEFT",8,-8)
        body:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-8,8)
        Style.Plate(p,"languageShell",{corner=24,center=false,layer="BORDER",sublevel=4})
        for _,edge in ipairs({"TOP","BOTTOM"})do
            local gem=p:CreateTexture(nil,"ARTWORK",nil,1)
            Art(gem,edge=="TOP" and 64 or 96,44,30,20)
            gem:SetSize(30,20)
            gem:SetPoint(edge,p,edge,0,edge=="TOP" and 4 or -4)
        end
        p.tiles={}
        for i,choice in ipairs(ns.Localization.GetChoices()) do
            local automatic=choice.key=="auto"
            local b=automatic and Tile(p,78,42,76,40) or Tile(p,58,40,56,39)
            if automatic then
                b:SetPoint("BOTTOM",p,"BOTTOM",0,10)
                for _,side in ipairs({-1,1})do
                    local line=p:CreateTexture(nil,"ARTWORK")
                    Art(line,0,104,66,12)
                    if side==1 then line:SetTexCoord(65.5/128,.5/128,104.5/128,115.5/128) end
                    line:SetSize(66,12)
                    line:SetPoint("BOTTOM",p,"BOTTOM",side*80,24)
                end
            else
                b:SetPoint("TOPLEFT",p,"TOPLEFT",17+((i-1)%4)*64,-15-math.floor((i-1)/4)*43)
            end
            Flag(b,choice)
            b:SetScript("OnClick",function()
                local anchor=p._duelsAnchor
                if not anchor or not Allowed(p.owner) then Widgets.CloseChoices();return end
                local scope,changed=p.scope,p.changed
                Widgets.CloseChoices()
                if ns.Localization.SetPreference(scope,choice.key) then
                    anchor.Refresh()
                    if changed then changed() end
                end
            end)
            if ns.Tooltips then ns.Tooltips.Bind(b,function()
                return p.scope and Tooltip(p.scope,choice,false)
            end) end
            p.tiles[i]={button=b,choice=choice}
        end
        p:SetScript("OnHide",function()
            p:UnregisterAllEvents()
            if openChoicePopup==p then openChoicePopup=nil end
            if clickCatcher then clickCatcher:Hide() end
            for _,tile in ipairs(p.tiles) do
                Motion.Stop(tile.button.hover,0)
                if ns.Tooltips then ns.Tooltips.Hide(tile.button,true) end
            end
            p._duelsAnchor,p.scope,p.owner,p.changed=nil,nil,nil,nil
        end)
        p:SetScript("OnEvent",function()Widgets.CloseChoices()end)
        if ns.Controller then ns.Controller.RegisterWindow(p) end
        return p
    end
    function Widgets.LanguageSelector(parent,owner,scope,onChange,beforeOpen)
        if not ns.Localization then return nil end
        local b=scope=="handbook" and Tile(parent,54,32,48,32) or Tile(parent,54,32,43,29,scope=="main")
        -- The closed button is a flag only, without letters or a label.
        function b.Refresh()
            Flag(b,ns.Localization.GetChoice(ns.Localization.GetPreference(scope)))
        end
        b:SetScript("OnClick",function()
            if not Allowed(owner) then return end
            if popup and popup:IsShown() and popup._duelsAnchor==b then Widgets.CloseChoices();return end
            if beforeOpen and beforeOpen()==false then return end
            Widgets.CloseChoices()
            if ns.Tooltips then ns.Tooltips.Hide(nil,true) end
            if not popup then popup=Build(owner) end
            local p=popup
            p:SetParent(owner);p:SetFrameStrata("FULLSCREEN_DIALOG");p:SetFrameLevel(owner:GetFrameLevel()+55)
            p._duelsAnchor,p.scope,p.owner,p.changed=b,scope,owner,onChange
            p:ClearAllPoints();p:SetPoint("TOPRIGHT",b,"BOTTOMRIGHT",0,-8)
            local current=ns.Localization.GetPreference(scope)
            for _,tile in ipairs(p.tiles) do tile.button.selected:SetAlpha(tile.choice.key==current and .90 or 0) end
            openChoicePopup=p
            ChoiceCatcher(owner,"FULLSCREEN_DIALOG"):Show()
            p:RegisterEvent("PLAYER_REGEN_DISABLED");p:Show()
        end)
        b:HookScript("OnShow",b.Refresh)
        owner:HookScript("OnShow",b.Refresh)
        b:HookScript("OnHide",function()Widgets.CloseChoicesFor(b)end)
        owner:HookScript("OnHide",function()Widgets.CloseChoicesFor(b)end)
        if ns.Tooltips then ns.Tooltips.Bind(b,function()
            return Tooltip(scope,ns.Localization.GetChoice(ns.Localization.GetPreference(scope)),true)
        end) end
        b.Refresh()
        return b
    end
end

-- Compact launcher presentation; shares the existing modal choice owner,
-- catcher, controller registration, anchor cleanup and Escape handling.
do
    local menu
    local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
    local function At(f,p,x,y,w,h)
        f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
    end
    local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\QuickActionGlyphs.png"
    local goldTitle={1,.84,.42,1}
    local cells={INV_Misc_Book_07=0,INV_Misc_Book_09=1,Ability_DualWield=2,INV_Scroll_03=3,INV_Misc_Trophy_01=4,INV_Misc_Gear_01=5}
    local function Glyph(texture,cell)
        texture:SetTexture(ART)
        local x,y=(cell%8)*32,math.floor(cell/8)*32
        texture:SetTexCoord((x+1)/256,(x+31)/256,(y+1)/64,(y+31)/64)
        if Chrome and Chrome.Sharp then Chrome.Sharp(texture) end
    end
    -- Text-free, independently extracted components of the approved menu.
    -- Fixed-width caps and variable-height rails, never a scaled screenshot.
    local SURFACE="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\QuickActionSurfaces.png"
    local function Slice(t,x,y,w,h)
        t:SetTexture(SURFACE)
        t:SetTexCoord((x+.5)/256,(x+w-.5)/256,(y+.5)/256,(y+h-.5)/256)
    end
    local function Affordance(b,hover)
        local r=b.row
        if not r then return end
        local star=r.canFavorite and (r.favorite or hover)
        b.star.glyph:SetAlpha(star and 1 or 0)
        b.arrow:SetShown(not star)
    end
    local headings={recommended="Recommended Now",favorites="Favorites",shortcuts="Quick Access",recent="Recently Visited"}
    local function Build(host)
        choiceCounter=choiceCounter+1
        local name="DuelsReimaginedChoicePopup"..choiceCounter
        local p=CreateFrame("Frame",name,host);p:Hide()
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,name) end
        p:SetClampedToScreen(true);p:EnableMouse(true)
        p.body=p:CreateTexture(nil,"BACKGROUND")
        p.body:SetColorTexture(.048,.043,.034,1)
        p.top=p:CreateTexture(nil,"BACKGROUND",nil,1);Slice(p.top,0,0,256,64)
        p.bottom=p:CreateTexture(nil,"BACKGROUND",nil,1);Slice(p.bottom,0,68,256,20)
        p.left=p:CreateTexture(nil,"BACKGROUND",nil,1);Slice(p.left,0,92,12,24)
        p.right=p:CreateTexture(nil,"BACKGROUND",nil,1);Slice(p.right,16,92,12,24)
        local emblem=p:CreateTexture(nil,"ARTWORK");Glyph(emblem,6)
        At(emblem,p,56,18,37,37)
        p.title=Style.Text(p,L("Quick Actions"),21,goldTitle)
        p.title:SetJustifyH("LEFT");p.title:SetWordWrap(false)
        At(p.title,p,98,19,161,33);Style.ConstrainText(p.title,161,33,12)
        p.headers={}
        for _,k in ipairs({"recommended","favorites","shortcuts","recent"})do
            local h=CreateFrame("Frame",nil,p);h:Hide()
            h.label=Style.Text(h,L(headings[k]),15,goldTitle);h.label:SetJustifyH("CENTER")
            h.label:SetWordWrap(false)
            local emblemCell=k=="favorites" and 7 or k=="shortcuts" and 10
            if emblemCell then
                h.emblem=h:CreateTexture(nil,"ARTWORK");Glyph(h.emblem,emblemCell)
                At(h.emblem,h,84,0,22,22)
                h.label:SetJustifyH("LEFT")
                At(h.label,h,110,0,100,23);Style.ConstrainText(h.label,100,23,10)
            else
                At(h.label,h,52,0,152,23);Style.ConstrainText(h.label,152,23,10)
            end
            for _,x in ipairs({0,212})do
                local line=h:CreateTexture(nil,"ARTWORK");line:SetColorTexture(.67,.46,.22,.85)
                At(line,h,x,11,44,1)
            end
            p.headers[k]=h
        end
        p.rows={}
        for i=1,8 do
            local b=CreateFrame("Button",nil,p);b:Hide();b:RegisterForClicks("LeftButtonUp")
            b.surface=b:CreateTexture(nil,"BACKGROUND")
            b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexCoord(.07,.93,.07,.93)
            b.label=Style.Text(b,"",16,C.text);b.label:SetWordWrap(false)
            b.detail=Style.Text(b,"",12,C.text);b.detail:SetWordWrap(false)
            b.arrow=b:CreateTexture(nil,"ARTWORK");Glyph(b.arrow,8)
            b.glow=Style.Skin(b,C.hover,{corner=7,edge=C.goldDim,shine=.12,shade=.1,alpha=0})
            b.star=CreateFrame("Button",nil,b);b.star:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b.star.glyph=b.star:CreateTexture(nil,"ARTWORK")
            Glyph(b.star.glyph,7);b.star.glyph:SetSize(23,23);b.star.glyph:SetPoint("CENTER")
            local function Hover(on)
                Affordance(b,on)
                Motion.Fade(b.glow,on and .24 or 0,Motion.Duration("quick"))
            end
            b:SetScript("OnEnter",function()Hover(true)end)
            b:SetScript("OnLeave",function()Hover(false)end)
            b.star:SetScript("OnEnter",function()Hover(true)end)
            b.star:SetScript("OnLeave",function()Hover(false)end)
            Widgets.PressFeedback(b,b.glow)
            b:SetScript("OnClick",function()
                local row,provider,anchor=b.row,p.provider,p._duelsAnchor
                if not row or not provider or not provider.Allowed() then Widgets.CloseChoices();return end
                Widgets.CloseChoices()
                if not provider.Open(row) and anchor and ns.Tooltips then
                    ns.Tooltips.Show(anchor,{title=L("Quick Actions"),detail=L("Action no longer available"),outsideWindow=true})
                end
            end)
            b.star:SetScript("OnClick",function(_,mouse)
                if not b.row or not p.provider then return end
                local ok,why=p.provider.Favorite(b.row.key,mouse=="RightButton")
                if ok then p:Render() elseif ns.Tooltips then ns.Tooltips.Show(b.star,{title=L("Favorites"),detail=why}) end
            end)
            if ns.Tooltips then
                ns.Tooltips.Bind(b,function()local row=b.row;return row and {title=row.label,detail=row.detail or L("Open this page.")} end)
                ns.Tooltips.Bind(b.star,function()
                    return {title=L(b.row and b.row.favorite and "Remove favorite" or "Add favorite"),
                        detail=L("Left-click to toggle. Right-click a favorite to move it up.")}
                end)
            end
            p.rows[i]=b
        end
        function p:Render()
            local rows=self.provider.Build()
            local y,last=66,nil
            for _,h in pairs(self.headers)do h:Hide() end
            for i,b in ipairs(self.rows)do
                local row=rows[i];b.row=row
                b:SetShown(row~=nil)
                if row then
                    if row.group~=last then
                        if last then y=y+6 end
                        local h=self.headers[row.group];At(h,self,12,y,256,23);h:Show();y=y+27;last=row.group
                    end
                    local big=row.group=="recommended"
                    local height=big and 48 or 36
                    At(b,self,12,y,256,height)
                    At(b.surface,b,0,0,256,height)
                    Slice(b.surface,0,big and 160 or 120,256,big and 52 or 36)
                    local iconSize=big and 34 or 30
                    At(b.icon,b,8,math.floor((height-iconSize)/2),iconSize,iconSize)
                    Glyph(b.icon,cells[row.icon] or 3)
                    At(b.label,b,48,big and 3 or 4,178,28)
                    b.label:SetText(row.label);Style.ConstrainText(b.label,178,28,10)
                    b.detail:SetShown(big);b.detail:SetText(big and (row.detail or "") or "")
                    At(b.detail,b,48,27,178,17);Style.ConstrainText(b.detail,178,17,9)
                    At(b.star,b,228,0,26,height)
                    b.star:SetShown(row.canFavorite==true)
                    At(b.arrow,b,231,math.floor((height-20)/2),20,20)
                    Affordance(b,false)
                    Motion.Stop(b.glow,0)
                    y=y+height+1
                end
            end
            local height=y+18
            self:SetSize(280,height)
            At(self.body,self,5,62,270,height-78)
            At(self.top,self,0,0,280,64)
            At(self.bottom,self,0,height-20,280,20)
            At(self.left,self,0,64,12,height-84)
            At(self.right,self,268,64,12,height-84)
        end
        p:SetScript("OnHide",function()
            if openChoicePopup==p then openChoicePopup=nil end
            if clickCatcher then clickCatcher:Hide() end
            Motion.Stop(p,1)
            for _,b in ipairs(p.rows)do Motion.Stop(b.glow,0);b.row=nil end
            p.provider=nil;p._duelsAnchor=nil
        end)
        if ns.Controller then ns.Controller.RegisterWindow(p) end
        return p
    end
    function Widgets.OpenSmartLauncher(anchor,provider,host)
        if not anchor or not provider or not provider.Allowed() or not anchor:IsShown() then return end
        if menu and menu:IsShown() and menu._duelsAnchor==anchor then Widgets.CloseChoices();return end
        Widgets.CloseChoices()
        host=host or UIParent
        if not menu then menu=Build(host) end
        menu:SetParent(host);menu:SetFrameStrata("FULLSCREEN_DIALOG");menu:SetFrameLevel(host:GetFrameLevel()+55)
        menu.provider=provider;menu._duelsAnchor=anchor
        menu:Render()
        menu:ClearAllPoints()
        local bottom,right,limit=anchor:GetBottom(),anchor:GetRight(),host:GetRight()
        local align=not right or not limit or right+15>limit-menu:GetWidth()
        if bottom and bottom<menu:GetHeight()+16 then
            menu:SetPoint(align and "BOTTOMRIGHT" or "BOTTOMLEFT",anchor,align and "TOPRIGHT" or "TOPLEFT",0,4)
        else
            menu:SetPoint(align and "TOPRIGHT" or "TOPLEFT",anchor,align and "BOTTOMRIGHT" or "BOTTOMLEFT",0,-4)
        end
        openChoicePopup=menu
        ChoiceCatcher(host,"FULLSCREEN_DIALOG"):Show()
        menu:Show();menu:SetAlpha(0);Motion.Fade(menu,1,.14)
    end
end

-- Calendar uses the same transient-popup owner and click catcher as choices.
-- The caller supplies the calendar/time conversion model, not game data.
local calendarPopup
function Widgets.OpenCalendar(anchor,calendar,value,lead,onChoose,recorded)
    if not anchor or type(onChoose)~="function" or type(calendar)~="table" then return false end
    local selection=recorded and recorded.parts or calendar.CalendarSelection(value,lead)
    local today=recorded and recorded.minimum or calendar.CalendarToday(lead)
    if not selection or not today then return false end
    if calendarPopup and calendarPopup:IsShown() then Widgets.CloseChoices();return true end
    Widgets.CloseChoices()
    if not calendarPopup then
        local host=ns.Window.frame
        local p=CreateFrame("Frame","DuelsReimaginedCalendarPopup",host)
        p:SetSize(334,376);p:SetClampedToScreen(true);p:EnableMouse(true)
        Style.Skin(p,C.nav,{corner=10,edge=C.goldDim,shine=.18,shade=.16})
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedCalendarPopup") end
        local model,selected,minimum,deadline,callback,year,month,mode,historyDates
        local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
        local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
        local months={"January","February","March","April","May","June","July","August","September","October","November","December"}
        local function At(f,x,y,w,h)
            f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
        end
        local function Text(txt,size,x,y,w,h,color)
            local t=Style.Text(p,L(txt),size,color or C.text)
            At(t,x,y,w,h);t:SetJustifyH("CENTER");t:SetJustifyV("MIDDLE");t:SetWordWrap(true);return t
        end
        local function Button(txt,x,y,w,h,primary)
            local b=Style.Action(p,L(txt),"footer",{plate=primary and "hall" or "dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
            At(b,x,y,w,h);return b
        end
        local heading=Text("",16,48,8,238,30,C.pale)
        local prev=Button("<",10,8,32,30)
        local nextMonth=Button(">",292,8,32,30)
        local weekdays={}
        for i,v in ipairs({"Mon","Tue","Wed","Thu","Fri","Sat","Sun"}) do weekdays[i]=Text(v,11,12+(i-1)*44,46,42,18,C.muted) end
        local cells={}
        local render
        for i=1,42 do
            local b=CreateFrame("Button",nil,p)
            b:RegisterForClicks("LeftButtonUp")
            local bg=b:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(b);bg:SetColorTexture(unpack(C.goldDim));bg:SetAlpha(0)
            local hover=b:CreateTexture(nil,"HIGHLIGHT");hover:SetAllPoints(b);hover:SetColorTexture(.8,.65,.35,.18)
            local label=Style.Text(b,"",13,C.text);label:SetAllPoints(b);label:SetJustifyH("CENTER");label:SetJustifyV("MIDDLE")
            local dot=b:CreateTexture(nil,"ARTWORK")
            dot:SetSize(5,5);dot:SetPoint("BOTTOM",b,"BOTTOM",0,1);dot:SetColorTexture(1,.70,.23,1);dot:Hide()
            local cell={button=b,bg=bg,label=label,dot=dot};cells[i]=cell
            b:SetScript("OnClick",function()
                if cell.value==nil or not b:IsEnabled() then return end
                if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
                if historyDates then
                    local action=callback
                    local key=model.CalendarMonth(year,month).first+cell.value-1
                    Widgets.CloseChoices()
                    if action then action(key,"All time") end
                    return
                end
                if mode=="hour" then selected.hour=cell.value;mode="day"
                elseif mode=="minute" then selected.minute=cell.value;mode="day"
                else selected.year,selected.month,selected.day=year,month,cell.value end
                render()
            end)
        end
        local timeLabel=Text("Start time",12,10,250,100,28,C.muted)
        local hour,hourText=Widgets.ChoiceControl(p,78);At(hour,120,250,78,28)
        local minute,minuteText=Widgets.ChoiceControl(p,78);At(minute,218,250,78,28)
        local timeColon=Text(":",15,200,250,16,28)
        local note=Text("",12,10,282,314,42,C.muted)
        local confirm=Button("Confirm date & time",10,334,222,30,true)
        local cancel=Button("Cancel",240,334,84,30,false)
        local presets={}
        for i,entry in ipairs({{"All time","All time"},{"Today","Today (UTC)"},{"Last 7 days","Last 7 days"},{"Last 30 days","Last 30 days"}}) do
            local key=entry[2]
            local b=Button(entry[1],10+(i-1)*79,279,76,28)
            b:SetScript("OnClick",function()
                local action=callback;Widgets.CloseChoices();if action then action(nil,key) end
            end)
            b:Hide();presets[i]=b
        end
        local candidate
        local function MonthKey(y,m,d) return y*10000+m*100+d end
        local function Cell(i,value,active,enabled,x,y,w,h,shown)
            local c=cells[i];c.value=value
            c.button:SetShown(shown)
            c.dot:Hide()
            if shown then
                At(c.button,x,y,w,h)
                c.label:SetText(value~=nil and (mode=="day" and tostring(value) or string.format("%02d",value)) or "")
                c.label:SetTextColor(unpack(active and C.pale or enabled and C.text or C.muted))
                c.bg:SetAlpha(active and .8 or 0)
                c.button:SetEnabled(enabled and value~=nil)
                c.button:SetAlpha(enabled and 1 or .42)
            end
        end
        render=function()
            if not model or not selected then return end
            if not historyDates then minimum=model.CalendarToday(deadline) or minimum end
            local floorKey=MonthKey(minimum.year,minimum.month,minimum.day)
            local validMonth=model.CalendarMonth(year,month)
            if not validMonth then return end
            heading:SetText(mode=="day" and F("%s %d",L(months[month]),year) or L(mode=="hour" and "Select hour" or "Select minute"))
            prev:SetShown(mode=="day");nextMonth:SetShown(mode=="day")
            prev:SetEnabled(year*12+month>minimum.year*12+minimum.month);prev:SetAlpha(year*12+month>minimum.year*12+minimum.month and 1 or .4)
            local upper=historyDates and historyDates.maximum
            local canNext=upper and year*12+month<upper.year*12+upper.month or not upper and (year<2099 or month<12)
            nextMonth:SetEnabled(canNext);nextMonth:SetAlpha(canNext and 1 or .4)
            for _,w in ipairs(weekdays) do w:SetShown(mode=="day") end
            for i=1,42 do
                if mode=="day" then
                    local day=i-validMonth.offset
                    local v=day>=1 and day<=validMonth.days and day or nil
                    local key=historyDates and v and validMonth.first+v-1
                    local enabled=v~=nil and (historyDates and historyDates.counts[key]~=nil or not historyDates and MonthKey(year,month,v)>=floorKey)
                    local active=historyDates and key~=nil and key==historyDates.selected or not historyDates and v~=nil and year==selected.year and month==selected.month and v==selected.day
                    Cell(i,v,active,enabled,
                        12+((i-1)%7)*44,68+math.floor((i-1)/7)*29,42,27,true)
                    cells[i].dot:SetShown(historyDates~=nil and enabled)
                    if historyDates and enabled then cells[i].label:SetTextColor(unpack(C.pale)) end
                else
                    local n=mode=="hour" and 24 or 12
                    local v=i<=n and (mode=="hour" and i-1 or (i-1)*5) or nil
                    local enabled=v~=nil
                    if v~=nil and mode=="hour" and MonthKey(selected.year,selected.month,selected.day)==floorKey then
                        enabled=v>=minimum.hour
                    end
                    if v~=nil and mode=="minute" then
                        enabled=model.ResolveCalendar(selected.year,selected.month,selected.day,selected.hour,v,deadline)~=nil
                    end
                    Cell(i,v,v~=nil and v==(mode=="hour" and selected.hour or selected.minute),enabled,
                        12+((i-1)%6)*52,60+math.floor((i-1)/6)*40,48,34,v~=nil)
                end
            end
            if historyDates then
                note:SetText(L(next(historyDates.counts) and "Gold dots mark recorded duels (UTC)." or "No recorded dates match these filters."))
                return
            end
            hourText:SetText(string.format("%02d",selected.hour));minuteText:SetText(string.format("%02d",selected.minute))
            local why
            candidate,why=model.ResolveCalendar(selected.year,selected.month,selected.day,selected.hour,selected.minute,deadline)
            local times=candidate and model.GetSchedulePreview(candidate,deadline)
            note:SetText(times and F("Local time: %s\nRegistration closes: %s",times.starts,times.closes) or L(why or "Choose a valid local time."))
            confirm:SetEnabled(candidate~=nil and times~=nil);confirm:SetAlpha(candidate and times and 1 or .45)
        end
        local function Shift(n)
            local y,m=year,month+n
            if m<1 then y,m=y-1,12 elseif m>12 then y,m=y+1,1 end
            local upper=historyDates and historyDates.maximum
            if model.CalendarMonth(y,m) and y*12+m>=minimum.year*12+minimum.month
                and (not upper or y*12+m<=upper.year*12+upper.month) then year,month=y,m;render() end
        end
        prev:SetScript("OnClick",function()Shift(-1)end)
        nextMonth:SetScript("OnClick",function()Shift(1)end)
        hour:SetScript("OnClick",function()mode=mode=="hour" and "day" or "hour";render()end)
        minute:SetScript("OnClick",function()mode=mode=="minute" and "day" or "minute";render()end)
        confirm:SetScript("OnClick",function()
            local utc=model.ResolveCalendar(selected.year,selected.month,selected.day,selected.hour,selected.minute,deadline)
            if not utc then render();return end
            local action=callback;Widgets.CloseChoices();if action then action(utc) end
        end)
        cancel:SetScript("OnClick",function()
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("cancel") end
            Widgets.CloseChoices()
        end)
        p:SetScript("OnHide",function()
            if openChoicePopup==p then openChoicePopup=nil end
            if clickCatcher then clickCatcher:Hide() end
            callback=nil;model=nil;selected=nil;candidate=nil;historyDates=nil
            if p:IsShown() then p:Hide() end
        end)
        function p:Open(target,api,parts,lower,leadTime,action,recordedDates)
            model,selected,minimum,deadline,callback=api,parts,lower,leadTime,action
            historyDates=recordedDates
            local history=historyDates~=nil
            self:SetSize(334,history and 350 or 376)
            for _,control in ipairs({timeLabel,timeColon,hour,minute,confirm}) do control:SetShown(not history) end
            for _,control in ipairs(presets) do control:SetShown(history) end
            At(note,10,history and 250 or 282,314,history and 26 or 42)
            At(cancel,240,history and 313 or 334,84,30)
            cancel.label:SetText(L(history and "Close" or "Cancel"))
            self._duelsAnchor=target
            year,month,mode=parts.year,parts.month,"day"
            self:SetFrameStrata(host:GetFrameStrata());self:SetFrameLevel(host:GetFrameLevel()+55)
            self:ClearAllPoints()
            -- Clamp independently of the scroll child; shared dismissal owns its lifetime.
            self:SetPoint("CENTER",host,"CENTER",0,0)
            openChoicePopup=self;ChoiceCatcher(host):Show();self:Show();render()
        end
        p:Hide();calendarPopup=p
        if ns.Controller then ns.Controller.RegisterWindow(p) end
    end
    calendarPopup:Open(anchor,calendar,selection,today,lead,onChoose,recorded)
    return true
end

-- Recorded dates use the existing calendar popup and its dismissal owner.
function Widgets.OpenRecordedDateCalendar(anchor,recorded,onChoose)
    if type(recorded)~="table" or type(recorded.month)~="function" then return false end
    return Widgets.OpenCalendar(anchor,{CalendarMonth=recorded.month},nil,nil,onChoose,recorded)
end

-- Reusable compact picker for SharedMedia fonts, outlines, and later Options.
-- Popup rows scroll rather than opening hundreds of Blizzard dropdown frames.
function Widgets.ChoiceRow(parent, caption, detail, onChoose, onReset, above, fontSamples, grouped)
    local row = CreateFrame("Frame", nil, parent)
    row.sourceCaption,row.sourceDetail=caption,detail
    row:SetHeight(66)
    row.available = true
    row.name = Style.Text(row, caption, 15, C.text)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -9)
    row.description = Style.Text(row, detail, 12, C.muted)
    row.description:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -5)
    row.description:SetPoint("RIGHT", row, "RIGHT", -262, 0)
    row.description:SetJustifyH("LEFT")
    local control = CreateFrame("Button", nil, row)
    control:SetSize(226, 30)
    control:SetPoint("RIGHT", row, "RIGHT", -8, -1)
    control:RegisterForClicks("LeftButtonUp")
    local glassField=Widgets.GlassChoiceField(control)
    -- Studio and Options still call this public method. The default face
    -- already uses the shared glass, so this is deliberately idempotent.
    function row:UseStudioChrome()
        self.studioChrome=glassField
        return glassField
    end
    local function ChoiceLabel(owner)
        if not fontSamples then return Style.Text(owner,"",12,C.text) end
        -- Never bind samples to Style/Theme; they have a face of their own.
        local fs=owner:CreateFontString(nil,"OVERLAY")
        fs:SetJustifyH("LEFT");fs:SetJustifyV("MIDDLE")
        fs:SetWordWrap(false)
        if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(false) end
        if fs.SetMaxLines then fs:SetMaxLines(1) end
        fs:SetHeight(26)
        fs:SetTextColor(unpack(C.text))
        ns.Fonts.PaintSample(fs,"default","",14,190)
        return fs
    end
    local valueText = ChoiceLabel(control)
    local valueWidth=192
    local expanded={}
    local function RebuildChoices()
        if not grouped then return end
        local visible={}
        for _,choice in ipairs(row.allChoices or {}) do
            if choice.heading or not choice.group or expanded[choice.group] then visible[#visible+1]=choice end
        end
        row.choices=visible
    end
    local function PaintValue()
        local label=row.displayOverride
        if not label then
            for _,choice in ipairs(row.allChoices or row.choices or {}) do
                if choice.key==row.selected and not choice.heading then label=choice.displayLabel or choice.label;break end
            end
        end
        label=label or RowText(row,"Blizzard Default")
        if fontSamples then
            ns.Fonts.PaintSample(valueText,row.displayOverride and "default" or row.selected,label,14,valueWidth)
            valueText:SetTextColor(unpack(C.text))
        else valueText:SetText(label) end
    end
    valueText:SetPoint("LEFT", control, "LEFT", 9, 0)
    valueText:SetPoint("RIGHT", control, "RIGHT", -25, 0)
    valueText:SetJustifyH("LEFT")
    Widgets.AttachModified(row, control, onReset and function()
        onReset()
        if row.soundKey then row:RefreshSoundChoices() end
    end or nil)
    ns.Tooltips.Bind(control, function()
        return { title = RowText(row,caption),
            detail = RowText(row,row.available and detail or
                (row.disabledReason or detail)),
            anchor = "LEFT" }
    end)
    -- Escape should dismiss the picker before the main Duels window.
    choiceCounter = choiceCounter + 1
    local popupName = "DuelsReimaginedChoicePopup" .. choiceCounter
    local popup = CreateFrame("Frame", popupName, ns.Window.frame)
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, popupName)
    end
    popup:SetSize(238, 234)
    popup:SetFrameLevel(ns.Window.frame:GetFrameLevel() + 55)
    popup:EnableMouse(true)
    popup:EnableMouseWheel(true)
    if above then
        popup:SetPoint("BOTTOMRIGHT", control, "TOPRIGHT", 0, 4)
    else
        popup:SetPoint("TOPRIGHT", control, "BOTTOMRIGHT", 0, -4)
    end
    Style.GlassDropdownPanel(popup,{compact=true})
    local items, offset = {}, 0
    local pageSize, scrollBar = 7, nil
    local function Render()
        local choices = row.choices or {}
        offset = math.max(0, math.min(offset, math.max(0, #choices - pageSize)))
        local inset=ChoicePopupInset(#choices,pageSize)
        for i, entry in ipairs(items) do
            entry.button:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-inset,-6-(i-1)*31)
            local opt = choices[offset + i]
            entry.button:SetShown(opt ~= nil)
            if entry.star then
                local hasStar=opt~=nil and not opt.heading and opt.key~="random:favorites"
                entry.star:SetShown(hasStar)
                entry.label:SetPoint("RIGHT",entry.button,"RIGHT",hasStar and -34 or -25,0)
                if hasStar then
                    local favorite=row.favoriteSet and row.favoriteSet[opt.key]
                    entry.star.glyph:SetVertexColor(unpack(favorite and C.gold or C.muted))
                    entry.star.glyph:SetAlpha(favorite and 1 or .55)
                end
            end
            if opt then
                if fontSamples then ns.Fonts.PaintSample(entry.label,opt.key,opt.label,16,math.max(1,popup:GetWidth()-inset-43))
                else
                    entry.label:SetText(opt.heading and ((expanded[opt.key] and "- " or "+ ")..opt.label)
                        or opt.group and ("    "..opt.label) or opt.label)
                end
                entry.label:SetTextColor(unpack((opt.heading or opt.key==row.selected) and C.pale or C.text))
                entry.glass:SetSelected(not opt.heading and opt.key==row.selected)
            else
                entry.glass:SetSelected(false)
            end
        end
        popup:SetHeight(12 + math.min(pageSize, #choices) * 31)
        if scrollBar then scrollBar:Refresh() end
    end
    for i = 1, pageSize do
        local b = CreateFrame("Button", nil, popup)
        b:SetHeight(29)
        b:SetPoint("TOPLEFT", popup, "TOPLEFT", 6, -6 - (i - 1) * 31)
        b:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -6, -6 - (i - 1) * 31)
        b:RegisterForClicks("LeftButtonUp")
        local label = ChoiceLabel(b)
        label:SetPoint("LEFT", b, "LEFT", 6, 0)
        label:SetPoint("RIGHT", b, "RIGHT", -25, 0)
        local glass=Widgets.GlassChoiceItem(b)
        b:SetScript("OnClick", function()
            local option = (row.choices or {})[offset + i]
            if option and option.heading then
                expanded[option.key]=not expanded[option.key]
                RebuildChoices();Render();return
            end
            Widgets.CloseChoices()
            if option and row.soundKey then
                if option.key=="random:favorites" then
                    ns.Settings.SetSoundRandom(row.soundKey,true)
                    row:RefreshSoundChoices();return
                end
                ns.Settings.SetSoundRandom(row.soundKey,false)
            end
            if option and onChoose then onChoose(option.key) end
            if row.soundKey then row:RefreshSoundChoices() end
        end)
        ns.Tooltips.Bind(b, function()
            local choice = (row.choices or {})[offset + i]
            if not choice then return end
            return { title = choice.label,
                detail = choice.heading and RowText(row,"Expand or collapse this sound category.") or
                    RowFormat(row,"Choose this value for %s.",RowText(row,caption)),
                anchor = "LEFT" }
        end)
        b:EnableMouseWheel(true)
        b:SetScript("OnMouseWheel", function(_, delta)
            local handler = popup:GetScript("OnMouseWheel")
            if handler then handler(popup, delta) end
        end)
        items[i] = { button = b, label = label, glass=glass }
    end
    popup:SetScript("OnMouseWheel", function(_, delta)
        local num = #(row.choices or {})
        offset = math.max(0, math.min(math.max(0, num - pageSize),
            offset - (delta > 0 and 2 or -2)))
        Render()
    end)
    popup:SetScript("OnHide", function()
        control:SetChoiceOpen(false)
        if openChoicePopup == popup then openChoicePopup = nil end
        if clickCatcher then clickCatcher:Hide() end
    end)
    -- Same draggable scrollbar machinery as the Options pages, fed by the
    -- picker’s virtualized 31px rows. Never create a second scroll engine.
    scrollBar = ChoicePopupScrollBar(popup,
        function()
            local n = #(row.choices or {})
            return math.min(pageSize, n) * 31, n * 31, offset * 31
        end,
        function(value)
            local n = #(row.choices or {})
            offset = math.max(0, math.min(math.max(0, n - pageSize),
                math.floor(value / 31 + 0.5)))
            Render()
        end)
    popup:Hide()
    if ns.Controller then ns.Controller.RegisterWindow(popup) end
    control:SetScript("OnClick", function()
        if not row.available then return end
        if popup:IsShown() then Widgets.CloseChoices(); return end
        Widgets.CloseChoices()
        if row.BeforeOpen then row.BeforeOpen() end
        offset = 0
        Render()
        -- Re-anchor for current window size/scroll position. At smaller
        -- resolutions the menu opens upward instead of leaving the screen.
        popup:ClearAllPoints()
        local below = control:GetBottom()
        if above or (below and below < popup:GetHeight() + 16) then
            popup:SetPoint("BOTTOMRIGHT", control, "TOPRIGHT", 0, 4)
        else
            popup:SetPoint("TOPRIGHT", control, "BOTTOMRIGHT", 0, -4)
        end
        openChoicePopup = popup
        ChoiceCatcher():Show()
        popup:Show()
        control:SetChoiceOpen(true)
    end)
    function row:SetChoices(choices, selected, displayOverride)
        if self.soundKey then
            self.soundChoices=choices or {}
            local favorites,random=ns.Settings.GetSoundFavorites(self.soundKey)
            self.favoriteSet={}
            for _,key in ipairs(favorites)do self.favoriteSet[key]=true end
            choices={{key="random:favorites",label=RowFormat(self,"Random favorites (%d)",#favorites)}}
            local present={}
            for _,choice in ipairs(self.soundChoices)do
                choices[#choices+1]=choice
                present[choice.key]=true
            end
            -- Preserve temporarily unavailable favorites and let players remove
            -- them even if the SharedMedia provider is no longer installed.
            for _,key in ipairs(favorites)do
                if not present[key] then
                    choices[#choices+1]={key=key,label=RowFormat(self,"%s (unavailable)",key:gsub("^lsm:",""))}
                end
            end
            if random then selected="random:favorites" end
        end
        self.allChoices=grouped and (choices or {}) or nil
        self.choices = choices or {}
        if grouped then RebuildChoices() end
        self.selected = selected
        self.displayOverride=displayOverride
        PaintValue()
        if popup:IsShown() then Render() end
    end
    function row:RefreshSoundChoices()
        if not self.soundKey then return end
        self:SetChoices(self.soundChoices or {},ns.Settings.Get(self.soundKey))
        self:SetModified(ns.Settings.IsModified(self.soundKey))
    end
    -- Optional sound-specific affordance on the existing virtualized dropdown.
    -- Reuse the Quick Actions star cell, the same catcher and scrolling owner.
    function row:EnableSoundFavorites(key)
        if self.soundKey then return end
        self.soundKey=key
        for i,entry in ipairs(items)do
            local star=CreateFrame("Button",nil,entry.button)
            star:SetSize(28,27);star:SetPoint("RIGHT",entry.button,"RIGHT",-2,0)
            star:SetFrameLevel(entry.button:GetFrameLevel()+1)
            star:RegisterForClicks("LeftButtonUp")
            star.glyph=star:CreateTexture(nil,"ARTWORK")
            star.glyph:SetSize(19,19);star.glyph:SetPoint("CENTER")
            star.glyph:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\QuickActionGlyphs.png")
            star.glyph:SetTexCoord(225/256,255/256,1/64,31/64)
            if Chrome and Chrome.Sharp then Chrome.Sharp(star.glyph) end
            star:Hide();entry.star=star
            star:EnableMouseWheel(true)
            star:SetScript("OnMouseWheel",function(_,delta)
                local handler=popup:GetScript("OnMouseWheel")
                if handler then handler(popup,delta) end
            end)
            star:SetScript("OnClick",function()
                local opt=(row.choices or {})[offset+i]
                if not opt or opt.heading or opt.key=="random:favorites" then return end
                if ns.Settings.ToggleSoundFavorite(key,opt.key) then row:RefreshSoundChoices()
                elseif ns.Tooltips then ns.Tooltips.Show(star,{title=RowText(row,"Favorites"),detail=RowText(row,"Up to 64 favorites per sound.")}) end
            end)
            ns.Tooltips.Bind(star,function()
                local opt=(row.choices or {})[offset+i]
                if not opt then return end
                return {title=RowText(row,row.favoriteSet and row.favoriteSet[opt.key] and "Remove favorite" or "Add favorite"),
                    detail=RowText(row,"Choose Random favorites to shuffle these sounds."),anchor="LEFT"}
            end)
        end
    end
    function row:SetAvailable(enabled, reason)
        self.available = enabled and true or false
        control:SetEnabled(self.available)
        self:SetAlpha(self.available and 1 or 0.62)
        self.resetButton:SetEnabled(self.modified and self.available)
        self.resetButton:SetAlpha(self.available and 1 or 0.4)
        self.disabledReason = reason
        if not self.available and popup:IsShown() then Widgets.CloseChoices() end
    end
    row:EnableMouse(true)
    -- The parent receives hover events when a disabled dropdown cannot.
    row:SetScript("OnEnter", function(self)
        if not self.available or self.compact then
            ns.Tooltips.Show(self, {
                title = RowText(row,caption),
                detail = RowText(row,not self.available and (self.disabledReason or detail) or detail),
                anchor = "RIGHT",
            })
        end
    end)
    row:SetScript("OnLeave", function(self) ns.Tooltips.Hide(self) end)
    row:HookScript("OnHide", function(self) ns.Tooltips.Hide(self, true) end)
    row.control = control
    row.popup = popup
    function row:LayoutForWidth(width, compact, fullWidth)
        self.compact = compact
        self:SetHeight(compact and 32 or 66)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", self, "TOPLEFT",
            1, compact and -7 or -7)
        self.name:SetWidth(math.max(76, width - (compact and (fullWidth and math.min(307,math.floor(width*.38)+27) or 167) or 10)))
        self.description:ClearAllPoints()
        self.description:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -3)
        self.description:SetWidth(math.max(70, width - 262))
        self.description:SetHeight(30)
        self.description:SetShown(not compact)
        control:ClearAllPoints()
        local controlWidth=compact and (fullWidth and math.min(280,math.floor(width*.38)) or math.max(112,math.min(140,width-165))) or 226
        control:SetWidth(controlWidth)
        control:SetHeight(compact and self.optionsDense and 28 or 30)
        control:SetPoint("RIGHT", self, "RIGHT", -8, -1)
        if fontSamples then
            valueWidth=controlWidth-34
            PaintValue()
        end
    end
    -- Studio uses the same dropdown and popup; only its narrow inspector
    -- places the label above the field. Reserve the existing reset gutter.
    function row:LayoutInspector(width)
        self:LayoutForWidth(width,true,true)
        local scale=ns.Settings and ns.Settings.Get("fontScale") or 1
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT",self,"TOPLEFT",1,-5)
        self.name:SetWidth(math.max(1,width-4))
        self.name:SetWordWrap(true)
        self.name:SetHeight(0)
        local labelH=math.max(math.ceil(17*scale),math.ceil(self.name:GetStringHeight() or 0))
        self.name:SetHeight(labelH)
        control:ClearAllPoints()
        local controlWidth=math.max(1,width-37)
        control:SetWidth(controlWidth)
        control:SetPoint("TOPRIGHT",self,"TOPRIGHT",-8,-labelH-12)
        local textH=math.ceil(17*scale)
        if fontSamples then
            valueWidth=math.max(1,controlWidth-34)
            PaintValue()
        else
            valueText:SetWordWrap(true)
            if valueText.SetNonSpaceWrap then valueText:SetNonSpaceWrap(true) end
            valueText:SetHeight(0)
            textH=math.max(textH,math.ceil(valueText:GetStringHeight() or 0))
            valueText:SetHeight(textH)
        end
        local fieldH=math.max(math.ceil(34*scale),textH+12)
        control:SetHeight(fieldH)
        self:SetHeight(labelH+12+fieldH+4)
    end
    return row
end

function Widgets.SliderRow(parent, caption, detail, minVal, maxVal, step, onCommit, onReset, formatValue, live)
    local row = CreateFrame("Frame", nil, parent)
    row.sourceCaption,row.sourceDetail=caption,detail
    row:SetHeight(64)
    row.available = true
    row.name = Style.Text(row, caption, 15, C.text)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -10)
    row.description = Style.Text(row, detail, 12, C.muted)
    row.description:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
    row.description:SetPoint("RIGHT", row, "RIGHT", -262, 0)
    local slider = CreateFrame("Slider", nil, row)
    slider:SetSize(172, 24)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:EnableMouseWheel(true)
    slider:SetPoint("RIGHT", row, "RIGHT", -55, 0)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(unpack(C.track))
    track:SetPoint("LEFT", slider, "LEFT")
    track:SetPoint("RIGHT", slider, "RIGHT")
    track:SetHeight(3)
    local filled = slider:CreateTexture(nil, "ARTWORK")
    filled:SetColorTexture(unpack(C.gold))
    filled:SetPoint("LEFT", track, "LEFT")
    filled:SetHeight(3)
    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(texPath .. "SliderThumb.tga")
    thumb:SetSize(12, 12)
    Chrome.Sharp(thumb)
    slider:SetThumbTexture(thumb)
    local percent = Style.Text(row, "100%", 12, C.text)
    percent:SetPoint("LEFT", slider, "RIGHT", 9, 0)
    Widgets.AttachModified(row, slider, onReset)
    local pending, dragging, programmatic, lastLive
    local function CommitLive(value)
        if lastLive == value then return end
        lastLive = value
        if onCommit then onCommit(value) end
    end
    local function Paint(v)
        local clean = math.max(minVal, math.min(maxVal,
            math.floor(v / step + 0.5) * step))
        filled:SetWidth(math.max(1, slider:GetWidth() *
            (clean - minVal) / (maxVal - minVal)))
        percent:SetText(formatValue and formatValue(clean) or
            (math.floor(clean * 100 + 0.5) .. "%"))
        return clean
    end
    slider:SetScript("OnValueChanged", function(_, value, fromUser)
        local clean = Paint(value)
        -- Existing slider mode commits on mouse release. Only explicitly
        -- opted-in widget controls stream stepped updates while dragging.
        if programmatic or not row.available or not (fromUser or dragging) then return end
        pending = clean
        if live then CommitLive(clean) end
    end)
    slider:SetScript("OnMouseDown", function(_, mouse)
        if mouse == "LeftButton" and row.available then
            dragging = true
            lastLive = nil
        end
    end)
    slider:SetScript("OnMouseUp", function(_, mouse)
        if mouse ~= "LeftButton" or not dragging then return end
        dragging = false
        if not row.available then pending,lastLive=nil,nil;return end
        local nextVal = pending or Paint(slider:GetValue())
        pending = nil
        if live then CommitLive(nextVal)
        elseif onCommit then onCommit(nextVal) end
    end)
    slider:SetScript("OnMouseWheel", function(_, delta)
        if not row.available then return end
        local nextVal = Paint(slider:GetValue() + (delta > 0 and step or -step))
        programmatic = true
        slider:SetValue(nextVal)
        programmatic = false
        pending = nil
        if live then
            lastLive = nil
            CommitLive(nextVal)
        elseif onCommit then onCommit(nextVal) end
    end)
    function row:SetValue(v)
        programmatic = true
        pending = nil
        slider:SetValue(v)
        programmatic = false
        Paint(v)
    end
    function row:GetSearchValue(value)
        if type(value)~="number" or value~=value then return nil end
        local clean=math.max(minVal,math.min(maxVal,math.floor(value/step+.5)*step))
        return formatValue and tostring(formatValue(clean)) or (math.floor(clean*100+.5).."%")
    end
    function row:IsDragging() return dragging and true or false end
    function row:SetAvailable(yes, reason)
        self.available = yes and true or false
        self.disabledReason = reason
        if not self.available then dragging,pending,lastLive=nil,nil,nil end
        slider:SetEnabled(self.available)
        self:SetAlpha(self.available and 1 or 0.6)
        self.resetButton:SetEnabled(self.modified and self.available)
        self.resetButton:SetAlpha(self.available and 1 or 0.4)
    end
    ns.Tooltips.Bind(slider, function()
        return { title = RowText(row,caption),
            detail = not row.available and RowText(row,row.disabledReason or detail) or RowFormat(row,"%s Current: %s. Drag or use the mouse wheel to adjust.",
                row.description:GetText() or RowText(row,detail) or "",
                formatValue and formatValue(slider:GetValue()) or
                    (math.floor((slider:GetValue() or 1) * 100 + 0.5) .. "%")),
            anchor = "LEFT" }
    end)
    -- Compact rows hide long descriptions; hovering the row itself
    -- still reveals the full text using the existing addon tooltip owner.
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        if self.compact or not self.available then
            ns.Tooltips.Show(self, { title = RowText(row,caption),
                detail = not self.available and RowText(row,self.disabledReason or detail) or self.description:GetText() or RowText(row,detail), anchor = "RIGHT" })
        end
    end)
    row:SetScript("OnLeave", function(self) ns.Tooltips.Hide(self) end)
    row:HookScript("OnHide", function(self)
        dragging,pending,lastLive=nil,nil,nil
        ns.Tooltips.Hide(self, true)
    end)
    row.slider = slider
    row.fill = filled
    function row:RefreshColors()
        track:SetColorTexture(unpack(C.track))
        filled:SetColorTexture(unpack(C.gold))
        self.resetIcon:SetVertexColor(unpack(C.gold))
    end
    function row:LayoutForWidth(width, compact, fullWidth)
        self.compact = compact
        self:SetHeight(compact and 32 or 64)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", self, "TOPLEFT",
            1, compact and -7 or -8)
        self.name:SetWidth(math.max(76, width - (compact and (fullWidth and math.min(293,math.floor(width*.30)+73) or 185) or 10)))
        self.description:ClearAllPoints()
        self.description:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -3)
        self.description:SetWidth(math.max(70, width - 262))
        self.description:SetHeight(29)
        self.description:SetShown(not compact)
        slider:ClearAllPoints()
        if compact then
            slider:SetWidth(fullWidth and math.min(220,math.floor(width*.30)) or math.max(75, math.min(112, width - 165)))
        else
            slider:SetWidth(172)
        end
        slider:SetPoint("RIGHT", self, "RIGHT", -55, 0)
        -- Recompute the fill if the column width changes while visible.
        Paint(slider:GetValue())
    end
    -- Narrow Studio columns share one stacked slider layout. Leave the
    -- ordinary Options layout intact and keep the existing reset/value gutters.
    function row:LayoutInspector(width)
        self:LayoutForWidth(width,true,true)
        local scale=ns.Settings and ns.Settings.Get("fontScale") or 1
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT",self,"TOPLEFT",1,-5)
        self.name:SetWidth(math.max(1,width-4))
        self.name:SetWordWrap(true)
        self.name:SetHeight(0)
        local labelH=math.max(math.ceil(17*scale),math.ceil(self.name:GetStringHeight() or 0))
        self.name:SetHeight(labelH)
        local valueRoom=math.max(55,math.ceil(50*scale))
        slider:ClearAllPoints()
        slider:SetWidth(math.max(1,width-32-valueRoom))
        slider:SetPoint("BOTTOMLEFT",self,"BOTTOMLEFT",32,3)
        self:SetHeight(labelH+math.max(34,math.ceil(30*scale))+8)
        Paint(slider:GetValue())
    end
    row:RefreshColors()
    return row
end


-- other UI addons-reference scroll behavior, independently implemented for Duels.
-- A thin draggable thumb appears only for overflow; its only OnUpdate exists
-- during an actual mouse drag and is always cleared on mouse up/hide.
-- A single reusable component serves regular ScrollFrames and dropdown lists.
-- Opt-in edge shading for actual scroll viewports. It is not a content
-- mask: a shallow gradient blends the clipped edge into the panel color.
-- No polling, tweens, extra scroll owner, or changes to the hit rectangles.
local function ScrollEdges(parent,opts)
    if not opts or type(CreateColor)~="function" then return end
    local viewport=opts.viewport or parent
    local level=viewport:GetFrameLevel()
    if type(level)~="number" then return end
    local overlay=CreateFrame("Frame",nil,viewport)
    overlay:SetAllPoints(viewport)
    overlay:SetFrameLevel(level+12)
    overlay:EnableMouse(false)
    local top=overlay:CreateTexture(nil,"OVERLAY")
    local bottom=overlay:CreateTexture(nil,"OVERLAY")
    top:SetColorTexture(1,1,1,1)
    bottom:SetColorTexture(1,1,1,1)
    local right=viewport==parent and -18 or 0
    local depth=18
    top:SetPoint("TOPLEFT",overlay,"TOPLEFT",0,0)
    top:SetPoint("TOPRIGHT",overlay,"TOPRIGHT",right,0)
    top:SetHeight(depth)
    bottom:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",0,0)
    bottom:SetPoint("BOTTOMRIGHT",overlay,"BOTTOMRIGHT",right,0)
    bottom:SetHeight(depth)
    local function Clear()
        top:SetAlpha(0);bottom:SetAlpha(0)
        overlay:Hide()
    end
    Clear()
    if type(top.SetGradient)~="function" or type(bottom.SetGradient)~="function" then return end
    local r,g,b,previousInset
    local color=opts.color or C.body
    local function Palette()
        if r==color[1] and g==color[2] and b==color[3] then return true end
        local dark=CreateColor(color[1],color[2],color[3],.78)
        local clear=CreateColor(color[1],color[2],color[3],0)
        -- WoW vertical gradients take bottom color, then top color.
        local ok=pcall(function()
            top:SetGradient("VERTICAL",clear,dark)
            bottom:SetGradient("VERTICAL",dark,clear)
        end)
        if ok then r,g,b=color[1],color[2],color[3] end
        return ok
    end
    if not Palette() then return end
    viewport:HookScript("OnHide",Clear)
    local function Paint(view,range,offset)
        if range<=0 or view<=0 or not viewport:IsVisible()
            or (ns.Settings and ns.Settings.Get("reduceMotion")==true) then
            Clear();return
        end
        local height=viewport:GetHeight()
        if type(height)~="number" or height<depth*2 or not Palette() then Clear();return end
        -- Virtual lists report rows, not pixels. Their last row can end
        -- above the viewport bottom; follow that edge instead of the gap.
        local step=opts.rowPixels
        if type(step)=="function" then step=step() end
        if type(step)~="number" or step<=0 then step=1 end
        local inset=opts.rowPixels and math.max(0,height-view*step+(opts.rowGap or 0)) or 0
        if inset~=previousInset then
            previousInset=inset
            bottom:ClearAllPoints()
            bottom:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",0,inset)
            bottom:SetPoint("BOTTOMRIGHT",overlay,"BOTTOMRIGHT",right,inset)
        end
        local a=math.min(1,math.max(0,offset*step/depth))
        local z=math.min(1,math.max(0,(range-offset)*step/depth))
        top:SetAlpha(a);bottom:SetAlpha(z)
        overlay:Show()
    end
    return Paint,Clear
end

function Widgets.ScrollBar(parent, metrics, setOffset, edgeOptions)
    local bar = CreateFrame("Button", nil, parent)
    local command=edgeOptions and edgeOptions.command==true
    bar:SetWidth(12)
    bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, -5)
    bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -2, 5)
    if command then
        -- Use the reserved gutter, not the content's last few pixels.
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT",parent,"TOPRIGHT",0,-5)
        bar:SetPoint("BOTTOMLEFT",parent,"BOTTOMRIGHT",0,5)
    end
    bar:SetFrameLevel(parent:GetFrameLevel() + 2)
    bar:RegisterForClicks("LeftButtonUp")
    local track = Style.Fill(bar, C.goldDim, "BACKGROUND")
    track:SetAlpha(0.20)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(unpack(C.gold))
    thumb:SetWidth(4)
    thumb:SetHeight(24)
    bar.Thumb = thumb
    local paintSkin
    if command then
        track:Hide();thumb:SetAlpha(0)
        paintSkin=Style.CommandScrollSkin(bar,thumb)
    end
    local function ThumbWidth(active)
        thumb:SetWidth(command and (active and 9 or 7) or (active and 6 or 4))
        if paintSkin then paintSkin(active) end
    end
    ThumbWidth(false)
    local dragging, startY, startScroll = false, 0, 0
    local paintEdges,clearEdges=ScrollEdges(parent,edgeOptions)

    function bar:Refresh()
        if not command then thumb:SetColorTexture(unpack(C.gold)) end
        local view, content, offset = metrics()
        view, content, offset = math.max(0, view or 0),
            math.max(0, content or 0), math.max(0, offset or 0)
        local range = math.max(0, content - view)
        local span = math.max(1, self:GetHeight())
        self.range, self.span = range, span
        if paintEdges then
            if span<=1 then clearEdges() else paintEdges(view,range,math.min(range,offset)) end
        end
        if range <= 0 or view <= 0 or span <= 1 then
            self:Hide()
            return
        end
        local thumbH = math.max(24, span * view / content)
        thumbH = math.min(span, thumbH)
        local free = math.max(0, span - thumbH)
        thumb:SetHeight(thumbH)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", self, "TOP", 0,
            -free * math.min(1, offset / range))
        self.free = free
        self:Show()
    end

    local function StopDrag(self)
        dragging = false
        self:SetScript("OnUpdate", nil)
        ThumbWidth(self:IsMouseOver())
    end
    bar:SetScript("OnMouseDown", function(self, mouse)
        if mouse ~= "LeftButton" or not self:IsShown() then return end
        local _, y = GetCursorPosition()
        local scale = math.max(0.01, self:GetEffectiveScale())
        startY = y / scale
        local _, _, offset = metrics()
        startScroll = offset or 0
        dragging = true
        ThumbWidth(true)
        self:SetScript("OnUpdate", function()
            if not dragging then return end
            local free, range = self.free or 0, self.range or 0
            if free <= 0 or range <= 0 then return end
            local _, cursorY = GetCursorPosition()
            local delta = startY - cursorY / math.max(0.01, self:GetEffectiveScale())
            setOffset(math.max(0, math.min(range,
                startScroll + delta * range / free)))
            self:Refresh()
        end)
    end)
    bar:SetScript("OnMouseUp", StopDrag)
    bar:SetScript("OnHide",function(self)
        StopDrag(self)
        if clearEdges then clearEdges() end
    end)
    bar:SetScript("OnEnter", function() ThumbWidth(true) end)
    bar:SetScript("OnLeave", function(self)
        if not dragging then ThumbWidth(false) end
    end)
    ns.Tooltips.Bind(bar, {
        title = function()return ns.Localization and ns.Localization.Text("Scroll") or "Scroll" end,
        detail = function()return ns.Localization and ns.Localization.Text("Drag to scroll this list, or use the mouse wheel.") or "Drag to scroll this list, or use the mouse wheel." end,
        anchor = "LEFT",
    })
    bar:Hide()
    return bar
end
