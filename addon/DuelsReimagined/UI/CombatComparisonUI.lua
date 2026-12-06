local _,ns=...
-- Presentation of the existing read-only comparison projection.
local S,C=ns.Style,ns.Style.color
local U={};ns.CombatComparisonUI=U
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
    if type(ms)~="number" then return "Not observed" end
    return string.format("%.1fs",ms/1000)
end
local function Class(r)
    local class=r.evidence and r.evidence.opponentClass
    return class,(class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or (class and class:sub(1,1)..class:sub(2):lower()) or "Class not observed"
end
local function DateLabel(r,history)
    if r.scope~="LOCAL" or not history or history.scope~="LOCAL" or r.client~=history.client or r.historyOwner~=history.character or not r.historyID then return "Date not recorded" end
    local found
    for _,row in ipairs(history.history or {})do
        if row.id==r.historyID then if found then return "Date unavailable" end;found=row end
    end
    if not found or type(found.time)~="number" or found.time<1 or found.time>4102444800 then return "Date not recorded" end
    local fmt=date or (os and os.date)
    if fmt then local ok,v=pcall(fmt,"!%d %b %Y",found.time);if ok then return v.." UTC" end end
    return "Date unavailable"
end
local function MakeHeader(root)
    local f=Panel(root);f.tag=Text(f,12,C.muted,"CENTER");f.icon=f:CreateTexture(nil,"ARTWORK")
    f.name=Text(f,19,C.pale,"CENTER");f.outcome=Text(f,23,C.pale,"CENTER");f.meta=Text(f,12,C.text,"CENTER",true)
    function f.Paint(r,id,w,h,tag,history)
        local class,name=Class(r);f.icon:SetTexture(class and ("Interface\\Icons\\ClassIcon_"..class) or "Interface\\Icons\\INV_Misc_QuestionMark")
        f.icon:SetTexCoord(.07,.93,.07,.93)
        Put(f.tag,f,8,7,w-16,20,tag.." • #"..id)
        At(f.icon,f,(w-40)/2,31,40,40)
        Put(f.name,f,6,74,w-12,24,name)
        Put(f.outcome,f,6,100,w-12,28,(labels[r.outcome] or labels.unknown):upper(),r.outcome=="won" and GREEN or r.outcome=="lost" and RED or C.pale)
        Put(f.meta,f,8,132,w-16,35,Time(r.elapsed).." elapsed • "..DateLabel(r,history),C.text,true)
    end
    return f
end
local function NewGraph(root)
    local g=Panel(root);g.title=Text(g,18,C.pale);g.legend=Text(g,12,C.text);g.hint=Text(g,12,C.muted,"LEFT",true)
    g.ticks={};g.times={};g.grids={};g.points={};g.lines={}
    for i=1,5 do g.ticks[i]=Text(g,10,C.muted,"RIGHT");g.times[i]=Text(g,10,C.muted,"CENTER")
        g.grids[i]=g:CreateTexture(nil,"BACKGROUND");g.grids[i]:SetColorTexture(.55,.43,.27,.25) end
    function g.Paint(model,w)
        Put(g.title,g,12,8,w-24,24,"Health comparison")
        Put(g.legend,g,12,36,w-24,20,"|cff80dc7aSelected duel|r   |cffed776bComparison duel|r")
        local x0,y0,pw,ph=46,70,math.max(1,w-62),132
        for i=1,5 do local y=y0+(i-1)*ph/4
            At(g.grids[i],g,x0,y,pw,1);Put(g.ticks[i],g,3,y-8,37,16,(100-(i-1)*25).."%")
            Put(g.times[i],g,math.max(0,math.min(w-48,x0+(i-1)*pw/4-24)),y0+ph+6,48,18,Time(model.elapsed*(i-1)/4))
        end
        for _,p in ipairs(g.points)do p:Hide() end
        for _,l in ipairs(g.lines)do l:Hide() end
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
        local hint=string.format("Readable health samples: %d / %d. Gaps are unknown; shorter recordings stop at their last sample.",#model.left.points,#model.right.points)
        if used==0 then hint="Health was not recorded or readable in either duel. No health curve is inferred." end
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
    local selection,other,history
    local function Button(p)
        local b=S.Action(p,"","footer",{plate="dark",tooltip=false,minimumFont=9,refitOnText=true})
        b:SetScript("OnClick",function(self)if self.id and self.ms~=nil then jump(self.id,self.ms,self.row)end end);return b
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
            cell.ms=m and m.ms;cell.row=m and m.event and m or nil
            cell.label:SetText(j==1 and a or b);cell:SetEnabled(m~=nil and cell.id~=nil)
            At(cell,p,lw+(j-1)*(cw+5),y,cw,29);cell:Show()
        end
    end
    function V.Hide(clear)
        root:Hide();HideRows(metrics);HideRows(spells)
        if clear then selection,other,history=nil,nil,nil end
    end
    function V.Draw(w,top,a,id,b,pid,m,index,total,visualPreview)
        root:Show();At(root,parent,0,top,w,1)
        Put(title,root,4,0,w-8,29,visualPreview and "VISUAL PREVIEW — Sample Duels" or "Compare Your Duels")
        if not m then
            selection,other,history=nil,nil,nil
            for _,p in ipairs({heads[1],heads[2],graph,metrics,spells,summary})do p:Hide()end
            Put(context,root,4,34,w-8,70,"Complete another eligible duel on this client or select a different saved duel.",C.muted,true)
            root:SetHeight(108);return top+108
        end
        if selection~=id or other~=pid then
            selection,other=id,pid;history=nil
            if not visualPreview and ns.CompetitiveStorage and ns.CompetitiveStorage.ReadLocalHistory then history=ns.CompetitiveStorage.ReadLocalHistory() end
        end
        local match=(m.sameOpponentClass and "Same opponent class" or "Opponent class match not established").." • "..(m.sameSpec and "Same recorded player spec" or "Player spec match not established").." • "..(m.sameBuild and "Same build" or "Build match not established")
        Put(context,root,4,32,w-8,53,visualPreview and ("Sample data — not saved; timeline links disabled.\n"..match) or ("Comparison "..index.." / "..total.." • "..(a.client=="retail" and "Retail" or "Forever")..(a.scope=="LOCAL_TEST" and " • TEST RECORDINGS" or " • Personal recordings").."\n"..match),C.muted,true)
        local cw=(w-8)/2
        for i,h in ipairs(heads)do At(h,root,(i-1)*(cw+8),90,cw,176);h:Show();h.Paint(i==1 and a or b,i==1 and id or pid,cw,176,i==1 and "Selected duel" or "Comparison duel",history)end
        local jumpID,jumpPrior=id,pid
        if visualPreview then jumpID,jumpPrior=nil,nil end
        local y=276
        At(graph,root,0,y,w,277);graph:Show();y=y+graph.Paint(m,w)+10
        local function hp(d)return d.low and string.format("%.0f%%",d.low.health) or "Not observed" end
        local items={{"Lowest sampled health",hp(m.left),hp(m.right),m.left.low,m.right.low},
            {"First defensive",Time(m.left.defense and m.left.defense.ms),Time(m.right.defense and m.right.defense.ms),m.left.defense,m.right.defense},
            {"Interrupted cast events",tostring(m.current.interrupts),tostring(m.previous.interrupts)}}
        for i,name in ipairs(ns.CombatReviewAnalysis.roles)do items[#items+1]={name.." activations",tostring(m.current.counts[i]),tostring(m.previous.counts[i])}end
        local mh=50+#items*35
        At(metrics,root,0,y,w,mh);metrics:Show();Put(metrics.title,metrics,12,8,w-24,25,"Recorded metrics • selected / comparison")
        HideRows(metrics)
        for i,r in ipairs(items)do RowPaint(metrics,i,40+(i-1)*35,w,r[1],r[2],r[3],jumpID,jumpPrior,r[4],r[5])end
        y=y+mh+10
        local n=math.min(12,#m.shared);local sh=50+math.max(1,n)*39
        At(spells,root,0,y,w,sh);spells:Show();Put(spells.title,spells,12,8,w-24,25,"Shared abilities • count / first use")
        HideRows(spells);spells.empty:SetShown(n==0)
        if n==0 then Put(spells.empty,spells,12,38,w-24,34,"No matching observed spell IDs in these recordings.",C.muted,true) end
        for i=1,n do local r=m.shared[i];RowPaint(spells,i,38+(i-1)*39,w,r.name,r.left.." • "..Time(r.firstLeft.ms),r.right.." • "..Time(r.firstRight.ms),jumpID,jumpPrior,r.firstLeft,r.firstRight)end
        y=y+sh+10
        local words=ns.Narrative and ns.Narrative.Comparison and ns.Narrative.Comparison(m) or "Compare observations, not skill grades. Different lengths and recording coverage affect counts."
        local h=math.max(92,math.ceil(#words/math.max(15,(w-24)/7))*19+16)
        At(summary,root,0,y,w,h+40);summary:Show();Put(summary.title,summary,12,8,w-24,25,"What changed?")
        Put(summary.body,summary,12,39,w-24,h-4,words,C.text,true)
        y=y+h+50;root:SetHeight(y);return top+y
    end
    return V
end

-- TEMPORARY S23 VISUAL PREVIEW. Detached sample values only; never supplied
-- to the archive, recorder, profile, ranking, feedback or timeline owners.
-- Remove this helper and its dashboard entry point after visual acceptance.
function U.VisualPreview(client)
    local function Sample(outcome,health,defense)
        local record={scope="LOCAL_TEST",client=client,state="Completed",outcome=outcome,elapsed=(#health-1)*1500,
            rows={},evidence={class="PRIEST",spec=258,opponentClass="WARRIOR",samples={},cooldowns={}}}
        for i,v in ipairs(health)do
            record.evidence.samples[i]={ms=(i-1)*1500,health=v>=0 and v or nil}
        end
        local function Cast(ms,id,name,event)
            record.rows[#record.rows+1]={ms=ms,id=id,name=name,event=event or "success"}
        end
        for ms=3000,record.elapsed-2000,4500 do Cast(ms,589,"Shadow Word: Pain") end
        for ms=6000,record.elapsed-1000,6000 do Cast(ms,8092,"Mind Blast") end
        Cast(defense,17,"Power Word: Shield");Cast(defense+12000,17,"Power Word: Shield")
        Cast(defense+3000,2061,"Flash Heal");Cast(15000,8122,"Psychic Scream")
        Cast(23000,8092,"Mind Blast","interrupted")
        if outcome=="lost" then Cast(29000,2061,"Flash Heal","interrupted") end
        table.sort(record.rows,function(a,b)return a.ms<b.ms end)
        return record
    end
    return Sample("won",{100,100,98,93,86,89,82,73,71,77,64,57,38,27,17,14,24,32,49,63,59,65,56,47,-1,42,38,45,59,69,67,61,72,78,75,82,83,78,87,91,92,89,96,92,88,94,96,98,97},18000),
        Sample("lost",{100,100,93,89,84,76,71,68,64,70,53,49,43,33,26,21,34,41,37,48,38,33,26,17,12,19,24,18,14,9,6,10,5,3,1},30000)
end
