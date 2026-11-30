-- Two independent private-profile peers with a queued mock transport.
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
assert(loadfile("addon/DuelsReimagined/Core/PublicProfile.lua"))("DuelsReimagined",ns)
assert(not ns.PublicProfile.CanCommunicate(),"live default is disabled")
assert(not ns.PublicProfile.IsSharingEnabled(),"missing Settings must fail closed")
local preference=false
ns.Settings={Get=function(key)assert(key=="shareDuelistProfile");return preference end}
assert(not ns.PublicProfile.IsSharingEnabled())
preference="true";assert(not ns.PublicProfile.IsSharingEnabled())
preference=true;assert(ns.PublicProfile.IsSharingEnabled())
assert(not ns.PublicProfile.CanCommunicate(),"opt-in alone must not enable private sessions")
preference=false
for _,client in ipairs({"retail","forever"}) do
    local now=100
    local a={guid="Player-1-AAA",fullName="Alpha-Realm"}
    local b={guid="Player-1-BBB",fullName="Beta-Realm"}
    local c={guid="Player-1-CCC",fullName="Other-Realm"}
    local targetA,targetB=b,a
    local available=true
    local sharingA,sharingB=false,false
    local reads=0
    local inbox={}
    local function New(me,target,prefix,model)
        return ns.PublicProfile.NewSimulated({
            kind=client,prefix=prefix,now=function()return now end,home=function()return "Realm"end,
            identity=function(unit)return unit=="player" and me or target() end,
            normalize=function(name)return name:lower()end,
            available=function()return available end,
            canShare=function()if me==a then return sharingA end;return sharingB end,
            read=function()reads=reads+1;return model end,
            send=function(body,route)inbox[#inbox+1]={body=body,sender=me.fullName,route=route};return true end,
        })
    end
    local A=New(a,function()return targetA end,"a",{background="faction",border="bronze",effect="none",pins={}})
    local B=New(b,function()return targetB end,"b",{title="first",background="bronze",border="bronze",effect="none",pins={"first","seasoned","challenger"}})
    local function Take()return assert(table.remove(inbox,1))end
    assert(not A.Request() and not A.CanRequest(b.guid) and not A.RequestFor(b.guid) and #inbox==0)
    assert(A.Start() and A.CanRequest(b.guid) and not A.CanRequest(c.guid))
    assert(not A.RequestFor(c.guid) and #inbox==0)
    assert(A.RequestFor(b.guid) and A.RequestFor(b.guid) and #inbox==1,"repeat clicks share one request")
    assert(A.Snapshot().waitRemaining==8 and A.Snapshot().peer.guid==b.guid)
    local q=Take()
    B.Receive(q.body,q.sender)
    assert(#inbox==0 and reads==0,"disabled peer must not respond")
    now=109;assert(A.Snapshot().state=="no_reply")
    assert(B.Start() and A.Request())
    q=Take()
    B.Receive(q.body,c.fullName);assert(#inbox==0)
    B.Receive(q.body:gsub("Player%-1%-AAA","Player-1-CCC"),q.sender);assert(#inbox==0)
    B.Receive(q.body,q.sender);assert(#inbox==0 and reads==0,"private peer cannot disclose or read data")
    sharingB="true";B.Receive(q.body,q.sender);assert(#inbox==0 and reads==0,"invalid consent fails closed")
    sharingB=true
    B.Receive(q.body,q.sender)
    assert(#inbox==1 and reads==1)
    B.Receive(q.body,q.sender);assert(#inbox==1 and reads==1,"reply throttle")
    local reply=Take()
    A.Receive(reply.body,c.fullName);assert(A.Snapshot().state=="checking")
    A.Receive(reply.body:gsub("|a%-2|","|wrong|"),reply.sender);assert(A.Snapshot().state=="checking")
    A.Receive(reply.body:gsub("|first|seasoned|challenger$","|first|first|challenger"),reply.sender)
    assert(A.Snapshot().state=="checking","duplicate pins rejected")
    A.Receive(reply.body:gsub("|bronze|bronze|","|unknown|bronze|"),reply.sender)
    assert(A.Snapshot().state=="checking","unknown cosmetic rejected")
    A.Receive(reply.body.."|extra",reply.sender);assert(A.Snapshot().state=="checking")
    A.Receive(reply.body,reply.sender)
    local s=A.Snapshot()
    assert(s.state=="received" and s.profile.scope=="PRIVATE_TEST" and s.profile.source=="PEER_REPORTED")
    assert(sharingA==false,"receiving a profile never requires sharing one's own")
    assert(s.profile.appearance.title=="first" and #s.profile.appearance.pins==3)
    assert(s.profile.appearance.background=="bronze" and s.profile.rating==nil and s.profile.history==nil)
    assert(s.remaining==60 and A.ResourceCounts().receipts==1 and A.ResourceCounts().pending==0)
    local archive=A.Cached(b.guid)
    assert(archive.cached and archive.remaining==300 and archive.age==0)
    assert(A.ResourceCounts().cached==1 and not A.HasCached(c.guid) and not A.Cached(c.guid))
    archive.profile.appearance.pins[1]="tampered";assert(A.Cached(b.guid).profile.appearance.pins[1]=="first")
    local beforeLookup=#inbox
    assert(A.HasReceipt(b.guid) and not A.HasReceipt(a.guid) and not A.HasReceipt(c.guid))
    assert(A.RequestFor(b.guid) and #inbox==beforeLookup,"fresh receipt suppresses another request")
    assert(not A.HasReceipt(nil) and #inbox==beforeLookup,"receipt lookup must never send")
    s.profile.appearance.pins[1]="tampered";assert(A.Snapshot().profile.appearance.pins[1]=="first")
    A.Receive(reply.body,reply.sender);assert(A.Snapshot().state=="received")
    now=170;assert(not A.HasReceipt(b.guid) and A.Snapshot().state=="expired" and not A.Snapshot().profile)
    assert(A.HasCached(b.guid) and A.Cached(b.guid).remaining==239,"cache lifetime not extended by reads")
    assert(A.Request());q=Take()
    local beforeReads=reads
    sharingB=false
    B.Receive(q.body,q.sender);assert(#inbox==0 and reads==beforeReads,"revocation immediately prevents future replies")
    sharingB=true
    B.Receive(q.body,q.sender);reply=Take()
    now=179;A.Receive(reply.body,reply.sender);assert(A.Snapshot().state=="no_reply","late response rejected")
    targetA=c;assert(not A.CanCommunicate() and not A.Snapshot().enabled)
    assert(A.HasCached(b.guid) and not A.CanRequest(b.guid),"target loss preserves display only")
    A.EndTargetSession();assert(A.Cached().profile.peer.guid==b.guid and #inbox==0)
    now=409;assert(not A.HasCached(b.guid) and not A.Cached() and A.ResourceCounts().cached==0,"cache expires from original receipt")
    targetA=b;assert(A.Start());available=false;assert(not A.CanCommunicate())
    available=true;assert(A.Start());now=780;assert(not A.CanCommunicate(),"session expiry")
    assert(A.Start());A.Stop();assert(not A.CanCommunicate() and not A.Cached())
    -- A fresh session may populate exactly one cache. Explicit stop erases
    -- it even when the recipient never opens a profile.
    assert(A.Start() and B.Start() and A.RequestFor(b.guid));q=Take()
    B.Receive(q.body,q.sender);reply=Take();A.Receive(reply.body,reply.sender)
    assert(A.HasCached(b.guid));A.Stop();assert(not A.HasCached(b.guid) and A.ResourceCounts().cached==0)
    print("Private profile cache mock: PASS "..client)
    print("Private profile protocol mock: PASS "..client)
end
assert(not ns.PublicProfile.Snapshot().enabled)
