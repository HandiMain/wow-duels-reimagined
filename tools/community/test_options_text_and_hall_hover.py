"""Options text-safe bitmap geometry and clear Hall/header feedback.

Static contracts; only the WoW client can verify on-screen pixel alignment.
"""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def lua(name): return (ROOT/"UI"/name).read_text(encoding="utf-8")
class TextSafeOptionsAndHoverTests(unittest.TestCase):
    def test_all_ten_headers_have_safe_text_height_and_row_separation(self):
        o=lua("Options.lua")
        self.assertEqual(sum(line.lstrip().startswith("Section(") for line in o.splitlines() if 'Section(appearance.warGamesCard,' not in line),10)
        self.assertIn('if appearance.warGamesCard then\n        Section(appearance.warGamesCard,"War Games",',o)
        self.assertIn('card.optionsBand:SetHeight(scale>1.2 and 44 or 35)',o)
        self.assertIn('Style.ConstrainText(block.heading,laneWidth-58,card.optionsBand:GetHeight()-4,10,false)',o)
        self.assertIn('widget:LayoutForWidth(rowWidth,true,true)',o)
        self.assertIn('entry.line:SetShown(visible)',o)
        self.assertIn('card.optionsBand:GetHeight()+8,y',o)
        self.assertIn('math.ceil(label:GetStringHeight() or 0)+12',o)

    def test_large_window_uses_short_gradients_not_stretched_masks(self):
        style=lua("Style.lua")
        window=lua("Window.lua")
        self.assertIn('if opts.smooth then',style)
        self.assertIn('strengths[2], strengths[3] = 0, 0',style)
        self.assertIn('EdgeFade(true, 112, true, 0.024)',style)
        self.assertIn('EdgeFade(false, 88, false, 0.045)',style)
        self.assertIn('Style.Skin(rail, C.rail, { corner=8, edge=C.shellEdge, smooth=true })',window)
        self.assertIn('Style.Skin(content, C.body, { corner=7, edge=C.border, smooth=true })',window)

    def test_smaller_header_x_preserves_behavior(self):
        h=lua("Header.lua")
        self.assertIn('name == "Close" and 24 or 29',h)
        self.assertIn('name == "Close" and 15 or 19',h)
        self.assertIn('close:SetScript("OnClick", function()\n    if ns.InterfaceAudio then ns.InterfaceAudio.Play("close") end\n    frame:Hide()\nend)',h)
        self.assertIn('ns.Widgets.PressFeedback(b, hover, {',h)
        self.assertIn('Tooltips.Bind(b, function()',h)
        self.assertIn('HeaderButton("FoldUp"',h)
        self.assertIn('HeaderButton("Eye"',h)

    def test_hall_has_distinct_hover_without_changing_its_click_art(self):
        n=lua("Navigation.lua")
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)',n)
        s=lua("Style.lua")
        self.assertIn('local selected=MenuPlate(surface,kind,-1,true)',s)
        self.assertIn('local hover=MenuPlate(surface,kind,0,true)',s)
        self.assertIn('t:SetBlendMode("ADD")',s)
        self.assertIn('surface:EnableMouse(false)',s)
        self.assertIn('ns.Motion.Fade(hover,selected:GetAlpha()>0 and .24 or .34',s)
        self.assertIn('ns.Motion.Fade(hover,0,ns.Motion.Duration("gentle"))',s)
        self.assertIn('flashFactory=function() return MenuPlate(surface,kind,1,true) end',s)
        self.assertIn('ns.Widgets.PressFeedback(button, hover, {',s)
        self.assertIn('button:SetScript("OnClick", function()\n        if ns.InterfaceAudio and PageAvailable(sections[index],sections[index].pages[1]) then\n            ns.InterfaceAudio.UserClick((currentSection~=index or currentPage~=1) and "page" or "click")\n        end\n        Select(index,1)\n    end)',n)
        self.assertNotIn('SetScript("OnUpdate"',n)
if __name__=="__main__":unittest.main()
