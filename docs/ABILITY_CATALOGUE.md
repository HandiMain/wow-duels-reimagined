# Ability catalogue — reference audit and coverage

Checkpoint A: Forever training coverage. Build reference: Forever 1.60.1.71139 (ClassCodex source header). Polestar 0.4.5 QoL/ClassSpells.lua supplies independently generated class training facts; Jdru ClassCodex 1.3.1 Data/Abilities.lua supplies family and broad role candidates. Inspected Data/Overrides.lua: exclude pet training, poison manufacture, passives, obsolete passive talent entries and ambiguous Polymorph variants. Reviewed core-role names; selected active combat families, not a bulk copy of the complete database. Imported 857 distinct candidate IDs across nine classes; existing entries take precedence, so this is not 857 net new rows. Broad categories are descriptive, not evidence of hits or manual inputs. Source class membership is cross-checked against Polestar training data; rank levels are not represented as rank numbers. No runtime external requests. No copied source descriptions or addon UI. Use existing AbilityKnowledge, not a second registry. Retain all raw events. No assumptions about Retail or universal coverage. The complete catalogue, exact effect associations, further talent/racial/trinket coverage and live verification are pending.

Sources: Polestar 0.4.5, QoL/ClassSpells.lua (GPL-3.0 source; training facts derived from Forever client and TDB per source header; no imported Polestar implementation); Jdru ClassCodex 1.3.1, Data/Abilities.lua and Data/Overrides.lua. Game data remain Blizzard's; ClassCodex license explicitly excludes Blizzard game data, names and artwork from its MIT grant. We use selected factual IDs and broad classifications and retain this reference notice; not a claim of blanket redistribution rights. Owner reports permission from reference authors to learn/adapt, not a verbatim copy. No external runtime dependency.

ClassCodex license notice for the reference:

MIT License

Copyright (c) 2026 jdrudev

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

The MIT license covers ClassCodex's own code and documentation. World of
Warcraft, its game data (spell, talent and class data in Data/), names, icons
and artwork belong to Blizzard Entertainment and are used under Blizzard's
AddOn policy, not under this license.

Next checkpoints: Retail classification audit, known secondary effect projection, channel and missing event evidence, combat metrics persistence, and sound fade-out (LIVE-14). Keep prior LIVE issue queue in MULTIPLAYER_VERIFICATION.md. No live PASS yet.

## Checkpoint B — Retail active ability coverage

Reopened the supplied Polestar QoL/ClassSpells.lua and QoL/Spells.lua, ClassCodex Data/Abilities.lua (Forever build 71139), EllesmereUI KickData.lua (12.1.5 build 70448), BuffPresets.lua (cast/aura IDs must not be conflated), PvPSpellbook Data.lua (TOC 120001; 431 parseable ID/name/class/category entries), LibPlayerSpells data/Warrior.lua (older 90001 data, separates AURA and COOLDOWN), and Postmortem Casts.lua (observed events not button presses). Selected 391 distinct Retail candidate IDs across 13 classes with broad roles, including common core rotation abilities; existing reviewed records win. This is a curated starting set, not a fully build-verified 12.1.7 spellbook or an automated full export. Older references do not establish current learnability or PvP availability; further validation by client is required. No copied tooltip text or cooldown values; no full unlicensed database redistribution. Source metadata in runtime uses neutral catalogue labels with this documentation retaining provenance. Fixed previous catalogue CI regression (run 49841955485: 59/60, branding guard found new runtime reference name); guard unchanged. Also restored several missing rank-one and top-rank IDs directly confirmed in Forever ClassCodex and corrected selected roles (Hunter Aspect of the Monkey utility, Paladin Seal of Justice utility). Future audit still required for broad role coverage and actual spellbook availability.

## Checkpoint C — separate effects from normal ability use

Reopened Postmortem Casts.lua for player-event versus input distinction and prior reference data (including LibPlayerSpells separate AURA/COOLDOWN definitions). LIVE-08 observed 50622 and 227847 events with distinct references. Add a shared exact-ID/recorded-category exclusion predicate in AbilityKnowledge, used by analysis, normal timeline, details and Dual Review observed-success counts. Unknown abilities remain visible, known secondary candidates/automatic/noncombat observations remain in Raw view and original records; no by-name or time-based merging, no parent effect attribution. Burst sequence and comparison inherit shared analysis. Dual peer event timeline retains original observations with effect labels. Channel correlation and transport remain unchanged. Fixtures cover distinct primary cast references, repeated secondary IDs, raw preservation, search, unknowns, automatic attacks and client scoping. Live retest of existing Warrior #4 and new recording pending. Catalogue coverage and spell metadata are not evidence of hits or button presses. Missing spells, damage persistence, health/resource APIs and sound lifecycle remain separate open issues.

## Checkpoint D — client-scoped racial coverage and recorder category audit

Reopened Polestar 0.4.5 QoL/ClassSpells.lua, QoL/Spells.lua and Core/Engine.lua 22574–22580: class training facts are not a racial or talent catalogue; cast observation uses readable player events. Then checked EllesmereUI 9.9.6 EllesmereUICooldownManager.lua 259–321, LibSpellDB 1.0.105 Data/Racials.lua (Classic/TBC), LibPlayerSpells 1.2.0 data/Racials.lua (100000 racial registration; separates providers and aura IDs), and SpellSchoolTooltip ExplorerData.lua. The explicit Forever replacements 1259718, 20580 and 20554 are distinct from Retail 59752, 58984 and 26297. Added selected broad roles for 34 Retail and 10 Forever racial candidate IDs (not necessarily net additions). Class/race availability and effect semantics remain live-unverified. Do not copy entire libraries, data descriptions, timing values, eligibility logic or aura-to-provider mappings. Retain the source record here; factual spell IDs and independently assigned broad categories only. No added dependency or runtime scan.

Recorder audit: the provisional secondary/noncombat categories from the Retail Warrior probe were applied regardless of client, both at capture and read validation. Scoped these exact IDs to Retail in f0219fe; retain other-client events as unclassified instead of silently excluding them. Old records are projected from their original client and not rewritten. Tests exercise both capture and detached read validation. Remaining coverage: less common racials, trinkets, talent/override variants and future IDs; names and icons continue to resolve by exact observed ID through native APIs, while role unknowns remain visible. No complete build-specific spell catalogue claim. Postmortem Shared.lua 96–104 and Casts.lua 110–140 use unit-filtered event registration and a different event ownership assumption for restricted unit arguments; our conservative unit and spell access guards remain unchanged without verified client delivery evidence. Raw rows can be preserved, but client-withheld spell IDs, unreported casts and capacity omissions cannot be reconstructed offline.

## In-game catalogue reference keys

- Catalogue 2026-12-15 / 01 — EllesmereUI 9.9.6 BuffPresets
- Catalogue 2026-12-15 / 02 — EllesmereUI 9.9.6 BuffPresets / player aura preview; Useful Plates cross-reference
- Catalogue 2026-12-15 / 03 — EllesmereUI 9.9.6 CDM HookDecorate
- Catalogue 2026-12-15 / 04 — EllesmereUI 9.9.6 KickData.lua (12.1.5)
- Catalogue 2026-12-15 / 05 — EllesmereUI 9.9.6 MacroFactory
- Catalogue 2026-12-15 / 06 — EllesmereUI 9.9.6 MovementAlert
- Catalogue 2026-12-15 / 07 — Polestar 0.4.5 ClassSpells.lua; Forever rank research
- Catalogue 2026-11-29 / 08 — TrufiGCD Modules/Settings/InnerBlocklist.lua; local Warrior probe
