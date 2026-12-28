"""C32 smart search regression checks against the production registry."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]

class SmartSearchTests(unittest.TestCase):
    def test_registry_matching_and_routing(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        script = r'''
local lt=false
local translations={["Notifications"]="Pranešimai"}
local handbookLocale="enUS"
local ns={Localization={Text=function(s)return lt and translations[s] or s end,
    GetHandbookLocale=function()return handbookLocale end,
    HandbookText=function(s)return handbookLocale=="ltLT" and s=="First lesson" and "Pirma pamoka" or s end},
    Client={IsRetail=function()return false end},
    Handbook={CanOpen=function()return true end,Open=function(key,spread)
        assert(key=="duel" and spread==1);return true
    end},
    HandbookChapters=function(retail)
        assert(not retail)
        return {{key="duel",short="Your First Duel",spreads={{title="First lesson",right="Basics",
            intro="Challenge a player",note="Practice",tip="Dueling",steps={{"Request","Target opponent"}}}}}}
    end,
    Settings={GetDefault=function(key)
        if key=="duelHUDEnabled" then return true elseif key=="duelHUDScale" then return 1 end
    end,Get=function(key)
        if key=="duelHUDEnabled" then return false elseif key=="duelHUDScale" then return 1.15 end
    end}
}
assert(loadfile("addon/DuelsReimagined/UI/Search.lua"))("DuelsReimagined",ns)
local S=ns.Search
local calls,retail=0,false
local function reg(id,title,where,detail,available)
    S.Register(id,title,where,detail,function()calls=calls+1 end,available)
end
reg("notifications","Notifications","Studio","Configure popup sounds")
reg("setting:duelHUDHideCombat","Hide during unrelated combat","Options / Duel Widget","Temporarily hide in combat")
reg("setting:duelHUDEnabled","Show Duel Widget","Options / Duel Widget","Show ordinary duel controls")
reg("setting:duelHUDScale","Duel Widget scale","Options / Duel Widget","Resize the companion")
reg("studio:action-wheel","Action Wheel","Customization Studio","Choose shortcuts")
reg("rating","Rating","Hall","Your competitive rank")
reg("review","Combat Review","Hall","Review recent duels")
reg("retail","Spectator","War Games","Watch matches",function()return retail end)
reg("broken","Broken","Options","Unusable",function()error("not ready")end)
reg("other","Other","Options","Notifications")
local function first(q,id)
    local found=S.Query(q)
    assert(found[1] and found[1].id==id,q..": expected "..id..", got "..tostring(found[1] and found[1].id))
end
first("notifications","notifications")
first("notifcation","notifications")
first("notificatinos","notifications")
first("hide widget in combat","setting:duelHUDHideCombat")
first("radial","studio:action-wheel")
first("elo","rating")
first("replay","review")
first("duel widget scale","setting:duelHUDScale")
assert(#S.Query("spectator")==0 and #S.Query("broken")==0)
retail=true
first("spectator","retail")
local item=S.Query("spectator")[1];retail=false
assert(not S.Open(item) and calls==0)
assert(S.Open(S.Query("rating")[1]) and calls==1)
lt=true;S.RefreshLanguage()
first("pranesimai","notifications")
first("notifications","notifications")
assert(#S.Query("")==0 and #S.Query(string.rep("x",161))==0)
reg("tie:b","Same","Options","")
reg("tie:a","Same","Options","")
first("same","tie:a")
assert(calls==1)
first("first lesson","handbook:duel:1")
first("target opponent","handbook:duel:1")
local lesson=S.entries["handbook:duel:1"]
assert(lesson.tooltip=="Challenge a player" and lesson.details:find("Target opponent",1,true))
reg("long","Long description","Options",string.rep("ž",200).." trailing keyword")
local snippet=S.entries.long.tooltip
assert(snippet==string.rep("ž",150).."…")
first("trailing keyword","long")
assert(S.entries.notifications.tooltip=="Configure popup sounds")
handbookLocale="ltLT"
first("pirma pamoka","handbook:duel:1")
assert(S.entries["handbook:duel:1"].tooltip=="Challenge a player")
assert(S.Open(S.Query("pirma pamoka")[1]))
local v=S.Query("show duel widget")[1]
assert(S.CurrentValue(v)=="OFF")
local scale=S.Query("duel widget scale")[1]
assert(S.CurrentValue(scale)=="115%")
S.BindValue(scale.id,function()return "Localized size"end)
assert(S.CurrentValue(scale)=="Localized size")
S.RefreshLanguage()
scale=S.Query("duel widget scale")[1]
assert(S.CurrentValue(scale)=="Localized size")
assert(S.Open(scale))
assert(S.Open(scale))
local rec,labels=S.Suggestions()
assert(rec[1].id==scale.id and labels[scale.id]=="Recent")
for i=1,3 do
    reg("page:test"..i,"Destination "..i,"Hall","")
    assert(S.Open(S.entries["page:test"..i]))
end
rec,labels=S.Suggestions()
assert(labels[scale.id]=="Frequently used")
S.ClearHistory()
assert(not S.HasHistory() and #S.Suggestions()==0)
assert(S.Open(S.entries["other"]))
assert(not S.HasHistory())
print("Smart Search: PASS (matching, routing, locale, read-only values, local history)")
'''
        # A temporary script is used instead of stdin for texlua compatibility.
        import tempfile
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "smart_search.lua"
            path.write_text(script, encoding="utf-8")
            result = subprocess.run([lua, str(path)], cwd=ROOT, text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
