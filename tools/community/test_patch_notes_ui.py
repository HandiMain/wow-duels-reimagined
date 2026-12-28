"""Version-owned notes, shared components and truthful release state."""
from pathlib import Path
import re
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def load(path): return (ROOT/path).read_text(encoding="utf-8")
class PatchNotesUITests(unittest.TestCase):
    def test_toc_order(self):
        toc=load("DuelsReimagined.toc")
        sequence=[r"UI\Search.lua",r"UI\PatchNotesData.lua",r"UI\Navigation.lua",r"UI\Options.lua",r"UI\PatchNotes.lua"]
        self.assertEqual([toc.count(p) for p in sequence],[1]*len(sequence))
        self.assertEqual([toc.index(p) for p in sequence],sorted(toc.index(p) for p in sequence))
        self.assertRegex(toc,r"(?m)^## Version: \d+\.\d+\.\d+$")
    def test_catalogue_and_reminder(self):
        data,page,nav=map(load,("UI/PatchNotesData.lua","UI/PatchNotes.lua","UI/Navigation.lua"))
        if "X-DR-Channel: beta" in load("DuelsReimagined.toc"):
            self.assertIn('version="v1.0.0"',data)
            self.assertIn("candidate = true",data)
        self.assertIn("ns.PatchNotesData",page)
        self.assertIn("for index, release in ipairs(ns.PatchNotesData or {})",nav)
        self.assertIn("LatestPublished(releases)",page)
        self.assertIn("if latest and item.data.id==latest.id then Settings.MarkPatchNotesSeen(item.data.id)end",page)
        self.assertIn("release.candidate==true",page)
        self.assertIn("release.demo~=false",page)
        self.assertIn("Development notes. This build has not been released.",page)
        self.assertNotIn("DuelsReimaginedDB",page)
    def test_all_authored_art_and_targets_resolve(self):
        data=load("UI/PatchNotesData.lua")
        paths=re.findall(r'path="([^"]+)"',data)
        self.assertTrue(paths)
        for path in paths:
            self.assertTrue((ROOT/"Media"/path.replace("\\\\","/")).is_file(),path)
        self.assertIn("hero={",data)
        self.assertIn("features={",data)
        page=load("UI/PatchNotes.lua")
        self.assertIn("PaintArt(left,hero.left or",page)
        self.assertIn("PaintArt(right,hero.right)",page)
        self.assertIn("labelOffsetY=10",page)
        self.assertIn("labelOffsetY=opts.labelOffsetY",load("UI/Style.lua"))
        self.assertIn("PaintArt(item.image,entry.art)",page)
        self.assertIn("Search.entries[target]",page)
        self.assertIn('heading:gsub(" Duels Reimagined$","\\nDuels Reimagined")',page)
        self.assertIn('t:SetGradient("HORIZONTAL"',page)
        self.assertIn('local leftFade,rightFade=Fade(banner,false),Fade(banner,true)',page)
        self.assertIn('PlaceArt(item.image,item.imageFade',page)
        self.assertIn('SetGlyph(item.glyph,entry.glyph or featureGlyphs[entry.target])',page)
        self.assertIn('local arrow=Chevron(f)',page)
        self.assertIn('top:SetStartPoint("CENTER",f,-4,8)',page)
        self.assertIn('a.fit=="contain"',page)
        if "X-DR-Channel: beta" in load("DuelsReimagined.toc"):
            self.assertEqual(len(paths),7)
            for path in paths:
                self.assertTrue(path.startswith(r"Artwork\\PatchNotes\\1.0.0\\"),path)
        self.assertIn('local leftJewel,rightJewel=Jewel(f),Jewel(f)',page)
        self.assertIn('local glyph=Glyph(b,key)',page)
        self.assertIn("Search.Open(item)",page)
        self.assertNotIn("SetScript(\"OnUpdate\"",page)
    def test_shared_category_and_action_owners(self):
        page=load("UI/PatchNotes.lua")
        for marker in ("S.CategoryRail(root)","S.CategoryButton(versionCanvas","v.button:SetSelected(i==index)",
                       "W.ScrollBar(sf","S.Action(cta","W.PressFeedback(f,hover)","M.Stop(canvas,1)",
                       "PatchNotes.GetPageScroll","PatchNotes.SetPageScroll","RegisterDeferredUIRoot"):
            self.assertIn(marker,page)
        self.assertNotIn("PatchNotesVersionSelected.png",page)
        self.assertNotIn("PatchNotesVersionRing.png",page)
if __name__=="__main__": unittest.main()
