"""Verify narrow live-adapter recovery with isolated simulated globals."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]

class CharacterOwnerRecoveryTests(unittest.TestCase):
    def test_owner_recovery_runtime(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        result = subprocess.run([lua, "tools/community/check_character_owner_recovery.lua"],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Character owner recovery: PASS", result.stdout)
