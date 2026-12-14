#!/usr/bin/env python3
"""Compare voluntarily submitted support reports locally; no network or tracking."""
import argparse
import collections
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "DuelsReimagined"
MAX_BYTES = 65536
HEADER = re.compile(r"Duels Reimagined Support Report \| v[2345678]")
KNOWN = set(re.findall(r'Check\("([^"]+)","health"', (ADDON / "Core/Diagnostics.lua").read_text()))
KNOWN.update(("Duel final dispatch", "Local history events", "Combat Review events", "Result card events"))
KNOWN = {"Health / " + name for name in KNOWN} | {"Incident ledger", "Diagnostic triage"}
settings = (ADDON / "Core/Settings.lua").read_text()
schema = settings.split("local schema={", 1)[1].split("local keys,labels=", 1)[0]
LABELS = {label for _, label in re.findall(r'\{"([a-z_]+)","([^"]+)"\}', schema)}
PEER = set(re.findall(r'\["([a-z_]+)"\]=true', settings.split("local peerCodes=",1)[1].split("\n",1)[0]))
REASONS = set(re.findall(r'\["([a-z_]+)"\]=true', settings.split("local duelReasons=",1)[1].split("\n",1)[0]))
SOURCES = set(re.findall(r'\["([A-Za-z0-9_/-]+)"\]=true', settings.split("local sourceFiles=",1)[1].split("\n",1)[0]))

def analyze(paths):
    seen = set()
    clients = collections.Counter()
    issues = collections.Counter()
    histories = collections.Counter()
    peer = collections.Counter()
    duel_end = collections.Counter()
    errors = collections.Counter()
    invalid = duplicates = accepted = 0
    for path in paths:
        try:
            with Path(path).open("rb") as f:
                raw = f.read(MAX_BYTES + 1)
            if len(raw) > MAX_BYTES:
                raise ValueError()
            lines = raw.decode("utf-8").strip().splitlines()
            if len(lines) < 15 or not HEADER.fullmatch(lines[0]) or lines[1] not in ("Client: retail", "Client: forever", "Client: unknown"):
                raise ValueError()
        except (OSError, UnicodeError, ValueError):
            invalid += 1
            continue
        digest = hashlib.sha256("\n".join(lines).encode()).digest()
        if digest in seen:
            duplicates += 1
            continue
        seen.add(digest)
        accepted += 1
        client = lines[1][8:]
        clients[client] += 1
        report_issues, report_history, report_peer, report_duel, report_error = set(), set(), set(), set(), set()
        for line in lines[15:]:
            m = re.fullmatch(r"(FAIL|WARN) \| (.*?) \| (?:unavailable|\d+\.\d\d ms)", line)
            if m and m[2] in KNOWN:
                report_issues.add(m[1] + " | " + m[2])
            label, sep, count = line.rpartition(": ")
            if sep and label in LABELS and count.isascii() and count.isdecimal() and len(count) <= 6 and 1 <= int(count) <= 699993:
                report_history.add(label)
            m = re.fullmatch(r"Sequence \| peer \| ([a-z_]+)", line)
            if m and m[1] in PEER:
                report_peer.add(m[1])
            m = re.fullmatch(r"Sequence \| duel_(?:issue|end) \| (.{1,600})", line)
            if m:
                tokens = m[1].split(",")
                parts = [re.fullmatch(r"([a-z_]+)@(?:\?|\d{1,4})", x) for x in tokens]
                if 1 <= len(parts) <= 12 and all(x and x[1] in REASONS for x in parts):
                    report_duel.add(parts[-1][1])
            m = re.fullmatch(r"Sequence \| error \| (native_error|external_error|lua_warning)@([A-Za-z0-9_/-]+):([0-9]{1,5})", line)
            if m and m[2] in SOURCES and int(m[3]) > 0:
                report_error.add(m[1] + "@" + m[2] + ":" + str(int(m[3])))
        issues.update(report_issues)
        histories.update(report_history)
        peer.update(report_peer)
        duel_end.update(report_duel)
        errors.update(report_error)
    return {
        "note": "Untrusted submitted observations; counts are distinct report occurrences, not players or total events. Overlapping histories are not summed. Header screening is not authentication.",
        "accepted_reports": accepted, "duplicate_files": duplicates, "invalid_files": invalid,
        "clients": dict(clients), "warning_or_failure_reports": dict(issues.most_common()),
        "reports_with_history_category": dict(histories.most_common()), "reports_with_peer_sequence": dict(peer.most_common()),
        "reports_with_duel_end_reason": dict(duel_end.most_common()), "reports_with_error_location": dict(errors.most_common()),
    }

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reports", nargs="+", type=Path)
    args = parser.parse_args()
    print(json.dumps(analyze(args.reports), indent=2, sort_keys=True))
