local path=(arg and arg[1]) or 'addon/DuelsReimagined/Core/DualReview.lua'
local noop=function()end
local ns={Client={Kind=function()return 'retail'end,IsSupported=function()return true end},Group={},OpponentDiscovery={},DuelDetection={},CombatRecorder={},Settings={},Communication={Subscribe=noop}}
CreateFrame=function()return {RegisterEvent=noop,SetScript=noop}end
assert(loadfile(path))('DR',ns)
local function fixture(me,peer,name,target,client)
    local f={now=100,epoch=1000,rev=1,available=true,packets={},timers={},active=false,snapshot={scope='LOCAL',state='idle'}}
    f.model=ns.DualReview.NewSandbox({now=function()return f.now end,epoch=function()return f.epoch end,revision=function()return f.rev end,
        client=function()return client or 'retail'end,identity=function(unit)return unit=='player' and {guid=me,fullName=name} or {guid=peer,fullName=target} end,
        normalize=function(v)return v and v:lower()end,available=function()return f.available end,snapshot=function()return f.snapshot end,
        active=function()return f.active end,start=function(h)f.hooks=h;f.active=true;return true end,stop=function()f.active=false end,
        send=function(body,to)assert(to==target and #body<=237);f.packets[#f.packets+1]=body;return true end,
        after=function(_,fn)local t={fn=fn,Cancel=function(self)self.cancelled=true end};f.timers[#f.timers+1]=t;return t end})
    function f.begin(cd,other)
        f.snapshot={scope='LOCAL',state='accepted',active={id=7}}
        f.hooks.begin({id=7,countdown=cd or 3,player={guid=me},opponent={guid=other or peer}})
    end
    function f.finish(result,n,elapsed)
        local rows={};for i=1,n do rows[i]={ms=i*30,id=589+i,event=i%2==0 and 'success' or 'interrupted',name='Private name',ref=i} end
        f.snapshot={scope='LOCAL',state='idle',last={id=7,outcomeObserved=true}};f.active=false
        f.hooks.finish({client=client or 'retail',elapsed=elapsed or 12000,outcome=result,rows=rows,restricted=3,omitted=0},true)
    end
    function f.drain()local i=1;while i<=#f.timers do local t=f.timers[i];if not t.cancelled then t.fn()end;i=i+1 end;f.timers={}end
    return f
end
local function pair(client)
    local a=fixture('Player-1-A','Player-1-B','Alice-Realm','Bob-Realm',client)
    local b=fixture('Player-1-B','Player-1-A','Bob-Realm','Alice-Realm',client)
    assert(not a.model.Share());assert(not a.model.Start('bad'));assert(a.model.Start('test123'));assert(b.model.Start('test123'))
    a.begin(3);b.epoch=1001;b.begin(2)
    assert(not a.model.Share() and not a.model.CanCommunicate() and #a.packets==0)
    a.finish('won',256,12000);b.finish('lost',40,11000)
    return a,b
end
for _,client in ipairs({'retail','forever'})do
    local a,b=pair(client)
    assert(a.model.Share());a.drain();assert(#a.packets>1 and #a.packets<=257)
    assert(not b.model.Receive(a.packets[1],'Other-Realm'))
    assert(not b.model.Receive(a.packets[1]:gsub(';1000;',';1040;'),'Alice-Realm'))
    assert(not b.model.Receive(a.packets[1]:gsub(';12000;',';60000;'),'Alice-Realm'))
    assert(not a.model.Share(), 'retry pacing gate')
    assert(not b.model.Receive(a.packets[1]:gsub('test123','wrong123'),'Alice-Realm'))
    assert(not b.model.Receive(a.packets[1]:gsub('Player%-1%-A','Player-1-C'),'Alice-Realm'))
    assert(b.model.Receive(a.packets[1],'Alice-Realm'));assert(not b.model.Pair(1))
    assert(not b.model.Receive(a.packets[3],'Alice-Realm'))
    for i=2,#a.packets do assert(b.model.Receive(a.packets[i],'Alice-Realm')) end
    local p=assert(b.model.Pair(1));assert(#p.rows==256 and p.rows[256].id==845 and p.peerCountdown==3 and p.localCountdown==2)
    assert(not p.rows[1].name and not p.rows[1].guid and not p.rows[1].target)
    p.rows[1].id=0;assert(b.model.Pair(1).rows[1].id==590)
    assert(not b.model.Receive(a.packets[2],'Alice-Realm'))
    assert(b.model.Share());b.drain();for _,msg in ipairs(b.packets)do assert(a.model.Receive(msg,'Bob-Realm'))end
    assert(#a.model.Pair(1).rows==40)
    b.available=false;assert(not b.model.Pair(1) and not b.model.Share());b.available=true
    b.rev=2;assert(not b.model.Pair(1));b.rev=1
    b.model.Combat();assert(not b.model.Pair(1))
    a.now=281;assert(not a.model.Pair(1))
end
local a,b=pair();assert(a.model.Share());a.available=false;a.drain();assert(#a.packets==1)
assert(b.model.Receive(a.packets[1],'Alice-Realm'));assert(not b.model.Receive('R;test123;1;0,1,99,1','Alice-Realm'));assert(not b.model.Pair(1))
local c=fixture('Player-1-A','Player-1-B','Alice-Realm','Bob-Realm');assert(c.model.Start('test123'));c.begin(3,'Player-1-C');c.finish('won',1);assert(not c.model.Share())
print('Dual Review: PASS (both clients, consent, exact peer, duel matching, 256 rows, pacing, invalid packet, incomplete receive, combat, expiry and revision isolation)')
