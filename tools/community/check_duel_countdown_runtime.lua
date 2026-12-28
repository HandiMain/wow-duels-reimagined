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
    function f:SetText(v)self.text=v;self.textWrites=(self.textWrites or 0)+1 end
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
local ns={Settings={Get=function(k)
        local suffix=k:match("^ranked(.+)$") or k:match("^showdown(.+)$")
        if prefs[k]==nil and suffix then return prefs["duel"..suffix] end
        return prefs[k]
    end,
    CountdownKey=function(context,key)
        if context=="showdown" or context=="ranked" then return context..key:gsub("^duel","") end
        return key
    end,
    GetDefault=function(k)
        if k:find("CountdownSoundPack",1,true) then return "pack:Overwatch/Wrecking Ball" end
        if k:find("FightSoundPack",1,true) then return "fight:mortal_kombat" end
        if k=="duelVictorySoundPack" then return "victory:victory1" end
        if k=="duelDefeatSoundPack" then return "defeat:defeat4" end
    end,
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
ns.CompetitiveLifecycle={GetSnapshot=function()return {duelMode="Ranked candidate",duelReason="candidate",peerState="accepted"}end,
    GetRankedCountdownCycle=function()return snap.active and snap.active.id end}
ns.DuelHUD={CachedConfrontationRating=function(guid)if guid=="Player-1-A" then return 1700 end end}
local function RankedObserve(id,mode,round,outgoing)
    snap={scope="LOCAL",state="accepted",reason="countdown_observed",active={id=id,kind=outgoing and "unclassified" or "standard",direction=outgoing and "outgoing" or "incoming",rankedWidget=outgoing==true and not round,widgetChallenge=outgoing==true,showdownSession=round and "agreed-series",duelMode=mode,showdownRound=round,countdown=3,
        player={guid="Player-1-A",metadata={name="Local Player",class="PRIEST"}},
        opponent={guid="Player-2-B",metadata={name="Actual Opponent",class="WARRIOR"}}},
        trace={{cycle=id,reason="countdown_observed",time=now}}}
    callback(snap)
end
RankedObserve(100);assert(vs:IsShown() and Text("Actual Opponent") and Text("1700") and not Text("RANKED PREVIEW - SIMULATED"))
Advance(now+1.01);assert(vs:IsShown() and Text("2"))
Advance(now+1.01);assert(vs:IsShown() and Text("1"))
snap={scope="LOCAL",state="idle"};callback(snap);assert(not vs:IsShown())
RankedObserve(101,"tournament");assert(not vs:IsShown() and Text("3"))
snap={scope="LOCAL",state="idle"};callback(snap)
ns.CompetitiveLifecycle.GetSnapshot=function()return {duelMode="Awaiting agreement"}end
RankedObserve(102);assert(not vs:IsShown() and Text("3"))
Advance(now+1.01);assert(not vs:IsShown() and Text("2"))
Advance(now+1.01);assert(not vs:IsShown() and Text("1"))
Advance(now+1.01);assert(not vs:IsShown() and Text("FIGHT!"))
snap={scope="LOCAL",state="idle"};callback(snap)
RankedObserve(105,"showdown",1);assert(vs:IsShown() and Text("SHOWDOWN"))
snap={scope="LOCAL",state="idle"};callback(snap)
RankedObserve(158,"showdown",2,true);assert(vs:IsShown() and Text("SHOWDOWN"))
snap={scope="LOCAL",state="idle"};callback(snap)
RankedObserve(106,"unranked");assert(not vs:IsShown() and Text("3"))
snap={scope="LOCAL",state="idle"};callback(snap)
-- Outgoing widget classification and listener-order race, with a recent
-- opponent. Both clients keep the full observed three-stage introduction.
local rankedCycle=ns.CompetitiveLifecycle.GetRankedCountdownCycle
ns.CompetitiveLifecycle.GetRankedCountdownCycle=function()return nil end
ns.CompetitiveLifecycle.GetSnapshot=function()return {requestedMode="Ranked",peerState="ready"}end
GetServerTime=function()return 1000 end
ns.DuelHUD.CachedConfrontationHistory=function()return {total=2,last=990,wins=1,losses=1},true end
local start=now
RankedObserve(108,nil,nil,true)
assert(not root:IsShown())
ns.CompetitiveLifecycle.GetRankedCountdownCycle=rankedCycle
ns.CompetitiveLifecycle.GetSnapshot=function()return {duelMode="Ranked candidate",duelReason="candidate",peerState="accepted"}end
Advance(start+.03);assert(vs:IsShown() and Text("3") and Text("THE REMATCH"))
Advance(start+1.01);assert(vs:IsShown() and Text("2"))
Advance(start+2.01);assert(vs:IsShown() and Text("1"))
Advance(start+3.01);assert(not vs:IsShown() and Text("FIGHT!"))
snap={scope="LOCAL",state="idle"};callback(snap)
ns.DuelHUD.CachedConfrontationHistory=nil
-- Never turn a mismatched or unconfirmed outgoing widget cycle into Ranked.
ns.CompetitiveLifecycle.GetRankedCountdownCycle=function()return 999 end
RankedObserve(109,nil,nil,true);Advance(now+.03);assert(not vs:IsShown() and Text("3"))
snap={scope="LOCAL",state="idle"};callback(snap)
ns.CompetitiveLifecycle.GetRankedCountdownCycle=rankedCycle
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
assert(V.Preview(false,true) and not intro:IsShown() and not vs:IsShown())
V.CancelCinematicPreview()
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
    local cinematic=scenario~="unranked" and scenario~="tournament" and scenario~="final"
    assert(V.UsesCinematic(V.CinematicContext(scenario))==cinematic)
    assert(V.PreviewCinematic(scenario,false) and vs:IsShown()==cinematic)
    assert(Text("3") and snap==before)
    if cinematic then assert(Text(title) and Text("SHOWDOWN PREVIEW - SIMULATED"))
    else assert(Text(scenario=="final" and "LOCAL TEST - TOURNAMENT FINAL"
        or scenario=="tournament" and "LOCAL TEST - TOURNAMENT" or "COUNTDOWN PREVIEW")) end
    Advance(start+1.01);assert(vs:IsShown()==cinematic)
    Advance(start+2.01);assert(vs:IsShown()==cinematic and Text("1"))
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
-- Studio countdown world preview uses the same cancellation proxy.
local studioReturns,studioCancels=0,0
ns.OptionsPreview={WorldPreviewFinished=function(owner)assert(owner=="countdown");studioReturns=studioReturns+1 end,
    WorldPreviewCancelled=function(owner)assert(owner=="countdown");studioCancels=studioCancels+1 end}
prefs.duelCountdownVisual=true
assert(V.Preview(false,true) and root:IsShown() and Text("3") and not vs:IsShown())
assert(#UISpecialFrames==1 and control:IsShown())
control:Hide();control.scripts.OnHide(control)
assert(not root:IsShown() and V.GetDiagnosticResources().timers==0)
assert(V.Preview(false,true) and V.CancelCinematicPreview())
assert(studioReturns==0 and studioCancels==2,"Escape and explicit cancel never request a Studio return")
local returnStart=now
assert(V.Preview(false,true));Advance(returnStart+4.1)
assert(studioReturns==1 and studioCancels==2,"natural Studio countdown completion")
ns.OptionsPreview=nil
prefs.duelCountdownVisual=false;assert(not V.Preview(false,true))
prefs.duelCountdownVisual=true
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
assert(missing and V.Preview() and front.font=="Fonts\\SKURRI.TTF")
V.Refresh()
available=true;prefs.duelCountdownFont="lsm:Bad Font"
assert(V.Preview() and front.font=="Fonts\\SKURRI.TTF");V.Refresh()
prefs.duelCountdownFont="builtin:Skurri"
assert(V.Preview() and front.font=="Fonts\\SKURRI.TTF");V.Refresh()
assert(#frames==count and not ns.Motion.GetRuntimeState().driver)
prefs.duelCountdownFont="default"
prefs.fontChoice="builtin:Arial Narrow"
assert(V.Preview() and front.font=="Fonts\\ARIALN.TTF","default follows global selection");V.Refresh()
ns.Theme={GetMatchedFont=function()return "ellesmere-face" end}
assert(V.Preview() and front.font=="ellesmere-face","default follows matched face");V.Refresh()
ns.Theme=nil
prefs.duelCountdownFont="builtin:Skurri"
print("Countdown font: PASS (explicit override, shared discovery, inherited face, missing/rejected media fallback)")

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
-- Detached validation and private font object regression: never alter a
-- Blizzard shared font merely because an addon input changes appearance.
local oldCreateFont=CreateFont
CreateFont=function()
    local font={}
    function font:SetFont(path,size,outline)
        if path=="bad-font" then return false end
        self.path,self.size,self.outline=path,size,outline;return true
    end
    function font:CopyFontObject(other)self.path,self.size=other.path,other.size end
    return font
end
prefs.fontChoice="builtin:Skurri"
assert(ns.Fonts.ResolveInterface("bad-font")=="Fonts\\SKURRI.TTF")
assert(ns.Fonts.ResolveInterface("ellesmere-face")=="ellesmere-face")
local sharedFont={path="chat-face",size=12}
local box={font=sharedFont,GetObjectType=function()return "EditBox" end}
function box:GetFontObject()return self.font end
function box:SetFontObject(value)self.font=value end
assert(ns.Fonts.OwnEditBox(box) and box.font~=sharedFont)
local private=box.font
assert(ns.Fonts.OwnEditBox(box) and box.font==private)
box.font:SetFont("changed",20,"OUTLINE")
assert(sharedFont.path=="chat-face" and sharedFont.size==12)
CreateFont=oldCreateFont
print("Interface font resolver: PASS (validated provider, manual fallback, private edit box ownership)")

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
    {label="Overwatch",packs={{key="Overwatch/Ana",label="Ana"},{key="Overwatch/Wrecking Ball",label="Wrecking Ball"},{key="../bad",label="Bad"}}},
    {label="Unreal Tournament",packs={{key="Unreal Tournament - 99",label="99"}}},
},fight={{key="mortal_kombat",label="Mortal Kombat",category="Voices",duration=1.358},
    {key="sword_slice1",label="Sword Slice 1",category="Sword effects",duration=.74}}}
assert(loadfile("addon/DuelsReimagined/Core/AudioPlayback.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/CountdownAudio.lua"))("DuelsReimagined",ns)
local A=ns.CountdownAudio
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=true
prefs.duelCountdownSoundPack="pack:Overwatch/Ana";prefs.duelCountdownAudioChannel="Dialog"
local choices=A.GetChoices(prefs.duelCountdownSoundPack)
assert(#choices==5 and choices[1].heading and choices[2].group==choices[1].key)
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
assert(V.Preview() and played[4][1]:find("Overwatch\\Wrecking Ball\\3.ogg",1,true))
V.Refresh();assert(A.GetDiagnosticResources().handles==0)
local n=#played
V.SetLayoutDraft(.5,.5,1);V.ShowLayoutSample();assert(#played==n);V.EndLayoutDraft()
print("Countdown audio: PASS (3/2/1 only, category grouping, channel, disabled gates, fallback, cleanup, silent edit sample)")

-- FIGHT cue is independent of the three number sounds and uses the same handle.
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=false
prefs.duelFightSounds=true;prefs.duelFightSoundPack="fight:mortal_kombat";prefs.duelFightAudioChannel="Master"
local c=A.GetFightChoices("fight:mortal_kombat")
assert(#c==4 and c[1].heading and c[2].key=="fight:mortal_kombat")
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

-- Missing/corrupt bundled data must not resurrect the retired metallic tick.
local originalManifest=ns.SoundPacks
ns.SoundPacks=nil
local state,number,finish=A.GetPackStatus()
assert(state=="invalid" and number==0 and finish==0)
assert(not A.IsFightAvailable("fight:mortal_kombat"))
ns.SoundPacks={version=1,groups=originalManifest.groups}
state,number,finish=A.GetPackStatus()
assert(state=="partial" and number==3 and finish==0)
ns.SoundPacks=originalManifest
state,number,finish=A.GetPackStatus()
assert(state=="partial" and number==3 and finish==2)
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
assert(A.Play(3) and played[#played][1]:find("Overwatch\\Wrecking Ball\\3.ogg",1,true))
assert(prefs.duelCountdownSoundPack=="lsm:Bell & Gong")
LibStub=nil
assert(A.GetSharedSoundCount()==0 and not A.IsFightAvailable("lsm:Sword - Heavy"))
assert(A.PlayFight()==1.358 and played[#played][1]:find("Fight\\mortal_kombat.ogg",1,true))
A.Stop()
LibStub=savedLibStub
prefs.duelCountdownSoundPack="pack:Overwatch/Wrecking Ball";prefs.duelFightSoundPack="fight:mortal_kombat"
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
assert(R.GetWidgetResultHold(id)==true and R.GetWidgetResultHold(id-1)==nil)
local function RejectSamplesDuringResult()
    local before=R.GetDiagnosticResources()
    assert(not V.Preview(false,true))
    assert(not V.PreviewRanked())
    assert(not V.PreviewCinematic("showdown",false))
    assert(not V.PreviewShowdown(1))
    assert(not V.PreviewTournament(function()end,false))
    assert(not R.Preview("lost",false,true))
    assert(not R.PreviewShowdownFinale("lost",3))
    assert(not R.ShowTournamentPreview({scope="SIMULATED",outcome="lost",opponent="Sample",score=0,opponentScore=1}))
    assert(R.BlocksNotifications() and R.GetDiagnosticResources().timers==before.timers)
end
RejectSamplesDuringResult()
callback(snap);assert(resultRoot:IsShown() and R.BlocksNotifications() and Text("You defeated Test Opponent") and Text("Rating not confirmed") and Text("Not available") and Text("Damage dealt"))
assert(Text("Duel duration: 00:28"))
assert(R.GetWidgetResultHold(id)==true,"matching visible result holds widget")
RejectSamplesDuringResult()
assert(resultRoot:IsShown() and Text("You defeated Test Opponent"))
print("C07 result reservation: PASS (eligible before callback and active result reject world samples)")
Advance(now+6);callback(snap);assert(not resultRoot:IsShown() and not R.BlocksNotifications())
assert(R.GetWidgetResultHold(id)==false,"completed result releases matching widget")
snap.last.id=id+1;snap.last.endedAt=now;snap.last.conflict=true;callback(snap);assert(not resultRoot:IsShown())
assert(R.GetWidgetResultHold(id+1)==nil,"ineligible result uses widget fallback")
snap.last.id=id+2;snap.last.conflict=false;combat=true;callback(snap);assert(resultRoot:IsShown() and R.GetDiagnosticResources().timers==1 and R.BlocksNotifications())
RejectSamplesDuringResult()
combat=false;resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_ENABLED")
assert(resultRoot:IsShown() and R.BlocksNotifications())
R.SuppressVignette();R.Refresh();assert(resultRoot:IsShown() and not vignette:IsShown(),"boundary suppresses only cosmetic vignette")
assert(R.GetWidgetResultHold(id+2)==true,"vignette suppression does not release widget")
resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
assert(not resultRoot:IsShown() and R.GetDiagnosticResources().timers==0 and not R.BlocksNotifications())
assert(R.GetWidgetResultHold(id+2)==false,"combat cancellation releases widget")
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
prefs.resultDuration="short"
assert(R.ReadingTime(false)==3.3 and R.ReadingTime(true)==4.5)
assert(R.PreviewShowdownFinale("won",3))
Advance(now+5);assert(not R.IsShowdownFinaleVisible())
prefs.resultDuration="extended"
assert(R.ReadingTime(false)==8.3 and R.ReadingTime(true)==9.5)
assert(R.PreviewShowdownFinale("lost",3))
Advance(now+7);assert(R.IsShowdownFinaleVisible())
Advance(now+3);assert(not R.IsShowdownFinaleVisible())
prefs.resultDuration="normal"
local recap=0
assert(R.PreviewShowdownFinale("won",5,function()recap=recap+1 end))
assert(R.IsShowdownFinaleVisible() and Text("SERIES VICTORY") and Text("BEST OF 5  ·  UNRANKED  ·  SIMULATED"))
assert(not ns.Motion.GetRuntimeState().driver and R.GetDiagnosticResources().timers==1)
Advance(now+4);assert(recap==0 and R.IsShowdownFinaleVisible())
Advance(now+3);assert(recap==1 and not R.IsShowdownFinaleVisible())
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
Advance(now+7);assert(not R.ShowShowdownFinale())
complete.id="other-series";complete.score=1;complete.opponentScore=2
complete.rounds={{outcome="lost"},{outcome="won"},{outcome="lost"}}
combat=true
assert(R.ShowShowdownFinale() and Text("SERIES DEFEAT"))
assert(not R.PreviewShowdownFinale("won",3))
combat=false;Advance(now+7);assert(not R.IsShowdownFinaleVisible())
ns.ShowdownSession=nil
assert(R.Preview("won") and Text("VICTORY"));Advance(now+6)
prefs.reduceMotion=false
print("Showdown finale: PASS (scope, completed round evidence, single presentation, no duplicate, recap and ordinary result restoration)")

-- World-camera ownership was retired. Verify both ordinary previews retain
-- their visual lifecycle and do not touch camera or global UI, even with old
-- saved preferences present. Separate result/meter fixture covers combat.
do
    local savedAlpha,savedVisibility=UIParent.SetAlpha,UIParent.SetShown
    local savedShow,savedHide=UIParent.Show,UIParent.Hide
    local writes=0
    local function Guard()writes=writes+1;error("retired world control")end
    UIParent.SetAlpha=Guard;UIParent.SetShown=Guard;UIParent.Show=Guard;UIParent.Hide=Guard
    local saved={}
    for _,name in ipairs({"GetCameraZoom","CameraZoomIn","CameraZoomOut","GetUnitSpeed","IsMouselooking","MoveViewLeftStart","MoveViewRightStart","SetUIVisibility"})do
        saved[name]=_G[name];_G[name]=Guard
    end
    prefs.duelFinaleCamera=true;prefs.duelFinaleHideHUD=true;prefs.reduceMotion=true
    snap={scope="LOCAL",state="idle"}
    local returns,cancels=0,0
    ns.OptionsPreview={WorldPreviewFinished=function(owner)assert(owner=="result");returns=returns+1 end,
        WorldPreviewCancelled=function(owner)assert(owner=="result");cancels=cancels+1 end}
    assert(R.Preview("won",false,true) and resultRoot:IsShown())
    Advance(now+6)
    assert(returns==1 and cancels==0 and not resultRoot:IsShown())
    assert(R.Preview("lost",false,true));assert(R.CancelPreview())
    Advance(now+6)
    assert(returns==1 and cancels==1 and writes==0)
    assert(R.GetDiagnosticResources().timers==0 and R.CameraAvailable==nil)
    ns.OptionsPreview=nil;prefs.duelFinaleCamera=nil;prefs.duelFinaleHideHUD=nil
    prefs.reduceMotion=false
    UIParent.SetAlpha=savedAlpha;UIParent.SetShown=savedVisibility;UIParent.Show=savedShow;UIParent.Hide=savedHide
    for _,name in ipairs({"GetCameraZoom","CameraZoomIn","CameraZoomOut","GetUnitSpeed","IsMouselooking","MoveViewLeftStart","MoveViewRightStart","SetUIVisibility"})do _G[name]=saved[name] end
    print("Result preview: PASS (retired world control absent, no native UI mutation, completion and cancellation)")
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
assert(played[#played][1]:find("Victory\\victory1.mp3",1,true) and played[#played][2]=="Music")
V.Refresh();assert(A.GetDiagnosticResources().handles==1)
assert(R.Preview("lost") and #played==n+2)
assert(played[#played][1]:find("Defeat\\defeat2.mp3",1,true) and played[#played][2]=="Dialog")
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
for _,name in ipairs({"Toy18","ToyStitches"}) do
    local saved="pack:Heroes of the Storm/"..name
    assert(A.IsAvailable(saved))
    local choices,found=A.GetChoices(saved),0
    for _,choice in ipairs(choices) do
        if choice.label=="Toy18" or choice.label=="ToyStitches" then
            assert(choice.key==saved and choice.label=="ToyStitches");found=found+1
        end
    end
    assert(found==1)
end
prefs.duelCountdownVisual=true;prefs.duelCountdownSounds=true;prefs.duelFightSounds=true
prefs.duelCountdownSoundPack="pack:Overwatch/Ana";prefs.duelFightSoundPack="fight:mortal_kombat"
prefs.duelResultVisual=true;prefs.duelVictorySounds=true;prefs.duelDefeatSounds=true
prefs.duelVictorySoundPack="victory:victory1";prefs.duelDefeatSoundPack="defeat:defeat2"
local base="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Packs\\"
assert(A.Play(3) and played[#played][1]==base.."Countdown\\Overwatch\\Ana\\3.ogg")
assert(A.PlayFight() and played[#played][1]==base.."Fight\\mortal_kombat.ogg")
assert(A.PlayResult("victory") and played[#played][1]==base.."Victory\\victory1.mp3")
assert(A.PlayResult("defeat") and played[#played][1]==base.."Defeat\\defeat2.mp3")
-- Custom Defeat 2 remains valid; unavailable choices resolve to the new defaults.
prefs.duelDefeatSoundPack="defeat:missing";assert(A.PlayResult("defeat") and played[#played][1]==base.."Defeat\\defeat4.mp3")
prefs.duelVictorySoundPack="victory:missing";assert(A.PlayResult("victory") and played[#played][1]==base.."Victory\\victory1.mp3")
ns.SoundPacks=nil
local priorPlayed=#played
assert(not A.Play(2) and #played==priorPlayed)
assert(not A.IsAvailable("builtin:tick") and not A.IsFightAvailable("builtin:tick") and not A.IsResultAvailable("victory","builtin:tick"))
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
    local sparks={}
    for _,f in ipairs(frames)do
        if f.parent==glyph and f.w==3 and f.h==3 then sparks[#sparks+1]=f end
    end
    assert(#sparks==12,"fixed particle slots")
    glyph.Paint("impact","3",.35,false)
    local function Lerp(a,b,p)return a+(b-a)*math.max(0,math.min(1,p)) end
    local function Point(f,x,y)
        assert(f.point[4]==x and f.point[5]==y,"optimized particle pose must exactly match original")
    end
    local q=math.max(0,math.min(1,(.35-.1)/.65))
    for i,t in ipairs(sparks)do
        local a=(i-1)*math.pi*2/#sparks+.27
        local distance=Lerp(34,118,q)
        Point(t,math.cos(a)*distance,math.sin(a)*distance)
    end
    glyph.Paint("forge","3",.35,false)
    q=math.min(1,.35/.7)
    for i,t in ipairs(sparks)do
        Point(t,math.sin(i*2.7)*Lerp(20,125,q),Lerp(-65,122,q)+(i%4)*11)
    end
    glyph.Paint("thunder","3",.35,false)
    for i,t in ipairs(sparks)do
        Point(t,math.cos(i*2.4)*Lerp(20,145,q),math.sin(i*2.4)*Lerp(15,95,q))
    end
    glyph.Paint("shatter","3",.9,false)
    local disperse=(.9-.73)/.27
    for i,t in ipairs(sparks)do
        local angle=i*math.pi/6
        local distance=disperse*145
        Point(t,math.cos(angle)*distance,math.sin(angle)*distance)
    end
    glyph.Paint("arcane","2",.4,false)
    glyph.Paint("showdown","1",.4,true)
    assert(glyph.parent==host and root:IsShown()==liveShown and V.GetDiagnosticResources().timers==before)
    local ranked=V.CreateEmbeddedRanked(host)
    for _,scale in ipairs({.75,1,1.35}) do
        ranked:SetScale(scale)
        for _,digit in ipairs({"3","2","1"}) do
            for _,progress in ipairs({.05,.5,.95}) do
                ranked.Paint(progress,digit,"impact")
                local halo,number
                for _,item in ipairs(frames) do
                    if item.parent==ranked and item.numberHalo then halo=item.numberHalo end
                    if item.parent and item.parent.parent==ranked and item.w==440 and item.h==200 then number=item end
                end
                assert(halo and number and number.point[2]==halo,"digit must follow its halo")
                Point(number,0,0)
            end
        end
    end
    ranked.Paint(.5);ranked.Paint(1)
    ranked.Paint(.5,"3","impact");ranked.Paint(1,"2","arcane");ranked.Paint(1)
    assert(ranked.parent==host and DuelsReimaginedConfrontation==vs)
    local result=R.CreateEmbedded(host)
    local liveResult=DuelsReimaginedResult
    local resultShown=liveResult:IsShown()
    local handles=A.GetDiagnosticResources().handles
    local function Writes()
        local n=0
        for _,f in ipairs(frames)do n=n+(f.textWrites or 0) end
        return n
    end
    result.Paint("won",.5)
    local painted=Writes()
    result.Paint("won",.75)
    assert(Writes()==painted,"unchanged result preview must not rewrite sample text")
    result.Paint("lost",1)
    assert(Writes()>painted,"changed outcome updates sample text")
    painted=Writes()
    result.Paint("lost",1,"showdown")
    assert(Writes()>painted,"changed mode updates sample text")
    local old=ns.Localization
    ns.Localization={GetLocale=function()return "ltLT" end,Text=function(s)return s end,Format=string.format}
    painted=Writes()
    result.Paint("lost",.7,"showdown")
    assert(Writes()>painted,"locale transition invalidates content cache")
    ns.Localization=old
    result.Paint("won",1,"unranked");result.Paint("lost",1,"showdown")
    assert(result.parent==host and liveResult:IsShown()==resultShown and A.GetDiagnosticResources().handles==handles)
    print("Embedded countdown, ranked and result renderers: PASS (independent parents, no live timer or sound changes)")
end
