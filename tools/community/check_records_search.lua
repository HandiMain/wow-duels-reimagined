-- Run from the repository root with Lua (or texlua).
local ns={}
assert(loadfile("addon/DuelsReimagined/UI/Search.lua"))("DuelsReimagined",ns)
local Search=ns.Search
local function gold(s) return "|cffffc857"..s.."|r" end
local cases={
    {"Achievements","a",gold("A").."chievements"},
    {"Addon Access","a",gold("A").."ddon "..gold("A").."ccess"},
    {"Animation style","animation",gold("Animation").." style"},
    {"Žaidėjo įrašai","zaidejo",gold("Žaidėjo").." įrašai"},
    {"Žaidėjo įrašai","irasai","Žaidėjo "..gold("įrašai")},
    {"Настройки","НАСТ",gold("Наст").."ройки"},
    {"Ёлка","ел",gold("Ёл").."ка"},
    {"设置搜索","搜索","设置"..gold("搜索")},
    {"Cafe\204\129","cafe",gold("Cafe\204\129")},
    {"Straße","strasse",gold("Straße")},
    {"A-B A","a b",gold("A").."-"..gold("B").." "..gold("A")},
    {"banana","ana", "b"..gold("anana")},
    {"Leaderboard","opponent","Leaderboard"},
    {"a|b","a",gold("a").."||b"},
    {"a|b","","a||b"},
    {"모드 선택","선택","모드 "..gold("선택")},
}
for _,c in ipairs(cases) do
    local got=Search.HighlightTitle(c[1],c[2])
    assert(got==c[3],c[1].." / "..c[2]..": "..got.." expected "..c[3])
end
print("Search highlight cases passed: "..#cases)
do
    local opened=0
    Search.Register("test:1","Addon Access","Options","setting",function() opened=opened+1 end)
    Search.Register("test:2","Unavailable","Options","setting",function() error("unavailable") end,function() return false end)
    local matches=Search.Query("setting")
    assert(#matches==1 and matches[1].id=="test:1")
    assert(Search.Open(matches[1]) and opened==1)
    print("Search registry, availability, and activation passed")
end
