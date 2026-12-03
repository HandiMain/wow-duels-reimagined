local _,ns=...
-- Read-only Match History projection. Existing history and Rivalries own evidence.
local H={};ns.HistoryRecap=H
H.Periods={"All time","Today (UTC)","Last 7 days","Last 30 days"}
local outcomes={won="Win",lost="Loss",fled="Fled",they_fled="Opponent fled",unknown="Unknown"}
local function ValidTime(t) return type(t)=="number" and t>=1 and t<=4102444800 and t==math.floor(t) end
function H.Class(row) return row.opponentClass or (row.identity and row.identity.class) end
function H.Date(row)
    if not ValidTime(row.time) or type(date)~="function" then return "—" end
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
    if opts.period and opts.period~="All time" then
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
