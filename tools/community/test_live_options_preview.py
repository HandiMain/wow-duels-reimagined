"""Static integration contracts for the isolated Options preview."""
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path):return (ROOT/path).read_text(encoding="utf-8")

class LiveOptionsPreviewTests(unittest.TestCase):
    def test_one_preview_panel_and_eight_types(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertEqual(o.count("ns.OptionsPreview.Create("),1)
        self.assertIn('activePage=="studio"',o)
        self.assertIn('activePage=="options"',o)
        self.assertIn('previewPanel:SetPoint("TOPLEFT",Window.content,"TOPLEFT",18,-12)',o)
        self.assertNotIn("narrowStudio",o)
        n,w=read("UI/Navigation.lua"),read("UI/Window.lua")
        self.assertIn('key = "studio", label = "Studio"',n)
        self.assertIn('local isStudio = page.studio == true',w)
        self.assertIn('Motion.Loop(key,4,Paint,"Studio Accent",Stop)',n)
        self.assertIn('button:HookScript("OnHide",Stop)',n)
        self.assertIn('ns.Settings.Get("reduceMotion")',n)
        self.assertIn('Window.frame:HookScript("OnHide",Stop)',n)
        self.assertIn('Window.rail:HookScript("OnHide",Stop)',n)
        self.assertIn('ns.Navigation.SelectKey("studio","studio")',o)
        self.assertIn("previewPanel.Refresh()",o)
        choices=p.split("local choices=",1)[1].split("\n",1)[0]
        self.assertEqual(__import__("re").findall(r'key="(\w+)"',choices),
                         ["countdown","showdown","result","ranked","notification","boundary","flow","wheel"])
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
        self.assertIn('if not Audio.CanPlay("preview") then return false end',a)
        self.assertIn('ns.CountdownAudio.Stop("preview")',o)
        for name in ("soundPack","fightPack","victoryAudio.pack","defeatAudio.pack"):
            self.assertIn("AudioAction("+name,o)

    def test_studio_settings_and_synced_playback(self):
        o,p,a=read("UI/Options.lua"),read("UI/OptionsPreview.lua"),read("Core/CountdownAudio.lua")
        self.assertIn('local syncSounds=true',p)
        self.assertIn('lastCue~=stage',p)
        self.assertIn('PreviewCue("countdown",3-stage,context)',p)
        self.assertIn('PreviewCue("fight",nil,context)',p)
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
        self.assertEqual(groups.count("{card="),3)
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
        self.assertIn("local notificationSounds={E(notifySoundRow)}",o)
        self.assertIn("notificationSounds[#notificationSounds+1]=E(row)",o)
        self.assertIn("notification={visual={E(notifyRow),E(notifyBoundaryRow),E(hudNotificationsCard.reading)},sound=notificationSounds}",o)
        self.assertIn("local resultVisuals={E(resultVisual),E(resultVignette),E(countdownCard.reading)}",o)
        for label in ("records","achievements","invite","totals"):
            self.assertIn("E(hudCard."+label+")",groups)
        for card in ("hudNotificationsCard","countdownCard"):
            self.assertNotIn("E("+card+".reading)",groups)
            self.assertEqual(o.count("E("+card+".reading)"),1)
        self.assertIn('AddToggle(hudNotificationsCard,"widget","notificationOutOfBounds"',o)
        self.assertEqual(o.count("E(notifyBoundaryRow)"),1)
        self.assertEqual(o.count("E(notifySoundRow)"),1)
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
        self.assertIn('local two=#selected.blocks>1 and bodyWidth>=math.ceil(660*math.max(1,scale))',o)
        self.assertIn('local laneWidth=two and (bodyWidth-12)/2 or bodyWidth',o)
        self.assertIn('local vh=kind=="wheel" and math.max(80,math.min(300,w-24,math.floor(h*.46),h-y-115))',p)
        self.assertIn('or math.max(80,math.min(310,math.floor((w-24)/2.8)',p)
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
        self.assertIn('Style.CommandAction(f,"Play preview",{primary=true,slot=7})',p)
        self.assertIn('sync:SetActionChecked(syncSounds)',p)
        self.assertIn('function row:UseStudioChrome()',w)
        self.assertIn('self.studioChrome=glassField',w)
        self.assertIn('r:UseStudioChrome()',p)
        self.assertIn('widget:UseStudioChrome()',o)
        self.assertIn('visual:SetHeight(maxHeight);sound:SetHeight(maxHeight)',o)
        self.assertIn('local categoryIcons={Interface=0',o)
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
        self.assertIn('g.button:SetSelected(on)',o)
        self.assertIn('math.ceil(30*scale)',o)
        self.assertIn('Style.ResizeText(widget.name,14)',o)
        self.assertIn('local bh=math.ceil(57*math.max(1,scale))',o)
        self.assertIn('picker.control:SetWidth(pickerControl)',p)
        self.assertIn('header:SetHeight(58)',p)
        self.assertIn('play:SetSize(bw,32)',p)
        self.assertIn('resultSounds[4].gapBefore=5',o)

    def test_studio_chrome_keeps_existing_controls_and_renderers(self):
        o,p,s=(read(f"UI/{name}.lua") for name in ("Options","OptionsPreview","Style"))
        self.assertIn('g.body:SetShown(on)',o)
        self.assertIn('g.button:SetSelected(on)',o)
        self.assertIn('card.optionsFace:SetTexCoord(.56,.69,.03125,.10)',o)
        self.assertIn('Style.Fill(f,{.022,.023,.024,1})',p)
        self.assertIn('if opts.center==false then m:Hide() end',s)
        self.assertIn('Style.Plate(checkBox,"studioControl",{corner=4,layer="BACKGROUND"})',s)

    def test_sync_sounds_has_visible_button_and_clear_check_state(self):
        p=read("UI/OptionsPreview.lua")
        sync=p.split('local sync=Style.CommandAction(f,"Sync sounds"',1)[1].split('play:SetScript("OnClick"',1)[0]
        self.assertIn('{checked=syncSounds}',sync)
        self.assertNotIn('sync.plate:SetAlpha(0)',sync)
        s=read("UI/Style.lua")
        self.assertIn('checkBox:SetSize(20,20)',s)
        self.assertIn('function b:SetActionChecked(value)',s)
        self.assertIn('sync:SetActionChecked(syncSounds)',sync)
        self.assertIn('Stop();syncSounds=not syncSounds',sync)
        self.assertIn('local syncSounds=true',p)

    def test_studio_feedback_tints_only_the_existing_plate(self):
        s,w,p,o=(read(f"UI/{name}.lua") for name in ("Style","Widgets","OptionsPreview","Options"))
        self.assertIn('hover,press=Style.PlateFeedback(button.plate)',s)
        self.assertIn('studioFeedback=true,plateCorner=caption=="" and 7 or 8',s)
        self.assertIn('function Widgets.GlassChoiceField(control,opts)',w)
        self.assertIn('feedback.flashFactory=function()return press end',w)
        self.assertIn('function row:UseStudioChrome()',w)
        self.assertIn('return glassField',w)
        self.assertNotIn('local normalHover = Style.Fill(control, C.goldDim)',w)
        self.assertNotIn('winButton.selection',p)
        self.assertNotIn('loseButton.selection',p)
        self.assertIn('button:SetSize(28,28)',o)
        self.assertIn('plateCorner=10,studioFeedback=true',s)
        self.assertIn('colorButton=Style.CommandAction(f,"Effect colors",{})',p)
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

    def test_workbench_reuses_options_and_preserves_preview_owners(self):
        p,o,s=(read(f"UI/{name}.lua") for name in ("OptionsPreview","Options","Style"))
        self.assertIn("function P.WorkbenchLayout(w,h,scale)",p)
        self.assertIn("local rail=Style.CategoryRail(f)",p)
        self.assertIn("Style.CategoryButton(rail,Tr(choice.label),railGlyphs[key]",p)
        self.assertIn("glyph=Style.StudioGlyph",p)
        self.assertIn("button:SetSelected(kind==choice.key)",p)
        self.assertIn("function()f.Select(key)end",p)
        self.assertIn("rail:Show();picker:Hide();previewLabel:Show()",p)
        self.assertIn('rail:Hide();previewLabel:Hide();picker:Show();editor:SetShown(kind~="flow")',p)
        self.assertIn("editorBody:SetWidth(g.inspector)",p)
        self.assertIn('editor:SetShown(kind~="flow" and not colorsOpen)',p)
        self.assertIn('colorEditor:SetPoint("TOPLEFT",f,"TOPLEFT",g.inspectorX-colorExtra,-g.top)',p)
        self.assertIn("math.min(108,460-g.inspector,sw-330)",p)
        self.assertIn("Style.CommandCardSkin(card,card.optionsBand)",o)
        self.assertIn("function Style.CategoryButton(parent,caption,slot,opts)",s)
        self.assertIn("opts.glyph and opts.glyph(b,slot,size)",s)
        self.assertTrue((ROOT/"Media/Artwork/Landing/LandingArena.png").is_file())
        self.assertEqual(p.count("local function ActiveScene("),1)
        self.assertEqual(p.count("local function Paint(p)"),1)
        self.assertEqual(p.count("function f.Select(k,s)"),1)
        self.assertEqual(p.count("function P.NewFlow(adapter)"),1)

    def test_stage_art_fills_without_stretching(self):
        p=read("UI/OptionsPreview.lua")
        self.assertIn('local studioArena=MEDIA.."StudioArena.png"',p)
        self.assertIn("stageArt:SetVertexColor(.38,.38,.38,1)",p)
        self.assertIn('viewport:HookScript("OnSizeChanged",FitStageArt)',p)
        self.assertIn('stageArt:SetPoint("BOTTOMRIGHT",viewport,"BOTTOMRIGHT",-2,2)',p)
        self.assertIn("stageArt:SetTexCoord(u0,u1,v0,v1)",p)
        self.assertIn("studioUnavailable=true",p)
        import struct,zlib,shutil,subprocess
        data=(ROOT/"Media/Skin/StudioArena.png").read_bytes()
        self.assertEqual(struct.unpack_from(">II",data,16),(1024,1024))
        offset=8
        while offset<len(data):
            size=struct.unpack_from(">I",data,offset)[0]
            self.assertEqual(zlib.crc32(data[offset+4:offset+8+size])&0xffffffff,
                             struct.unpack_from(">I",data,offset+8+size)[0])
            offset+=size+12
        self.assertEqual(offset,len(data))
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code="local P={}\nfunction P.StageArtCrop"+p.split("function P.StageArtCrop",1)[1].split("function P.WorkbenchLayout",1)[0]
        code+="""
for _,w in ipairs({1,80,285,550,800,1266,1600}) do
    for _,h in ipairs({1,80,180,428,725,1000}) do
        for _,forceWide in ipairs({false,true}) do
            local u0,u1,v0,v1,wide=P.StageArtCrop(w,h,forceWide)
            local source=wide and 1266/725 or 4/3
            local limit=wide and 1 or .75
            local aspect=math.max(1,w-4)/math.max(1,h-4)
            assert(u0>=0 and u1<=1 and u1>u0)
            assert(v0>=0 and v1<=limit and v1>v0)
            assert(math.abs(source*(u1-u0)/((v1-v0)/limit)-aspect)<.00001)
            assert(math.abs(u1-u0-1)<.00001 or math.abs(v1-v0-limit)<.00001)
        end
    end
end
local u0,u1,v0,v1,wide=P.StageArtCrop(550,428)
assert(not wide and u1-u0>.95 and v0==0 and v1==.75)
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)

    def test_inspector_spacing_and_wrapped_choice_values(self):
        o,w=read("UI/Options.lua"),read("UI/Widgets.lua")
        layout=o.split("local function LayoutEntries(",1)[1].split("-- One vertical category rail",1)[0]
        self.assertIn("if inspector and widget.LayoutInspector then",layout)
        self.assertIn("widget:LayoutInspector(rowWidth)",layout)
        self.assertIn("math.ceil(38*scale)",layout)
        self.assertIn("inspector and 9 or 3",layout)
        self.assertIn('button:SetPoint("LEFT",widget.control,"RIGHT",10,0)',layout)
        self.assertIn("LayoutEntries(block.entries,card,laneWidth,card.optionsBand:GetHeight()+8,y)",o)
        self.assertIn("LayoutEntries(entries,card,cardWidth,scale>1.2 and 54 or 46,y,true)",o)
        choice=w.split("function Widgets.ChoiceRow(",1)[1].split("function Widgets.SliderRow(",1)[0]
        self.assertIn("function row:LayoutInspector(width)",choice)
        self.assertIn("self:LayoutForWidth(width,true,true)",choice)
        self.assertIn("local controlWidth=math.max(1,width-37)",choice)
        self.assertIn("valueText:SetWordWrap(true)",choice)
        self.assertIn("valueText:GetStringHeight()",choice)
        self.assertIn("textH+12",choice)
        self.assertIn("control:SetHeight(fieldH)",choice)
        self.assertIn("self:SetHeight(labelH+12+fieldH+4)",choice)
        self.assertIn("function row:UseStudioChrome()",choice)
        self.assertIn("if option and onChoose then onChoose(option.key) end",choice)

    def test_scoped_settings_runtime(self):
        import shutil,subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        for script in ("check_effect_colors_runtime.lua","check_studio_flow_runtime.lua","check_studio_controls_runtime.lua"):
            with self.subTest(script=script):
                subprocess.run([lua,"tools/community/"+script],cwd=ROOT.parents[1],
                               check=True,text=True,capture_output=True)

    def test_scoped_studio_settings_and_sequence_ownership(self):
        o,p,s,d,a,c=(read(name) for name in ("UI/Options.lua","UI/OptionsPreview.lua","Core/Settings.lua","UI/DuelCountdown.lua","Core/CountdownAudio.lua","UI/EffectColorUI.lua"))
        self.assertIn("local countdownVisual={E(countdownRow),E(countdownChoice),E(countdownFont)}",o)
        self.assertNotIn("showdownCountdownRow",o)
        self.assertIn('BuildCountdownEditor("showdown")',o)
        self.assertIn('BuildCountdownEditor("ranked")',o)
        self.assertIn("showdown=scopedStudio.showdown",o)
        self.assertIn("ranked=scopedStudio.ranked",o)
        self.assertIn("studioGroups.flow={visual={},sound={}}",o)
        self.assertIn("Settings.GetCountdownStyles(context)",o)
        self.assertIn("function Settings.MigrateCountdownPreferences()",s)
        self.assertIn("db[key]=Settings.GetEffectColors()",s)
        self.assertIn("Settings.GetCountdown(activeContext,",d)
        self.assertIn("PlayFight(preview==true,activeContext,true)",d)
        self.assertIn("Settings.GetCountdown(context,",a)
        self.assertIn("S.SaveEffectColors(p,D.context)",c)
        self.assertNotIn("shared=W.ToggleRow",c)
        self.assertIn("colorEditor.Open(Context())",p)
        self.assertIn("studioGroups.wheel={visual={},sound={}}",o)
        self.assertIn("S.GetEffectColors(Context())",p)
        self.assertIn('if kind=="flow" then sw=sw+g.inspector+10 end',p)

    def test_workbench_geometry(self):
        p=read("UI/OptionsPreview.lua")
        import shutil,subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code="local P={}\nfunction P.WorkbenchLayout"+p.split("function P.WorkbenchLayout",1)[1].split("function P.Create",1)[0]
        code+="""
for _,w in ipairs({650,800,820,900,1000,1120,1280,1600}) do
    for _,h in ipairs({350,410,500,610,780}) do
        for _,scale in ipairs({.8,1,1.25,1.5}) do
            local g=P.WorkbenchLayout(w,h,scale)
            if g then
                assert(g.stageX==g.left+g.rail+10)
                assert(g.stageX+g.stage+10==g.inspectorX)
                assert(g.inspectorX+g.inspector+24==w)
                assert(g.stage>=285 and g.inspector>=284)
                assert(g.buttonH>=34 and g.buttonH<=48)
                assert(40+6*(g.buttonH+5)+g.buttonH<=h-g.top-g.bottom)
            else assert(w<820 or h<410 or w<1050) end
        end
    end
end
assert(P.WorkbenchLayout(1120,610,1))
assert(not P.WorkbenchLayout(750,610,1))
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
