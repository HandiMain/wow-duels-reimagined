local _,ns=...
-- Showdown series state is session-only. This engine does not own transport,
-- native duel actions, rankings, saved variables or achievements.
local P={};ns.Showdown=P
local INVITE_WAIT,PREP_WAIT,ARM_WAIT,RESULT_WAIT=30,120,20,20
local function Guid(v)return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil end
local function Token(v)return type(v)=="string" and #v<=32 and v:match("^%d+%-%d+$")~=nil end
local function Copy(t)
    if type(t)~="table" then return t end
    local out={};for k,v in pairs(t)do out[k]=Copy(v)end;return out
end
local function Build(api)
    local D,s,sequence={},nil,api.seed or 0
    local seen={}
    local function Now()return api.now()end
    local function Epoch()return api.epoch()end
    local function Fresh(token)
        local stamp=Token(token) and tonumber(token:match("^(%d+)%-"))
        return stamp and math.abs(Epoch()-stamp)<=INVITE_WAIT
    end
    local function Prune()
        local t=Epoch()
        for id,stamp in pairs(seen)do if t-stamp>INVITE_WAIT*2 then seen[id]=nil end end
    end
    local function Remember(token)
        Prune()
        local n=0;for _ in pairs(seen)do n=n+1 end
        if n>=32 or seen[token] then return false end
        seen[token]=Epoch();return true
    end
    local function Change(state,wait,why)
        s.state=state;s.deadline=wait and Now()+wait or nil;s.reason=why
        if api.changed then api.changed()end
    end
    local function Update()if api.changed then api.changed()end end
    local function Pause(why)
        if s and s.state~="complete" and s.state~="ended" and s.state~="disputed" and s.state~="paused" then
            s.pausedFrom=s.state;Change("paused",nil,why)
        end
        return false,why
    end
    local function Send(op,round,arg)
        if not s or not api.available() then return false end
        local body=table.concat({op,"1",api.client,api.me,s.peer.guid,s.id,tostring(round),tostring(arg)},"|")
        return #body<=237 and api.send(body,s.peer.route)==true
    end
    local function SendOrPause(op,round,arg)
        if Send(op,round,arg) then return true end
        return Pause("message_unavailable")
    end
    local function Begin(peer,id,best,initiator,state)
        s={id=id,peer=Copy(peer),bestOf=best,needed=(best+1)/2,initiator=initiator,
            round=1,score=0,opponentScore=0,rounds={},ready=false,peerReady=false,
            state=state,deadline=Now()+INVITE_WAIT}
    end
    local function Prepare(generation)
        s.generation=generation or "1"
        s.ready=false;s.peerReady=false;s.cycle=nil;s.localWinner=nil;s.remoteWinner=nil
        s.remoteAck=nil;s.ackSent=nil;s.lastRetry=nil;s.pausedFrom=nil
        Change("preparing",PREP_WAIT)
    end
    local function Winner(outcome)
        if outcome=="won" then return s.initiator and "i" or "r" end
        if outcome=="lost" then return s.initiator and "r" or "i" end
    end
    local function Commit()
        if s.state~="confirming" or not s.localWinner or s.remoteWinner~=s.localWinner or
            s.remoteAck~=s.localWinner or not s.ackSent then return end
        local won=(s.localWinner=="i")==s.initiator
        s.rounds[s.round]={winner=s.localWinner,outcome=won and "won" or "lost"}
        if won then s.score=s.score+1 else s.opponentScore=s.opponentScore+1 end
        if s.score==s.needed or s.opponentScore==s.needed then
            Change("complete",nil);return
        end
        s.round=s.round+1;Prepare()
    end
    local function Confirm()
        if not s.localWinner or not s.remoteWinner then return end
        if s.localWinner~=s.remoteWinner or s.remoteAck and s.remoteAck~=s.localWinner then
            Pause("conflicting_results");return
        end
        if not s.ackSent then
            if not SendOrPause("Y",s.round,s.localWinner) then return end
            s.ackSent=true
        end
        Commit()
    end
    local function PeerValid(peer)
        return type(peer)=="table" and Guid(peer.guid) and peer.guid~=api.me
            and type(peer.key)=="string" and #peer.key>0 and type(peer.route)=="string"
            and #peer.route>0 and #peer.route<=160 and not peer.route:find("[%c|]")
    end
    function D.Snapshot()
        local out=s and Copy(s) or {state="idle",round=0,score=0,opponentScore=0,rounds={}}
        out.scope=api.scope;out.rankEligible=false
        return out
    end
    function D.RoundProof()
        if not s then return nil end
        local proof={}
        for i,row in ipairs(s.rounds)do proof[i]=row.winner end
        return #proof==0 and "-" or table.concat(proof)
    end
    function D.Interrupt(why)
        return Pause(why or "interrupted")
    end
    function D.CanRecover(proof)
        return s and (s.state=="preparing" or s.state=="paused" and s.pausedFrom=="preparing")
            and proof==D.RoundProof() and api.available() and not s.cycle and not s.localWinner
    end
    function D.Recover(proof,generation)
        if not D.CanRecover(proof) or not Token(generation) then return false,"unsafe_recovery"end
        Prepare(generation);return true
    end
    function D.ReannounceReady()
        if s and s.state=="preparing" and s.ready then return Send("R",s.round,s.generation)end
        return false
    end
    function D.Invite(peer,best)
        if s and s.state~="complete" and s.state~="ended" and s.state~="disputed" or not api.available()
            or not PeerValid(peer) or not api.authorize(peer) or (best~=3 and best~=5) then return false,"unavailable" end
        sequence=sequence+1
        local token=tostring(Epoch()).."-"..sequence
        if not Token(token) then return false,"clock_unavailable" end
        Begin(peer,token,best,true,"offered")
        if not SendOrPause("I",0,best) then return false,"message_unavailable" end
        Update();return true
    end
    function D.Accept()
        if not s or s.state~="incoming" or Now()>=s.deadline or not api.authorize(s.peer) then return false,"unavailable" end
        if not SendOrPause("A",0,s.bestOf) then return false,"message_unavailable" end
        Change("accepting",INVITE_WAIT);return true
    end
    function D.Decline()
        if not s or s.state~="incoming" then return false,"unavailable" end
        Send("D",0,0);Change("ended",nil,"declined");return true
    end
    function D.Ready()
        if not s or s.state~="preparing" or s.ready or Now()>=s.deadline or not api.authorize(s.peer) then return false,"unavailable" end
        if not SendOrPause("R",s.round,s.generation) then return false,"message_unavailable" end
        s.ready=true;Update();return true
    end
    function D.ArmRound()
        if not s or s.state~="preparing" or not s.initiator or not s.ready or not s.peerReady
            or not api.authorize(s.peer) or Now()>=s.deadline then return false,"not_ready" end
        if not SendOrPause("G",s.round,s.generation) then return false,"message_unavailable" end
        Change("arming",ARM_WAIT);return true
    end
    function D.CanAssign(peer,direction,widget)
        if not s or s.state~="armed" or Now()>=s.deadline or not api.available() or
            peer~=s.peer.guid or (s.initiator and (direction~="outgoing" or widget~=true))
            or (not s.initiator and direction~="incoming") then return end
        return s.id,s.round
    end
    function D.ObserveAccepted(cycle,peer,session,round)
        if not s or s.state~="armed" or Now()>=s.deadline or peer~=s.peer.guid or
            session~=s.id or round~=s.round or type(cycle)~="number" or cycle<1 or cycle~=math.floor(cycle) then return false end
        s.cycle=cycle;Change("fighting",nil);return true
    end
    function D.ObserveResult(r)
        if not s or s.state~="fighting" or type(r)~="table" or r.scope~=api.observationScope or
            r.id~=s.cycle or r.showdownSession~=s.id or r.showdownRound~=s.round or r.duelMode~="showdown"
            or not r.opponent or r.opponent.guid~=s.peer.guid then return false,"unrelated" end
        local winner=Winner(r.outcome)
        if not winner or r.endType~="knockout" or r.reason~="matching_result_and_finish" or
            r.outcomeObserved~=true or r.resultObserved~=true or r.finishObserved~=true or r.conflict~=false then
            return Pause("result_not_confirmed")
        end
        s.localWinner=winner;Change("confirming",RESULT_WAIT)
        if not SendOrPause("W",s.round,winner) then return false,"message_unavailable" end
        s.lastRetry=Now();Confirm();return true
    end
    function D.Cancel()
        if not s or s.state=="complete" or s.state=="ended" then return false end
        Send("E",s.round,0);Change("ended",nil,"left_series");return true
    end
    function D.Tick()
        if not s or s.state=="complete" or s.state=="ended" or s.state=="paused" or s.state=="disputed" then return end
        if not api.available() then Pause("connection_unavailable");return end
        if s.deadline and Now()>=s.deadline then
            if s.state=="incoming" or s.state=="offered" or s.state=="accepting" then Change("ended",nil,"invitation_expired")
            else Pause("peer_not_confirmed")end
            return
        end
        if s.state=="confirming" and Now()-(s.lastRetry or 0)>=2 then
            s.lastRetry=Now()
            if not SendOrPause("W",s.round,s.localWinner) then return end
            if s.ackSent then SendOrPause("Y",s.round,s.localWinner)end
        end
    end
    function D.Receive(body,sender)
        if not api.available() or type(body)~="string" or #body>237 or body:find("%c") or type(sender)~="string" then return false end
        local op,rev,client,from,to,id,r,arg=body:match("^([IACDRGKWYE])|(%d+)|(%a+)|([^|]+)|([^|]+)|([^|]+)|(%d+)|([^|]+)$")
        local round=tonumber(r)
        if rev~="1" or client~=api.client or not Guid(from) or to~=api.me or from==to or
            not Token(id) or not round or round>5 or tostring(round)~=r then return false end
        local key=api.normalize(sender)
        if not key then return false end
        D.Tick()
        if op=="I" then
            local best=tonumber(arg)
            if round~=0 or (arg~="3" and arg~="5") or not Fresh(id) then return false end
            local peer=api.resolve(from,key,sender)
            if not PeerValid(peer) or peer.guid~=from or peer.key~=key or not api.authorize(peer) then return false end
            if s and s.state~="ended" and s.state~="complete" and s.state~="disputed" then
                -- Simultaneous invitations: the lower GUID is the inviter.
                if s.state~="offered" or s.peer.guid~=from or api.me<from then return false end
            end
            if not Remember(from..":"..id) then return false end
            Begin(peer,id,best,false,"incoming");Update();return true
        end
        if not s or s.id~=id or s.peer.guid~=from or s.peer.key~=key then return false end
        if op=="D" and round==0 and arg=="0" and s.state=="offered" then Change("ended",nil,"declined");return true end
        if op=="E" and arg=="0" and s.state~="complete" and s.state~="ended" and round==s.round then
            Change("ended",nil,"opponent_left");return true
        end
        if s.state=="ended" or s.state=="disputed" then return false end
        if op=="A" and round==0 and arg==tostring(s.bestOf) and s.state=="offered" then
            if not SendOrPause("C",0,s.bestOf) then return false end
            Prepare();return true
        elseif op=="C" and round==0 and arg==tostring(s.bestOf) and s.state=="accepting" then Prepare();return true end
        -- A peer who missed the final acknowledgement can ask again. No
        -- round is re-awarded, and reply traffic is bounded per prior round.
        local old=s.rounds[round]
        if (op=="W" or op=="Y") and old and (arg=="i" or arg=="r") and old.winner~=arg then
            Change("disputed",nil,"conflicting_results");return false
        end
        if s.state=="paused" then return false end
        if op=="W" and old and old.winner==arg and Now()-(old.replied or -math.huge)>=2 then
            old.replied=Now();Send("W",round,arg);Send("Y",round,arg);return true
        end
        if round~=s.round or s.state=="complete" then return false end
        if op=="R" and arg==s.generation and (s.state=="preparing" or s.state=="arming" or s.state=="armed") then
            if not s.peerReady then s.peerReady=true;Update()end;return true
        elseif op=="G" and arg==s.generation and s.state=="preparing" and not s.initiator and s.ready and s.peerReady then
            if not SendOrPause("K",round,s.generation) then return false end
            Change("armed",ARM_WAIT);return true
        elseif op=="K" and arg==s.generation and s.state=="arming" and s.initiator then
            Change("armed",ARM_WAIT);return true
        elseif (op=="W" or op=="Y") and (arg=="i" or arg=="r") and (s.state=="fighting" or s.state=="confirming") then
            local field=op=="W" and "remoteWinner" or "remoteAck"
            if s[field] and s[field]~=arg then return Pause("conflicting_results")end
            s[field]=arg
            if s.remoteWinner and s.remoteAck and s.remoteWinner~=s.remoteAck then return Pause("conflicting_results")end
            Confirm();return true
        end
        return false
    end
    return D
end
-- Transport, capability discovery and lifecycle live in ShowdownSession.
-- This core stays a single deterministic series engine.
function P.CanCommunicate()return ns.ShowdownSession and ns.ShowdownSession.CanCommunicate()==true or false end
function P.GetSnapshot()
    return ns.ShowdownSession and ns.ShowdownSession.GetSnapshot() or {scope="LOCAL",state="disabled",rankEligible=false}
end
function P.GetDiagnosticResources()return {subscriptions=0,timers=0,pending=0}end
function P.NewPrivateEngine(api)
    if not P.CanCommunicate() or type(api)~="table" or api.scope~="PRIVATE_TEST" or api.observationScope~="LOCAL" then return nil end
    return Build(api)
end
function P.NewSimulated(api)
    if type(api)~="table" or api.scope~="SIMULATED" or api.observationScope~="SIMULATED" then return nil end
    return Build(api)
end
-- Read only an ordinary completed local duel. No target switching, name
-- guessing, automatic challenge, or ranking promotion.
function P.GetRematchState(s)
    if not ns.Settings or ns.Settings.Get("duelHUDRematch")~=true or not s or s.scope~="LOCAL" or
        s.state~="idle" or s.active or s.challenge or not ns.Group or not ns.DuelDetection then return end
    local r=s.last
    if not r or r.scope~="LOCAL" or r.duelMode=="tournament" or r.duelMode=="showdown" or
        (r.kind~="standard" and r.kind~="unclassified") or not r.opponent or not Guid(r.opponent.guid) or
        r.reason~="matching_result_and_finish" or r.outcomeObserved~=true or r.finishObserved~=true or
        r.resultObserved~=true or r.conflict~=false then return end
    if ns.TournamentSession and ns.TournamentSession.IsActive and ns.TournamentSession.IsActive() then return end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive and ns.CompetitivePreview.IsActive() then return end
    if ns.ShowdownSession and ns.ShowdownSession.IsEngaged() then return end
    local target=ns.Group.ReadPlayerIdentity("target")
    if not target or target.guid~=r.opponent.guid then return end
    -- Rank mode is locked in the current build. Do not silently downgrade a
    -- future ranked match: disable until its frozen mode can be retrieved.
    local rankLocked=ns.CompetitiveStorage and ns.CompetitiveStorage.PeerEpoch and not ns.CompetitiveStorage.PeerEpoch()
    local mode=rankLocked and "unranked" or ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.GetRematchMode and ns.CompetitiveLifecycle.GetRematchMode(r.id)
    local allowed,why=ns.DuelDetection.GetChallengeAvailability(target.guid)
    local combat=true
    if type(InCombatLockdown)=="function" then
        local ok,v=pcall(InCombatLockdown)
        local readable=true
        if type(issecretvalue)=="function" then local good,secret=pcall(issecretvalue,v);readable=good and not secret end
        combat=not ok or not readable or v~=false
    end
    local ranked=mode=="ranked"
    local rankOK=not ranked or ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.RankedAvailability(target.guid)==true
    local compatible=ns.ShowdownSession and ns.ShowdownSession.IsPeerCompatible(target.guid)==true or false
    return {guid=target.guid,name=target.name,canRematch=mode~=nil and rankOK and allowed==true and not combat,ranked=ranked,
        reason=not mode and "Previous duel mode not confirmed" or combat and "Finish combat first" or allowed~=true and (why or "Challenge unavailable") or not rankOK and "Ranked rematch unavailable" or compatible and "Compatible Showdown opponent" or ranked and "Ranked rematch" or "Unranked rematch",
        showdown=compatible,canShowdown=compatible and allowed==true and not combat}
end
function P.Rematch(expected)
    local s=P.GetRematchState(ns.DuelDetection.GetSnapshot())
    if not s or s.guid~=expected or not s.canRematch then return false,s and s.reason or "Previous opponent unavailable"end
    return ns.DuelDetection.LaunchWidgetChallenge(s.ranked==true,s.guid)
end
function P.RunSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local pass,fail=0,0
    local function Case(name,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..name..(ok and "" or ": "..tostring(err)))
    end
    local function Fixture(kind)
        local time,online,queue=100,true,{}
        local a={guid="Player-1-AAA",key="alpha",route="Alpha",name="Alpha"}
        local b={guid="Player-2-BBB",key="beta",route="Beta",name="Beta"}
        local f={a=a,b=b}
        local function Make(me,other)
            return assert(P.NewSimulated({scope="SIMULATED",observationScope="SIMULATED",client=kind,me=me.guid,
                now=function()return time end,epoch=function()return 1000+math.floor(time)end,
                available=function()return online end,authorize=function(p)return p.guid==other.guid and p.key==other.key end,
                normalize=function(x)return x:lower()end,
                resolve=function(g,k)if g==other.guid and k==other.key then return other end end,
                send=function(body,target)queue[#queue+1]={body=body,target=target,sender=me.route};return true end}))
        end
        f.x=Make(a,b);f.y=Make(b,a);f.queue=queue
        function f.deliver()
            local p=table.remove(queue,1);if not p then return end
            return (p.target=="Alpha" and f.x or f.y).Receive(p.body,p.sender)
        end
        function f.flush()local n=0;while #queue>0 do n=n+1;assert(n<100);f.deliver()end end
        function f.start(best)assert(f.x.Invite(b,best));f.flush();assert(f.y.Accept());f.flush();assert(f.x.Snapshot().state=="preparing" and f.y.Snapshot().state=="preparing")end
        function f.arm()
            assert(f.x.Ready());assert(f.y.Ready());f.flush();assert(f.x.ArmRound());f.flush()
            assert(f.x.Snapshot().state=="armed" and f.y.Snapshot().state=="armed")
            local x,y=f.x.Snapshot(),f.y.Snapshot()
            assert(not f.x.CanAssign(b.guid,"outgoing",false))
            assert(f.x.CanAssign(b.guid,"outgoing",true)==x.id and f.y.CanAssign(a.guid,"incoming",false)==y.id)
            assert(f.x.ObserveAccepted(x.round,b.guid,x.id,x.round));assert(f.y.ObserveAccepted(y.round,a.guid,y.id,y.round))
        end
        function f.result(d,peer,outcome,valid)
            local s=d.Snapshot()
            return d.ObserveResult({scope="SIMULATED",id=s.round,showdownSession=s.id,showdownRound=s.round,
                duelMode="showdown",opponent={guid=peer.guid},outcome=outcome,endType="knockout",reason="matching_result_and_finish",
                outcomeObserved=true,resultObserved=true,finishObserved=valid~=false,conflict=false})
        end
        function f.play(win)f.arm();assert(f.result(f.x,b,win and "won" or "lost"));assert(f.result(f.y,a,win and "lost" or "won"));f.flush()end
        function f.advance(n)time=time+n;f.x.Tick();f.y.Tick()end
        function f.disconnect()online=false;f.x.Tick();f.y.Tick()end
        return f
    end
    for _,kind in ipairs({"forever","retail"})do
        Case(kind.." best of three bilateral evidence",function()
            local f=Fixture(kind);f.start(3);f.play(true);f.play(false);f.play(true)
            local x,y=f.x.Snapshot(),f.y.Snapshot()
            assert(x.state=="complete" and y.state=="complete" and x.score==2 and y.opponentScore==2 and x.opponentScore==1 and #x.rounds==3)
            assert(not x.rankEligible and not y.rankEligible)
            x.rounds[1].outcome="changed";assert(f.x.Snapshot().rounds[1].outcome=="won")
        end)
        Case(kind.." best of five comeback",function()
            local f=Fixture(kind);f.start(5)
            for _,win in ipairs({false,false,true,true,true})do f.play(win)end
            assert(f.x.Snapshot().score==3 and f.x.Snapshot().opponentScore==2 and f.y.Snapshot().state=="complete")
        end)
        Case(kind.." invitation identity and replay",function()
            local f=Fixture(kind);assert(f.x.Invite(f.b,3))
            local p=f.queue[1]
            assert(not f.y.Receive(p.body,"Stranger"));assert(not f.y.Receive(p.body.."|extra",p.sender))
            f.flush();assert(f.y.Decline());f.flush();assert(f.x.Snapshot().state=="ended")
            assert(not f.y.Receive(p.body,p.sender))
        end)
        Case(kind.." crossed invites deterministic",function()
            local f=Fixture(kind);assert(f.x.Invite(f.b,3));assert(f.y.Invite(f.a,5));f.flush()
            assert(f.x.Snapshot().state=="offered" and f.y.Snapshot().state=="incoming" and f.y.Snapshot().bestOf==3)
            assert(f.y.Accept());f.flush();assert(f.x.Snapshot().state=="preparing" and f.y.Snapshot().state=="preparing")
        end)
        Case(kind.." no readiness or wrong cycle cannot score",function()
            local f=Fixture(kind);f.start(3);assert(not f.x.ArmRound());f.arm()
            assert(not f.x.ObserveResult({scope="LOCAL",id=1}));assert(f.x.Snapshot().score==0)
            assert(not f.result(f.x,f.b,"won",false));assert(f.x.Snapshot().state=="paused" and f.x.Snapshot().score==0)
        end)
        Case(kind.." contradictory peer result never awarded",function()
            local f=Fixture(kind);f.start(3);f.arm()
            assert(f.result(f.x,f.b,"won"));assert(f.result(f.y,f.a,"won"));f.flush()
            assert(f.x.Snapshot().score==0 and f.y.Snapshot().score==0 and f.x.Snapshot().state=="paused" and f.y.Snapshot().state=="paused")
        end)
        Case(kind.." missing evidence expires safely",function()
            local f=Fixture(kind);f.start(3);f.arm();assert(f.result(f.x,f.b,"won"));f.flush();f.advance(21)
            assert(f.x.Snapshot().state=="paused" and f.x.Snapshot().score==0 and f.y.Snapshot().score==0)
        end)
        Case(kind.." dropped acknowledgement retried without duplicate score",function()
            local f=Fixture(kind);f.start(3);f.arm();assert(f.result(f.x,f.b,"won"));assert(f.result(f.y,f.a,"lost"))
            f.deliver();f.deliver();table.remove(f.queue,1);f.flush()
            f.advance(3);f.flush()
            assert(f.x.Snapshot().score==1 and f.y.Snapshot().opponentScore==1 and f.x.Snapshot().round==2 and f.y.Snapshot().round==2)
        end)
        Case(kind.." invitation expiry and disconnect do not award",function()
            local f=Fixture(kind);assert(f.x.Invite(f.b,5));f.flush();f.advance(31)
            assert(not f.y.Accept() and f.x.Snapshot().state=="ended")
            f=Fixture(kind);f.start(5);f.arm();f.disconnect()
            assert(f.x.Snapshot().state=="paused" and f.y.Snapshot().score==0)
        end)
    end
    Case("live state is separate from simulated engines",function()
        local before=P.GetSnapshot()
        local f=Fixture("retail");f.start(3);f.play(true);f.play(true)
        local after=P.GetSnapshot()
        assert(before.scope==after.scope and before.state==after.state and before.id==after.id and not after.rankEligible)
        if not P.CanCommunicate() and not before.id then assert(before.state=="disabled")end
    end)
    return pass,fail
end
if ns.Diagnostics then
    ns.Diagnostics.Register("Showdowns / isolated peer protocol","deep",function()
        local log={};local p,f=P.RunSelfTest(function(line)log[#log+1]=line end)
        return f==0 and p==19 and "PASS" or "FAIL",string.format("%d passed / %d failed (SIMULATED)\n",p,f)..table.concat(log,"\n")
    end)
    ns.Diagnostics.Register("Showdowns / live communication gate","deep",function()
        return "SKIP","Live Showdown transport is private-test gated; real two-account verification required."
    end)
end
