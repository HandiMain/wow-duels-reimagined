local ns={}
assert(loadfile("addon/DuelsReimagined/Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(ns.PersonalRecords.RunSelfTest())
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
