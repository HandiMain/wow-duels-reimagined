#!/usr/bin/env python3
"""Measure Lua 5.1 compiler resource use; never load or execute addon code."""
import argparse
import collections
import dataclasses
import os
from pathlib import Path
import re
import subprocess
import sys
import io
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "DuelsReimagined"
HEADER = re.compile(r"^(main|function) <.*:(\d+),(\d+)> \(")
COUNTS = re.compile(
    r"^\d+\+? params?, (\d+) slots?, (\d+) upvalues?, (\d+) locals?,"
)
LOCALS = re.compile(r"^locals \((\d+)\) for ")
LOCAL = re.compile(r"^\s*\d+\s+.+?\s+(\d+)\s+(\d+)\s*$")
BUDGET = (40, 150, 180)
# Stock 5.1 config; maxstacksize must remain below MAXSTACK (250).
LIMIT = (60, 200, 249)
# Immutable pre-V25 rollback checkpoint; never auto-raise it on a push.
BASELINE = "18792b6b4d253534dd93fdebe3247c7474ffe129"
METRICS = ("upvalues", "peak live locals", "register slots")


@dataclasses.dataclass(frozen=True)
class Function:
    file: str
    first: int
    last: int
    upvalues: int
    live_locals: int
    slots: int
    declared_locals: int

    @property
    def usage(self):
        return self.upvalues, self.live_locals, self.slots

    @property
    def pressure(self):
        return max(n / cap for n, cap in zip(self.usage, LIMIT))

    @property
    def warning(self):
        return any(n >= cap for n, cap in zip(self.usage, BUDGET))


def peak_live(ranges):
    changes = collections.Counter()
    for start, end in ranges:
        if start > end:
            raise ValueError("invalid local lifetime")
        if start < end:
            changes[start] += 1
            changes[end] -= 1
    live = peak = 0
    for pc in sorted(changes):
        live += changes[pc]
        peak = max(peak, live)
    return peak


def parse_listing(file, listing):
    # luac -l -l prints one header, resource count and debug local table
    # per prototype, including nested functions and the file-level chunk.
    lines = listing.splitlines()
    result = []
    headers = [i for i, line in enumerate(lines) if HEADER.match(line)]
    if not headers:
        raise ValueError("no compiler function headers")
    for start, end in zip(headers, headers[1:] + [len(lines)]):
        match = HEADER.match(lines[start])
        counts = COUNTS.match(lines[start + 1])
        if not counts:
            raise ValueError("unrecognized Lua 5.1 resource line")
        slots, ups, declared = map(int, counts.groups())
        local_start = next(
            (i for i in range(start + 2, end) if LOCALS.match(lines[i])),
            None,
        )
        if local_start is None:
            raise ValueError("missing debug local table")
        count = int(LOCALS.match(lines[local_start]).group(1))
        if count != declared or local_start + count >= end:
            raise ValueError("incomplete debug local table")
        ranges = []
        for line in lines[local_start + 1:local_start + 1 + count]:
            local = LOCAL.match(line)
            if not local:
                raise ValueError("unrecognized local lifetime")
            ranges.append(tuple(map(int, local.groups())))
        result.append(Function(
            file, int(match.group(2)), int(match.group(3)),
            ups, peak_live(ranges), slots, declared
        ))
    return result


def budget_excess(functions):
    # Per-file, per-resource sorted usage above the budget. Independent
    # profiles prevent a larger register count hiding a captured-variable
    # increase. Line numbers may shift without changing compiler pressure.
    by_file = collections.defaultdict(list)
    for f in functions:
        for index, value in enumerate(f.usage):
            if value > BUDGET[index]:
                by_file[(f.file, index)].append(value)
    return {key: sorted(values, reverse=True) for key, values in by_file.items()}


def regressions(previous, current):
    old, new = budget_excess(previous), budget_excess(current)
    errors = []
    for (file, metric), values in sorted(new.items()):
        prior = old.get((file, metric), [])
        for rank, actual in enumerate(values):
            allowed = prior[rank] if rank < len(prior) else BUDGET[metric]
            if actual > allowed:
                errors.append(
                    f"{file}: {METRICS[metric]} pressure #{rank+1}: "
                    f"{actual} exceeds allowed {allowed}"
                )
    return errors


def scan(root, compiler, env):
    addon = root / "addon" / "DuelsReimagined"
    files = sorted(addon.rglob("*.lua"))
    functions, failures = [], []
    if not files:
        return 0, functions, [("addon", "no addon Lua files")]
    for path in files:
        name = path.relative_to(root).as_posix()
        result = subprocess.run(
            [compiler, "-p", "-l", "-l", name],
            cwd=root, capture_output=True, text=True, env=env,
        )
        if result.returncode:
            failures.append((name, result.stderr.strip()))
            continue
        try:
            functions.extend(parse_listing(name, result.stdout))
        except ValueError as err:
            failures.append((name, str(err)))
    return len(files), functions, failures


def scan_baseline(ref, compiler, env):
    # Read a Git tree without switching branches or touching tracked files.
    # Only ordinary Lua archive entries under the expected package are read.
    commit = subprocess.run(
        ["git", "rev-parse", "--verify", ref + "^{commit}"],
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.strip()
    archive = subprocess.run(
        ["git", "archive", "--format=tar", commit, "addon/DuelsReimagined"],
        cwd=ROOT, capture_output=True, check=True,
    ).stdout
    with tempfile.TemporaryDirectory(prefix="duels-lua-baseline-") as directory:
        root = Path(directory)
        with tarfile.open(fileobj=io.BytesIO(archive), mode="r:") as tar:
            for entry in tar:
                if not entry.isfile() or not entry.name.endswith(".lua"):
                    continue
                path = Path(entry.name)
                if (path.is_absolute() or ".." in path.parts
                        or path.parts[:2] != ("addon", "DuelsReimagined")):
                    raise ValueError("unexpected baseline archive path")
                dest = root / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                with tar.extractfile(entry) as source:
                    dest.write_bytes(source.read())
        count, functions, errors = scan(root, compiler, env)
        if errors:
            raise ValueError(f"baseline {commit} failed compilation/listing: {errors[:5]}")
    return commit, count, functions


def self_test():
    listing = """main <test.lua:0,0> (2 instructions, 8 bytes at 0x1)
0+ params, 2 slots, 0 upvalues, 0 locals, 0 constants, 1 function
constants (0) for 0x1:
locals (0) for 0x1:
upvalues (0) for 0x1:

function <test.lua:2,8> (8 instructions, 32 bytes at 0x2)
1 param, 5 slots, 2 upvalues, 4 locals, 1 constant, 0 functions
constants (1) for 0x2:
locals (4) for 0x2:
    0    a    1    9
    1    b    2    4
    2    c    4    8
    3    (for index)    5    7
upvalues (2) for 0x2:
"""
    first, nested = parse_listing("test.lua", listing)
    assert first.usage == (0, 0, 2)
    assert nested.usage == (2, 3, 5)
    assert nested.declared_locals == 4
    assert peak_live([(1, 2), (2, 3)]) == 1
    assert peak_live([(2, 2)]) == 0
    try:
        parse_listing("test.lua", "not a compiler listing")
    except ValueError:
        pass
    else:
        raise AssertionError("invalid listings must fail")
    # A moved function is not a regression. A larger excess, a second
    # above-budget function, and a new risky file all fail independently.
    def fixture(file, line, ups, locals_=20, slots=30):
        return Function(file, line, line+1, ups, locals_, slots, locals_)
    prior = [fixture("a.lua", 1, 53), fixture("a.lua", 7, 42)]
    assert not regressions(prior, [fixture("a.lua", 10, 52), fixture("a.lua", 17, 41)])
    assert regressions(prior, [fixture("a.lua", 1, 54)])
    assert regressions(prior, prior + [fixture("a.lua", 20, 41)])
    assert regressions(prior, [fixture("b.lua", 1, 41)])
    assert regressions(prior, [fixture("a.lua", 1, 39, 151)])
    assert regressions(prior, [fixture("a.lua", 1, 39, 20, 181)])
    assert not regressions([], [fixture("new.lua", 1, 40, 150, 180)])
    print("Lua audit parser and headroom policy self-test: PASS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="luac5.1")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--enforce", action="store_true", help="reject above-budget regressions")
    parser.add_argument("--baseline-ref", action="append", default=[],
                        help="additional comparison commit (requires --enforce)")
    args = parser.parse_args()
    self_test()
    if args.self_test:
        return 0
    env = dict(os.environ, LC_ALL="C")
    try:
        version = subprocess.run(
            [args.compiler, "-v"], capture_output=True, text=True,
            env=env, check=True
        )
    except (OSError, subprocess.SubprocessError) as err:
        print("BLOCKED: Lua 5.1 compiler unavailable:", err, file=sys.stderr)
        return 2
    version_text = (version.stdout + version.stderr).strip()
    if not re.search(r"\bLua 5\.1(?:\.\d+)?\b", version_text):
        print("BLOCKED: expected Lua 5.1, got", version_text, file=sys.stderr)
        return 2
    if args.baseline_ref and not args.enforce:
        parser.error("--baseline-ref requires --enforce")
    # Resolve a relative executable path before compiling a temporary tree.
    import shutil
    compiler = shutil.which(args.compiler)
    if compiler is None:
        print("BLOCKED: compiler not found", file=sys.stderr)
        return 2
    compiler = str(Path(compiler).resolve())
    count, functions, failures = scan(ROOT, compiler, env)
    print(version_text)
    print(f"Files: {count} | failures: {len(failures)} | measured prototypes: {len(functions)}")
    print("File and line range | captured | peak live locals* | register slots")
    print("Warning budgets: 40 / 150 / 180. *Debug-lifetime peak, not compiler parser internals.")
    ordered = sorted(functions, key=lambda f: (-f.pressure, f.file, f.first))
    warnings = [f for f in ordered if f.warning]
    display = list(ordered[:25])
    display.extend(f for f in warnings if f not in display)
    for f in display:
        print(f"{f.file}:{f.first}-{f.last} | {f.upvalues} | {f.live_locals} | {f.slots}"
              + (" | HEADROOM WARNING" if f.warning else ""))
    print(f"Prototypes at/above warning budgets: {len(warnings)}")
    for file, error in failures:
        print(f"FAIL: {file}: {error}", file=sys.stderr)
    if args.enforce and not failures:
        for ref in dict.fromkeys([BASELINE] + args.baseline_ref):
            try:
                commit, baseline_count, previous = scan_baseline(ref, compiler, env)
            except (OSError, ValueError, subprocess.SubprocessError, tarfile.TarError) as err:
                print(f"BLOCKED: baseline {ref}: {err}", file=sys.stderr)
                return 2
            print(f"Headroom baseline: {commit} ({baseline_count} Lua files)")
            errors = regressions(previous, functions)
            for error in errors:
                print("REGRESSION: " + error, file=sys.stderr)
                failures.append(("headroom", error))
    print("Compiler audit:", "FAIL" if failures else "PASS")
    return int(bool(failures))


if __name__ == "__main__":
    sys.exit(main())
