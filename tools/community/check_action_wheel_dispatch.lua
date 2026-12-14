-- Test the actual command entry point with the real wheel catalogue and
-- Quick Actions review resolver. No native frames, real saves or duel actions.
local count=0
local function Check(value)assert(value);count=count+1 end
local combat,focus,retail,simulated=false,nil,true,false
local currentID,recordScope,recordClient=4,"LOCAL","retail"
local opened
InCombatLockdown=function()return combat end
GetCurrentKeyBoardFocus=function()return focus end
local ns={RuntimeSafety={Plain=function(v)return v end,ReadFive=function(fn,...)if type(fn)~="function" then return false end;return pcall(fn,...)end},Style={color={}},
    Client={Kind=function()return retail and "retail" or "forever" end,IsRetail=function()return retail end},
    Settings={GetAcademyReviewIDs=function()return {currentID}end,
        GetAcademyReviewByID=function(id)if id==currentID then return {scope=recordScope,state="Completed",client=recordClient}end end,
        GetQuickActionFavorites=function()return {}end,GetWorkspace=function()return "hall","overview"end},
    CompetitivePreview={IsActive=function()return simulated end},
    CompetitiveUI={OpenMyChallenges=function()opened="challenges";return true end,OpenMyTitles=function()end},ChallengesUI={},
    CombatReviewPage={OpenRecording=function(id)opened=id;return true end},
    Window={frame={IsShown=function()return true end}},Search={entries={}}}
ns.Search.entries["page:review:combat-review"]={}
ns.Search.entries["page:tournaments:my-tournament"]={}
ns.Search.entries["studio:effect:result"]={}
ns.TournamentSession={IsActive=function()return true end,GetOverviewProjection=function()
    return {scope="TOURNAMENT",role="player",member={},canCommunicate=true,event={id="E"},match={id="M"}}
end}
assert(loadfile("addon/DuelsReimagined/UI/QuickActions.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/ActionWheel.lua"))("DuelsReimagined",ns)
local Q=ns.QuickActions
local row=Q.GetLatestReview();Check(row.id==4 and row.group=="latest-review")
Check(Q.Build()[1].key=="page:tournaments:my-tournament")
Check(Q.Open(row) and opened==4)
currentID=5;Check(not Q.Open(row));row=Q.GetLatestReview();Check(row.id==5)
recordScope="LOCAL_TEST";Check(not Q.GetLatestReview());recordScope="LOCAL"
recordClient="forever";Check(not Q.GetLatestReview());recordClient="retail"
simulated=true;Check(not Q.GetLatestReview() and not Q.Open(row));simulated=false
combat=true;Check(not Q.GetLatestReview() and not Q.Open(row));combat=false
local source=assert(io.open("addon/DuelsReimagined/Core/Commands.lua","r"))
local code=source:read("*a");source:close()
local first=assert(code:find("function DuelsReimagined_InvokeBinding(",1,true))
local compile=loadstring or load
local install=assert(compile("local ns,bindings,SafeOpen,Dispatch,Destination=...;\n"..code:sub(first)))
install(ns,{HALL={"Hall","hall"}},function()return not combat end,function(command)opened="command:"..command end,function(route)return function()opened=route end end)
local invoke=DuelsReimagined_InvokeBinding
invoke("HALL");Check(opened=="command:hall")
invoke("RESULTSTUDIO");Check(opened=="studio:effect:result")
invoke("TITLES");Check(opened=="command:titles")
invoke("CHALLENGES");Check(opened=="challenges")
invoke("LASTREVIEW");Check(opened==5)
recordScope="LOCAL_TEST";invoke("LASTREVIEW");Check(opened==5);recordScope="LOCAL"
ns.Search.entries["studio:effect:result"].available=function()return false end
invoke("RESULTSTUDIO");Check(opened==5)
invoke("/reload");invoke("TOGGLE");Check(opened==5)
focus={};invoke("TITLES");Check(opened==5);focus=nil
combat=true;invoke("TITLES");Check(opened==5)
ns.ActionWheel.HandleBinding=function(phase,callback)Check(phase=="up" and callback==invoke)end
invoke("WHEEL","up")
print("C27 expanded dispatch and Quick Actions: PASS ("..count.." assertions)")
