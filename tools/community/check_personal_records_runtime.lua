local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(ns.PersonalRecords.RunSelfTest==nil,"PersonalRecords.RunSelfTest must not ship")
local tests=assert(loadfile("tools/community/fixtures/StatisticsSelfTests.lua"))("DuelsReimagined",ns)
assert(tests.PersonalRecords.RunSelfTest())
ns.Style={color={}};ns.Chrome={Sharp=function(t)return t end}
assert(loadfile("addon/DuelsReimagined/UI/PersonalRecordsUI.lua"))("DuelsReimagined",ns)
local t={SetTexture=function(self,v)self.path=v end,SetTexCoord=function(self,...)self.uv={...}end}
for i=1,8 do
    assert(ns.PersonalRecordsUI.PaintIcon(t,i) and t.path:match("PersonalRecordIcons%.png$"))
    local x,y=(i-1)%4*64,math.floor((i-1)/4)*64
    assert(t.uv[1]==(x+.5)/256 and t.uv[2]==(x+63.5)/256 and t.uv[3]==(y+.5)/128 and t.uv[4]==(y+63.5)/128)
end
assert(not ns.PersonalRecordsUI.PaintIcon(t,9) and t.path==nil)
print("Personal Records: PASS (scope, filters, duplicate evidence, UTC days, peak, duration, icon mapping)")


-- Exercise the shipped entrance helper with the real shared Motion owner.
local driver
CreateFrame=function()
    driver={scripts={}}
    function driver:SetScript(k,v)self.scripts[k]=v end
    function driver:GetScript(k)return self.scripts[k] end
    return driver
end
local motionNS={}
local reduced=false
motionNS.Settings={Get=function(key)return key=="reduceMotion" and reduced or nil end}
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",motionNS)
assert(loadfile("addon/DuelsReimagined/UI/Style.lua"))("DuelsReimagined",motionNS)
local owner={visible=true}
function owner:IsVisible()return self.visible end
function owner:HookScript(k,fn)self[k]=fn end
local function Region(alpha)
    return {alpha=alpha,GetAlpha=function(self)return self.alpha end,
        SetAlpha=function(self,value)self.alpha=value end}
end
local cards={}
for i=1,4 do
    cards[i]={frame=Region(1),skin={groups={Region(1),Region(.37),Region(.28),Region(.9)}}}
end
local play=motionNS.Style.PanelEntrance(owner,cards)
local function Tick(dt)
    local fn=driver:GetScript("OnUpdate")
    if fn then fn(driver,dt) end
end
local function Rest()
    for _,v in ipairs(cards) do
        assert(v.frame.alpha==1 and v.skin.groups[2].alpha==.37 and v.skin.groups[4].alpha==.9)
    end
    local state=motionNS.Motion.GetRuntimeState()
    assert(state.active==0 and not state.driver)
end
play()
assert(motionNS.Motion.GetRuntimeState().active==1)
Tick(.10)
assert(cards[1].skin.groups[2].alpha>.37 and cards[4].frame.alpha==.78)
play() -- refresh does not restart
Tick(.40);Rest()
play();Rest()
owner.visible=false;owner.OnHide();owner.visible=true;play()
Tick(.20);owner.visible=false;owner.OnHide();Rest()
owner.visible=true;reduced=true;play();Rest()
owner.visible=false;owner.OnHide();owner.visible=true;reduced=false;play()
Tick(.10);reduced=true;Tick(.01);Rest()
owner.visible=false;owner.OnHide();owner.visible=true;reduced=false;play(true);Rest()
print("Content panel entrance: PASS (one tween, stagger, no replay, hide, reduced motion, offscreen skip)")
