local ns={Style={color={}},Widgets={},TournamentBrowse={Chrome={}}}
assert(loadfile("addon/DuelsReimagined/UI/TournamentOrganizer.lua"))("DR",ns)
local O=ns.TournamentOrganizer
local p={scope="TOURNAMENT",role="host",now=2000,canCommunicate=true,event={id="E",count=4,draft={name="Cup",capacity=4,startAt=1000,registrationClosesAt=900}},
 roster={{guid="A",name="Alpha",checkedIn=true},{guid="B",name="Beta",checkedIn=true},{guid="C",name="Gamma",checkedIn=true},{guid="D",name="Delta",checkedIn=true}},names={}}
local m=O.Project(p)
assert(m.control.participants==4 and m.control.resolved==0 and m.control.issues==0 and m.actions[1].key=="start")
p.bracket={state="running",rounds={{{id="M1",a="A",b="B",state="done",winner="A",wins={2,0}},{id="M2",a="C",b="D",state="done",winner="C",bye=true}},{{id="M3",a="A",b="C",state="ready"}}}}
p.selected="M3";p.readyCount=1
m=O.Project(p)
assert(m.control.resolved==1 and m.actions[1].key=="assign")
assert(m.control.rows[1].text:find("Alpha vs Gamma",1,true))
p.assigned=true;p.assignmentStatus="Both players ready"
m=O.Project(p);assert(m.control.assigned==1 and m.control.rows[1].text:find("Both players ready",1,true))
p.awaitingResult=true;m=O.Project(p)
assert(m.control.rows[1].text:find("Awaiting result confirmation",1,true))
for _,act in ipairs(m.actions) do if act.key=="hold" then assert(not act.enabled) end end
p.review={match="M3",remaining=32,token="E/ready"}
m=O.Project(p)
assert(#m.actions==1 and m.actions[1].key=="brackets")
p.review.remaining=0;m=O.Project(p)
assert(m.actions[1].key=="resolve E/ready" and m.actions[1].enabled)
p.canCommunicate=false
for _,act in ipairs(O.Project(p).actions) do if act.key=="resolve E/ready" then assert(not act.enabled) end end
p.review=nil;p.canCommunicate=true
p.awaitingResult=nil
p.offline={match="M3",player="C",remaining=272};p.bracket.dispute={match="M3"};p.bracket.state="disputed"
m=O.Project(p);assert(m.control.issues==2 and m.control.rows[1].text:find("00:04:32",1,true) and m.actions[1].key=="brackets")
p.offline=nil;p.bracket.dispute=nil;p.held=true;p.canCommunicate=false
m=O.Project(p);assert(m.control.issues==2 and m.actions[1].key=="brackets")
p.held=false;p.canCommunicate=true;p.bracket.state="completed";p.finalized=false
m=O.Project(p);assert(m.control.issues==1 and m.actions[1].key=="finalize")
p.finalized=true;p.assigned=false
m=O.Project(p);assert(m.control.issues==0)
p.scope="PRIVATE_TEST";assert(not O.Project(p).control)
p.scope="SIMULATED";assert(not O.Project(p).control)
p.scope="TOURNAMENT";assert(O.Project(p).control)
p.role="player";assert(not O.Project(p))
p.role="host";p.roster[3].class="MAGE";p.offline={player="C",remaining=222}
m=O.Project(p,"gam","offline");assert(#m.rows==1 and m.rows[1].classFile=="MAGE" and m.rows[1].remaining==222 and m.rows[1].checkedIn==true)
assert(#O.Project(p,"gam","checked").rows==0)
assert(O.Project(p).rows[1].classFile==nil)
print("Tournament Control Room: PASS (real counts, priority, readiness, reconnect, disputed/final state, real-only projection)")

-- H27 organizer row comparison: unchanged timer projection must not repaint
-- unrelated rows; identity, remaining time, selection and geometry are keys.
ns.UIRefresh={Same=function(a,b,fields)
    if not a or not b then return false end
    for _,k in ipairs(fields)do if a[k]~=b[k]then return false end end
    return true
end}
do
    local item={guid="A",name="Alpha",key="offline",status="Offline",remaining=222}
    local meta={class="MAGE",source="Reported",familiar=false}
    local function Key(event,selected,width)return O.RowPaintKey(event,item,meta,meta.class,selected,width,1)end
    local first=Key("event",false,600)
    assert(O.SameRowPaint(first,Key("event",false,600)))
    assert(not O.SameRowPaint(first,Key("other",false,600)))
    assert(not O.SameRowPaint(first,Key("event",true,600)))
    assert(not O.SameRowPaint(first,Key("event",false,650)))
    item.remaining=221;assert(not O.SameRowPaint(first,Key("event",false,600)))
    item.remaining=222;item.guid="B";assert(not O.SameRowPaint(first,Key("event",false,600)))
    item.guid="A";meta.familiar=true;assert(not O.SameRowPaint(first,Key("event",false,600)))
end
print("H27 organizer row identity, countdown, selection and geometry comparison: PASS")
