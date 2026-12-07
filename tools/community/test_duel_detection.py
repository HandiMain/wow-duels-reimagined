"""Duel detection single-owner and diagnostic integration contracts."""
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]
ADDON=ROOT/"addon"/"DuelsReimagined"

class DuelDetectionContracts(unittest.TestCase):
    def test_both_clients_and_shared_identity(self):
        toc=(ADDON/"DuelsReimagined.toc").read_text()
        self.assertEqual(toc.count("Core\\DuelDetection.lua"),1)
        self.assertLess(toc.index("Core\\Group.lua"),toc.index("Core\\DuelDetection.lua"))
        self.assertNotIn("AllowLoadGameType",next(l for l in toc.splitlines()
            if l.startswith("Core\\DuelDetection.lua")))
        self.assertIn("function Group.ReadPlayerIdentity(unit)",
            (ADDON/"Core/Group.lua").read_text())

    def test_passive_local_owner(self):
        s=(ADDON/"Core/DuelDetection.lua").read_text()
        for forbidden in ("COMBAT_LOG_EVENT_UNFILTERED","PLAYER_REGEN_DISABLED",
                          'SetScript("OnUpdate"',"NewTicker","SendAddonMessage",
                          "DuelsReimaginedDB","AcceptDuel(","CancelDuel(",
                          "ForfeitDuel(","StartDuel("):
            self.assertNotIn(forbidden,s)
        for required in ("DUEL_COUNTDOWN","DUEL_FINISHED","DUEL_WINNER_KNOCKOUT",
                         "DUEL_WINNER_RETREAT","Safety.Plain(v,api)", "RuntimeSafety=ns.RuntimeSafety",
                         "ns.Group.ReadPlayerIdentity(unit)","rankEligible=false",
                         'scope="LOCAL"',"function D.GetSnapshot()",
                         "function D.Subscribe(fn)"):
            self.assertIn(required,s)

    def test_solo_sandbox_isolated_and_repeatable(self):
        e=(ADDON/"Core/DuelDetection.lua").read_text()
        s=(ROOT/"tools/community/fixtures/DuelSelfTest.lua").read_text()
        toc=(ADDON/"DuelsReimagined.toc").read_text()
        self.assertNotIn("Core\\DuelSelfTest.lua",toc)
        self.assertFalse((ADDON/"Core/DuelSelfTest.lua").exists())
        self.assertIn('loadfile("tools/community/fixtures/DuelSelfTest.lua")',
            (ROOT/"tools/community/check_duel_detection_runtime.lua").read_text())
        self.assertIn("local function BuildDetector(ns, api)",e)
        self.assertIn('scope="LOCAL", GetTime=GetTime',e)
        self.assertIn('scope="SIMULATED",GetTime=function() return clock end',e)
        self.assertIn("function live.NewSandbox",e)
        self.assertIn("before.revision==after.revision",s)
        self.assertIn('s.last.scope=="SIMULATED" and not s.last.rankEligible',s)
        for forbidden in ("_G.", "SendAddonMessage", "DuelsReimaginedDB",
                          "C_Timer.After", "AcceptDuel(", "StartDuel("):
            self.assertNotIn(forbidden,s)
        commands=(ADDON/"Core/Commands.lua").read_text()
        # The owner explicitly authorized a temporary H14 visual rehearsal.
        # No duel sandbox or generic debug/test command may be exposed.
        # Remove this exact allow-list when H14's temporary fixture is removed.
        routes=[line.strip() for line in commands.splitlines() if line.strip().startswith('Register("test')]
        expected=[
            'Register("test host","Research","Start isolated tournament host rehearsal.",function()',
            'Register("test player","Research","Start isolated tournament player rehearsal.",function()',
            'Register("test stop","Research","End rehearsal and clear sample data.",function()ns.TournamentRehearsal.Stop()end)',
        ]
        self.assertEqual(routes,expected)
        rehearsal=(ADDON/"UI/TournamentRehearsal.lua").read_text()
        self.assertIn("not ns.TournamentSession.IsActive()",rehearsal)
        self.assertIn("R.NewMeetingRehearsal",rehearsal)
        for forbidden in ("SendAddonMessage", "DuelsReimaginedDB", "AcceptDuel(", "StartDuel(", "TournamentSession.Command(", "TournamentSession.PublishDraft("):
            self.assertNotIn(forbidden,rehearsal)

    def test_runtime_and_diagnostic_commands(self):
        test=(ROOT/"tools/community/check_runtime.lua").read_text()
        self.assertIn('dofile("tools/community/check_duel_detection_runtime.lua")',test)
        cmd=(ADDON/"Core/Commands.lua").read_text()
        self.assertIn('Register("diagnostics","General"',cmd)
        self.assertIn("ns.DiagnosticsUI.Open()",cmd)
        self.assertNotIn("ns.DuelDetection.PrintStatus",cmd)
        self.assertNotIn('Register("trace"',cmd)
        self.assertIn("ns.Window.Toggle()",cmd)

if __name__=="__main__":
    unittest.main()
