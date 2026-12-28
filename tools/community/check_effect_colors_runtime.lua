-- Detached storage and editor model checks; no player data or live frame writes.
local savedDB,savedCharacter=_G.DuelsReimaginedDB,_G.DuelsReimaginedCharacterPreferences
local savedCreate=_G.CreateFrame
_G.DuelsReimaginedDB={unrelated="keep"}
_G.DuelsReimaginedCharacterPreferences=nil
local loader
_G.CreateFrame=function()
    local f={RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function(self,_,fn)self.fire=fn end}
    loader=loader or f;return f
end
local ns={Style={color={}},Widgets={}}
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",ns)
loader.fire(loader,"ADDON_LOADED","DuelsReimagined")
assert(loadfile("addon/DuelsReimagined/UI/EffectColorUI.lua"))("DuelsReimagined",ns)
local S=ns.Settings
local original=S.GetEffectColors()
local a,b,strength=S.ResolveEffectColors("countdown")
assert(not a and not b and strength==1 and original.shared)
assert(S.EffectHex("#b3121e")=="B3121E" and not S.EffectHex("GG0000") and not S.EffectHex("123"))
local D=ns.EffectColorUI.NewDraft()
D.Preset(4);assert(D.Palette().letter=="F2D5FF" and D.Palette().glow=="A25AFF")
local x,y=S.ResolveEffectColors("fight",D.Preview());assert(x[1]>y[1])
assert(not _G.DuelsReimaginedCharacterPreferences.preferenceV1.values.effectColors,"draft must not write")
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
_G.DuelsReimaginedCharacterPreferences.preferenceV1.values.effectColors={version=99}
local l,r,i=S.ResolveEffectColors("countdown");assert(not l and not r and i==1,"old or malformed data falls back")
-- Existing players receive independent copies, including explicit false.
_G.DuelsReimaginedCharacterPreferences.preferenceV1.values={duelCountdownVisual=false,duelCountdownFont="builtin:Skurri",
    duelCountdownStyle="arcane",showdownCountdown=true,duelFightSounds=false,unrelated="keep"}
local legacy=ns.EffectColorUI.NewDraft();legacy.Preset(4);assert(legacy.Apply())
S.MigrateCountdownPreferences()
assert(S.Get("showdownCountdownVisual")==false and S.Get("rankedCountdownVisual")==false)
assert(S.Get("showdownCountdownStyle")=="showdown" and S.Get("rankedCountdownStyle")=="arcane")
assert(S.Get("showdownCountdownFont")=="builtin:Skurri" and S.Get("rankedCountdownFont")=="builtin:Skurri")
S.Set("duelCountdownFont","builtin:Morpheus")
S.Set("showdownCountdownFont","builtin:Skurri")
S.Set("rankedCountdownFont","builtin:Friz Quadrata")
S.Set("showdownCountdownStyle","slash")
S.Set("rankedCountdownVisual",true)
S.Set("showdownFightSounds",true)
assert(S.Get("duelCountdownFont")=="builtin:Morpheus" and S.Get("showdownCountdownFont")=="builtin:Skurri")
assert(S.Get("rankedCountdownFont")=="builtin:Friz Quadrata" and S.Get("duelCountdownVisual")==false)
assert(S.Get("duelCountdownStyle")=="arcane" and S.Get("rankedCountdownStyle")=="arcane")
assert(S.Get("showdownCountdownVisual")==false and S.Get("duelFightSounds")==false)
S.MigrateCountdownPreferences();assert(S.Get("showdownCountdownStyle")=="slash")
local show=ns.EffectColorUI.NewDraft("showdown");show.Preset(2);assert(show.Apply())
local ranked=ns.EffectColorUI.NewDraft("ranked");ranked.Preset(5);assert(ranked.Apply())
local normal=S.GetEffectColors()
assert(normal.palettes.all.letter=="F2D5FF")
assert(S.GetEffectColors("showdown").palettes.countdown.letter=="D7F4FF")
assert(S.GetEffectColors("ranked").palettes.countdown.letter=="FFC6AE")
local _,g1=S.ResolveEffectColors("countdown",nil,"showdown")
local _,g2=S.ResolveEffectColors("countdown",nil,"ranked")
assert(g1[3]==1 and g2[1]>g1[1])
S.Reset("showdownCountdownStyle");assert(S.Get("showdownCountdownStyle")=="showdown" and S.Get("duelCountdownStyle")=="arcane")
assert(_G.DuelsReimaginedDB.unrelated=="keep")
_G.DuelsReimaginedDB,_G.DuelsReimaginedCharacterPreferences=savedDB,savedCharacter;_G.CreateFrame=savedCreate
print("B04 effect colors: PASS (detached drafts, style defaults, linked/independent effects, dual colors, bounded intensity, favorite/recent, strict validation and isolated persistence)")
