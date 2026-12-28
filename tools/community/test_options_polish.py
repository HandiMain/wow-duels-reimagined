"""Four-part Options and footer polish contract (static; live WoW TBD)."""
from pathlib import Path
import hashlib
import struct
import unittest

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

def lua(path):
    return (ROOT / path).read_text(encoding="utf-8")

class ApprovedOptionsPolishTests(unittest.TestCase):
    def test_banners_fit_card_rim_and_leave_controls_below(self):
        o=lua("UI/Options.lua")
        self.assertIn('band:SetPoint("TOPLEFT",card,"TOPLEFT",1,-1)',o)
        self.assertIn('band:SetPoint("TOPRIGHT",card,"TOPRIGHT",-1,-1)',o)
        self.assertIn('hero:SetHeight(heroHeight);hero:Layout(contentWidth,heroHeight)',o)
        self.assertIn('settingsScroll:SetPoint("TOPLEFT",hero,"BOTTOMLEFT",0,-12)',o)
        self.assertIn('widget.optionsY=offset+y',o)
        self.assertIn('function appearance:Relayout(width)',o)

    def test_footer_text_is_clamped_by_its_button_at_every_font_refresh(self):
        s,n,f = (lua(p) for p in
            ("UI/Style.lua","UI/Navigation.lua","UI/Footer.lua"))
        self.assertIn('function Style.ConstrainButtonLabel(',s)
        self.assertIn('fs.GetUnboundedStringWidth or fs.GetStringWidth',s)
        self.assertIn('FitLabelFont(entry)',s)
        self.assertRegex(s,r'entry\.size\s*\*\s*scale')
        self.assertIn('button:HookScript("OnSizeChanged"',s)
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)',n)
        self.assertIn('Style.MenuButton(button,glyph,label,{footerDock=true',f)
        self.assertIn('function Style.FooterDockButton(',s)
        self.assertIn('Style.ConstrainText(label,tw,th,8)',s)
        self.assertIn('Style.ConstrainButtonLabel(sub, text, 46, 10, 10)',n)

    def test_simplified_gold_tab_symbols_remain_native_rgba(self):
        b = (ROOT/"Media/Skin/DuelTabIcons.tga").read_bytes()
        self.assertEqual(b[2],2)
        self.assertEqual((b[16],b[17]),(32,0x28))
        self.assertEqual(struct.unpack_from("<HH",b,12),(128,64))
        self.assertEqual(hashlib.sha256(b).hexdigest(),
                         "6a15481f315ab81a7b20f7b5a594080dc93db4bf057ff3708761ad102e8879dd")
        n=lua("UI/Navigation.lua")
        self.assertIn('DuelTabIcons.tga',n)
        self.assertIn('glyph:SetSize(28, 28)',n)
        self.assertIn('sub:SetScript("OnClick"',n)

    def test_forged_corner_preserves_original_single_resize_owner(self):
        w = lua("UI/Window.lua")
        for marker in ('Style.FooterDockGrip(forgedCorner)',
                       'local grip = CreateFrame("Button", nil, frame)',
                       'grip:SetSize(36, 36)',
                       'resizeArt:SetSize(42, 42)',
                       'frame:StartSizing("BOTTOMRIGHT")',
                       'frame:StopMovingOrSizing()',
                       'Window.CommitResize()',
                       'if button == "RightButton" then\n        if ns.InterfaceAudio then ns.InterfaceAudio.Play("confirm") end\n        Window.ResetSize()\n    end',
                       'resizeArt:SetShown(on and true or false)',
                       'utility:SetAllPoints(footer)'):
            self.assertIn(marker,w)
        self.assertNotIn('ResizeGlyph.tga',w)
        self.assertNotIn('gripGlyph',w)
        self.assertNotIn('frame:SetScript("OnUpdate"',w)

if __name__ == "__main__":
    unittest.main()
