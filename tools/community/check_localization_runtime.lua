-- Offline preparation only. No translations or synthetic data ship in UI.
local ns={}
GetLocale=function()return "deDE" end
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",ns)
local T=ns.Localization
assert(T.GetLocale()=="deDE" and T.Text("Hall")=="Hall")
assert(not T.Register("frFR",{Hall="Salle"}))
assert(T.Register("deDE",{Hall="Halle",["Match History"]="Verlauf",
    ["Chapter %d/%d"]="Kapitel %d/%d",["Score %d"]="Punkte %s",
    ["Welcome, Duelist"]="Willkommen, Duellant"}))
assert(T.Text("Hall")=="Halle" and T.Text("Untranslated")=="Untranslated")
assert(T.Format("Chapter %d/%d",2,4)=="Kapitel 2/4")
assert(T.Format("Score %d",5)=="Score 5")
assert(not T.Register("deDE",{Hall="changed",Broken=false}) and T.Text("Hall")=="Halle")
assert(loadfile("addon/DuelsReimagined/UI/Search.lua"))("DuelsReimagined",ns)
local activated=0
ns.Search.Register("page:hall:overview","Hall","Match History","English detail",function()activated=activated+1 end)
assert(ns.Search.Query("Halle")[1].id=="page:hall:overview" and ns.Search.Query("Hall")[1].title=="Halle")
assert(ns.Search.Query("Verlauf")[1] and ns.Search.Query("English detail")[1])
assert(ns.Search.Open(ns.Search.Query("Halle")[1]) and activated==1)
local other={RuntimeSafety=ns.RuntimeSafety}
GetLocale=function()return "enGB" end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",other)
assert(other.Localization.GetLocale()=="enUS" and not other.Localization.Register("enUS",{Hall="changed"}))
GetLocale=function()error("unavailable")end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",other)
assert(other.Localization.GetLocale()=="enUS")
print("Localization foundation: PASS (fallback, active catalog, formatting guard, stable search IDs, English aliases)")
