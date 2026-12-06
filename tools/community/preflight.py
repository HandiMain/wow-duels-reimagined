#!/usr/bin/env python3
"""Run the same compiler and regression checks locally and in CI."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
CONTRACTS = (
    "tools/community/check_runtime.lua",
    "tools/community/check_group_runtime.lua",
    "tools/community/check_presence_runtime.lua",
    "tools/community/check_wargames_runtime.lua",
    "tools/community/check_competitive_stress.lua",
    "tools/community/check_local_recording_runtime.lua",
    "tools/community/check_tournament_production_runtime.lua",
    "tools/community/check_notifications_runtime.lua",
    "tools/community/check_duel_hud_runtime.lua",
    "tools/community/check_duel_countdown_runtime.lua",
    "tools/community/check_edit_mode_runtime.lua",
    "tools/community/check_competitive_ui_runtime.lua",
    "tools/community/check_achievements_runtime.lua",
    "tools/community/check_challenge_art_runtime.lua",
    "tools/community/check_challenges_runtime.lua",
    "tools/community/check_class_matchups_runtime.lua",
    "tools/community/check_history_recap_runtime.lua",
    "tools/community/check_history_scroll_runtime.lua",
    "tools/community/check_personal_records_runtime.lua",
    "tools/community/check_rivalries_runtime.lua",
    "tools/community/check_shared_integrity.lua",
    "tools/community/check_tournament_creation.lua",
    "tools/community/check_public_profile_runtime.lua",
    "tools/community/check_duel_boundary_runtime.lua",
    "tools/community/check_duel_preparation_runtime.lua",
    "tools/community/check_showdown_runtime.lua",
    "tools/community/check_performance_inspector_runtime.lua",
    "tools/community/check_living_surfaces_runtime.lua",
    "tools/community/check_combat_capabilities_runtime.lua",
    "tools/community/check_feature_capabilities_runtime.lua",
    "tools/community/check_runtime_safety.lua",
    "tools/community/check_event_audit.lua",
    "tools/community/check_resource_sentinel.lua",
    "tools/community/check_layout_recovery.lua",
    "tools/community/check_media_runtime.lua",
    "tools/community/check_localization_runtime.lua",
    "tools/community/check_academy_runtime.lua",
    "tools/community/check_burst_review_runtime.lua",
    "tools/community/check_dual_review_runtime.lua",
    "tools/community/check_handbook_runtime.lua",
    "tools/community/check_discovery_runtime.lua",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="luac5.1")
    parser.add_argument("--lua", default="lua5.1")
    parser.add_argument("--baseline-ref", action="append", default=[])
    args = parser.parse_args()
    lua = shutil.which(args.lua)
    compiler = shutil.which(args.compiler)
    if not lua or not compiler:
        print("BLOCKED: install Lua 5.1 (both lua and luac), or pass their paths.", file=sys.stderr)
        return 2
    version = subprocess.run([lua, "-v"], capture_output=True, text=True)
    if version.returncode or "Lua 5.1" not in version.stdout + version.stderr:
        print("BLOCKED: runtime tests require Lua 5.1.", file=sys.stderr)
        return 2
    commands = [[sys.executable, "tools/community/audit_lua_limits.py",
                 "--compiler", compiler, "--enforce"]]
    for ref in args.baseline_ref:
        commands[0].extend(["--baseline-ref", ref])
    commands.extend([lua, path] for path in CONTRACTS)
    commands.append([sys.executable, "-m", "unittest", "discover",
                     "-s", "tools/community", "-p", "test_*.py", "-v"])
    failed = []
    for cmd in commands:
        print("CHECK:", " ".join(cmd), flush=True)
        status = subprocess.run(cmd, cwd=ROOT).returncode
        if status:
            failed.append((" ".join(cmd), status))
            print("FAIL:", failed[-1], flush=True)
        else:
            print("PASS:", " ".join(cmd), flush=True)
    print(f"Preflight: {len(commands)-len(failed)}/{len(commands)} checks passed")
    return int(bool(failed))


if __name__ == "__main__":
    sys.exit(main())
