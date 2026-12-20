# Duels Reimagined project guide

## Where to resume · 20 December 2026

**Resume unfinished XP testing (RP03).** The feature is implemented on develop. Live verification is incomplete. Keep RP04 pending. Use the [ranked progression roadmap](RANKED_PROGRESSION_ROADMAP.md) for the current XP curve, visibility rules and test cases. The [RP01 and RP02 notes](RANKED_PROGRESSION_RP01.md) explain the earlier work.

On two PCs with matching builds, compare characters at different levels. Check the Hall, widget and My Profile, then swap targets and inspect each other. Confirm Ranked stays locked until both players qualify. Check that hiding widget levels leaves the requirement intact. After a qualifying duel against a non-user, reload and verify that XP stays with the correct character.

## Working documents

- [Post-release ideas](IDEAS.md) holds future suggestions, starting with community voting. Append new ideas in numerical order and keep their original IDs. Feasibility and design review come after release.
- [Ranked design](DUEL_LEVEL_AND_RANKED_DESIGN.md) and [calibration research](RANKED_CALIBRATION_RESEARCH.md) explain the decisions and alternatives. The roadmap records later revisions.
- [Local validation](LOCAL_VALIDATION.md), [multiplayer tests](MULTIPLAYER_VERIFICATION.md) and the [release register](RELEASE_VERIFICATION.md) cover separate checks. Record live evidence against the build and client tested.
- [Release management](RELEASE_MANAGEMENT.md), [patch notes](PATCH_NOTES_TEMPLATE.md) and [asset provenance](ASSET_PROVENANCE.md) cover packaging and publication.

## Branches

- `main`: Player-facing project page and approved, stable work only.
- `develop`: Approved development and testing.
- Both branches are **public**. Do not store secrets, private records, test-player personal data, or unlicensed assets in either branch.
- Do not merge to `main`, tag a version, or publish a release without explicit approval.
- Version 1.0.0 is frozen throughout beta. Every approved player-facing change on develop MUST update [CHANGELOG.md](../CHANGELOG.md) under Unreleased in the same commit, with scope/status and any client or compatibility effects. Read [Release management](RELEASE_MANAGEMENT.md) before any metadata, transport, competitive-rule or release change. On first release main carries 1.0.0 release and develop carries 1.0.0 dev; neither branch changes the other's release status.

## Approval states

1. **IDEA** — Being discussed. No commitment to build.
2. **CONCEPT APPROVED** — Appearance, visible behavior, and scope agreed.
3. **BUILD AUTHORIZED** — Implementation explicitly requested.
4. **IMPLEMENTED / UNTESTED** — Written, but not yet proven in the game.
5. **VERIFIED** — Relevant checks and required in-game tests have passed. Multiplayer claims require real multiplayer tests.

Visual approval is not permission to implement.

## Unified systems and cross-feature compatibility

Every approved feature must cooperate with the existing addon, not form a separate mini-addon. Keep one owner for each shared concern (settings, themes, animation, data, events, networking, and diagnostics) and reuse that owner's public interface from individual features.

Before modifying a feature, inspect its callers, shared UI, Options, event lifecycle, data storage, client-specific paths, and nearby behavior. Confirm that theme and font changes update all applicable existing and future controls. Preserve chat focus, Escape, combat safety, and clean open/close behavior. Avoid duplicates and redundant adapters. Test neighboring behavior after each focused change, and do not call integration verified without in-game evidence.

## Before implementation

For each approved feature, agree on its player purpose, visible interface, interactions, empty and error states, settings, game API limits, exclusions, dependencies, and tests. Prefer one focused behavior change at a time.

Build for clear, WoW-native controls, safe Blizzard chat/input behavior, a central Options area, predictable window focus and combat-safe interaction. Keep responsibilities separated; avoid duplicate engines or settings owners.

## Reference research

Inspect relevant **Polestar** source and behavior first whenever it is accessible. Then review **EllesmereUI**, **Horizon Suite**, and **BurstFX** when useful. References inform decisions; they do not determine our identity or roadmap.

Respect upstream license requirements and original attribution for any reused material. Check the actual source, permissions, and compatibility before adapting code or artwork. Never present uninspected behavior as verified.

## Verification and reporting

- Validate client differences between Forever and Retail before claiming support.
- Do not invent ranking, synchronization, matchmaking, tournament results, or verified match evidence.
- Clearly distinguish **LOCAL**, **MANUAL**, **SIMULATED**, **ESTIMATED**, and **NOT OBSERVED** data when applicable.
- Automated checks and mock tests do not prove WoW gameplay.
- Report what changed, why, test evidence, required in-game checks, and remaining uncertainty.
- Prefer focused changes with checks for nearby behavior and regressions.

## Decision history

These links open the records as they stood before the cleanup. Earlier queues and resume instructions are historical. The original guide retains the outstanding checks referenced by I01 in the release register. Keep the bronze main window. The Academy, cinematic camera and experimental world circle remain retired.

- **Earlier decisions** — [Original guide and per-change checks](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/PROJECT_GUIDE.md) · [34 candidate decisions](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/DEVELOPMENT_ROADMAP.md) · [Engineering audit](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/ENGINEERING_ROADMAP.md)
- **Past design queues** — [Social Diary](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/SOCIAL_DIARY_ROADMAP.md) · [BurstFX and Horizon](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/BURSTFX_HORIZON_ROADMAP.md) · [Seven recommendations](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/FINAL_INSPIRATION_ROADMAP.md) · [Visual review](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/FINAL_VISUAL_INSPIRATION_ROADMAP.md) · [Cinematic candidates](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/CINEMATIC_ROADMAP.md)
- **Retired work** — [Cancelled book window](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/BOOK_REDESIGN.md) · [Academy retirement](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/DUELIST_ACADEMY.md) · [Shelved boundary experiments](https://github.com/HandiMain/wow-duels-reimagined/blob/602036273c5221727ce448b7ba4f4e1cae159de6/docs/WORLD_BOUNDARY_PROBE.md)
