-- Uses synthetic accounts only. Exercise the shipping codec, storage and
-- timers without reading a game installation or editing a real character.
local ns,Equal=...
local epoch=assert(ns.CompetitiveStorage.PeerEpoch())
local clientNow=ns.CompetitiveScope.GetCurrent
local oldTime,oldTimer,oldCombat,oldGroup=GetServerTime,C_Timer,InCombatLockdown,ns.Group
local limit=ns.MatchLedger.GetCapacity("PEER")
local function run(client,total)
    local context={client=client,region="EU",ruleset=client=="retail" and "retail" or "pvp",faction="Alliance"}
    ns.CompetitiveScope.GetCurrent=function() return context end
    local pop=assert(ns.CompetitiveScope.Key(context))
    local prefix=assert(ns.CompetitiveScope.TokenPrefix(pop,client))
    local function guid(i)return string.format("Player-1-%08d",i)end
    local function match(i,reverse)
        local s=prefix.."g1r1-"..i.."-1:"..prefix.."g1r2-"..i.."-1"
        local t=epoch+i
        local a,b=guid(1+(i-1)%250),guid(251+(i-1+math.floor((i-1)/250))%250)
        return assert(ns.ResultConfirmation.DecodePeerStatements(client,
            table.concat({"4",client,s,a,b,reverse and "lost" or "won",i,t},"|"),
            table.concat({"4",client,s,b,a,reverse and "won" or "lost",i,t},"|")))
    end
    local ledger=assert(ns.MatchLedger.OpenPeer(client))
    for i=1,total do assert(ledger.Insert(match(i))) end
    if total==limit then
        local ok,why=ledger.Insert(match(limit+1))
        assert(not ok and why=="capacity")
        assert(ledger.Insert(match(100,true)))
        assert(ledger.Count()==limit)
        local disk=ledger.SaveSegmented(true)
        ledger=nil;collectgarbage()
        local back=assert(ns.MatchLedger.OpenSegmentedPeer(client,disk,nil,true))
        assert(back.Count()==limit and Equal(back.SaveSegmented(true),disk))
        assert(#back.ReadVariants(match(100).id)==2)
        print(client..": "..limit.." Ranked results exact reopen, refusal and late dispute PASS")
        return
    end
    local clock=epoch+total+60
    GetServerTime=function() return clock end
    local account,character
    local owner=guid(1)
    ns.Group={}
    local store=ns.CompetitiveStorage.NewPrivateTournamentFixture(function() return account,character end,
        function(a,c) account,character=a,c end,function()return client end,function()return owner end)
    store.MarkLoaded()
    local node=assert(store.OpenPeerNode())
    assert(node.MergeSaved({version=1,scope="PEER",rule=ns.CompetitiveRules.ID,client=client,population=pop,
        ledger=ledger.Save(),clocks=(function()
            local times={}
            for _,r in ipairs(ledger.Snapshot().matched) do times[r.id]={{r.time1,r.time2}} end
            return times
        end)()}))
    ledger=nil
    assert(store.CommitPeerNode(node))
    local function raw() return account.clients[client].peerPopulations[pop] end
    assert(raw().version==5 and raw().ledger.count==total)
    node=assert(store.OpenPeerNode())
    local t=match(total+1)
    assert(node.Observe(t,t.time1,t.time2))
    assert(store.CommitPeerNode(node))
    assert(raw().ledger.count==total+1)
    local schedule=ns.SeasonRules.Schedule(epoch,clock)
    local reference=assert(node.ReplaySeasonPeer(schedule))
    local queue,combat,ready={},true,0
    C_Timer={After=function(_,fn) queue[#queue+1]=fn end}
    InCombatLockdown=function() return combat end
    local function tick() assert(table.remove(queue,1))() end
    local function complete()
        local n=0
        while #queue>0 do tick();n=n+1;assert(n<50000) end
        assert(n>1)
    end
    local function request()
        local view,why=store.ReadPeerView(clock,true,function()ready=ready+1 end)
        assert(not view and why=="rebuilding")
    end
    request();tick();assert(#queue==1 and ready==0)
    combat=false;complete();assert(ready==1)
    local view=assert(store.ReadPeerView(clock))
    assert(Equal(view.replay,reference) and Equal(view.evidence,node.ReadEvidence()))
    view.replay.changes[1].gain=12345
    assert(Equal(store.ReadPeerView(clock).replay,reference))
    local personal=store.ReadPeerView(clock,true)
    assert(personal.replay.client==client and personal.evidence.client==client and personal.evidence.scope=="PEER")
    assert(#personal.replay.changes<#reference.changes and Equal(view.view.Leaderboard(),personal.view.Leaderboard()))
    local function correct(i)
        local r=match(i,true)
        assert(node.Observe(r,r.time1,r.time2));assert(store.CommitPeerNode(node))
    end
    correct(1);request();tick();correct(2);request();complete()
    assert(ready==2,"obsolete rebuild must never settle")
    assert(Equal(store.ReadPeerView(clock).replay,node.ReplaySeasonPeer(schedule)))
    local stale=node
    node=assert(store.OpenPeerNode())
    correct(3)
    local ok,why=store.CommitPeerNode(stale)
    assert(not ok and why=="stale_or_incomplete_evidence")
    local bucket=raw().ledger.segments[ns.MatchLedger.SegmentForID(t.id)]
    local original=bucket[t.id];bucket[t.id]=original..";"
    assert(not store.ReadPeerView(clock) and not store.CommitPeerNode(node))
    bucket[t.id]=original
    assert(store.ReadLocalCapacity().ledger.used==total+1)
    local target=assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,pop))
    local book={}
    for round=1,3 do
        local count=target.Count()
        local a,b=guid(1),guid(2)
        local q=assert(ns.SyncProtocol.NewCatchupPeer(client,target,"trial"..round,a,"delta",book))
        local r=assert(ns.SyncProtocol.NewResponder(client,node,true))
        for tickIndex=0,599 do
            local now=tickIndex/2
            -- Half-second transport tick, 30 fps out of combat.
            for frame=1,tickIndex==0 and 0 or 15 do
                if node.PrepareDelta(64) then break end
            end
            local ask=q.Poll(now)
            if ask then
                assert(r.Begin(ask,b,b,now,true))
            end
            local answer=r.Next(now)
            if round==1 and tickIndex==0 then assert(not answer,"cold reply deferred") end
            if answer then
                assert(#answer<=237)
                assert(q.Receive(answer,a,now))
            end
        end
        assert(target.Count()>count+200,"interrupted sync made too little progress")
    end
    assert(#book==1)
    store.MarkLoaded()
    assert(store.ReadLocalCapacity().ledger.used==total+1)
    local afterReload=assert(store.OpenPeerNode())
    assert(Equal(afterReload.Save(),node.Save()),"reload must not lose any saved correction")
    local cold=assert(ns.SyncProtocol.NewCatchupPeer(client,node,"large",guid(1),"delta",{}))
    local request=assert(cold.Poll(0))
    assert(request:find("|S|",1,true))
    print(client..": "..total.." shared results, batched parity, late corrections, stale and damaged saves, sync resumed to "..target.Count().." PASS")
end
for _,client in ipairs({"retail","forever"}) do
    run(client,8500);collectgarbage()
    run(client,limit);collectgarbage()
end
ns.CompetitiveScope.GetCurrent=clientNow
GetServerTime,C_Timer,InCombatLockdown,ns.Group=oldTime,oldTimer,oldCombat,oldGroup
