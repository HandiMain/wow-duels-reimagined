# December 15 private multiplayer verification runbook

Status: PLANNED, not live verification. December 15, 2026 is the private test date. The player candidate remains configured for December 25 00:00 UTC (1798156800). This runbook supersedes earlier calendar, consent and retired command descriptions where they differ from current source. No private branch/build or early activation created here.

## Verified baseline and reference audit

R07 exact revision 69408e956fa983ed9889d3816edf3231f0ec1c07, Actions run 48277467636, job 148210875189: 54/54 preflight and 388 Python tests passed, including package reproducibility, independent blob checks, empty/LFS rejection and optional audio inventory. Rights and live installation remain open.

Reopened mounted Polestar 0.4.4.1 Quests/Party.lua 7–27 and 29–46 (versioned hello, sender matching, bounded messages, explicit acceptance), Quests/PartyChat.lua 324–331 (event cleanup), then EllesmereUI 9.9.6 EllesmereUI_ProfileSync.lua 13–18 and 32–49 (local membership ownership and exclusions, not a network protocol). Reviewed DR Communication, CompetitiveStorage, CompetitiveLifecycle, CompetitiveScope, SeasonRules, Settings, Commands, DualReview, PublicProfile, ShowdownSession, WarGames and calendar fixtures. Preserve existing single transport and evidence owners. No copied code. Current competitiveConsent is fixed true; mutual ranked agreement before countdown and explicit native acceptance still required. Historical consent-toggle instructions are stale.

## 1. Prerequisites and isolation

- Two authorized independently operated accounts with native addon messaging available. Communication.lua refuses Starter/Veteran trial restrictions and restricted chat; do not bypass. Confirm same supported client kind, region, ruleset and faction, actual mutually reachable outdoor characters. Test Forever and Retail separately. A same-account alt is not an independent peer.
- Start with only DR enabled on both clients. Close WoW completely before copying installation files or backing up data. Use dedicated test installation/WTF directories or verified isolated test account/character storage. Back up DuelsReimaginedDB, DuelsReimaginedCompetitiveDB, DuelsReimaginedCharacterDB and DuelsReimaginedCharacterPreferences including backup files. Preserve real roots; no destructive resets or merging.
- Choose one exact verified candidate. First install that unchanged player build on both test environments. Record commit, package digest, advertised competitive fingerprint, client/game build, language, UTC and sanitized Full Scan results. Report restrictions and intentional SKIPs accurately.
- Before ranked rehearsal, separately authorize a private revision with December 15 epoch 1797292800 in CompetitiveStorage.lua, regenerate the manifest using tools/community/test_competitive_manifest.py --write, and run exact-build preflight with calendar tests adapted to this separate epoch. Audit all hard-coded epoch assumptions first; retain before/at/after boundary, no-transmit, wrong-epoch and mismatch tests. The repository is public: a differently named branch in it is not private. Keep the early-epoch revision in an isolated local Git checkout, or a separately authorized genuinely private repository; never push it to any public branch, fork, tag or release. Run the existing preflight locally against that committed revision (or equivalent authorized private CI); label local results as local evidence, not GitHub Actions. Package that revision using the existing private packager after approval; use the same verified ZIP on both accounts. Retain unchanged Christmas candidate. No private branch, package or epoch edit performed here.
- Use only designated consenting peers. Different ranked epoch/fingerprint prevents compatible ranked agreement but does not isolate every non-ranked protocol. No unrelated groups, injected native events, packets, clocks, fake players or fabricated match outcomes.

## 2. Run order (repeat on each applicable client)

| Case | Actual actions | Required observation on both sides | Existing register scope |
|---|---|---|---|
| MP01 | Unchanged launch build, diagnostics, ordinary Blizzard duel | One observed local result per player, correct history/session, no ranked settlement on December 15 under Christmas calendar | R02/R03 live, B02, D01 |
| MP02 | One side disables addon and reloads; ordinary duel; restore matching addon | Enabled side keeps legitimate local history only; absence of response is not proof of addon absence | D01/D02 |
| MP03 | Matching approved private epoch builds, target peer; Ranked widget action and explicit native acceptance | Agreement before countdown, no auto-accept, complementary result and canonical history, provisional placement as appropriate | D01–D04 |
| MP04 | Reverse challenger, deliberate unranked/native duel, decline and cancel | Correct distinction, no late promotion, cancelled result or duplicate points | D02–D04 |
| MP05 | Controlled fast acceptance, retreat, interruption/disconnect; reconnect and reload | Only established outcomes count; incomplete agreement/result not ranked; no false win or duplicated settlement | D02/D03/D05 |
| MP06 | Genuine separate wins/losses, repeat rival, compare placement/history | Both clients agree on eligible evidence and pair-weight restrictions; use deterministic policy, not guessed deltas | D03/D04 |
| MP07 | Inspect designated peer profile | Actual response only, correct identity, missing/offline response handled; no fabricated remote stats | PUBLIC/PROFILE |
| MP08 | Normal duel; inspect Combat Review and automatic exchange after combat; reload and check review/note | Local and peer-reported track distinguished, no stale/wrong-peer data or ranked side effects | REVIEW-AUTO01 and current dual-review checks |
| MP09 | Showdown invite/accept/decline, both ready, explicit launch and actual rounds; disconnect/cancel once | Only valid confirmed rounds advance, no fabricated score, series excluded from ranked settlement; cleanup | SHOWDOWN |
| MP10 | Organizer creates tournament, second account joins/checks in; lobby/chat/meeting zone | Correct role, roster and real delivery; host cannot fight; only registration verified with two accounts | Tournament |
| MP11 | Retail native War Games and spectator with required independent roster/captains/host if available | Actual native entry, scoreboard/countdown/restoration; W1 remains disabled; no Forever certification | G01+ |
| MP12 | Restore unchanged candidate and original backed-up test state | Christmas calendar closed before opening; original data intact; no private ranked journal imported | A03/A05, B02 |

A single pair cannot establish three independent rivals, full placement eligibility, multi-peer convergence, independent peer corroboration, complete tournament brackets, organizer failover or full War Games coverage. SeasonRules requires 20 quarter credits (five full-weight equivalents) and three distinct positive-weight rivals for nonprovisional rank. More controlled characters can exercise identity behavior but are not independent peers. Additional consenting participants required. Malformed packet/clock injection remains offline-only. Mark unavailable scenarios NOT OBSERVED.

## 3. Evidence and stop rules

Record existing RELEASE_VERIFICATION.md IDs with MP locator, exact installed build/hash, client/build/locale, UTC, role A/B without real names, actions, expected and actual observation from both sides, sanitized reports or screenshots, status. Native send acceptance is not evidence of receipt. Compare both clients before marking MULTIPLAYER VERIFIED. Do not copy raw SavedVariables, player IDs or payloads into public issues/docs.

Stop on unexpected Lua error, mismatched ranked history, unexpected mutation, duplicate reward, wrong opponent identity, missing privacy boundary or failed restoration. Preserve isolated evidence and reproduce against last verified baseline before changing one owner. Return to unchanged candidate only after restoring backed-up environment with WoW closed. Never import private peer journals.

R07 media rights, A01 sustainable retention, A02 late-conflict/finality policy and outstanding release verification remain open. No date, gate, rating rule, consent setting, version, runtime module or publication changes. December 15 is a verification milestone, not permission to publish.
