local ns={}
assert(loadfile("addon/DuelsReimagined/Core/Challenges.lua"))("DuelsReimagined",ns)
local Q=ns.Challenges
assert(Q.RunSelfTest==nil,"synthetic challenge tests must not ship")
local tests=assert(loadfile("tools/community/fixtures/ProgressionSelfTests.lua"))("DuelsReimagined",ns)
assert(tests.Challenges())
for _,client in ipairs({"retail","forever"}) do
    local variants,n={},0
    for _,week in ipairs({false,true}) do
        for id=1,300 do
            local a,b=Q.Rotation(id,week,client),Q.Rotation(id+1,week,client)
            assert(#a==3)
            for i,r in ipairs(a) do
                assert(r.key~=b[i].key)
                local k=tostring(week)..":"..r.key..":"..r.target
                if not variants[k] then variants[k]=true;n=n+1 end
            end
        end
    end
    assert(n==106)
end
print("Challenges: PASS (isolated rotation, 106 variations, account opponent cap, rollover, stale clock and disabled view)")
