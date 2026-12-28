# Ranked calibration and character progression — complete research record

**Date:** 2026-12-19 · **State:** RESEARCH COMPLETE / DESIGN PROPOSED / FUTURE BUILD AUTHORIZED BY OWNER, NOT STARTED  
**Companion documents:** [Design and decisions](DUEL_LEVEL_AND_RANKED_DESIGN.md) · [Implementation roadmap and resume checklist](RANKED_PROGRESSION_ROADMAP.md) · [Historical competitive engineering record](COMPETITIVE.md).

This is a research handover, not proof of implemented Glicko, XP, or new ranked eligibility. It records the investigation performed during two-account testing and the subsequent design discussion. All figures below are internal rating units unless explicitly identified as visible rating. All simulations are synthetic, not actual player population or client observations. No runtime, SavedVariables, season, manifest or protocol was changed as part of this research.

## 1. Problem and owner intent

During Retail dual-account testing, the original Ranked result recorded a main-character victory at 1,100 (+100) and other-character defeat at 909 (-91) from an initial displayed 1,000. Both had 1/5 placements and 1/3 rivals and retained Unranked emblem. These are owner-provided screenshots/results of the earlier Elo implementation, not Glicko evidence. The asymmetric visible movement is a consequence of its nonlinear display conversion, not necessarily a settlement defect.

Earlier test issues: pet-related attribution initially made damage unobserved, now owner reported meter functioning; ranked Showdown asymmetry/timing and rating-pending display were repaired in the testing sequence; owner later reported functioning but previous-result pending took ~10–15s before further fixes. Do not reopen unrelated meter/audio/camera code for this project. Reconfirm current stable behavior before modifying competitive contracts.

Owner identified the deeper design issue: placement should assess skill, not merely start a slow grind; hidden rating is secret in player-facing UI during placements, existing temporary Unranked emblem stays. Owner then suggested playing ordinary Unranked duels for XP to unlock Ranked at approximately Duel Level 3, with past play informing the initial rating. Explicitly revised account-wide XP to **per-character** XP/unlock/history, so a newly created character cannot inherit another's unlock without experience. The owner expressly deprioritized tamper-proofing: the addon is local/peer-based, intentional cheating ruins the player's own experience. Prevent accidental double-counting, invalid evidence and corruption, retain normal repeat-opponent rules; do not build invasive anti-cheat/account identity systems. Owner gives implementation decision-making control for a future build and joint testing, after usage resets/new chat. No code change this session.

## 2. Source verification and reference-first audit

Exact develop source checkpoint inspected: [b8d0c0a871a4bd52e128f25f8b68c9a8c42c4890](https://github.com/HandiMain/wow-duels-reimagined/commit/b8d0c0a871a4bd52e128f25f8b68c9a8c42c4890), “Confirm matched ranked results after reciprocal acknowledgment”. Read GitHub branch head and file blobs at that revision. Previous rating investigation verified local audit copies by Git blob SHA. Later progression audit fetched current files at this fixed revision (not guessed old snippets). Source wins over historical headers in old docs or comments (e.g. original simulation-only comments remain in modules now called by the live adapter).

Polestar FIRST: inspected actual supplied Polestar-0.4.5.zip (not a hypothetical reference).
- Polestar/QoL/Social.lua: DUEL_REQUESTED, readable challenger, native dialog cancellation guard, optional event registration; no skill rating or progression engine. Adopt client-safe native input/event guarding, not automated play.
- Polestar_GroupFinder/Comm.lua: bounded scoped communications, peer-context matching, retries; already consistent with our communication ownership. No skill rating or XP evidence to reuse.
- Polestar/QoL/XP.lua: native XP observation with a shared QOL_XP_UPDATED event, per-character XP splits in CharState(), bounded rings, no unsafe combat chat parsing; adopt event-driven projection, per-character state, read-only view, avoid permanent polling. Its native XP sources cannot be used to calculate custom dueling XP.
- Polestar/QoL/QuestXP.lua: existing bar overlay, per-character exclusion state, dirty/event-driven refresh, empty/hidden states; UX lesson only, not a requirement to use Blizzard's XP bar. Do not modify the native experience bar.
- Polestar/Dungeons/XP.lua: calculates progress from concrete quest eligibility and data, excludes unobserved states, read-only summary. Adopt evidence-first separation.
- Polestar/Polestar.toc: separate PolestarCharDB via SavedVariablesPerCharacter from account stores. Our addon already has this separation.
- Polestar_Arcade/src/level.lua refers to game level/map loading, not XP; irrelevant, do not adapt.
No Polestar or other addon code/assets copied. No complementary reference was needed for rating mathematics; before future substantial UI concepts inspect relevant EllesmereUI, Horizon Suite and BurstFX features where accessible, not unrelated source. Record attribution/licensing if actual reuse ever occurs.

### Our relevant files (all paths under addon/DuelsReimagined unless stated)

| Source | Current behavior and design consequence |
|---|---|
| Core/RatingEngine.lua | One deterministic Elo replay; integer logistic probability table; both rating updates from prior values; chronological sorting by time then ID; season carry/reset; derived ranks, peaks, changes. Replace/version one mathematical owner, not two independent live engines. |
| Core/SeasonRules.lua | BALANCED_ID = elo-season-2; START=1000; 20 quarter-credits, MIN_RIVALS=3, 84-day seasons; visible mapping and rank divisions. Recalibrate mapping with new engine. |
| Core/CompetitiveRules.lua | Weighted pair limits based on 24h and rolling week; full credits 4,4,4,2,2,1,1 then 0; 48 quarters weekly (12 full-equivalent pair results). Preserve normal rated protections, count fractional credits accurately. |
| Core/MatchLedger.lua | Exact matched peer evidence and disputes; capacity 8,192. Don't silently count missing or disputed results. |
| Core/ResultConfirmation.lua | Builds/validates exact PEER statements, correlates both perspectives, native outcome and session identity. |
| Core/CompetitiveLifecycle.lua | LocalRankReady (~273), GetRankOffer, RankedAvailability, EvaluateRankOffer, StartChallenge, TryAgreement, Freeze (~380), FinalizeObservation (~480), Settle and acknowledgments. Current mode preference advisory, not peer's permission. StartChallenge/Freeze cannot be assumed gated just because widget is; enforce unlock at all paths. Practice candidate currently drops ranked session at Freeze. |
| Core/PeerAgreement.lua / OpponentDiscovery.lua / Communication.lua | Existing bounded discovery/negotiation/transport; exact sender and GUID claims, matching build/fingerprint/population; client restrictions and availability; addon messages are not proof of delivery. |
| Core/SyncProtocol.lua / LeaderboardSync.lua | Exchanges exact statements, not trusted rating snapshots; bounded packet/page sync, same evidence deterministic replay. Local ledger completeness may be unknown. |
| Core/CompetitiveStorage.lua | Single owner of competitive account + character roots; validates exact schema; RecordLocalObservation (~630) opens character history, accepts canonical new row, saves paged source, updates existing account challenge progress inside transaction, then writes. Local practice and rated observation each recorded once, no new detector needed. Current derived competitive rating isn't persisted as a separate mutable rating field. Existing account challenge semantics distinct. |
| Core/PersonalHistory.lua | Capacity 8,192; paged format v3, append order. Observe validates native result/finish, matched outcome, run+cycle, GUID if available, timestamp and linked session. Local rows distinguish practice/unranked/pending; normalize unclassified request to standard when knockout outcome actually observed. Tournament/death excluded upstream. Retreats tracked separately (fled/they_fled); unknown != loss. Practice explicitly cannot include current ranked agreement. No confirmed shared practice evidence yet. |
| Core/Settings.lua / DuelsReimagined.toc | Account globals DuelsReimaginedDB, DuelsReimaginedCompetitiveDB; per-character DuelsReimaginedCharacterDB, DuelsReimaginedCharacterPreferences, DuelsReimaginedCharacterRecovery. Prefer competitive character root and existing validation/recovery; no needless new account progression root. |
| Core/Challenges.lua | Account-wide daily/weekly rewards, separate from proposed character Duel Level. Existing valid normal knockout/GUID rules and per-pair caps. Leave unchanged. |
| Core/CareerMilestones.lua / Achievements.lua | Existing read-only milestone/award projections; don't introduce a parallel counter or award XP from a notification. |
| Core/PublicProfile.lua | ReadRankStatus, DisplayRank, profile summary/inspection; placement masking needed alongside Hall, HUD, history, leaderboards etc. |
| Core/DuelDetection.lua | Native ordinary accepted/finish/result detection; guarded outgoing/incoming and tournament handling. No new combat parsing for XP or Glicko. |
| Core/CompetitiveScope.lua / CompetitiveIntegrity.lua / CompetitiveManifest.lua / BuildIdentity.lua | Client, region, population, season and manifest compatibility; version change must be coordinated; same compatible evidence is necessary for peer convergence. |

## 3. Exact current Elo behavior

Underlying starting rating 1000 for seasonal player. Expected-win probability based on a logistic-like lookup in basis points for absolute gap 0,50,...,800 (gap capped 800) with linear integer interpolation and half-up rounding:
```
5000,5715,6401,7034,7597,8083,8490,8823,9091,9302,9468,9595,9693,9768,9825,9868,9901
```
For winner W and loser L, probability p in basis points; update = floor((K*(10000-p)*weightQuarters+20000)/40000); gain and loss separately use each player's K. Knew=40, Kbase=24. K switches when weighted credit reaches 20 quarters (5 full equivalents), independent of unique-rival minimum. Season carry may differ from cold start. Visible mapping:
- skill >=1000: visible = 1000 + 5*(skill-1000).
- skill <1000: visible = max(1, round(1,000,000/(1000+5*(1000-skill)))) using explicit half-up integer rounding.
- Below 1400 Aspirant, 1400–1799 Contender IV–I, 1800–2199 Veteran IV–I, 2200–2599 Duelist IV–I, 2600–2999 Master IV–I, >=3000 Grandmaster. Each division is 100 visible points. Unranked until both placement conditions pass.
- Existing rank display is a monotone projection, not a separate skill engine.

Even if every fresh full-weight victory awarded the theoretical maximum 40 hidden points, exactly five wins give <=1200 internal, <=2000 visible (Veteran). Actual movement generally less; five distinct equally rated 1000 opponents give internal 1090/display 1450 Contender IV in frozen-opponent test. Fresh exact-five placements cannot reveal Duelist, Master or GM. Extra matches due to repeated weighting/unique rivals or prior season carry change this bound. This is the root of the user's concern, not proof that the rank history or confirmation failed.

Pair weight and unique opponent distinctions: current placement credit requires 5 full-equivalent matches and >=3 distinct credited players, not necessarily 5 actual duels. Repeated opposition can be reduced or zero. Do not remove protections just to make a displayed number move faster. Season 84 days; current reset/carry uses mapping; no silent change of epoch or history.

## 4. External research and what applies

Primary sources consulted (2026-12-19; exact game policies may change; verify before relying on them later):
- [Mark Glickman, The Glicko system](https://www.glicko.net/glicko/glicko.pdf): original equations, uncertainty (RD), outcome and inactivity updates, worked example. Original default prior 1500/350; center can be relocated to 1000 without altering relative rating differences.
- [Mark Glickman, Example of the Glicko-2 system](https://www.glicko.net/glicko/glicko2.pdf): additional volatility, iterative solving, worked example, tau calibration; author notes average 10–15 games/player per rating period is preferable. Glicko-2 examples use sigma 0.06 and tau 0.5. Glicko rating methods are publicly documented; implement independently.
- [Lichess FAQ — ratings, provisional status and leaderboards](https://lichess.org/faq): uses Glicko-2, new uncertainty and inactivity; provisional if RD>110. Standard leaderboard also requires 30 rated games, recent activity and RD<75 (variants <65), illustrating that reliability/top standing need more than a fixed placement count. Ratings are relative to the population, not directly comparable between games.
- [Riot — League placements/promotions/decay](https://support.riotgames.com/en-us/league-of-legends/gameplay/placements-promotions-series-demotions-and-decay): as documented May 29, 2026, 5 placement games, opponent difficulty, results, past rank and new player's Swiftplay/Normal Draft MMR; initial ceiling Diamond III. Some games have separate MMR & visible LP; not evidence that we need two rating engines.
- [Riot — League unlocking game modes](https://support.riotgames.com/en-us/league-of-legends/gameplay/unlocking-game-modes): level 30, >=20 champions and 10 Swiftplay or Normal Draft games.
- [Valve — CS2 Prime and Free to Play](https://help.steampowered.com/en/faqs/view/4D81-BB44-4F5C-9B6B): Prime plus profile level 10 for Premier, XP available to Prime players.
- [Valve — CS2 competitive skill groups and profile rank](https://help.steampowered.com/en/faqs/view/3204-9FB1-967F-1AC6): XP profile rank distinct from competitive skill, Premier calibration distinct; Service Medal doesn't modify competitive skill. CS2's precise rating algorithm was not established; do not assert undocumented Glicko implementation or copy opaque systems.
- [Blizzard — Overwatch May 2026 patch notes](https://overwatch.blizzard.com/en-gb/news/patch-notes/live/2026/5/): Competitive requirement increased from 20 wins to 50. [Initial FTUE policy](https://overwatch.blizzard.com/en-us/news/23857517/overwatch-2-launches-october-4/): preparation plus skill calibration. A large win-only gate is unsuitable for a small voluntary duel community.
- [Warcraft Wiki — Saving variables](https://warcraft.wiki.gg/wiki/Saved_Variables) and [SavedVariables](https://warcraft.wiki.gg/wiki/SavedVariables): account vs character declarations and saving on logout/reload. Wiki is secondary API documentation; source confirms existing TOC separation.
- [WoW Lua — C_ChatInfo.SendAddonMessage](https://wowlua.dev/api/C_ChatInfo/SendAddonMessage) and [Warcraft Wiki API reference](https://warcraft.wiki.gg/wiki/API_C_ChatInfo.SendAddonMessage): message limits (documented max 255 characters, prefix 16; existing smaller DR budget), chat routes and restrictions. Sending successfully != delivery. Verify actual Retail/Forever API availability and restrictions in game. Current DR transport is bounded addon communication, not arbitrary server authority.
- FIDE Handbook initial-rating methodology was investigated as a comparison (https://handbook.fide.com/chapter/B022024) but direct retrieval failed. No decision depends on unverified exact FIDE requirements. Valorant exact current AP/eligibility docs were not reliably retrievable in follow-up; no numeric rule adopted.

Conclusion: participation/progression and skill are distinct. Rating uncertainty is useful; existing reliable opponent estimates and normal-match observations can support placements; top ranks may have evidence requirements. Centralized games can control matchmaking and trust their records; DR cannot. Do not copy their grind, account purchasing, XP systems or interface.

## 5. Elo, Glicko-1, Glicko-2: math and design comparison

Elo estimates relative skill; expected outcome based on ratings; fixed K makes adjustments roughly uniform for a given result/difficulty. Adaptive Elo with decaying K is easier and improves cold start, but still does not model uncertainty of individual player/opponent. Glicko-1 tracks skill estimate **r** and Rating Deviation **RD** (not a visible rank, and not an experience level). High RD = low confidence; old results + long inactivity increase uncertainty; credible matches reduce it. A skilled newcomer can have high RD; experienced low-ranked player can have low RD. Uncertainty is not proof of honesty. Glicko-2 adds volatility sigma (change in demonstrated consistency); iterative computation and period design are more complex, did not materially outperform Glicko-1 in small five-match tests.

For Glicko-1 rating period with opponents j and optional researched evidence weight w_j (1 ordinary full rated result; fractional weighting is our proposed extension, not vanilla Glicko):
```
q = ln(10)/400
g(RDj) = 1/sqrt(1 + 3*(q*RDj/pi)^2)
E_j = 1/(1+10^(-g(RDj)*(r-rj)/400))
information = sum(w_j * q^2 * g(RDj)^2 * E_j*(1-E_j))
score = sum(w_j * q*g(RDj)*(s_j-E_j))
Vnew = 1/(1/RDpre^2 + information)
rnew = r + Vnew * score
RDnew = sqrt(Vnew)
```
where s=1 win, 0 loss (0.5 draw in mathematics only; do not invent WoW draws). RDpre may be inflated with elapsed canonical time, capped and floored per tuned policy; standard example prior 350; candidates 200/250/350, not selected yet. Update both sides from the **same pre-match states**, not winner then modified winner used to compute loser. Glicko updates need not be zero-sum. Low confidence in opponents reduces per-match information; high residual own RD can yield a higher later raw mean vs reliable opponents. Never treat raw mean alone as sufficiently evidenced high rank.

Rating periods: official Glicko is period-based; our candidate one-duel chronological period is an adaptation for immediate results/peer replay (not claiming identical to batch Glicko). Compare against batch placements and order sensitivity; batch calculations can be order-independent for fixed opponent priors but delay/couple peer results in dynamic populations. Pick versioned deterministic chronological update, test float quantization/ties across both clients. Standard Glicko-2 uses scale 173.7178, mu=(r-origin)/scale, phi=RD/scale, g(phi)=1/sqrt(1+3*(phi/pi)^2), v=inverse information, delta=v*score, solve sigma via author algorithm; pre-phi=sqrt(phi^2+sigma'^2), phi'=1/sqrt(1/prephi^2+1/v), mu'=mu+phi'^2*score. No need to ship volatility unless evidence supports it.

**Recommendation:** Glicko-1 continuous seasonal competitive engine, not a placement-only Glicko/Elo hybrid, not a second public hidden-LP engine. Retain one canonical estimate and deterministic visible projection, separately from Duel Level. Use high uncertainty for new players and bounded post-placement adaptability. Need tune actual initial RD, time coefficient, clamp/rounding, public scale, top-rank evidence policy, season carry. More below and in design/roadmap.

## 6. First rating simulations — exact numerical evidence

Independent Python research fixture implemented current integer Elo (with static lookup), adaptive illustrative K=160,140,120,100,80, sequential Glicko-1 RD350 and RD200, Glicko-2 RD350/sigma .06/tau .5, and five-opponent batch Glicko-1 RD350/RD200. All centered at 1000; fixed opponent prior/strength and no elapsed-time inflation in Glicko-1. Weights multiply information and score; not production code. Glicko-2 author worked example shifted 1500 origin to 1000 gave 964.05067, RD151.51652, sigma≈.06; reference 1464.06, 151.52, .05999 on original scale (tolerances passed). Glicko-1 example with r=1000 RD200, 900/RD30 win, 1050/RD100 loss, 1200/RD300 loss gives 964.10646 and RD151.39890. Shift back by 500 for original example. Python's raw display rounding used round() in research, generally same here but exact production uses half-up; figures rounded for illustration.

### Deterministic scenario output (internal r, RD in parentheses; all fresh starting r=1000)

| Sequence (fixed rival priors) | Current Elo | Adaptive Elo | G1 350 | G1 200 | G2 350 | G1 batch350 | G1 batch200 |
|---|---:|---:|---:|---:|---:|---:|---:|
| 5W vs new 1000/RD350 | 1090 | 1218 | 1385.8 (207) | 1224.0 (153) | 1386.4 (208) | 1360.5 (194) | 1221.1 (152) |
| 5W vs weak reliable 850/RD60 | 1054 | 1139 | 1246.4 (183) | 1156.2 (139) | 1246.8 (183) | 1203.1 (155) | 1144.7 (131) |
| 5W vs average reliable 1000/RD60 | 1090 | 1218 | 1336.6 (167) | 1227.3 (130) | 1337.2 (167) | 1293.7 (144) | 1217.6 (124) |
| 5W vs strong reliable 1260/RD60 | 1150 | 1368 | 1570.3 (167) | 1395.0 (129) | 1570.9 (167) | 1708.2 (176) | 1466.3 (142) |
| 5W vs elite reliable 1400/RD60 | 1174 | 1440 | 1714.9 (171) | 1500.1 (133) | 1715.6 (172) | 2173.5 (214) | 1662.4 (161) |
| W L W L W vs elite | 1098 | 1254 | 1419.6 (155) | 1305.3 (139) | 1419.9 (156) | 1655.2 (214) | 1369.8 (161) |
| L L W W W vs elite | 1100 | 1232 | 1529.3 (183) | 1340.7 (151) | 1530.3 (183) | 1655.2 (214) | 1369.8 (161) |
| 0W vs average reliable | 910 | 782 | 663.4 (167) | 772.7 (130) | 662.8 (167) | 706.3 (144) | 782.4 (124) |
| 5W same new, frozen prior weights 1,1,1,.5,.5 | 1073 | 1196 | 1351.9 (219) | 1194.9 (160) | 1352.4 (220) | 1335.0 (209) | 1193.4 (158) |

The last row is a diagnostic with a frozen opponent estimate, not a genuine dynamic two-player replay. The order-switched row illustrates nontrivial sequential order sensitivity even with equal wins/losses. Never coerce dates to obtain a better rating.

Old public display scale applied **only as a diagnostic** (not recommended final projection): new 5W Elo1450 Contender, G1 RD350 2929 Master; weak reliable G1 2232 Duelist; avg reliable G1 2683 Master; strong G1 3851 GM; elite G1 4575 GM; 3W2L elite G1 3098 or order switched 3646 GM; 0W avg G1 373 Aspirant. Hence old scale with raw Glicko is unsafe and misleading. Five wins against totally unknown opponents must not automatically confer Master; confidence/competition evidence and calibrated projection matter. A conservatively tuned RD200 prior moderates this but is not by itself a complete solution.

### Monte Carlo: 18,000 paths (6,000 per condition), seed 1937

True player skill ~ Normal(1000,250); independently sampled 5 opponent paths. New opponent true skill ~ Normal(1000,250), observed estimate 1000 RD350. Established true skill ~ Uniform(650,1500), observed rounded true + Normal(0,60), RD60. Mixed known chance 0.6. Wins sampled from logistic true skill diff using q. Each path evaluated all seven models, then a sixth known opponent sampled for log loss. Simulated next-match predictions Glicko use g(sqrt(ownRD^2+60^2)); Elo unadjusted. No chained updating of fixed opponent estimates; no draws/time/matchmaking/gear/selective participation modeled. MAE = mean absolute error, RMSE = root mean square error, logloss lower is better; high-rank percentage deliberately uses old unsafe mapping, not proposed final ranks.

| Condition | Model | MAE | RMSE | logloss | raw Master+ under OLD mapping |
|---|---|---:|---:|---:|---:|
| Mixed | Current Elo | 166.9 | 210.1 | .5450 | 0.00% |
| Mixed | Adaptive Elo | 136.8 | 172.4 | .5154 | .05% |
| Mixed | G1 RD350 | 136.0 | 169.8 | .5144 | 9.42% |
| Mixed | G1 RD200 | 133.6 | 168.4 | .5121 | .63% |
| Mixed | G2 RD350 | 136.1 | 169.9 | .5145 | 9.47% |
| Mixed | G1 batch350 | 134.6 | 168.2 | .5138 | 8.08% |
| Mixed | G1 batch200 | 133.8 | 168.8 | .5125 | .83% |
| Cold | Current Elo | 173.3 | 217.9 | .5516 | 0.00% |
| Cold | Adaptive Elo | 144.3 | 181.8 | .5180 | 0.00% |
| Cold | G1 RD350 | 141.8 | 177.4 | .5101 | 10.73% |
| Cold | G1 RD200 | 143.4 | 180.7 | .5153 | 0.00% |
| Cold | G2 RD350 | 141.9 | 177.5 | .5101 | 10.73% |
| Cold | G1 batch350 | 140.0 | 175.2 | .5093 | 10.73% |
| Cold | G1 batch200 | 143.7 | 181.0 | .5156 | 0.00% |
| Established | Current Elo | 168.8 | 213.0 | .5532 | 0.00% |
| Established | Adaptive Elo | 135.2 | 171.5 | .5187 | .62% |
| Established | G1 RD350 | 133.1 | 168.4 | .5131 | 9.72% |
| Established | G1 RD200 | 131.0 | 166.0 | .5130 | 1.67% |
| Established | G2 RD350 | 133.2 | 168.4 | .5131 | 9.73% |
| Established | G1 batch350 | 132.0 | 166.3 | .5129 | 9.20% |
| Established | G1 batch200 | 131.3 | 166.4 | .5133 | 1.77% |

Mixed tuned sequential G1 RD200 MAE reduction ~20% vs current Elo. Identical-RD G1 vs G2 almost identical; this does **not** prove general superiority of G1 or an objectively optimal prior. G2 volatility added negligible benefit in these short simulations; simpler G1 is preferred given sparse manually arranged duels. More population replay and real evidence necessary before fixing policy.

### Dynamic repeat, late merge and local Lua feasibility

Two new players, both updated simultaneously from prior states, 5 wins for A against B:
- Current-style weights 1,1,1,.5,.5: G1 winner ≈1274 RD232, loser ≈726 RD232; 4 full credits, 1 rival.
- Proposed warmup cap example weights 1,1,0,0,0: winner ≈1220 RD260, loser ≈780 RD260; 2 full credits, 1 rival. These are full-weight mathematical examples, not the 0.25 warmup weight.
- Late evidence example events (timestamp/id, winner, loser): 1 X>Y, 2 X>Z, 3 A>X, 4 A>B, 5 C>A, 6 A>D, 7 A>E. All start 1000/RD350, simultaneous G1 updates, weight 1. Local partial events 3–7 gave A 1221.7264 / RD199.4914; merged all gave 1282.3931 / RD206.4470. Shuffled merged inputs sorted by canonical time/id yielded exactly identical state in this fixture. Late merges can affect earlier estimates even when no new local match occurred; do not imply peers always agree until evidence matches.
- Math-only standalone Lua 5.4 via installed shared library: 8192 pairs, 512 synthetic players, two prior-state updates/pair, took ~4.929 ms CPU time on research host. It did NOT benchmark WoW's Lua runtime, full storage parsing, sorting, validation, UI, combat, network, or repeated replay. Actual cap 8192 per existing ledger, not unlimited throughput. No permanent polling or synchronous heavy work in combat. Use exact capacity and profiler in real build.

## 7. Progression and warmup evidence simulations

Follow-up research implemented same sequential Glicko-1 weighted information/score formula, prior 1000/RD350, no time drift. 4 conditions * 6000 independent paths = 24,000 hypothetical player paths. Seed 12491219; each path true player Normal(1000,250), up to 30 practice observations then 5 full ranked placements. Opponent true skill Normal(1000,250) throughout; mixed chance 60% known (observed real + Normal(0,60), RD60), otherwise estimated 1000/RD350. Cold launch all unknown. Outcome logistic of true skill diff. Casual noise scenario adds a single player-specific Normal(0,200) shift to practice performance (models taking practice differently, not measured WoW data). Same rival uses one sampled prior and caps practice contributions at two, regardless of length. Practice weights 0.25 or 0.5, compared to none. All 5 placements full weight and independently sampled, no diversity constraints in independent scenarios. The displayed MAE is **after** placements. RD is average model uncertainty, not actual error; excessive weight can create false confidence. Last column fraction with absolute error >300 internal units.

| Scenario | Warmup n × weight | MAE | Avg RD | Error >300 |
|---|---|---:|---:|---:|
| Cold | 0 | 141.7 | 200.6 | 8.8% |
| Cold | 10×.25 | 110.3 | 172.9 | 3.2% |
| Cold | 15×.25 | 100.8 | 163.1 | 1.9% |
| Cold | 20×.25 | 92.7 | 155.0 | 1.2% |
| Cold | 30×.25 | 81.3 | 142.0 | .4% |
| Cold | 10×.5 | 99.2 | 155.9 | 2.0% |
| Cold | 15×.5 | 89.2 | 142.8 | .7% |
| Cold | 20×.5 | 81.0 | 132.7 | .4% |
| Cold | 30×.5 | 70.8 | 117.8 | .1% |
| Mixed | 0 | 134.7 | 183.6 | 7.8% |
| Mixed | 10×.25 | 104.2 | 155.6 | 2.5% |
| Mixed | 15×.25 | 94.6 | 146.3 | 1.6% |
| Mixed | 20×.25 | 87.2 | 138.6 | .9% |
| Mixed | 30×.25 | 75.2 | 126.3 | .3% |
| Mixed | 10×.5 | 94.5 | 139.3 | 1.4% |
| Mixed | 15×.5 | 84.1 | 127.1 | .6% |
| Mixed | 20×.5 | 76.8 | 117.7 | .4% |
| Mixed | 30×.5 | 65.5 | 103.9 | .1% |
| Mixed + casual shift | 0 | 137.2 | 183.9 | 8.3% |
| Mixed + casual shift | 10×.25 | 115.8 | 156.8 | 3.7% |
| Mixed + casual shift | 15×.25 | 112.3 | 147.8 | 3.0% |
| Mixed + casual shift | 20×.25 | 110.7 | 140.3 | 2.9% |
| Mixed + casual shift | 30×.25 | 110.9 | 128.4 | 3.1% |
| Mixed + casual shift | 10×.5 | 116.4 | 141.2 | 3.8% |
| Mixed + casual shift | 15×.5 | 117.4 | 129.3 | 4.0% |
| Mixed + casual shift | 20×.5 | 118.9 | 120.1 | 4.3% |
| Mixed + casual shift | 30×.5 | 123.3 | 106.6 | 5.0% |
| Same rival, no warmup | 0 | 136.4 | 183.3 | 8.0% |
| Same rival, cap2 | 10/15/20/30×.25 | 127.9 | 176.2 | 6.1% |
| Same rival, cap2 | 10/15/20/30×.5 | 123.5 | 170.9 | 5.3% |

Cold 20×.25 improves 141.7→92.7 (~34.6% lower MAE); mixed 20×.25 134.7→87.2 (~35.3%); noisy casual 20×.25 137.2→110.7 (~19.3%), whereas 20×.5 118.9 (~13.3%) and 30×.5 123.3. More/higher weight is not always better; quarter weight balances usefulness vs noisy practice. No proof that exactly 20 is sufficient; a player can unlock on XP with little convertible rating evidence. Use diverse opponents, bounded practice evidence and no grind just for mathematical confidence. The user's release-day concern is mitigated, not eliminated: everyone's absolute starting skill remains unknown.

### Sparse peers and addon coverage

Supplementary 6000 paths, seed 42, true skill Normal(1000,250), player-specific casual shift Normal(0,200), 60% mixed known opponents as above, five paired full placements fixed within each path. 20 warmup duels cycle a fixed set of rivals; addon presence sampled per rival, not independently per duel; practice uses .25 and at most 2 records per rival, a proposed optional seed requires >=3 qualifying rivals, otherwise neutral prior. Illustrative hard diversity threshold is optional, not a Ranked unlock requirement; test whether graceful shrinkage is better.

| Warmup rival pool / addon coverage | MAE | Mean RD | Mean eligible records | Seed activated |
|---|---:|---:|---:|---:|
| No qualifying warmup | 135.6 | 183.6 | 0.0 | 0.0% |
| 1 rival, 100% | 135.6 | 183.6 | 2.0 | 0.0% |
| 3 rivals, 50% | 133.8 | 181.4 | 3.0 | 12.0% |
| 5 rivals, 50% | 126.8 | 173.5 | 5.0 | 50.0% |
| 10 rivals, 50% | 115.8 | 157.6 | 10.0 | 94.6% |
| 20 rivals, 100% | 108.3 | 140.0 | 20.0 | 100% |

Threshold sacrifices some single-rival predictive value to avoid overconfidence; it does not prevent XP or entry for low-coverage players. The optional pre-placement estimate is neutral fallback if insufficient corroborated evidence. Do not invent ratings for non-addon opponents or promote one local observation into shared ranking proof.

### XP pacing simulation

Candidate 100 completion XP +25 win bonus, Level 3 at 2,000 total, level 2 at 500. 10,000 random paths per win-rate condition, seeded generator continuing prior fixture. Outcomes independent with fixed win probability, stop upon >=2000.

| Win rate | Mean duels to unlock | Observed min–max |
|---|---:|---:|
| 0% | 20.00 | 20–20 |
| 25% | 19.21 | 18–20 |
| 50% | 18.17 | 17–20 |
| 75% | 17.22 | 16–19 |
| 100% | 16.00 | 16–16 |

The exact extrema 16 and 20 follow from 125 and 100 XP, no simulations required. Formula ceil(2000/(100+25*p)) only approximates typical unlock count, not exact expected stopping time. Equal XP (100 each) at 1500/2000 would make 15/20 exact fixed participation; slightly rewarding victory without excluding losers is preferable personal recommendation, not owner-set rate. No duration bonuses/minimums, gear rewards, heals, XP based on spell damage, class-dependent rewards, daily caps, premium gating or account-level unlock. XP only via actual completed result with durable deduplication.

## 8. Feasibility and limits

- XP, levels and ranked unlocking straightforward with character storage and existing finalization.
- Glicko-1 calculation pure local Lua; no new combat APIs, no damage meter dependence, no server required for math. Native API/transport checks still necessary; both client profiles and real peer deliveries must be verified. No artificial bypass for trial restrictions.
- Current practice duels have local observations but no two-sided shared practice statements (practice drops candidate at Freeze); enabling practice evidence requires explicit versioned mode, canonical dual agreement and reciprocal confirmation. Do not overload present ranked statements or count ordinary unranked loot/history as a rated result. Reuse shared result-evidence machinery, not a new detector/transport.
- Peer rank must be a projection of agreed event evidence, not trust a peer-sent rating snapshot. Keep practice data bounded/sparse and attached to pre-first-season readiness policy; separately typed records must not consume unbounded existing shared ledger slots or count as ranked totals. Exact cap/partition and sync budget to be designed.
- Cold population: high RD is honest, no extra launch-only artificial ranks, continue adapting quickly after first five; no absolute skill oracle from unranked wins. Group with sparse connections may converge only after evidence exchange.
- Privacy/authority: no external server, no trustworthy global ranking or universal cross-client synchronization guarantee, local editable data, no tamper-proof promises. Owner explicitly wants ordinary integrity only. Hidden means not rendered in player-facing UI; technically local data/estimates may be reconstructible. Avoid exporting numbers accidentally, no encryption scheme.
- Real-world WoW skill varies with class, specialization, equipment, patch, latency and chosen opponents; simulations do not quantify those. Per-character level/history fits identity, not proof all specs equally skilled. Don't fragment by spec without separate approval.
- 8,192 local history/shared ledger caps existing; preserve old evidence and handle full storage explicitly. No silent eviction/backfill/reset. XP progression beyond history cap requires deliberate retention/capacity solution before public long-term claims. For beta, existing validated history may be canonical source; persist versioned cache/checkpoint only if necessary, never duplicate source-of-truth.
- No live WoW/GitHub CI runs for this research, no production implementation; no claims about release readiness. See roadmap for precise tests and gates.

## 9. Final recommendation and limitations

Glicko-1 continuous competitive rating + character Duel Level earned from validated ordinary duels + Level 3 Ranked eligibility + optional low-weight, mutually-confirmed diverse warmup evidence + five qualifying placement credits and 3 unique rivals + full numeric masking while provisional + Master achievable with strong evidence; Grandmaster requires sustained post-placement evidence. No automatic top rank for winning five unknown duels. Permanent level separate from seasonal rank; practice after placements cannot move ranked rating.

These are calibrated research candidates, not fixed public rules. Important open tuning decisions: initial RD, safe inactivity inflation, actual public rating scale, conservative top eligibility/lift, evidence age/cap, carry/migration, exact UI concept and long-term retention. The values in this document are simulation estimates and do not establish an empirical rank distribution or an optimal level curve. See the [design](DUEL_LEVEL_AND_RANKED_DESIGN.md) for precise suggested defaults and the [roadmap](RANKED_PROGRESSION_ROADMAP.md) for next session's start.
