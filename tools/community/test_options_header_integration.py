"""Options header rim and original category atlas; live pixel verification is separate."""
from pathlib import Path
import re
import struct
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"

class OptionsHeaderIntegrationTests(unittest.TestCase):
    def test_one_outer_rim_and_borderless_header(self):
        src=(ROOT/"UI/Options.lua").read_text(encoding="utf-8")
        card=src.split("local function Card(",1)[1].split("local appearance=Page",1)[0]
        self.assertEqual(card.count("Style.Plate("),1)
        self.assertIn('Style.Plate(card,"studioCard",{corner=10})',card)
        self.assertNotIn("cardHeading",card)
        self.assertIn('face:SetPoint("TOPLEFT",card,"TOPLEFT",4,-4)',card)
        self.assertIn('seam:SetHeight(Style.Pixel(band,1))',card)
        self.assertIn('card.optionsBand:SetHeight(scale>1.2 and 44 or 35)',src)
        self.assertIn('Style.ConstrainText(block.heading,laneWidth-58,card.optionsBand:GetHeight()-4,10,false)',src)
    def test_original_atlas_ten_nonempty_separate_cells(self):
        b=(ROOT/"Media/Skin/DuelOptionsIcons.tga").read_bytes()
        self.assertEqual((b[2],b[16],b[17]),(2,32,40))
        self.assertEqual(struct.unpack_from("<HH",b,12),(128,128))
        self.assertEqual(len(b),18+128*128*4)
        for k in range(16):
            alpha=[b[18+4*((k//4*32+y)*128+k%4*32+x)+3] for y in range(32) for x in range(32)]
            if k<10:
                self.assertGreater(sum(a>0 for a in alpha),80)
                self.assertGreaterEqual(max(alpha),224)
                self.assertGreater(len(set(alpha)),2)
            else: self.assertEqual(max(alpha),0)
            for x in range(32):
                self.assertEqual(alpha[x],0)
                self.assertEqual(alpha[31*32+x],0)
                self.assertEqual(alpha[x*32],0)
                self.assertEqual(alpha[x*32+31],0)
        src=(ROOT/"UI/Options.lua").read_text(encoding="utf-8")
        icons=re.findall(r'Section\(\w+,"[^"]+","([^"]+)"',src)
        self.assertEqual(icons,["appearance","window","access","duel","preparation","boundary","combat","notifications","sounds","integrations"])
        self.assertIn('mark:SetSize(28,28)',src)
        self.assertIn('Style.TintedImage(header,iconAtlas,C.gold,"ARTWORK")',src)
