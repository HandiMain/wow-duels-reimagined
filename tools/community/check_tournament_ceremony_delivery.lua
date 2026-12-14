-- Mocked host and spectator delivery with the actual B1 module, not live WoW.
local path=arg[1] or "addon/DuelsReimagined/Core/TournamentSpectator.lua"
local data=arg[2] or "addon/DuelsReimagined/Core/TournamentCeremonyData.lua"
local count=0
local function Check(ok,why)assert(ok,why);count=count+1 end
for _,client in ipairs({"forever","retail"})do
    local scope=client..":EU:"..(client=="forever" and "normal" or "retail")..":Alliance"
    local hostName=client=="retail" and "Host-Realm" or "Host Surname"
    local viewerName=client=="retail" and "Viewer-Realm" or "Viewer Surname"
    local h,v,a,b="Player-1-HOST","Player-1-VIEW","Player-1-A","Player-1-B"
    local event=h..":1796000000:1";local stamp=1796001000
    local now,packets=100,{}
    local m={id="R1M1",round=1,state="ready",a=a,b=b,wins={0,0}}
    local projection={role="host",event={id=event,owner=h,organizer=hostName,draft={name="Test Cup",bestOf=3,rules="No consumables"}},
        names={[a]="Alpha",[b]="Beta"},selected=m.id,bracket={event=event,state="running",bestOf=3,slots={a,b},rounds={{m}}}}
    local peers={}
    local function Peer(name,guid,isHost)
        local state={projection=isHost and projection or nil,handles={},offers=0}
        local ns={RuntimeSafety={Plain=function(x)return x end},Client={IsSupported=function()return true end,IsRetail=function()return client=="retail"end},
            CompetitiveStorage={TournamentEnabled=function()return true end},CompetitiveScope={GetCurrent=function()return scope end,Key=function(x)return x end},
            DuelDetection={GetSnapshot=function()return {state="idle"}end},Settings={Get=function()return true end},
            TournamentSession={GetProjection=function()return state.projection end,CanPublishSpectatorSnapshot=function()return isHost and not state.busy end},
            Group={ReadCompetitiveIdentity=function(unit)if unit=="target"then return {guid=h,fullName=hostName}end end,ReadPlayerIdentity=function()return {guid=guid,fullName=name}end},
            OpponentDiscovery={NormalizeSender=function(x)return x:lower()end},DuelHUD={Refresh=function()end},
            TournamentCeremony={OfferPublic=function(model,s)assert(s==scope);state.offers=state.offers+1;state.ceremony=model end}}
        assert(loadfile(data))("DuelsReimagined",ns)
        ns.Communication={IsAvailable=function()return true end,Subscribe=function(tag,fn)assert(tag=="B1");state.receive=fn end,
            Send=function(tag,body,channel,target)assert(tag=="B1" and channel=="WHISPER" and #body<=237);packets[#packets+1]={from=name,to=target,body=body};return true end}
        local env=setmetatable({InCombatLockdown=function()return false end,IsInInstance=function()return false end,GetTime=function()return now end,
            C_Timer={NewTimer=function(delay,fn)local o={at=now+delay,fn=fn};function o:Cancel()self.cancelled=true end;state.handles[#state.handles+1]=o;return o end}}, {__index=_G})
        assert(loadfile(path,"t",env))("DuelsReimagined",ns)
        state.P=ns.TournamentSpectator;peers[name]=state;return state
    end
    local host=Peer(hostName,h,true);local view=Peer(viewerName,v,false)
    local function Pump()
        local n=0;while #packets>0 do n=n+1;assert(n<20);local p=table.remove(packets,1);local peer=peers[p.to];if peer then peer.receive(p.body,"WHISPER",p.from)end end
    end
    local function Step()
        now=now+8;for _,p in pairs(peers)do local old=p.handles;p.handles={};for _,t in ipairs(old)do if not t.cancelled then if t.at<=now then t.fn()else p.handles[#p.handles+1]=t end end end end
    end
    Check(view.P.Start(),client.." start visitor")
    Pump();Check(view.P.GetModel().score==0 and view.offers==0,client.." regular match")
    m.state="done";m.winner=a;m.wins={2,1};projection.bracket.state="completed";projection.bracket.champion=a;projection.selected=nil
    Step();Pump();Check(view.P.GetModel().confirmedWinner=="Alpha" and view.offers==0,client.." reported final not ceremony")
    host.busy=true;for i=1,5 do Step();Pump()end
    Check(view.P.IsWatching(),client.." final waiting survives ordinary timeout")
    host.busy=false;projection.finalized=true;projection.finishedAt=stamp
    Step();local q=table.remove(packets,1);host.receive(q.body,"WHISPER",q.from)
    Check(#packets==4,client.." terminal host fragments")
    local reply={};while #packets>0 do reply[#reply+1]=table.remove(packets,1)end
    for _,p in ipairs(reply)do view.receive(p.body,"WHISPER","Impostor")end
    Check(view.offers==0 and view.P.IsWatching(),client.." wrong sender refused")
    for i=1,3 do view.receive(reply[i].body,"WHISPER",hostName)end
    Check(view.offers==0 and view.P.IsWatching(),client.." incomplete terminal snapshot waits")
    view.receive(reply[4].body,"WHISPER",hostName)
    Check(view.offers==1 and view.ceremony.championGuid==a and not view.P.IsWatching(),client.." exactly one public offer and watcher closed")
    for _,p in ipairs(reply)do view.receive(p.body,"WHISPER",hostName)end
    Check(view.offers==1,client.." repeated final packets ignored")
    Step();Check(#packets==0,client.." watcher timer cancelled")
    view.projection={role="player",event=projection.event,canCommunicate=true};Check(view.P.Start(),client.." entrant watch")
    Pump();Check(view.offers==1 and not view.P.IsWatching(),client.." entrant waits for durable archive instead of duplicate public ceremony")
end
print("PASS: "..count.." mocked ceremony delivery checks")
