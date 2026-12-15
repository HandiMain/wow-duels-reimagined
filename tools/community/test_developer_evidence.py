"""Run diagnostic contracts independently of unrelated UI regression fixtures."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]

class DeveloperEvidenceTests(unittest.TestCase):
    def test_developer_support_report_runtime(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        result = subprocess.run([lua, "tools/community/check_diagnostics_runtime.lua"],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Developer evidence V8: PASS", result.stdout)
