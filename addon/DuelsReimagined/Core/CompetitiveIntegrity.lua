local _,ns=...
-- Shared competitive compatibility and read-only peer review. No file attestation.
local P={}
ns.CompetitiveIntegrity=P
local REV,RULE="1","elo-trial-2"
local function Client(v) return v=="forever" or v=="retail" end
local function Digest(v) return type(v)=="string" and #v==64 and v:match("^[0-9a-f]+$")~=nil end
local function Build()
    local m=ns.CompetitiveManifest
    if type(m)=="table" and m.version==1 and Digest(m.fingerprint) then return m.fingerprint end
end
function P.Descriptor(client)
    local build=Build()
    if Client(client) and build then return table.concat({REV,client,RULE,build},"|") end
end
function P.CompareSimulated(client,body)
    local function Result(state)
        return {scope="SIMULATED",state=state,compatible=state=="compatible",rankEligible=false,originVerified=false}
    end
    local build=Build()
    if not Client(client) or not build then return Result("unavailable") end
    if body==nil then return Result("unknown") end
    if type(body)~="string" or #body>120 or body:find("%c") then return Result("invalid") end
    local rev,k,rule,fp=body:match("^(%d+)|(%a+)|([%w%-]+)|([0-9a-f]+)$")
    if not rev or not Client(k) or not Digest(fp) then return Result("invalid") end
    if k~=client then return Result("client_mismatch") end
    if rev~=REV or rule~=RULE then return Result("rule_mismatch") end
    if fp~=build then return Result("build_mismatch") end
    return Result("compatible")
end
-- Explicit fixture calendar. Revision 1 remains a reproducible legacy policy.
function P.SeasonDescriptor(client,epoch)
    local build=Build();local policy=ns.SeasonRules
    if Client(client) and build and policy and policy.Schedule(epoch,epoch) then
        return table.concat({"2",client,policy.BALANCED_ID,tostring(epoch),build},"|")
    end
end
function P.ScopedSeasonDescriptor(client,epoch,population)
    local base=P.SeasonDescriptor(client,epoch)
    local code=ns.CompetitiveScope and ns.CompetitiveScope.Code(population,client)
    if base and code then
        return table.concat({"3",client,ns.SeasonRules.GLICKO_ID,tostring(epoch),Build(),code},"|")
    end
end
function P.CompareSeasonSimulated(client,epoch,body)
    local function Result(state)
        return {scope="SIMULATED",state=state,compatible=state=="compatible",rankEligible=false,originVerified=false}
    end
    local expected=P.SeasonDescriptor(client,epoch)
    if not expected then return Result("unavailable") end
    if body==nil then return Result("unknown") end
    if type(body)~="string" or #body>120 or body:find("%c") then return Result("invalid") end
    local rev,k,rule,start,fp=body:match("^(%d+)|(%a+)|([%w%-]+)|(%d+)|([0-9a-f]+)$")
    if not rev or not Client(k) or not Digest(fp) or tostring(tonumber(start))~=start
        or not ns.SeasonRules.Schedule(tonumber(start),tonumber(start)) then return Result("invalid") end
    if k~=client then return Result("client_mismatch") end
    if rev~="2" or rule~=ns.SeasonRules.BALANCED_ID then return Result("rule_mismatch") end
    if tonumber(start)~=epoch then return Result("schedule_mismatch") end
    if body~=expected then return Result("build_mismatch") end
    return Result("compatible")
end
function P.GetSnapshot()
    return {scope="LOCAL",state="disabled",rankEligible=false,originVerified=false,build=Build(),rule=RULE}
end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end

-- A review compares receipts from the existing sender-bound sync session.
-- It never trusts a majority, treats silence as evidence, or changes records.
-- Receipt lifetime is one local evidence generation and at most ten minutes.
local REVIEW_LIMIT,REVIEW_TTL=32,600
local function FiniteNonnegative(v)
    -- Reject secret or nonnumeric inputs before arithmetic or formatting.
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return false end
    end
    if type(v)~="number" then return false end
    -- WoW has native numeric predicates; ordinary Lua may not. Comparisons
    -- alone are not sufficient for NaN on optimized client runtimes.
    if type(math.isfinite)=="function" and not math.isfinite(v) then return false end
    if type(math.isnan)=="function" and math.isnan(v) then return false end
    -- A finite nonnegative number has a decimal/scientific representation.
    -- Reject NaN/Inf spellings, including platform-specific variants.
    local repr=tostring(v)
    if not (repr:match("^%-?%d+%.?%d*$") or repr:match("^%-?%d+%.?%d*[eE][+-]?%d+$")) then return false end
    return v>=0 and v<math.huge
end
local function Counter(v)
    return FiniteNonnegative(v) and v<=9007199254740991 and v==math.floor(v)
end
local function Clock(v) return FiniteNonnegative(v) end
local function ReviewPeer(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil
end
function P.NewReview(client,domain,context,scope)
    if not Client(client) or (domain~="ranked" and domain~="tournament")
        or type(context)~="string" or #context<1 or #context>120 or context:find("[%c|]")
        or (scope~="SIMULATED" and scope~="PEER") then return nil,"context" end
    local receipts,count={},0
    local D={}
    function D.Observe(s,now)
        -- Only call with a locally produced terminal status from an already
        -- validated exchange; this is NOT a validator of raw peer packets.
        if type(s)~="table" or s.client~=client or s.domain~=domain or s.context~=context
            or s.scope~=scope or s.mode~="delta" or s.completeness~="unknown"
            or s.rankEligible~=false or not ReviewPeer(s.peer) or not Counter(s.comparedRevision)
            or not Clock(now) or (s.state~="summary_agrees" and s.state~="differences_remaining") then
            return false,"invalid_receipt"
        end
        local old=receipts[s.peer]
        if old and (now<old.at or s.comparedRevision<old.revision) then return false,"stale_receipt" end
        if not old and count>=REVIEW_LIMIT then
            local key,at
            for id,r in pairs(receipts) do
                if not at or r.at<at or (r.at==at and id<key) then key,at=id,r.at end
            end
            receipts[key]=nil;count=count-1
        end
        if not old then count=count+1 end
        receipts[s.peer]={state=s.state,revision=s.comparedRevision,at=now}
        return true
    end
    function D.Snapshot(revision,now)
        local out={scope=scope,client=client,domain=domain,state="unconfirmed",
            matching=0,different=0,stale=0,retained=count,completeness="unknown",
            originVerified=false,rankEligible=false,cheatingProven=false}
        if not Counter(revision) or not Clock(now) then return out end
        for _,r in pairs(receipts) do
            if r.revision~=revision or now<r.at or now-r.at>REVIEW_TTL then out.stale=out.stale+1
            elseif r.state=="summary_agrees" then out.matching=out.matching+1
            else out.different=out.different+1 end
        end
        if out.different>0 then out.state="differences_detected"
        elseif out.matching>0 then out.state="summaries_agree" end
        return out
    end
    return D
end
