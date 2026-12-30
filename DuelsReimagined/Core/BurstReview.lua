local _,ns=...
-- Personal observed offensive windows. No timers, opponent queries, nominal
-- durations, cooldown readiness, CVars, or Cooldown Manager frame inspection.
local B={};ns.BurstReview=B
local MAX_WINDOWS,MAX_AURAS=32,64
-- Curated identities, not inferred from spell names or damage types.
-- Aura and cast identities are distinct. Expand only with client evidence.
local definitions={
    retail={
        {194249,"Voidform",{228260,194249}},
        {10060,"Power Infusion",{10060}},
        {190319,"Combustion",{190319}},
        {51271,"Pillar of Frost",{51271}},
        {31884,"Avenging Wrath",{31884}},
        {1719,"Recklessness",{1719}},
        {12472,"Icy Veins",{12472}},
        {13750,"Adrenaline Rush",{13750}},
        {12042,"Arcane Power",{12042}},
    },
    forever={
        {12042,"Arcane Power",{12042}},
        {10060,"Power Infusion",{10060}},
        {1719,"Recklessness",{1719}},
        {13750,"Adrenaline Rush",{13750}},
        {12328,"Sweeping Strikes",{12328}},
        {3045,"Rapid Fire",{3045}},
        {12292,"Death Wish",{12292}},
    },
}
-- Successful casts already identified by the Retail ability catalogue.
-- Use their recorded names. Never assign a buff duration to a cast.
local castOnly={ [107574]="Avatar",[19574]="Bestial Wrath",[191427]="Metamorphosis",[375087]="Dragonrage" }
local catalog,casts={},{}
for client,rows in pairs(definitions)do
    catalog[client],casts[client]={},{}
    for _,v in ipairs(rows)do
        catalog[client][v[1]]=v[2]
        for _,id in ipairs(v[3])do casts[client][id]=v[1]end
    end
end
local function Int(v,max)return type(v)=="number" and v==v and v>=0 and v<=max and v%1==0 end
local Safety=ns.RuntimeSafety
local function Readable(api,v)return Safety.Accessible(v,api)end
local function Read(api,fn,...)
    if type(fn)~="function" then return false end
    local ok,v=pcall(fn,...)
    if not ok or not Readable(api,v)then return false end
    return true,v
end
-- A complete accessible helpful-aura snapshot establishes positive and
-- negative observations. A restricted, truncated or malformed scan does not.
function B.Snapshot(api,client)
    local names=catalog[client];if not names then return nil end
    local secret=api.C_Secrets and api.C_Secrets.ShouldAurasBeSecret
    if type(secret)=="function" then
        local ok,value=Read(api,secret)
        if not ok or value~=false then return nil end
    elseif client=="retail" then
        -- Do not infer absence on a secret-capable client without a readable
        -- context gate; the activation-only path remains available.
        if type(api.issecretvalue)=="function" or type(api.canaccessvalue)=="function" then return nil end
    end
    local modern=api.C_UnitAuras and api.C_UnitAuras.GetAuraDataByIndex
    local legacy=api.UnitAura
    local found={}
    for i=1,MAX_AURAS+1 do
        local id
        if type(modern)=="function" then
            local ok,a=Read(api,modern,"player",i,"HELPFUL")
            if not ok then return nil end
            if a==nil then return found end
            if type(a)~="table" or i>MAX_AURAS then return nil end
            local good,value=Read(api,function()return a.spellId end)
            if not good then return nil end
            id=value
        elseif client=="forever" and type(legacy)=="function" then
            local ok,name,_,_,_,_,_,_,_,_,spell=pcall(legacy,"player",i,"HELPFUL")
            if not ok or not Readable(api,name)then return nil end
            if name==nil then return found end
            if type(name)~="string" or i>MAX_AURAS or not Readable(api,spell)then return nil end
            id=spell
        else return nil end
        if not Int(id,2147483647) or id==0 then return nil end
        if names[id]then found[id]=true end
    end
end
-- State belongs to the existing recorder's current duel, not another frame.
function B.New(client)
    local T={data={version=1,windows={},reads=0,gaps=0,omitted=0}}
    local active,previous,last={},nil,nil
    local function Close(id,finish,status)
        local w=active[id];if not w then return end
        w.finish=math.max(w.start,finish or w.start);w.status=status
        active[id]=nil
    end
    function T.Observe(ms,found)
        if not Int(ms,1800000) or last and ms<last then return end
        if found==nil then
            T.data.gaps=math.min(1000000,T.data.gaps+1)
            for id in pairs(active)do Close(id,last or ms,"gap")end
            previous=nil;last=ms;return
        end
        T.data.reads=math.min(1000000,T.data.reads+1)
        for id in pairs(active)do if not found[id]then Close(id,ms,"ended")end end
        for _,d in ipairs(definitions[client] or {})do
            local id=d[1]
            if found[id] and not active[id] and not (previous and previous[id]) then
                if #T.data.windows<MAX_WINDOWS then
                    local w={id=id,start=ms,finish=ms,started=previous~=nil,status="open"}
                    T.data.windows[#T.data.windows+1]=w;active[id]=w
                else T.data.omitted=math.min(1000000,T.data.omitted+1)end
            end
        end
        previous=found;last=ms
    end
    function T.Finish(ms,found)
        T.Observe(ms,found)
        for id in pairs(active)do Close(id,ms,"boundary")end
        return T.data
    end
    return T
end
function B.Validate(data,client,elapsed)
    if type(data)~="table" or data.version~=1 or not catalog[client] or type(data.windows)~="table" or #data.windows>MAX_WINDOWS then return nil end
    local out={version=1,windows={}}
    for _,k in ipairs({"reads","gaps","omitted"})do
        if not Int(data[k],1000000)then return nil end;out[k]=data[k]
    end
    if out.reads==0 and #data.windows>0 then return nil end
    local previous=-1;local ends={}
    for _,v in ipairs(data.windows)do
        if type(v)~="table" or not Int(v.id,2147483647) or not catalog[client][v.id] or
            not Int(v.start,elapsed) or not Int(v.finish,elapsed) or v.finish<v.start or v.start<previous or
            type(v.started)~="boolean" or (v.status~="ended" and v.status~="boundary" and v.status~="gap") or
            (ends[v.id] and v.start<ends[v.id]) then return nil end
        previous=v.start;ends[v.id]=v.finish
        out.windows[#out.windows+1]={id=v.id,start=v.start,finish=v.finish,started=v.started,status=v.status}
    end
    return out
end
function B.Project(record,analysis)
    local data=record.evidence and record.evidence.burst
    local names=catalog[record.client] or {};local cast=casts[record.client] or {}
    local out={client=record.client,windows={},reads=data and data.reads or 0,gaps=data and data.gaps or 0,omitted=data and data.omitted or 0,recorded=data~=nil}
    for _,w in ipairs(data and data.windows or {})do
        out.windows[#out.windows+1]={id=w.id,name=names[w.id] or ("Spell "..w.id),start=w.start,finish=w.finish,
            started=w.started,status=w.status,sequence={},overlaps={},interrupts=0,offense=0}
    end
    for _,row in ipairs(record.rows or {})do
        local extra=record.client=="retail" and castOnly[row.id]
        local aura=cast[row.id] or (extra and row.id)
        if row.event=="success" and aura then
            local matched=false
            for _,w in ipairs(out.windows)do
                if w.id==aura and w.status~="activation" and row.ms>=w.start-1000 and row.ms<=w.finish then matched=true;break end
            end
            if not matched and #out.windows>=MAX_WINDOWS then out.omitted=out.omitted+1 end
            if not matched and #out.windows<MAX_WINDOWS then
                out.windows[#out.windows+1]={id=aura,name=names[aura] or extra,start=row.ms,finish=row.ms,status="activation",
                    started=false,sequence={},overlaps={},offense=0,interrupts=0,icon=row.icon}
            end
        end
    end
    table.sort(out.windows,function(a,b)if a.start==b.start then return a.id<b.id end;return a.start<b.start end)
    for i,w in ipairs(out.windows)do
        w.index=i
        if w.status~="activation" then
            for _,event in ipairs(analysis.activations or {})do
                local row=event.row
                if row.ms>=w.start and row.ms<=w.finish then
                    if #w.sequence<24 then w.sequence[#w.sequence+1]=row end
                    if event.role==1 and cast[row.id]~=w.id then
                        w.offense=w.offense+1;w.first=w.first or row.ms-w.start
                    end
                end
            end
            for _,row in ipairs(record.rows or {})do
                if row.event=="interrupted" and row.ms>=w.start and row.ms<=w.finish then w.interrupts=w.interrupts+1 end
            end
            for _,s in ipairs(analysis.samples or {})do
                if s.ms>=w.start and s.ms<=w.finish then
                    if s.health~=nil then w.lowHealth=math.min(w.lowHealth or s.health,s.health)end
                    if s.power~=nil then w.resource=s.power;w.resourceMS=s.ms end
                end
            end
            for j,o in ipairs(out.windows)do
                if i~=j and o.id~=w.id and o.status~="activation" then
                    local a,b=math.max(w.start,o.start),math.min(w.finish,o.finish)
                    if b>a then w.overlaps[#w.overlaps+1]={name=o.name,id=o.id,start=a,finish=b}end
                end
            end
        end
        if not w.icon then
            for _,row in ipairs(record.rows or {})do if (row.id==w.id or cast[row.id]==w.id) and row.icon then w.icon=row.icon;break end end
        end
    end
    return out
end
function B.Status(w)
    if w.status=="activation" then return "Activation only" end
    if w.status=="gap" then return "Evidence interrupted" end
    if w.status=="boundary" then return w.started and "Active at duel end" or "Partial • active at end" end
    return w.started and "Observed window" or "Start not observed"
end

-- Compare the first observed window of each supported effect, not a guessed
-- pairing of nth casts. Preserve partial observations and do not infer
-- unobserved uptime. Overlaps are unioned, not double counted.
local function OverlapSpan(w)
    local intervals={}
    for _,v in ipairs(w.overlaps)do
        intervals[#intervals+1]={start=v.start,finish=v.finish}
    end
    table.sort(intervals,function(a,b)return a.start<b.start end)
    local total,first,last=0,nil,nil
    for _,v in ipairs(intervals)do
        if not last or v.start>last then
            if last then total=total+last-first end
            first,last=v.start,v.finish
        else last=math.max(last,v.finish)end
    end
    return total+(last and last-first or 0)
end
function B.Compare(a,b,x,y)
    local out={rows={}}
    if not a or not b or a.client~=b.client or a.scope~=b.scope then
        out.reason="Different recording scope or client.";return out
    end
    local ea,eb=a.evidence or {},b.evidence or {}
    if not ea.burst or not eb.burst then
        out.reason="Both duels need burst evidence recorded by the current recorder.";return out
    end
    if not ea.class or ea.class~=eb.class or not ea.build or ea.build~=eb.build then
        out.reason="Matching recorded player class and game build required.";return out
    end
    if a.client=="retail" and (not ea.spec or ea.spec~=eb.spec) then
        out.reason="Matching recorded player specialization required.";return out
    end
    -- Forever records class/build, not specialization. Show that limitation
    -- rather than implying identical talent builds.
    out.context=a.client=="forever" and "Same class and build; specialization not recorded." or "Same recorded specialization and build."
    local left,right=B.Project(a,x),B.Project(b,y)
    local map,order={},{}
    local function Collect(model,side)
        for _,w in ipairs(model.windows)do
            local row=map[w.id]
            if not row then row={id=w.id,name=w.name};map[w.id]=row;order[#order+1]=row end
            local old=row[side]
            -- Prefer the first actual aura observation; activation-only is
            -- shown only when no aura window was observed for that effect.
            if not old or old.status=="activation" and w.status~="activation" then row[side]=w end
        end
    end
    Collect(left,"left");Collect(right,"right")
    table.sort(order,function(a,b)if a.name==b.name then return a.id<b.id end;return a.name<b.name end)
    for _,row in ipairs(order)do
        local function Detail(w)
            if not w then return nil end
            local d={ms=w.start,status=B.Status(w),activation=w.status=="activation",
                complete=w.started and w.status=="ended",started=w.started}
            if not d.activation then
                d.span=w.finish-w.start
                d.overlap=OverlapSpan(w)
            end
            return d
        end
        out.rows[#out.rows+1]={id=row.id,name=row.name,left=Detail(row.left),right=Detail(row.right)}
    end
    if #out.rows==0 then out.reason="No supported offensive windows or activations observed in either duel." end
    return out
end
