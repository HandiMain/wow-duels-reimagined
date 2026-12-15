"""Command Center geometry and ownership regression contracts (not WoW render tests)."""
from pathlib import Path
import hashlib, struct, unittest, zlib

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")

class CommandCenter(unittest.TestCase):
    def test_preparation_keeps_one_setting_and_legacy_links(self):
        o=read("UI/Options.lua")
        groups=o.split("local groups={",1)[1].split("if appearance.warGamesCard then",1)[0]
        self.assertEqual(groups.count("{card="),3)
        self.assertNotIn("{card=preparationCard",groups)
        self.assertEqual(groups.count("E(preparationCard.preparationRow)"),1)
        self.assertIn('Sub(hudCard,"Duel Preparation"),E(preparationCard.preparationRow)',groups)
        self.assertIn('cardsByName["Duel Preparation"]=cardsByName["Duel Widget"]',o)
        self.assertIn('cardsByName["Preparation"]=cardsByName["Duel Widget"]',o)
        self.assertIn('if key=="prepEnabled" then category="Duel Widget"',o)
        self.assertIn('AddToggle(preparationCard,"widget","prepEnabled"',o)
        self.assertIn('table.insert(groups,{card=card,name="War Games",entries=entries})',o)

    def test_shared_native_chrome_and_existing_search(self):
        o,s,n=read("UI/Options.lua"),read("UI/Style.lua"),read("UI/Navigation.lua")
        for factory in ("CategoryRail","CategoryButton","CategoryBanner","BackButton"):
            self.assertIn("function Style."+factory+"(",s)
        self.assertIn("g.button=Style.CategoryButton(rail,label,categoryIcons[g.name])",o)
        self.assertIn("hero:SetCategory(selected.name,categoryHelp[selected.name] or selected.card.optionsHelp",o)
        self.assertIn("widget.optionsReveal=reveal",o)
        self.assertIn("widget.optionsY=offset+y",o)
        self.assertIn('backButton = Style.BackButton(Window.content, L("Back"))',n)
        self.assertIn("ns.Navigation.Back()",n)
        self.assertIn("Widgets.CloseChoices()",o)

    def test_asset_is_exact_and_full_color(self):
        data=(ROOT/"Media/Skin/CommandCenterParts.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(1024,512,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "e2b30adfef84af3694624e6b316915d0a6c21ba0")

    def test_layout_contract_at_sizes(self):
        o=read("UI/Options.lua")
        self.assertIn("local contentWidth=math.max(1,cw-railWidth-16)",o)
        self.assertIn("local two=#selected.blocks>1 and bodyWidth>=math.ceil(660*math.max(1,scale))",o)
        self.assertIn('settingsScroll:SetPoint("TOPLEFT",hero,"BOTTOMLEFT",0,-12)',o)
        for width in (640,800,1020,1240,1600):
            for scale in (.8,1,1.4):
                cw=width-8
                rail=min(246,max(138,int(cw*.205)),cw*.34)
                content=cw-rail-16
                body=content-12
                two=body>=660*max(1,scale)
                lane=(body-12)/2 if two else body
                self.assertGreater(lane,200)
                self.assertLessEqual(rail+16+content,cw+.001)


    def test_artwork_layering_and_selected_visibility(self):
        s,o=read("UI/Style.lua"),read("UI/Options.lua")
        part=s.split("local FINISH=PLATE_ROOT",1)[1].split("function Style.BackButton",1)[0]
        self.assertIn('PolishPart(f,0,0,241,512,"ARTWORK",0)',part)
        self.assertIn('art:SetAllPoints(f)',part)
        for coords in ("0,0,254,136","254,0,386,136","640,0,320,136"):
            self.assertIn('Part(f,'+coords+',"ARTWORK",0,true)',part)
        self.assertIn("self.plate:SetShown(self.categorySelected)",part)
        self.assertNotIn("self.plate:SetAlpha",part)
        self.assertIn("middle:SetShown(interface)",part)
        self.assertIn("genericRim:SetShown(not interface)",part)
        self.assertIn("card.optionsPlate:SetShown(false)",part)
        self.assertIn("card.optionsFace:Hide()",part)
        self.assertIn("Style.CommandCardSkin(card,card.optionsBand)",o)
        self.assertIn("Configure the look and core interface settings.",o)
        data=(ROOT/"Media/Skin/CommandCenterFinish.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(1024,256,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "35e45debf56011c35e5ff934c17221cad4ba011b")


    def test_command_finish_uses_shared_skins_and_single_scroll_owner(self):
        s,o,w=read("UI/Style.lua"),read("UI/Options.lua"),read("UI/Widgets.lua")
        for marker in ('function Style.UtilityAction(', 'function Style.CommandScrollSkin(', 'function Style.CommandCardSkin('):
            self.assertIn(marker,s)
        skin=s.split("function Style.CommandCardSkin(",1)[1].split("function Style.UtilityAction(",1)[0]
        self.assertIn('card.optionsSeam:Hide()',skin)
        self.assertEqual(skin.count('PolishPart('),1)
        self.assertIn('PolishPart(card,244,80,462,40,"ARTWORK",0)',skin)
        self.assertIn('header:SetPoint("TOPLEFT",card,"TOPLEFT")',skin)
        self.assertIn('header:SetPoint("BOTTOMRIGHT",band,"BOTTOMRIGHT",1,0)',skin)
        self.assertIn('sideL:SetPoint("TOPLEFT",header,"BOTTOMLEFT")',skin)
        self.assertIn('sideR:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT")',skin)
        self.assertNotIn('Style.Plate(',skin)
        self.assertNotIn('HeaderFace(',skin)
        self.assertNotIn('card.commandRim',skin)
        self.assertIn('Style.UtilityAction(accessCard, "Reset icon positions")',o)
        self.assertIn('Style.UtilityAction(hudCard,"Reset widget position")',o)
        self.assertEqual(o.count('{command=true}'),2)
        self.assertIn('paintSkin=Style.CommandScrollSkin(bar,thumb)',w)
        self.assertIn('local command=edgeOptions and edgeOptions.command==true',w)
        self.assertIn('track:Hide();thumb:SetAlpha(0)',w)
        self.assertIn('bar:SetPoint("TOPLEFT",parent,"TOPRIGHT",0,-5)',w)
        self.assertIn('self:SetScript("OnUpdate", nil)',w)
        self.assertIn('bar:SetScript("OnHide",function(self)',w)
        data=(ROOT/"Media/Skin/CommandCenterPolish.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(1024,512,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),
                         "61e72fd519bc03ae2de6faae0ae5b3e192b51bfc")

    def test_category_plate_has_clean_corners_and_no_arrow(self):
        s=read("UI/Style.lua")
        button=s.split("function Style.CategoryButton(",1)[1].split("function Style.CategoryBanner(",1)[0]
        self.assertNotIn('local arrow',button)
        self.assertNotIn('arrow:SetShown',button)
        self.assertIn('self.plate:SetShown(self.categorySelected)',button)
        self.assertIn('seam:SetShown(not self.categorySelected)',button)
        self.assertIn('commandSelected = { path=PLATE_ROOT .. "CommandCenterEdges.png"',s)
        data=(ROOT/"Media/Skin/CommandCenterEdges.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(256,128,8,6))
        offset=8
        idat=[]
        while offset<len(data):
            size=struct.unpack_from(">I",data,offset)[0]
            if data[offset+4:offset+8]==b"IDAT":
                idat.append(data[offset+8:offset+8+size])
            offset+=size+12
        raw=zlib.decompress(b"".join(idat))
        stride=256*4+1
        self.assertEqual(len(raw),stride*128)
        self.assertTrue(all(raw[y*stride]==0 for y in range(128)))
        def alpha(x,y): return raw[y*stride+1+x*4+3]
        for x,y in ((0,0),(243,0),(0,74),(243,74),(0,80),(63,80)):
            self.assertEqual(alpha(x,y),0)
        self.assertEqual(alpha(122,37),255)
        self.assertEqual(alpha(32,100),255)

    def test_approved_switch_preserves_native_interactions(self):
        w=read("UI/Widgets.lua")
        data=(ROOT/"Media/Skin/SharedControls.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(512,256,8,6))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\x00"+data).hexdigest(),
                         "2290b21dd7f88fd58ad8ef16a885af04d65815aa")
        paint=w.split("local function PaintToggle(",1)[1].split("local methods",1)[0]
        self.assertIn("local on = p >= .5",paint)
        self.assertIn("row.track:SetTexCoord",paint)
        self.assertIn("row.thumb:SetTexCoord",paint)
        self.assertIn("row.track:SetTexCoord(x/512,(x+208)/512,8/256,100/256)",paint)
        self.assertIn("row.thumb:SetTexCoord(x/512,(x+84)/512,120/256,204/256)",paint)
        self.assertIn("TOGGLE_PAD + travel * p",paint)
        self.assertIn("Motion.Value(self.slideKey, self.progress or 0, dest,",w)
        constructor=w.split("function Widgets.ToggleRow(",1)[1].split("-- One interactive-state owner",1)[0]
        self.assertEqual(constructor.count("row:CreateTexture("),3)
        self.assertIn("self.onToggle(value)",constructor)
        self.assertIn("row.onReset()",constructor)
        self.assertIn("row:RefreshColors()",constructor)
        self.assertIn("row:SetModified(false)",constructor)
        self.assertIn("ToggleTrack.tga",constructor)
        self.assertIn("ToggleThumb.tga",constructor)

    def test_approved_slider_visual_skin(self):
        w=read("UI/Widgets.lua")
        slider=w.split("function Widgets.SliderRow(",1)[1].split("-- other UI addons-reference scroll behavior",1)[0]
        self.assertIn("track:SetHeight(3)",slider)
        self.assertIn("filled:SetHeight(3)",slider)
        self.assertIn("thumb:SetSize(12, 12)",slider)
        self.assertEqual(slider.count("slider:CreateTexture("),3)
        self.assertIn("slider:SetThumbTexture(thumb)",slider)
        self.assertIn("slider:SetMinMaxValues(minVal, maxVal)",slider)
        self.assertIn("slider:SetValueStep(step)",slider)
        self.assertIn("CommitLive(nextVal)",slider)
        self.assertIn("Widgets.AttachModified(row, slider, onReset)",slider)
        self.assertIn('slider:SetScript("OnMouseWheel"',slider)
        self.assertIn('slider:SetScript("OnMouseUp"',slider)
        data=(ROOT/"Media/Textures/SliderThumb.tga").read_bytes()
        self.assertEqual(data[2],2)
        self.assertEqual(struct.unpack_from("<HH",data,12),(128,128))
        self.assertEqual(data[16:18],bytes((32,40)))
        self.assertEqual(len(data),18+128*128*4)
        def alpha(x,y): return data[18+(y*128+x)*4+3]
        for x,y in ((0,0),(127,0),(0,127),(127,127)):
            self.assertEqual(alpha(x,y),0)
        self.assertEqual(alpha(64,64),255)

    def test_glass_choices_preserve_studio_initialization_contract(self):
        w,s,o,p=(read("UI/"+name+".lua") for name in ("Widgets","Style","Options","OptionsPreview"))
        field=w.split("function Widgets.GlassChoiceField(",1)[1].split("function Widgets.GlassChoiceItem(",1)[0]
        self.assertEqual(field.count("Style.Plate("),1)
        self.assertIn('Style.Plate(control,"glassDropdownPanel"',field)
        self.assertIn("Widgets.GlassChoiceField(control,opts.feedback)",w)
        row=w.split("function Widgets.ChoiceRow(",1)[1].split("function Widgets.SliderRow(",1)[0]
        self.assertIn("local glassField=Widgets.GlassChoiceField(control)",row)
        self.assertIn("function row:UseStudioChrome()",row)
        self.assertIn("self.studioChrome=glassField",row)
        self.assertIn("return glassField",row)
        self.assertIn("r:UseStudioChrome()",p)
        self.assertIn("widget:UseStudioChrome()",o)
        self.assertEqual(w.count("Style.GlassDropdownPanel(popup,{compact=true})"),2)
        self.assertIn("Style.GlassDropdownSelection(button)",w)
        self.assertIn("entry.glass:SetSelected(not opt.heading and opt.key==row.selected)",row)
        self.assertIn("control:SetChoiceOpen(true)",row)
        self.assertIn("control:SetChoiceOpen(false)",row)
        self.assertIn("if option and onChoose then onChoose(option.key) end",row)
        self.assertIn("expanded[option.key]=not expanded[option.key]",row)
        self.assertIn("if opts.compact then return plate end",s)
        self.assertIn("cornerX=opts.compact and 28 or 78,cornerY=opts.compact and 12 or 31",s)

    def test_compact_utility_uses_shared_action_and_safe_plate(self):
        s,o=read("UI/Style.lua"),read("UI/Options.lua")
        utility=s.split("function Style.UtilityAction(",1)[1].split("function Style.CommandScrollSkin(",1)[0]
        shared=s.split("function Style.CommandAction(",1)[1].split("function Style.UtilityAction(",1)[0]
        self.assertIn('Style.Action(parent,caption,"footer"',shared)
        self.assertIn('plate=opts.primary and "commandUtility" or "commandActionSecondary"',shared)
        self.assertIn('plateCorner=10,studioFeedback=true',shared)
        self.assertIn("Style.TintedImage(b,icon,C.gold",shared)
        self.assertIn("Style.CommandAction(parent,caption,{primary=true,compact=true,icon=icon,onClick=onClick})",utility)
        self.assertIn("function b:LayoutUtility(available,scale)",utility)
        self.assertIn("math.floor(174*scale+.5)",utility)
        self.assertIn("widget:LayoutUtility(usable,scale)",o)
        self.assertNotIn("resetAccess:SetSize(200, 34)",o)
        self.assertIn('commandUtility = { path=PLATE_ROOT .. "UtilityAction.tga"',s)
        data=(ROOT/"Media/Skin/UtilityAction.tga").read_bytes()
        self.assertEqual(data[2],2)
        self.assertEqual(struct.unpack_from("<HH",data,12),(256,128))
        self.assertEqual(data[16:18],bytes((32,40)))
        self.assertEqual(len(data),18+256*128*4)
        def pixel(x,y):
            i=18+(y*256+x)*4
            return data[i:i+4]
        for x,y in ((8,8),(247,8),(8,119),(247,119)):
            self.assertEqual(pixel(x,y)[3],0)
        self.assertEqual(pixel(128,64)[3],255)
        for y in range(8,120):
            for cut in (64,192):
                self.assertEqual(pixel(cut-1,y),pixel(cut,y))

    def test_secondary_command_action_keeps_primary_plate_geometry(self):
        s=read("UI/Style.lua")
        primary=(ROOT/"Media/Skin/UtilityAction.tga").read_bytes()
        neutral=(ROOT/"Media/Skin/UtilityActionNeutral.tga").read_bytes()
        self.assertEqual(primary[:18],neutral[:18])
        self.assertEqual(len(primary),len(neutral))
        self.assertEqual(primary[21::4],neutral[21::4])
        self.assertNotEqual(primary,neutral)
        self.assertIn('commandActionSecondary = { path=PLATE_ROOT .. "UtilityActionNeutral.tga", w=240, h=112, cutX=56, cutY=44',s)
        for y in range(8,120):
            for cut in (64,192):
                i=18+(y*256+cut)*4
                self.assertEqual(neutral[i-4:i],neutral[i:i+4])

    def test_category_banner_emblems_preserve_the_interface_template(self):
        s=read("UI/Style.lua")
        banner=s.split("function Style.CategoryBanner(",1)[1].split("function Style.CommandCardSkin(",1)[0]
        self.assertIn("local categoryBannerLeft={[3]=0,[9]=256}",s)
        self.assertIn('local categoryBannerArt=PLATE_ROOT.."CategoryBannerEmblems.png"',s)
        self.assertIn("local variant=categoryBannerLeft[slot]",banner)
        self.assertIn("finished=left:SetTexture(categoryBannerArt)~=false",banner)
        self.assertIn("left:SetTexture(FINISH)",banner)
        self.assertIn("left:SetTexCoord(.5/1024,253.5/1024,.5/256,135.5/256)",banner)
        self.assertIn("local middle=Part(f,254,0,386,136",banner)
        self.assertIn("local right=Part(f,640,0,320,136",banner)
        self.assertIn("if art and not finished then scene:SetTexture(art) end",banner)
        self.assertIn("ns.Localization.Bind(title,name)",banner)
        self.assertIn("ns.Localization.Bind(detail,help",banner)
        data=(ROOT/"Media/Skin/CategoryBannerEmblems.png").read_bytes()
        self.assertEqual(struct.unpack_from(">IIBB",data,16),(512,256,8,6))
        offset=8
        idat=[]
        while offset<len(data):
            size=struct.unpack_from(">I",data,offset)[0]
            self.assertEqual(zlib.crc32(data[offset+4:offset+8+size])&0xffffffff,
                             struct.unpack_from(">I",data,offset+8+size)[0])
            if data[offset+4:offset+8]==b"IDAT":
                idat.append(data[offset+8:offset+8+size])
            offset+=size+12
        self.assertEqual(offset,len(data))
        raw=zlib.decompress(b"".join(idat))
        stride=512*4+1
        self.assertEqual(len(raw),256*stride)
        self.assertTrue(all(raw[y*stride]==0 for y in range(256)))
        def pixel(x,y):
            i=y*stride+1+x*4
            return raw[i:i+4]
        for y in range(136):
            for x in (0,1,252,253):
                self.assertEqual(pixel(x,y),pixel(x+256,y))
        for x in range(254):
            self.assertEqual(pixel(x,0),pixel(x+256,0))
            self.assertEqual(pixel(x,135),pixel(x+256,135))
        self.assertNotEqual(raw[50*stride+1:50*stride+1+254*4],
                            raw[50*stride+1+256*4:50*stride+1+510*4])

    def test_dropdown_gutter_and_shared_scroll_skin(self):
        w=read("UI/Widgets.lua")
        self.assertIn("return count>visible and 21 or 6",w)
        shared=w.split("local function ChoicePopupScrollBar(",1)[1].split("local warChoiceMenu",1)[0]
        self.assertIn("Widgets.ScrollBar(popup,metrics,setOffset,{command=true})",shared)
        self.assertIn('bar:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-3,-6)',shared)
        self.assertIn('bar:SetPoint("BOTTOMRIGHT",popup,"BOTTOMRIGHT",-3,6)',shared)
        menu=w.split("function Widgets.OpenChoices(",1)[1].split("function Widgets.ChoiceRow(",1)[0]
        self.assertIn("ChoicePopupInset(n,visible)",menu)
        self.assertIn('row.button:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-inset,y)',menu)
        self.assertIn("scrollbar=ChoicePopupScrollBar(popup",menu)
        row=w.split("function Widgets.ChoiceRow(",1)[1].split("function Widgets.SliderRow(",1)[0]
        self.assertIn("ChoicePopupInset(#choices,pageSize)",row)
        self.assertIn('entry.button:SetPoint("TOPRIGHT",popup,"TOPRIGHT",-inset,-6-(i-1)*31)',row)
        self.assertIn("scrollBar = ChoicePopupScrollBar(popup,",row)
        self.assertIn("RebuildChoices();Render();return",row)
        self.assertIn("function row:UseStudioChrome()",row)
        self.assertIn("math.max(1,popup:GetWidth()-inset-43)",row)

    def test_banner_icons_keep_the_native_atlas(self):
        s,o=read("UI/Style.lua"),read("UI/Options.lua")
        self.assertIn("elseif railIcon==false and cardGlyphs[slot] then",s)
        self.assertIn("local icon=Style.CategoryGlyph(emblem,0,66)",s)
        self.assertIn("Style.CategoryGlyph(card.optionsBand,blockIcons[label] or categoryIcons[g.name],30,false)",o)
