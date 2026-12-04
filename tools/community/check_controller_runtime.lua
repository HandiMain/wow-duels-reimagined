-- Offline controller geometry and Retail gate; no real client input claimed.
local path="addon/DuelsReimagined/UI/Controller.lua"
local n={Client={IsForever=function()return false end}}
assert(loadfile(path))("DuelsReimagined",n)
assert(n.Controller==nil,"Retail must not allocate a controller input owner")
local scripts={}
local function Frame()
    local f={shown=false}
    function f:Hide()self.shown=false end
    function f:SetShown(v)self.shown=v end
    function f:IsVisible()return self.shown end
    function f:HookScript()end
    function f:SetScript(key,fn)scripts[key]=fn end
    function f:RegisterEvent()end
    return f
end
local oldCreate=CreateFrame
CreateFrame=Frame
n={Client={IsForever=function()return true end},Window={frame=Frame()}}
assert(loadfile(path))("DuelsReimagined",n)
local choose=assert(n.Controller.Choose)
local a={x=0,y=0,l=-10,t=10}
local b={x=30,y=0,l=20,t=10}
local c={x=15,y=40,l=5,t=50}
local d={x=0,y=-30,l=-10,t=-20}
local rows={a,b,c,d}
assert(choose(rows,nil,0,1)==c)
assert(choose(rows,a,1,0)==b)
assert(choose(rows,a,0,1)==c)
assert(choose(rows,a,0,-1)==d)
assert(choose(rows,a,-1,0)==nil)
assert(not n.Controller.IsActive())
scripts.OnEvent(nil,"PLAYER_REGEN_DISABLED")
assert(not n.Controller.IsActive())
CreateFrame=oldCreate
print("Forever controller focus geometry and Retail gate: PASS (offline)")
