# Tournament disputes and missing results

## Implemented follow-up · 26 December 2026

See [current rules](TOURNAMENT_POLICY.md). The earlier study below records the starting point. The addon now offers a second replay, closes unconfirmed matches without a winner when the organizer confirms, keeps an empty final from producing a champion, and supports last-resort recovery when the organizer or a finalist disappears. Witness scoring remains excluded. The installed Forever copy of Honorless also distinguishes nearby witness reports from player results in its duels.lua file.

- Run `lua tools/community/fixtures/TournamentResolutionTests.lua` for 18 three-client scenarios across Retail and Forever. Both simulated clients exercise missed log pages, lost confirmation messages and receipts, interrupted play, five-minute review, late or absent finalists, leaving an abandoned event, reopening after exhausted replays, a successful second replay and replay use split across games. These checks also run with the production tournament suite.
- Run `lua tools/community/compare_tournament_disputes.lua` for the full comparison. All 3,900 conflict positions across 336 draws now continue through the **real bracket engine** after two disputed replays. The results match the independent model. There were 2,964 playable finals, 600 missing opponents and 336 disputed finals. Every no-champion outcome was checked.
- The `large` mode tests 32 entrants, best of five, with short fixture names and evidence IDs. The 310-row case used 79 page requests and 81 acknowledgement messages, down from 345 acknowledgement messages. At 0.75 seconds per gap that is 60 seconds before delivery delays. With two replays in every series the 558-row fixture used 109 requests and 111 acknowledgement messages. An altered last message was refused. Counts depend on actual roster and evidence lengths. Live throughput with 32 clients remains unknown.
- The wire and journal tests are offline. There is no independent proof of a player's actual win from a spectator. A host receiving zero reports cannot tell whether a duel has been played. A disconnected organizer cannot be replaced by this local exit. Test group loss, delayed messages, confirmations, no-champion history and return after reload in Retail first.

## Historical baseline and design comparison

Local study on 26 December 2026. Working addon build `1525de63a3da39dcbfed7730ebe8a5526cd2449e` on develop. All players, network conditions, game observations and clocks were simulated. Only the protection for pending reports, retries and related player guidance are implemented. The alternatives below are for discussion with Handi.

## What went wrong

Alpha won the final. The organizer received Alpha's win. Bravo's addon observed a loss, but its message never arrived. When Alpha disconnected, the organizer waited five minutes and could save Bravo as champion by forfeit. This happened under both client configurations, even though neither duelist had reported a win for Bravo.

The organizer now stops the forfeit countdown as soon as the first report is recorded for the current game. Withdrawal cannot override that report either. A player with a saved result can resend it. Automatic recovery attempts up to three submissions including the initial send during a recovery window, waits for the current request or transfer, checks the same assignment, and stops on acknowledgement or expiry. Reopening checks the organizer's record before resending. The five-minute rule remains for a normal disconnect before a report. A game for which the organizer receives **nothing from either side** is still indistinguishable from an unplayed game at that end.

Past records remain readable. A pre-fix forfeit over an unresolved report cannot be newly finalized by an updated organizer. Use the same updated build for the whole group. The fix cannot change the actions of an older organizer.

## What the actual session tests showed

The [simulation](../tools/community/compare_tournament_disputes.lua) runs 12 scenarios per client using the [three-client test](../tools/community/fixtures/TournamentGroupSimulation.lua). It uses the addon’s real session, lobby, journal, assignment and confirmation logic. It supplies simulated duel events, clocks, group identities and whispers. A passing probe can reproduce a limitation.

| Case | Outcome |
| --- | --- |
| Both reports disagree again after a replay | No champion. All three commitments remain after the organizer reopens. |
| A best-of-three reaches 1–1 after using a replay in game one | A new dispute in game three has no replay available. |
| One player withholds replay consent | Still paused after 620 seconds. |
| Both agree to replay and report the same winner | The bracket records that winner. Final acknowledgement is still separate. |
| Two-minute readiness expires, or a duelist reopens their session | The affected player sees expired readiness. With no result pending, pause, acknowledgements, resume and a fresh assignment recovered both cases. The organizer knows only which confirmations arrived. |
| No second result ever observed | No winner. This needs a separate recovery decision. The addon must never manufacture the missing report. |
| All three automatic sends lost, winner offline and organizer reopens | No forfeit after more than five minutes. Manual resend recovers Alpha as winner. Direct withdrawal and offline forfeit are also blocked. |
| First one or two messages lost | The next attempt recovered the right winner. Exactly two reports remained in the organizer's log. |
| Organizer temporarily unavailable | Saved results recovered after the organizer returned. No permanent takeover was simulated. |
| Losing finalist leaves before acknowledging the final log | Both reported the same outcome, but completion remained blocked until the finalist returned and acknowledged the log. |

## Comparing rules for two contradictory reports

A separate model used 14 scripted situations at each of three decision points. These cover the first conflict, a different disputed game in a series that used a replay, and a conflict in the replay itself. Each rule saw the same situations. These are deliberate stress cases, not estimates of player behaviour.

The table focuses on the replay itself ending in disagreement. One scenario has a permanently absent organizer. All eight options have to wait in that case under the current authority rules. The other 13 give these outcomes.

| Rule | What happened with an available organizer |
| --- | --- |
| Keep current rules | All 13 stayed on hold. |
| End the event with all three approvals | One closed, 12 stayed on hold. |
| End with two of three approvals | Three closed, 10 stayed on hold. Two people can end an event for everyone. |
| Organizer names the winner | 13 decisions lacked matching evidence from the players. |
| End the whole event without a champion | All 13 ended, including events with unaffected matches. |
| Neither duelist advances | All 13 affected series ended without a winner. Other matches can continue if the bracket allows. |
| One replay per game, then neither advances | Same result for a disputed replay. On a *different* disputed game, five fresh games produced matching outcomes, seven pairs did not advance, one fresh game still lacked a result. |
| Up to two replays per series, then neither advances | Even after a disputed replay, five fresh games produced matching outcomes, seven pairs did not advance and one still lacked a result. |

Each row models the next decision only. A replay needs two distinct approvals for the current dispute and two matching fresh reports to score. A duplicate approval, another player's vote or an old approval cannot fill the second slot. The timed alternatives allow 300 seconds to agree when another replay is available. The response window never decides the outcome of a duel already in progress. For a later game with a fresh replay available, the 120, 300 and 600 second windows allowed 2, 5 and 6 clean replays respectively in these same deliberately timed examples. Those counts do not establish an optimal timeout.

## How much of the bracket can be saved?

The real bracket engine produced 336 draws across both clients, every field size from two up to each supported capacity, and best-of-one, three and five. At each of 3,900 played series positions the test forked the log before the deciding game, produced a conflict, agreed to replay, produced another conflict and reopened the saved bracket. It checked the earlier scores and refusal to award a champion. Only the hypothetical continuation used a separate model.

Assuming a single unresolved pairing, with neither player advancing and every other playable series resolving normally, 2,964 positions still permitted a played final. In 600 positions the last opponent would be missing. Another 336 were disputed finals. A missing opponent must not silently produce a champion under this proposal. These are counts of bracket positions, not release success rates.

| Full field | Positions that still allow a played final |
| --- | --- |
| 4 entrants | 0 of 3 |
| 8 entrants | 4 of 7 |
| 16 entrants | 12 of 15 |
| 32 entrants | 28 of 31 |

## Recommendation for discussion

Give the two duelists up to two mutually agreed replays across their series. Only replay the disputed game. Preserve every confirmed game. For a verified conflict, allow five minutes for agreement when a replay remains. If the attempts are exhausted or consent expires, record the pairing as unresolved and advance neither player. Do not invent a defeat, prize or Ranked change. When that prevents a played final, close without a champion. This option can still hurt an honest player when an opponent deliberately refuses. It needs approval before use.

A missing report is a different case. Protect the record, try to recover the original and do not treat silence as consent or a loss. Decide separately how to release players if a result, organizer or final acknowledgement never returns. No proposed closure should be shipped without durable terminal records for returning players and protection against late messages from the old event.

A second replay also needs a compatibility review. Current assignment and message validation accept only attempts 0 and 1. A full 32-player best-of-five bracket can use 434 log entries with one successful replay per series. Two can require 558, above today's 497-entry limit. Test the journal, transfer, acknowledgement, archive and UI limits before enabling this proposal. Never truncate evidence to fit.

## Can the organizer settle a dispute from WoW chat?

**Keep the announcement as a clue only.** It cannot safely replace either player's report or break a tie. No scoring or replay rules changed in this study.

On Forever, the installed Social Diary addon explicitly ignores result lines about two other nearby players in `Features/Duels/Capture.lua`. [Honorless](https://www.curseforge.com/wow/addons/honorless) also describes nearby duel observations. These are indications that an observer may receive a line. Delivery, distance, timing, name formats and live Retail behavior still need in-game evidence. The Forever API lists no winner in [DUEL_FINISHED](https://wowlua.dev/api/events/DUEL_FINISHED). The [system chat fields](https://wowlua.dev/api/events/CHAT_MSG_SYSTEM) include a chat line ID, but nothing that identifies our assigned game and replay.

Our current detector treats nearby duels separately from personal results. The spectator display reads the organizer's bracket, so it cannot independently confirm a winner. In the [offline study](../tools/community/study_tournament_witness.lua), a hypothetical observer used the existing detector's localized parsing helpers with stricter name and readiness checks. The simulated organizer could recognize a clear knockout with two full names. Short names, a different realm or surname, whispers, retreats and conflicting lines could not supply a winner. The real bracket rejected a report from the organizer and accepted the same report from a participant on a disposable copy.

| Simulated situation | What it showed |
| --- | --- |
| Both claim victory in a replay, and the organizer sees Alpha win | That line could describe the replay or an earlier fight whose announcement was delayed. In two deliberately identical observations with opposite true winners, voting for Alpha picked the wrong winner once. This is a counterexample, not an error rate or a measurement of WoW delays. |
| Bravo wins, both initial reports are dropped, and the organizer only sees Alpha win a separate duel 18 seconds later | The assignment still looked open. Even without a late chat message, the name filter picked Alpha. Automatic retries recovered both original reports and correctly awarded Bravo the match. The separate duel was represented by synthetic chat input. |
| A report is missing, or both duelists agree against the observer | The current session waited for the missing report and honored matching reports. An announcement did not create a personal win for the organizer. |

Run `lua tools/community/study_tournament_witness.lua` with Lua 5.1 from the repository root. All 48 offline checks and 10 three-client sessions passed across the Retail and Forever simulations. The existing detector, tournament production and dispute comparisons also passed. All game inputs were simulated. Only the test and these notes were added for this investigation.

## Reproduce

Run `lua tools/community/compare_tournament_disputes.lua` with Lua 5.1 from the repository root. Add `model` to skip the three-client probes. The regular production runtime test also runs the protection, retry and readiness regressions. Use `.\Verify.ps1 -LocalOnly` for full Windows verification. Live WoW delivery and acceptance remain unverified.

Local checks passed on the working addon, with 61/61 preflight checks, 487/487 Python tests, 7/7 standalone Lua checks and 180 files compiled in 139.46 seconds. The package check used the committed baseline. These study notes were written separately.

## Large-event follow-up

A separate timing check fed the actual tournament acknowledgement encoder completed full brackets with short sample names and evidence IDs, no replays and every series going to its deciding game. At the existing 0.75 seconds between messages, one finalist's acknowledgement alone takes the following time in ideal conditions. This excludes the preceding bracket download, additional network delays and any retries.

| Entrants | Best of 1 | Best of 3 | Best of 5 |
| --- | --- | --- | --- |
| 4 | 9 s | 18 s | 27 s |
| 8 | 18 s | 39 s | 60 s |
| 16 | 36 s | 81 s | 126 s |
| 32 | 72 s | 165 s | 258 s |

The largest case emitted 345 messages per finalist. Test a shorter confirmation exchange against dropped and duplicate messages before release. Preserve the requirement that the finalist's full record matches. The 120-second automatic recovery window can also expire during a long transfer. Until that is addressed, manual resend may be needed after the transfer ends.
