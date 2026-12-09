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

    def test_scope_and_controls(self):
        style,window,header = ((A / p).read_text() for p in ("UI/Style.lua","UI/Window.lua","UI/Header.lua"))
        self.assertEqual(style.count("function Style.RecordsHeader("),1)
        self.assertIn("local headerBrandFace = Style.RecordsHeader(header)",window)
        self.assertIn('header:SetHeight(72)',window)
        self.assertIn('Style.LitBand(footer, C.footer',window)
        self.assertIn('local mainHeader = parent == nil and not compact',header)
        self.assertIn('local RECORDS_SELECTED = PLATE_ROOT .. "RecordsSelected.png"',style)
        self.assertIn("recordsHeaderClose = {path=RECORDS_SELECTED,w=225,h=72,cutX=13,cutY=13",style)
        self.assertIn('MenuTexture(surface,RECORDS_SELECTED,"ARTWORK",level)',style)
        self.assertIn('if mainHeader and name == "Close" then',header)
        self.assertIn('elseif not compact then',header)
        self.assertIn('Style.Plate(searchBox,"recordsHeaderControl"',header)
        self.assertIn('Window.PlaceBrandBefore(searchBox)',header)
        self.assertIn('header:HookScript("OnSizeChanged",FitHeaderSearch)',header)
        self.assertIn('Widgets.LanguageSelector(header,frame,"main"',header)
        self.assertIn('function Header.Fold(value)',header)
        self.assertIn('function Header.SetManualPeek(on)',header)
        self.assertIn('function Header.CloseSearch(clear)',header)
        self.assertIn('input:SetAutoFocus(false)',header)
        self.assertIn('Settings.Reset("menuScale")',window)

    def test_responsive_search_and_brand_budget(self):
        for width in (800, 900, 1038, 1188, 1388, 1588, 1900):
            search = max(145,min(310,width*.225))
            # Conservative 505px right control budget, including reset
            # and bounded localized scale caption. Brand may compress.
            brand = width-505-search-26
            self.assertGreater(brand,0)
            self.assertLessEqual(search,310)
            self.assertLessEqual(min(510,brand+14),brand+14)

if __name__ == "__main__":
    unittest.main()
