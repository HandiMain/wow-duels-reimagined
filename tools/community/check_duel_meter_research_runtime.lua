-- Detached API fixtures exercise the temporary research instrument.
-- Not live WoW verification; exercises the temporary beta-only runtime owner.
local ns={Client={Kind=function()return "retail" end},DuelDetection={}}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("tools/community/fixtures/DuelMeterResearch.lua"))("DuelsReimagined",ns)
local function LoadMeter(target)
    assert(loadfile("addon/DuelsReimagined/Core/DuelMeter.lua"))("DuelsReimagined",target)
end
LoadMeter(ns)
local standalone={Client=ns.Client,DuelDetection={},RuntimeSafety=ns.RuntimeSafety}
LoadMeter(standalone)
assert(standalone.DuelMeter.EnableAutomatic and not standalone.DuelMeter.Arm and not standalone.DuelMeterResearch)
local function Fixture(kind,automaticOnly)
    local combat,grouped,now,reads=false,false,100,0
    local secret={}
    local frame,listener,timer
    local snapshot={scope="LOCAL",state="idle"}
    local before={{sessionID=4,durationSeconds=17}}
    local sessions=before
    local localRow={isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=120}
    local peerRow={isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=90}
    local api={issecretvalue=function(v)return v==secret end,canaccessvalue=function(v)return v~=secret end,
        InCombatLockdown=function()return combat end,UnitAffectingCombat=function()return combat end,
        IsInInstance=function()return false end,IsInGroup=function()return grouped end,GetTime=function()return now end,
        GetBuildInfo=function()return "12.1.7","71423","Dec 14 2026",120107 end,
        Enum={DamageMeterType={DamageDone=0,DamageTaken=7,HealingDone=2,Absorbs=4,EnemyDamageTaken=10}},
        C_DamageMeter={IsDamageMeterAvailable=function()return true end,
            GetAvailableCombatSessions=function()assert(not combat);reads=reads+1;return sessions end,
            GetCombatSessionFromID=function()assert(not combat);reads=reads+1;return {combatSources={localRow,peerRow},durationSeconds=20}end,
            GetCombatSessionSourceFromID=function()assert(not combat);reads=reads+1;return {combatSpells={{spellID=17,totalAmount=120,
                combatSpellDetails={{unitName="Hidden Peer Name",amount=120,isPet=false,isMob=false}}}}}end},
        C_Timer={NewTimer=function(_,fn)local t={fn=fn};function t:Cancel()self.cancelled=true end;timer=t;return t end},
        CreateFrame=function()
            frame={events={}}
            function frame:RegisterEvent(e)self.events[e]=true end
            function frame:UnregisterAllEvents()self.events={} end
            function frame:SetScript(_,fn)self.event=fn end
            return frame
        end}
    local d={GetSnapshot=function()return snapshot end,Subscribe=function(fn)listener=fn;return function()listener=nil end end}
    local p
    if automaticOnly then
        local target={RuntimeSafety=ns.RuntimeSafety,Client={Kind=function()return kind end},DuelDetection=d}
        local path="addon/DuelsReimagined/Core/DuelMeter.lua"
        local env=setmetatable({_G=api},{__index=_G})
        local load=setfenv and setfenv(assert(loadfile(path)),env) or assert(loadfile(path,"t",env))
        load("DuelsReimagined",target)
        assert(not target.DuelMeterResearch and not target.DuelMeter.Arm)
        p=target.DuelMeter
    else p=ns.DuelMeterResearch.NewProbe(api,d,function()return kind end) end
    local function Publish(s)snapshot=s;if listener then listener(s)end end
    local function Event(e)if frame and frame.events[e] then frame.event(frame,e)end end
    local f={p=p,api=api,secret=secret,row=localRow}
    function f.Accept(kind,direction,mode,opponent,cycle)
        Publish({scope="LOCAL",state="accepted",active={id=cycle or 11,kind=kind or "standard",direction=direction or "incoming",duelMode=mode,player={guid="Player-1-Me",display="Hidden Me Name"},opponent=opponent or {guid="Player-1-Peer",display="Hidden Peer Name"}}})
    end
    function f.Combat(on,advance)
        combat=on;now=now+(advance or 1);Event(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    end
    function f.End(kind,mode,outcome)
        Publish({scope="LOCAL",state="idle",last={id=11,kind=kind,duelMode=mode,finishObserved=true,outcomeObserved=true,outcome=outcome or "won"}})
    end
    function f.SetSessions(v)sessions=v end
    function f.Fire()local t=timer;assert(t and not t.cancelled);now=now+1;t.fn();return t end
    function f.Reset()Event("DAMAGE_METER_RESET")end
    function f.Death()Event("PLAYER_DEAD")end
    function f.Reads()return reads end
    function f.Elapse(n)now=now+n end
    function f.ResourcesEmpty(automatic)return (automatic and listener~=nil or not automatic and listener==nil) and next(frame.events)==nil and not p.IsActive() and p.GetDiagnosticResources().timers==0 and p.GetDiagnosticResources().subscriptions==0 end
    return f
end
for _,kind in ipairs({"retail","forever"})do
    local f=Fixture(kind);local p=f.p
    assert(f.Reads()==0 and not p.IsActive())
    assert(p.Arm());assert(f.Reads()==0)
    f.Accept();assert(f.Reads()==1)
    f.Combat(true);f.End();assert(f.Reads()==1,"no meter reads in combat")
    f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20}})
    f.Combat(false)
    local old=f.Fire();local n=f.Reads();old.fn();assert(f.Reads()==n,"stale timer ignored")
    for i=2,5 do f.Fire() end
    local report=assert(p.GetReport())
    assert(report:find("NEW; sessions 2; new/changed/removed 1/0/0",1,true))
    assert(report:find("own 1 (120.00)",1,true) and report:find("peer GUID 1 (90.00)",1,true))
    assert(report:find("peer name 1",1,true) and report:find("attribution not verified",1,true))
    assert(not report:find("Hidden Peer Name",1,true) and not report:find("Player%-1%-Peer"))
    assert(not p.IsActive() and f.ResourcesEmpty())
end
do
    local f=Fixture("retail");assert(f.p.Arm());f.Accept();f.Combat(true);f.End();f.Combat(false)
    f.SetSessions({{sessionID=4,durationSeconds=37}})
    f.row.totalAmount=f.secret
    f.Fire();f.Combat(true)
    local r=f.p.GetReport()
    assert(r:find("REUSED",1,true) and r:find("own 1 (unavailable)",1,true) and r:find("New combat outside tracked duel",1,true))
    assert(f.ResourcesEmpty())
end
do
    local f=Fixture("forever");assert(f.p.Arm());f.Accept();f.Combat(true);f.End();f.Combat(false)
    f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20},{sessionID=6,durationSeconds=21}})
    f.Fire();assert(f.Reads()==2,"ambiguous sessions must not query source values")
    f.Reset();assert(f.p.GetReport():find("AMBIGUOUS",1,true) and f.ResourcesEmpty())
end
do
    local f=Fixture("retail");assert(f.p.Arm());f.Accept();f.Reset()
    assert(f.p.GetReport():find("Meter reset",1,true) and f.ResourcesEmpty())
    local g=Fixture("retail");assert(g.p.Arm());g.Fire()
    assert(g.p.GetReport():find("No duel started",1,true) and g.ResourcesEmpty())
end
do
    local f=Fixture("retail");assert(f.p.Arm());f.Accept("unclassified","outgoing")
    assert(f.p.IsActive() and f.Reads()==1,"native outgoing challenge may be researched")
    f.Combat(true);f.End("unclassified");f.Combat(false)
    f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20}})
    for i=1,5 do if f.p.IsActive() then f.Fire() end end
    assert(f.p.GetReport():find("Detector: unclassified / outgoing",1,true) and f.ResourcesEmpty())
    for _,v in ipairs({{"unclassified","unknown"},{"death_duel","incoming"},{"standard","incoming","tournament"},{"standard","incoming","showdown"}})do
        local g=Fixture("forever");assert(g.p.Arm());g.Accept(unpack(v))
        assert(not g.p.IsActive() and g.Reads()==0 and g.ResourcesEmpty(),"excluded duel cannot read baseline")
    end
    local g=Fixture("retail");assert(g.p.Arm());g.Accept("unclassified","outgoing")
    g.Combat(true);g.End("death_duel");assert(not g.p.IsActive() and g.ResourcesEmpty())
end
-- Automatic beta estimates accept compatible same-patch builds while
-- preserving all live-read and stable-session attribution gates.
do
    for _,v in ipairs({{"12.1.7","71423",120107,true},{"12.1.7","71535",120107,true},
        {"12.1.7","71600",120107,true},{"12.1.8","71600",120108,false},
        {"12.1.7","71600",120108,false},{"12.1.7","71422",120107,false},
        {"12.1.7","broken",120107,false},{"12.1.7","71535",nil,false}}) do
        local f=Fixture("retail")
        f.api.GetBuildInfo=function()return v[1],v[2],"date",v[3] end
        assert(f.p.EnableAutomatic(function()end)==v[4])
        assert(f.Reads()==0,"compatibility check must not read native session data")
        if not v[4] then
            f.Accept();assert(not f.p.IsCollecting(11) and f.Reads()==0)
            assert(f.p.GetAutomaticStatus()=="Unsupported game version or interface")
        end
    end
    local f=Fixture("retail")
    f.api.GetBuildInfo=function()return f.secret,"71535","date",120107 end
    assert(not f.p.EnableAutomatic(function()end))
    local rapid=Fixture("retail")
    local old
    assert(rapid.p.EnableAutomatic(function(_,cycle,v)old=cycle;assert(not v) end))
    rapid.Accept();rapid.Combat(true);rapid.End();rapid.Combat(false)
    rapid.Accept("standard","incoming",nil,nil,12)
    assert(old==11 and rapid.p.IsCollecting(12))
    rapid.Death();assert(old==12 and not rapid.p.IsActive())
    local g=Fixture("retail")
    local meter=g.api.C_DamageMeter
    meter.GetCombatSessionFromID=nil
    assert(g.p.EnableAutomatic(function()end))
    assert(g.p.GetAutomaticStatus()=="Waiting for compatible meter APIs")
    g.Accept();assert(not g.p.IsCollecting(11) and g.Reads()==0)
    assert(g.p.GetAutomaticStatus():find("Meter API or enums unavailable",1,true))
    local h=Fixture("retail")
    h.api.Enum.DamageMeterType.DamageTaken=h.api.Enum.DamageMeterType.DamageDone
    assert(h.p.EnableAutomatic(function()end))
    h.Accept();assert(not h.p.IsCollecting(11) and h.Reads()==0)
    local j=Fixture("retail")
    j.api.C_DamageMeter.IsDamageMeterAvailable=function()return false end
    assert(j.p.EnableAutomatic(function()end))
    j.Accept();assert(not j.p.IsCollecting(11) and j.Reads()==0)
    assert(j.p.GetAutomaticStatus():find("unavailable or disabled",1,true))
    print("Meter patch compatibility: PASS (old/new hotfix, changed patch/interface, unreadable build, missing APIs, duplicate enum, disabled meter)")
end
-- Local amounts remain independent of missing recipient and spell information.
do
    local function LocalTotals(d,t,h,outcome,automaticOnly,category)
        local f=Fixture("retail",automaticOnly)
        local calls,sample,received=0,0,nil
        local meter=f.api.C_DamageMeter
        meter.GetCombatSessionSourceFromID=nil
        f.api.Enum.DamageMeterType.EnemyDamageTaken=nil
        meter.GetCombatSessionFromID=function(_,kind)
            calls=calls+1
            local v=({[0]=d,[7]=t,[2]=h})[kind]
            if type(v)=="table" then v=v[sample] end
            if v=="missing" then return nil end
            if v=="secret" then v=f.secret end
            local rows={}
            if v=="emptyZero" then return {combatSources=rows,durationSeconds=10,totalAmount=0} end
            if v~=nil then rows[1]={isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=v} end
            return {combatSources=rows,durationSeconds=10,totalAmount=kind==0 and category or nil}
        end
        assert(f.p.EnableAutomatic(function(_,cycle,totals)received={cycle=cycle,totals=totals};return true end))
        f.Accept("standard","incoming",nil,{display="Rival"})
        f.Combat(true);f.Elapse(9);f.End("standard",nil,outcome);f.Combat(false)
        f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=10}})
        for i=1,5 do if f.p.IsActive() then sample=i;f.Fire() end end
        assert(received and received.cycle==11 and calls==3*sample and f.ResourcesEmpty(true))
        return received.totals,sample
    end
    for _,outcome in ipairs({"won","lost"}) do
        local inconsistent=LocalTotals(52000000,73419,0,outcome,true,105000)
        assert(inconsistent.damage==nil and inconsistent.taken==73419 and inconsistent.healing==0)
        local recovered=LocalTotals({52000000,52000000,52000000,105000,105000},73419,12,outcome,true,105000)
        assert(recovered.damage==105000 and recovered.taken==73419 and recovered.healing==12)
        assert(LocalTotals(52000000,0,0,outcome,true,52000000).damage==52000000,"no arbitrary cap")
        local standaloneTotals=LocalTotals(0,73419,0,outcome,true)
        assert(standaloneTotals.damage==0 and standaloneTotals.taken==73419 and standaloneTotals.healing==0)
        local v,n=LocalTotals(0,73419,0,outcome)
        assert(v.damage==0 and v.taken==73419 and v.healing==0 and n==5)
        v=LocalTotals("emptyZero",73419,"emptyZero",outcome)
        assert(v.damage==0 and v.taken==73419 and v.healing==0)
        v=LocalTotals(nil,73419,"missing",outcome)
        assert(v.damage==nil and v.taken==73419 and v.healing==nil)
        v=LocalTotals(105000,0,"secret",outcome)
        assert(v.damage==105000 and v.taken==0 and v.healing==nil)
        v=LocalTotals(nil,nil,1600,outcome)
        assert(v.damage==nil and v.taken==nil and v.healing==1600)
        v=LocalTotals(0,0,0,outcome)
        assert(v.damage==0 and v.taken==0 and v.healing==0)
        v=LocalTotals(200,100,{0,0,0,1800,1800},outcome)
        assert(v.damage==200 and v.taken==100 and v.healing==1800)
        v=LocalTotals(200,100,{[4]=1800,[5]=1800},outcome)
        assert(v.healing==1800)
        v=LocalTotals(200,100,{1,2,3,4,5},outcome)
        assert(v.damage==200 and v.taken==100 and v.healing==nil)
        assert(not LocalTotals(nil,"missing","secret",outcome))
    end
    print("Independent meter totals: PASS (victory and defeat, AFK, zero, unavailable, late and changing healing)")
end
-- Stable fresh session evidence; the callback is transient and cycle-bound.
do
    local f=Fixture("retail");local received
    f.api.GetBuildInfo=function()return "12.1.7","71535","Dec 16 2026",120107 end
    assert(f.p.GetPresentationWaitLimit()==21)
    f.api.C_DamageMeter.GetCombatSessionFromID=function(_,kind)
        local rows=kind==0 and {{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=120}}
            or kind==10 and {{isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=120}}
            or kind==7 and {{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=90}} or {}
        return {combatSources=rows,durationSeconds=20}
    end
    assert(f.p.EnableAutomatic(function(_,cycle,totals)received={cycle=cycle,totals=totals};return true end))
    f.Accept();assert(f.p.IsCollecting(11) and not f.p.IsCollecting(12));f.Combat(true);f.Elapse(20);f.End();f.Combat(false)
    f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20}})
    for i=1,5 do if f.p.IsActive() then f.Fire() end end
    assert(received and received.cycle==11 and received.totals.damage==120 and received.totals.taken==90 and received.totals.healing==nil)
    assert(not f.p.IsCollecting(11))
    assert(f.p.GetAutomaticStatus()=="Meter values delivered" and f.p.GetReport():find("display gate: stable",1,true))
    local g=Fixture("forever");assert(not g.p.EnableAutomatic(function()end))
    assert(g.p.GetAutomaticStatus()=="Unsupported client or callback")
    local bad=Fixture("retail")
    local mixed
    assert(bad.p.EnableAutomatic(function(_,_,totals)mixed=totals;return true end))
    bad.Accept();bad.Combat(true);bad.Elapse(20);bad.End();bad.Combat(false)
    bad.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20}})
    for i=1,5 do bad.Fire() end
    assert(mixed and mixed.damage==120 and mixed.taken==120 and mixed.healing==120,"never sum the peer's 90 into our 120")
end
-- Reproduce the live result: exact local source, known rival, unequal
-- native views, unidentified enemy row and absent healing/taken values.
do
    local function Estimate(enemyRows, ownRows)
        local f=Fixture("retail");local received,called
        f.api.C_DamageMeter.GetCombatSessionFromID=function(_,kind)
            local rows=kind==0 and ownRows or kind==10 and enemyRows or {}
            return {combatSources=rows,durationSeconds=9}
        end
        assert(f.p.EnableAutomatic(function(_,cycle,totals)assert(cycle==11);called=true;received=totals;return totals~=nil end))
        f.Accept("unclassified","outgoing");f.Combat(true);f.Elapse(14);f.End("unclassified");f.Combat(false)
        f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=9}})
        for i=1,5 do if f.p.IsActive() then f.Fire() end end
        assert(called and f.ResourcesEmpty(true),"automatic listener remains installed; per-capture resources must clear")
        return received
    end
    local own={{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=58294}}
    local peer={isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=57586}
    local unknown={totalAmount=100}
    local got=assert(Estimate({peer,unknown},own))
    assert(got.damage==58294 and got.taken==nil and got.healing==nil)
    assert(Estimate({peer,{isLocalPlayer=false,sourceGUID="Player-1-Third",totalAmount=100}},own).damage==58294)
    assert(Estimate({unknown},own).damage==58294)
    assert(not Estimate({peer,unknown},{{isLocalPlayer=true,sourceGUID="Player-1-Me"}}))
    assert(Estimate({peer,unknown},{{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=58294},{totalAmount=100}}).damage==58294)
    assert(not Estimate({peer},{own[1],own[1]}),"ambiguous local source")
    assert(not Estimate({peer},{{isLocalPlayer=true,sourceGUID="Player-1-Other",totalAmount=42}}))
end
-- December 17 live failure: local totals, exact rival plus another readable
-- enemy, incoming spell names corroborate rival. Do not sum enemy rows.
do
    local function Mixed(associated, enemyRows, ownRows, takenRows)
        local f=Fixture("retail");local received,called
        f.api.C_DamageMeter.GetCombatSessionFromID=function(_,kind)
            local rows=kind==0 and ownRows or kind==7 and takenRows or kind==10 and enemyRows or {}
            return {combatSources=rows,durationSeconds=10}
        end
        f.api.C_DamageMeter.GetCombatSessionSourceFromID=function(_,kind)
            return {combatSpells={{spellID=17,totalAmount=22301,
                combatSpellDetails={unitName=kind==7 and associated and "Hidden Peer Name" or "Other",amount=22301}}}}
        end
        assert(f.p.EnableAutomatic(function(_,cycle,totals)assert(cycle==11);called=true;received=totals;return totals~=nil end))
        f.Accept("unclassified","outgoing");f.Combat(true);f.Elapse(15);f.End("unclassified");f.Combat(false)
        f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=10}})
        for i=1,5 do if f.p.IsActive() then f.Fire() end end
        assert(called and f.ResourcesEmpty(true))
        return received
    end
    local own={{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=92240}}
    local taken={{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=22301}}
    local peer={isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=73114}
    local other={isLocalPlayer=false,sourceGUID="Creature-0-0-0-0-1-0",totalAmount=19126}
    local mixed={peer,other}
    local got=assert(Mixed(true,mixed,own,taken))
    assert(got.damage==92240 and got.taken==22301 and got.healing==nil)
    got=assert(Mixed(false,mixed,own,taken));assert(got.damage==92240 and got.taken==22301,"local totals do not need a spell target name")
    got=assert(Mixed(true,{other},own,taken))
    assert(got.damage==92240 and got.taken==22301,"the local total covers all recipients")
    got=assert(Mixed(true,mixed,{{isLocalPlayer=true,sourceGUID="Player-1-Me"}},taken))
    assert(got.damage==nil and got.taken==22301,"missing local total is not zero")
    got=assert(Mixed(true,mixed,own,{}));assert(got.damage==92240 and got.taken==nil,"missing incoming row is not zero")
    got=assert(Mixed(true,{peer,peer,other},own,taken))
    assert(got.damage==92240,"duplicate rival rows cannot change the local amount")
end
-- Loss without any outgoing damage: the native segment runs beyond
-- DUEL_FINISHED, but remains within the independently observed combat span.
do
    local function Defeat(duration, matching, extra, tail)
        local f=Fixture("retail");local received,called
        local own={isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=73419}
        local heal={isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=1458}
        f.api.C_DamageMeter.GetCombatSessionFromID=function(_,kind)
            local rows=kind==7 and (extra and {own,{isLocalPlayer=false,sourceGUID="Player-1-Third",totalAmount=1}} or {own})
                or kind==2 and {heal} or {}
            return {combatSources=rows,durationSeconds=duration}
        end
        f.api.C_DamageMeter.GetCombatSessionSourceFromID=function(_,kind)
            return {combatSpells={
                {spellID=17,totalAmount=70000,combatSpellDetails={unitName=matching and "Hidden Peer Name" or "Other",amount=70000,isMob=false,isPet=false}},
                {spellID=18,totalAmount=3419,combatSpellDetails={unitName="Other",amount=3419,isMob=false,isPet=false}}
            }}
        end
        assert(f.p.EnableAutomatic(function(_,cycle,totals)assert(cycle==11);called=true;received=totals;return totals~=nil end))
        f.Accept();f.Combat(true);f.Elapse(9);f.End();f.Elapse(tail or 4)
        f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=duration}})
        f.Combat(false)
        if f.p.IsActive() then for i=1,5 do if f.p.IsActive() then f.Fire() end end end
        assert(called and f.ResourcesEmpty(true))
        return received,f.p.GetReport()
    end
    local got,report=Defeat(14,true)
    assert(got and got.damage==nil and got.taken==73419 and got.healing==1458)
    assert(report:find("Observed combat span: 14.00; post-duel combat tail: 5.00",1,true))
    assert(not Defeat(30,true),"cannot extend session beyond measured combat")
    assert(Defeat(14,false).taken==73419,"no attacker name required")
    assert(Defeat(14,true,true).taken==73419,"ignore another player's own damage taken")
    assert(not Defeat(30,true,false,16),"bounded recovery expiry")
end
print("S24 research probe: PASS (Retail/Forever mocks, native incoming/outgoing eligibility, excluded modes, explicit arm, no combat reads, bounded retries, reused/ambiguous sessions, secret values, privacy, reset and timeout cleanup)")
-- Reproduce the exact paired screenshots with unreadable/unavailable
-- ownership, unnamed spell targets and both stable session totals.
do
    local function Pair(main,mode,samples,changing)
        local f=Fixture("retail");local received,called
        local outgoing,peer,taken,heal=main and 104819 or 37301,main and 77756 or 37301,main and 37301 or 77756,main and 11742 or 2271
        local peerRow={isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=peer}
        local petRow={isLocalPlayer=false,sourceGUID="Pet-0-0-0-0-1-0",totalAmount=27063}
        if mode=="unreadable-pet" then petRow.sourceGUID=f.secret end
        if mode=="unreadable-rival" then peerRow.sourceGUID=f.secret end
        if mode=="unreadable-amount" then peerRow.totalAmount=f.secret end
        if mode=="excess" then peerRow.totalAmount=outgoing+1 end
        if mode=="third-player" then petRow.sourceGUID="Player-1-Third" end
        if mode=="missing-rival" then peerRow=petRow end
        local function Own(value)return {{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=value}} end
        f.api.UnitTokenFromGUID=function()error("must not query ownership")end
        f.api.UnitIsOwnerOrControllerOfUnit=function()error("must not query ownership")end
        local duration=main and 17 or 23
        f.api.C_DamageMeter.GetCombatSessionFromID=function(_,kind)
            local rows=kind==0 and Own(outgoing) or kind==10 and (main and {peerRow,petRow} or {peerRow})
                or kind==7 and Own(taken) or kind==2 and Own(heal) or {}
            return {combatSources=rows,durationSeconds=duration}
        end
        f.api.C_DamageMeter.GetCombatSessionSourceFromID=function()
            return {combatSpells={{spellID=17,totalAmount=taken,combatSpellDetails={amount=taken}}}}
        end
        assert(f.p.EnableAutomatic(function(_,cycle,totals)assert(cycle==11);called=true;received=totals;return totals~=nil end))
        f.Accept();f.Elapse(main and 3.62 or 3.59);f.Combat(true);f.Elapse(17.01);f.End()
        if not main then f.Elapse(5.53) end
        local before=f.Reads()
        f.Combat(false,main and 0 or 1);assert(f.Reads()==before,"no reads until the post-combat timer")
        local count=0
        for i=1,5 do
            if not f.p.IsActive() then break end
            if samples then duration=samples[i] end
            if changing then outgoing=changing[i] end
            f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=duration}})
            f.Fire();count=i
        end
        assert(called and f.ResourcesEmpty(true))
        return received,f.p.GetReport(),count
    end
    -- Real observed sequence: only final two reads were stable.
    local main,mainReport,mainReads=Pair(true,nil,{18,19,20,17,17})
    local second,secondReport,secondReads=Pair(false,nil,{24,25,26,23,23})
    assert(main and second and mainReads==5 and secondReads==5)
    assert(mainReport:find("Observed combat span: 17.01; post-duel combat tail: 0.00",1,true))
    assert(secondReport:find("Observed combat span: 23.54; post-duel combat tail: 6.53",1,true))
    local fast,report,reads=Pair(true)
    assert(fast and fast.damage==104819 and reads==3 and report:find("early stable completion",1,true))
    local revised,_,revisedReads=Pair(true,nil,nil,{77755,77756,77756,77756,77756})
    assert(revised and revised.damage==77756 and revisedReads==4,"a changed amount resets the stable streak")
    assert(not Pair(true,nil,{17,17,18,17,18}),"changing final duration must not display")
    assert(not Pair(true,nil,{20,20,20,20,20}),"countdown must not widen the final combat window")
    local unsettled=assert(Pair(true,nil,nil,{77755,77756,77755,77756,77755}))
    assert(unsettled.damage==nil and unsettled.taken==37301 and unsettled.healing==11742,"hide only the changing amount")
    local shorter,_,shortReads=Pair(true,nil,{15,15,15,15,15})
    assert(shorter and shortReads==5,"stable but duration not close to observed combat span uses full budget")
    assert(main.damage==104819 and main.taken==37301 and main.healing==11742)
    assert(second.damage==37301 and second.taken==77756 and second.healing==2271)
    assert(main.damage==second.taken+27063 and main.taken==second.damage)
    assert(Pair(true,"unreadable-pet").damage==104819)
    for _,mode in ipairs({"third-player","unreadable-rival","unreadable-amount","missing-rival","excess"})do
        assert(Pair(true,mode).damage==104819,mode.." must not change the local player's total")
    end
    print("Paired pet duel evidence: PASS (all-target local damage, separate incoming damage, unknown ownership, secret identities and independent stability)")
end

-- Combat may remain flagged for several frames following the event, on
-- either side of the final result. Do not query the meter while flagged.
for _,early in ipairs({true,false}) do
    local f=Fixture("retail",true)
    local outcome
    assert(f.p.EnableAutomatic(function(_,cycle,v) assert(cycle==11);outcome=v;return true end))
    f.Accept();f.Combat(true);f.Elapse(19)
    if not early then f.End("standard",nil,"lost") end
    f.api.UnitAffectingCombat=function()return true end
    f.Combat(false)
    if early then f.End("standard",nil,"lost") end
    f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20}})
    f.Fire();f.Fire();assert(f.Reads()==1 and f.p.IsCollecting(11),"combat flag still settling")
    f.api.UnitAffectingCombat=function()return false end
    for i=1,7 do if f.p.IsActive() then f.Fire() end end
    assert(outcome and outcome.damage==120 and outcome.taken==120 and f.ResourcesEmpty(true))
end
print("Delayed combat flags: PASS (defeat, both event orders, no unsafe reads)")
