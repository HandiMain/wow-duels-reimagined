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
