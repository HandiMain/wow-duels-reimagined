"""Approved Options source graphics with live typography for all cards.

These static tests validate the native artwork and retained WoW control owners.
They do not claim an in-game screenshot has been visually verified.
"""
from pathlib import Path
import hashlib
import struct
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
ART = Path(__file__).resolve().parent / "artwork" / "DuelOptionsBanner.png"
OPTIONS = ROOT / "UI" / "Options.lua"

class ApprovedOptionsBannersTests(unittest.TestCase):
    def test_full_resolution_rgba_atlas_with_complete_native_png_chunks(self):
        self.assertFalse((ROOT / "Media" / "Skin" / ART.name).exists())
        data = ART.read_bytes()
        self.assertEqual(data[:8], bytes((137,80,78,71,13,10,26,10)))
        self.assertEqual(struct.unpack(">IIBB", data[16:26]), (2048,256,8,6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),
                         "1981b7fc18b5c0e77a5079470524624e2f329fec8a7093e9237279ea5a4755c9")
        p = 8
        seen = []
        while p < len(data):
            n = struct.unpack(">I",data[p:p+4])[0]
            tag = data[p+4:p+8]
            content = data[p+8:p+8+n]
            crc = struct.unpack(">I",data[p+8+n:p+12+n])[0]
            self.assertEqual(zlib.crc32(tag+content)&0xffffffff,crc)
            seen.append(tag)
            p += n+12
            if tag==b"IEND": break
        self.assertEqual(p,len(data))
        self.assertIn(b"IDAT",seen)

    def test_compact_headers_use_native_plate_and_live_labels(self):
        src=OPTIONS.read_text(encoding="utf-8")
        self.assertEqual(sum(line.lstrip().startswith("Section(") for line in src.splitlines() if 'Section(appearance.warGamesCard,' not in line),10)
        self.assertIn('if appearance.warGamesCard then\n        Section(appearance.warGamesCard,"War Games",',src)
        self.assertNotIn('Style.Plate(band,"cardHeading"',src)
        self.assertIn('seam:SetHeight(Style.Pixel(band,1))',src)
        self.assertIn('local name=BindText(Style.Text(header,title,20,C.pale),title)',src)
        self.assertIn("DuelOptionsIcons.tga",src)
        self.assertIn("widget.optionsY=offset+y",src)
        self.assertIn("ns.Tooltips.Bind(header,function()return {title=Tr(title),detail=Tr(help)}end)",src)
        self.assertNotIn(':SetFont(',src)
        self.assertNotIn("DuelBannerAmbient.png",src)

if __name__ == "__main__":
    unittest.main()
