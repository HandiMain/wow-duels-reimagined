local ns={}
local root="addon/DuelsReimagined/"
assert(loadfile(root.."Core/RuntimeSafety.lua"))("DR",ns)
assert(loadfile(root.."Core/CompetitiveScope.lua"))("DR",ns)
assert(loadfile(root.."Core/CommunitySharing.lua"))("DR",ns)
local S=ns.CommunitySharing
local function event()
    return {scope="TOURNAMENT",role="host",now=1900,event={id="E",state="open",client="retail",region="EU",ruleset="retail",faction="Alliance",organizer="Host-Realm",count=13,
        draft={name="Twilight Cup",location="Elwynn Forest",startUTC="2026-12-12 20:00",startAt=2000,registrationClosesAt=1950,capacity=16,bestOf=3,minLevel=0,maxLevel=0,rules="No consumables"}}}
end
local p=event()
local m=assert(S.FromProjection(p))
assert(S.HasChoice(m,"registration") and S.HasChoice(m,"spots") and S.HasChoice(m,"soon"))
local a=assert(S.Build(m,"registration","chat","Join us"))
assert(#a<=S.CHAT_BYTES and a:find("Duels Reimagined",1,true) and a:find("Host-Realm",1,true) and a:find("Tournaments > Browse",1,true))
assert(S.Build(m,"registration","discord",""):find("<t:2000:F>",1,true))
assert(S.Build(m,"registration","discord",""):find("https://github.com/HandiMain/wow-duels-reimagined",1,true))
p.event.count=16;m=assert(S.FromProjection(p));assert(not S.HasChoice(m,"registration") and not S.HasChoice(m,"spots"))
p.now=2050;m=assert(S.FromProjection(p));assert(S.HasChoice(m,"scheduled"))
p.event.state="cancelled";m=assert(S.FromProjection(p));assert(S.HasChoice(m,"cancelled") and not S.HasChoice(m,"registration"))
p.role="player";assert(not S.FromProjection(p))
p=event();p.scope="SIMULATED";assert(not S.FromProjection(p));p.scope="PRIVATE_TEST";assert(not S.FromProjection(p))
p=event();p.event.draft.name=string.rep("é",30);p.event.draft.location=string.rep("é",50)
m=assert(S.FromProjection(p));a=assert(S.Build(m,"registration","chat",string.rep("é",40)))
assert(#a<=S.CHAT_BYTES and a:find("Host-Realm",1,true) and not a:find("|",1,true))
p=event();m=assert(S.FromListing(p.event,p.now));assert(m.reported and S.Build(m,"spots","chat",""):find("reported",1,true))
p.bracket={state="running",rounds={{{a="A",b="B",state="ready"}}}};p.names={A="Frostblade",B="Ashwarden"}
m=assert(S.FromProjection(p));assert(S.HasChoice(m,"final") and S.Build(m,"final","chat",""):find("Frostblade vs Ashwarden",1,true))
p.held=true;assert(not S.FromProjection(p));p.held=false
p.bracket.state="completed";p.bracket.champion="A";assert(not S.FromProjection(p))
p.finalized=true;m=assert(S.FromProjection(p));assert(S.HasChoice(m,"champion"))
assert(S.FromArchive({scope="TOURNAMENT",board={scope="TOURNAMENT",event=p.event,bracket=p.bracket,names=p.names}}))
assert(not S.FromArchive({scope="SIMULATED",board={scope="TOURNAMENT",event=p.event,bracket=p.bracket,names=p.names}}))
assert(S.Build(S.Addon(),"addon","discord",""):find("Project:",1,true))
local combat,locked,draft,opened=false,false,nil,0
InCombatLockdown=function()return combat end
C_ChatInfo={InChatMessagingLockdown=function()return locked end,SendChatMessage=function()error("Must never send")end}
ChatFrameUtil={GetActiveWindow=function()return draft end,OpenChat=function(text)opened=opened+1;assert(text=="Duels Reimagined: test")end}
assert(S.OpenChat("Duels Reimagined: test") and opened==1)
draft={};assert(not S.OpenChat("Duels Reimagined: test") and opened==1);draft=nil
combat=true;assert(not S.OpenChat("Duels Reimagined: test"));combat=false
locked=true;assert(not S.OpenChat("Duels Reimagined: test"));locked=false
assert(not S.OpenChat("/say test") and not S.OpenChat("a\nb") and not S.OpenChat(string.rep("x",241)))
ChatFrameUtil=nil;ChatEdit_GetActiveWindow=function()return nil end;ChatFrame_OpenChat=function()opened=opened+1 end
assert(S.OpenChat("Duels Reimagined: test") and opened==2)
ChatEdit_GetActiveWindow=nil;assert(not S.OpenChat("Duels Reimagined: test"))
print("Community sharing: PASS (scope, event status, reports, byte bounds, native draft, combat/lockdown, no sends)")
