# Changelog — Duels Reimagined

Player-facing changes only. This is the permanent release ledger, not proof of live behavior. Before the first public release, 1.0.0 remains frozen and all entries stay under Unreleased. Once a release is approved, archive its reviewed entries under a stable version heading and date, retain earlier entries, and open a fresh Unreleased section. Never rewrite a published version's history or treat a developer commit as a release.

## [Unreleased] — 1.0.0 beta

**Status:** Implemented development features and approved design work; individual verification remains in docs/RELEASE_VERIFICATION.md and subsystem records. No release date or published package is asserted. This initial inventory is a launch-note draft consolidated from the present source and roadmap, not a complete reconstruction of every historical commit.

### Improved
- Ranked rematches retry a busy opponent check and show when Ranked is ready. Countdown numbers follow their circle. Unlocking Ranked plays the celebration without rating ticks.
- Retail duel banners wait for combat to clear after a duel and recheck totals that disagree with the full meter category. Removed an unnecessary caption from victory and defeat.

### Added
- Ranked Season 1 begins December 28, 2026 at 00:00 UTC on Retail and Forever. Practice-season results stay out of standings. Your personal history and Duel XP carry over.
- Retail duel results include available damage and healing totals. The separate Combat Review feature remains postponed.
- The current leaderboard marks players after 15 days without a Ranked duel. After 30 days they leave the active list until their next Ranked duel. Choose All players to see everyone and their full season standings.
- Duel Widget options let you hide the invite label, combat totals or achievement alerts and choose how often to see personal records. Studio lets you adjust how long results and notifications stay on screen. Reduce Motion keeps XP gains visible without movement.
- One opponent can now supply all five Ranked placement credits. Quick rematches still give less credit. The Hall shows your progress without asking for three opponents.
- Win XP now uses WoW character levels. A gap of two or less keeps the usual reward. Beating someone ten levels below you gives 25 XP. Beating someone ten levels above you gives 150 XP. Character level has no effect on rating.
- Watch for XP on the Duel Widget and a celebration when Ranked unlocks. Ranked becomes selectable when the opponent check passes. A small label follows the standard duel invite when available.
- Showdown now confirms a round after both players click Ready. The challenger still starts the duel. The final score stays up longer.
- Faster checks for combat totals, clearer defeat colors, separate notification sounds and fewer popups for personal records. The profile tab now accounts for resized Retail character sheets.
- Ranked now reveals your first confirmed rank each season and celebrates promotions. The game stays visible and you can keep moving. Press Escape to skip. The finished rank stays on screen two seconds longer for screenshots. Replay an earned reveal in the Hall or try the Aspirant example in Studio under Notifications. Higher ranks are saved for real duels. Turn off Rank cinematic in Options for a short notice. Placement results stay private, including the qualifying duel's point change. Both clients require matching updated builds for Ranked. Retail and Forever gameplay checks are pending.
- Matching beta builds can quietly confirm ordinary Unranked knockouts while leveling, including before Duel Level 3. Practice stays separate from Ranked results and awards no placement credit. Normal XP continues without a compatible opponent. Retail multiplayer testing is pending, with Forever testing later. Both players need the updated build for competitive exchange.
- Duel detection, character-local duel history, duel statistics, personal records, rivalries and class matchups.
- Duel Widget, countdown and result presentation, readiness checks, boundary assistance, notifications and configurable sounds.
- Ranked challenge, placement, rating, history and season infrastructure; actual peer exchange and competitive eligibility remain subject to the existing safeguards and live tests.
- Duelist achievements, titles, collections, showcase, challenges and bookmarks.
- My Profile in the main window; separate opponent profiles using validated peer-reported data, cached status and rating when available.
- Character Sheet and Inspect companions, local/peer data separation, shared positioning, compact fallback, and optional integration detection for EllesmereUI, Chonky and Narcissus.
- Tournament organization, brackets, participants, tournament HUD and spectator presentation; real tournament and multiplayer verification remains open.
- Retail War Games hosting, challenges and spectator tools; Forever excludes unsupported War Games.
- Combat Review recording, comparison and sharing remain postponed. Existing review data is preserved.
- Central Options, Studio previews, keybindings, radial action wheel, optional controller support, Handbook and diagnostics.

### Improved
- Public builds keep live spectating but hide test-only spectator, ceremony, inspection and meter commands. Share Addon now describes the features in 1.0.0.
- Personal history now holds 32,768 duels. Each Ranked player group can keep 131,072 shared results. Matching builds can resume interrupted updates during the same play session, and large standings updates run in the background outside combat. Existing wins, losses and disputed results are kept.
- New beta Ranked duels use Glicko-1. Results have more influence while your skill is uncertain, including after a long break. Master and Grandmaster require stronger evidence. Your existing results keep their scores. Both players need the updated addon. Practice still awards no placement credit and new characters start at 1,000. Back up saves before downgrading. Retail multiplayer testing is pending.
- Ranked invitations now show when to accept. Matching builds retry missed replies before the countdown. Both players need the updated addon for Ranked and confirmed practice.
- The Handbook explains XP, the Duel Level 3 requirement, placements and returning ratings. Result messages now use the selected language while waiting for damage numbers or rating confirmation.
- Checking Ranked availability and saving duels takes less time with long histories. Toy18 and ToyStitches now share one countdown choice. Both saved choices still play.
- Retail beta Victory and Defeat now show Damage dealt across all targets, including enemy pets, alongside Damage taken and Healing done. Each number can appear on its own. A measured zero shows as 0 and a missing reading shows as “Not available”. These are estimates for the combat session. Live testing is pending.
- Rivalries starts collapsed. Click a rival to see Head-to-Head directly below their row, click again to close, or choose another rival. Direct links still open the selected matchup.
- New duel XP awards on Retail and Forever are normally 125 for a knockout win, 50 for a knockout loss, 25 when the opponent flees, and 0 for fleeing. Unresolved duels give no XP. Existing XP stays earned. Both players need matching competitive builds for Ranked. Back up character saves before downgrading. In-game verification pending.
- Approved Hall rank-specific artwork, shared chrome, Options/Studio, personal overview and statistics presentation; opponent profile and companion styling.
- Character-local preferences where appropriate; account-wide language and release reminder settings.
- Localized interface and Handbook, including Lithuanian. Translation coverage and layout still require release verification.
- Shared interface resources, event-driven refresh, combat/restriction safeguards, bounded peer data and support report evidence.
- Unified optional integration load statuses; companion preference under Interface / Window Behavior.
- Version metadata fixed at 1.0.0 beta, separate explicit build channel and advertised fingerprints; group detection remains on the existing P1 transport.
- Peer-reported beta, dev and unknown versions cannot trigger public update hints; candidate notes do not trigger published-release reminders.

- Redesigned Patch Notes launch preview with the shared Options version rail, illustrated feature grid, optional change rows, and Handbook/Options shortcuts. Version-owned artwork catalogue and archive rule; all seven approved launch artwork assets installed, live testing pending.

### Fixed
- Fixed profile requests when quickly switching players or right-clicking a party member without targeting them. Inspect now opens the cached profile shown on the card. Fixed an issue that kept old duel history in memory.
- On Retail and Forever, click the small gold DR button above your character stats to see your Duelist Profile, XP progress, record and achievements. Click it again or choose a normal tab to return. The button looks for space around other addons. Inspecting another player still opens the side panel.
- Tournament chat now handles large rooms, duplicate messages and short combat interruptions more reliably. Reopening chat checks whether the organizer has reopened it for everyone. Muting ordinary messages keeps organizer alerts visible. The final chat view becomes read-only and closes after two minutes. Use matching updated builds. Retail and Forever multiplayer checks are pending.
- Fixed missing leaderboard results when both players shared duels at once. Interrupted transfers can resume after combat or a loading screen within the original time limit. The leaderboard explains empty standings, shows placement progress and follows the current season on refresh. Use matching updated builds for Ranked.
- Tournament players can agree to up to two replays per series. The organizer can close a stuck match without awarding a win or loss. An empty final ends without a champion. Added recovery for missing organizers and final confirmations, shorter bracket transfers and retries for lost messages. Use matching updated versions throughout the group.
- A tournament disconnect or withdrawal can no longer override a result already received by the organizer. The addon retries a missing report up to twice per recovery window. Ordinary disconnects still have five minutes to reconnect. Expired readiness now directs the duelist to the organizer. Use the updated build on the organizer and both players. Retail and Forever multiplayer tests are pending.
- Tournaments on both clients now separate lobby chat from completion notices so players can leave a finished event and receive their results. Fixed missed results during refreshes, interrupted reconnect timers, and one disconnect blocking other players' updates. Replay prompts now appear only for duelists who still need to agree. Use updated builds throughout the group. Multiplayer checks are pending.
- Retail War Games now rechecks your team when you click, waits for WoW to confirm your location and avoids showing missing Battle.net information as a confirmed game status. Live invitations and spectator entry still need confirmation.
- Full Scan now accepts valid XP from losses and opponent retreats, including older rewards.
- A short connection problem or a loading screen after a duel can now recover without counting a second result. Practice requires an extra confirmation from the opponent. Missing results never award placement credit by themselves.
- Fixed two tournament textures that some readers could not open. Old record popups no longer fill an ever-growing list during play.
- View Profile in Rivalries now uses the same Inspect options as the Duel Widget, including opponents without a seasonal rating. Streaks use the singular for one win or loss. Retail and Forever play tests pending.
- Profile discovery hints now recognize the dedicated My Profile navigation button; Statistics returns to the top when re-entered normally, while explicit rival shortcuts still jump to the selected rival. Automated and live validation remain pending.
- Refined Patch Notes launch presentation: gold rims, title wrapping, feathered artwork edges, shared feature and shortcut icons, and decorative dividers. Custom launch images now included in the repository; final visual approval pending.
- Companion no longer relocates when the main addon window opens; neutral/default crest and numbered empty showcase slots.
- Scoped input, geometry, storage, lifecycle and resource fixes documented in subsystem records; do not imply all historical bugs are resolved.

### Pending before release
- Patch Notes and Retail War Games visual redesign.
- Full regression repair, both-client verification, real peer tests, rights checks and approved release packaging.
- Retire temporary profile rehearsal before publishing; finalize accurate launch notes and localize them.
- No released versions yet.
