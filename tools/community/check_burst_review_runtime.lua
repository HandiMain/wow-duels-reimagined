local ns={}
assert(loadfile("addon/DuelsReimagined/Core/BurstReview.lua"))("DuelsReimagined",ns)
local B=ns.BurstReview
local api={C_Secrets={ShouldAurasBeSecret=function()return false end},C_UnitAuras={}}
local auras={}
api.C_UnitAuras.GetAuraDataByIndex=function(unit,i,filter)assert(unit=="player" and filter=="HELPFUL");return auras[i]end
assert(next(B.Snapshot(api,"retail"))==nil)
auras={{spellId=194249},{spellId=10060}}
assert(B.Snapshot(api,"retail")[194249])
api.C_Secrets.ShouldAurasBeSecret=function()return true end
assert(B.Snapshot(api,"retail")==nil)
api.C_Secrets.ShouldAurasBeSecret=function()return false end
local secret={};api.issecretvalue=function(v)return v==secret end
auras={{spellId=secret}};assert(B.Snapshot(api,"retail")==nil)
auras={};for i=1,65 do auras[i]={spellId=1}end
assert(B.Snapshot(api,"retail")==nil)
local T=B.New("retail")
T.Observe(0,{})
T.Observe(1000,{[194249]=true})
T.Observe(2000,{[194249]=true,[10060]=true})
T.Observe(4000,{[194249]=true})
T.Observe(5000,nil)
T.Observe(6000,{[194249]=true})
local data=T.Finish(8000,{[194249]=true})
assert(#data.windows==3 and data.windows[1].status=="gap" and data.windows[1].finish==4000)
assert(data.windows[2].status=="ended" and data.windows[2].finish==4000)
assert(data.windows[3].started==false and data.windows[3].status=="boundary")
local copy=B.Validate(data,"retail",8000);assert(copy and copy.windows[1]~=data.windows[1])
assert(not B.Validate(data,"forever",8000))
local rows={{ms=1000,id=228260,event="success"},{ms=2500,id=8092,event="success"},{ms=3000,id=263165,event="interrupted"},{ms=7500,id=190319,event="success"}}
local projected=B.Project({client="retail",rows=rows,evidence={burst=copy}},{activations={{row=rows[1],role=1},{row=rows[2],role=1}},samples={{ms=2600,health=42,power=20}}})
assert(#projected.windows==4 and projected.windows[1].offense==1 and projected.windows[1].first==1500)
assert(projected.windows[1].interrupts==1 and projected.windows[1].lowHealth==42)
assert(#projected.windows[1].overlaps==1 and projected.windows[1].overlaps[1].finish==4000)
assert(projected.windows[4].status=="activation" and projected.windows[4].start==projected.windows[4].finish)
print("Burst Review: PASS (bounded readable aura evidence, restricted gaps, observed edges, overlap, activation fallback, detached storage)")
