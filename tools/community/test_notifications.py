from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(p): return (ROOT/p).read_text(encoding="utf-8")
class NotificationTests(unittest.TestCase):
    def test_shared_card_and_effects_channel(self):
        u=read("UI/Notifications.lua")
        for token in ('Audio.Play(sample and "notificationPreview" or warning and "warning" or "notification",PlaySoundFile,path,"SFX",duration,custom)','ns.Motion','ns.Presence.Subscribe','ns.DuelDetection.Subscribe',
                      'GetNotificationAnchor','ns.NotificationContent.Insert(queue,snapshot)','PREVIEW: Addon update','Settings.SnoozeUpdate',
                      'ns.Footer.ShowReleaseLink','NotificationArt.png'):
            self.assertIn(token,u)
        self.assertIn('if #queue>=8',read("UI/NotificationContent.lua"))
        for token in ('SetCVar(','SendAddonMessage(','RecordLocalObservation(','OnUpdate','"Master"'):
            self.assertNotIn(token,u)
        self.assertTrue((ROOT/"Media/Sounds/Notifications/General.mp3").is_file())
        self.assertTrue((ROOT/"Media/Skin/NotificationArt.png").is_file())
    def test_release_evidence_and_development_gate(self):
        u=read("Core/UpdateNotices.lua")
        self.assertIn('if n>=2',u)
        self.assertIn('if channel~="release" or not latest',u)
        self.assertIn('if channel~="release" then return end',u)
        self.assertIn('Plain(m.channel)=="release"',u)
        self.assertIn('development build; preview only',u)
        self.assertIn('U.LatestPublished(catalogue)',u)
        self.assertIn('released==v',u)
        self.assertIn('r.demo~=false or r.candidate==true',u)
        self.assertNotIn('Comm.Send',u)

    def test_visual_atlas_and_shared_button_sampling(self):
        import struct
        data=(ROOT/"Media/Skin/NotificationArt.png").read_bytes()
        self.assertEqual(struct.unpack(">II",data[16:24]),(1024,512))
        u=read("UI/Notifications.lua")
        self.assertIn('8,8,792,356',u)
        self.assertIn('8,372,792,66',u)
        self.assertIn('tx:SetTexture(ART)',u)
        self.assertIn('local ax=gold and 320 or 8',u)
        self.assertIn('32,14,88,20,820,112,192,44',u)
        self.assertIn('290,14,88,20,820,168,192,44',u)
        self.assertIn('118,12,174,24',u)
        self.assertIn('448.5/512,503.5/512',u)
        self.assertNotIn('218.25/256',u)

    def test_rank_promotion_preview_contract(self):
        u=read("UI/Notifications.lua")
        for token in ('ns.CompetitiveUI.CreateRankEmblem','ns.SeasonRules','PREVIEW: Rank promotion',
                      'path==PROMOTION_SOUND and PROMOTION_SOUND_SECONDS','C_Timer.NewTimer',
                      'CancelExpiry(true)','preview:promotion','function N.PreviewPromotion()'):
            self.assertIn(token,u)
        self.assertIn('Preview rank promotion',read("UI/Options.lua"))
        self.assertNotIn('Register("notify rank"',read("Core/Commands.lua"))
        self.assertNotIn('message=="notify rank"',read("Core/Commands.lua"))
        self.assertIn('previewRankPromotion={"notification","promotion"}',read("UI/Options.lua"))
        self.assertIn('ns.Notifications.CreateEmbedded',read("UI/OptionsPreview.lua"))
        self.assertNotIn('ns.Notifications.PreviewPromotion()',read("UI/Options.lua"))
        self.assertTrue((ROOT/"Media/Skin/RankPromotionArt.tga").is_file())

    def test_studio_offers_one_rank_reveal(self):
        studio=read("UI/OptionsPreview.lua")
        states=studio.split("notification={{",1)[1].split("boundary={{",1)[0]
        self.assertEqual(states.count('key="placement"'),1)
        self.assertNotIn('key="promotion"',states)
        self.assertIn('if k=="notification" and s=="promotion" then s="placement" end',studio)
        self.assertIn("ns.RankReveal.Preview(syncSounds)",studio)
        self.assertNotIn("OptionsPreview.PreviewRank(",read("UI/Options.lua"))
        preview=read("UI/RankReveal.lua").split("function R.Preview(",1)[1].split("function R.Replay(",1)[0]
        self.assertNotIn("tier",preview)
        self.assertNotIn("samples",preview)

    def test_milestone_celebrations_use_shared_view_and_queue(self):
        u,c,p=(read("UI/Notifications.lua"),read("UI/NotificationContent.lua"),read("UI/OptionsPreview.lua"))
        for marker in ('local function Pose(m,p)', 'oldRankArt.Paint(m.oldRank)',
                       'liveView.Pose(m,p)', 'view.Pose(m,Clamp((elapsed-.32)/math.max(.01,duration-.32)))',
                       'ns.NotificationContent.Intensity(m)', 'ns.NotificationContent.Advancements(p)',
                       'advancementSeen[win.id]=true', 'if not Enqueue(m) then return false,"Preview unavailable" end',
                       'current.preview and current.previewSound==false'):
            self.assertIn(marker,u)
        # A preview must be visibly placed before Studio is allowed to close.
        self.assertIn('if current and current.studioPreview and card:IsShown() then return true end',u)
        self.assertIn('if current and current.studioPreview then Clear() end',u)
        self.assertIn('if queue[i].studioPreview then table.remove(queue,i) end',u)
        self.assertIn('if Settings.Get("reduceMotion") then p=1 end',u)
        self.assertIn('row.confirmed~=true',c)
        self.assertIn('p.scope~="TOURNAMENT"',c)
        self.assertIn('m.state=="done" and not m.bye and m.winner==guid',c)
        self.assertIn('ns.Notifications.PreviewInGame(state,syncSounds)',p)
        self.assertEqual(u.count('local queue,seen='),1)
        for marker in ('key="placement"', 'key="record"', 'key="legendary"', 'key="advancement"'):
            self.assertIn(marker,p)
        for marker in ('UIParent:SetAlpha', 'SetUIVisibility', 'C_Timer.NewTicker', 'SendAddonMessage'):
            self.assertNotIn(marker,u)

    def test_timeline_clamp_is_visible_to_both_playback_paths(self):
        u=read("UI/Notifications.lua")
        declaration="local function Clamp(v)"
        self.assertEqual(u.count(declaration),1)
        self.assertLess(u.index(declaration),u.index("local function NewNotificationView"))
        self.assertIn("Clamp((now-started)/duration)",u)
        self.assertIn("view.Pose(m,Clamp((elapsed-.32)/math.max(.01,duration-.32)))",u)

    def test_ascension_effects_share_bounded_pose_and_cleanup(self):
        u,p=read("UI/Notifications.lua"),read("UI/OptionsPreview.lua")
        for marker in ('local function EffectsPose(m,p,level)', 'local function StopFX()', 'for i=1,16 do',
                       'level==3 and 16 or 12', 'EffectsPose(m,p,level)',
                       'fx:EnableMouse(false)', 'if fx.SetClipsChildren then fx:SetClipsChildren(true) end',
                       'liveView.StopFX()', 'if current then liveView.Pose(current,1) end',
                       'rankArt:SetScale(rank and (1+.13*pop) or 1)',
                       'recordValue:SetScale(record and 1+.12*pop or 1)',
                       'function N.GetPreviewDuration(state)', 'local duration=CelebrationDuration(m)'):
            self.assertIn(marker,u)
        self.assertIn('ns.Notifications.GetPreviewDuration(state)',p)
        self.assertIn('if level<2 or p>=1 or Settings.Get("reduceMotion") then StopFX();return end',u)
        for marker in ('BoundaryHalo.tga','ProfileEffectGlow.tga','ProfileEffectSpark.tga','ProfileEffectArc.tga'):
            self.assertIn(marker,u)
            self.assertTrue((ROOT/"Media/Skin"/marker).is_file())
        self.assertNotIn('CreateAnimationGroup(',u)
        self.assertNotIn('C_Timer.NewTicker',u)

    def test_rank_polish_and_warning_share_the_existing_timeline(self):
        u=read("UI/Notifications.lua")
        for marker in ('if m.kind=="promotion" then return m.placement and 4 or 3 end',
                       'if m.kind=="warning" then return 1.5 end',
                       'local pulse=math.sin(2*math.pi*p)^2',
                       'WarningPose(p)', 'warningAlert:EnableMouse(false)',
                       'warningSweep:Hide();warningBurst:Hide()',
                       'warningIconStage:SetScale(1)',
                       'or current.kind=="warning") then liveView.Pose(current,0) end'):
            self.assertIn(marker,u)
        self.assertIn('if Settings.Get("reduceMotion") then p=1 end',u)

    def test_cinematic_countdown_context_excludes_ordinary_duels(self):
        u,p=read("UI/DuelCountdown.lua"),read("UI/OptionsPreview.lua")
        self.assertIn('return context=="ranked" or context=="showdown"',u)
        self.assertIn('if not V.UsesCinematic(activeContext) then return nil end',u)
        self.assertIn('if not data then return nil end',u)
        self.assertIn('and ns.DuelCountdown.UsesCinematic(Context())',p)
        self.assertIn('if ns.DuelCountdown.UsesCinematic(context) and stage<3 then',p)

    def test_preview_audio_cannot_take_live_ownership(self):
        a,c,d,r,n=(read("Core/AudioPlayback.lua"),read("Core/CountdownAudio.lua"),read("UI/DuelCountdown.lua"),read("UI/DuelResult.lua"),read("UI/Notifications.lua"))
        for owner in ("countdownPreview","resultPreview","notificationPreview"):
            self.assertIn(owner+'={lane="main",priority=1',a)
        self.assertIn('policy.sample or owner=="notification"',a)
        self.assertIn('policies[primary.owner].sample',a)
        self.assertIn('if not BeginStage(preview,owner)',c)
        self.assertIn('if LiveResultHeld() then return false',d)
        self.assertIn('PlayFight(preview==true,activeContext,true)',d)
        self.assertIn('Play(stage,preview==true,activeContext,true)',d)
        self.assertIn('if not data.live and R.BlocksNotifications() then return false',r)
        self.assertIn('if R.BlocksNotifications() then return false',r)
        self.assertIn('PlayResult(win and "victory" or "defeat",not data.live,true)',r)
        self.assertIn('if sample then lastPreviewSound=now elseif warning',n)
        self.assertIn('Audio.Stop("notificationPreview")',n)

    def test_promotion_sound_and_lifetime(self):
        import hashlib
        sound=(ROOT/"Media/Sounds/Notifications/RankPromotion.mp3").read_bytes()
        self.assertEqual(len(sound),65350)
        self.assertEqual(hashlib.sha1(b"blob "+str(len(sound)).encode()+b"\0"+sound).hexdigest(),
                         "fdbd9da857f3bbb6fa3ac8ebef05e327a7702807")
        u=read("UI/Notifications.lua")
        self.assertIn("local PROMOTION_SOUND_SECONDS=8.04",u)
        self.assertIn("PROMOTION_SOUND_SECONDS+2",u)

    def test_achievement_art_audio_and_shared_bridge(self):
        import hashlib,struct
        def blob(data):
            return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
        for name,expected in {"General":"2ffad6f66b3dfe2f692a8dddbc4ab1bfc617d6c8",
                              "Record":"edcb5efec0a17124719a9448b34eb587ca14191f",
                              "Tournament":"9b8c707f20ab5e5d38121cf887ffd7c60788908c"}.items():
            self.assertEqual(blob((ROOT/f"Media/Sounds/Notifications/{name}.mp3").read_bytes()),expected)
        sound=(ROOT/"Media/Sounds/Notifications/Achievement.mp3").read_bytes()
        self.assertEqual(blob(sound),"c265cfe6ef304c9e8f2a75aa4160e43c34e29037")
        art=(ROOT/"Media/Skin/AchievementNotificationArt.png").read_bytes()
        self.assertEqual(blob(art),"3fe53bb5c77bccfda64ae9c0ef253ff4526be1df")
        self.assertEqual(struct.unpack(">II",art[16:24]),(1024,512))
        u=read("UI/Notifications.lua")
        for token in ('ACHIEVEMENT_SOUND_SECONDS=6.426094','ACHIEVEMENT_SOUND_SECONDS+2',
                      'path==ACHIEVEMENT_SOUND and ACHIEVEMENT_SOUND_SECONDS','ns.AchievementUI.PaintAchievementIcon',
                      'function N.CheckAchievements()','function N.ResetAchievementPreview()'):
            self.assertIn(token,u)
        self.assertNotIn('Register("notify achievement"',read("Core/Commands.lua"))
        self.assertNotIn('message=="notify achievement"',read("Core/Commands.lua"))
        self.assertIn('previewAchievement={"notification","achievement"}',read("UI/Options.lua"))
        self.assertIn('ns.Notifications.CreateEmbedded',read("UI/OptionsPreview.lua"))
        self.assertNotIn('ns.Notifications.PreviewAchievement()',read("UI/Options.lua"))
        self.assertIn('Preview achievement notification',read("UI/Options.lua"))

    def test_achievement_points_share_wreath_center(self):
        u=read("UI/Notifications.lua")
        self.assertIn('achPoints=AchLabel("",20,C.pale,326,58,61,28)',u)
        self.assertIn('achPointsLabel=AchLabel("Points",11,C.pale,326,83,61,18)',u)

    def test_warning_compact_art_and_preview(self):
        import hashlib,struct
        sound=(ROOT/"Media/Sounds/Notifications/Warning.mp3").read_bytes()
        self.assertEqual(len(sound),25121)
        self.assertEqual(hashlib.sha1(b"blob "+str(len(sound)).encode()+b"\0"+sound).hexdigest(),
                         "aa3178ebda3c825a193bf8d8f8c28afb973f3efa")
        art=(ROOT/"Media/Skin/WarningNotificationArt.png").read_bytes()
        self.assertEqual(struct.unpack(">II",art[16:24]),(1024,256))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(art)).encode()+b"\0"+art).hexdigest(),"d40e0f76abfdc885ea5fb71321cc625611f18003")
        u=read("UI/Notifications.lua")
        for token in ('WARN_WIDTH,WARN_BODY,WARN_EXTENSION=320,72,14',
                      'path==WARNING_SOUND and WARNING_SOUND_SECONDS',
                      'local WARNING_SOUND_SECONDS=1.227750','WARNING_SOUND_SECONDS+2','function N.PreviewWarning()',
                      'id="preview:warning",kind="warning",preview=true',
                      'Visible(warning,warned);Visible(warningConnector,warned);Visible(warningClose,warned)'):
            self.assertIn(token,u)
        self.assertNotIn('Register("notify warning"',read("Core/Commands.lua"))
        self.assertNotIn('message=="notify warning"',read("Core/Commands.lua"))
        self.assertIn('previewWarning={"notification","warning"}',read("UI/Options.lua"))
        self.assertIn('ns.Notifications.CreateEmbedded',read("UI/OptionsPreview.lua"))
        self.assertNotIn('ns.Notifications.PreviewWarning()',read("UI/Options.lua"))
        self.assertIn('Preview warning notification',read("UI/Options.lua"))
