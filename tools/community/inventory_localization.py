#!/usr/bin/env python3
"""Offline contextual localization inventory; not a coverage or translation claim.

Every Lua source literal is a review candidate (including internal tokens).
Keep exact source and location; never auto-promote a candidate into a locale.
Long strings and comments are lexed separately. Art needs human review.
"""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2] / "addon"
TOKEN = re.compile(
    r"(?P<long_comment>--\[(?P<ceq>=*)\[.*?\](?P=ceq)\])"
    r"|(?P<comment>--[^\n]*)"
    r"|(?P<long_string>\[(?P<seq>=*)\[.*?\](?P=seq)\])"
    r"""|(?P<quoted>"(?:\\[\s\S]|[^"\\])*"|'(?:\\[\s\S]|[^'\\])*')""",
    re.DOTALL,
)
# Names of observed helpers are hints only. In particular, Style.Text,
# ordinary Text constructors and string.format do not prove localization.
LOOKUP = re.compile(
    r"(?:(?<![\w.:])(?:L|F|Tr|Fmt)\b|"
    r"\b(?:[A-Za-z_]\w*\.)*Localization\."
    r"(?:Text|Format|HandbookText|HandbookFormat))\s*\(\s*$"
)
BIND = re.compile(r"\b(?:[A-Za-z_]\w*\.)*Localization\.Bind\s*\([^,\n]+,\s*$")
BIND_ALIAS = re.compile(r"(?<![\w.:])(?:Bind|BindText)\s*\([^,\n]+,\s*$")
# Only direct render call signatures, not arbitrary fields named "title".
RENDER = re.compile(r"(?:\bSetText|\bSetFormattedText|\bAddLine|\bAddMessage|\bSetLabel)\s*\(\s*$")
IMAGE = {".png", ".blp", ".tga", ".jpg", ".jpeg", ".webp"}

FIELDS = ("file", "line", "candidate", "source", "end_line", "kind", "surface", "review")
ART_FIELDS = ("file", "bytes", "review")


def surface(path):
    parts = Path(path).parts
    return parts[1] if len(parts) > 2 else "Metadata"


def rows_for_lua(path, text):
    lines = text.splitlines()
    line, cursor = 1, 0
    for m in TOKEN.finditer(text):
        line += text.count("\n", cursor, m.start())
        end_line = line + m.group().count("\n")
        if m.lastgroup in {"quoted", "long_string"}:
            raw = m.group()
            # Preserve exact literal spelling, including escapes and long
            # delimiters. A translator needs context, not an inferred key.
            prefix = text[max(0, m.start() - 240):m.start()]
            kind = "literal_review"
            if BIND.search(prefix):
                kind = "explicit_static_binding"
            elif LOOKUP.search(prefix) or BIND_ALIAS.search(prefix):
                kind = "possible_lookup"
            elif RENDER.search(prefix):
                kind = "direct_render_review"
            yield (path, line, raw, lines[line - 1].strip(), end_line,
                   kind, surface(path), "needs_context_review")
        line, cursor = end_line, m.end()


def rows_for_metadata(path, text):
    # TOC title/notes can be unquoted; XML can have text outside attributes.
    # Preserve the entire line instead of guessing its display semantics.
    for i, line in enumerate(text.splitlines(), 1):
        if line.strip():
            yield (path, i, line.strip(), line.strip(), i,
                   "metadata_review", surface(path), "needs_context_review")


def inventory(root):
    root = Path(root)
    rows, artwork, source_files = [], [], []
    for path in sorted(root.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(root).as_posix()
        suffix = path.suffix.lower()
        if suffix in {".lua", ".xml", ".toc"}:
            text = path.read_text(encoding="utf-8-sig")
            source_files.append(rel)
            rows.extend(rows_for_lua(rel, text) if suffix == ".lua"
                        else rows_for_metadata(rel, text))
        elif suffix in IMAGE:
            artwork.append((rel, path.stat().st_size, "inspect_for_embedded_text"))
    return rows, artwork, source_files


def write_tsv(path, fields, rows):
    if path:
        with path.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.writer(stream, delimiter="\t")
            writer.writerow(fields)
            writer.writerows(rows)
    else:
        writer = csv.writer(sys.stdout, delimiter="\t")
        writer.writerow(fields)
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, help="Candidate TSV; defaults to stdout")
    parser.add_argument("--artwork", type=Path, help="Artwork review TSV")
    parser.add_argument("--summary", type=Path, help="JSON review inventory, not coverage")
    args = parser.parse_args()
    rows, artwork, source_files = inventory(args.root)
    write_tsv(args.output, FIELDS, rows)
    if args.artwork:
        write_tsv(args.artwork, ART_FIELDS, artwork)
    report = {
        "scope": "CANDIDATE_INVENTORY_ONLY",
        "source_files": source_files,
        "source_file_count": len(source_files),
        "candidate_occurrences": len(rows),
        "by_kind": dict(sorted(Counter(row[5] for row in rows).items())),
        "by_surface": dict(sorted(Counter(row[6] for row in rows).items())),
        "artwork_review_count": len(artwork),
        "coverage_verified": False,
        "limitations": [
            "Literals include non-display keys, paths, format fragments and unused branches.",
            "Possible lookup markers require review: local alias ownership is not inferred.",
            "Dynamic strings and composed phrases must be traced at their renderers.",
            "Images require visual inspection; filenames do not establish embedded text.",
        ],
    }
    if args.summary:
        args.summary.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n",
                                encoding="utf-8")
    print("Localization inventory: %d source files, %d candidate occurrences, %d artwork files (not coverage)"
          % (len(source_files), len(rows), len(artwork)), file=sys.stderr)


if __name__ == "__main__":
    main()
