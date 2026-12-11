-- Real countdown controller with a simulated clock. No live gameplay or data.
local frames={}
local noop=function()end
local function Frame(parent)
    local f={parent=parent,shown=true,scripts={},events={}}
    setmetatable(f,{__index=function(_,k)return type(k)=="string" and k:match("^[A-Z]") and noop or nil end})
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k] end
    function f:GetFrameLevel()return self.level or (self.parent and self.parent:GetFrameLevel()+1 or 0) end
    function f:SetFrameLevel(v)self.level=v end
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterEvent(e)self.events[e]=nil end
    function f:Show()self.shown=true end
    function f:Hide()self.shown=false end
    function f:SetShown(v)self.shown=v end
    function f:IsShown()return self.shown end
    function f:SetText(v)self.text=v end
    function f:SetFont(path,size)if path=="bad-font" then return false end;self.font=path;self.fontSize=size;return true end
    function f:SetScale(v)self.scale=v end
    function f:SetAlpha(v)self.alpha=v end
    function f:SetPoint(...)self.point={...} end
    function f:SetTextColor(...)self.color={...} end
    function f:SetVertexColor(...)self.vertex={...} end
    function f:SetTexture(v)self.texture=v end
    function f:SetSize(w,h)self.w=w;self.h=h end
    function f:CreateTexture()return Frame(self)end
    function f:CreateFontString()return Frame(self)end
    frames[#frames+1]=f;return f
end
UIParent=Frame()
CreateFrame=function(_,name,p)local f=Frame(p);if name then _G[name]=f end;return f end
local now=100
GetTime=function()return now end
local combat=false
InCombatLockdown=function()return combat end
local pending={}
C_Timer={NewTimer=function(delay,fn)
    local t={at=now+delay,fn=fn};function t:Cancel()self.cancelled=true end
    pending[#pending+1]=t;return t
end}
local function Advance(to)
    while true do
        local pick
        for _,t in ipairs(pending)do if not t.cancelled and t.at<=to and (not pick or t.at<pick.at) then pick=t end end
        if not pick then break end
        now=pick.at;pick.cancelled=true;pick.fn()
    end
    now=to
end
local prefs={duelCountdownVisual=true}
local snap={scope="LOCAL",state="idle"}
local callback
local ns={Settings={Get=function(k)return prefs[k] end,
    GetCountdown=function(context,key)
        if context=="showdown" or context=="ranked" then
            local suffix=key:gsub("^duel","")
            local v=prefs[context..suffix]
            if v~=nil then return v end
            if context=="showdown" and key=="duelCountdownStyle" then return "showdown" end
        end
        return prefs[key]
    end},Client={IsSupported=function()return true end},
    DuelDetection={GetSnapshot=function()return snap end,Subscribe=function(fn)callback=fn;return noop end}}
local available=true
LibStub=function(name,silent)
    assert(name=="LibSharedMedia-3.0" and silent==true)
    if available then return {
        Fetch=function(_,kind,name) if kind=="font" then return ({["Shared Face"]="shared-face",["Bad Font"]="bad-font"})[name] end end,
        List=function()return {"Shared Face","Bad Font"} end,
    } end
end
assert(loadfile("addon/DuelsReimagined/UI/Fonts.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
local driver=frames[#frames]
assert(loadfile("addon/DuelsReimagined/UI/DuelCountdown.lua"))("DuelsReimagined",ns)
local V=ns.DuelCountdown;local root=DuelsReimaginedCountdown
for _,f in ipairs(frames)do if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f,"PLAYER_LOGIN") end end
local count=#frames
local function Text(s)
    for _,f in ipairs(frames)do if f.text==s and f.shown then return true end end
end
local function Observe(id,n)
    snap={scope="LOCAL",state="accepted",reason="countdown_observed",active={id=id,kind="standard",countdown=n},
        trace={{cycle=id,reason="countdown_observed",time=now}}};callback(snap)
end
assert(V.Preview() and root:IsShown() and Text("3") and Text("COUNTDOWN PREVIEW"))
now=100.2;driver.scripts.OnUpdate(driver,.2)
Advance(101.01);assert(Text("2"))
Advance(102.01);assert(Text("1"))
Advance(103.01);assert(Text("FIGHT!"))
Advance(104);assert(not root:IsShown() and V.GetDiagnosticResources().timers==0 and not ns.Motion.GetRuntimeState().driver)
Observe(1,3);assert(Text("3") and not Text("COUNTDOWN PREVIEW"))
Advance(105);Observe(1,2);assert(Text("2"))
Advance(106);Observe(1,1);assert(Text("1"))
Advance(107.01);assert(Text("FIGHT!"))
snap={scope="LOCAL",state="finishing",active={id=1,kind="standard"}};callback(snap)
assert(not root:IsShown() and V.GetDiagnosticResources().timers==0)
snap={scope="LOCAL",state="idle"};callback(snap)
assert(V.Preview());snap={scope="LOCAL",state="challenge",challenge={}};callback(snap);assert(not root:IsShown())
snap={scope="LOCAL",state="idle"};callback(snap)
prefs.reduceMotion=true;assert(V.Preview() and Text("3") and not ns.Motion.GetRuntimeState().driver)
Advance(108.02);assert(Text("2"))
V.Refresh();assert(not root:IsShown() and V.GetDiagnosticResources().timers==0)
prefs.duelCountdownVisual=false;Observe(2,3);assert(not root:IsShown())
assert(#frames==count)
-- Ranked presentation reuses the real stage clock and remains opt-in
-- through an agreed ranked candidate, not an advertised preference.
prefs.duelCountdownVisual=true;prefs.reduceMotion=true
ns.Style={Text=function(parent,value)local f=Frame(parent);f:SetText(value);return f end,Plate=noop}
snap={scope="LOCAL",state="idle"}
assert(V.PreviewRanked())
local vs=DuelsReimaginedConfrontation
assert(vs and vs:IsShown() and Text("RANKED PREVIEW - SIMULATED") and Text("Shadowweaver") and Text("1840"))
assert(vs.alpha==1 and not ns.Motion.GetRuntimeState().driver)
-- The curved plates, extracted energy, rune rings and actual VS are separate
-- regions. Dynamic text remains editable and class color is applied at runtime.
local art={};local classTints={}
for _,region in ipairs(frames) do
    if type(region.texture)=="string" then
        local file=region.texture:match("([%w_]+%.[%w]+)$")
        if file then art[file]=(art[file] or 0)+1 end
        if file=="ShowdownEnergy.tga" and region.parent and region.parent.parent==vs then
            classTints[#classTints+1]=region.vertex
        end
    end
end
assert(art["ShowdownPlate.tga"]==2 and art["ShowdownEnergy.tga"]==2 and art["ShowdownFlow.tga"]==2)
assert(art["ShowdownRunes.tga"]==4 and art["ShowdownVS.png"]==1)
assert(art["ShowdownBackdrop.tga"]==3 and not art["ShowdownEnergy.png"] and not art["ShowdownPlate.png"])
-- Four distinct atlas cells supply the ceremonial divider, collision,
-- grounding, rim glints and pooled sparks; no new animation clock.
assert(art["ShowdownFinishArt.tga"]==25)
assert(#classTints==2 and classTints[1][3]>classTints[1][1] and classTints[2][1]>classTints[2][3])
local a,b,c,i,e=V.CinematicPose(0,false,false);assert(a==0 and b==0 and c==0 and e>0)
a,b,c,i=V.CinematicPose(.48,false,false);assert(a==1 and b==0 and c==1 and i>.9)
a,b=V.CinematicPose(2,false,false);assert(a==1 and b==0)
a,b=V.CinematicPose(2.6,false,false);assert(a==1 and b>0 and b<1)
a,b=V.CinematicPose(3,false,false);assert(b==1)
a,b=V.CinematicPose(.95,true,false);assert(b>0)
a,b,c,i=V.CinematicPose(0,false,true);assert(a==1 and b==0 and c==1 and i==0)
local rankedStart=now
ns.Theme={GetMatchedFont=function()return "ellesmere-face" end}
Advance(rankedStart+1.01)
local matched=false
for _,region in ipairs(frames) do
    if region.text=="2" and region.font=="ellesmere-face" then matched=true end
end
assert(matched,"cinematic number uses active matched font")
ns.Theme=nil
assert(vs:IsShown() and vs.alpha==1 and Text("2"))
Advance(rankedStart+2.01);assert(vs:IsShown() and Text("1"))
Advance(rankedStart+3.01);assert(not vs:IsShown() and Text("FIGHT!"))
Advance(rankedStart+4);assert(not root:IsShown())
prefs.reduceMotion=false
rankedStart=now
assert(V.PreviewRanked() and vs:IsShown() and ns.Motion.GetRuntimeState().driver)
now=rankedStart+.20;driver.scripts.OnUpdate(driver,.20)
assert(vs.alpha==1 and ns.Motion.GetRuntimeState().driver)
Advance(rankedStart+1.01);assert(vs:IsShown() and vs.alpha==1 and Text("2") and ns.Motion.GetRuntimeState().driver)
now=rankedStart+1.45;driver.scripts.OnUpdate(driver,.44);assert(vs.alpha==1)
Advance(rankedStart+2.01);assert(vs:IsShown() and Text("1"))
now=rankedStart+2.60;driver.scripts.OnUpdate(driver,.59);assert(vs.alpha>0 and vs.alpha<1)

Advance(rankedStart+3.01);assert(not vs:IsShown() and Text("FIGHT!"))
Advance(rankedStart+4);assert(not root:IsShown())
prefs.reduceMotion=true
ns.CompetitiveLifecycle={GetSnapshot=function()return {duelMode="Ranked candidate",duelReason="candidate",peerState="accepted"}end}
ns.DuelHUD={CachedConfrontationRating=function(guid)if guid=="Player-1-A" then return 1700 end end}
local function RankedObserve(id,mode)
    snap={scope="LOCAL",state="accepted",reason="countdown_observed",active={id=id,kind="standard",duelMode=mode,countdown=3,
        player={guid="Player-1-A",metadata={name="Local Player",class="PRIEST"}},
        opponent={guid="Player-2-B",metadata={name="Actual Opponent",class="WARRIOR"}}},
        trace={{cycle=id,reason="countdown_observed",time=now}}}
    callback(snap)
end
RankedObserve(100);assert(vs:IsShown() and Text("Actual Opponent") and Text("1700") and not Text("RANKED PREVIEW - SIMULATED"))
Advance(now+1.01);assert(vs:IsShown() and Text("2"))
Advance(now+1.01);assert(vs:IsShown() and Text("1"))
snap={scope="LOCAL",state="idle"};callback(snap);assert(not vs:IsShown())
RankedObserve(101,"tournament");assert(vs:IsShown() and Text("TOURNAMENT MATCH") and not Text("1700"))
snap={scope="LOCAL",state="idle"};callback(snap)
ns.CompetitiveLifecycle.GetSnapshot=function()return {duelMode="Awaiting agreement"}end
RankedObserve(102);assert(vs:IsShown() and Text("DUEL") and not Text("1700"))
snap={scope="LOCAL",state="idle"};callback(snap)
-- The normal switch does not disable a confirmed ranked countdown.
prefs.duelCountdownVisual=false;prefs.rankedCountdownVisual=true
ns.CompetitiveLifecycle.GetSnapshot=function()return {duelMode="Ranked candidate",duelReason="candidate",peerState="accepted"}end
RankedObserve(103);assert(root:IsShown() and vs:IsShown())
snap={scope="LOCAL",state="idle"};callback(snap)
prefs.rankedCountdownVisual=false
RankedObserve(104);assert(not root:IsShown())
snap={scope="LOCAL",state="idle"};callback(snap)
prefs.rankedCountdownVisual=nil;prefs.duelCountdownVisual=true
ns.CompetitiveLifecycle=nil;ns.DuelHUD=nil
-- Screen-edge introduction uses one shared bounded tween, never a new clock.
prefs.duelIntroLighting=true;prefs.reduceMotion=false
local edgeStart=now
assert(V.PreviewRanked())
local intro=DuelsReimaginedIntroLighting
assert(intro and intro:IsShown() and intro.alpha==0)
now=edgeStart+.24;driver.scripts.OnUpdate(driver,.24)
assert(intro.alpha>0 and intro.alpha<=.32)
now=edgeStart+.84;driver.scripts.OnUpdate(driver,.60)
assert(not intro:IsShown() and ns.Motion.GetRuntimeState().driver)
Advance(edgeStart+1.01);assert(not intro:IsShown() and Text("2"))
V.Refresh()
prefs.reduceMotion=true
assert(V.PreviewRanked() and not intro:IsShown())
V.Refresh()
prefs.reduceMotion=false
ns.DuelBoundaryUI={IsWarningVisible=function()return true end}
assert(V.PreviewRanked() and not intro:IsShown())
V.Refresh();ns.DuelBoundaryUI=nil
ns.DuelResult={IsVignetteVisible=function()return true end}
assert(V.PreviewRanked() and not intro:IsShown())
V.Refresh();ns.DuelResult=nil
assert(V.PreviewTournament(function()end,true) and intro:IsShown())
V.CancelTournamentPreview();assert(not intro:IsShown())
assert(V.PreviewTournament(function()end,false) and not intro:IsShown())
V.CancelTournamentPreview()
local completedShowdownPreview=0
assert(V.PreviewShowdown(1,function()completedShowdownPreview=completedShowdownPreview+1 end) and intro:IsShown())
V.CancelShowdownPreview();assert(not intro:IsShown() and completedShowdownPreview==0)
assert(V.PreviewShowdown(1,function()completedShowdownPreview=completedShowdownPreview+1 end))
Advance(now+15);assert(completedShowdownPreview==1)
Advance(now+15);assert(completedShowdownPreview==1)
prefs.duelIntroLighting=false
assert(V.PreviewRanked() and not intro:IsShown())
V.Refresh()
prefs.reduceMotion=true
-- Every scenario is display-only, uses the same detector deadline path,
-- and must leave the detector snapshot and timer ownership untouched.
UISpecialFrames={}
for scenario,title in pairs({unranked="UNRANKED DUEL",ranked="RANKED DUEL",placement="PLACEMENT MATCH",
    rivalry="RANKED DUEL",rematch="REMATCH",tournament="TOURNAMENT MATCH",final="CHAMPIONSHIP FINAL",showdown="SHOWDOWN"}) do
    local before=snap
    local start=now
    assert(V.PreviewCinematic(scenario,false) and vs:IsShown() and Text(title))
    assert(Text("SHOWDOWN PREVIEW - SIMULATED") and snap==before)
    Advance(start+1.01);assert(vs:IsShown()==(scenario~="rematch"))
    Advance(start+2.01);assert(vs:IsShown()==(scenario~="rematch") and Text("1"))
    Advance(start+3.01);assert(Text("FIGHT!"))
    Advance(start+4);assert(not root:IsShown() and V.GetDiagnosticResources().timers==0 and snap==before)
end
assert(#UISpecialFrames==1)
assert(V.PreviewCinematic("ranked",false))
local control=DuelsReimaginedCinematicPreviewControl
control:Hide();control.scripts.OnHide(control)
assert(not root:IsShown() and V.GetDiagnosticResources().timers==0)
assert(V.PreviewCinematic("rivalry",false) and V.CancelCinematicPreview())
assert(not root:IsShown())
combat=true;assert(not V.PreviewCinematic("ranked",false));combat=false
assert(not V.PreviewCinematic("invalid",false))
count=#frames -- include the lazily built ranked, showdown and introduction presentation
print("Ranked confrontation: PASS (simulated preview, observed identities, cached rating, candidate gate, tournament and neutral fallbacks, continuous three-second choreography, bounded exit, stage and cleanup)")
print("Duel countdown: PASS (preview, observed countdown, fight timing, cancellation, reduced motion, disabled gate, bounded regions)")

-- Nine styles share the same regions and timer; verify different geometry,
-- palettes, stage sequence, reduced motion, cancellation and no frame growth.
snap={scope="LOCAL",state="idle"};callback(snap)
prefs.duelCountdownVisual=true;prefs.reduceMotion=false
local glyph,front
for _,f in ipairs(frames)do
    if f.parent==root and f.w==440 and f.h==200 then glyph=f end
end
assert(glyph)
for _,f in ipairs(frames)do if f.parent==glyph and f.color then front=f end end
assert(front)
local motionSignatures,paletteSignatures={},{}
for _,id in ipairs({"impact","slash","forge","arcane","thunder","cinematic","shatter","pulse","minimal"}) do
    prefs.duelCountdownStyle=id
    local start=now
    assert(V.Preview() and Text("3"))
    now=start+.08;driver.scripts.OnUpdate(driver,.08)
    local x,y=glyph.point[4],glyph.point[5]
    local signature=string.format("%.2f/%.2f/%.3f/%.3f",x,y,glyph.scale,glyph.alpha)
    assert(not motionSignatures[signature],"duplicate entrance: "..id);motionSignatures[signature]=true
    local color=table.concat(front.color,",")
    assert(not paletteSignatures[color],"duplicate palette: "..id);paletteSignatures[color]=true
    Advance(start+1.01);assert(Text("2"))
    Advance(start+2.01);assert(Text("1"))
    Advance(start+3.01);assert(Text("FIGHT!"))
    Advance(start+4);assert(not root:IsShown() and not ns.Motion.GetRuntimeState().driver and V.GetDiagnosticResources().timers==0)
    prefs.reduceMotion=true
    assert(V.Preview() and glyph.scale==1 and glyph.alpha==1 and not ns.Motion.GetRuntimeState().driver)
    V.Refresh();prefs.reduceMotion=false
end
assert(#frames==count,"styles must not allocate new frames")
print("Countdown presets: PASS (nine distinct palettes and entrances, stage timing, reduced motion, no frame growth)")

-- Direct scoped lookup: no theme calls, shared font fallback, and the
-- interface's unavailable selection does not leak into the countdown list.
prefs.fontChoice="lsm:Interface Only";prefs.matchFont=true
prefs.duelCountdownStyle="impact";prefs.duelCountdownFont="lsm:Shared Face"
ns.Theme={Font=function()error("theme should never resolve countdown glyphs")end}
STANDARD_TEXT_FONT="unwanted-global-override"
local choices=ns.Fonts.GetChoices(prefs.duelCountdownFont,true)
local shared=false
for _,choice in ipairs(choices) do
    assert(choice.key~="default" and choice.key~=prefs.fontChoice)
    if choice.key=="lsm:Shared Face" then shared=true end
end
assert(shared)
assert(V.Preview() and front.font=="shared-face" and front.fontSize==156)
prefs.fontChoice="builtin:Skurri"
Advance(now+3.01);assert(front.font=="shared-face" and front.fontSize==100)
V.Refresh()
available=false
local missing=false
for _,choice in ipairs(ns.Fonts.GetChoices(prefs.duelCountdownFont,true)) do
    if choice.key=="lsm:Shared Face" then missing=choice.label:find("unavailable",1,true)~=nil end
end
assert(missing and V.Preview() and front.font=="Fonts\\MORPHEUS.TTF")
V.Refresh()
available=true;prefs.duelCountdownFont="lsm:Bad Font"
assert(V.Preview() and front.font=="Fonts\\MORPHEUS.TTF");V.Refresh()
prefs.duelCountdownFont="builtin:Skurri"
assert(V.Preview() and front.font=="Fonts\\SKURRI.TTF");V.Refresh()
assert(#frames==count and not ns.Motion.GetRuntimeState().driver)
print("Countdown font: PASS (independent selection, shared discovery, missing/rejected media fallback, no theme override)")

-- Font sample rows are recycled; a missing/rejected face must never retain
-- the preceding entry's font. A wide name fits down to the readable floor.
local sample=Frame()
function sample:GetUnboundedStringWidth() return #(self.text or "")*self.fontSize*.7 end
ns.Fonts.PaintSample(sample,"lsm:Shared Face","Shared Face",16,194)
assert(sample.font=="shared-face" and sample.fontSize==16)
ns.Fonts.PaintSample(sample,"builtin:Skurri","Skurri",16,194)
assert(sample.font=="Fonts\\SKURRI.TTF")
ns.Fonts.PaintSample(sample,"lsm:Bad Font","Bad Font",16,194)
assert(sample.font=="Fonts\\FRIZQT__.TTF")
available=false
ns.Fonts.PaintSample(sample,"lsm:Shared Face","Shared Face (unavailable)",16,194)
assert(sample.font=="Fonts\\FRIZQT__.TTF")
available=true
ns.Fonts.PaintSample(sample,"lsm:Shared Face","A very very very long shared font name",16,106)
assert(sample.font=="shared-face" and sample.fontSize==10)
ns.Fonts.PaintSample(sample,"lsm:Shared Face","Shared Face",16,194)
assert(sample.fontSize==16)
print("Font samples: PASS (recycled faces, rejected/missing media, bounded fitting, size restored)")

-- Editor uses the actual countdown frame, not a second preview renderer.
ns.Settings.GetVisualLayout=function() return .5,.5,1 end
ns.Settings.ClampVisualLayout=function(x,y,scale,w,h) assert(w==1000 and h==600);return x,y,scale end
function UIParent:GetWidth()return 1000 end
function UIParent:GetHeight()return 600 end
V.SetLayoutDraft(.7,.3,1.5);V.ShowLayoutSample()
assert(root:IsShown() and Text("3") and root.scale==1.5)
assert(math.abs(root.point[4]-200/1.5)<.001 and math.abs(root.point[5]+120/1.5)<.001)
assert(not ns.Motion.GetRuntimeState().driver and V.GetDiagnosticResources().timers==0)
local restored=0
ns.EditMode={IsActive=function()return true end,RestoreSample=function()restored=restored+1;V.ShowLayoutSample()end,
    Cancel=function()V.EndLayoutDraft()end}
local start=now;assert(V.Preview());Advance(start+4)
assert(restored==1 and root:IsShown() and Text("3") and root.scale==1.5)
V.EndLayoutDraft();assert(not root:IsShown() and root.scale==1 and root.point[4]==0 and root.point[5]==0)
assert(#frames==count+1) -- only the earlier font sample test created a frame
print("Countdown layout: PASS (actual sample, scaled anchor, preview restore, saved layout restoration)")

-- Real sound owner driven solely by countdown stage transitions.
local played,stopped={},{}
PlaySoundFile=function(path,channel)played[#played+1]={path,channel};return true,#played end
StopSound=function(id)stopped[#stopped+1]=id end
ns.SoundPacks={version=1,groups={
    {label="Overwatch",packs={{key="Overwatch/Ana",label="Ana"},{key="../bad",label="Bad"}}},
    {label="Unreal Tournament",packs={{key="Unreal Tournament - 99",label="99"}}},
},fight={{key="mortal_kombat",label="Mortal Kombat",category="Voices",duration=1.358},
    {key="sword_slice1",label="Sword Slice 1",category="Sword effects",duration=.74}}}
assert(loadfile("addon/DuelsReimagined/Core/AudioPlayback.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/CountdownAudio.lua"))("DuelsReimagined",ns)
local A=ns.CountdownAudio
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=true
prefs.duelCountdownSoundPack="pack:Overwatch/Ana";prefs.duelCountdownAudioChannel="Dialog"
local choices=A.GetChoices(prefs.duelCountdownSoundPack)
assert(#choices==5 and choices[2].heading and choices[3].group==choices[2].key)
assert(A.IsAvailable("pack:Overwatch/Ana") and not A.IsAvailable("pack:../bad"))
local start=now
assert(V.Preview() and #played==1 and played[1][1]:find("Overwatch\\Ana\\3.ogg",1,true) and played[1][2]=="Dialog")
Advance(start+1.01);assert(#played==2 and played[2][1]:find("\\2.ogg",1,true))
Advance(start+2.01);assert(#played==3 and played[3][1]:find("\\1.ogg",1,true))
Advance(start+3.01);assert(#played==3 and #stopped==3)
Advance(start+4);assert(A.GetDiagnosticResources().handles==0)
prefs.duelCountdownSounds=false
assert(V.Preview());Advance(now+4);assert(#played==3)
prefs.duelCountdownSounds=true;prefs.duelCountdownVisual=false
assert(V.Preview());Advance(now+4);assert(#played==3)
prefs.duelCountdownVisual=true
prefs.duelCountdownSoundPack="pack:Missing"
assert(V.Preview() and played[4][1]:find("CountdownTick.mp3",1,true))
V.Refresh();assert(A.GetDiagnosticResources().handles==0)
local n=#played
V.SetLayoutDraft(.5,.5,1);V.ShowLayoutSample();assert(#played==n);V.EndLayoutDraft()
print("Countdown audio: PASS (3/2/1 only, category grouping, channel, disabled gates, fallback, cleanup, silent edit sample)")

-- FIGHT cue is independent of the three number sounds and uses the same handle.
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=false
prefs.duelFightSounds=true;prefs.duelFightSoundPack="fight:mortal_kombat";prefs.duelFightAudioChannel="Master"
local c=A.GetFightChoices("fight:mortal_kombat")
assert(#c==5 and c[2].heading and c[3].key=="fight:mortal_kombat")
local before=#played
local start=now
assert(V.Preview() and #played==before)
Advance(start+3.01)
assert(#played==before+1 and played[#played][1]:find("Fight\\mortal_kombat.ogg",1,true) and played[#played][2]=="Master")
Advance(start+3.96);assert(A.GetDiagnosticResources().handles==1 and not root:IsShown())
A.Stop("countdown");assert(A.GetDiagnosticResources().handles==1)
Advance(start+4.5);assert(A.GetDiagnosticResources().handles==0)
prefs.duelFightSounds=false;prefs.duelCountdownSounds=true;prefs.duelCountdownSoundPack="pack:Overwatch/Ana"
before=#played;assert(V.Preview());Advance(now+4);assert(#played==before+3)
prefs.duelCountdownSounds=false;prefs.duelFightSounds=true;prefs.duelCountdownVisual=false
before=#played;assert(V.Preview());Advance(now+4);assert(#played==before)
prefs.duelCountdownVisual=true;prefs.duelFightSoundPack="fight:sword_slice1"
start=now;assert(V.Preview());Advance(start+3.01)
assert(played[#played][1]:find("Fight\\sword_slice1.ogg",1,true))
V.Refresh();assert(A.GetDiagnosticResources().handles==0)
print("FIGHT audio: PASS (independent gates/channel, grouped choices, one handle, full tail, cleanup)")

-- Missing/corrupt bundled data must not disable the default metallic tick.
local originalManifest=ns.SoundPacks
ns.SoundPacks=nil
local state,number,finish=A.GetPackStatus()
assert(state=="invalid" and number==0 and finish==0)
assert(not A.IsFightAvailable("fight:mortal_kombat"))
ns.SoundPacks={version=1,groups=originalManifest.groups}
state,number,finish=A.GetPackStatus()
assert(state=="partial" and number==2 and finish==0)
ns.SoundPacks=originalManifest
state,number,finish=A.GetPackStatus()
assert(state=="partial" and number==2 and finish==2)
assert(A.IsFightAvailable("fight:mortal_kombat"))
print("Bundled catalogue validation: PASS (absent, incomplete, restored; no companion discovery)")

-- SharedMedia is optional, late-discovered, exact-name and shared by both
-- selectors. A single cue repeats for 3/2/1; FIGHT uses its own channel.
local savedLibStub=LibStub
local registry={["Bell & Gong"]="Interface\\AddOns\\TestMedia\\bell.ogg",["Sword - Heavy"]="Interface\\AddOns\\TestMedia\\sword.ogg"}
local sharedLib={List=function(_,kind)assert(kind=="sound");return {"Sword - Heavy","Bell & Gong","Bell & Gong","Unregistered"}end,
    HashTable=function(_,kind)assert(kind=="sound");return registry end,
    Fetch=function()error("exact registry lookup should not use library global override")end}
LibStub=function(name,silent)assert(name=="LibSharedMedia-3.0" and silent);return sharedLib end
local function HasShared(choices,key)
    for _,v in ipairs(choices) do
        if v.key==key and v.group=="sharedmedia:sounds" then return true end
    end
end
assert(A.GetSharedSoundCount()==2)
assert(A.IsAvailable("lsm:Bell & Gong") and A.IsFightAvailable("lsm:Bell & Gong"))
assert(not A.IsAvailable("lsm:Unregistered"))
assert(HasShared(A.GetChoices("lsm:Bell & Gong"),"lsm:Bell & Gong"))
assert(HasShared(A.GetFightChoices("lsm:Sword - Heavy"),"lsm:Sword - Heavy"))
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=true;prefs.duelFightSounds=true
prefs.duelCountdownSoundPack="lsm:Bell & Gong";prefs.duelFightSoundPack="lsm:Sword - Heavy"
prefs.duelCountdownAudioChannel="Dialog";prefs.duelFightAudioChannel="Master"
local n=#played
local start=now
assert(V.Preview());Advance(start+3.01)
assert(#played==n+4)
for i=n+1,n+3 do assert(played[i][1]==registry["Bell & Gong"] and played[i][2]=="Dialog") end
assert(played[n+4][1]==registry["Sword - Heavy"] and played[n+4][2]=="Master")
Advance(start+8.01);assert(A.GetDiagnosticResources().handles==0)
-- Boundary warning reuses the same exact-name catalogue and one sound owner.
assert(HasShared(A.GetBoundarySoundChoices("lsm:Bell & Gong"),"lsm:Bell & Gong"))
prefs.boundaryEnabled=true;prefs.boundarySound=true;prefs.boundarySoundPack="lsm:Bell & Gong"
local playedBefore=#played
assert(A.PlayBoundary() and #played==playedBefore+1 and played[#played][1]==registry["Bell & Gong"] and played[#played][2]=="SFX")
assert(A.GetDiagnosticResources().handles==1 and A.GetDiagnosticResources().timers==1)
Advance(now+5)
assert(A.GetDiagnosticResources().handles==0 and A.GetDiagnosticResources().timers==0)
assert(A.PlayBoundary())
A.Stop("countdown");assert(A.GetDiagnosticResources().handles==1)
A.Stop("boundary");assert(A.GetDiagnosticResources().handles==0 and A.GetDiagnosticResources().timers==0)
prefs.boundarySoundPack="lsm:Unregistered"
playedBefore=#played;assert(not A.PlayBoundary() and #played==playedBefore)
local oldPlaySound,oldSoundkit=PlaySound,SOUNDKIT
SOUNDKIT={RAID_WARNING=123}
PlaySound=function(id,channel)assert(id==123 and channel=="SFX");played[#played+1]={id,channel};return true,#played end
prefs.boundarySoundPack="builtin:warning"
assert(A.PlayBoundary());A.Stop("boundary")
prefs.boundarySound=false;assert(not A.PlayBoundary())
PlaySound,SOUNDKIT=oldPlaySound,oldSoundkit
print("Boundary audio mock: PASS (SharedMedia, native cue, unavailable selection, scope and bounded stop)")
-- Unregistering or disabling the provider leaves saved preferences intact.
registry["Bell & Gong"]=nil
assert(not A.IsAvailable("lsm:Bell & Gong") and A.GetSharedSoundCount()==1)
assert(A.GetChoices("lsm:Bell & Gong")[#A.GetChoices("lsm:Bell & Gong")].label=="Bell & Gong (unavailable)")
assert(A.Play(3) and played[#played][1]:find("CountdownTick.mp3",1,true))
assert(prefs.duelCountdownSoundPack=="lsm:Bell & Gong")
LibStub=nil
assert(A.GetSharedSoundCount()==0 and not A.IsFightAvailable("lsm:Sword - Heavy"))
assert(A.PlayFight()==.5 and played[#played][1]:find("CountdownTick.mp3",1,true))
A.Stop()
LibStub=savedLibStub
prefs.duelCountdownSoundPack="builtin:tick";prefs.duelFightSoundPack="fight:mortal_kombat"
print("SharedMedia sound: PASS (late discovery, grouped choices, exact keys, independent channels, repeat cue, bounded tail, missing fallback)")

-- Duel end presentation is a local evidence consumer and never writes records.
ns.EditMode=nil -- previous editor mock remains active by design
ns.Style={color={text={1,1,1},pale={1,.8,.3},muted={.7,.7,.7},nav={.1,.1,.1},goldDim={.5,.3,.1}},
    Text=function(parent,value)local f=Frame(parent);f:SetText(value);return f end,
    Skin=noop,Plate=noop,ConstrainText=noop}
ns.Chrome={Icon=function(parent)return Frame(parent)end,Sharp=noop}
-- Tests use the shared Motion mock driver, not a new animation loop.
prefs.duelResultVisual=true;prefs.duelResultVignette=true
prefs.reduceMotion=true
snap={scope="LOCAL",state="idle"}
assert(loadfile("addon/DuelsReimagined/UI/DuelResult.lua"))("DuelsReimagined",ns)
local R=ns.DuelResult
local resultEvents=frames[#frames]
resultEvents.scripts.OnEvent(resultEvents,"PLAYER_LOGIN")
local resultRoot
assert(R.Preview("won"))
resultRoot=DuelsReimaginedResult
assert(resultRoot:IsShown() and DuelsReimaginedResultVignette:IsShown())
local vignette=DuelsReimaginedResultVignette
assert(vignette.alpha==.28 and not ns.Motion.GetRuntimeState().driver,"reduced motion retains the original static vignette")
assert(Text("VICTORY") and Text("PREVIEW  •  SAMPLE DATA"))
assert(not ns.Motion.GetRuntimeState().driver,"reduced motion is static")
assert(R.GetDiagnosticResources().timers==1)
Advance(now+6);assert(not resultRoot:IsShown() and R.GetDiagnosticResources().timers==0)
prefs.duelResultVignette=false
assert(R.Preview("lost") and Text("DEFEAT") and not DuelsReimaginedResultVignette:IsShown())
prefs.duelResultVisual=false;R.Refresh();assert(not resultRoot:IsShown())
prefs.duelResultVisual=true
local id=999
snap={scope="LOCAL",state="accepted",reason="countdown_observed",active={id=id,countdown=3},trace={{cycle=id,reason="countdown_observed",time=now}}}
callback(snap);assert(not resultRoot:IsShown())
Advance(now+31)
snap={scope="LOCAL",state="idle",last={id=id,kind="standard",outcome="won",opponent={display="Test Opponent"},
    endedAt=now,reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}}
assert(R.BlocksNotifications(),"eligible result reserves before its detector callback")
callback(snap);assert(resultRoot:IsShown() and R.BlocksNotifications() and Text("You defeated Test Opponent") and Text("Rating not confirmed") and Text("Not observed"))
assert(Text("Duel duration: 00:28"))
Advance(now+6);callback(snap);assert(not resultRoot:IsShown() and not R.BlocksNotifications())
snap.last.id=id+1;snap.last.endedAt=now;snap.last.conflict=true;callback(snap);assert(not resultRoot:IsShown())
snap.last.id=id+2;snap.last.conflict=false;combat=true;callback(snap);assert(not resultRoot:IsShown() and R.GetDiagnosticResources().timers==1 and R.BlocksNotifications())
combat=false;resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED")
assert(resultRoot:IsShown() and R.BlocksNotifications())
R.SuppressVignette();R.Refresh();assert(resultRoot:IsShown() and not vignette:IsShown(),"boundary suppresses only cosmetic vignette")
resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
assert(not resultRoot:IsShown() and R.GetDiagnosticResources().timers==0 and not R.BlocksNotifications())
snap={scope="LOCAL",state="idle"}
prefs.reduceMotion=false;prefs.duelResultVignette=true
assert(R.Preview("won"))
assert(resultRoot.alpha==0 and vignette.alpha==0 and ns.Motion.GetRuntimeState().driver)
assert(ns.Motion.GetRuntimeState().active==1,"pulse uses the existing reveal")
driver.scripts.OnUpdate(driver,.26)
local victoryPeak=vignette.alpha
assert(victoryPeak>.49 and victoryPeak<=.52)
driver.scripts.OnUpdate(driver,.20)
assert(vignette.alpha<victoryPeak and vignette.alpha>.28)
driver.scripts.OnUpdate(driver,.23)
assert(resultRoot.alpha==1 and vignette.alpha==.28 and not ns.Motion.GetRuntimeState().driver)
assert(Text("VICTORY"),"default heading remains visible during hold")
R.Refresh();assert(vignette.alpha==.28,"refresh preserves the persistent vignette without replaying the pulse")
Advance(now+2)
assert(vignette.alpha==.28 and not ns.Motion.GetRuntimeState().driver,"vignette stays visible during the hold")
Advance(now+3.4)
assert(ns.Motion.GetRuntimeState().driver)
driver.scripts.OnUpdate(driver,.20)
assert(vignette.alpha>0 and vignette.alpha<.28,"exit fades the persistent vignette without replaying the pulse")
driver.scripts.OnUpdate(driver,.36)
assert(not resultRoot:IsShown() and not vignette:IsShown() and not ns.Motion.GetRuntimeState().driver)
assert(R.GetDiagnosticResources().timers==0)
assert(R.Preview("lost"))
driver.scripts.OnUpdate(driver,.26)
assert(vignette.alpha>.36 and vignette.alpha<=.38 and vignette.alpha<victoryPeak)
prefs.duelResultVignette=false;R.Refresh()
assert(not vignette:IsShown() and vignette.alpha==0)
prefs.duelResultVignette=true;R.Refresh()
assert(vignette:IsShown() and vignette.alpha>0 and vignette.alpha<=.28,"enabling the option restores only the normal vignette")
driver.scripts.OnUpdate(driver,.43)
assert(vignette.alpha==.28 and not ns.Motion.GetRuntimeState().driver)
assert(R.Preview("won"));driver.scripts.OnUpdate(driver,.26)
prefs.reduceMotion=true;R.Refresh()
assert(vignette.alpha>0 and vignette.alpha<=.28)
local staticAlpha=vignette.alpha
prefs.reduceMotion=false;R.Refresh();assert(vignette.alpha==staticAlpha,"motion toggle must not restart the pulse")
resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
assert(vignette.alpha==0 and not vignette:IsShown() and not ns.Motion.GetRuntimeState().driver)
print("Result vignette pulse: PASS (one reveal clock, bounded peaks, persistent hold, normal exit, setting and motion interruption, cleanup)")
print("Duel result: PASS (simulated preview, observed result gate, deduplication, duration, combat deferral, vignette, reveal and cleanup)")
-- The single result owner uses its existing timer and explicit scope.
prefs.reduceMotion=true
snap={scope="LOCAL",state="idle"}
local recap=0
assert(R.PreviewShowdownFinale("won",5,function()recap=recap+1 end))
assert(R.IsShowdownFinaleVisible() and Text("SERIES VICTORY") and Text("BEST OF 5  ·  UNRANKED  ·  SIMULATED"))
assert(not ns.Motion.GetRuntimeState().driver and R.GetDiagnosticResources().timers==1)
Advance(now+4);assert(recap==1 and not R.IsShowdownFinaleVisible())
assert(R.PreviewShowdownFinale("lost",3) and Text("SERIES DEFEAT"))
R.CancelShowdownFinale();assert(not resultRoot:IsShown())
assert(not R.PreviewShowdownFinale("won",7))
local complete={scope="SHOWDOWN",state="complete",rankEligible=false,id="test-series",bestOf=3,
    peer={name="Peer",guid="Player-2-B"},score=2,opponentScore=1,rounds={{outcome="won"},{outcome="lost"},{outcome="won"}}}
ns.ShowdownSession={IsEnabled=function()return true end,GetSnapshot=function()return complete end}
complete.scope="PRIVATE_TEST";assert(not R.ShowShowdownFinale(),"legacy test scope must never present a real series result")
complete.scope="SIMULATED";assert(not R.ShowShowdownFinale(),"simulated scope must never present a real series result")
complete.scope="SHOWDOWN"
complete.state="confirming";assert(not R.ShowShowdownFinale())
complete.state="complete";complete.score=1;assert(not R.ShowShowdownFinale())
complete.score=2;assert(R.ShowShowdownFinale() and Text("BEST OF 3  ·  UNRANKED"))
assert(not Text("BEST OF 3  ·  UNRANKED  ·  PRIVATE TEST"),"real finale has no private-test caption")
assert(not R.ShowShowdownFinale())
Advance(now+4);assert(not R.ShowShowdownFinale())
ns.ShowdownSession=nil
assert(R.Preview("won") and Text("VICTORY"));Advance(now+6)
prefs.reduceMotion=false
print("Showdown finale: PASS (scope, completed round evidence, single presentation, no duplicate, recap and ordinary result restoration)")

-- Simulated native camera with delayed zoom response and held angular motors.
-- This tests ownership and bounded feedback, never actual WoW camera behavior.
do
    local zoom,aim,speed,mouse,conflict,calls=10,10,0,false,false,0
    local yaw,pitch,motor,rate,angularCalls=0,0,nil,0,0
    local minZoom,maxYaw,minYaw,maxPitch,minPitch=10,0,0,0,0
    local blocked=false
    local zoomDuringOrbit=false
    local firstYawZoom,recoveryFloor=nil,0
    local function Reset()
        zoom=10;aim=10;speed=0;mouse=false;conflict=false;calls=0
        yaw=0;pitch=0;motor=nil;rate=0;angularCalls=0
        minZoom=10;maxYaw=0;minYaw=0;maxPitch=0;minPitch=0;blocked=false;zoomDuringOrbit=false
        firstYawZoom=nil;recoveryFloor=0
    end
    GetCameraZoom=function()return zoom end
    CameraZoomIn=function(n)calls=calls+1;if not blocked then aim=math.max(0,aim-n*1.35) end end
    CameraZoomOut=function(n)calls=calls+1;if not blocked and n>=recoveryFloor then aim=math.min(40,aim+n*(recoveryFloor>0 and 1.1 or 1.35)) end end
    GetUnitSpeed=function()return speed end
    IsMouselooking=function()return mouse end
    IsMouseButtonDown=function()return false end
    IsAddOnLoaded=function(name)return conflict and name=="DynamicCam" end
    GetCVar=function(name)return name=="cameraYawMoveSpeed" and "180" or "90" end
    local function Start(kind,value)
        if kind=="yaw" and not firstYawZoom then firstYawZoom=zoom end
        motor=kind;rate=value;angularCalls=angularCalls+1
    end
    local function Stop(kind)if motor==kind then motor=nil;rate=0 end end
    MoveViewLeftStart=function(n)Start("yaw",180*n)end
    MoveViewRightStart=function(n)Start("yaw",-180*n)end
    MoveViewUpStart=function(n)Start("pitch",90*n)end
    MoveViewDownStart=function(n)Start("pitch",-90*n)end
    MoveViewLeftStop=function()Stop("yaw")end;MoveViewRightStop=MoveViewLeftStop
    MoveViewUpStop=function()Stop("pitch")end;MoveViewDownStop=MoveViewUpStop
    MouselookStart=function()mouse=true end
    TurnOrActionStart=function()mouse=true end
    MoveForwardStart=function()speed=2 end
    hooksecurefunc=function(name,fn)local old=_G[name];_G[name]=function(...)old(...);fn(...)end end
    local function Step(seconds)
        local count=math.floor(seconds/.05+.5)
        for i=1,count do
            local dz=aim-zoom
            if motor=="yaw" and math.abs(dz)>.025 then zoomDuringOrbit=true end
            zoom=zoom+math.max(-.6,math.min(.6,dz))
            if motor=="yaw" then yaw=yaw+rate*.05 elseif motor=="pitch" then pitch=pitch+rate*.05 end
            minZoom=math.min(minZoom,zoom);maxYaw=math.max(maxYaw,yaw);minYaw=math.min(minYaw,yaw)
            maxPitch=math.max(maxPitch,pitch);minPitch=math.min(minPitch,pitch)
            Advance(now+.05)
            local update=driver.scripts.OnUpdate
            if update then update(driver,.05) end
        end
    end
    local function Restored(original)
        original=original or 10
        assert(not R.GetDiagnosticResources().cameraActive and not motor,"owned motors and camera observer must stop")
        assert(R.GetDiagnosticResources().cameraStatus=="finished","restore must finish, not time out")
        assert(math.abs(zoom-original)<=.15 and math.abs(aim-original)<=.15,"measured zoom must return and remain")
        assert(math.abs(yaw)<=1.26 and math.abs(pitch)<=1.26,"mock angular reversal must return within tolerance")
    end
    local function Close()
        if resultRoot:IsShown() then assert(R.CancelPreview()) end
        Step(8.5)
        assert(not R.GetDiagnosticResources().cameraActive and not ns.Motion.GetRuntimeState().driver and not motor)
    end
    assert(R.CameraAvailable())
    prefs.duelFinaleCamera=false;assert(R.Preview("won",false) and calls==0);Close()
    local ok,why,started=R.Preview("won",false,true)
    assert(ok and not started and calls==0 and why=="Cinematic camera is disabled.","explicit preview must honor saved camera setting")
    Close();Reset();prefs.duelFinaleCamera=true
    local ok,why,started=R.Preview("won",false,true)
    assert(ok and started and why=="Camera zoom test started.")
    Step(8.5);Restored()
    assert(minZoom<5 and maxYaw>60 and minPitch==0 and maxPitch==0,"victory uses a deep push and one continuous orbit")
    assert(firstYawZoom and firstYawZoom>9.5,"orbit starts with the push, not after a tilt")
    assert(zoomDuringOrbit and angularCalls<=6,"continuous push overlaps a held orbit without motor restarts")
    Close();Reset()
    prefs.duelFinaleCamera=true
    assert(R.Preview("lost",false) and R.GetDiagnosticResources().cameraActive)
    Step(8.5);Restored()
    assert(minZoom<6 and minYaw< -45 and maxPitch==0 and minPitch==0,"defeat uses an opposite sweep without a tilt handoff")
    assert(firstYawZoom and firstYawZoom>9.5,"defeat orbit starts with the push")
    assert(zoomDuringOrbit and angularCalls<=6,"defeat also overlaps held orbit and zoom")
    Close();Reset()
    zoom=24;aim=24;minZoom=24;recoveryFloor=.31
    assert(R.Preview("won",false));Step(15);Restored(24)
    assert(minZoom<14,"deep victory must recover even when small outward requests are ignored")
    Close();Reset()
    assert(R.Preview("won",false));Step(2.1)
    assert(motor and angularCalls>0)
    CameraZoomIn(.3);local userAim=aim;local interruptedCalls=calls
    assert(not R.GetDiagnosticResources().cameraActive and not motor);Close()
    assert(aim==userAim and calls==interruptedCalls,"manual camera input must win")
    Reset();assert(R.Preview("won",false));Step(2.1);speed=2
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_STARTED_MOVING")
    assert(R.GetDiagnosticResources().cameraActive and not motor,"walking stops orbit but retains zoom recovery")
    local walkedYaw=yaw;local walkedAngularCalls=angularCalls
    Step(8)
    assert(not R.GetDiagnosticResources().cameraActive and R.GetDiagnosticResources().cameraStatus=="finished")
    assert(math.abs(zoom-10)<=.15 and math.abs(aim-10)<=.15,"zoom returns while the player keeps walking")
    assert(yaw==walkedYaw and angularCalls==walkedAngularCalls,"no forced turning during movement")
    Close();Reset()
    assert(R.Preview("lost",false));Step(2.1);speed=2
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_STARTED_MOVING")
    CameraZoomIn(.3);local manualAim=aim;local manualCalls=calls
    assert(not R.GetDiagnosticResources().cameraActive and not motor)
    Close();assert(aim==manualAim and calls==manualCalls,"manual zoom overrides walking recovery")
    Reset()
    assert(R.Preview("won",false));Step(1.5)
    MouselookStart();MoveForwardStart()
    assert(R.GetDiagnosticResources().cameraActive and not motor,"mouse steering preserves recovery ownership")
    local heldCalls=calls;Step(1.5)
    assert(calls==heldCalls,"no zoom requests while mouse is held")
    mouse=false;Step(8)
    assert(not R.GetDiagnosticResources().cameraActive and math.abs(zoom-10)<=.15,"mouse movement resumes saved zoom recovery after release")
    Close();Reset()
    assert(R.Preview("won",false));Step(1.5)
    MoveForwardStart();MoveViewLeftStop()
    assert(R.GetDiagnosticResources().cameraActive and not motor,"native stop events do not discard recovery")
    Step(8);assert(not R.GetDiagnosticResources().cameraActive and math.abs(zoom-10)<=.15)
    Close();Reset()
    assert(R.Preview("won",false));Step(4);speed=2
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_STARTED_MOVING")
    assert(R.GetDiagnosticResources().cameraActive and not motor,"walking during return stops reverse orbit")
    Step(8)
    assert(not R.GetDiagnosticResources().cameraActive and math.abs(zoom-10)<=.15)
    Close();Reset()
    assert(R.Preview("lost",false));Step(2.1);combat=true
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
    assert(not resultRoot:IsShown() and not motor and not R.GetDiagnosticResources().cameraActive)
    combat=false;Reset()
    prefs.reduceMotion=true
    local ok,why,started=R.Preview("won",false,true)
    assert(ok and not started and calls==0 and why=="Disable Reduce motion to use the cinematic camera.");Close()
    prefs.reduceMotion=false;conflict=true
    assert(not R.CameraAvailable())
    local ok,why,started=R.Preview("won",false,true)
    assert(ok and not started and calls==0 and why);Close();Reset()
    assert(R.Preview("won",false));Step(2.1);assert(R.CancelPreview())
    assert(R.GetDiagnosticResources().cameraActive,"safe cancellation retains restoration watch")
    Step(5);Restored();Close();Reset()
    assert(R.Preview("won",false));Step(2.1);prefs.reduceMotion=true;R.Refresh()
    Step(5);Restored();Close();prefs.reduceMotion=false;Reset()
    prefs.duelFinaleCamera=true;blocked=true
    assert(R.Preview("won",false,true));Step(1.6)
    assert(R.GetDiagnosticResources().cameraStatus=="blocked" and not R.GetDiagnosticResources().cameraActive and not motor)
    Close();Reset()

    -- Post-duel grace uses the same result timer. Exercise actual detector
    -- notifications as well as the explicit preview, without fake live data
    -- outside this isolated fixture.
    prefs.duelFinaleCamera=true
    local resultID=2000
    local function LiveResult(outcome,mode)
        resultID=resultID+1
        snap={scope="LOCAL",state="idle",last={id=resultID,kind="standard",outcome=outcome,
            duelMode=mode,endedAt=now,reason="matching_result_and_finish",outcomeObserved=true,
            finishObserved=true,resultObserved=true,conflict=false}}
        callback(snap)
    end
    local function Queued()
        local state=R.GetDiagnosticResources()
        assert(state.cameraQueued and state.timers==1 and not state.cameraActive and not resultRoot:IsShown())
        assert(calls==0 and angularCalls==0,"no camera control while waiting")
    end
    local function MovementStopped()
        speed=0
        resultEvents.scripts.OnEvent(resultEvents,"PLAYER_STOPPED_MOVING")
    end
    local function EndLive()
        Step(8.5)
        assert(not resultRoot:IsShown() and not R.GetDiagnosticResources().cameraActive
            and not R.GetDiagnosticResources().cameraQueued and R.GetDiagnosticResources().timers==0)
        snap={scope="LOCAL",state="idle"};Reset()
    end
    -- Already moving when result arrives; stopping in time starts full shot.
    speed=2;LiveResult("won");Queued();assert(R.BlocksNotifications())
    Step(.65);Queued();MovementStopped()
    assert(resultRoot:IsShown() and R.GetDiagnosticResources().cameraActive and not R.GetDiagnosticResources().cameraQueued)
    EndLive()
    speed=2;LiveResult("lost");Queued();Step(1.6)
    assert(resultRoot:IsShown() and not R.GetDiagnosticResources().cameraQueued and not R.GetDiagnosticResources().cameraActive)
    MovementStopped();Step(.2);assert(calls==0 and angularCalls==0,"expired grace cannot restart camera")
    EndLive()
    -- Combat release and movement can arrive in either order.
    combat=true;speed=2;LiveResult("won");Queued();Step(.35)
    combat=false;resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED");Queued()
    Step(.35);MovementStopped();assert(R.GetDiagnosticResources().cameraActive);EndLive()
    combat=true;speed=2;LiveResult("lost");Queued();Step(.35);MovementStopped();Queued()
    combat=false;resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED")
    assert(R.GetDiagnosticResources().cameraActive);EndLive()
    -- Expired grace preserves the existing visual-only combat deferral.
    combat=true;LiveResult("lost");Queued();Step(1.6)
    assert(not resultRoot:IsShown() and not R.GetDiagnosticResources().cameraQueued)
    combat=false;resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED")
    assert(resultRoot:IsShown() and not R.GetDiagnosticResources().cameraActive and calls==0);EndLive()
    combat=true;LiveResult("won");Step(5.1)
    assert(not resultRoot:IsShown() and R.GetDiagnosticResources().timers==0)
    combat=false;resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED")
    assert(not resultRoot:IsShown());snap={scope="LOCAL",state="idle"};Reset()
    -- New challenge cancels waiting; repeated stop events cannot replay it.
    speed=2;LiveResult("won");Queued()
    snap={scope="LOCAL",state="challenge",challenge={}};callback(snap);MovementStopped();Step(1.7)
    assert(not resultRoot:IsShown() and R.GetDiagnosticResources().timers==0 and calls==0)
    snap={scope="LOCAL",state="idle"};Reset()
    speed=2;LiveResult("lost");Queued();prefs.duelFinaleCamera=false;R.Refresh()
    assert(resultRoot:IsShown() and not R.GetDiagnosticResources().cameraActive);EndLive()
    prefs.duelFinaleCamera=true;speed=2;LiveResult("won","tournament")
    assert(resultRoot:IsShown() and not R.GetDiagnosticResources().cameraQueued and not R.GetDiagnosticResources().cameraActive)
    EndLive()
    -- Explicit slash-style preview obeys the same movement grace; cancel
    -- while waiting before any visible frame or camera motion.
    speed=2;assert(R.Preview("won",false,true));Queued();assert(R.CancelPreview())
    MovementStopped();Step(1.7);assert(not resultRoot:IsShown() and calls==0)
    Reset();speed=2;assert(R.Preview("lost",false,true));Queued();MovementStopped()
    assert(R.GetDiagnosticResources().cameraActive and resultRoot:IsShown());Close();Reset()
    print("Duel Finale grace: PASS (moving result, both event orders, timeout fallback, combat expiry, challenge, preference, tournament and preview cancellation)")

    -- Opacity mock: visibility methods deliberately fail if called by the
    -- finale, including in combat. Alpha and inheritance are independent.
    local resultEdge=DuelsReimaginedResultVignette
    local oldShown,oldShow,oldHide=UIParent.SetShown,UIParent.Show,UIParent.Hide
    local function GuardVisibility()error("finale must not change UIParent visibility")end
    UIParent.SetShown=GuardVisibility;UIParent.Show=GuardVisibility;UIParent.Hide=GuardVisibility
    SetUIVisibility=GuardVisibility
    local blockAlpha=false
    function UIParent:GetAlpha()return self.alpha or 1 end
    function UIParent:SetAlpha(v)if not blockAlpha then self.alpha=v end end
    local function OverlayAlpha(f)
        function f:GetAlpha()return self.alpha or 1 end
        function f:IsIgnoringParentAlpha()return self.ignoresAlpha==true end
        function f:SetIgnoreParentAlpha(v)self.ignoresAlpha=v end
        function f:IsProtected()return false end
        function f:IsForbidden()return false end
        function f:GetEffectiveAlpha()return self:GetAlpha()*(self.ignoresAlpha and 1 or UIParent:GetAlpha()) end
    end
    OverlayAlpha(resultRoot);OverlayAlpha(resultEdge)
    resultEdge:SetIgnoreParentAlpha(true) -- preserve a pre-existing exemption
    local baseline=.84
    UIParent:SetAlpha(baseline)
    local function HUDShown()
        assert(UIParent:IsShown() and math.abs(UIParent:GetAlpha()-baseline)<.005,"original alpha restored")
        assert(resultRoot.parent==UIParent and resultEdge.parent==UIParent,"overlay parents unchanged")
        assert(not resultRoot:IsIgnoringParentAlpha() and resultEdge:IsIgnoringParentAlpha(),"original inheritance restored")
        assert(not R.GetDiagnosticResources().hudActive and R.GetDiagnosticResources().hudHidden==0)
    end
    local function HUDDimmed()
        assert(UIParent:IsShown() and UIParent:GetAlpha()>=.175 and UIParent:GetAlpha()<.20,"HUD remains shown and faintly visible")
        assert(resultRoot:IsShown() and resultRoot:IsIgnoringParentAlpha() and resultEdge:IsIgnoringParentAlpha())
        assert(resultRoot.parent==UIParent and resultEdge.parent==UIParent)
        assert(math.abs(resultRoot:GetEffectiveAlpha()-resultRoot:GetAlpha())<.005,"result opacity independent")
        assert(R.GetDiagnosticResources().hudActive and R.GetDiagnosticResources().hudHidden==1)
    end
    prefs.duelFinaleHideHUD=false
    assert(R.Preview("won",false,true));Step(.7);HUDShown();Close();Reset()
    prefs.duelFinaleHideHUD=true
    for _,outcome in ipairs({"won","lost"}) do
        assert(R.Preview(outcome,false,true));Step(.2)
        assert(UIParent:GetAlpha()<baseline and UIParent:GetAlpha()>.18,"fade is gradual")
        Step(.5);HUDDimmed();Step(8.5);HUDShown();Close();Reset()
    end
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed();speed=2
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_STARTED_MOVING")
    HUDShown();assert(R.GetDiagnosticResources().cameraActive and not motor)
    Step(8);assert(math.abs(zoom-10)<=.15);Close();Reset()
    assert(R.Preview("lost",false,true));Step(.7);HUDDimmed();CameraZoomOut(.3)
    HUDShown();assert(not R.GetDiagnosticResources().cameraActive);Close();Reset()
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed();combat=true
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
    HUDShown();assert(not resultRoot:IsShown(),"restore while lockdown is still active")
    Step(.2);HUDShown();combat=false;Close();Reset()
    -- Combat before the fade completes must cancel stale tween writes.
    assert(R.Preview("lost",false,true));Step(.2);combat=true
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
    HUDShown();Step(1);HUDShown();combat=false;Close();Reset()
    -- Model a client refusing alpha recovery: keep visibility and retry
    -- the saved value on regen instead of attempting protected Show/Hide.
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed();combat=true;blockAlpha=true
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
    assert(UIParent:IsShown() and UIParent:GetAlpha()>=.175 and R.GetDiagnosticResources().hudHidden==1)
    blockAlpha=false;combat=false
    resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED");HUDShown();Close();Reset()
    assert(R.Preview("lost",false,true));Step(.7);HUDDimmed()
    assert(R.CancelPreview());HUDShown();Close();Reset()
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed()
    prefs.duelFinaleHideHUD=false;R.Refresh();HUDShown();Close();Reset()
    prefs.duelFinaleHideHUD=true
    GetCurrentKeyBoardFocus=function()return {} end
    assert(R.Preview("lost",false,true));Step(.1);HUDShown()
    GetCurrentKeyBoardFocus=nil;Step(.7);HUDDimmed()
    GetCurrentKeyBoardFocus=function()return {} end;Step(.1);HUDShown()
    GetCurrentKeyBoardFocus=nil;Close();Reset()
    GetCurrentKeyBoardFocus=function()return {} end
    assert(R.Preview("won",false,true));Step(1);HUDShown()
    GetCurrentKeyBoardFocus=nil;Step(.7);HUDShown();Close();Reset()
    ChatEdit_GetActiveWindow=function()return {HasFocus=function()return false end,IsShown=function()return true end} end
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed()
    assert(R.CancelPreview());HUDShown();Close();Reset();ChatEdit_GetActiveWindow=nil
    blockAlpha=true;assert(R.Preview("won",false,true));Step(.7);HUDShown();Close();Reset();blockAlpha=false
    oldShown(UIParent,false);assert(R.Preview("lost",false,true));Step(.7)
    assert(not UIParent:IsShown() and not R.GetDiagnosticResources().hudActive)
    Close();assert(not UIParent:IsShown(),"do not reveal a manually hidden UI");oldShown(UIParent,true);Reset()
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed()
    oldShown(UIParent,false);Step(.1)
    assert(not UIParent:IsShown() and math.abs(UIParent:GetAlpha()-baseline)<.005)
    oldShown(UIParent,true);HUDShown();Close();Reset()
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed()
    UIParent:SetAlpha(.6);Step(.1)
    baseline=.6;HUDShown();Close();Reset()
    baseline=.84;UIParent:SetAlpha(baseline)
    -- Independent timer must restore even if the shared driver never ticks.
    assert(R.Preview("won",false,true));Step(.7);HUDDimmed()
    Advance(now+6.1);HUDShown();Close();Reset()
    prefs.reduceMotion=true
    assert(R.Preview("won",false,true));Step(.7);HUDShown();Close();prefs.reduceMotion=false;Reset()
    prefs.duelFinaleCamera=false
    assert(R.Preview("lost",false,true));Step(.7);HUDShown();Close();Reset()
    prefs.duelFinaleHideHUD=false
    UIParent.SetShown=oldShown;UIParent.Show=oldShow;UIParent.Hide=oldHide
    UIParent:SetAlpha(1);resultEdge:SetIgnoreParentAlpha(false);SetUIVisibility=nil
    print("Duel Finale HUD: PASS (opacity only, overlay inheritance, combat and mid-fade cancellation, failed recovery retry, manual visibility, external alpha, focus, watchdog and settings)")
    GetCameraZoom=nil;CameraZoomIn=nil;CameraZoomOut=nil;GetUnitSpeed=nil;IsMouselooking=nil
    IsMouseButtonDown=nil;IsAddOnLoaded=nil;hooksecurefunc=nil;GetCVar=nil
    MoveViewLeftStart=nil;MoveViewRightStart=nil;MoveViewUpStart=nil;MoveViewDownStart=nil
    MoveViewLeftStop=nil;MoveViewRightStop=nil;MoveViewUpStop=nil;MoveViewDownStop=nil
    MouselookStart=nil;TurnOrActionStart=nil;MoveForwardStart=nil
    print("Duel Finale camera: PASS (delayed mock zoom, continuous orbit, adaptive deep zoom recovery, walking recovery and manual override, cancellation, movement, combat, reduce motion, conflict)")
end

-- Result audio is an extension of the same catalogue/handle. Actual result
-- renderer triggers it only on reveal; countdown cleanup is scope-specific.
ns.SoundPacks.results={
    victory={{key="victory1",label="Victory 1",duration=1.76}},
    defeat={{key="defeat2",label="Defeat 2",duration=1.67}},
}
local wins,losses=A.GetResultSoundCounts();assert(wins==1 and losses==1)
assert(A.IsResultAvailable("victory","victory:victory1"))
assert(not A.IsResultAvailable("defeat","victory:victory1"))
prefs.duelVictorySounds=true;prefs.duelDefeatSounds=true
prefs.duelVictorySoundPack="victory:victory1";prefs.duelDefeatSoundPack="defeat:defeat2"
prefs.duelVictoryAudioChannel="Music";prefs.duelDefeatAudioChannel="Dialog"
prefs.reduceMotion=true
snap={scope="LOCAL",state="idle"}
local n=#played
assert(R.Preview("won") and #played==n+1)
assert(played[#played][1]:find("Victory\\victory1.ogg",1,true) and played[#played][2]=="Music")
V.Refresh();assert(A.GetDiagnosticResources().handles==1)
assert(R.Preview("lost") and #played==n+2)
assert(played[#played][1]:find("Defeat\\defeat2.ogg",1,true) and played[#played][2]=="Dialog")
prefs.duelVictorySounds=false
assert(R.Preview("won") and #played==n+2 and A.GetDiagnosticResources().handles==0)
prefs.duelVictorySounds=true
LibStub=function()return sharedLib end
prefs.duelVictorySoundPack="lsm:Sword - Heavy"
assert(HasShared(A.GetResultChoices("victory",prefs.duelVictorySoundPack),prefs.duelVictorySoundPack))
assert(R.Preview("won") and played[#played][1]==registry["Sword - Heavy"])
Advance(now+6);assert(A.GetDiagnosticResources().handles==0)
LibStub=savedLibStub
prefs.duelResultVisual=false
n=#played;assert(not R.Preview("won") and #played==n)
prefs.duelResultVisual=true
print("Result audio: PASS (bundled packs, independent channels, scoped cleanup, SharedMedia, muted and disabled gates)")

-- Actual shipped manifest and preserved saved selection keys. Old companion
-- globals must not override this addon's data, even if an old folder remains.
assert(loadfile("addon/DuelsReimagined/Core/SoundPacks.lua"))("DuelsReimagined",ns)
local bundled=ns.SoundPacks
DuelsReimaginedSoundPacks={version=1,groups={}}
DuelsReimaginedCountdownSoundPacks={version=1,groups={}}
C_AddOns={IsAddOnLoaded=function()error("unexpected companion lookup")end,
    GetAddOnInfo=function()error("unexpected companion lookup")end}
local state,count,fight=A.GetPackStatus()
local victory,defeat=A.GetResultSoundCounts()
assert(state=="ready" and count==127 and fight==5 and victory==10 and defeat==7)
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=true;prefs.duelFightSounds=true
prefs.duelCountdownSoundPack="pack:Overwatch/Ana";prefs.duelFightSoundPack="fight:mortal_kombat"
prefs.duelResultVisual=true;prefs.duelVictorySounds=true;prefs.duelDefeatSounds=true
prefs.duelVictorySoundPack="victory:victory1";prefs.duelDefeatSoundPack="defeat:defeat2"
local base="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Packs\\"
assert(A.Play(3) and played[#played][1]==base.."Countdown\\Overwatch\\Ana\\3.ogg")
assert(A.PlayFight() and played[#played][1]==base.."Fight\\mortal_kombat.ogg")
assert(A.PlayResult("victory") and played[#played][1]==base.."Victory\\victory1.ogg")
assert(A.PlayResult("defeat") and played[#played][1]==base.."Defeat\\defeat2.ogg")
ns.SoundPacks=nil
assert(A.Play(2) and played[#played][1]:find("CountdownTick.mp3",1,true))
assert(prefs.duelCountdownSoundPack=="pack:Overwatch/Ana")
ns.SoundPacks=bundled
assert(A.Play(2) and played[#played][1]==base.."Countdown\\Overwatch\\Ana\\2.ogg")
A.Stop()
assert(A.GetDiagnosticResources().handles==0)
C_AddOns=nil
DuelsReimaginedSoundPacks=nil;DuelsReimaginedCountdownSoundPacks=nil
print("Single-addon sound library: PASS (shipped catalogue, paths, obsolete globals ignored, default fallback, preserved selection)")

-- Embedded renderers are children of a private sample host, not live roots.
do
    local host=Frame(UIParent)
    local liveShown=root:IsShown()
    local before=V.GetDiagnosticResources().timers
    local glyph=V.CreateEmbeddedGlyph(host)
    prefs.reduceMotion=false
    glyph.Paint("impact","3",.35,false)
    glyph.Paint("arcane","2",.4,false)
    glyph.Paint("showdown","1",.4,true)
    assert(glyph.parent==host and root:IsShown()==liveShown and V.GetDiagnosticResources().timers==before)
    local ranked=V.CreateEmbeddedRanked(host)
    ranked.Paint(.5);ranked.Paint(1)
    ranked.Paint(.5,"3","impact");ranked.Paint(1,"2","arcane");ranked.Paint(1)
    assert(ranked.parent==host and DuelsReimaginedConfrontation==vs)
    local result=R.CreateEmbedded(host)
    local liveResult=DuelsReimaginedResult
    local resultShown=liveResult:IsShown()
    local handles=A.GetDiagnosticResources().handles
    result.Paint("won",.5);result.Paint("lost",1)
    result.Paint("won",1,"unranked");result.Paint("lost",1,"showdown")
    assert(result.parent==host and liveResult:IsShown()==resultShown and A.GetDiagnosticResources().handles==handles)
    print("Embedded countdown, ranked and result renderers: PASS (independent parents, no live timer or sound changes)")
end
