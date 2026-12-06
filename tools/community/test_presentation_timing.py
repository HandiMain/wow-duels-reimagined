"""B05 timing contracts and detached Lua regression tests."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]

class PresentationTimingTests(unittest.TestCase):
    def test_detached_runtime(self):
        lua = shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        subprocess.run([lua, "tools/community/check_presentation_timing_runtime.lua"], cwd=ROOT, check=True)

    def test_load_order_and_existing_owners(self):
        base = ROOT / "addon/DuelsReimagined"
        toc = (base / "DuelsReimagined.toc").read_text()
        self.assertLess(toc.index("Core\\PresentationTiming.lua"), toc.index("Core\\Settings.lua"))
        self.assertLess(toc.index("UI\\PresentationTimingUI.lua"), toc.index("UI\\OptionsPreview.lua"))
        countdown = (base / "UI/DuelCountdown.lua").read_text()
        self.assertIn('ShowStage(shown,.90)', countdown)
        self.assertIn('Arm(.94)', countdown)
        self.assertIn('ShowStage(tostring(stage),math.min(.95,nextIn))', countdown)
        self.assertIn('Arm(nextIn)', countdown)
        for file in ("UI/PresentationTimingUI.lua", "Core/PresentationTiming.lua"):
            src = (base / file).read_text()
            self.assertNotIn('SetScript("OnUpdate"', src)
            self.assertNotIn("SendAddonMessage", src)

if __name__ == "__main__":
    unittest.main()
