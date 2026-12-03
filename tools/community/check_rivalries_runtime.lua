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
