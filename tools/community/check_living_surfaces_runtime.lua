-- Real Motion driver and surface controller; only client frames are mocked.
local function Frame()
    local f={shown=false,scripts={},w=200,h=100,cx=100,cy=50,scale=2}
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    function f:HookScript(k,v)
        local old=self.scripts[k]
        self.scripts[k]=function(...)if old then old(...)end;v(...)end
    end
    function f:Fire(k)if self.scripts[k]then self.scripts[k](self)end end
    function f:Show()self.shown=true;self:Fire("OnShow")end
    function f:Hide()self.shown=false;self:Fire("OnHide")end
    function f:IsVisible()return self.shown end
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
local cx,cy=1000,1000
InCombatLockdown=function()return combat end
GetCursorPosition=function()return cx,cy end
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
local function Paint(x,y,p,h)
    assert(math.abs(x)<=1 and math.abs(y)<=1 and p>=0 and p<=1 and h>=0 and h<=1)
    writes=writes+1;last={x,y,p,h}
end
local d=L.Attach(f,Paint,{motionOnly=true,duration=.6})
assert(f.motionOnly and #frames==1 and not d.IsActive())
f:Show();assert(d.IsActive() and M.GetRuntimeState().active==1)
Step(40);assert(not d.IsActive() and not M.GetRuntimeState().driver and last[3]==1)
cx,cy=300,125;f:Fire("OnEnter")
Step(60);assert(math.abs(last[1]-.5)<.004 and math.abs(last[2]-.25)<.004 and last[4]>.99)
local before=writes;Step(100);assert(writes==before,"stationary pointer rewrites artwork")
cx,cy=120,60;Step(60);assert(last[1]<-.39 and last[2]<-.39)
cx,cy=1000,1000;f:Fire("OnLeave");Step(60)
assert(not d.IsActive() and not M.GetRuntimeState().driver and last[1]==0 and last[2]==0 and last[4]==0)
-- The scene uses actual frame scaling, not cursor screen coordinates.
f.scale=1;cx,cy=150,75;f:Fire("OnEnter");Step(60)
assert(math.abs(last[1]-.5)<.004 and math.abs(last[2]-.5)<.004)
reduced=true;Step(1);assert(not d.IsActive() and last[1]==0 and last[3]==1 and not M.GetRuntimeState().driver)
f:Fire("OnEnter");assert(not d.IsActive())
reduced=false;f:Fire("OnEnter");Step(5);combat=true;Step(1)
assert(not d.IsActive() and last[4]==0 and not M.GetRuntimeState().driver)
combat=false;f:Fire("OnEnter");Step(5);f:Hide()
assert(not d.IsActive() and last[1]==0 and not M.GetRuntimeState().driver)
-- Restricted cursor values fail closed.
local secret={}
issecretvalue=function(v)return v==secret end
cx=secret;cy=50
assert(L.Cursor(f)==nil)
issecretvalue=nil
-- Independent surfaces share one driver; one hiding must not stop another.
cx,cy=1000,1000
local f2=Frame();local d2=L.Attach(f2,function()end,{interactive=false})
f:Show();f2:Show();assert(M.GetRuntimeState().active==2 and #frames==1)
f:Hide();assert(not d.IsActive() and d2.IsActive() and M.GetRuntimeState().active==1)
Step(40);assert(not d2.IsActive() and not M.GetRuntimeState().driver)
for i=1,5 do f:Show();f:Hide()end
assert(#frames==1 and M.GetRuntimeState().active==0)
print("Living Surfaces: PASS (one driver, scaled cursor, bounded motion, stationary writes, settling, combat, reduced motion, hidden cleanup)")
