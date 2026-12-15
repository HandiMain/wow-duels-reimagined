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
        self.assertIn("ns.HallRankArtworkInstalled=true", marker)
        import hashlib
        expected = {
            "HallAspirant.png": "43959a1af0bb10b6b65c4abc789aa2d23eea27381f7efb7e1ed3e12edb8c086c",
            "HallContender.png": "f25ec3f64580c236be1c3f967fc63955f6c19888399d299783be77f6d9e625f4",
            "HallVeteran.png": "97e9d2da3e9857b960de494205196421865c1b1ba2dabb8ec83c183d012b9e1d",
            "HallDuelist.png": "bcc2a72aea2665a2906d58122e56de4d0d3f8903ce38cde9cc10323015021886",
            "HallMaster.png": "e54343a5cff9825b91bfceb32459d18dd97c76cce134fc87125bf1904ed1682b",
            "HallGrandmaster.png": "546037e62ba76a20b3510c351e4b4a3a994183f3bd9c04a6458d05d4b34be55e",
        }
        hashes = set()
        for path in files:
            data = path.read_bytes()
            self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack_from(">II", data, 16), (2048,1024))
            self.assertEqual(hashlib.sha256(data).hexdigest(), expected[path.name])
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
