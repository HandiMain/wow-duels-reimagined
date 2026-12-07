# Duels Reimagined — Final inspiration roadmap (11 addons)

Established 2026-12-07. **220 candidates, exactly 20 per new reference. IDEA / UNDECIDED, not build authorization.** Owner requested the last brainstorming queue before refinement and full-release preparation. This is a separate discussion record, not a replacement for existing roadmaps or release evidence. No runtime, asset, version, manifest or main-branch change.

## Resume here

- Next candidate: **F001 / GR01 — Range confidence strip**. Discuss, improve, skip or explicitly authorize; never implement merely because it appears here.
- Use the global F number in sequence. Source IDs remain stable. Record DECISION (SKIP / SCRAP / DEFER / CONCEPT APPROVED / BUILD AUTHORIZED), status and evidence in the candidate row or an appended decision log, then advance the pointer. Never renumber or silently delete skipped candidates. Cross-dependent ideas are independent decisions; if parent skipped, dependent candidates need reconsideration, not automatic activation.
- Priority is potential player value, not release requirement. H/M/L = high/medium/low potential; second letter = estimated complexity. First 11 are a varied opening pass; remaining rows ordered high then medium then low potential, source order within each band. Release blockers override this queue. No promise to build all 220; tiny/similar candidates may be discussed together only with owner approval. If another roadmap already contains equivalent work, skip or explicitly extend it; do not revive prior skips under a renamed feature.
- Before each meaningful design or implementation: reopen relevant Polestar first, then originating source and other available standing references; inspect actual DR owner/callers and client APIs. Discuss purpose, UI, interaction, empty/error, options, limitations, exclusions, dependencies and short tests. Major UI: realistic in-game concept, approval, then separate build authorization. Record actual automated/solo/multiplayer evidence; two regression-producing fixes trigger stop/re-audit. No changes without owner authorization. Follow existing [release register](RELEASE_VERIFICATION.md), [BurstFX/Horizon](BURSTFX_HORIZON_ROADMAP.md), [Social Diary](SOCIAL_DIARY_ROADMAP.md). December 15 private two-account verification remains separate.

## Baseline and survey evidence

- DR: develop recursive tree SHA `9c63f20bdbe81fa3b74b98938fd9b5a321159881` (tree, not commit). Fetched active TOC, source of Core/CombatRecorder.lua, CombatReviewAnalysis.lua, LoadoutEvolution.lua, DuelBoundary.lua, DuelReadiness.lua, Communication.lua, OpponentDiscovery.lua, LeaderboardSync.lua, TournamentRecovery.lua, AchievementShowcase.lua, DuelistCollections.lua and UI/Motion.lua, LivingSurfaces.lua, TournamentMeetingMap.lua, OptionsPreview.lua, PlayerShowcase.lua, HistoryScroll.lua, Tooltips.lua. Survey of file contents/function surfaces, not exhaustive line-by-line code correctness audit. Read earlier roadmap indexes, Addon Status and release register. Existing source owners include competitive consent/ledger/scope/leaderboard, local duel recording, dual review and burst metrics, loadout evolution, profile collections and achievement showcase, rivalries, objectives, tournament organizer/player/lobby/recovery/meeting map, War Games, Studio, Handbook, centralized motion/notifications, settings, diagnostics and capability gating. Extend those owners rather than duplicate. Presence is confirmed response, not absence proof. Existing competitive evidence, retention, late conflict handling, client compatibility and matching-build release checks remain open according to the register; no live tests run here.
- Polestar 0.4.4.1 primary: inspected Core/Profiles.lua (scope, data ownership), Core/Perf.lua (opt-in probe, off after reload), Core/Compat.lua (guarded client functions), Core/Search.lua (bounded results), UI/Toasts.lua (style/stack), UI/JourneyPanel.lua (route context), Nav/Arrow.lua (distance/arrival fade), Maps/RouteSparkle.lua (pure geometry), Gear/Gear.lua and Gear/Tooltip.lua (unknown vs readable gear), Theme/Widgets.lua (shared theme/refresh). Follow its one-owner, bounded work, availability-aware behavior; do not copy full systems.
- EllesmereUI 9.9.6: inspected shared Glows, ClientGate, VisibilityRules, StyleCards and Range source surfaces; current ClientGate explicitly targets Midnight 12.1+ and guards destructive migrations; do not assume Forever compatibility. Prefer shared rendering and guarded visibility.
- All eleven new ZIPs were opened and Lua inventories/function surfaces surveyed; selected relevant files, headers/comments and function names examined. See per-source leads below. This is an inspiration survey, not full source/asset/license or API correctness audit. No external addons installed or executed. Most entries are independently proposed DR adaptations/extensions rather than claims the reference implements the exact feature. No code/assets copied. Outfitter and ForeverCCG contain restrictive copyright notices; owner permission to learn is not blanket redistribution clearance. Review actual license/asset terms and record provenance before any adaptation. Other previously supplied addons (e.g. Social Diary) were not reopened in this session; reopen when available before relevant work.
- Client gates: Forever and Retail separately; no bypass of secret values, combat restrictions, user input requirements, chat rate limits, secure frames or privacy. No surveillance, KOS/bounties, automatic combat or equipment actions, automatic targeting, global authoritative rank claims, fabricated results, PvE build advice passed off as dueling advice, or new public position tracking. No expansion of production data collection merely for a visual. For references with tiny scope, candidate ideas are intentionally smaller and more speculative. H/H is a research gate, not a promise of feasible implementation.
- Default verification for any accepted item: pure fixture or applicable regression tests, exact-commit automated checks, actual in-game layout/visibility/input tests on affected clients, plus real peers for peer-dependent claims. Unknown data remains unknown; no simulation persisted as real. Respect Reduce Motion and shared Options; no new permanent drivers if event-driven work is sufficient.

## Global discussion order

| Order | Source ID | Candidate | Potential / complexity | Decision |
|---|---|---|---|---|
| F001 | GR01 | Range confidence strip | H/M | UNDECIDED |
| F002 | LU01 | Duelist portrait halo depth | H/M | UNDECIDED |
| F003 | CC01 | Duelist keepsake cards | H/H | UNDECIDED |
| F004 | WS01 | Living connection orb | H/M | UNDECIDED |
| F005 | MC02 | Loadout goal board | H/M | UNDECIDED |
| F006 | OF01 | Personal loadout labels | H/L | UNDECIDED |
| F007 | DN01 | Duel evidence ladder | H/H | UNDECIDED |
| F008 | OV01 | Leaderboard search at scale | H/M | UNDECIDED |
| F009 | WP01 | Agreed opponent focus ring | H/H | UNDECIDED |
| F010 | WY01 | Meeting waypoint ownership | H/H | UNDECIDED |
| F011 | LS01 | Graphics reset resilience audit | H/M | UNDECIDED |
| F012 | GR02 | Duel range tape | H/M | UNDECIDED |
| F013 | GR04 | Ability range zones | H/M | UNDECIDED |
| F014 | GR05 | Range freshness fade | H/L | UNDECIDED |
| F015 | GR07 | Range source tooltip | H/L | UNDECIDED |
| F016 | GR09 | Range review lane | H/H | UNDECIDED |
| F017 | GR11 | Range uptime summary | H/H | UNDECIDED |
| F018 | GR14 | Non-color distance patterns | H/L | UNDECIDED |
| F019 | GR15 | Form-dependent range bands | H/M | UNDECIDED |
| F020 | GR16 | Range target isolation | H/M | UNDECIDED |
| F021 | GR17 | Discontinuous movement guard | H/M | UNDECIDED |
| F022 | GR18 | Bracket consistency diagnostics | H/M | UNDECIDED |
| F023 | MC01 | Evidence-stamped build references | H/M | UNDECIDED |
| F024 | MC03 | Talent change map | H/H | UNDECIDED |
| F025 | MC05 | Sample-size honesty | H/L | UNDECIDED |
| F026 | MC06 | Unknown build facts | H/L | UNDECIDED |
| F027 | MC13 | Catalog revision indicator | H/L | UNDECIDED |
| F028 | MC15 | Gear modification detail | H/M | UNDECIDED |
| F029 | MC17 | Goal missing-reason chips | H/M | UNDECIDED |
| F030 | MC19 | Local build sample explorer | H/H | UNDECIDED |
| F031 | MC20 | Data freshness boundary tests | H/M | UNDECIDED |
| F032 | OF03 | Loadout slot completeness | H/L | UNDECIDED |
| F033 | OF04 | Weapon pair comparison | H/M | UNDECIDED |
| F034 | OF05 | Exact item instance comparison | H/M | UNDECIDED |
| F035 | OF06 | Duplicate-slot matching | H/M | UNDECIDED |
| F036 | OF07 | Gear delta preview | H/M | UNDECIDED |
| F037 | OF09 | Missing-data refresh action | H/M | UNDECIDED |
| F038 | OF10 | Trinket readiness comparison | H/M | UNDECIDED |
| F039 | OF19 | Equipment operation regression fixtures | H/M | UNDECIDED |
| F040 | DN02 | Unresolved ending card | H/M | UNDECIDED |
| F041 | DN03 | Combat source disagreement | H/M | UNDECIDED |
| F042 | DN04 | Unattributed damage lane | H/H | UNDECIDED |
| F043 | DN05 | Pet source qualification | H/H | UNDECIDED |
| F044 | DN07 | Evidence coverage strip | H/M | UNDECIDED |
| F045 | DN08 | Ending context capsule | H/M | UNDECIDED |
| F046 | DN09 | Simultaneous event ordering | H/M | UNDECIDED |
| F047 | DN10 | Late evidence annotation | H/H | UNDECIDED |
| F048 | DN11 | Identity ambiguity test matrix | H/M | UNDECIDED |
| F049 | DN18 | Localized event phrase fixtures | H/M | UNDECIDED |
| F050 | DN19 | Transient evidence retention cap | H/M | UNDECIDED |
| F051 | DN20 | Source-specific diagnostic sample | H/M | UNDECIDED |
| F052 | OV02 | Standings freshness stamp | H/L | UNDECIDED |
| F053 | OV03 | Local rank evidence seal | H/H | UNDECIDED |
| F054 | OV04 | Leaderboard coverage details | H/M | UNDECIDED |
| F055 | OV05 | Catch-up budget indicator | H/H | UNDECIDED |
| F056 | OV06 | Recent network health | H/M | UNDECIDED |
| F057 | OV07 | Population mismatch explainer | H/L | UNDECIDED |
| F058 | OV08 | Realm rule transition guard | H/M | UNDECIDED |
| F059 | OV09 | Leaderboard sort work budget | H/M | UNDECIDED |
| F060 | OV10 | Rank proof contradiction drill | H/H | UNDECIDED |
| F061 | OV11 | Direct-peer recovery review | H/H | UNDECIDED |
| F062 | OV15 | Competitive record provenance tooltip | H/M | UNDECIDED |
| F063 | OV20 | Sync pressure recovery tests | H/H | UNDECIDED |
| F064 | WS03 | Connection light explanations | H/L | UNDECIDED |
| F065 | WS04 | Recent traffic counters | H/M | UNDECIDED |
| F066 | WS05 | Message contract matrix | H/H | UNDECIDED |
| F067 | WS06 | Malformed message rejection summary | H/M | UNDECIDED |
| F068 | WS09 | Participant confirmation age | H/M | UNDECIDED |
| F069 | WS10 | Local contradiction handling | H/H | UNDECIDED |
| F070 | WS11 | Network diagnostic anonymizer | H/M | UNDECIDED |
| F071 | WS13 | Combat-deferred social toast | H/M | UNDECIDED |
| F072 | WS14 | Deferred toast expiry | H/M | UNDECIDED |
| F073 | WS15 | Visible-only traffic animation budget | H/L | UNDECIDED |
| F074 | WS17 | Transport restriction hints | H/M | UNDECIDED |
| F075 | WS18 | Mode-scope configuration fixtures | H/M | UNDECIDED |
| F076 | WS20 | Receiver stress fairness | H/H | UNDECIDED |
| F077 | WP02 | Detached target cue fallback | H/M | UNDECIDED |
| F078 | WP03 | Nameplate recycle safety | H/M | UNDECIDED |
| F079 | WP05 | Opponent identity text truncation | H/L | UNDECIDED |
| F080 | WP06 | Target change during duel hint | H/M | UNDECIDED |
| F081 | WP07 | Opponent unavailable icon | H/L | UNDECIDED |
| F082 | WP08 | Duel-only nameplate lifecycle | H/M | UNDECIDED |
| F083 | WP09 | Opponent token freshness | H/M | UNDECIDED |
| F084 | WP10 | Profile identity lookup tests | H/M | UNDECIDED |
| F085 | WP11 | Local rivalry data minimization | H/M | UNDECIDED |
| F086 | WP17 | Nameplate interaction pass-through | H/H | UNDECIDED |
| F087 | WP18 | Zone visibility edge tests | H/M | UNDECIDED |
| F088 | WY03 | Meeting distance badge | H/M | UNDECIDED |
| F089 | WY05 | Arrival estimate reset | H/M | UNDECIDED |
| F090 | WY11 | Pin preview before commit | H/M | UNDECIDED |
| F091 | WY12 | Map-scale safe placement | H/M | UNDECIDED |
| F092 | WY13 | Waypoint conflict explanation | H/L | UNDECIDED |
| F093 | WY18 | Meeting map restore scenario | H/M | UNDECIDED |
| F094 | WY19 | Movement listener sleep | H/M | UNDECIDED |
| F095 | LS02 | Player graphics ownership | H/H | UNDECIDED |
| F096 | LS05 | Low-graphics fallback art | H/M | UNDECIDED |
| F097 | LS06 | Effect toggle restore test | H/M | UNDECIDED |
| F098 | LS07 | Graphics preset regression fixture | H/M | UNDECIDED |
| F099 | LS09 | Duplicate tooltip line guard | H/M | UNDECIDED |
| F100 | LS10 | Tooltip reuse identity guard | H/M | UNDECIDED |
| F101 | LS17 | Hidden-effect cleanup check | H/M | UNDECIDED |
| F102 | LS20 | Minimal visual dependency test | H/M | UNDECIDED |
| F103 | LU06 | Detach without jump | H/M | UNDECIDED |
| F104 | LU07 | Effect layer ownership audit | H/M | UNDECIDED |
| F105 | LU10 | True-size preview mode | H/M | UNDECIDED |
| F106 | LU17 | Animation state interruption tests | H/M | UNDECIDED |
| F107 | LU18 | Static reduced-motion parity | H/M | UNDECIDED |
| F108 | LU20 | Preview/native ownership checks | H/M | UNDECIDED |
| F109 | CC08 | Interactive Handbook exercise | H/M | UNDECIDED |
| F110 | CC10 | Handbook real control demonstration | H/M | UNDECIDED |
| F111 | CC11 | Rules example tiles | H/M | UNDECIDED |
| F112 | CC15 | Protocol compatibility explanation | H/M | UNDECIDED |
| F113 | CC16 | Interrupted Showdown recovery view | H/H | UNDECIDED |
| F114 | CC17 | Last-match support snapshot | H/M | UNDECIDED |
| F115 | CC18 | Release/test provenance stamp | H/H | UNDECIDED |
| F116 | CC19 | Session invitation freshness | H/M | UNDECIDED |
| F117 | GR03 | Range edge transitions | M/M | UNDECIDED |
| F118 | GR06 | Minimum range warning | M/M | UNDECIDED |
| F119 | GR08 | Distance trend indicator | M/M | UNDECIDED |
| F120 | GR10 | Range transition bookmarks | M/M | UNDECIDED |
| F121 | GR12 | Range calibration rehearsal | M/L | UNDECIDED |
| F122 | GR13 | Adaptive ruler tick density | M/L | UNDECIDED |
| F123 | GR20 | Range design mini-gallery | M/M | UNDECIDED |
| F124 | MC04 | Build source selector | M/H | UNDECIDED |
| F125 | MC07 | Consumable goal quantities | M/M | UNDECIDED |
| F126 | MC08 | Pre-event supply checkpoint | M/M | UNDECIDED |
| F127 | MC09 | Alternative loadout slots | M/M | UNDECIDED |
| F128 | MC10 | Build change reason | M/L | UNDECIDED |
| F129 | MC11 | Build reference links | M/L | UNDECIDED |
| F130 | MC12 | Source disagreement badge | M/M | UNDECIDED |
| F131 | MC14 | Lazy knowledge modules | M/H | UNDECIDED |
| F132 | MC16 | Saved build goal completion | M/M | UNDECIDED |
| F133 | MC18 | Knowledge source inspection | M/L | UNDECIDED |
| F134 | OF02 | Slot participation mask | M/M | UNDECIDED |
| F135 | OF08 | Inventory location hints | M/M | UNDECIDED |
| F136 | OF11 | Unique-equip explanation | M/H | UNDECIDED |
| F137 | OF12 | Two-handed configuration check | M/M | UNDECIDED |
| F138 | OF13 | Native equipment set reference | M/M | UNDECIDED |
| F139 | OF15 | Loadout favorites distinction | M/M | UNDECIDED |
| F140 | OF16 | Observed gear change timestamps | M/H | UNDECIDED |
| F141 | OF17 | Pre-duel gear lock reminder | M/L | UNDECIDED |
| F142 | OF18 | Partial comparison export | M/M | UNDECIDED |
| F143 | DN06 | Environmental contribution label | M/H | UNDECIDED |
| F144 | DN12 | Rivalry turning-point marker | M/M | UNDECIDED |
| F145 | DN13 | First observed encounter marker | M/L | UNDECIDED |
| F146 | DN14 | Rivalry evidence glossary | M/L | UNDECIDED |
| F147 | DN16 | Duel story quote card | M/M | UNDECIDED |
| F148 | DN17 | Review evidence card artwork | M/M | UNDECIDED |
| F149 | OV12 | Progression evidence inspector | M/M | UNDECIDED |
| F150 | OV13 | Tournament champion pedestal | M/M | UNDECIDED |
| F151 | OV14 | Champion archive scope filter | M/M | UNDECIDED |
| F152 | OV16 | Standings tie explanation | M/L | UNDECIDED |
| F153 | OV17 | Personal best rank marker | M/M | UNDECIDED |
| F154 | OV19 | Roster eligibility reason | M/M | UNDECIDED |
| F155 | WS02 | Send/receive ripple language | M/L | UNDECIDED |
| F156 | WS07 | Roster delta animation | M/M | UNDECIDED |
| F157 | WS08 | Burst-coalesced roster deltas | M/M | UNDECIDED |
| F158 | WS12 | Bounded diagnostic tail | M/M | UNDECIDED |
| F159 | WS16 | Roster filter hidden count | M/L | UNDECIDED |
| F160 | WS19 | Tournament rehearsal tour | M/M | UNDECIDED |
| F161 | WP04 | Opponent focus tint | M/M | UNDECIDED |
| F162 | WP12 | Compact competitor bar treatment | M/M | UNDECIDED |
| F163 | WP13 | Targeted roster highlight | M/M | UNDECIDED |
| F164 | WP14 | Roster scroll anchoring | M/M | UNDECIDED |
| F165 | WP15 | Explicit opponent context menu | M/M | UNDECIDED |
| F166 | WP16 | Role observation label | M/M | UNDECIDED |
| F167 | WP19 | Tooltip compact identity | M/L | UNDECIDED |
| F168 | WP20 | Crosshair integration compatibility | M/M | UNDECIDED |
| F169 | WY02 | Arrival confirmation ring | M/M | UNDECIDED |
| F170 | WY04 | Optional estimated arrival time | M/H | UNDECIDED |
| F171 | WY06 | Meeting direction visual | M/H | UNDECIDED |
| F172 | WY07 | Distance-adaptive marker scale | M/M | UNDECIDED |
| F173 | WY08 | Marker fade edge | M/M | UNDECIDED |
| F174 | WY09 | Host marker context icon | M/L | UNDECIDED |
| F175 | WY10 | Explicit re-center action | M/L | UNDECIDED |
| F176 | WY14 | Meeting pin link parser review | M/H | UNDECIDED |
| F177 | WY15 | External waypoint handoff | M/M | UNDECIDED |
| F178 | WY16 | Static venue marker art | M/M | UNDECIDED |
| F179 | WY17 | Map marker intro motion | M/L | UNDECIDED |
| F180 | WY20 | Meeting arrival readout | M/H | UNDECIDED |
| F181 | LS03 | Coalesced graphics refresh | M/M | UNDECIDED |
| F182 | LS04 | External setting explanation | M/L | UNDECIDED |
| F183 | LS08 | Restart-required clarity | M/L | UNDECIDED |
| F184 | LS11 | Single quiet setup path | M/L | UNDECIDED |
| F185 | LS12 | Subtle earned-reward sparkle | M/M | UNDECIDED |
| F186 | LS13 | Reward sparkle acknowledgement | M/M | UNDECIDED |
| F187 | LS14 | New collection item edge twinkle | M/M | UNDECIDED |
| F188 | LS18 | Single-option discoverability | M/L | UNDECIDED |
| F189 | LU02 | Rank emblem perimeter light | M/M | UNDECIDED |
| F190 | LU03 | Victory light falloff | M/M | UNDECIDED |
| F191 | LU04 | Defeat ember fade | M/M | UNDECIDED |
| F192 | LU05 | Ready-state halo transition | M/M | UNDECIDED |
| F193 | LU08 | Live 3D Studio stage | M/H | UNDECIDED |
| F194 | LU09 | Preview zoom and rotate | M/M | UNDECIDED |
| F195 | LU11 | Silhouette-safe halo masking | M/H | UNDECIDED |
| F196 | LU12 | Contextual light palettes | M/L | UNDECIDED |
| F197 | LU13 | Radial countdown accent | M/M | UNDECIDED |
| F198 | LU14 | Showdown round accent | M/M | UNDECIDED |
| F199 | LU15 | Tournament final crown light | M/M | UNDECIDED |
| F200 | LU16 | Hover illumination continuity | M/M | UNDECIDED |
| F201 | LU19 | Layered border lighting gallery | M/M | UNDECIDED |
| F202 | CC02 | Featured keepsake slot | M/M | UNDECIDED |
| F203 | CC03 | Card foil preview | M/M | UNDECIDED |
| F204 | CC04 | Achievement card reveal | M/M | UNDECIDED |
| F205 | CC05 | Duel result card depth | M/M | UNDECIDED |
| F206 | CC06 | Combat review action arrow | M/M | UNDECIDED |
| F207 | CC07 | Damage moment emphasis | M/M | UNDECIDED |
| F208 | CC09 | Handbook completion feedback | M/L | UNDECIDED |
| F209 | CC13 | Safe code import inspector | M/H | UNDECIDED |
| F210 | CC14 | Shared loadout code research | M/H | UNDECIDED |
| F211 | CC20 | Unseen cosmetic preview gallery | M/M | UNDECIDED |
| F212 | GR19 | Optional GoodRange presence | L/L | UNDECIDED |
| F213 | OF14 | Loadout icon selection | L/L | UNDECIDED |
| F214 | OF20 | Loadout-specific integration handoff | L/M | UNDECIDED |
| F215 | DN15 | Optional personal duel location note | L/M | UNDECIDED |
| F216 | OV18 | Manual duel venue event | L/H | UNDECIDED |
| F217 | LS15 | Milestone ornament sparkle | L/M | UNDECIDED |
| F218 | LS16 | Review bookmark glint | L/L | UNDECIDED |
| F219 | LS19 | Optional graphics compatibility notice | L/M | UNDECIDED |
| F220 | CC12 | Collection code preview | L/H | UNDECIDED |

## Candidate details by source

### GoodRange 0.12.0 — GR01–20

**Source leads:** Estimator.lua (update/solve/record; bracket vs estimate), Zones.lua (build/partition/widen), Tape.lua (New/Draw/SetNoData), Compat.lua (spell/item APIs), GoodRange.lua, GoodVersion.lua.

**Existing DR owners to re-open:** Core/DuelBoundary, DuelReadiness, Client; UI/DuelBoundaryUI, DuelHUD, OptionsPreview. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F001 / GR01 — Range confidence strip** (H/M; lead: Estimator). Show observed distance interval instead of a deceptively exact number; separate duel-flag distance from opponent range.
- **F012 / GR02 — Duel range tape** (H/M; lead: Tape). Optional compact sliding ruler beside existing compass, with an uncertainty band and gold needle; concept first.
- **F117 / GR03 — Range edge transitions** (M/M; lead: Estimator). Show entering/leaving a reliably observed range bracket without implying a spell will land.
- **F013 / GR04 — Ability range zones** (H/M; lead: Zones). Label known melee and selected class ability bands from supported APIs, not generic guessed yards.
- **F014 / GR05 — Range freshness fade** (H/L; lead: Tape). Dim stale measurements and show Unknown immediately on target loss.
- **F118 / GR06 — Minimum range warning** (M/M; lead: Zones). For relevant known abilities, distinguish too close from too far; unknown remains unknown.
- **F015 / GR07 — Range source tooltip** (H/L; lead: Compat). Explain whether current value is direct, bracketed, estimated or unavailable.
- **F119 / GR08 — Distance trend indicator** (M/M; lead: Estimator). Small approaching/separating chevron only when successive readable observations support it.
- **F016 / GR09 — Range review lane** (H/H; lead: Estimator). Post-duel interval history if lawful readable samples exist; gaps visible, no new combat collector.
- **F120 / GR10 — Range transition bookmarks** (M/M; lead: Estimator). Mark confirmed bracket changes in review without interpreting them as missed casts.
- **F017 / GR11 — Range uptime summary** (H/H; lead: Zones). Time in observed selected ability band, with coverage percentage; never count unknown time as out of range.
- **F121 / GR12 — Range calibration rehearsal** (M/L; lead: Tape). Studio shows explicitly simulated near/far/unknown cases; no real duel state writes.
- **F122 / GR13 — Adaptive ruler tick density** (M/L; lead: Tape). Reduce graduations automatically when existing boundary UI shrinks.
- **F018 / GR14 — Non-color distance patterns** (H/L; lead: Tape). Use dotted uncertainty and distinct boundary glyphs for accessibility.
- **F019 / GR15 — Form-dependent range bands** (H/M; lead: Zones). Refresh known bands on spec/form/spell changes through existing client adapter.
- **F020 / GR16 — Range target isolation** (H/M; lead: Estimator). Reset measurement state across GUID changes and invalid units; test reused tokens.
- **F021 / GR17 — Discontinuous movement guard** (H/M; lead: Estimator). Drop closing-speed estimates on teleport or contradictory samples.
- **F022 / GR18 — Bracket consistency diagnostics** (H/M; lead: Compat). Test monotonicity and disagreement of supported checks without probing restricted values.
- **F212 / GR19 — Optional GoodRange presence** (L/L; lead: GoodVersion). Detect supported install/version in existing integrations; read documented API only if one exists, otherwise informational.
- **F123 / GR20 — Range design mini-gallery** (M/M; lead: Tape). Compare compact tape, numeral-only and minimal tick treatments inside Studio; adopt one if useful, not three mandatory modes.

### MetaCodex 1.1.31 (data 2026-12-07) — MC01–20

**Source leads:** Core/Recommend.lua (source/mode/date/sample), Catalog.lua (single data adapter), Tree.lua (current-tree difference), List.lua (wanted vs actual), Remind.lua, Wish.lua, Guides.lua; separate MetaCodex_Data, MetaCodex_Dungeons and MetaCodex_Players TOCs.

**Existing DR owners to re-open:** Core/AbilityKnowledge, LoadoutEvolution, DuelPreparation, ClassMatchups; UI/LoadoutEvolution, PreparationUI, CombatReviewPage. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F023 / MC01 — Evidence-stamped build references** (H/M; lead: Recommend). Display client, patch, source and observation date on any optional external build reference; no recommendations from unrelated PvE modes.
- **F005 / MC02 — Loadout goal board** (H/M; lead: List). Let players mark a few desired gear/talent changes in existing Loadout; show current versus chosen target, not a second equipment manager.
- **F024 / MC03 — Talent change map** (H/H; lead: Tree). Show added/removed ranks on a read-only visual talent comparison when supported.
- **F124 / MC04 — Build source selector** (M/H; lead: Recommend). If legitimate duel-specific sources exist, compare them without merging distinct samples or claiming best build.
- **F025 / MC05 — Sample-size honesty** (H/L; lead: Recommend). Show denominator and selection limits for any local matchup/build percentage.
- **F026 / MC06 — Unknown build facts** (H/L; lead: Catalog). Separate unavailable item/talent info from confirmed absence in Loadout.
- **F125 / MC07 — Consumable goal quantities** (M/M; lead: List). Optional player-defined desired counts vs actual bags through existing preparation rules; no automated purchasing.
- **F126 / MC08 — Pre-event supply checkpoint** (M/M; lead: Remind). Show a reminder before an accepted tournament's meeting time rather than after duel start, once per event.
- **F127 / MC09 — Alternative loadout slots** (M/M; lead: List). Allow a player to annotate up to a few acceptable alternatives instead of treating exact gear as obligatory.
- **F128 / MC10 — Build change reason** (M/L; lead: Tree). Optional personal note attached to an observed loadout change, not automated causal analysis.
- **F129 / MC11 — Build reference links** (M/L; lead: Guides). Curated links to original class resources with source names and client labels; no copied guides.
- **F130 / MC12 — Source disagreement badge** (M/M; lead: Recommend). Show two conflicting observations side by side rather than averaging incompatible build datasets.
- **F027 / MC13 — Catalog revision indicator** (H/L; lead: Catalog). Distinguish bundled knowledge version from current game version in existing diagnostics.
- **F131 / MC14 — Lazy knowledge modules** (M/H; lead: Catalog). Investigate loading large optional knowledge data only when relevant view opens; measure actual savings.
- **F028 / MC15 — Gear modification detail** (H/M; lead: Catalog). Expand enchant/gem/rune differences in current loadout view with per-client availability.
- **F132 / MC16 — Saved build goal completion** (M/M; lead: Wish). Highlight when a real snapshot meets a manually selected goal; no automatic gear changes.
- **F029 / MC17 — Goal missing-reason chips** (H/M; lead: List). Explain not owned, not observed, unsupported or differs; avoid implying bank contents known.
- **F133 / MC18 — Knowledge source inspection** (M/L; lead: Guides). Compact source-details popover for spell facts; link original references, not unlicensed data.
- **F030 / MC19 — Local build sample explorer** (H/H; lead: Recommend). Filter one's own observations by build signature, mode and date; don't suggest causation from win rate.
- **F031 / MC20 — Data freshness boundary tests** (H/M; lead: Catalog). Fixtures for outdated, missing, incompatible or malformed knowledge data; no stale recommendation silently reused.

### Outfitter 5.5.4.9 — OF01–20

**Source leads:** OutfitterOutfits.lua (slot enable/completeness), OutfitterEquipment.lua (planned changes, unique swaps, equip errors), OutfitterInventory.lua (link parsing, item cache, cooldowns), OutfitterQuickSlots.lua (legacy/commented section, inspiration only), Mainline/Compat.lua path inventory; explicit restrictive header in OutfitterOutfits.lua.

**Existing DR owners to re-open:** Core/LoadoutEvolution, CombatRecorder, DuelPreparation, DuelReadiness, Client; UI/LoadoutEvolution. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F006 / OF01 — Personal loadout labels** (H/L; lead: Outfits). Name an observed snapshot such as anti-caster or practice; labels are personal, not objective recommendations.
- **F134 / OF02 — Slot participation mask** (M/M; lead: Outfits). Choose which slots matter to a saved comparison goal; ignored slots never count as missing.
- **F032 / OF03 — Loadout slot completeness** (H/L; lead: Outfits). Show snapshot coverage and distinguish empty slot from unreadable slot.
- **F033 / OF04 — Weapon pair comparison** (H/M; lead: Equipment). Treat main hand/offhand as a meaningful pair when comparing recorded builds.
- **F034 / OF05 — Exact item instance comparison** (H/M; lead: Inventory). Differentiate same item ID with different observed modifications from truly unchanged equipment.
- **F035 / OF06 — Duplicate-slot matching** (H/M; lead: Equipment). Match interchangeable ring/trinket positions without inventing equipment changes.
- **F036 / OF07 — Gear delta preview** (H/M; lead: Equipment). Show read-only checklist of what differs before the player manually switches equipment.
- **F135 / OF08 — Inventory location hints** (M/M; lead: Inventory). Show equipped or in accessible bags for goal items; bank/unavailable stays unknown.
- **F037 / OF09 — Missing-data refresh action** (H/M; lead: Inventory). Retry asynchronous item details only while Loadout is shown; no perpetual scanning.
- **F038 / OF10 — Trinket readiness comparison** (H/M; lead: Inventory). Distinguish item owned, equipped and readable cooldown; extend DuelReadiness only.
- **F136 / OF11 — Unique-equip explanation** (M/H; lead: Equipment). Flag a known incompatibility in a proposed manual gear goal, if API data supports it.
- **F137 / OF12 — Two-handed configuration check** (M/M; lead: Equipment). Explain why a meaningful offhand comparison is not applicable.
- **F138 / OF13 — Native equipment set reference** (M/M; lead: Outfits). Link to Blizzard's set selection where available; no custom automatic equipping.
- **F213 / OF14 — Loadout icon selection** (L/L; lead: Outfits). Use existing item icons to distinguish personal named snapshots; no new skin engine.
- **F139 / OF15 — Loadout favorites distinction** (M/M; lead: Outfits). Pin a chosen snapshot for comparison independently of favorite duel retention; bounded storage.
- **F140 / OF16 — Observed gear change timestamps** (M/H; lead: Equipment). Record only actual readable changes already captured by current owners; no combat gear automation.
- **F141 / OF17 — Pre-duel gear lock reminder** (M/L; lead: Equipment). Explain active-match equipment limitations without enforcing a new rule or blocking native actions.
- **F142 / OF18 — Partial comparison export** (M/M; lead: Outfits). Copy a small text summary of selected slots and observed changes with explicit privacy scope.
- **F039 / OF19 — Equipment operation regression fixtures** (H/M; lead: Inventory). Test duplicate IDs, empty slots, stale links and delayed inventory results against existing comparison logic.
- **F214 / OF20 — Loadout-specific integration handoff** (L/M; lead: QuickSlots). Informational Outfitter compatibility entry; any interaction requires documented API, user click and permission review.

### DeathNote 1.9.0 Forever — DN01–20

**Source leads:** Attribution.lua (Classify/Decide, recap/meter/log/suspicion tiers), Tracker.lua (TTL identity sightings), Chronicle.lua (fact-only story), Fates.lua (local cause journal), Share.lua (click-to-share plain line), Theme.lua, GrudgeCard.lua, SceneMap.lua.

**Existing DR owners to re-open:** Core/CombatReviewAnalysis, CombatRecorder, DuelDetection, Rivalries, PersonalHistory, DuelMeterResearch; UI/CombatReviewPage, HistoryRecapUI. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F007 / DN01 — Duel evidence ladder** (H/H; lead: Attribution). Show which observed source supports a result or moment; never promote suspicion into outcome or rating proof.
- **F040 / DN02 — Unresolved ending card** (H/M; lead: Attribution). Explain observed cancel, disconnect or ambiguous result separately from defeat; link existing history context.
- **F041 / DN03 — Combat source disagreement** (H/M; lead: Attribution). Expose conflicting recorder/meter observations in review without overriding canonical result.
- **F042 / DN04 — Unattributed damage lane** (H/H; lead: Attribution). Clearly separate damage with unknown source from opponent-attributed damage.
- **F043 / DN05 — Pet source qualification** (H/H; lead: Attribution). Display observed pet ownership only when established; otherwise label pet/unknown, not opponent automatically.
- **F143 / DN06 — Environmental contribution label** (M/H; lead: Fates). If recorded reliably, show falling or other non-duel effects apart from attributed spell damage.
- **F044 / DN07 — Evidence coverage strip** (H/M; lead: Attribution). Visualize which parts of review have observations and which are missing, independent of health graph.
- **F045 / DN08 — Ending context capsule** (H/M; lead: Attribution). Compact last observed seconds of an ordinary duel on the recap card with explicit coverage.
- **F046 / DN09 — Simultaneous event ordering** (H/M; lead: Attribution). Separate events with equal timestamps; don't invent exact sequence when order is ambiguous.
- **F047 / DN10 — Late evidence annotation** (H/H; lead: Attribution). Record that supplemental evidence arrived later without silently changing settled results.
- **F048 / DN11 — Identity ambiguity test matrix** (H/M; lead: Tracker). Exercise same-name, realm/surname and recycled-unit cases in current runtime safety tests.
- **F144 / DN12 — Rivalry turning-point marker** (M/M; lead: Chronicle). Mark a genuine change from behind to tied/ahead on existing rivalry graph; no grudges or alerts.
- **F145 / DN13 — First observed encounter marker** (M/L; lead: Chronicle). Show first local observation when record history is partial; never claim first-ever meeting.
- **F146 / DN14 — Rivalry evidence glossary** (M/L; lead: Chronicle). Explain what counts toward local head-to-head and what is excluded in a single contextual panel.
- **F215 / DN15 — Optional personal duel location note** (L/M; lead: SceneMap). Attach a manually entered place to a chosen recap; no enemy location tracking/sharing.
- **F147 / DN16 — Duel story quote card** (M/M; lead: Share). Copy a factual short recap with optional anonymized opponent name, no automatic chat send.
- **F148 / DN17 — Review evidence card artwork** (M/M; lead: GrudgeCard). Small illustrated evidence seal for known/partial/unknown review, no new status owner.
- **F049 / DN18 — Localized event phrase fixtures** (H/M; lead: Attribution). Check locale-specific result parsing without copying DeathNote's phrases or using fuzzy names as identity.
- **F050 / DN19 — Transient evidence retention cap** (H/M; lead: Tracker). Evaluate strict limits/expiry for only active duel context in current recorder, not nearby-player surveillance.
- **F051 / DN20 — Source-specific diagnostic sample** (H/M; lead: Attribution). Opt-in sanitized summary of readable fields and errors from the last duel; no raw third-party data or secret values.

### Overlord 2.8.5 — OV01–20

**Source leads:** NetworkHealth.lua (rolling read-only counters), RankProof.lua (local check), LeaderboardSearch.lua (local normalized cancellable search), SyncHistoryCatchup.lua (direct paged catchup), RealmPools.lua, PersonalFeats.lua, Arena.lua, HallOfFameUI.lua, Leaderboard.lua, GroupFinderUI.lua.

**Existing DR owners to re-open:** Core/LeaderboardSync, CompetitiveIntegrity, CompetitiveStorage, SyncProtocol, TournamentRecovery, Presence; UI/CompetitiveUI, TournamentChampions, Diagnostics. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F008 / OV01 — Leaderboard search at scale** (H/M; lead: LeaderboardSearch). Cancellable local search across cached standings with no network request per keystroke.
- **F052 / OV02 — Standings freshness stamp** (H/L; lead: SyncHistoryCatchup). Show last actual successful local merge and scope, never global real-time completeness.
- **F053 / OV03 — Local rank evidence seal** (H/H; lead: RankProof). Explain locally corroborated versus peer-reported standing; no universal verified badge.
- **F054 / OV04 — Leaderboard coverage details** (H/M; lead: SyncHistoryCatchup). Show known record/page coverage and incomplete status instead of fabricated full ranking.
- **F055 / OV05 — Catch-up budget indicator** (H/H; lead: SyncHistoryCatchup). Expose pending bounded synchronization and remaining pages in diagnostics; don't add relay engine.
- **F056 / OV06 — Recent network health** (H/M; lead: NetworkHealth). Use existing communication counters and rolling window, distinguishing local send acceptance from delivery.
- **F057 / OV07 — Population mismatch explainer** (H/L; lead: RealmPools). Explain why another observed player is not eligible for same competitive scope without sharing extra IDs.
- **F058 / OV08 — Realm rule transition guard** (H/M; lead: RealmPools). Test realm/ruleset changes and ambiguous classifications; fail closed rather than merge ladders.
- **F059 / OV09 — Leaderboard sort work budget** (H/M; lead: Leaderboard). Investigate incremental sorting only if measured expensive; preserve deterministic tie policy.
- **F060 / OV10 — Rank proof contradiction drill** (H/H; lead: RankProof). Offline fixture conflicting peer evidence, late corrections and duplicate claims; release blocker, not new scoring.
- **F061 / OV11 — Direct-peer recovery review** (H/H; lead: SyncHistoryCatchup). Compare bounded page reconciliation with our protocol; extend one owner only if demonstrated gap.
- **F149 / OV12 — Progression evidence inspector** (M/M; lead: PersonalFeats). Show local source record behind selected career milestone; don't create another achievement ledger.
- **F150 / OV13 — Tournament champion pedestal** (M/M; lead: HallOfFameUI). Original bronze portrait display emphasizing a confirmed tournament result, no invented seasonal champions.
- **F151 / OV14 — Champion archive scope filter** (M/M; lead: HallOfFameUI). Filter existing champion history by supported realm/mode/time scope; preserve empty states.
- **F062 / OV15 — Competitive record provenance tooltip** (H/M; lead: RankProof). Expose source and settlement status without dumping raw packets in normal player UI.
- **F152 / OV16 — Standings tie explanation** (M/L; lead: Leaderboard). Explain current deterministic tie policy using existing rules, no new rating formula.
- **F153 / OV17 — Personal best rank marker** (M/M; lead: PersonalFeats). Mark highest rank actually observed within retained season records; unknown earlier history explicit.
- **F216 / OV18 — Manual duel venue event** (L/H; lead: Arena). Consider host-entered venue exhibition (ordinary duels only), not arena capture or automated territory ownership; separate tournament scope approval.
- **F154 / OV19 — Roster eligibility reason** (M/M; lead: GroupFinderUI). Add specific readable eligibility reason to existing tournament controls; no new group finder.
- **F063 / OV20 — Sync pressure recovery tests** (H/H; lead: NetworkHealth). Simulate throttling, duplicate and interrupted catch-up while respecting original competition ledger.

### WarEffortScout 1.6.6 Forever — WS01–20

**Source leads:** NetLight.lua (visible-only orb), Shared/Net/Receiver.lua (message definitions/rate limits), Shared/Net/Transport.lua, Shared/Report.lua, Shared/Toast.lua, Trust.lua (local contradiction only), MapDeltas.lua (debounced class changes), ClusterList.lua, Tour.lua, Shared/Config.lua.

**Existing DR owners to re-open:** Core/Communication, Presence, SyncProtocol, Diagnostics, RuntimeSafety, TournamentLobby; UI/Notifications, AddonStatus, TournamentOrganizer, Motion. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F004 / WS01 — Living connection orb** (H/M; lead: NetLight). Small visible-only footer light for recent confirmed addon traffic; no packets sent by the visual.
- **F155 / WS02 — Send/receive ripple language** (M/L; lead: NetLight). Different inward/outward rings on that orb for actual observed events; respect Reduce Motion.
- **F064 / WS03 — Connection light explanations** (H/L; lead: NetLight). Hover shows local availability, last reply and scope; silence never means offline.
- **F065 / WS04 — Recent traffic counters** (H/M; lead: Receiver). Sanitized rolling accepted/rejected counters inside existing Diagnostics, no traffic payload logs by default.
- **F066 / WS05 — Message contract matrix** (H/H; lead: Receiver). Audit existing protocol definitions by sender channel, size, mode and state; add fixtures only for gaps.
- **F067 / WS06 — Malformed message rejection summary** (H/M; lead: Receiver). Aggregate failure reasons locally without echoing raw strings or names.
- **F156 / WS07 — Roster delta animation** (M/M; lead: MapDeltas). Brief +/− class count on current tournament roster when real membership changes, no animation on initial load.
- **F157 / WS08 — Burst-coalesced roster deltas** (M/M; lead: MapDeltas). Combine rapid changes into one presentation event, suppress contradictory net-zero changes.
- **F068 / WS09 — Participant confirmation age** (H/M; lead: ClusterList). Show last relevant confirmed roster update, distinguishing host record from local observation.
- **F069 / WS10 — Local contradiction handling** (H/H; lead: Trust). Flag a mismatch locally and request sanctioned reconciliation; never punish peer from silence alone.
- **F070 / WS11 — Network diagnostic anonymizer** (H/M; lead: Report). Audit copyable support output for names, coordinates and raw packet leakage.
- **F158 / WS12 — Bounded diagnostic tail** (M/M; lead: Report). Keep a small sanitized event-reason tail on explicit scan; no permanent raw history.
- **F071 / WS13 — Combat-deferred social toast** (H/M; lead: Toast). Hold nonurgent tournament/social notifications through combat and revalidate on release; preserve critical duel FX.
- **F072 / WS14 — Deferred toast expiry** (H/M; lead: Toast). Drop outdated invitations and redundant notices before showing after combat.
- **F073 / WS15 — Visible-only traffic animation budget** (H/L; lead: NetLight). Assert connection visuals stop on hidden/collapsed window and logout.
- **F159 / WS16 — Roster filter hidden count** (M/L; lead: ClusterList). Tell host why visible participant list is shorter than actual eligible roster, without changing registrations.
- **F074 / WS17 — Transport restriction hints** (H/M; lead: Transport). Explain channel permission or throttling failures using actual client error where available.
- **F075 / WS18 — Mode-scope configuration fixtures** (H/M; lead: Config). Verify account, character, region and client boundaries in existing storage with isolated data.
- **F160 / WS19 — Tournament rehearsal tour** (M/M; lead: Tour). Handbook-linked isolated rehearsal of host checklist with real controls disabled, not a new tutorial engine.
- **F076 / WS20 — Receiver stress fairness** (H/H; lead: Receiver). Offline test bursts from several peers to ensure malformed traffic cannot starve legitimate session messages; do not test against public users.

### weizPVP 3.2.2.6 — WP01–20

**Source leads:** Addons/Crosshair/Crosshair.lua (hostile target plate/range), Modules/NamePlates.lua (valid token/add/remove), PlayerLists.lua (bar timeout), Database.lua (GUID/cleanup), UI/PlayerBars.lua, UI/PlayerToolTips.lua, UI/CoreFrame.lua, Modules/Zones.lua, Modules/Events.lua.

**Existing DR owners to re-open:** Core/OpponentDiscovery, DuelDetection, Client, Rivalries; UI/DuelHUD, PlayerDuelTooltip, CompetitorCards, EditMode. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F009 / WP01 — Agreed opponent focus ring** (H/H; lead: Crosshair). Optional subtle cue attached only to agreed opponent when allowed by client; no hostile-player radar or hidden target revealing.
- **F077 / WP02 — Detached target cue fallback** (H/M; lead: Crosshair). When nameplate is not usable, retain only existing HUD identity; never fake a world position.
- **F078 / WP03 — Nameplate recycle safety** (H/M; lead: NamePlates). Verify opponent cue disappears immediately on plate removal and cannot jump to unrelated unit.
- **F161 / WP04 — Opponent focus tint** (M/M; lead: Crosshair). Color a small marker by confirmed active duel state, not hostility or guessed readiness.
- **F079 / WP05 — Opponent identity text truncation** (H/L; lead: CoreFrame). Preserve realm/surname disambiguation in compact HUD names with full hover text.
- **F080 / WP06 — Target change during duel hint** (H/M; lead: Crosshair). Optional small HUD indication that selected target differs from active opponent, with no automatic targeting.
- **F081 / WP07 — Opponent unavailable icon** (H/L; lead: NamePlates). Distinct icon for current token absent/unreadable vs known out of range.
- **F082 / WP08 — Duel-only nameplate lifecycle** (H/M; lead: Events). Attach/detach through existing duel events and permitted APIs; not a persistent background scan.
- **F083 / WP09 — Opponent token freshness** (H/M; lead: PlayerLists). Expire token-derived visual details when no longer observed, leaving known profile facts clearly historical.
- **F084 / WP10 — Profile identity lookup tests** (H/M; lead: Database). Ensure name and GUID matches don't accidentally resolve another character.
- **F085 / WP11 — Local rivalry data minimization** (H/M; lead: Database). Audit whether temporary unit fields linger outside active duel; avoid new general player database.
- **F162 / WP12 — Compact competitor bar treatment** (M/M; lead: PlayerBars). Test one-line class/name/confirmed state layout in existing tournament participant cards.
- **F163 / WP13 — Targeted roster highlight** (M/M; lead: PlayerLists). When user has a matching readable selected unit, softly highlight corresponding existing roster row, not target macro.
- **F164 / WP14 — Roster scroll anchoring** (M/M; lead: CoreFrame). Preserve selected participant position when rows update or list shrinks.
- **F165 / WP15 — Explicit opponent context menu** (M/M; lead: PlayerBars). Add only relevant existing profile/history actions to agreed opponent cue; no KOS, automatic invite or attack.
- **F166 / WP16 — Role observation label** (M/M; lead: NamePlates). If role/spec from readable current context is available, mark it as observed; unknown not inferred.
- **F086 / WP17 — Nameplate interaction pass-through** (H/H; lead: Crosshair). Test cue never captures clicks, changes protected targeting or obscures native castbars.
- **F087 / WP18 — Zone visibility edge tests** (H/M; lead: Zones). Confirm optional opponent presentation stops in unsupported instances, combat restrictions or zone transition.
- **F167 / WP19 — Tooltip compact identity** (M/L; lead: PlayerToolTips). Keep long opponent names and class indicators legible in existing player tooltip without crowding native tooltip.
- **F168 / WP20 — Crosshair integration compatibility** (M/M; lead: Crosshair). Detect weizPVP and avoid overlapping cue if safe detection exists; otherwise document manual compatibility.

### WaypointUI 1.7.6 — WY01–20

**Source leads:** Code/Waypoint/Waypoint.lua (scale, opacity, footer, beam), Waypoint_ArrivalTIme.lua, Waypoint_Director.lua (state/timers), Waypoint_Templates.lua, Code/Navigation/Navigation_WorldMap.lua (snapshot/restore), Code/SharedUtil.lua (bounds), Code/SupportedAddons/TomTom.lua, Code/Map/AutoTrackChatLinkPin.lua.

**Existing DR owners to re-open:** UI/TournamentMeetingMap, DuelBoundaryUI, TournamentJourney, EditMode, OptionsPreview; Core/DuelBoundary, Client, TournamentLobby. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F010 / WY01 — Meeting waypoint ownership** (H/H; lead: Navigation_WorldMap). Review existing meeting map against user-owned waypoint snapshot; never clear another addon's destination.
- **F169 / WY02 — Arrival confirmation ring** (M/M; lead: Waypoint). A small celebration when reaching host-selected meeting marker if coordinate APIs actually support it.
- **F088 / WY03 — Meeting distance badge** (H/M; lead: Waypoint). Read-only distance to static meeting point with explicit unknown/cross-map states, not opponent tracking.
- **F170 / WY04 — Optional estimated arrival time** (M/H; lead: ArrivalTIme). Show estimated walking arrival only from readable same-map movement and suppress while stationary; no promised route.
- **F089 / WY05 — Arrival estimate reset** (H/M; lead: ArrivalTIme). Reset on movement discontinuity, destination change or invalid position; cover zone transitions.
- **F171 / WY06 — Meeting direction visual** (M/H; lead: Waypoint). Subtle direction chevron to static destination only if reliable position/facing APIs; no fake coordinates.
- **F172 / WY07 — Distance-adaptive marker scale** (M/M; lead: Waypoint). Keep existing map marker readable at different zoom levels without growing across unrelated pins.
- **F173 / WY08 — Marker fade edge** (M/M; lead: Waypoint). Soft fade at edge of meeting map to communicate clipped destination; don't imply exact bearing when unavailable.
- **F174 / WY09 — Host marker context icon** (M/L; lead: Waypoint_Templates). Distinct selected meeting spot vs player position vs arrival state, existing map legend only.
- **F175 / WY10 — Explicit re-center action** (M/L; lead: Navigation_WorldMap). One-click re-center on existing static meeting marker without moving the player or altering other tracking.
- **F090 / WY11 — Pin preview before commit** (H/M; lead: Navigation_WorldMap). Display selected location and map context before host confirms change; preserve cancel behavior.
- **F091 / WY12 — Map-scale safe placement** (H/M; lead: SharedUtil). Clamp map overlays and existing compass labels within their actual visible parent bounds.
- **F092 / WY13 — Waypoint conflict explanation** (H/L; lead: Navigation_WorldMap). Explain current user waypoint ownership and why DR will not replace it automatically.
- **F176 / WY14 — Meeting pin link parser review** (M/H; lead: AutoTrackChatLinkPin). Accept only explicit user-selected supported coordinate/map links; no auto-tracking chat or location broadcast.
- **F177 / WY15 — External waypoint handoff** (M/M; lead: TomTom). Optional user-click integration with documented TomTom/WaypointUI interface if available, without requiring installation.
- **F178 / WY16 — Static venue marker art** (M/M; lead: Waypoint_Templates). Original faction-neutral bronze waypoint icon with small size tests; avoid world-map skin replacement.
- **F179 / WY17 — Map marker intro motion** (M/L; lead: Waypoint). One restrained reveal on explicitly opening meeting map; no replay on refresh.
- **F093 / WY18 — Meeting map restore scenario** (H/M; lead: Navigation_WorldMap). Test close/reopen, host edit, other addon pin, map change, combat and Escape in existing owner.
- **F094 / WY19 — Movement listener sleep** (H/M; lead: Waypoint_Director). Audit whether meeting guidance only updates while needed; benchmark idle cost before changes.
- **F180 / WY20 — Meeting arrival readout** (M/H; lead: Waypoint_Director). Show local reached/not observed in existing participant journey; no remote position telemetry or proof of attendance.

### Forever Loot Sparkles 2.2.0 Forever — LS01–20

**Source leads:** ForeverLootSparkles.lua (Apply/RestoreSoftTarget/ScheduleApply, CVar resets), README.md, CHANGELOG.md, CreatorTooltip.lua (duplicate protection). Small utility; most candidates are original extensions of these limited patterns, not features of the source..

**Existing DR owners to re-open:** Core/Client, RuntimeSafety, Settings, Diagnostics; UI/Theme, Motion, Notifications, DuelistCollectionsUI, OptionsPreview. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F011 / LS01 — Graphics reset resilience audit** (H/M; lead: Apply). Check whether existing DR textures/effects survive native graphics setting changes; don't force graphics CVars.
- **F095 / LS02 — Player graphics ownership** (H/H; lead: RestoreSoftTarget). If a future visual needs a CVar, require explicit opt-in and restore only a value still owned by DR; prefer no writes.
- **F181 / LS03 — Coalesced graphics refresh** (M/M; lead: ScheduleApply). Batch repeated visual-setting change events into one redraw if needed by existing renderer.
- **F182 / LS04 — External setting explanation** (M/L; lead: Apply). Show when a visual depends on a player-controlled graphics setting, with no automatic override.
- **F096 / LS05 — Low-graphics fallback art** (H/M; lead: Apply). Ensure key duel outcome and ready labels remain readable even without optional glow layers.
- **F097 / LS06 — Effect toggle restore test** (H/M; lead: RestoreSoftTarget). Check changing existing options never strips native Self Highlight or unrelated effects.
- **F098 / LS07 — Graphics preset regression fixture** (H/M; lead: ScheduleApply). Test event storms and unavailable CVars against existing safe adapter, without adding runtime probes by default.
- **F183 / LS08 — Restart-required clarity** (M/L; lead: CHANGELOG). If a real setting requires reload, explain it immediately and once; no fake reload requirement.
- **F099 / LS09 — Duplicate tooltip line guard** (H/M; lead: CreatorTooltip). Ensure DR's own native player tooltip contribution cannot appear twice on rebuild.
- **F100 / LS10 — Tooltip reuse identity guard** (H/M; lead: CreatorTooltip). Ensure contribution disappears when native tooltip changes to nonmatching unit.
- **F184 / LS11 — Single quiet setup path** (M/L; lead: README). Review fresh-install visual defaults so essential effects need no configuration.
- **F185 / LS12 — Subtle earned-reward sparkle** (M/M; lead: README). One short original glint over newly earned achievement/collection item; no permanent glitter.
- **F186 / LS13 — Reward sparkle acknowledgement** (M/M; lead: README). Mark visual as seen on deliberate view only; no effect on unlock itself or repeated login loop.
- **F187 / LS14 — New collection item edge twinkle** (M/M; lead: README). Optional tiny transient corner shimmer in existing collection grid, mutually exclusive with reward toast animation.
- **F217 / LS15 — Milestone ornament sparkle** (L/M; lead: README). Restrained light passing across already existing milestone emblem only on earned transition.
- **F218 / LS16 — Review bookmark glint** (L/L; lead: README). One tiny feedback sparkle on deliberate favorite toggle; use existing Motion and instant reduced-motion alternative.
- **F101 / LS17 — Hidden-effect cleanup check** (H/M; lead: ScheduleApply). Ensure sparkle textures release/hide with parent and don't animate while minimized.
- **F188 / LS18 — Single-option discoverability** (M/L; lead: README). If any new optional sparkle treatment is approved, place one master control in existing Studio/Options, not a settings submenu.
- **F219 / LS19 — Optional graphics compatibility notice** (L/M; lead: RestoreSoftTarget). Only show actual known incompatibility with other visual addons, not speculative warnings.
- **F102 / LS20 — Minimal visual dependency test** (H/M; lead: Apply). Verify textures and readable fallback without optional media or third-party addon; don't bundle source art.

### Lueur 2.2.0 — LU01–20

**Source leads:** Effects.lua (Lerp/Sized/Tint/Place, effect layers), Glow.lua (single frame, state/easing/detach/native restore), Classify.lua (category evidence), Preview.lua (3D scene, same renderer), Tracking.lua (busy/cooldown gating; do not copy switching automation), Skin.lua, Menu.lua.

**Existing DR owners to re-open:** UI/Motion, LivingSurfaces, PlayerShowcase, DuelHUD, DuelCountdown, DuelResult, VersusClash, OptionsPreview; Core/Client. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F002 / LU01 — Duelist portrait halo depth** (H/M; lead: Effects). Original soft layers behind existing portrait with restrained foreground rim; no full-screen shader.
- **F189 / LU02 — Rank emblem perimeter light** (M/M; lead: Effects). Light traces actual emblem silhouette rather than square button edge; concept and asset budget first.
- **F190 / LU03 — Victory light falloff** (M/M; lead: Effects). Blend result glow outward with softer layered ground shade instead of harder flat plate.
- **F191 / LU04 — Defeat ember fade** (M/M; lead: Effects). Subtle desaturated fading light after result, no excessive screen obstruction.
- **F192 / LU05 — Ready-state halo transition** (M/M; lead: Glow). Ease one existing HUD state light between idle, waiting and confirmed with no readiness prediction.
- **F103 / LU06 — Detach without jump** (H/M; lead: Glow). When approved anchored effect loses parent, stop or fade only if safe, no flash at screen origin.
- **F104 / LU07 — Effect layer ownership audit** (H/M; lead: Glow). Single shared Motion owner; compare per-effect layer use and release on cancellation.
- **F193 / LU08 — Live 3D Studio stage** (M/H; lead: Preview). Investigate existing PlayerShowcase model in isolated Studio preview to show approved portrait light accurately.
- **F194 / LU09 — Preview zoom and rotate** (M/M; lead: Preview). Drag/zoom the model only in approved preview, reset camera and protect chat focus.
- **F105 / LU10 — True-size preview mode** (H/M; lead: Preview). Show real default-scale effect in existing Studio, not a stretched illustration; no second engine.
- **F195 / LU11 — Silhouette-safe halo masking** (M/H; lead: Glow). Test additive light around model without washing out face or readable names; no native unit frame masking.
- **F196 / LU12 — Contextual light palettes** (M/L; lead: Effects). Use existing semantic theme colors for duel state, not another per-effect settings catalogue.
- **F197 / LU13 — Radial countdown accent** (M/M; lead: Effects). A quiet pulse behind final countdown numeral with accurate existing timer; no change to countdown logic.
- **F198 / LU14 — Showdown round accent** (M/M; lead: Effects). Brief original ring around confirmed round score change, not a duplicate victory banner.
- **F199 / LU15 — Tournament final crown light** (M/M; lead: Effects). Controlled spotlight on real finalist/champion card, no fake tournament data in production.
- **F200 / LU16 — Hover illumination continuity** (M/M; lead: Glow). Prevent jumping brightness when pointer moves across adjacent nested controls on existing shared surface.
- **F106 / LU17 — Animation state interruption tests** (H/M; lead: Glow). Cancel during phase transitions, hidden parents, reload and combat; no orphan effect or incorrect alpha.
- **F107 / LU18 — Static reduced-motion parity** (H/M; lead: Effects). For each new approved effect ensure same meaningful state in a nonmoving, nonflashing rendering.
- **F201 / LU19 — Layered border lighting gallery** (M/M; lead: Effects). Compare two original depth treatments on real default-size screenshot; pick one style if it improves bronze identity.
- **F108 / LU20 — Preview/native ownership checks** (H/M; lead: Glow). Verify DR never hides/restores unrelated native nameplate elements for cosmetics; reject invasive techniques.

### ForeverCCG (supplied unversioned archive) — CC01–20

**Source leads:** Core/MatchRecorder.lua (last-match debug log), Resume.lua (per-character game resume), Network.lua (version/explicit chat restrictions), CollectionCode.lua, DeckCode.lua (encoding/checksum), DataStamp.lua (launch stamp), UI/TargetFX.lua (target/reveal/hit FX), QuickStart.lua, Tutorial.lua, WaitingRoom.lua, Rules.lua, Tooltips.lua; Cards/ inventory.

**Existing DR owners to re-open:** Core/DuelistCollections, AchievementShowcase, ShowdownSession, TournamentRecovery, CommunitySharing, SyncProtocol; UI/Handbook, PlayerShowcase, DuelResult, CombatReviewPage. Source leads are shorthand within the named archive; each entry describes a proposed adaptation, not copied implementation.

- **F003 / CC01 — Duelist keepsake cards** (H/H; lead: Cards). Original card-format collectible cosmetic commemorating a real milestone, integrated into existing collection; no card game, random packs or trading.
- **F202 / CC02 — Featured keepsake slot** (M/M; lead: CollectionCode). One optional player-selected unlocked keepsake in existing profile showcase, not a second profile system.
- **F203 / CC03 — Card foil preview** (M/M; lead: TargetFX). Gentle original directional shine on an existing collectible preview while hovered; static Reduced Motion.
- **F204 / CC04 — Achievement card reveal** (M/M; lead: TargetFX). One restrained reveal for a genuine major unlock inside existing achievement panel, not additional popup spam.
- **F205 / CC05 — Duel result card depth** (M/M; lead: TargetFX). Original embossed edge and layered portrait treatment on current result card, no new result window.
- **F206 / CC06 — Combat review action arrow** (M/M; lead: TargetFX). Draw a short illustrative connector between observed action and selected timeline moment; no fabricated targeting or playback.
- **F207 / CC07 — Damage moment emphasis** (M/M; lead: TargetFX). Brief highlight only when user selects a recorded hit in review, never live automated combat advice.
- **F109 / CC08 — Interactive Handbook exercise** (H/M; lead: Tutorial). Let new players click through an isolated mock duel invitation and acceptance in Handbook; no gameplay or real data writes.
- **F208 / CC09 — Handbook completion feedback** (M/L; lead: QuickStart). A final optional self-check confirms player explored lesson, not proof of actual game skill.
- **F110 / CC10 — Handbook real control demonstration** (H/M; lead: QuickStart). Show actual existing controls in safe isolated preview rather than fictional UI; no duplicate tutorial flow.
- **F111 / CC11 — Rules example tiles** (H/M; lead: Rules). Short interactive examples of ranked eligibility, unknown result and tournament constraints inside current Handbook.
- **F220 / CC12 — Collection code preview** (L/H; lead: CollectionCode). Explore compact user-initiated export of chosen unlocked cosmetic IDs only; checksum is error detection, not ownership proof.
- **F209 / CC13 — Safe code import inspector** (M/H; lead: DeckCode). Preview recognized cosmetic configuration values before applying; never grant achievements or alter rating from imported data.
- **F210 / CC14 — Shared loadout code research** (M/H; lead: DeckCode). Read-only portable representation of manually chosen build goal if client/format permits; no automatic equip or talent change.
- **F112 / CC15 — Protocol compatibility explanation** (H/M; lead: Network). Show why two reported versions cannot exchange a particular feature, not just blanket outdated label.
- **F113 / CC16 — Interrupted Showdown recovery view** (H/H; lead: Resume). Show existing session checkpoint and explicit unresolved state after reload; cannot resume native duel or infer result.
- **F114 / CC17 — Last-match support snapshot** (H/M; lead: MatchRecorder). Explicit sanitized bounded support snapshot from existing diagnostics; no raw messages or hidden debug UI in release.
- **F115 / CC18 — Release/test provenance stamp** (H/H; lead: DataStamp). Strengthen isolated fixture vs production record distinction; preserve legitimate player records and never wipe automatically.
- **F116 / CC19 — Session invitation freshness** (H/M; lead: WaitingRoom). Expire stale accepted/declined UI from actual session state; no global waiting-room discovery system.
- **F211 / CC20 — Unseen cosmetic preview gallery** (M/M; lead: Cards). Read-only previews of locked keepsakes with actual unlock requirements and no fabricated rewards; optional if first card idea approved.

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
