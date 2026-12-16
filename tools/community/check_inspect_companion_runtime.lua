-- Pure scaled geometry and integration detection. No native frames moved.
local noop=function()end
local registered={}
CreateFrame=function()return {RegisterEvent=function(_,e)registered[e]=true end,SetScript=noop,UnregisterEvent=noop}end
local retail=true
local loaded={EllesmereUIBlizzardSkin=true,ChonkyCharacterSheet=true,Narcissus=true}
C_AddOns={IsAddOnLoaded=function(n)return loaded[n]==true end}
local ns={Style={color={}},Client={IsRetail=function()return retail end}}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/InspectCompanion.lua"))("DuelsReimagined",ns)
local I=ns.InspectCompanion
local function box(l,b,r,t)return {l=l,b=b,r=r,t=t}end
local function frame(x,y,w,h,scale)return {GetRect=function()return x,y,w,h end,GetEffectiveScale=function()return scale end}end
local q=assert(I.Rect(frame(100,200,600,400,.8),1))
assert(q.l==80 and q.b==160 and q.r==560 and q.t==480)
assert(not I.Rect(frame(100,200,600,400,0),1))
assert(not I.Rect(frame(100,200,0,400,1),1))
local area=box(0,0,1400,850);local inspect=box(250,220,750,720)
local x,y=I.FindDock(area,inspect,{inspect},242,308)
assert(x==758 and y==412,"right side preferred")
local leftAnchor=box(330,220,830,720);local talent=box(832,220,1390,720)
x,y=I.FindDock(area,leftAnchor,{leftAnchor,talent},242,308)
assert(x==80 and y==412,"avoid talent tree on the left")
local area2=box(0,0,900,550);local big=box(195,10,700,540)
assert(not I.FindDock(area2,big,{big},242,308))
x,y=I.FindDock(area2,big,{big},178,34)
assert(x==708 or x==9)
local full=box(0,0,900,550)
assert(not I.FindDock(area2,full,{full},178,34),"never overlay a full-screen inspect")
for _,scale in ipairs({.65,.8,1,1.25,1.5})do
    local a=assert(I.Rect(frame(100,100,617,479,scale),1))
    local side=assert(I.Rect(frame(717,100,660,640,scale),1))
    local screen=box(0,0,1920,1080)
    local px,py=I.FindDock(screen,a,{a,side},242,308)
    if px then
        assert(px>=8 and py>=8 and px+242<=1912 and py+308<=1072)
        for _,r in ipairs({a,side})do
            assert(px+242<=r.l-4 or px>=r.r+4 or py+308<=r.b-4 or py>=r.t+4)
        end
    end
end
assert(I.IntegrationStatus().ellesmere=="Loaded" and I.IntegrationStatus().chonky=="Loaded" and I.IntegrationStatus().narcissus=="Loaded")
retail=false;assert(I.IntegrationStatus().narcissus=="Unavailable")
loaded.ChonkyCharacterSheet=false;assert(I.IntegrationStatus().chonky=="Not loaded")
assert(registered.PLAYER_REGEN_DISABLED and registered.PLAYER_ENTERING_WORLD)
-- The personal sheet is eligible only on the equipment/character tab.
local function visible(value)return {IsVisible=function()return value end}end
CharacterFrame=visible(true);PaperDollFrame=visible(true)
assert(I.CharacterVisible())
ReputationFrame=visible(true);assert(not I.CharacterVisible())
ReputationFrame=visible(false);TokenFrame=visible(true);assert(not I.CharacterVisible())
TokenFrame=visible(false);assert(I.CharacterVisible())
PaperDollFrame=visible(false);assert(not I.CharacterVisible())
PaperDollFrame=visible(true);CharacterFrame=visible(false);assert(not I.CharacterVisible())
local selfSheet=box(12,180,550,660)
local mythic=box(558,180,1218,820)
x,y=I.FindDock(box(0,0,1800,900),selfSheet,{selfSheet,mythic},242,308)
assert(x==1226 and y==352,"self sheet avoids independently scaled Mythic+ side panel")
print("Inspect companion geometry and provider detection: PASS")
