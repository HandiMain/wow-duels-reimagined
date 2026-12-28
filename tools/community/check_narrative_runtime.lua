-- Exercise the shipped, read-only narrative owner on detached fixtures.
local ns={}
local root="addon/DuelsReimagined/"
for _,file in ipairs({"Core/PersonalRecords.lua","Core/HistoryRecap.lua","UI/Narrative.lua"}) do
    assert(loadfile(root..file))("DuelsReimagined",ns)
end
local N=ns.Narrative
local function row(id,outcome,peer,duration)
    return {id=id,outcome=outcome,peer=peer or "Player-1-Rival",kind="standard",duration=duration or 60}
end
local function data(rows)return {scope="LOCAL",me="Player-1-Self",matches=rows} end
local function text(m,v)assert(m and m.body:find(v,1,true),v)end
local first=row("first","won")
assert(N.Duel(first,data({first})).title=="First Blood")
local later=row("later","won",nil,10)
assert(N.Duel(first,data({later,first})).title=="First Blood","future duel must not change earlier headline")
local a,b,c=row("a","won"),row("b","lost"),row("c","lost")
local d=data({a,b,c,first})
local story=N.Duel(a,d)
assert(story.title=="Breaking the Pattern");text(story,"2 consecutive")
assert(N.Duel(a,d).body==story.body and N.Duel(a,d).title==story.title)
local unknown=row("unknown","unknown")
d.matches={a,unknown,b,c,first}
assert(N.Duel(a,d).title~="Breaking the Pattern")
text(N.Duel(unknown,d),"outcome was not established")
local fled=row("fled","they_fled")
text(N.Duel(fled,data({fled,first})),"opponent retreated")
local dispute=row("disputed","won");dispute.category="Disputed"
text(N.Duel(dispute,data({dispute,first})),"outcome is disputed")
assert(not N.Duel(a,{scope="SIMULATED",matches={a}}))
assert(not N.Duel(a,data({first})))
assert(N.Duel(later,data({later,first})).title=="Swift Victory")
local longest=row("longest","lost",nil,90)
assert(N.Duel(longest,data({longest,first})).title=="A Battle of Endurance")
local challenger=row("new","lost","Player-1-New")
assert(N.Duel(challenger,data({challenger,first})).title=="A New Challenger")
local turn=row("turn","won","Player-1-New")
local x,y=row("x","lost","Player-1-X"),row("y","lost","Player-1-Y")
local turnModel=N.Duel(turn,data({turn,x,y,first}))
assert(turnModel.title=="Back on Your Feet" or turnModel.title=="Turning the Tide")
text(turnModel,"2 recorded defeats")
local streak=row("streak","won")
text(N.Duel(streak,data({streak,first})),"2 consecutive victories")
local rec={scope="LOCAL",state="Completed",outcome="won",elapsed=60000}
local low={ms=1000,health=6}
local combatStory={low=low}
assert(N.Combat(rec,combatStory,{samples={low,{ms=2000,health=24}}}).title=="Against the Odds")
text(N.Combat(rec,combatStory,{samples={low,{ms=2000,health=24}}}),"rose to 24%")
assert(not N.Combat(rec,combatStory,{samples={{ms=70000,health=80}}}).body:find("rose",1,true))
assert(not N.Combat(rec,{},{}));rec.scope="LOCAL_TEST";assert(not N.Combat(rec,combatStory,{}))
rec.scope="LOCAL";rec.outcome="lost";assert(N.Combat(rec,combatStory,{}).title~="Against the Odds")
local rival={wins=4,losses=4,total=8,recent={}}
for i=1,8 do rival.recent[i]=row("r"..i,i<=4 and "won" or "lost") end
text(N.Rival(rival,data({})),"earliest three retained results were losses")
text(N.Rival(rival,data({})),"won 4 of the last five")
assert(not N.Rival(rival,{scope="SIMULATED"}))
local progress={scope="LOCAL",count=20,wins=13,period=20,previousRate=.5,rateDelta=.15}
text(N.Progress(progress),"rose by 15 percentage points")
progress.rateDelta=-.15;text(N.Progress(progress),"fell by 15 percentage points")
progress.rateDelta=nil;assert(not N.Progress(progress).body:find("preceding",1,true))
local newer=row("newer","won",nil,1)
local sess={members={later,first},wins=2,losses=0,unknown=0,total=2}
local old=row("old","won",nil,30)
local session=N.Session(sess,data({newer,later,first,old}))
assert(session.title=="A Winning Session");text(session,"Best knockout streak: 2 wins")
text(session,"New shortest timed victory")
assert(not N.Session(sess,data({newer,later,first})).body:find("New shortest",1,true))
local retreatSession={members={fled,unknown},wins=1,losses=0,unknown=1,total=2}
text(N.Session(retreatSession,data({fled,unknown})),"retreats included")
text(N.Session(retreatSession,data({fled,unknown})),"1 unresolved")
assert(not N.Session(retreatSession,{scope="SIMULATED"}))
text({body=N.Career({kind="duel",recordID=first.id,body="Earliest retained victory."},data({first}))},"countdown included")
assert(not N.Career({kind="duel",recordID="missing",body="Victory."},data({first})))
assert(first.outcome=="won" and d.matches[2]==unknown and progress.rateDelta==nil,"projection must not mutate evidence")
print("Duelist narrative: PASS (retained chronology, stable titles, observed samples, uncertainty, equal windows, sessions, exact IDs, local scope)")
