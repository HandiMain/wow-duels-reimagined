-- Player command smoke test: execute the shipped registry with stubbed owners.
local ns,output,actions={}, {}, {}
local shown,combat,retail,editing=false,false,true,false
local focus
GetCurrentKeyBoardFocus=function()return focus end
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
    "page:matchhistory:history","page:review:combat-review","page:achievements:achievements","page:tournaments:overview","page:tournaments:champions",
    "page:wargames:player","page:community:community","page:patchnotes:latest",
    "setting:duelCountdownVisual","setting:notificationEnabled","setting:duelCountdownSoundPack"}) do Item(id) end
ns.PatchNotesData={{key="latest"}}
ns.CompetitiveUI={OpenMyProfile=function()actions[#actions+1]="profile";return true end,
    OpenInspectionPreview=function()actions[#actions+1]="inspect test";return true end,
    OpenMyTitles=function()actions[#actions+1]="titles";return true end,
    OpenMyCollections=function()actions[#actions+1]="collections";return true end}
ns.DiagnosticsUI={Open=function()actions[#actions+1]="diagnostics" end}
ns.Handbook={Open=function()actions[#actions+1]="handbook";return true end}
local enabled=true
ns.Settings={Get=function()return enabled end,Set=function(_,value)enabled=value end,
    ResetDuelHUDPosition=function()actions[#actions+1]="reset position" end,Reset=function(key)actions[#actions+1]=key end}
ns.EditMode={IsActive=function()return editing end,Open=function(key)editing=true;actions[#actions+1]=key;return true end,
    Cancel=function()editing=false end}
-- Even when the legitimate settings preview exists, the retired commands
-- must not be registered, listed or dispatch any preview.
ns.SpectatorPreview=setmetatable({}, {__index=function()error("retired slash preview accessed")end})
ns.DuelMeterResearch=setmetatable({}, {__index=function()error("retired meter probe accessed")end})
ns.UpdateNotices={GetBuild=function()return "1.0.0","beta" end}
assert(loadfile("addon/DuelsReimagined/Core/Commands.lua"))("DuelsReimagined",ns)
local run=SlashCmdList.DUELSREIMAGINED
local function Last()return actions[#actions] end
run(" HELP ");local help=table.concat(output,"\n")
for _,name in ipairs({"help","options","status","diagnostics","hall","profile","titles","collections","leaderboard","history","achievements","tournaments","champions","wargames","hud","hud reset","edit","countdown","notifications","sounds","community","patchnotes"}) do
    assert(help:find("/duels "..name.."|r",1,true),name)
end
for _,name in ipairs({"sim","test","trace","peer","storage","sync","tournament net","sounds status","hud preview","burst preview"}) do assert(not help:find("/duels "..name.."|r",1,true),name) end
assert(not shown and #actions==0)
for _,client in ipairs({true,false}) do
    retail=client;output={};run("help")
    for _,name in ipairs({"world boundary probe","world boundary preview","hall preview","hall win","hall lose","hall reset"}) do
        assert(not table.concat(output,"\n"):find("/duels "..name.."|r",1,true),name)
        run(name);assert(not shown and #actions==0 and output[#output]:find("Unknown command",1,true),name)
    end
    assert(not table.concat(output,"\n"):find("/duels spectest",1,true))
    assert(not table.concat(output,"\n"):find("/duels meter research",1,true))
    for _,name in ipairs({"spectest","spectest 1","spectest 2","spectest 3","spectest 4","spectest 5","spectest pause","spectest stop","meter research"}) do
        run(name);assert(not shown and #actions==0 and output[#output]:find("Unknown command",1,true),name)
    end
end
-- The old meter route stays retired. The temporary diagnostics route is
-- hidden, beta-only, combat-gated and delegates to the existing probe.
local meterCalls,active,channel=0,false,"release"
ns.UpdateNotices={GetBuild=function()return "1.0.0",channel end}
ns.DuelMeterResearch={IsActive=function()return active end,
    Arm=function()meterCalls=meterCalls+1;active=true;return true,"Armed" end,
    Stop=function()meterCalls=meterCalls+1;active=false end}
run("diagnostics meter");assert(meterCalls==0)
channel="beta";combat=true;run("diagnostics meter");assert(meterCalls==0)
combat=false;run("diagnostics meter");assert(meterCalls==1 and active)
run("diagnostics meter");assert(meterCalls==2 and not active)
ns.DuelMeter={GetAutomaticStatus=function()return "no eligible session" end,GetReport=function()return "Attempt 1: NEW\nAttempt 2: REUSED" end}
output={};run("diagnostics meter status")
assert(output[#output]:find("Attempt 2: REUSED",1,true) and #output==2 and meterCalls==2)
output={};run("help");assert(not table.concat(output,"\n"):find("/duels diagnostics meter",1,true))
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
    "coach dual start test123","hud preview","result victory","notify rank","countdown preview","burst preview"}) do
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

-- Temporary hidden inspection rehearsal, with the normal combat/edit gate.
assert(not help:find("/duels inspect test",1,true))
run("inspect test");assert(shown and Last()=="inspect test")
run("");assert(not shown)
local beforeInspection=#actions
combat=true;run("inspect test");assert(not shown and #actions==beforeInspection);combat=false
editing=true;run("inspect test");assert(not shown and #actions==beforeInspection);editing=false

-- Execute native declarations through the actual shared command owner.
local f=assert(io.open("addon/DuelsReimagined/Bindings.xml","r"))
local xml=f:read("*a");f:close()
local expected={TOGGLE="toggle",HALL="page:hall:overview",PROFILE="profile",LEADERBOARD="page:leaderboard:standings",HISTORY="page:matchhistory:history",ACHIEVEMENTS="page:achievements:achievements",TOURNAMENTS="page:tournaments:overview",CHAMPIONS="page:tournaments:champions",WARGAMES="page:wargames:player",OPTIONS="page:options:options",HANDBOOK="handbook"}
Item("page:tournaments:champions")
local seen,n={},0
for id,body in xml:gmatch('<Binding name="DR_([A-Z]+)" category="BINDING_HEADER_DUELSREIMAGINED">%s*(.-)%s*</Binding>') do
    assert(not seen[id] and type(_G["BINDING_NAME_DR_"..id])=="string",id);seen[id]=true;n=n+1
    local invoke=assert(loadstring(body))
    if shown then run("") end
    local before=#actions;combat=true;invoke();assert(#actions==before and not shown,id.." combat");combat=false
    editing=true;invoke();assert(#actions==before and not shown,id.." edit");editing=false
    focus={};invoke();assert(#actions==before and not shown,id.." text");focus=nil
    if id=="HUD" then local old=enabled;invoke();assert(enabled~=old and #actions==before and not shown)
    else assert(expected[id],id);invoke();assert(Last()==expected[id],id) end
end
assert(n==12 and not seen.REVIEW and BINDING_HEADER_DUELSREIMAGINED=="Duels Reimagined")
for id in pairs(expected) do assert(seen[id],id) end
assert(seen.HUD)
if shown then run("") end
retail=false;local before=#actions;DuelsReimagined_InvokeBinding("WARGAMES");assert(#actions==before and not shown);retail=true
DuelsReimagined_InvokeBinding("UNKNOWN");assert(#actions==before and not shown)
print("Native addon keybinding dispatch: PASS (12 routes, combat, edit, text focus, client gating)")

-- Native binding captions must follow the saved override, not the client
-- locale at file load. Commands and binding IDs remain English identifiers.
do
    GetLocale=function()return "deDE" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",ns)
    local loc=ns.Localization
    assert(loc.Register("deDE",{["Open Duel Hall"]="Duellhalle öffnen"}))
    assert(loc.Register("ltLT",{["Open Duel Hall"]="Atverti dvikovų salę",["Display available commands."]="Rodyti komandas.",
        ["Finish combat or layout editing before opening the handbook."]="Pirma baik kovą arba sąsajos tvarkymą.",
        ["Layout unavailable"]="Sąsajos išdėstymas nepasiekiamas"}))
    local get=ns.Settings.Get
    ns.Settings.Get=function(k)if k=="addonLanguage" then return "ltLT" end;return get(k)end
    assert(loadfile("addon/DuelsReimagined/Core/Commands.lua"))("DuelsReimagined",ns)
    assert(BINDING_NAME_DR_HALL=="Duellhalle öffnen")
    assert(not loc.BindBindingName("SLASH_DUELSREIMAGINED1","unsafe"))
    assert(loc.Initialize() and BINDING_NAME_DR_HALL=="Atverti dvikovų salę")
    assert(SLASH_DUELSREIMAGINED1=="/duels" and BINDING_HEADER_DUELSREIMAGINED=="Duels Reimagined")
    ns.Settings.Get=get
    local dispatch=SlashCmdList.DUELSREIMAGINED
    output={};dispatch("help");assert(table.concat(output,"\n"):find("/duels help|r  |cffbfbfbfRodyti komandas.",1,true))
    ns.Handbook.Open=function()return false,"Finish combat or layout editing before opening the handbook." end
    dispatch("handbook");assert(output[#output]:find("Pirma baik kovą arba sąsajos tvarkymą.",1,true))
    ns.EditMode.Open=function()return false,"Layout unavailable" end
    dispatch("edit");assert(output[#output]:find("Sąsajos išdėstymas nepasiekiamas",1,true))
    DuelsReimagined_InvokeBinding("HALL");assert(Last()=="page:hall:overview")
    print("Native binding and command localization: PASS (saved override, stable IDs, authored failures)")
end

-- Load with real public command registration. No beta-only handlers may leak.
ns.DuelMeterResearch=nil
ns.UpdateNotices={GetBuild=function()return "1.0.0","release" end}
assert(loadfile("addon/DuelsReimagined/Core/Commands.lua"))("DuelsReimagined",ns)
output={};local public=SlashCmdList.DUELSREIMAGINED
public("help");local publicHelp=table.concat(output,"\n")
assert(publicHelp:find("/duels spectate tournament",1,true) and publicHelp:find("/duels spectate watch",1,true))
for _,name in ipairs({"inspect test","spectate test","spectate replay","finale test","finale stop","diagnostics meter","diagnostics meter status"})do
    assert(not publicHelp:find("/duels "..name.."|r",1,true))
    local count=#actions
    public(name)
    assert(#actions==count and output[#output]:find("Unknown command",1,true),name)
end
