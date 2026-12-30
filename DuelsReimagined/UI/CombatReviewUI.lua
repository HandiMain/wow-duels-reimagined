local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
-- Read-only projection of the latest validated local diagnostic, not a second recorder.
local S,W,C=ns.Style,ns.Widgets,ns.Style.color
local R={};ns.CombatReviewUI=R
local Analysis=ns.CombatReviewAnalysis
local LANE_LEFT,LANE_RIGHT,LANE_TOP,LANE_STEP=100,26,53,35
local function TrackWidth(w)return math.max(1,w-LANE_LEFT-LANE_RIGHT)end
local labels={success="Successful cast",start="Cast started",stop="Cast stopped",interrupted="Cast interrupted",channel_start="Channel started",channel_stop="Channel stopped",empower_start="Empower started",empower_stop="Empower stopped"}
local outcomes={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown result"}
local filters={{"all","All Events"},{"burst","Burst Windows"},{"success","Successful Casts"},{"cast","Cast Details"},{"channel","Channels"}}
local categories={{key="all",label="All ability types"},{key="important",label="Important abilities"},{key="offense",label="Offensive"},{key="defense",label="Defensive"},{key="control",label="Crowd control"},{key="interrupt",label="Interrupt"},{key="healing",label="Healing"},{key="mobility",label="Mobility"},{key="dispel",label="Dispel"},{key="escape",label="Escape"},{key="utility",label="Utility"},{key="unknown",label="Unknown"}}
function R.CategoryChoices()
    local out={};for i,v in ipairs(categories)do out[i]={key=v.key,label=L(v.label)}end
    return out
end
local function CurrentClient(client)
    return ns.Client and ((client=="retail" and ns.Client.IsRetail and ns.Client.IsRetail()) or (client=="forever" and ns.Client.IsForever and ns.Client.IsForever()))
end
local function IsChannel(e)return e=="channel_start" or e=="channel_stop" or e=="empower_start" or e=="empower_stop" end
local function Time(ms)return string.format("%.2fs",ms/1000)end
-- Knowledge is presentation-only; the raw recorder remains authoritative.
function R.KnowledgeLines(client,id)
    local K=ns.AbilityKnowledge
    local entry=K and K.Get(client,id)
    if not entry then return {L("Unclassified ability"), L("This ability has not been categorized yet.")},nil end
    local scope=entry.client=="retail" and "Retail" or "Forever"
    local title=K.CategoryText(entry,L).." | "..scope..(entry.rank and F(" | Rank %s",tostring(entry.rank)) or "")
    return {"|cffffda8b"..L("Ability knowledge").."|r",title,L(entry.purpose)},entry
end
local function DisplayLabel(item)
    if item.group and item.group.channel and item.group.channel.approximate then
        local source=item.label:match("^(.-) %(linked%)$")
        if source then return F("%s (linked)",L(source)) end
    end
    return L(item.label)
end
local function LabelFor(row,client)
    local effect=ns.AbilityKnowledge.NonActivationLabel(client,row)
    if effect then return effect end
    if row.event=="interrupted" then return row.nearEnd and "Interrupted near duel end" or "Cast interrupted" end
    return labels[row.event] or "Observed event"
end
-- Existing timestamp notes remain the storage owner. Only exact displayed
-- event times become clickable; handwritten unmatched times stay plain text.
function R.NoteMarkers(record,text)
    local rows,seen,out={},{},{}
    if not record or type(text)~="string" then return out end
    for _,row in ipairs(record.rows) do local t=Time(row.ms);if not rows[t] then rows[t]=row end end
    for line in (text.."\n"):gmatch("([^\n]*)\n") do
        local t,body=line:match("^%[(%d+%.%d%ds)%]%s*(.*)$")
        if t and rows[t] and not seen[t] and body:find("%S") then
            seen[t]=true;out[#out+1]={ms=rows[t].ms,row=rows[t],text=body:sub(1,100)}
        end
    end
    table.sort(out,function(a,b)return a.ms<b.ms end)
    return out
end
-- Normal casts use exact references; explicit channel windows share the analysis projection.
function R.Prepare(record)
    local groups,all,byKey={},{},{}
    local _,channelMap=Analysis.Channels(record)
    local links=Analysis.ExecutePairs(record)
    for i,row in ipairs(record.rows) do
        local channel=channelMap[i]
        local key=links[row] and ("execute:"..(links[row]==row and i or i-1)) or channel and ("channel:"..channel.first) or (row.ref and ("cast:"..row.ref..":"..row.id) or ("row:"..i))
        local g=groups[key]
        if not g then g={key=key,rows={},first=row,events={},channel=channel};groups[key]=g end
        g.rows[#g.rows+1]=row;g.events[row.event]=row
        local item={key="raw:"..i,group=g,row=row,ms=row.ms,label=LabelFor(row,record.client)}
        all[#all+1]=item;byKey[item.key]=item
    end
    return {record=record,all=all,byKey=byKey}
end
function R.Project(record,raw,filter,query,category,currentNames,prepared)
    if not prepared or prepared.record~=record then prepared=R.Prepare(record) end
    local byKey={};for key,item in pairs(prepared.byKey)do byKey[key]=item end
    query=(query or ""):lower()
    local out,seen={},{}
    for _,item in ipairs(prepared.all) do
        local g,row=item.group,item.row
        local event=row.event
        local include=filter=="all" or filter=="burst" or filter=="success" and event=="success" or filter=="cast" and (event=="start" or event=="stop" or event=="interrupted") or filter=="channel" and IsChannel(event)
        local matches=not category or category=="all" or ns.AbilityKnowledge and ns.AbilityKnowledge.Matches and ns.AbilityKnowledge.Matches(record.client,row,category)
        local currentName=currentNames and currentNames[row.id]
        if include and matches and (raw or not ns.AbilityKnowledge.NonActivationLabel(record.client,row)) and (query=="" or row.name:lower():find(query,1,true) or tostring(row.id):find(query,1,true) or currentName and currentName:lower():find(query,1,true)) then
            if raw then out[#out+1]=item
            elseif not seen[g.key] then
                seen[g.key]=true
                -- In filtered views use the first matching event; grouped details retain all observed events.
                local label=LabelFor(row,record.client)
                if #g.rows>1 and filter=="all" then
                    if g.events.interrupted then label=LabelFor(g.events.interrupted,record.client)
                    elseif g.events.success then label="Successful cast"
                    else label="Cast events" end
                end
                if g.channel then
                    local c=g.channel
                    label=c.finish and (c.finish.event=="interrupted" and "Channel interrupted" or "Channeled") or "Channel end unknown"
                    if c.approximate then label=label.." (linked)" end
                    if filter=="all" or filter=="channel" then row=c.start end
                end
                local v={key=g.key,group=g,row=row,ms=row.ms,label=label,order=#out+1}
                out[#out+1]=v;byKey[v.key]=v
            end
        end
    end
    -- A channel may be encountered through a preceding cast edge but displayed
    -- at its observed start. Keep the list chronological, preserving tie order.
    if not raw then
        table.sort(out,function(a,b)if a.ms==b.ms then return a.order<b.order end;return a.ms<b.ms end)
    end
    return out,byKey
end
-- Selected-duel library is a projection of the current event filters.
-- Ranks/replacements share only explicitly researched families, never names.
function R.Library(record,items,analysis)
    local groups,out,uses={}, {}, {}
    for _,v in ipairs(analysis and analysis.uses or {})do uses[v.id]=#v.times end
    for _,item in ipairs(items)do
        local row=item.row
        local family=ns.AbilityKnowledge and ns.AbilityKnowledge.Family and ns.AbilityKnowledge.Family(record.client,row.id) or tostring(row.id)
        local g=groups[family]
        if not g then g={key=family,row=row,ms=item.ms,items={},variants={},ids={},activations=0};groups[family]=g;out[#out+1]=g end
        g.items[#g.items+1]=item
        if not g.ids[row.id] then
            g.ids[row.id]=true;g.variants[#g.variants+1]=row.id;g.activations=g.activations+(uses[row.id] or 0)
        end
    end
    table.sort(out,function(x,y)if x.activations~=y.activations then return x.activations>y.activations end;if x.ms~=y.ms then return x.ms<y.ms end;return x.key<y.key end)
    return out
end
function R.Duration(group)
    if group.channel then
        local c=group.channel
        if c.finish then return c.finish.ms-c.start.ms end
        return nil
    end
    local e=group.events
    -- Success or matching stop is a boundary, not a verified cast effect.
    local a,b=e.start,e.success or e.stop or e.interrupted
    if not a then a,b=e.channel_start,e.channel_stop end
    if not a then a,b=e.empower_start,e.empower_stop end
    if a and b and a.ref~=nil and a.ref==b.ref and b.ms>=a.ms then return b.ms-a.ms end
end
-- One bounded viewport for direct manipulation. All coordinates are local UI
-- pixels; time is in milliseconds. Zoom preserves the time under the cursor.
function R.Viewport(elapsed,zoom,start)
    elapsed=math.max(0,elapsed);zoom=math.max(1,math.min(8,zoom))
    local span=math.max(1,elapsed/zoom)
    return math.max(0,math.min(math.max(0,elapsed-span),start or 0)),span
end
function R.ZoomAt(elapsed,zoom,start,target,fraction)
    local left,span=R.Viewport(elapsed,zoom,start)
    target=math.max(1,math.min(8,target));fraction=math.max(0,math.min(1,fraction))
    local nextLeft=R.Viewport(elapsed,target,left+span*fraction-math.max(1,elapsed/target)*fraction)
    return target,nextLeft
end
function R.PanBy(elapsed,zoom,start,pixels,width)
    local _,span=R.Viewport(elapsed,zoom,start)
    return R.Viewport(elapsed,zoom,start-pixels*span/math.max(1,width))
end
-- Cluster only markers that would overlap. Each visible group travels at its
-- actual first timestamp rather than snapping to fixed screen bins.
function R.Bins(items,elapsed,zoom,start,width)
    local span
    start,span=R.Viewport(elapsed,zoom,start)
    local bins,positions={},{}
    local visible={}
    for i,item in ipairs(items) do
        if item.ms>=start and item.ms<=start+span then visible[#visible+1]={item=item,order=i} end
    end
    table.sort(visible,function(a,b) if a.item.ms==b.item.ms then return a.order<b.order end;return a.item.ms<b.item.ms end)
    for _,v in ipairs(visible) do
        local item=v.item;local x=(item.ms-start)/span*width
        local last=#bins
        if last>0 and (x-positions[last]<34 or last>=40) then
            bins[last][#bins[last]+1]=item
        else
            bins[last+1]={item};positions[last+1]=x
        end
    end
    return bins,#bins,start,span,positions
end
-- Keep the scroll height of the whole recording, but only create the
-- visible rows and one spare on either side. Native frames cannot be freed.
function R.VisibleRows(count,offset,height)
    local top=math.max(0,math.min(offset,math.max(0,count*44-height)))
    return math.max(1,math.floor(top/44)),math.min(count,math.ceil((top+height)/44)+1)
end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,t,size,color,wrap)
    local f=S.Text(p,L(t),size,color);f:SetWordWrap(wrap==true);return f
end
local function Bound(f,p,x,y,w,h,min)
    At(f,p,x,y,w,h);S.ConstrainText(f,math.max(1,w),math.max(1,h),min or 10)
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9});return f
end
local function Button(p,label,fn)
    local b=S.Action(p,L(label),"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,dark=C.window,corner=10,shine=.30,shade=.24,hover=C.gold,text=C.text,fontSize=13,minimumFont=9,tooltip=false,refitOnText=true})
    b:SetScript("OnClick",fn);return b
end
local function Icon(p)
    local t=p:CreateTexture(nil,"ARTWORK");ns.Chrome.Sharp(t);return t
end
local function PaintIcon(t,row,client)
    local icon=row and row.icon
    if not icon and row and CurrentClient(client) and ns.ReviewSpellInfo then local _,i=ns.ReviewSpellInfo.Identity(row.id);icon=i end
    t:SetTexture(icon and icon>0 and icon or "Interface\\Icons\\INV_Misc_QuestionMark")
end
function R.New(parent)
    local D={};local f=CreateFrame("Frame",nil,parent);f:Hide();D.frame=f
    local record,revision,items,selected,raw,filter,query,zoom,pan=nil,nil,{},nil,false,"all","",1,0
    local width,height=0,0;local changing=false;local savedNote="";local rowPool,markerPool,channelBars={},{},{}
    local annotationPool={};local reviewAnalysis
    local browse={role="all",library=false,groups={}}
    function browse.CancelStats()
        f:SetScript("OnUpdate",nil)
        browse.stats=nil
    end
    function browse.ClearProjection()
        browse.CancelStats()
        browse.prepared,browse.laneGroups,browse.noteMarkers,browse.noteText,browse.coverageData=nil,nil,nil,nil,nil
    end
    function browse.Prepared()
        if not browse.prepared then browse.prepared=R.Prepare(record) end
        return browse.prepared
    end
    function browse.Lanes()
        if not browse.laneGroups then
            local groups={};for i=1,#Analysis.roles do groups[i]={} end
            local timelineItems=filter=="burst" and R.Project(record,raw,"all",query,browse.role,browse.currentNames,browse.Prepared()) or items
            for _,item in ipairs(timelineItems)do local role=Analysis.Role(record.client,item.row);groups[role][#groups[role]+1]=item end
            browse.laneGroups=groups
        end
        return browse.laneGroups
    end
    function browse.Notes()
        if not browse.noteMarkers or browse.noteText~=savedNote then
            browse.noteText=savedNote;browse.noteMarkers=R.NoteMarkers(record,savedNote)
        end
        return browse.noteMarkers
    end
    D.burstIndex=1;D.burstOffset=0
    local Render,Select,Refilter,PaintTimeline,PaintList,PaintDetail
    local dragX,dragPan,dragMoved,dragRevision
    local summary=Panel(f);local crest=ns.Chrome.Icon(summary,"Hall")
    local outcome=Text(summary,"",23,C.pale);local client=Text(summary,"",12,C.muted)
    local metric={};for i,name in ipairs({"Elapsed (countdown)","Recorded events","Unavailable","Record limit"}) do
        metric[i]={name=Text(summary,name,11,C.muted),value=Text(summary,"",18,C.pale)}
    end
    local tools=CreateFrame("Frame",nil,f);local tabs={}
    for i,d in ipairs(filters) do local key=d[1];tabs[i]=Button(tools,d[2],function()filter=key;Refilter()end) end
    local rawButton=Button(tools,"Raw: Off",function()raw=not raw;Refilter()end)
    browse.roleButton=W.ChoiceControl and W.ChoiceControl(tools,190) or Button(tools,"All ability types",function()end)
    browse.roleButton:SetScript("OnClick",function(self)
        if not W.OpenChoices then return end
        W.OpenChoices(self,R.CategoryChoices(),browse.role,function(key)browse.role=key;Refilter()end)
    end)
    browse.libraryButton=Button(tools,"Ability library",function()browse.library=not browse.library;Refilter()end)
    browse.coverage=Text(tools,"",11,C.muted)
    local searchWell=Panel(tools);local search=CreateFrame("EditBox",nil,searchWell);search:SetAutoFocus(false);S.BindFont(search,13,false,C.text);search:SetMaxLetters(80);search:SetTextInsets(7,7,0,0)
    local placeholder=Text(searchWell,"Search spells...",12,C.muted);placeholder:SetPoint("LEFT",searchWell,"LEFT",8,0)
    search:SetScript("OnEscapePressed",function(self)self:ClearFocus()end);search:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    search:SetScript("OnTextChanged",function(self)if changing then return end;query=self:GetText() or "";placeholder:SetShown(query=="" and not self:HasFocus());Refilter()end)
    search:SetScript("OnEditFocusGained",function()placeholder:Hide()end)
    search:SetScript("OnEditFocusLost",function()placeholder:SetShown(query=="")end)
    local timeline=Panel(f);local timelineLabel=Text(timeline,"Timeline • Drag to pan · Wheel to zoom",13,C.pale)
    local zoomLabel=Text(timeline,"",12,C.muted);local ticks={};for i=1,5 do ticks[i]=Text(timeline,"",11,C.muted);ticks[i]:SetJustifyH("CENTER") end
    local annotationLabel=Text(timeline,"Notes",10,C.muted)
    local function StopDrag()
        dragX,dragPan,dragRevision=nil,nil,nil
        timeline:SetScript("OnUpdate",nil)
    end
    local function ZoomTo(target,fraction)
        if not record or record.elapsed<=0 then return end
        StopDrag();zoom,pan=R.ZoomAt(record.elapsed,zoom,pan,target,fraction or .5);PaintTimeline()
    end
    local function CursorX()
        return GetCursorPosition()/math.max(.01,timeline:GetEffectiveScale())
    end
    local function Wheel(_,delta)
        if not record or width<=0 then return end
        local left=timeline:GetLeft()
        local fraction=left and (CursorX()-left-LANE_LEFT)/TrackWidth(width) or .5
        ZoomTo(zoom*1.25^delta,fraction)
    end
    local function StartDrag(_,button)
        if button~="LeftButton" or not record then return end
        StopDrag();dragMoved=false
        if zoom<=1 or record.elapsed<=0 then return end
        dragX,dragPan,dragRevision=CursorX(),pan,revision
        timeline:SetScript("OnUpdate",function()
            if not dragX or not timeline:IsVisible() or not IsMouseButtonDown("LeftButton") or dragRevision~=revision then StopDrag();return end
            local dx=CursorX()-dragX
            if not dragMoved and math.abs(dx)<4 then return end
            dragMoved=true
            local nextPan=R.PanBy(record.elapsed,zoom,dragPan,dx,TrackWidth(width))
            if nextPan~=pan then pan=nextPan;PaintTimeline() end
        end)
    end
    local function EndDrag(_,button) if button=="LeftButton" then StopDrag() end end
    timeline:EnableMouse(true);timeline:EnableMouseWheel(true)
    timeline:SetScript("OnMouseDown",StartDrag);timeline:SetScript("OnMouseUp",EndDrag)
    timeline:SetScript("OnMouseWheel",Wheel);timeline:HookScript("OnHide",StopDrag)
    function D.SelectBurst(index)
        if not D.burstModel or not D.burstModel.windows[index]then return end
        D.burstIndex=index
        if filter=="burst" then Refilter()else PaintTimeline()end
        if D.burstDetails and D.burstDetails.width then D.burstDetails.Paint(D.burstModel,index,D.burstDetails.width)end
        if D.OnBurstChanged then D.OnBurstChanged()end
    end
    function D.GetBurst()return D.burstModel and D.burstModel.windows[D.burstIndex]end
    if ns.BurstReviewUI then
        D.burstTimeline=ns.BurstReviewUI.NewTimeline(timeline,D.SelectBurst,Wheel)
        D.burstDetails=ns.BurstReviewUI.NewDetails(f,D.SelectBurst,function(row)D.Jump(row)end)
    end
    local minus=Button(timeline,"−",function()ZoomTo(zoom/1.25,.5)end)
    local plus=Button(timeline,"+",function()ZoomTo(zoom*1.25,.5)end)
    local lanes={}
    for i,name in ipairs(Analysis.roles) do
        local line=timeline:CreateTexture(nil,"ARTWORK")
        local col=Analysis.colors[i];line:SetColorTexture(col[1],col[2],col[3],.48)
        local label=Text(timeline,name,12,col)
        lanes[i]={line=line,label=label}
    end
    local list=Panel(f);local listTitle=Text(list,"Observed spell events",17,C.pale);local columns=Text(list,"Time            Spell / Event",12,C.muted)
    local scroll=CreateFrame("ScrollFrame",nil,list);scroll:EnableMouseWheel(true);if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
    local canvas=CreateFrame("Frame",nil,scroll);canvas:SetSize(1,1);scroll:SetScrollChild(canvas)
    local function Offset(v)
        local y=math.max(0,math.min(math.max(0,canvas:GetHeight()-scroll:GetHeight()),v or 0))
        scroll:SetVerticalScroll(y)
        if record and browse.PaintRows then browse.PaintRows(y) end
    end
    local bar=W.ScrollBar(list,function()return scroll:GetHeight(),canvas:GetHeight(),scroll:GetVerticalScroll()end,Offset,{viewport=scroll})
    bar:ClearAllPoints();bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",3,0);bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",3,0)
    scroll:SetScript("OnMouseWheel",function(_,delta)Offset(scroll:GetVerticalScroll()-delta*34);bar:Refresh()end)
    local noMatches=Text(canvas,"No matching events.",14,C.muted)
    local detail=Panel(f);local detailHeading=Text(detail,"Selected event",17,C.pale);local spellIcon=Icon(detail);local spellName=Text(detail,"Select an event",18,C.pale);local spellMeta=Text(detail,"",12,C.muted)
    browse.iconHost=CreateFrame("Frame",nil,detail);browse.iconHost:EnableMouse(true);browse.iconHost:SetAllPoints(spellIcon)
    if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(browse.iconHost,function()
        if selected and record then return selected.row,record.client,F("Recorded event at %s.",Time(selected.ms)) end
    end)end
    local detailScroll=CreateFrame("ScrollFrame",nil,detail);detailScroll:EnableMouseWheel(true);if detailScroll.SetClipsChildren then detailScroll:SetClipsChildren(true) end
    local detailCanvas=CreateFrame("Frame",nil,detailScroll);detailCanvas:SetSize(1,1);detailScroll:SetScrollChild(detailCanvas)
    local detailBody=Text(detailCanvas,"",13,C.text,true);detailBody:SetJustifyV("TOP")
    local function DetailOffset(v)detailScroll:SetVerticalScroll(math.max(0,math.min(math.max(0,detailCanvas:GetHeight()-detailScroll:GetHeight()),v or 0)))end
    local detailBar=W.ScrollBar(detail,function()return detailScroll:GetHeight(),detailCanvas:GetHeight(),detailScroll:GetVerticalScroll()end,DetailOffset,{viewport=detailScroll})
    detailBar:ClearAllPoints();detailBar:SetPoint("TOPLEFT",detailScroll,"TOPRIGHT",2,0);detailBar:SetPoint("BOTTOMLEFT",detailScroll,"BOTTOMRIGHT",2,0)
    detailScroll:SetScript("OnMouseWheel",function(_,d)DetailOffset(detailScroll:GetVerticalScroll()-d*28);detailBar:Refresh()end)
    local function FitDetail(lines)
        local w=math.max(1,detailScroll:GetWidth())
        -- Allow wrapped knowledge text to extend the existing scroll canvas.
        local h=math.max(24,lines*24)
        detailBody:SetWidth(w);detailBody:SetHeight(0)
        if type(detailBody.GetStringHeight)=="function" then
            local ok,n=pcall(detailBody.GetStringHeight,detailBody)
            if ok and type(issecretvalue)=="function" then local good,secret=pcall(issecretvalue,n);ok=good and secret==false end
            if ok and type(n)=="number" and n==n and n>0 and n<100000 then h=math.max(h,math.ceil(n)+12) end
        end
        detailCanvas:SetSize(w,h);At(detailBody,detailCanvas,0,0,w,h);DetailOffset(0);detailBar:Refresh()
    end
    local notes=Panel(f);local notesHeading=Text(notes,"Notes (optional)",16,C.pale);local noteWell=Panel(notes)
    local noteScroll=CreateFrame("ScrollFrame",nil,noteWell);noteScroll:EnableMouseWheel(true);if noteScroll.SetClipsChildren then noteScroll:SetClipsChildren(true) end
    local note=CreateFrame("EditBox",nil,noteScroll);note:SetMultiLine(true);note:SetAutoFocus(false);S.BindFont(note,13,false,C.text);note:SetMaxLetters(500);note:SetTextInsets(5,5,4,4);note:SetSize(100,300);noteScroll:SetScrollChild(note)
    local noteStatus=Text(notes,"",11,C.muted);local noteHint=Text(noteWell,"Add a personal note about this duel...",11,C.muted,true);noteHint:SetJustifyV("TOP")
    local function NoteOffset(v)noteScroll:SetVerticalScroll(math.max(0,math.min(math.max(0,note:GetHeight()-noteScroll:GetHeight()),v or 0)))end
    local function NoteWheel(_,d)NoteOffset(noteScroll:GetVerticalScroll()-d*30)end
    noteScroll:SetScript("OnMouseWheel",NoteWheel);note:EnableMouseWheel(true);note:SetScript("OnMouseWheel",NoteWheel)
    note:SetScript("OnCursorChanged",function(_,_,y,_,h)if changing then return end;local off=noteScroll:GetVerticalScroll();local pos=-y;if pos<off then NoteOffset(pos) elseif pos+h>off+noteScroll:GetHeight() then NoteOffset(pos+h-noteScroll:GetHeight()) end end)
    note:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    note:SetScript("OnEditFocusGained",function()noteHint:Hide()end)
    local function CommitNote()
        if changing or not record or revision==nil then return end
        local text=note:GetText() or ""
        if text==savedNote then return end
        if ns.Settings.SaveAcademyReviewNote(revision,text) then
            savedNote=text;noteStatus:SetText(L("Saved duel"))
            if PaintTimeline and f:IsShown() then PaintTimeline() end
        else noteStatus:SetText(L("Review unavailable; note not saved")) end
    end
    note:SetScript("OnEditFocusLost",function()noteHint:SetShown(note:GetText()=="");CommitNote()end)
    local stamp=Button(notes,"Add time",function()
        if not selected then return end
        local current=note:GetText() or ""
        local addition=(current~="" and "\n" or "").."["..Time(selected.ms).."] "
        if #current+#addition<=500 then note:SetText(current..addition);note:SetFocus();note:SetCursorPosition(#current+#addition) end
    end)
    local save=Button(notes,"Save Note",function()
        CommitNote();note:ClearFocus()
    end)
    note:SetScript("OnTextChanged",function(self)if changing then return end;local text=self:GetText() or "";noteHint:SetShown(text=="" and not self:HasFocus());noteStatus:SetText(L(text==savedNote and "Saved locally" or "Saves when editing ends"))end)
    local footer=Text(f,"Personal observations • Spell events are not verified button presses. Failed events are not mistakes.",11,C.muted,true)
    local function Row(i)
        if rowPool[i] then return rowPool[i] end
        local b=CreateFrame("Button",nil,canvas);b:RegisterForClicks("LeftButtonUp")
        b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints(b);b.bg:SetColorTexture(.3,.18,.04,0)
        b.hover=b:CreateTexture(nil,"HIGHLIGHT");b.hover:SetAllPoints(b);b.hover:SetColorTexture(.8,.55,.18,.14)
        b.time=Text(b,"",12,C.muted);b.icon=Icon(b);b.name=Text(b,"",13,C.text);b.kind=Text(b,"",11,C.muted)
        b:SetScript("OnClick",function(self)
            if self.item then
                if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
                if self.libraryGroup then
                    local group=self.libraryGroup
                    local index=1;for i,it in ipairs(group.items)do if selected and selected.key==it.key then index=i%#group.items+1;break end end
                    Select(group.items[index],false);D.JumpTime(group.items[index].ms)
                else Select(self.item,false) end
            end
        end)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(b,function(self)
            if self.item and record then return self.item.row,record.client,self.libraryGroup and L("Click to cycle matching events.") or F("Recorded event at %s.",Time(self.item.ms)) end
        end) end
        rowPool[i]=b;return b
    end
    local function Marker(i)
        if markerPool[i] then return markerPool[i] end
        local b=CreateFrame("Button",nil,timeline);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,C.nav,{corner=5,edge=C.goldDim,shine=.12,shade=.10});b.icon=Icon(b);b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2);b.icon:SetSize(24,24)
        b.count=Text(b,"",10,C.pale);b.count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",0,0)
        b.rim=b:CreateTexture(nil,"OVERLAY");b.rim:SetColorTexture(unpack(C.gold));b.rim:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT");b.rim:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT");b.rim:SetHeight(2);b.rim:Hide()
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",Wheel)
        b:SetScript("OnMouseDown",StartDrag);b:SetScript("OnMouseUp",EndDrag)
        b:SetScript("OnClick",function(self)
            if dragMoved or not self.items then return end
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            local n=1;for j,it in ipairs(self.items) do if selected and it.key==selected.key then n=j%#self.items+1;break end end
            Select(self.items[n],true)
        end)
        if ns.Tooltips.BindReviewSpell then
            ns.Tooltips.BindReviewSpell(b,function(owner)
                local first=owner.displayItem or owner.items and owner.items[1];if not first or not record then return nil end
                return first.row,record.client,#owner.items>1 and F("+%s • %d nearby entries. Click to cycle.",Time(first.ms),#owner.items) or F("+%s • Click to select.",Time(first.ms))
            end)
        else ns.Tooltips.Bind(b,function(owner)
            local first=owner.items and owner.items[1];if not first then return nil end
            return {title=first.row.name,detail=F("+%s • Click to select.",Time(first.ms))}
        end) end
        markerPool[i]=b;return b
    end
    local function Annotation(i)
        if annotationPool[i] then return annotationPool[i] end
        local b=CreateFrame("Button",nil,timeline);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,C.nav,{corner=4,edge=C.goldDim,shine=.12,shade=.10})
        b.label=Text(b,"",9,C.pale);b.label:SetAllPoints(b);b.label:SetJustifyH("CENTER")
        b:SetScript("OnClick",function(self)
            if not self.items or #self.items==0 then return end
            if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            local entry=self.items[self.next or 1];self.next=(self.next or 1)%#self.items+1
            D.Jump(entry.row)
        end)
        ns.Tooltips.Bind(b,function(owner)
            local a=owner.items and owner.items[owner.next or 1];if not a then return nil end
            -- Notes are private and deliberately not interpolated into rich tooltip markup.
            return {title=F("Personal note at %s",Time(a.ms)),detail=L("Click to jump to the annotated event.")}
        end)
        annotationPool[i]=b;return b
    end
    function browse.PaintRows(offset)
        local displayed=browse.library and browse.groups or items
        local first,last=R.VisibleRows(#displayed,offset,scroll:GetHeight())
        if browse.first==first and browse.last==last then return end
        browse.first,browse.last=first,last
        local w,used=math.max(1,scroll:GetWidth()),0
        for i=first,last do
            local v=displayed[i]
            local item=browse.library and v.items[1] or v
            used=used+1
            local b=Row(used);if ns.Tooltips.ClearReviewSpell and b.item~=item then ns.Tooltips.ClearReviewSpell(b)end
            b.item=item;b.libraryGroup=browse.library and v or nil
            local active=selected and selected.key==item.key
            if browse.library and selected then for _,it in ipairs(v.items)do if it.key==selected.key then active=true;break end end end
            At(b,canvas,0,(i-1)*44,w,43);b.bg:SetColorTexture(.42,.27,.07,active and .75 or i%2==0 and .17 or .04)
            At(b.time,b,7,0,67,43);b.time:SetText("+"..Time(item.ms));At(b.icon,b,77,8,27,27);PaintIcon(b.icon,item.row,record.client)
            local name=item.row.name
            if name=="Spell "..item.row.id and CurrentClient(record.client) and ns.ReviewSpellInfo then
                local current=ns.ReviewSpellInfo.PeekIdentity(item.row.id)
                if current then name=F("%s (current)",current) end
            end
            Bound(b.name,b,113,3,w-121,21,10);b.name:SetText(name)
            Bound(b.kind,b,113,24,w-121,17,9)
            b.kind:SetText(browse.library and F("%d activations in duel • %d spell IDs • %d matching entries",v.activations,#v.variants,#v.items) or not raw and #item.group.rows>1 and F("%s • %d events",DisplayLabel(item),#item.group.rows) or DisplayLabel(item));b:Show()
        end
        for i=used+1,#rowPool do
            local b=rowPool[i]
            if b.item and ns.Tooltips.ClearReviewSpell then ns.Tooltips.ClearReviewSpell(b) end
            b.item=nil;b.libraryGroup=nil;b:Hide()
        end
    end
    PaintList=function()
        local displayed=browse.library and browse.groups or items
        local w=math.max(1,scroll:GetWidth())
        canvas:SetSize(w,math.max(34,#displayed*44))
        At(noMatches,canvas,9,4,w-18,30);noMatches:SetShown(#displayed==0)
        browse.first,browse.last=nil,nil
        Offset(scroll:GetVerticalScroll());bar:Refresh()
    end
    PaintDetail=function()
        if browse.pendingID then f:UnregisterEvent("SPELL_DATA_LOAD_RESULT");browse.pendingID=nil end
        if ns.Tooltips.ClearReviewSpell then ns.Tooltips.ClearReviewSpell(browse.iconHost)end
        browse.iconHost:SetShown(selected~=nil)
        if not selected then spellIcon:Hide();spellName:SetText(L("Select an event"));spellMeta:SetText("");detailBody:SetText(L("No matching observations."));FitDetail(2);return end
        local g,row=selected.group,selected.row;PaintIcon(spellIcon,row,record.client);spellIcon:Show();spellName:SetText(row.name);spellMeta:SetText(row.ref and F("Spell ID: %d  |  Cast #%s",row.id,tostring(row.ref)) or F("Spell ID: %d",row.id))
        local lines,knowledge=R.KnowledgeLines(record.client,row.id)
        if ns.CombatReplay and browse.stats==nil then
            -- Validate at most one archived recording per frame.
            local step=ns.CombatReplay.StatsJob(record,ns.Settings)
            browse.stats=false
            if step then
                f:SetScript("OnUpdate",function()
                    local stats=step()
                    if stats then
                        f:SetScript("OnUpdate",nil)
                        browse.stats=stats;PaintDetail()
                    end
                end)
            end
        end
        if browse.stats and browse.stats.count>0 and not ns.AbilityKnowledge.NonActivationLabel(record.client,row) then
            local key=reviewAnalysis.pairs and reviewAnalysis.pairs[row] or row
            local s=browse.stats.spells[key.id]
            local header={"|cffffda8b"..L("Personal spell stats").."|r",
                F("Used in %d of %d duels • %d casts",s and s.duels or 0,browse.stats.count,s and s.total or 0)}
            if s then
                header[#header+1]=F("First use averaged %s • Earliest %s • Latest %s",Time(s.sum/s.duels),Time(s.early),Time(s.late))
            end
            header[#header+1]=L(record.client=="forever" and "Last 20 recordings • Same class and game build • Includes countdown" or "Last 20 recordings • Complete duels in this spec • Includes countdown")
            header[#header+1]=""
            for _,line in ipairs(lines) do header[#header+1]=line end
            lines=header
        end
        if knowledge then lines[#lines+1]=F("Class: %s",L(knowledge.class)) end
        lines[#lines+1]=""
        lines[#lines+1]="|cffffda8b"..L("Current spell information").."|r"
        if CurrentClient(record.client) and ns.ReviewSpellInfo then
            local description,state=ns.ReviewSpellInfo.Describe(row.id,true)
            local name=ns.ReviewSpellInfo.Identity(row.id)
            if name and name~=row.name then lines[#lines+1]=F("Current name: %s",name) end
            lines[#lines+1]=description or L(state=="pending" and "Loading spell information…" or "Current spell information unavailable.")
            if state=="pending" then
                local ok=pcall(f.RegisterEvent,f,"SPELL_DATA_LOAD_RESULT")
                if ok then browse.pendingID=row.id end
            end
        else lines[#lines+1]=L("Current spell information unavailable for this recording's client.") end
        lines[#lines+1]=L("Current spell information; historical effects may differ.")
        if browse.library then
            for _,group in ipairs(browse.groups)do
                if group.ids[row.id] then
                    local variants={};for _,id in ipairs(group.variants)do
                        local e=ns.AbilityKnowledge and ns.AbilityKnowledge.Get(record.client,id)
                        variants[#variants+1]=tostring(id)..(e and e.rank and " ("..F("Rank %s",tostring(e.rank))..")" or "")
                    end
                    lines[#lines+1]=F("Observed family IDs: %s",table.concat(variants,", "));break
                end
            end
        end
        lines[#lines+1]=""
        lines[#lines+1]="|cffffda8b"..L(row.ref and "Observed cast events" or "Cast identity unavailable").."|r"
        for _,r in ipairs(g.rows) do lines[#lines+1]=F("%s: +%s",L(LabelFor(r,record.client)),Time(r.ms)) end
        local duration=R.Duration(g);if duration then lines[#lines+1]=F(g.channel and "Observed channel duration: %s" or "Observed duration: %s",Time(duration)) end
        if g.channel then
            if g.channel.approximate then lines[#lines+1]=L("Linked by observed same-spell channel boundaries; cast identity not fully available.") end
            if not g.channel.finish then lines[#lines+1]=L("Channel end not observed; duration unknown.") end
        end
        if g.events.interrupted then lines[#lines+1]=L("Interruption cause unknown.") end
        local effect=ns.AbilityKnowledge.NonActivationLabel(record.client,row)
        if effect then lines[#lines+1]=L(effect) end
        local info=Analysis.Inspect(record,row,reviewAnalysis)
        lines[#lines+1]=""
        lines[#lines+1]="|cffffda8b"..L("In this duel").."|r"
        if reviewAnalysis.pairs and reviewAnalysis.pairs[row] then
            lines[#lines+1]=L("Two Execute events at the same time are shown together.")
        else
            lines[#lines+1]=F("%d observed activation(s) of this exact spell.",#info.times)
        end
        if #info.times>0 then
            local t={};for i=1,math.min(8,#info.times) do t[i]=Time(info.times[i]) end
            lines[#lines+1]=F("Times: %s",table.concat(t,", ")..(#info.times>8 and " …" or ""))
        end
        for _,v in ipairs(info.cooldowns) do
            if v.duration~=nil then
                local label=v.delay and (v.onGCD and "Global cooldown: %.1fs" or "Cooldown after cast: %.1fs") or "Cooldown at cast: %.1fs"
                lines[#lines+1]=F(label,v.duration)
            end
            if v.charges~=nil then lines[#lines+1]=F("Observed charges: %d/%d",v.charges,v.maxCharges) end
        end
        if #info.cooldowns==0 then lines[#lines+1]=L("Cooldown unavailable.") end
        if knowledge then
            lines[#lines+1]=""
            lines[#lines+1]="|cffffda8b"..L("Learning focus").."|r"
            lines[#lines+1]=L(knowledge.focus)
        end
        detailBody:SetText(table.concat(lines,"\n"))
        local chars=math.max(12,math.floor(detailScroll:GetWidth()/9))
        local wrapped=0;for _,line in ipairs(lines) do wrapped=wrapped+math.max(1,math.ceil(#line/chars)) end
        FitDetail(wrapped)
    end
    PaintTimeline=function()
        if not record or width<=0 then return end
        local tw=TrackWidth(width)
        local start,span=R.Viewport(record.elapsed,zoom,pan);pan=start
        zoomLabel:SetText(string.format("%.2gx  |  ",zoom)..Time(start).." - "..Time(math.min(record.elapsed,start+span)))
        minus:SetEnabled(zoom>1);plus:SetEnabled(zoom<8 and record.elapsed>0)
        for i,t in ipairs(ticks) do local p=(i-1)/4;t:SetText(Time(math.min(record.elapsed,start+span*p)));At(t,timeline,math.max(0,math.min(width-58,LANE_LEFT+p*tw-29)),32,58,18) end
        if D.burstTimeline then D.burstTimeline.Paint(D.burstModel,D.burstIndex,start,span,LANE_LEFT,tw,LANE_TOP,222)end
        local groups=browse.Lanes()
        local used,barCount=0,0
        local painted={}
        for lane,groupItems in ipairs(groups) do
            if not raw then
                for _,item in ipairs(groupItems) do
                    local c=item.group.channel
                    if c and c.finish and not painted[c] then
                        painted[c]=true
                        local a,b=math.max(start,c.start.ms),math.min(start+span,c.finish.ms)
                        if b>a then
                            barCount=barCount+1
                            local t=channelBars[barCount]
                            if not t then t=timeline:CreateTexture(nil,"ARTWORK",nil,1);channelBars[barCount]=t end
                            local col=Analysis.colors[lane]
                            t:SetColorTexture(col[1],col[2],col[3],c.approximate and .48 or .82)
                            At(t,timeline,LANE_LEFT+(a-start)/span*tw,LANE_TOP+D.burstOffset+(lane-1)*LANE_STEP+11,(b-a)/span*tw,9);t:Show()
                        end
                    end
                end
            end
            local bins,count,_,_,positions=R.Bins(groupItems,record.elapsed,zoom,start,tw)
            for i=1,count do
                local group=bins[i];used=used+1
                local b=Marker(used);b.items=group;local choice=group[1];local active=false
                for _,it in ipairs(group) do if selected and it.key==selected.key then active=true;choice=it;break end end
                if ns.Tooltips.ClearReviewSpell and b.displayItem~=choice then ns.Tooltips.ClearReviewSpell(b)end
                b.displayItem=choice;PaintIcon(b.icon,choice.row,record.client);b.count:SetText(#group>1 and "+"..(#group-1) or "");b.rim:SetShown(active)
                At(b,timeline,LANE_LEFT+positions[i]-14,LANE_TOP+D.burstOffset+(lane-1)*LANE_STEP,28,30);b:Show()
            end
        end
        for i=used+1,#markerPool do markerPool[i].items=nil;markerPool[i].displayItem=nil;markerPool[i]:Hide() end
        for i=barCount+1,#channelBars do channelBars[i]:Hide() end
        local notes=browse.Notes()
        local bins,n,_,_,positions=R.Bins(notes,record.elapsed,zoom,start,tw)
        annotationLabel:SetShown(#notes>0)
        for i=1,n do
            local b=Annotation(i);b.items=bins[i];b.next=math.min(b.next or 1,#b.items)
            b.label:SetText(#b.items>1 and tostring(#b.items) or "•")
            At(b,timeline,LANE_LEFT+positions[i]-8,258+D.burstOffset,16,14);b:Show()
        end
        for i=n+1,#annotationPool do annotationPool[i].items=nil;annotationPool[i].next=1;annotationPool[i]:Hide() end
    end
    Select=function(item,scrollTo)
        selected=item
        if record and zoom>1 then
            local span=record.elapsed/zoom
            if item.ms<pan or item.ms>pan+span then pan=item.ms-span*.5 end
        end
        PaintList();PaintDetail();PaintTimeline()
        if scrollTo then
            local displayed=browse.library and browse.groups or items
            for i,v in ipairs(displayed)do
                local match=v.key==item.key
                if browse.library then for _,it in ipairs(v.items)do if it.key==item.key then match=true;break end end end
                if match then Offset((i-1)*44);bar:Refresh();break end
            end
        end
    end
    Refilter=function()
        if not record then return end
        browse.currentNames=nil
        if query~="" and CurrentClient(record.client) and ns.ReviewSpellInfo then
            browse.currentNames={}
            for _,row in ipairs(record.rows)do
                if row.name=="Spell "..row.id then browse.currentNames[row.id]=ns.ReviewSpellInfo.PeekIdentity(row.id) end
            end
        end
        browse.laneGroups=nil
        local old=selected;items=R.Project(record,raw,filter,query,browse.role,browse.currentNames,browse.Prepared());selected=nil
        if filter=="burst" then
            local w=D.GetBurst();local inside={}
            if w then for _,item in ipairs(items)do
                if item.ms>=w.start and item.ms<=w.finish then inside[#inside+1]=item end
            end end
            items=inside
        end
        for _,item in ipairs(items) do if old and item.group.key==old.group.key and (not raw or item.row==old.row) then selected=item;break end end
        selected=selected or items[1];rawButton.label:SetText(L(raw and "Raw: On" or "Raw: Off"))
        for i,t in ipairs(tabs) do t:SetAlpha(filters[i][1]==filter and 1 or .72);t.label:SetTextColor(unpack(filters[i][1]==filter and C.pale or C.muted)) end
        browse.groups=browse.library and R.Library(record,items,reviewAnalysis) or {}
        for _,v in ipairs(categories)do if v.key==browse.role then browse.roleButton.label:SetText(L(v.label));break end end
        browse.libraryButton.label:SetText(L(browse.library and "Event list" or "Ability library"))
        listTitle:SetText(browse.library and F("Ability library (%d)",#browse.groups) or F("Observed spell events (%d)",#items))
        if not browse.coverageData and ns.AbilityKnowledge and ns.AbilityKnowledge.Coverage then browse.coverageData=ns.AbilityKnowledge.Coverage(record) end
        local c=browse.coverageData
        browse.coverage:SetText(c and F("%d categorized • %d unclassified",c.known,c.unknown) or "")
        Offset(0);if width>0 then PaintList();PaintDetail();PaintTimeline() end
    end
    local function LayoutTimelineHeader(compact)
        At(summary,f,0,0,width,66);At(crest,summary,10,9,48,48);Bound(outcome,summary,64,5,width*.27-65,32,12);Bound(client,summary,64,36,width*.27-65,20,10)
        local x=width*.27;local mw=(width-x-8)/4
        for i,m in ipairs(metric) do Bound(m.name,summary,x+(i-1)*mw,8,mw-4,17,9);Bound(m.value,summary,x+(i-1)*mw,27,mw-4,28,12) end
        At(tools,f,0,73,width,compact and 91 or 63)
        local btnW=compact and (width-6*(#tabs-1))/#tabs or (width-220-96-6*#tabs)/#tabs
        for i,b in ipairs(tabs) do At(b,tools,(i-1)*(btnW+6),0,btnW,28) end
        local sx=compact and 0 or #tabs*(btnW+6);local sy=compact and 31 or 0
        local rw=82;local sw=compact and width-rw-6 or width-sx-rw-6
        At(searchWell,tools,sx,sy,sw,28);search:SetAllPoints(searchWell);At(rawButton,tools,sx+sw+6,sy,rw,28)
        At(browse.roleButton,tools,0,compact and 62 or 31,190,28);At(browse.libraryButton,tools,196,compact and 62 or 31,132,28);Bound(browse.coverage,tools,336,compact and 62 or 31,width-336,28,9)
        At(timeline,f,0,compact and 169 or 139,width,276+D.burstOffset);Bound(timelineLabel,timeline,12,4,width-276,23,10)
        Bound(zoomLabel,timeline,width-260,4,182,23,9);At(minus,timeline,width-73,4,28,23);At(plus,timeline,width-41,4,28,23)
        for i,lane in ipairs(lanes) do
            local y=LANE_TOP+D.burstOffset+(i-1)*LANE_STEP
            Bound(lane.label,timeline,10,y,86,30,9)
            At(lane.line,timeline,LANE_LEFT,y+15,TrackWidth(width),1)
        end
        At(annotationLabel,timeline,10,258+D.burstOffset,86,15)
    end
    function D.Layout(w,available,afterTimeline)
        width=math.max(620,w);local compact=width<900;local bodyY=compact and 457 or 426
        D.burstOffset=0
        if D.burstTimeline then
            local _,count=ns.BurstReviewUI.Tracks(D.burstModel)
            D.burstOffset=count*28
        end
        bodyY=bodyY+D.burstOffset
        if D.burstDetails then
            bodyY=D.burstDetails.Draw(D.burstModel,D.burstIndex,bodyY,width)
        end
        if afterTimeline then bodyY=afterTimeline(bodyY,width) end
        local side=math.floor(width*.39);local lw=width-side-12
        local bodyH=math.max(335,(available or 0)-bodyY-45);height=bodyY+bodyH+45;f:SetSize(width,height)
        LayoutTimelineHeader(compact)
        At(list,f,0,bodyY,lw,bodyH);At(listTitle,list,12,7,lw-24,24);At(columns,list,12,32,lw-24,20)
        At(scroll,list,9,55,lw-31,bodyH-65)
        local detailH=math.max(204,bodyH-135);At(detail,f,lw+12,bodyY,side,detailH)
        At(detailHeading,detail,12,7,side-24,23);At(spellIcon,detail,12,35,40,40);Bound(spellName,detail,60,35,side-72,24,12);Bound(spellMeta,detail,60,59,side-72,17,9)
        At(detailScroll,detail,12,83,side-39,detailH-92)
        At(notes,f,lw+12,bodyY+detailH+8,side,bodyH-detailH-8);At(notesHeading,notes,12,5,side-105,22);At(stamp,notes,side-91,5,81,22)
        local nh=bodyH-detailH-8;At(noteWell,notes,9,29,side-18,nh-63);noteScroll:SetPoint("TOPLEFT",noteWell,"TOPLEFT",3,-2);noteScroll:SetPoint("BOTTOMRIGHT",noteWell,"BOTTOMRIGHT",-3,2);note:SetWidth(side-24);note:SetHeight(300);At(noteHint,noteWell,8,5,side-34,34)
        At(save,notes,side-100,nh-29,90,23);Bound(noteStatus,notes,10,nh-29,side-118,23,9)
        At(footer,f,4,height-38,width-8,32)
        if record then PaintList();PaintDetail();PaintTimeline() end
        return height
    end
    local function PaintRecordHeader()
        outcome:SetText(L(outcomes[record.outcome] or "Unknown result"));outcome:SetTextColor(unpack(record.outcome=="won" and C.pale or record.outcome=="lost" and {1,.42,.34,1} or C.text))
        client:SetText(F(record.scope=="LOCAL_TEST" and "%s • Test recording" or "%s • Personal recording",record.client=="retail" and "Retail" or "Forever"))
    end
    local function PaintRecordMetrics()
        metric[1].value:SetText(Time(record.elapsed));metric[2].value:SetText(tostring(#record.rows));metric[3].value:SetText(tostring(record.restricted+record.unavailable));metric[4].value:SetText(tostring(record.omitted))
        footer:SetText(record.gapAfter and L("The start and end are saved. Some events in between are missing.") or Analysis.Missing(record)>0 and (L("Partial recording").." • "..F("Missing events: %d",Analysis.Missing(record))) or L("Recorded events are not necessarily separate casts."))
    end
    function D.SetRecord(value,rev,noteText,sharedAnalysis)
        if not value then
            StopDrag();note:ClearFocus();CommitNote()
            record,revision,reviewAnalysis=nil,nil,nil
            browse.ClearProjection()
            D.burstModel=nil;D.burstIndex=1;D.burstOffset=0
            if D.burstTimeline then D.burstTimeline.Hide();D.burstDetails.Hide()end
            -- Reuse the native frames, but release the cleared review's data.
            items,selected={},nil;browse.groups={};browse.currentNames=nil
            if browse.pendingID then f:UnregisterEvent("SPELL_DATA_LOAD_RESULT");browse.pendingID=nil end
            for _,b in ipairs(rowPool) do b.item=nil;b.libraryGroup=nil;b:Hide() end
            for _,b in ipairs(markerPool) do b.items=nil;b.displayItem=nil;b:Hide() end
            for _,b in ipairs(annotationPool) do b.items=nil;b.next=1;b:Hide() end
            for _,t in ipairs(channelBars) do t:Hide() end
            f:Hide();return
        end
        if not record or revision~=rev then
            StopDrag();dragMoved=false;search:ClearFocus();note:ClearFocus();CommitNote();record,revision=value,rev;raw=false;filter="all";query="";zoom=1;pan=0;selected=nil;changing=true;browse.role="all";browse.library=false;browse.groups={}
            browse.ClearProjection()
            reviewAnalysis=sharedAnalysis or Analysis.Analyze(record)
            D.burstModel=ns.BurstReview and ns.BurstReview.Project(record,reviewAnalysis) or nil;D.burstIndex=1
            if ns.BurstReviewUI then local _,count=ns.BurstReviewUI.Tracks(D.burstModel);D.burstOffset=count*28 end
            tabs[2]:SetEnabled(D.burstModel~=nil and #D.burstModel.windows>0)
            search:SetText("");placeholder:Show();savedNote=noteText or "";note:SetText(savedNote);noteHint:SetShown(savedNote=="");noteStatus:SetText(L(savedNote~="" and "Saved duel" or "Notes preserve this duel"));NoteOffset(0);changing=false
            PaintRecordHeader()
            if revision~=nil then note:Enable() else note:Disable() end
            stamp:SetEnabled(revision~=nil);save:SetEnabled(revision~=nil)
            PaintRecordMetrics()
            Refilter()
        end
        f:Show()
    end
    function D.RefreshStats()
        browse.CancelStats()
        if record and f:IsVisible() then PaintDetail() end
    end
    function D.FocusNote()
        if not record or revision==nil then return false end
        local _,_,_,_,y=notes:GetPoint(1)
        note:SetFocus();return true,math.max(0,-(y or 0))
    end
    function D.JumpTime(ms)
        if not record or type(ms)~="number" then return end
        StopDrag();zoom=math.max(zoom,4)
        local _,span=R.Viewport(record.elapsed,zoom,0)
        pan=R.Viewport(record.elapsed,zoom,ms-span*.5)
        PaintTimeline()
    end
    function D.Jump(row)
        if not record or not row then return end
        raw=true;filter="all";query="";browse.role="all";browse.library=false;changing=true;search:SetText("");placeholder:Show();changing=false
        Refilter()
        for _,item in ipairs(items) do
            if item.row==row or (item.row.ms==row.ms and item.row.id==row.id and item.row.event==row.event and item.row.ref==row.ref) then Select(item,true);break end
        end
    end
    f:SetScript("OnEvent",function(_,event,id)
        if event~="SPELL_DATA_LOAD_RESULT" or not browse.pendingID or not ns.RuntimeSafety then return end
        id=ns.RuntimeSafety.Plain(id,nil,"number")
        if id~=browse.pendingID then return end
        f:UnregisterEvent(event);browse.pendingID=nil
        if ns.ReviewSpellInfo then ns.ReviewSpellInfo.Arrived(id)end
        if f:IsVisible() and selected and selected.row.id==id then PaintDetail();PaintList();PaintTimeline()end
    end)
    f:HookScript("OnHide",function()
        StopDrag();search:ClearFocus();note:ClearFocus();CommitNote()
        if browse.pendingID then f:UnregisterEvent("SPELL_DATA_LOAD_RESULT");browse.pendingID=nil end
        if W.CloseChoicesFor then W.CloseChoicesFor(browse.roleButton)end
        browse.ClearProjection()
    end)
    return D
end
