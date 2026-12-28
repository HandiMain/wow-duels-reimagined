-- Offline policy study. Run from the repository root with Lua 5.1.
-- This is NOT a rule change. The session probes use the addon as installed.
-- The policy models below do not write the addon's journals.
local mode,base=...
base=base or "addon/DuelsReimagined/"
local run=assert(loadfile("tools/community/fixtures/TournamentGroupSimulation.lua"))(base,"library")
local clients={"retail","forever"}
local function Probe(case)
    return function(h,a,b,wait,view,people)
        local function Ready()
            for _,x in ipairs({a,b}) do x.cmd("offer");wait(2);x.cmd("ready");wait(24) end
            a.cmd("offer");wait(3)
            assert(a.duel and b.duel and a.mark==b.mark)
        end
        local function Play(first,second)
            Ready()
            a.play(first);wait(1);b.play(second);wait(35)
        end
        local function Next()h.cmd("assign");wait(28) end
        local function Final()
            local v=view().bracket
            return v.rounds[#v.rounds][1]
        end
        local function Show(...)
            local locks=0
            for _,x in ipairs({h,a,b}) do if x.read().commitment then locks=locks+1 end end
            print("  observed",case,view().bracket.state,"active commitments",locks,...)
        end
        if case=="ready-expired" or case=="reopen-armed" then
            Ready()
            if case=="ready-expired" then wait(125)
            else b.cmd("stop");b.cmd("player");wait(25) end
            b.cmd("offer");wait(3)
            local success,why=b.session.Command("ready")
            Show(view().assignmentStatus,b.session.GetProjection().assignmentStatus,
                "listening",not not b.duel,"can ready again",success,why)
            assert(not view().bracket.champion)
            assert(not b.duel and b.session.GetProjection().expiredReady and not success)
            h.cmd("hold");wait(25)
            a.cmd("ack");wait(22);b.cmd("ack");wait(22);h.cmd("resume");wait(30)
            Next();Play("won","lost");assert(view().bracket.champion==people[2].guid)
            Show("reassigned successfully")
        elseif case=="missing" or case=="missing-offline" or case=="lost-message" or case=="lost-twice" then
            Ready()
            a.play("won");wait(1)
            local sends=0
            if case~="missing" then
                b.drop=function(body)
                    if body:sub(1,2)=="U|" then
                        sends=sends+1;return case=="missing-offline" or sends==1 or case=="lost-twice" and sends==2
                    end
                end
                b.play("lost")
            end
            wait(12)
            assert(#h.read().bracket.reports==1 and not view().bracket.champion)
            assert(view().awaitingResult and not view().offline)
            if case=="missing-offline" then
                -- Fork the real pending journal. Direct calls cannot override
                -- an existing report. Old, already recorded events still load.
                local saved=h.read().bracket
                local owner=people[1].guid
                local ad=saved.checkpoint.ad
                local engine=assert(h.bracket.OpenSimulated(ad,owner,saved))
                local m=Final()
                local rec={kind="offline",event=ad.id,match=m.id,revision=1,loser=people[2].guid,
                    since=saved.startedAt+100,at=saved.startedAt+400}
                assert(not engine.ForfeitOffline(rec))
                assert(not engine.Withdraw(m.a,{event=ad.id,match=m.id}))
                assert(not engine.Withdraw(m.b,{event=ad.id,match=m.id}))
                saved.reports[2]=rec
                assert(h.bracket.OpenSimulated(ad,owner,saved))
                assert(not h.recovery.FinalRecord(ad.client,owner,saved,h.recovery.InitialControl(saved),
                    rec.at+1,{[people[3].guid]=saved}))
                people[2].online=false;h.roster();h.cmd("stop");h.cmd("host");wait(15)
                assert(view().awaitingResult and not view().offline)
            end
            wait(320)
            if case=="missing-offline" then
                assert(sends==3 and not view().bracket.champion and not Final().forfeit)
                assert(not h.session.Command("finalize"))
                people[2].online=true;h.roster();b.drop=nil
                b.cmd("report");wait(35)
                assert(view().bracket.champion==people[2].guid)
                Show("protected through outage, manual retry confirmed correct winner")
            elseif case=="lost-message" or case=="lost-twice" then
                assert(sends==(case=="lost-twice" and 3 or 2) and #h.read().bracket.reports==2 and view().bracket.champion==people[2].guid)
                Show("automatically recovered on send",sends)
            else
                Show("pause",h.session.Command("hold"),"winner",view().bracket.champion,"forfeit",Final().forfeit and Final().forfeit.reason)
            end
        elseif case=="host-away" then
            Ready()
            h.cmd("stop")
            a.play("won");wait(1);b.play("lost");wait(60)
            assert(a.read().privateSeat.phase=="reported" and b.read().privateSeat.phase=="reported")
            h.cmd("host");wait(35)
            if not view().bracket.champion then
                a.cmd("report");b.cmd("report");wait(35)
            end
            Show("recovered",view().bracket.champion==people[2].guid)
            assert(view().bracket.champion==people[2].guid)
        elseif case=="final-ack" then
            Play("won","lost");assert(view().bracket.champion==people[2].guid)
            a.cmd("ack");wait(20);people[3].online=false;h.roster();wait(330)
            assert(not h.session.Command("finalize"))
            Show("final loser absent, no second acknowledgement")
            people[3].online=true;h.roster();b.cmd("ack");wait(25);h.cmd("finalize");wait(45)
            assert(not a.read().commitment and not b.read().commitment)
        else
            Play("won","won");assert(view().bracket.state=="disputed")
            a.cmd("consent-replay");wait(20)
            if case=="refuse" then
                wait(620);Show("one consent only")
            else
                b.cmd("consent-replay");wait(28);Next()
                if case=="new-game" then
                    Play("won","lost");Next();Play("lost","won");Next();Play("won","won")
                elseif case=="clean-replay" then
                    Play("lost","won");assert(view().bracket.champion==people[3].guid)
                    Show("confirmed by both");return
                else
                    Play("lost","lost")
                end
                assert(view().bracket.state=="disputed" and not view().bracket.champion)
                h.cmd("stop");h.cmd("host");wait(30)
                local m=Final()
                Show("score",m.wins[1],m.wins[2],"can replay",not not a.session.GetProjection().canConsentReplay,
                    "can cancel",not not h.session.Command("cancel"),"can finalize",not not h.session.Command("finalize"))
            end
        end
    end
end
local function Probes(cases)
    for _,client in ipairs(clients) do
        print("Current three-client sessions",client)
        for _,case in ipairs(cases or {"repeat","new-game","refuse","clean-replay","ready-expired","reopen-armed",
            "missing","missing-offline","lost-message","lost-twice","host-away","final-ack"}) do
            run(client,case,Probe(case),case=="new-game" and 3 or 1)
        end
    end
end
if mode=="regression" then
    Probes({"lost-message","lost-twice","missing-offline","ready-expired","reopen-armed"})
    return
end
if mode~="model" and mode~="large" then Probes() end
-- Policy comparison only. All alternatives see the same inputs.
-- Times are seconds after a verified conflict, not estimated player behaviour.
-- "late" approvals cannot reopen a closed bracket. Silence is never a loss.
local function Decision(policy,kind,trace,window)
    if trace.ownerGone then return "no-owner" end
    local readyAt=trace.ownerBack or 0
    local deadline=window
    local approvals,close={},{}
    local at=math.max(trace.when or 30,readyAt)
    local votes={{"A",1},{"A",1},{"B",0},{"outsider",1}}
    if trace.both then votes[#votes+1]={"B",1} end
    for _,v in ipairs(votes) do
        if v[2]==1 and (v[1]=="A" or v[1]=="B") and not trace.silent then
            if trace.replay then approvals[v[1]]=true end
            if trace.endEvent then close[v[1]]=true end
        end
    end
    local canReplay=kind=="first" or policy=="per-game" and kind=="later" or policy=="two-total"
    local bounded=policy=="whole" or policy=="match" or policy=="per-game" or policy=="two-total"
    if canReplay and approvals.A and approvals.B and (not bounded or at<deadline) then
        -- Consent alone never scores. Start a fresh attempt and require two
        -- matching game reports. Never use a consent deadline as a fight timer.
        if trace.outcome=="one" then return "pending" end
        if trace.outcome=="match" then return "played" end
        assert(trace.outcome=="conflict")
        -- A second vote must refer to the new dispute. No previous votes carry.
        close={}
    end
    if policy=="host" then return "unsupported" end
    if policy=="all" or policy=="majority" then
        local votes=(close.A and 1 or 0)+(close.B and 1 or 0)+(trace.hostVote and 1 or 0)
        if votes>=(policy=="all" and 3 or 2) then return "ended" end
    end
    if not bounded then return "held" end
    if policy=="whole" then return "ended" end
    return "void-pair"
end
local traces={
    {label="prompt",both=true,replay=true,outcome="match"},
    {label="another conflict",both=true,replay=true,outcome="conflict"},
    {label="only one report",both=true,replay=true,outcome="one"},
    {label="all close",both=true,endEvent=true,hostVote=true},
    {label="host plus A",endEvent=true,hostVote=true},
    {label="both fighters close",both=true,endEvent=true},
    {label="both absent",silent=true,hostVote=true},
    {label="duplicate and stale votes",replay=true,endEvent=true},
    {label="B returns at 119s",both=true,replay=true,when=119,outcome="match"},
    {label="B returns at 121s",both=true,replay=true,when=121,outcome="match"},
    {label="B returns at 299s",both=true,replay=true,when=299,outcome="match"},
    {label="B returns at 301s",both=true,replay=true,when=301,outcome="match"},
    {label="host back at 160s",ownerBack=160,both=true,replay=true,outcome="match"},
    {label="host never returns",ownerGone=true,both=true,replay=true,outcome="match"}
}
local policies={"current","all","majority","host","whole","match","per-game","two-total"}
local outcomes={"played","held","ended","void-pair","unsupported","pending","no-owner"}
local function Compare()
    for _,kind in ipairs({"first","later","repeat"}) do
        print("Hypothetical decisions",kind,unpack(outcomes))
        for _,policy in ipairs(policies) do
            local stats={}
            for _,trace in ipairs(traces) do
                local result=Decision(policy,kind,trace,300)
                stats[result]=(stats[result] or 0)+1
                if trace.ownerGone then assert(result=="no-owner") end
                if result=="played" then assert(trace.replay and trace.both and trace.outcome=="match") end
                if result=="unsupported" then assert(policy=="host") end
                if trace.label=="duplicate and stale votes" then assert(result~="played" and (policy~="majority" or result=="held")) end
            end
            local row={}
            for _,k in ipairs(outcomes) do row[#row+1]=stats[k] or 0 end
            print("  model",policy,unpack(row))
        end
    end
    for _,window in ipairs({120,300,600}) do
        local played=0
        for _,t in ipairs(traces) do if Decision("per-game","later",t,window)=="played" then played=played+1 end end
        print("Later game, response window",window,"matching fresh outcomes",played)
        for _,delta in ipairs({-1,0,1}) do
            local t={both=true,replay=true,when=window+delta,outcome="match"}
            assert(Decision("per-game","later",t,window)==(delta<0 and "played" or "void-pair"))
        end
    end
end
Compare()
-- The real engine supplies every draw and all clean series scores. For each
-- played series in that draw, separately remove its winner and propagate
-- empty slots in a scratch copy. Other matches with two entrants are assumed
-- to finish cleanly. No champion by default when the final lacks an opponent.
local ns={}
for _,file in ipairs({"CompetitiveScope","TournamentState","TournamentRegistration","TournamentBracket","TournamentRecovery"}) do
    assert(loadfile(base.."Core/"..file..".lua"))("DuelsReimagined",ns)
end
local B,T=ns.TournamentBracket,ns.TournamentState
local function Start(client,capacity,count,best)
    local s={client=client,region="EU",faction="Alliance",ruleset=client=="forever" and "pvp" or "retail"}
    local h,stamp="Player-1-HOST",1795622400
    local d=T.DraftDefaults()
    d.name="Dispute Study";d.location="Meeting place";d.startUTC="2026-11-25 18:00";d.capacity=capacity;d.bestOf=best
    d=assert(T.ValidateDraft(client,d,stamp,s.region,s.ruleset,s.faction))
    local ad={scope="SIMULATED",version=1,id=h..":"..stamp..":1",owner=h,organizer="Organizer",
        state="open",publishedAt=stamp,serial=1,revision=1+2*count,draft=d,count=count}
    for k,v in pairs(s) do ad[k]=v end
    local roster={}
    for i=1,count do roster[i]={guid=string.format("Player-1-P%02d",i),name="Player "..i,level=30,checkedIn=true} end
    return assert(B.NewSimulated(s,h,{ad=ad,roster=roster},d.startAt,h)),s,h
end
local function Void(v,blocked)
    local entries=v.slots
    local played,emptyFinal=0,false
    for round,rows in ipairs(v.rounds) do
        local nextRound={}
        for i,m in ipairs(rows) do
            local a,b=entries[2*i-1],entries[2*i]
            if m.id==blocked then
                assert(a and b)
                nextRound[i]=false
            elseif a and b then
                played=played+1
                nextRound[i]=a
            else
                nextRound[i]=a or b or false
                if round==#v.rounds then emptyFinal=true end
            end
        end
        entries=nextRound
    end
    if emptyFinal then return "walkover",played end
    if not entries[1] then return "disputed-final",played end
    return "played-final",played
end
local function Pair(d,v,m,g,winner,attempt,disagree)
    local report={event=v.event,match=m.id,game=g,attempt=attempt,winner=winner,evidence=m.id..":"..g..":"..(attempt or 0)}
    local ok,why=d.Report(m.a,report)
    assert(ok and why=="pending")
    if disagree then report.winner=winner==m.a and m.b or m.a end
    ok,why=d.Report(m.b,report)
    assert(ok and why==(disagree and "disputed" or "confirmed"))
end
local function CheckConflict(d,s,h,m,g)
    -- Fork the real bracket immediately before the deciding game.
    local fork=assert(B.OpenSimulated(s,h,d.Save()))
    local v=fork.Snapshot()
    Pair(fork,v,m,g,m.a,nil,true)
    local q=fork.Snapshot().dispute
    local consent={event=v.event,match=m.id,game=g,revision=q.revision}
    assert(fork.ConsentReplay(m.a,consent))
    assert(fork.ConsentReplay(m.a,consent) and fork.Snapshot().state=="disputed")
    assert(fork.ConsentReplay(m.b,consent))
    Pair(fork,v,m,g,m.b,1,true)
    local saved=fork.Save()
    fork=assert(B.OpenSimulated(s,h,saved))
    local final=fork.Snapshot()
    assert(final.state=="disputed" and not final.champion)
    local row=final.rounds[m.round][m.index]
    assert(row.wins[1]+row.wins[2]==g-1)
    assert(not fork.ConsentReplay(m.a,consent))
    consent.revision=final.dispute.revision
    assert(fork.ConsentReplay(m.a,consent) and fork.ConsentReplay(m.b,consent))
    Pair(fork,v,m,g,m.a,2,true)
    final=fork.Snapshot()
    consent.revision=final.dispute.revision
    assert(not fork.ConsentReplay(m.a,consent))
    local rec={kind="unresolved",event=v.event,match=m.id,revision=final.revision,
        since=saved.startedAt+20,at=saved.startedAt+20}
    assert(fork.Unresolved(rec) and not fork.Unresolved(rec))
    fork=assert(B.OpenSimulated(s,h,fork.Save()))
    local closed=fork.Snapshot().rounds[m.round][m.index]
    assert(closed.unresolved and not closed.winner and closed.wins[1]+closed.wins[2]==g-1)
    -- Play out the actual remaining bracket and compare with the independent model.
    local expected=Void(v,m.id)
    while true do
        local state=fork.Snapshot()
        if state.state~="running" then
            if expected=="played-final" then
                assert(state.state=="completed" and state.champion and state.champion~=m.a and state.champion~=m.b)
            else assert(state.state=="unresolved" and not state.champion) end
            break
        end
        local nextMatch
        for _,round in ipairs(state.rounds) do for _,r in ipairs(round) do
            if r.state=="ready" then nextMatch=r;break end
        end end
        assert(nextMatch and nextMatch.a~=m.a and nextMatch.b~=m.a and nextMatch.a~=m.b and nextMatch.b~=m.b)
        for i=1,math.floor(g/2)+1 do Pair(fork,state,nextMatch,i,nextMatch.a) end
    end
    assert(not ns.TournamentRecovery.FinalRecord(s.client,h,saved,ns.TournamentRecovery.InitialControl(saved),saved.startedAt+90,{}))
end
-- Every series goes to game five after two disputed attempts.
local function Large(client,repeatCount)
    local d,s,h=Start(client,32,32,5)
    while d.Snapshot().state=="running" do
        local v=d.Snapshot()
        local m
        for _,round in ipairs(v.rounds) do for _,r in ipairs(round) do
            if r.state=="ready" then m=r;break end
        end end
        for game=1,4 do Pair(d,v,m,game,game%2==1 and m.a or m.b) end
        for attempt=1,repeatCount do
            Pair(d,v,m,5,m.a,attempt>1 and 1 or nil,true)
            local q={event=v.event,match=m.id,game=5,revision=d.Snapshot().dispute.revision}
            assert(d.ConsentReplay(m.a,q) and d.ConsentReplay(m.b,q))
        end
        Pair(d,v,m,5,m.a,repeatCount>0 and repeatCount or nil)
    end
    local saved=d.Save()
    local cp=saved.checkpoint
    local view=assert(B.OpenSimulated(s,h,saved)).Snapshot()
    assert(view.champion and #saved.reports==31*(10+4*repeatCount))
    local R=ns.TournamentRegistration
    local function Actor(guid,name)
        local a={guid=guid,name=name}
        for k,v in pairs(s) do a[k]=v end
        return a
    end
    local peer=Actor(view.champion,"Finalist")
    local host=Actor(h,cp.ad.organizer)
    local journal={character=h,client=client,bracket=saved,control=ns.TournamentRecovery.InitialControl(saved),
        checkpoint={host=cp,receipts={}}}
    local now=saved.startedAt+1
    local function Clock()return now end
    local function Resolve(name)return name=="host" and host or peer end
    local engine=assert(R.OpenRegistrationSession(s,host,Clock,Resolve,
        {ReadTournamentJournal=function()return journal end,CommitTournamentJournal=function()error("write") end},"host"))
    local reader=assert(R.OpenPrivateProgressFetch(s,h,cp.ad.id,peer.guid,7,Clock,Resolve))
    local pages=0
    while not reader.Snapshot() do
        now=now+1;pages=pages+1;assert(pages<200)
        local parts=assert(engine.Receive("peer",assert(reader.Request())))
        for _,body in ipairs(parts) do
            assert(#body<=237 and reader.Receive("host",body))
        end
    end
    local progress=reader.Snapshot()
    assert(progress.bracket.champion==view.champion and #progress.saved.reports==#saved.reports)
    local sender=assert(R.OpenPrivateProgressEcho(s,peer,progress,8))
    local packets=0
    while true do
        local body,last=sender.Next()
        now=now+1;packets=packets+1
        assert(body and #body<=237 and packets<200)
        if last then
            local bad=body:sub(1,-2)..(body:sub(-1)=="0" and "1" or "0")
            assert(not engine.PrivateReceiveEcho("peer",bad))
            now=now+1
        end
        local ack=engine.PrivateReceiveEcho("peer",body)
        if last then assert(ack and R.PrivateEchoReceipt(s,8,1,#saved.reports,ack[1]));break end
        assert(not ack)
    end
    print(client,"32 entrants","reports",#saved.reports,"requests",pages,"exact acknowledgement packets",packets)
end
for _,client in ipairs(clients) do Large(client,0);Large(client,2) end
if mode=="large" then return end
local function Sweep()
    local boards,cases,final,walkover,other=0,0,0,0,0
    for _,client in ipairs(clients) do
        for _,cap in ipairs({4,8,16,32}) do
            for n=2,cap do for _,best in ipairs({1,3,5}) do
                local d,s,h=Start(client,cap,n,best)
                local seen,safe=0,0
                while true do
                    local v=d.Snapshot()
                    if v.state=="completed" then assert(v.champion);break end
                    local m
                    for _,round in ipairs(v.rounds) do
                        for _,r in ipairs(round) do if r.state=="ready" then m=r;break end end
                        if m then break end
                    end
                    assert(m)
                    for g=1,best-1 do Pair(d,v,m,g,g%2==1 and m.a or m.b) end
                    CheckConflict(d,s,h,m,best)
                    local kind,played=Void(v,m.id)
                    if kind=="played-final" then safe=safe+1;other=other+1
                    elseif kind=="walkover" then walkover=walkover+1
                    else final=final+1 end
                    assert(played==(kind=="disputed-final" and n-2 or n-3))
                    Pair(d,v,m,best,m.a)
                    seen=seen+1
                end
                assert(seen==n-1)
                if n==cap and client=="retail" and best==1 then print("Full field",cap,"played finals after a void",safe,"of",seen) end
                cases=cases+seen;boards=boards+1
            end end
        end
    end
    print("Boards",boards,"conflict positions",cases,"played final",other,"empty final side",walkover,"disputed final",final)
    assert(boards==336 and cases==3900 and other+walkover+final==cases)
end
Sweep()
