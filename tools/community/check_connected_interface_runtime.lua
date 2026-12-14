-- Isolated lifecycle, scale and identity contract; no native visual evidence.
local ns={}
local function Frame(parent)
    local f={parent=parent,visible=true,rect={0,0,800,600},scale=1,events={},scripts={}}
    function f:GetRect()return unpack(self.rect)end
    function f:GetEffectiveScale()return self.scale end
    function f:IsVisible()return self.visible and (not self.parent or self.parent:IsVisible())end
    function f:Hide()self.visible=false end
    function f:Show()self.visible=true end
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:CreateTexture()return Frame(self)end
    for _,k in ipairs({"SetAllPoints","SetFrameStrata","EnableMouse","SetPoint","SetHeight","SetWidth",
        "SetTexture","SetBlendMode","SetColorTexture","SetVertexColor","ClearAllPoints","SetSize","SetAlpha","SetFrameLevel"})do f[k]=function()end end
    function f:GetFrameLevel()return 1 end
    return f
end
unpack=unpack or table.unpack
UIParent=Frame()
local built
CreateFrame=function(_,_,parent)local f=Frame(parent);if parent==UIParent then built=f end;return f end
local combat,inside,idle,reduced=false,false,true,false
InCombatLockdown=function()return combat end
IsInInstance=function()return inside end
ns.Client={IsSupported=function()return true end}
ns.DuelDetection={IsIdleForPresentation=function()return idle end}
ns.Settings={Get=function()return reduced end}
local tick
ns.Motion={Stop=function()tick=nil end,Value=function(_,_,_,_,fn)tick=fn end}
local timer
C_Timer={NewTimer=function(_,fn)timer={fn=fn,Cancel=function(self)self.cancelled=true end};return timer end}
local errors=0
ns.Diagnostics={Record=function()errors=errors+1 end}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/ConnectedInterface.lua"))("DuelsReimagined",ns)
local C=ns.ConnectedInterface
local src=Frame(UIParent);src.rect={100,100,50,50};src.scale=2
local source=C.CaptureSource(src);assert(source.x==200 and source.w==100)
local list=Frame(UIParent);list.rect={400,200,300,300}
local row=Frame(list);row.rect={420,240,240,100}
local icon=Frame(row);icon.rect={430,250,70,70}
local target=row
local function Resolve()return target,icon,list end
local painted=0
local function Paint()painted=painted+1 end
assert(C.Play(source,Resolve,Paint) and painted==1 and tick)
assert(C.GetDiagnosticResources().active==1 and built.events.PLAYER_REGEN_DISABLED)
tick(nil,.3);tick(nil,.7);tick(nil,1)
assert(C.GetDiagnosticResources().active==0 and not tick and not next(built.events))
assert(C.Play(nil,Resolve,Paint) and painted==1)
target=nil;C.Validate();assert(not tick and C.GetDiagnosticResources().active==0)
target=row;row.rect={390,240,240,100};assert(not C.Play(source,Resolve,Paint))
row.rect={420,240,240,100};assert(C.Play(source,Resolve,Paint))
combat=true;built.scripts.OnEvent();assert(not tick and not C.Play(source,Resolve,Paint));combat=false
reduced=true;assert(C.Play(source,Resolve,Paint) and not tick)
assert(C.GetDiagnosticResources().timers==1);local old=timer
target=nil;C.Validate();assert(old.cancelled and C.GetDiagnosticResources().timers==0)
target=row;assert(C.Play(source,Resolve,Paint));old.fn();assert(C.GetDiagnosticResources().active==1)
timer.fn();assert(C.GetDiagnosticResources().active==0)
reduced=false;assert(not C.Play(source,Resolve,function()error("test failure")end))
assert(errors==1 and not tick and C.GetDiagnosticResources().active==0)
src.visible=false;assert(not C.CaptureSource(src))
idle=false;assert(not C.Play(source,Resolve,Paint))
print("Connected Interface: PASS (scale, exact visible target, completion, cancellation, reduced motion, stale timer, failure cleanup)")
