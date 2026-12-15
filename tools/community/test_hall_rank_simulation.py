"""Hall artwork and retired development routes; live WoW rendering remains unverified."""
from pathlib import Path
import struct
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"


class HallArtworkTests(unittest.TestCase):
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

    def test_hall_fixture_is_removed(self):
        commands = (ADDON / "Core/Commands.lua").read_text(encoding="utf-8")
        source = self.source()
        for command in ("hall preview", "hall win", "hall lose", "hall reset"):
            self.assertNotIn('Register("' + command + '"', commands)
        for marker in ("NewHallMock", "ApplyHallMockResult", "ToggleHallPreview",
                       "SetHallPreviewRank", "HallPreviewResult", "ResetHallPreview",
                       "hall-preview"):
            self.assertNotIn(marker, source)
        self.assertIn('row:EnableMouse(item~=nil)', source)
        self.assertIn('local hasRating=item.confirmed', source)
        self.assertIn('local d=Data();if not d then return end', source)
        self.assertIn('detail=tier.minimum and F("%d Rating",tier.minimum)', source)


if __name__ == "__main__":
    unittest.main()
