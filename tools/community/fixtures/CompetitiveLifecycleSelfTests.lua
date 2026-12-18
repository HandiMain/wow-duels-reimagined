local _,ns=...
-- Offline-only regression fixtures against the actual shipped engines.
-- Private functions are inspected only by the ordinary Lua test runner.
local T={}
local function Upvalue(fn,want)
    for i=1,255 do
        local name,value=debug.getupvalue(fn,i)
        if not name then break end
        if name==want then return value end
    end
    error("Missing offline lifecycle test upvalue: "..want)
end

function T.CompetitiveScope(emit)
    local P=assert(ns.CompetitiveScope)
    local Detect=assert(Upvalue(P.GetCurrent,"Detect"))
    local RegionFor=assert(Upvalue(Detect,"RegionFor"))
    local ReadRuleset=assert(Upvalue(Detect,"ReadRuleset"))
    local RulesetFor=assert(Upvalue(ReadRuleset,"RulesetFor"))
    emit=type(emit)=="function" and emit or function() end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    Case("all twenty supported populations are distinct",function()
        local all,keys={},{}
        for _,c in ipairs({"retail","forever"}) do
            for _,r in ipairs({"EU","US"}) do
                for _,m in ipairs(c=="retail" and {"retail"} or {"normal","pvp","rp","rp-pvp"}) do
                    for _,f in ipairs({"Alliance","Horde"}) do
                        local s={client=c,region=r,ruleset=m,faction=f}
                        local k=assert(P.Key(s));assert(not keys[k]);keys[k]=true;all[#all+1]=s
                    end
                end
            end
        end
        assert(#all==20)
        for i,a in ipairs(all) do
            local key=P.Key(a);local prefix=assert(P.TokenPrefix(key,a.client))
            assert(P.SessionMatches(key,a.client,prefix.."r1-1:"..prefix.."r2-1"))
            assert(not P.SessionMatches(key,a.client,"r1-1:r2-1"))
            for j,b in ipairs(all) do
                assert(P.Matches(a,b)==(i==j))
                if a.client==b.client then
                    local other=assert(P.TokenPrefix(P.Key(b),b.client))
                    assert(P.SessionMatches(key,a.client,prefix.."x:"..other.."y")== (i==j))
                end
            end
        end
    end)
    Case("unknown regions, unsupported modes and neutral factions fail closed",function()
        local s={client="forever",region="EU",ruleset="pvp",faction="Neutral"}
        assert(not P.Key(s) and not P.Matches(s,s))
        s.faction="Alliance";s.ruleset="hardcore";assert(not P.Key(s))
        s.ruleset="pvp";s.region="KR";assert(not P.Key(s))
        s.region=nil;assert(not P.Key(s))
        s.region="US";s.client="retail";assert(not P.Key(s))
        s.client="unknown";assert(not P.Key(s) and not P.Matches(nil,nil))
    end)
    Case("region API maps EU and Americas only",function()
        assert(RegionFor(1)=="US" and RegionFor(3)=="EU")
        for _,v in ipairs({0,2,4,5,"3",false,{}}) do assert(not RegionFor(v)) end
    end)
    Case("Forever ruleset flags including combined RP-PvP",function()
        assert(RulesetFor(false,false,false)=="normal" and RulesetFor(true,false,false)=="pvp")
        assert(RulesetFor(false,true,false)=="rp" and RulesetFor(true,true,false)=="rp-pvp")
        assert(RulesetFor(false,false,true)=="hardcore" and not RulesetFor(nil,false,false))
        local flags={PvPRuleset=213,RPRuleset=214,HardcoreRuleset=10}
        assert(ReadRuleset("forever",{IsGameRuleActive=function(id)return id==213 or id==214 end},flags)=="rp-pvp")
        assert(not ReadRuleset("forever",{IsGameRuleActive=function()error("unavailable")end},flags))
        assert(not ReadRuleset("forever",{},flags) and not ReadRuleset("forever",{},{}))
    end)
    Case("Retail faction is read without Forever ruleset assumptions",function()
        local s=Detect("retail",function()return 3 end,nil,nil,function(unit)
            assert(unit=="player");return "Alliance"
        end)
        assert(P.Key(s)=="retail:EU:retail:Alliance")
        local t=Detect("retail",function()return 1 end,nil,nil,function()return "Horde" end)
        assert(P.Key(t)=="retail:US:retail:Horde" and not P.Matches(s,t))
        s.faction="Horde";assert(not P.Matches(s,t))
    end)
    Case("failed APIs and partial observations cannot authorize a population",function()
        local s=Detect("forever",function()error("unavailable")end,nil,nil,function()return "Horde" end)
        assert(s.client=="forever" and s.faction=="Horde" and not P.Key(s))
        local t=Detect("retail",function()return 3 end,nil,nil,function()error("unavailable")end)
        assert(t.region=="EU" and not t.faction and not P.Key(t))
    end)
    Case("scoped ranking is enabled; unsupported populations remain excluded",function()
        assert(P.RankedReady() and not P.Key({client="retail",region="EU",ruleset="retail",faction="Neutral"}))
    end)
    return pass,fail
end

function T.OpponentDiscovery(emit)
    local P=assert(ns.OpponentDiscovery)
    emit=type(emit)=="function" and emit or function() end
    local passed,failed=0,0
    local before=P.GetSnapshot().revision
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local function Check(v,why) assert(v,why) end
    local function Fixture(kind)
        local time,packets,ready=100,{},true
        local offer
        local sep=kind=="forever" and " " or "-"
        local a={fullName="Alpha"..sep.."Home",guid="Player-1-AAA"}
        local b={fullName="Beta"..sep.."Other",guid="Player-2-BBB"}
        local function Make(me,other,tag)
            return P.NewSimulated({scope="SIMULATED",kind=kind,now=function()return time end,
                home=function()return "Home" end,noncePrefix=tag,
                identity=function(unit)return unit=="player" and me or unit=="target" and other end,
                available=function()return ready, "restricted" end,
                rankOffer=function()return offer end,
                send=function(body,target) packets[#packets+1]={body=body,target=target,sender=me.fullName};return true end,
                after=function()end})
        end
        return {a=Make(a,b,"100-1"),b=Make(b,a,"100-2"),packets=packets,
            advance=function(n)time=time+n end,lock=function()ready=false end,
            setOffer=function(v)offer=v end}
    end
    for _,kind in ipairs({"forever","retail"}) do
        Case(kind.." matching two-peer reply",function()
            local f=Fixture(kind)
            Check(f.a.Probe("target"),"probe failed")
            Check(f.a.GetSnapshot().state=="checking","send is not confirmation")
            local h=f.packets[1];f.b.Receive(h.body,h.sender)
            local a=f.packets[2];Check(a,"missing response")
            f.a.Receive(a.body,a.sender)
            local s=f.a.GetSnapshot()
            Check(s.state=="compatible" and s.scope=="SIMULATED" and not s.rankEligible,"matching response")
            local rev=s.revision
            f.a.Receive(a.body,a.sender)
            Check(f.a.GetSnapshot().revision==rev,"duplicate reply")
            f.advance(61)
            Check(f.a.GetSnapshot().state=="unknown","expired confirmation")
        end)
        Case(kind.." rank preference update bound to verified request",function()
            local f=Fixture(kind);local fp=string.rep("a",64)
            f.setOffer("R|1000|"..fp);assert(f.a.Probe("target"))
            local h=f.packets[1];f.b.Receive(h.body,h.sender)
            local a=f.packets[2];f.a.Receive(a.body,a.sender)
            local expiry=f.a.GetSnapshot().expiresAt
            assert(f.a.GetSnapshot().rankOffer=="R|1000|"..fp)
            f.advance(4);f.setOffer("U|1000|"..fp);f.b.PublishOffer()
            local update=assert(f.packets[3]);f.a.Receive(update.body,"Stranger-Else")
            assert(f.a.GetSnapshot().rankOffer=="R|1000|"..fp)
            f.a.Receive(update.body,update.sender)
            assert(f.a.GetSnapshot().rankOffer=="U|1000|"..fp and f.a.GetSnapshot().expiresAt==expiry)
            f.advance(61);f.a.Receive(update.body,update.sender)
            assert(f.a.GetSnapshot().state=="unknown")
        end)
        Case(kind.." no reply / late reply",function()
            local f=Fixture(kind);f.a.Probe("target")
            local h=f.packets[1];f.b.Receive(h.body,h.sender)
            f.advance(9)
            local a=f.packets[2];f.a.Receive(a.body,a.sender)
            Check(f.a.GetSnapshot().state=="unknown","late reply confirmed")
        end)
        Case(kind.." sender, nonce and identity mismatch",function()
            local f=Fixture(kind);f.a.Probe("target")
            local h=f.packets[1];f.b.Receive(h.body,h.sender)
            local a=f.packets[2]
            f.a.Receive(a.body,"Stranger-Else")
            f.a.Receive(a.body:gsub("100%-1%-1","999-1-1"),a.sender)
            f.a.Receive(a.body:gsub("Player%-2%-BBB","Player-3-CCC"),a.sender)
            f.a.Receive("malformed",a.sender)
            f.a.Receive(a.body.."|extra",a.sender)
            f.a.Receive(a.body.."\n",a.sender)
            f.a.Receive(a.body,a.sender.."|extra")
            Check(f.a.GetSnapshot().state=="checking","invalid packet confirmed")
            f.a.Receive(a.body,a.sender)
            Check(f.a.GetSnapshot().state=="compatible","valid response lost")
        end)
        Case(kind.." incompatible protocol",function()
            local f=Fixture(kind);f.a.Probe("target")
            local h=f.packets[1];f.b.Receive(h.body,h.sender)
            local a=f.packets[2]
            f.a.Receive(a.body:gsub("|1|","|2|",1),a.sender)
            Check(f.a.GetSnapshot().state=="incompatible","wrong revision accepted")
        end)
        Case(kind.." restriction, self, throttling",function()
            local f=Fixture(kind)
            Check(not f.a.Probe("player"),"self probe")
            Check(f.a.Probe("target"),"probe failed")
            Check(not f.a.Probe("target"),"duplicate probe sent")
            local h=f.packets[1];f.b.Receive(h.body,h.sender);f.b.Receive(h.body,h.sender)
            Check(#f.packets==2,"reply spam")
            f.lock();local a=f.packets[2];f.a.Receive(a.body,a.sender)
            Check(f.a.GetSnapshot().state=="checking","restricted reply accepted")
            f.advance(10);Check(not f.a.Probe("target"),"restricted send")
            Check(#f.packets==2,"restricted traffic")
        end)
        Case(kind.." world reset and snapshot isolation",function()
            local f=Fixture(kind);f.a.Probe("target")
            local s=f.a.GetSnapshot();s.opponent.guid="changed"
            Check(f.a.GetSnapshot().opponent.guid~="changed","mutable identity")
            local h=f.packets[1];f.b.Receive(h.body,h.sender)
            f.a.Reset();local a=f.packets[2];f.a.Receive(a.body,a.sender)
            Check(f.a.GetSnapshot().state=="idle","old reply after reset")
        end)
    end
    Case("live discovery untouched",function()Check(P.GetSnapshot().revision==before,"live revision changed")end)
    return passed,failed
end

function T.CompetitiveLifecycle(emit)
    local P=assert(ns.CompetitiveLifecycle)
    local ChallengeMode=assert(Upvalue(P.Initialize,"ChallengeMode"))
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local a,b="Player-1-AAA","Player-2-BBB"
    local epoch=1000
    for _,client in ipairs({"forever","retail"}) do
        local function Fixture()
            local now=100
            local sep=client=="forever" and " " or "-"
            local names={"Alpha"..sep.."Home","Beta"..sep.."Other"}
            local ids={a,b}
            local f={peers={},discovery={},agreement={},queue={}}
            for i=1,2 do
                local j=3-i
                local x=ns.DuelDetection.NewSandbox(client,false)
                x.people.player={fullName=names[i],guid=ids[i]}
                x.people.target={fullName=names[j],guid=ids[j]}
                local peer={box=x,writes=0}
                function peer.open()
                    local d=ns.CompetitiveStorage.NewSimulated(function()return peer.account,peer.character end,
                        function(aa,cc)peer.account=aa;peer.character=cc;peer.writes=peer.writes+1 end,
                        function()return client end,function()return ids[i] end)
                    d.MarkLoaded();return d
                end
                f.peers[i]=peer
                f.discovery[i]=assert(ns.OpponentDiscovery.NewSimulated({scope="SIMULATED",kind=client,
                    now=function()return now end,home=function()return "Home" end,noncePrefix="peer-"..i,
                    identity=function(unit)return x.people[unit]end,available=function()return true end,
                    send=function(body,target)
                        assert(target==names[j]);f.queue[#f.queue+1]={to=j,from=i,body=body};return true
                    end,after=function()end}))
            end
            function f.discover()
                assert(f.discovery[1].Probe("target") and f.discovery[2].Probe("target"))
                local i=1
                while i<=#f.queue do
                    assert(i<=4,"unexpected discovery loop")
                    local q=f.queue[i];f.discovery[q.to].Receive(q.body,names[q.from]);i=i+1
                end
                assert(#f.queue==4)
                for k=1,2 do assert(f.discovery[k].GetSnapshot().state=="compatible") end
                f.queue={}
            end
            function f.challenge()
                f.peers[1].box.Outgoing("target")
                f.peers[2].box.Fire("DUEL_REQUESTED",names[1])
                for k=1,2 do assert(f.peers[k].box.detector.GetSnapshot().state=="challenge") end
            end
            function f.agree(dropFinal,badBuild)
                local descriptor=assert(ns.CompetitiveIntegrity.SeasonDescriptor(client,epoch))
                for k=1,2 do
                    local i=k;local j=3-i
                    local d=f.discovery[i].GetSnapshot()
                    local s=f.peers[i].box.detector.GetSnapshot()
                    local remote=badBuild and descriptor.."x" or descriptor
                    if not ns.CompetitiveIntegrity.CompareSeasonSimulated(client,epoch,remote).compatible then return false end
                    f.agreement[i]=ns.PeerAgreement.NewSimulated(client,"peer-"..i,function()return now end,
                        function()return true end,function(body,target)
                            assert(target==d.opponent.key)
                            f.queue[#f.queue+1]={to=j,from=i,body=body};return true
                        end)
                    f.peers[i].discovery={state=d.state,protocol=d.protocol,guid=d.opponent.guid,key=d.opponent.key,expiresAt=d.expiresAt}
                    f.peers[i].challenge={state=s.state,me=ids[i],peer=s.challenge.opponent.guid,
                        direction=s.challenge.direction,kind=s.challenge.kind}
                end
                assert(f.agreement[2].Begin(f.peers[2].challenge,f.peers[2].discovery,true))
                assert(f.agreement[1].Begin(f.peers[1].challenge,f.peers[1].discovery,true))
                local i=1
                while i<=#f.queue do
                    assert(i<=3,"unexpected agreement loop")
                    local q=f.queue[i]
                    if not(dropFinal and i==3) then
                        f.agreement[q.to].Receive(q.body,f.peers[q.to].discovery.key)
                    end
                    i=i+1
                end
                assert(#f.queue==3);f.queue={}
                return true
            end
            function f.countdown()
                for i=1,2 do
                    local x=f.peers[i].box
                    x.Fire("CHAT_MSG_SYSTEM","Duel starting: 3")
                    local s=x.detector.GetSnapshot();assert(s.active)
                    if f.agreement[i] then f.agreement[i].Freeze(s.active.opponent.guid,true) end
                end
            end
            function f.finish(mode)
                for i=1,2 do
                    local peer=f.peers[i];local x=peer.box
                    x.Advance(4)
                    local winner=mode=="conflict" and names[i] or names[1]
                    local loser=winner==names[1] and names[2] or names[1]
                    local msg=mode=="retreat" and (loser.." has fled from "..winner.." in a duel") or (winner.." has defeated "..loser.." in a duel")
                    if i==1 then x.Fire("DUEL_FINISHED");x.Fire("CHAT_MSG_SYSTEM",msg)
                    else x.Fire("CHAT_MSG_SYSTEM",msg);x.Fire("DUEL_FINISHED") end
                    peer.result=assert(x.detector.GetSnapshot().last)
                    peer.candidate=f.agreement[i] and f.agreement[i].Snapshot() or nil
                    assert(peer.open().UpdateRecords(true,function(_,h,run)return h.Observe(run,peer.result,peer.candidate)end))
                end
            end
            function f.settle(dropSecond)
                local p,q=f.peers[1],f.peers[2]
                if not p.candidate or not p.candidate.candidate then return "unranked" end
                local collector=ns.ResultConfirmation.NewSimulated(client,p.candidate.session,a,b)
                for i=1,2 do
                    local peer=f.peers[i]
                    local statement=ns.ResultConfirmation.MakeSimulatedStatement({scope="SIMULATED",client=client,
                        me=ids[i],peer=ids[3-i],cycle=peer.result.id,agreement=peer.candidate},peer.result)
                    if statement and not(dropSecond and i==2) then assert(collector.Receive(statement,ids[i])) end
                end
                collector.Close();local snapshot=collector.Snapshot()
                if snapshot.record then
                    for i=1,2 do assert(f.peers[i].open().UpdateSeasonEvidence(epoch,snapshot.record,epoch+10,epoch+11)) end
                end
                return snapshot.state,snapshot.record
            end
            function f.stats(i) return assert(f.peers[i].open().ReadRecords()).history end
            function f.archive(i) return f.peers[i].open().ReadSeasonArchive(epoch+11) end
            return f
        end
        Case(client.." full lifecycle and peer replay convergence",function()
            local f=Fixture();f.discover();f.challenge();assert(f.agree());f.countdown();f.finish()
            assert(f.stats(1).categories.pending.total==1 and not f.archive(1))
            local state,record=f.settle();assert(state=="matched" and record.winner==a and not record.rankEligible)
            for i=1,2 do
                local s=assert(f.archive(i));assert(s.players[a].rating==1100 and s.players[b].rating==909 and s.matched==1 and not s.rankEligible)
                assert(f.stats(i).overall.total==1 and f.stats(i).categories.matched.total==1)
                assert(s.players[a].rank.provisional and s.changes[1].gain==100)
            end
            -- Season-aware fixture wire binds evidence to the balanced policy and calendar.
            local part=f.peers[1].account.clients[client]
            local source=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch,{version=1,scope="SIMULATED",client=client,
                rule=ns.CompetitiveRules.ID,ledger=part.ledger,clocks=part.season.clocks}))
            local target=assert(ns.LeaderboardSync.OpenSeasonSimulated(client,epoch))
            local req=ns.SyncProtocol.NewRequester(client,target,"integration")
            local res=ns.SyncProtocol.NewResponder(client,source)
            local request=assert(req.Begin(a,1,0));assert(request:match('^Q|2|'));assert(res.Begin(request,b,b,0))
            local t=0
            while true do
                local body,peer=res.Next(t);if not body then break end
                assert(peer==b and #body+3<=240 and body:match('^R|2|'));assert(req.Receive(body,a,t));t=t+0.5;assert(t<120)
            end
            local remote=assert(target.ReplaySeasonSimulated({epoch=epoch,asOf=epoch+11}))
            assert(remote.matched==1 and remote.players[a].rating==1100 and remote.players[b].rating==909 and remote.completeness=="unknown")
            local writes=f.peers[1].writes
            local ok,why=f.peers[1].open().UpdateSeasonEvidence(epoch,record,epoch+10,epoch+11)
            assert(ok and why=="unchanged" and f.peers[1].writes==writes)
            local past=assert(f.peers[1].open().ReadSeasonArchive(epoch+ns.SeasonRules.DURATION))
            assert(past.history[1].players[a].rating==1100 and #past.standings==0)
        end)
        Case(client.." absent addon keeps personal stats only",function()
            local f=Fixture();f.challenge();f.countdown();f.finish();assert(f.settle()=="unranked")
            assert(f.stats(1).categories.unranked.wins==1 and f.stats(2).categories.unranked.losses==1 and not f.archive(1))
        end)
        Case(client.." missing final agreement cannot settle",function()
            local f=Fixture();f.discover();f.challenge();assert(f.agree(true));f.countdown();f.finish()
            assert(f.settle()=="unconfirmed" and f.stats(1).categories.pending.total==1 and f.stats(2).categories.unranked.total==1 and not f.archive(1))
        end)
        Case(client.." incompatible build leaves duel unranked",function()
            local f=Fixture();f.discover();f.challenge();assert(not f.agree(false,true));f.countdown();f.finish()
            assert(f.settle()=="unranked" and f.stats(1).categories.unranked.wins==1 and not f.archive(1))
        end)
        Case(client.." retreat remains personal only",function()
            local f=Fixture();f.discover();f.challenge();assert(f.agree());f.countdown();f.finish("retreat")
            assert(f.settle()=="unconfirmed" and f.stats(1).overall.theyFled==1 and f.stats(2).overall.fled==1 and not f.archive(1))
        end)
        Case(client.." conflicting or missing outcome cannot alter ratings",function()
            local f=Fixture();f.discover();f.challenge();assert(f.agree());f.countdown();f.finish("conflict")
            assert(f.settle()=="disputed" and f.stats(1).overall.wins==1 and f.stats(2).overall.wins==1 and not f.archive(1))
            f=Fixture();f.discover();f.challenge();assert(f.agree());f.countdown();f.finish()
            assert(f.settle(true)=="unconfirmed" and f.stats(1).categories.pending.total==1 and not f.archive(1))
        end)
    end
    Case("only explicit widget outgoing intent can rank",function()
        assert(ChallengeMode({direction="outgoing"},"R")=="P")
        assert(ChallengeMode({direction="outgoing",rankedWidget=true},"R")=="R")
        assert(ChallengeMode({direction="outgoing",rankedWidget=true},"P")=="R")
        assert(ChallengeMode({direction="incoming"},"R")==nil)
        assert(ChallengeMode({direction="incoming"},"P")==nil)
        assert(ChallengeMode({direction="unknown"},"R")=="P")
    end)
    Case("rank eligibility is exact-target and independent of preference",function()
        local guid="Player-2-BBB";local fp=string.rep("a",64)
        local d={state="compatible",opponent={guid=guid},rankOffer="R|1000|"..fp}
        local ok,_,selectable=P.EvaluateRankOffer(d,guid,1000,fp);assert(ok and selectable)
        d.rankOffer="U|1000|"..fp;ok,_,selectable=P.EvaluateRankOffer(d,guid,1000,fp)
        assert(ok and selectable)
        d.rankOffer="R|1001|"..fp;ok,_,selectable=P.EvaluateRankOffer(d,guid,1000,fp);assert(not ok and not selectable)
        d.rankOffer="R|1000|"..fp;assert(not P.EvaluateRankOffer(d,"Player-3-CCC",1000,fp))
        d.state="unknown";assert(not P.EvaluateRankOffer(d,guid,1000,fp))
    end)
    Case("integration remains simulation only",function()
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
    end)
    return passed,failed
end

return T

