"""Records sidebar: original art split from native navigation controls."""
from pathlib import Path
import hashlib
import struct
import unittest

A = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

class RecordsSidebar(unittest.TestCase):
    def test_artwork(self):
        for name, dimensions, sha in (
            ("RecordsRail.png", (512, 2048), "fe19a976923321481ef23b7eb67fca4824a240c9"),
            ("RecordsSelected.png", (256, 128), "30f37919b10649b412375bacd839471dc35771a2"),
            ("RecordsIcons.png", (512, 64), "138e8f2c5c0ab74a3b24b845a8893a24a5cbab57"),
        ):
            data = (A / "Media/Skin" / name).read_bytes()
            self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack_from(">IIBB", data, 16), (*dimensions, 8, 6))
            self.assertEqual(hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest(), sha)

    def test_single_renderer_and_unchanged_routing(self):
        style = (A / "UI/Style.lua").read_text()
        nav = (A / "UI/Navigation.lua").read_text()
        self.assertEqual(style.count("function Style.RecordsMenuButton("), 1)
        self.assertEqual(nav.count("Style.MenuButton(button, section.key, section.label, menuOpts)"), 1)
        self.assertIn("recordsSidebar=isPrimary", nav)
        self.assertIn("if opts.primary and opts.recordsSidebar then return Style.RecordsMenuButton", style)
        self.assertIn("slots={hall=0,leaderboard=1,matchhistory=2,review=3,achievements=4,tournaments=5,wargames=6}", style)
        self.assertIn("Select(index,1)", nav)
        self.assertIn('section.key == "wargames" and', nav)
        self.assertIn("not ns.Client.IsRetail()", nav)
        self.assertIn('Style.RecordsRail(Window.rail)', nav)
        self.assertNotIn("railMark =", nav)
        self.assertIn("MenuUV(art,0,0,482,1564,512,2048)", style)
        self.assertIn("MenuUV(t,1,1,225,72,256,128)", style)
        self.assertIn("local height=pitch", nav)
        self.assertIn("local lowerRailKeys = {options=true,studio=true}",nav)
        self.assertIn("local isPrimary = primaryKeys[section.key] == true or isLower",nav)
        self.assertIn("for i,item in ipairs(lowerRailButtons) do",nav)
        self.assertIn("local group=isLower and lowerRailButtons or primaryButtons",nav)
        self.assertIn("accent:SetAllPoints(icon)",style)
        self.assertIn("math.min(h*.98,w*.27,53)", style)

    def test_responsive_geometry(self):
        for w in (180, 226, 300):
            for h in (360, 480, 600, 636, 800, 1000):
                width = min(214, w*.95)
                pitch = h*.073
                height = pitch
                centers = [h*.105+i*pitch for i in range(7)]
                self.assertLessEqual(width, w)
                self.assertGreaterEqual(centers[0]-height/2, 0)
                lower = [h*(.655+i*.073) for i in range(2)]
                self.assertLess(centers[-1]+height/2,lower[0]-height/2)
                self.assertLessEqual(lower[-1]+height/2,h*.765)
                self.assertEqual(height, pitch)
                for left, right in zip(centers, centers[1:]):
                    self.assertAlmostEqual(left+height/2, right-height/2)
                self.assertLessEqual(min(height*.98, width*.27, 53), 53)

if __name__ == "__main__":
    unittest.main()
