-- Mock-only Retail War Games. Not multiplayer proof.
local function Check(x,msg) if not x then error(msg,2) end end
local driver
CreateFrame=function()
 driver={events={}}
 function driver:RegisterEvent(e) self.events[e]=true end
 function driver:SetScript(e,fn) self[e]=fn end
 return driver
end
local now=100
GetTime=function() return now end
local function Advance() now=now+91 end
local inside=false
local war=false
IsWargame=function() return war end
Enum={PvPMatchState={Inactive=0,Waiting=1,StartUp=2,Engaged=3,PostRound=4,Complete=5}}
local matchState=1
C_PvP={GetActiveMatchState=function() return matchState end}
local checkTime=0
local checked=0
C_PartyInfo={GetReadyCheckTimeLeft=function() return checkTime end,
 GetReadyCheckStatus=function(unit) return unit=="player" and "ready" or "waiting" end,
 DoReadyCheck=function() checked=checked+1;checkTime=20 end}
IsInInstance=function() return inside,"arena" end
local leader=true
UnitIsGroupLeader=function() return leader end
local friends={
 {bnetAccountID=101,accountName="OneAccount",battleTag="One#1111"},
 {bnetAccountID=202,accountName="TwoAccount",battleTag="Two#2222"},
}
BNGetNumFriends=function() return 2 end
C_BattleNet={GetFriendAccountInfo=function(i) return friends[i] end}
friends[1].isOnline=true
friends[2].isOnline=false
local group={mode="party",complete=true,members={{name="One",unit="player"},{name="Two",unit="party1"}}}
local sends,spectates={},{}
StartWarGameByName=function(cmd) sends[#sends+1]=cmd end
StartSpectatorWarGame=function(...) spectates[#spectates+1]={...} end
local secret={}
issecretvalue=function(v) return v==secret end
InCombatLockdown=function()return false end
local enemySecret=false
UnitExists=function(unit) return unit=="arena1" and inside end
UnitName=function(unit) if enemySecret then return secret end
 return unit=="arena1" and "Opponent" or nil,"TheirRealm" end
UnitClass=function(unit) return "Mage","MAGE" end
local function Load(retail,refresh)
 local ns={Client={IsRetail=function() return retail end},Group={
 Refresh=refresh,GetSnapshot=function() return group end}}
 assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
 assert(loadfile("addon/DuelsReimagined/Core/WarGames.lua"))("DuelsReimagined",ns)
 return ns.WarGames
end
local W=Load(true)
Check(not W.PeerTestingEnabled() and not W.CanCommunicate(),"private peer gate locked")
Check(not W.CheckCaptain(),"no gated packet")
Check(#W.Brackets==3 and W.Brackets[3]==5,"full 5v5 bracket")
Check(W.GetConfig("player").tournamentRules==false and
  W.GetConfig("host").tournamentRules==false,"tournament mode defaults off")
Check(not W.SelectTournamentRules("host","true") and
  not W.SelectTournamentRules("unknown",true),"invalid tournament values rejected")
Check(W.GetConfig("host").tournamentRules==false,"bad input leaves mode off")
Check(W.GetReason("player")~=nil,"must require captain")
local maps=W.GetMaps()
Check(#maps>=16,"expanded Retail arena references")
Check(maps[1].name=="Nagrand Arena","preserve current arena selection")
Check(W.SelectCaptain("player",1,101),"known friend")
Check(W.GetReason("player")==nil,"ready 2v2")
local roster=W.GetFriends()
Check(roster[1].online==true and roster[2].online==false,
 "online and offline status from Blizzard is preserved")
Check(#sends==0 and #spectates==0,"no automatic requests")
local ok,msg=W.Request("player")
Check(ok and sends[1]=="OneAccount nagrand 0","default Retail challenge")
Check(msg:find("not confirmed",1,true)~=nil,"never claim entry")
Check(not W.Request("player") and #sends==1,"duplicate challenge suppressed")
Advance()
Check(W.GetMessage("player"):find("timeout",1,true)~=nil,"expiry is not rejection or acceptance")
Check(W.ReadyCheck() and checked==1,"explicit native ready check")
Check(not W.ReadyCheck() and checked==1,"no duplicate ready check")
local readiness=W.GetReadiness()
Check(readiness.rows[1]=="Ready" and readiness.rows[2]=="Waiting" and not readiness.allReady,"native per-member response")
checkTime=0
Check(not W.GetReadiness().allReady,"no inferred ready after expiry")
Check(W.SelectTournamentRules("player",true),"enable player tournament mode")
Check(W.GetConfig("player").tournamentRules==true and
  W.GetConfig("host").tournamentRules==false,"independent player and host state")
ok,msg=W.Request("player")
Check(ok and sends[2]=="OneAccount nagrand 1","player tournament request payload")
Advance()
Check(W.SelectTournamentRules("player",false),"player toggle returns to off")
Check(not W.SelectCaptain("host",1,999),"reject unknown ID")
Check(W.SelectCaptain("host",1,101),"first host captain")
Check(W.GetCaptain("host",1).id==101,"team 1 selection")
Check(W.GetCaptain("host",2)==nil,"team 2 must remain unselected")
Check(W.GetReason("host"):find("both captains",1,true)~=nil,
 "unselected captain cannot silently inherit team 1")
Check(W.SelectCaptain("host",2,101),"duplicate can be selected")
Check(W.GetReason("host"):find("different",1,true)~=nil,
 "must reject matching captains")
Check(W.SelectCaptain("host",2,202),"second captain")
Check(W.GetCaptain("host",1).id==101 and W.GetCaptain("host",2).id==202,
 "two team captains are independent")
Check(W.SelectCaptain("host",2,nil),"clear captain 2")
Check(W.GetCaptain("host",2)==nil and W.GetCaptain("host",1).id==101,
 "clearing team 2 preserves team 1")
Check(W.SelectCaptain("host",2,202),"restore captain 2")
Check(W.SelectBracket("host",5),"5v5 spectator setup")
Check(W.GetReason("host"):find("offline",1,true)~=nil,"known offline captain blocks challenge")
friends[2].isOnline=true;W.InvalidateFriends()
Check(W.GetReason("host")==nil,"two BNet captains ready")
-- Both request types and the ready check must reject unknown combat state
-- before touching native actions, even when every other prerequisite is met.
local combatAPI,accessAPI=InCombatLockdown,canaccessvalue
local function BlockedCombat(label)
    local playerCount,hostCount,readyCount=#sends,#spectates,checked
    Check(W.GetReason("player")~=nil and W.GetReason("host")~=nil,label..": request preflight")
    Check(W.GetReadyCheckReason()~=nil,label..": ready preflight")
    Check(not W.Request("player") and not W.Request("host") and not W.ReadyCheck(),label..": actions refused")
    Check(#sends==playerCount and #spectates==hostCount and checked==readyCount,label..": zero native calls")
end
for _,v in ipairs({true,secret,0,"false"})do
    InCombatLockdown=function()return v end;BlockedCombat("unsafe combat value")
end
InCombatLockdown=function()return nil end;BlockedCombat("nil combat value")
InCombatLockdown=function()error("combat read failure")end;BlockedCombat("failed combat read")
InCombatLockdown=nil;BlockedCombat("missing combat API")
InCombatLockdown=combatAPI;canaccessvalue=function(v)return v~=false end
BlockedCombat("inaccessible false")
canaccessvalue=accessAPI
Check(W.GetReason("player")==nil and W.GetReason("host")==nil and W.GetReadyCheckReason()==nil,
    "explicit readable false restores native preflight")
ok,msg=W.Request("host")
Check(ok and #spectates==1,"only button requests spectator")
Check(spectates[1][1]==101 and spectates[1][2]==202 and
 spectates[1][3]==5 and spectates[1][4]=="Nagrand Arena" and
 spectates[1][5]==false,"default spectator API arguments")
Advance()
Check(W.SelectTournamentRules("host",true),"enable spectator tournament mode")
Check(W.GetConfig("host").tournamentRules==true and
  W.GetConfig("player").tournamentRules==false,"host state independent of player")
ok,msg=W.Request("host")
Check(ok and #spectates==2 and spectates[2][5]==true,
  "spectator tournament request payload")
Advance()
Check(W.SelectTournamentRules("host",false),"host toggle returns to off")
Check(not W.SelectBracket("player",4),"reject fake bracket")
Check(not W.SelectMap("player",999),"reject unknown map")
leader=false
Check(W.GetReason("player")~=nil,"leader required")
leader=true
W.SelectBracket("player",5)
Check(W.GetReason("player"):find("exactly 5",1,true)~=nil,"exact 5v5 group")
W.SelectBracket("player",2)
inside=true
Check(W.InArena(),"arena detected")
Check(W.GetMatchStatus()=="ordinary_arena","ordinary arena not War Game")
war=true;matchState=2
Check(W.GetMatchStatus()=="preparing","observed War Game preparation")
matchState=3;Check(W.GetMatchStatus()=="engaged","observed active match")
matchState=5;Check(W.GetMatchStatus()=="complete","observed completion only")
war=false
local opponents=W.GetOpponents()
Check(opponents[1].name=="Opponent-TheirRealm" and
 opponents[1].classFile=="MAGE","real revealed opponent")
Check(opponents[5]==nil,"do not invent fifth enemy")
enemySecret=true
Check(W.GetOpponents()[1]==nil,"secret opponent not read")
enemySecret=false
Check(W.GetReason("player"):find("unavailable inside an arena",1,true)~=nil,
 "setup cannot request inside match")
inside=false
Check(not W.InArena(),"setup resumes outside arena")
local fn=StartWarGameByName
StartWarGameByName=function() error("blocked") end
ok,msg=W.Request("player")
Check(not ok and #sends==2,"API failure not a successful match")
StartWarGameByName=function()return secret end
ok,msg=W.Request("player")
Check(not ok and #sends==2,"unreadable API result not a successful request")
StartWarGameByName=fn
local updates=0
local unsubscribe=W.Subscribe(function() updates=updates+1 end)
driver.OnEvent(driver,"PLAYER_ENTERING_WORLD")
Check(updates==1,"events refresh view")
unsubscribe()
driver.OnEvent(driver,"ZONE_CHANGED_NEW_AREA")
Check(updates==1,"view unsubscribe")
-- One friend is not an implicit captain for BOTH teams.
local oldNumber=BNGetNumFriends
BNGetNumFriends=function() return 1 end
local oneFriend=Load(true)
Check(oneFriend.SelectCaptain("host",1,101),"one-friend captain selection")
Check(oneFriend.GetCaptain("host",1).id==101,"one friend captain one")
Check(oneFriend.GetCaptain("host",2)==nil,"one friend cannot become captain two")
Check(oneFriend.GetReason("host"):find("both captains",1,true)~=nil,
 "one-friend challenge stays disabled")
BNGetNumFriends=oldNumber
-- An arena explicitly reported by Retail is appended without changing the
-- fallback indexes; a battleground is not accepted as an arena.
GetNumWarGameTypes=function() return 2 end
GetWarGameTypeInfo=function(i)
 if i==1 then return "Example Future Arena","ARENA",false,0,2,10,false end
 return "Example Battleground","BATTLEGROUND",false,0,2,20,false
end
local updated=Load(true)
local liveMaps=updated.GetMaps()
Check(#liveMaps>=17 and liveMaps[#liveMaps].name=="Example Future Arena",
 "new arena reported by client is included")
Check(updated.SelectMap("host",#liveMaps),"selecting new client arena works")
Check(updated.GetMaps()[#liveMaps].keyword=="Example Future Arena",
 "use unambiguous full map name for reported arenas")
GetNumWarGameTypes=nil
GetWarGameTypeInfo=nil
local forever=Load(false)
Check(forever.GetReason("host"):find("Retail only",1,true)~=nil,
 "runtime Forever safety")
print("War Games runtime contracts: PASS")

-- Cancel request timeout as soon as the observed arena transition consumes it.
local requestTimers={}
C_Timer={NewTimer=function(delay,callback)
    local t={call=callback,cancelled=false}
    function t:Cancel()self.cancelled=true end
    requestTimers[#requestTimers+1]=t;return t
end}
inside=false;war=false
local isolated=Load(true)
Check(isolated.SelectCaptain("player",1,101),"fresh captain")
Check(isolated.Request("player"),"start isolated request")
local ticket=requestTimers[1]
Check(isolated.GetDiagnosticResources().timers==1,"request timer is counted")
inside=true;war=true;isolated.Refresh()
Check(ticket.cancelled and isolated.GetDiagnosticResources().pending==0 and isolated.GetDiagnosticResources().timers==0,"arena entry cancels request timer")
ticket.call()
Check(isolated.GetDiagnosticResources().pending==0,"old callback cannot restore request")
inside=false;war=false
C_Timer=nil

-- Battle.net cache ownership, expiry and recovery from partial API data.
do
    local old=C_BattleNet.GetFriendAccountInfo
    local reads=0;local missing=false
    C_BattleNet.GetFriendAccountInfo=function(i)
        reads=reads+1
        if missing and i==2 then return nil end
        return old(i)
    end
    local cache=Load(true)
    local list=cache.GetFriends();local calls=reads
    Check(cache.SelectCaptain("player",1,101),"select cached captain")
    local captain=cache.GetCaptain("player",1);captain.accountName="tampered"
    list[1].accountName="tampered"
    Check(cache.GetCaptain("player",1).accountName=="OneAccount" and reads==calls,"cached records are isolated")
    now=now+11;cache.GetFriends();Check(reads>calls,"cache expires even without friend event")
    missing=true;cache.InvalidateFriends()
    Check(#cache.GetFriends()==1,"partial snapshot is readable")
    missing=false;now=now+1
    Check(#cache.GetFriends()==2,"partial snapshot retries promptly")
    C_BattleNet.GetFriendAccountInfo=old
end

-- C37: refresh debounce only while a consumer or outstanding request exists.
do
    local old=C_Timer;local timers={}
    C_Timer={NewTimer=function(delay,fn)
        local t={delay=delay,fn=fn};function t:Cancel()self.cancelled=true end
        timers[#timers+1]=t;return t
    end}
    inside=false;war=false
    local engine=Load(true)
    driver.OnEvent(driver,"GROUP_ROSTER_UPDATE")
    Check(#timers==0,"closed War Games setup sleeps")
    local notices=0
    local off=engine.Subscribe(function()notices=notices+1 end)
    driver.OnEvent(driver,"GROUP_ROSTER_UPDATE");driver.OnEvent(driver,"READY_CHECK")
    Check(#timers==1 and engine.GetDiagnosticResources().refreshTimers==1,"visible setup coalesces")
    off();Check(timers[1].cancelled and engine.GetDiagnosticResources().refreshTimers==0,"closed setup cancels debounce")
    timers[1].fn();Check(notices==0,"stale refresh is inert")
    Check(engine.SelectCaptain("player",1,101) and engine.Request("player"),"request starts")
    driver.OnEvent(driver,"PLAYER_ENTERING_WORLD")
    Check(engine.GetDiagnosticResources().refreshTimers==1,"request keeps world wake")
    inside=true;war=true;timers[#timers].fn()
    Check(engine.GetDiagnosticResources().pending==0 and engine.GetDiagnosticResources().timers==0,"closed-page arena entry clears request")
    inside=false;war=false;C_Timer=old
end

-- A roster can change between drawing the button and clicking it.
do
    local oldGroup=group
    for _,size in ipairs({2,3,5}) do
        group={mode="party",complete=true,members={}}
        for i=1,size do group.members[i]={unit=i==1 and "player" or "party"..(i-1),online=true} end
        local change
        local e=Load(true,function()if change then change() end end)
        assert(e.SelectCaptain("player",1,101) and e.SelectBracket("player",size))
        assert(e.SelectCaptain("host",1,101) and e.SelectCaptain("host",2,202) and e.SelectBracket("host",size))
        local n,h=#sends,#spectates
        Check(not e.GetReason("player"),"initial team ready")
        change=function()group.members[size].online=false end
        Check(not e.Request("player") and #sends==n,"last-second offline teammate")
        change=function()group.stale=true end
        Check(not e.ReadyCheck(),"last-second roster loss")
        group.stale=false;group.members[size].online=true;change=nil
        assert(e.Request("player") and #sends==n+1)
        Check(not e.Request("host") and #spectates==h,"same lock across pages")
        Advance();assert(e.Request("host") and spectates[h+1][3]==size)
        Check(not e.Request("player") and #sends==n+1,"host lock covers players")
        Advance()
    end
    group=oldGroup
end
do
    local e=Load(true)
    assert(e.SelectCaptain("player",1,101) and e.SelectCaptain("host",1,101) and e.SelectCaptain("host",2,202))
    local instance,ready=IsInInstance,C_PartyInfo.DoReadyCheck
    local n,h,r=#sends,#spectates,checked
    for _,fn in ipairs({function()error("loading")end,function()return true,secret end,function()return nil end}) do
        IsInInstance=fn
        Check(not e.Request("host") and not e.Request("player") and not e.ReadyCheck(),"unknown location")
    end
    IsInInstance=instance
    Check(#sends==n and #spectates==h and checked==r,"no actions during loading")
    C_PartyInfo.DoReadyCheck=function()return false end
    Check(not e.ReadyCheck(),"ready check refusal")
    C_PartyInfo.DoReadyCheck=ready
    local old=canaccessvalue
    canaccessvalue=function(value)return value~=friends[1] end
    Check(not e.Request("player") and not e.Request("host"),"restricted friend record")
    canaccessvalue=old
    C_BattleNet.GetFriendNumGameAccounts=function()return 1 end
    C_BattleNet.GetFriendGameAccountInfo=function()return nil end
    e.InvalidateFriends()
    Check(e.GetCaptain("player",1).wow==nil,"missing game account is unknown")
    C_BattleNet.GetFriendGameAccountInfo=function()return {isOnline=true,clientProgram="WoW"} end
    now=now+1
    Check(e.GetCaptain("player",1).wow==true,"partial game list recovers")
    C_BattleNet.GetFriendNumGameAccounts=nil;C_BattleNet.GetFriendGameAccountInfo=nil
    for _,m in ipairs(updated.GetMaps()) do if m.name=="Example Future Arena" then assert(m.clientReported) end end
    GetNumWarGameTypes=function()return 1 end
    GetWarGameTypeInfo=function()return "Nagrand Arena","ARENA",false,0,2,10,false end
    local maps=Load(true)
    assert(maps.GetMaps()[1].clientReported)
    GetWarGameTypeInfo=function()return "Dalaran Sewers","ARENA",false,0,2,10,false end
    driver.OnEvent(driver,"PLAYER_ENTERING_WORLD")
    Check(not maps.GetMaps()[1].clientReported and maps.GetMaps()[4].clientReported,"clear stale arena labels")
end
print("War Games request races and partial client data: PASS (2v2, 3v3, 5v5)")
