"""Personal-profile page structure and layout; live rendering remains a client test."""
from pathlib import Path
import shutil
import subprocess
import unittest

A = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"


class MyProfilePageTests(unittest.TestCase):
    def test_normal_navigation_and_single_data_owner(self):
        ui = (A / "UI/CompetitiveUI.lua").read_text()
        nav = (A / "UI/Navigation.lua").read_text()
        toc = (A / "DuelsReimagined.toc").read_text()
        profile = (A / "UI/MyProfile.lua").read_text()
        self.assertIn('Page("profile","My Profile"', ui)
        self.assertIn("ns.MyProfile.Render(f,Data())", ui)
        self.assertIn('return ns.Navigation.SelectKey("profile","profile")', ui)
        self.assertIn("if preview and id==preview.me then return U.OpenMyProfile() end", ui)
        self.assertIn('U.OpenMyProfile("Statistics",nil,id)', ui)
        self.assertIn('return U.OpenMyProfile("Customization","Titles")', ui)
        self.assertIn('return U.OpenMyProfile("Customization","Collections")', ui)
        self.assertIn('if section.key=="profile" and ns.MyProfile and ns.MyProfile.Step(direction)', nav)
        self.assertNotIn("profileShortcut", nav)
        self.assertLess(toc.index("UI\\CompetitiveUI.lua"), toc.index("UI\\MyProfile.lua"))
        self.assertLess(toc.index("UI\\MyProfile.lua"), toc.index("UI\\Navigation.lua"))
        self.assertIn('local tabs={"Overview","Statistics","Career","Challenges","Customization"}', profile)
        self.assertNotIn("CompetitivePreview.Local(", profile)
        self.assertNotIn("PublicProfile.", profile)
        self.assertNotIn("SavedVariables", profile)
        self.assertNotIn('CreateFrame("Frame","DuelsReimaginedPlayerCard"', profile)
        self.assertIn('d.scope=="LOCAL"', profile)
        for token in ("ns.PlayerShowcase.Create", "ns.PersonalRecords.Evaluate", "ns.ClassMatchups.Evaluate",
                      "ns.AchievementShowcase.Model", "ns.PersonalRecordsUI.Create",
                      "ns.CareerMilestonesUI.New", "ns.ChallengesUI.Create", "ns.DuelistTitleUI.Create",
                      "ns.DuelistCollectionsUI.Create", "ns.AchievementShowcaseUI.Create",
                      "U.CreateProfileRatingGraph", "U.OpenRecordedDuel"):
            self.assertIn(token, profile)
        self.assertIn("slot.holder:SetShown(row~=nil)", profile)
        self.assertIn("view.showcase.Stop()", profile)

    def test_real_geometry(self):
        lua = shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        source = (A / "UI/MyProfile.lua").read_text()
        import tempfile
        code = "local P={}\nfunction P.Geometry(w,h)" + source.split(
            "function P.Geometry(w,h)", 1)[1].split("local function Metrics", 1)[0]
        code += """
for _,w in ipairs({750,800,1024,1136,1400,1800}) do
    for _,h in ipairs({350,420,470,565,650,800}) do
        local g=P.Geometry(w,h)
        assert(g.portraitW>0 and g.rightW>0 and g.bottomH>0 and g.awardsH>0)
        assert(math.abs(g.rightX+g.rightW-w)<.001)
        assert(g.height<=h and g.height<=w*.565+.001)
        assert(math.abs(2*g.offsetY+g.height-h)<.001)
        assert(math.abs(g.awardsY+g.awardsH-g.topH)<.001)
        assert(g.identityH<g.statsY and g.statsY+g.statsH<g.awardsY)
        assert(g.bottomY>g.topH and math.abs(g.bottomY+g.bottomH-g.height)<.001)
        assert(g.recordsW+g.gap<w)
    end
end
print("My Profile geometry: PASS (36 supported sizes)")
"""
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "geometry.lua"
            path.write_text(code, encoding="utf-8")
            result = subprocess.run([lua, str(path)], text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_portrait_and_corner_contracts(self):
        profile = (A / "UI/MyProfile.lua").read_text()
        model = (A / "UI/PlayerShowcase.lua").read_text()
        self.assertIn('o.nameplate=CreateFrame("Frame",nil,o.portrait)', profile)
        self.assertIn('S.Plate(o.nameplate,"showdownArchivePlaque",{cornerX=23,cornerY=16,center=true', profile)
        self.assertNotIn('o.nameplate=Panel(', profile)
        self.assertIn('o.fade=o.hero:CreateTexture(nil,"BACKGROUND",nil,5)', profile)
        self.assertIn('center=false,layer="OVERLAY",sublevel=2', profile)
        self.assertIn('depth=false,shine=0,shade=0,rim=0', profile)
        self.assertIn('showcase.SetIdentityInset(plateH+7)', profile)
        self.assertIn('function P.ProfileViewport(w,h,identityInset)', model)
        self.assertIn('if identityInset>0 then', model)
        self.assertIn('model:SetSize(width,height)', model)
        self.assertIn('FitModel()\n            model:Show()', model)
        self.assertIn('panel.SetIdentityInset(0)', model)
        self.assertIn('local width=math.max(1,math.min(w-16,height*.70))', model)

    def test_all_new_labels_localized(self):
        for p in (A / "Locales").glob("*.lua"):
            source = p.read_text(encoding="utf-8")
            for key in ("Customization", "Achievement Highlights", "Fastest Victory",
                        "Most Fought Class", "View All", "Highest Rating",
                        "Character, progression, and dueling career"):
                self.assertIn('["' + key + '"]', source, p.name)


if __name__ == "__main__":
    unittest.main()
