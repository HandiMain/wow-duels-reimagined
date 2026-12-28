local _,ns=...
-- Isolated peer merge model. Pages are logical tables, NOT wire packets.
-- No live sender, receiver, timestamps, persistence or rating authority.
local P={}
ns.LeaderboardSync=P
local VERSION,PAGE=1,16
local LIMIT=ns.MatchLedger.GetCapacity()
function P.GetPageLimit() return math.ceil(LIMIT/PAGE) end
local RULE="elo-trial-2"
local function Int(v,lo,hi) return type(v)=="number" and v>=lo and v<=hi and v==math.floor(v) end
local function Guid(v) return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil end
local function Token(v) return type(v)=="string" and #v<=32 and v:match("^[%w%-]+$")~=nil end
local function Array(v,max)
    if type(v)~="table" then return nil end
    local n=0;for k in pairs(v) do n=n+1;if not Int(k,1,max) or n>max then return nil end end
    for i=1,n do if v[i]==nil then return nil end end
    return n
end
local function Equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not Equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function Copy(t)
    local o={};for k,v in pairs(t) do o[k]=type(v)=="table" and Copy(v) or v end;return o
end
-- Stable ID partitions and two bounded rolling checksums, for comparison
-- hints only. Neither checksum authenticates evidence or proves completeness.
local GROUPS,H1,H2=ns.MatchLedger.GetSegmentCount(),2147483647,2147483629
local function Hash(h,text,mul,mod)
    for i=1,#text do h=(h*mul+text:byte(i))%mod end
    return (h*mul)%mod -- zero-byte field separator
end
local Group=ns.MatchLedger.SegmentForID
local function GroupInfo(v)
    if type(v)~="table" or not Int(v.count,0,LIMIT) or not Int(v.a,0,H1-1)
        or not Int(v.b,0,H2-1) then return false end
    for k in pairs(v) do if k~="count" and k~="a" and k~="b" then return false end end
    if v.count==0 and (v.a~=1 or v.b~=1) then return false end
    return true
end
function P.GetGroupCount() return GROUPS end
function P.DeltaGroupSpec(group,expected)
    if not Int(group,1,GROUPS) or not GroupInfo(expected) or expected.count==0 then return nil end
    return table.concat({group,expected.count,expected.a,expected.b},",")
end
-- Check group membership and exact page size before the normal atomic merge.
function P.ValidateDeltaPage(group,expected,page)
    if not P.DeltaGroupSpec(group,expected) or type(page)~="table" then return false end
    local total=math.ceil(expected.count/PAGE)
    if page.total~=total or not Int(page.index,1,total) then return false end
    local n=Array(page.entries,PAGE)
    if n~=math.min(PAGE,expected.count-(page.index-1)*PAGE) then return false end
    for _,e in ipairs(page.entries) do
        if type(e)~="table" or type(e.id)~="string" or #e.id>220 or Group(e.id)~=group then return false end
    end
    return true
end
local function Less(a,b) return a[1]<b[1] or (a[1]==b[1] and a[2]<b[2]) end
local function Clocks(raw)
    local n=Array(raw,2);if not n or n==0 then return nil end
    local clean={}
    for i=1,n do
        local v=raw[i]
        if Array(v,2)~=2 or not Int(v[1],1,4102444800) or not Int(v[2],1,4102444800)
            or math.abs(v[1]-v[2])>5 then return nil end
        clean[i]={v[1],v[2]}
        if i==2 and not Less(clean[1],clean[2]) then return nil end
    end
    return clean
end
local function MergeClocks(a,b)
    local out={};for _,list in ipairs({a or {},b or {}}) do
        for _,v in ipairs(list) do
            local duplicate=false;for _,x in ipairs(out) do if Equal(x,v) then duplicate=true end end
            if not duplicate then out[#out+1]={v[1],v[2]} end
        end
    end
    table.sort(out,Less);while #out>2 do out[#out]=nil end
    return #out>0 and out or nil
end
-- For peer evidence, times are part of each original statement. The relay
-- cannot substitute a different clock pair without changing the claims.
local function PeerClocks(variants)
    local out
    for _,r in ipairs(variants) do out=MergeClocks(out,{{r.time1,r.time2}}) end
    return out
end
P.PeerClocks=PeerClocks
local function PopulationMatches(client,population,variants)
    if population then
        for _,r in ipairs(variants) do
            if not ns.CompetitiveScope.SessionMatches(population,client,r.session) then return false end
        end
    end
    return true
end
local function Validate(client,saved,scope,population)
    if type(saved)~="table" or saved.version~=VERSION or saved.scope~=scope or saved.client~=client
        or saved.rule~=RULE or type(saved.clocks)~="table" or type(saved.ledger)~="table" then return nil end
    local open=scope=="PEER" and ns.MatchLedger.OpenPeer or ns.MatchLedger.OpenSimulated
    local ledger=open(client,saved.ledger)
    if not ledger then return nil end
    local clean={version=VERSION,scope=scope,client=client,rule=RULE,ledger=ledger.Save(),clocks={},population=population}
    for id,v in pairs(saved.clocks) do
        if not clean.ledger.entries[id] then return nil end
        local c=Clocks(v);if not c then return nil end;clean.clocks[id]=c
    end
    if scope=="PEER" then
        for id,variants in pairs(clean.ledger.entries) do
            if not PopulationMatches(client,population,variants) then return nil end
            if not Equal(clean.clocks[id],PeerClocks(variants)) then return nil end
        end
    end
    if not Equal(clean,saved) then return nil end
    return clean,ledger
end
-- Private constructor: only the validated flat/compact entry points below
-- may supply a ledger. No public "trusted" argument or raw record bypass.
local function BuildNode(client,epoch,scope,population,data,ledger)
    data.ledger=nil
    local open=scope=="PEER" and ns.MatchLedger.OpenPeer or ns.MatchLedger.OpenSimulated
    local D={}
    local sortedIDs,deltaCache,recentPage,dirty
    local revision=1
    local work={groups=0,records=0,indexed=0}
    local function Mark(id,added)
        if dirty then dirty[id]=true end
        if recentPage and Group(id)==recentPage.group then recentPage=nil end
        if added then sortedIDs=nil end
        if deltaCache then
            local group=Group(id)
            -- A changed segment invalidates its checksum and unfinished
            -- detached ID snapshot, including clock-only corrections.
            deltaCache.dirty[group]=true;deltaCache.partial[group]=nil
        end
    end
    local function Merge(incoming)
        local records,stagedClocks={},{}
        for id,variants in pairs(incoming.ledger.entries) do
            for _,r in ipairs(variants) do records[#records+1]=r end
            stagedClocks[id]=MergeClocks(data.clocks[id],incoming.clocks[id])
        end
        local ok,why,changes=ledger.MergeBatch(records)
        if not ok then return false,why end
        local changed=why=="merged"
        for id,added in pairs(changes) do Mark(id,added) end
        if scope=="PEER" then
            for id in pairs(incoming.ledger.entries) do
                stagedClocks[id]=PeerClocks(ledger.ReadVariants(id))
            end
        end
        for id,clocks in pairs(stagedClocks) do
            if not Equal(data.clocks[id],clocks) then
                data.clocks[id]=clocks;changed=true
                Mark(id,false)
            end
        end
        if changed then revision=revision+1 end
        return true,changed and "merged" or "unchanged"
    end
    -- One private change reader per storage-opened node. Only Merge can
    -- change this ledger, including a late dispute at unchanged row count.
    function D.TrackWrites()
        if dirty or not population then return end
        dirty={}
        return function(all)
            local updates={}
            if all then
                for _,id in ipairs(ledger.ListIDs()) do updates[id]=ledger.ReadVariants(id) end
            else
                for id in pairs(dirty) do updates[id]=ledger.ReadVariants(id) end
            end
            local at=revision
            return updates,ledger.Count(),function() if revision==at then dirty={} end end
        end
    end
    function D.Fork()
        if not population then return end
        local copy={version=VERSION,scope=scope,client=client,rule=RULE,clocks={},population=population}
        -- Merge replaces clock lists. No external API receives a live list.
        for id,v in pairs(data.clocks) do copy.clocks[id]=v end
        return BuildNode(client,epoch,scope,population,copy,ledger.Fork())
    end
    function D.Count() return ledger.Count() end
    function D.GetEvidenceRevision() return revision end
    -- Direct fixture observation: t1/t2 correspond to canonical player1/2.
    -- A two-clock fixture is not proof that either player really reported it.
    function D.Observe(record,t1,t2)
        local validate=scope=="PEER" and ns.ResultConfirmation.ValidatePeerRecord or ns.ResultConfirmation.ValidateSimulatedRecord
        local clean=validate(record)
        if not clean or clean.client~=client then return false,"invalid_record" end
        if population and not ns.CompetitiveScope.SessionMatches(population,client,clean.session) then return false,"population_mismatch" end
        local clocks={}
        if scope=="PEER" then
            if t1~=clean.time1 or t2~=clean.time2 then return false,"invalid_time" end
        end
        if t1~=nil or t2~=nil then
            local c=Clocks({{t1,t2}});if not c then return false,"invalid_time" end;clocks[clean.id]=c
        end
        local l=assert(open(client));assert(l.Insert(clean))
        return Merge({ledger=l.Save(),clocks=clocks})
    end
    function D.Save() local saved=Copy(data);saved.ledger=ledger.Save();return saved end
    -- Detached canonical evidence projection, independent of disk encoding.
    function D.ReadEvidence() return ledger.Snapshot(),Copy(data.clocks) end
    -- Detached disk export of an already validated node. Storage may use
    -- this only after opening the saved envelope itself; external proposals
    -- still go through the full commit validation path.
    function D.SaveDiskEvidence(segmented,includeClocks,packedRows)
        if scope~="PEER" then return nil,"wrong_scope" end
        local packed=segmented and ledger.SaveSegmented(packedRows) or ledger.SaveCompact()
        return packed,includeClocks and Copy(data.clocks) or nil
    end
    function D.MergeSaved(saved)
        local clean=Validate(client,saved,scope,population)
        if not clean then return false,"invalid_evidence" end
        return Merge(clean)
    end
    -- Cache only the canonical ID order; never retain exported record copies.
    local function IDs()
        if not sortedIDs then
            sortedIDs=ledger.ListIDs()
        end
        return sortedIDs
    end
    local function Page(token,index,ids,total)
        local page={version=VERSION,scope=scope,client=client,rule=RULE,token=token,index=index,total=total,entries={},population=population}
        for j=(index-1)*PAGE+1,math.min(index*PAGE,#ids) do
            local id=ids[j];page.entries[#page.entries+1]={id=id,records=ledger.ReadVariants(id),
                clocks=data.clocks[id] and Copy(data.clocks[id]) or nil}
        end
        return page
    end
    -- One requested page, independently frozen. Different requests may see
    -- different snapshots; no global completeness claim.
    function D.ExportPage(token,index)
        if not Token(token) then return nil,"token" end
        local ids=IDs();local total=math.max(1,math.ceil(#ids/PAGE))
        if not Int(index,1,total) then return nil,"page" end
        return Page(token,index,ids,total)
    end
    function D.Export(token)
        if not Token(token) then return nil,"token" end
        local ids=IDs();local total=math.max(1,math.ceil(#ids/PAGE));local pages={}
        for i=1,total do pages[i]=Page(token,i,ids,total) end
        return pages
    end
    -- The ledger owns segment membership: no duplicate global ID index.
    local function InitDelta()
        if not deltaCache then
            local info,dirty={},{}
            for i=1,GROUPS do info[i]={count=0,a=1,b=1};dirty[i]=true end
            deltaCache={info=info,dirty=dirty,partial={}}
        end
        return deltaCache
    end
    local function Refresh(d,g,budget)
        if not d.dirty[g] or budget==0 then return 0 end
        local p=d.partial[g]
        if not p then
            local ids=assert(ledger.ListSegmentIDs(g))
            work.indexed=work.indexed+#ids -- IDs copied/sorted, not hash budget
            p={ids=ids,nextID=1,row={count=#ids,a=1,b=1}};d.partial[g]=p
        end
        local ids=p.ids
        local row=p.row;local used=0
        while p.nextID<=#ids and used<budget do
            local id=ids[p.nextID]
            local function Add(field)
                row.a=Hash(row.a,field,131,H1)
                row.b=Hash(row.b,field,257,H2)
            end
            Add(id)
            local variants=ledger.ReadVariants(id)
            Add(tostring(#variants))
            for _,r in ipairs(variants) do Add(r.statement1);Add(r.statement2) end
            local clocks=data.clocks[id] or {}
            Add(tostring(#clocks))
            for _,c in ipairs(clocks) do Add(tostring(c[1]));Add(tostring(c[2])) end
            p.nextID=p.nextID+1;used=used+1
        end
        work.records=work.records+used
        if p.nextID>#ids then
            d.info[g]=row;d.dirty[g]=nil;d.partial[g]=nil
            if row.count>0 then work.groups=work.groups+1 end
        end
        return used
    end
    local function Delta(group)
        local d=InitDelta()
        if group then Refresh(d,group,LIMIT)
        else for g=1,GROUPS do Refresh(d,g,LIMIT) end end
        return d
    end
    -- Bound records hashed per call, NOT elapsed time. Each newly visited
    -- segment's detached ID list is still copied/sorted synchronously.
    function D.PrepareDelta(budget)
        if not epoch or not Int(budget,1,64) then return nil,"invalid_budget" end
        local d=InitDelta()
        local used=0
        for g=1,GROUPS do
            if used>=budget then break end
            used=used+Refresh(d,g,budget-used)
        end
        return next(d.dirty)==nil,used
    end
    function D.GetDeltaWork() return Copy(work) end
    local function Context()
        if epoch then
            local descriptor
            if scope=="PEER" then descriptor=ns.CompetitiveIntegrity.ScopedSeasonDescriptor(client,epoch,population)
            else descriptor=ns.CompetitiveIntegrity.SeasonDescriptor(client,epoch) end
            return descriptor and descriptor..(scope=="PEER" and "|P" or "")
        end
    end
    function D.DeltaSummary()
        local context=Context();if not context then return nil,"season_context_required" end
        return {version=1,scope=scope,context=context,groups=Copy(Delta().info)}
    end
    function D.PlanDelta(remote)
        local context=Context()
        if not context or type(remote)~="table" or remote.version~=1 or remote.scope~=scope
            or remote.context~=context or Array(remote.groups,GROUPS)~=GROUPS then return nil,"invalid_summary" end
        for k in pairs(remote) do if k~="version" and k~="scope" and k~="context" and k~="groups" then return nil,"invalid_summary" end end
        local total=0
        for _,g in ipairs(remote.groups) do
            if not GroupInfo(g) then return nil,"invalid_summary" end
            total=total+g.count;if total>LIMIT then return nil,"invalid_summary" end
        end
        local localInfo=Delta().info
        local plan={scope=scope,rankEligible=false,completeness="unknown",different=0,pulls={}}
        for i,g in ipairs(remote.groups) do
            if not Equal(g,localInfo[i]) then
                plan.different=plan.different+1
                -- A peer with no records in this group has nothing to supply.
                -- Reverse planning remains necessary for two-way convergence.
                if g.count>0 then plan.pulls[#plan.pulls+1]={group=i,expected=Copy(g),pages=math.ceil(g.count/PAGE)} end
            end
        end
        return plan
    end
    -- Refuse stale group requests before producing a page. A successful
    -- export is not a frozen multi-page session or proof of remote identity.
    -- Logical pages only; existing Receive validates every canonical record.
    function D.ExportDeltaPage(token,group,expected,index)
        if not Context() or not Token(token) or not Int(group,1,GROUPS)
            or not GroupInfo(expected) or expected.count==0 then return nil,"invalid_group" end
        local d=Delta(group)
        if not Equal(expected,d.info[group]) then return nil,"stale_group" end
        local total=math.ceil(expected.count/PAGE)
        if not Int(index,1,total) then return nil,"page" end
        -- Only the requested segment; no interleaving between check and copy.
        if not population or total==1 then return Page(token,index,assert(ledger.ListSegmentIDs(group)),total) end
        -- Serve recent duels first within a changed group. Keep only the
        -- current group's ordering. Each page still has canonical ID order.
        if not recentPage or recentPage.group~=group then
            local ids=assert(ledger.ListSegmentIDs(group))
            local function Time(id)
                local c=data.clocks[id][1]
                return math.max(c[1],c[2])
            end
            table.sort(ids,function(a,b)
                local x,y=Time(a),Time(b)
                if x~=y then return x>y end
                return a<b
            end)
            recentPage={group=group,ids=ids}
        end
        local page=Page(token,index,recentPage.ids,total)
        table.sort(page.entries,function(a,b) return a.id<b.id end)
        return page
    end
    -- Sender and request token are injected by a simulation, not authenticated
    -- WoW events. Accept only bounded pages; validate all before a merge.
    function D.Receive(page,sender,expected,token)
        if not Guid(sender) or sender~=expected or not Token(token) or type(page)~="table"
            or page.version~=VERSION or page.scope~=scope or page.client~=client or page.rule~=RULE or page.token~=token or page.population~=population
            or not Int(page.total,1,math.ceil(LIMIT/PAGE)) or not Int(page.index,1,page.total) then return false,"invalid_page" end
        local n=Array(page.entries,PAGE)
        if not n or (page.index<page.total and n~=PAGE) or (n==0 and page.total~=1) then return false,"invalid_page" end
        local incoming={version=VERSION,scope=scope,client=client,rule=RULE,
            ledger={version=1,scope=scope,client=client,entries={}},clocks={},population=population}
        local prior
        for _,e in ipairs(page.entries) do
            if type(e)~="table" or type(e.id)~="string" or #e.id>220 or (prior and e.id<=prior)
                or type(e.records)~="table" then return false,"invalid_entry" end
            for k in pairs(e) do if k~="id" and k~="records" and k~="clocks" then return false,"invalid_entry" end end
            prior=e.id;incoming.ledger.entries[e.id]=e.records;incoming.clocks[e.id]=e.clocks
        end
        for k in pairs(page) do
            if k~="version" and k~="scope" and k~="client" and k~="rule" and k~="token"
                and k~="index" and k~="total" and k~="entries" and k~="population" then return false,"invalid_page" end
        end
        local clean=Validate(client,incoming,scope,population);if not clean then return false,"invalid_evidence" end
        return Merge(clean)
    end
    local function Replay(rule,options)
        local s=ledger.Snapshot()
        local eligible=ledger.Save();local times={};local missing,conflict=0,0
        for _,r in ipairs(s.matched) do
            local c=data.clocks[r.id]
            if not c then missing=missing+1;eligible.entries[r.id]=nil
            elseif c[2] then conflict=conflict+1;eligible.entries[r.id]=nil
            else times[r.id]=math.max(c[1][1],c[1][2]) end
        end
        local replay=scope=="PEER" and ns.RatingEngine.ReplayPeer or ns.RatingEngine.ReplaySimulated
        local result,why=replay(client,eligible,times,rule,options)
        if not result then return nil,why end
        result.knownMatched=#s.matched;result.missingTime=missing;result.timeDisputed=conflict
        result.completeness="unknown";result.population=population;return result
    end
    function D.GetSeasonEpoch() return epoch end
    function D.GetScope() return scope end
    function D.GetPopulation() return population end
    function D.Replay()
        if epoch then return nil,"season_context_required" end
        return Replay(RULE)
    end
    local function ReplaySeason(options)
        if epoch and (type(options)~="table" or options.epoch~=epoch) then return nil,"schedule_mismatch" end
        return Replay(scope=="PEER" and ns.SeasonRules.GLICKO_ID or ns.SeasonRules.BALANCED_ID,options)
    end
    function D.ReplaySeasonSimulated(options)
        if scope~="SIMULATED" then return nil,"wrong_scope" end
        return ReplaySeason(options)
    end
    function D.ReplaySeasonPeer(options)
        if scope~="PEER" then return nil,"wrong_scope" end
        return ReplaySeason(options)
    end
    return D
end
local function Open(client,saved,epoch,scope,population)
    scope=scope or "SIMULATED"
    local open=scope=="PEER" and ns.MatchLedger.OpenPeer or ns.MatchLedger.OpenSimulated
    if client~="forever" and client~="retail" then return nil,"client" end
    if epoch~=nil and not ns.SeasonRules.Schedule(epoch,epoch) then return nil,"invalid_schedule" end
    if population~=nil and (scope~="PEER" or not ns.CompetitiveScope or not ns.CompetitiveScope.Code(population,client)) then return nil,"population" end
    local data,ledger
    if saved==nil then
        data={version=VERSION,scope=scope,client=client,rule=RULE,clocks={},population=population}
        ledger=assert(open(client))
    else data,ledger=Validate(client,saved,scope,population) end
    if not data or not ledger then return nil,"invalid_store" end
    return BuildNode(client,epoch,scope,population,data,ledger)
end
function P.OpenSimulated(client,saved) return Open(client,saved,nil,"SIMULATED") end
function P.OpenSeasonSimulated(client,epoch,saved)
    if epoch==nil then return nil,"invalid_schedule" end
    return Open(client,saved,epoch,"SIMULATED")
end
function P.OpenSeasonPeer(client,epoch,saved,population)
    if epoch==nil then return nil,"invalid_schedule" end
    return Open(client,saved,epoch,"PEER",population)
end
-- Scoped compact disk evidence has no separate clock table: the exact
-- original peer statements already include both timestamps. Use the same
-- canonical clock derivation as merge/validation, never an inferred clock.
function P.OpenCompactSeasonPeer(client,epoch,compact,population,segmented,cap,packedRows)
    if not population or not ns.CompetitiveScope or not ns.CompetitiveScope.Code(population,client) then return nil,"population" end
    if not ns.SeasonRules.Schedule(epoch,epoch) then return nil,"invalid_schedule" end
    local open=segmented==true and ns.MatchLedger.OpenSegmentedPeer or ns.MatchLedger.OpenCompactPeer
    local ledger=open(client,compact,cap,packedRows)
    if not ledger then return nil,"invalid_compact" end
    -- The compact decoder already validated every canonical record and
    -- dispute ordering. Derive clocks and check every variant's population
    -- before publishing the node, without exporting and reopening the ledger.
    local clocks={}
    for _,id in ipairs(ledger.ListIDs()) do
        local variants=ledger.ReadVariants(id)
        if not PopulationMatches(client,population,variants) then return nil,"invalid_store" end
        clocks[id]=PeerClocks(variants)
    end
    local data={version=VERSION,scope="PEER",client=client,rule=RULE,clocks=clocks,population=population}
    return BuildNode(client,epoch,"PEER",population,data,ledger)
end
function P.GetSnapshot() return {scope="LOCAL",state="disabled",rankEligible=false,version=VERSION} end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
