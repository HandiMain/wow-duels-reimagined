local _,ns=...
-- Wording and presentation policy only. The existing Notifications owner
-- retains its single bounded queue, timers, audio, and lifecycle.
local C={};ns.NotificationContent=C
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) end
    return region
end
C.Text,C.Format,C.BindText=Tr,Fmt,BindText
function C.Title(m)
    return m.version and Fmt("Version %s reported",m.version) or Tr(m.title or "Notification")
end
function C.Body(m)
    if m.version and m.mine then return Fmt("You have %s. Two peers report a newer version.\nCheck the official release page.",m.mine) end
    return m.localizedBody and (m.body or "") or Tr(m.body or "")
end
function C.RatingText(m)
    if m.placement and m.gain<=0 then return Fmt("%d rating total",m.rating) end
    return m.rating and Fmt("+%d rating • %d total",m.gain,m.rating) or Fmt("+%d rating",m.gain)
end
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
        if row.id=="begin" then return Tr("You've completed your first recorded duel.")
        elseif row.id=="first" then return Tr("You've recorded your first victory.")
        elseif row.id=="rematch" then return Tr("You won after losing to the same opponent.")
        elseif num(n) and n>0 and n%1==0 then
            local spec=row.description or ""
            if spec=="Complete "..n.." duels." then return Fmt("You've completed %d duels.",n) end
            if spec=="Win "..n.." duels." then return Fmt("You've won %d duels.",n) end
            if spec=="Win "..n.." consecutive duels." then return Fmt("You've reached a %d-duel winning streak.",n) end
            if row.category=="Challenges" and num(row.progress) and row.progress>=n then
                return Fmt("%s Completed: %d / %d.",Tr(spec),n,n)
            end
        end
    end
    return Tr(row.description or "")
end
function C.WarningWords(m)
    -- Only established event types get advice. No invented cause or
    -- automatic ranked warnings from mere target/range changes.
    local body=C.Body(m)
    if m.warningAction=="reconnect" then return Fmt("%s Wait for their return.",body),body
    elseif m.warningAction=="bracket" then return Fmt("%s Check the bracket.",body),body
    elseif m.warningAction=="history" then return Fmt("%s Check Match History.",body),body end
    return body,body
end
function C.Words(m)
    local out={}
    if m.kind=="achievement" and m.achievement then
        local row=m.achievement
        local words=C.AchievementWords(row)
        local reward=m.rewardText and Fmt("Unlocked: %s",m.rewardText) or nil
        local group=m.related and #m.related>0 and Fmt("+%d related achievements",#m.related) or nil
        local full=words
        if reward then full=full.."\n"..reward end
        if group then full=full.."\n"..group end
        add(out,full)
        if reward and group then add(out,reward.."\n"..group) end
        if reward then add(out,reward) end
        if group then add(out,group.."\n"..words);add(out,group) end
        add(out,words);add(out,Tr(row.description))
        if row.category=="Challenges" and row.earned and num(row.target) and row.target>0 then
            add(out,Fmt("Completed: %d / %d",row.target,row.target))
        end
        return out,full
    elseif m.kind=="warning" then
        local full,short=C.WarningWords(m)
        add(out,full);add(out,short);return out,full
    end
    local body=C.Body(m);add(out,body);return out,body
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
    elseif m.kind=="tournament" and m.advancement then return 2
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
-- Preserve all existing default timings; allow a longer accepted custom
-- clip its bounded duration plus the same two-second reading tail.
function C.AudioBase(base,seconds)
    if not num(seconds) or seconds<=0 then return base end
    return math.max(base,math.min(10,seconds)+2)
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
        or row.kind~="standard" or (row.outcome~="won" and row.outcome~="lost") or row.category~="Ranked" or row.confirmed~=true
        or not num(row.delta) or not num(row.before) or not num(row.after)
        or row.delta~=row.after-row.before or a.season~=b.season or a.rating~=row.before
        or b.rating~=row.after or b.games~=a.games+1 or not a.rank or not b.rank
        or b.rank.provisional~=false or a.rank.label==b.rank.label then return nil end
    local placement=a.rank.provisional==true
    -- First rank can be earned by a settled loss. Ordinary promotions
    -- still require a confirmed positive victory; never celebrate demotion.
    if not placement and (row.outcome~="won" or row.delta<=0) then return nil end
    local context="Congratulations!"
    if placement then context="Rank earned this season!"
    elseif num(a.peakRating) and b.rating>a.peakRating and b.peakRating==b.rating then context="New season rating peak!"
    elseif a.peakRank and not a.peakRank.provisional and a.peakRank.label==b.rank.label then context="Back to your season-best rank!" end
    return {id="promotion:"..row.id,kind="promotion",oldRank=copy(a.rank),newRank=copy(b.rank),
        gain=row.delta,rating=b.rating,season=b.season,rankContext=context,placement=placement}
end
-- A stale queued promotion may still navigate, but cannot celebrate a
-- different rank or season. Compare the canonical rank identity.
function C.RankArrivalMatches(rank,season,display,displaySeason,currentSeason)
    return type(rank)=="table" and type(display)=="table"
        and type(season)=="number" and season>0 and season==displaySeason and season==currentSeason
        and rank.provisional==false and display.provisional==false
        and type(rank.name)=="string" and rank.name==display.name
        and rank.division==display.division and rank.label==display.label
end
-- Pure visual policy: never modifies priority, evidence or queue lifetime.
function C.Intensity(m)
    if m.kind=="promotion" then return m.placement and 3 or 2 end
    if m.kind=="record" then return 2 end
    if m.kind=="tournament" and m.advancement then return 2 end
    if m.kind=="achievement" and m.achievement then
        local rarity=m.achievement.rarity
        if not num(rarity) then return 1 end
        if rarity>=5 then return 3 end
        if rarity>=3 then return 2 end
    end
    return 1
end
-- Own completed non-bye bracket wins only, never infer from a ready seat.
-- Each returned row is derived from the accepted tournament projection.
function C.Advancements(p)
    local out={}
    if type(p)~="table" or p.scope~="TOURNAMENT" or p.role~="player"
        or p.broadcast or p.state~="competing" or type(p.member)~="table" or type(p.member.guid)~="string"
        or type(p.bracket)~="table" or p.bracket.state~="running"
        or type(p.bracket.rounds)~="table" then return out end
    local guid=p.member.guid
    local total=#p.bracket.rounds
    for i,round in ipairs(p.bracket.rounds) do
        if i<total then
            for _,m in ipairs(round) do
                if m.state=="done" and not m.bye and m.winner==guid
                    and (m.a==guid or m.b==guid) and type(m.id)=="string" then
                    local left=total-i
                    local label=left==1 and "Final qualified" or left==2 and "Semifinal qualified"
                        or left==3 and "Quarterfinal qualified" or "Next round qualified"
                    out[#out+1]={id=m.id,label=label,round=i+1,total=total}
                end
            end
        end
    end
    return out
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
    elseif m.productionTournament and (m.warningAction=="bracket" or m.advancement) then return "tournaments" end
end
function C.Tooltip(m)
    if not m then return nil end
    local _,detail=C.Words(m)
    local title=m.achievement and Tr(m.achievement.title) or m.newRank and Tr(m.newRank.label) or C.Title(m)
    if m.kind=="promotion" then detail=Tr(m.rankContext or "Rank promotion").."\n"..C.RatingText(m) end
    if m.related then
        for _,r in ipairs(m.related)do
            detail=detail.."\n"..(r.rewardText and Fmt("%s — Unlocked: %s",Tr(r.achievement.title),r.rewardText) or Tr(r.achievement.title))
        end
    end
    if C.Destination(m) then detail=detail.."\n"..Tr("Click to open.") end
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
