# World boundary experiment — SHELVED (2026-12-09)

W01 flag probe and W02 world-circle preview were removed from the installed addon at the owner's request. Existing minimap boundary, compass, duel detection, storage and warning behavior remain unchanged. Do not resume without explicit authorization.

## Evidence and lessons
- Forever outdoor solo probe and Retail probe before and immediately after a visible duel flag appeared: candidate object 21680 returned no-data. Navigation, zoom and facing functions present; direct yaw and pitch missing. This does not establish that all possible flag APIs fail.
- Existing DuelBoundary.lua already captures a fixed estimated center on accepted standard duels (nearby readable midpoint, otherwise own start), with an initial 80-yard estimated radius and native crossing events.
- Polestar 0.4.5 uses a tracked navigation marker for camera inference. See GroundTrail Math/Render/Terrain and Nav/Bridges. No reference code or assets copied.
- W02 used an independent pinhole approximation and a manually tracked waypoint; 20 synthetic JS math cases passed, but Lua runtime was not verified. Retail screenshot with visible 58m marker showed distance-validation rejection and no visible circle. Actual cause not established; no live projection success.
- Future prerequisites: reliable camera calibration without disturbing existing waypoints, validated coordinate conventions, terrain/occlusion, combat safety and a measurable performance budget. Keep one boundary owner. No current implementation plan.

Historical prototype preserved in Git history: flag probe commit 566d86490ed19939be10485afba0200ebd2e2fff, Retail extension 6563b74c5f5e3306596c4731fc41d460e2f28f23, preview 7579cc0ca50599d10322138961dfc1f702f0d9f2.

Cleanup: remove both commands, both modules and TOC entries, retired translations and experiment-specific tests; add command rejection coverage. Cleanup runtime testing pending.
