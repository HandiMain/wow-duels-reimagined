local _,ns=...
local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Fmt(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) else region:SetText(source) end
    return region
end
-- One tournament view inside the shared window; no gameplay or network calls.
local U={};ns.TournamentUI=U
local S,C,W=ns.Style,ns.Style.color,ns.Widgets
local T=ns.TournamentState
local R=ns.TournamentRegistration
local Population=ns.CompetitiveScope
local root=CreateFrame("Frame",nil,ns.Window.content)
root:SetAllPoints(ns.Window.content);root:Hide()
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Tournaments",root) end
function U.PaintEmblem(t)
    -- Reuse an existing authored medal/emblem crop, no new asset dependency.
    t:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelAchievementArt.png")
    t:SetTexCoord(778/1024,890/1024,154/1024,234/1024)
    ns.Chrome.Sharp(t)
end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y)
    f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,txt,size,color,align)
    local f=BindText(S.Text(p,txt,size,color),txt)
    f:SetJustifyH(align or "LEFT");f:SetJustifyV("MIDDLE");f:SetWordWrap(true)
    return f
end
local function TextAt(f,p,x,y,w,h)
    Place(f,p,x,y,w,h)
end
local function Panel(p,caption)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=9,edge=C.goldDim,light=C.goldDim,dark=C.window,shade=.12,shine=.11,rim=.82})
    f.heading=Label(f,caption,18,C.pale)
    local line=S.Fill(f,C.goldDim,"BORDER")
    line:ClearAllPoints();line:SetPoint("TOPLEFT",f,"TOPLEFT",12,-38)
    line:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-38);line:SetHeight(1);line:SetAlpha(.55)
    return f
end
local function Header(f,w) TextAt(f.heading,f,12,6,w-24,28) end
local function Button(p,label,key,primary)
    local b=S.Action(p,label,"footer",{plate=primary and "hall" or "dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    b:SetScript("OnClick",function()
        if ns.Navigation then
            if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click") end
            ns.Navigation.SelectKey("tournaments",key)
        end
    end)
    BindText(b.label,label)
    ns.Tooltips.Bind(b,function()return {title=Tr(label),detail=Tr("Open this tournament page.")}end)
    return b
end
local title=Label(root,"TOURNAMENTS",27,C.pale)
title:SetPoint("TOPLEFT",root,"TOPLEFT",70,-15)
local emblem=root:CreateTexture(nil,"ARTWORK");U.PaintEmblem(emblem)
emblem:SetSize(43,36);emblem:SetPoint("TOPLEFT",root,"TOPLEFT",24,-15)
local subtitle=Label(root,"Community 1v1 duel tournaments",13,C.text)
subtitle:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-4)
-- Width is assigned by the shared page layout below.
local scroll=CreateFrame("ScrollFrame",nil,root)
scroll:SetPoint("TOPLEFT",root,"TOPLEFT",24,-133)
scroll:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",-28,15)
scroll:EnableMouseWheel(true)
local canvas=CreateFrame("Frame",nil,scroll);canvas:SetSize(800,500);scroll:SetScrollChild(canvas)
-- One read-only community strip for host, browsing, and future event details.
local community=Panel(canvas,"Tournament community")
community:Hide()
local labels,values={},{}
local titles={"Game client","Region","Ruleset","Faction"}
for index,caption in ipairs(titles) do
    labels[index]=Label(community,caption,11,C.muted)
    values[index]=Label(community,"Unavailable",15,C.pale)
end
local communityNote=Label(community,"Automatically detected. These settings cannot be changed.",12,C.muted)
local displayedKey
local function RefreshCommunity()
    local s=Population.GetCurrent()
    local modes={normal="PvE",pvp="PvP",rp="RP",["rp-pvp"]="RP-PvP",hardcore="Hardcore",retail="Standard"}
    values[1]:SetText(Tr(s.client=="retail" and "Retail" or s.client=="forever" and "Forever" or "Unavailable"))
    values[2]:SetText(Tr(s.region=="EU" and "Europe (EU)" or s.region=="US" and "Americas (US)" or "Unavailable"))
    values[3]:SetText(Tr(modes[s.ruleset] or "Unavailable"))
    values[4]:SetText(Tr(s.faction or "Unavailable"))
    local color=s.faction=="Alliance" and {0.40,0.67,1,1} or s.faction=="Horde" and {1,0.39,0.32,1} or C.pale
    values[4]:SetTextColor(unpack(color))
    displayedKey=Population.Key(s)
    communityNote:SetText(Tr(displayedKey and "Automatically detected. Only this community can participate." or
        "Community unavailable or unsupported. Hosting and joining are unavailable."))
    return displayedKey
end
local function LayoutCommunity(w)
    local cols=w>=600 and 4 or 2
    local rows=4/cols
    local h=80+rows*44
    Place(community,canvas,0,0,w,h);Header(community,w)
    local cell=(w-24)/cols
    for index=1,4 do
        local x=12+((index-1)%cols)*cell
        local y=43+math.floor((index-1)/cols)*44
        TextAt(labels[index],community,x,y,cell-6,16)
        TextAt(values[index],community,x,y+16,cell-6,25)
    end
    TextAt(communityNote,community,12,43+rows*44,w-24,32)
    return h+12
end
local pages={}
local function Page(key)
    local f=CreateFrame("Frame",nil,canvas);f:SetAllPoints(canvas);f:Hide();pages[key]=f;return f
end
local overview=Page("overview")
local overviewView,privateControlsTop
local browse=Page("browse")
local browseView
local host=Page("host")
local hostView
local function LayoutHost(w)
    if not T.IsPageAvailable("host") then
        if hostView then hostView.Hide() end
        return 1
    end
    if not hostView then
        hostView=ns.TournamentHost.New(host,{
            refreshCommunity=RefreshCommunity,
            published=function()
                if not (ns.Navigation and ns.Navigation.SelectKey("tournaments","manage")) then U.Show("manage") end
            end})
    end
    return hostView.Show(w,Population.GetCurrent(),displayedKey)
end
local championPage=Page("champions")
local championView,completedView,selectedResult,selectedScope,archiveOffset
local mine=Page("my-tournament")
local participantViews={}
participantViews.lobbyPage=Page("lobby")
local brackets=Page("brackets")
local bracketPanel=Panel(brackets,"Brackets")
bracketPanel.detail=Label(bracketPanel,"No tournament bracket available.",15,C.muted,"CENTER")
local bracketView
-- Explicit rehearsal views. Normal browsing never contains test events.
local organizer=Page("manage")
local organizerView

local function Action(parent,label,fn)
    local b=S.Action(parent,label,"footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    BindText(b.label,label)
    b:SetScript("OnClick",fn);return b
end
local feedback=""
local active
-- Keep the hot Layout closure at its existing compiler headroom.
participantViews.shareButton=Action(root,"Share Tournament",function()
    if participantViews.shareSource and ns.CommunitySharing then ns.CommunitySharing.Open(participantViews.shareSource) end
end)
participantViews.shareButton:SetSize(144,32);participantViews.shareButton:SetPoint("TOPRIGHT",root,"TOPRIGHT",-28,-15);participantViews.shareButton:Hide()
participantViews.meetingButton=Action(root,"Show Meeting Zone",function()
    if participantViews.meetingSource and ns.TournamentMeetingMap and not ns.TournamentMeetingMap.View(participantViews.meetingSource) then
        feedback="Meeting map unavailable on this client or in combat.";U.RefreshActive()
    end
end)
participantViews.meetingButton:SetSize(144,30);participantViews.meetingButton:SetPoint("TOPRIGHT",root,"TOPRIGHT",-28,-50);participantViews.meetingButton:Hide()
function participantViews.LiveMeetingSource(id)
    return function()
        local p=ns.TournamentSession.GetSharingProjection()
        if p and p.scope=="TOURNAMENT" and p.event and p.event.id==id and p.event.state~="cancelled" then return p.event.draft.meeting end
    end
end
function participantViews.LiveShareSource(id)
    return function()
        local session=ns.TournamentSession
        local p=session and session.GetSharingProjection and session.GetSharingProjection()
        if p and p.event and p.event.id==id then return ns.CommunitySharing.FromProjection(p) end
    end
end
function participantViews.ArchiveShareSource(id)
    return function()
        local rows,scope=R.ReadPersonalArchive(nil)
        if scope=="TOURNAMENT" then
            for _,r in ipairs(rows) do if r.id==id then return ns.CommunitySharing.FromArchive(r) end end
        end
    end
end
local function Switch(key)
    if not (ns.Navigation and ns.Navigation.SelectKey("tournaments",key)) then U.Show(key) end
end
local function OverviewAction(action)
    local private=ns.TournamentSession and ns.TournamentSession.IsActive()
    if private then
        if action=="checkin" then
            local ok,why=ns.TournamentSession.Command("checkin")
            feedback=why or (ok and "Request submitted." or "Check-in unavailable.")
        end
        if action=="details" and T.IsPageAvailable("my-tournament") then Switch("my-tournament");return end
        if action=="manage" and T.IsPageAvailable("manage") then Switch("manage");return end
        if action=="details" or action=="manage" or action=="checkin" then
            U.Show("overview")
            if privateControlsTop then U.SetPageScroll(nil,privateControlsTop) end
            return
        end
    end
    if action=="details" then action="my-tournament" end
    if T.IsPageAvailable(action) then Switch(action) end
end
local privatePanel,privateDetail,privateButtons,privateFeedback,privateConfirm
local privateBack
local function LayoutPrivate(model,w,y)
    if not privatePanel then
        privatePanel=Panel(overview,"Tournament Controls")
        privateDetail=Label(privatePanel,"",14,C.text)
        privateButtons={}
        for i=1,12 do
            local button=Action(privatePanel,"",function()end)
            button:Hide();privateButtons[i]=button
        end
    end
    local cols=w>=520 and 2 or 1
    local detailH=model.active and 144 or 86
    local rows=math.ceil(#model.actions/cols)
    local height=48+detailH+rows*38+14
    Place(privatePanel,overview,0,y,w,height);Header(privatePanel,w);privatePanel:Show()
    TextAt(privateDetail,privatePanel,12,42,w-24,detailH)
    privateDetail:SetText(model.detail..(privateFeedback and "\n"..privateFeedback or ""))
    if privateConfirm and privateConfirm.context~=model.context then privateConfirm=nil end
    local bw=(w-24-(cols-1)*8)/cols
    for i,button in ipairs(privateButtons) do
        local action=model.actions[i]
        button:SetShown(action~=nil)
        if action then
            local command,label=action.command,action.label
            local confirmed=privateConfirm and privateConfirm.command==command and privateConfirm.context==model.context
            button.label:SetText(confirmed and Fmt("Confirm: %s",Tr(label)) or Tr(label))
            Place(button,privatePanel,12+(i-1)%cols*(bw+8),46+detailH+math.floor((i-1)/cols)*38,bw,30)
            button:SetScript("OnClick",function()
                if command=="view-bracket" then privateConfirm=nil;Switch("brackets");return end
                if command=="view-browse" then privateConfirm=nil;Switch("browse");return end
                if action.confirm and not (privateConfirm and privateConfirm.command==command and privateConfirm.context==model.context) then
                    privateConfirm={command=command,context=model.context}
                    U.Show("overview");return
                end
                privateConfirm=nil
                local ok,why=ns.TournamentSession.Command(command)
                privateFeedback=why or (ok and "Request submitted." or "Request unavailable.")
                U.Show("overview")
            end)
        end
    end
    return height
end
local function Describe(ad)
    local d=ad.draft
    local times=T.GetSchedulePreview(d.startUTC,d.closeBefore)
    local schedule=times and times.starts.." (your local time)" or d.startUTC.." UTC"
    local deadline=times and times.closes or (d.closeBefore==0 and "At start (UTC)" or d.closeBefore.." minutes before start")
    local levels=(d.minLevel>0 and tostring(d.minLevel) or "Any").." - "..(d.maxLevel>0 and tostring(d.maxLevel) or "Any")
    return d.name.."\n"..d.location.."\n"..schedule.."\nRegistration closes: "..deadline..
        "\nSingle elimination - Best of "..d.bestOf.."\nPlayers: "..ad.count.." / "..d.capacity..
        "\nLevels: "..levels.."\nRules: "..(d.rules~="" and d.rules or "None specified")
end
local function RefreshHost()
    if hostView and not T.IsPageAvailable("host") then hostView.Hide() end
end
local function MaxScroll() return math.max(0,canvas:GetHeight()-scroll:GetHeight()) end
local function SetOffset(v)
    scroll:SetVerticalScroll(math.max(0,math.min(MaxScroll(),tonumber(v) or 0)))
end
local bar=W.ScrollBar(root,function()
    return scroll:GetHeight(),canvas:GetHeight(),scroll:GetVerticalScroll()
end,SetOffset)
bar:ClearAllPoints()
bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",4,0);bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",4,0)
local function BrowseAction(kind,entry)
    local session=ns.TournamentSession
    local ok,why
    if kind=="meeting" and entry and ns.TournamentMeetingMap then
        local id=entry.id
        if not ns.TournamentMeetingMap.View(function()
            local model=session.GetBrowseModel()
            for _,ad in ipairs(model.rows or {}) do if ad.id==id and ad.state=="open" then return ad.draft.meeting end end
        end) then feedback="Meeting map unavailable on this client or in combat.";U.RefreshActive() end
        return
    elseif kind=="share" and entry and ns.CommunitySharing then
        local id=entry.id
        ns.CommunitySharing.Open(function()
            local model=session.GetBrowseModel()
            for _,ad in ipairs(model.rows or {}) do
                if ad.id==id then return ns.CommunitySharing.FromListing(ad,model.now) end
            end
        end)
        return
    elseif kind=="watch" then
        local spectator=ns.TournamentSpectator
        if spectator.IsWatching() then ok=spectator.Stop();why="Stopped watching." else ok,why=spectator.Start() end
    elseif kind=="query" then ok,why=session.QueryOrganizer()
    elseif kind=="join" and entry and entry.ad then ok,why=session.JoinListing(entry.id,entry.ad.revision)
    else return end
    feedback=why or (ok and "Request submitted." or "Request unavailable.")
    U.RefreshActive()
end
local function LayoutBrowse(w)
    if not browseView then browseView=ns.TournamentBrowse.New(browse,BrowseAction,U.RefreshActive) end
    local model=ns.TournamentSession.GetBrowseModel()
    model.scope=Population.GetCurrent();model.feedback=feedback
    model.context="group";model.hasBracket=false
    model.watching=ns.TournamentSpectator.IsWatching();model.canWatch=true
    return browseView.Show(model,w)
end
function participantViews.ShowJourney(host,p,w)
    if not participantViews.journey then
        participantViews.journey=ns.TournamentJourney.New(host,{
            snapshot=function()return ns.TournamentSession.GetOverviewProjection()end,
            refresh=function()U.RefreshActive()end,
            action=function(command)
                if command=="brackets" then Switch("brackets");return end
                if command=="history" then Switch("champions");return end
                local ok,why=ns.TournamentSession.Command(command);feedback=why or (ok and "Request submitted." or "Request unavailable.");U.RefreshActive()
            end,
            profile=function()
                local current=ns.TournamentSession.GetOverviewProjection()
                if current and current.role=="player" and current.opponent then
                    ns.CompetitiveUI.OpenTournamentPlayerCard(current.opponent,current.event.draft.name,current.scope)
                end
            end,
        })
    end
    return participantViews.journey.Show(host,p,w,feedback)
end
local function LayoutOverview(w,p,listings,private)
    local privateActive=private and private.active
    local projection=p or (privateActive and ns.TournamentSession.GetOverviewProjection()) or nil
    if privateActive then subtitle:SetText(Tr("Group tournament - No rating changes")) end
    if ns.TournamentJourney and ns.TournamentJourney.Eligible(projection) then
        if overviewView then overviewView.Hide() end
        local height=participantViews.ShowJourney(overview,projection,w)
        privateControlsTop=nil
        if private then privateControlsTop=height+12;height=privateControlsTop+LayoutPrivate(private,w,privateControlsTop)end
        return height
    end
    if participantViews.journey then participantViews.journey.Hide() end
    if not overviewView then overviewView=ns.TournamentOverview.New(overview,OverviewAction) end
    local model=ns.TournamentOverview.Project(projection,listings~=nil)
    local function Can(action)
        if not action then return false end
        if privateActive and (action=="details" or action=="manage" or action=="checkin") then return true end
        if action=="checkin" then return projection and projection.member and not projection.member.checkedIn end
        if action=="details" then return T.IsPageAvailable("my-tournament") end
        return T.IsPageAvailable(action)
    end
    local height=overviewView.Show(model,w,Can,p~=nil or listings~=nil,U.RefreshActive)
    privateControlsTop=nil
    if private then
        privateControlsTop=height+12
        height=privateControlsTop+LayoutPrivate(private,w,privateControlsTop)
    end
    return height
end
-- The existing private bracket view retains its frame and actions.
local function LayoutPrivateBracket(w,top,privateProjection)
    local h=math.max(560,scroll:GetHeight()-top)
    Place(bracketPanel,brackets,0,0,w,h);Header(bracketPanel,w)
    if not bracketView then bracketView=ns.BracketView.New(bracketPanel) end
    bracketPanel.detail:SetShown(not bracketView.Show(privateProjection,w,h-40))
    bracketPanel.detail:SetText(Tr("Organizer bracket snapshot unavailable."))
    TextAt(bracketPanel.detail,bracketPanel,20,54,w-40,h-90)
    if not privateBack then privateBack=Action(bracketPanel,"Tournament controls",function()Switch("overview")end) end
    Place(privateBack,bracketPanel,12,h-34,w-24,28);privateBack:Show()
    subtitle:SetText(Tr("Organizer-reported bracket"))
    return h
end
local function Layout()
    participantViews.shareSource=nil;participantViews.meetingSource=nil
    local w=math.max(1,scroll:GetWidth()-1)
    subtitle:SetWidth(math.max(1,root:GetWidth()-170))
    local wide=w>=640
    local height
    RefreshHost()
    local p,listings=nil,nil
    local session=ns.TournamentSession
    local private=active=="overview" and session and session.GetControlModel()
    local needsProjection=active=="overview" or active=="manage" or active=="my-tournament" or active=="brackets"
    local privateView=needsProjection and session and session.IsActive() and session.GetOverviewProjection()
    local privateProjection=privateView and privateView.bracket and privateView
    local presentation=p or privateView
    if privateView then subtitle:SetText(Tr("Group tournament - No rating changes")) end
    if privatePanel then privatePanel:Hide() end
    if privateBack then privateBack:Hide() end
    if session and session.IsActive() then communityNote:SetText(Tr("Tournament results do not affect rating.")) end
    local showCommunity=active=="brackets"
    community:SetShown(showCommunity)
    local top=showCommunity and LayoutCommunity(w) or 0
    if active and pages[active] then
        local page=pages[active]
        page:ClearAllPoints()
        page:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,-top)
        page:SetPoint("BOTTOMRIGHT",canvas,"BOTTOMRIGHT",0,0)
    end
    if active~="overview" and overviewView then overviewView.Hide() end
    if active~="browse" and browseView then browseView.Hide() end
    if active~="host" and hostView then hostView.Hide() end
    if active~="manage" and organizerView then organizerView.Hide() end
    if active~="my-tournament" and participantViews.legacy then participantViews.legacy.Hide() end
    if participantViews.journey and active~="overview" and active~="my-tournament" then participantViews.journey.Hide() end
    if active~="champions" and championView then championView.Hide() end
    if active~="champions" and completedView then completedView.Hide() end
    if active=="lobby" then
        height=ns.TournamentLobbyUI.ShowFull(participantViews.lobbyPage,w,scroll:GetHeight())
    elseif active=="champions" then
        if not championView then
            championView=ns.TournamentChampions.New(championPage,function(id,scope)
                if active~="champions" then return end
                archiveOffset=scroll:GetVerticalScroll()
                selectedResult,selectedScope=id,scope
                SetOffset(0);U.RefreshActive()
            end)
        end
        local rows,scope,reason=R.ReadPersonalArchive(p)
        if listings and not p then rows,scope,reason={},"SIMULATED",nil end
        local selected
        if selectedResult and selectedScope==scope then
            for _,r in ipairs(rows) do if r.id==selectedResult and r.board then selected=r;break end end
        end
        if selected then
            championView.Hide()
            if not completedView then completedView=ns.TournamentChampions.NewResults(championPage) end
            height=completedView.Show(selected,w,scroll:GetHeight())
            if ns.CommunitySharing and ns.CommunitySharing.FromArchive(selected) then participantViews.shareSource=participantViews.ArchiveShareSource(selected.id) end
        else
            selectedResult,selectedScope=nil,nil
            if completedView then completedView.Hide() end
            height=championView.Show(rows,scope,reason,w,scroll:GetHeight())
        end
    elseif active=="overview" then
        height=LayoutOverview(w,p,listings,private)
    elseif active=="brackets" and privateProjection then
        height=LayoutPrivateBracket(w,top,privateProjection)
    elseif active=="browse" then
        height=LayoutBrowse(w)
    elseif active=="host" then
        height=LayoutHost(w)
    elseif active=="my-tournament" then
        if ns.TournamentJourney and ns.TournamentJourney.Eligible(presentation) then
            if participantViews.legacy then participantViews.legacy.Hide() end
            height=participantViews.ShowJourney(mine,presentation,w)
        elseif presentation and presentation.role=="player" and presentation.member and presentation.event and presentation.now then
            if participantViews.journey then participantViews.journey.Hide() end
            if not participantViews.legacy then
                participantViews.legacy=ns.TournamentPlayer.New(mine,{
                    refresh=U.RefreshActive,
                    action=function(command)
                        if ns.TournamentSession and ns.TournamentSession.IsActive() and command~="brackets" then
                            local ok,why=ns.TournamentSession.Command(command);feedback=why or "";U.RefreshActive();return
                        end
                        if command=="brackets" then Switch("brackets") end
                    end,
                    profile=function()
                        local current=ns.TournamentSession and ns.TournamentSession.GetOverviewProjection()
                        if current and current.role=="player" and current.opponent then
                            ns.CompetitiveUI.OpenTournamentPlayerCard(current.opponent,current.event.draft.name,current.scope)
                        end
                    end,
                })
            end
            height=participantViews.legacy.Show(presentation,w,Population.GetCurrent(),feedback)
        else
            if participantViews.legacy then participantViews.legacy.Hide() end
            if participantViews.journey then participantViews.journey.Hide() end
            height=1
        end
    elseif active=="manage" then
        if presentation and presentation.role=="host" and presentation.event and presentation.now then
            if not organizerView then
                organizerView=ns.TournamentOrganizer.New(organizer,{
                    refresh=U.RefreshActive,
                    action=function(command)
                        if ns.TournamentSession and ns.TournamentSession.IsActive() and command~="brackets" then
                            local ok,why=ns.TournamentSession.Command(command);feedback=why or "";U.RefreshActive();return
                        end
                        if command=="brackets" then Switch("brackets") end
                    end,
                    profile=function(row)
                        local current=ns.TournamentSession and ns.TournamentSession.GetOverviewProjection()
                        if not current or current.role~="host" then return end
                        for _,member in ipairs(current.roster or {}) do
                            if member.guid==row.guid then
                                ns.CompetitiveUI.OpenTournamentPlayerCard(member,current.event.draft.name,current.scope)
                                return
                            end
                        end
                    end,
                })
            end
            height=organizerView.Show(presentation,w,Population.GetCurrent(),feedback)
        else
            if organizerView then organizerView.Hide() end
            height=1
        end
    else
        local f=active=="brackets" and bracketPanel or nil
        if active and f then
            local h=math.max(200,scroll:GetHeight()-top)
            Place(f,pages[active],0,0,w,h);Header(f,w)
            if active=="brackets" then
                if bracketView then bracketView.Hide() end
                f.detail:SetText(Tr("No tournament bracket available."));f.detail:Show()
            end
            TextAt(f.detail,f,20,54,w-40,100)
            height=h
        end
    end
    if ns.CommunitySharing and session and session.GetSharingProjection and
        (active=="manage" or active=="my-tournament" or active=="overview") then
        local projection=session.GetSharingProjection()
        if ns.CommunitySharing.FromProjection(projection) then participantViews.shareSource=participantViews.LiveShareSource(projection.event.id) end
        if projection and projection.scope=="TOURNAMENT" and projection.event and projection.event.state~="cancelled" and projection.event.draft.meeting then
            participantViews.meetingSource=participantViews.LiveMeetingSource(projection.event.id)
        end
    end
    participantViews.shareButton:SetShown(participantViews.shareSource~=nil)
    participantViews.meetingButton:SetShown(participantViews.meetingSource~=nil)
    if ns.TournamentMeetingMap then ns.TournamentMeetingMap.Refresh() end
    if ns.CommunitySharing then ns.CommunitySharing.RefreshIfOpen() end
    canvas:SetSize(w,math.max(1,(height or 1)+top))
    SetOffset(scroll:GetVerticalScroll())
    bar:Refresh()
end
function U.OpenResult(event)
    if active~="champions" or type(event)~="string" then return false end
    local rows,scope=R.ReadPersonalArchive()
    if scope~="TOURNAMENT" then return false end
    for _,row in ipairs(rows or {}) do
        if row.id==event and row.board then
            archiveOffset=scroll:GetVerticalScroll()
            selectedResult,selectedScope=event,scope
            SetOffset(0);U.RefreshActive();return true
        end
    end
    return false
end
function U.BackFromResult()
    if active~="champions" or not selectedResult then return false end
    selectedResult,selectedScope=nil,nil
    local offset=archiveOffset or 0;archiveOffset=nil
    Layout();SetOffset(offset);bar:Refresh();return true
end
function U.Show(key)
    ns.UIRefresh.Cancel("Tournament pages")
    if key~=active and ns.TournamentMeetingMap then ns.TournamentMeetingMap.Close() end
    if key~="lobby" and ns.TournamentLobbyUI then ns.TournamentLobbyUI.HideFull() end
    if ns.CommunitySharing then ns.CommunitySharing.Close() end
    selectedResult,selectedScope,archiveOffset=nil,nil,nil
    if completedView then completedView.Hide() end
    if (active=="host" or active=="browse" or active=="manage") and key~=active then W.CloseChoices() end
    if not key then
        if bracketView then bracketView.Hide() end
        if overviewView then overviewView.Hide() end
        if browseView then browseView.Hide() end
        if hostView then hostView.Hide() end
        if organizerView then organizerView.Hide() end
        if participantViews.legacy then participantViews.legacy.Hide() end
        if participantViews.journey then participantViews.journey.Hide() end
        if championView then championView.Hide() end
        privateConfirm=nil
        active=nil;root:Hide();return
    end
    if not T.IsPageAvailable(key) then key="overview" end
    if key~="brackets" and bracketView then bracketView.Hide() end
    active=key
    RefreshCommunity()
    for k,f in pairs(pages) do f:SetShown(k==active) end
    local snapshot=T.GetSnapshot()
    local client=snapshot.client
    local modeNames={normal="PvE",pvp="PvP",rp="RP",["rp-pvp"]="RP-PvP",hardcore="Hardcore"}
    local label=client=="retail" and "Retail" or client=="forever" and "Forever" or "Unavailable"
    if snapshot.region then label=label.." "..snapshot.region else label=Fmt("%s (region unavailable)",label) end
    if client=="forever" then label=label.." / "..Tr(modeNames[snapshot.ruleset] or "ruleset unavailable") end
    subtitle:SetText(Fmt("1v1 world duels  |  %s",label))
    root:Show();SetOffset(0);Layout()
end
local navSignature
ns.UIRefresh.Register("Tournament pages",function()return active~=nil and root:IsVisible()end,Layout)
function U.RefreshActive(deferLayout)
    if ns.TournamentMeetingMap then ns.TournamentMeetingMap.Refresh() end
    if active and root:IsShown() then
        if ns.TournamentSession and ns.TournamentSession.IsActive() then
            local flags=ns.TournamentSession.PageFlags()
            local sig=tostring(flags.manage)..":"..tostring(flags["my-tournament"])..":"..tostring(flags.brackets)..":"..tostring(flags.host)..":"..tostring(flags.browse)..":"..tostring(flags.lobby)
            if sig~=navSignature then
                navSignature=sig
                if ns.Navigation and ns.Navigation.RefreshSelection then ns.Navigation.RefreshSelection() end
            end
        elseif navSignature then
            navSignature=nil
            if ns.Navigation and ns.Navigation.RefreshSelection then ns.Navigation.RefreshSelection() end
        end
        if not T.IsPageAvailable(active) then Switch("overview");return end
        -- A child can remain shown while its parent window is hidden.
        -- Keep navigation reconciliation above; OnShow rebuilds the visible page.
        if root:IsVisible() then
            -- Organizer, lobby, bracket and participant actions retain immediate
            -- presentation; only read-only browsing pages use the queue.
            if deferLayout and (active=="overview" or active=="browse" or active=="champions") then
                ns.UIRefresh.Request("Tournament pages")
            else ns.UIRefresh.Run("Tournament pages") end
        else ns.UIRefresh.Cancel("Tournament pages");ns.UIRefresh.Mark("Tournament pages","hidden") end
    end
end
function U.RequestRefresh() U.RefreshActive(true) end
function U.GetPageScroll() return scroll:GetVerticalScroll() end
function U.SetPageScroll(_,offset) SetOffset(offset);bar:Refresh() end
scroll:SetScript("OnMouseWheel",function(_,d)
    if active=="host" or active=="browse" or active=="manage" then W.CloseChoices() end
    SetOffset(scroll:GetVerticalScroll()-d*42);bar:Refresh()
end)
scroll:HookScript("OnSizeChanged",function()
    if not root:IsVisible() then return end
    if active=="host" or active=="browse" or active=="manage" then W.CloseChoices() end
    if active then Layout() end
end)
root:HookScript("OnHide",function()ns.UIRefresh.Cancel("Tournament pages")end)
root:HookScript("OnShow",function() if active then RefreshCommunity();Layout() end end)
