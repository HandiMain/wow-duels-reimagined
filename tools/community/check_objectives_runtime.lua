local ns={}
local now=1000
GetServerTime=function()return now end
local saved={}
ns.Settings={GetObjectiveBookmarks=function()local v={};for i,k in ipairs(saved)do v[i]=k end;return v end,
    SetObjectiveBookmarks=function(v)saved=v;return true end}
local wins=1
ns.CompetitiveStorage={ReadChallenges=function()
    return {available=true,dailyReset=2000,weeklyReset=3000,
        daily={{key="wins",description="Win 5 duels",progress=wins,target=5,complete=wins==5}},
        weekly={{key="duels",description="Complete 10 duels",progress=2,target=10}}}
end}
ns.Achievements={Current=function()return {scope="LOCAL",rows={{id="wins",title="Win 50 duels",progress=2,target=50},{id="hidden",hidden=true},{id="other",title="Another",progress=1,target=2}}}end}
assert(loadfile("addon/DuelsReimagined/Core/Objectives.lua"))("DuelsReimagined",ns)
local O=ns.Objectives
assert(#O.Model().rows==0 and #saved==0)
local d=O.ChallengeKey("daily",2000,"wins")
local w=O.ChallengeKey("weekly",3000,"duels")
local a=O.AchievementKey("wins")
assert(not O.Validate({d,d}) and not O.Validate({[2]=d}) and not O.Validate({d,w,a,"achievement:other"}))
assert(O.Toggle(d) and O.Toggle(w) and O.Toggle(a))
assert(#saved==3 and O.IsBookmarked(d) and #O.Model().rows==3)
assert(not O.Toggle("achievement:other"))
assert(O.Model().rows[1].progress==1)
wins=5;O.Invalidate();assert(O.Model().rows[1].complete)
assert(O.Remove({d}) and #saved==2)
now=3000;O.Invalidate();assert(#O.Model().rows==1 and #saved==1)
ns.Achievements.Current=function()return nil end;O.Invalidate()
assert(O.Model().rows[1].unavailable and #saved==1)
assert(O.Toggle(a) and #O.Model().rows==0 and #saved==0)
assert(not O.Toggle("achievement:hidden"))
print("Objectives: PASS (opt-in, cap, duplicate rejection, source progress, expiry, unavailable preservation)")
