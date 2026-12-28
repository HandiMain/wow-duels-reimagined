# L02e — Options and Studio preparation review

Status: REVIEWED SOURCE MAP / RUNTIME NOT IMPLEMENTED. Source snapshot: 3690d01d99856d31f806a781afde3b8a8220896a. Date: 2026-12-07. References inspected in order: Polestar/Core/Locale.lua 1–89; Polestar_Options/UI/Options.lua 285–323 (setting value distinct from localized label); Polestar_Options/UI/Preview.lua 535–629, 884–1013 (preview labels, fit percentage and contextual help); EllesmereUI/EllesmereUI_Locale.lua 1–90 (render-boundary translation and delayed saved-language resolution). Adopt explicit localization only, no copied reference code.

## Reviewed boundaries and planned wiring

| Source at snapshot | Visible text owner | Preserve / implementation gate |
|---|---|---|
| UI/Options.lua 137–165, 800–858, 946–982 | Section title, category button, header help, settings/Studio headings | Keep optionsCategory, selected.name, categoryIcons, cardsByName, JumpSection, Search.Register IDs and callbacks in original English identity keys. |
| UI/Options.lua 189–246, 249–634 | Authored setting captions, descriptions and registered search help | Keep Settings.Get/Set/Reset keys, provider checks, reset actions, preview routes and reveal/scroll ownership unchanged. |
| UI/Widgets.lua 90–109, 1170–1232, 1387–1431, 1445–1490 | ToggleRow, ChoiceRow, SliderRow captions, descriptions, selected values, disabled reasons | Explicitly opt in authored captions; do not globally translate Style.Text or raw choices. Rebind eager labels once after saved locale. Verify dynamic labels are not overwritten by startup bindings. |
| Core/Settings.lua 31–45, 72–76; UI/Fonts.lua 10–14, 41–74; Core/CountdownAudio.lua 128–228 | Authored built-in choice labels, grouping and unavailable suffixes | Use detached presentation labels; provider font/sound names, key, group, file path, selected key, channel and font preview data stay intact. No wholesale translation of arbitrary SharedMedia names. |
| UI/Options.lua 1071–1155, 1232–1245 | Enabled/disabled descriptions, integration loaded/installed status | Translate text around provider names, not provider IDs or availability flags. Keep color escapes outside translation keys. |
| UI/OptionsPreview.lua 13–57, 73–102, 154–218, 271–327, 343–443 | Studio headings, sample controls, effect/state selectors, sample boundary/result/flow captions | Keep kind/state/cue keys, timers, reduce-motion, combat gate, sample isolation and actual preference ownership unchanged. Keep provider audio names raw. Use complete count/phase templates. |
| UI/EditMode.lua 153–207, 318–334, 351–518 | Labels, overlap and coordinates, editing controls | Retain spec.key, spec geometry, scales, keyboard bindings and Save/Cancel/Reset contracts. Use explicit singular/plural count forms rather than English suffix composition. |
| UI/Search.lua 2–85 | Already has source/display title, where, details and refresh | Register authored templates before translation. Normalize currently uses Lua byte-oriented lower/punctuation; test Lithuanian accented upper/lower search, Cyrillic and CJK. Preserve English alias search and exact routing/availability; choose bounded UTF-8 normalization only after tests demonstrate gaps. |
| UI/BlizzardSettings.lua; shared Widgets calendar/choice popup and color editor | Native settings/access help, popup controls, calendar and color captions | Review separately; avoid translating user input, native font IDs, dates/coordinates and named WoW entities blindly. |

## Direct settings/search source pairs

This is a contextual extraction of 33 literal AddToggle calls and 33 literal RegisterOption calls in the inspected Options.lua, not all settings or a completed catalog. Each record retains the source text and stable key. Dynamic row definitions, native choice descriptions, source help variants, tooltips, preview copy and provider strings still require manual review; search-only actions are not new settings.

| Source line | Use | Stable key | Source caption | Source description/help |
|---:|---|---|---|---|
| 249 | Toggle | `matchFont` | Match EllesmereUI font | Use your selected EllesmereUI interface font. |
| 251 | Toggle | `autoPeekMoving` | Automatic Peek while moving | Fade the window during movement; restore it when you stop. |
| 253 | Toggle | `reduceMotion` | Reduce motion | Shorten or skip UI animation while retaining visual feedback. |
| 255 | Toggle | `duelHUDEnabled` | Show Duel Widget | Show the independent duel companion, separate from the floating access icon. |
| 257 | Toggle | `duelHUDLocked` | Lock position | Prevent moving the duel companion by its header. |
| 259 | Toggle | `duelHUDGrowUp` | Grow upward | Expand above the bottom edge instead of below the top edge. |
| 261 | Toggle | `duelHUDFamiliar` | Familiar opponents | Show your local head-to-head history when targeting a previously dueled player. |
| 263 | Toggle | `duelHUDSessionStats` | Show session statistics | Show recorded duels, wins, losses and confirmed rating changes. Live recording must be enabled. |
| 265 | Toggle | `showdownCountdown` | Showdown countdown | Use the exclusive Showdown animation for an assigned series round. |
| 267 | Toggle | `duelHUDHideInstances` | Automatically hide in instances | Hide the Duel Widget in dungeons, raids, battlegrounds and arenas; restore it when you leave. |
| 268 | Toggle | `prepEnabled` | Enable preparation checks | Automatically check relevant buffs, pets, health, mana and equipment before dueling. Click a supported reminder to cast outside combat. |
| 270 | Toggle | `boundaryEnabled` | Enable boundary assistant | Guide you during ordinary outdoor duels. |
| 271 | Toggle | `boundaryCompass` | Attach compass to widget | Off: move the independent compass during preview. Its position is saved. |
| 272 | Toggle | `boundaryShowCompass` | Show compass | Show the compass, attached or independently positioned. |
| 273 | Toggle | `boundaryMinimap` | Minimap boundary ring | Show an estimated area when the minimap scale is readable. |
| 274 | Toggle | `boundaryVignette` | Screen-edge warning | Show a restrained glow near the estimated edge or outside. |
| 275 | Toggle | `boundarySound` | Boundary warning sound | Play an Effects-channel warning on Blizzard's out-of-bounds event. |
| 324 | Search | `boundarySoundPack` | Boundary warning sound effect | Select a Blizzard or SharedMedia warning sound. |
| 331 | Search | `previewBoundarySound` | Preview boundary warning sound | Listen to the selected sound. |
| 339 | Search | `resetBoundaryPosition` | Reset detached compass position | Restore independent compass position. |
| 340 | Search | `previewBoundary` | Preview boundary assistant | Inspect sample compass and minimap states. |
| 341 | Toggle | `duelCountdownVisual` | Show duel countdown | Animate the numbers and FIGHT! when a duel starts. Works independently of the Duel Widget. |
| 348 | Search | `duelCountdownStyle` | Animation style | Choose a cinematic countdown style |
| 354 | Search | `duelCountdownFont` | Countdown font | Choose a separate Blizzard or shared font for combat visuals |
| 355 | Toggle | `duelCountdownSounds` | Countdown sounds | Play a sound for each of the three numbers. FIGHT! has separate settings. |
| 366 | Search | `duelCountdownSoundPack` | Countdown sound | Choose a grouped countdown voice or sound pack |
| 372 | Search | `duelCountdownAudioChannel` | Sound volume channel | Choose Effects, Master, Ambience, Music or Dialog |
| 373 | Toggle | `duelFightSounds` | FIGHT! sound | Play a separate sound when the FIGHT! effect appears. |
| 384 | Search | `duelFightSoundPack` | FIGHT! sound effect | Choose the duel start sound |
| 390 | Search | `duelFightAudioChannel` | FIGHT! volume channel | Choose the Blizzard audio channel for FIGHT! |
| 391 | Search | `previewDuelCountdown` | Preview countdown | Inspect the selected countdown animation. |
| 392 | Search | `previewRankedConfrontation` | Preview ranked confrontation | Inspect the ranked introduction. |
| 393 | Toggle | `duelResultVisual` | Show duel result | Reveal the victory or defeat banner after a locally observed duel result. |
| 395 | Toggle | `duelResultVignette` | Screen-edge glow | Fade gold around the edges for victory, crimson for defeat. |
| 397 | Toggle | `duelVictorySounds` | Victory sounds | Play a sound when the victory banner appears. |
| 399 | Toggle | `duelDefeatSounds` | Defeat sounds | Play a sound when the defeat banner appears. |
| 420 | Search | `previewResultwon` | Preview victory | Inspect the result banner with sample data. |
| 421 | Search | `previewResultlost` | Preview defeat | Inspect the result banner with sample data. |
| 424 | Toggle | `warGamesConsent` | War Games captain exchange | Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges. |
| 427 | Toggle | `showTooltips` | Show addon tooltips | Show helpful descriptions when hovering over Duels controls. |
| 431 | Toggle | `showFeatureHints` | Show feature hints | Discover useful features as your dueling history grows. Hints appear only when opening Duels. |
| 434 | Toggle | `interfaceSounds` | Interface sounds | Play optional paper sounds for deliberate menu actions. Requires the SoundPacks companion and Interface audio files. |
| 441 | Search | `interfaceSoundChannel` | Interface sound channel | Choose Effects, Master, Ambience, Music or Dialog. |
| 442 | Toggle | `playerTooltipEnabled` | Player duel summary | Show your recorded duel history in native player tooltips. No network requests on hover. |
| 445 | Toggle | `notificationEnabled` | Show notifications | Show cards while the Duel HUD is visible or folded. Hiding the HUD disables notifications. Never interrupts duels or combat. |
| 447 | Toggle | `notificationSounds` | Notification sounds | Play your notification sound through Blizzard's Effects channel. |
| 449 | Search | `previewUpdateNotification` | Preview update notification | Inspect a sample update notification. |
| 450 | Search | `previewRankPromotion` | Preview rank promotion | Inspect a sample rank promotion. |
| 451 | Search | `previewAchievement` | Preview achievement notification | Inspect a sample achievement notification. |
| 452 | Search | `previewWarning` | Preview warning notification | Inspect a sample warning notification. |
| 453 | Toggle | `showGameMenuButton` | Show Escape menu button | Add Duels Reimagined to Blizzard's Escape menu. Uses Blizzard's normal look unless EllesmereUI skins that menu. |
| 464 | Search | `fontChoice` | Interface font | Choose a Blizzard or LibSharedMedia font for the addon |
| 475 | Search | `fontScale` | Text size | Change interface font scale between 75 and 150 percent |
| 491 | Search | `fontOutline` | Text outline | Choose default, none, outline or thick outline |
| 508 | Search | `iconMode` | Icon mode | Choose minimap, floating widget, both, or hidden |
| 510 | Search | `minimapButton` | Minimap button | Configure minimap button and floating widget |
| 531 | Search | `minimapSize` | Minimap icon size | Resize the minimap button live. |
| 542 | Search | `minimapTransparency` | Minimap transparency | Set idle opacity of the minimap icon. |
| 557 | Search | `widgetSize` | Floating icon size | Resize the floating access widget; hover to show a live widget preview |
| 567 | Search | `duelHUDScale` | Duel Widget scale | Size of the duel companion |
| 573 | Search | `duelHUDOpacity` | Duel Widget opacity | Set the idle transparency of the duel companion |
| 581 | Search | `resetDuelHUDPosition` | Reset Duel Widget position | Restore the duel companion's position |
| 591 | Search | `resetSessionStats` | Reset session statistics | Start a new session without deleting history |
| 603 | Search | `widgetTransparency` | Floating icon transparency | Set idle opacity of the floating access icon |
| 613 | Toggle | `showInCompartment` | Show in AddOn Compartment | Include Duels in Blizzard's AddOn Compartment list (requires /reload). |
| 634 | Search | `resetIconPositions` | Reset icon positions | Return the minimap and floating widget to their default locations |

## Required tests before marking L02e prepared

- Verify English fallback matches current labels, selected values and search results; existing settings values, reset behavior and saved layouts must not change.
- Use isolated test-only locale entries to prove translated toggle/choice/slider labels, descriptions, disabled reasons and Studio state controls. Verify font and audio names deliberately matching catalog keys remain unchanged. No production fake data or runtime test commands.
- Switch AUTO/English/Lithuanian with reload. Check no stale early binding resets dynamic labels. Test navigation from search by English and translated names, including uppercase Lithuanian characters. Verify search focus, callbacks, reveal position and scope remain stable.
- Test Studio play/stop, effect choice, sample isolation, combat interruption, sound sync and reduced motion. Verify Edit Mode Save/Cancel/Reset and overlap hint without altering geometry.
- Check minimum/default/max window widths and long labels, fonts and glyphs; full language layout QA belongs to L05/L06. Lithuanian plural/grammar treatment must be designed before L03, not inferred from English suffixes.
- L02b–d exact-build verification must be resolved first; no additional runtime batch while previous regression gates remain outstanding.

## Inventory improvement planned

Current inventory recognizes L/F and qualified Localization calls but newer Tr/Fmt/BindText aliases need possible-lookup markers. Add tests for these aliases and avoid treating ordinary Style.Text as evidence of translated coverage; keep literal candidates regardless of marker. No scanner code changed in this review.
