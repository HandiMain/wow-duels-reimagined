"""Fixed Hall composition: reference-based layout and production geometry.
Live WoW visual verification is still required.
"""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ADDON = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"


class HallCompositionTests(unittest.TestCase):
    def source(self):
        return (ADDON / "UI/CompetitiveUI.lua").read_text(encoding="utf-8")

    def test_layout_uses_actual_side_and_bottom_anchors(self):
        source = self.source()
        for token in (
            "Place(season,hall,0,g.seasonY,g.leftW,g.seasonH)",
            "Place(stats,hall,w-g.rightW,g.statsY,g.rightW,g.statsH)",
            "Place(hero,hall,cx-g.heroW/2,g.heroY,g.heroW,g.heroH)",
            "Place(recent,hall,0,g.bottomY,g.recentW,g.bottomH)",
            "Place(ladder,hall,g.recentW+g.gap,g.bottomY,w-g.recentW-g.gap,g.bottomH)",
            "local g=HallGeometry(w,h)",
        ):
            self.assertIn(token, source)
        self.assertNotIn("Place(season,hall,sx,sy,rightW,sh)", source)

    def test_production_geometry_at_supported_sizes(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        source = self.source()
        geometry = "local function HallGeometry(w,h)" + source.split(
            "local function HallGeometry(w,h)", 1
        )[1].split("local titleL=", 1)[0]
        harness = """
for _,d in ipairs({{750,470},{800,500},{1120,607},{1209,633},{1400,800},
                     {1800,950},{750,800},{1500,470}}) do
    local w,h=d[1],d[2];local g=HallGeometry(w,h)
    assert(g.cx-g.heroW/2>=g.leftW+g.gap-.00001)
    assert(g.cx+g.heroW/2<=w-g.rightW-g.gap+.00001)
    assert(g.seasonY+g.seasonH<=g.topH and g.statsY+g.statsH<=g.topH)
    assert(g.bottomH>=146-.00001 and g.bottomY+g.bottomH+8<=h+.00001)
    assert(g.emblemSize+3<=g.placementY+.00001)
    assert(g.shield*(4*1.72+1)<=g.heroW)
    assert(g.placementY+g.shield+g.plateH+7+18<=g.heroH+.00001)
    assert(g.progressH>0 and g.progressY+g.progressH<=g.heroH+.00001)
    assert(g.recentW < w-g.recentW-g.gap)
end
"""
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "geometry.lua"
            path.write_text(geometry + harness, encoding="utf-8")
            result = subprocess.run([lua, str(path)], text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
