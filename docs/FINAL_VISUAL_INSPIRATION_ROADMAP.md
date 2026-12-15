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

04 LootComets — Connected Interface (all reward trails and related arrival/highlight expansion): **SCRAPPED by owner after implementation, December 15.** Restore the complete runtime and test tree to pre-feature commit 712622152e614060a950693eec3ff3f54081cbf8. Remove the renderer, reward/rank destination adapters, temporary transition commands, new localization entries, diagnostics hooks and feature-specific fixtures. No new SavedVariables or progression records were introduced. Achievement trail was visually confirmed in Retail; title/collection layering required a follow-up; rank animation was not observed by the owner. Dedicated mocked fixtures passed before removal; broad CI retained eight failing checks (47/55 at Phase 3, 46/54 in the earlier pre-feature run). These were not waived or repaired during removal. Feature remains in Git history only; no further trail stages planned.

**Approved future profile redesign constraint (not build authorization):** My Profile opens inside the main addon window, including private Titles/Collections; inspecting another player's profile opens a separate inspection window. Keep profile presentation independent of the window container. Do not redesign/move the existing profile as part of this rollback.

05 LootComets — Animation failure isolation: **IMPLEMENTED / UNTESTED IN GAME.** Owner authorized the recovered six improvement areas in a single update. Motion isolates Value, Loop and Watch callback errors including immediate/reduced paths, retires only the failed identity, protects owner cleanup and retains the idle driver contract. Existing diagnostics owns bounded, sanitized incidents; source/class and known owner are derived without retaining raw error payloads. Owner-specific cancellation added for countdown/edge, result, camera, Studio, notification, living surface, spectator intro, ceremony and Studio accent. Camera uses its existing guarded return path at most once after a fault; a repeat failure stops owned motor and reports restore failure rather than claiming success. No changes to gameplay, timing, media, preferences, or ranked protocol intended.

Evidence: local Lua 5.4 actual candidate Motion blob 2c6272ec3f2cedd0274e47a1e51c92e45e890a02 passed isolated retirement, healthy siblings, immediate/reduced/loop, cleanup, replacement, recovery, profiler, reporting and idle tests. Synthetic median per million trivial callback invocations: 24.782 ms direct, 56.579 ms protected (not WoW CPU/FPS). Full Lua 5.1 preflight, owner fixtures, camera regression and native Retail/Forever remain unverified. Pre-existing broad CI failures remain open. Direct rendering/event/timer calls outside Motion and unlabelled low-risk cosmetic reset paths are not claimed isolated. Exact final audit text from the previous chat was unavailable; recovered scope was re-audited against current source. Reference inspection: Polestar 0.4.5 Core/Init.lua, Core/Perf.lua, Theme/Anim.lua; LootComets 1.2 Comets.lua, Core.lua; EllesmereUI 9.9.6 FramePool.lua. Independent implementation; no reference code/assets copied.

Remaining IDEA entries:
06 Cursor Effects — Action wheel edge intelligence (test first)
07 Useful Plates — Combat Review spell encyclopedia
08 Useful Plates — Memory allocation profiling (conditional)
