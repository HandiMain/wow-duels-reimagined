local _,ns=...
local U={};ns.PersonalRecordsUI=U
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
U.PresentationText,U.PresentationFormat=L,F
local S,C=ns.Style,ns.Style.color
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\PersonalRecordIcons.png"
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Text(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text)
    t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false);return t
end
local function Button(p,label,fn)
    local b=S.Action(p,L(label),"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false,fontSize=13})
    b:SetScript("OnClick",fn);return b
end
function U.PaintIcon(t,index)
    if type(index)~="number" or index<1 or index>8 or index~=math.floor(index) then t:SetTexture(nil);return false end
    local x,y=(index-1)%4*64,math.floor((index-1)/4)*64
    t:SetTexture(ART);t:SetTexCoord((x+.5)/256,(x+63.5)/256,(y+.5)/128,(y+63.5)/128)
    ns.Chrome.Sharp(t);return true
end
-- Shared, opt-in personal Statistics visual template. Legacy inspect keeps
-- its own presentation until that window's approved redesign.
local skin={}
U.ProfileSkin=skin
local scenePath="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileHeader.png"
local function Scene(f)
    local art=f:CreateTexture(nil,"BACKGROUND",nil,4)
    art:SetTexture(scenePath);art:SetAlpha(.72)
    art:SetPoint("TOPLEFT",f,"TOPLEFT",7,-5);art:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-7,5)
    local shade=f:CreateTexture(nil,"BACKGROUND",nil,5)
    shade:SetAllPoints(art);shade:SetTexture("Interface\\Buttons\\WHITE8X8")
    if shade.SetGradient and CreateColor then
        local ok=pcall(shade.SetGradient,shade,"HORIZONTAL",CreateColor(.045,.037,.031,.94),CreateColor(.045,.037,.031,.15))
        if not ok then shade:SetColorTexture(.045,.037,.031,.56) end
    else shade:SetColorTexture(.045,.037,.031,.56) end
    local function FitScene()
        local w,h=f:GetWidth()-14,f:GetHeight()-10
        if w<=0 or h<=0 then return end
        local aspect=w/h;local source=1024/176
        local u,v=0,0
        if aspect<source then u=(1-aspect/source)/2 else v=(1-source/aspect)/2 end
        art:SetTexCoord(u,1-u,(40+176*v)/256,(216-176*v)/256)
    end
    f:HookScript("OnSizeChanged",FitScene)
    FitScene()
end
local accents={{.64,.35,.08},{.57,.14,.08},{.10,.28,.48},{.35,.13,.47}}
function skin.Surface(parent,kind,accent)
    local f=CreateFrame("Frame",nil,parent)
    local corner=kind=="major" and 18 or kind=="header" and 13 or kind=="row" and 7 or accent and 12 or 10
    local base=S.Skin(f,C.body,{corner=corner,depth=false,shine=0,shade=0,rim=0})
    -- The single plate rim sits above all scenic/tinted material. No
    -- secondary corner mask and no scene baked with text or player data.
    S.Plate(f,(kind=="major" or kind=="header") and "profileShell" or accent and "profilePortrait" or "profilePanel",
        {corner=corner,center=false,layer="OVERLAY",sublevel=2})
    if kind=="header" then Scene(f) end
    if accent then
        local color=accents[accent]
        local t=f:CreateTexture(nil,"BACKGROUND",nil,4)
        t:SetPoint("TOPLEFT",f,"TOPLEFT",6,-6);t:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-6,6)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        if t.SetGradient and CreateColor then
            local ok=pcall(t.SetGradient,t,"HORIZONTAL",CreateColor(color[1],color[2],color[3],0),CreateColor(color[1],color[2],color[3],.24))
            if not ok then t:SetColorTexture(color[1],color[2],color[3],.10) end
        else t:SetColorTexture(color[1],color[2],color[3],.10) end
    end
    return f,base
end
function skin.Action(parent,label,fn,fontSize)
    local b=S.Action(parent,L(label),"footer",{plate="profileTabOff",plateCorner=9,studioFeedback=true,fontSize=fontSize or 13,text=C.text,tooltip=false})
    b:SetScript("OnClick",fn);return b
end
-- One bounded, lazily constructed extension of the existing statistics page.
local function CreateInsights(parent,owner,changed,wheel,viewport,design)
    local function BronzePanel(p,outer,accent)
        if design then return design.Surface(p,outer and "major" or "card",accent) end
        local panel=CreateFrame("Frame",nil,p)
        local skin=S.Skin(panel,outer and C.window or C.body,{corner=outer and 12 or 9,
            edge=C.gold,light=C.goldDim,dark=C.window,shine=outer and .29 or .37,shade=.28,rim=.9})
        return panel,skin
    end
    local f=BronzePanel(parent,true)
    local title=Text(f,21,C.pale);title:SetText(L("Performance Insights"))
    local scope=Text(f,11,C.muted,"LEFT")
    local narrativeText=Text(f,12,C.text,"LEFT");narrativeText:SetWordWrap(true)
    local headerLine=f:CreateTexture(nil,"ARTWORK");headerLine:SetColorTexture(.67,.43,.20,.75)
    local help=BronzePanel(f)
    local helpLabel=Text(help,14,C.pale,"CENTER");helpLabel:SetText("i");helpLabel:SetAllPoints(help)
    help:EnableMouse(true);help:EnableMouseWheel(true);help:SetScript("OnMouseWheel",wheel)
    local mark=f:CreateTexture(nil,"ARTWORK");U.PaintIcon(mark,6)
    local period=20
    local periods={{key="20",label="Last 20 duels"},{key="50",label="Last 50 duels"},{key="all",label="All recorded duels"}}
    local choice,choiceLabel=ns.Widgets.ChoiceControl(f,150)
    local function PaintChoice()
        for _,v in ipairs(periods)do if v.key==tostring(period)then choiceLabel:SetText(L(v.label))end end
    end
    choice:SetScript("OnClick",function()
        ns.Widgets.OpenChoices(choice,ns.Widgets.LocalizedChoices and ns.Widgets.LocalizedChoices(periods) or periods,tostring(period),function(key)
            period=key=="50" and 50 or key=="all" and "all" or 20
            PaintChoice();changed()
        end,owner)
    end)
    choice:EnableMouseWheel(true);choice:SetScript("OnMouseWheel",wheel);PaintChoice()
    local GREEN,RED={.49,.92,.30,1},{1,.35,.27,1}
    local function Fit(t,w,h)if S.ConstrainText then S.ConstrainText(t,w,h,9)end end
    local function Label(t,p,x,y,w,h,value,color)
        Place(t,p,x,y,w,h);t:SetText(value or "");Fit(t,w,h)
        if color then t:SetTextColor(unpack(color))end
    end
    local function Rate(v)return v and string.format("%.0f%%",v*100) or "—"end
    local function PP(v)return F("%+.0f pp",v*100)end
    local function Duration(v)return ns.PersonalRecords.Format("longest",v)end
    local tiles,entranceCards={},{}
    local tileTitles={"Recent Win Rate","Recent Record","Avg. Duel Duration","Consistency"}
    local descriptions={
        "Wins divided by completed wins and losses. Disputed results excluded. Change compares equal, non-overlapping samples.",
        "Latest ten eligible results, oldest to newest. W = win, L = loss.",
        "Recorded duration includes the countdown. Comparison requires complete duration evidence in both samples.",
        "Difference between highest and lowest win rates across non-overlapping five-duel blocks. Smaller spread means more even results, not greater skill."
    }
    if ns.Tooltips then ns.Tooltips.Bind(help,function()local words={};for i,v in ipairs(descriptions)do words[i]=L(v)end;return {title=L("Performance Insights"),detail=table.concat(words,"\n\n"),outsideWindow=true}end) end
    for i,label in ipairs(tileTitles)do
        local p,skin=BronzePanel(f,false,i);p.title=Text(p,design and 15 or 14,C.pale);p.title:SetText(L(label))
        entranceCards[i]={frame=p,skin=skin}
        p.icon=p:CreateTexture(nil,"ARTWORK");U.PaintIcon(p.icon,({6,1,2,3})[i])
        p.value=Text(p,design and 31 or 29,C.pale);p.sub=Text(p,12,C.muted)
        tiles[i]=p
    end
    -- Only the four headline cards reveal; charts, rows and controls stay fixed.
    f.Reveal=S.PanelEntrance(viewport,entranceCards)
    local form={}
    for i=1,10 do
        local p=CreateFrame("Frame",nil,tiles[2]);p.fill=p:CreateTexture(nil,"BACKGROUND");p.fill:SetAllPoints(p)
        p.label=Text(p,10,C.text,"CENTER");form[i]=p
    end
    local match={}
    for i,label in ipairs({"Strongest matchup","Most challenging matchup"})do
        local p=BronzePanel(f,false,i==1 and 1 or 2);p.title=Text(p,design and 14 or 13,C.pale,"CENTER");p.title:SetText(L(label))
        p.icon=p:CreateTexture(nil,"ARTWORK");p.name=Text(p,19,C.text,"CENTER")
        p.detail=Text(p,12,C.muted,"CENTER");match[i]=p
    end
    local chart=BronzePanel(f);local chartTitle=Text(chart,15,C.pale);chartTitle:SetText(L("Win Rate Progression"))
    local chartSub=Text(chart,10,C.muted,"RIGHT");chartSub:SetText(L("Rolling 20 duels"))
    local empty=Text(chart,13,C.muted,"CENTER")
    local emptyDetail=Text(chart,11,C.muted,"CENTER")
    local earlier=Text(chart,10,C.muted);earlier:SetText(L("Earlier"))
    local recent=Text(chart,10,C.muted,"RIGHT");recent:SetText(L("Recent"))
    local grids,axis,segments,dots,areas={},{},{},{},{}
    for i=1,5 do
        grids[i]=chart:CreateTexture(nil,"ARTWORK");grids[i]:SetColorTexture(.38,.29,.18,design and .40 or .55)
        axis[i]=Text(chart,10,C.muted,"RIGHT")
    end
    for i=1,48 do
        segments[i]=chart:CreateTexture(nil,"ARTWORK",nil,2);segments[i]:SetColorTexture(.94,.69,.32,1)
        dots[i]=chart:CreateTexture(nil,"OVERLAY");dots[i]:SetColorTexture(1,.79,.42,1)
        areas[i]=chart:CreateTexture(nil,design and "ARTWORK" or "BACKGROUND",nil,0);areas[i]:SetColorTexture(.62,.36,.10,.15)
    end
    local lengthTitle=Text(f,12,C.pale);lengthTitle:SetText(L("Win rate by duel duration"))
    local bands={}
    for i=1,3 do
        local p=BronzePanel(f);p.title=Text(p,12,C.pale);p.value=Text(p,16,C.pale,"RIGHT");bands[i]=p
    end
    local footer=Text(f,11,C.muted,"CENTER")
    function f.Reset()period=20;PaintChoice()end
    function f.Paint(data,filter,w)
        local L,F=ns.PersonalRecordsUI.PresentationText,ns.PersonalRecordsUI.PresentationFormat
        local m=ns.PersonalRecords.Insights(data,filter,period)
        local wide=w>=680
        local pad,gap=9,8
        local inner=w-pad*2
        Place(mark,f,pad,8,32,32)
        Label(title,f,48,5,math.max(1,w-248),28,L("Performance Insights"))
        Place(help,f,w-201,9,24,24)
        Place(choice,f,w-170,8,159,27)
        Label(scope,f,49,32,inner-47,15,F(m.scope=="SIMULATED" and "SIMULATED  •  %s  •  %d recorded results" or "%s  •  %d recorded results",L(m.filter),m.count))
        Place(headerLine,f,pad,51,inner,1)
        local cols=wide and 4 or 2
        local cw=(inner-gap*(cols-1))/cols
        local widths=wide and {cw-4,cw+12,cw-4,cw-4} or {cw,cw,cw,cw}
        local fontScale=ns.Settings and ns.Settings.Get("fontScale") or 1
        if type(fontScale)~="number" then fontScale=1 end
        local ch=math.max(94,math.ceil(fontScale*86))
        local narrative=ns.Narrative and ns.Narrative.Progress(m)
        narrativeText:SetShown(narrative~=nil)
        local top=60
        if narrative then
            Label(narrativeText,f,pad,57,inner,40,narrative.body,C.text)
            top=105
        end
        local values={Rate(m.rate),m.count>0 and (F("%dW – %dL",m.wins,m.losses)) or "—",Duration(m.duration),m.spread and F("%.0f pp",m.spread*100) or "—"}
        local sub={
            m.rateDelta and F("%s vs previous %s",PP(m.rateDelta),tostring(m.period)) or (m.count==0 and L("No results yet") or m.period=="all" and L("All available results") or F("Need %d results to compare",2*m.period)),
            L(m.count>0 and "Latest 10 results" or "No completed results"),
            m.durationDelta and F("%+.1fs vs previous %s",m.durationDelta,tostring(m.period)) or (m.durationCount and F("%d timed • countdown included",m.durationCount) or L("No recorded duration")),
            L(m.spread and "Spread across 5-duel blocks" or "20 results required")
        }
        local x=pad
        for i,p in ipairs(tiles)do
            if (i-1)%cols==0 then x=pad end
            local tw=widths[i];local y=top+math.floor((i-1)/cols)*(ch+gap)
            Place(p,f,x,y,tw,ch);x=x+tw+gap
            local icon=math.min(42,math.floor(tw*.25))
            Place(p.icon,p,8,12,icon,icon)
            Label(p.title,p,icon+15,7,tw-icon-21,24,L(tileTitles[i]))
            local color=i==1 and m.rate and (m.rate>.5 and GREEN or m.rate<.5 and RED or C.pale) or C.pale
            Label(p.value,p,icon+15,31,tw-icon-21,34,values[i],color)
            Label(p.sub,p,9,65,tw-18,18,sub[i],i==1 and m.rateDelta and (m.rateDelta>0 and GREEN or m.rateDelta<0 and RED or C.muted) or C.muted)
            if i==2 and #m.form>0 then p.sub:Hide()else p.sub:Show()end
        end
        local formWidth=math.max(1,(widths[2]-18)/10)
        for i,p in ipairs(form)do
            local outcome=m.form[i]
            p:SetShown(outcome~=nil)
            if outcome then
                Place(p,tiles[2],9+(i-1)*formWidth,ch-23,math.max(1,formWidth-2),17)
                if outcome=="won" then p.fill:SetColorTexture(.15,.43,.12,.8)else p.fill:SetColorTexture(.48,.12,.09,.8)end
                p.label:SetText(L(outcome=="won" and "W" or "L"));p.label:SetTextColor(unpack(outcome=="won" and GREEN or RED));p.label:SetAllPoints(p)
            end
        end
        local lower=top+math.ceil(4/cols)*(ch+gap)
        local side=wide and math.floor(inner*.205) or (inner-gap)/2
        local graphWidth=wide and inner-2*(side+gap) or inner
        local graphX=wide and pad+side+gap or pad
        local graphY=wide and lower or lower+124
        local graphH=wide and 142 or 150
        for i,p in ipairs(match)do
            local r=i==1 and m.strongest or i==2 and m.weakest or nil
            local x=i==1 and pad or w-pad-side
            Place(p,f,x,lower,side,wide and graphH or 116)
            Label(p.title,p,7,5,side-14,22,L(i==1 and "Strongest matchup" or "Most challenging matchup"))
            local icon=wide and 49 or 37
            Place(p.icon,p,(side-icon)/2,30,icon,icon)
            if not ns.ClassMatchupsUI.PaintClassIcon(p.icon,r and r.class)then
                U.PaintIcon(p.icon,i==1 and 6 or 7);p.icon:Show();p.icon:SetAlpha(.45)
            else p.icon:SetAlpha(1)end
            local name=r and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[r.class]) or r.name) or L("Not established")
            Label(p.name,p,7,wide and 82 or 68,side-14,24,name)
            Label(p.detail,p,6,wide and 109 or 92,side-12,19,r and F("%s • %dW / %dL",Rate(r.rate),r.wins,r.losses) or L("5 duels required"),r and (i==1 and GREEN or RED) or C.muted)
        end
        Place(chart,f,graphX,graphY,graphWidth,graphH)
        Label(chartTitle,chart,10,5,graphWidth*.61-10,23,L("Win Rate Progression"))
        Label(chartSub,chart,graphWidth*.61,6,graphWidth*.39-9,20,L("Rolling 20 duels"))
        local x0,y0,plotW,plotH=37,34,math.max(1,graphWidth-49),graphH-57
        local count=#m.points
        for i=1,5 do
            local y=y0+(i-1)*plotH/4
            Place(grids[i],chart,x0,y,plotW,1);grids[i]:Show();grids[i]:SetAlpha(count>0 and 1 or .35)
            Label(axis[i],chart,0,y-7,32,14,tostring(100-(i-1)*25).."%");axis[i]:Show();axis[i]:SetAlpha(count>0 and 1 or .45)
        end
        for i=1,48 do segments[i]:Hide();dots[i]:Hide();areas[i]:Hide()end
        local px,py
        for i,value in ipairs(m.points)do
            local x=x0+(count==1 and plotW or (i-1)*plotW/(count-1));local y=y0+(1-value)*plotH
            Place(dots[i],chart,x-2,y-2,4,4);dots[i]:Show()
            if px then
                local dx,dy=x-px,y-py;local len=math.sqrt(dx*dx+dy*dy)
                Place(segments[i],chart,(x+px-len)/2,(y+py)/2-1,len,2)
                segments[i]:SetRotation(-math.atan2(dy,dx));segments[i]:Show()
                local areaY=(y+py)/2
                Place(areas[i],chart,px,areaY,dx,math.max(1,y0+plotH-areaY));areas[i]:Show()
            end
            px,py=x,y
        end
        Label(empty,chart,x0,y0+plotH/2-19,plotW,22,L("No progression recorded"));empty:SetShown(count==0)
        Label(emptyDetail,chart,x0,y0+plotH/2+4,plotW,20,L(m.reason or "20 recorded duels required"));emptyDetail:SetShown(count==0)
        Place(earlier,chart,x0,graphH-19,plotW/2,16);earlier:SetShown(count~=1)
        Place(recent,chart,x0+plotW/2,graphH-19,plotW/2,16);recent:Show()
        earlier:SetAlpha(count>0 and 1 or .45);recent:SetAlpha(count>0 and 1 or .45)
        local by=graphY+graphH+10
        Place(lengthTitle,f,pad,by,inner,20)
        local bw=(inner-gap*2)/3
        for i,p in ipairs(bands)do
            local b=m.lengths[i]
            Place(p,f,pad+(i-1)*(bw+gap),by+24,bw,34)
            Label(p.title,p,8,3,bw*.52-8,28,L(b and b.label or ({"Under 30s","30–59s","60s or more"})[i]))
            Label(p.value,p,bw*.52,3,bw*.48-8,28,b and b.total>0 and (Rate(b.rate).." ("..b.total..")") or "—")
        end
        Label(footer,f,pad,by+61,inner,17,L(m.reason or "Completed wins/losses only • countdown included • class highlights need 5 encounters"))
        return by+84
    end
    return f
end

function U.Create(parent,changed,openProfile,design)
    local viewport=CreateFrame("ScrollFrame",nil,parent);viewport:Hide()
    local f=CreateFrame("Frame",nil,viewport);f:SetSize(1,1);viewport:SetScrollChild(f)
    local offset,contentHeight,bar=0,1,nil
    local function Offset(v)
        offset=math.max(0,math.min(v,math.max(0,contentHeight-viewport:GetHeight())))
        viewport:SetVerticalScroll(offset);if bar then bar:Refresh() end
    end
    local function Wheel(_,delta) Offset(offset-delta*42) end
    viewport:EnableMouseWheel(true);viewport:SetScript("OnMouseWheel",Wheel)
    bar=ns.Widgets.ScrollBar(viewport,function()return viewport:GetHeight(),contentHeight,offset end,Offset,{})
    viewport.Content=f
    function viewport.ContentWidth(w)return math.max(1,w-18) end
    local function Surface(parent,kind,accent)if design then return design.Surface(parent,kind,accent) end;return Panel(parent) end
    local function Action(parent,label,fn)if design then return design.Action(parent,label,fn,13) end;return Button(parent,label,fn) end
    local hero=Surface(f,"header");local portrait=hero:CreateTexture(nil,"ARTWORK")
    local portraitFrame
    if design then
        portraitFrame=CreateFrame("Frame",nil,hero);portraitFrame:EnableMouse(false)
        S.Plate(portraitFrame,"profilePortrait",{corner=9,center=false,layer="OVERLAY",sublevel=2})
    end
    local name=Text(hero,design and 27 or 22,C.pale);local identity=Text(hero,design and 14 or 13,C.text)
    local crest=hero:CreateTexture(nil,"ARTWORK")
    local recordsHeader=design and Surface(f,"header")
    local heading=Text(recordsHeader or f,design and 20 or 17,C.pale);local mark=(recordsHeader or f):CreateTexture(nil,"ARTWORK")
    U.PaintIcon(mark,1)
    local filters,buttons={"All Duels","Ranked","Unranked"},{}
    local selected="All Duels"
    local rivalryY=0
    local jumpRival=false
    local rival=ns.RivalriesUI.Create(f,changed,openProfile,Wheel,design)
    viewport:HookScript("OnHide",rival.Collapse)
    local matchups=ns.ClassMatchupsUI.Create(f,changed,Wheel,design)
    local insights=CreateInsights(f,parent,changed,Wheel,viewport,design)
    for i,filter in ipairs(filters) do
        local key=filter
        buttons[i]=Action(f,key,function()selected=key;rival.Reset();matchups.Reset();changed()end)
        buttons[i]:EnableMouseWheel(true);buttons[i]:SetScript("OnMouseWheel",Wheel)
    end
    local toggle=Action(f,"Rivalries",function()
        Offset(rivalryY)
        if viewport.discoveryLocal and ns.Feedback and ns.Feedback.Acknowledge then ns.Feedback.Acknowledge("profile-rivalries-v1") end
    end)
    toggle:EnableMouseWheel(true);toggle:SetScript("OnMouseWheel",Wheel)
    local hint=Text(f,11,C.muted,"CENTER")
    local rows={}
    for i,def in ipairs(ns.PersonalRecords.Rows) do
        local row=Surface(f,"card");row.icon=row:CreateTexture(nil,"ARTWORK");U.PaintIcon(row.icon,i)
        row.name=Text(row,design and 16 or 14,C.pale);row.name:SetText(L(def.label))
        row.desc=Text(row,11,C.text);row.desc:SetWordWrap(true);row.desc:SetText(L(def.description))
        row.value=Text(row,design and 25 or 22,C.pale,"RIGHT");rows[i]=row
    end
    function viewport.ScrollToTop()Offset(0)end
    function viewport.Reset()selected="All Duels";jumpRival=false;rival.Reset();matchups.Reset();insights.Reset();Offset(0) end
    function viewport.SelectRival(id)
        selected="All Duels";rival.Reset();rival.Select(id);matchups.Reset();jumpRival=true
    end
    function viewport.Paint(data,player,info,spec,profile)
        local L=ns.PersonalRecordsUI.PresentationText
        viewport.discoveryLocal=data.scope=="LOCAL" and data.me==player and not data.storageReason and not data.recordingDisabled
        local w=viewport.ContentWidth(viewport:GetWidth())
        f:SetWidth(w)
        Place(hero,f,0,0,w,62);Place(portrait,hero,9,8,46,46)
        if portraitFrame then Place(portraitFrame,hero,7,6,50,50) end
        Place(name,hero,65,5,w-135,28);Place(identity,hero,65,34,w-135,22)
        Place(crest,hero,w-65,2,58,58)
        name:SetText(info and (info.name or info.fullName) or L("Unknown player"))
        local race=ns.PlayerShowcase.Race(player,data.scope)
        identity:SetText(info and ((race and race.." " or "")..(info.class or L("Unknown class"))..(spec and "  •  "..spec or "").."  •  "..(info.faction or L("Unknown faction"))) or L("Identity unavailable"))
        if not ns.PlayerShowcase.PaintPortrait(portrait,player,data.scope,info) then
            U.PaintIcon(portrait,1)
        end
        if ns.ChallengesUI then ns.ChallengesUI.PaintFaction(crest,info and info.faction) else crest:Hide() end
        local insightHeight=insights.Paint(data,selected,w)
        Place(insights,f,0,144,w,insightHeight)
        local headerY=144+insightHeight+12
        if recordsHeader then Place(recordsHeader,f,0,headerY,w,32) end
        Place(mark,f,design and 8 or 0,headerY+1,28,28);Place(heading,f,design and 42 or 34,headerY,design and 187 or 195,30)
        heading:SetText(L("Personal Records"))
        local toggleW=math.min(190,w*.26)
        local filterW=math.min(92,math.floor((w-toggleW-235)/3))
        for i,b in ipairs(buttons) do
            Place(b,f,w-toggleW-12-3*filterW+(i-1)*filterW,headerY+2,filterW-4,26)
            if design and b.plate then b.plate:SetStyle(filters[i]==selected and "profileTabOn" or "profileTabOff");b:SetAlpha(1)
            else b:SetAlpha(filters[i]==selected and 1 or .72) end;b:Show()
        end
        toggle.label:SetText(L("Rivalries"))
        Place(toggle,f,w-toggleW,headerY+2,toggleW,26)
        local model=ns.PersonalRecords.Evaluate(data,selected,profile)
        local hintText=data.scope=="SIMULATED" and "Local test — no personal records saved" or model.reason or "Recorded duels • Countdown included • UTC days"
        local startY=headerY+36;local col=math.floor((w-10)/2)
        local fontScale=ns.Settings and ns.Settings.Get("fontScale") or 1
        local rh=math.max(66,math.floor(fontScale*54))
        local hintY=startY+4*(rh+6)
        hint:SetText(L(hintText));Place(hint,f,0,hintY,w,17);hint:Show()
        for i,row in ipairs(rows) do
            row:Show()
            do
                local x=(i-1)%2*(col+10);local y=startY+math.floor((i-1)/2)*(rh+6)
                local cw=(i-1)%2==0 and col or w-col-10
                Place(row,f,x,y,cw,rh)
                local icon=math.min(50,rh-10);local left=icon+14;local valueW=math.min(100,cw*.29)
                Place(row.icon,row,6,(rh-icon)/2,icon,icon)
                Place(row.name,row,left,3,cw-left-valueW-8,20)
                Place(row.desc,row,left,24,cw-left-valueW-8,math.max(16,rh-27))
                Place(row.value,row,cw-valueW-8,4,valueW,rh-8)
                if S.ConstrainText then S.ConstrainText(row.name,cw-left-valueW-8,20,9);S.ConstrainText(row.value,valueW,rh-8,9) end
                row.value:SetText(ns.PersonalRecords.Format(ns.PersonalRecords.Rows[i].key,model.values[ns.PersonalRecords.Rows[i].key],selected))
            end
        end
        rivalryY=hintY+26
        local height=rival.Paint(data,selected,w)
        Place(rival,f,0,rivalryY,w,height)
        local matchupY=rivalryY+height+12
        local matchupHeight=matchups.Paint(data,selected,w)
        Place(matchups,f,0,matchupY,w,matchupHeight)
        contentHeight=matchupY+matchupHeight+6
        f:SetHeight(contentHeight)
        if viewport.UpdateScrollChildRect then viewport:UpdateScrollChildRect() end
        if jumpRival then jumpRival=false;Offset(rivalryY) else Offset(offset) end
        -- Start only after layout is complete; updates/filtering do not replay.
        insights.Reveal(offset>100)
    end
    return viewport
end
