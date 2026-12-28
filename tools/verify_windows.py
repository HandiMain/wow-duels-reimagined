"""Offline Windows driver for the unmodified Actions verification commands."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import traceback

ROOT = Path(__file__).resolve().parents[1]
BASE = Path(os.environ["LOCALAPPDATA"]) / "DuelsReimagined"
# These scripts are outside preflight and its nested tests. The tournament
# harnesses use load / loadfile with a custom environment (introduced in 5.2).
STANDALONE = {
    "5.1": ("studio_rail_motion", "versus_clash_runtime"),
    "5.4": ("tournament_ceremony", "tournament_ceremony_delivery",
            "tournament_ceremony_protocol", "tournament_spectator_runtime",
            "tournament_world_markers"),
}


def git(root, *args):
    p = subprocess.run(["git", "-c", "core.autocrlf=false", "-c", "core.hooksPath=NUL",
                        *args], cwd=root, capture_output=True)
    if p.returncode:
        raise RuntimeError(f"git {args}: {p.stderr.decode(errors='replace')}")
    return p.stdout.decode().strip()


def resolve(ref):
    return git(ROOT, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}")


def snapshot(root, commit, working):
    # Keep index, new blobs and refs private. Read existing history locally.
    objects = git(ROOT, "rev-parse", "--path-format=absolute", "--git-path", "objects")
    git(root, "init", "--quiet", "--template=")
    os.environ["GIT_ALTERNATE_OBJECT_DIRECTORIES"] = objects
    git(root, "config", "--local", "core.autocrlf", "false")
    git(root, "update-ref", "--no-deref", "HEAD", commit)
    git(root, "read-tree", commit)
    if working:
        # Apply Git's normal Windows text conversion only on input.
        git(root, "--work-tree=" + str(ROOT), "-c", "core.autocrlf=true",
            "-c", "gc.auto=0", "add", "--all", "--", ".")
    tree = git(root, "write-tree")
    git(root, "checkout-index", "--all")
    # Verify the exact bytes used by manifest, package and compiler checks.
    for row in git(root, "ls-tree", "-rz", tree).rstrip("\0").split("\0"):
        meta, name = row.split("\t", 1)
        mode, kind, oid = meta.split()
        if kind != "blob" or mode not in ("100644", "100755"):
            raise ValueError(f"Unsupported snapshot entry: {name}")
        data = (root / name).read_bytes()
        if hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() != oid:
            raise ValueError(f"Checkout bytes differ from Git: {name}")
    return tree


def run_logged(root, log, *args):
    with log.open("wb") as stream:
        return subprocess.run([sys.executable, *args], cwd=root, stdout=stream,
                              stderr=subprocess.STDOUT).returncode


def standalone(root, out, lua_dir, lines):
    passed = 0
    total = sum(map(len, STANDALONE.values()))
    with (out / "standalone.log").open("wb") as stream:
        for version, names in STANDALONE.items():
            exe = (lua_dir if version == "5.1" else BASE / "lua54") / "lua.exe"
            runtime = subprocess.check_output([exe, "-v"], stderr=subprocess.STDOUT).decode().strip()
            lines.append(f"Standalone  {runtime}  {exe}")
            if not runtime.startswith("Lua " + version + "."):
                raise ValueError(f"Expected Lua {version} for {names}")
            for name in names:
                script = f"tools/community/check_{name}.lua"
                stream.write(f"\nCHECK: {exe} {script}\n".encode())
                stream.flush()
                code = subprocess.run([exe, script], cwd=root, stdout=stream,
                                      stderr=subprocess.STDOUT).returncode
                if code:
                    lines.append(f"FAIL  exit {code}  {script}")
                else:
                    passed += 1
    lines.append(f"{'PASS' if passed == total else 'FAIL'}  Standalone Lua {passed}/{total}")
    return passed == total


def publish_retail(root, tree, base):
    # Syncthing watches the parent. Keep its marker and the last good build
    # in place until the complete replacement has been checked.
    share = base / "VerifiedRetail"
    target = share / "DuelsReimagined"
    share.mkdir(exist_ok=True)
    if share.resolve() != share or target.resolve() != target:
        raise ValueError("Unexpected link in the Retail staging path")
    with tempfile.TemporaryDirectory(dir=base) as scratch:
        new = Path(scratch) / "new"
        previous = Path(scratch) / "previous"
        for row in git(root, "ls-tree", "-rz", tree + ":addon/DuelsReimagined").rstrip("\0").split("\0"):
            meta, name = row.split("\t", 1)
            data = (root / "addon/DuelsReimagined" / name).read_bytes()
            if hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest() != meta.split()[-1]:
                raise ValueError(f"Snapshot changed during testing: {name}")
            dest = new / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
        if not (new / "DuelsReimagined.toc").is_file():
            raise ValueError("Missing addon TOC")
        if target.exists():
            if not (base / "retail-managed").is_file():
                raise ValueError("Unmanaged Retail staging folder")
            target.rename(previous)
        try:
            new.rename(target)
        except OSError:
            if previous.exists():
                previous.rename(target)
            raise
        (base / "retail-managed").write_text(tree, encoding="ascii")


def verify(args, out, lines, root):
    for key in ("GITHUB_STEP_SUMMARY", "GITHUB_ACTIONS", "GITHUB_TOKEN", "LUA_INIT",
                "PYTHONOPTIMIZE", "PYTHONPATH", "PYTHONHOME", "GIT_WORK_TREE",
                "GIT_DIR", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY"):
        os.environ.pop(key, None)
    os.environ.update(PYTHONUTF8="1", PYTHONDONTWRITEBYTECODE="1", PYTHONNOUSERSITE="1",
                      GIT_NO_LAZY_FETCH="1", GIT_ALLOW_PROTOCOL="file", GIT_TERMINAL_PROMPT="0")
    lua_dir = args.lua_dir.resolve()
    os.environ["PATH"] = os.pathsep.join([str(lua_dir), str(args.git.resolve().parent),
                                         os.environ["PATH"]])
    lines.extend([f"Python {sys.version.split()[0]}  {sys.executable}",
                  f"{git(ROOT, '--version')}  {shutil.which('git')}"])
    for name in ("lua", "luac"):
        exe = lua_dir / (name + ".exe")
        version = subprocess.check_output([exe, "-v"], stderr=subprocess.STDOUT).decode().strip()
        lines.append(f"{version}  {exe}")
        if not re.match(r"Lua 5\.1\b", version):
            raise ValueError(f"Expected Lua 5.1 for {name}")
    # Some nested tests prefer lua5.1 over lua. Ensure the same runtime is used.
    selected = shutil.which("lua5.1") or shutil.which("lua")
    if not selected or not Path(selected).samefile(lua_dir / "lua.exe"):
        raise ValueError(f"Conflicting Lua on PATH: {selected}")

    commit = resolve(args.ref or "HEAD")
    original = git(ROOT, "rev-parse", commit + "^{tree}")
    previous = resolve(args.baseline or commit + "^")
    lines.append(f"Commit  {commit}")
    tree = snapshot(root, commit, not args.ref)
    changed = tree != original
    refs = list(dict.fromkeys([previous] + ([commit] if changed else [])))
    lines.extend(["Scope   " + ("WORKING TREE (package test uses committed HEAD)"
                              if changed else "exact commit"),
                  f"Tested tree  {tree}", "Additional comparisons  " + ", ".join(refs)])
    print("\n".join(lines), flush=True)
    print("Running localization inventory and full preflight...", flush=True)
    inventory = run_logged(root, out / "inventory.log", "tools/community/inventory_localization.py",
                           "--output", out / "localization-candidates.tsv",
                           "--artwork", out / "localization-artwork.tsv",
                           "--summary", out / "localization-inventory.json",
                           "--worklist", out / "localization-worklist.tsv")
    lines.append(("FAIL" if inventory else "PASS") + "  Localization inventory")
    log = out / "preflight.log"
    status = run_logged(root, log, "tools/community/preflight.py",
                        "--lua", lua_dir / "lua.exe", "--compiler", lua_dir / "luac.exe",
                        *(part for ref in refs for part in ("--baseline-ref", ref)),
                        "--evidence-dir", out)
    if changed:
        md = out / "preflight.md"
        md.write_text(f"**Working tree {tree}. Commit below is the base only.**\n\n"
                      + md.read_text(encoding="utf-8"), encoding="utf-8")
        evidence = out / "preflight.json"
        data = json.loads(evidence.read_text(encoding="utf-8"))
        data.update(scope="AUTOMATED_WORKING_TREE", tested_tree=tree, exact_commit=False)
        evidence.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    extra_lines = []
    try:
        extra_ok = standalone(root, out, lua_dir, extra_lines)
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        extra_lines.append(f"FAIL  Standalone Lua incomplete: {exc}")
        extra_ok = False
    report = json.loads((out / "preflight.json").read_text(encoding="utf-8"))
    text = log.read_text(encoding="utf-8", errors="replace")
    checks = report["checks"]
    passed, total = report["passed"], report["expected"]
    preflight = (not status and report["state"] == "AUTOMATED PASS"
                 and report["commit"] == commit and report["tree"] == original
                 and report["baseline_refs"] == refs and passed == total == len(checks)
                 and total >= 60 and all(row["exit_code"] == 0 for row in checks))
    lines.append(f"{'PASS' if preflight else 'FAIL'}  Preflight {passed}/{total}")
    for row in checks:
        if row["exit_code"]:
            lines.append(f"FAIL  exit {row['exit_code']}  {' '.join(row['command'])}")
    if report["blocker"]:
        lines.append(report["blocker"])
    lines.extend(re.findall(r"^(?:Files:|Prototypes at/above|Headroom baseline:|REGRESSION:).*",
                            text, re.M))
    results = text.partition(" -m unittest discover ")[2]
    ran = re.search(r"^Ran (\d+) tests? in (.+)$", results, re.M)
    count = int(ran[1]) if ran else 0
    # Nested Lua subprocesses write between unittest's test name and "ok".
    # Only a plain final OK rules out skips and expected failures.
    clean = bool(ran and re.match(r"\s*OK\s*\nPASS: ", results[ran.end():]))
    ok = count if clean else len(re.findall(r"^(?:test_\S+ .* \.\.\. )?ok$", results, re.M))
    python_ok = clean and count >= 474
    lines.append(f"{'PASS' if python_ok else 'FAIL'}  Python {ok}/{count} passed"
                 + (f" in {ran[2]}" if ran else " (no complete discovery result)"))
    lines.extend(re.findall(r"^(?:FAILED \(|OK \(|FAIL: test_|ERROR: test_).*", results, re.M))
    if total < 60 or count < 474:
        lines.append("FAIL  Below the required minimum of 60 checks and 474 tests.")
    lines.extend(extra_lines)
    success = not inventory and preflight and python_ok and extra_ok
    if args.local_only:
        lines.append("Local only  Verified Retail folder left unchanged")
    elif (success and not args.ref and (BASE / "retail-sync-enabled").is_file()
            and git(ROOT, "branch", "--show-current") == "develop" and resolve("HEAD") == commit):
        publish_retail(root, tree, BASE)
        lines.append("PASS  Verified Retail folder updated (laptop delivery separate)")
    return success


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref")
    parser.add_argument("--baseline")
    parser.add_argument("--local-only", action="store_true", help="Run all checks without publishing to the Retail sync folder")
    parser.add_argument("--git", type=Path, required=True)
    parser.add_argument("--lua-dir", type=Path, required=True)
    args = parser.parse_args()
    start = time.perf_counter()
    now = datetime.now(timezone.utc)
    out = BASE / "reports" / now.strftime("%Y%m%d-%H%M%S-%fZ")
    out.mkdir(parents=True)
    print(f"Reports  {out}", flush=True)
    lines = [f"UTC  {now.isoformat()}"]
    try:
        with tempfile.TemporaryDirectory(prefix="dr-") as tmp:
            success = verify(args, out, lines, Path(tmp))
    except Exception as exc:
        (out / "error.log").write_text(traceback.format_exc(), encoding="utf-8")
        lines.append(f"FAIL  {exc} (see error.log)")
        success = False
    lines.insert(0, ("PASS" if success else "FAIL") + "  Duels Reimagined automated verification")
    lines.extend([f"Elapsed  {time.perf_counter() - start:.2f} seconds", f"Reports  {out}",
                  "Automated checks only. Live clients and release approval remain separate."])
    summary = "\n".join(lines) + "\n"
    (out / "summary.txt").write_text(summary, encoding="utf-8")
    print(summary)
    return int(not success)


if __name__ == "__main__":
    sys.exit(main())
