"""Cross-system source contracts; complements the Lua runtime smoke test."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "DuelsReimagined"

def read(path):
    return (ADDON / path).read_text(encoding="utf-8")


class IntegrationContracts(unittest.TestCase):
    def test_tooltip_hooks_survive_resize_and_minimap_handlers(self):
        w = read("UI/Window.lua")
        a = read("UI/AccessIcons.lua")
        self.assertIn('grip:HookScript("OnHide"', w)
        self.assertNotIn('grip:SetScript("OnHide"', w)
        self.assertIn('local function ConnectClick(button, isWidget)', a)
        i = a.index('local function ConnectClick(button, isWidget)')
        j = a.index("miniButton = CreateFrame", i)
        body = a[i:j]
        self.assertLess(body.index('button:SetScript("OnEnter"'),
                        body.index('Tooltips.Bind(button, function()'))

    def test_every_search_result_is_accessible_and_disabled_actions_filtered(self):
        s = read("UI/Search.lua")
        h = read("UI/Header.lua")
        f = read("UI/Footer.lua")
        self.assertIn('for i=1,#matches do results[i]=matches[i].item end', s)
        self.assertIn('local ok,result=pcall(item.available)', s)
        self.assertIn('return ok and result==true', s)
        self.assertIn('if all and Available(item) then', s)
        self.assertIn('Search.entries[item.id] == item and Available(item)', s)
        self.assertIn('if item.activate()==false then', s)
        self.assertIn('dropdown:SetScript("OnMouseWheel"', h)
        self.assertIn('firstVisible + i - 1', h)
        self.assertIn('if picked >= firstVisible + PAGE_SIZE', h)
        self.assertIn('detail=F("Showing %d-%d of %d • scroll for more"', h)
        self.assertIn('moreInfo:SetText(string.format("%d–%d / %d",firstVisible,firstVisible+shown-1,count))', h)
        self.assertIn('function() return reset:IsEnabled() end', f)
        self.assertIn('function() return reload:IsEnabled() end', f)
        self.assertIn('Search.Register("header:close"', h)
        self.assertIn('Window.HighlightMenuScale()', f)
        self.assertIn('function Window.HighlightMenuScale()', read("UI/Window.lua"))

    def test_refresh_selection_does_not_close_search_or_page(self):
        navigation = read("UI/Navigation.lua")
        theme = read("UI/Theme.lua")
        self.assertIn('Select(currentSection, currentPage, true, true)', navigation)
        self.assertIn('if repaintOnly then return end', navigation)
        self.assertIn('if not repaintOnly and ns.Header and ns.Header.CloseSearch', navigation)
        self.assertIn('ns.Navigation.RefreshSelection()', theme)

    def test_already_moving_peek_and_combat_secret_gates(self):
        h = read("UI/Header.lua")
        self.assertIn('pcall(IsPlayerMoving)', h)
        self.assertIn('pcall(GetUnitSpeed, "player")', h)
        self.assertIn('not issecretvalue or not issecretvalue(speed)', h)
        self.assertIn('movement:RegisterEvent("PLAYER_STARTED_MOVING")', h)
        self.assertIn('movement:RegisterEvent("PLAYER_STOPPED_MOVING")', h)

    def test_new_settings_must_join_search(self):
        settings = read("Core/Settings.lua")
        options = read("UI/Options.lua")
        b = settings.split("local boolDefaults = {", 1)[1].split("}", 1)[0]
        toggle_keys = re.findall(r"^\s*(\w+)\s*=\s*(?:true|false)\s*,", b, re.M)
        self.assertIn("showInCompartment", toggle_keys)
        # Extract actual AddToggle argument lists, not a greedy match spanning
        # unrelated lines that could hide an unregistered new setting.
        registered = set(re.findall(
            r'\bAddToggle\(\s*[\w.]+\s*,\s*"(?:options|interface|widget|combatvisuals)"\s*,\s*"([^"]+)"',
            options, re.S))
        # Player-model preference is contextual; fixed behavior is not a toggle.
        self.assertIn('AddToggle(preparationCard,"widget","prepEnabled"', options)
        self.assertIn('ns.Settings.Set("profileShowModel",', read("UI/PlayerShowcase.lua"))
        self.assertIn('ns.Search.Register("footer:handbook"', read("UI/Footer.lua"))
        # Folded is persisted widget state, controlled by its own fold button.
        hud = read("UI/DuelHUD.lua")
        fold = hud.split("function H.Fold(value,restoring,automatic)",1)[1]
        self.assertIn('if not restoring and not automatic then', fold)
        self.assertIn('if want~=folded or Settings.Get("duelHUDFolded")~=want then Settings.Set("duelHUDFolded",want) end', fold)
        self.assertIn('Settings.Get("duelHUDFolded")', read("UI/DuelHUD.lua"))
        gameplay = {"practiceDuels", "profileShowModel", "duelHUDFolded"}
        # The old Showdown boolean now seeds only the style migration.
        # The actual visual toggle and audio toggles are context-specific.
        legacy = {"showdownCountdown"}
        self.assertIn('if key=="showdownCountdownStyle" and db.showdownCountdown~=false then value="showdown" end', settings)
        self.assertIn('duelCountdownVisual="CountdownVisual"', settings)
        self.assertIn('return context..suffix', settings)
        self.assertIn('scopedCountdown[context..suffix]={context=context,base=base}', settings)
        for context in ("showdown", "ranked"):
            self.assertIn('BuildCountdownEditor("' + context + '")', options)
        self.assertIn('local function Key(base)return Settings.CountdownKey(context,base)end', options)
        self.assertIn('local row=AddToggle(countdownCard,"combatvisuals",key,label,detail,-90,false)', options)
        self.assertIn('Toggle("visual","duelCountdownVisual",', options)
        self.assertIn('local toggle,key=Toggle("sound",prefix.."Sounds",enabledLabel,enabledHelp)', options)
        self.assertIn('Audio("duelCountdown","countdown",', options)
        self.assertIn('Audio("duelFight","fight",', options)
        self.assertTrue((set(toggle_keys) - gameplay - legacy).issubset(registered),
            "Missing Options/Search registration for toggles: " +
            str(sorted(set(toggle_keys) - gameplay - legacy - registered)))
        self.assertNotIn("practiceDuels", registered)
        self.assertIn('Settings.Set("practiceDuels",practice)',read("UI/DuelHUD.lua"))
        for key in ("iconMode", "widgetSize", "widgetTransparency",
                    "fontChoice", "fontScale", "fontOutline", "minimapButton",
                    "resetIconPositions", "duelHUDScale", "duelHUDOpacity", "resetDuelHUDPosition", "duelCountdownStyle", "duelCountdownFont"):
            self.assertIn('RegisterOption("' + key + '"', options)
        self.assertIn('RegisterOption(key, name, detail, pageKey, row, available)', options)
        self.assertIn('ns.Search.Register("page:" .. section.key', read("UI/Navigation.lua"))
        self.assertIn('ns.Search.Register("setting:menuScale"', read("UI/Footer.lua"))

    def test_integration_status_uses_existing_capabilities(self):
        o=read("UI/Options.lua")
        theme=read("UI/Theme.lua")
        controller=read("UI/Controller.lua")
        self.assertIn('Theme.IsLoaded()',o)
        self.assertIn('Theme.IsAvailable()',o)
        self.assertIn('ns.Controller.Provider()',o)
        self.assertIn('tone=="ready" and "|cff78d98a"',o)
        self.assertIn('ns.DuelResult.CameraCompatibility()',o)
        self.assertIn('audit.CaptureState()',o)
        self.assertIn('E(appearanceCard.integrationStatus.camera),E(appearanceCard.integrationStatus.cameraDetail)',o)
        self.assertIn('E(appearanceCard.integrationStatus.capture),E(appearanceCard.integrationStatus.captureDetail)',o)
        self.assertIn('return R.CameraCompatibility()~="clear"',read("UI/DuelResult.lua"))
        self.assertIn('provider=="CONSOLEPORT_PENDING"',o)
        self.assertIn('provider=="FOREVER_NATIVE"',o)
        self.assertIn('matchFontRow:SetAvailable(ready,unavailable)',o)
        self.assertIn('E(appearanceCard.integrationStatus.ellesmere),E(matchFontRow),E(availability)',o)
        self.assertIn('E(appearanceCard.integrationStatus.consoleport),E(appearanceCard.integrationStatus.consoleDetail)',o)
        self.assertIn('pcall(query,"EllesmereUI")',theme)
        self.assertIn('RegisterEllesmere()',theme)
        self.assertIn('ns.Options.RefreshIntegrations()',controller)
        self.assertNotIn('Settings.Set("consolePort',o)
        self.assertNotIn('LoadAddOn("ConsolePort',controller)

    def test_inspect_preference_and_integration_presence_are_separate(self):
        o=read("UI/Options.lua")
        self.assertIn('behaviorCard.inspectToggle=AddToggle(behaviorCard,"interface","inspectCompanionEnabled"',o)
        interface=o.split('{card=typographyCard,name="Interface",entries={',1)[1].split('{card=hudCard,entries={',1)[0]
        integrations=o.split('{card=appearanceCard,entries={',1)[1].split('if appearance.warGamesCard then',1)[0]
        self.assertEqual(interface.count("E(behaviorCard.inspectToggle)"),1)
        self.assertNotIn("inspectToggle",integrations)
        self.assertNotIn("integrationStatus.",interface)
        for key in ("ellesmere","consoleport","horizon","ellesmereInspect","chonkyInspect","narcissusInspect"):
            self.assertIn("E(appearanceCard.integrationStatus."+key+")",integrations)
            self.assertIn("status."+key+":SetText(ProviderStatus(",o)
        self.assertIn('state=="Loaded" and "ready" or state=="Unavailable" and "caution"',o)
        self.assertIn('status.camera:SetText(Status(',o)
        self.assertIn('status.capture:SetText(Status(',o)

    def test_compartment_is_independent_and_requires_reload(self):
        a = read("UI/AccessIcons.lua")
        s = read("Core/Settings.lua")
        o = read("UI/Options.lua")
        toc = read("DuelsReimagined.toc")
        self.assertIn('showInCompartment = true', s)
        self.assertIn('Settings.RegisterReloadRequired("showInCompartment")', a)
        self.assertIn('not Settings.Get("showInCompartment")', a)
        self.assertNotIn("AddonCompartmentFunc:", toc)
        self.assertIn('needsCompartment', o)
        self.assertIn('"showInCompartment", "Show in AddOn Compartment"', o)
        self.assertIn('Settings.NeedsReload()', read("UI/Footer.lua"))

    def test_font_preview_is_opt_in_and_not_theme_registered(self):
        widgets = read("UI/Widgets.lua")
        options = read("UI/Options.lua")
        self.assertIn('above, fontSamples, grouped)', widgets)
        self.assertIn('if not fontSamples then return Style.Text(owner,"",12,C.text) end', widgets)
        self.assertIn('local fs=owner:CreateFontString(nil,"OVERLAY")', widgets)
        self.assertIn('ns.Fonts.PaintSample(entry.label,opt.key,opt.label,16,math.max(1,popup:GetWidth()-inset-43))', widgets)
        self.assertIn('ns.Fonts.PaintSample(valueText,', widgets)
        self.assertIn('function() Settings.Reset("duelCountdownFont") end,false,true)', options)
        self.assertIn('function() Settings.Reset("fontChoice") end, false,true)', options)

    def test_workflow_runs_whenever_any_addon_file_changes(self):
        text = (ROOT / ".github" / "workflows" / "community-credits.yml").read_text()
        self.assertIn("- addon/DuelsReimagined/**", text)
        self.assertIn("python3 tools/community/preflight.py", text)
        preflight = (ROOT / "tools/community/preflight.py").read_text()
        self.assertIn('"tools/community/check_runtime.lua"', preflight)
        self.assertIn("commands.extend([lua, path] for path in CONTRACTS)", preflight)
        self.assertIn('[sys.executable, "-m", "unittest", "discover",', preflight)
        self.assertIn('"-s", "tools/community", "-p", "test_*.py", "-v"', preflight)


if __name__ == "__main__":
    unittest.main()
