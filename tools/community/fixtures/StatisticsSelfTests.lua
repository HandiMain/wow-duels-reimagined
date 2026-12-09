local _,ns=...
-- Offline-only regression fixtures; exercise the shipped projection APIs.
-- Never loaded by the player addon.
local T={}

T.PersonalRecords={}
function T.PersonalRecords.RunNotificationSelfTest()
    local R=assert(ns.PersonalRecords)
    local a=R.Improvements({fastest=12.6,streak=16,rating=2400,dailyWins=3},
        {fastest=8.4,streak=17,rating=2450,dailyWins=3,days=1})
    assert(#a==3 and a[1].key=="rating" and a[2].index==3 and a[3].index==1)
    assert(#R.Improvements({fastest=8.4,streak=17},{fastest=9,streak=17})==0)
    assert(#R.Improvements({}, {fastest=8.4,streak=1})==0)
    assert(#R.Improvements({fastest=8.44},{fastest=8.41})==0)
    return true
end
function T.PersonalRecords.RunSelfTest()
    local R=assert(ns.PersonalRecords)
    local t=172800
    local function row(id,outcome,category,duration,day,peer,kind,confirmed)
        return {id=id,outcome=outcome,category=category,duration=duration,time=day and t+day*86400,peer=peer,kind=kind or "standard",confirmed=confirmed}
    end
    local a=row("a","won","Unranked",15,0,"r1")
    local b=row("b","won","Ranked",8.4,0,"r1",nil,true)
    local c=row("c","lost","Ranked",758,1,"r2",nil,true)
    local d=row("d","won","Unranked",20,2,"r1")
    local e=row("e","unknown","Unranked",100,2,"r1")
    local f=row("f","won","Rating capped",10,4,"r2",nil,true)
    local g=row("g","won","Disputed",12,nil,"r2")
    local data={scope="SIMULATED",me="me",matches={g,f,e,d,c,b,a,a},asOf=t+5*86400}
    local p={peakRating=1700,seasons={{peakRating=2450},{peakRating=1800}}}
    local all=R.Evaluate(data,"All Duels",p)
    assert(all.count==6 and all.values.fastest==8.4 and all.values.longest==758)
    assert(all.values.streak==2 and all.values.dailyWins==2 and all.values.dailyDuels==2 and all.values.days==3 and all.values.rival==3 and all.values.rating==2450)
    local ranked=R.Evaluate(data,"Ranked",p)
    assert(ranked.count==3 and ranked.values.streak==1 and ranked.values.rating==2450)
    local unranked=R.Evaluate(data,"Unranked",p)
    assert(unranked.count==2 and unranked.values.fastest==15 and unranked.values.rating==nil and unranked.values.days==1)
    assert(R.Format("rating",nil,"Unranked")=="N/A" and R.Format("longest",758)=="12m 38s" and R.Format("rating",2450)=="2,450")
    local disabled=R.Evaluate({scope="LOCAL",recordingDisabled=true,matches=data.matches},"All Duels",p)
    assert(disabled.count==0 and next(disabled.values)==nil and disabled.reason)
    assert(next(R.Evaluate({scope="LOCAL",storageReason="bad"},"All Duels",p).values)==nil)
    assert(next(R.Evaluate({scope="LOCAL",matches={}},"All Duels").values)==nil)
    return true
end
function T.PersonalRecords.RunInsightsSelfTest()
    local R=assert(ns.PersonalRecords)
    local d={scope="SIMULATED",client="retail",matches={}}
    for i=1,100 do
        d.matches[i]={id=tostring(i),kind="standard",category="Unranked",
            outcome=i<=20 and (i<=14 and "won" or "lost") or "lost",duration=i<=20 and 40 or 60,
            opponentClass=i<=10 and "WARRIOR" or "ROGUE"}
    end
    local m=R.Insights(d,"All Duels",20)
    assert(m.count==20 and m.wins==14 and m.losses==6 and m.rate==.7 and m.rateDelta==.7)
    assert(m.duration==40 and m.durationDelta==-20 and #m.form==10 and #m.points==20 and m.points[#m.points]==.7)
    assert(m.strongest.class=="WARRIOR" and m.weakest.class=="ROGUE" and m.lengths[2].total==20)
    assert(m.spread==1)
    assert(R.Insights(d,"Ranked",20).count==0)
    assert(R.Insights(d,"Unranked",50).count==50)
    assert(R.Insights(d,"All Duels","all").count==100 and #R.Insights(d,"All Duels","all").points==48)
    assert(not R.Insights(d,"All Duels","all").rateDelta)
    -- Bounded windows are identical to the full input but never inspect
    -- older rows once their comparison/rolling window is fully populated.
    local big={scope="SIMULATED",client="retail",matches={}}
    local visited=0
    for i=1,8192 do
        local index=i
        local row={id=tostring(i),kind="standard",category="Unranked",outcome=i%3==0 and "lost" or "won",duration=30+i%20,opponentClass="WARRIOR"}
        big.matches[i]=setmetatable({},{__index=function(_,k)
            if k=="id" then visited=math.max(visited,index) end
            return row[k]
        end})
    end
    local function Equal(a,b)
        if type(a)~=type(b) then return false end
        if type(a)~="table" then return a==b end
        for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
        for k in pairs(b) do if a[k]==nil then return false end end
        return true
    end
    for _,period in ipairs({20,50}) do
        visited=0
        local full=R.Insights(big,"All Duels",period)
        -- Track the furthest inspected row, not repeated field access by
        -- the canonical class evaluator within the selected window.
        assert(visited==2*period and full.count==period)
        local short={scope=big.scope,client=big.client,matches={}}
        for i=1,2*period do short.matches[i]=big.matches[i] end
        assert(Equal(full,R.Insights(short,"All Duels",period)))
    end
    assert(R.Insights(big,"All Duels","all").count==8192)
    local duplicate=d.matches[1]
    table.insert(d.matches,1,duplicate)
    table.insert(d.matches,1,{id="disputed",kind="standard",category="Disputed",outcome="won"})
    assert(R.Insights(d,"All Duels",20).wins==14 and R.Insights(d,"All Duels","all").count==100)
    duplicate.duration=nil
    assert(R.Insights(d,"All Duels",20).durationCount==19 and not R.Insights(d,"All Duels",20).durationDelta)
    local short={scope="SIMULATED",client="forever",matches={duplicate}}
    m=R.Insights(short,"All Duels",20)
    assert(m.count==1 and not m.spread and not m.rateDelta and #m.points==0 and not m.strongest)
    d.scope="LOCAL";d.recordingDisabled=true
    m=R.Insights(d,"All Duels",20);assert(m.count==0 and m.reason and not m.rate and #m.points==0)
    d.recordingDisabled=false;d.storageReason="invalid";assert(R.Insights(d).count==0)
    assert(R.Insights({scope="PRIVATE_TEST",matches=d.matches}).count==0)
    return true
end

T.Rivalries={}
function T.Rivalries.RunSelfTest()
    local R=assert(ns.Rivalries)
    local d={scope="SIMULATED",me="self",matches={}}
    local function add(peer,outcome,id,category,kind)
        table.insert(d.matches,1,{id=id,peer=peer,outcome=outcome,kind=kind or "standard",
            category=category or "Unranked",confirmed=category=="Ranked",identity={name=peer}})
    end
    for i=1,7 do add("A",i<=3 and "lost" or "won","a"..i) end
    for i=1,5 do add("B",i==1 and "won" or "lost","b"..i,"Ranked") end
    for i=1,4 do add("C","won","c"..i) end
    add("A","won","a7");add("A","lost","excluded","Unranked","death_duel")
    local m=R.Evaluate(d,"All Duels")
    assert(#m.rows==3 and m.byId.A.total==7 and m.byId.A.streak==4 and m.byId.A.bestLoss==3)
    assert(m.highlights.greatest.id=="A" and m.highlights.nemesis.id=="B" and m.highlights.dominant.id=="A")
    assert(m.byId.A.recent[1].id=="a7" and m.byId.A.recent[7].id=="a1")
    assert(R.Sorted(m,"Win rate")[1].id=="C")
    assert(#R.Evaluate(d,"Ranked").rows==1 and #R.Evaluate(d,"Unranked").rows==2)
    d.scope="LOCAL";d.recordingDisabled=true
    assert(#R.Evaluate(d,"All Duels").rows==0)
    d.recordingDisabled=false;d.storageReason="bad"
    assert(#R.Evaluate(d,"All Duels").rows==0)
    return true
end

T.ClassMatchups={}
function T.ClassMatchups.RunSelfTest()
    local M=assert(ns.ClassMatchups)
    local d={scope="SIMULATED",client="retail",matches={}}
    local function add(id,class,outcome,category,kind,confirmed)
        table.insert(d.matches,1,{id=id,identity=class and {class=class} or nil,outcome=outcome,category=category or "Unranked",kind=kind or "standard",confirmed=confirmed})
    end
    for i=1,10 do add("a"..i,"WARRIOR",i<=8 and "won" or "lost") end
    for i=1,10 do add("b"..i,"MAGE",i<=2 and "won" or "lost","Ranked",nil,true) end
    for i=1,4 do add("c"..i,"ROGUE","won") end
    add("a1","WARRIOR","won");add("unknown",nil,"won");add("evoker","EVOKER","lost","Pending")
    add("death","MAGE","won",nil,"unclassified");add("unfinished","MAGE","unknown")
    local m=M.Evaluate(d,"All Duels")
    assert(#m.rows==13 and m.count==26 and m.unknown==1)
    assert(m.byClass.WARRIOR.total==10 and m.byClass.WARRIOR.rate==.8 and m.strongest.class=="WARRIOR")
    assert(m.weakest.class=="MAGE" and m.byClass.MAGE.rate==.2 and m.byClass.DRUID.rate==nil)
    assert(M.Sorted(m,"Win rate")[1].class=="ROGUE")
    assert(M.Evaluate(d,"Ranked").count==10 and M.Evaluate(d,"Unranked").count==15)
    d.client="forever";m=M.Evaluate(d,"All Duels");assert(#m.rows==9 and m.unknown==2 and not m.byClass.EVOKER)
    table.insert(d.matches,1,{id="class-only",opponentClass="PRIEST",kind="standard",outcome="won",category="Unranked"})
    assert(M.Evaluate(d,"All Duels").byClass.PRIEST.wins==1)
    d.scope="LOCAL";d.recordingDisabled=true;m=M.Evaluate(d,"All Duels");assert(m.count==0 and #m.rows==9 and not m.strongest)
    d.recordingDisabled=false;d.storageReason="bad";assert(M.Evaluate(d,"All Duels").count==0)
    return true
end

T.HistoryRecap={}
function T.HistoryRecap.RunSelfTest()
    local H=assert(ns.HistoryRecap)
    local t=20000*86400+400
    local a={id="a",time=t,opponentClass="MAGE",outcome="won",category="Ranked",confirmed=true,identity={name="Test"}}
    local b={id="b",time=t-86400,outcome="lost",category="Unranked",opponentClass="ROGUE"}
    local c={id="c",outcome="unknown",category="Unranked"}
    local d={id="d",time=t-8*86400,outcome="they_fled",category="Rating capped",confirmed=true}
    local data={asOf=t,matches={a,b,c,d,a}}
    local rows,s=H.Filter(data,{})
    assert(#rows==4 and s.wins==2 and s.losses==1 and s.winRate==2/3)
    rows,s=H.Filter(data,{period="Today (UTC)"});assert(#rows==1 and rows[1]==a)
    rows=H.Filter(data,{period="Last 7 days"});assert(#rows==2)
    rows=H.Filter(data,{period="Last 30 days"});assert(#rows==3)
    rows=H.Filter(data,{kind="Ranked"});assert(#rows==2)
    rows=H.Filter(data,{class="MAGE",query="test"});assert(#rows==1 and rows[1]==a)
    rows=H.Filter(data,{class="Unknown class",outcome="Unknown"});assert(#rows==1 and rows[1]==c)
    rows=H.Filter(data,{sort="time",ascending=true});assert(rows[1]==d and rows[4]==c)
    rows=H.Filter(data,{sort="time",ascending=false});assert(rows[1]==a and rows[4]==c)
    data.asOf=nil;local why;rows,s,why=H.Filter(data,{period="Today (UTC)"});assert(#rows==0 and why)
    return true
end

return T
