# Existing-system engineering audit

Authorized 2026-12-08. SP12 visual approval recorded; SP13–SP21 not proceeding. No changes to approved art, layout, translations, rating rules, match format or protocol revisions.

| ID | First implementation checkpoint | Follow-up |
|---|---|---|
| E01 | Categorize send outcomes without changing legacy return reasons; isolate subscriber mutation and failures. | Protocol-specific retry/ack audit and two-account tests; never automatically resend competitive commands. |
| E02 | Clear presence state across world transitions and reject stale rosters. | Audit other session owners and actual reload/disconnect recovery. |
| E03 | Register preview events only while the rehearsal is active. | Measure other event owners before expanding. |
| E04 | Cancel superseded presence and War Games request timers; retain ticket fallback. | Audit all other delayed callbacks. |
| E05 | Refresh Battle.net snapshot after 10s in addition to event invalidation. | Review other caches and measure API calls. |
| E06 | Isolate history row reset failures, hide expanded content on exit, clear old model texture identity. | Review other pools. |
| E07 | Guard visibility, scheduler, diagnostic and timing callbacks; preserve queue coalescing. | Compare actual paint counts. |
| E08 | Validate account IDs and distinguish Retail game accounts; deduplicate exact character routes without guessing ambiguous routes. | Real multi-account verification. |
| E09 | Restore dropped native rows; rebind model if unit token changes; preserve approved art. | Real spectator lifecycle test. |
| E10 | Add refresh, spectator and model resource counters to existing diagnostic audit. | Measure warmed baseline and repeated usage. |

This is a scoped first hardening pass, not certification of every subsystem. No external code copied. Fresh access to Polestar, EllesmereUI and Podium archives remains blocked; prior documented patterns only. No live performance claim. CI and in-game verification pending.

## Second hardening checkpoint

First implementation commit c0e9834 passed CI. Follow-up regression commit e7dd98f still running when this pass began. E01/E02/E04: DualReview pacing callbacks are one-shot and bound to their exact transfer; old callbacks cannot advance a replacement session or clear its timer. Reject invalid clocks and expire at the deadline. PublicProfile treats a thrown send as refusal and retains explicit retry/cooldown semantics; public responses are also error-isolated. E07: a coalesced refresh request can re-arm after a transient safety failure. E10: expose DualReview session/timer/receipt counts to the resource audit. Added focused regression cases for each path. No protocol, manifest input, visual, or locale changes; no new automatic sends or retry policies. Broader session and pool audits and live verification remain open.

## Third hardening checkpoint

CI e7dd98f passed. CI 195e06b passed 53/54 preflight checks; the remaining Python assertion expected the former unprotected profile response call. Updated that source contract to require the protected call with the original sender intact; runtime tests retained. E03/E06: local character showcase ignores unrelated target/focus changes and releases live subscriptions when switching to simulated views; inaccessible unit data fails closed. E05/E08: Battle.net cache now owns an indexed account lookup, returns detached copies, expires even when the clock resets, retries incomplete reads after one second and rejects duplicate account IDs. Regression tests cover the changed paths. These are targeted repairs, not full-module certification; CI and live measurement still required.

## Fourth hardening checkpoint — 2026-12-09

CI 9418396 passed, including the corrected profile source contract. Reference archives accessible again: inspected Polestar Core/Pause.lua (arming identity and one-shot expiry), Core/Perf.lua (opt-in sampler teardown), Core/Engine.lua (generation-bound memoization); EllesmereUIOptions/EllesmereUI_FramePool.lua (generation/visibility and release cleanup), EUI_CDM_Lifecycle.lua (event-driven readiness); Podium/Podium.lua (model clearing on hide, sequence invalidation). Adopted the ownership principle within existing systems, no reference code copied.

E02/E04/E10: tournament's nine existing timer slots now reject a callback belonging to a replaced slot or session, including already-fired callbacks. Remote grace rearming checks the exact notice and owner; roster subscriber checks session owner. Detached reliability self-test covers slot cancellation, replacement and duplicate invocation. E04: notification deferred callback executes once, restores resource count on scheduling error, releases failed result-wake latch; existing expiry and instance timers invalidate before cancellation. E03/E09/E10: spectator introduction reuses one live deadline guard instead of constructing a new closure per native digit callback; diagnostics report its presence and mock tests check teardown. No visual, protocol, rank, translation or storage changes. No new settings. Latest CI and live verification pending.

## Fifth hardening checkpoint — 2026-12-09

CI 08907a1 passed. Fresh reference inspection: Polestar/Core/Engine.lua (generation-bound memoization at 3069–3077 and 5188–5191; reused scratch collections at 16100–16103), Polestar/Core/Perf.lua (opt-in profiling), and EllesmereUIOptions/EllesmereUI_FramePool.lua (generation-bound reuse). Existing storage already has exact-equality validation memoization; no weaker cache, schema change, pruning, or unchecked data sharing introduced.

E05/E07/E10: PersonalRecords validates the as-of time once, finds consecutive UTC-day runs without sorting a temporary array, limits finite performance windows to 40/100 eligible matches, removes per-block and per-chart-point aggregate allocations, and avoids a duplicate full-history array when calculating class matchups. All-history mode remains complete. PersonalHistory adds detached indexed local row access using the existing canonical row/ID index; CompetitiveStorage uses it for the latest accepted challenge observation and up to five Showdown round lookups instead of copying a page or constructing full history statistics. The existing complete validation, evidence rules, SavedVariables encoding, write paths, and retention limits remain unchanged. Added 8192-row both-client storage checks and bounded insights regression checks. No new public features, art, settings, or localization strings. Live timing/memory comparison and latest CI remain pending.

## Sixth hardening checkpoint — 2026-12-09

CI 4af3162 passed. Inspected Polestar Core/Engine.lua (generation-bound memo at 3075 and 5188), Core/Perf.lua (idle watcher teardown); EllesmereUIOptions/EllesmereUI_FramePool.lua (generation and visibility lifecycle), EUI_AuraBuffReminders_Lifecycle.lua (visible-only subscription); Podium/Podium.lua (model cleanup on hide at 3068–3071). Reused the existing UIRefresh owner, not a new scheduler.

E03/E06/E07: competitive pages and player profile coalesce resize requests into separate presentation-only scopes in the existing queue, retaining synchronous explicit actions and cancelling work when hidden. Main-window close cancels queued work and marks data dirty for the next open. Removed the obsolete permanently hidden Competitive Opponents panel (its three rows, decorations, and full-list sort); the visible History Together and Rivalries views remain. Season history rows are only laid out when their panel is visible. PlayerShowcase skips hidden backdrop/crest resize work and reuses an in-progress model request for up to one second; subsequent paint can retry, without an added timer. Added actual page-controller and model mock tests for 100-event bursts, cancellation, no hidden panel allocation, and pending model reuse. No visible feature, artwork, storage schema, ranking rules, protocol or new translation changes. Existing translation catalog keys remain. Latest CI and real-client responsiveness/memory checks remain pending.


## Seventh hardening checkpoint — startup and idle audit — 2026-12-09

CI 3227736 passed. Fresh reference inspection: Polestar/Core/Init.lua lines 1459–1503 separates saved-state initialization and login queues, removes one-shot listeners and releases queues after completion; Polestar_Options/Polestar_Options.toc and EllesmereUIOptions/EllesmereUIOptions.toc use LoadOnDemand. Adopted deferred visual construction within the existing single addon rather than splitting packages or moving gameplay initialization.

Addon Status now registers search and the deferred diagnostic root at load, builds its visual tree on first visit, reuses it thereafter, and leaves cold refresh/scroll calls allocation-free. Search's explicit check runs only after successful visible navigation. Presence, group discovery and communication owners remain eager and unchanged. Native Blizzard Settings registers the same canvas and category at login, but constructs its textures, four buttons, labels and cosmetic effects on first show. Subsequent visits reuse the same view. Existing animation, input, search, localization and native registration behavior retained. Extended the real mocked landing controller and refresh preflight to exercise cold construction, first show, warm reuse, and teardown.

Engineering audit disposition: E01–E10 all have targeted hardening; automated CI on passes 1–6 is green on corrected checkpoints. No blanket certification of all timers/caches/pools, no live CPU/heap/latency claim. E01 protocol-specific acknowledgment and safe retry decisions remain feature-owned and require two-account evidence; E02/E08/E09 require live interruptions, real account routes and native spectator restoration; E03/E04/E05/E06/E07/E10 require warmed baseline and resource measurements. Keep core readiness, SavedVariables validation, localization catalogs, shared Motion and shared UIRefresh intact. Options and War Games construction remain candidates for profiling, not an unconditional rewrite; standalone LOD packaging is intentionally excluded. Stop speculative optimization here until measured evidence justifies changes. Latest CI and Retail/Forever verification pending. No new player text, settings, art, protocol, schema or rating changes.

## Stabilization — 2026-12-09

Forever isolated live reproduction: Blizzard attributed five blocked actions to Duels Reimagined; technical report recorded ADDON_ACTION_BLOCKED x5, UNKNOWN(). The shared range owner invoked combat-restricted CheckInteractDistance without a combat gate. Guard before invocation, fail closed on missing/secret/error combat status, preserve out-of-combat range checks and active duel evidence. Added both-client mocked regression coverage. Polestar archive unavailable on fresh lookup; prior safety patterns only. Live retest required to establish whether this accounts for all five incidents. Separate startup CI mock failed due to nil parent resolving through its fallback metatable; correct mock visibility lookup. Competitive storage reports invalid_or_unsupported_storage; no data repair, reset, or validation relaxation without actual account/character evidence. Addon version and blocked action detail remain open. No new player text or settings.


### Stabilization follow-up

User retested the combat guard on Forever: no captured incidents and no observed recurrence of the blocked-action symptom (provisional solo verification; Retail not verified). Uploaded account and character current/backup roots were inspected privately: both v2 LOCAL, probe counters, zero session index, no competitive duel observations. Root shape should validate with the correct owner; exact live owner and loaded-state match remain unverified. User explicitly permits discarding personal development history; recommend a manual reset of only the two competitive roots, not settings, with no reset behavior shipped in the addon. Added sanitized empty-root/owner-mismatch/reset regression case for both mocked clients. CI 2e876e8 failed after the new combat test left the shared test process in combat; restored mock state before subsequent diagnostics suite. No production code, protocol, schema, version, art, or localization changes in this follow-up. Actual storage retest and CI pending.
