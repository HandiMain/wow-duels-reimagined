local _, ns = ...
local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Fmt(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) else region:SetText(source) end
    return region
end
-- Retail-only War Games view; Core/WarGames is the sole gameplay/API owner.
local Style, Chrome, Window = ns.Style, ns.Chrome, ns.Window
local Engine, Widgets = ns.WarGames, ns.Widgets
local C = Style.color
local View = {}
ns.WarGamesUI = View

local root = CreateFrame("Frame", nil, Window.content)
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("War Games",root) end
root:SetAllPoints(Window.content)
root:Hide()
local active = "player"
local unsubscribe
local openMenu
-- Request status belongs to Engine, not the view.

-- Reuse the same house icon atlas as Navigation and Addon Status.
local symbol = Chrome.Icon(root, "Hall")
symbol:SetSize(37, 37)
symbol:SetPoint("TOPLEFT", root, "TOPLEFT", 24, -16)
local title = BindText(Style.Text(root, "WAR GAMES", 28, C.pale, nil, "display"),"WAR GAMES")
title:SetPoint("TOPLEFT", root, "TOPLEFT", 70, -16)
local tagline = Style.Text(root,
    "Private arena challenges and spectating  |  Retail only", 13, C.text)
BindText(tagline,"Private arena challenges and spectating  |  Retail only")
tagline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
local scroll = CreateFrame("ScrollFrame", nil, root)
scroll:SetPoint("TOPLEFT", root, "TOPLEFT", 25, -147)
scroll:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -30, 14)
scroll:EnableMouseWheel(true)
local canvas = CreateFrame("Frame", nil, scroll)
canvas:SetSize(850, 485)
scroll:SetScrollChild(canvas)
local function Panel(y, height, heading)
    local frame = CreateFrame("Frame", nil, canvas)
    frame:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, -y)
    frame:SetSize(800, height)
    Style.Skin(frame, C.body, {corner=9, edge=C.goldDim,
        light=C.goldDim, dark=C.window, shade=0.12, shine=0.11, rim=0.82})
    local label = BindText(Style.Text(frame, heading, 19, C.pale, nil, "display"),heading)
    label:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -11)
    local headingRule = Style.Fill(frame, C.goldDim, "BORDER")
    headingRule:ClearAllPoints()
    headingRule:SetPoint("TOPLEFT", frame, "TOPLEFT", 17, -43)
    headingRule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -17, -43)
    headingRule:SetHeight(1)
    headingRule:SetAlpha(0.52)
    frame.heading = label
    return frame
end
local function Text(parent, caption, x, y, size, color)
    local s = BindText(Style.Text(parent, caption, size or 13, color or C.text),caption)
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    s:SetWordWrap(false)
    return s
end
local function Action(parent, caption, width, height)
    local b = Style.Action(parent, caption, "footer", {
        fill=C.button, edge=C.gold, light=C.goldDim,
        dark=C.window, hover=C.selected, text=C.pale,
    })
    BindText(b.label,caption)
    b:SetSize(width, height)
    return b
end
local function Small(parent, caption, width)
    local b = Style.Action(parent, caption, "footer", {
        fill=C.nav, edge=C.goldDim, light=C.goldDim,
        dark=C.window, hover=C.selected, text=C.text,
    })
    BindText(b.label,caption)
    b:SetSize(width, 30)
    return b
end

-- Reuse the exact Options font-menu controls and virtual scrolling.
-- The popup owner lives in Widgets; this page only supplies real choices.
local function CaptainPicker(parent, slot, page)
    local button=Widgets.ChoiceControl(parent, 235)
    ns.Tooltips.Bind(button, function()return {
        title=Tr("Battle.net captain"),
        detail=Tr("Choose a Battle.net friend. Online dots are shown only when Blizzard reports their status."),
    }end)
    button:SetScript("OnClick",function(self)
        local entries={
            {key=0, label=Tr("Clear captain"), detail=Tr("Leave this team captain unselected.")},
        }
        local friends=Engine.GetFriends()
        for _, friend in ipairs(friends) do
            entries[#entries+1]={
                key=friend.id, label=friend.displayName,
                online=friend.online, onlineSource=friend.onlineSource,detail=Tr(friend.availability),
            }
        end
        if #friends==0 then
            entries[#entries+1]={
                key=-1,label=Tr("No Battle.net friends available"),disabled=true,
                detail=Tr("Add a Battle.net friend before choosing a captain."),
            }
        end
        local cfg=Engine.GetConfig(page)
        local id
        if page=="player" then id=cfg.captain
        elseif slot==1 then id=cfg.captain1
        else id=cfg.captain2 end
        Widgets.OpenChoices(self, entries, id or 0, function(key)
            local captainID=key
            if captainID==0 then captainID=nil end
            Engine.SelectCaptain(page,slot,captainID)
        end)
    end)
    return button
end

-- Panels belong to canvas and are hidden as a set when the page switches.
local playerSetup = Panel(0,258,"YOUR TEAM")
local playerForm = Panel(0,301,"MATCH SETUP")
local hostForm = Panel(0,277,"HOST / SPECTATE")
local hostStatus = Panel(0,76,"MATCH STATUS")
local arenaStatus = Panel(0,76,"MATCH STATUS")
local playerTeam = Panel(0,300,"YOUR TEAM")
local enemyTeam = Panel(0,300,"ENEMY TEAM")
local hostTeam1 = Panel(0,258,"TEAM 1  •  5 FIGHTERS")
local hostTeam2 = Panel(0,258,"TEAM 2  •  5 FIGHTERS")
-- Neutral, distinct dark metallic bands; never faction artwork.
local function TeamBand(panel, tone)
    local band = Style.Fill(panel, tone, "BACKGROUND")
    band:ClearAllPoints()
    band:SetPoint("TOPLEFT",panel,"TOPLEFT",2,-2)
    band:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-2,-2)
    band:SetHeight(40)
    band:SetAlpha(0.60)
    panel.heading:ClearAllPoints()
    panel.heading:SetPoint("TOP",panel,"TOP",0,-11)
    panel.heading:SetJustifyH("CENTER")
end
TeamBand(hostTeam1, C.selected)
TeamBand(hostTeam2, C.track)
local vs = Style.Text(canvas,"VS",28,C.gold,nil,"display")
local matchHint = Text(arenaStatus,
    "Only information revealed by Blizzard is shown.",18,47,12,C.muted)
local waiting = Text(hostStatus,
    "Spectator rosters remain unknown until verified.",18,47,12,C.muted)
local msgPlayer = Text(playerForm,"",18,269,12,C.muted)
msgPlayer:SetPoint("TOPRIGHT",playerForm,"TOPRIGHT",-18,-269)
msgPlayer:SetWordWrap(true)
local captainStatus=Text(playerForm,"",408,153,12,C.muted)
captainStatus:SetPoint("TOPRIGHT",playerForm,"TOPRIGHT",-18,-153)
captainStatus:SetJustifyH("LEFT");captainStatus:SetWordWrap(true)
local hostAvailability=Text(hostForm,"",18,160,12,C.muted)
hostAvailability:SetPoint("TOPRIGHT",hostForm,"TOPRIGHT",-18,-160)
hostAvailability:SetJustifyH("LEFT")
local peerCheck=Small(playerForm,"Check captain",120)
peerCheck:SetPoint("TOPRIGHT",playerForm,"TOPRIGHT",-18,-99)
peerCheck:SetScript("OnClick",function() Engine.CheckCaptain() end)
peerCheck:Hide()
local msgHost = Text(hostForm,"",18,250,12,C.muted)
msgHost:SetPoint("TOPRIGHT",hostForm,"TOPRIGHT",-18,-250)
msgHost:SetJustifyH("CENTER")
msgHost:SetWordWrap(true)
local statusDivider = Style.Fill(hostForm, C.goldDim, "BORDER")
statusDivider:ClearAllPoints()
statusDivider:SetPoint("TOPLEFT",hostForm,"TOPLEFT",18,-233)
statusDivider:SetPoint("TOPRIGHT",hostForm,"TOPRIGHT",-18,-233)
statusDivider:SetHeight(1)
statusDivider:SetAlpha(0.65)

-- Engine owns the exact team size; the view is never limited to three.
local Cards=ns.CompetitorCards
local SETUP_ROW=76
local function Roster(parent, slots)
    local rows={}
    for i=1,slots do
        local f=CreateFrame("Frame",nil,parent)
        local step=parent==playerSetup and SETUP_ROW or 39
        f:SetPoint("TOPLEFT",parent,"TOPLEFT",15,-48-(i-1)*step)
        f:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-15,-48-(i-1)*step)
        f:SetHeight(step-5)
        f.card=Cards.New(f)
        local icon=f:CreateTexture(nil,"ARTWORK")
        icon:SetSize(parent==playerSetup and 44 or 25,parent==playerSetup and 44 or 25)
        icon:SetPoint("LEFT",f,"LEFT",13,0)
        Chrome.Sharp(icon);Cards.FrameIcon(f,icon)
        local name=Style.Text(f,"Awaiting player...",parent==playerSetup and 18 or 14,C.muted,true)
        name:SetPoint("LEFT",icon,"RIGHT",12,0)
        local role
        if parent==hostTeam1 or parent==hostTeam2 then
            role=Style.Text(f,"CAPTAIN",11,C.gold)
            role:SetPoint("RIGHT",f,"RIGHT",-11,0)
            role:Hide()
            name:SetPoint("RIGHT",role,"LEFT",-8,0)
        elseif parent==playerSetup then
            local status=Style.Text(f,"",16,C.muted,true)
            status:SetPoint("RIGHT",f,"RIGHT",-52,0)
            status:SetWidth(94);status:SetJustifyH("RIGHT")
            f.readyStatus=status
            local readyIcon=f:CreateTexture(nil,"ARTWORK");readyIcon:SetSize(18,18);readyIcon:SetPoint("RIGHT",status,"LEFT",-5,0);f.readyIcon=readyIcon
            name:ClearAllPoints()
            name:SetPoint("LEFT",icon,"RIGHT",12,9)
            local sub=Style.Text(f,"",13,C.muted)
            sub:SetPoint("LEFT",icon,"RIGHT",12,-13)
            sub:SetJustifyH("LEFT");sub:SetWordWrap(false)
            f.classLine=sub
            local spec=Style.Text(f,"",15,C.pale,true)
            spec:SetJustifyH("LEFT");spec:SetWordWrap(false)
            f.specLine=spec
            local assigned=Style.Text(f,"",15,C.text,true);assigned:SetJustifyH("LEFT");assigned:SetWordWrap(false)
            f.roleLine=assigned
            local action=Small(f,"...",31)
            action:SetPoint("RIGHT",f,"RIGHT",-8,0)
            f.profileAction=action
            action:SetScript("OnClick",function()
                if not f:IsVisible() or not action:IsVisible() or not action:IsEnabled() then return end
                local member=f.member;local id=member and member.guid
                local ok,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
                if not ok or combat~=false or type(id)~="string" or not ns.CompetitiveUI then return end
                if not ns.CompetitiveUI.OpenContextProfile(id) then msgPlayer:SetText(Tr("Duelist profile is not available for this player.")) end
            end)
            ns.Tooltips.Bind(action,function()return {title=Tr("View Duelist Profile"),detail=Tr("Open the existing profile when available.")}end)
            f:EnableMouse(true)
            ns.Tooltips.Bind(f,function(self)
                local member=self.member
                if not member then return {title=Tr("Empty team slot"),detail=Tr("No player reported for this slot.")} end
                local detail=(member.class or Cards.ClassLabel(member.classFile)).."\n"..Fmt("Specialization: %s",member.specName or Tr("Not reported")).."\n"..Fmt("Assigned role: %s",Cards.RoleLabel(member.assignedRole))
                if member.isLeader==true then detail=detail.."\n"..Tr("Group leader") end
                return {title=member.name or Tr("Player"),detail=detail}
            end)
        else
            name:SetPoint("RIGHT",f,"RIGHT",-9,0)
        end
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        rows[i]={frame=f,icon=icon,name=name,role=role}
    end
    return rows
end
local setupRows = Roster(playerSetup,5)
local ownArenaRows = Roster(playerTeam,5)
local enemyRows = Roster(enemyTeam,5)
local hostRows1 = Roster(hostTeam1,5)
local hostRows2 = Roster(hostTeam2,5)

local function SetRow(row, info, placeholder)
    local name = info and info.name
    local class = info and info.classFile
    local old=row.frame.member
    if old and (not info or old.guid~=info.guid or old.name~=info.name) then
        ns.Tooltips.Hide(row.frame,true)
        if row.frame.profileAction then ns.Tooltips.Hide(row.frame.profileAction,true)end
    end
    row.frame.member=info
    Cards.Paint(row.frame.card,class,info and info.isLeader==true,false)
    if row.frame.classLine then
        row.frame.classLine:SetText(info and ((info.isLeader==true and ("|cffffd66b"..Tr("Group leader").."|r  ·  ") or "")..(info.class or Cards.ClassLabel(class))) or "")
        row.frame.specLine:SetText(info and (info.specName or Tr("Spec not reported")) or "")
        row.frame.roleLine:SetText(info and (Cards.RoleIcon(info.assignedRole,18)..Cards.RoleLabel(info.assignedRole)) or "")
        local action=row.frame.profileAction
        local id=info and info.guid
        action:SetShown(info~=nil)
        local enabled=type(id)=="string" and id:match("^Player%-%w[%w%-]*$")~=nil
        action:SetEnabled(enabled);action:SetAlpha(enabled and 1 or .45)
    end
    row.name:SetText(name or Tr(placeholder or "Awaiting player..."))
    local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then row.name:SetTextColor(c.r,c.g,c.b)
    elseif name then row.name:SetTextColor(unpack(C.text))
    else row.name:SetTextColor(unpack(C.muted)) end
    local uv = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if uv then
        row.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        row.icon:SetTexCoord(unpack(uv))
    else
        row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        row.icon:SetTexCoord(0,1,0,1)
    end
end
local function FillRows(rows, members, size, placeholder, readiness)
    for i,row in ipairs(rows) do
        if i<=size then
            local member=members and members[i]
            SetRow(row,member,placeholder)
            if row.role then row.role:SetShown(i==1 and member~=nil) end
            if row.frame.readyStatus then
                local status=member and readiness and readiness.rows[i] or ""
                row.frame.readyStatus:SetText(Tr(status))
                local iconKey=status=="Ready" and "ready" or status=="Not ready" and "notready" or status=="Waiting" and "waiting" or status=="Offline" and "offline" or nil
                row.frame.readyIcon:SetShown(iconKey~=nil)
                if iconKey then Cards.StatusIcon(row.frame.readyIcon,iconKey) end
                local red=status=="Offline" or status=="Not ready"
                if status=="Ready" then row.frame.readyStatus:SetTextColor(.35,.85,.45)
                elseif red then row.frame.readyStatus:SetTextColor(.92,.36,.30)
                else row.frame.readyStatus:SetTextColor(unpack(C.muted)) end
            end
            row.frame:Show()
        else
            if row.frame.member or row.frame:IsShown() then
                row.frame.member=nil
                if row.frame.profileAction then
                    row.frame.profileAction:SetEnabled(false);row.frame.profileAction:Hide()
                    ns.Tooltips.Hide(row.frame.profileAction,true)
                end
                ns.Tooltips.Hide(row.frame,true)
                row.frame:Hide()
            end
        end
    end
end

local playerTeamInfo = Text(playerSetup,"Blizzard party / raid roster",18,19,12,C.muted)
playerTeamInfo:ClearAllPoints()
playerTeamInfo:SetPoint("TOPRIGHT",playerSetup,"TOPRIGHT",-140,-19)
local roleSummary=Text(playerSetup,"",18,16,15,C.pale)
roleSummary:SetWordWrap(false)
local compositionBand=CreateFrame("Frame",nil,playerSetup)
Style.Skin(compositionBand,C.nav,{corner=6,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.08,shade=.04,rim=.55})
local composition=Text(compositionBand,"",12,8,14,C.pale)
composition:SetPoint("TOPRIGHT",compositionBand,"TOPRIGHT",-12,-8)
composition:SetWordWrap(true)
local function PaintComposition(members,size)
    local roles={TANK=0,HEALER=0,DAMAGER=0,unknown=0}
    for _,m in ipairs(members)do local k=m.assignedRole;if not k or roles[k]==nil then k="unknown" end;roles[k]=roles[k]+1 end
    roleSummary:SetText(size.."v"..size.."  |  "..Cards.RoleIcon("TANK",14).."|cff77bfff"..Fmt("%d Tank",roles.TANK).."|r  "..Cards.RoleIcon("HEALER",14).."|cff8be67b"..Fmt("%d Healer",roles.HEALER).."|r  "..Cards.RoleIcon("DAMAGER",14).."|cffff9a83"..Fmt("%d DPS",roles.DAMAGER).."|r"..(roles.unknown>0 and ("  ·  "..Fmt("%d unreported",roles.unknown)) or ""))
    composition:SetText(#members>0 and Fmt("Group Analysis  ·  %d/%d group members  ·  %s",#members,size,Cards.Composition(members)) or Tr("Group Analysis  ·  Group composition not available"))
end
local readyButton=Small(playerSetup,"Ready Check",112)
readyButton:SetPoint("TOPRIGHT",playerSetup,"TOPRIGHT",-16,-8)
readyButton:SetScript("OnClick",function() Engine.ReadyCheck() end)
ns.Tooltips.Bind(readyButton,function()
    return {title=Tr("Ready Check"),detail=Tr(Engine.GetReadyCheckReason() or "Start Blizzard's native ready check.")}
end)
playerTeamInfo:SetJustifyH("RIGHT")
local playerBrackets={}
local hostBrackets={}
local function Brackets(parent,page,y,store)
    local heading=Text(parent,"Bracket",19,y,13,C.text)
    for i,bracket in ipairs(Engine.Brackets) do
        local b=Small(parent,bracket.."v"..bracket,76)
        b:SetPoint("TOPLEFT",parent,"TOPLEFT",126+(i-1)*84,-y+6)
        local choiceTint=Style.Fill(b,C.selected,"ARTWORK")
        choiceTint:SetAllPoints(b)
        choiceTint:SetAlpha(0)
        b.choiceTint=choiceTint
        b:SetScript("OnClick",function() Engine.SelectBracket(page,bracket) end)
        store[i]=b
    end
    return heading
end
Brackets(playerForm,"player",53,playerBrackets)
local hostBracketLabel = Brackets(hostForm,"host",63,hostBrackets)
BindText(hostBracketLabel,"Match Format")

local playerCaptainLabel=Text(playerForm,"Opposing captain",19,102,13)
local playerCaptain=CaptainPicker(playerForm,1,"player")
playerCaptain:SetPoint("TOPLEFT",playerForm,"TOPLEFT",162,-99)
local playerMapLabel=Text(playerForm,"Arena",19,148,13)
local playerMap = ns.WarGamesArenaPicker.CreatePreview(playerForm,"player")
playerMap:SetPoint("TOPLEFT",playerForm,"TOPLEFT",162,-143)
playerMap:Resize(235)
-- Match mode uses the same compact switch and tooltip treatment as Options.
-- It is not an addon preference; no SavedVariables or Reset control.
local function TournamentToggle(parent,page)
    return Widgets.ToggleRow(parent,"Tournament Rules",
        "Use Blizzard tournament match mode; no brackets or results are tracked.",
        function(enabled)
            Engine.SelectTournamentRules(page,enabled)
        end)
end
local playerTournament=TournamentToggle(playerForm,"player")
local playerSend=Action(playerForm,"Send Challenge",180,34)
playerSend:SetPoint("TOPRIGHT",playerForm,"TOPRIGHT",-18,-185)

local hostCaptain1Label=Text(hostForm,"Team 1 Captain",17,60,13)
local hostCaptain1=CaptainPicker(hostForm,1,"host")
local hostCaptain2Label=Text(hostForm,"Team 2 Captain",271,60,13)
local hostCaptain2=CaptainPicker(hostForm,2,"host")
local hostMapLabel=Text(hostForm,"Arena",525,60,13)
local hostMap=ns.WarGamesArenaPicker.CreatePreview(hostForm,"host")
local hostTournament=TournamentToggle(hostForm,"host")
local hostSend=Action(hostForm,"Request Spectator Match",260,36)
hostSend:SetPoint("TOPRIGHT",hostForm,"TOPRIGHT",-18,-180)

-- Both arena controls use one shared, visual Blizzard-art-only selector.
-- Selection is committed to Engine only after Select Arena; Cancel is inert.
ns.Tooltips.Bind(playerSend,function()
    return {title=Tr("Send Challenge"),
        detail=Tr(Engine.GetReason("player") or
            "Ask Blizzard to challenge the selected captain's team. Entry is not guaranteed.")}
end)
ns.Tooltips.Bind(hostSend,function()
    return {title=Tr("Request Spectator Match"),
        detail=Tr(Engine.GetReason("host") or
            "Ask Blizzard to arrange a match for two team captains. Spectator entry is not guaranteed.")}
end)
playerSend:SetScript("OnClick",function()
    Engine.Request("player")
end)
hostSend:SetScript("OnClick",function()
    Engine.Request("host")
end)

-- Reserve a real gutter BEFORE painting panels, not after the scrollbar
-- overlaps them. The full scroll viewport width includes the 12px track
-- and its hit area (and a small visual breathing gap).
local SCROLL_LEFT, SCROLL_RIGHT, SCROLLBAR_GUTTER = 25, 30, 22
-- Reflow a compact toggle and the request action on one horizontal row;
-- no extra panel height or second scrollbar owner is necessary.
local function PlaceMatchControls(panel,toggle,action,width,top)
    local toggleWidth=math.max(160,math.min(290,width-36-action:GetWidth()-18))
    toggle:ClearAllPoints()
    toggle:SetPoint("TOPLEFT",panel,"TOPLEFT",18,-top-3)
    toggle:SetWidth(toggleWidth)
    toggle:LayoutForWidth(toggleWidth,true)
    action:ClearAllPoints()
    action:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-18,-top)
end
local function UsableCanvasWidth()
    -- The first OnShow can precede the ScrollFrame's width propagation.
    -- root is anchored to the already-sized main content, so computing
    -- from its anchors works on first display AND on later resizes.
    local width = root:GetWidth()
    if not width or width < 1 then width = Window.content:GetWidth() end
    return math.max(1, width-SCROLL_LEFT-SCROLL_RIGHT-SCROLLBAR_GUTTER)
end

-- Panel geometry stays inside the usable canvas, whether the track is
-- visible, hidden, or being dragged, at the default or resized window.
local function Position(frame,x,y,w,h)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",x,-y)
    frame:SetSize(w,h)
end
local lastLayout
local function Layout(force)
    if not root:IsVisible() then return end
    local w=UsableCanvasWidth()
    local signature={w,scroll:GetHeight(),active,Engine.InArena(),Engine.GetConfig("player").bracket,Engine.GetConfig("host").bracket,ns.Settings.Get("fontScale")}
    if not force and ns.UIRefresh.Same(lastLayout,signature,{1,2,3,4,5,6,7}) then ns.UIRefresh.Mark("War Games layout","layoutSkipped");return end
    lastLayout=signature
    -- Scroll child spans the viewport while panels and VS remain inside
    -- the scrollbar-safe content width. Prevents auto-size reflow overlap.
    canvas:SetWidth(w+SCROLLBAR_GUTTER)
    local inArena=Engine.InArena()
    local half=(w-72)/2
    local secondX=w-half
    if active=="player" then
        if inArena then
            Position(playerTeam,0,0,half,258)
            Position(enemyTeam,secondX,0,half,258)
            Position(arenaStatus,0,274,w,78)
            vs:ClearAllPoints()
            vs:SetPoint("CENTER",canvas,"TOPLEFT",w/2,-145)
            canvas:SetHeight(366)
        else
            local size=Engine.GetConfig("player").bracket
            local teamHeight=104+SETUP_ROW*size
            Position(playerForm,0,0,w,301)
            Position(playerSetup,0,317,w,teamHeight)
            canvas:SetHeight(329+teamHeight)
            PlaceMatchControls(playerForm,playerTournament,playerSend,w,229)
            local cardW=w-30
            for _,row in ipairs(setupRows)do
                local spec,role=row.frame.specLine,row.frame.roleLine
                local detailed=cardW>=660
                spec:ClearAllPoints();spec:SetPoint("LEFT",row.frame,"LEFT",cardW*.38,0);spec:SetWidth(math.max(1,cardW*.23-12));spec:SetShown(detailed)
                role:ClearAllPoints();role:SetPoint("LEFT",row.frame,"LEFT",cardW*.62,0);role:SetWidth(math.max(1,cardW*.38-180));role:SetShown(detailed)
                local nameW=math.max(65,(detailed and cardW*.36 or cardW-180)-76)
                row.name:SetWidth(nameW);row.frame.classLine:SetWidth(nameW)
            end
            roleSummary:ClearAllPoints();roleSummary:SetPoint("TOPLEFT",playerSetup,"TOPLEFT",w*.28,-19);roleSummary:SetWidth(w*.38);roleSummary:SetShown(w>=800)
            compositionBand:ClearAllPoints();compositionBand:SetPoint("TOPLEFT",playerSetup,"TOPLEFT",18,-(55+SETUP_ROW*size));compositionBand:SetPoint("TOPRIGHT",playerSetup,"TOPRIGHT",-18,-(55+SETUP_ROW*size));compositionBand:SetHeight(38)
        end
    elseif inArena then
        Position(hostTeam1,0,0,half,258)
        Position(hostTeam2,secondX,0,half,258)
        Position(hostStatus,0,274,w,78)
        vs:ClearAllPoints()
        vs:SetPoint("CENTER",canvas,"TOPLEFT",w/2,-145)
        canvas:SetHeight(366)
    else
        Position(hostForm,0,0,w,277)
        -- Four aligned columns prevent labels and captain selectors from
        -- colliding at the default and minimum supported window sizes.
        local gap=12
        local col=(w-36-3*gap)/4
        local x={18,18+col+gap,18+2*(col+gap),18+3*(col+gap)}
        local function At(control,left,top,width)
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT",hostForm,"TOPLEFT",left,-top)
            if width then control:SetWidth(width) end
        end
        At(hostBracketLabel,x[1],60)
        At(hostMapLabel,x[2],60)
        At(hostCaptain1Label,x[3],60)
        At(hostCaptain2Label,x[4],60)
        local bracketWidth=(col-8)/3
        for i,button in ipairs(hostBrackets) do
            At(button,x[1]+(i-1)*(bracketWidth+4),85,bracketWidth)
        end
        At(hostMap,x[2],85,col)
        hostMap:Resize(col)
        At(hostCaptain1,x[3],85,col)
        At(hostCaptain2,x[4],85,col)
        PlaceMatchControls(hostForm,hostTournament,hostSend,w,180)
        Position(hostTeam1,0,294,half,258)
        Position(hostTeam2,secondX,294,half,258)
        vs:ClearAllPoints()
        vs:SetPoint("CENTER",canvas,"TOPLEFT",w/2,-440)
        canvas:SetHeight(565)
    end
    local max=math.max(0,canvas:GetHeight()-scroll:GetHeight())
    scroll:SetVerticalScroll(math.max(0,math.min(max,scroll:GetVerticalScroll())))
end
local scrollbar=Widgets.ScrollBar(scroll,function()
    return scroll:GetHeight(),canvas:GetHeight(),scroll:GetVerticalScroll()
end,function(offset) scroll:SetVerticalScroll(offset) end)
scroll:SetScript("OnMouseWheel",function(self,delta)
    local max=math.max(0,canvas:GetHeight()-self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(max,
        self:GetVerticalScroll()-delta*42)))
    scrollbar:Refresh()
end)
scroll:SetScript("OnVerticalScroll",function() scrollbar:Refresh() end)
ns.UIRefresh.Register("War Games layout",function()return root:IsVisible()end,function()Layout();scrollbar:Refresh()end)
local function RequestLayout()ns.UIRefresh.Request("War Games layout")end
scroll:SetScript("OnSizeChanged",RequestLayout)
root:HookScript("OnSizeChanged",RequestLayout)

-- Render setup messages separately from roster and arena layout.
local function PaintSetupStatus(playerOther,hostA,hostB,selectedPlayerMap,selectedHostMap,team,readiness)
    local playerReason=Engine.GetReason("player")
    local hostReason=Engine.GetReason("host")
    playerSend:SetEnabled(not playerReason)
    hostSend:SetEnabled(not hostReason)
    playerSend:SetAlpha(playerReason and 0.48 or 1)
    hostSend:SetAlpha(hostReason and 0.48 or 1)
    msgPlayer:SetText(Tr(playerReason or Engine.GetMessage("player") or
        "Challenge requests require the opposing captain to accept."))
    msgHost:SetText(Tr(hostReason or Engine.GetMessage("host") or
        "Captains and full team lists are not automatically shared with spectators."))
    local mapLabel=selectedPlayerMap and (selectedPlayerMap.clientReported and "Client-listed arena" or "Reference arena; availability unverified") or ""
    local availability=playerOther and playerOther.availability or "Captain not selected"
    local peerStatus=Engine.GetPeerStatus()
    captainStatus:SetText(peerStatus and Tr(peerStatus) or Fmt("%s  |  %s",Tr(availability),Tr(mapLabel)))
    peerCheck:SetShown(Engine.PeerTestingEnabled())
    peerCheck:SetEnabled(Engine.CanCommunicate()==true and playerOther~=nil and playerOther.route~=nil)
    local hostMapSource=selectedHostMap and (selectedHostMap.clientReported and "Client-listed arena" or "Reference arena") or "No arena"
    hostAvailability:SetText(Fmt("Team 1: %s  |  Team 2: %s  |  %s",Tr(hostA and hostA.availability or "Unselected"),Tr(hostB and hostB.availability or "Unselected"),Tr(hostMapSource)))
    playerTeamInfo:SetText(team.complete and (readiness.active and Fmt("%d/%d ready",readiness.ready,readiness.total)
        or Fmt("%d group members",#team.members)) or Tr("Group unavailable"))
end
function View.Refresh()
    if not root:IsVisible() then return end
    local inArena=Engine.InArena()
    if inArena and ns.WarGamesArenaPicker then
        ns.WarGamesArenaPicker.Close()
    end
    local c=Engine.GetConfig(active)
    if not c then return end
    local cfgPlayer=Engine.GetConfig("player")
    local cfgHost=Engine.GetConfig("host")
    playerTournament:SetChecked(cfgPlayer.tournamentRules)
    hostTournament:SetChecked(cfgHost.tournamentRules)
    playerTournament:RefreshColors()
    hostTournament:RefreshColors()
    for i,button in ipairs(playerBrackets) do
        local chosen=Engine.Brackets[i]==cfgPlayer.bracket
        button.label:SetTextColor(unpack(chosen and C.pale or C.text))
        button.choiceTint:SetAlpha(chosen and 0.48 or 0)
    end
    for i,button in ipairs(hostBrackets) do
        local chosen=Engine.Brackets[i]==cfgHost.bracket
        button.label:SetTextColor(unpack(chosen and C.pale or C.text))
        button.choiceTint:SetAlpha(chosen and 0.48 or 0)
    end
    local playerOther=Engine.GetCaptain("player",1)
    local hostA=Engine.GetCaptain("host",1)
    local hostB=Engine.GetCaptain("host",2)
    playerCaptain.label:SetText(playerOther and playerOther.displayName or Tr("Choose opposing captain"))
    hostCaptain1.label:SetText(hostA and hostA.displayName or Tr("Team 1 captain"))
    hostCaptain2.label:SetText(hostB and hostB.displayName or Tr("Team 2 captain"))
    local maps=Engine.GetMaps()
    local selectedPlayerMap=maps[cfgPlayer.map]
    local selectedHostMap=maps[cfgHost.map]
    playerMap:Refresh(selectedPlayerMap)
    hostMap:Refresh(selectedHostMap)
    local team=Engine.GetTeam(true)
    local own=team.complete and not team.stale and team.members or {}
    local readiness=Engine.GetReadiness(team)
    FillRows(setupRows,own,math.min(5,cfgPlayer.bracket),nil,readiness)
    PaintComposition(own,cfgPlayer.bracket)
    local readyReason=Engine.GetReadyCheckReason()
    readyButton:SetEnabled(not readyReason);readyButton:SetAlpha(readyReason and .48 or 1)
    FillRows(ownArenaRows,own,math.min(5,cfgPlayer.bracket))
    FillRows(enemyRows,Engine.GetOpponents(),math.min(5,cfgPlayer.bracket),
        "Awaiting opponent...")
    local first, second = {}, {}
    if hostA then first[1]={name=hostA.displayName} end
    if hostB then second[1]={name=hostB.displayName} end
    FillRows(hostRows1,first,math.min(5,cfgHost.bracket))
    FillRows(hostRows2,second,math.min(5,cfgHost.bracket))
    hostTeam1.heading:SetText(Fmt("TEAM 1  •  %d FIGHTERS",cfgHost.bracket))
    hostTeam2.heading:SetText(Fmt("TEAM 2  •  %d FIGHTERS",cfgHost.bracket))
    PaintSetupStatus(playerOther,hostA,hostB,selectedPlayerMap,selectedHostMap,team,readiness)
    local phase,phaseLabel=Engine.GetMatchStatus()
    playerTeam.heading:SetText(Tr(phase=="ordinary_arena" and "YOUR ARENA TEAM" or "YOUR TEAM"))
    enemyTeam.heading:SetText(Tr(phase=="ordinary_arena" and "ARENA OPPONENTS" or "ENEMY TEAM"))
    matchHint:SetText(Tr(phaseLabel))
    waiting:SetText(Fmt("%s — spectator rosters not confirmed.",Tr(phaseLabel)))
    -- Selected host captains are labels only, never proof of arena membership.
    if inArena then
        FillRows(hostRows1,{},math.min(5,cfgHost.bracket),"Roster not observed")
        FillRows(hostRows2,{},math.min(5,cfgHost.bracket),"Roster not observed")
    end
    playerSetup:SetShown(active=="player" and not inArena)
    playerForm:SetShown(active=="player" and not inArena)
    playerTeam:SetShown(active=="player" and inArena)
    enemyTeam:SetShown(active=="player" and inArena)
    arenaStatus:SetShown(active=="player" and inArena)
    hostForm:SetShown(active=="host" and not inArena)
    hostTeam1:SetShown(active=="host")
    hostTeam2:SetShown(active=="host")
    hostStatus:SetShown(active=="host" and inArena)
    vs:SetShown(inArena or active=="host")

    ns.UIRefresh.Run("War Games layout")
end
local function Visible(tab)
    if ns.WarGamesArenaPicker then ns.WarGamesArenaPicker.Close() end
    if active~=tab then Widgets.CloseChoices() end
    active=tab
    local wasShown=root:IsShown()
    root:Show()
    if wasShown then View.Refresh() end
end
function View.Show(tab)
    if tab~="player" and tab~="host" then
        if ns.WarGamesArenaPicker then ns.WarGamesArenaPicker.Close() end
        root:Hide(); return
    end
    Visible(tab)
end
function View.GetPageScroll() return scroll:GetVerticalScroll() end
function View.SetPageScroll(_,value)
    if type(value)~="number" then value=0 end
    scroll:SetVerticalScroll(math.max(0,value))
    scrollbar:Refresh()
end
root:SetScript("OnShow",function()
    if not unsubscribe then unsubscribe=Engine.Subscribe(View.Refresh) end
    lastLayout=nil
    Engine.InvalidateFriends()
    Engine.Refresh()
    -- One single next-frame reflow resolves first-show order where anchors
    -- are not yet measured. No timers loop or stay active while hidden.
    RequestLayout()
end)
root:SetScript("OnHide",function()
    ns.UIRefresh.Cancel("War Games layout");lastLayout=nil
    if unsubscribe then unsubscribe(); unsubscribe=nil end
    if ns.WarGamesArenaPicker then ns.WarGamesArenaPicker.Close() end
    Widgets.CloseChoices()
    ns.Tooltips.Hide(nil,true)
end)
ns.Search.Register("wargames:challenge","Send War Game Challenge",
    "War Games","Prepare a private arena match for your group",
    function() if ns.Navigation then ns.Navigation.SelectKey("wargames","player") end end,
    function() return ns.Client.IsRetail() end)
ns.Search.Register("wargames:spectate","Host / Spectate War Game",
    "War Games","Choose two captains and arrange a spectator War Game",
    function() if ns.Navigation then ns.Navigation.SelectKey("wargames","host") end end,
    function() return ns.Client.IsRetail() end)

-- Match options are searchable but remain on their match setup panels.
local function FindTournament(page,target)
    if not (ns.Navigation and ns.Navigation.SelectKey("wargames",page)) then return end
    scroll:SetVerticalScroll(0)
    scrollbar:Refresh()
    if ns.Feedback then ns.Feedback.PulseTarget(target) end
end
ns.Search.Register("wargames:tournament:player","Tournament Rules — Players",
    "War Games / Players","Toggle tournament rules for an arena challenge",
    function() FindTournament("player",playerTournament) end,
    function() return ns.Client.IsRetail() end)
ns.Search.Register("wargames:tournament:host","Tournament Rules — Host",
    "War Games / Host","Toggle tournament rules for a spectator match",
    function() FindTournament("host",hostTournament) end,
    function() return ns.Client.IsRetail() end)
