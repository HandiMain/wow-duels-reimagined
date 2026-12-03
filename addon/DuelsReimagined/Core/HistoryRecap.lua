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
