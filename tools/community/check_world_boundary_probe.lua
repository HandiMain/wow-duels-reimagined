-- Run the real probe with mocked APIs. No real flag or live-client claims.
local path=arg[1] or "addon/DuelsReimagined/Core/WorldBoundaryProbe.lua"
local safetyPath=arg[2] or "addon/DuelsReimagined/Core/RuntimeSafety.lua"
local client="forever"
local ns={Client={IsSupported=function()return client=="forever" or client=="retail" end}}
assert(loadfile(safetyPath))("DuelsReimagined",ns)
assert(loadfile(path))("DuelsReimagined",ns)
local P=ns.WorldBoundaryProbe
local calls=0
local secret={}
local env={IsInInstance=function()return false end,
    issecretvalue=function(v)return v==secret end,
    canaccessvalue=function(v)return v~=secret end,
    UnitPosition=function(unit)assert(unit=="player");return 100,200,0,1 end,
    ClosestGameObjectPosition=function(id)assert(id==21680);calls=calls+1;return 103,204,5 end,
    GetCameraZoom=function()error("presence only")end,
    C_Navigation={GetFrame=function()error("must not read or write marker")end,GetDistance=function()error("presence only")end}}
local r=P.Sample(env);assert(r.status=="readable" and r.distance==5 and r.direct==5 and r.swapped>100 and r.navigation and r.zoom and not r.yaw)
assert(calls==1)
assert(#P.Report(env)==4)
local good=env.ClosestGameObjectPosition
for _,case in ipairs({
    {function()return nil end,"no-data"},
    {function()error("restricted")end,"call-error"},
    {function()return secret,204,5 end,"unreadable"},
    {function()return 103,204,secret end,"unreadable"},
    {function()return 103,204,-1 end,"invalid-values"},
    {function()return 0/0,204,5 end,"invalid-values"},
}) do env.ClosestGameObjectPosition=case[1];assert(P.Sample(env).status==case[2]) end
env.ClosestGameObjectPosition=nil;assert(P.Sample(env).status=="missing")
env.ClosestGameObjectPosition=good
local before=calls
for _,value in ipairs({true,secret,0,"false"}) do env.IsInInstance=function()return value end;assert(P.Sample(env).status=="outdoor-required") end
env.IsInInstance=function()return nil end;assert(P.Sample(env).status=="outdoor-required")
assert(calls==before)
env.IsInInstance=function()return false end
client="retail";r=P.Sample(env);assert(r.status=="readable" and r.distance==5 and calls==before+1)
env.ClosestGameObjectPosition=nil;r=P.Sample(env);assert(r.status=="missing" and r.navigation and r.zoom and not r.yaw)
env.ClosestGameObjectPosition=function()return secret,204,5 end;assert(P.Sample(env).status=="unreadable")
env.ClosestGameObjectPosition=good
client="unsupported";before=calls;assert(P.Sample(env).status=="unsupported-client" and calls==before)
client="forever";env.UnitPosition=function()return secret end;r=P.Sample(env);assert(r.status=="readable" and r.player=="unreadable" and not r.direct)
print("PASS: readable candidate, missing/error/secret/invalid returns, instance/client guards, Retail missing/secret APIs, no navigation calls")
