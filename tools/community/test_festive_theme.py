"""Exact approved-source artwork and seasonal ownership contracts."""
import hashlib
from pathlib import Path
import struct
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon/DuelsReimagined"


class FestiveThemeTests(unittest.TestCase):
    def test_exact_extracted_atlas(self):
        image = (ADDON / "Media/Skin/WinterVeilAtlas.png").read_bytes()
        self.assertEqual(hashlib.sha256(image).hexdigest(),
                         "af9995fb90992625b78317b43ffce166ccdb814b3defa90d7eba69c47731f708")
        self.assertEqual(image[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack(">IIBB", image[16:26]), (512, 512, 8, 6))

    def test_load_order_and_single_owner(self):
        toc = (ADDON / "DuelsReimagined.toc").read_text(encoding="utf-8")
        name = "UI\\FestiveTheme.lua"
        self.assertEqual(toc.count(name), 1)
        for dependency in ("Core\\RuntimeSafety.lua", "Core\\Settings.lua", "UI\\Style.lua",
                           "UI\\Window.lua", "UI\\Header.lua", "UI\\DuelHUD.lua"):
            self.assertLess(toc.index(dependency), toc.index(name))
        self.assertLess(toc.index(name), toc.index("UI\\Options.lua"))
        source = (ADDON / "UI/FestiveTheme.lua").read_text(encoding="utf-8")
        self.assertIn('CreateAnimation("Translation")', source)
        self.assertNotIn('SetScript("OnUpdate"', source)
        self.assertNotIn("ChristmasSnowfallDB", source)
        self.assertNotIn("Settings.Set(", source)
        self.assertNotIn("UIParent", source)
        settings = (ADDON / "Core/Settings.lua").read_text(encoding="utf-8")
        self.assertIn("festiveTheme = true,", settings)
        self.assertIn('key=="festiveTheme" or key=="reduceMotion"', settings)
        options = (ADDON / "UI/Options.lua").read_text(encoding="utf-8")
        self.assertIn('AddToggle(behaviorCard,"interface","festiveTheme"', options)
        self.assertIn("E(behaviorCard.festiveThemeRow)", options)
        window = (ADDON / "UI/Window.lua").read_text(encoding="utf-8")
        self.assertIn("function Window.SetFestiveBrand(enabled)", window)
        self.assertIn("FitBrand(brandArea,brandArea:GetWidth())", window)


if __name__ == "__main__":
    unittest.main()
