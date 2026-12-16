local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end
local F=ns.Localization and ns.Localization.Format or string.format
local Window, Style = ns.Window, ns.Style
local Motion, Settings, Search = ns.Motion, ns.Settings, ns.Search
local C = Style.color
local frame, header = Window.frame, Window.header
local Header = {}
ns.Header = Header
local Tooltips = ns.Tooltips

local iconBase = "Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Header\\"
local manualPeek, moving, folded = false, false, false
local expandedHeight = frame:GetHeight()
local alphaWhilePeeking = 0.16

local function HeaderButton(name, title, detail, parent, withoutTooltip, compact, modern)
    local b = CreateFrame("Button", nil, parent or header)
    -- Native controls retain their hover, pressed and tooltip behavior.
    -- The three compact utility controls share a 32px visual height.
    local mainHeader = (parent == nil or modern) and not compact
    local size = compact or (name == "Close" and 24 or 29)
    if mainHeader then
        if name=="Close" then
            b:SetSize(36,36)
        else
            b:SetSize(36,32)
        end
    else
        b:SetSize(size, size)
    end
    b:RegisterForClicks("LeftButtonUp")
    -- Compact controls use their approved complete silhouettes, not sliced
    -- search frames. Click/Peek/Fold behavior remains native.
    -- Compact HUD glyphs rest directly on their continuous header face.
    -- Main window and dialog buttons keep their original forged plates.
    local commandHover,commandChosen,commandFlash
    if mainHeader then
        commandHover,commandChosen,commandFlash=Style.RecordsCompactButton(b,name=="Close" and "close" or "utility")
    elseif not compact then
        Style.Plate(b, name == "Close" and "hall" or "dark", { corner=7 })
    end
    local hover = commandHover or Style.FeedbackOverlay(b, {
        corner=compact and 6 or 8, inset=2, fill=C.gold, edge=C.gold,
        shine=compact and 0.45 or 0.60, rim=(compact or mainHeader) and 0 or 0.82,
    })
    local art
    if name == "Options" then
        art = ns.Chrome.Icon(b, "Options")
    else
        art = b:CreateTexture(nil, "ARTWORK")
        art:SetTexture(iconBase .. name .. ".png")
    end
    local iconSize = name == "Close" and 15 or 19
    if mainHeader and name == "Close" then iconSize = 19 end
    if compact then
        -- Normalize the visible glyphs, not the padded 64px source squares.
        -- Fold variants have different vertical margins in the source art.
        function b:SetGlyph(glyph)
            if glyph == "Options" then
                art:SetSize(19,19) -- existing Options atlas cell
                return
            end
            art:SetTexture(iconBase .. glyph .. ".png")
            if glyph == "Close" then
                art:SetTexCoord(10/64,54/64,10/64,54/64)
                art:SetSize(17,17)
            elseif glyph == "FoldUp" then
                art:SetTexCoord(6/64,58/64,14/64,46/64)
                art:SetSize(17,17*32/52)
            elseif glyph == "FoldDown" then
                art:SetTexCoord(6/64,58/64,19/64,51/64)
                art:SetSize(17,17*32/52)
            end
        end
        b:SetGlyph(name)
        if art.SetDrawLayer then art:SetDrawLayer("OVERLAY",3) end
        art:SetVertexColor(1,.91,.70,1)
    elseif mainHeader and name ~= "Close" then
        function b:SetCommandGlyph(glyph)
            Style.RecordsCommandGlyph(art,glyph,16)
        end
        b:SetCommandGlyph(name)
    else
        art:SetSize(iconSize, iconSize)
        if mainHeader and name == "Close" then
            -- Use the visible X rather than its transparent source padding.
            art:SetTexCoord(10/64,54/64,10/64,54/64)
            art:SetVertexColor(1,.86,.54,1)
        end
    end
    art:SetPoint("CENTER")
    ns.Chrome.Sharp(art)
    -- A separate, persistent selected accent for Fold/Peek, distinct from
    -- the short press flash. It does not cover the approved button art.
    local chosen = commandChosen or Style.FeedbackOverlay(b, {
        corner=compact and 6 or 8, inset=2, fill=C.goldDim, edge=C.gold,
        shine=0.36, rim=(compact or mainHeader) and 0 or 0.94,
    })
    b.art, b.hover, b.chosen = art, hover, chosen
    b.tooltipTitle, b.tooltipDetail = title, detail
    b:SetScript("OnEnter", function()
        Motion.Fade(hover, 0.24, 0.13)
    end)
    b:SetScript("OnLeave", function()
        Motion.Fade(hover, 0, 0.18)
    end)
    ns.Widgets.PressFeedback(b, hover, {
        corner=compact and 6 or 8, hoverAlpha=0.24, clickAlpha=0.42,
        flashFactory=commandFlash and function() return commandFlash end or nil,
    })
    b:HookScript("OnMouseDown", function(_, mouse)
        if mouse == "LeftButton" then
            art:ClearAllPoints()
            art:SetPoint("CENTER", b, "CENTER", 0, -1)
        end
    end)
    b:HookScript("OnMouseUp", function()
        art:ClearAllPoints()
        art:SetPoint("CENTER")
    end)
    b:HookScript("OnHide", function()
        art:ClearAllPoints()
        art:SetPoint("CENTER")
    end)
    if not withoutTooltip then
        Tooltips.Bind(b, function()
            return { title = L(b.tooltipTitle), detail = L(b.tooltipDetail) }
        end)
    end
    return b
end

-- Keep one close-button art/interaction owner: the small popup X is exactly
-- the normal header X (same forged red plate, icon, hover and click feedback),
-- but has no tooltip in an already self-explanatory dialog.
function Header.CreateCloseButton(parent, modern)
    return HeaderButton("Close", "Close", "Close dialog", parent, true, nil, modern)
end

-- HUD controls share the same plated icon, hover, press and motion owner.
-- The HUD retains its own placement, tooltips and actions.
function Header.CreateHUDButton(parent, name, size)
    return HeaderButton(name, "", "", parent, true, size)
end

local function RefreshFade()
    if not frame:IsShown() then return end
    local faded = manualPeek or (moving and Settings.Get("autoPeekMoving"))
    if faded then Tooltips.Hide(nil, true) end
    Motion.Fade(frame, faded and alphaWhilePeeking or 1, 0.17)
end

function Header.SetManualPeek(on)
    manualPeek = on and true or false
    if Header.peekButton and Header.peekButton.chosen then
        Motion.Fade(Header.peekButton.chosen, manualPeek and 0.52 or 0,
            Motion.Duration("quick"))
    end
    RefreshFade()
end

local movement = CreateFrame("Frame")
movement:SetScript("OnEvent", function(_, event)
    moving = event == "PLAYER_STARTED_MOVING"
    RefreshFade()
end)

function Header.RefreshAutoPeek()
    movement:UnregisterEvent("PLAYER_STARTED_MOVING")
    movement:UnregisterEvent("PLAYER_STOPPED_MOVING")
    if frame:IsShown() and Settings.Get("autoPeekMoving") then
        movement:RegisterEvent("PLAYER_STARTED_MOVING")
        movement:RegisterEvent("PLAYER_STOPPED_MOVING")
        -- Opening while already running should Peek without needing a new
        -- PLAYER_STARTED_MOVING event. Never evaluate Retail secret values.
        moving = false
        if type(IsPlayerMoving) == "function" then
            local ok, value = pcall(IsPlayerMoving)
            if ok and type(value) == "boolean" then moving = value end
        elseif type(GetUnitSpeed) == "function" then
            local ok, speed = pcall(GetUnitSpeed, "player")
            if ok and type(speed) == "number" and
                (not issecretvalue or not issecretvalue(speed)) then
                moving = speed > 0
            end
        end
    else
        moving = false
    end
    RefreshFade()
end

local close = HeaderButton("Close", "Close", "Close Duels Reimagined.")
Window.closeButton = close -- Compatibility: the header is the sole close control.
close:SetPoint("RIGHT", header, "RIGHT", -19, 0)
close:SetScript("OnClick", function()
    if ns.InterfaceAudio then ns.InterfaceAudio.Play("close") end
    frame:Hide()
end)

local foldButton = HeaderButton("FoldUp", "Fold window",
    "Collapse to the header without closing. Click again to unfold.")
local peekButton = HeaderButton("Eye", "Peek",
    "Hold to see what is behind the window.")
Header.peekButton = peekButton
peekButton:SetPoint("RIGHT", foldButton, "LEFT", -7, 0)
peekButton:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" then Header.SetManualPeek(true) end
end)
peekButton:SetScript("OnMouseUp", function()
    Header.SetManualPeek(false)
end)
peekButton:SetScript("OnHide", function()
    manualPeek = false
    Motion.Stop(peekButton.chosen, 0)
end)

local function PaintFold()
    foldButton:SetCommandGlyph(folded and "FoldDown" or "FoldUp")
    Motion.Fade(foldButton.chosen, folded and 0.58 or 0,
        Motion.Duration("quick"))
    foldButton.tooltipTitle = folded and "Unfold window" or "Fold window"
    foldButton.tooltipDetail = folded and
        "Restore the window as you left it." or
        "Collapse to the header without closing."
end

function Header.IsFolded()
    return folded
end

function Header.Fold(value)
    if Window.CancelMagnet then Window.CancelMagnet() end
    local want = value and true or false
    if want == folded then return end
    if want then
        local left, top = frame:GetLeft(), frame:GetTop()
        if left and top then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        expandedHeight = frame:GetHeight()
        folded = true
        if ns.Footer and ns.Footer.ClosePopup then ns.Footer.ClosePopup() end
        if ns.CommunitySharing then ns.CommunitySharing.Close() end
        if ns.Widgets and ns.Widgets.CloseChoices then ns.Widgets.CloseChoices() end
        if Window.SetSizingEnabled then Window.SetSizingEnabled(false) end
        Header.CloseSearch(true)
        Window.body:Hide()
        Window.rail:Hide()
        Window.footer:Hide()
        if Window.chromeSeams then Window.chromeSeams:Hide() end
        frame:SetHeight(header:GetHeight() + 20)
    else
        folded = false
        frame:SetHeight(expandedHeight)
        if Window.SetSizingEnabled then Window.SetSizingEnabled(true) end
        Window.body:Show()
        Window.rail:Show()
        Window.footer:Show()
        if Window.chromeSeams then Window.chromeSeams:Show() end
    end
    PaintFold()
end

-- The standard window scale control may be used even while folded.
-- Keep its full-size target rather than losing that height on unfold.
function Header.AfterWindowResized()
    if folded then
        expandedHeight = frame:GetHeight()
        frame:SetHeight(header:GetHeight() + 20)
    end
end

foldButton:SetScript("OnClick", function() Header.Fold(not folded) end)
PaintFold()

-- Place compact header tools from the right edge inward. The search width
-- is independent of window scaling and does not overlap our unified logo.
Window.scalePercent:ClearAllPoints()
Window.scalePercent:SetPoint("RIGHT", close, "LEFT", -24, 0)
Window.scaleSlider:ClearAllPoints()
Window.scaleSlider:SetPoint("RIGHT", Window.scalePercent, "LEFT", -11, 0)
Window.scaleCaption:ClearAllPoints()
Window.scaleCaption:SetPoint("RIGHT", Window.scaleSlider, "LEFT", -9, 0)
local languageButton
if ns.Widgets.LanguageSelector then
    languageButton=ns.Widgets.LanguageSelector(header,frame,"main",nil,function()
        Header.CloseSearch(true)
    end)
end
if languageButton then
    languageButton:SetPoint("RIGHT",Window.scaleShell,"LEFT",-14,0)
    foldButton:SetPoint("RIGHT",languageButton,"LEFT",-7,0)
    Header.languageButton=languageButton
else
    foldButton:SetPoint("RIGHT", Window.scaleShell, "LEFT", -14, 0)
end

local utilityDivider=header:CreateTexture(nil,"ARTWORK")
utilityDivider:SetColorTexture(C.goldDim[1],C.goldDim[2],C.goldDim[3],.65)
utilityDivider:SetSize(1,26)
utilityDivider:SetPoint("CENTER",languageButton or foldButton,"RIGHT",7,0)

local searchBox = CreateFrame("Frame", nil, header)
searchBox:SetSize(380, 42)
searchBox:SetPoint("RIGHT", peekButton, "LEFT", -15, 0)
-- Center the approved brand in the real free space, not against the shell edge.
-- This stays responsive to window resizing and preserves the search hit area.
Window.PlaceBrandBefore(searchBox)
Style.RecordsCommandSearch(searchBox)

local glass = searchBox:CreateTexture(nil, "ARTWORK")
glass:SetTexture(iconBase .. "Search.png")
glass:SetSize(25, 25)
glass:SetPoint("LEFT", searchBox, "LEFT", 22, 0)
ns.Chrome.Sharp(glass)

local input = CreateFrame("EditBox", nil, searchBox)
input:SetAutoFocus(false)
input:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "")
Style.BindFont(input, 13, false, C.headerText)
input:SetTextColor(unpack(C.headerText))
input:SetHeight(25)
input:SetPoint("LEFT", searchBox, "LEFT", 50, 0)
input:SetPoint("RIGHT", searchBox, "RIGHT", -24, 0)
input:SetMaxLetters(80)
input:SetText("")
local hint = Style.Text(searchBox, "Search pages and settings...", 12, C.headerMuted)
if ns.Localization then ns.Localization.Bind(hint,"Search pages and settings...") end
hint:SetPoint("LEFT", searchBox, "LEFT", 52, 0)
hint:EnableMouse(false)
hint:SetPoint("RIGHT",searchBox,"RIGHT",-24,0)
hint:SetWordWrap(false)
local function FitHeaderSearch()
    local width=header:GetWidth()
    if width<=0 then return end
    local searchWidth=math.max(145,math.min(390,width*.29,width-660))
    searchBox:SetWidth(searchWidth)
    Style.ConstrainText(hint,searchWidth-76,26,8)
end
header:HookScript("OnSizeChanged",FitHeaderSearch)
FitHeaderSearch()

local dropdown = CreateFrame("Frame", nil, frame)
dropdown:SetWidth(math.max(294,searchBox:GetWidth()))
dropdown:SetPoint("TOPRIGHT", searchBox, "BOTTOMRIGHT", 0, -5)
dropdown:SetFrameLevel(frame:GetFrameLevel() + 30)
Style.GlassDropdownPanel(dropdown,{
    place=function(offset)
        dropdown:ClearAllPoints()
        dropdown:SetPoint("TOPRIGHT",searchBox,"BOTTOMRIGHT",0,-5+offset)
    end,
})
dropdown:EnableMouse(true)
dropdown:Hide()

local resultButtons, currentResults, picked, firstVisible = {}, {}, 1, 1
local PAGE_SIZE, ROW_HEIGHT = 6, 44
local activeQuery=""
local RenderRows
-- Mouse and keyboard select through exactly the same owner. Clear every
-- inactive row before lighting the new one; no overlapping selection fades.
local function PaintSelection(animate)
    local selectedRow
    for i,row in ipairs(resultButtons) do
        if row.button.searchMatch and firstVisible+i-1==picked then
            selectedRow=row
        else
            Motion.Stop(row.selected,0)
            row.enter:Hide()
        end
    end
    if selectedRow then
        selectedRow.enter:Show()
        if animate then
            Motion.Fade(selectedRow.selected,1,Motion.Duration("quick"))
        else
            Motion.Stop(selectedRow.selected,1)
        end
    end
end
for i = 1, PAGE_SIZE do
    local b = CreateFrame("Button", nil, dropdown)
    b:SetHeight(ROW_HEIGHT)
    b:SetPoint("TOPLEFT", dropdown, "TOPLEFT", 8, -8 - (i - 1) * ROW_HEIGHT)
    b:SetPoint("TOPRIGHT", dropdown, "TOPRIGHT", -8, -8 - (i - 1) * ROW_HEIGHT)
    b:RegisterForClicks("LeftButtonUp")
    local row=Style.RecordsSearchRow(b)
    row.value=Style.Text(b,"",11,C.muted)
    row.value:SetPoint("RIGHT",b,"RIGHT",-38,8)
    row.value:SetSize(64,18);row.value:SetJustifyH("RIGHT");row.value:SetWordWrap(false)
    row.value:Hide()
    function row.Fit(width)
        local reserved=row.value:IsShown() and 68 or 0
        row.title:SetPoint("TOPRIGHT",b,"TOPRIGHT",-37-reserved,-5)
        Style.ConstrainText(row.title,math.max(40,width-56-reserved),20,9)
        Style.ConstrainText(row.where,width-56,15,8)
        Style.ConstrainText(row.value,64,18,8)
    end
    b:SetScript("OnEnter", function()
        if not b.searchMatch then return end
        local nextPicked=firstVisible+i-1
        if picked~=nextPicked then
            picked=nextPicked
            PaintSelection(true)
        end
    end)
    b:SetScript("OnClick", function()
        local match = b.searchMatch
        if not match or not b:IsVisible() then return end
        Header.CloseSearch(true)
        Search.Open(match)
    end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, delta)
        local handler = dropdown:GetScript("OnMouseWheel")
        if handler then handler(dropdown, delta) end
    end)
    ns.Widgets.PressFeedback(b,nil,{flashFactory=function() return row.flash end})
    Tooltips.Bind(b, function()
        local match = b.searchMatch
        if not match then return end
        local detail=match.tooltip or match.where
        local value=Search.CurrentValue(match)
        if value then detail=L("Current value")..": "..value.."\n"..detail end
        return { title = match.title, detail = detail }
    end)
    resultButtons[i]=row
end

 local noMatch = Style.Text(dropdown, "No matching pages or settings", 12, C.muted)
if ns.Localization then ns.Localization.Bind(noMatch,"No matching pages or settings") end
noMatch:SetPoint("TOP", dropdown, "TOP", 0, -19)
noMatch:SetHeight(42); noMatch:SetJustifyH("CENTER"); noMatch:SetWordWrap(true)
noMatch:Hide()

-- Numeric range and physical key names need no new translation entries.
-- Keep the existing localized scrolling explanation in the footer tooltip.
local resultFooter=CreateFrame("Frame",nil,dropdown)
resultFooter:SetPoint("BOTTOMLEFT",dropdown,"BOTTOMLEFT",10,6)
resultFooter:SetPoint("BOTTOMRIGHT",dropdown,"BOTTOMRIGHT",-10,6)
resultFooter:SetHeight(24)
local rule=resultFooter:CreateTexture(nil,"ARTWORK")
rule:SetColorTexture(.38,.34,.33,.42)
rule:SetPoint("TOPLEFT",resultFooter,"TOPLEFT",0,0)
rule:SetPoint("TOPRIGHT",resultFooter,"TOPRIGHT",0,0)
rule:SetHeight(1)
local moreInfo=Style.Text(resultFooter,"",11,C.text)
moreInfo:SetPoint("LEFT",resultFooter,"LEFT",3,-1)
moreInfo:SetHeight(20); moreInfo:SetWordWrap(false)
resultFooter.clear=CreateFrame("Button",nil,resultFooter)
resultFooter.clear:SetPoint("LEFT",resultFooter,"LEFT",3,-1)
resultFooter.clear:SetSize(82,20)
resultFooter.clear.label=Style.Text(resultFooter.clear,L("Clear history"),11,C.text)
resultFooter.clear.label:SetAllPoints(resultFooter.clear)
resultFooter.clear.label:SetJustifyH("LEFT");resultFooter.clear.label:SetWordWrap(false)
if ns.Localization then ns.Localization.Bind(resultFooter.clear.label,"Clear history") end
Style.ConstrainText(resultFooter.clear.label,82,20,8)
resultFooter.clear:SetScript("OnClick",function()
    Search.ClearHistory();currentResults={};picked,firstVisible=1,1
    dropdown:Hide()
end)
resultFooter.clear:Hide()
local closeHint=Style.Text(resultFooter,L("Close"),11,C.muted)
if ns.Localization then ns.Localization.Bind(closeHint,"Close") end
closeHint:SetPoint("RIGHT",resultFooter,"RIGHT",-3,-1)
closeHint:SetSize(43,20); closeHint:SetJustifyH("LEFT"); closeHint:SetWordWrap(false)
Style.ConstrainText(closeHint,43,20,8)
local escCap=Style.GlassDropdownKeycap(resultFooter,"Esc",30)
escCap:SetPoint("RIGHT",closeHint,"LEFT",-4,0)
local openHint=Style.Text(resultFooter,L("Open"),11,C.muted)
if ns.Localization then ns.Localization.Bind(openHint,"Open") end
openHint:SetPoint("RIGHT",escCap,"LEFT",-8,0)
openHint:SetSize(43,20); openHint:SetJustifyH("LEFT"); openHint:SetWordWrap(false)
Style.ConstrainText(openHint,43,20,8)
local enterCap=Style.GlassDropdownKeycap(resultFooter,"Enter",40)
enterCap:SetPoint("RIGHT",openHint,"LEFT",-4,0)
resultFooter:EnableMouse(true)
resultFooter:EnableMouseWheel(true)
resultFooter:SetScript("OnMouseWheel",function(_,delta)
    local handler=dropdown:GetScript("OnMouseWheel")
    if handler then handler(dropdown,delta) end
end)
Tooltips.Bind(resultFooter,function()
    local count=#currentResults
    local shown=math.max(0,math.min(PAGE_SIZE,count-firstVisible+1))
    local detail=L("Type a name or keyword. Press Enter to open a result; Escape to clear.")
    if count>PAGE_SIZE then
        detail=F("Showing %d-%d of %d • scroll for more",firstVisible,firstVisible+shown-1,count).."\n"..detail
    end
    return {title=L("Search pages and settings"),detail=detail}
end)

local function FitDropdown()
    -- Match the input at normal widths, retain a readable list when the
    -- responsive header compresses. The right edge remains anchored.
    local width=math.max(294,searchBox:GetWidth())
    dropdown:SetWidth(width)
    for _,row in ipairs(resultButtons) do row.Fit(width-16) end
    noMatch:SetWidth(width-24)
    Style.ConstrainText(noMatch,width-24,42,9,true)
    local countWidth=math.max(70,width-208)
    moreInfo:SetWidth(countWidth)
    Style.ConstrainText(moreInfo,countWidth,20,8)
end
searchBox:HookScript("OnSizeChanged",FitDropdown)
FitDropdown()

RenderRows = function(animate)
    local count = #currentResults
    local shown = math.max(0, math.min(PAGE_SIZE, count - firstVisible + 1))
    for i, row in ipairs(resultButtons) do
        local idx = firstVisible + i - 1
        local match = currentResults[idx]
        local button=row.button
        if button.searchMatch~=match then
            Tooltips.Hide(button,true)
            if button._duelsPressFlash then Motion.Stop(button._duelsPressFlash,0)end
        end
        button.searchMatch=match
        button:SetShown(match ~= nil and i <= PAGE_SIZE)
        if match then
            row.title:SetText(Search.HighlightTitle(match.title,activeQuery))
            local label=dropdown.suggestionLabels and dropdown.suggestionLabels[match.id]
            row.where:SetText(label and (L(label).." · "..match.where) or match.where)
            local value=Search.CurrentValue(match)
            row.value:SetText(value or "");row.value:SetShown(value~=nil)
            row.Fit(dropdown:GetWidth()-16)
            row.divider:SetShown(i<shown)
        else
            row.value:Hide()
        end
    end
    PaintSelection(animate==true)
    noMatch:SetShown(count==0)
    if count==0 then
        noMatch:SetText(dropdown.suggestionLabels and L("No recent destinations available.") or (L("No matching pages or settings").."\n"..L("Try fewer words or another spelling.")))
    end
    resultFooter.clear:SetShown(dropdown.suggestionLabels~=nil and Search.HasHistory())
    moreInfo:SetShown(not resultFooter.clear:IsShown())
    if count>PAGE_SIZE then
        moreInfo:SetText(string.format("%d–%d / %d",firstVisible,firstVisible+shown-1,count))
    else
        moreInfo:SetText(string.format("%d / %d",count,count))
    end
    dropdown:SetHeight(count==0 and 100 or (8+shown*ROW_HEIGHT+36))
    Tooltips.Hide(searchBox,true)
    Tooltips.Hide(input,true)
    dropdown:Show()
end

local function Render(query)
    activeQuery=query
    dropdown.suggestionLabels=nil
    if query=="" and input:HasFocus() then
        currentResults,dropdown.suggestionLabels=Search.Suggestions()
    else currentResults=Search.Query(query) end
    picked, firstVisible = 1, 1
    if (query == "" and #currentResults==0 and not (dropdown.suggestionLabels and Search.HasHistory())) or not frame:IsShown() or folded then
        dropdown:Hide()
        return
    end
    RenderRows()
end

dropdown:EnableMouseWheel(true)
dropdown:SetScript("OnMouseWheel", function(_, delta)
    if #currentResults <= PAGE_SIZE then return end
    firstVisible = math.max(1, math.min(#currentResults - PAGE_SIZE + 1,
        firstVisible - (delta > 0 and 2 or -2)))
    if picked < firstVisible or picked >= firstVisible + PAGE_SIZE then
        picked = firstVisible
    end
    RenderRows()
end)

dropdown:HookScript("OnHide",function()
    for _,row in ipairs(resultButtons)do
        row.button.searchMatch=nil
        Motion.Stop(row.selected,0)
        Motion.Stop(row.flash,0)
        if row.button._duelsPressFlash then Motion.Stop(row.button._duelsPressFlash,0) end
        row.enter:Hide()
        Tooltips.Hide(row.button,true)
    end
    Tooltips.Hide(resultFooter,true)
end)

function Header.CloseSearch(clear)
    dropdown:Hide()
    input:ClearFocus()
    if clear then input:SetText("") end
    currentResults={};dropdown.suggestionLabels=nil
end

input:SetScript("OnTextChanged", function(self)
    local query = self:GetText() or ""
    hint:SetShown(query == "")
    Render(query)
end)
input:SetScript("OnEditFocusGained", function(self)
    Tooltips.Hide(nil, true)
    Render(self:GetText() or "")
end)
input:SetScript("OnEnterPressed", function()
    local match = currentResults[picked] or currentResults[1]
    Header.CloseSearch(true)
    Search.Open(match)
end)
input:SetScript("OnEscapePressed", function()
    Header.CloseSearch(true)
end)
input:SetScript("OnArrowPressed", function(_, key)
    if #currentResults == 0 then return end
    local previous=picked
    picked = math.max(1, math.min(#currentResults,
        picked + (key == "DOWN" and 1 or -1)))
    if picked < firstVisible then firstVisible = picked end
    if picked >= firstVisible + PAGE_SIZE then
        firstVisible = picked - PAGE_SIZE + 1
    end
    RenderRows(previous~=picked)
end)
searchBox:EnableMouse(true)
searchBox:SetScript("OnMouseDown", function() input:SetFocus() end)
Tooltips.Bind(searchBox, function()
    if dropdown:IsShown() then return nil end
    return { title = L("Search Duels Reimagined"),
        detail = L("Find pages, settings, and available window actions.") }
end)
Tooltips.Bind(input, function()
    if dropdown:IsShown() then return nil end
    return { title = L("Search pages and settings"),
        detail = L("Type a name or keyword. Press Enter to open a result; Escape to clear.") }
end)

frame:HookScript("OnShow", Header.RefreshAutoPeek)
frame:HookScript("OnHide", function()
    Header.CloseSearch(true)
    Tooltips.Hide(nil, true)
    manualPeek = false
    moving = false
    movement:UnregisterEvent("PLAYER_STARTED_MOVING")
    movement:UnregisterEvent("PLAYER_STOPPED_MOVING")
    Header.Fold(false)
    Motion.Stop(frame, 1)
end)

Search.Register("header:close", "Close window", "Header",
    "Close the Duels Reimagined window", function() frame:Hide() end)
Search.Register("header:fold", "Fold window", "Header",
    "Collapse the window to its header; unfold it again", function()
        Header.Fold(not folded)
    end)
Search.Register("header:peek", "Peek behind the window", "Header",
    "Hold the eye button; automatic Peek while moving in Interface options",
    function()
        if ns.Navigation then ns.Navigation.SelectKey("options", "interface") end
    end)
