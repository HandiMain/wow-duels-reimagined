-- Real Motion driver and surface controller; only client frames are mocked.
local function Frame()
    local f={shown=false,scripts={},w=200,h=100,cx=100,cy=50,scale=2}
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    function f:RegisterEvent(k)self.events=self.events or {};self.events[k]=true end
    function f:UnregisterEvent(k)self.events[k]=nil end
    function f:HookScript(k,v)
        local old=self.scripts[k]
        self.scripts[k]=function(...)if old then old(...)end;v(...)end
    end
    function f:Fire(k)if self.scripts[k]then self.scripts[k](self)end end
    function f:Show()self.shown=true;self:Fire("OnShow")end
    function f:Hide()self.shown=false;self:Fire("OnHide")end
    function f:IsVisible()return self.shown end
    function f:IsMouseOver()return self.hovered==true end
    function f:GetCenter()return self.cx,self.cy end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:GetEffectiveScale()return self.scale end
    function f:EnableMouseMotion(v)self.motionOnly=v end
    return f
end
local frames={}
CreateFrame=function()local f=Frame();frames[#frames+1]=f;return f end
local reduced,combat=false,false
InCombatLockdown=function()return combat end
GetCursorPosition=function()error('Stationary lighting must not read cursor coordinates')end
local ns={Settings={Get=function(k)assert(k=="reduceMotion");return reduced end}}
local root="addon/DuelsReimagined/UI/"
assert(loadfile(root.."Motion.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."LivingSurfaces.lua"))("DuelsReimagined",ns)
local M,L=ns.Motion,ns.LivingSurfaces
local driver=frames[1]
local function Step(n)
    for i=1,n do
        local fn=driver:GetScript("OnUpdate")
        if fn then fn(driver,1/30)end
    end
end
local f=Frame()
local writes,last=0,nil
local function Paint(p,h,zone)
    assert(p>=0 and p<=1 and h>=0 and h<=1)
    writes=writes+1;last={p,h,zone}
end
local d=L.Attach(f,Paint,{motionOnly=true,duration=.6})
assert(f.motionOnly and #frames==1 and not d.IsActive())
f:Show();assert(d.IsActive() and M.GetRuntimeState().active==1)
Step(40);assert(not d.IsActive() and not M.GetRuntimeState().driver and last[1]==1)
f.hovered=true;f:Fire("OnEnter")
Step(60);assert(last[2]>.99 and last[3]==true)
assert(not d.IsActive() and not M.GetRuntimeState().driver and L.GetDiagnosticResources().settled==1,"settled hover sleeps")
local before=writes;Step(100);assert(writes==before,"settled hover rewrites lighting")
local button=Frame();d.HookInput(button,1)
button.hovered=true;button:Fire("OnEnter");Step(5);assert(last[3]==1)
button.hovered=false;button:Fire("OnLeave");Step(5);assert(last[3]==true)
f.hovered=false;f:Fire("OnLeave");Step(60)
assert(not d.IsActive() and not M.GetRuntimeState().driver and last[2]==0 and last[3]==nil)
f.hovered=true;f:Fire("OnEnter");Step(60)
reduced=true;L.Refresh();assert(not d.IsActive() and last[2]==0 and last[1]==1 and not M.GetRuntimeState().driver)
f:Fire("OnEnter");assert(not d.IsActive())
reduced=false;f:Fire("OnEnter");Step(5);combat=true;Step(1)
assert(not d.IsActive() and last[2]==0 and not M.GetRuntimeState().driver)
combat=false;f:Fire("OnEnter");Step(5);f:Hide()
assert(not d.IsActive() and last[2]==0 and not M.GetRuntimeState().driver)
f.hovered=false
-- Independent surfaces share one driver; one hiding must not stop another.
local f2=Frame();local d2=L.Attach(f2,function()end,{interactive=false})
f:Show();f2:Show();assert(M.GetRuntimeState().active==2 and #frames==2)
f:Hide();assert(not d.IsActive() and d2.IsActive() and M.GetRuntimeState().active==1)
Step(40);assert(not d2.IsActive() and not M.GetRuntimeState().driver)
for i=1,5 do f:Show();f:Hide()end
assert(#frames==2 and M.GetRuntimeState().active==0 and L.GetDiagnosticResources().subscriptions==0)
f:Show();f.hovered=true;f:Fire("OnEnter");Step(60)
assert(L.GetDiagnosticResources().settled==1 and not M.GetRuntimeState().driver)
combat=true;frames[2]:Fire("OnEvent")
assert(last[2]==0 and L.GetDiagnosticResources().settled==0 and L.GetDiagnosticResources().subscriptions==0)
combat=false;f:Hide()
print("Living Surfaces: PASS (one driver, fixed lighting, hover zones, stationary writes, settling, combat, reduced motion, hidden cleanup)")
