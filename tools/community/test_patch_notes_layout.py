"""Responsive release layout and version archive checks."""
from pathlib import Path
import math
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
PAGE=(ROOT/"UI/PatchNotes.lua").read_text(encoding="utf-8")
def geometry(width,features,entries,start):
    compact=width<620
    columns=1 if compact else 2
    card_w=max(1,(width-8-(columns-1)*12)/columns)
    card_h=max(124,min(154,math.floor(card_w*.29)))
    hero=174 if compact else 160
    y=hero+15
    fy=ey=ay=None
    if features:
        fy=y+32
        y=fy+math.ceil(features/columns)*(card_h+12)
    if entries:
        ey=y+32
        y=ey+entries*70
    if start:
        ay=y+2
        y=ay+(112 if compact else 78)+12
    return columns,card_w,card_h,hero,fy,ey,ay,y+30
class PatchNotesLayoutTests(unittest.TestCase):
    def test_launch_and_future_release_layout(self):
        for width in (490,619,620,750,980,1000):
            for features,entries,start in ((4,0,True),(0,9,False),(3,4,False),(0,0,False)):
                cols,cw,ch,hero,fy,ey,ay,height=geometry(width,features,entries,start)
                self.assertLessEqual(cols*cw+(cols-1)*12,width-8)
                self.assertEqual(fy is not None,features>0)
                self.assertEqual(ey is not None,entries>0)
                self.assertEqual(ay is not None,start)
                if fy is not None and ey is not None:
                    self.assertGreaterEqual(ey,fy+math.ceil(features/cols)*(ch+12))
                if ay is not None:
                    self.assertGreaterEqual(height,ay+(112 if cols==1 else 78))
                self.assertGreater(height,hero)
        self.assertEqual(geometry(619,4,0,True)[0],1)
        self.assertEqual(geometry(620,4,0,True)[0],2)
        for marker in ("function PatchNotes.Geometry(width,features,entries,start)",
                       "local compact=width<620","math.ceil(features/columns)*(cardH+12)",
                       "featureHeading:SetShown(g.featureY~=nil)","changesHeading:SetShown(g.entryY~=nil)",
                       "cta:SetShown(g.actionY~=nil)","canvas:SetHeight(g.height);Clamp()"):
            self.assertIn(marker,PAGE)
    def test_independent_scroll_and_navigation(self):
        for marker in ('local versionScroll,versionCanvas,ClampVersions=Scroller(rail)',
                       'local scroll,canvas,Clamp=Scroller(root)',
                       'sf:SetScript("OnMouseWheel"', 'ns.Navigation.SelectKey("patchnotes",release.key)',
                       'versionCanvas:SetHeight(math.max(1,railY))',
                       'versionScroll:SetVerticalScroll(math.max(0,v.offset-versionScroll:GetHeight()/3))',
                       'root:HookScript("OnSizeChanged",LayoutWorkspace)',
                       'PatchNotes.GetPageScroll','PatchNotes.SetPageScroll'):
            self.assertIn(marker,PAGE)
        self.assertNotIn('SetScript("OnUpdate"',PAGE)
if __name__=="__main__": unittest.main()
