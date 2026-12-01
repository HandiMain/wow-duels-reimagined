local _,ns=...
-- Combat Review's post-duel workspace; original interactive review owns the Timeline.
local S,C=ns.Style,ns.Style.color
local A=ns.CombatReviewAnalysis
local D={};ns.CombatReviewDashboard=D
local tabs={"Overview","Timeline","Analysis","Compare","Dual Review"}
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
    local record,revision,note,analysis,archive,choice=nil,nil,"",nil,{},1
    local tab=1;local raw;local content=CreateFrame("Frame",nil,f);local page=CreateFrame("Frame",nil,content)
    local tabButtons,cards,moments,dots,bars={},{},{},{},{}
    local relayout,Switch
    local nav=CreateFrame("Frame",nil,f)
    for i,title in ipairs(tabs) do local index=i;tabButtons[i]=Button(nav,title,function()Switch(index)end) end
    local test=Button(f,"Recorder Test",function()ns.CombatProbeUI.Open(nil,"recorder")end)
    local probe=Button(page,"Capability Probe",function()ns.CombatProbeUI.Open()end)
    local prev=Button(page,"Previous",function()if choice>1 then choice=choice-1;relayout()end end)
    local nextButton=Button(page,"Next",function()if choice<#archive then choice=choice+1;relayout()end end)
    local function Card(i)
        if cards[i] then return cards[i] end
        local p=Panel(page);p.title=Label(p,"",17,C.pale);p.body=Label(p,"",13,C.text,true);cards[i]=p;return p
    end
    local function PlaceCard(i,title,body,y,w)
        local p=Card(i);p.title:SetText(title);p.body:SetText(body)
        local h=TextHeight(p.body,w-24)
        At(p,page,0,y,w,h+42);At(p.title,p,12,8,w-24,25);S.ConstrainText(p.title,w-24,25,10);At(p.body,p,12,35,w-24,h);p:Show();return y+h+51
    end
    local function Moment(i)
        if moments[i] then return moments[i] end
        local b=Button(page,"",function(self)
            if self.row then Switch(2);if raw then raw.Jump(self.row) end end
        end);moments[i]=b;return b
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
    local function Graph(y,w)
        local h=215;At(plot,page,0,y,w,h);plot:Show()
        At(plotTitle,plot,12,8,w-24,24)
        local text=analysis.health.." readable health samples (green) | "..analysis.power.." readable resource samples (blue). Individual observations only; gaps are unknown."
        if #analysis.samples==0 then text="No context samples in this recording. Arm a new Recorder Test to collect readable values."
        elseif analysis.health+analysis.power==0 then text="Health and resources were restricted or unavailable. No values are inferred." end
        plotHint:SetText(text);At(plotHint,plot,12,36,w-24,42)
        local x0,xw=40,math.max(1,w-62)
        At(axis,plot,x0,175,xw,1)
        At(topTick,plot,6,82,33,16);At(bottomTick,plot,6,170,33,16)
        At(startTick,plot,x0,181,70,18);endTick:SetText(Time(record.elapsed));endTick:SetJustifyH("RIGHT");At(endTick,plot,w-100,181,78,18)
        local used=0;local resourceType
        for _,p in ipairs(analysis.samples) do
            local x=x0+xw*p.ms/math.max(1,record.elapsed)
            if p.health~=nil then used=used+1;local d=Dot(used);d:SetColorTexture(.35,.8,.42,1);At(d,plot,x-1,172-p.health*.87,3,3);d:Show() end
            if p.power~=nil then
                -- Different resource types remain independent points, never a joined curve.
                resourceType=resourceType or p.powerType
                used=used+1;local d=Dot(used);d:SetColorTexture(.35,.66,.95,p.powerType==resourceType and 1 or .6);At(d,plot,x-1,172-p.power*.87,3,3);d:Show()
            end
        end
        for i=used+1,#dots do dots[i]:Hide() end
        return y+h+9
    end
    -- One private-test pair, read only. No live opponent data or network reads from render.
    local dualPlot=Panel(page)
    local dualTitle=Label(dualPlot,"Dual Perspective - private test",17,C.pale)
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
        ns.DualReview.Command("share");relayout()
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
            dualDetail:SetText((v.side==1 and "You - LOCAL" or "Opponent - PEER REPORTED").." | "..Signed(v.relative).." | "..name.." ("..v.row.id..") | "..v.row.event:gsub("_"," ").." | "..A.roles[A.Role(record.client,v.row)]..(#self.items>1 and " | Click again for nearby events" or ""))
        end)
        dualMarkers[i]=b;return b
    end
    local function PaintDual(pair,y,w)
        local height=238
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
        At(dualDetail,dualPlot,12,182,w-24,48)
        return y+height+9
    end
    local function HidePage()
        for _,p in ipairs(cards) do p:Hide() end;for _,p in ipairs(moments) do p:Hide() end;for _,p in ipairs(bars) do p:Hide() end
        plot:Hide();probe:Hide();prev:Hide();nextButton:Hide()
        dualPlot:Hide();refreshDual:Hide();shareDual:Hide()
        for _,b in ipairs(dualMarkers) do b.items=nil;b:Hide() end
    end
    local width,available=0,0
    function V.Layout(w,h)
        width=math.max(1,w);available=h or 0
        local bw=(width-(#tabs-1)*6)/#tabs
        At(nav,f,0,0,width,32)
        for i,b in ipairs(tabButtons) do
            At(b,nav,(i-1)*(bw+6),0,bw,30);b:SetAlpha(i==tab and 1 or .68)
            b.label:SetTextColor(unpack(i==tab and C.pale or C.muted))
        end
        if not record then return 32 end
        At(content,f,0,40,width,1)
        if tab==2 then
            page:Hide();test:Hide()
            if not raw then raw=ns.CombatReviewUI.New(content);raw.frame:SetPoint("TOPLEFT",content,"TOPLEFT",0,0) end
            raw.SetRecord(record,revision,note);raw.frame:Show()
            local tall=raw.Layout(width,math.max(0,available-40));content:SetHeight(tall);f:SetSize(width,tall+40);return tall+40
        end
        if raw then raw.frame:Hide() end
        page:Show();HidePage();page:SetPoint("TOPLEFT",content,"TOPLEFT",0,0)
        local y,i=0,0
        local function Add(title,body)i=i+1;y=PlaceCard(i,title,body,y,width) end
        if tab==1 then
            Add(Description(record),analysis.success.." observed success events | "..analysis.interrupts.." interrupted cast events\n"..record.restricted.." restricted / "..record.omitted.." capacity omissions. Success events are not confirmed inputs or effects. Unknown abilities remain Other.")
            local max=math.max(1,analysis.success)
            for j,name in ipairs(A.roles) do
                local b=Bar(j);b.label:SetText(name);b.value:SetText(tostring(analysis.counts[j]))
                At(b,page,0,y,width,23);At(b.label,b,8,2,88,20);At(b.track,b,102,7,math.max(1,width-155),9)
                local col=A.colors[j];b.fill:SetColorTexture(col[1],col[2],col[3],1)
                At(b.fill,b,102,7,math.max(1,(width-155)*analysis.counts[j]/max),9);b.fill:SetShown(analysis.counts[j]>0)
                At(b.value,b,width-42,2,35,20);b:Show();y=y+25
            end
            y=y+6;Add("Important moments","Select an observation to jump to the timeline. Add time in Notes to annotate the selected event.")
            for j,m in ipairs(analysis.moments) do
                local b=Moment(j);b.row=m.row;b.label:SetText(Time(m.row.ms).."  |  "..m.label.."  -  "..m.row.name)
                At(b,page,0,y,width,30);b:Show();y=y+35
            end
            y=Graph(y,width)
        elseif tab==3 then
            local lines={}
            for _,v in ipairs(analysis.uses) do
                if #lines>=18 then break end
                local text=v.name.."  |  "..#v.times.." observed success event(s)"
                if #v.times>1 then
                    local intervals={};for n=2,math.min(#v.times,5) do intervals[#intervals+1]=Time(v.times[n]-v.times[n-1]) end
                    text=text.."  |  between uses: "..table.concat(intervals,", ")
                end
                lines[#lines+1]=text
            end
            Add("Ability usage & cooldown timing",(#lines>0 and Lines(lines) or "No successful casts observed.").."\nIntervals are observed cast gaps, not cooldown availability.")
            local cd,known={},0
            for _,v in ipairs(analysis.cooldowns) do
                if v.duration~=nil or v.charges~=nil then
                    known=known+1
                    if #cd<12 then
                        local name="Spell "..v.id
                        for _,use in ipairs(analysis.uses) do if use.id==v.id then name=use.name;break end end
                        local line=Time(v.ms).."  "..name
                        if v.duration~=nil then line=line.." | API duration "..string.format("%.1fs",v.duration)..(v.onGCD==true and " (GCD)" or v.onGCD==false and " (non-GCD flag)" or " (GCD unknown)") end
                        if v.charges~=nil then line=line.." | charges "..v.charges.."/"..v.maxCharges end
                        if v.enabled==false then line=line.." | not enabled / on hold" end
                        cd[#cd+1]=line
                    end
                end
            end
            Add("Immediate cooldown snapshots",known.."/"..#analysis.cooldowns.." snapshots contain readable fields. APIs may update after the cast. No missed cooldown opportunities are inferred.\n"..(#cd>0 and Lines(cd) or "No readable snapshots. Record a new test duel."))
            local seq={}
            for n,chain in ipairs(analysis.sequences) do
                if n>8 then break end
                local names={};for j,row in ipairs(chain) do if j<=7 then names[#names+1]=row.name end end
                seq[#seq+1]=Time(chain[1].ms).."  "..table.concat(names," > ")..(#chain>7 and " ..." or "")
            end
            Add("Observed offensive sequences",(#seq>0 and Lines(seq) or "No consecutive researched offensive successes within the 4-second grouping window.").."\nSequences describe timing, not damage, optimal rotations or enemy responses.")
            local p=analysis.pattern
            Add("Research comparison",p and (p.name..": "..p.first.." > "..p.second.."\n"..p.matches.." observed pair(s) within 8 seconds. "..p.detail.."\nGuide reviewed "..p.checked.."; patch applicability not verified.") or "No exact recorded specialization with a researched example. No rotation score assigned.")
            local defs={}
            for _,v in ipairs(analysis.uses) do if v.role==2 or v.role==4 then local t={};for j=1,math.min(6,#v.times) do t[j]=Time(v.times[j]) end;defs[#defs+1]=v.name.." | "..table.concat(t,", ") end end
            Add("Defensive & recovery review",(#defs>0 and Lines(defs) or "No researched defensive or recovery success observed.").."\nNot observed does not mean available, learned, needed or missed. No effectiveness score.")
            Add("Personal practice focus",Lines(analysis.prompts).."\nSuggestions are review questions, not detected mistakes.")
            Add("Damage & healing breakdown","NOT VERIFIED: existing meter sessions do not establish ownership of this exact duel. No amount is shown or guessed. The capability probe can collect separate readability evidence.")
            At(probe,page,0,y,math.min(180,width),29);probe:Show();y=y+38
            y=Graph(y,width)
        elseif tab==5 then
            Add("Dual Perspective - private test","Both players: target each other, use /duels coach dual start CODE with the same fresh code, then complete a normal duel. Explicitly share after combat. Only spell event IDs, times and cast references are exchanged; no notes or health/resource values. Session expires after 3 minutes or new combat.")
            local pair=ns.DualReview and ns.DualReview.GetPair(revision)
            Add("Exchange status",ns.DualReview and ns.DualReview.Status() or "Private dual review unavailable.")
            At(shareDual,page,0,y,math.min(180,width*.6),29);shareDual:SetEnabled(ns.DualReview~=nil and ns.DualReview.CanCommunicate());shareDual:Show()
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
                Add("No paired recording","Complete the private test and ask the other player to share. Press Refresh after transfer. Your normal personal review stays available.")
            end
        else
            local prior=archive[choice]
            if not prior then
                Add("Compare recordings","Complete another Recorder Test. Up to eight earlier completed local tests are retained, including notes. Older pre-update recordings are not recoverable if already replaced.")
            else
                Add("Current vs previous test "..choice.."/"..#archive,Description(record).."\nPrevious: "..Description(prior.record))
                At(prev,page,0,y,math.min(112,width/2-3),28);At(nextButton,page,math.min(118,width/2+3),y,math.min(112,width/2-3),28);prev:SetEnabled(choice>1);nextButton:SetEnabled(choice<#archive);prev:Show();nextButton:Show();y=y+37
                local pair=A.Compare(record,prior.record)
                if pair then
                    local rows={"Current | Previous | Difference (counts, not performance scores)"}
                    for j,name in ipairs(A.roles) do rows[#rows+1]=name..": "..pair.current.counts[j].." | "..pair.previous.counts[j].." | "..string.format("%+d",pair.delta[j]) end
                    rows[#rows+1]="Interrupted events: "..pair.current.interrupts.." | "..pair.previous.interrupts
                    Add("Observed differences",Lines(rows))
                    Add("Comparison limits",(pair.sameSpec and "Same recorded specialization." or "Specialization identity differs or is not recorded.").." "..(pair.sameBuild and "Same recorded build." or "Build differs or is not recorded.").." Opponent, duel length, unreadable events and talents may differ. More casts is not inherently better.")
                else Add("Different game clients","No combined role comparison across Retail and Forever. Select another recording.") end
                Add("Previous note",prior.note~="" and prior.note or "No note saved.")
            end
        end
        At(test,f,math.max(0,width-150),y+46,math.min(150,width),30);test:Show()
        page:SetSize(width,y);content:SetHeight(y);f:SetSize(width,y+84);return y+84
    end
    relayout=function()if onLayout then onLayout() elseif width>0 then V.Layout(width,available) end end
    Switch=function(index)tab=index;relayout()end
    function V.SetRecord(value,rev,text)
        if not value then if raw then raw.SetRecord(nil) end;record=nil;f:Hide();return end
        if not record or revision~=rev then
            record,revision,note=value,rev,text or "";analysis=A.Analyze(record);archive=ns.Settings.GetAcademyReviewArchive();choice=1;tab=1
            if raw then raw.SetRecord(nil) end
        end
        f:Show()
    end
    return V
end
