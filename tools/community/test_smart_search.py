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
local ns={Localization={Text=function(s)return lt and translations[s] or s end}}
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
print("Smart Search: PASS")
'''
        # A temporary script is used instead of stdin for texlua compatibility.
        import tempfile
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "smart_search.lua"
            path.write_text(script, encoding="utf-8")
            subprocess.run([lua, str(path)], cwd=ROOT, check=True, text=True, capture_output=True)
