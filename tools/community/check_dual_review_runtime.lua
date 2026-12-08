local path=(arg and arg[1]) or 'addon/DuelsReimagined/Core/DualReview.lua'
local noop=function()end
local ns={Client={Kind=function()return 'retail'end,IsSupported=function()return true end},Group={},OpponentDiscovery={},DuelDetection={},CombatRecorder={},Settings={},Communication={Subscribe=noop}}
CreateFrame=function()return {RegisterEvent=noop,SetScript=noop}end
assert(loadfile(path))('DR',ns)
local function fixture(me,peer,name,target,client)
    local f={now=100,epoch=1000,rev=1,available=true,packets={},timers={},snapshot={scope='LOCAL',state='idle'}}
    f.model=ns.DualReview.NewSandbox({now=function()return f.now end,epoch=function()return f.epoch end,revision=function()return f.rev end,
        client=function()return client or 'retail'end,identity=function(unit)return unit=='player' and {guid=me,fullName=name} or {guid=peer,fullName=target} end,
        normalize=function(v)return v and v:lower()end,available=function()return f.available end,snapshot=function()return f.snapshot end,
        send=function(body,to)assert(to==target and #body<=237);f.packets[#f.packets+1]=body;return true end,
        after=function(_,fn)local t={fn=fn,Cancel=function(self)self.cancelled=true end};f.timers[#f.timers+1]=t;return t end})
    function f.begin(cd,other)
        f.snapshot={scope='LOCAL',state='accepted',active={id=7}}
        return f.model.Begin({id=7,kind='standard',countdown=cd or 3,player={guid=me},
            opponent={guid=other or peer,display=target}})
    end
    function f.finish(result,n,elapsed)
        local rows={};for i=1,n do rows[i]={ms=i*30,id=589+i,event=i%2==0 and 'success' or 'interrupted',name='Private name',ref=i} end
        f.snapshot={scope='LOCAL',state='idle',last={id=7,opponent={guid=peer},outcome=result,
            outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}}
        return f.model.Finish({scope='LOCAL',client=client or 'retail',elapsed=elapsed or 12000,
            outcome=result,rows=rows,restricted=3,omitted=0},true)
    end
    function f.drain()local i=1;while i<=#f.timers do local t=f.timers[i];if not t.cancelled then t.fn()end;i=i+1 end;f.timers={}end
    return f
end
local function pair(client)
    local a=fixture('Player-1-A','Player-1-B','Alice-Realm','Bob-Realm',client)
    local b=fixture('Player-1-B','Player-1-A','Bob-Realm','Alice-Realm',client)
    assert(not a.model.Share(1) and not a.model.CanShare(1))
    assert(a.model.Start==nil and b.model.Start==nil)
    assert(a.begin(3));b.epoch=1001;assert(b.begin(2))
    assert(not a.model.Share(1) and not a.model.CanCommunicate() and #a.packets==0)
    assert(a.finish('won',256,12000));assert(b.finish('lost',40,11000))
    assert(a.model.CanShare(1) and not a.model.CanShare(2) and not a.model.Share(2))
    assert(#a.packets==0 and #b.packets==0,"automatic capture never sends")
    return a,b
end
for _,client in ipairs({'retail','forever'})do
    local a,b=pair(client)
    assert(a.model.Share(1));a.drain();assert(#a.packets>1 and #a.packets<=257)
    assert(not b.model.Receive(a.packets[1],'Other-Realm'))
    assert(not b.model.Receive(a.packets[1]:gsub(';1000;',';1040;'),'Alice-Realm'))
    assert(not b.model.Receive(a.packets[1]:gsub(';12000;',';60000;'),'Alice-Realm'))
    assert(not a.model.Share(1), 'retry pacing gate')
    assert(not b.model.Receive(a.packets[1]:gsub('1000%-7','9999-7'),'Alice-Realm'))
    assert(not b.model.Receive(a.packets[1]:gsub('Player%-1%-A','Player-1-C'),'Alice-Realm'))
    assert(b.model.Receive(a.packets[1],'Alice-Realm'));assert(not b.model.Pair(1))
    assert(not b.model.Receive(a.packets[3],'Alice-Realm'))
    assert(not b.model.Receive(a.packets[2]:gsub('1000%-7','1000-8'),'Alice-Realm'))
    for i=2,#a.packets do assert(b.model.Receive(a.packets[i],'Alice-Realm')) end
    local p=assert(b.model.Pair(1));assert(#p.rows==256 and p.rows[256].id==845 and p.peerCountdown==3 and p.localCountdown==2)
    assert(not p.rows[1].name and not p.rows[1].guid and not p.rows[1].target)
    p.rows[1].id=0;assert(b.model.Pair(1).rows[1].id==590)
    assert(not b.model.Receive(a.packets[2],'Alice-Realm'))
    assert(b.model.Share(1));b.drain();for _,msg in ipairs(b.packets)do assert(a.model.Receive(msg,'Bob-Realm'))end
    assert(#a.model.Pair(1).rows==40)
    b.available=false;assert(not b.model.Pair(1) and not b.model.Share(1));b.available=true
    b.rev=2;assert(not b.model.Pair(1));b.rev=1
    b.model.Combat();assert(not b.model.Pair(1))
    a.now=281;assert(not a.model.Pair(1))
end
local a,b=pair();assert(a.model.Share(1));a.available=false;a.drain();assert(#a.packets==1)
assert(b.model.Receive(a.packets[1],'Alice-Realm'));assert(not b.model.Receive('R;1000-7;1;0,1,99,1','Alice-Realm'));assert(not b.model.Pair(1))
local c=fixture('Player-1-A','Player-1-B','Alice-Realm','Bob-Realm')
assert(c.begin(3,'Player-1-C'));c.finish('won',1);assert(not c.model.Share(1))
assert(not c.model.Begin({kind='standard',duelMode='showdown'}))
assert(not c.model.Begin({kind='standard',duelMode='tournament'}))
assert(not c.model.Begin({kind='death_duel'}))
print('Dual Review: PASS (both clients, explicit sharing, exact peer, duel matching, 256 rows, pacing, invalid packet, incomplete receive, combat, expiry and revision isolation)')

-- Actual automatic recorder, Settings save, DualReview and shared transport
-- on isolated mocked client instances. No live WoW or real saved data.
local root='addon/DuelsReimagined/Core/'
for _,client in ipairs({'retail','forever'}) do
    local now,packets,frames,timers=100,{},{},{}
    local state={scope='LOCAL',state='idle'}
    local listeners={}
    local me={guid='Player-1-A',display=client=='retail' and 'Alice-Realm' or 'Alice Realm'}
    local peer={guid='Player-1-B',display=client=='retail' and 'Bob-Realm' or 'Bob Realm'}
    GetTime=function()return now end
    GetServerTime=function()return 1000+math.floor(now) end
    InCombatLockdown=function()return false end
    IsInInstance=function()return false,'none' end
    IsTrialAccount=function()return false end
    IsVeteranTrialAccount=function()return false end
    issecretvalue=nil;canaccessvalue=nil;C_RestrictedActions=nil;Enum=nil
    _G.DuelsReimaginedDB={};_G.DuelsReimaginedCharacterPreferences={}
    CreateFrame=function()
        local f={events={}}
        function f:RegisterEvent(e)self.events[e]=true end
        function f:RegisterUnitEvent(e,u)assert(u=='player');self.events[e]=true end
        function f:UnregisterEvent(e)self.events[e]=nil end
        function f:UnregisterAllEvents()self.events={}end
        function f:SetScript(k,fn)self[k]=fn end
        frames[#frames+1]=f;return f
    end
    C_Timer={NewTimer=function(_,fn)local t={fn=fn,Cancel=function(self)self.cancelled=true end};timers[#timers+1]=t;return t end}
    C_ChatInfo={RegisterAddonMessagePrefix=function()return 0 end,
        SendAddonMessage=function(prefix,payload,channel,route)
            assert(prefix=='DuelsReimagined' and channel=='WHISPER' and route==peer.display and payload:sub(1,3)=='J2|')
            packets[#packets+1]=payload;return 0
        end}
    C_Spell={GetSpellInfo=function()return {name='Spell',iconID=1}end}
    UnitHealth=function()return 50 end;UnitHealthMax=function()return 100 end
    local n={Client={Kind=function()return client end,IsSupported=function()return true end,IsRetail=function()return client=='retail'end},
        Group={ReadPlayerIdentity=function(unit)local p=unit=='player' and me or peer;return {guid=p.guid,fullName=p.display} end},
        OpponentDiscovery={NormalizeSender=function(name)return type(name)=='string' and name:lower() or nil end},
        DuelDetection={GetSnapshot=function()return state end,Subscribe=function(fn)listeners[fn]=true;return function()listeners[fn]=nil end end}}
    local function Load(file)assert(loadfile(root..file..'.lua'))('DR',n)end
    local function Fire(event,...)
        for _,f in ipairs(frames)do if f.events[event] and f.OnEvent then f.OnEvent(f,event,...)end end
    end
    local function Publish(s)state=s;for fn in pairs(listeners)do fn(s)end end
    Load('RuntimeSafety');Load('Settings');Load('CombatRecorder');Load('Communication');Load('DualReview')
    Fire('ADDON_LOADED','DR');Fire('PLAYER_LOGIN')
    local R,D,S=n.CombatRecorder,n.DualReview,n.Settings
    assert(R.GetResources().automaticSubscriptions==1 and not D.CanCommunicate() and not D.CanShare(1))
    local duel={id=1,kind='standard',duelMode='unranked',countdown=3,player=me,opponent=peer}
    Publish({scope='LOCAL',state='accepted',active=duel})
    assert(R.IsActive() and not D.CanCommunicate())
    now=101;Fire('UNIT_SPELLCAST_SUCCEEDED','player','private-cast-guid',589)
    now=112;Publish({scope='LOCAL',state='finishing',active=duel})
    Publish({scope='LOCAL',state='idle',last={id=1,opponent=peer,outcome='won',
        finishObserved=true,resultObserved=true,outcomeObserved=true,conflict=false}})
    local record,revision=S.GetAcademyReview()
    assert(record and record.scope=='LOCAL' and #record.rows==1 and revision==1 and not R.IsActive())
    assert(not record.player and not record.opponent and not record.rows[1].guid)
    assert(D.CanShare(revision) and not D.CanShare(revision+1) and #packets==0)
    assert(S.SaveAcademyReviewNote(revision,'never transmit this note'))
    assert(not n.Communication.Send('J1','legacy','WHISPER',peer.display))
    assert(D.Share(revision))
    for _,timer in ipairs(timers)do if not timer.cancelled then timer.fn()end end
    assert(#packets==2 and packets[1]:find('J2|H;',1,true)==1 and packets[2]:find('J2|R;',1,true)==1)
    assert(not table.concat(packets):find('never transmit',1,true) and not table.concat(packets):find('private-cast-guid',1,true))
    -- New combat closes only exchange; saved personal recording remains.
    Fire('PLAYER_REGEN_DISABLED')
    assert(not D.CanCommunicate() and not D.GetPair(revision) and S.GetAcademyReview())
    local _,latest=S.GetAcademyReview();assert(latest==revision)
    print('Dual Review automatic recorder bridge: PASS '..client)
end

-- Timer callbacks are one-shot and belong to exactly one transfer.
do
    local f=pair()
    assert(f.model.Share(1) and #f.packets==1)
    local first=f.timers[1]
    first.fn();local count=#f.packets;local nextTimer=f.timers[2]
    first.fn();assert(#f.packets==count and #f.timers==2)
    assert(f.model.GetDiagnosticResources().timers==1)
    f.model.Stop()
    assert(nextTimer.cancelled and f.model.GetDiagnosticResources().sessions==0)
    assert(f.begin(3) and f.finish('won',256) and f.model.Share(1))
    count=#f.packets
    nextTimer.fn();assert(#f.packets==count and f.model.GetDiagnosticResources().timers==1)
    f.drain()
    assert(f.model.GetDiagnosticResources().timers==0 and not f.model.GetDiagnosticResources().sending)
    f.now=f.now+180
    assert(not f.model.CanShare(1) and f.model.GetDiagnosticResources().sessions==0)
end
print('Dual Review one-shot transfer ownership and expiry: PASS')
