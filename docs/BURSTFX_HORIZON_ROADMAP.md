# Duels Reimagined — BurstFX and Horizon Suite inspiration roadmap

Established 2026-12-06. Owner requested a new, uncapped brainstorm: first Handi's BurstFX, then Horizon Suite; include visual, technical, duel-specific and adjacent PvP systems. **56 distinct candidates (25 BurstFX, 31 Horizon). All are IDEAS / UNDECIDED.** The owner authorized research, brainstorming and saving the roadmap, not implementing the candidates. No runtime, asset, version, manifest or release changes are authorized by this document.

## Resume here

- **Next candidate: st evidence here..** H20 skipped by owner.

- **Next candidate: B09 — integrated burst comparison extension / IMPLEMENTED-UNTESTED.** B08 visual layout accepted by owner on 2026-12-06; live aura evidence remains unverified. B08 visual polish baseline `49328f3` passed workflow 47660645347. Temporary visual sample and command removed in this cleanup; offline regression fixtures retained.
- B04 visual behavior accepted; B05 reverted by owner; B06 interface click feedback accepted (live duel audio arbitration still unverified); B07 permanently skipped (BurstFX reference only).
- Source baseline: `922a94d892ccbfbfc4fc966655baae31b95a3c9a`, matching workflow [47639374375](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/47639374375) completed success. S23 visual cleanup complete; S24 offline analytics preparation automated PASS, production collection/attribution still gated on real evidence. The separate [Social Diary roadmap](SOCIAL_DIARY_ROADMAP.md), [S24 evidence gate](S24_METER_RESEARCH.md) and [release register](RELEASE_VERIFICATION.md) remain authoritative for their scope.
- Owner can perform solo in-game UI checks; two-account verification planned for December 15, 2026. Peer or live aura evidence must not be certified from visual samples. Work only after explicit authorization. Do not revive skipped/deferred older candidates by renaming them; explicitly reconsider where noted. Release blockers outrank optional expansion. No release/main merge or new public feature claims.
- For every candidate: inspect relevant Polestar source first, then Social Diary (standing instruction) and the originating reference; inspect actual DR owner/callers and client APIs. Discuss purpose, UI, behavior, empty/error states, settings, dependencies/exclusions, risk and tests. Major visual work requires realistic in-game concept approval then explicit build permission. Use one owner; no unapproved extras. Record commit and exact test evidence. After two regression-producing fixes stop/re-audit last verified baseline. Keep temporary samples isolated, remove after acceptance, keep offline tests outside installed addon.

## Reference survey and boundaries

Archives supplied by owner: Polestar 0.4.4.1 (primary), Social Diary 4.2.4 (secondary standing review), Handi's BurstFX v0.1.0 Build 1004bugfix, Horizon Suite v6.17.0. Selective source inspection, not installation or live execution. File inventory and relevant excerpts were reviewed; further per-candidate code/API inspection is mandatory before design/build. No code or asset copied. Permission to learn/adapt is not an unlimited redistribution license; record actual license/notice review before any reuse. Some candidates are original extensions suggested by observed patterns, not features implemented in the reference addon.

- **Polestar first:** Core/Profiles.lua 1–130 (one active settings table, scope, bounded typed import and undo); UI/Toasts.lua 214–350 (stack/lifecycle); UI/JourneyPanel.lua 663–747 (refresh/layout); UI/Trackers.lua 1–14, 59–70 (shared visibility/appearance); UI/LayoutCard.lua 1–14, 90–102 (preview snapshot); UI/QuickSettings.lua 1–12, 95–105; Nav/Journey.lua 1–14, 108–118; Nav/Pins.lua 1–14, 186–197; Maps/TravelPins.lua 1–14, 154–164; Gear/Tooltip.lua; Core/Search.lua 1–14, 406–417; UI/Welcome.lua 1–14; Polestar_Options/UI/Preview.lua 911–979 (isolated host/size). Adopt ownership, bounded read-only projections, context and restoration. Avoid copying complete skins/routes/guide engine or overriding the player's native UI.
- **Social Diary second:** UI/Windows/Reunion/Queue.lua 1–155 (bounded queue, stale timer generations, combat); Capture/Matches.lua 1–14, 231–284, 506–514 (actual observed PvP sessions, not duel attribution proof); Core/People.lua 1–14 (versioned derived index); Core/Events.lua 1–14, 164–175 (real unregister); UI/Kit/List.lua 180–192, Pool.lua 27–38 (bounded reuse). Do not build another diary/notification owner.
- **BurstFX:** DeveloperArchitecture.md and the selected files named below. Effect ownership, factual CDM edges vs cosmetic timing, successful-cast gate, character/settings boundaries, audio lifecycle, report triage, isolation/leak/repair, calibrated mover and subtle UI polish. Do not transplant its class-effect engine, CDM CVar bootstrap, per-spec profile engine, automatic repair, or expensive permanent scan. Its code is not proof of DR client compatibility.
- **Horizon:** README plus selected source below, notably Platform.lua 1–18, 74–110: a namespace can exist even if the feature is absent; Focus run tracker uses wall-clock session identity, event-driven projection; Echo uses structured conversation state and dirty redraw; Vista uses map APIs; Insight/Essence render identity/gear; Augment styles/alerts; dashboard previews/news/guide. Adopt relevant patterns, not a general quest tracker, chat replacement, character sheet, minimap replacement, auto vendor, loot UI, or duplicated game notifications. Horizon's beta/API claims are source observations, not live verification of our current build.
- **Current DR comparison:** source tree inventory; inspected UI/Motion.lua, DuelCountdown.lua, VersusClash.lua, DuelResult.lua, EditMode.lua, OptionsPreview.lua, AccessIcons.lua, AddonStatus.lua, ProfileMenu.lua, Feedback.lua, PreparationUI.lua, TournamentOverview/Organizer/Player/Host.lua, WarGamesArenaPicker.lua, Core/PerformanceInspector.lua, DiagnosticAudit.lua, PreparationRules.lua, AbilityKnowledge.lua, Presence.lua, WarGames.lua, HistoryRecap.lua, and prior roadmap/verification records. Existing native View Duelist Profile menu is already implemented; no duplicate proposed. Existing bronze UI, Studio, Handbook, S22 notifications, S23 comparison and S24 closed collection policy are retained.
- Complexity labels are estimates, not test results. “High potential” means substantial player value **if feasibility is proven**, not recommended pre-release activation. Critical candidates are safety/verification ideas, not automatic permission to reopen code. File references are archive-relative leads; uninspected implementation details must be checked before approval.

## Quick index
| ID | Idea | Area | Priority | Complexity / main gate | Decision |
|---|---|---|---|---|---|
| B01 | Coordinated Duel Effects | Visual / technical | High | Medium; cancellation and combat tests | AUTOMATED PASS |
| B02 | Complete Duel Flow Preview | Visual / UX | High | Medium | AUTOMATED PASS |
| B03 | Screen-Safe Effects | Visual / accessibility | High | Medium; resolution QA | SKIP |
| B04 | Effect Color Designer | Visual / customization | Medium | Low–medium | SOLO UI VERIFIED |
| B05 | Presentation Timing | Visual / motion | Medium | Medium; timing boundaries | SCRAPPED |
| B06 | Intelligent Audio Coordination | Technical / UX | High | Medium; live audio verification | SOLO UI VERIFIED; live duel audio pending |
| B07 | BurstFX Integration | New optional integration | High | Medium–high; two-addon test | SKIP |
| B08 | Personal Burst Window Analysis | Duel-specific / research | High potential | High; research and live verification | VISUAL VERIFIED; live evidence pending |
| B09 | Burst Window Comparisons | Duel-specific / analytics | High potential | High; depends on B08 | INTEGRATED; LIVE EVIDENCE PENDING |
| B10 | Improved Preparation Context | Duel-specific / UX | High | Low–medium | UNDECIDED |
| B11 | Advanced Layout Calibration | Visual / tools | High | Medium | UNDECIDED |
| B12 | Interactive Landing Artwork | Visual | Medium | Medium; measure before retaining | UNDECIDED |
| B13 | Settings Change Feedback | Visual / UX | Medium | Low | UNDECIDED |
| B14 | Personal Presentation Profiles | Customization / reconsideration | Medium | High; storage scope and earlier decision | UNDECIDED |
| B15 | Handi Addon Family | Community / visual | Medium | Low | UNDECIDED |
| B16 | Feature Capability Intelligence | Technical / player UX | Critical | Medium; cross-client evidence | UNDECIDED |
| B17 | Shared API Safety Contracts | Technical | Critical | Medium; targeted regressions only | UNDECIDED |
| B18 | Intelligent Diagnostic Triage | Technical / support | High | Medium | UNDECIDED |
| B19 | Missing and Duplicate Event Detection | Technical | Critical | Medium | UNDECIDED |
| B20 | Resource Leak Sentinel | Technical / performance | Critical | Medium; actual WoW resource tests | UNDECIDED |
| B21 | Safe Layout Recovery | Technical / recovery | High | Medium | UNDECIDED |
| B22 | Storage and Migration Protection | Technical / data | Critical | High; storage and manifest tests | UNDECIDED |
| B23 | Media Pack Intelligence | Technical / visual | High | Low–medium | UNDECIDED |
| B24 | Localization Preparation | Accessibility / technical | High | High; translation and client verification | UNDECIDED |
| B25 | Advanced Release Evidence | Technical / release | Critical | Low–medium; documentation and CI | UNDECIDED |
| H01 | Duelist Objective Tracker | Duel-specific / UI | High | Medium | UNDECIDED |
| H02 | Contextual Quick Actions | UX | High | Low–medium | UNDECIDED |
| H03 | Personal Practice Sessions | New duel system | High | Medium–high | UNDECIDED |
| H04 | Reusable Practice Routines | New duel system | Medium–high | Medium; H03 relationship | UNDECIDED |
| H05 | Sparring Lobby | Major new system | High potential | High; peer gate | UNDECIDED |
| H06 | Opt-In Challenger Availability | Major new system | High potential | High; privacy, transport and peer verification | UNDECIDED |
| H07 | Practice Event Gatherings | Major new system | High potential | High; new product scope | UNDECIDED |
| H08 | Team Lineups and Practice Rotations | Major new system | High potential | High; Retail native and Forever limits | UNDECIDED |
| H09 | War Games Practice Worksheet | PvP / new feature | High | Medium; native result attribution optional | UNDECIDED |
| H10 | Arena Practice Briefing | PvP / visual | Medium–high | Medium | UNDECIDED |
| H11 | Tournament Participant Journey | Tournament / UX | High | Medium; live peer state | UNDECIDED |
| H12 | Organizer Control Room | Tournament / UX | High | Medium–high; multiplayer state | APPROVED |
| H13 | Community Sharing & Invitations | Community / PvP | High | Medium | APPROVED |
| H14 | Duel Rendezvous Pins | Duel-specific / map | Medium–high | Medium–high; API and privacy | UNDECIDED |
| H15 | Duel Self-Highlight | Gameplay accessibility | Medium | Medium–high; API/CVar verification | UNDECIDED |
| H16 | Equipment Readiness | Duel-specific / QoL | Medium–high | Low–medium | UNDECIDED |
| H17 | Gear Difference Review | Combat Review / visual | High | Medium | UNDECIDED |
| H18 | Native Player Tooltip Duel Summary | Duel-specific / UI | High | Medium–high; native tooltip API/identity | UNDECIDED |
| H19 | Intelligent Tooltip Placement | Visual / UX | Medium | Low–medium | UNDECIDED |
| H20 | Pending Invitation Drawer | New interaction / reconsideration | Medium–high | High; cross-owner stale state | UNDECIDED |
| H21 | Competitor Roster Tiles | Visual / PvP | Medium–high | Medium | UNDECIDED |
| H22 | Expandable Detail Rows | Visual / UX | Medium | Low–medium | UNDECIDED |
| H23 | Adaptive Studio Preview Dock | Visual / UX | Medium–high | Medium; layout QA | UNDECIDED |
| H24 | Community and Release Stories | Community / visual | Medium | Low–medium | UNDECIDED |
| H25 | Contextual Feature Guide Cards | UX | Medium | Low–medium | UNDECIDED |
| H26 | Semantic Toast Framing | Visual | Medium | Low–medium | UNDECIDED |
| H27 | Scoped UI Refresh Batching | Technical / performance | Critical | Medium; measured only | UNDECIDED |
| H28 | Reusable Row Pool Contracts | Technical / performance | High | Medium | UNDECIDED |
| H29 | Personal Practice Circles | New social / local system | Medium–high | Medium | UNDECIDED |
| H30 | Shareable Event Recap | Community / reconsideration | Medium–high | Medium; consent and data scope | UNDECIDED |
| H31 | PvP Practice Journal | Major new system beyond duels | High potential | High; scope, client API and live tests | UNDECIDED |

## Recommended shortlist (subjective, not approvals or reordered queue)

- **Visual / UX:** B01, B02, B03, B11, H01, H11, H17, H21.
- **Engineering / release quality:** B16–B20, B22, B25, H27–H28. These address actual safety and verification boundaries; don't force broad refactors.
- **Duel-specific:** B08–B10, H01, H03, H05–H06, H16–H18. Personal burst evidence is separate from S24 damage recovery.
- **Ambitious new PvP directions:** H05–H09, H31. Scope private practice first; new peer features, gameplay APIs and persistence require separate design and live tests.
- **Earlier decisions explicitly revisited:** B02 (R18), B14 (R23), B21 (narrow alternative to R15), B24 (R22), H14 (narrow R12 alternative), H20 (S22 no additional inbox), H30 (narrow R13 alternative). They are not approved.
- **Not recommended:** replace Blizzard chat/character/minimap/quest tracker; automatic messaging, broad CVar changes, opponent cooldown/DR guessing (R07/R08 skipped), unrelated auto-vendor/loot systems, more achievement/reward toasts, revived Academy, battle pass, generic skin packs, replaying hidden combat log, fake duel or PvP results. Do not duplicate existing rank, tournament, notifications, profile, history, recorder, storage or communication owners.

## BurstFX — detailed decision queue

### B01 — Coordinated Duel Effects

**Decision / status:** PROCEED / AUTOMATED PASS (2842162, CI 47642520176, 34/34; live verification pending). **Area:** Visual / technical. **Priority:** High. **Complexity / gates:** Medium; cancellation and combat tests.

- **What / behavior:** One presentation arbitration policy for the existing confrontation, countdown, FIGHT, result, notification and tournament/showdown effects.
- **Why useful:** Avoid stacked flashes, leftover overlays and sounds fighting each other; make each duel feel intentional.
- **How we would improve/adapt it:** Keep DuelDetection as factual owner, Motion as animation owner and each existing renderer. Define exclusive visual lanes, priorities, cycle/generation cleanup and reduced-motion behavior; ordinary notifications retain their queue. Do not copy BurstFX's single-global-effect lock or change duel timing.
- **Reference leads and existing owners:** Core/EffectCoordinator.lua 56–137; Core/Audio.lua 18–27; DR UI/DuelCountdown.lua, DuelResult.lua, Notifications.lua, VersusClash.lua, Motion.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

#### Proposed B01 behavior contract — 2026-12-06

Re-inspected Polestar UI/Toasts.lua 214–390 (bounded placement, independent toast hide/enter/leave, sandbox attachment); Social Diary UI/Windows/Reunion/Queue.lua 30–105, 128–154 (one-card queue, showing-generation guard, combat defer and dedup); BurstFX Core/EffectCoordinator.lua 17–137 (identity, priority, preemption, cleanup, no repeated same-owner activation), Core/Audio.lua 18–27 (factual lifecycle rather than aesthetic timing). Compared actual DR UI/DuelCountdown.lua 311–391, 555–693; UI/DuelResult.lua 142–159, 219–313; UI/Notifications.lua 306–342, 436–601; Core/CountdownAudio.lua 226–320; UI/Motion.lua 1–119. No code copied. Source inspection only, no live observation.

- Preserve existing ranked VS panels **together with** countdown digits below them (current ShowStage behavior); no new intro delay or art replacement. Ordinary unranked countdown remains unchanged. FIGHT clears intro visuals and retains existing deadline and bounded audio tail. Real gameplay and HUD always outrank decorative overlays.
- Confirmed source-level gap: notification Blocked checks detector idle, combat and instance, but does not check visible/pending result presentation. A notification and a result can both become eligible after the same terminal duel or regen event. Countdown/result/boundary already have some direct coordination and shared audio ownership; retain it rather than build duplicate animation/audio engines. Actual visible overlap has not been tested.
- Proposed visual policy: one central presentation lane for intro/countdown/FIGHT/result (existing intentional VS+number composition), one edge-effect lane with boundary warning above cosmetic intro/result pulses, existing notification lane. Normal tournament/showdown gameplay HUD stays visible and responsive under all policies. No global exclusive lock across all visual elements. New verified duel cancels stale prior decorative presentation; actual authoritative warning may appear promptly even if a decorative effect is suppressed. Preserve approved victory/defeat and notification art.
- After an eligible result, use a short event-driven reservation for the existing result owner until it shows, declines, expires under its existing five-second pending recovery, or cancels. Avoid callback-order race with the queue. Hold ordinary celebration/reward/update presentation until result releases. Important actionable warnings retain existing priority and relevance; never let a decorative lease suppress a boundary warning or critical action. Already-visible notifications pause/resume with remaining expiry, never replay sound or re-award. Do not lose or reorder queued items except existing priority/dedup/expiry policy. Result visuals disabled/unavailable/unobserved => no unnecessary wait. Existing result duration and sound choices unchanged.
- Generation/identity checks and idempotent releases protect new cycles from stale timers, frame stalls, repeated events, cancellation, combat transitions, logout/world and previews. No permanent polling or additional tween clock. Motion owns interpolation; existing audio owners retain handles; B06 broader audio redesign is separate. Any temporary preview remains isolated (B02 separate).
- No new settings, assets, SavedVariables, networking, rank/history/achievement changes, gameplay timers, interface redesign, or external BurstFX dependency. Existing Reduce Motion, HUD visibility, result and notification options remain authoritative.
- Proposed focused implementation order: reservation/release handoff contract first, result/notification coordination second, then check existing intro/edge cleanup contracts and change only proven gaps; each affected path tested before next change. Offline scenarios: both subscriber orders, duplicate finish, new challenge during result, no result/disabled result, combat-delayed result success/expiry, stale completion and timer cancellation, warning priority, Reduce Motion, disabled audio, existing preview isolation, normal/series/tournament presentation, resource return to warm baseline. Retail/Forever live appearance/audio and actual cancellation/multiplayer paths remain December 15 verification gates. Inspect exact callers/load order before edits. No major new art concept needed for this behavior-only proposal; any requested redesigned visuals need separate in-game concept approval.

**Approval gate:** owner to approve the above design and explicitly authorize implementation. No runtime changes made. B02 remains undecided until B01 disposition.

### B02 — Complete Duel Flow Preview

**Decision / status:** PROCEED / AUTOMATED PASS (9051780, workflow 47643056186 success; live verification pending). **Area:** Visual / UX. **Priority:** High. **Complexity / gates:** Medium.

- **What / behavior:** Play one isolated sample sequence from invitation through result inside the existing Options Studio.
- **Why useful:** Lets players see how their chosen countdown, audio, effects and result look together without finding an opponent.
- **How we would improve/adapt it:** Reuse the same embedded renderers and existing preference values. Preview owns its own clock and cancel action, never detector events, fake duel records, achievement/rank changes or live audio handles. Keep individual previews. B01 contract first if required. This is a narrower reconsideration of R18 unified preview, not automatic approval.
- **Reference leads and existing owners:** Core/EffectCoordinator.lua; UI/PresentationMover.lua 644–688; UI/CustomSettings.lua preview/test sound paths; Polestar_Options/UI/Preview.lua 911–979; DR UI/OptionsPreview.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

#### Proposed B02 behavior contract — 2026-12-06

Owner selected Proceed. Reopened Polestar_Options/UI/Preview.lua 911–979 (isolated clipped preview host and fit-to-room geometry), Social Diary UI/Windows/Reunion/Queue.lua 30–100 (generation-guarded callbacks and lifecycle cleanup), BurstFX UI/PresentationMover.lua 644–688 (preview lifecycle serial), Core/EffectCoordinator.lua 56–137 (scoped activation, ownership and release). Inspected actual DR UI/OptionsPreview.lua: existing Effect and State selectors, clipped viewport, Sync sounds, embedded countdown/ranked/result/notification renderers, shared Motion, CanPlay idle/combat check, Stop and hide/event cleanup. No copied source. Existing preview is already a useful foundation; no second Studio or live detector simulation.

- Add one Full Duel Flow entry in existing Effect selector; show a compact mode selector (Unranked / Ranked / Showdown) and outcome selector (Victory / Defeat), using existing controls and responsive layout. Keep all current individual previews. No background screenshot, new character art, or independent settings area. One Play/Stop button and short phase caption; use current artwork and settings only.
- Sample sequence: unranked or Showdown countdown (existing selected style or Showdown style); ranked uses existing VS composition through the 3/2/1 stages, not extra introduction delay. Existing FIGHT renderer, a brief clearly labeled sample interval, current victory/defeat result, then one example achievement notification if enabled. No fake rank change or invented match result presented as actual. Showdown requires actual existing supported embedded presentation contract; don't claim a full Bo3/Bo5 simulation. Mode and outcome remain temporary UI state; no persisted preview preferences.
- Each effect obeys its existing enable setting; skip disabled segments with clear hint. If all selected elements disabled or no safe preview available, explain and disable Play. Sync sounds controls only preview audio; use existing PreviewCue/Stop("preview"), never play live owner audio or alter sound settings. One bounded private stage clock, existing Motion interpolation, Reduce Motion retains actual sample timing but static visuals. Guard generation and identity; no indefinite loops, permanent polling, real game timer changes, or extra gameplay event producer.
- Stop immediately on close, page/effect/mode/outcome change, settings refresh, world transition, combat, fresh duel challenge, Edit Mode or relevant loss of safe context. No stale callbacks or overlapping audio; return to a stable static sample. Never enter the live notification queue, DuelResult.Show, DuelDetection, ranking, achievement, persistence or network paths. No new in-game fake history, timer in idle, or real reward.
- Tests: modes/outcomes, renderer reuse, stage ordering and skip rules, Reduce Motion, sync off, stop/restart and stale timer, combat/duel/world/hidden cancellation, viewport resize and font scale, no gameplay writes/queue/timer leak. Both-client actual visual/audio verification deferred until Dec 15.
- B01 current matching run 47642175832 failed 1/34: check_notifications_runtime.lua:400 preview assertion. Fixture inherited hud:Hide() from previous instance-notice tests. Restore HUD and clear metadata before B01 fixture enables notifications. Keep runtime HUD visibility protection unchanged. Fresh checks pending. Do not implement B02 until B01 passes.

**Approval gate:** owner to approve this addition's concept and explicitly authorize implementation. No B02 runtime changes. 

### B03 — Screen-Safe Effects

**Decision / status:** SKIP / CLOSED (owner decision, existing coverage). **Area:** Visual / accessibility. **Priority:** High. **Complexity / gates:** Medium; resolution QA.

- **What / behavior:** Keep large decorative effects around safe edge areas and away from the important action region.
- **Why useful:** Less distraction while retaining the bronze cinematic atmosphere.
- **How we would improve/adapt it:** Use authored bounds, screen size/scale and existing EditMode drafts; test overlap of our own overlays and avoid scanning other addon's protected frames. Reduce Motion keeps static equivalents; no automatic repositioning of Blizzard UI. Combine with B01 priorities, not another animation engine.
- **Reference leads and existing owners:** Core/Effects.lua; UI/PresentationMover.lua 606–688; Polestar/UI/Trackers.lua; DR UI/EditMode.lua, DuelCountdown.lua, DuelResult.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

**Decision reason (2026-12-06):** Existing countdown placement and scale use Settings.ClampVisualLayout; ranked layout bounds, result responsive scaling, LOW-strata edge vignettes, screen-clamped notifications, combat gating, Reduce Motion and B01 boundary/result priority already cover most of the goal. No observed visibility defect justifies another protection system. Extreme resolution/scale and visual overlap remain December 15 QA, not new implementation. Owner explicitly skipped. No runtime change.

### B04 — Effect Color Designer

**Decision / status:** SOLO UI VERIFIED. **Area:** Visual / customization. **Priority:** Medium. **Complexity / gates:** Low–medium.

- **What / behavior:** One live color-and-strength control for tintable existing countdown, edge and notification art.
- **Why useful:** Personalize effects without turning Options into a wall of RGB sliders.
- **How we would improve/adapt it:** Reuse existing Style color controls and Studio. Restrict tint to authored masks, preserve semantic warning/outcome contrast, provide cancel/reset and color-safe presets; no recoloring of full character illustrations. Only expose controls for supported elements.
- **Reference leads and existing owners:** UI/OverlayColorPicker.lua 328–470, 533–561; Core/OverlayColor.lua; DR UI/Options.lua, OptionsPreview.lua, Style.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

#### Expanded concept discussion (2026-12-06)

Owner likes B04 and asked for further improvements. These are proposed options, not approval of individual additions or BUILD AUTHORIZED.

Source recheck: Polestar_Options/UI/Controls.lua 24–43, 216–280 (native swatches, hex, recent/favorite colors, prior value, live apply and picker ownership); Social Diary UI/Map/HeatSheet.lua (semantic color mapping and layered alpha); BurstFX Core/OverlayColor.lua 85–158 and UI/OverlayColorPicker.lua 328–369, 410–482, 533–556 (palette fallback, capture/restore, live hue/RGB/hex and strength, cancel/reset); actual DR Core/Settings.lua 186–189 (existing boundary color choices), UI/DuelCountdown.lua 129–165, 325–359 (style palettes, layered glyph and edge tint), UI/OptionsPreview.lua 80 onward (B02 sample flow). No source copied.

- Preserve Original / Style default exactly, with optional authored palettes independent of animation style.
- Shared signature tint for eligible decorative countdown, FIGHT and intro edge lighting, with optional per-effect overrides rather than mandatory separate settings.
- Advanced dual-color lettering and cosmetic glow/particles only where existing artwork supports tint; keep legibility and original layered highlights. One relative decorative strength control, bounded to existing safe opacity envelope, not BurstFX's unrestricted double-strength maximum. Preserve warning and result semantics, existing boundary choices, and ranked class colors.
- One reusable swatch/picker with valid HEX/RGB, before/after, apply/cancel/reset, optional small bounded recent/favorite palette. No duplicate persistent profile engine. Exact storage ownership/scope and both-client native picker compatibility require review before building.
- Integrate current B02 full sequence and individual Studio preview for immediate color feedback; draft edits isolated from live effects until confirmed. Use existing Motion and audio ownership. No additional permanent polling, full artwork recoloring, ranked identity changes or unapproved gameplay preferences.
- Keep default UI compact; advanced controls hidden until explicitly expanded. Major new visual layout requires realistic in-game image concept and approval, then separate build authorization. All refinements remain undecided; no runtime changes.

### B05 — Presentation Timing

**Decision / status:** SCRAPPED. **Area:** Visual / motion. **Priority:** Medium. **Complexity / gates:** Medium; timing boundaries.

- **What / behavior:** Tune existing non-gameplay animation speed or duration using live Studio feedback.
- **Why useful:** A calmer or faster presentation suited to player preference and accessibility.
- **How we would improve/adapt it:** Only control decorative entrance/exit/travel speed within a shared bounded pacing preference or existing motion settings; never change countdown, duel duration, real buff lifetime, expiry truth or tournament timers. Reduce Motion takes precedence. Assess whether one preset is enough before adding a slider.
- **Reference leads and existing owners:** Classes/DeathKnight/SindragosasDescent.lua (presentation-only accent); Docs/DeveloperArchitecture.md successful-cast ownership; Core/Audio.lua 21–27; DR UI/Motion.lua, DuelCountdown.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B06 — Intelligent Audio Coordination

**Decision / status:** SOLO UI VERIFIED; live duel audio pending. **Area:** Technical / UX. **Priority:** High. **Complexity / gates:** Medium; live audio verification.

- **What / behavior:** Coordinate sound ownership and interruption across existing countdown, notifications, result and Studio.
- **Why useful:** Avoid noisy duplicates and late sounds after a cancelled duel or new screen.
- **How we would improve/adapt it:** Audit CountdownAudio and InterfaceAudio, extend their existing handle/channel rules; no new parallel sound engine, no forced CVars, no hover audio, no audio-derived gameplay duration. Fade only where native sound handles support it; preserve user-selected channel and mute. Respect B01 lanes.
- **Reference leads and existing owners:** Core/Audio.lua 18–60; UI/UISounds.lua 1–7, 79–152; DR Core/CountdownAudio.lua, InterfaceAudio.lua; UI/Notifications.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B07 — BurstFX Integration

**Decision / status:** SKIP. **Area:** New optional integration. **Priority:** High. **Complexity / gates:** Medium–high; two-addon test.

- **What / behavior:** Investigate a small voluntary bridge between our own two addons so overlapping visual moments can coexist.
- **Why useful:** Players using both Handi addons get fewer visual collisions and clearer compatibility information.
- **How we would improve/adapt it:** Read actual documented/exported interfaces before building; neither addon force-loads or depends on the other. Prefer cosmetic arbitration or public capability reporting, not commanding another addon's effects or inventing a bridge. Feature availability is checked independently; never share hidden game values.
- **Reference leads and existing owners:** Core/EffectCoordinator.lua 47–137; Core/Modules.lua; UI/AddonFamily.lua 102–124; DR UI/Options.lua integrations.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B08 — Personal Burst Window Analysis

**Decision / status:** VISUAL VERIFIED; live evidence pending. **Area:** Duel-specific / research. **Priority:** High potential. **Complexity / gates:** High; research and live verification.

- **What / behavior:** Investigate annotating the player's own evidenced offensive power windows in Combat Review.
- **Why useful:** Understand when a major offensive window began/ended relative to already recorded activations and health.
- **How we would improve/adapt it:** Use recorder's existing bounded event model; validate public readable CDM evidence separately on both clients. Read successful casts as activations only, not a buff duration; actual active/inactive edges must be observable. No guessed duration, opponent tracking, forced Cooldown Manager setting or hidden value bypass. If unavailable, keep only existing observed casts.
- **Reference leads and existing owners:** Core/PowerWindowTracker.lua 962–1079, 1090–1185; Core/CastAccentTracker.lua 118–226; Docs/DeveloperArchitecture.md; DR Core/CombatRecorder.lua, AbilityKnowledge.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B09 — Burst Window Comparisons

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED as a narrow extension of existing Comparison; no standalone page. Owner authorized immediate integration 2026-12-06. First observed effect start, span and union of observed overlaps; compatible recorded class/build and Retail spec required, Forever spec unknown disclosed. Live B08 evidence remains unverified. **Area:** Duel-specific / analytics. **Priority:** High potential. **Complexity / gates:** High; depends on B08.

- **What / behavior:** Compare verified self-window timing, overlap with own observed spells and recovery context across two compatible recorded duels.
- **Why useful:** Makes the new Comparison tab more actionable without inventing performance grades.
- **How we would improve/adapt it:** Requires B08 verified window schema and compatible client/build/spec records. Use common elapsed scale, visible missing intervals and exact timeline jumps. Do not infer damage from buff presence or introduce hidden opponent timelines. Separate from S24 damage data.
- **Reference leads and existing owners:** Core/PowerWindowTracker.lua 1090–1152; Core/CastAccentTracker.lua 294–336; DR Core/CombatReviewAnalysis.lua, UI/CombatComparisonUI.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B10 — Improved Preparation Context

**Decision / status:** UNDECIDED / IDEA. **Area:** Duel-specific / UX. **Priority:** High. **Complexity / gates:** Low–medium.

- **What / behavior:** Make existing preparation checks explain observed prerequisites, unknown values and why a relevant action is unavailable.
- **Why useful:** Reduce confusing warnings without more mandatory checks or automated actions.
- **How we would improve/adapt it:** Extend PreparationRules/DuelPreparation and the existing HUD rows, with client/class gating, identity and readable readiness only outside restricted contexts. Never assume a cooldown's readiness establishes an active window; never block a duel or auto-buff. Keep the approved automatic-check UX.
- **Reference leads and existing owners:** Core/RuntimeSafety.lua 43–140; Core/PowerWindowTracker.lua 1158–1185; Core/HeroTalents.lua; DR Core/PreparationRules.lua, DuelPreparation.lua; UI/PreparationUI.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B11 — Advanced Layout Calibration

**Decision / status:** UNDECIDED / IDEA. **Area:** Visual / tools. **Priority:** High. **Complexity / gates:** Medium.

- **What / behavior:** Show the existing HUD, countdown, result, boundary and notification anchor geometry together in an out-of-combat layout rehearsal.
- **Why useful:** Makes alignment and overlap obvious at different UI scales and resolutions.
- **How we would improve/adapt it:** Extend the existing EditMode registry and draft/save/cancel semantics; no second mover or permanent calibration overlay. Use actual scale and safe margins, optional coordinate labels in edit mode, snap and reset per element. Do not move unrelated add-ons.
- **Reference leads and existing owners:** UI/PresentationMover.lua 484–560, 606–688; Polestar/UI/LayoutCard.lua 1–14, 90–102; DR UI/EditMode.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B12 — Interactive Landing Artwork (Living Surfaces)

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved shared presentation system 2026-12-06. Stationary landing crest/shadow, optional masked reflection, linked torch ambience and fixed button-area light; restrained rank hero and champion archive accents. Owner approved glow but removed all B12 positional motion. Existing torch particles remain. Native art, labels and hitboxes stay fixed; no combat/result-widget changes or new preferences. Shared Motion watch reads native hover state only during visible interaction/settling; no cursor coordinate tracking. Settled opacity avoids visual rewrites. Mask fallback is a crest-shaped additive texture. Live appearance, pointer wake and client mask support pending. Reference: Polestar UI/Welcome.lua layered artwork; BurstFX UI/LandingParallax.lua and UI/Parallax.lua bounded cursor smoothing/cleanup; Horizon dashboard hover cleanup. Adapted approach, no imported source/assets. **Area:** Visual. **Priority:** Medium. **Complexity / gates:** Medium; measure before retaining.

- **What / behavior:** A subtle layered depth response to cursor movement on the approved landing artwork.
- **Why useful:** Premium sense of depth without a constantly animated wallpaper.
- **How we would improve/adapt it:** Reuse separate background/emblem/wash assets and Motion; track only while the landing hero is visible and interacted with, small bounded offsets, return to rest, fully static under Reduce Motion. Preserve approved art/composition. Reconsider motion scope in light of earlier choppy transitions; skip if no measured visual benefit.
- **Reference leads and existing owners:** UI/LandingParallax.lua 13–76; UI/Parallax.lua; DR UI/Window.lua, Motion.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B13 — Settings Change Feedback

**Decision / status:** UNDECIDED / IDEA. **Area:** Visual / UX. **Priority:** Medium. **Complexity / gates:** Low.

- **What / behavior:** Clarify saved/applied/reset state and reload-required changes at the exact control.
- **Why useful:** Players know their change worked, especially for controls with deferred application.
- **How we would improve/adapt it:** Extend Feedback and the existing control factory only where missing; use a short pulse, textual confirmation, and explicit reload reason when truly required. Do not add badges to every field or a second toast system. Already present confirmation/discovery features are not duplicated.
- **Reference leads and existing owners:** UI/SettingsPolish.lua 142–195, 349–375; UI/InteractionSkin.lua 123–154; DR UI/Feedback.lua, Options.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B14 — Personal Presentation Profiles

**Decision / status:** UNDECIDED / IDEA. **Area:** Customization / reconsideration. **Priority:** Medium. **Complexity / gates:** High; storage scope and earlier decision.

- **What / behavior:** Named personal visual setups for different play contexts using existing preferences.
- **Why useful:** Switch appearance/audio/layout without manually redoing dozens of settings.
- **How we would improve/adapt it:** Reconsider R23 (skipped presets) explicitly. Start with one local user-saved appearance snapshot and restore, not automatic environment switches, imports or progression copies. Polestar's scoped validated profiles are a stronger data model than unrestricted copying. No account/character mixing; consent/gameplay flags excluded.
- **Reference leads and existing owners:** Core/Experience.lua 302–324, 950–1061; Core/CharacterSettings.lua 410–466; Polestar/Core/Profiles.lua 1–130; DR Core/Settings.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B15 — Handi Addon Family

**Decision / status:** UNDECIDED / IDEA. **Area:** Community / visual. **Priority:** Medium. **Complexity / gates:** Low.

- **What / behavior:** A modest catalog of Handi-authored products in the existing Community/Integrations area.
- **Why useful:** Give the addons a coherent identity and help users see optional compatibility.
- **How we would improve/adapt it:** Show installed versus loaded status, confirmed metadata and explicit existing destination links. Do not create a second Community page, advertise unreleased features as live, download anything or create dependencies. B07 optional integration may link here.
- **Reference leads and existing owners:** UI/AddonFamily.lua 1–6, 54–124, 376–479; DR UI/Community.lua, Options.lua, AddonStatus.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B16 — Adaptive Feature Intelligence

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved B16 expansion. Read-only Client capability projection over existing owners; explicit Diagnostics availability view and scan detail. Separate configuration, context, observed local evidence and multiplayer verification; shared communication/storage dependency reasons. Existing action gates and fallback paths retained. No new timers, polling, peer probes, storage, automatic repair or blanket disabling. Declared interface comparison is not a verified build matrix. Polestar Compat, BurstFX RuntimeSafety/PowerWindowTracker and Horizon Platform inspected; adapted concepts, not imported code. **Area:** Technical / player UX. **Priority:** Critical. **Complexity / gates:** Medium; cross-client evidence.

- **What / behavior:** Explain the difference between installed, loaded, available on this client, restricted now, and verified functioning.
- **Why useful:** Avoid green indicators that imply a feature actually works just because a namespace exists.
- **How we would improve/adapt it:** Extend Client, AddonStatus and Diagnostics with shared bounded capability contracts; no new health engine or constant probes. Horizon Platform.lua confirms Forever may expose namespaces for absent gameplay. Keep live evidence separate from static support, and expose reasons in existing UI.
- **Reference leads and existing owners:** Core/RuntimeSafety.lua 43–140; Core/PowerWindowTracker.lua 1158–1185; Horizon core/Platform.lua 1–18, 74–110; DR Core/Client.lua, UI/AddonStatus.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B17 — Shared API Safety Contracts

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved B17 with BurstFX and Horizon Suite explicitly central to reference work. Polestar Core/Compat.lua 38–72 (central readable boundary, nil for unknown); BurstFX Core/RuntimeSafety.lua 11–145 (value/table/access checks, protected calls); Horizon core/Platform.lua 11–18, 74–114 (client capability is not namespace presence), modules/Focus/scenarios/FocusRunTracker.lua 415–425 (protected message matching), modules/Insight/InsightPlayerTooltip.lua 641–656 (readability before formatting). Adapted concepts; no imported code. Shared RuntimeSafety guards the targeted communication/group/detector, readiness/preparation, burst, recorder, meter research and capability reads. Retains caller-specific nil/false handling, injected replay environments, event/transport ownership, storage and gameplay gates. No global bulk refactor, timers or new UI. Remaining modules assessed independently after verification. **Area:** Technical. **Priority:** Critical. **Complexity / gates:** Medium; targeted regressions only.

- **What / behavior:** Audit repeated secret/readability wrappers and standardize only the inconsistent or unsafe paths.
- **Why useful:** Reduce Lua errors, bad nil/zero conversions and incompatible client behavior.
- **How we would improve/adapt it:** Read actual callers and reuse proven safe contracts incrementally. Guard nested tables and values before comparison/index/format; no fallback to invented zero or guessed identity. No bulk rewrite or new combat polling; preserve current verified modules and performance.
- **Reference leads and existing owners:** Core/RuntimeSafety.lua 43–140; DR Core/CombatRecorder.lua, DuelDetection.lua, DuelMeterResearch.lua, Group.lua, Communication.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B18 — Intelligent Diagnostic Triage
**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved B18 and B17 regression repair. B17 repair baseline: 38/38 preflight checks, 369 Python tests (run 47675093883); all original failures repaired and generated manifest refreshed. B18 adds an advisory, pure diagnostic projection over existing health and B16 dependency evidence; bounded session incident transitions, explicit confidence and context states, comparable scan history, safe diagnostic-read retry (one attempt, out of combat, no gameplay repair), protected report v3 with v2 acceptance, and the Issue summary view. Existing feature owners retain action gates; no new network traffic, persistent storage, automatic gameplay repair or polling. Session observations are not multiplayer proof; B19–B25 remain separate. References inspected: Polestar Core/Compat.lua, Core/Perf.lua, UI/Report.lua; BurstFX Diagnostics/Intelligence.lua, IncidentRecorder.lua, Isolation.lua, retired SafeRepair.lua; Horizon Suite core/Logger.lua and modules/Presence/PresenceErrors.lua. Concepts adapted, no imported code. Recovery is deliberately limited to scanner-owned read retry; no automatic registration, peer retry, saved-data mutation, or generic repair engine. UI appearance and live behavior unverified.

**Decision / status:** UNDECIDED / IDEA. **Area:** Technical / support. **Priority:** High. **Complexity / gates:** Medium.

- **What / behavior:** Group incidents by stable failure signature, compare matching-context scans and summarize likely root causes.
- **Why useful:** A single broken dependency no longer looks like many independent failures; regressions are easier to locate.
- **How we would improve/adapt it:** Extend existing Diagnostics/DiagnosticAudit; preserve full details and uncertainty. Distinguish new, recurring, resolved and incomparable evidence by client/build/context. No automatic root-cause claim or repair; no secret values or private identifiers in default support report.
- **Reference leads and existing owners:** Diagnostics/Intelligence.lua 571–641; Diagnostics/IncidentRecorder.lua 451–507; DR Core/Diagnostics.lua, DiagnosticAudit.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B19 — Missing and Duplicate Event Detection
**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved B19. Polestar Core/Compat.lua and Core/Engine.lua (generation-scoped state), BurstFX Core/CastAccentTracker.lua 131–205 and Docs/DeveloperArchitecture.md (expected/attempted/outcome accounting; diagnostics never authorizes gameplay changes), Horizon modules/Focus/scenarios/FocusRunTracker.lua (event-driven only). Adapted concepts; no imported code. B19 tracks the latest 24 real LOCAL finalized duel cycles, pre-dispatch expectations and owner-reported attempts/completions for local history, armed automatic Combat Review, and result-card dispatch (including deferred acceptance). Actual duplicate displays are separately counted; deferred or cancelled display is not labeled missing. Four read-only health rows feed B18. Unknown recorder eligibility is not a failure. No new event listener, timer, saved data, packet, replay or gameplay gate. Rating settlement and achievement/notification reactions are not covered by this synchronous contract; need separate exact identifiers and eligibility evidence rather than guessed expectations. No live verification.

**Decision / status:** UNDECIDED / IDEA. **Area:** Technical. **Priority:** Critical. **Complexity / gates:** Medium.

- **What / behavior:** Account for expected, attempted and completed reactions to one verified duel cycle or UI operation.
- **Why useful:** Detect missing results/notifications and duplicate saves/effects even when no Lua error occurs.
- **How we would improve/adapt it:** Add bounded counters/trace assertions to relevant existing owners and offline tests, not another gameplay detector. Correlate by existing exact cycle/record IDs; expected is derived from approved conditions, not every cast. No extra permanent event handlers; reset generation on lifecycle.
- **Reference leads and existing owners:** Core/CastAccentTracker.lua 131–205; Diagnostics/DiagnosticsRegression.lua; Docs/DeveloperArchitecture.md diagnostics philosophy; DR Core/DuelDetection.lua, CompetitiveLifecycle.lua; UI/Notifications.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B20 — Resource Leak Sentinel
**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved B20. B19 baseline: 39/39 preflight, 370 Python tests, run 47676585268. Fresh reference inspection: Polestar Core/Perf.lua 1–39, 48–83 (opt-in bounded measurement with explicit coverage); BurstFX Diagnostics/LeakSentinel.lua 29–145, 147–183 (protected owner probes, baseline comparison, durable infrastructure versus transient resources), ReleaseGate.lua 340–370 (settling before measurement); Horizon modules/Focus/rendering/FocusEntryPool.lua 521–537, 796–814 (reused pools) and layout/FocusAnimation.lua 92–109 (cancel/replace timer). Adapted concepts only. DiagnosticAudit retains sole resource snapshot/ownership and manual memory sampler; B20 compares one warm baseline plus up to four follow-ups, with explicit out-of-combat, open-world, idle detector, closed main window, settled roster, stopped performance recording, 15-second spacing and context checks. Compares registered timer, subscription, queue and active handle counts, global and per-page constructed frame/region totals; tracks Motion and CombatRecorder. Cold/new UI scope and unreadable/missing owner metrics are partial evidence, not zero. Repeated allocation growth or repeated transient counts above baseline produce advisory WARN; one-time allocation or pooling plateaus are inconclusive, memory is sampled separately and never used alone to diagnose leaks. Resource check inside existing Diagnostics reuses existing controls, and cached health results feed B18 without capturing during scans. No new timers, polling, automatic scenario or recovery actions, network, player data writes, forced garbage collection, global frame enumeration, or separate settings. Texture-specific allocation/VRAM and unregistered owners remain unmeasured; live tests required. 

**Decision / status:** UNDECIDED / IDEA. **Area:** Technical / performance. **Priority:** Critical. **Complexity / gates:** Medium; actual WoW resource tests.

- **What / behavior:** Compare resource snapshots before and after repeatable open/close, preview and cancellation operations.
- **Why useful:** Find frames, timers, subscriptions or animation handles that accumulate invisibly.
- **How we would improve/adapt it:** Reuse DiagnosticAudit.Resources and existing performance tool. Compare warm baselines after lazy allocation, bounded scenarios, allow known pools, verify teardown; use offline fixtures first and opt-in live audit only later. Do not claim memory leak from one GC sample or automatically destroy resources.
- **Reference leads and existing owners:** Diagnostics/LeakSentinel.lua; Diagnostics/Isolation.lua; Diagnostics/ReleaseGate.lua 235–285; DR Core/DiagnosticAudit.lua 230–248, PerformanceInspector.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B21 — Safe Layout Recovery
**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved B21. Inspected Polestar UI/LayoutCard.lua (71–74, 143–150, 346–351: scoped snapshots and explicit keep/restore) and UI/Movers.lua (lazy mover facade), BurstFX UI/LayoutReset.lua (288–294, 421–442, 767–824: clear confirmation, disabled no-op and event-driven refresh), Diagnostics/SafeRepair.lua (retired tombstone), Horizon Focus/layout/FocusLayout.lua (22–25: screen-aware height). No copied code. DR UI/LayoutRecovery.lua projects one saved adjustment from the existing normalized getters, screen geometry and owner size/fit functions; Settings remains sole writer. Covers saved countdown, tournament scoreboard, result, detached boundary compass position (separate scale retained), active floating access icon, visible ordinary HUD and saved window size. Owner follow-up: Layout recovery is accessible only inside the existing Diagnostics utility view; Options button and search registration removed. No new window/command. Preview before/after values, choose next, confirm, guarded session undo (last action only), stale-plan and combat/duel/editor/scan gating. Native main window position/scale already clamp/normalize; notification anchor follows HUD; malformed/unreadable and automatic layouts untouched. Does not treat fitted portable values as evidence of actual visual failure. No player data or network changes; live visual verification pending.

**Decision / status:** UNDECIDED / IDEA. **Area:** Technical / recovery. **Priority:** High. **Complexity / gates:** Medium.

- **What / behavior:** Offer a narrow, previewable repair for invalid/off-screen addon layout coordinates.
- **Why useful:** Recover a usable window without resetting duels, ranks, favorites or character data.
- **How we would improve/adapt it:** Reuse Settings normalization and EditMode reset; detect the invalid field, show what would change, require explicit confirm and support undo. No automated destructive fix or sweeping restore. This is a bounded reconsideration distinct from skipped R15 general backup/recovery.
- **Reference leads and existing owners:** Diagnostics/SafeRepair.lua; UI/LayoutReset.lua; Polestar/UI/LayoutCard.lua; DR Core/Settings.lua, UI/EditMode.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### B22 — Storage, Migration & Competitive Integrity Protection

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved expanded B22. Inspected Polestar Core/Profiles.lua lines 6–23, 40–45, 59–64 (exact storage ownership, registered migrations and staged validated import); BurstFX Core/CharacterSettings.lua 284–306, 410–466, Core/Migrations.lua 39–118, Core/MigrationFinalize.lua 1–28 (authoritative roots, completion flags and deterministic finalization); Horizon core/migrations/MigrationRunner.lua 29–37, 83–112 (idempotent execution and mark completion only on success). No copied code.

- Preserve malformed non-nil account preference roots, using session-only fallback. Combat Review legacy migration stages all supported source records and notes; blocked or ambiguous migration leaves original keys intact. Current archive header rejects malformed recent IDs before rotation. Read-only preference diagnostics report blocked migrations and bounded metadata coverage.
- CompetitiveStorage remains sole competitive writer. Protect root validation with pcall, require detached legacy/empty canonical round-trip before writing, retain existing owner/scope checks and idempotent preparation. Peer commit verifies exact canonical evidence including clocks after disk encoding, then existing monotonic merge check. Reject before publishing affected roots; no automatic deletion or rewriting of malformed data.
- Explicit health scan reuses existing peer ledger, rating reconstruction and DeltaSummary to compare canonical round-trip evidence and summary. No new hashing protocol, storage roots, migrations on scans, peer requests, rating formula changes, quarantine database or accusations. Existing dispute policy retains deterministic variants; no claim that valid evidence proves authenticity or a peer's addon files. Before the active competitive calendar, evidence scan SKIP is expected. Diagnostic result is local only. Full archive-content audit, live relog/character-switch and real peer tests remain outstanding.
- Regression fixtures cover valid/idempotent migration, malformed legacy notes/records, duplicate review IDs, malformed preference root preservation, wrong character, and read-only peer integrity with active calendar. Existing peer stress tests remain required.

### B23 — Media Pack Intelligence
**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED. Owner approved a narrow hardening pass. Inspected Polestar UI/Packs.lua (status/report rows and pack availability), Experimental/Pack.lua (versioned metadata); BurstFX Core/Packs.lua 10–37, Core/Audio.lua (protected native playback), UI/WelcomeSpecArt.lua 76–103 (optional resolution); Horizon Suite media/MediaRegistry.lua 11–18 and modules/Echo/EchoSound.lua 19–64 (defined fallbacks and throttling). No imported code. Existing CountdownAudio exact-name catalog and missing-pack labels, default tick fallback, Fonts fallback and lazy Studio scenes retained. AudioPlayback now bounds explicit native file rejection retries by path/channel for 30 seconds, max 64 retained entries, resets cooldowns on pack catalogue changes; denied priority/missing API/unknown native result are not classified as file failures. No extra playback or automatic sound replacement on rejection. Media diagnostic reports only aggregate counts, no paths; pending rejection is advisory, never proof of missing file. Optional atmospheric art explicitly rejected by the renderer remains on base bronze skin and isn't repeatedly submitted for the same scene. Runtime texture existence cannot reliably be established from SetTexture's return; no claim of general asset availability, disk access, preloading, license verification, or auditory/visual playback proof. No new player controls or media pack format changes. Offline tests added for cooldown, lane preservation, bounded cache and reset. Actual audio/visual and redistribution permission review remain release gates.
- Font discovery/fetch calls protected in existing Fonts owner; unavailable selection retained; offline provider-error cases added.

### B24 — Localization Preparation

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED (foundation only). Owner approved B24 after B23 regression correction (commit 6edf394, run 47682520951, 42/42 preflight and 370 Python tests). B23 cooldown is now interface-only; deliberate previews, live duel cues, notifications and warnings can retry immediately. B24 references inspected: Polestar Core/Locale.lua 1–64 (English source fallback, early locale load and optional reload-based override); BurstFX Core/Localization.lua 1–79 (render-only localization and stable internal IDs); Horizon locales/LocaleCore.lua 1–18 (fallback before UI). No copied code; no shipping translator/debug mode.

**Owner requirement: eventual translations must cover EVERY player-facing surface, not only settings or navigation.** Includes landing/welcome page, all Handbook pages and controls, every main-window page including Hall/profile/leaderboard/history/review/achievements/tournaments/War Games/community/patch notes/Options/Studio, HUDs, launcher, dialogs, tooltips, notifications, dropdowns, empty/error states, accessibility and command help. Include text baked into images, if any, as a separate replacement-art task. No language is release-ready until every applicable surface and dynamic message is translated and verified. Do not equate fallback English with completed localization.

- Single Core/Localization.lua owner, protected client locale detection, enGB English fallback, explicit active-locale catalog registration before UI, missing strings fall back to source English. No language override or saved settings until actual translations are available.
- First-pass display boundaries: navigation rail and tabs, shared page headings/empty text, search display (original English search aliases retained), all Handbook chapter prose and chapter controls, command help. No changes to stable keys, protocols, rating, history, commands or player names. Existing font fitting remains responsible for layout; translated fit and Unicode search case-folding not verified.
- Full surface coverage register in docs/LOCALIZATION.md. Offline source inventory includes candidate literals across all addon Lua and XML, not just already-wired strings; review context and wire remaining boundaries before claiming completeness. No translated locale shipped.
- Existing native detector already compiles client-owned Blizzard formats with ordered/positional arguments, rejects unsupported format, and validates participant identity. Preserve detector and competitive manifest unchanged. Actual localized game messages still require live verification. Locale-specific plural/gender/number formatting remains future work.

- B24 regression correction: Polestar Core/Locale.lua and UI/Welcome.lua, BurstFX Core/Localization.lua, Horizon locales/LocaleCore.lua re-inspected. Use early display-label resolution and existing local text/control wrappers to avoid additional Handbook constructor captures. English aliases and shared art/render ownership retained. Two targeted source assertions adjusted to require localized Patch Notes and Back labels; no headroom-policy or test removal. B24 remains unverified until fresh CI and live testing.

### B25 — Advanced Release Evidence

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED (GitHub only). Owner explicitly excluded in-game additions. Source references inspected: Polestar/Core/Perf.lua 1–39 (bounded observed evidence and privacy); BurstFX Diagnostics/ReleaseGate.lua 235–285 (phase outcomes), Diagnostics/ReportWorkflow.lua 56–94 (report status distinct from save success), Diagnostics/Intelligence.lua 571–641 (contextual comparisons and advisory triage). Adopt evidence boundaries only, not the in-game release laboratory, report storage or mutation features. No copied source.

- Extend the existing RELEASE_VERIFICATION.md register and existing preflight owner, not a second release database or workflow. Exact checked Git SHA/tree, baseline refs, individual process exit statuses, automated-only state and explicit live not assessed; Actions summary and retained JSON/Markdown/log artifact. Missing tools/identity/incomplete checks are blocked. Existing failure exit and credits gating preserved.
- Record actual B23 successful run and B24 failed run; current release blocked. Preserve prior verification IDs, explicit client distinctions and December 15 test order. No automatic release decisions, main merge, publishing, changes to installed addon, in-game diagnostics or feature gates.
- Test report formatting, incomplete/failure states and exact-checkout identity; GitHub workflow integration remains unverified until real run. Existing B24 failures are separate blockers, not cured by this reporting update.

## Horizon Suite — detailed decision queue

### H01 — Duelist Objective Tracker

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED (first slice). Approved in-game concept: section inside existing Duel Widget below Current Session; hidden entirely until explicit bookmark, max three, no standalone tracker, hide during combat/duel/tournament/preview. Polestar/UI/Trackers.lua 80–173 and HorizonSuite/modules/Focus/providers/FocusAchievements.lua 18–34 and FocusAggregator.lua 1–162 inspected from uploaded ZIPs. Adopt shared visibility and read-only normalized projections, not external quest tracking, auto selection, or duplicate counters. No copied source.

First slice: daily/weekly challenge and visible eligible achievement bookmarks, per-character references in existing Settings owner, period-bound expiry, removal, compact collapse, click existing page, completion highlight and timed removal, one visible-only reset/completion timer, local source reads and invalidation. Existing widget owns height. No new settings toggle, peer data, or progress store. Bookmark UI uses +/- text controls with tooltips pending in-game artwork review. Completion animation, compact one-row default, additional personal/session goals, ranked placement, smart suggestions and explicit tournament objectives remain outstanding; do not mark H01 complete. Live layout, combat/taint, persistence, reset and completion behavior unverified.

- 2026-12-06 owner screenshot correction: replace generic red +/- controls with original transparent outline/filled gold bookmark atlas on source pages. Remove the widget's dropdown/header button, count badge and per-row removal buttons; use static gold heading/divider, compact icon/title/count/progress rows, all bookmarked rows visible, existing source-page unbookmark and click-to-navigate behavior. No data, timer, widget-width or settings changes. Reference review: Polestar/UI/Trackers.lua 132–143, Polestar/UI/DungeonTracker.lua 236–270, HorizonSuite/modules/Focus/rendering/FocusAggregator.lua 1186–1192; visual principles only. Live screenshot confirmation pending.

### H02 — Contextual Quick Actions

**Decision / status:** PROCEED / IMPLEMENTED-UNTESTED (compact approved concept, initial providers). Actual references reviewed: Polestar/UI/QuickSettings.lua 1–9, 37–87, 95–109 (lazy compact popover, outside close and Escape); HorizonSuite/modules/Focus/rendering/FocusAggregator.lua 350–419, 471–608 (separate sorting and stable groups). DashboardContext.lua 1–9 is only a shared build context, not an action engine. No copied source.

Existing minimap right-click entry and shared Widgets choice catcher, Escape/anchor/combat closure retained; compact 280px bronze popup, one recommendation, up to three optional account favorites, stable shortcuts with Challenges added, one distinct last workspace route, star toggle and right-click move-up. No additional settings page, new launcher, timers, activity log, automatic acceptance or gameplay actions. Existing search/profile/review owners navigate; stale recommendations revalidated. Latest validated same-client local review and unread patch notes implemented; tournament candidate requires actual TOURNAMENT session projection, player membership and current match ID, not simulation or a readiness claim. Additional achievement/challenge completion, ranked placement, Showdown and invitation-specific recommendation providers still need verified source contracts; not claimed implemented. No fake example statistics shipped. Exact visual fit and input lifecycle await live testing. Test model with isolated fixtures and full preflight.

- Owner screenshot review 2026-12-06: generic face and hover-only rows did not match approved compact concept. Replaced with separately extracted top/header, bottom, rails and always-visible normal/recommended row materials, larger glyphs, gold heading and chevrons at rest (outline/filled favorite glyph on hover/selection). Same width, bounded rows, navigation, persistence and popup owner. Polestar QuickSettings.lua 38–51, 77–102 and Theme/Looks/Parts.lua reviewed for independent material/geometry and popup lifecycle; Horizon FocusAggregator.lua consulted for rendering separation. No new behavior providers or dummy activity. Previous CI 44/45 (371/372 Python), sole stale assertion unintentionally included new launcher in icon-free generic picker scope. Narrowed scope to generic picker and added launcher surface/hover assertions. Exact commit CI and live appearance pending.

### H03 — Personal Practice Sessions

**Decision / status:** UNDECIDED / IDEA. **Area:** New duel system. **Priority:** High. **Complexity / gates:** Medium–high.

- **What / behavior:** Start a named local practice session with a goal and optional planned rounds; show actual completed duels and a short recap.
- **Why useful:** Organize purposeful practice beyond automatic historical session grouping.
- **How we would improve/adapt it:** Use HistoryRecap.SessionGroups and exact record IDs, not a second win/loss store. Explicit start/finish, bounded saved draft or session reference, pause/abandon distinction; no reward/rating changes or fake matches. If reload persistence is approved, store real epoch boundaries under character ownership.
- **Reference leads and existing owners:** modules/Focus/scenarios/FocusRunTracker.lua 1–28; DR Core/HistoryRecap.lua 221–262, PersonalRecords.lua, UI/HistoryRecapUI.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H04 — Reusable Practice Routines

**Decision / status:** UNDECIDED / IDEA. **Area:** New duel system. **Priority:** Medium–high. **Complexity / gates:** Medium; H03 relationship.

- **What / behavior:** Save a short manual routine such as practice three openers, defensive timing, review one duel.
- **Why useful:** Give players a repeatable training structure without a scripted coach or revived Academy.
- **How we would improve/adapt it:** Attach user-selected tasks to H03 or existing Combat Review notes; mark manual completion explicitly, automatically fill only independently observed facts. No automatic advice, skill grade, fake achievements or class guide promises. Keep simple templates, not a new tutorial system.
- **Reference leads and existing owners:** modules/Focus/FocusClickConfig.lua; modules/Focus/providers/FocusAchievements.lua; modules/Focus/scenarios/FocusScenarioRegistry.lua; DR UI/CombatReviewDashboard.lua notes, Core/HistoryRecap.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H05 — Sparring Lobby

**Decision / status:** UNDECIDED / IDEA. **Area:** Major new system. **Priority:** High potential. **Complexity / gates:** High; peer gate.

- **What / behavior:** A private practice lobby where invited players can see who is ready, agree to a duel or series, and rotate practice partners.
- **Why useful:** Make organized practice more convenient than repeated whispers or informal instructions.
- **How we would improve/adapt it:** Start with existing explicitly invited group and existing presence/readiness/Showdown owners. No global matchmaking or auto-pair/auto-accept. Ready is only an explicit acknowledged state; missing replies unknown. Real peer protocol, client/faction eligibility, expiry, consent and disconnects require design and multiplayer proof.
- **Reference leads and existing owners:** modules/Echo/EchoCompose.lua 50–108; modules/Focus/scenarios/FocusScenarioRegistry.lua; modules/Augment/LootRoll/AugmentRollTally.lua 91–102; DR Core/Group.lua, Presence.lua, ShowdownSession.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H06 — Opt-In Challenger Availability

**Decision / status:** UNDECIDED / IDEA. **Area:** Major new system. **Priority:** High potential. **Complexity / gates:** High; privacy, transport and peer verification.

- **What / behavior:** A short-lived voluntary 'Available to practice' signal to eligible known addon peers.
- **Why useful:** Help nearby friends or existing group members find a partner without claiming global matchmaking.
- **How we would improve/adapt it:** Session-only explicit opt-in, expiry, clear stop action, no automatic broadcast to strangers or remote population claims. Reuse scoped Presence/Communication; missing peers unknown, no scan of all players. Start within verified group scope; broader discovery is separate research. Does not alter always-on profile sharing.
- **Reference leads and existing owners:** modules/Echo/EchoCompose.lua 68–108; modules/Echo/EchoStore.lua 334–345; DR Core/Presence.lua, OpponentDiscovery.lua, Communication.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H07 — Practice Event Gatherings

**Decision / status:** UNDECIDED / IDEA. **Area:** Major new system. **Priority:** High potential. **Complexity / gates:** High; new product scope.

- **What / behavior:** Schedule a casual training meetup or club night without a tournament bracket or ranked requirement.
- **Why useful:** Organize social PvP activities even for people who do not want competitive elimination.
- **How we would improve/adapt it:** Reuse proven tournament time/registration concepts but model a distinct noncompetitive gathering. First design local/manual planning; only later approved peer invite flow. Explicit time zone, limited participants, cancel/reschedule, no implied global visibility or fabricated attendance. Avoid a second scheduler.
- **Reference leads and existing owners:** modules/Focus/scenarios/FocusScenarioRegistry.lua; options/dashboard/DashboardNewsLogic.lua 23–55; DR Core/TournamentRegistration.lua, TournamentState.lua, UI/TournamentHost.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H08 — Team Lineups and Practice Rotations

**Decision / status:** UNDECIDED / IDEA. **Area:** Major new system. **Priority:** High potential. **Complexity / gates:** High; Retail native and Forever limits.

- **What / behavior:** A private training roster with agreed teams, captains, ready status and manual rotation between rounds.
- **Why useful:** Makes War Games and group PvP practice useful beyond individual duels.
- **How we would improve/adapt it:** Extend the existing group and War Games setup where supported; no duplicate ready-check protocol, auto group changes or fake roster knowledge. Forever can only show manual group practice if native team challenge unsupported. Respect role eligibility, empty seats and real peer consent.
- **Reference leads and existing owners:** modules/Augment/LootRoll/AugmentRollTally.lua 91–102; modules/Focus/rendering/FocusAggregator.lua; DR Core/Group.lua, WarGames.lua, UI/WarGames.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H09 — War Games Practice Worksheet

**Decision / status:** UNDECIDED / IDEA. **Area:** PvP / new feature. **Priority:** High. **Complexity / gates:** Medium; native result attribution optional.

- **What / behavior:** Plan a scrimmage objective and record explicit post-match practice notes alongside the selected arena and team setup.
- **Why useful:** Useful to small teams even if no automatic War Game result API exists.
- **How we would improve/adapt it:** Build within existing War Games view; notes/manual outcomes clearly marked MANUAL, exact match association only if observed. No ranked results, fabricated kills, rating or automatic claims of winner. Reuse existing local notes/persistence contract after approval. H08 and H31 may inform later layout.
- **Reference leads and existing owners:** modules/Focus/scenarios/FocusRunTracker.lua; modules/Echo/EchoHistory.lua 1–17; DR Core/WarGames.lua, UI/WarGames.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H10 — Arena Practice Briefing

**Decision / status:** UNDECIDED / IDEA. **Area:** PvP / visual. **Priority:** Medium–high. **Complexity / gates:** Medium.

- **What / behavior:** Extend the existing arena picker with compact arena practice cards: actual map, selected mode and manually entered practice goal.
- **Why useful:** Teams can agree what they want to practice on a map before a native challenge.
- **How we would improve/adapt it:** Reuse current arena map IDs and preview, verify map-specific content before adding factual descriptions. No fabricated tactical map data, safe-spot suggestions from guesses, opponent positions, or auto-routing. Retail native War Games only; images require rights.
- **Reference leads and existing owners:** modules/Vista/VistaMapPin.lua 40–90; modules/Focus/scenarios/FocusScenarioRegistry.lua; Polestar/Nav/Pins.lua; DR UI/WarGamesArenaPicker.lua, Core/WarGames.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H11 — Tournament Participant Journey

**Decision / status:** APPROVED / AUTOMATED PASS + SOLO IN-GAME VISUAL APPROVAL (2026-12-07; live multiplayer unverified).
Approved concept: 1583728c-ae3b-4c00-aaae-13e19855fb4a. Build authorized explicitly. Polestar 0.4.4.1 UI/DungeonTracker.lua 1–35, UI/GuideFrameStatus.lua 1–35, Quests/Tracker.lua 1–22 and Horizon Suite 6.17.0 FocusScenarioRegistry.lua, FocusRunTracker.lua and PresenceScenario.lua inspected: adopt detached projection, existing event refresh, and bounded view; avoid duplicate storage/polling. No reference source copied.
- New TournamentJourney projection/view uses existing TournamentPlayer action model and canonical TournamentSession snapshots. One shared participant view for Overview and My Tournament, with inactive/host paths unchanged. Actual registration, check-in, bracket and 1–6 rounds, confirmed results, byes/forfeits, contextual primary action, current match, observed portraits or unknown, existing opponent profile entry, recap and explicit waiting/finalization states. Full bracket and existing recovery controls remain. Existing archived results gain non-forfeit duel score totals. Existing HUD shows personal waiting state without a featured opponent's score. No extra DB, protocol, rank, permanent polling, automatic acceptance or sample values.
- Visual: extracted left banner and check/current/lock emblems from the approved artwork; original existing right banner/skin reused. Real observed unit portraits or unavailable, never fictional character crops. One cancellable countdown timer while visible before the start, replacing the old participant timer. Final proportions, populated state and multiplayer interaction not verified. H02 visual approval recorded separately; latest H02 CI success run 47692800202.
- Owner accepted the corrected visual preview and explicitly requested removal of fake data on 2026-12-07. Approved banner commit e2f841ded93169fe66b96de432e33bd1effa193e: CI 47701243108, 46/46 preflight, 372 Python tests, compiler audit PASS. Temporary /drjourney module, TOC entry, preview route and sample admission removed; offline regression fixtures retained. Cleanup CI pending. Remaining: real two-account participant journey and tournament finalization/portrait/peer/grace/record verification. Do not equate render tests with live behavior.

### H12 — Organizer Control Room

**Decision / status:** VISUAL APPROVED / AUTOMATED PASS BEFORE CLEANUP (2026-12-07). **Area:** Tournament / UX. **Priority:** High. **Complexity / gates:** Medium–high; multiplayer state.

- **What / behavior:** Consolidate existing organizer tools into a prioritized overview of actual next actions and unresolved participant issues.
- **Why useful:** Hosts can spot pending matches, readiness gaps and conflicting results faster.
- **How we would improve/adapt it:** Improve existing TournamentOrganizer rather than introduce new administration or adjudication engine. Derive rows from canonical bracket/session, distinguish verified/local/unknown, respect host migration and cancellation restrictions. No automated forfeits beyond approved existing rules.
- **Reference leads and existing owners:** modules/Focus/rendering/FocusAggregator.lua; modules/Augment/LootRoll/AugmentRollTally.lua; DR UI/TournamentOrganizer.lua, Core/TournamentState.lua, TournamentRecovery.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

- Implementation: focused enhancement of existing Organizer Control Center, no separate main window or wholesale redesign. Existing bronze panels, roster, stage, clock, and buttons retained. Prioritized attention panel before action buttons, four real counts (participants, resolved non-bye matches, current assignment, issues), existing enabled action promoted where relevant; no new authority or guesses about match reports. Source review: Polestar UI/DungeonTracker.lua 20–26, 145–185, 284–310, 418–434; Horizon FocusAggregator.lua 350–365, 598–644, AugmentRollTally.lua 56–79, 125–164. Reused detached model/layout and priority pattern, no copied reference code. Temporary /drorganizer fixture for visual QA, isolated view, no real callbacks, timers or data writes. Owner confirmed H12 complete on 2026-12-07. Baseline workflow 47768950333 succeeded. Removed temporary fixture, slash command, TOC entry, preview routing and sample-only projection bypass; retained real organizer and offline regression tests. Cleanup CI and live multiplayer verification pending.

### H13 — Community Sharing & Invitations

**Decision / status:** BUILD AUTHORIZED / IMPLEMENTED-UNTESTED (2026-12-07). **Area:** Community / PvP. **Priority:** High. **Complexity / gates:** Medium; native chat and multiplayer source validation.

- **What / behavior:** Create a readable invitation from an actual tournament or practice-event record.
- **Why useful:** Players can share time, format and venue without retyping the details.
- **How we would improve/adapt it:** Open an explicit native chat input or offer copyable text; user chooses recipient and sends. No automatic whispers, spam, hidden chat filters, cross-faction sends or fabricated attendance. Reuse existing chat flow and respect chat lockdown/focus.
- **Reference leads and existing owners:** modules/Echo/EchoCompose.lua 50–108, 139–147; modules/Echo/EchoSend.lua 127–186; DR Core/Commands.lua, UI/TournamentHost.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

- Approved expansion: in-game, short, Discord, addon formats; optional intro; status-aware registration, last spots, starting soon, confirmed grand final, champion and cancellation; local time plus UTC/Discord timestamp; reuse one composer from native Settings landing, live organizer/participant overview, Browse and finalized archive. Group-based discovery remains explicit. No automated chat, no clipboard claim, no fake links, no new settings or persistence. Existing chat draft protected; byte budget 240 with UTF-8 boundaries. Re-read canonical source before each copy/open; require review if changed. Cached participant/listing counts marked organizer-reported. No rescheduling claim because there is no verified reschedule transition; only actual published schedule and cancellation. Project GitHub URL, not a claim of public package availability.
- Reference review: Polestar UI/Copy.lua 21–65, 88–115; Quests/PartyChat.lua 44–52, 74–95; Quests/QuestLogLink.lua 60–69; Nav/Journey.lua 237–241; UI/OptionsLoader.lua 89–135. Horizon EchoCompose.lua 40–147, EchoSend.lua 100–175. Reused the patterns, not reference code. Existing DR Footer popup, Style.Action, RuntimeSafety, TournamentSession, archive and Blizzard Settings handoff remain authoritative.
- Verification: first build 75cc4ba run 47777262975 passed sharing/landing and all other preflight checks (47/48) but compiler headroom guard failed: TournamentUI.Layout captured 47 vs baseline 43. Grouped the new view state in its existing participantViews table rather than relaxing the guard; added UI mock for copy, existing draft, stale source, combat and hide cleanup. Follow-up build d8dbc2d passed CI run 47777701063. Both-client manual chat, live group discovery, finalization and rendering remain pending. No runtime samples.

- Text polish (owner requested): expanded both addon and tournament advertisements, structured Discord headings, Unicode emojis, genuine eligibility/rules, registration deadline, group discovery steps and status-specific calls to action. Keep the existing 240-byte in-game ceiling, compact Short format, literal peer text and manual chat behavior. Preview exposes byte count and additional scroll room. Reference review: Polestar Quests/PartyChat.lua 51, 74–95 and UI/Copy.lua 68–114; Horizon EchoSend.lua 127–179. No copied reference code, no new data or sends. Text polish build 305a8ec passed CI 47778845180. Live font/clipboard verification pending.

- Rules clarification (owner request): the existing published tournament draft supplies minLevel, maxLevel and organizer rules; no generated rules. Distinguish zero (unrestricted) from missing (unavailable), format one-sided/equal/range limits, and separate the fixed non-ranked tournament policy from organizer rules. Additional rules are organizer-enforced, not automatically detected in combat. Rechecked Polestar Quests/PartyChat.lua 79–95 and UI/Copy.lua 68–94; no reference code reused. Offline regression cases cover changed, blank and unavailable rules. No tournament logic or chat changes.

### H14 — Duel Rendezvous & Meeting Zone

**Decision / status:** CONCEPT APPROVED / BUILD AUTHORIZED / IMPLEMENTED-UNTESTED (2026-12-07). **Area:** Tournament / map. **Priority:** Medium–high. **Complexity / gates:** Medium–high; API and privacy.

- **What / behavior:** Let a player save or share a single manually chosen meeting point for an upcoming duel/practice event.
- **Why useful:** Find the agreed meeting place without claiming where duelists are currently located.
- **How we would improve/adapt it:** Explicitly reconsider narrower variant of skipped R12 hotspots; use native map waypoint only when supported and clicked, with readable map/coordinates and faction/world/instance checks. No global hotspot claims, live position tracking, forced map pins, route engine or automatic travel. Prefer Polestar/native navigation handoff.
- **Reference leads and existing owners:** modules/Vista/VistaMapPin.lua 40–90, 167–210; modules/Vista/VistaTeleports.lua 334–419; Polestar/Nav/Journey.lua 108–118, Nav/Pins.lua 1–14; DR tournament/practice event UI.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

- Approved first implementation: native world-map picker; host sets point and optional 20/35/50 yd visual radius, participant uses read-only published meeting record from Browse or active tournament; explicit native waypoint and selectable coordinates. Shared single transient map panel and segmented ring; true map geometry when readable, symbolic ring explicitly labeled at small scale. No live tracking, automatic travel, new storage owner or real boundary claims. Existing no-zone records remain byte-identical; extended advertisements require updated peers and fail closed on older clients. Existing tournament draft, exact-scope wire, snapshots, recovery and sharing retain authority. Polestar Nav/Pins.lua 19–56 and Nav/Journey.lua 108–118, 334–337; WaypointUI MapPinFrame.lua 161–191, 1154–1177; existing DR DuelBoundaryUI.lua 95–107, 224–250. API presence checked against public map documentation; client support and visuals pending live verification. Added canonical radius/coordinates validation and discovery/recovery test fixtures. First CI 47782196519: compiler/headroom passed; the new validation cases passed but the fixed 15-case runner count was stale. Updated the runner and in-game diagnostic expectation to 17, added isolated map lifecycle and production journal assertions, native zoom refresh and stale-view cleanup. No live sample data. Friendly duel rendezvous and favorites deferred to avoid a second storage or communication owner.

- Owner requested two complete temporary in-game rehearsals (2026-12-07). H14 build 6398f77 passed CI 47782834812. Dedicated session-only host/player rehearsal overlay and guided steps; real Host form with explicit local adapter, real Browse, organizer control room and player journey via explicit simulated-instance opt-in, real map overlay, bracket and final result. Local encoded registration exchange and isolated bracket engine; no production session, SavedVariables, live network, actual duel detection, ratings or rewards. Invitation preview is labeled SIMULATED with send/copy disabled. Native waypoint only on explicit click. Reuses host-selected coordinates when switching to player; otherwise choose sample host point. Assignment/readiness and match outcomes simulated, not evidence of live multiplayer. Reference review: Polestar Nav/Pins.lua 19–56 and Nav/Journey.lua 105–118, UI/Copy.lua 68–94; existing DR isolated tournament regression helpers. First rehearsal CI 47784608406: compiler/headroom PASS; all four full offline host/player walkthroughs PASS; existing static test command/publish-label contracts failed. Preserved explicit production publish text; exact temporary three-command allow-list with scope and no live-action checks; added invitation preview refusal regression, reset/cleanup, canonical draft validation. Fresh CI pending. Remove temporary routes, adapters and test-only sample UI after approval; retain offline coverage.

- First owner in-game rehearsal finding: native map appeared underneath the DIALOG-strata main window. The shared map owner now temporarily yields only the DR window's strata, without hiding it or altering native map strata. Restore on confirm/cancel, stale source, combat, main/map hide and repeated open; preserve an external intentional layer change. Rechecked Polestar Nav/MapCanvas.lua 391–392 and WaypointUI Navigation_WorldMap.lua 850; preserve native canvas ownership. Added regression checks for host/player and cleanup. Baseline rehearsal CI 47785173525 PASS; new CI and owner retest pending.

- Second owner in-game finding (screenshot 2026-12-07): chosen map location had no visible ring and the large picker covered map terrain. Changed shared map drawing to explicit native pin levels (Polestar Nav/MapCanvas.lua 145–149, Nav/Pins.lua 1186–1207, 1755–1799), contrasted crosshair and 96 outlined ring segments, distinct symbolic 20/35/50 yd display radii, and explicit unknown/symbolic scale labels. Detached controls dock outside the map where space permits, otherwise use non-terrain quest pane or shallow full-map edge toolbar. No native map movement, resize or permanent polling. Active-only dock/zoom check while open. Added geometry and level regressions; previous layering CI 47785633821 PASS. New CI/live retest pending.

### H14.1 — Tournament Lobby & Communication

**Decision / status:** CONCEPT APPROVED / BUILD AUTHORIZED (2026-12-07). **Area:** Tournament / communication. **Implementation:** first foundation slice, untested in game.

- Owner explicitly resumed lobby design and authorized building while retaining both H14 rehearsals. Multiplayer verification remains outstanding; no release claim.
- Proposed dedicated room for the organizer and confirmed registered participants, with class-colored messages, verified participant/check-in/connection status, host announcements and a pinned meeting-zone link, native waypoint action, unread counter, and optional detachable movable/resizable chat.
- Consider verified tournament system updates (registration, check-in, match assignment, disconnect/reconnect, confirmed result, completion), host-only lobby mute and announcements-only mode (never disqualification), participant profile/native whisper actions, optional announcement/mention/match sounds, and a short post-tournament conversation window. Keep preferences in central Options.
- Design first: realistic in-game full lobby and floating chat concepts; separate visual approval and explicit build authorization. Keep scope small and do not replace Blizzard chat.
- Reference leads: Polestar Quests/PartyChat.lua and QuestLogLink.lua; Horizon Suite EchoInput/EchoSend/EchoEvents; existing DR Core/Communication.lua and Core/TournamentSession.lua. Reinspect relevant source before further design. Reuse shared transport and validated tournament membership; group-bound communication and combat/client restrictions remain constraints. No promise of cross-group delivery, guaranteed delivery, or encryption. Rate-limit and prioritize tournament protocol traffic over chat; verify moderation authority, sender and event identity, reconnect, cleanup, blocked-player handling, native Enter/Escape/focus and Retail/Forever support. Session-only history; no fake or permanent public chat records.
- Foundation: one volatile bounded room, host-validated T2 subprotocol, explicit best-effort low-priority delivery, full lobby tab and shared floating view, draft, reply, local mute, pinned/announcement messages, announcements-only, unread/latest and existing meeting/check-in/match actions. Temporary full/floating rehearsal entry with actual in-memory host/player relay and explicit test peer message, distinct live and simulated views; first build 0405f96 compiler/regression preflight passed. No live peer evidence. Quick replies excluded. Reactions, full roster sync before bracket, robust reconnect, rich cards, host per-player moderation, resizer, class icons, notification integration and concept-level visual polish still outstanding. Source reviewed Polestar PartyChat/QuestLogLink, WhisperMessenger MessageReplies/OutgoingDelivery/WindowStrata, Horizon EchoSend/EchoInput. Offline protocol test added; CI and live verification pending.

- Owner's first lobby screenshot: float hidden behind DIALOG main frame, overlay blocked main drag, visual still flat. Shared full/detached presentation rebuilt with existing bronze atlas and copper shell, three responsive columns, separately measured sender/time/reply/body, scrollable top-aligned roster and verified class metadata, current meeting/check-in/match cards, pinned header and composer. Explicit Float opens and raises DIALOG frame above main; detached title drag, collapse and resize; rehearsal title reuses main window drag owner. Actual player class only from matching native group data. Existing protocol unchanged; additional interactions and complete concept polish still pending. Rehearsal remains isolated; follow-up baseline CI 47792481098 PASS. New geometry checks and in-game retest required. References re-read Polestar UI/Copy.lua 23–37,96–113 and UI/GuideFrameWindow.lua; WhisperMessenger WindowStrata.lua 84–109, ChatBubble/BubbleStructure.lua and Layout.lua. No new runtime fake data.

- Owner provisionally approved lobby visuals/window movement; further visual refinement deferred until real populated tournaments after release. Follow-up approved identity treatment: bracketed full WoW names, native class colors/icons (host included), separate gold HOST/announcement/pin tags, class-colored reply authors, clickable confirmed-member names using existing tournament profile card. Unknown classes neutral; display-only observed metadata never authorizes chat membership. Temporary rehearsal has explicitly fictional class assignments for visual testing. Replaced unsupported unread box-drawing and minus glyphs with native lines/plain text; fixed truncated Clear reply label. Polestar UI/Copy.lua, Quests/PartyChat.lua, WhisperMessenger SenderLabel.lua/ReplyQuote.lua/BubbleIcon.lua inspected. Previous CI 47794466467 PASS; new CI and owner retest pending. No new transport or persistent data.

- Owner requested final temporary visual-test cleanup (2026-12-07). Identity/glyph CI 47795622550 PASS. Removed runtime rehearsal commands, overlay, host/participant test adapters, simulated chat and preview sharing, sample classes and test drag hook. Moved lifecycle helpers to offline fixtures; lobby UI test now uses production view with offline context injection. Existing diagnostic self-checks and real tournament transport/map/chat unchanged. Solo visual approval only; live multiplayer and outstanding approved functionality remain unverified/incomplete. Fresh CI pending.

### H15 — Duel Self-Highlight

**Decision / status:** SKIPPED — owner decision 2026-12-07. **Area:** Gameplay accessibility. **Priority:** Medium. **Complexity / gates:** Medium–high; API/CVar verification.

- **What / behavior:** Investigate Blizzard's native self-highlight outline/circle/icon specifically around eligible duel play.
- **Why useful:** Help identify one's own character amid spell effects.
- **How we would improve/adapt it:** Reference only native supported feature; opt-in, never manipulate CVar/protected UI in combat if forbidden, preserve and restore player-owned state and coexist with other addons. No opponent outline, hidden identity or artificial target marker. If safe ownership is not possible, explain native setting instead.
- **Reference leads and existing owners:** modules/Augment/SelfHighlight/AugmentSelfHighlight.lua 1–110; DR UI/DuelHUD.lua, Core/DuelDetection.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H16 — Equipment Readiness

**Decision / status:** SKIPPED — owner decision 2026-12-07. **Area:** Duel-specific / QoL. **Priority:** Medium–high. **Complexity / gates:** Low–medium.

- **What / behavior:** One unobtrusive readiness item for truly relevant readable equipment problems such as broken gear.
- **Why useful:** Prevent starting a practice fight with unexpectedly unusable equipment.
- **How we would improve/adapt it:** Add only if actual client behavior affects the duel; integrate into existing automatic Preparation checks, no auto-repair, bag/mail alerts or generic vendor automation. Distinguish unknown durability from broken. Never inspect opponent gear without permitted data.
- **Reference leads and existing owners:** modules/Augment/Alerts/AugmentAlertsDurability.lua 1–100; DR Core/PreparationRules.lua, DuelPreparation.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H17 — Loadout Evolution & Build Comparison

**Decision / status:** BUILD AUTHORIZED / IMPLEMENTED-UNTESTED. **Area:** Combat Review / visual. **Priority:** High. **Complexity / gates:** Medium.

- **What / behavior:** Show meaningful slot changes between existing loadout snapshots and supported local gear context.
- **Why useful:** Understand changed equipment when comparing duels, rather than scrolling full gear lists.
- **How we would improve/adapt it:** Extend S08's existing snapshot/Comparison projection; exact item/slot IDs and readable item info, no current item data presented as old snapshot, no universal gear score or inferred PvP effectiveness. Hide unchanged slots and expand on click. No new storage owner or remote inspect spam.
- **Reference leads and existing owners:** modules/Essence/EssenceCore.lua 410–493; modules/Insight/InsightItemTooltip.lua 46–57, 264–312; Polestar/Gear/Tooltip.lua; DR Core/CombatRecorder.lua loadout, UI/CombatReviewDashboard.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.


- Approved default-window Loadout concept: Overview retained; Compare Builds and Evolution internal tabs. Read-only existing snapshots, exact item identity/paired swaps, observed item-level and link variants, partial/unknown handling, compatible talent ranks and PvP selections, existing metric policy, explicit current snapshot via recorder, retained recent/saved history. No new storage or live sample data. Polestar Gear/Tooltip.lua (item info), Horizon EssenceCore.lua (quality, inventory tooltip) inspected. Documented numeric enchant/gem prefix comparison added when both links have sufficient fields (Warcraft Wiki ItemLink; actual client layouts unverified); talent-tree node jumping deferred; no inferred opponent identity or causation. Offline comparison regression added. In-game visual check and CI pending.

### H18 — Native Player Tooltip Duel Summary

**Decision / status:** BUILD AUTHORIZED / IMPLEMENTED-UNTESTED. **Area:** Duel-specific / UI. **Priority:** High. **Complexity / gates:** Medium–high; native tooltip API/identity.

- **What / behavior:** Add a compact optional/read-only duel-history summary to a supported Blizzard player tooltip.
- **Why useful:** Recognize previous opponents without opening the full player profile.
- **How we would improve/adapt it:** Extend existing exact local identity and history lookups; show observed meetings/results and verified cached profile info only where safe. No network request on hover, no name-only cross-realm guesses, no replacement of Blizzard tooltip, no enemy health/cooldown tracker. Coexist with Insight/other addons.
- **Reference leads and existing owners:** modules/Insight/InsightPlayerTooltip.lua 85–115; Polestar/Gear/Tooltip.lua; DR UI/Tooltips.lua, ProfileMenu.lua, Core/PersonalHistory.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.


- Owner approved native tooltip with Horizon Insight compatibility and installed/not-installed status (2026-12-07). Polestar Core/Hooks.lua 131-181,253-273,368-376 and Gear/Tooltip.lua; Horizon Suite 6.17.0 InsightCore.lua 372-443,515-527,1042-1048,1116-1125; InsightShared.lua 536-553 inspected. Implemented exact GUID, native unit callbacks, deferred deduplicated append, local history index invalidated after successful observation/world change, existing rivalry summary, full details by default and a single boolean preference. Horizon optional dependency and guarded native StyleFonts/FixTooltipSize, no patch of Horizon files. Status distinguishes installed/loaded/Insight enabled. No hover network requests, no current/ranked claims from peer appearance reply. Cached rating/favorite opponent omitted because no safe existing source confirmed; no synthetic records. Live compatibility not verified; preference refresh on legacy clients may require re-hover. Offline test added; CI pending.

- Owner simplified H18: all available details visible by default; single on/off toggle, preserve a previous disabled choice, remove DR's modifier event and hint. Horizon's own modifier handling unchanged. Initial CI failed on duplicate-registration test expectation, generated build fingerprint, and authorized integration-name branding check. Corrected the test expectation and limited branding exception to functional adapter/status strings; regenerate exact fingerprint from tree. Fresh CI pending.

### H19 — Intelligent Tooltip Placement

**Decision / status:** SKIPPED — owner decision 2026-12-07. **Area:** Visual / UX. **Priority:** Medium. **Complexity / gates:** Low–medium.

- **What / behavior:** Make existing premium tooltips choose a comfortable edge and avoid covering their originating control or clipping off screen.
- **Why useful:** Keep explanations readable in compact layouts and at unusual scales.
- **How we would improve/adapt it:** Extend Tooltips placement only, retain accepted gold border and font. Use actual frame bounds and one fallback position; no native tooltip replacement or permanent cursor tracking. Respect Escape, focus, clipping and combat gates.
- **Reference leads and existing owners:** modules/Insight/InsightCursorAnchor.lua 18–70; DR UI/Tooltips.lua, Style.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H20 — Pending Invitation Drawer

**Decision / status:** SKIPPED — owner decision 2026-12-07. **Area:** New interaction / reconsideration. **Priority:** Medium–high. **Complexity / gates:** High; cross-owner stale state.

- **What / behavior:** One compact view of currently actionable duel/series/practice/tournament invitations.
- **Why useful:** Recover an invitation if the transient notification is gone, without a chat inbox.
- **How we would improve/adapt it:** Explicitly reconsider S22's no-extra-inbox scope; only pending structured requests with exact existing owner/token and expiry, not a permanent notification archive. No duplicate transport, auto-accept, fake invites or new chat replacement. If existing HUD actions already suffice, skip.
- **Reference leads and existing owners:** modules/Echo/EchoStore.lua 334–345, 427–449; modules/Echo/EchoTiles.lua 596–656; DR Core/PeerAgreement.lua, ShowdownSession.lua, TournamentRegistration.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H21 — Adaptive Competitor Cards & Intelligent Rosters (Competitor Roster Tiles)

**Decision / status:** IMPLEMENTED — owner accepted current visuals for now, 2026-12-07. Live multiplayer and complete regression verification remain pending. **Area:** Visual / PvP.

- Shared card presentation in `UI/CompetitorCards.lua`; Tournament Organizer, Retail War Games and Addon Status use existing identity, roster, presence and readiness owners. Unknown information stays unreported.
- Native beveled skins, framed class icons, class composition, participant grouping, readiness/status icons, and contextual information. Existing gameplay rules and client gates retained.
- Owner supplied in-game screenshots after the organizer closure-limit correction (`d528999`); accepted the subsequent visual refinement (`3dfa4f8`) for now. This does not establish multiplayer verification.
- Temporary H21 screenshot provider, slash routes, shield and page adapters removed on owner request. Repository-only automated fixtures retained; no sample identities in live page sources.
- Evidence: source review and in-game screenshot feedback. Complete Lua 5.1 compiler audit and regression suite not independently verified in this chat; do not mark as fully verified.

### H22 — Expandable Detail Rows

**Decision / status:** SKIPPED by owner (2026-12-07); no implementation. **Area:** Visual / UX. **Priority:** Medium. **Complexity / gates:** Low–medium.

- **What / behavior:** Keep roster or dense history rows compact, with an explicit expanded detail view when selected.
- **Why useful:** See important facts without overcrowding the page.
- **How we would improve/adapt it:** Reuse existing HistoryScroll and native expansion/selection pattern; use on a proven cluttered list only, not a global redesign. No hidden essential rank/result labels; preserve scroll/focus and row identity. Prior S17 history improvements remain intact.
- **Reference leads and existing owners:** options/dashboard/DashboardAccordionCard.lua 178–195; DashboardModuleGuide.lua 155–166; DR UI/HistoryScroll.lua, TournamentOrganizer.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H23 — Adaptive Studio Preview Dock

**Decision / status:** SCRAPPED by owner (2026-12-07). Implemented in `d57a473`, then reverted at owner request; original Studio layout restored. No further work planned.

- Original proposal: temporarily expand the existing Studio preview and adapt its size to available space.
- Owner decision: unnecessary for the existing Studio. Restore the exact pre-H23 Options, preview and automated-test sources; keep all earlier features.
- No persistent settings or temporary commands were introduced by H23. Live verification was not completed.

### H24 — Community and Release Stories

**Decision / status:** SKIPPED; Patch Notes redesign deferred. **Area:** Community / visual. **Priority:** Medium. **Complexity / gates:** Low–medium.

- **What / behavior:** A small curated feed of actual update highlights, supported events and verified community announcements in Community or Patch Notes.
- **Why useful:** Make changes easier to discover without overwhelming players with long patch lists.
- **How we would improve/adapt it:** Use locally authored, version/date-gated content and existing update-read state; no fabricated news, live external feeds, new popup spam or false event availability. Link to exact existing pages; only keep one unseen indicator.
- **Reference leads and existing owners:** options/dashboard/DashboardNewsLogic.lua 23–55, 147–179; DR UI/PatchNotesData.lua, PatchNotes.lua, Community.lua, Core/UpdateNotices.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H25 — Contextual Feature Guide Cards

**Decision / status:** SKIPPED. **Area:** UX. **Priority:** Medium. **Complexity / gates:** Low–medium.

- **What / behavior:** Provide short expandable help and a deep link to the relevant existing Handbook chapter beside complex features.
- **Why useful:** Players learn a specific workflow without rereading the entire tutorial.
- **How we would improve/adapt it:** Extend existing Feedback/Handbook routes, no second onboarding system or mandatory popups. Use actual player context and feature availability. Focus on War Games/tournament/Combat Review steps that current help does not cover. Do not repeat S15/S16 already shipped behavior.
- **Reference leads and existing owners:** options/dashboard/DashboardModuleGuide.lua 155–166; Polestar/UI/Welcome.lua 1–14; DR UI/Handbook.lua, HandbookContent.lua, Feedback.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H26 — Semantic Toast Framing

**Decision / status:** SKIPPED. **Area:** Visual. **Priority:** Medium. **Complexity / gates:** Low–medium.

- **What / behavior:** Give warnings, accomplishments and informational events appropriate restrained framing while keeping the accepted bronze notification identity.
- **Why useful:** Recognize urgency quickly without reading every notification.
- **How we would improve/adapt it:** Keep S22 queue/content/expiry and artwork; adjust existing shared chrome, icon and hierarchy only where useful. No six new style presets or duplicated toasts, no color-only warning signal or noisy animation. Design image approval before any visual change.
- **Reference leads and existing owners:** modules/Augment/ToastStyles/AugmentToastStyles.lua 171–181; modules/Augment/Alerts/AugmentAlertsQueue.lua; Polestar/UI/Toasts.lua 214–350; DR UI/Notifications.lua, NotificationContent.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H27 — Intelligent UI Refresh & Performance Optimization

**Decision / status:** BUILD AUTHORIZED; initial scoped implementation pending live verification. **Area:** Technical / performance. **Priority:** Critical. **Complexity / gates:** Medium; measured only.

- **What / behavior:** Coalesce bursts of changes into one refresh of the affected visible page or section.
- **Why useful:** Prevent unnecessary layout churn during repeated events or preference updates.
- **How we would improve/adapt it:** Measure current bottlenecks first; reuse existing refresh methods and dirty flags, cancel on hide/combat, keep important state transitions immediate. No permanent OnUpdate, global rewrite or delayed gameplay truth. Compare before/after offline counts and live performance later.
- **Reference leads:** Polestar Party.lua and PartyPanel.lua; Horizon FocusEvents.lua and EchoRedraw.lua. Adopt scoped dirty work, not permanent polling.
- **Initial implementation:** one bounded, one-shot presentation scheduler; immediate explicit actions; Addon Status event coalescing and changed-row painting; War Games resize coalescing and geometry comparison; remove double Studio refresh; inspector-only counters and timer timing; cancellation on hide and combat suspension. Existing Group revision checks, War Games gameplay batching, and visibility-owned Motion remain independent.
- **Phase 2:** background competitive lifecycle refreshes use the same queue; immediate rank invalidation, open profile and scope transitions remain synchronous. Hidden cached data is invalidated and refreshes on reopen. Tournament navigation, session and action pages remain immediate; read-only overview/browse/champions use scoped requests. Organizer rows compare rendered identity, metadata, countdown, selection and geometry; live click targets refreshed independently of paint. No new gameplay timers or persistence.
- **Evidence:** GitHub preflight for `50c0627` (run 47859927977) compiled all 152 Lua files with Lua 5.1.5 and passed compiler headroom, organizer and shared-queue runtime checks. Full preflight failed on missing shared dependency in competitive UI mock, stale Addon Status/War Games source assertions, and stale competitive fingerprint after the approved lifecycle routing change. Earlier detached checks also passed. Regression follow-up restores the production dependency in the full UI mock, tests batch/hide/reopen and corrects contracts without removing coverage; the generated manifest is refreshed from exact Git blob IDs. No rating, wire protocol or TOC version change. Same-build peers required wherever existing fingerprint compatibility gates apply. New full preflight pending; live measurements not established. Do not expand further until live verification.

### H28 — Reusable Row Pool Contracts

**Decision / status:** BUILD AUTHORIZED; first scoped pass implemented, awaiting preflight/live verification. **Area:** Technical / performance. **Priority:** High. **Complexity / gates:** Medium.

- **What / behavior:** Ensure recycled rows reset stale labels, click targets, hover state and textures, and allocate only visible needs.
- **Why useful:** Avoid stale links and excessive allocations across large lists.
- **How we would improve/adapt it:** Extend existing HistoryScroll and row-specific pooling only where tests show a problem; don't introduce a parallel list framework. Test repeated selection/filter/resize/empty states, stale row clicks, detached data, pool warm-up plateau. Preserve approved UI.
- **Reference review:** Polestar PartyPanel.lua 70–104, 200–251 (lazy indexed rows and current action identity); Horizon FocusEntryPool.lua 897–1047 (explicit identity, paint and interaction reset). Social Diary source not accessible in this turn. No copied reference implementation.
- **Scope:** HistoryScroll viewport-sized lazy pool (no cold/empty allocation, grow on larger viewport, retain warmed rows), shared competitive row identity/hover/tooltip release and fixed leaderboard pool cleanup, session/showdown tint reset, unused War Games slots release identity and action. Dismiss old Addon Status/Organizer/War Games tooltips on rebinding; bind search clicks to the rendered result and clear on hide. Preserve page selection, scroll and expansion. Existing Combat Comparison already clears jump targets and Achievements already grows to a bounded visible pool; no duplicate framework or gameplay changes.
- **Evidence:** H27 full preflight run 47863003601 succeeded before edits. Detached HistoryScroll fixture passed with exact source Git blobs under texlua (Lua 5.3); verified fixture prefix length/hash. 8192 records, 380-unit viewport: 11 warmed rows versus former 24; 570-unit viewport: 16 rows, stable through 30 scrolls; stale-click, hide/filter, animation and geometry assertions passed. Full competitive mock warmup contract added. Exact new-build Lua 5.1 preflight and live memory measurements pending. No claimed MB/FPS gain.

### H29 — Personal Practice Circles

**Decision / status:** UNDECIDED / IDEA. **Area:** New social / local system. **Priority:** Medium–high. **Complexity / gates:** Medium.

- **What / behavior:** Create small named local groups of favorite opponents or training partners for filtering practice history and selecting invitations.
- **Why useful:** Organize friends/rivals without a guild system or public network.
- **How we would improve/adapt it:** Use exact existing player identities and favorites where supported; store group membership as local preference, not new duplicated history. No notes resurrection (R09 skipped), hidden tracking, automatic invites or forced sharing. Keep list bounded and remove membership without deleting duel history.
- **Reference leads and existing owners:** modules/Echo/EchoGroups.lua 1–20, 35–102; modules/Echo/EchoStore.lua 449–485; Social Diary Core/People.lua; DR Core/Rivalries.lua, UI/RivalriesUI.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H30 — Shareable Event Recap

**Decision / status:** UNDECIDED / IDEA. **Area:** Community / reconsideration. **Priority:** Medium–high. **Complexity / gates:** Medium; consent and data scope.

- **What / behavior:** Generate an explicit concise tournament, series or practice-session summary from real available results.
- **Why useful:** Share a finished event with friends or community without copying screenshots manually.
- **How we would improve/adapt it:** Narrow reconsideration of skipped R13 broad data export. Use existing recap projection, explicit copy only, label partial/manual results, exclude private GUIDs/transport details and no automatic publication. Only include real participants/results with appropriate visibility. Do not create an export database.
- **Reference leads and existing owners:** modules/Focus/scenarios/FocusRunTracker.lua 1–28; modules/Echo/EchoHistory.lua 1–17; DR Core/HistoryRecap.lua, TournamentState.lua, UI/TournamentChampions.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

### H31 — PvP Practice Journal

**Decision / status:** UNDECIDED / IDEA. **Area:** Major new system beyond duels. **Priority:** High potential. **Complexity / gates:** High; scope, client API and live tests.

- **What / behavior:** A separate local activity view for actual arena, battleground and War Games practice, with notes and supported match evidence.
- **Why useful:** Extend the addon into a broader PvP improvement companion without contaminating duel rankings.
- **How we would improve/adapt it:** Start with explicit manual practice entries or native verified match lifecycle, separated from duel history/rating/achievements; never assume a PvP instance is a War Game or invent scoreboard stats. Investigate client-specific APIs and Social Diary match capture; only verified summaries, clear unknowns, no opponent tracker, global ladder or second damage meter. Requires independent design/authorization after release-critical work.
- **Reference leads and existing owners:** modules/Focus/scenarios/FocusRunTracker.lua 1–28; modules/Focus/scenarios/FocusScenarioRegistry.lua; Social Diary Capture/Matches.lua 1–14, 231–284, 506–514; DR Core/WarGames.lua, CombatRecorder.lua.
- **Evidence:** Source-level brainstorm only; no implementation, client validation or tests for this candidate. On approval, record exact constraints, empty/error behavior, dependencies and test evidence here.

## Decision log

| Date | ID | Decision | Scope / evidence / next |
|---|---|---|---|
| 2026-12-06 | B01–B25, H01–H31 | UNDECIDED | Owner authorized research and durable idea roadmap. No runtime modifications. Begin B01 discussion. |

| 2026-12-06 | B01 | PROCEED | Source-level behavior contract proposed; awaiting explicit concept/build approval. No runtime changes. |

2026-12-06 — B01 explicit build authorization. Re-read Polestar UI/Toasts.lua 214–390, Social Diary UI/Windows/Reunion/Queue.lua 30–154, BurstFX Core/EffectCoordinator.lua 1–137 and Core/Audio.lua 18–60. Adopt scoped ownership and generation checks, not a copied exclusive lock. Existing result owner exposes a read-only reservation from its shared exact eligibility predicate, live pending/current state and unconsumed terminal evidence. Notifications keep one queue with at most one suspended ordinary card, preserve remaining expiry and sound flags; real warnings pass the cosmetic hold. Deferred release rechecks reservation. Result/countdown timer identity guards; live boundary onset suppresses decorative edge only, not the result card. No new graphics, settings, animation engine, permanent polling, data or competitive changes. Standalone previews do not acquire live reservations. Automated tests expanded; CI pending. Actual appearance/audio/edge priorities and real Showdown/tournament sequences remain live unverified.

2026-12-06 — B01 CI 47642175832: 33/34, 366 Python tests ran, failure at check_notifications_runtime.lua:400. Correct fixture setup (restore HUD visibility after instance notice test and neutralize version before preview), no production visibility change. B02 selected Proceed, concept recorded, build not authorized. Pending B01 exact-commit automated results.

2026-12-06 — B01 regression repair PASS: exact commit 28421628604e9cb8ad4ad4e12a2f4572f0912802 workflow 47642520176, 34/34 preflight and 366 Python tests. B02 explicit conditional build approved and gate satisfied. Reopened Polestar_Options/UI/Preview.lua 911–979, Social Diary UI/Windows/Reunion/Queue.lua 30–105, BurstFX UI/PresentationMover.lua 644–688 and Core/EffectCoordinator.lua 56–137; source inspection, no copied code. Existing OptionsPreview receives Full Duel Flow entry, mode and outcome controls, one bounded stage runner sharing existing Motion and PreviewCue; no new SavedVariables, live queue or gameplay calls. Embedded ranked scene can show existing compact glyph; individual preview stays unchanged. Unranked/Showdown samples label rank appropriately, Showdown one round only; if its special style is disabled ordinary countdown remains enabled. Existing settings rows reused, no new preference. Stage order, reduced motion, disabled segments, generation and cancellation tested offline; matching CI pending. Actual graphics/scale/audio and real safety contexts remain live unverified. No release or main merge.

2026-12-06 — B02 matching workflow 47643056186 completed success at 9051780. B03 skipped at owner's direction after inspecting actual countdown, result, boundary, notification and EditMode source; no extra safe-area owner. Resume B04, undecided. Reopened Polestar_Options/UI/Controls.lua color-picker references (swatch, native picker, restoration), Social Diary UI/Map/HeatSheet.lua (semantic swatches; no comparable native picker found in source search), BurstFX Core/OverlayColor.lua and UI/OverlayColorPicker.lua (custom RGB and explicit apply/cancel/reset). DR already has style-specific countdown palettes and outcome/warning colors. Discuss custom tint only for suitable cosmetic effects, preserve semantic colors; no implementation authorized.

2026-12-06 — Owner approved screenshot-based full-width Options layout, dedicated Studio footer button with slow colored glow only while window visible, and expanded B04 color tools. Explicit in-game build requested. Re-inspected actual Polestar Preview.lua 911–979 and Controls.lua 67–139/228–257, Social Diary Queue.lua 30–80, BurstFX InteractionSkin.lua 98–121 and OverlayColor.lua 114–183. First checkpoint: one new navigation destination, legacy combat visuals links resolve to Studio, existing Options controls reflow in four tabs and two-column Interface blocks, existing Studio uses full content space and larger viewport, no duplicate page/settings engine. Button uses shared Motion loop, stopped on hide/fold and static under Reduce Motion. Original approved artwork retained, no new profile/import/export controls. CI pending; color controls not included in this checkpoint. No live verification or release.

2026-12-06 — First standalone Studio commit 34dde96, CI 47645697130: Lua and other preflight checks passed; 33/34 overall. Five Python assertions and two extracted geometry fixtures encoded the old split-width, old category column count or prior Window route. Updated these tests to exercise actual separate-page switch, adaptive 2/4-column geometry, legacy Studio migration and visible-only color loop (including fold, close and Reduce Motion). No unrelated runtime changes. Exact follow-up CI pending.

2026-12-06 — Dedicated Studio navigation and visible-only button exact commit 2d9826be57358c90577d693285a6963e5eb4519e CI 47646166405 success, 34/34 and 367 tests. Recovered complete responsive test file after patch-script accident; all original test definitions plus a new test retained. B04 color editor implemented after that green gate. One account preference owned by Settings, validated detached drafts and explicit Apply, style defaults, shared/per-effect palettes, linked or independent text/glow, authored Original/Frost/Fel/Arcane/Blood/Holy, bounded relative intensity, HSV square/hue and HEX, before/after, bounded recents/favorites, cancel/reset. Existing embedded and live countdown glyph/edge renderers share resolution. No rank, boundary warning, outcome/class art, storage/history/network/gameplay timing changes; no preset import/export. Gradient fallback uses hue/HEX if gradient unsupported. Actual rendering, edit box/scrolling, native gradient, animation and color appearance must be verified in-game. No release/main merge. Competitive manifest regenerated for Settings change. B04 CI pending.

- Second H02 screenshot review: current popup is functionally green (45/45 preflight and 372 tests, run 47692004497) but still visually undersized against approved concept. Reopened exact concept and installed screenshot, inspected Polestar UI/QuickSettings.lua 19, 37–87 and Theme/Looks/Parts.lua 25–36 from the uploaded archive, and Horizon FocusAggregator.lua entry-provider separation. Retained existing frame surfaces, shared popup owner, data/navigation and preferences. Re-extracted tightly framed glyphs and actual star/chevron/section marks from original concept, enlarged title, labels and icon proportions, added group emblems and preserved the 280px width. No sample data, no additional controls. Populated recommendation/favorite groups remain conditional. Live match not claimed; verify again before moving on.
