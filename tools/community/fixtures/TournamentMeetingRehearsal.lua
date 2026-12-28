-- OFFLINE H14 fixture: isolated local host and peer. Uses the real advertisement
-- codec, registration request/receipt and simulated bracket engine; no store.
function R.NewMeetingRehearsal(s,draft,n,role)
    if (role~="host" and role~="player") or not P.Key(s) or not Whole(n,1,4102444800)
        or type(draft)~="table" or not T.ParseMeeting(draft.meeting) then return nil end
    draft=Draft(s,draft,n);if not draft then return nil end
    local h,a=Copy(s),Copy(s)
    h.guid,h.name,h.level="Player-0-REHEARSALHOST","Rehearsal Organizer",30
    a.guid,a.name,a.level="Player-0-REHEARSALPLAYER","You (simulation)",math.max(draft.minLevel>0 and draft.minLevel or 1,math.min(30,draft.maxLevel>0 and draft.maxLevel or 255))
    local x=PreparePreview(s,h,a,draft,n,role=="host" and "host" or "join",role=="host" and 0 or draft.capacity-1)
    if not x then return nil end
    local function clock()return x.now end
    local function resolve(sender)if sender=="host" then return h elseif sender=="player" then return a end end
    local hw=WireHost(s,h,x.engine,resolve)
    local peer=WireClient(s,x.cache,clock,resolve)
    if not hw or not peer then return nil end
    local D={}
    local function Deliver(body)
        if not body then return false,"Local request unavailable." end
        local frames=hw.Receive("player",body)
        if not frames then return false,"Local host rejected request." end
        for i=#frames,1,-1 do if not peer.Receive("host",frames[i]) then return false,"Local peer rejected reply." end end
        return true
    end
    local function Discover()
        local ok,why=Deliver(peer.Query(h.guid));if not ok then return false,why end
        local ad=x.cache.Known(x.id)
        if not ad or ad.draft.meeting~=draft.meeting then return false,"Meeting zone wire mismatch." end
        x.peerAd=ad
        return true,"Local encoded advertisement received; meeting zone matches."
    end
    function D.Browse()return {scope=Copy(s),rows=x.cache.Browse(),now=x.now,context="rehearsal",canQuery=not x.joined,canJoin=not x.joined} end
    function D.Meeting()return x.peerAd and x.peerAd.draft.meeting or role=="host" and x.engine.Ad().draft.meeting or nil end
    function D.Snapshot()
        local cp=x.engine.Save()
        local ad=cp.ad
        local p={scope="SIMULATED",mode=x.mode,role=role,event=ad,now=x.now,roster=cp.roster,names={},players={},canCommunicate=true,readyCount=0,finalized=x.finalized==true,held=x.held==true,broadcast=x.broadcast==true}
        if role=="player" and x.peerAd then
            p.event=Copy(x.peerAd);p.event.count=ad.count;p.event.revision=ad.revision;p.event.state=ad.state
        end
        for _,m in ipairs(cp.roster)do p.names[m.guid]=m.name;p.players[m.guid]=m;if role=="player" and m.guid==a.guid then p.member=m end end
        local b=x.bracket and x.bracket.Snapshot();p.bracket=b
        p.state=role=="host" and "hosting" or b and "competing" or "registered"
        if b then
            p.match=role=="player" and PreviewMatch(x,b) or nil;p.upcoming=UpcomingRound(x,b)
            local selected=SelectedMatch(x,b);p.selected=selected and selected.id;p.featured=p.selected;p.readyCount=#ReadyMatches(b)
            if p.match and selected and selected.id==p.match.id then p.opponent=p.players[selected.a==a.guid and selected.b or selected.a] end
            if role=="player" then for _,round in ipairs(b.rounds)do for _,m in ipairs(round)do
                if m.state=="done" and not m.bye and (m.a==a.guid or m.b==a.guid) and m.winner~=a.guid then p.state="eliminated" end
            end end end
            p.assigned=x.assignment~=nil and x.assignment==p.selected;p.offer=p.assigned and role=="player"
            if p.assigned then p.assignmentStatus=x.ready and "Both players ready" or "Waiting for players";p.seat=x.ready and "armed" or nil end
            if b.state=="completed" and x.finalized then p.finishedAt=x.now end
        end
        return p
    end
    function D.Next()
        local p=D.Snapshot()
        if x.cancelled then return nil end
        if not x.peerAd then return "discover","Discover Tournament (local)" end
        if role=="player" and not x.joined then return "join","Register as Player" end
        if not p.bracket then
            if role=="host" and p.event.count<p.event.draft.capacity and x.now<p.event.draft.registrationClosesAt then return "fill","Simulate Registrations" end
            if x.now<p.event.draft.startAt-1800 then return "checkin-time","Open Check-In" end
            if role=="player" and not (p.member and p.member.checkedIn) then return "checkin","Check In" end
            if role=="host" then for _,m in ipairs(p.roster)do if not m.checkedIn then return "checkin","Simulate Check-Ins" end end end
            if x.now<p.event.draft.startAt then return "start-time","Advance to Start Time" end
            return "start","Start Tournament"
        end
        if p.bracket.state=="completed" then return x.finalized and "history" or "finalize",x.finalized and "View Final Result" or "Finalize Simulated Results" end
        if x.held then return "resume","Resume Rehearsal" end
        if not p.selected then return nil end
        if not p.assigned then return role=="host" and "assign" or "offer",role=="host" and "Assign Next Match" or "Check Match Assignment" end
        if not x.ready then return "ready","Confirm Simulated Readiness" end
        return "simulate-game","Resolve Simulated Game"
    end
    function D.Action(k)
        local p=D.Snapshot()
        if x.cancelled then return false,"Rehearsal ended." end
        if k=="discover" or k=="refresh" or k=="sync" then
            if x.bracket then return true,"Local bracket refreshed." end
            return Discover()
        elseif (k=="join" and role=="player" or k=="fill" and role=="host") and x.peerAd and not x.bracket then
            if not x.joined then
                local ok,why=Deliver(peer.Join(h.guid,x.id));local lock=peer.Status()
                if not ok or not lock or lock.status~="registered" then return false,why or "Registration unconfirmed." end
                x.joined=true
            end
            if role=="host" then local ok,why=FillPreview(x,p.event.draft.capacity);if not ok then return false,why end end
            return Discover()
        elseif k=="checkin-time" and not x.bracket and x.now<p.event.draft.startAt-1800 then
            x.now=p.event.draft.startAt-1800;return true,"Simulated check-in opens."
        elseif k=="checkin" and not x.bracket and x.joined and x.now>=p.event.draft.startAt-1800 and x.now<p.event.draft.startAt then
            local ok,why=Deliver(peer.Action("C"));local lock=peer.Status()
            if not ok or not lock or lock.status~="checked" then return false,why or "Check-in unconfirmed." end
            if role=="host" then for _,m in ipairs(p.roster)do if m.guid~=a.guid and not x.engine.CheckIn(x.id,m.guid) then return false,"Check-in failed." end end end
            return true,"Check-in confirmed by local host."
        elseif k=="start-time" and not x.bracket then
            if role=="player" and not (p.member and p.member.checkedIn) then return false,"Check in first." end
            if role=="host" then for _,m in ipairs(p.roster)do if not m.checkedIn then return false,"Check in all entrants first." end end end
            x.now=p.event.draft.startAt;return true,"Simulated start time reached."
        elseif k=="start" and not x.bracket and x.now>=p.event.draft.startAt then
            local ok,why=StartPreviewBracket(x)
            if ok then x.peerAd=DecodeAd(s,h.guid,EncodeAd(x.engine.Ad()));if not x.peerAd or x.peerAd.draft.meeting~=draft.meeting then return false,"Bracket event zone mismatch." end end
            return ok,why
        elseif (k=="assign" and role=="host" or k=="offer" and role=="player") and p.bracket and p.bracket.state=="running" and p.selected and not x.held then
            x.assignment=p.selected;x.ready=false;return true,"Local simulated assignment issued."
        elseif k=="ready" and p.assigned and not x.held then x.ready=true;return true,"Both simulated duelists ready."
        elseif (k=="simulate-game" or k=="report") and p.assigned and x.ready and not x.held then
            local ok,why,result=SimulatePreviewGame(x)
            if ok then x.assignment=nil;x.ready=false;x.now=x.now+10 end
            return ok,result and ("SIMULATED: "..result.winnerName.." won the game · "..result.score.." - "..result.opponentScore) or why
        elseif k=="finalize" and p.bracket and p.bracket.state=="completed" and not x.finalized then
            if not x.engine.Complete(x.id,h.guid) then return false,"Finalization failed." end
            x.finalized=true;return true,"Simulated tournament finalized; nothing saved."
        elseif k=="ack" and p.bracket and p.bracket.state=="completed" then return true,"Local result acknowledged; finalize via guided button."
        elseif k=="hold" and p.bracket and p.bracket.state=="running" then x.held=true;return true,"Rehearsal paused."
        elseif k=="resume" and x.held then x.held=false;return true,"Rehearsal resumed."
        elseif k=="feature" and role=="host" and p.bracket and not x.held then
            local rows=ReadyMatches(p.bracket);for i,m in ipairs(rows)do if m.id==p.selected then x.featured=rows[i%#rows+1].id;break end end
            x.assignment=nil;x.ready=false;return true,"Featured local match changed."
        elseif k=="broadcast" and role=="host" and p.bracket then x.broadcast=not x.broadcast;return true,"Local broadcast view changed."
        elseif k=="cancel" and role=="host" and not x.bracket then local ok,why=x.engine.Cancel(x.id,h.guid);if ok then x.cancelled=true end;return ok,why
        elseif k=="leave" and role=="player" and not x.bracket then local ok,why=Deliver(peer.Action("L"));if ok and not peer.Status() then x.cancelled=true end;return ok,why end
        return false,"Follow the highlighted rehearsal step first."
    end
    function D.Finished()return x.finalized==true end
    function D.Cancelled()return x.cancelled==true end
    return D
end

