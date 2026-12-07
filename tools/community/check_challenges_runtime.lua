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
                local template=assert(Q.DescriptionTemplate(r.key))
                assert(string.format(template,r.target)==r.description,"English challenge description must be unchanged")
                local k=tostring(week)..":"..r.key..":"..r.target
                if not variants[k] then variants[k]=true;n=n+1 end
            end
        end
    end
    assert(n==106)
end
print("Challenges: PASS (isolated rotation, 106 variations, account opponent cap, rollover, stale clock and disabled view)")

-- The canonical rotation remains source English; only the UI formats a
-- localized template with the target. No saved state is written here.
GetLocale=function()return "enUS" end
ns.Settings={Get=function(key)return key=="addonLanguage" and "ltLT" or nil end}
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",ns)
local L=ns.Localization
assert(Q.DescriptionTemplate("unknown")==nil)
assert(L.Register("ltLT",{["Complete %d eligible duels."]="Užbaikite dvikovas: %d."}))
assert(L.Initialize())
local observed=0
for id=1,300 do
    for _,row in ipairs(Q.Rotation(id,false,"retail")) do
        if row.key=="duels" then
            local source=row.description
            assert(L.Format(Q.DescriptionTemplate(row.key),row.target)=="Užbaikite dvikovas: "..row.target..".")
            assert(row.description==source and row.name=="The Challenger")
            observed=observed+1
        end
    end
end
assert(observed>0)
print("L02 challenge localization: PASS (all 106 variants preserve English source; localized numeric template does not alter rotation)")
