local _,ns=...
-- Developer report window only; the capability probe owns collection and cleanup.
local V={};ns.CombatProbeUI=V
local S,C=ns.Style,ns.Style.color
local frame,render,mode
local function Build()
    local P=ns.CombatCapabilities
    frame=CreateFrame("Frame","DuelsReimaginedCombatProbeWindow",UIParent)
    frame:SetFrameStrata("FULLSCREEN_DIALOG");frame:SetSize(760,560);frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true);frame:SetMovable(true);frame:EnableMouse(true);frame:Hide()
    S.Skin(frame,C.nav,{corner=11,edge=C.goldDim,shine=.12,shade=.12})
    S.Plate(frame,"shellCopper",{corner=20,layer="ARTWORK",sublevel=1})
    local title=S.Text(frame,"COMBAT CAPABILITY PROBE",24,C.pale,nil,"display")
    title:SetPoint("TOPLEFT",frame,"TOPLEFT",20,-15)
    local drag=CreateFrame("Frame",nil,frame)
    drag:SetPoint("TOPLEFT",frame,"TOPLEFT",15,-5);drag:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-45,-5);drag:SetHeight(42)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function()frame:StartMoving()end)
    drag:SetScript("OnDragStop",function()frame:StopMovingOrSizing()end)
    local close=ns.Header.CreateCloseButton(frame)
    close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-12,-12);close:SetScript("OnClick",function()frame:Hide()end)
    local status=S.Text(frame,"",13,C.text);status:SetPoint("TOPLEFT",frame,"TOPLEFT",20,-51)
    local function Button(label,x,y,w,plate,fn)
        local b=S.Action(frame,label,"footer",{plate=plate,tooltip=false})
        b:SetSize(w,30);b:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y);b:SetScript("OnClick",fn);return b
    end
    local scroll=CreateFrame("ScrollFrame",nil,frame)
    scroll:SetPoint("TOPLEFT",frame,"TOPLEFT",20,-120);scroll:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-20,66)
    scroll:EnableMouseWheel(true);S.Skin(scroll,C.body,{corner=8,edge=C.border,shine=.08,shade=.08})
    local box=CreateFrame("EditBox",nil,scroll)
    box:SetMultiLine(true);box:SetAutoFocus(false);box:SetFontObject(GameFontHighlightSmall)
    box:SetTextInsets(8,8,8,8);box:SetSize(685,350);scroll:SetScrollChild(box)
    box:SetScript("OnEscapePressed",function(self)self:ClearFocus();frame:Hide()end)
    box:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    local text,updating="",false
    local function Fit()box:SetWidth(math.max(100,scroll:GetWidth()-22))end
    local bar=ns.Widgets.ScrollBar(scroll,function()return scroll:GetHeight(),box:GetHeight(),scroll:GetVerticalScroll()end,
        function(v)scroll:SetVerticalScroll(v)end)
    local function SetText(value)
        if text==value then return end
        text=value;updating=true;box:SetText(value);box:SetCursorPosition(0);box:ClearFocus()
        Fit();scroll:SetVerticalScroll(0);bar:Refresh();updating=false
    end
    box:SetScript("OnTextChanged",function(self)
        if not updating and self:GetText()~=text then updating=true;self:SetText(text);self:ClearFocus();updating=false end
    end)
    scroll:SetScript("OnSizeChanged",function()Fit();bar:Refresh()end)
    local function Wheel(_,delta)
        scroll:SetVerticalScroll(math.max(0,math.min(math.max(0,box:GetHeight()-scroll:GetHeight()),scroll:GetVerticalScroll()-delta*48)));bar:Refresh()
    end
    scroll:SetScript("OnMouseWheel",Wheel);box:EnableMouseWheel(true);box:SetScript("OnMouseWheel",Wheel)
    scroll:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    scroll:SetScript("OnScrollRangeChanged",function()bar:Refresh()end)
    local start,stop,switch
    render=function(message)
        local recorder=mode=="recorder"
        P=recorder and ns.CombatRecorder or ns.CombatCapabilities
        title:SetText(recorder and "PERSONAL COMBAT RECORDER" or "COMBAT CAPABILITY PROBE")
        start.label:SetText(recorder and "Start Recorder Test" or "Start Probe")
        stop.label:SetText(recorder and "Stop Test" or "Stop Probe")
        switch.label:SetText(recorder and "Capability Probe" or "Recorder Test")
        local active=P.IsActive()
        SetText(P.GetReport())
        if active then start:Disable();stop:Enable() else start:Enable();stop:Disable() end
        status:SetText(message or (active and "Test armed or collecting. Close this window and finish a real duel." or recorder and "Test one duel. No competitive history or ranking is changed." or "Start a probe before a duel, then reopen this window to copy the report."))
    end
    start=Button("Start Probe",20,78,180,"gold",function()
        if ns.CompetitivePreview.IsActive() then render("Stop the solo simulation before testing a real duel.");return end
        local ok,why=P.Start();render(why)
    end)
    stop=Button("Stop Probe",210,78,160,"dark",function()P.Stop();render("Test stopped. Partial results are available below.")end)
    Button("Refresh Report",380,78,170,"dark",function()render()end)
    switch=Button("Recorder Test",560,78,180,"dark",function()
        mode=mode=="recorder" and "probe" or "recorder";render()
    end)
    local note=S.Text(frame,"Copy Report selects all text. Press Ctrl+C, then paste it into your message.",12,C.muted)
    note:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",20,49)
    local copy=Button("Copy Report",20,0,180,"dark",function()
        render();box:SetFocus();box:HighlightText();status:SetText("Report selected. Press Ctrl+C to copy.")
    end)
    copy:ClearAllPoints();copy:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",20,16)
    local done=Button("Close",626,0,114,"hall",function()frame:Hide()end)
    done:ClearAllPoints();done:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-20,16)
    frame:SetScript("OnEvent",function(_,event)if event=="PLAYER_REGEN_DISABLED" then frame:Hide() end end)
    frame:SetScript("OnHide",function()
        frame:UnregisterAllEvents();box:ClearFocus();frame:StopMovingOrSizing()
        if ns.Window and ns.Window.frame:IsShown() and ns.AcademyUI and ns.AcademyUI.RefreshRecording then ns.AcademyUI.RefreshRecording() end
    end)
    frame:SetScript("OnShow",function()frame:RegisterEvent("PLAYER_REGEN_DISABLED");Fit();render()end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedCombatProbeWindow")end
end
function V.Open(message,requestedMode)
    if InCombatLockdown and InCombatLockdown() then return false end
    if ns.EditMode and ns.EditMode.IsActive() then return false end
    mode=requestedMode=="recorder" and "recorder" or "probe"
    if not frame then Build() end
    frame:SetScale(math.max(.35,math.min(1,(UIParent:GetWidth()-30)/760,(UIParent:GetHeight()-30)/560)))
    if frame:IsShown() then render() else frame:Show() end
    if message then render(message) end
    frame:Raise();return true
end
