"""Hall simulation and rank scene assets; live WoW rendering remains unverified."""
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"


class HallRankSimulationTests(unittest.TestCase):
    def source(self):
        return (ADDON / "UI/CompetitiveUI.lua").read_text(encoding="utf-8")

    def test_artwork_registry_and_install_gate(self):
        source = self.source()
        marker = (ADDON / "UI/HallSceneAssets.lua").read_text(encoding="utf-8")
        toc = (ADDON / "DuelsReimagined.toc").read_text(encoding="utf-8")
        self.assertLess(toc.index("UI\\HallSceneAssets.lua"), toc.index("UI\\CompetitiveUI.lua"))
        self.assertIn("ns.HallRankArtworkInstalled==true", source)
        self.assertIn("rankScene:SetTexCoord(HallSceneUV(w+44,topH+17))", source)
        self.assertIn("fallback:SetShown(sceneSlot==nil)", source)
        files = []
        for rank in ("Aspirant","Contender","Veteran","Duelist","Master","Grandmaster"):
            name = "Hall" + rank + ".png"
            self.assertIn(name, source)
            files.append(ADDON / "Media/Skin/Hall" / name)
        if "ns.HallRankArtworkInstalled=true" not in marker:
            self.skipTest("Rank art pack not installed in this checkout")
        import hashlib
        hashes = set()
        for path in files:
            data = path.read_bytes()
            self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack_from(">II", data, 16), (2048,1024))
            hashes.add(hashlib.sha256(data).digest())
        self.assertEqual(len(hashes), 6)

    def test_simulation_uses_real_rank_policy_in_isolation(self):
        source = self.source()
        simulator = source.split("local function NewHallMock", 1)[1].split("local function Fixture", 1)[0]
        simulator = "local function NewHallMock" + simulator
        for forbidden in ("ns.", "SavedVariables", "SendAddonMessage", "FireEvent", "DuelDetector", "Achievements"):
            self.assertNotIn(forbidden, simulator)
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        policy = (ADDON / "Core/SeasonRules.lua").read_text(encoding="utf-8")
        harness = """
local ns={}
(function(...) 
""" + policy + """
end)("DuelsReimagined",ns)
""" + simulator + """
local r=ns.SeasonRules
local m=NewHallMock(r)
for i=1,4 do
    ApplyHallMockResult(r,m,true,100+i)
    assert(r.Rank(m.rating,m.credit,m.rivalCount).provisional)
end
ApplyHallMockResult(r,m,false,105)
assert(r.Rank(m.rating,m.credit,m.rivalCount).name=="Aspirant")
assert(m.stats.wins==4 and m.stats.losses==1 and m.rating==1000)
for i=1,20 do ApplyHallMockResult(r,m,true,106+i) end
assert(m.rating==3000 and r.Rank(m.rating,m.credit,m.rivalCount).name=="Grandmaster")
assert(#m.matches==5 and m.stats.signedStreak==20 and m.peakRating==3000)
ApplyHallMockResult(r,m,false,130)
assert(m.rating==2900 and r.Rank(m.rating,m.credit,m.rivalCount).name=="Master")
assert(m.stats.signedStreak==-1 and m.matches[1].delta==-100)
for _,rating in ipairs({1000,1400,1800,2200,2600,3000}) do
    local seed=NewHallMock(r,rating)
    assert(seed.rating==rating and not r.Rank(seed.rating,seed.credit,seed.rivalCount).provisional)
    assert(#seed.matches==0 and seed.stats.wins==0)
end
local reset=NewHallMock(r)
assert(reset.credit==0 and reset.rivalCount==0 and #reset.matches==0)
"""
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp) / "hall.lua"
            file.write_text(harness, encoding="utf-8")
            result = subprocess.run([lua,str(file)],text=True,capture_output=True)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    def test_preview_commands_and_cleanup(self):
        commands = (ADDON / "Core/Commands.lua").read_text(encoding="utf-8")
        source = self.source()
        for command in ("hall preview","hall win","hall lose","hall reset"):
            self.assertIn('Register("' + command + '"',commands)
        self.assertIn('if not mock or not hall:IsVisible()',source)
        self.assertIn('mock=false;lastPlacementKey,lastCredit=nil,nil',source)
        self.assertIn('scope="SIMULATED"',source)
        self.assertIn('row:EnableMouse(not mock and item~=nil)',source)


if __name__ == "__main__":
    unittest.main()
