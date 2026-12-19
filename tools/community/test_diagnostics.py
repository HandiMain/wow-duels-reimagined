from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]
ADDON=ROOT/"addon"/"DuelsReimagined"
def read(path): return (ADDON/path).read_text()

class DiagnosticsContracts(unittest.TestCase):
    def test_automatic_history_stays_in_existing_owners(self):
        s=read("Core/Settings.lua")
        d=read("Core/Diagnostics.lua")
        u=read("UI/Diagnostics.lua")
        o=read("UI/Options.lua")
        self.assertIn("diagnosticHistoryEnabled = true",s)
        self.assertIn("local DAYS,CAP=7,99999",s)
        self.assertIn("Settings.ClearDiagnosticHistory()",s)
        self.assertIn("function Settings.DiagnosticHistoryShareLines",s)
        self.assertIn("function Settings.ValidateDiagnosticHistoryShare",s)
        self.assertIn("Support Report | v5",d)
        self.assertIn("TechnicalLines(rows,r)",d)
        self.assertIn("function Settings.RecordDiagnosticTrace",s)
        self.assertIn("Recent technical sequences: ",s)
        self.assertIn("function D.ObserveDuelTrace",d)
        self.assertIn("FeatureProjection(r.capabilities)",d)
        self.assertNotIn('Button("Share diagnostics"',u)
        self.assertNotIn('Button("Clear history"',u)
        self.assertNotIn('Button("Technical details"',u)
        self.assertIn('if current~=shareText',u)
        self.assertIn('"Keep local diagnostics"',o)
        self.assertIn('api.scope=="LOCAL" and ns.Diagnostics and ns.Diagnostics.ObserveHistory',read("Core/DuelDetection.lua"))
        self.assertIn('api.scope=="LOCAL" and ns.Diagnostics and ns.Diagnostics.ObserveHistory',read("Core/OpponentDiscovery.lua"))
        history=s.split("-- Automatic local support history.",1)[1].split("-- Explicit diagnostic exports only.",1)[0]
        for forbidden in ("UnitName(", "UnitGUID(", "GetRealmName(", "SendAddonMessage(", "C_Timer.", "OnUpdate"):
            self.assertNotIn(forbidden,history)

    def test_entry_points_and_load_order(self):
        toc=read("DuelsReimagined.toc")
        self.assertNotIn("Core\\DuelSelfTest.lua",toc)
        self.assertTrue((ROOT/"tools/community/fixtures/DuelSelfTest.lua").is_file())
        self.assertLess(toc.index("UI\\Header.lua"),toc.index("UI\\Diagnostics.lua"))
        self.assertLess(toc.index("UI\\Diagnostics.lua"),toc.index("UI\\BlizzardSettings.lua"))
        for path in ("UI/AddonStatus.lua","UI/BlizzardSettings.lua"):
            self.assertIn("ns.DiagnosticsUI.Open()",read(path))
        self.assertIn('Search.Register("diagnostics:open"',read("UI/Diagnostics.lua"))
    def test_no_live_action_or_storage_mutation_in_scanner(self):
        core=read("Core/Diagnostics.lua")
        for forbidden in ("StartDuel(", "AcceptDuel(", "ForfeitDuel(", "SendAddonMessage(",
                          "DuelsReimaginedDB", "seterrorhandler(", 'SetScript("OnUpdate"'):
            self.assertNotIn(forbidden,core)
        self.assertNotIn("ns.DuelSelfTest.Run",core)
        self.assertNotIn("RunSelfTest(",core)
        self.assertIn("function D.Register() return false end",core)
        self.assertIn("pcall(p.run)",core)
        self.assertIn('Live appearance not verified.',core)
        self.assertIn('peer delivery not tested.',core)
        self.assertIn('native detector must not assign ranking authority',core)
    def test_extended_audit_contracts(self):
        audit=read("Core/DiagnosticAudit.lua")
        core=read("Core/Diagnostics.lua")
        ui=read("UI/Diagnostics.lua")
        toc=read("DuelsReimagined.toc")
        self.assertLess(toc.index("Core\\DiagnosticTriage.lua"),toc.index("Core\\Diagnostics.lua"))
        self.assertLess(toc.index("Core\\Diagnostics.lua"),toc.index("Core\\DiagnosticAudit.lua"))
        self.assertLess(toc.index("Core\\DiagnosticAudit.lua"),toc.index("Core\\Localization.lua"))
        self.assertIn("\nInstallCapture()",audit)
        self.assertNotIn("function A.StopCapture",audit)
        for owner in ("DuelDetection","Group","Presence","Communication","WarGames"):
            self.assertIn("GetDiagnosticResources()",read("Core/"+owner+".lua"))
        for marker in ("C_AddOnProfiler.GetAddOnMetric","RecentAverageTime",
                       "GetAddOnMemoryUsage","CompareResources","CompareBaseline",
                       "RELEASE BLOCKED","geterrorhandler","state.previous"):
            self.assertIn(marker,audit)
        self.assertNotIn("C_Timer.NewTicker",ui)
        self.assertNotIn("SaveDiagnosticBaseline",ui)
        self.assertNotIn("Regression Intelligence / baseline",core)
        self.assertNotIn("Leak Sentinel / remaining resource coverage",core)
        self.assertNotIn('SetScript("OnUpdate"',audit)
        self.assertIn("function Settings.SaveDiagnosticBaseline",read("Core/Settings.lua"))

    def test_cost_and_capture_regressions(self):
        a=read("Core/DiagnosticAudit.lua")
        d=read("Core/Diagnostics.lua")
        u=read("UI/Diagnostics.lua")
        self.assertIn("bg.GetDB or bg.GetErrors",a)
        self.assertIn("ns.DiagnosticAudit.BugGrabberAPI()",d)
        self.assertIn("GetSessionId",d)
        self.assertIn("external_unknown",a)
        self.assertNotIn("UpdateAddOnMemoryUsage",a.split("function A.Performance()",1)[1])
        self.assertIn("now-prior.time<15",a)
        self.assertIn("coroutine.yield()",a)
        self.assertIn("GetNumRegions",a)
        self.assertIn("function D.RunAsync",d)
        self.assertIn("D.CancelPending();box:ClearFocus()",u)
        self.assertNotIn('Tool("Sample Memory"',u)
        self.assertIn("job.timer:Cancel()",d)
        self.assertIn('C_Timer.NewTimer(.01,Next)',d)
        for page in ("Options","Community","AddonStatus","WarGames","PatchNotes"):
            self.assertIn("RegisterUIRoot",read("UI/"+page+".lua"))

    def test_player_first_diagnostics_disclosure(self):
        u=read("UI/Diagnostics.lua")
        self.assertIn('scan=Button("Run Scan",20,78,174,"gold"',u)
        self.assertIn('D.RunAsync("health"',u)
        self.assertNotIn('Button("Capture errors"',u)
        self.assertNotIn('Stop error capture',u)
        self.assertNotIn('StartCapture',u)
        self.assertIn('advancedAction:SetShown(layoutView or resourceView)',u)
        self.assertIn('advancedAction=Button("Reset baseline"',u)
        self.assertIn('details=Button("Sample memory"',u)
        self.assertIn('copy=Footer("Copy report"',u)
        self.assertIn('box:SetFocus();box:HighlightText()',u)
        self.assertIn('press ctrl+c',u.lower())
        self.assertIn('Footer("Close",626,114,"hall",function() frame:Hide() end)',u)
        self.assertIn('Nothing is sent automatically.',u)
        self.assertNotIn('Run("complete")',u)
        self.assertNotIn('Tool("Release Gate"',u)

    def test_shareable_report_is_explicit_and_local_copy_is_separate(self):
        u=read("UI/Diagnostics.lua")
        d=read("Core/Diagnostics.lua")
        self.assertIn("function D.BuildShareReport",d)
        self.assertIn("function D.IsShareReport",d)
        self.assertIn("local share=D.BuildShareReport(r)",u)
        self.assertNotIn("SetText(D.BuildReport(r,true),D.BuildShareReport(r),true)",u)
        self.assertIn("D.IsShareReport(current)",u)
        self.assertIn("if localDetail and not confirmLocal then",u)
        self.assertIn('copy.label:SetText(Tr("Confirm copy"))',u)
        self.assertIn('Private details omitted. No data sent automatically.',d)
        self.assertNotIn("SaveDiagnosticReport(",u)

    def test_triage_is_advisory_and_bounded(self):
        t=read("Core/DiagnosticTriage.lua")
        d=read("Core/Diagnostics.lua")
        u=read("UI/Diagnostics.lua")
        for marker in ("function T.Analyze", "function T.ValidateShare", "MAX_HISTORY", "MAX_TIMELINE"):
            self.assertIn(marker,t)
        for forbidden in ("CreateFrame(", "C_Timer", "SendAddonMessage", "DuelsReimaginedDB",
                          "RegisterAddonMessagePrefix", "StartDuel(", "OnUpdate"):
            self.assertNotIn(forbidden,t)
        self.assertIn('p.id=="Feature availability" and not Combat()',d)
        self.assertIn("pcall(T.Analyze",d)
        self.assertIn('triage=Footer("Issue summary"',u)
        self.assertIn("D.BuildTriageReport(r)",u)

    def test_report_storage_owned_by_settings(self):
        self.assertIn("function Settings.SaveDiagnosticReport",read("Core/Settings.lua"))
        self.assertNotIn("SaveDiagnosticReport",read("UI/Diagnostics.lua"))
        self.assertNotIn("SaveDiagnosticReport",read("Core/Diagnostics.lua"))
        self.assertIn("while #list>3",read("Core/Settings.lua"))
        self.assertIn("98304",read("Core/Settings.lua"))
        self.assertIn('dofile("tools/community/check_diagnostics_runtime.lua")',
            (ROOT/"tools/community/check_runtime.lua").read_text())

if __name__=="__main__": unittest.main()
