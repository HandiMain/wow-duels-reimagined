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

    def test_functional_gauge_assets_and_single_model(self):
        for name in ("BoundaryGaugeBase.tga", "BoundaryGaugeSegment.tga"):
            data = (ROOT / "Media" / "Skin" / name).read_bytes()
            self.assertEqual(struct.unpack_from("<HHBB", data, 12), (256, 256, 32, 40))
            self.assertEqual(len(data), 18 + 256 * 256 * 4)
            self.assertEqual(min(data[21::4]), 0)
            self.assertEqual(max(data[21::4]), 255)
        ui = (ROOT / "UI" / "DuelBoundaryUI.lua").read_text()
        core = (ROOT / "Core" / "DuelBoundary.lua").read_text()
        self.assertIn("local gaugeCount=24", ui)
        self.assertIn("g:SetShown(dynamic and i<=filled)", ui)
        self.assertIn("B.DistanceText(s,S.Get", ui)
        self.assertIn("B.Visible(S.Get", ui)
        self.assertNotIn("UnitPosition", ui)
        self.assertIn("math.abs(v)<=40", core)
        self.assertIn("sample.seconds<=2.5", core)
        self.assertIn("not sample.distance then previousTime,previousDistance,velocity=nil,nil,nil", core)
        options = (ROOT / "UI" / "Options.lua").read_text()
        settings = (ROOT / "Core" / "Settings.lua").read_text()
        for key in ("boundaryDistanceUnit","boundaryDistanceMode","boundaryVisibility","boundaryPreviewScenario","boundaryPredictive","boundaryReturnGuidance","boundaryReturnFlash","boundaryDynamicRing","boundaryPalette","boundarySafeColor","boundaryNearColor","boundaryOutsideColor","boundaryOpacity","boundaryResponsiveness","boundaryGlow","boundaryRingThickness"):
            fixed = {"boundaryPreviewScenario","boundaryPredictive","boundaryReturnGuidance","boundaryReturnFlash","boundaryDynamicRing","boundaryResponsiveness","boundaryGlow"}
            if key in fixed:
                self.assertNotIn('"'+key+'"', options)
                self.assertIn(key, settings.split("local fixedPreferences = {",1)[1].split("}",1)[0])
            else:
                self.assertIn(key, options)
            self.assertIn(key, settings)
