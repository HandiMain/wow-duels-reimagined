-- Isolated two-peer protocol and rematch adapter contract. No WoW or network.
local ns={}
assert(loadfile("addon/DuelsReimagined/Core/Showdown.lua"))("DuelsReimagined",ns)
local P=ns.Showdown
local passed,failed=P.RunSelfTest(print)
assert(passed==19 and failed==0,"Showdown peer simulation failed")
local enabled,combat,range,target,launch,tournament,rank=false,false,true,"Player-2-BBB",0,false,false
local snap={scope="LOCAL",state="idle",last={scope="LOCAL",kind="standard",opponent={guid=target},
    reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}}
ns.Settings={Get=function(k)return k=="duelHUDRematch" and enabled end}
ns.Group={ReadPlayerIdentity=function(unit)assert(unit=="target");return {guid=target,name="Previous"}end}
ns.CompetitiveStorage={PeerEpoch=function()return rank and 123 or nil end}
ns.TournamentSession={IsActive=function()return tournament end}
ns.DuelDetection={GetSnapshot=function()return snap end,GetChallengeAvailability=function(guid)
    assert(guid==target);return range,range and nil or "Move closer"
end,LaunchWidgetChallenge=function(ranked,guid)assert(not ranked and guid==target);launch=launch+1;return true end}
function InCombatLockdown()return combat end
assert(not P.GetRematchState(snap));enabled=true
assert(P.GetRematchState(snap).canRematch and not P.GetRematchState(snap).showdown)
assert(not P.Rematch("Player-3-CCC") and launch==0)
assert(P.Rematch(target) and launch==1)
combat=true;assert(not P.Rematch(target));combat=false
range=false;assert(not P.Rematch(target));range=true
target="Player-3-CCC";assert(not P.GetRematchState(snap));target="Player-2-BBB"
tournament=true;assert(not P.GetRematchState(snap));tournament=false
rank=true;assert(not P.GetRematchState(snap).canRematch and not P.Rematch(target));rank=false
snap.last.conflict=true;assert(not P.GetRematchState(snap));snap.last.conflict=false
snap.last.duelMode="tournament";assert(not P.GetRematchState(snap));snap.last.duelMode=nil
snap.state="accepted";assert(not P.GetRematchState(snap));assert(launch==1)
print("Showdown simulation and guarded Quick Rematch contracts: PASS")

-- Ranked rematches preserve a confirmed prior mode.
snap.state="idle";rank=true;local rankedLaunch=false
ns.CompetitiveLifecycle={GetRematchMode=function(id)return id==123 and "ranked" or nil end,
    RankedAvailability=function()return true end}
snap.last.id=123
ns.DuelDetection.LaunchWidgetChallenge=function(ranked,guid)assert(guid==target);rankedLaunch=ranked;return true end
assert(P.GetRematchState(snap).ranked and P.Rematch(target) and rankedLaunch)
ns.CompetitiveLifecycle.RankedAvailability=function()return false end
assert(not P.Rematch(target))
snap.last.id=124;assert(not P.Rematch(target))
print("Ranked rematch preserves prior mode without downgrade: PASS")

-- Exercise the shipped adapter with two independent namespaces and the real
-- Communication owner, but mocked native observations and queued packets.
-- Never use actual WoW APIs, real accounts or SavedVariables.
for _,client in ipairs({"forever","retail"}) do
    local base="addon/DuelsReimagined/Core/"
    local me={{guid="Player-1-AAA",name="Alpha",fullName="Alpha-Home",class="PRIEST"},
        {guid="Player-2-BBB",name="Beta",fullName="Beta-Home",class="WARRIOR"}}
    local now,actor=100,1
    local clients,wire,duels,listener,drivers={}, {}, {}, {}, {}
    local consent,combat,inside,tournament={false,false},{false,false},{false,false},{false,false}
    local launches={0,0}
    GetTime=function()return now end
    GetServerTime=function()return 1797292800+math.floor(now)end
    InCombatLockdown=function()return combat[actor]end
    IsInInstance=function()return inside[actor],"none" end
    IsTrialAccount=function()return false end
    IsVeteranTrialAccount=function()return false end
    C_RestrictedActions=nil
    Enum=nil
    CreateFrame=function()
        local f={events={}}
        function f:RegisterEvent(event)self.events[event]=true end
        function f:SetScript(_,fn)self.callback=fn end
        return f
    end
    C_Timer={NewTimer=function(_,fn)return {callback=fn,Cancel=function()end}end}
    C_ChatInfo={RegisterAddonMessagePrefix=function()return 0 end,
        SendAddonMessage=function(prefix,payload,channel,route)
            assert(prefix=="DuelsReimagined" and payload:sub(1,3)=="X2|" and channel=="WHISPER")
            assert(route==me[3-actor].fullName and consent[actor])
            wire[#wire+1]={from=actor,to=3-actor,payload=payload};return 0
        end}
    local function Evidence(i,id,mode,session,round,won)
        return {scope="LOCAL",id=id,kind="standard",duelMode=mode,showdownSession=session,showdownRound=round,
            opponent={guid=me[3-i].guid,display=me[3-i].fullName,metadata=me[3-i]},
            outcome=won and "won" or "lost",endType="knockout",reason="matching_result_and_finish",
            outcomeObserved=true,resultObserved=true,finishObserved=true,conflict=false,rankEligible=false}
    end
    for i=1,2 do
        actor=i
        duels[i]={scope="LOCAL",state="idle",last=Evidence(i,1,nil,nil,nil,i==1)}
        local n={Client={Kind=function()return client end,IsSupported=function()return true end,IsRetail=function()return client=="retail" end},
            Settings={Get=function(k)return k=="duelHUDEnabled" or k=="showdownConsent" and consent[i] end},
            Group={ReadCompetitiveIdentity=function(unit)return unit=="player" and me[i] or unit=="target" and me[3-i] or nil end},
            OpponentDiscovery={NormalizeSender=function(x)return type(x)=="string" and x:lower() or nil end},
            TournamentSession={IsActive=function()return tournament[i]end}}
        n.DuelDetection={GetSnapshot=function()return duels[i]end,
            Subscribe=function(fn)assert(not listener[i]);listener[i]=fn end,
            GetChallengeAvailability=function(guid)return guid==me[3-i].guid end,
            LaunchShowdownChallenge=function(guid,id,round)
                local s=n.ShowdownSession.GetSnapshot()
                assert(guid==me[3-i].guid and s.id==id and s.round==round and s.state=="armed")
                launches[i]=launches[i]+1;return true
            end}
        local create=CreateFrame
        CreateFrame=function()local f=create();drivers[i]=f;return f end
        assert(loadfile(base.."RuntimeSafety.lua"))("DuelsReimagined",n)
        assert(loadfile(base.."Communication.lua"))("DuelsReimagined",n)
        local receiver=drivers[i]
        CreateFrame=create
        assert(loadfile(base.."Showdown.lua"))("DuelsReimagined",n)
        assert(loadfile(base.."ShowdownSession.lua"))("DuelsReimagined",n)
        drivers[i]=receiver;clients[i]=n
        local L=n.ShowdownSession
        assert(L.IsEnabled() and not L.CanCommunicate() and not L.IsEngaged())
        assert(L.GetSnapshot().scope=="SHOWDOWN" and L.GetSnapshot().state=="idle")
        assert(L.GetDiagnosticResources().subscriptions==2 and L.GetDiagnosticResources().timers==0)
        assert(not L.Invite(me[3-i].guid,3) and #wire==0)
    end
    local a,b=clients[1].ShowdownSession,clients[2].ShowdownSession
    local function Act(i,name,...)actor=i;return clients[i].ShowdownSession[name](...)end
    local function Flush()
        local n=0
        while #wire>0 do
            n=n+1;assert(n<100)
            local p=table.remove(wire,1);actor=p.to
            local f=drivers[p.to]
            f.callback(f,"CHAT_MSG_ADDON","DuelsReimagined",p.payload,"WHISPER",me[p.from].fullName)
        end
    end
    consent[1]=true;actor=1
    assert(a.CanCommunicate() and not a.IsPeerCompatible(me[2].guid))
    assert(not clients[1].Communication.Send("X1","legacy","WHISPER",me[2].fullName))
    assert(not clients[1].Communication.Send("X2","invalid channel","PARTY"))
    assert(Act(1,"ProbePrevious"));Flush()
    assert(not a.IsPeerCompatible(me[2].guid),"no consent on receiver")
    -- First probe stays pending; a separately opted-in peer may initiate its
    -- own capability query. Both sides must receive a current exact reply.
    consent[2]=true;now=now+9
    assert(Act(2,"ProbePrevious"));Flush()
    assert(a.IsPeerCompatible(me[2].guid) and b.IsPeerCompatible(me[1].guid))
    actor=1;inside[1]=true;assert(not a.CanCommunicate());inside[1]=false
    tournament[1]=true;assert(not a.CanCommunicate());tournament[1]=false
    combat[1]=true;assert(not Act(1,"Invite",me[2].guid,3));combat[1]=false
    assert(Act(1,"Invite",me[2].guid,3));Flush()
    assert(b.GetSnapshot().state=="incoming" and not a.CanAssign(me[2].guid,"outgoing",true))
    assert(Act(2,"Accept"));Flush()
    for round=1,2 do
        assert(Act(1,"Ready"));assert(Act(2,"Ready"));Flush()
        assert(Act(1,"ArmRound"));Flush()
        assert(not Act(2,"StartRound") and Act(1,"StartRound"))
        for i=1,2 do
            actor=i
            local L=clients[i].ShowdownSession;local s=L.GetSnapshot()
            assert(L.CanAssign(me[3-i].guid,i==1 and "outgoing" or "incoming",i==1)==s.id)
            local item={id=round+1,kind="standard",direction=i==1 and "outgoing" or "incoming",
                widgetChallenge=i==1,duelMode="showdown",showdownSession=s.id,showdownRound=round,
                opponent={guid=me[3-i].guid}}
            duels[i]={scope="LOCAL",state="accepted",active=item,last=duels[i].last}
            listener[i](duels[i])
            assert(L.GetSnapshot().state=="fighting")
        end
        for i=1,2 do
            actor=i
            local s=clients[i].ShowdownSession.GetSnapshot()
            duels[i]={scope="LOCAL",state="idle",last=Evidence(i,round+1,"showdown",s.id,round,i==1)}
            listener[i](duels[i]);listener[i](duels[i])
        end
        Flush()
    end
    local x,y=a.GetSnapshot(),b.GetSnapshot()
    assert(x.state=="complete" and y.state=="complete" and x.score==2 and y.opponentScore==2
        and not x.rankEligible and not y.rankEligible and launches[1]==2 and launches[2]==0)
    assert(Act(1,"Invite",me[2].guid,5));Flush()
    assert(b.GetSnapshot().state=="incoming" and b.GetSnapshot().score==0)
    consent[2]=false;actor=2;b.PreferenceChanged()
    assert(not b.CanCommunicate() and b.GetSnapshot().state=="paused" and b.GetSnapshot().score==0)
    assert(not Act(2,"Accept"))
    local p,f=a.RunSelfTest(print);assert(p==12 and f==0,"isolated adapter contracts")
end
print("Showdown production adapter: PASS (both mocked clients, X2 isolation, consent, exact peer, mutual readiness, observed round confirmation, no rank, rematch and revocation)")
