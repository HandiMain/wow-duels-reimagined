# Duels Reimagined — Cinematic inspiration roadmap

Established December 11, 2026. Preserve all 44 candidates (C01–C44) in their original order. This is the active discussion queue for this reference, not blanket build authorization. Older roadmaps remain intact. Each candidate must be decided individually.

## Resume here — C02 cinematic rebuild / C03 artwork reverted

- C01 Showdown 2.0: owner approved a replacement, then approved the refined Arcane Collision concept combining the first two visual directions (clean curved dark/gold plates plus magical blue/orange collision). The third, banner-heavy direction was rejected.
- First build `e1cf0c0396f9a6bead4e4ee3e74283d3feaa371c`: owner rejected visual quality, saying it resembled the old Showdown.
- Revised build `49bd7babaca4a7e5e5e6875e4983e6b04cf271f2`: owner tested in-game and reported **visuals still do not look good, but animations are good**. Preserve the accepted animation choreography; reopen visual design only. Do not mark the feature verified or proceed to C02 until the owner accepts the visuals or explicitly chooses to defer/skip.
- December 11 visual repair authorized: eliminate the green rectangular texture artifacts, correct clipped character heads, improve depth, material quality and magical atmosphere. Text must follow EllesmereUI font matching when enabled. Preserve the accepted animation.
- Owner's next Forever screenshot confirmed substantial improvement after the green-artifact repair; green rectangles no longer visible in that sample and EllesmereUI font matching visible. Owner still requested a premium finish: center impact, hero framing, ceremonial heading, deeper metal and richer lighting. Keep existing accepted motion; move sample-model notice to the simulation label instead of the card.
- December 11: owner accepted the premium finish build (`c954066ad684e8d6741b9b7d1d162ec2b986ed33`), reporting "ok now its amazing" after earlier animation approval. **C01 visual and animation development CLOSED / SOLO IN-GAME VERIFIED (visual quality only); dedicated runtime AUTOMATED PASS.** Freeze approved artwork and choreography. No claim of full client, lifecycle, actual duel or multiplayer verification.
- Stabilization: Exact-build [CI run 48739121434](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48739121434) on `c954066ad684e8d6741b9b7d1d162ec2b986ed33`: dedicated Lua 5.1 countdown runtime fixture PASS; overall preflight FAIL (48/54 checks passed; 435 Python tests, 88 failures and 5 errors). Preceding build `425fbe9d0c53e456f386afc304f0469138b4d4b7` had the same failed check and Python test names and counts; comparison does not establish that all earlier revisions were regression-free.
- Owner requested all failures repaired before moving on. See [CI stabilization register](CI_STABILIZATION.md). First repair batch `69cea530e69ddb1ec388be0d66b8a3f7b482151b` is awaiting exact-build CI. Keep full preflight as a release gate; do not delete checks to manufacture a pass.
- Owner refined C02 to **both victory and defeat after a duel**, then approved the paired gold/silver-blue Elwynn concept (December 11, concept image generation 72dde2a1-50ec-4449-b443-8efb45c25bf1) and explicitly authorized the build. Latest instruction: this exact visual replaces the current ordinary victory and defeat visuals. C02 and the overlapping ordinary-result artwork part of C03 now share the existing DuelResult owner; no second result overlay or detector.
- C02 implemented/untested: bounded native zoom opt-in (default off), victory inward and defeat outward, normal restoration best effort, no forced rotation, CVar, world frame or emote changes. Yield to input, movement, combat, new challenge, unavailable APIs, Reduce Motion and known camera addons. Deferred results do not move the camera. Actual client interpolation, original zoom restoration and complete compatibility require real tests.
- C03 ordinary result visuals incorporated in C02 with the approved extracted gold laurels/crossed-swords and silver crest/red pennants, separate live native text, warm/cool atmosphere and distinct reveal/exit. Saved layout overrides retained; old series/tournament-specific layouts intentionally retained. No claim that all C03 cases are complete. Existing result durations, observed outcome gates, audio, data labels, statistics, and Showdown engine preserved.
- Owner's Forever previews rejected the new ordinary victory/defeat design and reported no visible animations or camera movement. Owner explicitly requested the prior designs restored. Restore original DuelResultBanner, title, stat surround, colors and position; no new result art. Strengthen entry/exit transforms on existing Motion clock while preserving resting geometry and duration. Explicit slash previews attempt optional camera even if live preference off; show skip reason and report observed zoom failure. Native camera test remains unverified. Previous exact-build CI 48745081421: dedicated mock camera/runtime PASS, 49/54 overall, 87 Python failures and 4 errors (same unresolved broader failure counts).
- December 11: owner rejected the minimal zoom-only motion and reported the original camera distance was not restored. Owner explicitly authorized the revised full cinematic victory/defeat effect. C02 reopened. Preserve the restored ordinary result art and existing result timing, audio and layout.
- C02 2.0 implementation (`f4ce77a2a20f3708813c7450d9024a5e79153087`): both outcomes push toward a close shot, then use sequential native pitch and opposite yaw sweeps; victory aims for a closer hero shot, defeat pulls outward during its sweep. Angles, rates and timings are proposed starting values, not observed measurements. No full-circle orbit, saved views, CVar writes, player movement or second animation owner. Monitored zoom restoration waits for measured stable distance within 0.15 yards and reverses estimated angular movement; maximum recovery period 4.5 seconds after restoration starts. Actual yaw/pitch are NOT measurable with this implementation; reversal is best effort. Player input, combat, movement, new duel, conflict or unavailable APIs immediately relinquish control and stop owned angular motors; safe cancellation attempts recovery. A camera-addon conflict or absent motor API/CVar disables the optional camera while keeping the result overlay. Preview command and default-off live setting preserved. Cinematic source is learning-only; independent controller, no copied assets or implementation.
- Regression fixture updated in `188933912f72debe429c81c831d9ee6e2db1f2f0`: simulated delayed, overshooting zoom and held angular movement, separate outcomes, recovery, cancellation and ownership. CI and native behavior not yet verified. Owner must test /duels finale victory, /duels finale defeat and /duels finale stop, compare initial and final framing, manually interrupt mid-orbit and verify no lingering movement, then repeat on both clients. C02 remains IMPLEMENTED / UNTESTED; C03 new ordinary artwork REJECTED / REVERTED. Keep broader CI stabilization release gate open. C04–C44 undecided.
- Owner tested C02 2.0 and liked its direction, but reported stepped zoom and key-tap-like orbit. Smoothness revision `b5e72fa18ba28428a4539d8903f25bb197bebf20`: replace stop-and-settle zoom commands with bounded incremental feedback following an eased time path; track outstanding zoom travel, overlap the push with angular motion, and hold each native motor through its sweep rather than restarting for speed changes. Recovery follows a timed zoom path before measured settling. Keep the existing safety gates, estimated angle reversal, result art, timing and opt-in. No CVar changes. Source and simulated runtime regression checks updated (`028f9384654ae43a498ce9d7a889e02cb49787bf`, `765228a496afb582f95f5d2c54c73cd0d3958091`). Native smoothness and restoration must be retested; no new verified status. Reference: Polestar GroundTrail Render.lua (observed vs estimated camera motion); Cinematic Camera.lua (documented motor restart snap and queued zoom travel, learning only).
- Owner then reported a sharp transition into the orbit, and victory in particular not returning to the original zoom (defeat appeared to return). Re-audited current and prior controller, Polestar GroundTrail Render.lua, and Cinematic Camera.lua lines 3034–3045, 3143–3167, 3170–3179 and 1954–1971. No native verified camera baseline exists. Recovery revision `fb80de4561f81f716130ff5dbfe377e1372487ea` separates artistic zoom from measured final settling, increases bounded corrections when requests produce no observed travel, scales recovery deadline to distance (6–12s), keeps zoom return independent of failed angular reversal, and reports original/final measured zoom in test chat. A standalone Lua 5.4 model of the recovery helper initially failed on ignored small requests; after adaptive retry, passed five modeled cases including 3.4→10, 7.2→10, 8.16→24, slow travel and ignored requests. This is not a full runtime or live client pass. Smoothness revision `e8f69b798a0865a36cde7e3616f15676fa4c037a` starts sustained yaw at the same time as the inward push and deliberately drops the intervening pitch beat because native yaw/pitch can block one another. Keep opposite sweep directions and distinct zoom paths, existing result visuals and safety gates. Updated runtime fixture and source-contract checks; exact-build CI and native testing pending. If restoration fails again, collect preview chat's saved/final zoom and termination reason before further tuning. Do not mark C02 verified.

### C01 approved intent and current boundaries

Use the approved single-screen Arcane Collision design from the December 11 conversation as the visual target: realistic live character models on both sides, curved premium metallic nameplates, names/classes and real rank emblems/rating neatly contained, bright blue versus fiery orange magic ribbons, independently layered arcane circles, luminous golden central VS and integrated countdown, feathered atmosphere and the unchanged underlying WoW HUD. Class colors may vary with actual identities. No faction-heavy banners, flat black rectangular panels, oversized class-icon fallback or fake character artwork presented as a live model. Keep real text/data independent of artwork.

Accepted motion direction: gathering and inward movement 0–0.43s, central collision around 0.48s, sustained movement/readability through 2.27s, outward release through 2.97s; no extension of the observed deadline. Short rematches use a compressed presentation. Retain the shared Motion driver, existing countdown/Fight/audio owners, Reduce Motion and cleanup. No forced camera changes. Preserve the series engine, networking, data and rank rules. The two-minute rematch window was an implementation choice, not a new game rule.

Solo testing: Studio → Showdown → Test in-game with scenario selector; `/duels showdown test`, Escape or `/duels showdown stop`. Simulated records must never enter real history, ratings, achievements or communications. Keep this existing preview while iterating; no duplicate simulator. The approved visual image and screenshots are conversation references; this document records the visual target in words, not the actual image files. See [Duel countdown visuals](DUEL_COUNTDOWN.md) for implementation details.

## Reference and licensing rules

- Primary: Polestar 0.4.5; complementary: EllesmereUI 9.9.6, Horizon Suite, Handi's BurstFX and other owner-supplied references.
- Cinematic v2.1.48 is a specialized research reference for camera behavior, layered visuals, event sequencing, spectator experience, Studio and conflict management. Original audit reported 804 files, 262 Lua files, 363,869 Lua lines including translations, and 507 texture assets; automated inventory plus relevant selective source inspection, not a manual review of every line or live testing.
- **Cinematic is All Rights Reserved. Owner explicitly requires learning only: no copied or adapted source, extracted assets, sounds, textures, animations or distinctive interface replication. No dependency. Independently design and implement better duel-specific versions.** Study principles, not protected implementation. Do not infer redistribution permission.
- Research leads from the discussion: Polestar Theme/Anim.lua, Preview.lua, Presets.lua (shared animation/preview patterns); Cinematic Visions/Cards.lua, Atmosphere/Letterbox.lua, Effects.lua (presentation priority, framing and Duel Vision heuristics); EllesmereUI animation options (reusable controls). These are leads, not proof of current source accessibility or client support. Reinspect relevant Polestar first, then other references and actual DR source for each meaningful decision. Never claim uninspected behavior.
- Do not copy Cinematic's WorldFrame manipulation or global audio-volume changes. Avoid taking over Blizzard input/UI or guessing secret values. Never infer verified ranked outcomes from nearby combat.
- One shared owner per responsibility. Review overlap with existing features and earlier rejected ideas before proceeding; a renamed feature is not permission to revive a rejection. Major UI: realistic in-game design and approval, then separate explicit build authorization. No code for unapproved ideas. Record actual test evidence and decision changes here after each candidate.
- December 15 private two-account verification and release gates are separate and unchanged. No main merge, release, version bump or invented PASS.

## Phase 1 — Cinematic duel experience

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C01 | Cinematic Duel Introduction | Upgrade / high | Replace the old introduction with coordinated real character presentation, class-colored atmosphere, VS and seamless countdown transition. | Recognizable competitive presentation without forced camera movement. | CLOSED — SOLO VISUAL APPROVAL; COUNTDOWN AUTOMATED PASS; FULL VERIFICATION PENDING |
| C02 | Duel Finale — Cinematic Camera | New / experimental | Optional native close-up, tilt, outcome-specific sweep and monitored camera recovery, exclusively after confirmed ordinary duels. | Uses the real game world; yields to player input, no camera control during active combat. | IMPLEMENTED / UNTESTED |
| C03 | Cinematic Victory & Defeat | Upgrade / high | Approved gold victory and silver-blue defeat artwork replaces ordinary result presentation, shared with C02. | Makes existing result card impactful; retains its ownership. | NEW ART REJECTED / REVERTED; EXISTING RESULT RESTORED |
| C04 | Duel Atmosphere | New / recommended | Subtle preparation, introduction and result overlays. | Consistent visual identity; unobtrusive and disabled during active combat by default. | IDEA / UNDECIDED |
| C05 | Critical Health Effects | New / experimental | Health-sensitive vignette with optional class accents. | Communicates danger without looking away; respect accessibility and readable health restrictions. | IDEA / UNDECIDED |
| C06 | Duel Moment Announcements | Upgrade / high | Distinct shared presentation for placements, rating records, promotions, tournament advancement and major achievements. | Highlights milestones without a duplicate notification system. | IDEA / UNDECIDED |
| C07 | Cinematic Event Director | Internal / high | Coordinate Showdown, countdown, Fight FX, results, achievements and sounds by priority. | Prevents overlaps and stale effects; extend existing owners, not a second animation driver. | IDEA / UNDECIDED |

## Phase 2 — Spectating and tournaments

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C08 | Dedicated Duel Spectator Mode | New / very high | Watch two duelists outside tournaments with scoreboard, names, classes, observable health and confirmed results. | Makes watching duels useful; validate actual observation limits. | IDEA / UNDECIDED |
| C09 | Nearby Duel Discovery | New / experimental | Find potentially ongoing nearby duels and select one to watch. | Helps navigate busy duel locations; heuristic detection is never verified ranked evidence. | IDEA / UNDECIDED |
| C10 | Duelist World Indicators | New / recommended | Subtle matching identifiers, class emblems and result marks for the watched players. | Distinguishes the fight in crowds without enormous nameplates. | IDEA / UNDECIDED |
| C11 | Spectator Combat Indicators | New / experimental | Display observable crowd control, casts and recent instant abilities. | Supports learning from fights; unavailable or secret data must stay unavailable. | IDEA / UNDECIDED |
| C12 | Tournament Broadcast Presentation | Upgrade / high | Professional introductions, round titles, player introductions and between-match transitions. | Improves tournaments and streaming while retaining existing spectator ownership. | IDEA / UNDECIDED |
| C13 | Tournament Focus Mode | New / experimental | Temporarily minimize unrelated DR elements while a watched tournament match runs. | Cleaner viewing; do not take control of the entire Blizzard interface. | IDEA / UNDECIDED |
| C14 | Tournament Grand Finale | Upgrade / high | Distinct final introduction and champion ceremony with portrait, tournament name and verified bracket accomplishments. | Makes the final special and strengthens the Hall of Champions. | IDEA / UNDECIDED |

## Phase 3 — Sound and atmosphere

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C15 | Dynamic duel soundscapes | New | Optional coordinated preparation, intro and outcome audio. | Immersion without disconnected sounds; respect existing audio settings. | IDEA / UNDECIDED |
| C16 | Sound variations | Upgrade | Select from variations without repeating the same sound consecutively. | Reduces audio fatigue. | IDEA / UNDECIDED |
| C17 | Critical health audio | New / experimental | Optional heartbeat or danger cue when reliable health information permits. | Alternative to visual warnings; accessibility and evidence gates. | IDEA / UNDECIDED |
| C18 | Sound priority management | Internal upgrade | Arbitrate overlapping notification, achievement and outcome sounds. | Improves existing audio ownership; never change global channel volume. | IDEA / UNDECIDED |
| C19 | Sound Pack browser | Upgrade | Categorized sounds, instant previews and clear pack identification. | Easier customization using the existing sound system. | IDEA / UNDECIDED |

## Phase 4 — Studio 2.0

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C20 | Interactive Studio Preview | Upgrade / very high | Select visible text, background, border or emblem in the preview to navigate to relevant controls. | Reduces hunting for settings; reuse one property/preview owner. | IDEA / UNDECIDED |
| C21 | Full Duel Sequence Preview | Upgrade / very high | Simulate Showdown, countdown, Fight, result and rank/achievement notification as a sequence. | Test a complete customized experience without another player; no real records. | IDEA / UNDECIDED |
| C22 | Studio Undo & Redo | New / high | Undo or redo recent visual adjustments. | Safe experimentation without resetting a whole category. | IDEA / UNDECIDED |
| C23 | Visual Style Presets | Upgrade / high | Curated Classic, Competitive, Cinematic and Minimal appearances across existing effects. | Coherent appearance with fewer manual changes. | IDEA / UNDECIDED |
| C24 | Personal Style Collections | New / recommended | Name, save and switch visual setups, optionally export them. | Player creativity without including ranked or character data; validate imports. | IDEA / UNDECIDED |
| C25 | Shared Studio Controls | Architecture / very high | Consistent reusable font, color, animation, border and size controls and settings contracts. | Avoid duplicates and inconsistent controls; audit existing owners first. | IDEA / UNDECIDED |
| C26 | Fullscreen Visual Preview | Upgrade / recommended | Temporarily hide or minimize Studio and preview at actual screen size; Stop/Escape. | Shows what effects look like in play; extend existing C01 test support rather than duplicate it. | IDEA / UNDECIDED |

## Phase 5 — Quality of life

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C27 | Duelist Action Wheel | New / high | Optional keybind radial menu for Hall, challenge, Combat Review, spectate and Quick Actions. | Fast access and potential controller use; respect secure actions. | IDEA / UNDECIDED |
| C28 | Sportsmanship Actions | New / recommended | Optional Bow, Salute or Congratulate actions in result card. | Encourages friendly play; never auto-send emotes or messages. | IDEA / UNDECIDED |
| C29 | Last Duel Session Recap | Upgrade / recommended | Optional previous-session summary in Hall using existing history and session statistics. | Continuity between sessions using actual records. | IDEA / UNDECIDED |
| C30 | Smart Duel Widget Visibility | Upgrade / recommended | Context-aware visibility during preparation, challenges, spectating and tournaments. | Less clutter without hiding useful controls; extend existing visibility owner. | IDEA / UNDECIDED |
| C31 | Duelist Keybind Map | New / low | Compact visual keyboard/controller map of assigned DR bindings. | Makes shortcuts discoverable; avoid a general keyboard manager. | IDEA / UNDECIDED |
| C32 | Smart Settings Search | Upgrade / high | Synonyms, typo tolerance, relevance ranking and direct setting navigation. | Keeps Options manageable as it grows. | IDEA / UNDECIDED |

## Phase 6 — Engineering and stability

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C33 | Why Is This Showing? | Upgrade | Explain why an element is visible, hidden or disabled in Diagnostics. | Makes settings and state conflicts understandable. | IDEA / UNDECIDED |
| C34 | Visual settings recovery | Upgrade | Bounded snapshot before major visual resets or preset changes. | Safe recovery without touching player records. | IDEA / UNDECIDED |
| C35 | Addon conflict detection | Upgrade | Identify supported overlapping camera, visual or spectator features and let optional effects yield. | Prevents conflicts; explain uncertainty, avoid speculative detection. | IDEA / UNDECIDED |
| C36 | Advanced performance profiling | Upgrade | Identify expensive animations, handlers and refreshes. | More actionable performance evidence using existing diagnostics. | IDEA / UNDECIDED |
| C37 | Inactive feature shutdown | Audit | Ensure disabled systems release unnecessary events, loops and animations. | Lower idle overhead; preserve legitimate shared subscriptions. | IDEA / UNDECIDED |
| C38 | Emergency visual recovery | Upgrade | Stop malfunctioning DR animations, previews and optional camera effects. | Safe cleanup without erasing history or competitive data. | IDEA / UNDECIDED |
| C39 | Client-aware feature availability | Upgrade | Hide unsupported options or explain client-specific limitations. | Avoids false compatibility promises; use current capability owner. | IDEA / UNDECIDED |

## Phase 7 — Experimental visuals

| ID | Idea | Type / initial priority | What it does | Player benefit / guardrail | Decision |
|---|---|---|---|---|---|
| C40 | Living Duelist Portraits | Upgrade / experimental | Controlled profile model poses, camera framing and lighting where supported. | Stronger character identity; safe portrait fallback. | IDEA / UNDECIDED |
| C41 | Environment-Aware Presentation | New / low | Adapt selected presentation atmosphere to zone or time of day. | Variety without unique interfaces for every zone. | IDEA / UNDECIDED |
| C42 | Duel Photography Mode | New / experimental | Manual out-of-combat screenshot presentation for characters, opponents and tournament victories. | Capture memorable moments; restore settings and camera safely. | IDEA / UNDECIDED |
| C43 | Animated Material Effects | Upgrade / high | Reusable smoke, light sweeps, magical energy, metallic reflections and animated masks. | Premium visual depth across existing surfaces; reuse C01 materials and existing Motion. | IDEA / UNDECIDED |
| C44 | Combat Review Presentation Upgrade | Upgrade / recommended | Observed spell icons, meaningful event markers and visual emphasis in current timeline. | Improves comprehension without reviving playback or inventing missing combat data. | IDEA / UNDECIDED |

## Original recommendation order (advisory only)

C08, C07, C20, C01, C21, C12, C27, C43, C33, C03. The owner chose sequential discussion starting with C01. Priority labels do not authorize a build.

## Deliberately excluded directions

Quest cameras/dialogue/mob markers; flight and skyriding cameras; AFK screensavers; fishing and campfire systems; global action bar or unit frame replacement; general cooldown manager, chat replacement, global weather effects/world UI recoloring, general talent calculator, arbitrary camera scripting editor and automatically controlling cameras during combat. These are outside the duel-focused scope.

## Decision and handoff protocol

Use IDEA, SKIPPED, DEFERRED, CONCEPT APPROVED, BUILD AUTHORIZED, IMPLEMENTED/UNTESTED, AUTOMATED PASS, SOLO IN-GAME VERIFIED or MULTIPLAYER VERIFIED as evidence warrants. An accepted animation does not certify the full feature. Record what changed, reason, commit, test evidence, next in-game test and outstanding limitations. Keep IDs permanent and never reorder, omit or silently approve entries. Read this file before continuing the Cinematic roadmap in a new chat.
