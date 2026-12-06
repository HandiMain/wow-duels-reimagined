#!/usr/bin/env python3
"""Offline candidate-string inventory. Not a complete translation catalog.

Review source locations: output includes internal literals, assets, IDs and
comments. Dynamic phrases and text embedded in artwork need manual review.
"""
import argparse
import csv
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2] / "addon"
QUOTED = re.compile(r'"(?:\\.|[^"\\\n])*"|\x27(?:\\.|[^\x27\\\n])*\x27')

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="TSV file; defaults to stdout")
    args = parser.parse_args()
    stream = args.output.open("w", encoding="utf-8", newline="") if args.output else sys.stdout
    try:
        writer = csv.writer(stream, delimiter="\t")
        writer.writerow(("file", "line", "candidate", "source"))
        for path in sorted(ROOT.rglob("*")):
            if path.suffix.lower() not in {".lua", ".xml", ".toc"}:
                continue
            for number, line in enumerate(path.read_text(encoding="utf-8-sig", errors="replace").splitlines(), 1):
                for match in QUOTED.finditer(line):
                    literal = match.group()
                    if any(c.isalpha() for c in literal):
                        writer.writerow((path.relative_to(ROOT).as_posix(), number, literal, line.strip()))
    finally:
        if args.output:
            stream.close()

if __name__ == "__main__":
    main()
