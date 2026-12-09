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
        data=(A/"Media/Skin/RecordsSearch.png").read_bytes()
        self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(256,128,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "4fc24864da137f475088ae177d49adc1a701ebaa")

    def test_shared_rows_and_selection(self):
        h,s=((A/p).read_text() for p in ("UI/Header.lua","UI/Style.lua"))
        self.assertEqual(s.count("function Style.RecordsSearchRow("),1)
        self.assertIn('recordsSearchSelected = {path=RECORDS_SELECTED',s)
        self.assertEqual(s.count("function Style.RecordsPageGlyph("),1)
        self.assertIn("Style.RecordsPageGlyph(texture,section)",s)
        self.assertIn("Style.RecordsPageGlyph(icon,key)",s)
        self.assertIn("local PAGE_SIZE, ROW_HEIGHT = 6, 48",h)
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
        self.assertIn("emptyIcon:SetShown(count==0)",h)

    def test_highlighting_and_registry(self):
        lua=next((x for x in ("lua5.1","lua","texlua") if shutil.which(x)),None)
        if lua is None:
            self.skipTest("Lua executable not installed")
        subprocess.run([lua,"tools/community/check_records_search.lua"],cwd=ROOT,check=True)

if __name__=="__main__":
    unittest.main()
