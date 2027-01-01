local _,ns=...
local S,M,W,C=ns.Style,ns.Motion,ns.Widgets,ns.Style.color
local U={}
ns.CompetitiveUI=U
local ranks={Unranked=0,Aspirant=1,Contender=2,Veteran=3,Duelist=4,Master=5,Grandmaster=6}
local roman={"I","II","III","IV"}
local GREEN={0.49,0.92,0.30,1}
local RED={1,0.28,0.20,1}
local WHITE=C.text
local function Place(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(parent,size,color,align)
    local t=S.Text(parent,"",size,color or C.text)
    t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false)
    return t
end
-- Authored presentation only. Never translate raw player names, search
-- input, dates, numeric values or evidence identifiers.
local function L(value)
    return ns.Localization and ns.Localization.Text(value) or value
end
local function F(template,...)
    return (ns.Localization and ns.Localization.Format or string.format)(template,...)
end
local function Bind(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) else region:SetText(source) end
end
local function RankLabel(rank)
    if not rank then return L("Unranked") end
    if not rank.name then return L(rank.label or "Unranked") end
    local division=roman[rank.division]
    if division and not rank.provisional then return F("%s %s",L(rank.name),division) end
    return L(rank.name)
end
local function T(parent,value,size,color,align)
    local t=Text(parent,size,color,align);Bind(t,value);return t
end
local function Set(t,value,color,presentation,...)
    if presentation=="rank" then value=RankLabel(value)
    elseif presentation=="format" then value=F(value,...)
    elseif presentation=="source" and value~=nil then value=L(value) end
    t:SetText(value==nil and "—" or tostring(value))
    if color then t:SetTextColor(unpack(color)) end
end
local function Hair(parent)
    local t=S.Fill(parent,C.border,"ARTWORK");t:SetAlpha(.72);return t
end
local function Panel(parent,plate,corner)
    local f=CreateFrame("Frame",nil,parent)
    S.Skin(f,C.body,{corner=corner or 8,edge=C.goldDim,shine=.10,shade=.10,rim=plate and 0 or .65})
    if plate then S.Plate(f,plate,{corner=corner or 9,center=false,layer="BORDER",sublevel=2}) end
    return f
end
local function Action(parent,label,fn)
    local b=S.Action(parent,label,"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false})
    Bind(b.label,label)
    b:SetScript("OnClick",fn);return b
end
local function Rank(parent,size,division,inspect)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(size,size)
    local art=f:CreateTexture(nil,"ARTWORK",nil,1)
    art:SetPoint("CENTER",f,"CENTER")
    local tag=division and T(f,"",15,C.pale,"CENTER") or nil
    local rankData,slot,numeral=nil,0,nil
    -- The complete approved artwork contains the blank lower plaque.
    -- Centre its live division number on that plaque, not below the crest.
    local function FitArt()
        local size=math.max(1,math.min(f:GetWidth(),f:GetHeight()))
        if S.PaintRankArt then S.PaintRankArt(art,slot,not division,size) end
        if S.PaintRankNameplate then S.PaintRankNameplate(f,art,slot,not division,size) end
        if tag then
            local x=slot==3 and .518 or .5
            tag:ClearAllPoints()
            tag:SetPoint("CENTER",f,"CENTER",(x-.5)*size,-.382*size)
            tag:SetSize(math.max(1,size*.125),math.max(1,size*.092))
            if S.ConstrainText then S.ConstrainText(tag,size*.125,size*.092,6) end
            tag:SetShown(numeral~=nil and slot>=1 and slot<=5)
        end
    end
    f:HookScript("OnSizeChanged",FitArt)
    FitArt()
    function f.Inspection()
        local d=rankData
        if not d then return nil end
        local rank=d.rank
        local body=d.scope=="SIMULATED" and L("SIMULATED") or d.scope=="PUBLIC_PROFILE" and L("SHARED PROFILE • PEER REPORTED") or ""
        if d.season and d.season>0 then body=body..(body~="" and "  •  " or "")..F("Season %d",d.season) end
        local function Line(value) body=body..(body~="" and "\n" or "")..value end
        if not rank or rank.provisional or type(d.rating)~="number" then
            Line(L(d.season and d.season>0 and "Rank unavailable until placement requirements are met." or "No active rating available."))
            if d.season and d.season>0 then Line(L("Three full credits per rival in 24 hours, then less.")) end
            return {title=RankLabel(rank),detail=body,rankBadge=0}
        end
        Line(F("%d Rating",d.rating))
        if ns.SeasonRules.INTEGRITY_SEASON and d.season and d.season>=ns.SeasonRules.INTEGRITY_SEASON
            and d.rating>=ns.SeasonRules.RIVAL_BASE then
            Line(L("For higher ranks, beat established rivals. See Ranked in the Handbook."))
        end
        local days=inspect=="row" and parent.item and parent.item.daysAgo
        if days then
            if days>=15 then Line(L("Inactive")) end
            Line(days==0 and L("Last known Ranked duel within 24 hours")
                or days==1 and L("Last known Ranked duel yesterday") or F("Last known Ranked duel %d days ago",days))
        end
        local progress=ns.SeasonRules.RankProgress(d.rating,rank)
        if progress then
            local nextRank=ns.SeasonRules.Rank(progress.nextRating,ns.SeasonRules.PLACEMENT_CREDIT,ns.SeasonRules.MIN_RIVALS)
            Line(F("Next: %s  •  %d rating needed",RankLabel(nextRank),progress.remaining))
        elseif rank.name=="Grandmaster" then Line(L("Highest rank reached")) end
        return {title=RankLabel(rank),detail=body,rankBadge=ranks[rank.name] or 0,progress=progress and progress.fraction}
    end
    function f.Paint(rank,rating,season,scope)
        slot=ranks[rank and rank.name or "Unranked"] or 0
        numeral=rank and not rank.provisional and roman[rank.division] or nil
        if tag then tag:SetText(numeral or "") end
        FitArt()
        if inspect then
            if not rankData or rankData.label~=(rank and rank.label) or rankData.rating~=rating or rankData.season~=season or rankData.scope~=scope then
                if ns.Tooltips then ns.Tooltips.Hide(f,true);if inspect=="row" then ns.Tooltips.Hide(parent,true) end end
                rankData={rank=rank,label=rank and rank.label,rating=rating,season=season,scope=scope}
            else rankData.rank=rank end
        end
    end
    if inspect and ns.Tooltips then
        local owner=inspect=="row" and parent or f
        if owner==f then f:EnableMouse(true) end
        ns.Tooltips.Bind(owner,function()return f.Inspection()end)
    end
    return f
end
U.CreateRankEmblem=Rank
local function ClassIcon(parent)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetTexCoord(.07,.93,.07,.93)
    return t
end
local function FactionIcon(parent)
    local t=parent:CreateTexture(nil,"ARTWORK")
    return t
end
local function Identity(row,v,id)
    row.name:SetText(v and v.name or id or L("Unknown player"))
    row.realm:SetText(v and (v.realm or (v.fullName~=v.name and v.fullName or "")) or "")
    row.class:SetTexture(v and v.class and ("Interface\\Icons\\ClassIcon_"..v.class) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local faction=v and v.faction
    row.faction:SetShown(faction=="Alliance" or faction=="Horde")
    if faction=="Alliance" or faction=="Horde" then row.faction:SetTexture("Interface\\TargetingFrame\\UI-PVP-"..faction) end
end
local function Rate(v) return v and string.format("%.1f%%",v*100) or "—" end
local function Number(v) return v and tostring(v):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") or "—" end
U.RatingNumber,U.RankLabel=Number,RankLabel
local function Delta(v) return v and string.format("%+d",v) or "—" end
local function Streak(n) return n and n~=0 and F(n>0 and "%dW" or "%dL",math.abs(n)) or "—" end
local function Outcome(x)
    if x=="won" then return L("Win"),GREEN elseif x=="lost" then return L("Loss"),RED
    elseif x=="fled" then return L("Fled"),RED elseif x=="they_fled" then return L("Opponent fled"),GREEN end
    return L("Unknown"),C.muted
end
local function Duration(n) return n and F("%dm %02ds",math.floor(n/60),math.floor(n%60)) or "—" end
local function Choice(parent,values,selected,change,owner)
    local b,label=W.ChoiceControl(parent,150)
    local current=selected
    local function Display(v)
        if v.season then return F("Season %d",v.season) end
        return v.source and L(v.source) or v.label
    end
    local function Paint()
        for _,v in ipairs(values) do if v.key==current then
            if v.source then Bind(label,v.source) else label:SetText(Display(v)) end
            break
        end end
    end
    function b.SetChoice(key) current=key;Paint() end
    function b.SetValues(nextValues,key)
        values=nextValues;current=key
        if #values==0 then Bind(label,"No active season") else Paint() end
    end
    b:SetScript("OnClick",function()
        local options={}
        for i,v in ipairs(values) do
            local copy={}
            for k,x in pairs(v) do copy[k]=x end
            copy.label=Display(v);options[i]=copy
        end
        W.OpenChoices(b,options,current,function(key)current=key;Paint();change(key)end,owner)
    end)
    Paint();return b
end
U.CreateProfileSeasonChoice=Choice
local function Search(parent,placeholder,change)
    local f=Panel(parent)
    -- Reuse the header's existing magnifier; no font glyph dependency.
    local glyph=f:CreateTexture(nil,"ARTWORK")
    glyph:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Header\\Search.png")
    glyph:SetPoint("LEFT",f,"LEFT",8,0);glyph:SetSize(17,17)
    ns.Chrome.Sharp(glyph)
    local hint=T(f,placeholder,12,C.muted);hint:SetPoint("LEFT",f,"LEFT",29,0)
    hint:SetPoint("RIGHT",f,"RIGHT",-8,0)
    local edit=CreateFrame("EditBox",nil,f)
    edit:SetPoint("TOPLEFT",f,"TOPLEFT",26,0);edit:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-6,0)
    edit:SetAutoFocus(false);edit:SetMaxLetters(128);edit:SetTextInsets(2,2,0,0)
    S.BindFont(edit,13,nil,C.text);edit:SetTextColor(unpack(C.text))
    edit:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    edit:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    edit:SetScript("OnTextChanged",function(self)
        local value=self:GetText() or "";hint:SetShown(value=="");change(value)
    end)
    f:HookScript("OnHide",function()edit:ClearFocus()end)
    f.edit=edit;return f
end
local function Header(parent,title,icon,scene,plate)
    local f=Panel(parent,plate,plate and 13 or nil)
    if scene and S.Atmosphere then
        f.atmosphere=S.Atmosphere(f,scene,{top=2,inset=2,integrated=true})
    end
    local label=plate and S.Text(f,title,19,C.pale,nil,"display") or T(f,title,17,C.pale)
    if plate then Bind(label,title) end
    if icon then
        local image=ns.Chrome.Icon(f,icon);image:SetSize(24,24);image:SetPoint("TOPLEFT",f,"TOPLEFT",11,-7)
        label:SetPoint("TOPLEFT",f,"TOPLEFT",42,-9)
    else label:SetPoint("TOPLEFT",f,"TOPLEFT",12,-9) end
    label:SetHeight(22);label:SetPoint("RIGHT",f,"RIGHT",-12,0)
    local line=Hair(f);line:ClearAllPoints();line:SetPoint("TOPLEFT",f,"TOPLEFT",10,-35);line:SetPoint("TOPRIGHT",f,"TOPRIGHT",-10,-35);line:SetHeight(1)
    if scene then line:SetAlpha(.24) end
    return f,label
end
local function Metric(parent,label)
    local f=CreateFrame("Frame",nil,parent)
    local a=T(f,label,12,C.muted,"CENTER");a:SetPoint("TOPLEFT",f,"TOPLEFT",1,-4);a:SetPoint("TOPRIGHT",f,"TOPRIGHT",-1,-4);a:SetHeight(20)
    local b=T(f,"—",21,C.pale,"CENTER");b:SetPoint("TOPLEFT",f,"TOPLEFT",1,-25);b:SetPoint("TOPRIGHT",f,"TOPRIGHT",-1,-25);b:SetHeight(28)
    local line=Hair(f);line:ClearAllPoints();line:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,-6);line:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",0,6);line:SetWidth(1)
    f.value=b;f.line=line;f.caption=a;return f
end
local function Metrics(parent,labels)
    local list={}
    for _,label in ipairs(labels) do list[#list+1]=Metric(parent,label) end
    list[#list].line:Hide()
    return list
end
local function FitMetrics(list,parent,x,y,w,h)
    for i,f in ipairs(list) do Place(f,parent,x+(i-1)*w/#list,y,w/#list,h) end
end
local function Row(parent,kind,click)
    local f=CreateFrame("Button",nil,parent)
    local hover=S.Fill(f,C.selected,"BACKGROUND");hover:SetAlpha(0)
    local line=Hair(f);line:ClearAllPoints();line:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT");line:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT");line:SetHeight(1)
    f:SetScript("OnEnter",function()M.Fade(hover,f.marked and .46 or .28,.12)end)
    f:SetScript("OnLeave",function()M.Fade(hover,f.marked and .33 or 0,.15)end)
    W.PressFeedback(f,hover,{hoverAlpha=.25,clickAlpha=.45})
    f:SetScript("OnClick",function()if f.item and click then click(f.item) end end)
    f:HookScript("OnHide",function()M.Stop(hover,0)end)
    f.class=ClassIcon(f);f.faction=FactionIcon(f)
    f.name=Text(f,14,C.text);f.realm=Text(f,10,C.muted)
    f.cols={}
    local count=kind=="board" and 5 or kind=="history" and 5 or kind=="recent" and 3 or 2
    if kind=="history" then
        f.profileHit=CreateFrame("Button",nil,f);f.profileHit:Hide()
        f.profileHit:SetScript("OnClick",function()
            if f.item and U.CanOpenPlayerCard(f.item.peer) then
                if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
                U.OpenPlayerCard(f.item.peer)
            end
        end)
        ns.Tooltips.Bind(f.profileHit,function()return {title=L("Opponent profile"),detail=L("Open the existing Duelist Profile."),anchor="LEFT"}end)
    end
    for i=1,count do f.cols[i]=Text(f,13,C.text,"CENTER") end
    if kind=="board" then
        f.rank=Rank(f,30,false,"row")
        f.clock=f:CreateTexture(nil,"OVERLAY")
        f.clock:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
        f.clock:SetTexCoord(.07,.93,.07,.93)
        if f.clock.SetDesaturated then f.clock:SetDesaturated(true) end
        f.clock:Hide()
    end
    function f.Mark(on) f.marked=on;M.Stop(hover,on and .33 or 0) end
    function f.ResetForReuse()
        f.item=nil;f.Mark(false)
        if f._duelsPressFlash then M.Stop(f._duelsPressFlash,0)end
        if f.profileHit then
            f.profileHit:Hide();ns.Tooltips.Hide(f.profileHit,true)
        end
        ns.Tooltips.Hide(f,true)
    end
    return f
end
local function FitIdentity(f,x,w,h,small,maxIcon)
    local size=math.min(small and 24 or 28,maxIcon or math.huge)
    Place(f.class,f,x,(h-size)/2,size,size)
    local nameX=x+size+5
    if not small then
        Place(f.faction,f,nameX,(h-16)/2,16,16);nameX=nameX+19
    else f.faction:Hide() end
    Place(f.name,f,nameX,small and 0 or 1,math.max(1,w-(nameX-x)-2),small and h or h*.55)
    Place(f.realm,f,nameX,h*.54,math.max(1,w-(nameX-x)-2),h*.43)
    f.realm:SetShown(not small)
end
local boardWidths={.055,.365,.225,.12,.12,.115}
local historyWidths={.27,.14,.14,.12,.13,.20}
local function FitColumns(labels,parent,width,height,widths)
    local x=0
    for i,label in ipairs(labels) do
        local w=width*widths[i]
        Place(label,parent,x,0,w,height);x=x+w
    end
end
local function BoardRow(f,item,w,h,season,scope)
    f.item=item
    local x=0;local col={}
    for i,v in ipairs(boardWidths) do col[i]=x;x=x+v*w end
    Set(f.cols[1],item.position,item.position==1 and C.gold or item.position==2 and C.text or item.position==3 and C.goldDim or C.text)
    Place(f.cols[1],f,0,0,col[2],h)
    local inactive=item.daysAgo and item.daysAgo>=15
    f.clock:SetShown(inactive==true)
    if inactive then Place(f.clock,f,col[3]-21,(h-16)/2,16,16) end
    Identity(f,item.identity);FitIdentity(f,col[2]+4,w*boardWidths[2]-(inactive and 29 or 8),h,false)
    local size=math.min(30,h-3);Place(f.rank,f,col[3]+2,(h-size)/2,size,size);f.rank.Paint(item.rank,item.rating,season,scope)
    Place(f.cols[2],f,col[3]+size+5,0,w*boardWidths[3]-size-7,h);f.cols[2]:SetJustifyH("LEFT")
    Set(f.cols[2],item.rank,C.pale,"rank")
    for i=3,5 do Place(f.cols[i],f,col[i+1],0,w*boardWidths[i+1],h) end
    Set(f.cols[3],Number(item.rating),C.text);Set(f.cols[4],item.wins.." / "..item.losses,C.text);Set(f.cols[5],Rate(item.winRate),GREEN)
end
local function HistoryRow(f,item,w,h,child,noFaction,localData)
    local inset=child and 22 or 5
    f.item=item;Identity(f,item.identity,item.peer);FitIdentity(f,inset,w*historyWidths[1]-inset-5,h,false)
    local class=ns.HistoryRecap.Class(item)
    if class then ns.ClassMatchupsUI.PaintClassIcon(f.class,class) end
    local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    f.name:SetTextColor(unpack(c and {c.r,c.g,c.b,1} or C.text))
    ns.ChallengesUI.PaintFaction(f.faction,not noFaction and item.identity and item.identity.faction or nil)
    Place(f.profileHit,f,0,0,w*historyWidths[1],h);f.profileHit:SetShown(localData~=false and not item.encounter and U.CanOpenPlayerCard(item.peer))
    if S.ConstrainText then S.ConstrainText(f.name,math.max(1,w*historyWidths[1]-60-inset),h*.55,9) end
    local x=w*historyWidths[1]
    for i=1,5 do local width=w*historyWidths[i+1];Place(f.cols[i],f,x,0,width,h);x=x+width end
    Set(f.cols[1],item.placement and "Placement" or item.category,item.category=="Ranked" and C.text or item.category=="Disputed" and C.gold or C.muted,"source")
    local result,color=Outcome(item.outcome);Set(f.cols[2],result,color)
    Set(f.cols[3],ns.PersonalRecords.Format("longest",item.duration),C.text)
    local delta=item.confirmed and not item.placement and item.delta or nil
    Set(f.cols[4],Delta(delta),delta and (delta>0 and GREEN or delta<0 and RED or C.text) or C.muted)
    Set(f.cols[5],ns.HistoryRecap.Date(item),C.muted)
    if S.ConstrainText then S.ConstrainText(f.cols[5],w*historyWidths[6]-4,h,9) end
    if item.encounter then
        local count=item.count==item.total and tostring(item.count) or item.count.."/"..item.total
        f.name:SetText((item.open and "- " or "+ ")..(item.identity and item.identity.name or L("Unknown opponent")))
        f.realm:SetText(F(item.open and "%s duels  |  Collapse" or "%s duels  |  Expand",count))
        Set(f.cols[1],"Encounter",C.pale,"source")
        Set(f.cols[2],"|cff7deb4d"..F("%dW",item.wins).."|r / |cffff4733"..F("%dL",item.losses).."|r"..(item.unknown>0 and " / "..item.unknown.."?" or ""),C.text)
        Set(f.cols[3],Duration(item.duration),C.pale);Set(f.cols[4],"—",C.muted)
    elseif child then
        f.realm:SetText(F("Duel  |  %s",item.identity and (item.identity.realm or "") or ""))
    end
end
-- One bounded pool per table; the visible rows are always inset from scrollbar.
local function List(parent,kind,rowHeight,click)
    local f=CreateFrame("Frame",nil,parent)
    if f.SetClipsChildren then f:SetClipsChildren(true) end
    local rows={};for i=1,24 do rows[i]=Row(f,kind,click);rows[i]:Hide() end
    local empty=T(f,"No matching results",15,C.muted,"CENTER");empty:SetAllPoints(f);empty:Hide()
    local offset,total,visible=0,0,1
    local fetch,paint,expanded
    local bar
    local function Release(row)
        if not row.item and not row:IsShown() then return end
        row.item=nil;row:Hide();row.ResetForReuse()
    end
    function f.SetOffset(value)
        offset=math.max(0,math.min(math.floor(value+.5),math.max(0,total-visible)))
        f.Render()
    end
    function f.Offset()return offset end
    function f.Reveal(index)
        if index<=offset then f.SetOffset(index-1)
        elseif index>offset+visible then f.SetOffset(index-visible) end
    end
    function f.SetEmptyText(value,detail)
        local title=L(value or "No matching results")
        empty:SetText(detail and title.."\n\n"..detail or title)
    end
    function f.Configure(provider,painter,extra)
        fetch,paint,expanded=provider,painter,extra
    end
    function f.Render()
        if not fetch then return end
        local width=math.max(1,f:GetWidth()-18)
        visible=math.max(1,math.min(#rows,math.floor((f:GetHeight()-(expanded and expanded.Height() or 0))/rowHeight)))
        local result,n=fetch(offset,visible);total=n
        local clamped=math.min(offset,math.max(0,total-visible))
        if clamped~=offset then offset=clamped;result,n=fetch(offset,visible);total=n end
        empty:SetShown(total==0)
        if expanded then expanded.frame:Hide() end
        local y=0
        for i,row in ipairs(rows) do
            local item=result[i]
            if item then
                if row.item and row.item~=item then Release(row) end
                Place(row,f,0,y,width,rowHeight);paint(row,item,width,rowHeight);row:Show()
                y=y+rowHeight
                if expanded and expanded.Is(item) and expanded.Height()>0 then
                    local height=expanded.Height();Place(expanded.frame,f,0,y,width,height)
                    expanded.Paint(item,width,height);expanded.frame:Show();y=y+height
                end
            else Release(row) end
        end
        if bar then bar:Refresh() end
    end
    f:EnableMouseWheel(true)
    local function Wheel(_,delta)f.SetOffset(offset-(delta>0 and 3 or -3))end
    f:SetScript("OnMouseWheel",Wheel)
    for _,r in ipairs(rows) do
        r:EnableMouseWheel(true);r:SetScript("OnMouseWheel",Wheel)
        if r.profileHit then r.profileHit:EnableMouseWheel(true);r.profileHit:SetScript("OnMouseWheel",Wheel) end
    end
    bar=W.ScrollBar(f,function()return visible,total,offset end,f.SetOffset,{rowPixels=rowHeight})
    f:HookScript("OnHide",function()for _,row in ipairs(rows)do Release(row)end end)
    return f
end
-- Fixed-size graph pool. One shared, bounded entrance tween per opening.
local function Graph(parent,owner)
    local f=CreateFrame("Frame",nil,parent)
    local grid,labels,vertical,segments,areas,dots,ticks={}, {}, {}, {}, {}, {}, {}
    for i=1,5 do
        grid[i]=Hair(f);labels[i]=Text(f,11,C.muted,"RIGHT")
    end
    for i=1,7 do vertical[i]=Hair(f);vertical[i]:SetAlpha(.35);ticks[i]=Text(f,10,C.muted,"CENTER") end
    local footer=T(f,"",10,C.muted,"LEFT")
    local endLabel=T(f,"",10,C.muted,"RIGHT")
    local no=T(f,"No rating progression recorded",14,C.muted,"CENTER");no:SetAllPoints(f)
    local glows,native={},{}
    local function Stroke(layer,sub,thickness,alpha)
        local line
        if type(f.CreateLine)=="function" then
            local ok,region=pcall(f.CreateLine,f,nil,layer,nil,sub)
            if ok and region and type(region.SetStartPoint)=="function" and type(region.SetEndPoint)=="function" and type(region.SetThickness)=="function" then
                line=region;native[line]=true;line:SetThickness(thickness)
            end
        end
        line=line or f:CreateTexture(nil,layer,nil,sub)
        ns.Chrome.Sharp(line)
        line:SetColorTexture(unpack(C.gold));line:SetAlpha(alpha)
        return line
    end
    for i=1,48 do
        dots[i]=S.Fill(f,C.gold,"OVERLAY");ns.Chrome.Sharp(dots[i])
        glows[i]=Stroke("ARTWORK",1,5,.12)
        segments[i]=Stroke("ARTWORK",2,2,1)
    end
    -- Use ordinary color textures, not client-dependent vertex deformation.
    -- Bound the pool; at typical widths each column is about two UI units.
    local MAX_COLUMNS=384
    local gradientSupported
    local function Shade(t)
        t:SetColorTexture(C.red[1],C.red[2],C.red[3],.22)
        if gradientSupported==nil then
            gradientSupported=type(t.SetGradient)=="function" and type(CreateColor)=="function"
        end
        if gradientSupported then
            local ok=pcall(t.SetGradient,t,"VERTICAL",
                CreateColor(C.red[1],C.red[2],C.red[3],.065),
                CreateColor(C.red[1],C.red[2],C.red[3],.26))
            if not ok then
                gradientSupported=false
                t:SetColorTexture(C.red[1],C.red[2],C.red[3],.22)
            end
        end
    end
    -- Fixed capacity keeps repeated opens, resizes and filters allocation-free.
    for i=1,MAX_COLUMNS do
        local t=f:CreateTexture(nil,"BACKGROUND")
        ns.Chrome.Sharp(t);t:Hide();areas[i]=t
    end
    local function DrawStroke(line,x1,y1,x2,y2,thickness,alpha)
        if native[line] then
            line:SetStartPoint("TOPLEFT",f,x1,-y1)
            line:SetEndPoint("TOPLEFT",f,x2,-y2)
        else
            local dx,dy=x2-x1,y2-y1
            local length=math.sqrt(dx*dx+dy*dy)
            Place(line,f,(x1+x2)/2-length/2,(y1+y2)/2-thickness/2,length,thickness)
            line:SetRotation(-math.atan2(dy,dx))
        end
        line:SetAlpha(alpha)
    end
    local function Hide()
        for i=1,48 do dots[i]:Hide();segments[i]:Hide();glows[i]:Hide() end
        for _,area in ipairs(areas) do area:Hide() end
    end
    local xs,ys,fractions={},{},{}
    local count,progress,played=0,1,false
    local plotBottom=1
    local columns,columnCount={},0
    local lastEdge=0
    local function DrawFill(value)
        if count<2 or columnCount==0 then return end
        local edge=xs[1]+(xs[count]-xs[1])*value
        if edge==lastEdge then return end
        lastEdge=edge
        for i=1,columnCount do
            local column=columns[i]
            local right=math.min(column.right,edge)
            local area=areas[i]
            if right>column.left and column.height>=1 then
                if column.drawn~=right then
                    Place(area,f,column.left,column.top,right-column.left,column.height)
                    column.drawn=right
                    area:Show()
                end
            elseif column.drawn then
                area:Hide();column.drawn=nil
            end
        end
    end
    local function PrepareFill()
        columnCount=0;lastEdge=nil
        if count<2 then return end
        local span=xs[count]-xs[1]
        if span<=0 then return end
        columnCount=math.min(MAX_COLUMNS,math.max(1,math.ceil(span/2)))
        local segment=2
        for i=1,columnCount do
            local left=xs[1]+span*(i-1)/columnCount
            local right=xs[1]+span*i/columnCount
            local middle=(left+right)/2
            while segment<count and middle>xs[segment] do segment=segment+1 end
            local ratio=(middle-xs[segment-1])/(xs[segment]-xs[segment-1])
            local top=ys[segment-1]+(ys[segment]-ys[segment-1])*ratio
            local column=columns[i] or {};columns[i]=column
            column.left,column.right,column.top=left,right,top
            column.height=math.max(0,plotBottom-top)
            column.drawn=nil
            Shade(areas[i])
        end
    end
    local function Reduced()
        return ns.Settings and ns.Settings.Get and ns.Settings.Get("reduceMotion")==true
    end
    local function Reveal(_,value)
        if Reduced() then M.Stop(f);value=1 end
        progress=value
        local edge=value*math.max(1,count-1)
        for i=1,count do
            local part=i==1 and 1 or math.max(0,math.min(1,edge-(i-2)))
            if fractions[i]~=part then
                fractions[i]=part
                dots[i]:SetAlpha(i==1 and 1 or math.max(0,(part-.82)/.18))
                if i>1 then
                    local x1,y1=xs[i-1],ys[i-1]
                    local x2=x1+(xs[i]-x1)*part
                    local y2=y1+(ys[i]-y1)*part
                    local visible=part>0
                    segments[i]:SetShown(visible);glows[i]:SetShown(visible)
                    if visible then
                        DrawStroke(glows[i],x1,y1,x2,y2,5,.12)
                        DrawStroke(segments[i],x1,y1,x2,y2,2,1)
                    end

                end
            end
        end
        DrawFill(value)
    end
    local function ResetEntrance()
        M.Stop(f);Reveal(f,1);played=false
    end
    -- Panel switches and owner close both end the same visibility epoch.
    parent:HookScript("OnHide",ResetEntrance)
    owner:HookScript("OnHide",ResetEntrance)
    f.ResetEntrance=ResetEntrance
    function f.Paint(points)
        Hide()
        count,columnCount=0,0
        local w,h=f:GetWidth(),f:GetHeight()
        local x0,y0=43,7
        local plotW,plotH=math.max(1,w-53),math.max(1,h-27)
        plotBottom=y0+plotH
        local low,high
        for _,p in ipairs(points) do low=math.min(low or p.rating,p.rating);high=math.max(high or p.rating,p.rating) end
        no:SetShown(not low)
        footer:SetShown(low~=nil);endLabel:SetShown(low~=nil)
        if not low then
            M.Stop(f);progress=1
            if f:IsVisible() then played=true end
            for i=1,5 do grid[i]:Hide();labels[i]:Hide() end
            for i=1,7 do vertical[i]:Hide();ticks[i]:Hide() end
            return
        end
        local step=math.max(50,math.ceil((high-low)/4/50)*50)
        low=math.max(0,math.floor(low/step)*step);high=math.max(low+step*4,math.ceil(high/step)*step)
        for i=1,5 do
            local y=y0+plotH*(i-1)/4
            Place(grid[i],f,x0,y,plotW,1);grid[i]:SetAlpha(.35);grid[i]:Show()
            Place(labels[i],f,0,y-8,36,16);Set(labels[i],Number(math.floor(high-(high-low)*(i-1)/4)));labels[i]:Show()
        end
        for i=1,7 do Place(vertical[i],f,x0+plotW*(i-1)/6,y0,1,plotH);vertical[i]:SetAlpha(.20);vertical[i]:Show() end
        Place(footer,f,x0,h-17,plotW/2,15);Place(endLabel,f,x0+plotW/2,h-17,plotW/2,15)
        footer:Hide();endLabel:Hide()
        local dateFn=date or (os and os.date)
        for i=1,7 do
            local idx=math.floor(1+(i-1)*(#points-1)/6+.5)
            local value=points[idx]
            Place(ticks[i],f,x0+plotW*(i-1)/6-24,h-17,48,15)
            local label=value.time and ns.Localization and ns.Localization.Date and ns.Localization.Date("!%b %d",value.time,dateFn)
            ticks[i]:SetText(label or dateFn and value.time and dateFn("!%b %d",value.time) or tostring(idx))
            ticks[i]:SetShown(i==1 or i==7 or plotW>=420 or i%2==1)
        end
        count=math.min(48,#points)
        for i=1,count do
            local idx=count==1 and 1 or math.floor(1+(i-1)*(#points-1)/(count-1)+.5)
            local p=points[idx]
            local x=x0+(count==1 and plotW/2 or plotW*(i-1)/(count-1))
            local y=y0+plotH*(high-p.rating)/(high-low)
            xs[i],ys[i],fractions[i]=x,y,nil
            Place(dots[i],f,x-1.5,y-1.5,3,3);dots[i]:Show()
        end
        PrepareFill()
        if not f:IsVisible() or Reduced() or count<2 then
            M.Stop(f);Reveal(f,1)
            if f:IsVisible() then played=true end
        elseif not played then
            played=true
            Reveal(f,0)
            M.Value(f,0,1,.65,Reveal)
        else
            -- Refresh and resize preserve the current reveal phase.
            Reveal(f,progress)
        end
    end
    return f
end
U.CreateProfileRatingGraph=Graph
local preview,profileId
local pendingScroll={}
local active
local function Data() return preview end
local function Placement(d,p,season,showRequirements)
    if not d or not season or season>d.current or
        (p and p.rank and not p.rank.provisional) then return nil end
    -- The Hall advertises the placement requirements even before the
    -- production calendar starts. It does not invent a season or rating.
    if season<1 and not showRequirements then return nil end
    local rules=ns.SeasonRules
    local credit=math.max(0,math.min(rules.PLACEMENT_CREDIT,p and p.credit or 0))
    return {credit=credit,total=rules.PLACEMENT_CREDIT}
end
local function CreditText(p)
    local n=string.format("%.2f",p.credit/4):gsub("0+$",""):gsub("%.$","")
    return n.." / "..math.floor(p.total/4)
end
local OpenProfile
local function Go(section,key)ns.Navigation.SelectKey(section,key)end
local function Seasons()
    local current=preview and preview.current or 3
    local out={}
    for n=current,1,-1 do out[#out+1]={key=n,label="Season "..n,season=n} end
    return out
end
local function Points(id,season,filter)
    local d=Data();local out={}
    local first,last=season,season
    if filter=="All time" then first=1;last=d.current end
    for n=first,last do
        local offset=0
        while true do
            local page=d.view.Progression(id,n,offset,100)
            if not page then break end
            for _,r in ipairs(page.rows) do
                if r.rating and (filter~="Last 30 days" or r.time>=d.asOf-30*86400) then out[#out+1]=r end
            end
            offset=offset+#page.rows
            if #page.rows==0 or offset>=page.total then break end
        end
    end
    return out
end
U.ReadProfileRatingPoints=Points
local pages={}
local function Page(key,title,subtitle,previewX,owner)
    local parent=owner or ns.Window.content
    local f=CreateFrame("Frame",nil,parent)
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",22,-17);f:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-22,14)
    if ns.LivingSurfaces and ns.LivingSurfaces.PageLight then ns.LivingSurfaces.PageLight(f) end
    if f.SetClipsChildren then f:SetClipsChildren(true) end
    local heading=(owner or key=="overview") and S.Text(f,title,owner and 34 or 30,C.pale,nil,"display") or T(f,title,26,C.pale)
    local sub=owner and S.Text(f,subtitle,15,C.pale,nil,"display") or T(f,subtitle,13,C.text)
    if key=="overview" and not owner then Bind(heading,title) end
    if owner then
        Bind(heading,title);Bind(sub,subtitle)
        Place(heading,f,110,1,650,44);Place(sub,f,112,47,650,24)
    else
        heading:SetPoint("TOPLEFT",f,"TOPLEFT",0,0);heading:SetSize(360,32)
        sub:SetPoint("TOPLEFT",f,"TOPLEFT",1,-33);sub:SetSize(460,20)
    end
    local label=Panel(f);label:SetSize(173,24);label:SetPoint("TOPRIGHT",f,"TOPRIGHT",previewX or 0,-4)
    local caption=T(label,"Local data",11,C.muted,"CENTER");caption:SetAllPoints(label)
    f.heading,f.subtitle,f.dataLabel=heading,sub,label
    f.dataCaption=caption
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Competitive / "..title,f) end
    f:Hide();if not owner then pages[key]=f end;return f
end
-- The personal profile is a normal competitive page and receives the same
-- snapshot, refresh scheduling and workspace lifecycle as the Hall.
do
    local f=Page("profile","My Profile","Character, progression, and dueling career",-71)
    f.heading:Hide();f.subtitle:Hide();f.dataLabel:Hide()
    function f.Render()if ns.MyProfile then ns.MyProfile.Render(f,Data()) end end
    f:HookScript("OnHide",function()if ns.MyProfile then ns.MyProfile.Hide() end end)
end
-- Hall: one rank-driven composition with shared information panels.
-- Only this presentation scope changes; the competitive provider remains read-only.
do
local hall=Page("overview","The Hall","Your dueling journey, rank and progress.",-71)
-- Replace the generic page title placement for this approved composition.
local heading,sub=hall.heading,hall.subtitle
-- The source pill is not part of the Hall design; retain the shared page
-- caption object for the generic renderer, but never show its container.
hall.dataLabel:Hide()
-- The scene extends to the content edge, not the padded page rectangle.
if hall.SetClipsChildren then hall:SetClipsChildren(false) end
local function Art(parent,key,layer,level) return S.InfoArt(parent,key,layer,level) end
local rankScene=Art(hall,"TrainingRoom","BACKGROUND",-5)
local sceneRoot="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\Hall\\"
local rankScenes={[0]="TrainingRoom.png","HallAspirant.png","HallContender.png",
    "HallVeteran.png","HallDuelist.png","HallMaster.png","HallGrandmaster.png"}
local fallback=CreateFrame("Frame",nil,hall);fallback:SetFrameLevel(hall:GetFrameLevel())
if S.Atmosphere then S.Atmosphere(fallback,"leaderboard",{top=0,inset=0,alpha=.50,tint=.90,integrated=true}) end
local lastSceneSlot=0
-- Six approved scenes use the original 1672x941 pixels centered in a
-- 2048x1024 canvas. Keep the already-approved Unranked treatment unchanged.
local function HallSceneUV(w,h)
    local u,v=0,0
    local source=1672/941
    local target=math.max(1,w)/math.max(1,h)
    if target>source then v=(1-source/target)/2
    else u=(1-target/source)/2 end
    return (188+u*1672)/2048,(188+(1-u)*1672)/2048,
        (41+v*941)/1024,(41+(1-v)*941)/1024
end
-- Approved Hall composition: independent side cards and a shared central rank stack.
-- Geometry is independent of the displayed rank, season and match data.
local function HallGeometry(w,h)
    local gap=math.min(12,w*.012,h*.025)
    local topH=math.max(1,math.min(h*.718,h-146-gap-8))
    local leftW,rightW=w*.239,w*.272
    local cx=w*.446
    local heroY=h*.105
    local heroW=math.max(1,2*math.min(cx-leftW-gap,w-rightW-gap-cx))
    local heroH=math.max(1,topH-heroY)
    local shield=math.min(44,heroH*.123,heroW/8)
    local plateH=math.min(29,math.max(15,heroH*.075))
    local placementY=math.min(heroH*.72,heroH-shield-plateH-29)
    local emblemSize=math.max(1,math.min(placementY-3,heroW*.94))
    local ratingLabelH=math.min(18,heroH*.055)
    local ratingH=math.min(32,heroH*.10)
    local ratingY=placementY+ratingLabelH
    local railY=ratingY+ratingH+3
    local progressY=railY+9
    return {gap=gap,topH=topH,bottomY=topH+gap,bottomH=math.max(1,h-topH-gap-8),
        leftW=leftW,rightW=rightW,cx=cx,heroY=heroY,heroW=heroW,heroH=heroH,
        seasonY=h*.244,seasonH=h*.245,statsY=h*.232,statsH=h*.31,recentW=w*.45,
        shield=shield,plateH=plateH,plateW=math.min(heroW*.72,265),placementY=placementY,
        emblemSize=emblemSize,ratingLabelH=ratingLabelH,ratingY=ratingY,ratingH=ratingH,
        railY=railY,progressY=progressY,progressH=math.min(18,heroH-progressY)}
end
local titleL=Art(hall,"TitleLeft");local titleR=Art(hall,"TitleRight")
local hero=CreateFrame("Frame",nil,hall)
local levelBar=S.DuelLevelBar(hall)
local replayRank=Action(hall,"Replay Rank Reveal",function(self)
    local ok,why=ns.RankReveal.Replay()
    if not ok and ns.Feedback then ns.Feedback.Toast(L(why or "Preview unavailable"),self) end
end)
local emblem=Rank(hero,240,true,true)
if ns.LivingSurfaces then ns.LivingSurfaces.Accent(emblem,emblem,{strength=.7}) end
local ratingLabel=T(hero,"Rating",13,C.pale,"CENTER")
local rating=Text(hero,34,C.pale,"CENTER")
local progressText=Text(hero,12,C.pale,"CENTER")
local rail=Art(hero,"ProgressRail","ARTWORK",0)
local progressFill=hero:CreateTexture(nil,"ARTWORK",nil,1);progressFill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar");progressFill:SetVertexColor(.93,.65,.19,1)
if ns.HallMotion then
    hall.PaintMotion=ns.HallMotion.Create(hall,emblem,hero,rating,progressFill,Number)
    hall.PaintLatest=ns.HallMotion.Quick(hall,Place,Action,Panel,Text,Number,Duration,Outcome)
end
local plate=CreateFrame("Frame",nil,hero)
local plateL=Art(plate,"CreditPlateL");local plateM=Art(plate,"CreditPlateM");local plateR=Art(plate,"CreditPlateR")
plateL:SetPoint("TOPLEFT",plate,"TOPLEFT");plateL:SetPoint("BOTTOMLEFT",plate,"BOTTOMLEFT");plateL:SetWidth(12)
plateR:SetPoint("TOPRIGHT",plate,"TOPRIGHT");plateR:SetPoint("BOTTOMRIGHT",plate,"BOTTOMRIGHT");plateR:SetWidth(12)
plateM:SetPoint("TOPLEFT",plateL,"TOPRIGHT");plateM:SetPoint("BOTTOMRIGHT",plateR,"BOTTOMLEFT")
local placementText=Text(plate,14,C.text,"CENTER");placementText:SetAllPoints(plate)
local rivals=Text(hero,13,C.pale,"CENTER")
local rivalsIcon=Art(hero,"IconRivals")
local sockets,placementLinks={},{}
for i=1,4 do placementLinks[i]=Art(hero,"ProgressRail","ARTWORK",0) end
local PLATE_FX="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelPlacementEffects.png"
for i=1,5 do
    local base=Art(hero,"Socket","ARTWORK",1)
    local fill=hero:CreateTexture(nil,"ARTWORK",nil,2);fill:SetTexture(PLATE_FX);fill:SetTexCoord(0,.5,0,1)
    sockets[i]={base=base,fill=fill}
end
local season=S.InformationPanel(hall,"Season Overview","IconRank")
local seasonRows={}
local function StatRow(parent,label,icon)
    local f=CreateFrame("Frame",nil,parent)
    local glyph=Art(f,icon)
    local caption=T(f,label,13,C.text);local value=Text(f,13,C.text,"RIGHT")
    local line=Art(f,"RowLine","BORDER",0)
    return {f=f,glyph=glyph,caption=caption,value=value,line=line}
end
local function FitRow(row,parent,x,y,w,h,last)
    Place(row.f,parent,x,y,w,h)
    local is=math.max(1,math.min(22,h-2))
    Place(row.glyph,row.f,1,(h-is)/2,is,is)
    local labelW=math.max(1,(w-is-12)*.60)
    Place(row.caption,row.f,is+9,0,labelW,h)
    Place(row.value,row.f,is+10+labelW,0,math.max(1,w-is-labelW-14),h)
    Place(row.line,row.f,is+9,h-1,math.max(1,w-is-12),1)
    row.line:SetShown(not last)
    if S.ConstrainText then S.ConstrainText(row.caption,labelW,h,9);S.ConstrainText(row.value,math.max(1,w-is-labelW-14),h,9) end
end
for i,key in ipairs({"Current Season","Status","Time Remaining"}) do seasonRows[i]=StatRow(season.Body,key,"IconSeason") end
local seasonEmpty=T(season.Body,"Ranked seasons not active",13,C.muted,"LEFT")
local seasonEmptyIcon=Art(season.Body,"IconSeason")
local stats=S.InformationPanel(hall,"Dueling Statistics","IconStats")
local statRows={}
for i,entry in ipairs({{"Wins","IconWin"},{"Losses","IconLoss"},{"Win Rate","IconRate"},{"Current Streak","IconStreak"},{"Peak Rating","IconPeak"}}) do statRows[i]=StatRow(stats.Body,entry[1],entry[2]) end
local recent=S.InformationPanel(hall,"Recent Duels","IconDuel")
local historyLink=Action(recent,"View History",function()Go("matchhistory","history")end)
recent.ReserveTitle(105)
local emptyArt=recent.SetBodyArt("EmptyHistory")
local empty=T(recent.Body,"No recorded duels",13,C.muted,"CENTER");empty:SetAllPoints(recent.Body)
local rows={}
local lastPlacementKey,lastCredit
for i=1,5 do
    local row=Row(recent.Body,"recent",function(item)
        if not item.id or not U.OpenRecordedDuel or not U.OpenRecordedDuel(item.id) then Go("matchhistory","history") end
    end)
    rows[i]=row
end
local ladder=S.InformationPanel(hall,"Rank Progression","IconRank")
local ladderLinks={}
local tierCells={}
-- Derive the ladder order and thresholds from the canonical rank policy,
-- not from image labels (which reversed Veteran and Duelist).
local function Tiers()
    local r=ns.SeasonRules;local list={{name="Unranked",provisional=true}};local rating=0;local prior
    for _=1,32 do
        local rank=r.Rank(rating,r.PLACEMENT_CREDIT,r.MIN_RIVALS)
        if prior~=rank.name then list[#list+1]={name=rank.name,minimum=rating};prior=rank.name end
        local p=r.RankProgress(rating,rank);if not p then break end
        rating=p.nextRating
    end
    return list
end
local tiers=Tiers()
for i=1,#tiers-1 do ladderLinks[i]=Art(ladder.Body,"ProgressRail","BACKGROUND",0) end
for i,tier in ipairs(tiers) do
    local f=CreateFrame("Frame",nil,ladder.Body);f:EnableMouse(true)
    local icon=f:CreateTexture(nil,"ARTWORK",nil,1);icon:SetPoint("TOP",f,"TOP")
    local title=T(f,tier.name,11,C.text,"CENTER")
    local light=Art(f,"ProgressRail","BACKGROUND",0)
    if ns.Tooltips then ns.Tooltips.Bind(f,function()
        return {title=L(tier.name),detail=tier.minimum and F("%d Rating",tier.minimum) or L("Placement Matches"),rankBadge=ranks[tier.name] or 0}
    end) end
    tierCells[i]={f=f,icon=icon,title=title,light=light,tier=tier}
end
if ns.HallMotion then
    hall.PaintScene=ns.HallMotion.Scene(hall,tierCells,ladderLinks,sockets,emblem,HallSceneUV)
end
local function RelativeTime(d,item)
    if type(d.asOf)~="number" or type(item.time)~="number" then return "—" end
    local elapsed=math.max(0,d.asOf-item.time)
    if elapsed<3600 then return F("%dm ago",math.floor(elapsed/60)) end
    if elapsed<86400 then return F("%dh ago",math.floor(elapsed/3600)) end
    return F("%dd ago",math.floor(elapsed/86400))
end
hall:HookScript("OnHide",function()
    lastPlacementKey,lastCredit=nil,nil
    for _,socket in ipairs(sockets) do M.Stop(socket.fill,1) end
end)
local function RenderHero(d,p,rank,currentSlot,w,h,g)
    local topH,cx=g.topH,g.cx
    -- One texture and one geometry owner. A source-only checkout retains
    -- the previous fallback until the complete artwork pack is installed.
    local sceneSlot=(currentSlot==0 or ns.HallRankArtworkInstalled==true) and rankScenes[currentSlot] and currentSlot or nil
    rankScene:ClearAllPoints();rankScene:SetPoint("TOPLEFT",hall,"TOPLEFT",-22,17)
    rankScene:SetSize(w+44,topH+17)
    if sceneSlot~=nil then
        if lastSceneSlot~=sceneSlot then
            rankScene:SetTexture(sceneRoot..rankScenes[sceneSlot])
            lastSceneSlot=sceneSlot
        end
        if sceneSlot==0 then rankScene:SetTexCoord(0,1,0,1)
        else rankScene:SetTexCoord(HallSceneUV(w+44,topH+17)) end
    end
    rankScene:SetShown(sceneSlot~=nil)
    Place(fallback,hall,0,0,w,topH);fallback:SetShown(sceneSlot==nil)
    -- Every hero element shares the approved scene center, including its
    -- title ornaments, rank art and placement tracker.
    local titleBoxW=math.min(w*.50,g.heroW*.98)
    Place(heading,hall,cx-titleBoxW/2,h*.012,titleBoxW,h*.064);heading:SetJustifyH("CENTER");heading:SetJustifyV("MIDDLE")
    Place(sub,hall,cx-titleBoxW/2,h*.070,titleBoxW,h*.035);sub:SetJustifyH("CENTER");sub:SetJustifyV("MIDDLE")
    Set(sub,L("Your dueling journey, rank and progress."))
    if S.ResizeText then S.ResizeText(heading,math.min(30,math.max(18,h*.048)));S.ResizeText(sub,math.min(13,math.max(10,h*.022))) end
    -- Keep ornaments close to the actual localized title, with their original aspect.
    local titleW=math.min(w*.38,math.max(90,w*.105))
    if heading.GetStringWidth then
        local ok,value=pcall(heading.GetStringWidth,heading)
        if ok and (not issecretvalue or not issecretvalue(value)) and type(value)=="number" and value>0 then titleW=math.min(w*.38,value) end
    end
    local lineW=math.min(w*.085,86);local lineH=lineW*15/86
    local lineY=h*.044-lineH/2
    Place(titleL,hall,cx-titleW/2-9-lineW,lineY,lineW,lineH)
    Place(titleR,hall,cx+titleW/2+9,lineY,lineW,lineH)
    -- Back remains owned by Navigation; My Profile is on the sidebar.
    hall.dataLabel:Hide()
    if S.ConstrainText then S.ConstrainText(sub,titleBoxW,h*.035,8) end
    Place(hero,hall,cx-g.heroW/2,g.heroY,g.heroW,g.heroH)
    local center=g.heroW/2
    local size=g.emblemSize
    Place(emblem,hero,center-size/2,0,size,size)
    local progress=d.duelLevel
    local localView=d.scope=="LOCAL"
    local locked=localView and not (progress and progress.meetsUnlockLevel)
    replayRank:SetShown(localView and not locked and d.rankReveal~=nil)
    Place(replayRank,hall,w-g.rightW,h*.075,g.rightW,math.min(30,h*.065))
    if S.ConstrainText then S.ConstrainText(replayRank.label,g.rightW-14,math.min(30,h*.065)-4,9) end
    levelBar:SetShown(localView)
    sub:SetShown(not localView or locked)
    if localView then
        local bw=math.min(titleBoxW,locked and 356 or 392)
        local bh=locked and math.min(82,g.heroH-g.placementY-2) or math.max(16,h*.035)
        Place(levelBar,hall,cx-bw/2,locked and g.heroY+g.placementY or h*.070,bw,bh)
        levelBar.Paint(progress,bw,bh,not locked)
    end
    emblem.Paint(rank,p and p.rating,d.current,d.scope)
    local placement=not locked and Placement(d,p,d.current,true) or nil
    local plateW,shield,plateH,y=g.plateW,g.shield,g.plateH,g.placementY
    local step=shield*1.72
    local placementKey=d.scope..":"..tostring(d.current)
    if placementKey~=lastPlacementKey then lastCredit=nil;lastPlacementKey=placementKey end
    local railW=step*4+shield;local x0=center-railW/2
    local showRating=not locked and not placement
    local latest=showRating and ns.HallMotion and ns.HallMotion.Latest(d,p)
    if hall.PaintLatest then hall.PaintLatest(d,latest,w,h,g) end
    rail:SetShown(showRating)
    for i,link in ipairs(placementLinks) do
        local length=step-shield-4
        Place(link,hero,x0+(i-1)*step+shield+2,y+shield*.53,length,2)
        link:SetShown(placement~=nil and length>0)
        link:SetAlpha(placement and placement.credit>=i*placement.total/5 and .9 or .24)
    end
    for i,s in ipairs(sockets) do
        local x=x0+(i-1)*step;local fraction=placement and math.max(0,math.min(1,(placement.credit-(i-1)*placement.total/5)/(placement.total/5))) or 0
        Place(s.base,hero,x,y,shield,shield);s.base:SetShown(placement~=nil)
        if fraction>0 then
            Place(s.fill,hero,x,y+shield*(1-fraction),shield,shield*fraction);s.fill:SetTexCoord(0,.5,1-fraction,1);s.fill:Show()
            local old=lastCredit and math.max(0,math.min(1,(lastCredit-(i-1)*placement.total/5)/(placement.total/5))) or fraction
            if fraction>old then M.Stop(s.fill,.2);M.Fade(s.fill,1,.28)
            elseif fraction~=old or lastCredit==nil then M.Stop(s.fill,1) end
        else M.Stop(s.fill,1);s.fill:Hide() end
    end
    Place(plate,hero,center-plateW/2,y+shield+4,plateW,plateH);plate:SetShown(placement~=nil)
    Place(rivals,hero,center-plateW/2+12,y+shield+plateH+7,plateW-12,18)
    Place(rivalsIcon,hero,center-plateW/2-4,y+shield+plateH+7,20,16)
    rivals:SetShown(placement~=nil);rivalsIcon:SetShown(placement~=nil)
    if placement then
        Set(placementText,"%s placement matches",nil,"format",CreditText(placement))
        Set(rivals,"Rematches may count less",nil,"source")
    end
    lastCredit=placement and placement.credit or nil
    ratingLabel:SetShown(showRating);rating:SetShown(showRating);progressText:SetShown(showRating);progressFill:SetShown(showRating)
    if showRating then
        Place(ratingLabel,hero,center-plateW/2,y,plateW,g.ratingLabelH)
        Place(rating,hero,center-plateW/2,g.ratingY,plateW,g.ratingH);Set(rating,Number(p and p.rating))
        local rp=p and ns.SeasonRules.RankProgress(p.rating,p.rank)
        local fraction=rp and rp.fraction or (currentSlot==6 and 1 or 0)
        Place(rail,hero,center-plateW/2,g.railY,plateW,7)
        Place(progressFill,hero,center-plateW/2,g.railY,math.max(1,plateW*fraction),7);progressFill:SetShown(fraction>0)
        Place(progressText,hero,center-plateW/2,g.progressY,plateW,g.progressH)
        if rp then Set(progressText,"Next: %s  •  %d rating needed",nil,"format",RankLabel(ns.SeasonRules.Rank(rp.nextRating,ns.SeasonRules.PLACEMENT_CREDIT,ns.SeasonRules.MIN_RIVALS)),rp.remaining)
        else Set(progressText,currentSlot==6 and "Highest rank reached" or "No active season",nil,"source") end
        if S.ConstrainText then S.ConstrainText(progressText,plateW,g.progressH,8) end
        if hall.PaintMotion then hall.PaintMotion(d,p,latest,fraction,plateW,rp) end
    elseif hall.PaintMotion then
        hall.PaintMotion(d,p,nil)
    end
end
local function RenderSeason(d,p,w,g)
    Place(season,hall,0,g.seasonY,g.leftW,g.seasonH);season.Layout()
    local bw,bh=season.Body:GetWidth(),season.Body:GetHeight()
    local hasSeason=d.current>0 and type(d.epoch)=="number" and type(d.asOf)=="number"
    seasonEmpty:SetShown(not hasSeason);seasonEmptyIcon:SetShown(not hasSeason)
    Place(seasonEmptyIcon,season.Body,4,math.max(0,(bh-20)/2),20,20)
    Place(seasonEmpty,season.Body,32,0,math.max(1,bw-34),bh)
    Set(seasonEmpty,d.peerReason=="rebuilding" and "Calculating results..." or d.storageReason and "Local history unavailable" or d.peerReason=="schedule_mismatch" and "Ranked history belongs to another calendar" or "Ranked seasons not active",nil,"source")
    if S.ConstrainText then S.ConstrainText(seasonEmpty,math.max(1,bw-34),bh,8) end
    for i,row in ipairs(seasonRows) do row.f:SetShown(hasSeason);if hasSeason then FitRow(row,season.Body,0,(i-1)*bh/3,bw,bh/3,i==3) end end
    if hasSeason then
        Set(seasonRows[1].value,"Season %d",C.text,"format",d.current)
        Set(seasonRows[2].value,"Active",GREEN,"source")
        local remain=math.max(0,d.epoch+d.current*ns.SeasonRules.DURATION-d.asOf)
        Set(seasonRows[3].value,"%dd %dh",C.text,"format",math.floor(remain/86400),math.floor(remain%86400/3600))
    end
    Place(stats,hall,w-g.rightW,g.statsY,g.rightW,g.statsH);stats.Layout()
    local sw,sth=stats.Body:GetWidth(),stats.Body:GetHeight()
    for i,row in ipairs(statRows) do FitRow(row,stats.Body,0,(i-1)*sth/5,sw,sth/5,i==5) end
    local st=(d.scope=="LOCAL" and d.personal or p and p.stats) or {}
    Set(statRows[1].value,st.wins,GREEN);Set(statRows[2].value,st.losses,RED)
    Set(statRows[3].value,Rate(st.winRate),C.text)
    local streak=st.signedStreak or st.currentStreak
    Set(statRows[4].value,Streak(streak),streak and streak<0 and RED or C.text)
    Set(statRows[5].value,Number(p and p.rank and not p.rank.provisional and p.peakRating),C.text)
end
local function RenderBottom(d,w,g,currentSlot)
    Place(recent,hall,0,g.bottomY,g.recentW,g.bottomH);recent.Layout()
    Place(ladder,hall,g.recentW+g.gap,g.bottomY,w-g.recentW-g.gap,g.bottomH);ladder.Layout()
    Place(historyLink,recent,g.recentW-104,8,92,math.min(23,recent.HeaderHeight-9))
    local rw,rh=recent.Body:GetWidth(),recent.Body:GetHeight();local rowH=rh/5
    local matches=d.matches or {};local visible=#matches>0
    emptyArt:SetShown(not visible);empty:SetShown(not visible)
    Set(empty,d.storageReason and "Local history unavailable" or "No recorded duels",nil,"source")
    for i,row in ipairs(rows) do
        local item=matches[i];row.item=item;row:SetShown(item~=nil);row:EnableMouse(item~=nil)
        if item then
            Place(row,recent.Body,0,(i-1)*rowH,rw,rowH)
            Identity(row,item.identity,item.peer);FitIdentity(row,2,rw*.43,rowH,true,math.max(1,rowH-2))
            local result,color=Outcome(item.outcome)
            if item.outcome=="won" then result=L("Victory") elseif item.outcome=="lost" then result=L("Defeat") end
            Place(row.cols[1],row,rw*.43,0,rw*.20,rowH);Set(row.cols[1],result,color)
            Place(row.cols[2],row,rw*.63,0,rw*.21,rowH)
            local hasRating=item.confirmed and not item.placement and item.category=="Ranked" and item.after~=nil
            Set(row.cols[2],hasRating and (Number(item.after).." ("..Delta(item.delta)..")") or L(item.placement and "Placement" or item.category or "Unranked"),hasRating and (item.delta and item.delta>=0 and GREEN or RED) or C.muted)
            Place(row.cols[3],row,rw*.84,0,rw*.16,rowH);Set(row.cols[3],RelativeTime(d,item),C.muted)
            if S.ConstrainText then S.ConstrainText(row.name,math.max(1,rw*.43-32),rowH,9);for j,col in ipairs(row.cols) do S.ConstrainText(col,rw*({.20,.21,.16})[j],rowH,8) end end
        end
    end
    local lw,lh=ladder.Body:GetWidth(),ladder.Body:GetHeight();local cellW=lw/#tierCells;local iconSize=math.min(cellW*.88,lh*.59,67);local iconY=math.max(1,(lh-iconSize-22)/2)
    for i,link in ipairs(ladderLinks) do
        local length=cellW-iconSize-4
        Place(link,ladder.Body,(i-.5)*cellW+iconSize/2+2,iconY+iconSize*.55,length,2)
        -- Future tiers are not connected by a bright line; earned links
        -- stop at the edge of each emblem even when it is translucent.
        link:SetShown(length>0 and (ranks[tierCells[i+1].tier.name] or 0)<=currentSlot)
    end
    for i,cell in ipairs(tierCells) do
        Place(cell.f,ladder.Body,(i-1)*cellW,iconY,cellW,iconSize+22)
        local slot=ranks[cell.tier.name] or 0;local active=slot==currentSlot
        S.PaintRankArt(cell.icon,slot,true,iconSize)
        if cell.icon.SetDesaturated then cell.icon:SetDesaturated(slot>currentSlot) end
        cell.icon:SetVertexColor(1,1,1,slot>currentSlot and .75 or 1)
        Place(cell.title,cell.f,0,iconSize+2,cellW,18);cell.title:SetTextColor(unpack(active and C.pale or C.text))
        if S.ConstrainText then S.ConstrainText(cell.title,cellW-2,18,8) end
        Place(cell.light,cell.f,cellW*.12,iconSize+19,cellW*.76,3);cell.light:SetShown(active)
    end
end
function hall.Render()
    local d=Data();if not d then return end
    local w,h=hall:GetWidth(),hall:GetHeight();if w<1 or h<1 then return end
    local p=d.view.ProfileSummary(d.me,d.current)
    if d.scope=="LOCAL" and not (d.duelLevel and d.duelLevel.meetsUnlockLevel) then p=nil end
    local rank=p and p.rank
    local currentSlot=ranks[rank and rank.name or "Unranked"] or 0
    local g=HallGeometry(w,h)
    RenderHero(d,p,rank,currentSlot,w,h,g)
    RenderSeason(d,p,w,g)
    RenderBottom(d,w,g,currentSlot)
    if hall.PaintScene then hall.PaintScene(d,p,currentSlot,w,g,rankScene:IsShown()) end
end
end -- Hall page scope
-- Leaderboard: native controls, bounded scroll and detail navigation.
local board=Page("standings","Leaderboard","Compete. Climb. Earn your rank.",-71)
local boardSeason,boardQuery,boardSort=3,"","rating"
local standing=Panel(board)
local standText=T(standing,"Your\nStanding",12,C.pale)
local standRank=Rank(standing,44,false,true)
local standName=Text(standing,17,C.pale)
local standMetrics=Metrics(standing,{"Rating","Rank"})
local boardChoice=Choice(board,Seasons(),3,function(v)boardSeason=v;board.Render(true)end)
board.filter="active"
board.activity=Choice(board,{{key="active",source="Active players"},{key="all",source="All players"}},"active",
    function(v)board.filter=v;board.Render(true)end)
if ns.Tooltips then ns.Tooltips.Bind(board.activity,function()
    return {title=L("Ranked activity"),detail=L("A clock appears after 15 days without a known Ranked duel. After 30 days, select All players to see that player.")}
end) end
local boardSearch=Search(board,"Search player or realm...",function(v)boardQuery=v:match("^%s*(.-)%s*$");board.Render(true)end)
local noSeason=T(board,"No active season",12,C.muted,"CENTER")
local boardHeader=Panel(board)
local boardHeaders={}
local sorts={"rating",false,"rating","rating","wins","winRate"}
for i,name in ipairs({"#","Player","Rank","Rating","W / L","Win rate"}) do
    local idx=i
    local b=CreateFrame("Button",nil,boardHeader);local t=T(b,name,13,C.text,"CENTER");t:SetAllPoints(b)
    if sorts[i] then
        b:SetScript("OnClick",function()boardSort=sorts[idx];board.Render(true)end)
        if ns.InterfaceAudio then ns.InterfaceAudio.Bind(b) end
    end
    boardHeaders[i]=b
end
local boardList=List(board,"board",37,function(item)OpenProfile(item.id)end)
local pinned=Row(board,"board",function(item)OpenProfile(item.id)end)
local boardNote=T(board,"Standings reflect known ranked duels.",11,C.muted)
boardList.Configure(function(offset,limit)
    local d=Data()
    local r=d.view.Leaderboard(boardSeason,offset,limit,boardQuery,boardSort,board.filter)
    if not r or r.total==0 then
        local reason=d.peerReason
        if reason=="rebuilding" then boardList.SetEmptyText("Calculating results...")
        elseif d.storageReason or reason and reason~="no_evidence" and reason~="season_unavailable" and reason~="disabled" then
            boardList.SetEmptyText("Leaderboard unavailable")
        elseif d.current==0 then boardList.SetEmptyText("No active season")
        elseif r and (r.knownRanked or 0)>0 and boardSeason==d.current and board.filter=="active" then
            boardList.SetEmptyText("No matching active players","Try All players to include older results.")
        elseif not r or (r.knownRanked or 0)>0 then boardList.SetEmptyText("No matching results")
        elseif boardSeason~=d.current then boardList.SetEmptyText("No ranked standings")
        else
            local progress=Placement(d,d.view.ProfileSummary(d.me,boardSeason),boardSeason)
            local detail
            if d.duelLevel and not d.duelLevel.meetsUnlockLevel then detail=L("Ranked unlocks at Duel Level 3")
            elseif progress then
                detail=F("%s placement matches",CreditText(progress)).."\n"..
                    L("Rematches may count less")
            end
            boardList.SetEmptyText("No players have placed yet.",detail)
        end
    end
    return r and r.rows or {},r and r.total or 0
end,function(row,item,w,h)
    BoardRow(row,item,w,h,boardSeason,Data().scope);row.Mark(item.id==Data().me)
end)
function board.Render(reset)
    local d=Data();if not d then return end
    local w,h=board:GetWidth(),board:GetHeight();local strip=w*.51
    Place(standing,board,0,58,strip,63)
    Place(standText,standing,9,11,76,40);Place(standRank,standing,85,8,42,42)
    local p=d.view.ProfileSummary(d.me,boardSeason)
    standRank.Paint(p and p.rank,p and p.rating,boardSeason,d.scope)
    local placement=Placement(d,p,boardSeason)
    Place(standName,standing,130,11,math.max(60,strip*.63-133),40)
    if placement then Set(standName,"Placement\n%s",nil,"format",CreditText(placement))
    else Set(standName,p and p.rank,nil,"rank") end
    FitMetrics(standMetrics,standing,strip*.64,3,strip*.36-2,57)
    local mine=d.view.BoardStanding and d.view.BoardStanding(boardSeason,board.filter)
    local pos=mine and mine.position or not d.view.BoardStanding and p and p.position
    Set(standMetrics[1].value,Number(p and p.rank and not p.rank.provisional and p.rating));Set(standMetrics[2].value,pos and "#"..pos or "—")
    local choiceW=math.min(142,w*.15)
    local current=d.current>0 and boardSeason==d.current
    local controls=w-strip-16
    board.activity:SetShown(current)
    if current then
        Place(boardChoice,board,strip+16,58,controls*.46-4,30)
        Place(board.activity,board,strip+20+controls*.46,58,controls*.54-4,30)
        Place(boardSearch,board,strip+16,93,controls,30)
    else
        Place(boardChoice,board,strip+16,75,choiceW,30);Place(boardSearch,board,strip+24+choiceW,75,w-strip-24-choiceW,30)
    end
    Place(noSeason,board,strip+16,75,choiceW,30)
    boardChoice:SetShown(d.current>0);noSeason:SetShown(d.current==0)
    Place(boardHeader,board,0,134,w-18,29);FitColumns(boardHeaders,boardHeader,w-18,29,boardWidths)
    Place(boardList,board,0,165,w,math.max(1,h-225))
    if reset then boardList.SetOffset(0) else boardList.Render() end
    if pos then
        local item=mine or {id=d.me,identity=p.identity,rank=p.rank,position=pos,rating=p.rating,wins=p.stats.wins,losses=p.stats.losses,winRate=p.stats.winRate}
        Place(pinned,board,0,h-57,w-18,39);BoardRow(pinned,item,w-18,39,boardSeason,d.scope);pinned.Mark(true);pinned:Show()
    else pinned:Hide() end
    local note=d.scope=="SIMULATED" and "Standings reflect known ranked duels."
        or "Based on shared Ranked results. Other players may see different standings."
    if d.scope=="LOCAL" and d.capacity then
        if d.capacity.ledger.state=="full" then note="Evidence limit reached; new competitive matches paused."
        elseif d.capacity.ledger.state=="near_capacity" then note="Competitive evidence is approaching its storage limit." end
    end
    Set(boardNote,note,nil,"source")
    Place(boardNote,board,1,h-16,w-4,16)
end
-- One movable sibling window, not a route or a replacement for the main page.
-- The same profile widgets are reused for every clicked player.
local card,profile,profileChoice,profileTabs
local profileSeason=3
local tournamentCard
local privateCard,privateUnsubscribe,privateExpiry
local privateTournament,privateWaiting,privateCached
local function ClearPrivateCard()
    privateCard=nil;privateTournament=nil;privateWaiting=nil;privateCached=nil
    if card then
        card.heldProfile=nil
        card.inspectionPreview=nil
    end
    if privateUnsubscribe then privateUnsubscribe();privateUnsubscribe=nil end
    if privateExpiry then privateExpiry:Cancel();privateExpiry=nil end
end
if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterDeferredUIRoot then
    ns.DiagnosticAudit.RegisterDeferredUIRoot("Competitive / Duelist Profile")
end
-- Use only an already observed GUID and a retained full character address.
-- No speculative name-to-realm routing, and no new identity store.
do
local retainedProfileIndex=setmetatable({},{__mode="k"})
function U.RetainedProfileIdentity(id,onlyPresence)
    local d=Data()
    if not d or d.scope~="LOCAL" or id==d.me or type(id)~="string" then return end
    -- Keep this lookup only for the lifetime of the existing data view.
    local index=retainedProfileIndex[d]
    if not index then
        index={identities={},observed={}}
        for _,m in ipairs(d.matches or {}) do
            local peer=m.peer
            if type(peer)=="string" and peer~=d.me and m.kind=="standard" then
                index.observed[peer]=true
                local v=m.identity
                if not index.identities[peer] and v and type(v.fullName)=="string" then
                    if (d.client=="retail" and (v.realm or v.fullName:find("-",1,true))) or
                        (d.client=="forever" and v.fullName:find(" ",1,true)) then
                        index.identities[peer]={guid=peer,fullName=v.fullName,realm=v.realm,name=v.name,class=v.class,faction=v.faction}
                    end
                end
            end
        end
        retainedProfileIndex[d]=index
    end
    if onlyPresence then return not d.storageReason and index.observed[id]==true end
    local v=index.identities[id] or d.identities and d.identities[id]
    if v and type(v.fullName)=="string" then return {guid=id,fullName=v.fullName,realm=v.realm,name=v.name,class=v.class,faction=v.faction} end
end
end -- retained profile address index
function U.CreateHistoryTogetherPane(profile)
    local f=Panel(profile,"profilePanel",11)
    f.title=T(f,"Your History Together",22,C.pale)
    f.caption=T(f,"Your recorded duels • Local history • UTC",12,C.muted)
    f.metrics=Metrics(f,{"Recorded duels","Wins","Losses","Win rate"})
    f.rule=Hair(f)
    f.note=T(f,"",13,C.muted,"CENTER")
    f.cards={}
    for i,name in ipairs({"First recorded duel","Most recent recorded duel"}) do
        local b=S.Action(f,"","footer",{plate="studioControl",text=C.pale,tooltip=false})
        b.label:Hide()
        b.heading=T(b,name,13,C.muted,"CENTER")
        b.date=T(b,"",19,C.pale,"CENTER")
        b.result=T(b,"",13,C.text,"CENTER")
        b:SetScript("OnClick",function()
            if b.record and U.OpenRecordedDuel then U.OpenRecordedDuel(b.record.id,b.record.peer) end
        end)
        f.cards[i]=b
    end
    function f.Paint(model,w,h)
        Place(f.title,f,16,8,w-32,29)
        Place(f.caption,f,16,39,w-32,19)
        local has=model.available and model.total>0
        for _,metric in ipairs(f.metrics) do metric:SetShown(has==true) end
        if has then
            FitMetrics(f.metrics,f,12,65,w-24,56)
            Set(f.metrics[1].value,model.total,C.pale);Set(f.metrics[2].value,model.wins,GREEN)
            Set(f.metrics[3].value,model.losses,RED);Set(f.metrics[4].value,Rate(model.rate),C.text)
        end
        f.rule:SetShown(has==true);Place(f.rule,f,14,126,w-28,1)
        local bw=(w-42)/2
        for i,b in ipairs(f.cards) do
            local record
            if i==1 then record=model.first else record=model.last end
            b.record=record;b:SetShown(has==true)
            Place(b,f,14+(i-1)*(bw+14),139,bw,math.max(76,math.min(108,h-178)))
            Place(b.heading,b,8,7,bw-16,20);Place(b.date,b,8,30,bw-16,24);Place(b.result,b,8,57,bw-16,18)
            Set(b.date,record and ns.HistoryRecap.Date(record) or L("Date unavailable"),C.pale)
            local label,color=Outcome(record and record.outcome)
            Set(b.result,record and label or L("No dated observation"),record and color or C.muted)
            b:SetEnabled(record~=nil)
        end
        local message=not model.available and L("Your local duel history is unavailable.") or model.total==0 and L("You haven't recorded any duels against this player yet.")
            or model.unknown>0 and F("%d unresolved outcome(s) excluded from win rate.",model.unknown) or L("Select a duel to open its exact Match History record.")
        Place(f.note,f,16,has and math.max(220,math.min(h-32,254)) or 92,w-32,24);Set(f.note,message,C.muted)
    end
    f:Hide()
    return f
end

-- Opponent statistics retain the existing header and scroll as one read-only
-- view. Remote aggregates and your own history never share a data source.
function U.CreateOpponentStatistics(profile)
    local viewport=CreateFrame("ScrollFrame",nil,profile)
    local body=CreateFrame("Frame",nil,viewport);body:SetSize(1,1);viewport:SetScrollChild(body)
    local offset,height,bar,identity=0,1,nil,nil
    local function Scroll(v)
        offset=math.max(0,math.min(v,math.max(0,height-viewport:GetHeight())))
        viewport:SetVerticalScroll(offset)
        if bar then bar:Refresh() end
    end
    viewport:EnableMouseWheel(true);viewport:SetScript("OnMouseWheel",function(_,d)Scroll(offset-d*42)end)
    bar=W.ScrollBar(viewport,function()return viewport:GetHeight(),height,offset end,Scroll,{})
    local summary=Panel(body,"profilePanel",11)
    local heading=T(summary,"Player Statistics",19,C.pale)
    local caption=T(summary,"",12,C.muted)
    local metrics=Metrics(summary,{"Recorded duels","Wins","Losses","Win rate","Unresolved"})
    local records=ns.PersonalRecordsUI and ns.PersonalRecordsUI.ProfileSkin and ns.PersonalRecordsUI.ProfileSkin.Surface(body,"major") or Panel(body,"profilePanel",11)
    local recordTitle=T(records,"Personal Records",19,C.pale)
    local recordNote=T(records,"Retained duels • Countdown included • UTC days",12,C.muted)
    local labels={"Current streak","Best win streak","Longest loss streak","Average duel","Shortest victory","Longest duel","Most wins in a day","Most duels in a day","Most wins vs one rival","Consecutive duel days"}
    local keys={"signedStreak","bestStreak","worstStreak","averageDuration","fastest","longest","dailyWins","dailyDuels","rival","days"}
    local rows={}
    for i,label in ipairs(labels) do
        local row=ns.PersonalRecordsUI and ns.PersonalRecordsUI.ProfileSkin and ns.PersonalRecordsUI.ProfileSkin.Surface(records,"card") or Panel(records,"profileMetrics",7)
        row.caption=T(row,label,13,C.pale);row.value=T(row,"—",19,C.pale,"RIGHT")
        rows[i]=row
    end
    local together=U.CreateHistoryTogetherPane(body)
    function viewport.Paint(id,stat,source,model,w)
        if identity~=id then identity=id;offset=0 end
        w=math.max(1,w-18);body:SetWidth(w)
        Place(summary,body,0,0,w,112)
        Place(heading,summary,14,7,w-28,24);Place(caption,summary,14,34,w-28,19)
        Set(caption,source)
        FitMetrics(metrics,summary,10,57,w-20,50)
        local values={stat.total,stat.wins,stat.losses,Rate(stat.winRate),stat.unknown}
        for i,m in ipairs(metrics) do Set(m.value,values[i],i==2 and GREEN or i==3 and RED or C.pale) end
        local details=stat.details or {}
        Place(records,body,0,120,w,264)
        Place(recordTitle,records,14,7,w-28,24);Place(recordNote,records,14,34,w-28,18)
        Set(recordNote,stat.details and "Peer-reported retained duels • Countdown included • UTC days" or "Detailed records not shared or unavailable.")
        local col=(w-32)/2
        for i,row in ipairs(rows) do
            local x=10+(i-1)%2*(col+12);local y=58+math.floor((i-1)/2)*39
            Place(row,records,x,y,col,34)
            Place(row.caption,row,8,2,col*.65-8,30);Place(row.value,row,col*.65,2,col*.35-8,30)
            local v=details[keys[i]]
            if i>=4 and i<=6 and v~=nil then v=ns.PersonalRecords.Format("longest",v)
            elseif i==1 and v~=nil then v=Streak(v) end
            Set(row.value,v)
            if S.ConstrainText then S.ConstrainText(row.caption,col*.65-8,30,9);S.ConstrainText(row.value,col*.35-8,30,10) end
        end
        Place(together,body,0,392,w,270);together:Show();together.Paint(model,w,270)
        height=668;body:SetHeight(height)
        if viewport.UpdateScrollChildRect then viewport:UpdateScrollChildRect() end
        Scroll(offset)
    end
    viewport:HookScript("OnHide",function()identity=nil;Scroll(0)end)
    viewport:Hide()
    return viewport
end

function U.LayoutProfileTabs(profile,profileTabs,w,own,isShared)
    local visibleCount=isShared and 2 or own and (ns.ChallengesUI and 7 or 6) or 4
    local tabIndex=0
    for i,button in ipairs(profileTabs.buttons) do
        if button:IsShown() then
            local step=w/visibleCount
            Place(button,profile,tabIndex*step,85,step-9,35)
            tabIndex=tabIndex+1
            local selected=profileTabs.names[i]==profileTabs.active
            if button.plate then button.plate:SetStyle(selected and "profileTabOn" or "profileTabOff") end
            button:SetAlpha(selected and 1 or .94)
        end
    end
end

-- Existing overview construction, independent of the profile lifecycle.
function U.InitializeProfileOverview(profile,card,profileView)
profileView.profileHero=Panel(profile,"profilePanel",13)
profileView.heroScene=profileView.profileHero:CreateTexture(nil,"BACKGROUND",nil,4)
profileView.heroScene:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileHero.png")
profileView.heroScene:SetAlpha(.82)
profileView.profileEmblem=Rank(profileView.profileHero,150,true,true)
profileView.profileName=Text(profileView.profileHero,32,C.pale)
profileView.rankStatus=S.Text(profileView.profileHero,"Rating status",13,C.pale,nil,"display")
Bind(profileView.rankStatus,"Rating status")
profileView.rankStatus:SetJustifyH("CENTER")
profileView.footerArt=profile:CreateTexture(nil,"BACKGROUND",nil,1)
profileView.footerArt:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileFooter.png")
profileView.footerArt:SetAlpha(.8)
profileView.identityIcon=ClassIcon(profileView.profileHero)
profileView.profileIdentity=Text(profileView.profileHero,14,C.text)
profileView.profileRealm=Text(profileView.profileHero,12,C.muted)
profileView.profileRank=Text(profileView.profileHero,22,C.pale,"CENTER")
profileView.profileRankCaption=Text(profileView.profileHero,12,C.muted,"CENTER")
profileChoice=Choice(profileView.profileHero,Seasons(),profileSeason,function(v)profileSeason=v;profile.Render()end,card)
profileChoice.SetValues(Seasons(),profileSeason)
profileView.profileStats=Panel(profile,"profileMetrics",9)
profileView.profileMetrics=Metrics(profileView.profileStats,{"Wins","Losses","Win Rate","Peak Rating","Current Streak","Best Streak"})
profileView.statsHeading=T(profile,"Player Statistics",16,C.pale)
profileView.statsHeading:Hide()
if S.ProfileMark then
    for i=1,3 do profileView.profileMetrics[i].profileIcon=S.ProfileMark(profileView.profileMetrics[i],i-1) end
end
profileView.profileGraphPanel,profileView.profileGraphTitle=Header(profile,"Rating Progression",nil,"profileGraph","profilePanel")
if S.ProfileMark then profileView.graphIcon=S.ProfileMark(profileView.profileGraphPanel,2) end
profileView.profileGraph=Graph(profileView.profileGraphPanel,card)
profileView.graphSummary=Panel(profileView.profileGraphPanel,"profileMetrics",9)
profileView.graphDivider=Hair(profileView.graphSummary)
profileView.profileGraphMetrics=Metrics(profileView.graphSummary,{"Peak Rating","This Season"})
if S.ProfileMark then
    for i,metric in ipairs(profileView.profileGraphMetrics) do
        metric.profileIcon=S.ProfileMark(metric,i+6)
    end
end
end

local function PaintProfileStats(profileView,stat,known,p)
    Set(profileView.profileMetrics[1].value,known and (stat.wins or 0) or nil,GREEN);Set(profileView.profileMetrics[2].value,known and (stat.losses or 0) or nil,RED)
    Set(profileView.profileMetrics[3].value,Rate(stat.winRate),C.text);Set(profileView.profileMetrics[4].value,Number(p.peakRating))
    local streak=stat.signedStreak or stat.currentStreak
    Set(profileView.profileMetrics[5].value,Streak(streak),streak and streak<0 and RED or GREEN);Set(profileView.profileMetrics[6].value,Streak(stat.bestStreak))
end
local function PaintSeasonRow(row,item,sw,widths,rh)
    local values={(ns.Localization and ns.Localization.Format or string.format)("Season %d",item.season),Number(item.rating),Number(item.peakRating),item.wins.." / "..item.losses,Rate(item.games>0 and item.wins/item.games or nil)}
    local xx=0
    for j,t in ipairs(row.cells) do local ww=(sw-20)*widths[j];Place(t,row,xx,0,ww,rh);Set(t,values[j],j==5 and GREEN or C.text);xx=xx+ww end
end
local function EnsureProfileShell()
    if card then return end
    -- Keep the approved shell and existing renderers together. Construction
    -- is entered only after an eligible player or tournament open request.
card=CreateFrame("Frame","DuelsReimaginedPlayerCard",UIParent)
-- Match the approved composition in logical coordinates, scaling down as
-- one window on smaller displays instead of crushing its portrait and cards.
card:SetSize(1136,724)
local fit=math.min(1,math.max(.25,(UIParent:GetWidth()-36)/1136),math.max(.25,(UIParent:GetHeight()-36)/724))
card:SetScale(fit)
card:SetPoint("CENTER",UIParent,"CENTER",70,12)
card:SetFrameStrata("FULLSCREEN_DIALOG")
card:SetToplevel(true);card:SetClampedToScreen(true);card:SetMovable(true);card:EnableMouse(true)
card:Hide()
S.Skin(card,C.window,{corner=11,edge=C.goldDim,shine=.08,shade=.08,rim=0})
S.Plate(card,"profileShell",{corner=27,center=false,layer="ARTWORK",sublevel=1})
-- All scenery and ornaments are separate, text-free source fragments.
local headerScene=card:CreateTexture(nil,"BACKGROUND",nil,4)
headerScene:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileHeader.png")
headerScene:SetPoint("TOPRIGHT",card,"TOPRIGHT",-8,-4);headerScene:SetSize(740,124)
profile=Page("profile","Duelist Profile","Character, progression, and dueling career",-35,card)
local titleCrest=profile:CreateTexture(nil,"ARTWORK",nil,2)
titleCrest:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileCrest.png")
Place(titleCrest,profile,14,0,85,85)
titleCrest:SetTexCoord(18/128,114/128,14/128,110/128)
ns.Chrome.Sharp(titleCrest)
local captionHost=profile.dataCaption:GetParent()
captionHost:ClearAllPoints();captionHost:SetPoint("TOPRIGHT",profile,"TOPRIGHT",-32,-51);captionHost:SetSize(190,22)
local drag=CreateFrame("Frame",nil,card)
drag:SetPoint("TOPLEFT",card,"TOPLEFT",12,-8);drag:SetPoint("TOPRIGHT",card,"TOPRIGHT",-46,-8);drag:SetHeight(64)
drag:SetFrameLevel(profile:GetFrameLevel()+6)
drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
drag:SetScript("OnDragStart",function() W.CloseChoices();card:StartMoving() end)
drag:SetScript("OnDragStop",function() card:StopMovingOrSizing() end)
local close=ns.Header.CreateCloseButton(card,true)
close:SetPoint("TOPRIGHT",card,"TOPRIGHT",-12,-12)
close:SetFrameLevel(profile:GetFrameLevel()+7)
close:SetScript("OnClick",function() card:Hide() end)
-- Blizzard closes every visible registered special frame. Temporarily replace
-- only our own main-window entry, restoring it on card close. No global hook
-- or keyboard capture; other addons' special-frame entries are untouched.
local mainSpecialIndex
local function RemoveSpecial(name)
    if type(UISpecialFrames)~="table" then return end
    for i=#UISpecialFrames,1,-1 do
        if UISpecialFrames[i]==name then table.remove(UISpecialFrames,i);return i end
    end
end
card:SetScript("OnEvent",function(self)self:Hide()end)
card:SetScript("OnShow",function()
    card:RegisterEvent("PLAYER_REGEN_DISABLED");card:RegisterEvent("PLAYER_ENTERING_WORLD")
    if ns.Feedback and ns.Feedback.HideDiscovery then ns.Feedback.HideDiscovery() end
    if type(UISpecialFrames)=="table" then
        mainSpecialIndex=RemoveSpecial("DuelsReimaginedWindow")
        if not mainSpecialIndex then mainSpecialIndex=false end
        table.insert(UISpecialFrames,"DuelsReimaginedPlayerCard")
    end
end)
card:SetScript("OnHide",function()
    card:UnregisterEvent("PLAYER_REGEN_DISABLED");card:UnregisterEvent("PLAYER_ENTERING_WORLD")
    card:StopMovingOrSizing();W.CloseChoices()
    if type(UISpecialFrames)=="table" then
        RemoveSpecial("DuelsReimaginedPlayerCard")
        if mainSpecialIndex then
            local exists=false
            for _,name in ipairs(UISpecialFrames) do if name=="DuelsReimaginedWindow" then exists=true end end
            if not exists then table.insert(UISpecialFrames,math.min(mainSpecialIndex,#UISpecialFrames+1),"DuelsReimaginedWindow") end
        end
    end
    mainSpecialIndex=nil
end)
local showcase=ns.PlayerShowcase.Create(profile,true)
-- Keep profile-owned handles together so render callbacks capture one
-- view instead of a separate upvalue for every frame and row pool.
local profileView={}
U.InitializeProfileOverview(profile,card,profileView)
profileView.seasonsPanel=Header(profile,"Season History")
-- Lazily allocate the one opponent-only history pane.
function profileView.EnsureTogether()
    if not profileView.together then profileView.together=U.CreateOpponentStatistics(profile) end
    return profileView.together
end
profileView.seasonRows={}
for i=1,3 do
    local row=CreateFrame("Button",nil,profileView.seasonsPanel)
    row.cells={}
    for j=1,5 do row.cells[j]=Text(row,12,C.text,"CENTER") end
    row.line=Hair(row);row.line:ClearAllPoints();row.line:SetPoint("BOTTOMLEFT",row,"BOTTOMLEFT");row.line:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT");row.line:SetHeight(1)
    local hover=S.Fill(row,C.selected);hover:SetAlpha(0);row.highlight=hover
    row:SetScript("OnEnter",function()M.Fade(hover,.35,.12)end);row:SetScript("OnLeave",function()M.Fade(hover,row.selected and .3 or 0,.12)end)
    W.PressFeedback(row,hover)
    row:SetScript("OnClick",function()if row.season then profileSeason=row.season;profileChoice.SetChoice(profileSeason);profile.Render()end end)
    profileView.seasonRows[i]=row
end
profileView.seasonHead={}
for i,x in ipairs({"Season","End Rating","Peak Rating","W / L","Win Rate"}) do profileView.seasonHead[i]=T(profileView.seasonsPanel,x,10,C.muted,"CENTER") end
profileView.tournamentDetails=Panel(profile)
profileView.tournamentDetails:Hide()
profileView.tournamentName=Text(profileView.tournamentDetails,28,C.pale)
profileView.tournamentInfo=Text(profileView.tournamentDetails,18,C.text)
profileView.tournamentInfo:SetWordWrap(true)
profileView.tournamentNotice=Text(profileView.tournamentDetails,16,C.muted)
profileView.tournamentNotice:SetWordWrap(true)
profileTabs={active="Overview",buttons={},names={"Overview","Statistics","Career","Challenges","Achievements","Titles","Collections"},careerMode="journey"}
profileTabs.titleText=Text(profileView.profileHero,15,C.gold)
-- Create expensive private tabs on their first visit, then keep the same
-- frame and callbacks for the rest of the session. Module availability is
-- independent of whether the tab has been constructed.
function profileTabs.Ensure(key)
    if key=="Challenges" then
        if not profileTabs.challenges and ns.ChallengesUI then profileTabs.challenges=ns.ChallengesUI.Create(profile) end
        return profileTabs.challenges
    elseif key=="Statistics" then
        if not profileTabs.records and ns.PersonalRecordsUI then
            profileTabs.records=ns.PersonalRecordsUI.Create(profile,function()profile.Render()end,function(id)return OpenProfile(id)end)
        end
        return profileTabs.records
    elseif key=="Career" then
        if Data() and Data().scope=="LOCAL" and ns.CareerMilestonesUI and not profileTabs.journey then
            profileTabs.journey=ns.CareerMilestonesUI.New(profile,function(item)
                if item.kind=="rank" then profileTabs.careerMode="rating";profile.Render()
                elseif item.recordID and U.OpenCareerDuel then U.OpenCareerDuel(item.recordID)
                elseif item.kind=="tournament" then card:Hide();Go("tournaments","champions")
                else card:Hide();Go("achievements","achievements") end
            end)
            profileTabs.careerSwitch=Action(profile,"Rating & Seasons",function()
                profileTabs.careerMode=profileTabs.careerMode=="journey" and "rating" or "journey";profile.Render()
            end)
        end
        return profileTabs.journey
    elseif key=="Titles" then
        if not profileTabs.titles then profileTabs.titles=ns.DuelistTitleUI.Create(profile,function()U.Refresh()end) end
        return profileTabs.titles
    elseif key=="Collections" then
        if not profileTabs.collections then
            profileTabs.collections=ns.DuelistCollectionsUI.Create(profile,{
                titles=function()profileTabs.active="Titles";profile.Render()end,
                changed=function()U.Refresh()end,
                preview=function(host,id,scope,info,appearance,category)
                    if category=="result" then showcase:Hide();showcase.Stop();return end
                    showcase.Reparent(host)
                    local _,aspect=ns.DuelistCollections.ShowcaseTextureFor(appearance and appearance.background,info and info.faction)
                    local w,h=host:GetWidth(),host:GetHeight()
                    -- Keep a portrait composition visible in the wide gallery preview.
                    if aspect==.5 and w>12 and h>44 then
                        local width=math.min(w,12+(h-44)*aspect)
                        Place(showcase,host,(w-width)/2,0,width,h)
                    else
                        showcase:ClearAllPoints();showcase:SetAllPoints(host)
                    end
                    showcase:Show();return showcase.Paint(id,scope,info,appearance)
                end,
            },card)
        end
        return profileTabs.collections
    end
end
profileView.profileAwards,profileView.awardTitle=Header(profile,"Achievement Showcase",nil,"profileGraph","profilePanel")
if S.ProfileMark then profileView.awardIcon=S.ProfileMark(profileView.profileAwards,3) end
profileTabs.showcasePanel=ns.AchievementShowcaseUI.Create(profileView.profileAwards,{
    profileLayout=true,
    edit=function()profileTabs.active="Achievements";profile.Render()end,
    cancel=function()profileTabs.active="Overview";profile.Render()end,
    browse=function()card:Hide();Go("achievements","achievements")end,
    customize=function()
        profileTabs.active="Overview"
        profile.Render()
        showcase.FocusModelToggle()
    end,
    changed=function()
        if ns.AchievementUI and ns.AchievementUI.RefreshShowcase then ns.AchievementUI.RefreshShowcase() end
    end,
})
for _,name in ipairs(profileTabs.names) do
    local key=name
    local button=S.Action(profile,key,"footer",{plate="profileTabOff",plateCorner=10,studioFeedback=true,fontSize=15,text=C.text,tooltip=false})
    Bind(button.label,key)
    button:SetScript("OnClick",function()
        if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click") end
        if profileTabs.active=="Career" and key~="Career" and profileTabs.journey then profileTabs.journey.Reset() end
        if key=="Career" and profileTabs.active~="Career" then profileTabs.careerMode="journey" end
        profileTabs.active=key;profile.Render()
    end)
    profileTabs.buttons[#profileTabs.buttons+1]=button
end
local function ProfileMode(isTournament,own)
    if (not own and (profileTabs.active=="Titles" or profileTabs.active=="Collections" or profileTabs.active=="Challenges")) or (profileTabs.active=="Challenges" and not ns.ChallengesUI) then profileTabs.active="Overview" end
    if not isTournament and own then profileTabs.Ensure(profileTabs.active) end
    local challenges=not isTournament and own and profileTabs.active=="Challenges" and profileTabs.challenges~=nil
    if profileTabs.challenges then profileTabs.challenges:SetShown(not not challenges) end
    local titles=not isTournament and own and profileTabs.active=="Titles"
    local collections=not isTournament and own and profileTabs.active=="Collections"
    local overview=not isTournament and profileTabs.active=="Overview"
    local stats=not isTournament and profileTabs.active=="Statistics"
    local career=not isTournament and profileTabs.active=="Career"
    profileTabs.journeyActive=career and own and Data() and Data().scope=="LOCAL" and profileTabs.journey~=nil and profileTabs.careerMode=="journey"
    if profileTabs.journey then profileTabs.journey:SetShown(not not profileTabs.journeyActive) end
    if profileTabs.careerSwitch then profileTabs.careerSwitch:SetShown(not not (career and own and Data() and Data().scope=="LOCAL")) end
    local awards=not isTournament and profileTabs.active=="Achievements"
    local records=stats and own and profileTabs.records
    if profileTabs.records then profileTabs.records:SetShown(not not records) end
    profileView.profileHero:SetShown(not isTournament and not titles and not collections and not challenges and not records and not profileTabs.journeyActive)
    if profileTabs.titles then profileTabs.titles:SetShown(not not titles) end
    if profileTabs.collections then profileTabs.collections:SetShown(not not collections) end
    if not collections then showcase.Reparent(profile);showcase:SetShown(overview or not not profileTabs.journeyActive) end
    local statsHost=records and records.Content or overview and profileView.profileHero or profile
    if profileView.profileStats:GetParent()~=statsHost then
        profileView.profileStats:SetParent(statsHost);profileView.profileStats:SetFrameLevel(statsHost:GetFrameLevel()+1)
    end
    profileView.profileStats:SetShown(overview or (stats and own))
    profileView.statsHeading:Hide()
    profileView.heroScene:SetShown(overview);profileView.rankStatus:SetShown(overview)
    profileView.footerArt:SetShown(overview)
    profileView.graphSummary:SetShown(overview)
    profileView.identityIcon:SetShown(overview)
    if showcase.SetProfileFrame then showcase.SetProfileFrame(overview or not not profileTabs.journeyActive) end
    profileView.profileGraphPanel:SetShown(overview or (career and not profileTabs.journeyActive))
    profileView.seasonsPanel:SetShown(career and not profileTabs.journeyActive)
    if profileView.together then profileView.together:SetShown(stats and not own and not isTournament) end
    profileView.profileAwards:SetShown(overview or awards)
    if not (overview or awards) then profileTabs.showcasePanel:Hide();profileTabs.showcasePanel.Reset() end
    profileView.tournamentDetails:SetShown(isTournament)
    for i,button in ipairs(profileTabs.buttons) do
        local key=profileTabs.names[i]
        button:SetShown(not isTournament and (own==true or (key~="Challenges" and key~="Titles" and key~="Collections")) and (key~="Challenges" or ns.ChallengesUI~=nil))
    end
end
local function PaintProfileAwards(d,own,w,h,value)
    local model=ns.AchievementShowcase.Model(own and (value or {scope=d.scope,storageReason="unavailable"}) or nil)
    local f=profileTabs.showcasePanel
    Place(f,profileView.profileAwards,0,0,w,h);f:Show()
    f.Paint(model,own,profileTabs.active=="Achievements",d.scope)
end
function profile.Render()
    ns.UIRefresh.Cancel("Profile layout")
    if not card:IsVisible() then return end
    if privateCard and not card.inspectionPreview and ns.CompetitivePreview.IsActive() then card:Hide();return end
    local shared
    profile.dataLabel:SetShown(tournamentCard~=nil or card.inspectionPreview~=nil or not privateCard and Data()~=nil and Data().scope=="SIMULATED")
    Set(profile.subtitle,"Character, progression, and dueling career",nil,"source")
    if privateCard then
        local snapshot
        if card.inspectionPreview then snapshot=card.inspectionPreview
        elseif card.heldProfile then snapshot={profile=card.heldProfile}
        else snapshot=ns.PublicProfile.Snapshot() end
        shared=snapshot.profile
        if not shared or shared.peer.guid~=privateCard then
            if not privateWaiting or not snapshot.enabled or not snapshot.peer or snapshot.peer.guid~=privateCard then card:Hide();return end
            -- Reuse the existing read-only details pane for loading and
            -- unavailable states; never fill missing data with fake stats.
            ProfileMode(true,false)
            local w,h=profile:GetWidth(),profile:GetHeight()
            Place(profileView.tournamentDetails,profile,0,133,w,math.max(150,h-133))
            Place(profileView.tournamentName,profileView.tournamentDetails,24,18,w-48,48);Set(profileView.tournamentName,snapshot.peer.route)
            Place(profileView.tournamentInfo,profileView.tournamentDetails,24,82,w-48,100)
            Set(profileView.tournamentInfo,snapshot.state=="checking" and "Requesting profile..." or "Profile unavailable",nil,"source")
            Place(profileView.tournamentNotice,profileView.tournamentDetails,24,200,w-48,100)
            Set(profileView.tournamentNotice,snapshot.state=="checking" and "Waiting for the player's addon to reply. You can change targets while waiting." or "No reply received. The player may be unavailable, using an incompatible version, or unable to reply.",nil,"source")
            return
        end
        if profileTabs.active~="Statistics" then profileTabs.active="Overview" end
    end
    ProfileMode(tournamentCard~=nil,not privateCard and not tournamentCard and Data()~=nil and profileId~=nil and profileId==Data().me)
    if privateCard then
        for i,button in ipairs(profileTabs.buttons) do local key=profileTabs.names[i];button:SetShown(key=="Overview" or key=="Statistics") end
    end
    if tournamentCard then
        local w,h=profile:GetWidth(),profile:GetHeight()
        Place(profileView.tournamentDetails,profile,0,58,w,math.max(150,h-58))
        Place(profileView.tournamentName,profileView.tournamentDetails,24,18,w-48,48)
        Set(profileView.tournamentName,tournamentCard.name)
        Place(profileView.tournamentInfo,profileView.tournamentDetails,24,82,w-48,150)
        Set(profileView.tournamentInfo,"Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed",nil,"format",tournamentCard.event,tostring(tournamentCard.level),ns.Localization and ns.Localization.Text(tournamentCard.status) or tournamentCard.status)
        Place(profileView.tournamentNotice,profileView.tournamentDetails,24,248,w-48,100)
        Set(profileView.tournamentNotice,(tournamentCard.scope=="PRIVATE_TEST" or tournamentCard.scope=="TOURNAMENT") and "Organizer-reported participant. Competitive rating, match history and statistics are not available." or "Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified.",nil,"source")
        Set(profile.dataCaption,tournamentCard.scope=="TOURNAMENT" and "TOURNAMENT PARTICIPANT" or tournamentCard.scope=="PRIVATE_TEST" and "PRIVATE TEST" or "LOCAL TEST",nil,"source")
        return
    end
    -- Shared appearance is deliberately not joined to competitive data.
    -- The empty display projection below is not a storage or replay record.
    local d=shared and {scope="PUBLIC_PROFILE",current=0,identities={}} or Data();if not d then return end
    if profile.dataLabel:IsShown() then Set(profile.dataCaption,"LOCAL TEST",nil,"source") end
    if shared and not card.inspectionPreview then
        -- An inspection is a received snapshot, not an always-live claim.
        Set(profile.subtitle,privateCached and "Last received profile" or "Profile at time of inspection",nil,"source")
    end
    local w,h=profile:GetWidth(),profile:GetHeight()
    local own=profileId~=nil and profileId==d.me
    local p=d.current>0 and d.view.Profile(profileId,profileSeason) or nil
    local hasProfile=p~=nil
    if not p then p={id=profileId,stats={},seasons={}} end
    if shared then
        p.rank,p.rating,p.peakRating,p.displaySeason=ns.PublicProfile.DisplayRank(shared)
    end
    local v=p.identity
    if own and d.scope=="LOCAL" and ns.Group.ReadCompetitiveIdentity then
        local identity=ns.Group.ReadCompetitiveIdentity("player")
        if identity and identity.guid==d.me then v=identity end
    end
    v=v or (d.identities and d.identities[profileId]) or U.RetainedProfileIdentity(profileId)
    if shared then
        local observed=not privateCached and ns.Group.ReadCompetitiveIdentity and ns.Group.ReadCompetitiveIdentity(card.inspectionPreview and "player" or "target")
        v=observed and observed.guid==shared.peer.guid and observed or {name=shared.peer.route,fullName=shared.peer.route}
    end
    -- The private records and challenge panes render their own evidence.
    -- Only evaluate cosmetic unlocks when a visible pane consumes them.
    local tab=profileTabs.active
    local needsTitles=own and tab~="Challenges" and (tab~="Statistics" or not profileTabs.records)
    local needsCollections=own and (tab=="Overview" or tab=="Collections" or profileTabs.journeyActive)
    local awards
    if needsTitles and ns.Achievements then local ok,result=pcall(ns.Achievements.Current,d);if ok then awards=result end end
    local titleModel=needsTitles and ns.DuelistTitles.Model(awards or {scope=d.scope,storageReason="unavailable"}) or nil
    local collectionModel=needsCollections and ns.DuelistCollections.Model(awards or {scope=d.scope,storageReason="unavailable"},titleModel) or nil
    local stat=(own and d.personal or shared and shared.stats or p.stats) or {}
    local known=(own and not d.storageReason) or (not own and (hasProfile or shared and shared.stats~=nil))
    local overview=profileTabs.active=="Overview"
    local side=(overview or profileTabs.journeyActive) and math.floor(w*.265) or 0
    local x=(overview or profileTabs.journeyActive) and side+12 or 0
    local width=w-x
    local top=133
    Place(profileView.footerArt,profile,math.max(0,w-490),h-48,490,48)
    U.LayoutProfileTabs(profile,profileTabs,w,own,privateCard~=nil)
    if profileTabs.active=="Challenges" and own and profileTabs.challenges then
        Place(profileTabs.challenges,profile,0,top,w,h-top)
        profileTabs.challenges.Paint(d,profileId,v,ns.PlayerShowcase.Specialization and ns.PlayerShowcase.Specialization(profileId,d.scope))
        return
    end
    if profileTabs.active=="Titles" and own then
        Place(profileTabs.titles,profile,0,top,w,h-top)
        profileTabs.titles.Paint(titleModel,profileId,v)
        return
    end
    if profileTabs.active=="Collections" and own then
        Place(profileTabs.collections,profile,0,top,w,h-top)
        profileTabs.collections.Paint(collectionModel,profileId,v)
        return
    end
    if overview or profileTabs.journeyActive then
        -- Both portrait tabs use the same shell bounds; only the right pane shifts.
        Place(showcase,profile,0,top,side,h-top-38)
        local appearance=collectionModel and {background=ns.DuelistCollections.Art("background",collectionModel.equipped.background),border=ns.DuelistCollections.Art("border",collectionModel.equipped.border),effect=ns.DuelistCollections.Art("effect",collectionModel.equipped.effect)}
        if shared then
            local a=shared.appearance
            appearance={background=ns.DuelistCollections.Art("background",a.background),
                border=ns.DuelistCollections.Art("border",a.border),effect=ns.DuelistCollections.Art("effect",a.effect)}
        end
        -- Only the already identified live target may supply a model.
        showcase.Paint(profileId,shared and not privateCached and "LOCAL" or d.scope,v,appearance,own)
    end
    if profileTabs.careerSwitch and profileTabs.careerSwitch:IsShown() then
        Set(profileTabs.careerSwitch.label,profileTabs.journeyActive and "Rating & Seasons" or "Duelist Journey",nil,"source")
        Place(profileTabs.careerSwitch,profile,w-142,top,142,24);top=top+29
    end
    if profileTabs.journeyActive then
        Place(profileTabs.journey,profile,x,top,width,h-top)
        profileTabs.journey.Paint(d,awards,width,h-top)
        return
    end
    local recordPane=own and profileTabs.active=="Statistics" and profileTabs.records
    local usable=h-top-44-24
    local heroH=recordPane and 62 or overview and math.max(144,math.min(196,math.floor(usable*.39))) or 112
    Place(profileView.profileHero,profile,x,top,width,heroH)
    w=width
    local rankW=overview and math.floor(w*.265) or math.min(150,w*.28)
    local icon=overview and math.min(heroH-14,math.floor(w*.22),164) or 72
    local iconX=overview and w-rankW-icon-6 or w-icon-14
    Place(profileView.heroScene,profileView.profileHero,math.max(12,iconX-200),3,220,math.min(137,heroH-6))
    Place(profileView.profileEmblem,profileView.profileHero,iconX,overview and (heroH-icon)/2 or 6,icon,icon)
    profileView.profileEmblem.Paint(p.rank,p.rating,shared and (p.displaySeason or 0) or profileSeason,card.inspectionPreview and "SIMULATED" or d.scope)
    profileView.profileEmblem:SetShown(not shared or overview and p.rank~=nil)
    local left=overview and 18 or 12
    local identityWidth=overview and math.max(60,iconX-left-8) or w-rankW-20
    if S.ResizeText then S.ResizeText(profileView.profileName,overview and 32 or 25) end
    Place(profileView.profileName,profileView.profileHero,left,8,identityWidth,32)
    Set(profileView.profileName,v and (d.scope=="LOCAL" and not v.realm and v.fullName or v.name) or "Unknown player")
    if S.ConstrainText then S.ConstrainText(profileView.profileName,identityWidth,32,14) end
    local race=ns.PlayerShowcase.Race(profileId,shared and not privateCached and "LOCAL" or d.scope)
    local spec=own and ns.PlayerShowcase.Specialization and ns.PlayerShowcase.Specialization(profileId,d.scope)
    local equipped=titleModel and titleModel.equipped and titleModel.byId[titleModel.equipped]
    if shared and shared.appearance.title then equipped={name=ns.DuelistTitles.Reward(shared.appearance.title)} end
    profileTabs.titleText:SetShown(not not equipped)
    Place(profileTabs.titleText,profileView.profileHero,left,37,identityWidth,20);Set(profileTabs.titleText,equipped and equipped.name or "")
    local identityY=equipped and 58 or 42
    local identityInset=overview and 29 or 0
    if overview then
        Place(profileView.identityIcon,profileView.profileHero,left,identityY-2,24,24)
        ns.PlayerShowcase.PaintPortrait(profileView.identityIcon,profileId,shared and not privateCached and "LOCAL" or d.scope,v)
    end
    Place(profileView.profileIdentity,profileView.profileHero,left+identityInset,identityY,math.max(1,identityWidth-identityInset),20)
    Set(profileView.profileIdentity,v and ((race and race.." " or "")..((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[v.class]) or (type(v.class)=="string" and v.class:sub(1,1)..v.class:sub(2):lower()) or "Unknown class")..(spec and ("  •  "..spec) or "").."  •  "..(v.faction or "Unknown faction")) or "Identity unavailable")
    Place(profileView.profileRealm,profileView.profileHero,overview and left or equipped and left+120 or left,overview and (equipped and 79 or 63) or equipped and 82 or 65,math.max(1,identityWidth-(not overview and equipped and 120 or 0)),18)
    local realm=v and v.realm
    if shared and shared.duelLevel then
        realm=F("Duel Level %d",shared.duelLevel)..(realm and "  •  "..realm or "")
    end
    Set(profileView.profileRealm,realm or "—")
    if S.ConstrainText then
        S.ConstrainText(profileView.profileIdentity,identityWidth-identityInset,20,9)
        S.ConstrainText(profileTabs.titleText,identityWidth,20,9)
        S.ConstrainText(profileView.profileRealm,identityWidth,18,9)
    end
    local rankX=w-rankW-8
    Place(profileView.rankStatus,profileView.profileHero,rankX,heroH*.20,rankW,20)
    if S.ResizeText then S.ResizeText(profileView.profileRank,overview and 25 or 22) end
    Place(profileView.profileRank,profileView.profileHero,rankX,overview and heroH*.36 or 64,rankW,overview and 30 or 22)
    if shared and not p.rank then Set(profileView.profileRank,"Rating unavailable",nil,"source") else Set(profileView.profileRank,p.rank,nil,"rank") end
    local placement=Placement(d,p,profileSeason)
    if placement then Set(profileView.profileRank,"Placement %s",nil,"format",CreditText(placement)) end
    Place(profileView.profileRankCaption,profileView.profileHero,rankX,overview and heroH*.58 or 86,rankW,overview and 20 or 16)
    if S.ConstrainText then
        S.ConstrainText(profileView.profileRank,rankW,overview and 30 or 22,12)
        S.ConstrainText(profileView.profileRankCaption,rankW,overview and 20 or 16,9)
    end
    if shared and shared.rating then Set(profileView.profileRankCaption,Number(p.rating).."  •  "..F("Season %d",shared.rating.season))
    elseif shared then Set(profileView.profileRankCaption,p.rank and "No active rating" or "Rating unavailable",nil,"source")
    elseif p.rating then Set(profileView.profileRankCaption,Number(p.rating)..(p.position and "  •  #"..p.position or ""))
    elseif placement then Set(profileView.profileRankCaption,"%d / %d rivals",nil,"format",placement.rivals,placement.required)
    else Set(profileView.profileRankCaption,"No active rating",nil,"source") end
    profileChoice:SetShown(profileTabs.active=="Career" and d.current>0)
    Place(profileChoice,profileView.profileHero,12,85,112,24)
    local statY=top+heroH+8

    local summaryWidth=recordPane and recordPane.ContentWidth(w) or overview and identityWidth or w
    Place(profileView.profileStats,recordPane and recordPane.Content or overview and profileView.profileHero or profile,overview and left or recordPane and 0 or x,overview and heroH-61 or recordPane and 70 or statY,summaryWidth,overview and 53 or 62)
    for i,metric in ipairs(profileView.profileMetrics) do
        metric:SetShown(not overview or i<=3)
        if metric.profileIcon then metric.profileIcon:SetShown(overview) end
    end
    if overview then FitMetrics({profileView.profileMetrics[1],profileView.profileMetrics[2],profileView.profileMetrics[3]},profileView.profileStats,2,0,summaryWidth-4,53)
    else FitMetrics(profileView.profileMetrics,profileView.profileStats,0,2,summaryWidth,58) end
    for i,metric in ipairs(profileView.profileMetrics) do
        local mw=overview and (summaryWidth-4)/3 or summaryWidth/6
        if overview and i<=3 then
            local glyph=math.min(32,mw*.28)
            if metric.profileIcon then Place(metric.profileIcon,metric,5,11,glyph,glyph) end
            Place(metric.caption,metric,glyph+8,4,mw-glyph-10,17)
            Place(metric.value,metric,glyph+8,20,mw-glyph-10,28)
            if S.ConstrainText then
                S.ConstrainText(metric.caption,mw-glyph-10,17,8)
                S.ConstrainText(metric.value,mw-glyph-10,28,10)
            end
        else
            Place(metric.caption,metric,1,4,mw-2,20)
            Place(metric.value,metric,1,25,mw-2,28)
            if S.ConstrainText and not overview then
                S.ConstrainText(metric.caption,mw-2,20,8)
                S.ConstrainText(metric.value,mw-2,28,10)
            end
        end
    end
    PaintProfileStats(profileView,stat,known,p)
    if recordPane then
        Place(recordPane,profile,0,top,w,h-top)
        recordPane.Paint(d,profileId,v,spec,p)
        return
    end
    if profileTabs.active=="Statistics" and not own then
        local localHistory=Data()
        if shared and not localHistory and ns.CompetitivePreview and ns.CompetitivePreview.Local then localHistory=ns.CompetitivePreview.Local() end
        local model=ns.Rivalries.HistoryTogether(not card.inspectionPreview and localHistory or nil,profileId)
        local pane=profileView.EnsureTogether()
        local source=card.inspectionPreview and "LOCAL TEST" or shared and (shared.stats and "Peer-reported totals • Not verified" or "No totals shared") or hasProfile and "Available ranked data • Locally observed" or "Player statistics unavailable"
        Place(pane,profile,0,statY,w,math.max(1,h-statY-8));pane:Show()
        pane.Paint(profileId,known and stat or {},source,model,w)
        return
    end
    local lowerH=math.max(122,math.min(177,h*.27))
    local graphY=statY
    local awardH=overview and math.max(104,math.min(132,math.floor(usable*.27))) or 118
    local graphH=math.max(100,h-graphY-(overview and awardH+44 or lowerH)-12)
    Place(profileView.profileGraphPanel,profile,x,graphY,w,graphH)
    if d.current>0 then Set(profileView.profileGraphTitle,"Rating Progression — Season %d",nil,"format",profileSeason)
    else Set(profileView.profileGraphTitle,"Rating Progression",nil,"source") end
    profileView.profileGraph:SetShown(not shared)
    profileView.graphDivider:SetShown(not shared)
    if shared then
        profileView.profileGraph.Paint({})
        Set(profileView.profileGraphTitle,"Rating status",nil,"source")
        profileView.profileGraphPanel:SetShown(shared.rating~=nil)
        if shared.rating then
            Place(profileView.graphSummary,profileView.profileGraphPanel,12,43,w-24,graphH-55)
            FitMetrics(profileView.profileGraphMetrics,profileView.graphSummary,6,6,w-36,math.max(1,graphH-67))
            for _,metric in ipairs(profileView.profileGraphMetrics) do
                metric:Show();metric.line:Hide()
                if metric.profileIcon then metric.profileIcon:Hide() end
                local mw=(w-36)/2
                metric.caption:SetJustifyH("CENTER");metric.value:SetJustifyH("CENTER")
                Place(metric.caption,metric,4,10,mw-8,20)
                Place(metric.value,metric,4,34,mw-8,32)
            end
            Set(profileView.profileGraphMetrics[1].value,Number(p.peakRating))
            Set(profileView.profileGraphMetrics[2].value,Number(p.rating))
        end
    else
    local graphSide=overview and math.floor(w*.255) or 0
    if profileView.graphIcon then
        Place(profileView.graphIcon,profileView.profileGraphPanel,10,7,26,26)
        Place(profileView.profileGraphTitle,profileView.profileGraphPanel,40,7,w-52,26)
    end
    if S.ResizeText then S.ResizeText(profileView.profileGraphTitle,19) end
    Place(profileView.profileGraph,profileView.profileGraphPanel,12,40,w-26-graphSide,graphH-46)
    Place(profileView.graphSummary,profileView.profileGraphPanel,w-graphSide-8,9,math.max(1,graphSide),graphH-18)
    Place(profileView.graphDivider,profileView.graphSummary,10,(graphH-18)/2,math.max(1,graphSide-20),1)
    profileView.graphDivider:SetAlpha(.38)
    for i,metric in ipairs(profileView.profileGraphMetrics) do
        metric:SetShown(overview);metric.line:Hide()
        if metric.profileIcon then metric.profileIcon:SetShown(overview) end
        local mh=(graphH-22)/2
        local mw=math.max(1,graphSide-8)
        Place(metric,profileView.graphSummary,4,2+(i-1)*mh,mw,mh)
        if overview then
            local glyph=math.min(24,mh*.40)
            if metric.profileIcon then Place(metric.profileIcon,metric,12,math.max(3,(mh-45)/2),glyph,glyph) end
            local tx=glyph+21
            metric.caption:SetJustifyH("LEFT");metric.value:SetJustifyH("LEFT")
            Place(metric.caption,metric,tx,math.max(2,(mh-44)/2),math.max(1,mw-tx-8),17)
            Place(metric.value,metric,tx,math.max(19,(mh-44)/2+18),math.max(1,mw-tx-8),26)
            if S.ConstrainText then S.ConstrainText(metric.caption,mw-tx-8,17,8) end
        end
    end
    Set(profileView.profileGraphMetrics[1].value,Number(p.peakRating));Set(profileView.profileGraphMetrics[2].value,Number(p.rating))
    if overview or profileTabs.active=="Career" then
        local points=d.current>0 and Points(profileId,profileSeason) or {}
        profileView.profileGraph.Paint(points)
        if profileView.profileGraphPanel.atmosphere then profileView.profileGraphPanel.atmosphere:SetPopulated(#points>0) end
    end
    end -- local rating chart only
    if shared then
        if profileView.graphIcon then
            Place(profileView.graphIcon,profileView.profileGraphPanel,10,7,26,26)
            Place(profileView.profileGraphTitle,profileView.profileGraphPanel,40,7,w-52,26)
        end
    end
    if overview or profileTabs.active=="Achievements" then
        local ay=overview and h-awardH-44 or statY
        if overview and shared and not shared.rating then ay=graphY end
        local ah=overview and awardH or h-ay
        Place(profileView.profileAwards,profile,x,ay,w,ah)
        if profileView.awardIcon then
            Place(profileView.awardIcon,profileView.profileAwards,10,6,28,28)
            Place(profileView.awardTitle,profileView.profileAwards,42,7,math.min(300,w*.48),24)
        end
        if S.ResizeText then S.ResizeText(profileView.awardTitle,19) end
        if shared then
            local f=profileTabs.showcasePanel
            Place(f,profileView.profileAwards,0,0,w,ah);f:Show()
            f.Paint(ns.AchievementShowcase.PeerModel(shared.appearance.pins),false,false,"PEER_REPORTED")
        else PaintProfileAwards(d,own,w,ah,awards) end
    end
    -- Only Career's rating view consumes the retained season rows.
    if profileView.seasonsPanel:IsVisible() then
        local lowerY=h-lowerH;local sw=w
        Place(profileView.seasonsPanel,profile,0,lowerY,sw,lowerH)
        local widths={.24,.20,.20,.18,.18};local x=10
        for i,t in ipairs(profileView.seasonHead) do Place(t,profileView.seasonsPanel,x,37,(sw-20)*widths[i],17);x=x+(sw-20)*widths[i] end
        local rh=math.max(20,math.min(32,(lowerH-58)/3))
        for i,row in ipairs(profileView.seasonRows) do
            local item=p.seasons[#p.seasons-i+1];row:SetShown(item~=nil)
            if item then
                row.season=item.season;row.selected=item.season==profileSeason
                row.highlight:SetAlpha(row.selected and .30 or 0);Place(row,profileView.seasonsPanel,10,55+(i-1)*rh,sw-20,rh)
                PaintSeasonRow(row,item,sw,widths,rh)
            end
        end
    end
end
card:HookScript("OnHide",function()
    ns.UIRefresh.Cancel("Profile layout")
    ClearPrivateCard();tournamentCard=nil;showcase.Stop();profileTabs.showcasePanel.Reset()
    if profileTabs.collections then profileTabs.collections.Reset() end
    if profileTabs.journey then profileTabs.journey.Reset() end
end)
ns.UIRefresh.Register("Profile layout",function()
    return card:IsVisible() and profile:IsVisible() and (preview~=nil or tournamentCard~=nil or privateCard~=nil)
end,function()profile.Render()end)
profile:SetScript("OnSizeChanged",function(self)
    if card:IsVisible() and self:IsVisible() then ns.UIRefresh.Request("Profile layout") end
end)
if ns.Client and ns.Client.IsRetail and ns.Client.IsRetail() then
    card:HookScript("OnShow",function()profile:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")end)
    card:HookScript("OnHide",function()profile:UnregisterEvent("PLAYER_SPECIALIZATION_CHANGED")end)
    profile:SetScript("OnEvent",function(_,event,unit)
        if event=="PLAYER_SPECIALIZATION_CHANGED" and (not issecretvalue or not issecretvalue(unit)) and unit=="player" and card:IsShown() and preview and not tournamentCard then profile.Render() end
    end)
end
    if ns.Controller then ns.Controller.RegisterWindow(card) end
end
ns.Window.frame:HookScript("OnHide",function()if card and (tournamentCard or privateTournament or ns.CompetitivePreview.IsActive()) then card:Hide() end end)
function U.ClosePlayerCard()if card then card:Hide() end end
function U.IsPlayerCardOpen()return card~=nil and card:IsShown() or false end
function U.StepProfileTab(direction)
    if not U.IsPlayerCardOpen() or (direction~=1 and direction~=-1) then return false end
    local count=#profileTabs.buttons
    for i,name in ipairs(profileTabs.names) do
        if name==profileTabs.active then
            for j=1,count-1 do
                local b=profileTabs.buttons[((i-1+direction*j)%count)+1]
                if b:IsVisible() and b:IsEnabled() then b:Click("LeftButton");return true end
            end
            break
        end
    end
    return false
end
local function HasPrivateReceipt(id)
    local owner=ns.PublicProfile
    return id~=nil and owner and owner.HasReceipt and not ns.CompetitivePreview.IsActive()
        and (not preview or preview.scope~="SIMULATED")
        and C_Timer and C_Timer.NewTimer and owner.HasReceipt(id)==true or false
end
local function HasCachedProfile(id)
    local owner=ns.PublicProfile
    return id~=nil and owner and owner.HasCached and not ns.CompetitivePreview.IsActive()
        and (not preview or preview.scope~="SIMULATED")
        and C_Timer and C_Timer.NewTimer and owner.HasCached(id)==true or false
end
local function CanRequestPrivate(id,observed)
    local owner=ns.PublicProfile
    return id~=nil and owner and owner.CanRequest and not ns.CompetitivePreview.IsActive()
        and (not preview or preview.scope~="SIMULATED")
        and C_Timer and C_Timer.NewTimer and owner.CanRequest(id,observed or U.RetainedProfileIdentity(id))==true or false
end
local function CanOpenLocalProfile(id)
    if not preview or not id then return false end
    return id==preview.me or (preview.current>0 and (preview.view.ProfileSummary(id,preview.current)~=nil or preview.view.ProfileSummary(id,boardSeason)~=nil))
        or U.RetainedProfileIdentity(id,true)==true
end
function U.CanOpenPlayerCard(id)
    return HasPrivateReceipt(id) or CanRequestPrivate(id) or HasCachedProfile(id) or CanOpenLocalProfile(id)
end
OpenProfile=function(id)
    -- The local player's profile is always a main-window destination.
    if preview and id==preview.me then return U.OpenMyProfile() end
    -- Only explicit clicks reach this path. List eligibility and paint
    -- never send requests. The observed or retained full address gates delivery.
    if HasPrivateReceipt(id) and U.OpenPrivateProfile(id) then return true end
    if CanRequestPrivate(id) and U.RequestPrivateProfile(id) then return true end
    if HasCachedProfile(id) and U.OpenCachedProfile(id) then return true end
    if not CanOpenLocalProfile(id) then return false end
    EnsureProfileShell()
    W.CloseChoices()
    ClearPrivateCard();tournamentCard=nil
    profileTabs.active="Overview";profileTabs.careerMode="journey"
    if profileTabs.journey then profileTabs.journey.Reset() end
    if profileTabs.records then profileTabs.records.Reset() end
    if profileTabs.titles then profileTabs.titles.Reset() end
    if profileTabs.collections then profileTabs.collections.Reset() end
    profileTabs.showcasePanel.Reset()
    profileId=id
    profileSeason=active=="standings" and boardSeason or active=="overview" and preview.current or profileSeason
    profileChoice.SetChoice(profileSeason)
    -- Preserve the dragged position; only scale down on small screens.
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    card:SetScale(math.max(.4,math.min(1,(width-24)/800,(height-24)/590)))
    profile:Show()
    card:Show();card:Raise()
    profile.Render()
    return true
end
U.OpenPlayerCard=OpenProfile
local function ValidReceipt(snapshot,expectedId)
    return ns.PublicProfile.ValidReceipt(snapshot,expectedId)
end
local function ShowPrivate(owner,id,snapshot,waiting,inspectionPreview)
    EnsureProfileShell()
    if card:IsShown() then card:Hide() end
    W.CloseChoices();tournamentCard=nil
    profileId=id;privateCard=id;privateWaiting=waiting;privateCached=snapshot.cached==true;profileTabs.active="Overview"
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    card:SetScale(math.max(.4,math.min(1,(width-24)/800,(height-24)/590)))
    -- Independent card owns its visible snapshot; shell OnShow/OnHide
    -- own combat/world safety for every standalone profile route.
    if inspectionPreview then
        card.inspectionPreview=snapshot
        profile:Show();card:Show();card:Raise();profile.Render()
        return card:IsShown()
    end
    local function Update(nextSnapshot)
        if privateCard~=id or not card:IsShown() then return end
        if privateExpiry then privateExpiry:Cancel();privateExpiry=nil end
        if privateCached and not ValidReceipt(nextSnapshot,id) then nextSnapshot=owner.Cached(id) or nextSnapshot end
        local shared=ValidReceipt(nextSnapshot,id)
        -- A failed refresh may show the last accepted appearance, never
        -- claim that a private or nonresponding player is definitely offline.
        if not shared and privateWaiting and nextSnapshot.state~="checking" and owner.Cached then
            local previous=owner.Cached(id)
            if previous and ValidReceipt(previous,id) then
                nextSnapshot=previous;shared=previous.profile;privateCached=true
            end
        end
        -- On timeout, keep any actual locally recorded relationship usable.
        -- Never imply a silent player lacks the addon.
        if not shared and privateWaiting and nextSnapshot.state~="checking" and U.RetainedProfileIdentity(id,true) then
            ClearPrivateCard()
            profileTabs.active="Statistics";profile.Render();return
        end
        local delay
        if shared then
            privateWaiting=nil;privateCached=nextSnapshot.cached==true
            -- Hold only this detached, validated view until the card closes.
            -- Receipt/cache expiration still gates new opens and requests.
            card.heldProfile=shared
        elseif card.heldProfile then
            -- Expiry or a different request cannot close or retarget this view.
        elseif privateWaiting and nextSnapshot.enabled and nextSnapshot.peer and nextSnapshot.peer.guid==id then
            delay=nextSnapshot.state=="checking" and nextSnapshot.waitRemaining or nil
        else card:Hide();return end
        if delay and delay>0 then
            local handle
            handle=C_Timer.NewTimer(delay+.05,function()
                if privateExpiry~=handle or privateCard~=id then return end
                Update(owner.Snapshot())
            end)
            privateExpiry=handle
        end
        profile.Render()
    end
    privateUnsubscribe=owner.Subscribe(Update)
    profile:Show();card:Show();card:Raise()
    Update(snapshot)
    return card:IsShown()
end
function U.OpenInspectionPreview()
    local owner=ns.PublicProfile
    if not owner or not owner.InspectionPreview then return false end
    local snapshot=owner.InspectionPreview()
    local shared=snapshot and ValidReceipt(snapshot)
    if not shared then return false end
    return ShowPrivate(nil,shared.peer.guid,snapshot,false,true)
end
function U.OpenPrivateProfile(expectedId)
    local owner=ns.PublicProfile
    if not owner or ns.CompetitivePreview.IsActive() or not C_Timer or not C_Timer.NewTimer then return false end
    local snapshot=owner.Snapshot()
    local shared=ValidReceipt(snapshot,expectedId)
    if not shared then return false end
    return ShowPrivate(owner,shared.peer.guid,snapshot,false)
end
function U.OpenCachedProfile(expectedId)
    local owner=ns.PublicProfile
    if not owner or not owner.Cached or ns.CompetitivePreview.IsActive()
        or not C_Timer or not C_Timer.NewTimer then return false end
    local snapshot=owner.Cached(expectedId)
    if not snapshot or snapshot.cached~=true then return false end
    local shared=ValidReceipt(snapshot,expectedId)
    if not shared then return false end
    return ShowPrivate(owner,shared.peer.guid,snapshot,false)
end
function U.RequestPrivateProfile(id,observed)
    if not CanRequestPrivate(id,observed) then return false end
    local owner=ns.PublicProfile
    if not owner.RequestFor then return false end
    local ok,why
    if observed then ok,why=owner.RequestFor(id,observed)
    else ok,why=owner.RequestFor(id,U.RetainedProfileIdentity(id)) end
    if not ok and why=="Please wait before sending again." then
        if HasCachedProfile(id) then return U.OpenCachedProfile(id) end
        if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
            DEFAULT_CHAT_FRAME:AddMessage(L("Please wait before sending again."))
            return true
        end
        return false
    end
    local snapshot=owner.Snapshot()
    if ValidReceipt(snapshot,id) then return ShowPrivate(owner,id,snapshot,false) end
    if not snapshot.enabled or not snapshot.peer or snapshot.peer.guid~=id then return false end
    return ShowPrivate(owner,id,snapshot,true)
end
function U.OpenRivalry(id)
    local d=Data();if not d or not id or not d.me then return false end
    local model=ns.Rivalries.Evaluate(d,"All Duels")
    if not model.byId[id] or not ns.PersonalRecordsUI or not U.OpenMyProfile("Statistics",nil,id) then return false end
    if d.scope=="LOCAL" and ns.Feedback and ns.Feedback.Acknowledge then ns.Feedback.Acknowledge("profile-rivalries-v1") end
    return true
end
function U.OpenTournamentPlayerCard(member,event,scope)
    -- Simulation IDs must never resolve to competitive fixture or real IDs.
    if (scope~="SIMULATED" and scope~="PRIVATE_TEST" and scope~="TOURNAMENT") or type(member)~="table" or type(member.name)~="string" then return false end
    if scope=="TOURNAMENT" and ((HasPrivateReceipt(member.guid) and U.OpenPrivateProfile(member.guid))
        or (CanRequestPrivate(member.guid) and U.RequestPrivateProfile(member.guid) and privateCard==member.guid)
        or (HasCachedProfile(member.guid) and U.OpenCachedProfile(member.guid))) then
        privateTournament=true;return true
    end
    EnsureProfileShell()
    W.CloseChoices()
    ClearPrivateCard()
    tournamentCard={name=member.name,scope=scope,event=event or (scope=="TOURNAMENT" and "Tournament" or scope=="PRIVATE_TEST" and "Private test" or "Local test"),level=tostring(member.level or "Unknown"),
        status=member.checkedIn and "Checked in" or "Registered"}
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    card:SetScale(math.max(.4,math.min(1,(width-24)/800,(height-24)/590)))
    profile:Show();card:Show();card:Raise();profile.Render()
    return true
end
function U.CloseTournamentPlayerCard()
    if tournamentCard or privateTournament then card:Hide();tournamentCard=nil end
end
-- Private history: display local observations, join only confirmed replay IDs.
local history=Page("history","Match History","Your dueling journey, one match at a time.",-71)
local historyState={query="",kind="All duels",outcome="All outcomes",class="All classes",period="All time",sort="recent",ascending=false,encounters=true}
local expandedId
local historyStats=Panel(history)
local historyIcon=ns.Chrome.Icon(historyStats,"Hall")
local historyMetrics=Metrics(historyStats,{"Total duels","Wins","Losses","Win rate"})
local historySearch=Search(history,"Search opponent or realm...",function(v)historyState.query=v;history.Render(true)end)
local function Values(list)local out={};for _,v in ipairs(list)do out[#out+1]={key=v,label=v,source=v}end;return out end
local typeChoice=Choice(history,Values({"All duels","Ranked","Unranked","Rating capped","Pending","Disputed","Unconfirmed"}),"All duels",function(v)historyState.kind=v;expandedId=nil;history.Render(true)end)
local outcomeChoice=Choice(history,Values({"All outcomes","Win","Loss","Fled","Opponent fled","Unknown"}),"All outcomes",function(v)historyState.outcome=v;expandedId=nil;history.Render(true)end)
historyState.classValues={{key="All classes",label="All classes",source="All classes"}}
for _,row in ipairs(ns.ClassMatchups.Roster(ns.Client.Kind())) do
    historyState.classValues[#historyState.classValues+1]={key=row.class,label=(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[row.class]) or row.name}
end
historyState.classValues[#historyState.classValues+1]={key="Unknown class",label="Unknown class",source="Unknown class"}
historyState.classChoice=Choice(history,historyState.classValues,"All classes",function(v)historyState.class=v;expandedId=nil;history.Render(true)end)
historyState.dateChoice=S.Action(history,"Jump to date","footer",{plate="studioControl",text=C.pale,fontSize=13,minimumFont=9,refitOnText=true,tooltip=false})
Bind(historyState.dateChoice.label,"Jump to date")
historyState.dateChoice:SetScript("OnClick",function()historyState.OpenCalendar()end)
function historyState.dateChoice.SetChoice(period)
    local label=historyState.day and ns.HistoryRecap.DayLabel(historyState.day)
    if label then Set(historyState.dateChoice.label,label) else Bind(historyState.dateChoice.label,period=="All time" and "Jump to date" or period) end
end
function historyState.CalendarModel(d)
    if not d or d.scope~="LOCAL" or d.storageReason then return nil end
    local H=ns.HistoryRecap
    local rows
    if historyState.mode=="sessions" then
        rows=H.SessionGroups(d.matches)
    elseif historyState.mode=="showdowns" then
        rows=H.ShowdownRows(d,ns.CompetitiveStorage.ReadShowdownHistory())
    else
        rows=H.Filter(d,{query=historyState.query,kind=historyState.kind,outcome=historyState.outcome,class=historyState.class})
    end
    return H.RecordedCalendar(d,rows,historyState.day)
end
function historyState.OpenCalendar()
    local model=historyState.CalendarModel(Data())
    if not model then
        if ns.Feedback then ns.Feedback.Toast("Recorded dates unavailable",historyState.dateChoice) end
        return false
    end
    local mode=historyState.mode
    return W.OpenRecordedDateCalendar(historyState.dateChoice,model,function(day,period)
        if not history:IsVisible() or historyState.mode~=mode then return end
        local current=historyState.CalendarModel(Data())
        if not current or day~=nil and not current.counts[day] then return end
        historyState.day=day;historyState.period=period or "All time"
        historyState.sessionID=nil;historyState.showdownID=nil;historyState.revealID=nil
        historyState.openGroup=nil;expandedId=nil
        historyState.dateChoice.SetChoice(historyState.period)
        history.Render(true)
    end)
end
if ns.Tooltips then ns.Tooltips.Bind(historyState.dateChoice,function()return {title=L("Jump to date"),
    detail=L("Find a recorded UTC day or select a date range. Existing filters remain in effect.")}end) end
local historyHeader=Panel(history)
local historyHeaders={}
local historySorts={"opponent","category","outcome","duration","delta","time"}
for i,name in ipairs({"Opponent","Type","Outcome","Elapsed","Rating change","Date (UTC)"}) do
    local key=historySorts[i]
    local b=CreateFrame("Button",nil,historyHeader);local t=T(b,name,13,C.pale,"CENTER");t:SetAllPoints(b)
    b:SetScript("OnClick",function()if historyState.sort==key then historyState.ascending=not historyState.ascending else historyState.sort=key;historyState.ascending=false end;history.Render(true)end)
    if ns.InterfaceAudio then ns.InterfaceAudio.Bind(b) end
    historyHeaders[i]=b
end
historyState.mode="encounters";historyState.tabs={}
if ns.LivingSurfaces and ns.LivingSurfaces.TabRail then historyState.rail=ns.LivingSurfaces.TabRail(history) end
for i,entry in ipairs({{"duels","Individual Duels"},{"encounters","Encounters"},{"sessions","Sessions"},{"showdowns","Showdowns"}}) do
    local key=entry[1]
    historyState.tabs[i]=S.Action(history,entry[2],"footer",{plate="studioControl",text=C.pale,tooltip=false})
    Bind(historyState.tabs[i].label,entry[2])
    historyState.tabs[i]:SetScript("OnClick",function()
        if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click") end
        W.CloseChoices()
        historyState.mode=key;historyState.encounters=key=="encounters" or key=="sessions"
        historyState.sessionID=nil;historyState.showdownID=nil;historyState.revealID=nil;historyState.openGroup=nil;expandedId=nil;history.Render(true)
    end)
end

local historyList=ns.HistoryScroll.Create(history,38,function(parent,click)return Row(parent,"history",click)end,function(item)
    if item.encounter then
        historyState.openGroup=historyState.openGroup~=item.id and item.id or nil
        expandedId=nil;history.Render(false);return
    end
    if expandedId==item.id then expandedId=nil;history.Render(false,nil,true)
    else expandedId=item.id;history.Render(false,item.id,true) end
end,Place)
local detail=ns.HistoryRecapUI.Create(historyList.DetailParent,{profile=OpenProfile,rival=U.OpenRivalry})
detail.BindWheel(historyList.Wheel)
local function MatchExplanation(item)
    local explanations={
        practice_selected="Unranked duel. No rating or placement credit.",
        practice_agreed="Unranked agreed before countdown. No rating or placement credit.",
        native_unranked="Native duel invitation. Ranked challenges start in the Duel HUD.",
        not_agreed="No compatible ranked agreement before countdown.",
        capacity="Competitive storage limit reached. No rating change.",
        storage_unavailable="Competitive data unavailable. No rating change.",
        retreat="Retreat recorded locally; ranked knockouts only.",
        unknown_result="Outcome not established. No rating change.",
        confirmation_unavailable="Competitive confirmation unavailable."
    }
    if item.outcome=="unknown" then
        return item.endReason=="world_transition" and "World transition interrupted observation; outcome unknown."
            or "Duel outcome not observed or conflicting. No rating change."
    end
    if item.category=="Rating capped" then return "Repeat-opponent rating limit reached. No placement credit or rating change." end
    if item.category=="Pending" then return "Awaiting the other player's matching result." end
    if item.category=="Disputed" then return "Conflicting evidence. No confirmed rating change." end
    if item.category=="Unconfirmed" then return "Matching competitive result not established." end
    if item.category=="Unranked" then
        if item.outcome=="fled" or item.outcome=="they_fled" then return explanations.retreat end
        return explanations[item.rankReason] or "No confirmed ranked agreement."
    end
    return "Competitive result matched; rating follows the season rules."
end
local filtered={}
local function Refilter()
    local d=Data()
    historyState.narrativeData=d
    if historyState.mode=="showdowns" and historyState.showdownSelected then
        local full=historyState.showdownData
        d={scope=full.scope,client=full.client,me=full.me,asOf=full.asOf,matches=historyState.showdownSelected.members,identities=full.identities,storageReason=full.storageReason}
    elseif historyState.mode=="sessions" and historyState.session then
        local full=d
        d={scope=full.scope,client=full.client,me=full.me,asOf=full.asOf,matches=historyState.session.members,identities=full.identities,storageReason=full.storageReason}
    end
    historyState.data=d
    local stats,why
    local opts=(historyState.mode=="sessions" or historyState.mode=="showdowns") and {sort=historyState.sort,ascending=historyState.ascending} or historyState
    filtered,stats,why=ns.HistoryRecap.Filter(d,opts)
    historyState.children={}
    if historyState.encounters or historyState.mode=="sessions" then
        if historyState.indexSource~=d.matches then
            historyState.indexSource=d.matches
            historyState.index=ns.HistoryRecap.EncounterIndex(d.matches)
        end
        if historyState.mode=="sessions" and historyState.revealID then
            local row,group=ns.HistoryRecap.SessionSelection(historyState.session,historyState.revealID,historyState.index)
            expandedId=row and row.id or nil
            historyState.openGroup=group
            historyState.revealID=nil
        end
        filtered,historyState.children=ns.HistoryRecap.EncounterRows(filtered,historyState.index,historyState.openGroup)
    end
    historyState.unavailable=why~=nil or d.storageReason~=nil
    historyState.expandedIndex=nil
    if expandedId then
        for i,item in ipairs(filtered) do if item.id==expandedId then historyState.expandedIndex=i;break end end
        if not historyState.expandedIndex then expandedId=nil end
    end
    historyState.rivals=expandedId and d.scope=="LOCAL" and ns.Rivalries.Evaluate(Data(),"All Duels") or nil
    historyList.SetEmptyText(why or (d.storageReason and "Local history unavailable") or
        (#(d.matches or {})==0 and (d.recordingDisabled and "Duel recording is not active" or "No recorded duels")) or "No matching results")
    return stats
end
historyList.Configure(function()return filtered,historyState.expandedIndex end,
    function(row,item,w,h)
        HistoryRow(row,item,w,h,historyState.children[item.id],historyState.mode=="showdowns",historyState.data.scope=="LOCAL")
        row.Mark(item.id==expandedId or item.encounter and item.open)
    end,{
    frame=detail,Height=function()
        local h=math.min(280,historyList:GetHeight()-38)
        return expandedId and h>=86 and h or 0
    end,
    Paint=function(item,w,h)
        local d=historyState.data
        local rival=historyState.rivals and historyState.rivals.byId[item.peer]
        local explanation=MatchExplanation(item)
        detail.Paint(item,w,h,d,rival,explanation,d.scope=="LOCAL" and U.CanOpenPlayerCard(item.peer),historyState.mode=="showdowns",historyState.narrativeData)
    end
})
function historyState.BuildSessions()
    if historyState.hero then return end
    local f=Panel(history);historyState.hero=f
    -- Restrained native surface, not a cropped environment image.
    f.surface=f:CreateTexture(nil,"BACKGROUND",nil,2)
    f.surface:SetColorTexture(.070,.046,.026,1)
    if type(f.surface.SetGradient)=="function" and type(CreateColor)=="function" then
        pcall(function()f.surface:SetGradient("VERTICAL",CreateColor(.045,.031,.023,1),CreateColor(.145,.097,.054,1))end)
    end
    f.watermark=ns.Chrome.Icon(f,"Hall");f.watermark:SetVertexColor(.66,.46,.24,1);f.watermark:SetAlpha(.075)
    f.rim=S.Plate(f,"studioSelected",{corner=12,center=false,layer="BORDER",sublevel=5})
    f.crest=ns.Chrome.Icon(f,"Hall");f.date=Text(f,12,C.pale);f.title=Text(f,25,C.pale)
    f.sub=Text(f,13,C.text);f.narrative=Text(f,12,C.text);f.narrative:SetWordWrap(true);f.metrics={}
    for i,label in ipairs({"Duels","Victories","Defeats","Win Rate"}) do
        local p=Panel(f);S.Plate(p,"studioAccordion",{corner=7,layer="BORDER",sublevel=1})
        p.value=Text(p,24,C.pale,"CENTER");p.caption=T(p,label,12,C.text,"CENTER")
        f.metrics[i]=p
    end
    f.chips={}
    for i=1,24 do
        local p=CreateFrame("Button",nil,f);p:RegisterForClicks("LeftButtonUp")
        p.fill=p:CreateTexture(nil,"BACKGROUND");p.fill:SetAllPoints(p)
        p.rim=S.Plate(p,"studioControl",{corner=4,center=false})
        local hover,press=S.PlateFeedback(p.rim)
        p.highlight=p:CreateTexture(nil,"ARTWORK");p.highlight:SetColorTexture(.9,.65,.25,.16);p.highlight:SetAllPoints(p);p.highlight:SetAlpha(0)
        W.PressFeedback(p,p.highlight,{corner=4,hoverAlpha=.7,clickAlpha=.9,
            pressVisual=function(amount)press:SetAlpha(amount)end})
        p:HookScript("OnEnter",function(self)hover:SetAlpha(1);self.rim:SetStyle("studioSelected")end)
        p:HookScript("OnLeave",function(self)hover:SetAlpha(0);self.rim:SetStyle(self.selected and "studioSelected" or "studioControl")end)
        p:HookScript("OnHide",function(self)hover:SetAlpha(0);press:SetAlpha(0)end)
        p:SetScript("OnClick",function(self)
            if not f.item or not self.recordID then return end
            local row=ns.HistoryRecap.SessionSelection(f.item,self.recordID)
            if not row then return end
            ns.Tooltips.Hide(self,true)
            historyState.sessionID=f.item.id
            historyState.revealID=row.id;expandedId=row.id
            history.Render(false,row.id,true)
        end)
        ns.Tooltips.Bind(p,function()
            local row=ns.HistoryRecap.SessionSelection(f.item,p.recordID)
            if not row then return nil end
            local name=row.identity and (row.identity.name or row.identity.fullName) or L("Unknown opponent")
            local label=Outcome(row.outcome)
            local body=F("%s • %s elapsed",label,Duration(row.duration))
            if row.confirmed and not row.placement and type(row.delta)=="number" then body=body.."\n"..F("Rating change: %s",Delta(row.delta)) end
            return {title=name,detail=body.."\n"..L("Click to open this duel's recap.")}
        end)
        p.text=Text(p,12,C.text,"CENTER");p.text:SetAllPoints(p);f.chips[i]=p
    end
    f.more=Text(f,11,C.muted,"RIGHT")
    f.prev=Action(f,"<",function()f.chipPage=math.max(1,(f.chipPage or 1)-1);history.Render(false)end)
    f.next=Action(f,">",function()f.chipPage=(f.chipPage or 1)+1;history.Render(false)end)
    f.open=S.Action(f,"View Session Details","footer",{plate="studioSelected",text=C.pale,tooltip=false})
    Bind(f.open.label,"View Session Details")
    f.open:SetScript("OnClick",function()
        historyState.sessionID=historyState.sessionID and nil or f.item and f.item.id
        -- Lua's and/or cannot express nil on true; explicitly clear on back.
        if f.isDetail then historyState.sessionID=nil end
        historyState.openGroup=nil;expandedId=nil;history.Render(true)
    end)
    historyState.empty=T(history,"No dated dueling sessions yet",17,C.muted,"CENTER")
    historyState.note=Text(history,11,C.muted)
    local function SessionRow(parent,click)
        local b=CreateFrame("Button",nil,parent);b:RegisterForClicks("LeftButtonUp")
        b.plate=S.Plate(b,"studioAccordion",{corner=9,layer="BACKGROUND"})
        b.crest=ns.Chrome.Icon(b,"Hall");b.name=Text(b,15,C.pale);b.sub=Text(b,11,C.muted)
        b.cols={};for i=1,4 do b.cols[i]=Text(b,14,C.text,"CENTER") end
        b.arrow=T(b,">",20,C.gold,"CENTER")
        b:SetScript("OnClick",function(self)
            if self.item then
                if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
                click(self.item)
            end
        end)
        b:HookScript("OnEnter",function()b.plate:SetTint(1,.93,.80)end)
        b:HookScript("OnLeave",function()b.plate:SetTint(1,1,1)end)
        function b.ResetForReuse()b.item=nil;b.plate:SetTint(1,1,1)end
        return b
    end
    local function PaintSession(b,item,w,h)
        b.item=item
        Place(b.crest,b,12,8,36,36);Place(b.name,b,60,5,w*.31-60,24)
        Place(b.sub,b,60,28,w*.31-60,18)
        Set(b.name,ns.HistoryRecap.Date(item),C.pale);Set(b.sub,"%s span",C.muted,"format",Duration(item.duration))
        local cw=(w*.69-35)/4
        for i,col in ipairs(b.cols) do Place(col,b,w*.31+(i-1)*cw,0,cw,h-5) end
        Set(b.cols[1],"%d Duels",C.text,"format",item.total);Set(b.cols[2],"%d W",GREEN,"format",item.wins)
        Set(b.cols[3],"%d L",RED,"format",item.losses);Set(b.cols[4],Rate(item.winRate),C.pale)
        Place(b.arrow,b,w-31,0,26,h-5)
    end
    historyState.sessionList=ns.HistoryScroll.Create(history,60,SessionRow,function(item)
        historyState.sessionID=item.id;historyState.openGroup=nil;expandedId=nil;history.Render(true)
    end,function(row,parent,x,y,w,h)Place(row,parent,x,y,w,h-6)end)
    historyState.sessionList.Configure(function()return historyState.past or {},0 end,PaintSession,{frame=CreateFrame("Frame",nil,history),Height=function()return 0 end})
end
function historyState.DrawSessions(d,w,h,reset,reveal,animate)
    historyState.BuildSessions()
    local f=historyState.hero
    local data=d
    if historyState.sessionSource~=data.matches then
        historyState.sessionSource=data.matches
        historyState.groups,historyState.omitted=ns.HistoryRecap.SessionGroups(data.matches)
    end
    local groups,why=ns.HistoryRecap.SessionPeriod(historyState.groups or {},historyState.period,data.asOf,historyState.day)
    local chosen
    for _,s in ipairs(groups) do if s.id==historyState.sessionID then chosen=s;break end end
    if not chosen then historyState.sessionID=nil end
    historyState.session=chosen
    local item=chosen or groups[1]
    if not item or not f.item or f.item.id~=item.id then f.chipPage=1 end
    f.item=item;f.isDetail=chosen~=nil
    historyStats:Hide();historySearch:Hide();typeChoice:Hide();outcomeChoice:Hide();historyState.classChoice:Hide()
    historyState.dateChoice:Show()
    local tw=(w-184-24)/4
    if historyState.rail then historyState.rail(3,tw,92) end
    for i,b in ipairs(historyState.tabs) do Place(b,history,(i-1)*(tw+6),58,tw,32);b:SetAlpha(i==3 and 1 or .70);b:Show() end
    Place(historyState.dateChoice,history,w-178,58,178,32)
    Place(historyState.note,history,0,96,w,24);historyState.note:Show()
    if not why and (historyState.omitted or 0)>0 then
        Set(historyState.note,"%d records lack usable session timing",C.muted,"format",historyState.omitted)
    else Set(historyState.note,why or "20-minute inactivity gap • elapsed span, not active combat time",C.muted,"source") end
    f:SetShown(item~=nil);historyState.empty:SetShown(item==nil)
    if not item then
        Set(historyState.empty,why or ((historyState.day or historyState.period~="All time") and "No sessions match this date filter" or "No dated dueling sessions yet"),C.muted,"source")
        Place(historyState.empty,history,0,170,w,50);historyHeader:Hide();historyList:Hide();historyState.sessionList:Hide();return
    end
    if d.scope=="LOCAL" and history:IsVisible() and ns.Feedback and ns.Feedback.Acknowledge then
        ns.Feedback.Acknowledge("history-sessions-v1")
    end
    local story=ns.Narrative and ns.Narrative.Session(item,data)
    local extra=story and 48 or 0
    local hh=224+extra
    Place(f,history,0,126,w-18,hh)
    local fw=w-18
    Place(f.surface,f,4,4,fw-8,hh-8)
    Place(f.watermark,f,fw-152,7,136,136)
    Place(f.crest,f,17,14,68,68);Place(f.date,f,97,11,fw-112,22)
    Place(f.title,f,97,35,fw-112,34);Place(f.sub,f,97,72,fw-112,22)
    Set(f.date,"%s UTC",C.pale,"format",ns.HistoryRecap.Date(item))
    if story then Set(f.title,story.title,C.pale) else Set(f.title,"Dueling Session",C.pale,"source") end
    if item.unknown>0 then Set(f.sub,"%s elapsed span  •  %d known opponents  •  %d unknown results",C.text,"format",Duration(item.duration),item.opponents,item.unknown)
    else Set(f.sub,"%s elapsed span  •  %d known opponents",C.text,"format",Duration(item.duration),item.opponents) end
    f.narrative:SetShown(story~=nil)
    if story then
        Place(f.narrative,f,17,99,fw-34,44);Set(f.narrative,story.body,C.text)
        if S.ConstrainText then S.ConstrainText(f.narrative,fw-34,44,9) end
    end
    local mw=(fw-45)/4
    local vals={item.total,item.wins,item.losses,Rate(item.winRate)}
    for i,p in ipairs(f.metrics) do
        Place(p,f,13+(i-1)*(mw+6),100+extra,mw,55)
        Place(p.value,p,3,3,mw-6,29);Place(p.caption,p,3,31,mw-6,19)
        Set(p.value,vals[i],i==2 and GREEN or i==3 and RED or C.pale)
    end
    local pageCount=math.max(1,math.ceil(#item.members/24))
    f.chipPage=math.min(pageCount,math.max(1,f.chipPage or 1))
    local first=(f.chipPage-1)*24
    local count=math.min(24,#item.members-first)
    local openW=math.min(190,fw*.27)
    local cw=math.min(29,(fw-openW-45)/24)
    for i,p in ipairs(f.chips) do
        p.recordID=nil;p.selected=false
        p:SetShown(i<=count)
        if i<=count then
            local row=item.members[#item.members-first-i+1]
            p.recordID=row.id;p.selected=expandedId==row.id
            p.rim:SetStyle(p.selected and "studioSelected" or "studioControl")
            local label,col=Outcome(row.outcome)
            p.fill:SetColorTexture(col[1]*.32,col[2]*.32,col[3]*.32,1)
            Set(p.text,(row.outcome=="won" or row.outcome=="they_fled") and "W" or (row.outcome=="lost" or row.outcome=="fled") and "L" or "?",nil,"source")
            p.text:SetTextColor(unpack(col));Place(p,f,13+(i-1)*cw,hh-46,cw-3,25)
        end
    end
    Place(f.more,f,13,hh-19,fw-openW-(pageCount>1 and 88 or 34),16)
    if pageCount>1 then Set(f.more,"%d-%d of %d • Oldest to newest",C.muted,"format",first+1,first+count,#item.members)
    else Set(f.more,"Click a result • Oldest to newest",C.muted,"source") end
    Place(f.prev,f,fw-openW-66,hh-20,22,17);Place(f.next,f,fw-openW-41,hh-20,22,17)
    f.prev:SetShown(pageCount>1);f.next:SetShown(pageCount>1)
    f.prev:SetEnabled(f.chipPage>1);f.next:SetEnabled(f.chipPage<pageCount)
    Place(f.open,f,fw-openW-12,hh-47,openW,34);Set(f.open.label,chosen and "Back to sessions" or "View Session Details",nil,"source")
    local top=126+hh+10
    if chosen then
        historyState.sessionList:Hide();historyHeader:Show();historyList:Show()
        Refilter()
        Place(historyHeader,history,0,top,w-18,30);FitColumns(historyHeaders,historyHeader,w-18,30,historyWidths)
        Place(historyList,history,0,top+32,w,math.max(1,h-top-35))
        historyList.Render(animate,reveal and historyState.expandedIndex)
        if reset then historyList.SetOffset(0) end
    else
        historyHeader:Hide();historyList:Hide();historyState.past={}
        for i=2,#groups do historyState.past[#historyState.past+1]=groups[i] end
        Place(historyState.sessionList,history,0,top,w,math.max(1,h-top-3));historyState.sessionList:Show()
        historyState.sessionList.SetEmptyText("No earlier sessions")
        historyState.sessionList.Render(false)
        if reset then historyState.sessionList.SetOffset(0) end
    end
end
function historyState.BuildShowdowns()
    if historyState.showdownUI then return end
    local v={};historyState.showdownUI=v
    local skin="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
    local function Art(parent,file,aw,ah,x,y,w,h,layer,level,flip)
        local tex=parent:CreateTexture(nil,layer or "ARTWORK",nil,level or 1)
        tex:SetTexture(skin..file)
        tex:SetTexCoord((x+(flip and w-.5 or .5))/aw,(x+(flip and .5 or w-.5))/aw,(y+.5)/ah,(y+h-.5)/ah)
        ns.Chrome.Sharp(tex);return tex
    end
    local function Laurel(parent,flip)
        -- Isolated sculpted leaves from the approved tournament artwork.
        return Art(parent,"TournamentBrowseArt.png",512,256,311,32,31,37,"ARTWORK",2,flip)
    end
    local function Glow(parent,layer,level)
        local tex=Art(parent,"NotificationArt.png",1024,512,820,8,192,88,layer,level)
        if tex.SetDesaturated then tex:SetDesaturated(true) end
        tex:SetBlendMode("ADD");return tex
    end
    local function Strong(parent,size,color)
        local label=S.Text(parent,"",size,color)
        label:SetJustifyH("CENTER");label:SetWordWrap(false)
        label:SetShadowColor(0,0,0,1);label:SetShadowOffset(1,-2)
        return label
    end
    local f=CreateFrame("Frame",nil,history);v.hero=f
    -- Crop ONLY an undecorated material region of the existing achievement
    -- skin; no scene, baked text, character or complete screenshot.
    f.surface=Art(f,"AchievementNotificationArt.png",1024,512,250,101,365,64,"BACKGROUND",0)
    f.surface:SetVertexColor(.66,.62,.56,1)
    f.centerLight=Glow(f,"BACKGROUND",2);f.centerLight:SetVertexColor(.92,.54,.23,.13)
    f.resultLight=Glow(f,"ARTWORK",0)
    S.Plate(f,"showdownArchiveRim",{corner=25,center=false,layer="BORDER",sublevel=5})
    f.heading=CreateFrame("Frame",nil,f)
    S.Plate(f.heading,"showdownArchivePlaque",{corner=13,layer="BACKGROUND",sublevel=1})
    f.format=Strong(f.heading,17,C.pale);f.format:SetAllPoints(f.heading)
    f.result=Strong(f,27,C.pale);f.score=Strong(f,56,GREEN)
    f.colon=Strong(f,37,C.gold);f.colon:SetText(":")
    f.against=Strong(f,56,RED)
    f.leftLaurel=Laurel(f,false);f.rightLaurel=Laurel(f,true)
    f.headingLeft=Laurel(f,false);f.headingRight=Laurel(f,true)
    f.leftIcon=CreateFrame("Frame",nil,f);f.rightIcon=CreateFrame("Frame",nil,f)
    for _,p in ipairs({f.leftIcon,f.rightIcon}) do
        -- Detailed, independently authored gem-studded frame. Put the icon
        -- ABOVE the dark center so the art cannot dim the live class icon.
        p.frameArt=Art(p,"AchievementCommonFrame.png",256,256,0,0,256,256,"ARTWORK",1)
        p.frameArt:SetTexCoord(0,1,0,1);p.frameArt:SetAllPoints(p)
        -- Same silhouette as the achievement badge: mask the frame itself,
        -- not just its class icon. Opaque atlas corners otherwise show black.
        local masked=false
        if p.CreateMaskTexture and p.frameArt.AddMaskTexture then
            local ok,mask=pcall(function()
                local m=p:CreateMaskTexture()
                m:SetTexture(skin.."AchievementBadgeMask.tga","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(p.frameArt);p.frameArt:AddMaskTexture(m)
                return m
            end)
            if ok and mask then p.frameMask=mask;masked=true end
        end
        -- Never show the opaque frame on a client without usable masks.
        p.frameArt:SetShown(masked)
        p.icon=p:CreateTexture(nil,"ARTWORK",nil,2)
        p.ring=Art(p,"DuelHUDArt.png",512,512,342,238,48,48,"ARTWORK",3)
        p.ring:SetAlpha(.94)
        p.jewel=Art(p,"DuelHUDPremiumParts.png",1024,512,496,2,130,57,"OVERLAY",1)
        if p.CreateMaskTexture and p.icon.AddMaskTexture then
            local mask=p:CreateMaskTexture()
            mask:SetTexture(skin.."DuelHUDPortraitMask.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(p.icon);p.icon:AddMaskTexture(mask);p.mask=mask
        end
    end
    f.leftName=Text(f,19,C.pale);f.rightName=Text(f,19,C.pale,"RIGHT")
    f.leftClass=Text(f,12,C.muted);f.rightClass=Text(f,12,C.muted,"RIGHT")
    f.footer=CreateFrame("Frame",nil,f)
    S.Plate(f.footer,"showdownArchivePlaque",{corner=12,layer="BACKGROUND",sublevel=0})
    -- The footer's text/actions are children of the face, so never hidden by it.
    f.line=Hair(f);f.meta=Text(f.footer,13,C.text)
    f.open=S.Action(f.footer,"View Series Details","footer",{plate="studioSelected",plateCorner=8,fontSize=13,text=C.pale,tooltip=false,studioFeedback=true})
    Bind(f.open.label,"View Series Details")
    f.open:SetScript("OnClick",function()
        if not f.item then return end
        if historyState.showdownID then historyState.showdownID=nil else historyState.showdownID=f.item.id end
        expandedId=nil;history.Render(true)
    end)
    f.tiles={}
    for i=1,5 do
        local p=CreateFrame("Button",nil,f);p:RegisterForClicks("LeftButtonUp")
        p.base=S.Plate(p,"browseCard",{corner=11,layer="BACKGROUND",sublevel=0})
        p.light=Glow(p,"BACKGROUND",2)
        p.rim=CreateFrame("Frame",nil,p);p.rim:SetAllPoints(p);p.rim:EnableMouse(false)
        S.Border(p.rim,C.gold,1);p.rim:SetAlpha(0)
        p.highlight=Glow(p,"ARTWORK",1);p.highlight:SetAllPoints(p);p.highlight:SetAlpha(0)
        W.PressFeedback(p,p.highlight,{corner=9,hoverAlpha=.11,clickAlpha=.22,downAlpha=.06,downHover=.08})
        p:HookScript("OnEnter",function(self)self.rim:SetAlpha(self.selected and 1 or .82)end)
        p:HookScript("OnLeave",function(self)self.rim:SetAlpha(self.selected and .72 or 0)end)
        p:HookScript("OnHide",function(self)self.rim:SetAlpha(0)end)
        p.caption=T(p,"",12,C.pale,"CENTER");Set(p.caption,"Round %d",nil,"format",i)
        p.result=Strong(p,28,C.pale)
        p:SetScript("OnClick",function(self)
            local row=ns.HistoryRecap.SessionSelection(f.item,self.recordID)
            if not row then return end
            ns.Tooltips.Hide(self,true);historyState.showdownID=f.item.id;expandedId=row.id;history.Render(false,row.id,true)
        end)
        ns.Tooltips.Bind(p,function()
            local row=ns.HistoryRecap.SessionSelection(f.item,p.recordID)
            if not row then return nil end
            return {title=F("Round %d • %s",i,(Outcome(row.outcome))),detail=F("%s elapsed",Duration(row.duration)).."\n"..L("Click to open this duel's recap.")}
        end)
        f.tiles[i]=p
    end
    v.note=T(history,"Official Showdowns (Best of 3 / Best of 5). Completed series are stored here.",12,C.text)
    v.empty=T(history,"No completed Showdowns yet",17,C.muted,"CENTER")
    local function Make(parent,click)
        local p=CreateFrame("Button",nil,parent);p:RegisterForClicks("LeftButtonUp")
        p.rim=S.Plate(p,"browseCard",{corner=10,layer="BACKGROUND"})
        p.icon=Art(p,"TournamentBrowseArt.png",512,256,0,0,96,80,"ARTWORK",1);p.name=Text(p,15,C.pale);p.format=Text(p,11,C.muted)
        p.date=Text(p,12,C.text,"CENTER");p.duration=Text(p,12,C.text,"CENTER")
        p.score=Strong(p,23,C.pale)
        p.badge=CreateFrame("Frame",nil,p);S.Plate(p.badge,"browseCard",{corner=8,layer="BACKGROUND"})
        p.badgeLight=Glow(p.badge,"ARTWORK",0);p.badgeLight:SetAllPoints(p.badge)
        p.outcome=Strong(p.badge,13,C.pale);p.outcome:SetAllPoints(p.badge)
        p.arrow=T(p,">",20,C.gold,"CENTER")
        p:SetScript("OnClick",function(self)
            if self.item then
                if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
                click(self.item)
            end
        end)
        p:HookScript("OnEnter",function(self)self.rim:SetTint(1,.93,.80)end)
        p:HookScript("OnLeave",function(self)self.rim:SetTint(1,1,1)end)
        function p.ResetForReuse()p.item=nil;p.rim:SetTint(1,1,1)end
        return p
    end
    local function Paint(p,item,w,h)
        p.item=item;Place(p.icon,p,9,7,36,36)
        Place(p.name,p,55,3,w*.28-55,23);Place(p.format,p,55,26,w*.28-55,18)
        Set(p.name,"vs. %s",C.pale,"format",item.identity and item.identity.name or L("Unknown opponent"))
        Set(p.format,"Best of %d",C.muted,"format",item.bestOf)
        Place(p.date,p,w*.28,0,w*.23,h-5);Set(p.date,ns.HistoryRecap.Date(item),C.text)
        Place(p.duration,p,w*.51,0,w*.15,h-5);Set(p.duration,Duration(item.duration),C.text)
        Place(p.score,p,w*.66,0,w*.16,h-5);Set(p.score,"|cff83d858"..item.wins.."|r : |cffff6655"..item.losses.."|r",C.pale)
        local badgeW=math.min(100,w*.15-12);local bx=w*.82+(w*.15-12-badgeW)/2
        local color=item.outcome=="won" and GREEN or RED
        Place(p.badge,p,bx,10,badgeW,h-25)
        p.badgeLight:SetVertexColor(color[1],color[2],color[3],.24)
        Set(p.outcome,item.outcome=="won" and "Victory" or "Defeat",color,"source")
        Place(p.arrow,p,w-26,0,20,h-5)
    end
    v.list=ns.HistoryScroll.Create(history,54,Make,function(item)
        historyState.showdownID=item.id;expandedId=nil;history.Render(true)
    end,function(row,parent,x,y,w,h)Place(row,parent,x,y,w,h-5)end)
    v.list.Configure(function()return v.past or {},0 end,Paint,{frame=CreateFrame("Frame",nil,history),Height=function()return 0 end})
end
function historyState.DrawShowdowns(d,w,h,reset,reveal,animate)
    historyState.BuildShowdowns()
    local v=historyState.showdownUI;local f=v.hero
    local data=d
    local archive,why=ns.CompetitiveStorage.ReadShowdownHistory()
    historyState.showdownData=data
    local groups=ns.HistoryRecap.ShowdownRows(data,archive)
    local dateWhy
    groups,dateWhy=ns.HistoryRecap.GroupPeriod(groups,historyState.period,data.asOf,historyState.day)
    local chosen
    for _,item in ipairs(groups) do if item.id==historyState.showdownID then chosen=item;break end end
    if not chosen then historyState.showdownID=nil end
    historyState.showdownSelected=chosen
    local item=chosen or groups[1];f.item=item
    historyStats:Hide();historySearch:Hide();typeChoice:Hide();outcomeChoice:Hide();historyState.classChoice:Hide();historyState.dateChoice:Show()
    local tw=(w-184-24)/4
    if historyState.rail then historyState.rail(4,tw,92) end
    for i,tab in ipairs(historyState.tabs) do Place(tab,history,(i-1)*(tw+6),58,tw,32);tab:SetAlpha(i==4 and 1 or .70);tab:Show() end
    Place(historyState.dateChoice,history,w-178,58,178,32)
    Place(v.note,history,0,96,w,24);v.note:Show()
    f:SetShown(item~=nil);v.empty:SetShown(item==nil)
    if not item then
        Set(v.empty,why and "Showdown history unavailable" or dateWhy or ((historyState.day or historyState.period~="All time") and "No Showdowns match this date filter" or "No completed Showdowns yet"),C.muted,"source")
        Place(v.empty,history,0,170,w,65);v.list:Hide();historyList:Hide();historyHeader:Hide();return
    end
    if d.scope=="LOCAL" and history:IsVisible() and ns.Feedback and ns.Feedback.Acknowledge then
        ns.Feedback.Acknowledge("history-showdowns-v1")
    end
    local fw=w-18;local hh=chosen and 215 or 250
    Place(f,history,0,126,fw,hh);Place(f.surface,f,8,8,fw-16,hh-16)
    Place(f.centerLight,f,fw*.17,9,fw*.66,hh-35)
    local cap=math.min(292,fw*.40)
    Place(f.heading,f,(fw-cap)/2,8,cap,33)
    Place(f.headingLeft,f,(fw-cap)/2-31,5,33,40);Place(f.headingRight,f,(fw+cap)/2-2,5,33,40)
    Set(f.format,"BEST OF %d SHOWDOWN",C.pale,"format",item.bestOf)
    Set(f.result,item.outcome=="won" and "VICTORY" or "DEFEAT",item.outcome=="won" and GREEN or RED,"source")
    local resultColor=item.outcome=="won" and GREEN or RED
    Place(f.resultLight,f,fw/2-102,38,204,49)
    f.resultLight:SetVertexColor(resultColor[1],resultColor[2],resultColor[3],.20)
    Place(f.result,f,fw*.34,41,fw*.32,31)
    Place(f.score,f,fw/2-88,69,72,57);Set(f.score,item.wins,GREEN)
    Place(f.colon,f,fw/2-16,69,32,57)
    Place(f.against,f,fw/2+16,69,72,57);Set(f.against,item.losses,RED)
    Place(f.leftLaurel,f,fw/2-132,70,43,56);Place(f.rightLaurel,f,fw/2+89,70,43,56)
    local own=data.scope=="LOCAL" and ns.Group.ReadCompetitiveIdentity("player") or nil
    local ico=math.min(chosen and 99 or 124,fw*.125)
    local margin=math.min(97,fw*.081)
    Place(f.leftIcon,f,margin,chosen and 40 or 33,ico,ico);Place(f.rightIcon,f,fw-ico-margin,chosen and 40 or 33,ico,ico)
    for _,entry in ipairs({{f.leftIcon,own and own.class},{f.rightIcon,item.identity and item.identity.class}}) do
        local p=entry[1];local icon=p.icon
        local path=entry[2] and "Interface\\Icons\\ClassIcon_"..entry[2] or "Interface\\Icons\\INV_Misc_QuestionMark"
        Place(icon,p,ico*.19,ico*.19,ico*.62,ico*.62)
        if type(SetPortraitToTexture)~="function" or not pcall(SetPortraitToTexture,icon,path) then icon:SetTexture(path);icon:SetTexCoord(.07,.93,.07,.93) end
        icon:SetVertexColor(1,1,1,1);icon:SetAlpha(1)
        -- HUD ring is behind the icon rather than covering its face.
        p.ring:SetDrawLayer("ARTWORK",1)
        Place(p.ring,p,ico*.115,ico*.115,ico*.77,ico*.77)
        Place(p.jewel,p,ico*.29,ico*.85,ico*.42,ico*.18)
    end
    local side=math.max(35,fw*.34-ico-margin-12)
    Place(f.leftName,f,ico+margin+8,61,side,27);Place(f.leftClass,f,ico+margin+8,89,side,20)
    Place(f.rightName,f,fw-ico-margin-8-side,61,side,27);Place(f.rightClass,f,fw-ico-margin-8-side,89,side,20)
    if own and own.name then Set(f.leftName,own.name,C.pale) else Set(f.leftName,"You",C.pale,"source") end
    if own and own.class then Set(f.leftClass,ns.CompetitorCards.ClassLabel(own.class),C.muted) else Set(f.leftClass,"Your character",C.muted,"source") end
    if item.identity and item.identity.name then Set(f.rightName,item.identity.name,C.pale) else Set(f.rightName,"Unknown opponent",C.pale,"source") end
    local class=item.identity and item.identity.class
    Set(f.rightClass,ns.CompetitorCards.ClassLabel(class),C.muted)
    if S.ConstrainText then S.ConstrainText(f.leftName,side,25,11);S.ConstrainText(f.rightName,side,25,11) end
    local tileW=math.min(102,(fw-48)/5-8);local count=#item.members;local start=(fw-count*tileW-(count-1)*10)/2
    for i,tile in ipairs(f.tiles) do
        local row=item.members[i];tile.recordID=row and row.id;tile:SetShown(row~=nil)
        if row then
            tile.selected=row.id==expandedId;tile.rim:SetAlpha(tile.selected and .72 or 0)
            local _,color=Outcome(row.outcome)
            local th=chosen and 45 or 58
            Place(tile,f,start+(i-1)*(tileW+10),chosen and 122 or 139,tileW,th)
            Place(tile.light,tile,6,th*.30,tileW-12,th*.60)
            tile.light:SetVertexColor(color[1],color[2],color[3],.57)
            tile.highlight:SetVertexColor(color[1],color[2],color[3],1)
            Place(tile.caption,tile,0,3,tileW,17);Place(tile.result,tile,0,19,tileW,th-22)
            Set(tile.result,row.outcome=="won" and "W" or "L",color,"source")
        end
    end
    Place(f.footer,f,12,hh-43,fw-24,36)
    Place(f.line,f,18,hh-44,fw-36,1)
    local bw=math.min(184,(fw-24)*.29)
    Place(f.meta,f.footer,14,4,fw-bw-64,28)
    Set(f.meta,"%s UTC  •  %s span  •  Unranked series",C.text,"format",ns.HistoryRecap.Date(item),Duration(item.duration))
    Place(f.open,f.footer,fw-24-bw-14,6,bw,24);Set(f.open.label,chosen and "Back to Showdowns" or "View Series Details",nil,"source")
    local top=126+hh+9
    if chosen then
        v.list:Hide();historyHeader:Show();historyList:Show()
        Refilter()
        Place(historyHeader,history,0,top,w-18,30);FitColumns(historyHeaders,historyHeader,w-18,30,historyWidths)
        Place(historyList,history,0,top+32,w,math.max(1,h-top-35))
        historyList.Render(animate,reveal and historyState.expandedIndex)
        if reset then historyList.SetOffset(0) end
    else
        historyHeader:Hide();historyList:Hide();v.past={}
        for i=2,#groups do v.past[#v.past+1]=groups[i] end
        Place(v.list,history,0,top,w,math.max(1,h-top-3));v.list:Show();v.list.SetEmptyText("No earlier Showdowns");v.list.Render(false)
        if reset then v.list.SetOffset(0) end
    end
end
function history.Render(reset,reveal,animate)
    local d=Data();if not d then return end
    local w,h=history:GetWidth(),history:GetHeight()
    if historyState.showdownUI and historyState.mode~="showdowns" then
        local v=historyState.showdownUI;v.hero:Hide();v.list:Hide();v.empty:Hide();v.note:Hide();historyState.showdownSelected=nil
    end
    if historyState.mode=="sessions" then historyState.DrawSessions(d,w,h,reset,reveal,animate);return end
    if historyState.hero then historyState.hero:Hide();historyState.sessionList:Hide();historyState.empty:Hide();historyState.note:Hide() end
    if historyState.mode=="showdowns" then historyState.DrawShowdowns(d,w,h,reset,reveal,animate);return end
    historyState.session=nil
    historyStats:Show();historySearch:Show();typeChoice:Show();outcomeChoice:Show();historyState.classChoice:Show();historyState.dateChoice:Show();historyHeader:Show();historyList:Show()
    local tw=(w-18)/4
    if historyState.rail then historyState.rail(historyState.mode=="duels" and 1 or 2,tw,91) end
    for i,b in ipairs(historyState.tabs) do Place(b,history,(i-1)*(tw+6),58,tw,30);b:SetAlpha((i==1 and historyState.mode=="duels" or i==2 and historyState.mode=="encounters") and 1 or .70);b:Show() end
    Place(historyStats,history,0,95,w,66);Place(historyIcon,historyStats,17,6,60,54)
    FitMetrics(historyMetrics,historyStats,95,3,w-105,60)
    local stats=Refilter()
    if historyState.unavailable then
        for _,metric in ipairs(historyMetrics) do Set(metric.value,nil,C.muted) end
    else
        Set(historyMetrics[1].value,stats.total,C.pale);Set(historyMetrics[2].value,stats.wins,GREEN)
        Set(historyMetrics[3].value,stats.losses,RED);Set(historyMetrics[4].value,Rate(stats.winRate),GREEN)
    end
    local searchW=math.floor(w*.30);local choiceW=(w-searchW-4*8)/4
    Place(historySearch,history,0,175,searchW,32)
    for i,control in ipairs({typeChoice,outcomeChoice,historyState.classChoice,historyState.dateChoice}) do
        Place(control,history,searchW+8+(i-1)*(choiceW+8),175,choiceW,32)
    end
    Place(historyHeader,history,0,218,w-18,30);FitColumns(historyHeaders,historyHeader,w-18,30,historyWidths)
    Place(historyList,history,0,250,w,math.max(1,h-253))
    historyList.Render(animate,reveal and historyState.expandedIndex)
    if reset then historyList.SetOffset(0) end
end
-- Exact retained history link; the source record is rechecked on click.
function U.OpenRecordedDuel(id,peer,winOnly,encounter)
    local d=ns.CompetitivePreview.Local();if not d or d.scope~="LOCAL" or d.storageReason then return false end
    local found
    for _,row in ipairs(d.matches or {}) do
        if row.id==id and row.kind=="standard" and (not peer or row.peer==peer) and (not winOnly or row.outcome=="won") then found=true;break end
    end
    if not found then return false end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() then return false end
    U.ClosePlayerCard()
    U.Refresh()
    if not ns.Navigation.SelectKey("matchhistory","history") then return false end
    historyState.mode="duels";historyState.encounters=false
    historyState.sessionID=nil;historyState.showdownID=nil;historyState.revealID=nil;historyState.openGroup=nil
    if encounter then
        local group=ns.HistoryRecap.EncounterIndex(d.matches)[id]
        if group then
            historyState.mode="encounters";historyState.encounters=true
            historyState.openGroup=group.id
        end
    end
    historyState.query="";historyState.kind="All duels";historyState.outcome="All outcomes";historyState.class="All classes"
    historyState.day=nil;historyState.period="All time";historyState.sort="recent";historyState.ascending=false
    historySearch.edit:SetText("");typeChoice.SetChoice("All duels");outcomeChoice.SetChoice("All outcomes")
    historyState.classChoice.SetChoice("All classes");historyState.dateChoice.SetChoice("All time")
    expandedId=id;history.Render(false,id,false)
    return expandedId==id
end
function U.OpenCareerDuel(id)return U.OpenRecordedDuel(id,nil,true)end
local failed=T(ns.Window.content,"Competitive data is unavailable.",18,C.muted,"CENTER")
failed:SetPoint("CENTER",ns.Window.content,"CENTER");failed:SetSize(440,30);failed:Hide()
local function Caption()
    if preview.scope=="SIMULATED" then return "SOLO TEST - SIMULATED" end
    if preview.storageReason then return "Local data unavailable" end
    if preview.capacity and preview.capacity.history.state=="full" then return "Local • History full" end
    if preview.peerEvidence then return "Peer evidence • Unverified" end
    return preview.recordingDisabled and "Local • Recording disabled" or "Local observations"
end
local function EnsureData(force)
    local simulated=ns.CompetitivePreview.IsActive()
    local wanted=simulated and "SIMULATED" or "LOCAL"
    if not preview or preview.scope~=wanted or force then
        local switching=not preview or preview.scope~=wanted
        if switching and U.IsPlayerCardOpen() and not privateCard and not tournamentCard then card:Hide() end
        local ok,result=pcall(simulated and ns.CompetitivePreview.Get or ns.CompetitivePreview.Local)
        if not ok or not result then
            preview=nil;U.ClosePlayerCard()
            ns.Diagnostics.Record("Competitive data","Data provider unavailable")
            return false
        end
        -- Follow rollover only if the player was looking at the current season.
        if preview and boardSeason==preview.current then boardSeason=result.current end
        preview=result
        if switching then expandedId=nil;boardSeason=preview.current;profileSeason=preview.current end
        if boardSeason<1 or boardSeason>preview.current then boardSeason=preview.current end
        if profileSeason<1 or profileSeason>preview.current then profileSeason=preview.current end
        local values=Seasons()
        boardChoice.SetValues(values,boardSeason)
        if profileChoice then profileChoice.SetValues(values,profileSeason) end
    end
    return true
end
-- Native player menus resolve a real GUID before entering this route.
-- Do not load fixture data, start a request while building a menu, or open the main window
-- merely to discover that the player is unavailable.
function U.OpenContextProfile(id,observed)
    if type(id)~="string" or ns.CompetitivePreview.IsActive() then return false end
    -- A freshly rechecked party/focus/menu unit can be reached without
    -- changing targets or recording its address in the history.
    if observed and observed.guid==id and not HasPrivateReceipt(id)
        and U.RequestPrivateProfile(id,observed) then return true end
    if HasPrivateReceipt(id) or CanRequestPrivate(id) or HasCachedProfile(id) then
        return OpenProfile(id)
    end
    if not EnsureData(true) or not CanOpenLocalProfile(id) then return false end
    return OpenProfile(id)
end
-- Explicit widget shortcut: refresh real local data before opening the
-- existing Rivalries destination; no peer request or sample identity.
function U.OpenCurrentRivalry(id)
    if type(id)~="string" or ns.CompetitivePreview.IsActive() or not EnsureData(true) then return false end
    if not preview or preview.scope~="LOCAL" or not ns.Rivalries.Evaluate(preview,"All Duels").byId[id] then return false end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() then return false end
    return U.OpenRivalry(id)
end
function U.OpenMyProfile(tab,sub,rival)
    if not ns.MyProfile or not EnsureData(true) or not preview.me then return false end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() then return false end
    ns.MyProfile.SetTab(tab or "Overview",sub,rival)
    return ns.Navigation.SelectKey("profile","profile")
end
function U.OpenMyChallenges()
    return ns.ChallengesUI and U.OpenMyProfile("Challenges") or false
end
function U.OpenMyTitles()
    return U.OpenMyProfile("Customization","Titles")
end
function U.OpenMyCollections()
    return U.OpenMyProfile("Customization","Collections")
end
function U.RefreshPlayerShowcase()
    if active=="profile" and pages.profile:IsVisible() and preview then pages.profile.Render() end
    if U.IsPlayerCardOpen() and not tournamentCard then profile.Render() end
end
U.dataDirty=false
local function RenderActive(force)
    if not active then return end
    if not EnsureData(force or U.dataDirty) then
        pages[active]:Hide();failed:Show();return
    end
    U.dataDirty=false
    ns.UIRefresh.Cancel("Competitive pages")
    ns.UIRefresh.Cancel("Competitive layout")
    local f=pages[active]
    failed:Hide()
    Set(f.dataCaption,Caption(),nil,"source")
    if profile and not privateCard and not tournamentCard then Set(profile.dataCaption,Caption(),nil,"source") end
    if f:IsVisible() and f:GetWidth()>1 and f:GetHeight()>1 then
        f.Render()
        if pendingScroll[active] then
            local value=pendingScroll[active];pendingScroll[active]=nil
            U.SetPageScroll(active,value)
        end
    end
end
-- Resize uses the existing presentation scheduler, never a new polling
-- driver or a forced storage replay. The real data refresh remains separate.
ns.UIRefresh.Register("Competitive layout",function()
    return active~=nil and preview~=nil and pages[active]:IsVisible()
end,function()
    local f=active and pages[active]
    if f and f:IsVisible() and f:GetWidth()>1 and f:GetHeight()>1 and preview then f.Render() end
end)
for key,f in pairs(pages) do
    f:SetScript("OnSizeChanged",function(self)
        if active==key and self:IsVisible() and preview then ns.UIRefresh.Request("Competitive layout") end
    end)
    f:SetScript("OnShow",function()if active==key then RenderActive()end end)
    f:HookScript("OnHide",function()
        W.CloseChoices();ns.UIRefresh.Cancel("Competitive pages");ns.UIRefresh.Cancel("Competitive layout")
    end)
end
ns.Window.frame:HookScript("OnHide",function()
    ns.UIRefresh.Cancel("Competitive pages");ns.UIRefresh.Cancel("Competitive layout")
    U.dataDirty=true
end)
function U.Show(key)
    if active~=key then W.CloseChoices() end
    for k,f in pairs(pages) do if k~=key then f:Hide() end end
    failed:Hide();active=pages[key] and key or nil
    if active then
        local wasShown=pages[active]:IsShown()
        pages[active]:Show()
        -- OnShow owns initial paint; only refresh an already shown page.
        if wasShown and pages[active]:IsVisible() then RenderActive() end
    end
end
function U.GetPageScroll(key)
    if key=="standings" then return boardList.Offset() elseif key=="history" then return historyState.mode=="showdowns" and not historyState.showdownSelected and historyState.showdownUI and historyState.showdownUI.list.Offset() or historyState.mode=="sessions" and not historyState.session and historyState.sessionList and historyState.sessionList.Offset() or historyList.Offset() end
    return 0
end
function U.SetPageScroll(key,offset)
    if key~="standings" and key~="history" then return end
    if not preview then pendingScroll[key]=offset;return end
    if key=="standings" then boardList.SetOffset(offset) elseif key=="history" then if historyState.mode=="showdowns" and not historyState.showdownSelected and historyState.showdownUI then historyState.showdownUI.list.SetOffset(offset) elseif historyState.mode=="sessions" and not historyState.session and historyState.sessionList then historyState.sessionList.SetOffset(offset) else historyList.SetOffset(offset) end end
end

function U.PaintRefresh()
    -- A peer or tournament card must not suspend the personal page.
    if (tournamentCard or privateCard) and U.IsPlayerCardOpen() then
        if active=="profile" and pages.profile:IsVisible() then RenderActive(true) end
        if privateCard and U.IsPlayerCardOpen() then profile.Render() end
        return
    end
    local simulated=ns.CompetitivePreview.IsActive()
    if preview and (preview.scope=="SIMULATED")~=simulated then
        if U.IsPlayerCardOpen() then card:Hide() end
        preview=nil
    end
    if active and pages[active]:IsVisible() then RenderActive(true)
    elseif U.IsPlayerCardOpen() then
        EnsureData(true)
    elseif preview then
        preview=nil
    end
    if U.IsPlayerCardOpen() and preview then
        if CanOpenLocalProfile(profileId) then profile.Render()
        else card:Hide() end
    end
end

ns.UIRefresh.Register("Competitive pages",function()return active~=nil and pages[active]:IsVisible()end,U.PaintRefresh)
-- Explicit actions and theme changes retain the synchronous public refresh.
function U.Refresh()
    if ns.InspectCompanion then ns.InspectCompanion.InvalidateLocal() end
    ns.UIRefresh.Cancel("Competitive pages")
    if ns.DuelHUD and ns.DuelHUD.InvalidateRank then ns.DuelHUD.InvalidateRank() end
    U.PaintRefresh()
end
-- Only the lifecycle's background presentation requests are coalesced.
-- Rank invalidation, profile ownership and simulation boundaries stay immediate.
function U.RequestRefresh()
    if ns.InspectCompanion then ns.InspectCompanion.InvalidateLocal() end
    if ns.DuelHUD and ns.DuelHUD.InvalidateRank then ns.DuelHUD.InvalidateRank() end
    U.dataDirty=true
    local simulated=ns.CompetitivePreview.IsActive()
    if U.IsPlayerCardOpen() or preview and (preview.scope=="SIMULATED")~=simulated then
        ns.UIRefresh.Cancel("Competitive pages")
        U.PaintRefresh()
        return
    end
    if not active or not pages[active]:IsVisible() then
        preview=nil
        ns.UIRefresh.Cancel("Competitive pages")
        ns.UIRefresh.Mark("Competitive pages","hidden")
        return
    end
    ns.UIRefresh.Request("Competitive pages")
end
