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
