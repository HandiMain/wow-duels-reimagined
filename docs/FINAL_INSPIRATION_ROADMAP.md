# Duels Reimagined — Final curated inspiration roadmap

Revised 2026-12-07 at the owner's request. **Seven recommendations, no quota per addon.** This replaces the 220-candidate active queue. The earlier survey, original descriptions, immutable F/source IDs, authorization and rejection history are preserved at [the archived Git revision](https://github.com/HandiMain/wow-duels-reimagined/blob/36b2adb6da86edef5d062e6d95fc39294c95e223/docs/FINAL_INSPIRATION_ROADMAP.md). The archive is not an active backlog. No runtime, asset, version, settings or release changes in this revision.

## Resume here

**Active reference: ForeverCCG. Next recommendation: R07 — Interactive first-duel practice (CC08 / F109 + CC10 / F110 + CC11 / F111).** R01, R04–R06 skipped; R02–R03 automated pass, owner advanced, live verification pending. Remaining recommendations are IDEA / UNDECIDED, not concept or build approval. Review one at a time; update this pointer after each explicit decision. Each retained item must still survive a focused Polestar-first/current-owner check immediately before design and implementation. If new evidence shows duplication, infeasibility or no meaningful benefit, remove the proposal instead of presenting it merely to fill a list. Preserve its disposition in the decision log; do not silently renumber retained IDs.

## What qualifies

- A clear benefit to real dueling, competitive results, tournament participation, review or usability of an existing DR feature. A concrete gap in current source or a measurable performance concern; no feature for its own sake.
- No second range engine, equipment manager, talent recommender, world-PvP radar, global navigation suite, card game, duplicate diagnostics or notification engines. No resurrection of rejected ideas under new names. Do not copy reference code/assets as-is.
- Prefer fewer changes with high player value. Cosmetic work must have an identifiable current visual/useability problem. No speculative counters, animations, settings or new pages.
- Keep existing release verification register and the planned private multiplayer evidence separate; passing simulations never establishes live compatibility.
- One feature at a time: IDEA → CONCEPT APPROVED when needed → BUILD AUTHORIZED → IMPLEMENTED/UNTESTED → verified when evidence exists. Owner's "build it" means actual implementation of that approved scope on develop, not another written plan. Finish/refine current idea, test, obtain acceptance, remove temporary fixtures/commands, then advance. For directly visible features test naturally; temporary isolated preview only for inaccessible states, a second player or rare events. Technical changes use offline/diagnostic tests. Keep offline regression fixtures for retained production behavior; never fake real records or reset player data.
- Explain each idea briefly: what it does, why it is worth doing, important limitation, recommendation. Offer further refinements only when they materially improve the idea. Major UI requires an approved realistic in-game concept before implementation.

## Curated queue (grouped by originating addon)

| Order | Stable ID | Original source IDs | Recommendation | Status |
|---:|---|---|---|---|
| 1 | R01 | DN07 / F044 | Combat Review recording summary | SKIP |
| 2 | R02 | OV01 / F008 + OV09 / F059 + OV04 / F054 | Responsive leaderboard search | AUTOMATED PASS; LIVE PENDING |
| 3 | R03 | WS13 / F071 + WS14 / F072 | Keep tournament notifications current | AUTOMATED PASS; LIVE PENDING |
| 4 | R04 | WP06 / F080 + WP07 / F081 | Wrong-target reminder during duels | SKIP |
| 5 | R05 | WY01 / F010 + WY13 / F092 | Protect existing waypoints | SKIP |
| 6 | R06 | LU10 / F105 | Actual-size Studio previews | SKIP |
| 7 | R07 | CC08 / F109 + CC10 / F110 + CC11 / F111 | Interactive first-duel practice | IDEA |

### DeathNote — R01: Combat Review recording summary

**Why:** Players should immediately understand why context or damage information is unavailable instead of assuming they did something wrong or that the recorder is broken.
- Reference: DeathNote/Attribution.lua 183–196 and 235–268 distinguishes evidence source and uncertain outcomes. DeathNote uses death-specific observations; do not import suspect attribution into ordinary duels.
- Actual DR gap: Core/CombatRecorder.lua 268, 424–451, 578–579 preserves restricted/unavailable/omitted counters, and UI/CombatReviewDashboard.lua 440–445, 967–977 shows individual gaps, but its result header reports time and observed activations without a unified recording status. UI/CombatReviewMetrics and the existing S24 research remain authoritative for damage-meter availability.
- Show a compact, readable recording summary within current review, distinguishing recorded spell events, observed health/resource context, available native meter data and missing/restricted data. Detailed reasons only when actually retained; no coverage percentage without a valid denominator. Older or partial records remain honest. No new recorder, no claimed damage from cast counts, no extra data collection.
- Test existing real records and isolated partial/empty/restricted fixtures on both clients; no synthetic history rows saved. **Recommended:** meaningful clarity using data we already collect.

### Overlord — R02: Responsive leaderboard search

**Why:** A competitive ladder should remain responsive as the community grows.
- Reference: Overlord/LeaderboardSearch.lua 47–126 cancels stale jobs, uses immutable input references and bounded slices (up to 256 rows / approximately 0.4 ms). Polestar/Core/Search.lua 406–498 bounds results and delays subtitle work.
- Actual DR gap: UI/CompetitiveUI.lua 943–1005 already has player/realm search, sorting, bounded scrolling and pinned standing. Core/CompetitiveStorage.lua 1034–1064 scans the entire sorted list for every page/query and sorts lazily. Do not replace ranking, duplicate search or invent a large population.
- First measure actual cost against isolated large valid fixtures and rapid edits/season/sort changes. Improve only demonstrated bottlenecks: reuse normalized search index/result snapshot within existing view owner, cancel obsolete work, retain deterministic ordering and existing scroll. If useful, show actual known-ranked/matching count already returned by that owner, never global population or global completeness. No unconditional extra timers; no fresh network probes.
- Test exact query/order/position parity, rapid typing, hide/reopen, updated ledger, unknown names, both clients; record before/after cost. **Recommended:** performance work on a core competitive feature, benchmark gate before edits.

### WarEffortScout — R03: Keep tournament notifications current

**Why:** Never tell a player their match is ready after that match has already ended or their assignment changed.
- Reference: WarEffortScout/Alerts.lua 26–60, 255–307 gates alerts on current relevance and quiet state. Polestar/Nav/Alerts.lua 288–295 renders current countdown context.
- Actual DR gap: UI/Notifications.lua 550–640 already pauses and resumes cards through combat and result presentation; 810–883 builds tournament notices from event/match state, but the queue eligibility check does not revalidate the current assignment before showing a postponed production ready notice. Existing event cleanup and warning lifecycle should remain.
- Recheck event, match, assignment and meaningful deadline against TournamentSession's current projection at display/resume; drop superseded ready notices, keep permanent achievement and critical warnings as appropriate. Reuse same queue; no new notification types, settings, transport or blanket suppression.
- Test real roster/assignment transitions when possible, otherwise isolated mock scenarios while blocked and released. Ensure relevant notices still arrive once. **Recommended:** concrete competitive UX correctness.

### weizPVP — R04: Wrong-target reminder during duels

**Why:** Losing or changing targets during a fight can make the opponent's health display unavailable; a quiet cue helps explain why.
- Reference: weizPVP/Addons/Crosshair/Crosshair.lua 294–374, 473–489 validates target and handles plate/target changes. Do not adopt its hostile-player tracking, range or world markers.
- Actual DR gap: UI/DuelHUD.lua 127–132, 471–504, 906–915, 1157–1183 already locks the displayed opponent identity and safely resolves target/focus/mouseover. The unavailable health label doesn't distinguish a different selected target from restricted health.
- Use only a readable GUID comparison to show a compact "Different target" or "Opponent not targeted" cue in the existing opponent area during an ordinary active duel; omit it when identity cannot be safely determined. Do not hide correct focus-derived health, add a range engine, draw nameplate markers, target automatically, or change challenge logic. Keep no separate option unless user requests it.
- Test target opponent → pet/other player → clear target → opponent, readable focus, restricted identity, fold/hide and result. **Recommended:** small, practical duel-specific clarity; reject if the existing display already feels clear in live test.

### WaypointUI — R05: Protect existing waypoints

**Why:** A tournament meeting point should not accidentally overwrite navigation that a player is already using.
- Reference: WaypointUI/Code/Navigation/Navigation_WorldMap.lua 69–146 snapshots and compares user waypoints before restoring. Polestar/Nav/Pins.lua 326–334 removes only its own map layer.
- Actual DR gap: UI/TournamentMeetingMap.lua 238–262 already offers an explicit Set Waypoint action; it calls native SetUserWaypoint directly without checking an existing destination or confirming a different one.
- Detect a readable existing native user waypoint; if different, confirm replacement once, provide Cancel and existing Copy Coordinates alternative. If state is unreadable, avoid claiming there is no waypoint and preserve the safe alternative. Do not auto-replace, clear on close, restore a stale point, manipulate external addon routes or add navigation.
- Test no existing pin, same pin, different pin/cancel/confirm, unavailable API, close/Escape, combat and both clients. **Recommended:** clear quality-of-life safety improvement.

### Lueur — R06: Actual-size Studio previews

**Why:** A scaled-down preview can hide how large or obstructive a countdown, result or notification really looks in game.
- Reference: Lueur/Preview.lua 103–138 fits its model against game-size proportions; 240–286 stops preview with its owner. Polestar_Options/UI/Preview.lua separates sandbox and real presentation ownership; Polestar/UI/Toasts.lua 199–206 avoids repainting hidden sandboxes.
- Actual DR gap: UI/OptionsPreview.lua 230–255 always scales embedded scenes to fit the preview viewport; 343–361 and 435–439 expose a world action only for detached compass positioning. Existing Edit Mode and effect preview owners must be reviewed before design; do not duplicate any already implemented actual-size route.
- One useful Studio action to preview the selected supported visual at its real configured size/anchor with existing renderers; safe out of combat and ordinary duel, no new gameplay actions, no fake unlock or rating. Reuse current preview/effect exclusivity and cleanup. Cancel, Escape, combat, hiding Studio or changing effect stops it. No extra permanent screen or settings submenu.
- Test at multiple UI scales, Reduced Motion, cancellation, combat and no unintended sound/visual after closing. **Recommended:** meaningful visual tuning usability, subject to no duplicate route.

### ForeverCCG — R07: Interactive first-duel practice

**Why:** The first-time Handbook currently explains Ranked, Unranked and invitations in writing. A short interactive example could make those choices easier for a new player.
- Reference: ForeverCCG/UI/Tutorial.lua 55–81, 153–176, 201–214 advances on explicit actions and isolates temporary preferences. Polestar_Options/UI/Preview.lua is the standing isolated-preview reference.
- Actual DR gap: UI/Handbook.lua 114–145 renders text/art, steps and page navigation; UI/HandbookContent.lua 29–55 explains modes and agreement. UI/OptionsPreview.lua already has a full visual duel flow; reuse applicable presentation rather than adding another flow engine.
- One optional short "Try a practice challenge" lesson within Handbook: select Unranked or Ranked in a clearly simulated demonstration, see why mutual acceptance matters, and finish/skip. Use actual visual controls only where safely reusable as inactive projections; no real duel, invite, saved preference, progression, score, or requirement to complete tutorial. No quiz or forced onboarding. Permanent approved educational illustration is separate from removable developer testing.
- Test skip/close/combat, first-run flow, no requests/data writes, localization, both clients. **Recommended:** direct onboarding benefit if concept remains short.

## Exclusions and evidence

All original entries not mapped into R01–R07 are removed from the active queue. No forced recommendations for GoodRange, MetaCodex, Outfitter or ForeverLootSparkles. GoodRange GR01 SCRAPPED and removed, GR02–20 SKIP, MetaCodex MC01–20 SKIP and OF01–04 SKIP preserved in archive. OF05 and all other non-retained undecided entries are pruned by design review, not falsely recorded as individually owner-approved skips. Keep old IDs only for traceability. The list is deliberately short; do not re-expand it to a target count.

Source inspection: current archived references were reopened from the supplied ZIPs. Polestar first: Core/Compat.lua 295–328; Core/Perf.lua 118–126, 201–204; Core/Search.lua 406–498; Nav/Pins.lua 326–334; Nav/Alerts.lua 288–295; UI/Toasts.lua 199–206; Polestar_Options/UI/Preview.lua 94–134. Selected secondary files and current DR owner lines are listed per retained item above. Outfitter/OutfitterEquipment.lua 807–819 and OutfitterInventory.lua 835–865 concern equipment update/cache ownership, not a new duel feature; current LoadoutEvolution already handles comparable observed ranks and item modification detail. ForeverLootSparkles/ForeverLootSparkles.lua 48–56, 114–122 concerns graphics application; CreatorTooltip.lua 16–56 concerns tooltip hooks/cleanup. Current PlayerDuelTooltip.lua 143–198 already validates identity and cancels pending work on clear/hide. No extra graphics/CVar writes or reward glitter recommended. Skipped GoodRange and MetaCodex not re-proposed or resurveyed unnecessarily. This is a source-grounded prioritization pass, not an exhaustive audit, live API certification, or proof of a performance regression.

Release-critical issues (evidence contradiction, peer convergence, privacy, compatibility, retention, graphics/tooltip lifecycle, protocol stress, interruption/reload and actual two-account behavior) remain in the existing [release verification register](RELEASE_VERIFICATION.md), not inflated into standalone feature ideas. Reconcile remaining cases during release audit; do not declare them passed. Existing S24 meter research and December 15 peer testing remain separate.

## Decision log

2026-12-07 — Owner requested a full restart of the recommendation queue with unsuitable ideas removed. Archived previous roadmap at 36b2adb6da86edef5d062e6d95fc39294c95e223. Current list contains seven recommendations across seven reference addons; 220 original candidates condensed into seven actionable recommendations; all other standalone entries retired or absorbed. No code changed, no build authorized, no tests run for this documentation change.

2026-12-07 — Owner skipped R01: existing Combat Review already explains missing information; improve explanations only if live testing establishes a real clarity problem. No runtime change. Next R02.

2026-12-07 — Owner authorized R02. Polestar/Core/Search.lua 406–498 and Core/Perf.lua 118–128 reopened first; Overlord/LeaderboardSearch.lua 47–126 next; DR CompetitiveStorage.BuildCompetitiveView, CompetitiveUI and CompetitivePreview inspected. Isolated LuaTeX benchmark of the Board/Leaderboard loop using 3,000 synthetic view rows: empty 0.873 → 0.072 ms/page, repeated filter 1.907 → 0.068 ms/page, changing query 1.765 → 1.753 ms/page. Not actual WoW frame timings. Implemented direct empty-query slicing and one cached filter ordering per season on the existing snapshot; clear on empty query. No async timers, new settings, UI, ranking or persistence changes. Added offline actual read-model parity/benchmark to existing preflight; exact-build CI and live verification outstanding. Regenerated competitive manifest because storage is a covered file; both peers must use matching updated build. Keep R02 current until approval; no temporary runtime test command/data.

2026-12-07 — R02 exact commit `43d606038551c3ea7ed4ed9a457dfe92d9182a21` [workflow 47878701351](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/47878701351), job 146837244515 completed success: 53/53 preflight checks passed. Actual production read-model fixture: 2824 ranked display rows, repeated filter Forever 1.502 → 0.038 ms/page, Retail 1.506 → 0.038; exact parity, ties, isolation, invalid query and snapshot/season invalidation PASS. Owner requested next idea; no live observation claimed. No temporary commands or fake runtime data to remove. R03 source recheck: Polestar/Nav/Alerts.lua 353–368 checks current travel state after combat gate, Polestar/UI/Toasts.lua 199–206 defers hidden repaint; WarEffortScout/Shared/Toast.lua 250–279 holds nonurgent notifications during combat and permits queued removal, Alerts.lua 255–299 checks live relevance. DR UI/Notifications.lua 550–640 and 810–883, Core/TournamentSession.lua 952–1012 show readiness projection and queue paths; stale production ready messages are a concrete potential issue, not a confirmed live reproduction.

2026-12-07 — Owner authorized R03. Polestar/Nav/Alerts.lua 355–389 and UI/Toasts.lua 199–206 reopened before WarEffortScout/Shared/Toast.lua 250–286 and Alerts.lua 255–307. Existing NotificationContent/Notifications queue and TournamentSession projection reviewed with DuelHUD switch caller. Added exact existing seat-session identity to the read-only projection; production match-ready messages carry event + assignment identity, are pruned on progress or queue pump (including current and held), and valid ones survive temporary combat HUD suspension. No new timers, transport, scoring, settings, art, or SavedVariables; other notices keep existing behavior. Added isolated runtime regression cases to existing notification harness, no in-game fake data or commands. Exact-build CI and real tournament tests outstanding; R03 remains current.

2026-12-07 — R03 exact-build `ffa4f590d1e9aa1a911e97b49399e2011844e172` [workflow 47880925540](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/47880925540), job 146845095390: compiler and regression preflight completed success, 53/53; match-ready freshness fixture passed. Owner advanced; no live observation claimed. No temporary commands or fake runtime data to remove. R04 reference recheck: Polestar/UI/NameTargets.lua 1–79 uses explicit user action and combat gating; weizPVP/Addons/Crosshair/Crosshair.lua 295–369, 427–441, 487–489 reacts to target/nameplate events. Current DuelHUD.lua 115–132, 471–504, 901–960 already resolves opponent through target/focus/mouseover and falls back to Unavailable. R04 must be presentation-only, no extra targeting or nameplate hooks.

2026-12-07 — Owner skipped R04: players focus on combat, not the Duel Widget. Avoid extra live-combat cues unless they deliver substantial player value. No runtime change. Next R05.

2026-12-07 — Owner skipped R05. Existing explicit Set Waypoint action retained; no additional confirmation. No runtime change. Next R06.

2026-12-07 — Owner skipped R06: existing Edit Mode already provides actual-size previews. No runtime change. Next R07, last curated candidate.
