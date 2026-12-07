"""Static integration contracts for the isolated Options preview."""
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path):return (ROOT/path).read_text(encoding="utf-8")

class LiveOptionsPreviewTests(unittest.TestCase):
    def test_one_preview_panel_and_six_types(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertEqual(o.count("ns.OptionsPreview.Create("),1)
        self.assertIn('activePage=="studio"',o)
        self.assertIn('activePage=="options"',o)
        self.assertIn('previewPanel:SetPoint("TOPLEFT",Window.content,"TOPLEFT",18,-12)',o)
        self.assertNotIn("narrowStudio",o)
        n,w=read("UI/Navigation.lua"),read("UI/Window.lua")
        self.assertIn('key = "studio", label = "Studio"',n)
        self.assertIn('local isStudio = page.studio == true',w)
        self.assertIn('Motion.Loop(key,4.8,Paint)',n)
        self.assertIn('button:HookScript("OnHide",Stop)',n)
        self.assertIn('ns.Settings.Get("reduceMotion")',n)
        self.assertIn('Window.footer:HookScript("OnHide",Stop)',n)
        self.assertIn('ns.Navigation.SelectKey("studio","studio")',o)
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
    def test_h23_expanded_preview_is_session_only_and_reuses_host(self):
        p,o=read("UI/OptionsPreview.lua"),read("UI/Options.lua")
        self.assertIn('f.previewDock={expanded=false}',p)
        self.assertIn('editor:SetShown(not dock.expanded)',p)
        self.assertIn('if k~=kind then f.SetExpanded(false,true) end',p)
        self.assertIn('Stop();StopWorld();f.SetExpanded(false,true)',p)
        self.assertIn('if event~="PLAYER_REGEN_ENABLED" then f.SetExpanded(false,true)',p)
        self.assertIn('previewPanel.SetExpanded(false);previewPanel.Select(kind,state)',o)
        self.assertIn('previewPanel.GetEditorScroll()',o)
        self.assertIn('previewPanel.SetEditorScroll(offset)',o)
        self.assertEqual(p.count('local viewport=CreateFrame("Frame",nil,f)'),1)
        self.assertNotIn('Settings.Set(',p)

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
        self.assertIn('if not Audio.CanPlay("preview") then return false end',a)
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
        self.assertIn('winButton.plate:SetStyle(state=="won" and "studioSelected" or "studioControl")',p)
        self.assertNotIn("winButton.selection",p)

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
        self.assertIn('StudioFabric.png',p)
        self.assertIn('drape:SetTexture(MEDIA.."StudioFabric.png")',p)
        self.assertIn('Style.StudioGlyph(header,0,39)',p)
        self.assertIn('local horizontal=w>=math.ceil(485*math.max(1,scale))',p)
        self.assertIn('local two=width>=math.ceil(510*math.max(1,scale))',o)
        self.assertIn('local vh=P.DockHeight(w,h,y,dock.expanded,split)',p)
        self.assertIn('math.min(310,math.floor((w-24)/2.8)',p)
        self.assertIn('editorBody:SetWidth(math.max(1,w-42))',p)
        self.assertIn('widget.optionsDense=true',o)
        self.assertIn('self.optionsDense and 30 or 28',w)
        self.assertIn('self.optionsDense and 28 or 30',w)
        self.assertIn('function Style.ResizeText(label,size)',s)
        self.assertIn('entry.size=size',s)
        self.assertIn('vignette:SetPoint("TOPLEFT",parent,"TOPLEFT",1,-1)',d)
        self.assertIn('vignette:SetBlendMode("ADD")',d)
        # The isolated icon/fabric artwork is independent from all labels.
        import struct
        art=(ROOT/"Media/Skin/StudioDecor.png").read_bytes()
        self.assertEqual(art[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">II",art,16),(128,128))
        self.assertIn(b"tRNS",art)
        self.assertIn('Style.Plate(f,"studioShell",{corner=14,center=false})',p)
        self.assertIn('Style.StudioAction(f,"Play preview",7,true)',p)
        self.assertIn('sync.studioGlyph:SetShown(syncSounds)',p)
        self.assertIn('controlSkin:SetAlpha(0)',w)
        self.assertIn('Style.Plate(control,"studioControl",{corner=7})',w)
        self.assertIn('visual:SetHeight(maxHeight);sound:SetHeight(maxHeight)',o)
        self.assertIn('local categoryIcons={Interface=1',o)
        self.assertIn('Style.StudioGlyph(card.optionsBand,label=="Visuals" and 5 or 6,25)',o)
        self.assertIn('function Style.StudioAction(parent,caption,slot,primary)',s)

    def test_reference_plates_and_comfortable_spacing(self):
        import struct
        o,p,s,w=(read(f"UI/{name}.lua") for name in ("Options","OptionsPreview","Style","Widgets"))
        for name,size in (("StudioPlates.png",(256,128)),("StudioFabric.png",(256,64))):
            art=(ROOT/"Media/Skin"/name).read_bytes()
            self.assertEqual(art[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack_from(">II",art,16),size)
            self.assertIn(b"tRNS",art)
        for name in ("studioExpanded","studioCard","studioShell"):
            self.assertIn(name+' = { path=PLATE_ROOT .. "StudioPlates.png"',s)
        for name in ("studioAccordion","studioPrimary","studioSelected","studioControl"):
            self.assertIn(name+' = { path=PLATE_ROOT .. "StudioButtons.png"',s)
        self.assertIn('g.button.plate:SetStyle(on and "studioSelected" or "studioAccordion")',o)
        self.assertIn('math.ceil(30*scale)',o)
        self.assertIn('Style.ResizeText(widget.name,14)',o)
        self.assertIn('local bh=math.ceil(42*math.max(1,scale))',o)
        self.assertIn('picker.control:SetWidth(pickerControl)',p)
        self.assertIn('header:SetHeight(58)',p)
        self.assertIn('play:SetSize(bw,32)',p)
        self.assertIn('resultSounds[4].gapBefore=5',o)

    def test_studio_chrome_keeps_existing_controls_and_renderers(self):
        o,p,s=(read(f"UI/{name}.lua") for name in ("Options","OptionsPreview","Style"))
        self.assertIn('g.body:SetShown(on)',o)
        self.assertIn('g.button.plate:SetStyle(on and "studioSelected" or "studioAccordion")',o)
        self.assertIn('card.optionsFace:SetTexCoord(.56,.69,.03125,.10)',o)
        self.assertIn('Style.Fill(f,{.022,.023,.024,1})',p)
        self.assertIn('if opts.center==false then m:Hide() end',s)
        self.assertIn('Style.Plate(checkBox,"studioControl",{corner=4,layer="BACKGROUND"})',p)

    def test_sync_sounds_has_visible_button_and_clear_check_state(self):
        p=read("UI/OptionsPreview.lua")
        sync=p.split('local sync=Style.Action(f,"Sync sounds"',1)[1].split('play:SetScript("OnClick"',1)[0]
        self.assertIn('plate="studioControl"',sync)
        self.assertNotIn('sync.plate:SetAlpha(0)',sync)
        self.assertIn('checkBox:SetSize(20,20)',sync)
        self.assertIn('sync.studioGlyph:SetShown(syncSounds)',sync)
        self.assertIn('Stop();syncSounds=not syncSounds',sync)
        self.assertIn('local syncSounds=true',p)

    def test_studio_feedback_tints_only_the_existing_plate(self):
        s,w,p,o=(read(f"UI/{name}.lua") for name in ("Style","Widgets","OptionsPreview","Options"))
        self.assertIn('hover,press=Style.PlateFeedback(button.plate)',s)
        self.assertIn('studioFeedback=true,plateCorner=caption=="" and 7 or 8',s)
        self.assertIn('studioHover,studioPress=Style.PlateFeedback(self.studioChrome)',w)
        self.assertIn('if studioPress then return studioPress end',w)
        self.assertIn('return (studioHover or normalHover):GetAlpha()',w)
        self.assertIn('local normalHover = Style.Fill(control, C.goldDim)',w)
        self.assertIn('normalHover:SetAlpha(0)',w)
        self.assertNotIn('winButton.selection',p)
        self.assertNotIn('loseButton.selection',p)
        self.assertIn('button:SetSize(28,28)',o)
        self.assertIn('studioFeedback=true,plateCorner=8',p)
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code="local Style={}\nfunction Style.PlateFeedback"+s.split("function Style.PlateFeedback",1)[1].split("function Style.LitBand",1)[0]
        code+="""
local plate={calls=0}
function plate:SetTint(r,g,b)
    self.calls=self.calls+1
    assert(r>=0 and r<=1 and g>=0 and g<=1 and b>=0 and b<=1)
    self.r,self.g,self.b=r,g,b
end
local hover,press=Style.PlateFeedback(plate)
assert(plate.calls==0)
hover:SetAlpha(.24)
assert(hover:GetAlpha()==.24 and plate.r==1 and plate.b<1)
press:SetAlpha(.64)
assert(press:GetAlpha()==.64 and plate.r<1)
hover:SetAlpha(0)
assert(plate.r<1)
press:SetAlpha(0)
assert(plate.r==1 and plate.g==1 and plate.b==1)
press:SetAlpha(9)
assert(press:GetAlpha()==1)
press:SetAlpha(-1)
assert(press:GetAlpha()==0 and plate.r==1 and plate.g==1 and plate.b==1)
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)

    def test_studio_button_art_has_matching_padded_slice_geometry(self):
        import struct
        import zlib
        s=read("UI/Style.lua")
        art=(ROOT/"Media/Skin/StudioButtons.png").read_bytes()
        self.assertEqual(art[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">IIBB",art,16),(256,256,8,6))
        offset=8
        compressed=[]
        while offset<len(art):
            size=struct.unpack_from(">I",art,offset)[0]
            kind=art[offset+4:offset+8]
            data=art[offset+8:offset+8+size]
            self.assertEqual(zlib.crc32(kind+data)&0xffffffff,
                             struct.unpack_from(">I",art,offset+8+size)[0])
            if kind==b"IDAT": compressed.append(data)
            offset+=size+12
        self.assertEqual(offset,len(art))
        raw=zlib.decompress(b"".join(compressed))
        stride=256*4+1
        self.assertEqual(len(raw),256*stride)
        self.assertTrue(all(raw[y*stride]==0 for y in range(256)))
        def pixel(x,y):
            i=y*stride+1+x*4
            return raw[i:i+4]
        for name,x,y in (("studioAccordion",4,4),("studioSelected",132,4),
                         ("studioPrimary",4,132),("studioControl",132,132)):
            self.assertIn(name+' = { path=PLATE_ROOT .. "StudioButtons.png", w=120, h=120, cutX=32, cutY=32, atlasX='+str(x)+', atlasY='+str(y)+', atlasW=256, atlasH=256 }',s)
            self.assertEqual(pixel(x,y)[3],0)
            self.assertEqual(pixel(x+60,y+60)[3],255)
            self.assertEqual(pixel(x-1,y+60)[3],0)
            self.assertEqual(pixel(x+120,y+60)[3],0)
            self.assertEqual(pixel(x+60,y-1)[3],0)
            self.assertEqual(pixel(x+60,y+120)[3],0)
            for row in range(y,y+120):
                for join in (x+32,x+88):
                    self.assertEqual(pixel(join-1,row),pixel(join,row))
        self.assertNotEqual(pixel(64,64),pixel(192,64))
        self.assertNotEqual(pixel(64,64),pixel(64,192))
