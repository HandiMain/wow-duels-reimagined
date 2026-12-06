# Localization — full player-facing coverage requirement

Owner requirement: **translate everything visible to players**, including the complete landing page, the illustrated tutorial book, and every main-window screen. A partial locale is not a completed locale.

## Current implementation boundary (B24)

English is the source fallback. No translated locale is shipped. Core/Localization.lua loads before the UI and accepts the current client locale only. Register locale files immediately after it in the TOC, before consumers. Use Text for display strings and Format for authored whole-sentence templates. Do not localize routing IDs, record identifiers, settings keys, peer wire tokens, slash commands, player names or machine-readable diagnostic status. Use Blizzard's native translated event formats separately.

## Required coverage register

| Surface | Current wiring / remaining work |
| --- | --- |
| Landing / welcome and Hall | Shared heading wired; full hero, panels, dynamic descriptions, buttons and all onboarding copy pending |
| Handbook | Chapter names, page titles, prose, all steps, tips, navigation controls and chapter counter wired; visual fit and any baked text pending |
| Main navigation / search | Rail, page tabs, headings and searchable labels wired; remaining help text and Unicode search QA pending |
| Main window, header and footer | Shared page title/empty state wired; remaining controls, tooltips, dialogs and search hints pending |
| Profiles, statistics, leaderboard and ranks | All labels, rank names, empty states, numbers and dynamic text pending |
| Match History and Combat Review | All labels, analysis, notes controls, history filters, tooltips and results pending |
| Achievements, titles, collections, challenges | Names, descriptions, rewards, status and progression text pending |
| Tournaments, Hall of Champions, Showdown and War Games | All available player and host pages, bracket labels, invitations, confirmations, errors and HUDs pending |
| Community, credits, patch notes and Addon Status | All interface text and release prose pending; names/attributions remain literal |
| Options and Studio | All categories, controls, descriptions, choice labels, previews, confirmations and errors pending |
| Duel Widget, countdowns, victory/defeat, boundary, preparation | All visible labels, outcome copy, instructions and tooltips pending |
| Notifications, launcher, minimap, game menu and Blizzard settings | All labels, messages and tooltips pending |
| Diagnostics, recovery and support | Player instructions, report presentation and actions pending; stable machine fields stay unchanged |
| Chat and slash help | Command catalogue help wired; other feedback/error messages pending |
| Accessibility, artwork and optional packs | Review every visible text surface, including image-embedded lettering; localized alternate assets where required. Preserve actual sound/music names where proper titles. |

This register is a minimum, not a closed list. Inventory new features and every branch (disabled, empty, error, success) as they are added. No declaration of full coverage based solely on a source-string scan.

## Release gate per language

1. Review the source inventory, identify all player-visible literals and dynamic templates, wire remaining render boundaries, and add reviewed translations. Translate complete sentences, not concatenated fragments. Review plural, gender, date and number rules. Do not use blanket translation hooks on arbitrary game or player strings.
2. Check missing keys and format tokens, preserve links and slash syntax, review fallback and unsupported locales. Keep English aliases in search; validate non-Latin input/case behavior.
3. Walk every applicable page, including landing and every Handbook spread. Verify smallest supported window and UI scale, long strings, glyph support, clipping, search, buttons, dialogs, combat hiding, both game clients and all available states.
4. Verify actual localized native duel countdown, knockout and retreat messages, accented/multibyte names, Forever surnames and Retail realms on each supported client. Unknown formats must remain unconfirmed; never fabricate outcomes.
5. Record locale, build, client, coverage, translation review and actual live evidence. Until complete, label the locale partial/unverified. No full-locale claim from mock tests or English fallback.

The English text is not being rewritten or translated as part of B24. Future locale catalogs must be reviewed independently.

- H02: Quick Actions headings, labels, tooltips, messages, dynamic recommendation and recent-route text require complete locale review. Stable shortcut IDs remain untranslated. No new locale shipped.
