local _,ns=...
-- Bookmark references only. Existing challenge and achievement owners calculate progress.
local O={};ns.Objectives=O
local cache,signature
local function Text(v) return type(v)=="string" and #v>0 and #v<=100 and not v:find("[%c|]") end
local function Key(v)
    if not Text(v) then return nil end
    local k,t,id=v:match("^(%a+):(%d+):([%w_%-]+)$")
    if (k=="daily" or k=="weekly") and #t<=10 and tonumber(t)>0 then return k,tonumber(t),id end
    id=v:match("^achievement:([%w_%-]+)$")
    if id then return "achievement",nil,id end
end
function O.Validate(raw)
    if type(raw)~="table" then return nil end
    local clean,seen,n={},{},0
    for i,v in pairs(raw) do
        if type(i)~="number" or i<1 or i>3 or i~=math.floor(i) or not Key(v) or seen[v] then return nil end
        seen[v]=true;clean[i]=v;n=n+1
    end
    if #clean~=n then return nil end
    for i=1,n do if not clean[i] then return nil end end
    return clean
end
function O.ChallengeKey(kind,reset,id)
    if (kind~="daily" and kind~="weekly") or type(reset)~="number" or reset~=math.floor(reset)
        or reset<1 or reset>4102444800 or not Text(id) then return nil end
    local key=kind..":"..string.format("%.0f",reset)..":"..id
    if Key(key) then return key end
end
function O.AchievementKey(id)
    if Text(id) and Key("achievement:"..id) then return "achievement:"..id end
end
function O.Now()
    if type(GetServerTime)~="function" then return nil end
    local ok,v=pcall(GetServerTime)
    if ok and ns.RuntimeSafety then v=ns.RuntimeSafety.Plain(v,nil,"number") end
    if ok and type(v)=="number" and v>=1 and v<=4102444800 then return math.floor(v) end
end
function O.Invalidate() cache=nil;signature=nil end
function O.IsBookmarked(key)
    for _,v in ipairs(ns.Settings.GetObjectiveBookmarks() or {}) do if v==key then return true end end
    return false
end
local function SafeRead(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and type(v)=="table" then return v end
end
-- Explicitly distinguish unavailable progress from an expired/completed goal.
function O.Resolve(keys,now)
    local result={rows={},expired={},nextReset=nil}
    local challenges,achievements,readC,readA
    for _,key in ipairs(keys) do
        local kind,reset,id=Key(key)
        local found,expired
        if kind=="daily" or kind=="weekly" then
            if now and now>=reset then expired=true
            elseif now then
                if not readC then readC=true;challenges=SafeRead(ns.CompetitiveStorage and ns.CompetitiveStorage.ReadChallenges,now) end
                if challenges and challenges.available and challenges[kind.."Reset"]==reset then
                    for _,r in ipairs(challenges[kind] or {}) do
                        if r.key==id then found={key=key,kind=kind,id=id,title=r.description,progress=r.progress,target=r.target,complete=r.complete==true};break end
                    end
                end
                result.nextReset=math.min(result.nextReset or reset,reset)
            end
        elseif kind=="achievement" then
            if not readA then readA=true;achievements=SafeRead(ns.Achievements and ns.Achievements.Current) end
            if achievements and achievements.scope=="LOCAL" and not achievements.storageReason and not achievements.recordingDisabled then
                for _,r in ipairs(achievements.rows or {}) do
                    if r.id==id and not r.hidden and not r.unavailable and not r.testOnly then
                        found={key=key,kind=kind,id=id,title=r.title,progress=r.progress,target=r.target,complete=r.earned==true};break
                    end
                end
            end
        end
        if expired then result.expired[#result.expired+1]=key
        elseif found and type(found.title)=="string" and type(found.progress)=="number" and type(found.target)=="number"
            and found.target>0 and found.progress>=0 and found.progress<=found.target then
            result.rows[#result.rows+1]=found
        else
            result.rows[#result.rows+1]={key=key,kind=kind,id=id,title="Progress unavailable",unavailable=true}
        end
    end
    return result
end
function O.Remove(keys)
    local old=ns.Settings.GetObjectiveBookmarks()
    if not old then return false end
    local drop={};for _,k in ipairs(keys)do drop[k]=true end
    local keep={};for _,k in ipairs(old)do if not drop[k] then keep[#keep+1]=k end end
    if #old==#keep then return true end
    if not ns.Settings.SetObjectiveBookmarks(keep) then return false end
    O.Invalidate();return true
end
function O.Model()
    local keys=ns.Settings.GetObjectiveBookmarks()
    if not keys or #keys==0 then O.Invalidate();return {rows={}} end
    local now=O.Now()
    local sig=table.concat(keys,"|")
    if cache and signature==sig and (not cache.nextReset or not now or now<cache.nextReset) then return cache end
    local model=O.Resolve(keys,now)
    if #model.expired>0 and O.Remove(model.expired) then
        keys=ns.Settings.GetObjectiveBookmarks() or {}
        model=O.Resolve(keys,now);sig=table.concat(keys,"|")
    end
    cache,signature=model,sig
    return model
end
function O.Toggle(key)
    if not Key(key) then return false,"Objective unavailable" end
    local keys=ns.Settings.GetObjectiveBookmarks()
    if not keys then return false,"Bookmarks unavailable" end
    for _,v in ipairs(keys) do if v==key then return O.Remove({key}) end end
    if #keys>=3 then return false,"You can bookmark up to three objectives" end
    local row=O.Resolve({key},O.Now()).rows[1]
    if not row or row.unavailable or row.complete then return false,"Objective unavailable" end
    keys[#keys+1]=key
    if not ns.Settings.SetObjectiveBookmarks(keys) then return false,"Bookmarks unavailable" end
    O.Invalidate();return true
end
