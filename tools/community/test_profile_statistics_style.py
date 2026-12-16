"""Statistics presentation is opt-in; its data owners and layout remain intact."""
from pathlib import Path
import unittest

A = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"

class ProfileStatisticsStyleTests(unittest.TestCase):
    def test_one_opt_in_template_and_existing_owners(self):
        personal = (A / "UI/PersonalRecordsUI.lua").read_text()
        rival = (A / "UI/RivalriesUI.lua").read_text()
        matchup = (A / "UI/ClassMatchupsUI.lua").read_text()
        my = (A / "UI/MyProfile.lua").read_text()
        self.assertIn("U.ProfileSkin=skin", personal)
        self.assertIn("end,ns.PersonalRecordsUI.ProfileSkin)", my)
        self.assertIn("ns.RivalriesUI.Create(f,changed,openProfile,Wheel,design)", personal)
        self.assertIn("ns.ClassMatchupsUI.Create(f,changed,Wheel,design)", personal)
        self.assertIn('center=false,layer="OVERLAY",sublevel=2', personal)
        self.assertIn("depth=false,shine=0,shade=0,rim=0", personal)
        self.assertIn("ns.PersonalRecords.Insights(data,filter,period)", personal)
        self.assertIn("ns.PersonalRecords.Evaluate(data,selected,profile)", personal)
        self.assertIn("ns.Rivalries.Evaluate(d,filter)", rival)
        self.assertIn("ns.ClassMatchups.Evaluate(data,filter)", matchup)
        self.assertIn("contentHeight=matchupY+matchupHeight+6", personal)
        self.assertIn("local pageSize,historySize=6,5", rival)
        self.assertIn("local barH=design and 12 or 8", matchup)
        self.assertIn('item.rate~=nil and item.rate>0', matchup)
        self.assertIn('item.rate~=nil and item.rate<1', matchup)

    def test_empty_rivalry_spacing_is_profile_only(self):
        rival = (A / "UI/RivalriesUI.lua").read_text()
        personal = (A / "UI/PersonalRecordsUI.lua").read_text()
        self.assertIn("if #sorted==0 and not design then y=y+22 end", rival)
        self.assertIn("if not item then return y+4 end", rival)
        self.assertIn("local matchupY=rivalryY+height+12", personal)
        self.assertIn("y=y+46", rival)

    def test_faction_is_dynamic_and_neutral_hides(self):
        personal = (A / "UI/PersonalRecordsUI.lua").read_text()
        faction = (A / "UI/ChallengesUI.lua").read_text()
        self.assertIn("ns.ChallengesUI.PaintFaction(crest,info and info.faction)", personal)
        self.assertIn("local factions={Alliance=10,Horde=11}", faction)
        self.assertIn("else texture:SetTexture(nil);texture:Hide() end", faction)
        self.assertNotIn("PaintFaction(crest,\"Alliance\")", personal)

if __name__ == "__main__":
    unittest.main()
