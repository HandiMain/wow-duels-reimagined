-- Two independent public-profile peers with a queued mock transport.
-- No WoW delivery, unlocks, SavedVariables or competitive evidence asserted.
local function noop()end
local known={first=true,seasoned=true,challenger=true}
local cosmetics={background={faction=true,bronze=true},border={bronze=true},effect={none=true}}
local ns={
    Client={Kind=function()return "retail" end},
    Group={ReadPlayerIdentity=noop},
    OpponentDiscovery={NormalizeSender=function(s)return s:lower()end},
    Communication={Subscribe=noop,IsAvailable=function()return false end,Send=noop},
    DuelistTitles={IsKnown=function(id)return known[id]==true end},
    DuelistCollections={IsSupported=function(kind,id)return cosmetics[kind] and cosmetics[kind][id]==true end},
    AchievementShowcase={Validate=function(ids)
        if type(ids)~="table" or #ids>3 then return nil end
        local out,seen={},{}
        for i,id in ipairs(ids) do if not known[id] or seen[id] then return nil end;out[i]=id;seen[id]=true end
        return out
    end},
}
CreateFrame=function()return {RegisterEvent=noop,SetScript=noop} end
GetTime=function()return 100 end
GetServerTime=function()return 200 end
assert(loadfile("addon/DuelsReimagined/Core/SeasonRules.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/PublicProfile.lua"))("DuelsReimagined",ns)
assert(not ns.PublicProfile.CanCommunicate(),"unavailable transport still blocks public sharing")
assert(ns.PublicProfile.IsSharingEnabled==nil,"no player sharing preference remains")
for _,client in ipairs({"retail","forever"}) do
    local now=100
    local a={guid="Player-1-AAA",fullName="Alpha-Realm"}
    local b={guid="Player-1-BBB",fullName="Beta-Realm"}
    local c={guid="Player-1-CCC",fullName="Other-Realm"}
    if client=="forever" then a.fullName="Alpha Dawn";b.fullName="Beta Moon";c.fullName="Other Star" end
    local targetA,targetB=b,a
    local available=true
    local reads=0
    local inbox={}
    local function New(me,target,prefix,model)
        return ns.PublicProfile.NewSimulated({
            kind=client,prefix=prefix,now=function()return now end,home=function()return "Realm"end,
            identity=function(unit)return unit=="player" and me or target() end,
            normalize=function(name)return name:lower()end,
            available=function()return available end,
            read=function()reads=reads+1;return model end,
            send=function(body,route)inbox[#inbox+1]={body=body,sender=me.fullName,route=route};return true end,
        })
    end
    local A=New(a,function()return targetA end,"a",{background="faction",border="bronze",effect="none",pins={}})
    local B=New(b,function()return targetB end,"b",{duelLevel=137,title="first",background="bronze",border="bronze",effect="none",pins={"first","seasoned","challenger"},stats={wins=12,losses=8,unknown=1},details={signedStreak=-2,bestStreak=4,worstStreak=3,averageDuration=72,fastest=18,longest=120,dailyWins=6,dailyDuels=9,rival=4,days=3}})
    local function Take()return assert(table.remove(inbox,1))end
    assert(A.CanRequest(b.guid) and not A.CanRequest(c.guid) and not A.Snapshot().enabled and #inbox==0)
    assert(A.CanCommunicate() and B.CanCommunicate(),"public sharing needs no manual session or opt-in")
    assert(not A.RequestFor(c.guid) and #inbox==0)
    assert(A.RequestFor(b.guid) and A.RequestFor(b.guid) and #inbox==1,"repeat clicks share one request")
    assert(A.Snapshot().waitRemaining==8 and A.Snapshot().peer.guid==b.guid)
    targetA=c
    local sent,why=A.RequestFor(c.guid)
    assert(not sent and why=="Please wait before sending again." and #inbox==1)
    assert(A.Snapshot().peer.guid==b.guid and A.ResourceCounts().pending==1,"cooldown cannot discard another pending request")
    targetA=b
    local q=Take()
    -- Drop the first request to exercise timeout, then answer without mutual targeting.
    targetB=c
    now=109;assert(A.Snapshot().state=="no_reply")
    assert(A.RequestFor(b.guid))
    q=Take()
    targetB=a
    B.Receive(q.body,c.fullName);assert(#inbox==0)
    B.Receive(q.body:gsub("Player%-1%-AAA","Player-1-CCC"),q.sender);assert(#inbox==0)
    assert(reads==0,"invalid sender cannot read data")
    targetB=c
    B.Receive(q.body,q.sender)
    assert(#inbox==1 and reads==1,"public response does not need mutual targeting")
    targetA=c
    B.Receive(q.body,q.sender);assert(#inbox==1 and reads==1,"reply throttle")
    assert(not A.RequestFor(c.guid) and #inbox==1,"rapid switch preserves the first valid answer")
    local reply=Take()
    A.Receive(reply.body,c.fullName);assert(A.Snapshot().state=="checking")
    local badNonce,n=reply.body:gsub("^A|[^|]+|","A|wrong|",1)
    assert(n==1 and badNonce~=reply.body,"nonce mutation must actually change the packet")
    A.Receive(badNonce,reply.sender);assert(A.Snapshot().state=="checking")
    A.Receive(reply.body:gsub("|first|seasoned|challenger|","|first|first|challenger|"),reply.sender)
    assert(A.Snapshot().state=="checking","duplicate pins rejected")
    A.Receive(reply.body:gsub("|bronze|bronze|","|unknown|bronze|"),reply.sender)
    assert(A.Snapshot().state=="checking","unknown cosmetic rejected")
    A.Receive(reply.body:gsub("|12,8,1|","|8192,1,1|"),reply.sender);assert(A.Snapshot().state=="checking","aggregate bounds")
    assert(#reply.body<=237 and reply.body:match("|D137$"))
    for _,bad in ipairs({"D0","D-1","D100000000","D1.2","D1|D2"}) do
        A.Receive(reply.body:gsub("D137$",bad),reply.sender)
        assert(A.Snapshot().state=="checking")
    end
    A.Receive(reply.body.."|extra",reply.sender);assert(A.Snapshot().state=="checking")
    A.Receive(reply.body:gsub("|%-2,4,3,72,18,120,6,9,4,3|D137$","|9000,4,3,72,18,120,6,9,4,3|D137"),reply.sender)
    assert(A.Snapshot().state=="checking","extended aggregate bounds")
    A.Receive(reply.body,reply.sender)
    local s=A.Snapshot()
    assert(s.profile.duelLevel==137 and s.profile.totalXP==nil)
    assert(s.state=="received" and s.profile.scope=="PUBLIC_PROFILE" and s.profile.source=="PEER_REPORTED")
    assert(not B.Snapshot().enabled,"responding does not start a viewing session")
    assert(s.profile.appearance.title=="first" and #s.profile.appearance.pins==3)
    assert(s.profile.appearance.background=="bronze" and s.profile.rating==nil and not s.profile.unranked and s.profile.history==nil)
    assert(s.profile.stats.wins==12 and s.profile.stats.losses==8 and s.profile.stats.total==21 and s.profile.stats.winRate==.6)
    assert(s.profile.stats.details and s.profile.stats.details.signedStreak==-2 and s.profile.stats.details.fastest==18 and s.profile.stats.details.days==3)
    assert(s.remaining==60 and A.ResourceCounts().receipts==1 and A.ResourceCounts().pending==0)
    local archive=A.Cached(b.guid)
    assert(archive.cached and archive.remaining==300 and archive.age==0)
    assert(A.ResourceCounts().cached==1 and not A.HasCached(c.guid) and not A.Cached(c.guid))
    archive.profile.appearance.pins[1]="tampered";assert(A.Cached(b.guid).profile.appearance.pins[1]=="first")
    local beforeLookup=#inbox
    assert(A.HasReceipt(b.guid) and not A.HasReceipt(a.guid) and not A.HasReceipt(c.guid))
    assert(A.RequestFor(b.guid,b) and #inbox==beforeLookup,"fresh receipt suppresses another request")
    assert(not A.HasReceipt(nil) and #inbox==beforeLookup,"receipt lookup must never send")
    s.profile.appearance.pins[1]="tampered";assert(A.Snapshot().profile.appearance.pins[1]=="first")
    A.Receive(reply.body,reply.sender);assert(A.Snapshot().state=="received")
    now=170;assert(not A.HasReceipt(b.guid) and A.Snapshot().state=="expired" and not A.Snapshot().profile)
    assert(A.HasCached(b.guid) and A.Cached(b.guid).remaining==239,"cache lifetime not extended by reads")
    assert(A.RequestFor(b.guid,b));q=Take()
    local beforeReads=reads
    targetB=c
    B.Receive(q.body,q.sender);assert(#inbox==1 and reads==beforeReads+1,"known address works without either target")
    reply=Take()
    now=179;A.Receive(reply.body,reply.sender);assert(A.Snapshot().state=="no_reply","late response rejected")
    targetA=c;assert(A.CanCommunicate() and A.Snapshot().enabled)
    assert(A.HasCached(b.guid) and A.CanRequest(b.guid,b) and not A.CanRequest(b.guid),"historical address required when target differs")
    A.EndTargetSession();assert(A.Cached().profile.peer.guid==b.guid and #inbox==0)
    now=409;assert(not A.HasCached(b.guid) and not A.Cached() and A.ResourceCounts().cached==0,"cache expires from original receipt")
    targetA=b;assert(A.RequestFor(b.guid));Take()
    available=false;assert(not A.CanCommunicate() and not A.CanRequest(b.guid))
    available=true;now=now+3;assert(A.RequestFor(b.guid));Take()
    now=now+599;assert(A.Snapshot().enabled,"session before deadline")
    now=now+1;assert(not A.Snapshot().enabled and A.CanCommunicate(),"viewing session expires without disabling public sharing")
    A.Stop();assert(not A.Snapshot().enabled and not A.Cached())
    -- A single click can populate exactly one cache without any manual
    -- session setup by the responder. Explicit stop erases the cache.
    assert(A.RequestFor(b.guid));q=Take()
    targetB=c;B.Receive(q.body,q.sender);reply=Take()
    A.Receive(reply.body:gsub("|12,8,1|.*$",""),reply.sender)
    assert(A.Snapshot().profile and not A.Snapshot().profile.stats and not A.Snapshot().profile.duelLevel,"legacy appearance-only reply remains valid")
    assert(A.HasCached(b.guid));A.Stop();assert(not A.HasCached(b.guid) and A.ResourceCounts().cached==0)
    if client=="retail" then
        targetA={guid=b.guid,fullName="Beta"}
        assert(not A.CanRequest(b.guid),"never infer a missing target realm from the viewer")
        assert(A.CanRequest(b.guid,b),"an independently confirmed address remains usable")
    end
    now=1000;available=true;inbox={};targetA=b;targetB=a
    local reader=New(a,function()return b end,"reader",{})
    local writer=New(b,function()return a end,"writer",{background="faction",border="bronze",effect="none",pins={},
        stats={wins=16000,losses=16000,unknown=768},details={bestStreak=12000}})
    assert(reader.RequestFor(b.guid))
    local ask=Take();writer.Receive(ask.body,ask.sender)
    local answer=Take()
    reader.Receive(answer.body:gsub("H16000,16000,768","H16000,16000,769"),answer.sender)
    assert(reader.Snapshot().state=="checking")
    reader.Receive(answer.body,answer.sender)
    local stats=assert(reader.Snapshot().profile.stats)
    assert(stats.total==32768 and stats.details.bestStreak==12000)
    print("Public profile cache mock: PASS "..client)
    print("Public profile protocol mock: PASS "..client)
end
assert(not ns.PublicProfile.Snapshot().enabled)

-- The temporary visual rehearsal passes the actual packet validators and
-- neither touches the live owner nor mutates its supplied appearance.
for _,kind in ipairs({"retail","forever"}) do
    local person={guid="Player-7-ABCD",fullName=kind=="retail" and "Example-Realm" or "Example Player"}
    local model={title="first",background="bronze",border="bronze",effect="none",pins={"first"},stats={wins=1,losses=0,unknown=0}}
    local snapshot=assert(ns.PublicProfile.NewInspectionPreview(person,model,kind,"Realm"))
    assert(snapshot.profile.peer.guid==person.guid and snapshot.profile.appearance.pins[1]=="first")
    assert(snapshot.profile.stats.wins==12 and snapshot.profile.stats.total==21 and snapshot.profile.stats.details.fastest==18)
    assert(snapshot.profile.rating and snapshot.profile.rating.rating==1745 and snapshot.profile.rating.peak==1810)
    assert(snapshot.profile.rating.season==1 and snapshot.profile.rating.placed==1 and snapshot.profile.history==nil and model.stats.wins==1)
    assert(not ns.PublicProfile.Snapshot().enabled and not ns.PublicProfile.HasCached(person.guid))
    model.rating={season=1,rating=1600,peak=1500,placed=1}
    local invalid=assert(ns.PublicProfile.NewInspectionPreview(person,model,kind,"Realm"))
    assert(invalid.profile.rating==nil,"invalid rating cannot be serialized")
    model.background="invalid"
    assert(not ns.PublicProfile.NewInspectionPreview(person,model,kind,"Realm"))
end
print("Inspection preview isolated protocol mock: PASS")

-- Integration across the shipped transport, identity reader, discovery
-- normalization, catalogue and profile owner. Blizzard APIs remain mocked;
-- fixture history is not a real observation and never enters SavedVariables.
local root="addon/DuelsReimagined/Core/"
for _,client in ipairs({"retail","forever"}) do
    local now,active=100,1
    local inbox,frames={},{{},{}}
    local locked,combat=false,false
    local targetVisible={true,false}
    local secret={}
    local people={{name="Alpha",second=client=="forever" and "Dawn" or "Home",guid="Player-1234-ABCDEF01"},
        {name="Beta",second=client=="forever" and "Moon" or "Other",guid="Player-5678-ABCDEF02"}}
    local function Route(i)
        local m=people[i]
        return m.name..(client=="forever" and " " or "-")..m.second
    end
    local function Unit(unit)
        if unit=="player" then return people[active] end
        if unit=="target" and targetVisible[active] then return people[3-active] end
    end
    issecretvalue=function(v)return v==secret end
    GetTime=function()return now end
    GetServerTime=function()return 1790000000+math.floor(now) end
    GetNormalizedRealmName=function()return people[active].second end
    UnitIsPlayer=function(unit)return Unit(unit)~=nil end
    UnitGUID=function(unit)local m=Unit(unit);return m and m.guid end
    UnitName=function(unit)local m=Unit(unit);if m then return m.name,m.second end end
    UnitFullName=UnitName
    InCombatLockdown=function()return combat end
    IsInInstance=function()return false,"none"end
    Enum={SendAddonMessageResult={Success=0},AddOnRestrictionType={Chat=5}}
    C_RestrictedActions={IsAddOnRestrictionActive=function()return locked end}
    CreateFrame=function()
        local f={events={}}
        function f:RegisterEvent(event)self.events[event]=true end
        function f:SetScript(_,fn)self.handler=fn end
        frames[active][#frames[active]+1]=f;return f
    end
    C_ChatInfo={
        RegisterAddonMessagePrefix=function(prefix)assert(prefix=="DuelsReimagined");return 0 end,
        SendAddonMessage=function(prefix,payload,channel,target)
            assert(prefix=="DuelsReimagined" and channel=="WHISPER" and #payload<=240)
            local to=3-active;assert(target==Route(to),"incorrect native whisper route")
            inbox[#inbox+1]={to=to,sender=Route(active),body=payload};return 0
        end,
    }
    local peers,reads,changes={},{0,0},{0,0}
    local simulated={false,false}
    local function Load(n,file)
        assert(loadfile(root..file..".lua"))("DuelsReimagined",n)
    end
    for i=1,2 do
        active=i
        local index=i
        local n={Client={Kind=function()return client end,IsRetail=function()return client=="retail"end,
                IsForever=function()return client=="forever"end,IsSupported=function()return true end},
            DuelDetection={Subscribe=noop},
            Settings={Get=function(key)
                    if key=="shareDuelistProfile" then error("retired sharing preference must not be read") end
                    return true
                end,
                GetCharacterTitle=function()return "first"end,
                GetCharacterCosmetic=function(kind)
                    return ({background="alliance",border="bronze",effect="frostfall",result="classic"})[kind],true
                end,
                GetCharacterShowcase=function()return {"first","begin","double"}end},
            CompetitivePreview={IsActive=function()return simulated[index]end,
                Local=function()
                    reads[index]=reads[index]+1
                    return {scope="LOCAL",client=client,duelLevel={level=index+2,totalXP=12345,levelXP=381,nextLevelXP=1750},recordingDisabled=false,peerReason="disabled",personal={wins=2,losses=0,unknown=0},
                        matches={{id="one",kind="standard",outcome="won",time=1790000000},
                                 {id="two",kind="standard",outcome="won",time=1790000001}}}
                end},
            Diagnostics={Record=function(_,detail)error(detail)end}}
        for _,file in ipairs({"RuntimeSafety","Group","Communication","OpponentDiscovery","Achievements","DuelistTitles","AchievementShowcase","DuelistCollections","PersonalRecords","PublicProfile"}) do Load(n,file)end
        peers[i]=n
        n.PublicProfile.Subscribe(function()changes[index]=changes[index]+1 end)
    end
    local function Fire(i,event,...)
        active=i
        for _,f in ipairs(frames[i]) do if f.events[event] then f.handler(f,event,...) end end
    end
    local function Message(i,body,sender,channel)
        Fire(i,"CHAT_MSG_ADDON","DuelsReimagined",body,channel or "WHISPER",sender)
    end
    local function Deliver()
        local q=assert(table.remove(inbox,1));Message(q.to,q.body,q.sender);return q
    end
    local A,B=peers[1].PublicProfile,peers[2].PublicProfile
    active=1
    local own=assert(A.LocalSummary())
    assert(own.duelLevel==3 and own.scope=="LOCAL" and own.stats.wins==2 and own.stats.losses==0)
    assert(own.levelXP==381 and own.nextLevelXP==1750)
    assert(own.showcase.scope=="LOCAL" and #own.appearance.pins==3)
    assert(own.unranked==true and not own.rating and #inbox==0 and not A.Snapshot().enabled,"self summary identifies known unranked without contacting a peer")
    local original=peers[1].CompetitivePreview.Local
    peers[1].CompetitivePreview.Local=function()
        local data=original()
        data.peerEvidence=true;data.peerReason=nil;data.me=people[1].guid;data.current=1
        data.view={ProfileSummary=function()return {state="observed",rating=1428,rank={provisional=true}} end}
        return data
    end
    local placing=assert(A.LocalSummary())
    assert(placing.unranked==true and not placing.rating,"no rating or peak during Glicko placement")
    peers[1].CompetitivePreview.Local=original
    reads[1]=0
    assert(A.CanRequest(people[2].guid) and not A.Snapshot().enabled and #inbox==0)
    assert(A.RequestFor(people[2].guid));local q=Deliver()
    assert(#inbox==1 and reads[2]==1 and not B.Snapshot().enabled,"nonmutual public response; no viewing session on responder")
    targetVisible[1]=false;Fire(1,"PLAYER_TARGET_CHANGED")
    assert(A.Snapshot().enabled and A.Snapshot().state=="checking","changing target does not cancel pending request")
    local answer=inbox[1]
    local before=changes[1]
    for i=1,20 do
        Message(1,answer.body,"Stranger-Realm")
        Message(1,answer.body,answer.sender,"PARTY")
        Message(1,answer.body,secret)
        Message(1,"V1|"..answer.body:sub(4),answer.sender)
        Message(1,"V2|malformed",answer.sender)
    end
    assert(changes[1]==before and #inbox==1,"unaccepted packets must not invalidate UI")
    Deliver();active=1
    local received=assert(A.Snapshot().profile)
    assert(received.appearance.title=="first" and received.appearance.background=="alliance")
    assert(received.stats.details.dailyWins==2 and received.stats.details.dailyDuels==2 and received.stats.details.days==1)
    assert(received.appearance.effect=="frostfall" and #received.appearance.pins==3)
    assert(not received.levelXP and not received.nextLevelXP and not answer.body:find("381",1,true))
    assert(received.duelLevel==4 and not received.totalXP and not answer.body:find("12345",1,true))
    assert(received.unranked==true and received.rating==nil and received.history==nil and received.stats.wins==2 and received.stats.winRate==1)
    assert(changes[1]==before+1)
    Message(1,answer.body,answer.sender);assert(changes[1]==before+1,"duplicate reply must not repaint")
    Fire(1,"PLAYER_TARGET_CHANGED")
    assert(A.Snapshot().enabled and A.HasCached(people[2].guid))
    before=changes[1]
    for i=1,20 do Message(1,answer.body,answer.sender) end
    assert(changes[1]==before,"disabled transport must not repaint cached view")
    Fire(1,"PLAYER_REGEN_DISABLED");assert(not A.Cached())
    targetVisible[1]=true;active=1;locked=true;assert(not A.RequestFor(people[2].guid) and #inbox==0)
    locked=false;combat=true;assert(not A.RequestFor(people[2].guid));combat=false
    simulated[1]=true;assert(not A.RequestFor(people[2].guid));simulated[1]=false
    -- Reuse the shipped whisper adapters. Neither client targets the other.
    targetVisible[1]=false
    local observed={guid=people[2].guid,fullName=Route(2)}
    local read=peers[2].CompetitivePreview.Local
    local provisional=true
    peers[2].CompetitivePreview.Local=function()
        local data=read()
        data.me=people[2].guid;data.current=2;data.peerEvidence=true;data.peerReason=nil
        data.view={ProfileSummary=function(id,season)
            assert(id==data.me and season==data.current)
            return {rank={provisional=provisional},rating=1661,peakRating=1709}
        end}
        return data
    end
    for _,placingNow in ipairs({true,false}) do
        provisional=placingNow
        now=now+61;active=1
        assert(A.RequestFor(people[2].guid,observed));Deliver()
        local packet=Deliver();active=1
        local shared=assert(A.Snapshot().profile)
        if provisional then
            assert(shared.unranked and not shared.rating and not packet.body:find("1661",1,true))
        else
            assert(shared.rating.season==2 and shared.rating.rating==1661 and shared.rating.peak==1709)
        end
        assert(not packet.body:find("1790000001",1,true) and not shared.history and not shared.matches)
    end
    peers[2].CompetitivePreview.Local=read
    Fire(1,"PLAYER_ENTERING_WORLD");assert(not A.Cached() and not A.Snapshot().enabled)
    targetVisible[1]=true
    now=now+3;assert(A.RequestFor(people[2].guid));assert(#inbox==1);A.Stop()
    assert(not peers[1].Communication.Send("V1","legacy","WHISPER",Route(2)))
    assert(not A.Snapshot().enabled and not A.Cached() and A.GetDiagnosticResources().pending==0)
    assert(_G.DuelsReimaginedCompetitiveDB==nil and _G.DuelsReimaginedCharacterDB==nil)
    print("Public profile shipped adapter mock: PASS "..client.." (actual identity, transport, catalog, privacy, rejected packet silence and cleanup)")
end

-- A thrown transport failure is treated like refusal, not an orphaned request.
do
    local now,fail,calls=100,true,0
    local me={guid="Player-1-AAA",fullName="Alpha-Realm"}
    local peer={guid="Player-1-BBB",fullName="Beta-Realm"}
    local A=ns.PublicProfile.NewSimulated({kind="retail",prefix="safe",now=function()return now end,
        home=function()return "Realm"end,identity=function(unit)return unit=="player" and me or peer end,
        normalize=function(name)return name:lower()end,available=function()return true end,
        send=function()calls=calls+1;if fail then error("transport")end;return true end})
    assert(not A.RequestFor(peer.guid))
    assert(A.Snapshot().state=="refused" and A.ResourceCounts().pending==0 and calls==1)
    fail=false;now=now+10
    assert(A.RequestFor(peer.guid) and A.ResourceCounts().pending==1 and calls==2)
    assert(A.RequestFor(peer.guid) and calls==2)
    A.Stop();assert(A.ResourceCounts().pending==0)
end
print("Public profile refusal and explicit retry isolation: PASS")

-- Shared rank mapping: known unranked, provisional, earned and unknown are distinct.
do
    local P=ns.PublicProfile
    local rank,rating=P.DisplayRank({unranked=true})
    assert(rank and rank.label=="Unranked" and not rating)
    assert(not P.DisplayRank({}) and not P.DisplayRank({rating={season=1,rating=0,peak=0,placed=1},unranked=true}))
    rank,rating=P.DisplayRank({rating={season=1,rating=1600,peak=1700,placed=1}})
    assert(rank.label=="Contender II" and rating==1600)
    rank,rating=P.DisplayRank({rating={season=1,rating=1000,peak=1000,placed=0}})
    assert(rank.label=="Unranked" and rating==nil,"legacy placement numbers stay private")
end
print("Shared profile rank display: PASS (unranked, placed, provisional, missing and malformed)")

-- Backward-negotiated explicit unranked status: a legacy requester never
-- sees the new marker, and unknown or malformed data is never called unranked.
do
    local now,packets=100,{}
    local me={guid="Player-1-BBB",fullName="Beta-Realm"}
    local peer={guid="Player-1-AAA",fullName="Alpha-Realm"}
    local model={background="faction",border="bronze",effect="none",pins={},stats={wins=0,losses=0,unknown=0},unranked=true}
    local B=ns.PublicProfile.NewSimulated({kind="retail",prefix="b",now=function()return now end,home=function()return "Realm"end,
        identity=function(unit)return unit=="player" and me or peer end,normalize=function(name)return name:lower()end,
        available=function()return true end,read=function()return model end,
        send=function(body)packets[#packets+1]=body;return true end})
    local function Request(nonce)
        B.Receive(table.concat({"R",nonce,"retail",peer.guid,me.guid},"|"),peer.fullName)
    end
    Request("s1-e2-r1-old")
    assert(#packets==1 and not packets[1]:match("|U$"))
    now=104;Request("s1-e2-r1-u1-new")
    local tail="|0,0,0|-|U"
    assert(#packets==2,"negotiated request must receive exactly one additional reply")
    assert(#packets[2]<=237,"negotiated reply must respect packet size")
    assert(packets[2]:sub(-#tail)==tail,"explicit zero counts, absent details and unranked marker must be preserved")
    now=108;model.unranked=false;Request("s1-e2-r1-u1-missing")
    assert(#packets==3 and not packets[3]:match("|U$"))
    model.stats={wins=16000,losses=16000,unknown=768}
    now=112;Request("s1-e2-r1-u1-d1-old")
    assert(#packets==4 and not packets[4]:find("16000",1,true))
    now=116;Request("s1-e2-r1-u1-d1-h-new")
    assert(#packets==5 and #packets[5]<=237 and packets[5]:find("|H16000,16000,768",1,true))
    model.stats.unknown=769
    now=120;Request("s1-e2-r1-u1-d1-h-newer")
    assert(#packets==6 and not packets[6]:find("16000",1,true))
end
print("Public profile unranked negotiation: PASS (old request, explicit zero counts, unknown status, packet bound)")

-- Discarding competitive data must also release the opponent lookup.
do
    local handle=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua"))
    local src=handle:read("*a");handle:close()
    src=src:gsub("\r\n","\n")
    local slice=assert(src:match("do\nlocal retainedProfileIndex.-end %-%- retained profile address index"))
    local U,bind=assert((loadstring or load)("local U,d={} local function Data()return d end\n"..slice.."\nreturn U,function(x)d=x end"))()
    local weak=setmetatable({},{__mode="v"})
    local d={client="retail",scope="LOCAL",matches={}}
    for i=1,8192 do d.matches[i]={kind="standard",peer="Player-1-"..i,identity={fullName="Name"..i.."-Realm"}}end
    weak[1]=d;bind(d)
    assert(U.RetainedProfileIdentity("Player-1-1"))
    d=nil;bind(nil)
    collectgarbage("collect");collectgarbage("collect")
    assert(weak[1]==nil,"the address index must release a discarded history")
    print("Profile index cleanup: PASS (8192 matches)")
end

-- Exercise the shipped card lifetime functions without allocating WoW UI
-- or changing the transport TTL. A visible receipt is a single detached view.
do
    local fh=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
    local src=fh:read("*a");fh:close()
    local function Slice(a,b)
        local first=assert(src:find(a,1,true));local last=assert(src:find(b,first+1,true))
        return src:sub(first,last-1)
    end
    local run=assert((loadstring or load)([[
local P=...
local privateCard,privateUnsubscribe,privateExpiry
local privateTournament,privateWaiting,privateCached
local profileId,tournamentCard
local card={shown=false}
local profileTabs={}
local renders=0
local profile={Show=function()end,Render=function()renders=renders+1 end}
local W={CloseChoices=function()end}
local U={RetainedProfileIdentity=function()return false end}
local ns={PublicProfile=P}
local UIParent={GetWidth=function()return 1800 end,GetHeight=function()return 1000 end}
local timers={}
local C_Timer={NewTimer=function(delay,fn)
    local handle={delay=delay,fn=fn}
    function handle:Cancel()self.cancelled=true end
    timers[#timers+1]=handle;return handle
end}
local function EnsureProfileShell()end
function card:IsShown()return self.shown end
function card:Show()self.shown=true end
function card:SetScale()end
function card:Raise()end
]]..Slice("local function ClearPrivateCard()","if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterDeferredUIRoot")..[[
function card:Hide()self.shown=false;ClearPrivateCard()end
]]..Slice("local function ValidReceipt(snapshot,expectedId)","function U.OpenInspectionPreview()")..[[
local peer="Player-1-BBB"
local value={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer={guid=peer},unranked=true}
local snapshot={profile=value,remaining=60,enabled=true,state="received"}
local callback
local owner={Snapshot=function()return snapshot end,Cached=function()end,
    Subscribe=function(fn)callback=fn;return function()callback=nil end end}
assert(ShowPrivate(owner,peer,snapshot,false))
assert(card.heldProfile==value and #timers==0 and callback and renders==1)
snapshot={state="expired",enabled=true}
callback(snapshot)
assert(card:IsShown() and card.heldProfile==value and #timers==0,"receipt expiry must not close open card")
callback({profile={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer={guid="Player-1-CCC"}},remaining=60})
assert(card:IsShown() and card.heldProfile==value,"other receipt cannot retarget held view")
card:Hide();assert(not card.heldProfile and not callback and not privateCard)
snapshot={enabled=true,peer={guid=peer},state="checking",waitRemaining=8}
assert(ShowPrivate(owner,peer,snapshot,true) and #timers==1 and timers[1].delay>8)
snapshot={profile=value,remaining=60,state="received",enabled=true}
callback(snapshot)
assert(timers[1].cancelled and card.heldProfile==value and #timers==1)
timers[1].fn();assert(card:IsShown() and card.heldProfile==value,"stale pending timer must be harmless")
card:Hide();assert(not card.heldProfile and not callback)
]]))
    run(ns.PublicProfile)
end
print("Standalone profile view lifetime: PASS (expiry, unrelated receipt, pending timeout cancellation, close cleanup)")
