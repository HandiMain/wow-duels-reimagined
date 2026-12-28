"""Approved copper Artwork 03 corner: native graphic and interaction checks.

These tests verify packaged pixels and Lua contracts; only WoW verifies visuals.
"""
from pathlib import Path
import hashlib
import struct
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
SKIN = ROOT/"Media"/"Skin"

def source(filename):
    return (ROOT/filename).read_text(encoding="utf-8")

class ApprovedCorner03Tests(unittest.TestCase):
    def test_source_extracted_copper_filigree_and_distinct_state_layers(self):
        import hashlib, struct
        skin=SKIN
        data=(skin/"FooterCommandRail.png").read_bytes()
        self.assertEqual(data[:8],bytes((137,80,78,71,13,10,26,10)))
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(2048,128,8,6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),"82069a4600c93f2db8fc2fd515cf6c2dc9e0cfda831d82b507274182eabf6535")
        for old in ("DuelResizeCopper.png","DuelResizeHover.png","DuelResizePress.png","FooterDock.png"):
            self.assertFalse((skin/old).exists())
        self.assertIn("MenuUV(texture,68,76,51,49,2048,128)",source("UI/Style.lua"))

    def test_single_copper_shell_perimeter_with_noninteractive_corner_art(self):
        w,c=source("UI/Window.lua"),source("UI/Chrome.lua")
        self.assertIn('resizeArt:SetSize(42, 42)',w)
        self.assertIn('resizeArt:SetFrameLevel(frame:GetFrameLevel() + 18)',w)
        self.assertIn('rim:SetFrameLevel(frame:GetFrameLevel() + 20)',c)
        self.assertIn('Style.Plate(rim, "shellCopper"',c)
        self.assertIn('resizeArt:EnableMouse(false)',w)
        self.assertIn('grip:SetSize(36, 36)',w)
        self.assertNotIn('local close = CreateFrame("Button", nil, footer)',w)
        self.assertNotIn("DuelFactionCorner06",w)

    def test_approved_hover_click_glow_and_resize_lifecycle_preserved(self):
        w=source("UI/Window.lua")
        for token in (
            'Style.FooterDockGrip(gripGlow)', 'Style.FooterDockGrip(gripPress)',
            'gripGlow:SetBlendMode("ADD")',
            'gripPress:SetBlendMode("ADD")',
            'Motion.Fade(gripGlow, alpha, duration)',
            'Motion.Fade(gripPress, pressed and 0.94 or 0, duration)',
            'ShiftCorner(true)','ShiftCorner(false)',
            'GripFeedback(0.94, Motion.Duration("quick"))',
            'frame:StartSizing("BOTTOMRIGHT")',
            'Window.CommitResize()',
            'if button == "RightButton" then\n        if ns.InterfaceAudio then ns.InterfaceAudio.Play("confirm") end\n        Window.ResetSize()\n    end',
            'Motion.Stop(gripGlow, 0)','Motion.Stop(gripPress, 0)',
            'resizeArt:SetShown(on and true or false)',
        ):
            self.assertIn(token,w)
        self.assertEqual(w.count('local grip = CreateFrame("Button", nil, frame)'),1)
        self.assertNotIn('frame:SetScript("OnUpdate"',w)
        self.assertIn('Style.FooterDockGrip(forgedCorner)',w)
        self.assertNotIn("gripGlyph",w)
        self.assertIn('grip:HookScript("OnHide"',w)
        self.assertIn('frame:StopMovingOrSizing()',w)
        self.assertIn('if not on and sizing then',w)
        self.assertIn('grip:SetShown(on and true or false)',w)

    def test_unapproved_dual_faction_art_not_packaged(self):
        for name in ("DuelFactionCorner06.png","DuelFactionCorner06Hover.png",
                     "DuelFactionCorner06Press.png","DuelFactionCorner06Blended.png",
                     "DuelFactionCorner06BlendedHover.png","DuelFactionCorner06BlendedPress.png"):
            self.assertFalse((SKIN/name).exists(),name)
        self.assertIn("DuelTabIcons.tga",source("UI/Navigation.lua"))
        self.assertIn("StudioPlates.png",source("UI/Options.lua"))

if __name__=="__main__": unittest.main()
