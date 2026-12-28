"""Approved arena landing page: independent artwork, native controls and safe handoff."""
from pathlib import Path
import re
import struct
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "DuelsReimagined"


def read(path):
    return (ADDON / path).read_text(encoding="utf-8")


class BlizzardLandingTests(unittest.TestCase):
    def test_load_order_and_version(self):
        toc = read("DuelsReimagined.toc")
        self.assertEqual(toc.count(r"UI\BlizzardSettings.lua"), 1)
        self.assertLess(toc.index(r"UI\AccessIcons.lua"), toc.index(r"UI\BlizzardSettings.lua"))
        self.assertIn("## Interface: 120107, 16001", toc)

    def test_four_native_buttons_and_public_command_hints(self):
        s = read("UI/BlizzardSettings.lua")
        self.assertEqual(re.findall(r'PlatedButton\("([^"]+)"', s), ["Open Addon", "My Profile", "Diagnostics", "Share Addon"])
        self.assertIn('ns.CompetitiveUI.OpenMyProfile()', s)
        self.assertIn('ns.DiagnosticsUI.Open()', s)
        self.assertIn('ns.CommunitySharing.OpenAddon()', s)
        self.assertIn('COMMAND_GAP', s)
        self.assertIn('local x = (BASE_W - total) / 2', s)
        self.assertNotIn('Open Hall', s)
        self.assertIn('Style.Action(layout, caption, "landing-art")', s)
        self.assertIn('button:RegisterForClicks("LeftButtonUp")', read("UI/Style.lua"))
        self.assertIn('Label("|cffffd35e/duels|r', s)
        self.assertIn('Label("|cffffd35e/duels help|r', s)
        self.assertIn('Label("|cffffd35e/duels profile|r', s)
        self.assertIn('layout:CreateFontString', s)
        self.assertNotIn('│', s)
        self.assertNotIn('–', s)
        self.assertIn('line:SetColorTexture', s)
        self.assertIn('label.GetUnboundedStringWidth or label.GetStringWidth', s)
        self.assertNotIn('/duels coach', s)
        self.assertNotIn('DuelsReimaginedDB', s)

    def test_independent_artwork(self):
        s = read("UI/BlizzardSettings.lua")
        base = ADDON / "Media" / "Artwork" / "Landing"
        assets = {
            "LandingArena.png": (1266, 725),
            "LandingArenaCrest.png": (209, 147),
            "LandingArenaWordmark.png": (562, 53),
            "LandingArenaRule.png": (498, 33),
            "LandingArenaRuleWide.png": (650, 35),
            "LandingArenaPrimary.png": (308, 71),
            "LandingArenaSecondary.png": (304, 71),
            "LandingArenaGlow.png": (128, 128),
        }
        for name, dimensions in assets.items():
            with self.subTest(asset=name):
                data = (base / name).read_bytes()
                self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
                self.assertEqual(struct.unpack(">II", data[16:24]), dimensions)
                self.assertEqual(data[25], 6, "expect an RGBA PNG")
                self.assertIn(name, s)
        self.assertIn('plate:SetAllPoints(button)', s)
        self.assertIn('button.label:SetDrawLayer("OVERLAY", 3)', s)

    def test_responsive_single_animation_owner(self):
        s = read("UI/BlizzardSettings.lua")
        self.assertIn("BASE_W, BASE_H = 624, 357.5", s)
        self.assertIn("layout:SetScale(math.min(w/BASE_W, h/BASE_H))", s)
        self.assertIn('surface:SetScript("OnSizeChanged", Fit)', s)
        for event in ('UI_SCALE_CHANGED', 'DISPLAY_SIZE_CHANGED'):
            self.assertIn(f'panel:RegisterEvent("{event}")', s)
            self.assertIn(f'panel:UnregisterEvent("{event}")', s)
        self.assertIn('if panel:IsVisible() then Fit() end', s)
        self.assertIn('local refitQueued = false', s)
        self.assertEqual(s.count('Motion.Loop('), 1)
        self.assertIn('Motion.Stop(fireKey)', s)
        self.assertIn('reduceMotion', s)
        self.assertNotIn('SetScript("OnUpdate"', s)
        self.assertNotIn('Style.Skin(surface', s)
        self.assertNotIn('C_Timer.NewTicker', s)
        living = read("UI/LivingSurfaces.lua")
        self.assertIn("M.Watch(key,1/30,Tick,\"Living Surfaces\",D.Stop)", living)
        self.assertIn("ns.LivingSurfaces.Attach(layout,Paint", s)
        self.assertNotIn("GetCursorPosition", living)
        self.assertNotIn("L.Cursor", living)
        self.assertNotIn("Place(crest", s)
        self.assertIn('light:SetPoint("CENTER",anchor,"CENTER",0,0)', living)
        self.assertNotIn('SetScript("OnUpdate"', living)
        self.assertLess(read("DuelsReimagined.toc").index(r"UI\Motion.lua"), read("DuelsReimagined.toc").index(r"UI\LivingSurfaces.lua"))

    def test_mock_runtime(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("No Lua interpreter available")
        subprocess.run([lua, str(ROOT / "tools/community/check_blizzard_landing_runtime.lua"), str(ADDON)],
                       cwd=ROOT, check=True)

    def test_hover_shape_and_safe_handoff(self):
        s = read("UI/BlizzardSettings.lua")
        style = read("UI/Style.lua")
        for token in ('glow:SetTexture(media .. art)', 'glow:SetBlendMode("ADD")',
                      'button:HookScript("OnHide"', 'RegisterCanvasLayoutCategory',
                      'RegisterAddOnCategory', 'InterfaceOptions_AddCategory',
                      'HideUIPanel(settings)', 'InCombat()', 'Later(function()',
                      'Handoff(function()', 'ns.Window.Toggle()',
                      'event:RegisterEvent("PLAYER_LOGIN")', 'ns.Theme.Refresh()'):
            self.assertIn(token, s)
        self.assertIn('local landingArt = variant == "landing-art"', style)
        self.assertIn('if not landingArt and ns.Widgets and ns.Widgets.PressFeedback', style)
        self.assertNotIn('RegisterSkin(', s)
        self.assertNotIn('AcceptDuel(', s)
        self.assertNotIn('SendAddonMessage(', s)


if __name__ == "__main__":
    unittest.main()
