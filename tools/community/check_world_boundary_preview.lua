local ns={RuntimeSafety={Accessible=function()return true end}}
assert(loadfile("addon/DuelsReimagined/Core/WorldBoundaryPreview.lua"))("DuelsReimagined",ns)
local P=ns.WorldBoundaryPreview
for _,yaw in ipairs({-2,-.4,0,.7,2.4}) do
    for _,pitch in ipairs({.15,.45,.8,1.1}) do
        local c={yaw=yaw,pitch=pitch,zoom=12,focal=700,w=1280,h=720,pivot=1.8}
        local dx,dy=60*math.cos(yaw+.17),60*math.sin(yaw+.17)
        local x,y=P.Project(c,dx,dy,0)
        local r=assert(P.Solve(dx,dy,0,12,700,1280,720,x,y,1.8))
        local a,b=P.Project(r,dx,dy,0)
        assert(math.abs(a-x)<1e-5 and math.abs(b-y)<1e-5)
        local a1,b1=P.Project(c,dx+8,dy-5,0)
        local a2,b2=P.Project(r,dx+8,dy-5,0)
        assert(math.abs(a1-a2)<1e-5 and math.abs(b1-b2)<1e-5)
    end
end
assert(not P.Solve(2,1,0,12,700,1280,720,640,360,1.8))
print("PASS: synthetic camera round trips and near-marker rejection")
