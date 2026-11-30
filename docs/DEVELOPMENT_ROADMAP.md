# Duels Reimagined — Decision Roadmap

Established 2026-11-30. This is the durable, ordered backlog for the next development cycle on `develop`. It preserves all 34 candidates from the consolidated reference-addon brainstorm. **No candidate is approved to build merely by appearing here.**

## Resume here

- Current candidate: **R03 — Duel Preparation** (PROCEED; IMPLEMENTED-UNTESTED, awaiting automated checks).
- Completed decisions: **2 / 34**. R01 development complete (automated pass and user visual approval); R02 skipped; R03 selected for design; 31 candidates remain undecided. Live boundary accuracy remains a release-verification gate.
- Last automated implementation checkpoint: `5a2272ef5717342c6d20fbb0a35a139100072c51`, GitHub Actions [46432781599](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/46432781599), success, 348 Python tests and runtime workflow passed. Public profile's separate frozen checkpoint remains `40e8abc`.
- Public Duelist Profiles is frozen at that private-test checkpoint. No general activation; multiplayer verification remains scheduled for December 15, 2026. Do not reopen this subsystem without user authorization.
- Academy is currently deferred/hidden, not deleted. All Academy-specific ideas are last in this queue. Earlier gameplay candidates must not silently activate it.
- This is a decision queue, not a promise to implement everything or to finish all work before December 15. Real multiplayer testing is deferred to that date; automated tests continue during development. If a candidate requires live evidence, record that gate rather than claiming verification.

## How to use this roadmap

At the start of **every new chat or resumed development session**, read this file from the current `develop` branch, then the relevant subsystem source, [Project guide](PROJECT_GUIDE.md) and [Release verification register](RELEASE_VERIFICATION.md). The file, not recollection or an old chat, is the authoritative queue. Keep IDs stable. Never remove a skipped or deferred item; record its disposition and reason. Append newly proposed ideas only after user agreement.

1. Discuss only the current candidate. Inspect relevant Polestar source first, then the applicable references and existing addon owners. Verify feasibility for both clients, permissions, player value, cost and overlap. Present a short recommendation and limitations.
2. Ask the user to decide: proceed, skip, or defer. If declined/deferred, record the reason, then advance. If proceeding, establish scope and obtain concept approval (realistic in-game image for major visual work), then explicit build authorization. A positive idea decision is not build authorization.
3. Implement only authorized scope on develop. Preserve approved interfaces, centralized Options/Settings, one owner per responsibility, existing competitive activation gates and data separation. Run relevant syntax, TOC, runtime, static and regression checks.
4. Update this file's decision and evidence entry in the same focused development cycle. A failed automated gate blocks advancing on an affected subsystem until corrected/re-audited. Record live tests that remain outstanding in RELEASE_VERIFICATION.md; do not claim that mocks verify live play. Once the authorized scope is built and its available automated checks pass, advance to the next undecided item unless the user asks otherwise.
5. On explicit user instruction, revise ordering without renumbering IDs. Maintain the current candidate and completed-decision count at the top. Do not perform a full batch build.

Decision values: UNDECIDED / PROCEED / SKIP / DEFER. Development states: IDEA / CONCEPT APPROVED / BUILD AUTHORIZED / IMPLEMENTED-UNTESTED / AUTOMATED PASS / SOLO IN-GAME VERIFIED / MULTIPLAYER VERIFIED. SKIP and DEFER are decisions, not implementation statuses. A completed decision is SKIP, DEFER, or an approved item with its agreed development checkpoint and evidence recorded; outstanding live checks stay visible.

## Ordered candidates

R IDs define the new execution order. Original numbers preserve traceability to the 34-item brainstorm. Every row begins UNDECIDED / IDEA. References are leads from prior review, not new compatibility or license verification.

### A — Duel gameplay and quality of life

| Roadmap ID | Original idea | Candidate | Reference leads | Scope / decision constraint | Decision | Status |
|---|---:|---|---|---|---|---|
| R01 | 1 | Duel Boundary Assistant | Counterclock; DuelingRange; Polestar | Approved bronze compass attached to existing Duel Widget, segmented green/amber/red dial, smooth directional needle, estimated distance, animated glow/pulses, minimap boundary ring, optional restrained screen-edge warning and sound. Shared estimates and native warnings; central Options and reduced-motion behavior. No separate radar or terrain overlay. | PROCEED | AUTOMATED PASS |
| R02 | 2 | Duel Time Limit | DuelingRange | Skipped by user decision: existing elapsed timer is sufficient; no authoritative duel time limit established. | SKIP | IDEA |
| R03 | 3 | Duel Preparation | Polestar; ClassReminders 3.0.7 (Retail); ArenaCore; MetaCodex; Counterclock (Forever context) | Optional compact personal pre-duel warnings, known spell/spec/talent gating, independent client rules and unknown-state suppression; no blocking or automated buffing. | PROCEED | IMPLEMENTED-UNTESTED |
| R04 | 4 | Quick Rematch | Existing duel/result workflow | One explicit native challenge action for the same verified opponent; preserve duel intent, eligibility and combat gates. | UNDECIDED | IDEA |
| R05 | 5 | Duel Series | Existing tournament and duel workflow | Optional agreed Best of 3/5/7 with scoreboard; reuse detector, no independent ranking engine. Real peer tests required. | UNDECIDED | IDEA |
| R06 | 6 | Recent Ability Timeline | TrufiGCD; Counterclock; EnemyCast | Optional bounded spell icon strip; use readable observed events, reuse recorder machinery without re-enabling Academy. | UNDECIDED | IDEA |
| R07 | 7 | Opponent Cooldown Tracker | Counterclock; ArenaCoachTBC | Only permitted observed or explicitly manual timers; label estimates, no hidden-data inference or restriction bypass. Consider skipping specialist duplication. | UNDECIDED | IDEA |
| R08 | 8 | Diminishing Returns Tracker | Counterclock; ArenaCoachTBC | Start with own readable CC events; opponent estimates only if independently supported; verify client-specific DR rules. | UNDECIDED | IDEA |

### B — Personal statistics and convenience

| Roadmap ID | Original idea | Candidate | Reference leads | Scope / decision constraint | Decision | Status |
|---|---:|---|---|---|---|---|
| R09 | 17 | Personal Opponent Notes | SKTools | Private, bounded notes keyed to existing opponent identity; no automatic publication. | UNDECIDED | IDEA |
| R10 | 18 | Advanced Personal Insights | P2G documented feature categories; existing records | Extend existing statistics with genuinely available evidence; no new tracking owner. Defer ability metrics if Academy recorder remains off. | UNDECIDED | IDEA |
| R11 | 19 | Duelist Wrapped | Existing history and statistics | Monthly/seasonal summaries from existing records; no fabricated milestones or dates. | UNDECIDED | IDEA |
| R12 | 20 | Duel Hotspots | Polestar navigation | Curated, client-appropriate practice locations; own recorded locations only if explicitly supported and approved. No fabricated live activity. | UNDECIDED | IDEA |
| R13 | 21 | Personal Data Export | ArenaCoachTBC ReplayReport; ErrorReporter | Explicit, bounded personal report export with optional anonymization; no competitive data export by default. | UNDECIDED | IDEA |

### C — Engineering and interface polish

| Roadmap ID | Original idea | Candidate | Reference leads | Scope / decision constraint | Decision | Status |
|---|---:|---|---|---|---|---|
| R14 | 22 | Advanced Performance Inspector | Polestar; ArenaCore | Opt-in bounded per-owner/event profiling using Diagnostics; no permanent instrumentation. | UNDECIDED | IDEA |
| R15 | 23 | Settings Backup and Recovery | Polestar; ArenaCore | Versioned validated interface preferences, preview and undo; exclude progression, peer data and consent. | UNDECIDED | IDEA |
| R16 | 24 | Intelligent Feature Sleeping | MiniAuras; TellMeWhen | Audit inactive optional modules; preserve essential detection, lifecycle and storage contracts. | UNDECIDED | IDEA |
| R17 | 25 | True Load-on-Demand Modules | MetaCodex | Evaluate independently loadable heavy modules; avoid destabilizing TOC or shared ownership. Academy can be a later candidate. | UNDECIDED | IDEA |
| R18 | 26 | Unified Visual Preview Mode | MiniAuras | Coordinate existing visual samples and cleanup through Options/Edit Mode; no real records. | UNDECIDED | IDEA |
| R19 | 27 | Event Subscription Cleanup Audit | ArenaCoachTBC; MiniAuras | Inspect event and timer lifetimes; share audit evidence with idea 24 but retain separate decisions. | UNDECIDED | IDEA |
| R20 | 28 | Repeatable Combat Simulation Scenarios | ArenaCoachTBC | Extend existing isolated simulation fixtures, deterministic regression cases, no real data or peer sends. | UNDECIDED | IDEA |
| R21 | 29 | Privacy-Conscious Diagnostic Reports | ArenaCoachTBC; Polestar | Review report sanitization, explicit export and error handling; extend existing Diagnostics. | UNDECIDED | IDEA |
| R22 | 30 | Localization Support | ArenaCoachTBC | Assess central strings and client localization, especially native duel event detection; preserve default language. | UNDECIDED | IDEA |
| R23 | 31 | Interface Presets | Polestar; EllesmereUI | Optional Minimal/Competitive/Cinematic/Streamer presets of existing preferences; no consent or data changes. Depends on safe settings apply/restore. | UNDECIDED | IDEA |

### D — Fun and optional extras

| Roadmap ID | Original idea | Candidate | Reference leads | Scope / decision constraint | Decision | Status |
|---|---:|---|---|---|---|---|
| R24 | 32 | Training Grounds | Polestar Arcade | Optional reaction, memory and timing minigames; unrelated to competitive achievements. | UNDECIDED | IDEA |
| R25 | 33 | Broadcast Mode | ArenaLive Spectator | Extend existing tournament/series presentation for streamers; no invented spectator or remote stats. Series integration conditional on idea 5. | UNDECIDED | IDEA |
| R26 | 34 | Custom Duel Announcer | Counterclock; ArenaCoachTBC | Optional announcements through existing audio and Notifications owners, accessible controls and restrained defaults. | UNDECIDED | IDEA |

### E — Duelist Academy (last major feature)

| Roadmap ID | Original idea | Candidate | Reference leads | Scope / decision constraint | Decision | Status |
|---|---:|---|---|---|---|---|
| R27 | 9 | Ability Encyclopedia | Counterclock; ArenaCoachTBC | Separate versioned Retail/Forever knowledge, current verified spells, talents, cooldowns and CC; no treating old TBC data as current. | UNDECIDED | IDEA |
| R28 | 10 | Talent Inspection | Counterclock | Native inspect only, exact identity and client support, explicit unavailable state; no peer claims. | UNDECIDED | IDEA |
| R29 | 11 | Matchup Strategies | ArenaCoachTBC; Counterclock | Original accurate specialization-specific guides, independently reviewed sources and patch applicability. | UNDECIDED | IDEA |
| R30 | 12 | Interactive Lessons | ArenaCoachTBC | Isolated scenarios, evidence-based answers and explanations, no fake real progression. | UNDECIDED | IDEA |
| R31 | 13 | Opponent Tendencies | ArenaCoachTBC | Only supported observed encounters, sample counts and uncertainty; avoid predictive certainty. | UNDECIDED | IDEA |
| R32 | 14 | Advanced Duel Review | ArenaCoachTBC; existing CombatRecorder/CombatReviewUI | Reuse deferred recorder and timeline; review readable facts, not inferred hidden casts or mistakes. | UNDECIDED | IDEA |
| R33 | 15 | Combat Knowledge Indicators | Existing probe/recorder; ArenaCoachTBC | Shared observed/estimated/manual/unavailable labeling; not a new tracking engine. | UNDECIDED | IDEA |
| R34 | 16 | Training Recommendations | ArenaCoachTBC; existing history | Suggest relevant lessons from verified history and reviewed knowledge; no universal skill score. | UNDECIDED | IDEA |

## Existing completion obligations (not new candidates)

These are not included in the 34 decisions and must not disappear during feature discussions. Review as part of the finishing/polishing cycle; no new authorization is implied.

- Three outstanding challenge cosmetic rewards: Forged in Battle background, Eternal Champion animated background, Legendary Triumph victory effect. Deferred after image-generation blockers; retain unlock conditions. Revisit only with user approval.
- Keep public profiles frozen until the agreed real peer tests. Follow PROFILE01–PROFILE06 in the release register.
- Reconcile known outstanding War Games, tournament, ranking, UI, Options and diagnostics checks with the release register and actual implementation; do not assume earlier chat notes are current.
- After the non-Academy decisions, do a focused completeness and consistency review before committing to the Academy scope. Academy stays the last major feature. Then final visual/player-experience/engineering polish and actual verification are release gates, not new feature proposals.
- Keep December 15 testing milestone independent of the idea queue. Passing automation or the date arriving does not authorize public networking, ranking activation, release, or merging main.

## Reference and rights guardrails

Polestar first; then applicable EllesmereUI, Horizon Suite, BurstFX, specialist addons supplied by the user. Prior reviews identified Counterclock MIT notice, ArenaCoachTBC MIT declaration without standalone license, DuelingRange without explicit reuse license, and P2G PvP's restrictive terms. Recheck actual archive terms and any author permission before adapting implementation or assets. P2G is a feature-category reference only unless written permission is obtained. Don't copy source or distinctive artwork by default. Historical game data is a lead, not current verified rules. No bypass of hidden/secret data, no fabricated evidence or hidden automation.

## Decision and evidence log

Append a dated entry for every decision or change in status; preserve previous entries.

| Date | ID | Decision / status | Approved scope or reason | Commit / test evidence | Remaining work |
|---|---|---|---|---|---|
| 2026-11-30 | — | Roadmap established | All 34 ideas retained, Academy last; no individual build approved. | Public profile checkpoint 40e8abc, CI 46407767343 PASS | Discuss R01. |
| 2026-11-30 | R01 | PROCEED / IDEA | User likes the boundary assistant and explicitly requests a minimap ring; asked whether an actual terrain circle is feasible. Polestar Nav/Arrow.lua, DuelingRange Minimap.lua and Position.lua, Counterclock Core.lua 1155–1180 inspected. Historical Blizzard AVR restriction (https://www.bluetracker.gg/wow/topic/eu-en/13517553877-avr-smashed-in-335/); no supported modern terrain projection established for either client. Do not promise or build ground overlay. | Design-only research; no implementation or live tests | Realistic visual concept, exact scope and separate build authorization. |
| 2026-11-30 | R01 | PROCEED / CONCEPT APPROVED | User approved revised concept over actual Darkshore screenshot: circular ornate bronze compass attached to right side of existing Duel Widget, matching metallic corners, segmented green/amber/red arc, rotating gold needle and distance plaque; gold minimap boundary ring; restrained screen-edge warning. User explicitly wants smooth motion, animation and flashing. Use short warning pulses rather than strobing; honor Reduce Motion. Concept shows idle widget only for illustration: actual guidance should be duel-scoped, not present while questing. Keep existing HUD controls and positions intact; estimates labeled, native events authoritative. | Visual approval only; no code or live tests | Before build: inspect relevant reference source/API and HUD lifecycle; define attachment behavior in expanded/folded/tournament states, fallback when position unavailable, settings and tests; obtain explicit build authorization. |
| 2026-11-30 | R01 | BUILD AUTHORIZED / IMPLEMENTED-UNTESTED | Explicit user authorization. First implementation: duel-scoped shared local estimate, attached compass, bounded minimap ring, restrained pulses, explicit sample preview, five central toggles and three visual sliders. Original procedural bronze artwork; concept match not verified. No terrain overlay, peer traffic, ranked or history changes. | See matching commit and CI; actual game behavior unverified | Verify both clients, calibration and visual match; finish necessary refinements before advancing. |
| 2026-11-30 | R01 | IMPLEMENTED-UNTESTED / visual refinement | User's in-game preview screenshot confirms attached compass fits; requests higher-quality Polestar-inspired needle. Original 256px beveled body and separate metallic specular overlay; same rotation, state colours, layout and minimap marker. Polestar Nav/Arrow.lua and arrow textures reviewed; no copied assets. Prior CI 46419957430 passed syntax and boundary runtime, failed three stale Options card-count assertions; update exact count and require Boundary Assistant card. | Matching new CI pending | Visual confirmation and full automated gate; live radius/direction accuracy remains unverified. |
| 2026-11-30 | R01 | IMPLEMENTED-UNTESTED / customization refinement | User confirmed improved arrow appearance and requested independent position, SharedMedia sound selector and sound preview, and minimap sample. Separate compass visibility from attachment; drag detached compass during 30-second explicit sample, save normalized coordinates through Settings, reset position, reattach without erasing. Preview ring is labeled and geographic APIs are not used; live input remains click-through. Central audio owner, exact registered sound names, explicit five-second bounded sound preview/playback. No other feature changed. | Prior needle update dedc002 CI 46420907184 PASS (347 Python tests); matching new CI pending | Verify saved position/reload, reattach, map preview on actual minimap, sound selection and playback; real duel tests still outstanding. |
| 2026-11-30 | R01 | BUILD AUTHORIZED / IMPLEMENTED-UNTESTED | User approved combined smart-compass refinements except alternate styles. Existing bronze design retained. Yards/meters display-only; center/edge/both; dynamic 24-segment gauge; outward-speed prediction, native return confirmation, estimated radial return with 8-yard margin, adaptive visibility, independent named colors and accessible palette, opacity/responsiveness/glow/thickness, selectable preview scenarios. No new location sampling owner or persisted duel coordinates. Polestar Nav/Arrow.lua and ArrowOptions.lua, DuelingRange Position/Minimap and Counterclock reviewed; original gauge artwork. | Prior customization bb96328 CI 46423381969 success; new matching CI pending | Multi-crossing center fitting deferred until real observations (December 15); live behavior and visuals unverified. |
| 2026-11-30 | R01 | PROCEED / AUTOMATED PASS — development complete | User reports the arrow works really well and declares it complete. User visual approval recorded; not proof of actual live duel boundary accuracy. | 5a2272e; CI 46432781599 success; 348 Python tests; boundary model/lifecycle, prediction/distance and renderer mocks pass | Keep BOUNDARY01–05 real-client checks and advanced center calibration deferred until observations. Advance to R02. |
| 2026-11-30 | R02 | SKIP / IDEA | User explicitly chose to skip. Existing elapsed timer is sufficient; no verified client time limit warrants additional functionality. | Documentation only; no implementation | Advance to R03 — Duel Preparation. |
| 2026-11-30 | R03 | PROCEED / IDEA | User likes preparation warnings and supplied ClassReminders_3.0.7.zip (Retail). Inspected Polestar Core/Compat.lua 38–51 and Core/Engine.lua 14305–14317; ClassReminders TOC, Reminders.lua 477–529, 737–775, Events.lua 862–956, GearRepair.lua 202–257, Pets/Reminders.lua 609–667; ArenaCore BuffReminder.lua 232–312, 393–434; MetaCodex Remind.lua 37–85; Counterclock Core.lua 996–1002 (Forever talent API probe only). Adopt context gates, lowest readable durability, tri-state aura presence, relevant aura caching and pet applicability. Retail rules are not Forever rules; verify spell ranks, talent eligibility and supported API separately. No dependency or copied code/assets authorized. Existing Client.lua identifies client but does not establish optional API availability. | Reference review and user idea approval only | Visual concept, scope and explicit build authorization next; no gameplay code changed. |
| 2026-11-30 | R03 | CONCEPT APPROVED / BUILD AUTHORIZED / IMPLEMENTED-UNTESTED | User approved screenshot-based integrated preparation panel, smooth transitions and no sounds; requested clickable missing-spell warnings and explicitly authorized build. First pass: health <90%, mana <80% for mana users, durability <25%, per-client learned self-buff/form seed rules, Retail poison-choice advisories, Forever temporary main-hand enhancement advisory, applicable pet readiness/revive. Each check has a central toggle. Manual check, silent sample preview, shared HUD resize and observed resolution feedback. Protected actions use separate UIParent secure overlays, native combat-state disarm, no protected anchors on the HUD; previews cannot cast. Polestar Nav/Prompts.lua 253–285, 350–410, Core/Compat.lua 1194–1254, Core/Engine.lua 14302–14320; ClassReminders 3.0.7 Data.lua 584–844, 980–987, Frames.lua 1080–1250 and GearRepair.lua 202–250; Counterclock Data.lua Shadowform talent. Original code, no copied assets. Retail IDs source-informed, Forever classic-rank candidates gated on observed learned IDs and readable localized aura data; not a complete class database. PvP trinket/cooldown and additional class-specific rules deferred until verified. | Matching CI pending | Test actual both-client spells, secure behavior, UI appearance, all supported rank variations and combat transitions; never infer readiness from unreadable data. |
| 2026-11-30 | R03 | User in-game approval / automated gate pending | User reports the first preparation build works perfectly. Runtime contracts passed (including preparation model and secure overlay mock); full CI 46438429824 failed only because literal AddToggle extraction omitted declarative preparation rows. Narrow follow-up makes class-specific search visibility use the same predicate as the Options card and extends the registration assertion to the bounded definition/loop. Polestar Options.lua declarative control registry reviewed. No gameplay or spell rule changes. | New CI pending; user feedback recorded, not proof of all class or combat scenarios | Complete full gate before closing R03; retain PREP01–03 for release verification. |
