"""Retired Options preferences cannot be overridden by old SavedVariables."""
from pathlib import Path
import re
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")

class SimplifiedOptions(unittest.TestCase):
    def test_fixed_preferences_are_not_options(self):
        s,o=read("Core/Settings.lua"),read("UI/Options.lua")
        fixed=s.split("local fixedPreferences = {",1)[1].split("}",1)[0]
        keys=dict(re.findall(r"(\w+) = (true|false),",fixed))
        for key in ("competitiveConsent","duelHUDAdaptive","duelHUDRematch","showdownConsent","duelHUDHideDungeon","duelHUDHideRaid","duelHUDHideBattleground","duelHUDHideArena","prepClickCast","prepHealth","prepMana","prepDurability"):
            self.assertEqual(keys[key],"true")
        self.assertEqual(keys["duelHUDInstanceNotice"],"false")
        for key in keys:
            self.assertNotIn('"'+key+'"',o)
        self.assertIn("if fixedPreferences[key]~=nil then return fixedPreferences[key] end",s)
        self.assertIn("if fixedPreferences[key]~=nil then return end",s)
        self.assertIn("for key in pairs(fixedPreferences) do db[key]=nil end",s)
        self.assertIn("duelHUDSessionStats = true",s)
        self.assertIn('AddToggle(preparationCard,"widget","prepEnabled"',o)
        self.assertNotIn('"previewPreparation"',o)
        self.assertNotIn('"checkPreparation"',o)
    def test_contextual_controls_and_choice_groups(self):
        o=read("UI/Options.lua")
        self.assertNotIn('"profileShowModel"',o)
        self.assertNotIn('"openHandbook"',o)
        p=read("UI/PlayerShowcase.lua")
        self.assertIn('modelToggle:SetShown(own==true and kind=="LOCAL" and ns.Settings~=nil',p)
        self.assertIn('modelToggle:SetFrameLevel(panel:GetFrameLevel()+5)',p)
        f=read("UI/Footer.lua")
        self.assertIn('handbook:SetScript("OnClick",OpenHandbook)',f)
        self.assertIn('ns.Search.Register("footer:handbook"',f)
        r=read("Core/PreparationRules.lua")
        self.assertIn('Choice("prepPaladinAura","PALADIN"',r)
        self.assertIn('Choice("prepArmor","MAGE"',r)
        self.assertIn('Choice("prepAspect","HUNTER"',r)
        self.assertIn('Choice("prepShield","SHAMAN"',r)

    def test_second_cleanup_preserves_fixed_behavior(self):
        s,o=read("Core/Settings.lua"),read("UI/Options.lua")
        fixed=s.split("local fixedPreferences = {",1)[1].split("}",1)[0]
        for key in ("profileFactionBackdrop","patchNotesReminder","boundaryPredictive","boundaryReturnGuidance","boundaryReturnFlash","boundaryDynamicRing","personalRecordNotifications","duelIntroLighting"):
            self.assertIn(key+" = true",fixed)
            self.assertNotIn('"'+key+'"',o)
        for key,value in (("boundaryResponsiveness","1"),("boundaryGlow","1"),("boundaryPreviewScenario",'"auto"'),("personalRecordNotificationSound",'"achievement"')):
            self.assertIn(key+" = "+value,fixed)
            self.assertNotIn('"'+key+'"',o)
        self.assertNotIn('"previewPersonalRecord"',o)
        self.assertIn('RegisterOption("previewRankedConfrontation"',o)
        self.assertIn('RegisterOption("previewBoundary"',o)
        self.assertIn('AddToggle(hudNotificationsCard,"widget","notificationEnabled"',o)
