# Duels Reimagined — Final inspiration roadmap (11 addons)

Established 2026-12-07. **220 candidates, exactly 20 per new reference. IDEA / UNDECIDED, not build authorization.** Owner requested the last brainstorming queue before refinement and full-release preparation. This is a separate discussion record, not a replacement for existing roadmaps or release evidence. No runtime, asset, version, manifest or main-branch change.

## Resume here

- **Active addon: Outfitter (3 of 11). Next candidate: OF05 — Exact item instance comparison (overall position 045/220; original ID F034).** GoodRange and MetaCodex closed; complete OF01–OF20 before moving to DeathNote. Then proceed through the remaining addon sections in the order below.
- **Resume by source ID**, not by original F number. Original F IDs are preserved as immutable historical cross-references; they no longer determine discussion order. Overall position is a navigation aid only. Never renumber or silently delete a candidate. Record DECISION (SKIP / SCRAP / DEFER / CONCEPT APPROVED / BUILD AUTHORIZED), status and evidence in the candidate row or an appended decision log, then advance the pointer within the active addon.
- New chat: read this file, identify the active addon and next source ID, and reopen only the active reference archive if needed. Keep Polestar as the primary standing reference; reopen its relevant files before meaningful decisions. Use EllesmereUI or other references only where relevant. Check available attachments/project files before requesting a reupload. Do not require all eleven archives again. If a necessary source is inaccessible, state that rather than claiming inspection.
- Priority is potential player value, not release requirement. H/M/L = high/medium/low potential; second letter = estimated complexity. Source sequence takes precedence over priority ranking for discussion; release blockers still outrank optional work. No promise to build all 220. Tiny/similar candidates may be discussed together only with owner approval. If another roadmap already contains equivalent work, skip or explicitly extend it; do not revive prior skips under a renamed feature. Cross-dependent ideas are independent decisions; a skipped prerequisite requires reconsideration, not automatic activation.
- Before each meaningful design or implementation: reopen relevant Polestar first, then originating source and other available standing references; inspect actual DR owner/callers and client APIs. Discuss purpose, UI, interaction, empty/error, options, limitations, exclusions, dependencies and short tests. Major UI: realistic in-game concept, approval, then separate build authorization. Record actual automated/solo/multiplayer evidence; two regression-producing fixes trigger stop/re-audit. No changes without owner authorization. Follow existing [release register](RELEASE_VERIFICATION.md), [BurstFX/Horizon](BURSTFX_HORIZON_ROADMAP.md), [Social Diary](SOCIAL_DIARY_ROADMAP.md). December 15 private two-account verification remains separate.

### Mandatory test and cleanup cycle

- Every authorized update must include a concrete test route: ordinary in-game steps for directly visible features, an isolated and clearly marked temporary preview/command only when a second player, rare event, or special condition makes ordinary testing impractical, or diagnostics/offline regression checks for behind-the-scenes changes. Prefer the existing preview owner. Do not write fake progression, history, ratings, peer state or real SavedVariables; previews never send requests or trigger gameplay actions. Include exact command, expected result and one edge case in the handoff.
- After owner approval, remove temporary commands, sample providers, fake data and preview-only branches introduced for that feature; keep useful offline regression fixtures and permanent approved Studio previews. Verify cleanup before advancing to the next candidate. If the owner requests additional changes, retain the isolated test until acceptance. Do not claim tests passed without evidence.
- Keep candidate explanations concise from GR02 onward.

### Required explanation for every candidate

Present **one idea at a time** in ordinary player language, as in previous roadmaps. Reopen the relevant reference source and actual DR owner before presenting substantive findings. Do not merely repeat the candidate title or ask for approval without explanation.

1. **What it is:** describe the feature or refinement and what the player would actually see or experience (or what changes behind the scenes).
2. **Where the inspiration comes from:** identify the reference addon, relevant source/behavior actually inspected, what is transferable and what is an original DR adaptation.
3. **What we already have:** compare with actual existing DR behavior/owner; identify the gap or overlap and avoid duplicate systems.
4. **How it would work in DR:** placement, interactions, real-data behavior, examples, defaults, relevant Options, empty/error states and safe exclusions. For a technical idea, explain the concrete failure or inefficiency addressed.
5. **Why it is good for our addon:** specific player benefit, visual quality, convenience, reliability or performance improvement; explain why it might not be worth building if the benefit is marginal.
6. **Further improvements:** offer worthwhile refinements, not mandatory extras; distinguish core from optional extensions.
7. **Limitations and recommendation:** estimated complexity, Retail/Forever API and data availability, dependencies, risks, test needs; recommendation to proceed, combine, defer or skip. Do not claim feasibility or verification without evidence.

Then wait for the owner to decide. Major UI concepts and explicit build approval remain separate gates. Once accepted or skipped, persist the decision and resume pointer on develop; clean up temporary test data after authorized implementation. For a new chat, continue the same active addon rather than restarting or jumping to the next source.

## Baseline and survey evidence

- DR: develop recursive tree SHA `9c63f20bdbe81fa3b74b98938fd9b5a321159881` (tree, not commit). Fetched active TOC, source of Core/CombatRecorder.lua, CombatReviewAnalysis.lua, LoadoutEvolution.lua, DuelBoundary.lua, DuelReadiness.lua, Communication.lua, OpponentDiscovery.lua, LeaderboardSync.lua, TournamentRecovery.lua, AchievementShowcase.lua, DuelistCollections.lua and UI/Motion.lua, LivingSurfaces.lua, TournamentMeetingMap.lua, OptionsPreview.lua, PlayerShowcase.lua, HistoryScroll.lua, Tooltips.lua. Survey of file contents/function surfaces, not exhaustive line-by-line code correctness audit. Read earlier roadmap indexes, Addon Status and release register. Existing source owners include competitive consent/ledger/scope/leaderboard, local duel recording, dual review and burst metrics, loadout evolution, profile collections and achievement showcase, rivalries, objectives, tournament organizer/player/lobby/recovery/meeting map, War Games, Studio, Handbook, centralized motion/notifications, settings, diagnostics and capability gating. Extend those owners rather than duplicate. Presence is confirmed response, not absence proof. Existing competitive evidence, retention, late conflict handling, client compatibility and matching-build release checks remain open according to the register; no live tests run here.
- Polestar 0.4.4.1 primary: inspected Core/Profiles.lua (scope, data ownership), Core/Perf.lua (opt-in probe, off after reload), Core/Compat.lua (guarded client functions), Core/Search.lua (bounded results), UI/Toasts.lua (style/stack), UI/JourneyPanel.lua (route context), Nav/Arrow.lua (distance/arrival fade), Maps/RouteSparkle.lua (pure geometry), Gear/Gear.lua and Gear/Tooltip.lua (unknown vs readable gear), Theme/Widgets.lua (shared theme/refresh). Follow its one-owner, bounded work, availability-aware behavior; do not copy full systems.
- EllesmereUI 9.9.6: inspected shared Glows, ClientGate, VisibilityRules, StyleCards and Range source surfaces; current ClientGate explicitly targets Midnight 12.1+ and guards destructive migrations; do not assume Forever compatibility. Prefer shared rendering and guarded visibility.
- All eleven new ZIPs were opened and Lua inventories/function surfaces surveyed; selected relevant files, headers/comments and function names examined. See per-source leads below. This is an inspiration survey, not full source/asset/license or API correctness audit. No external addons installed or executed. Most entries are independently proposed DR adaptations/extensions rather than claims the reference implements the exact feature. No code/assets copied. Outfitter and ForeverCCG contain restrictive copyright notices; owner permission to learn is not blanket redistribution clearance. Review actual license/asset terms and record provenance before any adaptation. Other previously supplied addons (e.g. Social Diary) were not reopened in this session; reopen when available before relevant work.
- Client gates: Forever and Retail separately; no bypass of secret values, combat restrictions, user input requirements, chat rate limits, secure frames or privacy. No surveillance, KOS/bounties, automatic combat or equipment actions, automatic targeting, global authoritative rank claims, fabricated results, PvE build advice passed off as dueling advice, or new public position tracking. No expansion of production data collection merely for a visual. For references with tiny scope, candidate ideas are intentionally smaller and more speculative. H/H is a research gate, not a promise of feasible implementation.
- Default verification for any accepted item: pure fixture or applicable regression tests, exact-commit automated checks, actual in-game layout/visibility/input tests on affected clients, plus real peers for peer-dependent claims. Unknown data remains unknown; no simulation persisted as real. Respect Reduce Motion and shared Options; no new permanent drivers if event-driven work is sufficient.

## Discussion order — complete one addon at a time

| Section | Reference | Candidate range | Overall positions | Archive to reopen if needed |
|---|---|---|---|---|
| 1 | GoodRange | GR01–GR20 | 001–020 | `GoodRange-v0.12.0.zip` |
| 2 | MetaCodex | MC01–MC20 | 021–040 | `MetaCodex-v1.1.31-data-20261207.zip` |
| 3 | Outfitter | OF01–OF20 | 041–060 | `Outfitter-5.5.4.9.zip` |
| 4 | DeathNote | DN01–DN20 | 061–080 | `DeathNote-v1.9.0-forever.zip` |
| 5 | Overlord | OV01–OV20 | 081–100 | `Overlord-2.8.5.zip` |
| 6 | WarEffortScout | WS01–WS20 | 101–120 | `WarEffortScout-v1.6.6-forever.zip` |
| 7 | weizPVP | WP01–WP20 | 121–140 | `weizPVP-v3.2.2.6.zip` |
| 8 | WaypointUI | WY01–WY20 | 141–160 | `WaypointUI-1.7.6(1).zip` |
| 9 | Forever Loot Sparkles | LS01–LS20 | 161–180 | `ForeverLootSparkles-v2.2.0-forever.zip` |
| 10 | Lueur | LU01–LU20 | 181–200 | `Lueur-2.2.0.zip` |
| 11 | ForeverCCG | CC01–CC20 | 201–220 | `ForeverCCG.zip` |

### Ordered decision index

#### 1. GoodRange

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 001 | GR01 | F001 | Range confidence strip | H/M | SCRAPPED (removed) |
| 002 | GR02 | F012 | Duel range tape | H/M | SKIP |
| 003 | GR03 | F117 | Range edge transitions | M/M | SKIP |
| 004 | GR04 | F013 | Ability range zones | H/M | SKIP |
| 005 | GR05 | F014 | Range freshness fade | H/L | SKIP |
| 006 | GR06 | F118 | Minimum range warning | M/M | SKIP |
| 007 | GR07 | F015 | Range source tooltip | H/L | SKIP |
| 008 | GR08 | F119 | Distance trend indicator | M/M | SKIP |
| 009 | GR09 | F016 | Range review lane | H/H | SKIP |
| 010 | GR10 | F120 | Range transition bookmarks | M/M | SKIP |
| 011 | GR11 | F017 | Range uptime summary | H/H | SKIP |
| 012 | GR12 | F121 | Range calibration rehearsal | M/L | SKIP |
| 013 | GR13 | F122 | Adaptive ruler tick density | M/L | SKIP |
| 014 | GR14 | F018 | Non-color distance patterns | H/L | SKIP |
| 015 | GR15 | F019 | Form-dependent range bands | H/M | SKIP |
| 016 | GR16 | F020 | Range target isolation | H/M | SKIP |
| 017 | GR17 | F021 | Discontinuous movement guard | H/M | SKIP |
| 018 | GR18 | F022 | Bracket consistency diagnostics | H/M | SKIP |
| 019 | GR19 | F212 | Optional GoodRange presence | L/L | SKIP |
| 020 | GR20 | F123 | Range design mini-gallery | M/M | SKIP |

#### 2. MetaCodex

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 021 | MC01 | F023 | Evidence-stamped build references | H/M | SKIP |
| 022 | MC02 | F005 | Loadout goal board | H/M | SKIP |
| 023 | MC03 | F024 | Talent change map | H/H | SKIP |
| 024 | MC04 | F124 | Build source selector | M/H | SKIP |
| 025 | MC05 | F025 | Sample-size honesty | H/L | SKIP |
| 026 | MC06 | F026 | Unknown build facts | H/L | SKIP |
| 027 | MC07 | F125 | Consumable goal quantities | M/M | SKIP |
| 028 | MC08 | F126 | Pre-event supply checkpoint | M/M | SKIP |
| 029 | MC09 | F127 | Alternative loadout slots | M/M | SKIP |
| 030 | MC10 | F128 | Build change reason | M/L | SKIP |
| 031 | MC11 | F129 | Build reference links | M/L | SKIP |
| 032 | MC12 | F130 | Source disagreement badge | M/M | SKIP |
| 033 | MC13 | F027 | Catalog revision indicator | H/L | SKIP |
| 034 | MC14 | F131 | Lazy knowledge modules | M/H | SKIP |
| 035 | MC15 | F028 | Gear modification detail | H/M | SKIP |
| 036 | MC16 | F132 | Saved build goal completion | M/M | SKIP |
| 037 | MC17 | F029 | Goal missing-reason chips | H/M | SKIP |
| 038 | MC18 | F133 | Knowledge source inspection | M/L | SKIP |
| 039 | MC19 | F030 | Local build sample explorer | H/H | SKIP |
| 040 | MC20 | F031 | Data freshness boundary tests | H/M | SKIP |

#### 3. Outfitter

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 041 | OF01 | F006 | Personal loadout labels | H/L | SKIP |
| 042 | OF02 | F134 | Slot participation mask | M/M | SKIP |
| 043 | OF03 | F032 | Loadout slot completeness | H/L | SKIP |
| 044 | OF04 | F033 | Weapon pair comparison | H/M | SKIP |
| 045 | OF05 | F034 | Exact item instance comparison | H/M | UNDECIDED |
| 046 | OF06 | F035 | Duplicate-slot matching | H/M | UNDECIDED |
| 047 | OF07 | F036 | Gear delta preview | H/M | UNDECIDED |
| 048 | OF08 | F135 | Inventory location hints | M/M | UNDECIDED |
| 049 | OF09 | F037 | Missing-data refresh action | H/M | UNDECIDED |
| 050 | OF10 | F038 | Trinket readiness comparison | H/M | UNDECIDED |
| 051 | OF11 | F136 | Unique-equip explanation | M/H | UNDECIDED |
| 052 | OF12 | F137 | Two-handed configuration check | M/M | UNDECIDED |
| 053 | OF13 | F138 | Native equipment set reference | M/M | UNDECIDED |
| 054 | OF14 | F213 | Loadout icon selection | L/L | UNDECIDED |
| 055 | OF15 | F139 | Loadout favorites distinction | M/M | UNDECIDED |
| 056 | OF16 | F140 | Observed gear change timestamps | M/H | UNDECIDED |
| 057 | OF17 | F141 | Pre-duel gear lock reminder | M/L | UNDECIDED |
| 058 | OF18 | F142 | Partial comparison export | M/M | UNDECIDED |
| 059 | OF19 | F039 | Equipment operation regression fixtures | H/M | UNDECIDED |
| 060 | OF20 | F214 | Loadout-specific integration handoff | L/M | UNDECIDED |

#### 4. DeathNote

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 061 | DN01 | F007 | Duel evidence ladder | H/H | UNDECIDED |
| 062 | DN02 | F040 | Unresolved ending card | H/M | UNDECIDED |
| 063 | DN03 | F041 | Combat source disagreement | H/M | UNDECIDED |
| 064 | DN04 | F042 | Unattributed damage lane | H/H | UNDECIDED |
| 065 | DN05 | F043 | Pet source qualification | H/H | UNDECIDED |
| 066 | DN06 | F143 | Environmental contribution label | M/H | UNDECIDED |
| 067 | DN07 | F044 | Evidence coverage strip | H/M | UNDECIDED |
| 068 | DN08 | F045 | Ending context capsule | H/M | UNDECIDED |
| 069 | DN09 | F046 | Simultaneous event ordering | H/M | UNDECIDED |
| 070 | DN10 | F047 | Late evidence annotation | H/H | UNDECIDED |
| 071 | DN11 | F048 | Identity ambiguity test matrix | H/M | UNDECIDED |
| 072 | DN12 | F144 | Rivalry turning-point marker | M/M | UNDECIDED |
| 073 | DN13 | F145 | First observed encounter marker | M/L | UNDECIDED |
| 074 | DN14 | F146 | Rivalry evidence glossary | M/L | UNDECIDED |
| 075 | DN15 | F215 | Optional personal duel location note | L/M | UNDECIDED |
| 076 | DN16 | F147 | Duel story quote card | M/M | UNDECIDED |
| 077 | DN17 | F148 | Review evidence card artwork | M/M | UNDECIDED |
| 078 | DN18 | F049 | Localized event phrase fixtures | H/M | UNDECIDED |
| 079 | DN19 | F050 | Transient evidence retention cap | H/M | UNDECIDED |
| 080 | DN20 | F051 | Source-specific diagnostic sample | H/M | UNDECIDED |

#### 5. Overlord

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 081 | OV01 | F008 | Leaderboard search at scale | H/M | UNDECIDED |
| 082 | OV02 | F052 | Standings freshness stamp | H/L | UNDECIDED |
| 083 | OV03 | F053 | Local rank evidence seal | H/H | UNDECIDED |
| 084 | OV04 | F054 | Leaderboard coverage details | H/M | UNDECIDED |
| 085 | OV05 | F055 | Catch-up budget indicator | H/H | UNDECIDED |
| 086 | OV06 | F056 | Recent network health | H/M | UNDECIDED |
| 087 | OV07 | F057 | Population mismatch explainer | H/L | UNDECIDED |
| 088 | OV08 | F058 | Realm rule transition guard | H/M | UNDECIDED |
| 089 | OV09 | F059 | Leaderboard sort work budget | H/M | UNDECIDED |
| 090 | OV10 | F060 | Rank proof contradiction drill | H/H | UNDECIDED |
| 091 | OV11 | F061 | Direct-peer recovery review | H/H | UNDECIDED |
| 092 | OV12 | F149 | Progression evidence inspector | M/M | UNDECIDED |
| 093 | OV13 | F150 | Tournament champion pedestal | M/M | UNDECIDED |
| 094 | OV14 | F151 | Champion archive scope filter | M/M | UNDECIDED |
| 095 | OV15 | F062 | Competitive record provenance tooltip | H/M | UNDECIDED |
| 096 | OV16 | F152 | Standings tie explanation | M/L | UNDECIDED |
| 097 | OV17 | F153 | Personal best rank marker | M/M | UNDECIDED |
| 098 | OV18 | F216 | Manual duel venue event | L/H | UNDECIDED |
| 099 | OV19 | F154 | Roster eligibility reason | M/M | UNDECIDED |
| 100 | OV20 | F063 | Sync pressure recovery tests | H/H | UNDECIDED |

#### 6. WarEffortScout

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 101 | WS01 | F004 | Living connection orb | H/M | UNDECIDED |
| 102 | WS02 | F155 | Send/receive ripple language | M/L | UNDECIDED |
| 103 | WS03 | F064 | Connection light explanations | H/L | UNDECIDED |
| 104 | WS04 | F065 | Recent traffic counters | H/M | UNDECIDED |
| 105 | WS05 | F066 | Message contract matrix | H/H | UNDECIDED |
| 106 | WS06 | F067 | Malformed message rejection summary | H/M | UNDECIDED |
| 107 | WS07 | F156 | Roster delta animation | M/M | UNDECIDED |
| 108 | WS08 | F157 | Burst-coalesced roster deltas | M/M | UNDECIDED |
| 109 | WS09 | F068 | Participant confirmation age | H/M | UNDECIDED |
| 110 | WS10 | F069 | Local contradiction handling | H/H | UNDECIDED |
| 111 | WS11 | F070 | Network diagnostic anonymizer | H/M | UNDECIDED |
| 112 | WS12 | F158 | Bounded diagnostic tail | M/M | UNDECIDED |
| 113 | WS13 | F071 | Combat-deferred social toast | H/M | UNDECIDED |
| 114 | WS14 | F072 | Deferred toast expiry | H/M | UNDECIDED |
| 115 | WS15 | F073 | Visible-only traffic animation budget | H/L | UNDECIDED |
| 116 | WS16 | F159 | Roster filter hidden count | M/L | UNDECIDED |
| 117 | WS17 | F074 | Transport restriction hints | H/M | UNDECIDED |
| 118 | WS18 | F075 | Mode-scope configuration fixtures | H/M | UNDECIDED |
| 119 | WS19 | F160 | Tournament rehearsal tour | M/M | UNDECIDED |
| 120 | WS20 | F076 | Receiver stress fairness | H/H | UNDECIDED |

#### 7. weizPVP

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 121 | WP01 | F009 | Agreed opponent focus ring | H/H | UNDECIDED |
| 122 | WP02 | F077 | Detached target cue fallback | H/M | UNDECIDED |
| 123 | WP03 | F078 | Nameplate recycle safety | H/M | UNDECIDED |
| 124 | WP04 | F161 | Opponent focus tint | M/M | UNDECIDED |
| 125 | WP05 | F079 | Opponent identity text truncation | H/L | UNDECIDED |
| 126 | WP06 | F080 | Target change during duel hint | H/M | UNDECIDED |
| 127 | WP07 | F081 | Opponent unavailable icon | H/L | UNDECIDED |
| 128 | WP08 | F082 | Duel-only nameplate lifecycle | H/M | UNDECIDED |
| 129 | WP09 | F083 | Opponent token freshness | H/M | UNDECIDED |
| 130 | WP10 | F084 | Profile identity lookup tests | H/M | UNDECIDED |
| 131 | WP11 | F085 | Local rivalry data minimization | H/M | UNDECIDED |
| 132 | WP12 | F162 | Compact competitor bar treatment | M/M | UNDECIDED |
| 133 | WP13 | F163 | Targeted roster highlight | M/M | UNDECIDED |
| 134 | WP14 | F164 | Roster scroll anchoring | M/M | UNDECIDED |
| 135 | WP15 | F165 | Explicit opponent context menu | M/M | UNDECIDED |
| 136 | WP16 | F166 | Role observation label | M/M | UNDECIDED |
| 137 | WP17 | F086 | Nameplate interaction pass-through | H/H | UNDECIDED |
| 138 | WP18 | F087 | Zone visibility edge tests | H/M | UNDECIDED |
| 139 | WP19 | F167 | Tooltip compact identity | M/L | UNDECIDED |
| 140 | WP20 | F168 | Crosshair integration compatibility | M/M | UNDECIDED |

#### 8. WaypointUI

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 141 | WY01 | F010 | Meeting waypoint ownership | H/H | UNDECIDED |
| 142 | WY02 | F169 | Arrival confirmation ring | M/M | UNDECIDED |
| 143 | WY03 | F088 | Meeting distance badge | H/M | UNDECIDED |
| 144 | WY04 | F170 | Optional estimated arrival time | M/H | UNDECIDED |
| 145 | WY05 | F089 | Arrival estimate reset | H/M | UNDECIDED |
| 146 | WY06 | F171 | Meeting direction visual | M/H | UNDECIDED |
| 147 | WY07 | F172 | Distance-adaptive marker scale | M/M | UNDECIDED |
| 148 | WY08 | F173 | Marker fade edge | M/M | UNDECIDED |
| 149 | WY09 | F174 | Host marker context icon | M/L | UNDECIDED |
| 150 | WY10 | F175 | Explicit re-center action | M/L | UNDECIDED |
| 151 | WY11 | F090 | Pin preview before commit | H/M | UNDECIDED |
| 152 | WY12 | F091 | Map-scale safe placement | H/M | UNDECIDED |
| 153 | WY13 | F092 | Waypoint conflict explanation | H/L | UNDECIDED |
| 154 | WY14 | F176 | Meeting pin link parser review | M/H | UNDECIDED |
| 155 | WY15 | F177 | External waypoint handoff | M/M | UNDECIDED |
| 156 | WY16 | F178 | Static venue marker art | M/M | UNDECIDED |
| 157 | WY17 | F179 | Map marker intro motion | M/L | UNDECIDED |
| 158 | WY18 | F093 | Meeting map restore scenario | H/M | UNDECIDED |
| 159 | WY19 | F094 | Movement listener sleep | H/M | UNDECIDED |
| 160 | WY20 | F180 | Meeting arrival readout | M/H | UNDECIDED |

#### 9. Forever Loot Sparkles

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 161 | LS01 | F011 | Graphics reset resilience audit | H/M | UNDECIDED |
| 162 | LS02 | F095 | Player graphics ownership | H/H | UNDECIDED |
| 163 | LS03 | F181 | Coalesced graphics refresh | M/M | UNDECIDED |
| 164 | LS04 | F182 | External setting explanation | M/L | UNDECIDED |
| 165 | LS05 | F096 | Low-graphics fallback art | H/M | UNDECIDED |
| 166 | LS06 | F097 | Effect toggle restore test | H/M | UNDECIDED |
| 167 | LS07 | F098 | Graphics preset regression fixture | H/M | UNDECIDED |
| 168 | LS08 | F183 | Restart-required clarity | M/L | UNDECIDED |
| 169 | LS09 | F099 | Duplicate tooltip line guard | H/M | UNDECIDED |
| 170 | LS10 | F100 | Tooltip reuse identity guard | H/M | UNDECIDED |
| 171 | LS11 | F184 | Single quiet setup path | M/L | UNDECIDED |
| 172 | LS12 | F185 | Subtle earned-reward sparkle | M/M | UNDECIDED |
| 173 | LS13 | F186 | Reward sparkle acknowledgement | M/M | UNDECIDED |
| 174 | LS14 | F187 | New collection item edge twinkle | M/M | UNDECIDED |
| 175 | LS15 | F217 | Milestone ornament sparkle | L/M | UNDECIDED |
| 176 | LS16 | F218 | Review bookmark glint | L/L | UNDECIDED |
| 177 | LS17 | F101 | Hidden-effect cleanup check | H/M | UNDECIDED |
| 178 | LS18 | F188 | Single-option discoverability | M/L | UNDECIDED |
| 179 | LS19 | F219 | Optional graphics compatibility notice | L/M | UNDECIDED |
| 180 | LS20 | F102 | Minimal visual dependency test | H/M | UNDECIDED |

#### 10. Lueur

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 181 | LU01 | F002 | Duelist portrait halo depth | H/M | UNDECIDED |
| 182 | LU02 | F189 | Rank emblem perimeter light | M/M | UNDECIDED |
| 183 | LU03 | F190 | Victory light falloff | M/M | UNDECIDED |
| 184 | LU04 | F191 | Defeat ember fade | M/M | UNDECIDED |
| 185 | LU05 | F192 | Ready-state halo transition | M/M | UNDECIDED |
| 186 | LU06 | F103 | Detach without jump | H/M | UNDECIDED |
| 187 | LU07 | F104 | Effect layer ownership audit | H/M | UNDECIDED |
| 188 | LU08 | F193 | Live 3D Studio stage | M/H | UNDECIDED |
| 189 | LU09 | F194 | Preview zoom and rotate | M/M | UNDECIDED |
| 190 | LU10 | F105 | True-size preview mode | H/M | UNDECIDED |
| 191 | LU11 | F195 | Silhouette-safe halo masking | M/H | UNDECIDED |
| 192 | LU12 | F196 | Contextual light palettes | M/L | UNDECIDED |
| 193 | LU13 | F197 | Radial countdown accent | M/M | UNDECIDED |
| 194 | LU14 | F198 | Showdown round accent | M/M | UNDECIDED |
| 195 | LU15 | F199 | Tournament final crown light | M/M | UNDECIDED |
| 196 | LU16 | F200 | Hover illumination continuity | M/M | UNDECIDED |
| 197 | LU17 | F106 | Animation state interruption tests | H/M | UNDECIDED |
| 198 | LU18 | F107 | Static reduced-motion parity | H/M | UNDECIDED |
| 199 | LU19 | F201 | Layered border lighting gallery | M/M | UNDECIDED |
| 200 | LU20 | F108 | Preview/native ownership checks | H/M | UNDECIDED |

#### 11. ForeverCCG

| Position | Candidate | Original ID | Idea | Potential / complexity | Decision |
|---|---|---|---|---|---|
| 201 | CC01 | F003 | Duelist keepsake cards | H/H | UNDECIDED |
| 202 | CC02 | F202 | Featured keepsake slot | M/M | UNDECIDED |
| 203 | CC03 | F203 | Card foil preview | M/M | UNDECIDED |
| 204 | CC04 | F204 | Achievement card reveal | M/M | UNDECIDED |
| 205 | CC05 | F205 | Duel result card depth | M/M | UNDECIDED |
| 206 | CC06 | F206 | Combat review action arrow | M/M | UNDECIDED |
| 207 | CC07 | F207 | Damage moment emphasis | M/M | UNDECIDED |
| 208 | CC08 | F109 | Interactive Handbook exercise | H/M | UNDECIDED |
| 209 | CC09 | F208 | Handbook completion feedback | M/L | UNDECIDED |
| 210 | CC10 | F110 | Handbook real control demonstration | H/M | UNDECIDED |
| 211 | CC11 | F111 | Rules example tiles | H/M | UNDECIDED |
| 212 | CC12 | F220 | Collection code preview | L/H | UNDECIDED |
| 213 | CC13 | F209 | Safe code import inspector | M/H | UNDECIDED |
| 214 | CC14 | F210 | Shared loadout code research | M/H | UNDECIDED |
| 215 | CC15 | F112 | Protocol compatibility explanation | H/M | UNDECIDED |
| 216 | CC16 | F113 | Interrupted Showdown recovery view | H/H | UNDECIDED |
| 217 | CC17 | F114 | Last-match support snapshot | H/M | UNDECIDED |
| 218 | CC18 | F115 | Release/test provenance stamp | H/H | UNDECIDED |
| 219 | CC19 | F116 | Session invitation freshness | H/M | UNDECIDED |
| 220 | CC20 | F211 | Unseen cosmetic preview gallery | M/M | UNDECIDED |

## Candidate details by source

These are the initial candidate descriptions, not the full per-candidate discussion. Expand each idea using the required explanation format above after inspecting its relevant source and current DR owner. Keep the original description and ID for traceability.

### GoodRange 0.12.0 — GR01–20

**Source leads:** Estimator.lua (update/solve/record; bracket vs estimate), Zones.lua (build/partition/widen), Tape.lua (New/Draw/SetNoData), Compat.lua (spell/item APIs), GoodRange.lua, GoodVersion.lua.

**Existing DR owners to re-open:** Core/DuelBoundary, DuelReadiness, Client; UI/DuelBoundaryUI, DuelHUD, OptionsPreview. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **GR01 / F001 — Range confidence strip** (H/M; lead: Estimator). Show observed distance interval instead of a deceptively exact number; separate duel-flag distance from opponent range.
- **GR02 / F012 — Duel range tape** (H/M; lead: Tape). Optional compact sliding ruler beside existing compass, with an uncertainty band and gold needle; concept first.
- **GR03 / F117 — Range edge transitions** (M/M; lead: Estimator). Show entering/leaving a reliably observed range bracket without implying a spell will land.
- **GR04 / F013 — Ability range zones** (H/M; lead: Zones). Label known melee and selected class ability bands from supported APIs, not generic guessed yards.
- **GR05 / F014 — Range freshness fade** (H/L; lead: Tape). Dim stale measurements and show Unknown immediately on target loss.
- **GR06 / F118 — Minimum range warning** (M/M; lead: Zones). For relevant known abilities, distinguish too close from too far; unknown remains unknown.
- **GR07 / F015 — Range source tooltip** (H/L; lead: Compat). Explain whether current value is direct, bracketed, estimated or unavailable.
- **GR08 / F119 — Distance trend indicator** (M/M; lead: Estimator). Small approaching/separating chevron only when successive readable observations support it.
- **GR09 / F016 — Range review lane** (H/H; lead: Estimator). Post-duel interval history if lawful readable samples exist; gaps visible, no new combat collector.
- **GR10 / F120 — Range transition bookmarks** (M/M; lead: Estimator). Mark confirmed bracket changes in review without interpreting them as missed casts.
- **GR11 / F017 — Range uptime summary** (H/H; lead: Zones). Time in observed selected ability band, with coverage percentage; never count unknown time as out of range.
- **GR12 / F121 — Range calibration rehearsal** (M/L; lead: Tape). Studio shows explicitly simulated near/far/unknown cases; no real duel state writes.
- **GR13 / F122 — Adaptive ruler tick density** (M/L; lead: Tape). Reduce graduations automatically when existing boundary UI shrinks.
- **GR14 / F018 — Non-color distance patterns** (H/L; lead: Tape). Use dotted uncertainty and distinct boundary glyphs for accessibility.
- **GR15 / F019 — Form-dependent range bands** (H/M; lead: Zones). Refresh known bands on spec/form/spell changes through existing client adapter.
- **GR16 / F020 — Range target isolation** (H/M; lead: Estimator). Reset measurement state across GUID changes and invalid units; test reused tokens.
- **GR17 / F021 — Discontinuous movement guard** (H/M; lead: Estimator). Drop closing-speed estimates on teleport or contradictory samples.
- **GR18 / F022 — Bracket consistency diagnostics** (H/M; lead: Compat). Test monotonicity and disagreement of supported checks without probing restricted values.
- **GR19 / F212 — Optional GoodRange presence** (L/L; lead: GoodVersion). Detect supported install/version in existing integrations; read documented API only if one exists, otherwise informational.
- **GR20 / F123 — Range design mini-gallery** (M/M; lead: Tape). Compare compact tape, numeral-only and minimal tick treatments inside Studio; adopt one if useful, not three mandatory modes.

### MetaCodex 1.1.31 (data 2026-12-07) — MC01–20

**Source leads:** Core/Recommend.lua (source/mode/date/sample), Catalog.lua (single data adapter), Tree.lua (current-tree difference), List.lua (wanted vs actual), Remind.lua, Wish.lua, Guides.lua; separate MetaCodex_Data, MetaCodex_Dungeons and MetaCodex_Players TOCs.

**Existing DR owners to re-open:** Core/AbilityKnowledge, LoadoutEvolution, DuelPreparation, ClassMatchups; UI/LoadoutEvolution, PreparationUI, CombatReviewPage. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **MC01 / F023 — Evidence-stamped build references** (H/M; lead: Recommend). Display client, patch, source and observation date on any optional external build reference; no recommendations from unrelated PvE modes.
- **MC02 / F005 — Loadout goal board** (H/M; lead: List). Let players mark a few desired gear/talent changes in existing Loadout; show current versus chosen target, not a second equipment manager.
- **MC03 / F024 — Talent change map** (H/H; lead: Tree). Show added/removed ranks on a read-only visual talent comparison when supported.
- **MC04 / F124 — Build source selector** (M/H; lead: Recommend). If legitimate duel-specific sources exist, compare them without merging distinct samples or claiming best build.
- **MC05 / F025 — Sample-size honesty** (H/L; lead: Recommend). Show denominator and selection limits for any local matchup/build percentage.
- **MC06 / F026 — Unknown build facts** (H/L; lead: Catalog). Separate unavailable item/talent info from confirmed absence in Loadout.
- **MC07 / F125 — Consumable goal quantities** (M/M; lead: List). Optional player-defined desired counts vs actual bags through existing preparation rules; no automated purchasing.
- **MC08 / F126 — Pre-event supply checkpoint** (M/M; lead: Remind). Show a reminder before an accepted tournament's meeting time rather than after duel start, once per event.
- **MC09 / F127 — Alternative loadout slots** (M/M; lead: List). Allow a player to annotate up to a few acceptable alternatives instead of treating exact gear as obligatory.
- **MC10 / F128 — Build change reason** (M/L; lead: Tree). Optional personal note attached to an observed loadout change, not automated causal analysis.
- **MC11 / F129 — Build reference links** (M/L; lead: Guides). Curated links to original class resources with source names and client labels; no copied guides.
- **MC12 / F130 — Source disagreement badge** (M/M; lead: Recommend). Show two conflicting observations side by side rather than averaging incompatible build datasets.
- **MC13 / F027 — Catalog revision indicator** (H/L; lead: Catalog). Distinguish bundled knowledge version from current game version in existing diagnostics.
- **MC14 / F131 — Lazy knowledge modules** (M/H; lead: Catalog). Investigate loading large optional knowledge data only when relevant view opens; measure actual savings.
- **MC15 / F028 — Gear modification detail** (H/M; lead: Catalog). Expand enchant/gem/rune differences in current loadout view with per-client availability.
- **MC16 / F132 — Saved build goal completion** (M/M; lead: Wish). Highlight when a real snapshot meets a manually selected goal; no automatic gear changes.
- **MC17 / F029 — Goal missing-reason chips** (H/M; lead: List). Explain not owned, not observed, unsupported or differs; avoid implying bank contents known.
- **MC18 / F133 — Knowledge source inspection** (M/L; lead: Guides). Compact source-details popover for spell facts; link original references, not unlicensed data.
- **MC19 / F030 — Local build sample explorer** (H/H; lead: Recommend). Filter one's own observations by build signature, mode and date; don't suggest causation from win rate.
- **MC20 / F031 — Data freshness boundary tests** (H/M; lead: Catalog). Fixtures for outdated, missing, incompatible or malformed knowledge data; no stale recommendation silently reused.

### Outfitter 5.5.4.9 — OF01–20

**Source leads:** OutfitterOutfits.lua (slot enable/completeness), OutfitterEquipment.lua (planned changes, unique swaps, equip errors), OutfitterInventory.lua (link parsing, item cache, cooldowns), OutfitterQuickSlots.lua (legacy/commented section, inspiration only), Mainline/Compat.lua path inventory; explicit restrictive header in OutfitterOutfits.lua.

**Existing DR owners to re-open:** Core/LoadoutEvolution, CombatRecorder, DuelPreparation, DuelReadiness, Client; UI/LoadoutEvolution. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **OF01 / F006 — Personal loadout labels** (H/L; lead: Outfits). Name an observed snapshot such as anti-caster or practice; labels are personal, not objective recommendations.
- **OF02 / F134 — Slot participation mask** (M/M; lead: Outfits). Choose which slots matter to a saved comparison goal; ignored slots never count as missing.
- **OF03 / F032 — Loadout slot completeness** (H/L; lead: Outfits). Show snapshot coverage and distinguish empty slot from unreadable slot.
- **OF04 / F033 — Weapon pair comparison** (H/M; lead: Equipment). Treat main hand/offhand as a meaningful pair when comparing recorded builds.
- **OF05 / F034 — Exact item instance comparison** (H/M; lead: Inventory). Differentiate same item ID with different observed modifications from truly unchanged equipment.
- **OF06 / F035 — Duplicate-slot matching** (H/M; lead: Equipment). Match interchangeable ring/trinket positions without inventing equipment changes.
- **OF07 / F036 — Gear delta preview** (H/M; lead: Equipment). Show read-only checklist of what differs before the player manually switches equipment.
- **OF08 / F135 — Inventory location hints** (M/M; lead: Inventory). Show equipped or in accessible bags for goal items; bank/unavailable stays unknown.
- **OF09 / F037 — Missing-data refresh action** (H/M; lead: Inventory). Retry asynchronous item details only while Loadout is shown; no perpetual scanning.
- **OF10 / F038 — Trinket readiness comparison** (H/M; lead: Inventory). Distinguish item owned, equipped and readable cooldown; extend DuelReadiness only.
- **OF11 / F136 — Unique-equip explanation** (M/H; lead: Equipment). Flag a known incompatibility in a proposed manual gear goal, if API data supports it.
- **OF12 / F137 — Two-handed configuration check** (M/M; lead: Equipment). Explain why a meaningful offhand comparison is not applicable.
- **OF13 / F138 — Native equipment set reference** (M/M; lead: Outfits). Link to Blizzard's set selection where available; no custom automatic equipping.
- **OF14 / F213 — Loadout icon selection** (L/L; lead: Outfits). Use existing item icons to distinguish personal named snapshots; no new skin engine.
- **OF15 / F139 — Loadout favorites distinction** (M/M; lead: Outfits). Pin a chosen snapshot for comparison independently of favorite duel retention; bounded storage.
- **OF16 / F140 — Observed gear change timestamps** (M/H; lead: Equipment). Record only actual readable changes already captured by current owners; no combat gear automation.
- **OF17 / F141 — Pre-duel gear lock reminder** (M/L; lead: Equipment). Explain active-match equipment limitations without enforcing a new rule or blocking native actions.
- **OF18 / F142 — Partial comparison export** (M/M; lead: Outfits). Copy a small text summary of selected slots and observed changes with explicit privacy scope.
- **OF19 / F039 — Equipment operation regression fixtures** (H/M; lead: Inventory). Test duplicate IDs, empty slots, stale links and delayed inventory results against existing comparison logic.
- **OF20 / F214 — Loadout-specific integration handoff** (L/M; lead: QuickSlots). Informational Outfitter compatibility entry; any interaction requires documented API, user click and permission review.

### DeathNote 1.9.0 Forever — DN01–20

**Source leads:** Attribution.lua (Classify/Decide, recap/meter/log/suspicion tiers), Tracker.lua (TTL identity sightings), Chronicle.lua (fact-only story), Fates.lua (local cause journal), Share.lua (click-to-share plain line), Theme.lua, GrudgeCard.lua, SceneMap.lua.

**Existing DR owners to re-open:** Core/CombatReviewAnalysis, CombatRecorder, DuelDetection, Rivalries, PersonalHistory, DuelMeterResearch; UI/CombatReviewPage, HistoryRecapUI. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **DN01 / F007 — Duel evidence ladder** (H/H; lead: Attribution). Show which observed source supports a result or moment; never promote suspicion into outcome or rating proof.
- **DN02 / F040 — Unresolved ending card** (H/M; lead: Attribution). Explain observed cancel, disconnect or ambiguous result separately from defeat; link existing history context.
- **DN03 / F041 — Combat source disagreement** (H/M; lead: Attribution). Expose conflicting recorder/meter observations in review without overriding canonical result.
- **DN04 / F042 — Unattributed damage lane** (H/H; lead: Attribution). Clearly separate damage with unknown source from opponent-attributed damage.
- **DN05 / F043 — Pet source qualification** (H/H; lead: Attribution). Display observed pet ownership only when established; otherwise label pet/unknown, not opponent automatically.
- **DN06 / F143 — Environmental contribution label** (M/H; lead: Fates). If recorded reliably, show falling or other non-duel effects apart from attributed spell damage.
- **DN07 / F044 — Evidence coverage strip** (H/M; lead: Attribution). Visualize which parts of review have observations and which are missing, independent of health graph.
- **DN08 / F045 — Ending context capsule** (H/M; lead: Attribution). Compact last observed seconds of an ordinary duel on the recap card with explicit coverage.
- **DN09 / F046 — Simultaneous event ordering** (H/M; lead: Attribution). Separate events with equal timestamps; don't invent exact sequence when order is ambiguous.
- **DN10 / F047 — Late evidence annotation** (H/H; lead: Attribution). Record that supplemental evidence arrived later without silently changing settled results.
- **DN11 / F048 — Identity ambiguity test matrix** (H/M; lead: Tracker). Exercise same-name, realm/surname and recycled-unit cases in current runtime safety tests.
- **DN12 / F144 — Rivalry turning-point marker** (M/M; lead: Chronicle). Mark a genuine change from behind to tied/ahead on existing rivalry graph; no grudges or alerts.
- **DN13 / F145 — First observed encounter marker** (M/L; lead: Chronicle). Show first local observation when record history is partial; never claim first-ever meeting.
- **DN14 / F146 — Rivalry evidence glossary** (M/L; lead: Chronicle). Explain what counts toward local head-to-head and what is excluded in a single contextual panel.
- **DN15 / F215 — Optional personal duel location note** (L/M; lead: SceneMap). Attach a manually entered place to a chosen recap; no enemy location tracking/sharing.
- **DN16 / F147 — Duel story quote card** (M/M; lead: Share). Copy a factual short recap with optional anonymized opponent name, no automatic chat send.
- **DN17 / F148 — Review evidence card artwork** (M/M; lead: GrudgeCard). Small illustrated evidence seal for known/partial/unknown review, no new status owner.
- **DN18 / F049 — Localized event phrase fixtures** (H/M; lead: Attribution). Check locale-specific result parsing without copying DeathNote's phrases or using fuzzy names as identity.
- **DN19 / F050 — Transient evidence retention cap** (H/M; lead: Tracker). Evaluate strict limits/expiry for only active duel context in current recorder, not nearby-player surveillance.
- **DN20 / F051 — Source-specific diagnostic sample** (H/M; lead: Attribution). Opt-in sanitized summary of readable fields and errors from the last duel; no raw third-party data or secret values.

### Overlord 2.8.5 — OV01–20

**Source leads:** NetworkHealth.lua (rolling read-only counters), RankProof.lua (local check), LeaderboardSearch.lua (local normalized cancellable search), SyncHistoryCatchup.lua (direct paged catchup), RealmPools.lua, PersonalFeats.lua, Arena.lua, HallOfFameUI.lua, Leaderboard.lua, GroupFinderUI.lua.

**Existing DR owners to re-open:** Core/LeaderboardSync, CompetitiveIntegrity, CompetitiveStorage, SyncProtocol, TournamentRecovery, Presence; UI/CompetitiveUI, TournamentChampions, Diagnostics. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **OV01 / F008 — Leaderboard search at scale** (H/M; lead: LeaderboardSearch). Cancellable local search across cached standings with no network request per keystroke.
- **OV02 / F052 — Standings freshness stamp** (H/L; lead: SyncHistoryCatchup). Show last actual successful local merge and scope, never global real-time completeness.
- **OV03 / F053 — Local rank evidence seal** (H/H; lead: RankProof). Explain locally corroborated versus peer-reported standing; no universal verified badge.
- **OV04 / F054 — Leaderboard coverage details** (H/M; lead: SyncHistoryCatchup). Show known record/page coverage and incomplete status instead of fabricated full ranking.
- **OV05 / F055 — Catch-up budget indicator** (H/H; lead: SyncHistoryCatchup). Expose pending bounded synchronization and remaining pages in diagnostics; don't add relay engine.
- **OV06 / F056 — Recent network health** (H/M; lead: NetworkHealth). Use existing communication counters and rolling window, distinguishing local send acceptance from delivery.
- **OV07 / F057 — Population mismatch explainer** (H/L; lead: RealmPools). Explain why another observed player is not eligible for same competitive scope without sharing extra IDs.
- **OV08 / F058 — Realm rule transition guard** (H/M; lead: RealmPools). Test realm/ruleset changes and ambiguous classifications; fail closed rather than merge ladders.
- **OV09 / F059 — Leaderboard sort work budget** (H/M; lead: Leaderboard). Investigate incremental sorting only if measured expensive; preserve deterministic tie policy.
- **OV10 / F060 — Rank proof contradiction drill** (H/H; lead: RankProof). Offline fixture conflicting peer evidence, late corrections and duplicate claims; release blocker, not new scoring.
- **OV11 / F061 — Direct-peer recovery review** (H/H; lead: SyncHistoryCatchup). Compare bounded page reconciliation with our protocol; extend one owner only if demonstrated gap.
- **OV12 / F149 — Progression evidence inspector** (M/M; lead: PersonalFeats). Show local source record behind selected career milestone; don't create another achievement ledger.
- **OV13 / F150 — Tournament champion pedestal** (M/M; lead: HallOfFameUI). Original bronze portrait display emphasizing a confirmed tournament result, no invented seasonal champions.
- **OV14 / F151 — Champion archive scope filter** (M/M; lead: HallOfFameUI). Filter existing champion history by supported realm/mode/time scope; preserve empty states.
- **OV15 / F062 — Competitive record provenance tooltip** (H/M; lead: RankProof). Expose source and settlement status without dumping raw packets in normal player UI.
- **OV16 / F152 — Standings tie explanation** (M/L; lead: Leaderboard). Explain current deterministic tie policy using existing rules, no new rating formula.
- **OV17 / F153 — Personal best rank marker** (M/M; lead: PersonalFeats). Mark highest rank actually observed within retained season records; unknown earlier history explicit.
- **OV18 / F216 — Manual duel venue event** (L/H; lead: Arena). Consider host-entered venue exhibition (ordinary duels only), not arena capture or automated territory ownership; separate tournament scope approval.
- **OV19 / F154 — Roster eligibility reason** (M/M; lead: GroupFinderUI). Add specific readable eligibility reason to existing tournament controls; no new group finder.
- **OV20 / F063 — Sync pressure recovery tests** (H/H; lead: NetworkHealth). Simulate throttling, duplicate and interrupted catch-up while respecting original competition ledger.

### WarEffortScout 1.6.6 Forever — WS01–20

**Source leads:** NetLight.lua (visible-only orb), Shared/Net/Receiver.lua (message definitions/rate limits), Shared/Net/Transport.lua, Shared/Report.lua, Shared/Toast.lua, Trust.lua (local contradiction only), MapDeltas.lua (debounced class changes), ClusterList.lua, Tour.lua, Shared/Config.lua.

**Existing DR owners to re-open:** Core/Communication, Presence, SyncProtocol, Diagnostics, RuntimeSafety, TournamentLobby; UI/Notifications, AddonStatus, TournamentOrganizer, Motion. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **WS01 / F004 — Living connection orb** (H/M; lead: NetLight). Small visible-only footer light for recent confirmed addon traffic; no packets sent by the visual.
- **WS02 / F155 — Send/receive ripple language** (M/L; lead: NetLight). Different inward/outward rings on that orb for actual observed events; respect Reduce Motion.
- **WS03 / F064 — Connection light explanations** (H/L; lead: NetLight). Hover shows local availability, last reply and scope; silence never means offline.
- **WS04 / F065 — Recent traffic counters** (H/M; lead: Receiver). Sanitized rolling accepted/rejected counters inside existing Diagnostics, no traffic payload logs by default.
- **WS05 / F066 — Message contract matrix** (H/H; lead: Receiver). Audit existing protocol definitions by sender channel, size, mode and state; add fixtures only for gaps.
- **WS06 / F067 — Malformed message rejection summary** (H/M; lead: Receiver). Aggregate failure reasons locally without echoing raw strings or names.
- **WS07 / F156 — Roster delta animation** (M/M; lead: MapDeltas). Brief +/− class count on current tournament roster when real membership changes, no animation on initial load.
- **WS08 / F157 — Burst-coalesced roster deltas** (M/M; lead: MapDeltas). Combine rapid changes into one presentation event, suppress contradictory net-zero changes.
- **WS09 / F068 — Participant confirmation age** (H/M; lead: ClusterList). Show last relevant confirmed roster update, distinguishing host record from local observation.
- **WS10 / F069 — Local contradiction handling** (H/H; lead: Trust). Flag a mismatch locally and request sanctioned reconciliation; never punish peer from silence alone.
- **WS11 / F070 — Network diagnostic anonymizer** (H/M; lead: Report). Audit copyable support output for names, coordinates and raw packet leakage.
- **WS12 / F158 — Bounded diagnostic tail** (M/M; lead: Report). Keep a small sanitized event-reason tail on explicit scan; no permanent raw history.
- **WS13 / F071 — Combat-deferred social toast** (H/M; lead: Toast). Hold nonurgent tournament/social notifications through combat and revalidate on release; preserve critical duel FX.
- **WS14 / F072 — Deferred toast expiry** (H/M; lead: Toast). Drop outdated invitations and redundant notices before showing after combat.
- **WS15 / F073 — Visible-only traffic animation budget** (H/L; lead: NetLight). Assert connection visuals stop on hidden/collapsed window and logout.
- **WS16 / F159 — Roster filter hidden count** (M/L; lead: ClusterList). Tell host why visible participant list is shorter than actual eligible roster, without changing registrations.
- **WS17 / F074 — Transport restriction hints** (H/M; lead: Transport). Explain channel permission or throttling failures using actual client error where available.
- **WS18 / F075 — Mode-scope configuration fixtures** (H/M; lead: Config). Verify account, character, region and client boundaries in existing storage with isolated data.
- **WS19 / F160 — Tournament rehearsal tour** (M/M; lead: Tour). Handbook-linked isolated rehearsal of host checklist with real controls disabled, not a new tutorial engine.
- **WS20 / F076 — Receiver stress fairness** (H/H; lead: Receiver). Offline test bursts from several peers to ensure malformed traffic cannot starve legitimate session messages; do not test against public users.

### weizPVP 3.2.2.6 — WP01–20

**Source leads:** Addons/Crosshair/Crosshair.lua (hostile target plate/range), Modules/NamePlates.lua (valid token/add/remove), PlayerLists.lua (bar timeout), Database.lua (GUID/cleanup), UI/PlayerBars.lua, UI/PlayerToolTips.lua, UI/CoreFrame.lua, Modules/Zones.lua, Modules/Events.lua.

**Existing DR owners to re-open:** Core/OpponentDiscovery, DuelDetection, Client, Rivalries; UI/DuelHUD, PlayerDuelTooltip, CompetitorCards, EditMode. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **WP01 / F009 — Agreed opponent focus ring** (H/H; lead: Crosshair). Optional subtle cue attached only to agreed opponent when allowed by client; no hostile-player radar or hidden target revealing.
- **WP02 / F077 — Detached target cue fallback** (H/M; lead: Crosshair). When nameplate is not usable, retain only existing HUD identity; never fake a world position.
- **WP03 / F078 — Nameplate recycle safety** (H/M; lead: NamePlates). Verify opponent cue disappears immediately on plate removal and cannot jump to unrelated unit.
- **WP04 / F161 — Opponent focus tint** (M/M; lead: Crosshair). Color a small marker by confirmed active duel state, not hostility or guessed readiness.
- **WP05 / F079 — Opponent identity text truncation** (H/L; lead: CoreFrame). Preserve realm/surname disambiguation in compact HUD names with full hover text.
- **WP06 / F080 — Target change during duel hint** (H/M; lead: Crosshair). Optional small HUD indication that selected target differs from active opponent, with no automatic targeting.
- **WP07 / F081 — Opponent unavailable icon** (H/L; lead: NamePlates). Distinct icon for current token absent/unreadable vs known out of range.
- **WP08 / F082 — Duel-only nameplate lifecycle** (H/M; lead: Events). Attach/detach through existing duel events and permitted APIs; not a persistent background scan.
- **WP09 / F083 — Opponent token freshness** (H/M; lead: PlayerLists). Expire token-derived visual details when no longer observed, leaving known profile facts clearly historical.
- **WP10 / F084 — Profile identity lookup tests** (H/M; lead: Database). Ensure name and GUID matches don't accidentally resolve another character.
- **WP11 / F085 — Local rivalry data minimization** (H/M; lead: Database). Audit whether temporary unit fields linger outside active duel; avoid new general player database.
- **WP12 / F162 — Compact competitor bar treatment** (M/M; lead: PlayerBars). Test one-line class/name/confirmed state layout in existing tournament participant cards.
- **WP13 / F163 — Targeted roster highlight** (M/M; lead: PlayerLists). When user has a matching readable selected unit, softly highlight corresponding existing roster row, not target macro.
- **WP14 / F164 — Roster scroll anchoring** (M/M; lead: CoreFrame). Preserve selected participant position when rows update or list shrinks.
- **WP15 / F165 — Explicit opponent context menu** (M/M; lead: PlayerBars). Add only relevant existing profile/history actions to agreed opponent cue; no KOS, automatic invite or attack.
- **WP16 / F166 — Role observation label** (M/M; lead: NamePlates). If role/spec from readable current context is available, mark it as observed; unknown not inferred.
- **WP17 / F086 — Nameplate interaction pass-through** (H/H; lead: Crosshair). Test cue never captures clicks, changes protected targeting or obscures native castbars.
- **WP18 / F087 — Zone visibility edge tests** (H/M; lead: Zones). Confirm optional opponent presentation stops in unsupported instances, combat restrictions or zone transition.
- **WP19 / F167 — Tooltip compact identity** (M/L; lead: PlayerToolTips). Keep long opponent names and class indicators legible in existing player tooltip without crowding native tooltip.
- **WP20 / F168 — Crosshair integration compatibility** (M/M; lead: Crosshair). Detect weizPVP and avoid overlapping cue if safe detection exists; otherwise document manual compatibility.

### WaypointUI 1.7.6 — WY01–20

**Source leads:** Code/Waypoint/Waypoint.lua (scale, opacity, footer, beam), Waypoint_ArrivalTIme.lua, Waypoint_Director.lua (state/timers), Waypoint_Templates.lua, Code/Navigation/Navigation_WorldMap.lua (snapshot/restore), Code/SharedUtil.lua (bounds), Code/SupportedAddons/TomTom.lua, Code/Map/AutoTrackChatLinkPin.lua.

**Existing DR owners to re-open:** UI/TournamentMeetingMap, DuelBoundaryUI, TournamentJourney, EditMode, OptionsPreview; Core/DuelBoundary, Client, TournamentLobby. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **WY01 / F010 — Meeting waypoint ownership** (H/H; lead: Navigation_WorldMap). Review existing meeting map against user-owned waypoint snapshot; never clear another addon's destination.
- **WY02 / F169 — Arrival confirmation ring** (M/M; lead: Waypoint). A small celebration when reaching host-selected meeting marker if coordinate APIs actually support it.
- **WY03 / F088 — Meeting distance badge** (H/M; lead: Waypoint). Read-only distance to static meeting point with explicit unknown/cross-map states, not opponent tracking.
- **WY04 / F170 — Optional estimated arrival time** (M/H; lead: ArrivalTIme). Show estimated walking arrival only from readable same-map movement and suppress while stationary; no promised route.
- **WY05 / F089 — Arrival estimate reset** (H/M; lead: ArrivalTIme). Reset on movement discontinuity, destination change or invalid position; cover zone transitions.
- **WY06 / F171 — Meeting direction visual** (M/H; lead: Waypoint). Subtle direction chevron to static destination only if reliable position/facing APIs; no fake coordinates.
- **WY07 / F172 — Distance-adaptive marker scale** (M/M; lead: Waypoint). Keep existing map marker readable at different zoom levels without growing across unrelated pins.
- **WY08 / F173 — Marker fade edge** (M/M; lead: Waypoint). Soft fade at edge of meeting map to communicate clipped destination; don't imply exact bearing when unavailable.
- **WY09 / F174 — Host marker context icon** (M/L; lead: Waypoint_Templates). Distinct selected meeting spot vs player position vs arrival state, existing map legend only.
- **WY10 / F175 — Explicit re-center action** (M/L; lead: Navigation_WorldMap). One-click re-center on existing static meeting marker without moving the player or altering other tracking.
- **WY11 / F090 — Pin preview before commit** (H/M; lead: Navigation_WorldMap). Display selected location and map context before host confirms change; preserve cancel behavior.
- **WY12 / F091 — Map-scale safe placement** (H/M; lead: SharedUtil). Clamp map overlays and existing compass labels within their actual visible parent bounds.
- **WY13 / F092 — Waypoint conflict explanation** (H/L; lead: Navigation_WorldMap). Explain current user waypoint ownership and why DR will not replace it automatically.
- **WY14 / F176 — Meeting pin link parser review** (M/H; lead: AutoTrackChatLinkPin). Accept only explicit user-selected supported coordinate/map links; no auto-tracking chat or location broadcast.
- **WY15 / F177 — External waypoint handoff** (M/M; lead: TomTom). Optional user-click integration with documented TomTom/WaypointUI interface if available, without requiring installation.
- **WY16 / F178 — Static venue marker art** (M/M; lead: Waypoint_Templates). Original faction-neutral bronze waypoint icon with small size tests; avoid world-map skin replacement.
- **WY17 / F179 — Map marker intro motion** (M/L; lead: Waypoint). One restrained reveal on explicitly opening meeting map; no replay on refresh.
- **WY18 / F093 — Meeting map restore scenario** (H/M; lead: Navigation_WorldMap). Test close/reopen, host edit, other addon pin, map change, combat and Escape in existing owner.
- **WY19 / F094 — Movement listener sleep** (H/M; lead: Waypoint_Director). Audit whether meeting guidance only updates while needed; benchmark idle cost before changes.
- **WY20 / F180 — Meeting arrival readout** (M/H; lead: Waypoint_Director). Show local reached/not observed in existing participant journey; no remote position telemetry or proof of attendance.

### Forever Loot Sparkles 2.2.0 Forever — LS01–20

**Source leads:** ForeverLootSparkles.lua (Apply/RestoreSoftTarget/ScheduleApply, CVar resets), README.md, CHANGELOG.md, CreatorTooltip.lua (duplicate protection). Small utility; most candidates are original extensions of these limited patterns, not features of the source..

**Existing DR owners to re-open:** Core/Client, RuntimeSafety, Settings, Diagnostics; UI/Theme, Motion, Notifications, DuelistCollectionsUI, OptionsPreview. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **LS01 / F011 — Graphics reset resilience audit** (H/M; lead: Apply). Check whether existing DR textures/effects survive native graphics setting changes; don't force graphics CVars.
- **LS02 / F095 — Player graphics ownership** (H/H; lead: RestoreSoftTarget). If a future visual needs a CVar, require explicit opt-in and restore only a value still owned by DR; prefer no writes.
- **LS03 / F181 — Coalesced graphics refresh** (M/M; lead: ScheduleApply). Batch repeated visual-setting change events into one redraw if needed by existing renderer.
- **LS04 / F182 — External setting explanation** (M/L; lead: Apply). Show when a visual depends on a player-controlled graphics setting, with no automatic override.
- **LS05 / F096 — Low-graphics fallback art** (H/M; lead: Apply). Ensure key duel outcome and ready labels remain readable even without optional glow layers.
- **LS06 / F097 — Effect toggle restore test** (H/M; lead: RestoreSoftTarget). Check changing existing options never strips native Self Highlight or unrelated effects.
- **LS07 / F098 — Graphics preset regression fixture** (H/M; lead: ScheduleApply). Test event storms and unavailable CVars against existing safe adapter, without adding runtime probes by default.
- **LS08 / F183 — Restart-required clarity** (M/L; lead: CHANGELOG). If a real setting requires reload, explain it immediately and once; no fake reload requirement.
- **LS09 / F099 — Duplicate tooltip line guard** (H/M; lead: CreatorTooltip). Ensure DR's own native player tooltip contribution cannot appear twice on rebuild.
- **LS10 / F100 — Tooltip reuse identity guard** (H/M; lead: CreatorTooltip). Ensure contribution disappears when native tooltip changes to nonmatching unit.
- **LS11 / F184 — Single quiet setup path** (M/L; lead: README). Review fresh-install visual defaults so essential effects need no configuration.
- **LS12 / F185 — Subtle earned-reward sparkle** (M/M; lead: README). One short original glint over newly earned achievement/collection item; no permanent glitter.
- **LS13 / F186 — Reward sparkle acknowledgement** (M/M; lead: README). Mark visual as seen on deliberate view only; no effect on unlock itself or repeated login loop.
- **LS14 / F187 — New collection item edge twinkle** (M/M; lead: README). Optional tiny transient corner shimmer in existing collection grid, mutually exclusive with reward toast animation.
- **LS15 / F217 — Milestone ornament sparkle** (L/M; lead: README). Restrained light passing across already existing milestone emblem only on earned transition.
- **LS16 / F218 — Review bookmark glint** (L/L; lead: README). One tiny feedback sparkle on deliberate favorite toggle; use existing Motion and instant reduced-motion alternative.
- **LS17 / F101 — Hidden-effect cleanup check** (H/M; lead: ScheduleApply). Ensure sparkle textures release/hide with parent and don't animate while minimized.
- **LS18 / F188 — Single-option discoverability** (M/L; lead: README). If any new optional sparkle treatment is approved, place one master control in existing Studio/Options, not a settings submenu.
- **LS19 / F219 — Optional graphics compatibility notice** (L/M; lead: RestoreSoftTarget). Only show actual known incompatibility with other visual addons, not speculative warnings.
- **LS20 / F102 — Minimal visual dependency test** (H/M; lead: Apply). Verify textures and readable fallback without optional media or third-party addon; don't bundle source art.

### Lueur 2.2.0 — LU01–20

**Source leads:** Effects.lua (Lerp/Sized/Tint/Place, effect layers), Glow.lua (single frame, state/easing/detach/native restore), Classify.lua (category evidence), Preview.lua (3D scene, same renderer), Tracking.lua (busy/cooldown gating; do not copy switching automation), Skin.lua, Menu.lua.

**Existing DR owners to re-open:** UI/Motion, LivingSurfaces, PlayerShowcase, DuelHUD, DuelCountdown, DuelResult, VersusClash, OptionsPreview; Core/Client. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **LU01 / F002 — Duelist portrait halo depth** (H/M; lead: Effects). Original soft layers behind existing portrait with restrained foreground rim; no full-screen shader.
- **LU02 / F189 — Rank emblem perimeter light** (M/M; lead: Effects). Light traces actual emblem silhouette rather than square button edge; concept and asset budget first.
- **LU03 / F190 — Victory light falloff** (M/M; lead: Effects). Blend result glow outward with softer layered ground shade instead of harder flat plate.
- **LU04 / F191 — Defeat ember fade** (M/M; lead: Effects). Subtle desaturated fading light after result, no excessive screen obstruction.
- **LU05 / F192 — Ready-state halo transition** (M/M; lead: Glow). Ease one existing HUD state light between idle, waiting and confirmed with no readiness prediction.
- **LU06 / F103 — Detach without jump** (H/M; lead: Glow). When approved anchored effect loses parent, stop or fade only if safe, no flash at screen origin.
- **LU07 / F104 — Effect layer ownership audit** (H/M; lead: Glow). Single shared Motion owner; compare per-effect layer use and release on cancellation.
- **LU08 / F193 — Live 3D Studio stage** (M/H; lead: Preview). Investigate existing PlayerShowcase model in isolated Studio preview to show approved portrait light accurately.
- **LU09 / F194 — Preview zoom and rotate** (M/M; lead: Preview). Drag/zoom the model only in approved preview, reset camera and protect chat focus.
- **LU10 / F105 — True-size preview mode** (H/M; lead: Preview). Show real default-scale effect in existing Studio, not a stretched illustration; no second engine.
- **LU11 / F195 — Silhouette-safe halo masking** (M/H; lead: Glow). Test additive light around model without washing out face or readable names; no native unit frame masking.
- **LU12 / F196 — Contextual light palettes** (M/L; lead: Effects). Use existing semantic theme colors for duel state, not another per-effect settings catalogue.
- **LU13 / F197 — Radial countdown accent** (M/M; lead: Effects). A quiet pulse behind final countdown numeral with accurate existing timer; no change to countdown logic.
- **LU14 / F198 — Showdown round accent** (M/M; lead: Effects). Brief original ring around confirmed round score change, not a duplicate victory banner.
- **LU15 / F199 — Tournament final crown light** (M/M; lead: Effects). Controlled spotlight on real finalist/champion card, no fake tournament data in production.
- **LU16 / F200 — Hover illumination continuity** (M/M; lead: Glow). Prevent jumping brightness when pointer moves across adjacent nested controls on existing shared surface.
- **LU17 / F106 — Animation state interruption tests** (H/M; lead: Glow). Cancel during phase transitions, hidden parents, reload and combat; no orphan effect or incorrect alpha.
- **LU18 / F107 — Static reduced-motion parity** (H/M; lead: Effects). For each new approved effect ensure same meaningful state in a nonmoving, nonflashing rendering.
- **LU19 / F201 — Layered border lighting gallery** (M/M; lead: Effects). Compare two original depth treatments on real default-size screenshot; pick one style if it improves bronze identity.
- **LU20 / F108 — Preview/native ownership checks** (H/M; lead: Glow). Verify DR never hides/restores unrelated native nameplate elements for cosmetics; reject invasive techniques.

### ForeverCCG (supplied unversioned archive) — CC01–20

**Source leads:** Core/MatchRecorder.lua (last-match debug log), Resume.lua (per-character game resume), Network.lua (version/explicit chat restrictions), CollectionCode.lua, DeckCode.lua (encoding/checksum), DataStamp.lua (launch stamp), UI/TargetFX.lua (target/reveal/hit FX), QuickStart.lua, Tutorial.lua, WaitingRoom.lua, Rules.lua, Tooltips.lua; Cards/ inventory.

**Existing DR owners to re-open:** Core/DuelistCollections, AchievementShowcase, ShowdownSession, TournamentRecovery, CommunitySharing, SyncProtocol; UI/Handbook, PlayerShowcase, DuelResult, CombatReviewPage. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **CC01 / F003 — Duelist keepsake cards** (H/H; lead: Cards). Original card-format collectible cosmetic commemorating a real milestone, integrated into existing collection; no card game, random packs or trading.
- **CC02 / F202 — Featured keepsake slot** (M/M; lead: CollectionCode). One optional player-selected unlocked keepsake in existing profile showcase, not a second profile system.
- **CC03 / F203 — Card foil preview** (M/M; lead: TargetFX). Gentle original directional shine on an existing collectible preview while hovered; static Reduced Motion.
- **CC04 / F204 — Achievement card reveal** (M/M; lead: TargetFX). One restrained reveal for a genuine major unlock inside existing achievement panel, not additional popup spam.
- **CC05 / F205 — Duel result card depth** (M/M; lead: TargetFX). Original embossed edge and layered portrait treatment on current result card, no new result window.
- **CC06 / F206 — Combat review action arrow** (M/M; lead: TargetFX). Draw a short illustrative connector between observed action and selected timeline moment; no fabricated targeting or playback.
- **CC07 / F207 — Damage moment emphasis** (M/M; lead: TargetFX). Brief highlight only when user selects a recorded hit in review, never live automated combat advice.
- **CC08 / F109 — Interactive Handbook exercise** (H/M; lead: Tutorial). Let new players click through an isolated mock duel invitation and acceptance in Handbook; no gameplay or real data writes.
- **CC09 / F208 — Handbook completion feedback** (M/L; lead: QuickStart). A final optional self-check confirms player explored lesson, not proof of actual game skill.
- **CC10 / F110 — Handbook real control demonstration** (H/M; lead: QuickStart). Show actual existing controls in safe isolated preview rather than fictional UI; no duplicate tutorial flow.
- **CC11 / F111 — Rules example tiles** (H/M; lead: Rules). Short interactive examples of ranked eligibility, unknown result and tournament constraints inside current Handbook.
- **CC12 / F220 — Collection code preview** (L/H; lead: CollectionCode). Explore compact user-initiated export of chosen unlocked cosmetic IDs only; checksum is error detection, not ownership proof.
- **CC13 / F209 — Safe code import inspector** (M/H; lead: DeckCode). Preview recognized cosmetic configuration values before applying; never grant achievements or alter rating from imported data.
- **CC14 / F210 — Shared loadout code research** (M/H; lead: DeckCode). Read-only portable representation of manually chosen build goal if client/format permits; no automatic equip or talent change.
- **CC15 / F112 — Protocol compatibility explanation** (H/M; lead: Network). Show why two reported versions cannot exchange a particular feature, not just blanket outdated label.
- **CC16 / F113 — Interrupted Showdown recovery view** (H/H; lead: Resume). Show existing session checkpoint and explicit unresolved state after reload; cannot resume native duel or infer result.
- **CC17 / F114 — Last-match support snapshot** (H/M; lead: MatchRecorder). Explicit sanitized bounded support snapshot from existing diagnostics; no raw messages or hidden debug UI in release.
- **CC18 / F115 — Release/test provenance stamp** (H/H; lead: DataStamp). Strengthen isolated fixture vs production record distinction; preserve legitimate player records and never wipe automatically.
- **CC19 / F116 — Session invitation freshness** (H/M; lead: WaitingRoom). Expire stale accepted/declined UI from actual session state; no global waiting-room discovery system.
- **CC20 / F211 — Unseen cosmetic preview gallery** (M/M; lead: Cards). Read-only previews of locked keepsakes with actual unlock requirements and no fabricated rewards; optional if first card idea approved.

## Dependencies and closure

- GR range candidates depend on observed readable client measurements; do not combine bracket inference with boundary geometry as if identical. GR09–10/11 require recording policy and client feasibility; no new collector approval implied.
- MC source recommendation features require real duel-specific, licensed data; no source means no recommendation. OF manual goal and snapshot candidates use the same Loadout owner and must not silently equip. MC02/OF01 may share one annotation model if approved.
- DN evidence features use the existing recorder/result owner; S24 and current rating evidence rules take precedence. No raw death attribution fallback can decide an ordinary duel by itself.
- OV and WS protocol/health candidates must share counters and current owners. OV rank seal and catch-up are tied to existing open integrity gates; WS ripple/light must not generate traffic.
- WP opponent marker depends on permitted nameplate APIs, user choice and real agreed identity. WY meeting guidance extends existing H14 and H14.1 only; no tracking other participants. If no permissible API, skip.
- LS cosmetic glints and LU effects share Motion/Studio and current notification priority; approve individual placement and intensity before implementing, don't add duplicate settings or always-on renderers.
- CC01 is prerequisite for new keepsake-specific entries CC02/03/04/20 only where existing collection cannot supply the same concept. CC13 and CC14 require explicit sharing/import policy and cannot grant ownership or change combat state. CC16 cannot restore native duel gameplay, only known addon state and unresolved markers.
- After last candidate: close/record decisions, remove temporary samples, reconcile release register and prior roadmap unresolved items; freeze feature expansion, profile idle/active performance and polish consistency; then exact-build solo and multi-account verification, compatibility, licensing, package sanity and explicit release approval. No public release date inferred.

## Decision log

2026-12-07 — Queue established; all candidates UNDECIDED. No implementation or tests performed.

2026-12-07 — Owner requested addon-by-addon progression to minimize reuploads and full player-facing explanations for every candidate. Reorganized the existing 220 candidates without changing their titles, original IDs, priority or decision; added the required discussion format and archive-specific handoff instructions. No new archive inspection or code changes were performed for this documentation-only reordering.

2026-12-07 — GR01 explicitly authorized: regular Duel Widget, one Options toggle on by default. Keep GR01 as resume pointer until visual/client verification or owner acceptance; GR02 follows. Future candidate explanations should be short (what, reference, existing overlap, benefit, limitations, recommendation). Reopened Polestar Nav/Arrow.lua 1415–1475 and Core/Compat.lua; GoodRange GoodRange.lua 79–307, Compat.lua 26–100, Estimator.lua 37–85; EllesmereUI_Range.lua 272–357; compared current DR boundary, detector, HUD, settings and runtime safety. Independent spell-only implementation, no protected item probes, no minimum-range spells, no speed/position prediction, local outdoor target GUID only, estimated one-/two-sided ranges, unavailable on contradictory or unreadable checks. Existing 0.25-second HUD cadence, no new timers or network; existing widget preview supplies explicitly simulated data only. Placed below existing primary controls and preparation to avoid shifting their anchors. Source and offline fixture committed together; no live tests or automated pass claimed. See release verification GR01.

2026-12-07 — Owner requires test route for each update and removal of temporary samples/commands after acceptance. GR01 uses `/duels gr01 preview` (repeat to exit; visible unfolded regular widget, idle, out of combat). Existing isolated HUD renderer, simulated 15–20 yd; no new preview provider or real record writes. Remove GR01 command and temporary range sample after approval, retain offline fixture. First GR01 run 47871844700: range evidence fixture passed; overall preflight 52/53, Python 370/372 (manifest mismatch and HUD layout signature assertion). Regenerated exact manifest digest from failure output, updated structural assertion for actual changed signature and added preview command mock checks. New matching-commit verification pending. Polestar Options/UI/Preview.lua and GoodRange Tape.lua reopened for isolated preview/unknown-state behavior. No live verification.

2026-12-07 — GR01 user screenshot confirms the initial strip displays a real pre-duel one-sided estimate; user requests visual improvement and more responsive live updates, accepts approximate range instead of fake precision, explicitly authorizes polish. Follow-up preview commit cafbef74ad87e952738d82f8b2ba086eb68fa598 passed workflow 47872652855. Reopened Polestar Nav/Arrow.lua 33–65, 1415–1475 (visible-only sampling, update only changes), GoodRange Tape.lua 1–19, 388–435 (unavailable state and unchanged draw avoidance), GoodRange.lua 756–783 (bounded sampling); independently authored recessed bronze strip with bright caps for known bounds, dim open-ended interval, cleaner labels and 0.125-second visible range cadence within existing HUD driver; timer and challenge remain at 0.25 seconds. Temporary /duels gr01 preview cycles four clearly labeled simulated states; no writes or gameplay actions. Scope unchanged: no exact distance claim, no new range APIs, tape, prediction or peer messaging. Keep GR01 active until owner approval and cleanup. New automated and live evidence pending.

2026-12-07 — Owner scrapped GR01 in full after finding the approximate opponent distance unhelpful. Last polish commit 8464d76d87bc043943fc2da375020963c164638d passed workflow 47873635767; automated success does not override the product decision. Restore exact pre-GR01 runtime, manifest, TOC, settings, Options, HUD, command registry and tests from 3f3f41cdbffce080f207ccb7ff69564c7521e6ff; delete new range modules and their now-obsolete fixture. No destructive SavedVariables cleanup; old preference if present has no reader or writer in the removed feature. Prior native challenge check and Boundary Assistant unchanged. All 12 non-document deltas examined; no unrelated commits in rollback range. Reference re-opened: Polestar Core/Compat.lua 1–30 and Nav/Arrow.lua 1415–1475; GoodRange Tape.lua 1–19, 284–315, 388–435 and Estimator.lua 1–24, 51–68. GR02 is a more elaborate display of the same approximate distance; recommend skipping unless owner identifies distinct value. No GR02 implementation or decision authorized. Test naturally for directly visible changes; don't add commands for their own sake. Matching rollback CI and in-game smoke test pending.

2026-12-07 — Owner skipped GR02 (same approximate distance information as scrapped GR01). No runtime change. Next GR03; evaluate overlap rather than resurrecting GR01.

2026-12-07 — Owner skipped GR03. No runtime change. Next GR04; do not reintroduce scrapped GR01 by default.

2026-12-07 — Owner skipped GR04 and all remaining GoodRange candidates GR05–GR20, closing the entire reference section. GR01 remains SCRAPPED (removed), GR02–GR20 SKIP. No runtime change or revival of range-estimation features. Resume at MC01; review MetaCodex with Polestar first, and request only active reference if inaccessible.

2026-12-07 — Owner skipped MC01. No runtime change. Next MC02.

2026-12-07 — Owner skipped MC02. No runtime change. Next MC03.

2026-12-07 — Owner skipped entire remaining MetaCodex section MC03–MC20. MC01–MC20 SKIP. No runtime change; resume OF01 (Outfitter). Keep loadout review focused on dueling, not generic gear management or build recommendation systems.

2026-12-07 — Owner skipped OF01. No runtime change. Next OF02.

2026-12-07 — Owner skipped OF02. No runtime change. Next OF03.

2026-12-07 — Owner skipped OF03. No runtime change. Next OF04.

2026-12-07 — Owner skipped OF04. No runtime change. Next OF05.
