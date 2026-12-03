"""Unified Options geometry and cross-system contracts; live screenshots remain required."""
from pathlib import Path
import re
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")
class ResponsiveSettingsTests(unittest.TestCase):
    def test_accordion_and_independent_studio_scroll(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertEqual(len(re.findall(r"=Page\(",o)),1)
        self.assertIn('local editor=CreateFrame("ScrollFrame",nil,f)',p)
        self.assertIn('local editorBody=CreateFrame("Frame",nil,editor)',p)
        self.assertIn("expanded=(force or expanded~=g) and g or nil",o)
        self.assertIn("Motion.Value(accordionKey,0,1,.20",o)
        self.assertIn('Settings.Get("reduceMotion")',o)
        self.assertIn("SetGroupHeight(g,on and ExpandedHeight(g) or g.headerHeight,on)",o)
        self.assertIn("g.viewport:SetShown(visible)",o)
        self.assertIn("if content.Relayout then content:Relayout(content:GetWidth()) end",o)
    def test_responsive_geometry_and_scroll_clamp(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertIn("local usable=math.max(1,width-2*padding)",o)
        self.assertIn("if owner:GetVerticalScroll()>limit then owner:SetVerticalScroll(limit) end",o)
        self.assertIn("label:GetStringHeight()",o)
        self.assertIn("local two=width>=math.ceil(510*math.max(1,scale))",o)
        self.assertIn("ClampEditor()",p)
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code=o.split("local function StudioWidth",1)[1].split("local function LayoutPreview",1)[0]
        code="local function StudioWidth"+code
        code+="""
assert(StudioWidth(739)==nil)
for _,width in ipairs({740,950,1320,1600}) do
    local right=StudioWidth(width)
    assert(right>=400 and width-right>=340)
    assert(right<width)
end
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)
    def test_shared_rows_remain_inline_inside_cards(self):
        w=read("UI/Widgets.lua")
        self.assertEqual(w.count("function row:LayoutForWidth(width, compact, fullWidth)"),3)
        for kind in ("ToggleRow","ChoiceRow","SliderRow"):
            self.assertIn("function Widgets."+kind+"(",w)
        self.assertIn("self.description:SetShown(not compact)",w)
        self.assertIn("if self.compact then",w)
        self.assertIn("self.description:GetText() or detail",w)
        self.assertNotIn('SetScript("OnUpdate"',w[:w.index("function Widgets.ScrollBar(")])
    def test_rows_have_one_layout_owner_and_audio_is_grouped(self):
        o=read("UI/Options.lua")
        group=o.split("local groups={",1)[1].split("local soundActions={}",1)[0]
        for name in ("fontChoice","fontScale","fontOutline","autoPeekRow","reduceMotionRow","tooltipsRow","gameMenuRow","compartmentToggle","iconMode","minimapSize","minimapTransparency","widgetSize","widgetTransparency","resetAccess","hudEnabledRow","hudLockRow","hudScale","hudOpacity","resetHUD","hudStatsRow","resetSession","instanceRow","editTournamentHUD","preparationRow","countdownRow","countdownChoice","countdownFont","showdownCountdownRow","resultVisual","resultVignette","notifyRow","matchFontRow","availability","notifySoundRow","countdownSounds","soundPack","audioChannel","fightSounds","fightPack","fightChannel","victoryAudio.enabled","victoryAudio.pack","victoryAudio.channel","defeatAudio.enabled","defeatAudio.pack","defeatAudio.channel","boundaryRows[5]","boundarySoundChoice"):
            self.assertEqual(len(re.findall(r"\b(?:E|A)\("+re.escape(name)+r"[,)]",group)),1,name)
        self.assertIn("widget:SetParent(parent)",o)
        self.assertIn("if not editorEntries[widget] then",o)
        self.assertIn("E(minimapSize,HasMinimap)",group)
        self.assertIn("E(widgetSize,HasWidget)",group)
    def test_navigation_search_and_legacy_workspace(self):
        n,o=read("UI/Navigation.lua"),read("UI/Options.lua")
        pages=n.split('{ key = "options", label = "Options", icon',1)[1].split("} },",1)[0]
        self.assertEqual(pages.count("{ key ="),1)
        self.assertIn('interface="Window Behavior",widget="Duel Widget",combatvisuals="Combat Visuals"',n)
        self.assertIn("ns.Options.JumpSection(oldOptionsSection)",n)
        self.assertIn('ns.Navigation.SelectKey("options", "options")',o)
        self.assertIn("widget.optionsY=offset+y",o)
        self.assertIn("widget.optionsVisible()==true",o)
        self.assertIn("sf:SetVerticalScroll(",o)
        self.assertIn("function Options.JumpSection(name)",o)
        self.assertIn("function Options.GetPageScroll(",o)
    def test_fixed_colors_and_optional_integration(self):
        o,t=read("UI/Options.lua"),read("UI/Theme.lua")
        self.assertIn("Duel Hall colors are fixed",o)
        self.assertNotIn("themeChoice",o)
        self.assertNotIn("matchColorsRow",o)
        self.assertNotIn("GetAccentColor",t)
        self.assertIn("pcall(eui.RegisterSkin",t)
    def test_main_header_and_landing_art_unchanged(self):
        w,l=read("UI/Window.lua"),read("UI/BlizzardSettings.lua")
        self.assertIn("DuelBrand.png",w)
        self.assertNotIn("BrandLayer(",w)
        self.assertIn("LandingArenaWordmark.png",l)
        self.assertIn('SourceImage("LandingArenaCrest.png"',l)
        self.assertIn('SourceImage("LandingArenaRule.png"',l)
        self.assertIn('SourceImage("LandingArena.png"',l)
        self.assertNotIn("Style.Skin(surface, LANDING_BG",l)
        self.assertNotIn("local underline = CreateFrame(",w)
        self.assertNotIn("DuelsReimagined-HeaderLogoFlat.png",l)
        self.assertNotIn("Style.TintedImage(logo, brandAtlas",l)

    def test_hall_has_idle_skin_and_click_feedback(self):
        nav = read("UI/Navigation.lua")
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)', nav)
        self.assertIn("Style.MenuButton(button, section.key, section.label, menuOpts)", nav)
        self.assertIn('button:SetScript("OnClick", function()\n        if ns.InterfaceAudio and (currentSection~=index or currentPage~=1) and PageAvailable(sections[index],sections[index].pages[1]) then ns.InterfaceAudio.Play("page") end\n        Select(index,1)\n    end)', nav)
        self.assertIn("ns.Widgets.PressFeedback(button, hover, {", read("UI/Style.lua"))
        self.assertIn("local primaryKeys = { hall = true, leaderboard = true, matchhistory = true, achievements = true, tournaments = true, wargames = true, review = true }", nav)

    def test_all_nav_icons_use_fixed_artwork_not_theme_recolored_shapes(self):
        nav = read("UI/Navigation.lua")
        chrome = read("UI/Chrome.lua")
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)', nav)
        self.assertNotIn('Style.Fill(icon, C.goldDim', nav)
        self.assertIn("DuelsNavigationAtlas.png", chrome)
        self.assertIn("tex:SetTexCoord(unpack(uv))", chrome)
        self.assertIn("tex:SetVertexColor(1, 1, 1, 1)", chrome)
        self.assertIn('patchPulse:SetLooping("BOUNCE")', nav)
        self.assertIn('label:SetText("Patch Notes")', nav)
        self.assertIn("if item.icon.SetVertexColor then", nav)

    def test_all_wow_vertical_alignment_literal_values_valid(self):
        for file in ROOT.rglob("*.lua"):
            text = file.read_text(encoding="utf-8")
            for mode in re.findall(r':SetJustifyV\s*\(\s*"([^"]+)"', text):
                self.assertIn(mode, ("TOP", "MIDDLE", "BOTTOM"), str(file))

    def test_no_gameplay_or_storage_changes_in_layout_files(self):
        for file in ("UI/Window.lua", "UI/Options.lua",
                     "UI/Navigation.lua", "UI/BlizzardSettings.lua"):
            text = read(file)
            self.assertNotIn("_G.DuelsReimaginedDB =", text)
            if file == "UI/Window.lua":
                # Only the approved drag proximity guide can update, and
                # its OnUpdate handler is removed on stop/hide.
                self.assertIn('self:SetScript("OnUpdate", function() DrawGuides() end)', text)
                self.assertIn('self:SetScript("OnUpdate", nil)', text)
                self.assertNotIn('frame:SetScript("OnUpdate"', text)
            else:
                self.assertNotIn('SetScript("OnUpdate"', text)

    def test_widget_shortcut_uses_unified_section(self):
        o,n,h=read("UI/Options.lua"),read("UI/Navigation.lua"),read("UI/DuelHUD.lua")
        self.assertIn('AddToggle(hudCard,"widget","duelHUDEnabled"',o)
        self.assertIn('AddToggle(hudNotificationsCard,"widget","notificationEnabled"',o)
        self.assertIn('ns.Navigation.SelectKey("options","widget")',h)
        self.assertIn('widget="Duel Widget"',n)

    def test_expanded_body_scroll_budget_and_search_owner(self):
        o=read("UI/Options.lua")
        self.assertIn('g.viewport=CreateFrame("ScrollFrame",nil,card)',o)
        self.assertIn('g.viewport:SetScrollChild(g.body)',o)
        self.assertIn('BindEntry(entry,g.body,g.viewport,function()RevealGroup(g)end)',o)
        self.assertIn('g.body:SetHeight(math.max(1,g.contentHeight))',o)
        self.assertIn('g.viewport:SetHeight(math.max(1,height-g.headerHeight-3))',o)
        self.assertIn('local limit=math.max(0,g.body:GetHeight()-sf:GetHeight())',o)
        self.assertNotIn('e.widget.optionsY=y+g.headerHeight',o)
        self.assertIn('widget.optionsY=offset+y',o)
        self.assertIn('g.bar:Refresh()',o)
        self.assertIn('RevealGroup(g)',o)
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code="local function AccordionBudget"+o.split("local function AccordionBudget",1)[1].split("local function ExpandedHeight",1)[0]
        code+="""
-- Four 60px headers plus their gaps, at the screenshot's approximate height.
assert(AccordionBudget(540,276)==264)
assert(276+AccordionBudget(540,276)==540)
-- At a larger font scale, the headers consume more space.
assert(AccordionBudget(540,348)==192)
-- Tiny windows use a bounded outer-scroll fallback, never a zero-height editor.
assert(AccordionBudget(300,276)==100)
-- A fractional UI size may not produce a fractional overflow.
assert(AccordionBudget(540.8,276)==264)
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)
