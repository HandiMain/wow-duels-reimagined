local ns={Style={color={}},TournamentBrowse={Chrome={}}}
assert(loadfile("addon/DuelsReimagined/UI/TournamentPlayer.lua"))("DR",ns)
assert(loadfile("addon/DuelsReimagined/UI/TournamentJourney.lua"))("DR",ns)
local J=ns.TournamentJourney
local p={scope="TOURNAMENT",role="player",now=1000,member={guid="A",name="Alpha",checkedIn=true},
    event={id="E",count=8,draft={name="Cup",location="Elwynn Forest",capacity=8,bestOf=3,minLevel=0,maxLevel=0,rules="",startAt=2000,registrationClosesAt=1990}},
    canCommunicate=true,names={A="Alpha",B="Beta",C="Gamma",D="Delta"},opponent={guid="C",name="Gamma"}}
local j=J.Project(p)
assert(j and #j.nodes==3 and j.primary.key=="sync" and not j.current)
p.member.checkedIn=false;j=J.Project(p);assert(j.primary.key=="checkin" and j.nodes[2].state=="active")
p.member.checkedIn=true
p.bracket={state="running",bestOf=3,rounds={{{id="M1",a="A",b="B",state="done",winner="A",wins={2,0}}},
    {{id="M2",a="C",b="A",state="ready",wins={0,1}}},{{id="M3",state="waiting"}}}}
p.match={id="M2",round=2,roundCount=3,score=1,opponentScore=0,bestOf=3,opponent="Gamma"}
j=J.Project(p);assert(#j.nodes==6 and j.won==1 and j.duelsWon==3 and j.current.score=="1 – 0" and j.primary.key=="offer")
assert(j.nodes[4].state=="done" and j.nodes[5].state=="active" and j.nodes[6].state=="pending")
p.offer=true;j=J.Project(p);assert(j.primary.key=="ready")
p.seat="armed";j=J.Project(p);assert(j.primary.key=="offer" and j.current.selfStatus=="Readiness submitted")
p.assignmentStatus="Both players ready";j=J.Project(p);assert(j.current.peerStatus=="Ready")
p.offline={match="M2",remaining=272};p.graceStatus="Reconnecting 04:32";j=J.Project(p);assert(j.status=="Waiting for reconnect" and j.hint==p.graceStatus)
p.offline=nil;p.assignmentStatus=nil;p.seat="reported";j=J.Project(p);assert(j.primary.key=="report")
p.seat="armed";p.expiredReady=true;j=J.Project(p)
assert(j.primary.key=="sync" and j.status=="Readiness expired" and not j.current.bothReady)
p.seat=nil;p.expiredReady=nil;p.awaitingResult=true;j=J.Project(p)
assert(j.primary.key=="sync" and j.status=="Awaiting result confirmation")
p.awaitingResult=nil
p.match=nil;p.seat=nil;p.offer=nil
p.state="unresolved";p.bracket.rounds[2][1].unresolved=true;p.bracket.rounds[2][1].state="done"
j=J.Project(p);assert(j.status=="No winner" and j.lost==0 and j.won==1 and j.nodes[5].detail=="No winner")
p.state=nil;p.bracket.rounds[2][1].unresolved=nil
p.bracket.rounds[2][1].state="done";p.bracket.rounds[2][1].winner="C";p.bracket.rounds[2][1].wins={2,1}
j=J.Project(p);assert(j.eliminated and j.lost==1 and j.duelsLost==2 and j.primary.label=="Continue Watching")
p.bracket.rounds[1][1].bye=true;j=J.Project(p);assert(j.won==0 and j.duelsWon==1 and j.nodes[4].detail=="Bye · advanced")
p.bracket.rounds[1][1].bye=nil;p.bracket.rounds[1][1].forfeit=true;j=J.Project(p);assert(j.won==0 and j.matches[1].forfeit)
p.bracket.state="completed";p.bracket.champion="C";p.finalized=false;j=J.Project(p);assert(j.finalPending and not j.finished)
p.finalized=true;j=J.Project(p);assert(j.finished and j.primary.key=="history")
p.scope="SIMULATED";assert(not J.Project(p))
p.scope="TOURNAMENT";p.role="host";assert(not J.Project(p))
print("Tournament Journey: PASS (registration, rounds, orientation, readiness, reconnect, result, elimination, bye/forfeit, finalization and scope)")

-- Retired preview flags must never admit sample data to the real journey.
p.role="player";p.scope="PRIVATE_TEST";p.journeyVisualOnly=true
assert(not J.Eligible(p) and not J.Project(p) and not J.Project(p,true))
p.journeyVisualOnly=nil;assert(not J.Project(p,true))
local function Source(path)
    local f=assert(io.open(path,"r"));local value=f:read("*a");f:close();return value
end
local root="addon/DuelsReimagined/"
assert(not io.open(root.."UI/TournamentJourneyPreview.lua","r"),"temporary preview file still shipped")
assert(not Source(root.."DuelsReimagined.toc"):find("TournamentJourneyPreview",1,true))
assert(not Source(root.."UI/TournamentUI.lua"):find("ShowJourneyPreview",1,true))
assert(not Source(root.."UI/TournamentJourney.lua"):find("journeyVisualOnly",1,true))
print("Tournament Journey cleanup: PASS (no shipped fixture, route or sample admission)")

-- Banner geometry is independent of the action column and artwork.
for _,w in ipairs({420,640,740,919,920,1060,1106,1440})do
    local g=J.BannerGeometry(w)
    assert(math.abs(g.tx+g.tw/2-w/2)<.01,"title is not centered")
    assert(g.leftW+g.rightW<=w-8+.001 and g.artH<=g.h-6,"art exceeds banner")
    assert(math.abs(g.leftW/g.artH-352/128)<.001 and math.abs(g.rightW/g.artH-160/128)<.001,"art stretched")
    assert(g.primaryX+g.buttonW<=w and g.secondaryX+g.buttonW<=w)
    if g.sideActions then
        assert(g.tx+g.tw<g.primaryX,"action overlaps text")
    else
        assert(g.primaryY>=136 and g.secondaryY>=136,"action overlaps artwork/text")
    end
end
print("Tournament Journey banner: PASS (true center, independent actions, bounded artwork at eight widths)")

-- Translated presentation must not change canonical readiness or routing.
local phrases={["Ready"]="Pasiruošęs",["Reconnecting %s"]="Jungiasi iš naujo %s",
    ["Single elimination · Best of %d"]="Vieno pralaimėjimo turnyras · iki %d",
    ["Matches won: %d  ·  Lost: %d"]="Laimėta: %d  ·  Pralaimėta: %d",
    ["Round of %d"]="%d dalyvių etapas",["Tournament champion"]="Čempionas"}
ns.Localization={Text=function(v)return phrases[v] or v end,
    Format=function(v,...)return string.format(phrases[v] or v,...)end}
p.role="player";p.scope="TOURNAMENT";p.bracket.state="running";p.finalized=false
p.bracket.rounds[1][1].forfeit=nil
p.bracket.rounds[2][1].state="ready";p.bracket.rounds[2][1].winner=nil
p.match={id="M2",round=2,roundCount=3,score=1,opponentScore=0,bestOf=3,opponent="Ready"}
p.assignmentStatus="Both players ready";p.offline=nil
j=J.Project(p)
assert(j.current.opponent=="Ready" and j.current.selfStatus=="Pasiruošęs" and j.current.bothReady)
assert(j.primary.key=="brackets" and p.assignmentStatus=="Both players ready")
assert(j.format=="Vieno pralaimėjimo turnyras · iki 3" and j.totals:find("Laimėta: 1",1,true))
p.offline={match="M2",remaining=272};p.graceStatus="Reconnecting 04:32"
j=J.Project(p)
assert(j.hint=="Jungiasi iš naujo 04:32" and p.graceStatus=="Reconnecting 04:32")
print("Tournament Journey localization: PASS (stable readiness, name collision, count and reconnect templates)")
