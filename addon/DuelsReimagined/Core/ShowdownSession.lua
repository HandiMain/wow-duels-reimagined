local _,ns=...
-- Live session-only transport adapter. Communication owns CHAT_MSG_ADDON,
-- DuelDetection owns native evidence, Showdown owns the series rules.
local L={};ns.ShowdownSession=L
local LIVE_ENABLED=true
local live,subscriptions,timer,refreshTimer,events=nil,0,nil,nil,nil
local CAP_TTL,PROBE_WAIT,HEARTBEAT,PEER_TIMEOUT=90,8,4,16
local function Guid(v)return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil end
local function Token(v)return type(v)=="string" and #v<=32 and v:match("^%d+%-%d+$")~=nil end
local function Engaged(s)
    return s and s.id and s.state~="complete" and s.state~="ended" and s.state~="disputed"
end
local function Active(s)return Engaged(s) and s.state~="paused" end
local function Previous(s,series)
    if type(s)~="table" or s.state~="idle" or s.active or s.challenge then return nil end
    local r=s.last
    if not r or r.scope~=s.scope or not r.opponent or not Guid(r.opponent.guid)
        or (r.kind~="standard" and r.kind~="unclassified")
        or r.reason~="matching_result_and_finish" or r.outcomeObserved~=true or r.resultObserved~=true
        or r.finishObserved~=true or r.conflict~=false then return nil end
    if r.duelMode and r.duelMode~="practice" and not (r.duelMode=="showdown" and series
        and series.state=="complete" and series.id==r.showdownSession and series.peer.guid==r.opponent.guid) then return nil end
    return r.opponent
end
local function Build(api,factory)
    local A,engine={},nil
    local cap,pending,recovery,resumed,recheck
    local seq=api.seed or 0
    local lastProbe,lastReply,lastHeard,nextHeartbeat=-math.huge,-math.huge,0,0
    local activeId,lastSeen,assignedAttempt
    local lastClock=0
    local function Now()
        local n=api.now();if type(n)=="number" and n>=lastClock and n<math.huge then lastClock=n end
        return lastClock
    end
    local function State()return engine and engine.Snapshot() or {scope=api.scope,state="idle",rankEligible=false}end
    local function Changed()
        local s=State()
        if activeId~=s.id then
            activeId=s.id;lastHeard=Now();nextHeartbeat=Now()+HEARTBEAT
            recovery,resumed,assignedAttempt=nil,nil,nil
        end
        if api.changed then api.changed(s,api.me.guid)end
    end
    local function NextToken()
        seq=seq+1
        return tostring(api.epoch()).."-"..tostring(seq)
    end
    local function Resolve(guid,key,route)
        local o=Previous(api.duel(),State())
        if not o or o.guid~=guid or type(o.display)~="string" or api.normalize(o.display)~=key then return nil end
        if type(route)~="string" or #route==0 or #route>160 or route:find("[%c|]") or api.normalize(route)~=key then return nil end
        local m=o.metadata or {}
        return {guid=guid,key=key,route=route,name=m.fullName or m.name or o.display,class=m.class}
    end
    local function Compatible(guid)
        return api.available() and cap and cap.peer.guid==guid and cap.untilTime>Now() or false
    end
    local function Control(op,peer,id,round,arg)
        if not api.available() or not peer or not Token(id) then return false end
        local body=table.concat({op,"1",api.client,api.me.guid,peer.guid,id,tostring(round),arg},"|")
        return #body<=237 and api.send(body,peer.route)==true
    end
    local function Authorize(peer)
        local s=State()
        if not api.safe() or not api.available() then return false end
        if Engaged(s) and s.peer.guid==peer.guid and s.peer.key==peer.key then return true end
        return Compatible(peer.guid) and cap.peer.key==peer.key and Resolve(peer.guid,peer.key,peer.route)~=nil
    end
    engine=factory({
        scope=api.scope,observationScope=api.observationScope,client=api.client,me=api.me.guid,seed=api.seed,
        now=api.now,epoch=api.epoch,available=api.available,normalize=api.normalize,send=api.send,
        resolve=Resolve,authorize=Authorize,changed=Changed
    })
    if not engine then return nil end
    local initial=api.duel()
    lastSeen=initial.last and initial.last.id or 0
    function A.Snapshot()
        local s=State();s.me={guid=api.me.guid,name=api.me.name or api.me.fullName,class=api.me.class}
        s.compatible=cap and Compatible(cap.peer.guid) and cap.peer.guid or nil
        s.recoverable=s.state=="paused" and engine.CanRecover(engine.RoundProof())==true
        s.recovering=recovery~=nil
        return s
    end
    function A.IsPeerCompatible(guid)return Compatible(guid)==true end
    function A.Probe()
        local s=State()
        if not api.safe() or not api.available() or Engaged(s) then return false,"unavailable" end
        local target=api.target()
        if not target or not Guid(target.guid) or type(target.fullName)~="string" then return false,"select_previous_opponent" end
        local key=api.normalize(target.fullName)
        local peer=key and Resolve(target.guid,key,target.fullName)
        if not peer then return false,"select_previous_opponent" end
        if Compatible(peer.guid) then return true end
        if pending or Now()-lastProbe<3 then return false,"checking" end
        local token=NextToken();if not Token(token) then return false,"clock_unavailable" end
        lastProbe=Now()
        pending={peer=peer,token=token,untilTime=Now()+PROBE_WAIT}
        if not Control("H",peer,token,0,"0") then pending=nil;return false,"message_unavailable" end
        Changed();return true
    end
    function A.Invite(guid,best)
        local target=api.target()
        if not target or target.guid~=guid or not api.safe() or not api.available() or not api.range(guid) then
            return false,"select_previous_opponent_in_range"
        end
        if not Compatible(guid) then A.Probe();return false,"checking_compatibility" end
        local peer=Resolve(guid,cap.peer.key,cap.peer.route)
        if not peer then return false,"select_previous_opponent" end
        return engine.Invite(peer,best)
    end
    function A.Accept()if api.safe() then return engine.Accept()end;return false,"finish_duel_first"end
    function A.Decline()return engine.Decline()end
    function A.Ready()if api.safe() then return engine.Ready()end;return false,"finish_duel_first"end
    function A.ArmRound()if api.safe() then return engine.ArmRound()end;return false,"finish_duel_first"end
    function A.StartRound()
        local s=State()
        if not api.safe() or not s.initiator or not s.peer then return false,"not_ready" end
        local target=api.target()
        if not target or target.guid~=s.peer.guid or not api.range(s.peer.guid) then return false,"select_previous_opponent_in_range" end
        local id,round=engine.CanAssign(s.peer.guid,"outgoing",true)
        if not id then return false,"not_ready" end
        return api.launch(s.peer.guid,id,round)
    end
    function A.CanAssign(peer,direction,widget)return engine.CanAssign(peer,direction,widget)end
    function A.Leave()
        recovery=nil
        return engine.Cancel()
    end
    function A.Interrupt(why)
        recovery=nil;pending=nil;cap=nil;recheck=nil
        engine.Interrupt(why);Changed()
    end
    -- Recovery only between rounds, with equal committed round evidence.
    -- Both sides return to NOT READY. Fighting, armed or uncertain result
    -- states are deliberately not recoverable, and reload loses the session.
    function A.Resume()
        local s=State()
        local proof=engine.RoundProof()
        if not api.safe() or s.state~="paused" or not engine.CanRecover(proof) then return false,"unsafe_recovery" end
        if recovery then return false,"waiting_for_opponent"end
        local token=NextToken();if not Token(token) then return false,"clock_unavailable"end
        recovery={token=token,proof=proof,round=s.round,expires=Now()+PROBE_WAIT,next=Now()+2}
        if not Control("U",s.peer,s.id,s.round,proof..":"..token) then recovery=nil;return false,"message_unavailable"end
        Changed();return true
    end
    function A.Receive(body,sender)
        if not api.available() or type(body)~="string" or #body>237 or body:find("%c")
            or type(sender)~="string" then return false end
        local op,rev,client,from,to,id,r,arg=body:match("^([A-Z])|(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|(%d+)|([^|]+)$")
        local round=tonumber(r)
        if rev~="1" or client~=api.client or not Guid(from) or from==api.me.guid or to~=api.me.guid
            or not Token(id) or not round or round>5 or tostring(round)~=r then return false end
        local key=api.normalize(sender);if not key then return false end
        if op=="H" or op=="J" then
            if round~=0 or arg~="0" or not api.safe() or Engaged(State()) then return false end
            local stamp=tonumber(id:match("^(%d+)%-"))
            if not stamp or math.abs(api.epoch()-stamp)>PROBE_WAIT then return false end
            local peer=Resolve(from,key,sender);if not peer then return false end
            if op=="H" then
                if Now()-lastReply<2 then return false end
                lastReply=Now()
                if not Control("J",peer,id,0,"0") then return false end
            else
                if not pending or pending.token~=id or pending.untilTime<=Now()
                    or pending.peer.guid~=from or pending.peer.key~=key then return false end
                pending=nil
            end
            cap={peer=peer,untilTime=Now()+CAP_TTL};Changed();return true
        end
        local s=State()
        local matched=s.id==id and s.peer and s.peer.guid==from and s.peer.key==key
        if op=="B" then
            if not matched or round<1 or not (arg=="-" or arg:match("^[ir]+$")) or #arg>5 then return false end
            lastHeard=Now()
            return true
        elseif op=="U" or op=="Z" then
            if not matched or round~=s.round or not api.safe() then return false end
            local proof,token=arg:match("^([ir%-]+):([%d%-]+)$")
            if not proof or proof~=engine.RoundProof() or not Token(token) or
                not engine.CanRecover(proof) then return false end
            local stamp=tonumber(token:match("^(%d+)%-"))
            if not stamp or math.abs(api.epoch()-stamp)>PROBE_WAIT*2 then return false end
            lastHeard=Now()
            if op=="U" then
                if resumed and resumed.round==round and resumed.token==token then
                    if Now()-resumed.reply>=2 then
                        resumed.reply=Now()
                        local sent=Control("Z",s.peer,id,round,arg)
                        if sent then engine.ReannounceReady()end
                        return sent
                    end
                    return false
                end
                -- A stale distinct token must not erase a newly readied round.
                if resumed and resumed.round==round and resumed.stamp>=stamp then return false end
                -- Simultaneous recovery offers choose the lower sender GUID.
                if recovery then
                    if api.me.guid<from then return false end
                    recovery=nil
                end
                if not engine.Recover(proof,token) then return false end
                resumed={round=round,token=token,stamp=stamp,reply=Now()}
                Control("Z",s.peer,id,round,arg);Changed();return true
            end
            if not recovery or recovery.token~=token or recovery.round~=round or recovery.proof~=proof
                or recovery.expires<=Now() then return false end
            recovery=nil
            local ok=engine.Recover(proof,token);Changed();return ok==true
        end
        local accepted=engine.Receive(body,sender)
        if accepted then
            local current=State()
            if current.id==id and current.peer and current.peer.guid==from and current.peer.key==key then lastHeard=Now()end
        end
        return accepted==true
    end
    function A.OnDuel(d)
        if not d or d.scope~=api.observationScope then return end
        local s=State()
        local item=d.active or d.challenge
        do
            local prior=not item and Previous(d,s)
            recheck=prior and not Engaged(s) and not Compatible(prior.guid)
                and {guid=prior.guid,cycle=d.last.id,started=Now(),step=1} or nil
        end
        if item and Engaged(s) then
            local exact=item.duelMode=="showdown" and item.showdownSession==s.id
                and item.showdownRound==s.round and item.opponent and item.opponent.guid==s.peer.guid
            if not exact then engine.Interrupt("different_duel")
            elseif d.challenge then
                assignedAttempt=true
                if d.challenge.direction=="outgoing" and not d.challenge.widgetChallenge then engine.Interrupt("different_duel")end
            elseif d.active and s.state=="armed" then
                if not engine.ObserveAccepted(item.id,item.opponent.guid,item.showdownSession,item.showdownRound) then
                    engine.Interrupt("round_not_confirmed")
                end
            elseif d.active and s.state~="fighting" and s.state~="confirming" and s.state~="paused" then
                engine.Interrupt("round_not_confirmed")
            end
        elseif d.state=="idle" then
            local r=d.last
            if r and type(r.id)=="number" and r.id>lastSeen then
                lastSeen=r.id
                if r.duelMode=="showdown" and Engaged(s) then
                    local historyID=api.historyIdentity and api.historyIdentity(r)
                    local ok,why=engine.ObserveResult(r,historyID)
                    if not ok and why=="unrelated" then engine.Interrupt("round_not_confirmed")end
                elseif Engaged(s) then engine.Interrupt("different_duel")end
                assignedAttempt=nil
            elseif assignedAttempt and s.state=="armed" then
                assignedAttempt=nil;engine.Interrupt("challenge_not_accepted")
            end
        end
    end
    function A.Tick()
        local now=Now()
        if pending and now>=pending.untilTime then pending=nil;Changed()end
        if cap and now>=cap.untilTime then cap=nil;Changed()end
        engine.Tick()
        local s=State()
        -- Retry only the previous opponent while still selected. Regeneration
        -- and the peer's result can arrive after the original capability probe.
        if recheck then
            local d,target=api.duel(),api.target()
            if Engaged(s) or Compatible(recheck.guid) or not target or target.guid~=recheck.guid
                or not d.last or d.last.id~=recheck.cycle or d.state~="idle" then recheck=nil
            elseif now-recheck.started>=({1,4,10})[recheck.step] then
                recheck.step=recheck.step+1
                if recheck.step>3 then recheck=nil end
                A.Probe()
            end
        end
        -- Both Ready clicks are still required. Only exchange confirmation
        -- here. StartRound remains an explicit player action.
        if s.state=="preparing" and s.initiator
            and s.ready and s.peerReady and api.safe() then engine.ArmRound();s=State() end
        if Active(s) and now-lastHeard>=PEER_TIMEOUT then engine.Interrupt("peer_not_reachable");s=State()end
        if Active(s) and now>=nextHeartbeat then
            nextHeartbeat=now+HEARTBEAT
            if not Control("B",s.peer,s.id,s.round,engine.RoundProof()) then engine.Interrupt("message_unavailable")end
        end
        if recovery then
            if now>=recovery.expires or not api.available() then recovery=nil;Changed()
            elseif now>=recovery.next then
                recovery.next=now+2
                Control("U",s.peer,s.id,recovery.round,recovery.proof..":"..recovery.token)
            end
        end
    end
    function A.NeedsTick()
        return recheck~=nil or pending~=nil or cap~=nil or recovery~=nil or Active(State())==true
    end
    return A
end
function L.NewSimulated(api)
    if type(api)~="table" or api.scope~="SIMULATED" or api.observationScope~="SIMULATED" then return nil end
    return Build(api,ns.Showdown.NewSimulated)
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v);if not good or secret then return nil end
    end
    if type(canaccessvalue)=="function" then
        local good,allowed=pcall(canaccessvalue,v);if not good or allowed~=true then return nil end
    end
    return v
end
local function Clock()local n=Read(GetTime);return type(n)=="number" and n>=0 and n<math.huge and n or nil end
local function Epoch()local n=Read(GetServerTime);return type(n)=="number" and n>=1 and n<=4102444800 and n==math.floor(n) and n or nil end
function L.IsEnabled()return LIVE_ENABLED end
function L.CanCommunicate()
    return LIVE_ENABLED and ns.Client.IsSupported() and ns.Settings.Get("showdownConsent")==true
        and Read(IsInInstance)==false and Clock()~=nil and Epoch()~=nil
        and not (ns.TournamentSession and ns.TournamentSession.IsActive and ns.TournamentSession.IsActive())
        and not (ns.TournamentRegistration and ns.TournamentRegistration.PreviewHasBracket and ns.TournamentRegistration.PreviewHasBracket())
end
local function Available()return L.CanCommunicate() and ns.Communication.IsAvailable()==true end
local function Safe()
    local d=ns.DuelDetection.GetSnapshot()
    return Available() and Read(InCombatLockdown)==false and d.state=="idle" and not d.active and not d.challenge
        and ns.Settings.Get("duelHUDEnabled")==true
        and not (ns.CompetitivePreview and ns.CompetitivePreview.IsActive())
        and not (ns.ShowdownUI and ns.ShowdownUI.IsActive())
        and not (ns.EditMode and ns.EditMode.IsActive())
end
local function Identity(unit)
    return ns.Group.ReadCompetitiveIdentity(unit)
end
local function Disabled()
    return {scope="SHOWDOWN",state=LIVE_ENABLED and "idle" or "disabled",rankEligible=false}
end
function L.GetSnapshot()return live and live.Snapshot() or Disabled()end
function L.IsEngaged()return live and not not Engaged(live.Snapshot()) or false end
function L.IsPeerCompatible(guid)return live and live.IsPeerCompatible(guid) or false end
function L.CanAssign(peer,direction,widget)
    if not live or not Available() then return end
    return live.CanAssign(peer,direction,widget)
end
local function Paint()
    if ns.DuelHUD and ns.DuelHUD.Refresh then ns.DuelHUD.Refresh()
    elseif ns.ShowdownUI and ns.ShowdownUI.RefreshLive then ns.ShowdownUI.RefreshLive(L.GetSnapshot())end
end
local Arm
-- Completion may arrive before the history observer in the same event.
-- Flush through the existing deferred repaint, not a second polling loop.
local journalPending,journalLast
local function Changed(snapshot,owner)
    if snapshot and (snapshot.state=="complete" or snapshot.state=="disputed") then
        local first=snapshot.rounds and snapshot.rounds[1]
        local key=first and first.historyID and (first.historyID..":"..snapshot.state)
        if key and key~=journalLast then
            journalPending={snapshot=snapshot,owner=owner,key=key,stamp=Epoch()}
        end
    end
    if not live and not L.CanCommunicate() then return end
    if not refreshTimer and C_Timer and C_Timer.NewTimer then
        refreshTimer=C_Timer.NewTimer(0,function()
            refreshTimer=nil
            local job=journalPending;journalPending=nil
            if job and ns.CompetitiveStorage and ns.CompetitiveStorage.CommitShowdownHistory then
                local ok,saved,why=pcall(ns.CompetitiveStorage.CommitShowdownHistory,job.snapshot,job.owner,job.stamp)
                journalLast=job.key
                if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer",ok and saved and "showdown_archive_saved" or "showdown_archive_failed") end
                if ok and saved then
                    if ns.CompetitiveUI and ns.CompetitiveUI.Refresh then pcall(ns.CompetitiveUI.Refresh) end
                elseif ns.Diagnostics and ns.Diagnostics.Record then
                    ns.Diagnostics.Record("Showdown history",ok and tostring(why or "unavailable") or "archive_error")
                end
            end
            Paint();Arm()
        end)
    end
end
Arm=function()
    if timer or not live or not live.NeedsTick() or not C_Timer or not C_Timer.NewTimer then return end
    timer=C_Timer.NewTimer(1,function()
        timer=nil
        if live then live.Tick();if ns.ShowdownUI and ns.ShowdownUI.TickLive then ns.ShowdownUI.TickLive(L.GetSnapshot())end end
        Arm()
    end)
end
local function Ensure()
    if live then return live end
    if not Available() or not C_Timer or not C_Timer.NewTimer then return nil end
    local me=Identity("player")
    if not me or not Guid(me.guid) then return nil end
    local seed=math.floor(Clock()*1000)%100000000
    live=Build({scope="SHOWDOWN",observationScope="LOCAL",client=ns.Client.Kind(),me=me,seed=seed,
        now=Clock,epoch=Epoch,available=function()
            local current=Identity("player");return Available() and current and current.guid==me.guid or false
        end,safe=Safe,duel=ns.DuelDetection.GetSnapshot,target=function()return Identity("target")end,
        normalize=ns.OpponentDiscovery.NormalizeSender,
        send=function(body,route)return ns.Communication.Send("X2",body,"WHISPER",route)end,
        range=function(guid)return ns.DuelDetection.GetChallengeAvailability(guid)==true end,
        launch=function(guid,id,round)return ns.DuelDetection.LaunchShowdownChallenge(guid,id,round)end,
        historyIdentity=function(result)
            if ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.ReviewHistoryIdentity then
                return ns.CompetitiveLifecycle.ReviewHistoryIdentity(result)
            end
        end,changed=Changed},ns.Showdown.NewLiveEngine)
    return live
end
function L.ProbePrevious()
    local d=Ensure();if d then local ok,why=d.Probe();Arm();return ok,why end
    return false,"unavailable"
end
for _,name in ipairs({"Invite","Accept","Decline","Ready","ArmRound","StartRound","Leave","Resume"})do
    local action=name
    L[action]=function(...)
        local d=Ensure();if not d then return false,"unavailable" end
        local ok,why=d[action](...);Arm();return ok,why
    end
end
function L.PreferenceChanged()
    if not LIVE_ENABLED then return end
    if live and not L.CanCommunicate() then
        live.Interrupt("communication_disabled")
    elseif L.CanCommunicate() then L.ProbePrevious()end
    Changed()
end
-- The live gate is build-time, not a command, preference or simulation flag.
-- Disabled builds install no Showdown message receiver or detector listener.
if LIVE_ENABLED then
    ns.Communication.Subscribe("X2",function(body,_,sender)
        local d=Ensure();if d then d.Receive(body,sender);Arm()end
    end)
    subscriptions=subscriptions+1
    ns.DuelDetection.Subscribe(function(d)
        if live then live.OnDuel(d)end
        if d.state=="idle" then L.ProbePrevious()end
        Changed()
    end)
    subscriptions=subscriptions+1
    events=CreateFrame("Frame")
    for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_TARGET_CHANGED","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","ZONE_CHANGED_NEW_AREA"})do
        pcall(events.RegisterEvent,events,event)
    end
    events:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_ENTERING_WORLD" or event=="ZONE_CHANGED_NEW_AREA" and Read(IsInInstance)~=false then
            if live then live.Interrupt("world_transition")end
        end
        if event~="PLAYER_ENTERING_WORLD" or L.CanCommunicate() then L.ProbePrevious()end
        Changed()
    end)
end
function L.GetDiagnosticResources()
    return {subscriptions=subscriptions,timers=(timer and 1 or 0)+(refreshTimer and 1 or 0),pending=L.IsEngaged() and 1 or 0}
end
-- The player health scanner reads resources without running a series.

-- The same adapter used by the live bridge, with a detached clock,
-- two independent native-evidence snapshots and a queued test transport.
function L.RunSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local function Fixture(kind)
        local suffix=kind=="forever" and " " or "-"
        local me={{guid="Player-1-AAA",name="Alpha",fullName="Alpha"..suffix.."Home",class="PRIEST"},
            {guid="Player-2-BBB",name="Beta",fullName="Beta"..suffix.."Other",class="WARRIOR"}}
        local now,links,range,queue=100,{true,true},{true,true},{}
        local launchCount,roundNumber={0,0},1
        local d={}
        local f={queue=queue,me=me}
        local function Evidence(i,id,mode,session,round,won)
            local p=me[3-i]
            return {scope="SIMULATED",id=id,kind="standard",duelMode=mode,showdownSession=session,showdownRound=round,
                opponent={guid=p.guid,display=p.fullName,metadata=p},outcome=won and "won" or "lost",
                endType="knockout",reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,
                conflict=false,rankEligible=false}
        end
        for i=1,2 do d[i]={scope="SIMULATED",state="idle",last=Evidence(i,1,nil,nil,nil,i==1)}end
        local a={}
        local function Make(i)
            return assert(L.NewSimulated({scope="SIMULATED",observationScope="SIMULATED",client=kind,me=me[i],seed=i*100,
                now=function()return now end,epoch=function()return 100000+math.floor(now)end,
                available=function()return links[i]end,
                safe=function()return links[i] and d[i].state=="idle"end,
                duel=function()return d[i]end,target=function()return me[3-i]end,
                normalize=function(x)return type(x)=="string" and x:lower() or nil end,
                send=function(body,route)
                    assert(route==me[3-i].fullName)
                    if not links[i] then return false end
                    queue[#queue+1]={from=i,to=3-i,body=body,sender=me[i].fullName};return true
                end,
                range=function(guid)return range[i] and guid==me[3-i].guid end,
                launch=function(guid,id,round)
                    local s=a[i].Snapshot()
                    assert(guid==me[3-i].guid and s.id==id and s.round==round and s.state=="armed")
                    launchCount[i]=launchCount[i]+1
                    return true
                end}))
        end
        a[1]=Make(1);a[2]=Make(2);f.a=a[1];f.b=a[2]
        function f.deliver()
            local p=table.remove(queue,1)
            if p and links[p.to] then return a[p.to].Receive(p.body,p.sender)end
        end
        function f.flush()local n=0;while #queue>0 do n=n+1;assert(n<100);f.deliver()end end
        function f.advance(n)
            for _=1,n do now=now+1;a[1].Tick();a[2].Tick();f.flush()end
        end
        function f.rematch()
            for i=1,2 do
                d[i]={scope="SIMULATED",state="idle",last=Evidence(i,2,nil,nil,nil,i==1)}
                a[i].OnDuel(d[i])
            end
        end
        function f.link(i,value)links[i]=value end
        function f.range(i,value)range[i]=value end
        function f.launches(i)return launchCount[i]end
        function f.probe()
            assert(f.a.Probe());assert(not f.a.IsPeerCompatible(me[2].guid));f.flush()
            assert(f.a.IsPeerCompatible(me[2].guid) and f.b.IsPeerCompatible(me[1].guid))
        end
        function f.start(best)
            f.probe();assert(f.a.Invite(me[2].guid,best));f.flush()
            assert(f.b.Snapshot().state=="incoming");assert(f.b.Accept());f.flush()
            assert(f.a.Snapshot().state=="preparing" and f.b.Snapshot().state=="preparing")
        end
        function f.arm()
            local before=launchCount[1]
            assert(not f.a.StartRound());assert(not f.a.ArmRound())
            assert(f.a.Ready());assert(f.b.Ready());f.flush()
            f.advance(1) -- automatic acknowledgement after both Ready clicks
            assert(not f.a.ArmRound())
            assert(f.a.Snapshot().state=="armed" and f.b.Snapshot().state=="armed")
            assert(launchCount[1]==before and launchCount[2]==0 and not f.b.StartRound())
            assert(not f.a.CanAssign(me[2].guid,"outgoing",false))
            assert(not f.a.CanAssign("Player-3-CCC","outgoing",true))
            f.range(1,false);assert(not f.a.StartRound());f.range(1,true)
            assert(f.a.StartRound() and launchCount[1]==before+1)
        end
        function f.begin()
            for i=1,2 do
                local x=a[i].Snapshot()
                local cycle=roundNumber*10+i
                local item={id=cycle,kind="standard",direction=i==1 and "outgoing" or "incoming",widgetChallenge=i==1,
                    duelMode="showdown",showdownSession=x.id,showdownRound=x.round,opponent={guid=me[3-i].guid}}
                d[i]={scope="SIMULATED",state="accepted",active=item,last=d[i].last}
                a[i].OnDuel(d[i]);assert(a[i].Snapshot().state=="fighting")
            end
        end
        function f.finish(win)
            for i=1,2 do
                local x=a[i].Snapshot()
                local won=i==1 and win or i==2 and not win
                d[i]={scope="SIMULATED",state="idle",last=Evidence(i,d[i].active.id,"showdown",x.id,x.round,won)}
                a[i].OnDuel(d[i]);a[i].OnDuel(d[i])
            end
            roundNumber=roundNumber+1;f.flush()
        end
        function f.play(win)f.arm();f.begin();f.finish(win)end
        function f.wrongDuel()
            d[1]={scope="SIMULATED",state="accepted",active={id=90,opponent={guid="Player-3-CCC"}}}
            f.a.OnDuel(d[1])
        end
        return f
    end
    for _,kind in ipairs({"forever","retail"})do
        Case(kind.." feature handshake, identity, version and no legacy capability",function()
            local f=Fixture(kind)
            assert(not f.a.Invite(f.me[2].guid,3))
            local hello=f.queue[1];assert(hello)
            assert(not f.b.Receive(hello.body,"Stranger"))
            assert(not f.b.Receive(hello.body:gsub("|1|","|2|",1),hello.sender))
            assert(not f.b.IsPeerCompatible(f.me[1].guid))
            assert(f.deliver())
            local reply=f.queue[1];assert(reply)
            assert(not f.a.Receive(reply.body,"Stranger"))
            assert(f.deliver() and f.a.IsPeerCompatible(f.me[2].guid))
            assert(not f.a.Receive(reply.body,reply.sender))
            f.advance(91);assert(not f.a.IsPeerCompatible(f.me[2].guid))
            -- The accepting client is briefly unavailable on the rematch.
            -- It should recover without requiring a target change.
            f.link(2,false);f.rematch();assert(f.a.Probe());f.flush();f.advance(5)
            assert(not f.a.IsPeerCompatible(f.me[2].guid))
            f.link(2,true);f.advance(6)
            assert(f.a.IsPeerCompatible(f.me[2].guid) and f.b.IsPeerCompatible(f.me[1].guid))
        end)
        Case(kind.." actual adapter round bridge and full series rematch",function()
            local f=Fixture(kind);f.start(3);f.play(true);f.play(false);f.play(true)
            local x,y=f.a.Snapshot(),f.b.Snapshot()
            assert(x.state=="complete" and y.state=="complete" and x.score==2 and y.opponentScore==2)
            assert(f.launches(1)==3 and f.launches(2)==0 and not x.rankEligible)
            assert(f.a.Invite(f.me[2].guid,5));f.flush()
            assert(f.b.Snapshot().state=="incoming" and f.b.Snapshot().score==0)
            assert(f.b.Decline());f.flush();assert(f.a.Snapshot().state=="ended")
        end)
        Case(kind.." safe between-round reconnect clears readiness",function()
            local f=Fixture(kind);f.start(5);f.play(true)
            assert(f.a.Ready());local stale=f.queue[1];f.flush()
            f.link(2,false);f.advance(18)
            assert(f.a.Snapshot().state=="paused" and f.b.Snapshot().state=="paused")
            assert(f.a.Snapshot().score==1 and f.b.Snapshot().opponentScore==1)
            f.link(2,true);assert(f.a.Resume());f.flush()
            assert(f.a.Snapshot().state=="preparing" and f.b.Snapshot().state=="preparing")
            assert(not f.a.Snapshot().ready and not f.b.Snapshot().peerReady)
            assert(not f.b.Receive(stale.body,stale.sender) and not f.b.Snapshot().peerReady)
            assert(f.a.Snapshot().generation==f.b.Snapshot().generation)
            assert(f.a.Snapshot().score==1 and f.b.Snapshot().opponentScore==1)
            f.play(true);f.play(true);assert(f.a.Snapshot().state=="complete")
        end)
        Case(kind.." crossed reconnect requests use one readiness generation",function()
            local f=Fixture(kind);f.start(3)
            f.link(2,false);f.advance(18);f.link(2,true)
            assert(f.a.Resume() and f.b.Resume());f.flush()
            assert(f.a.Snapshot().state=="preparing" and f.b.Snapshot().state=="preparing")
            assert(f.a.Snapshot().generation==f.b.Snapshot().generation)
            assert(not f.a.Snapshot().ready and not f.b.Snapshot().ready)
            f.play(true);f.play(true);assert(f.a.Snapshot().state=="complete")
        end)
        Case(kind.." interrupted fight cannot resume or award",function()
            local f=Fixture(kind);f.start(3);f.arm();f.begin()
            f.link(2,false);f.advance(18);f.link(2,true)
            assert(f.a.Snapshot().state=="paused" and f.b.Snapshot().state=="paused")
            assert(not f.a.Resume() and not f.b.Resume())
            assert(f.a.Snapshot().score==0 and f.b.Snapshot().opponentScore==0)
        end)
        Case(kind.." unrelated duel fails closed",function()
            local f=Fixture(kind);f.start(3);f.wrongDuel()
            assert(f.a.Snapshot().state=="paused" and f.a.Snapshot().score==0 and not f.a.StartRound())
        end)
    end
    return passed,failed
end
if ns.Diagnostics then
    ns.Diagnostics.Register("Showdowns / isolated adapter QA","deep",function()
        local log={};local p,f=L.RunSelfTest(function(line)log[#log+1]=line end)
        return p==12 and f==0 and "PASS" or "FAIL",table.concat(log,"\n")
    end)
end
