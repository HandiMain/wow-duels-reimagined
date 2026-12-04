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
