"""Records search presentation contracts; live WoW rendering is separate."""
from pathlib import Path
import hashlib
import shutil
import struct
import subprocess
import unittest

ROOT=Path(__file__).resolve().parents[2]
A=ROOT/"addon"/"DuelsReimagined"

class RecordsSearchTests(unittest.TestCase):
    def test_artwork(self):
        data=(A/"Media/Skin/RecordsGlass.png").read_bytes()
        self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(256,256,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "ed602ac9866c2639fca9a55378dadaed0e481bd6")

    def test_shared_rows_and_selection(self):
        h,s=((A/p).read_text() for p in ("UI/Header.lua","UI/Style.lua"))
        self.assertEqual(s.count("function Style.RecordsSearchRow("),1)
        self.assertEqual(s.count("function Style.GlassDropdownPanel("),1)
        self.assertEqual(s.count("function Style.GlassDropdownSelection("),1)
        self.assertEqual(s.count("function Style.GlassDropdownKeycap("),1)
        self.assertIn("Style.GlassDropdownPanel(dropdown)",h)
        self.assertIn("local selected,flash=Style.GlassDropdownSelection(button)",s)
        self.assertEqual(s.count("function Style.RecordsPageGlyph("),1)
        self.assertIn("Style.RecordsPageGlyph(icon,key)",s)
        self.assertIn("local PAGE_SIZE, ROW_HEIGHT = 6, 44",h)
        self.assertNotIn("Style.RecordsSearchIcon",h+s)
        paint=s[s.index("function Style.GlassDropdownSelection("):s.index("function Style.GlassDropdownKeycap(")]
        self.assertLess(paint.index("plate:SetTint"),paint.index("plate:SetAlpha"))
        self.assertLess(paint.index("plate:SetAlpha"),paint.index("plate:SetShown"))
        self.assertIn("plate:SetShown(selected.alpha>0)",paint)
        self.assertIn("local row=Style.RecordsSearchRow(b)",h)
        self.assertIn("local function PaintSelection(animate)",h)
        self.assertIn("Motion.Stop(row.selected,0)",h)
        self.assertNotIn("row.hover",h[h.index("local dropdown = CreateFrame"):h.index("function Header.CloseSearch")])
        self.assertIn("Search.HighlightTitle(match.title,activeQuery)",h)
        self.assertIn("math.max(294,searchBox:GetWidth())",h)
        self.assertIn('searchBox:HookScript("OnSizeChanged",FitDropdown)',h)
        self.assertIn('input:SetScript("OnArrowPressed"',h)
        self.assertIn('input:SetScript("OnEnterPressed"',h)
        self.assertIn('input:SetScript("OnEscapePressed"',h)
        self.assertIn("Search.Open(match)",h)
        self.assertIn("noMatch:SetShown(count==0)",h)
        self.assertIn('Style.GlassDropdownKeycap(resultFooter,"Enter",40)',h)
        self.assertIn('Style.GlassDropdownKeycap(resultFooter,"Esc",30)',h)
        self.assertIn('Tooltips.Hide(searchBox,true)',h)
        self.assertIn('Tooltips.Hide(input,true)',h)
        for width in (294,330,390):
            self.assertGreaterEqual(width-208,70)
            self.assertGreater(width,2*78)
        for rows in range(7):
            height=82 if rows==0 else 8+rows*44+36
            self.assertGreater(height,2*31)

    def test_highlighting_and_registry(self):
        lua=next((x for x in ("lua5.1","lua","texlua") if shutil.which(x)),None)
        if lua is None:
            self.skipTest("Lua executable not installed")
        subprocess.run([lua,"tools/community/check_records_search.lua"],cwd=ROOT,check=True)

if __name__=="__main__":
    unittest.main()
