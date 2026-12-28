"""Version/archive contract; --release is an explicit preparation check, not publication."""
from pathlib import Path
from datetime import date
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addon" / "DuelsReimagined"
VERSION = re.compile(r"(?:0|[1-9]\d?)\.(?:0|[1-9]\d{0,2})\.(?:0|[1-9]\d{0,2})\Z")

def metadata(toc):
    result = {}
    for key in ("Version", "X-DR-Channel"):
        values = re.findall(r"^## " + re.escape(key) + r": ([^\r\n]+)$", toc, re.M)
        if len(values) != 1:
            raise ValueError("Expected exactly one " + key)
        result[key] = values[0]
    if not VERSION.fullmatch(result["Version"]) or result["X-DR-Channel"] not in {"beta", "dev", "release"}:
        raise ValueError("Invalid version or channel")
    return result["Version"], result["X-DR-Channel"]

def verify_release(toc, notes, ledger):
    version, channel = metadata(toc)
    if channel != "release":
        raise ValueError("Not a release-channel package")
    # Catalogue entries use the documented key/id/version header and a
    # published marker. No candidate records are allowed in main packages.
    if re.search(r"\bcandidate\s*=\s*true\b", notes):
        raise ValueError("Candidate notes remain in release package")
    headings = re.findall(r"^## \[(\d+\.\d+\.\d+)\] - (\d{4}-\d{2}-\d{2})$", ledger, re.M)
    if not headings or headings[0][0] != version:
        raise ValueError("Latest archived changelog must match version")
    records = re.split(r'\n\s*\{\s*\n\s*key\s*=', notes)[1:]
    versions, ids = [], []
    for record in records:
        v = re.search(r'\bversion\s*=\s*"v?(\d+\.\d+\.\d+)"', record)
        i = re.search(r'\bid\s*=\s*"([^"]+)"', record)
        d = re.search(r'\bdate\s*=\s*"(\d{4}-\d{2}-\d{2})"', record)
        if not v or not i or not d or not re.search(r'\bdemo\s*=\s*false\b', record):
            raise ValueError("Release catalogue needs version, stable ID, ISO date, and demo=false")
        if not VERSION.fullmatch(v[1]):
            raise ValueError("Invalid release catalogue version")
        date.fromisoformat(d[1])
        # Each published version must own real theme-matched artwork; do not
        # allow one release to silently reference another version's art.
        arts = [p.replace("\\\\", "/") for p in re.findall(r'\bpath\s*=\s*"([^"]+)"', record)]
        prefix = "Artwork/PatchNotes/" + v[1] + "/"
        if not arts or "hero" not in record or any(not p.startswith(prefix) or ".." in p or not p.endswith((".png", ".tga", ".blp")) for p in arts):
            raise ValueError("Published notes require version-owned artwork")
        versions.append((v[1], d[1])); ids.append(i[1])
    if not versions or versions[0] != headings[0]:
        raise ValueError("Latest released notes must match archived version/date")
    if len(set(ids)) != len(ids) or len({v for v, _ in versions}) != len(versions):
        raise ValueError("Duplicate release ID/version")
    if versions != headings:
        raise ValueError("Published changelog and game catalogue history differ")
    if [v for v,_ in versions] != sorted((v for v,_ in versions), key=lambda v:tuple(map(int,v.split("."))),reverse=True):
        raise ValueError("Release archive must be newest first")
    return version

def verify_launch_calendar(version, storage):
    # The first public release must never inherit the temporary rehearsal epoch.
    if version == "1.0.0" and re.findall(r"^local PEER_EPOCH=(\d+)\b", storage, re.M) != ["1798416000"]:
        raise ValueError("Restore the December 28 launch season before release")

def verify_no_meter_probe(toc):
    if "DuelMeterResearch.lua" in toc:
        raise ValueError("Remove temporary meter research from release build")

class ReleaseVersionTests(unittest.TestCase):
    def test_release_refuses_meter_probe(self):
        verify_no_meter_probe("Core\\CombatReviewMetrics.lua")
        with self.assertRaises(ValueError):
            verify_no_meter_probe("Core\\DuelMeterResearch.lua")

    def test_launch_calendar_rejects_rehearsal(self):
        verify_launch_calendar("1.0.0", "local PEER_EPOCH=1798416000")
        verify_launch_calendar("1.0.0", (ADDON/"Core/CompetitiveStorage.lua").read_text())
        verify_no_meter_probe((ADDON/"DuelsReimagined.toc").read_text())
        with self.assertRaises(ValueError):
            verify_launch_calendar("1.0.0", "local PEER_EPOCH=1798156800")
        with self.assertRaises(ValueError):
            verify_launch_calendar("1.0.0", "local PEER_EPOCH=1797292800")
        with self.assertRaises(ValueError):
            verify_launch_calendar("1.0.0", "")

    def test_metadata_and_unreleased_ledger(self):
        toc = (ADDON/"DuelsReimagined.toc").read_text()
        v, c = metadata(toc)
        notes = (ADDON/"UI/PatchNotesData.lua").read_text()
        ledger = (ROOT/"CHANGELOG.md").read_text()
        if c == "release":
            self.assertEqual(verify_release(toc, notes, ledger), v)
            verify_launch_calendar(v, (ADDON/"Core/CompetitiveStorage.lua").read_text())
            verify_no_meter_probe(toc)
        else:
            self.assertIn("## [Unreleased]", ledger)
        self.assertIn("Core\\UpdateNotices.lua\nCore\\Presence.lua", toc)

    def test_guard_rejects_candidate_and_mismatches(self):
        toc = "## Version: 1.0.0\n## X-DR-Channel: release\n"
        notes = '\n{\n key = "release-1", id = "release-1", version = "v1.0.0", date = "2026-12-25", demo = false,\n hero={left={path="Artwork/PatchNotes/1.0.0/Hero.png"}},\n},\n'
        ledger = "## [1.0.0] - 2026-12-25\n"
        self.assertEqual(verify_release(toc, notes, ledger), "1.0.0")
        for a,b,c in [(toc.replace("release","beta"),notes,ledger),
                      (toc,notes.replace("demo = false","candidate = true"),ledger),
                      (toc,notes,ledger.replace("1.0.0","1.0.1")),
                      (toc,notes.replace("2026-12-25","2026-12-26"),ledger),
                      (toc,notes+notes,ledger),
                      (toc,notes.replace("Artwork/PatchNotes/1.0.0/","Artwork/PatchNotes/0.9.0/"),ledger)]:
            with self.assertRaises(ValueError):
                verify_release(a,b,c)
        for bad in ["01.0.0","1.0","1.0.0-beta","1.1000.0"]:
            with self.assertRaises(ValueError):
                metadata(toc.replace("1.0.0",bad))

if __name__ == "__main__":
    if sys.argv[1:] == ["--release"]:
        try:
            version=verify_release((ADDON/"DuelsReimagined.toc").read_text(),
                (ADDON/"UI/PatchNotesData.lua").read_text(), (ROOT/"CHANGELOG.md").read_text())
            verify_launch_calendar(version, (ADDON/"Core/CompetitiveStorage.lua").read_text())
            verify_no_meter_probe((ADDON/"DuelsReimagined.toc").read_text())
        except ValueError as exc:
            raise SystemExit("Release guard: BLOCKED — "+str(exc))
        print("Release metadata/archive guard passed for "+version+"; full preflight, live evidence and explicit approval still required.")
    else:
        unittest.main()
