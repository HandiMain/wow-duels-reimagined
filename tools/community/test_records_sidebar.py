"""Records sidebar: original art split from native navigation controls."""
from pathlib import Path
import hashlib
import struct
import unittest

A = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

class RecordsSidebar(unittest.TestCase):
    def test_artwork(self):
        for name, dimensions, sha in (
            ("RecordsRail.png", (512, 2048), "e0452a82f87a65a87548ee1d56731a86d1c11110"),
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
        self.assertIn("studioBorder=StudioRainbow(surface)",style)
        self.assertIn("local function StudioRainbow(surface)",style)
        self.assertIn("local strips=recordsRimStrips",style)
        body=style.split("local function StudioRainbow(surface)",1)[1].split("function Style.RecordsMenuButton(",1)[0]
        self.assertEqual(body.count("MenuTexture("),1)
        self.assertIn('MenuTexture(surface,RECORDS_SELECTED,"ARTWORK",2)',body)
        self.assertIn("MenuUV(face,1,1,225,72,256,128)",body)
        self.assertIn("face:SetAllPoints(surface)",body)
        self.assertNotIn("segments",body)
        self.assertNotIn("Slice(",body)
        self.assertNotIn("local x,y=w*.055,h*.11",style)
        self.assertIn('accent:SetBlendMode("BLEND")',style)
        self.assertNotIn("studioSweep",style)
        self.assertIn("local selected,hover=Relief(0),Relief(1,true)",style)
        self.assertIn("flashFactory=function() return Relief(2,true) end",style)
        self.assertIn("local function Relief(level,edgeOnly)",style)
        self.assertIn("Motion.Loop(key,6,Paint)",nav)
        self.assertIn("accent:SetAlpha(0);border:SetAlpha(0)",nav)
        self.assertIn("local pitch=h*.060",nav)
        self.assertNotIn("railArt:SetHeight",nav)
        self.assertIn('self,"BOTTOM",0,bottomInset+(#lowerRailButtons-i+.5)*pitch',nav)
        self.assertIn("local bottomInset=h*.325",nav)
        self.assertNotIn("RecordsClothMatte.png",style)
        self.assertFalse((A/"Media/Skin/RecordsClothMatte.png").exists())
        self.assertIn("art:SetAllPoints(parent)",style)
        self.assertNotIn('SetScript("OnUpdate"',nav)
        self.assertIn("math.min(h/55,w/290,1.15)", style)
        self.assertIn("icon:SetSize(sourceW*scale,sourceH*scale)",style)

    def test_responsive_geometry(self):
        for w in (180, 226, 300):
            for h in (360, 480, 600, 636, 800, 1000):
                width = min(214, w*.95)
                pitch = h*.060
                height = pitch
                centers = [h*.095+i*pitch for i in range(7)]
                self.assertLessEqual(width, w)
                self.assertGreaterEqual(centers[0]-height/2, 0)
                lower = [h-(h*.325+(2-i-.5)*pitch) for i in range(2)]
                self.assertGreaterEqual(lower[0]-height/2-(centers[-1]+height/2),h*.069)
                self.assertAlmostEqual(lower[-1]+height/2,h*.675)
                self.assertLess(lower[-1]+height/2,h*1060/1564)
                self.assertEqual(height, pitch)
                for left, right in zip(centers, centers[1:]):
                    self.assertAlmostEqual(left+height/2, right-height/2)
                scale=min(height/55,width/290,1.15)
                self.assertLessEqual(43*scale,width*.20)
                self.assertLessEqual(39*scale,height*.71)

    def test_transient_rim_never_paints_center(self):
        import re
        style=(A/"UI/Style.lua").read_text()
        body=style.split("local recordsRimStrips={",1)[1].split("local function StudioRainbow",1)[0]
        strips=[tuple(map(int,m)) for m in re.findall(r"\{(\d+),(\d+),(\d+),(\d+)\}",body)]
        self.assertEqual(len(strips),4)
        pixels=set()
        for x,y,w,h in strips:
            region={(a,b) for a in range(x,x+w) for b in range(y,y+h)}
            self.assertFalse(pixels & region)
            pixels.update(region)
        self.assertEqual(pixels,{(x,y) for x in range(225) for y in range(72)
            if y<12 or y>=60 or x<14 or x>=211})
        self.assertNotIn((112,36),pixels)

if __name__ == "__main__":
    unittest.main()
