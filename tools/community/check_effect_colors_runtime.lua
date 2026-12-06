-- Detached storage and editor model checks; no player data or live frame writes.
local savedDB=_G.DuelsReimaginedDB
local savedCreate=_G.CreateFrame
_G.DuelsReimaginedDB={unrelated="keep"}
_G.CreateFrame=function()
    return {RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function()end}
end
local ns={Style={color={}},Widgets={}}
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/EffectColorUI.lua"))("DuelsReimagined",ns)
local S=ns.Settings
local original=S.GetEffectColors()
local a,b,strength=S.ResolveEffectColors("countdown")
assert(not a and not b and strength==1 and original.shared)
assert(S.EffectHex("#b3121e")=="B3121E" and not S.EffectHex("GG0000") and not S.EffectHex("123"))
local D=ns.EffectColorUI.NewDraft()
D.Preset(4);assert(D.Palette().letter=="F2D5FF" and D.Palette().glow=="A25AFF")
local x,y=S.ResolveEffectColors("fight",D.Preview());assert(x[1]>y[1])
assert(not _G.DuelsReimaginedDB.effectColors,"draft must not write")
D.compare=true;local c=S.ResolveEffectColors("fight",D.Preview());assert(not c)
D.compare=false;D.SetShared(false);D.scope="fight";D.target="glow";assert(D.SetColor("55AAFF"))
D.Palette().intensity=45;D.Pin("55AAFF")
local _,g,st=S.ResolveEffectColors("fight",D.Preview());assert(g[3]==1 and st==.45)
local _,g2,st2=S.ResolveEffectColors("countdown",D.Preview());assert(g2[3]==1 and g2[1]~=g[1] and st2==1)
assert(D.Apply() and _G.DuelsReimaginedDB.unrelated=="keep")
local read=S.GetEffectColors();assert(read.favorites[1]=="55AAFF" and #read.recent>0 and not read.shared)
read.palettes.fight.glow="FFFFFF";assert(S.GetEffectColors().palettes.fight.glow=="55AAFF","detached read")
local bad=S.GetEffectColors();bad.palettes.fight.intensity=101;assert(not S.SaveEffectColors(bad))
bad=S.GetEffectColors();bad.palettes.fight.glow="invalid";assert(not S.SaveEffectColors(bad))
local another=ns.EffectColorUI.NewDraft();another.scope="fight";another.Preset(1)
assert(S.GetEffectColors().palettes.fight.glow=="55AAFF","discarded draft has no effect")
assert(another.Apply())
local _,_,v=S.ResolveEffectColors("fight");assert(v==1)
local invalid=original;invalid.version=2
assert(not S.SaveEffectColors(invalid))
_G.DuelsReimaginedDB={effectColors={version=99}}
local l,r,i=S.ResolveEffectColors("countdown");assert(not l and not r and i==1,"old or malformed data falls back")
_G.DuelsReimaginedDB=savedDB;_G.CreateFrame=savedCreate
print("B04 effect colors: PASS (detached drafts, style defaults, linked/independent effects, dual colors, bounded intensity, favorite/recent, strict validation and isolated persistence)")
