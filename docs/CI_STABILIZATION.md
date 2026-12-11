# CI stabilization — December 11, 2026

Approved Showdown baseline: c954066ad684e8d6741b9b7d1d162ec2b986ed33. Owner accepted visual quality and animation in solo testing. Dedicated countdown runtime PASS in [CI run 48739121434](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48739121434). Full preflight FAIL, 48/54 checks passed; 435 Python tests, 88 failures and 5 errors. Previous [run 48738081141](https://github.com/HandiMain/wow-duels-reimagined/actions/runs/48738081141) at 425fbe9d0c53e456f386afc304f0469138b4d4b7 has identical failed check/test names and counts. This comparison does not establish that all earlier revisions were regression-free.

## First repair batch — awaiting exact-build CI

- Options.lua: peak live locals 154 exceeds budget 150. Group seven existing row references into existing card tables, following the table grouping pattern inspected in Polestar_Options/UI/Options.lua. Layout, row registration, callbacks and preference keys unchanged. Compiler budget is not relaxed; actual headroom requires CI.
- CompetitiveManifest.lua: refresh generated fingerprint to the exact expected digest reported by CI. No fingerprint input files changed in this batch. Both test clients need matching builds; this is not attestation.
- Move the Hall artwork README verbatim outside the installable source to docs/HALL_ARTWORK.md. Keep strict package rules and provenance.
- No Showdown renderer, motion, media or gameplay changes. No tests removed or suppressed.

## Remaining failure groups

- Re-run existing CI on exact repair commit and compare failed check/test names and reasons. Confirm compiler, manifest and packaging repairs.
- Runtime fixtures: menu button art contract, Duel HUD geometry, CompetitiveUI InfoArt mock, localization RecordsCommandGlyph mock. Reconcile with approved visuals and real shared renderer contracts, not invented stubs or lower coverage.
- Python UI checks: Hall/navigation, footer, search, responsive Options/Studio, asset and branding contracts. Some assert older layouts; inspect actual behavior and approved decisions and replace only obsolete assertions with current equivalent coverage. Do not assume every failure is stale.
- Asset ownership: determine dynamic references versus genuinely unreferenced assets, including Hall and InfoPanel. Preserve assets and provenance until ownership established. Verify functional integration names (Horizon) rather than globally ignoring branding tests.
- Full preflight, client diagnostics and Dec 15 peer gates remain open. No main merge, release or distribution. Next roadmap idea C02 — Duel Camera Director, discussion only; no camera implementation authorization.
