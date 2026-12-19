"""Native-handle arbitration and click feedback tests."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]

class AudioPlaybackTests(unittest.TestCase):
    def test_runtime_contracts(self):
        lua = shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        for file in ("check_audio_playback_runtime.lua", "check_interface_audio_runtime.lua", "check_sound_selection_runtime.lua"):
            with self.subTest(file=file):
                subprocess.run([lua, "tools/community/" + file], cwd=ROOT, check=True)

    def test_one_handle_owner(self):
        base = ROOT / "addon/DuelsReimagined"
        toc = (base / "DuelsReimagined.toc").read_text()
        self.assertLess(toc.index("Core\\AudioPlayback.lua"), toc.index("Core\\CountdownAudio.lua"))
        self.assertLess(toc.index("Core\\AudioPlayback.lua"), toc.index("Core\\InterfaceAudio.lua"))
        for file in ("Core/InterfaceAudio.lua", "Core/CountdownAudio.lua", "UI/Notifications.lua"):
            src = (base / file).read_text()
            self.assertIn("Audio.Play(", src)
            self.assertNotIn("pcall(StopSound", src)
            self.assertNotIn("pcall(PlaySoundFile", src)
        owner = (base / "Core/AudioPlayback.lua").read_text()
        self.assertNotIn("CreateFrame(", owner)
        # One-shot sound limits belong to this owner, not to an update loop.
        self.assertNotIn("OnUpdate", owner)
        self.assertNotIn("NewTicker", owner)
        self.assertIn("C_Timer.NewTimer", owner)
        self.assertIn("if slots[lane]~=entry then return end", owner)

if __name__ == "__main__":
    unittest.main()
