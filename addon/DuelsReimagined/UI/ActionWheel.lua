local _,ns=...
-- Six navigation shortcuts only. Native bindings and the existing dispatcher
-- own destinations; the wheel never binds keys or executes gameplay actions.
local W={};ns.ActionWheel=W
local S,Style,C=ns.RuntimeSafety,ns.Style,ns.Style.color
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local NAME="DuelsReimaginedActionWheel"
local AUDIT="Interface / Duelist Action Wheel"
local STEP=math.pi/3
local slots={
    {id="REVIEW",label="Combat Review",glyph="review",page="page:review:combat-review"},
    {id="HISTORY",label="Match History",glyph="matchhistory",page="page:matchhistory:history"},
    {id="OPTIONS",label="Options",glyph="options",page="page:options:options"},
    {id="TOURNAMENTS",label="Tournaments",glyph="tournaments",page="page:tournaments:overview"},
    {id="HALL",label="Hall",glyph="hall",page="page:hall:overview"},
    {id="PROFILE",label="My Profile"},
}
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
function W.Pick(dx,dy,radius)
    if not Number(dx) or not Number(dy) or not Number(radius) or radius<=0 then return nil end
    local x,y=dx/radius,dy/radius
    local r=x*x+y*y
    if r<.30*.30 then return 0 end
    if r>.934*.934 then return nil end
    return math.floor((Angle(-y,x)+STEP/2)/STEP)%#slots+1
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
local function Available(slot)
    if slot.page then
        local e=ns.Search and ns.Search.entries[slot.page]
        if not e then return false end
        if not e.available then return true end
        local ok,v=Read(e.available);return ok and v==true
    end
    return ns.CompetitiveUI and type(ns.CompetitiveUI.OpenMyProfile)=="function"
end
local frame,catcher,selection,buttons,cancel,artOK,dispatch,unsubscribe
local chosen,pressed,checkElapsed,originX,originY
local function Paint(i)
    if i and i>0 and not buttons[i]:IsEnabled() then i=nil end
    if chosen==i then return end
    chosen=i
    local selected=i and i>0 and slots[i]
    selection:SetShown(selected and true or false)
    cancel.label:SetText(L(selected and selected.label or "Cancel"))
    cancel.keyLabel:SetText(L(selected and "Release" or "Esc"))
    if selected then
        local x,y=(i-1)%4,math.floor((i-1)/4)
        selection:SetTexCoord(x/4,(x+1)/4,y/2,(y+1)/2)
    end
end
local function Cursor()
    local ok,x,y=Read(GetCursorPosition)
    local sc,scale=Read(frame.GetEffectiveScale,frame)
    local ct,cx,cy=Read(frame.GetCenter,frame)
    if not ok or not sc or not ct or not Number(x) or not Number(y) or not Number(scale) or scale<=0 or not Number(cx) or not Number(cy) then return nil end
    local radius=frame:GetWidth()/2
    -- Screen-edge clamping can place the original cursor over a slice.
    -- Require a deliberate gesture from the original press position too.
    if originX and originY then
        local dx,dy=(x-originX)/scale,(y-originY)/scale
        if dx*dx+dy*dy<(.30*radius)^2 then return 0 end
    end
    return W.Pick(x/scale-cx,y/scale-cy,radius)
end
local function Activate(i)
    if not frame:IsShown() then return end
    local call=dispatch
    local slot=slots[i]
    local allowed=slot and Allowed(true) and Available(slot)
    frame:Hide()
    if allowed and call then call(slot.id) end
end
local function Update(_,elapsed)
    checkElapsed=checkElapsed+elapsed
    if checkElapsed>=.12 then
        checkElapsed=0
        if not Allowed(false) then frame:Hide();return end
        for i,slot in ipairs(slots)do buttons[i]:SetEnabled(Available(slot)==true);buttons[i]:SetAlpha(buttons[i]:IsEnabled() and 1 or .42)end
    end
    -- Native/controller cursor owns focus. Mouse projection is used only
    -- while this modal is visible; no hidden update, ticker or input hook.
    if ns.Controller and ns.Controller.IsActive() then Paint(nil) else Paint(Cursor()) end
end
local function Layout()
    local size=math.min(440,UIParent:GetWidth()*.82,UIParent:GetHeight()*.74)
    if size<180 then return false end
    frame:SetSize(size,size)
    for i,b in ipairs(buttons)do
        local a=-(i-1)*STEP
        b:ClearAllPoints();b:SetSize(size*.23,size*.20)
        b:SetPoint("CENTER",frame,"CENTER",math.cos(a)*size*.32,math.sin(a)*size*.32)
        b.icon:SetSize(size*.105*b.aspect,size*.105);b.icon:SetPoint("TOP",b,"TOP",0,-1)
        b.label:SetSize(size*.23,size*.087);b.label:SetPoint("BOTTOM",b,"BOTTOM",0,1)
        Style.ConstrainText(b.label,size*.23,size*.087,10,true)
    end
    cancel:SetSize(size*.23,size*.14)
    cancel.label:SetSize(size*.23,size*.075);cancel.label:SetPoint("TOP",cancel,"TOP",0,-2)
    cancel.keyLabel:SetSize(size*.16,size*.05);cancel.keyLabel:SetPoint("BOTTOM",cancel,"BOTTOM",0,2)
    Style.ConstrainText(cancel.label,size*.23,size*.075,10,true)
    Style.ConstrainText(cancel.keyLabel,size*.16,size*.05,8,false)
    return true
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
local function Build()
    if frame then return artOK end
    frame=CreateFrame("Frame",NAME,UIParent);frame:Hide()
    frame:SetFrameStrata("DIALOG");frame:SetFrameLevel(50);frame:SetPoint("CENTER",UIParent,"CENTER");frame:EnableMouse(true)
    catcher=CreateFrame("Frame",nil,UIParent);catcher:Hide();catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("DIALOG");catcher:SetFrameLevel(49);catcher:EnableMouse(true)
    catcher:SetScript("OnMouseUp",function()frame:Hide()end)
    local plate=frame:CreateTexture(nil,"BACKGROUND");plate:SetAllPoints(frame)
    artOK=plate:SetTexture(MEDIA.."DuelistWheel.png")~=false
    selection=frame:CreateTexture(nil,"ARTWORK");selection:SetAllPoints(frame)
    artOK=selection:SetTexture(MEDIA.."DuelistWheelSelection.png")~=false and artOK;selection:Hide()
    ns.Chrome.Sharp(plate);ns.Chrome.Sharp(selection)
    buttons={}
    for i,slot in ipairs(slots)do
        local index,spec=i,slot
        local b=CreateFrame("Button",nil,frame);buttons[i]=b;b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.icon=b:CreateTexture(nil,"ARTWORK")
        local ok,aspect=Style.RecordsPageGlyph(b.icon,slot.glyph)
        if slot.id=="PROFILE" then
            b.icon:SetTexture(MEDIA.."DuelistWheelProfile.png");aspect=1
            ns.Chrome.Sharp(b.icon)
        elseif not ok then b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark");aspect=1 end
        b.aspect=math.min(1.25,aspect or 1)
        b.label=Text(b,slot.label,18)
        b:SetScript("OnClick",function(_,mouse)if mouse=="RightButton" then frame:Hide() else Activate(index) end end)
        ns.Tooltips.Bind(b,function()return {title=L(spec.label),detail=not Available(spec) and L("This page is unavailable right now.") or nil}end,true)
    end
    cancel=CreateFrame("Button",nil,frame);cancel:SetPoint("CENTER",frame,"CENTER");cancel:RegisterForClicks("LeftButtonUp","RightButtonUp")
    cancel.label=Text(cancel,"Cancel",20);cancel.keyLabel=Text(cancel,"Esc",12)
    cancel:SetScript("OnClick",function()frame:Hide()end)
    frame:SetScript("OnMouseDown",function(_,mouse)if mouse=="LeftButton" then pressed=Cursor() end end)
    frame:SetScript("OnMouseUp",function(_,mouse)
        local i=Cursor();local start=pressed;pressed=nil
        if mouse=="RightButton" or mouse=="LeftButton" and (not i or i==0) then frame:Hide()
        elseif mouse=="LeftButton" and i==start then Activate(i) end
    end)
    frame:SetScript("OnEvent",function()frame:Hide()end)
    frame:SetScript("OnHide",function()
        if frame:IsShown() then frame:Hide() end
        catcher:Hide();frame:SetScript("OnUpdate",nil);frame:UnregisterAllEvents()
        if unsubscribe then unsubscribe();unsubscribe=nil end
        ns.Motion.Stop(frame,1);dispatch=nil;pressed=nil;chosen=nil;originX,originY=nil,nil;selection:Hide()
        cancel.label:SetText(L("Cancel"));cancel.keyLabel:SetText(L("Esc"))
    end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,NAME) end
    if ns.Controller and ns.Controller.RegisterWindow then ns.Controller.RegisterWindow(frame) end
    if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterUIRoot then ns.DiagnosticAudit.RegisterUIRoot(AUDIT,frame) end
    return artOK
end
local function Begin(invoke)
    if frame and frame:IsShown() then return true end -- repeated key-down is harmless
    if type(invoke)~="function" or type(UISpecialFrames)~="table" or not Allowed(true) or not Build() or not Layout() or not PlaceAtCursor() then return false end
    dispatch=invoke;checkElapsed=0;chosen=nil;pressed=nil
    for i,slot in ipairs(slots)do buttons[i]:SetEnabled(Available(slot)==true);buttons[i]:SetAlpha(buttons[i]:IsEnabled() and 1 or .42)end
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","PLAYER_DEAD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","UPDATE_BINDINGS"})do pcall(frame.RegisterEvent,frame,event) end
    unsubscribe=ns.DuelDetection.Subscribe(function(snapshot)if not Idle(snapshot) then frame:Hide()end end)
    catcher:Show();frame:SetAlpha(0);frame:Show();frame:Raise()
    if not frame:IsShown() then return false end
    frame:SetScript("OnUpdate",Update);ns.Motion.Fade(frame,1,.12)
    return true
end
-- Native Bindings.xml supplies both edges. Release always reaches this
-- owner even if combat or keyboard focus changed during the gesture.
function W.HandleBinding(phase,invoke)
    if phase=="down" then return Begin(invoke) end
    if phase~="up" or not frame or not frame:IsShown() then return false end
    if not Allowed(true) or (ns.Controller and ns.Controller.IsActive()) then frame:Hide();return false end
    local i=Cursor()
    if i and i>0 then Activate(i) else frame:Hide() end
    return true
end
function W.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,updates=frame and frame:GetScript("OnUpdate") and 1 or 0}
end
if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterDeferredUIRoot then ns.DiagnosticAudit.RegisterDeferredUIRoot(AUDIT) end
