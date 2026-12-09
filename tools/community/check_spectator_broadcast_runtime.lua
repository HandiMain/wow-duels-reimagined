-- Mock-only presentation tests. No real commentator session is simulated.
local events,frames={},{}
local ns={Client={IsRetail=function() return true end},Style={color={pale={1,1,1,1},text={1,1,1,1},muted={.7,.7,.7,1}},Plate=function() end,ConstrainText=function() end},
    Localization={Text=function(s)return s end}}
unpack=unpack or table.unpack
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DR",ns)
local function Frame(w,h,parent,kind)
    local f={width=w or 300,height=h or 100,scale=1,points={},shown=true,level=5,alpha=1,color={1,1,1,1},parent=parent,kind=kind or "Frame",regions={}}
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetScale() return self.scale end
    function f:SetScale(s) self.scale=s end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i) return unpack(self.points[i]) end
    function f:ClearAllPoints() self.points={} end
    function f:SetPoint(...) self.points[#self.points+1]={...} end
    function f:SetAllPoints(p) if p then self.width,self.height=p:GetWidth(),p:GetHeight() end end
    function f:SetSize(x,y) self.width,self.height=x,y end
    function f:SetWidth(x) self.width=x end
    function f:SetHeight(x) self.height=x end
    function f:SetFrameLevel(v) self.level=v end
    function f:GetFrameLevel() return self.level end
    function f:SetFrameStrata() end
    function f:EnableMouse() end
    function f:Hide() self.shown=false end
    function f:Show() self.shown=true end
    function f:SetShown(v) self.shown=v end
    function f:IsShown() return self.shown end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha=a end
    function f:GetVertexColor() return unpack(self.color) end
    function f:SetVertexColor(...) self.color={...} end
    function f:GetRegions() return unpack(self.regions) end
    function f:GetObjectType() return self.kind end
    function f:SetAtlas(v) self.atlas=v end
    function f:GetAtlas() return self.atlas end
    function f:SetUnit(unit) self.modelUnit=unit;self.modelID=123 end
    function f:ClearModel() self.modelUnit=nil;self.modelID=nil end
    function f:GetModelFileID() return self.modelID end
    function f:SetCamera() end
    function f:SetPortraitZoom() end
    function f:SetCamDistanceScale() end
    function f:SetFacing() end
    function f:SetTexture(v) self.texture=v end
    function f:SetTexCoord() end
    function f:SetDesaturated(v) self.desat=v end
    function f:SetColorTexture() end
    function f:SetStatusBarTexture() end
    function f:SetStatusBarColor() end
    function f:SetMinMaxValues() end
    function f:SetValue(v) self.value=v end
    function f:SetText(v) self.text=v end
    function f:SetJustifyH(v) self.justify=v end
    function f:GetJustifyH() return self.justify or "CENTER" end
    function f:RegisterEvent(e) events[e]=self end
    function f:UnregisterEvent(e) if events[e]==self then events[e]=nil end end
    function f:SetScript(e,fn) self[e]=fn end
    function f:GetScript(e) return self[e] end
    function f:HookScript(e,fn) self[e]=fn end
    function f:CreateTexture()
        local t=Frame(nil,nil,self,"Texture");self.regions[#self.regions+1]=t;return t
    end
    frames[#frames+1]=f
    return f
end
ns.Style.Text=function(parent,value)
    local f=Frame(nil,nil,parent,"FontString");f.text=value;parent.regions[#parent.regions+1]=f;return f
end
CreateFrame=function(kind,_,parent) return Frame(nil,nil,parent,kind) end
-- Exercise the actual account preference owner, not a second mock setting.
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DR",ns)
local Settings=ns.Settings
assert(Settings.Get("spectatorCardScale")==.72)
assert(Settings.GetDefault("spectatorCardScale")==.72)
assert(Settings.Get("spectatorBroadcastEnabled")==true)
assert(Settings.Get("spectatorIntroEnabled")==true)
local active,combat=false,false
C_Commentator={IsSpectating=function() return active end}
C_Spell={GetSpellTexture=function(id) return id end}
IsWargame=function() return active end
InCombatLockdown=function() return combat end
hooksecurefunc=function(obj,key,fn)
    local original=obj[key];obj[key]=function(...) original(...);fn(...) end
end
assert(loadfile("addon/DuelsReimagined/UI/SpectatorBroadcast.lua"))("DR",ns)
local V=assert(ns.SpectatorBroadcast)
for _,size in ipairs({{1365,768},{1920,1080},{3440,1440},{800,600},{2560,720}}) do
    for n=1,5 do
        local g=assert(V.Geometry(size[1],size[2],n))
        assert(g.pitch>=g.rowExtent and g.top+(n-1)*g.pitch+g.rowExtent<=size[2]*.90+.001)
        assert(g.scale*377<=size[1]*.225+.001)
        local extra=assert(V.Geometry(size[1],size[2],n,true))
        assert(extra.pitch>=extra.rowExtent and extra.top+(n-1)*extra.pitch+extra.rowExtent<=size[2]*.90+.001)
        assert(g.score*590<=size[1]*.49+.001)
    end
end
assert(not V.Geometry(100,100,5) and not V.Geometry(1920,1080,6))
local spread=assert(V.Geometry(1648,928,5))
assert(Settings.Get("spectatorCardSpacing")==1)
assert(math.abs(spread.top+4*spread.pitch+spread.rowExtent-928*.90)<.001)
Settings.Set("spectatorCardSpacing",0)
local tight=assert(V.Geometry(1648,928,5))
assert(tight.pitch==tight.rowExtent and tight.pitch<spread.pitch)
assert(tight.scale==spread.scale and tight.score==spread.score and tight.scoreTop==spread.scoreTop)
Settings.Set("spectatorCardSpacing",.5)
local middle=assert(V.Geometry(1648,928,5))
assert(math.abs(middle.pitch-(tight.pitch+spread.pitch)/2)<.001)
Settings.Set("spectatorCardSpacing",math.huge)
assert(Settings.Get("spectatorCardSpacing")==.5)
Settings.Set("spectatorCardSpacing",-1)
assert(Settings.Get("spectatorCardSpacing")==0)
Settings.Set("spectatorCardSpacing",2)
assert(Settings.Get("spectatorCardSpacing")==1)
Settings.Reset("spectatorCardSpacing")
assert(not Settings.IsModified("spectatorCardSpacing"))
local baseline=assert(V.Geometry(1648,928,5))
assert(Settings.Get("spectatorScoreScale")==1)
Settings.Set("spectatorScoreScale",.6)
local smaller=assert(V.Geometry(1648,928,5))
assert(math.abs(smaller.score/baseline.score-.6)<.00001)
assert(smaller.scale==baseline.scale and smaller.pitch==baseline.pitch and smaller.top==baseline.top)
Settings.Set("spectatorScoreScale",.1)
assert(Settings.Get("spectatorScoreScale")==.6)
Settings.Set("spectatorScoreScale",math.huge)
assert(Settings.Get("spectatorScoreScale")==.6)
Settings.Set("spectatorScoreScale",2)
assert(Settings.Get("spectatorScoreScale")==1)
Settings.Reset("spectatorScoreScale")
for _,size in ipairs({{800,600},{1648,928},{3440,1440}}) do
    for n=1,5 do
        for _,scale in ipairs({.60,.72,1}) do
            Settings.Set("spectatorCardScale",scale)
            for _,spacing in ipairs({0,.5,1}) do
                Settings.Set("spectatorCardSpacing",spacing)
                for _,extra in ipairs({false,true}) do
                    local g=assert(V.Geometry(size[1],size[2],n,extra))
                    assert(g.pitch>=g.rowExtent and g.top+(n-1)*g.pitch+g.rowExtent<=size[2]*.90+.001)
                end
            end
        end
    end
end
Settings.Reset("spectatorCardScale");Settings.Reset("spectatorCardSpacing")
local compact=assert(V.Geometry(1648,928,5))
Settings.Set("spectatorCardScale",1)
local full=assert(V.Geometry(1648,928,5))
assert(math.abs(compact.scale/full.scale-.72)<.00001)
assert(compact.score==full.score and compact.scoreTop==full.scoreTop)
assert(compact.margin<=1648*.019 and compact.scale*377<=1648*.162+.001)
Settings.Set("spectatorCardScale",.01)
assert(Settings.Get("spectatorCardScale")==.6)
Settings.Set("spectatorCardScale",math.huge)
assert(Settings.Get("spectatorCardScale")==.6)
Settings.Set("spectatorCardScale",1.9)
assert(Settings.Get("spectatorCardScale")==1)
assert(Settings.IsModified("spectatorCardScale"))
Settings.Reset("spectatorCardScale")
assert(Settings.Get("spectatorCardScale")==.72 and not Settings.IsModified("spectatorCardScale"))
local function Row(token)
    local f=Frame();f.Bars=Frame();f.Bars.Overlay=Frame();f.Circle=Frame()
    f.Circle.TrimOverlay=Frame()
    f.Bars.HealthBar=Frame(161,23);f.Bars.PowerBar=Frame(161,13)
    f.Bars.HealthBar:SetPoint("TOPLEFT",f.Bars,"TOPLEFT",56,-21)
    f.DefensiveSpellTray=Frame(148,36);f.DefensiveSpellTray:SetPoint("TOPLEFT",f,"TOPLEFT",132,-105)
    f.RacialAbilityTracker=Frame(42,42);f.RacialAbilityTracker:SetPoint("CENTER",f.Circle,"BOTTOMLEFT",30,21)
    f.CCRemover=Frame(42,42);f.CCRemover:SetPoint("CENTER",f.Circle,"BOTTOMRIGHT",-30,21)
    f.Name=Frame();f.Name:SetPoint("TOPLEFT",f,"TOPLEFT",12,-4)
    f.unitToken=token;return f
end
local root=Frame(1365,768)
local score=Frame(500,50);score.Bar=Frame();score.ScoreLeft=Frame();score.ScoreRight=Frame();score.Clock=Frame()
score.Team1Name=Frame(200,40);score.Team1Name:SetJustifyH("LEFT")
score.Team2Name=Frame(200,40);score.Team2Name:SetJustifyH("RIGHT")
score.Dampener=Frame();score.Dampener.Background=Frame()
score.Team1Name:SetPoint("LEFT",score.Bar,"LEFT",10,0)
score.Team2Name:SetPoint("RIGHT",score.Bar,"RIGHT",-10,0)
score.ScoreLeft:SetPoint("RIGHT",score.Bar,"LEFT",10,0)
root.Scoreboard=score;root.unitFrames={{Row("a"),Row("b")},{Row("c"),Row("d")}}
local a,b=root.unitFrames[1][1],root.unitFrames[1][2]
for _,team in ipairs(root.unitFrames) do for i,f in ipairs(team) do f:SetPoint("TOPLEFT",root,"TOPLEFT",20,-25-i*230) end end
score:SetPoint("TOP",root,"TOP",0,-10)
function root:ClearUnitFrames()
    for _,team in ipairs(self.unitFrames) do for _,row in ipairs(team) do row:ClearAllPoints() end end
    self.unitFrames={{},{}}
end
function root:InitUnitFrames() end
function root:Shutdown() self:ClearUnitFrames();self.Scoreboard:Hide() end
Commentator=root
local d=events.PLAYER_ENTERING_WORLD
d.OnEvent(d,"PLAYER_ENTERING_WORLD")
assert(score.Bar.alpha==1 and a.scale==1,"ordinary world untouched")
active=true;d.OnEvent(d,"COMMENTATOR_ENTER_WORLD")
assert(score.Bar.alpha==0 and a.scale<1 and a.points[1][2]==root)
assert(score.Dampener.Background.alpha==0 and score.Team1Name.justify=="CENTER")
assert(score.Team1Name.width==174 and score.ScoreLeft.points[1][4]==-244)
assert(a.Bars.Overlay.alpha==0 and a.Circle.TrimOverlay.alpha==0)
assert(a.Name.points[1][2]==a.Bars.HealthBar and a.Name.justify=="LEFT")
assert(a.Bars.HealthBar.width==141 and a.Bars.HealthBar.height==13)
assert(a.Bars.HealthBar.points[1][2]==a and a.Bars.PowerBar.points[1][2]==a)
assert(a.DefensiveSpellTray.points[1][2]==a and math.abs(a.DefensiveSpellTray.points[1][5]*1.10+77)<.001)
assert(a.RacialAbilityTracker.points[1][2]==a and math.abs(a.RacialAbilityTracker.points[1][4]*.95-331)<.001)
assert(a.CCRemover.points[1][2]==a and math.abs(a.CCRemover.points[1][4]*.95-286)<.001)
assert(a.CCRemover.points[1][5]==a.RacialAbilityTracker.points[1][5])
assert(a.RacialAbilityTracker.scale==.95 and a.DefensiveSpellTray.scale==1.10)
assert(a.Circle.points[1][2]==a and a.Circle.points[1][4]==61)
assert(root.unitFrames[2][1].Bars.HealthBar.points[1][1]=="TOPRIGHT")
assert(a.unitToken=="a" and b.unitToken=="b")
local compactScale,scoreScale=a.scale,score.scale
local spreadY=b.points[1][5]
Settings.Set("spectatorScoreScale",.6)
assert(math.abs(score.scale/scoreScale-.6)<.00001 and a.scale==compactScale and b.points[1][5]==spreadY)
Settings.Reset("spectatorScoreScale")
assert(score.scale==scoreScale)
Settings.Set("spectatorCardSpacing",0)
assert(b.points[1][5]>spreadY and a.scale==compactScale and score.scale==scoreScale)
Settings.Reset("spectatorCardSpacing")
assert(math.abs(b.points[1][5]-spreadY)<.001)
Settings.Set("spectatorCardScale",1)
assert(a.scale>compactScale and score.scale==scoreScale)
Settings.Reset("spectatorCardScale")
assert(math.abs(a.scale-compactScale)<.00001 and score.scale==scoreScale)
Settings.Set("spectatorBroadcastEnabled",false)
assert(score.Bar.alpha==1 and a.scale==1 and V.GetStatus()=="disabled")
assert(a.Bars.Overlay.alpha==1 and a.Circle.TrimOverlay.alpha==1)
root.OnSizeChanged(root)
assert(score.Bar.alpha==1 and a.scale==1)
Settings.Reset("spectatorBroadcastEnabled")
assert(score.Bar.alpha==0 and a.scale==compactScale)
local oldScale=a.scale
root.width,root.height=1920,1080;root.OnSizeChanged(root)
assert(a.scale~=oldScale,"responsive reflow")
-- Native overflow is fitted, never truncated. Add a native offensive
-- tray after activation and check the same row's geometry.
a.DefensiveSpellTray:SetWidth(296)
a.OffensiveSpellTray=Frame(148,36)
a.OffensiveSpellTray:SetPoint("TOPLEFT",a.DefensiveSpellTray,"BOTTOMLEFT",0,0)
root.OnSizeChanged(root)
assert(a.DefensiveSpellTray.scale<1.10 and a.DefensiveSpellTray.scale*296<=238+.001)
assert(a.OffensiveSpellTray.points[1][2]==a and math.abs(a.OffensiveSpellTray.points[1][5]*a.OffensiveSpellTray.scale+120)<.001)
assert(a.OffensiveSpellTray.scale==1.10)
-- Dropping a roster row without clearing the entire native pool restores it.
root.unitFrames[1]={a};root:InitUnitFrames()
assert(b.scale==1 and b.Bars.Overlay.alpha==1 and V.GetDiagnosticResources().activeRows==3)
root.unitFrames[1]={a,b};root:InitUnitFrames()
root:ClearUnitFrames()
assert(a.scale==1 and #a.points==0 and a.Bars.Overlay.alpha==1 and a.Circle.TrimOverlay.alpha==1,"pool release restores style without resurrecting anchors")
assert(a.Name.points[1][2]==a and a.Name.points[1][4]==12,"native child name anchor restored before pool reuse")
assert(a.Bars.HealthBar.width==161 and a.Bars.HealthBar.height==23 and a.Bars.HealthBar.points[1][2]==a.Bars)
assert(a.DefensiveSpellTray.points[1][5]==-105 and a.RacialAbilityTracker.points[1][2]==a.Circle)
assert(a.CCRemover.points[1][2]==a.Circle and a.CCRemover.scale==1 and a.RacialAbilityTracker.scale==1 and a.DefensiveSpellTray.scale==1)
assert(a.OffensiveSpellTray.scale==1 and a.OffensiveSpellTray.points[1][2]==a.DefensiveSpellTray)
a.unitToken="new";root.unitFrames={{a},{b}}
a:SetPoint("TOPLEFT",root,"TOPLEFT",20,-25)
b:SetPoint("TOPRIGHT",root,"TOPRIGHT",-20,-25)
root:InitUnitFrames()
assert(a.unitToken=="new" and a.points[1][1]=="TOPLEFT" and b.points[1][1]=="TOPRIGHT")
active=false;d.OnEvent(d,"PLAYER_ENTERING_WORLD")
assert(score.Bar.alpha==1 and a.scale==1 and b.scale==1 and a.points[1][4]==20)
assert(score.Dampener.Background.alpha==1 and score.Team1Name.justify=="LEFT")
assert(score.Team1Name.width==200 and score.ScoreLeft.points[1][4]==10)
active=true;root.unitFrames={{a},{{unitToken="bad"}}}
root:InitUnitFrames()
assert(score.Bar.alpha==1 and V.GetStatus()=="presentation_error","incompatible native frame falls back")
active=false;d.OnEvent(d,"PLAYER_ENTERING_WORLD")
-- Separate preview stand-ins, same layout and decoration.
UIParent=Frame(1365,768);ns.WarGames={InArena=function()return false end}
ns.DuelDetection={GetSnapshot=function()return {state="idle"} end}
-- Actual countdown callback contract; no native spectator event delivery claim.
Enum={StartTimerType={PvPBeginTimer=0,PlayerCountdown=2}}
local now=100
GetTime=function()return now end
UnitExists=function(unit)return unit=="player" or unit=="a" or unit=="b" end
UnitIsVisible=UnitExists
UnitGUID=function(unit)return UnitExists(unit) and "mock-"..unit or nil end
C_Secrets={ShouldUnitIdentityBeSecret=function()return false end}
StartTimer_SetTexNumbers=function()end
FreeTimerTrackerTimer=function(timer)timer.isFree=true;timer.type=nil end
assert(loadfile("addon/DuelsReimagined/UI/SpectatorIntro.lua"))("DR",ns)
local I=assert(ns.SpectatorIntro)
local introDriver=events.STOP_TIMER_OF_TYPE
assert(not I.IsActive())
assert(loadfile("addon/DuelsReimagined/UI/SpectatorPreview.lua"))("DR",ns)
local P=assert(ns.SpectatorPreview)
assert(not P.Start(6))
combat=true;assert(not P.Start(5));combat=false
assert(P.Start(5) and P.IsActive())
local rehearsal=events.DUEL_REQUESTED
assert(rehearsal and rehearsal.OnUpdate)
local function Rows()
    local n=0
    for _,f in ipairs(frames) do if f.previewID and f.shown then n=n+1 end end
    return n
end
assert(Rows()==10 and I.IsActive())
local previewRow
for _,f in ipairs(frames) do if f.previewID=="preview:1:1" then previewRow=f end end
local previewScale=assert(previewRow).scale
assert(previewRow.alpha==0,"intro masks duplicate preview cards")
local modelCount=0
for _,f in ipairs(frames) do if f.kind=="PlayerModel" and f.modelUnit=="player" then modelCount=modelCount+1 end end
assert(modelCount==10,"ten pooled model stand-ins")
local previewLast
for _,f in ipairs(frames) do if f.previewID=="preview:1:5" then previewLast=f end end
local lastY=assert(previewLast).points[1][5]
Settings.Set("spectatorCardSpacing",0)
assert(P.IsActive() and previewLast.points[1][5]>lastY and previewRow.scale==previewScale)
Settings.Reset("spectatorCardSpacing")
assert(math.abs(previewLast.points[1][5]-lastY)<.001)
Settings.Set("spectatorCardScale",1)
assert(P.IsActive() and previewRow.scale>previewScale and Rows()==10)
Settings.Reset("spectatorCardScale")
assert(math.abs(previewRow.scale-previewScale)<.00001 and P.IsActive())
rehearsal.OnUpdate(rehearsal,6)
assert(I.IsActive())
rehearsal.OnUpdate(rehearsal,3)
assert(not I.IsActive(),"introduction hides at one second")
assert(previewRow.alpha==1,"card opacity restored")
for _,f in ipairs(frames) do if f.kind=="PlayerModel" then assert(not f.modelUnit and not f.shown,"models cleared") end end
assert(P.TogglePause());rehearsal.OnUpdate(rehearsal,1);assert(P.TogglePause())
assert(P.Start(1) and Rows()==2 and I.IsActive())
assert(P.Start(3) and Rows()==6 and I.IsActive())
rehearsal.OnEvent(rehearsal,"DUEL_REQUESTED")
assert(not P.IsActive() and not rehearsal.OnUpdate and not I.IsActive(),"preview cleanup")
assert(P.Start(5))
Settings.Set("spectatorBroadcastEnabled",false)
assert(not P.IsActive() and not rehearsal.OnUpdate and not P.Start(5))
Settings.Reset("spectatorBroadcastEnabled")
assert(P.Start(5));P.StopOptions();assert(P.IsActive(),"manual rehearsal not owned by Options")
P.Stop();assert(not P.IsActive())
assert(P.ShowOptions() and P.IsActive() and Rows()==10 and not I.IsActive())
assert(not rehearsal.OnUpdate,"settings snapshot does not poll")
local settingsScore
for _,f in ipairs(frames) do if f.parent==rehearsal and f.Bar and f.Clock then settingsScore=f end end
local orig=assert(settingsScore).scale
Settings.Set("spectatorScoreScale",.6)
assert(math.abs(settingsScore.scale/orig-.6)<.00001 and P.IsActive())
Settings.Reset("spectatorScoreScale")
assert(P.ShowOptions() and not rehearsal.OnUpdate)
P.StopOptions();assert(not P.IsActive())
combat=true;assert(not P.ShowOptions());combat=false
assert(P.ShowOptions())
rehearsal.OnEvent(rehearsal,"PLAYER_REGEN_DISABLED")
assert(not P.IsActive())
assert(P.ShowOptions())
Settings.Set("spectatorBroadcastEnabled",false)
assert(not P.IsActive() and not P.ShowOptions())
Settings.Reset("spectatorBroadcastEnabled")
-- Reuse the actual native adapter mock after a clean world transition.
P.Stop()
active=false;d.OnEvent(d,"PLAYER_ENTERING_WORLD")
root.unitFrames={{a},{b}}
a.unitToken,b.unitToken="a","b"
a.GetPlayerName=function()return "First" end
b.GetPlayerName=function()return "Second" end
a.Circle.ClassIcon=Frame();a.Circle.ClassIcon:SetAtlas("classicon-mage")
b.Circle.ClassIcon=Frame();b.Circle.ClassIcon:SetAtlas("classicon-warrior")
score.GetTeamName=function(_,side)return side==1 and "One" or "Two" end
root.state="prematch";active=true;root:InitUnitFrames()
assert(V.GetStatus()=="styled_unverified")
local timer=Frame();timer.type=0;timer.isFree=false;timer.time=11
StartTimer_SetTexNumbers(timer);assert(not I.IsActive())
timer.time=10;StartTimer_SetTexNumbers(timer);assert(I.IsActive())
assert(a.alpha==0 and b.alpha==0,"native rows masked without hiding")
local loaded=0
for _,f in ipairs(frames) do if f.kind=="PlayerModel" and f.modelUnit then loaded=loaded+1 end end
assert(loaded==2)
assert(I.GetDiagnosticResources().driver,"live countdown owns one guard")
timer.time=2;StartTimer_SetTexNumbers(timer);assert(I.IsActive())
timer.time=1;StartTimer_SetTexNumbers(timer);assert(not I.IsActive())
assert(not I.GetDiagnosticResources().driver,"live countdown releases guard")
assert(a.alpha==1 and b.alpha==1)
C_Secrets.ShouldUnitIdentityBeSecret=function()return true end
timer.time=10;StartTimer_SetTexNumbers(timer);assert(I.IsActive())
for _,f in ipairs(frames) do if f.kind=="PlayerModel" then assert(not f.modelUnit,"restricted model falls back") end end
I.Hide();C_Secrets.ShouldUnitIdentityBeSecret=function()return false end
timer.type=2;timer.time=10;StartTimer_SetTexNumbers(timer);assert(not I.IsActive())
timer.type=0;StartTimer_SetTexNumbers(timer);assert(I.IsActive())
FreeTimerTrackerTimer(timer);assert(not I.IsActive())
timer.type=0;timer.isFree=false;timer.time=10;StartTimer_SetTexNumbers(timer);assert(I.IsActive())
introDriver.OnEvent(introDriver,"PVP_MATCH_ACTIVE");assert(not I.IsActive())
root.state="observing";StartTimer_SetTexNumbers(timer);assert(not I.IsActive())
root.state="prematch";Settings.Set("spectatorIntroEnabled",false)
StartTimer_SetTexNumbers(timer);assert(not I.IsActive())
Settings.Reset("spectatorIntroEnabled")
StartTimer_SetTexNumbers(timer);assert(I.IsActive())
Settings.Set("spectatorBroadcastEnabled",false);assert(not I.IsActive())
Settings.Reset("spectatorBroadcastEnabled")
active=false;d.OnEvent(d,"PLAYER_ENTERING_WORLD")
-- Real shared Motion owner: verify finite tweens, distinct slide/pop,
-- reduced-motion behavior, and cleanup, rather than only a mocked fade.
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DR",ns)
local motionDriver=frames[#frames]
assert(P.Start(5) and I.IsActive())
local stageModel
for _,f in ipairs(frames) do
    if f.kind=="PlayerModel" and f.modelUnit=="player" then stageModel=f;break end
end
assert(stageModel)
local slot=stageModel.parent
assert(slot.scale==.95 and slot.alpha==0 and stageModel.alpha==0)
assert(slot.width==134 and slot.height==345,"source-coordinate roster slot")
local sourceScene=false
for _,f in ipairs(frames) do
    if f.kind=="Texture" and type(f.texture)=="string" and f.texture:find("SpectatorIntroScene.png",1,true) then sourceScene=true end
end
assert(sourceScene,"separate environment texture is present")
assert(ns.Motion.GetRuntimeState().active==3 and motionDriver.OnUpdate)
local initialX=slot.parent.points[1][4]
motionDriver.OnUpdate(motionDriver,.55)
assert(slot.parent.points[1][4]~=initialX)
motionDriver.OnUpdate(motionDriver,.55)
assert(slot.scale==1 and slot.alpha==1 and stageModel.alpha==1)
assert(ns.Motion.GetRuntimeState().active==1,"only visible ambient loop remains")
rehearsal.OnUpdate(rehearsal,9)
assert(I.IsActive(),"exit is animated")
motionDriver.OnUpdate(motionDriver,.24)
assert(not I.IsActive() and not motionDriver.OnUpdate and ns.Motion.GetRuntimeState().active==0)
assert(not stageModel.modelUnit and not stageModel.shown)
assert(previewRow.alpha==1)
P.Stop()
Settings.Set("reduceMotion",true)
assert(P.Start(5) and I.IsActive())
assert(ns.Motion.GetRuntimeState().active==0 and slot.scale==1 and slot.alpha==1)
P.Stop()
assert(not I.IsActive() and not motionDriver.OnUpdate)
Settings.Reset("reduceMotion")
-- Forever rehearsal only: no native commentator driver or timer hooks.
ns.Client.IsRetail=function() return false end
active=true
local originalNativeDriver=events.COMMENTATOR_ENTER_WORLD
local originalNumbers=StartTimer_SetTexNumbers
assert(loadfile("addon/DuelsReimagined/UI/SpectatorBroadcast.lua"))("DR",ns)
assert(not ns.SpectatorBroadcast.IsLive())
assert(events.COMMENTATOR_ENTER_WORLD==originalNativeDriver)
assert(loadfile("addon/DuelsReimagined/UI/SpectatorIntro.lua"))("DR",ns)
assert(StartTimer_SetTexNumbers==originalNumbers)
C_Spell=nil
GetSpellTexture=function(id) return id end
CLASS_ICON_TCOORDS={MAGE={0,.25,0,.25},PALADIN={.25,.5,0,.25}}
assert(loadfile("addon/DuelsReimagined/UI/SpectatorPreview.lua"))("DR",ns)
local forever=ns.SpectatorPreview
assert(not forever.ShowOptions(),"Retail-only options preview")
assert(forever.Start(1) and ns.SpectatorIntro.IsActive())
forever.Stop()
assert(not forever.IsActive() and not ns.SpectatorIntro.IsActive())
assert(ns.Motion.GetRuntimeState().active==0)
assert(not events.DUEL_REQUESTED,"hidden preview removes event subscription")
assert(forever.GetDiagnosticResources().activeRows==0 and not forever.GetDiagnosticResources().driver)
assert(ns.SpectatorIntro.GetDiagnosticResources().activeModels==0 and ns.SpectatorIntro.GetDiagnosticResources().maskedRows==0)
print("Spectator mock geometry, pooling, identity, fallback, preview, countdown, cinematic motion and Forever rehearsal lifecycle: PASS")
