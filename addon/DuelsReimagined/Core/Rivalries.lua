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
function R.RunSelfTest()
    local d={scope="SIMULATED",me="self",matches={}}
    local function add(peer,outcome,id,category,kind)
        table.insert(d.matches,1,{id=id,peer=peer,outcome=outcome,kind=kind or "standard",
            category=category or "Unranked",confirmed=category=="Ranked",identity={name=peer}})
    end
    for i=1,7 do add("A",i<=3 and "lost" or "won","a"..i) end
    for i=1,5 do add("B",i==1 and "won" or "lost","b"..i,"Ranked") end
    for i=1,4 do add("C","won","c"..i) end
    add("A","won","a7");add("A","lost","excluded","Unranked","death_duel")
    local m=R.Evaluate(d,"All Duels")
    assert(#m.rows==3 and m.byId.A.total==7 and m.byId.A.streak==4 and m.byId.A.bestLoss==3)
    assert(m.highlights.greatest.id=="A" and m.highlights.nemesis.id=="B" and m.highlights.dominant.id=="A")
    assert(m.byId.A.recent[1].id=="a7" and m.byId.A.recent[7].id=="a1")
    assert(R.Sorted(m,"Win rate")[1].id=="C")
    assert(#R.Evaluate(d,"Ranked").rows==1 and #R.Evaluate(d,"Unranked").rows==2)
    d.scope="LOCAL";d.recordingDisabled=true
    assert(#R.Evaluate(d,"All Duels").rows==0)
    d.recordingDisabled=false;d.storageReason="bad"
    assert(#R.Evaluate(d,"All Duels").rows==0)
    return true
end
