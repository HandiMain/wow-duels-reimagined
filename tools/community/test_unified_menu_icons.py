"""Native icon extraction and shared renderer contracts (not live WoW)."""
from pathlib import Path
import hashlib, re, struct, unittest, zlib
A=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"

class UnifiedMenuIcons(unittest.TestCase):
    def test_exact_transparent_atlas(self):
        data=(A/"Media/Skin/UnifiedMenuIcons.png").read_bytes()
        self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(256,256,8,6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),"49a4a4a016e2d7e940c3260cfc5c23a5e5bb324a33a2ff9e2aae0c2e60d7376a")
        i=8
        while i<len(data):
            n=struct.unpack_from(">I",data,i)[0]
            self.assertEqual(zlib.crc32(data[i+4:i+8+n])&0xffffffff,struct.unpack_from(">I",data,i+8+n)[0])
            i+=12+n
        self.assertEqual(i,len(data))
    def test_fourteen_independent_native_glyph_regions(self):
        style=(A/"UI/Style.lua").read_text()
        body=style.split("local unifiedGlyphs={",1)[1].split("\n    }",1)[0]
        specs={k:tuple(map(int,(x,y,w,h))) for k,x,y,w,h in re.findall(r"(\w+)=\{(\d+),(\d+),(\d+),(\d+)\}",body)}
        self.assertEqual(set(specs),set("hall leaderboard matchhistory review achievements tournaments wargames options studio discord book community patchnotes addonstatus".split()))
        rects=[]
        for key,(x,y,w,h) in specs.items():
            self.assertGreater(w,0);self.assertGreater(h,0)
            self.assertLessEqual(x+w,256);self.assertLessEqual(y+h,256)
            for a,b,c,d in rects:
                self.assertTrue(x+w<=a or a+c<=x or y+h<=b or b+d<=y,key)
            rects.append((x,y,w,h))
        self.assertEqual(style.count('texture:SetTexture(PLATE_ROOT.."UnifiedMenuIcons.png")'),1)
        self.assertIn("local extracted,extractedAspect=Style.RecordsPageGlyph(icon,key)",style)
        self.assertIn("Style.RecordsPageGlyph(accent,key)",style)
        self.assertIn("icon:SetSize(sourceW*scale,sourceH*scale)",style)
        footer=(A/"UI/Footer.lua").read_text()
        self.assertIn('Style.RecordsPageGlyph(discordIcon,"discord")',footer)
        self.assertIn('emblemTexture=iconBase.."reset.tga"',footer)
        self.assertIn('UtilityAction("Edit Mode","move"',footer)
if __name__=="__main__": unittest.main()
