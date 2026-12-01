local _,ns=...
-- Class Mastery owns its outer scroll and visibility; this module owns Builds.
local S,W,C=ns.Style,ns.Widgets,ns.Style.color
local P,K=ns.TalentPlanner,ns.AbilityKnowledge
local M={};ns.ClassBuildsUI=M
local sections={"Talents","Stats","Gear","Enhancements","Racials","Macros"}
local gold={.94,.76,.38};local muted={.70,.66,.61};local green={.65,.88,.40}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,t,size,color)
    local f=S.Text(p,t or "",size,color or C.text);f:SetWordWrap(true);f:SetJustifyV("TOP");return f
end
local function Height(f,w,min)
    f:SetWidth(math.max(1,w));f:SetHeight(0)
    local ok,v=pcall(f.GetStringHeight,f)
    return math.max(min or 20,ok and type(v)=="number" and v==v and math.ceil(v)+5 or 20)
end
local function Panel(p,theme)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,theme and theme.fill or {.055,.046,.060,1},{corner=9,edge=theme and theme.edge or C.goldDim,light=theme and theme.light or C.goldDim,shade=.24,shine=theme and .30 or .16,rim=.9,smooth=theme and true or nil})
    return f
end
-- Per-tree color roles; use native tree emblems as faint watermarks, not
-- flattened screenshots or substitute talent artwork.
local priestTreeThemes={
    {fill={.090,.078,.060,1},edge={.66,.52,.33,1},light={.39,.30,.15,1},mark={.84,.77,.59}},
    {fill={.108,.075,.033,1},edge={.78,.53,.23,1},light={.47,.31,.10,1},mark={.95,.77,.39}},
    {fill={.086,.043,.115,1},edge={.60,.36,.72,1},light={.34,.16,.50,1},mark={.72,.47,.94}},
}
local noteTheme={fill={.045,.085,.035,1},edge={.39,.58,.22,1},light={.28,.45,.12,1}}
local function Highlight(region,target,animate)
    if animate and ns.Motion and ns.Motion.Fade then ns.Motion.Fade(region,target,.11)
    else
        if ns.Motion and ns.Motion.Stop then ns.Motion.Stop(region,target) end
        region:SetAlpha(target)
    end
end
-- One arrow per actual prerequisite, with the ends clipped to the icon/badge
-- bounds. Coordinates here use downward-positive layout space.
local function ArrowPoints(a,b,size)
    local dx,dy=b.x-a.x,b.y-a.y
    local len=math.sqrt(dx*dx+dy*dy)
    if len==0 then return end
    local ux,uy=dx/len,dy/len
    local ax,ay=math.abs(ux),math.abs(uy)
    local half=size/2
    local from=math.min(ax>0 and (half+2)/ax or math.huge,ay>0 and (half+(uy>0 and 13 or 2))/ay or math.huge)
    local to=math.min(ax>0 and (half+2)/ax or math.huge,ay>0 and (half+(uy<0 and 13 or 2))/ay or math.huge)
    if len-from-to<4 then return end
    local x1,y1=a.x+ux*from,a.y+uy*from
    local x2,y2=b.x-ux*to,b.y-uy*to
    local wing=math.min(6,(len-from-to)*.55)
    return {{x1,y1,x2,y2},{x2-ux*wing-uy*wing*.55,y2-uy*wing+ux*wing*.55,x2,y2},{x2-ux*wing+uy*wing*.55,y2-uy*wing-ux*wing*.55,x2,y2}}
end
local function Button(p,label,fn)
    local b=S.Action(p,label,"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,corner=8,tooltip=false,fontSize=13,minimumFont=9,refitOnText=true});b:SetScript("OnClick",fn);return b
end
local function Tex(p,layer)
    local t=p:CreateTexture(nil,layer or "ARTWORK");if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(t) end;return t
end
local function Enable(b,yes)
    if b.SetEnabled then b:SetEnabled(not not yes) end
    if b.SetAlpha then b:SetAlpha(yes and 1 or .42) end
end
local function Tip(b,id)
    if not id or not GameTooltip then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then local ok=pcall(GameTooltip.SetSpellByID,GameTooltip,id);if ok then GameTooltip:Show();return end end
    GameTooltip:Hide()
end
local function ClearTip(b)
    if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(b)) then GameTooltip:Hide() end
end
local function SpellButton(parent,click)
    local b=CreateFrame("Button",nil,parent)
    b.rim=Tex(b,"BACKGROUND");b.rim:SetAllPoints()
    b.icon=Tex(b,"ARTWORK")
    b.rank=Label(b,"",11,gold);b.rank:SetJustifyH("CENTER")
    b:SetScript("OnClick",click)
    b:SetScript("OnEnter",function(self)Tip(self,self.spellID)end)
    b:SetScript("OnLeave",ClearTip);b:SetScript("OnHide",ClearTip)
    return b
end
local function Card(parent,theme)
    local f=Panel(parent,theme);f.title=Label(f,"",19,C.pale);f.body=Label(f,"",14,C.text);f.rule=Tex(f)
    return f
end
local function LayoutCard(f,parent,x,y,w,title,body,color)
    f.title:SetText(title);f.title:SetTextColor(unpack(color or C.pale));f.body:SetText(body)
    local th=Height(f.title,w-24,24);local bh=Height(f.body,w-24,26)
    local h=th+bh+29;At(f,parent,x,y,w,h)
    At(f.title,f,12,8,w-24,th);f.rule:SetColorTexture(.55,.41,.26,.45);At(f.rule,f,12,th+10,w-24,1)
    At(f.body,f,12,th+15,w-24,bh);f:Show();return h
end
local function Copy(r)local out={};for k,v in pairs(r or {}) do out[k]=v end;return out end
local function DraftName(v)return type(v)=="string" and v:match("^%s*(.-)%s*$") or "" end
function M.New(parent,relayout,specIcon)
    local D={};local f=CreateFrame("Frame",nil,parent);D.frame=f;f:Hide()
    local client,class,spec,accent,guide,identity,section,graph,live,readReason
    local states={};local state;local dirtyRead=true
    local nav=Panel(f);local navButtons={}
    local toolbar=Panel(f)
    local picker=W.ChoiceControl(toolbar,170);local name=CreateFrame("EditBox",nil,toolbar,"InputBoxTemplate")
    name:SetAutoFocus(false);name:SetMaxLetters(64);name:SetText("")
    name:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    name:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    local status=Label(f,"",12,muted)
    local tree=Panel(f);local detail=Panel(f);local retailList=Panel(f);local retailCenter=Panel(f)
    local treeHead={};local nodes={};local lines={}
    local edgeLayer=CreateFrame("Frame",nil,tree);edgeLayer:SetAllPoints(tree);edgeLayer:EnableMouse(false);edgeLayer:SetFrameLevel(tree:GetFrameLevel()+2)
    for i=1,3 do
        local p=Panel(tree,priestTreeThemes[i]);p.icon=Tex(p);p.title=Label(p,"",17,C.pale);p.points=Label(p,"",13,gold)
        p.watermark=Tex(p,"ARTWORK");p.rule=Tex(p,"ARTWORK");treeHead[i]=p
    end
    local selectionIcon=SpellButton(detail,function()end)
    local detailTitle=Label(detail,"",23,C.pale)
    local detailRole=Label(detail,"",13,muted)
    local detailBody=Label(detail,"",15,C.text)
    local detailNote=Card(detail);local detailCompare=Card(detail)
    detail.foreverNote=Card(detail,noteTheme)
    detail.rankPlate=Tex(detail,"ARTWORK")
    detail.rankPlate:SetColorTexture(.14,.10,.045,.85)
    detail.compareSummary=Label(detail,"",13,gold)
    detail.compareRule=Tex(detail,"ARTWORK")
    local rankText=Label(detail,"",16,gold);rankText:SetJustifyH("CENTER")
    local message=Label(detail,"",13,muted)
    local copyField=CreateFrame("EditBox",nil,detail,"InputBoxTemplate")
    copyField:SetAutoFocus(false);copyField:SetMaxLetters(2048)
    copyField:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    copyField:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    local profiles={};local talentRows={};local groupHeads={};local extraCards={}
    local function Redraw()if relayout then relayout(false) end end
    local function Message(t)state.message=t or "";state.confirmDelete=nil end
    local function Read()
        if client=="forever" then live,readReason=P.ReadForever(client,class)
        else live,readReason=P.ReadRetail(spec) end
        dirtyRead=false
    end
    local function Change(delta)
        if not live or not graph or not state.selected then Message(readReason or "Tree review required");Redraw();return end
        local out,why=P.Change(graph,state.ranks,state.selected,delta)
        if out then state.ranks=out;state.changed=true;Message("") else Message(why) end
        Redraw()
    end
    local minus=Button(detail,"−",function()Change(-1)end)
    local plus=Button(detail,"+",function()Change(1)end)
    local refresh=Button(toolbar,"Refresh tree",function()dirtyRead=true;Message("");Redraw()end)
    local compare=Button(detail,"Compare with my talents",function()
        dirtyRead=true;state.compare=not state.compare;Message("");Redraw()
    end)
    local reset=Button(toolbar,"Reset",function()
        if not live then Message(readReason or "Tree unavailable");Redraw();return end
        if state.resetConfirm then state.ranks={};state.changed=true;state.resetConfirm=nil;Message("Virtual points reset.") else state.resetConfirm=true;Message("Press Reset again to clear the virtual allocation.") end
        Redraw()
    end)
    local function Save(update)
        if not live or not graph then Message(readReason or "Tree review required");Redraw();return end
        local label=DraftName(name:GetText())
        local id,why=ns.Settings.SaveTalentTemplate({client=client,class=class,spec=spec,name=label,graph=graph.key,ranks=state.ranks},update and state.savedID or nil)
        if id then state.savedID=id;state.name=label;state.origin="Personal template";state.changed=false;Message("Template saved.") else Message(why or "Could not save template") end
        name:ClearFocus();Redraw()
    end
    local save=Button(toolbar,"Save as",function()Save(false)end)
    local update=Button(toolbar,"Update",function()if state.savedID then Save(true) end end)
    local delete=Button(toolbar,"Delete",function()
        if not state.savedID then return end
        if state.confirmDelete==state.savedID then
            if ns.Settings.DeleteTalentTemplate(client,class,spec,state.savedID) then state.savedID=nil;state.origin="Unsaved draft";Message("Template deleted; virtual allocation kept.") else Message("Template not found.") end
        else state.confirmDelete=state.savedID;state.message="Press Delete again to remove this saved template." end
        Redraw()
    end)
    local open=Button(detail,"Open Blizzard Talents",function()
        local ok,why=P.OpenTalentUI();Message(ok and "Opened native Talents." or why);Redraw()
    end)
    local export=Button(detail,"Copy current export",function()
        local code,why=P.ExportCurrent(spec)
        if code then state.copy=code;Message("Press Ctrl+C to copy your current loadout.");Redraw();copyField:SetFocus();copyField:HighlightText()
        else Message(why);Redraw() end
    end)
    local function SetDraft(ranks,label,origin,id)
        state.ranks=Copy(ranks);state.name=label or "";state.origin=origin;state.savedID=id
        state.changed=false;state.resetConfirm=nil;state.copy=nil;name:SetText(state.name);Message("")
    end
    picker:SetScript("OnClick",function()
        if not graph then return end
        local opts={{key="empty",label="New empty template"},{key="current",label="Copy current talents"}}
        local presets=P.Presets(client,class,spec);local saved=ns.Settings.GetTalentTemplates(client,class,spec)
        for i,p in ipairs(presets) do opts[#opts+1]={key="p"..i,label=p.name} end
        for i,p in ipairs(saved) do opts[#opts+1]={key="s"..i,label=p.name} end
        W.OpenChoices(picker,opts,nil,function(key)
            if key=="empty" then SetDraft({},"","New draft")
            elseif key=="current" then
                Read();if not live or live.staged then Message(readReason or "Finish or discard staged talent changes first.");Redraw();return end
                SetDraft(live.ranks,"","Current talent reference")
            else
                local index=tonumber(key:sub(2))
                local item=key:sub(1,1)=="p" and presets[index] or saved[index]
                if not item then return end
                if item.id and item.graph~=graph.key then Message("Saved template uses an outdated tree; it was not overwritten.");Redraw();return end
                local ok,why=P.Validate(graph,item.ranks)
                if not ok then Message(why);Redraw();return end
                SetDraft(item.ranks,item.name,item.note or "Personal template",item.id)
            end
            Redraw()
        end,f)
    end)
    for i,caption in ipairs(sections) do
        local key=caption
        navButtons[i]=Button(nav,caption,function()section=key;state.section=key;state.copy=nil;state.copyIndex=nil;name:ClearFocus();copyField:ClearFocus();for _,p in ipairs(extraCards) do if p.field then p.field:ClearFocus() end end;W.CloseChoices();Redraw()end)
    end
    local function Clear()
        toolbar:Hide();tree:Hide();detail:Hide();retailList:Hide();retailCenter:Hide()
        name:Hide();picker:Hide();copyField:Hide();minus:Hide();plus:Hide();rankText:Hide()
        compare:Hide();open:Hide();export:Hide();selectionIcon:Hide();detailNote:Hide();detailCompare:Hide()
        detail.foreverNote:Hide();detail.rankPlate:Hide();detail.compareSummary:Hide();detail.compareRule:Hide()
        for _,p in ipairs(extraCards) do p:Hide() end
        for _,p in ipairs(profiles) do p:Hide() end
        for _,r in ipairs(talentRows) do r:Hide() end
        for _,h in pairs(groupHeads) do h:Hide() end
        for _,b in pairs(nodes) do b:Hide() end
        for _,arrow in ipairs(lines) do for _,l in ipairs(arrow) do l:Hide() end end
    end
    local function Node(id)
        if nodes[id] then return nodes[id] end
        local b=SpellButton(tree,function(self)state.selected=self.spellID;state.resetConfirm=nil;Message("");Redraw()end)
        b:SetFrameLevel(tree:GetFrameLevel()+3);b.spellID=id
        -- Icon frame, separate bottom rank plate and non-interactive feedback.
        b.rim:ClearAllPoints()
        b.badge=CreateFrame("Frame",nil,b);b.badge:EnableMouse(false);b.badge:SetFrameLevel(b:GetFrameLevel()+1)
        b.badgeRim=Tex(b.badge,"BACKGROUND");b.badgeRim:SetAllPoints()
        b.badgeFace=Tex(b.badge,"ARTWORK")
        b.rank:SetParent(b.badge);b.rank:SetJustifyV("MIDDLE")
        b.feedback=S.FeedbackOverlay(b,{corner=5,inset=0,fill=gold,edge=gold,shine=.20,rim=.85})
        b:SetScript("OnEnter",function(self)Highlight(self.feedback,1,true);Tip(self,self.spellID)end)
        b:SetScript("OnLeave",function(self)Highlight(self.feedback,self.chosen and .82 or 0,true);ClearTip(self)end)
        b:SetScript("OnHide",function(self)Highlight(self.feedback,0,false);ClearTip(self)end)
        nodes[id]=b;return b
    end
    local function DrawForever(w,y)
        local wide=w>=840;local tw=wide and math.floor(w*.65) or w;local dw=wide and w-tw-10 or w
        local toolbarH=86;At(toolbar,f,0,y,w,toolbarH);toolbar:Show()
        local pw=math.min(235,w*.46);At(picker,toolbar,9,7,pw,31);picker.label:SetText(state.name~="" and state.name or "Choose a build");picker:Show()
        local rw=math.max(1,w-pw-27);local bw=(rw-8)/2
        At(refresh,toolbar,pw+17,7,bw,31);At(reset,toolbar,pw+21+bw,7,bw,31)
        local buttonW=math.min(92,math.max(54,(w-40)*.15))
        local inputW=math.max(35,w-3*buttonW-38)
        At(name,toolbar,14,47,inputW,29);name:Show()
        At(save,toolbar,inputW+19,47,buttonW,29)
        At(update,toolbar,inputW+23+buttonW,47,buttonW,29)
        At(delete,toolbar,inputW+27+2*buttonW,47,buttonW,29)
        Enable(save,live~=nil);Enable(update,live and state.savedID);Enable(delete,state.savedID~=nil);Enable(reset,live~=nil)
        y=y+toolbarH+8
        local total,split=P.Totals(graph,state.ranks)
        local statusText="PLANNING ONLY  •  "..total.." / 51 virtual points  •  "..(51-total).." remaining"
        if not live then statusText=statusText.."  •  Reference preview: "..(readReason or "unavailable") else statusText=statusText.."  •  Live identities, ranks, connections and gate groups matched; reference tier rules." end
        status:SetText(statusText);local sh=Height(status,w-8,20);At(status,f,4,y,w-8,sh);y=y+sh+5
        local treeW=(tw-22)/3
        local sz=math.min(42,math.max(21,(treeW-21)/4-7));local stepX=(treeW-20)/4
        local stepY=sz+19;local treeH=60+7*stepY+8
        local loc={}
        for i,p in ipairs(treeHead) do
            local x=7+(i-1)*(treeW+4)
            At(p,tree,x,5,treeW,treeH-10)
            specIcon(p.icon,client,class,255+i);At(p.icon,p,8,7,26,26)
            p.title:SetText(({"Discipline","Holy","Shadow"})[i]);At(p.title,p,40,5,treeW-44,23)
            p.points:SetText(split[i].." points");At(p.points,p,40,28,treeW-44,20)
            local theme=priestTreeThemes[i];local markSize=math.min(treeW-24,180)
            specIcon(p.watermark,client,class,255+i);p.watermark:SetVertexColor(theme.mark[1],theme.mark[2],theme.mark[3],.065)
            At(p.watermark,p,(treeW-markSize)/2,treeH-26-markSize,markSize,markSize)
            p.rule:SetColorTexture(theme.edge[1],theme.edge[2],theme.edge[3],.55);At(p.rule,p,10,46,treeW-20,1)
        end
        for id,n in pairs(graph.nodes) do
            local b=Node(id);local x=7+(n.column-1)*(treeW+4)+10+(n.slot-1)*stepX+(stepX-sz)/2
            local by=53+(n.tier-1)*stepY
            loc[id]={x=x+sz/2,y=by+sz/2}
            At(b,tree,x,by,sz,sz+13);At(b.rim,b,0,0,sz,sz);At(b.icon,b,2,2,sz-4,sz-4)
            b.icon:SetTexture(P.Icon(id));b.icon:SetTexCoord(.07,.93,.07,.93)
            local chosen=state.selected==id;local invested=(state.ranks[id] or 0)>0
            -- Preserve the recognizable hue of unallocated talents.
            if b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
            local brightness=(invested or chosen) and 1 or .57
            b.icon:SetVertexColor(brightness,brightness,brightness,1)
            local c=chosen and accent or invested and gold or {.37,.32,.27}
            if state.compare and live and not live.staged and (state.ranks[id] or 0)~=(live.ranks[id] or 0) and not chosen then c=(state.ranks[id] or 0)>(live.ranks[id] or 0) and green or {1,.42,.33} end
            b.rim:SetColorTexture(c[1],c[2],c[3],1)
            local badgeW=math.min(sz,math.max(22,sz*.79))
            At(b.badge,b,(sz-badgeW)/2,sz+1,badgeW,12)
            b.badgeRim:SetColorTexture(c[1],c[2],c[3],.94)
            b.badgeFace:SetColorTexture(.025,.020,.018,1);At(b.badgeFace,b.badge,1,1,badgeW-2,10)
            b.rank:SetText((state.ranks[id] or 0).."/"..n.cap)
            b.rank:SetTextColor(unpack(chosen and accent or invested and gold or muted));At(b.rank,b.badge,0,0,badgeW,12)
            b.chosen=chosen
            if b.feedback.SetColors then b.feedback:SetColors(chosen and accent or gold,chosen and accent or gold) end
            Highlight(b.feedback,chosen and .82 or 0,false)
            b:Show()
        end
        if edgeLayer.CreateLine then
            for i,e in ipairs(graph.edges) do
                local arrow=lines[i]
                if not arrow then
                    arrow={edgeLayer:CreateLine(nil,"ARTWORK"),edgeLayer:CreateLine(nil,"ARTWORK"),edgeLayer:CreateLine(nil,"ARTWORK")};lines[i]=arrow
                end
                local points=ArrowPoints(loc[e[1]],loc[e[2]],sz)
                local fulfilled=(state.ranks[e[1]] or 0)>=graph.nodes[e[1]].cap
                for j,l in ipairs(arrow) do
                    local p=points and points[j]
                    if p then
                        l:SetStartPoint("TOPLEFT",edgeLayer,p[1],-p[2]);l:SetEndPoint("TOPLEFT",edgeLayer,p[3],-p[4]);l:SetThickness(fulfilled and 2 or 1.5)
                        l:SetColorTexture(fulfilled and .92 or .41,fulfilled and .74 or .32,fulfilled and .36 or .23,1);l:Show()
                    else l:Hide() end
                end
            end
        end
        At(tree,f,0,y,tw,treeH);tree:Show()
        local dx=wide and tw+10 or 0;local dy=wide and y or y+treeH+10
        local inner=dw-24;local h=12
        local id=state.selected;local n=graph.nodes[id]
        if not n then id=14747;n=graph.nodes[id];state.selected=id end
        selectionIcon.spellID=id;selectionIcon.icon:SetTexture(P.Icon(id));selectionIcon.rim:SetColorTexture(unpack(gold))
        At(selectionIcon,detail,12,12,55,55);At(selectionIcon.icon,selectionIcon,2,2,51,51);selectionIcon:Show()
        detailTitle:SetText(P.Name(id,n.name));local th=Height(detailTitle,dw-85,30)
        At(detailTitle,detail,79,10,dw-91,th)
        detailRole:SetText(({"Discipline","Holy","Shadow"})[n.column].."  •  Tier "..n.tier)
        local rh=Height(detailRole,dw-91,20);At(detailRole,detail,79,12+th,dw-91,rh);h=math.max(75,th+rh+24)
        At(detail.rankPlate,detail,12,h+2,inner,26);detail.rankPlate:Show()
        At(minus,detail,12,h,42,30);At(rankText,detail,58,h+3,math.max(40,inner-92),24);At(plus,detail,dw-54,h,42,30)
        rankText:SetText((state.ranks[id] or 0).." / "..n.cap);minus:Show();plus:Show();rankText:Show()
        local add,addWhy=P.Change(graph,state.ranks,id,1);local sub,subWhy=P.Change(graph,state.ranks,id,-1)
        Enable(plus,live and add);Enable(minus,live and sub);h=h+38
        detailBody:SetText((n.need and ("Tier gate: "..n.need.." qualifying points.\n") or "First tier talent.\n").."Hover the icon for the native talent description.\n"..(not live and (readReason or "Tree unavailable") or not add and (addWhy or "") or "Virtual points only."))
        local bodyH=Height(detailBody,inner,42);At(detailBody,detail,12,h,inner,bodyH);h=h+bodyH+8
        local advice=guide and guide.notes and guide.notes[id]
        h=h+LayoutCard(detail.foreverNote,detail,12,h,inner,"Situational note",advice or "A researched duel-specific note is not available for this talent yet. Use its actual tooltip.",green)+8
        At(compare,detail,12,h,inner,31);compare.label:SetText(state.compare and "Hide talent comparison" or "Compare with my talents");compare:Show();h=h+38
        local current=live and not live.staged and tostring(live.ranks[id] or 0) or "—"
        detail.compareSummary:SetText("Current: "..current.." / "..n.cap.."   •   |cffdcb1ffPlanned: "..(state.ranks[id] or 0).." / "..n.cap.."|r")
        local ch=Height(detail.compareSummary,inner,21);At(detail.compareSummary,detail,12,h,inner,ch);detail.compareSummary:Show();h=h+ch+5
        detail.compareRule:SetColorTexture(.49,.37,.24,.7);At(detail.compareRule,detail,12,h,inner,1);detail.compareRule:Show();h=h+8
        if state.compare then
            local diff=live and not live.staged and P.Compare(graph,state.ranks,live.ranks)
            local desc=diff and (diff.add.." points to add • "..diff.remove.." points to remove\nSelected: "..(live.ranks[id] or 0).." current / "..(state.ranks[id] or 0).." planned.\nGreen = add; red = remove.") or "Current ranks are unavailable or have staged changes."
            h=h+LayoutCard(detailCompare,detail,12,h,inner,"Current comparison",desc)+8
        end
        message:SetText((state.message~="" and state.message.."\n" or "")..(state.origin or "Unsaved draft")..(state.changed and "\nUnsaved changes." or ""))
        local mh=Height(message,inner,30);At(message,detail,12,h,inner,mh);h=h+mh+12
        local dh=wide and math.max(treeH,h) or h;At(detail,f,dx,dy,dw,dh);detail:Show()
        return math.max(y+treeH,dy+dh)+8
    end
    local function ProfileRow(i)
        local b=profiles[i];if b then return b end
        b=Button(retailList,"",function()state.profile=i;state.retailTalent=nil;state.copy=nil;Message("");Redraw()end)
        b.icon=Tex(b);profiles[i]=b;return b
    end
    local function TalentRow(i)
        local b=talentRows[i];if b then return b end
        b=CreateFrame("Button",nil,retailCenter);b.icon=Tex(b);b.label=Label(b,"",13,C.text);b.flag=Label(b,"",11,muted)
        b.fill=Tex(b,"BACKGROUND");b.fill:SetAllPoints()
        b:SetScript("OnClick",function(self)state.retailTalent=self.entry;state.copy=nil;Redraw()end)
        b:SetScript("OnEnter",function(self)Tip(self,self.spellID)end);b:SetScript("OnLeave",ClearTip);b:SetScript("OnHide",ClearTip)
        talentRows[i]=b;return b
    end
    local function FindTalent(row)
        if not live then return nil end
        local known=row[3] and live.bySpell[row[3]] or live.byName[row[2]]
        return type(known)=="table" and known or nil
    end
    local function DrawRetail(w,y)
        if not guide or not guide.profiles then
            extraCards[1]=extraCards[1] or Card(f)
            return y+LayoutCard(extraCards[1],f,0,y,w,"Builds under review","No researched advisor exists for this specialization.")+8
        end
        local wide=w>=950;local lw=wide and math.floor(w*.25) or w
        local cw=wide and math.floor(w*.40) or w;local dw=wide and w-lw-cw-20 or w
        local profile=guide.profiles[state.profile or 1] or guide.profiles[1]
        local ly=10
        for i,p in ipairs(guide.profiles) do
            local b=ProfileRow(i);b.label:SetText(p.name.."\n"..p.subtitle)
            At(b,retailList,8,ly,lw-16,54);b.icon:SetTexture(P.Icon(p.icon));At(b.icon,b,6,12,28,28)
            if b.label.SetPoint then b.label:ClearAllPoints();b.label:SetPoint("LEFT",b,"LEFT",39,0);b.label:SetPoint("RIGHT",b,"RIGHT",-5,0) end
            b.label:SetTextColor(unpack((state.profile or 1)==i and accent or C.text));b:Show();ly=ly+60
        end
        ly=ly+8;At(retailList,f,0,y,lw,ly);retailList:Show()
        local cx=wide and lw+10 or 0;local cy=wide and y or y+ly+10
        local pos=10;local count=0
        for _,group in ipairs({"Class","Shadow","Hero","PvP"}) do
            local header=groupHeads[group]
            if not header then header=Label(retailCenter,group.." talents",18,C.pale);groupHeads[group]=header end
            At(header,retailCenter,10,pos,cw-20,25);header:Show();pos=pos+28
            for _,row in ipairs(guide.talents) do
                if row[1]==group and (not row[6] or not profile.hero or row[6]==profile.hero) then
                    count=count+1;local b=TalentRow(count);local current=FindTalent(row)
                    b.entry=row;b.spellID=current and current.id or row[3]
                    b.icon:SetTexture(P.Icon(b.spellID));b.label:SetText(current and current.name or row[2])
                    local flag=group=="PvP" and "Check PvP slot" or current and (current.rank>0 and "Selected" or "Not selected") or "Not observed"
                    b.flag:SetText(flag)
                    local bh=math.max(35,Height(b.label,cw-57,19)+13)
                    At(b,retailCenter,8,pos,cw-16,bh);At(b.icon,b,3,4,26,26)
                    At(b.label,b,36,1,cw-57,bh-14);At(b.flag,b,36,bh-14,cw-57,14)
                    local chosen=state.retailTalent and state.retailTalent[2]==row[2]
                    b.fill:SetColorTexture(accent[1],accent[2],accent[3],chosen and .24 or .05);b:Show();pos=pos+bh+3
                end
            end
            pos=pos+5
        end
        At(retailCenter,f,cx,cy,cw,pos+4);retailCenter:Show()
        local dx=wide and lw+cw+20 or 0;local dy=wide and y or cy+pos+14
        local inner=dw-24;local h=12
        local selected=state.retailTalent;local found=selected and FindTalent(selected)
        local title=selected and (found and found.name or selected[2]) or profile.name
        local id=selected and (found and found.id or selected[3]) or profile.icon
        selectionIcon.spellID=id;selectionIcon.icon:SetTexture(P.Icon(id));selectionIcon.rim:SetColorTexture(unpack(gold))
        At(selectionIcon,detail,12,12,50,50);At(selectionIcon.icon,selectionIcon,2,2,46,46);selectionIcon:Show()
        detailTitle:SetText(title);local th=Height(detailTitle,dw-87,30);At(detailTitle,detail,74,8,dw-86,th)
        detailRole:SetText(selected and selected[4] or profile.subtitle);local rh=Height(detailRole,dw-86,20);At(detailRole,detail,74,th+10,dw-86,rh);h=math.max(69,th+rh+20)
        detailBody:SetText(selected and selected[5] or profile.summary);local bodyH=Height(detailBody,inner,40)
        At(detailBody,detail,12,h,inner,bodyH);h=h+bodyH+9
        h=h+LayoutCard(detailNote,detail,12,h,inner,"Key strengths",profile.strength,green)+8
        h=h+LayoutCard(detailCompare,detail,12,h,inner,"Situational adjustments",profile.swap)+8
        status:SetText("Research preview • Native talent comparison: "..(live and "current specialization" or readReason or "unavailable")..". Exact recommended loadout codes are not validated.")
        local sh=Height(status,w-8,26)
        At(open,detail,12,h,inner,31);open:Show();h=h+38
        At(export,detail,12,h,inner,31);export:Show();Enable(export,live~=nil);h=h+38
        if state.copy then At(copyField,detail,14,h,inner-4,28);copyField:SetText(state.copy);copyField:Show();h=h+36 end
        message:SetText(state.message or "");local mh=Height(message,inner,18);At(message,detail,12,h,inner,mh);h=h+mh+10
        At(detail,f,dx,dy,dw,h);detail:Show()
        local finish=math.max(y+ly,cy+pos+4,dy+h)+8
        At(status,f,4,finish,w-8,sh);return finish+sh+8
    end
    local function DrawSection(w,y)
        local items=guide and guide.sections and guide.sections[section]
        if not items then
            extraCards[1]=extraCards[1] or Card(f)
            return y+LayoutCard(extraCards[1],f,0,y,w,section.." under review","Research for this specialization is not yet available.")+8
        end
        for i,item in ipairs(items) do
            local p=extraCards[i] or Card(f);extraCards[i]=p
            local text=item[2]
            if item[3] then text=text.."\n\n"..item[3].."\n\nManual macro example (English). Check learned spells, localization and client behavior before using." end
            local h=LayoutCard(p,f,0,y,w,item[1],text)
            if item[3] then
                if not p.copyButton then p.copyButton=Button(p,"Show macro",function(self)
                    state.copy=self.code;state.copyIndex=self.index;Redraw()
                    if self.field then self.field:SetFocus();self.field:HighlightText() end
                end);p.field=CreateFrame("EditBox",nil,p,"InputBoxTemplate");p.field:SetAutoFocus(false);p.field:SetMultiLine(true);p.field:SetMaxLetters(512)
                    p.field:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
                    p.field:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
                    p.field:SetScript("OnHide",function(self)self:ClearFocus()end)
                end
                p.copyButton.code=item[3];p.copyButton.index=i;p.copyButton.field=p.field;At(p.copyButton,p,12,h,130,28);p.copyButton:Show();h=h+36
                if state.copyIndex==i and state.copy then p.field:SetText(state.copy);At(p.field,p,16,h,w-32,64);p.field:Show();h=h+69 else p.field:Hide() end
                p:SetHeight(h+6);h=h+6
            elseif p.copyButton then p.copyButton:Hide();p.field:Hide() end
            y=y+h+8
        end
        status:SetText("Research preview • No live item or talent changes. Full slot recommendations and macro tests are pending.")
        local sh=Height(status,w-8,22);At(status,f,4,y,w-8,sh);return y+sh+8
    end
    function D.Invalidate()dirtyRead=true end
    function D.Hide()
        if not f:IsShown() then return end
        name:ClearFocus();copyField:ClearFocus()
        for _,p in ipairs(extraCards) do if p.field then p.field:ClearFocus() end end
        f:Hide();W.CloseChoices()
    end
    function D.Layout(newClient,newClass,newSpec,w,newAccent)
        client,class,spec,accent=newClient,newClass,newSpec,newAccent or gold
        local key=tostring(client)..":"..tostring(class)..":"..tostring(spec)
        if key~=identity then
            identity=key;guide=K.GetBuildGuide(client,class,spec);graph=P.Graph(client,class);live=nil;dirtyRead=true
            if not states[key] then
                local p=graph and P.Presets(client,class,spec)[1]
                states[key]={section="Talents",ranks=p and Copy(p.ranks) or {},name=p and p.name or "",origin=p and p.note or "New virtual draft",message="",profile=1,selected=graph and 14747 or nil}
            end
            state=states[key];section=state.section;name:SetText(state.name or "")
        end
        Clear()
        local cols=w>=690 and 6 or 3;local bw=(w-10-(cols-1)*4)/cols;local rows=math.ceil(6/cols);local nh=rows*30+(rows-1)*4+8
        At(nav,f,0,0,w,nh);nav:Show()
        for i,b in ipairs(navButtons) do
            At(b,nav,5+((i-1)%cols)*(bw+4),4+math.floor((i-1)/cols)*34,bw,30)
            b.label:SetTextColor(unpack(section==sections[i] and accent or C.text));b:Show()
        end
        local y=nh+9
        if section=="Talents" then
            if dirtyRead then Read() end
            if client=="forever" and graph then y=DrawForever(w,y)
            elseif client=="retail" then y=DrawRetail(w,y)
            else extraCards[1]=extraCards[1] or Card(f);y=y+LayoutCard(extraCards[1],f,0,y,w,"Talent tree under review",readReason or "This class's tree has not been reviewed.")+8 end
        else y=DrawSection(w,y) end
        f:SetSize(w,y);f:Show();return y
    end
    return D
end
