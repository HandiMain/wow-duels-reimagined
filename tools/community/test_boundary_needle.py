"""Original compass needle asset and single-angle layer contracts."""
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

class BoundaryNeedleTests(unittest.TestCase):
    def test_original_layers_are_power_of_two_rgba(self):
        for name in ("BoundaryCompassNeedle.tga", "BoundaryCompassSpec.tga"):
            data = (ROOT / "Media" / "Skin" / name).read_bytes()
            self.assertEqual(data[2], 2)
            self.assertEqual(struct.unpack_from("<HHBB", data, 12), (256, 256, 32, 40))
            self.assertEqual(len(data), 18 + 256 * 256 * 4)
            alpha = data[21::4]
            self.assertEqual(min(alpha), 0)
            self.assertGreater(max(alpha), 64)
            self.assertGreater(len(set(alpha)), 16)
    def test_highlights_follow_body_without_tint_or_new_driver(self):
        ui = (ROOT / "UI" / "DuelBoundaryUI.lua").read_text()
        self.assertIn('needle=Tex(compass,"BoundaryCompassNeedle.tga","OVERLAY")', ui)
        self.assertIn('specular=Tex(compass,"BoundaryCompassSpec.tga","OVERLAY");specular:SetAllPoints(needle)', ui)
        self.assertIn("needle:SetRotation(angle);specular:SetRotation(angle)", ui)
        self.assertIn("needle:SetShown(s.angle~=nil);specular:SetShown(s.angle~=nil)", ui)
        self.assertNotIn("specular:SetVertexColor", ui)
        self.assertNotIn('SetScript("OnUpdate"', ui)
        self.assertIn('marker=Tex(overlay,"BoundaryNeedle.tga","OVERLAY")', ui)
