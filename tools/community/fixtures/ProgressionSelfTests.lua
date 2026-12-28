local _,ns=...
-- Offline-only regression fixtures for actual progression and rotation APIs.
-- No player addon load, simulated rewards, or SavedVariables writes.
local T={}
function T.Tournament()
    local A=assert(ns.Achievements)
    local data={scope="LOCAL",recordingDisabled=true}
    local function Row(model,id)
        for _,r in ipairs(model.rows) do if r.id==id then return r end end
    end
    for _,scope in ipairs({"SIMULATED","PRIVATE_TEST"}) do
        local cup={id="fixture",scope=scope,played=true,placement=1,finishedAt=1700000000,count=32,
            wins=2,losses=0,matches={{won=true,score="2 - 0"},{won=true,score="2 - 0"}}}
        local host={id="host",scope=scope,hosted=true,finishedAt=1700000001}
        local m=A.Evaluate(data,{cup,cup,host},scope)
        assert(m.total==61 and m.points==0 and m.earned==0 and m.categories.Tournaments.earned==7)
        assert(m.categories.Challenges.total==6 and m.categories.Challenges.earned==0)
        assert(Row(m,"tourbegin").earned and Row(m,"tourfinal").earned and Row(m,"tourwin").earned
            and Row(m,"toursweep").earned and Row(m,"tourarena").earned and Row(m,"tourhost").earned)
        assert(Row(m,"tourreign").progress==1 and Row(m,"tourveteran").progress==1)
        cup.matches[1].forfeit=true
        assert(not Row(A.Evaluate(data,{cup},scope),"toursweep").earned)
        cup.matches[1].forfeit=nil;cup.matches[1].score="2 - 1"
        assert(not Row(A.Evaluate(data,{cup},scope),"toursweep").earned)
        assert(Row(A.Evaluate(data,{cup},"LOCAL"),"tourwin").unavailable)
        assert(not Row(A.Evaluate(data,{cup},scope=="SIMULATED" and "PRIVATE_TEST" or "SIMULATED"),"tourwin").earned)
    end
    return true
end
function T.Expansion()
    local A=assert(ns.Achievements)
    local function Row(m,id) for _,r in ipairs(m.rows) do if r.id==id then return r end end end
    for _,client in ipairs({"forever","retail"}) do
        local rows={}
        local function Add(peer,outcome,time,kind)
            table.insert(rows,1,{id="test-"..(#rows+1),kind=kind or "standard",peer=peer,outcome=outcome,time=time})
        end
        local day=1700000000
        for i=1,5 do Add("rival","lost",day+i) end
        Add("rival","won",day+6)
        for i=1,44 do Add("rival","won",day+i*86400) end
        local d={scope="SIMULATED",client=client,matches=rows}
        local m=A.Evaluate(d)
        assert(m.total==61 and Row(m,"rematch").earned and Row(m,"revenge").earned)
        assert(m.categories.Challenges.total==6 and m.categories.Challenges.earned==0)
        assert(Row(m,"familiar").earned and Row(m,"eternalrival").earned and Row(m,"nemesis").earned)
        assert(Row(m,"regular").earned and not Row(m,"wayoflife").earned and Row(m,"wayoflife").progress==45)
        table.insert(rows,1,rows[1]);assert(A.Evaluate(d).points==m.points)
        local bad=A.Evaluate({scope="SIMULATED",matches={{id="b",kind="standard",peer="r",outcome="won"},{id="x",kind="standard",peer="r",outcome="unknown"},{id="a",kind="standard",peer="r",outcome="lost"}}})
        assert(not Row(bad,"rematch").earned and Row(bad,"regular").progress==0)
        local changes={}
        for i=1,25 do changes[i]={id="rated-"..i,weight=1,winner="me",loser="r"..i,time=day+i} end
        changes[26]=changes[1]
        local c={scope="SIMULATED",client=client,me="me",achievementReplay={client=client,scope="SIMULATED",changes=changes}}
        assert(Row(A.Evaluate(c),"rankedrivals").earned)
        c.achievementReplay.scope="PEER";assert(Row(A.Evaluate(c),"rankedrivals").unavailable)
        local tour={}
        for i=1,10 do tour[i]={id="cup"..i,scope="SIMULATED",played=true,placement=1,count=16,finishedAt=day+i,hosted=true,matches={}} end
        local t=A.Evaluate({scope="LOCAL",recordingDisabled=true},tour,"SIMULATED")
        for _,id in ipairs({"tourcontender","tourbacktoback","tourstalwart","tourceremonies","tourgrandhost","tourbigstage","tourpath"}) do assert(Row(t,id).earned,id) end
        assert(t.points==0 and Row(t,"collector").progress==0)
        tour[2].placement=4
        local interrupted=A.Evaluate({scope="LOCAL"},{tour[1],tour[2],tour[3]},"SIMULATED")
        assert(not Row(interrupted,"tourbacktoback").earned)
        -- The same completed event cannot count twice toward a streak.
        local dupe=A.Evaluate({scope="LOCAL"},{tour[1],tour[1]},"SIMULATED")
        assert(not Row(dupe,"tourbacktoback").earned)
        assert(Row(A.Evaluate({scope="LOCAL"},tour,"LOCAL"),"tourpath").unavailable)
        assert(Row(A.Evaluate({scope="LOCAL",recordingDisabled=true,matches=rows}),"rematch").unavailable)
        local collection={}
        for i=1,500 do
            table.insert(collection,1,{id="collection-"..i,kind="standard",peer=i<=50 and "old-rival" or "peer-"..i,outcome="won",time=day+i*86400})
        end
        local earned=A.Evaluate({scope="SIMULATED",client=client,matches=collection})
        assert(Row(earned,"collector").earned and Row(earned,"collector").earnedAt)
        local qualifying=0
        for _,r in ipairs(earned.rows) do
            if r.earned and r.id~="collector" and not r.testOnly then qualifying=qualifying+1 end
        end
        assert(qualifying>=20 and earned.earned==qualifying+1)
    end
    return true
end
function T.Challenges()
    local Q=assert(ns.Challenges)
    local DAY=86400
    for _,client in ipairs({"retail","forever"}) do
        for _,week in ipairs({false,true}) do
            for i=1,120 do
                local a,b=Q.Rotation(i,week,client),Q.Rotation(i+1,week,client)
                for slot=1,3 do assert(a[slot].key~=b[slot].key) end
            end
        end
    end
    local t=1764547200 -- UTC Monday
    local actor,peer="Player-1-A","Player-1-B"
    local function row(time,outcome,p) return {kind="standard",time=time,outcome=outcome,opponent=p or peer,class="MAGE",duration=120} end
    local a=assert(Q.Observe(nil,row(t,"lost"),actor,"retail"))
    a=assert(Q.Observe(a,row(t+1,"won"),actor,"retail"))
    a=assert(Q.Observe(a,row(t+2,"won"),actor,"retail"))
    local b=assert(Q.Observe(a,row(t+3,"won"),"Player-1-C","retail"))
    assert(b.day.duels==3 and b.week.duels==3 and b.day.rematch==1 and b.day.streak==0)
    local nextDay=assert(Q.Observe(b,row(t+DAY,"won"),actor,"retail"))
    assert(nextDay.day.duels==1 and nextDay.week.duels==4 and nextDay.dailyTotal>=b.dailyTotal)
    local nextWeek=assert(Q.Observe(nextDay,row(t+7*DAY,"won"),actor,"retail"))
    assert(nextWeek.week.duels==1 and nextWeek.weeklyTotal>=nextDay.weeklyTotal)
    assert(not Q.Observe(nextWeek,row(t,"won"),actor,"retail"))
    local model=Q.Model(nextWeek,t+7*DAY,"retail",true)
    assert(not model.available and #model.daily==3 and #model.weekly==3)
    return true
end
return T
