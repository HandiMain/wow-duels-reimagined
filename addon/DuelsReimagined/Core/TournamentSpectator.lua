local _,ns=...
-- Read-only public featured-match snapshots. T2 remains group-bound;
-- B1 never calls registration, result, bracket or persistence mutators.
local P={};ns.TournamentSpectator=P
local S,Comm=ns.RuntimeSafety,ns.Communication
local viewer,timer,seq,lastReply=nil,nil,0,-math.huge
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return S.Plain(v) end
end
local function Text(v,max)
    return type(v)=="string" and #v>0 and #v<=max and not v:find("[%c|]") and v:find("%S")~=nil
end
local function Guid(v)return Text(v,64) and v:match("^Player%-%w[%w%-]*$")~=nil end
local function Event(v,owner)
    return Text(v,86) and v:sub(1,#owner+1)==owner..":" and v:sub(#owner+2):match("^%d+:%d+$")~=nil
end
local function Match(v)return Text(v,12) and v:match("^R%d+M%d+$")~=nil end
local function Whole(v,lo,hi)return type(v)=="number" and v>=lo and v<=hi and v%1==0 end
local function Scope()
    return ns.CompetitiveScope.Key(ns.CompetitiveScope.GetCurrent())
end
local function Idle()
    if Read(InCombatLockdown)~=false then return false end
    local d=ns.DuelDetection.GetSnapshot()
    return d and d.state=="idle" and not d.active and not d.challenge
end
function P.CanCommunicate()
    return ns.Client.IsSupported() and ns.CompetitiveStorage.TournamentEnabled()
        and Read(InCombatLockdown)==false and Scope()~=nil
end
local function CanWatch()
    if not P.CanCommunicate() or not Idle() or Read(IsInInstance)~=false or not ns.Settings.Get("duelHUDEnabled")
        or ns.EditMode and ns.EditMode.IsActive()
        or ns.ShowdownUI and ns.ShowdownUI.IsActive()
        or ns.ShowdownSession and ns.ShowdownSession.IsEngaged and ns.ShowdownSession.IsEngaged()
        or ns.SpectatorBroadcast and ns.SpectatorBroadcast.IsLive() then return false end
    -- The assigned competitor's own HUD always wins.
    local p=ns.TournamentSession.GetProjection()
    return not p or p.role=="player" and not p.seat and not p.observedDuel
end
local function Encode(p,nonce,previousEvent,previousMatch)
    if not p or p.role~="host" or not p.event or not p.bracket then return nil end
    local e,b=p.event,p.bracket
    if not Guid(e.owner) or not Event(e.id,e.owner) or not e.draft or not Text(e.draft.name,60)
        or type(b.rounds)~="table" or not Whole(#b.rounds,1,6) then return nil end
    local selected,previous
    for _,round in ipairs(b.rounds) do
        for _,m in ipairs(round) do
            if m.id==p.selected and m.state=="ready" then selected=m end
            if e.id==previousEvent and m.id==previousMatch and m.state=="done" and not m.bye then previous=m end
        end
    end
    -- A terminal ceremony is emitted only from the durable finalized host
    -- projection. It is not inferred from a finished series or a HUD result.
    local ceremony
    if p.finalized then
        local d=ns.TournamentCeremonyData
        ceremony=d and d.Project({scope="TOURNAMENT",event=e,bracket=b,names=p.names},p.finishedAt)
        if not ceremony then return nil end
    end
    local m=ceremony and b.rounds[#b.rounds][1] or previous or selected
    if not m then return {"N|"..nonce} end
    if not Match(m.id) or not Guid(m.a) or not Guid(m.b) or m.a==m.b or not Whole(m.round,1,#b.rounds)
        or not (b.bestOf==1 or b.bestOf==3 or b.bestOf==5) or type(m.wins)~="table" then return nil end
    local need=math.floor(b.bestOf/2)+1
    if not Whole(m.wins[1],0,need) or not Whole(m.wins[2],0,need) then return nil end
    local aName,bName=p.names[m.a],p.names[m.b]
    if not Text(aName,128) or not Text(bName,128) then return nil end
    local status
    if previous or ceremony then
        status=m.winner==m.a and "A" or m.winner==m.b and "B" or nil
        if status and m.forfeit then status="F"..status end
        if status and ceremony then status="C"..status end
    else status=(p.held or b.state=="disputed") and "H" or "R" end
    if not status then return nil end
    local packets={
        table.concat({"H",nonce,e.id,m.id,e.draft.name,m.round,#b.rounds,b.bestOf,m.wins[1],m.wins[2],status},"|"),
        table.concat({"A",nonce,m.a,aName},"|"),
        table.concat({"B",nonce,m.b,bName},"|"),
    }
    if ceremony then
        packets[#packets+1]=table.concat({"F",nonce,ceremony.finishedAt,ceremony.count,ceremony.seriesWon,
            ceremony.forfeitWins,ceremony.gameWins,ceremony.gameLosses,ceremony.rules or ""},"|")
    end
    for _,body in ipairs(packets) do if #body>237 then return nil end end
    return packets
end
local function Fields(body)
    if type(body)~="string" or #body>237 then return nil end
    local f={}
    for v in (body.."|"):gmatch("([^|]*)|") do
        f[#f+1]=v;if #f>11 then return nil end
    end
    return f
end
local function Decode(parts,owner,selfGuid,scope)
    local h,a,b=parts.H,parts.A,parts.B
    if not h or not a or not b or #h~=11 or #a~=4 or #b~=4 then return nil end
    if not Event(h[3],owner) or not Match(h[4]) or not Text(h[5],60)
        or not Guid(a[3]) or not Guid(b[3]) or a[3]==b[3] or a[3]==selfGuid or b[3]==selfGuid
        or not Text(a[4],128) or not Text(b[4],128) then return nil end
    local r,n,best,x,y=tonumber(h[6]),tonumber(h[7]),tonumber(h[8]),tonumber(h[9]),tonumber(h[10])
    if not Whole(n,1,6) or not Whole(r,1,n) or not (best==1 or best==3 or best==5) then return nil end
    local need=math.floor(best/2)+1
    if not Whole(x,0,need) or not Whole(y,0,need) then return nil end
    local status=h[11]
    local finalized=status:sub(1,1)=="C"
    if finalized then
        status=status:sub(2)
        if r~=n or (status~="A" and status~="B" and status~="FA" and status~="FB") or not parts.F or #parts.F~=9 then return nil end
    end
    if status=="A" then if x~=need or y>=need then return nil end
    elseif status=="B" then if y~=need or x>=need then return nil end
    elseif status=="R" or status=="H" or status=="FA" or status=="FB" then if x>=need or y>=need then return nil end
    else return nil end
    local remaining=n-r
    local model={scope="PUBLIC_SPECTATOR",owner="public-spectator",spectating=true,broadcast=true,
        key=h[3]..":"..h[4],eventID=h[3],matchID=h[4],title=h[5],
        round=remaining==0 and "Final" or remaining==1 and "Semifinal" or remaining==2 and "Quarterfinal" or "Round of "..2^(remaining+1),
        bestOf=best,game=math.min(best,x+y+1),score=x,opponentScore=y,
        leftGuid=a[3],rightGuid=b[3],left=a[4],right=b[4],canPlay=false,
        confirmedWinner=(status=="A" or status=="FA") and a[4] or (status=="B" or status=="FB") and b[4] or nil,
        forfeit=status=="FA" or status=="FB",
        status=status=="H" and "Match on hold" or "Organizer snapshot"}
    if finalized then
        local f=parts.F
        local first=status=="A" or status=="FA"
        local d=ns.TournamentCeremonyData
        model.ceremony=d and d.Public({id=h[3],title=h[5],finishedAt=tonumber(f[3]),count=tonumber(f[4]),
            seriesWon=tonumber(f[5]),forfeitWins=tonumber(f[6]),gameWins=tonumber(f[7]),gameLosses=tonumber(f[8]),rules=f[9],
            champion=first and a[4] or b[4],championGuid=first and a[3] or b[3],
            runner=first and b[4] or a[4],runnerGuid=first and b[3] or a[3],
            scoreA=first and x or y,scoreB=first and y or x,bestOf=best,finalForfeit=model.forfeit},scope)
        if not model.ceremony then return nil end
    end
    return model
end
local function Refresh()
    if ns.DuelHUD then ns.DuelHUD.Refresh() end
end
local function Tell(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd8b36aDuels Reimagined|r "..ns.Localization.Text(message)) end
end
local function Clear()
    if timer then timer:Cancel();timer=nil end
    viewer=nil
end
function P.Cancel() Clear() end
function P.Stop()
    if not viewer then return false end
    Clear();Refresh();return true
end
function P.IsWatching()return viewer~=nil end
function P.GetDiagnosticResources()return {sessions=viewer and 1 or 0,timers=timer and 1 or 0}end
function P.GetModel()
    if not viewer then return nil end
    if not CanWatch() or Scope()~=viewer.scope then Clear();return nil end
    local m=viewer.model
    if not m then return nil end
    local out={};for k,v in pairs(m) do out[k]=v end
    return out
end
local Tick
local function Arm(v)
    local slot
    slot=C_Timer.NewTimer(8,function()
        if viewer~=v or timer~=slot then return end
        timer=nil;Tick(v)
    end)
    timer=slot
end
Tick=function(v)
    if viewer~=v then return end
    local now=Read(GetTime)
    if not CanWatch() or Scope()~=v.scope or not now or now-v.received>(v.awaitingFinal and 120 or 24) then
        Clear();Refresh();Tell("Tournament spectator connection ended.");return
    end
    seq=seq+1
    local nonce=tostring(math.floor(now*1000)).."-"..tostring(seq)
    local m=v.model
    v.nonce=nonce;v.parts={}
    local body=table.concat({"Q",nonce,v.scope,m and not m.confirmedWinner and m.eventID or "-",m and not m.confirmedWinner and m.matchID or "-"},"|")
    local ok=Comm.Send("B1",body,"WHISPER",v.address)
    if not ok then Clear();Refresh();Tell("Tournament spectator request unavailable.");return end
    Arm(v)
end
function P.Start()
    if not CanWatch() then return false,"Tournament spectator unavailable right now." end
    local p=ns.TournamentSession.GetProjection()
    -- A registered competitor already has the canonical organizer address.
    -- A visitor selects the organizer once, not the two fighters.
    local target=p and p.role=="player" and p.event and {guid=p.event.owner,fullName=p.event.organizer}
        or ns.Group.ReadCompetitiveIdentity("target")
    local self=ns.Group.ReadPlayerIdentity("player")
    if not target or not Guid(target.guid) or not self or not Guid(self.guid) or target.guid==self.guid or not Text(target.fullName,160) then
        return false,"Target the tournament organizer."
    end
    local route=target.fullName
    if ns.Client.IsRetail() and not route:find("-",1,true) then
        local home=Read(GetNormalizedRealmName)
        if not Text(home,64) then return false,"Organizer address unavailable." end
        route=route.."-"..home
    end
    local normalize=ns.OpponentDiscovery.NormalizeSender
    local name=normalize(route)
    local scope,now=Scope(),Read(GetTime)
    if not name or not scope or not now or not C_Timer or type(C_Timer.NewTimer)~="function" or not Comm.IsAvailable() then
        return false,"Tournament spectator request unavailable."
    end
    Clear()
    if ns.TournamentHUD then ns.TournamentHUD.CancelLocalSpectator() end
    local v={owner=target.guid,address=route,sender=name,selfGuid=self.guid,scope=scope,received=now}
    viewer=v;Tick(v);Refresh()
    if viewer~=v then return false,"Tournament spectator request unavailable." end
    return true,"Waiting for the organizer's featured match."
end
local function Receive(body,channel,sender)
    if channel~="WHISPER" or not P.CanCommunicate() then return end
    local f=Fields(body)
    if not f or not Text(f[2],32) or not f[2]:match("^%d+%-%d+$") then return end
    local now=Read(GetTime)
    if not now then return end
    if f[1]=="Q" then
        if #f~=5 or f[3]~=Scope() or now-lastReply<2 or not ns.TournamentSession.CanPublishSpectatorSnapshot() then return end
        if f[4]~="-" and not Text(f[4],86) or f[5]~="-" and not Match(f[5]) then return end
        lastReply=now
        local packets=Encode(ns.TournamentSession.GetProjection(),f[2],f[4],f[5])
        for _,packet in ipairs(packets or {}) do
            if not Comm.Send("B1",packet,"WHISPER",sender) then break end
        end
        return
    end
    local v=viewer
    if not v or not CanWatch() or v.scope~=Scope() or v.nonce~=f[2]
        or ns.OpponentDiscovery.NormalizeSender(sender)~=v.sender then return end
    if f[1]=="N" and #f==2 then
        v.model=nil;v.received=now;v.nonce=nil;Refresh();return
    end
    if not (f[1]=="H" and #f==11 or (f[1]=="A" or f[1]=="B") and #f==4 or f[1]=="F" and #f==9) then return end
    if v.parts[f[1]] then return end
    v.parts[f[1]]=f
    if not (v.parts.H and v.parts.A and v.parts.B) then return end
    if v.parts.H[11]:sub(1,1)=="C" and not v.parts.F then return end
    local ownMatch=v.parts.A[3]==v.selfGuid or v.parts.B[3]==v.selfGuid
    local m=Decode(v.parts,v.owner,v.selfGuid,v.scope)
    v.nonce=nil;v.parts={}
    if ownMatch then v.model=nil;v.received=now;Refresh();return end
    if not m then return end
    if m.ceremony then
        local scope=v.scope
        local p=ns.TournamentSession.GetProjection()
        local participant=p and p.role=="player" and p.event and p.event.id==m.ceremony.id and p.canCommunicate
        Clear();Refresh()
        -- Active entrants with working private transport receive the durable
        -- archive offer (and their own placement) instead of a duplicate.
        if not participant and ns.TournamentCeremony then
            local ok=pcall(ns.TournamentCeremony.OfferPublic,m.ceremony,scope)
            if not ok and ns.Diagnostics and ns.Diagnostics.Record then pcall(ns.Diagnostics.Record,"Tournament ceremony","Public ceremony presentation failed") end
        end
        return
    end
    if m.round=="Final" and m.confirmedWinner then v.awaitingFinal=true end
    v.model=m;v.received=now;Refresh()
end
Comm.Subscribe("B1",Receive)
-- Codec-only regression checks; no game API, timer or communication calls.
function P.RunCodecSelfTest()
    local host="Player-1-HOST"
    local a,b="Player-1-A","Player-1-B"
    local m={id="R1M1",a=a,b=b,round=1,state="ready",wins={1,0}}
    local p={role="host",event={id=host..":1796000000:1",owner=host,draft={name="Test Cup"}},
        bracket={rounds={{m}},bestOf=3},names={[a]="One",[b]="Two"},selected=m.id}
    local function Parts(packets)
        local parts={};for _,packet in ipairs(assert(packets)) do local f=assert(Fields(packet));parts[f[1]]=f end;return parts
    end
    local parts=Parts(Encode(p,"1-1"))
    local model=assert(Decode(parts,host,"Player-1-VIEW"))
    assert(model.score==1 and model.leftGuid==a and model.rightGuid==b and model.canPlay==false)
    assert(not Decode(parts,"Player-1-OTHER","Player-1-VIEW"))
    assert(not Decode(parts,host,a))
    assert(not Decode({H=parts.H,A=parts.A},host,"Player-1-VIEW"))
    p.held=true;assert(Decode(Parts(Encode(p,"1-2")),host,"Player-1-VIEW").status=="Match on hold")
    m.state="done";m.winner=a;m.wins={2,0}
    assert(Decode(Parts(Encode(p,"1-3",p.event.id,m.id)),host,"Player-1-VIEW").confirmedWinner=="One")
    m.forfeit={reason="withdrawn"};m.wins={1,0}
    local forfeited=assert(Decode(Parts(Encode(p,"1-4",p.event.id,m.id)),host,"Player-1-VIEW"))
    assert(forfeited.forfeit and forfeited.confirmedWinner=="One" and forfeited.score==1)
    assert(Encode(p,"1-5")[1]=="N|1-5")
    p.role="player";assert(not Encode(p,"1-5"))
    return true
end
