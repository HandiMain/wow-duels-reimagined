"""Appearance palette preservation and shared live Options font contracts.

The retired palette TGA is preserved outside the addon; current Options uses
shared live labels and the packaged category icon atlas.
Live WoW screenshots are still required to certify pixel alignment.
"""
from pathlib import Path
import unittest

BASE = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
SOURCE = (BASE / "UI" / "Options.lua").read_text(encoding="utf-8")
ARCHIVED_PALETTE = Path(__file__).resolve().parent / "artwork" / "DuelPaletteMarks.tga"


class AppearanceHeaderRepairTests(unittest.TestCase):
    def test_appearance_palette_retained_and_all_text_uses_shared_font(self):
        self.assertIn("DuelOptionsIcons.tga", SOURCE)
        self.assertIn('mark:SetSize(28,28)', SOURCE)
        self.assertIn('local name=BindText(Style.Text(header,title,20,C.pale),title)', SOURCE)
        self.assertNotIn(':SetFont(', SOURCE)
        self.assertNotIn(':CreateFontString(', SOURCE)

    def test_visual_height_and_responsive_fit_are_safe(self):
        self.assertTrue((BASE / "Media" / "Skin" / "DuelOptionsIcons.tga").is_file())
        self.assertFalse((BASE / "Media" / "Skin" / "DuelPaletteMarks.tga").exists())
        self.assertIn('settingsCard.optionsBand:SetHeight(scale>1.2 and 48 or 38)', SOURCE)
        self.assertIn('settingsScroll:SetPoint("TOPLEFT",settingsCard.optionsBand,"BOTTOMLEFT",2,-3)', SOURCE)
        self.assertIn("LayoutEntries(selected.entries,selected.body,bodyWidth,5,0)", SOURCE)

    def test_complete_palette_image_is_wow_compatible(self):
        data = ARCHIVED_PALETTE.read_bytes()
        self.assertEqual(data[2], 2)  # uncompressed true-color TGA
        self.assertEqual(data[12:16], bytes((64, 0, 64, 0)))
        self.assertEqual(data[16:18], bytes((32, 0x28)))  # BGRA + top-left
        self.assertEqual(len(data), 18 + 64 * 64 * 4)
        alpha = data[21::4]
        self.assertGreater(sum(1 for p in alpha if p > 0), 750)
        self.assertLess(sum(1 for p in alpha if p == 255), 2500)
        self.assertGreater(len(set(alpha)), 3)

    def test_ten_headers_and_options_controls(self):
        self.assertEqual(sum(line.lstrip().startswith("Section(") for line in SOURCE.splitlines() if 'Section(appearance.warGamesCard,' not in line),10)
        self.assertIn('if appearance.warGamesCard then\n        Section(appearance.warGamesCard,"War Games",',SOURCE)
        self.assertIn('Section(boundaryCard,"Boundary Assistant",', SOURCE)
        self.assertIn('Section(preparationCard,"Duel Preparation",', SOURCE)
        self.assertIn('Section(countdownCard,"Combat Visuals",', SOURCE)
        self.assertIn("function appearance:Relayout(width)", SOURCE)
        self.assertIn('ns.Search.Register("setting:" .. key', SOURCE)
        self.assertNotIn('SetScript("OnUpdate"', SOURCE)

if __name__ == "__main__":
    unittest.main()
