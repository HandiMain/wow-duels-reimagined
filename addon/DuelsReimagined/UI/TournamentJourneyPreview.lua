local _,ns=...
-- TEMPORARY, remove after Handi approves the in-game appearance.
-- All fabricated values are detached, labelled and never sent to any owner.
local function Sample(state)
    local p={scope="PRIVATE_TEST",journeyVisualOnly=true,role="player",now=1000,
        member={guid="VISUAL-A",name="Handi",checkedIn=true},
        event={id="VISUAL-H11",count=16,draft={name="Twilight Duel Cup",location="Elwynn Forest",capacity=16,bestOf=3,minLevel=0,maxLevel=0,rules="",startAt=2000,registrationClosesAt=1990}},
        canCommunicate=true,names={["VISUAL-A"]="Handi",["VISUAL-B"]="Ashwarden",["VISUAL-C"]="Frostblade",["VISUAL-D"]="Ironblade",["VISUAL-E"]="Stormcaller"},
        opponent={guid="VISUAL-C",name="Frostblade",level=80}}
    if state=="checkin" then p.member.checkedIn=false;return p end
    p.bracket={state="running",bestOf=3,rounds={
        {{id="VISUAL-M1",a="VISUAL-A",b="VISUAL-B",state="done",winner="VISUAL-A",wins={2,0}}},
        {{id="VISUAL-M2",a="VISUAL-A",b="VISUAL-C",state="ready",wins={1,0}}},
        {{id="VISUAL-M3",state="waiting"}},
        {{id="VISUAL-M4",state="waiting"}}}}
    p.match={id="VISUAL-M2",round=2,roundCount=4,score=1,opponentScore=0,bestOf=3,opponent="Frostblade"}
    p.offer=true;p.seat="armed"
    if state=="reconnect" then p.offline={match=p.match.id,remaining=272};p.graceStatus="Reconnecting 04:32"
    elseif state=="eliminated" then
        local r=p.bracket.rounds[2][1];r.state="done";r.winner="VISUAL-C";r.wins={1,2}
        p.state="eliminated";p.match=nil;p.opponent=nil;p.offer=nil;p.seat=nil
    elseif state=="champion" then
        local r=p.bracket.rounds[2][1];r.state="done";r.winner="VISUAL-A";r.wins={2,1}
        p.bracket.rounds[3][1]={id="VISUAL-M3",a="VISUAL-A",b="VISUAL-D",state="done",winner="VISUAL-A",wins={2,0}}
        p.bracket.rounds[4][1]={id="VISUAL-M4",a="VISUAL-A",b="VISUAL-E",state="done",winner="VISUAL-A",wins={2,1}}
        p.bracket.state="completed";p.bracket.champion="VISUAL-A";p.finalized=true
        p.match=nil;p.opponent=nil;p.offer=nil;p.seat=nil
    end
    return p
end
SLASH_DUELREIMAGINEDJOURNEYPREVIEW1="/drjourney"
SlashCmdList.DUELREIMAGINEDJOURNEYPREVIEW=function(msg)
    local state=(msg or ""):lower():match("^%s*(%S*)") or ""
    if state=="off" then ns.TournamentUI.ShowJourneyPreview(nil);print("DR | Tournament visual preview closed.");return end
    if state=="" then state="match" end
    if state~="match" and state~="checkin" and state~="reconnect" and state~="eliminated" and state~="champion" then
        print("DR | /drjourney match / checkin / reconnect / eliminated / champion / off");return
    end
    if not ns.TournamentUI.ShowJourneyPreview(Sample(state)) then
        print("DR | Preview unavailable. Close any active tournament or Edit Mode and leave combat.")
    end
end
