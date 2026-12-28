# RP05 private beta · Glicko-1

Local develop working tree based on 24caa591. Handi requested RP05 before completing RP04 live checks. See [the release register](RELEASE_VERIFICATION.md) for the Retail order. Forever follows Retail. Version 1.0.0 and the rehearsal calendar remain unchanged.

## What changes in play

**Decision · 21 December 2026.** Handi approved keeping the neutral start. Defer practice influence and any new sharing of practice records. Keep the existing confirmation work and calibration for future review. Returning characters retain seasonal carry.

In a local simulation of 6,000 players who faced their practice partner first in Ranked, counting two practice results reduced average skill estimation error after five Ranked duels by 0.89%. This assumed both results were available. In a separate three-player simulation, two matching lists from one sender produced the same estimate as independently matching lists. Matching content alone cannot establish who supplied it. Revisit only with a way to verify independent confirmation and reproduce the starting estimate after later sync.

- Ranked uses the [RP01 numerical policy](RANKED_PROGRESSION_RP01.md). New players start at 1,000 with uncertainty 250. After a long break the next qualifying result can move the estimate more. Logging in alone changes nothing.
- Reveal still takes five full credits across at least three opponents, including losses. Keep the existing daily pair weights of 1, 1, 1, ½, ½, ¼, ¼ and then zero, with twelve full credits per pair per rolling week. No further per-rival limit. Review early population size separately before changing that decision.
- Master needs three distinct opponents who were already placed with uncertainty at most 120 before the duel, and personal uncertainty at most 190, or twelve full credits with personal uncertainty at most 155. Until then the public maximum is 2,599. Grandmaster needs Master eligibility, fifteen full credits, ten earned strictly after reveal and uncertainty at most 120. Until then the maximum is 2,999. Ceilings can change when playing. They never alter internal skill.
- A new character uses a neutral start. The [RP04](RANKED_PROGRESSION_RP04.md) records are per character. The Ranked ledger carries no practice receipts for third parties or later sync. Never promote private data, a claimed rating or a summary hash to shared proof. The paired-view calculation runs only in simulation. It uses neutral opponent snapshots, 6.25%, 12.5% or 25% per result for one, two or more opponents, the combined one-duel limit before age discounts, and no placement credit. A future shared proof design needs review before live use. Late local practice cannot change Ranked. XP is unchanged.

## Compatibility and recovery

Polestar Profiles and Init were consulted for character ownership and migrations. No upstream code was copied. The existing peer exchange now binds the scoped descriptor to revision 3 and g1-season-1. Matching g1r session tokens bind both Ranked statements to wire version 4. Practice stays version 3. Old Ranked statements remain version 2. Keep the existing exact ledger, history links, compact storage, chronology and population. No second stored score, new chat channel or automatic reset. The historical ledger transport label is separate from the scoped season rule.

Replay agreed results in ascending later-statement time and then ID. Both players use pre-duel states. Round skill and uncertainty half up to thousandths after each positive result. Use the existing rule for every old score. At the first new result convert prior Elo skill around 1,000 by 5/4 to preserve the old display scale before rounding and bounds. Carry credits, rivals and peaks within that season. Start uncertainty at 250 where Elo had no estimate. New Master evidence and post-reveal progress accumulate under Glicko. At each subsequent season boundary halve distance to 1,000, floor carried uncertainty at 150 and inflate once from the last positive result. Seasonal credits and rivals start fresh.

Do not mix builds. A return to Elo after a character's Glicko result fails closed. Unsupported statements fail validation. Before any downgrade exit WoW and preserve a separate copy of the account and character saves together. An older build cannot read version 4 results. Return to the matching build to reopen them. Never erase records to fix compatibility. No real saves were used in the fixtures.

## Checks

Run `./Verify.ps1 -LocalOnly` while laptop delivery is deferred. Run `./Verify.ps1` when ready to sync. Competitive stress includes GlickoTests.lua, synthetic packet exchange, mixed history and capacity timing. A capped rematch during upgrade now leaves both prior estimates untouched until a duel earns credit. Local recording includes PracticeEvidenceTests.lua, migration, reload and detached read checks. The exact-root read memo retains one projection and invalidates on changed evidence, backward time, future rows or a season change. No polling. Measure in-game frame time separately.

For live testing, use the [Retail checklist](RELEASE_VERIFICATION.md). Check old match deltas, both directions of the duel, placement reveal with enough opponents, capped repeats, and reconnects. Compare the same character on peers only after they have the same records. The addon has no central authority. RP06 presentation and RP07 release checks remain open.
