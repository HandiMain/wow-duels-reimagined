-- SIMULATED event-order contracts, never live gameplay evidence.
local function Check(ok,why) if not ok then error(why,2) end end
local path="addon/DuelsReimagined/Core/"
local HIDDEN={}
local function Setup(interface,missing,formats,widgetTest)
    local t, timers, frames, hooks=0,{},{},{}
    local people={
        player={name="Alpha",second=interface==16001 and "Ash" or "Home",guid="Player-1"},
        target={name="Beta",second=interface==16001 and "Oak" or "Other",guid="Player-2"},
    }
    _G.GetBuildInfo=function() return "mock","mock","mock",interface end
    _G.GetTime=function() return t end
    _G.issecretvalue=function(v) return v==HIDDEN end
    _G.UNKNOWNOBJECT="Unknown"
    _G.Constants={CharacterNameSeparatorConsts={CHARACTERNAME_SURNAME_SEPARATOR=" "}}
    _G.UnitIsPlayer=function(unit) return people[unit]~=nil end
    _G.UnitName=function(unit)
        local p=people[unit]
        if p and p.hidden then return HIDDEN,HIDDEN end
        return p and p.name,p and p.second
    end
    _G.UnitFullName=UnitName
    _G.UnitLevel=function(unit)return unit=="player" and 50 or unit=="target" and 40 or HIDDEN end
    _G.UnitGUID=function(unit) return people[unit] and people[unit].guid end
    _G.UnitClass=function(unit) local p=people[unit];return p and p.class,p and p.class end
    _G.UnitFactionGroup=function(unit) return people[unit] and "Alliance" end
    _G.GetNormalizedRealmName=function() return "Home" end
    _G.DUEL_COUNTDOWN=formats and formats[1] or "Duel starting: %d"
    _G.DUEL_WINNER_KNOCKOUT=formats and formats[2] or "%1$s has defeated %2$s in a duel"
    _G.DUEL_WINNER_RETREAT=formats and formats[3] or "%2$s has fled from %1$s in a duel"
    _G.CreateFrame=function()
        local f={events={},scripts={}}
        function f:RegisterEvent(event)
            if event==missing then error("unknown mock event") end
            self.events[event]=true
        end
        function f:UnregisterAllEvents() self.events={} end
        function f:SetScript(k,fn) self.scripts[k]=fn end
        frames[#frames+1]=f
        return f
    end
    _G.C_Timer={After=function(delay,fn) timers[#timers+1]={at=t+delay,fn=fn} end}
    local launches=0
    local map,subZone=interface==16001 and 1429 or 37,"Outdoor"
    local nativeAreaRefusal=false
    _G.C_Map={GetBestMapForUnit=function(unit)assert(unit=="player");return map end}
    _G.GetSubZoneText=function()return subZone end
    _G.SPELL_FAILED_NO_DUELING="Localized no-dueling message"
    local range=true
    local combat=false
    local rangeCalls=0
    _G.InCombatLockdown=function() if combat=="error" then error("combat unavailable") end;return combat end
    local targetCombat=false
    local dead={player=false,target=false}
    _G.UnitIsDeadOrGhost=function(unit)return dead[unit] end
    _G.UnitAffectingCombat=function(unit) assert(unit=="target");return targetCombat end
    _G.CheckInteractDistance=function(unit,index) rangeCalls=rangeCalls+1;assert(unit=="target" and index==3);return range end
    _G.ERR_DUEL_REQUESTED="Duel requested";_G.ERR_DUEL_CANCELLED="Duel canceled"
    _G.ERR_TOO_FAR_TO_INTERACT="Too far"
    _G.StartDuel=function(unit,exact)
        if not widgetTest then error("detector must never invoke StartDuel without a click") end
        assert(exact==true)
        launches=launches+1
        if nativeAreaRefusal then
            local frame=frames[#frames]
            frame.scripts.OnEvent(frame,"UI_ERROR_MESSAGE",0,_G.SPELL_FAILED_NO_DUELING)
        end
        if hooks.StartDuel then hooks.StartDuel(unit) end
    end
    _G.hooksecurefunc=function(name,fn) hooks[name]=fn end
    local ns={CompetitiveLifecycle={RankedAvailability=function()return widgetTest==true end}}
    for _,file in ipairs({"RuntimeSafety.lua","Client.lua","Group.lua","DuelDetection.lua"}) do
        assert(loadfile(path..file))("DuelsReimagined",ns)
    end
    local f=frames[#frames]
    local function Fire(event,value)
        if f and f.events[event] and f.scripts.OnEvent then
            f.scripts.OnEvent(f,event,value)
        end
    end
    local function Advance(seconds)
        local target=t+seconds
        while true do
            local best
            for i,job in ipairs(timers) do
                if job.at<=target and (not best or job.at<timers[best].at) then best=i end
            end
            if not best then break end
            local job=table.remove(timers,best)
            t=job.at; job.fn()
        end
        t=target
    end
    return {D=ns.DuelDetection,G=ns.Group,fire=Fire,advance=Advance,setShowdown=function(series)ns.ShowdownSession=series end,
        hooks=hooks,people=people,driver=f,launches=function()return launches end,
        setCombat=function(v)combat=v end,rangeCalls=function()return rangeCalls end,
        setRange=function(v)range=v end,setTargetCombat=function(v)targetCombat=v end,setDead=function(unit,v)dead[unit]=v end,
        setArea=function(id,sub)map,subZone=id,sub end,setNativeAreaRefusal=function(v)nativeAreaRefusal=v end}
end
local function Snap(x)
    local s=x.D.GetSnapshot()
    Check(x.D.IsIdleForPresentation()==(s.state=="idle" and not s.active and not s.challenge),
        "scalar presentation guard matches snapshot across detector transitions")
    return s
end
local function Msg(x,text) x.fire("CHAT_MSG_SYSTEM",text) end
local function Begin(x,opponent)
    x.fire("DUEL_REQUESTED",opponent or "Beta-Other")
    Msg(x,"Duel starting: 3")
end

-- Retail: evidence in both orders, no dependence on combat.
local x=Setup(120105)
Check(Snap(x).state=="idle","ready on supported Retail mock")
Check(x.G.ReadPlayerIdentity("target").fullName=="Beta-Other","reuse roster realm identity")
local notifications=0
local remove=x.D.Subscribe(function(s)
    notifications=notifications+1
    if s.active then s.active.id=999 end
end)
x.D.Subscribe(function() error("deliberate listener failure") end)
x.fire("DUEL_REQUESTED","Beta-Other")
local rev=Snap(x).revision
x.fire("DUEL_REQUESTED","Beta-Other")
Check(Snap(x).revision==rev,"duplicate challenge does not notify twice")
x.fire("PLAYER_REGEN_DISABLED")
Check(Snap(x).state=="challenge" and not Snap(x).active,"combat is not a duel")
Msg(x,"Duel starting: 3")
local id=Snap(x).active.id
Check(Snap(x).state=="accepted" and id==1,"countdown accepted once")
Msg(x,"Duel starting: 3")
Msg(x,"Duel starting: 2")
Msg(x,"Duel starting: 1")
Check(Snap(x).active.id==id,"all countdown messages same cycle")
Msg(x,"Gamma has defeated Delta in a duel")
Check(Snap(x).state=="accepted","nearby spectator result ignored")
Msg(x,"Alpha has defeated Beta-WrongRealm in a duel")
Check(Snap(x).state=="accepted","explicit mismatched opponent realm ignored")
x.fire("DUEL_FINISHED")
Check(Snap(x).state=="finishing","finish before result waits")
Msg(x,"Alpha has defeated Beta-Other in a duel")
local last=Snap(x).last
Check(last.levelGap==-10,"use opponent WoW level minus player level")
Check(last.outcome=="won" and last.outcomeObserved and last.finishObserved
    and last.resultObserved and last.opponent.guid=="Player-2" and
    last.scope=="LOCAL" and last.rankEligible==false,"local knockout win")
rev=Snap(x).revision
Msg(x,"Alpha has defeated Beta-Other in a duel")
x.fire("DUEL_FINISHED")
x.advance(3)
Check(Snap(x).revision==rev and Snap(x).last.id==id,"duplicate result and finish do not create records")
last.opponent.display="bad"
Check(Snap(x).last.opponent.display~="bad","snapshot copy isolation")
remove()
local n=notifications
Begin(x)
Msg(x,"Beta-Other has defeated Alpha in a duel")
Check(Snap(x).state=="finishing" and Snap(x).active.result.outcome=="lost",
    "result before finish is pending")
x.fire("DUEL_FINISHED")
Check(Snap(x).last.outcome=="lost" and Snap(x).last.id==2,"local knockout loss")
Check(notifications==n,"unsubscribe works")

Begin(x)
Msg(x,"Alpha has fled from Beta-Other in a duel")
x.fire("DUEL_FINISHED")
Check(Snap(x).last.outcome=="fled","self fled is separate outcome")
Begin(x)
x.fire("DUEL_FINISHED")
Msg(x,"Beta-Other has fled from Alpha in a duel")
Check(Snap(x).last.outcome=="they_fled","opponent fled is separate outcome")

-- Invalid and incomplete evidence never becomes a verified local result.
x=Setup(120105)
x.fire("DUEL_REQUESTED","Beta-Other")
x.fire("DUEL_FINISHED")
Check(Snap(x).state=="idle" and not Snap(x).last,"cancelled challenge is not a duel")
Msg(x,"Alpha has defeated Beta-Other in a duel")
Check(not Snap(x).last,"orphan result ignored")
x.fire("DUEL_REQUESTED","Beta-Other")
x.advance(91)
Check(Snap(x).state=="idle" and not Snap(x).last,"stale challenge expires without record")
Begin(x)
x.fire("DUEL_FINISHED")
x.advance(3)
Check(Snap(x).last.outcome=="unknown" and not Snap(x).last.outcomeObserved,
    "finish without result is unresolved")
Begin(x)
Msg(x,"Alpha has defeated Beta-Other in a duel")
x.advance(3)
Check(Snap(x).last.outcome=="unknown" and Snap(x).last.reason=="finish_not_observed",
    "result without finish is unresolved")
Begin(x)
Msg(x,"Alpha has defeated Beta-Other in a duel")
Msg(x,"Beta-Other has defeated Alpha in a duel")
x.fire("DUEL_FINISHED")
Check(Snap(x).last.outcome=="unknown" and Snap(x).last.conflict,
    "conflicting evidence before finish is unresolved")
Begin(x)
x.fire("PLAYER_ENTERING_WORLD")
Check(Snap(x).last.reason=="world_transition" and not Snap(x).last.outcomeObserved,
    "loading screen does not manufacture outcome")
Begin(x)
x.fire("DUEL_FINISHED")
Msg(x,HIDDEN)
x.advance(3)
Check(Snap(x).last.outcome=="unknown","secret system message never parsed")

-- Fresh challenge, repeated opponent and timer isolation.
x=Setup(120105)
Begin(x)
x.fire("DUEL_FINISHED")
Msg(x,"Alpha has defeated Beta-Other in a duel")
Begin(x)
local fresh=Snap(x).active.id
x.advance(3)
Check(Snap(x).active.id==fresh,"old finish timer cannot clear new duel")
Msg(x,"Beta-Other has defeated Alpha in a duel")
x.fire("DUEL_FINISHED")
Check(Snap(x).last.id==fresh and Snap(x).last.outcome=="lost","rapid rematch separate cycle")
x.hooks.StartDuel("target")
Check(Snap(x).challenge.opponent.guid=="Player-2" and
    Snap(x).challenge.direction=="outgoing","outgoing unit hook is only attempt")
x.fire("DUEL_FINISHED")
x.hooks.StartDuel("player")
Check(Snap(x).state=="idle","targeting cursor not mistaken for challenge")
x.hooks.StartDuel("Beta-Other")
Check(Snap(x).challenge.opponent.guid=="Player-2","visible explicit name resolved")
x.fire("DUEL_FINISHED")
x.hooks.StartDuel("Nonexistent")
Check(Snap(x).challenge.opponent==nil,"failed name does not borrow current target")
x.fire("DUEL_FINISHED")

-- Countdown/result may be local even if the challenge was not captured.
x=Setup(120105)
Msg(x,"Duel starting: 3")
Check(Snap(x).active.kind=="unclassified" and not Snap(x).active.opponent,
    "missing challenge stays unknown identity")
x.fire("DUEL_FINISHED")
Msg(x,"Alpha has defeated Beta-Other in a duel")
Check(Snap(x).last.outcomeObserved and Snap(x).last.kind=="unclassified",
    "countdown + matching local finish/result can recover identity")
Check(not Snap(x).last.rankEligible,"unclassified never rank eligible")

-- Incoming Retail: the native request may have no realm, and the accepting
-- player need not target the challenger. Retain the same verified metadata.
x=Setup(120105)
x.people.target={name="Unrelated",second=nil,guid="Player-5"}
x.people.nameplate7={name="Beta",guid="Player-2",class="MONK"}
x.fire("DUEL_REQUESTED","Beta")
local incoming=Snap(x).challenge
Check(incoming.opponent.guid=="Player-2" and incoming.opponent.display=="Beta-Home"
    and incoming.opponent.metadata.class=="MONK","same-realm incoming nameplate identity")
rev=Snap(x).revision;x.fire("DUEL_REQUESTED","Beta")
Check(Snap(x).revision==rev,"short-name duplicate request does not replace challenge")
Msg(x,"Duel starting: 3");x.people.nameplate7=nil
Msg(x,"Beta has defeated Alpha in a duel");x.fire("DUEL_FINISHED")
last=Snap(x).last
Check(last.direction=="incoming" and last.outcome=="lost" and last.opponent.guid=="Player-2"
    and last.opponent.metadata.class=="MONK" and last.opponent.metadata.realm=="Home"
    and not last.rankEligible,"defender retains identity and class without targeting")
x=Setup(120105);x.people.target=nil
x.fire("DUEL_REQUESTED","Beta")
Check(not Snap(x).challenge.opponent.guid,"unreadable incoming identity stays unresolved")
x.people.nameplate4={name="Beta",guid="Player-2",class="MONK"}
x.advance(.3)
Check(Snap(x).challenge.opponent.guid=="Player-2","pending incoming identity recovers once")
x.fire("DUEL_FINISHED");x.advance(2)
Check(Snap(x).state=="idle","recovery timer cannot reopen a cancelled invitation")
x=Setup(120105);x.people.target=nil
Begin(x,"Beta")
x.people.nameplate3={name="Beta",guid="Player-2",class="MONK"}
Msg(x,"Duel starting: 2");x.people.nameplate3=nil
Msg(x,"Beta has defeated Alpha in a duel");x.fire("DUEL_FINISHED")
Check(Snap(x).last.opponent.guid=="Player-2" and not Snap(x).last.rankEligible,
    "late countdown identity enriches local history without ranked evidence")
x=Setup(120105)
x.people.nameplate1={name="Beta",guid="Player-4"}
Begin(x,"Beta")
Check(not Snap(x).active.opponent.guid,"same-name cross-realm ambiguity stays unresolved")
Msg(x,"Beta has defeated Alpha in a duel");x.fire("DUEL_FINISHED")
Check(Snap(x).last.outcome=="lost" and not Snap(x).last.opponent.guid,
    "ambiguous result does not invent opponent identity")
x=Setup(120105)
x.people.target={name="Beta",guid="Player-2"}
_G.UnitFullName=function(unit) if unit=="target" then return HIDDEN,HIDDEN end;return UnitName(unit) end
Begin(x,"Beta")
Check(not Snap(x).active.opponent.guid,"secret realm is not assumed to be home")

-- Cross-realm short-name ambiguity cannot identify roles.
x=Setup(120105)
x.people.target={name="Alpha",second="Other",guid="Player-3"}
Begin(x,"Alpha-Other")
Msg(x,"Alpha has defeated Alpha-Other in a duel")
Check(Snap(x).state=="accepted","ambiguous short name rejected")
x.fire("DUEL_FINISHED")
Msg(x,"Alpha-Home has defeated Alpha-Other in a duel")
Check(Snap(x).last.outcome=="won","explicit distinct realms distinguish same first name")

-- Forever: actual surname normalization and reordered localized placeholders.
x=Setup(16001,nil,{"Comienza: %d","%2$s pierde ante %1$s!","%2$s huye de %1$s."})
Check(x.G.ReadPlayerIdentity("player").fullName=="Alpha Ash","Forever uses surnames")
x.fire("DUEL_REQUESTED","Beta-Oak")
Msg(x,"Comienza: 3")
Msg(x,"Beta Oak pierde ante Alpha Ash!")
x.fire("DUEL_FINISHED")
Check(Snap(x).last.outcome=="won" and Snap(x).last.opponent.guid=="Player-2",
    "localized reordered fields and hyphen/space surnames")
x.fire("DUEL_REQUESTED","Beta-Oak")
Msg(x,"Comienza: 3")
x.fire("DUEL_FINISHED")
Msg(x,"Alpha Ash huye de Beta Oak.")
Check(Snap(x).last.outcome=="fled","localized retreat uses winner and loser order")
local previous=Snap(x).last.id
x.fire("DUEL_TO_THE_DEATH_REQUESTED","Beta-Oak")
Msg(x,"Comienza: 3")
Msg(x,"Beta Oak pierde ante Alpha Ash!")
x.fire("DUEL_FINISHED")
Check(Snap(x).last.id==previous and Snap(x).state=="idle","known death duel excluded")
x.fire("DUEL_REQUESTED","Beta-Oak")
Msg(x,"Comienza: 3")
Check(Snap(x).active~=nil,"ordinary duel resumes after exclusion")
x.fire("DUEL_FINISHED")
x.advance(3)
Check(#Snap(x).trace<=24,"diagnostic trace bounded")

x=Setup(999)
Check(Snap(x).state=="unavailable","unsupported client fails closed")
x=Setup(120105,"DUEL_FINISHED")
Check(Snap(x).state=="unavailable" and not Snap(x).capabilities.finish,
    "missing required event fails closed")
x=Setup(120105,nil,{"bad %f","%s vs %s","%2$s fled %1$s"})
Check(Snap(x).state=="unavailable","unsupported format fails closed")
-- Exercise the actual in-game solo command suite, not a separate copy.
for _,interface in ipairs({16001,120105}) do
    local live=Setup(interface)
    local kind=interface==16001 and "forever" or "retail"
    local ns={DuelDetection=live.D,Client={Kind=function() return kind end}}
    assert(loadfile("tools/community/fixtures/DuelSelfTest.lua"))("DuelsReimagined",ns)
    live.fire("DUEL_REQUESTED",kind=="forever" and "Beta Oak" or "Beta-Other")
    local before=live.D.GetSnapshot()
    local originalClock,originalFrame,originalTimer=GetTime,CreateFrame,C_Timer
    local count=0
    local remove=live.D.Subscribe(function() count=count+1 end)
    local passed,failed=ns.DuelSelfTest.Run(function(line)
        if line:find("FAIL ",1,true) then print(line) end
    end,true)
    -- 21 shared cases + one missing-API case per client, plus language and isolation.
    Check(passed==46 and failed==0,"in-game solo suite failed: "..passed.."/"..failed)
    local after=live.D.GetSnapshot()
    Check(count==0 and before.revision==after.revision and after.state=="challenge",
        "simulation altered live challenge or notified live subscribers")
    Check(GetTime==originalClock and CreateFrame==originalFrame and C_Timer==originalTimer,
        "simulation replaced global APIs")
    remove()
    local again,bad=ns.DuelSelfTest.Run(function() end)
    Check(again==passed and bad==0,"repeat suite did not isolate state")
end
print("Duel detection simulated lifecycle contracts: PASS")

-- Explicit launch uses a synchronous one-use origin; native events never inherit it.
for _,interface in ipairs({120105,16001}) do
    local x=Setup(interface,nil,nil,true)
    _G.InCombatLockdown=function()return false end
    Check(not x.D.LaunchWidgetChallenge(true,"Wrong GUID") and x.launches()==0,"changed target must not launch")
    Check(x.D.LaunchWidgetChallenge(true,"Player-2") and x.launches()==1,"explicit widget launch")
    Check(Snap(x).challenge.rankedWidget==true,"widget origin observed")
    x.hooks.StartDuel("target")
    Check(not Snap(x).challenge.rankedWidget,"native duplicate invalidates ranked origin")
    Msg(x,"Duel starting: 3")
    Check(not Snap(x).active.rankedWidget,"native countdown cannot inherit rank")
    x=Setup(interface,nil,nil,true)
    x.hooks.StartDuel("target")
    Check(not Snap(x).challenge.rankedWidget and x.launches()==0,"ordinary native command unranked")
    x=Setup(interface,nil,nil,true)
    Check(x.D.LaunchWidgetChallenge(false,"Player-2") and not Snap(x).challenge.rankedWidget,"widget unranked remains unranked")
end
print("Widget origin and native challenge isolation: PASS")

for _,interface in ipairs({120105,16001}) do
    local x=Setup(interface,nil,nil,true)
    x.setRange(false)
    Check(not x.D.LaunchWidgetChallenge(false,"Player-2") and x.launches()==0,"out of range does not launch")
    x.setRange(HIDDEN)
    Check(not x.D.LaunchWidgetChallenge(false,"Player-2") and x.launches()==0,"secret range fails closed")
    x.setRange(true)
    for _,ranked in ipairs({false,true}) do
        x.setTargetCombat(true)
        local ok,why=x.D.LaunchWidgetChallenge(ranked,"Player-2")
        Check(not ok and why=="target_combat" and x.launches()==0,"busy target must not launch")
        x.setTargetCombat(HIDDEN)
        ok,why=x.D.LaunchWidgetChallenge(ranked,"Player-2")
        Check(not ok and why=="target_combat_unknown" and x.launches()==0,"secret combat must not launch")
        x.setTargetCombat(nil)
        ok,why=x.D.LaunchWidgetChallenge(ranked,"Player-2")
        Check(not ok and why=="target_combat_unknown" and x.launches()==0,"unknown combat must not launch")
    end
    x.setTargetCombat(false)
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"nearby request attempted")
    Check(not Snap(x).challenge.requestConfirmed,"hook alone is not a confirmed request")
    x.advance(5.1)
    Check(Snap(x).state=="idle" and Snap(x).reason=="request_not_confirmed","unconfirmed request releases lock")
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"retry available")
    x.fire("UI_ERROR_MESSAGE","Too far")
    Check(Snap(x).state=="idle" and Snap(x).reason=="request_refused","known refusal releases immediately")
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"retry after refusal")
    x.fire("UI_INFO_MESSAGE","Duel requested")
    Check(Snap(x).challenge.requestConfirmed,"client request acknowledgement")
    x.advance(6)
    Check(Snap(x).state=="challenge","acknowledged request survives short timeout")
    x.fire("UI_INFO_MESSAGE","Duel canceled")
    Check(Snap(x).state=="idle" and not Snap(x).last,"cancellation creates no match")
end
print("Range and outgoing request feedback: PASS")

-- Native bridge: one explicit, scoped series launch, never a ranked attempt.
for _,interface in ipairs({120105,16001})do
    local x=Setup(interface,nil,nil,true)
    _G.InCombatLockdown=function()return false end
    local function Bridge(initiator)
        return {IsEngaged=function()return true end,
            CanAssign=function(peer,direction,widget)
                if peer=="Player-2" and (initiator and direction=="outgoing" and widget==true
                    or not initiator and direction=="incoming")then return "1000-1",2 end
            end}
    end
    x.setShowdown(Bridge(true))
    Check(not x.D.LaunchWidgetChallenge(true,"Player-2"),"normal ranked request blocked during series")
    Check(not x.D.LaunchShowdownChallenge("Player-2","wrong",2),"wrong series rejected")
    Check(not x.D.LaunchShowdownChallenge("Player-2","1000-1",1),"wrong round rejected")
    Check(x.launches()==0,"no implicit challenge")
    Check(x.D.LaunchShowdownChallenge("Player-2","1000-1",2),"explicit armed challenge")
    local c=Snap(x).challenge
    Check(c.duelMode=="showdown" and c.showdownSession=="1000-1" and c.showdownRound==2 and not c.rankedWidget,"frozen challenge binding")
    Msg(x,"Duel starting: 3")
    local a=Snap(x).active
    Check(a.duelMode=="showdown" and a.showdownRound==2 and not a.rankedWidget,"frozen active round")
    local target=interface==16001 and "Beta Oak" or "Beta-Other"
    local self=interface==16001 and "Alpha Ash" or "Alpha-Home"
    Msg(x,self.." has defeated "..target.." in a duel");x.fire("DUEL_FINISHED")
    local r=Snap(x).last
    Check(r.duelMode=="showdown" and r.showdownSession=="1000-1" and r.showdownRound==2 and r.outcome=="won" and not r.rankEligible,"frozen result binding")
    x=Setup(interface,nil,nil,true);x.setShowdown(Bridge(true));x.hooks.StartDuel("target")
    Check(Snap(x).challenge.duelMode==nil,"native slash duel never inherits outgoing series origin")
    x=Setup(interface,nil,nil,true);x.setShowdown(Bridge(false));x.fire("DUEL_REQUESTED",target)
    Check(Snap(x).challenge.duelMode=="showdown" and Snap(x).challenge.showdownRound==2,"assigned incoming request")
    x=Setup(interface,nil,nil,true);x.setShowdown(Bridge(false));x.fire("DUEL_TO_THE_DEATH_REQUESTED",target)
    Check(Snap(x).challenge.duelMode~="showdown","death duel excluded")
end
print("Showdown detector binding, explicit launch and ranked isolation: PASS")

-- Life-state preflight uses the live detector with mocked native APIs.
for _,interface in ipairs({120105,16001}) do
    local x=Setup(interface,nil,nil,true)
    _G.InCombatLockdown=function()return false end
    for _,unit in ipairs({"player","target"}) do
        for _,value in ipairs({true,HIDDEN}) do
            x.setDead(unit,value)
            for _,ranked in ipairs({true,false}) do
                Check(not x.D.LaunchWidgetChallenge(ranked,"Player-2") and x.launches()==0,"dead/secret participant cannot launch")
            end
        end
        x.setDead(unit,nil);Check(not x.D.LaunchWidgetChallenge(false,"Player-2"),"unknown life state")
        x.setDead(unit,false)
    end
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"alive launch allowed")
    x.setDead("target",true);x.fire("UNIT_FLAGS","target")
    Check(Snap(x).state=="idle" and not Snap(x).last,"dead opponent clears unconfirmed request only")
    x.setDead("target",false);Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"resurrection permits new request")
    x.setDead("player",true);x.fire("PLAYER_DEAD")
    Check(Snap(x).state=="idle" and not Snap(x).last,"player death clears unconfirmed request only")
    x.setDead("player",false);Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"alive again")
    Msg(x,"Duel starting: 3");x.setDead("player",true);x.fire("PLAYER_DEAD")
    Check(Snap(x).active~=nil and not Snap(x).last,"active duel evidence unaffected")
    x.advance(3)
    Check(not Snap(x).active and Snap(x).last.outcome=="unknown" and not Snap(x).last.outcomeObserved,
        "an outside kill without native evidence releases the slot without awarding a result")
end
print("Duel life-state guard: PASS (dead/ghost, secret, unavailable, resurrection, unconfirmed cleanup, active evidence)")

-- Native protected range call must never be attempted in combat, even if
-- invoked directly by the HUD or an availability check rather than a click.
for _,interface in ipairs({120105,16001}) do
    local x=Setup(interface,nil,nil,true)
    local count=x.rangeCalls()
    for _,value in ipairs({true,HIDDEN,"error"}) do
        x.setCombat(value)
        Check(x.D.GetChallengeRange("Player-2")==nil,"range blocked during unsafe combat state")
        Check(x.D.GetChallengeAvailability("Player-2")~=true,"availability fails closed")
        Check(not x.D.LaunchWidgetChallenge(false,"Player-2"),"launch blocked")
        Check(x.rangeCalls()==count and x.launches()==0,"no restricted API invocation")
    end
    x.setCombat(nil)
    Check(x.D.GetChallengeRange("Player-2")==nil and x.rangeCalls()==count,"unknown combat state fails closed")
    x.setCombat(false)
    Check(x.D.GetChallengeRange("Player-2")==true and x.rangeCalls()==count+1,"range resumes out of combat")
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"normal challenge preserved")
    Msg(x,"Duel starting: 3");x.setCombat(true);x.fire("PLAYER_REGEN_DISABLED")
    Check(Snap(x).active~=nil,"active duel evidence unaffected")
    -- This suite is included by check_runtime.lua; leave the mock client
    -- out of combat for the following independent diagnostics suite.
    x.setCombat(false)
end
print("Combat restricted range guard: PASS")

-- Location eligibility is shared by the read-only UI and actual clicked
-- launch. The fixed Forever map list is a narrow fallback, not a native
-- universal predicate; Retail exceptions remain eligible for native checks.
for _,interface in ipairs({120105,16001})do
    local x=Setup(interface,nil,nil,true)
    if interface==16001 then
        for id=1453,1458 do
            x.setArea(id,"Capital district")
            local available,detail,code=x.D.GetChallengeAvailability("Player-2")
            Check(available==false and detail==_G.SPELL_FAILED_NO_DUELING and code=="area_restricted","capital map gate")
            for _,ranked in ipairs({true,false})do
                local ok,why=x.D.LaunchWidgetChallenge(ranked,"Player-2")
                Check(not ok and why=="area_restricted" and x.launches()==0,"no native call in classic capital")
            end
        end
    else
        x.setArea(85,"Designated dueling area")
        Check(x.D.GetChallengeAvailability("Player-2")==true,"Retail city exception not globally blacklisted")
    end
    x.setArea(interface==16001 and 1429 or 37,"Outdoor")
    Check(x.D.GetChallengeAvailability("Player-2")==true,"outdoor duels permitted")
    x.setNativeAreaRefusal(true)
    Check(not x.D.LaunchWidgetChallenge(false,"Player-2"),"synchronous native refusal")
    Check(Snap(x).state=="idle" and not Snap(x).last and x.launches()==1,"no pending or match after refusal")
    local available,_,code=x.D.GetChallengeAvailability("Player-2")
    Check(available==false and code=="area_restricted","recognized localized refusal in current area")
    Check(not x.D.LaunchWidgetChallenge(true,"Player-2") and x.launches()==1,"no repeated native call")
    x.setNativeAreaRefusal(false)
    x.setArea(interface==16001 and 1429 or 37,"Other subzone")
    x.fire("ZONE_CHANGED")
    Check(x.D.GetChallengeAvailability("Player-2")==true,"movement clears refusal")
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"new location can launch")
    x.fire("UI_ERROR_MESSAGE",_G.SPELL_FAILED_NO_DUELING)
    Check(Snap(x).state=="idle" and not Snap(x).last,"async refusal also clears pending")
    Check(not x.D.LaunchWidgetChallenge(false,"Player-2") and x.launches()==2,"async refusal prevents repeat")
    x.advance(16)
    Check(x.D.GetChallengeAvailability("Player-2")==true,"temporary guard expires")
    x.setArea(HIDDEN,HIDDEN)
    Check(x.D.GetChallengeAvailability("Player-2")==true,"unknown map not proof of ban")
    x.setArea(interface==16001 and 1429 or 37,"Outdoor")
    Check(x.D.LaunchWidgetChallenge(false,"Player-2"),"ordinary click unchanged")
    Msg(x,"Duel starting: 3")
    x.fire("UI_ERROR_MESSAGE",_G.SPELL_FAILED_NO_DUELING)
    Check(Snap(x).active~=nil and not Snap(x).last,"unrelated area error cannot terminate active duel")
end
print("Duel location preflight: PASS (classic capital map fallback, Retail exceptions, localized native refusals, bounded retry guard, zone recovery, no active result inference)")
