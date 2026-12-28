# War Games and tournament release audit

Local working build `5fddc7a2a421e77b8a19265210f00b443cd66e51` on develop, based on `24caa591`. All matches and connections below were simulated. No live match, external message, account data or saved player record was used.

Local verification on 2026-12-26 passed 61/61 preflight checks, 487/487 Python tests and 7/7 standalone Lua checks in 124.30 seconds. All 180 Lua files compiled. The package check uses the committed baseline. The new simulation ran within preflight against the working files. The audit note was written separately.

## Tournament follow-up

The [recovery rules](TOURNAMENT_POLICY.md) and [simulation results](TOURNAMENT_DISPUTE_STUDY.md) supersede the original finding below. The organizer can close an unresolved match after the replay or waiting limits. Affected players do not advance. Live delivery remains unverified.

## Tournament chat follow-up

The lobby uses directed T2 addon whispers between the organizer and confirmed group members. The organizer sees and redistributes each accepted message. A reply is visible to the room. A mute affects future ordinary lines on that client, including ordinary organizer chat. Organizer announcements and pins remain visible. A player with only a partial registration roster must still rely on the organizer for other authors' names. This is a shared room with no end-to-end privacy guarantee.

Chat stays in memory. Up to 120 lines and 96 outbound copies are retained, with a receipt and cooldown per current sender. The organizer now has up to 60 seconds to drain queued copies at the existing half-second pace. A player's confirmation still expires after 45 seconds. A missing confirmation does not prove that the room missed the message. Retry uses the original message ID. Combat, temporary congestion or a send throttle can delay delivery. An offline recipient can miss a line and no chat history is transferred on reconnect.

The optional Y mode check sends a player's current announcements-only flag on opening chat or returning from combat with chat visible. Only a registered sender can request it, at most once per five seconds per sender. The host replies to a mismatch using the existing C control. Older builds can miss the repair. No saved format or match rules changed. Finalization closes outgoing chat. A remaining view expires at the finish timestamp plus 120 seconds, even when the stored registration snapshot says open.

Offline regression coverage lives in check_tournament_creation.lua and fixtures/TournamentGroupSimulation.lua. Includes three simultaneous submissions to 32 recipients, dropped acknowledgments, repeated and out-of-order messages, a missed unlock, combat, membership changes, history rollover, hidden window cleanup, session stop and final expiry. A separate Lua 5.1 model run processed 22,000 submissions with the last two post-collection samples at about 152 KiB, 120 retained rows and no queued copies. This does not measure live WoW frame or network cost.

**Live MP10 still open.** Use matching Retail builds first. Confirm the host and a registered player can send, reply, pin, mute and reopen chat after a missed unlock. Check long translated text at narrow floating widths. With a third participant, compare all three copies and check that a nonmember in the group receives none. Verify the last view closes after finalization. Repeat on Forever later.

## Original release decision before the fix

**A second disagreement can strand a tournament.** In an additional Retail and Forever simulation, both duelists reported a win. Both agreed to replay the game and again reported conflicting winners. The bracket correctly awarded no win. The organizer could neither finish nor cancel. The organizer and both players retained active commitments after the second dispute. Closing the window or network session does not release those commitments.

Handi requested discussion before changing the rule. Keep the existing single replay, two-player agreement, owner controls, confirmed results and Ranked separation intact. Do not promise recovery for this case. Decide who may end an unresolved tournament, how absent players are treated, what goes into history and how returning players learn the final status. Before shipping, test duplicate, stale and missing approvals, organizer reload and offline entrants with whatever policy is approved.

## Tournament checks

The production runtime test now loads [a three-client simulation](../tools/community/fixtures/TournamentGroupSimulation.lua). Each player has an independent in-memory journal. The test uses the addon's session, lobby, registration, bracket, result confirmation and recovery logic with a controlled clock, simulated group identity, duel observations and message delivery. It runs the following six paths in each client configuration.

| Situation | Expected outcome |
| --- | --- |
| Bracket refresh overlaps the second result | Both reports arrive. Both finalists must acknowledge the log. Completion releases all three commitments and saves matching winner records. |
| Group list disappears, then a brief reconnect occurs one second before expiry | The observation gap and reconnect both break the five-minute absence. Only a fresh continuous absence can cause a forfeit. |
| Both claim a win | The bracket pauses. Each duelist may agree once. A new assignment becomes available only after both agree. |
| Organizer reply lost | Reopening the participant session retrieves the recorded result without a second score. |
| Organizer cancels before play while a player is away | The returning player recovers the cancellation and nobody receives a result. |
| Two simultaneous refreshes and one disconnect | The connected player still receives the bracket. |

Also checked empty registration status, actual lobby relay and session cleanup. The completion notice and chat shared a message prefix. Routing now distinguishes the population key from the event ID before the existing owner and sequence checks. No wire format, ranking formula, award, archive limit or saved data format changed.

Existing suites cover sparse brackets, best-of-one, three and five, recovery, disputes, byes, forfeits, tournament controls, spectator data, ceremonies and world markers. The session simulation does not establish reliable delivery for large live groups or automatic takeover after organizer loss.

## Retail War Games

The [War Games test](../tools/community/check_wargames_runtime.lua) now includes player and spectator requests for 2v2, 3v3 and 5v5. It changes the group between drawing the button and clicking it, crosses the shared pending-request lock in both directions, withholds location and friend data, refuses a ready check and replaces the arena list. A missing game account stays unknown. An arena reported earlier loses its current listing label when the catalogue changes.

Existing safety checks cover leadership, exact team size, combat, duplicate captains, offline friends, empty or restricted opponent data, timeouts, arena transitions and cleanup. Captain-to-captain messaging remains off. Forever still excludes War Games. No match or score is inferred from a request.

## Remaining live evidence

An independent Retail group can verify Blizzard's real invitation and acceptance flow, spectator entry, ready checks, map availability and arena transitions. A tournament needs a separate organizer and two duelists to verify real whispers, a native duel, reconnect, saved history after reload, and unchanged Ranked results. Keep Forever live tournament checks after Retail. See [policy](TOURNAMENT_POLICY.md) and [release register](RELEASE_VERIFICATION.md).
