-- Isolated execution of production data and renderer with mocked WoW sinks.
-- This is not a native model/animation or multiplayer delivery test.
local core=arg[1] or "addon/DuelsReimagined/Core/TournamentCeremonyData.lua"
local ui=arg[2] or "addon/DuelsReimagined/UI/TournamentCeremony.lua"
local checks=0
local function Check(ok,why)assert(ok,why);checks=checks+1 end
local function Copy(v)if type(v)~="table" then return v end;local o={};for k,x in pairs(v)do o[k]=Copy(x)end;return o end
local host,a,b,c,d="Player-1-HOST","Player-1-A","Player-1-B","Player-1-C","Player-1-D"
local event=host..":1796000000:1"
local finished=1796001000
local function Board()
    return {scope="TOURNAMENT",event={id=event,owner=host,region="EU",ruleset="normal",draft={name="Test Cup",bestOf=3,rules="No consumables"}},
        names={[a]="Alpha",[b]="Beta",[c]="Gamma",[d]="Delta"},bracket={event=event,state="completed",bestOf=3,champion=a,slots={a,b,c,d},
        rounds={{{state="done",a=a,b=b,winner=a,wins={2,0}},{state="done",a=c,b=d,winner=c,wins={2,1}}},
            {{state="done",a=a,b=c,winner=a,wins={2,1}}}}}}
end
for _,client in ipairs({"forever","retail"}) do
    local ns={};assert(loadfile(core))("DuelsReimagined",ns)
    local data=ns.TournamentCeremonyData
    local board=Board();local model=assert(data.Project(board,finished,1))
    Check(model.champion=="Alpha" and model.runner=="Gamma" and model.count==4,client.." canonical champion and actual slots")
    Check(model.seriesWon==2 and model.gameWins==4 and model.gameLosses==1 and data.Unbeaten(model)==false,client.." played losses counted")
    local f=Copy(board);f.bracket.rounds[2][1].wins={2,0}
    Check(data.Unbeaten(assert(data.Project(f,finished)))==true,client.." scored unbeaten")
    f.bracket.rounds[2][1].wins={1,0};f.bracket.rounds[2][1].forfeit={reason="offline"}
    local fm=assert(data.Project(f,finished));Check(fm.forfeitWins==1 and fm.seriesWon==1 and fm.gameWins==3 and fm.finalForfeit,client.." partial forfeit no fake wins")
    f.bracket.rounds[1][1].wins={0,0};f.bracket.rounds[1][1].forfeit={reason="withdrawn"};f.bracket.rounds[2][1].wins={0,0}
    local empty=assert(data.Project(f,finished));Check(empty.gameWins==0 and data.Unbeaten(empty)==nil,client.." no scored games not undefeated")
    f=Copy(board);f.bracket.slots[2]=false;f.bracket.rounds[1][1]={state="done",a=a,winner=a,bye=true,wins={0,0}}
    local bye=assert(data.Project(f,finished));Check(bye.count==3 and bye.seriesWon==1 and bye.gameWins==2,client.." bye not entrant or victory")
    f=Copy(board);f.bracket.state="running";Check(not data.Project(f,finished),client.." unfinished blocked")
    f=Copy(board);f.bracket.state="disputed";Check(not data.Project(f,finished),client.." disputed blocked")
    f=Copy(board);f.bracket.champion=b;Check(not data.Project(f,finished),client.." wrong champion blocked")
    f=Copy(board);f.bracket.rounds[2][1].wins={1,0};Check(not data.Project(f,finished),client.." invalid final score blocked")
    f=Copy(board);f.bracket.slots[2]=a;Check(not data.Project(f,finished),client.." duplicate entrant blocked")
    Check(not data.Project(board,nil),client.." must have finalization timestamp")
    local scope=client..":EU:"..(client=="forever" and "normal" or "retail")..":Alliance"
    local public=assert(data.Public(model,scope));Check(public.scope=="PUBLIC_SPECTATOR" and public.rules=="No consumables" and not public.placement,client.." public source distinct")
    f=Copy(model);f.gameWins=99;Check(not data.Public(f,scope),client.." impossible public totals")
    f=Copy(model);f.finalForfeit=true;Check(not data.Public(f,scope),client.." impossible forfeit score")
    f=Copy(model);f.runnerGuid=a;Check(not data.Public(f,scope),client.." duplicate finalist")
    -- Mock the actual renderer; all frame/model operations are tracked.
    local state={now=finished+2,combat=false,inside=false,duel={state="idle"},reduced=false,sounds=true,frames={},models={},timers={},writes=0,animations=0,archiveReads=0}
    local methods={};local function noop()end
    for _,k in ipairs({"SetPoint","ClearAllPoints","SetTexCoord","EnableMouse","SetFrameStrata","SetJustifyH","SetJustifyV","SetWordWrap","SetCamera","SetPortraitZoom","SetCamDistanceScale","SetFacing","SetPosition","SetAllPoints","SetVertexColor","SetBlendMode"})do methods[k]=noop end
    function methods:SetSize(w,h)self.w,self.h=w,h end
    function methods:SetHeight(h)self.h=h end
    function methods:GetWidth()return self.w or 1920 end
    function methods:GetHeight()return self.h or 1080 end
    function methods:SetScale(v)self.scale=v end
    function methods:SetAlpha(v)self.alpha=v end
    function methods:GetAlpha()return self.alpha or 1 end
    function methods:SetText(v)self.text=v end
    function methods:SetTexture(v)self.texture=v end
    function methods:SetEnabled(v)self.enabled=v end
    function methods:SetScript(event,fn)self.scripts[event]=fn end
    function methods:RegisterEvent(e)self.events[e]=true end
    function methods:UnregisterAllEvents()self.events={}end
    function methods:Show()self.shown=true end
    function methods:Hide()local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self)end end
    function methods:IsShown()return self.shown end
    function methods:ClearModel()self.unit=nil;self.cleared=true end
    function methods:SetUnit(v)self.unit=v;self.cleared=false;if self.scripts.OnModelLoaded then self.scripts.OnModelLoaded(self)end end
    function methods:GetModelFileID()return self.unit and 1000 or 0 end
    function methods:GetModel()return self.unit and "Model.m2" end
    function methods:SetAnimation(v)self.animation=v;state.animations=state.animations+1 end
    local function Frame(kind,name,parent)
        local o=setmetatable({kind=kind,name=name,parent=parent,scripts={},events={},shown=true,alpha=1},{__index=methods})
        state.frames[#state.frames+1]=o;if kind=="PlayerModel" then state.models[#state.models+1]=o end
        if name=="DuelsReimaginedTournamentCeremony" then state.root=o end
        return o
    end
    function methods:CreateTexture()return Frame("Texture",nil,self)end
    local units={player={guid=a,fullName="Alpha",class="WARRIOR"},target={guid=c,fullName="Gamma",class="MAGE"}}
    ns.Style={color={text={1,1,1,1},pale={1,1,1,1},muted={.6,.6,.6,1}},Text=function(p,v)local f=Frame("Label",nil,p);f.text=v;return f end,
        ConstrainText=noop,Action=function(p,v)local f=Frame("Button",nil,p);f.text=v;return f end}
    ns.Motion={Value=function(key,_,_,_,fn)state.motion={key=key,fn=fn}end,Stop=function()state.motion=nil end}
    ns.Client={IsSupported=function()return true end,IsRetail=function()return client=="retail"end}
    ns.Localization={Text=function(v)return v end,Format=string.format,Date=function(_,v)return tostring(v)end}
    ns.RuntimeSafety={Plain=function(v)return v end}
    ns.Settings={Get=function(k)return k=="reduceMotion" and state.reduced or k=="notificationSounds" and state.sounds or false end}
    ns.Group={ReadCompetitiveIdentity=function(u)return units[u]end,ReadPlayerIdentity=function(u)return units[u]end}
    ns.CompetitiveScope={GetCurrent=function()return {region="EU",ruleset=client=="retail" and "retail" or "normal"}end}
    ns.TournamentHUD={ResolveObservedPlayer=function(guid)for u,id in pairs(units)do if id.guid==guid then return {unit=u,class=id.class}end end end}
    ns.TournamentRegistration={ReadPersonalArchive=function()state.archiveReads=state.archiveReads+1;return {{id=event,scope="TOURNAMENT",board=board,finishedAt=finished,placement=1}},"TOURNAMENT" end}
    ns.DuelDetection={GetSnapshot=function()return state.duel end,Subscribe=function(fn)state.sub=fn;return function()state.sub=nil end end}
    ns.AudioPlayback={Play=function(owner)state.audio=owner end,Stop=function(owner)if state.audio==owner then state.audio=nil end end}
    local env=setmetatable({UIParent=Frame("UIParent"),UISpecialFrames={},CreateFrame=Frame,
        InCombatLockdown=function()return state.combat end,UnitAffectingCombat=function()return state.combat end,IsInInstance=function()return state.inside end,
        GetServerTime=function()return state.now end,UnitGUID=function(u)return units[u] and units[u].guid end,UnitIsVisible=function(u)return units[u]~=nil end,
        SOUNDKIT={UI_LEGENDARY_LOOT_TOAST=1},PlaySound=noop,unpack=table.unpack or unpack,
        C_Timer={NewTimer=function(delay,fn)local h={at=state.now+delay,fn=fn};function h:Cancel()self.cancelled=true end;state.timers[#state.timers+1]=h;return h end}}, {__index=_G})
    assert(loadfile(ui,"t",env))("DuelsReimagined",ns)
    local A=ns.TournamentCeremony
    local function Step(delta)
        state.now=state.now+delta;local old=state.timers;state.timers={}
        for _,h in ipairs(old)do if not h.cancelled then if h.at<=state.now then h.fn()else state.timers[#state.timers+1]=h end end end
    end
    local function Event(e,unit)
        for _,f in ipairs(state.frames)do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,unit)end end
    end
    local function HasText(v)for _,f in ipairs(state.frames)do if f.text==v then return true end end end
    Check(A.Preview() and state.root:IsShown(),client.." preview opens")
    Check(#state.models==2 and state.models[1].unit=="target" and state.models[2].unit=="player",client.." correct preview models")
    Check(HasText("SIMULATED — visual test only") and state.archiveReads==0,client.." no fake archive")
    Check(state.motion~=nil and state.animations==0,client.." staged reveal initially idle")
    state.motion.fn(state.motion.key,1)
    Check(state.models[1].animation==113 and state.models[2].animation==68 and state.audio=="ceremonyPreview",client.." salute and cheer")
    units.target=nil;Event("PLAYER_TARGET_CHANGED")
    Check(state.models[1].unit==nil and state.models[1].alpha==0,client.." recycled target fallback")
    Check(A.StopPreview() and not state.root:IsShown() and not state.audio and not state.motion and not state.sub,client.." preview cleanup")
    Check(A.Preview() and #state.models==2,client.." bounded frame reuse")
    state.combat=true;Event("PLAYER_REGEN_DISABLED")
    Check(not state.root:IsShown() and A.GetDiagnosticResources().subscriptions==0,client.." combat cleanup")
    Check(not A.Preview(),client.." blocked in combat")
    Check(A.OfferArchive(event) and not state.root:IsShown(),client.." finalized record queued during combat")
    Check(not A.OfferArchive(event),client.." duplicate offer suppressed")
    state.combat=false;Event("PLAYER_REGEN_ENABLED")
    Check(state.root:IsShown() and HasText("You are the Champion!"),client.." queued official ceremony")
    state.motion.fn(state.motion.key,1)
    Check(state.audio=="ceremony" and HasText("4 – 1"),client.." official cue and scored data")
    Check(not A.Preview(),client.." cannot overwrite live with sample")
    Step(25)
    Check(not state.root:IsShown() and A.GetDiagnosticResources().timers==0 and not state.sub,client.." automatic cleanup")
    Check(A.Replay(event) and state.root:IsShown(),client.." explicit archive replay")
    A.Close();Check(not state.root:IsShown(),client.." replay closes")
    state.reduced=true;state.sounds=false
    Check(A.Preview() and not state.motion and not state.audio and state.models[2].animation==0,client.." reduce motion and muted sound")
    A.StopPreview()
    state.now=finished+121;local later=Copy(model);later.id=host..":1796000000:2"
    Check(not A.OfferPublic(later,scope),client.." stale public finale refused")
    state.now=finished+10
    Check(A.OfferPublic(later,scope) and state.root:IsShown() and HasText("Organizer-reported finalized result"),client.." public finale distinctly labeled")
    Event("PLAYER_LEAVING_WORLD")
    Check(not state.root:IsShown() and not state.sub and A.GetDiagnosticResources().timers==0,client.." world cleanup")
end
print("PASS: "..checks.." isolated ceremony data, UI lifecycle and mock client checks")
