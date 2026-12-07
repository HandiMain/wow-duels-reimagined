local _,ns=...
-- Temporary private visual fixture, never a TournamentSession snapshot.
local function Sample(state)
    local p={scope="PRIVATE_TEST",organizerVisualOnly=true,role="host",now=2000,
        event={id="VISUAL-H12",count=16,draft={name="Twilight Duel Cup",location="Elwynn Forest",capacity=16,bestOf=3,startAt=1800,registrationClosesAt=1740,startUTC="2026-12-07 20:00",closeBefore=15}},
        roster={},names={},canCommunicate=true}
    local names={"Frostblade","Ashwarden","Ironblade","Stormcaller","Dawnshield","Nightfall","Emberwind","Silverthorn","Bloodmoon","Mistwalker","Lightbringer","Stoneheart","Wildstrike","Shadowveil","Oakward","Sunblade"}
    for i,n in ipairs(names)do
        local id="VISUAL-"..i
        p.roster[i]={guid=id,name=n,level=80,checkedIn=state~="registration" or i<=12};p.names[id]=n
    end
    if state=="registration" then p.now=1000;p.event.draft.startAt=2000;p.event.draft.registrationClosesAt=1500;return p end
    local rounds={{},{},{},{}}
    for i=1,8 do local a="VISUAL-"..(i*2-1);local b="VISUAL-"..(i*2);rounds[1][i]={id="R1-"..i,a=a,b=b,state="done",winner=a,wins={2,0}}end
    for i=1,4 do rounds[2][i]={id="R2-"..i,a="VISUAL-"..(i*4-3),b="VISUAL-"..(i*4-1),state="ready",wins={0,0}}end
    rounds[3]={{id="R3-1",state="waiting"},{id="R3-2",state="waiting"}}
    rounds[4]={{id="R4-1",state="waiting"}}
    p.bracket={state="running",rounds=rounds};p.readyCount=4;p.selected="R2-1";p.featured=p.selected
    if state=="issues" then
        p.assigned=true;p.assignmentStatus="Waiting for players";p.offline={match=p.selected,player="VISUAL-3",remaining=272}
    elseif state=="dispute" then p.bracket.dispute={match="R2-1"};p.bracket.state="disputed"
    elseif state=="ready" then p.assigned=true;p.assignmentStatus="Both players ready"
    elseif state=="final" then
        for _,r in ipairs(rounds[2])do r.state="done";r.winner=r.a;r.wins={2,1}end
        rounds[3]={{id="R3-1",a="VISUAL-1",b="VISUAL-5",winner="VISUAL-1",state="done",wins={2,0}},{id="R3-2",a="VISUAL-9",b="VISUAL-13",winner="VISUAL-9",state="done",wins={2,1}}}
        rounds[4]={{id="R4-1",a="VISUAL-1",b="VISUAL-9",winner="VISUAL-1",state="done",wins={2,1}}}
        p.bracket.state="completed";p.bracket.champion="VISUAL-1";p.readyCount=0;p.selected=nil;p.featured=nil;p.finalized=false
    end
    return p
end
SLASH_DUELREIMAGINEDORGANIZERPREVIEW1="/drorganizer"
SlashCmdList.DUELREIMAGINEDORGANIZERPREVIEW=function(msg)
    local state=(msg or ""):lower():match("^%s*(%S*)") or ""
    if state=="off" then ns.TournamentUI.ShowOrganizerPreview(nil);return end
    if state=="" then state="issues" end
    if state~="issues" and state~="dispute" and state~="ready" and state~="registration" and state~="final" and state~="assign" then
        print("DR | /drorganizer issues / dispute / ready / assign / registration / final / off");return
    end
    if not ns.TournamentUI.ShowOrganizerPreview(Sample(state)) then
        print("DR | Preview unavailable. Close any active tournament or Edit Mode and leave combat.")
    end
end
