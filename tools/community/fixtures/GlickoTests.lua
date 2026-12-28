-- Offline only. Compare the shipped replay against independent RP01/RP04 vectors.
local ns,Profile,Equal=...
local R,S,C=ns.RatingEngine,ns.SeasonRules,ns.ResultConfirmation
local function Up(fn,key)
    for i=1,100 do
        local name,v=debug.getupvalue(fn,i)
        if name==key then return v end
    end
    error(key)
end
local replay=Up(R.ReplaySimulated,"Replay")
local step=Up(replay,"GlickoStep")
local contribution,posterior=Up(step,"Contribution"),Up(step,"Posterior")
local seed=Up(replay,"Seed")
local inflate=Up(step,"Inflate")
local info,score=0,0
for _,v in ipairs({{900,30,1},{1050,100,0},{1200,300,0}}) do
    local i,s=contribution(1000,v[1],v[2],v[3],1)
    info,score=info+i,score+s
end
local skill,rd=posterior(1000,200,info,score)
assert(skill==964.106 and rd==151.399)
assert(inflate({rd=250,lastRated=1},604801)==math.sqrt(250^2+35^2))
assert(inflate({rd=250,lastRated=1},604800*100+1)==350)
for _,gap in ipairs({-6000,-400,0,400,6000}) do
    local i,s,e=contribution(gap,0,50,1,1)
    assert(e>=0 and e<=1 and i>=0 and s>=0)
    local x,d=posterior(4000,50,i,s)
    assert(x==4000 and d==50)
    assert(posterior(-2000,350,i,-s)==-2000)
end
assert(S.GlickoRating(1600,190,20,2,0)==2599)
assert(S.GlickoRating(1600,190,20,3,0)==2999)
assert(S.GlickoRating(1600,190.001,20,3,0)==2599)
assert(S.GlickoRating(1600,155,48,0,0)==2999)
assert(S.GlickoRating(1600,155.001,48,0,0)==2599)
assert(S.GlickoRating(1600,120,60,0,39)==2999)
assert(S.GlickoRating(1600,120.001,60,0,40)==2999)
assert(S.GlickoRating(1600,120,60,0,40)==3400)
assert(S.Rank(2599,20,3).label=="Duelist I" and S.Rank(2999,20,3).label=="Master I")
assert(S.Rank(3000,20,3).label=="Grandmaster" and not S.Rank(3400,60,2).provisional and S.Rank(3400,60,0).provisional)
local epoch,day=100000,86400
local me="Player-1-A"
for _,n in ipairs({0,8192}) do
    Profile("Glicko math only / "..n.." pairs",function()
        local r,d=1000,250
        for i=1,n do
            local a,b=contribution(r,1000,250,i%2,1)
            local c,e=contribution(1000,r,d,1-i%2,1)
            r,d=posterior(r,d,a,b)
            posterior(1000,250,c,e)
        end
        assert(d>=50 and d<=250)
    end)
end
for _,client in ipairs({"forever","retail"}) do
    local key=client..":EU:"..(client=="retail" and "retail" or "pvp")..":Alliance"
    local prefix=ns.CompetitiveScope.TokenPrefix(key,client)
    local function Node() return assert(ns.LeaderboardSync.OpenSeasonPeer(client,epoch,nil,key)) end
    local function Claim(n,peer,time,loss,version)
        version=version or "4"
        local marker=prefix..(version=="2" and "r" or "g1r")
        local session=marker.."1-"..n.."-1:"..marker.."2-"..n.."-1"
        local a=table.concat({version,client,session,me,peer,loss and "lost" or "won",n,time},"|")
        local b=table.concat({version,client,session,peer,me,loss and "won" or "lost",n,time},"|")
        local decode=version=="3" and C.DecodePracticeStatements or C.DecodePeerStatements
        assert(#a<=237 and #b<=237)
        return assert(decode(client,a,b))
    end
    local function Add(x,r) assert(x.Observe(r,r.time1,r.time2)) end
    local function At(x,t) return assert(x.ReplaySeasonPeer({epoch=epoch,asOf=t or epoch+1000})) end
    local rival="Player-2-B"
    local first=Claim(1,rival,epoch)
    -- Offer, acknowledgement and final confirmation using the same scoped
    -- run token structure the live detector passes to the agreement owner.
    local function Agree(mode,runA,runB)
        local packets={}
        local function Start(id,other,direction,run)
            local d=ns.PeerAgreement.NewPeer(client,prefix.."g1r"..run,
                function()return 1 end,function()return true end,
                function(body)assert(#body<=220);packets[#packets+1]=body;return true end,key)
            assert(d.Begin({state="challenge",me=id,peer=other,direction=direction,kind="standard"},
                {state="compatible",protocol="1",guid=other,key=other,expiresAt=20},true,mode))
            return d
        end
        local a=Start(me,rival,"outgoing",runA)
        local b=Start(rival,me,"incoming",runB)
        b.Receive(packets[1],me);a.Receive(packets[2],rival);b.Receive(packets[3],me)
        a.Freeze(rival,true);b.Freeze(me,true)
        assert(Equal(a.Snapshot(),b.Snapshot()))
        return a.Snapshot()
    end
    assert(Agree("R","1-1","2-1").session==first.session)
    assert(C.IsCurrentRankedSession(Agree("R","2147483647-999999","2147483647-999999").session))
    local practice=Agree("P","1-1","2-1")
    assert(practice.practice and not practice.candidate and not practice.session)
    local descriptor=ns.CompetitiveIntegrity.ScopedSeasonDescriptor(client,epoch,key)
    assert(descriptor:find("|"..S.GLICKO_ID.."|",1,true))
    assert(not descriptor:find("|"..S.BALANCED_ID.."|",1,true))
    assert(C.IsCurrentRankedSession(first.session))
    assert(not C.DecodePeerStatements(client,first.statement1:gsub("^4","2"),first.statement2:gsub("^4","2")))
    assert(not C.DecodePeerStatements(client,first.statement1,first.statement2:gsub("^4","3")))
    assert(not C.DecodePeerStatements(client,first.statement1:gsub("g1r","g2r"),first.statement2:gsub("g1r","g2r")))
    assert(not C.DecodePeerStatements(client,first.statement1:gsub("g1r","r",1),first.statement2:gsub("g1r","r",1)))
    local x,y=Node(),Node()
    assert(Profile(client.." / 0 Glicko full replay",function()return At(x)end).matched==0)
    Add(x,first)
    local one=At(x)
    assert(one.rule==S.GLICKO_ID and one.players[me].skillRating==1106.941 and one.players[me].rd==217.784)
    assert(one.players[rival].skillRating==893.059 and one.players[rival].rd==217.784)
    assert(one.players[me].rank.provisional and not one.players[me].peakRating)
    assert(At(x,epoch+80*day).players[me].rd==217.784)
    for i=2,18 do Add(i%2==0 and x or y,Claim(i,"Player-3-"..i,epoch+i-1)) end
    assert(y.MergeSaved(x.Save()) and x.MergeSaved(y.Save()))
    assert(Equal(x.DeltaSummary(),y.DeltaSummary()) and Equal(At(x),At(y)))
    local five=At(x,epoch+4).players[me]
    assert(five.rating==2137 and five.skillRating==1284.26 and five.rd==162.262 and five.afterReveal==0)
    local full=At(x).players[me]
    assert(full.rating==2806 and full.afterReveal==52 and full.rd==117.461)
    local reliable=Node()
    for i=1,3 do
        local other="Player-2-"..i
        for j=1,18 do
            local r=Claim(j,"Player-3-"..j,epoch+j)
            local a=r.statement1:gsub("Player%-1%-A",other)
            local b=r.statement2:gsub("Player%-1%-A",other)
            Add(reliable,assert(C.DecodePeerStatements(client,a,b)))
        end
        Add(reliable,Claim(100+i,other,epoch+100+i))
        Add(reliable,Claim(110+i,other,epoch+110+i))
    end
    local upset=At(reliable).players[me]
    assert(upset.reliableCount==3 and upset.credit==24 and upset.afterReveal==4)
    assert(upset.rating<=2999 and upset.rank.name~="Grandmaster")
    local delayed=Node()
    for i=1,18 do Add(delayed,Claim(i,"Player-3-"..(i%2),epoch+i*day)) end
    assert(At(delayed,epoch+4*day).players[me].rank.provisional)
    assert(not At(delayed,epoch+5*day).players[me].rank.provisional)
    Add(delayed,Claim(19,"Player-3-3",epoch+19*day))
    local reveal=At(delayed,epoch+19*day).players[me]
    assert(not reveal.rank.provisional and reveal.afterReveal==56 and reveal.rating<=2999)
    local receiver=Node()
    local req=ns.SyncProtocol.NewRequester(client,receiver,"rp05")
    local res=ns.SyncProtocol.NewResponder(client,x)
    local t=0
    for i=1,2 do
        local request=assert(req.Begin(me,i,t));assert(#request<=237 and res.Begin(request,rival,rival,t))
        while true do
            local body,peer=res.Next(t);if not body then break end
            assert(peer==rival and #body<=237 and req.Receive(body,me,t));t=t+.5
        end
    end
    assert(Equal(At(receiver),At(x)))
    local loss=Node()
    for i=1,5 do Add(loss,Claim(i,"Player-4-"..i,epoch+i-1,true)) end
    assert(At(loss).players[me].rating==468 and not At(loss).players[me].rank.provisional)
    local repeatNode=Node()
    for i=1,7 do Add(repeatNode,Claim(i,rival,epoch+i)) end
    local seven=At(repeatNode)
    Add(repeatNode,Claim(8,rival,epoch+8))
    assert(Equal(seven.players,At(repeatNode).players) and At(repeatNode).changes[8].weight==0)
    Add(repeatNode,Claim(9,rival,epoch+day+1))
    assert(At(repeatNode,epoch+day+1).changes[9].weight==1)
    local late=Claim(22,"Player-5-Late",epoch)
    Add(y,late);assert(not Equal(At(x),At(y)))
    Add(x,late);assert(Equal(At(x),At(y)) and At(x).changes[1].id==first.id)
    Add(y,Claim(22,"Player-5-Late",epoch,true))
    assert(At(y).disputed==1 and Equal(At(y).players[me],full))
    local boundary=epoch+S.DURATION
    Add(y,Claim(23,rival,boundary))
    local nextSeason=At(y,boundary)
    assert(nextSeason.history[1].players[me].rating==2806 and nextSeason.changes[19].winnerBefore==1903)
    assert(nextSeason.players[me].credit==4 and nextSeason.players[me].afterReveal==0)
    local legacy=Node()
    local exhausted=Node()
    for i=1,7 do Add(exhausted,Claim(i,rival,epoch+i,false,"2")) end
    local beforeUpgrade=At(exhausted)
    Add(exhausted,Claim(8,rival,epoch+8))
    local noCredit=At(exhausted)
    assert(noCredit.changes[8].weight==0 and noCredit.changes[8].gain==0)
    assert(Equal(noCredit.players,beforeUpgrade.players),"capped rematch must not convert prior ratings")
    Add(exhausted,Claim(9,rival,epoch+day+1))
    local recovered=At(exhausted,epoch+day+1)
    assert(recovered.players[me].rd and recovered.players[me].credit==19)
    assert(recovered.changes[9].winnerBefore==beforeUpgrade.players[me].rating)
    Add(legacy,Claim(1,rival,epoch,false,"2"))
    local old=At(legacy)
    assert(old.players[me].rating==1100 and old.players[rival].rating==909)
    Add(legacy,Claim(2,rival,epoch+1))
    local mixed=At(legacy)
    assert(R.ValidRuleOrder(legacy.Save().ledger.entries))
    assert(Equal(mixed.changes[1],old.changes[1]) and mixed.changes[2].winnerBefore==1100)
    assert(mixed.players[me].credit==8 and mixed.players[me].rd)
    local saved=legacy.SaveDiskEvidence(true,false)
    local reopened=assert(ns.LeaderboardSync.OpenCompactSeasonPeer(client,epoch,saved,key,true))
    assert(Equal(mixed,At(reopened)))
    Add(legacy,Claim(3,rival,epoch+2,false,"2"))
    assert(not R.ValidRuleOrder(legacy.Save().ledger.entries))
    local bad,why=legacy.ReplaySeasonPeer({epoch=epoch,asOf=epoch+3})
    assert(not bad and why=="rule_regression")
    local cutoff=epoch+125*day
    local function View(count,mixedAges)
        local v={scope="PRACTICE",cutoff=cutoff,first=first.id,entries={}}
        for i=1,count do
            local t=cutoff-100+i-(mixedAges and i-1<count/2 and 100*day or 0)
            v.entries[i]={record=Claim(i,"Player-6-"..i,t,false,"3")}
        end
        return v
    end
    local function Estimate(a,b)
        local p={id=me,rating=1000,rd=250,credit=0}
        seed(p,{a,b},client,epoch,cutoff,first.id)
        assert(p.credit==0)
        return p.rating
    end
    for n,expected in pairs({[1]=1008.636,[2]=1032.639,[3]=1085.427,[4]=1107.154,[5]=1107.166,[20]=1107.204}) do
        assert(Estimate(View(n),View(n))==expected)
    end
    assert(Estimate(View(20,true),View(20,true))==1073.538)
    assert(Estimate(View(1),nil)==1000 and Estimate(View(1),View(2))==1000)
    local changed=View(1);changed.entries[1].record=Claim(1,"Player-6-1",cutoff-99,true,"3")
    assert(Estimate(View(1),changed)==1000)
    -- Exercise the caller as well as the isolated formula. Real peer replay
    -- has no path from these fixture views to a rating.
    local sim=assert(ns.MatchLedger.OpenSimulated(client))
    local times={}
    local function Insert(i,time)
        local session="a-"..i..":b-"..i
        local r=assert(C.DecodeStatementsSimulated(client,
            table.concat({"1",client,session,me,rival,"won",i},"|"),
            table.concat({"1",client,session,rival,me,"lost",i},"|")))
        assert(sim.Insert(r));times[r.id]=time
        return r.id
    end
    local id=Insert(1,cutoff)
    Insert(2,cutoff+1)
    local a,b=View(1),View(1);a.first=id;b.first=id
    local opts={epoch=epoch,asOf=cutoff+5,practice={[me]={a,b}}}
    local seeded=assert(R.ReplaySimulated(client,sim.Save(),times,S.GLICKO_ID,opts))
    assert(seeded.changes[1].winnerBefore==1035 and seeded.players[me].credit==8)
    assert(seeded.changes[1].winnerAfter==seeded.changes[2].winnerBefore)
    local live=Node()
    local actual=Claim(1,rival,cutoff)
    Add(live,actual);a.first=actual.id;b.first=actual.id
    assert(live.ReplaySeasonPeer(opts).changes[1].winnerBefore==1000)
    assert(not R.ReplayPeer(client,live.Save().ledger,{[actual.id]=cutoff+1},S.GLICKO_ID,opts))
    assert(At(x).players[me].credit==76)
    print("RP05 PASS "..client.." / math, reveal, caps, repeats, late merge, wire, archives, carry and practice limits")
end
