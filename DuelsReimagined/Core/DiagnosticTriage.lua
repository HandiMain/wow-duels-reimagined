local _,ns=...
-- Pure interpretation of completed health checks and B16 capability evidence.
-- The scanner owns the bounded session history; gameplay owners retain authority.
local T={};ns.DiagnosticTriage=T
local MAX_GROUPS,MAX_HISTORY,MAX_TIMELINE=40,32,8
local features={client="Game client",detection="Duel detection",communication="Addon communication",
    storage="Saved duel data",history="Duel history",review="Combat Review",burst="Burst Intelligence",
    readiness="Duel readiness",ranked="Ranked duels",profiles="Opponent profiles",
    tournament="Tournament synchronization",boundary="Boundary Assistant",wargames="War Games"}
local states={available="healthy",limited="degraded",restricted="unavailable",waiting="waiting",
    unsupported="unavailable",problem="failed",unknown="unknown",disabled="unavailable"}
local severity={healthy=0,waiting=1,unavailable=1,unknown=2,degraded=3,recovering=4,failed=5,critical=6}
local confidence={confirmed=true,likely=true,possible=true,unknown=true}
local healthFeature={
    ["Health / Detector capability and state"]="detection",
    ["Health / Competitive storage"]="storage",
    ["Health / Duel recording"]="history",
    ["Health / Duel progression"]="history",
    ["Health / Ranked exchange"]="ranked",
    ["Health / Tournament availability"]="tournament",
    ["Health / War Games client gate and setup"]="wargames",
    ["Health / Client and API profile"]="client",
}
local function SortedKeys(t)
    local keys={};for k in pairs(t)do keys[#keys+1]=k end
    table.sort(keys);return keys
end
local function Copy(t)
    if type(t)~="table" then return t end
    local out={};for k,v in pairs(t)do out[k]=Copy(v)end;return out
end
local function Context(r)
    local m=r.metadata or {}
    return table.concat({r.client or "unknown",m.build or "unavailable",
        m.interface or "unavailable",m.manifest or "unavailable",m.version or "unavailable",
        ns.BuildIdentity and ns.BuildIdentity.sourceFingerprint or "unavailable"},"/")
end
local function Root(key,byKey)
    local seen={}
    while byKey[key] and byKey[key].dependency do
        if seen[key] then return nil end
        seen[key]=true
        local nextKey=byKey[key].dependency
        if not byKey[nextKey] then return nil end
        key=nextKey
    end
    return key
end
local function FeatureKey(k)return "feature/"..k end
local function CheckKey(k)return "check/"..k end
local function Title(k)
    if k=="runtime" then return "Captured runtime incidents" end
    return features[k:match("^feature/(.+)$") or ""] or k:gsub("^check/Health / ",""):gsub("^check/","")
end
local function Add(groups,key,state,certainty,issue,feature)
    local g=groups[key]
    if not g then
        g={key=key,state=state,confidence=certainty,issue=issue==true,affected={}}
        groups[key]=g
    else
        if severity[state]>severity[g.state] then g.state=state end
        if certainty=="likely" and g.confidence=="unknown" then g.confidence=certainty end
        g.issue=g.issue or issue==true
    end
    if feature then g.affected[feature]=true end
    return g
end
local function Append(h,scan,state)
    local last=h.timeline[#h.timeline]
    if not last or last.state~=state then
        h.timeline[#h.timeline+1]={scan=scan,state=state}
        if #h.timeline>MAX_TIMELINE then table.remove(h.timeline,1)end
    end
end
function T.Analyze(r,prior)
    local context=Context(r)
    local comparable=type(prior)=="table" and prior.context==context
    local scan=comparable and prior.scan+1 or 1
    local out={context=context,scan=scan,comparable=comparable==true,groups={},history={},
        observed={},healthy=0,regressed=0,recovered=0,changed=0,new=0,
        retry=r.recovery=="recovered" and "recovered" or r.recovery=="failed" and "failed" or "none"}
    local groups,byKey={},{}
    local caps=r.capabilities
    if type(caps)=="table" and type(caps.rows)=="table" then
        for _,v in ipairs(caps.rows)do
            if type(v)=="table" and features[v.key] and states[v.state] then
                byKey[v.key]={state=v.state,dependency=features[v.dependency] and v.dependency or nil}
            end
        end
    end
    for _,key in ipairs(SortedKeys(byKey))do
        local row=byKey[key]
        local state=states[row.state]
        out.observed[FeatureKey(key)]=state
        if state=="healthy" then out.healthy=out.healthy+1
        else
            local root=Root(key,byKey)
            -- A healthy/missing/cyclic root cannot explain a nonhealthy child.
            -- Only explicit dependencies from B16 are correlated.
            if not root or states[byKey[root].state]=="healthy" then root=key end
            local rootState=states[byKey[root].state]
            local isIssue=rootState=="failed" or state=="failed"
            local certainty=root~=key and "confirmed" or "unknown"
            local g=Add(groups,FeatureKey(root),rootState,certainty,isIssue,key)
            if root~=key then g.confidence="confirmed" end
        end
    end
    for _,row in ipairs(r.rows or {})do
        local id=row.id
        local state=row.status=="PASS" and "healthy" or row.status=="FAIL" and "failed"
            or row.status=="WARN" and "degraded" or "unknown"
        local key=CheckKey(id)
        out.observed[key]=state
        if (row.status=="FAIL" or row.status=="WARN") and id~="Incident ledger"
            and not (id=="Health / Feature availability" and row.status=="WARN") then
            local feature=healthFeature[id]
            local fg=feature and groups[FeatureKey(feature)]
            if row.status=="FAIL" and (feature=="storage" or feature=="detection") then state="critical" end
            if fg and fg.issue then
                Add(groups,FeatureKey(feature),state,"likely",true,feature)
                out.observed[FeatureKey(feature)]=state
            else Add(groups,key,state,"unknown",true,feature) end
            out.observed[key]=state
        end
    end
    -- Raw runtime evidence has no proven causal relationship to a check.
    -- Do not present historical warnings as an active gameplay failure.
    local raw=0
    for _,item in ipairs(r.incidents or {})do
        if type(item.kind)=="string" and not item.kind:match("^Check ") then raw=raw+1 end
    end
    if raw>0 then Add(groups,"runtime","unknown","unknown",true) end
    for _,g in pairs(groups)do
        g.affected=SortedKeys(g.affected);out.groups[#out.groups+1]=g
    end
    table.sort(out.groups,function(a,b)
        if severity[a.state]~=severity[b.state] then return severity[a.state]>severity[b.state] end
        return a.key<b.key
    end)
    while #out.groups>MAX_GROUPS do table.remove(out.groups)end
    local history={}
    if comparable then for _,h in ipairs(prior.history or {})do history[h.key]=Copy(h)end end
    for _,g in ipairs(out.groups)do
        if g.issue then
            local h=history[g.key]
            if not h then
                h={key=g.key,first=scan,last=scan,observations=0,timeline={}}
                history[g.key]=h;out.new=out.new+1
            elseif h.state=="healthy" then out.regressed=out.regressed+1
            elseif severity[g.state]>severity[h.state] then out.regressed=out.regressed+1
            elseif h.state~=g.state then out.changed=out.changed+1 end
            h.last=scan;h.observations=h.observations+1;h.state=g.state
            Append(h,scan,g.state)
        end
    end
    for key,h in pairs(history)do
        if not (groups[key] and groups[key].issue) then
            -- Missing, skipped, waiting or restricted evidence is not recovery.
            if h.state~="healthy" and out.observed[key]=="healthy" then
                h.state="healthy";h.last=scan;Append(h,scan,"healthy")
                out.recovered=out.recovered+1
            elseif h.state~="healthy" and h.state~="unknown" then
                h.state="unknown";h.last=scan;Append(h,scan,"unknown")
                out.changed=out.changed+1
            end
        end
        out.history[#out.history+1]=h
    end
    table.sort(out.history,function(a,b)
        if a.last~=b.last then return a.last>b.last end
        return a.key<b.key
    end)
    while #out.history>MAX_HISTORY do table.remove(out.history)end
    return out
end
local function ValidKey(key,labels)
    if key=="runtime" then return true end
    if type(key)~="string" then return false end
    local f=key:match("^feature/(.+)$");if f then return features[f]~=nil end
    local c=key:match("^check/(.+)$");return c~=nil and labels[c]==true
end
local function ValidAffected(s)
    if s=="-" then return true end
    if type(s)~="string" or #s>256 then return false end
    local a,seen={},{}
    for k in s:gmatch("[^,]+")do
        if not features[k] or seen[k] then return false end
        seen[k]=true;a[#a+1]=k
    end
    return #a>0 and table.concat(a,",")==s
end
local function Int(s,limit)
    if type(s)~="string" or not s:match("^%d+$") or #s>9 then return nil end
    local n=tonumber(s);if n and n<=limit then return n end
end
function T.ValidateShare(lines,start,labels)
    local header=lines[start] or ""
    local ng,nh,mode,new,regressed,recovered,changed=header:match(
        "^Triage | groups=(%d+) | tracked=(%d+) | comparison=(%a+) | new=(%d+) | regressed=(%d+) | recovered=(%d+) | changed=(%d+)$")
    ng,nh=Int(ng,MAX_GROUPS),Int(nh,MAX_HISTORY)
    if not ng or not nh or (mode~="same" and mode~="initial")
        or not Int(new,MAX_GROUPS) or not Int(regressed,MAX_GROUPS)
        or not Int(recovered,MAX_HISTORY) or not Int(changed,MAX_GROUPS+MAX_HISTORY)
        or #lines~=start+1+ng+nh then return false end
    local retry=(lines[start+1] or ""):match("^Diagnostic read retry: (%a+)$")
    if retry~="none" and retry~="recovered" and retry~="failed" then return false end
    local seen={}
    for i=start+2,start+1+ng do
        local key,state,certainty,affected=lines[i]:match("^Root | (.-) | (%a+) | (%a+) | (.+)$")
        if not ValidKey(key,labels) or not severity[state] or not confidence[certainty]
            or not ValidAffected(affected) or seen[key] then return false end
        seen[key]=true
    end
    seen={}
    for i=start+2+ng,#lines do
        local key,state,first,last,count,timeline=lines[i]:match(
            "^Incident | (.-) | (%a+) | (%d+) | (%d+) | (%d+) | (.+)$")
        first,last,count=Int(first,999999999),Int(last,999999999),Int(count,999999999)
        if not ValidKey(key,labels) or not severity[state] or not first or first<1 or not last
            or last<first or not count or count<1 or count>last-first+1 or seen[key] then return false end
        seen[key]=true
        local parts,prev={},0
        for item in timeline:gmatch("[^,]+")do
            local s,v=item:match("^(%d+):(%a+)$");s=Int(s,999999999)
            if not s or s<first or s>last or s<=prev or not severity[v] then return false end
            prev=s;parts[#parts+1]=item
        end
        if #parts<1 or #parts>MAX_TIMELINE or table.concat(parts,",")~=timeline
            or parts[#parts]:match(":(%a+)$")~=state then return false end
    end
    return true
end
function T.ShareLines(a,labels)
    if type(a)~="table" or type(a.groups)~="table" or type(a.history)~="table" then return nil end
    local lines={string.format("Triage | groups=%d | tracked=%d | comparison=%s | new=%d | regressed=%d | recovered=%d | changed=%d",
        #a.groups,#a.history,a.comparable and "same" or "initial",a.new,a.regressed,a.recovered,a.changed),
        "Diagnostic read retry: "..a.retry}
    for _,g in ipairs(a.groups)do
        lines[#lines+1]=string.format("Root | %s | %s | %s | %s",g.key,g.state,g.confidence,
            #g.affected>0 and table.concat(g.affected,",") or "-")
    end
    for _,h in ipairs(a.history)do
        local timeline={}
        for _,e in ipairs(h.timeline)do timeline[#timeline+1]=e.scan..":"..e.state end
        lines[#lines+1]=string.format("Incident | %s | %s | %d | %d | %d | %s",
            h.key,h.state,h.first,h.last,h.observations,table.concat(timeline,","))
    end
    if not T.ValidateShare(lines,1,labels) then return nil end
    return lines
end
local function Label(state)
    return ({healthy="Healthy in latest check",unavailable="Unavailable / context",waiting="Waiting",
        unknown="Not confirmed",degraded="Limited / degraded",recovering="Recovering",
        failed="Check failed",critical="Critical check failure"})[state] or "Not confirmed"
end
function T.Format(a)
    if not a then return "No issue summary yet. Run Scan first." end
    local lines={"ISSUE SUMMARY","Local diagnostic observations only. Availability is not live or multiplayer verification.",
        "No gameplay actions, network probes, or player data changes are performed by triage.",
        "",a.healthy.." feature status read(s) available.",
        a.comparable and string.format("Compared with previous scan: %d new, %d regressed, %d recovered, %d changed.",
            a.new,a.regressed,a.recovered,a.changed) or "No comparable previous scan in this session.",""}
    if #a.groups==0 then lines[#lines+1]="No current issues in available checks." end
    for _,g in ipairs(a.groups)do
        lines[#lines+1]=Title(g.key).." — "..Label(g.state)
        lines[#lines+1]="Cause confidence: "..g.confidence..(g.confidence=="confirmed" and " (reported dependency, not underlying cause)" or "")
        if #g.affected>0 then
            local names={};for _,key in ipairs(g.affected)do names[#names+1]=features[key]end
            lines[#lines+1]="Affected status: "..table.concat(names,", ")
        end
        lines[#lines+1]=g.state=="critical" and "Preserve data; review the failed check before competitive testing."
            or g.state=="waiting" and "Wait for the required context or compatible peer; no failure inferred."
            or g.state=="unavailable" and "Check client, account, settings, or current activity; no repair attempted."
            or g.state=="failed" and "Review the corresponding technical check."
            or g.key=="runtime" and "Review captured technical details; current malfunction not established."
            or "Review feature availability and the corresponding check."
        lines[#lines+1]=""
    end
    if a.retry~="none" then
        lines[#lines+1]="Automatic read retry: "..a.retry..". This does not establish feature recovery."
    end
    lines[#lines+1]="";lines[#lines+1]="SESSION INCIDENT TIMELINE"
    lines[#lines+1]="Scan transitions only; no gameplay-event reconstruction. History resets on reload or context change."
    if #a.history==0 then lines[#lines+1]="No tracked incidents." end
    for _,h in ipairs(a.history)do
        lines[#lines+1]=Title(h.key).." — "..Label(h.state)
        lines[#lines+1]=string.format("First scan %d / last evidence %d / %d issue observation(s)",h.first,h.last,h.observations)
        for _,e in ipairs(h.timeline)do lines[#lines+1]="  Scan "..e.scan..": "..Label(e.state)end
    end
    return table.concat(lines,"\n")
end
