"""Literal spectator artwork extraction, not a screenshot or data overlay."""
from pathlib import Path
import hashlib
import struct
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
ART = ADDON / "Media" / "Skin" / "SpectatorMetalwork.png"

class SpectatorArtworkTests(unittest.TestCase):
    def test_exact_full_rgba_atlas(self):
        data = ART.read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack(">IIBB", data[16:26]), (1024, 256, 8, 6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),
                         "163ac7b58f58b7a5639839e0a420bde5b9205884eff2f79009f6823e9b72ec21")
        self.assertGreater(len(data), 100000)

    def test_player_material_atlas(self):
        data = (ADDON / "Media" / "Skin" / "SpectatorHeroCards.png").read_bytes()
        self.assertEqual(struct.unpack(">IIBB", data[16:26]), (512, 256, 8, 6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),
                         "a3e5278e8fa656c1b156cff480125f8e0be224f639ac0f62651e4001a091b6dd")

    def test_cinematic_intro_material(self):
        data = (ADDON / "Media" / "Skin" / "SpectatorIntroMetalwork.png").read_bytes()
        self.assertEqual(struct.unpack(">IIBB", data[16:26]), (2048, 1024, 8, 6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),
                         "82af20c4c5594f00d7c613a8cca8de6072f0c68b90eafbdd915c06aec904d017")
        source = (ADDON / "UI" / "SpectatorIntro.lua").read_text(encoding="utf-8")
        self.assertIn("SpectatorIntroMetalwork.png", source)
        self.assertIn('pcall(CreateFrame,"PlayerModel",nil,row)', source)
        self.assertIn('ShouldUnitIdentityBeSecret', source)
        self.assertIn('function I.RestoreRows(owner)', source)
        scene = (ADDON / "Media" / "Skin" / "SpectatorIntroScene.png").read_bytes()
        self.assertEqual(struct.unpack(">IIBB", scene[16:26]), (2048, 1024, 8, 6))
        self.assertEqual(hashlib.sha256(scene).hexdigest(),
                         "7073630b04394b8274fb5c4b6354620b408a26eaa1c24121c7ed9515e50ba7b1")
        for key in ('banner1={8,8,606,161}', 'banner2={640,8,608,161}',
                    'plate1={8,190,136,118}', 'pedestal1={8,330,124,30}',
                    'vs={330,190,188,213}', 'ring={550,190,210,204}',
                    'Part(p,"banner"..side)', 'Part(bezel,"plate"..side,"BACKGROUND")',
                    'Part(bezel,"pedestal"..side,"ARTWORK")', 'Part(canvas,"vs")',
                    'scene:SetTexture(SCENE)', 'canvas:SetSize(1648,928)'):
            self.assertIn(key, source)
        self.assertNotIn('showdownArchivePlaque', source)
        self.assertNotIn('DuelHUDPremiumParts.png', source)
        self.assertNotIn('TournamentBrowseArt.png', source)
        self.assertIn('shade:SetAllPoints(root)', source)
        self.assertIn('shade:SetColorTexture(.008,.010,.016,.60)', source)
        self.assertIn('if not ns.Client.IsRetail() then return end', source)
        self.assertIn('ns.Motion.Value(root,0,1,1.05', source)
        self.assertIn('ns.Motion.Loop(ambientKey,4,Ambient,"Spectator Intro",I.Hide)==false', source)
        self.assertIn('ns.Motion.Stop(ambientKey)', source)
        self.assertIn('ns.Motion.Stop(pulseKey)', source)
        self.assertNotIn("TimerTracker:Set", source)
        self.assertNotIn("Style.Plate(", source)
        self.assertNotIn("Alliance", source)
        self.assertNotIn("Horde", source)

    def test_scoped_art_uses_native_regions_and_no_generic_plate(self):
        source = (ADDON / "UI" / "SpectatorBroadcast.lua").read_text(encoding="utf-8")
        for key in ("scoreboard={2,834,2,163}", "housing={2,379,2,122}",
                    "SpectatorMetalwork.png", "SpectatorHeroCards.png",
                    "cooldown={2,42,130,169}",
                    'UV(plate,"housing",not left)', 'Anchor(saved,row.Circle',
                    'Anchor(saved,health', 'Anchor(saved,power', 'ScaledAnchor(saved,defensive',
                    'Anchor(saved,score.Team1Name', 'Anchor(saved,row.Name',
                    'HideOriginal(saved,row.Bars.Overlay)'):
            self.assertIn(key, source)
        self.assertNotIn("Style.Plate(", source)
        self.assertNotIn("SetSeriesScore", source)
        self.assertNotIn("GetUnitData", source)

if __name__ == "__main__":
    unittest.main()
