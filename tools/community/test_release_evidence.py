"""Offline contract for release evidence; never infer game verification."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location("preflight", Path(__file__).with_name("preflight.py"))
P = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(P)


class ReleaseEvidenceTests(unittest.TestCase):
    def test_exact_identity_and_no_live_promotion(self):
        commit, tree = "a" * 40, "b" * 40
        result = P.evidence(commit, tree, [{"command": ["lua", "fixture"], "exit_code": 0}], 1)
        self.assertEqual(result["state"], "AUTOMATED PASS")
        self.assertEqual((result["commit"], result["tree"]), (commit, tree))
        self.assertEqual(result["solo_in_game"], "NOT_ASSESSED")
        self.assertEqual(result["multiplayer"], "NOT_ASSESSED")
        self.assertFalse(result["release_authorized"])
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            P.write_evidence(result, root, root / "summary.md")
            self.assertEqual(json.loads((root / "preflight.json").read_text()), result)
            self.assertIn(commit, (root / "preflight.md").read_text())
            self.assertIn("NOT ASSESSED", (root / "summary.md").read_text())

    def test_failure_and_incomplete_never_green(self):
        bad = [{"command": ["lua", "fixture"], "exit_code": 1}]
        result = P.evidence("a", "b", bad, 1)
        self.assertEqual(result["state"], "AUTOMATED FAIL")
        self.assertIn("| FAIL | 1 |", P.render_evidence(result))
        self.assertEqual(P.evidence("a", "b", [], 1)["state"], "BLOCKED")
        self.assertEqual(P.evidence(None, None, bad, 1)["state"], "BLOCKED")
        self.assertEqual(P.evidence("a", "b", [], 1, "Missing compiler")["state"], "BLOCKED")

    def test_push_covers_installable_component_and_notices(self):
        workflow = (P.ROOT / ".github/workflows/community-credits.yml").read_text(encoding="utf-8")
        push = workflow.split("  push:\n", 1)[1].split("  issues:", 1)[0]
        self.assertIn("branches: [main]", push)
        paths = {line.strip()[2:] for line in push.splitlines()
                 if line.strip().startswith("- ")}
        self.assertTrue({
            "addon/DuelsReimagined/**",
            "addon/DuelsReimagined_SoundPacks/**",
            "LICENSE",
            "docs/ASSET_PROVENANCE.md",
            "tools/community/**",
            ".github/workflows/community-credits.yml",
        }.issubset(paths))
        self.assertIn("python3 tools/community/preflight.py", workflow)

    def test_credits_candidate_is_verified_before_export(self):
        workflow = (P.ROOT / ".github/workflows/community-credits.yml").read_text(encoding="utf-8")
        candidate = workflow.split("      - name: Verify a credits update against main", 1)[1]
        candidate, artifact = candidate.split("      - name: Retain exact-build verification evidence", 1)
        self.assertIn("set -euo pipefail", candidate)
        self.assertIn("git diff --quiet -- addon/DuelsReimagined/Community/Credits.lua", candidate)
        self.assertIn("git add -- addon/DuelsReimagined/Community/Credits.lua addon/DuelsReimagined/Core/BuildIdentity.lua", candidate)
        ordered = (
            "python3 tools/community/test_competitive_manifest.py",
            "python3 tools/community/test_build_identity.py --write",
            "git commit -m",
            'python3 tools/community/preflight.py --baseline-ref "$validated_sha"',
            "git fetch origin main",
            'git diff --binary "$validated_sha" HEAD -- addon/DuelsReimagined/Community/Credits.lua > "$evidence_dir/credits.patch"',
        )
        offset = 0
        for marker in ordered:
            offset = candidate.index(marker, offset) + len(marker)
        self.assertNotIn("git push", workflow)
        self.assertIn("contents: read", workflow)
        self.assertNotIn("contents: write", workflow)
        self.assertEqual(candidate.count("git rev-parse origin/main"), 2)
        self.assertNotIn("develop", workflow)
        self.assertIn("credits-candidate", candidate)
        self.assertIn("always()", artifact)
