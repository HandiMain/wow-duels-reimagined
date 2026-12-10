"""Command Center geometry and ownership regression contracts (not WoW render tests)."""
from pathlib import Path
import hashlib, struct, unittest

ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")

class CommandCenter(unittest.TestCase):
    def test_preparation_keeps_one_setting_and_legacy_links(self):
        o=read("UI/Options.lua")
        groups=o.split("local groups={",1)[1].split("if appearance.warGamesCard then",1)[0]
        self.assertEqual(groups.count("{card="),3)
        self.assertNotIn("{card=preparationCard",groups)
        self.assertEqual(groups.count("E(preparationRow)"),1)
        self.assertIn('Sub(hudCard,"Duel Preparation"),E(preparationRow)',groups)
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
        self.assertIn("hero:SetCategory(selected.name,selected.card.optionsHelp",o)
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
