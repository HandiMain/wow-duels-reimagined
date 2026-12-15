"""Approved Duel Hall screen: geometry, ownership and standalone compatibility.

All tests are static/model-only. WoW in-game visual tests remain mandatory.
"""
from pathlib import Path
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

def read(name):
    return (ADDON / name).read_text(encoding="utf-8")

class ApprovedDuelHallLayoutTests(unittest.TestCase):
    def test_default_window_has_separate_nonoverlapping_regions(self):
        # Default matches the player's approved wider 1400x770 window.
        # The smaller minimum remains available via the resize corner. Reflow at smaller effective screen resolutions
        # still requires visual inspection.
        width, height = 1400, 770
        inset, header, footer, rail = 6, 72, 50, 226
        self.assertLess(rail, width - 2 * inset)
        self.assertGreater(height - 2 * inset - header - footer, 450)
        content = width - 2 * inset - rail
        self.assertGreaterEqual(content, 780)
        # Footer utilities + compact secondary links + Close fit at default.
        utility_left = width - inset - 187 - 360
        close_left = width - inset - 64 - 112
        self.assertGreater(utility_left, 500)
        self.assertGreaterEqual(close_left - (utility_left + 360), 8)
        self.assertGreaterEqual(content - 44, 700)

    def test_footer_handbook_and_edit_use_existing_bronze_owner(self):
        footer, style, chrome = (read(name) for name in
            ("UI/Footer.lua", "UI/Style.lua", "UI/Chrome.lua"))
        self.assertIn('Style.MenuButton(button,glyph,label,{compactBelow=82})', footer)
        self.assertIn('UtilityAction("Handbook","book","Duelist\'s Handbook","Open the tutorial.")', footer)
        self.assertIn('UtilityAction("Edit Mode","move","Edit Mode",', footer)
        self.assertIn('handbook:SetScript("OnClick",OpenHandbook)', footer)
        self.assertIn('edit:SetScript("OnClick",OpenEdit)', footer)
        self.assertIn('ns.Handbook.Open()', footer)
        self.assertIn('ns.EditMode.Open()', footer)
        self.assertIn('Window.utility:HookScript("OnSizeChanged",FitFooter)', footer)
        self.assertIn('footer:GetWidth()-187-Window.utility:GetWidth()-8', footer)
        self.assertIn('local footerEmblems={book={0,0,64,64},move={64,0,64,64},patchnotes={128,0,64,64}}', style)
        self.assertIn('if compact then label:Hide() else label:Show() end', style)
        self.assertIn('MenuUV(light,spec[1],spec[2],spec[3],spec[4],aw,ah)', style)
        nav = read("UI/Navigation.lua")
        self.assertIn('jewel:SetTexCoord(.75,1,0,1)', nav)
        self.assertNotIn('Style.Fill(patchDot, C.gold, "OVERLAY")', nav)
        self.assertIn('patchPulse:SetLooping("BOUNCE")', nav)
        atlas = (ADDON / "Media/Icons/FooterMedallions.tga").read_bytes()
        self.assertEqual(atlas[2], 2)
        self.assertEqual(int.from_bytes(atlas[12:14], "little"), 256)
        self.assertEqual(int.from_bytes(atlas[14:16], "little"), 64)
        self.assertEqual(atlas[16:18], bytes((32, 0x28)))
        self.assertEqual(len(atlas), 18 + 256*64*4)
        for x in (0, 64, 128, 192):
            def alpha(px, py):
                return atlas[18 + (py*256+px)*4+3]
            self.assertEqual(alpha(x, 0), 0)
            self.assertEqual(alpha(x+63, 63), 0)
            self.assertEqual(alpha(x+32, 32), 255)
        # Model the existing footer geometry at minimum, intermediate and
        # default sizes. All four left actions stay outside the right group.
        for width in (1050, 1100, 1240, 1380, 1400, 1600):
            ratio = max(0, min(1, (width - 1050) / 190))
            utility = 409 + 89 * ratio
            for version_width in (80, 110, 150):
                available = width - 12 - 187 - utility - 8 - (126 + version_width)
                compact = available < 458
                reset, reload = (47, 51) if compact else (132, 110)
                action = min(108, max(28, (available-reset-reload-18)/2))
                if available < 172:
                    reset = reload = max(28, min(47, (available-74)/2))
                    action = min(108, max(28, (available-reset-reload-18)/2))
                self.assertLessEqual(2*action+reset+reload+18, available)
                self.assertGreaterEqual(action, 28)
        self.assertIn('self:IsEnabled()', footer)
        self.assertIn('Settings.NeedsReload()', footer)

    def test_page_tabs_have_separate_window_and_one_responsive_owner(self):
        w, n = read("UI/Window.lua"), read("UI/Navigation.lua")
        self.assertIn('nav:SetPoint("TOPLEFT", content, "TOPLEFT", 22, -83)', w)
        self.assertIn('Window.nav = nav', w)
        self.assertIn('local showTabs=visibleCount > 1 and section.key ~= "patchnotes" and not page.competitive and not page.combatReview', n)
        self.assertIn("if PageAvailable(section,candidate) then visibleCount=visibleCount+1 end",n)
        self.assertIn("if showTabs then EnsureSubTabs(sectionIndex) end",n)
        self.assertIn("subBuilders[index]=function()",n)
        self.assertIn("subButtons[index]=pages;subBuilders[index]=nil",n)
        self.assertIn('Window.nav:SetScript("OnSizeChanged", FitSubTabs)', n)
        self.assertIn('Window.rail:SetScript("OnSizeChanged", FitTabs)', n)
        self.assertIn('sub:SetScript("OnClick", function()\n            if ns.InterfaceAudio and PageAvailable(sections[index],sections[index].pages[pageIndex]) then\n                ns.InterfaceAudio.UserClick("click")\n            end\n            Select(index,pageIndex)\n        end)', n)
        self.assertIn('button:SetScript("OnClick", function()\n        if ns.InterfaceAudio and PageAvailable(sections[index],sections[index].pages[1]) then\n            ns.InterfaceAudio.UserClick((currentSection~=index or currentPage~=1) and "page" or "click")\n        end\n        Select(index,1)\n    end)', n)
        self.assertNotIn('button:SetSize(90, 90)', n)

    def test_appearance_full_width_interface_dense_fallback(self):
        o = read("UI/Options.lua")
        for text in ('local function CategoryGeometry(width,height,scale,count)',
                     'local two=#selected.blocks>1 and bodyWidth>=math.ceil(660*math.max(1,scale))',
                     'local laneWidth=two and (bodyWidth-12)/2 or bodyWidth',
                     'scroll:SetPoint("TOPLEFT", Window.content, "TOPLEFT", 18, -76)',
                     'widget:LayoutForWidth(rowWidth,true,true)',
                     'settingsScroll:SetVerticalScroll(math.max(0,math.min(limit,settingsScroll:GetVerticalScroll())))'):
            self.assertIn(text, o)
        self.assertNotIn('local themeChoice =', o)
        self.assertIn('E(matchFontRow)', o)
        self.assertIn('function appearance:Relayout(width)', o)
        self.assertIn('appearance.settingsOwner,appearance.settingsBar=settingsScroll,settingsBar', o)
        self.assertNotIn('function interface:Relayout(width)', o)

    def test_fixed_duel_hall_colors_and_optional_font_matching(self):
        style, theme, settings = (read(name) for name in
            ('UI/Style.lua', 'UI/Theme.lua', 'Core/Settings.lua'))
        self.assertEqual(style.count('local duelHall = {'), 1)
        self.assertNotIn('function Style.ThemeChoices()', style)
        self.assertNotIn('function Style.IsTheme(', style)
        for obsolete in ('ivory = {', 'slate = {', 'verdant = {',
                         'ember = {', 'moonstone = {'):
            self.assertNotIn(obsolete, style)
        self.assertIn('db.uiTheme = nil', settings)
        self.assertIn('db.matchColors = nil', settings)
        self.assertNotIn('if key == "uiTheme"', settings)
        self.assertNotIn('matchColors', theme)
        self.assertIn('function Theme.IsAvailable()', theme)
        self.assertIn('Style.ApplyTheme(font)', theme)

    def test_no_new_gameplay_data_or_menu_dependency(self):
        n = read("UI/Navigation.lua")
        gm = read("UI/GameMenu.lua")
        self.assertIn('local primaryKeys = { hall = true, leaderboard = true, matchhistory = true, achievements = true, tournaments = true, wargames = true, review = true }', n)
        self.assertIn('ns.Search.Register("page:" .. section.key', n)
        self.assertIn('local function ManualSlot(menu, upper, addons)', gm)
        self.assertIn('local function HasManualButtons(menu)', gm)
        self.assertNotIn('HorizonSuiteGameMenuButton', gm)
        self.assertNotIn('PolestarGameMenuButton', gm)
        self.assertNotIn('SetScript("OnUpdate"', n)

if __name__ == "__main__":
    unittest.main()
