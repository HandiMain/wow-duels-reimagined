local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
-- Combat Review's post-duel workspace; original interactive review owns the Timeline.
local S,C=ns.Style,ns.Style.color
local A=ns.CombatReviewAnalysis
local D={};ns.CombatReviewDashboard=D
local tabs={"Timeline","Duel Breakdown","Comparison","Dual Review","Loadout"}
if ns.CombatReplayUI then tabs[6]="Replay" end
local outcomes={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown"}
local function Time(ms)return F("%.2fs",ms/1000)end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,t,size,color,wrap)
    local l=S.Text(p,L(t),size,color);l:SetWordWrap(wrap==true);l:SetJustifyV("TOP");return l
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9});return f
end
local function Button(p,title,fn)
    local b=S.Action(p,L(title),"footer",{plate="dark",tooltip=false,minimumFont=9,refitOnText=true});b:SetScript("OnClick",fn);return b
end
local function TextHeight(l,width)
    l:SetWidth(math.max(1,width));l:SetHeight(0)
    local ok,h=pcall(l.GetStringHeight,l)
    if ok and type(issecretvalue)=="function" then local readable,secret=pcall(issecretvalue,h);ok=readable and not secret end
    if ok and type(h)=="number" and h==h and h>0 and h<100000 then return math.ceil(h)+8 end
    return math.max(40,math.ceil(#(l:GetText() or "")/math.max(12,width/8))*20)
end
local function Lines(t)return table.concat(t,"\n")end

-- Read-only historical loadout view. The recorder owns every saved value.
local function NewLoadout(parent,changed)
    local M={};local root=CreateFrame("Frame",nil,parent);M.root=root
    local header=Panel(root);local title=Label(header,"",19,C.pale)
    local meta=Label(header,"",12,C.muted,true)
    local gear=Panel(root);local gearTitle=Label(gear,"Loadout at duel start",17,C.pale)
    local gearStatus=Label(gear,"",11,C.muted)
    local talents=Panel(root);local talentTitle=Label(talents,"Talents",17,C.pale)
    local talentText=Label(talents,"",13,C.muted,true)
    local notice=Panel(root);local noticeText=Label(notice,"",12,C.muted,true)
    local expanded=false;local selected
    local toggle=Button(talents,"View Talent Build",function()expanded=not expanded;changed()end)
    local slots={
        {1,"Head","Head"},{2,"Neck","Neck"},{3,"Shoulders","Shoulder"},{15,"Back","Chest"},
        {5,"Chest","Chest"},{9,"Wrists","Wrists"},{10,"Hands","Hands"},{6,"Waist","Waist"},
        {7,"Legs","Legs"},{8,"Feet","Feet"},{11,"Ring 1","Finger"},{12,"Ring 2","Finger"},
        {13,"Trinket 1","Trinket"},{14,"Trinket 2","Trinket"},{16,"Main Hand","MainHand"},{17,"Off Hand","SecondaryHand"}}
    local cells,nodes,groupPanels={},{},{}
    local function TooltipOwner(b)
        if GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_RIGHT");return true end
    end
    local function Leave(b)if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end end
    local function Cell(p)
        local b=CreateFrame("Frame",nil,p);b:EnableMouse(true)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexCoord(.07,.93,.07,.93)
        b.border=b:CreateTexture(nil,"BACKGROUND");b.border:SetColorTexture(.45,.34,.19,1)
        b.label=Label(b,"",11,C.pale,true);b.detail=Label(b,"",10,C.muted,true)
        b.rank=Label(b,"",10,C.pale);b.rank:SetJustifyH("RIGHT")
        b:SetScript("OnLeave",Leave)
        return b
    end
    local function GearTooltip(b)
        if not TooltipOwner(b) then return end
        local g=b.item
        if ns.Tooltips and ns.Tooltips.ShowReviewItem and ns.Tooltips.ShowReviewItem(b,g,false) then return end
        if not TooltipOwner(b) then return end
        GameTooltip:SetText(L(b.slotName or "Equipment"))
        if g and g.empty then GameTooltip:AddLine(L("Empty at duel start"),.8,.8,.8)
        elseif g then
            GameTooltip:AddLine(g.name or F("Item ID %s",tostring(g.id or "?")),1,1,1)
            if g.level then GameTooltip:AddLine(F("Recorded item level: %s",tostring(g.level)),.8,.8,.8) end
            if not g.link then GameTooltip:AddLine(L("Full item link unavailable"),.8,.7,.5) end
        else GameTooltip:AddLine(L("Not recorded"),.8,.8,.8) end
        GameTooltip:Show()
    end
    local function TalentTooltip(b)
        if not b.node or not TooltipOwner(b) then return end
        local n=b.node
        GameTooltip:SetText(n.name or (n.spell and F("Spell #%s",tostring(n.spell))) or F("Talent #%s",tostring(n.id)))
        if n.rank~=nil then GameTooltip:AddLine(F("Recorded rank: %s",tostring(n.rank)..(n.max and "/"..n.max or "")),.9,.8,.5) end
        if n.spell then GameTooltip:AddLine(F("Spell ID: %s",tostring(n.spell)),.7,.7,.7) end
        GameTooltip:AddLine(L("Historical snapshot; current spell effects may differ."),.65,.65,.65,true)
        GameTooltip:Show()
    end
    for i,slot in ipairs(slots) do
        local b=Cell(gear);b.slotName=slot[2];b:SetScript("OnEnter",GearTooltip);cells[i]=b
    end
    local function HidePools()
        for _,b in ipairs(cells) do Leave(b);b:Hide() end
        for _,b in ipairs(nodes) do Leave(b);b:Hide();b.node=nil end
        for _,p in ipairs(groupPanels) do p:Hide() end
    end
    local function Node(i,p,n)
        local b=nodes[i]
        if not b then b=Cell(p);nodes[i]=b end
        b:SetScript("OnEnter",TalentTooltip);b.icon:Show();b.border:Show()
        b:SetParent(p);b.node=n
        b.icon:SetTexture(n.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.icon:SetDesaturated(n.rank==0);b.icon:SetAlpha(n.rank==0 and .38 or 1)
        b.border:SetColorTexture(n.rank==0 and .24 or .64,n.rank==0 and .23 or .48,n.rank==0 and .21 or .22,1)
        b.rank:SetText(n.rank~=nil and (n.rank..(n.max and "/"..n.max or "")) or "")
        b.label:SetText(n.name or (n.spell and F("Spell #%s",tostring(n.spell))) or F("Talent #%s",tostring(n.id)))
        b.detail:SetText("")
        b:Show();return b
    end
    local function Group(i,name)
        local p=groupPanels[i]
        if not p then p=Panel(root);p.title=Label(p,"",15,C.pale);groupPanels[i]=p end
        p.title:SetText(name);p:Show();return p
    end
    local function PlaceNode(b,p,x,y,side)
        At(b,p,x,y,side,side+14)
        At(b.border,b,0,0,side,side);At(b.icon,b,1,1,side-2,side-2)
        At(b.rank,b,0,side,side,13);b.rank:Show();b.label:Hide();b.detail:Hide()
    end
    local function DrawTree(p,list,y,w,index)
        local minX,maxX,minY,maxY=math.huge,-math.huge,math.huge,-math.huge
        local geometry=#list>0
        for _,n in ipairs(list) do
            if not n.x or not n.y then geometry=false;break end
            minX,maxX=math.min(minX,n.x),math.max(maxX,n.x)
            minY,maxY=math.min(minY,n.y),math.max(maxY,n.y)
        end
        local spanX,spanY=maxX-minX,maxY-minY
        local side=30
        local scale=geometry and math.min(1,(math.max(1,w-48-side))/math.max(1,spanX)) or 1
        -- If coordinates are too compressed, use a readable learned-talent
        -- list instead of drawing invented or overlapping tree positions.
        if geometry then
            local occupied={}
            for _,n in ipairs(list) do
                local x,y=(n.x-minX)*scale,(n.y-minY)*scale
                for _,q in ipairs(occupied) do if math.abs(x-q.x)<side+2 and math.abs(y-q.y)<side+14 then geometry=false;break end end
                if not geometry then break end
                occupied[#occupied+1]={x=x,y=y}
            end
        end
        if geometry and spanY*scale<1400 then
            local startX=math.max(10,(w-spanX*scale-side)/2)
            for _,n in ipairs(list) do
                index=index+1;local b=Node(index,p,n)
                PlaceNode(b,p,startX+(n.x-minX)*scale,y+(n.y-minY)*scale,side)
            end
            return y+spanY*scale+side+24,index
        end
        local cols=w>=540 and 2 or 1;local cw=(w-20)/cols;local count=0
        for _,n in ipairs(list) do
            if n.rank>0 then
                index=index+1;local b=Node(index,p,n)
                local x=10+(count%cols)*cw;local top=y+math.floor(count/cols)*44
                At(b,p,x,top,cw-8,42);At(b.border,b,0,0,32,32);At(b.icon,b,1,1,30,30)
                At(b.label,b,40,0,cw-84,32);At(b.rank,b,cw-48,2,34,16)
                b.label:Show();b.rank:Show();b.detail:Hide();count=count+1
            end
        end
        return y+math.max(28,math.ceil(count/cols)*44)+8,index
    end
    function M.Hide()
        HidePools();root:Hide()
    end
    function M.Draw(record,revision,w)
        if selected~=revision then selected=revision;expanded=false end
        HidePools();root:Show()
        local l=record.loadout
        local list=l and l.talents or {}
        local learned=0
        for _,n in ipairs(list) do if n.rank>0 then learned=learned+1 end end
        local hasTalents=#list>0 or l and l.pvpRead
        if not hasTalents then expanded=false end
        title:SetText(L(outcomes[record.outcome] or "Unknown"))
        meta:SetText(F("%s  |  %s including countdown  |  %d recorded events",record.client=="retail" and "Retail" or "Forever",Time(record.elapsed),#record.rows))
        header:Hide() -- Shared Loadout workspace owns the record header.
        local y=0
        toggle.label:SetText(L(expanded and "Back to Loadout" or "View Talent Build"));toggle:SetEnabled(hasTalents==true)
        if expanded then
            gear:Hide()
            talentTitle:SetText(L("Recorded Talent Build"))
            talentText:SetText((l.spec and l.spec.."  |  " or "")..F("%d learned talents  |  Read-only snapshot",learned))
            At(talents,root,0,y,w,94);talents:Show()
            At(talentTitle,talents,12,10,w-24,24)
            At(talentText,talents,12,38,w-24,20)
            At(toggle,talents,12,62,math.min(180,w-24),25)
            y=y+106
            local groups,order={},{}
            for _,n in ipairs(list) do
                local key=n.tree..":"..(n.subtree or 0)
                if not groups[key] then groups[key]={rows={},subtree=n.subtree};order[#order+1]=key end
                groups[key].rows[#groups[key].rows+1]=n
            end
            local index=0
            for i,key in ipairs(order) do
                local group=groups[key]
                local p=Group(i,group.subtree and L("Recorded talent subtree") or (#order==1 and L("Recorded talent tree") or F("Recorded talent tree %d",i)))
                At(p.title,p,12,9,w-24,23)
                local h;h,index=DrawTree(p,group.rows,40,w,index)
                At(p,root,0,y,w,h);y=y+h+10
            end
            if record.client=="retail" then
                local p=Group(#order+1,L("PvP Talents"))
                At(p.title,p,12,9,w-24,24)
                local rows=l.pvp or {}
                local h=44
                for _,n in ipairs(rows) do
                    index=index+1;local b=Node(index,p,n)
                    At(b,p,12,h,w-24,36);At(b.border,b,0,0,32,32);At(b.icon,b,1,1,30,30)
                    At(b.label,b,42,3,w-70,30);b.label:Show();b.rank:Hide();h=h+40
                end
                if #rows==0 then
                    index=index+1;local b=nodes[index] or Cell(p);nodes[index]=b;b:SetParent(p);b.node=nil
                    At(b,p,12,h,w-24,28);b.icon:Hide();b.border:Hide();b.rank:Hide();b.detail:Hide()
                    b.label:SetText(L(l.pvpRead and "No selected PvP talents" or "Not recorded"));At(b.label,b,0,0,w-24,24);b.label:Show();b:Show();h=h+30
                end
                At(p,root,0,y,w,h+6);y=y+h+16
            end
        else
            gear:Show();talents:Show();talentTitle:SetText(L("Talents"))
            local split=w>=610
            local gw=split and math.floor(w*.61) or w;local tw=split and w-gw-10 or w
            local cols=gw>=440 and 4 or 2
            local cw=(gw-24)/cols;local gh=54+math.ceil(#slots/cols)*64
            At(gear,root,0,y,gw,gh)
            At(gearTitle,gear,12,10,gw-24,24)
            local gearCount=0
            for _,slot in ipairs(slots) do if l and l.gear and l.gear[slot[1]] then gearCount=gearCount+1 end end
            gearStatus:SetText(L(not l and "Not recorded" or gearCount==#slots and not l.gearPartial and "Recorded" or "Partial / unavailable"))
            At(gearStatus,gear,12,33,gw-24,17)
            for i,slot in ipairs(slots) do
                local b=cells[i];local g=l and l.gear and l.gear[slot[1]];b.item=g
                local x=12+((i-1)%cols)*cw;local top=54+math.floor((i-1)/cols)*64
                local side=math.min(36,math.max(24,cw-48))
                At(b,gear,x,top,cw-4,56);At(b.border,b,0,1,side,side);At(b.icon,b,1,2,side-2,side-2)
                b.icon:SetTexture(g and g.icon or ("Interface\\PaperDoll\\UI-PaperDoll-Slot-"..slot[3]))
                local equipped=g and not g.empty
                b.icon:SetDesaturated(not equipped);b.icon:SetAlpha(equipped and 1 or .35)
                local color=equipped and g.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[g.quality]
                b.border:SetColorTexture(color and color.r or .38,color and color.g or .30,color and color.b or .20,1)
                b.label:SetText(L(slot[2]));At(b.label,b,side+5,0,cw-side-9,24)
                b.detail:SetText(equipped and (g.level and F("iLvl %s",tostring(g.level)) or L("Equipped")) or g and g.empty and L("Empty") or L("Not recorded"))
                At(b.detail,b,side+5,24,cw-side-9,30)
                b.icon:Show();b.border:Show();b.label:Show();b.detail:Show();b.rank:Hide();b:Show()
            end
            local th=split and gh or 152
            At(talents,root,split and gw+10 or 0,split and y or y+gh+10,tw,th)
            At(talentTitle,talents,12,10,tw-24,24)
            local lines={}
            if l and l.level then lines[#lines+1]=F("Level %d",l.level) end
            if l and l.spec then lines[#lines+1]=l.spec end
            if #list>0 then lines[#lines+1]=F("%d learned talents",learned);if l.talentPartial then lines[#lines+1]=L("Partial snapshot") end
            else lines[#lines+1]=L("Not recorded") end
            if record.client=="retail" and l and l.pvpRead then lines[#lines+1]=F("%d selected PvP talents",#l.pvp) end
            At(talentText,talents,12,42,tw-24,math.max(35,th-84));talentText:SetText(table.concat(lines,"\n"))
            At(toggle,talents,12,th-37,tw-24,27)
            y=y+(split and math.max(gh,th) or gh+10+th)+12
        end
        local message
        if not l then message="This duel has no saved loadout. New eligible duels capture equipment and talents at the start."
        elseif l.gearPartial or l.talentPartial then message="Some information was unavailable at duel start. Only recorded values are shown."
        else message="Saved at duel start. Changes to your current equipment or talents do not change this record." end
        noticeText:SetText(L(message));local nh=math.max(44,TextHeight(noticeText,w-24)+12)
        At(notice,root,0,y,w,nh);At(noticeText,notice,12,8,w-24,nh-12)
        y=y+nh+8;root:SetSize(w,y);return y
    end
    return M
end

function D.New(parent,onLayout)
    local V={};local f=CreateFrame("Frame",nil,parent);f:Hide();V.frame=f
    local record,revision,note,analysis=nil,nil,"",nil
    local latestID,savedMode,ids,confirmDelete=nil,false,{},nil
    local library={collapsed=false,items={},reset=true}
    local comparisonIDs,comparisonIndex={},1
    local tab=1;local raw
    local story,priorContext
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
    for i,title in ipairs(tabs) do
        local index=i;tabButtons[i]=Button(nav,title,function()
            if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click") end
            Switch(index)
        end)
        if ns.Tooltips then ns.Tooltips.Bind(tabButtons[i],function()return ns.Tooltips.Context.Review(tabs[index])end) end
    end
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
    if ns.Tooltips then
        ns.Tooltips.Bind(recent,function()return ns.Tooltips.Context.Review("Recent Duels")end)
        ns.Tooltips.Bind(saved,function()return ns.Tooltips.Context.Review("Saved Duels")end)
        ns.Tooltips.Bind(delete,function()return ns.Tooltips.Context.Review("Delete saved")end)
    end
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
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            if raw then raw.SetRecord(nil) end
            local ok,why=ns.Settings.SetAcademyReviewFavorite(item.id,not self.favorite)
            pinStatus:SetText(ok and "" or L(why or "Bookmark unavailable"))
            confirmDelete=nil;ReloadIDs()
            local keep
            for _,id in ipairs(ids) do if id==revision then keep=id;break end end
            SelectID(keep or ids[1]);relayout()
        end)
        b:SetScript("OnClick",function(self)
            if self.item then
                if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
                click(self.item)
            end
        end)
        b:SetScript("OnEnter",function(self)self.plate:SetTint(1,1,1);self.wash:SetAlpha(.34)end)
        b:SetScript("OnLeave",function(self)self.plate:SetTint(1,1,1);self.wash:SetAlpha(.18)end)
        if ns.Tooltips then ns.Tooltips.Bind(b.pin,function()
            return ns.Tooltips.Context.Bookmark(b.pin.favorite)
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
        b.name:SetText("#"..item.id);b.meta:SetText(L(classes[class] or "Class not recorded"))
        b.result:SetText(L(s and (outcomes[s.outcome] or "Unknown") or "Unavailable"));b.result:SetTextColor(unpack(c))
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
    library.list.SetEmptyText(L("No recordings"))
    library.list:Hide()
    local function Card(i)
        if cards[i] then return cards[i] end
        local p=Panel(page);p.title=Label(p,"",17,C.pale);p.body=Label(p,"",13,C.text,true);cards[i]=p;return p
    end
    local function PlaceCard(i,title,body,y,w)
        local p=Card(i);p.title:SetText(L(title));p.body:SetText(body)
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
        if chart.burstShade then chart.burstShade:Hide()end
    end
    local function Graph(y,w,parent,x)
        HideChart();chart.burstGeometry=nil
        local timelineContext=parent==(raw and raw.frame)
        local polished=x~=nil or timelineContext
        plot:SetParent(parent)
        local h=timelineContext and 176 or polished and 222 or 215;At(plot,parent,x or 0,y,w,h);plot:Show()
        plotTitle:SetText(L(polished and "Health & Resource Context" or "Health & resource observations"))
        At(plotTitle,plot,12,8,w-24,24);S.ConstrainText(plotTitle,w-24,24,10)
        local text=F("%d readable health samples (green) | %d readable resource samples (blue). Individual observations only; gaps are unknown.",analysis.health,analysis.power)
        if #analysis.samples==0 then text=L("No context samples in this recording. Future eligible duels are recorded automatically.")
        elseif analysis.health+analysis.power==0 then text=L("WoW didn't share health or resources for this duel.") end
        if polished and analysis.health+analysis.power>0 then text=L(timelineContext and "Full duel context • gaps are unknown." or "Recorded samples • gaps are unknown.") end
        plotHint:SetText(text);At(plotHint,plot,12,36,w-24,polished and 29 or 42)
        local hasValues=analysis.health+analysis.power>0
        for _,v in ipairs({axis,topTick,bottomTick,startTick,endTick}) do v:SetShown(hasValues) end
        if not hasValues then
            for _,d in ipairs(dots) do d:Hide() end
            plot:SetHeight(84);return y+93
        end
        local x0=timelineContext and 100 or 40
        local xw=math.max(1,w-x0-(timelineContext and 26 or 22))
        local bottom,range=timelineContext and 139 or polished and 183 or 172,timelineContext and 64 or polished and 103 or 87
        chart.burstGeometry={x=x0,w=xw,y=bottom-range,h=range,parent=parent}
        if library.BurstShade then library.BurstShade()end
        At(axis,plot,x0,bottom+3,xw,1)
        At(topTick,plot,6,bottom-range-2,33,16);At(bottomTick,plot,6,bottom-2,33,16)
        At(startTick,plot,x0,bottom+9,70,18);endTick:SetText(Time(record.elapsed));endTick:SetJustifyH("RIGHT");At(endTick,plot,w-100,bottom+9,78,18)
        if polished then
            if not chart.well then
                chart.well=plot:CreateTexture(nil,"BACKGROUND",nil,6);chart.well:SetColorTexture(.025,.025,.023,.88)
                chart.legend=Label(plot,"",11,C.text)
            end
            At(chart.well,plot,x0,bottom-range-4,xw,range+8);chart.well:Show()
            chart.legend:SetText("|cff84d45d"..L("Health").."|r   |cffb18aea"..L("Resource").."|r")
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
        for _,p in ipairs(A.PlotSamples(analysis.samples)) do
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
    function library.BurstShade()
        local g=chart.burstGeometry
        local win=raw and raw.GetBurst and raw.GetBurst()
        if not g or g.parent~=(raw and raw.frame) or not record or not win or win.status=="activation" or win.finish<=win.start or not plot:IsShown() then
            if chart.burstShade then chart.burstShade:Hide()end;return
        end
        if not chart.burstShade then
            chart.burstShade=plot:CreateTexture(nil,"BACKGROUND",nil,7);chart.burstShade:SetColorTexture(.55,.28,.8,.21)
        end
        local elapsed=math.max(1,record.elapsed)
        At(chart.burstShade,plot,g.x+g.w*win.start/elapsed,g.y,g.w*(win.finish-win.start)/elapsed,g.h);chart.burstShade:Show()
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
    library.dualRole="all"
    library.dualFilter=ns.Widgets.ChoiceControl and ns.Widgets.ChoiceControl(page,190) or Button(page,"All ability types",function()end)
    library.dualFilter:SetScript("OnClick",function(self)
        if not ns.Widgets.OpenChoices then return end
        ns.Widgets.OpenChoices(self,ns.CombatReviewUI.CategoryChoices(),library.dualRole,function(key)library.dualRole=key;relayout()end)
    end)
    library.dualFilter:Hide()
    local shareDual=Button(page,"Share my recording",function()
        if ns.DualReview then ns.DualReview.Share(revision) end;relayout()
    end)
    local function Spell(row)
        local name,icon=row.name,row.icon
        if (not name or not icon) and ns.ReviewSpellInfo and record and ns.Client and
            ((record.client=="retail" and ns.Client.IsRetail and ns.Client.IsRetail()) or (record.client=="forever" and ns.Client.IsForever and ns.Client.IsForever())) then
            local n,i=ns.ReviewSpellInfo.Identity(row.id);name=name or n;icon=icon or i
        end
        return name or F("Spell %s",tostring(row.id)),icon or "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    local function Signed(ms)return F("%+.2fs",ms/1000)end
    local function DualMarker(i)
        if dualMarkers[i] then return dualMarkers[i] end
        local b=CreateFrame("Button",nil,dualPlot);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,C.nav,{corner=5,edge=C.goldDim,shine=.12,shade=.10})
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2);b.icon:SetSize(24,24);ns.Chrome.Sharp(b.icon)
        b.count=Label(b,"",10,C.pale);b.count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,0)
        b.edge=b:CreateTexture(nil,"OVERLAY");b.edge:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT");b.edge:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT");b.edge:SetHeight(2)
        b:SetScript("OnClick",function(self)
            if not self.items or not ns.DualReview.GetPair(revision) then return end
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            local v=self.items[self.next or 1];self.next=(self.next or 1)%#self.items+1;self.displayItem=v
            local name,icon=Spell(v.row);b.icon:SetTexture(icon)
            local k=ns.AbilityKnowledge.Get(record.client,v.row.id)
            local event=({success="success",start="start",stop="stop",interrupted="interrupted",channel_start="channel start",channel_stop="channel stop",empower_start="empower start",empower_stop="empower stop"})[v.row.event] or v.row.event:gsub("_"," ")
            local detail=F("%s | %s | %s | %s | %s",L(v.side==1 and "You - LOCAL" or "Opponent - PEER REPORTED"),Signed(v.relative),name,L(ns.AbilityKnowledge.NonActivationLabel(record.client,v.row) or event),L(A.roles[A.Role(record.client,v.row)]))
            if k then detail=detail.."\n"..L(k.purpose) end
            if v.side==2 then detail=detail.."\n"..A.Counterplay(record,v.row,analysis,L,F)
            elseif k then detail=detail.."\n"..L(k.focus) end
            dualDetail:SetText(detail..(#self.items>1 and "\n"..L("Click again for nearby events.") or ""))
        end)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(b,function(self)
            local v=self.displayItem or self.items and self.items[1];if not v or not record then return end
            return v.row,record.client,L(v.side==1 and "You - LOCAL" or "Opponent - PEER REPORTED").." | "..Signed(v.relative)
        end) end
        dualMarkers[i]=b;return b
    end
    local function PaintDual(pair,y,w)
        local height=344
        At(dualPlot,page,0,y,w,height);dualPlot:Show()
        At(dualTitle,dualPlot,12,8,w-24,24)
        dualHint:SetText(L("Opponent timing is approximate.").." "..F("Missing events: %d",pair.restricted+pair.omitted))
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
                if ns.AbilityKnowledge.Matches(record.client,r,library.dualRole) then
                    local relative=r.ms-countdown*1000
                    items[#items+1]={ms=relative-earliest,relative=relative,row=r,side=side}
                end
            end
            local bins,n,_,_,positions=ns.CombatReviewUI.Bins(items,span,1,0,tw)
            for i=1,n do
                used=used+1;local b=DualMarker(used);local group=bins[i];if ns.Tooltips.ClearReviewSpell then ns.Tooltips.ClearReviewSpell(b)end;b.items=group;b.next=1;b.displayItem=group[1]
                local _,icon=Spell(group[1].row);b.icon:SetTexture(icon);b.count:SetText(#group>1 and "+"..(#group-1) or "")
                local col=A.colors[A.Role(record.client,group[1].row)];b.edge:SetColorTexture(col[1],col[2],col[3],1)
                At(b,dualPlot,x0+positions[i]-14,yy,28,30);b:Show()
            end
        end
        for i=used+1,#dualMarkers do dualMarkers[i].items=nil;dualMarkers[i].displayItem=nil;dualMarkers[i]:Hide() end
        dualDetail:SetText(L(used==0 and "No matching observations." or "Select a spell marker to inspect either player's observation. Click clustered markers again to cycle."))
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
    local roleTitle=Label(page,"Observed ability roles",16,C.pale)
    local momentTitle=Label(page,"Key moments • click to inspect",16,C.pale)
    local momentButtons={}
    local comparePrevious=Button(page,"Previous duel",function()comparisonIndex=math.max(1,comparisonIndex-1);relayout()end)
    local compareNext=Button(page,"Next duel",function()comparisonIndex=math.min(#comparisonIDs,comparisonIndex+1);relayout()end)
    local function RefreshComparisons()
        comparisonIDs={};comparisonIndex=1
        if not record then return end
        local seen,buckets={},{{},{},{},{}}
        for _,saved in ipairs({false,true}) do
            for _,id in ipairs(ns.Settings.GetAcademyReviewIDs(saved)) do
                if not seen[id] and id~=revision then
                    seen[id]=true
                    local priority=A.ComparisonPriority(record,ns.Settings.GetAcademyReviewSummary(id))
                    if priority~=nil then local dest=buckets[priority+1];if #dest<100 then dest[#dest+1]=id end end
                end
            end
        end
        for i=4,1,-1 do
            table.sort(buckets[i],function(a,b)return a>b end)
            for _,id in ipairs(buckets[i])do comparisonIDs[#comparisonIDs+1]=id end
        end
    end
    function library.RefreshGhost()
        library.ghostID=nil
        if not ns.CombatReplay or not record or record.scope~="LOCAL" then return end
        RefreshComparisons()
        for _,id in ipairs(comparisonIDs) do
            local s=ns.Settings.GetAcademyReviewSummary(id)
            if s and record.evidence and record.evidence.class and s.class==record.evidence.class then
                library.ghostID=id;break
            end
        end
    end
    function library.ToggleGhost(id)
        if library.ghost then
            library.ghost=nil
        else
            id=id or library.ghostID
            local other=id and id~=revision and ns.Settings.GetAcademyReviewByID(id)
            if not ns.CombatReplay.CanCompare(record,other) then library.ChooseGhost();return end
            library.ghost={id=id,record=other}
        end
        Switch(6)
    end
    function library.ChooseGhost()
        local wanted=library.ghost and library.ghost.id
        Switch(3)
        if wanted then
            for i,id in ipairs(comparisonIDs) do
                if id==wanted then comparisonIndex=i;relayout();break end
            end
        end
    end
    local function TimelineExtras(y,w,parent)
        local hasBurst=raw and raw.GetBurst and raw.GetBurst()~=nil
        if hasBurst then y=Graph(y,w,parent)+8 end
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
                b.label:SetText(F("%s | %s",Time(m.row.ms),L(m.label)))
                At(b,parent,((i-1)%cols)*(cw+6),y+math.floor((i-1)/cols)*30,cw,27);b:Show()
            end
            for i=shown+1,#momentButtons do momentButtons[i].moment=nil;momentButtons[i]:Hide() end
            y=y+math.ceil(shown/cols)*30+8
        end
        roleTitle:SetParent(parent);At(roleTitle,parent,4,y,w-8,24);roleTitle:Show();y=y+26
        local columns=w>=760 and 3 or 2;local cw=(w-(columns-1)*12)/columns
        local max=math.max(1,analysis.success)
        for j,name in ipairs(A.roles) do
            local b=Bar(j);b:SetParent(parent);b.label:SetText(L(name));b.value:SetText(tostring(analysis.counts[j]));b.value:SetJustifyH("RIGHT")
            local x=(j-1)%columns*(cw+12);local yy=y+math.floor((j-1)/columns)*28
            At(b,parent,x,yy,cw,24);At(b.label,b,4,0,66,21);At(b.track,b,73,7,math.max(1,cw-106),8)
            local col=A.colors[j];b.fill:SetColorTexture(col[1],col[2],col[3],1)
            At(b.fill,b,73,7,math.max(1,(cw-106)*analysis.counts[j]/max),8);b.fill:SetShown(analysis.counts[j]>0)
            At(b.value,b,cw-28,0,25,21);b:Show()
        end
        y=y+math.ceil(#A.roles/columns)*28+6
        if hasBurst then return y end
        return Graph(y,w,parent)+8
    end
    local breakdown={rows={},uses={}}
    local loadout
    local function HidePage()
        if library.ghostAction then library.ghostAction:Hide() end
        if library.replay and (tab~=6 or not record) then library.replay.Hide() end
        if loadout then loadout.Hide() end
        if breakdown.root then breakdown.root:Hide() end
        if breakdown.burst then breakdown.burst.Hide()end
        if library.comparison then library.comparison.Hide(tab~=3) end
        for _,p in ipairs(cards) do p:Hide() end
        for _,p in ipairs(bars) do p:Hide() end
        for _,p in ipairs(visualRows) do p:Hide() end
        for _,p in ipairs(sequenceRows) do p:Hide() end
        plot:Hide();HideChart();roleTitle:Hide();momentTitle:Hide();comparePrevious:Hide();compareNext:Hide()
        for _,b in ipairs(momentButtons) do b.moment=nil;b:Hide() end
        dualPlot:Hide();refreshDual:Hide();shareDual:SetScript("OnUpdate",nil);shareDual:Hide();library.dualFilter:Hide()
        if ns.Widgets.CloseChoicesFor then ns.Widgets.CloseChoicesFor(library.dualFilter)end
        for _,b in ipairs(dualMarkers) do b.items=nil;b.displayItem=nil;b:Hide() end
    end
    ReloadIDs=function()
        ids=ns.Settings.GetAcademyReviewIDs(savedMode)
        library.items={};for _,id in ipairs(ids) do library.items[#library.items+1]={id=id} end
    end
    SelectID=function(id)
        -- Flush a note against its original stable ID before changing records.
        if raw and id~=revision then raw.SetRecord(nil);library.DetailOffset(0) end
        local value,rev,text=ns.Settings.GetAcademyReviewByID(id)
        record,revision,note=value,rev,text or "";library.dualRole="all"
        analysis=record and A.Analyze(record) or nil
        story=record and A.Story(record,analysis,L,F) or nil;priorContext=nil
        library.ghost=nil;library.tips=nil;library.tipIndex=1
        if tab==6 then library.RefreshGhost() end
        if tab==3 then RefreshComparisons() end
    end
    ChangeCollection=function(mode)
        if raw then raw.SetRecord(nil) end
        savedMode=mode;library.reset=true;confirmDelete=nil;ReloadIDs();SelectID(ids[1]);relayout()
    end
    local width,available,outerWidth=0,0,0
    -- Wake only while this tab is visible and a matching post-duel
    -- session exists. Repaint on a status change, never once per packet.
    function library.WatchExchange(self,elapsed)
        library.exchangeElapsed=(library.exchangeElapsed or 0)+elapsed
        if library.exchangeElapsed<.5 then return end
        library.exchangeElapsed=0
        local text,watch,retry=ns.DualReview.Status(L,revision)
        if not watch or tab~=4 then self:SetScript("OnUpdate",nil) end
        if tab==4 and (text~=library.exchangeText or retry~=library.exchangeRetry) then
            V.Layout(outerWidth,available)
        end
    end
    local function JumpMoment(moment)
        if not moment then return end
        Switch(1)
        if not raw then return end
        if moment.row then raw.Jump(moment.row) else raw.JumpTime(moment.ms) end
    end
    local function ContextText(sample,ms)
        if not sample then return L("Context unavailable"),false end
        local bits={}
        if sample.health~=nil then bits[#bits+1]=F("%.0f%% health",sample.health) end
        if sample.power~=nil then bits[#bits+1]=F("%.0f%% resource",sample.power) end
        if #bits==0 then return L("Context unavailable"),false end
        return (table.concat(bits," • ")..(sample.ms~=ms and (" @ "..Time(sample.ms)) or "")),true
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
        if ns.CombatReplay then
            b.tips=BreakdownPanel(b.root,"Duel Insights",4)
            b.tipText=Label(b.tips,"",13,C.text,true)
            b.watch=Button(b.tips,"Watch this moment",function()
                local tip=library.tips and library.tips[library.tipIndex]
                if not tip then return end
                Switch(6)
                if library.replay then library.replay.Watch(tip.ms) end
            end)
            b.back=Button(b.tips,"<",function()library.tipIndex=math.max(1,library.tipIndex-1);relayout()end)
            b.forward=Button(b.tips,">",function()library.tipIndex=math.min(#library.tips,library.tipIndex+1);relayout()end)
        end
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
            if not revision then return end
            Switch(1)
            if raw then
                local ok,y=raw.FocusNote()
                if ok then library.DetailOffset(y);library.detailBar:Refresh() end
            end
        end)
        b.compare=BreakdownPanel(b.root,"Performance Context",4,true)
        b.compareText=Label(b.compare,"",13,C.text,true)
        b.compareOpen=Button(b.compare,"Compare recordings",function()Switch(3)end)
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
        row:SetScript("OnClick",function(self)
            if self.moment and ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            JumpMoment(self.moment)
        end)
        row:HookScript("OnEnter",function(self)self.wash:Show()end)
        row:HookScript("OnLeave",function(self)self.wash:Hide()end)
        row:HookScript("OnHide",function(self)self.wash:Hide()end)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(row,function(self)
            if self.moment and self.moment.row and record then return self.moment.row,record.client,L("Click to inspect the recorded event.") end
        end)end
        b.rows[i]=row;return row
    end
    local function UsageRow(i)
        local b=breakdown
        if b.uses[i] then return b.uses[i] end
        local row=CreateFrame("Button",nil,b.usage);row:RegisterForClicks("LeftButtonUp")
        row.icon=row:CreateTexture(nil,"ARTWORK");row.name=Label(row,"",12,C.pale)
        row.meta=Label(row,"",10,C.muted);row.value=Label(row,"",15,C.pale);row.value:SetJustifyH("RIGHT")
        row.rule=row:CreateTexture(nil,"ARTWORK");row.rule:SetColorTexture(.65,.49,.27,.20)
        row:SetScript("OnClick",function(self)
            if self.moment and ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            JumpMoment(self.moment)
        end)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(row,function(self)
            if self.moment and self.moment.row and record then return self.moment.row,record.client,L("Click to inspect the recorded event.") end
        end)end
        b.uses[i]=row;return row
    end
    local function Prior()
        if priorContext~=nil then return priorContext or nil end
        priorContext=false
        if record.scope~="LOCAL" or not revision or not record.evidence or not record.evidence.opponentClass then return end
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
            if previous and previous.scope=="LOCAL" and A.Missing(previous)==0 and previous.evidence and previous.evidence.spec==record.evidence.spec
                and previous.evidence.build==record.evidence.build then
                local row,hp=A.FirstDefense(previous)
                if row and hp~=nil then priorContext={id=candidate,health=hp} end
            end
        end
        return priorContext or nil
    end
    function library.DrawInsights(b,w,y)
        if not b.tips then return y end
        library.tips=library.tips or ns.CombatReplay.Insights(record,analysis,L,F)
        local n,i=#library.tips,library.tipIndex
        if n==0 then b.tips:Hide();return y end
        b.tips:Show()
        b.tips.title:SetText(L("Duel Insights").."   "..i.." / "..n)
        b.tipText:SetText(library.tips[i].text)
        local bw=math.min(186,w*.33)
        local h=math.max(34,TextHeight(b.tipText,w-bw-38))
        PanelAt(b.tips,b.root,0,y,w,h+51)
        At(b.tipText,b.tips,14,42,w-bw-38,h)
        At(b.watch,b.tips,w-bw-12,42+(h-30)/2,bw,30)
        At(b.back,b.tips,w-85,7,33,24);At(b.forward,b.tips,w-47,7,33,24)
        b.back:SetEnabled(i>1);b.forward:SetEnabled(i<n)
        b.back:SetShown(n>1);b.forward:SetShown(n>1)
        return y+h+61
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
        At(b.mineName,b.hero,margin+med+7,27,side,24);b.mineName:SetText(L(classes[e.class] or "You"))
        At(b.otherName,b.hero,w-margin-med-7-side,27,side,24);b.otherName:SetText(L(classes[e.opponentClass] or "Opponent"))
        At(b.mineSub,b.hero,margin+med+7,52,side,19);At(b.otherSub,b.hero,w-margin-med-7-side,52,side,19)
        S.ConstrainText(b.mineName,side,24,9);S.ConstrainText(b.otherName,side,24,9)
        S.ConstrainText(b.mineSub,side,19,8);S.ConstrainText(b.otherSub,side,19,8)
        local leaf=math.min(39,w*.045)
        At(b.laurelLeft,b.hero,w*.33-leaf,25,leaf,49);At(b.laurelRight,b.hero,w*.67,25,leaf,49)
        At(b.result,b.hero,w*.33,17,w*.34,40);b.result:SetText(L((outcomes[record.outcome] or "Unknown result"):upper()));b.result:SetTextColor(unpack(color))
        S.ConstrainText(b.result,w*.34,40,12)
        local missing=A.Missing(record)
        At(b.summary,b.hero,w*.28,63,w*.44,25)
        b.summary:SetText(F("%s incl. countdown",Time(record.elapsed)).." • "..(missing>0 and L("Partial recording") or F("%d activations",analysis.success)))
        S.ConstrainText(b.summary,w*.44,30,9)
        local gap=10
        local cols=w>=1000 and 3 or w>=650 and 2 or 1
        local sw=cols==3 and math.floor(w*.40) or cols==2 and math.floor((w-gap)*.53) or w
        local rw=cols>1 and w-sw-gap or w
        local mw=cols==3 and math.floor((rw-gap)*.56) or rw
        local uw=cols==3 and rw-mw-gap or rw
        local sy=library.DrawInsights(b,w,113)
        b.storyHint:SetText(L("Click a moment to inspect the timeline."))
        At(b.storyHint,b.story,12,40,sw-24,27)
        local yy=65
        for i,moment in ipairs(story.moments) do
            local row=StoryRow(i);row.moment=moment;row:Show()
            local context,hasContext=ContextText(moment.context,moment.ms)
            local rh=hasContext and 73 or 61;local txt=moment.body
            row.title:SetText(L(moment.title));row.body:SetText(txt);row.context:SetText(hasContext and context or "");row.context:SetShown(hasContext)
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
        if missing>0 then
            highlights[#highlights+1]=F("Missing events: %d",missing)
            if record.gapAfter then highlights[#highlights+1]=L("The start and end are saved. Some events in between are missing.") end
        elseif story.firstDefense then
            highlights[#highlights+1]=F("First defensive: %s • %s",Time(story.firstDefense.ms),ContextText(story.defenseSample,story.firstDefense.ms))
        else highlights[#highlights+1]=L("No defensive ability recorded.") end
        local narrative=missing==0 and ns.Narrative and ns.Narrative.Combat(record,story,analysis)
        if narrative then table.insert(highlights,1,narrative.title.." — "..narrative.body) end
        if story.low then highlights[#highlights+1]=F("Lowest recorded health: %.0f%% at %s.",story.low.health,Time(story.low.ms)) end
        if analysis.interrupts>0 then highlights[#highlights+1]=F("%d interrupted cast events; cause unknown.",analysis.interrupts) end
        highlights[#highlights+1]=L("Observed events, not a grade of your play.")
        b.takeText:SetText(Lines(highlights));local th=TextHeight(b.takeText,mw-24)
        PanelAt(b.takeaways,root,midX,nextY,mw,th+51);At(b.takeText,b.takeaways,12,41,mw-24,th)
        local midEnd=nextY+th+61
        local ux=cols==3 and sw+gap+mw+gap or midX
        local uy=cols==3 and sy or midEnd
        b.usageHint:SetText(L("Observed activations"))
        At(b.usageHint,b.usage,12,40,uw-24,23)
        local used=math.min(12,#analysis.uses);local by=64
        for i=1,used do
            local use=analysis.uses[i];local row=UsageRow(i);local _,icon=Spell(use)
            row.icon:SetTexture(icon);row.name:SetText(use.name);row.meta:SetText(F("%s • %s",L(A.roles[use.role]),Time(use.times[1])))
            row.value:SetText(tostring(#use.times));row.moment=nil
            for _,event in ipairs(analysis.activations) do if event.row.id==use.id then row.moment={row=event.row,ms=event.row.ms};break end end
            At(row,b.usage,9,by,uw-18,35);At(row.icon,row,1,3,28,28);At(row.name,row,35,1,uw-91,17)
            At(row.meta,row,35,18,uw-91,15);At(row.value,row,uw-55,8,31,20)
            At(row.rule,row,1,34,uw-20,1)
            S.ConstrainText(row.name,uw-91,17,9);S.ConstrainText(row.meta,uw-91,15,8);row:Show();by=by+37
        end
        for i=used+1,#b.uses do b.uses[i].moment=nil;b.uses[i]:Hide() end
        if used==0 then b.usageHint:SetText(L("No readable activations recorded.")) end
        if #analysis.uses>used then b.usageHint:SetText(L("Top 12 observed abilities • see Timeline for the rest.")) end
        PanelAt(b.usage,root,ux,uy,uw,by+4)
        local py=uy+by+14
        if revision then local _,_,savedNote=ns.Settings.GetAcademyReviewByID(revision);note=savedNote or note end
        b.noteText:SetText(note~="" and note or L("Add one thing you want to practice next. Notes preserve your recording."))
        local nh=TextHeight(b.noteText,uw-24)
        PanelAt(b.practice,root,ux,py,uw,nh+83);At(b.noteText,b.practice,12,41,uw-24,nh)
        At(b.edit,b.practice,12,nh+48,math.min(120,uw-24),25);b.edit:SetEnabled(revision~=nil)
        local cy=py+nh+93
        local prior=missing==0 and Prior()
        if prior and story.defenseHealth~=nil then
            b.compareText:SetText(F("Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing.",prior.id,prior.health,story.defenseHealth))
        else b.compareText:SetText(L("Compare two duels to see when you used your abilities.")) end
        local ch=TextHeight(b.compareText,uw-24)
        PanelAt(b.compare,root,ux,cy,uw,ch+83);At(b.compareText,b.compare,12,41,uw-24,ch)
        At(b.compareOpen,b.compare,12,ch+48,math.min(165,uw-24),25);b.compareOpen:SetEnabled(revision~=nil)
        local bottom=math.max(sy+yy+4,midEnd,cy+ch+83)+gap
        if ns.CombatMetricsUI then
            if not b.combatMetrics then
                b.combatMetrics=ns.CombatMetricsUI.New(root,JumpMoment,ns.Narrative and ns.Narrative.Metrics)
            end
            local waiting=ns.CombatReviewMetrics and ns.CombatReviewMetrics.Waiting
            bottom=b.combatMetrics.Draw(w,bottom,record,analysis,waiting and waiting(revision) or false)
        end
        if ns.BurstReview and ns.BurstReviewUI then
            if not b.burst then
                b.burst=ns.BurstReviewUI.NewDetails(root,function(index)
                    if b.burst.model and b.burst.model.windows[index]then b.burst.Paint(b.burst.model,index,b.burst.width)end
                end, function(row)JumpMoment({row=row})end)
            end
            b.burstModel=ns.BurstReview.Project(record,analysis)
            bottom=b.burst.Draw(b.burstModel,b.burstRecord==record and b.burst.index or 1,bottom,w)
            b.burstRecord=record
        end
        At(b.timeline,root,0,bottom,w,29)
        root:SetHeight(bottom+36)
        return bottom+36
    end
    -- The comparison presentation owns its regions, not the dashboard.
    -- Resolve a clicked recording by stable ID through the existing library.
    function library.DrawComparison(w)
        if not library.comparison then
            library.comparison=ns.CombatComparisonUI.New(page,function(id,ms,row)
                if id~=revision then
                    if not V.OpenRecording(id) then return end
                end
                if row then JumpMoment({row=row}) else JumpMoment({ms=ms}) end
            end)
        end
        local id=comparisonIDs[comparisonIndex]
        local prior=id and ns.Settings.GetAcademyReviewByID(id)
        local model=prior and A.Compare(record,prior,analysis)
        if model and f:IsVisible() and record.scope=="LOCAL" and prior.scope=="LOCAL" and ns.Feedback and ns.Feedback.Acknowledge then
            ns.Feedback.Acknowledge("review-comparison-v1")
        end
        local cw=math.min(150,(w-12)/3)
        if ns.CombatReplay then
            if not library.ghostAction then
                library.ghostAction=Button(page,"Ghost Replay",function()library.ToggleGhost(comparisonIDs[comparisonIndex])end)
            end
            At(library.ghostAction,page,(cw+6)*2,0,cw,29)
            library.ghostAction:SetEnabled(ns.CombatReplay.CanCompare(record,prior));library.ghostAction:Show()
        end
        At(comparePrevious,page,0,0,cw,29);comparePrevious:SetEnabled(comparisonIndex>1);comparePrevious:Show()
        At(compareNext,page,cw+6,0,cw,29);compareNext:SetEnabled(comparisonIndex<#comparisonIDs);compareNext:Show()
        return library.comparison.Draw(w,36,record,revision,prior,id,model,comparisonIndex,#comparisonIDs)
    end
    -- The selector owns its own geometry. Avoid capturing every library
    -- control in the detail renderer (Lua 5.1 has a 60-upvalue limit).
    function library.LayoutSelector(show,lw,lh)
        At(selector,f,0,40,lw,lh);selector:SetShown(show)
        library.toggle.label:SetText(L(library.collapsed and "Show library" or "Hide library"))
        At(library.toggle,show and selector or f,show and lw-112 or 0,show and 40 or 38,106,24)
        library.toggle:SetShown(tab~=4)
        if show then
            local tw=(lw-26)/2
            At(recent,selector,8,7,tw,28);At(saved,selector,14+tw,7,tw,28)
            recent.label:SetText(L("Recent Duels"));saved.label:SetText(L("Saved Duels"))
            recent:SetAlpha(savedMode and .65 or 1);saved:SetAlpha(savedMode and 1 or .65)
            At(library.title,selector,10,42,math.max(1,lw-126),22);S.ConstrainText(library.title,math.max(1,lw-126),22,10)
            collectionLabel:SetText(F(savedMode and "%d saved recordings" or "%d / 5 recent recordings",#ids))
            At(collectionLabel,selector,10,66,lw-20,17)
            At(library.list,selector,7,89,lw-14,math.max(1,lh-142));library.list:Show()
            if library.reset then library.reset=false;library.list.SetOffset(0) end
            library.list.Render(false)
            At(pinStatus,selector,10,lh-49,lw-20,18)
            At(delete,selector,10,lh-29,lw-20,24);delete:SetShown(savedMode and revision~=nil)
            delete.label:SetText(L(confirmDelete==revision and revision~=nil and "Confirm deletion" or "Delete saved"))
        else library.list:Hide() end
    end
    function V.Layout(w,h)
        width=math.max(1,w);outerWidth=width;available=h or 0
        local outer=width
        local totalH=math.max(440,available)
        local bw=(outer-(#tabs-1)*6)/#tabs
        At(nav,f,0,0,outer,32)
        for i,b in ipairs(tabButtons) do
            At(b,nav,(i-1)*(bw+6),0,bw,30);b:SetAlpha(i==tab and 1 or .68)
            b.label:SetTextColor(unpack(i==tab and C.pale or C.muted))
        end
        local show=tab~=4 and not library.collapsed
        local split=show and outer>=940
        local lw=split and math.min(340,math.max(255,math.floor(outer*.29))) or outer
        local lh=split and totalH-40 or 244
        local x=split and lw+12 or 0
        local y=show and not split and 292 or 40
        if library.collapsed and tab~=4 then y=72 end
        local detailH=math.max(140,totalH-y)
        local detailW=math.max(1,outer-x-16)
        library.LayoutSelector(show,lw,lh)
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
            local tall=PlaceCard(1,savedMode and "No saved duels" or "No recorded duels",L(savedMode and "Bookmark a recent duel or add a note to keep it." or "Complete an eligible duel. Your personal timeline records automatically."),0,width)
            page:SetSize(width,tall);return library.Finish(width,totalH,tall)
        end
        if tab==1 then
            page:Hide()
            if not raw then raw=ns.CombatReviewUI.New(content);raw.frame:SetPoint("TOPLEFT",content,"TOPLEFT",0,0) end
            raw.OnBurstChanged=library.BurstShade
            raw.SetRecord(record,revision,note,analysis);raw.frame:Show()
            local tall=raw.Layout(width,detailH,function(y,w)return TimelineExtras(y,w,raw.frame)end)
            return library.Finish(width,totalH,tall)
        end
        if raw then raw.frame:Hide() end
        page:Show()
        local y,i,rowIndex=0,0,0
        local function Add(title,body)i=i+1;y=PlaceCard(i,title,body,y,width) end
        if tab==2 then
            y=DrawBreakdown(width)
        elseif tab==3 then
            y=library.DrawComparison(width)
        elseif tab==6 then
            if not library.replay then library.replay=ns.CombatReplayUI.New(page,classes,Medal,Spell,library) end
            y=library.replay.Draw(width,record,revision,analysis)
        elseif tab==5 then
            if not loadout then loadout=ns.LoadoutEvolutionUI.New(page,NewLoadout,function()library.DetailOffset(0);relayout()end);loadout.root:SetPoint("TOPLEFT",page,"TOPLEFT",0,0) end
            y=loadout.Draw(record,revision,width)
        elseif tab==4 then
            local tip=L("Share spells and timing within 3 minutes, before your next fight. Notes, gear and stats stay private.")
            if #record.rows>256 then tip=tip.." "..L("Only the first and last 128 events are shared.") end
            Add("Dual Perspective",tip)
            local pair=ns.DualReview and ns.DualReview.GetPair(revision)
            local message,watch,retry=L("Dual review unavailable.")
            if ns.DualReview then message,watch,retry=ns.DualReview.Status(L,revision) end
            library.exchangeText,library.exchangeRetry=message,retry
            shareDual:SetScript("OnUpdate",watch and library.WatchExchange or nil)
            Add("Exchange status",message)
            At(shareDual,page,0,y,math.min(180,width*.6),29);shareDual:SetEnabled(ns.DualReview~=nil and ns.DualReview.CanShare(revision));shareDual:Show()
            At(refreshDual,page,math.min(186,width*.62),y,math.min(100,width*.35),29);refreshDual:Show();y=y+38
            if pair then
                for _,v in ipairs(ns.CombatReviewUI.CategoryChoices())do if v.key==library.dualRole then library.dualFilter.label:SetText(v.label);break end end
                At(library.dualFilter,page,0,y,math.min(190,width),28);library.dualFilter:Show();y=y+35
                y=PaintDual(pair,y,width)
                local localCount,peerCount={},{}
                for i=1,#A.roles do localCount[i]=0;peerCount[i]=0 end
                for _,v in ipairs(record.rows) do if v.event=="success" and not ns.AbilityKnowledge.NonActivationLabel(record.client,v) then local i=A.Role(record.client,v);localCount[i]=localCount[i]+1 end end
                for _,v in ipairs(pair.rows) do if v.event=="success" and not ns.AbilityKnowledge.NonActivationLabel(record.client,v) then local i=A.Role(record.client,v);peerCount[i]=peerCount[i]+1 end end
                local counts={L("Your observed successes | Opponent-shared successes")}
                for i,name in ipairs(A.roles) do counts[#counts+1]=F("%s: %d | %d",L(name),localCount[i],peerCount[i]) end
                Add("Ability usage by role",Lines(counts).."\n"..L("Counts are observations, not proof of inputs, damage, responses or mistakes."))
            else
                Add("No paired recording",L("Ask your opponent to share this duel. Their spells will appear here."))
            end

        end
        page:SetSize(width,y);return library.Finish(width,totalH,y)
    end
    relayout=function()if onLayout then onLayout() elseif width>0 then V.Layout(outerWidth,available) end end
    Switch=function(index)
        if index==6 then
            if outerWidth<940 then library.collapsed=true end
            library.RefreshGhost()
        else library.ghost=nil end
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
        if library.replay then library.replay.Hide() end
        if raw then raw.SetRecord(nil) end
        library.ghost=nil;library.ghostID=nil;library.tips=nil
        story=nil;priorContext=nil
        latestID=nil;record,revision,note,analysis=nil,nil,"",nil;comparisonIDs={};comparisonIndex=1;tab=1;savedMode=false;library.reset=true;confirmDelete=nil;library.DetailOffset(0)
    end
    function V.RefreshLibrary()
        ReloadIDs()
        if raw and raw.RefreshStats then raw.RefreshStats() end
        if tab==6 then
            if library.ghost and not ns.Settings.GetAcademyReviewSummary(library.ghost.id) then library.ghost=nil end
            library.RefreshGhost()
        end
        if tab==4 and ids[1] then SelectID(ids[1]) end
        if tab==3 then RefreshComparisons() end
    end
    function V.UpdateTotals(id)
        if revision~=id or not record then return false end
        local saved=ns.Settings.GetAcademyReviewByID(id)
        if not saved or not ns.CombatReviewMetrics.SameRecording(record,saved) then return false end
        record.metrics=saved.metrics
        return true
    end
    function V.SetRecord(value,rev,text)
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
