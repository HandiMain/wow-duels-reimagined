# Dueling Challenges — approved first implementation

Status: IMPLEMENTED / UNTESTED IN GAME. The existing local recording, ranked and tournament activation locks are unchanged. No real rewards can be earned in the currently locked build.

## Design
Own Duelist Profile tab between Career and Achievements. Two columns, three daily and three weekly objectives, reset timers, two upcoming lifetime reward cards. Other-player cards and tournament cards do not expose personal challenges. Retail shows the locally observed active specialization; Forever does not. No new sidebar entry, currency, settings, or rank effects.

## Rotation and evidence
UTC day at midnight, UTC week starts Monday. 106 objective variations across ten objective types; rotate types before quantities. Account-wide per client, with at most three eligible duels against a particular opponent per UTC day and nine per UTC week. Normal knockout results accepted by the canonical local history transaction only; unknown outcomes, retreats, death duels, tournaments, and simulations do not advance rewards. Class-specific counts require observed metadata. No historical backfill. No network claims or rating effects. Locally stored progress is not multiplayer proof.

The account competitive store owns the optional versioned challengeProgress field; existing character history remains separate. Current locked build never writes new challenge data. Malformed persisted challenge data is rejected rather than overwritten. New field is not backward compatible with older strict storage readers after real recording is enabled; assess migration/rollback before opening the gate.

## Reward milestones
21 daily: The Challengebound (title); 9 weekly: Challenger's Crest (border); 100 daily: Forged in Battle (background pending artwork); 36 weekly: The Resolute Challenger (title); 400 daily: Eternal Champion (animated background pending artwork); 78 weekly: Legendary Triumph (result artwork pending). Titles renamed to avoid existing The Dedicated and The Relentless. All six milestone achievements are registered; the three pending artworks are not falsely equipable. Existing achievement notification bridge covers earned milestones; individual challenge completion popups are not implemented yet.

## Reference
Polestar 0.4.1.1 Quests/Tracker.lua, Quests/Timed.lua and UI/GuideFrameTabs.lua: event-driven refresh, visible timers, flexible tab sizing. Original implementation; no Polestar code/assets copied. Native game icons share the existing achievement frame; custom reward art remains pending.

## Test
Run full scan (isolated challenge fixture), open My Profile > Challenges on Retail, check seven tabs, both lists and reset text, change spec and check Overview and Challenges, switch tabs and close/reopen with Escape. Repeat on Forever: no specialization and no errors. The current build must clearly say recording is not active. Simulation must not award challenges or equip rewards. Before enabling recording, verify live standard duels, class evidence, repeat-opponent limits, midnight and Monday rollover, reload/relog and character switching, reward milestone notifications and rollback safety. No multiplayer or live-client verification claimed.

## Approved icon pass
Original approved concept artwork extracted into `Media/Skin/ChallengeIcons.png` (512x512 RGBA, twelve 128px cells). Six objective families cover all ten objective types; four reward families cover all six milestones. Alliance/Horde shield crests have transparent silhouettes and are resolved from the current local profile identity every repaint, with no faction shown for unknown/neutral identity. Shared art mapping in ChallengesUI is also used by AchievementUI, titles, showcase and notifications. No change to rotation, reset times, data, activation locks or reward artwork availability. Existing native character portrait is retained. Polestar Theme/Theme.lua was inspected for its centralized media resolution and texture-coordinate approach; no reference code/assets copied.
