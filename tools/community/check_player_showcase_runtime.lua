-- Execute the actual character display owner with mocked WoW APIs.
local ns={Achievements={GetRequirement=function()return "Test requirement",1 end}}
assert(loadfile("addon/DuelsReimagined/Core/DuelistCollections.lua"))("DuelsReimagined",ns)
local K=ns.DuelistCollections
local frames,models={},{}
local noop=function()end
local methods={}
function methods:SetScript(key,fn) self.scripts[key]=fn end
function methods:GetScript(key) return self.scripts[key] end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:Show() self.shown=true end
function methods:Hide()
    local was=self.shown;self.shown=false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsVisible() local parent=rawget(self,"parent");return self.shown and (not parent or parent:IsVisible()) end
function methods:HookScript(key,fn)
    local old=self.scripts[key]
    self.scripts[key]=function(...) if old then old(...) end;fn(...) end
end
function methods:GetWidth()return 240 end
function methods:GetHeight()return 470 end
function methods:SetSize(w,h)self.width,self.height=w,h end
function methods:SetAtlas(name)self.atlas=name;self.texture=nil end
function methods:SetTexture(t)self.texture=t;self.atlas=nil end
function methods:GetTexture() if self.texture and self.texture~="missing" then return self.texture end end
function methods:SetAlpha(a) self.alpha=a end
function methods:GetAlpha() return rawget(self,"alpha") or 1 end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(v)self.level=v end
function methods:GetParent()return self.parent end
function methods:SetParent(p)self.parent=p end
function methods:SetTexCoord(...)self.uv={...}end
function methods:GetEffectiveScale() return 1 end
function methods:SetText(t) self.text=t end
function methods:RegisterEvent(e) self.events[e]=true end
function methods:UnregisterAllEvents() self.events={} end
function methods:SetUnit(unit)
    self.unit=unit;self.unitLoads=(rawget(self,"unitLoads") or 0)+1
    if self.scripts.OnModelLoaded then self.scripts.OnModelLoaded(self) end
end
function methods:ClearModel() self.unit=nil end
function methods:SetFacing(v) self.facing=v end
function methods:SetPortraitZoom(v) self.zoom=v end
function methods:RefreshCamera() self.cameraFits=(rawget(self,"cameraFits") or 0)+1 end
local function Frame(parent,kind)
    local f=setmetatable({parent=parent,shown=true,scripts={},events={},kind=kind},{__index=function(_,k)return methods[k] or (type(k)=="string" and k:match("^[A-Z]") and noop or nil) end})
    frames[#frames+1]=f
    if kind=="PlayerModel" then models[#models+1]=f end
    return f
end
function methods:CreateTexture()return Frame(self,"texture")end
CreateFrame=function(kind,_,parent)return Frame(parent,kind)end
local root=Frame(nil,"Frame")
ns.Style={color={body={},goldDim={},muted={}},Skin=noop,Action=function(parent,text)local f=Frame(parent,"Button");f:SetText(text);return f end,Text=function(parent,text)local f=Frame(parent,"text");f:SetText(text);return f end}
ns.Tooltips={Bind=noop}
local mode,tint,reduced=true,true,false
ns.Settings={Get=function(key)if key=="profileShowModel" then return mode elseif key=="profileFactionBackdrop" then return tint elseif key=="reduceMotion" then return reduced end end}
local combat,target,mouse,x=false,"Player-1-RIVAL",true,10
InCombatLockdown=function()return combat end
UnitGUID=function(unit)if unit=="player" then return "Player-1-ME" elseif unit=="target" then return target end end
UnitIsPlayer=function(unit)return UnitGUID(unit)~=nil end
UnitRace=function()return "Human" end
SetPortraitTexture=function(t,unit)t.texture="portrait:"..unit end
GetCursorPosition=function()return x,0 end
IsMouseButtonDown=function()return mouse end
assert(loadfile("addon/DuelsReimagined/UI/PlayerShowcase.lua"))("DuelsReimagined",ns)
local P=ns.PlayerShowcase
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
local M=ns.Motion
local driver=frames[#frames]
assert(M.GetRuntimeState().active==0 and not M.GetRuntimeState().driver)
local pane=P.Create(root)
assert(#models==0)
local identity={class="WARRIOR",faction="Alliance"}
local function Crest()
    for _,f in ipairs(frames) do
        if f.kind=="texture" and f:GetAlpha()==.14 then return f end
    end
end
local crest=Crest()
assert(crest and not crest:IsVisible())
C_Texture={GetAtlasInfo=function(name)
    if name=="talenttree-alliance-cornerlogo" then return {width=82,height=92}
    elseif name=="talenttree-horde-cornerlogo" then return {width=88,height=101} end
end}
local function Event(e,unit)
    for _,f in ipairs(frames) do
        if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,unit) end
    end
end
local function HasTexture(t)
    for _,f in ipairs(frames) do if f.texture==t and f:IsVisible() then return true end end
end
pane:Show();pane.Paint("Player-1-ME","SIMULATED",identity)
assert(#models==0 and HasTexture("Interface\\Icons\\ClassIcon_WARRIOR"))
assert(not crest:IsVisible() and HasTexture(K.ShowcaseTextureFor({id="faction"},"Alliance")))
pane.Paint("Player-1-ME","SIMULATED",{class="WARRIOR",faction="Horde"})
assert(not crest:IsVisible() and HasTexture(K.ShowcaseTextureFor({id="faction"},"Horde")))
tint=false;pane.Paint("Player-1-ME","SIMULATED",identity);assert(not crest:IsVisible() and HasTexture(K.ShowcaseTextureFor({id="bronze"})))
tint=true;C_Texture=nil
pane.Paint("Player-1-ME","SIMULATED",identity)
assert(not crest:IsVisible() and HasTexture(K.ShowcaseTextureFor({id="faction"},"Alliance")))
pane.Paint("Player-1-ME","SIMULATED",{class="WARRIOR",faction="Horde"})
assert(not crest:IsVisible() and HasTexture(K.ShowcaseTextureFor({id="faction"},"Horde")))
pane.Paint("Player-1-ME","SIMULATED",{class="WARRIOR",faction="Neutral"})
assert(not crest:IsVisible())
pane.Paint("Player-1-ME","LOCAL",identity)
assert(#models==1 and models[1].unit=="player" and models[1]:GetAlpha()==0)
local function Settle()
    for _,m in ipairs(models)do
        local tick=m.scripts.OnUpdate
        if tick then tick(m) end
    end
end
Settle()
assert(models[1]:GetAlpha()==1 and not models[1].scripts.OnUpdate)
assert(P.Race("Player-1-ME","LOCAL")=="Human" and not P.Race("Player-1-ME","SIMULATED"))
local ownLoads=models[1].unitLoads
Event("PLAYER_TARGET_CHANGED");Event("PLAYER_FOCUS_CHANGED")
assert(models[1].unitLoads==ownLoads,"unrelated target/focus cannot reload own model")
pane.Paint("Player-1-ME","SIMULATED",identity)
assert(not models[1].unit)
for _,f in ipairs(frames) do assert(not next(f.events),"simulated view releases live events") end
pane.Paint("Player-1-ME","LOCAL",identity)
assert(models[1].unit=="player");Settle()
local overlay
for _,f in ipairs(frames) do if f.scripts.OnMouseWheel then overlay=f end end
assert(overlay and overlay:IsVisible())
overlay.scripts.OnMouseDown(overlay,"LeftButton");assert(overlay.scripts.OnUpdate)
x=50;overlay.scripts.OnUpdate();assert(models[1].facing>0)
overlay.scripts.OnMouseWheel(overlay,4);assert(models[1].zoom==.4)
mouse=false;overlay.scripts.OnUpdate();assert(not overlay.scripts.OnUpdate)
local fitted,loaded,face,zoom=models[1].cameraFits,models[1].unitLoads,models[1].facing,models[1].zoom
pane.SetIdentityInset(62)
for _=1,20 do models[1].scripts.OnSizeChanged(models[1]) end
assert(models[1].cameraFits==fitted and models[1].unitLoads==loaded)
Settle()
assert(models[1].cameraFits==fitted+1 and models[1].unitLoads==loaded and models[1].facing==face and models[1].zoom==zoom)
assert(not models[1].scripts.OnUpdate,"resize fit must not poll")
pane.SetIdentityInset(0);Settle()
mode=false;pane.Paint("Player-1-ME","LOCAL",identity)
assert(models[1].unit==nil and HasTexture("portrait:player"))
mode=true;pane.Paint("Player-1-RIVAL","LOCAL",identity)
assert(models[1].unit=="target")
target="Player-1-OTHER";Event("PLAYER_TARGET_CHANGED")
assert(models[1].unit==nil and HasTexture("Interface\\Icons\\ClassIcon_WARRIOR"))
target="Player-1-RIVAL";Event("PLAYER_TARGET_CHANGED");assert(models[1].unit=="target")
combat=true;Event("PLAYER_REGEN_DISABLED");assert(models[1].unit==nil)
combat=false;Event("PLAYER_REGEN_ENABLED");assert(models[1].unit=="target")
pane:Hide()
assert(models[1].unit==nil and not overlay.scripts.OnUpdate and not models[1].scripts.OnUpdate)
for _,f in ipairs(frames) do assert(not next(f.events)) end
pane:Show();pane.Paint("Player-1-ME","LOCAL",identity);assert(#models==1 and models[1].unit=="player")
local preview=Frame(root,"Frame")
pane.Reparent(preview)
pane.Paint("Player-1-ME","LOCAL",identity,{background={id="blood",texture="scene.png"}})
assert(#models==1 and pane:GetParent()==preview and HasTexture("scene.png") and not crest:IsVisible())
pane.Reparent(root);pane.Paint("Player-1-ME","LOCAL",identity)
assert(#models==1 and not crest:IsVisible())
pane.Paint("Player-1-ME","LOCAL",identity,{effect=K.Art("effect","golden")})
assert(M.GetRuntimeState().active==1 and M.GetRuntimeState().driver)
driver.scripts.OnUpdate(driver,.25)
pane.Paint("Player-1-ME","LOCAL",identity,{effect=K.Art("effect","frostfall")})
assert(M.GetRuntimeState().active==1)
reduced=true;P.RefreshEffects();assert(M.GetRuntimeState().active==0 and not M.GetRuntimeState().driver)
reduced=false;P.RefreshEffects();assert(M.GetRuntimeState().active==1)
pane:Hide();assert(M.GetRuntimeState().active==0 and not M.GetRuntimeState().driver)
local sample=P.CreateEffectLayer(root)
sample.Paint(K.Art("effect","golden"),180,60,false,false)
assert(M.GetRuntimeState().active==0)
local strong,glow=false,false
for _,f in ipairs(frames) do
    if f:IsVisible() and f.texture then
        if f.texture:find("ProfileEffectSpark.tga",1,true) and f:GetAlpha()>.7 and f.width>=10 then strong=true end
        if f.texture:find("ProfileEffectGlow.tga",1,true) and f:GetAlpha()>.4 and f.width>=100 then glow=true end
    end
end
assert(strong and glow,"static effect sample must have visible cores and ambient glow")
sample.Paint(K.Art("effect","frostfall"),180,60,false,true)
assert(M.GetRuntimeState().active==0)
sample.Paint(K.Art("effect","none"),180,60,false,false)
assert(not sample:IsVisible())
sample.Stop()
print("Profile Effects: PASS (one loop, reduced motion, resume, hide cleanup and static tile)")
local image=Frame(root,"texture")
assert(P.PaintBackdrop(image,{id="bronze"},"Alliance",200,300)=="custom")
assert(image.texture==K.TextureFor({id="bronze"}) and image.uv[1]>0 and image.uv[2]<1 and image.uv[3]==0 and image.uv[4]==1)
assert(P.PaintBackdrop(image,{id="faction"},"Neutral",200,300)=="custom" and image.texture==K.TextureFor({id="bronze"}))
assert(P.PaintBackdrop(image,{id="bronze"},"Alliance",200,400,true)=="custom")
assert(image.texture==K.ShowcaseTextureFor({id="bronze"}) and image.uv[1]==0 and image.uv[2]==1 and image.uv[3]==0 and image.uv[4]==1)
assert(P.PaintBackdrop(image,{id="faction"},"Horde",200,400,true)=="custom" and image.texture==K.ShowcaseTextureFor({id="horde"}))
for _,id in ipairs({"alliance","black-temple","blood","bronze","celestial","coliseum","dalaran","frost","gladiator","glory","grandmaster","horde","inferno","molten-core","naxxramas","nether","shadow","sunwell","ulduar"}) do
    assert(P.PaintBackdrop(image,{id=id},"Alliance",200,400,true)=="custom")
    assert(image.texture==K.ShowcaseTextureFor({id=id}) and image.uv[1]==0 and image.uv[2]==1 and image.uv[3]==0 and image.uv[4]==1)
    assert(P.PaintBackdrop(image,{id=id},"Alliance",400,200)=="custom" and image.texture==K.TextureFor({id=id}))
end
assert(P.PaintBackdrop(image,{id="celestial",texture="custom.png"},"Alliance",200,400,true)=="custom" and image.texture=="custom.png")
assert(not P.PaintBackdropMark(image,{id="alliance"},"Horde",true) and not image:IsVisible())
local oldAtlas=C_Texture
C_Texture={GetAtlasInfo=function(name)
    if name=="spec-thumbnail-priest-shadow" then return {width=128,height=256,leftTexCoord=.25,rightTexCoord=.5,topTexCoord=.1,bottomTexCoord=.9} end
end}
assert(P.PaintBackdrop(image,{atlas="spec-thumbnail-priest-shadow"},"Alliance",200,300)=="native")
assert(image.atlas=="spec-thumbnail-priest-shadow" and image.uv[1]>=.25 and image.uv[2]<=.5 and image.uv[3]>=.1 and image.uv[4]<=.9)
assert(P.PaintBackdrop(image,{atlas="not-present",native={"missing","real-art"}},"Alliance",200,300)=="native" and image.texture=="real-art")
assert(P.PaintBackdrop(image,{native={"missing"},icon="real-icon"},"Alliance",200,300)=="alternate" and image.texture=="real-icon")
assert(P.PaintBackdropMark(image,{figure="real-figure"},"Alliance",true)==1.5 and image.texture=="real-figure")
assert(P.FactionForArt({faction="Horde"},"Alliance")=="Horde")
assert(P.FactionForArt({id="faction"},"Alliance")=="Alliance")
assert(not P.PaintBackdropMark(image,{figure="missing"},"Alliance",true) and not image:IsVisible())
C_Texture=oldAtlas
print("Duelist character display: PASS (scope, unit identity, custom and native artwork, fallback, input and hidden lifecycle)")

-- Slow model load: repeated paint must reuse the pending request, with a
-- retry on a subsequent paint after one second and immediate event invalidation.
do
    local original=methods.SetUnit
    local savedTime=GetTime
    local clock=10
    GetTime=function()return clock end
    methods.SetUnit=function(self,unit)
        self.unit=unit;self.unitLoads=(rawget(self,"unitLoads") or 0)+1
    end
    pane:Show();pane.Paint("Player-1-ME","LOCAL",identity)
    local model=models[1];local loads=model.unitLoads
    assert(model.unit=="player" and model:GetAlpha()==0)
    for _=1,100 do pane.Paint("Player-1-ME","LOCAL",identity) end
    assert(model.unitLoads==loads,"pending load must not restart on repeated paints")
    clock=11;pane.Paint("Player-1-ME","LOCAL",identity)
    assert(model.unitLoads==loads+1,"bounded retry on next paint")
    model.scripts.OnModelLoaded(model)
    assert(model:GetAlpha()==0 and model.scripts.OnUpdate)
    Settle()
    assert(model:GetAlpha()==1 and not model.scripts.OnUpdate)
    model.scripts.OnSizeChanged(model)
    assert(model.scripts.OnUpdate)
    pane:Hide();assert(not model.unit and not model.scripts.OnUpdate)
    methods.SetUnit=original;GetTime=savedTime
end
print("Player model pending-load reuse: PASS")

-- The portrait viewport is opt-in. The model is sized before SetUnit, the
-- first camera fit is deferred once, and reparenting restores legacy anchors.
do
    function methods:GetWidth()return rawget(self,"width") or 240 end
    function methods:GetHeight()return rawget(self,"height") or 470 end
    function methods:ClearAllPoints()self.anchors={} end
    function methods:SetPoint(...)
        self.anchors=rawget(self,"anchors") or {}
        self.anchors[#self.anchors+1]={...}
    end
    local personal=P.Create(root)
    personal:SetSize(398,406)
    personal.SetIdentityInset(59)
    local original=methods.SetUnit
    local binds=0
    methods.SetUnit=function(self,unit)
        binds=binds+1
        local w,h=P.ProfileViewport(personal:GetWidth(),personal:GetHeight(),59)
        assert(self.width==w and self.height==h,"initial model projection must be fitted before SetUnit")
        original(self,unit)
    end
    personal:Show();personal.Paint("Player-1-ME","LOCAL",identity)
    local model=models[#models]
    assert(binds==1 and model:GetAlpha()==0 and model.scripts.OnUpdate)
    Settle()
    assert(model:GetAlpha()==1 and not model.scripts.OnUpdate)
    local fits=model.cameraFits
    personal:SetSize(414,622)
    personal.scripts.OnSizeChanged(personal)
    local w,h=P.ProfileViewport(414,622,59)
    assert(model.width==w and model.height==h and w/h<=.70+.0001)
    Settle()
    assert(model.cameraFits==fits+1 and binds==1,"resize must refit without loading the unit again")
    methods.SetUnit=original
    personal:Hide()
    local galleryHost=Frame(root,"Frame")
    personal.Reparent(galleryHost)
    assert(#model.anchors==2 and model.anchors[1][1]=="TOPLEFT" and model.anchors[2][1]=="BOTTOMRIGHT")
    assert(model.anchors[2][5]==40,"gallery/inspection must retain previous scene inset")
    assert(not model.scripts.OnUpdate,"hidden reparent must not restart the model")
end
print("Personal model viewport: PASS (initial size, one-shot camera, resize and legacy bounds)")
