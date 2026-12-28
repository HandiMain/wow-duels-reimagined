local _,ns=...
-- One volatile room, bounded host-authorized relay, no visible chat or storage.
local L={};ns.TournamentLobby=L
local function Plain(v,n)
    return ns.RuntimeSafety.Accessible(v) and type(v)=="string" and #v<=n and not v:find("[%c|]") and v or nil
end
local function Copy(t)local o={};for k,v in pairs(t or {})do o[k]=v end;return o end
local function ID(v)return Plain(v,32) and v:match("^%d+%-%d+$")~=nil end
-- Message IDs use server seconds and a local sequence, not string order.
local function Newer(id,prior)
    if not prior then return true end
    local a,b=id:match("^(%d+)%-(%d+)$")
    local x,y=prior:match("^(%d+)%-(%d+)$")
    return tonumber(a)>tonumber(x) or tonumber(a)==tonumber(x) and tonumber(b)>tonumber(y)
end
local function Packet(event,...)return table.concat({"Y",event,...},"|")end
function L.New(context,send,changed)
    local D,room={},nil
    local counter=0
    local function Notify()if changed then changed()end end
    local function Context()
        local c=context()
        if not c or not Plain(c.event,100) then room=nil;return nil end
        if not room or room.event~=c.event or room.me~=c.me or room.owner~=c.owner then
            room={event=c.event,me=c.me,owner=c.owner,messages={},seen={},receipts={},requests={},queue={},
                mute={},draft="",unread=0,lastSent=0,mode=false}
        end
        return c
    end
    local function Next(c)counter=counter+1;return tostring(c.now).."-"..counter end
    local function Add(c,m)
        if m.kind=="C" then
            if not Newer(m.id,room.modeID) then return false end
            room.modeID=m.id;room.mode=m.text=="1";return true
        end
        if room.seen[m.id] then return false end
        if m.kind=="P" then
            if not Newer(m.id,room.pinned and room.pinned.id) then return false end
            room.pinned=m
        end
        if m.kind=="N" and m.name~=c.name and room.mute[m.name] then return false end
        local pending=room.pending
        if pending and m.name==c.name and pending.id==m.nonce then
            if pending.text~=m.text or pending.kind~=m.kind or pending.reply~=m.reply then return false end
            room.pending=nil
        end
        room.seen[m.id]=true
        if m.name~=c.name then room.firstUnread=room.firstUnread or m.id;room.unread=room.unread+1 end
        room.messages[#room.messages+1]=m
        if #room.messages>120 then
            local old=table.remove(room.messages,1);room.seen[old.id]=nil
            if room.reply==old.id then room.reply=nil end
            if old.id==room.firstUnread then
                room.unread=room.unread-1;room.firstUnread=nil
                for _,row in ipairs(room.messages) do
                    if row.name~=c.name then room.firstUnread=row.id;break end
                end
            end
        end
        return true
    end
    local function Enqueue(c,guid,body)
        if #room.queue>=96 or #body>237 then return false end
        -- A full organizer queue needs 48 seconds even without contention.
        -- Never lengthen the player's 45-second confirmation window.
        room.queue[#room.queue+1]={guid=guid,body=body,expires=c.now+(c.role=="host" and 60 or 45)}
        return true
    end
    local function Relay(c,name,nonce,kind,reply,text,sender)
        if name~=c.name and (kind~="N" or room.mode) then return false,"Announcements only." end
        local id=Next(c);local body=Packet(c.event,"M",id,nonce,name,kind,reply,text)
        local count=0;for guid in pairs(c.members)do if guid~=c.me then count=count+1 end end
        if #body>237 then return false,"Message too long. Shorten it." end
        if #room.queue+count>96 then return false,"Lobby busy. Try again." end
        Add(c,{id=id,nonce=nonce,name=name,kind=kind,reply=reply,text=text,time=c.now})
        -- The author's copy is also their receipt. Deliver it first in this batch.
        if sender then Enqueue(c,sender,body) end
        for guid in pairs(c.members)do if guid~=c.me and guid~=sender then Enqueue(c,guid,body)end end
        return true,body
    end
    function D.Refresh()
        local c=Context()
        if c and c.finalized then
            room.queue={};room.receipts={};room.requests={};room.pending=nil;room.draft="";room.reply=nil
        end
        if c and c.role=="host" then
            -- A departing member must not inherit queued copies on rejoining.
            for i=#room.queue,1,-1 do
                if not c.members[room.queue[i].guid] then table.remove(room.queue,i) end
            end
            for id in pairs(room.receipts) do if not c.members[id] then room.receipts[id]=nil end end
            for id in pairs(room.requests) do if not c.members[id] then room.requests[id]=nil end end
        end
        Notify();return c
    end
    function D.Pending() return room and #room.queue or 0 end
    function D.Working()
        return room and (#room.queue>0 or room.pending and room.pending.status~="failed")
    end
    -- Reopening the window repairs a missed chat lock/unlock. No history is requested.
    function D.CheckMode()
        local c=Context()
        if not c or not c.online or c.role~="player" or room.lastCheck and c.now-room.lastCheck<5 then return false end
        if not Enqueue(c,c.owner,Packet(c.event,"Q",room.mode and "1" or "0")) then return false end
        room.lastCheck=c.now;return true
    end
    function D.Snapshot()
        local c=Context();if not c then return nil end
        local o=Copy(c);o.messages={}
        for i,m in ipairs(room.messages)do o.messages[i]=Copy(m)end
        o.draft=room.draft;o.unread=room.unread;o.firstUnread=room.firstUnread;o.pinned=room.pinned and Copy(room.pinned)
        o.pending=room.pending and Copy(room.pending);o.reply=room.reply;o.mode=room.mode;o.mute=Copy(room.mute)
        return o
    end
    function D.Draft(text)if Context() and ns.RuntimeSafety.Accessible(text) and type(text)=="string" and #text<=180 then room.draft=text end end
    function D.Read()if Context() then room.unread=0;room.firstUnread=nil end end
    function D.Reply(id)if Context()then room.reply=ID(id) and id or nil;Notify()end end
    function D.Mute(name)
        local c=Context()
        if c and Plain(name,100) and name~=c.name then
            if not room.mute[name] then
                local n=0;for _ in pairs(room.mute) do n=n+1 end
                if n>=120 then return end
            end
            room.mute[name]=not room.mute[name] or nil;Notify()
        end
    end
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
        local nonce=p and p.id or Next(c);local reply=kind=="C" and "-" or p and p.reply or room.reply or "-"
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
        if not c or not c.online or type(actor)~="table" or not Plain(actor.guid,64) or not Plain(actor.name,100) or not ns.RuntimeSafety.Accessible(body) or type(body)~="string" or #body>237 then return false end
        local f={};for s in (body.."|"):gmatch("(.-)|")do f[#f+1]=s end
        if f[1]~="Y" or f[2]~=c.event then return false end
        if c.role=="host" then
            local m=c.members[actor.guid]
            if not m or actor.guid==c.me or m.name~=actor.name then return false end
            if f[3]=="Q" and #f==4 and (f[4]=="1" or f[4]=="0") then
                local last=room.requests[actor.guid]
                if last and c.now-last<5 then return false end
                room.requests[actor.guid]=c.now
                if room.mode==(f[4]=="1") then return true end
                local id=Next(c)
                return Enqueue(c,actor.guid,Packet(c.event,"M",id,id,c.name,"C","-",room.mode and "1" or "0"))
            end
            if #f~=7 or f[3]~="S" or not ID(f[4]) or f[5]~="N" or (f[6]~="-" and not ID(f[6])) or not Plain(f[7],180) or not f[7]:match("%S") then return false end
            local old=room.receipts[actor.guid] or {}
            if old.time and c.now-old.time<2 then return false end
            old.time=c.now;room.receipts[actor.guid]=old
            if old.nonce==f[4] then
                if old.request~=body then return false end
                for _,row in ipairs(room.queue) do
                    if row.guid==actor.guid and row.body==old.body then return true end
                end
                return Enqueue(c,actor.guid,old.body)
            end
            if not Newer(f[4],old.nonce) then return false end
            local ok,reply=Relay(c,m.name,f[4],"N",f[6],f[7],actor.guid)
            if not ok then Enqueue(c,actor.guid,Packet(c.event,"X",f[4]));return false end
            old.nonce=f[4];old.body=reply;old.request=body;Notify();return true
        elseif actor.guid==c.owner and c.members[c.owner] and actor.name==c.members[c.owner].name then
            if f[3]=="X" and #f==4 and room.pending and room.pending.id==f[4] then room.pending.status="failed";Notify();return true end
            if #f~=9 or f[3]~="M" or not ID(f[4]) or not ID(f[5]) or not Plain(f[6],100) or not Plain(f[9],180) or (f[8]~="-" and not ID(f[8])) or (f[7]~="N" and f[7]~="A" and f[7]~="P" and f[7]~="C") then return false end
            if not f[6]:match("%S") or not f[9]:match("%S") or f[7]~="N" and f[6]~=actor.name then return false end
            if f[7]=="C" and f[9]~="0" and f[9]~="1" then return false end
            if c.rosterComplete then
                local found=false
                for _,m in pairs(c.members) do if m.name==f[6] then found=true;break end end
                if not found then return false end
            end
            if not Add(c,{id=f[4],nonce=f[5],name=f[6],kind=f[7],reply=f[8],text=f[9],time=c.now}) then return false end
            Notify();return true
        end
        return false
    end
    function D.Tick()
        local c=Context();if not c then return false end
        local dirty=false
        if room.pending and room.pending.status~="failed" and c.now>=room.pending.deadline then room.pending.status="failed";dirty=true end
        local row=room.queue[1]
        if row then
            local expired=row.expires<=c.now
            local ok,why,detail
            if not expired and c.online and c.members[row.guid] then
                ok,why,detail=send(c.event,row.guid,row.body)
            end
            local wait=not c.online or why=="busy" or detail=="Throttle" or detail=="AddonMessageThrottle"
            if expired or not c.members[row.guid] or ok or not wait then
                table.remove(room.queue,1)
                if c.role=="player" and room.pending and row.body:find("|S|"..room.pending.id.."|",1,true) then
                    room.pending.status=ok and "awaiting organizer" or "failed";dirty=true
                end
            end
        end
        if dirty then Notify()end
        return D.Working()
    end
    return D
end
local timer,expiry,expiryAt
local function RefreshUI()
    -- A rendering error must not stop registration, results or the chat queue.
    if ns.TournamentLobbyUI and not pcall(ns.TournamentLobbyUI.Refresh) and ns.Diagnostics and ns.Diagnostics.Record then
        ns.Diagnostics.Record("Tournament lobby","Could not refresh chat window")
    end
end
local live=L.New(function()return ns.TournamentSession.LobbyContext()end,function(...)return ns.TournamentSession.LobbySend(...)end,RefreshUI)
local function Arm()
    if timer or not C_Timer or not C_Timer.NewTimer then return end
    local handle
    handle=C_Timer.NewTimer(.5,function()
        if not handle or timer~=handle then return end
        timer=nil
        if live.Tick() then Arm() end
    end)
    timer=handle
end
function L.Refresh()
    local c=live.Refresh()
    if timer and not live.Working() then timer:Cancel();timer=nil end
    local at=c and c.expiresAt
    if expiry and expiryAt~=at then expiry:Cancel();expiry,expiryAt=nil,nil end
    if at and not expiry and C_Timer and C_Timer.NewTimer then
        local handle
        handle=C_Timer.NewTimer(math.max(1,at-c.now),function()
            if not handle or expiry~=handle then return end
            expiry,expiryAt=nil,nil
            L.Refresh()
            ns.TournamentSession.LobbyExpired()
        end)
        expiry,expiryAt=handle,at
    end
end
function L.Resources()return (timer and 1 or 0)+(expiry and 1 or 0),live.Pending()end
function L.CheckMode()if live.CheckMode() then Arm() end end
function L.Receive(actor,body)
    local ok=live.Receive(actor,body)
    if live.Working() then Arm() end
    return ok
end
function L.Live()return live end
function L.Send(kind,retry)local ok,why=live.Send(kind,retry);if ok then Arm()end;return ok,why end
