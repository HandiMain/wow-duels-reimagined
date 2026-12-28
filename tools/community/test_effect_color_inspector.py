"""Color inspector regressions: shared chrome, real HSV controls, no new data owner."""
from pathlib import Path
import shutil
import subprocess
import unittest

REPO=Path(__file__).resolve().parents[2]
ROOT=REPO/"addon"/"DuelsReimagined"

class EffectColorInspectorTests(unittest.TestCase):
    def test_shared_sections_and_controls(self):
        src=(ROOT/"UI/EffectColorUI.lua").read_text(encoding="utf-8")
        self.assertIn("Style.CommandCardSkin(f,header)",src)
        self.assertIn("Style.CommandCardSkin(card,band)",src)
        for label in ("Color presets","Channel selection","Main color","Fine tuning","Saved swatches"):
            self.assertIn('Section("'+label+'"',src)
        self.assertIn("saturation=W.SliderRow",src)
        self.assertIn("brightness=W.SliderRow",src)
        self.assertIn("SetHSV(H,v/100,Val)",src)
        self.assertIn("SetHSV(H,Sat,v/100)",src)
        self.assertIn("SetHSV(v/360,Sat,Val)",src)
        self.assertIn("Refresh(true,true);Notify()",src)
        self.assertIn('square:HookScript("OnHide",StopPick)',src)
        self.assertIn('square:SetScript("OnUpdate",nil)',src)
        self.assertIn("hue.fill:Hide()",src)
        self.assertIn("S.SaveEffectColors(p,D.context)",src)
        self.assertIn('PickerButton(f,"Apply",{primary=true})',src)
        self.assertIn('PickerButton(f,"Cancel")',src)
        self.assertIn('PickerButton(f,"Reset")',src)
        self.assertIn('PickerButton(savedCard,"Pin color")',src)
        self.assertIn('PickerButton(savedCard,"Before / after")',src)
        self.assertIn("W.PressFeedback(b,hover",src)
        self.assertIn("b:SetPickerSelected",src)
        for legacy in ("Style.Action(", "Style.StudioAction(", "Style.CommandAction("):
            self.assertNotIn(legacy,src)
        art=ROOT/"Media"/"Artwork"/"EffectColorButtons.tga"
        data=art.read_bytes()
        self.assertEqual(len(data),18+128*128*4)
        self.assertEqual(data[2],2)
        self.assertEqual(data[12:18],bytes((128,0,128,0,32,40)))
        self.assertNotIn('"Contrast"',src)
        self.assertNotIn("Prestige Inspector",src)
        self.assertNotIn("S.Set(",src)
        for locale in (ROOT/"Locales").glob("*.lua"):
            catalog=locale.read_text(encoding="utf-8")
            for key in ("Channel selection","Main color","Fine tuning","Saved swatches",
                        "Saturation","Brightness","Adjust color saturation.","Adjust color brightness."):
                self.assertEqual(catalog.count('["'+key+'"]'),1,(locale.name,key))

    def test_hsv_roundtrip_and_detached_context(self):
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        code=r"""
local savedDB=_G.DuelsReimaginedDB
_G.DuelsReimaginedDB={}
_G.CreateFrame=function()
    return {RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function()end}
end
local ns={Style={color={}},Widgets={}}
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/EffectColorUI.lua"))("DuelsReimagined",ns)
local U,S=ns.EffectColorUI,ns.Settings
assert(U.ComposeColor(0,1,1)=="FF0000")
assert(U.ComposeColor(1/3,1,1)=="00FF00")
assert(U.ComposeColor(2/3,1,1)=="0000FF")
assert(U.ComposeColor(.5,0,.5)=="808080")
assert(U.ComposeColor(.8,1,0)=="000000")
for r=0,255,17 do
    for g=0,255,17 do
        for b=0,255,17 do
            local value=string.format("%02X%02X%02X",r,g,b)
            local h,s,v=U.ColorComponents(value)
            assert(U.ComposeColor(h,s,v)==value,value)
        end
    end
end
local normal=U.NewDraft("countdown")
normal.Preset(4);assert(normal.Apply())
local ranked=U.NewDraft("ranked")
ranked.Preset(2)
ranked.target="glow"
local old=ranked.Palette().letter
local h,s,v=U.ColorComponents(ranked.Palette().glow)
assert(ranked.SetColor(U.ComposeColor(h,.5,v)))
assert(ranked.Palette().letter==old)
assert(S.GetEffectColors("ranked").palettes.countdown.glow=="default")
assert(ranked.Apply())
assert(S.GetEffectColors("ranked").palettes.countdown.glow~="default")
assert(S.GetEffectColors().palettes.countdown.letter=="F2D5FF")
local before=S.GetEffectColors("ranked").palettes.countdown.glow
local discard=U.NewDraft("ranked")
discard.target="glow";assert(discard.SetColor("00FFFF"))
assert(S.GetEffectColors("ranked").palettes.countdown.glow==before)
_G.DuelsReimaginedDB=savedDB
"""
        subprocess.run([lua,"-"],input=code,cwd=REPO,check=True,text=True,capture_output=True)

if __name__=="__main__":
    unittest.main()
