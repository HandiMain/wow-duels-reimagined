# Player readiness and Christmas launch plan

Agreed 2026-12-09. Private two-account testing: 2026-12-15. Target public release: 2026-12-25, conditional on verification and explicit publication approval. Player candidate ranked epoch: 2026-12-25 00:00 UTC (same midnight-UTC convention as previous configuration). This is a season calendar, not an automated upload or release. No change to main, tags, release version, package publishing, rating formulas or protocols.

## Current baseline
Commit 953cb421ed58d1de219f883040d7f8b35870061a: Actions run 48264396409 succeeded, 54/54 preflight checks including 385 Python tests. Latest user-supplied Forever health report before spectator cleanup: 18 PASS, 0 WARN, 0 FAIL, 11 SKIP, zero captured incidents, storage restored after development reset. Not live evidence of new duel persistence, multiplayer or Retail.
Polestar reference rechecked from mounted 0.4.4.1 archive: Polestar.toc explicit Version, Core/Init.lua lines 14-16 version/stage separation, startup lifecycle around 1474-1503. Adopt explicit release-stage discipline, not external code.

## Test schedule
- Dec 9 onward: ordinary gameplay on develop; preserve real local records, no manual fake results. Normal duels, history, review, challenges, achievements, preparation, boundary, UI, sound, compatibility, reload/relog and combat safety.
- Dec 15: isolated two-account verification. For ranked testing before Christmas, explicitly prepare matching private builds with the old Dec 15 epoch and matching competitive manifest, using isolated SavedVariables on both accounts. Do not mix with player-candidate data. A prior epoch's peer journal is rejected by the existing storage owner; never merge it into the Christmas season. No private branch/build is created in this checkpoint.
- Dec 16-24: fix confirmed defects, run exact-build regression, repeat live tests, verify localization, installation/package, rights/credits and clean upgrade/fresh install. Retain the approved release candidate and evidence.
- Dec 25: publication only after owner approves release and gates are satisfied. Ranked season begins at configured UTC epoch on matching eligible clients; season readiness is not proof of peer delivery.

## Audit register (initial source/readiness pass, not exhaustive line-by-line certification)
| Area | Source/automated evidence | Remaining gate |
|---|---|---|
| Core, client, settings, storage | TOC order, existing validation/ownership and prior health scan | Fresh installation, actual duels, reload/relog and character/account isolation |
| Rankings | CompetitiveStorage epoch, CompetitiveLifecycle, SeasonRules, RatingEngine, PeerAgreement, ResultConfirmation, manifest; existing seasonal tests | Real paired challenge and result agreement, 5 full placement credits/3 distinct rivals, anti-farming, interruption, sync and mismatch tests |
| History, review, records, challenges, achievements | Dedicated CI runtime suites; user cleared old LOCAL_TEST archive | Complete actual duel and persist exactly once; record/notes and progress verified |
| Peer profiles, Showdown, review exchange, tournament | Current owners and mock suites present; tournament production flag true | Actual compatible peers, roles, delivery, deduplication, recovery, results, multi-participant bracket |
| War Games | Retail-only native requests, spectator, static layout preview; retired spectest routes | Actual native arena entry/countdown/restoration; optional captain exchange remains disabled by explicit code gate and preference until separately verified |
| UI / localization / sound / integration | Runtime UI mocks, locale test, optional integrations | Live layout, all languages, tooltips, keybinds, combat, missing sound packs/dependencies |
| Diagnostics | Existing read-only health and event accounting | Keep necessary SKIPs for no evidence, optional capture and unsupported client; temporary meter research route/check still present; feature summary currently returns SKIP without problem |
| Packaging | TOC missing Version metadata; footer says Version Test Build; README stale | Owner-approved version, artifact/package validation, license/asset review, release notes, public distribution readiness |
| Performance | Engineering passes and mock cleanup | Warmed in-game CPU/memory and repeated resource checks; no invented performance claims |

## Status
Audit is in progress. No claims of all features being live verified. Do not remove combat/secret-data gates, peer proof requirements, opt-in preferences or unsupported-client checks to obtain a green report. Temporary research retirement, useful diagnostic reasons, packaging and metadata require scoped changes and regression checks. New epoch test asserts no exchange on Dec 15, with exact boundary tests on Dec 25 for both mocked clients. CI pending for this checkpoint.

## Readiness repair checkpoint — 2026-12-09

Calendar CI 2d5d866 failed because a separate stress-test fixture still asserted the former Dec 15 epoch; updated that exact fixture in a335af7 without relaxing the boundary. The player calendar remains Dec 25 00:00 UTC. Fresh mounted Polestar 0.4.4.1 reference inspected (Polestar.toc metadata; Core/Init.lua version and player entry points). The release version has not yet been chosen; preserve development identity until deliberate release metadata approval.

Retired the remaining S24 meter experiment: removed its slash registration, runtime file, TOC entry and permanent SKIP provider. Historical support-report label remains allowlisted for old reports only; actual combat recording and production review metrics unchanged. Feature availability now checks the complete set of known capability statuses, returning PASS for a valid read-only projection, SKIP for missing/unknown evidence and WARN for reported problems. Technical details remain visible even on PASS. Expected peer waits/unsupported client features are not gameplay proof. Ranked/integrity scans show the opening date when the configured season is in the future; actual evidence checks remain unchanged. Added command and diagnostic regressions. Removed no player data; no new visible gameplay text, no catalog key additions, no version/competitive manifest changes. Latest CI and live retest pending.

Still open: exact release metadata/real patch notes (current demo catalog is explicitly fictional), release packaging and licenses, optional War Games captain exchange verification, real duels and persistence, private ranked test build and isolated data, multiplayer and Retail native spectator evidence. Do not enable unverified network paths merely to eliminate SKIP or change the ranked epoch again. No publication or changes to main.

### Development catalogue cleanup

Calendar correction a335af7 passed CI. The first research-retirement build failed because an offline probe test loaded its old installable path; the unchanged instrument is retained only under tools/community/fixtures with its detached tests (16217b6). No runtime TOC entry or slash route restored. Replaced the six fictional version entries with one actual development note describing the combat guard, rendering improvements, and approved Christmas calendar. Candidate metadata is not a release number; the existing renderer distinguishes candidate, demo, and released notes. Removed misleading unconditional DEMO search subtitle and fixed the note disclaimer for real releases. Added the nine new authored strings in all eleven localization catalogs and contract checks; native visual fit and translation quality still require live review. README now describes pre-release testing honestly. No final release version assigned, no release publication, no main changes. The official season and rating evidence rules remain unchanged. Latest exact-build CI pending.

### Release presentation wiring

Footer now reads validated installed version metadata from the existing UpdateNotices owner. Without an assigned numeric version the existing test-build label remains; with metadata the footer shows that exact version. BETA disappears only when the latest explicitly released changelog record matches the installed version, not for candidate or demo notes. Existing peer notice selection behavior unchanged. Added mocked presentation assertions for missing, invalid, matching, mismatched and candidate metadata. No official version assigned; recommend owner approve 1.0.0 for the first public release. No TOC version bump, publication or main change. Exact-build CI and native footer layout review pending.

Localization CI bfe9660 correctly rejected the old pinned Lithuanian key count after nine new development-note keys were authored. Verified the exact additions against the previous catalogue; advanced the fixed inventory assertion from 2743 to 2752, added an explicit required-key check, and preserved exact parity and nonempty-value checks across all eleven catalogs. Latest CI pending.

## R01 — feature activation and default audit (2026-12-09)

Baseline 105a34d / Actions 48269023934 passed. Fresh reference: Polestar 0.4.4.1 Core/Init.lua lines 941–1006 (shared defaults, saved-variable load ownership) and Core/Profiles.lua lines 6–24 (preserve existing choices, migrations before initialization). Reviewed actual Settings, Communication, CompetitiveStorage/Lifecycle/Scope, CombatRecorder, CombatReviewMetrics, DualReview, PublicProfile, ShowdownSession, TournamentSession, WarGames and FeatureCapabilities. No copied source.

| Player path | Source activation outcome |
|---|---|
| Local history and automatic review | Local recording true; recorder arms on PLAYER_LOGIN; actual observation still required |
| Ranked | Fixed competitive preference true; launch calendar Dec 25; population, clock, compatible peer and proof gates retained |
| Profiles and review exchange | Live V2/J2 routes registered; no ranked-date dependency; combat, session and identity requirements retained |
| Showdown | LIVE_ENABLED true, fixed preference true; compatible peer, HUD and eligible context required |
| Tournament | Production true; obsolete private-test route stays disabled; session/roster rules retained |
| War Games and spectator | Native Retail path, spectator and intro default true, Forever isolated; optional W1 captain exchange still deliberately closed pending private verification |
| Progression | Canonical history and validated replay owners; no secondary unlock ledger or automatic fake progression |
| Damage attribution | No verified client/build policies in CombatReviewMetrics; do not activate unverified totals |
| Optional preferences | Preserve saved choices; interface sounds, boundary sound, practice and reduced motion remain opt-in as previously approved |

Repairs: expanded existing module/load-order health check to cover required progression and multiplayer owners, callable boundaries, production gate state, disabled simulation path and client isolation. The scan does not call peer actions. Fixed readiness capability falsely reporting availability when preparation was disabled or unknown. Added runtime regression coverage for owner absence, missing method, gated Showdown, open simulation and client mismatch; added default contract assertions. No new settings, player UI, schema, calendar or transport change. Diagnostic detail English by existing support-report convention; reused Disabled in Options. Remaining R01 verification: exact-build CI and real client scan; optional captain exchange and meter policy require genuine separate evidence, not forced activation. R02–R09 remain pending. No new features until the prepared baseline is approved.


## R02 — fresh-install integration audit (2026-12-09)

R01 commit 5813a8c passed Actions 48270347986. Reviewed actual Settings loader, CompetitiveStorage pair preparation, CompetitiveLifecycle initial-entry and reload handling, Client detection, Localization initialization, Window first-open ordering and Handbook explicit acknowledgement. Polestar Core/Init.lua lines 976–1006 and Core/Profiles.lua lines 20–23 informed the lifecycle review. Existing Handbook runtime tests cover forced close/reopen, intentional finish and chapter availability. No new defect identified in these paths by source inspection.

Added an offline integration case using the actual Settings ADDON_LOADED callback and production storage/lifecycle in both mocked clients, starting from four nil SavedVariables roots. Tests unrelated load event isolation, correct client detection, preparation on initial world entry, language auto/override, empty review/history, tutorial pending/acknowledged, ordinary observed result fixture deduplication, explicit saved preference, reload, account-wide challenge progress and per-character history. No private data used, no production changes and no resets of actual player data. Exact-build CI and fresh live installation remain pending; R03 progression integrity follows after this checkpoint.


## R03 — progression integrity checkpoint (2026-12-09)

R02 f995041 passed Actions 48270958667. Rechecked mounted Polestar 0.4.4.1 Quests/Tracker.lua 1384–1400 (event-derived progress and dirty refresh), Quests/Timed.lua 525–539 (accepted-event clock ownership and refresh). Reviewed CompetitiveLifecycle.FinalizeObservation, PersonalHistory, CompetitiveStorage.RecordLocalObservation, Challenges.Observe, CompetitivePreview.Local, Achievements.Current/Evaluate, PersonalRecords, CareerMilestones, DuelistTitles, DuelistCollections, Objectives, EventAudit and notification producers. Existing code intentionally distinguishes broad local statistics (including observed retreats) from eligible standard knockout progression; unknown outcomes do not award wins; challenge repetition caps and calendar boundaries remain unchanged. Production tournament awards have a separate existing finalized-archive notification boundary; no additional observer added.

Expanded the R02 isolated initialization harness into an actual-owner progression chain for both mocked clients. Verify empty/locked state, duplicate final result rejection, first win, challenge counter, no ranked evidence before launch, two-win reward, history/statistics/achievement/title/effect/record/career/objective agreement, legitimate equip actions, reload/relog and character isolation, unknown-result exclusion and invalid-storage refusal without removing saved preferences. Mock only the existing refresh boundary for objective cache invalidation; no native UI or peer delivery evidence. No production changes, new feature or fingerprint change in this checkpoint.

Open readiness findings: the challenge catalogue still advertises two background rewards as artwork pending (100/400 daily challenges). Do not advertise them as usable or invent replacement artwork without a design decision. Live rating/placement, tournament awards, full Combat Review attribution and exchange remain dependent on actual tests. Exact-build CI pending. No claim that all progression is verified in WoW.

R03 CI 48272104013 failed in the new isolated integration fixture: the real local view reads MatchLedger capacity, but the fixture loaded neither that owner nor the full competitive read dependencies. Added the same production competitive module list already used by the earlier calendar fixture. No runtime source change or relaxed assertion. R03 verification pending.

## R04 — combat/API safety checkpoint (2026-12-09)

Fresh reference review: Polestar/Core/Compat.lua 38–51 (unreadable values), 330–344 (cooldown reads and combat guard), Core/Profiles.lua 439–464 (defer protected actions). WarGameHelper/WarGameHelper.lua 331–341 and Wargames/core.lua native explicit request paths checked for comparison; preserve explicit user actions, not their guards verbatim. Audited shared RuntimeSafety, DuelDetection range/launch, preparation/readiness, tooltip/profile menu, player showcase, HUD, Boundary, WarGames and spectator intro entry points. Existing combat range guard remains unchanged. Concrete defect: WarGames treated absent InCombatLockdown or readable nil as safe; separate native setup and ready-check preflights duplicated the check. Both now reuse one fail-closed Combat() predicate with the existing RuntimeSafety.Plain boolean contract. No changes to native payloads, captain exchange, settings, localization, or rating fingerprint. Offline regression asserts zero native player/host/ready calls for true, secret, malformed, nil, missing, throwing or inaccessible combat values, then permits ordinary preflight again on readable false. Also identified Boundary Flag() treating nonboolean results as false; track separately to avoid mixing lifecycle changes. R04 is not a full live taint certification; Retail native requests and live combat transitions require in-game testing. R03 fixture repair and R04 exact-build CI pending. No new features or changes to main.

### R03/R04 regression checkpoint — 2026-12-09

Last green baseline f995041 (run 48270958667). R03 dependency-repair run 48272798622 (53bd70e) and cumulative R04 run 48272996213 (bccb25a) both fail the same new fixture assertion at check_local_recording_runtime.lua:324; War Games runtime contracts passed in the latter run. Re-audited the actual CompetitiveLifecycle.Refresh guard, CompetitiveUI.Refresh/RequestRefresh and DuelHUD.InvalidateRank: the fixture provided RequestRefresh but omitted Refresh, so the real lifecycle never invoked the mock and the previously cached objective remained incomplete. Restore the actual two-method boundary in the fixture, assert exactly one invalidation through RequestRefresh for the accepted observation and its duplicate, and retain every existing progression assertion. No production changes. Previous R04 documented Polestar source review remains the reference; fresh archive lookup in the resumed conversation did not expose the archive. Do not advance Boundary safety or another readiness batch until this exact-build regression is resolved. R03/R04 full preflight and all live verification remain open. No version, fingerprint, data or main changes.

### R03 verified / R04 Boundary Assistant follow-up — 2026-12-09

Exact repair build 6ac6c2ed7fc134839f68ba1e2bdcc4cd3a8d109e, Actions [48273720265](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48273720265), job 148197902200: completed success, 54/54 preflight and 386 Python tests; actual first-install/progression integration on both mocked client kinds and War Games runtime contracts passed. R03 automated gate cleared, live gate open.

R04 targeted safety follow-up: Boundary's Flag previously converted nil and malformed values into false and omitted the shared access check. Adopt the existing RuntimeSafety.Plain typed boolean boundary, preserving readable true and false and returning nil for unavailable evidence. The preview and sound actions require explicit out-of-combat evidence; live position sampling requires explicit outdoor evidence. Explicit Refresh now applies the same outdoor gate as Receive, Tick and native crossing events and uses existing Halt cleanup. No change to estimates, position APIs, active standard duel combat support, native warning priority, appearance, settings, locale catalog, protocol, storage or competitive fingerprint. TOC already loads RuntimeSafety first. Regression cases cover true/nil/malformed/secret/throwing/missing/inaccessible flags, missing safety owner, explicit false recovery, no position reads or sound/preview activation on refusal, and teardown on lost instance evidence through tick, refresh and crossing. Existing model, UI and preview tests retained. Fresh Polestar archive lookup unavailable (current mount and file search); use the documented immediately preceding R04 Polestar Compat/Profiles inspection and existing shared safety owner, no reference code copied. Latest CI and real-client behavior still unverified. No further production change until exact-build CI resolves.

## Recovered original readiness sequence

The original December 9 readiness roadmap is distinct from historical feature IDs with the same labels.

| ID | Audit | Status at this checkpoint |
|---|---|---|
| R01 | Feature activation | Automated PASS; live gate open |
| R02 | Fresh installation | Automated PASS; live gate open |
| R03 | Progression integrity | Automated PASS; live gate open |
| R04 | Combat and API safety | Automated PASS; live gate open |
| R05 | Performance and stability | Automated PASS; live measurement gate open |
| R06 | Localization | Automated PASS; live gate open |
| R07 | Distribution cleanup | Automated package PASS; rights and live install gates open |
| R08 | Multiplayer preparation | Runbook prepared; private build and live gates open |
| R09 | Release preparation | Checklist ready; CI coverage PASS; publication blocked |

Keep December 15 private testing and conditional December 25 launch unchanged. No new release or version authorization.

### R04 verified / R05 performance and stability checkpoint — 2026-12-09

R04 exact build 705b42f74ec50a8e0bdcc87980120a4d3868a792, Actions [48274425107](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48274425107), job 148200348124: completed success, 54/54 preflight and 386 Python tests; Boundary model/lifecycle and instance suppression mocks passed. R04 automated gate cleared; live gate remains open.

Fresh mounted reference inspection: Polestar 0.4.4.1 Core/Perf.lua lines 150–199 (nested timing), 393–435 (opt-in probe, explicit teardown); EllesmereUI 9.9.6 EllesmereUIOptions/EllesmereUI_FramePool.lua lines 30–46 (generation and ownership), 1514–1535 (reuse). Audited existing PerformanceInspector, RefreshQueue, their runtime contracts and documented historical measurements. Follow existing measurement-first policy; no new sampler, hooks, pooling or polling.

Concrete lifecycle defect: if native script restoration fails or the slot cannot be read, PerformanceInspector previously discarded its wrapper identity and could wrap the old wrapper on the next recording. The existing inspector now retains only unresolved wrapper identity/original/token, retries cleanup before measuring the slot, skips unavailable slots, preserves newer owner-installed scripts, and uses an independent token rather than capturing the prior report in a stale wrapper. Dynamic bind clears old metadata only after successful native assignment. Existing opt-in 60-second recording, timer owner, callback timing, error propagation, privacy, labels and report format preserved. Regression exercises refused restore, unreadable slot, second recording, stale invocation and recovery, newer owner replacement and exact callback attribution. No reference code copied, settings, locale, art, gameplay, storage, protocol, version or competitive fingerprint changes. Latest exact-build CI pending. No claim of live CPU/heap improvement; further optimization requires real measurements. R05 remains open for measured performance/readiness evidence.

### R05 verified / R06 localization checkpoint — 2026-12-09

R05 exact build 4cb344eed3cea115de232edfc4e1be6e659c7b0e, Actions [48275417531](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48275417531), job 148203785468: completed success, 54/54 preflight and 386 Python tests; Performance Inspector normal and restoration-retry fixtures pass. R05 automated code checkpoint cleared; quiet/warm live CPU/memory and real client lifecycle measurement remain open, not certified. No further speculative optimization.

Fresh mounted reference inspection: Polestar/Core/Locale.lua lines 16–29, 65–89 (saved choice, reload and catalog ownership), EllesmereUI/EllesmereUI_Locale.lua lines 10–24, 61–84 (render boundary, fallback and format helpers). Reopened actual attached reference files; no reference code copied. Reviewed current Localization owner, spectator introduction/broadcast/preview, War Games and arena picker, diagnostics, Window, development notes and command text. Scoped literal lookup comparison finds no missing authored words in direct lookups on these surfaces; War Games separator-only "%s  |  %s" remains language-neutral. This is not a full dynamic-source or artwork audit. Read-only inspection of all eleven current catalogs confirmed 2752 entries each and 319 recognizable printf templates with matching token signatures, excluding the existing literal scale tooltip (Window uses Text, not Format); date display is separately handled. CI already verifies catalog parity and representative production lookups.

Fixed one concrete render issue: the isolated Retail spectator Options preview used Blizzard's native team captions instead of the selected addon language. It now resolves the two existing authored Team 1/Team 2 keys; no native roster, name, live scoreboard, font, visual geometry, gameplay or settings changes. Regression uses the real Lithuanian catalog with deliberately different native team globals, checks actual preview labels and preserves native globals. Added full-catalog recognized printf-token checks using the existing offline fixture. No new keys or changes to translations. R06 exact-build CI pending; native glyph/layout, dynamic copy, and translation quality review still open. No claim of every visible string translated.

### R06 verified / R07 distribution cleanup checkpoint — 2026-12-09

R06 exact build fd4b377af7c7b47ef096cb3f5d9ebe4064207b04, Actions [48276424369](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48276424369), job 148207306039: completed success, 54/54 preflight, 386 Python tests, 11 catalogs x 2752 keys and 3509 recognized printf template checks PASS. Live language/layout review remains open.

Directly inspected mounted Polestar 0.4.4.1 Polestar.toc 22–51, Core/Commands.lua 83–102 and 234–266, LICENSE 1–14, 51–53; EllesmereUI 9.9.6 EllesmereUI.toc 1–33 and license.txt 1–5. Preserve separate component ownership, explicit package metadata, reference attribution and player support tooling; no copied code. Existing private packager and package regression, runtime asset guards, both TOCs, optional Packs.lua and InterfaceAudio owner reviewed. Git tree: main 346 files / 48,467,021 bytes, optional sound addon 414 files / 7,051,418 bytes, no bundled fonts. Main install tree has no named fixture/tool artifacts; CareerBattleTested.png is legitimate career art, not a test artifact. Existing temporary command cleanup and asset tests remain intact; no broad deletion based on names.

Private packager now rejects empty members and unhydrated Git LFS pointers rather than creating apparently valid but incomplete installs. Extended its existing offline tests to independently verify every archived member against committed blob SHA, exact inventory, required notices, and exclusion of optional SoundPacks. Added optional audio manifest inventory test (127 countdown packs x 3, fight/results/interface cue owners, Ogg headers, single TOC load path, dependency and no unexpected files). No distribution performed; no production code, runtime files, TOC or version changes. Exact-build CI pending.

**Release blocker:** detailed rights checkpoint appended to ASSET_PROVENANCE.md for all five bundled main sounds and the optional 412-file audio collection. Private possession or reference-addon permission is not public audio redistribution clearance. Keep the optional addon out of any public package; main audio and broader art/license review also need clearance or approved replacements. Existing repository exposure needs owner review separately; no history rewrite or asset removal authorized here. R07 package-integrity audit is distinct from public release approval; never mark rights verified from a green CI result. No changes to main, release date, gameplay, data, localization or competitive fingerprint. Optional SoundPacks Interface 120105 differs from main 120107; metadata update is deferred to owner-approved release metadata, live compatibility still open.

### R07 verified / R08 multiplayer preparation checkpoint — 2026-12-09

R07 exact build 69408e956fa983ed9889d3816edf3231f0ec1c07, Actions run 48277467636, job 148210875189: 54/54 preflight and 388 Python tests passed, including package and optional audio inventory. Rights and live install gates remain open.

[December 15 multiplayer runbook](MULTIPLAYER_VERIFICATION.md) prepared against current source and freshly reopened Polestar Party/PartyChat and EllesmereUI ProfileSync references. It documents prerequisites, isolation, separately authorized private epoch/manifest build, twelve cases, evidence and stop rules. No production changes, no early activation, no private branch or ZIP, no live testing. Preparation is not a multiplayer PASS. Current Christmas epoch and remaining release blockers unchanged.

### R09 — Final release preparation checkpoint — 2026-12-09

Source inspected directly from mounted Polestar 0.4.4.1: Polestar.toc 1–33, Core/Init.lua 13–16, Core/Update.lua 691–695 (installed version versus release stage, honest update status). EllesmereUI 9.9.6: EllesmereUI.toc 1–12, EllesmereUIForeverEssentials_Camelot.toc 1–10, EllesmereUIOptions.toc 1–10 (explicit per-component version and client compatibility). Adopt these principles through existing DR owners only. No reference code or assets copied.

Current actual player source: main TOC Interface 120107,16001; optional sound TOC 120105,16001; neither has approved Version. UpdateNotices.Parse accepts canonical three-part numeric metadata, and GetBuildPresentation requires matching real release record with demo=false and candidate not true. PatchNotesData contains one BETA candidate, not published history. No version/stage/TOC/season edits in this checkpoint. The current December 25 UTC epoch is a calendar gate, not a publication mechanism.

Last green automated source 69408e956fa983ed9889d3816edf3231f0ec1c07, 54/54 preflight and 388 Python tests. Compared complete tracked blob inventories against 0090bc977a577b03000950527d1f6bc002a95dfd: only docs/PLAYER_READINESS.md, docs/RELEASE_VERIFICATION.md and docs/MULTIPLAYER_VERIFICATION.md differ. Docs-only commits did not trigger workflow; do not claim exact-build CI for those commits. Existing workflow omitted optional SoundPacks and required packaged notices (LICENSE and ASSET_PROVENANCE.md) from push paths; add these inputs to existing develop-only trigger, with offline regression. No new workflow, schedule, permission, deployment, release action or runtime changes. Exact CI for this change still pending.

Corrected stale patch-note template and clarified private early-epoch rehearsal isolation: this repository is public, so no publicly pushed branch or fork can be considered private. A local committed revision in an isolated checkout is sufficient for existing offline preflight and private packager; separately authorized private CI is optional, not available or created by this checkpoint. Do not mix private epoch or test SavedVariables with public candidate.

#### Release decision register (canonical gate summary, not new independent verification IDs)

| Gate | Authority | Current status |
|---|---|---|
| Automated regression and final candidate identity | B01, READINESS/R01–R07, existing preflight evidence | Last verified source green; final candidate not selected |
| Local gameplay, storage, combat safety, UI, performance, localization, install | B–F, READINESS live items and subsystem checks | Live evidence incomplete |
| Private ranked and peer rehearsal | A04/A05, D, READINESS/R08, MULTIPLAYER_VERIFICATION.md | Plan ready; isolated build and actual two-account test pending |
| Sustainable retention, late conflict handling, provenance and season policy | A01–A03 | Engineering decisions open; no silent waiver |
| Additional peers and client-specific native gameplay | D06, G, tournament/Showdown/review checks | More independent participants needed; W1 excluded and remains disabled |
| Audio/artwork permissions, source and attribution | I02, READINESS/R07-RIGHTS, ASSET_PROVENANCE.md | BLOCKED; no optional audio distribution or implicit GPL clearance |
| First release version, actual interface compatibility, localized release copy and honest update metadata | I03–I05 | Owner approval and live checks pending |
| Final scope, evidence and publication | I06 | NOT AUTHORIZED |

#### Execution order after preparation

1. Preserve green player baseline. December 15 runbook starts on the unchanged Christmas build for local observations. Only separately approved isolated committed rehearsal may use Dec 15 epoch; restore original storage and player build afterward. Keep reports sanitized.
2. Resolve confirmed defects with one-owner changes, exact preflight and repeated affected real-client tests. Resolve A01/A02/A03 rather than equating green tests with trust/finality/retention. If a capability cannot be verified or supported, obtain owner approval to gate or exclude it and document the limitation; do not silently ship it as verified.
3. Resolve rights for all packaged material and existing public repository exposure. Obtain evidence or approved cleared replacement, including main sounds; optional sound addon excluded unless cleared. Retain required license/notices and source.
4. Only with owner approval, choose canonical X.Y.Z and verified client interface values. Coordinate TOC, existing release record and localized copy without false publication claims; keep development presentation until the real release is approved. No version string chosen here. Review current client builds rather than copying reference addon numbers.
5. Freeze exact candidate commit, tree, manifest, and scope. Run matching-build preflight, create reproducible private ZIP with existing tool, record SHA256, install fresh and upgrade from the same package on both clients. Reopen affected live cases after changes. Verify update notices and actual release presentation at approved transition; retain evidence independently of expiring CI artifacts.
6. Review all gate evidence and obtain explicit owner approval before any main merge, tag, public ZIP, release or distribution. Target Dec 25 remains conditional, not a deadline that overrides blockers. If tests cannot finish or a blocker remains, postpone publication or separately approve a narrower verified scope; do not open public ranked prematurely or modify the calendar without approval.

R09 preparation checklist ready, not release-ready. R01–R07 have automated checkpoint evidence; R08 and R09 plans exist, but no actual private multiplayer verification or publication authorization. Stop speculative production changes unless there is a specific measured defect or release blocker with approved scope.

## Final engineering protection audit — authorized 2026-12-09

Scope F01 retention, F02 competitive integrity, F03 offline multiplayer stress, F04 privacy/security, F05 recovery, F06 media clearance, F07 isolated test preparation. These are audits, not authorization for new player systems, data policies or release. R09 exact source d2fbb11e21d42f4ea834f6cbe7e186041adbbb55, Actions 48279268144 job 148217141202: 54/54 preflight and 389 Python tests PASS, including push coverage. Later register commit documentation only; no live proof.

### F01 — Capacity boundary checkpoint

Fresh source inspection from mounted Polestar 0.4.4.1 Core/Profiles.lua lines 81–85, 117–122, 324–350, 510–549 (explicit limits, detached copies, migration registry); Quests/Party.lua 89–93, 113–160 (bounded messages). EllesmereUI 9.9.6 EllesmereUI_ProfileSync.lua 44–49, 118–173 (pure read and selective copies). Do not apply settings-profile eviction or quest snapshot replacement to competitive evidence. Actual DR PersonalHistory, MatchLedger, CompetitiveStorage, CompetitiveLifecycle, CompetitivePreview/UI, Challenges, Diagnostics and existing stress suite inspected. No reference code copied.

Findings: local history is capped per character/client at 8192; shared evidence is capped at 8192 IDs per client/population, not per season or player. Both refuse new records, preserve old evidence; no silent rolling deletion. At full local history the production write refuses before challenge progression and session derives from saved rows; ranked preflight blocks either full store. Shared capacity affects the whole known population. Existing leaderboard warns near/full shared capacity; personal header reports full only, and Health/Competitive storage currently checks schema readiness, not remaining capacity. Track accurate capacity warnings as a focused follow-up; no UI modification in this checkpoint.

R09 exact offline measurements at 8192: Forever/Retail scoped peer reopen 337.14/330.40 ms, seasonal replay 323.44/350.09 ms, local paged reopen 122.72/126.05 ms, local full statistics 19.62/19.80 ms. These are synthetic stock Lua CPU times, not WoW frame times or peak heap. Peer reopen net retained ~8.4 MiB and local paged reopen ~18.8 MiB in that fixture. Do not extrapolate to production or raise caps blindly.

Extended existing stress suite with actual LOCAL storage owner via injected fixture roots at last available slot; checks near/full history vs empty ledger, accepted final observation and account challenge credit, duplicate and overflow refusal without writes, reopen, exact first/last rows, session tally and retained challenge progress on both mock clients. Existing full flat/compact/paged evidence, correction and sync tests retained. No production code, limit, saved format, gameplay, language, manifest or settings change. Exact CI pending; no claim that capacity protection has passed yet.

A01 still open. Next decision: separate personal archive retention from shared ranked evidence; retain exact history and correction semantics until owner approves a sustainable archive/finality design. Neither destructive pruning nor an arbitrary larger limit is an acceptable default. F02–F07 pending. Do not claim unlimited history, global completeness, or cheating determination.

### Bundled F01–F03 checkpoint — 2026-12-09

F01 exact build bd5efc2c559b6e225b7eb8368428c1e4b66125ed, Actions 48280994237 job 148223206097 completed success: 54/54 preflight, 389 Python tests; actual LOCAL capacity transaction fixture passed for both clients. Reopened Polestar Core/Profiles.lua 324–350, 510–549 and Quests/Party.lua 9–23, 89–160; EllesmereUI_ProfileSync.lua 118–173 (bounded sender/version data and detached copies); no reference code copied.

F01 follow-up: existing Competitive storage health check now queries existing capacity projection and distinguishes normal, approaching limit, full and unavailable. WARN rather than corrupt-storage FAIL for valid full stores. Detailed numeric counts remain local, fixed public support label/status unchanged; no new check, poller, setting or data write. Technical diagnostic detail remains English as existing provider details. Tests cover both capacity owners and report privacy. Does not extend retention.

F02: inspected MatchLedger Stage/MergeBatch, LeaderboardSync Observe/MergeSaved/Receive, CompetitiveStorage commit, CompetitiveIntegrity and lifecycle late-claim policy. Added actual scoped PEER offline full-capacity page containing both new ID and a correction: atomic rejection must preserve exact evidence, revision and delta digest. Correction alone accepted; duplicate correction does not change revision. Preserve two canonical variants policy, no claims of authenticated origin or global completeness. A02 remains open for contradictory single claims and trust/finality; cannot safely invent evidence. No rating, wire, cap, retention or policy change.

F03: existing 8192-record transfer and three-node 384-ID convergence fixture already covers substantial simulated data; add scoped PEER adapter interrupted audit with wrong sender, duplicate fragment, simultaneous busy responder, expired transfer, fresh token, stale fragment, reversed delivery and exact convergence. Cancel prevents later delivery changes; scope and completeness stay honest. All offline isolated claims; actual client transport and larger independent group tests remain open. No new runtime network path. CI pending for this bundle. F01–F03 audit checkpoint is not closure of A01/A02 or live multiplayer.

Next F04/F05 privacy and recovery, F06 rights clearance (owner evidence needed) and F07 isolated rehearsal preparation. No arbitrary optimizations or feature expansion.

### Bundled F04–F05 checkpoint — 2026-12-09

F01–F03 exact build 9e97fd239d1623e1af7656912a834d040993c712, Actions 48281707724 job 148225732558 completed success: 54/54 preflight and 389 Python tests; storage capacity health, full scoped peer page atomic refusal/correction deduplication and interrupted scoped PEER retry fixtures pass for both configurations. A01/A02 and live gates remain open.

Fresh mounted reference inspection: Polestar/Quests/Party.lua 1247–1288 (secret/channel guard, roster-bound sender), Core/Profiles.lua 510–560 (migration ownership); EllesmereUI_ProfileSync.lua 32–80, 118–173 (exclusion registry, detached copy). Keep DR transport as one boundary and settings/competitive storage as separate owners; do not copy source or migrate historical records on speculative evidence. Reviewed Communication, RuntimeSafety, Presence, PublicProfile, Settings review storage, CompetitiveStorage and existing fixtures. Public profile sends curated appearance and bounded aggregates only, raw history and rating evidence excluded; invalid storage suppresses stats. Public sharing is intentional; sender-provided GUID when unobservable is a correlation field, not authenticated identity. No promise of malicious-client resistance.

F04 fix: native receive previously only checked sender type/nonempty; unify incoming/outgoing address validation using existing 160-byte/control/delimiter and shared accessibility contract. Preserve valid native UTF-8/surname/realm text and protocol-specific sender matching; no new routes, payload formats, rate limits, privacy preferences or traffic. Tests malformed/secret addresses in both client profiles, valid text and fixed callback failure diagnostic without payload or sender. No arbitrary changes to sharing policy.

F05 fix: ReviewStore header validates recent metadata but saved entries are checked separately by health. FindReview could fall through a damaged non-table saved value to recent or convert a malformed/oversize saved note into empty text; editing/pinning could replace that original. Reuse existing saved-entry health predicate at targeted access and metrics staging; refuse implicit replacement and preserve original malformed entry, unaffected IDs still usable. No scanning every recording on each read, migration/format/retention changes, automatic repair, deletion policy changes or new UI. Test false/string malformed saved entries and invalid/oversize notes, write refusal, unchanged original, unrelated review and restored valid note edit. Not a complete record-content audit; explicit saved-copy delete remains existing behavior. Existing whole-root and migration fixtures retained.

Both core files are covered by the advertised build fingerprint; regenerate via exact committed Git blob IDs and the existing manifest algorithm, no version/epoch change. Existing matching-build negotiation will reject older fingerprints by design. Exact CI pending; no live privacy or data recovery certification. No new player text; existing technical diagnostics unchanged. F06 rights clearance remains dependent on genuine owner permission evidence; F07 private local rehearsal authorization/build still pending.
