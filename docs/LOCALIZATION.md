# Localization — full player-facing coverage requirement

Owner requirement: **translate everything visible to players**, including the complete landing page, the illustrated tutorial book, and every main-window screen. A partial locale is not a completed locale.

## Current implementation boundary (B24)

English is the source fallback. No completed translated locale is shipped. Core/Localization.lua loads before the UI and registers independently keyed catalogs for all supported client locales plus Lithuanian (ltLT); enGB aliases enUS. Use Text/Format for addon presentation, HandbookText/HandbookFormat for the independent book reader. Register locale files after the owner in the TOC, before consumers. Do not localize routing IDs, record identifiers, settings keys, peer wire tokens, slash commands, player names or machine-readable diagnostic status. Use Blizzard's native translated event formats separately.

## L01 — Language selector architecture (automated pass / owner visual approval; full live QA pending)

- Approved concept: single flag-only button between Fold and Menu Scale in the header, and matching flag-only button beside the Handbook close control. One shared four-column flag picker with 12 language flags and a custom dark flag with a gold globe for automatic selection; golden selected rim, native-language hover names, existing choice catcher/Escape lifecycle. Actual assets are a single authored 256×256 TGA sprite atlas; national flags use compact simplified vector geometry for recognition at small sizes, not emoji or third-party artwork. No new Options controls.
- Main language defaults to the detected game locale; Settings owns account-wide addonLanguage and handbookLanguage preferences. Auto main follows game; auto book follows the applied addon language. The main choice uses the existing Reload UI action (no forced reload); the book switches immediately, retaining the current spread. Saved preference applied at ADDON_LOADED without changing the addon's SavedVariables load order. Explicit search/nav labels refresh when the applied locale differs from the initial client locale. Future static text must either bind/refresh after saved preferences arrive or be rendered after initialization. This avoids Polestar's known earlier eager-label limitation. References inspected: Polestar/Core/Locale.lua 16–29, 65–89; EllesmereUI/EllesmereUI_Locale.lua 16–43, 275–279; ForeverCCG/Core/Locale.lua 22, 329, 372; DR Core/Localization, Settings and actual header/book/popup owners. No copied source.
- All 12 language choices are selectable. Missing translations explicitly fall back to source English and the selector tooltip reports coverage unavailable/partial. Catalogs remain separated and do not select a language on registration. **No translation completion claimed.** L02 must inventory and wire all remaining strings; L03 full natural Lithuanian first, then L04 remaining languages, L05 typography and L06 verification. Use contextual WoW terminology, whole-sentence templates, correct inflection/plurals and native review, not word-for-word translation. No shared gameplay behavior changes or machine translations represented as verified.
- Offline fixtures cover normalization, actual Settings loader and reload boundaries, catalog isolation, format guard, stable search aliases, real shared picker lifecycle and book live repaint. New flag art requires a full game-client restart if the texture or TOC cache is stale. In-game verification still required at default/minimum size, on both clients and for each locale's glyphs; CJK font selection belongs to L05. Changes to Settings require the existing competitive manifest regeneration; no protocol or rating rule change.



## Required coverage register

| Surface | Current wiring / remaining work |
| --- | --- |
| Landing / welcome and Hall | Shared heading wired; full hero, panels, dynamic descriptions, buttons and all onboarding copy pending |
| Handbook | Chapter names, page titles, prose, all steps, tips, navigation controls and chapter counter wired; visual fit and any baked text pending |
| Main navigation / search | Rail, page tabs, headings and searchable labels wired; remaining help text and Unicode search QA pending |
| Main window, header and footer | Shared page title/empty state wired; remaining controls, tooltips, dialogs and search hints pending |
| Profiles, statistics, leaderboard and ranks | All labels, rank names, empty states, numbers and dynamic text pending |
| Match History and Combat Review | All labels, analysis, notes controls, history filters, tooltips and results pending |
| Achievements, titles, collections, challenges | Names, descriptions, rewards, status and progression text pending |
| Tournaments, Hall of Champions, Showdown and War Games | All available player and host pages, bracket labels, invitations, confirmations, errors and HUDs pending |
| Community, credits, patch notes and Addon Status | All interface text and release prose pending; names/attributions remain literal |
| Options and Studio | All categories, controls, descriptions, choice labels, previews, confirmations and errors pending |
| Duel Widget, countdowns, victory/defeat, boundary, preparation | All visible labels, outcome copy, instructions and tooltips pending |
| Notifications, launcher, minimap, game menu and Blizzard settings | All labels, messages and tooltips pending |
| Diagnostics, recovery and support | Player instructions, report presentation and actions pending; stable machine fields stay unchanged |
| Chat and slash help | Command catalogue help wired; other feedback/error messages pending |
| Accessibility, artwork and optional packs | Review every visible text surface, including image-embedded lettering; localized alternate assets where required. Preserve actual sound/music names where proper titles. |

This register is a minimum, not a closed list. Inventory new features and every branch (disabled, empty, error, success) as they are added. No declaration of full coverage based solely on a source-string scan.

## Release gate per language

1. Review the source inventory, identify all player-visible literals and dynamic templates, wire remaining render boundaries, and add reviewed translations. Translate complete sentences, not concatenated fragments. Review plural, gender, date and number rules. Do not use blanket translation hooks on arbitrary game or player strings.
2. Check missing keys and format tokens, preserve links and slash syntax, review fallback and unsupported locales. Keep English aliases in search; validate non-Latin input/case behavior.
3. Walk every applicable page, including landing and every Handbook spread. Verify smallest supported window and UI scale, long strings, glyph support, clipping, search, buttons, dialogs, combat hiding, both game clients and all available states.
4. Verify actual localized native duel countdown, knockout and retreat messages, accented/multibyte names, Forever surnames and Retail realms on each supported client. Unknown formats must remain unconfirmed; never fabricate outcomes.
5. Record locale, build, client, coverage, translation review and actual live evidence. Until complete, label the locale partial/unverified. No full-locale claim from mock tests or English fallback.

The English text is not being rewritten or translated as part of B24. Future locale catalogs must be reviewed independently.

- H02: Quick Actions headings, labels, tooltips, messages, dynamic recommendation and recent-route text require complete locale review. Stable shortcut IDs remain untranslated. No new locale shipped.

### L01 visual revision — 2026-12-07

Owner observed flat flag controls in game. Reuse the main window's sculpted copper rim and recessed card art; enlarge the flag faces, replace their flat look with authored beveled bronze rims and shaded surfaces, add a separate transparent gold selected-state relief and larger auto flag. Same shared popup/selection/closure owner for header and Handbook, no new settings or translation strings. Reference recheck: Polestar/Core/Locale.lua 16–29, 65–89 (separate language state), UI/Toasts.lua 199–206 (visible presentation ownership); DR Style.Plate, Widgets.LanguageSelector and Handbook. No source reuse from reference addon. The prior exact-build workflow 47891772773 passed all 52 non-compiler checks, including L01 fixtures; compiler audit failed because Handbook.Build had 51 upvalues against allowed 49. Move static-label bookkeeping into existing Text/Button helpers and repaint into Handbook.RefreshLanguage, preserving behavior, to restore headroom. New build verification and visual approval pending. Flag art is reconstructed from the approved look, not pixel-extracted from the concept; actual in-game appearance must be checked.

### L01 extracted-art revision

Owner rejected the second in-game visual iteration as insufficiently premium. Prior commit c87fc3efba29a1384fab3237a5219d6c6699c2a3 passed workflow 47893228705. Reopened Polestar/Core/Locale.lua 16–29, 65–89: keep language state/reload semantics independent of visual controls. Extracted actual corner relief, edge strips, bezel, globe/laurel plaque, top and bottom diamonds, divider and material from the supplied premium picker concept, palette-reduced at native scale and stored as one independent 128×128 RGBA TGA. The shell uses the existing nine-slice owner; national flags retain existing symbols and use cropped faces under the concept bezel. The globe artwork is a separate live-selected choice, not baked into the panel. Increased popup size to 284×202, retained header/book button footprints and 13 choices. No logic/settings/TOC/manifest changes. New tests verify transparent bezel center, atlas footprint, distinct auto rendering, and existing picker lifecycle. Actual in-game visual approval pending; extraction uses limited-resolution palette-reduced parts and is not a pixel-identical full screenshot.

2026-12-07 — Owner approved the extracted-art visual revision. Exact build e6f4457486ebd0084460f95fbe2a50c234aab089: [workflow 47896296201](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/47896296201) completed successfully. Full client/locale behavior QA remains open. No temporary runtime test data to remove. Next: L02, contextual player-visible string inventory and render-boundary wiring, before complete Lithuanian L03. No L02 implementation authorized by this status update.
