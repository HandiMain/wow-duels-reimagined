"""The approved dark card background must hide the *baked-in* sepia top band.

The source cardBody 9-slice includes the unwanted brown strip. Ensure a scoped
overlay covers its interior without redrawing the shared copper border or
covering icons/labels. Static contracts are not in-game pixel proof.
"""
from pathlib import Path
import hashlib
import struct
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"

class FlatDarkOptionsHeaderTests(unittest.TestCase):
    def test_native_clean_gold_art(self):
        data=(Path(__file__).resolve().parent/"artwork"/"DuelOptionsBanner.png").read_bytes()
        self.assertEqual(data[:8],bytes((137,80,78,71,13,10,26,10)))
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(2048,256,8,6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),
            "1981b7fc18b5c0e77a5079470524624e2f329fec8a7093e9237279ea5a4755c9")

    def test_clean_top_over_source_card_plate_below_live_art(self):
        src=(ROOT/"UI/Options.lua").read_text(encoding="utf-8")
        self.assertEqual(src.count('Style.Plate(card,"studioCard",{corner=10})'),1)
        self.assertNotIn('Style.Plate(band,"cardHeading"',src)
        self.assertIn('seam:SetHeight(Style.Pixel(band,1))',src)
        self.assertIn('band:SetHeight(34)',src)
        self.assertIn('settingsScroll:SetPoint("TOPLEFT",hero,"BOTTOMLEFT",0,-12)',src)
        self.assertNotIn("BANNER_AMBIENT",src)

    def test_shared_card_plate_and_approved_other_ui_untouched(self):
        style=(ROOT/"UI/Style.lua").read_text(encoding="utf-8")
        nav=(ROOT/"UI/Navigation.lua").read_text(encoding="utf-8")
        win=(ROOT/"UI/Window.lua").read_text(encoding="utf-8")
        self.assertIn('cardBody = { path=PLATE_ATLAS',style)
        self.assertIn('DuelTabIcons.tga',nav)
        self.assertIn('Style.FooterDockGrip(forgedCorner)',win)
        self.assertIn('Style.FooterDockGrip(gripGlow)',win)
        self.assertIn('Style.FooterDockGrip(gripPress)',win)
        self.assertNotIn('DuelResizeCopper.png',win)

if __name__=="__main__":
    unittest.main()
