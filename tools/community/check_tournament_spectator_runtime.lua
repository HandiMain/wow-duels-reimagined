local path=arg[1] or "addon/DuelsReimagined/Core/TournamentSpectator.lua"
local total=0
local function Check(condition,message)
    assert(condition,message);total=total+1
end
for _,kind in ipairs({"forever","retail"}) do
    local now,packets=100,{}
    local hostName=kind=="retail" and "Host-Realm" or "Host Surname"
    local viewerName=kind=="retail" and "Viewer-Realm" or "Viewer Surname"
    local hostGUID,viewerGUID="Player-1-HOST","Player-1-VIEW"
    local a,b,c,d="Player-1-A","Player-1-B","Player-1-C","Player-1-D"
    local scope=kind..":EU:"..(kind=="retail" and "retail" or "normal")..":Alliance"
    local m={id="R1M1",a=a,b=b,round=1,state="ready",wins={1,0}}
    local m2={id="R1M2",a=c,b=d,round=1,state="ready",wins={0,0}}
    local projection={role="host",event={id=hostGUID..":1796000000:1",owner=hostGUID,organizer=hostName,draft={name="Test Cup"}},
        bracket={rounds={{m,m2}},bestOf=3},names={[a]="One",[b]="Two",[c]="Three",[d]="Four"},selected=m.id}
    local peers={}
    local function Peer(name,guid,host)
        local state={combat=false,inside=false,enabled=true,scope=scope,projection=host and projection or nil,handles={},refreshes=0}
        local ns={RuntimeSafety={Plain=function(v)return v end},Client={IsSupported=function()return true end,IsRetail=function()return kind=="retail" end},
            CompetitiveStorage={TournamentEnabled=function()return true end},CompetitiveScope={GetCurrent=function()return state.scope end,Key=function(s)return s end},
            DuelDetection={GetSnapshot=function()return {state="idle"}end},Settings={Get=function()return state.enabled end},
            TournamentSession={GetProjection=function()return state.projection end,CanPublishSpectatorSnapshot=function()return host and not state.busy end},
            Group={ReadCompetitiveIdentity=function(unit)if unit=="target" and not state.noTarget then return {guid=hostGUID,fullName=hostName}end end,
                ReadPlayerIdentity=function()return {guid=guid,fullName=name}end},OpponentDiscovery={NormalizeSender=function(v)return v:lower()end},
            DuelHUD={Refresh=function()state.refreshes=state.refreshes+1 end},TournamentHUD={CancelLocalSpectator=function()end},Localization={Text=function(v)return v end}}
        ns.Communication={IsAvailable=function()return true end,Subscribe=function(tag,fn)assert(tag=="B1");state.receive=fn end,
            Send=function(tag,body,channel,target)
                assert(tag=="B1" and channel=="WHISPER" and #body<=237)
                packets[#packets+1]={from=name,to=target,body=body};return true
            end}
        local env=setmetatable({InCombatLockdown=function()return state.combat end,IsInInstance=function()return state.inside end,GetTime=function()return now end,
            GetNormalizedRealmName=function()return "Realm" end,C_Timer={NewTimer=function(delay,fn)
                local h={at=now+delay,fn=fn};function h:Cancel()self.cancelled=true end
                state.handles[#state.handles+1]=h;return h
            end}}, {__index=_G})
        assert(loadfile(path,"t",env))("DuelsReimagined",ns)
        state.P=ns.TournamentSpectator;peers[name]=state
        return state
    end
    local host=Peer(hostName,hostGUID,true);local view=Peer(viewerName,viewerGUID,false)
    local function Pump()
        local count=0
        while #packets>0 do
            count=count+1;assert(count<20,"packet loop")
            local p=table.remove(packets,1);local peer=peers[p.to]
            if peer then peer.receive(p.body,"WHISPER",p.from) end
        end
    end
    local function Step()
        now=now+8
        for _,peer in pairs(peers) do
            local old=peer.handles;peer.handles={}
            for _,h in ipairs(old) do if not h.cancelled then if h.at<=now then h.fn() else peer.handles[#peer.handles+1]=h end end end
        end
    end
    Check(host.P.RunCodecSelfTest(),kind.." codec")
    Check(view.P.Start(),kind.." start visitor")
    Check(#packets==1 and not view.P.GetModel(),kind.." request only")
    local q=table.remove(packets,1);host.receive(q.body,"WHISPER",q.from)
    Check(#packets==3,kind.." bounded reply")
    local h=table.remove(packets,1);local side1=table.remove(packets,1);local side2=table.remove(packets,1)
    view.receive(h.body,"WHISPER","Impostor")
    view.receive(side1.body,"WHISPER",hostName);view.receive(side2.body,"WHISPER",hostName)
    Check(not view.P.GetModel(),kind.." wrong sender and incomplete response refused")
    view.receive(h.body,"WHISPER",hostName)
    local model=view.P.GetModel()
    Check(model and model.score==1 and model.leftGuid==a and model.rightGuid==b,kind.." exact identity and score")
    model.score=99;Check(view.P.GetModel().score==1,kind.." detached projection")
    view.noTarget=true
    m.wins={2,0};m.state="done";m.winner=a;projection.selected=m2.id
    Step();Pump()
    model=view.P.GetModel();Check(model and model.confirmedWinner=="One" and model.score==2,kind.." previous winner")
    Step();Pump()
    model=view.P.GetModel();Check(model and model.matchID==m2.id and model.leftGuid==c,kind.." automatic next match without target")
    m2.state="done";m2.winner=d;m2.forfeit={reason="offline"};projection.selected=nil
    Step();Pump()
    model=view.P.GetModel();Check(model and model.confirmedWinner=="Four" and model.forfeit and model.opponentScore==0,kind.." forfeit no fake wins")
    Step();Pump();Check(not view.P.GetModel() and view.P.IsWatching(),kind.." no ready match waiting")
    Check(view.P.Stop() and not view.P.IsWatching(),kind.." manual stop")
    Step();Check(#packets==0,kind.." cancelled timer")
    view.projection={role="player",event=projection.event};m2.state="ready";m2.winner=nil;m2.forfeit=nil;projection.selected=m2.id
    Check(view.P.Start(),kind.." known organizer without target")
    Pump();Check(view.P.GetModel() and view.P.GetModel().matchID==m2.id,kind.." participant snapshot")
    view.projection.seat="armed";Check(not view.P.GetModel() and not view.P.IsWatching(),kind.." assignment takes precedence")
    view.projection=nil;view.noTarget=false;view.combat=true
    Check(not view.P.Start(),kind.." combat blocked")
    view.combat=false;host.busy=true
    Check(view.P.Start(),kind.." host busy request")
    Pump();for i=1,4 do Step();Pump()end
    Check(not view.P.IsWatching() and not view.P.GetModel(),kind.." no response timeout")
end
print("PASS: "..total.." public spectator codec and mocked transport/lifecycle checks")
