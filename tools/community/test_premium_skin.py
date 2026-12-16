"""Static contracts for the code-driven, tintable premium skin."""
from pathlib import Path
import struct
import unittest

BASE = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

def src(p):
    return (BASE / p).read_text(encoding="utf-8")

class PremiumSkinTests(unittest.TestCase):
    def test_tga_has_four_neutral_rgba_masks(self):
        data = (BASE / "Media" / "Skin" / "NeutralMasks.tga").read_bytes()
        self.assertEqual(len(data), 18 + 128 * 128 * 4)
        self.assertEqual(data[2], 2)
        self.assertEqual(struct.unpack_from("<HH", data, 12), (128,128))
        self.assertEqual((data[16], data[17]), (32, 0x28))
        pixels = data[18:]
        for ox,oy in ((0,0),(64,0),(0,64),(64,64)):
            alpha = [pixels[((y+oy)*128+x+ox)*4+3]
                     for y in range(64) for x in range(64)]
            self.assertGreater(max(alpha),0)
            self.assertLess(min(alpha),max(alpha))
        self.assertTrue(all(pixels[i:i+3] == b"\xff\xff\xff"
                            for i in range(0,len(pixels),4)))

    def test_neutral_mask_slice_inventory(self):
        # Read the exact shipped atlas, not assumptions about a bevel's shape.
        # Report candidates only: filtering, anchor geometry and in-game visual
        # parity must be reviewed before a production region can be omitted.
        data = (BASE / "Media" / "Skin" / "NeutralMasks.tga").read_bytes()
        self.assertEqual(len(data), 18 + 128 * 128 * 4)
        self.assertEqual((data[2], data[16], data[17]), (2, 32, 0x28))
        self.assertEqual(struct.unpack_from("<HH", data, 12), (128, 128))
        self.assertEqual(data[0], 0)
        style = src("UI/Style.lua")
        self.assertIn("local cuts = { 0, 16, 48, 64 }", style)
        self.assertIn("face = { 0, 0 }, shine = { 64, 0 }", style)
        self.assertIn("shade = { 0, 64 }, rim = { 64, 64 }", style)
        cuts = (0, 16, 48, 64)
        names = ("TL", "T", "TR", "L", "M", "R", "BL", "B", "BR")
        def alpha(x, y):
            return data[18 + (y * 128 + x) * 4 + 3]
        for mask, ox, oy in (("face", 0, 0), ("shine", 64, 0),
                             ("shade", 0, 64), ("rim", 64, 64)):
            empty, guarded, detail = [], [], []
            for j in range(3):
                for i in range(3):
                    name = names[j * 3 + i]
                    x0, x1 = ox + cuts[i], ox + cuts[i + 1]
                    y0, y1 = oy + cuts[j], oy + cuts[j + 1]
                    samples = [alpha(x, y) for y in range(y0, y1)
                               for x in range(x0, x1)]
                    detail.append(f"{name}={min(samples)}..{max(samples)}")
                    if max(samples) != 0:
                        continue
                    empty.append(name)
                    # Include adjacent atlas texels, not just pixels inside
                    # the cell: a bilinear sample can cross a slice boundary.
                    padding = [alpha(x, y)
                               for y in range(max(0, y0 - 1), min(128, y1 + 1))
                               for x in range(max(0, x0 - 1), min(128, x1 + 1))]
                    if max(padding) == 0:
                        guarded.append(name)
            print(f"MASK AUDIT {mask}: alpha ranges {' '.join(detail)}; "
                  f"empty={','.join(empty) or 'none'}; "
                  f"empty_with_1px_guard={','.join(guarded) or 'none'}",
                  flush=True)
            self.assertEqual(len(detail), 9)

    def test_tint_and_animation_alpha_survive_recolor(self):
        s = src("UI/Style.lua")
        for token in (
            'Media\\\\Skin\\\\NeutralMasks.tga',
            'function Style.SkinMask(parent, color, mask, layer, sublevel, corner, inset)',
            'function Style.Skin(parent, fill, opts)',
            'RegisterTexture(tex, color, "vertex")',
            'entry.region:SetVertexColor(unpack(value))',
            'local opacity = entry.region:GetAlpha()',
            'entry.region:SetAlpha(opacity)',
            'function skin:GetAlpha() return self.alpha end',
            'function skin:SetAlpha(a)',
            'function Style.LitBand(parent, base, opts)'):
            self.assertIn(token, s)
        self.assertIn('Style.ApplyTheme(font)', src("UI/Theme.lua"))
        self.assertNotIn('if panel then', s)
        self.assertNotIn('if accent then', s)
        self.assertIn('local duelHall = {', s)
        self.assertNotIn('ivory = {', s)
        self.assertNotIn('ember = {', s)

    def test_shared_premium_skin_reaches_every_current_page(self):
        for p, expected in (
            ("UI/Window.lua", "Style.Skin(content, C.body"),
            ("UI/Window.lua", "Style.RecordsHeader(header)"),
            ("UI/Navigation.lua", 'Style.Plate(sub, "dark"'),
            ("UI/Navigation.lua", "local hover = Style.FeedbackOverlay(button"),
            ("UI/Header.lua", "Style.RecordsCommandSearch(searchBox)"),
            ("UI/Footer.lua", "Style.MenuButton(button,glyph,label,{footerDock=true"),
            ("UI/Options.lua", 'Style.Plate(card,"studioCard"'),
            ("UI/Community.lua", "Style.Skin(panel, C.window"),
            ("UI/Community.lua", "Style.Skin(listing, C.nav"),
            ("UI/PatchNotes.lua", "local banner=CreateFrame(\"Frame\",nil,canvas);Skin(banner)"),
            ("UI/PatchNotes.lua", "local f=CreateFrame(\"Button\",nil,parent);Skin(f)"),
            ("UI/PatchNotes.lua", "S.Skin(f,{.055,.042,.038,1}"),
            ("UI/Widgets.lua", 'Style.Plate(control,"glassDropdownPanel"'),
            ("UI/Widgets.lua", "Widgets.GlassChoiceField(control,opts.feedback)"),
            ("UI/Widgets.lua", "Style.GlassDropdownPanel(popup,{compact=true})"),
            ("UI/BlizzardSettings.lua", 'SourceImage("LandingArena.png"')):
            self.assertIn(expected, src(p), p)

    def test_features_still_have_their_owners(self):
        for p, tokens in {
            "UI/Header.lua": ("function Header.Fold(value)",
                              "function Header.RefreshAutoPeek()",
                              "function Header.CloseSearch("),
            "UI/Navigation.lua": ("local function Select(","local function FitTabs(",
                                  "SetPatchUnread = function("),
            "UI/Window.lua": ("function Window.ResetWindow()",
                              "function Window.ApplyScale(value)",
                              "function Window.SetSizingEnabled(on)"),
            "UI/Footer.lua": ("Settings.NeedsReload()","Window.ResetWindow()"),
            "UI/Theme.lua": ('pcall(eui.RegisterSkin, "DuelsReimagined"',),
        }.items():
            for token in tokens:
                self.assertIn(token, src(p))
        self.assertIn("local function WriteDB()", src("Core/Settings.lua"))
        self.assertIn("DuelBrand.png", src("UI/Window.lua"))
        self.assertIn("LandingArenaWordmark.png", src("UI/BlizzardSettings.lua"))
        for p in ("UI/Style.lua","UI/Chrome.lua","UI/Navigation.lua"):
            self.assertNotIn('SetScript("OnUpdate"', src(p))

if __name__ == "__main__":
    unittest.main()
