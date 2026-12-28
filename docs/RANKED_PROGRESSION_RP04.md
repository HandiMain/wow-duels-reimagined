# RP04 practice and the first Ranked duels

20 December 2026 · Offline design review on develop, base 24caa591. The [roadmap](RANKED_PROGRESSION_ROADMAP.md) holds the approved rules. These experiments do not change the addon.

## Approved one-duel limit · 20 December 2026

Handi approved a combined limit of **one full Ranked duel** for all practice in the starting estimate. Twenty recent results could otherwise carry the weight of five. The higher limit helped players who practiced seriously, but it gave friends who handed out wins and players who threw duels too much influence.

Keep the newest two confirmed Unranked knockouts per opponent, up to twenty total. Try 6.25% per result against one distinct opponent, 12.5% with two and the approved 25% with three or more. If fresh weights sum above one, scale them down proportionally. Then apply the approved age discounts so a full set of old results still fades. For example, each of twenty recent duels would count at 5%, falling to 1.25% each on day 100. The limit applies to evidence weight. The actual change depends on opponent strength and uncertainty.

No evidence means a neutral start. Practice never grants placement credit or changes the Level 3 requirement. Freeze eligibility at the first confirmed Ranked result, including a loss. XP, rank reveal and Handbook work stay separate. The exact reduced rates for one and two opponents remain candidates for RP05. The approved limit is the CSV's `cap1` policy.

## How to reproduce

Run `python tools/community/warmup_calibration.py --runs 6000 --seed 5276` from the repository root with Python 3.12. Run `python -m unittest discover -s tools/community -p "test_*calibration.py"` for the mathematical checks. The simulation writes CSV to standard output. Keep generated reports outside the addon.

Each of 15 scenarios uses 6,000 independent synthetic players. Within a trial every policy sees identical opponents and results. The neutral path ignores practice. The CSV calls the uncapped comparison `proposed`, with `cap1` and `cap2` limiting total fresh weight. For small groups, `less` and `more` replace the one/two-rival rates with 3.125%/6.25% and 12.5%/18.75% respectively. All other selection and aging rules stay fixed.

The experiment reuses [RP01's rating step and repeat weights](../tools/community/ranked_calibration.py). True skill is normally distributed around 1,000 with standard deviation 250. Casual skill adds an individual offset with standard deviation 200. Win probability follows the existing logistic skill curve. By default 60% of rivals have a pre-duel estimate with independent error of standard deviation 60 and uncertainty 60. Others start at 1,000 with uncertainty 250. These are assumed snapshots. The addon still needs a safe way to agree on evidence. Never trust a self-reported rating.

Each player has twenty practice attempts, normally two each against ten opponents. Replay selected results oldest first at the cutoff, applying age once. Then simulate forty Ranked duels five minutes apart with fresh opponents except in the rematch case. This measures one player's estimate with fixed opponent snapshots. It does not model a whole changing ladder, actual population frequencies, matchmaking, packet delivery or live results. Five duels is a comparison point. Rank reveal still has separate requirements.

## After five Ranked duels

Mean distance from the simulated player's true skill, in internal units. Lower is better. These numbers have no direct conversion to displayed points.

| Practice scenario | Neutral | Original weights | One-duel limit |
|---|---:|---:|---:|
| One friend | 129.8 | 128.4 | 128.4 |
| One friend trading wins | 131.9 | 132.0 | 132.0 |
| One friend giving free wins | 133.0 | 133.1 | 133.1 |
| Two regular rivals | 132.3 | 126.6 | 126.6 |
| Two rivals giving free wins | 132.5 | 135.6 | 135.6 |
| Five rivals, each with a 50% chance of confirming | 129.0 | 120.3 | 122.3 |
| All practice rivals unknown | 131.7 | 111.7 | 122.8 |
| Mix of new and experienced rivals | 131.2 | 109.3 | 120.9 |
| Veterans averaging 300 above the starting estimate | 129.9 | 113.2 | 120.1 |
| Unrelated skill before a patch, 100 days ago | 132.2 | 136.7 | 132.6 |
| Unrelated skill 121 days ago | 131.3 | 131.3 | 131.3 |
| Half the attempts randomly forced to losses | 129.6 | 146.4 | 127.5 |
| All deliberate losses | 128.4 | 216.1 | 137.6 |
| All free wins | 132.8 | 213.6 | 141.1 |
| All deliberate losses, then Ranked with one rival | 146.8 | 236.7 | 155.5 |

With mixed opponents, the original weights reduced error by 16.7% relative to neutral. The one-duel limit reduced it by 7.9% and the two-duel limit by 12.7%. After deliberate losses, the extra error fell from 87.8 to 9.3 with a one-duel limit, or to 27.1 with a two-duel limit. That is why the lower limit is worth considering.

The middle one/two-rival rates balance a modest benefit against boosting. Raising the two-rival rate to 18.75% improved the honest result by another 2.2 units but nearly doubled the error penalty for free wins from 3.1 to 6.2. Lowering it to 6.25% cut that penalty to 1.0 and reduced the honest benefit from 5.7 to 3.1. A small average penalty can hide individual shifts. Two friends giving free wins still moved estimates by 29.1 units on average at the middle rate.

The CSV includes average absolute movement from neutral and approximate paired 95% intervals for mean error differences (half-width equals 1.96 standard errors). With the one-duel limit the mixed improvement was 10.38 ± 0.59 and the deliberate-loss penalty was 9.26 ± 1.38. These intervals only quantify sampling noise within each scenario.

## Recovery

After twenty deliberate practice losses, the table shows how much extra error remains compared with a neutral start. Values are mean absolute error differences in internal skill units. Lower is better.

| Ranked duels | 0 | 1 | 5 | 10 | 20 | 40 |
|---|---:|---:|---:|---:|---:|---:|
| Original weights | 144.2 | 131.2 | 87.8 | 57.8 | 33.6 | 17.9 |
| One-duel limit | 24.7 | 17.9 | 9.3 | 6.0 | 3.7 | 2.1 |
| One-duel limit, rematches only | 25.6 | 18.9 | 8.7 | 8.1 | 8.1 | 8.1 |

With one Ranked rival in a single day the current repeat rule gives 4.5 total credits over the first seven meetings. Further repeats in this session add no evidence. More duels against that friend cannot finish recovery or satisfy rank reveal. Keep the launch population discussion open.

## Evidence boundaries

The [offline checks](../tools/community/test_warmup_calibration.py) cover selection, duplicates, conflicting copies, late results, age boundaries, uncertainty and repeat limits. The experiment assumes resolved records and an agreed order by time and numeric ID. It uses completed 24-hour days. A late pre-cutoff result can correct replay when the evidence converges. Later casual results cannot enter. Check these assumptions against the real session IDs and protocol before implementation.

## Local audit follow-up

The same competitive build is required on both PCs. The original offer and reply can retry once before the ordinary countdown. An identical repeated reply can recover a lost confirmation. The accepted mode stays frozen.

Practice now requires the matching pair, both existing echo checks and a session-specific receipt from the opponent after its own echo check. The receipt repeats the exact statement with a K marker. It is never a match statement. During the last two seconds an incomplete or disputed exchange sends a bounded negative receipt with the N marker. An exact refusal retires that practice pair on both reachable clients. Contradictions still have the original 12 seconds to arrive. Same-character world changes preserve completed exchanges without extending deadlines. No protocol can guarantee identical saves if a client disconnects permanently during its last message. Practice stays local and has no rating effect. RP05 must compare exact matching evidence and use neutral influence for missing or conflicting practice, including across the first confirmed Ranked cutoff.

A missing Ranked reply can trigger one delayed pull through the existing sync owner. A later fresh compatible contact can retry once within the existing ten-minute peer window. The label is corrected only for the matching cycle, players, local statement and undisputed replay. New sessions, changed characters and revoked consent do not inherit an active recovery. No repeat XP or rating calculation is performed by the banner. Live confirmation remains open.
