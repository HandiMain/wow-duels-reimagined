"""Independent character preference migration and isolation contracts."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]

class CharacterPreferenceTests(unittest.TestCase):
    def test_character_preferences_runtime(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        result = subprocess.run([lua, "tools/community/check_character_preferences.lua"],
                                cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Character preferences: PASS", result.stdout)
