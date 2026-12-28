local _,ns=...
-- Read-only Match History projection. Existing history and Rivalries own evidence.
local H={};ns.HistoryRecap=H
H.Periods={"All time","Today (UTC)","Last 7 days","Last 30 days"}
local outcomes={won="Win",lost="Loss",fled="Fled",they_fled="Opponent fled",unknown="Unknown"}
local function ValidTime(t) return type(t)=="number" and t>=1 and t<=4102444800 and t==math.floor(t) end
-- Calendar keys are UTC epoch days, not local-midnight timestamps.
local function Day(t) return ValidTime(t) and math.floor(t/86400) or nil end
local function ValidDay(d) return type(d)=="number" and d>=0 and d<=47482 and d==math.floor(d) end
local function Parts(d)
    if not ValidDay(d) or type(date)~="function" then return nil end
    local ok,p=pcall(date,"!*t",d*86400)
    if ok and type(p)=="table" and type(p.year)=="number" and type(p.month)=="number" and type(p.day)=="number" then return p end
end
local function Leap(y)return y%4==0 and (y%100~=0 or y%400==0)end
local function BeforeYear(y)
    local n=y-1
    return n*365+math.floor(n/4)-math.floor(n/100)+math.floor(n/400)
end
function H.CalendarMonth(y,m)
    if type(y)~="number" or type(m)~="number" or y%1~=0 or m%1~=0 or y<1970 or y>2100 or m<1 or m>12 then return nil end
    local lengths={31,Leap(y) and 29 or 28,31,30,31,30,31,31,30,31,30,31}
    local first=BeforeYear(y)-BeforeYear(1970)
    for i=1,m-1 do first=first+lengths[i] end
    return {days=lengths[m],offset=(first+3)%7,first=first}
end
function H.DayLabel(d)
    local p=Parts(d)
    if not p then return nil end
    return string.format("%02d %s %04d",p.day,({"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"})[p.month],p.year)
end
function H.InDay(row,day) return ValidDay(day) and Day(row.time)==day end
local function GroupInDay(group,day)
    for _,row in ipairs(group.members or {}) do if H.InDay(row,day) then return true end end
    return false
end
function H.GroupPeriod(groups,period,asOf,day)
    if day~=nil then
        local out={}
        if not ValidDay(day) then return out,"Date filter unavailable" end
        for _,group in ipairs(groups or {}) do if GroupInDay(group,day) then out[#out+1]=group end end
        return out
    end
    if not period or period=="All time" then return groups end
    if not ValidTime(asOf) then return {},"Date filter unavailable" end
    local days=period=="Today (UTC)" and 1 or period=="Last 7 days" and 7 or 30
    local since=(math.floor(asOf/86400)-days+1)*86400
    local out={}
    for _,group in ipairs(groups or {}) do if ValidTime(group.time) and group.time>=since and group.time<=asOf then out[#out+1]=group end end
    return out
end
-- Counts are derived from retained records only. Group views use member
-- dates, so a session spanning midnight remains intact on either day.
function H.RecordedCalendar(data,rows,selected)
    if type(data)~="table" or data.scope~="LOCAL" or data.storageReason then return nil end
    local now=Day(data.asOf)
    if not now then return nil end
    local counts,seen={},{}
    local first,last
    local function Add(row)
        local d=Day(row.time)
        if not d or d>now or type(row.id)~="string" or seen[row.id] then return end
        seen[row.id]=true;counts[d]=(counts[d] or 0)+1
        first=math.min(first or d,d);last=math.max(last or d,d)
    end
    for _,row in ipairs(rows or {}) do
        if row.members then for _,member in ipairs(row.members) do Add(member) end else Add(row) end
    end
    local start=counts[selected] and selected or last or now
    local parts,minimum,maximum=Parts(start),Parts(first or now),Parts(last or now)
    if not parts or not minimum or not maximum then return nil end
    return {parts=parts,minimum=minimum,maximum=maximum,counts=counts,selected=selected,month=H.CalendarMonth}
end
function H.Class(row) return row.opponentClass or (row.identity and row.identity.class) end
function H.Date(row)
    if not ValidTime(row.time) or type(date)~="function" then return "—" end
    if ns.Localization and ns.Localization.Date then return ns.Localization.Date("!%d %b %y %H:%M",row.time) or "—" end
    local ok,s=pcall(date,"!%d %b %y %H:%M",row.time)
    return ok and type(s)=="string" and s or "—"
end
local function Name(row)
    local v=row.identity or {}
    return tostring(v.name or "").." "..tostring(v.fullName or "").." "..tostring(v.realm or "").." "..tostring(row.peer or "")
end
function H.Filter(data,opts)
    local result,summary={}, {total=0,wins=0,losses=0}
    local query=(opts.query or ""):lower()
    local since,untilTime
    if opts.day~=nil then
        if not ValidDay(opts.day) then return result,summary,"Date filter unavailable" end
    elseif opts.period and opts.period~="All time" then
        if not ValidTime(data.asOf) then return result,summary,"Date filter unavailable" end
        untilTime=data.asOf
        local days=opts.period=="Today (UTC)" and 1 or opts.period=="Last 7 days" and 7 or 30
        since=(math.floor(untilTime/86400)-days+1)*86400
    end
    local seen={}
    for _,r in ipairs(data.matches or {}) do
        if type(r.id)=="string" and not seen[r.id] then
            seen[r.id]=true
            local category=not opts.kind or opts.kind=="All duels" or r.category==opts.kind or
                (opts.kind=="Ranked" and r.confirmed and r.category=="Rating capped")
            if category and (not opts.outcome or opts.outcome=="All outcomes" or outcomes[r.outcome]==opts.outcome)
                and (not opts.class or opts.class=="All classes" or H.Class(r)==opts.class or opts.class=="Unknown class" and not H.Class(r))
                and (opts.day==nil or H.InDay(r,opts.day))
                and (not since or ValidTime(r.time) and r.time>=since and r.time<=untilTime)
                and Name(r):lower():find(query,1,true) then
                result[#result+1]=r;summary.total=summary.total+1
                -- Same result conventions as the existing PersonalHistory summary.
                if r.outcome=="won" or r.outcome=="they_fled" then summary.wins=summary.wins+1
                elseif r.outcome=="lost" or r.outcome=="fled" then summary.losses=summary.losses+1 end
            end
        end
    end
    if summary.wins+summary.losses>0 then summary.winRate=summary.wins/(summary.wins+summary.losses) end
    local key=opts.sort
    if key and key~="recent" then
        local function Value(r)
            if key=="opponent" then return Name(r):lower() end
            if key=="time" then return ValidTime(r.time) and r.time or nil end
            return r[key]
        end
        table.sort(result,function(a,b)
            local x,y=Value(a),Value(b)
            if x==nil then return y==nil and a.id<b.id end
            if y==nil then return true end
            if x==y then return a.id<b.id end
            if opts.ascending then return x<y end
            return x>y
        end)
    end
    return result,summary
end

-- Encounter groups are a read-only projection of the original newest-first
-- observation sequence. Build BEFORE applying filters or presentation sorts.
local function EncounterEligible(row)
    -- Historical Showdown rounds and mutually agreed practice share the
    -- same rankReason; keep those ambiguous observations individual.
    return row.kind=="standard" and row.rankReason~="practice_agreed"
        and type(row.peer)=="string" and row.peer~="" and ValidTime(row.time)
        and type(row.duration)=="number" and row.duration>=0
        and row.duration<=row.time
end
function H.EncounterIndex(matches)
    local byId,run,seen={},nil,{}
    local function Finish()
        if run and #run>1 then
            local group={id="encounter:"..run[#run].id,members=run}
            for _,row in ipairs(run) do byId[row.id]=group end
        end
        run=nil
    end
    for _,row in ipairs(matches or {}) do
        if type(row.id)=="string" and not seen[row.id] then
            seen[row.id]=true
            if EncounterEligible(row) then
                local previous=run and run[#run]
                local gap=previous and previous.time-previous.duration-row.time
                if previous and previous.peer==row.peer and gap>=0 and gap<=900 then
                    run[#run+1]=row
                else Finish();run={row} end
            else Finish() end
        end
    end
    Finish()
    return byId
end

-- Preserve every filtered duel, in the requested group order. Members of
-- an encounter stay newest-first even when the table is sorted by another
-- column. Group totals reflect only the active filters.
function H.EncounterRows(filtered,index,openGroup)
    local display,children,groups={},{},{}
    for _,row in ipairs(filtered or {}) do
        local group=index[row.id]
        if not group then display[#display+1]=row
        else
            local entry=groups[group.id]
            if not entry then
                entry={id=group.id,encounter=true,peer=row.peer,
                    total=#group.members,matches={},wins=0,losses=0,unknown=0}
                groups[group.id]=entry;display[#display+1]=entry
            end
            entry.matches[row.id]=true
        end
    end
    local out={}
    for _,item in ipairs(display) do
        if not item.encounter then out[#out+1]=item
        else
            local members={}
            local group
            -- All grouped matches point to the same original encounter.
            for id in pairs(item.matches) do group=index[id];break end
            for _,row in ipairs(group.members) do
                if item.matches[row.id] then
                    members[#members+1]=row
                    if row.outcome=="won" or row.outcome=="they_fled" then item.wins=item.wins+1
                    elseif row.outcome=="lost" or row.outcome=="fled" then item.losses=item.losses+1
                    else item.unknown=item.unknown+1 end
                end
            end
            local first,last=members[1],members[#members]
            item.identity=first.identity;item.opponentClass=first.opponentClass
            item.time=first.time;item.duration=first.time-last.time+last.duration
            item.count=#members;item.category="Encounter"
            item.matches=nil;item.open=openGroup==item.id
            out[#out+1]=item
            if item.open then for _,row in ipairs(members) do
                out[#out+1]=row;children[row.id]=true
            end end
        end
    end
    return out,children,groups
end

-- Historical sessions: newest-first recorded sequence, 20-minute gap between
-- older completion and newer observed start. Invalid or overlapping times
-- split groups rather than fabricate elapsed time. All ordinary recorded
-- standard/unclassified observations remain distinct; no rank mutation.
function H.SessionGroups(matches)
    local out,run,seen,omitted={},nil,{},0
    local function Finish()
        if not run then return end
        local first,last=run.members[1],run.members[#run.members]
        run.id="session:"..last.id;run.time=first.time;run.start=last.time-last.duration
        run.duration=run.time-run.start
        run.total=#run.members;run.opponents=0
        for _ in pairs(run.peers) do run.opponents=run.opponents+1 end
        run.peers=nil
        if run.wins+run.losses>0 then run.winRate=run.wins/(run.wins+run.losses) end
        out[#out+1]=run;run=nil
    end
    for _,row in ipairs(matches or {}) do
        if type(row.id)=="string" and not seen[row.id] then
            seen[row.id]=true
            local eligible=(row.kind=="standard" or row.kind=="unclassified") and ValidTime(row.time)
                and type(row.duration)=="number" and row.duration>=0 and row.duration<row.time
            if not eligible then Finish();omitted=omitted+1
            else
                local previous=run and run.members[#run.members]
                local gap=previous and previous.time-previous.duration-row.time
                if not previous or gap<0 or gap>1200 then
                    Finish();run={members={},peers={},wins=0,losses=0,unknown=0}
                end
                run.members[#run.members+1]=row
                if type(row.peer)=="string" and row.peer~="" then run.peers[row.peer]=true end
                if row.outcome=="won" or row.outcome=="they_fled" then run.wins=run.wins+1
                elseif row.outcome=="lost" or row.outcome=="fled" then run.losses=run.losses+1
                else run.unknown=run.unknown+1 end
            end
        end
    end
    Finish();return out,omitted
end
function H.SessionPeriod(groups,period,asOf,day)
    return H.GroupPeriod(groups,period,asOf,day)
end

-- Resolve outcome tiles by canonical record ID within the selected session.
-- A stale/missing record must never open another duel.
function H.SessionSelection(session,id,index)
    if type(session)~="table" or type(id)~="string" then return nil end
    for _,row in ipairs(session.members or {}) do
        if row.id==id then
            local group=index and index[id]
            return row,group and group.id or nil
        end
    end
end

function H.ShowdownRows(data,archive)
    local matches,out={},{}
    for _,row in ipairs(data.matches or {}) do matches[row.id]=row end
    for i=#(archive or {}),1,-1 do
        local src=archive[i]
        local group={id="showdown:"..src.rounds[1].id,peer=src.peer,bestOf=src.bestOf,members={},wins=0,losses=0}
        local valid=true
        for _,round in ipairs(src.rounds) do
            local row=matches[round.id]
            if not row or row.peer~=src.peer or row.outcome~=round.outcome then valid=false;break end
            group.members[#group.members+1]=row
            if row.outcome=="won" then group.wins=group.wins+1 else group.losses=group.losses+1 end
        end
        if valid then
            local first,last=group.members[1],group.members[#group.members]
            group.identity=last.identity or first.identity
            group.time=last.time
            if ValidTime(first.time) and ValidTime(last.time) and type(first.duration)=="number"
                and first.duration>=0 and first.duration<first.time and last.time>=first.time then
                group.duration=last.time-first.time+first.duration
            end
            group.outcome=group.wins>group.losses and "won" or "lost"
            out[#out+1]=group
        end
    end
    return out
end
