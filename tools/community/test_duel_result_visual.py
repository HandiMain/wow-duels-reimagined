"""Result presentation assets and safe title layout (not a live visual test)."""
from pathlib import Path
import re
import struct
import unittest

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
class ResultVisualTest(unittest.TestCase):
    def test_stat_atlas_is_transparent_and_distinct(self):
        data=(ROOT/"Media/Skin/DuelResultStatIcons.tga").read_bytes()
        self.assertEqual(data[2],2)
        self.assertEqual(data[12:18],bytes((128,0,128,0,32,40)))
        self.assertEqual(len(data),18+128*128*4)
        masks=[]
        for x,y in ((0,0),(64,0),(0,64),(64,64)):
            alpha=bytes(data[18+4*(128*(y+j)+x+i)+3] for j in range(64) for i in range(64))
            masks.append(alpha)
        for alpha in masks[:3]:
            self.assertGreater(sum(v>0 for v in alpha),300)
            self.assertLess(sum(v>0 for v in alpha),2300)
            self.assertGreater(len(set(alpha)),3)
        self.assertEqual(len(set(masks[:3])),3)
        self.assertFalse(any(masks[3]))
    def test_title_clear_of_crest_and_rule(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('DuelResultStatIcons.tga',src)
        self.assertNotIn('INV_Sword_04',src)
        self.assertNotIn('INV_Shield_04',src)
        self.assertNotIn('Spell_Holy_Heal',src)
        self.assertIn('local icons={{0,.5,0,.5},{.5,1,0,.5},{0,.5,.5,1}}',src)
        heading=re.search(r'heading=Label\(card,"VICTORY",(\d+),(\d+),(\d+),-(\d+)',src)
        subtitle=re.search(r'subtitle=Label\(card,"",(\d+),(\d+),(\d+),-(\d+)',src)
        self.assertIsNotNone(heading);self.assertIsNotNone(subtitle)
        self.assertGreaterEqual(int(heading[4]),65+8)
        self.assertLessEqual(int(heading[4])+int(heading[3]),int(subtitle[4]))
    def test_approved_finale_art_is_true_color_transparent(self):
        images=[]
        for name in ("DuelFinaleVictory.tga","DuelFinaleDefeat.tga"):
            data=(ROOT/"Media/Skin"/name).read_bytes()
            self.assertEqual(data[2],2)
            self.assertEqual(data[12:18],bytes((0,2,128,0,32,40)))
            self.assertEqual(len(data),18+512*128*4)
            self.assertFalse(any(data[18:18+512*4]))
            self.assertFalse(any(data[-512*4:]))
            for y in range(128):
                self.assertFalse(any(data[18+y*512*4:22+y*512*4]))
                self.assertFalse(any(data[18+(y*512+511)*4:22+(y*512+511)*4]))
            self.assertGreater(sum(a>0 for a in data[21::4]),3000)
            for i in range(18,len(data),4):
                if data[i+3]==0:self.assertFalse(any(data[i:i+3]))
            images.append(data)
        self.assertNotEqual(*images)
    def test_optional_camera_is_result_owned(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        settings=(ROOT/"Core/Settings.lua").read_text()
        self.assertIn("duelFinaleCamera = false",settings)
        self.assertIn("M.Watch(camera.key,.05",src)
        self.assertIn("data.cameraDelayed=true",src)
        self.assertIn("if not camera.active then return end",src)
        self.assertIn('l.reason~="matching_result_and_finish"',src)
        for marker in ('SetCVar(', 'WorldFrame:Set', 'SetView(', 'MoveViewLeftStart(', 'DoEmote(', 'SetScript("OnUpdate"'):
            self.assertNotIn(marker,src)
    def test_single_signature_result(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('DuelResultBanner.tga',src)
        self.assertIn('heading=Label(card,"VICTORY",48,590,58,-74',src)
        self.assertIn('p.heading:SetTextColor(win and 1 or .73,win and .88 or .86,win and .57 or 1)',src)
        self.assertIn('p.heading:SetTextColor(1,win and .79 or .53,win and .37 or .42)',src)
        self.assertIn('FinaleStyle(p,win,true)',src)
        self.assertIn('FinaleStyle(parts,win,ordinary)',src)
        self.assertIn('BuildResultScene(root)',src)
        self.assertIn('BuildResultScene(frame)',src)
        self.assertNotIn('PaintTypography',src)
        self.assertNotIn('titleSweep',src)
        self.assertIn('PREVIEW  •  SAMPLE DATA',src)
        for retired in ('EquippedResult','ResultTexture','styleId','M.Loop(','SetCharacterCosmetic'):
            self.assertNotIn(retired,src)
        gallery=(ROOT/"UI/DuelistCollectionsUI.lua").read_text()
        self.assertNotIn('Result Styles',gallery)
        self.assertNotIn('R.Preview(outcome,selected)',gallery)
        options=(ROOT/"UI/Options.lua").read_text()
        self.assertIn('Preview victory',options)
        self.assertIn('Preview defeat',options)
        for style in ('Frozen','Infernal','Arcane','Fel','Celestial','Horde','Alliance'):
            self.assertFalse((ROOT/"Media/Skin"/("Result"+style+".blp")).exists())
        collections=(ROOT/"Core/DuelistCollections.lua").read_text()
        self.assertNotIn('{"result",',collections)
        self.assertNotIn('challenge-w78',(ROOT/"Core/Challenges.lua").read_text())

if __name__=="__main__":
    unittest.main()
