local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Rivalries.lua"))("DuelsReimagined",ns)
assert(ns.PersonalRecords.RunSelfTest() and ns.PersonalRecords.RunNotificationSelfTest())
assert(ns.Rivalries.RunSelfTest())
print("Rivalries: PASS (isolated evidence, highlights, streaks, filters and record regression)")
