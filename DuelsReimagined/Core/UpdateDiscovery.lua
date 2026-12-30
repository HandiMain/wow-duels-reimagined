local _,ns=...
-- Optional release hints. No game state, URLs or player IDs travel in U1.
-- Existing P1 and D1 messages stay readable by clients without this module.
local U,Comm,D=ns.UpdateNotices,ns.Communication,ns.OpponentDiscovery
local started=false
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return ns.RuntimeSafety.Plain(v) end
end
local function Clock()
    local t=Read(GetServerTime)
    if type(t)=="number" and t>0 and t<math.huge then return t end
end
local function Recent(t,now,window)
    return type(t)=="number" and t<=now and now-t<window
end
local function Allowed()
    return ns.Settings.Get("notificationEnabled")==true and
        Read(InCombatLockdown)==false and Read(IsInInstance)==false and
        ns.DuelDetection.GetState()=="idle" and Comm.GetAvailability()
end
local function Id(g)
    return type(g)=="string" and #g<=64 and g:match("^Player%-%w[%w%-]*$")
end
-- Use the game's own guild directory. Missing, ambiguous or unreadable
-- roster entries cannot cast votes. No forced guild roster refresh.
local function GuildDirectory()
    local count=Read(GetNumGuildMembers)
    if type(count)~="number" or count<1 or count>1000 or
        type(GetGuildRosterInfo)~="function" then return {} end
    local entries={}
    for i=1,count do
        local ok,name,_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,guid=pcall(GetGuildRosterInfo,i)
        if ok then
            local key=D.NormalizeSender(ns.RuntimeSafety.Plain(name))
            guid=ns.RuntimeSafety.Plain(guid)
            if key and Id(guid) then
                if entries[key]==nil then entries[key]=guid else entries[key]=false end
            end
        end
    end
    return entries
end
-- Rolling caps survive /reload. A failed send consumes its slot as well.
local function Budget(db,field,key,now)
    local list=type(db[field])=="table" and db[field] or {}
    local keep={}
    for i=1,math.min(4,#list) do
        local row=list[i]
        if type(row)=="table" and Recent(row.at,now,600) then
            if row.key==key or Recent(row.at,now,60) then return false end
            keep[#keep+1]=row
        end
    end
    if #keep>=4 then return false end
    keep[#keep+1]={key=key,at=now}
    db[field]=keep
    return true
end
function U.StartDiscovery(refresh)
    local mine,channel=U.GetBuild()
    if started or channel~="release" then return end
    local db=ns.Settings.UpdateMemory()
    if not db then return end
    started=true
    local pending,rosterAt,directory
    local scheduled=false
    local function Report(guid,v)
        if not Id(guid) or U.Compare(v,mine)~=1 then return end
        local me=Read(UnitGUID,"player")
        if not Id(me) or guid==me then return end
        U.Observe({complete=true,members={{status="confirmed",guid=guid,channel="release",version=v}}})
        if U.GetNotice() then refresh() end
    end
    local function Ask()
        local d=D.GetSnapshot()
        local peer=d.state=="compatible" and d.opponent
        if not peer or not Id(peer.guid) or not peer.key or not peer.route or not Allowed() then return end
        local now=Clock()
        if not now or U.GetNotice() or not Budget(db,"queries",peer.guid,now) then return end
        pending={guid=peer.guid,key=peer.key,at=now}
        if not Comm.Send("U1","Q|"..mine,"WHISPER",peer.route) then pending=nil end
    end
    local function GuildSend(kind,now)
        if not now or not Allowed() or Read(IsInGuild)~=true or Recent(db.guildAt,now,1800) then return end
        db.guildAt=now
        Comm.Send("U1",kind.."|"..mine,"GUILD")
    end
    local function GuildReceive(kind,v,sender,now)
        if Read(IsInGuild)~=true then return end
        if not Recent(rosterAt,now,45) then
            directory=GuildDirectory()
            rosterAt=now
        end
        local guid=directory[D.NormalizeSender(sender)]
        if not guid or guid==Read(UnitGUID,"player") then return end
        Report(guid,v)
        -- Only newer installs answer a login. Random delay spreads replies.
        -- Stop once two members have already answered at our version.
        if scheduled or kind~="G" or U.Compare(mine,v)~=1 or Recent(db.guildAt,now,1800) then return end
        scheduled={}
        C_Timer.After(math.random(3,18),function()
            local send=scheduled and scheduled.count~=2
            scheduled=false
            if send then GuildSend("A",Clock()) end
        end)
    end
    Comm.Subscribe("U1",function(body,route,sender)
        if #body>18 then return end
        local kind,v=body:match("^([GAQR])|(%d+%.%d+%.%d+)$")
        if not v or not U.Parse(v) or not Allowed() then return end
        local now=Clock()
        if not now then return end
        if route=="GUILD" and (kind=="G" or kind=="A") then
            GuildReceive(kind,v,sender,now)
            if scheduled and v==mine then
                local guid=directory and directory[D.NormalizeSender(sender)]
                if guid and (scheduled.count or 0)<2 and not scheduled[guid] then
                    scheduled[guid]=true;scheduled.count=(scheduled.count or 0)+1
                end
            end
        elseif route=="WHISPER" then
            local key=D.NormalizeSender(sender)
            if not key then return end
            if kind=="R" and pending and key==pending.key and Recent(pending.at,now,12) then
                local guid=pending.guid
                pending=nil
                Report(guid,v)
            elseif kind=="Q" and U.Compare(mine,v)==1 and D.RecentReply(sender)
                and Budget(db,"answers",key,now) then
                Comm.Send("U1","R|"..mine,"WHISPER",sender)
            end
        end
    end)
    D.Subscribe(Ask)
    C_Timer.After(math.random(12,28),function()
        if not U.GetNotice() then GuildSend("G",Clock()) end
    end)
end
