-- Isolated creation and navigation QA. No WoW API, persistence or network.
local ns={Client={Kind=function()return "forever" end,IsSupported=function()return true end}}
local root=(arg and arg[1] or "addon/DuelsReimagined")
-- The overview projection is pure; the view is not constructed by QA.
ns.Style={color={pale={},text={},muted={},gold={}}}
local presentationTests=assert(loadfile("tools/community/fixtures/TournamentPresentationSelfTests.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/UI/TournamentOverview.lua"))("DuelsReimagined",ns)
assert(ns.TournamentOverview.RunSelfTest==nil,"TournamentOverview self-tests must not ship")
assert(presentationTests.TournamentOverview(),"tournament overview state QA failed")
assert(loadfile(root.."/UI/TournamentBrowse.lua"))("DuelsReimagined",ns)
assert(ns.TournamentBrowse.RunSelfTest==nil,"TournamentBrowse self-tests must not ship")
assert(presentationTests.TournamentBrowse(),"tournament browse filter QA failed")
assert(loadfile(root.."/UI/TournamentHost.lua"))("DuelsReimagined",ns)
assert(ns.TournamentHost.RunSelfTest==nil,"TournamentHost self-tests must not ship")
assert(presentationTests.TournamentHost(),"tournament host presentation QA failed")
assert(loadfile(root.."/UI/TournamentOrganizer.lua"))("DuelsReimagined",ns)
assert(ns.TournamentOrganizer.RunSelfTest==nil,"TournamentOrganizer self-tests must not ship")
assert(presentationTests.TournamentOrganizer(),"tournament organizer presentation QA failed")
assert(loadfile(root.."/UI/TournamentPlayer.lua"))("DuelsReimagined",ns)
assert(ns.TournamentPlayer.RunSelfTest==nil,"TournamentPlayer self-tests must not ship")
assert(presentationTests.TournamentPlayer(),"tournament player presentation QA failed")
assert(loadfile(root.."/UI/TournamentChampions.lua"))("DuelsReimagined",ns)
assert(ns.TournamentChampions.RunSelfTest==nil,"TournamentChampions self-tests must not ship")
assert(presentationTests.TournamentChampions(),"personal archive presentation QA failed")
ns.Style=nil
assert(loadfile(root.."/Core/CompetitiveScope.lua"))("DuelsReimagined",ns)
assert(ns.CompetitiveScope.RunSelfTest==nil,"scope self-tests must not ship")
local lifecycleTests=assert(loadfile("tools/community/fixtures/CompetitiveLifecycleSelfTests.lua"))("DuelsReimagined",ns)
local sp,sf=lifecycleTests.CompetitiveScope(print)
assert(sp==7 and sf==0,"population QA failed")
assert(loadfile(root.."/Core/TournamentState.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/Core/CompetitiveStorage.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/Core/TournamentRecovery.lua"))("DuelsReimagined",ns)
-- Compile the real module with its offline-only lexical fixture injected.
-- The shipped file has no rehearsal entry point; no addon load uses this.
local function ReadSource(path)local f=assert(io.open(path,"rb"));local s=f:read("*a");f:close();return s end
local registrationSource=ReadSource(root.."/Core/TournamentRegistration.lua")
assert(not registrationSource:find("function R.NewMeetingRehearsal",1,true))
local fixtureSource=ReadSource("tools/community/fixtures/TournamentMeetingRehearsal.lua")
local marker="function R.RunPlayerPreviewSelfTest"
local at=assert(registrationSource:find(marker,1,true))
assert(loadstring(registrationSource:sub(1,at-1)..fixtureSource.."\n"..registrationSource:sub(at),"@offline-tournament-registration"))("DuelsReimagined",ns)
assert(ns.TournamentRegistration.RunPersonalArchiveSelfTest(),"personal archive projection QA failed")
assert(ns.CompetitiveStorage.RunTournamentTestStorageSelfTest==nil,"storage self-test must not ship")
local storageTests=assert(loadfile("tools/community/fixtures/CompetitiveStorageSelfTests.lua"))("DuelsReimagined",ns)
assert(storageTests.RunTournamentTestStorageSelfTest(),"private tournament test storage QA failed")
local rp,rf=ns.TournamentRegistration.RunSelfTest(print)
assert(rp==17 and rf==0,"registration QA failed")
local ep,ef=ns.TournamentRegistration.RunExchangeSelfTest(print)
assert(ep==10 and ef==0,"tournament exchange QA failed")
local jp,jf=ns.TournamentRegistration.RunRecoverySelfTest(print)
assert(jp==10 and jf==0,"tournament recovery QA failed")
assert(loadfile(root.."/Core/TournamentBracket.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/Core/ResultConfirmation.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/Core/TournamentGameplay.lua"))("DuelsReimagined",ns)
-- Minimal inert host for loading the detector; every gameplay case uses its own sandbox.
local oldFrame,oldClock=CreateFrame,GetTime
local oldAfter,oldHook=C_Timer,hooksecurefunc
local oldGroup=ns.Group;ns.Group={ReadPlayerIdentity=function()end}
CreateFrame=function()return {RegisterEvent=function()end,UnregisterAllEvents=function()end,SetScript=function()end}end
GetTime=function()return 0 end;C_Timer={After=function()end};hooksecurefunc=function()end
assert(loadfile(root.."/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/Core/DuelDetection.lua"))("DuelsReimagined",ns)
CreateFrame,GetTime,C_Timer,hooksecurefunc=oldFrame,oldClock,oldAfter,oldHook
ns.Group=oldGroup
local hp,hf=ns.TournamentRegistration.RunHostRecoverySelfTest(print)
assert(hp==72 and hf==0,"tournament host recovery QA failed")
local np,nf=ns.TournamentRegistration.RunPrivateNetworkSelfTest(print)
assert(np==2 and nf==0,"private tournament lifecycle QA failed")
assert(loadfile(root.."/Core/TournamentSession.lua"))("DuelsReimagined",ns)
-- Exercise the disabled-build rejection contract only in this offline namespace.
-- The enabled production transport is tested separately by check_tournament_production_runtime.lua.
local enabled=ns.CompetitiveStorage.TournamentEnabled
assert(enabled() and not ns.CompetitiveStorage.TournamentTestEnabled())
ns.CompetitiveStorage.TournamentEnabled=function()return false end
local gateOK,gateResult=pcall(ns.TournamentSession.RunGateSelfTest)
ns.CompetitiveStorage.TournamentEnabled=enabled
assert(gateOK and gateResult,"isolated disabled tournament gate QA failed")
assert(ns.CompetitiveStorage.TournamentEnabled() and not ns.TournamentSession.IsActive())
local pp,pf=ns.TournamentRegistration.RunPlayerPreviewSelfTest(print)
assert(pp==2 and pf==0,"tournament player preview QA failed")
local xp,xf=ns.TournamentRegistration.RunShowcaseSelfTest(print)
assert(xp==2 and xf==0,"tournament showcase QA failed")
local bp,bf=ns.TournamentBracket.RunSelfTest(print)
assert(bp==24 and bf==0,"tournament bracket QA failed")
assert(loadfile(root.."/UI/BracketView.lua"))("DuelsReimagined",ns)
local vp,vf=ns.BracketView.RunSelfTest(print)
assert(vp==4 and vf==0,"bracket layout QA failed")
assert(loadfile(root.."/UI/TournamentHUD.lua"))("DuelsReimagined",ns)
local hp2,hf2=ns.TournamentHUD.RunSelfTest(print)
assert(hp2==2 and hf2==0,"tournament HUD projection QA failed")
local T=ns.TournamentState
local cp,cf=T.RunCalendarSelfTest(print)
assert(cp==5 and cf==0,"calendar QA failed")
assert(T.RunSelfTest()==12)
local p,f=T.RunCreationSelfTest(print)
assert(p==17 and f==0,"creation QA failed")
print("17 creation and 12 navigation checks passed")


-- Mock the native map surface, not the live WoW renderer.
do
    assert(loadfile(root.."/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
    local nodes={}
    local function Frame(kind,_,parent)
        local f={kind=kind,parent=parent,shown=true,enabled=true,scripts={},events={},w=600,h=400,text=""}
        nodes[#nodes+1]=f
        local function nop()end
        for _,k in ipairs({"ClearAllPoints","SetPoint","SetAllPoints","EnableMouse","SetFrameLevel","SetFrameStrata","RegisterForClicks","SetColorTexture","SetTexture","SetAutoFocus","SetFont","SetTextColor","SetTextInsets","SetJustifyH","SetWordWrap","ClearFocus","HighlightText"})do f[k]=nop end
        function f:GetFrameLevel()return self.level or 1 end
        function f:SetFrameLevel(level)self.level=level end
        function f:SetScale(scale)self.scale=scale end
        function f:GetEffectiveScale()return 1 end
        function f:GetRect()return self.x or 0,self.y or 0,self.w,self.h end
        function f:GetFrameStrata()return self.strata or "MEDIUM" end
        function f:SetFrameStrata(strata)self.strata=strata end
        function f:Raise()self.raised=true end
        function f:GetWidth()return self.w end
        function f:GetHeight()return self.h end
        function f:SetSize(w,h)self.w=w;self.h=h end
        function f:SetScript(k,fn)self.scripts[k]=fn end
        function f:HookScript(k,fn)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;fn(...)end end
        function f:Fire(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
        function f:Show()self.shown=true end
        function f:Hide()if self.shown then self.shown=false;self:Fire("OnHide")end end
        function f:IsShown()return self.shown end
        function f:SetShown(x)if x then self:Show()else self:Hide()end end
        function f:SetEnabled(x)self.enabled=not not x end
        function f:SetText(x)self.text=x end
        function f:GetText()return self.text end
        function f:RegisterEvent(k)self.events[k]=true end
        function f:UnregisterEvent(k)self.events[k]=nil end
        function f:CreateTexture()return Frame("Texture",nil,self)end
        return f
    end
    CreateFrame=Frame
    local c={1,1,1,1}
    ns.Style={color={pale=c,text=c,muted=c,body=c,nav=c,goldDim=c,gold=c},Fill=function()end,Border=function()end,BindFont=function()end,
        Text=function(p,t)local f=Frame("Text",nil,p);f:SetText(t);return f end,
        Action=function(p,t)local f=Frame("Button",nil,p);f.label=Frame("Text",nil,f);f.label:SetText(t);return f end}
    local combat,inside,waypoint=false,false,nil
    InCombatLockdown=function()return combat end
    IsInInstance=function()return inside end
    C_Map={GetMapInfo=function(id)return {name="Fixture map",mapType=id==37 and 3 or 2}end,
        GetMapWorldSize=function()return 1000,800 end,CanSetUserWaypointOnMap=function(id)return id==37 end,
        SetUserWaypoint=function(point)waypoint=point end}
    UiMapPoint={CreateFromCoordinates=function(id,x,y)return {map=id,x=x,y=y}end}
    UIParent=Frame("Screen");UIParent:SetSize(1706,886)
    WorldMapFrame=Frame("Map");WorldMapFrame:SetSize(1035,533);WorldMapFrame.x=33;WorldMapFrame.y=328
    local canvas=Frame("Canvas",nil,WorldMapFrame)
    canvas:SetFrameLevel(7)
    function WorldMapFrame:GetPinFrameLevelsManager()return {GetValidFrameLevel=function(_,kind)return kind=="PIN_FRAME_LEVEL_QUEST_BLOB" and 30 or 45 end}end
    local main=Frame("DR window");main:SetFrameStrata("DIALOG");ns.Window={frame=main}
    WorldMapFrame:SetFrameStrata("HIGH")
    local mapID=37
    function WorldMapFrame:GetCanvas()return canvas end
    function WorldMapFrame:GetMapID()return mapID end
    function WorldMapFrame:SetMapID(v)mapID=v end
    function WorldMapFrame:GetCanvasScale()return 1 end
    function WorldMapFrame:GetNormalizedCursorPosition()return .426,.658 end
    ToggleWorldMap=function()WorldMapFrame:Show()end
    assert(loadfile(root.."/UI/TournamentMeetingMap.lua"))("DuelsReimagined",ns)
    local M=ns.TournamentMeetingMap
    local dock=M.DockLayout(1706,886,{x=33,y=25,w=1035,h=533})
    assert(not dock.compact and dock.x>=1076 and dock.scale==1)
    dock=M.DockLayout(1280,720,{x=0,y=0,w=1280,h=720},{x=0,y=60,w=900,h=650})
    assert(not dock.compact and dock.x>=908)
    assert(M.DockLayout(1280,720,{x=0,y=0,w=1280,h=720}).compact)
    local a,b,symbol=M.RingGeometry(20,600,400,20000,20000,1);assert(a==24 and b==24 and symbol)
    local c,d=M.RingGeometry(35,600,400,20000,20000,1);assert(c>a and d>b)
    local e,f=M.RingGeometry(50,600,400,20000,20000,1);assert(e>c and f>d)
    local rx,ry,small=M.RingGeometry(50,600,400,100,100,1);assert(rx==300 and ry==200 and not small)
    local ux,uy,us,unknown=M.RingGeometry(35,600,400,nil,nil,2);assert(ux==16.5 and uy==16.5 and us and unknown)
    assert(not M.RingGeometry(0,600,400,100,100,1))
    local selected
    assert(M.Edit(nil,function(token)selected=token end))
    assert(main:IsShown() and main:GetFrameStrata()=="BACKGROUND" and WorldMapFrame:GetFrameStrata()=="HIGH")
    local function Btn(label)
        for _,f in ipairs(nodes)do if f.label and f.label.text==label then return f end end
        error("missing "..label)
    end
    local capture
    for _,f in ipairs(nodes)do if f.kind=="Button" and f.parent==canvas then capture=f end end
    assert(capture and not capture.shown and not Btn("Confirm Zone").enabled)
    Btn("Pick Center"):Fire("OnClick")
    assert(capture.shown)
    capture:Fire("OnClick")
    assert(not capture.shown and Btn("Confirm Zone").enabled)
    local ring,pin
    for _,f in ipairs(nodes)do if f.parent==canvas and f.kind=="Frame" then if not ring then ring=f else pin=f end end end
    assert(ring and pin and ring.shown and pin.shown and ring:GetFrameLevel()>=30 and pin:GetFrameLevel()>=45)
    assert(Btn("Confirm Zone").parent.parent==UIParent)
    Btn("50 yd"):Fire("OnClick")
    Btn("Confirm Zone"):Fire("OnClick")
    assert(selected=="37:4260:6580:50")
    assert(main:IsShown() and main:GetFrameStrata()=="DIALOG")
    assert(M.View(function()return selected end))
    assert(main:GetFrameStrata()=="BACKGROUND")
    assert(not Btn("Pick Center").shown and not Btn("Confirm Zone").shown and Btn("Set Waypoint").shown)
    assert(waypoint==nil)
    Btn("Set Waypoint"):Fire("OnClick");assert(waypoint and waypoint.map==37 and waypoint.x==.426)
    selected=nil;M.Refresh();assert(not Btn("Set Waypoint").parent.shown and main:GetFrameStrata()=="DIALOG")
    combat=true;assert(not M.Edit(nil,function()end));combat=false
    inside=true;assert(not M.Edit(nil,function()end));inside=false
    assert(M.Edit("37:4260:6580:35",function(token)selected=token end))
    WorldMapFrame:Hide();assert(not Btn("Confirm Zone").parent.shown and main:GetFrameStrata()=="DIALOG")
    assert(selected==nil)
    assert(M.Edit(nil,function()error("Cancel must not commit")end))
    Btn("X"):Fire("OnClick");assert(main:GetFrameStrata()=="DIALOG" and main:IsShown())
    assert(M.Edit(nil,function()end));combat=true;Btn("Confirm Zone").parent:Fire("OnEvent","PLAYER_REGEN_DISABLED");combat=false
    assert(main:GetFrameStrata()=="DIALOG" and not Btn("Confirm Zone").parent.shown)
    assert(M.Edit(nil,function()end));main:Hide();assert(main:GetFrameStrata()=="DIALOG" and not Btn("Confirm Zone").parent.shown);main:Show()
    WorldMapFrame:SetFrameStrata("FULLSCREEN");assert(M.Edit(nil,function()end));assert(main:GetFrameStrata()=="DIALOG");M.Close()
    WorldMapFrame:SetFrameStrata("HIGH");assert(M.Edit(nil,function()end));main:SetFrameStrata("LOW");M.Close();assert(main:GetFrameStrata()=="LOW");main:SetFrameStrata("DIALOG")
    assert(M.Edit(nil,function()end));assert(M.Edit(nil,function()end));M.Close();assert(main:GetFrameStrata()=="DIALOG")
    print("Tournament meeting map: PASS (host pick/confirm, radius, read-only view, explicit waypoint, stale source, combat, instance, close and reversible map/window layering)")
end


-- OFFLINE H14 two-role walkthrough: same real local wire and bracket engine.
do
    local n=1795622400
    local R=ns.TournamentRegistration
    for _,client in ipairs({"forever","retail"})do
        local s={client=client,region="EU",ruleset=client=="forever" and "pvp" or "retail",faction="Alliance"}
        local f=T.DraftDefaults();f.name="SIMULATED Cup";f.location="Fixture map";f.startUTC="2026-11-25 18:00";f.capacity=4;f.bestOf=3;f.meeting="37:4260:6580:35"
        local draft=assert(T.ValidateDraft(client,f,n,s.region,s.ruleset,s.faction))
        for _,role in ipairs({"host","player"})do
            local d=assert(R.NewMeetingRehearsal(s,draft,n,role))
            local steps=0
            while not d.Finished() do
                local key=assert(d.Next())
                local ok,why=d.Action(key);assert(ok,why)
                steps=steps+1;assert(steps<80,"Rehearsal did not finish")
                local p=d.Snapshot();assert(p.scope=="SIMULATED" and p.event.draft.meeting==draft.meeting)
                if key=="discover" then assert(d.Meeting()==draft.meeting) end
            end
            local p=d.Snapshot();assert(p.finalized and p.bracket.state=="completed" and p.bracket.champion)
            assert((role=="host" and not p.member) or (role=="player" and p.member and p.member.checkedIn))
            local rows,scopeName=R.ReadPersonalArchive(p);assert(scopeName=="SIMULATED" and #rows==1 and rows[1].scope=="SIMULATED")
        end
    end
    print("H14 full host/player rehearsals: PASS (encoded discovery, registration, check-in, bracket, simulated games, isolated result)")
end


-- Isolated two-party lobby protocol/model; no live transport.
do
    assert(loadfile(root.."/Core/TournamentLobby.lua"))("DR",ns)
    local L=ns.TournamentLobby
    local clock=2000
    local members={H={name="Host",host=true},A={name="Alpha"},B={name="Beta"}}
    local function ctx(role,me)return {event="event-1",role=role,owner="H",me=me,name=members[me].name,members=members,online=true,now=clock}end
    local h,a,b
    h=L.New(function()return ctx("host","H")end,function(_,guid,body)return (guid=="A" and a or b).Receive({guid="H",name="Host"},body)end)
    a=L.New(function()return ctx("player","A")end,function(_,_,body)return h.Receive({guid="A",name="Alpha"},body)end)
    b=L.New(function()return ctx("player","B")end,function()return false end)
    a.Draft("Hello tournament");assert(a.Send("N"));a.Tick();h.Tick();h.Tick()
    assert(#h.Snapshot().messages==1 and #a.Snapshot().messages==1 and #b.Snapshot().messages==1 and not a.Snapshot().pending)
    assert(not h.Receive({guid="X",name="Unknown"},"Y|event-1|S|2000-1|N|-|bad"))
    assert(not b.Receive({guid="A",name="Alpha"},"Y|event-1|M|2000-2|2000-1|Alpha|N|-|bad"))
    clock=2003;h.Draft("Meet at the marked zone");assert(h.Send("P"));h.Tick();h.Tick()
    assert(a.Snapshot().pinned.text=="Meet at the marked zone")
    clock=2006;assert(h.Send("C"));h.Tick();h.Tick();assert(a.Snapshot().mode)
    a.Draft("Blocked");assert(not a.Send("N"))
    b.Read();assert(b.Snapshot().unread==0)
    local role="host"
    local fixture={scope="SIMULATED",role=role,now=2006,event={id="event-test",owner="H",organizer="Host",count=2,draft={name="Test",capacity=4,startAt=4000}},roster={{guid="A",name="Alpha"},{guid="B",name="Beta"}}}
    local demo=assert(loadfile("tools/community/fixtures/TournamentLobbyRehearsal.lua"))("DR",ns)(function()return fixture end,function()return clock end)
    demo.Draft("Test host message");assert(demo.Send("P"));assert(demo.Snapshot().pinned.text=="Test host message")
    assert(demo.SimulatePeer());assert(#demo.Snapshot().messages==2 and demo.Snapshot().unread==1)
    fixture.role="player";fixture.member=fixture.roster[1];assert(demo.Snapshot().role=="player" and #demo.Snapshot().messages==2)
    assert(not demo.Send("P"));clock=2009;demo.Draft("Player reply");assert(demo.Send("N"));assert(not demo.Snapshot().pending and #demo.Snapshot().messages==3)
    print("Tournament lobby isolated model: PASS (host relay, eligibility, sender validation, pinned announcements, read state, two rehearsal roles)")
end


-- Relay load, room isolation, delayed control packets and history bounds.
do
    local clock,online,event=100,true,"cup"
    local members={H={name="Host",host=true},A={name="Alpha"},B={name="Beta"}}
    local function Model(id,send)
        return ns.TournamentLobby.New(function()
            return {members=members,me=id,name=members[id].name,owner="H",online=online,
                role=id=="H" and "host" or "player",event=event,now=clock,rosterComplete=true}
        end,send)
    end
    local actor,org={guid="A",name="Alpha"},{guid="H",name="Host"}
    local h=Model("H",function()return true end)
    local function Submit(id,body)
        return h.Receive(actor,"Y|cup|S|"..id.."|N|-|"..body)
    end
    assert(Submit("100-1","hello"))
    for i=1,130 do assert(not Submit("100-1","hello")) end
    assert(h.Pending()==2)
    h.Draft("urgent");assert(h.Send("A"))
    clock=103;assert(not Submit("100-1","changed"))
    clock=105;assert(Submit("105-2","new"))
    clock=107;assert(not Submit("100-1","hello"))
    assert(#h.Snapshot().messages==3)
    assert(not Submit("108-3","line\nbreak") and not Submit("108-3","|cff000000spoof"))
    local b=Model("B",function()return true end)
    local function Message(id,name,kind,body)
        return b.Receive(org,"Y|cup|M|"..id.."|100-1|"..name.."|"..kind.."|-|"..body)
    end
    assert(Message("101-1","Host","C","1") and Message("103-2","Host","C","0"))
    assert(not Message("101-1","Host","C","1") and not b.Snapshot().mode)
    assert(not Message("104-3","Host","C","maybe"))
    assert(not Message("104-3","Intruder","N","hello"))
    assert(not Message("104-4","Alpha","P","false pin"))
    b.Mute("Alpha");assert(not Message("105-1","Alpha","N","hidden"));b.Mute("Alpha")
    b.Mute("Host");assert(not Message("105-2","Host","N","hidden"))
    assert(Message("105-4","Host","P","new pin"))
    assert(not Message("105-3","Host","P","old pin") and b.Snapshot().pinned.text=="new pin")
    b.Reply("105-4")
    for i=1,130 do assert(Message("106-"..i,"Alpha","N","hey")) end
    local v=b.Snapshot()
    assert(#v.messages==120 and v.unread==120 and v.firstUnread==v.messages[1].id and not v.reply)
    b.Draft("unsent");event="cup2";v=b.Snapshot()
    assert(v.draft=="" and #v.messages==0 and not v.pinned and not next(v.mute))
    assert(not Message("107-1","Alpha","N","late"))
    event="cup"
    local sent={}
    local full=Model("H",function(_,guid,body)
        assert(#body<=237);sent[guid]=(sent[guid] or 0)+1;return true
    end)
    for i=3,32 do members["p"..i]={name="Name"..i} end
    for i=3,5 do
        assert(full.Receive({guid="p"..i,name="Name"..i},"Y|cup|S|107-1|N|-|hello"))
    end
    assert(full.Pending()==96)
    for i=1,96 do clock=clock+.5;full.Tick() end
    for guid in pairs(members) do if guid~="H" then assert(sent[guid]==3) end end
    assert(not full.Working())
    full.Draft("old roster");assert(full.Send("N"))
    members.A=nil;full.Refresh();members.A={name="Alpha"}
    for i=1,32 do clock=clock+.5;full.Tick() end
    assert(sent.A==3 and sent.B==4)
    local tries=0
    local a=Model("A",function()
        tries=tries+1
        if tries==1 then return false,"refused","AddonMessageThrottle" end
        return true
    end)
    a.Draft("Hello");assert(a.Send("N"));a.Tick();assert(a.Snapshot().pending.status=="queued")
    a.Tick();local pending=a.Snapshot().pending
    assert(tries==2 and pending.status=="awaiting organizer")
    assert(not a.Receive(org,"Y|cup|M|172-1|"..pending.id.."|Alpha|N|-|different"))
    assert(a.Snapshot().pending)
    clock=clock+46;a.Tick();a.Discard();assert(not a.Snapshot().pending)
    a.Draft("Too late");assert(a.Send("N"));online=false;clock=clock+46;a.Tick()
    online=true;a.Tick();assert(tries==2 and a.Snapshot().pending.status=="failed")
    print("Tournament chat: PASS (96 deliveries, throttle, history, replay, mute, departure, expiry)")
end

-- Shared lobby geometry at normal, compact and detached dimensions.
do
    ns.Style=ns.Style or {color={}}
    assert(loadfile(root.."/UI/TournamentLobby.lua"))("DR",ns)
    local U=ns.TournamentLobbyUI
    for _,size in ipairs({{1400,false},{990,false},{760,false},{650,true},{470,true}})do
        local w,float=size[1],size[2]
        local l,r,c=U.Columns(w,float)
        assert(c>=350 and l+r+c+24+(l>0 and 8 or 0)+(r>0 and 8 or 0)==w)
        assert(not float or l==0)
        assert((w>=640)==(r>0))
    end
    print("Tournament lobby responsive columns: PASS")
end


-- Render both native lobby surfaces against a bounded frame API mock.
-- This verifies actual click routes and layer ownership, not pixel appearance.
do
    local nodes={}
    local function New(kind,name,parent)
        local f={kind=kind,name=name,parent=parent,shown=true,w=100,h=100,text="",scripts={},level=parent and (parent.level or 0)+1 or 1,scroll=0}
        nodes[#nodes+1]=f
        local function nop()end
        for _,k in ipairs({"ClearAllPoints","SetPoint","SetAllPoints","SetColorTexture","SetJustifyH","SetJustifyV","SetWordWrap","SetTextColor","SetTexture","SetTexCoord","SetAlpha","EnableMouseWheel","EnableMouse","SetAutoFocus","SetMaxBytes","SetFont","SetTextInsets","RegisterForClicks","SetToplevel","SetClampedToScreen","SetMovable","RegisterForDrag","SetResizable","SetResizeBounds","SetNormalTexture","SetHighlightTexture","SetPushedTexture","RegisterEvent","SetScrollChild"})do f[k]=nop end
        function f:SetSize(w,h)self.w=w;self.h=h end
        function f:SetWidth(w)self.w=w end
        function f:SetHeight(h)self.h=h;if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self)end end
        function f:GetWidth()return self.w end
        function f:GetHeight()return self.h end
        function f:GetStringHeight()return 18*math.max(1,math.ceil(#self.text/math.max(1,self.w/7)))end
        function f:SetText(s)self.text=s;if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false)end end
        function f:GetText()return self.text end
        function f:SetScript(k,fn)self.scripts[k]=fn end
        function f:HookScript(k,fn)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;fn(...)end end
        function f:Fire(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
        function f:Show()self.shown=true end
        function f:Hide()if self.shown then self.shown=false;self:Fire("OnHide")end end
        function f:IsShown()return self.shown end
        function f:SetShown(x)if x then self:Show()else self:Hide()end end
        function f:SetEnabled(x)assert(type(x)=="boolean");self.enabled=x end
        function f:Enable()self.enabled=true end
        function f:Disable()self.enabled=false end
        function f:HasFocus()return false end
        function f:ClearFocus()end
        function f:SetVerticalScroll(x)self.scroll=x end
        function f:GetVerticalScroll()return self.scroll end
        function f:GetVerticalScrollRange()return 100 end
        function f:SetFrameStrata(s)self.strata=s end
        function f:GetFrameLevel()return self.level end
        function f:SetFrameLevel(n)self.level=n end
        function f:Raise()self.raised=true end
        function f:StartMoving()self.moving=true end
        function f:StopMovingOrSizing()self.moving=false end
        function f:StartSizing()self.sizing=true end
        function f:CreateTexture()return New("Texture",nil,self)end
        return f
    end
    CreateFrame=New
    UIParent=New("Screen")
    local main=New("Main",nil,UIParent);main.level=18;main.strata="DIALOG"
    ns.Window={frame=main}
    local c={1,1,1,1}
    ns.Style={color={pale=c,text=c,muted=c,body=c,nav=c,goldDim=c,gold=c,window=c,header=c,shellEdge=c,border=c},Skin=function()end,Plate=function()end,LitBand=function()end,BindFont=function()end,
        Text=function(p,t)local f=New("Text",nil,p);f:SetText(t);return f end,
        Action=function(p,t)local f=New("Button",nil,p);f.label=New("Text",nil,f);f.label:SetText(t);return f end}
    ns.Chrome={Sharp=function()end}
    InCombatLockdown=function()return false end
    GetServerTime=function()return 2006 end
    date=os.date
    local U=assert(loadfile(root.."/UI/TournamentLobby.lua"))("DR",ns) or ns.TournamentLobbyUI
    local fixture={event="test-ui",role="host",owner="H",me="H",name="Host",title="Fixture cup",count=2,capacity=4,now=2006,online=true,rosterComplete=true,meeting="37:4260:6580:35",bestOf=3,location="Fixture map",startAt=4000,members={H={name="Host",host=true,class="PALADIN"},A={name="Alpha",class="MAGE"},B={name="Beta"}}}
    ns.TournamentSession.LobbyContext=function()return fixture end
    ns.TournamentSession.LobbySend=function()return true end
    local parent=New("Lobby page",nil,main)
    assert(U.ShowFull(parent,1100,600)>0)
    local function FindButton(label,under)
        for _,f in ipairs(nodes)do if f.label and f.label.text==label then
            local p=f;while p do if p==under then return f end;p=p.parent end
        end end
        error("Missing lobby button "..label)
    end
    RAID_CLASS_COLORS={PALADIN={r=.96,g=.55,b=.73},MAGE={r=.25,g=.78,b=.92}}
    CLASS_ICON_TCOORDS={PALADIN={0,.25,0,.25},MAGE={.25,.5,0,.25}}
    local identity={members={H={name="Host-Realm",host=true,class="PALADIN"},A={name="Mage Surname",class="MAGE"}},identities={["Partial-Realm"]={class="MAGE"}}}
    assert(U.NameColor(identity,"Host-Realm")[1]==.96)
    assert(U.NameColor(identity,"Partial-Realm")[1]==.25)
    assert(U.NameColor(identity,"Unknown")==ns.Style.color.text)
    assert(U.NameLabel(identity,"Host-Realm","A"):find("[Host-Realm]|r",1,true))
    assert(U.NameLabel(identity,"Host-Realm","A"):find("HOST  ANNOUNCEMENT",1,true))
    assert(U.NameLabel(identity,"Mage Surname"):find("[Mage Surname]",1,true))
    local full=FindButton("Float",parent)
    assert(ns.TournamentLobby.Receive({guid="A",name="Alpha"},"Y|test-ui|S|2006-1|N|-|Offline fixture message"))
    local divider=false
    for _,node in ipairs(nodes)do if node.text=="NEW MESSAGES" and node.shown then divider=true end end
    assert(divider,"Unread divider must use safe plain text")
    full:Fire("OnClick")
    local float
    for _,f in ipairs(nodes)do if f.name=="DuelsReimaginedTournamentChat"then float=f;break end end
    assert(float and float.shown and float.strata=="DIALOG" and float.level>main.level and float.raised)
    full:Fire("OnClick");assert(float.shown,"Float must raise, not silently toggle closed")
    local minus=FindButton("-",float);minus:Fire("OnClick");assert(float.shown and float.h==65)
    FindButton("+",float):Fire("OnClick");assert(float.h>=480)
    local head=FindButton("-",float).parent
    head:Fire("OnDragStart");assert(float.moving);head:Fire("OnDragStop");assert(not float.moving)
    U.HideFloating();assert(not float.shown)
    full:Fire("OnClick");assert(float.shown)
    -- Translation only at presentation: the original roster/message identities
    -- are intentionally keys in this offline catalog to detect accidental lookup.
    local previousLocale,previousSettings,previousGetLocale=ns.Localization,ns.Settings,GetLocale
    GetLocale=function()return "enUS" end
    ns.Settings={Get=function(key)return key=="addonLanguage" and "ltLT" or nil end}
    assert(loadfile(root.."/Core/Localization.lua"))("DR",ns)
    local T=ns.Localization
    assert(T.Register("ltLT",{
        ["HOST"]="ŠEIMININKAS",["ANNOUNCEMENT"]="PRANEŠIMAS",
        ["Host-Realm"]="MUST NOT TRANSLATE NAME",
        ["Offline fixture message"]="MUST NOT TRANSLATE CHAT",
        ["Type a message to the tournament..."]="Rašykite turnyro žinutę..."
    }))
    assert(T.Initialize());ns.Settings=previousSettings;GetLocale=previousGetLocale
    local name=U.NameLabel(identity,"Host-Realm","A")
    assert(name:find("[Host-Realm]|r",1,true) and name:find("ŠEIMININKAS  PRANEŠIMAS",1,true))
    assert(not name:find("MUST NOT",1,true))
    U.Refresh()
    local originalMessage,translatedPlaceholder=false,false
    for _,node in ipairs(nodes)do
        if node.text=="Offline fixture message" then originalMessage=true end
        if node.text=="Rašykite turnyro žinutę..." then translatedPlaceholder=true end
        assert(node.text~="MUST NOT TRANSLATE CHAT" and node.text~="MUST NOT TRANSLATE NAME")
    end
    assert(originalMessage and translatedPlaceholder,"localized lobby must preserve original message and repaint placeholder")
    ns.Localization=previousLocale
    ns.TournamentLobby.Live().Draft("not for the next room");U.Refresh()
    U.HideFull()
    fixture=nil;U.Refresh();assert(not float.shown)
    for _,node in ipairs(nodes)do
        assert(node.text~="Offline fixture message" and node.text~="not for the next room","chat retained after closure")
    end
    print("L02 tournament lobby: PASS (translated role tags and placeholder, raw player and chat text)")
    print("Tournament lobby mocked UI: PASS (full production view under offline mock, validated peer, float above main, raise, collapse, drag, map yield, cleanup)")
end
