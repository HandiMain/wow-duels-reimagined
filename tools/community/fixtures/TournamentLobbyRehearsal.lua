local _,ns=...
local L=ns.TournamentLobby
local function RefreshUI() end
local function Rehearsal(resolver,clock)
    -- Same wire/model on both sides, with synchronous in-memory delivery
    -- instead of the live session adapter. No fake production role.
    local host,player,peerID
    local function ctx(role)
        local p=resolver();if not p or p.scope~="SIMULATED" or not p.event or p.role=="player" and not p.member then return nil end
        local members={}
        -- Explicitly fictional, display-only class assignments for the
        -- temporary visual rehearsal; never supply classes to live rooms.
        local sampleClasses={"MAGE","WARRIOR","DRUID","ROGUE","PRIEST","HUNTER","WARLOCK","SHAMAN"}
        for i,m in ipairs(p.roster or {})do members[m.guid]={guid=m.guid,name=m.name,level=m.level,checkedIn=m.checkedIn,class=sampleClasses[(i-1)%#sampleClasses+1]}end
        members[p.event.owner]={guid=p.event.owner,name=p.event.organizer,host=true,class="PALADIN"}
        if p.role=="player" then peerID=p.member.guid
        elseif not peerID or not members[peerID] then
            local ids={};for guid in pairs(members)do if guid~=p.event.owner then ids[#ids+1]=guid end end
            table.sort(ids);peerID=ids[1]
        end
        local me=role=="host" and p.event.owner or peerID
        if not me or not members[me] then return nil end
        return {event=p.event.id,role=role,owner=p.event.owner,me=me,name=members[me].name,title=p.event.draft.name,members=members,count=p.event.count,capacity=p.event.draft.capacity,
            online=true,now=(clock or GetServerTime)(),meeting=p.event.draft.meeting,finalized=p.finalized,rosterComplete=true,simulation=true,
            bestOf=p.event.draft.bestOf,location=p.event.draft.location,startAt=p.event.draft.startAt,
            checkin=role=="player" and p.member and not p.member.checkedIn and not p.bracket and p.now>=p.event.draft.startAt-1800 and p.now<p.event.draft.startAt,
            match=role=="player" and p.match and p.match.opponent or nil}
    end
    host=L.New(function()return ctx("host")end,function(_,guid,body)
        local c=ctx("host");if not c then return false,"unavailable" end
        if guid==peerID then return player.Receive({guid=c.me,name=c.name},body)end
        return true -- other sample participants have no local UI instance
    end,RefreshUI)
    player=L.New(function()return ctx("player")end,function(_,_,body)
        local c=ctx("player");if not c then return false,"unavailable" end
        return host.Receive({guid=c.me,name=c.name},body)
    end,RefreshUI)
    local D={}
    local function Current()
        local p=resolver();return p and p.role=="player" and player or host
    end
    local function Pump()
        for i=1,64 do
            local a,b=host.Tick(),player.Tick()
            if not a and not b then break end
        end
    end
    for _,k in ipairs({"Snapshot","Draft","Read","Reply","Mute","Discard","Refresh"})do
        local key=k;D[key]=function(...)return Current()[key](...)end
    end
    function D.Send(kind,retry)local ok,why=Current().Send(kind,retry);if ok then Pump()end;return ok,why end
    function D.SimulatePeer()
        local p=resolver();if not p then return false,"No test tournament." end
        local other=p.role=="host" and player or host
        if not other.Snapshot() then return false,"Fill some registration slots first." end
        other.Draft(p.role=="host" and "Ready for the tournament. Where do we meet?" or "Welcome! Please meet at the published meeting zone.")
        local ok,why=other.Send(p.role=="host" and "N" or "A")
        if ok then Pump()end
        return ok,why
    end
    return D
end

return Rehearsal
