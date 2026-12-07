local _,ns=...
-- Wording and presentation policy only. The existing Notifications owner
-- retains its single bounded queue, timers, audio, and lifecycle.
local C={};ns.NotificationContent=C
local function num(v)return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function copy(t)
    local result={}
    for k,v in pairs(t or {}) do
        if type(v)=="table" then result[k]=copy(v)
        elseif type(v)=="string" or type(v)=="number" or type(v)=="boolean" then result[k]=v end
    end
    return result
end
C.Snapshot=copy
-- Match-ready is an action notice, not an archived result. Only the exact
-- armed assignment from the current tournament projection can justify it.
function C.TournamentReadyKey(p)
    if type(p)~="table" or p.scope~="TOURNAMENT" or p.role~="player"
        or p.broadcast or p.held or p.offline or p.observedDuel or p.state~="competing"
        or type(p.event)~="table" or type(p.event.id)~="string"
        or not p.bracket or p.bracket.state~="running"
        or not p.match or p.match.id~=p.selected or p.seat~="armed"
        or p.assignmentStatus~="Both players ready" or type(p.readyAssignment)~="string" then return nil end
    return p.readyAssignment,p.event.id
end
local function add(out,text)
    if type(text)~="string" or text=="" then return end
    for _,v in ipairs(out)do if v==text then return end end
    out[#out+1]=text
end
function C.AchievementWords(row)
    if not row then return "" end
    if row.earned and not row.hidden and not row.unavailable and not row.testOnly then
        local n=row.target
        if row.id=="begin" then return "You've completed your first recorded duel."
        elseif row.id=="first" then return "You've recorded your first victory."
        elseif row.id=="rematch" then return "You won after losing to the same opponent."
        elseif num(n) and n>0 and n%1==0 then
            local spec=row.description or ""
            if spec=="Complete "..n.." duels." then return string.format("You've completed %d duels.",n) end
            if spec=="Win "..n.." duels." then return string.format("You've won %d duels.",n) end
            if spec=="Win "..n.." consecutive duels." then return string.format("You've reached a %d-duel winning streak.",n) end
            if row.category=="Challenges" and num(row.progress) and row.progress>=n then
                return spec.." Completed: "..n.." / "..n.."."
            end
        end
    end
    return row.description or ""
end
function C.WarningWords(m)
    -- Only established event types get advice. No invented cause or
    -- automatic ranked warnings from mere target/range changes.
    local body=m.body or ""
    if m.warningAction=="reconnect" then return body.." Wait for their return.",body
    elseif m.warningAction=="bracket" then return body.." Check the bracket.",body
    elseif m.warningAction=="history" then return body.." Check Match History.",body end
    return body,body
end
function C.Words(m)
    local out={}
    if m.kind=="achievement" and m.achievement then
        local row=m.achievement
        local words=C.AchievementWords(row)
        local reward=m.rewardText and ("Unlocked: "..m.rewardText) or nil
        local group=m.related and #m.related>0 and ("+"..#m.related.." related achievements") or nil
        local full=words
        if reward then full=full.."\n"..reward end
        if group then full=full.."\n"..group end
        add(out,full)
        if reward and group then add(out,reward.."\n"..group) end
        if reward then add(out,reward) end
        if group then add(out,group.."\n"..words);add(out,group) end
        add(out,words);add(out,row.description)
        if row.category=="Challenges" and row.earned and num(row.target) and row.target>0 then
            add(out,"Completed: "..row.target.." / "..row.target)
        end
        return out,full
    elseif m.kind=="warning" then
        local full,short=C.WarningWords(m)
        add(out,full);add(out,short);return out,full
    end
    add(out,m.body or "");return out,m.body or ""
end
-- Use the shared typography fitter, then choose a shorter *whole sentence*
-- only when client text measurement says the preferred wording clips.
-- The full snapshot remains available in the existing tooltip.
function C.Fit(label,choices,w,h,min,wrap)
    if ns.Style and ns.Style.ConstrainText then ns.Style.ConstrainText(label,w,h,min,wrap==true) end
    for i,text in ipairs(choices) do
        label:SetText(text)
        if type(label.IsTruncated)~="function" then return end
        local ok,truncated=pcall(label.IsTruncated,label)
        if not ok or (issecretvalue and issecretvalue(truncated)) or truncated~=true or i==#choices then return end
    end
    if #choices==0 then label:SetText("") end
end
function C.Priority(m)
    if m.kind=="warning" then return 4
    elseif m.kind=="promotion" or m.personalTournament then return 3
    elseif m.kind=="achievement" or m.kind=="record" or m.kind=="tournament" then return 2 end
    return 1
end
function C.Insert(queue,m)
    local p=C.Priority(m)
    -- FIFO within priority; never preempt the displayed card.
    if #queue>=8 then
        local last=queue[#queue]
        -- An action-blocking alert may replace a waiting update hint, not
        -- a previously earned achievement/reward.
        if p>1 and C.Priority(last)==1 then table.remove(queue,#queue)
        else return false end
    end
    for i,v in ipairs(queue)do
        if C.Priority(v)<p then table.insert(queue,i,m);return true end
    end
    queue[#queue+1]=m;return true
end
function C.Duration(m,base)
    if m.kind=="promotion" or m.kind=="record" then return base end
    local _,full=C.Words(m)
    -- Preserve the measured audio-plus-tail minimum. Longer real content
    -- gets bounded additional reading time, not an unbounded toast.
    local extra=math.max(0,math.min(4,math.ceil((#full-100)/55)))
    if m.kind=="warning" and m.warningAction then extra=math.max(1,extra) end
    return base+extra
end
-- Safe, detached rank evidence from the existing season profile projection.
function C.RankSnapshot(profile,season)
    if type(profile)~="table" or not num(season) or season<=0 or not num(profile.rating)
        or type(profile.rank)~="table" or type(profile.rank.label)~="string"
        or not profile.stats or not num(profile.stats.games) then return nil end
    return {season=season,rating=profile.rating,rank=copy(profile.rank),peakRating=profile.peakRating,
        peakRank=profile.peakRank and copy(profile.peakRank),games=profile.stats.games}
end
function C.Promotion(notice,latest)
    local a,b=notice and notice.rankBefore,latest and latest.rank
    local row=latest and latest.row
    if not a or not b or not row or latest.me~=notice.me or latest.client~=notice.client or row.id~=notice.id
        or row.kind~="standard" or row.outcome~="won" or row.category~="Ranked" or row.confirmed~=true
        or not num(row.delta) or row.delta<=0 or not num(row.before) or not num(row.after)
        or row.delta~=row.after-row.before or a.season~=b.season or a.rating~=row.before
        or b.rating~=row.after or b.games~=a.games+1 or not a.rank or not b.rank
        or b.rank.provisional~=false or a.rank.label==b.rank.label then return nil end
    local context="Congratulations!"
    if a.rank.provisional==true then context="Rank earned this season!"
    elseif num(a.peakRating) and b.rating>a.peakRating and b.peakRating==b.rating then context="New season rating peak!"
    elseif a.peakRank and not a.peakRank.provisional and a.peakRank.label==b.rank.label then context="Back to your season-best rank!" end
    return {id="promotion:"..row.id,kind="promotion",oldRank=copy(a.rank),newRank=copy(b.rank),
        gain=row.delta,rating=b.rating,rankContext=context}
end
function C.Destination(m,reward)
    if not m or m.preview or m.simulated or m.testTournament or m.privateTest then return nil end
    if m.kind=="achievement" and m.achievement then
        if reward and m.rewardTarget then return m.rewardTarget end
        if m.achievement.category=="Challenges" then return "challenges" end
        return "achievement",m.achievement.id
    elseif m.kind=="promotion" then return "profile"
    elseif m.kind=="record" then return "profile"
    elseif m.version then return "patchnotes"
    elseif m.productionTournament and m.warningAction=="bracket" then return "tournaments" end
end
function C.Tooltip(m)
    if not m then return nil end
    local _,detail=C.Words(m)
    local title=m.achievement and m.achievement.title or m.newRank and m.newRank.label or m.title or "Notification"
    if m.kind=="promotion" then detail=(m.rankContext or "Rank promotion").."\n+"..m.gain.." rating"..(m.rating and (" • "..m.rating.." total") or "") end
    if m.related then
        for _,r in ipairs(m.related)do
            detail=detail.."\n"..r.achievement.title..(r.rewardText and (" — Unlocked: "..r.rewardText) or "")
        end
    end
    if C.Destination(m) then detail=detail.."\nClick to open." end
    return {title=title,detail=detail,outsideWindow=true}
end
-- Group newly observed same-category milestones from the same dated
-- evaluation only. Never claim a common duel solely from a timestamp.
function C.Relate(batch,m)
    local a=m.achievement
    if not m.preview and a and not a.testOnly and num(a.earnedAt) then
        for _,v in ipairs(batch) do
            local b=v.achievement
            if b and not v.preview and b.category==a.category and a.earnedAt==b.earnedAt then
                v.related=v.related or {}
                if #v.related>=3 then break end
                v.related[#v.related+1]=m
                v.combinedPoints=(v.combinedPoints or b.points)+a.points
                return
            end
        end
    end
    batch[#batch+1]=m
end
