# Changelog — Duels Reimagined

Player-facing changes only. This is the permanent release ledger, not proof of live behavior. Before the first public release, 1.0.0 remains frozen and all entries stay under Unreleased. Once a release is approved, archive its reviewed entries under a stable version heading and date, retain earlier entries, and open a fresh Unreleased section. Never rewrite a published version's history or treat a developer commit as a release.

## [Unreleased] — 1.0.0 beta

**Status:** Implemented development features and approved design work; individual verification remains in docs/RELEASE_VERIFICATION.md and subsystem records. No release date or published package is asserted. This initial inventory is a launch-note draft consolidated from the present source and roadmap, not a complete reconstruction of every historical commit.

### Added
- Duel detection, character-local duel history, duel statistics, personal records, rivalries and class matchups.
- Duel Widget, countdown and result presentation, readiness checks, boundary assistance, notifications and configurable sounds.
- Ranked challenge, placement, rating, history and season infrastructure; actual peer exchange and competitive eligibility remain subject to the existing safeguards and live tests.
- Duelist achievements, titles, collections, showcase, challenges and bookmarks.
- My Profile in the main window; separate opponent profiles using validated peer-reported data, cached status and rating when available.
- Character Sheet and Inspect companions, local/peer data separation, shared positioning, compact fallback, and optional integration detection for EllesmereUI, Chonky and Narcissus.
- Tournament organization, brackets, participants, tournament HUD and spectator presentation; real tournament and multiplayer verification remains open.
- Retail War Games hosting, challenges and spectator tools; Forever excludes unsupported War Games.
- Combat Review recording and review tools, with spell information and comparison where supported; actual post-duel peer exchange requires live verification.
- Central Options, Studio previews, keybindings, radial action wheel, optional controller support, Handbook and diagnostics.

### Improved
- Rivalries starts collapsed. Click a rival to see Head-to-Head directly below their row, click again to close, or choose another rival. Direct links still open the selected matchup.
- New duel XP awards on Retail and Forever are 125 for a knockout win, 50 for a knockout loss, 25 when the opponent flees, and 0 for fleeing. Unresolved duels give no XP. Existing XP stays earned. Both players need matching competitive builds for Ranked. Back up character saves before downgrading. In-game verification pending.
- Approved Hall rank-specific artwork, shared chrome, Options/Studio, personal overview and statistics presentation; opponent profile and companion styling.
- Character-local preferences where appropriate; account-wide language and release reminder settings.
- Localized interface and Handbook, including Lithuanian. Translation coverage and layout still require release verification.
- Shared interface resources, event-driven refresh, combat/restriction safeguards, bounded peer data and support report evidence.
- Unified optional integration load statuses; companion preference under Interface / Window Behavior.
- Version metadata fixed at 1.0.0 beta, separate explicit build channel and advertised fingerprints; group detection remains on the existing P1 transport.
- Peer-reported beta, dev and unknown versions cannot trigger public update hints; candidate notes do not trigger published-release reminders.

- Redesigned Patch Notes launch preview with the shared Options version rail, illustrated feature grid, optional change rows, and Handbook/Options shortcuts. Version-owned artwork catalogue and archive rule; all seven approved launch artwork assets installed, live testing pending.

### Fixed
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
