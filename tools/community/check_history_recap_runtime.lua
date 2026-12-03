local ns={}
assert(loadfile("addon/DuelsReimagined/Core/HistoryRecap.lua"))("DuelsReimagined",ns)
assert(ns.HistoryRecap.RunSelfTest==nil,"HistoryRecap.RunSelfTest must not ship")
local tests=assert(loadfile("tools/community/fixtures/StatisticsSelfTests.lua"))("DuelsReimagined",ns)
assert(tests.HistoryRecap.RunSelfTest())
print("Duel Recap: PASS (filtered totals, dates, classes, duplicates and ranked cap)")
