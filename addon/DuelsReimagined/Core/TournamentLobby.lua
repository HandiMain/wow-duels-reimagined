local _,ns=...
-- One volatile room, bounded host-authorized relay, no visible chat or storage.
local L={};ns.TournamentLobby=L
local function Plain(v,n)
    return ns.RuntimeSafety.Accessible(v) and type(v)=="string" and #v<=n and not v:find("[%c|]") and v or nil
end
local function Copy(t)local o={};for k,v in pairs(t or {})do o[k]=v end;return o end
local function ID(v)return Plain(v,32) and v:match("^%d+%-%d+$")~=nil end
local function Packet(event,...)return table.concat({"Y",event,...},"|")end
function L.New(context,send,changed)
    local D,room={},nil
    local counter=0
    local function Notify()if changed then changed()end end
    local function Context()
        local c=context()
        if not c or not Plain(c.event,100) then room=nil;return nil end
        if not room or room.event~=c.event then room={event=c.event,messages={},seen={},receipts={},queue={},mute={},draft="",unread=0,lastSent=0,mode=false}end
        return c
    end
    local function Next(c)counter=counter+1;return tostring(c.now).."-"..counter end
    local function Add(c,m)
        if m.name==c.name and room.pending and room.pending.id==m.nonce then room.pending=nil end
        if room.seen[m.id] then return end
        if m.kind=="C" then room.mode=m.text=="1";return end
        if m.kind=="P" then room.pinned=m end
        if m.name~=c.name and room.mute[m.name] then return end
        room.seen[m.id]=true
        if m.name~=c.name then room.firstUnread=room.firstUnread or m.id;room.unread=room.unread+1 end
        room.messages[#room.messages+1]=m
        if #room.messages>120 then local old=table.remove(room.messages,1);room.seen[old.id]=nil end
    end
    local function Enqueue(c,guid,body)
        if #room.queue>=96 or #body>237 then return false end
        room.queue[#room.queue+1]={guid=guid,body=body,expires=c.now+45}
        return true
    end
    local function Relay(c,name,nonce,kind,reply,text)
        if name~=c.name and (kind~="N" or room.mode) then return false,"Announcements only." end
        local id=Next(c);local body=Packet(c.event,"M",id,nonce,name,kind,reply,text)
        local count=0;for guid in pairs(c.members)do if guid~=c.me then count=count+1 end end
        if #body>237 then return false,"Message too long. Shorten it." end
        if #room.queue+count>96 then return false,"Lobby busy. Try again." end
        Add(c,{id=id,nonce=nonce,name=name,kind=kind,reply=reply,text=text,time=c.now})
        for guid in pairs(c.members)do if guid~=c.me then Enqueue(c,guid,body)end end
        return true,body
    end
    function D.Refresh()local c=Context();Notify();return c end
    function D.Snapshot()
        local c=Context();if not c then return nil end
        local o=Copy(c);o.messages={}
        for i,m in ipairs(room.messages)do o.messages[i]=Copy(m)end
        o.draft=room.draft;o.unread=room.unread;o.firstUnread=room.firstUnread;o.pinned=room.pinned and Copy(room.pinned)
        o.pending=room.pending and Copy(room.pending);o.reply=room.reply;o.mode=room.mode
        return o
    end
    function D.Draft(text)if Context() and type(text)=="string" then room.draft=text end end
    function D.Read()if Context() then room.unread=0;room.firstUnread=nil end end
    function D.Reply(id)if Context()then room.reply=ID(id) and id or nil;Notify()end end
    function D.Mute(name)if Context() and Plain(name,100)then room.mute[name]=not room.mute[name];Notify()end end
    function D.Discard()if Context() and room.pending and room.pending.status=="failed" then room.pending=nil;Notify()end end
    function D.Send(kind,retry)
        local c=Context();if not c or not c.online then return false,"Lobby unavailable." end
        if room.pending and not retry then return false,"Wait for organizer confirmation or retry." end
        if c.now-room.lastSent<2 then return false,"Please wait before sending again." end
        local p=retry and room.pending
        if retry and (not p or p.status~="failed") then return false,"Nothing to retry." end
        kind=p and p.kind or kind or "N"
        if kind~="N" and kind~="A" and kind~="P" and kind~="C" then return false end
        if c.role~="host" and (kind~="N" or room.mode) then return false,"Announcements only." end
        local text=Plain(p and p.text or kind=="C" and (room.mode and "0" or "1") or room.draft,180)
        if not text or not text:match("%S") then return false,"Enter plain text without links or control characters." end
        local nonce=p and p.id or Next(c);local reply=p and p.reply or room.reply or "-"
        local ok,why
        if c.role=="host" then ok,why=Relay(c,c.name,nonce,kind,reply,text)
        else
            if #Packet(c.event,"M",nonce,nonce,c.name,kind,reply,text)>230 then return false,"Message too long. Shorten it." end
            ok=Enqueue(c,c.owner,Packet(c.event,"S",nonce,kind,reply,text));why="Lobby queue full."
            if ok then room.pending={id=nonce,kind=kind,reply=reply,text=text,status="queued",deadline=c.now+45}end
        end
        if ok then room.lastSent=c.now;if kind~="C" then room.draft="";room.reply=nil end;Notify();return true end
        return false,why
    end
    function D.Receive(actor,body)
        local c=Context()
        if not c or not c.online or type(actor)~="table" or not Plain(actor.guid,64) or type(body)~="string" or #body>237 then return false end
        local f={};for s in (body.."|"):gmatch("(.-)|")do f[#f+1]=s end
        if f[1]~="Y" or f[2]~=c.event then return false end
        if c.role=="host" then
            local m=c.members[actor.guid]
            if not m or actor.guid==c.me or m.name~=actor.name or #f~=7 or f[3]~="S" or not ID(f[4]) or f[5]~="N" or (f[6]~="-" and not ID(f[6])) or not Plain(f[7],180) or not f[7]:match("%S") then return false end
            local old=room.receipts[actor.guid]
            if old and old.nonce==f[4] then Enqueue(c,actor.guid,old.body);return true end
            if old and c.now-old.time<2 then return false end
            local ok,reply=Relay(c,m.name,f[4],"N",f[6],f[7])
            if not ok then Enqueue(c,actor.guid,Packet(c.event,"X",f[4]));return false end
            room.receipts[actor.guid]={nonce=f[4],body=reply,time=c.now};Notify();return true
        elseif actor.guid==c.owner then
            if f[3]=="X" and #f==4 and room.pending and room.pending.id==f[4] then room.pending.status="failed";Notify();return true end
            if #f~=9 or f[3]~="M" or not ID(f[4]) or not ID(f[5]) or not Plain(f[6],100) or not Plain(f[9],180) or (f[8]~="-" and not ID(f[8])) or (f[7]~="N" and f[7]~="A" and f[7]~="P" and f[7]~="C") then return false end
            if f[7]~="N" and f[6]~=c.members[c.owner].name then return false end
            Add(c,{id=f[4],nonce=f[5],name=f[6],kind=f[7],reply=f[8],text=f[9],time=c.now});Notify();return true
        end
        return false
    end
    function D.Tick()
        local c=Context();if not c then return false end
        local dirty=false
        if room.pending and room.pending.status~="failed" and c.now>=room.pending.deadline then room.pending.status="failed";dirty=true end
        local row=room.queue[1]
        if row and (row.expires<=c.now or not c.online) then table.remove(room.queue,1);dirty=true
        elseif row then
            local ok,why=send(c.event,row.guid,row.body)
            if ok or why~="busy" then
                table.remove(room.queue,1)
                if c.role=="player" and room.pending then room.pending.status=ok and "awaiting organizer" or "failed";dirty=true end
            end
        end
        if dirty then Notify()end
        return #room.queue>0 or room.pending and room.pending.status~="failed"
    end
    return D
end
local timer
local function RefreshUI()if ns.TournamentLobbyUI then ns.TournamentLobbyUI.Refresh()end end
local live=L.New(function()return ns.TournamentSession.LobbyContext()end,function(...)return ns.TournamentSession.LobbySend(...)end,RefreshUI)
local function Arm()
    if timer or not C_Timer or not C_Timer.NewTimer then return end
    timer=C_Timer.NewTimer(.5,function()timer=nil;if live.Tick()then Arm()end end)
end
function L.Refresh()live.Refresh()end
function L.Receive(actor,body)local ok=live.Receive(actor,body);Arm();return ok end
function L.Live()return live end
function L.Send(kind,retry)local ok,why=live.Send(kind,retry);if ok then Arm()end;return ok,why end
function L.Rehearsal(resolver,clock)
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
