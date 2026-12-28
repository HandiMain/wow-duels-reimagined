local _,ns=...
local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Fmt(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local U={};ns.TournamentLobbyUI=U
local S,C=ns.Style,ns.Style.color
local views={};local refreshing
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\TournamentOverviewArt.png"
local crops={crest={0,112,151,125},swords={320,112,59,52},calendar={576,112,39,40},check={480,112,43,40},flag={656,112,82,110},banner={0,0,456,100},trophy={160,112,154,128},info={576,160,37,35}}
local green={.65,.88,.36,1}
local function At(f,p,x,y,w,h)f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))end
local function Text(p,size,color)local t=S.Text(p,"",size,color);t:SetJustifyH("LEFT");t:SetJustifyV("TOP");t:SetWordWrap(true);return t end
local function Label(t,p,x,y,w,h,value,color)
    At(t,p,x,y,w,h);t:SetText(value or "");if color then t:SetTextColor(unpack(color))end
end
local function Art(p,key,layer)
    local t=p:CreateTexture(nil,layer or "ARTWORK");local r=crops[key]
    t:SetTexture(ART);t:SetTexCoord(r[1]/1024,(r[1]+r[3])/1024,r[2]/512,(r[2]+r[4])/512)
    if ns.Chrome then ns.Chrome.Sharp(t)end
    return t
end
local function Panel(p,color,edge,name)
    local f=CreateFrame("Frame",name,p)
    S.Skin(f,color or C.body,{corner=9,edge=edge or C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    return f
end
local function Button(p,label,fn,primary)
    local b=S.Action(p,Tr(label),"footer",{plate=primary and "hall" or "dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false,fontSize=14,minimumFont=11,refitOnText=true})
    b:SetScript("OnClick",fn);return b
end
local function Model(v)return ns.TournamentLobby.Live()end
local function CanInput(p)
    local readable,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    return p and p.online and readable and combat==false
end
local function Send(v,kind,retry)
    if not CanInput(Model(v) and Model(v).Snapshot())then return false,"Chat unavailable." end
    return ns.TournamentLobby.Send(kind,retry)
end
local function OpenMap(v)
    local model=Model(v);if not model then return end
    if v.floating then v.frame:Hide()end
    ns.TournamentMeetingMap.View(function()local p=model.Snapshot();return p and p.meeting end)
end
local function OpenMatch(v)
    ns.Navigation.SelectKey("tournaments","my-tournament")
end
local function CheckIn(v)
    ns.TournamentSession.Command("checkin")
end
local function Scroll(p)
    local scroll=CreateFrame("ScrollFrame",nil,p);scroll:EnableMouseWheel(true)
    local content=CreateFrame("Frame",nil,scroll);content:SetSize(300,100);scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel",function(self,d)self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*44)))end)
    return scroll,content
end
local function Card(p,key)
    local c=Panel(p,C.nav);c.icon=Art(c,key);c.title=Text(c,15,C.pale);c.detail=Text(c,12,C.text)
    return c
end
local function CardLayout(c,p,x,y,w,h,title,detail)
    At(c,p,x,y,w,h);At(c.icon,c,10,9,30,30)
    Label(c.title,c,48,8,w-58,22,title)
    Label(c.detail,c,48,29,w-58,h-31,detail)
end
local function New(parent,floating)
    local f=Panel(parent,C.window,nil,floating and "DuelsReimaginedTournamentChat" or nil);f:Hide()
    if floating then
        S.Plate(f,"shellCopper",{corner=22,layer="ARTWORK",sublevel=1})
    end
    local v={frame=f,rows={},people={},floating=floating}
    v.head=CreateFrame("Frame",nil,f);S.LitBand(v.head,C.header,{brightness=.12,edge=C.shellEdge})
    v.logo=Art(v.head,"swords")
    v.title=Text(v.head,20,C.pale);v.status=Text(v.head,12,C.muted)
    v.info=Panel(f);v.crest=Art(v.info,"crest");v.eventName=Text(v.info,18,C.pale);v.eventName:SetJustifyH("CENTER")
    v.infoText=Text(v.info,13,C.text)
    v.banner=Art(v.info,"banner");v.banner:SetAlpha(.7)
    v.chat=Panel(f);v.roster=Panel(f);v.rosterTitle=Text(v.roster,16,C.pale)
    v.rosterNote=Text(v.roster,11,C.muted)
    v.rosterScroll,v.rosterContent=Scroll(v.roster)
    v.pinned=Card(v.chat,"flag");v.pinnedArt=Art(v.pinned,"banner","BACKGROUND");v.pinnedArt:SetAlpha(.24)
    v.meeting=Card(v.chat,"info");v.event=Card(v.chat,"check")
    v.scroll,v.content=Scroll(v.chat)
    v.empty=Text(v.content,15,C.muted);v.empty:SetJustifyH("CENTER")
    v.note=Text(v.chat,12,C.muted)
    v.edit=CreateFrame("EditBox",nil,v.chat);v.edit:SetAutoFocus(false);v.edit:SetMaxBytes(180)
    S.BindFont(v.edit,14)
    v.edit:SetTextColor(unpack(C.text));v.edit:SetTextInsets(10,8,0,0);S.Skin(v.edit,C.nav,{corner=5,edge=C.goldDim,shine=.06,shade=.10})
    v.placeholder=Text(v.chat,13,C.muted);v.placeholder:SetJustifyV("MIDDLE")
    v.edit:SetScript("OnTextChanged",function(self,user)
        local m=Model(v);if user and m then m.Draft(self:GetText())end
        v.placeholder:SetShown(self:GetText()=="" and not self:HasFocus())
    end)
    v.edit:SetScript("OnEditFocusGained",function(self)
        local p=Model(v).Snapshot()
        if p and self:GetText()~=p.draft then self:SetText(p.draft) end
        v.placeholder:Hide()
    end)
    v.edit:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    v.edit:SetScript("OnHide",function(self)self:ClearFocus()end)
    v.edit:SetScript("OnEditFocusLost",function()U.Refresh()end)
    local function Submit(kind,retry)
        local ok,why=Send(v,kind,retry)
        if ok then v.edit:ClearFocus()end
        U.Refresh()
        if not ok then v.note:SetText(Tr(why or "Unavailable.")) end
    end
    v.edit:SetScript("OnEnterPressed",function()Submit("N")end)
    v.send=Button(v.chat,"Send",function()Submit("N")end,true)
    v.pin=Button(v.chat,"Pin",function()Submit("P")end)
    v.announce=Button(v.chat,"Announce",function()Submit("A")end)
    v.mode=Button(v.chat,"Announce only",function()Submit("C")end)
    v.retry=Button(v.chat,"Retry",function()Submit(nil,true)end)
    v.discard=Button(v.chat,"Discard",function()local m=Model(v);if m then m.Discard()end end)
    v.map=Button(v.meeting,"Show on Map",function()OpenMap(v)end)
    v.check=Button(v.event,"Check In",function()CheckIn(v)end,true)
    v.match=Button(v.event,"View Match",function()OpenMatch(v)end,true)
    v.latest=Button(v.chat,"Latest",function()local m=Model(v);if m then m.Read()end;v.scroll:SetVerticalScroll(v.scroll:GetVerticalScrollRange());U.Refresh()end)
    v.clear=Button(v.chat,"Clear reply",function()local m=Model(v);if m then m.Reply(nil)end end)
    v.toggle=Button(v.head,floating and "-" or "Float",function()
        if floating then v.minimized=not v.minimized
            if v.minimized then v.expandedH=f:GetHeight();f:SetHeight(65)else f:SetHeight(v.expandedH or 490)end
            U.Refresh()
        else U.ToggleFloating()end
    end)
    v.close=Button(v.head,floating and "X" or "Clear reply",function()
        if floating then f:Hide()else local m=Model(v);if m then m.Reply(nil)end end
    end)
    if floating then
        f:SetFrameStrata("DIALOG");f:SetToplevel(true);f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true)
        v.head:EnableMouse(true);v.head:RegisterForDrag("LeftButton")
        v.head:SetScript("OnDragStart",function()local ok,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown);if ok and combat==false then f:StartMoving()end end)
        v.head:SetScript("OnDragStop",function()f:StopMovingOrSizing()end)
        v.head:HookScript("OnHide",function()f:StopMovingOrSizing()end)
        f:SetPoint("CENTER",UIParent,"CENTER",0,0);f:SetSize(720,520)
        f:SetResizable(true)
        if f.SetResizeBounds then f:SetResizeBounds(470,480,1080,800)
        elseif f.SetMinResize and f.SetMaxResize then f:SetMinResize(470,480);f:SetMaxResize(1080,800)end
        v.grip=CreateFrame("Button",nil,f);v.grip:SetSize(17,17);v.grip:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-3,3)
        v.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        v.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        v.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        v.grip:SetScript("OnMouseDown",function(_,b)if b=="LeftButton" and not v.minimized and CanInput({online=true}) then f:StartSizing("BOTTOMRIGHT")end end)
        v.grip:SetScript("OnMouseUp",function()f:StopMovingOrSizing()end)
        f:HookScript("OnSizeChanged",function()if f:IsShown()then U.Refresh()end end)
        f:RegisterEvent("PLAYER_REGEN_DISABLED");f:RegisterEvent("PLAYER_REGEN_ENABLED")
        f:SetScript("OnEvent",function()v.edit:ClearFocus();U.Refresh()end)
        if UISpecialFrames then table.insert(UISpecialFrames,"DuelsReimaginedTournamentChat")end
    end
    return v
end
-- Shared deterministic responsive columns. No fixed widths tied to the
-- test overlay. Compact chat keeps all input controls visible.
function U.Columns(w,floating)
    local left=not floating and w>=960 and math.min(200,math.floor(w*.20)) or 0
    local right=w>=640 and math.min(226,math.floor(w*.28)) or 0
    return left,right,w-24-left-right-(left>0 and 8 or 0)-(right>0 and 8 or 0)
end
local function Member(p,name)
    for _,m in pairs(p.members or {})do if m.name==name then return m end end
end
local function Class(p,name)
    local m=Member(p,name)
    local observed=p.identities and p.identities[name]
    return m and m.class or observed and observed.class
end
function U.NameColor(p,name)
    local class=Class(p,name)
    local c=type(class)=="string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c and type(c.r)=="number" and type(c.g)=="number" and type(c.b)=="number" then return {c.r,c.g,c.b,1}end
    return C.text
end
local function EscapeColor(c)
    return string.format("|cff%02x%02x%02x",math.floor(c[1]*255+.5),math.floor(c[2]*255+.5),math.floor(c[3]*255+.5))
end
local function SafeName(name)return tostring(name or ""):gsub("|","||")end
function U.NameLabel(p,name,kind)
    local m=Member(p,name)
    local tag=(m and m.host and ("  "..Tr("HOST")) or "")..(kind=="P" and ("  "..Tr("PINNED")) or kind=="A" and ("  "..Tr("ANNOUNCEMENT")) or "")
    if p.mute and p.mute[name] then tag=tag.."  "..Tr("Muted") end
    return EscapeColor(U.NameColor(p,name)).."["..SafeName(name).."]|r"..(tag~="" and EscapeColor(C.gold)..tag.."|r" or "")
end
local function ClassIcon(t,p,name)
    local class=Class(p,name)
    local uv=type(class)=="string" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if uv then t:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes");t:SetTexCoord(unpack(uv))
    else local c=crops.swords;t:SetTexture(ART);t:SetTexCoord(c[1]/1024,(c[1]+c[3])/1024,c[2]/512,(c[2]+c[4])/512)end
end
local function Inspect(v,name)
    local model=Model(v);local p=model and model.Snapshot()
    local m=p and Member(p,name)
    if not m or not m.guid or not ns.CompetitiveUI or not ns.CompetitiveUI.OpenTournamentPlayerCard then return end
    if v.floating then v.frame:Hide()end
    ns.CompetitiveUI.OpenTournamentPlayerCard(m,p.title,"TOURNAMENT")
end
local function NameButton(p)
    local b=CreateFrame("Button",nil,p);b.label=Text(b,14,C.text)
    b.label:SetAllPoints(b);b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    return b
end
local function BindName(b,v,name)
    b:SetScript("OnClick",function(_,button)
        local m=Model(v);if not m then return end
        if button=="RightButton" then m.Mute(name)else Inspect(v,name)end
    end)
end
local function PaintRoster(v,p,w,h)
    local f=v.roster
    Label(v.rosterTitle,f,12,10,w-24,24,Fmt("Participants - %d/%d",p.count,p.capacity))
    Label(v.rosterNote,f,12,38,w-24,30,Tr(p.rosterComplete and "Organizer & registered players" or "Partial roster - awaiting snapshot"))
    At(v.rosterScroll,f,8,72,w-16,h-80)
    local rows={};for _,m in pairs(p.members)do rows[#rows+1]=m end
    table.sort(rows,function(a,b)if a.host~=b.host then return a.host==true end;return a.name<b.name end)
    for i,m in ipairs(rows)do
        local r=v.people[i]
        if not r then r=Panel(v.rosterContent,C.nav,C.border);r.icon=r:CreateTexture(nil,"ARTWORK");r.name=NameButton(r);r.state=Text(r,11,C.muted);v.people[i]=r end
        At(r,v.rosterContent,0,(i-1)*49,w-22,45)
        At(r.icon,r,7,9,26,26)
        ClassIcon(r.icon,p,m.name)
        At(r.name,r,40,5,w-48,18);r.name.label:SetText(U.NameLabel(p,m.name));BindName(r.name,v,m.name)
        local state=m.host and "Organizer" or m.checkedIn and "Checked in" or "Registered"
        state=m.online==false and Fmt("%s - Offline",Tr(state)) or Tr(state)
        Label(r.state,r,40,23,w-68,17,state,m.online~=false and m.checkedIn and green or C.muted)
        r:Show()
    end
    for i=#rows+1,#v.people do v.people[i]:Hide()end
    v.rosterContent:SetSize(math.max(1,w-22),math.max(1,#rows*49))
end
local function PaintMessages(v,p,w,h)
    local y=0
    local bottom=v.scroll:GetVerticalScrollRange()-v.scroll:GetVerticalScroll()<8
    for i,m in ipairs(p.messages)do
        local r=v.rows[i]
        if not r then
            r=CreateFrame("Button",nil,v.content);S.Skin(r,C.nav,{corner=5,edge=C.border,shine=.04,shade=.10,rim=.45})
            r.name=NameButton(r);r.icon=r:CreateTexture(nil,"ARTWORK");r.time=Text(r,11,C.muted);r.body=Text(r,14,C.text);r.quote=Text(r,12,C.muted);r.unread=Text(r,12,C.gold)
            r.unreadLeft=r:CreateTexture(nil,"ARTWORK");r.unreadRight=r:CreateTexture(nil,"ARTWORK")
            for _,line in ipairs({r.unreadLeft,r.unreadRight})do line:SetColorTexture(C.gold[1],C.gold[2],C.gold[3],.65)end
            r.unread:SetJustifyH("CENTER")
            r:RegisterForClicks("LeftButtonUp","RightButtonUp");v.rows[i]=r
        end
        local new=m.id==p.firstUnread
        local offset=new and 23 or 0
        local header=U.NameLabel(p,m.name,m.kind)
        local quoted=""
        if m.reply~="-" then for _,q in ipairs(p.messages)do if q.id==m.reply then quoted=Fmt("Reply to %s: %s",U.NameLabel(p,q.name),q.text);break end end end
        local textW=math.max(60,w-24)
        local function Measure(t,value)
            t:SetWidth(textW);t:SetHeight(0);t:SetText(value)
            local ok,n=ns.RuntimeSafety.ReadFive(t.GetStringHeight,t)
            return ok and type(n)=="number" and n>0 and n or 18
        end
        local qh=quoted~="" and math.max(18,Measure(r.quote,quoted))+4 or 0
        local bh=math.max(18,Measure(r.body,m.text))
        local rh=offset+27+qh+bh+8
        At(r,v.content,0,y,w,rh)
        Label(r.unread,r,(w-128)/2,4,128,19,Tr("NEW MESSAGES"));r.unread:SetShown(new)
        local lineW=math.max(1,(w-150)/2)
        At(r.unreadLeft,r,10,13,lineW,1);At(r.unreadRight,r,w-10-lineW,13,lineW,1)
        r.unreadLeft:SetShown(new);r.unreadRight:SetShown(new)
        At(r.icon,r,10,6+offset,18,18);ClassIcon(r.icon,p,m.name)
        At(r.name,r,34,7+offset,w-110,20);r.name.label:SetText(header);BindName(r.name,v,m.name)
        Label(r.time,r,w-62,8+offset,56,19,type(m.time)=="number" and date("%H:%M",m.time) or "")
        Label(r.quote,r,14,27+offset,textW,qh,quoted);r.quote:SetShown(qh>0)
        Label(r.body,r,10,27+offset+qh,textW,bh+2,m.text)
        r:SetScript("OnClick",function(_,button)local model=Model(v);if not model then return end
            if button=="RightButton" then model.Mute(m.name)else model.Reply(m.id)end
        end)
        r:Show();y=y+rh+5
    end
    for i=#p.messages+1,#v.rows do v.rows[i]:Hide()end
    Label(v.empty,v.content,10,20,w-20,65,Tr("No messages yet.\nStart the conversation with your tournament."))
    v.empty:SetShown(#p.messages==0)
    v.content:SetSize(math.max(1,w),math.max(1,y,h))
    if bottom then v.scroll:SetVerticalScroll(v.scroll:GetVerticalScrollRange())else v.scroll:SetVerticalScroll(math.min(v.scroll:GetVerticalScroll(),v.scroll:GetVerticalScrollRange()))end
end
-- WoW reuses these frames. Hiding them alone keeps text and click closures alive.
local function ClearRoom(v)
    v.roomID=nil
    v.edit:SetText("");v.edit:ClearFocus()
    for _,t in ipairs({v.note,v.title,v.eventName,v.infoText,v.pinned.detail,v.meeting.detail,v.event.detail}) do t:SetText("") end
    for _,r in ipairs(v.rows) do
        r.body:SetText("");r.quote:SetText("");r.name.label:SetText("")
        r:SetScript("OnClick",nil);r.name:SetScript("OnClick",nil);r:Hide()
    end
    for _,r in ipairs(v.people) do
        r.name.label:SetText("");r.name:SetScript("OnClick",nil);r:Hide()
    end
    v.scroll:SetVerticalScroll(0)
end
local function Paint(v,p,w,h)
    if v.roomID and v.roomID~=p.event then ClearRoom(v) end
    v.roomID=p.event
    local f=v.frame;local left,right,cw=U.Columns(w,v.floating)
    At(v.head,f,5,5,w-10,59);At(v.logo,v.head,9,11,38,34)
    Label(v.title,v.head,57,6,w-225,25,p.title)
    local status=not p.online and "Read-only - communication unavailable" or p.mode and "Announcements only." or "Tournament chat"
    Label(v.status,v.head,57,33,w-225,19,Tr(status),p.online and green or C.muted)
    At(v.toggle,v.head,w-154,14,68,29);At(v.close,v.head,w-80,14,61,29)
    v.toggle.label:SetText(v.floating and (v.minimized and "+" or "-") or Tr("Float"))
    if v.minimized then
        v.info:Hide();v.chat:Hide();v.roster:Hide();if v.grip then v.grip:Hide()end;f:Show();return
    end
    if v.grip then v.grip:Show()end
    local x=12;local ph=h-80
    v.info:SetShown(left>0)
    if left>0 then
        At(v.info,f,x,68,left,ph);At(v.crest,v.info,(left-90)/2,14,90,75)
        Label(v.eventName,v.info,10,99,left-20,53,p.title)
        local dateText=type(p.startAt)=="number" and ((ns.Localization and ns.Localization.Date and ns.Localization.Date("%b %d - %H:%M",p.startAt)) or date("%b %d - %H:%M",p.startAt)) or Tr("Schedule unavailable")
        Label(v.infoText,v.info,13,157,left-26,130,Tr("1v1 - Single elimination").."\n"..(p.bestOf and Fmt("Best of %d",p.bestOf).."\n" or "")..Fmt("%d/%d registered",p.count,p.capacity).."\n"..dateText.."\n"..(p.location or Tr("Meeting point unavailable")))
        At(v.banner,v.info,8,math.max(292,ph-83),left-16,72);v.banner:SetShown(ph>=380)
        x=x+left+8
    end
    At(v.chat,f,x,68,cw,ph);v.chat:Show()
    v.roster:SetShown(right>0)
    if right>0 then At(v.roster,f,x+cw+8,68,right,ph);PaintRoster(v,p,right,ph)end
    local chat=v.chat;local iw=cw-16
    CardLayout(v.pinned,chat,8,8,iw,56,Tr(p.pinned and "PINNED ANNOUNCEMENT" or "TOURNAMENT LOBBY"),p.pinned and p.pinned.text or Tr("Organizer and confirmed participants only."))
    At(v.pinnedArt,v.pinned,math.max(48,iw-180),3,170,50)
    -- Current actionable tournament state, not fictional system history.
    local y=70
    if p.meeting then
        CardLayout(v.meeting,chat,8,y,iw,51,Tr("Tournament meeting zone"),ns.TournamentState.MeetingText(p.meeting,true) or Tr("Published meeting point"))
        At(v.meeting.detail,v.meeting,48,29,iw-181,19);At(v.map,v.meeting,iw-124,12,115,27);v.meeting:Show();y=y+57
    else v.meeting:Hide()end
    local action=p.checkin or p.match or p.finalized
    v.event:SetShown(not not action)
    if action then
        CardLayout(v.event,chat,8,y,iw,52,Tr(p.finalized and "Tournament complete" or p.checkin and "Check-in is now open" or "Your match is ready"),p.finalized and Tr("Confirmed tournament result") or p.checkin and Tr("Confirm your participation") or Fmt("Opponent: %s",tostring(p.match)))
        At(v.event.detail,v.event,48,29,iw-181,19)
        At(v.check,v.event,iw-124,12,115,27);At(v.match,v.event,iw-124,12,115,27)
        v.check:SetShown(p.checkin==true and not p.finalized);v.match:SetShown(p.match~=nil and not p.checkin and not p.finalized)
        v.check:SetEnabled(CanInput(p)==true);v.match:SetEnabled(true);y=y+58
    end
    local footer=106;local chatH=math.max(38,ph-y-footer)
    At(v.scroll,chat,8,y,iw,chatH);PaintMessages(v,p,math.max(1,iw-10),chatH)
    At(v.latest,chat,iw-68,ph-101,76,23);v.latest.label:SetText(p.unread>0 and Fmt("%d new",p.unread) or Tr("Latest"))
    local replyHint
    if p.reply then for _,m in ipairs(p.messages)do if m.id==p.reply then replyHint=Fmt("Replying to %s",U.NameLabel(p,m.name));break end end end
    local pending=p.pending and p.pending.status
    local hint=pending=="failed" and "Unconfirmed. Retry or discard." or pending=="queued" and "Queued" or pending and "Waiting for organizer"
    Label(v.note,chat,9,ph-101,iw-85,24,hint and Tr(hint) or replyHint or Tr("Name: profile / Message: reply / Right-click: mute."))
    At(v.edit,chat,8,ph-73,iw-79,31);At(v.send,chat,iw-65,ph-73,72,31)
    At(v.placeholder,chat,18,ph-72,iw-100,29);v.placeholder:SetText(Tr("Type a message to the tournament..."))
    if not v.edit:HasFocus() and v.edit:GetText()~=p.draft then v.edit:SetText(p.draft)end
    v.placeholder:SetShown(v.edit:GetText()=="" and not v.edit:HasFocus())
    local can=CanInput(p)==true and (p.role=="host" or not p.mode) and not p.pending
    v.send:SetEnabled(can==true)
    if can then v.edit:Enable()else v.edit:Disable();v.edit:ClearFocus()end
    local host=p.role=="host"
    At(v.pin,chat,8,ph-36,53,28);At(v.announce,chat,65,ph-36,79,28);At(v.mode,chat,148,ph-36,111,28)
    for _,b in ipairs({v.pin,v.announce,v.mode})do b:SetShown(host);b:SetEnabled(can==true)end
    v.mode.label:SetText(Tr(p.mode and "Open chat" or "Announce only"))
    At(v.clear,chat,8,ph-36,95,28);v.clear:SetShown(not host and p.reply~=nil and not p.pending)
    At(v.retry,chat,8,ph-36,65,28);At(v.discard,chat,79,ph-36,70,28)
    local failed=p.pending~=nil and p.pending.status=="failed"
    v.retry:SetShown(failed);v.retry:SetEnabled(CanInput(p)==true and not p.mode);v.discard:SetShown(failed)
    f:Show()
end
function U.IsChatVisible()
    for _,v in pairs(views) do
        if v.frame:IsShown() and not v.minimized and (not v.frame.IsVisible or v.frame:IsVisible()) then return true end
    end
    return false
end
local function PaintViews()
    if not next(views) then return end
    local p=ns.TournamentLobby.Live().Snapshot()
    for _,v in pairs(views)do
        if v.roomID and (not p or v.roomID~=p.event) then ClearRoom(v) end
        if not p then v.frame:Hide()
        elseif v.frame:IsShown() then Paint(v,p,v.frame:GetWidth(),v.frame:GetHeight()) end
    end
end
function U.Refresh()
    if refreshing then return end;refreshing=true
    local ok,err=pcall(PaintViews)
    refreshing=nil
    if not ok then error(err,0) end
end
function U.ShowFull(parent,w,h)
    if not views.full then views.full=New(parent,false)end
    local v=views.full;local p=Model(v).Snapshot();h=math.max(520,h-8)
    if p and (not v.frame:IsShown() or v.roomID~=p.event) then ns.TournamentLobby.CheckMode() end
    At(v.frame,parent,0,0,w,h);if p then Paint(v,p,w,h)else v.frame:Hide()end
    return h
end
function U.HideFull()if views.full then views.full.frame:Hide()end end
-- A map picker owns screen space while active. Keep chat history, but
-- yield the detached window rather than obscure the map again.
function U.HideFloating()if views.float then views.float.frame:Hide()end end
function U.ToggleFloating()
    if not views.float then views.float=New(UIParent,true)end
    local v=views.float
    -- Raise even if it is already visible. Never make Float behave as an
    -- invisible toggle while the main window is above it.
    v.minimized=false
    if v.frame:GetHeight()<100 then v.frame:SetHeight(v.expandedH or 520)end
    local p=Model(v).Snapshot()
    if p then
        ns.TournamentLobby.CheckMode()
        local main=ns.Window and ns.Window.frame
        v.frame:SetFrameStrata("DIALOG")
        if main then v.frame:SetFrameLevel(math.max(20,main:GetFrameLevel()+70))end
        Paint(v,p,v.frame:GetWidth(),v.frame:GetHeight())
        v.frame:Raise()
    else v.frame:Hide()end
end
