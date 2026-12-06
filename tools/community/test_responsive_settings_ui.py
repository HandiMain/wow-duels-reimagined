"""Unified Options geometry and cross-system contracts; live screenshots remain required."""
from pathlib import Path
import re
import unittest
ROOT=Path(__file__).resolve().parents[2]/"addon"/"DuelsReimagined"
def read(path): return (ROOT/path).read_text(encoding="utf-8")
class ResponsiveSettingsTests(unittest.TestCase):
    def test_category_selector_and_independent_studio_scroll(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertEqual(len(re.findall(r"=Page\(",o)),1)
        self.assertIn('local editor=CreateFrame("ScrollFrame",nil,f)',p)
        self.assertIn('local settingsScroll=CreateFrame("ScrollFrame",nil,settingsCard)',o)
        self.assertIn("local selected=groups[1]",o)
        self.assertIn("Motion.Value(categoryMotion,.55,1,.14",o)
        self.assertIn('Settings.Get("reduceMotion")',o)
        self.assertIn("g.body:SetShown(on)",o)
        self.assertIn("if content.Relayout then content:Relayout(content:GetWidth()) end",o)
        self.assertNotIn("AccordionBudget",o)
    def test_responsive_geometry_and_scroll_clamp(self):
        o,p=read("UI/Options.lua"),read("UI/OptionsPreview.lua")
        self.assertIn("local usable=math.max(1,width-2*padding)",o)
        self.assertIn("if owner:GetVerticalScroll()>limit then owner:SetVerticalScroll(limit)end",o)
        self.assertIn("label:GetStringHeight()",o)
        self.assertIn("local two=width>=math.ceil(510*math.max(1,scale))",o)
        self.assertIn("ClampEditor()",p)
        import shutil, subprocess
        lua=shutil.which("lua5.1") or shutil.which("lua")
        if not lua:
            self.skipTest("Lua interpreter unavailable")
        # Exercise the actual page layout switch with detached frame stubs.
        code=o.split("local function LayoutPreview()",1)[1].split("local function OpenPreview",1)[0]
        code="""
local function Frame()
    local f={visible=false,hooks={}}
    function f:IsVisible()return self.visible end
    function f:HookScript(k,v)self.hooks[k]=v end
    return f
end
local Window={frame=Frame(),footer=Frame()}
local button=Frame()
local reduced=false
local ns={Settings={Get=function()return reduced end}}
local active={}
local Motion={Loop=function(key,_,fn)active[key]=fn;fn(key,0)end,Stop=function(key)active[key]=nil end}
local painted
local Style={FeedbackOverlay=function()
    return {SetColors=function(_,c)painted=c end,SetAlpha=function(_,a)assert(a>=0 and a<=1)end}
end}
"""+ "local function StudioAccent"+n.split("local function StudioAccent",1)[1].split("for index, section in ipairs(sections) do",1)[0]+"""
local refresh=StudioAccent(button,{})
assert(not next(active))
Window.frame.visible=true;button.visible=true;Window.frame.hooks.OnShow()
local key,fn=next(active);assert(key)
local gold=painted[3];fn(key,.5);assert(painted[3]>gold)
Window.footer.hooks.OnHide();assert(not next(active))
button.visible=false;refresh();assert(not next(active))
button.visible=true;Window.footer.hooks.OnShow();assert(next(active))
reduced=true;refresh();assert(not next(active))
reduced=false;refresh();assert(next(active))
Window.frame.visible=false;Window.frame.hooks.OnHide();assert(not next(active))
"""
        subprocess.run([lua,"-"],input=code,text=True,check=True,capture_output=True)
