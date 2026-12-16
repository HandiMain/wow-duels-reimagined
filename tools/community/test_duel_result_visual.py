"""Result presentation assets and safe title layout (not a live visual test)."""
from pathlib import Path
import re
import struct
import unittest

ROOT = Path(__file__).resolve().parents[2] / "addon" / "DuelsReimagined"
class ResultVisualTest(unittest.TestCase):
    def test_stat_atlas_is_transparent_and_distinct(self):
        data=(ROOT/"Media/Skin/DuelResultStatIcons.tga").read_bytes()
        self.assertEqual(data[2],2)
        self.assertEqual(data[12:18],bytes((128,0,128,0,32,40)))
        self.assertEqual(len(data),18+128*128*4)
        masks=[]
        for x,y in ((0,0),(64,0),(0,64),(64,64)):
            alpha=bytes(data[18+4*(128*(y+j)+x+i)+3] for j in range(64) for i in range(64))
            masks.append(alpha)
        for alpha in masks[:3]:
            self.assertGreater(sum(v>0 for v in alpha),300)
            self.assertLess(sum(v>0 for v in alpha),2300)
            self.assertGreater(len(set(alpha)),3)
        self.assertEqual(len(set(masks[:3])),3)
        self.assertFalse(any(masks[3]))
    def test_title_clear_of_crest_and_rule(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('DuelResultStatIcons.tga',src)
        self.assertNotIn('INV_Sword_04',src)
        self.assertNotIn('INV_Shield_04',src)
        self.assertNotIn('Spell_Holy_Heal',src)
        self.assertIn('local icons={{0,.5,0,.5},{.5,1,0,.5},{0,.5,.5,1}}',src)
        heading=re.search(r'heading=Label\(card,"VICTORY",(\d+),(\d+),(\d+),-(\d+)',src)
        subtitle=re.search(r'subtitle=Label\(card,"",(\d+),(\d+),(\d+),-(\d+)',src)
        self.assertIsNotNone(heading);self.assertIsNotNone(subtitle)
        self.assertGreaterEqual(int(heading[4]),65+8)
        self.assertLessEqual(int(heading[4])+int(heading[3]),int(subtitle[4]))
    def test_optional_camera_is_result_owned(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        settings=(ROOT/"Core/Settings.lua").read_text()
        self.assertIn("duelFinaleCamera = false",settings)
        self.assertIn("M.Watch(camera.key,1/30",src)
        self.assertIn("camera.zoomPending",src)
        self.assertIn("local function RecoverZoom(z,t)",src)
        self.assertIn("camera.recoveryAmount*1.6",src)
        self.assertNotIn("camera.pitchDone",src)
        self.assertIn('local ok=MoveAxis("yaw",camera.win and 95 or -72',src)
        self.assertIn("motor.kind==kind and motor.direction==direction then return true end",src)
        self.assertNotIn("t-camera.lastMotion<.12",src)
        self.assertIn("data.cameraDelayed=true",src)
        self.assertIn("if not camera.active then return end",src)
        self.assertIn('l.reason~="matching_result_and_finish"',src)
        for marker in ('SetCVar(', 'WorldFrame:Set', 'SetView(', 'MoveViewLeftStart(', 'DoEmote(', 'SetScript("OnUpdate"'):
            self.assertNotIn(marker,src)
    def test_camera_grace_uses_existing_result_timer(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn("local CAMERA_GRACE=1.5",src)
        self.assertIn("local RESULT_DEFER_LIMIT=5",src)
        self.assertIn("Arm(CAMERA_GRACE,ResolvePending)",src)
        self.assertIn("local LIVE_COMBAT_DEFER_LIMIT=12",src)
        self.assertIn("Arm(data.presentationUntil-t,ResolvePending)",src)
        self.assertIn("Arm(regen==true and math.min(.15,remaining) or remaining,ResolvePending)",src)
        self.assertIn("if wants then",src)
        self.assertNotIn("if wants and idle then",src)
        self.assertIn('elseif event=="PLAYER_STOPPED_MOVING" then ResolvePending()',src)
        self.assertIn("t>=data.cameraGraceUntil",src)
        self.assertIn("data.cameraGraceUntil=nil;data.cameraDelayed=true",src)
        self.assertIn("snap.last.id~=data.auditCycle",src)
        self.assertIn("local accepted=PresentOrDefer(data)",src)
        self.assertIn("data.combatBanner=true;data.cameraAwaitingCombat=wants",src)
        self.assertIn("if not data.combatBanner then cameraStarted,cameraWhy=StartCamera(data) end",src)
        self.assertIn("ResolvePending(true);ResolveVisibleCombat(true)",src)
        self.assertIn("CancelTimer();CancelCombatRetry()",src)
        self.assertNotIn("C_Timer.NewTicker",src)
    def test_retired_hud_and_preview_commands(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        settings=(ROOT/"Core/Settings.lua").read_text()
        options=(ROOT/"UI/Options.lua").read_text()
        commands=(ROOT/"Core/Commands.lua").read_text()
        preview=(ROOT/"UI/OptionsPreview.lua").read_text()
        self.assertIn("db.duelFinaleHideHUD = nil",settings)
        self.assertNotIn("duelFinaleHideHUD = false",settings)
        self.assertNotIn("duelFinaleHideHUD",src)
        self.assertNotIn("duelFinaleHideHUD",options)
        self.assertNotIn("finaleHUD",options)
        for marker in ("RegisterStateDriver(", "SetUIVisibility", "UIParent.SetShown", "UIParent:Hide(", "UIParent:Show(", "UIParent.SetAlpha", "UIParent:SetAlpha", "SetIgnoreParentAlpha", "RestoreHUD", "HideHUD", "WorldFrame:Set", "SetBinding(", "DEFAULT_CHAT_FRAME"):
            self.assertNotIn(marker,src)
        for command in ("showdown test", "showdown stop", "finale victory", "finale defeat"):
            self.assertNotIn('Register("'+command+'"',commands)
        self.assertIn('Register("finale stop","Competition","Close the temporary ceremony preview."',commands)
        self.assertIn('ns.TournamentCeremony.StopPreview()',commands)
        self.assertIn("Preview in-game",preview)
        self.assertIn("ns.DuelResult.Preview(state,syncSounds,true)",preview)
        self.assertIn("ns.DuelCountdown.Preview(syncSounds,true)",preview)
        self.assertIn("ns.DuelCountdown.PreviewCinematic(",preview)
        self.assertIn('if S.Get("duelFinaleCamera")~=true then return false',src)
    def test_restored_banner_has_motion_without_changed_resting_geometry(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn("ResultPose(parts,p)",src)
        self.assertIn("ResultPose(p,progress or 1)",src)
        self.assertIn("230*(.89+.11*q)",src)
        self.assertIn("64*(.76+.24*q)",src)
        self.assertNotIn("DuelFinaleVictory.tga",src)
        self.assertNotIn("DuelFinaleDefeat.tga",src)
    def test_single_signature_result(self):
        src=(ROOT/"UI/DuelResult.lua").read_text()
        self.assertIn('DuelResultBanner.tga',src)
        self.assertIn('heading=Label(card,"VICTORY",48,590,58,-74',src)
        self.assertIn('heading:SetTextColor(1,.79,.37)',src)
        self.assertIn('heading:SetTextColor(1,.53,.42)',src)
        self.assertNotIn('PaintTypography',src)
        self.assertNotIn('titleSweep',src)
        self.assertIn('PREVIEW  •  SAMPLE DATA',src)
        for retired in ('EquippedResult','ResultTexture','styleId','M.Loop(','SetCharacterCosmetic'):
            self.assertNotIn(retired,src)
        gallery=(ROOT/"UI/DuelistCollectionsUI.lua").read_text()
        self.assertNotIn('Result Styles',gallery)
        self.assertNotIn('R.Preview(outcome,selected)',gallery)
        options=(ROOT/"UI/Options.lua").read_text()
        self.assertIn('Preview victory',options)
        self.assertIn('Preview defeat',options)
        for style in ('Frozen','Infernal','Arcane','Fel','Celestial','Horde','Alliance'):
            self.assertFalse((ROOT/"Media/Skin"/("Result"+style+".blp")).exists())
        collections=(ROOT/"Core/DuelistCollections.lua").read_text()
        self.assertNotIn('{"result",',collections)
        self.assertNotIn('challenge-w78',(ROOT/"Core/Challenges.lua").read_text())

if __name__=="__main__":
    unittest.main()
