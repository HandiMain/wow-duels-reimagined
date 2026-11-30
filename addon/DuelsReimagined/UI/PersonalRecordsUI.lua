local _,ns=...
local U={};ns.PersonalRecordsUI=U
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
    local b=S.Action(p,label,"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false,fontSize=13})
    b:SetScript("OnClick",fn);return b
end
function U.PaintIcon(t,index)
    if type(index)~="number" or index<1 or index>8 or index~=math.floor(index) then t:SetTexture(nil);return false end
    local x,y=(index-1)%4*64,math.floor((index-1)/4)*64
    t:SetTexture(ART);t:SetTexCoord((x+.5)/256,(x+63.5)/256,(y+.5)/128,(y+63.5)/128)
    ns.Chrome.Sharp(t);return true
end
-- One bounded, lazily constructed extension of the existing statistics page.
local function CreateInsights(parent,owner,changed,wheel)
    local f=Panel(parent)
    local title=Text(f,18,C.pale);title:SetText("Performance Insights")
    local scope=Text(f,11,C.muted,"RIGHT")
    local mark=f:CreateTexture(nil,"ARTWORK");U.PaintIcon(mark,6)
    local period=20
    local periods={{key="20",label="Last 20 duels"},{key="50",label="Last 50 duels"},{key="all",label="All recorded duels"}}
    local choice,choiceLabel=ns.Widgets.ChoiceControl(f,150)
    local function PaintChoice()
        for _,v in ipairs(periods)do if v.key==tostring(period)then choiceLabel:SetText(v.label)end end
    end
    choice:SetScript("OnClick",function()
        ns.Widgets.OpenChoices(choice,periods,tostring(period),function(key)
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
    local function PP(v)return string.format("%+.0f pp",v*100)end
    local function Duration(v)return ns.PersonalRecords.Format("longest",v)end
    local tiles={}
    local tileTitles={"Recent Win Rate","Recent Record","Avg. Duel Duration","Win-rate Consistency"}
    local descriptions={
        "Wins divided by completed wins and losses. Disputed results excluded. Change compares equal, non-overlapping samples.",
        "Latest ten eligible results, oldest to newest. W = win, L = loss.",
        "Recorded duration includes the countdown. Comparison requires complete duration evidence in both samples.",
        "Difference between highest and lowest win rates across non-overlapping five-duel blocks. Smaller spread means more even results, not greater skill."
    }
    for i,label in ipairs(tileTitles)do
        local p=Panel(f);p.title=Text(p,12,C.pale);p.title:SetText(label)
        p.icon=p:CreateTexture(nil,"ARTWORK");U.PaintIcon(p.icon,({6,1,2,3})[i])
        p.value=Text(p,23,C.pale);p.sub=Text(p,11,C.muted)
        p:EnableMouse(true);p:EnableMouseWheel(true);p:SetScript("OnMouseWheel",wheel)
        if ns.Tooltips then ns.Tooltips.Bind(p,{title=label,detail=descriptions[i],outsideWindow=true})end
        tiles[i]=p
    end
    local form={}
    for i=1,10 do
        local p=Panel(tiles[2]);p.label=Text(p,10,C.text,"CENTER");form[i]=p
    end
    local match={}
    for i,label in ipairs({"Strongest matchup","Most challenging matchup"})do
        local p=Panel(f);p.title=Text(p,12,C.pale);p.title:SetText(label)
        p.icon=p:CreateTexture(nil,"ARTWORK");p.name=Text(p,16,C.text)
        p.detail=Text(p,11,C.muted);match[i]=p
    end
    local chart=Panel(f);local chartTitle=Text(chart,13,C.pale);chartTitle:SetText("Win Rate Progression")
    local chartSub=Text(chart,10,C.muted,"RIGHT");chartSub:SetText("Rolling 20 duels")
    local empty=Text(chart,12,C.muted,"CENTER")
    local earlier=Text(chart,10,C.muted);earlier:SetText("Earlier")
    local recent=Text(chart,10,C.muted,"RIGHT");recent:SetText("Recent")
    local grids,axis,segments,dots,areas={},{},{},{},{}
    for i=1,5 do
        grids[i]=chart:CreateTexture(nil,"ARTWORK");grids[i]:SetColorTexture(.38,.29,.18,.55)
        axis[i]=Text(chart,10,C.muted,"RIGHT")
    end
    for i=1,48 do
        segments[i]=chart:CreateTexture(nil,"ARTWORK",nil,2);segments[i]:SetColorTexture(.94,.69,.32,1)
        dots[i]=chart:CreateTexture(nil,"OVERLAY");dots[i]:SetColorTexture(1,.79,.42,1)
        areas[i]=chart:CreateTexture(nil,"BACKGROUND");areas[i]:SetColorTexture(.62,.36,.10,.15)
    end
    local lengthTitle=Text(f,12,C.pale);lengthTitle:SetText("Win rate by duel duration")
    local bands={}
    for i=1,3 do
        local p=Panel(f);p.title=Text(p,11,C.muted);p.value=Text(p,15,C.pale,"RIGHT");bands[i]=p
    end
    local footer=Text(f,11,C.muted,"CENTER")
    function f.Reset()period=20;PaintChoice()end
    function f.Paint(data,filter,w)
        local m=ns.PersonalRecords.Insights(data,filter,period)
        local wide=w>=680
        local pad,gap=9,8
        local inner=w-pad*2
        Place(mark,f,pad,8,24,24)
        Label(title,f,39,5,math.max(1,w-206),30,"Performance Insights")
        Place(choice,f,w-164,8,154,26)
        Label(scope,f,pad,35,inner,17,(m.scope=="SIMULATED" and "SIMULATED • " or "")..m.filter.." • "..m.count.." recorded results")
        local cols=wide and 4 or 2
        local cw=(inner-gap*(cols-1))/cols
        local fontScale=ns.Settings and ns.Settings.Get("fontScale") or 1
        if type(fontScale)~="number" then fontScale=1 end
        local ch=math.max(100,math.ceil(fontScale*86))
        local top=57
        local values={Rate(m.rate),m.count>0 and (m.wins.."W – "..m.losses.."L") or "—",Duration(m.duration),m.spread and string.format("%.0f pp",m.spread*100) or "—"}
        local sub={
            m.rateDelta and (PP(m.rateDelta).." vs previous "..m.period) or (m.count==0 and "No results yet" or m.period=="all" and "All available results" or "Need "..(2*m.period).." results to compare"),
            m.count>0 and "Latest 10 results" or "No completed results",
            m.durationDelta and (string.format("%+.1fs vs previous %s",m.durationDelta,m.period)) or (m.durationCount and (m.durationCount.." timed • countdown included") or "No recorded duration"),
            m.spread and "Spread across 5-duel blocks" or "20 results required"
        }
        for i,p in ipairs(tiles)do
            local x=pad+((i-1)%cols)*(cw+gap);local y=top+math.floor((i-1)/cols)*(ch+gap)
            Place(p,f,x,y,cw,ch)
            Place(p.icon,p,6,8,29,29)
            Label(p.title,p,41,5,cw-47,20,tileTitles[i])
            local color=i==1 and m.rate and (m.rate>.5 and GREEN or m.rate<.5 and RED or C.pale) or C.pale
            Label(p.value,p,41,26,cw-47,30,values[i],color)
            Label(p.sub,p,7,59,cw-14,18,sub[i],i==1 and m.rateDelta and (m.rateDelta>0 and GREEN or m.rateDelta<0 and RED or C.muted) or C.muted)
        end
        local formWidth=math.max(1,(cw-17)/10)
        for i,p in ipairs(form)do
            local outcome=m.form[i]
            p:SetShown(outcome~=nil)
            if outcome then
                Place(p,tiles[2],8+(i-1)*formWidth,ch-19,math.max(1,formWidth-2),14)
                p.label:SetText(outcome=="won" and "W" or "L");p.label:SetTextColor(unpack(outcome=="won" and GREEN or RED));p.label:SetAllPoints(p)
            end
        end
        local lower=top+math.ceil(4/cols)*(ch+gap)
        local side=wide and math.floor(inner*.24) or (inner-gap)/2
        local graphWidth=wide and inner-2*(side+gap) or inner
        local graphX=wide and pad+side+gap or pad
        local graphY=wide and lower or lower+94
        local graphH=130
        for i,p in ipairs(match)do
            local r=i==1 and m.strongest or i==2 and m.weakest or nil
            local x=i==1 and pad or w-pad-side
            Place(p,f,x,lower,side,wide and graphH or 86)
            Label(p.title,p,8,6,side-16,20,i==1 and "Strongest matchup" or "Most challenging matchup")
            Place(p.icon,p,8,30,34,34)
            if not ns.ClassMatchupsUI.PaintClassIcon(p.icon,r and r.class)then
                U.PaintIcon(p.icon,i==1 and 6 or 7);p.icon:Show();p.icon:SetAlpha(.45)
            else p.icon:SetAlpha(1)end
            local name=r and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[r.class]) or r.name) or "Not established"
            Label(p.name,p,48,30,side-56,22,name)
            Label(p.detail,p,48,51,side-56,19,r and (Rate(r.rate).." • "..r.wins.."W / "..r.losses.."L") or "5 duels required",r and (i==1 and GREEN or RED) or C.muted)
        end
        Place(chart,f,graphX,graphY,graphWidth,graphH)
        Label(chartTitle,chart,8,3,graphWidth*.54-8,20,"Win Rate Progression")
        Label(chartSub,chart,graphWidth*.54,3,graphWidth*.46-8,20,"Rolling 20 duels")
        local x0,y0,plotW,plotH=35,30,math.max(1,graphWidth-46),77
        local count=#m.points
        for i=1,5 do
            local y=y0+(i-1)*plotH/4
            Place(grids[i],chart,x0,y,plotW,1);grids[i]:SetShown(count>0)
            Label(axis[i],chart,0,y-7,30,14,tostring(100-(i-1)*25).."%");axis[i]:SetShown(count>0)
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
        Label(empty,chart,8,30,graphWidth-16,77,m.reason or "20 recorded duels required");empty:SetShown(count==0)
        Place(earlier,chart,x0,109,plotW/2,16);earlier:SetShown(count>1)
        Place(recent,chart,x0+plotW/2,109,plotW/2,16);recent:SetShown(count>0)
        local by=graphY+graphH+8
        Place(lengthTitle,f,pad,by,inner,18)
        local bw=(inner-gap*2)/3
        for i,p in ipairs(bands)do
            local b=m.lengths[i]
            Place(p,f,pad+(i-1)*(bw+gap),by+22,bw,30)
            Label(p.title,p,6,2,bw*.52-6,26,b and b.label or ({"Under 30s","30–59s","60s or more"})[i])
            Label(p.value,p,bw*.52,2,bw*.48-6,26,b and b.total>0 and (Rate(b.rate).." ("..b.total..")") or "—")
        end
        Label(footer,f,pad,by+56,inner,17,m.reason or "Completed wins/losses only • countdown included • class highlights need 5 encounters")
        return by+80
    end
    return f
end

function U.Create(parent,changed,openProfile)
    local viewport=CreateFrame("ScrollFrame",nil,parent);viewport:Hide()
    local f=CreateFrame("Frame",nil,viewport);f:SetSize(1,1);viewport:SetScrollChild(f)
    local offset,contentHeight,bar=0,1,nil
    local function Offset(v)
        offset=math.max(0,math.min(v,math.max(0,contentHeight-viewport:GetHeight())))
        viewport:SetVerticalScroll(offset);if bar then bar:Refresh() end
    end
    local function Wheel(_,delta) Offset(offset-delta*42) end
    viewport:EnableMouseWheel(true);viewport:SetScript("OnMouseWheel",Wheel)
    bar=ns.Widgets.ScrollBar(viewport,function()return viewport:GetHeight(),contentHeight,offset end,Offset)
    viewport.Content=f
    function viewport.ContentWidth(w)return math.max(1,w-18) end
    local hero=Panel(f);local portrait=hero:CreateTexture(nil,"ARTWORK")
    local name=Text(hero,22,C.pale);local identity=Text(hero,13,C.text)
    local crest=hero:CreateTexture(nil,"ARTWORK")
    local heading=Text(f,17,C.pale);local mark=f:CreateTexture(nil,"ARTWORK")
    U.PaintIcon(mark,1)
    local filters,buttons={"All Duels","Ranked","Unranked"},{}
    local selected="All Duels"
    local rivalryY=0
    local jumpRival=false
    local rival=ns.RivalriesUI.Create(f,changed,openProfile,Wheel)
    local matchups=ns.ClassMatchupsUI.Create(f,changed,Wheel)
    local insights=CreateInsights(f,parent,changed,Wheel)
    for i,filter in ipairs(filters) do
        local key=filter
        buttons[i]=Button(f,key,function()selected=key;rival.Reset();matchups.Reset();changed()end)
        buttons[i]:EnableMouseWheel(true);buttons[i]:SetScript("OnMouseWheel",Wheel)
    end
    local toggle=Button(f,"Rivalries",function()Offset(rivalryY)end)
    toggle:EnableMouseWheel(true);toggle:SetScript("OnMouseWheel",Wheel)
    local hint=Text(f,11,C.muted,"CENTER")
    local rows={}
    for i,def in ipairs(ns.PersonalRecords.Rows) do
        local row=Panel(f);row.icon=row:CreateTexture(nil,"ARTWORK");U.PaintIcon(row.icon,i)
        row.name=Text(row,14,C.pale);row.name:SetText(def.label)
        row.desc=Text(row,11,C.text);row.desc:SetWordWrap(true);row.desc:SetText(def.description)
        row.value=Text(row,22,C.pale,"RIGHT");rows[i]=row
    end
    function viewport.Reset()selected="All Duels";jumpRival=false;rival.Reset();matchups.Reset();insights.Reset();Offset(0) end
    function viewport.SelectRival(id)
        selected="All Duels";rival.Reset();rival.Select(id);matchups.Reset();jumpRival=true
    end
    function viewport.Paint(data,player,info,spec,profile)
        local w=viewport.ContentWidth(viewport:GetWidth())
        f:SetWidth(w)
        Place(hero,f,0,0,w,62);Place(portrait,hero,9,8,46,46)
        Place(name,hero,65,5,w-135,28);Place(identity,hero,65,34,w-135,22)
        Place(crest,hero,w-65,2,58,58)
        name:SetText(info and (info.name or info.fullName) or "Unknown player")
        local race=ns.PlayerShowcase.Race(player,data.scope)
        identity:SetText(info and ((race and race.." " or "")..(info.class or "Unknown class")..(spec and "  •  "..spec or "").."  •  "..(info.faction or "Unknown faction")) or "Identity unavailable")
        if not ns.PlayerShowcase.PaintPortrait(portrait,player,data.scope,info) then
            U.PaintIcon(portrait,1)
        end
        if ns.ChallengesUI then ns.ChallengesUI.PaintFaction(crest,info and info.faction) else crest:Hide() end
        local insightHeight=insights.Paint(data,selected,w)
        Place(insights,f,0,140,w,insightHeight)
        local headerY=140+insightHeight+12
        Place(mark,f,0,headerY+1,28,28);Place(heading,f,34,headerY,195,30)
        heading:SetText("Personal Records")
        local toggleW=math.min(190,w*.26)
        local filterW=math.min(92,math.floor((w-toggleW-235)/3))
        for i,b in ipairs(buttons) do
            Place(b,f,w-toggleW-12-3*filterW+(i-1)*filterW,headerY+2,filterW-4,26)
            b:SetAlpha(filters[i]==selected and 1 or .72);b:Show()
        end
        toggle.label:SetText("Rivalries")
        Place(toggle,f,w-toggleW,headerY+2,toggleW,26)
        local model=ns.PersonalRecords.Evaluate(data,selected,profile)
        local hintText=data.scope=="SIMULATED" and "Local test — no personal records saved" or model.reason or "Recorded duels • Countdown included • UTC days"
        local startY=headerY+36;local col=math.floor((w-10)/2)
        local fontScale=ns.Settings and ns.Settings.Get("fontScale") or 1
        local rh=math.max(66,math.floor(fontScale*54))
        local hintY=startY+4*(rh+6)
        hint:SetText(hintText);Place(hint,f,0,hintY,w,17);hint:Show()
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
    end
    return viewport
end
