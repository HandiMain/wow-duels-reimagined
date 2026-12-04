local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Rivalries.lua"))("DuelsReimagined",ns)
assert(ns.PersonalRecords.RunNotificationSelfTest==nil,"PersonalRecords.RunNotificationSelfTest must not ship")
assert(ns.PersonalRecords.RunSelfTest==nil,"PersonalRecords.RunSelfTest must not ship")
assert(ns.Rivalries.RunSelfTest==nil,"Rivalries.RunSelfTest must not ship")
local tests=assert(loadfile("tools/community/fixtures/StatisticsSelfTests.lua"))("DuelsReimagined",ns)
assert(tests.PersonalRecords.RunSelfTest() and tests.PersonalRecords.RunNotificationSelfTest())
assert(tests.Rivalries.RunSelfTest())
print("Rivalries: PASS (isolated evidence, highlights, streaks, filters and record regression)")

-- Offline fixture, never installed with the addon.
do
    local R=ns.Rivalries
    local history={}
    for i=1,7 do history[i]={id=tostring(i),opponent="Player-1-2",kind="standard",outcome=i%2==0 and "lost" or "won",time=100+i} end
    history[8]={id="8",opponent="Player-1-2",kind="standard",outcome="fled",time=108}
    history[9]={id="9",opponent="Player-1-3",kind="standard",outcome="lost",time=109}
    history[10]={id="10",opponent="Player-1-1",kind="standard",outcome="won"}
    history[11]={id="11",opponent="Player-1-2",kind="unclassified",outcome="won"}
    local localData={scope="LOCAL",character="Player-1-1",history=history}
    local v=R.FamiliarIndex(localData)
    assert(v["Player-1-2"].total==7 and v["Player-1-2"].wins==4 and v["Player-1-2"].losses==3)
    assert(#v["Player-1-2"].recent==5 and v["Player-1-2"].recent[1]=="won" and v["Player-1-2"].recent[2]=="lost" and v["Player-1-2"].last==107)
    assert(v["Player-1-3"].total==1 and not v["Player-1-1"] and history[8].outcome=="fled")
    assert(next(R.FamiliarIndex({scope="SIMULATED",character=localData.character,history=history}))==nil)
    assert(next(R.FamiliarIndex(nil))==nil)
    print("Familiar opponents: PASS (local scope, standard knockout counts, five newest, self exclusion)")
end

-- S18: exact retained identities, dates, outcome semantics and unavailable state.
do
    local R=ns.Rivalries
    local id="Player-1-BBB"
    local function row(key,peer,time,outcome,kind)
        return {id=key,peer=peer,time=time,outcome=outcome,kind=kind or "standard"}
    end
    local a=row("a",id,100,"lost")
    local b=row("b",id,200,"won")
    local c=row("c",id,300,"they_fled")
    local d=row("d",id,nil,"fled")
    local e=row("e",id,250,"unknown")
    local data={scope="LOCAL",me="Player-1-AAA",matches={c,b,a,b,d,e,row("other","Player-1-CCC",50,"won"),row("not-duel",id,500,"won","unclassified")}}
    local model=R.HistoryTogether(data,id)
    assert(model.available and model.total==5 and model.wins==2 and model.losses==2 and model.unknown==1 and model.rate==.5)
    assert(model.first==a and model.last==c and R.HistoryTogether(data,"Player-1-NEW").total==0)
    assert(not R.HistoryTogether(data,data.me).available)
    data.scope="SIMULATED";assert(not R.HistoryTogether(data,id).available)
    data.scope="LOCAL";data.storageReason="unavailable";assert(not R.HistoryTogether(data,id).available)
    print("S18 opponent history: PASS (retained GUID, duplicate exclusion, exact dates, unknown outcomes, local scope)")
end
