local _,ns=...
-- Character Sheet and Inspect share one read-only profile and placement owner.
-- Only this module positions its own panel; native and provider frames are read-only.
local I={};ns.InspectCompanion=I
local S,C,R=ns.Style,ns.Style.color,ns.RuntimeSafety
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function Read(fn,...)
    local ok,a=R.ReadFive(fn,...);if ok then return a end
end
local function Finite(n)return type(n)=="number" and n==n and math.abs(n)<10000000 end
local function Safe()
    return ns.Client.IsSupported() and Read(InCombatLockdown)==false
        and not (ns.EditMode and ns.EditMode.IsActive()) and not ns.CompetitivePreview.IsActive()
end
local function Visible(frame)
    return frame and Read(frame.IsVisible,frame)==true
end
-- Convert independently scaled rectangles to a shared root (UIParent or sheet).
function I.Rect(frame,rootScale)
    if not frame or not Finite(rootScale) or rootScale<=0 then return end
    local ok,x,y,w,h=R.ReadFive(frame.GetRect,frame)
    local scale=Read(frame.GetEffectiveScale,frame)
    if not ok or not Finite(x) or not Finite(y) or not Finite(w) or not Finite(h)
        or w<=0 or h<=0 or not Finite(scale) or scale<=0 then return end
    local k=scale/rootScale
    return {l=x*k,b=y*k,r=(x+w)*k,t=(y+h)*k}
end
-- Candidate placement is pure, deterministic, and never clamps over an obstacle.
-- Prefer an adjacent side, then above/below, then edges of visible companion frames.
function I.FindDock(area,anchor,obstacles,w,h)
    local gap=8
    if area.r-area.l<w+2*gap or area.t-area.b<h+2*gap then return end
    local function Clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
    local y=Clamp(anchor.t-h,area.b+gap,area.t-h-gap)
    local x=Clamp(anchor.l,area.l+gap,area.r-w-gap)
    local function Try(a,b)
        if a<area.l+gap or b<area.b+gap or a+w>area.r-gap or b+h>area.t-gap then return end
        for _,q in ipairs(obstacles)do
            if a<q.r+4 and a+w>q.l-4 and b<q.t+4 and b+h>q.b-4 then return end
        end
        return a,b
    end
    local candidates={{anchor.r+gap,y},{anchor.l-w-gap,y},{x,anchor.b-h-gap},{x,anchor.t+gap}}
    for _,q in ipairs(obstacles)do
        candidates[#candidates+1]={q.r+gap,y};candidates[#candidates+1]={q.l-w-gap,y}
        candidates[#candidates+1]={x,q.b-h-gap};candidates[#candidates+1]={x,q.t+gap}
    end
    for _,p in ipairs(candidates)do local a,b=Try(p[1],p[2]);if a then return a,b end end
end
local obstacleNames={"CharacterFrame","InspectFrame","InspectUITabs","InspectFrameModeTab1","InspectFrameModeTab2",
    "CharacterFrameTab1","CharacterFrameTab2","CharacterFrameTab3","CharacterFrameModeTabs",
    "CharacterFrameInsetRight","EUI_CharSheet_StatsPanel","InspectModelFrame","InspectModelFramebg",
    "CCS_InspectCompare","CCS_TalentCompareframe","ccsmi_sf","CCSf","ccs_sf","ccsm_sf","ccsrf_sf","NarciMiniTalentTree"}
function I.Bounds(frame)
    local scale=Read(UIParent.GetEffectiveScale,UIParent)
    local area,anchor=I.Rect(UIParent,scale),I.Rect(frame,scale)
    if not area or not anchor then return end
    local obstacles={anchor}
    local function Add(f)
        if not Visible(f) or f==frame then return true end
        local w,h=Read(f.GetWidth,f),Read(f.GetHeight,f)
        if Finite(w) and Finite(h) and (w<=0 or h<=0) then return true end
        local q=I.Rect(f,scale)
        if not q then return false end
        obstacles[#obstacles+1]=q;return true
    end
    for _,name in ipairs(obstacleNames)do if not Add(_G[name]) then return end end
    local talents=_G.NarciMiniTalentTree
    if Visible(talents) and not Add(talents.SideTab) then return end
    -- The main Duels window may cover the companion, but cannot move it.
    -- Only native sheets and their provider extensions participate in docking.
    return area,anchor,obstacles
end
local function Loaded(name)
    local query=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return Read(query,name)==true
end
-- Detection is not a claim that a third-party feature is enabled or verified.
function I.IntegrationStatus()
    return {ellesmere=Loaded("EllesmereUIBlizzardSkin") and "Loaded" or "Not loaded",
        chonky=Loaded("ChonkyCharacterSheet") and "Loaded" or "Not loaded",
        narcissus=not ns.Client.IsRetail() and "Unavailable" or Loaded("Narcissus") and "Loaded" or "Not loaded"}
end
local driver=CreateFrame("Frame")
local hooked,inspectHooked,panel,compactButton
local characterHooks={}
local boundGuid,requestedGuid,elapsed,dataElapsed,lastKey,lastDock
local activeMode,localSummary,localDirty=nil,nil,true
-- Both character sheets have a horizontal sidebar selector. Its buttons can
-- be reparented or extended by other addons. Never change their layout or state.
local tab,embedded,selected
local watched=setmetatable({},{__mode="k"})
local function CloseTab()
    if not selected then return end
    selected=false
    tab.glow:Hide()
    if embedded then embedded:Hide() end
    lastKey=nil
end
local function ToggleTab()
    if not Safe() or Visible(hooked) or not I.CharacterVisible()
        or not ns.Settings.Get("inspectCompanionEnabled") then return end
    if selected then CloseTab() else selected=true;tab.glow:Show() end
    I.Refresh()
end
local function MakeTab(sheet)
    local b=CreateFrame("Button",nil,sheet)
    b:Hide();b:SetFrameLevel(sheet:GetFrameLevel()+30)
    b.Icon=b:CreateTexture(nil,"ARTWORK");b.Icon:SetAllPoints()
    b.Icon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
    local function Glow(layer,alpha)
        local g=b:CreateTexture(nil,layer)
        g:SetAllPoints();g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        g:SetTexCoord(.19,.81,.19,.81);g:SetBlendMode("ADD");g:SetVertexColor(1,.74,.22,alpha)
        return g
    end
    b.glow=Glow("OVERLAY",.95);b.glow:Hide();Glow("HIGHLIGHT",.6)
    b:SetScript("OnClick",ToggleTab)
    if ns.Tooltips then ns.Tooltips.Bind(b,function()return {title=L("Duelist Profile")}end) end
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Character profile tab",b) end
    return b
end
-- First try immediately after the native buttons, then before them. Advance
-- past each obstruction, shrinking only our icon if either end is tight.
function I.FindTabSlot(pane,first,last,occupied)
    local cy=(first.t+first.b)/2
    local size=math.min(36,first.t-first.b,first.r-first.l)
    for w=size,24,-2 do
        local y=cy+w/2
        for direction=1,-1,-2 do
            local x=direction==1 and last.r+5 or first.l-w-5
            while x>=pane.l+3 and x+w<=pane.r-3 do
                local nextX=x
                for _,q in ipairs(occupied) do
                    if x<q.r+3 and x+w>q.l-3 and y>q.b and y-w<q.t then
                        nextX=direction==1 and math.max(nextX,q.r+4) or math.min(nextX,q.l-w-4)
                    end
                end
                if x==nextX then return x,y,w end
                x=nextX
            end
        end
    end
end
local function Watch(button)
    if watched[button] or not button.HookScript then return end
    local event=Read(button.HasScript,button,"OnClick") and "OnClick" or "OnMouseUp"
    if pcall(button.HookScript,button,event,CloseTab) then watched[button]=true end
end
local function LayoutTab(sheet)
    local row=_G.PaperDollSidebarTabs
    local host=ns.Client.IsRetail() and (_G.CharacterFrameInsetRight or sheet.InsetRight) or sheet.RightPaneHost
    if not Visible(row) or not Visible(host) or Read(sheet.IsRightPaneCollapsed,sheet) then return end
    local scale=Read(sheet.GetEffectiveScale,sheet)
    local box,pane=I.Rect(sheet,scale),I.Rect(host,scale)
    -- Some Retail skins resize the inset separately and put the native
    -- tab strip above it. Measure the live controls without moving them.
    local skinned=ns.Client.IsRetail() and (Loaded("ChonkyCharacterSheet") or Loaded("EllesmereUIBlizzardSkin"))
    local pad=skinned and 64 or 8
    if not box or not pane or pane.l<(box.l+box.r)/2 or pane.r>box.r+(skinned and 300 or 8)
        or pane.b<box.b-pad or pane.t>box.t+pad then return end
    local occupied,buttons,first,last={},{},nil,nil
    for i=1,4 do
        local button=_G["PaperDollSidebarTab"..i]
        if Visible(button) then
            local r=I.Rect(button,scale)
            if not r then return end
            Watch(button);buttons[#buttons+1]=button
            if not first or r.l<first.l then first=r end
            if not last or r.r>last.r then last=r end
            occupied[#occupied+1]=r
        end
    end
    if not first or first.r<pane.l or last.l>pane.r or first.b>pane.t+(skinned and 48 or 24) then return end
    local function Collect(parent)
        if not parent or not parent.GetChildren then return end
        local children={pcall(parent.GetChildren,parent)}
        if not children[1] then return end
        for i=2,#children do
            local f=children[i]
            if R.Accessible(f) and f and f~=tab and f~=row and f~=host and f~=embedded
                and not Read(f.IsForbidden,f) and Visible(f) then
                local r=I.Rect(f,scale)
                if r and r.t>first.b and r.b<first.t and r.r>pane.l and r.l<pane.r
                    and (parent==row or r.t-r.b<80 or Read(f.IsObjectType,f,"Button")) then
                    local _,_,anchor=R.ReadFive(f.GetPoint,f,1)
                    if not tab or anchor~=tab then occupied[#occupied+1]=r end
                    if Read(f.IsObjectType,f,"Button") then Watch(f) end
                end
            end
        end
    end
    Collect(row);Collect(host);Collect(sheet);Collect(_G.PaperDollFrame)
    for _,button in ipairs(buttons) do Collect(button) end
    local x,y,w=I.FindTabSlot(pane,first,last,occupied)
    if not x then return end
    local top=math.min(pane.t,first.b-8)
    local width,height=pane.r-pane.l-6,top-pane.b-4
    if width<165 or height<290 or width>(skinned and 440 or 360) or first.t>box.t+(skinned and 70 or 2) or first.b<pane.b then return end
    if not tab then tab=MakeTab(sheet) end
    local level=math.max(sheet:GetFrameLevel()+30,(Read(row.GetFrameLevel,row) or 0)+3,(Read(host.GetFrameLevel,host) or 0)+3)
    if Read(tab.GetFrameLevel,tab)~=level then tab:SetFrameLevel(level) end
    x,y=x-box.l,y-box.t
    if tab.drX~=x or tab.drY~=y or tab.drW~=w then
        tab:ClearAllPoints();tab:SetPoint("TOPLEFT",sheet,"TOPLEFT",x,y);tab:SetSize(w,w)
        tab.drX,tab.drY,tab.drW=x,y,w
    end
    tab.x,tab.y,tab.width,tab.height=pane.l-box.l+3,box.t-top,width,height
    tab:Show()
    return true
end
function I.InvalidateLocal() localDirty=true end
-- PaperDoll visibility is the actual character tab, not just CharacterFrame.
function I.CharacterVisible()
    return Visible(_G.CharacterFrame) and Visible(_G.PaperDollFrame)
        and not Visible(_G.ReputationFrame) and not Visible(_G.TokenFrame)
end
local function Mode()
    if Visible(hooked) then return "inspect",hooked end
    if I.CharacterVisible() then return "own",_G.CharacterFrame end
end
local function LocalProfile(v)
    if localDirty then
        localSummary=ns.PublicProfile.LocalSummary()
        localDirty=false
    end
    return localSummary and localSummary.scope=="LOCAL" and localSummary.guid==v.guid and localSummary or nil
end
local W,H,CW,CH=242,308,178,34
local function Hide()
    if panel then panel:Hide() end
    if embedded then embedded:Hide() end
    if compactButton then compactButton:Hide() end
    lastDock=nil;lastKey=nil
end
local function Stop(clear)
    CloseTab()
    if tab then tab:Hide() end
    driver:SetScript("OnUpdate",nil);driver:UnregisterEvent("INSPECT_READY")
    Hide();requestedGuid=nil;activeMode=nil;localSummary=nil;localDirty=true
    if clear then boundGuid=nil end
end
local function Identity(frame)
    if not Safe() or not Visible(frame) then return end
    local unit=R.Plain(frame.unit,nil,"string")
    if not unit then return end
    local v=ns.Group.ReadCompetitiveIdentity(unit,true)
    if not v or not v.guid or not v.fullName then return end
    local me=ns.Group.ReadPlayerIdentity("player")
    if not me or not me.guid or v.guid==me.guid then return end
    return v
end
local function OwnIdentity()
    if not Safe() then return end
    if not selected or not I.CharacterVisible() then return end
    return ns.Group.ReadCompetitiveIdentity("player")
end
local function Valid(s,id)
    return ns.PublicProfile.ValidReceipt(s,id)
end
local function Snapshot(v)
    local owner=ns.PublicProfile
    local s=owner.Snapshot()
    local live=Valid(s,v.guid)
    if live then return live,false,false end
    local cached=owner.Cached(v.guid)
    local previous=Valid(cached,v.guid)
    if previous then return previous,true,false end
    local waiting=s.enabled and s.peer and s.peer.guid==v.guid and s.state=="checking"
    return nil,false,waiting==true
end
local function Place(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Text(parent,size,color,x,y,w,h,align)
    local t=S.Text(parent,"",size,color)
    t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false)
    Place(t,parent,x,y,w,h);return t
end
local function Set(t,value)
    t:SetText(value==nil and "—" or tostring(value))
    if S.ConstrainText then S.ConstrainText(t,t:GetWidth(),t:GetHeight(),8) end
end
local function Action(parent,label,click)
    local b=S.Action(parent,L(label),"footer",{plate="profileTabOff",plateCorner=9,studioFeedback=true,fontSize=13,text=C.text,tooltip=false})
    b:SetScript("OnClick",click);return b
end
local function Click()
    if not Safe() or not ns.Settings.Get("inspectCompanionEnabled") or ns.CompetitiveUI.IsPlayerCardOpen() then return end
    local mode=Mode()
    if mode~=activeMode then return end
    if mode=="own" then
        if OwnIdentity() then ns.CompetitiveUI.OpenMyProfile() end
        return
    end
    local v=Identity(hooked)
    if not v or v.guid~=boundGuid then return end
    local owner=ns.PublicProfile
    local profile,cached,waiting=Snapshot(v)
    if profile then
        if cached then ns.CompetitiveUI.OpenCachedProfile(v.guid)
        else ns.CompetitiveUI.OpenContextProfile(v.guid) end
    elseif not waiting and owner.CanRequest(v.guid,v) then
        local ok,why=owner.RequestFor(v.guid,v)
        if not ok and why=="Please wait before sending again." then
            if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then DEFAULT_CHAT_FRAME:AddMessage(L(why)) end
        else requestedGuid=v.guid end
    end
    lastKey=nil;dataElapsed=1
end
local function BuildSlots(panel,x,y,spacing)
    panel.slots={}
    for i=1,3 do
        local slot=ns.PersonalRecordsUI.ProfileSkin.Surface(panel,"row")
        Place(slot,panel,x+(i-1)*spacing,y,41,38)
        slot.icon=slot:CreateTexture(nil,"ARTWORK");slot.icon:SetPoint("CENTER");slot.icon:SetSize(30,30)
        slot.laurel=S.ProfileMark(slot,4)
        slot.laurel:SetPoint("CENTER");slot.laurel:SetSize(32,32)
        slot.number=Text(slot,12,C.pale,0,0,41,38,"CENTER")
        slot.number:SetText(tostring(i))
        slot:EnableMouse(true)
        if ns.Tooltips then ns.Tooltips.Bind(slot,function()
            local row=slot.row
            if row then return {title=L(row.title),detail=L(activeMode=="own" and (row.description or "Local data") or "Reported by player; completion not independently verified.")} end
        end)end
        panel.slots[i]=slot
    end
end
local function Stripe(parent,x,y,w,h,r,g,b,a,layer)
    local t=parent:CreateTexture(nil,layer or "BORDER")
    t:SetColorTexture(r,g,b,a);Place(t,parent,x,y,w,h)
    return t
end
local function Heading(parent,y)
    local bar=CreateFrame("Frame",nil,parent)
    Place(bar,parent,7,y,204,26)
    S.Fill(bar,{.18,.105,.055,1})
    S.Plate(bar,"profilePanel",{corner=9,center=false,layer="BORDER"})
    return Text(bar,14,C.text,9,0,186,26,"CENTER")
end
local function BuildSidebar(sheet)
    -- Cover the stats and scrollbar together. The underlying pane stays
    -- intact, including the player's selection and scroll position.
    local cover=CreateFrame("Frame",nil,sheet)
    cover:Hide();cover:SetFrameStrata("HIGH");cover:SetFrameLevel(sheet:GetFrameLevel()+30)
    cover:EnableMouse(true);cover:EnableMouseWheel(true);cover:SetScript("OnMouseWheel",function()end)
    S.Fill(cover,{.075,.052,.036,1})
    S.Plate(cover,"profileShell",{corner=11,center=false,layer="BORDER"})
    local body=CreateFrame("Frame",nil,cover)
    cover.body=body;body:SetSize(218,380);body:SetPoint("CENTER")
    Stripe(body,4,4,210,29,.28,.16,.07,.27)
    body.title=Text(body,18,C.gold,8,4,202,29,"CENTER")
    Stripe(body,6,33,206,1,.65,.43,.20,.45)
    body.rank=ns.CompetitiveUI.CreateRankEmblem(body,74,true,true)
    Place(body.rank,body,9,42,74,74)
    body.rankName=Text(body,16,C.gold,88,49,121,23)
    body.name=Text(body,14,C.text,88,73,121,20)
    body.track=Stripe(body,88,101,110,5,.24,.21,.18,1)
    body.progress=Stripe(body,88,101,110,5,.98,.69,.16,1,"ARTWORK")
    body.record=Heading(body,123)
    body.metrics={}
    for i,label in ipairs({"Wins","Losses","Win rate"})do
        local y=150+(i-1)*25
        local color=i==1 and {.4,1,.18,1} or i==2 and {1,.26,.16,1} or C.pale
        body.metrics[i]={label=label,caption=Text(body,14,C.text,21,y,110,24),
            value=Text(body,15,color,132,y,65,24,"RIGHT")}
        Stripe(body,14,y+24,190,1,.6,.4,.19,.3)
    end
    body.achievementTitle=Heading(body,233)
    BuildSlots(body,32,271,56)
    body.action=Action(body,"Open My Profile",Click)
    Place(body.action,body,10,331,198,30)
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Character profile pane",cover) end
    return cover
end
local function ShowProgress(body,p)
    local xp,span=p and p.levelXP,p and p.nextLevelXP
    local known=Finite(xp) and Finite(span) and span>0 and xp>=0 and xp<=span
    body.track:SetShown(known)
    body.progress:SetShown(known and xp>0)
    if known and xp>0 then body.progress:SetWidth(110*xp/span) end
end
local function BuildPanel(parent)
    local panel=CreateFrame("Frame",nil,parent)
    panel:SetSize(W,H);panel:SetFrameStrata("HIGH");panel:EnableMouse(true);panel:Hide()
    S.Skin(panel,C.body,{corner=12,depth=false,shine=0,shade=0,rim=0})
    S.Plate(panel,"profileShell",{corner=12,center=false,layer="OVERLAY",sublevel=2})
    panel.title=Text(panel,18,C.pale,10,7,222,25,"CENTER")
    panel.name=Text(panel,14,C.text,10,34,222,20,"CENTER")
    panel.source=Text(panel,11,C.muted,9,55,224,19,"CENTER")
    panel.rank=ns.CompetitiveUI.CreateRankEmblem(panel,72,true,true)
    Place(panel.rank,panel,8,79,72,72)
    panel.rankName=Text(panel,16,C.pale,84,81,148,23)
    panel.rating=Text(panel,25,C.gold,84,104,148,31)
    panel.season=Text(panel,11,C.muted,84,137,148,18)
    panel.metrics={}
    for i,label in ipairs({"Wins","Losses","Win rate"})do
        local x=8+(i-1)*76
        local box=ns.PersonalRecordsUI.ProfileSkin.Surface(panel,"card")
        Place(box,panel,x,163,74,45)
        box.caption=Text(box,11,C.muted,3,2,68,17,"CENTER")
        box.value=Text(box,17,i==1 and {0.49,0.92,0.30,1} or i==2 and {1,0.28,0.20,1} or C.pale,3,19,68,23,"CENTER")
        box.label=label;panel.metrics[i]=box
    end
    panel.achievementTitle=Text(panel,12,C.muted,10,210,222,18,"CENTER")
    BuildSlots(panel,55,230,45)
    panel.action=Action(panel,"View Duelist Profile",Click)
    Place(panel.action,panel,10,274,222,26)
    return panel
end
local function Ensure()
    if panel then return end
    panel=BuildPanel(UIParent)
    compactButton=Action(UIParent,"View Duelist Profile",Click)
    compactButton:SetFrameStrata("HIGH");compactButton:SetSize(CW,CH);compactButton:Hide()
    if ns.DiagnosticAudit then
        ns.DiagnosticAudit.RegisterUIRoot("Inspect companion",panel)
        ns.DiagnosticAudit.RegisterUIRoot("Inspect companion button",compactButton)
    end
end
local function Paint(v,mode,panel)
    local own=mode=="own"
    local p,cached,waiting
    if own then p=LocalProfile(v) else p,cached,waiting=Snapshot(v) end
    local stats=p and p.stats
    local report=p and p.rating
    local unranked=p and p.unranked==true
    local pins=p and p.appearance and p.appearance.pins or {}
    local canRequest=not own and not p and not waiting and ns.PublicProfile.CanRequest(v.guid,v)
    local state=own and (p and "Local data" or "Local data unavailable") or p and (cached and "CACHED • NOT LIVE" or "SHARED PROFILE • PEER REPORTED")
        or waiting and "Requesting profile..." or requestedGuid==v.guid and "Profile unavailable" or "Duelist Profile"
    local action=own and "Open My Profile" or p and "View Duelist Profile" or waiting and "Waiting" or "Request profile"
    local key=table.concat({mode,v.guid,v.name or "",L(state),L(action),tostring(canRequest),
        tostring(p and p.duelLevel),tostring(p and p.levelXP),tostring(p and p.nextLevelXP),
        tostring(unranked),tostring(report and report.season),tostring(report and report.rating),tostring(report and report.placed),
        tostring(report and report.peak),tostring(stats and stats.wins),tostring(stats and stats.losses),
        tostring(stats and stats.winRate),table.concat(pins,",")},"|")
    if key==lastKey then return end
    lastKey=key
    Set(panel.title,L("Duelist Profile"))
    local level=p and p.duelLevel and F("Duel Level %d",p.duelLevel)
    if own then
        Set(panel.name,level or L("Local data unavailable"))
        Set(panel.record,L("Duel Record"))
        ShowProgress(panel,p)
    else
        Set(panel.name,(v.name or v.fullName)..(level and "  •  "..level or ""))
        Set(panel.source,L(state))
    end
    local rank=ns.PublicProfile.DisplayRank(p)
    panel.rank.Paint(rank,report and report.rating,report and report.season,own and "LOCAL" or "PUBLIC_PROFILE")
    -- The default crest is neutral art if no rank was shared. Do not expose
    -- an Unranked tooltip or status as a factual claim about an unknown peer.
    panel.rank:EnableMouse(rank~=nil)
    panel.rank:Show()
    if rank then
        Set(panel.rankName,rank.division and F("%s %s",L(rank.name),({"I","II","III","IV"})[rank.division]) or L(rank.name))
    else Set(panel.rankName,L("Rating unavailable")) end
    if not own then
        Set(panel.rating,report and report.rating);Set(panel.season,report and F("Season %d",report.season))
    end
    local values={stats and stats.wins,stats and stats.losses,stats and stats.winRate and string.format("%.1f%%",stats.winRate*100)}
    for i,m in ipairs(panel.metrics)do Set(m.caption,L(m.label));Set(m.value,values[i])end
    Set(panel.achievementTitle,L(own and "Achievements" or "Achievement Showcase"))
    local model=p and (own and p.showcase or not own and ns.AchievementShowcase.PeerModel(pins))
    for i,slot in ipairs(panel.slots)do
        local pin=pins[i];slot.row=pin and model and model.byId[pin] or nil
        slot.icon:SetShown(slot.row~=nil)
        slot.laurel:SetShown(slot.row==nil);slot.number:SetShown(slot.row==nil)
        if slot.row then ns.AchievementUI.PaintAchievementIcon(slot.icon,pin,false,slot) end
    end
    for _,button in ipairs({panel.action,not own and compactButton or nil})do
        if own then button.label:SetText(L(action)) else Set(button.label,L(action)) end
        button:SetEnabled(own or p~=nil or canRequest==true)
    end
end
local function Tick(dt)
    local mode,frame=Mode()
    if not mode or not Safe() or not ns.Settings.Get("inspectCompanionEnabled") then
        Stop(not Visible(hooked));return
    end
    if mode~=activeMode then
        Hide();activeMode=mode;localSummary=nil;localDirty=true
    end
    if mode~="own" or not LayoutTab(frame) then
        CloseTab()
        if tab then tab:Hide() end
    end
    if mode=="own" and not selected then return end
    local v=mode=="own" and OwnIdentity() or mode=="inspect" and Identity(hooked)
    if not v or (mode=="inspect" and v.guid~=boundGuid) or ns.CompetitiveUI.IsPlayerCardOpen() then Hide();return end
    if mode=="own" then
        if not embedded then embedded=BuildSidebar(frame) end
        local key=string.format("%.2f:%.2f:%.2f:%.2f",tab.x,tab.y,tab.width,tab.height)
        if lastDock~=key then
            Place(embedded,frame,tab.x,tab.y,tab.width,tab.height)
            embedded.body:SetScale(math.min(tab.width/218,tab.height/380))
            lastDock=key
        end
        if not lastKey or localDirty then Paint(v,mode,embedded.body) end
        embedded:Show()
        return
    end
    local area,anchor,obstacles=I.Bounds(frame)
    if not area then Hide();return end
    local x,y=I.FindDock(area,anchor,obstacles,W,H)
    local small=false
    if not x then x,y=I.FindDock(area,anchor,obstacles,CW,CH);small=true end
    if not x then Hide();return end
    Ensure()
    local f=small and compactButton or panel
    local other=small and panel or compactButton
    other:Hide()
    local key=string.format("%s:%.2f:%.2f",small and "button" or "panel",x-area.l,y-area.b)
    if key~=lastDock then
        f:ClearAllPoints();f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x-area.l,y-area.b);lastDock=key
    end
    f:Show()
    dataElapsed=(dataElapsed or 0)+(dt or 0)
    if not lastKey or dataElapsed>=.75 then
        dataElapsed=0;Paint(v,mode,panel)
    end
end
function I.Refresh()
    if not Safe() or not ns.Settings.Get("inspectCompanionEnabled") or not Mode() then
        Stop(not Visible(hooked));return
    end
    elapsed=0;dataElapsed=1;localDirty=true
    if Visible(hooked) then driver:RegisterEvent("INSPECT_READY") else driver:UnregisterEvent("INSPECT_READY") end
    -- Only while a supported native character window is visible: live provider
    -- bounds can change without a WoW event. Local content is invalidated on change.
    driver:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        local interval=activeMode=="own" and .4 or .2
        if elapsed>=interval then local step=elapsed;elapsed=0;Tick(step) end
    end)
    Tick(0)
end
local function BindIdentity(v)
    if not v then return end
    if boundGuid~=v.guid then Hide();requestedGuid=nil;boundGuid=v.guid end
    I.Refresh()
end
local function HookInspect()
    local f=_G.InspectFrame
    if f and hooked~=f and type(f.HookScript)=="function" then
        if hooked then Stop(true) end
        hooked=f
        f:HookScript("OnShow",function(self)if hooked==self then boundGuid=nil;I.Refresh() end end)
        f:HookScript("OnHide",function(self)if hooked==self then Stop(true);I.Refresh() end end)
    end
    if not inspectHooked and type(InspectUnit)=="function" and type(hooksecurefunc)=="function" then
        inspectHooked=true
        hooksecurefunc("InspectUnit",function(unit)
            local v=Identity(hooked)
            local u=R.Plain(unit,nil,"string")
            local actual=u and ns.Group.ReadPlayerIdentity(u)
            if v and actual and actual.guid==v.guid then BindIdentity(v) end
        end)
    end
end
local function HookCharacter()
    for _,name in ipairs({"CharacterFrame","PaperDollFrame","ReputationFrame","TokenFrame"})do
        local frame=_G[name]
        if frame and not characterHooks[frame] and type(frame.HookScript)=="function" then
            characterHooks[frame]=true
            frame:HookScript("OnShow",function()I.Refresh() end)
            frame:HookScript("OnHide",function()CloseTab();I.Refresh() end)
        end
    end
end
if ns.DiagnosticAudit then
    ns.DiagnosticAudit.RegisterDeferredUIRoot("Inspect companion")
    ns.DiagnosticAudit.RegisterDeferredUIRoot("Inspect companion button")
end
for _,event in ipairs({"PLAYER_LOGIN","ADDON_LOADED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD"})do
    driver:RegisterEvent(event)
end
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="PLAYER_REGEN_DISABLED" then Stop(false)
    elseif event=="PLAYER_ENTERING_WORLD" then Stop(true);HookInspect();HookCharacter();I.Refresh()
    elseif event=="INSPECT_READY" then
        local v=Identity(hooked)
        local guid=R.Plain(arg,nil,"string")
        -- A background inspect reply must not silently retarget an open card.
        if v and guid==v.guid and (not boundGuid or boundGuid==guid) then BindIdentity(v) end
    elseif event=="PLAYER_REGEN_ENABLED" then I.Refresh()
    elseif event=="PLAYER_LOGIN" or arg=="Blizzard_InspectUI" or arg=="Blizzard_CharacterUI" or arg=="Blizzard_CharacterFrame" then
        HookInspect();HookCharacter();I.Refresh()
    end
end)
