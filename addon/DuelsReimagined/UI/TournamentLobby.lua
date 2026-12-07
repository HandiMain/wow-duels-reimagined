local _,ns=...
local U={};ns.TournamentLobbyUI=U
local S,C=ns.Style,ns.Style.color
local views={};local simulation
local function At(f,p,x,y,w,h)f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))end
local function Text(p,size,color)local t=S.Text(p,"",size,color);t:SetJustifyH("LEFT");t:SetWordWrap(true);return t end
local function Button(p,label,fn)local b=S.Action(p,label,"footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false});b:SetScript("OnClick",fn);return b end
local function Model(v)return v.simulated and simulation or ns.TournamentLobby.Live()end
local function Send(v,kind,retry)
    if v.simulated then return simulation.Send(kind,retry)end
    return ns.TournamentLobby.Send(kind,retry)
end
local function OpenMap(v)
    local model=Model(v)
    if v.floating then v.frame:Hide()end
    ns.TournamentMeetingMap.View(function()local p=model.Snapshot();return p and p.meeting end,v.simulated==true)
end
local function New(parent,floating)
    local f=CreateFrame("Frame",floating and "DuelsReimaginedTournamentChat" or nil,parent);f:Hide()
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,light=C.goldDim,dark=C.window,shade=.15,shine=.10})
    local v={frame=f,rows={},floating=floating}
    v.title=Text(f,20,C.pale);v.status=Text(f,12,C.muted);v.pinned=Text(f,14,C.pale);v.note=Text(f,12,C.muted);v.roster=Text(f,13,C.text)
    v.scroll=CreateFrame("ScrollFrame",nil,f);v.scroll:EnableMouseWheel(true)
    v.content=CreateFrame("Frame",nil,v.scroll);v.content:SetSize(300,100);v.scroll:SetScrollChild(v.content)
    v.scroll:SetScript("OnMouseWheel",function(self,d)self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*44)))end)
    v.edit=CreateFrame("EditBox",nil,f);v.edit:SetAutoFocus(false);v.edit:SetMaxBytes(180)
    v.edit:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",14,"");S.BindFont(v.edit,14)
    v.edit:SetTextColor(unpack(C.text));v.edit:SetTextInsets(6,6,0,0);S.Fill(v.edit,C.nav);S.Border(v.edit,C.goldDim)
    v.edit:SetScript("OnTextChanged",function(self,user)if user then Model(v).Draft(self:GetText())end end)
    v.edit:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    v.edit:SetScript("OnHide",function(self)self:ClearFocus()end)
    v.edit:SetScript("OnEditFocusLost",function()U.Refresh()end)
    local function Submit(kind,retry)
        local ok,why=Send(v,kind,retry);if ok then v.edit:ClearFocus()end
        U.Refresh();v.note:SetText(ok and "Message submitted." or why or "Unavailable.")
    end
    v.edit:SetScript("OnEnterPressed",function()Submit("N")end)
    v.send=Button(f,"Send",function()Submit("N")end)
    v.pin=Button(f,"Pin",function()Submit("P")end)
    v.announce=Button(f,"Announce",function()Submit("A")end)
    v.mode=Button(f,"Announce only",function()Submit("C")end)
    v.retry=Button(f,"Retry",function()Submit(nil,true)end)
    v.discard=Button(f,"Discard",function()Model(v).Discard()end)
    v.map=Button(f,"Meeting Zone",function()OpenMap(v)end)
    v.peer=Button(f,"Test peer message",function()
        if v.simulated and simulation then local ok,why=simulation.SimulatePeer();if not ok then v.note:SetText(why or "Peer unavailable.")end end
    end)
    v.check=Button(f,"Check In",function()if not v.simulated then ns.TournamentSession.Command("checkin")end end)
    v.match=Button(f,"View Match",function()if not v.simulated then ns.Navigation.SelectKey("tournaments","my-tournament")end end)
    v.latest=Button(f,"Latest",function()Model(v).Read();v.scroll:SetVerticalScroll(v.scroll:GetVerticalScrollRange());U.Refresh()end)
    v.toggle=Button(f,floating and "−" or "Float",function()if floating then f:Hide()else U.ToggleFloating(v.simulated)end end)
    v.close=Button(f,floating and "X" or "Clear",function()if floating then f:Hide()else Model(v).Reply(nil)end end)
    if floating then
        f:SetFrameStrata("HIGH");f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true)
        f:RegisterForDrag("LeftButton");f:SetScript("OnDragStart",function()if not InCombatLockdown()then f:StartMoving()end end)
        f:SetScript("OnDragStop",function()f:StopMovingOrSizing()end)
        f:SetPoint("CENTER",UIParent,"CENTER",0,0);f:SetSize(510,410)
        f:RegisterEvent("PLAYER_REGEN_DISABLED");f:RegisterEvent("PLAYER_REGEN_ENABLED");f:SetScript("OnEvent",function()v.edit:ClearFocus();U.Refresh()end)
        if UISpecialFrames then table.insert(UISpecialFrames,"DuelsReimaginedTournamentChat")end
    end
    return v
end
local function Paint(v,p,w,h)
    local f=v.frame;local full=not v.floating and w>=700
    local rw=full and math.min(240,w*.28) or 0
    local cw=w-rw-24
    v.title:SetText((p.simulation and "TEST LOBBY · " or "")..p.title)
    At(v.title,f,12,8,w-150,29);At(v.toggle,f,w-124,8,66,28);At(v.close,f,w-54,8,44,28)
    At(v.status,f,12,40,w-24,22);v.status:SetText((p.simulation and "SIMULATED · local messages only" or p.online and "Tournament lobby · transport available" or "Read-only · communication unavailable").." · "..p.count.."/"..p.capacity.." registered")
    At(v.pinned,f,12,66,w-24,44);v.pinned:SetText(p.pinned and ("PINNED · "..p.pinned.text) or "Organizer and confirmed participants only.")
    At(v.map,f,12,112,115,29);v.map:SetEnabled(p.meeting~=nil)
    At(v.check,f,133,112,92,29);v.check:SetShown(p.checkin==true and not p.simulation)
    At(v.match,f,230,112,100,29);v.match:SetShown(p.match~=nil and not p.simulation)
    At(v.latest,f,w-92,112,80,29);v.latest.label:SetText(p.unread>0 and p.unread.." new" or "Latest")
    local y=0
    At(v.scroll,f,12,146,cw,h-262)
    local bottom=v.scroll:GetVerticalScrollRange()-v.scroll:GetVerticalScroll()<8
    for i,m in ipairs(p.messages)do
        local r=v.rows[i]
        if not r then r=CreateFrame("Button",nil,v.content);r.text=Text(r,14,C.text);r:RegisterForClicks("LeftButtonUp","RightButtonUp");v.rows[i]=r end
        local header=m.name..(m.kind=="P" and " · PINNED" or m.kind=="A" and " · ANNOUNCEMENT" or "")
        local quoted=""
        if m.reply~="-" then for _,q in ipairs(p.messages)do if q.id==m.reply then quoted="Reply to "..q.name..": "..q.text:sub(1,40).."\n";break end end end
        local line=(m.id==p.firstUnread and "── NEW MESSAGES ──\n" or "")..header.."\n"..quoted..m.text
        local rh=38+math.floor(#m.text/math.max(16,math.floor(cw/8)))*16+(quoted~="" and 18 or 0)+(m.id==p.firstUnread and 16 or 0)
        At(r,v.content,0,y,cw-12,rh);At(r.text,r,3,2,cw-20,rh-4)
        r.text:SetText(line);r.text:SetTextColor(unpack((m.kind=="A" or m.kind=="P") and C.gold or C.text))
        r:SetScript("OnClick",function(_,button)if button=="RightButton" then Model(v).Mute(m.name)else Model(v).Reply(m.id)end end)
        r:Show();y=y+rh+4
    end
    for i=#p.messages+1,#v.rows do v.rows[i]:Hide()end
    v.content:SetSize(math.max(1,cw-10),math.max(1,y))
    if bottom then v.scroll:SetVerticalScroll(v.scroll:GetVerticalScrollRange())end
    v.roster:SetShown(full)
    if full then
        local names={"PARTICIPANTS",p.rosterComplete and "" or "Partial roster · awaiting snapshot"}
        for _,m in pairs(p.members)do names[#names+1]=(m.host and "♛ " or "")..m.name..(m.checkedIn and " · Checked in" or m.host and " · Organizer" or "")end
        At(v.roster,f,cw+20,146,rw-8,h-164);v.roster:SetText(table.concat(names,"\n"))
    end
    At(v.note,f,12,h-105,w-24,22)
    At(v.peer,f,w-210,66,198,28);v.peer:SetShown(v.simulated==true)
    if v.simulated then At(v.pinned,f,12,66,w-234,44)end
    v.note:SetText(p.pending and ("Message: "..p.pending.status) or p.reply and "Reply selected" or #p.messages==0 and "No messages yet." or "Click message to reply · right-click to toggle local mute.")
    At(v.edit,f,12,h-77,w-100,32);At(v.send,f,w-82,h-77,70,32)
    if not v.edit:HasFocus() and v.edit:GetText()~=p.draft then v.edit:SetText(p.draft)end
    local readable,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    local can=p.online and (p.role=="host" or not p.mode) and not p.pending and readable and combat==false
    v.send:SetEnabled(can);if can then v.edit:Enable()else v.edit:Disable();v.edit:ClearFocus()end
    local host=p.role=="host"
    At(v.pin,f,12,h-38,64,28);At(v.announce,f,82,h-38,90,28);At(v.mode,f,178,h-38,132,28);At(v.retry,f,w-82,h-38,70,28);At(v.discard,f,w-158,h-38,70,28)
    for _,b in ipairs({v.pin,v.announce,v.mode})do b:SetShown(host);b:SetEnabled(can)end
    v.mode.label:SetText(p.mode and "Open chat" or "Announce only")
    v.retry:SetShown(p.pending~=nil and p.pending.status=="failed");v.retry:SetEnabled(p.online)
    v.discard:SetShown(p.pending~=nil and p.pending.status=="failed")
    f:Show()
end
local refreshing
function U.Refresh()
    if refreshing then return end;refreshing=true
    for _,v in pairs(views)do if v.frame:IsShown() then
        local p=Model(v).Snapshot()
        if not p then v.frame:Hide()else Paint(v,p,v.frame:GetWidth(),v.frame:GetHeight())end
    end end
    refreshing=nil
end
function U.ShowFull(parent,w,h)
    if not views.full then views.full=New(parent,false)end
    local v=views.full;local p=Model(v).Snapshot();h=math.max(370,h-8)
    At(v.frame,parent,0,0,w,h)
    if p then Paint(v,p,w,h)else v.frame:Hide()end
    return h
end
function U.HideFull()if views.full then views.full.frame:Hide()end end
function U.ToggleFloating(simulated)
    if simulated and not simulation then return end
    if not views.float then views.float=New(UIParent,true)end
    local v=views.float
    if v.frame:IsShown() and v.simulated==(simulated==true) then v.frame:Hide();return end
    v.simulated=simulated==true
    local p=Model(v).Snapshot()
    if p then Paint(v,p,v.frame:GetWidth(),v.frame:GetHeight())else v.frame:Hide()end
end
function U.ShowRehearsal(parent,w,h,resolver)
    if not simulation then simulation=ns.TournamentLobby.Rehearsal(resolver)end
    if not views.rehearsal then views.rehearsal=New(parent,false);views.rehearsal.simulated=true end
    local v=views.rehearsal
    h=math.max(420,h-8);At(v.frame,parent,0,0,w,h)
    local p=simulation.Snapshot()
    if p then Paint(v,p,w,h)else v.frame:Hide()end
    return h
end
function U.HideRehearsal()if views.rehearsal then views.rehearsal.frame:Hide()end end
function U.EndRehearsal()
    U.HideRehearsal()
    if views.float and views.float.simulated then views.float.frame:Hide();views.float.simulated=false end
    simulation=nil
end
