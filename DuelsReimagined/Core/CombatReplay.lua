local _,ns=...
if ns.Client and ns.Client.CombatReviewEnabled==false then return end
-- Read-only view of the existing Combat Review. All times are milliseconds.
-- Only the caller can supply a live, matched Dual Review for this revision.
local R={};ns.CombatReplay=R
local A=ns.CombatReviewAnalysis
local roles={[2]="Defense",[3]="Control",[4]="Healing"}
local function Mark(m,side,ms,key,row)
    local marks=m.marks
    marks[#marks+1]={ms=ms,side=side,key=key,row=row,order=#marks+1}
end
local function Append(m,r,side,offset,analysis)
    local lane=m.lanes[side]
    lane.start=offset;lane.finish=r.elapsed+offset
    local cut=r.gapAfter
    if cut and r.rows[cut] and r.rows[cut+1] then
        lane.left=r.rows[cut].ms+offset;lane.right=r.rows[cut+1].ms+offset
    end
    local majors={}
    for _,use in ipairs(analysis.uses) do
        if use.role==1 and use.knowledge then
            for _,tag in ipairs(use.knowledge.tags) do
                if tag=="major" then majors[use.id]=true;break end
            end
        end
    end
    for _,v in ipairs(analysis.activations) do
        local row=v.row
        local item={role=v.role,burst=majors[row.id],row=row,side=side,ms=row.ms+offset,order=#lane+1}
        lane[#lane+1]=item;m.events[#m.events+1]=item
        if roles[v.role] then Mark(m,side,item.ms,roles[v.role],row) end
    end
    for _,row in ipairs(r.rows) do
        if row.event=="interrupted" then
            Mark(m,side,row.ms+offset,"Interrupted cast",row);m.interrupted=true
        end
    end
    if A.Missing(r)>0 or cut then m.partial=true end
    local opener=lane[1]
    for _,window in ipairs(ns.BurstReview.Project(r,analysis).windows) do
        local at=window.start+offset
        if window.started or window.status=="activation" then
            Mark(m,side,at,"Burst",{id=window.id,ms=window.start,icon=window.icon})
            if opener and at==opener.ms and window.id==opener.row.id then opener=nil end
            if not m.burst or m.burst>at then m.burst=at end
        end
    end
    if opener and not roles[analysis.activations[1].role] then Mark(m,side,opener.ms,"Opening ability",opener.row) end
end
function R.CanCompare(a,b)
    if not a or not b or a==b or a.scope~="LOCAL" or b.scope~="LOCAL" or a.client~=b.client then return false end
    if a.historyOwner and b.historyOwner and a.historyOwner~=b.historyOwner then return false end
    if a.historyID and a.historyID==b.historyID then return false end
    local x,y=a.evidence or {},b.evidence or {}
    return x.class~=nil and x.class==y.class
end

-- Pick a replay highlight once, in the same time coordinates as the two
-- lanes. Never infer a hit, a cooldown's availability, or a reaction.
local function TurningPoint(m,start)
    local mine,other=m.lanes[1],m.lanes[2]
    local function Moment(kind,a,b)
        local lo,hi=a.ms,a.ms
        if b then lo=math.min(lo,b.ms);hi=math.max(hi,b.ms) end
        -- A distant comparison is still worth reading. Keep slow motion short.
        local first=math.max(0,(hi-lo<=5000 and lo or a.ms)-1500)
        local last=math.min(m.duration,(hi-lo<=5000 and hi or a.ms)+2600)
        return {kind=kind,a=a,b=b,first=first,last=last,key="Turning point"}
    end
    if m.partial or not start then return end
    if m.shared then
        local k,burst=1
        for _,v in ipairs(mine) do
            while other[k] and other[k].ms<=v.ms do
                local o=other[k]
                if o.burst and o.ms>=start then burst=o end
                k=k+1
            end
            if burst and v.role==2 and v.ms-burst.ms>=100 and v.ms-burst.ms<=5000 then
                return Moment("shared",v,burst)
            end
        end
    elseif m.ghost then
        if not m.aligned then return end
        local first,choice,priority={},nil,0
        for _,v in ipairs(other) do
            if v.ms>=start and not first[v.row.id] then first[v.row.id]=v end
        end
        for _,v in ipairs(mine) do
            local prior=first[v.row.id]
            if prior and v.ms>=start then
                first[v.row.id]=nil
                local rank=v.role==2 and 3 or v.burst and 2 or 1
                if rank>priority then choice=Moment("compare",v,prior);priority=rank end
            end
        end
        return choice
    end
    local prev,opening,burst
    for _,v in ipairs(mine) do
        if v.ms>=start then
            opening=opening or v
            if v.role==2 then
                local delta=prev and v.ms-prev.ms
                return Moment("defense",v,delta and delta>=100 and delta<=5000 and prev or nil)
            end
            if v.burst then burst=burst or v end
            prev=v
        end
    end
    if opening then return Moment(burst and "burst" or "opening",burst or opening) end
end

-- A ghost is always another validated character-local recording. Never
-- combine a shared opponent with a different duel, even during a late receipt.
function R.Build(record,analysis,pair,ghost)
    if ghost and not R.CanCompare(record,ghost) then ghost=nil end
    if ghost then pair=nil end
    local aligned=ghost and record.countdown and ghost.countdown and true or false
    local delta=aligned and (record.countdown-ghost.countdown)*1000
        or pair and (pair.localCountdown-pair.peerCountdown)*1000 or 0
    local offset=math.max(0,-delta)
    local m={lanes={{},{}},events={},marks={},offset=offset,duration=record.elapsed+offset,
        shared=pair~=nil,ghost=ghost~=nil,aligned=aligned}
    Append(m,record,1,offset,analysis or A.Analyze(record))
    if ghost then
        Append(m,ghost,2,delta+offset,A.Analyze(ghost))
        m.duration=math.max(m.duration,m.lanes[2].finish)
    elseif pair then
        -- Preserve the start of both countdowns. Do not shift either side
        -- to force equal duel lengths or infer a response from proximity.
        local other={client=record.client,rows=pair.rows,elapsed=pair.peerElapsed,
            restricted=pair.restricted,omitted=pair.omitted}
        -- J2 doesn't encode a gap position. Never join casts across one
        -- when the shared projection has been shortened.
        if (pair.omitted or 0)>0 and #pair.rows==256 then other.gapAfter=128 end
        Append(m,other,2,delta+offset,A.Analyze(other))
        m.duration=math.max(m.duration,pair.peerElapsed+delta+offset)
    end
    local countdown=pair and pair.localCountdown or record.countdown
    local start=countdown and countdown*1000+offset or not (ghost or pair) and offset
    m.turn=TurningPoint(m,start)
    table.sort(m.events,function(a,b)
        if a.ms~=b.ms then return a.ms<b.ms end
        if a.side~=b.side then return a.side<b.side end
        return a.order<b.order
    end)
    for i,item in ipairs(m.events) do item.index=i end
    m.playable=(#m.events>0 or m.interrupted==true) and m.duration>0
    if m.playable then
        Mark(m,1,m.lanes[1].finish,"Recording ended.")
        if ghost then Mark(m,2,m.lanes[2].finish,"Recording ended.") end
    end
    table.sort(m.marks,function(a,b)
        if a.ms~=b.ms then return a.ms<b.ms end
        return a.order<b.order
    end)
    -- Countdowns and slow starts can outlast the entire opening clip.
    local first=m.events[1] and m.events[1].ms or m.duration
    if m.marks[1] then first=math.min(first,m.marks[1].ms) end
    local opening=math.max(0,first-1500)
    m.clips={{key="Opening",first=opening,last=math.min(m.duration,opening+8000)}}
    if m.burst then
        m.clips[#m.clips+1]={key="Burst",first=math.max(0,m.burst-1800),last=math.min(m.duration,m.burst+4000)}
    end
    if m.duration>8000 then
        m.clips[#m.clips+1]={key="Final moments",first=m.duration-6500,last=m.duration}
    end
    return m
end
function R.Index(list,ms)
    local lo,hi=0,#list
    while lo<hi do
        local mid=math.floor((lo+hi+1)/2)
        if list[mid].ms<=ms then lo=mid else hi=mid-1 end
    end
    return lo
end
function R.At(lane,ms,focus)
    if lane.finish and ms>lane.finish then return nil end
    if lane.left and ms>lane.left and ms<lane.right then return nil,true end
    if focus and lane[focus.order]==focus then return focus end
    local index=R.Index(lane,ms)
    -- Stepping through a tie should not reveal a later item in that tie.
    while focus and index>0 and lane[index].index>focus.index do index=index-1 end
    local v=lane[index]
    if lane.right and ms>=lane.right and v and v.ms<lane.right then return nil end
    return v
end
function R.Step(m,ms,focus,direction)
    local n=focus and focus.index or R.Index(m.events,ms)
    if not focus and direction<0 and (n==0 or m.events[n].ms<ms) then n=n+1 end
    return m.events[n+direction]
end
-- Clip times are in the same coordinates as the playhead. User-selected
-- boundaries may be anywhere, including between two casts.
function R.Clip(m,ms)
    return {first=math.max(0,ms-3000),last=math.min(m.duration,ms+3000)}
end
function R.Advance(pos,delta,section,duration,loop)
    local lo,hi=section and section.first or 0,section and section.last or duration
    local at=pos+delta
    if at<hi then return at,false end
    if loop and hi>lo then return lo+(at-lo)%(hi-lo),false end
    return hi,true
end
-- Suggestions are private and based only on what was actually recorded.
-- No uptime claims, guesses about who interrupted, or advice on live actions.
function R.Insights(r,a,L,F)
    local result={}
    if r.scope~="LOCAL" then return result end
    local function Add(row,text)
        result[#result+1]={ms=row.ms,text=text}
    end
    local function Time(ms)return F("%.2fs",ms/1000) end
    local function Name(row)return row.name or F("Spell %s",tostring(row.id)) end
    local first,second=a.activations[1],a.activations[2]
    local complete=A.Missing(r)==0
    if first and second and complete and first.row.ms<second.row.ms then
        Add(first.row,F("You opened with %s and used %s %s later.",Name(first.row),Name(second.row),Time(second.row.ms-first.row.ms)))
    end
    local defense=A.FirstDefense(r,a)
    if defense and complete then
        Add(defense,F("Your first defensive was %s at %s. What were you reacting to?",Name(defense),Time(defense.ms)))
    end
    for _,row in ipairs(r.rows) do
        if row.event=="interrupted" then
            Add(row,F("Your %s cast stopped at %s. Watch what happened just before it.",Name(row),Time(row.ms)))
            break
        end
    end
    if #result<3 and complete then
        local burst=ns.BurstReview.Project(r,a)
        for _,w in ipairs(burst.windows) do
            if w.started or w.status=="activation" then
                Add({ms=w.start},F("Burst ability at %s. Which spells did you follow it with?",Time(w.start)))
                break
            end
        end
    end
    if #result==0 and first then
        Add(first.row,F("Watch %s at %s. What would you try next time?",Name(first.row),Time(first.row.ms)))
    end
    return result
end

-- Read a bounded set once per selection. Keep aggregate numbers, never
-- references to archived recordings. Recent and bookmarked copies share IDs.
function R.StatsJob(record,settings)
    local e=record.evidence or {}
    local forever=record.client=="forever"
    if record.scope~="LOCAL" or not e.class or not settings.GetAcademyReviewIDs then return end
    if (forever and not e.build) or (not forever and not e.spec) then return end
    local seen,ids={},{}
    for _,saved in ipairs({false,true}) do
        for _,id in ipairs(settings.GetAcademyReviewIDs(saved)) do
            if not seen[id] then ids[#ids+1]=id;seen[id]=true end
        end
    end
    table.sort(ids,function(a,b)return a>b end)
    local stats={count=0,spells={}}
    local i=0
    return function()
        i=i+1
        local r=ids[i] and settings.GetAcademyReviewByID(ids[i])
        local x=r and r.evidence
        local matches=x and (forever and x.build==e.build or not forever and x.spec==e.spec)
        if matches and x.class==e.class and r.scope=="LOCAL" and r.client==record.client
            and not (record.historyOwner and r.historyOwner and record.historyOwner~=r.historyOwner)
            and A.Missing(r)==0 and not r.gapAfter and r.elapsed>0 and #r.rows>0 then
            stats.count=stats.count+1
            local _,channels=A.Channels(r)
            local pairs=A.ExecutePairs(r)
            for index,row in ipairs(r.rows) do
                if A.IsActivation(r,row,index,channels,pairs) then
                    local spell=stats.spells[row.id]
                    if not spell then
                        spell={duels=0,total=0,sum=0,early=row.ms,late=row.ms}
                        stats.spells[row.id]=spell
                    end
                    spell.total=spell.total+1
                    if spell.last~=i then
                        spell.last=i;spell.duels=spell.duels+1;spell.sum=spell.sum+row.ms
                        spell.early=math.min(spell.early,row.ms);spell.late=math.max(spell.late,row.ms)
                    end
                end
            end
        end
        if i>=math.min(20,#ids) then return stats end
    end
end

-- Stable clusters instead of creating one permanent frame per cast.
function R.Clusters(lane,spacing)
    local result={}
    for _,v in ipairs(lane) do
        local b=result[#result]
        if not b or v.ms-b.ms>=spacing or (lane.right and v.ms>=lane.right and b.ms<lane.right) then
            b={ms=v.ms};result[#result+1]=b
        end
        b[#b+1]=v
    end
    return result
end
