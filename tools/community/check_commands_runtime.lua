-- Player command smoke test: execute the shipped registry with stubbed owners.
local ns,output,actions={}, {}, {}
local shown,combat,retail,editing=false,false,true,false
DEFAULT_CHAT_FRAME={AddMessage=function(_,line) output[#output+1]=line end}
SlashCmdList={}
InCombatLockdown=function()return combat end
ns.Client={IsRetail=function()return retail end}
ns.Window={frame={IsShown=function()return shown end},Toggle=function()shown=not shown;actions[#actions+1]="toggle" end}
ns.Search={entries={},Open=function(item)item.activate();return true end}
local function Item(id,available)
    ns.Search.entries[id]={activate=function()actions[#actions+1]=id end,available=available}
end
for _,id in ipairs({"page:options:options","page:addonstatus:status","page:hall:overview","page:leaderboard:standings",
    "page:matchhistory:history","page:achievements:achievements","page:tournaments:overview","page:tournaments:champions",
    "page:wargames:player","page:community:community","page:patchnotes:latest",
    "setting:duelCountdownVisual","setting:notificationEnabled","setting:duelCountdownSoundPack"}) do Item(id) end
ns.PatchNotesData={{key="latest"}}
ns.CompetitiveUI={OpenMyProfile=function()actions[#actions+1]="profile";return true end,
    OpenMyTitles=function()actions[#actions+1]="titles";return true end,
    OpenMyCollections=function()actions[#actions+1]="collections";return true end}
ns.DiagnosticsUI={Open=function()actions[#actions+1]="diagnostics" end}
local enabled=true
ns.Settings={Get=function()return enabled end,Set=function(_,value)enabled=value end,
    ResetDuelHUDPosition=function()actions[#actions+1]="reset position" end,Reset=function(key)actions[#actions+1]=key end}
ns.EditMode={IsActive=function()return editing end,Open=function(key)editing=true;actions[#actions+1]=key;return true end,
    Cancel=function()editing=false end}
assert(loadfile("addon/DuelsReimagined/Core/Commands.lua"))("DuelsReimagined",ns)
local run=SlashCmdList.DUELSREIMAGINED
local function Last()return actions[#actions] end
run(" HELP ");local help=table.concat(output,"\n")
for _,name in ipairs({"help","options","status","diagnostics","hall","profile","titles","collections","leaderboard","history","achievements","tournaments","champions","wargames","hud","hud reset","edit","countdown","notifications","sounds","community","patchnotes"}) do
    assert(help:find("/duels "..name.."|r",1,true),name)
end
for _,name in ipairs({"sim","test","trace","peer","storage","sync","tournament net","sounds status","hud preview"}) do assert(not help:find("/duels "..name.."|r",1,true),name) end
assert(not shown and #actions==0)
retail=false;output={};run("help");assert(not table.concat(output,"\n"):find("/duels wargames",1,true))
run("wargames");assert(not shown and #actions==0)
retail=true
run("  MATCHHISTORY ");assert(not shown and #actions==0 and output[#output]:find("Unknown command",1,true))
run("  HISTORY  ");assert(shown and Last()=="page:matchhistory:history")
run("hall");assert(shown and Last()=="page:hall:overview")
run("profile");assert(shown and Last()=="profile")
run("titles");assert(shown and Last()=="titles")
run("collections");assert(shown and Last()=="collections")
run("patchnotes");assert(Last()=="page:patchnotes:latest")
run("countdown");assert(Last()=="setting:duelCountdownVisual")
run("notifications");assert(Last()=="setting:notificationEnabled")
run("sounds");assert(Last()=="setting:duelCountdownSoundPack")
run("hud");assert(not enabled)
run(" HUD   RESET ");assert(Last()=="duelHUDScale")
run("edit");assert(editing and Last()=="countdown")
run("edit");assert(not editing)
run("");assert(not shown)
combat=true;local n=#actions;run("options");run("");run("diagnostics");run("hud");assert(not shown and #actions==n and not enabled)
combat=false
Item("page:tournaments:champions",function()return false end);run("champions");assert(not shown and #actions==n)
for _,name in ipairs({"sim start","sim win 1","test verbose","trace","peer test","storage test","storage prepare",
    "sync","tournament net start","profile test start","showdown preview","coach probe start","coach recorder start",
    "coach dual start test123","hud preview","result victory","notify rank","countdown preview"}) do
    local prior=#actions;run(name)
    assert(#actions==prior and output[#output]:find("Unknown command",1,true),name)
end
run("diagnostics");assert(Last()=="diagnostics")
run("");assert(shown);run("");assert(not shown)
print("Player slash command registry: PASS (help, client gating, navigation, settings, edit, combat, unknown, removed developer routes)")

assert(not help:find("/duels testhint",1,true),"temporary hint command must not appear in help")
local beforeHint=#actions
run("testhint")
assert(#actions==beforeHint and output[#output]:find("Unknown command",1,true),"temporary hint command must be removed")

assert(not help:find("/duels testtooltip",1,true),"temporary tooltip command must not appear in help")
local beforeTooltip=#actions
run("testtooltip")
assert(#actions==beforeTooltip and not shown and output[#output]:find("Unknown command",1,true),"temporary tooltip command must be removed")

assert(not help:find("/duels testdate",1,true),"temporary date command must not appear in help")
local beforeDate=#actions
run("testdate")
assert(#actions==beforeDate and not shown and output[#output]:find("Unknown command",1,true),"temporary date command must be removed")

assert(not help:find("/duels testprofilehistory",1,true),"retired profile preview must not appear in help")
local beforeProfile=#actions
run("testprofilehistory")
assert(#actions==beforeProfile and not shown and output[#output]:find("Unknown command",1,true),"retired profile preview must not open a window")
combat=true
run("testprofilehistory")
assert(#actions==beforeProfile and not shown and output[#output]:find("Unknown command",1,true),"retired profile preview must stay unavailable in combat")
combat=false
local profileSource=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
local profileBody=profileSource:read("*a");profileSource:close()
for _,marker in ipairs({"PreviewHistoryTogether","previewTogether","sample-first","sample-last"}) do
    assert(not profileBody:find(marker,1,true),"Retired installed profile fixture: "..marker)
end

-- Temporary visual-only command is intentionally present on develop.
local sampleCalls=0
ns.CompetitiveUI.PreviewExpandedProfile=function()sampleCalls=sampleCalls+1;return true end
combat=true;run("testprofile");assert(sampleCalls==0 and not shown);combat=false
run("testprofile");assert(sampleCalls==1 and shown);run("");assert(not shown)
