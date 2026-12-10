-- Run the real Studio cosmetic lifecycle against mocked frames and the
-- actual shared Motion driver. No in-game claim follows from this test.
local function read(path)
    local f=assert(io.open(path,"rb"));local s=f:read("*a");f:close();return s
end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a).." ~= "..tostring(b))end
local function frame(width)
    local f={width=width or 214,alpha=0,visible=true,hooks={},scripts={}}
    function f:GetWidth()return self.width end
    function f:GetAlpha()return self.alpha end
    function f:SetAlpha(a)assert(a>=0 and a<=1);self.alpha=a end
    function f:IsVisible()return self.visible end
    function f:HookScript(k,fn)
        self.hooks[k]=self.hooks[k] or {}
        self.hooks[k][#self.hooks[k]+1]=fn
    end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:GetScript(k)return self.scripts[k] end
    function f:ClearAllPoints()end
    function f:SetPoint(_,_,_,x,y)self.x,self.y=x,y end
    function f:Fire(k)for _,fn in ipairs(self.hooks[k] or {}) do fn(self) end end
    return f
end
local driver=frame()
local reduced=false
local ns={Settings={Get=function(k)return k=="reduceMotion" and reduced end}}
_G.CreateFrame=function()return driver end
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
local Window={frame=frame(),rail=frame()}
local source=read("addon/DuelsReimagined/UI/Navigation.lua")
local a=assert(source:find("local function StudioAccent(",1,true))
local b=assert(source:find("for index, section in ipairs(sections) do",a,true))
local code="local ns,Window,Motion=...;\n"..source:sub(a,b-1).."\nreturn StudioAccent"
local compile=loadstring or load
local make=assert(compile(code))(ns,Window,ns.Motion)
local button=frame()
local visual={accent=frame(),studioBorder=frame(),studioSweep=frame(48),surface=frame(214),selected=frame()}
visual.selected:SetAlpha(1)
local refresh=make(button,visual)
local function state(n)assert(ns.Motion.GetRuntimeState().active==n)end
local function clear()
    near(visual.accent.alpha,0);near(visual.studioBorder.alpha,0);near(visual.studioSweep.alpha,0)
    near(visual.selected.alpha,1)
end
local function step(dt)local tick=assert(driver:GetScript("OnUpdate"));tick(driver,dt)end
state(1);near(visual.studioBorder.alpha,.1)
step(2);near(visual.studioBorder.alpha,.4);near(visual.accent.alpha,.24)
assert(visual.studioSweep.alpha>.8 and visual.studioSweep.x>12)
for i=1,240 do
    step(1/60)
    assert(visual.studioSweep.x>=0 and visual.studioSweep.x+visual.studioSweep.width<=visual.surface.width)
end
refresh();state(1)
Window.frame.visible=false;Window.frame:Fire("OnHide");state(0);clear()
Window.frame.visible=true;Window.frame:Fire("OnShow");state(1)
reduced=true;step(.1);state(0);clear()
refresh();state(0);clear()
reduced=false;refresh();state(1)
button.visible=false;button:Fire("OnHide");state(0);clear()
button.visible=true;button:Fire("OnShow");state(1)
Window.rail:Fire("OnHide");state(0);clear()
assert(not driver:GetScript("OnUpdate"))
print("PASS: Studio gold pulse, sweep bounds, selection independence, hide cleanup, reduced motion and shared driver")
