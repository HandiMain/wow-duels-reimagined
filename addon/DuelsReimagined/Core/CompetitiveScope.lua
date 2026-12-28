local _,ns=...
-- One competitive population identity. No storage, polling or network owner.
local P={};ns.CompetitiveScope=P
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Plain(v) end
end
local function RegionFor(id)
    id=Plain(id)
    if id==1 then return "US" elseif id==3 then return "EU" end
end
local function RulesetFor(pvp,rp,hardcore)
    if type(pvp)~="boolean" or type(rp)~="boolean" or type(hardcore)~="boolean" then return nil end
    if hardcore then return "hardcore" end
    if rp then return pvp and "rp-pvp" or "rp" end
    return pvp and "pvp" or "normal"
end
local function ReadRuleset(client,api,flags)
    if client=="retail" then return "retail" end
    if client~="forever" or type(api)~="table" or type(flags)~="table" then return nil end
    local function Flag(key)
        local id=Plain(flags[key])
        if type(id)~="number" or not tostring(id):match("^%d+$") or id<1 or id>100000 then return nil end
        return Read(api.IsGameRuleActive,id)
    end
    return RulesetFor(Flag("PvPRuleset"),Flag("RPRuleset"),Flag("HardcoreRuleset"))
end
local function FactionFor(value)
    value=Plain(value)
    if value=="Alliance" or value=="Horde" or value=="Neutral" then return value end
end
local function Detect(client,regionFn,api,flags,factionFn)
    return {client=client,region=RegionFor(Read(regionFn)),
        ruleset=ReadRuleset(client,api,flags),faction=FactionFor(Read(factionFn,"player"))}
end
function P.GetCurrent()
    return Detect(ns.Client.Kind(),GetCurrentRegion,C_GameRules,Enum and Enum.GameRule,UnitFactionGroup)
end
function P.Key(s)
    s=Plain(s)
    if type(s)~="table" then return nil end
    local c,r,m,f=Plain(s.client),Plain(s.region),Plain(s.ruleset),Plain(s.faction)
    if r~="EU" and r~="US" then return nil end
    if f~="Alliance" and f~="Horde" then return nil end
    if not ((c=="retail" and m=="retail") or (c=="forever" and
        (m=="normal" or m=="pvp" or m=="rp" or m=="rp-pvp"))) then return nil end
    return c..":"..r..":"..m..":"..f
end
function P.Matches(expected,record)
    local key=P.Key(expected)
    return key~=nil and key==P.Key(record)
end
-- Compact, reversible population code for the existing bounded wire tokens.
local regionCodes={EU="e",US="u"}
local modeCodes={retail="s",normal="n",pvp="p",rp="r",["rp-pvp"]="b"}
local factionCodes={Alliance="a",Horde="h"}
function P.Code(key,client)
    if type(key)~="string" then return nil end
    local c,r,m,f=key:match("^([%a]+):([%a]+):([%a%-]+):([%a]+)$")
    if c~=client or P.Key({client=c,region=r,ruleset=m,faction=f})~=key then return nil end
    return regionCodes[r]..modeCodes[m]..factionCodes[f]
end
function P.TokenPrefix(key,client)
    local code=P.Code(key,client);return code and code.."-"
end
function P.TokenMatches(key,client,token)
    local prefix=P.TokenPrefix(key,client)
    return prefix~=nil and type(token)=="string" and #token<=32 and #token>#prefix
        and token:match("^[%w%-]+$")~=nil and token:sub(1,#prefix)==prefix
end
function P.SessionMatches(key,client,session)
    if type(session)~="string" then return false end
    local a,b=session:match("^([%w%-]+):([%w%-]+)$")
    return P.TokenMatches(key,client,a) and P.TokenMatches(key,client,b)
end
-- Scoped competitive data is enabled for private two-account verification.
-- This does not certify multiplayer behavior or authorize public release.
function P.RankedReady() return true end
