from pathlib import Path
import re
import struct
import hashlib
import unittest

ROOT=Path(__file__).resolve().parents[2]
ADDON=ROOT/"addon"/"DuelsReimagined"
SOURCE_ART=ROOT/"tools/community/artwork"

class AchievementArtTests(unittest.TestCase):
    def test_custom_icon_catalogue_and_hidden_slot(self):
        core=(ADDON/"Core/Achievements.lua").read_text()
        ui=(ADDON/"UI/AchievementUI.lua").read_text()
        ids=set(re.findall(r'^\s*\{"([a-z]+)","(?:Dueling|Mastery|Competitive|Rivalries|Legacy)"',core,re.M))
        mapping=ui.split("local iconSlots={",1)[1].split("}",1)[0]
        slots=dict((name,int(slot)) for name,slot in re.findall(r"(\w+)=(\d+)",mapping))
        extra_mapping=ui.split("local expansionSlots={",1)[1].split("}",1)[0]
        extra_slots=dict((name,int(slot)) for name,slot in re.findall(r"(\w+)=(\d+)",extra_mapping))
        self.assertEqual(len(extra_slots),16)
        self.assertEqual(set(extra_slots.values()),set(range(10,26)))
        self.assertEqual(len(ids),39)
        self.assertEqual(set(slots),ids-set(extra_slots))
        self.assertEqual(set(slots.values()),set(range(30)))
        tournament_ids=set(re.findall(r'^\s*\{"([a-z]+)","Tournaments"',core,re.M))
        tour_mapping=ui.split("local tourSlots={",1)[1].split("}",1)[0]
        tour_slots=dict((name,int(slot)) for name,slot in re.findall(r"(\w+)=(\d+)",tour_mapping))
        self.assertEqual(len(tournament_ids),16)
        self.assertEqual(set(tour_slots),tournament_ids-set(extra_slots))
        self.assertEqual(set(slots)|set(tour_slots)|set(extra_slots),ids|tournament_ids)
        expansion=(SOURCE_ART/"AchievementExpansionArt.png").read_bytes()
        self.assertEqual(struct.unpack(">II",expansion[16:24]),(1024,512))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(expansion)).encode()+b"\0"+expansion).hexdigest(),"ea5b7482285551ff74d87c3f915dc3b22cc64aca")
        self.assertIn("rim:SetTexture(COMMON_FRAME)",ui)
        self.assertIn("rim:SetAllPoints(t)",ui)
        self.assertIn("t:SetTexture(FRAMED_ART)",ui)
        self.assertIn("TintFrame(f.icon",ui)
        self.assertNotIn("PaintIcon(t,0)",ui)
        self.assertIn("HideFrame(t)",ui)
        self.assertIn("CollectionIcon(categoryEmblem)",ui)
        for filename, dimensions, digest in [
            ("AchievementCommonFrame.png",(256,256),"d11f31b8ea66ca836f009211284249a28612aeb8"),
            ("AchievementFramedArt.png",(1024,512),"8159fb59572c68f5b71450e7763024a9afaf21ad"),
        ]:
            image=(ADDON/"Media/Skin"/filename).read_bytes()
            self.assertEqual(image[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack(">II",image[16:24]),dimensions)
            self.assertEqual(hashlib.sha1(b"blob "+str(len(image)).encode()+b"\0"+image).hexdigest(),digest)
        self.assertEqual(set(tour_slots.values()),set(range(9)))
        data=(SOURCE_ART/"TournamentAchievementArt.png").read_bytes()
        self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack(">II",data[16:24]),(512,512))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),"c435e48a1757c92eddb1256af7853992c1a16e68")
        self.assertIn("HIDDEN_SLOT=35",ui)
        self.assertIn("U.PaintAchievementIcon(f.icon,r.id,r.hidden)",ui)
        self.assertIn("PaintIcon(t,hidden and HIDDEN_SLOT or iconSlots[id] or HIDDEN_SLOT,parent)",ui)
        # Only the six challenge rewards/category may use the native fallback.
        # Ordinary, tournament and hidden achievements retain custom art.
        challenge_ids=set(re.findall(r'^\s*\{"(challenge-[^"]+)","Challenges"',core,re.M))
        mapping=ui.split("local challengeIcons={",1)[1].split("}",1)[0]
        self.assertEqual(set(re.findall(r'\["(challenge-[^"]+)"\]',mapping)),challenge_ids)
        self.assertEqual(len(challenge_ids),6)
        self.assertEqual(ui.count("Interface\\\\Icons"),1)
        self.assertIn("if not hidden and challengeIcons[id] then",ui)
        self.assertIn("if art and art.IsReward(id) then HideFrame(t);ClearBadgeMask(t);art.PaintReward(t,id)",ui)
        self.assertIn('if ns.ChallengesUI then HideFrame(t);ClearBadgeMask(t);ns.ChallengesUI.PaintCategory(t)',ui)
        self.assertNotIn("wreathL",ui)
        self.assertNotIn("pointsLaurel",ui)
        self.assertIn('f.medallion=Crop(f,"ARTWORK",1,768,274,128,92)',ui)
        self.assertIn('pointsPlaque=Crop(pointsPanel,"ARTWORK",1,0,784,384,126)',ui)
        self.assertIn("f.points:SetText(tostring(r.points))",ui)
        self.assertIn("points:SetText(tostring(data.points))",ui)
    def test_badge_silhouette_mask(self):
        ui=(ADDON/"UI/AchievementUI.lua").read_text()
        data=(ADDON/"Media/Skin/AchievementBadgeMask.tga").read_bytes()
        self.assertEqual(struct.unpack_from("<HH",data,12),(128,128))
        self.assertEqual(data[2],2)
        self.assertEqual(data[16:18],bytes((32,0x28)))
        self.assertEqual(len(data),18+128*128*4)
        alpha=data[21::4]
        self.assertEqual([alpha[i] for i in (0,127,127*128,128*128-1)],[0,0,0,0])
        self.assertEqual(alpha[64*128+64],255)
        self.assertTrue(any(0<a<255 for a in alpha))
        self.assertIn("MaskBadge(t,parent)",ui)
        self.assertIn("pcall(t.AddMaskTexture,t,entry.mask)",ui)
        self.assertIn("pcall(rim.AddMaskTexture,rim,entry.mask)",ui)
        self.assertIn("pcall(t.RemoveMaskTexture,t,entry.mask)",ui)
        self.assertIn("HideFrame(t);MaskBadge(t,parent)",ui)

    def test_shared_motion_contract(self):
        ui=(ADDON/"UI/AchievementUI.lua").read_text()
        self.assertIn("local M=ns.Motion",ui)
        self.assertIn("W.PressFeedback(b,hover,{corner=11,hoverAlpha=.25,clickAlpha=.52})",ui)
        self.assertIn("if b.chosen==on then return end",ui)
        self.assertIn("M.Fade(selected,on and .13 or 0,.18)",ui)
        self.assertIn("M.Stop(b._duelsPressFlash,0)",ui)
        self.assertNotIn('SetScript("OnUpdate"',ui)
        self.assertNotIn("CreateAnimationGroup",ui)

    def test_exact_packaged_atlas(self):
        data=(ADDON/"Media/Skin/DuelAchievementArt.png").read_bytes()
        self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack(">II",data[16:24]),(1024,1024))
        self.assertEqual(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest(),"b61e3b9afc29c8114fabffb1f6042f612a3cfc93")

if __name__=="__main__": unittest.main()
