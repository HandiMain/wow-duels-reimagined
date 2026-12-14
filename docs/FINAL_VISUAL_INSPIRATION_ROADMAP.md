# Final inspiration roadmap — December 14

01 Spectral Effects — Intelligent effect explanations: **SCRAPPED by owner after implementation.** Restore all runtime files and preflight to the exact pre-idea baseline e4b4a0c2c10e940d245c214dfb58ba86c51163da; remove the status module and its fixture. No SavedVariables were added. The original implementation remains in Git history, not in the active addon. Full live verification not performed.

02 Glint — Studio Undo & Redo: **SKIPPED by owner.** No implementation.

03 Glint — Visual effect resource budgeting: **IMPLEMENTED / UNTESTED IN GAME.** Owner authorized P01–P05 following the audit. No particle-budget engine, quality reduction, additional driver, or settings added.

- P01 (19143b7): existing detector owns scalar idle predicate; Studio and result camera use it instead of deep snapshots. Snapshot contract untouched. Detector fixture compares the new predicate with the old snapshot condition.
- P02 (ed69aff): embedded result caches static sample text by outcome, mode and locale; pose/appearance and preference reads remain dynamic. Studio avoids unchanged scene visibility writes.
- P03 (716d869): existing resource audit walks registered standalone roots once; visual-owner counters distinguish warm model slots from active models, tickets, updates and other retained activity. Existing developer evidence schemas extended.
- P04 (5835f50): ten fixed animation-owner names measured only during the existing opt-in recording. Nested time accounting, watch return values, error propagation and original driver lifecycle preserved. Immediate draws and unlabelled callbacks are not individually attributed.
- P05 (302ddce): cache invariant directions and hoist identical per-frame calculations in countdown and confrontation particles. No changed timing, texture, layout, count or dynamic-angle formulas. Further anchor and notification optimizations withheld until native measurements justify them.

Evidence (offline only):
- Lua 5.4 extracted P01 predicate: 24 state combinations matched the original.
- Lua 5.4 extracted P02 renderer with mocked regions: 100 unchanged animation updates, state/mode/locale invalidation, dynamic pose and vignette checks passed.
- Lua 5.4 extracted P03 comparator and registered-root traversal with mocks: stable counts, pool plateau, repeated growth, retained transient resources, scope mismatch and no double-count checks passed.
- Lua 5.4 actual repository performance inspector fixture passed all three sections. Local copies verified against committed Git blob hashes: Motion 7e0248f9bf915dc20bfec2903e746ae20f19456b; RuntimeSafety 334c44d2e3fb32b5fac0f7971689f49c1b83942f; PerformanceInspector 3376e2a9d8f678c89f8234df9820fa5edec04d29; fixture 384f5315a90dff2ced973f6fdcf7030b205a45fe.
- P05 isolated Lua 5.4 calculation comparison: 216,216 scalar coordinates exactly equal; synthetic median 430.717 ms original vs 367.790 ms cached for 240,000 combined formula evaluations. Not a native WoW performance or FPS result. Actual embedded-renderer fixture adds direct particle-coordinate assertions.

Outstanding: full Lua 5.1 preflight, detector/countdown/resource fixtures on complete checkout, client load-order and native UI/CPU/memory verification on both clients. Local runner lacks Lua 5.1 and network checkout. No release authorization or multiplayer evidence. Reference review: Polestar Theme/Anim.lua, Core/Perf.lua; Glint Engine.lua; EllesmereUIOptions/EllesmereUI_FramePool.lua. Independent implementation. No reference code or assets copied.

Next idea (discussion only):
04 LootComets — Connected Interface: **Phase 1 implemented / untested in game.** Owner authorized the achievement-notification vertical slice. Actual visible row identity and clipped bounds required; original achievement emblem, six pooled gold glows, immediate existing navigation and a short arrival outline. No global setting, no new animation driver, no reward/storage changes. Reduced Motion: static bounded outline only. Cancels on invalidation, combat/world/scale changes or replacement. Temporary `/duels transition test` uses an explicitly simulated First Victory notification; regular previews remain inert. Existing performance and resource diagnostics include the owner. Reference patterns: Polestar Theme/Anim.lua (63–90,118–161); LootComets Logic.lua (116–171) and Targets.lua (144–192). Independent implementation; no reference code/assets copied. Other destinations, Studio controls and broad transitions deferred to redesign/visual approval. Regression fixture registered. GitHub Actions Lua 5.1 run 49362237060: new Connected Interface fixture PASS; all 174 Lua files compile, but overall preflight 47/55 FAIL. Compared against the pre-feature runtime baseline run 49356543309 (46/54): the same eight failed checks, same compiler headroom findings, same 100 Python assertion failures and four errors. No additional failed check identified by this comparison; existing failures remain unresolved, not waived. Live client appearance, input layering, actual notification navigation, both-client verification and full green preflight remain outstanding.

Remaining IDEA entries:
05 LootComets — Animation failure isolation
06 Cursor Effects — Action wheel edge intelligence (test first)
07 Useful Plates — Combat Review spell encyclopedia
08 Useful Plates — Memory allocation profiling (conditional)

- Phase 1 visual iteration: owner reported that the first six-dot trail was effectively invisible. Extended the travel/arrival sequence to 1.35 s, using 18 fixed pairs of overlapping glow and bright core textures plus a head halo and landing ring, all from existing addon media. Tail persists briefly into arrival. Navigation, reduced-motion fallback and safety ownership remain unchanged. Added fixture assertions for visible trail, arrival, cleanup and allocation reuse. Native appearance pending.

- Phase 2: owner confirmed the stronger trail is visible in Retail and requested the next stage. Expanded the existing notification reward link to exact private title rows and cosmetic tiles, using the same renderer, achievement emblem and gold palette. Ordinary achievement navigation preserved. For multiple cosmetics, the first eligible item in existing catalogue order is revealed; no equip or award changes. Explicit simulated commands: `/duels transition title` (The Challenger), `/duels transition collection` (Frostfall). Sample can reveal a locked item without modifying eligibility. Actual page owner fixture extended; live visual and navigation verification pending. Rank, challenge, tournament and search routes remain deferred.
