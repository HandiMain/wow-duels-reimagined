local _,ns=...
-- Six navigation shortcuts only. Native bindings and the existing dispatcher
-- own destinations; the wheel never binds keys or executes gameplay actions.
local W={};ns.ActionWheel=W
local S,Style,C=ns.RuntimeSafety,ns.Style,ns.Style.color
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local NAME="DuelsReimaginedActionWheel"
local AUDIT="Interface / Duelist Action Wheel"
local STEP=math.pi/3
local EDGE_HOLD=math.pi/60 -- three degrees; only an already highlighted slice
-- One catalogue for the live wheel, Studio and persisted-layout validation.
local groupOrder={"Competition","Personal","Tournaments","War Games","Studio","Interface","General"}
local actions={
    {id="HALL",label="Hall",glyph="hall",page="page:hall:overview",group="Competition"},
    {id="LEADERBOARD",label="Leaderboard",glyph="leaderboard",page="page:leaderboard:standings",group="Competition"},
    {id="HISTORY",label="Match History",glyph="matchhistory",page="page:matchhistory:history",group="Competition"},
    {id="REVIEW",label="Combat Review",glyph="review",page="page:review:combat-review",group="Competition"},
    {id="ACHIEVEMENTS",label="Achievements",glyph="achievements",page="page:achievements:achievements",group="Competition"},
    {id="LASTREVIEW",label="Review Last Duel",glyph="review",group="Competition"},
    {id="PROFILE",label="My Profile",group="Personal"},
    {id="CHALLENGES",label="Challenges",glyph="achievements",group="Personal",quick="challenges",provider="CompetitiveUI",method="OpenMyChallenges"},
    {id="TITLES",label="Titles",glyph="leaderboard",group="Personal",command="titles",provider="CompetitiveUI",method="OpenMyTitles"},
    {id="COLLECTIONS",label="Collections",glyph="book",group="Personal",command="collections",provider="CompetitiveUI",method="OpenMyCollections"},
    {id="TOURNAMENTS",label="Tournaments",glyph="tournaments",page="page:tournaments:overview",group="Tournaments"},
    {id="BROWSETOURNAMENTS",label="Browse Tournaments",glyph="tournaments",page="page:tournaments:browse",group="Tournaments"},
    {id="MYTOURNAMENT",label="My Tournament",glyph="tournaments",page="page:tournaments:my-tournament",group="Tournaments"},
    {id="BRACKETS",label="Brackets",glyph="tournaments",page="page:tournaments:brackets",group="Tournaments"},
    {id="HOSTTOURNAMENT",label="Host Tournament",glyph="tournaments",page="page:tournaments:host",group="Tournaments"},
    {id="MANAGETOURNAMENT",label="Manage Tournament",glyph="options",page="page:tournaments:manage",group="Tournaments"},
    {id="TOURNAMENTLOBBY",label="Tournament Lobby",glyph="community",page="page:tournaments:lobby",group="Tournaments"},
    {id="CHAMPIONS",label="Hall of Champions",glyph="leaderboard",page="page:tournaments:champions",group="Tournaments"},
    {id="WARGAMES",label="War Games",glyph="wargames",page="page:wargames:player",retail=true,group="War Games"},
    {id="WARGAMESHOST",label="Host / Spectate",glyph="wargames",page="page:wargames:host",retail=true,group="War Games"},
    {id="COUNTDOWNSTUDIO",label="Countdown",studioGlyph=8,page="studio:effect:countdown",group="Studio"},
    {id="SHOWDOWNSTUDIO",label="Showdown",studioGlyph=2,page="studio:effect:showdown",group="Studio"},
    {id="RESULTSTUDIO",label="Duel Result",studioGlyph=3,page="studio:effect:result",group="Studio"},
    {id="RANKEDSTUDIO",label="Ranked Confrontation",studioGlyph=0,page="studio:effect:ranked",group="Studio"},
    {id="NOTIFICATIONSTUDIO",label="Notifications",studioGlyph=6,page="studio:effect:notification",group="Studio"},
    {id="BOUNDARYSTUDIO",label="Boundary Assistant",studioGlyph=5,page="studio:effect:boundary",group="Studio"},
    {id="FLOWSTUDIO",label="Full Duel Flow",studioGlyph=7,page="studio:effect:flow",group="Studio"},
    {id="COLORSTUDIO",label="Effect colors",studioGlyph=5,page="studio:effect-colors",group="Studio"},
    {id="WHEELSTUDIO",label="Action Wheel",studioGlyph=5,page="studio:action-wheel",group="Studio"},
    {id="OPTIONS",label="Options",glyph="options",page="page:options:options",group="Interface"},
    {id="HUD",label="Show / Hide Duel Widget",glyph="options",provider="Settings",method="Set",group="Interface"},
    {id="EDIT",label="Edit Mode",glyph="options",page="footer:edit-mode",group="Interface"},
    {id="HANDBOOK",label="Handbook",glyph="book",group="General"},
    {id="COMMUNITY",label="Community",glyph="community",page="page:community:community",group="General"},
    {id="PATCHNOTES",label="Patch Notes",glyph="patchnotes",latest=true,group="General"},
    {id="STATUS",label="Addon Status",glyph="addonstatus",page="page:addonstatus:status",group="General"},
    {id="DIAGNOSTICS",label="Diagnostics",glyph="addonstatus",command="diagnostics",provider="DiagnosticsUI",method="Open",group="General"},
    {id="DISCORD",label="Discord",glyph="discord",page="footer:discord",group="General"},
}
local byID={}
for _,action in ipairs(actions)do byID[action.id]=action end
local defaults={"REVIEW","HISTORY","OPTIONS","TOURNAMENTS","HALL","PROFILE"}
local function Deferred(id)
    return ns.Client and ns.Client.CombatReviewEnabled==false and (id=="REVIEW" or id=="LASTREVIEW")
end
if Deferred("REVIEW") then defaults[1]="LEADERBOARD" end
function W.DefaultLayout()
    local out={}
    for i,id in ipairs(defaults)do out[i]=id end
    return out
end
function W.ValidateLayout(value,retail)
    if type(value)~="table" then return nil end
    local out,seen={},{}
    for i=1,6 do
        local id=value[i]
        local action=type(id)=="string" and byID[id]
        if not action or seen[id] or action.retail and not retail then return nil end
        out[i]=id;seen[id]=true
    end
    for i in pairs(value)do
        if type(i)~="number" or i%1~=0 or i<1 or i>6 then return nil end
    end
    -- Replace only postponed slots in the read-only projection; do not
    -- rewrite the saved layout unless the player explicitly edits it.
    for i,id in ipairs(out)do
        if Deferred(id) then
            for _,fallback in ipairs({"LEADERBOARD","ACHIEVEMENTS","HALL","HISTORY","PROFILE","OPTIONS","TOURNAMENTS","HANDBOOK","COMMUNITY"})do
                if not seen[fallback] then out[i]=fallback;seen[fallback]=true;break end
            end
        end
    end
    return out
end
function W.AssignLayout(value,index,id,retail)
    local out=W.ValidateLayout(value,retail)
    local action=type(id)=="string" and byID[id]
    if not out or type(index)~="number" or index%1~=0 or index<1 or index>6
        or not action or Deferred(id) or action.retail and not retail then return nil end
    local old=out[index]
    for i=1,6 do
        if i~=index and out[i]==id then out[i]=old;break end
    end
    out[index]=id
    return out
end
function W.IsDefaultLayout(value)
    if type(value)~="table" then return false end
    for i,id in ipairs(defaults)do if value[i]~=id then return false end end
    return true
end
local function Retail()return ns.Client.IsRetail and ns.Client.IsRetail()==true end
local function LayoutIDs()
    return W.ValidateLayout(ns.Settings and ns.Settings.GetActionWheelLayout and ns.Settings.GetActionWheelLayout(),Retail()) or W.DefaultLayout()
end
local function ResolveLayout()
    local slots={}
    for i,id in ipairs(LayoutIDs())do slots[i]=byID[id] end
    return slots
end
local slots={}
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Read(fn,...)return S.ReadFive(fn,...)end
local function Number(v)return S.Plain(v,nil,"number")~=nil and v==v and math.abs(v)<math.huge end
local function Angle(y,x)
    if math.atan2 then return math.atan2(y,x) end
    if x==0 then return y>=0 and math.pi/2 or -math.pi/2 end
    return math.atan(y/x)+(x<0 and (y>=0 and math.pi or -math.pi) or 0)
end
-- Normalized radius is half the art width. Center is cancel; corners and
-- empty space never select. Exact wedges follow the approved clockwise art.
function W.Pick(dx,dy,radius,previous)
    if not Number(dx) or not Number(dy) or not Number(radius) or radius<=0 then return nil end
    local x,y=dx/radius,dy/radius
    local r=x*x+y*y
    if r<.30*.30 then return 0 end
    if r>.934*.934 then return nil end
    local angle=Angle(-y,x)
    local index=math.floor((angle+STEP/2)/STEP)%6+1
    -- A small angular overlap stabilizes the live highlight, not the Studio
    -- hit test. Center/outside cancellation above always takes priority.
    if Number(previous) and previous%1==0 and previous>=1 and previous<=6 and previous~=index then
        local delta=(angle-(previous-1)*STEP+math.pi)%(2*math.pi)-math.pi
        if math.abs(delta)<=STEP/2+EDGE_HOLD then return previous end
    end
    return index
end
local function Visible(f)
    local ok,v=Read(f and f.IsVisible,f)
    return ok and v==true
end
local function Idle(snapshot)
    return type(snapshot)=="table" and snapshot.state=="idle" and not snapshot.active and not snapshot.challenge
end
local function Allowed(checkDuel)
    if not ns.Client.IsSupported() or not ns.QuickActions.Allowed() or not Visible(UIParent) then return false end
    if type(GetCurrentKeyBoardFocus)=="function" then
        local ok,focus=Read(GetCurrentKeyBoardFocus)
        if not ok or focus~=nil then return false end
    end
    if Visible(GameMenuFrame) or Visible(SettingsPanel) or Visible(InterfaceOptionsFrame) then return false end
    for i=1,4 do if Visible(_G["StaticPopup"..i]) then return false end end
    for _,name in ipairs(UISpecialFrames or {})do
        if name~=NAME and Visible(_G[name]) then return false end
    end
    if checkDuel then
        local ok,snapshot=Read(ns.DuelDetection.GetSnapshot)
        if not ok or not Idle(snapshot) then return false end
    end
    return true
end
local function Route(slot)
    if slot.latest then
        local latest=ns.PatchNotesData and ns.PatchNotesData[1]
        return latest and "page:patchnotes:"..latest.key
    end
    return slot.page
end
local function Available(slot)
    if not slot or Deferred(slot.id) or slot.retail and not Retail() then return false end
    if slot.id=="LASTREVIEW" then
        local ok,row=Read(ns.QuickActions.GetLatestReview)
        return ok and type(row)=="table"
    end
    local route=Route(slot)
    if route then
        local e=ns.Search and ns.Search.entries[route]
        if not e then return false end
        if not e.available then return true end
        local ok,v=Read(e.available);return ok and v==true
    end
    if slot.provider then
        return (slot.id~="CHALLENGES" or ns.ChallengesUI~=nil)
            and ns[slot.provider]~=nil and type(ns[slot.provider][slot.method])=="function"
    end
    if slot.id=="HANDBOOK" then return ns.Handbook and type(ns.Handbook.Open)=="function" end
    return slot.id=="PROFILE" and ns.CompetitiveUI and type(ns.CompetitiveUI.OpenMyProfile)=="function"
end
-- Only catalogue IDs can resolve extra destinations. The command owner
-- still owns window opening, action execution and focus/combat gates.
function W.GetDispatch(id)
    local slot=type(id)=="string" and byID[id]
    if not slot or not Available(slot) then return nil end
    if slot.id=="LASTREVIEW" then return "review" end
    if slot.quick then return "quick",slot.quick end
    if slot.command then return "command",slot.command end
    local route=Route(slot)
    if route then return "route",route end
end
local function Highlight(texture,i)
    texture:SetShown(i~=nil and i>0)
    if i and i>0 then
        local x,y=(i-1)%4,math.floor((i-1)/4)
        texture:SetTexCoord(x/4,(x+1)/4,y/2,(y+1)/2)
    end
end
local frame,catcher,selection,buttons,cancel,artOK,dispatch,unsubscribe
local chosen,pressed,checkElapsed,originX,originY
local function Paint(i)
    if i and i>0 and not buttons[i]:IsEnabled() then i=nil end
    if chosen==i then return end
    chosen=i
    local selected=i and i>0 and slots[i]
    Highlight(selection,selected and i or nil)
    cancel.label:SetText(L(selected and selected.label or "Cancel"))
    cancel.keyLabel:SetText(L(selected and "Release" or "Esc"))
end
local function CursorOn(surface,pressX,pressY,previous)
    local ok,x,y=Read(GetCursorPosition)
    local sc,scale=Read(surface.GetEffectiveScale,surface)
    local ct,cx,cy=Read(surface.GetCenter,surface)
    if not ok or not sc or not ct or not Number(x) or not Number(y) or not Number(scale) or scale<=0 or not Number(cx) or not Number(cy) then return nil end
    local radius=surface:GetWidth()/2
    -- Screen-edge clamping can place the original cursor over a slice.
    -- Require a deliberate gesture from the original press position too.
    if pressX and pressY then
        local dx,dy=(x-pressX)/scale,(y-pressY)/scale
        if dx*dx+dy*dy<(.30*radius)^2 then return 0 end
    end
    return W.Pick(x/scale-cx,y/scale-cy,radius,previous)
end
local function ControllerOwnsSelection()
    local controller=ns.Controller
    if not controller then return false end
    if controller.IsActive() then return true end
    -- ConsolePort owns its own interface cursor, not Controller's native host.
    -- Only a confirmed gamepad input mode suppresses mouse release selection.
    if controller.Provider and controller.Provider()=="CONSOLEPORT" then
        local ok,using=Read(IsUsingGamepad)
        return ok and using==true
    end
    return false
end
local function Cursor()
    if ControllerOwnsSelection() then return nil end
    local previous=chosen and chosen>0 and buttons[chosen]:IsEnabled() and chosen or nil
    return CursorOn(frame,originX,originY,previous)
end
local function ObserveWheel(key)
    local E=ns.DeveloperEvidence
    if E and E.Observe then pcall(E.Observe,key) end
end
local function Activate(i)
    if not frame:IsShown() then return end
    local call=dispatch
    local slot=slots[i]
    local allowed=slot and Allowed(true) and Available(slot)
    frame:Hide()
    if allowed and call then ObserveWheel("wheel_dispatched");call(slot.id)
    else ObserveWheel("wheel_refused") end
end
local function Update(_,elapsed)
    checkElapsed=checkElapsed+elapsed
    if checkElapsed>=.12 then
        checkElapsed=0
        if not Allowed(false) then frame:Hide();return end
        for i,slot in ipairs(slots)do
            -- Do not repeatedly copy full recordings while the wheel is held.
            if slot.id~="LASTREVIEW" then buttons[i]:SetEnabled(Available(slot)==true);buttons[i]:SetAlpha(buttons[i]:IsEnabled() and 1 or .42) end
        end
    end
    -- Native/controller cursor owns focus. Mouse projection is used only
    -- while this modal is visible; no hidden update, ticker or input hook.
    Paint(Cursor())
end
local function LayoutFace(surface,size)
    local buttons,cancel=surface.wheelButtons,surface.wheelCancel
    surface:SetSize(size,size)
    for i,b in ipairs(buttons)do
        local a=-(i-1)*STEP
        b:ClearAllPoints();b:SetSize(size*.23,size*.20)
        b:SetPoint("CENTER",surface,"CENTER",math.cos(a)*size*.32,math.sin(a)*size*.32)
        b.icon:SetSize(size*.105*b.aspect,size*.105);b.icon:SetPoint("TOP",b,"TOP",0,-1)
        b.label:SetSize(size*.23,size*.087);b.label:SetPoint("BOTTOM",b,"BOTTOM",0,1)
        Style.ConstrainText(b.label,size*.23,size*.087,10,true)
    end
    cancel:SetSize(size*.23,size*.14)
    cancel.label:SetSize(size*.23,size*.075);cancel.label:SetPoint("TOP",cancel,"TOP",0,-2)
    cancel.keyLabel:SetSize(size*.16,size*.05);cancel.keyLabel:SetPoint("BOTTOM",cancel,"BOTTOM",0,2)
    Style.ConstrainText(cancel.label,size*.23,size*.075,10,true)
    Style.ConstrainText(cancel.keyLabel,size*.16,size*.05,8,false)
end
local function Layout()
    local size=math.min(440,UIParent:GetWidth()*.82,UIParent:GetHeight()*.74)
    if size<180 then return false end
    LayoutFace(frame,size);return true
end
-- Anchor once per press, in UIParent coordinates, with a small edge gutter.
local function PlaceAtCursor()
    local ok,x,y=Read(GetCursorPosition)
    local sc,scale=Read(UIParent.GetEffectiveScale,UIParent)
    local lc,left=Read(UIParent.GetLeft,UIParent)
    local bc,bottom=Read(UIParent.GetBottom,UIParent)
    if not ok or not sc or not lc or not bc or not Number(x) or not Number(y) or not Number(scale) or scale<=0 or not Number(left) or not Number(bottom) then return false end
    local half=frame:GetWidth()/2+4
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    if width<2*half or height<2*half then return false end
    local px=math.max(half,math.min(width-half,x/scale-left))
    local py=math.max(half,math.min(height-half,y/scale-bottom))
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,"BOTTOMLEFT",px,py)
    originX,originY=x,y
    return true
end
local function Text(parent,label,size)
    local t=Style.Text(parent,L(label),size,C.pale,true)
    if ns.Localization then ns.Localization.Bind(t,label) end
    t:SetJustifyH("CENTER");return t
end
local function Icon(texture,slot)
    texture:SetTexCoord(0,1,0,1)
    if slot.id=="PROFILE" then
        texture:SetTexture(MEDIA.."DuelistWheelProfile.png");ns.Chrome.Sharp(texture);return 1
    end
    if slot.studioGlyph~=nil then Style.ApplyStudioGlyph(texture,slot.studioGlyph);return 1 end
    local ok,aspect=Style.RecordsPageGlyph(texture,slot.glyph)
    if not ok then texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark");return 1 end
    return math.min(1.25,aspect or 1)
end
local function RefreshFace(surface,layout,studio)
    for i,b in ipairs(surface.wheelButtons)do
        local slot=layout[i]
        if b.wheelAction~=slot then
            b.wheelAction=slot;b.aspect=Icon(b.icon,slot);b.label:SetText(L(slot.label))
        end
        b:SetEnabled(studio or Available(slot)==true)
        b:SetAlpha(b:IsEnabled() and 1 or .42)
    end
end
local function BuildFace(surface,onSelect,onCancel,studio)
    local plate=surface:CreateTexture(nil,"BACKGROUND");plate:SetAllPoints(surface)
    local ok=plate:SetTexture(MEDIA.."DuelistWheel.png")~=false
    local highlight=surface:CreateTexture(nil,"ARTWORK");highlight:SetAllPoints(surface)
    ok=highlight:SetTexture(MEDIA.."DuelistWheelSelection.png")~=false and ok;highlight:Hide()
    ns.Chrome.Sharp(plate);ns.Chrome.Sharp(highlight)
    local items={}
    for i=1,6 do
        local index=i
        local b=CreateFrame("Button",nil,surface);items[i]=b;b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.icon=b:CreateTexture(nil,"ARTWORK");b.aspect=1
        b.label=Text(b,"",18)
        b:SetScript("OnClick",function(_,mouse)if mouse=="RightButton" then onCancel() else onSelect(index) end end)
        ns.Tooltips.Bind(b,function()
            local spec=b.wheelAction
            if spec then return {title=L(spec.label),detail=studio and L("Click to change this action.") or not Available(spec) and L("This page is unavailable right now.") or nil}end
        end,true)
    end
    local center=CreateFrame("Button",nil,surface);center:SetPoint("CENTER",surface,"CENTER");center:RegisterForClicks("LeftButtonUp","RightButtonUp")
    center.label=Text(center,"Cancel",20);center.keyLabel=Text(center,studio and "" or "Esc",12)
    center:SetScript("OnClick",onCancel)
    surface.wheelButtons,surface.wheelCancel,surface.wheelSelection=items,center,highlight
    return ok
end
local function Build()
    if frame then return artOK end
    frame=CreateFrame("Frame",NAME,UIParent);frame:Hide()
    frame:SetFrameStrata("DIALOG");frame:SetFrameLevel(50);frame:SetPoint("CENTER",UIParent,"CENTER");frame:EnableMouse(true)
    catcher=CreateFrame("Frame",nil,UIParent);catcher:Hide();catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("DIALOG");catcher:SetFrameLevel(49);catcher:EnableMouse(true)
    catcher:SetScript("OnMouseUp",function()frame:Hide()end)
    artOK=BuildFace(frame,Activate,function()frame:Hide()end,false)
    buttons,cancel,selection=frame.wheelButtons,frame.wheelCancel,frame.wheelSelection
    frame:SetScript("OnMouseDown",function(_,mouse)if mouse=="LeftButton" then pressed=Cursor() end end)
    frame:SetScript("OnMouseUp",function(_,mouse)
        local i=Cursor();local start=pressed;pressed=nil
        if mouse=="RightButton" or mouse=="LeftButton" and (not i or i==0) then frame:Hide()
        elseif mouse=="LeftButton" and i==start then Activate(i) end
    end)
    frame:SetScript("OnEvent",function()frame:Hide()end)
    frame:SetScript("OnHide",function()
        ObserveWheel("wheel_closed")
        if frame:IsShown() then frame:Hide() end
        catcher:Hide();frame:SetScript("OnUpdate",nil);frame:UnregisterAllEvents()
        if unsubscribe then unsubscribe();unsubscribe=nil end
        ns.Motion.Stop(frame,1);dispatch=nil;pressed=nil;chosen=nil;originX,originY=nil,nil;selection:Hide()
        cancel.label:SetText(L("Cancel"));cancel.keyLabel:SetText(L("Esc"))
    end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,NAME) end
    if ns.Controller and ns.Controller.RegisterWindow then ns.Controller.RegisterWindow(frame) end
    if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterUIRoot then
        ns.DiagnosticAudit.RegisterUIRoot(AUDIT,frame)
        ns.DiagnosticAudit.RegisterUIRoot("Action Wheel input catcher",catcher)
    end
    return artOK
end
local function Begin(invoke)
    if frame and frame:IsShown() then return true end -- repeated key-down is harmless
    if type(invoke)~="function" or type(UISpecialFrames)~="table" or not Allowed(true) or not Build() then return false end
    slots=ResolveLayout();RefreshFace(frame,slots,false)
    if not Layout() or not PlaceAtCursor() then return false end
    dispatch=invoke;checkElapsed=0;chosen=nil;pressed=nil
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","PLAYER_DEAD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","UPDATE_BINDINGS"})do pcall(frame.RegisterEvent,frame,event) end
    unsubscribe=ns.DuelDetection.Subscribe(function(snapshot)if not Idle(snapshot) then frame:Hide()end end)
    catcher:Show();frame:SetAlpha(0);frame:Show();frame:Raise()
    if not frame:IsShown() then return false end
    frame:SetScript("OnUpdate",Update);ns.Motion.Fade(frame,1,.12)
    ObserveWheel("wheel_opened")
    return true
end
-- Native Bindings.xml supplies both edges. Release always reaches this
-- owner even if combat or keyboard focus changed during the gesture.
function W.HandleBinding(phase,invoke)
    if phase=="down" then return Begin(invoke) end
    if phase~="up" or not frame or not frame:IsShown() then return false end
    if not Allowed(true) or ControllerOwnsSelection() then frame:Hide();return false end
    local i=Cursor()
    if i and i>0 then Activate(i) else frame:Hide() end
    return true
end

-- Studio is an embedded editor, not another live wheel. Its click callback
-- only selects a position; no dispatcher, modal catcher, events or keybinds.
function W.CreateStudio(viewport,host,canEdit,onChanged)
    local E={}
    local surface=CreateFrame("Frame",nil,viewport);surface:EnableMouse(true);surface:Hide()
    surface:SetPoint("CENTER",viewport,"CENTER")
    local gallery=CreateFrame("Frame",nil,host);gallery:Hide()
    local band=CreateFrame("Frame",nil,gallery)
    band:SetPoint("TOPLEFT",gallery,"TOPLEFT",2,-2);band:SetPoint("TOPRIGHT",gallery,"TOPRIGHT",-2,-2);band:SetHeight(35)
    Style.CommandCardSkin(gallery,band)
    local title=Text(band,"Choose an action",19);title:SetPoint("LEFT",band,"LEFT",10,0);title:SetPoint("RIGHT",band,"RIGHT",-10,0)
    local replacing=Style.Text(gallery,"",14,C.gold)
    replacing:SetJustifyH("CENTER")
    local note=Text(gallery,"Actions already on the wheel will swap places.",12)
    local status=Style.Text(gallery,"",12,C.muted);status:SetJustifyH("CENTER")
    local reset=Style.StudioAction(gallery,L("Restore Defaults"),nil,true)
    local layout,selected=nil,nil
    local groups={}
    local function GroupLabel(g)return (g.open and "−  " or "+  ")..L(g.name) end
    local size,lastWidth,lastHeight=0,0,0
    local function Refresh()
        layout=ResolveLayout()
        RefreshFace(surface,layout,true)
        if size>0 then LayoutFace(surface,size) end
        Highlight(surface.wheelSelection,selected)
        surface.wheelCancel.label:SetText(L("Cancel"))
        local safe=canEdit()
        local ids=LayoutIDs()
        for i,b in ipairs(surface.wheelButtons)do b:SetEnabled(safe)end
        replacing:SetText(selected and L("Replacing:").." "..L(layout[selected].label) or L("Click a slice to change its action."))
        for _,g in ipairs(groups)do
            g.header:SetShown(selected~=nil)
            g.header.label:SetText(GroupLabel(g))
            for _,b in ipairs(g.rows)do
                local shown=selected~=nil and g.open
                b:SetShown(shown)
                b:SetEnabled(safe and shown)
                local available=shown and Available(b.wheelAction)
                b:SetAlpha(shown and (available and 1 or .58) or 1)
                b.plate:SetStyle(selected and layout[selected].id==b.wheelAction.id and "studioSelected" or "studioControl")
            end
        end
        note:SetShown(selected~=nil)
        reset:SetEnabled(safe and not W.IsDefaultLayout(ids))
        status:SetText(safe and "" or L("Finish combat or your duel to edit the wheel."))
        status:SetShown(not safe)
    end
    local function Reflow()
        local width=lastWidth
        if width<=1 then return end
        local fontScale=ns.Settings.Get("fontScale") or 1
        local cols=width>=math.ceil(270*math.max(1,fontScale)) and 2 or 1
        local rowH=math.max(34,math.ceil(32*fontScale))
        local pad,gap=10,6
        local bw=math.max(1,(width-pad*2-(cols-1)*gap)/cols)
        gallery:ClearAllPoints();gallery:SetPoint("TOPLEFT",host,"TOPLEFT");gallery:SetWidth(width)
        replacing:ClearAllPoints();replacing:SetPoint("TOPLEFT",gallery,"TOPLEFT",pad,-43)
        replacing:SetSize(math.max(1,width-2*pad),36);Style.ConstrainText(replacing,width-2*pad,36,10,true)
        local y=84
        if selected then
            for _,g in ipairs(groups)do
                g.header:ClearAllPoints();g.header:SetPoint("TOPLEFT",gallery,"TOPLEFT",pad,-y)
                g.header:SetSize(width-2*pad,rowH)
                y=y+rowH+gap
                if g.open then
                    for i,b in ipairs(g.rows)do
                        local col,row=(i-1)%cols,math.floor((i-1)/cols)
                        b:ClearAllPoints();b:SetPoint("TOPLEFT",gallery,"TOPLEFT",pad+col*(bw+gap),-y-row*(rowH+gap))
                        b:SetSize(bw,rowH)
                    end
                    y=y+math.ceil(#g.rows/cols)*(rowH+gap)+4
                end
            end
            note:ClearAllPoints();note:SetPoint("TOPLEFT",gallery,"TOPLEFT",pad,-y)
            note:SetSize(width-2*pad,34);Style.ConstrainText(note,width-2*pad,34,10,true)
            y=y+38
        end
        if not canEdit() then
            status:ClearAllPoints();status:SetPoint("TOPLEFT",gallery,"TOPLEFT",pad,-y)
            status:SetSize(width-2*pad,34);Style.ConstrainText(status,width-2*pad,34,10,true)
            y=y+38
        end
        reset:ClearAllPoints();reset:SetPoint("TOP",gallery,"TOP",0,-y)
        reset:SetSize(math.min(width-2*pad,200),36)
        gallery:SetHeight(y+48);host:SetHeight(math.max(y+53,lastHeight-.5))
    end
    local function Select(index)
        if not canEdit() then return end
        selected=index
        if index then
            local current=ResolveLayout()[index]
            for _,g in ipairs(groups)do if g.name==current.group then g.open=true end end
        end
        Refresh();Reflow()
        if onChanged then onChanged()end
    end
    local function Assign(id)
        if not selected or not canEdit() then return end
        local nextLayout=W.AssignLayout(LayoutIDs(),selected,id,Retail())
        if nextLayout and ns.Settings.SetActionWheelLayout(nextLayout) then
            Refresh();Reflow()
            if onChanged then onChanged()end
        elseif ns.Feedback then ns.Feedback.Toast(L("Wheel settings could not be saved."),gallery)end
    end
    BuildFace(surface,Select,function()Select(nil)end,true)
    surface:SetScript("OnMouseUp",function(_,mouse)
        if mouse=="LeftButton" then
            local index=CursorOn(surface)
            if index then Select(index>0 and index or nil)end
        elseif mouse=="RightButton" then Select(nil)end
    end)
    local byGroup={}
    for _,name in ipairs(groupOrder)do
        if name~="War Games" or Retail() then
            local g={name=name,rows={},open=false}
            g.header=Style.StudioAction(gallery,GroupLabel(g),nil,false)
            g.header.label:SetJustifyH("LEFT")
            g.header:SetScript("OnClick",function()
                if not selected then return end
                g.open=not g.open;Refresh();Reflow()
                if onChanged then onChanged()end
            end)
            g.header:Hide();groups[#groups+1]=g;byGroup[name]=g
        end
    end
    for _,action in ipairs(actions)do
        if not Deferred(action.id) and (not action.retail or Retail()) then
            local spec=action
            local b=Style.Action(gallery,L(spec.label),"footer",{
                plate="studioControl",plateCorner=8,studioFeedback=true,fontSize=13,
                text=C.pale,labelLeft=32,labelRight=7,minimumFont=9,refitOnText=true})
            b.label:SetJustifyH("LEFT")
            b.icon=b:CreateTexture(nil,"ARTWORK");local aspect=Icon(b.icon,spec)
            b.icon:SetSize(21*aspect,21);b.icon:SetPoint("LEFT",b,"LEFT",7,0)
            b.wheelAction=spec;b:SetScript("OnClick",function()Assign(spec.id)end)
            ns.Tooltips.Bind(b,function()return {title=L(spec.label),detail=not Available(spec) and L("This action is unavailable right now, but you can still assign it.") or nil}end,true)
            b:Hide()
            local g=byGroup[spec.group];g.rows[#g.rows+1]=b
        end
    end
    reset:SetScript("OnClick",function()
        if not canEdit() then return end
        if ns.Settings.SetActionWheelLayout(W.DefaultLayout()) then
            Refresh();Reflow();if onChanged then onChanged()end
        elseif ns.Feedback then ns.Feedback.Toast(L("Wheel settings could not be saved."),gallery)end
    end)
    function E.Show(width,height)
        gallery:Show();surface:Show()
        Refresh()
        local nextSize=math.max(1,math.min(440,viewport:GetWidth()-12,viewport:GetHeight()-12))
        if nextSize~=size then size=nextSize;LayoutFace(surface,size) end
        lastWidth,lastHeight=width,height;Reflow()
    end
    function E.Hide()
        selected=nil
        for _,g in ipairs(groups)do g.open=false end
        surface:Hide();gallery:Hide()
    end
    return E
end

function W.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,updates=frame and frame:GetScript("OnUpdate") and 1 or 0,
        visible=frame and frame:IsShown() or false,selected=chosen and chosen>0 and chosen or 0}
end
if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterDeferredUIRoot then ns.DiagnosticAudit.RegisterDeferredUIRoot(AUDIT) end
