"""Verify the offline inventory's scanner, not translation completeness."""
from pathlib import Path
import tempfile
import unittest

from inventory_localization import inventory, rows_for_lua


class LocalizationInventoryTests(unittest.TestCase):
    def test_context_and_multiline_literals(self):
        text = '''-- "ignore"
--[=[ "ignore this too"
]=]
local a=L("Hall")
local b=[=[first
second]=]
label:SetText("Visible")
ns.Localization.Bind(label,"Static title")
local c="-- inside a string"
local d='escaped\\' quote'
'''
        rows = list(rows_for_lua("DuelsReimagined/UI/Sample.lua", text))
        self.assertEqual(len(rows), 6)
        self.assertEqual([r[1] for r in rows], [4, 5, 7, 8, 9, 10])
        self.assertEqual(rows[1][4], 6)
        self.assertEqual(rows[0][5], "possible_lookup")
        self.assertEqual(rows[2][5], "direct_render_review")
        self.assertEqual(rows[3][5], "explicit_static_binding")
        self.assertEqual(rows[4][2], '"-- inside a string"')
        self.assertEqual(rows[5][6], "UI")

    def test_metadata_and_artwork(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "Example.toc").write_text("## Title: Duels\nUI.lua\n", encoding="utf-8")
            (root / "Bindings.xml").write_text("<Bindings>Action</Bindings>", encoding="utf-8")
            (root / "UI.lua").write_text('return "A title"', encoding="utf-8")
            (root / "Brand.png").write_bytes(b"fixture")
            rows, art, files = inventory(root)
            self.assertEqual(len(files), 3)
            self.assertEqual(len(rows), 4)
            self.assertEqual(len(art), 1)
            self.assertIn("## Title: Duels", [r[2] for r in rows])
            self.assertEqual(art[0][2], "inspect_for_embedded_text")


if __name__ == "__main__":
    unittest.main()
