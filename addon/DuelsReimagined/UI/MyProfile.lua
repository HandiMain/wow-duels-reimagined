local _,ns=...
-- Personal presentation only. CompetitiveUI owns the shared local snapshot;
-- the inspect card retains its own independent view and request state.
local P={};ns.MyProfile=P
local S,C=ns.Style,ns.Style.color
local U=ns.CompetitiveUI
local ROOT="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\"
local GREEN,RED={.49,.92,.30,1},{1,.28,.20,1}
local tabs={"Overview","Statistics","Career","Challenges","Customization"}
local customTabs={"Titles","Collections","Achievements"}
local selected,custom,career="Overview","Collections","journey"
local view,pendingRival
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,s,size,color,align)
    local f=S.Text(p,s and L(s) or "",size,color or C.text)
    f:SetJustifyH(align or "LEFT");f:SetJustifyV("MIDDLE");f:SetWordWrap(false)
    if s and ns.Localization then ns.Localization.Bind(f,s) end
    return f
end
local function Fit(t,p,x,y,w,h,minimum)
    Place(t,p,x,y,w,h)
    if S.ConstrainText then S.ConstrainText(t,math.max(1,w),math.max(1,h),minimum or 9) end
end
local function Set(t,s,color)
    t:SetText(s==nil and "—" or tostring(s))
    if color then t:SetTextColor(unpack(color)) end
end
local function Number(n)return ns.PersonalRecords.Format("rating",n,"All Duels") end
local function Rate(n)return type(n)=="number" and string.format("%.1f%%",n*100) or "—" end
local function Streak(n)return type(n)=="number" and n~=0 and F(n>0 and "%dW" or "%dL",math.abs(n)) or "—" end
local function Go(section,key)return ns.Navigation.SelectKey(section,key) end
local function Refresh()U.Refresh()end
local function Panel(parent,plate,corner)
    local f=CreateFrame("Frame",nil,parent)
    local cut=corner or 12
    -- One rim over the content. The face has no independent relief/rim.
    S.Skin(f,C.body,{corner=cut,edge=C.goldDim,depth=false,shine=0,shade=0,rim=0})
    S.Plate(f,plate or "profilePanel",{corner=cut,center=false,layer="OVERLAY",sublevel=2})
    return f
end
local function Button(parent,label,fn,bright)
    local b=S.Action(parent,L(label),"footer",{plate=bright and "profileTabOn" or "profileTabOff",plateCorner=10,
        studioFeedback=true,fontSize=14,text=C.text,tooltip=false})
    if ns.Localization then ns.Localization.Bind(b.label,label) end
    b:SetScript("OnClick",function()
        if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click") end
        fn()
    end)
    return b
end
local function Rule(p)
    local t=S.Fill(p,C.border,"ARTWORK");t:SetAlpha(.5);return t
end
local function Has(list,key)for _,v in ipairs(list)do if v==key then return true end end return false end
function P.SetTab(tab,sub,rival)
    tab=Has(tabs,tab) and tab or "Overview"
    if selected~=tab and tab=="Career" then career="journey" end
    if selected~=tab and tab=="Statistics" and not rival and view and view.statistics then
        view.statistics.ScrollToTop()
    end
    selected=tab
    if tab=="Career" and sub=="rating" then career="rating" end
    if Has(customTabs,sub) then custom=sub end
    pendingRival=tab=="Statistics" and rival or nil
    if ns.Widgets then ns.Widgets.CloseChoices() end
end
local function Select(tab,sub)P.SetTab(tab,sub);Refresh()end
function P.Step(direction)
    if not view or not view.page:IsVisible() or (direction~=1 and direction~=-1) then return false end
    for i,name in ipairs(tabs)do
        if selected==name then Select(tabs[((i-1+direction)%#tabs)+1]);return true end
    end
    return false
end

-- One fixed composition, fitted to the actual existing main content bounds.
-- The approved lower panels span the full width, not just the right column.
function P.Geometry(w,h)
    local height=math.min(h,w*.565)
    local gap=math.max(5,math.min(14,w*.010,height*.025))
    local bottomH=height*.255
    local topH=math.max(1,height-bottomH-gap)
    local portraitW=math.floor((w-gap)*.36)
    local identityH=math.floor(topH*.35)
    local statsH=math.floor(topH*.16)
    return {height=height,offsetY=(h-height)/2,gap=gap,topH=topH,bottomY=topH+gap,bottomH=bottomH,
        portraitW=portraitW,rightX=portraitW+gap,rightW=w-portraitW-gap,
        identityH=identityH,statsY=identityH+gap,statsH=statsH,
        awardsY=identityH+statsH+2*gap,awardsH=math.max(1,topH-identityH-statsH-2*gap),
        recordsW=math.floor((w-gap)*.445)}
end
local function Metrics(parent,full)
    local f=Panel(parent,"profileMetrics");f.cells={}
    local defs={{"Wins","IconWin"},{"Losses","IconLoss"},{"Win Rate","IconRate"},{"Highest Rating","IconPeak"}}
    if full then defs[5]={"Current Streak","IconStreak"};defs[6]={"Best Streak","IconStreak"} end
    for i,def in ipairs(defs)do
        local mark=({1,nil,2,3})[i]
        local icon=mark and S.ProfileMark(f,mark) or S.InfoArt(f,def[2])
        local cell={icon=icon,label=Text(f,def[1],13,C.muted),value=Text(f,nil,25,C.pale)}
        if i>1 then cell.rule=Rule(f) end
        f.cells[i]=cell
    end
    function f.Paint(w,h,stat,peak,known)
        local cw=w/#f.cells
        local values={known and Number(stat.wins or 0) or "—",known and Number(stat.losses or 0) or "—",
            known and Rate(stat.winRate) or "—",Number(peak),known and Streak(stat.signedStreak or stat.currentStreak) or "—",known and Streak(stat.bestStreak) or "—"}
        for i,cell in ipairs(f.cells)do
            local x=(i-1)*cw;local size=math.max(12,math.min(42,h*.66,cw*.27))
            Place(cell.icon,f,x+7,(h-size)/2,size,size)
            local tx=x+size+14;local tw=math.max(1,cw-size-20)
            local lh=math.min(20,h*.38)
            Fit(cell.label,f,tx,math.max(2,h*.14),tw,lh,8)
            Set(cell.value,values[i],i==2 and RED or i==1 and GREEN or C.pale)
            Fit(cell.value,f,tx,h*.48,tw,math.max(12,h*.43),9)
            if cell.rule then Place(cell.rule,f,x,8,1,math.max(1,h-16)) end
        end
    end
    return f
end
local function HeaderAction(panel,label,fn)
    local b=Button(panel,label,fn,true)
    panel.ReserveTitle(105);return b
end
local function FitHeaderAction(panel,button,w)
    panel.Layout();Place(button,panel,w-105,5,96,math.max(16,math.min(26,panel.HeaderHeight-9)))
end
local function EnsureShowcase(v)
    if not v.showcase then v.showcase=ns.PlayerShowcase.Create(v.body,true) end
    return v.showcase
end
local function BuildOverview(v)
    local o=CreateFrame("Frame",nil,v.body);o:SetAllPoints(v.body);o:Hide()
    o.portrait=CreateFrame("Frame",nil,o)
    -- An existing solid, text-free plaque: its face and all four corners
    -- are one authored nine-slice, with no second skin behind the artwork.
    o.nameplate=CreateFrame("Frame",nil,o.portrait)
    S.Plate(o.nameplate,"showdownArchivePlaque",{cornerX=23,cornerY=16,center=true,layer="BACKGROUND",sublevel=1})
    o.name=Text(o.nameplate,nil,22,C.pale,"CENTER")
    o.identity=Text(o.nameplate,nil,13,C.text,"CENTER")
    o.realm=Text(o.nameplate,nil,12,C.muted,"CENTER")
    o.classIcon=o.nameplate:CreateTexture(nil,"ARTWORK",nil,2)
    o.hero=Panel(o,"profileShell",24)
    -- One continuous scene under the identity; no exposed edge between a
    -- solid card and a rectangular image. Keep art below live text.
    o.scene=o.hero:CreateTexture(nil,"BACKGROUND",nil,4)
    o.scene:SetTexture(ROOT.."ProfileHeader.png");o.scene:SetAlpha(.92)
    o.fade=o.hero:CreateTexture(nil,"BACKGROUND",nil,5)
    o.fade:SetTexture("Interface\\Buttons\\WHITE8X8")
    o.fade:SetVertexColor(.045,.037,.031,1)
    if o.fade.SetGradient and CreateColor then
        local ok=pcall(o.fade.SetGradient,o.fade,"HORIZONTAL",CreateColor(.045,.037,.031,.96),CreateColor(.045,.037,.031,0))
        if not ok then o.fade:SetColorTexture(.045,.037,.031,.58) end
    else o.fade:SetColorTexture(.045,.037,.031,.58) end
    o.rank=U.CreateRankEmblem(o.hero,128,false,true)
    o.duelLevel=S.DuelLevelBar(o.hero)
    o.split=Rule(o.hero)
    o.heroName=Text(o.hero,nil,34,C.pale)
    o.heroIdentity=Text(o.hero,nil,15,C.text)
    o.heroTitle=Text(o.hero,nil,15,C.gold)
    o.heroRealm=Text(o.hero,nil,12,C.muted)
    o.metrics=Metrics(o,false)
    o.highlights=S.InformationPanel(o,"Achievement Highlights","IconRank")
    o.viewAll=HeaderAction(o.highlights,"View All",function()Go("achievements","achievements")end)
    o.slots={}
    for i=1,ns.AchievementShowcase.MAX do
        local slot=Panel(o.highlights.Body,"profileSlot")
        slot.holder=CreateFrame("Frame",nil,slot)
        slot.icon=slot.holder:CreateTexture(nil,"ARTWORK",nil,1);slot.icon:SetAllPoints(slot.holder)
        slot.empty=S.ProfileMark(slot,4)
        slot.label=Text(slot,nil,16,C.pale,"CENTER")
        slot.detail=Text(slot,nil,12,C.muted,"CENTER")
        slot.rule=Rule(slot)
        slot:EnableMouse(true)
        ns.Tooltips.Bind(slot,function()
            return slot.row and ns.AchievementShowcaseUI.AchievementTip(slot.row) or {title=L("Empty"),detail=L("Pin up to 3 earned achievements")}
        end)
        o.slots[i]=slot
    end
    o.records=S.InformationPanel(o,"Personal Records",function(parent)return S.ProfileMark(parent,2)end)
    o.recordRows={}
    for i,def in ipairs({{"Longest Winning Streak",3},{"Fastest Victory",nil},{"Most Fought Class",nil},{"Peak Rating",7}})do
        local r=CreateFrame("Frame",nil,o.records.Body)
        r.icon=def[2] and S.ProfileMark(r,def[2]) or S.InfoArt(r,i==2 and "IconSeason" or "IconDuel")
        r.label=Text(r,def[1],14,C.text);r.value=Text(r,nil,15,C.pale,"RIGHT");r.rule=Rule(r)
        o.recordRows[i]=r
    end
    o.activity=S.InformationPanel(o,"Recent Activity","IconSeason")
    o.history=HeaderAction(o.activity,"View History",function()Go("matchhistory","history")end)
    o.noHistory=Text(o.activity.Body,"No recorded duels",13,C.muted,"CENTER");o.noHistory:SetAllPoints(o.activity.Body)
    o.rows={}
    for i=1,3 do
        local r=CreateFrame("Button",nil,o.activity.Body);r:RegisterForClicks("LeftButtonUp")
        r.icon=S.ProfileMark(r,1);r.name=Text(r,nil,14,C.text)
        r.outcome=Text(r,nil,14,C.muted);r.date=Text(r,nil,12,C.muted,"RIGHT");r.rule=Rule(r)
        local hover=S.Fill(r,C.selected,"BACKGROUND");hover:SetAllPoints(r);hover:SetAlpha(0)
        r:SetScript("OnEnter",function()hover:SetAlpha(.18)end)
        r:SetScript("OnLeave",function()hover:SetAlpha(0)end)
        r:SetScript("OnHide",function()hover:SetAlpha(0)end)
        r:SetScript("OnClick",function()
            if r.item then U.OpenRecordedDuel(r.item.id,r.item.peer) end
        end)
        o.rows[i]=r
    end
    return o
end
local function LayoutOverview(v,d,m,w,h)
    local o=v.overview;local g=P.Geometry(w,h)
    Place(o,v.body,0,g.offsetY,w,g.height)
    Place(o.portrait,o,0,0,g.portraitW,g.topH)
    local plateH=math.max(38,math.min(52,g.topH*.14))
    local showcase=EnsureShowcase(v);showcase.Reparent(o.portrait)
    showcase.SetProfileFrame(true,true)
    -- Same outer border spans both the scene and the inset identity plaque.
    Place(showcase,o.portrait,0,0,g.portraitW,g.topH)
    showcase.SetIdentityInset(plateH+7)
    local plateW=g.portraitW*.88
    Place(o.nameplate,o.portrait,(g.portraitW-plateW)/2,g.topH-plateH-7,plateW,plateH)
    o.nameplate:SetFrameLevel(showcase:GetFrameLevel()+5)
    Set(o.name,m.name);Set(o.identity,m.shortIdentity);Set(o.realm,m.realm)
    local class=m.identity and m.identity.class
    local classSize=math.min(28,plateH*.50)
    o.classIcon:SetShown(type(class)=="string" and class:match("^[A-Z]+$")~=nil)
    if type(class)=="string" and class:match("^[A-Z]+$") then
        o.classIcon:SetTexture("Interface\\Icons\\ClassIcon_"..class);o.classIcon:SetTexCoord(.07,.93,.07,.93)
    end
    Place(o.classIcon,o.nameplate,24,(plateH-classSize)/2,classSize,classSize)
    local inset=math.min(classSize+30,plateW*.28)
    local textH=plateH-8
    Fit(o.name,o.nameplate,inset,4,plateW-2*inset,textH*.43,10)
    Fit(o.identity,o.nameplate,inset,4+textH*.43,plateW-2*inset,textH*.30,8)
    Fit(o.realm,o.nameplate,inset,4+textH*.73,plateW-2*inset,textH*.27,8)
    showcase:Show()
    showcase.Paint(d.me,d.scope,m.identity,m.appearance,true)

    local rw,ih=g.rightW,g.identityH
    Place(o.hero,o,g.rightX,0,rw,ih)
    local artInset=7
    Place(o.scene,o.hero,artInset,artInset,rw-2*artInset,ih-2*artInset)
    local aspect=(rw-2*artInset)/math.max(1,ih-2*artInset)
    local sourceAspect=1024/176
    local u,vv=0,0
    if aspect<sourceAspect then u=(1-aspect/sourceAspect)/2
    else vv=(1-sourceAspect/aspect)/2 end
    o.scene:SetTexCoord(u,1-u,(40+176*vv)/256,(216-176*vv)/256)
    Place(o.fade,o.hero,artInset,artInset,(rw-2*artInset)*.80,ih-2*artInset)
    local badge=math.min(ih*.88,rw*.25,174)
    Place(o.rank,o.hero,9,(ih-badge)/2,badge,badge)
    local p=m.profile
    o.rank.Paint(p and p.rank,p and p.rating,d.current,d.scope)
    local tx=badge+22;local tw=rw-tx-12
    local barW=math.min(315,math.floor(rw*.41))
    local barH=math.max(40,math.min(77,ih-13))
    local barX=rw-barW-18
    Place(o.duelLevel,o.hero,barX,(ih-barH)/2,barW,barH)
    Place(o.split,o.hero,barX-10,(ih-barH)/2,1,barH)
    o.duelLevel.Paint(d.duelLevel,barW,barH,false)
    tw=math.max(1,barX-tx-18)
    local line=math.min(32,ih*.24)
    local titleH=math.min(24,ih*.17)
    local subH=math.min(20,ih*.16)
    local block=line+subH+subH+(m.title and titleH or 0)+8
    local y=math.max(6,(ih-block)/2)
    Set(o.heroName,m.name);Fit(o.heroName,o.hero,tx,y,tw,line,12)
    Set(o.heroIdentity,m.longIdentity);Fit(o.heroIdentity,o.hero,tx,y+line+3,tw,subH,9)
    o.heroTitle:SetShown(m.title~=nil)
    Set(o.heroTitle,m.title and L(m.title) or "");Fit(o.heroTitle,o.hero,tx,y+line+subH+4,tw,titleH,9)
    local source=d.storageReason and "Local data unavailable" or d.recordingDisabled and "Local • Recording disabled" or "Local data"
    Set(o.heroRealm,m.realm.." • "..L(source))
    Fit(o.heroRealm,o.hero,tx,y+line+subH+(m.title and titleH or 0)+6,tw,subH,8)

    Place(o.metrics,o,g.rightX,g.statsY,rw,g.statsH)
    o.metrics.Paint(rw,g.statsH,m.stat,m.peak,m.known)
    Place(o.highlights,o,g.rightX,g.awardsY,rw,g.awardsH)
    FitHeaderAction(o.highlights,o.viewAll,rw)
    local swidth=rw-22;local sh=math.max(1,g.awardsH-o.highlights.HeaderHeight-12)
    local gap=math.min(10,swidth*.018);local cw=(swidth-2*gap)/3
    for i,slot in ipairs(o.slots)do
        local id=m.pins.saved[i];local row=id and m.pins.byId[id]
        slot.row=row;Place(slot,o.highlights.Body,(i-1)*(cw+gap),0,cw,sh)
        local labelH=math.max(11,math.min(22,sh*.18))
        local detailH=math.max(10,math.min(18,sh*.15))
        local size=math.max(12,math.min(cw*.60,sh-labelH-detailH-16,94))
        local block=size+labelH+detailH+12
        local top=math.max(2,(sh-block)/2)
        Place(slot.holder,slot,(cw-size)/2,top,size,size);Place(slot.empty,slot,(cw-size)/2,top,size,size)
        slot.holder:SetShown(row~=nil);slot.empty:SetShown(row==nil)
        if row then ns.AchievementUI.PaintAchievementIcon(slot.icon,row.id,false,slot.holder) end
        local line=top+size+4;Place(slot.rule,slot,7,line,cw-14,1)
        Set(slot.label,row and L(row.title) or L(id and "Unavailable" or "Empty"))
        Fit(slot.label,slot,5,line+2,cw-10,labelH,8)
        Set(slot.detail,row and L("Achievement") or L("No achievement selected"))
        Fit(slot.detail,slot,5,line+labelH+4,cw-10,detailH,8)
    end

    local bw=g.recordsW;local aw=w-bw-g.gap
    Place(o.records,o,0,g.bottomY,bw,g.bottomH);o.records.Layout()
    Place(o.activity,o,bw+g.gap,g.bottomY,aw,g.bottomH);FitHeaderAction(o.activity,o.history,aw)
    local rw2=bw-22;local rh=math.max(1,(g.bottomH-o.records.HeaderHeight-12)/4)
    local record=m.records.values
    local most=m.most
    local values={ns.PersonalRecords.Format("streak",record.streak,"All Duels"),
        ns.PersonalRecords.Format("fastest",record.fastest,"All Duels"),
        most and (L(most.name).." ("..string.format("%.0f%%",100*most.total/m.classCount)..")") or "—",
        Number(m.peak)}
    for i,r in ipairs(o.recordRows)do
        Place(r,o.records.Body,0,(i-1)*rh,rw2,rh)
        local size=math.max(1,math.min(26,rh-2))
        if i==3 then
            -- A clean neutral icon when no class has been observed.
            r.icon:SetTexture(most and ("Interface\\Icons\\ClassIcon_"..most.class) or "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\InfoPanel\\IconDuel.png")
            r.icon:SetTexCoord(most and .07 or 0,most and .93 or 1,most and .07 or 0,most and .93 or 1)
        end
        Place(r.icon,r,2,(rh-size)/2,size,size)
        Fit(r.label,r,size+9,0,rw2*.66-size-9,rh,8)
        Set(r.value,values[i]);Fit(r.value,r,rw2*.66,0,rw2*.34-2,rh,8)
        Place(r.rule,r,2,rh-1,rw2-4,1);r.rule:SetShown(i<4)
    end
    local aw2=aw-22;local ah=math.max(1,(g.bottomH-o.activity.HeaderHeight-12)/3)
    o.noHistory:SetShown(#m.recent==0)
    Set(o.noHistory,L(d.storageReason and "Local history unavailable" or "No recorded duels"))
    for i,r in ipairs(o.rows)do
        local row=m.recent[i];r.item=row;r:SetShown(row~=nil)
        if row then
            Place(r,o.activity.Body,0,(i-1)*ah,aw2,ah)
            local size=math.min(23,ah-2);Place(r.icon,r,2,(ah-size)/2,size,size)
            local name=row.identity and (row.identity.name or row.identity.fullName)
            Set(r.name,name or L("Unknown player"));Fit(r.name,r,size+8,0,aw2*.44-size-8,ah,8)
            local result,color=L("Unknown"),C.muted
            if row.outcome=="won" then result,color=L("Victory"),GREEN
            elseif row.outcome=="lost" then result,color=L("Defeat"),RED
            elseif row.outcome=="fled" then result,color=L("Fled"),RED
            elseif row.outcome=="they_fled" then result,color=L("Opponent fled"),GREEN end
            Set(r.outcome,result,color);Fit(r.outcome,r,aw2*.44,0,aw2*.24,ah,8)
            Set(r.date,ns.HistoryRecap.Date(row));Fit(r.date,r,aw2*.68,0,aw2*.32-2,ah,8)
            Place(r.rule,r,2,ah-1,aw2-4,1);r.rule:SetShown(i<3)
        end
    end
end

local function BuildCareer(v)
    local f=CreateFrame("Frame",nil,v.body);f:SetAllPoints(v.body);f:Hide()
    f.switch=Button(f,"Rating & Seasons",function()career=career=="journey" and "rating" or "journey";Refresh()end,true)
    f.journey=ns.CareerMilestonesUI.New(f,function(item)
        if item.kind=="rank" then career="rating";Refresh()
        elseif item.recordID then U.OpenCareerDuel(item.recordID)
        elseif item.kind=="tournament" then Go("tournaments","champions")
        else Go("achievements","achievements") end
    end)
    f.rating=CreateFrame("Frame",nil,f);f.rating:Hide()
    f.graphPanel=S.InformationPanel(f.rating,"Rating Progression","IconStats")
    f.graph=U.CreateProfileRatingGraph(f.graphPanel.Body,ns.Window.frame)
    f.graph:SetAllPoints(f.graphPanel.Body)
    f.season=0
    f.choice=U.CreateProfileSeasonChoice(f.rating,{},0,function(n)f.season=n;Refresh()end,ns.Window.frame)
    f.seasons=S.InformationPanel(f.rating,"Season History","IconSeason")
    f.rows={};f.headers={}
    for i,label in ipairs({"Season","End Rating","Peak Rating","W / L","Win Rate"})do f.headers[i]=Text(f.seasons.Body,label,11,C.muted,"CENTER") end
    for i=1,3 do
        local r=CreateFrame("Button",nil,f.seasons.Body);r.cells={}
        for j=1,5 do r.cells[j]=Text(r,nil,13,C.text,"CENTER")end
        r.rule=Rule(r);r:SetScript("OnClick",function()if r.season then f.season=r.season;Refresh()end end)
        f.rows[i]=r
    end
    f.no=Text(f.seasons.Body,"No active season",13,C.muted,"CENTER")
    return f
end
local function PaintCareer(v,d,m,w,h)
    local f=v.career
    Place(f.switch,f,w-155,0,155,27);Set(f.switch.label,L(career=="journey" and "Rating & Seasons" or "Duelist Journey"))
    if career=="journey" and f.rating:IsShown() then f.graph.ResetEntrance() end
    if career=="rating" and f.journey:IsShown() then f.journey.Reset() end
    f.journey:SetShown(career=="journey");f.rating:SetShown(career=="rating")
    if career=="journey" then
        Place(f.journey,f,0,33,w,h-33);f.journey.Paint(d,m.awards,w,h-33);return
    end
    local height=h-33;Place(f.rating,f,0,33,w,height)
    if f.season<1 or f.season>d.current then f.season=d.current end
    local choices={}
    for n=d.current,1,-1 do choices[#choices+1]={key=n,label="Season "..n,season=n} end
    f.choice.SetValues(choices,f.season);f.choice:SetEnabled(#choices>0)
    Place(f.choice,f.rating,0,0,150,26)
    local sh=math.min(158,height*.35);local gh=math.max(1,height-sh-42)
    Place(f.graphPanel,f.rating,0,32,w,gh);f.graphPanel.Layout()
    Place(f.graph,f.graphPanel.Body,0,0,w-22,gh-f.graphPanel.HeaderHeight-12)
    f.graph.Paint(f.season>0 and U.ReadProfileRatingPoints(d.me,f.season) or {})
    Place(f.seasons,f.rating,0,gh+42,w,sh);f.seasons.Layout()
    local p=f.season>0 and d.view.Profile(d.me,f.season) or nil
    local rows=p and p.seasons or {}
    local bw=w-22;local bh=math.max(1,sh-f.seasons.HeaderHeight-12)
    local rh=bh/4;local cw=bw/5
    for i,t in ipairs(f.headers)do Fit(t,f.seasons.Body,(i-1)*cw,0,cw,rh,8)end
    f.no:SetShown(#rows==0);Place(f.no,f.seasons.Body,0,rh,bw,bh-rh)
    for i,r in ipairs(f.rows)do
        local item=rows[#rows-i+1];r.season=item and item.season;r:SetShown(item~=nil)
        if item then
            Place(r,f.seasons.Body,0,i*rh,bw,rh)
            local values={F("Season %d",item.season),Number(item.rating),Number(item.peakRating),
                tostring(item.wins or 0).." / "..tostring(item.losses or 0),Rate(item.games and item.games>0 and item.wins/item.games or nil)}
            for j,t in ipairs(r.cells)do Set(t,values[j],item.season==f.season and C.pale or C.text);Fit(t,r,(j-1)*cw,0,cw,rh,8)end
            Place(r.rule,r,0,rh-1,bw,1)
        end
    end
end
local function EnsureCustom(v)
    if v.custom then return end
    local f=CreateFrame("Frame",nil,v.body);f:SetAllPoints(v.body);f:Hide();v.custom=f
    f.buttons={};f.panes={}
    for i,key in ipairs(customTabs)do
        f.buttons[i]=Button(f,key,function()Select("Customization",key)end)
    end
    function f.Ensure(key)
        if f.panes[key] then return f.panes[key] end
        local pane
        if key=="Titles" then pane=ns.DuelistTitleUI.Create(f,Refresh)
        elseif key=="Collections" then
            pane=ns.DuelistCollectionsUI.Create(f,{
                titles=function()Select("Customization","Titles")end,changed=Refresh,
                preview=function(host,id,scope,info,appearance,category)
                    local showcase=EnsureShowcase(v)
                    if category=="result" then showcase:Hide();showcase.Stop();return end
                    showcase.Reparent(host);showcase.SetProfileFrame(false)
                    local _,aspect=ns.DuelistCollections.ShowcaseTextureFor(appearance and appearance.background,info and info.faction)
                    local w,h=host:GetWidth(),host:GetHeight()
                    if aspect==.5 and w>12 and h>44 then
                        local width=math.min(w,12+(h-44)*aspect);Place(showcase,host,(w-width)/2,0,width,h)
                    else showcase:ClearAllPoints();showcase:SetAllPoints(host) end
                    showcase:Show();return showcase.Paint(id,scope,info,appearance)
                end,
            },ns.Window.frame)
        else
            pane=ns.AchievementShowcaseUI.Create(f,{
                profileLayout=true,edit=function()Select("Customization","Achievements")end,
                cancel=function()Select("Overview")end,browse=function()Go("achievements","achievements")end,
                customize=function()Select("Customization","Collections")end,
                changed=function()
                    if ns.AchievementUI and ns.AchievementUI.RefreshShowcase then ns.AchievementUI.RefreshShowcase() end
                    Refresh()
                end,
            })
        end
        f.panes[key]=pane;return pane
    end
end
local function PaintCustom(v,d,m,w,h)
    local f=v.custom;local cw=w/3
    for i,b in ipairs(f.buttons)do
        Place(b,f,(i-1)*cw,0,cw-6,30);b.plate:SetStyle(customTabs[i]==custom and "profileTabOn" or "profileTabOff")
    end
    local pane=f.Ensure(custom)
    for key,p in pairs(f.panes)do p:SetShown(key==custom)end
    Place(pane,f,0,36,w,h-36)
    if custom=="Titles" then pane.Paint(m.titles,d.me,m.identity)
    elseif custom=="Collections" then pane.Paint(m.collections,d.me,m.identity)
    else pane.Paint(m.pins,true,true,d.scope) end
end

local function Build(page)
    local v={page=page,buttons={}}
    page.heading:Hide();page.subtitle:Hide();page.dataLabel:Hide()
    v.body=CreateFrame("Frame",nil,page)
    v.empty=Text(v.body,"Competitive data is unavailable.",16,C.muted,"CENTER");v.empty:SetAllPoints(v.body);v.empty:Hide()
    for i,key in ipairs(tabs)do
        v.buttons[i]=Button(page,key,function()Select(key)end)
    end
    -- Only the visible personal page needs live specialization updates.
    if ns.Client and type(ns.Client.IsRetail)=="function" and ns.Client.IsRetail() and page.RegisterEvent then
        local function Register()pcall(page.RegisterEvent,page,"PLAYER_SPECIALIZATION_CHANGED")end
        page:HookScript("OnShow",Register)
        page:HookScript("OnHide",function()page:UnregisterEvent("PLAYER_SPECIALIZATION_CHANGED")end)
        page:SetScript("OnEvent",function(_,event,unit)
            if event=="PLAYER_SPECIALIZATION_CHANGED" and (not issecretvalue or not issecretvalue(unit))
                and unit=="player" and page:IsVisible() then Refresh() end
        end)
        Register()
    end
    return v
end
local function Model(v,d)
    if v.snapshot~=d then
        v.snapshot=d
        v.profile=d.current>0 and d.view.Profile(d.me,d.current) or nil
        v.awards=nil;v.summary=nil
    end
    local p=v.profile
    local identity=ns.Group.ReadCompetitiveIdentity and ns.Group.ReadCompetitiveIdentity("player")
    if not identity or identity.guid~=d.me then identity=p and p.identity or (d.identities and d.identities[d.me]) end
    local race=ns.PlayerShowcase.Race(d.me,d.scope)
    local spec=ns.PlayerShowcase.Specialization(d.me,d.scope)
    local class=identity and identity.class
    for _,r in ipairs(ns.ClassMatchups.Roster(d.client))do if r.class==class then class=L(r.name);break end end
    local short={};if race then short[#short+1]=race end;if class then short[#short+1]=class end
    local long={};for i,s in ipairs(short)do long[i]=s end
    if spec then long[#long+1]=spec end;if identity and identity.faction then long[#long+1]=L(identity.faction)end
    -- Expensive cosmetic projections are not needed by records or challenges.
    local needsAwards=selected=="Overview" or selected=="Career" or selected=="Customization"
    local needsTitles=selected=="Overview" or selected=="Customization" and custom~="Achievements"
    local needsCollections=selected=="Overview" or selected=="Customization" and custom=="Collections"
    if needsAwards and not v.awards then
        local ok,awards=pcall(ns.Achievements.Current,d)
        v.awards=ok and awards or {scope=d.scope,storageReason="unavailable"}
    end
    local titles=needsTitles and ns.DuelistTitles.Model(v.awards)
    local collections=needsCollections and ns.DuelistCollections.Model(v.awards,titles)
    local equipped=collections and collections.equipped
    local peak
    if p then
        if p.rank and not p.rank.provisional then peak=p.peakRating end
        for _,season in ipairs(p.seasons or {})do if season.rank and not season.rank.provisional and type(season.peakRating)=="number" then peak=math.max(peak or 0,season.peakRating)end end
    end
    if selected=="Overview" and not v.summary then
        local records=ns.PersonalRecords.Evaluate(d,"All Duels",p)
        local classes=ns.ClassMatchups.Evaluate(d,"All Duels")
        local most
        for _,r in ipairs(ns.ClassMatchups.Sorted(classes,"Duels"))do if r.total>0 then most=r;break end end
        local recent={}
        if not d.storageReason then
            for _,r in ipairs(d.matches or {})do
                if r.kind=="standard" then recent[#recent+1]=r;if #recent==3 then break end end
            end
        end
        v.summary={records=records,most=most,classCount=classes.count,recent=recent}
    end
    local m=v.summary or {}
    return {profile=p,identity=identity,name=identity and (identity.name or identity.fullName) or L("Unknown player"),
        realm=identity and identity.realm or "—",shortIdentity=#short>0 and table.concat(short," • ") or L("Identity unavailable"),
        longIdentity=#long>0 and table.concat(long," • ") or L("Identity unavailable"),
        title=titles and titles.equipped and titles.byId[titles.equipped].name,
        appearance=equipped and {background=ns.DuelistCollections.Art("background",equipped.background),
            border=ns.DuelistCollections.Art("border",equipped.border),effect=ns.DuelistCollections.Art("effect",equipped.effect)},
        stat=d.personal or {},known=not d.storageReason,peak=peak,awards=v.awards,titles=titles,collections=collections,
        pins=(selected=="Overview" or selected=="Customization" and custom=="Achievements") and ns.AchievementShowcase.Model(v.awards),
        records=m.records,most=m.most,classCount=m.classCount,recent=m.recent}
end
function P.Render(page,d)
    if not page:IsVisible() then return end
    view=view or Build(page)
    local v=view;local w,h=page:GetWidth(),page:GetHeight()
    if w<10 or h<10 then return end
    -- Back is owned by Navigation in the top-right of the main content.
    local tw=math.max(1,w-74)/#tabs;local tabH=math.min(36,h*.075)
    for i,b in ipairs(v.buttons)do
        Place(b,page,(i-1)*tw,0,tw-7,tabH)
        b.plate:SetStyle(tabs[i]==selected and "profileTabOn" or "profileTabOff")
    end
    Place(v.body,page,0,tabH+10,w,h-tabH-10)
    local bh=h-tabH-10
    local available=d and d.scope=="LOCAL" and d.me~=nil
    v.empty:SetShown(not available)
    if v.lastTab~=selected or v.lastCustom~=custom or not available then
        if v.showcase then v.showcase:Hide();v.showcase.Stop();v.showcase.Reparent(v.body) end
        if v.career and v.lastTab=="Career" then v.career.graph.ResetEntrance();v.career.journey.Reset() end
        v.lastTab=selected;v.lastCustom=custom
    end
    if available then
        if selected=="Overview" and not v.overview then v.overview=BuildOverview(v)
        elseif selected=="Statistics" and not v.statistics then
            v.statistics=ns.PersonalRecordsUI.Create(v.body,Refresh,function(id)return U.OpenContextProfile(id)end,ns.PersonalRecordsUI.ProfileSkin)
            v.statisticsMetrics=Metrics(v.statistics.Content,true)
        elseif selected=="Career" and not v.career then v.career=BuildCareer(v)
        elseif selected=="Challenges" and not v.challenges then v.challenges=ns.ChallengesUI.Create(v.body)
        elseif selected=="Customization" then EnsureCustom(v) end
    end
    for key,p in pairs({Overview=v.overview,Statistics=v.statistics,Career=v.career,Challenges=v.challenges,Customization=v.custom})do
        p:SetShown(available and key==selected or false)
    end
    if not available then return end
    local m=Model(v,d)
    if selected=="Overview" then LayoutOverview(v,d,m,w,bh)
    elseif selected=="Statistics" then
        Place(v.statistics,v.body,0,0,w,bh)
        local cw=v.statistics.ContentWidth(w)
        Place(v.statisticsMetrics,v.statistics.Content,0,70,cw,62)
        v.statisticsMetrics.Paint(cw,62,m.stat,m.peak,m.known)
        if pendingRival then v.statistics.SelectRival(pendingRival);pendingRival=nil end
        v.statistics.Paint(d,d.me,m.identity,ns.PlayerShowcase.Specialization(d.me,d.scope),m.profile)
    elseif selected=="Career" then PaintCareer(v,d,m,w,bh)
    elseif selected=="Challenges" then
        Place(v.challenges,v.body,0,0,w,bh);v.challenges.Paint(d,d.me,m.identity,ns.PlayerShowcase.Specialization(d.me,d.scope))
    else PaintCustom(v,d,m,w,bh) end
end
function P.Hide()
    if not view then return end
    view.snapshot=nil;view.summary=nil;view.profile=nil;view.awards=nil;view.lastTab=nil
    if view.showcase then view.showcase:Hide();view.showcase.Stop();view.showcase.Reparent(view.body) end
    if view.career then view.career.graph.ResetEntrance();view.career.journey.Reset() end
    if view.custom then
        for _,pane in pairs(view.custom.panes)do if pane.Reset then pane.Reset() end end
    end
end
