# Spectator broadcast — initial implementation

Approved 2026-12-08: compact mirrored player frames, bronze scoreboard, small DR crest. No faction marks, combat highlights, camera toolbar, invented live stats or scoring engine. Existing War Games setup is unchanged.

## Research and ownership

Polestar 0.4.4.1 GuideFrame.lua: shared rendering, pooled rows, independent previews, parent-relative layout; patterns only, no copied code. Existing Duels Style/RuntimeSafety/Localization/Commands are reused. Blizzard references inspected on the public live branch:
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Commentator/Mainline/Blizzard_Commentator.lua
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Commentator/Mainline/Blizzard_CommentatorUnitFrame.lua
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Commentator/Mainline/Blizzard_CommentatorUnitFrame.xml
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Commentator/Mainline/Blizzard_CommentatorScoreboard.xml
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Commentator/Blizzard_CommentatorScoreboard.lua
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_Commentator/Blizzard_CommentatorSpellTray.lua
- https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/CommentatorFrameDocumentation.lua

Native Commentator.unitFrames are pooled, ordered by Blizzard, linked to real unit tokens/GUIDs, and own health, resources, absorbs, CC, class, portrait, spells, and camera mapping. Native Scoreboard owns names, manually maintained series scores, duration, and dampening. Presentation attaches to actual native frame objects, not to screen positions, copies no gameplay data, and does not replace native methods. Secure post-hooks follow initialization, release and shutdown; release restores scale/tint without re-anchoring pooled frames. No new live data engine, timer, CVar, camera action, or score write. Strict Retail + positive IsSpectating and IsWargame gate. Unknown roster/frame contract or errors return to native presentation. The strict gate may leave ordinary Blizzard styling if spectator War Games report IsWargame differently; this must be verified with a real session before release. Exact installed build parity of public live source not established.

## Solo visual test

Retail, outside combat/arena/active duel:
- /duels spectest toggles a 5v5 rehearsal.
- /duels spectest 1 through /duels spectest 5 change bracket.
- /duels spectest pause pauses/resumes fixture animation.
- /duels spectest stop hides the preview.
- Change native UI scale/resolution and check all attached regions reflow. Inspect Unicode names, cooldown countdowns, death fade and scoreboard crest.
- Enter combat or leave world: preview ends. Reload: preview remains off.

Preview shares styling and layout with live frames, but uses an independent stand-in frame hierarchy and scripted fictional characters. No Blizzard spectator API emulation, no matchmaking, no persistence, no real results. Native portraits, cooldown swipes, loss of control, absorbs, and rendering can differ; preview is not a native spectator instance. Localized simulated-data label stays visible. Preview commands are temporary and must be removed after visual QA.

## Verification and release

Initial checkpoint: IMPLEMENTED / UNTESTED IN GAME. Need visual fidelity iteration from user screenshots, unified Edit Mode and central Options integration, diagnostic audit integration, and real War Games verification (activation, native frames and UI scaling, both sides, team swaps, leave/rejoin, fallback on unsupported client, camera and series bindings). No release, version bump or main change. Do not mark live feature verified based on preview. No claim that 1v1/4v4 can be queued; those are layout-only tests.


## Literal concept extraction — visual refinement V2

The initial in-game 5v5 rehearsal screenshot showed generic rectangular plates, a detached DR badge, overly loose stacks, name/portrait overlap, and a conspicuous rehearsal label. The approved concept is the sole artwork source for this pass, not a regenerated design. Extracted directly from the 1673x940 approved screenshot into Media/Skin/SpectatorConceptParts.png (1024x256 full RGBA):
- Scoreboard silhouette from source x410..1260, y0..170, cropped to 832x161. Removed all six changing text/number regions (both scores, team names, dampening and timer); kept only fixed DR crest, metalwork and neutral crossed-sword pennants.
- Player housing and portrait rim from source x15..295, y140..250. Housing has name, health/resource fills and spell/trinket artwork removed using local source texture; rim retains only the original metal annulus, with the overlapping trinket section repaired from unobstructed rim pixels. Transparent masks remove the arena background. No full screenshot shipped.
- Atlas coordinates: scoreboard (2,2)-(834,163); housing (840,2)-(998,94); portrait (840,100)-(922,182). Original crop pixel resolution and full alpha retained, no palette quantization. SHA256 163ac7b58f58b7a5639839e0a420bde5b9205884eff2f79009f6823e9b72ec21.

The same live/preview decoration owner now attaches the shaped scoreboard art to the actual native Bar and positions existing label regions inside its compartments. Native score/time/dampening updates, logo/icon animation, score/camera bindings, and all roster/health/cooldown logic remain Blizzard-owned. Extracted mirrored housing aligns to actual health/power bars, rim to the actual native portrait trim, names to the bar with portrait clearance. Original alpha, anchors, widths and alignment are restored on fallback/pool release. Responsive compact spacing reserves the lower native cooldown tray; no native spells are hidden. Rehearsal uses native-style circular trinket trim, one fixture cooldown row and smaller simulated label. No camera controls or highlight feed. Previous source-based architecture retained. No new settings, persistence, rank, networking or request changes.

Verification: existing initial build CI 48112873967 completed successfully; V2 CI must be checked separately. Compare /duels spectest 5 to approved concept, verify name visibility, score compartments, gold rim, ability alignment, 1v1/3v3/5v5 and UI scale. Native second cooldown row, live frame layering/texture loading and actual spectator transitions remain unverified. Status IMPLEMENTED / UNTESTED IN GAME.


## Player housing refinement V3

User approved the V2 scoreboard but rejected the player housings and flat black material. Preserve the scoreboard's exact original bytes, UVs, dimensions, position and labels. Rename SpectatorConceptParts.png to SpectatorMetalwork.png (identical blob a525e9c82c4229d2b9b44ce0883b2a01c7e1d06b) to satisfy the existing package asset-name contract; do not weaken that contract. V2 CI 48117532830 passed compiler and spectator runtime checks but failed that filename check.

Separate player atlas SpectatorPlayerMetalwork.png (256x256 RGBA, SHA256 c7d5a49f6141f5a87f3ae45d0a70a104495648851960df6a259ebc9492024639) is a warm midtone and contrast correction of the exact V2 extraction, not a regenerated design. Preserve its silhouette and rail highlights, lift dark bronze material, add an opaque circular backing sampled from that same artwork, and brighten the extracted rim. No baked names, class art, bars or spells. A 284x135 housing follows the row with 239-wide health/resource bars placed within the actual art compartments. Both sides mirror. Native absorb anchors, names, native first/second spell trays, trinket and racial trackers remain Blizzard-owned. Relocate the first tray and racial tracker; native second tray still has native geometry. All changed region anchors and explicit dimensions are restored on fallback/pool release. Solo preview masks the class icon and uses a native name font (glyph coverage still needs visual check); simulated racial fixture is isolated. No score, camera, matchmaking, persistence or network change. This is a material and geometry correction only, not a new feature. No new layout geometry for the scoreboard or stack spacing.

Test /duels spectest 5, 3 and 1, check portrait opacity and non-Latin names, verify bars and tray alignment, UI scale, stop/restart. Native spectator layer order, actual portrait rendering, max spell counts and live transitions remain unverified. Automated tests cover revised anchor restoration and asset hashes, not game rendering. Status IMPLEMENTED / UNTESTED IN GAME.


## V4 row audit and source-coordinate correction

Two visual refinements did not meet the approved row concept. V3 CI 48119303875 passed, but the screenshot revealed detached tiny ability medallions, overextended material, cramped cooldowns and misaligned bars. Re-audited exact approved 1673x940 source and Polestar shared renderer, plus Blizzard native SetAlignment, CooldownCircleTrackerTemplate and CommentatorSpellBaseTemplate. Scoreboard remains byte-identical and its rendering code unchanged. Player atlas re-extracted from the exact left source crop x15..300/y140..250: full housing silhouette and rails, thick main annulus, small circular tracker annulus, square bezel and opaque circular material. Obscured dynamic fields restored using neighboring source material; repaired only the overlapped ring sector using the same source rim. Atlas SHA256 3d4e7204bd29ce5627741dbdaaed542cdc6d1f0ce9a702daf377cb7cfee5bceb. No names, icons, timers or match values baked into runtime assets. Offline image composition was inspected against the crop (not a WoW screenshot). Source pixels are low resolution, so perfect recreation at every UI scale is unverified.

One local row coordinate system, 1.5 UI units per source pixel: housing x82/y12, health x95/y37, power x95/y58, trinket center x85/y82, racial center x254/y35. Both sides mirror. Native Circle, bars and trackers follow their real row; native CCRemover and RacialAbilityTracker scale as complete controls. Native first/second/debuff tray roots are reflowed without moving individual pooled spell icons. Rehearsal has extracted square cooldown bezels; native spell frames retain native square borders and cooldown effects. All mutated native anchors, dimensions, opacity and scale restored on pool release or fallback. Reserve vertical space for the native second tray; slightly inset rows to keep mirrored frames inside screen bounds. No gameplay, score, camera, settings, network or persistence changes. Automated mock contract checks revised; actual native layer behavior, cooldown swipe geometry, user screenshot fidelity and real roster lifecycle remain unverified. In-game test: /duels spectest 5, compare both round trackers, bar/rail alignment, names and spell rows; repeat at 1v1 and alternate UI scale; stop. V4 IMPLEMENTED / UNTESTED IN GAME.


## Hero Broadcast Cards — approved new design

Approved 2026-12-08 after V4 visual check. V4 CI 48121404506 passed. Exact approved new 1672x941 Stormwind concept is the sole source for the new player artwork. Extract left card x55..432/y126..246, trace its silhouette, retain gold rails, portrait ring and paired utility rims; remove example name, icons, spell slots and health/power fills. Repair occluded material locally, keep separate square cooldown bezel. 512x256 RGBA atlas SpectatorHeroCards.png, SHA256 a3e5278e8fa656c1b156cff480125f8e0be224f639ac0f62651e4001a091b6dd. Retire prior row-only atlas; approved scoreboard bytes, regions and placement unchanged. No screenshot shipped. Re-audited Polestar GuideFrame pooled renderer and native CommentatorUnitFrame/SpellTray XML and Lua, including native spell-init retries.

Shared row uses source-coordinate card housing, native Circle and two native utility controls grouped at the top inner edge. Health/resource channels retain Blizzard class/power colors rather than baking green fixture bars into the art. Native absorb and CC behavior remains native. Native defensive and debuff trays fit their full widths into the card rail; native offensive spells, if present, use a reserved second line. Overlarge widths fall back instead of dropping cooldowns. Post-hook on native InitSpells refreshes fitted width after native retry. Preview shares the card shell and geometry but uses isolated fixtures and extracted square bezels; native spell borders and cooldown swipes stay native. Native layer/role/model/cooldown behavior and exact live roster lifecycle remain unverified. No new gameplay, highlights, camera toolbar, faction branding, settings or network changes. No change to main or release. Test /duels spectest 5, 3, 1, alternate UI scales and stop; compare screenshot to new approved concept. Mock tests check geometry and restore anchors, not live rendering. Status IMPLEMENTED / UNTESTED IN GAME.


## Compact Hero Cards — size preference

User approved Hero Card artwork and requested 25–30% smaller cards, closer to screen edges. Previous Hero Card CI 48135165185 passed. New default 72% of the prior fitted size (28% reduction), 60–100% in 4-point steps, in a dedicated Options > War Games category, built only on Retail. Account-wide Settings owner normalizes/persists the preference, default/reset 72%; hidden on Forever. Slider updates preview or active native broadcast without restarting simulated match time. Both use the same geometry. Margin is 1.8% of viewport width (10 UI-unit minimum), previously 3.5%. Scoreboard sizing, art bytes and all row-internal geometry unchanged. No new live data or gameplay behavior. Scale changes in combat are applied on subsequent safe refresh; no forced protected action. Test /duels spectest 5, adjust slider and reset, stop/restart, reload to check saved preference, and vary UI scale. Real native sizes remain unverified. Automated tests cover normalization, size bounds, scoreboard invariant and preview/live mock reflow.

Master toggle defaults on and restores the native scoreboard and player frames when switched off, stops the isolated rehearsal, and prevents new rehearsals. Native invitations and scoring remain unchanged. The scale slider is disabled with an explanation while custom visuals are off; retained scale is reused on re-enable. Existing captain exchange setting, when supported, belongs to the same category and is independent of the visual switch. No category or settings search entries on Forever. The selector uses actual category count to reserve rows. Combat-restricted restoration is deferred to PLAYER_REGEN_ENABLED. Verify both switches, scale reset, reload persistence, and absence of category/search entries in Forever; real War Games still unverified.
