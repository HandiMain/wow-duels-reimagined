local _, ns = ...

-- Addon Status is a shared Retail/Forever *view*, not a roster or network
-- engine. The independent owners remain Core/Group and Core/Presence.
local Style, Chrome, Window = ns.Style, ns.Chrome, ns.Window
local Presence, Group, Widgets = ns.Presence, ns.Group, ns.Widgets
local C = Style.color
local Cards = ns.CompetitorCards
local Status = {}
ns.AddonStatus = Status
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) end
    return region
end

-- Keep the page's search and navigation contract available at login.
-- Build its visual tree once, only when the player visits the page.
local view
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterDeferredUIRoot("Addon Status") end
local function Build()
local root = CreateFrame("Frame", nil, Window.content)
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Addon Status",root) end
root:SetAllPoints(Window.content)
root:EnableMouse(false)
root:Hide()

local emblem = Chrome.Icon(root, "Community")
emblem:SetSize(34, 34)
emblem:SetPoint("TOPLEFT", root, "TOPLEFT", 25, -16)
local mark = Style.Fill(root, C.gold, "OVERLAY")
mark:ClearAllPoints()
mark:SetSize(7, 7)
mark:SetPoint("BOTTOMRIGHT", emblem, "BOTTOMRIGHT", -1, 1)

local heading = BindText(Style.Text(root, "Addon Status", 27, C.pale, nil, "display"),"Addon Status")
heading:SetPoint("TOPLEFT", root, "TOPLEFT", 69, -17)
local subtitle = BindText(Style.Text(root,
    "See which party or raid members are using Duels Reimagined.", 13, C.text),"See which party or raid members are using Duels Reimagined.")
subtitle:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -4)
local divider = Chrome.Divider(root, 500, 14)
divider:SetPoint("TOPLEFT", root, "TOPLEFT", 24, -99)
divider:SetPoint("TOPRIGHT", root, "TOPRIGHT", -25, -99)

-- A real scroll viewport supports full raids and smaller window dimensions.
-- The entire painted table is a single centered, responsive panel.
local scroll = CreateFrame("ScrollFrame", nil, root)
scroll:SetPoint("TOPLEFT", root, "TOPLEFT", 24, -126)
scroll:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -24, 90)
scroll:EnableMouseWheel(true)
local canvas = CreateFrame("Frame", nil, scroll)
canvas:SetSize(740, 250)
scroll:SetScrollChild(canvas)
local summary = CreateFrame("Frame", nil, canvas)
summary:SetPoint("TOP", canvas, "TOP", 0, 0)
summary:SetHeight(92)
Style.Skin(summary,C.nav,{corner=9,edge=C.gold,light=C.goldDim,dark=C.window,shine=.45,shade=.24,rim=.90})
local summaryCells={}
for i=1,6 do
    local cell=CreateFrame("Frame",nil,summary)
    local value=Style.Text(cell,"",24,C.pale,true)
    value:SetPoint("TOPLEFT",cell,"TOPLEFT",3,-32)
    value:SetPoint("TOPRIGHT",cell,"TOPRIGHT",-3,-32)
    value:SetJustifyH("CENTER")
    local label=Style.Text(cell,"",14,C.text)
    label:SetPoint("TOPLEFT",cell,"TOPLEFT",3,-61)
    label:SetPoint("TOPRIGHT",cell,"TOPRIGHT",-3,-61)
    label:SetJustifyH("CENTER");label:SetWordWrap(false)
    local icon=cell:CreateTexture(nil,"ARTWORK");icon:SetSize(22,22);icon:SetPoint("TOP",cell,"TOP",0,-6)
    local divider=cell:CreateTexture(nil,"BORDER");divider:SetColorTexture(.55,.40,.22,.48);divider:SetWidth(1)
    divider:SetPoint("TOPRIGHT",cell,"TOPRIGHT",0,-12);divider:SetPoint("BOTTOMRIGHT",cell,"BOTTOMRIGHT",0,12);divider:SetShown(i<6)
    summaryCells[i]={frame=cell,value=value,label=label,icon=icon}
end
local panel = CreateFrame("Frame", nil, canvas)
panel:SetPoint("TOP", canvas, "TOP", 0, -104)
panel:SetSize(740, 250)
Style.Skin(panel, C.window, {
    corner=9, edge=C.goldDim, light=C.goldDim, dark=C.window,
    shine=0.08, shade=0.06, rim=0.66,
})
local partyIcon = Chrome.Icon(panel, "Community")
partyIcon:SetSize(31, 31)
partyIcon:SetPoint("TOPLEFT", panel, "TOPLEFT", 19, -13)
local panelHeading = BindText(Style.Text(panel, "Your Party", 21, C.pale, nil, "display"),"Your Party")
panelHeading:SetPoint("LEFT", partyIcon, "RIGHT", 9, 0)
local panelDetail = Style.Text(panel, "", 12, C.muted)
panelDetail:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -18, -23)
panelDetail:SetJustifyH("RIGHT")

local columns = CreateFrame("Frame", nil, panel)
columns:SetPoint("TOPLEFT", panel, "TOPLEFT", 13, -65)
columns:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -13, -65)
columns:SetHeight(39)
Style.Fill(columns, C.nav)
Style.Border(columns, C.goldDim)
local columnName = BindText(Style.Text(columns, "PLAYER", 13, C.gold),"PLAYER")
local columnState = BindText(Style.Text(columns, "ADDON STATUS", 13, C.gold),"ADDON STATUS")
local columnVersion = BindText(Style.Text(columns, "VERSION", 13, C.gold),"VERSION")
columnName:SetPoint("LEFT", columns, "LEFT", 58, 0)

local rows = {}
local ROW_HEIGHT = 72
local ROW_GAP = 6
local function Row(index)
    if rows[index] then return rows[index] end
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(ROW_HEIGHT-ROW_GAP)
    row:EnableMouse(true)
    row.card=Cards.New(row)
    local portrait = row:CreateTexture(nil, "ARTWORK")
    portrait:SetSize(42, 42)
    portrait:SetPoint("LEFT", row, "LEFT", 24, 0)
    Chrome.Sharp(portrait)
    Cards.FrameIcon(row,portrait)
    local name = Style.Text(row, "", 18, C.text,true)
    name:SetPoint("LEFT", row, "LEFT", 80, 10)
    local classLabel=Style.Text(row,"",13,C.muted)
    classLabel:SetPoint("LEFT",row,"LEFT",80,-13);classLabel:SetWordWrap(false)
    name:SetWordWrap(false)
    local dot = row:CreateTexture(nil, "ARTWORK")
    dot:SetSize(18, 18)
    local state = Style.Text(row, "", 17, C.text,true)
    state:SetWordWrap(false)
    local detail=Style.Text(row,"",13,C.muted);detail:SetWordWrap(false)
    row.classLabel,row.detail=classLabel,detail
    local version = Style.Text(row, "", 14, C.text)
    version:SetWordWrap(false)
    local watermark=row:CreateTexture(nil,"ARTWORK",nil,0)
    watermark:SetSize(48,48);watermark:SetPoint("RIGHT",row,"RIGHT",-15,0)
    watermark:SetAlpha(.10);row.watermark=watermark
    row.portrait, row.name, row.dot, row.state, row.version =
        portrait, name, dot, state, version
    ns.Tooltips.Bind(row, function(self)
        local data = self.member
        if not data then return end
        local descriptions = {
            self="This is your game client.",
            confirmed="This player replied to a Duels Reimagined addon check.",
            checking="Waiting for a reply. Silence does not prove the addon is absent.",
            unknown="The player's addon has not been confirmed.",
            offline="Blizzard reports this group member is offline.",
        }
        return { title=data.fullName or data.name or Tr("Player"),
            detail=Tr(descriptions[data.status] or descriptions.unknown),
            anchor="RIGHT" }
    end)
    rows[index] = row
    return row
end

local empty = Style.Text(panel, "", 15, C.muted)
empty:SetJustifyH("CENTER")
empty:SetWordWrap(true)
empty:SetPoint("TOP", columns, "BOTTOM", 0, -38)

local note = BindText(Style.Text(root,
    "No response does not mean the addon is missing.", 13, C.text),"No response does not mean the addon is missing.")
note:SetJustifyH("CENTER")
note:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 32, 65)
note:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -32, 65)
note:SetWordWrap(false)

local check = Style.Action(root, "Check Again", "footer", {
    fill=C.button, edge=C.gold, light=C.goldDim,
    dark=C.window, hover=C.selected, text=C.pale,
})
BindText(check.label,"Check Again")
check:SetSize(196, 36)
check:SetPoint("BOTTOMRIGHT", root, "BOTTOM", -6, 20)
local diagnostics=Style.Action(root,"Diagnostics","footer",{plate="dark"})
BindText(diagnostics.label,"Diagnostics")
diagnostics:SetSize(196,36)
diagnostics:SetPoint("BOTTOMLEFT",root,"BOTTOM",6,20)
diagnostics:SetScript("OnClick",function() ns.DiagnosticsUI.Open() end)
if check.SetMotionScriptsWhileDisabled then
    check:SetMotionScriptsWhileDisabled(true)
end
local lastMessage
ns.Tooltips.Bind(check, function()
    local snap = Presence.GetSnapshot()
    if snap.mode ~= "party" and snap.mode ~= "raid" then
        return { title=Tr("Check Again"),
            detail=Tr("Join a party or raid to check other members.") }
    end
    if not snap.complete then
        return { title=Tr("Check Again"),
            detail=Tr("Wait until the group roster is available.") }
    end
    if snap.transport ~= "ready" then
        return { title=Tr("Check Again"),
            detail=Fmt("Blizzard's addon communication is %s. Try again later.",Tr(snap.transport or "unavailable")) }
    end
    return { title=Tr("Check Again"),
        detail=Tr("Ask group members running Duels Reimagined to reply. Checks are rate-limited, and an unanswered request proves nothing.") }
end)

local SCROLL_STEP = 42
local function ClampScroll()
    local maximum = math.max(0, canvas:GetHeight() - scroll:GetHeight())
    local value = math.max(0, math.min(maximum, scroll:GetVerticalScroll()))
    scroll:SetVerticalScroll(value)
end
local scrollbar = Widgets.ScrollBar(scroll, function()
    return scroll:GetHeight(), canvas:GetHeight(), scroll:GetVerticalScroll()
end, function(offset)
    scroll:SetVerticalScroll(offset)
end)
scroll:SetScript("OnMouseWheel", function(self, delta)
    local maximum = math.max(0, canvas:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(maximum,
        self:GetVerticalScroll() - delta * SCROLL_STEP)))
    scrollbar:Refresh()
end)
scroll:SetScript("OnVerticalScroll", function() scrollbar:Refresh() end)

local lastLayout
local function Layout(force)
    if not root:IsVisible() then return end
    local width = math.max(1, scroll:GetWidth())
    local geometry={width,scroll:GetHeight(),#rows,canvas:GetHeight(),ns.Settings.Get("fontScale")}
    if not force and ns.UIRefresh.Same(lastLayout,geometry,{1,2,3,4,5}) then
        ns.UIRefresh.Mark("Addon Status","layoutSkipped");ClampScroll();scrollbar:Refresh();return
    end
    lastLayout=geometry
    local display = math.max(310, math.min(1440, width - 36))
    summary:SetWidth(display)
    local cellW=display/6
    for i,cell in ipairs(summaryCells)do
        cell.frame:ClearAllPoints();cell.frame:SetPoint("TOPLEFT",summary,"TOPLEFT",(i-1)*cellW,0);cell.frame:SetSize(cellW,92)
        if Style.ConstrainText then Style.ConstrainText(cell.value,cellW-8,28,12);Style.ConstrainText(cell.label,cellW-8,20,10) end
    end
    panel:SetWidth(display)
    canvas:SetWidth(width)
    local statusX = math.floor(display * 0.46)
    local versionX = math.floor(display * 0.79)
    columnState:ClearAllPoints()
    columnState:SetPoint("LEFT", columns, "LEFT", statusX - 13, 0)
    columnVersion:ClearAllPoints()
    columnVersion:SetPoint("LEFT", columns, "LEFT", versionX - 13, 0)
    for _, row in ipairs(rows) do
        row:SetWidth(display - 26)
        row.name:SetWidth(math.max(65, statusX - 99))
        row.classLabel:SetWidth(math.max(65,statusX-99))
        row.dot:ClearAllPoints()
        row.dot:SetPoint("LEFT", row, "LEFT", statusX - 17, 10)
        row.state:ClearAllPoints()
        row.state:SetPoint("LEFT", row, "LEFT", statusX + 7, 10)
        row.detail:ClearAllPoints();row.detail:SetPoint("LEFT",row,"LEFT",statusX+7,-13)
        row.detail:SetWidth(math.max(80,versionX-statusX-31))
        row.detail:SetShown(display>=720)
        row.state:SetWidth(math.max(80, versionX - statusX - 31))
        row.state:SetJustifyH("LEFT");row.detail:SetJustifyH("LEFT");row.classLabel:SetJustifyH("LEFT")
        row.version:ClearAllPoints()
        row.version:SetPoint("LEFT", row, "LEFT", versionX - 13, 0)
        local wide=display>=1000
        row.watermark:SetShown(wide and row.member and Cards.KnownClass(row.member.classFile) or false)
        row.version:SetWidth(math.max(55, display - versionX - (wide and 90 or 28)))
    end
    empty:SetWidth(math.max(180, display - 60))
    ClampScroll()
    scrollbar:Refresh()
end

local colors = {
    confirmed={ 0.46, 0.85, 0.44 },
    checking={ 0.96, 0.71, 0.25 },
    unknown={ 0.62, 0.64, 0.68 },
    offline={ 0.49, 0.49, 0.51 },
    self={ 0.92, 0.73, 0.35 },
}
local statusNames = {
    confirmed="Confirmed", checking="Checking...",
    unknown="Not confirmed", offline="Offline", self="This client",
}
local function DrawRow(row, member, index)
    -- An open tooltip belongs to the old row contents until dismissed.
    if row.member then ns.Tooltips.Hide(row,true) end
    row.member = member
    row.watermark:SetShown(panel:GetWidth()>=1000 and Cards.KnownClass(member.classFile))
    Cards.Paint(row.card,member.classFile,member.status=="self",false)
    row.classLabel:SetText(member.class or Tr(Cards.ClassLabel(member.classFile)))
    Cards.Icon(row.watermark,member.classFile)
    local wr,wg,wb=Cards.Color(member.classFile);row.watermark:SetVertexColor(wr,wg,wb,1);row.watermark:SetAlpha(.10)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 13,
        -105 - (index - 1) * ROW_HEIGHT)
    local iconUV = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[member.classFile or ""]
    if iconUV then
        row.portrait:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        row.portrait:SetTexCoord(unpack(iconUV))
    else
        row.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        row.portrait:SetTexCoord(0, 1, 0, 1)
    end
    row.name:SetText(member.status == "self" and Tr("You") or
        (member.name or Tr("Unknown player")))
    local classColor = RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.classFile or ""]
    if classColor and member.status ~= "self" then
        row.name:SetTextColor(classColor.r, classColor.g, classColor.b)
    else
        row.name:SetTextColor(unpack(C.gold))
    end
    local color = colors[member.status] or colors.unknown
    Cards.StatusIcon(row.dot,member.status)
    row.state:SetText(Tr(statusNames[member.status] or "Not confirmed"))
    row.state:SetTextColor(unpack(color))
    local details={self="Your game client",confirmed="Addon response received",checking="Waiting for reply",unknown="No confirmed response",offline="Player is offline"}
    row.detail:SetText(Tr(details[member.status] or details.unknown))
    local displayed=ns.UpdateNotices and ns.UpdateNotices.DisplayVersion(member.version,member.channel) or member.version
    row.version:SetText(displayed or
        ((member.status == "self" or member.status == "confirmed")
            and Tr("Not reported") or "—"))
    row:Show()
end

local rowFields={"guid","name","fullName","class","classFile","status","version","channel"}
local function Refresh(force)
    if not root:IsVisible() then ns.UIRefresh.Mark("Addon Status","hidden");return end
    local snap = Presence.GetSnapshot()
    local hasGroup = snap.mode == "party" or snap.mode == "raid"
    local count = hasGroup and snap.complete and #snap.members or 0
    panelHeading:SetText(Tr(snap.mode == "raid" and "Your Raid" or
        snap.mode == "party" and "Your Party" or "Your Group"))
    panelDetail:SetText(count > 0 and Fmt("%d MEMBERS",count) or "")
    columns:SetShown(count > 0)
    if not hasGroup then
        empty:SetText(Tr("Join a party or raid to check which members use Duels Reimagined."))
    elseif not snap.complete then
        empty:SetText(Tr("Group information is temporarily unavailable. Wait for Blizzard to refresh the roster."))
    elseif count == 0 then
        empty:SetText(Tr("No group members were reported."))
    else
        empty:SetText("")
    end
    empty:SetShown(count == 0)
    local changed=0
    for i=1,count do
        local row,member=Row(i),snap.members[i]
        if force or not row:IsShown() or not ns.UIRefresh.Same(row.member,member,rowFields) then
            DrawRow(row,member,i);changed=changed+1
        else row.member=member;ns.UIRefresh.Mark("Addon Status","rowsSkipped") end
    end
    for i=count+1,#rows do
        if rows[i]:IsShown() then rows[i]:Hide();rows[i].member=nil;changed=changed+1 end
    end
    ns.UIRefresh.Mark("Addon Status",changed==0 and "unchanged" or (force or changed>=count) and "full" or "partial")
    local totals={self=0,confirmed=0,checking=0,unknown=0,offline=0}
    for i=1,count do local key=snap.members[i].status or "unknown";if totals[key]~=nil then totals[key]=totals[key]+1 end end
    local summaryKeys={"confirmed","checking","unknown","offline","self"}
    Cards.StatusIcon(summaryCells[1].icon,"self")
    summaryCells[1].value:SetText(Tr(snap.mode=="raid" and "Raid Summary" or "Party Summary"))
    summaryCells[1].value:SetTextColor(unpack(C.pale))
    summaryCells[1].label:SetText(Fmt("%d members",count))
    for i,key in ipairs(summaryKeys)do
        local cell=summaryCells[i+1]
        cell.value:SetText(tostring(totals[key]));cell.value:SetTextColor(unpack(colors[key]))
        cell.label:SetText(Tr(statusNames[key]));Cards.StatusIcon(cell.icon,key)
    end
    summary:SetShown(count>0)
    panel:ClearAllPoints();panel:SetPoint("TOP",canvas,"TOP",0,count>0 and -104 or 0)
    panel:SetHeight(count > 0 and (120 + count * ROW_HEIGHT) or 240)
    canvas:SetHeight(panel:GetHeight() + (count>0 and 110 or 6))
    local canCheck = hasGroup and snap.complete and snap.transport == "ready"
    check:SetEnabled(canCheck)
    check:SetAlpha(canCheck and 1 or 0.48)
    if not hasGroup then
        note:SetText(Tr("Group detection works on Retail and Forever."))
    elseif not snap.complete then
        note:SetText(Tr("The group roster must be readable before checking."))
    elseif snap.transport == "restricted" then
        note:SetText(Tr("Blizzard restricts addon messages on trial accounts and in some PvP areas."))
    elseif snap.transport ~= "ready" then
        note:SetText(Fmt("Addon communication is unavailable: %s",Tr(tostring(snap.transport))))
    else
        note:SetText(lastMessage or Tr("No response does not mean the addon is missing."))
    end
    Layout(force)
end

ns.UIRefresh.Register("Addon Status",function()return root:IsVisible()end,function()Refresh(false)end)
local function CheckNow()
    local accepted, reason = Presence.CheckNow()
    if accepted then
        lastMessage = Tr("Check sent. Waiting for group members to respond.")
    elseif reason == "cooldown" then
        lastMessage = Tr("Already checked recently. Try again in a moment.")
    elseif reason == "restricted" then
        lastMessage = Tr("Blizzard restricts addon communication for this account or area.")
    else
        lastMessage = Fmt("Check unavailable: %s",Tr(reason or "unknown reason"))
    end
    ns.UIRefresh.Run("Addon Status")
end
check:SetScript("OnClick", CheckNow)

local unsubscribe
root:SetScript("OnShow", function()
    lastMessage = nil
    if not unsubscribe then
        unsubscribe = Presence.Subscribe(function()ns.UIRefresh.Request("Addon Status")end)
    end
    ns.UIRefresh.Cancel("Addon Status");Refresh(true)
end)
root:SetScript("OnHide", function()
    ns.UIRefresh.Cancel("Addon Status");lastLayout=nil
    for _,row in ipairs(rows)do row.member=nil end
    if unsubscribe then unsubscribe(); unsubscribe = nil end
    if ns.Tooltips then ns.Tooltips.Hide(nil, true) end
end)
scroll:SetScript("OnSizeChanged", function() Layout() end)

local function SetScroll(offset)
    scroll:SetVerticalScroll(math.max(0, offset or 0))
    ClampScroll()
    scrollbar:Refresh()
end
return {root=root,scroll=scroll,refresh=Refresh,check=CheckNow,setScroll=SetScroll}
end

function Status.Show(on)
    if on==true and not view then view=Build() end
    if view then view.root:SetShown(on == true) end
end
function Status.Refresh()
    if not view then return end
    ns.UIRefresh.Cancel("Addon Status");view.refresh(true)
end
function Status.GetPageScroll(page)
    return page=="status" and view and view.scroll:GetVerticalScroll() or 0
end
function Status.SetPageScroll(page, offset)
    if page=="status" and view then view.setScroll(offset) end
end

ns.Search.Register("addonstatus:check", "Check Again", "Addon Status",
    "Ask your group which players are using Duels Reimagined",
    function()
        if ns.Navigation and ns.Navigation.SelectKey("addonstatus", "status")
            and view and view.root:IsVisible() then view.check() end
    end,
    function()
        local snap = Presence.GetSnapshot()
        return (snap.mode == "party" or snap.mode == "raid")
            and snap.complete and snap.transport == "ready"
    end)
