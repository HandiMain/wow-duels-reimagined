local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/ClassMatchups.lua"))("DuelsReimagined",ns)
assert(ns.PersonalRecords.RunSelfTest() and ns.PersonalRecords.RunNotificationSelfTest())
assert(ns.ClassMatchups.RunSelfTest())
assert(ns.PersonalRecords.RunInsightsSelfTest())
print("Performance Insights: PASS (scope, sample windows, class reuse, duplicates, duration coverage, bounded chart)")
print("Class Matchups: PASS (isolated class roster, records, filters and highlights)")
