# Duels Reimagined — Social Diary inspiration roadmap

Established 2026-12-03 at the owner's request to preserve the entire discussion queue across chats. This is a separate **IDEA / discussion-only** queue, not implementation authorization.

## Resume here

- **ACTIVE CHECKPOINT: S20 — Controller Support / BUILD AUTHORIZED, CONSOLEPORT INTEGRATION IMPLEMENTED.** Owner supplied ConsolePort 3.3.20 and requested automatic compatibility on Retail and Forever. Native Forever baseline 28f9732 passed automated CI. ConsolePort provider takes priority over native input; new integration CI pending.
- Last verified automated baseline: 5006257 (workflow 47632129289 success). ConsolePort provider lifecycle automated PASS. Integrations status presentation added for EllesmereUI and ConsolePort, existing font availability preserved; new CI pending.
- Next: verify integration CI. Pre-release controller matrix: Forever native without ConsolePort; Forever with ConsolePort; Retail with ConsolePort; Retail without; cursor disabled/late loaded; lazy profile, handbook, diagnostics, picker and calendar windows; all pages, focus/scroll, chat, combat, controller switching and taint. Native contextual actions and full live coverage still outstanding. Owner requested live controller tests only before release.
- S01–S07 and S15–S17 accepted; S08–S14 retain their documented individual statuses (S14 remaining illustrated empty states deferred); S19–S24 remain ideas. Do not silently revive skipped/deferred items. Update this checkpoint with every development commit; newer evidence supersedes historical log entries below.
- Owner testing workflow (2026-12-03): when a candidate requires a visual/functional test, add only a minimal clearly marked temporary preview or fake UI data, isolated from real storage, rankings, achievements, networking and progression. After owner acceptance, remove all temporary in-game fake data, test-only controls and preview wiring. Owner refinement: combine that cleanup with the next authorized candidate's implementation in a single focused update; do not carry the previous fixture past that update. If no further build follows, clean up separately before release. Keep offline automated regression fixtures outside the installed addon; ordinary new players receive a clean build. Never imply fake data verifies real gameplay.
- Discuss one candidate at a time: PROCEED, SKIP, MODIFY (agree a variation), or DEFER. Record the decision, reasons, exact agreed scope and status before moving on.
- PROCEED means permission to develop the concept, not to implement. Major UI changes require realistic in-game image concepts, approval, then explicit BUILD AUTHORIZED. Follow the main DEVELOPMENT_ROADMAP.md workflow, reference-first policy and release register. Do not silently revive skipped ideas or reorder IDs.
- The separate private verification checkpoint and December 15 two-account test remain unchanged. No release, live gate change, main merge, new features or broad refactors are authorized by saving this document.

## Reference baseline and audit context

**Standing owner instruction (2026-12-04):** Before every update, inspect relevant Social Diary source after the primary Polestar check. This applies especially to this inspiration roadmap, including expansions, fixes and sample cleanup. Record what was actually inspected; do not claim access or reuse without evidence.

Prior inspiration review: Social Diary 4.2.4 (supplied archive), Polestar 0.4.4.1 (primary reference), own develop checkpoint 602106e689c42859b745c74c324bb015a8eac78a. The earlier survey reviewed duel encounter grouping, player/People context, Reunions, Journey, timeline, illustrated event cards, Match Story, Memory/retention, contextual hints, paper/ink presentation, controller navigation and feature registries. The reference leads below preserve that discussion; re-open relevant source before each meaningful design or implementation decision. The survey is not a line-by-line correctness audit, license clearance, or actual client verification. Original independent work; no reference code/assets copied. Social Diary licensing was reported as GPL-3.0-or-later, with separate bundled asset terms; recheck archive notices and permissions before any adaptation. Do not assume a private prototype grants redistribution rights.

Existing owners already cover profiles, Rivalries, Showdowns, Combat Review, session stats, achievements, personal records, saved reviews, Handbook, Customization Studio, patch notes and diagnostics. Improve these, don't duplicate them. The primary lesson is cohesive personal storytelling within the existing bronze competitive identity, not a parchment redesign.

## Ordered candidates

## Phase 1 — New systems and existing feature expansions

### S01 — Duel Encounters

**Decision / status:** PROCEED / owner visually approved sample in game; clean implementation UNTESTED on real duels.

Trial implementation: existing Match History layout, switch View: Individual duels / Encounters, temporary Sample history / Show real history button (session-only, opt-in), 14 explicitly labeled fictional rows. Expand/collapse one encounter, expand individual recap, preserve filters and table sort. No data writes or progression changes. Original records remain the source; grouping before filters prevents merging across intervening opponents. 900-second gap uses newer observed completion minus elapsed and older completion; missing/overlapping timing or unknown identity splits. Historical mutually agreed practice and Showdown rounds have the same rankReason (practice_agreed), so conservatively keep all such observations individual; accurate official Showdown history remains S05. Individual view remains default during the trial, sample enables Encounters. On acceptance remove sample source/button/branches and confirm desired default before S02. Live and automated verification pending.

Reference re-opened: Polestar Theme/Widgets.lua 3390–3554 (clamped scroll/glide and cleanup), Core/Profiles.lua 126–181 (separate presentation and persisted scope); Social Diary Features/Duels/Kind.lua 49–59 (15-minute separation and retreat conventions), Features/Duels/Dev.lua 1–25 (test data excluded from package). Independent implementation; no reference code/assets copied.

- **What:** Group consecutive duels against the same opponent into expandable Match History entries.
- **Proposed behavior / how:** Proposed 15-minute maximum gap between consecutive duels with the same validated opponent. Show opponent, date, duel count, W/L, encounter elapsed span; expand to individual results, existing recaps and available review links. Retain individual-duel view, ranked/unranked distinctions, existing filters; official Showdowns are separate. Derive groups from canonical history, cache by history/filter revision, reuse HistoryScroll and its recycled rows. Missing timestamps/identity must not be guessed.
- **Player benefit:** Makes long practice sessions easier to navigate without losing individual results.
- **Reference leads / existing owners:** Social Diary duel capture and encounter grouping; Core/PersonalHistory.lua, Core/HistoryRecap.lua, UI/CompetitiveUI.lua, UI/HistoryScroll.lua.
- **Complexity, limitations and verification:** Medium; both clients intended; high priority (10/10). Test gap boundary, opponent change, mixed outcomes/modes, filtering, missing evidence, scrolling/expansion and no record mutation. Realistic in-game concept required.

### S02 — Familiar Opponent Recognition

**Decision / status:** PROCEED / owner visually approved sample in game; temporary cleanup removed in S03 update; real-duel and clean-build verification outstanding.

Compact 90px familiar-opponent lane within existing HUD adaptive layout, after challenge/rematch and before session metrics. Standard observed local knockout W/L counts, five most recent results (newest first), last result date, View Rivalry link to own existing Statistics > Rivalries. Uses one bounded, lazy character-local projection in Rivalries, cached while widget is visible and invalidated by existing competitive refresh/hide. No network, new timer, persistent encounter data or rating changes. Options > Duel Widget > Familiar opponents defaults on. Hide when unknown, folded, pending/active, result, combat or existing HUD visibility policy. Temporary `/duels familiar preview` toggles a labeled, isolated sample (14 duels, 8 wins, 6 losses); regular widget must be shown/unfolded/idle. Sample disables actions, exits on target change/combat/fold/hide/duel. Remove all temporary sample code and command after visual acceptance; real lookup is already connected. Latest result date is for observed knockout only, not a retreat. Visual trial based on agreed compact sketch, not a new rendered in-game image. Test actual widget and existing session/preparation/rematch/notification placement, target change, combat, fold and reduced motion. Fresh references: Polestar UI/PartyPanel.lua lines 48–63, 146–166, 204–259 (conditional footprint, row reuse, visibility and isolated preview); Social Diary Core/Reunions.lua 68–97 and Core/People.lua (identity-based context). Independent code, no copied reference assets. Existing full CI failures still pending reconciliation.

- **What:** Recognize previously encountered duel opponents in the Duel Widget.
- **Proposed behavior / how:** For a validated current target, show a small familiar-opponent summary with last recorded duel and local head-to-head wins/losses, optionally link existing Rivalries. No background scan of nearby players, unsolicited messages or automatic new notification. Hide if unknown/no history; do not infer installation from nonresponse. Reuse local identity and existing rivalry projection; refresh on target/history change.
- **Player benefit:** Makes rivalries feel alive and provides useful pre-duel context without requiring the opponent to install the addon.
- **Reference leads / existing owners:** Social Diary Reunions and People; Core/Rivalries.lua, Core/OpponentDiscovery.lua, UI/DuelHUD.lua.
- **Complexity, limitations and verification:** High priority (10/10); keep widget compact, test target changes, identity collisions, combat/instance hiding and no extra network traffic.

### S03 — Favorite Duels

**Decision / status:** PROCEED / owner visually approved rebuilt library and note protection; temporary samples removed; real-recording verification pending.

Existing review selector uses existing favorite star atlas per recording; one click toggles bookmark. Same character-local archive, explicit favorite and independent note protection; legacy saved entries preserved, up to 100 explicit favorites, no automatic eviction, notes keep existing retention. Sample command `/duels favorite preview` opens the existing selector with five detached fictional entries, two favorites and one protected note, sample-only explanatory body, no note editor, sharing or real data writes. Repeat to exit or leave page. Remove all temporary provider/command/status branches upon approval in next authorized update. Reopened Polestar Core/Profiles.lua (capacity, deletion), Theme/Widgets.lua (confirmation) and Polestar_Options/UI/Profiles.lua (explicit deletion); Social Diary Core/Notes.lua and UI/Settings/Sections/Memory.lua (preservation and scoped deletion). Existing independent artwork and existing review IDs reused. Compact star instead of custom bookmark shape, 100 explicit favorites chosen as reversible bound; confirm owner acceptance. Offline tests added for note preservation, invalid ID, rotation; live and CI pending.

- **What:** Bookmark combat recordings without requiring a written note.
- **Proposed behavior / how:** Add an explicit bookmark to the existing Saved Duels collection. Keep the existing five recent completed recordings and note-based preservation. A favorite flag should not erase a note or remove a note-protected duel when unbookmarked. Reuse existing storage ownership and stable review IDs; define archive bounds and deletion behavior before build.
- **Player benefit:** Preserves memorable fights without forcing players to write notes or introducing a second archive.
- **Reference leads / existing owners:** Social Diary saved memories; Core/Settings.lua, Core/CombatRecorder.lua, UI/CombatReviewDashboard.lua.
- **Complexity, limitations and verification:** High priority (9/10); test bookmark/unbookmark, note preservation, recent eviction, reload/relog and character isolation.

### S04 — Dueling Session History

**Decision / status:** PROCEED / owner requested final cleanup and next idea; temporary sample removed; clean implementation and live history/review linkage remain UNTESTED.

- **What:** Preserve summaries of individual dueling sessions.
- **Proposed behavior / how:** Extend existing current-session statistics into revisitable sessions. Show start/end as observed, wins/losses, distinct opponents, duration, and optional chronological outcome strip. Use existing session boundaries or an explicitly approved boundary policy; derive summaries from existing records. No extra tracking engine; historical boundary metadata needs a small validated storage extension. Keep distinct from deferred monthly/seasonal Wrapped.
- **Player benefit:** Lets players revisit and compare practice sessions.
- **Reference leads / existing owners:** Social Diary Journey/timeline and session storytelling; Core/CompetitiveStorage.lua sessionStartIndex/ReadSessionStats, Core/PersonalHistory.lua, UI/DuelHUD.lua.
- **Complexity, limitations and verification:** High priority (8/10); storage and migration review needed; test reset, relog, missing dates, duplicate IDs and bounded retention.

### S05 — Showdown History

**Decision / status:** PROCEED / owner visually accepted overall design and requested cleanup; thin hover border correction and sample cleanup implemented, final in-game and multiplayer verification pending.

- **What:** Permanently record completed official Best of 3/5 series.
- **Proposed behavior / how:** A recognizable Match History entry with verified final score, format, opponent and expandable linked individual rounds. Preserve ordinary encounter distinction. Existing Showdown engine is session-oriented; a durable reference to completed series is a new record type, not a second result engine. No extra ranked effects or duplicate round totals. Define incomplete/disputed/disconnected series handling and storage ownership before build.
- **Player benefit:** Gives Showdowns lasting significance.
- **Reference leads / existing owners:** Social Diary duel series; Core/Showdown.lua, Core/ShowdownSession.lua, Core/CompetitiveStorage.lua, UI/ShowdownUI.lua.
- **Complexity, limitations and verification:** Medium priority (8/10); defer production work until actual multiplayer series evidence is verified.

### S06 — The Story of a Duel

**Decision / status:** PROCEED / owner visually accepted the refined in-game Duel Breakdown and requested cleanup; sample data and controls removed; real-duel, multiplayer and automated verification pending.

- **What:** Present recorded combat events as readable chronological sections.
- **Proposed behavior / how:** Within the existing Analysis tab (renamed Duel Breakdown), present observed opening, grouped offensive activations, recorded defensive/recovery events and observed outcome, with click-to-jump timeline links. Use observed timestamps and researched ability categories; missing events remain unavailable. No invented enemy actions, causal verdicts or AI skill grading. Keep Timeline the first page.
- **Player benefit:** Makes Combat Review approachable without discarding detailed evidence.
- **Reference leads / existing owners:** Social Diary Core/MatchStory.lua; Core/CombatReviewAnalysis.lua, UI/CombatReviewDashboard.lua, UI/CombatReviewUI.lua.
- **Complexity, limitations and verification:** High priority (9/10); test incomplete recordings, ordering, timestamp links, missing ability knowledge and both clients.

### S07 — Career Milestones

**Decision / status:** PROCEED / owner visually approved and requested cleanup; sample entries and preview controls removed; real milestone navigation and automated verification pending.

- **What:** Chronological display of significant personal accomplishments.
- **Proposed behavior / how:** Show first recorded victory, first earned rank, qualifying personal records, achievement unlocks and tournament victories when dated evidence exists. Use existing evaluators and archives, not new counters or notification spam. Missing dates labeled unavailable; no fabricated milestones. Integrate with existing own Profile/Career rather than adding sidebar navigation.
- **Player benefit:** Gives the profile a personal progression story rather than a dashboard of numbers.
- **Reference leads / existing owners:** Social Diary Journey/Firsts/illustrated cards; Core/Achievements.lua, Core/PersonalRecords.lua, Core/CompetitiveStorage.lua, UI/CompetitiveUI.lua, UI/TournamentChampions.lua.
- **Complexity, limitations and verification:** High priority (9/10); source/chronology evidence and concept required; avoid overlapping existing Hall of Champions.

### S08 — Duel Loadout Snapshots

**Decision / status:** UNDECIDED / IDEA.

- **What:** Investigate recording the player's own equipment and specialization before duels.
- **Proposed behavior / how:** Only readable own equipment/spec data, captured safely before eligible duels, if APIs allow. Consider compact metadata and bounded retention within existing Combat Review storage. No automatic inspection of opponent gear, no assumed stats or unsupported Forever spec field. No gameplay or rating effects.
- **Player benefit:** Allows meaningful comparisons between different equipment setups, particularly in Forever.
- **Reference leads / existing owners:** Social Diary equipment-upgrade detection; Core/CombatRecorder.lua, Core/Settings.lua, UI/CombatReviewDashboard.lua, Core/Client.lua.
- **Complexity, limitations and verification:** Research first; verify exact client APIs, privacy, combat restrictions, storage costs, reload/migration and missing data.

### S09 — Personal Data Management

**Decision / status:** UNDECIDED / IDEA.

- **What:** Explain saved recordings, storage capacity and retention.
- **Proposed behavior / how:** Present understandable data usage, character/account scope, capacity and optional personal review management in existing Options/Addon Status. Protect canonical competitive history and rating evidence from destructive cleanup. No global reset or automatic deletion of rated records; explicit confirmation for permitted optional review deletion.
- **Player benefit:** Improves transparency and safe management of optional personal data.
- **Reference leads / existing owners:** Social Diary Memory/retention; Core/Settings.lua, Core/CompetitiveStorage.lua, Core/PersonalHistory.lua, UI/AddonStatus.lua, UI/Options.lua.
- **Complexity, limitations and verification:** Medium priority; reuse existing diagnostics and storage owners; test protected evidence, data scope, capacity and deletion confirmation.

## Phase 2 — Graphical and visual improvements

### S10 — Consistent Lighting and Depth

**Decision / status:** UNDECIDED / IDEA.

- **What:** Unify lighting direction, metallic highlights, bevels and shadows.
- **Proposed behavior / how:** Use a shared, restrained light direction for copper frames, buttons, panels and ornaments. Keep original bronze/dark fantasy aesthetic; separate artwork, live labels, and input. Extend Style/Chrome rather than create a second theme engine. Preserve approved dimensions; check texture seams and scaling.
- **Player benefit:** Makes the entire addon look like one professionally designed product.
- **Reference leads / existing owners:** Social Diary UI/Paper/Light.lua and paper/ink surfaces; UI/Style.lua, UI/Chrome.lua.
- **Complexity, limitations and verification:** High priority (9/10); concept first, scope by component; compare 65–120% scale and both clients.

### S11 — Illustrated Milestone Cards

**Decision / status:** UNDECIDED / IDEA.

- **What:** Custom graphical cards for significant career accomplishments.
- **Proposed behavior / how:** Use original art for exceptional milestones (e.g. first victory, major career achievement), with native text, real dates, and compact ordinary entries. Coordinate with S07; no new achievement criteria or notification spam.
- **Player benefit:** Makes meaningful achievements memorable and rewarding.
- **Reference leads / existing owners:** Social Diary Close Calls, Firsts, Upgrades and event illustrations; UI/AchievementUI.lua, UI/PlayerShowcase.lua.
- **Complexity, limitations and verification:** High priority (8/10); concept first; avoid baked text, repeated art and excessive texture memory.

### S12 — Animated Drawing Effects

**Decision / status:** UNDECIDED / IDEA.

- **What:** Smooth line-reveal animations for graphs, timelines and selected bracket paths.
- **Proposed behavior / how:** One-shot restrained gold line/stroke reveal on a purposeful UI transition; use existing Motion and Reduce Motion. No continuously running ornament animation. Do not conceal data when animations are disabled/interrupted.
- **Player benefit:** Adds refined motion and visual continuity.
- **Reference leads / existing owners:** Social Diary UI/Ink and procedural stroke geometry; UI/Motion.lua, UI/CompetitiveUI.lua, UI/BracketView.lua.
- **Complexity, limitations and verification:** Medium; concept first; test hide, resize, rapid selection, completion and Reduce Motion.

### S13 — Intelligent Visual Hierarchy

**Decision / status:** UNDECIDED / IDEA.

- **What:** Give important information larger visual areas and simplify supporting statistics.
- **Proposed behavior / how:** Use a focused hero or dominant fact with supporting metrics in lighter grouped strips instead of identical boxes. Start with a chosen existing page (Profile, Statistics or Match History), preserve all approved functionality, don't redesign all screens at once.
- **Player benefit:** Improves readability and reduces repetitive boxed appearance.
- **Reference leads / existing owners:** Social Diary illustrated page layouts and event importance; UI/CompetitiveUI.lua, UI/PersonalRecordsUI.lua, UI/Style.lua.
- **Complexity, limitations and verification:** Medium; concept first, responsive text and scale checks.

### S14 — Illustrated Empty States

**Decision / status:** UNDECIDED / IDEA.

- **What:** Meaningful art and helpful descriptions for pages without data.
- **Proposed behavior / how:** Create coherent original empty states for Match History, Rivalries, Leaderboard and Combat Review. Distinguish no recorded data from unavailable/disabled/loading; explain relevant next action without false claims. Reuse shared artwork where sensible.
- **Player benefit:** Improves the first-time experience and helps players understand what to do.
- **Reference leads / existing owners:** Social Diary empty-page presentation; existing history/rivalry/leaderboard/review views.
- **Complexity, limitations and verification:** High priority (8/10); concept first; test all empty/unavailable/populated transitions.

### S15 — Contextual Feature Discovery

**Decision / status:** ACCEPTED / IMPLEMENTED — owner-approved in-game presentation; temporary preview removed; natural eligibility and full regression verification pending.

- **What:** Small dismissible explanations when a feature first becomes useful.
- **Proposed behavior / how:** Anchor a concise useful hint to its relevant control, one-time acknowledgment through existing discovery state. Do not rely on more flashing NEW badges or a second tutorial engine. Keep hints unobtrusive, no combat popup, no automatic preference change.
- **Player benefit:** Helps players discover functionality without reading the full Handbook.
- **Reference leads / existing owners:** Social Diary contextual hints; UI/Feedback.lua, Core/Settings.lua, UI/Handbook.lua.
- **Complexity, limitations and verification:** Medium; test first-use, dismiss, reload, keyboard focus, combat and reduced motion.

## Phase 3 — Quality-of-life improvements

### S16 — Contextual Tooltips

**Decision / status:** ACCEPTED / IMPLEMENTED — owner approved the in-game copper border and requested preview cleanup; live disabled-button and full regression verification pending.

- **What:** Replace generic button descriptions with meaningful explanations.
- **Proposed behavior / how:** Use existing shared Tooltips owner and feature-specific descriptions, including disabled reasons where helpful; do not reskin Blizzard tooltips or repeat obvious text.
- **Player benefit:** Makes controls intuitive and removes ambiguity.
- **Reference leads / existing owners:** Social Diary contextual wording; UI/Tooltips.lua, UI/Style.lua, UI/Widgets.lua.
- **Complexity, limitations and verification:** Low.

### S17 — Improved History Navigation

**Decision / status:** ACCEPTED / IMPLEMENTED — owner approved calendar in-game; temporary preview removed; real-history and full regression verification pending.

- **What:** Jump conveniently between dates, encounters and archived recordings.
- **Proposed behavior / how:** Extend existing filters and recycled history list with a compact date/month/encounter jump or saved-review locator. Reuse actual records and stable IDs; coordinate with S01 and S03, no second history page or search engine.
- **Player benefit:** Makes large histories easier to navigate.
- **Reference leads / existing owners:** Social Diary timeline navigation; UI/HistoryScroll.lua, UI/CompetitiveUI.lua, UI/CombatReviewDashboard.lua.
- **Complexity, limitations and verification:** Low–medium; test filter interaction and scroll restoration.

### S18 — Historical Profile Context

**Decision / status:** IMPLEMENTED — expanded public statistics and local history pane; owner requested sample cleanup and next idea. Production baseline automated PASS at 4d01eca; cleanup push pending; no explicit screenshot evidence or multiplayer verification.

- **What:** Show first and most recent recorded encounters with known opponents.
- **Proposed behavior / how:** Use local canonical duel history for the selected validated identity; show first/last recorded duel and relevant head-to-head context on the existing opponent profile. No claims about global history, no new broadcast or opponent notes.
- **Player benefit:** Adds personal context to opponent profiles.
- **Reference leads / existing owners:** Social Diary People; Core/Rivalries.lua, Core/HistoryRecap.lua, UI/CompetitiveUI.lua.
- **Complexity, limitations and verification:** Low; unknown dates and identities remain unavailable.

### S19 — Keyboard Shortcuts

**Decision / status:** BUILD AUTHORIZED / IMPLEMENTED — 13 native unbound routes; CI and live tests pending.

- **What:** Optional native keybindings for selected addon actions.
- **Proposed behavior / how:** Evaluate native bindings for main window and safe Combat Review actions, centrally configurable. Preserve native Enter/Escape/chat/edit focus and combat restrictions. No automated gameplay or binding overrides.
- **Player benefit:** Faster and more convenient access.
- **Reference leads / existing owners:** Social Diary navigation and focus; Core/Commands.lua, UI/Window.lua, UI/CombatReviewUI.lua.
- **Complexity, limitations and verification:** Medium; verify client binding APIs and conflict handling.

### S20 — Controller Support

**Decision / status:** BUILD AUTHORIZED / FIRST IMPLEMENTATION — Forever native gamepad UI, no Retail capture; full controller verification reserved for pre-release.

- **What:** Gamepad-compatible navigation and focus management.
- **Proposed behavior / how:** Evaluate native focus traversal, selection, back/close, scroll and modal behavior. Social Diary has dedicated navigation but compatibility issues are a warning. Keep mouse/keyboard intact and no second page owner.
- **Player benefit:** Improves controller accessibility.
- **Reference leads / existing owners:** Social Diary controller/navigation subsystem; UI/Window.lua, UI/Navigation.lua, UI/Widgets.lua.
- **Complexity, limitations and verification:** High complexity; recommended after release, not an actual deferral decision yet.

### S21 — Natural Player-Facing Wording

**Decision / status:** UNDECIDED / IDEA.

- **What:** Present recorded statistics and events through short factual descriptions.
- **Proposed behavior / how:** Improve labels/summary sentences in existing pages. Use observed evidence and uncertainty; no inferred feelings, mistakes, tactical conclusions or inflated significance. Keep numerical data available.
- **Player benefit:** Makes complex information easier to understand.
- **Reference leads / existing owners:** Social Diary Journey and shared wording; Core/HistoryRecap.lua, Core/CombatReviewAnalysis.lua, UI/CompetitiveUI.lua.
- **Complexity, limitations and verification:** Low; maintain localization compatibility.

### S22 — Adaptive Notification Content

**Decision / status:** UNDECIDED / IDEA.

- **What:** Prioritize relevant detail inside existing notification cards.
- **Proposed behavior / how:** Use existing notification queue, card, sounds and deduplication. Choose most relevant facts from one event; combine achievement and reward as already approved, never increase notification frequency by default. No extra toast engine.
- **Player benefit:** More useful notifications without additional spam.
- **Reference leads / existing owners:** Social Diary Core/Reunions.lua and event presentation; UI/Notifications.lua.
- **Complexity, limitations and verification:** Medium; test existing producers, queue, expiry, combat and preview.

### S23 — Improved Duel Comparisons

**Decision / status:** UNDECIDED / IDEA.

- **What:** Enhance existing Comparison tab with clearer side-by-side visuals.
- **Proposed behavior / how:** Compare two actual saved/recent recordings with comparable observed timing, abilities and other supported facts. Make duel length, class and missing evidence explicit. Link to existing timeline; no new analysis engine or ungrounded skill score.
- **Player benefit:** Helps players understand differences between performances.
- **Reference leads / existing owners:** Social Diary Match Story and event presentation; Core/CombatReviewAnalysis.lua, UI/CombatReviewDashboard.lua.
- **Complexity, limitations and verification:** Medium; concept first; test different lengths/classes, missing data and record selection.

## Phase 4 — Technical research

### S24 — Post-Combat Damage Recovery

**Decision / status:** UNDECIDED / IDEA.

- **What:** Investigate delayed Blizzard damage-meter queries after combat.
- **Proposed behavior / how:** Study Social Diary's bounded after-combat retries. Verify exact Retail and Forever API support, readable non-secret values, reliable duel segment ownership and exclusion of unrelated combat. Only extend existing CombatRecorder/Review if actual observations prove usable. No polling in combat, hidden data bypass, fabricated per-spell damage, or second meter.
- **Player benefit:** Could improve Combat Review damage information if accurate duel-specific evidence is obtainable.
- **Reference leads / existing owners:** Social Diary Features/CloseCalls/Capture.lua; Core/CombatRecorder.lua, Core/CombatReviewAnalysis.lua, Core/Client.lua.
- **Complexity, limitations and verification:** Research only; requires client-specific proof and separate build approval. No promise of per-spell or cross-client support.

## Recommended shortlist from original audit

Subjective design scores, not approvals or a changed execution order: S01 (10/10), S02 (10/10), S03 (9/10), S06 (9/10), S07 (9/10), S10 (9/10), S04 (8/10), S11 (8/10), S14 (8/10), S05 (8/10).

## Shared engineering inspiration (not separate approved features)

- Derived statistics (Social Diary Core/People.lua): canonical history rather than duplicate counters.
- Feature registries (Core/Registry.lua): existing shared registry ownership, not new parallel engines.
- Event cleanup (Core/Events.lua), virtual lists (UI/Kit/List.lua), reusable pools (UI/Kit/Pool.lua): adopt only when measured useful; existing HistoryScroll and Motion already handle much of this.
- Pure chronological presentation (Core/MatchStory.lua); shared lighting (UI/Paper/Light.lua); deduplication/cooldowns (Core/Reunions.lua); localized result parsing (Features/Duels/Capture.lua); delayed post-combat capture (Features/CloseCalls/Capture.lua, S24).
- Polestar first for relevant patterns: profiles/identity, widget lifecycle, shared theme and motion, event-driven presentation, bounded storage, tooltips, navigation and compatibility. Check current relevant source before proceeding.

## Exclusions and prior decisions

Do not import continuous nearby-player recording, friend/foe reputation tags, whisper recording, editable competitive outcomes, automatic competitive history deletion, full parchment redesign, quest/dungeon tracking, or duplicate event/motion/storage engines. Previously skipped personal opponent notes, duel hotspots, interface presets and personal data export remain skipped; monthly/seasonal Duelist Wrapped remains skipped for now. S04 is session-specific, not Wrapped. Preserve all prior R/V/O decisions in the main roadmap.

## Decision and evidence log

| Date | ID | Decision / status | Scope / reason | Evidence / next step |
|---|---|---|---|---|
| 2026-12-03 | — | Queue recorded / IDEA | Owner requested durable full 24-candidate list; no runtime authorization. | Resume S01 discussion. |

When a candidate is decided, update its status, this log and the resume pointer together. Keep skipped and deferred entries permanently. Use existing release register for implementation tests and evidence; no simulated or automated result is live multiplayer proof.

2026-12-03 — S01: Owner approved building an in-game visual trial using fake Match History data and expressly requested immediate removal after acceptance before moving to S02. Temporary sample data is in the local UI only; no storage or gameplay changes. Test in both clients: Match History > Sample history, expand group, expand member, collapse, switch Individual duels, apply filters, return to real history, verify actual history unchanged. No live pass claimed.

2026-12-03 — S01 acceptance and cleanup: owner reports the in-game sample looks perfect and requests immediate cleanup. Remove all 14 fictional rows, sample switch, temporary caption and preview-only branches from CompetitiveUI; retain actual encounter projection, existing filter and individual recap behavior, and offline regression fixture. Encounters is the normal default, individual view remains available. No history/storage/rank/network writes or migrations; main unchanged. Exact trial run 47183128965: compiler audit and Duel Encounters regression PASS; full preflight 31/33, failed collections runtime assertion and 32 Python checks (largely earlier Options/visual contracts plus two unreferenced assets). Full clean-build CI and real duel observations are pending. Do not mark full verification complete. Advance discussion only to S02; no S02 implementation authorized. Polestar Theme/Widgets.lua 3398–3421, 3529–3549 and Core/Profiles.lua 126–181, then Social Diary Features/Duels/Dev.lua 1–25 and Core/Reunions.lua 1–101 freshly inspected for cleanup and next-candidate reference. No new reference code/assets copied.

2026-12-03 — S02 build authorized by owner following direction approval. Temporary sample is opt-in via /duels familiar preview; no real actions or data writes. Review screenshot, approve/refine, then remove sample and command before S03. Clean S01 CI 47184253198 failed; full suite remains a release blocker. New exact-build verification pending.

2026-12-03 — S02 owner reports visual trial looks perfect. Owner requests combining cleanup of accepted samples with the next idea's authorized build, not a separate cleanup commit each time. Remove S02 fake statistics, temporary slash command, preview state and preview-only branches in the next authorized update; preserve the real familiar-opponent lookup and controls. S02 exact trial CI 47185316934 failed; no full verification claim. Discuss S03 next; not yet approved to build. S03 fresh references: Polestar Core/Profiles.lua (117–125, 318–360, 398 onwards) and Polestar_Options/UI/Profiles.lua (281 onwards), for bounded storage, stable ownership and explicit delete; Social Diary Core/Notes.lua (127–190), Memory.lua (28–66, 122–154), for explicit preservation and deletion. These are storage/UX inspirations, not evidence that Social Diary already implements favorite duel bookmarks. Own Settings.lua 332–413 and CombatReviewDashboard.lua 32–64 confirm existing stable review IDs, five recent recordings, note-protected saved entries and delete confirmation. Proposed S03: explicit bookmark/save without note, same Saved Duels archive; preserve legacy note-saved entries, don't delete notes on unbookmark; no second archive. No runtime edits in this decision checkpoint.

2026-12-03 — S03 authorized; removed S02 temporary familiar preview command, fixture, state and branches; real familiar panel and setting preserved. S03 sample provider exists only inside dashboard, no SavedVariables or live review calls for sample items. Test bookmark/unbookmark, Saved Duels, note-protected sample, exit preview, actual review after exit. Existing full CI failures remain unresolved; no release authorization.

2026-12-03 — S03 revised concept approved after the original five horizontal buttons looked too simple and did not scale visibly. Replace strip and pagination with a persistent-in-viewport, scrollable card library, left Recent/Saved tabs, class icon, result, duration, integrated favorite, selection rim, collapse control, narrow stacked fallback and independent right review scroll. Keep original Timeline/Analysis/Comparison/Dual Review implementation and note storage. Uses existing HistoryScroll and Widgets.ScrollBar, single Style plate per card, no extra runtime file or assets. Polestar UI/StepList.lua (card selection and scroll lifecycle), Social Diary UI/Kit/List.lua (recycling), existing HistoryScroll.lua and CombatReviewUI.lua inspected before build. Temporary sample provider now exposes 5 recent and 25 saved entries, isolated sample note writer and real timeline rendering using fictional spell events, no sharing; remove temporary provider, callback and command on acceptance. Concept-only names, dates, item levels, damage and inferred combat takeaways are not added; metadata absent from real records stays unavailable. Class icon is observed opponent class. Test: scroll Saved to end, select, favorite/unfavorite, notes, independent right scroll, collapse, resize, exit sample, real recordings. CI and live verification pending; existing failures still release blockers.

2026-12-03 — S03 owner accepts revised recording library after confirming why sample #905 remains saved without a favorite star (note protection). Owner explicitly requested cleanup now. Removed sample provider, 29 fictional records, command and page preview wiring; restored direct Settings note save. Retained library, favorites, real notes and offline regression fixtures. Note indicator was suggested but not authorized; no extra visual change. S03 trial CI 47188544125 failed; exact clean-build CI pending. S04 remains discussion only. Fresh reference review: Polestar UI/StepList.lua 1–35, 62–100 (bounded scroll and lifecycle); Social Diary Core/Sessions.lua 1–33, 444–490 (gap-based close/resume, no duplicate rows), Core/JourneyRecap.lua 1–21 (derived time-indexed views), Features/Duels/Dev.lua 1–5 (test exclusion). Our CompetitiveStorage.lua already owns sessionStartIndex/StartSession/ReadSessionStats. S04 proposal: derive historical practice sessions from canonical duel completion records with proposed 20-minute inactivity boundary, preserve reload continuity from timestamps, display observed span rather than claiming active time, keep manual widget session reset semantics separate unless approved. No S04 runtime changes authorized.

2026-12-03 — Owner authorized S04 approved Sessions concept and confirmed death eligibility fix in same update. S04 derives 20-minute inactivity sessions from newest-first canonical history, no timer or persistent session table. Featured newest session with own existing coliseum artwork, crest, four metrics, outcome strip (first 24, overflow labeled), date filter and compact scrollable older sessions. Details reuse existing encounter/duel list. Temporary Sample sessions switch uses only isolated fictional history (24/12/32/20/10 duels); remove on approval. Date is UTC; missing times omitted visibly; unknown outcomes do not count as wins/losses. Duration is elapsed span. Legacy standard/unclassified observations cannot distinguish all agreed practice vs historical Showdown rounds; no new classification assumed. Widget manual reset unchanged. Separate confirmed bug fix: central DuelDetection GetAliveAvailability using protected UnitIsDeadOrGhost, unknown fails closed; dead/ghost local or target blocks native launch, unconfirmed outgoing only cleared on PLAYER_DEAD or matching UNIT_FLAGS; active and confirmed evidence unchanged. Widget refreshes on death/alive/unghost/flags and suppresses new discovery probes if not alive. Reviewed Polestar Core/Pause.lua 38–48, 94–97; Social Diary Core/Sessions.lua 444–490. No copied source/assets; existing coliseum art reused rather than exact new scene. CI tests added for boundary, scope, death and active evidence. Live verification pending; full-suite failures from previous builds remain release blockers.

2026-12-03 — Owner requested S04 refinement and explicitly authorized implementation: remove only the redundant Check Preparation widget button (keep automatic PreparationUI.Layout and existing reminder behavior); center/widen Challenge beneath any reminder panel. Replace scenic coliseum background with native dark bronze gradient and faint existing crossed-swords watermark. Make outcome cells real buttons with shared feedback, tooltip, stable canonical ID selection, encounter expansion and HistoryScroll reveal. Paginate 24-cell strips for longer sessions. No guessed Combat Review cross-link: archive IDs and history IDs are not verified to correspond; use exact existing Match History recap only. Keep S04 sample fixture pending renewed approval. Reopened Polestar UI/StepList.lua 18–27, 62–75, Theme/Widgets.lua 747–759 and 876–884, then Social Diary UI/Kit/List.lua 11–17. Independent implementation, no new art files. Test sample W/L cells including identical opponents/multiple losses, >24 paging, back, real view, target with/without preparation warnings; actual duel life-state guard unchanged. Full CI remains pending; no live pass claimed.

2026-12-03 — Owner authorized fixing the Match History / Combat Review identity gap as part of S04. CompetitiveLifecycle supplies the canonical character-local run-N:cycle key on completed automatic LOCAL recording, using the existing run owner, not a separate index/counter. CombatRecorder validates and persists optional historyID/historyOwner, Settings resolves exact owner/client/key across existing recent and saved archives, fails closed on conflicting recordings. Older unlinked reviews remain accessible; no heuristic migration or network exchange. HistoryRecapUI offers Open Combat Review only when a matching recording is available, including session-selected W/L recap. The dashboard opens exact recent or saved-only recording, not latest by default. No fake links, no rank or archive retention changes. Reviewed Polestar Core/Profiles.lua (account/character profile scopes), Social Diary Core/Notes.lua and Core/Sessions.lua (stable IDs and references). No source copied. Offline fixture checks scope, identity, run distinction, favorites, rotation and deletion. Actual two-path live recording verification remains pending; S04 visual samples still isolated and pending approval. Existing CI failures remain release blockers.

2026-12-03 — Owner requested S04 cleanup and next idea. Removed all 98 fictional duel rows (5 sample sessions), sample toggle, fixture provider, sample caption and temporary sample-only routing; retain native bronze card, interactive W/L navigation, page arrows, canonical sessions, shared Combat Review identifier and preparation button removal. No real saved-data changes. Owner confirmed no historical recordings require migration; do not infer legacy links. Exact previous CI 47193095215 failed; clean-build CI and real-duel verification pending. S05 remains discussion only. Fresh reference review: Polestar Core/Profiles.lua 117–163 (scope and dedup), UI/StepList.lua 18–35, 62–100 (existing selection and scroll lifecycle); Social Diary Features/Duels/Kind.lua 1–81, Slip.lua 1–41 (series summary, ordinary time-based grouping), Dev.lua 1–5 (test exclusion). Own Showdown.lua 51–87, 155–172 and ShowdownSession.lua 218–249, 321–358: confirmed round engine already records score and winner in memory; completed series lack durable identity/round references. S05 proposal: one local completed-series summary in Match History with exact round IDs, final score, format, opponent, date and existing recap links. Use official session token scoped to client/character/peer, store only once after actual confirmation; do not infer from encounter gap or double-count existing duel results; interrupted/paused/disputed series cannot be claimed complete. Future build requires explicit approval and two-account confirmation tests, no S05 runtime change in this checkpoint.

2026-12-03 — Owner approved S05 image concept, explicitly excluded Horde/Alliance logos and authorized build. Added fourth Match History tab, dark bronze featured scorecard, existing class icons rather than faction banners or invented historical portraits/levels, format, final score, clickable confirmed rounds, elapsed span when dates available, compact prior series list, exact existing recap/Combat Review path. Temporary isolated 5-series visual trial (20 fictional round records) never feeds storage, rewards, peer or shared data; remove after acceptance. Polestar UI/StepList.lua 18–35, 62–100 and Core/Profiles.lua 117–163 inspected first; Social Diary Features/Duels/Kind.lua 49–81 and Slip.lua 1–41 consulted. Reuse shared history scroll and local canonical run-cycle keys. Existing Showdown engine carries history ID only for confirmed LOCAL rounds; existing deferred refresh flushes completed snapshot into CompetitiveStorage character/client root; optional bounded reference archive, validation of terminal score, all referenced local practice observations, peer, run, uniqueness, no extra ranking or totals. Later contradictory acknowledgement revokes summary while retaining individual evidence. Missing round evidence prevents archival; no guessed historical series. No new transport or persistent polling. Production two-peer confirmation, reload/relog, late conflict, archive capacity and UI remain unverified. Full CI previous failures remain blockers. No new art assets. No code copied from references.

2026-12-03 — S05 visual refinement authorized after owner reported the first live card was too flat. Rebuilt featured face from separate new original ShowdownHistoryArt.tga atlas regions (512x256, 32-bit alpha: warm shaded material, round sculpted medallion, mirrored laurels, chamfered championship plaque, W/L faces and outcome badges). Existing copper outer rim and primary action; larger display typography and neutral masked class icons, no faction symbols or fabricated character portraits/levels. No screenshot used. Removed conflicting generic panel layers; retained exact navigation, trial and persistence unchanged. Reopened Polestar Theme/Widgets.lua 703–714, 3570–3574, 3667–3699 for independent texture/gradient pattern; own Style.Plate and DuelHUD mask, ShowdownUI icon paths used. Compact detail retains existing recap list. Visual and automated verification pending; no claim of pixel-exact screenshot match.

2026-12-03 — Owner rejected the procedural S05 atlas for flat paint-like graphics and authorized another in-game art correction. Reopened Polestar Theme/Widgets.lua 701–719 (separate material and border), inspected actual existing project PNGs: NotificationArt, AchievementNotificationArt, AchievementCommonFrame, TournamentBrowseArt, DuelHUDArt, DuelHUDPremiumParts, StudioButtons and DuelAtlas. Removed the rejected ShowdownHistoryArt.tga. Reassembled the hero using the already shipped original detailed metallic artwork: nine-sliced ornate notification rim, isolated dark achievement material, tournament laurels, jeweled achievement frame with a round HUD ring behind the bright masked class icon, separately colored glow on beveled native round/badge surfaces, and existing gold action. Changed thin display face to stronger shared standard typography and tightened hero height for list visibility. All text, score, W/L buttons and callbacks remain live; no new gameplay, no faction logos, no full screenshot panel. Medallion uses a sculpted outer gem frame with a circular inner icon rather than a fabricated historical portrait. S05 remains visually unapproved, no claim of pixel-exact parity. CI and live verification remain pending.

2026-12-04 — S05 targeted owner-reported visual corrections only. Applied existing AchievementBadgeMask to both Showdown outer frame textures with full UV and protected setup; hide opaque outer artwork if masking unavailable. Reduced round hover/selection rim and shared feedback intensity. Replaced bright stretched CTA with existing compact bronze selected plate, smaller label and safe footer inset. No history, storage, navigation or sample changes. Polestar Theme/Widgets.lua 697–719,747–751 and own AchievementUI MaskBadge inspected. Visual verification pending.

2026-12-04 — Owner clarified S05 hover border was too THICK, not too bright, accepted overall visual design and authorized cleanup. Replaced only the nine-slice hover/selection overlay with existing Style.Border on a mouse-disabled child frame (one physical pixel, scale-aware). Removed all five fictional Showdowns (20 round records), sample button/provider/caption/reset hook and trial-only class fallback; real archive, exact round navigation, art, mask, Combat Review link and stored player data untouched. Offline fixtures retained. Reviewed Polestar Theme/Widgets.lua 697–719,747–755 (thin border and feedback), own Style.Border 148–169. Next candidate S06 discussion only: Polestar UI/StepList.lua 18–35,62–100 (ordered readable sections, exact step navigation); Social Diary Core/MatchStory.lua 1–24,85–100 (pure read-only timeline projection); own CombatReviewAnalysis.lua 7–19,73–135 and CombatReviewDashboard.lua 480–505 already classify observed activations and sequences; CombatReviewUI.lua 505–513 already supports exact timeline jumps. Prefer replacing redundant analysis summary blocks with a compact chronological narrative inside Analysis, using existing evidence and selection; no second recorder, invented enemy actions, causal verdicts or AI grading. S06 remains IDEA. Existing CI failures and live confirmation outstanding.

2026-12-04 — Owner approved expanded S06 and generated in-game concept, including renaming Analysis to Duel Breakdown. Reopened Polestar UI/StepList.lua 1–125 and Social Diary Core/MatchStory.lua 1–125, own CombatReviewAnalysis, Dashboard, CombatReviewUI and recorder evidence validation. One pure story projection from existing deduplicated activations, first researched roles, grouped offensive sequence, trinket, interrupted cast, observed health drop and terminal result. Click exact row or timestamp through original Timeline, current/preceding readable context within 1.5s, no interpolation or causation. Responsive bronze panels, existing art and class icons, existing health/resource dot plot, ability usage, factual review highlights, practice goal via existing note editor, optional prior same-client/class/spec/build recorded defensive timing; no grading. Comparison and Dual Review tabs retained; peer exchange/alignment remains unverified, no fabricated enemy data. Concept adapted to individual duels, no fabricated Bo5 score, level, player names, playback or removed library. Temporary page-level Sample Breakdown with nil storage ID, no library, disabled note editing and peer/comparison actions, no save or network paths; clear on leave. Offline fixture checks chronology, context gaps and exact row reference. Live UI, sample cleanup and CI pending; S23 broader comparison deferred. No source copied from references.

2026-12-04 — Owner requested S06 visual polish after testing the live sample. Inspected Polestar UI/StepList.lua (compact chronological card behavior), Theme/Widgets.lua (gradient/independent region patterns) and Social Diary Core/MatchStory.lua (chronological evidence). Reused installed AchievementNotificationArt, AchievementCommonFrame with existing silhouette mask, NotificationArt, TournamentBrowseArt, DuelHUDPremiumParts and shared plates, not a painted replacement or flattened screenshot. Featured outcome header, connected story with framed icons and soft hover wash, compact ability rows, distinct panel headers, fewer repeated missing-context labels. Breakdown-only graph uses native line segments when supported between adjacent readable samples (<=1.5s, same resource type); gaps remain blank and unsupported APIs retain observed points. No recorder/storage/network/projection changes. Sample remains isolated pending owner approval. Live layout and CI pending.

2026-12-04 — S06 targeted graphical correction after owner screenshot: inspected Polestar Theme/Widgets.lua 690–760 and UI/StepList.lua 1–115 (separate continuous face, small independent glyphs). Replaced abrupt inset brown rectangle and stretched opaque notification panel borders with continuous rounded faces and existing transparent copper rim; compact gold-tinted central jewel uses near-square isolated UV, aligned spine endpoints, independent circular class-icon masks and slightly more inner inset. Kept all layout, callbacks, graph, real recording and sample behavior unchanged. No new assets, no reference code copied; live verification pending.

2026-12-04 — Owner approved S06 refined visuals and requested removal of temporary data before S07. Removed the fictional duel (9 events/73 samples), sample button/label/provider and all dashboard preview state/gating/API. Real recording library, Duel Breakdown, Timeline jumps, note preservation, Comparison and Dual Review remain unchanged; offline projection tests retained, new installed-source guard. No real data deleted. S07 discussion only: Polestar UI/JourneyPanel.lua 1–40 emphasizes concise ordered rows, grouping duplicates, omission of redundant content and icon fallbacks; Social Diary Core/JourneyRecap.lua 1–21 and Features/Firsts/Card.lua 1–35 and Mark.lua 40–65 present meaningful dated moments and combine same-event firsts, pure projections not extra stores. Own Achievements.lua 114–147,246–275 exposes earnedAt when supported; PersonalRecords.lua 26–79 derives records but does not uniformly expose achievement timestamps; CompetitiveUI.lua 1000,1061–1090,1233–1264 already owns Career, rating graph and season history; TournamentChampions.lua 36–64 exposes dated archive summaries and placement. Proposal: compact personal career chronology within existing Career, no sidebar/duplicate achievements/tournament archive. Use supported dates and source navigation, label earliest retained history rather than claim all-time first if coverage incomplete. No new milestone counter or notification system. S07 remains IDEA until owner decides.

2026-12-04 — S07 approved screenshot-based reusable card concept, explicitly build authorized. Inspected Polestar UI/JourneyPanel.lua 1–90, Social Diary Core/JourneyRecap.lua 1–90 and Features/Firsts/Card.lua/Mark.lua 1–90 from provided archives; own achievement evaluator, profile lifecycle, existing scene painter and history viewport. Separate CareerMilestones projection selects curated already-earned local achievement evidence, sorts dated entries oldest-first and unknown dates last; excludes test tournament awards and simulated scope. Earliest retained victory links only to unique exact dated local result; rank opens existing rating/season view; tournament and achievement cards open their existing pages (not falsely exact links). Local own Career opens Journey with existing portrait and equipped cosmetics; single Rating & Seasons switch preserves existing progression view. Reused original gladiator, inferno, coliseum, glory, grandmaster artwork, achievement icons, copper trim, existing gold ornaments and scene aspect fit; no per-milestone commissioned scenes or screenshot. Temporary Sample Journey provider is view-only, all links disabled, clears on leaving Career/closing; no writes or fake counters. Added offline scope/date/ambiguity test; TOC load-order change only, no version bump. Live and automated verification pending; exact graphic matching not claimed.

2026-12-04 — Owner approved S07 live appearance, understood that fictional milestone buttons were deliberately disabled, and requested cleanup. Removed all five display-only entries, temporary button, caption, cached sample inputs and preview-only action guards. Real projection, art, scroll, portrait, Rating & Seasons, and milestone action callbacks unchanged; no SavedVariables edited. Offline regression fixtures retained; added installed-source guard. Real milestone action navigation still requires live evidence. S08 discussion: reopened Polestar Gear/Gear.lua 155–179,254–259,490–496 (readable own inventory links, guarded item/spec API and optional cache misses), Social Diary Features/Upgrades/Capture.lua 31–36,173–178,424–428,548–551 (read equipped slots from player, do not trust event payload, swaps can temporarily be inconsistent), own CombatRecorder evidence validator/start and Settings review archive. Prefer one bounded optional own-equipment snapshot at safe pre-duel point, not a bag scanner or new progression system; preserve unknown/empty distinctions, no opponent inventory inspection, no fabricated talent spec or mid-duel starting setup, no loadout automation. Proposed compact gear view on existing Combat Review with changed-slot comparison later; verify Forever/Retail API, secret values, combat restrictions, cache misses, retained notes and migration before implementation. S08 remains IDEA; no source copied.


2026-12-04 — S15 owner accepted the original in-game hint appearance, requested more useful hints and an Options toggle, and reiterated Social Diary review before every update. Expand the existing discovery owner from five to ten meaningful contexts: same-client review comparison, sessions with at least three retained duels, rivalry after the existing five-encounter threshold, actual challenge progress, and completed Showdowns with retained linked rounds. Interface > Window Behavior > Show feature hints defaults on, hides immediately when disabled, retains account acknowledgements, and does not offer a hint mid-window when re-enabled. Reuse the approved callout, UI sound cue and next-opening flow; temporary `/duels testhint` cycles all ten and obeys the option. Retire on real feature use, not test previews. References re-opened: Polestar UI/Welcome.lua and UI/GuideEnd.lua; Social Diary Core/Hints.lua, UI/Journal/Hints.lua and UI/Journal/HintPad.lua. Adopt separate eligibility/retirement and master opt-out, not their polling or timers. No reference code/assets copied. Runtime and live verification pending; do not remove preview until owner approves the expanded set. No ranked-opponent hint without verified eligibility.


2026-12-04 — S15 owner approved the expanded ten-hint presentation and one-second sound delay in-game, requested removal of temporary test functionality, and authorized discussion of S16. Remove /duels testhint, forced-preview queue/cycle and acknowledgement bypass from shipped code. Retain all ten real evidence gates, account-wide acknowledgement, master setting, one hint per opening, delayed sound, and offline regression fixtures (including real-eligibility timing/cancellation and removed-command checks). No saved player data touched. Natural eligibility and full CI remain pending. Reopened Polestar UI/Welcome.lua and Gear/Tooltip.lua; Social Diary Core/Hints.lua, Features/Duels/Dev.lua and UI/Blizzard/Tooltip.lua. S16 idea: improve existing addon-only hover descriptions and disabled reasons; no new tooltip owner or Blizzard tooltip hooks. S14 remaining empty-state artwork deferred to final redesign/polish as requested. S16 not authorized to build.


2026-12-04 — S16 owner authorized improvement of existing tooltips now; matching gold main-window border deferred to final visual design. Fresh reference review: Polestar Gear/Tooltip.lua (context-specific reasons and on-demand comparison), Polestar UI/Report.lua (guarded SetMotionScriptsWhileDisabled), Social Diary UI/Blizzard/Tooltip.lua (concise known information and no fabricated context). Retain one addon-only tooltip renderer and existing gradient, theme, scale, motion and preference. Provide meaningful navigation, ranked/unranked, recording preservation, review-tab and history-action descriptions; use existing eligibility and disabled state without hover-side networking or persistence. Replace generic click instruction with compact title-only fallback. Temporary /duels testtooltip cycles ten representative content variants through the real renderer and a noninteractive session-only anchor, then remove command and preview block after acceptance. No Blizzard tooltip hooks, new design assets or saved data. Native disabled-hover support is conditional on client API; live checks pending.

2026-12-04 — S16 visual follow-up authorized after the owner viewed the tooltip in-game. Reuse Chrome.Shell's existing shellCopper nine-slice (Media/Skin/DuelFrameRim.png) directly in Tooltips.lua, with 18-unit corners instead of 27 and 16-unit text padding instead of 14. Disable the previous procedural rim; retain opaque face and existing gradient, with a 4-unit inset. No new artwork, settings, renderer, or gameplay changes. Fresh reference inspection: Polestar Theme/Looks/GameSkins.lua (piecewise native rims) and Gear/Tooltip.lua; Social Diary UI/Paper/Surface.lua (shared geometry separate from content) and UI/Blizzard/Tooltip.lua. Independent implementation using our own artwork. Keep /duels testtooltip until visual acceptance; regression checks updated for shared rim, fixed corners, resizing, gradient fallback and text inset. Live appearance pending.

2026-12-04 — S16 owner accepted the final in-game tooltip design and requested cleanup, then discussion of S17. Remove /duels testtooltip, temporary preview anchor, example cycle and PreviewNext API; preserve all production tooltip wording, shared copper rim, padding, hover guards, motion and settings. Retain offline content, border, fallback and lifecycle tests; replace preview tests with absence/rejection assertions. No player data modified. Fresh reference review: Polestar Gear/Tooltip.lua (context-specific on-demand comparisons) and Theme/Widgets.lua 3390–3465 (clamped scroll and cancellation); Social Diary UI/Blizzard/Tooltip.lua (omit insufficient evidence), Features/Duels/Dev.lua (development fixtures excluded from package), and UI/Journal/Timeline.lua (day grouping, stable episode expansion). S17 discussion only: existing history period filters and recycled list should own a compact jump to recorded dates; no new archive, search engine or unapproved build. S14 remaining illustrated empty states remain deferred.

2026-12-04 — S17 owner authorized the compact recorded-date calendar. Fresh source inspection: Polestar Theme/Widgets.lua 3390–3465 (clamped direct scroll, cancellation); Social Diary Core/Timeline.lua 1–39 (read-only projections), UI/Journal/Timeline.lua 137–177 (day grouping), Features/Duels/Dev.lua 1–25 (test data excluded from distribution). Reuse our existing Widgets.OpenCalendar popup, cells, month navigation, transient dismissal, and existing HistoryRecap/HistoryScroll owners. History-specific mode marks only retained UTC days matching existing search/class/type/outcome filters; selecting a day filters to that day and resets scroll through the existing renderer. Sessions and Showdowns retain whole groups if a member is on the selected date, and existing relative periods remain available in the calendar. No second archive, global history claims, saved changes or new timers. Replace the existing date control in place to avoid more crowded filter rows. Temporary /duels testdate shows a detached, visibly labeled November/December calendar with sample markers; selecting a sample never changes real filters or records. Remove command, fixture and preview label branch after approval; retain offline tests. Live calendar and tournament scheduling regression verification pending.

2026-12-04 — S17 calendar accepted by owner. Remove /duels testdate, PreviewHistoryCalendar, sample markers and preview-only label branch. Preserve production UTC date filters, recorded-day marks, shared tournament calendar, and offline regression fixtures. No player data modified. Fresh reference inspection: Polestar Gear/Tooltip.lua (on-demand derived comparison and invalidation), Social Diary Core/People.lua (derived firstMet/lastMet, no duplicate persistence), UI/Journal/People.lua (omit unknown dates), Features/Duels/Dev.lua (development fixtures excluded from package). S18 discussion only: first and latest retained duel against exact opponent identity, using local canonical history, existing profile and rivalry projection. Avoid duplicated statistics, remote claims or new saved records. S18 not authorized to build.

2026-12-04 — Owner authorized S18 and requested removal of mutual targeting after observing the profile loading screen. Fresh Polestar Core/Update.lua review: directed whisper reply to actual event sender, bounded requests, silence not evidence of addon absence. Social Diary Core/People.lua: derive firstMet/lastMet from retained observations. PublicProfile keeps V2 legacy compatibility using a capability-marked nonce; optional bounded W/L/unknown aggregates are peer-reported, never rating or raw history. Only public appearance and negotiated totals are returned to the actual sender, with existing rate limit, combat/client gates, nonce/GUID/name checks for replies; target changes do not cancel pending requests. Stored full addresses may be used for known players; no invented historical realm. Profile Statistics separates available player totals from local retained first/latest duels, exact record navigation, and head-to-head counts. Loading/unavailable wording corrected. Preview command /duels testprofilehistory uses only an isolated pane fixture with links disabled; remove after owner approval. Prior CI 1f24ca0 preflight 28/33, including Lua headroom, runtime fixtures and older source/asset contracts failing; no full green baseline claimed. Do not mask failures or alter unrelated features. Multiplayer remains unverified.

2026-12-04 — Stabilization gate before expanded S18 public tabs. CI e2866ff: 28/33; repair 992409b: 32/34, all 32 Lua runtime groups passed, including contextual discovery. Remaining checks: compiler headroom (profile shell #2 48 vs baseline ceiling 47) and Python source/art contracts, many referring to superseded Options/HUD layouts. Second repair extracts existing profile overview construction from the shell, makes exact Career artwork filenames visible to asset audit without changing texture paths, and updates narrow verified search, hint whitelist, navigation and tooltip assertions. Keep compiler thresholds, no-release-with-test-command guard and old art checks enabled. No changes to player data or visuals. Polestar Core/Update.lua and Social Diary Core/People.lua plus Features/Duels/Dev.lua reopened: bounded whisper replies, cached derived indices, development fixtures outside package. Expanded public profiles remain authorized but gated until baseline repair; no S19 work. New CI not yet verified.

2026-12-04 — Second repair CI 002c3eb: 33/34 groups pass, including Lua 5.1 compiler audit and all 32 Lua runtime groups. Python suite ran 364 tests with 36 failures (including subtests). Third repair changes offline tests only: reconcile approved unified Options and Studio layout/scroll/search ownership, native studio plate and live labels, mode-specific launcher controls, notification samples in embedded Studio rather than live queue, Duel Widget grow direction and expanded challenge geometry. Replace obsolete fixed-card geometry fixture with execution of actual CategoryGeometry across 120 size/scale combinations. Keep existing runtime, release test-command, and asset reference guards; retired DuelPaletteMarks.tga and DuelOptionsBanner.png require separate archival audit and are not deleted or falsely referenced. Fresh references inspected directly: Polestar UI/OptionsLoader.lua (single settings/search jump owner and combat-safe loading); Social Diary UI/Settings/Page.lua (one settings registry and per-section panes), Features/Duels/Dev.lua (development fixtures excluded from package). No runtime or asset changes in this pass. New CI pending; S18 expansion still gated, no S19 work.


2026-12-04 — Regression stabilization after 0afd1078: 33/34 groups, six Python failures. Reopened Polestar UI/OptionsLoader.lua and Theme/Widgets.lua (single settings navigation owner; independent setting availability and live sliders), then Social Diary UI/Settings/Page.lua and Features/Duels/Dev.lua (registered sections; dev data outside distributed source). Verified current Options search availability predicate and dense toggle height; updated two outdated assertions without removing mode-specific or geometry guards. Superseded S18 visual fixture retired to establish a clean baseline before expanded S18; this does NOT represent owner visual acceptance. Removed only temporary command, fixture values, and preview branches; real profile transport, stored data, real history links and pane remain. Command regression now rejects retired route out of combat and in combat and checks source for fixture absence. Existing manifest and release guards remain unchanged. Two unreferenced packaged images (DuelPaletteMarks.tga, DuelOptionsBanner.png) archived byte-for-byte under tools/community/artwork; no new runtime references or deletion of original art history. New push CI pending. No changes to main, no release, no S19 work.


2026-12-04 — Stabilization follow-up: 22658fd preflight 33/34, Python 364 tests with 1 failure and 6 errors, all related to archived Options images. Original six issues resolved. Re-audited the affected tests before changing anything: Polestar UI/OptionsLoader.lua 1–65 and Theme/Widgets.lua 324–765 (shared live controls and explicit theme media); Social Diary UI/Settings/Page.lua 1–61 and Features/Duels/Dev.lua 1–25 (separate settings owners and non-packaged dev artifacts). Updated six offline test files to follow the byte-identical archived assets; retain all PNG CRC, hash, dimensions, TGA alpha, current UI/layout and asset manifest checks. Explicitly require the live DuelOptionsIcons.tga and absence of retired palette/banner from package. No runtime, asset, data, or threshold changes. Owner clarified 'continue' authorizes ongoing regression repairs until clean, then resume S18; do not merely report a completed failing CI run. New CI pending.


2026-12-04 — S18 expansion after green b368b77: reopened Polestar Core/Update.lua (directed reply to actual sender), Core/Profiles.lua (validated typed payload), UI/JourneyPanel.lua (avoid duplicate detail); Social Diary Core/People.lua, UI/Journal/Profile.lua, UI/Journal/People.lua (derived identity/history, scroll), Features/Duels/Dev.lua (development tooling outside package). Expanded optional negotiated V2 aggregate with bounded streaks, duration and record counts, no rating, raw duels, opponent names or other-player records. Older s1 peers remain compatible; oversized reply falls back to original totals/appearance. Separate scrollable inspected Statistics page shows peer-reported totals and records, then existing local head-to-head observations and links; no cosmetics collection or new data store. No temporary shipped command. New CI, solo UI and two-account tests pending; detailed data on older/oversized replies remains unavailable. No claim of live verification.


2026-12-04 — S18 expansion d6af4b1 CI: 33/34 groups; Lua 5.1 compiler audit, public profile protocol mock and all 364 Python tests passed. Competitive UI mock stopped at line 480 on superseded combined heading text. Reopened Polestar UI/JourneyPanel.lua (avoid redundant rows and visible-only activity), then Social Diary Core/People.lua (derived data, no duplicate persistence), UI/Journal/People.lua (only known details displayed) and Features/Duels/Dev.lua (development fixtures excluded). Updated the offline competitive UI mock to test the actual new title and separate source caption, missing-details behavior for legacy responses, received streak and durations, local history, exclusion of private collection actions and frame reuse. Production files unchanged. New CI pending; no S19 work or live verification claimed.


2026-12-04 — S18 automated baseline 4d01eca passed. For owner visual testing, inspected Polestar UI/JourneyPanel.lua 482–539, 569–721 (reused rows, hide cleanup), Core/Update.lua 575–600 (directed reply), then Social Diary Features/Duels/Dev.lua (development fixtures excluded from package) and UI/Journal/People.lua 105–118 (list refresh). Added temporary /duels testprofile in develop only: detached fictional display projection on actual inspected Statistics renderer, no receipt, no messages, no storage writes, no real player identity or history links; sample marks in header and panes, Overview disabled, clear on close or other card route. Offline smoke tests cover sample isolation, existing shell and combat command guard. Existing strict release test-command guard stays intact, so visual-test commit is NOT a clean release candidate. Remove all temporary branches and command after owner approval, rerun full CI. No main merge or S19 work.


2026-12-04 — Owner requested S18 temporary visual preview cleanup and next idea. Restored CompetitiveUI.lua, Commands.lua, check_commands_runtime.lua and check_competitive_ui_runtime.lua exactly to verified 4d01eca; all production profile expansion, negotiated statistics, local history, and offline fixtures preserved. Preview CI 16ec6a4 was 33/34, two source assertions; no changes to thresholds or release guard. Reviewed supplied Polestar Bindings.xml lines 1–26 and UI/JourneyPanel.lua 18–40, followed by Social Diary Features/Duels/Dev.lua 1–25, Bindings.xml 1–12, UI/Blizzard/Bindings.lua 1–20,48–56 and UI/Settings/Sections/Shortcuts.lua 19–36. S19 discussion: use small native addon keybind catalogue, all unbound initially, dispatch to existing safe commands, no new key interception or gameplay binds; consider Options discoverability while keeping Blizzard the binding owner. No source copied. New cleanup CI pending; S19 IDEA only, no main merge or release.


2026-12-04 — Owner approved 13 native unbound bindings. Directly reopened Polestar Bindings.xml, TOC and Core/Commands.lua labels, then Social Diary Bindings.xml, UI/Blizzard/Bindings.lua, UI/Settings/Sections/Shortcuts.lua and Features/Duels/Dev.lua. Adopt native root declaration and existing command owner, not custom setter UI or key interception. Added Combat Review to shared commands. Exact package allowlist extended only for Bindings.xml; smoke tests execute actual declarations and check client/combat/edit/text guards; manifest tests pin count and absence of defaults; package tests verify bytes. No gameplay, SavedVariables, default assignments or main merge. Native rendering, conflicts and persistence require Retail/Forever testing. War Games row may appear on Forever but action is blocked. New CI pending.


2026-12-04 — Owner approved S20 controller navigation, then clarified Forever is the intended initial client. S19 e9c6c83 automated PASS. Inspected supplied Polestar Core/Init.lua (InputDeviceInterfaceStyle), UI/Gamepad.lua 630–829 and 1223–1325 (owned input, frame focus, release), UI/GamepadGuide.lua 141–182 (focus lifecycle). Then Social Diary UI/Pad/Input.lua 43–79, 91–265 and UI/Pad/Catcher.lua 40–60, 387–455, 457–642, UI/Pad/Focus.lua (documented Forever taint if forwarding pad presses, combat cleanup, scoped focus). Independent first implementation: UI/Controller.lua loads on Forever only, requires native Gamepad UI and connected enabled pad, chooses addon-owned visible special windows, captures native input only out of combat and outside text focus, uses existing navigation/scroll/slider/click owners, no saved/override bindings, no forwarding into protected gameplay. Main and profile tab adapters, lazy handbook/diagnostics/profile registration, D-pad geometry and button/scroll support, mouse handoff, lightweight watcher only while a window is visible. Offline focus and client gating smoke test. Contextual right-click remains opt-in with no page-specific actions mapped yet; native stick identifiers, per-page control/modal coverage, real input switching and taint behavior must be audited and tested before claiming full support. No release, no main merge. No in-game testing requested now.


2026-12-06 — ConsolePort optional integration authorized by owner (uploaded ConsolePort-3.3.20.zip). Re-inspected actual Polestar UI/Gamepad.lua 520–560, 750–784 and Social Diary UI/Pad/Catcher.lua 40–60, 612–640. Inspected ConsolePort/ConsolePort.toc and ConsolePort_Cursor/ConsolePort_Cursor.toc (both interface 120105 and 16001; cursor load-on-demand), ConsolePort/API.lua 137–165, ConsolePort_Cursor/Controller/Stack.lua 123–168, 246–275, 348–391, Database.lua 161–205 and ConsolePortNode scanner. Adopt public AddInterfaceCursorFrame registration of named own unprotected windows, one per session; existing ConsolePort cursor owns visibility, inputs, focus and combat. Native Forever catcher releases before CP handoff, even during late core load; if cursor unavailable, yield rather than force-load/enable. Retail without CP uses no native input capture. Register existing named special windows and lazy roots/pickers/calendar, exclude HUD and unrelated frames. Optional TOC dependency, no redistributed source. Added isolated mock provider lifecycle covering both clients, late core/cursor load, combat deferral, native handoff, registration reuse and no foreign HUD. CI pending; actual cursor traversal and native API behavior not verified. No S21 build or release. Native contextual actions still outstanding.


2026-12-06 — Owner requested loaded/not loaded indicators for EllesmereUI and ConsolePort in existing Integrations. Inspected Polestar Theme/SkinApi.lua 413–436 and UI/OptionsLoader.lua, Social Diary UI/Settings/Sections/Integrations.lua and ConsolePort API.lua 137–165. EllesmereUI archive not mounted; existing Duels Theme.RegisterSkin and Settings capability contract are implementation basis, no new Ellesmere API assumptions. Added green Loaded/red Not loaded text, separate capability explanation, preserved disabled font toggle and saved preference, search gated on actual skin availability. ConsolePort state reuses Controller.Provider (including pending cursor and native Forever fallback); no fabricated CP preference, no forced load. Refresh on provider load and existing Options/theme refresh, same responsive settings layout. New static contract and CI pending, no live verification claimed. Controller pre-release scope unchanged.
