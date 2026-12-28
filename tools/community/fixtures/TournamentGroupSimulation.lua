-- Three isolated addon instances. Use the actual T2 session, bracket,
-- journal, gameplay and confirmation owners. Replace WoW, never touch disk saves.
local base,asLibrary=...
base=base or "addon/DuelsReimagined/"
local function Run(client,scenario,study,bestOf)
    local now,timers,players=1795622400,{},{}
    local members={}
    for i,name in ipairs({"Host","Alpha","Bravo"}) do
        members[i]={unit=name,guid="Player-1-0000000"..i,fullName=name.."-Realm",online=true,faction="Alliance"}
    end
    local function Schedule(delay,fn)
        local t={at=now+delay,fire=fn}
        function t:Cancel()self.cancelled=true end
        timers[#timers+1]=t
        return t
    end
    local function Wait(seconds)
        local untilTime=now+seconds
        for i=1,5000 do
            local best
            for j,t in ipairs(timers) do
                if t.at<=untilTime and (not best or t.at<timers[best].at) then best=j end
            end
            if not best then now=untilTime;return end
            local t=table.remove(timers,best)
            now=t.at
            if not t.cancelled then t.fire() end
        end
        error("timer storm")
    end
    local function Client(me)
        local x={complete=true}
        players[me.fullName]=x
        local function Identity(unit)
            if unit=="player" then return me elseif unit=="target" then return members[1] end
            for _,m in ipairs(members) do if m.unit==unit then return m end end
        end
        local env=setmetatable({
            GetServerTime=function()return math.floor(now) end,GetCurrentRegion=function()return 3 end,
            UnitLevel=function()return 30 end,UnitFactionGroup=function()return "Alliance" end,
            UnitGUID=function(u)return Identity(u).guid end,UnitIsConnected=function(u)return Identity(u).online end,
            InCombatLockdown=function()return x.combat==true end,C_Timer={NewTimer=Schedule},date=os.date,
            Enum={GameRule={PvPRuleset=1,RPRuleset=2,HardcoreRuleset=3}},
            C_GameRules={IsGameRuleActive=function(id)return id==1 end},
            CreateFrame=function()return {RegisterEvent=function()end,UnregisterAllEvents=function()end,
                SetScript=function(_,_,fn)x.event=fn end} end
        },{__index=_G})
        local ns={Client={Kind=function()return client end,IsSupported=function()return true end,
            IsRetail=function()return client=="retail" end},
            Group={GetSnapshot=function()return {mode="party",complete=x.complete,members=members} end,
                ReadPlayerIdentity=Identity,ReadCompetitiveIdentity=Identity,Refresh=function()end,
                Subscribe=function(fn)x.roster=fn;return function()x.roster=nil end end},
            OpponentDiscovery={NormalizeSender=string.lower},
            Communication={IsAvailable=function()return true end,
                Subscribe=function(tag,fn)assert(tag=="T2");x.receive=fn;return function()x.receive=nil end end,
                Send=function(tag,body,ch,target)
                    assert(tag=="T2" and ch=="WHISPER" and #body<=237)
                    local dest=assert(players[target])
                    if x.drop and x.drop(body,dest) then return true end
                    if scenario=="lost-reply" and body:sub(1,2)=="N|" and dest==players[members[2].fullName] then
                        dest.dropped=true;return true
                    end
                    Schedule(.02,function()
                        if dest.receive then dest.receive(body,ch,me.fullName) end
                    end)
                    return true
                end},
            DuelDetection={GetSnapshot=function()return {scope="LOCAL",state="idle",revision=0} end,
                ArmPrivateTournament=function(id,peer,session)
                    assert(x.session.CanArm(id,peer,session))
                    x.mark=session;x.peer=peer
                    return function()x.mark=nil end
                end,Subscribe=function(fn)x.duel=fn;return function()x.duel=nil end end}}
        for _,name in ipairs({"CompetitiveScope","TournamentState","TournamentRecovery","TournamentRegistration",
            "TournamentBracket","CompetitiveStorage","ResultConfirmation","TournamentGameplay","TournamentSession",
            "RuntimeSafety","TournamentLobby"}) do
            setfenv(assert(loadfile(base.."Core/"..name..".lua")),env)("DuelsReimagined",ns)
        end
        local store=ns.CompetitiveStorage
        local db=store.NewPrivateTournamentFixture(function()return x.account,x.character end,
            function(a,c)x.account=a;x.character=c end,function()return client end,function()return me.guid end)
        db.MarkLoaded()
        store.ReadTournamentLiveJournal=db.ReadTournamentLiveJournal
        store.CommitTournamentLiveJournal=db.CommitTournamentLiveJournal
        x.session=ns.TournamentSession
        x.bracket=ns.TournamentBracket
        x.recovery=ns.TournamentRecovery
        x.lobby=ns.TournamentLobby
        function x.cmd(command)
            local ok,msg=x.session.Command(command)
            assert(ok,me.unit.." "..command.." "..tostring(msg))
            return msg
        end
        function x.play(outcome)
            local function Emit(state,rev)
                local q={duelMode="tournament",tournamentSession=x.mark,kind="standard",opponent={guid=x.peer},
                    direction="incoming",time=now,id=1,player={guid=me.guid},acceptedAt=now,endedAt=now,
                    scope="LOCAL",client=client,rankEligible=false,reason="matching_result_and_finish",
                    outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,endType="knockout",outcome=outcome}
                local s={state=state,client=client,scope="LOCAL",revision=rev}
                s[state=="challenge" and "challenge" or state=="idle" and "last" or "active"]=q
                x.duel(s)
            end
            Emit("challenge",1);Emit("accepted",2);Emit("idle",3)
            assert(not x.duel and not x.mark)
        end
        local T=ns.TournamentState
        local d=T.DraftDefaults()
        d.name="Local Cup";d.location="Meeting place";d.startUTC="2026-11-25 18:00";d.capacity=4;d.bestOf=bestOf or 1
        local s=ns.CompetitiveScope.GetCurrent()
        x.draft=assert(T.ValidateDraft(client,d,now,s.region,s.ruleset,s.faction))
        T.GetDraft=function()return x.draft end
        x.read=db.ReadTournamentLiveJournal
        return x
    end
    local h,a,b=Client(members[1]),Client(members[2]),Client(members[3])
    h.cmd("host");h.cmd("publish")
    for _,x in ipairs({a,b}) do
        x.cmd("player")
        assert(x.cmd("status"):find("not registered",1,true))
        x.cmd("query");Wait(5);x.cmd("browse");x.cmd("join 1");Wait(5)
        assert(x.read().commitment.status=="registered")
    end
    a.lobby.Live().Draft("Good luck!")
    assert(a.lobby.Send("N"));Wait(4)
    assert(not a.lobby.Live().Snapshot().pending)
    assert(b.lobby.Live().Snapshot().messages[1].text=="Good luck!")
    if scenario=="chat" then
        local host,alpha,bravo=h.lobby.Live(),a.lobby.Live(),b.lobby.Live()
        local event=host.Snapshot().event
        local outsider="Y|"..event.."|S|1795622400-8|N|-|forged"
        h.receive(outsider,"PARTY",members[2].fullName)
        h.receive(outsider,"WHISPER","Stranger-Realm")
        assert(#host.Snapshot().messages==1)
        -- Lose only the author's receipt. Retrying must not repeat the room broadcast.
        local dropped
        h.drop=function(body,dest)
            if dest==a and body:find("|retry me",1,true) then dropped=true;return true end
        end
        alpha.Draft("retry me");assert(a.lobby.Send("N"));Wait(46)
        assert(dropped and alpha.Snapshot().pending.status=="failed")
        h.drop=nil;assert(a.lobby.Send(nil,true));Wait(4)
        assert(not alpha.Snapshot().pending and #host.Snapshot().messages==2 and #bravo.Snapshot().messages==2)
        -- Participant combat between clicking Send and the first transport slot.
        alpha.Draft("after combat");assert(a.lobby.Send("N"))
        a.combat=true;a.event(nil,"PLAYER_REGEN_DISABLED");Wait(3)
        assert(alpha.Snapshot().pending.status=="queued" and #host.Snapshot().messages==2)
        a.combat=false;a.event(nil,"PLAYER_REGEN_ENABLED");Wait(12)
        assert(not alpha.Snapshot().pending and bravo.Snapshot().messages[3].text=="after combat")
        -- Drop the organizer's unlock only for Bravo, then reopen the lobby.
        assert(h.lobby.Send("C"));Wait(4);assert(alpha.Snapshot().mode and bravo.Snapshot().mode)
        h.drop=function(body,dest)return dest==b and body:find("|C|-|0",1,true) end
        assert(h.lobby.Send("C"));Wait(4);assert(not alpha.Snapshot().mode and bravo.Snapshot().mode)
        h.drop=nil;b.lobby.CheckMode();Wait(4);assert(not bravo.Snapshot().mode)
        assert(#bravo.Snapshot().messages==3)
        -- Stop a room with both transport and a draft still present.
        host.Draft("must not leave the room");assert(h.lobby.Send("A"))
        alpha.Draft("private draft")
        assert(h.lobby.Resources()==1)
        for _,x in ipairs({h,a,b}) do
            x.cmd("stop")
            assert(not x.lobby.Live().Snapshot() and x.lobby.Resources()==0)
        end
        Wait(70)
        print("Three-client tournament chat: PASS",client)
        return
    end
    if scenario=="cancel" then
        b.cmd("stop")
        h.cmd("cancel");Wait(10);b.cmd("player");Wait(10)
        for _,x in ipairs({h,a,b}) do
            assert(not x.read().commitment and not next(x.read().participantCompleted or {}))
            x.cmd("stop")
        end
        print("Three-client tournament simulation: PASS",client,scenario)
        return
    end
    Wait(h.draft.startAt-1800-now)
    for _,x in ipairs({a,b}) do
        x.cmd("checkin");Wait(5);assert(x.read().commitment.status=="checked")
    end
    Wait(h.draft.startAt-now)
    h.cmd("start");Wait(15);h.cmd("assign");Wait(15)
    local function View()return assert(h.session.GetProjection()) end
    if study then
        study(h,a,b,Wait,View,members)
    elseif scenario=="simultaneous" then
        a.cmd("sync");b.cmd("sync");Wait(.1)
        members[2].online=false;h.roster();Wait(10)
        assert(not b.session.GetProjection().syncing,"one disconnect discarded another player's refresh")
    elseif scenario=="disconnect" then
        members[3].online=false;h.roster();Wait(25)
        assert(View().offline and View().offline.remaining<300)
        h.complete=false;h.roster();Wait(5);assert(not View().offline)
        h.complete=true;h.roster();Wait(5)
        assert(View().offline and View().offline.remaining==300,"restart after roster recovery")
        Wait(295);assert(not View().bracket.champion)
        -- Group events can reveal a reconnect between two five-second samples.
        Wait(1);members[3].online=true;h.roster()
        Wait(1);members[3].online=false;h.roster()
        Wait(4);assert(not View().bracket.champion and View().offline.remaining==300,"brief reconnect missed")
        members[3].online=true;h.roster();Wait(5);assert(not View().offline)
        members[3].online=false;h.roster();Wait(300);assert(not View().bracket.champion)
        Wait(5);assert(View().bracket.champion==members[2].guid)
    else
        for _,x in ipairs({a,b}) do
            x.cmd("offer");Wait(2);x.cmd("ready");Wait(10)
        end
        a.cmd("offer");Wait(3)
        a.play("won");Wait(scenario=="finish" and 8 or 1);assert(not View().bracket.champion)
        if scenario=="finish" then assert(b.session.GetProjection().syncing,"expected an in-flight refresh") end
        b.play(scenario=="dispute" and "won" or "lost");Wait(20)
        if scenario=="lost-reply" then
            assert(a.dropped and a.read().privateSeat.phase=="reported")
            a.cmd("stop");a.cmd("player");Wait(20)
            assert(not a.read().privateSeat and a.session.GetProjection().bracket.state=="completed")
        end
        if scenario=="dispute" then
            assert(View().bracket.state=="disputed" and not View().bracket.champion)
            assert(a.session.GetProjection().canConsentReplay and b.session.GetProjection().canConsentReplay)
            for _,action in ipairs(h.session.GetControlModel().actions) do assert(action.command~="assign") end
            a.cmd("consent-replay");Wait(12);assert(View().bracket.state=="disputed")
            assert(not a.session.GetProjection().canConsentReplay and not a.session.Command("consent-replay"))
            assert(b.session.GetProjection().canConsentReplay)
            b.cmd("consent-replay");Wait(12);assert(View().bracket.state=="running")
            h.cmd("assign")
        else
            assert(View().bracket.champion==members[2].guid)
            assert(not h.session.Command("finalize"))
            a.cmd("ack");Wait(12);assert(not h.session.Command("finalize"))
            b.cmd("ack");Wait(12);h.cmd("finalize");Wait(45)
            for _,x in ipairs({h,a,b}) do assert(not x.read().commitment,"stuck after finalization") end
            if scenario=="finish" then
                local room=h.lobby.Live().Snapshot()
                assert(room and room.finalized and not room.online and h.session.PageFlags().lobby)
                assert(not h.lobby.Send("N") and h.lobby.Resources()==1)
                Wait(room.expiresAt-now-1)
                assert(h.lobby.Live().Snapshot())
                Wait(1)
                assert(h.lobby.Resources()==0 and not h.session.PageFlags().lobby and not h.lobby.Live().Snapshot())
            end
            for _,x in ipairs({a,b}) do
                local journal=x.read()
                assert(not next(journal.archiveReceipts or {}))
                local _,record=next(journal.participantCompleted)
                assert(record.champion==members[2].guid)
            end
        end
    end
    for _,x in ipairs({h,a,b}) do
        x.cmd("stop")
        local r=x.session.GetDiagnosticResources()
        assert(r.timers==0 and r.subscriptions==0 and not x.duel and not x.mark)
    end
    Wait(180)
    print("Three-client tournament simulation: PASS",client,scenario)
end
if asLibrary=="library" then return Run end
for _,client in ipairs({"retail","forever"}) do
    for _,scenario in ipairs({"finish","disconnect","dispute","lost-reply","cancel","simultaneous","chat"}) do Run(client,scenario) end
end
