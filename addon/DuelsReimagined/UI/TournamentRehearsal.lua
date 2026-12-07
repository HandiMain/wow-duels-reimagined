local _,ns=...
-- TEMPORARY local rehearsal overlay; no live TournamentSession projection.
local Q={};ns.TournamentRehearsal=Q
local T,R,P,S,C=ns.TournamentState,ns.TournamentRegistration,ns.CompetitiveScope,ns.Style,ns.Style.color
local v={views={}}
local function Safe()
    local ok,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    return ok and combat==false and not ns.TournamentSession.IsActive() and not (ns.EditMode and ns.EditMode.IsActive())
end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,size,color)
    local f=S.Text(p,"",size,color);f:SetJustifyH("LEFT");f:SetWordWrap(true);return f
end
local function Button(p,label,fn)
    local b=S.Action(p,label,"footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    b:SetScript("OnClick",fn);return b
end
local function Form(token)
    local d=T.DraftDefaults()
    d.name="SIMULATED · Twilight Duel Cup";d.location=token and T.MeetingText(token,true) or "Choose a meeting zone"
    d.capacity=4;d.bestOf=3;d.rules="Rehearsal only - no live event."
    d.startUTC=date("!%Y-%m-%d %H:%M",math.floor(v.now/60)*60+7200);d.meeting=token
    return d
end
local function HideViews()for _,obj in pairs(v.views)do if obj.Hide then obj.Hide() end end end
local function Stop(keep)
    ns.TournamentMeetingMap.Close();ns.CommunitySharing.Close();HideViews()
    if ns.TournamentLobbyUI then ns.TournamentLobbyUI.EndRehearsal()end
    v.engine=nil;v.scope=nil;v.role=nil;v.page=nil;v.now=nil;v.feedback=nil;v.form=nil;v.saved=nil
    if v.views.host then v.views.host.ResetRehearsal(T.DraftDefaults()) end
    if not keep then v.lastToken=nil end
    if v.panel then v.panel:Hide();v.panel:UnregisterEvent("PLAYER_REGEN_DISABLED") end
end
function Q.Stop()if v.role or v.engine or v.lastToken then Stop(false)end end
local Render,Action
local function Map()
    if not v.engine then return end
    if not ns.TournamentMeetingMap.View(function()return v.engine and v.engine.Meeting()end,true) then
        v.feedback="Map unavailable. Discover the host or open an outdoor zone map.";Render()
    end
end
local function Share()
    if not v.engine or not v.engine.Meeting() then return end
    if not ns.CommunitySharing.Open(function()return v.engine and ns.CommunitySharing.FromRehearsal(v.engine.Snapshot())end) then
        v.feedback="No announcement available at this stage.";Render()
    end
end
local function Begin(draft)
    v.engine=R.NewMeetingRehearsal(v.scope,draft,v.now,v.role)
    if not v.engine then return false,"Could not create isolated rehearsal. Check the draft." end
    v.lastToken=draft.meeting;v.page=v.role=="host" and "main" or "browse"
    v.feedback=v.role=="host" and "Local tournament published. Discover it using the guided step." or "Local organizer prepared. Discover the event."
    return true
end
local function Validate(form)
    if not T.ParseMeeting(form.meeting) then return nil,"Choose and confirm a meeting zone first." end
    return T.ValidateDraft(v.scope.client,form,v.now,v.scope.region,v.scope.ruleset,v.scope.faction)
end
local function PlayerSetup()
    if v.role~="player" then return end
    local draft,why=Validate(Form(v.lastToken))
    if draft then local ok,msg=Begin(draft);if not ok then v.feedback=msg end else v.feedback=why end
    Render()
end
local function ChooseSetup()
    if not ns.TournamentMeetingMap.Edit(v.lastToken,function(token)
        if v.role~="player" or v.engine then return end
        v.lastToken=token;if token then PlayerSetup() else Render() end
    end,true) then v.feedback="World map unavailable. Open an outdoor zone map.";Render()end
end
Action=function(k)
    if not Safe() then Q.Stop();return end
    if not v.engine then if k=="choose" then ChooseSetup() end;return end
    if k=="brackets" then v.page="bracket"
    elseif k=="history" then if v.engine.Finished() then v.page="result" else v.feedback="Finalize the rehearsal first." end
    elseif k=="main" then v.page=v.role=="player" and not v.engine.Snapshot().member and "browse" or "main"
    elseif k=="map" then Map();return
    elseif k=="share" then Share();return
    else
        local ok,why=v.engine.Action(k);v.feedback=why or (ok and "Simulated step completed." or "Step unavailable.")
        if ok and k=="join" then v.page="main" end
        if ok and k=="finalize" then v.page="result" end
        if v.engine.Cancelled() then v.page="ended" end
    end
    Render()
end
local function Build()
    local parent=ns.Window.frame
    local f=CreateFrame("Frame","DuelsReimaginedTournamentRehearsal",parent);v.panel=f
    f:SetAllPoints(parent);f:SetFrameLevel(parent:GetFrameLevel()+45);f:EnableMouse(true)
    S.Skin(f,C.window,{corner=12,edge=C.goldDim,light=C.goldDim,dark=C.header,shine=.10,shade=.15})
    S.Plate(f,"shellCopper",{corner=27,layer="ARTWORK",sublevel=1})
    v.head=CreateFrame("Frame",nil,f);S.LitBand(v.head,C.header,{brightness=.12,edge=C.shellEdge})
    ns.Window.BindDragHandle(v.head)
    v.title=Text(v.head,24,C.pale);v.status=Text(v.head,13,C.muted);v.feedbackText=Text(f,13,C.pale)
    v.host=Button(f,"Host Simulation",function()Q.Start("host",true)end)
    v.player=Button(f,"Player Simulation",function()Q.Start("player",true)end)
    v.exit=Button(f,"End Test",Q.Stop)
    v.next=Button(f,"Next",function()if not v.engine then Action("choose");return end;local k=v.engine.Next();if k then Action(k) end end)
    v.map=Button(f,"Show Meeting Zone",Map);v.share=Button(f,"Share Preview",Share)
    v.bracket=Button(f,"View Bracket",function()Action("brackets")end)
    v.main=Button(f,"Return to Flow",function()Action("main")end)
    v.result=Button(f,"Final Result",function()Action("history")end)
    v.lobby=Button(f,"Test Lobby",function()if v.engine then v.page="lobby";Render()end end)
    v.scroll=CreateFrame("ScrollFrame",nil,f);v.scroll:EnableMouseWheel(true)
    v.canvas=CreateFrame("Frame",nil,v.scroll);v.canvas:SetSize(800,600);v.scroll:SetScrollChild(v.canvas)
    v.scroll:SetScript("OnMouseWheel",function(self,delta)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*52)))
    end)
    v.setup=Text(v.canvas,20,C.pale)
    f:SetScript("OnEvent",Q.Stop);f:SetScript("OnHide",function()if v.role then Q.Stop()end end)
    f:HookScript("OnSizeChanged",function()if v.role and f:IsShown() then Render()end end)
    parent:HookScript("OnHide",Q.Stop)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedTournamentRehearsal")end
    f:Hide()
end
Render=function()
    if not v.panel or not v.role or not v.panel:IsShown() then return end
    if not Safe() then Q.Stop();return end
    local f=v.panel;local w,h=f:GetWidth(),f:GetHeight()
    if w<100 or h<200 then return end
    At(v.head,f,8,7,w-16,59)
    At(v.title,v.head,8,3,w-32,32);v.title:SetText(v.role=="host" and "SIMULATED · Host Tournament Rehearsal" or "SIMULATED · Player Tournament Rehearsal")
    At(v.status,v.head,8,35,w-32,20);v.status:SetText("Local only · no network, real duels, ratings or rewards · drag this header to move")
    local cell=(w-44)/3
    for i,b in ipairs({v.host,v.player,v.exit})do At(b,f,16+(i-1)*(cell+6),70,cell,32)end
    At(v.next,f,16,110,w-32,36)
    local bw=(w-62)/6
    for i,b in ipairs({v.map,v.share,v.bracket,v.main,v.result,v.lobby})do At(b,f,16+(i-1)*(bw+6),152,bw,30)end
    At(v.feedbackText,f,16,184,w-32,34);v.feedbackText:SetText(v.feedback or "")
    At(v.scroll,f,14,222,w-28,h-236)
    local width=w-32;local p=v.engine and v.engine.Snapshot();local k,label
    if v.engine then k,label=v.engine.Next() end
    if v.role=="host" and not v.engine then label="Use the host form below: choose zone, then publish locally"
    elseif not v.engine then label="Choose Test Location (simulated organizer)" end
    v.next.label:SetText(label or "Rehearsal ended");v.next:SetEnabled(k~=nil or v.role=="player" and not v.engine)
    v.map:SetEnabled(v.engine~=nil and v.engine.Meeting()~=nil)
    v.share:SetEnabled(p~=nil and v.engine.Meeting()~=nil and ns.CommunitySharing.FromRehearsal(p)~=nil)
    v.bracket:SetEnabled(p~=nil and p.bracket~=nil);v.main:SetEnabled(v.engine~=nil and not v.engine.Cancelled())
    v.result:SetEnabled(v.engine~=nil and v.engine.Finished())
    v.lobby:SetEnabled(p~=nil and (p.role=="host" or p.member~=nil))
    if ns.TournamentLobbyUI then ns.TournamentLobbyUI.Refresh()end
    local target=v.page;local height=160
    if v.renderPage~=target then HideViews();v.scroll:SetVerticalScroll(0);v.renderPage=target end
    v.setup:Hide()
    if target~="lobby" then ns.TournamentLobbyUI.HideRehearsal()end
    if target=="lobby" then
        height=ns.TournamentLobbyUI.ShowRehearsal(v.canvas,width,h-236,function()return v.engine and not v.engine.Cancelled() and v.engine.Snapshot()end,function(k)Action(k)end)
    elseif target=="host" then
        if not v.views.host then v.views.host=ns.TournamentHost.New(v.canvas,{rehearsal=true,defaults=v.form,refreshCommunity=function()return P.Key(v.scope)end,saveDraft=function(form)local record,why=Validate(form);if record then v.saved=record end;return record,why end,publishDraft=function(record)if record~=v.saved then return false,"Save the test draft first." end;return Begin(record)end,published=Render}) end
        height=v.views.host.Show(width,v.scope,P.Key(v.scope))
    elseif target=="setup" then
        At(v.setup,v.canvas,12,12,width-24,116);v.setup:SetText("Choose the simulated organizer's meeting location. After publication you become a player and can only view the zone. Switching from host rehearsal reuses its selected zone.");v.setup:Show()
    elseif target=="browse" and v.engine then
        if not v.views.browse then v.views.browse=ns.TournamentBrowse.New(v.canvas,function(kind)Action(kind=="query" and "discover" or kind=="meeting" and "map" or kind)end,Render)end
        local m=v.engine.Browse();m.feedback=v.feedback or "";height=v.views.browse.Show(m,width)
    elseif target=="main" and p and p.role=="host" then
        if not v.views.organizer then v.views.organizer=ns.TournamentOrganizer.New(v.canvas,{rehearsal=true,refresh=Render,action=Action,profile=function()v.feedback="Sample participant; no real profile lookup.";Render()end})end
        height=v.views.organizer.Show(p,width,v.scope,v.feedback or "")
    elseif target=="main" and p and p.member then
        if not v.views.journey then v.views.journey=ns.TournamentJourney.New(v.canvas,{rehearsal=true,refresh=Render,action=Action,snapshot=function()return v.engine and v.engine.Snapshot()end,profile=function()v.feedback="Sample opponent; no real profile lookup.";Render()end})end
        height=v.views.journey.Show(v.canvas,p,width,v.feedback or "")
    elseif target=="bracket" and p and p.bracket then
        if not v.views.bracket then v.views.bracket=ns.BracketView.New(v.canvas)end
        height=math.max(520,h-246);v.views.bracket.Show(p,width,height)
    elseif target=="result" and p and v.engine.Finished() then
        local rows=R.ReadPersonalArchive(p)
        if rows[1] then if not v.views.result then v.views.result=ns.TournamentChampions.NewResults(v.canvas)end;height=v.views.result.Show(rows[1],width,h-236)end
    elseif target=="ended" then
        At(v.setup,v.canvas,12,12,width-24,110);v.setup:SetText("Rehearsal ended. Restart either simulation or End Test to clear the sample data.");v.setup:Show()
    end
    v.canvas:SetSize(width,math.max(1,height or 160));v.scroll:SetVerticalScroll(math.min(v.scroll:GetVerticalScroll(),v.scroll:GetVerticalScrollRange()))
end
function Q.Start(role,keep)
    if role~="host" and role~="player" or not Safe() then return false,"End any live tournament, combat or edit mode before rehearsal." end
    local scope=P.GetCurrent();local ok,now=ns.RuntimeSafety.ReadFive(GetServerTime)
    if not P.Key(scope) or not ok or type(now)~="number" or type(date)~="function" then return false,"Community or server time unavailable." end
    local previous=v.lastToken;Stop(keep==true or role=="player")
    if not v.panel then Build() end
    if ns.Header and ns.Header.IsFolded and ns.Header.IsFolded() then ns.Header.Fold(false) end
    v.scope=scope;v.now=now;v.role=role;v.renderPage=nil
    if role=="host" then
        v.form=Form(nil);v.page="host";v.feedback="Choose any outdoor meeting point and test each radius. Then publish locally."
        if v.views.host then v.views.host.ResetRehearsal(v.form) end
    else v.lastToken=previous;v.page="setup";v.feedback="Select an actual map location for the sample host." end
    v.panel:Show();v.panel:RegisterEvent("PLAYER_REGEN_DISABLED")
    if role=="player" and v.lastToken then PlayerSetup() else Render() end
    return true
end
