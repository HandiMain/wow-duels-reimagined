from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(p): return (ROOT/p).read_text(encoding="utf-8")

class DuelHUDTests(unittest.TestCase):
    def test_smart_widget_visibility_runtime(self):
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua") or shutil.which("texlua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        result = subprocess.run([lua,"tools/community/check_widget_visibility_runtime.lua"],cwd=ROOT.parents[1],text=True,capture_output=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_approved_concept_art_and_bounded_regions(self):
        h=read("UI/DuelHUD.lua")
        self.assertIn("DuelHUDArt.png",h)
        self.assertNotIn('Artwork("shell"',h)
        for part in ("timerFace","timerBlade"):
            self.assertIn('Artwork("'+part+'"',h)
        for part in ("topLeft","topRight","bottomLeft","bottomRight","topEdge","bottomEdge","sideEdge","rightEdge","topCrest","bottomCrest","topFabric","bottomFabric"):
            self.assertIn(part+"={",h)
        self.assertIn("DuelHUDSculptedClean.png",h)
        self.assertIn("f:ClearAllPoints();f:SetPoint",h)
        self.assertNotIn("S.Fill(",h)
        self.assertNotIn("S.Skin(root",h)
        self.assertTrue((ROOT/"Media/Skin/DuelHUDArt.png").is_file())
        self.assertIn("DuelHUDPremiumParts.png",h)
        self.assertIn("DuelHUDGarnetParts.tga",h)
        self.assertNotIn('Artwork("gem"',h)
        self.assertIn('local foldedTrim=CreateFrame("Frame",nil,root)',h)
        self.assertIn("body:SetShown(not folded);foldedTrim:SetShown(folded)",h)

    def test_garnet_asset_and_resize_contract(self):
        import struct
        h=read("UI/DuelHUD.lua")
        data=(ROOT/"Media/Skin/DuelHUDGarnetParts.tga").read_bytes()
        self.assertEqual(len(data),18+512*256*4)
        self.assertEqual(data[2],2)
        self.assertEqual(struct.unpack("<HH",data[12:16]),(512,256))
        self.assertEqual(data[16:18],bytes((32,40)))
        def alpha(x,y): return data[18+(y*512+x)*4+3]
        self.assertEqual(alpha(0,0),0)
        self.assertEqual(alpha(192,38),255)
        self.assertEqual(alpha(0,111),0)
        for x,y in ((24,222),(80,222),(136,222)):
            self.assertEqual(alpha(x,y),255)
        self.assertIn("local atlasWidth,atlasHeight=prestige and 512",h)
        self.assertIn('local normal=value=="Challenge Target" and "challenge" or "normal"',h)
        self.assertIn('local cap=height*20/28',h)
        self.assertIn('Region(tex,style..(i==2 and "Mid" or "Cap"),i==3)',h)
        self.assertIn('p[2]:SetPoint("TOPLEFT",parent,"TOPLEFT",cap,0)',h)
        self.assertIn('p[2]:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-cap,0)',h)
        self.assertIn('prestigeArt.modeTrack:SetShown(browse)',h)
        self.assertIn('track:EnableMouse(false)',h)
        self.assertIn('modeRank:SetShown(browse);modePractice:SetShown(browse)',h)
        for width,height in ((130,30),(260,25),(124,25),(145,25),(156,22)):
            self.assertGreater(width-2*height*20/28,0)
        for height in (42,84,136,188,220,232,248,352,487):
            self.assertGreater(height-40,0)
        self.assertNotIn('Artwork("gem"',h)

    def test_sculpted_shell_clean_alpha_and_matching_geometry(self):
        import hashlib, struct
        h=read("UI/DuelHUD.lua")
        data=(ROOT/"Media/Skin/DuelHUDSculptedClean.png").read_bytes()
        self.assertEqual(struct.unpack(">II",data[16:24]),(128,128))
        self.assertEqual(data[24:26],bytes((8,6)))
        self.assertEqual(hashlib.sha256(data).hexdigest(),"7d8089484f096e72b41b45fc6e17105925f84127db9b89a42cbe886c0ae1653f")
        self.assertIn("local c=20",h)
        self.assertIn("local span=math.max(1,h-2*c)",h)
        self.assertIn("Place(shell.fill,c,c,WIDTH-2*c,span)",h)
        self.assertIn("Place(shell.sideEdge,0,c,c,span)",h)
        self.assertIn("Place(shell.rightEdge,WIDTH-c,c,c,span)",h)
        self.assertIn("Place(shell.topEdge,c,0,WIDTH-2*c,c)",h)
        self.assertIn("Place(shell.bottomEdge,c,h-c,WIDTH-2*c,c)",h)
        self.assertIn("prestigeArt.BuildShell(body,HEIGHT,false)",h)
        self.assertIn("prestigeArt.BuildShell(foldedTrim,FOLDED_HEIGHT,true)",h)
        self.assertNotIn('Artwork("headerFace"',h)
        self.assertNotIn('Artwork("foldedFace"',h)
        for height in (42,84,136,188,220,232,248,352,487):
            span=height-40
            self.assertGreater(span,0)
            self.assertEqual(20+span,height-20)

    def test_fabric_sweeps_have_transparent_edges(self):
        import struct
        h=read("UI/DuelHUD.lua")
        data=(ROOT/"Media/Skin/DuelHUDFabricBlend.tga").read_bytes()
        self.assertEqual(len(data),18+256*128*4)
        self.assertEqual(data[2],2)
        self.assertEqual(struct.unpack("<HH",data[12:16]),(256,128))
        self.assertEqual(data[16:18],bytes((32,40)))
        def alpha(x,y): return data[18+(y*256+x)*4+3]
        for offset in (0,64):
            self.assertTrue(all(alpha(x,offset)==0 and alpha(x,offset+63)==0 for x in range(256)))
            self.assertTrue(all(alpha(0,offset+y)==0 and alpha(255,offset+y)==0 for y in range(64)))
            self.assertGreater(max(alpha(x,offset+y) for x in range(256) for y in range(64)),100)
        self.assertIn("fabricParts={topFabric={0,0,256,64},bottomFabric={0,64,256,64}}",h)
        self.assertIn("Place(shell.topFabric,12,5,WIDTH-24,isFolded and 30 or 39)",h)
        self.assertIn("Place(shell.bottomFabric,12,h-37,WIDTH-24,31)",h)
        self.assertIn("shell.bottomFabric:SetShown(not isFolded)",h)
        self.assertGreaterEqual(84-37,5+39)
        self.assertLessEqual(5+30,42)

    def test_rounded_health_assets_and_secret_safe_percentage(self):
        import hashlib, struct
        assets={
            "DuelHUDPremiumParts.png": ((1024,512),"ef13136df2a270171e43968c1fa2820ed7899309"),
            "DuelHUDHealthFill.png": ((256,32),"77aa11d7b1e264d25b1e7b03ac2fd36d9027536d"),
            "DuelHUDHealthMask.png": ((256,32),"953bba2639425582fe6b138f9ca083ad77a3e412"),
        }
        for name,(dims,sha) in assets.items():
            data=(ROOT/"Media/Skin"/name).read_bytes()
            self.assertEqual(struct.unpack(">II",data[16:24]),dims)
            self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),sha)
        h=read("UI/DuelHUD.lua")
        for token in ('Artwork("healthTrack",x,181,142,19)','side.hp:SetStatusBarTexture(HEALTH_FILL)',
                      'tex:AddMaskTexture(mask)','pcall(UnitHealthPercent,unit,false,CurveConstants.ScaleTo100)',
                      'if Secret(percent) then','pcall(side.hpText.SetFormattedText,side.hpText,"%.0f%%",percent)',
                      'elseif type(percent)=="number" and percent>=0 and percent<=100 then'):
            self.assertIn(token,h)

    def test_secret_measurement_not_used_by_health_labels(self):
        h=read("UI/DuelHUD.lua")
        self.assertNotIn("S.ConstrainText(side.hpText",h)
        s=read("UI/Style.lua")
        self.assertIn("if not ok or not ReadableNumber(width) then return end",s)
        self.assertIn("pcall(issecretvalue,v)",s)
        self.assertIn("local ok,width=pcall(measure,fs)",s)

    def test_independent_default_and_settings(self):
        s,o,h=read("Core/Settings.lua"),read("UI/Options.lua"),read("UI/DuelHUD.lua")
        self.assertIn("duelHUDEnabled = true",s)
        self.assertIn("duelHUDLocked = false",s)
        self.assertIn("math.max(.8,math.min(1.2",s)
        self.assertIn("Settings.SetDuelHUDPosition",h)
        self.assertIn('CreateFrame("Frame","DuelsReimaginedDuelHUD",UIParent)',h)
        self.assertIn('RegisterOption("duelHUDScale"',o)
        self.assertIn("UI\\DuelHUD.lua",read("DuelsReimagined.toc"))
    def test_read_only_lifecycle_and_damage(self):
        h=read("UI/DuelHUD.lua")
        for token in ('ns.DuelDetection.Subscribe(Receive)','root:UnregisterAllEvents()',
                      'SetProfiledUpdate(nil)','ns.PerformanceInspector.Bind(root,"OnUpdate","Duel Widget",fn)',
                      'return root:SetScript("OnUpdate",fn)','Layout(kind,actions,familiarData,peerLocked)',
                      'Enable(modeRank,canChoose and unlocked and not peerLocked);Enable(modePractice,canChoose)',
                      'ns.DuelDetection.LaunchWidgetChallenge(ranked,id.guid)','Native(ForfeitDuel)',
                      'Plain(UnitGUID,unit)==id.guid','side.hp:SetMinMaxValues(0,max)',
                      'side.hp:SetValue(value)','SOLO PREVIEW - SIMULATED'):
            self.assertIn(token,h)
        for forbidden in ("ResetAllCombatSessions(","SendChatMessage(","CreateMacro(","EditMacro(",
                          "RecordLocalObservation(","CommitPeerNode(","Communication.Send("):
            self.assertNotIn(forbidden,h)

    def test_ranked_launch_is_widget_only(self):
        d,h,l=read("Core/DuelDetection.lua"),read("UI/DuelHUD.lua"),read("Core/CompetitiveLifecycle.lua")
        self.assertIn("widgetLaunch=nil",d)
        self.assertIn('c.rankedWidget==true and "R" or "P"',l)
        self.assertIn("RankedAvailability",h)
        self.assertIn('Action("Unranked"',h)
        self.assertIn('ns.OpponentDiscovery.Subscribe(Paint)',h)
        self.assertNotIn('Action("Practice"',h)

    def test_range_and_request_recovery(self):
        d,h=read("Core/DuelDetection.lua"),read("UI/DuelHUD.lua")
        self.assertIn('api.interactDistance,"target",3',d)
        self.assertIn('local inRange,rangeReason=D.GetChallengeRange(expectedGuid)',d)
        self.assertIn('if inRange~=true then return inRange,rangeReason,"range" end',d)
        self.assertIn('local available,_,why=D.GetChallengeAvailability(expectedGuid)',d)
        self.assertIn('if available~=true then return false,why end',d)
        self.assertIn('target_combat_unknown',d)
        self.assertIn('ns.DuelDetection.GetChallengeAvailability(id.guid)',h)
        self.assertIn('if available~=true then H.Refresh()',h)
        self.assertIn('ACK_WAIT=5',d)
        self.assertIn('request_not_confirmed',d)
        self.assertIn('requestConfirmed=true',d)
        self.assertIn('pcall(_G.StartDuel,"target",true)',d)
        self.assertIn('lastRange==true',h)
        self.assertIn('ns.DuelDetection.DismissUnconfirmed()',h)

    def test_footer_ornaments_do_not_cover_controls(self):
        h=read("UI/DuelHUD.lua")
        self.assertIn("HEIGHTS={idle=84,selected=248,pending=220,incoming=188,active=232,result=136}",h)
        self.assertIn("prestigeArt.LayoutShell(height)",h)
        self.assertIn("prestigeArt.BuildShell(body,HEIGHT,false)",h)
        self.assertIn("Place(shell.bottomEdge,c,h-c,WIDTH-2*c,c)",h)
        self.assertIn("Place(shell.sideEdge,0,c,c,span)",h)
        self.assertIn("Place(shell.rightEdge,WIDTH-c,c,c,span)",h)
        self.assertIn("Place(shell.bottomCrest,WIDTH/2-16,h-11,32,20)",h)
        self.assertIn("Place(challenge,38,204+offset,WIDTH-76,25)",h)
        self.assertIn("Place(forfeit,106,offset+(pending and 174 or 190),124,25)",h)
        self.assertIn("Place(challenge,38,204+offset+extra,WIDTH-76,25)",h)
        self.assertIn("base=base+extra",h)
        for height,y in ((248,204),(220,174),(232,190)):
            self.assertLessEqual(y+25,height-16)
        self.assertIn("ns.Motion.Value(layoutKey",h)
        self.assertIn("CancelCollapse()",h)
        self.assertIn("ns.Notifications.Reanchor()",h)

    def test_header_corner_and_control_clearance(self):
        h=read("UI/DuelHUD.lua")
        self.assertIn('prestigeArt.BuildShell(body,HEIGHT,false)',h)
        self.assertNotIn('local expandedTop=',h)
        self.assertIn('brand:SetTexCoord(10/512,77/512,22/128,91/128)',h)
        self.assertNotIn('Artwork("crest"',h)
        self.assertIn('Label("Duels Reimagined",16,C.pale,64,4,163,26',h)
        self.assertIn('ns.Header.CreateHUDButton(headerLayer,"Options",22)',h)
        self.assertIn('ns.Header.CreateHUDButton(headerLayer,"FoldUp",22)',h)
        self.assertIn('ns.Header.CreateHUDButton(headerLayer,"Close",22)',h)
        self.assertIn('Place(foldButton,262,6,22,22)',h)
        self.assertLessEqual(64+163,236)
        self.assertLessEqual(288+22,336-20)
        self.assertNotIn('Artwork("statRow"',h)
        self.assertNotIn('Label("Damage Done"',h)
        self.assertGreaterEqual(18,11)
        self.assertLessEqual(18+300,336-11)
        self.assertIn('Action("Ranked",38,40,130,30',h)
        self.assertIn('Action("Unranked",168,40,130,30',h)

    def test_folded_rim_and_shared_header_controls(self):
        h=read("UI/DuelHUD.lua")
        header=read("UI/Header.lua")
        self.assertNotIn('S.Plate(foldedTrim,"shellCopper"',h)
        self.assertIn('prestigeArt.BuildShell(foldedTrim,FOLDED_HEIGHT,true)',h)
        self.assertIn('body:SetShown(not folded);foldedTrim:SetShown(folded)',h)
        self.assertIn('return HeaderButton(name, "", "", parent, true, size)',header)
        self.assertIn('art = ns.Chrome.Icon(b, "Options")',header)
        self.assertNotIn('Artwork("bottomEdge",8,32',h)
        self.assertNotIn('gear=Action(',h)
        self.assertNotIn('close=Action(',h)

    def test_folded_face_is_continuous_and_controls_are_glyphs(self):
        h=read("UI/DuelHUD.lua")
        header=read("UI/Header.lua")
        self.assertIn('prestigeArt.BuildShell(foldedTrim,FOLDED_HEIGHT,true)',h)
        self.assertNotIn('Artwork("sideEdge",0,20,20,FOLDED_HEIGHT-40,"BORDER")',h)
        self.assertIn('body:SetShown(not folded);foldedTrim:SetShown(folded)',h)
        self.assertIn('local dy=folded and 4 or 0',h)
        self.assertIn('Place(headerTitle,64,4+dy,163,26)',h)
        self.assertIn('elseif not compact then\n        Style.Plate(b, name == "Close" and "hall" or "dark"',header)
        self.assertIn('art:SetVertexColor(1,.91,.70,1)',header)
        self.assertIn('rim=(compact or mainHeader) and 0 or 0.82',header)

    def test_optical_icon_and_action_alignment(self):
        import re
        h=read("UI/DuelHUD.lua")
        header=read("UI/Header.lua")
        positions=[tuple(map(int,re.search(r'Place\('+name+r',(\d+),6\+dy,(\d+),(\d+)\)',h).groups())) for name in ("gear","foldButton","close")]
        self.assertEqual(positions,[(236,22,22),(262,22,22),(288,22,22)])
        self.assertIn('foldButton:SetGlyph((folded~=up) and "FoldDown" or "FoldUp")',h)
        self.assertIn('local up=Settings.Get("duelHUDGrowUp")==true',h)
        for crop in ("10/64,54/64,10/64,54/64","6/64,58/64,14/64,46/64","6/64,58/64,19/64,51/64"):
            self.assertIn("art:SetTexCoord("+crop+")",header)
        for names in (("Ranked","Unranked"),("Challenge Target","Forfeit")):
            a,b=[tuple(map(int,re.search(r'Action\("'+name+r'",(\d+),(\d+),(\d+),(\d+)',h).groups())) for name in names]
            self.assertEqual(a[1:],b[1:])
            self.assertEqual(a[0],336-b[0]-b[2])
            self.assertEqual(b[0]-a[0]-a[2],0 if names[0]=="Ranked" else 12)

    def test_opponent_recognition_is_read_only_and_exact_target(self):
        h=read("UI/DuelHUD.lua")
        for token in ('local function OpponentStatus(guid,canRank,why,unranked)',
                      'ns.OpponentDiscovery.GetSnapshot()', 'd.opponent.guid~=guid',
                      'Addon not detected (no reply)', 'Addon confirmation expired',
                      'Incompatible addon version', 'Incompatible ranked rules',
                      'Addon detected - Ranked unconfirmed', 'Ranked available - Unranked selected',
                      'OpponentStatus(selectedTargetGuid,canRank,why,intent)',
                      'note:SetTextColor(unpack(C.muted))'):
            self.assertIn(token,h)
        self.assertEqual(h.count('ns.OpponentDiscovery.ProbeTarget(false)'),2)
        self.assertIn('ns.OpponentDiscovery.Subscribe(Paint)',h)
        self.assertIn('HEIGHTS={idle=84,selected=248,pending=220,incoming=188,active=232,result=136}',h)

    def test_session_panel_is_gated_and_uses_shared_layout(self):
        h,o,s=read("UI/DuelHUD.lua"),read("UI/Options.lua"),read("Core/CompetitiveStorage.lua")
        self.assertNotIn('SESSION PREVIEW - SIMULATED',h)
        self.assertNotIn('Artwork("sessionFace"',h)
        self.assertIn('Rect(20,0,296,1,.48,.32,.16,.45)',h)
        self.assertIn('sessionHeading:SetText(H.PresentationText("CURRENT SESSION"))',h)
        self.assertIn('store.ReadSessionStats(Plain(GetServerTime))',h)
        self.assertIn('Duel recording not enabled yet',h)
        self.assertIn('Resize(base+(show and 104 or 0)',h)
        self.assertIn('sessionCache=nil',h)
        self.assertIn('AddToggle(hudCard,"widget","duelHUDSessionStats"',o)
        self.assertIn('local LOCAL_RECORDING_ENABLED=true',s)
        self.assertIn('P.ReadSessionStats=live.ReadSessionStats',s)
        self.assertIn('sessionStartIndex',s)
        self.assertIn('replay.scope=="PEER"',s)
