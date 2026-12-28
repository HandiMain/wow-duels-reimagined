local _,ns=...
-- Shared read boundary for client values. Callers still own domain meaning:
-- nil is not false, an unreadable cooldown is not zero, and API presence
-- is not evidence that a gameplay system exists on this client.
-- Explicit environments keep isolated replay APIs separate from live WoW.
local S={};ns.RuntimeSafety=S
function S.Accessible(v,env)
    env=env or _G
    local probe=env.issecretvalue
    if type(probe)=="function" then
        local ok,secret=pcall(probe,v)
        if not ok or secret~=false then return false end
    end
    probe=env.canaccessvalue
    if type(probe)=="function" then
        local ok,allowed=pcall(probe,v)
        if not ok or allowed~=true then return false end
    end
    if type(v)=="table" then
        probe=env.issecrettable
        if type(probe)=="function" then
            local ok,secret=pcall(probe,v)
            if not ok or secret~=false then return false end
        end
    end
    return true
end
function S.Plain(v,env,kind)
    if S.Accessible(v,env) and (not kind or type(v)==kind) then return v end
    return nil
end
-- Explicit success bit preserves a readable nil/false result.
function S.ReadFive(fn,...)
    if type(fn)~="function" then return false end
    local ok,a,b,c,d,e=pcall(fn,...)
    if not ok or not S.Accessible(a) or not S.Accessible(b) or not S.Accessible(c)
        or not S.Accessible(d) or not S.Accessible(e) then return false end
    return true,a,b,c,d,e
end
function S.Field(t,k,env)
    if not S.Accessible(t,env) or type(t)~="table" or not S.Accessible(k,env) then return false end
    local ok,v=pcall(function()return t[k]end)
    if not ok or not S.Accessible(v,env) then return false end
    return true,v
end
function S.Length(t,limit,env)
    if not S.Accessible(t,env) or type(t)~="table" then return nil end
    local ok,n=pcall(function()return #t end)
    if not ok or not S.Accessible(n,env) or type(n)~="number"
        or n~=n or n<0 or n>limit or n%1~=0 then return nil end
    return n
end

-- Bounded spell metadata lookup shared by recording and review. Exact ID only.
-- No persistence, override substitution, continuous driver or description reads in combat.
function S.NewReviewSpellResolver(api)
    api=api or _G
    local R,cache,ring={}, {}, {}
    local cursor,count=1,0
    local LIMIT=256
    local function Plain(v,kind)return S.Plain(v,api,kind)end
    local function ID(v)return Plain(v,"number") and v==v and v>0 and v<=2147483647 and v%1==0 end
    local function Read(fn,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if ok then return Plain(v)end
    end
    local function Text(v,max)
        v=Plain(v,"string")
        if not v or v=="" then return nil end
        return v:gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("|H.-|h(.-)|h","%1"):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("[%c|]"," "):sub(1,max)
    end
    local function Entry(id)
        local e=cache[id];if e then return e end
        local old=ring[cursor]
        if old then cache[old]=nil else count=count+1 end
        ring[cursor]=id;cursor=cursor%LIMIT+1;e={};cache[id]=e
        return e
    end
    local function Identity(id,e)
        if e.name and e.icon then return end
        local now=Read(api.GetTime)
        if type(now)=="number" and now==now then
            if e.identityChecked and now-e.identityChecked<1 then return end
            e.identityChecked=now
        end
        local spell=api.C_Spell
        local data=Read(spell and spell.GetSpellInfo,id)
        if type(data)=="table" then
            local ok,n=S.Field(data,"name",api);if ok then e.name=Text(n,80) or e.name end
            local good,i=S.Field(data,"iconID",api);if good and ID(i) then e.icon=i end
        end
        if (not e.name or not e.icon) and type(api.GetSpellInfo)=="function" then
            local ok,n,_,i=pcall(api.GetSpellInfo,id)
            if ok then e.name=e.name or Text(n,80);if ID(i) then e.icon=e.icon or i end end
        end
    end
    function R.Identity(id)
        if not ID(id) then return nil,nil end
        local e=Entry(id);Identity(id,e);return e.name,e.icon
    end
    function R.PeekIdentity(id)
        if not ID(id) then return nil,nil end
        local e=cache[id];if e then return e.name,e.icon end
    end
    function R.Describe(id,request)
        if not ID(id) or Read(api.InCombatLockdown)~=false then return nil,"unavailable" end
        local e=Entry(id);Identity(id,e)
        local now=Read(api.GetTime)
        if type(now)~="number" or now~=now then now=nil end
        -- Current descriptions may change with talents; refresh on demand.
        if not e.checked or not now or now-e.checked>=10 then
            local fn=api.C_Spell and api.C_Spell.GetSpellDescription or api.GetSpellDescription
            e.description=Text(Read(fn,id),1600);e.checked=now
        end
        if e.description then return e.description,"ready" end
        if request and not e.requested then
            local fn=api.C_Spell and api.C_Spell.RequestLoadSpellData or api.RequestLoadSpellData
            if type(fn)=="function" then
                e.requested=true;e.requestedAt=now;local ok,result=pcall(fn,id)
                e.pending=ok and S.Accessible(result,api) and result~=false
            end
        end
        if e.pending and now and e.requestedAt and now-e.requestedAt>=10 then e.pending=false end
        return nil,e.pending and "pending" or "unavailable"
    end
    function R.Arrived(id)
        if not ID(id) then return false end
        local e=cache[id];if not e or not e.requested or e.arrived then return false end
        e.arrived=true;e.checked=nil;e.description=nil;e.pending=false;e.identityChecked=nil;e.name=nil;e.icon=nil
        return true
    end
    function R.Stats()return count,LIMIT end
    return R
end
ns.ReviewSpellInfo=S.NewReviewSpellResolver(_G)
