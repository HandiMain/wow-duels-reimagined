# Patch Notes — approved launch design (December 16)

The current launch preview is not a published release. The approved visual language uses the existing Options category rail and buttons, dark glass/gold cards, an illustrated hero, feature highlights, compact change rows when needed, and an optional getting-started strip. Main navigation, header and footer remain shared.

## Permanent artwork rule
Each release has its own custom theme-matched, label-free artwork, stored in Media/Artwork/PatchNotes/<version>/ and explicitly referenced by that release's catalogue record. Keep the original assets and authored notes for historical releases. Reuse shared rims, rail, typography, buttons and scrollbars. Never bake localized text, click targets or interactive controls into art. Small fixes may use one version-specific hero instead of unnecessary feature art. Future release preparation must validate assets, rights, texture dimensions, file sizes and the actual referenced paths. Keep the package size proportionate.

## Data contract
`UI/PatchNotesData.lua` remains the single in-game catalogue. CHANGELOG.md remains the authored development ledger. At launch replace the candidate with an explicitly approved published record (demo=false, stable key/id, version, ISO date, no candidate marker). Retain previous releases. Only latest published ID controls the account-wide reminder.

Each record may contain:
- version/key/id/title/navTitle/date/summary/overview and candidate or demo marker.
- hero.left and hero.right artwork descriptors `{path="Artwork\\PatchNotes\\1.0.0\\HeroLeft.png", uv={0,1,0,1}}`, relative to Media. Use update-specific art; optional UV crop. Artwork descriptors cannot contain external URLs.
- features: illustrated title, description, art descriptor, optional exact registered Search target. Two columns, one on narrow layouts.
- entries: compact category, title, description, symbol, optional Search target. No empty section.
- gettingStarted=true (appropriate for first release) and optional gettingStartedArt descriptor. Existing Handbook and Options targets only.
All text is live and localized via the existing Localization owner. Cards show click arrows only for registered targets. No fabricated features or dates.

## Verification
Test candidate vs released metadata, latest-published reminder, version selection and scroll for six/many releases, entry count 0, long localized titles, width and font scale, Back/Search, Handbook and Options routing, reload, combat restrictions and both client variants. Concept approval does not certify the actual in-game layout.

The approved December 16 concept contains original launch artwork. This commit initially references existing owned assets as placeholders because the available GitHub connector cannot directly move full-resolution local image bytes. The separately prepared artwork pack replaces those paths with concept-extracted version-owned images and an updated build identity; do not call the interim assets the final visual match.
