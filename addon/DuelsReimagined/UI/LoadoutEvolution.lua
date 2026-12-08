local _,ns=...
local S,C=ns.Style,ns.Style.color
local E=ns.LoadoutEvolution
local U={};ns.LoadoutEvolutionUI=U
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local outcomes={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown"}
local function At(f,p,x,y,w,h)f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9});return f
end
local function Text(p,size,color)
    local t=S.Text(p,"",size,color);t:SetWordWrap(true);t:SetJustifyV("TOP");return t
end
local function Put(t,p,x,y,w,h,s)t:SetText(s or "");At(t,p,x,y,w,h)end
local function Button(p,label,fn)
    local b=S.Action(p,L(label),"footer",{plate="dark",tooltip=false,minimumFont=9,refitOnText=true});b:SetScript("OnClick",fn);return b
end
local function Summary(r,id)
    return "#" ..tostring(id).."  -  "..L(outcomes[r.outcome] or "Unknown").."  |  "..F("%.2fs",r.elapsed/1000)
end
local function Item(g)
    if not g then return L("Not recorded") end
    if g.empty then return L("Empty") end
    return (g.name or F("Item #%s",tostring(g.id or "?")))..(g.level and F("  (iLvl %s)",tostring(g.level)) or "")
end
local function Tip(b)
    local g=b.item
    if not GameTooltip or not g then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if g.link and pcall(GameTooltip.SetHyperlink,GameTooltip,g.link) then
        GameTooltip:AddLine(L(b.current and "Current snapshot" or "Recorded at duel start"),.8,.72,.47)
    else GameTooltip:SetText(Item(g))end
    GameTooltip:Show()
end
-- Only model-authored gear detail segments are eligible for lookup.
local function GearDetail(detail)
    local parts={}
    for part in detail:gmatch("[^;]+") do parts[#parts+1]=L((part:gsub("^ ",""))) end
    return table.concat(parts,"; ")
end
local function TalentName(g)
    if g.nameKey then return F(g.nameKey,g.nameID) end
    return g.name
end
local function TalentDetail(g)
    if g.rankFrom~=nil then return F("Rank %d -> %d",g.rankFrom,g.rankTo) end
    return L(g.detail)
end
local function TalentValue(g)
    return g and (g.name or L("Recorded")) or L("Not selected")
end
local function Leave(b)if GameTooltip and GameTooltip:IsOwned(b)then GameTooltip:Hide()end end
local function ItemCell(p)
    local b=CreateFrame("Frame",nil,p);b:EnableMouse(true)
    b.icon=b:CreateTexture(nil,"ARTWORK");b.text=Text(b,12,C.text)
    b:SetScript("OnEnter",Tip);b:SetScript("OnLeave",Leave)
    return b
end
local function PaintItem(b,p,x,y,w,g,current)
    b.item=g;b.current=current
    At(b,p,x,y,w,42);At(b.icon,b,0,2,30,30)
    b.icon:SetTexture(g and g.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    b.icon:SetDesaturated(not g or g.empty==true)
    local color=g and g.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[g.quality]
    b.text:SetTextColor(color and color.r or C.text[1],color and color.g or C.text[2],color and color.b or C.text[3])
    Put(b.text,b,36,0,w-36,42,Item(g))
end
function U.New(parent,makeOverview,changed)
    local M={};local root=CreateFrame("Frame",nil,parent);M.root=root
    local body=CreateFrame("Frame",nil,root)
    local overview=makeOverview(body,changed);overview.root:SetPoint("TOPLEFT",body,"TOPLEFT",0,0)
    local state={tab=1,index=1,filter=1,expanded={true,true,true},rows={},history={},cards={},nav={}}
    local function Redraw()changed()end
    for i,name in ipairs({"Overview","Compare Builds","Evolution"})do
        local k=i;state.nav[i]=Button(root,name,function()state.tab=k;Redraw()end)
    end
    local header=Panel(root);local title=Text(header,19,C.pale);local meta=Text(header,12,C.muted)
    local left,right=Panel(body),Panel(body)
    local lt,ld=Text(left,16,C.pale),Text(left,12,C.text)
    local rt,rd=Text(right,16,C.pale),Text(right,12,C.text)
    local prev=Button(right,"Previous",function()state.current=nil;state.index=math.max(1,state.index-1);Redraw()end)
    local nextB=Button(right,"Next",function()state.current=nil;state.index=math.min(#state.candidates,state.index+1);Redraw()end)
    local current=Button(right,"Compare with current gear",function()
        local snap,client=ns.CombatRecorder.ReadCurrentLoadout()
        if snap and client==state.record.client then
            state.current={client=client,scope=state.record.scope,loadout=snap};state.error=nil
        else state.error="Current equipment unavailable outside a supported idle session." end
        Redraw()
    end)
    local historical=Button(right,"Recorded duel",function()state.current=nil;state.error=nil;Redraw()end)
    local heading=Text(body,17,C.pale);heading:SetJustifyH("CENTER")
    local notice=Panel(body);local noticeText=Text(notice,12,C.muted)
    local filters={}
    for i,n in ipairs({"Changes only","All equipment"})do local k=i;filters[i]=Button(body,n,function()state.filter=k;Redraw()end)end
    for i,n in ipairs({"Equipment Changes","Talent Changes","Performance Context"})do
        local k=i;local p=Panel(body);p.title=Button(p,n,function()state.expanded[k]=not state.expanded[k];Redraw()end)
        p.text=Text(p,12,C.muted);state.cards[i]=p
    end
    local function Hide()
        overview.Hide()
        for _,f in ipairs({left,right,heading,notice,filters[1],filters[2]})do f:Hide()end
        for _,pool in ipairs({state.cards,state.rows,state.history})do for _,p in ipairs(pool)do
            if p.left then Leave(p.left);Leave(p.right)end;p:Hide()
        end end
    end
    function M.Hide()Hide();header:Hide();root:Hide()end
    local function Note(w,y,s)
        At(notice,body,0,y,w,48);Put(noticeText,notice,12,8,w-24,38,s);notice:Show();return y+56
    end
    local function Card(i,x,y,w,h,s)
        local p=state.cards[i]
        At(p,body,x,y,w,h);At(p.title,p,8,7,w-16,27)
        Put(p.text,p,10,42,w-20,h-46,s);p:Show();return p
    end
    local function Row(i,y,w,name,detail,l,r,isCurrent,items)
        local p=state.rows[i]
        if not p then p=Panel(body);p.name=Text(p,13,C.pale);p.detail=Text(p,12,C.muted);p.left=ItemCell(p);p.right=ItemCell(p);p.values=Text(p,12,C.text);state.rows[i]=p end
        local h=items and 91 or 68
        At(p,body,0,y,w,h);Put(p.name,p,10,6,w-20,20,name)
        Put(p.detail,p,10,26,w-20,18,detail)
        p.left:SetShown(items==true);p.right:SetShown(items==true);p.values:SetShown(not items)
        if items then PaintItem(p.left,p,10,43,(w-32)/2,l,false);PaintItem(p.right,p,w/2+6,43,(w-32)/2,r,isCurrent)
        else Put(p.values,p,10,42,w-20,17,(l or "").."    |    "..(r or ""))end
        p:Show();return y+h+5
    end
    local function Compare(r,id,w)
        local cand=state.candidates[state.index]
        local other=state.current or cand and ns.Settings.GetAcademyReviewByID(cand.id)
        local model=E.Compare(r,other)
        local y=0
        local split=w>=470;local cw=split and (w-12)/2 or w
        At(left,body,0,y,cw,128);Put(lt,left,12,9,cw-24,24,L("Selected Duel"));Put(ld,left,12,38,cw-24,80,Summary(r,id).."\n\n"..L(r.loadout and "Historical loadout" or "No loadout recorded for this duel."));left:Show()
        local ry=split and y or y+136
        At(right,body,split and cw+12 or 0,ry,cw,128);Put(rt,right,12,9,cw-24,23,L("Comparison Target"))
        Put(rd,right,12,34,cw-24,32,state.current and L("Current equipment - explicit snapshot") or cand and Summary(cand.summary,cand.id) or L("No other compatible recorded duel"))
        local bw=(cw-30)/2
        At(prev,right,10,64,bw,24);At(nextB,right,20+bw,64,bw,24)
        prev:SetEnabled(not state.current and state.index>1);nextB:SetEnabled(not state.current and state.index<#state.candidates)
        At(current,right,10,94,cw-20,26);At(historical,right,10,94,cw-20,26)
        current:SetShown(not state.current);historical:SetShown(state.current~=nil)
        current:SetEnabled(r.scope=="LOCAL" and r.loadout~=nil)
        right:Show();y=ry+140
        Put(heading,body,0,y,w,24,L("Comparison Preview"));heading:Show();y=y+30
        if not model then
            local why=not r.loadout and "This duel has no saved loadout." or not other and "Choose another recorded duel or current gear." or "Comparison target has no saved loadout."
            local labels={L(why),L(why),L("Available once two compatible loadout snapshots exist.")}
            local cols=w>=540 and 3 or 1;local cardW=(w-(cols-1)*8)/cols
            for i=1,3 do Card(i,((i-1)%cols)*(cardW+8),y+math.floor((i-1)/cols)*114,cardW,108,labels[i])end
            return Note(w,y+math.ceil(3/cols)*114,L(state.error or "New eligible duels capture equipment and talents at duel start. Historical gaps are not backfilled."))
        end
        local c=model.counts
        Card(1,0,y,w,78,F("%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown",c.replaced,c.modified,c.moved,c.same,c.unknown))
        y=y+84;local index=0
        if state.expanded[1]then
            for i,b in ipairs(filters)do At(b,body,(i-1)*144,y,138,27);b:SetAlpha(state.filter==i and 1 or .65);b:Show()end;y=y+34
            for _,g in ipairs(model.gear)do if state.filter==2 or g.kind~="same" then
                index=index+1;y=Row(index,y,w,L(g.name),GearDetail(g.detail),g.left,g.right,state.current~=nil,true)
            end end
        end
        local spec=model.specLeft and model.specRight and model.specLeft~=model.specRight and (F("Specialization: %s -> %s.",model.specLeft,model.specRight).." ") or ""
        Card(2,0,y,w,90,spec..L(model.talentKnown and "Comparable talent nodes" or "Talent comparison partial or unavailable").."  |  "..F("%d observed changes",#model.talents)..(r.client=="retail" and ("  |  "..(model.pvpKnown and F("%d PvP changes",#model.pvp) or L("PvP talents unavailable"))) or ""));y=y+96
        if state.expanded[2]then
            for _,list in ipairs({model.talents,model.pvp})do for _,g in ipairs(list)do index=index+1;y=Row(index,y,w,TalentName(g),TalentDetail(g),TalentValue(g.left),TalentValue(g.right),false,false)end end
        end
        Card(3,0,y,w,82,L(state.current and "Current gear has no duel outcome." or "Recorded results and comparable metrics only. Changes do not establish cause."));y=y+88
        if state.expanded[3] and not state.current then
            for _,g in ipairs(E.Performance(r,other))do
                local function Value(v)if g.time then return F("%.2fs",v/1000)end;return outcomes[v] and L(outcomes[v]) or tostring(v)end
                index=index+1;y=Row(index,y,w,L(g.label),L("Selected duel  |  Comparison target"),Value(g.left),Value(g.right),false,false)
            end
        end
        return Note(w,y,L(state.error or (model.same and "Same readable loadout snapshot. This does not imply identical gameplay." or "Enchant and gem differences refer to recorded link fields only. Other link changes may include metadata.")))
    end
    local function Evolution(r,id,w)
        Put(heading,body,0,0,w,25,L("Loadout Evolution"));heading:Show()
        local ids,seen={},{}
        for _,saved in ipairs({false,true})do for _,key in ipairs(ns.Settings.GetAcademyReviewIDs(saved))do
            if not seen[key]then local s=ns.Settings.GetAcademyReviewSummary(key);if s and s.client==r.client and s.scope==r.scope then ids[#ids+1]=key;seen[key]=true end end
        end end
        table.sort(ids,function(a,b)return a>b end)
        local y=35;local limit=math.min(#ids,100)
        for i=1,limit do
            local newer=ns.Settings.GetAcademyReviewByID(ids[i])
            local older=ids[i+1] and ns.Settings.GetAcademyReviewByID(ids[i+1])
            local m=E.Compare(older,newer)
            local p=state.history[i]
            if not p then p=Panel(body);p.title=Text(p,15,C.pale);p.detail=Text(p,12,C.text);state.history[i]=p end
            if newer then
                local detail=not newer.loadout and L("No loadout recorded") or not older and L("Earliest retained snapshot") or not m and L("Previous loadout unavailable") or m.same and L("Same readable build as previous recording") or F("%d replaced, %d modified, %d moved, %d unknown slots",m.counts.replaced,m.counts.modified,m.counts.moved,m.counts.unknown)
                At(p,body,0,y,w,68);Put(p.title,p,12,8,w-24,22,Summary(newer,ids[i]));Put(p.detail,p,12,32,w-24,30,detail);p:Show();y=y+75
            end
        end
        return Note(w,y,L("Retained recent and saved recordings only. No additional archive.")..(#ids>limit and " "..L("Showing newest 100.") or ""))
    end
    function M.Draw(r,id,w)
        Hide();root:Show()
        if state.id~=id then state.id=id;state.index=1;state.current=nil;state.error=nil end
        state.record=r;state.candidates=E.Candidates(r,id,ns.Settings);state.index=math.min(math.max(1,state.index),math.max(1,#state.candidates))
        At(header,root,0,0,w,54);Put(title,header,12,7,w-24,23,L(outcomes[r.outcome] or "Unknown"))
        Put(meta,header,12,32,w-24,18,F("%s  |  %.2fs including countdown  |  %d recorded events",r.client=="retail" and "Retail" or "Forever",r.elapsed/1000,#r.rows));header:Show()
        local bw=(w-12)/3
        for i,b in ipairs(state.nav)do At(b,root,(i-1)*(bw+6),62,bw,30);b:SetAlpha(state.tab==i and 1 or .65);b.label:SetTextColor(unpack(state.tab==i and C.pale or C.muted));b:Show()end
        At(body,root,0,102,w,1)
        local h=state.tab==1 and overview.Draw(r,id,w) or state.tab==2 and Compare(r,id,w) or Evolution(r,id,w)
        body:SetSize(w,h);root:SetSize(w,h+102);return h+102
    end
    return M
end
