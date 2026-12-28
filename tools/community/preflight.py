#!/usr/bin/env python3
"""Run the same compiler and regression checks locally and in CI."""
import argparse
from datetime import datetime, timezone
import json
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
    "tools/community/check_spectator_broadcast_runtime.lua",
    "tools/community/check_competitive_stress.lua",
    "tools/community/check_leaderboard_search.lua",
    "tools/community/check_local_recording_runtime.lua",
    "tools/community/check_tournament_production_runtime.lua",
    "tools/community/check_tournament_journey.lua",
    "tools/community/check_tournament_control_room.lua",
    "tools/community/check_competitor_cards_runtime.lua",
    "tools/community/check_community_sharing.lua",
    "tools/community/check_notifications_runtime.lua",
    "tools/community/check_rank_reveal_runtime.lua",
    "tools/community/check_duel_hud_runtime.lua",
    "tools/community/check_duel_countdown_runtime.lua",
    "tools/community/check_duel_meter_research_runtime.lua",
    "tools/community/check_duel_result_meter_runtime.lua",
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
    "tools/community/check_player_duel_tooltip.lua",
    "tools/community/check_shared_integrity.lua",
    "tools/community/check_tournament_creation.lua",
    "tools/community/check_public_profile_runtime.lua",
    "tools/community/check_inspect_companion_runtime.lua",
    "tools/community/check_duel_boundary_runtime.lua",
    "tools/community/check_duel_preparation_runtime.lua",
    "tools/community/check_showdown_runtime.lua",
    "tools/community/check_performance_inspector_runtime.lua",
    "tools/community/check_motion_failure_runtime.lua",
    "tools/community/check_ui_refresh_runtime.lua",
    "tools/community/check_living_surfaces_runtime.lua",
    "tools/community/check_combat_capabilities_runtime.lua",
    "tools/community/check_feature_capabilities_runtime.lua",
    "tools/community/check_runtime_safety.lua",
    "tools/community/check_event_audit.lua",
    "tools/community/check_resource_sentinel.lua",
    "tools/community/check_layout_recovery.lua",
    "tools/community/check_media_runtime.lua",
    "tools/community/check_localization_runtime.lua",
    "tools/community/check_objectives_runtime.lua",
    "tools/community/check_quick_actions_runtime.lua",
    "tools/community/check_action_wheel_runtime.lua",
    "tools/community/check_academy_runtime.lua",
    "tools/community/check_loadout_evolution.lua",
    "tools/community/check_burst_review_runtime.lua",
    "tools/community/check_review_spell_runtime.lua",
    "tools/community/check_dual_review_runtime.lua",
    "tools/community/check_handbook_runtime.lua",
    "tools/community/check_discovery_runtime.lua",
)


def git_identity(root=ROOT):
    def read(revision):
        result = subprocess.run(["git", "rev-parse", revision], cwd=root,
                                capture_output=True, text=True, check=False)
        return result.stdout.strip() if result.returncode == 0 else None
    try:
        return read("HEAD"), read("HEAD^{tree}")
    except OSError:
        return None, None


def evidence(commit, tree, checks, expected, blocker=None, baselines=()):
    passed = sum(row["exit_code"] == 0 for row in checks)
    complete = len(checks) == expected
    state = ("BLOCKED" if blocker or not commit or not tree or not complete
             else "AUTOMATED PASS" if passed == expected else "AUTOMATED FAIL")
    return {
        "schema": 1,
        "scope": "AUTOMATED_ONLY",
        "commit": commit,
        "tree": tree,
        "baseline_refs": list(baselines),
        "utc": datetime.now(timezone.utc).isoformat(),
        "state": state,
        "passed": passed,
        "expected": expected,
        "blocker": blocker,
        "checks": checks,
        "solo_in_game": "NOT_ASSESSED",
        "multiplayer": "NOT_ASSESSED",
        "release_authorized": False,
    }


def render_evidence(report):
    lines = [
        "## Duels Reimagined — automated verification",
        "",
        "**" + report["state"] + "** — " +
        str(report["passed"]) + "/" + str(report["expected"]) + " preflight checks passed.",
        "",
        "Checked commit: `" + (report["commit"] or "unavailable") + "`",
        "",
        "Checked tree: `" + (report["tree"] or "unavailable") + "`",
        "",
        "Compiler comparison refs: " + (", ".join("`" + x + "`" for x in report["baseline_refs"]) or "default"),
        "",
        "In-game solo and multiplayer: **NOT ASSESSED**. No release authorization.",
        "",
        "See [release verification register](https://github.com/HandiMain/wow-duels-reimagined/blob/main/docs/RELEASE_VERIFICATION.md) for live evidence and blockers.",
        "",
    ]
    if report["blocker"]:
        lines += ["Blocker: " + report["blocker"], ""]
    lines += ["| Check | Result | Exit |", "| --- | --- | --- |"]
    for row in report["checks"]:
        # Commands are constructed by preflight, not arbitrary log content.
        label = " ".join(row["command"]).replace("|", "&#124;").replace("\n", " ")
        lines.append("| `" + label.replace("`", "'") + "` | " +
                     ("PASS" if row["exit_code"] == 0 else "FAIL") +
                     " | " + str(row["exit_code"]) + " |")
    return "\n".join(lines) + "\n"


def write_evidence(report, directory=None, summary=None):
    if directory:
        directory.mkdir(parents=True, exist_ok=True)
        (directory / "preflight.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        (directory / "preflight.md").write_text(render_evidence(report), encoding="utf-8")
    if summary:
        with Path(summary).open("a", encoding="utf-8") as handle:
            handle.write(render_evidence(report))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="luac5.1")
    parser.add_argument("--lua", default="lua5.1")
    parser.add_argument("--baseline-ref", action="append", default=[])
    parser.add_argument("--evidence-dir", type=Path)
    args = parser.parse_args()
    commit, tree = git_identity()
    checks = []
    expected = len(CONTRACTS) + 3

    def finish(blocker=None):
        report = evidence(commit, tree, checks, expected, blocker, args.baseline_ref)
        write_evidence(report, args.evidence_dir, os.environ.get("GITHUB_STEP_SUMMARY"))
        return report
    lua = shutil.which(args.lua)
    compiler = shutil.which(args.compiler)
    if not lua or not compiler:
        message = "Install Lua 5.1 (both lua and luac), or pass their paths."
        print("BLOCKED: " + message, file=sys.stderr)
        finish(message)
        return 2
    version = subprocess.run([lua, "-v"], capture_output=True, text=True)
    if version.returncode or "Lua 5.1" not in version.stdout + version.stderr:
        message = "Runtime tests require Lua 5.1."
        print("BLOCKED: " + message, file=sys.stderr)
        finish(message)
        return 2
    commands = [[sys.executable, "tools/community/audit_lua_limits.py",
                 "--compiler", compiler, "--enforce"]]
    for ref in args.baseline_ref:
        commands[0].extend(["--baseline-ref", ref])
    commands.extend([lua, path] for path in CONTRACTS)
    commands.append([lua, "tools/community/check_duel_result_meter_runtime.lua", "release"])
    commands.append([sys.executable, "-m", "unittest", "discover",
                     "-s", "tools/community", "-p", "test_*.py", "-v"])
    failed = []
    for cmd in commands:
        print("CHECK:", " ".join(cmd), flush=True)
        try:
            status = subprocess.run(cmd, cwd=ROOT).returncode
        except OSError as exc:
            print("Unable to execute check:", str(exc), file=sys.stderr)
            status = 127
        checks.append({"command": cmd, "exit_code": status})
        if status:
            failed.append((" ".join(cmd), status))
            print("FAIL:", failed[-1], flush=True)
        else:
            print("PASS:", " ".join(cmd), flush=True)
    print(f"Preflight: {len(commands)-len(failed)}/{len(commands)} checks passed")
    report = finish()
    return int(bool(failed) or (bool(os.environ.get("GITHUB_ACTIONS")) and report["state"] != "AUTOMATED PASS"))


if __name__ == "__main__":
    sys.exit(main())
