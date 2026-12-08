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
        assert(g.top+n*g.pitch<=size[2]*.84+.001)
        assert(g.scale*377<=size[1]*.225+.001)
        local extra=assert(V.Geometry(size[1],size[2],n,true))
        assert(extra.top+n*extra.pitch<=size[2]*.81+.001)
        assert(g.score*590<=size[1]*.49+.001)
    end
end
assert(not V.Geometry(100,100,5) and not V.Geometry(1920,1080,6))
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
assert(Rows()==10)
local previewRow
for _,f in ipairs(frames) do if f.previewID=="preview:1:1" then previewRow=f end end
local previewScale=assert(previewRow).scale
Settings.Set("spectatorCardScale",1)
assert(P.IsActive() and previewRow.scale>previewScale and Rows()==10)
Settings.Reset("spectatorCardScale")
assert(math.abs(previewRow.scale-previewScale)<.00001 and P.IsActive())
rehearsal.OnUpdate(rehearsal,6)
assert(P.TogglePause());rehearsal.OnUpdate(rehearsal,1);assert(P.TogglePause())
assert(P.Start(1) and Rows()==2)
assert(P.Start(3) and Rows()==6)
rehearsal.OnEvent(rehearsal,"DUEL_REQUESTED")
assert(not P.IsActive() and not rehearsal.OnUpdate,"preview cleanup")
assert(P.Start(5))
Settings.Set("spectatorBroadcastEnabled",false)
assert(not P.IsActive() and not rehearsal.OnUpdate and not P.Start(5))
Settings.Reset("spectatorBroadcastEnabled")
assert(P.Start(5));P.Stop();assert(not P.IsActive())
print("Spectator mock geometry, pooling, identity, fallback and preview lifecycle: PASS")
