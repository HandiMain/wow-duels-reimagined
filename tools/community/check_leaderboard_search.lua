-- Offline read-model regression and benchmark only. No live APIs, writes,
-- fake player records, or timing-based PASS gate. Synthetic display rows are
-- not evidence that these players could qualify in a real competitive season.
local root=(arg and arg[1] or "addon/DuelsReimagined").."/Core/"
local ns={}
assert(loadfile(root.."CompetitiveStorage.lua"))("DuelsReimagined",ns)
local factory
for i=1,100 do
    local name,value=debug.getupvalue(ns.CompetitiveStorage.ReadPeerView,i)
    if not name then break end
    if name=="BuildCompetitiveView" then factory=value;break end
end
assert(type(factory)=="function","private production read model unavailable")
local function Copy(v)
    if type(v)~="table" then return v end
    local out={};for k,x in pairs(v) do out[k]=Copy(x) end;return out
end
local function Equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function Dataset(n)
    local players,identities,rows={},{},{}
    for i=1,n do
        local id="Player-1-"..string.format("%05d",i)
        local name="Duelist"..i;local realm="Realm"..(i%8)
        if i%13~=0 then identities[id]={name=name,fullName=name.."-"..realm,realm=realm} end
        local games=10+i%6;local wins=5+i%4
        local p={rating=1000+i%301,rank={label="Duelist"},credit=5,games=games,wins=wins,losses=games-wins,peakRating=1400}
        players[id]=p
        if i%17==0 then p.rank.provisional=true end
        if not p.rank.provisional then
            local row=Copy(p);row.id=id;row.winRate=wins/games;row.identity=Copy(identities[id]);rows[#rows+1]=row
        end
    end
    table.sort(rows,function(a,b) if a.rating~=b.rating then return a.rating>b.rating end;return a.id<b.id end)
    for i,r in ipairs(rows) do r.position=i end
    return players,identities,rows
end
local function Ordered(rows,sort)
    local ordered={};for i,row in ipairs(rows) do ordered[i]=row end
    table.sort(ordered,function(a,b) if a[sort]~=b[sort] then return a[sort]>b[sort] end;return a.position<b.position end)
    return ordered
end
-- Independent legacy linear scan, retaining real rank positions.
local function Legacy(client,season,rows,ordered,offset,limit,query)
    query=query:lower()
    local out={scope="PEER",client=client,season=season,rankEligible=false,completeness="unknown",total=0,knownRanked=#rows,offset=offset,rows={}}
    for _,row in ipairs(ordered) do
        local v=row.identity
        if row.id:lower():find(query,1,true) or (v and
            (v.name:lower():find(query,1,true) or v.fullName:lower():find(query,1,true)
             or (v.realm and v.realm:lower():find(query,1,true)))) then
            out.total=out.total+1
            if out.total>offset and #out.rows<limit then out.rows[#out.rows+1]=Copy(row) end
        end
    end
    return out
end
local function Measure(fn)
    collectgarbage("collect");local start=os.clock()
    for i=1,100 do fn(i%10*20,i) end
    return (os.clock()-start)*10
end
for _,client in ipairs({"forever","retail"}) do
    do
        -- Two readers with different knowledge of the same top player.
        local players,ids=Dataset(6)
        local now,day=1800000000,86400
        local function id(i)return string.format("Player-1-%05d",i) end
        local function change(i,j,age)
            return {winner=id(i),loser=id(j),time=now-age,season=2,weight=4,gain=2,loss=2,winnerAfter=1010,loserAfter=998}
        end
        local changes={change(6,5,30*day),change(4,3,15*day),change(2,1,15*day-1)}
        local replay={season=2,players=players,changes=changes,history={[1]={players=players}}}
        local function reader(me,t)
            return assert(factory(client,id(me),{},replay,t or now,ids,"PEER"))
        end
        local a=reader(4)
        local list=a.Leaderboard(2,0,20,"","rating","active")
        assert(list.total==4 and list.knownRanked==6 and list.rows[1].position==1)
        assert(list.rows[1].daysAgo==15 and list.rows[4].daysAgo==14)
        assert(a.BoardStanding(2,"active").position==1 and a.BoardStanding(2,"all").position==3)
        assert(not reader(6).BoardStanding(2,"active"))
        assert(reader(6,now-1).BoardStanding(2,"active").daysAgo==29)
        assert(a.Leaderboard(1,0,20,"","rating","active").total==6)
        assert(a.Leaderboard(2,0,20,"Duelist6","wins","active").total==0)
        assert(a.Leaderboard(2,0,20,"Duelist6","wins","all").rows[1].daysAgo==30)
        assert(a.Leaderboard(2,1,1,"","rating","active").rows[1].position==2)
        assert(a.ProfileSummary(id(4),2).position==3 and a.ProfileSummary(id(6),2).rating==players[id(6)].rating)
        assert(not a.Leaderboard(2,0,10,"","rating","invalid"))
        changes[4]=change(6,1,10)
        local b=reader(4)
        assert(b.BoardStanding(2,"active").position==2 and a.BoardStanding(2,"active").position==1)
        changes[1],changes[4]=changes[4],changes[1]
        local merged=reader(4)
        assert(Equal(merged.Leaderboard(2,0,20,"","rating","active"),b.Leaderboard(2,0,20,"","rating","active")))
        assert(reader(6,now+31*day).Leaderboard(2,0,20,"","rating","active").total==0)
    end
    for _,n in ipairs({100,1000,3000}) do
        local players,ids,rows=Dataset(n)
        local past,pastIDs,pastRows=Dataset(31)
        local replay={season=2,players=players,changes={},history={[1]={players=past}}}
        local view=assert(factory(client,"Player-1-00001",{},replay,1800000000,ids,"PEER"))
        -- Same identity names for both seasons, differing board membership.
        for _,sort in ipairs({"rating","wins","games","winRate"}) do
            local ordered=Ordered(rows,sort)
            for _,q in ipairs({"","Duelist","REALM2","Player-1-000","%","[","notfound","duelist2",""}) do
                for _,offset in ipairs({0,5,50,#rows,#rows+1,2147483647}) do
                    assert(Equal(view.Leaderboard(2,offset,20,q,sort),Legacy(client,2,rows,ordered,offset,20,q)),client.." page parity: "..sort.." / "..q)
                end
            end
        end
        local all=assert(view.Leaderboard(2,0,20,"duelist","rating"))
        assert(#all.rows>0);all.rows[1].rating=-1;all.rows[1].identity.name="changed returned copy"
        assert(Equal(view.Leaderboard(2,0,20,"duelist","rating"),Legacy(client,2,rows,rows,0,20,"duelist")))
        local first=assert(view.Leaderboard(1,0,20,"Realm2","rating"))
        assert(Equal(first,Legacy(client,1,pastRows,pastRows,0,20,"Realm2")))
        assert(Equal(view.Leaderboard(2,0,20,"Realm2","rating"),Legacy(client,2,rows,rows,0,20,"Realm2")))
        local bad,why=view.Leaderboard(2,0,20,"\n","rating");assert(not bad and why=="invalid_query")
        bad,why=view.Leaderboard(2,0,101,"","rating");assert(not bad and why=="invalid_query")
        bad,why=view.Leaderboard(3,0,20,"","rating");assert(not bad and why=="no_season")
        -- Rebuild a new view after an identity change. A cached result cannot
        -- leak to another snapshot, even if the same query and sort recur.
        local changed=Copy(ids);changed["Player-1-00001"]={name="Renamed",fullName="Renamed-NewRealm",realm="NewRealm"}
        local fresh=assert(factory(client,"Player-1-00001",{},replay,1800000001,changed,"PEER"))
        assert(view.Leaderboard(2,0,20,"Renamed","rating").total==0)
        assert(fresh.Leaderboard(2,0,20,"Renamed","rating").total==1)
        local baseEmpty=Measure(function(o) Legacy(client,2,rows,rows,o,20,"") end)
        local newEmpty=Measure(function(o) view.Leaderboard(2,o,20,"","rating") end)
        view.Leaderboard(2,0,20,"Realm2","rating")
        local baseFiltered=Measure(function(o) Legacy(client,2,rows,rows,o,20,"Realm2") end)
        local newFiltered=Measure(function(o) view.Leaderboard(2,o,20,"Realm2","rating") end)
        local baseChanging=Measure(function(o,i) Legacy(client,2,rows,rows,o,20,"Duelist"..i%10) end)
        local newChanging=Measure(function(o,i) view.Leaderboard(2,o,20,"Duelist"..i%10,"rating") end)
        print(string.format("R02 %s %d ranked rows | offline CPU ms/page: empty %.3f -> %.3f; repeated filter %.3f -> %.3f; changing query %.3f -> %.3f",client,#rows,baseEmpty,newEmpty,baseFiltered,newFiltered,baseChanging,newChanging))
    end
end
print("R02 leaderboard: exact results, sort/ties, copy isolation, invalid query, season/snapshot invalidation PASS")
