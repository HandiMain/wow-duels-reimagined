local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/ClassMatchups.lua"))("DuelsReimagined",ns)
assert(ns.PersonalRecords.RunSelfTest() and ns.PersonalRecords.RunNotificationSelfTest())
assert(ns.ClassMatchups.RunSelfTest())
print("Class Matchups: PASS (isolated class roster, records, filters and highlights)")
