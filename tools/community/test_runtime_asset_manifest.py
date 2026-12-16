"""Static asset ownership contract. Not a substitute for viewing the UI in WoW."""
from pathlib import Path
import re
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

REVIEW_MODULES = {
    "Core/CombatRecorder.lua", "Core/AbilityKnowledge.lua",
    "UI/CombatReviewUI.lua",
    "UI/CombatReviewPage.lua",
    "Core/CombatReviewAnalysis.lua", "UI/CombatReviewDashboard.lua", "Core/DualReview.lua",
}

def active_source(source):
    # These asset declarations and the Hall factory use ordinary line
    # comments. Do not count a commented-out asset or registry entry.
    return "\n".join(line.split("--", 1)[0] for line in source.splitlines())


def dynamic_images():
    """Resolve the installed shared panel's actual callers, not its inventory."""
    panel = active_source((ADDON / "UI/InfoPanel.lua").read_text(encoding="utf-8"))
    hall = active_source((ADDON / "UI/CompetitiveUI.lua").read_text(encoding="utf-8"))
    registry = re.search(r"local hallOnly=\{([^}]+)\}", panel)
    if not registry:
        raise AssertionError("Hall artwork routing changed; inspect its new owner")
    hall_keys = set(re.findall(r"(\w+)=true", registry.group(1)))
    # Bound this analysis to the Hall composition. Other pages have their own
    # unrelated Art helpers and must not accidentally count as panel callers.
    start = hall.index('local function Art(parent,key,layer,level) return S.InfoArt')
    end = hall.index('local function Tiers()', start)
    composition = hall[start:end]
    direct = set(re.findall(r'\bArt\([^,\n]+,\s*"(\w+)"\s*[,)]', panel + "\n" + composition))
    direct.update(re.findall(r'\.SetBodyArt\("(\w+)"\)', composition))
    direct.update(re.findall(r'\.InformationPanel\([^,\n]+,\s*"[^"]+",\s*"(\w+)"', composition))
    direct.update(re.findall(r'\bStatRow\([^,\n]+,\s*[^,\n]+,\s*"(\w+)"', composition))
    # StatRow's other callers supply icons through a literal label/icon table.
    table = re.search(r'for i,entry in ipairs\((\{\{[^\n]+\}\})\) do statRows\[i\]=StatRow', composition)
    if not table:
        raise AssertionError("Hall statistics artwork table changed")
    direct.update(re.findall(r'\{"[^"]+","(\w+)"\}', table.group(1)))
    # The panel builds corner and edge names from two finite loops.
    for prefix in ("Corner", "Edge"):
        loop = re.search(r'for _,key in ipairs\(\{([^}]+)\}\) do pieces\[key\]=Art\(rim,"'
                         + prefix + r'"\.\.key', panel)
        if not loop:
            raise AssertionError("Shared panel " + prefix + " builder changed")
        direct.update(prefix + key for key in re.findall(r'"(\w+)"', loop.group(1)))
    paths = {"Media/Skin/" + ("Hall/" if key in hall_keys else "InfoPanel/") + key + ".png"
             for key in direct}
    # Header's iconBase builds these names at runtime (existing contract).
    paths.update("Media/Artwork/Header/" + name for name in ("Close.png", "Eye.png", "FoldUp.png"))
    for name in paths:
        if not (ADDON / name).is_file():
            raise AssertionError("Missing dynamically referenced artwork: " + name)
    return paths


class RuntimeAssetManifestTests(unittest.TestCase):
    def test_native_binding_declarations_are_unassigned_and_autoloaded(self):
        import xml.etree.ElementTree as ET
        root=ET.parse(ADDON / "Bindings.xml").getroot()
        self.assertEqual(root.tag,"Bindings")
        self.assertEqual(len(root),13)  # Combat Review postponed for initial release
        names=set()
        for binding in root:
            self.assertEqual(binding.tag,"Binding")
            expected={"name","category"}
            if binding.attrib["name"]=="DR_WHEEL":
                expected.add("runOnUp")
                self.assertEqual(binding.attrib["runOnUp"],"true")
            self.assertEqual(set(binding.attrib),expected)
            self.assertEqual(binding.attrib["category"],"BINDING_HEADER_DUELSREIMAGINED")
            name=binding.attrib["name"]
            self.assertRegex(name,r"^DR_[A-Z]+$")
            self.assertNotIn(name,names)
            names.add(name)
            expected_call='DuelsReimagined_InvokeBinding("' + name[3:] + ('", keystate)' if name=="DR_WHEEL" else '")')
            self.assertEqual(binding.text.strip(),expected_call)
        self.assertIn("DR_WHEEL",names)
        self.assertNotIn("DR_REVIEW",names)
        self.assertNotIn("Bindings.xml",(ADDON / "DuelsReimagined.toc").read_text())
        commands=(ADDON / "Core/Commands.lua").read_text()
        for forbidden in ("SetBinding(", "SaveBindings(", "SetOverrideBinding", "EnableKeyboard("):
            self.assertNotIn(forbidden,commands)

    def test_action_wheel_contract(self):
        import shutil, subprocess, struct
        toc = (ADDON / "DuelsReimagined.toc").read_text()
        self.assertLess(toc.index("UI\\Controller.lua"),toc.index("UI\\ActionWheel.lua"))
        self.assertLess(toc.index("Core\\Commands.lua"),toc.index("UI\\ActionWheel.lua"))
        wheel = (ADDON / "UI/ActionWheel.lua").read_text()
        for forbidden in ("SetBinding(", "SaveBindings(", "SetOverrideBinding", "EnableKeyboard(", "SendChatMessage(", "C_Timer.NewTicker", "SecureActionButtonTemplate"):
            self.assertNotIn(forbidden,wheel)
        for name, dimensions in (("DuelistWheel.png",(512,512)),("DuelistWheelSelection.png",(1024,512)),("DuelistWheelProfile.png",(64,64))):
            art = (ADDON / "Media/Skin" / name).read_bytes()
            self.assertEqual(art[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack_from(">II",art,16),dimensions)
            self.assertIn(b"tRNS",art)
        lua=shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        subprocess.run([lua,"tools/community/check_action_wheel_runtime.lua"],cwd=ADDON.parents[1],check=True,text=True,capture_output=True)
        subprocess.run([lua,"tools/community/check_action_wheel_dispatch.lua"],cwd=ADDON.parents[1],check=True,text=True,capture_output=True)

    def test_distribution_source_excludes_development_artifacts(self):
        # The installable source is addon/DuelsReimagined, not the repository.
        # Keep fixture, tool and concept files outside that directory.
        for item in ADDON.rglob("*"):
            rel = item.relative_to(ADDON)
            with self.subTest(path=rel.as_posix()):
                self.assertFalse(item.is_symlink(), "Unexpected package symlink")
                self.assertFalse(any(part.startswith(".") or part.lower() in
                                     {"tests", "test", "fixtures", "tools", "__pycache__"}
                                     for part in rel.parts))
                if not item.is_file():
                    continue
                self.assertNotRegex(item.stem.lower(), r"selftests?|^test_|^check_|fixture")
                if rel.as_posix() in {"DuelsReimagined.toc", "Bindings.xml", "LICENSE", "LICENSE.txt",
                                      "NOTICE", "NOTICE.txt"}:
                    continue
                if rel.parts[0] in {"Core", "UI", "Community"}:
                    self.assertEqual(item.suffix.lower(), ".lua")
                elif rel.parts[0] == "Locales":
                    self.assertEqual(len(rel.parts), 2)
                    self.assertRegex(item.name, r"^(?:ltLT|deDE|frFR|ruRU|esES|esMX|itIT|ptBR|koKR|zhCN|zhTW)\.lua$")
                elif rel.parts[0] == "Media":
                    self.assertIn(item.suffix.lower(), {".png", ".blp", ".tga", ".mp3",
                                                        ".ogg", ".wav", ".ttf", ".otf"})
                else:
                    self.fail("Unexpected file in installable source: " + rel.as_posix())

    def test_every_packaged_image_has_a_runtime_reference(self):
        toc = (ADDON / "DuelsReimagined.toc").read_text(encoding="utf-8")
        lua = "\n".join(path.read_text(encoding="utf-8")
                        for path in ADDON.rglob("*.lua"))
        sources = toc + "\n" + lua
        media = ADDON / "Media"
        dynamic = dynamic_images()
        images = [p for p in media.rglob("*")
                  if p.is_file() and p.suffix.lower() in (".png", ".tga", ".blp", ".jpg", ".jpeg")]
        self.assertGreater(len(images), 0)
        for image in images:
            with self.subTest(asset=str(image.relative_to(ADDON))):
                self.assertTrue(image.name in sources or image.relative_to(ADDON).as_posix() in dynamic,
                                "Unreferenced addon image: " + str(image))

    def test_no_old_artwork_or_reused_addon_path_names(self):
        for item in ADDON.rglob("*"):
            relative = str(item.relative_to(ADDON)).lower()
            self.assertNotIn("polestar", relative)
            self.assertNotIn("artworkconcept", relative)
            self.assertNotIn("concept", relative)
        sources = "\\n".join(path.read_text(encoding="utf-8")
                            for path in ADDON.rglob("*.lua"))
        for obsolete in ("CommunityFactionMarks.png", "CommunityAllianceLion.png",
                         "CommunitySymbols.png", "CommunityHeaders.png",
                         "Media\\\\Polestar\\\\", "Style.ArtworkImage",
                         "Style.Rule(", "Style.ForgedEdge(", "movingBar"):
            self.assertNotIn(obsolete, sources)

    def test_no_dead_asset_aliases_or_comment_only_references(self):
        import re
        lua_sources = {p: p.read_text(encoding="utf-8")
                       for p in ADDON.rglob("*.lua")}
        media = ADDON / "Media"
        dynamic = dynamic_images()
        for image in media.rglob("*"):
            if not image.is_file() or image.suffix.lower() not in (
                    ".png", ".tga", ".jpg", ".jpeg", ".blp"):
                continue
            # Literal media names must be present in active Lua, not solely
            # in obsolete comments or a single unused local declaration.
            active = [active_source(src) for src in lua_sources.values()
                      if image.name in active_source(src)]
            if image.relative_to(ADDON).as_posix() in dynamic:
                continue  # resolved against the actual dynamic owner above
            self.assertTrue(active, "Unreferenced runtime media: " + image.name)
            for src in active:
                for match in re.finditer(
                    r"\blocal\s+(\w+)\s*=\s*[^\n]*" +
                    re.escape(image.name), src):
                    symbol = match.group(1)
                    uses = re.findall(r"\b" + re.escape(symbol) + r"\b", src)
                    self.assertGreater(len(uses), 1,
                        "Unused media alias: " + symbol + " for " + image.name)

    def test_no_runtime_reference_addon_branding(self):
        # Names required to call EllesmereUI APIs are functional integration
        # contracts; study references must not become Duels product labels.
        for path in ADDON.rglob("*.lua"):
            # Attribution in standalone source comments is not product branding.
            body = "\n".join(line for line in path.read_text(encoding="utf-8").splitlines()
                             if not line.lstrip().startswith("--"))
            # Support evidence must retain actual addon folder identifiers for
            # loaded-state and compatibility checks. Exempt only the exact
            # functional registries, not arbitrary labels elsewhere in the files.
            relative = path.relative_to(ADDON).as_posix()
            if relative == "Core/Diagnostics.lua":
                body = body.replace('local integrationOrder={"EllesmereUI","ConsolePort","HorizonSuite"}',
                                    'local integrationOrder={"EllesmereUI","ConsolePort","Provider"}')
            elif relative == "Core/DeveloperEvidence.lua":
                body = body.replace('local integrationKeys=Set("DynamicCam Cinematic EllesmereUI HorizonSuite ConsolePort BugGrabber BugSack ElvUI WeakAuras Details Plater OmniCD OmniCC Bartender4 Dominos ShadowedUnitFrames PitBull4 MoveAnything EditModeExpanded BigWigs DBM-Core Leatrix_Plus Narcissus Polestar")',
                                    'local integrationKeys=Set("Diagnostic provider IDs")')
            elif relative == "UI/InspectCompanion.lua":
                # Approved native Inspect companion: provider detection only.
                body = body.replace('Loaded("Narcissus")', 'Loaded("Provider")')
            elif relative == "UI/Options.lua":
                # The explicit integration status label is not product branding.
                body = body.replace('"Narcissus — Talents"', '"Provider — Talents"')
            elif relative == "Core/AbilityKnowledge.lua":
                # Preserve exact provenance metadata used to date researched spell IDs.
                body = body.replace('"Polestar 0.4.5 ClassSpells.lua; Forever rank research"', '"Spell source"')
                body = body.replace('source:find("Polestar 0.4.5",1,true)', 'source:find("Spell source",1,true)')
            for obsolete in ("Polestar", "BurstFX", "Narcissus", "Horizon",
                             "First Concept", "CommunityConcept"):
                if obsolete == "Horizon":
                    # HorizontalScroll is a Blizzard API, not an addon brand.
                    # Explicitly approved H18 integration: only functional API
                    # identifiers in its adapter and status copy in Options.
                    checked = body
                    relative = path.relative_to(ADDON).as_posix()
                    if relative == "UI/PlayerDuelTooltip.lua":
                        checked = checked.replace("_G.HorizonSuite", "_G.Provider")
                        checked = checked.replace('"HorizonSuite"', '"Provider"')
                    elif relative == "UI/Options.lua":
                        for phrase in ("Horizon Suite", "Horizon tooltip styling", "Horizon Insight"):
                            checked = checked.replace(phrase, "Provider")
                    self.assertNotRegex(checked, r"\bHorizon(?:Suite|UI)?\b", str(path))
                else:
                    self.assertNotIn(obsolete, body, str(path))

    def test_language_flag_atlas(self):
        data = (ADDON / "Media/Skin/LanguageFlags.tga").read_bytes()
        self.assertEqual(data[2], 2)  # uncompressed true-color TGA
        self.assertEqual(int.from_bytes(data[12:14], "little"), 256)
        self.assertEqual(int.from_bytes(data[14:16], "little"), 256)
        self.assertEqual(data[16:18], bytes((32, 40)))  # BGRA, top-left
        self.assertEqual(len(data), 18 + 256 * 256 * 4)
        tiles = []
        for i in range(13):
            x, y = i % 4 * 64, i // 4 * 64
            tile = b"".join(data[18 + ((y + row) * 256 + x + 2) * 4:
                                 18 + ((y + row) * 256 + x + 62) * 4]
                            for row in range(12, 52))
            self.assertEqual(len(tile), 60 * 40 * 4)
            self.assertTrue(all(alpha == 255 for alpha in tile[3::4]))
            tiles.append(tile)
        self.assertEqual(len(set(tiles)), 13)  # custom auto is its own cell
        # Visual-only relief in cell 13: solid gold rim and transparent
        # center, with no additional selectable language.
        rim = b"".join(data[18 + ((204 + row) * 256 + 66) * 4:
                            18 + ((204 + row) * 256 + 126) * 4]
                       for row in range(40))
        self.assertEqual(rim[(20 * 60 + 30) * 4 + 3], 0)
        self.assertGreater(max(rim[3::4]), 200)
        source = (ADDON / "Core/Localization.lua").read_text(encoding="utf-8")
        self.assertIn('{"auto","Automatic",12}', source)
        widgets = (ADDON / "UI/Widgets.lua").read_text(encoding="utf-8")
        self.assertIn("LanguageFlags.tga", widgets)

    def test_language_picker_relief_atlas(self):
        data = (ADDON / "Media/Skin/LanguagePickerArt.tga").read_bytes()
        self.assertEqual(data[2], 2)
        self.assertEqual(data[12:18], bytes((128, 0, 128, 0, 32, 40)))
        self.assertEqual(len(data), 18 + 128 * 128 * 4)
        def alpha(x, y):
            return data[18 + (y * 128 + x) * 4 + 3]
        self.assertEqual(sum(v == 255 for v in data[21::4]), 7478)
        self.assertEqual(alpha(94, 21), 0)  # transparent bezel center
        self.assertEqual(alpha(38, 84), 255)  # globe plaque
        self.assertEqual(alpha(32, 32), 0)  # nine-slice center
        source = (ADDON / "UI/Widgets.lua").read_text(encoding="utf-8")
        self.assertIn('Style.Plate(p,"languageShell"', source)
        self.assertIn("Art(b.bezel,64,0,60,42)", source)

    def test_icon_and_toggle_files_exist(self):
        for name in (
            "Media/Icons/DuelsDRIcon.png",
            "Media/Icons/DuelsNavigationAtlas.png",
            "Media/Skin/NeutralMasks.tga",
            "Media/Artwork/Landing/LandingArenaWordmark.png",
            "Media/Textures/ToggleTrack.tga",
            "Media/Textures/ToggleThumb.tga",
            "Media/Textures/SliderThumb.tga",
        ):
            with self.subTest(name=name):
                self.assertTrue((ADDON / name).is_file())

    def test_toc_loads_every_lua_file_once(self):
        toc = (ADDON / "DuelsReimagined.toc").read_text(encoding="utf-8")
        listed = [line.strip().split(" [", 1)[0].replace("\\", "/")
                  for line in toc.splitlines()
                  if ".lua" in line and not line.lstrip().startswith("#")]
        actual = [str(path.relative_to(ADDON)).replace("\\", "/")
                  for path in ADDON.rglob("*.lua")]
        self.assertEqual(len(listed), len(set(listed)))
        self.assertEqual(set(listed), set(actual))
        self.assertTrue(REVIEW_MODULES.issubset(listed))
        for retired in ("Core/CombatCapabilities.lua", "Core/CombatRecorderSelfTest.lua",
                        "UI/CombatProbeUI.lua", "Core/DuelSelfTest.lua"):
            self.assertNotIn(retired, listed)
            self.assertFalse((ADDON / retired).exists())
            self.assertTrue((ADDON.parents[1] / "tools/community/fixtures" /
                             Path(retired).name).is_file())
        for projection in ("Core/CombatReviewAnalysis.lua", "UI/CombatReviewUI.lua"):
            source = (ADDON / projection).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
            self.assertNotIn("ns.Diagnostics.Register", source)
        fixture = ADDON.parents[1] / "tools/community/fixtures/CombatReviewSelfTests.lua"
        self.assertTrue(fixture.is_file())
        self.assertNotIn("CombatReviewSelfTests.lua", toc)
        for module in ("PersonalRecords", "Rivalries", "ClassMatchups", "HistoryRecap"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
            self.assertNotIn("RunNotificationSelfTest", source)
            self.assertNotIn("RunInsightsSelfTest", source)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/StatisticsSelfTests.lua").is_file())
        self.assertNotIn("StatisticsSelfTests.lua", toc)
        for module in ("Achievements", "Challenges"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
            self.assertNotIn("RunTournamentSelfTest", source)
            self.assertNotIn("RunExpansionSelfTest", source)
            self.assertNotIn("ns.Diagnostics.Register", source)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/ProgressionSelfTests.lua").is_file())
        self.assertNotIn("ProgressionSelfTests.lua", toc)
        for module in ("CompetitiveRules", "SeasonRules"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
            self.assertNotIn("RunBalanceSelfTest", source)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/CompetitivePolicySelfTests.lua").is_file())
        self.assertNotIn("CompetitivePolicySelfTests.lua", toc)
        for module in ("PeerAgreement", "ResultConfirmation", "CompetitiveIntegrity"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
            self.assertNotIn("RunReviewSelfTest", source)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/CompetitiveExchangeSelfTests.lua").is_file())
        self.assertNotIn("CompetitiveExchangeSelfTests.lua", toc)
        for module in ("RatingEngine", "MatchLedger", "PersonalHistory"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/CompetitiveRecordSelfTests.lua").is_file())
        self.assertNotIn("CompetitiveRecordSelfTests.lua", toc)
        storage = (ADDON / "Core/CompetitiveStorage.lua").read_text(encoding="utf-8")
        for method in ("RunPopulationSelfTest", "RunSessionSelfTest", "RunTournamentTestStorageSelfTest",
                       "RunSelfTest", "RunRecordSelfTest", "RunArchiveSelfTest",
                       "RunCompetitiveViewSelfTest", "RunFoundationSelfTest"):
            self.assertNotIn(method, storage)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/CompetitiveStorageSelfTests.lua").is_file())
        self.assertNotIn("CompetitiveStorageSelfTests.lua", toc)
        for module in ("LeaderboardSync", "SyncProtocol"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotRegex(source, r"function\s+\w+\.Run\w*SelfTest\(")
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/CompetitiveSyncSelfTests.lua").is_file())
        self.assertNotIn("CompetitiveSyncSelfTests.lua", toc)
        for module in ("CompetitiveScope", "OpponentDiscovery", "CompetitiveLifecycle"):
            source = (ADDON / ("Core/" + module + ".lua")).read_text(encoding="utf-8")
            self.assertNotIn("RunSelfTest", source)
        self.assertTrue((ADDON.parents[1] / "tools/community/fixtures/CompetitiveLifecycleSelfTests.lua").is_file())
        self.assertNotIn("CompetitiveLifecycleSelfTests.lua", toc)
        for before, after in (
            ("Core/Settings.lua", "Core/CombatRecorder.lua"),
            ("Core/Settings.lua", "UI/EffectColorUI.lua"),
            ("UI/EffectColorUI.lua", "UI/OptionsPreview.lua"),
            ("Core/CombatReviewMetrics.lua", "Core/CombatRecorder.lua"),
            ("Core/CombatReviewMetrics.lua", "UI/CombatMetricsUI.lua"),
            ("UI/CombatMetricsUI.lua", "UI/CombatReviewDashboard.lua"),
            ("Core/DuelDetection.lua", "Core/CombatRecorder.lua"),
            ("Core/AbilityKnowledge.lua", "UI/CombatReviewUI.lua"),
            ("Core/AbilityKnowledge.lua", "Core/CombatReviewAnalysis.lua"),
            ("Core/CombatRecorder.lua", "Core/DualReview.lua"),
            ("Core/Communication.lua", "Core/DualReview.lua"),
            ("Core/OpponentDiscovery.lua", "Core/DualReview.lua"),
            ("Core/DualReview.lua", "UI/CombatReviewDashboard.lua"),
            ("Core/CombatReviewAnalysis.lua", "UI/CombatReviewUI.lua"),
            ("UI/CombatReviewUI.lua", "UI/CombatReviewDashboard.lua"),
            ("Core/CombatReviewAnalysis.lua", "UI/CombatComparisonUI.lua"),
            ("UI/CombatComparisonUI.lua", "UI/CombatReviewDashboard.lua"),
            ("UI/CombatReviewDashboard.lua", "UI/CombatReviewPage.lua"),
            ("UI/CombatReviewUI.lua", "UI/CombatReviewPage.lua"),
            ("UI/CombatReviewPage.lua", "UI/Navigation.lua"),
        ):
            self.assertLess(listed.index(before), listed.index(after))
        for retired in ("UI/ClassMasteryUI.lua", "UI/ClassBuildsUI.lua", "UI/AcademyUI.lua", "Core/TalentPlanner.lua"):
            self.assertNotIn(retired, listed)
            self.assertFalse((ADDON / retired).exists())
        nav = (ADDON / "UI/Navigation.lua").read_text(encoding="utf-8")
        self.assertIn('key = "review", label = "Combat Review"', nav)
        self.assertNotIn('key = "class-mastery"', nav)
        self.assertNotIn('key = "training-journal"', nav)
        self.assertNotIn('key = "counterplay"', nav)

if __name__ == "__main__":
    unittest.main()
