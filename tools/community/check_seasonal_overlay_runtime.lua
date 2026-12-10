-- Isolated lifecycle/geometry mock. No actual WoW rendering or animation timing asserted.
local frames,timers={},{}
local noop=function()end
local function Frame(parent)
    local f={parent=parent,shown=true,w=336,h=350,level=1,hooks={},scripts={},points={}}
    setmetatable(f,{__index=function(_,k)return type(k)=="string" and k:match("^[A-Z]") and noop or nil end})
    function f:HookScript(k,v)self.hooks[k]=v end
    function f:SetScript(k,v)assert(k~="OnUpdate","seasonal overlay must not poll");self.scripts[k]=v end
    function f:SetAllPoints(p)self.w,self.h=p:GetWidth(),p:GetHeight()end
    function f:ClearAllPoints()self.points={}end
    function f:SetPoint(_,p,_,x,y)self.points[#self.points+1]={p,x or 0,y or 0}end
    function f:GetWidth()
        if #self.points==2 then return self.points[1][1]:GetWidth()+self.points[2][2]-self.points[1][2] end
        return self.w
    end
    function f:GetHeight()
        if #self.points==2 then return self.points[1][1]:GetHeight()+self.points[1][3]-self.points[2][3] end
        return self.h
    end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:GetFrameLevel()return self.level end
    function f:SetFrameLevel(v)self.level=v end
    function f:EnableMouse(on)assert(not on,"seasonal art must never capture input")end
    function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
    function f:Show()local old=self.shown;self.shown=true;if not old and self.hooks.OnShow then self.hooks.OnShow() end end
    function f:Hide()local old=self.shown;self.shown=false;if old and self.hooks.OnHide then self.hooks.OnHide()end end
    function f:CreateTexture()return Frame(self)end
    function f:SetTexture(path)self.texture=path end
    function f:CreateAnimationGroup()
        local a={scripts={},playing=false}
        function a:CreateAnimation()return setmetatable({}, {__index=function()return noop end})end
        function a:SetScript(k,v)self.scripts[k]=v end
        function a:SetLooping()end
        function a:Play()self.playing=true end
        function a:Stop()self.playing=false end
        return a
    end
    frames[#frames+1]=f;return f
end
CreateFrame=function(_,_,parent)return Frame(parent)end
local combat=false
InCombatLockdown=function()return combat end
C_Timer={NewTimer=function(_,fn)
    local t={fn=fn};function t:Cancel()self.cancelled=true end
    timers[#timers+1]=t;return t
end}
local function Flush()
    local batch=timers;timers={}
    for _,t in ipairs(batch) do if not t.cancelled then t.fn() end end
end
local main=Frame();main:SetSize(1400,770)
local widget=Frame();widget:SetSize(336,350)
local body=Frame(main);body:SetSize(1388,650)
local header=Frame(main);header:SetSize(1388,72)
local footer=Frame(main);footer:SetSize(1388,48)
local rail=Frame(body);rail:SetSize(226,650)
local panel=Frame(body);panel:SetSize(300,120)
local folded=false
local prefs={holidayOverlay=true,holidaySnowfall=true,holidaySnowDensity="normal",holidaySnowLayer="front",reduceMotion=false}
local ns={Settings={Get=function(k)return prefs[k]end},Window={frame=main,header=header,body=body,footer=footer,rail=rail},
    Header={IsFolded=function()return false end},DuelHUD={GetRegularNotificationAnchor=function()return widget end,IsFolded=function()return folded end}}
assert(loadfile("addon/DuelsReimagined/UI/SeasonalOverlay.lua"))("DuelsReimagined",ns)
local events=frames[#frames];local O=ns.SeasonalOverlay
O.RegisterPanel(panel)
assert(O.GetDiagnosticResources().flakes==0,"no effects before login")
events.scripts.OnEvent(events,"PLAYER_LOGIN")
local first=O.GetDiagnosticResources()
assert(first.surfaces==2 and first.flakes>0 and first.flakes<=176 and first.lights==11)
-- Inspect actual decorative geometry, not only animation counts.
local function FindTexture(name)
    for _,f in ipairs(frames) do
        if type(f.texture)=="string" and f.texture:sub(-#name)==name then return f end
    end
    error("Missing texture "..name)
end
local function Near(a,b)assert(math.abs(a-b)<.001, tostring(a).." != "..tostring(b))end
local function CheckCrown()
    local l,c,r=FindTexture("MainCrownLeft.tga"),FindTexture("MainCrownCenter.tga"),FindTexture("MainCrownRight.tga")
    Near(l.w/350,c.w/140);Near(c.w/140,r.w/800)
    Near(l.points[1][2]+l.w,c.points[1][2]);Near(c.points[1][2]+c.w,r.points[1][2])
    Near(l.points[1][3],c.points[1][3]);Near(c.points[1][3],r.points[1][3])
    local base=FindTexture("WidgetGarland.tga")
    Near(base.points[1][2]+base.w*178/338,widget:GetWidth()/2)
    assert(base.points[1][3]>=46 and base.h<=83)
    local f=FindTexture("FooterGarland.tga")
    Near(f.points[1][2]+f.w*23/1250,0)
    Near(f.points[1][2]+f.w*1237/1250,footer:GetWidth())
    local snow=FindTexture("FooterSnow.tga")
    assert(snow.points[1][3]>0 and snow.w<main:GetWidth()-35)
end
CheckCrown()
local pooled=first.pooled
prefs.reduceMotion=true;O.Refresh()
local state=O.GetDiagnosticResources()
assert(state.surfaces==2 and state.flakes==0 and state.lights==0 and state.timers==0)
prefs.reduceMotion=false;O.Refresh();assert(O.GetDiagnosticResources().pooled==pooled)
prefs.holidaySnowfall=false;O.Refresh();assert(O.GetDiagnosticResources().flakes==0 and O.GetDiagnosticResources().lights==11)
prefs.holidaySnowfall=true;O.Refresh()
prefs.holidaySnowDensity="high";O.Refresh();assert(O.GetDiagnosticResources().flakes<=176)
prefs.holidaySnowLayer="behind";O.Refresh()
widget:SetSize(336,500);widget.hooks.OnSizeChanged()
widget:SetSize(336,510);widget.hooks.OnSizeChanged()
CheckCrown()
assert(O.GetDiagnosticResources().timers==1);Flush();assert(O.GetDiagnosticResources().timers==0)
folded=true;widget:SetSize(336,42);widget.hooks.OnSizeChanged();Flush()
assert(O.GetDiagnosticResources().lights==8)
widget:Hide();main:Hide();assert(O.GetDiagnosticResources().flakes==0 and O.GetDiagnosticResources().lights==0)
main:Show();assert(O.GetDiagnosticResources().timers==1)
main:Hide();Flush();assert(O.GetDiagnosticResources().timers==0 and O.GetDiagnosticResources().flakes==0)
folded=false;widget:SetSize(336,350);main:Show();widget:Show();Flush()
combat=true;events.scripts.OnEvent(events,"PLAYER_REGEN_DISABLED")
assert(O.GetDiagnosticResources().surfaces==2 and O.GetDiagnosticResources().flakes==0 and O.GetDiagnosticResources().lights==0)
combat=false;events.scripts.OnEvent(events,"PLAYER_REGEN_ENABLED")
assert(O.GetDiagnosticResources().flakes>0)
prefs.holidayOverlay=false;O.Refresh();state=O.GetDiagnosticResources()
assert(state.surfaces==0 and state.flakes==0 and state.lights==0 and state.timers==0)
print("Seasonal overlay mock: PASS (bounded pool, resize debounce, folding, visibility, combat, Reduce Motion, preferences)")
