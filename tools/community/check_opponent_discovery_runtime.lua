-- The in-game isolated protocol QA and a live-wiring mock.
local sent=0
local cb,duel
local ns={Client={Kind=function()return "retail" end},
    Group={ReadPlayerIdentity=function(unit)
        if unit=="player" then return {guid="Player-1-AAA",fullName="Alpha-Home"} end
        if unit=="target" then return {guid="Player-9-ZZZ",fullName="Unrelated-Home"} end
        if unit=="nameplate7" then return {guid="Player-2-BBB",fullName="Beta-Other"} end
    end},
    Communication={IsAvailable=function()return true end,
        Send=function(tag,body,channel,target) sent=sent+1;assert(tag=="D1" and channel=="WHISPER" and target=="Beta-Other");return true end,
        Subscribe=function(tag,fn) assert(tag=="D1");cb=fn end},
    DuelDetection={Subscribe=function(fn)duel=fn end}}
local clock=100
GetTime=function()return clock end
GetServerTime=function()return 123456789 end
GetNormalizedRealmName=function()return "Home" end
issecretvalue=function()return false end
C_Timer={After=function()end}
CreateFrame=function()return {RegisterEvent=function()end,SetScript=function()end} end
assert(loadfile("addon/DuelsReimagined/Core/OpponentDiscovery.lua"))("DuelsReimagined",ns)
local P=ns.OpponentDiscovery
assert(P.RunSelfTest==nil,"discovery self-tests must not ship")
local lifecycleTests=assert(loadfile("tools/community/fixtures/CompetitiveLifecycleSelfTests.lua"))("DuelsReimagined",ns)
local passed,failed=lifecycleTests.OpponentDiscovery(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(passed==15 and failed==0 and sent==0,"isolated discovery suite")
duel({scope="SIMULATED",state="challenge",challenge={opponent={guid="Player-2-BBB"}}})
duel({scope="LOCAL",state="challenge",challenge={opponent={guid="Player-3-CCC"}}})
assert(sent==0,"simulation or unrelated target sent a live probe")
duel({scope="LOCAL",state="challenge",challenge={opponent={guid="Player-2-BBB"}}})
assert(sent==1 and P.GetSnapshot().state=="checking" and not P.GetSnapshot().rankEligible,"incoming challenger nameplate probe without targeting")
passed,failed=lifecycleTests.OpponentDiscovery()
assert(passed==15 and failed==0 and sent==1 and P.GetSnapshot().state=="checking","QA did not change pending live probe")
-- An outstanding lookup blocks the first request. Recheck only
-- the same open popup and honor the transport cooldown on the retry.
do
    local challenge={time=107,opponent={guid="Player-2-BBB"}}
    ns.DuelDetection.GetSnapshot=function()return {scope="LOCAL",state="challenge",challenge=challenge}end
    local before=sent
    assert(not P.RetryInvite("Player-2-BBB",106))
    assert(not P.RetryInvite("Player-3-CCC",107))
    assert(not P.RetryInvite("Player-2-BBB",107))
    assert(sent==before)
    clock=109
    assert(P.RetryInvite("Player-2-BBB",107) and sent==before+1)
    ns.DuelDetection.GetSnapshot=function()return {scope="LOCAL",state="accepted"}end
    assert(not P.RetryInvite("Player-2-BBB",107) and sent==before+1)
end
print("Opponent discovery simulated protocol and live wiring mock: PASS")

-- Deterministic isolated clocks: a refresh preserves the prior confirmation;
-- a duel/hidden widget pauses the wake, and no response cannot extend trust.
do
    local now,packets,timers,target=100,{},{}, "Player-2-BBB"
    local function schedule(delay,fn)
        local t={at=now+delay,fn=fn}
        function t:Cancel()self.cancelled=true end
        timers[#timers+1]=t
        return t
    end
    local function advance(to)
        while true do
            local first
            for _,t in ipairs(timers)do
                if not t.cancelled and t.at<=to and (not first or t.at<first.at) then first=t end
            end
            if not first then break end
            now=first.at;first.cancelled=true;first.fn()
        end
        now=to
    end
    local D=P.NewSimulated({scope="SIMULATED",kind="retail",now=function()return now end,
        home=function()return "Home" end,noncePrefix="200-1",
        identity=function(unit)
            if unit=="player" then return {guid="Player-1-AAA",fullName="Alpha-Home"} end
            if unit=="target" and target then return {guid=target,fullName="Beta-Other"} end
        end,available=function()return true end,
        send=function(body)packets[#packets+1]=body;return true end,
        after=schedule,timer=schedule})
    local function reply(i)
        local nonce=assert(packets[i]:match("^H|([^|]+)|"))
        D.Receive("A|"..nonce.."|retail|1|Player-2-BBB|Player-1-AAA","Beta-Other")
    end
    D.SetRenewalTarget(target);assert(D.Probe("target"));reply(1)
    assert(D.GetSnapshot().expiresAt==160 and D.GetDiagnosticResources().timers==1)
    advance(149);assert(#packets==1)
    advance(150);assert(#packets==2 and D.GetSnapshot().state=="compatible" and D.GetSnapshot().expiresAt==160)
    assert(D.Probe("target") and #packets==2,"ordinary event reused the prior confirmation")
    reply(2);assert(D.GetSnapshot().expiresAt==210 and D.GetDiagnosticResources().timers==1)
    D.SetRenewalTarget(nil) -- duel/challenge/combat/hidden: no renewal
    advance(225);assert(#packets==2 and D.GetSnapshot().state=="unknown" and D.GetDiagnosticResources().timers==0)
    D.SetRenewalTarget(target);advance(226);assert(#packets==3 and D.GetSnapshot().state=="checking")
    reply(3);assert(D.GetSnapshot().state=="compatible")
    advance(276);assert(#packets==4 and D.GetSnapshot().state=="compatible")
    advance(284);assert(D.GetSnapshot().state=="compatible")
    advance(286);assert(D.GetSnapshot().state=="unknown")
    reply(4);advance(360);assert(#packets==4 and D.GetSnapshot().state=="unknown","no polling or late trust")
    assert(D.Probe("target",nil,true));reply(5)
    D.SetRenewalTarget(nil);target="Player-3-CCC";D.SetRenewalTarget(target)
    advance(430);assert(#packets==5,"old target never renewed")
    D.Reset();assert(D.GetDiagnosticResources().timers==0)
end
print("Silent opponent renewal: PASS (retained confirmation, pause, resume, timeout, late reply, target cleanup)")

-- Multiple real discovery engines, independent preferences and native-style
-- delayed delivery. No test packet reaches Communication or player data.
for _,kind in ipairs({"forever","retail"}) do
    local now,timers,packets,peers=100,{},{},{}
    local fp=string.rep("a",64)
    local suffix="|1000|"..fp.."|esa"
    local throttleOnce,throttled=false,false
    local function schedule(delay,fn)
        local job={at=now+delay,fn=fn}
        function job:Cancel()self.cancelled=true end
        timers[#timers+1]=job
        return job
    end
    local function advance(to)
        while true do
            local first
            for _,job in ipairs(timers)do
                if not job.cancelled and job.at<=to and (not first or job.at<first.at) then first=job end
            end
            if not first then break end
            now=first.at;first.cancelled=true;first.fn()
        end
        now=to
    end
    local function endpoint(i,mode)
        local who={guid="Player-7-"..i,fullName="Crowd"..i..(kind=="forever" and " Ash" or "-Home")}
        local node={who=who,mode=mode,online=true}
        peers[who.fullName]=node
        node.D=P.NewSimulated({scope="SIMULATED",kind=kind,now=function()return now end,
            home=function()return "Home" end,noncePrefix="crowd-"..i,identity=function(unit)
                if unit=="player" then return who end
                return unit=="target" and node.target and node.target.who
            end,available=function()return node.online end,
            rankOffer=function()return node.mode..suffix end,rankStatus=function()return "1,0,0" end,
            send=function(body,route)
                assert(node.online and peers[route],"mock sender/route")
                if throttleOnce and not throttled and i==0 and body:sub(1,2)=="A|" and now>=101 then
                    throttled=true;return false,"refused","AddonMessageThrottle"
                end
                packets[#packets+1]={from=i,body=body,route=route,time=now}
                schedule(.01,function()
                    local dest=peers[route]
                    if dest.online then dest.D.Receive(body,who.fullName) end
                end)
                return true
            end,after=schedule,timer=schedule})
        return node
    end
    local hub=endpoint(0,"R")
    local observers={}
    for i=1,10 do
        observers[i]=endpoint(i,i==1 and "U" or "R")
        observers[i].target=hub
    end
    hub.target=observers[1]
    throttleOnce=true
    for _,node in ipairs(observers)do assert(node.D.Probe("target")) end
    assert(hub.D.Probe("target"))
    advance(107.9)
    assert(throttled and hub.D.GetSnapshot().rankOffer=="U"..suffix)
    for _,node in ipairs(observers)do
        local state=node.D.GetSnapshot()
        assert(state.state=="compatible" and state.rankOffer=="R"..suffix and state.opponent.guid==hub.who.guid
            and not state.rankEligible,"all ten independent observers receive the hub's preference")
    end
    assert(hub.D.GetDiagnosticResources().observers==10 and hub.D.GetDiagnosticResources().pending==0)
    local originalExpires=observers[1].D.GetSnapshot().expiresAt
    -- Rapid preference toggles coalesce; every observer gets the latest value.
    hub.mode="U";hub.D.PublishOffer()
    advance(108.2);hub.mode="R";hub.D.PublishOffer()
    advance(108.4);hub.mode="U";hub.D.PublishOffer()
    advance(121)
    for _,node in ipairs(observers)do assert(node.D.GetSnapshot().rankOffer=="U"..suffix) end
    assert(observers[1].D.GetSnapshot().expiresAt==originalExpires,"advertisements never extend trust")
    assert(observers[1].mode=="U" and observers[2].mode=="R","local choices are independent")
    observers[1].mode="R";observers[1].D.PublishOffer()
    advance(122)
    assert(hub.D.GetSnapshot().rankOffer=="R"..suffix,"reverse preference exchange")
    -- Switching one observer to another target cannot be overwritten by a
    -- late preference update from the old hub.
    observers[2].target=observers[1];assert(observers[2].D.Probe("target",nil,true))
    advance(123)
    assert(observers[2].D.GetSnapshot().opponent.guid==observers[1].who.guid
        and observers[2].D.GetSnapshot().rankOffer=="R"..suffix)
    hub.mode="R";hub.D.PublishOffer();advance(137)
    assert(observers[2].D.GetSnapshot().opponent.guid==observers[1].who.guid
        and observers[2].D.GetSnapshot().rankOffer=="R"..suffix,"old sender cannot overwrite current opponent")
    observers[10].online=false
    advance(170)
    local before=#packets;hub.mode="U";hub.D.PublishOffer();advance(171)
    assert(#packets==before and hub.D.GetDiagnosticResources().observers==0
        and hub.D.GetDiagnosticResources().timers==0,"expired observers and disconnected peer leave no queued updates")
    -- Bound a larger crowd and cancel every queued reply on world reset.
    for i=11,50 do local node=endpoint(i,"R");node.target=hub;assert(node.D.Probe("target")) end
    advance(171.02)
    assert(hub.D.GetDiagnosticResources().observers<=32 and hub.D.GetDiagnosticResources().timers==1)
    hub.D.Reset()
    assert(hub.D.GetDiagnosticResources().observers==0 and hub.D.GetDiagnosticResources().pending==0
        and hub.D.GetDiagnosticResources().timers==0)
    before=#packets;advance(185)
    assert(#packets==before,"world reset cancels all queued replies")
end
print("Crowded discovery: PASS (ten observers, both clients, throttle retry, independent updates, target swap, expiry, bounded queue and reset)")

-- Display rank is negotiated by nonce; old peers receive the unchanged wire.
do
    local now,packets,rank,level=100,{},"1,0,0",101
    local a={guid="Player-1-AAA",fullName="Alpha-Home"}
    local b={guid="Player-2-BBB",fullName="Beta-Other"}
    local offer="R|1000|"..string.rep("a",64).."|esah"
    -- Use a valid three-letter population code.
    offer="R|1000|"..string.rep("a",64).."|esa"
    local function endpoint(me,other,tag,capable)
        return P.NewSimulated({scope="SIMULATED",kind="retail",now=function()return now end,
            home=function()return "Home" end,noncePrefix=tag,identity=function(unit)return unit=="player" and me or other end,
            available=function()return true end,rankOffer=function()return offer end,
            rankStatus=capable and function()return rank end or nil,
            levelStatus=capable and function()return level end or nil,
            send=function(body)packets[#packets+1]={body=body,sender=me.fullName};return true end,after=function()end})
    end
    local x,y=endpoint(a,b,"300-1",true),endpoint(b,a,"300-2",true)
    assert(x.Probe("target"));y.Receive(packets[1].body,packets[1].sender)
    local msg=packets[2].body
    assert(#msg<=237 and msg:match("|S1,0,0|D101$"))
    x.Receive(msg:gsub("D101$","D0"),packets[2].sender)
    assert(x.GetSnapshot().state=="checking")
    x.Receive(msg:gsub("|S1,0,0|","|S1,0,1|"),packets[2].sender)
    assert(x.GetSnapshot().state=="checking")
    x.Receive(msg,"Wrong-Other");assert(x.GetSnapshot().state=="checking")
    x.Receive(msg,packets[2].sender)
    assert(x.GetSnapshot().duelLevel==101 and x.GetSnapshot().rankDisplay=="1,0,0" and x.GetSnapshot().rankOffer==offer and not x.GetSnapshot().rankEligible)
    for _,flag in ipairs({"L","X"}) do
        x.Receive((msg:gsub("|R|1000|","|"..flag.."|1000|")),packets[2].sender)
        assert(x.GetSnapshot().rankOffer==flag..offer:sub(2) and x.GetSnapshot().expiresAt==160)
    end
    now=104;rank="1,1600,1";y.PublishOffer()
    x.Receive(packets[3].body,packets[3].sender)
    assert(x.GetSnapshot().rankDisplay=="1,1600,1" and x.GetSnapshot().expiresAt==160)
    now=110;level=102;y.PublishOffer()
    local update=table.remove(packets,4)
    x.Receive(update.body,update.sender)
    assert(x.GetSnapshot().duelLevel==102 and x.GetSnapshot().expiresAt==160)
    now=170;local old=endpoint(a,b,"300-3",false)
    assert(old.Probe("target"));y.Receive(packets[4].body,packets[4].sender)
    assert(not packets[5].body:find("|S",1,true))
    old.Receive(packets[5].body,packets[5].sender)
    assert(old.GetSnapshot().state=="compatible" and not old.GetSnapshot().rankDisplay and not old.GetSnapshot().duelLevel)
    assert(P.ProjectLocalRank(nil,nil,a.guid,true,"no_evidence").label=="Unranked")
    assert(not P.ProjectLocalRank(nil,nil,a.guid,false,"no_evidence"))
    assert(not P.ProjectLocalRank(nil,nil,a.guid,true,"invalid_evidence"))
end
print("Discovery display rank: PASS (explicit zero, numeric rank, identity, malformed, old wire, no eligibility)")

-- Agreement has no live adapter. Guard the existing transport and detector.
local previous=sent
assert(loadfile("addon/DuelsReimagined/Core/PeerAgreement.lua"))("DuelsReimagined",ns)
local A=ns.PeerAgreement
assert(A.RunSelfTest==nil,"agreement self-tests must not ship")
local exchangeTests=assert(loadfile("tools/community/fixtures/CompetitiveExchangeSelfTests.lua"))("DuelsReimagined",ns)
local ap,af=exchangeTests.Agreement(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(ap==25 and af==0 and sent==previous and P.GetSnapshot().state=="checking","isolated agreement suite")
assert(A.GetSnapshot().state=="disabled" and not A.GetSnapshot().rankEligible,"live agreement gate")
print("Peer agreement isolated protocol: PASS")

-- Result confirmation stays isolated from both existing live and simulated peer states.
assert(loadfile("addon/DuelsReimagined/Core/ResultConfirmation.lua"))("DuelsReimagined",ns)
local R=ns.ResultConfirmation
assert(R.RunSelfTest==nil,"confirmation self-tests must not ship")
local rp,rf=exchangeTests.Confirmation(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(rp==21 and rf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated result confirmation suite")
assert(R.GetSnapshot().state=="disabled" and not R.GetSnapshot().rankEligible and A.GetSnapshot().state=="disabled","live competitive gates")
print("Result confirmation isolated records: PASS")

-- Ledger uses a private storage envelope; existing live state remains untouched.
local originalDB=_G.DuelsReimaginedDB
assert(loadfile("addon/DuelsReimagined/Core/MatchLedger.lua"))("DuelsReimagined",ns)
local L=ns.MatchLedger
assert(L.RunSelfTest==nil,"ledger self-tests must not ship")
local recordTests=assert(loadfile("tools/community/fixtures/CompetitiveRecordSelfTests.lua"))("DuelsReimagined",ns)
local lp,lf=recordTests.Ledger(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(lp==25 and lf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated match ledger suite")
assert(L.GetSnapshot().state=="disabled" and not L.GetSnapshot().rankEligible and _G.DuelsReimaginedDB==originalDB,"live storage gate")
print("Match ledger isolated storage: PASS")

-- A late claim never manufactures the other participant's statement. A valid
-- alternative remains disputed after exact segmented storage reopen at cap.
for _,client in ipairs({"forever","retail"}) do
    local a,b="Player-1-AAA","Player-2-BBB"
    local session="alpha-1:beta-1"
    local sa=table.concat({"2",client,session,a,b,"won","7","1000"},"|")
    local sb=table.concat({"2",client,session,b,a,"lost","12","1001"},"|")
    local original=assert(R.DecodePeerStatements(client,sa,sb))
    local late=sb:gsub("|12|","|13|")
    local changed,why=R.ReviewLatePeerStatement(original,late,b)
    assert(changed and why=="conflicting_record" and changed.id==original.id)
    assert(changed.statement1==sa and changed.statement2==late)
    local other=assert(R.ReviewLatePeerStatement(original,sa:gsub("|7|","|8|"),a))
    assert(other.statement2==sb and other.id==original.id)
    local v,reason=R.ReviewLatePeerStatement(original,sb,b)
    assert(not v and reason=="duplicate")
    v,reason=R.ReviewLatePeerStatement(original,sb:gsub("|lost|","|won|"),b)
    assert(not v and reason=="incompatible_claim")
    v,reason=R.ReviewLatePeerStatement(original,sb:gsub("1001$","1100"),b)
    assert(not v and reason=="incompatible_claim")
    assert(not R.ReviewLatePeerStatement(original,late,a))
    assert(not R.ReviewLatePeerStatement(original,late:gsub("alpha%-1","alpha-2"),b))
    assert(not R.ReviewLatePeerStatement(original,late.."|extra",b))
    assert(original.statement1==sa and original.statement2==sb)
    local ledger=assert(L.OpenPeer(client,nil,1));assert(ledger.Insert(original))
    assert(ledger.Insert(changed))
    assert(#ledger.Snapshot().matched==0 and #ledger.Snapshot().disputed==1)
    local disk=ledger.SaveSegmented();local reopened=assert(L.OpenSegmentedPeer(client,disk))
    local variants=reopened.ReadVariants(original.id)
    assert(#reopened.Snapshot().matched==0 and #variants==2 and variants[1].statement2==sb and variants[2].statement2==late)
    assert(not reopened.Insert(changed))
end
print("Late compatible record correction: PASS (exact claims, both senders, malformed/duplicate rejection, durable dispute at capacity)")

-- Personal history derives projections from private ledger instances only.
assert(loadfile("addon/DuelsReimagined/Core/PersonalHistory.lua"))("DuelsReimagined",ns)
local H=ns.PersonalHistory
assert(H.RunSelfTest==nil,"history self-tests must not ship")
local hp,hf=recordTests.History(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(hp==27 and hf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated personal history suite")
assert(H.GetSnapshot().state=="disabled" and not H.GetSnapshot().rankEligible and _G.DuelsReimaginedDB==originalDB,"live history gate")
print("Personal history isolated statistics: PASS")

-- Exercise the explicit live probe against temporary globals, then restore.
local storageTests
local oldAccount,oldChar=_G.DuelsReimaginedCompetitiveDB,_G.DuelsReimaginedCharacterDB
local ok,err=pcall(function()
    _G.DuelsReimaginedCompetitiveDB=nil;_G.DuelsReimaginedCharacterDB=nil
    -- Challenge validation is part of the production storage dependency chain.
    -- Load the real validator before exercising account-root rejection.
    assert(loadfile("addon/DuelsReimagined/Core/Challenges.lua"))("DuelsReimagined",ns)
    assert(loadfile("addon/DuelsReimagined/Core/CompetitiveStorage.lua"))("DuelsReimagined",ns)
    local S=ns.CompetitiveStorage
    assert(S.RunSelfTest==nil and S.RunSessionSelfTest==nil and S.RunRecordSelfTest==nil and S.RunArchiveSelfTest==nil
        and S.RunCompetitiveViewSelfTest==nil and S.RunFoundationSelfTest==nil,"storage self-tests must not ship")
    storageTests=assert(loadfile("tools/community/fixtures/CompetitiveStorageSelfTests.lua"))("DuelsReimagined",ns)
    assert(not S.RunPersistenceProbe(),"storage must wait for addon load")
    S.MarkLoaded()
    assert(S.GetSnapshot().accountProbe==0 and S.GetSnapshot().characterProbe==0)
    assert(S.RunPersistenceProbe(),"explicit storage probe")
    local a,c=_G.DuelsReimaginedCompetitiveDB,_G.DuelsReimaginedCharacterDB
    local sp,sf=storageTests.RunSelfTest(function(line)if line:find("FAIL",1,true) then print(line) end end)
    local q=S.GetSnapshot()
    -- Eleven cases per client plus the shared session and live-root guards.
    assert(sp==24 and sf==0 and q.accountProbe==1 and q.characterProbe==1 and not q.rankEligible,
        string.format("isolated storage lifecycle suite: %d passed, %d failed",sp,sf))
    assert(a==_G.DuelsReimaginedCompetitiveDB and c==_G.DuelsReimaginedCharacterDB and _G.DuelsReimaginedDB==originalDB,"QA never writes live roots")
    local dp,df=storageTests.RunRecordSelfTest(function(line)if line:find("FAIL",1,true) then print(line) end end)
    assert(dp==15 and df==0 and a==_G.DuelsReimaginedCompetitiveDB and c==_G.DuelsReimaginedCharacterDB,"isolated durable record suite")
    _G.DuelsReimaginedCompetitiveDB={version=1,kind="account",clients={retail={probe=1}}}
    _G.DuelsReimaginedCharacterDB={version=1,kind="character",owner="Player-1-AAA",clients={retail={probe=1}}}
    assert(not S.GetSnapshot().prepared and S.PrepareSchema(),"explicit legacy migration")
    q=S.GetSnapshot()
    assert(q.prepared and q.version==2 and q.accountProbe==1 and q.characterProbe==1,"preserve probe values")
    assert(sent==previous and P.GetSnapshot().state=="checking","existing transport untouched")
end)
_G.DuelsReimaginedCompetitiveDB=oldAccount;_G.DuelsReimaginedCharacterDB=oldChar
assert(ok,err)
print("Competitive storage explicit probe and isolated lifecycle: PASS")

-- Rebuild ratings only from the isolated, validated ledger.
assert(loadfile("addon/DuelsReimagined/Core/CompetitiveRules.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/SeasonRules.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/RatingEngine.lua"))("DuelsReimagined",ns)
local E=ns.RatingEngine
assert(E.RunSelfTest==nil,"rating self-tests must not ship")
local ep,ef=recordTests.Rating(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(ep==25 and ef==0 and sent==previous and P.GetSnapshot().state=="checking","isolated rating replay")
assert(E.GetSnapshot().state=="disabled" and not E.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"rating QA never writes live data")
print("Rating engine isolated replay: PASS")

local C=ns.CompetitiveRules
assert(C.RunSelfTest==nil and ns.SeasonRules.RunSelfTest==nil and ns.SeasonRules.RunBalanceSelfTest==nil,
    "policy self-tests must not ship")
local policyTests=assert(loadfile("tools/community/fixtures/CompetitivePolicySelfTests.lua"))("DuelsReimagined",ns)
local cp,cf=policyTests.Rules(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(cp==19 and cf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated competitive rules")
assert(C.GetSnapshot().state=="disabled" and not C.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"rules QA never writes live data")
print("Competitive rules isolated anti-farming: PASS")

-- Logical pages never enter the actual communication transport or SavedVariables.
assert(loadfile("addon/DuelsReimagined/Core/LeaderboardSync.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/SyncProtocol.lua"))("DuelsReimagined",ns)
local syncTests=assert(loadfile("tools/community/fixtures/CompetitiveSyncSelfTests.lua"))("DuelsReimagined",ns)
local Y=ns.LeaderboardSync
assert(Y.RunSelfTest==nil and Y.RunPageSelfTest==nil and Y.RunMergeSelfTest==nil and Y.RunDeltaSelfTest==nil
    and Y.RunDeltaCacheSelfTest==nil and Y.RunPreparationSelfTest==nil,"leaderboard self-tests must not ship")
local yp,yf=syncTests.LeaderboardSync.RunSelfTest(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(yp==25 and yf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated peer convergence")
assert(Y.GetSnapshot().state=="disabled" and not Y.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"sync QA never writes live data")
print("Leaderboard sync isolated peer convergence: PASS")

-- Simulated byte packets never use the live transport.
local W=ns.SyncProtocol
assert(W.RunSelfTest==nil and W.RunSeasonSelfTest==nil and W.RunCapacitySelfTest==nil
    and W.RunDeltaWireSelfTest==nil and W.RunRecoverySelfTest==nil,"wire self-tests must not ship")
local wp,wf=syncTests.SyncProtocol.RunSelfTest(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(wp==23 and wf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated packet lifecycle")
assert(W.GetSnapshot().state=="disabled" and not W.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"protocol QA never writes live data")
print("Sync protocol isolated packet lifecycle: PASS")

assert(loadfile("addon/DuelsReimagined/Core/CompetitiveManifest.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/CompetitiveIntegrity.lua"))("DuelsReimagined",ns)
local I=ns.CompetitiveIntegrity
assert(I.RunSelfTest==nil and I.RunReviewSelfTest==nil,"integrity self-tests must not ship")
local ip,ifail=exchangeTests.Integrity(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(ip==13 and ifail==0 and sent==previous and P.GetSnapshot().state=="checking","isolated compatibility")
assert(I.GetSnapshot().state=="disabled" and not I.GetSnapshot().rankEligible and not I.GetSnapshot().originVerified
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"integrity QA never writes live data")
print("Competitive integrity isolated compatibility: PASS")

local sp,sf=policyTests.Season(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(sp==24 and sf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated season policy")
assert(ns.SeasonRules.GetSnapshot().state=="disabled" and not ns.SeasonRules.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"season QA never writes live data")
print("Season rules isolated replay: PASS")

local bp,bf=policyTests.Balance(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(bp==14 and bf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated rating balance")
assert(ns.SeasonRules.GetSnapshot().state=="disabled" and not ns.SeasonRules.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"balance QA never writes live data")
print("Season rating balance isolated replay: PASS")

local ap,af=storageTests.RunArchiveSelfTest(function(line)if line:find("FAIL",1,true) then print(line) end end)
assert(ap==15 and af==0 and sent==previous and P.GetSnapshot().state=="checking","isolated season archive")
assert(ns.CompetitiveStorage.GetSnapshot().rankEligible==false
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"archive QA never writes live data")
print("Competitive storage isolated seasonal archive: PASS")

-- Detector sandbox uses injected APIs. The mock live detector is deliberately unavailable.
local sandboxNS={Client={Kind=function()return "retail" end,IsSupported=function()return false end},Group=ns.Group}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",sandboxNS)
assert(loadfile("addon/DuelsReimagined/Core/DuelDetection.lua"))("DuelsReimagined",sandboxNS)
ns.DuelDetection.NewSandbox=sandboxNS.DuelDetection.NewSandbox
assert(loadfile("addon/DuelsReimagined/Core/CompetitiveLifecycle.lua"))("DuelsReimagined",ns)
assert(ns.CompetitiveLifecycle.RunSelfTest==nil,"lifecycle self-tests must not ship")
local lp,lf=lifecycleTests.CompetitiveLifecycle(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(lp==15 and lf==0 and sent==previous and P.GetSnapshot().state=="checking","integrated competitive lifecycle")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"integration QA never writes live roots")
print("Integrated competitive lifecycle: PASS")

local swp,swf=syncTests.SyncProtocol.RunSeasonSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(swp==13 and swf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated season-aware wire")
assert(ns.SyncProtocol.GetSnapshot().state=="disabled" and not ns.SyncProtocol.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"season wire QA never writes live data")
print("Season-aware synchronization: PASS")

local pp,pf=syncTests.LeaderboardSync.RunPageSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(pp==7 and pf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated page export")
assert(ns.LeaderboardSync.GetSnapshot().state=="disabled" and not ns.LeaderboardSync.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"page QA never writes live data")
print("Single page export: PASS")

local mp,mf=syncTests.LeaderboardSync.RunMergeSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(mp==7 and mf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated atomic batch merge")
assert(ns.LeaderboardSync.GetSnapshot().state=="disabled" and not ns.LeaderboardSync.GetSnapshot().rankEligible
    and _G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"merge QA never writes live data")
print("Atomic batch merge: PASS")

local cp,cf=syncTests.SyncProtocol.RunCapacitySelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(cp==5 and cf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated expanded capacity")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"capacity QA never writes live data")
print("Expanded capacity contracts: PASS")

local dp,df=syncTests.LeaderboardSync.RunDeltaSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(dp==9 and df==0 and sent==previous and P.GetSnapshot().state=="checking","isolated delta comparison")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"delta QA never writes live data")
print("Delta comparison: PASS")

local dwp,dwf=syncTests.SyncProtocol.RunDeltaWireSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(dwp==9 and dwf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated delta packet QA")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"delta wire QA never writes live data")
print("Delta wire: PASS")

local dcp,dcf=syncTests.LeaderboardSync.RunDeltaCacheSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(dcp==7 and dcf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated incremental comparison")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"delta cache QA never writes live data")
print("Incremental comparison: PASS")

local prepP,prepF=syncTests.LeaderboardSync.RunPreparationSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(prepP==7 and prepF==0,"cooperative preparation")
local recP,recF=syncTests.SyncProtocol.RunRecoverySelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(recP==9 and recF==0 and sent==previous and P.GetSnapshot().state=="checking","isolated recovery sessions")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"recovery QA never writes live data")
print("Cooperative preparation and recovery sessions: PASS")

local vp,vf=storageTests.RunCompetitiveViewSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(vp==15 and vf==0 and sent==previous and P.GetSnapshot().state=="checking","isolated competitive view")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"competitive view QA never writes live data")
print("Competitive data views: PASS")

local fp,ff=storageTests.RunFoundationSelfTest(function(line)if line:find("FAIL",1,true)then print(line)end end)
assert(fp==13 and ff==0 and sent==previous and P.GetSnapshot().state=="checking","isolated final competitive foundations")
assert(_G.DuelsReimaginedDB==originalDB and _G.DuelsReimaginedCompetitiveDB==oldAccount
    and _G.DuelsReimaginedCharacterDB==oldChar,"foundation QA never writes live data")
print("Final competitive foundations: PASS")


-- Production lifecycle with separate peers, real agreement/result codecs,
-- and simulated native request/countdown/finish events. No WoW or SV writes.
for _,client in ipairs({"forever","retail"}) do
    local function Scenario(requestRanked,receiverPrefersUnranked,delay,drop,reverse,native,stagger,gate)
        local fault=gate and gate.fault
        local lostStep=false
        local finished
        local now,queue,peers=100,{},{}
        local epoch=1798416000
        local first=reverse and 2 or 1
        local names={"Alpha-Home","Beta-Home"}
        local ids={"Player-1-AAA","Player-2-BBB"}
        local function schedule(delay,fn)queue[#queue+1]={at=now+delay,fn=fn}end
        local function advance(to)
            while true do
                local index
                for i,t in ipairs(queue)do
                    if t.at<=to and (not index or t.at<queue[index].at) then index=i end
                end
                if not index then break end
                local t=table.remove(queue,index);now=t.at;t.fn()
            end
            now=to
        end
        GetTime=function()return now end
        GetServerTime=function()return epoch+(gate and gate.board and 604800 or 0)+math.floor(now)end
        InCombatLockdown=function()return false end
        C_Timer={After=schedule}
        CreateFrame=function()return {RegisterEvent=function()end,SetScript=function()end}end
        for i=1,2 do
            local k=i;local other=3-k
            local pop={client=client,region="EU",ruleset=client=="forever" and "normal" or "retail",faction="Alliance"}
            local peer={guid=ids[other],key=names[other],route=names[other],display=names[other]}
            local row={prefs=k==first and not requestRanked or k~=first and receiverPrefersUnranked,
                subscriptions={},observed={},records={},d={scope="LOCAL",state="idle"}}
            peers[k]=row
            local n={Client={Kind=function()return client end},CompetitiveManifest={version=1,fingerprint=string.rep("a",64)},
                Settings={Get=function(key)if key=="competitiveConsent" then return true elseif key=="practiceDuels" then return row.prefs end end},
                Group={ReadPlayerIdentity=function(unit)if unit=="player" then return {guid=ids[k]} elseif unit=="target" then return peer end end},
                DuelDetection={Subscribe=function(fn)row.listener=fn end,GetSnapshot=function()return row.d end},
                OpponentDiscovery={NormalizeSender=function(sender)return sender end,
                    Subscribe=function(cb)row.discovered=cb end,GetSnapshot=function()
                    return {state="compatible",protocol="1",opponent=peer,expiresAt=gate and gate.reconnect and now+60 or 160,
                        rankOffer=peers[other].P.GetRankOffer()}
                end},
                Communication={IsAvailable=function()return true end,Subscribe=function(tag,fn)row.subscriptions[tag]=fn end,
                    Send=function(tag,body,channel,route)
                        assert(channel=="WHISPER" and route==names[other])
                        assert(#body<=237)
                        if gate and gate.board and tag=="S1" then
                            if body:sub(1,2)=="N|" then gate.changed=true end
                            if gate.loss and not gate.dropped and body:sub(1,2)=="R|" and body:find("|D|",1,true) then
                                gate.dropped=true;return true
                            end
                        end
                        if tag=="A1" and gate and gate.loseStep==body:sub(1,1) and not lostStep then
                            lostStep=true;return true
                        end
                        if gate and gate.receiptLoss and tag=="R1" and k==first and body:sub(1,2)=="K|" then
                            if not row.lostReceipt or gate.receiptLoss=="all" then
                                row.lostReceipt=true;return true
                            end
                        end
                        if finished and gate and gate.outage and k==first and now<finished+gate.outage then
                            return true
                        end
                        local practice=tag=="R1" and body:sub(1,2)=="3|"
                        if practice then
                            row.sent=(row.sent or 0)+1
                            local echo=body:find("|"..ids[other].."|",1,true)<body:find("|"..ids[k].."|",1,true)
                            if fault=="oneway" and k==first and echo or fault=="noacks" and echo or fault=="retry" and row.sent==1 then return true end
                            if fault=="wrong_sender" then
                                peers[other].subscriptions.R1(body,channel,"Stranger-Home");return true
                            end
                        end
                        if not (drop and tag=="A1") then schedule(.02,function()
                            local receive=peers[other].subscriptions[tag]
                            if receive then receive(body,channel,names[k])end
                            if practice and fault=="duplicate" then receive(body,channel,names[k]) end
                            if practice and fault=="conflict" then
                                schedule(3,function()receive((body:gsub("|1|(%d+)$","|9|%1")),channel,names[k])end)
                            end
                        end)end
                        return true
                    end},
                SyncProtocol={NewCatchupPeer=function()return nil end},
                SeasonRules=ns.SeasonRules}
            row.ns=n;row.peer=peer
            local core="addon/DuelsReimagined/Core/"
            for _,name in ipairs({"CompetitiveScope","CompetitiveIntegrity","PeerAgreement","ResultConfirmation"})do
                assert(loadfile(core..name..".lua"))("DuelsReimagined",n)
            end
            n.CompetitiveScope.GetCurrent=function()return pop end
            local population=n.CompetitiveScope.Key(pop);row.code=n.CompetitiveScope.Code(population,client)
            local node={GetPopulation=function()return population end,GetSeasonEpoch=function()return epoch end,
                GetEvidenceRevision=function()return #row.records end,Observe=function(record)
                    row.records[#row.records+1]=record;return true
                end}
            row.level=gate and gate[k] or 3
            row.practice={}
            if fault=="version" and k==2 then n.CompetitiveManifest.fingerprint=string.rep("b",64) end
            if fault=="population" and k==2 then pop.region="US" end
            row.unlocks=0
            n.Notifications={RankedUnlocked=function()row.unlocks=row.unlocks+1 end}
            n.CompetitiveStorage={ReadDuelProgression=function()
                    if row.level>0 then return {scope="LOCAL",state="ready",policy=1,meetsUnlockLevel=row.level>=3} end
                end,LocalRecordingEnabled=function()return true end,CurrentPeerSchedule=function()return {}end,
                PeerEpoch=function()return epoch end,ActivePeerSchedule=function()return {}end,BeginLocalRun=function()return "run-"..k end,
                ReadLocalCapacity=function()return {peerEpoch=epoch,history={state="ready"},ledger={state="ready"}}end,
                OpenPeerNode=function()return node end,CommitPeerNode=function()return true end,
                CommitPractice=function(r,id,owner,key)
                    assert(id=="run-"..k..":1" and owner==ids[k] and key==population)
                    assert(n.ResultConfirmation.ValidatePracticeRecord(r) and not n.ResultConfirmation.ValidatePeerRecord(r))
                    row.practice[#row.practice+1]=r;return true
                end,
                RecordLocalObservation=function(_,r,candidate)
                    if gate and gate.cross and row.level==2 then row.level=3 end
                    row.observed[#row.observed+1]={mode=r.duelMode,candidate=candidate};return true
                end}
            if gate and gate.real then
                -- Separate synthetic character/account globals for each copy
                -- of the production storage adapter, including a fresh reload.
                local env=setmetatable({_G={}},{__index=_G})
                for _,name in ipairs({"PersonalHistory","MatchLedger","CompetitiveRules","SeasonRules",
                        "RatingEngine","LeaderboardSync","Challenges","SyncProtocol"}) do
                    assert(loadfile(core..name..".lua"))("DuelsReimagined",n)
                end
                local function BootStorage()
                    local path=core.."CompetitiveStorage.lua"
                    local chunk=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
                    chunk("DuelsReimagined",n)
                    n.CompetitiveStorage.MarkLoaded()
                    return n.CompetitiveStorage
                end
                local store=BootStorage()
                local run=assert(store.BeginLocalRun())
                local wins=row.level==2 and 4 or 16
                for id=1,wins do
                    assert(store.RecordLocalObservation(run,{scope="LOCAL",client=client,id=id,kind="standard",
                        opponent=peer,rankEligible=false,outcome="won",acceptedAt=id,endedAt=id+1,observedAt=epoch+id,
                        endType="knockout",reason="matching_result_and_finish",outcomeObserved=true,
                        finishObserved=true,resultObserved=true,conflict=false}))
                end
                assert(store.ReadDuelProgression().level==row.level)
                if gate.board then
                    -- Disjoint histories on the two accounts before their first shared duel.
                    row.reboot=BootStorage
                    local old=assert(store.OpenPeerNode())
                    local prefix=n.CompetitiveScope.TokenPrefix(population,client)
                    for j=1,gate.board[k] do
                        local z=(k-1)*1000+j
                        local x,y=ids[k],"Player-3-"..z
                        local session=prefix.."g1r88-"..z.."-1:"..prefix.."g1r89-"..z.."-1"
                        local time=epoch+j*500
                        local rec=assert(n.ResultConfirmation.DecodePeerStatements(client,table.concat({"4",client,session,x,y,"won",j,time},"|"),table.concat({"4",client,session,y,x,"lost",j,time},"|")))
                        assert(old.Observe(rec,time,time))
                    end
                    assert(store.CommitPeerNode(old))
                end
                local record=store.RecordLocalObservation
                store.RecordLocalObservation=function(runID,r,candidate)
                    row.observed[#row.observed+1]={mode=r.duelMode,candidate=candidate}
                    return record(runID,r,candidate)
                end
                row.reload=function()
                    local loaded=BootStorage()
                    local view=assert(loaded.ReadPractice())
                    assert(loaded.ReadDuelProgression().totalXP==wins*125+(k==first and 125 or 50))
                    if requestRanked then
                        assert(loaded.ReadLocalCapacity().ledger.used==1 and view.cutoff and not view.rankEligible)
                        assert(row.P.GetResultRating(1)=="placement")
                    else
                        assert(loaded.ReadLocalCapacity().ledger.used==0 and not view.cutoff and not view.rankEligible)
                    end
                    for _,v in ipairs(view.entries) do row.practice[#row.practice+1]=v.record end
                end
            end
            assert(loadfile(core.."CompetitiveLifecycle.lua"))("DuelsReimagined",n)
            row.P=n.CompetitiveLifecycle
            if gate and (gate.zone or gate.board) then
                CreateFrame=function()return {RegisterEvent=function()end,SetScript=function(_,_,cb)row.event=cb end}end
            end
            row.P.Initialize()
        end
        local a,b=peers[first],peers[3-first]
        local eligible=a.level>=3 and b.level>=3
        local agreedPractice=(not requestRanked or native) and not drop and a.level>0 and b.level>0
            and not (gate and gate.full) and fault~="version" and fault~="population"
        local ok,reason=a.P.RankedAvailability(a.peer.guid)
        assert(ok==eligible,"both characters must qualify")
        if a.level==3 and b.level==2 then assert(reason=="Opponent needs Duel Level 3") end
        if a.level==3 and b.level==0 then assert(reason=="Opponent progression unavailable") end
        if gate and gate.full then
            b.ns.CompetitiveStorage.ReadLocalCapacity=function()return {history={state="full"},ledger={state="ready"}}end
            eligible=false
            assert(not a.P.RankedAvailability(a.peer.guid))
        end
        local function publish(row,d)row.d=d;row.listener(d)end
        -- Native request observations happen on both clients before add-on
        -- messages are delivered. The receiver never changes its preference.
        for _,row in ipairs({a,b})do
            local outgoing=row==a
            publish(row,{scope="LOCAL",state="challenge",challenge={time=now,direction=outgoing and "outgoing" or "incoming",
                opponent=row.peer,kind=outgoing and "unclassified" or "standard",
                widgetChallenge=outgoing and not native,rankedWidget=outgoing and requestRanked and not native}})
            if outgoing and stagger then advance(100.1) end
        end
        assert(a.P.GetChallengeMode()==(requestRanked and not native and "Ranked" or "Unranked") and b.P.GetChallengeMode()==nil)
        advance(100+delay)
        if not drop and eligible or agreedPractice then
            assert(b.P.GetChallengeMode()==(requestRanked and not native and "Ranked" or "Unranked"))
            assert(a.P.GetSnapshot().peerState=="ready" and b.P.GetSnapshot().peerState=="ready")
        end
        -- The native DUEL_REQUESTED acceptance is represented by the real
        -- detector's accepted/countdown snapshot, not a custom accept action.
        for _,row in ipairs({a,b})do
            publish(row,{scope="LOCAL",state="accepted",active={id=1,kind="standard",rankedWidget=row==a and requestRanked and not native,opponent=row.peer}})
        end
        finished=now
        local ranked=eligible and requestRanked and not drop and not native
        for _,row in ipairs({a,b})do
            local s=row.P.GetSnapshot()
            assert(s.duelMode==(ranked and "Ranked candidate" or "Unranked"))
            assert(not ranked or s.peerState=="accepted")
            publish(row,{scope="LOCAL",state="idle",last={scope="LOCAL",client=client,id=1,kind="standard",opponent=row.peer,
                acceptedAt=now-1,endedAt=now,outcome=row==a and "won" or "lost",endType=fault=="retreat" and "retreat" or "knockout",reason="matching_result_and_finish",rankEligible=false,
                outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}})
            assert(row.P.GetRematchMode(1)==(ranked and "ranked" or "unranked"))
            if (drop or not eligible) and not agreedPractice and row==b then assert(row.P.GetLastRequestedMode(1)==nil)
            else assert(row.P.GetLastRequestedMode(1)==(requestRanked and not native and "Ranked" or "Unranked"))end
            assert(row.P.GetSnapshot().lastCountdownMode==(ranked and "Ranked candidate" or "Unranked"))
            assert((row.observed[1].candidate~=nil)==ranked)
            if agreedPractice then
                assert(row.P.GetResultRating(1)=="unranked" and not row.P.GetSnapshot().peerState)
                assert(row.observed[1].mode=="practice")
            end
        end
        if fault=="rematch" then
            local retries=0
            if gate.busyInvite then
                local discovery=b.ns.OpponentDiscovery
                local saved=discovery.GetSnapshot
                local at=now
                discovery.GetSnapshot=function()
                    local d=saved()
                    if retries<2 then d.rankOffer=nil end
                    return d
                end
                discovery.RetryInvite=function(guid,time)
                    assert(guid==b.peer.guid and time==at)
                    retries=retries+1
                    if retries==1 then return false,"cooldown",.75 end
                    return true
                end
            end
            for _,row in ipairs({a,b}) do
                publish(row,{scope="LOCAL",state="challenge",challenge={time=now,direction=row==a and "outgoing" or "incoming",
                    opponent=row.peer,kind="standard",rankedWidget=row==a}})
            end
            advance(now+(gate.busyInvite and 3 or 1))
            if gate.busyInvite then assert(retries==2 and b.P.GetChallengeMode()=="Ranked") end
            for _,row in ipairs({a,b}) do
                assert(row.P.GetSnapshot().peerState=="ready")
                publish(row,{scope="LOCAL",state="accepted",active={id=2,kind="standard",rankedWidget=row==a,opponent=row.peer}})
                assert(row.P.GetRankedCountdownCycle()==2)
            end
        end
        if gate and gate.board then
            advance(now+7)
            if gate.combat then
                InCombatLockdown=function()return true end
                for _,r in ipairs(peers) do r.event(nil,"PLAYER_REGEN_DISABLED") end
                advance(now+gate.combat)
                InCombatLockdown=function()return false end
                for _,r in ipairs(peers) do r.event(nil,"PLAYER_REGEN_ENABLED") end
            elseif gate.loading then
                for _,r in ipairs(peers) do r.event(nil,"PLAYER_ENTERING_WORLD",false,false) end
            end
            advance(now+340)
            assert(not gate.loss or gate.dropped)
            assert(not gate.stale or gate.changed)
            local firstBoard
            for k,r in ipairs(peers) do
                assert(r.P.GetDiagnosticResources().timers==0)
                local store=r.reboot()
                local v=assert(store.ReadPeerView(GetServerTime()))
                local count=#v.evidence.matched
                if gate.combat and gate.combat>300 then
                    assert(count==gate.board[k]+1,"expired sync restarted")
                else
                    assert(count==gate.board[1]+gate.board[2]+1,"incomplete standings: "..count)
                    local board=assert(v.view.Leaderboard())
                    assert(board.total==2 and board.knownRanked==2)
                    for i,m in ipairs(board.rows) do
                        assert(m.position==i and v.view.ProfileSummary(m.id).position==i)
                        assert(not firstBoard or firstBoard[i].id==m.id and firstBoard[i].rating==m.rating)
                    end
                    firstBoard=board.rows
                    local later=assert(store.ReadPeerView(epoch+r.ns.SeasonRules.DURATION+1))
                    assert(later.view.Leaderboard().total==0 and later.view.Leaderboard(1).total==2)
                end
            end
            return
        end
        if gate and gate.loseStep then assert(lostStep) end
        if gate and gate.zone then advance(now+gate.zone);b.event(nil,"PLAYER_ENTERING_WORLD",false,false) end
        advance(now+(gate and gate.real and 45 or 13))
        if gate and gate.reconnect then
            assert(b.P.GetResultRating(1)=="unconfirmed")
            advance(now+300)
            b.discovered();b.discovered()
            advance(now+45)
        end
        if gate and gate.real and ranked then
            assert(a.P.GetResultRating(1)=="placement" and b.P.GetResultRating(1)=="placement")
            -- The original losing request can still be backing off. Require
            -- both sync owners to drain within their normal five-minute limit.
            advance(now+275)
        end
        if gate and gate.receiptLoss then assert(a.lostReceipt) end
        local saved=agreedPractice and not (gate and gate.receiptLoss=="all") and (not fault or fault=="duplicate" or fault=="retry" or fault=="rematch")
        for _,row in ipairs({a,b}) do
            if row.reload then row.reload() end
            assert(#row.practice==(saved and 1 or 0),tostring(fault).." practice result count")
            assert(#row.observed==1 and (row.sent or 0)<=6 and row.P.GetDiagnosticResources().timers==0)
            if fault=="rematch" then assert(row.P.GetRankedCountdownCycle()==2) end
        end
        if saved then assert(a.practice[1].id==b.practice[1].id and a.practice[1].statement2==b.practice[1].statement2) end
        if gate and gate.cross then
            assert(a.P.RankedAvailability(a.peer.guid) and b.P.RankedAvailability(b.peer.guid))
            assert(a.unlocks+b.unlocks==1 and not ranked)
        else assert(a.unlocks+b.unlocks==0) end
        assert(a.prefs==not requestRanked and b.prefs==receiverPrefersUnranked)
        if gate and gate.real and ranked then
            -- The real store and current result label were checked after reopen.
            assert(a.reload and b.reload and #a.practice==0 and #b.practice==0)
            return
        end
        assert(#a.records==(ranked and 1 or 0) and #b.records==(ranked and 1 or 0))
        if ranked then assert(a.records[1].id==b.records[1].id and a.records[1].winner==b.records[1].winner)end
    end
    for _,gate in ipairs({{board={45,45},stale=true},{board={6,7},combat=6},{board={6,7},combat=301},
            {board={4,4},loading=true},{board={4,5},loss=true}}) do
        gate[1],gate[2],gate.real=3,3,true
        Scenario(true,false,2,false,false,false,false,gate)
    end
    for _,reverse in ipairs({false,true})do
        for _,ranked in ipairs({false,true})do
            for _,practice in ipairs({false,true})do Scenario(ranked,practice,2,false,reverse,false)end
        end
    end
    for _,gate in ipairs({{2,2},{2,3,cross=true},{3,2,cross=true},{0,3},{3,0},{3,3,full=true}}) do
        for _,rev in ipairs({true,false}) do Scenario(true,true,2,false,rev,false,false,gate) end
    end
    for _,gate in ipairs({{2,2},{2,3,cross=true},{3,2,cross=true},{3,3},{0,2},{2,0}}) do
        for _,rev in ipairs({true,false}) do
            for _,native in ipairs({true,false}) do Scenario(false,false,2,false,rev,native,false,gate) end
        end
    end
    for _,rank in ipairs({true,false}) do
        Scenario(rank,false,2,false,false,false,false,{3,3,real=true,zone=1})
    end
    Scenario(true,false,2,false,false,false,false,{3,3,real=true,outage=310,reconnect=true})
    for _,gap in ipairs({8,15}) do
        Scenario(true,false,2,false,false,false,false,{3,3,real=true,outage=gap})
    end
    for _,loss in ipairs({"once","all"}) do
        Scenario(false,false,2,false,false,false,false,{3,3,real=true,receiptLoss=loss})
    end
    for _,step in ipairs({"O","A","C"}) do
        for _,rank in ipairs({true,false}) do
            Scenario(rank,false,2,false,false,false,false,{3,3,loseStep=step})
        end
    end
    for _,fault in ipairs({"duplicate","retry","noacks","oneway","conflict","wrong_sender","retreat","version","population"}) do
        Scenario(false,true,2,false,false,false,false,{2,2,fault=fault})
    end
    Scenario(false,true,2,false,false,false,false,{3,3,fault="rematch"})
    Scenario(false,true,2,false,false,false,false,{3,3,fault="rematch",busyInvite=true})
    Scenario(false,true,2,false,false,false,false,{2,2,real=true})
    Scenario(false,false,2,false,true,true,false,{2,3,real=true})
    Scenario(false,true,2,false,true,false,false,{3,2,real=true,fault="noacks"})
    Scenario(false,false,2,true,false,false,false,{2,2})
    Scenario(true,true,.35,false,false,false,true) -- initial V arrives before native request
    Scenario(true,true,42,false,false,false) -- delayed native acceptance
    Scenario(true,true,2,true,false,false) -- transport failure, never rating
    Scenario(true,true,2,false,false,true) -- native outgoing /duel stays unranked
end
print("Ranked challenge lifecycle mock: PASS (both clients, four selections, both directions, delayed native acceptance, failed transport, native duel, confirmed records and exact-mode rematch)")
print("Practice lifecycle mock: PASS (both clients, native/widget, mixed levels, agreement, retry, lost echoes, conflicts, mismatches and immediate Ranked rematch)")
