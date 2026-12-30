local _,ns=...
-- Presentation of the existing read-only comparison projection.
local S,C=ns.Style,ns.Style.color
local U={};ns.CombatComparisonUI=U
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local function F(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local GREEN,RED={.49,.86,.48,1},{.92,.43,.38,1}
local labels={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown outcome"}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9});return f
end
local function Text(p,size,color,align,wrap)
    local t=S.Text(p,"",size,color or C.text);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(wrap==true);return t
end
local function Put(t,p,x,y,w,h,value,color,wrap)
    At(t,p,x,y,w,h);t:SetText(value or "");if color then t:SetTextColor(unpack(color))end
    S.ConstrainText(t,w,h,9,wrap==true)
end
local function Time(ms)
    if type(ms)~="number" then return L("Not observed") end
    return F("%.1fs",ms/1000)
end
local function Class(r)
    local class=r.evidence and r.evidence.opponentClass
    if class and ns.CompetitorCards then return class,ns.CompetitorCards.ClassLabel(class) end
    return class,(class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or (class and class:sub(1,1)..class:sub(2):lower()) or L("Class not observed")
end
local function DateLabel(r,history)
    if r.scope~="LOCAL" or not history or history.scope~="LOCAL" or r.client~=history.client or r.historyOwner~=history.character or not r.historyID then return L("Date not recorded") end
    local found
    for _,row in ipairs(history.history or {})do
        if row.id==r.historyID then if found then return L("Date unavailable") end;found=row end
    end
    if not found or type(found.time)~="number" or found.time<1 or found.time>4102444800 then return L("Date not recorded") end
    local fmt=date or (os and os.date)
    if ns.Localization and ns.Localization.Date then
        local value=ns.Localization.Date("!%d %b %Y",found.time,fmt)
        return value and F("%s UTC",value) or L("Date unavailable")
    end
    if fmt then local ok,v=pcall(fmt,"!%d %b %Y",found.time);if ok then return v.." UTC" end end
    return L("Date unavailable")
end
local function MakeHeader(root)
    local f=Panel(root);f.tag=Text(f,12,C.muted,"CENTER");f.icon=f:CreateTexture(nil,"ARTWORK")
    f.name=Text(f,19,C.pale,"CENTER");f.outcome=Text(f,23,C.pale,"CENTER");f.meta=Text(f,12,C.text,"CENTER",true)
    function f.Paint(r,id,w,h,tag,history)
        local class,name=Class(r);f.icon:SetTexture(class and ("Interface\\Icons\\ClassIcon_"..class) or "Interface\\Icons\\INV_Misc_QuestionMark")
        f.icon:SetTexCoord(.07,.93,.07,.93)
        Put(f.tag,f,8,7,w-16,20,F("%s • #%s",L(tag),tostring(id)))
        At(f.icon,f,(w-40)/2,31,40,40)
        Put(f.name,f,6,74,w-12,24,name)
        Put(f.outcome,f,6,100,w-12,28,L((labels[r.outcome] or labels.unknown):upper()),r.outcome=="won" and GREEN or r.outcome=="lost" and RED or C.pale)
        Put(f.meta,f,8,132,w-16,35,F("%s incl. countdown",Time(r.elapsed)).." • "..(ns.CombatReviewAnalysis.Missing and ns.CombatReviewAnalysis.Missing(r)>0 and L("Partial recording") or DateLabel(r,history)),C.text,true)
    end
    return f
end
local function NewGraph(root)
    local g=Panel(root);g.title=Text(g,18,C.pale);g.legend=Text(g,12,C.text);g.hint=Text(g,12,C.muted,"LEFT",true)
    g.ticks={};g.times={};g.grids={};g.points={};g.lines={}
    for i=1,5 do g.ticks[i]=Text(g,10,C.muted,"RIGHT");g.times[i]=Text(g,10,C.muted,"CENTER")
        g.grids[i]=g:CreateTexture(nil,"BACKGROUND");g.grids[i]:SetColorTexture(.55,.43,.27,.25) end
    function g.Paint(model,w)
        Put(g.title,g,12,8,w-24,24,L("Health comparison"))
        local empty=#model.left.points+#model.right.points==0
        for _,p in ipairs(g.points)do p:Hide() end
        for _,l in ipairs(g.lines)do l:Hide() end
        for i=1,5 do
            for _,part in ipairs({g.grids[i],g.ticks[i],g.times[i]}) do
                if empty then part:Hide() else part:Show() end
            end
        end
        if empty then
            g.legend:Hide();g:SetHeight(84)
            Put(g.hint,g,12,35,w-24,40,L("Health was not recorded or readable in either duel. No health curve is inferred."),C.muted,true)
            return 84
        end
        g.legend:Show()
        Put(g.legend,g,12,36,w-24,20,"|cff80dc7a"..L("Selected duel").."|r   |cffed776b"..L("Comparison duel").."|r")
        local x0,y0,pw,ph=46,70,math.max(1,w-62),132
        for i=1,5 do local y=y0+(i-1)*ph/4
            At(g.grids[i],g,x0,y,pw,1);Put(g.ticks[i],g,3,y-8,37,16,(100-(i-1)*25).."%")
            Put(g.times[i],g,math.max(0,math.min(w-48,x0+(i-1)*pw/4-24)),y0+ph+6,48,18,Time(model.elapsed*(i-1)/4))
        end
        local used,lines=0,0
        local function XY(sample)return x0+pw*sample.ms/math.max(1,model.elapsed),y0+ph*(1-sample.health/100)end
        for i,d in ipairs({model.left,model.right})do
            local color=i==1 and GREEN or RED
            for _,sample in ipairs(d.points)do
                used=used+1;local t=g.points[used]
                if not t then t=g:CreateTexture(nil,"ARTWORK",nil,2);g.points[used]=t end
                local x,y=XY(sample);t:SetColorTexture(color[1],color[2],color[3],.95);At(t,g,x-1.5,y-1.5,3,3);t:Show()
            end
            for _,pair in ipairs(d.segments)do
                if not g.CreateLine then break end
                local l=g.lines[lines+1]
                if not l then local ok,value=pcall(g.CreateLine,g,nil,"ARTWORK",nil,1);if not ok or not value then break end;l=value;g.lines[lines+1]=l end
                local x,y=XY(pair[1]);local x2,y2=XY(pair[2])
                local ok=pcall(function()l:SetThickness(1.7);l:SetColorTexture(color[1],color[2],color[3],.85)
                    l:SetStartPoint("TOPLEFT",g,x,-y);l:SetEndPoint("TOPLEFT",g,x2,-y2)end)
                if ok then lines=lines+1;l:Show() else l:Hide();break end
            end
        end
        local hint=F("Readable health samples: %d / %d. Gaps are unknown; shorter recordings stop at their last sample.",model.left.samples or #model.left.points,model.right.samples or #model.right.points)
        Put(g.hint,g,12,232,w-24,35,hint,C.muted,true)
        return 277
    end
    return g
end
function U.New(parent,jump)
    local root=CreateFrame("Frame",nil,parent);root:Hide()
    local V={};local title=Text(root,19,C.pale);local context=Text(root,12,C.muted,"LEFT",true)
    local heads={MakeHeader(root),MakeHeader(root)}
    local graph=NewGraph(root)
    local metrics=Panel(root);metrics.title=Text(metrics,17,C.pale);metrics.rows={}
    local spells=Panel(root);spells.title=Text(spells,17,C.pale);spells.rows={};spells.empty=Text(spells,12,C.muted,"LEFT",true)
    local summary=Panel(root);summary.title=Text(summary,17,C.pale);summary.body=Text(summary,13,C.text,"LEFT",true)
    local burst=Panel(root);burst.title=Text(burst,17,C.pale);burst.hint=Text(burst,12,C.muted,"LEFT",true);burst.rows={}
    local burstViolet={.76,.56,.98,1}
    local selection,other,history
    local currentClient,otherClient
    local function Button(p)
        local b=S.Action(p,"","footer",{plate="dark",tooltip=false,minimumFont=9,refitOnText=true})
        b:SetScript("OnClick",function(self)if self.id and self.ms~=nil then jump(self.id,self.ms,self.row)end end)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(b,function(self)
            if self.row then return self.row,self.client,L("Click to inspect the recorded event.")end
        end)end
        return b
    end
    local function Row(panel,i)
        local r=panel.rows[i]
        if not r then r={name=Text(panel,12,C.text),a=Button(panel),b=Button(panel)};panel.rows[i]=r end
        return r
    end
    local function HideRows(panel)
        for _,r in ipairs(panel.rows)do r.name:Hide();r.a:Hide();r.b:Hide();r.a.id=nil;r.b.id=nil;r.a.row=nil;r.b.row=nil;r.a.ms=nil;r.b.ms=nil end
    end
    local function RowPaint(p,i,y,w,name,a,b,id,pid,ma,mb)
        local r=Row(p,i);local lw=math.floor(w*.40);local cw=(w-lw-30)/2
        Put(r.name,p,10,y,lw-10,32,name);r.name:Show()
        for j,cell in ipairs({r.a,r.b})do
            local m
            if j==1 then m=ma else m=mb end
            if j==1 then cell.id=id else cell.id=pid end
            cell.ms=m and m.ms;cell.row=m and m.event and m or nil;cell.client=j==1 and currentClient or otherClient
            cell.label:SetText(j==1 and a or b);cell:SetEnabled(m~=nil and cell.id~=nil)
            At(cell,p,lw+(j-1)*(cw+5),y,cw,29);cell:Show()
        end
    end
    local function DrawBurst(model,y,w,id,pid)
        HideRows(burst)
        if not model or #model.rows==0 then burst:Hide();return y end
        local items={}
        local function Start(d)
            if not d then return L("Not observed") end
            return Time(d.ms)..(d.activation and " • "..L("cast") or not d.started and " • "..L("partial") or "")
        end
        local function Span(d)
            if not d or d.activation then return "—" end
            return Time(d.span)..(d.complete and "" or " • "..L("partial"))
        end
        local function Overlap(d)
            if not d or d.activation then return "—" end
            return d.overlap>0 and (Time(d.overlap)..(d.complete and "" or " • "..L("partial"))) or L("None observed")
        end
        for _,v in ipairs(model.rows)do
            items[#items+1]={name=F("%s • first observed",v.name),a=Start(v.left),b=Start(v.right),ma=v.left,mb=v.right,heading=true}
            items[#items+1]={name="   "..L("Observed span"),a=Span(v.left),b=Span(v.right),ma=v.left,mb=v.right}
            items[#items+1]={name="   "..L("Combined-effect overlap"),a=Overlap(v.left),b=Overlap(v.right),ma=v.left,mb=v.right}
        end
        local h=90+#items*35
        At(burst,root,0,y,w,h);burst:Show()
        Put(burst.title,burst,12,8,w-24,25,L("Burst windows • selected / comparison"),burstViolet)
        Put(burst.hint,burst,12,34,w-24,47,L(model.context).." "..L("First observed aura window per effect; cast-only if unavailable. Partial spans are not full durations. Click a value to inspect the timeline."),C.muted,true)
        for i,v in ipairs(items)do
            RowPaint(burst,i,82+(i-1)*35,w,v.name,v.a,v.b,id,pid,v.ma,v.mb)
            burst.rows[i].name:SetTextColor(unpack(v.heading and burstViolet or C.text))
        end
        return y+h+10
    end
    function V.Hide(clear)
        root:Hide();HideRows(metrics);HideRows(spells);HideRows(burst);burst:Hide()
        if clear then selection,other,history=nil,nil,nil end
    end
    function V.Draw(w,top,a,id,b,pid,m,index,total)
        root:Show();At(root,parent,0,top,w,1)
        Put(title,root,4,0,w-8,29,L("Compare Your Duels"))
        if not m then
            selection,other,history=nil,nil,nil
            for _,p in ipairs({heads[1],heads[2],graph,metrics,spells,summary,burst})do p:Hide()end
            HideRows(burst)
            Put(context,root,4,34,w-8,70,L("Complete another eligible duel on this client or select a different saved duel."),C.muted,true)
            root:SetHeight(108);return top+108
        end
        if selection~=id or other~=pid then
            selection,other=id,pid;history=nil
            if ns.CompetitiveStorage and ns.CompetitiveStorage.ReadLocalHistory then history=ns.CompetitiveStorage.ReadLocalHistory() end
        end
        currentClient,otherClient=a.client,b.client
        local match=L(m.sameOpponentClass and "Same opponent class" or "Opponent class match not established").." • "..L(m.sameSpec and "Same recorded player spec" or "Player spec match not established").." • "..L(m.sameBuild and "Same build" or "Build match not established")
        Put(context,root,4,32,w-8,53,F("Comparison %d / %d • %s • %s",index,total,a.client=="retail" and "Retail" or "Forever",L(a.scope=="LOCAL_TEST" and "TEST RECORDINGS" or "Personal recordings")).."\n"..match,C.muted,true)
        local cw=(w-8)/2
        for i,h in ipairs(heads)do At(h,root,(i-1)*(cw+8),90,cw,176);h:Show();h.Paint(i==1 and a or b,i==1 and id or pid,cw,176,i==1 and "Selected duel" or "Comparison duel",history)end
        local y=276
        At(graph,root,0,y,w,277);graph:Show();y=y+graph.Paint(m,w)+10
        local function hp(d)return d.low and string.format("%.0f%%",d.low.health) or L("Not observed") end
        local items={{L("Lowest sampled health"),hp(m.left),hp(m.right),m.left.low,m.right.low},
            {L("First defensive"),Time(m.left.defense and m.left.defense.ms),Time(m.right.defense and m.right.defense.ms),m.left.defense,m.right.defense},
            {L("Interrupted cast events"),tostring(m.current.interrupts),tostring(m.previous.interrupts)}}
        for i,name in ipairs(ns.CombatReviewAnalysis.roles)do items[#items+1]={F("%s activations",L(name)),tostring(m.current.counts[i]),tostring(m.previous.counts[i])}end
        if m.metrics and ns.CombatReviewMetrics then
            for _,r in ipairs(m.metrics.rows)do items[#items+1]={(r.estimate and "≈ " or "")..L(r.label),ns.CombatReviewMetrics.Format(r.left),ns.CombatReviewMetrics.Format(r.right)} end
        end
        local mh=50+#items*35
        At(metrics,root,0,y,w,mh);metrics:Show();Put(metrics.title,metrics,12,8,w-24,25,L("Recorded metrics • selected / comparison"))
        HideRows(metrics)
        for i,r in ipairs(items)do RowPaint(metrics,i,40+(i-1)*35,w,r[1],r[2],r[3],id,pid,r[4],r[5])end
        y=y+mh+10
        y=DrawBurst(m.burst,y,w,id,pid)
        local n=math.min(12,#m.shared);local sh=50+math.max(1,n)*39
        At(spells,root,0,y,w,sh);spells:Show();Put(spells.title,spells,12,8,w-24,25,L("Shared abilities • count / first use"))
        HideRows(spells);spells.empty:SetShown(n==0)
        if n==0 then Put(spells.empty,spells,12,38,w-24,34,L("No matching observed spell IDs in these recordings."),C.muted,true) end
        for i=1,n do local r=m.shared[i];RowPaint(spells,i,38+(i-1)*39,w,r.name,r.left.." • "..Time(r.firstLeft.ms),r.right.." • "..Time(r.firstRight.ms),id,pid,r.firstLeft,r.firstRight)end
        y=y+sh+10
        local words=ns.Narrative and ns.Narrative.Comparison and ns.Narrative.Comparison(m) or L("Compare observations, not skill grades. Different lengths and recording coverage affect counts.")
        local h=math.max(92,math.ceil(#words/math.max(15,(w-24)/7))*19+16)
        At(summary,root,0,y,w,h+40);summary:Show();Put(summary.title,summary,12,8,w-24,25,L("What changed?"))
        Put(summary.body,summary,12,39,w-24,h-4,words,C.text,true)
        y=y+h+50;root:SetHeight(y);return top+y
    end
    return V
end
