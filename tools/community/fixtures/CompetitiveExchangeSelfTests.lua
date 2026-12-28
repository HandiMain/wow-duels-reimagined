local _,ns=...
-- Offline-only regression tests for the shipped agreement, confirmation,
-- and compatibility APIs. No real transport, records or SavedVariables.
local T={}

function T.Agreement(emit)
    local P=assert(ns.PeerAgreement)
    emit=type(emit)=="function" and emit or function() end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local function Fixture(kind,scope,modeA,modeB)
        local time,ready,packets=100,true,{}
        local x,y="Player-1-AAA","Player-2-BBB"
        local function Make(key)
            local new=scope=="PEER" and P.NewPeer or P.NewSimulated
            return new(kind,key,function()return time end,function()return ready end,
                function(body,target) packets[#packets+1]={body=body,target=target,sender=key};return true end)
        end
        local f={a=Make("alpha"),b=Make("beta"),packets=packets,x=x,y=y}
        local function challenge(me,peer,direction,k)
            return {state="challenge",me=me,peer=peer,direction=direction,kind=k}
        end
        f.ca=challenge(x,y,"outgoing","unclassified");f.cb=challenge(y,x,"incoming","standard")
        f.da={state="compatible",protocol="1",guid=y,key="beta",expiresAt=160}
        f.db={state="compatible",protocol="1",guid=x,key="alpha",expiresAt=160}
        function f.start() assert(f.b.Begin(f.cb,f.db,true,modeB));assert(f.a.Begin(f.ca,f.da,true,modeA)) end
        function f.deliver(i)
            local p=assert(packets[i]);(p.target=="alpha" and f.a or f.b).Receive(p.body,p.sender)
        end
        function f.agree() f.start();f.deliver(1);f.deliver(2);f.deliver(3) end
        function f.freeze() f.a.Freeze(y,true);f.b.Freeze(x,true) end
        function f.advance(n) time=time+n end
        function f.lock() ready=false end
        return f
    end
    for _,kind in ipairs({"forever","retail"}) do
        Case(kind.." mutual agreement before countdown",function()
            local f=Fixture(kind);f.agree();assert(not f.a.Snapshot().candidate);f.freeze()
            local a,b=f.a.Snapshot(),f.b.Snapshot()
            assert(a.candidate and b.candidate and a.session==b.session and not a.rankEligible and not b.rankEligible)
            a.session="changed";assert(f.a.Snapshot().session==b.session)
        end)
        Case(kind.." initiator selects mode independent of responder preference",function()
            for _,m in ipairs({{"R","P"},{"P","R"},{"P","P"},{"R","R"}}) do
                local f=Fixture(kind,"PEER",m[1],m[2]);f.agree();f.freeze()
                local x,y=f.a.Snapshot(),f.b.Snapshot()
                local ranked=m[1]=="R"
                assert(x.candidate==ranked and y.candidate==ranked and x.practice==(not ranked) and y.practice==(not ranked))
                assert(ranked or (x.session==nil and y.session==nil))
                if ranked then assert(not x.practiceSession and not y.practiceSession)
                else assert(x.practiceSession and x.practiceSession==y.practiceSession) end
                assert(x.requestedMode==m[1] and y.requestedMode==m[1])
            end
        end)
        Case(kind.." missing practice confirmation cannot rank",function()
            local f=Fixture(kind,"PEER","P","R");f.start();f.deliver(1);f.deliver(2);f.freeze();f.deliver(3)
            assert(not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
            assert(f.a.Snapshot().practice and not f.b.Snapshot().practice)
            f=Fixture(kind,"PEER","R","P");f.start()
            assert(f.b.Snapshot().requestedMode==nil);f.deliver(1)
            assert(f.b.Snapshot().requestedMode=="R")
            local ack=f.packets[2]
            f.a.Receive(ack.body:gsub("|R$","|P"),ack.sender)
            assert(f.a.Snapshot().state=="offer" and #f.packets==2)
            f.deliver(2);f.deliver(3);f.advance(45);f.freeze()
            assert(f.a.Snapshot().candidate and f.b.Snapshot().candidate,"native acceptance after waiting remains eligible")
            f=Fixture(kind,"PEER","R","P");f.agree();f.advance(90);f.freeze()
            assert(not f.a.Snapshot().candidate and not f.b.Snapshot().candidate,"expired native request cannot rank")
        end)
        Case(kind.." consent and discovery required",function()
            local f=Fixture(kind);assert(not f.a.Begin(f.ca,f.da,false));f.da.state="unknown"
            assert(not f.a.Begin(f.ca,f.da,true));f.da.state="compatible";f.da.guid=f.x
            assert(not f.a.Begin(f.ca,f.da,true));f.da.guid=f.y;f.da.expiresAt=100
            assert(not f.a.Begin(f.ca,f.da,true));assert(#f.packets==0)
        end)
        Case(kind.." death duel and missing challenge excluded",function()
            local f=Fixture(kind);f.cb.kind="death_duel";assert(not f.b.Begin(f.cb,f.db,true))
            f.ca.state="accepted";assert(not f.a.Begin(f.ca,f.da,true));assert(#f.packets==0)
        end)
        Case(kind.." spoofed and malformed packets rejected",function()
            local f=Fixture(kind);f.start();local p=f.packets[1]
            f.b.Receive(p.body,"stranger");f.b.Receive(p.body.."|extra",p.sender)
            f.b.Receive(p.body.."\n",p.sender);f.b.Receive(p.body:gsub("|1|","|2|",1),p.sender)
            f.b.Receive(p.body:gsub("Player%-1%-AAA","Player-3-CCC"),p.sender)
            assert(#f.packets==1);f.deliver(1);assert(#f.packets==2)
        end)
        Case(kind.." duplicates bounded",function()
            local f=Fixture(kind);f.agree();f.deliver(1);f.deliver(2);f.deliver(3)
            assert(#f.packets==3);f.freeze();assert(f.a.Snapshot().candidate and f.b.Snapshot().candidate)
        end)
        Case(kind.." no reply and expired agreement",function()
            local f=Fixture(kind);f.start();f.advance(8);f.deliver(1);f.freeze()
            assert(#f.packets==1 and not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
            f=Fixture(kind);f.agree();f.advance(8);f.freeze();assert(not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
        end)
        Case(kind.." countdown rejects late packets",function()
            local f=Fixture(kind);f.start();f.deliver(1);f.freeze();f.deliver(2)
            assert(#f.packets==2 and not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
        end)
        Case(kind.." lost final message not bilateral proof",function()
            local f=Fixture(kind);f.start();f.deliver(1);f.deliver(2);f.freeze();f.deliver(3)
            assert(f.a.Snapshot().candidate and not f.b.Snapshot().candidate and not f.a.Snapshot().rankEligible)
        end)
        Case(kind.." rematch rejects prior confirmation",function()
            local f=Fixture(kind);f.agree();f.a.Reset();f.b.Reset();f.start();f.deliver(1);f.deliver(2);f.deliver(3)
            f.freeze();assert(not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
        end)
        Case(kind.." restriction and mismatched countdown",function()
            local f=Fixture(kind);f.agree();f.lock();f.freeze();assert(not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
            f=Fixture(kind);f.agree();f.a.Freeze("Player-3-CCC",true);f.b.Freeze(f.x,false)
            assert(not f.a.Snapshot().candidate and not f.b.Snapshot().candidate)
        end)
    end
    Case("live agreement remains disabled",function()
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
        s.state="changed";assert(P.GetSnapshot().state=="disabled")
    end)
    return passed,failed
end

function T.Confirmation(emit)
    local P=assert(ns.ResultConfirmation)
    emit=type(emit)=="function" and emit or function() end
    local passed,failed=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if ok then passed=passed+1 else failed=failed+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    local function Fixture(client)
        local a,b="Player-1-AAA","Player-2-BBB"
        local id="alpha-1:beta-1"
        local function C(me,peer,cycle)
            return {scope="SIMULATED",client=client,me=me,peer=peer,cycle=cycle,
                agreement={scope="SIMULATED",state="candidate",candidate=true,session=id,rankEligible=false}}
        end
        local function R(peer,cycle,outcome,kind)
            return {scope="SIMULATED",client=client,id=cycle,opponent={guid=peer},kind=kind,
                outcome=outcome,endType="knockout",reason="matching_result_and_finish",outcomeObserved=true,
                finishObserved=true,resultObserved=true,conflict=false,rankEligible=false}
        end
        local f={a=a,b=b,id=id,ca=C(a,b,7),cb=C(b,a,12),ra=R(b,7,"won","unclassified"),rb=R(a,12,"lost","standard")}
        f.d=P.NewSimulated(client,id,a,b)
        function f.first() return assert(P.MakeSimulatedStatement(f.ca,f.ra)) end
        function f.second() return assert(P.MakeSimulatedStatement(f.cb,f.rb)) end
        function f.match() assert(f.d.Receive(f.first(),a));assert(f.d.Receive(f.second(),b)) end
        return f
    end
    for _,client in ipairs({"forever","retail"}) do
        Case(client.." complementary reports / canonical record",function()
            local f=Fixture(client);f.match();assert(not f.d.Snapshot().record);f.d.Close()
            local r=assert(f.d.Snapshot().record);assert(r.winner==f.a and r.loser==f.b and not r.rankEligible)
            local d=P.NewSimulated(client,f.id,f.b,f.a);d.Receive(f.second(),f.b);d.Receive(f.first(),f.a);d.Close()
            local q=assert(d.Snapshot().record);for k,v in pairs(r) do assert(q[k]==v,k) end
            r.winner="changed";assert(f.d.Snapshot().record.winner==f.a)
        end)
        Case(client.." missing agreement / wrong scope",function()
            local f=Fixture(client);assert(P.MakeSimulatedStatement(f.ca,f.ra))
            f.ca.agreement.candidate=false;assert(not P.MakeSimulatedStatement(f.ca,f.ra))
            f.ca.agreement.candidate=true;f.ra.scope="LOCAL";assert(not P.MakeSimulatedStatement(f.ca,f.ra))
        end)
        Case(client.." incomplete or conflicting local evidence",function()
            local f=Fixture(client)
            for _,k in ipairs({"outcomeObserved","finishObserved","resultObserved"}) do
                f.ra[k]=false;assert(not P.MakeSimulatedStatement(f.ca,f.ra));f.ra[k]=true
            end
            f.ra.conflict=true;assert(not P.MakeSimulatedStatement(f.ca,f.ra));f.ra.conflict=false
            f.ra.outcome="unknown";assert(not P.MakeSimulatedStatement(f.ca,f.ra))
        end)
        Case(client.." retreats and death duels excluded",function()
            local f=Fixture(client);f.ra.endType="retreat";assert(not P.MakeSimulatedStatement(f.ca,f.ra))
            f.ra.endType="knockout";f.ra.kind="death_duel";assert(not P.MakeSimulatedStatement(f.ca,f.ra))
        end)
        Case(client.." wrong cycle and opponent",function()
            local f=Fixture(client);f.ra.id=8;assert(not P.MakeSimulatedStatement(f.ca,f.ra));f.ra.id=7
            f.ra.opponent.guid=f.a;assert(not P.MakeSimulatedStatement(f.ca,f.ra))
        end)
        Case(client.." one report remains unconfirmed",function()
            local f=Fixture(client);f.d.Receive(f.first(),f.a);assert(f.d.Snapshot().state=="pending")
            f.d.Close();assert(f.d.Snapshot().state=="unconfirmed" and not f.d.Snapshot().record)
            assert(not f.d.Receive(f.second(),f.b))
        end)
        Case(client.." both win or both lose disputed",function()
            for _,out in ipairs({"won","lost"}) do
                local f=Fixture(client);f.ra.outcome=out;f.rb.outcome=out;f.match();f.d.Close()
                assert(f.d.Snapshot().state=="disputed" and not f.d.Snapshot().record)
            end
        end)
        Case(client.." duplicate and contradictory same-sender reports",function()
            local f=Fixture(client);f.match();assert(not f.d.Receive(f.first(),f.a));assert(f.d.Snapshot().state=="matched")
            f.ra.outcome="lost";assert(not f.d.Receive(f.first(),f.a));f.d.Close()
            assert(f.d.Snapshot().state=="disputed" and not f.d.Snapshot().record)
        end)
        Case(client.." spoof, malformed, protocol and client rejection",function()
            local f=Fixture(client);local p=f.first()
            assert(not f.d.Receive(p,f.b));assert(not f.d.Receive(p.."|extra",f.a))
            assert(not f.d.Receive(p.."\n",f.a));assert(not f.d.Receive(p:gsub("^1|","2|"),f.a))
            assert(not f.d.Receive(p:gsub(client,client=="forever" and "retail" or "forever",1),f.a))
            assert(not f.d.Receive(p:gsub("|7$","|07"),f.a));assert(f.d.Receive(p,f.a))
        end)
        Case(client.." prior match replay and close idempotence",function()
            local f=Fixture(client);f.match();f.d.Close();f.d.Close();local r=assert(f.d.Snapshot().record)
            local d=P.NewSimulated(client,"alpha-2:beta-2",f.a,f.b)
            assert(not d.Receive(f.first(),f.a) and not d.Receive(f.second(),f.b));d.Close()
            assert(not d.Snapshot().record and f.d.Snapshot().record.id==r.id)
        end)
    end
    Case("live result confirmation remains disabled",function()
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible)
        s.state="changed";assert(P.GetSnapshot().state=="disabled")
    end)
    return passed,failed
end

function T.Review(emit)
    local P=assert(ns.CompetitiveIntegrity)
    emit=type(emit)=="function" and emit or function() end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    for _,client in ipairs({"forever","retail"}) do
        local other=client=="retail" and "forever" or "retail"
        local function Review(domain,context) return assert(P.NewReview(client,domain or "ranked",context or "1000","SIMULATED")) end
        local function Receipt(i,state,revision)
            return {client=client,domain="ranked",context="1000",scope="SIMULATED",mode="delta",
                peer="Player-1-"..i,state=state,comparedRevision=revision or 4,completeness="unknown",rankEligible=false}
        end
        Case(client.." ten matching copies and one difference are not proof",function()
            local d=Review()
            for i=1,10 do assert(d.Observe(Receipt(i,"summary_agrees"),i)) end
            assert(d.Observe(Receipt(11,"differences_remaining"),11))
            local s=d.Snapshot(4,12)
            assert(s.matching==10 and s.different==1 and s.state=="differences_detected")
            assert(not s.cheatingProven and not s.originVerified and not s.rankEligible and s.completeness=="unknown")
        end)
        Case(client.." repeat peer is one receipt; matching after recovery replaces difference",function()
            local d=Review();assert(d.Observe(Receipt(1,"differences_remaining"),1))
            for i=2,10 do assert(d.Observe(Receipt(1,"summary_agrees"),i)) end
            local s=d.Snapshot(4,10);assert(s.matching==1 and s.retained==1 and s.different==0)
            assert(not d.Observe(Receipt(1,"differences_remaining",3),11))
            assert(not d.Observe(Receipt(1,"differences_remaining"),9))
        end)
        Case(client.." stale revision and expired receipts never count",function()
            local d=Review();assert(d.Observe(Receipt(1,"summary_agrees"),5))
            assert(d.Snapshot(5,6).state=="unconfirmed" and d.Snapshot(5,6).stale==1)
            assert(d.Snapshot(4,606).state=="unconfirmed" and d.Snapshot(4,605).matching==1)
            assert(d.Snapshot(4,4).matching==0)
        end)
        Case(client.." malformed or interrupted exchange is not evidence",function()
            local d=Review()
            for _,state in ipairs({"working","cancelled","retry_exhausted","audit_received"}) do
                assert(not d.Observe(Receipt(1,state),1))
            end
            local s=Receipt(1,"summary_agrees");s.peer="bad";assert(not d.Observe(s,1))
            local zero=0
            local invalidNumbers={0/0, zero/zero, -(zero/zero), math.huge, -math.huge, -1, "4", false, {}}
            for index,v in ipairs(invalidNumbers) do
                s=Receipt(1,"summary_agrees");s.comparedRevision=v
                assert(not d.Observe(s,1),"invalid revision "..index.." ("..tostring(v)..")")
                assert(not d.Observe(Receipt(1,"summary_agrees"),v),"invalid clock "..index.." ("..tostring(v)..")")
                assert(d.Snapshot(v,1).matching==0 and d.Snapshot(4,v).matching==0)
            end
            for _,v in ipairs({0.5,9007199254740992}) do
                s=Receipt(1,"summary_agrees");s.comparedRevision=v
                assert(not d.Observe(s,1),"fractional or oversized revision")
            end
            s=Receipt(1,"summary_agrees");s.comparedRevision=nil;assert(not d.Observe(s,1))
            assert(not d.Observe(Receipt(1,"summary_agrees"),nil))
            s=Receipt(1,"summary_agrees");s.rankEligible=true;assert(not d.Observe(s,1))
            assert(d.Snapshot(4,1).retained==0)
            assert(d.Observe(Receipt(1,"summary_agrees",0),0))
            assert(d.Snapshot(0,0).matching==1)
            for _,v in ipairs(invalidNumbers) do
                assert(d.Snapshot(v,0).matching==0 and d.Snapshot(0,v).matching==0)
            end
            assert(d.Observe(Receipt(1,"summary_agrees",9007199254740991),1.25))
            assert(d.Snapshot(9007199254740991,1.25).matching==1)
        end)
        Case(client.." client, domain, context and simulation isolation",function()
            local d=Review();local s=Receipt(1,"summary_agrees")
            s.client=other;assert(not d.Observe(s,1));s.client=client
            s.domain="tournament";assert(not d.Observe(s,1))
            local t=Review("tournament","event-1")
            s.context="event-1";assert(t.Observe(s,1));assert(t.Snapshot(4,1).matching==1)
            assert(not Review("tournament","event-2").Observe(s,1))
            s.scope="PEER";assert(not t.Observe(s,1))
            assert(d.Snapshot(4,1).retained==0)
        end)
        Case(client.." bounded peer receipts and detached snapshots",function()
            local d=Review()
            for i=1,40 do assert(d.Observe(Receipt(i,"summary_agrees"),i)) end
            local s=d.Snapshot(4,40);assert(s.retained==32 and s.matching==32)
            s.matching=99;assert(d.Snapshot(4,40).matching==32)
        end)
    end
    Case("review is opt-in memory only and live compatibility gate unchanged",function()
        assert(not P.NewReview("unsupported","ranked","1000","SIMULATED"))
        assert(not P.NewReview("retail","ranked","","SIMULATED"))
        assert(not P.NewReview("retail","unknown","1000","SIMULATED"))
        local s=P.GetSnapshot();assert(s.state=="disabled" and not s.originVerified)
    end)
    return pass,fail
end

function T.Integrity(emit)
    local P=assert(ns.CompetitiveIntegrity)
    local RULE="elo-trial-2"
    local function Digest(v) return type(v)=="string" and #v==64 and v:match("^[0-9a-f]+$")~=nil end
    emit=type(emit)=="function" and emit or function() end
    local pass,fail=0,0
    local function Case(label,fn)
        local ok,err=pcall(fn)
        if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..label..(ok and "" or ": "..tostring(err)))
    end
    for _,client in ipairs({"forever","retail"}) do
        local function Check(body,state)
            local s=P.CompareSimulated(client,body)
            assert(s.state==state and s.compatible==(state=="compatible") and not s.rankEligible and not s.originVerified)
        end
        Case(client.." matching build compatible not authenticated",function() Check(assert(P.Descriptor(client)),"compatible") end)
        Case(client.." mismatched build",function()
            local d=assert(P.Descriptor(client));local last=d:sub(-1);Check(d:sub(1,-2)..(last=="0" and "1" or "0"),"build_mismatch")
        end)
        Case(client.." incompatible rule and revision",function()
            local d=assert(P.Descriptor(client));Check((d:gsub("elo%-trial%-2","elo-trial-1")),"rule_mismatch");Check((d:gsub("^1|","2|")),"rule_mismatch")
        end)
        Case(client.." separate client",function() Check(P.Descriptor(client=="forever" and "retail" or "forever"),"client_mismatch") end)
        Case(client.." no reply and malformed data",function()
            Check(nil,"unknown");Check({},"invalid");Check("1|"..client.."|"..RULE.."|bad","invalid");Check(P.Descriptor(client).."\n","invalid");Check(string.rep("a",121),"invalid")
        end)
        Case(client.." snapshots isolated",function() local s=P.CompareSimulated(client,P.Descriptor(client));s.rankEligible=true;Check(P.Descriptor(client),"compatible") end)
    end
    Case("unsupported client and live gate",function()
        assert(not P.Descriptor("unknown") and P.CompareSimulated("unknown",nil).state=="unavailable")
        local s=P.GetSnapshot();assert(s.scope=="LOCAL" and s.state=="disabled" and not s.rankEligible and not s.originVerified and Digest(s.build))
    end)
    return pass,fail
end

return T

