local ns={}
assert(loadfile("addon/DuelsReimagined/Core/HistoryRecap.lua"))("DuelsReimagined",ns)
assert(ns.HistoryRecap.RunSelfTest())
print("Duel Recap: PASS (filtered totals, dates, classes, duplicates and ranked cap)")
