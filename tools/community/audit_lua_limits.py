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
    print("Lua audit parser self-test: PASS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="luac5.1")
    parser.add_argument("--self-test", action="store_true")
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
    files = sorted(ADDON.rglob("*.lua"))
    if not files:
        print("BLOCKED: no addon Lua files", file=sys.stderr)
        return 2
    functions, failures = [], []
    for path in files:
        name = path.relative_to(ROOT).as_posix()
        result = subprocess.run(
            [args.compiler, "-p", "-l", "-l", name],
            cwd=ROOT, capture_output=True, text=True, env=env,
        )
        if result.returncode:
            failures.append((name, result.stderr.strip()))
            continue
        try:
            functions.extend(parse_listing(name, result.stdout))
        except ValueError as err:
            failures.append((name, str(err)))
    print(version_text)
    print(f"Files: {len(files)} | failures: {len(failures)} | measured prototypes: {len(functions)}")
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
    print("Compiler audit:", "FAIL" if failures else "PASS")
    return int(bool(failures))


if __name__ == "__main__":
    sys.exit(main())
