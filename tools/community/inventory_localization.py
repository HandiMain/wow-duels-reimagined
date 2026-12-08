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



# Translation worklist: group exact decoded source keys, retaining the
# contextual inventory as the complete occurrence-level review authority.
# Priority is a review order, NEVER permission to register a translation.
WORK_FIELDS = ("source_key", "priority", "occurrences", "first_location",
               "first_context", "locations", "review")


def decode_literal(raw):
    """Decode the supported Lua 5.1 literal forms without executing code."""
    long = re.fullmatch(r"\[(=*)\[(.*?)\]\1\]", raw, re.DOTALL)
    if long:
        value = long.group(2)
        return value[1:] if value.startswith("\n") else value
    if len(raw) < 2 or raw[0] not in "'\"" or raw[-1] != raw[0]:
        return None
    content = raw[1:-1]
    result = bytearray()
    escapes = {"a": "\a", "b": "\b", "f": "\f", "n": "\n",
               "r": "\r", "t": "\t", "v": "\v", "\\": "\\",
               '"': '"', "'": "'", "\n": "\n"}
    i = 0
    while i < len(content):
        c = content[i]
        i += 1
        if c != "\\":
            result.extend(c.encode("utf-8"))
            continue
        if i >= len(content):
            return None
        c = content[i]
        if c in escapes:
            result.extend(escapes[c].encode("utf-8"))
            i += 1
        elif c in "0123456789":
            match = re.match(r"[0-9]{1,3}", content[i:])
            value = int(match.group())
            if value > 255:
                return None
            result.append(value)
            i += len(match.group())
        else:
            # Unknown or client-specific escapes require manual review.
            return None
    try:
        return result.decode("utf-8")
    except UnicodeDecodeError:
        return None


def authored_candidate(row):
    """Prioritize reviewed static content shapes, not arbitrary name fields.

    These structures are consumed by the corresponding localized renderers.
    Context is retained for every occurrence; this is not a semantic proof.
    """
    path, _, raw, line = row[:4]
    quoted = [m.group() for m in TOKEN.finditer(line)
              if m.lastgroup in {"quoted", "long_string"}]

    def field(names):
        return re.search(r"\b(?:" + names + r")\s*=\s*" + re.escape(raw), line) is not None

    if path == "DuelsReimagined/UI/HandbookContent.lua":
        return field("short") if "key=" in line else True
    if path == "DuelsReimagined/Core/Achievements.lua":
        return ("A.Categories=" in line or
                (line.startswith("{") and len(quoted) >= 5 and raw in quoted[1:4]))
    if path == "DuelsReimagined/Core/DuelistTitles.lua":
        return any(raw == quoted[i] for i in range(1, len(quoted), 2)) if line.startswith("{") else False
    if path == "DuelsReimagined/Core/Challenges.lua":
        return field("name|kind") or (
            re.match(r"\w+=\{[\"']", line) is not None
            and len(quoted) == 3 and raw in quoted[:2])
    if path == "DuelsReimagined/Core/DuelistCollections.lua":
        if re.match(r"(Background|Lore)\(", line):
            return raw in quoted[1:3]
        if line.startswith('{"border",') or line.startswith("catalog[#catalog+1]={"):
            return len(quoted) >= 3 and raw == quoted[2]
    if path == "DuelsReimagined/UI/PatchNotesData.lua":
        return field("title|navTitle|summary|overview|description|category") or (
            line.startswith(('"', "'")) and len(quoted) == 1)
    if path == "DuelsReimagined/Core/AbilityKnowledge.lua":
        return (line.startswith(("Retail(", "Forever(")) and raw in quoted[-2:]) or (
            line.startswith("local names=") and raw in quoted)
    return False


def translation_worklist(rows):
    groups = {}
    priority_order = {"lookup_review": 0, "authored_content_review": 1,
                      "direct_render_review": 2, "other_literal_review": 3,
                      "manual_decode_review": 4}
    for row in rows:
        path, line, raw, context, end, kind = row[:6]
        if kind == "metadata_review":
            continue  # retained in the complete candidate inventory
        key = decode_literal(raw)
        if key is None:
            key, priority = raw, "manual_decode_review"
            identity = ("raw", key)
        else:
            if not key.strip():
                continue  # retained in the complete occurrence inventory
            identity = ("decoded", key)
            if kind in {"possible_lookup", "explicit_static_binding"}:
                priority = "lookup_review"
            elif authored_candidate(row):
                priority = "authored_content_review"
            elif kind == "direct_render_review":
                priority = "direct_render_review"
            else:
                priority = "other_literal_review"
        location = f"{path}:{line}" + (f"-{end}" if end != line else "")
        if identity not in groups:
            groups[identity] = [key, priority, 0, location, context, []]
        item = groups[identity]
        item[2] += 1
        if location not in item[5]:
            item[5].append(location)
        if priority_order[priority] < priority_order[item[1]]:
            item[1], item[3], item[4] = priority, location, context
    ordered = sorted(groups.values(), key=lambda item: (
        priority_order[item[1]], item[0].casefold(), item[0]))
    return [(key, priority, count, location, context, "; ".join(locations),
             "needs_context_review")
            for key, priority, count, location, context, locations in ordered]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, help="Candidate TSV; defaults to stdout")
    parser.add_argument("--artwork", type=Path, help="Artwork review TSV")
    parser.add_argument("--summary", type=Path, help="JSON review inventory, not coverage")
    parser.add_argument("--worklist", type=Path, help="Deduplicated contextual translation review TSV")
    args = parser.parse_args()
    rows, artwork, source_files = inventory(args.root)
    write_tsv(args.output, FIELDS, rows)
    if args.artwork:
        write_tsv(args.artwork, ART_FIELDS, artwork)
    worklist = translation_worklist(rows)
    if args.worklist:
        write_tsv(args.worklist, WORK_FIELDS, worklist)
    report = {
        "scope": "CANDIDATE_INVENTORY_ONLY",
        "source_files": source_files,
        "source_file_count": len(source_files),
        "candidate_occurrences": len(rows),
        "by_kind": dict(sorted(Counter(row[5] for row in rows).items())),
        "by_surface": dict(sorted(Counter(row[6] for row in rows).items())),
        "artwork_review_count": len(artwork),
        "distinct_worklist_candidates": len(worklist),
        "worklist_by_priority": dict(sorted(Counter(row[1] for row in worklist).items())),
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
