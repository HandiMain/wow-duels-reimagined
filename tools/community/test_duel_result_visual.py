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
    def test_result_styles_are_only_presentation(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('if data.preview and data.styleId then',src)
        self.assertIn('return K.EquippedResult()',src)
        self.assertIn('if data.tournament or data.privateTournament then return K.Art("result","classic") end',src)
        self.assertIn('StopStyleEffects()',src)
        self.assertIn('StartStyleEffects(style)',src)
        self.assertIn('ornamentPulse:SetTexture(art)',src)
        self.assertIn('ornament:SetSize(W,410)',src)
        self.assertIn('ornament:SetPoint("TOP",scene,"TOP",0,35)',src)
        self.assertIn('K.ResultTexture(style)',src)
        self.assertIn('background:SetShown(not art)',src)
        self.assertNotIn('K.ResultScene',src)
        self.assertIn('PREVIEW  •  SAMPLE DATA',src)
        self.assertNotIn('SetCharacterCosmetic',src)
        gallery=(ROOT/"UI/DuelistCollectionsUI.lua").read_text()
        self.assertIn('R.Preview(outcome,selected)',gallery)
        self.assertIn('"Test Victory"',gallery)
        self.assertIn('"Test Defeat"',gallery)
    def test_seven_distinct_transparent_ornaments(self):
        files=[ROOT/"Media/Skin"/("Result"+style+".blp") for style in
               ("Frozen","Infernal","Arcane","Fel","Celestial","Horde","Alliance")]
        unique=set()
        for file in files:
            data=file.read_bytes()
            self.assertEqual(data[:12],b"BLP2"+struct.pack("<I4B",1,2,8,7,0))
            w,h=struct.unpack_from("<II",data,12)
            self.assertEqual((w,h),(2048,1024) if file.stem=="ResultFrozen" else (1024,512))
            offset=struct.unpack_from("<I",data,20)[0]
            size=struct.unpack_from("<I",data,84)[0]
            self.assertEqual(size,w*h)
            self.assertEqual(len(data),offset+size)
            # Decode DXT5 alpha at sampled points; no opaque scene or text slab.
            def alpha(x,y):
                start=offset+16*((y//4)*(w//4)+x//4)
                a,b=data[start:start+2]
                palette=[a,b]+([( (7-i)*a+i*b )//7 for i in range(1,7)] if a>b
                               else [((5-i)*a+i*b)//5 for i in range(1,5)]+[0,255])
                bits=int.from_bytes(data[start+2:start+8],"little")
                return palette[(bits>>(3*((y%4)*4+x%4)))&7]
            for x,y in ((0,0),(w-1,0),(0,h-1),(w-1,h-1),(w//2,h*220//512)):
                self.assertLess(alpha(x,y),20)
            samples=[alpha(x,y) for y in range(0,h,8) for x in range(0,w,8)]
            self.assertGreater(sum(a<16 for a in samples)/len(samples),.55)
            self.assertGreater(max(samples),180)
            unique.add(data)
        self.assertEqual(len(unique),7)
        self.assertFalse((ROOT/"Media/Skin/ResultClassic.blp").exists())
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('style.id~="classic" and K and K.ResultTexture(style)',src)
        self.assertIn('DuelResultBanner.tga',src)

    def test_frozen_crown_atlases_are_distinct_and_runtime_owned(self):
        frames=set()
        for name in ("ResultFrozenGrow.blp","ResultFrozenIdle.blp"):
            data=(ROOT/"Media/Skin"/name).read_bytes()
            self.assertEqual(data[:12],b"BLP2"+struct.pack("<I4B",1,2,8,7,0))
            w,h=struct.unpack_from("<II",data,12)
            self.assertEqual((w,h),(2048,1024))
            offset=struct.unpack_from("<I",data,20)[0]
            self.assertEqual(len(data),offset+w*h)
            for row in range(8):
                for col in range(2):
                    # 1024x128 cells, with DXT5's contiguous 4x4 blocks.
                    frame=b"".join(data[offset+16*(y*(w//4)+col*256):
                                        offset+16*(y*(w//4)+(col+1)*256)]
                                   for y in range(row*32,(row+1)*32))
                    self.assertEqual(len(frame),1024*128)
                    frames.add(frame)
        # The growth endpoint and idle beginning intentionally match.
        self.assertGreaterEqual(len(frames),31)
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('if style.id=="frozen" then StartFrozen(win);return end',src)
        self.assertIn('styleMotion.id=="frozen" and DrawFrozen or DrawStyle',src)
        self.assertIn('ornament:SetTexCoord(0,1,.25,1)',src)
        self.assertIn('frozenCrown:SetTexture(nil)',src)
        self.assertIn('if S.Get("reduceMotion")==true then ResetFrozenGeometry();return end',src)
        self.assertIn('ResetFrozenGeometry()',src.split('local function StopStyleEffects()',1)[1].split('local function DrawStyle',1)[0])
        self.assertNotIn('frozen={mask=',src)

if __name__=="__main__":
    unittest.main()
