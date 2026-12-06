-- Detached presentation policy; no live frames or player data.
local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PresentationTiming.lua"))("DuelsReimagined",ns)
local T=ns.PresentationTiming
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a).." ~= "..tostring(b))end
local d=T.Default()
local p=T.PreviewPlan("victory",d)
near(p.entry,.68);near(p.hold,4.62);near(p.exit,.55);near(p.total,5.85)
assert(p.original)
d.global=T.Preset("cinematic")
local slow=T.PreviewPlan("victory",d)
assert(slow.total>p.total)
d.effects.defeat=T.Preset("competitive")
assert(T.PreviewPlan("defeat",d).total<p.total)
local f=T.PreviewPlan("fight",d);near(f.total,.9)
near(T.FightProgress(0,f),0);near(T.FightProgress(1,f),1)
local last=0
for i=0,100 do local v=T.FightProgress(i/100,f);assert(v>=last-1e-8 and v<=1);last=v end
local r=T.PreviewPlan("ranked",d);near(r.total,.95);assert(r.exit==0)
d.global=T.Preset("competitive")
local n=T.PreviewPlan("achievement",d);assert(n.hold>=8.426094-.32)
local warning=T.PreviewPlan("protected",d);assert(warning.original)
local a=T.Envelope(p,0,false);near(a,0)
near(T.Envelope(p,p.entry+.1,false),1)
near(T.Envelope(p,p.total,false),0)
near(T.Envelope(p,0,true),1)
local clean=T.Validate(d);assert(clean and clean~=d and clean.global~=d.global)
d.global.preset="custom";d.global.entry=151;assert(not T.Validate(d))
d.global=T.Preset("original");d.effects.bad=T.Preset("original");assert(not T.Validate(d))
assert(T.NotificationScope("warning")=="protected" and T.NotificationScope("tournament")=="protected")
-- The original persisted preferences must remain intact while editing.
local savedDB=_G.DuelsReimaginedDB
local savedCreate=_G.CreateFrame
_G.DuelsReimaginedDB={unrelated="keep"}
_G.CreateFrame=function()return {RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function()end}end
ns.Style={color={}};ns.Widgets={}
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/PresentationTimingUI.lua"))("DuelsReimagined",ns)
local S=ns.Settings
local draft=ns.PresentationTimingUI.NewDraft()
assert(draft.SetMode("cinematic") and draft.Select("defeat") and draft.Mode()=="inherit")
assert(draft.SetMode("custom") and draft.Change("entry",55) and not draft.Change("entry",151))
assert(draft.Profile().entry==55 and not _G.DuelsReimaginedDB.presentationTiming)
assert(draft.Apply() and _G.DuelsReimaginedDB.unrelated=="keep")
assert(T.Profile("victory").preset=="cinematic" and T.Profile("defeat").entry==55)
local read=S.GetPresentationTiming();read.global.entry=50
assert(S.GetPresentationTiming().global.entry==135)
local another=ns.PresentationTimingUI.NewDraft();another.Select("defeat");another.Reset()
assert(another.Mode()=="inherit" and T.Profile("defeat",another.Preview()).preset=="cinematic")
assert(T.Profile("defeat").entry==55)
assert(another.Apply() and T.Profile("defeat").preset=="cinematic")
_G.DuelsReimaginedDB={presentationTiming={version=99}}
assert(T.Profile("victory").preset=="original")
_G.DuelsReimaginedDB=savedDB;_G.CreateFrame=savedCreate
print("B05 presentation policy: PASS (original timing, presets, overrides, validation, fixed deadlines, reading floor, phase envelope, reduced motion, detached drafts, storage)")
