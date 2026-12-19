-- Detached API fixtures exercise the temporary research instrument.
-- Not live WoW verification; exercises the temporary beta-only runtime owner.
local ns={Client={Kind=function()return "retail" end},DuelDetection={}}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/DuelMeterResearch.lua"))("DuelsReimagined",ns)
local function Fixture(kind)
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
    local p=ns.DuelMeterResearch.NewProbe(api,d,function()return kind end)
    local function Publish(s)snapshot=s;if listener then listener(s)end end
    local function Event(e)if frame and frame.events[e] then frame.event(frame,e)end end
    local f={p=p,api=api,secret=secret,row=localRow}
    function f.Accept(kind,direction,mode)
        Publish({scope="LOCAL",state="accepted",active={id=11,kind=kind or "standard",direction=direction or "incoming",duelMode=mode,player={guid="Player-1-Me",display="Hidden Me Name"},opponent={guid="Player-1-Peer",display="Hidden Peer Name"}}})
    end
    function f.Combat(on)
        combat=on;now=now+1;Event(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    end
    function f.End(kind,mode)
        Publish({scope="LOCAL",state="idle",last={id=11,kind=kind,duelMode=mode,finishObserved=true,outcomeObserved=true,outcome="won"}})
    end
    function f.SetSessions(v)sessions=v end
    function f.Fire()local t=timer;assert(t and not t.cancelled);now=now+1;t.fn();return t end
    function f.Reset()Event("DAMAGE_METER_RESET")end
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
    for i=1,5 do f.Fire() end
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
    local g=Fixture("retail")
    local meter=g.api.C_DamageMeter
    local read=meter.GetCombatSessionSourceFromID
    meter.GetCombatSessionSourceFromID=nil
    assert(g.p.EnableAutomatic(function()end))
    assert(g.p.GetAutomaticStatus()=="Waiting for compatible meter APIs")
    g.Accept();assert(not g.p.IsCollecting(11) and g.Reads()==0)
    assert(g.p.GetAutomaticStatus():find("Meter API or enums unavailable",1,true))
    meter.GetCombatSessionSourceFromID=read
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
    for i=1,5 do f.Fire() end
    assert(received and received.cycle==11 and received.totals.damage==120 and received.totals.taken==90 and received.totals.healing==nil)
    assert(not f.p.IsCollecting(11))
    assert(f.p.GetAutomaticStatus()=="Meter values delivered" and f.p.GetReport():find("display gate: stable",1,true))
    local g=Fixture("forever");assert(not g.p.EnableAutomatic(function()end))
    assert(g.p.GetAutomaticStatus()=="Unsupported client or callback")
    local bad=Fixture("retail")
    assert(bad.p.EnableAutomatic(function(_,_,totals)assert(not totals)end))
    bad.Accept();bad.Combat(true);bad.Elapse(20);bad.End();bad.Combat(false)
    bad.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=20}})
    for i=1,5 do bad.Fire() end
    assert(bad.p.GetAutomaticStatus():find("damage source attribution mismatch",1,true))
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
        for i=1,5 do f.Fire() end
        assert(called and f.ResourcesEmpty(true),"automatic listener remains installed; per-capture resources must clear")
        return received
    end
    local own={{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=58294}}
    local peer={isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=57586}
    local unknown={totalAmount=100}
    local got=assert(Estimate({peer,unknown},own))
    assert(got.damage==58294 and got.taken==nil and got.healing==nil)
    assert(not Estimate({peer,{isLocalPlayer=false,sourceGUID="Player-1-Third",totalAmount=100}},own))
    assert(not Estimate({unknown},own))
    assert(not Estimate({peer,unknown},{{isLocalPlayer=true,sourceGUID="Player-1-Me"}}))
    assert(not Estimate({peer,unknown},{{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=58294},{totalAmount=100}}))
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
        for i=1,5 do f.Fire() end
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
    assert(not Mixed(false,mixed,own,taken),"mixed rows require incoming corroboration")
    got=assert(Mixed(true,{other},own,taken))
    assert(got.damage==nil and got.taken==22301,"no exact rival row means no outgoing estimate")
    got=assert(Mixed(true,mixed,{{isLocalPlayer=true,sourceGUID="Player-1-Me"}},taken))
    assert(got.damage==nil and got.taken==22301,"missing local total is not zero")
    assert(not Mixed(true,mixed,own,{}),"no incoming source means no mixed-row exception")
    got=assert(Mixed(true,{peer,peer,other},own,taken))
    assert(got.damage==nil,"duplicate rival rows cannot establish outgoing association")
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
        if f.p.IsActive() then for i=1,5 do f.Fire() end end
        assert(called and f.ResourcesEmpty(true))
        return received,f.p.GetReport()
    end
    local got,report=Defeat(14,true)
    assert(got and got.damage==nil and got.taken==73419 and got.healing==1458)
    assert(report:find("Observed combat span: 14.00; post-duel combat tail: 5.00",1,true))
    assert(not Defeat(30,true),"cannot extend session beyond measured combat")
    assert(not Defeat(14,false),"no opponent association")
    assert(not Defeat(14,true,true),"ambiguous local source rejected")
    assert(not Defeat(30,true,false,16),"bounded recovery expiry")
end
print("S24 research probe: PASS (Retail/Forever mocks, native incoming/outgoing eligibility, excluded modes, explicit arm, no combat reads, bounded retries, reused/ambiguous sessions, secret values, privacy, reset and timeout cleanup)")
-- Pet recipients are not unrelated enemies when ownership is independently
-- proven; disappearances after countdown retain that cycle's evidence.
do
    local function Pet(mode)
        local f=Fixture("retail");local received,called
        local petGuid="Pet-0-0-0-0-1-0"
        local visible=mode~="late"
        f.api.UnitTokenFromGUID=function(guid)
            if guid=="Player-1-Peer" then return "target" end
            if guid==petGuid and visible then return "nameplate1" end
        end
        f.api.UnitGUID=function(token)
            if token=="target" then return mode=="wrong-peer" and "Player-1-Third" or "Player-1-Peer" end
            if token=="nameplate1" and visible then return mode=="wrong-token" and "Pet-0-0-0-0-2-0" or petGuid end
        end
        f.api.UnitIsOwnerOrControllerOfUnit=function(owner,pet)
            assert(owner=="target" and pet=="nameplate1")
            if mode=="secret" then return f.secret end
            if mode=="unrelated" then return false end
            return true
        end
        if mode=="missing-api" then f.api.UnitIsOwnerOrControllerOfUnit=nil end
        f.api.C_DamageMeter.GetCombatSessionFromID=function(_,kind)
            local rows=kind==0 and {{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=103453}}
                or kind==10 and {{isLocalPlayer=false,sourceGUID="Player-1-Peer",totalAmount=74759},
                    {isLocalPlayer=false,sourceGUID=petGuid,totalAmount=28694}}
                or kind==7 and {{isLocalPlayer=true,sourceGUID="Player-1-Me",totalAmount=22116}} or {}
            if mode=="third" and kind==10 then rows[#rows+1]={isLocalPlayer=false,sourceGUID="Creature-0-0-0-0-9-0",totalAmount=9} end
            return {combatSources=rows,durationSeconds=10}
        end
        f.api.C_DamageMeter.GetCombatSessionSourceFromID=function()
            return {combatSpells={{spellID=17,totalAmount=22116,combatSpellDetails={amount=22116}}}}
        end
        assert(f.p.EnableAutomatic(function(_,cycle,totals)assert(cycle==11);called=true;received=totals;return totals~=nil end))
        f.Accept();f.Combat(true);f.Elapse(15);f.End();f.Combat(false)
        if mode=="vanished" then visible=false elseif mode=="late" then visible=true end
        f.SetSessions({{sessionID=4,durationSeconds=17},{sessionID=5,durationSeconds=10}})
        for i=1,5 do f.Fire() end
        assert(called and f.ResourcesEmpty(true))
        return received,f.p.GetReport()
    end
    for _,mode in ipairs({"visible","vanished","late"}) do
        local got,report=Pet(mode)
        assert(got and got.damage==103453 and got.taken==22116,mode)
        assert(report:find("verified controlled units 1",1,true),mode)
    end
    for _,mode in ipairs({"unrelated","wrong-token","wrong-peer","secret","missing-api","third"})do
        assert(not Pet(mode),mode.." must not bypass mixed-source gate")
    end
    print("Meter pet attribution: PASS (verified control, vanished pet, late visibility, unrelated, restricted and stale identities)")
end
