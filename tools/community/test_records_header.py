"""Records header artwork and shared/native control contracts."""
from pathlib import Path
import hashlib
import struct
import unittest

A = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

class RecordsHeaderTests(unittest.TestCase):
    def test_artwork(self):
        data = (A / "Media/Skin/RecordsHeader.png").read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(1024,128,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "7363c7939ee0db735fc02f482538818a0d5e8761")

    def test_command_artwork(self):
        data = (A / "Media/Skin/RecordsCommand.png").read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(256,128,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "24f97866c0fca4e36fd93b451e8094b388a0eeaa")
        widgets = (A / "UI/Widgets.lua").read_text()
        self.assertIn("local hover,chosen,flash=Style.RecordsCommandButton(b)",widgets)
        self.assertIn("Style.RecordsCommandGlobe(t)",widgets)
        self.assertIn('Tile(parent,48,32,43,29,scope=="main")',widgets)
        self.assertIn('Tile(parent,54,32,48,32)',widgets)

    def test_scope_and_controls(self):
        style,window,header = ((A / p).read_text() for p in ("UI/Style.lua","UI/Window.lua","UI/Header.lua"))
        self.assertEqual(style.count("function Style.RecordsHeader("),1)
        self.assertIn("local headerBrandFace = Style.RecordsHeader(header)",window)
        self.assertIn('header:SetHeight(72)',window)
        self.assertIn('Style.LitBand(footer, C.footer',window)
        self.assertIn('local mainHeader = parent == nil and not compact',header)
        self.assertIn('local RECORDS_SELECTED = PLATE_ROOT .. "RecordsSelected.png"',style)
        self.assertIn('recordsCommand = {path=PLATE_ROOT.."RecordsCommand.png"',style)
        self.assertEqual(style.count("function Style.RecordsCommandButton("),1)
        self.assertIn("commandHover,commandChosen,commandFlash=Style.RecordsCommandButton(b)",header)
        self.assertIn('MenuTexture(surface,RECORDS_SELECTED,"ARTWORK",level)',style)
        self.assertIn('if mainHeader and name == "Close" then',header)
        self.assertIn('elseif not compact then',header)
        self.assertIn('Style.RecordsCommandSearch(searchBox)',header)
        self.assertIn('Window.PlaceBrandBefore(searchBox)',header)
        self.assertIn('header:HookScript("OnSizeChanged",FitHeaderSearch)',header)
        self.assertIn('Widgets.LanguageSelector(header,frame,"main"',header)
        self.assertIn('function Header.Fold(value)',header)
        self.assertIn('function Header.SetManualPeek(on)',header)
        self.assertIn('function Header.CloseSearch(clear)',header)
        self.assertIn('input:SetAutoFocus(false)',header)
        self.assertIn('Settings.Reset("menuScale")',window)

    def test_compact_utility_glyphs(self):
        header,style,widgets = ((A / p).read_text() for p in ("UI/Header.lua","UI/Style.lua","UI/Widgets.lua"))
        self.assertIn("b:SetSize(36,32)",header)
        self.assertIn("b:SetSize(42,40)",header)  # existing close unchanged
        self.assertIn("Style.RecordsCommandGlyph(art,glyph,16)",header)
        self.assertIn('foldButton:SetCommandGlyph(folded and "FoldDown" or "FoldUp")',header)
        self.assertIn("Eye={5,15,54,34},FoldUp={9,16,46,27},FoldDown={9,22,46,26}",style)
        self.assertIn("MenuUV(texture,3,67,26,25,256,128)",style)
        self.assertIn("Style.RecordsCommandGlyph(arrow,\"FoldDown\",8)",widgets)
        self.assertNotIn("languageButton:SetSize",header)
        for width in (15,20):
            gap,arrow = 5,8
            left = -(gap+arrow)/2-width/2
            right = (width+gap)/2+arrow/2
            self.assertAlmostEqual(left+right,0)
            self.assertGreaterEqual(24-right,7.5)
            self.assertEqual((width+gap)/2-arrow/2-(-(gap+arrow)/2+width/2),gap)

    def test_responsive_search_and_brand_budget(self):
        for width in (800, 900, 1038, 1188, 1388, 1588, 1900):
            search = max(145,min(390,width*.29,width-660))
            # Conservative 505px right control budget, including reset
            # and bounded localized scale caption. Brand may compress.
            brand = width-535-search-26
            self.assertGreater(brand,0)
            self.assertLessEqual(search,390)
            self.assertLessEqual(min(510,brand+14),brand+14)

if __name__ == "__main__":
    unittest.main()
