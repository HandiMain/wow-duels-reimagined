local addon,ns=...
-- Single version/build-channel reader. TOC metadata declares the installed
-- build; only a reviewed, matching shipped release entry authorizes a release
-- label. Discovery uses the shared transport. Nothing here publishes.
local U={};ns.UpdateNotices=U
local function Plain(v)
    if ns.RuntimeSafety then return ns.RuntimeSafety.Plain(v) end
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret~=false then return nil end
    end
    if type(canaccessvalue)=="function" then
        local ok,allowed=pcall(canaccessvalue,v)
        if not ok or allowed~=true then return nil end
    end
    return v
end
function U.Parse(v)
    v=Plain(v)
    if type(v)~="string" or #v>16 then return nil end
    local a,b,c=v:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then return nil end
    a,b,c=tonumber(a),tonumber(b),tonumber(c)
    if a>99 or b>999 or c>999 or string.format("%d.%d.%d",a,b,c)~=v then return nil end
    return {a,b,c}
end
function U.Compare(a,b)
    a,b=U.Parse(a),U.Parse(b)
    if not a or not b then return nil end
    for i=1,3 do if a[i]~=b[i] then return a[i]>b[i] and 1 or -1 end end
    return 0
end
local function Metadata(key)
    local getter=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if type(getter)~="function" then return nil end
    local ok,v=pcall(getter,addon,key)
    if ok then return Plain(v) end
end
function U.InstalledVersion()
    local v=Metadata("Version")
    if U.Parse(v) then return v end
end
local function ReleaseVersion(r)
    if type(r)~="table" or r.demo~=false or r.candidate==true or type(r.version)~="string"
        or type(r.id)~="string" or #r.id<1 or #r.id>128 then return nil end
    local v=r.version:gsub("^v","")
    return U.Parse(v) and v or nil
end
function U.LatestPublished(catalogue)
    local best,version
    for _,r in ipairs(catalogue or ns.PatchNotesData or {}) do
        local v=ReleaseVersion(r)
        if v and (not version or U.Compare(v,version)==1) then best,version=r,v end
    end
    return best,version
end
local function Channel(v,catalogue)
    if not v then return "unknown" end
    local channel=Metadata("X-DR-Channel")
    if channel=="beta" or channel=="dev" then return channel end
    if channel=="release" then
        local _,released=U.LatestPublished(catalogue)
        if released==v then return "release" end
    end
    return "unknown"
end
function U.GetBuild()
    local v=U.InstalledVersion()
    return v,Channel(v)
end
function U.GetBuildPresentation(release)
    local v=U.InstalledVersion()
    local channel=Channel(v,release and {release} or nil)
    return v,channel=="release",channel
end
-- Extend the existing single P1 token, not its envelope. Old decoders accept
-- the token but their numerical update comparator cannot treat a suffix as a
-- release. No legacy numeric value or unknown channel can announce an update.
function U.PresenceToken()
    local v,c=U.GetBuild()
    return v and c~="unknown" and (v.."-"..c) or "?"
end
function U.DecodePresence(token)
    token=Plain(token)
    if type(token)~="string" or #token<1 or #token>32 then return false end
    if token=="?" then return true,nil,"unknown" end
    if not token:match("^[%w%._%-]+$") then return false end
    local v,c=token:match("^(%d+%.%d+%.%d+)%-(%a+)$")
    if v and (c=="beta" or c=="dev" or c=="release") then
        if not U.Parse(v) then return false end
        return true,v,c
    end
    return true,token,"unknown"
end
function U.DisplayVersion(v,c)
    v,c=Plain(v),Plain(c)
    if type(v)~="string" then return nil end
    if c=="beta" then return v.." BETA" end
    if c=="dev" then return v.." DEV" end
    if c=="release" then return v end
    return v.." (?)"
end
local function Plausible(mine,v)
    local current,p=U.Parse(mine),U.Parse(v)
    return current and p and U.Compare(v,mine)==1 and
        ((p[1]==current[1] and p[2]<=current[2]+1) or (p[1]==current[1]+1 and p[2]==0))
end
function U.Select(mine,roster)
    local current=U.Parse(mine)
    if not current or type(roster)~="table" or not roster.complete or roster.stale then return nil end
    local versions,seen={},{}
    for _,m in ipairs(roster.members or {}) do
        local v=Plain(m.version);local p=U.Parse(v)
        local id=Plain(m.guid)
        if m.status=="confirmed" and Plain(m.channel)=="release" and type(id)=="string" and id~="" and not seen[id]
            and p and Plausible(mine,v) then
            seen[id]=true;versions[v]=(versions[v] or 0)+1
        end
    end
    local best
    for v,n in pairs(versions) do
        if n>=2 and (not best or U.Compare(v,best)==1) then best=v end
    end
    return best
end
-- Keep a maximum of 64 time-limited observations. Only locally resolved
-- identities count. A change of guild, group or transport is not another vote.
local fallback={}
local function Reports(mine,roster)
    local db=ns.Settings and ns.Settings.UpdateMemory and ns.Settings.UpdateMemory() or fallback
    local now=type(GetServerTime)=="function" and Plain(GetServerTime()) or nil
    if type(now)~="number" or now~=now or now<=0 or now>=math.huge then return end
    local saved=type(db.votes)=="table" and db.votes or {}
    local rows,seen={},{}
    local function Add(id,v,at)
        if type(id)~="string" or #id==0 or #id>64 or seen[id] or #rows>=64
            or type(at)~="number" or not (at<=now and now-at<604800)
            or not Plausible(mine,v) then return end
        seen[id]=true
        rows[#rows+1]={guid=id,version=v,at=at,channel="release",status="confirmed"}
    end
    if roster and roster.complete and not roster.stale then
        for _,m in ipairs(roster.members or {}) do
            if m.status=="confirmed" and Plain(m.channel)=="release" then
                Add(Plain(m.guid),Plain(m.version),now)
            end
        end
    end
    for i=1,math.min(#saved,64) do
        local m=saved[i]
        if type(m)=="table" then Add(m.guid,m.version,m.at) end
    end
    db.votes=rows
    return U.Select(mine,{complete=true,members=rows})
end
function U.Observe(roster)
    local mine,channel=U.GetBuild()
    if channel~="release" then return end
    Reports(mine,roster)
end
function U.GetNotice()
    local mine,channel=U.GetBuild()
    local latest=channel=="release" and Reports(mine)
    if channel~="release" or not latest or U.Compare(latest,mine)~=1 then return nil end
    return {version=latest,mine=mine,source="peer"}
end
function U.GetStatus()
    local _,channel=U.GetBuild()
    if channel~="release" then return "development build; preview only" end
    local n=U.GetNotice()
    return n and ("newer peer-reported version "..n.version) or "no newer version confirmed by peers"
end
