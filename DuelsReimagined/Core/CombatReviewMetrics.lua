local _,ns=...
-- Verified breakdowns and clearly labelled public result estimates have separate policies.
-- A client/build policy is an explicit release decision backed by live
-- evidence. The list is deliberately empty until that verification passes.
-- The research instrument cannot grant a policy or attach its candidates.
local M={}
ns.CombatReviewMetrics=M
local verifiedProfiles={}
local definitions={
    {key="damage",label="Damage dealt"},{key="taken",label="Damage taken"},
    {key="healing",label="Healing done"},{key="absorbs",label="Absorbs recorded"}
}
local categories={{key="direct",label="Direct abilities"},{key="periodic",label="Periodic effects"},
    {key="pet",label="Pets and summons"},{key="other",label="Unclassified"}}
M.definitions=definitions
M.categories=categories
local function finite(v,max)
    return type(v)=="number" and v==v and v>=0 and v<=max
end
local function amount(v)return finite(v,1e15) and v or nil end
local function id(v)return finite(v,2147483647) and v>0 and v%1==0 end
local function near(a,b)return math.abs(a-b)<=math.max(.000001,math.max(a,b)*1e-12) end
local function allowedOutcome(r,p)
    return r.outcome=="won" or r.outcome=="lost" or p.retreat==true and (r.outcome=="fled" or r.outcome=="they_fled")
end
local function SpellRows(input,total)
    if type(input)~="table" or #input==0 or #input>256 then return nil end
    local out,seen,sum={}, {},0
    for i,r in ipairs(input)do
        if type(r)~="table" or not id(r.id) or seen[r.id] or amount(r.amount)==nil then return nil end
        seen[r.id]=true;sum=sum+r.amount
        if sum>total and not near(sum,total) then return nil end
        out[i]={id=r.id,amount=r.amount}
    end
    -- Do not silently drop extra map entries or holes.
    local count=0;for k in pairs(input)do if not id(k) or k>#input then return nil end;count=count+1 end
    if count~=#out then return nil end
    table.sort(out,function(a,b)if a.amount==b.amount then return a.id<b.id end;return a.amount>b.amount end)
    return out,near(sum,total)
end
local function Distribution(input,total)
    if type(input)~="table" then return nil end
    local out,sum={},0
    for _,c in ipairs(categories)do
        local v=amount(input[c.key]);if v==nil then return nil end
        out[c.key]=v;sum=sum+v
    end
    -- Requires an explicitly complete disjoint classification; do not
    -- invent an unknown remainder or count pet damage twice.
    if not near(sum,total) then return nil end
    return out
end
-- Banner estimates never qualify as verified spell breakdowns. Bind the
-- three allowed columns to the exact saved recording, even after a reload.
local BANNER={retail="RETAIL_BANNER_120107",forever="FOREVER_BANNER_16001"}
local function Banner(r,input)
    local source=type(r)=="table" and BANNER[r.client]
    if not source or r.scope~="LOCAL" or r.state~="Completed"
        or not allowedOutcome(r,{retreat=true}) or not M.SameRecording(r,input)
        or type(input.totals)~="table" or input.source~=source or input.version~=1
        or input.rule~=source or input.build~=r.evidence.build
        or (input.mixed~=nil and type(input.mixed)~="boolean") then return nil end
    local build=r.evidence.build
    if not build:match("^%d+$") or tonumber(build)<71423 or tonumber(build)>2147483647 then return nil end
    if r.client=="forever" and build~="71619" then return nil end
    local out={version=1,source=source,client=r.client,build=build,rule=source,
        scope="LOCAL",state="Completed",historyID=r.historyID,historyOwner=r.historyOwner,
        elapsed=r.elapsed,outcome=r.outcome,evidence={build=build},totals={},spells={},
        mixed=input.mixed==true or nil}
    for _,key in ipairs({"damage","taken","healing"}) do out.totals[key]=amount(input.totals[key]) end
    if next(out.totals) then return out end
end
local function Build(profiles)
    local P={}
    local function Profile(r)
        if type(r)~="table" or r.scope~="LOCAL" or r.state~="Completed" or not finite(r.elapsed,1800000)
            or (r.client~="retail" and r.client~="forever") then return nil end
        local build=type(r.evidence)=="table" and r.evidence.build
        if type(build)~="string" or #build>32 or not build:match("^[%d%.]+$") then return nil end
        local p=profiles[r.client] and profiles[r.client][build]
        if not p or not allowedOutcome(r,p) then return nil end
        return p,build
    end
    function P.Validate(r,input)
        if profiles==verifiedProfiles and type(input)=="table" and input.source and input.source==BANNER[input.client] then
            return Banner(r,input)
        end
        local p,build=Profile(r)
        if not p or type(input)~="table" or input.version~=1 or input.source~="BLIZZARD_METER"
            or input.client~=r.client or input.build~=build or input.rule~=p.rule
            or type(input.totals)~="table" then return nil end
        local out={version=1,source="BLIZZARD_METER",client=r.client,build=build,rule=p.rule,totals={},spells={}}
        local n=0
        for _,d in ipairs(definitions)do
            local k=d.key
            local v=p.metrics and p.metrics[k] and amount(input.totals[k])
            if v~=nil and v~=false then
                out.totals[k]=v;n=n+1
                if p.spells and p.spells[k] and type(input.spells)=="table" then
                    local rows,complete=SpellRows(input.spells[k],v)
                    if rows then out.spells[k]={rows=rows,complete=complete} end
                end
            end
        end
        if n==0 then return nil end
        if p.duration and finite(input.seconds,r.elapsed/1000) and input.seconds>=.001 then out.seconds=input.seconds end
        if p.distribution and out.totals.damage~=nil then out.distribution=Distribution(input.distribution,out.totals.damage) end
        -- Canonical payload stores raw rows; completeness is recomputed on
        -- every read, not trusted as a flag supplied by persistence.
        for k,v in pairs(out.spells)do out.spells[k]=v.rows end
        return out
    end
    function P.Get(r)return P.Validate(r,type(r)=="table" and r.metrics or nil)end
    function P.Project(r)
        local m=P.Get(r)
        if not m then return {status="unavailable",rows={}} end
        local view={status="recorded",rows={},spells={},distribution=m.distribution,seconds=m.seconds,metrics=m}
        view.estimate=m.source==BANNER[m.client]
        for i=1,view.estimate and 3 or #definitions do
            local d=definitions[i]
            local v=m.totals[d.key];view.rows[#view.rows+1]={key=d.key,label=d.label,amount=v}
            if v==nil then view.status="partial" end
            if m.spells[d.key] then
                local rows,complete=SpellRows(m.spells[d.key],v)
                view.spells[d.key]={rows=rows,complete=complete,total=v}
            end
        end
        if m.seconds and m.totals.damage~=nil then view.dps=m.totals.damage/m.seconds end
        return view
    end
    function P.Compare(a,b)
        local x,y=P.Project(a),P.Project(b)
        if not x.metrics or not y.metrics or x.metrics.client~=y.metrics.client or x.metrics.build~=y.metrics.build
            or x.metrics.rule~=y.metrics.rule then return nil end
        local rows={}
        if x.metrics.mixed or y.metrics.mixed then return nil end
        for i,d in ipairs(x.rows)do
            local l,r=x.rows[i].amount,y.rows[i].amount
            if l~=nil and r~=nil then rows[#rows+1]={key=d.key,label=d.label,left=l,right=r,estimate=x.estimate} end
        end
        if x.dps and y.dps then rows[#rows+1]={key="dps",label="Damage per second",left=x.dps,right=y.dps} end
        return #rows>0 and {rows=rows,estimate=x.estimate} or nil
    end
    function P.Status(r)
        local v=P.Project(r)
        return v.status
    end
    return P
end
-- Offline tests may instantiate a detached policy. The shipped instance
-- always uses the private, source-reviewed release table above.
M.NewPolicy=Build
local policy=Build(verifiedProfiles)
for k,v in pairs(policy)do M[k]=v end
function M.Format(v)
    if v==nil then return "Not recorded" end
    if v>=1e12 then return string.format("%.3g",v) end
    local text=string.format(v%1==0 and "%.0f" or "%.1f",v)
    local whole,frac=text:match("^(%d+)(.*)$")
    if not whole then return text end
    return whole:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")..frac
end
-- Exact identity contract for asynchronous result attachment.
-- Require the original local history key; never attach by latest record.
function M.SameRecording(a,b)
    return type(a)=="table" and type(b)=="table" and a.scope=="LOCAL" and b.scope=="LOCAL"
        and a.state=="Completed" and b.state=="Completed" and type(a.historyID)=="string" and a.historyID==b.historyID
        and type(a.historyOwner)=="string" and a.historyOwner==b.historyOwner and a.client==b.client
        and a.elapsed==b.elapsed and a.outcome==b.outcome and type(a.evidence)=="table" and type(b.evidence)=="table"
        and type(a.evidence.build)=="string" and a.evidence.build==b.evidence.build
end

-- The automatic recorder finishes synchronously. The meter settles later.
-- Hold one small receipt, never search by time or use the latest recording.
local pending
function M.Expect(cycle,id,record)
    pending=nil
    if not ns.Client or ns.Client.CombatReviewEnabled~=true or not id or not cycle
        or not record or not BANNER[record.client] or not M.SameRecording(record,record)
        or record.historyID:match(":(%d+)$")~=tostring(cycle)
        or not ns.DuelMeter or not ns.DuelMeter.IsCollecting(cycle) then return end
    pending={cycle=cycle,id=id,key={scope="LOCAL",state="Completed",historyID=record.historyID,
        historyOwner=record.historyOwner,client=record.client,elapsed=record.elapsed,
        outcome=record.outcome,evidence={build=record.evidence.build}}}
end
function M.Waiting(id)
    return pending~=nil and pending.id==id and ns.DuelMeter.IsCollecting(pending.cycle)
end
function M.Deliver(cycle,owner,outcome,build,totals)
    local p=pending
    if not p or cycle~=p.cycle or not owner or p.key.historyOwner~=owner
        or p.key.outcome~=outcome or p.key.evidence.build~=build then return false end
    pending=nil
    local saved=false
    if type(totals)=="table" and ns.Client.CombatReviewEnabled==true then
        local input={}
        for k,v in pairs(p.key) do input[k]=v end
        input.source=BANNER[p.key.client];input.rule=input.source;input.build=build;input.version=1;input.totals=totals;input.mixed=totals.mixed
        local clean=Banner(p.key,input)
        if clean then saved=ns.Settings.AttachAcademyReviewMetrics(p.id,p.key,clean)==true end
    end
    if ns.CombatReviewPage and ns.CombatReviewPage.MeterChanged then ns.CombatReviewPage.MeterChanged(p.id) end
    return saved
end
