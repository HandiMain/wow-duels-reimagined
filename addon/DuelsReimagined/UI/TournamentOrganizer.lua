local _,ns=...
local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Fmt(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local O={};ns.TournamentOrganizer=O
local S,C,W=ns.Style,ns.Style.color,ns.Widgets
local chrome=ns.TournamentBrowse.Chrome
local green={.55,.94,.36,1};local amber={1,.75,.26,1};local red={1,.35,.30,1}
local function Clock(n)
    n=math.max(0,math.floor(n or 0))
    return string.format("%02d:%02d:%02d",math.floor(n/3600),math.floor(n/60)%60,n%60)
end
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local paintFields={"event","guid","header","name","key","status","remaining","level","class","source","familiar","selected","width","fontScale"}
function O.RowPaintKey(event,item,metadata,class,selected,width,fontScale)
    return {event=event,guid=item.guid,header=item.header,name=item.name,key=item.key,status=item.status,remaining=item.remaining,level=item.level,class=class,source=metadata and metadata.source,familiar=metadata and metadata.familiar,selected=selected,width=width,fontScale=fontScale}
end
function O.SameRowPaint(a,b)
    return ns.UIRefresh.Same(a,b,paintFields)
end
function O.Control(p,m)
    if p.scope~="TOURNAMENT" then return nil end
    local b=p.bracket
    local c={participants=#(p.roster or {}),resolved=0,assigned=p.assigned==true and 1 or 0,issues=0,rows={}}
    local named={}
    for _,r in ipairs(p.roster or {})do named[r.guid]=r.name end
    local function Name(id)return id and (p.names and p.names[id] or named[id]) or L("Unknown player") end
    local function Match(id)
        if not id then return nil end
        for _,round in ipairs(b and b.rounds or {})do for _,r in ipairs(round)do
            if r.id==id then return Fmt("%s vs %s",Name(r.a),Name(r.b)) end
        end end
    end
    for _,round in ipairs(b and b.rounds or {})do for _,r in ipairs(round)do
        if r.state=="done" and not r.bye and r.a and r.b and r.winner then c.resolved=c.resolved+1 end
    end end
    local function Add(title,detail,kind,key)
        c.rows[#c.rows+1]={text=L(title).." — "..detail,kind=kind,key=key}
        if kind=="warning" then c.issues=c.issues+1 end
    end
    if p.offline then
        Add("Participant disconnected",Fmt("%s · %s remaining",Name(p.offline.player),Clock(p.offline.remaining)),"warning","brackets")
    end
    if p.review then
        local r=p.review
        if r.remaining>0 then
            Add(p.replayAvailable and "Waiting for replay agreement" or "Waiting for the missing result",
                Fmt("Review in %s",Clock(r.remaining)),"warning","brackets")
        else
            Add("No winner",L(r.unconfirmed and "Final confirmation missing for 30 minutes. Closing saves the log without a champion."
                or "Neither player advances. An empty final ends without a champion."),"warning","resolve "..r.token)
        end
    end
    if b and b.dispute then Add("Result disputed",Match(b.dispute.match) or L("Review the bracket and recovery controls."),"warning","brackets")end
    if p.held then Add("Tournament paused",L("Matching participant acknowledgements required before resuming."),"warning","resume")end
    if p.canCommunicate~=true then Add("Communication unavailable",L("Wait until the organizer connection is available."),"warning",nil)end
    if b and b.state=="completed" and not p.finalized then
        Add("Final result awaiting confirmation",L("Finalize only after the required acknowledgements."),"warning","finalize")
    elseif b and b.state=="completed" then
        Add("Tournament complete",Name(b.champion),"info","brackets")
    elseif b and not p.held and b.state~="disputed" and not p.offline and p.canCommunicate==true then
        if p.awaitingResult then
            Add("Awaiting result confirmation",L("One result received. Waiting for the other duelist."),"info","brackets")
        elseif p.assigned then
            Add(p.assignmentStatus=="Both confirmations received" and "Both confirmations received"
                or p.assignmentStatus=="Both players ready" and "Both players ready" or "Awaiting readiness",
                Match(p.selected) or L("Current assignment"),"info","brackets")
        elseif p.selected then Add("Match available to assign",Match(p.selected) or L("Open the current bracket."),"info","assign")end
        if type(p.readyCount)=="number" and p.readyCount>0 then Add("Ready bracket matches",tostring(p.readyCount),"info","brackets")end
    elseif not b then
        if m.ready then Add("Scheduled start reached",Fmt("%d checked in",m.checked),m.checked<2 and "warning" or "info","start")
        elseif m.checking then Add("Check-in open",Fmt("%d of %d checked in",m.checked,c.participants),"info",nil)
        else Add("Registration",Tr(m.state),"info",nil)end
    end
    -- First available recommendation only; actions remain owned and gated
    -- by O.Project and TournamentSession, never by this display.
    for _,r in ipairs(c.rows)do
        for i,action in ipairs(m.actions)do
            if r.key==action.key and action.enabled then
                if i>1 then table.remove(m.actions,i);table.insert(m.actions,1,action)end
                return c
            end
        end
    end
    return c
end
function O.Project(p,query,filter)
    if not p or (p.scope~="SIMULATED" and p.scope~="PRIVATE_TEST" and p.scope~="TOURNAMENT") or p.role~="host" or not p.event or not p.event.draft then return end
    local d=p.event.draft;local now=p.now
    local private=p.scope=="PRIVATE_TEST" or p.scope=="TOURNAMENT"
    local bracket=p.bracket
    local complete=bracket and bracket.state=="completed"
    local checking=not bracket and now>=d.startAt-1800 and now<d.startAt
    local registration=not bracket and now<d.registrationClosesAt
    local ready=not bracket and now>=d.startAt
    local stage=complete and 5 or bracket and 4 or ready and 3 or checking and 2 or 1
    local m={stage=stage,registration=registration,checking=checking,ready=ready,rows={},checked=0,notices={},actions={},complete=complete}
    m.state=complete and (private and not p.finalized and "Final result awaiting confirmation" or "Tournament complete") or bracket and (bracket.state=="disputed" and "Result disputed" or "Matches in progress") or ready and "Ready to start" or registration and (checking and "Registration & check-in open" or "Registration open") or checking and "Check-in open" or "Registration closed"
    m.timerLabel=bracket and (complete and "FINAL RESULTS" or "READY MATCHES") or ready and "SCHEDULED START REACHED" or registration and "REGISTRATION CLOSES IN" or "TOURNAMENT STARTS IN"
    m.timer=bracket and (complete and "Completed" or tostring(p.readyCount or 0)) or ready and "Ready" or Clock((registration and d.registrationClosesAt or d.startAt)-now)
    query=(query or ""):lower()
    for _,r in ipairs(p.roster or {}) do
        if r.checkedIn then m.checked=m.checked+1 end
        local offline=p.offline and p.offline.player==r.guid
        local status=offline and "Offline" or r.checkedIn and "Checked in" or "Registered"
        local key=offline and "offline" or r.checkedIn and "checked" or "registered"
        if (not filter or filter=="all" or filter==key) and r.name:lower():find(query,1,true) then
            m.rows[#m.rows+1]={guid=r.guid,name=r.name,level=r.level,classFile=r.classFile or r.class,status=status,key=key,checkedIn=r.checkedIn,remaining=offline and p.offline.remaining or nil}
        end
    end
    if p.offline then m.notices[#m.notices+1]={text=Fmt("%s disconnected · %s remaining",p.names and p.names[p.offline.player] or Tr("Participant"),Clock(p.offline.remaining)),kind="warning"} end
    if bracket and bracket.dispute then m.notices[#m.notices+1]={text=Tr("A match result needs review."),kind="warning"} end
    if complete then m.notices[#m.notices+1]={text=Fmt(p.scope=="TOURNAMENT" and not p.finalized and "Reported winner: %s" or "Champion: %s",p.names and p.names[bracket.champion] or Tr("Unavailable")),kind="info"}
    elseif bracket then
        local featured
        for _,round in ipairs(bracket.rounds or {}) do for _,match in ipairs(round) do if match.id==p.featured then featured=match end end end
        if featured then m.notices[#m.notices+1]={text=Fmt("Featured: %s vs %s",p.names[featured.a] or Tr("Unknown"),p.names[featured.b] or Tr("Unknown")),kind="info"} end
        m.notices[#m.notices+1]={text=Fmt("%d matches ready.",p.readyCount or 0),kind="info"}
    else
        m.notices[#m.notices+1]={text=ready and Tr(private and "Scheduled start reached. Start when entrants are checked in." or "Scheduled start reached. Start the test bracket when ready.") or checking and Tr("Check-in is open.") or Fmt("Check-in opens in %s.",Clock(d.startAt-1800-now)),kind="info"}
        m.notices[#m.notices+1]={text=Fmt("%d slots remaining (%d / %d).",math.max(0,d.capacity-p.event.count),p.event.count,d.capacity),kind="info"}
    end
    local function Add(key,label,enabled,reason,primary,test)
        m.actions[#m.actions+1]={key=key,label=label,enabled=enabled==true,reason=reason,primary=primary,test=test}
    end
    Add("brackets","Open Bracket",bracket~=nil,"The bracket has not been drawn.",true)
    if private then
        local enabled=p.canCommunicate==true
        if not bracket then Add("start","Start Tournament",enabled and ready and m.checked>=2,"Wait for scheduled start and two checked-in players.",true)
        elseif p.review then
            if p.review.remaining==0 then
                Add("resolve "..p.review.token,"Close Without Winner",enabled,"Communication unavailable.",true)
            end
            if p.review.unconfirmed then Add("finalize","Finalize Results",enabled,"Finalist acknowledgements required.",true) end
        elseif p.held then Add("resume","Resume Tournament",enabled,"Matching organizer-log acknowledgements required.",true)
        elseif complete then
            if not p.finalized then Add("finalize","Finalize Results",enabled,"Finalist acknowledgements required.",true) end
        else
            Add("assign","Assign Match",enabled and bracket.state=="running" and not p.assigned and p.selected~=nil,"No unassigned ready match.")
            Add("feature","Next Featured Match",enabled and (p.readyCount or 0)>1,"No other ready match.")
            Add("hold","Pause Tournament",enabled and not p.awaitingResult,p.awaitingResult and "Waiting for both results." or "Communication unavailable.")
            Add("broadcast",p.broadcast and "Exit Broadcast" or "Broadcast View",enabled,"Communication unavailable.")
        end
        if not bracket then Add("cancel","Cancel Tournament",enabled,"Communication unavailable.") end
        m.control=O.Control(p,m)
        return m
    end
    local busy=p.demo or p.offline
    if not bracket then
        Add("start-bracket","Start Test Bracket",(p.mode=="host" and p.event.count>=2) or (p.member and p.member.checkedIn==true),"At least two participants or the required check-in are needed.",false,true)
        if p.mode=="host" and p.event.count<d.capacity then Add("fill","Fill Remaining Slots",registration,"Registration has closed.",false,true) end
    elseif bracket.state=="running" then
        Add("simulate-game","Simulate Next Game",not busy and p.selected~=nil,"Finish the current test first.",false,true)
        if (p.readyCount or 0)>1 then
            Add("feature-prev","Previous Featured Match",not busy,"Finish the current test first.",false,true)
            Add("feature-next","Next Featured Match",not busy,"Finish the current test first.",false,true)
        end
        Add("broadcast",p.broadcast and "Exit Broadcast" or "Broadcast View",not busy,"Finish the current test first.",false,true)
    end
    if not p.mode then Add("player","Player Preview",not busy,"Finish the current test first.",false,true) end
    Add("cancel","Cancel Test",not busy,"Finish the current test first.",false,true)
    return m
end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(true);return t
end
local function Text(t,p,x,y,w,h,value,color,min)
    At(t,p,x,y,w,h);if S.ConstrainText then S.ConstrainText(t,w,h,min or 13) end
    t:SetText(value or "");if color then t:SetTextColor(unpack(color)) end
end
local function RichPanel(p,kind,corner)
    local f=CreateFrame("Frame",nil,p)
    f.plate=S.Plate(f,kind or "organizerPanel",{corner=corner or 12,layer="BACKGROUND",sublevel=0})
    return f
end
local function Panel(p,title,icon)
    local f=RichPanel(p,"organizerPanel",12)
    f.heading=Label(f,23,C.pale);f.heading:SetText(Tr(title))
    f.icon=chrome.Art(f,icon)
    f.line=S.Fill(f,C.goldDim,"BORDER");f.line:SetAlpha(.48)
    return f
end
local function Heading(f,w,caption)
    At(f.icon,f,12,9,30,28);Text(f.heading,f,49,4,w-62,39,caption or f.heading:GetText(),C.pale,17)
    At(f.line,f,12,46,w-24,1)
end
-- Extend the existing alerts panel; shared native skin and geometry.
local function NewAttention(parent)
    local f=Panel(parent,"Requires Your Attention",2)
    f.metrics={}
    for i=1,4 do
        local cell=RichPanel(f,"organizerPanel",8)
        f.metrics[i]={frame=cell,value=Label(cell,25,C.pale,"CENTER"),label=Label(cell,13,C.muted,"CENTER")}
    end
    f.overview=Label(f,19,C.pale)
    f.rows={}
    for i=1,7 do
        local cell=RichPanel(f,"organizerPanel",8)
        f.rows[i]={frame=cell,dot=chrome.Art(cell,"statusLight"),label=Label(cell,16,C.text)}
    end
    return f
end
local function AttentionMessages(model,feedback)
    local items={}
    for _,r in ipairs(model.control and model.control.rows or model.notices)do items[#items+1]=r end
    if feedback and feedback~="" then items[#items+1]={text=Tr(feedback),kind="info"}end
    if #items==0 then items[1]={text=L("No current alerts."),kind="info"}end
    return items
end
function O.AttentionHeight(model,feedback)
    return 54+(model.control and (model.stage>=4 and 148 or 98) or 0)+math.min(7,#AttentionMessages(model,feedback))*47+8
end
function O.PaintAttention(f,model,feedback,w)
    local c=model.control
    Heading(f,w,c and Fmt("Requires Your Attention (%d)",c.issues) or L("Alerts & Notices"))
    local y=50
    local items=AttentionMessages(model,feedback)
    for i,t in ipairs(f.rows)do
        local item=items[i];t.frame:SetShown(item~=nil)
        if item then
            At(t.frame,f,12,y+(i-1)*47,w-24,43)
            At(t.dot,t.frame,7,12,17,17);t.dot:SetVertexColor(unpack(item.kind=="warning" and red or C.gold))
            Text(t.label,t.frame,29,2,w-60,39,item.text,item.kind=="warning" and amber or C.text,12)
        end
    end
    y=y+math.min(7,#items)*47
    f.overview:SetShown(c~=nil)
    local running=model.stage>=4
    local vals=c and (running and {c.participants,c.resolved,c.assigned,c.issues} or {c.participants,model.checked,c.issues})
    local labels=running and {L("Participants"),L("Resolved"),L("Assigned"),L("Issues")} or {L("Participants"),L("Checked in"),L("Issues")}
    local cols=running and 2 or 3
    local cw=(w-24-(cols-1)*8)/cols
    if c then Text(f.overview,f,12,y+4,w-24,30,L("Tournament Overview"),C.pale,14) end
    y=y+39
    for i,t in ipairs(f.metrics)do
        local shown=c~=nil and vals[i]~=nil
        t.frame:SetShown(shown)
        if shown then
            At(t.frame,f,12+((i-1)%cols)*(cw+8),y+math.floor((i-1)/cols)*54,cw,48)
            local color=i==#labels and c.issues>0 and red or i==2 and green or C.pale
            Text(t.value,t.frame,4,0,cw-8,27,tostring(vals[i]),color,18)
            Text(t.label,t.frame,4,27,cw-8,17,labels[i],C.muted,10)
        end
    end
end
local filters={{key="all",label="All Participants"},{key="registered",label="Registered"},{key="checked",label="Checked in"},{key="offline",label="Offline"}}
function O.New(parent,callbacks)
    local Cards=ns.CompetitorCards
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local community=chrome.NewCommunity(f)
    local heading=Label(f,29,C.pale);local headingIcon=chrome.Art(f,"swords")
    local hero=RichPanel(f,"organizerHero",13);local logo=chrome.Art(hero,"logo")
    local heroLaurel=chrome.Art(hero,"laurelR");heroLaurel:SetAlpha(.12)
    local heroLaurel2=chrome.Art(hero,"laurelL");heroLaurel2:SetAlpha(.12)
    local title=Label(hero,32,C.pale)
    local compositionPanel=RichPanel(hero,"organizerPanel",9)
    local compositionHeading=Label(compositionPanel,18,C.pale)
    local composition=Label(compositionPanel,16,C.text)
    local compositionStrip=Cards.NewCompositionStrip(compositionPanel)
    local detail={}
    for i,icon in ipairs({"location","swords","players",1,2}) do detail[i]={icon=chrome.Art(hero,icon),text=Label(hero,19,C.text)} end
    local clock=RichPanel(hero,"organizerClockNeutral",13)
    local clockRule=S.Fill(clock,C.goldDim,"BORDER");clockRule:SetAlpha(.52)
    local state=Label(clock,24,green,"CENTER");local timerLabel=Label(clock,16,C.muted,"CENTER")
    local timer=Label(clock,35,C.pale,"CENTER")
    local l=chrome.Art(clock,"laurelL");local r=chrome.Art(clock,"laurelR")
    local stages=RichPanel(f,"organizerPanel",12);local stageTitle=Label(stages,22,C.pale)
    local stageRows,links={},{}
    for i=1,3 do links[i]=S.Fill(stages,C.goldDim,"ARTWORK");links[i]:SetAlpha(.6) end
    for i,name in ipairs({"Registration","Check-in","Bracket","Live Matches"}) do
        local frame=RichPanel(stages,"organizerStageIdle",16)
        stageRows[i]={frame=frame,title=Label(frame,19,C.pale,"CENTER"),status=Label(frame,14,C.muted,"CENTER"),name=name,
            light=chrome.Art(frame,"statusLight")}
    end
    local roster=Panel(f,"Participant Roster","players")
    local filter=chrome.Action(roster,false,17,true)
    local arrow=filter:CreateTexture(nil,"ARTWORK");arrow:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Header\\FoldDown.png");ns.Chrome.Sharp(arrow)
    local searchHousing=chrome.Panel(roster,false)
    local search=CreateFrame("EditBox",nil,searchHousing);search:SetAllPoints(searchHousing)
    search:SetAutoFocus(false);search:SetMaxLetters(60);search:SetTextInsets(9,9,0,0)
    S.BindFont(search,17,false,C.text);search:SetTextColor(unpack(C.text))
    search:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    search:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    local placeholder=Label(searchHousing,16,C.muted);placeholder:SetText(Tr("Search players..."))
    local headers={Label(roster,16,C.muted),Label(roster,16,C.muted,"CENTER"),Label(roster,16,C.muted)}
    local list=CreateFrame("Frame",nil,roster);list:EnableMouseWheel(true)
    local rows={}
    local rowHeight=37
    local rowCount=8
    local displayRows={}
    local context={}
    local contextRoster={}
    local selectedGuid
    for i=1,11 do
        local b=CreateFrame("Button",nil,list);b:RegisterForClicks("LeftButtonUp")
        local card=Cards.New(b)
        local icon=b:CreateTexture(nil,"ARTWORK");local iconRim=Cards.FrameIcon(b,icon)
        local hover=S.Fill(b,C.selected);hover:SetAlpha(0)
        b:SetScript("OnEnter",function()ns.Motion.Fade(hover,.5,.12)end)
        b:SetScript("OnLeave",function()ns.Motion.Fade(hover,0,.12)end)
        W.PressFeedback(b,hover)
        local line=S.Fill(b,C.goldDim,"BORDER");line:SetAlpha(0)
        rows[i]={button=b,name=Label(b,21,C.text),level=Label(b,18,C.text,"CENTER"),
            status=Label(b,19,C.text),dot=chrome.Art(b,"statusLight"),line=line,card=card,icon=icon,iconRim=iconRim}
    end
    local empty=Label(list,19,C.muted,"CENTER")
    local summary=Label(roster,16,C.muted)
    local actions=Panel(f,"Organizer Actions","flag")
    local buttons={}
    for i=1,7 do
        buttons[i]=chrome.Action(actions,i==1,18)
        if i==1 then buttons[i].plate:SetStyle("gold") end
    end
    local notices=NewAttention(f)
    local footer=Label(f,17,C.muted,"CENTER")
    local model,current,offset,filterKey,query={rows={}},nil,0,"all",""
    local clockTimer
    local function StopClock() if clockTimer then clockTimer:Cancel();clockTimer=nil end end
    local listW=650
    local eventId,confirm
    local renderRows
    local function BuildContext(p)
        context={};contextRoster={}
        local live=p.scope=="TOURNAMENT"
        local group={}
        if live and ns.Group then
            local snapshot=ns.Group.GetSnapshot()
            if snapshot.complete and not snapshot.stale then
                for _,member in ipairs(snapshot.members or {})do if type(member.guid)=="string" then group[member.guid]=member end end
            end
        end
        local ui=live and ns.CompetitiveUI
        for _,member in ipairs(p.roster or {})do
            local id=member.guid
            local known=id and group[id]
            local prior=ui and ui.RetainedProfileIdentity and ui.RetainedProfileIdentity(id)
            local familiar=ui and ui.RetainedProfileIdentity and ui.RetainedProfileIdentity(id,true)==true
            local class=member.classFile or member.class or known and known.classFile or prior and prior.class
            local source=(member.classFile or member.class) and "Reported" or known and "Current group" or prior and "Local duel history"
            if not Cards.KnownClass(class) then class=nil;source=nil end
            if id then context[id]={class=class,source=source,familiar=familiar} end
            contextRoster[#contextRoster+1]={classFile=class}
        end
    end
    local function GroupRows()
        if displayRows.model==model then return end
        displayRows={model=model}
        local groups={{key="checked",label="Checked in"},{key="registered",label="Registered"},{key="offline",label="Requires attention"}}
        for _,group in ipairs(groups)do
            local members={}
            for _,item in ipairs(model.rows or {})do if item.key==group.key then members[#members+1]=item end end
            if #members>0 then
                displayRows[#displayRows+1]={header=true,name=group.label.." ("..#members..")",key=group.key}
                for _,item in ipairs(members)do displayRows[#displayRows+1]=item end
            end
        end
    end
    local function SetOffset(value)
        GroupRows()
        offset=math.max(0,math.min(math.max(0,#displayRows-rowCount)*rowHeight,value or 0))
        if renderRows then renderRows() end
    end
    local bar=W.ScrollBar(list,function()
        return rowCount*rowHeight,math.max(rowCount,#displayRows)*rowHeight,offset
    end,SetOffset)
    local function Reproject()
        if not current then return end
        model=O.Project(current,query,filterKey);SetOffset(offset);bar:Refresh()
    end
    renderRows=function()
        if not current or type(model)~="table" then return end
        local first=math.floor(offset/rowHeight)
        for i,row in ipairs(rows) do
            local item=i<=rowCount and displayRows[first+i] or nil
            row.button:SetShown(item~=nil)
            if item then
                local b=row.button
                local metadata=not item.header and context[item.guid] or nil
                local class=metadata and metadata.class or item.classFile
                local selected=not item.header and selectedGuid==item.guid
                local key=O.RowPaintKey(eventId,item,metadata,class,selected,listW,ns.Settings.Get("fontScale"))
                if b.item and (item.header or b.item.guid~=item.guid or b.item.key~=item.key) then ns.Tooltips.Hide(b,true) end
                b.item=not item.header and item or nil
                b.metadata=metadata
                if O.SameRowPaint(row.paintKey,key) then
                    ns.UIRefresh.Mark("Organizer rows","rowsSkipped")
                else
                row.paintKey=key
                ns.UIRefresh.Mark("Organizer rows","rowsPainted")
                At(b,list,0,(i-1)*rowHeight,listW-15,rowHeight-3)
                local color=item.key=="offline" and red or item.key=="checked" and green or amber
                Cards.Paint(row.card,class,selected,item.key=="offline",item.header and color or nil)
                row.icon:SetShown(not item.header);row.iconRim:SetShown(not item.header);row.dot:SetShown(not item.header)
                row.level:SetShown(not item.header);row.status:SetShown(not item.header)
                if item.header then
                    Text(row.name,b,14,0,listW-35,rowHeight-3,item.name,color,15)
                    b:SetScript("OnClick",nil)
                else
                    At(row.icon,b,12,4,26,26);Cards.Icon(row.icon,class)
                    local cr,cg,cb=Cards.Color(class)
                    local label=item.name..(metadata and metadata.familiar and "  *" or "")
                    Text(row.name,b,49,0,listW*.46-54,rowHeight-3,label,class and {cr,cg,cb} or C.text,14)
                    local classLevel=class and (Cards.ClassLabel(class)..(item.level and (" · "..item.level) or "")) or tostring(item.level or "—")
                    Text(row.level,b,listW*.46,0,listW*.20,rowHeight,classLevel,C.muted,12)
                    At(row.dot,b,listW*.67,8,20,20);row.dot:SetVertexColor(unpack(color))
                    local label=item.remaining and Fmt("Disconnected %s",Clock(item.remaining)) or Tr(item.status)
                    Text(row.status,b,listW*.67+23,0,listW*.33-46,rowHeight,label,color,12)
                    b:SetScript("OnClick",function(self)
                        local target=self.item;if not target or not self:IsVisible() then return end
                        selectedGuid=target.guid;renderRows();search:ClearFocus();W.CloseChoices();callbacks.profile(target)
                    end)
                end
                At(row.line,b,6,rowHeight-1,listW-29,1)
                end
            else
                row.paintKey=nil;row.button.item=nil;row.button.metadata=nil
                row.button:SetScript("OnClick",nil)
            end
        end
        empty:SetShown(#model.rows==0);Text(empty,list,10,0,listW-30,rowCount*rowHeight,Tr("No matching participants."))
    end
    local function Wheel(_,delta) SetOffset(offset-delta*rowHeight);bar:Refresh() end
    list:SetScript("OnMouseWheel",Wheel)
    for _,row in ipairs(rows) do
        row.button:EnableMouseWheel(true);row.button:SetScript("OnMouseWheel",Wheel)
        ns.Tooltips.Bind(row.button,function(self)
            local item=self.item;if not item then return end
            local metadata=self.metadata
            local description=item.remaining and Fmt("Disconnected. %s remaining.",Clock(item.remaining)) or Tr(item.key=="checked" and "Checked in for this tournament." or "Registered, not yet checked in.")
            if metadata and metadata.source then description=description.."\n"..Fmt("Class: %s (%s)",Cards.ClassLabel(metadata.class),Tr(metadata.source)) end
            if metadata and metadata.familiar then description=description.."\n"..Tr("* Familiar opponent: your local duel history.") end
            return {title=item.name,detail=description}
        end)
    end
    search:SetScript("OnTextChanged",function(self)
        query=self:GetText() or "";placeholder:SetShown(query=="")
        offset=0;Reproject()
    end)
    filter:SetScript("OnClick",function()
        search:ClearFocus()
        local options={}
        for i,item in ipairs(filters) do options[i]={key=item.key,label=Tr(item.label)} end
        W.OpenChoices(filter,options,filterKey,function(key)
            filterKey=key;offset=0
            for _,item in ipairs(filters) do if item.key==key then filter.label:SetText(Tr(item.label)) end end
            Reproject()
        end)
    end)
    filter.label:SetText(Tr("All Participants"))
    local function Cleanup()
        for _,row in ipairs(rows)do row.paintKey=nil;row.button.item=nil;row.button.metadata=nil end
        StopClock()
        search:ClearFocus();W.CloseChoices()
        if ns.CompetitiveUI then ns.CompetitiveUI.CloseTournamentPlayerCard() end
        confirm=nil
    end
    f:HookScript("OnHide",Cleanup)
    local D={}
    function D.Hide() StopClock();if f:IsShown() then f:Hide() end;current=nil end
    local function ArmClock()
        if clockTimer or not current or current.bracket or model.ready or (current.mode~="host" and current.scope~="PRIVATE_TEST" and current.scope~="TOURNAMENT") or
            not f:IsVisible() or not C_Timer or type(C_Timer.NewTimer)~="function" then return end
        clockTimer=C_Timer.NewTimer(1,function()
            clockTimer=nil
            if not f:IsVisible() or not current or current.bracket then return end
            local now
            if current.scope=="PRIVATE_TEST" or current.scope=="TOURNAMENT" then now=ns.TournamentSession.Now() else now=ns.TournamentRegistration.SyncHostPreviewClock(current.event.id) end
            if not now then return end
            if now~=current.now then
                current.now=now
                local nextModel=O.Project(current,query,filterKey)
                if nextModel.stage~=model.stage or nextModel.registration~=model.registration or nextModel.checking~=model.checking then
                    if callbacks.refresh then callbacks.refresh() end
                    return
                end
                model=nextModel
                SetOffset(offset);bar:Refresh()
                timer:SetText(Tr(model.timer))
                O.PaintAttention(notices,model,notices.feedback,notices:GetWidth())
            end
            ArmClock()
        end)
    end
    local function PaintHero(p,base,wide,heroY,heroH)
        At(hero,f,0,heroY,base,heroH);At(logo,hero,16,15,124,112)
        local showComposition=wide and base>=1370
        local compW=math.min(420,math.max(210,base-1110))
        compositionPanel:SetShown(showComposition)
        if showComposition then
            At(compositionPanel,hero,base-390-compW,15,compW,130)
            Text(compositionHeading,compositionPanel,12,6,compW-24,28,Fmt("Class composition (%d)",#contextRoster),C.pale,13)
            At(compositionStrip,compositionPanel,12,40,compW-24,80)
            local fit=Cards.PaintCompositionStrip(compositionStrip,contextRoster,compW-24,80)
            composition:SetShown(not fit)
            if not fit then Text(composition,compositionPanel,12,38,compW-24,80,Cards.Composition(contextRoster),C.text,12) end
        end
        At(heroLaurel,hero,4,12,52,heroH-24);At(heroLaurel2,hero,101,12,52,heroH-24)
        local d=p.event.draft;local times=ns.TournamentState.GetSchedulePreview(d.startUTC,d.closeBefore)
        local detailsW=wide and base-(showComposition and (compW+560) or 560) or base-160
        Text(title,hero,155,3,detailsW,42,d.name,C.pale,21)
        local vals={d.location,Fmt("Single elimination (Best of %d)",d.bestOf),Fmt("%d / %d Players",p.event.count,d.capacity),
            Fmt("Starts: %s",times and times.starts or Fmt("%s UTC",tostring(d.startUTC))),
            Fmt("Registration closes: %s",times and times.closes or Tr("Unavailable"))}
        for i,row in ipairs(detail) do
            local x,y=155,44+(i-1)*23
            if wide and i==3 then x=470;y=67 end
            if wide and i>=4 then y=y-23 end
            At(row.icon,hero,x,y+2,20,20);Text(row.text,hero,x+28,y,wide and (i==2 and 275 or i==3 and 180 or detailsW-28) or detailsW-28,23,vals[i],C.text,14)
        end
        local cx=wide and base-375 or 16;local cy=wide and 18 or 170;local cw=wide and 356 or base-32;local ch=wide and 130 or 64
        At(clock,hero,cx,cy,cw,ch)
        clock.plate:SetStyle((model.registration or model.checking) and "organizerClockGreen" or "organizerClockNeutral")
        At(clockRule,clock,14,42,cw-28,1);clockRule:SetShown(wide)
        if wide then
            Text(state,clock,10,4,cw-20,38,Tr(model.state),(model.registration or model.checking) and green or C.pale,17)
            Text(timerLabel,clock,15,45,cw-30,27,Tr(model.timerLabel))
            Text(timer,clock,40,70,cw-80,52,Tr(model.timer),C.pale,22)
            At(l,clock,12,76,28,38);At(r,clock,cw-40,76,28,38)
        else
            Text(state,clock,10,2,cw*.47,30,Tr(model.state),C.pale)
            Text(timerLabel,clock,10,33,cw*.47,24,Tr(model.timerLabel))
            Text(timer,clock,cw*.49,3,cw*.49,58,Tr(model.timer),C.pale,22)
            l:Hide();r:Hide()
        end
        l:SetShown(wide);r:SetShown(wide)
    end
    local function PaintStages(p,base,wide,stageY,stageH)
        At(stages,f,0,stageY,base,stageH)
        Text(stageTitle,stages,12,8,wide and 174 or base-24,wide and 52 or 31,Tr("Tournament Stage"),C.pale,16)
        local start=wide and 192 or 12;local sw=(base-start-12-3*10)/4
        local labels={model.registration and "Open" or "Closed",p.bracket and "Complete" or model.ready and "Closed" or model.checking and "Open" or "Not open",p.bracket and "Drawn" or model.ready and "Ready to draw" or "Not drawn",model.complete and "Complete" or p.bracket and "In progress" or "Not started"}
        for i,row in ipairs(stageRows) do
            local active=(i==1 and model.registration) or (i==2 and model.checking) or model.stage==i
            local done=not active and model.stage>i
            local style=active and "organizerStageActive" or done and "organizerStageDone" or "organizerStageIdle"
            local y=wide and 8 or 42
            At(row.frame,stages,start+(i-1)*(sw+10),y,sw,wide and 52 or 72)
            row.frame.plate:SetStyle(style)
            At(row.light,row.frame,5,16,19,19);row.light:SetVertexColor(unpack(active and green or done and C.gold or C.muted))
            Text(row.title,row.frame,23,1,sw-28,28,Tr(row.name),active and green or C.pale,13)
            Text(row.status,row.frame,23,28,sw-28,22,Tr(labels[i]),active and green or C.muted,12)
            if i<4 then At(links[i],stages,start+i*sw+(i-1)*10,y+25,10,2);links[i]:SetAlpha((done or active) and .9 or .35) end
        end
    end
    local function PaintRoster(p,wide,rosterY,left,rosterH)
        local d=p.event.draft
        At(roster,f,0,rosterY,left,rosterH);Heading(roster,left,Fmt("Competitor Roster (%d / %d)",p.event.count,d.capacity))
        local compact=wide and left>=650
        local filterW=compact and 162 or math.floor(left*.43)
        local filterX=compact and left-358 or 12
        local filterY=compact and 8 or 54
        local searchW=left-filterX-filterW-22
        if compact then Text(roster.heading,roster,49,4,filterX-57,39,Fmt("Competitor Roster (%d / %d)",p.event.count,d.capacity),C.pale,15) end
        At(filter,roster,filterX,filterY,filterW,34)
        At(arrow,filter,filterW-24,9,16,16)
        At(searchHousing,roster,filterX+filterW+10,filterY,searchW,34)
        At(placeholder,searchHousing,9,0,searchW-18,34);placeholder:SetShown(query=="")
        listW=left-24
        local headerY=compact and 52 or 90
        Text(headers[1],roster,22,headerY,listW*.46-10,22,Tr("Player"))
        Text(headers[2],roster,12+listW*.46,headerY,listW*.20,22,Tr("Class / level"))
        Text(headers[3],roster,12+listW*.67,headerY,listW*.31,22,Tr("Status"))
        At(list,roster,12,headerY+22,listW,rowCount*rowHeight)
        SetOffset(offset);bar:Refresh()
    end
    local function PaintActions(p,ax,ay,right,actionH)
        -- Keep the roster count in the heading; all 32 rows are reachable.
        At(actions,f,ax,ay,right,actionH);Heading(actions,right)
        local bw=(right-34)/2
        for i,b in ipairs(buttons) do
            local action=model.actions[i];b:SetShown(action~=nil)
            if action then
                local confirmation=p.event.id..":"..action.key
                local resolving=action.key:sub(1,8)=="resolve "
                local confirmLabel=resolving and "Confirm No Winner" or action.key=="hold" and "Confirm Pause" or "Confirm Cancel"
                local label=confirm==confirmation and confirmLabel or action.label
                b.label:SetText(Tr(label));b:SetEnabled(action.enabled);b:SetAlpha(action.enabled and 1 or .5)
                At(b,actions,12+((i-1)%2)*(bw+10),54+math.floor((i-1)/2)*43,bw,37)
                b.reason=action.reason and Tr(action.reason);b.caption=Tr(label)
                if not b.bound then b.bound=true;ns.Tooltips.Bind(b,function(owner)
                    if not owner:IsEnabled() then return {title=owner.caption,disabled=owner.reason} end
                end) end
                b:SetScript("OnClick",function()
                    search:ClearFocus();W.CloseChoices()
                    if (resolving or action.key=="cancel" or action.key=="hold") and confirm~=confirmation then confirm=confirmation;b.label:SetText(Tr(confirmLabel));return end
                    confirm=nil;callbacks.action(action.key)
                end)
            end
        end
    end
    function D.Show(p,width,scope,feedback)
        if eventId~=p.event.id then
            eventId=p.event.id;offset=0;filterKey="all";query="";confirm=nil;selectedGuid=nil;search:SetText("");filter.label:SetText(Tr("All Participants"))
            if ns.CompetitiveUI then ns.CompetitiveUI.CloseTournamentPlayerCard() end
        end
        current=p;model=O.Project(p,query,filterKey);BuildContext(p)
        local base,wide,scale=chrome.LayoutWidth(width,1170)
        local top=wide and 78 or 132
        local heroY=top+45;local heroH=wide and 166 or 248
        local stageY=heroY+heroH+12;local stageH=wide and 68 or 128
        local bodyY=stageY+stageH+12
        local left=wide and math.floor((base-12)*.58) or base;local right=wide and base-left-12 or base
        local ax=wide and left+12 or 0
        local actionH=62+math.ceil(#model.actions/2)*43
        local noteY=bodyY;local noteH=O.AttentionHeight(model,feedback)
        local rosterY=wide and bodyY or noteY+noteH+12
        rowCount=wide and left>=650 and 11 or 8
        local rosterH=(wide and left>=650 and 74 or 112)+rowCount*rowHeight+12
        local ay=wide and noteY+noteH+12 or rosterY+rosterH+12
        local bottom=math.max(rosterY+rosterH,ay+actionH)
        local total=bottom+47
        f:SetScale(scale);At(f,parent,0,0,base,total);f:Show()
        chrome.PaintCommunity(community,scope or {},base,wide)
        At(headingIcon,f,3,top+4,36,32);Text(heading,f,49,top,base-55,42,L("Organizer Control Room"),C.pale,20)
        PaintHero(p,base,wide,heroY,heroH)
        PaintStages(p,base,wide,stageY,stageH)
        PaintRoster(p,wide,rosterY,left,rosterH)
        PaintActions(p,ax,ay,right,actionH)
        At(notices,f,ax,noteY,right,noteH);notices.feedback=feedback;O.PaintAttention(notices,model,feedback,right)
        Text(footer,f,0,bottom+6,base,36,Tr(p.scope=="TOURNAMENT" and "Tournament results do not affect rating." or p.scope=="PRIVATE_TEST" and "PRIVATE NETWORK TEST · Results do not affect rating." or "LOCAL TEST  ·  Test controls are temporary. The schedule follows server time until the start."),C.muted,13)
        if current.bracket or model.ready then StopClock() else ArmClock() end
        return total*scale
    end
    return D
end
