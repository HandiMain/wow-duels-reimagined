"""Unified Options geometry and cross-system contracts; live screenshots remain required."""
from pathlib import Path
import re
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")
class ResponsiveSettingsTests(unittest.TestCase):
    def test_one_scroll_owner_and_ten_sections(self):
        o=read("UI/Options.lua")
        self.assertEqual(len(re.findall(r"=Page\(",o)),1)
        self.assertEqual(re.findall(r'Section\(\w+,"([^"]+)"',o),["Appearance","Window Behavior","Addon Access","Duel Widget","Duel Preparation","Boundary Assistant","Combat Visuals","Notifications","Sounds","Integrations"])
        self.assertEqual(len(re.findall(r"=Card\(appearance,",o)),10)
        self.assertIn('card:SetPoint("TOPLEFT",self,"TOPLEFT",(column-1)*(cardWidth+COLUMN_GAP),-sectionY)',o)
        self.assertIn("card:SetWidth(cardWidth)",o)
        self.assertIn("bottoms[column]=sectionY+card:GetHeight()+SECTION_GAP",o)
        self.assertIn("widget:LayoutForWidth(usable,compact,true)",o)
        self.assertIn("if content.Relayout then content:Relayout(content:GetWidth()) end",o)
    def test_responsive_geometry_and_scroll_clamp(self):
        o=read("UI/Options.lua")
        self.assertIn("local full=math.max(1,width-18)",o)
        self.assertIn("local usable=math.max(1,cardWidth-2*padding)",o)
        self.assertIn("if owner:GetVerticalScroll()>limit then owner:SetVerticalScroll(limit) end",o)
        self.assertIn("local contentHeight=math.max(unpack(bottoms))",o)
        self.assertIn("label:GetStringHeight()",o)
        self.assertIn("widget.optionsY=sectionY+y",o)
        # Execute the real production geometry and shortest-column selector,
        # not a duplicate Python model of the implementation.
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code=o.split("    local COLUMN_GAP, SECTION_GAP",1)[1].split("    function appearance:Relayout",1)[0]
        code="local COLUMN_GAP, SECTION_GAP"+code
        code+= """
local cases={{750,1,1},{950,1,2},{1280,1,2},{1320,1,3},{1600,1,3},
             {950,1.5,1},{1320,1.5,2},{2100,1.5,3}}
for _,v in ipairs(cases) do
    local n,w=ColumnGeometry(v[1],v[2])
    assert(n==v[3],"wrong column count")
    assert(math.abs(n*w+(n-1)*COLUMN_GAP-(v[1]-18))<.001,"width overflow")
    if n>1 then assert(w>=420*v[2],"card too narrow") end
end
local heights={150,110,300,250,90,600,440,200,760,140}
for n=1,3 do
    local bottoms={}
    for i=1,n do bottoms[i]=0 end
    local total=0
    for _,h in ipairs(heights) do
        local c=ShortestColumn(bottoms)
        for i=1,n do assert(bottoms[c]<=bottoms[i],"not shortest") end
        local y=bottoms[c]
        bottoms[c]=y+h+SECTION_GAP
        total=total+h+SECTION_GAP
    end
    if n>1 then assert(math.max(unpack(bottoms))<total,"scroll not reduced") end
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
        group=o.split("local groups={",1)[1].split("if warConsentRow",1)[0]
        for name in ("fontChoice","fontScale","fontOutline","autoPeekRow","reduceMotionRow","tooltipsRow","gameMenuRow","compartmentToggle","iconMode","minimapSize","minimapTransparency","widgetSize","widgetTransparency","resetAccess","hudEnabledRow","hudLockRow","hudScale","hudOpacity","resetHUD","hudStatsRow","resetSession","instanceRow","editTournamentHUD","preparationRow","countdownRow","countdownChoice","countdownFont","countdownPreview","editLayout","showdownCountdownRow","resultVisual","resultVignette","victoryPreview","defeatPreview","rankedPreview","notifyRow","notifyPreview","promotionPreview","achievementPreview","warningPreview","matchFontRow","availability"):
            self.assertEqual(len(re.findall(r"\b(?:E|A)\("+name+r"[,)]",group)),1,name)
        sounds=group.split("{card=notificationsCard,entries=",1)[1].split("{card=appearanceCard",1)[0]
        for name in ("notifySoundRow","countdownSounds","soundPack","audioChannel","fightSounds","fightPack","fightChannel","victoryAudio.enabled","victoryAudio.pack","victoryAudio.channel","defeatAudio.enabled","defeatAudio.pack","defeatAudio.channel","boundaryRows[5]","boundarySoundChoice","boundarySoundPreview"):
            self.assertIn(name,sounds)
            self.assertEqual(group.count("("+name+"," )+group.count("("+name+")"),1,name)
        self.assertIn("widget:SetParent(group.card)",o)
        self.assertIn("E(minimapSize,HasMinimap)",group)
        self.assertIn("E(widgetSize,HasWidget)",group)
    def test_navigation_search_and_legacy_workspace(self):
        n,o=read("UI/Navigation.lua"),read("UI/Options.lua")
        pages=n.split('{ key = "options", label = "Options", icon',1)[1].split("} },",1)[0]
        self.assertEqual(pages.count("{ key ="),1)
        self.assertIn('interface="Window Behavior",widget="Duel Widget",combatvisuals="Combat Visuals"',n)
        self.assertIn("ns.Options.JumpSection(oldOptionsSection)",n)
        self.assertIn('ns.Navigation.SelectKey("options", "options")',o)
        self.assertIn("widget.optionsY=sectionY+y",o)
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
