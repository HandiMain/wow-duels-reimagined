"""Artwork 06 integration and image/state safeguards; not live WoW proof."""
from pathlib import Path
import hashlib, struct, unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
SKIN=ROOT/"Media"/"Skin"
def lua(n):return (ROOT/n).read_text(encoding="utf-8")

class FactionCornerBlendTests(unittest.TestCase):
    def test_rebalanced_faction_assets_and_native_rgba(self):
        import hashlib, struct
        skin=SKIN
        data=(skin/"FooterCommandRail.png").read_bytes()
        self.assertEqual(data[:8],bytes((137,80,78,71,13,10,26,10)))
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(2048,128,8,6))
        self.assertEqual(hashlib.sha256(data).hexdigest(),"82069a4600c93f2db8fc2fd515cf6c2dc9e0cfda831d82b507274182eabf6535")
        for old in ("DuelResizeCopper.png","DuelResizeHover.png","DuelResizePress.png","FooterDock.png"):
            self.assertFalse((skin/old).exists())
        self.assertIn("MenuUV(texture,68,76,51,49,2048,128)",lua("UI/Style.lua"))

    def test_art_sits_below_chrome_perimeter_not_over_buttons(self):
        w,c=lua("UI/Window.lua"),lua("UI/Chrome.lua")
        self.assertIn("resizeArt:SetFrameLevel(frame:GetFrameLevel() + 18)",w)
        self.assertIn("rim:SetFrameLevel(frame:GetFrameLevel() + 20)",c)
        self.assertIn('Style.Plate(rim, "shellCopper"',c)
        self.assertIn("resizeArt:SetSize(42, 42)",w)
        self.assertIn("resizeArt:EnableMouse(false)",w)
        self.assertIn("grip:SetSize(36, 36)",w)
        self.assertIn('grip:SetFrameLevel(frame:GetFrameLevel() + 45)',w)
        self.assertNotIn('local close = CreateFrame("Button", nil, footer)',w)

    def test_hover_press_drag_fold_reset_still_work_via_one_owner(self):
        w=lua("UI/Window.lua")
        for token in (
            "Style.FooterDockGrip(gripGlow)","Style.FooterDockGrip(gripPress)",
            'gripGlow:SetBlendMode("ADD")',
            'gripPress:SetBlendMode("ADD")',
            "Motion.Fade(gripGlow, alpha, duration)",
            "Motion.Fade(gripPress, pressed and 0.94 or 0, duration)",
            'frame:StartSizing("BOTTOMRIGHT")',
            "Window.CommitResize()",
            'if button == "RightButton" then\n        if ns.InterfaceAudio then ns.InterfaceAudio.Play("confirm") end\n        Window.ResetSize()\n    end',
            "resizeArt:SetShown(on and true or false)",
        ):self.assertIn(token,w)
        self.assertEqual(w.count('local grip = CreateFrame("Button", nil, frame)'),1)
        self.assertNotIn('frame:SetScript("OnUpdate"',w)

if __name__ == "__main__":
    unittest.main()
