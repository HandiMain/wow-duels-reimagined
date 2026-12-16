"""Unified Options geometry and cross-system contracts; live screenshots remain required."""
from pathlib import Path
import re
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")
class ResponsiveSettingsTests(unittest.TestCase):
    def test_category_selector_and_independent_studio_scroll(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertEqual(len(re.findall(r"=Page\(",o)),1)
        self.assertIn('local editor=CreateFrame("ScrollFrame",nil,f)',p)
        self.assertIn('local settingsScroll=CreateFrame("ScrollFrame",nil,settingsCard)',o)
        self.assertIn("local selected=groups[1]",o)
        self.assertIn("Motion.Value(categoryMotion,.55,1,.14",o)
        self.assertIn('Settings.Get("reduceMotion")',o)
        self.assertIn("g.body:SetShown(on)",o)
        self.assertIn("if content.Relayout then content:Relayout(content:GetWidth()) end",o)
        self.assertNotIn("AccordionBudget",o)
    def test_responsive_geometry_and_scroll_clamp(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertIn("local usable=math.max(1,width-2*padding)",o)
        self.assertIn("if owner:GetVerticalScroll()>limit then owner:SetVerticalScroll(limit)end",o)
        self.assertIn("label:GetStringHeight()",o)
        self.assertIn("local two=width>=math.ceil(510*math.max(1,scale))",o)
        self.assertIn("ClampEditor()",p)
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        # Exercise the actual page layout switch with detached frame stubs.
        code=o.split("local function LayoutPreview()",1)[1].split("local function OpenPreview",1)[0]
        code="""
local function Frame()
    local f={shown=false,points={}}
    function f:GetWidth()return 1000 end
    function f:GetHeight()return 650 end
    function f:SetShown(on)self.shown=on end
    function f:Show()self.shown=true end
    function f:Hide()self.shown=false end
    function f:ClearAllPoints()self.points={} end
    function f:SetPoint(...)self.points[#self.points+1]={...} end
    function f.Layout()end
    return f
end
local Window={content=Frame()}
local appearance={scrollOwner=Frame()}
local previewPanel=Frame()
local activePage
local function LayoutPreview()
"""+code+"""
activePage="options";LayoutPreview()
assert(appearance.scrollOwner.shown and not previewPanel.shown)
activePage="studio";LayoutPreview()
assert(not appearance.scrollOwner.shown and previewPanel.shown)
assert(#previewPanel.points==2 and previewPanel.points[1][4]==18 and previewPanel.points[2][4]==-18)
activePage=nil;LayoutPreview()
assert(not appearance.scrollOwner.shown and not previewPanel.shown)
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)
    def test_shared_rows_remain_inline_inside_cards(self):
        w=read("UI/Widgets.lua")
        self.assertEqual(w.count("function row:LayoutForWidth(width, compact, fullWidth)"),3)
        for kind in ("ToggleRow","ChoiceRow","SliderRow"):
            self.assertIn("function Widgets."+kind+"(",w)
        self.assertIn("self.description:SetShown(not compact)",w)
        self.assertIn("if not self.available or self.compact then",w)
        self.assertIn("if self.compact or not self.available then",w)
        self.assertIn("self.description:GetText() or RowText(row,detail)",w)
        self.assertNotIn('SetScript("OnUpdate"',w[:w.index("function Widgets.ScrollBar(")])
    def test_rows_have_one_layout_owner_and_audio_is_grouped(self):
        o=read("UI/Options.lua")
        group=o.split("local groups={",1)[1].split("local soundActions={}",1)[0]
        # Main Options and Studio share row factories, not ownership.
        options=group.split("local countdownVisual=",1)[0]
        studio=group.split("local countdownVisual=",1)[1]
        for name in ("fontChoice","fontScale","fontOutline","behaviorCard.autoPeekRow","behaviorCard.reduceMotionRow","tooltipsRow","gameMenuRow","compartmentToggle","iconMode","minimapSize","minimapTransparency","widgetSize","widgetTransparency","resetAccess","hudCard.hudEnabledRow","hudCard.hudLockRow","hudScale","hudOpacity","resetHUD","hudCard.hudStatsRow","resetSession","hudCard.instanceRow","preparationCard.preparationRow","matchFontRow","availability"):
            token=r"\b(?:E|A)\("+re.escape(name)+r"[,)]"
            self.assertEqual(len(re.findall(token,options)),1,name)
            self.assertNotRegex(studio,token,name)
        for name in ("countdownRow","countdownChoice","countdownFont","resultVisual","resultVignette","notifyRow","notifySoundRow","countdownSounds","soundPack","audioChannel","fightSounds","fightPack","fightChannel","victoryAudio.enabled","victoryAudio.pack","victoryAudio.channel","defeatAudio.enabled","defeatAudio.pack","defeatAudio.channel","boundaryRows[5]","boundarySoundChoice"):
            token=r"\bE\("+re.escape(name)+r"[,)]"
            self.assertEqual(len(re.findall(token,studio)),1,name)
            self.assertNotRegex(options,token,name)
        self.assertIn('BuildCountdownEditor("showdown")',studio)
        self.assertIn('BuildCountdownEditor("ranked")',studio)
        self.assertIn("Settings.CountdownKey(context,base)",studio)
        self.assertNotIn("editTournamentHUD",o)
        self.assertIn("widget:SetParent(parent)",o)
        self.assertIn("if not editorEntries[widget] then",o)
        self.assertIn("E(minimapSize,HasMinimap)",group)
        self.assertIn("E(widgetSize,HasWidget)",group)
    def test_navigation_search_and_legacy_workspace(self):
        n,o=read("UI/Navigation.lua"),read("UI/Options.lua")
        pages=n.split('{ key = "options", label = "Options", icon',1)[1].split("} },",1)[0]
        self.assertEqual(pages.count("{ key ="),1)
        self.assertIn('interface="Window Behavior",widget="Duel Widget"',n)
        self.assertIn('sectionKey,pageKey="studio","studio"',n)
        self.assertIn('sectionKey,pageKey,offset="studio","studio",0',n)
        self.assertIn('if page.studio then return ns.Options end',n)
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
        self.assertIn('button:SetScript("OnClick", function()\n        if ns.InterfaceAudio and PageAvailable(sections[index],sections[index].pages[1]) then\n            ns.InterfaceAudio.UserClick((currentSection~=index or currentPage~=1) and "page" or "click")\n        end\n        Select(index,1)\n    end)', nav)
        self.assertIn("ns.Widgets.PressFeedback(button, hover, {", read("UI/Style.lua"))
        self.assertIn("local primaryKeys = { hall = true, profile = true, leaderboard = true, matchhistory = true, achievements = true, tournaments = true, wargames = true, review = true }", nav)

    def test_all_nav_icons_use_fixed_artwork_not_theme_recolored_shapes(self):
        nav = read("UI/Navigation.lua")
        chrome = read("UI/Chrome.lua")
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)', nav)
        self.assertNotIn('Style.Fill(icon, C.goldDim', nav)
        self.assertIn("DuelsNavigationAtlas.png", chrome)
        self.assertIn("tex:SetTexCoord(unpack(uv))", chrome)
        self.assertIn("tex:SetVertexColor(1, 1, 1, 1)", chrome)
        self.assertIn('patchPulse:SetLooping("BOUNCE")', nav)
        self.assertIn('label:SetText(section.label)', nav)
        self.assertIn('section.label=L(section.sourceLabel)', nav)
        self.assertIn('key = "patchnotes", label = "Patch Notes"', nav)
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

    def test_fixed_category_geometry_and_search_owner(self):
        o=read("UI/Options.lua")
        self.assertEqual(o.count('local settingsScroll=CreateFrame("ScrollFrame",nil,settingsCard)'),1)
        self.assertIn('settingsScroll:SetScrollChild(settingsBody)',o)
        self.assertIn('g.body=CreateFrame("Frame",nil,settingsBody)',o)
        self.assertIn('block.entries[#block.entries+1]=entry',o)
        self.assertIn('settingsBody:SetHeight(math.max(1,total))',o)
        self.assertIn('local limit=math.max(0,settingsBody:GetHeight()-settingsScroll:GetHeight())',o)
        self.assertIn('widget.optionsY=offset+y',o)
        self.assertIn('settingsBar:Refresh()',o)
        self.assertIn('page.settingsOwner or page.scrollOwner',o)
        self.assertIn('g.button:SetPoint("TOPLEFT",rail,"TOPLEFT",5,-(5+(i-1)*(bh+5)))',o)
        self.assertIn('settingsCard:SetPoint("TOPLEFT",appearance,"TOPLEFT",railWidth+16,0)',o)
        self.assertIn('BindEntry(entry,block.card,settingsScroll,function()RevealGroup(g)end)',o)
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code="local function CategoryGeometry"+o.split("local function CategoryGeometry",1)[1].split("function appearance:Relayout",1)[0]
        code+="""
for _,width in ipairs({290,370,430,700,950,1320}) do
    for _,height in ipairs({440,540,650}) do
        for _,scale in ipairs({.8,1,1.3}) do
            for _,count in ipairs({3,4}) do
                local cw,rail,bh,hero,ph=CategoryGeometry(width,height,scale,count)
                assert(rail>0 and rail<=cw*.34 and rail<=246)
                assert(cw-rail-16>0 and rail-10>0)
                assert(bh>=57 and hero>=106)
                assert(ph>=hero+150 and ph>=count*(bh+5)+18 and ph>=height-4)
                -- Every category button fits on the rail, and scroll room
                -- extends rather than clipping the final row.
                assert(5+(count-1)*(bh+5)+bh<=ph-10)
            end
        end
    end
end
local _,rail,bh,hero,ph=CategoryGeometry(260,180,1.3,4)
assert(rail>0 and bh>=57 and ph>=hero+150 and ph+3>180)
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)

    def test_war_games_category_is_retail_only(self):
        o=read("UI/Options.lua")
        self.assertIn('if ns.Client.IsRetail() then appearance.warGamesCard=Card(',o)
        self.assertIn('if appearance.warGamesCard then',o)
        self.assertIn('table.insert(groups,{card=card,name="War Games",entries=entries})',o)
        self.assertIn('CategoryGeometry(width,owner:GetHeight(),scale,#groups)',o)
        self.assertIn('RegisterOption("spectatorCardScale"',o)
        self.assertIn('local enabled=Settings.Get("spectatorBroadcastEnabled")',o)
        self.assertIn('row:SetAvailable(enabled)',o)
        self.assertIn('RegisterOption("spectatorCardSpacing"',o)
        self.assertIn('RegisterOption("spectatorScoreScale"',o)
        self.assertIn('local entries={Sub(card,"War Games"),E(card.enabledRow),E(card.introRow),E(card.scaleRow),E(card.spacingRow),E(card.scoreRow)}',o)
        self.assertIn('ns.SpectatorPreview.ShowOptions()',o)
        self.assertIn('if g.name~="War Games" and ns.SpectatorPreview then ns.SpectatorPreview.StopOptions() end',o)
        self.assertIn('if ns.SpectatorPreview then ns.SpectatorPreview.StopOptions() end',o)

    def test_studio_accent_visible_only_runtime(self):
        n=read("UI/Navigation.lua")
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        self.assertIsNotNone(lua)
        code="""
local function Frame()
    local f={visible=false,hooks={}}
    function f:IsVisible()return self.visible end
    function f:HookScript(k,v)self.hooks[k]=v end
    return f
end
local Window={frame=Frame(),rail=Frame()}
local button=Frame()
local reduced=false
local ns={Settings={Get=function()return reduced end}}
local active={}
local Motion={Loop=function(key,_,fn)active[key]=fn;fn(key,0)end,Stop=function(key)active[key]=nil end}
local function Region(width)
    local r={alpha=0,width=width}
    function r:SetAlpha(a)assert(a>=0 and a<=1);self.alpha=a end
    function r:GetWidth()return self.width end
    function r:ClearAllPoints()self.point=nil end
    function r:SetPoint(...)self.point={...}end
    return r
end
local visual={accent=Region(200),studioBorder=Region(200),studioSweep=Region(48),surface=Region(214)}
local function Cleared()
    assert(not next(active) and visual.accent.alpha==0 and visual.studioBorder.alpha==0 and visual.studioSweep.alpha==0)
end
"""+ "local function StudioAccent"+n.split("local function StudioAccent",1)[1].split("for index, section in ipairs(sections) do",1)[0]+"""
local refresh=StudioAccent(button,visual)
Cleared()
Window.frame.visible=true;button.visible=true;Window.rail.visible=true;Window.frame.hooks.OnShow()
local key,fn=next(active);assert(key)
local rest=visual.studioBorder.alpha
fn(key,.5)
assert(visual.studioBorder.alpha>rest and visual.accent.alpha>0 and visual.studioSweep.alpha>0)
local point=visual.studioSweep.point
assert(point[4]>=0 and point[4]+visual.studioSweep.width<=visual.surface.width)
Window.rail.visible=false;button.visible=false;Window.rail.hooks.OnHide();Cleared()
refresh();Cleared()
Window.rail.visible=true;button.visible=true;Window.rail.hooks.OnShow();assert(next(active))
reduced=true;refresh();Cleared()
reduced=false;refresh();assert(next(active))
key,fn=next(active);reduced=true;fn(key,.35);Cleared()
reduced=false;refresh();assert(next(active))
button.visible=false;button.hooks.OnHide();Cleared()
button.visible=true;button.hooks.OnShow();assert(next(active))
Window.frame.visible=false;Window.frame.hooks.OnHide();Cleared()
"""
        result = subprocess.run([lua,"-"],input=code,text=True,capture_output=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
