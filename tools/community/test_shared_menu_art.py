"""Verify the approved reusable menu art, with no screenshot or baked labels."""
from pathlib import Path
import hashlib
import re
import struct
import unittest

A=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(p): return (A/p).read_text(encoding="utf-8")

class SharedMenuArt(unittest.TestCase):
    def test_exact_extracted_rgba_assets(self):
        for path,size,sha in (
            ("Media/Skin/DRMenuPlates.png",(256,256),"cbafb33fb278c83f0f2f61772005e6a486684606"),
            ("Media/Icons/DRMenuEmblems.png",(512,128),"d7a203ea7e66d82d38de78738a5d28f51486e263"),
        ):
            data=(A/path).read_bytes()
            self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack_from(">IIBB",data,16),(*size,8,6))
            self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),sha)
        self.assertFalse((A/"Media/Skin/DuelTournamentPlate.png").exists())
        self.assertFalse((A/"Media/Skin/DuelWarGamesPlate.png").exists())

    def test_all_destinations_share_the_renderer(self):
        style=read("UI/Style.lua")
        nav=read("UI/Navigation.lua")
        win=read("UI/Window.lua")
        self.assertEqual(nav.count("Style.MenuButton(button, section.key, section.label"),1)
        self.assertNotIn('Style.MenuButton(close,"close","Close",{danger=true})',win)
        self.assertIn("footerDock=not isPrimary",nav)
        self.assertNotIn("CompetitiveUI.Plaque",nav)
        self.assertNotIn("AchievementUI.Plaque",nav)
        self.assertNotIn("Style.PlateImage(button",nav)
        self.assertNotIn("label:Hide()",nav)
        self.assertIn("opts.emblemTexture",style)
        cells=style.split("local menuEmblems={",1)[1].split("\n}",1)[0]
        specs=re.findall(r"(\w+)=\{(\d+),(\d+),(\d+),(\d+)\}",cells)
        self.assertEqual(len(specs),12)
        cells_by_key={key: tuple(map(int,(x,y,w,h))) for key,x,y,w,h in specs}
        # Review deliberately reuses the Patch Notes emblem cell; all other
        # atlas regions must remain independent and nonoverlapping.
        self.assertEqual(cells_by_key['review'],cells_by_key['patchnotes'])
        rects=[]
        for key,x,y,w,h in specs:
            x,y,w,h=map(int,(x,y,w,h))
            self.assertGreater(w,0);self.assertGreater(h,0)
            self.assertLessEqual(x+w,512);self.assertLessEqual(y+h,128)
            for other,a,b,c,d in rects:
                if {key,other} == {'review','patchnotes'}:
                    continue
                self.assertTrue(x+w<=a or a+c<=x or y+h<=b or b+d<=y,key)
            rects.append((key,x,y,w,h))

    def test_footer_widths(self):
        footer=read("UI/Footer.lua")
        self.assertIn("local rightPad=46",footer)
        self.assertIn("local groups=",footer)
        self.assertNotIn("destinations.options",footer)
        self.assertNotIn("destinations.studio",footer)
        self.assertNotIn("FitUtilityButtons",read("UI/Navigation.lua"))
        self.assertIn("Style.FooterCommandRail(footer)",footer)
        self.assertIn("local contentX,contentW=w*.305,w*.383",footer)
        self.assertIn("local toolsX=w*.778",footer)
        self.assertIn('discord:SetScript("OnClick",Footer.ShowPopup)',footer)
        self.assertIn('discordIcon:SetVertexColor(.345,.396,.949)',footer)
        self.assertNotIn("FooterDockSurface",footer)
        self.assertNotIn("local dock=CreateFrame",footer)
        self.assertIn("MenuUV(art,0,12,1514,47,2048,128)",read("UI/Style.lua"))
        self.assertIn("art:SetAllPoints(parent)",read("UI/Style.lua"))
        self.assertIn("footer:SetHeight(48)",read("UI/Window.lua"))
        self.assertNotIn('Line(seams, footer, "TOPLEFT", "TOPRIGHT"',read("UI/Chrome.lua"))
        for width in range(600,2501):
            version_end=width*.018+min(132,width*.082)
            badge_start=width*.105
            badge_end=badge_start+min(48,width*.033)
            discord_left=width*.170-min(28,width*.038)/2
            discord_right=width*.170+min(28,width*.038)/2
            content_x,content_w=width*.305,width*.383
            tools_x=width*.778
            self.assertLessEqual(version_end,badge_start)
            self.assertLess(badge_end,width*.149)
            self.assertLess(width*.149,discord_left)
            self.assertLess(discord_right,content_x)
            self.assertLess(content_x+content_w,tools_x)
            self.assertGreater(width-46-tools_x,0)
            self.assertGreaterEqual((width-46-tools_x)/3.12,24)
            self.assertAlmostEqual(tools_x+(width-46-tools_x),width-46)


if __name__=="__main__":
    unittest.main()
