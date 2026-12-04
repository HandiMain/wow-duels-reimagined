local _,ns=...
-- Combat Review's post-duel workspace; original interactive review owns the Timeline.
local S,C=ns.Style,ns.Style.color
local A=ns.CombatReviewAnalysis
local D={};ns.CombatReviewDashboard=D
local tabs={"Timeline","Duel Breakdown","Comparison","Dual Review"}
local outcomes={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown"}
local function Time(ms)return string.format("%.2fs",ms/1000)end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,t,size,color,wrap)
    local l=S.Text(p,t,size,color);l:SetWordWrap(wrap==true);l:SetJustifyV("TOP");return l
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9});return f
end
local function Button(p,title,fn)
    local b=S.Action(p,title,"footer",{plate="dark",tooltip=false,minimumFont=9,refitOnText=true});b:SetScript("OnClick",fn);return b
end
local function TextHeight(l,width)
    l:SetWidth(math.max(1,width));l:SetHeight(0)
    local ok,h=pcall(l.GetStringHeight,l)
    if ok and type(issecretvalue)=="function" then local readable,secret=pcall(issecretvalue,h);ok=readable and not secret end
    if ok and type(h)=="number" and h==h and h>0 and h<100000 then return math.ceil(h)+8 end
    return math.max(40,math.ceil(#(l:GetText() or "")/math.max(12,width/8))*20)
end
local function Lines(t)return table.concat(t,"\n")end
local function Description(r)
    return (outcomes[r.outcome] or "Unknown").." | "..(r.client=="retail" and "Retail" or "Forever").." | "..Time(r.elapsed).." including countdown"
end
function D.New(parent,onLayout)
    local V={};local f=CreateFrame("Frame",nil,parent);f:Hide();V.frame=f
    local record,revision,note,analysis=nil,nil,"",nil
    local latestID,savedMode,ids,confirmDelete=nil,false,{},nil
    local library={collapsed=false,items={},reset=true}
    local comparisonIDs,comparisonIndex={},1
    local tab=1;local raw
    local story,preview,priorContext
    -- Fixed library and independent review viewport: only the detail scrolls.
    local viewport=CreateFrame("ScrollFrame",nil,f)
    viewport:EnableMouseWheel(true);if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local content=CreateFrame("Frame",nil,viewport);content:SetSize(1,1);viewport:SetScrollChild(content)
    local page=CreateFrame("Frame",nil,content)
    function library.DetailOffset(value)
        viewport:SetVerticalScroll(math.max(0,math.min(value or 0,math.max(0,content:GetHeight()-viewport:GetHeight()))))
    end
    library.detailBar=ns.Widgets.ScrollBar(f,function()return viewport:GetHeight(),content:GetHeight(),viewport:GetVerticalScroll()end,library.DetailOffset,{viewport=viewport})
    viewport:SetScript("OnMouseWheel",function(_,delta)library.DetailOffset(viewport:GetVerticalScroll()-delta*48);library.detailBar:Refresh()end)
    function library.Finish(w,h,reviewHeight)
        content:SetSize(w,math.max(1,reviewHeight));library.DetailOffset(viewport:GetVerticalScroll())
        library.detailBar:Refresh();return h
    end
    local tabButtons,cards,dots,bars={},{},{},{}
    local relayout,Switch
    local nav=CreateFrame("Frame",nil,f)
    for i,title in ipairs(tabs) do local index=i;tabButtons[i]=Button(nav,title,function()Switch(index)end) end
    local selector=Panel(f)
    local SelectID,ReloadIDs,ChangeCollection
    local recent=Button(selector,"Recent Duels",function()ChangeCollection(false)end)
    local saved=Button(selector,"Saved Duels",function()ChangeCollection(true)end)
    local collectionLabel=Label(selector,"",11,C.muted)
    library.title=Label(selector,"Duel Recording Library",16,C.pale)
    library.toggle=Button(f,"Hide library",function()library.collapsed=not library.collapsed;relayout()end)
    local delete=Button(selector,"Delete saved",function()
        if not savedMode or not revision then return end
        if confirmDelete~=revision then confirmDelete=revision;relayout();return end
        if raw then raw.SetRecord(nil) end
        ns.Settings.DeleteAcademySavedReview(revision);confirmDelete=nil
        ReloadIDs();SelectID(ids[1]);relayout()
    end)
    local pinStatus=Label(selector,"",11,C.muted,true)
    local classes={WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",
        DEATHKNIGHT="Death Knight",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",MONK="Monk",
        DRUID="Druid",DEMONHUNTER="Demon Hunter",EVOKER="Evoker"}
    local function CardRow(parent,click)
        local b=CreateFrame("Button",nil,parent);b:RegisterForClicks("LeftButtonUp")
        b.plate=S.Plate(b,"studioAccordion",{corner=9,layer="BACKGROUND",sublevel=0})
        b.wash=b:CreateTexture(nil,"BACKGROUND",nil,1);b.wash:SetPoint("TOPLEFT",b,"TOPLEFT",5,-5);b.wash:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-5,5)
        b.accent=b:CreateTexture(nil,"ARTWORK");b.accent:SetPoint("TOPLEFT",b,"TOPLEFT",5,-8);b.accent:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",5,8);b.accent:SetWidth(2)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexCoord(.07,.93,.07,.93)
        -- Live icon and text; one shared bronze plate owns the rim.
        b.name=Label(b,"",13,C.pale);b.meta=Label(b,"",11,C.muted)
        b.result=Label(b,"",12,C.text);b.duration=Label(b,"",11,C.muted)
        b.result:SetJustifyH("RIGHT");b.duration:SetJustifyH("RIGHT")
        b.pin=CreateFrame("Button",nil,b);b.pin:RegisterForClicks("LeftButtonUp")
        b.pin.glyph=b.pin:CreateTexture(nil,"OVERLAY")
        b.pin.glyph:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\WarGamesPickerGlyphs.tga")
        b.pin.glyph:SetSize(21,21);b.pin.glyph:SetPoint("CENTER",b.pin,"CENTER")
        b.pin:EnableMouseWheel(true);b.pin:SetScript("OnMouseWheel",function(_,delta)if library.list then library.list.Wheel(delta) end end)
        b.pin:SetScript("OnClick",function(self)
            local item=b.item;if not item then return end
            if raw then raw.SetRecord(nil) end
            local ok,why=ns.Settings.SetAcademyReviewFavorite(item.id,not self.favorite)
            pinStatus:SetText(ok and "" or why or "Bookmark unavailable")
            confirmDelete=nil;ReloadIDs()
            local keep
            for _,id in ipairs(ids) do if id==revision then keep=id;break end end
            SelectID(keep or ids[1]);relayout()
        end)
        b:SetScript("OnClick",function(self)if self.item then click(self.item)end end)
        b:SetScript("OnEnter",function(self)self.plate:SetTint(1,1,1);self.wash:SetAlpha(.34)end)
        b:SetScript("OnLeave",function(self)self.plate:SetTint(1,1,1);self.wash:SetAlpha(.18)end)
        if ns.Tooltips then ns.Tooltips.Bind(b.pin,function()
            return {title=b.pin.favorite and "Remove bookmark" or "Save duel",detail=b.pin.favorite and "Notes remain saved when a bookmark is removed." or "Keep this recording in Saved Duels."}
        end) end
        return b
    end
    local function CardPaint(b,item,w,h)
        local s=ns.Settings.GetAcademyReviewSummary(item.id);b.item=item
        local c=s and s.outcome=="won" and {.42,.78,.26,1} or s and s.outcome=="lost" and {.95,.34,.28,1} or C.muted
        b.plate:SetStyle(item.id==revision and "studioSelected" or "studioAccordion")
        b.wash:SetColorTexture(c[1]*.26,c[2]*.26,c[3]*.26,.55);b.wash:SetAlpha(.18)
        b.accent:SetColorTexture(c[1],c[2],c[3],.9)
        local class=s and s.opponentClass
        b.icon:SetTexture(classes[class] and ("Interface\\Icons\\ClassIcon_"..class) or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.name:SetText("#"..item.id);b.meta:SetText(classes[class] or "Class not recorded")
        b.result:SetText(s and (outcomes[s.outcome] or "Unknown") or "Unavailable");b.result:SetTextColor(unpack(c))
        local secs=s and math.floor(s.elapsed/1000) or 0
        b.duration:SetText(s and string.format("%d:%02d",math.floor(secs/60),secs%60) or "—")
        At(b.icon,b,12,10,36,36)
        local right=math.max(60,math.min(92,w*.32))
        At(b.name,b,57,7,math.max(1,w-right-91),20)
        At(b.meta,b,57,29,math.max(1,w-right-91),18)
        At(b.result,b,w-right-32,7,right,20);At(b.duration,b,w-right-32,29,right,18)
        S.ConstrainText(b.meta,math.max(1,w-right-91),18,9)
        S.ConstrainText(b.result,right,20,9)
        At(b.pin,b,w-31,10,26,36)
        b.pin.favorite=s and s.favorite==true or false
        b.pin.glyph:SetTexCoord(b.pin.favorite and .25 or 0,b.pin.favorite and .5 or .25,0,1)
        b.pin.glyph:SetAlpha(b.pin.favorite and 1 or .72)
        b.pin:SetEnabled(s~=nil)
    end
    -- Reuse the history viewport's fixed pool, clipping, scroll and motion.
    library.list=ns.HistoryScroll.Create(selector,59,CardRow,function(item)
        SelectID(item.id);confirmDelete=nil;relayout()
    end,function(row,parent,x,y,w,h)At(row,parent,x,y,w,h-4)end)
    library.list.Configure(function()return library.items,0 end,CardPaint,{frame=CreateFrame("Frame",nil,selector),Height=function()return 0 end})
    library.list.SetEmptyText("No recordings")
    library.list:Hide()
    local function Card(i)
        if cards[i] then return cards[i] end
        local p=Panel(page);p.title=Label(p,"",17,C.pale);p.body=Label(p,"",13,C.text,true);cards[i]=p;return p
    end
    local function PlaceCard(i,title,body,y,w)
        local p=Card(i);p.title:SetText(title);p.body:SetText(body)
        local h=TextHeight(p.body,w-24)
        At(p,page,0,y,w,h+42);At(p.title,p,12,8,w-24,25);S.ConstrainText(p.title,w-24,25,10);At(p.body,p,12,35,w-24,h);p:Show();return y+h+51
    end
    local function Bar(i)
        if bars[i] then return bars[i] end
        local p=CreateFrame("Frame",nil,page);p.label=Label(p,"",12,C.text);p.value=Label(p,"",12,C.pale)
        p.track=p:CreateTexture(nil,"BACKGROUND");p.track:SetColorTexture(.18,.15,.11,1)
        p.fill=p:CreateTexture(nil,"ARTWORK");bars[i]=p;return p
    end
    local plot=Panel(page)
    local plotTitle=Label(plot,"Health & resource observations",17,C.pale)
    local plotHint=Label(plot,"",12,C.muted,true)
    local axis=plot:CreateTexture(nil,"ARTWORK");axis:SetColorTexture(.5,.4,.25,.6)
    local topTick=Label(plot,"100%",10,C.muted);local bottomTick=Label(plot,"0%",10,C.muted)
    local startTick=Label(plot,"0s",10,C.muted);local endTick=Label(plot,"",10,C.muted)
    local function Dot(i)
        if dots[i] then return dots[i] end
        local d=plot:CreateTexture(nil,"ARTWORK");dots[i]=d;return d
    end
    -- Same graph owns both views; the Breakdown adds a clean grid and
    -- connects only consecutive readable samples with the same resource type.
    local chart={lines={},grid={},ticks={}}
    local function HideChart()
        for _,list in ipairs({chart.lines,chart.grid,chart.ticks}) do
            for _,region in ipairs(list) do region:Hide() end
        end
        if chart.well then chart.well:Hide();chart.legend:Hide() end
    end
    local function Graph(y,w,parent,x)
        HideChart()
        local polished=x~=nil
        plot:SetParent(parent)
        local h=polished and 222 or 215;At(plot,parent,x or 0,y,w,h);plot:Show()
        plotTitle:SetText(polished and "Health & Resource Context" or "Health & resource observations")
        At(plotTitle,plot,12,8,w-24,24);S.ConstrainText(plotTitle,w-24,24,10)
        local text=analysis.health.." readable health samples (green) | "..analysis.power.." readable resource samples (blue). Individual observations only; gaps are unknown."
        if #analysis.samples==0 then text="No context samples in this recording. Future eligible duels are recorded automatically."
        elseif analysis.health+analysis.power==0 then text="Health and resources were restricted or unavailable. No values are inferred." end
        if polished and analysis.health+analysis.power>0 then text="Recorded samples • gaps are unknown." end
        plotHint:SetText(text);At(plotHint,plot,12,36,w-24,polished and 29 or 42)
        local hasValues=analysis.health+analysis.power>0
        for _,v in ipairs({axis,topTick,bottomTick,startTick,endTick}) do v:SetShown(hasValues) end
        if not hasValues then
            for _,d in ipairs(dots) do d:Hide() end
            plot:SetHeight(84);return y+93
        end
        local x0,xw=40,math.max(1,w-62)
        local bottom,range=polished and 183 or 172,polished and 103 or 87
        At(axis,plot,x0,bottom+3,xw,1)
        At(topTick,plot,6,bottom-range-2,33,16);At(bottomTick,plot,6,bottom-2,33,16)
        At(startTick,plot,x0,bottom+9,70,18);endTick:SetText(Time(record.elapsed));endTick:SetJustifyH("RIGHT");At(endTick,plot,w-100,bottom+9,78,18)
        if polished then
            if not chart.well then
                chart.well=plot:CreateTexture(nil,"BACKGROUND",nil,6);chart.well:SetColorTexture(.025,.025,.023,.88)
                chart.legend=Label(plot,"",11,C.text)
            end
            At(chart.well,plot,x0,bottom-range-4,xw,range+8);chart.well:Show()
            chart.legend:SetText("|cff84d45dHealth|r   |cffb18aeaResource|r")
            At(chart.legend,plot,x0,59,xw,17);chart.legend:Show()
            for i=1,3 do
                local line=chart.grid[i]
                if not line then line=plot:CreateTexture(nil,"BORDER",nil,0);line:SetColorTexture(.65,.52,.33,.15);chart.grid[i]=line end
                local yy=bottom-range*i/4
                At(line,plot,x0,yy,xw,1);line:Show()
                local tick=chart.ticks[i]
                if not tick then tick=Label(plot,tostring(i*25).."%",10,C.muted);chart.ticks[i]=tick end
                At(tick,plot,6,yy-5,33,14);tick:Show()
            end
        end
        local used,segments=0,0;local resourceType,previous
        local function Segment(a,b,color)
            if not polished or not plot.CreateLine or segments>=1200 then return end
            local line=chart.lines[segments+1]
            if not line then
                local ok,new=pcall(plot.CreateLine,plot,nil,"ARTWORK",nil,1)
                if not ok or not new then return end
                line=new;chart.lines[segments+1]=line
            end
            local ok=pcall(function()
                line:SetThickness(1.6);line:SetColorTexture(color[1],color[2],color[3],.90)
                line:SetStartPoint("TOPLEFT",plot,a.x,-a.y)
                line:SetEndPoint("TOPLEFT",plot,b.x,-b.y)
            end)
            if ok then segments=segments+1;line:Show() else line:Hide() end
        end
        for _,p in ipairs(analysis.samples) do
            local x=x0+xw*p.ms/math.max(1,record.elapsed)
            local hc=polished and {.51,.83,.33} or {.35,.8,.42}
            local pc=polished and {.70,.54,.91} or {.35,.66,.95}
            local function Point(value,c,alpha)
                used=used+1;local d=Dot(used);local yy=bottom-value*range/100
                d:SetColorTexture(c[1],c[2],c[3],alpha or 1)
                local size=polished and 2 or 3
                At(d,plot,x-size/2,yy-size/2,size,size);d:Show();return {x=x,y=yy}
            end
            local hp,power
            if p.health~=nil then hp=Point(p.health,hc) end
            if p.power~=nil then
                resourceType=resourceType or p.powerType
                power=Point(p.power,pc,p.powerType==resourceType and 1 or .6)
            end
            if previous and p.ms-previous.ms<=1500 then
                if hp and previous.hp then Segment(previous.hp,hp,hc) end
                if power and previous.power and previous.kind==p.powerType then Segment(previous.power,power,pc) end
            end
            previous={ms=p.ms,hp=hp,power=power,kind=p.powerType}
        end
        for i=used+1,#dots do dots[i]:Hide() end
        return y+h+9
    end
    -- One private-test pair, read only. No live opponent data or network reads from render.
    local dualPlot=Panel(page)
    local dualTitle=Label(dualPlot,"Dual Perspective",17,C.pale)
    local dualHint=Label(dualPlot,"",11,C.muted,true)
    local dualDetail=Label(dualPlot,"Select a spell marker to inspect an observation.",13,C.text,true)
    local dualLanes,dualTicks,dualMarkers={},{},{}
    for i,name in ipairs({"You","Opponent (shared)"}) do
        local color=i==1 and {.4,.65,.95,1} or {.92,.43,.32,1}
        local line=dualPlot:CreateTexture(nil,"ARTWORK");line:SetColorTexture(color[1],color[2],color[3],.65)
        dualLanes[i]={line=line,label=Label(dualPlot,name,12,color,true)}
    end
    for i=1,5 do dualTicks[i]=Label(dualPlot,"",10,C.muted);dualTicks[i]:SetJustifyH("CENTER") end
    local refreshDual=Button(page,"Refresh",function()relayout()end)
    local shareDual=Button(page,"Share my recording",function()
        if ns.DualReview then ns.DualReview.Share(revision) end;relayout()
    end)
    local function ReadValue(fn,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if not ok then return nil end
        if type(issecretvalue)=="function" then local good,secret=pcall(issecretvalue,v);if not good or secret then return nil end end
        if type(canaccessvalue)=="function" then local good,allowed=pcall(canaccessvalue,v);if not good or not allowed then return nil end end
        return v
    end
    local function Spell(row)
        local name,icon=row.name,row.icon
        if not name or not icon then
            local info=ReadValue(C_Spell and C_Spell.GetSpellInfo,row.id)
            if type(info)=="table" then
                local n=ReadValue(function()return info.name end)
                local i=ReadValue(function()return info.iconID end)
                if type(n)=="string" then name=n:gsub("[%c|]"," "):sub(1,80) end
                if type(i)=="number" and i>0 then icon=i end
            end
        end
        return name or "Spell "..row.id,icon or "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    local function Signed(ms)return string.format("%+.2fs",ms/1000)end
    local function DualMarker(i)
        if dualMarkers[i] then return dualMarkers[i] end
        local b=CreateFrame("Button",nil,dualPlot);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,C.nav,{corner=5,edge=C.goldDim,shine=.12,shade=.10})
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2);b.icon:SetSize(24,24);ns.Chrome.Sharp(b.icon)
        b.count=Label(b,"",10,C.pale);b.count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,0)
        b.edge=b:CreateTexture(nil,"OVERLAY");b.edge:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT");b.edge:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT");b.edge:SetHeight(2)
        b:SetScript("OnClick",function(self)
            if not self.items or not ns.DualReview.GetPair(revision) then return end
            local v=self.items[self.next or 1];self.next=(self.next or 1)%#self.items+1
            local name,icon=Spell(v.row);b.icon:SetTexture(icon)
            local k=ns.AbilityKnowledge.Get(record.client,v.row.id)
            local detail=(v.side==1 and "You - LOCAL" or "Opponent - PEER REPORTED").." | "..Signed(v.relative).." | "..name.." | "..v.row.event:gsub("_"," ").." | "..A.roles[A.Role(record.client,v.row)]
            if k then detail=detail.."\n"..k.purpose end
            if v.side==2 then detail=detail.."\n"..A.Counterplay(record,v.row,analysis)
            elseif k then detail=detail.."\n"..k.focus end
            dualDetail:SetText(detail..(#self.items>1 and "\nClick again for nearby events." or ""))
        end)
        dualMarkers[i]=b;return b
    end
    local function PaintDual(pair,y,w)
        local height=344
        At(dualPlot,page,0,y,w,height);dualPlot:Show()
        At(dualTitle,dualPlot,12,8,w-24,24)
        dualHint:SetText("Approximate countdown alignment. Server/countdown checks allow timing uncertainty; no causal or effectiveness claims. Peer omissions: "..pair.restricted.." restricted / "..pair.omitted.." capacity.")
        At(dualHint,dualPlot,12,34,w-24,43)
        local earliest=-math.max(pair.localCountdown,pair.peerCountdown)*1000
        local latest=math.max(pair.localElapsed-pair.localCountdown*1000,pair.peerElapsed-pair.peerCountdown*1000)
        local span=math.max(1,latest-earliest);local x0=116;local tw=math.max(1,w-x0-26)
        for i,t in ipairs(dualTicks) do
            local p=(i-1)/4;t:SetText(Signed(earliest+span*p));At(t,dualPlot,x0+p*tw-27,80,54,18)
        end
        local used=0
        for side,source in ipairs({record.rows,pair.rows}) do
            local yy=104+(side-1)*38;local lane=dualLanes[side]
            At(lane.label,dualPlot,10,yy,92,32);At(lane.line,dualPlot,x0,yy+15,tw,1)
            local countdown=side==1 and pair.localCountdown or pair.peerCountdown
            local items={}
            for _,r in ipairs(source) do
                local relative=r.ms-countdown*1000
                items[#items+1]={ms=relative-earliest,relative=relative,row=r,side=side}
            end
            local bins,n,_,_,positions=ns.CombatReviewUI.Bins(items,span,1,0,tw)
            for i=1,n do
                used=used+1;local b=DualMarker(used);local group=bins[i];b.items=group;b.next=1
                local _,icon=Spell(group[1].row);b.icon:SetTexture(icon);b.count:SetText(#group>1 and "+"..(#group-1) or "")
                local col=A.colors[A.Role(record.client,group[1].row)];b.edge:SetColorTexture(col[1],col[2],col[3],1)
                At(b,dualPlot,x0+positions[i]-14,yy,28,30);b:Show()
            end
        end
        for i=used+1,#dualMarkers do dualMarkers[i].items=nil;dualMarkers[i]:Hide() end
        dualDetail:SetText("Select a spell marker to inspect either player's observation. Click clustered markers again to cycle.")
        At(dualDetail,dualPlot,12,182,w-24,152)
        return y+height+9
    end
    -- Reusable visual rows: one icon, a readable label, a bar or concise timing.
    local visualRows,sequenceRows={},{}
    local function VisualRow(i)
        if visualRows[i] then return visualRows[i] end
        local p=Panel(page)
        p.icon=p:CreateTexture(nil,"ARTWORK");ns.Chrome.Sharp(p.icon)
        p.name=Label(p,"",14,C.pale);p.meta=Label(p,"",12,C.muted)
        p.value=Label(p,"",14,C.pale);p.value:SetJustifyH("RIGHT")
        p.track=p:CreateTexture(nil,"BACKGROUND");p.track:SetColorTexture(.19,.16,.12,1)
        p.fill=p:CreateTexture(nil,"ARTWORK")
        visualRows[i]=p;return p
    end
    local function PaintRow(i,row,meta,value,ratio,y,w)
        local p=VisualRow(i);local name,icon=Spell(row)
        p.icon:SetTexture(icon);p.name:SetText(name);p.meta:SetText(meta);p.value:SetText(value)
        At(p,page,0,y,w,54);At(p.icon,p,10,9,36,36)
        At(p.name,p,56,5,w-166,20);S.ConstrainText(p.name,w-166,20,10)
        At(p.meta,p,56,26,w-166,18);S.ConstrainText(p.meta,w-166,18,9)
        At(p.value,p,w-106,10,94,30);S.ConstrainText(p.value,94,30,10)
        local color=A.colors[A.Role(record.client,row)]
        p.fill:SetColorTexture(color[1],color[2],color[3],1)
        At(p.track,p,56,47,w-70,3);At(p.fill,p,56,47,math.max(1,(w-70)*(ratio or 0)),3)
        p.track:SetShown(ratio~=nil);p.fill:SetShown(ratio~=nil and ratio>0);p:Show();return y+59
    end
    local function SequenceRow(i,chain,y,w)
        local p=sequenceRows[i]
        if not p then
            p=Panel(page);p.label=Label(p,"",13,C.pale);p.icons={}
            for n=1,7 do
                local b=CreateFrame("Frame",nil,p);b:EnableMouse(true)
                b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints(b);ns.Chrome.Sharp(b.icon)
                ns.Tooltips.Bind(b,function(owner)
                    if owner.row then local name=Spell(owner.row);return {title=name,detail=Time(owner.row.ms).." | Observed activation"} end
                end)
                p.icons[n]=b
            end
            p.tail=Label(p,"",11,C.muted);sequenceRows[i]=p
        end
        p.label:SetText(Time(chain[1].ms).."  -  "..#chain.." observed offensive activations")
        At(p,page,0,y,w,77);At(p.label,p,12,7,w-24,20)
        local size=math.min(34,math.max(20,(w-90)/7-7))
        for n,b in ipairs(p.icons) do
            b.row=chain[n];b:SetShown(b.row~=nil)
            if b.row then local _,icon=Spell(b.row);b.icon:SetTexture(icon);At(b,p,12+(n-1)*(size+7),33,size,size) end
        end
        p.tail:SetText(#chain>7 and ("+"..(#chain-7)) or "")
        At(p.tail,p,12+7*(size+7),37,40,22);p:Show();return y+82
    end
    local roleTitle=Label(page,"Observed ability roles",16,C.pale)
    local momentTitle=Label(page,"Key moments • click to inspect",16,C.pale)
    local momentButtons={}
    local comparePrevious=Button(page,"Previous duel",function()comparisonIndex=math.max(1,comparisonIndex-1);relayout()end)
    local compareNext=Button(page,"Next duel",function()comparisonIndex=math.min(#comparisonIDs,comparisonIndex+1);relayout()end)
    local function RefreshComparisons()
        comparisonIDs={};comparisonIndex=1
        if not record then return end
        local seen,matched,other={}, {},{}
        local class=record.evidence and record.evidence.opponentClass
        for _,saved in ipairs({false,true}) do
            for _,id in ipairs(ns.Settings.GetAcademyReviewIDs(saved)) do
                if not seen[id] and id~=revision then
                    seen[id]=true
                    local s=ns.Settings.GetAcademyReviewSummary(id)
                    if s and s.client==record.client then
                        local dest=class and s.opponentClass==class and matched or other
                        if #dest<100 then dest[#dest+1]=id end
                    end
                end
            end
        end
        table.sort(matched,function(a,b)return a>b end);table.sort(other,function(a,b)return a>b end)
        for _,id in ipairs(matched) do comparisonIDs[#comparisonIDs+1]=id end
        for _,id in ipairs(other) do comparisonIDs[#comparisonIDs+1]=id end
    end
    local function TimelineExtras(y,w,parent)
        momentTitle:SetParent(parent);At(momentTitle,parent,4,y,w-8,24);momentTitle:SetShown(#analysis.moments>0)
        if #analysis.moments>0 then
            y=y+25
            local cols=w>=760 and 3 or 2;local cw=(w-(cols-1)*6)/cols
            local shown=math.min(9,#analysis.moments)
            for i=1,shown do
                local m=analysis.moments[i]
                local b=momentButtons[i]
                if not b then
                    b=Button(parent,"",function(self)if self.moment and raw then raw.Jump(self.moment.row) end end)
                    momentButtons[i]=b
                end
                b:SetParent(parent);b.moment=m
                b.label:SetText(Time(m.row.ms).." | "..m.label)
                At(b,parent,((i-1)%cols)*(cw+6),y+math.floor((i-1)/cols)*30,cw,27);b:Show()
            end
            for i=shown+1,#momentButtons do momentButtons[i].moment=nil;momentButtons[i]:Hide() end
            y=y+math.ceil(shown/cols)*30+8
        end
        roleTitle:SetParent(parent);At(roleTitle,parent,4,y,w-8,24);roleTitle:Show();y=y+26
        local columns=w>=760 and 3 or 2;local cw=(w-(columns-1)*12)/columns
        local max=math.max(1,analysis.success)
        for j,name in ipairs(A.roles) do
            local b=Bar(j);b:SetParent(parent);b.label:SetText(name);b.value:SetText(tostring(analysis.counts[j]));b.value:SetJustifyH("RIGHT")
            local x=(j-1)%columns*(cw+12);local yy=y+math.floor((j-1)/columns)*28
            At(b,parent,x,yy,cw,24);At(b.label,b,4,0,66,21);At(b.track,b,73,7,math.max(1,cw-106),8)
            local col=A.colors[j];b.fill:SetColorTexture(col[1],col[2],col[3],1)
            At(b.fill,b,73,7,math.max(1,(cw-106)*analysis.counts[j]/max),8);b.fill:SetShown(analysis.counts[j]>0)
            At(b.value,b,cw-28,0,25,21);b:Show()
        end
        return Graph(y+math.ceil(#A.roles/columns)*28+6,w,parent)+8
    end
    local breakdown={rows={},uses={}}
    local function HidePage()
        if breakdown.root then breakdown.root:Hide() end
        for _,p in ipairs(cards) do p:Hide() end
        for _,p in ipairs(bars) do p:Hide() end
        for _,p in ipairs(visualRows) do p:Hide() end
        for _,p in ipairs(sequenceRows) do p:Hide() end
        plot:Hide();HideChart();roleTitle:Hide();momentTitle:Hide();comparePrevious:Hide();compareNext:Hide()
        for _,b in ipairs(momentButtons) do b.moment=nil;b:Hide() end
        dualPlot:Hide();refreshDual:Hide();shareDual:Hide()
        for _,b in ipairs(dualMarkers) do b.items=nil;b:Hide() end
    end
    ReloadIDs=function()
        ids=ns.Settings.GetAcademyReviewIDs(savedMode)
        library.items={};for _,id in ipairs(ids) do library.items[#library.items+1]={id=id} end
    end
    SelectID=function(id)
        -- Flush a note against its original stable ID before changing records.
        if raw and id~=revision then raw.SetRecord(nil);library.DetailOffset(0) end
        local value,rev,text=ns.Settings.GetAcademyReviewByID(id)
        record,revision,note=value,rev,text or ""
        analysis=record and A.Analyze(record) or nil
        story=record and A.Story(record,analysis) or nil;priorContext=nil
        if tab==3 then RefreshComparisons() end
    end
    ChangeCollection=function(mode)
        if raw then raw.SetRecord(nil) end
        savedMode=mode;library.reset=true;confirmDelete=nil;ReloadIDs();SelectID(ids[1]);relayout()
    end
    local width,available,outerWidth=0,0,0
    local function JumpMoment(moment)
        if not moment then return end
        Switch(1)
        if not raw then return end
        if moment.row then raw.Jump(moment.row) else raw.JumpTime(moment.ms) end
    end
    local function ContextText(sample,ms)
        if not sample then return "Context unavailable" end
        local bits={}
        if sample.health~=nil then bits[#bits+1]=string.format("%.0f%% health",sample.health) end
        if sample.power~=nil then bits[#bits+1]=string.format("%.0f%% resource",sample.power) end
        if #bits==0 then return "Context unavailable" end
        return table.concat(bits," • ")..(sample.ms~=ms and (" @ "..Time(sample.ms)) or "")
    end
    local function BreakdownArt(parent,file,aw,ah,x,y,w,h,layer,level)
        local tex=parent:CreateTexture(nil,layer or "ARTWORK",nil,level or 1)
        tex:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"..file)
        tex:SetTexCoord((x+.5)/aw,(x+w-.5)/aw,(y+.5)/ah,(y+h-.5)/ah)
        ns.Chrome.Sharp(tex);return tex
    end
    local function Medal(parent,icon)
        local rim=BreakdownArt(parent,"AchievementCommonFrame.png",256,256,0,0,256,256,"ARTWORK",1)
        rim:SetTexCoord(0,1,0,1)
        local maskOK=false
        if parent.CreateMaskTexture and rim.AddMaskTexture then
            local ok,mask=pcall(function()
                local m=parent:CreateMaskTexture()
                m:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\AchievementBadgeMask.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(rim);rim:AddMaskTexture(m);return m
            end)
            if ok and mask then maskOK=true;rim.mask=mask end
        end
        rim:SetShown(maskOK)
        -- The icon has its own circular silhouette, independent of the
        -- ornamental frame. Never apply the shield-shaped rim mask to it.
        if parent.CreateMaskTexture and icon.AddMaskTexture then
            local ok,mask=pcall(function()
                local m=parent:CreateMaskTexture()
                m:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPortraitMask.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(icon);icon:AddMaskTexture(m);return m
            end)
            if ok and mask then icon.portraitMask=mask end
        end
        return rim
    end
    local function BreakdownPanel(parent,title,glyph,quiet)
        local panel=CreateFrame("Frame",nil,parent)
        if quiet then
            S.Plate(panel,"browseCard",{corner=11,layer="BACKGROUND",sublevel=0})
        else
            -- A separate continuous face and the transparent house rim.
            -- Do not scale the opaque notification artwork across a card.
            S.Skin(panel,{.047,.037,.026,1},{corner=12,edge=C.goldDim,shine=.08,shade=.10,rim=0})
            local rim=S.Plate(panel,"shellCopper",{corner=13,center=false,layer="BORDER",sublevel=4})
            rim:SetAlpha(.78)
        end
        panel.heading=CreateFrame("Frame",nil,panel)
        panel.rule=panel.heading:CreateTexture(nil,"ARTWORK");panel.rule:SetColorTexture(.68,.46,.22,.52)
        panel.rule:SetPoint("BOTTOMLEFT",panel.heading,"BOTTOMLEFT",8,0);panel.rule:SetPoint("BOTTOMRIGHT",panel.heading,"BOTTOMRIGHT",-8,0);panel.rule:SetHeight(1)
        panel.glyph=S.StudioGlyph(panel.heading,glyph or 0,22)
        panel.title=Label(panel.heading,title,16,C.pale)
        return panel
    end
    local function PanelAt(panel,parent,x,y,w,h)
        At(panel,parent,x,y,w,h);At(panel.heading,panel,5,4,w-10,32)
        At(panel.glyph,panel.heading,8,5,22,22);At(panel.title,panel.heading,36,6,w-54,22)
        S.ConstrainText(panel.title,w-54,22,10)
    end
    local function BuildBreakdown()
        if breakdown.root then return end
        local b=breakdown
        b.root=CreateFrame("Frame",nil,page)
        b.hero=CreateFrame("Frame",nil,b.root)
        -- Fill the entire hero with one rounded continuous surface. A cropped
        -- rectangle behind the notification border made an abrupt brown band.
        S.Skin(b.hero,{.075,.046,.026,1},{corner=15,edge=C.goldDim,light={.23,.14,.065,1},dark=C.window,shine=.13,shade=.22,rim=0})
        S.Plate(b.hero,"shellCopper",{corner=15,center=false,layer="BORDER",sublevel=5})
        b.glow=BreakdownArt(b.hero,"NotificationArt.png",1024,512,820,8,192,88,"ARTWORK",0)
        if b.glow.SetDesaturated then b.glow:SetDesaturated(true) end
        b.glow:SetBlendMode("ADD")
        b.laurelLeft=BreakdownArt(b.hero,"TournamentBrowseArt.png",512,256,311,32,31,37,"ARTWORK",2)
        b.laurelRight=BreakdownArt(b.hero,"TournamentBrowseArt.png",512,256,311,32,31,37,"ARTWORK",2)
        b.laurelRight:SetTexCoord(341.5/512,311.5/512,32.5/256,68.5/256)
        b.result=Label(b.hero,"",31,C.pale);b.result:SetJustifyH("CENTER");b.result:SetShadowColor(0,0,0,1);b.result:SetShadowOffset(1,-2)
        b.summary=Label(b.hero,"",12,C.text);b.summary:SetJustifyH("CENTER")
        b.mine=b.hero:CreateTexture(nil,"ARTWORK",nil,2)
        b.other=b.hero:CreateTexture(nil,"ARTWORK",nil,2)
        b.mineRim=Medal(b.hero,b.mine);b.otherRim=Medal(b.hero,b.other)
        b.mineSub=Label(b.hero,"Your character",11,C.muted);b.otherSub=Label(b.hero,"Opponent",11,C.muted);b.otherSub:SetJustifyH("RIGHT")
        b.mineName=Label(b.hero,"",14,C.pale);b.otherName=Label(b.hero,"",14,C.pale);b.otherName:SetJustifyH("RIGHT")
        b.story=BreakdownPanel(b.root,"The Story of Your Duel",3)
        b.spine=b.story:CreateTexture(nil,"ARTWORK",nil,0);b.spine:SetColorTexture(.72,.49,.21,.6)
        b.storyHint=Label(b.story,"Observed moments • click to inspect the timeline",11,C.muted,true)
        b.usage=BreakdownPanel(b.root,"Ability Usage",0,true)
        b.usageHint=Label(b.usage,"",11,C.muted,true)
        b.takeaways=BreakdownPanel(b.root,"Review Highlights",4)
        b.takeText=Label(b.takeaways,"",13,C.text,true)
        b.practice=BreakdownPanel(b.root,"Personal Practice Goal",3,true)
        b.noteText=Label(b.practice,"",13,C.text,true)
        b.edit=Button(b.practice,"Edit note",function()
            if preview or not revision then return end
            Switch(1)
            if raw then
                local ok,y=raw.FocusNote()
                if ok then library.DetailOffset(y);library.detailBar:Refresh() end
            end
        end)
        b.compare=BreakdownPanel(b.root,"Performance Context",4,true)
        b.compareText=Label(b.compare,"",13,C.text,true)
        b.compareOpen=Button(b.compare,"Compare recordings",function()if not preview then Switch(3) end end)
        b.timeline=Button(b.root,"Open Timeline",function()Switch(1)end)
    end
    local function StoryRow(i)
        local b=breakdown
        if b.rows[i] then return b.rows[i] end
        local row=CreateFrame("Button",nil,b.story);row:RegisterForClicks("LeftButtonUp")
        row.wash=row:CreateTexture(nil,"BACKGROUND",nil,2);row.wash:SetAllPoints(row)
        row.wash:SetColorTexture(.63,.39,.15,.13);row.wash:Hide()
        -- Crop the jewel itself, not the long winged ornament. Desaturate
        -- its red center and tint warm gold; keep the original proportions.
        row.edge=BreakdownArt(row,"DuelHUDPremiumParts.png",1024,512,532,2,59,57,"ARTWORK",2)
        if row.edge.SetDesaturated then row.edge:SetDesaturated(true) end
        row.icon=row:CreateTexture(nil,"ARTWORK",nil,2)
        row.iconRim=CreateFrame("Frame",nil,row)
        S.Plate(row.iconRim,"shellCopper",{corner=8,center=false,layer="BORDER"})
        row.divider=row:CreateTexture(nil,"ARTWORK");row.divider:SetColorTexture(.65,.49,.27,.25)
        row.title=Label(row,"",14,C.pale);row.body=Label(row,"",12,C.text,true)
        row.context=Label(row,"",11,C.muted);row.time=Label(row,"",11,C.pale);row.time:SetJustifyH("RIGHT")
        row.arrow=Label(row,">",17,C.gold);row.arrow:SetJustifyH("CENTER")
        row:SetScript("OnClick",function(self)JumpMoment(self.moment)end)
        row:HookScript("OnEnter",function(self)self.wash:Show()end)
        row:HookScript("OnLeave",function(self)self.wash:Hide()end)
        row:HookScript("OnHide",function(self)self.wash:Hide()end)
        b.rows[i]=row;return row
    end
    local function UsageRow(i)
        local b=breakdown
        if b.uses[i] then return b.uses[i] end
        local row=CreateFrame("Button",nil,b.usage);row:RegisterForClicks("LeftButtonUp")
        row.icon=row:CreateTexture(nil,"ARTWORK");row.name=Label(row,"",12,C.pale)
        row.meta=Label(row,"",10,C.muted);row.value=Label(row,"",15,C.pale);row.value:SetJustifyH("RIGHT")
        row.rule=row:CreateTexture(nil,"ARTWORK");row.rule:SetColorTexture(.65,.49,.27,.20)
        row:SetScript("OnClick",function(self)JumpMoment(self.moment)end)
        b.uses[i]=row;return row
    end
    local function Prior()
        if priorContext~=nil then return priorContext or nil end
        priorContext=false
        if preview or record.scope~="LOCAL" or not revision or not record.evidence or not record.evidence.opponentClass then return end
        local candidate
        for _,saved in ipairs({false,true}) do
            for _,id in ipairs(ns.Settings.GetAcademyReviewIDs(saved)) do
                if id<revision and (not candidate or id>candidate) then
                    local s=ns.Settings.GetAcademyReviewSummary(id)
                    if s and s.scope=="LOCAL" and s.client==record.client and s.opponentClass==record.evidence.opponentClass
                        and s.class==record.evidence.class then candidate=id end
                end
            end
        end
        if candidate then
            local previous=ns.Settings.GetAcademyReviewByID(candidate)
            if previous and previous.scope=="LOCAL" and previous.evidence and previous.evidence.spec==record.evidence.spec
                and previous.evidence.build==record.evidence.build then
                local row,hp=A.FirstDefense(previous)
                if row and hp~=nil then priorContext={id=candidate,health=hp} end
            end
        end
        return priorContext or nil
    end
    local function DrawBreakdown(w)
        BuildBreakdown()
        local b=breakdown;local root=b.root;root:Show()
        At(root,page,0,0,w,1)
        local e=record.evidence or {}
        local color=record.outcome=="won" and {.48,.88,.29,1} or record.outcome=="lost" and {1,.38,.28,1} or C.pale
        At(b.hero,root,0,0,w,103)
        At(b.glow,b.hero,w*.29,6,w*.42,79);b.glow:SetVertexColor(color[1],color[2],color[3],.18)
        local function ClassIcon(tex,class)
            tex:SetTexture(classes[class] and ("Interface\\Icons\\ClassIcon_"..class) or "Interface\\Icons\\INV_Misc_QuestionMark")
            if type(SetPortraitToTexture)~="function" or not pcall(SetPortraitToTexture,tex,classes[class] and ("Interface\\Icons\\ClassIcon_"..class) or "Interface\\Icons\\INV_Misc_QuestionMark") then tex:SetTexCoord(.07,.93,.07,.93) end
        end
        ClassIcon(b.mine,e.class);ClassIcon(b.other,e.opponentClass)
        local margin=math.min(35,w*.035);local med=w<560 and 62 or 82;local inset=med*.20
        At(b.mineRim,b.hero,margin,10,med,med);At(b.otherRim,b.hero,w-margin-med,10,med,med)
        At(b.mine,b.hero,margin+inset,10+inset,med*.60,med*.60)
        At(b.other,b.hero,w-margin-med+inset,10+inset,med*.60,med*.60)
        local side=math.max(1,w*.31-margin-med-12)
        At(b.mineName,b.hero,margin+med+7,27,side,24);b.mineName:SetText(classes[e.class] or "You")
        At(b.otherName,b.hero,w-margin-med-7-side,27,side,24);b.otherName:SetText(classes[e.opponentClass] or "Opponent")
        At(b.mineSub,b.hero,margin+med+7,52,side,19);At(b.otherSub,b.hero,w-margin-med-7-side,52,side,19)
        S.ConstrainText(b.mineName,side,24,9);S.ConstrainText(b.otherName,side,24,9)
        S.ConstrainText(b.mineSub,side,19,8);S.ConstrainText(b.otherSub,side,19,8)
        local leaf=math.min(39,w*.045)
        At(b.laurelLeft,b.hero,w*.33-leaf,25,leaf,49);At(b.laurelRight,b.hero,w*.67,25,leaf,49)
        At(b.result,b.hero,w*.33,17,w*.34,40);b.result:SetText((outcomes[record.outcome] or "Unknown result"):upper());b.result:SetTextColor(unpack(color))
        S.ConstrainText(b.result,w*.34,40,12)
        At(b.summary,b.hero,w*.28,63,w*.44,25);b.summary:SetText(Time(record.elapsed).." recorded • "..analysis.success.." activations")
        S.ConstrainText(b.summary,w*.44,30,9)
        local gap=10
        local cols=w>=1000 and 3 or w>=650 and 2 or 1
        local sw=cols==3 and math.floor(w*.40) or cols==2 and math.floor((w-gap)*.53) or w
        local rw=cols>1 and w-sw-gap or w
        local mw=cols==3 and math.floor((rw-gap)*.56) or rw
        local uw=cols==3 and rw-mw-gap or rw
        local sy=113
        b.storyHint:SetText(analysis.health+analysis.power==0 and "Context was not recorded for this duel." or "Click a moment to inspect the timeline.")
        At(b.storyHint,b.story,12,40,sw-24,27)
        local yy=65
        for i,moment in ipairs(story.moments) do
            local row=StoryRow(i);row.moment=moment;row:Show()
            local context=ContextText(moment.context,moment.ms)
            local hasContext=context~="Context unavailable"
            local rh=hasContext and 73 or 61;local txt=moment.body
            row.title:SetText(moment.title);row.body:SetText(txt);row.context:SetText(hasContext and context or "");row.context:SetShown(hasContext)
            row.time:SetText(Time(moment.ms))
            local c=moment.kind=="defense" and A.colors[2] or moment.kind=="control" and A.colors[3] or moment.kind=="healing" and A.colors[4] or moment.kind=="offense" and A.colors[1] or C.gold
            row.edge:SetVertexColor(1,.78,.34,1);row.title:SetTextColor(unpack(c))
            local _,icon;if moment.row then _,icon=Spell(moment.row) end
            row.icon:SetTexture(icon or (moment.kind=="result" and "Interface\\Icons\\Achievement_Arena_2v2_7" or "Interface\\Icons\\INV_Misc_PocketWatch_01"))
            At(row,b.story,8,yy,sw-16,rh)
            At(row.edge,row,6,14,12,12)
            At(row.icon,row,27,8,36,36);At(row.iconRim,row,24,5,42,42)
            At(row.title,row,71,5,sw-157,20);S.ConstrainText(row.title,sw-157,20,10)
            At(row.time,row,sw-81,6,49,18);At(row.arrow,row,sw-32,30,12,20)
            At(row.body,row,71,26,sw-108,hasContext and 27 or 31)
            At(row.context,row,71,54,sw-96,17);S.ConstrainText(row.context,sw-96,17,9)
            At(row.divider,row,26,rh-1,sw-54,1)
            yy=yy+rh+2
        end
        for i=#story.moments+1,#b.rows do b.rows[i].moment=nil;b.rows[i]:Hide() end
        PanelAt(b.story,root,0,sy,sw,yy+4)
        local last=b.rows[#story.moments]
        local spineEnd=65
        if last then local _,_,_,_,offset=last:GetPoint(1);spineEnd=-(offset or 0)+20 end
        At(b.spine,b.story,19.5,85,1,math.max(1,spineEnd-85));b.spine:SetShown(#story.moments>1)
        local midX=cols>1 and sw+gap or 0
        local midY=cols>1 and sy or sy+yy+14
        local nextY=Graph(midY,mw,root,midX)
        local highlights={}
        if story.firstDefense then
            highlights[#highlights+1]="First defensive: "..Time(story.firstDefense.ms).." • "..ContextText(story.defenseSample,story.firstDefense.ms)
        else highlights[#highlights+1]="No researched defensive activation observed." end
        if story.low then highlights[#highlights+1]=string.format("Lowest recorded health: %.0f%% at %s.",story.low.health,Time(story.low.ms)) end
        if analysis.interrupts>0 then highlights[#highlights+1]=analysis.interrupts.." interrupted cast events; cause unknown." end
        highlights[#highlights+1]="Observed events, not a grade of your play."
        b.takeText:SetText(Lines(highlights));local th=TextHeight(b.takeText,mw-24)
        PanelAt(b.takeaways,root,midX,nextY,mw,th+51);At(b.takeText,b.takeaways,12,41,mw-24,th)
        local midEnd=nextY+th+61
        local ux=cols==3 and sw+gap+mw+gap or midX
        local uy=cols==3 and sy or midEnd
        b.usageHint:SetText("Observed activations")
        At(b.usageHint,b.usage,12,40,uw-24,23)
        local used=math.min(12,#analysis.uses);local by=64
        for i=1,used do
            local use=analysis.uses[i];local row=UsageRow(i);local _,icon=Spell(use)
            row.icon:SetTexture(icon);row.name:SetText(use.name);row.meta:SetText(A.roles[use.role].." • "..Time(use.times[1]))
            row.value:SetText(tostring(#use.times));row.moment=nil
            for _,event in ipairs(analysis.activations) do if event.row.id==use.id then row.moment={row=event.row,ms=event.row.ms};break end end
            At(row,b.usage,9,by,uw-18,35);At(row.icon,row,1,3,28,28);At(row.name,row,35,1,uw-91,17)
            At(row.meta,row,35,18,uw-91,15);At(row.value,row,uw-55,8,31,20)
            At(row.rule,row,1,34,uw-20,1)
            S.ConstrainText(row.name,uw-91,17,9);S.ConstrainText(row.meta,uw-91,15,8);row:Show();by=by+37
        end
        for i=used+1,#b.uses do b.uses[i].moment=nil;b.uses[i]:Hide() end
        if used==0 then b.usageHint:SetText("No readable activations recorded.") end
        if #analysis.uses>used then b.usageHint:SetText("Top 12 observed abilities • see Timeline for the rest.") end
        PanelAt(b.usage,root,ux,uy,uw,by+4)
        local py=uy+by+14
        if not preview and revision then local _,_,savedNote=ns.Settings.GetAcademyReviewByID(revision);note=savedNote or note end
        b.noteText:SetText(note~="" and note or "Add one thing you want to practice next. Notes preserve your recording.")
        local nh=TextHeight(b.noteText,uw-24)
        PanelAt(b.practice,root,ux,py,uw,nh+83);At(b.noteText,b.practice,12,41,uw-24,nh)
        At(b.edit,b.practice,12,nh+48,math.min(120,uw-24),25);b.edit:SetEnabled(not preview)
        local cy=py+nh+93
        local prior=Prior()
        if prior and story.defenseHealth~=nil then
            b.compareText:SetText(string.format("Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing.",prior.id,prior.health,story.defenseHealth))
        else b.compareText:SetText("Comparable earlier recording and readable defensive context required. No performance judgment is inferred.") end
        local ch=TextHeight(b.compareText,uw-24)
        PanelAt(b.compare,root,ux,cy,uw,ch+83);At(b.compareText,b.compare,12,41,uw-24,ch)
        At(b.compareOpen,b.compare,12,ch+48,math.min(165,uw-24),25);b.compareOpen:SetEnabled(not preview)
        local bottom=math.max(sy+yy+4,midEnd,cy+ch+83)+gap
        At(b.timeline,root,0,bottom,w,29)
        root:SetHeight(bottom+36)
        return bottom+36
    end
    function V.Layout(w,h)
        width=math.max(1,w);outerWidth=width;available=h or 0
        local outer=width
        local totalH=math.max(440,available)
        local bw=(outer-(#tabs-1)*6)/#tabs
        At(nav,f,0,0,outer,32)
        for i,b in ipairs(tabButtons) do
            At(b,nav,(i-1)*(bw+6),0,bw,30);b:SetAlpha(i==tab and 1 or .68);b:SetEnabled(not preview or i<=2)
            b.label:SetTextColor(unpack(i==tab and C.pale or C.muted))
        end
        local show=not preview and tab~=4 and not library.collapsed
        local split=show and outer>=940
        local lw=split and math.min(340,math.max(255,math.floor(outer*.29))) or outer
        local lh=split and totalH-40 or 244
        local x=split and lw+12 or 0
        local y=show and not split and 292 or 40
        if not preview and library.collapsed and tab~=4 then y=72 end
        local detailH=math.max(140,totalH-y)
        local detailW=math.max(1,outer-x-16)
        At(selector,f,0,40,lw,lh);selector:SetShown(show)
        library.toggle.label:SetText(library.collapsed and "Show library" or "Hide library")
        At(library.toggle,show and selector or f,show and lw-112 or 0,show and 40 or 38,106,24)
        library.toggle:SetShown(not preview and tab~=4)
        if show then
            local tw=(lw-26)/2
            At(recent,selector,8,7,tw,28);At(saved,selector,14+tw,7,tw,28)
            recent.label:SetText("Recent Duels");saved.label:SetText("Saved Duels")
            recent:SetAlpha(savedMode and .65 or 1);saved:SetAlpha(savedMode and 1 or .65)
            At(library.title,selector,10,42,math.max(1,lw-126),22);S.ConstrainText(library.title,math.max(1,lw-126),22,10)
            collectionLabel:SetText(#ids..(savedMode and " saved recordings" or " / 5 recent recordings"))
            At(collectionLabel,selector,10,66,lw-20,17)
            At(library.list,selector,7,89,lw-14,math.max(1,lh-142));library.list:Show()
            if library.reset then library.reset=false;library.list.SetOffset(0) end
            library.list.Render(false)
            At(pinStatus,selector,10,lh-49,lw-20,18)
            At(delete,selector,10,lh-29,lw-20,24);delete:SetShown(savedMode and revision~=nil)
            delete.label:SetText(confirmDelete==revision and revision~=nil and "Confirm deletion" or "Delete saved")
        else library.list:Hide() end
        At(viewport,f,x,y,detailW,detailH)
        library.detailBar:ClearAllPoints();library.detailBar:SetPoint("TOPLEFT",viewport,"TOPRIGHT",2,0);library.detailBar:SetPoint("BOTTOMLEFT",viewport,"BOTTOMRIGHT",2,0)
        viewport:Show();f:SetSize(outer,totalH)
        -- Existing detail layout uses its minimum readable width. Split only
        -- when this width is available; narrow layouts keep the library above.
        width=detailW;content:SetWidth(width)
        local contentY=0
        page:SetPoint("TOPLEFT",content,"TOPLEFT",0,0)
        HidePage()
        if not record then
            if raw then raw.frame:Hide() end
            page:Show()
            local tall=PlaceCard(1,savedMode and "No saved duels" or "No recorded duels",savedMode and "Bookmark a recent duel or add a note to keep it." or "Complete an eligible duel. Your personal timeline records automatically.",0,width)
            page:SetSize(width,tall);return library.Finish(width,totalH,tall)
        end
        if tab==1 then
            page:Hide()
            if not raw then raw=ns.CombatReviewUI.New(content);raw.frame:SetPoint("TOPLEFT",content,"TOPLEFT",0,0) end
            raw.SetRecord(record,revision,note);raw.frame:Show()
            local tall=raw.Layout(width,detailH,function(y,w)return TimelineExtras(y,w,raw.frame)end)
            return library.Finish(width,totalH,tall)
        end
        if raw then raw.frame:Hide() end
        page:Show()
        local y,i,rowIndex=0,0,0
        local function Add(title,body)i=i+1;y=PlaceCard(i,title,body,y,width) end
        local function Row(r,meta,value,ratio)
            rowIndex=rowIndex+1;y=PaintRow(rowIndex,r,meta,value,ratio,y,width)
        end
        if tab==2 then
            y=DrawBreakdown(width)
        elseif tab==3 then
            local class=record.evidence and record.evidence.opponentClass
            Add("Compare recorded duels","Current #"..revision.." | "..Description(record).."\nOpponent class: "..(class or "Not observed")..". Same-class records appear first when known. Different duel lengths and evidence coverage affect counts.")
            local id=comparisonIDs[comparisonIndex]
            local prior=id and ns.Settings.GetAcademyReviewByID(id)
            local c=prior and A.Compare(record,prior)
            if not c then Add("No comparable recording","Complete another eligible duel on this client or select a different saved duel.")
            else
                At(comparePrevious,page,0,y,math.min(150,width*.45),29);comparePrevious:SetEnabled(comparisonIndex>1);comparePrevious:Show()
                At(compareNext,page,math.min(156,width*.47),y,math.min(150,width*.45),29);compareNext:SetEnabled(comparisonIndex<#comparisonIDs);compareNext:Show();y=y+36
                local pclass=prior.evidence and prior.evidence.opponentClass
                Add("Comparison "..comparisonIndex.." / "..#comparisonIDs,"Duel #"..id.." | "..Description(prior).."\nOpponent class: "..(pclass or "Not observed").." | "..(c.sameOpponentClass and "Same opponent class" or "Opponent class match not established").."\n"..(c.sameSpec and "Same recorded specialization" or "Specialization match not established").." | "..(c.sameBuild and "Same recorded build" or "Build match not established"))
                local lines={"Current | Comparison | Difference"}
                for n,name in ipairs(A.roles) do
                    lines[#lines+1]=name..": "..c.current.counts[n].." | "..c.previous.counts[n].." | "..string.format("%+d",c.delta[n])
                end
                Add("Observed activations by role",Lines(lines))
                local map={};for _,u in ipairs(c.previous.uses) do map[u.id]=u end
                local count=0
                for _,u in ipairs(c.current.uses) do
                    local v=map[u.id]
                    if v and count<12 then
                        count=count+1
                        Row(u,"First "..Time(u.times[1]).." vs "..Time(v.times[1]),#u.times.." / "..#v.times,nil)
                    end
                end
                if count==0 then Add("No shared exact spells","No matching observed spell IDs in these recordings.") end
                Add("Practice focus","Compare the timing of one common spell and one defensive response. Different counts alone do not measure skill, damage, or missed opportunities.")
            end
        elseif tab==4 then
            Add("Dual Perspective","Complete a normal duel with another addon user, then share your recording after combat. Only spell event IDs, relative times and cast references are exchanged; no notes, health or resources. Exchange expires after 3 minutes or new combat.")
            local pair=ns.DualReview and ns.DualReview.GetPair(revision)
            Add("Exchange status",ns.DualReview and ns.DualReview.Status() or "Dual review unavailable.")
            At(shareDual,page,0,y,math.min(180,width*.6),29);shareDual:SetEnabled(ns.DualReview~=nil and ns.DualReview.CanShare(revision));shareDual:Show()
            At(refreshDual,page,math.min(186,width*.62),y,math.min(100,width*.35),29);refreshDual:Show();y=y+38
            if pair then
                y=PaintDual(pair,y,width)
                local localCount,peerCount={},{}
                for i=1,#A.roles do localCount[i]=0;peerCount[i]=0 end
                for _,v in ipairs(record.rows) do if v.event=="success" then local i=A.Role(record.client,v);localCount[i]=localCount[i]+1 end end
                for _,v in ipairs(pair.rows) do if v.event=="success" then local i=A.Role(record.client,v);peerCount[i]=peerCount[i]+1 end end
                local counts={"Your observed successes | Opponent-shared successes"}
                for i,name in ipairs(A.roles) do counts[#counts+1]=name..": "..localCount[i].." | "..peerCount[i] end
                Add("Ability usage by role",Lines(counts).."\nCounts are observations, not proof of inputs, damage, responses or mistakes.")
            else
                Add("No paired recording","Ask the other player to share their matching recording after the duel. Press Refresh after transfer. Your personal review stays available.")
            end

        end
        page:SetSize(width,y);return library.Finish(width,totalH,y)
    end
    relayout=function()if onLayout then onLayout() elseif width>0 then V.Layout(outerWidth,available) end end
    Switch=function(index)
        if preview and index>2 then return end
        tab=index;confirmDelete=nil;library.DetailOffset(0)
        if index==3 then RefreshComparisons() end
        if index==4 then
            -- Pair belongs to the newest review revision, never an older selection.
            if raw then raw.SetRecord(nil) end
            savedMode=false;library.reset=true;ReloadIDs();SelectID(ids[1])
        end
        relayout()
    end
    function V.OpenRecording(id)
        if not ns.Settings.GetAcademyReviewByID(id) then return false end
        V.ResetSelection()
        local _,latest=ns.Settings.GetAcademyReview()
        latestID=latest or id
        ReloadIDs()
        local position
        for i,value in ipairs(ids) do if value==id then position=i;break end end
        if not position then
            savedMode=true;ReloadIDs()
            for i,value in ipairs(ids) do if value==id then position=i;break end end
        end
        if not position then return false end
        SelectID(id);library.collapsed=false;f:Show();relayout()
        library.list.SetOffset((position-1)*59)
        return revision==id
    end
    function V.GetScroll()return viewport:GetVerticalScroll()end
    function V.SetScroll(value)library.DetailOffset(value);library.detailBar:Refresh()end
    function V.ResetSelection()
        if raw then raw.SetRecord(nil) end
        preview=nil;story=nil;priorContext=nil
        latestID=nil;record,revision,note,analysis=nil,nil,"",nil;comparisonIDs={};comparisonIndex=1;tab=1;savedMode=false;library.reset=true;confirmDelete=nil;library.DetailOffset(0)
    end
    -- TEMPORARY S06 preview: no storage ID, no real library or peer actions.
    function V.IsBreakdownPreview()return preview==true end
    function V.SetBreakdownPreview(value)
        V.ResetSelection();preview=true;record=value;revision=nil;note="Review defensive timing in the next duel."
        analysis=A.Analyze(record);story=A.Story(record,analysis);tab=2;f:Show()
    end
    function V.SetRecord(value,rev,text)
        if preview then V.ResetSelection() end
        if not value then V.ResetSelection();f:Hide();return end
        if latestID~=rev or (not record and not savedMode) then
            V.ResetSelection();latestID=rev;ReloadIDs()
            if #ids==0 then savedMode=true;ReloadIDs() end
            SelectID(ids[1])
        end
        f:Show()
    end
    return V
end
