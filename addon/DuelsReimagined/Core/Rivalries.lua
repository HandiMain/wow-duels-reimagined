local _,ns=...
-- Read-only head-to-head projection, shared evidence and filter policy.
local R={};ns.Rivalries=R
R.MIN_ENCOUNTERS=5
local function KnownPeer(v,me)
    return type(v)=="string" and v~="" and v~=me and #v<=128
end
local function More(a,b)
    if a.total~=b.total then return a.total>b.total end
    return a.id<b.id
end
local function RateLess(a,b)
    local x,y=a.wins*b.total,b.wins*a.total
    if x~=y then return x<y end
    return More(a,b)
end
local function RateMore(a,b)
    local x,y=a.wins*b.total,b.wins*a.total
    if x~=y then return x>y end
    return More(a,b)
end
function R.Evaluate(data,filter)
    if filter~="Ranked" and filter~="Unranked" then filter="All Duels" end
    local out={rows={},byId={},filter=filter,highlights={}}
    if type(data)~="table" or (data.scope~="LOCAL" and data.scope~="SIMULATED") or data.storageReason then
        out.reason="Rivalry history unavailable";return out
    end
    if data.scope=="LOCAL" and data.recordingDisabled then
        out.reason="Duel recording is not active";return out
    end
    local seen={}
    local matches=data.matches or {}
    -- Shared view is newest first. Process backwards for actual streak order.
    for i=#matches,1,-1 do
        local m=matches[i]
        if type(m)=="table" and type(m.id)=="string" and not seen[m.id] then
            seen[m.id]=true
            local peer=m.peer
            if KnownPeer(peer,data.me) and m.kind=="standard" and ns.PersonalRecords.MatchFilter(m,filter) then
                local row=out.byId[peer]
                if m.outcome=="won" or m.outcome=="lost" then
                    if not row then
                        row={id=peer,total=0,wins=0,losses=0,streak=0,bestWin=0,bestLoss=0,recent={}}
                        out.byId[peer]=row;out.rows[#out.rows+1]=row
                    end
                    row.total=row.total+1
                    if m.outcome=="won" then
                        row.wins=row.wins+1;row.streak=math.max(0,row.streak)+1
                        row.bestWin=math.max(row.bestWin,row.streak)
                    else
                        row.losses=row.losses+1;row.streak=math.min(0,row.streak)-1
                        row.bestLoss=math.max(row.bestLoss,-row.streak)
                    end
                    if type(m.identity)=="table" then row.identity=m.identity end
                    -- Store references to the already-read rows, newest first after reversal.
                    row.recent[#row.recent+1]=m
                elseif row then row.streak=0 end
            end
        end
    end
    table.sort(out.rows,More)
    for _,row in ipairs(out.rows) do
        row.identity=row.identity or (data.identities and data.identities[row.id])
        row.rate=row.wins/row.total
        local a=row.recent
        for i=1,math.floor(#a/2) do a[i],a[#a-i+1]=a[#a-i+1],a[i] end
        if row.total>=R.MIN_ENCOUNTERS then
            if not out.highlights.greatest then out.highlights.greatest=row end
            if row.losses>row.wins and (not out.highlights.nemesis or RateLess(row,out.highlights.nemesis)) then out.highlights.nemesis=row end
            if row.wins>row.losses and (not out.highlights.dominant or RateMore(row,out.highlights.dominant)) then out.highlights.dominant=row end
        end
    end
    if #out.rows==0 then out.reason="No recorded opponents for this filter" end
    return out
end
function R.Sorted(model,sort)
    local out={}
    for i,row in ipairs(model.rows) do out[i]=row end
    if sort=="Win rate" then table.sort(out,RateMore)
    elseif sort=="Name" then
        table.sort(out,function(a,b)
            local x=(a.identity and (a.identity.fullName or a.identity.name) or ""):lower()
            local y=(b.identity and (b.identity.fullName or b.identity.name) or ""):lower()
            if x~=y then return x<y end;return More(a,b)
        end)
    end
    return out
end

-- Compact, character-local head-to-head projection for the Duel Widget.
-- The canonical history snapshot is oldest-first; retain only five results
-- per peer. Match the Rivalries page's standard knockout W/L semantics.
function R.FamiliarIndex(snapshot)
    local byId,seen={},{}
    if type(snapshot)~="table" or snapshot.scope~="LOCAL" or type(snapshot.character)~="string" then return byId end
    for i=#(snapshot.history or {}),1,-1 do
        local row=snapshot.history[i]
        if type(row)=="table" and type(row.id)=="string" and not seen[row.id] then
            seen[row.id]=true
            local peer=row.opponent
            if KnownPeer(peer,snapshot.character) and row.kind=="standard" and (row.outcome=="won" or row.outcome=="lost") then
                local v=byId[peer]
                if not v then
                    v={total=0,wins=0,losses=0,recent={},last=row.time};byId[peer]=v
                end
                v.total=v.total+1
                if row.outcome=="won" then v.wins=v.wins+1 else v.losses=v.losses+1 end
                if #v.recent<5 then v.recent[#v.recent+1]=row.outcome end
            end
        end
    end
    return byId
end

-- Historical context is private, character-local and derived from exact
-- retained standard duel IDs. Use personal-history outcome semantics;
-- unknown outcomes count as observations, not wins or losses.
function R.HistoryTogether(data,id)
    if type(data)~="table" or data.scope~="LOCAL" or data.storageReason
        or type(data.me)~="string" or not KnownPeer(id,data.me)
        or not id:match("^Player%-%w[%w%-]*$") then return {available=false} end
    local out={available=true,total=0,wins=0,losses=0,unknown=0}
    local seen={}
    for _,m in ipairs(data.matches or {}) do
        if type(m)=="table" and m.peer==id and m.kind=="standard" and type(m.id)=="string" and not seen[m.id] then
            seen[m.id]=true;out.total=out.total+1
            if m.outcome=="won" or m.outcome=="they_fled" then out.wins=out.wins+1
            elseif m.outcome=="lost" or m.outcome=="fled" then out.losses=out.losses+1
            else out.unknown=out.unknown+1 end
            if type(m.time)=="number" and m.time>=1 and m.time<=4102444800 and m.time==math.floor(m.time) then
                if not out.first or m.time<out.first.time or m.time==out.first.time and m.id<out.first.id then out.first=m end
                if not out.last or m.time>out.last.time or m.time==out.last.time and m.id>out.last.id then out.last=m end
            end
        end
    end
    if out.wins+out.losses>0 then out.rate=out.wins/(out.wins+out.losses) end
    return out
end
