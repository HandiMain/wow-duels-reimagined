local ns={Style={color={}}}
assert(loadfile("addon/DuelsReimagined/UI/ChallengesUI.lua"))("DuelsReimagined",ns)
local U=ns.ChallengesUI
local t={}
function t:SetTexture(v) self.path=v end
function t:SetTexCoord(...) self.coords={...} end
function t:Show() self.shown=true end
function t:Hide() self.shown=false end
local function cell(slot)
    assert(t.path and t.path:match("ChallengeIcons%.png$"))
    local x,y=slot%4*128,math.floor(slot/4)*128
    assert(t.coords[1]==(x+.5)/512 and t.coords[2]==(x+127.5)/512)
    assert(t.coords[3]==(y+.5)/512 and t.coords[4]==(y+127.5)/512)
end
for k,slot in pairs({unique=0,defeated=0,duels=1,wins=3,best=3,rematch=2,long60=4,long120=4,classes=5,winclasses=5}) do
    assert(U.PaintObjective(t,k));cell(slot)
end
for k,slot in pairs({["challenge-d21"]=6,["challenge-w36"]=6,["challenge-w9"]=7,["challenge-d100"]=8,["challenge-d400"]=8,["challenge-w78"]=9}) do
    assert(U.IsReward(k) and U.PaintReward(t,k));cell(slot)
end
U.PaintCategory(t);cell(1)
assert(U.PaintFaction(t,"Alliance") and t.shown);cell(10)
assert(U.PaintFaction(t,"Horde") and t.shown);cell(11)
assert(not U.PaintFaction(t,"Neutral") and not t.shown and t.path==nil)
assert(not U.PaintFaction(t,nil) and not t.shown)
assert(U.PaintFaction(t,"Alliance") and t.shown);cell(10)
print("Challenge artwork mapping: PASS (10 objectives, 6 rewards, both faction crests and neutral cleanup)")
