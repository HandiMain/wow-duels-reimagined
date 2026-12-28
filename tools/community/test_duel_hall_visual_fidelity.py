"""Screenshot-driven visual contract checks for the Duel Hall WoW UI.

These are structural tests. They cannot prove the pixels rendered inside WoW.
The reference is the user's approved 1536x1024 artwork and 1119x700
in-game comparison from the 2026-11-21 review.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
def lua(name):
    return (ROOT / name).read_text(encoding="utf-8")

class VisualFidelityTests(unittest.TestCase):
    def test_header_is_still_compact_with_full_native_controls(self):
        w, h = lua("UI/Window.lua"), lua("UI/Header.lua")
        for token in ('header:SetHeight(72)', 'rail:SetWidth(226)',
                      'footer:SetHeight(48)', 'DuelBrand.png',
                      'Drag(brandDrag)', 'local brandArea = CreateFrame',
                      'Style.Text(content, "Welcome to the Hall", 27, C.pale)'):
            self.assertIn(token, w)
        for token in ('name == "Close" and 24 or 29', 'Style.Plate(b, name == "Close" and "hall" or "dark", { corner=7 })',
                      'function Header.Fold(value)', 'function Header.CloseSearch(',
                      'function Header.SetManualPeek(on)'):
            self.assertIn(token, h)

    def test_primary_hall_is_a_standalone_crimson_plaque(self):
        n = lua("UI/Navigation.lua")
        self.assertIn('local HALL_BUTTON_WIDTH, HALL_BUTTON_HEIGHT = 214, 54', n)
        self.assertIn('button:SetSize(HALL_BUTTON_WIDTH, HALL_BUTTON_HEIGHT)', n)
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)', n)
        self.assertNotIn('DuelHallLaurel.tga', n)
        self.assertIn('Style.RecordsRail(Window.rail)', n)
        self.assertIn('Window.rail:SetScript("OnSizeChanged", FitTabs)', n)
        self.assertIn('button:SetSize(112, 34)', n)
        self.assertIn('sub:SetSize(174, 35)', n)
        self.assertIn('DuelTabIcons.tga', n)

    def test_all_display_roles_share_the_selected_interface_font(self):
        style, options = lua("UI/Style.lua"), lua("UI/Options.lua")
        self.assertIn('function Style.Text(parent, value, size, color, outline, role)', style)
        self.assertIn('role=role', style)
        self.assertIn('fontPath or', style)
        self.assertIn('ns.Fonts.GetInterfacePath()', style)
        self.assertNotIn('MORPHEUS.TTF', style.upper())
        self.assertIn('STANDARD_TEXT_FONT or "Fonts\\\\FRIZQT__.TTF"', style)
        self.assertIn('StudioPlates.png', options)
        self.assertNotIn('local heading = Style.Text(header, title', options)
        self.assertIn('function Style.Skin(parent, fill, opts)', style)
        self.assertNotIn("function Style.ForgedEdge", style)
        self.assertIn('Style.Plate(card,"studioCard",{corner=10})', options)
        self.assertIn('local band=CreateFrame("Button",nil,card)', options)

    def test_compact_options_reflow_and_explicit_font_matching(self):
        options, settings = lua("UI/Options.lua"), lua("Core/Settings.lua")
        self.assertIn('local function CategoryGeometry(width,height,scale,count)', options)
        self.assertIn('local two=width>=math.ceil(510*math.max(1,scale))', options)
        self.assertIn('if key == "matchFont" then return EllesmereReady() end', settings)
        self.assertIn('if type(stored) == "boolean" then return stored end', settings)
        self.assertIn('db.uiTheme = nil', settings)
        self.assertIn('db.matchColors = nil', settings)
        self.assertIn('local duelHall = {', lua("UI/Style.lua"))
        self.assertNotIn('themeChoice', options)

    def test_no_extra_gameplay_and_esc_menu_code_unchanged_in_scope(self):
        n = lua("UI/Navigation.lua")
        self.assertIn('local primaryKeys = { hall = true, profile = true, leaderboard = true, matchhistory = true, achievements = true, tournaments = true, wargames = true, review = true }', n)
        self.assertIn('ns.Search.Register("page:" .. section.key', n)
        self.assertIn('SetPatchUnread = function(unread)', n)
        self.assertNotIn('SetScript("OnUpdate"', n)
        self.assertIn('function Theme.IsAvailable()', lua("UI/Theme.lua"))
        self.assertTrue((ROOT / "UI" / "GameMenu.lua").is_file())

if __name__ == "__main__":
    unittest.main()
