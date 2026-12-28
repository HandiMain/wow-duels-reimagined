-- Runtime boundary tests; secret values simulated, not live Blizzard evidence.
local ns={}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
local S=ns.RuntimeSafety
local secret,denied={},{}
local accesses=0
local blocked=setmetatable({}, {__index=function()accesses=accesses+1;error("secret table touched")end})
local env={issecretvalue=function(v)return v==secret end,
    canaccessvalue=function(v)return v~=denied end,
    issecrettable=function(v)return v==blocked end}
assert(S.Accessible(nil,env) and S.Accessible(false,env) and S.Accessible(0,env))
assert(S.Plain(false,env,"boolean")==false and S.Plain(0,env,"number")==0)
assert(not S.Accessible(secret,env) and not S.Accessible(denied,env) and not S.Accessible(blocked,env))
assert(select("#",S.Plain(secret,env))==1 and type(S.Plain(secret,env))=="nil")
assert(select("#",S.Plain(0,env,"string"))==1 and S.Plain(0,env,"string")==nil)
assert(not S.Field(blocked,"id",env) and accesses==0)
assert(S.Length(blocked,32,env)==nil)
local ok,value=S.Field({valid=false},"valid",env);assert(ok and value==false)
ok,value=S.Field({},"missing",env);assert(ok and value==nil)
assert(not S.Field({id=secret},"id",env))
assert(not S.Field({},denied,env))
assert(not S.Field(setmetatable({},{__index=function()error("refused")end}),"x",env))
assert(S.Length({},32,env)==0 and S.Length({1,2,3},2,env)==nil)
assert(S.Length({1,2,3},3,env)==3)
for _,probe in ipairs({"issecretvalue","canaccessvalue","issecrettable"})do
    local broken={[probe]=function()error("restricted probe")end}
    assert(not S.Accessible({},broken))
    broken[probe]=function()return nil end
    assert(not S.Accessible({},broken))
end
-- Explicit mocks do not inherit live globals.
issecretvalue=function(v)return v==secret end
canaccessvalue=function(v)return v~=denied end
issecrettable=function(v)return v==blocked end
assert(S.Accessible(secret,{}) and not S.Accessible(secret))
local good,a,b,c=S.ReadFive(function()return nil,false,0 end)
assert(good and a==nil and b==false and c==0)
assert(not S.ReadFive(function()return 1,denied end))
assert(not S.ReadFive(function()return blocked end))
assert(not S.ReadFive(function()error("unavailable")end))
assert(not S.ReadFive(nil))
-- Real readiness reader rejects restricted enclosing tables before indexing.
assert(loadfile("addon/DuelsReimagined/Core/DuelReadiness.lua"))("DuelsReimagined",ns)
C_Spell={GetSpellCooldown=function()return blocked end}
assert(ns.DuelReadiness.SpellState(10060,10)=="unknown" and accesses==0)
C_Spell.GetSpellCooldown=function()return {isOnGCD=false,isActive=denied,isEnabled=true,startTime=0,duration=0}end
assert(ns.DuelReadiness.SpellState(10060,10)=="unknown")
C_Spell.GetSpellCooldown=function()return {isOnGCD=false,isActive=false,isEnabled=true,startTime=0,duration=0}end
assert(ns.DuelReadiness.SpellState(10060,10)=="ready")
-- No false absence when a helpful aura table is restricted.
assert(loadfile("addon/DuelsReimagined/Core/BurstReview.lua"))("DuelsReimagined",ns)
env.C_Secrets={ShouldAurasBeSecret=function()return false end}
env.C_UnitAuras={GetAuraDataByIndex=function()return blocked end}
assert(ns.BurstReview.Snapshot(env,"retail")==nil and accesses==0)
env.C_UnitAuras.GetAuraDataByIndex=function()return nil end
local snapshot=ns.BurstReview.Snapshot(env,"retail")
assert(type(snapshot)=="table" and not next(snapshot))
print("Shared runtime safety: PASS (nil/false/zero distinction, secret table, inaccessible field, probe errors, isolated API, readiness and burst integration)")
