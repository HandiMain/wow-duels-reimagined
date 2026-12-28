local _,ns=...
-- Versioned, isolated storage model. No live SavedVariables or rating writes.
local P={}
ns.MatchLedger=P
-- Keep the original trial budget separate from scoped Ranked storage.
local VERSION,LIMIT,TRIAL_LIMIT=1,131072,8192
-- Stable ID partitions, shared with delta sync. The partition hash is a
-- routing hint only, never identity or evidence authentication.
local SEGMENTS,MOD=128,2147483647
function P.GetSegmentCount() return SEGMENTS end
function P.SegmentForID(id)
    if type(id)~="string" or #id==0 or #id>220 then return nil end
    local h=1
    for i=1,#id do h=(h*131+id:byte(i))%MOD end
    return ((h*131)%MOD)%SEGMENTS+1
end
-- Account/client evidence capacity; bounded, never silently evicted.
function P.GetCapacity(scope) return scope=="SIMULATED" and TRIAL_LIMIT or LIMIT end
function P.GetSnapshot()
    return {scope="LOCAL",state="disabled",rankEligible=false,version=VERSION}
end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
local function Copy(t)
    local out={}
    for k,v in pairs(t) do out[k]=type(v)=="table" and Copy(v) or v end
    return out
end
local function Key(r) return r.statement1.."\n"..r.statement2 end
local function Open(client,stored,cap,scope,initial,size)
    scope=scope or "SIMULATED"
    if client~="forever" and client~="retail" then return nil,"client" end
    local maximum=P.GetCapacity(scope)
    if cap==nil then cap=maximum end
    if type(cap)~="number" or cap<1 or cap>maximum or cap~=math.floor(cap) then return nil,"invalid_capacity" end
    -- One canonical runtime owner. Segments are allocated only on first
    -- insert; old flat saved formats and global ordering remain unchanged.
    local segments,count=initial or {},size or 0
    local function Get(id)
        local g=P.SegmentForID(id)
        local bucket=g and segments[g]
        return bucket and bucket[id] or nil
    end
    local function Put(id,variants)
        local g=assert(P.SegmentForID(id))
        local bucket=segments[g]
        if not bucket then bucket={};segments[g]=bucket end
        bucket[id]=variants
    end
    local function Validate(r)
        local validate=scope=="PEER" and ns.ResultConfirmation.ValidatePeerRecord or ns.ResultConfirmation.ValidateSimulatedRecord
        local clean=validate(r)
        if clean and clean.client==client then return clean end
    end
    if stored~=nil then
        if type(stored)~="table" or stored.version~=VERSION or stored.scope~=scope
            or stored.client~=client or type(stored.entries)~="table" then return nil,"unsupported_store" end
        for id,variants in pairs(stored.entries) do
            count=count+1
            if count>cap or type(variants)~="table" or type(id)~="string" then return nil,"invalid_store" end
            local n=0
            for k in pairs(variants) do
                if k~=1 and k~=2 then return nil,"invalid_store" end
                n=n+1
            end
            if n<1 or not variants[1] or (n==2 and not variants[2]) then return nil,"invalid_store" end
            local a=Validate(variants[1]);local b=n==2 and Validate(variants[2]) or nil
            if not a or a.id~=id or (n==2 and (not b or b.id~=id or Key(a)>=Key(b))) then return nil,"invalid_store" end
            if not P.SegmentForID(id) then return nil,"invalid_store" end
            Put(id,{a,b})
        end
    end
    local D={}
    -- Stage only affected IDs. Reuse the same deterministic dispute selection
    -- for single inserts and atomic batches; no mutable aliases escape.
    local function Stage(v,old)
        if not old then return {v},"inserted" end
        local k=Key(v)
        for _,prior in ipairs(old) do if Key(prior)==k then return old,"duplicate" end end
        local variants={old[1],old[2]}
        variants[#variants+1]=v
        table.sort(variants,function(a,b)return Key(a)<Key(b) end)
        if #variants>2 then variants[3]=nil end
        if variants[1]==old[1] and variants[2]==old[2] then return old,"disputed" end
        return variants,"disputed"
    end
    function D.Insert(r)
        local v=Validate(r)
        if not v then return false,"invalid_record" end
        if not P.SegmentForID(v.id) then return false,"invalid_record" end
        local old=Get(v.id)
        if not old and count>=cap then return false,"capacity" end
        local nextVariants,why=Stage(v,old)
        if why=="duplicate" then return false,why end
        Put(v.id,nextVariants)
        if not old then count=count+1 end
        return true,why
    end
    function D.MergeBatch(records)
        if type(records)~="table" then return false,"invalid_batch" end
        local n=0
        for k in pairs(records) do
            n=n+1
            if type(k)~="number" or k<1 or k>cap*2 or k~=math.floor(k) or n>cap*2 then return false,"invalid_batch" end
        end
        local staged,added={},0
        for i=1,n do
            local v=Validate(records[i]);if not v or not P.SegmentForID(v.id) then return false,"invalid_record" end
            local old=staged[v.id] or Get(v.id)
            if not old then
                added=added+1;if count+added>cap then return false,"capacity" end
            end
            staged[v.id]=Stage(v,old)
        end
        -- Report only committed changes, with a boolean distinguishing new IDs.
        -- The caller never receives references to the canonical record tables.
        local changes={}
        for id,variants in pairs(staged) do
            local previous=Get(id)
            if variants~=previous then
                changes[id]=previous==nil
                Put(id,variants)
            end
        end
        count=count+added
        return true,next(changes) and "merged" or "unchanged",changes
    end
    function D.Save()
        local out={version=VERSION,scope=scope,client=client,entries={}}
        for _,bucket in pairs(segments) do
            for id,variants in pairs(bucket) do out.entries[id]=Copy(variants) end
        end
        return out
    end
    -- One compact statement encoder for the flat and segmented disk formats.
    local function CompactRow(variants)
        local row={}
        for _,r in ipairs(variants) do row[#row+1]=r.statement1;row[#row+1]=r.statement2 end
        return row
    end
    function D.SaveCompact()
        local out={version=2,scope=scope,client=client,entries={}}
        for _,bucket in pairs(segments) do
            for id,variants in pairs(bucket) do out.entries[id]=CompactRow(variants) end
        end
        return out
    end
    -- Scoped PEER disk adapter only. Stable match IDs, not claimed season
    -- times, select segments; a late correction cannot move an ID.
    function D.SaveSegmented(packed)
        if scope~="PEER" then return nil,"wrong_scope" end
        local out={version=packed and 4 or 3,scope=scope,client=client,count=count,segments={}}
        for g,bucket in pairs(segments) do
            local dest={};out.segments[g]=dest
            for id,variants in pairs(bucket) do dest[id]=packed and ns.ResultConfirmation.PackPeer(variants) or CompactRow(variants) end
        end
        return out
    end
    -- Stage always replaces variant lists. Fork just the ID maps so
    -- separate, short-lived duel sessions never share mutable buckets.
    function D.Fork()
        local buckets={}
        for g,source in pairs(segments) do
            local dest={};buckets[g]=dest
            for id,v in pairs(source) do dest[id]=v end
        end
        return Open(client,nil,cap,scope,buckets,count)
    end
    function D.Count() return count end
    function D.ListSegmentIDs(g)
        if type(g)~="number" or g<1 or g>SEGMENTS or g~=math.floor(g) then return nil,"segment" end
        local ids={}
        for id in pairs(segments[g] or {}) do ids[#ids+1]=id end
        table.sort(ids);return ids
    end
    function D.ListIDs()
        local ids={}
        for _,bucket in pairs(segments) do
            for id in pairs(bucket) do ids[#ids+1]=id end
        end
        table.sort(ids);return ids
    end
    function D.ReadVariants(id)
        local v=Get(id);return v and Copy(v) or nil
    end
    function D.Snapshot()
        local ids=D.ListIDs()
        local out={scope=scope,client=client,version=VERSION,rankEligible=false,matched={},disputed={}}
        for _,id in ipairs(ids) do
            local v=Get(id)
            if v[2] then out.disputed[#out.disputed+1]={id=id,evidence=Copy(v)}
            else out.matched[#out.matched+1]=Copy(v[1]) end
        end
        return out
    end
    return D
end
function P.OpenSimulated(client,stored,cap) return Open(client,stored,cap,"SIMULATED") end
function P.OpenPeer(client,stored,cap) return Open(client,stored,cap,"PEER") end
-- Lossless v2 storage adapter. Decode all records before opening canonical
-- v1; sparse arrays, extra keys, wrong IDs and noncanonical disputes fail.
local function OpenCompact(client,stored,scope,cap)
    if type(stored)~="table" or stored.version~=2 or stored.scope~=scope
        or stored.client~=client or type(stored.entries)~="table" then return nil,"invalid_compact" end
    for k in pairs(stored) do if k~="version" and k~="scope" and k~="client" and k~="entries" then return nil,"invalid_compact" end end
    local canonical={version=1,scope=scope,client=client,entries={}}
    local count=0
    for id,row in pairs(stored.entries) do
        count=count+1
        if count>LIMIT or type(id)~="string" or #id>220 or type(row)~="table" then return nil,"invalid_compact" end
        local n=0
        for k in pairs(row) do
            if k~=1 and k~=2 and k~=3 and k~=4 then return nil,"invalid_compact" end
            n=n+1
        end
        if n~=2 and n~=4 then return nil,"invalid_compact" end
        local variants={}
        for i=1,n,2 do
            local decode=scope=="PEER" and ns.ResultConfirmation.DecodePeerStatements or ns.ResultConfirmation.DecodeStatementsSimulated
            local r=decode(client,row[i],row[i+1])
            if not r or r.id~=id then return nil,"invalid_compact" end
            variants[#variants+1]=r
        end
        canonical.entries[id]=variants
    end
    return Open(client,canonical,cap,scope)
end
function P.OpenCompactSimulated(client,stored) return OpenCompact(client,stored,"SIMULATED") end
function P.OpenCompactPeer(client,stored) return OpenCompact(client,stored,"PEER") end
local function Segmented(client,stored,cap,packed,visit)
    if type(stored)~="table" or stored.version~=(packed and 4 or 3) or stored.scope~="PEER" or stored.client~=client
        or type(stored.segments)~="table" or type(stored.count)~="number"
        or stored.count<0 or stored.count>LIMIT or stored.count~=math.floor(stored.count) then return nil,"invalid_segments" end
    for k in pairs(stored) do
        if k~="version" and k~="scope" and k~="client" and k~="count" and k~="segments" then return nil,"invalid_segments" end
    end
    -- Flatten only references to rows, never copy untrusted nested data.
    -- The existing compact decoder validates all statements and ordering.
    local flat={version=2,scope="PEER",client=client,entries={}}
    local direct=packed and not visit and {}
    if direct and (not Open(client,nil,cap,"PEER") or cap and stored.count>cap) then return nil,"invalid_capacity" end
    local count=0
    for g,bucket in pairs(stored.segments) do
        if type(g)~="number" or g<1 or g>SEGMENTS or g~=math.floor(g)
            or type(bucket)~="table" or next(bucket)==nil then return nil,"invalid_segment" end
        for id,row in pairs(bucket) do
            count=count+1
            if count>stored.count or P.SegmentForID(id)~=g then return nil,"invalid_segment" end
            if packed then
                local variants=ns.ResultConfirmation.UnpackPeer(client,id,row)
                if not variants or (variants[2] and Key(variants[1])>=Key(variants[2])) then return nil,"invalid_segment" end
                if visit then
                    if not visit(id,variants) then return nil,"invalid_segment" end
                else
                    -- UnpackPeer already ran the original statement parser.
                    direct[g]=direct[g] or {}
                    direct[g][id]=variants
                end
            else
                if type(row)~="table" or flat.entries[id]~=nil then return nil,"invalid_segment" end
                flat.entries[id]=row
            end
        end
    end
    if count~=stored.count then return nil,"invalid_count" end
    if visit then return true end
    if direct then return Open(client,nil,cap,"PEER",direct,count) end
    return OpenCompact(client,flat,"PEER",cap)
end
function P.OpenSegmentedPeer(client,stored,cap,packed)
    return Segmented(client,stored,cap,packed)
end
-- Visit decoded copies only. Callers must discard all output on failure.
function P.VisitPackedPeer(client,stored,population,accept)
    if not ns.CompetitiveScope.Code(population,client) then return nil,"population" end
    return Segmented(client,stored,nil,true,function(id,variants)
        for _,r in ipairs(variants) do
            if not ns.CompetitiveScope.SessionMatches(population,client,r.session) then return false end
        end
        return accept(id,variants)
    end)
end
