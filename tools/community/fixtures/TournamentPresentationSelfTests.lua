local _,ns=...
-- Offline-only regression tests for shipped tournament presentation.
local T={}

function T.TournamentOverview()
    local O=assert(ns.TournamentOverview)
    local p={scope="SIMULATED",role="player",event={count=2,draft={name="Cup",startAt=10000,bestOf=3}},now=7000,
        member={guid="A",checkedIn=false},names={A="You",B="Peer"}}
    assert(O.Project(nil).state=="idle")
    assert(O.Project(p).state=="registered" and O.Project(p).step==2)
    p.now=9000;assert(O.Project(p).bottomAction=="checkin")
    p.member.checkedIn=true;assert(O.Project(p).state=="checked" and O.Project(p).bottomDisabled)
    p.bracket={state="running",bestOf=3,slots={"A","B"},rounds={{{id="R1M1",round=1,a="A",b="B",state="ready",wins={1,0}}}}}
    p.match={id="R1M1"};assert(O.Project(p).state=="upnext" and O.Project(p).match[4].value=="1 - 0")
    local v=p.bracket;local row=v.rounds[1][1];row.state="done";row.winner="A";v.state="completed";v.champion="A"
    assert(O.Project(p).state=="champion" and O.Project(p).metrics[2].value=="1 - 0")
    row.winner="B";v.champion="B";assert(O.Project(p).state=="eliminated" and O.Project(p).bottomButton=="View Results")
    row.forfeit={loser="A"};assert(O.Project(p).metrics[2].value=="0 - 0" and O.Project(p).metrics[3].value=="—")
    p.role="host";assert(O.Project(p).state=="host" and not O.Project(p).art)
    p.role="spectator";assert(O.Project(p).state=="watching" and not O.Project(p).art)
    return true
end

function T.TournamentBrowse()
    local B=assert(ns.TournamentBrowse)
    local LayoutWidth=assert(B.Chrome.LayoutWidth)
    local prev=0
    for _,width in ipairs({480,610,760,940,1170,1400,1800}) do
        local base,wide,scale=LayoutWidth(width,1140)
        assert(scale==.80 and math.abs(base*scale-width)<.001 and base>prev)
        assert(wide==(base>=1140));prev=base
    end
    local function ad(id,count,state,deadline)
        return {id=id,count=count,state=state,draft={capacity=16,registrationClosesAt=deadline}}
    end
    local rows={ad("a",3,"open",100),ad("b",15,"open",100),ad("c",16,"open",100),ad("d",1,"open",10)}
    local all=B.Project(rows,20,"all");assert(#all==4 and all[1].status=="registering" and all[2].status=="filling" and all[3].status=="full" and all[4].status=="closed")
    local opened=B.Project(rows,20,"open");assert(#opened==2 and opened[2].index==2)
    local full=B.Project(rows,20,"full");assert(#full==1 and full[1].id=="c" and full[1].index==3 and not full[1].joinable)
    assert(#B.Project(rows,100,"open")==0 and #B.Project({},20,"all")==0)
    local _,_,joinable=B.Status(rows[1],nil);assert(not joinable)
    return true
end

function T.TournamentHost()
    local H=assert(ns.TournamentHost)
    local m=H.Project({},nil)
    assert(m.name=="Tournament name not entered" and m.levels=="Any level" and m.starts=="Select date & time")
    local a={name="Cup",location="Elwynn Forest",capacity=16,bestOf=3,minLevel="70",maxLevel="80",rules="No potions"}
    local v=H.Project(a,{starts="2026-11-26 20:00",closes="2026-11-26 19:45"})
    assert(v.name=="Cup" and v.location==a.location and v.capacity=="16 players" and v.series=="Best of 3")
    assert(v.levels=="Level 70 – 80" and v.rules=="No potions" and v.closes=="2026-11-26 19:45")
    a.name="|Htest|h";a.bestOf=5;a.maxLevel=""
    v=H.Project(a,nil);assert(v.name=="||Htest||h" and v.series=="Best of 5" and v.levels=="Level 70 – Any")
    for _,width in ipairs({480,610,759,849,850,940,1170,1400}) do
        local g=H.Geometry(width)
        assert(g.scale==.80 and math.abs(g.base*g.scale-width)<.001 and g.total==g.footerY+g.footerH)
        assert(g.x3+g.c<=g.base and g.x2+g.b<=g.base)
        assert(g.footerY>=g.y3+g.bodyH)
        if g.wide then assert(g.y2==g.top and g.y3==g.top and g.x2>=g.a and g.x3>=g.x2+g.b and g.a>=360 and g.b>=400 and g.c>=330)
        else assert(g.y2>=g.top+g.bodyH and g.y3>=g.y2+g.bodyH) end
    end
    return true
end

function T.TournamentOrganizer()
    local O=assert(ns.TournamentOrganizer)
    assert(not O.Project(nil))
    local p={scope="SIMULATED",role="host",now=100,event={id="test",count=2,draft={capacity=4,startAt=4000,registrationClosesAt=3100}},roster={
        {guid="a",name="Mooncrest",level=13,checkedIn=true},{guid="b",name="Thornheart",level=13,checkedIn=false}},names={a="Mooncrest",b="Thornheart"},mode="host"}
    local m=O.Project(p,"","all");assert(m.registration and m.stage==1 and m.checked==1 and #m.rows==2)
    assert(#O.Project(p,"moon","all").rows==1 and #O.Project(p,"","checked").rows==1)
    p.now=2300;assert(O.Project(p).registration and O.Project(p).checking)
    assert(O.Project(p).timer=="00:13:20")
    p.now=3100;assert(not O.Project(p).registration and O.Project(p).checking and O.Project(p).timer=="00:15:00")
    p.now=4000;assert(O.Project(p).ready and O.Project(p).timer=="Ready")
    p.now=2300
    p.bracket={state="running",rounds={}};p.offline={player="b",remaining=120}
    m=O.Project(p,"","offline");assert(#m.rows==1 and m.rows[1].guid=="b" and m.stage==4)
    p.bracket={state="completed",champion="a"};p.offline=nil;assert(O.Project(p).complete)
    p.scope="PRIVATE_TEST";p.canCommunicate=true;p.finalized=false
    m=O.Project(p);assert(m.state=="Final result awaiting confirmation")
    assert(m.actions[2].key=="finalize" and m.actions[2].enabled)
    p.finalized=true;m=O.Project(p);assert(#m.actions==1 and m.actions[1].key=="brackets")
    p.bracket=nil;p.finalized=nil;p.now=4000;m=O.Project(p)
    assert(m.actions[2].key=="start" and not m.actions[2].enabled or m.actions[2].key=="start" and m.actions[2].enabled== (m.checked>=2))
    for _,a in ipairs(m.actions) do assert(not a.test and a.key~="simulate-game") end
    return true
end

function T.TournamentPlayer()
    local P=assert(ns.TournamentPlayer)
    local p={scope="SIMULATED",role="player",member={guid="a",checkedIn=false},mode="join",now=100,event={count=6,draft={name="Cup",location="Dun Morogh",capacity=8,bestOf=3,minLevel=0,maxLevel=0,rules="",startAt=4000,registrationClosesAt=3100}}}
    local m=P.Project(p);assert(m.state=="readiness" and m.timer=="00:35:00" and m.score=="—" and not m.actions[2].enabled)
    p.now=2300;m=P.Project(p);assert(m.next=="Check in now" and m.actions[1].enabled)
    p.member.checkedIn=true;assert(P.Project(p).timer=="00:28:20")
    p.bracket={state="running",rounds={{ {id="R1M1",state="ready",a="a",b="b"} }}};p.match={id="R1M1",round=1,roundCount=1,score=1,opponentScore=0,opponent="Peer"};p.selected="R1M1"
    m=P.Project(p);assert(m.state=="match" and m.score=="1 - 0" and m.opponent=="Peer")
    p.match=nil;p.bracket.rounds[1][1].state="done";p.bracket.rounds[1][1].winner="b";p.state="eliminated"
    assert(P.Project(p).status=="Eliminated")
    p.bracket.state="completed";p.bracket.champion="a";p.bracket.rounds[1][1].winner="a";assert(P.Project(p).status=="Tournament champion")
    p.scope="PRIVATE_TEST";p.canCommunicate=true;p.finalized=false
    m=P.Project(p);assert(m.actions[3].key=="ack" and m.actions[3].enabled)
    p.finalized=true;m=P.Project(p);assert(#m.actions==2)
    p.bracket=nil;p.state=nil;p.member.checkedIn=false;p.now=2300
    m=P.Project(p);assert(m.actions[1].key=="checkin" and m.actions[1].enabled)
    p.pending=true;m=P.Project(p);assert(not m.actions[1].enabled)
    for _,a in ipairs(m.actions) do assert(a.key~="simulate-game" and a.key~="notice") end
    return true
end

function T.TournamentChampions()
    local A=assert(ns.TournamentChampions)
    local a={id="1",played=true,placement=4};local b={id="2",played=true,placement=1}
    local c={id="3",hosted=true};local d={id="4",played=true,hosted=true,placement=2}
    local m=A.Project({a,b,c,d,b,{id="5"}})
    assert(#m.rows==4 and m.played==3 and m.won==1 and m.hosted==2 and m.best==b)
    assert(A.Project({c}).best==nil and #A.Project({}).rows==0)
    for _,w in ipairs({400,480,600,799,800,850,1100,1500}) do
        local g=A.TimelineGeometry(w)
        assert(g.titleW>0 and g.placementW>0 and g.championW>0)
        assert(g.championX+g.championW<=g.buttonX and g.buttonX+g.buttonW<=w)
        if not g.compact then assert(g.titleX+g.titleW<g.placementX and g.placementX+g.placementW<g.championX) end
    end
    return true
end

return T
