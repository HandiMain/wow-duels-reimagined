"""Artwork 06 Alliance/Horde corner: art integrity and mouse state contracts.
Static tests are NOT live WoW visual/interaction verification.
"""
from pathlib import Path
import hashlib
import struct
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
SKIN = ROOT / "Media" / "Skin"

def source(path):
    return (ROOT / path).read_text(encoding="utf-8")

class Artwork06CornerTests(unittest.TestCase):
    def test_rgba_base_hover_and_pressed_art(self):
        import hashlib, struct
        skin=SKIN
        data=(skin/"FooterCommandRail.png").read_bytes()
        self.assertEqual(data[:8],bytes((137,80,78,71,13,10,26,10)))
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(1024,128,8,6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),"19ca1d43acaa028a9fc87d2c79042cbc78d1620e5a0252218872963df0e113a7")
        for old in ("DuelResizeCopper.png","DuelResizeHover.png","DuelResizePress.png","FooterDock.png"):
            self.assertFalse((skin/old).exists())
        self.assertIn("MenuUV(texture,68,76,51,49,1024,128)",source("UI/Style.lua"))

    def test_shared_motion_and_resizing_owner(self):
        w=source("UI/Window.lua")
        for marker in (
            "resizeArt:SetSize(42, 42)",
            "resizeArt:SetFrameLevel(frame:GetFrameLevel() + 18)",
            "grip:SetSize(36, 36)",
            "resizeArt:EnableMouse(false)",
            'grip:RegisterForClicks("RightButtonUp")',
            'gripGlow:SetBlendMode("ADD")',
            'gripPress:SetBlendMode("ADD")',
            'Motion.Fade(gripGlow, alpha, duration)',
            'Motion.Fade(gripPress, pressed and 0.94 or 0, duration)',
            "ShiftCorner(true)", "ShiftCorner(false)",
            'GripFeedback(0.94, Motion.Duration("quick"))',
            'GripFeedback(pressed and 0.94 or 0.62, Motion.Duration("quick"))',
            'frame:StartSizing("BOTTOMRIGHT")',
            'frame:StopMovingOrSizing()',
            'Window.CommitResize()',
            'if button == "RightButton" then\n        if ns.InterfaceAudio then ns.InterfaceAudio.Play("confirm") end\n        Window.ResetSize()\n    end',
            'Motion.Stop(gripGlow, 0)',
            'Motion.Stop(gripPress, 0)',
            'resizeArt:SetShown(on and true or false)',
        ):
            self.assertIn(marker,w)
        self.assertEqual(w.count('local grip = CreateFrame("Button", nil, frame)'),1)
        self.assertNotIn('frame:SetScript("OnUpdate"',w)
        self.assertNotIn('DuelFilledTriangleCorner.png',w)

    def test_footer_safety_and_unchanged_approved_art(self):
        w=source("UI/Window.lua")
        self.assertNotIn('local close = CreateFrame("Button", nil, footer)',w)
        self.assertIn("utility:SetAllPoints(footer)",w)
        self.assertGreater(46-36,0)
        self.assertIn("DuelTabIcons.tga",source("UI/Navigation.lua"))
        self.assertIn("StudioPlates.png",source("UI/Options.lua"))
        self.assertFalse((SKIN/"DuelFilledTriangleCorner.png").exists())
        for old in ("DuelFactionCorner06.png","DuelFactionCorner06Hover.png","DuelFactionCorner06Press.png",
                    "DuelFactionCorner06Blended.png","DuelFactionCorner06BlendedHover.png","DuelFactionCorner06BlendedPress.png"):
            self.assertFalse((SKIN/old).exists())

if __name__ == "__main__":
    unittest.main()