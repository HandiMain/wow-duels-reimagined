"""Regression contracts for denser pages and centered approved branding.
Source/layout checks are not a substitute for actual in-game verification.
"""
from pathlib import Path
import unittest

BASE = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

def src(path):
    return (BASE / path).read_text(encoding="utf-8")

class CompactPageDensityTests(unittest.TestCase):
    def test_wider_wordmark_extracted_from_approved_artwork(self):
        w = src("UI/Window.lua")
        for marker in (
            "local brandDrag = CreateFrame",
            "local visualWidth = math.min(330, available)",
            'brandArea:SetPoint("LEFT", header, "LEFT", 14, 0)',
            'Drag(brandDrag)',
            'DuelBrand.png',
            'local BRAND_SPLIT = 80',
            'local swordBrand=BrandTexture(3)',
            'local exactBrand=BrandTexture(3)',
            'brandArea:SetPoint("RIGHT", searchBox, "LEFT", -12, 0)',
            'exactBrand:SetTexCoord(BRAND_SPLIT/512, 384/512, 25/128, 93/128)',
        ):
            self.assertIn(marker, w)
        landing = src("UI/BlizzardSettings.lua")
        self.assertIn("LandingArenaWordmark.png", landing)
        self.assertIn('SourceImage("LandingArenaCrest.png"', landing)
        self.assertIn('SourceImage("LandingArenaRule.png"', landing)
        self.assertIn('SourceImage("LandingArena.png"', landing)
        self.assertNotIn("Style.Skin(surface, LANDING_BG", landing)
        self.assertNotIn("DuelsLandingEmblem.png", landing)

    def test_footer_shortcuts_and_content_tabs_are_compact(self):
        n = src("UI/Navigation.lua")
        for marker in (
            "button:SetSize(112, 34)",
            'Style.MenuButton(button, section.key, section.label, menuOpts)',
            "sub:SetSize(174, 35)",
            "item.label:SetTextColor(unpack(active and C.tabText or C.text))",
            'Window.nav:SetScript("OnSizeChanged", FitSubTabs)',
        ):
            self.assertIn(marker, n)
        self.assertIn("primaryKeys = { hall = true, leaderboard = true, matchhistory = true, achievements = true, tournaments = true, wargames = true, review = true }", n)
        self.assertIn("SetPatchUnread = function(unread)", n)

    def test_appearance_fits_compact_window_viewport(self):
        o = src("UI/Options.lua")
        self.assertIn('Window.content, "TOPLEFT", 18, -76', o)
        self.assertIn('Window.content, "BOTTOMRIGHT", -26, 17', o)
        self.assertIn("local appearance=Page(150)", o)
        self.assertIn("E(matchFontRow)", o)
        self.assertNotIn("themeChoice", o)
        self.assertIn('settingsScroll:SetPoint("TOPLEFT",hero,"BOTTOMLEFT",0,-12)', o)
        self.assertIn("appearance:SetHeight(math.max(ph+3,owner:GetHeight()))", o)
        # Execute the current geometry owner rather than assert old fixed-card coordinates.
        import shutil, subprocess
        lua = shutil.which("lua5.1") or shutil.which("lua")
        self.assertIsNotNone(lua, "Lua required for layout regression")
        start = o.index("local function CategoryGeometry")
        end = o.index("    function appearance:Relayout", start)
        code = o[start:end] + """
for _,width in ipairs({340,480,740,950,1320,1600}) do
    for _,height in ipairs({200,350,490,620,800}) do
        for _,scale in ipairs({.8,1,1.3,1.5}) do
            for _,count in ipairs({3,4}) do
                local cw,rail,bh,hero,ph=CategoryGeometry(width,height,scale,count)
                assert(cw>0 and rail>10 and bh>=57 and hero>=106)
                assert(rail<=246 and rail<=cw*.34+.001)
                local content=math.max(1,cw-rail-16)
                assert(content>0 and rail+16+content<=cw+.001)
                assert(count*(bh+5)+18<=ph)
                assert(ph-hero-12>=138)
                assert(ph<=math.max(ph+3,height))
            end
        end
    end
end
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)

    def test_pill_switch_uses_existing_rounded_assets_and_preserves_behavior(self):
        w = src("UI/Widgets.lua")
        self.assertIn("local TOGGLE_W, TOGGLE_H, TOGGLE_KNOB, TOGGLE_PAD = 52, 23, 21, 2", w)
        self.assertIn('row.track:SetTexture(texPath .. "ToggleTrack.tga")', w)
        self.assertIn('row.thumb:SetTexture(texPath .. "ToggleThumb.tga")', w)
        self.assertIn("local travel = TOGGLE_W - TOGGLE_KNOB - TOGGLE_PAD * 2", w)
        self.assertIn("TOGGLE_PAD + travel * p", w)
        self.assertIn("Motion.Value(self.slideKey, self.progress or 0, dest,", w)
        self.assertIn("if self.available and self.onToggle then\n            local value=not self.checked\n            self.onToggle(value)", w)
        self.assertIn("self.resetButton:SetEnabled(self.modified and self.available)", w)
        self.assertIn("function methods:RefreshColors()", w)
        self.assertTrue((BASE / "Media/Textures/ToggleTrack.tga").is_file())
        self.assertTrue((BASE / "Media/Textures/ToggleThumb.tga").is_file())

    def test_interface_cards_do_not_overlap_and_search_scrolls(self):
        o = src("UI/Options.lua")
        for marker in (
            'local settingsScroll=CreateFrame("ScrollFrame",nil,settingsCard)',
            "settingsScroll:SetScrollChild(settingsBody)",
            "BindEntry(entry,block.card,settingsScroll,function()RevealGroup(g)end)",
            "g.body:SetShown(on)",
            "E(fontScale)", "E(iconMode)", "A(resetAccess,function()",
            'ns.Search.Register("setting:" .. key',
            "sf:SetVerticalScroll(",
            "widget.optionsY=offset+y",
            "y=y+widget:GetHeight()+(inspector and 9 or 3)",
            "settingsBody:SetHeight(math.max(1,total))",
            "settingsScroll:SetVerticalScroll(math.max(0,math.min(limit,settingsScroll:GetVerticalScroll())))",
        ):
            self.assertIn(marker, o)
        self.assertEqual(o.count('local settingsScroll=CreateFrame("ScrollFrame",nil,settingsCard)'),1)
        widgets = src("UI/Widgets.lua")
        for height in (54,66,64):
            self.assertIn(f"row:SetHeight({height})", widgets)
        for compact in ("compact and (self.optionsDense and 30 or 28) or 54", "compact and 32 or 66",
                        "compact and 32 or 64"):
            self.assertIn(compact, widgets)

    def test_community_cards_are_denser_but_data_still_dynamic(self):
        c = src("UI/Community.lua")
        for marker in (
            'local statsPanel = CreateFrame("Frame", nil, stage)',
            "local creditsPanel = InfoPanel(true)",
            "local helpPanel = InfoPanel(false)",
            "canvas:SetHeight(height)", "listing:SetHeight(245)",
            "local listingTop = heroHeight + 17",
            "math.max(245, 116 + #entries * 30)",
            'Action("bug", "REPORT A BUG", -133)',
            'Action("idea", "SUGGEST AN IDEA", 133)',
            "ns.CommunityCredits or {}",
            "function Community.Show(key)",
        ):
            self.assertIn(marker, c)
        self.assertLessEqual(233 + 203, 460)
        self.assertIn('local compact = width < CARD_BREAKPOINT', c)
        self.assertIn('local cardWidth = math.min(510, math.max(1, width - 24))', c)
        self.assertIn('stage:SetPoint("TOP", canvas, "TOP", 0, 0)', c)

    def test_patch_notes_reflow_keeps_version_data_and_link_targets(self):
        p = src("UI/PatchNotes.lua")
        for marker in (
            'rail:SetPoint("TOPLEFT", root, "TOPLEFT", 20, -88)',
            'versionScroll:SetPoint("TOPLEFT", rail, "TOPLEFT", 11, -51)',
            'scroll:SetPoint("TOPLEFT", rail, "TOPRIGHT", 16, 0)',
            "banner:SetHeight(141)",
            "row:SetHeight(72)",
            "-258 - (index - 1) * 80",
            "local y = rowsY + count * rowStep + (dense and 5 or 12)",
            "canvas:SetHeight(y + (dense and 27 or 40))",
            'local dense = scroll:GetHeight() < 590',
            'local rowHeight = dense and 61 or 72',
            'local bannerHeight = compact and 153 or (dense and 120 or 141)',
            'banner:SetHeight(bannerHeight)',
            'local summaryH = compact and (dense and 81 or 84) or (dense and 54 or 64)',
            'local titleY = summaryY + summaryH + (dense and 11 or 14)',
            "Settings.MarkPatchNotesSeen(item.data.id)",
            "Search.entries[entry.target]",
        ):
            self.assertIn(marker, p)
        self.assertGreaterEqual(258 - (154 + 64), 24)
        self.assertLess(72, 80)
        self.assertIn('local compact = width < 620', p)
        self.assertIn('local versionBar = Widgets.ScrollBar(versionScroll,', p)

    def test_visual_changes_do_not_create_gameplay_or_polling_owner(self):
        for p in ("UI/Options.lua", "UI/Navigation.lua",
                  "UI/Community.lua", "UI/PatchNotes.lua"):
            self.assertNotIn('SetScript("OnUpdate"', src(p))
            self.assertNotIn("_G.DuelsReimaginedDB", src(p))
        self.assertIn('pcall(eui.RegisterSkin, "DuelsReimagined"',
                      src("UI/Theme.lua"))
        self.assertIn("function Window.ResetWindow()", src("UI/Window.lua"))

if __name__ == "__main__":
    unittest.main()
