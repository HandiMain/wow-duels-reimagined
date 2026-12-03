"""Static integration contracts for the isolated Options preview."""
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path):return (ROOT/path).read_text(encoding="utf-8")

class LiveOptionsPreviewTests(unittest.TestCase):
    def test_one_preview_panel_and_six_types(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertEqual(o.count("ns.OptionsPreview.Create("),1)
        self.assertIn("previewOpen=false",o)
        self.assertIn("if width<740 then return nil end",o)
        self.assertIn("-pw-42,17",o)
        self.assertIn("narrowStudio",o)
        self.assertIn("previewPanel.Refresh()",o)
        for key in ("countdown","showdown","result","ranked","notification","boundary"):
            self.assertIn('key="'+key+'"',p)
        for key in ("previewBoundary","previewDuelCountdown","previewRankedConfrontation","previewResultwon","previewResultlost","previewUpdateNotification","previewRankPromotion","previewAchievement","previewWarning"):
            self.assertIn(key+"={",o)
            self.assertIn('RegisterOption("'+key+'"',o)
        for name in ("boundaryPreview","countdownPreview","rankedPreview","victoryPreview","defeatPreview","notifyPreview","promotionPreview","achievementPreview","warningPreview"):
            self.assertNotIn("A("+name,o)
        toc=read("DuelsReimagined.toc")
        self.assertLess(toc.index("UI\\OptionsPreview.lua"),toc.index("UI\\Options.lua"))
    def test_shared_actual_art_and_no_gameplay_writes(self):
        p=read("UI/OptionsPreview.lua")
        for marker in ("ns.DuelCountdown.CreateEmbeddedGlyph","ns.DuelCountdown.CreateEmbeddedRanked","ns.DuelResult.CreateEmbedded","ns.Notifications.CreateEmbedded","ns.DuelBoundaryUI.StateColor","ns.DuelBoundary.DistanceText"):
            self.assertIn(marker,p)
        for marker in ("Enqueue(","Settings.Set(","SetParent(UIParent","UnitPosition(","SendAddonMessage(","Save"):
            self.assertNotIn(marker,p)
        self.assertIn("NewGlyphRenderer(root)",read("UI/DuelCountdown.lua"))
        self.assertIn("NewVersusRenderer(root",read("UI/DuelCountdown.lua"))
        self.assertIn("BuildResultScene(root)",read("UI/DuelResult.lua"))
        self.assertIn("NewNotificationView(card",read("UI/Notifications.lua"))
    def test_cancellation_and_local_audio(self):
        p,o,a=read("UI/OptionsPreview.lua"),read("UI/Options.lua"),read("Core/CountdownAudio.lua")
        self.assertIn("M.Stop(animationKey)",p)
        self.assertIn("stepTimer:Cancel()",p)
        self.assertIn('f:SetScript("OnHide",function()Stop();StopWorld();',p)
        self.assertIn('f:RegisterEvent("PLAYER_REGEN_DISABLED")',p)
        self.assertIn('d.state~="idle"',a)
        self.assertIn('kind~="preview" and handle',a)
        self.assertIn('ns.CountdownAudio.Stop("preview")',o)
        for name in ("soundPack","fightPack","victoryAudio.pack","defeatAudio.pack"):
            self.assertIn("AudioAction("+name,o)

    def test_studio_settings_and_synced_playback(self):
        o,p,a=read("UI/Options.lua"),read("UI/OptionsPreview.lua"),read("Core/CountdownAudio.lua")
        self.assertIn('local syncSounds=true',p)
        self.assertIn('lastCue~=stage',p)
        self.assertIn('PreviewCue("countdown",3-stage)',p)
        self.assertIn('PreviewCue("fight")',p)
        self.assertIn('state=="lost" and "defeat" or "victory"',p)
        self.assertIn('state==1 and 1 or state==2 and 2 or 3',a)
        self.assertIn("function panel.OnEditorLayout",o)
        self.assertIn("widget.optionsReveal=reveal",o)
        self.assertIn("if not editorEntries[widget] then",o)
        self.assertIn("f.RefreshEditor(true)",p)
        self.assertIn("winButton.selection",p)

    def test_visual_effects_owned_only_by_studio(self):
        o=read("UI/Options.lua")
        groups=o.split("local groups={",1)[1].split("if warConsentRow",1)[0]
        self.assertEqual(groups.count("{card="),4)
        self.assertNotIn("card=countdownCard",groups)
        self.assertNotIn("Visuals & Effects",groups)
        self.assertIn("countdownCard:Hide()",o)
        self.assertIn('if name=="Combat Visuals" or name=="Visuals & Effects" or name=="Customization Studio" then',o)
        self.assertIn('OpenPreview("countdown");return true',o)
        self.assertIn("BindEntry(entry,card,panel.editorScroll",o)

    def test_notification_and_boundary_settings_owned_only_by_studio(self):
        o=read("UI/Options.lua")
        groups=o.split("local groups={",1)[1].split("if warConsentRow",1)[0]
        self.assertNotIn("card=hudNotificationsCard",groups)
        self.assertNotIn("card=boundaryCard",groups)
        self.assertNotIn("StudioLink(",o)
        self.assertIn("hudNotificationsCard:Hide();boundaryCard:Hide()",o)
        self.assertIn("notification={visual={E(notifyRow)},sound={E(notifySoundRow)}}",o)
        self.assertIn("boundary={visual={E(boundaryRows[1]),",o)
        self.assertIn('if name=="Notifications" then OpenPreview("notification");return true end',o)
        self.assertIn('if name=="Boundary Assistant" then OpenPreview("boundary");return true end',o)
        self.assertEqual(o.count("E(notifyRow)"),1)
        self.assertEqual(o.count("E(boundaryRows[1])"),1)

    def test_studio_visual_fidelity_and_local_density(self):
        o,p,w,d,s=(read(f"UI/{name}.lua") for name in ("Options","OptionsPreview","Widgets","DuelResult","Style"))
        self.assertIn('StudioHeaderArt.tga',p)
        self.assertIn('drape:SetTexCoord(.25,1,0,1)',p)
        self.assertIn('crest:SetTexCoord(0,.25,0,1)',p)
        self.assertIn('local horizontal=w>=math.ceil(485*math.max(1,scale))',p)
        self.assertIn('local two=width>=math.ceil(510*math.max(1,scale))',o)
        self.assertIn('local vh=math.max(80,math.min(220,math.floor((w-24)/3.35)',p)
        self.assertIn('editorBody:SetWidth(math.max(1,w-42))',p)
        self.assertIn('widget.optionsDense=true',o)
        self.assertIn('self.optionsDense and 24 or 28',w)
        self.assertIn('self.optionsDense and 26 or 32',w)
        self.assertIn('function Style.ResizeText(label,size)',s)
        self.assertIn('entry.size=size',s)
        self.assertIn('vignette:SetPoint("TOPLEFT",parent,"TOPLEFT",1,-1)',d)
        self.assertIn('vignette:SetBlendMode("ADD")',d)
        art=(ROOT/"Media/Skin/StudioHeaderArt.tga").read_bytes()
        self.assertEqual(len(art),18+256*64*4)
        self.assertEqual(art[2],2)
        self.assertEqual(art[12:16],bytes((0,1,64,0)))
        self.assertEqual(art[16:18],bytes((32,40)))
        for left,right in ((0,64),(64,256)):
            alpha=[art[18+4*(y*256+x)+3] for y in range(64) for x in range(left,right)]
            self.assertGreater(sum(a>0 for a in alpha),100)
            self.assertIn(0,alpha)
