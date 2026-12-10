"""Records sidebar: original art split from native navigation controls."""
from pathlib import Path
import hashlib
import struct
import unittest

A = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

class RecordsSidebar(unittest.TestCase):
    def test_artwork(self):
        for name, dimensions, sha in (
            ("RecordsRail.png", (512, 2048), "3c79054ebb4de6de16b2a6c9880d738e70815851"),
            ("RecordsClothMatte.png", (512, 2048), "ece9fd55039c8db9b1f623fe36a56ac33f4a3392"),
            ("RecordsSelected.png", (256, 128), "30f37919b10649b412375bacd839471dc35771a2"),
            ("UnifiedMenuIcons.png", (256, 256), "01ca90b17000d305247b724f5d1c07f87c8da657"),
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
        self.assertIn("local unifiedGlyphs={", style)
        self.assertIn("MenuUV(texture,x,y,w,h,256,256)",style)
        self.assertIn("Style.RecordsPageGlyph(icon,key)",style)
        self.assertIn('Style.RecordsPageGlyph(discordIcon,"discord")',(A/"UI/Footer.lua").read_text())
        self.assertNotIn("menuOpts.emblemTexture",nav)
        self.assertFalse((A/"Media/Skin/RecordsIcons.png").exists())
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
        self.assertIn("studioBorder=Relief(-1)",style)
        self.assertIn("Motion.Loop(key,4,Paint)",nav)
        self.assertIn("accent:SetAlpha(0);border:SetAlpha(0);sweep:SetAlpha(0)",nav)
        self.assertIn("local pitch=h*.065",nav)
        self.assertIn("railArt:SetHeight(h*.82)",nav)
        self.assertIn('self,"BOTTOM",0,bottomInset+(#lowerRailButtons-i+.5)*pitch',nav)
        self.assertIn("local bottomInset=h*.035",nav)
        self.assertIn('PLATE_ROOT.."RecordsClothMatte.png"',style)
        self.assertIn("matte:SetAllPoints(art)",style)
        self.assertIn("MenuUV(matte,0,0,482,1564,512,2048)",style)
        self.assertNotIn('SetScript("OnUpdate"',nav)
        self.assertIn("math.min(h/55,w/290,1.15)", style)
        self.assertIn("icon:SetSize(sourceW*scale,sourceH*scale)",style)

    def test_responsive_geometry(self):
        for w in (180, 226, 300):
            for h in (360, 480, 600, 636, 800, 1000):
                width = min(214, w*.95)
                pitch = h*.065
                height = pitch
                centers = [h*.105+i*pitch for i in range(7)]
                self.assertLessEqual(width, w)
                self.assertGreaterEqual(centers[0]-height/2, 0)
                lower = [h-(h*.035+(2-i-.5)*pitch) for i in range(2)]
                self.assertLess(centers[-1]+height/2,h*.82*1025/1564)
                self.assertLess(centers[-1]+height/2,h*.82*.68)
                self.assertLess(h*.82,lower[0]-height/2)
                self.assertAlmostEqual(lower[-1]+height/2,h*.965)
                self.assertEqual(height, pitch)
                for left, right in zip(centers, centers[1:]):
                    self.assertAlmostEqual(left+height/2, right-height/2)
                scale=min(height/55,width/290,1.15)
                self.assertLessEqual(43*scale,width*.20)
                self.assertLessEqual(39*scale,height*.71)

if __name__ == "__main__":
    unittest.main()
