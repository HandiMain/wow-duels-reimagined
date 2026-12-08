"""Literal spectator artwork extraction, not a screenshot or data overlay."""
from pathlib import Path
import hashlib
import struct
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
ART = ADDON / "Media" / "Skin" / "SpectatorConceptParts.png"

class SpectatorArtworkTests(unittest.TestCase):
    def test_exact_full_rgba_atlas(self):
        data = ART.read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack(">IIBB", data[16:26]), (1024, 256, 8, 6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),
                         "163ac7b58f58b7a5639839e0a420bde5b9205884eff2f79009f6823e9b72ec21")
        self.assertGreater(len(data), 100000)

    def test_scoped_art_uses_native_regions_and_no_generic_plate(self):
        source = (ADDON / "UI" / "SpectatorBroadcast.lua").read_text(encoding="utf-8")
        for key in ("scoreboard={2,834,2,163}", "housing={840,998,2,94}",
                    "portrait={840,922,100,182}", "SpectatorConceptParts.png",
                    'UV(plate,"housing",side==2)', 'ring:SetAllPoints(row.Circle.TrimOverlay)',
                    'Anchor(saved,score.Team1Name', 'Anchor(saved,row.Name',
                    'HideOriginal(saved,row.Bars.Overlay)'):
            self.assertIn(key, source)
        self.assertNotIn("Style.Plate(", source)
        self.assertNotIn("SetSeriesScore", source)
        self.assertNotIn("GetUnitData", source)

if __name__ == "__main__":
    unittest.main()
