local ns={}
assert(loadfile("addon/DuelsReimagined/Core/HistoryRecap.lua"))("DuelsReimagined",ns)
assert(ns.HistoryRecap.RunSelfTest==nil,"HistoryRecap.RunSelfTest must not ship")
local tests=assert(loadfile("tools/community/fixtures/StatisticsSelfTests.lua"))("DuelsReimagined",ns)
assert(tests.HistoryRecap.RunSelfTest())
print("Duel Recap: PASS (filtered totals, dates, classes, duplicates and ranked cap)")

-- Offline regression only. These rows are never part of the installed addon.
do
    local H=ns.HistoryRecap
    local function row(id,peer,time,duration,outcome,reason)
        return {id=id,peer=peer,time=time,duration=duration or 60,
            kind="standard",outcome=outcome or "won",rankReason=reason,
            category="Unranked",identity={name=peer,class="WARRIOR"}}
    end
    local a,b,c=row("a","P",5000,100,"won"),row("b","P",4000,60,"lost"),row("c","P",3039,60,"won")
    local barrier=row("d","Q",3000,60)
    local e,f=row("e","P",2500,60),row("f","P",2200,60)
    local ambiguous=row("g","P",2000,60,"won","practice_agreed")
    local missing=row("h","P",nil,60)
    local rows={a,b,c,barrier,e,f,ambiguous,missing}
    local index=H.EncounterIndex(rows)
    assert(index.a==index.b and index.a and not index.c,"900-second boundary and >900 split")
    assert(index.e==index.f and index.e~=index.a and not index.g and not index.h,"intervening opponent, ambiguous mode and missing time split")
    local collapsed,children=H.EncounterRows(rows,index,nil)
    assert(#collapsed==6 and collapsed[1].encounter and collapsed[1].count==2 and collapsed[1].wins==1 and collapsed[1].losses==1)
    local expanded,child=H.EncounterRows(rows,index,index.a.id)
    assert(#expanded==8 and expanded[2]==a and expanded[3]==b and child.a and child.b)
    local filtered=H.EncounterRows({b,e},index,index.a.id)
    assert(#filtered==3 and filtered[1].count==1 and filtered[1].total==2 and filtered[2]==b and filtered[1].losses==1)
    local sorted=H.EncounterRows({b,a},index,index.a.id)
    assert(sorted[2]==a and sorted[3]==b,"original chronological order")
    assert(a.encounter==nil and a.id=="a","canonical observations unchanged")
    print("Duel Encounters: PASS (group boundaries, filtering, expansion, ambiguous practice, immutable observations)")
end

-- Installed UI must never retain the temporary S01 visual trial after approval.
do
    local f=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
    local source=f:read("*a");f:close()
    for _,marker in ipairs({"historyState.sampleButton","historyState.Sample(","historyState.fixture","TEMPORARY S01 VISUAL TEST","Thornblade","Show real history"}) do
        assert(not source:find(marker,1,true),"S01 sample leaked into installed UI: "..marker)
    end
    assert(source:find("ascending=false,encounters=true",1,true),"Encounters default")
    print("S01 clean player UI: PASS (temporary sample removed)")
end

do
    local H=ns.HistoryRecap
    local function row(id,peer,time,duration,outcome)
        return {id=id,peer=peer,time=time,duration=duration,kind="standard",outcome=outcome}
    end
    local a,b,c=row("a","P",5000,100,"won"),row("b","Q",3700,60,"lost"),row("c","P",2439,60,"unknown")
    local bad=row("bad","Q",nil,60,"won")
    local d,e=row("d","P",2000,60,"they_fled"),row("e","P",1900,60,"fled")
    local groups,omitted=H.SessionGroups({a,b,c,bad,d,e,a})
    assert(#groups==3 and omitted==1,"20-minute gap, invalid timestamp and duplicate boundary")
    assert(groups[1].total==2 and groups[1].opponents==2 and groups[1].duration==1360 and groups[1].winRate==.5)
    assert(groups[2].unknown==1 and groups[2].winRate==nil)
    assert(groups[3].wins==1 and groups[3].losses==1 and groups[3].opponents==1)
    assert(a.members==nil and b.id=="b","read-only projection")
    assert(#H.SessionPeriod(groups,"All time",nil)==3 and #H.SessionPeriod(groups,"Today (UTC)",nil)==0)
    print("Dueling Session History: PASS (gap boundary, peers, unknown, missing time, deduplication, period)")
end

do
    local H=ns.HistoryRecap
    local a={id="a",peer="P",kind="standard",time=5000,duration=60,outcome="won"}
    local b={id="b",peer="P",kind="standard",time=4800,duration=60,outcome="lost"}
    local c={id="c",peer="Q",kind="standard",time=4600,duration=60,outcome="lost"}
    local groups=H.SessionGroups({a,b,c})
    local index=H.EncounterIndex(groups[1].members)
    local row,g=H.SessionSelection(groups[1],"b",index)
    assert(row==b and g==index.b.id,"exact nested loss selection")
    local rows,children=H.EncounterRows(groups[1].members,index,g)
    local visible=false
    for _,item in ipairs(rows) do if item.id=="b" then visible=item==b end end
    assert(visible and children.b,"selected duel revealed inside encounter")
    assert(H.SessionSelection(groups[1],"c",index)==c)
    assert(H.SessionSelection(groups[1],"missing",index)==nil)
    assert(H.SessionSelection(nil,"b",index)==nil)
    print("S04 outcome selection: PASS (stable ID, exact loss, encounter expansion, stale ID)")
end

do
    local f=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
    local source=f:read("*a");f:close()
    for _,marker in ipairs({"TEMPORARY S04","historyState.sample","historyState.fixture","historyState.SessionData","session-sample:","Sample sessions","Show real sessions","historyState.ClearSample"}) do
        assert(not source:find(marker,1,true),"S04 sample leaked into installed UI: "..marker)
    end
    assert(source:find("history.Render(false,row.id,true)",1,true),"exact outcome navigation retained")
    assert(source:find("ns.HistoryRecap.SessionGroups(data.matches)",1,true),"real sessions retained")
    print("S04 clean player UI: PASS (structural guard)")
end

do
    local H=ns.HistoryRecap
    local a={id="run-1:1",peer="P",outcome="won",time=1000,duration=50}
    local b={id="run-1:2",peer="P",outcome="lost",time=1100,duration=50}
    local c={id="run-1:3",peer="P",outcome="won",time=1200,duration=50}
    local archive={{peer="P",bestOf=3,rounds={{id=a.id,outcome="won"},{id=b.id,outcome="lost"},{id=c.id,outcome="won"}}}}
    local groups=H.ShowdownRows({matches={c,b,a}},archive)
    assert(#groups==1 and groups[1].wins==2 and groups[1].losses==1 and groups[1].duration==250)
    assert(groups[1].members[2]==b and H.SessionSelection(groups[1],b.id)==b)
    assert(#H.ShowdownRows({matches={a,c}},archive)==0,"missing round does not invent a series")
    b.outcome="won";assert(#H.ShowdownRows({matches={a,b,c}},archive)==0,"conflicting outcome")
    print("S05 exact round projection: PASS")
end

-- Detached LOCAL fixture: exercise the exact shipped storage transaction
-- without touching installed SavedVariables, live communication or ranks.
do
    local isolated={Challenges={Observe=function()return nil end}}
    local root="addon/DuelsReimagined/Core/"
    assert(loadfile(root.."PersonalHistory.lua"))("DuelsReimagined",isolated)
    assert(loadfile(root.."CompetitiveStorage.lua"))("DuelsReimagined",isolated)
    local P=isolated.CompetitiveStorage
    local owner,peer="Player-1-AAA","Player-2-BBB"
    local client="retail"
    local account,character
    local function Open()
        local store=P.NewPrivateTournamentFixture(function()return account,character end,
            function(a,c)account,character=a,c end,function()return client end,function()return owner end)
        store.MarkLoaded();return store
    end
    local d=Open();local run=assert(d.BeginLocalRun())
    local rounds={}
    for i,outcome in ipairs({"won","lost","won"}) do
        assert(d.RecordLocalObservation(run,{scope="LOCAL",client=client,id=i,kind="standard",
            duelMode="practice",rankReason="practice_agreed",opponent={guid=peer},acceptedAt=i*100,endedAt=i*100+50,
            observedAt=1000+i*100,rankEligible=false,outcome=outcome,endType="knockout",
            reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}))
        rounds[i]={historyID=run..":"..i,outcome=outcome}
    end
    local series={scope="SHOWDOWN",rankEligible=false,state="complete",id="1000-1",
        peer={guid=peer},bestOf=3,score=2,opponentScore=1,rounds=rounds}
    series.state="paused";assert(not d.CommitShowdownHistory(series,owner));series.state="complete"
    series.scope="SIMULATED";assert(not d.CommitShowdownHistory(series,owner));series.scope="SHOWDOWN"
    assert(not d.CommitShowdownHistory(series,"Player-3-CCC"))
    series.score=3;assert(not d.CommitShowdownHistory(series,owner));series.score=2
    rounds[2].outcome="won";assert(not d.CommitShowdownHistory(series,owner));rounds[2].outcome="lost"
    assert(d.CommitShowdownHistory(series,owner));assert(d.CommitShowdownHistory(series,owner))
    d=Open();local saved=assert(d.ReadShowdownHistory())
    assert(#saved==1 and saved[1].rounds[2].id==run..":2","reload and idempotence")
    assert(d.ReadLocalHistory().overall.total==3,"series does not count as another duel")
    client="forever";assert(#assert(d.ReadShowdownHistory())==0);client="retail"
    series.state="disputed";assert(d.CommitShowdownHistory(series,owner))
    d=Open();assert(#assert(d.ReadShowdownHistory())==0 and d.ReadLocalHistory().overall.total==3)
    print("S05 archive: PASS (detached local storage, evidence, scope, client, reload, duplicate, late dispute)")
end

-- Installed S05 view must read actual history; retain offline fixtures only.
do
    local f=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
    local source=f:read("*a");f:close()
    for _,marker in ipairs({"TEMPORARY S05","ClearShowdownTrial","showdownTrial","showdownExample","trial-showdown:","trial-showdown-","Sample Showdowns","Real Showdowns","historyState.ShowdownData","Dawnreaver","Frostward","Emberwake","Silverthorn","Nightbloom"}) do
        assert(not source:find(marker,1,true),"S05 sample leaked: "..marker)
    end
    assert(source:find("ns.CompetitiveStorage.ReadShowdownHistory()",1,true))
    assert(source:find("S.Border(p.rim,C.gold,1)",1,true),"physical one-pixel hover border")
    print("S05 clean player UI: PASS (structural guard)")
end

-- S17: UTC date projection and exact-day filtering, using detached fixtures.
do
    local H=ns.HistoryRecap
    local oldDate=date;date=os.date
    local dec=assert(H.CalendarMonth(2026,12))
    assert(dec.days==31 and dec.offset==1 and H.DayLabel(dec.first)=="01 Dec 2026")
    assert(H.CalendarMonth(2024,2).days==29 and H.CalendarMonth(2100,2).days==28)
    assert(H.CalendarMonth(2026,0)==nil and H.CalendarMonth(1969,12)==nil)
    local day=dec.first+2
    local function row(id,at,opponent,outcome)
        return {id=id,time=at,peer=opponent,identity={name=opponent},outcome=outcome,category="Unranked",kind="standard",duration=60}
    end
    local a=row("a",day*86400,"Mage","won")
    local b=row("b",day*86400-1,"Mage","lost")
    local c=row("c",(day+1)*86400-1,"Priest","lost")
    local future=row("future",(day+2)*86400,"Mage","won")
    local bad=row("bad",nil,"Mage","won")
    local d={scope="LOCAL",asOf=(day+1)*86400-1,matches={future,c,a,b,a,bad}}
    local filtered=H.Filter(d,{day=day,query="Mage",outcome="Win"})
    assert(#filtered==1 and filtered[1]==a,"exact UTC boundary and existing filters")
    assert(#H.Filter(d,{day=day-1})==1 and #H.Filter(d,{day=-1})==0)
    local model=assert(H.RecordedCalendar(d,d.matches,day))
    assert(model.counts[day]==2 and model.counts[day-1]==1 and model.counts[day+2]==nil,"unique, dated, nonfuture retained rows only")
    assert(model.parts.day==3 and model.minimum.day==2 and model.maximum.day==3)
    local subset=H.Filter(d,{query="Mage",outcome="Win"})
    assert(H.RecordedCalendar(d,subset,nil).counts[day]==1)
    local group={time=a.time,members={a,b}}
    assert(#H.GroupPeriod({group},"All time",d.asOf,day-1)==1 and #H.GroupPeriod({group},"All time",d.asOf,day)==1)
    assert(#H.SessionPeriod({group},"All time",d.asOf,day+1)==0,"cross-midnight groups stay intact")
    assert(#H.GroupPeriod({group},"Today (UTC)",d.asOf,nil)==1)
    local empty=assert(H.RecordedCalendar(d,{},nil));assert(next(empty.counts)==nil and empty.parts.day==3)
    d.scope="SIMULATED";assert(not H.RecordedCalendar(d,d.matches,nil))
    d.scope="LOCAL";d.storageReason="unavailable";assert(not H.RecordedCalendar(d,d.matches,nil))
    assert(a.members==nil and a.id=="a","calendar is read-only")
    date=oldDate
    print("S17 recorded dates: PASS (UTC, leap years, filters, deduplication, groups, empty and unavailable)")
end

-- Exercise the existing calendar popup in both recorded-date and scheduling
-- modes using its actual shared implementation and lightweight frame mocks.
do
    local sourceFile=assert(io.open("addon/DuelsReimagined/UI/Widgets.lua","r"))
    local source=sourceFile:read("*a");sourceFile:close()
    local first=assert(source:find("local calendarPopup",1,true))
    local last=assert(source:find("-- Reusable compact picker for SharedMedia",first,true))
    local code=source:sub(first,last-1)
    local frames,env={},{}
    local function Frame(parent,kind)
        local f={parent=parent,kind=kind,shown=true,enabled=true,scripts={},children={}}
        if parent then parent.children[#parent.children+1]=f end
        frames[#frames+1]=f
        local methods={}
        function methods:SetScript(event,fn) self.scripts[event]=fn end
        function methods:Show()self.shown=true end
        function methods:Hide()
            local was=self.shown;self.shown=false
            if was and self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function methods:IsShown()return self.shown end
        function methods:SetShown(v)if v then self:Show()else self:Hide()end end
        function methods:IsEnabled()return self.enabled end
        function methods:SetEnabled(v)self.enabled=v==true end
        function methods:SetText(v)self.text=v end
        function methods:SetSize(w,h)self.w=w;self.h=h end
        function methods:GetFrameStrata()return "HIGH" end
        function methods:GetFrameLevel()return 1 end
        function methods:CreateTexture()return Frame(self,"Texture")end
        return setmetatable(f,{__index=function(_,k)return methods[k] or function()end end})
    end
    local host=Frame(nil,"Frame")
    local Widgets={}
    local Style={Skin=function()end,Text=function(parent,txt)local f=Frame(parent,"Text");f:SetText(txt);return f end,
        Action=function(parent,txt)local f=Frame(parent,"Action");f.label=Frame(f,"Text");f.label:SetText(txt);return f end}
    Widgets.ChoiceControl=function(parent)local f=Frame(parent,"Choice");f.label=Frame(f,"Text");return f,f.label end
    Widgets.CloseChoices=function()
        local p=rawget(env,"openChoicePopup");if p then p:Hide()end;env.openChoicePopup=nil
    end
    local colors=setmetatable({}, {__index=function()return {1,1,1,1}end})
    env=setmetatable({Widgets=Widgets,Style=Style,C=colors,ns={Window={frame=host}},UISpecialFrames={},
        CreateFrame=function(kind,_,parent)return Frame(parent,kind)end,
        ChoiceCatcher=function()return Frame(host,"Catcher")end},{__index=_G})
    if setfenv and loadstring then local chunk=assert(loadstring(code,"calendar"));setfenv(chunk,env);chunk()
    else assert(load(code,"calendar","t",env))()end
    local H=ns.HistoryRecap
    local month=assert(H.CalendarMonth(2026,12))
    local selected,period
    local recorded={parts={year=2026,month=12,day=3},minimum={year=2026,month=11,day=28},
        maximum={year=2026,month=12,day=4},counts={[month.first+2]=2,[month.first-3]=1},
        selected=month.first+2,month=H.CalendarMonth}
    local anchor=Frame(host,"Button")
    assert(Widgets.OpenRecordedDateCalendar(anchor,recorded,function(day,range)selected,period=day,range end))
    local popup=env.openChoicePopup
    assert(popup.h==350)
    local function Find(label,kind)
        for _,f in ipairs(popup.children) do
            if f.kind==kind and f.shown then
                if f.label and type(f.label)=="table" and f.label.text==label then return f end
                for _,c in ipairs(f.children) do if c.kind=="Text" and c.text==label then return f end end
            end
        end
    end
    local function Click(f)assert(f and f.enabled);f.scripts.OnClick(f)end
    local three=assert(Find("3","Button"));assert(three.enabled and three.children[4].shown)
    local four=assert(Find("4","Button"));assert(not four.enabled and not four.children[4].shown)
    assert(not Find(">","Action").enabled and Find("<","Action").enabled)
    Click(Find("<","Action"));assert(Find("28","Button").enabled)
    Click(Find(">","Action"));Click(Find("3","Button"))
    assert(selected==month.first+2 and period=="All time" and not popup.shown)
    assert(Widgets.OpenRecordedDateCalendar(anchor,recorded,function(day,range)selected,period=day,range end))
    Click(Find("Last 7 days","Action"));assert(selected==nil and period=="Last 7 days")
    local schedule={CalendarSelection=function()return {year=2026,month=12,day=4,hour=12,minute=0}end,
        CalendarToday=function()return {year=2026,month=12,day=4,hour=0,minute=0}end,
        CalendarMonth=H.CalendarMonth,ResolveCalendar=function()return 1796385600 end,
        GetSchedulePreview=function()return {starts="12:00",closes="11:00"}end}
    assert(Widgets.OpenCalendar(anchor,schedule,nil,nil,function(value)selected=value end))
    assert(env.openChoicePopup==popup and popup.h==376,"same popup restored for tournament scheduling")
    assert(not Find("Last 7 days","Action") and not Find("3","Button").enabled and Find("4","Button").enabled)
    assert(not Find("4","Button").children[4].shown,"history marker never leaks into tournament mode")
    Click(Find("Confirm date & time","Action"));assert(selected==1796385600 and not popup.shown)
    print("S17 shared calendar: PASS (one popup, recorded-day selection, range presets, month bounds, scheduling restoration)")
end

-- Installed calendar must use retained dates only, with no preview entry point.
do
    local f=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
    local source=f:read("*a");f:close()
    assert(not source:find("PreviewHistoryCalendar",1,true) and not source:find("TEMPORARY S17",1,true))
    f=assert(io.open("addon/DuelsReimagined/UI/Widgets.lua","r"))
    source=f:read("*a");f:close()
    assert(not source:find("historyDates.preview",1,true) and not source:find("TEST PREVIEW - sample dates",1,true))
end
