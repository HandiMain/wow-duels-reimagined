local _,ns=...
local Style,Widgets=ns.Style,ns.Widgets
local C=Style.color
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local View={}
ns.DiagnosticsUI=View
local frame
local function Build()
    frame=CreateFrame("Frame","DuelsReimaginedDiagnosticsWindow",UIParent)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(760,560)
    frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:Hide()
    Style.Skin(frame,C.nav,{corner=11,edge=C.goldDim,shine=.12,shade=.12})
    Style.Plate(frame,"shellCopper",{corner=20,layer="ARTWORK",sublevel=1})
    local title=Style.Text(frame,Tr("DIAGNOSTICS"),24,C.pale,nil,"display")
    title:SetPoint("TOPLEFT",frame,"TOPLEFT",20,-15)
    local drag=CreateFrame("Frame",nil,frame)
    drag:SetPoint("TOPLEFT",frame,"TOPLEFT",15,-5)
    drag:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-45,-5)
    drag:SetHeight(42)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() frame:StartMoving() end)
    drag:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    local close=ns.Header.CreateCloseButton(frame)
    close:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-12,-12)
    close:SetScript("OnClick",function() frame:Hide() end)
    local status=Style.Text(frame,Tr("Run a scan, then copy the report to share with support."),13,C.text)
    status:SetPoint("TOPLEFT",frame,"TOPLEFT",20,-51)
    local function Button(label,x,y,w,plate,fn)
        local b=Style.Action(frame,Tr(label),"footer",{plate=plate or "dark",tooltip=false})
        b:SetSize(w,30);b:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y)
        b:SetScript("OnClick",fn)
        return b
    end
    local scroll=CreateFrame("ScrollFrame",nil,frame)
    scroll:SetPoint("TOPLEFT",frame,"TOPLEFT",20,-156)
    scroll:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-20,82)
    scroll:EnableMouseWheel(true)
    Style.Skin(scroll,C.body,{corner=8,edge=C.border,shine=.08,shade=.08})
    local box=CreateFrame("EditBox",nil,scroll)
    box:SetMultiLine(true);box:SetAutoFocus(false)
    box:SetFontObject(GameFontHighlightSmall);box:SetTextInsets(8,8,8,8)
    box:SetWidth(685);box:SetHeight(350)
    box:SetScript("OnEscapePressed",function(self) self:ClearFocus();frame:Hide() end)
    box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    scroll:SetScrollChild(box)
    local text=""
    local shareText,localDetail,confirmLocal=false,false,false
    local triageView,resourceView,layoutView=false,false,false
    local historyView,confirmClear=false,false
    local layoutPreview,layoutSelected
    local updating=false
    local function Fit()
        -- Multi-line EditBox grows to its text automatically. It has no
        -- FontString:GetStringHeight API; let ScrollFrame measure its range.
        box:SetWidth(math.max(100,scroll:GetWidth()-22))
    end
    local bar=Widgets.ScrollBar(scroll,function()
        return scroll:GetHeight(),box:GetHeight(),scroll:GetVerticalScroll()
    end,function(v) scroll:SetVerticalScroll(v) end)
    local function SetText(v,share,isLocal)
        shareText=share;localDetail=isLocal==true;confirmLocal=false;triageView=false;resourceView=false;layoutView=false;historyView=false;confirmClear=false
        text=v;updating=true
        box:SetText(v);box:SetCursorPosition(0);box:ClearFocus()
        Fit();scroll:SetVerticalScroll(0);bar:Refresh()
        updating=false
    end
    box:SetScript("OnTextChanged",function(self)
        if not updating and self:GetText()~=text then
            updating=true;self:SetText(text);self:ClearFocus();updating=false
        end
    end)
    scroll:SetScript("OnSizeChanged",function() Fit();bar:Refresh() end)
    scroll:SetScript("OnMouseWheel",function(_,delta)
        scroll:SetVerticalScroll(math.max(0,math.min(box:GetHeight()-scroll:GetHeight(),
            scroll:GetVerticalScroll()-delta*48)));bar:Refresh()
    end)
    scroll:SetScript("OnVerticalScroll",function() bar:Refresh() end)
    scroll:SetScript("OnScrollRangeChanged",function() bar:Refresh() end)
    local D=ns.Diagnostics
    local A=ns.DiagnosticAudit
    local scan,copy,details,capture,availability,triage,resources,layoutRecovery,shareHistory,clearHistory,RenderHistory
    local function RefreshButtons()
        local busy=D.IsRunning()
        if shareHistory then
            for _,b in ipairs({scan,capture,details,resources,availability,triage,layoutRecovery})do b:SetShown(not historyView) end
            shareHistory:ClearAllPoints();shareHistory:SetPoint("TOPLEFT",frame,"TOPLEFT",20,historyView and -78 or -116)
            shareHistory.label:SetText(Tr(historyView and "Back to diagnostics" or "Share diagnostics"))
            shareHistory:SetEnabled(not busy)
            clearHistory:SetShown(historyView)
            clearHistory:SetEnabled(not busy and historyView)
            clearHistory.label:SetText(Tr(confirmClear and "Confirm clear" or "Clear history"))
            scroll:SetPoint("TOPLEFT",frame,"TOPLEFT",20,historyView and -120 or -156)
        end
        scan:SetEnabled(not busy and (not layoutView or layoutPreview and #layoutPreview.items>0));copy:SetEnabled(not busy and shareText~=false and shareText~=nil)
        details:SetEnabled(not busy and (layoutView and ns.LayoutRecovery.CanUndo() or not layoutView and (resourceView or D.GetLast()~=nil)))
        capture:SetEnabled(not busy and (not layoutView or layoutPreview and #layoutPreview.items>1))
        scan.label:SetText(Tr(layoutView and "Confirm adjustment" or resourceView and "Take snapshot" or "Run Scan"))
        if layoutRecovery then layoutRecovery:SetEnabled(not busy);layoutRecovery.label:SetText(Tr(layoutView and "Basic report" or "Layout recovery")) end
        if resources then resources:SetEnabled(not busy);resources.label:SetText(Tr(resourceView and "Basic report" or "Resource check")) end
        if availability then availability:SetEnabled(not busy)end
        if triage then
            local r=D.GetLast()
            triage:SetEnabled(not busy and r~=nil and r.triage~=nil)
            triage.label:SetText(Tr(triageView and "Basic report" or "Issue summary"))
        end
        capture.label:SetText(Tr(layoutView and "Next adjustment" or resourceView and "Reset baseline" or A.CaptureState()=="active" and "Stop error capture" or "Capture errors"))
    end
    local function Render()
        local r=D.GetLast()
        status:SetText(r and Fmt("Scan complete: %s",Tr(r.status=="PASS" and "No issues in available checks" or r.status=="WARN" and "Review recommended" or "Issues found")) or Tr("Run a scan to create a report for support."))
        local share=D.BuildShareReport(r)
        SetText(share or Tr("1. Run Scan.\n2. Select Copy Report and press Ctrl+C.\n3. Paste your report into your support request.\n\nIf the issue happens during gameplay, enable Capture errors, reproduce it, and run another scan."),share)
        details.label:SetText(Tr("Technical details"));copy.label:SetText(Tr("Copy report"))
        RefreshButtons()
    end
    RenderHistory=function(message)
        local share,state=D.BuildHistoryReport()
        local intro=state=="disabled" and "Local diagnostics are turned off. You can enable them in Options > Interface."
            or state=="unavailable" and "Diagnostic history is unavailable on this client."
            or "No recent diagnostic information yet. Play normally and check again later."
        SetText(share or Tr(intro),share)
        historyView=true
        status:SetText(Tr(message or "Review and copy the report. Share it on Discord or GitHub if you choose."))
        copy.label:SetText(Tr("Copy report"))
        RefreshButtons()
    end
    local function RenderResources(message)
        SetText(A.ResourceReport(),true,true);resourceView=true
        status:SetText(Tr(message or "Compare warmed-up resources after repeated, settled actions."))
        details.label:SetText(Tr("Sample memory"));copy.label:SetText(Tr("Copy details"))
        RefreshButtons()
    end
    local function RenderLayout(message,keep)
        if not keep then layoutPreview=ns.LayoutRecovery.Preview();layoutSelected=1 end
        SetText(ns.LayoutRecovery.Report(layoutPreview,layoutSelected,Tr,Fmt),nil,false);layoutView=true
        status:SetText(Tr(message or "Review one adjustment before confirming. No settings have changed."))
        details.label:SetText(Tr("Undo adjustment"));copy.label:SetText(Tr("Copy report"))
        RefreshButtons()
    end
    View.ShowRecovery=RenderLayout
    scan=Button("Run Scan",20,78,174,"gold",function()
        if D.IsRunning() then return end
        if layoutView then
            local _,message,adjusted=ns.LayoutRecovery.Apply(layoutPreview.items[layoutSelected])
            RenderLayout(adjusted and Fmt("%s adjusted. Undo is available this session.",Tr(adjusted)) or message);return
        end
        if resourceView then
            local _,message=A.TakeResourceSnapshot();RenderResources(message);return
        end
        SetText(Tr("Checking the addon..."),nil)
        details.label:SetText(Tr("Technical details"));copy.label:SetText(Tr("Copy report"))
        local ok,why=D.RunAsync("health",function(r,err)
            if not frame:IsVisible() then return end
            if r then Render() else SetText(Tr("Scan unavailable. Try again outside combat."),nil);status:SetText(Tr(err or "Scan unavailable."));RefreshButtons() end
        end,function(message,index,total) status:SetText(index and total and Fmt("Checking addon health (%d/%d)...",index,total) or Tr(message)) end)
        if not ok then status:SetText(Tr(why or "Scan unavailable.")) end
        RefreshButtons()
    end)
    capture=Button("Capture errors",202,78,180,"dark",function()
        if D.IsRunning() then return end
        if layoutView then
            if #layoutPreview.items>1 then layoutSelected=layoutSelected%#layoutPreview.items+1 end
            RenderLayout(nil,true);return
        end
        if resourceView then
            A.ResetResourceSentinel();RenderResources("Baseline cleared. Memory samples are retained separately.");return
        end
        if A.CaptureState()=="active" then
            local ok=A.StopCapture();status:SetText(Tr(ok and "Error capture stopped. Run a scan to include captured errors." or "Unable to restore the previous error handler."))
        else
            local ok,why=A.StartCapture()
            status:SetText(Tr(ok and "Capture active for this session. Close, reproduce the issue, then run a scan." or why))
        end
        RefreshButtons()
    end)
    details=Button("Technical details",390,78,184,"dark",function()
        if D.IsRunning() then return end
        if layoutView then
            local _,message=ns.LayoutRecovery.Undo();RenderLayout(message);return
        end
        if resourceView then
            local _,message=A.SampleResourceMemory();RenderResources(message);return
        end
        if localDetail then Render();return end
        local r=D.GetLast()
        if not r then return end
        SetText(D.BuildReport(r,true),D.BuildShareReport(r),true)
        status:SetText(Tr("Technical details may contain private information. Review before copying."))
        details.label:SetText(Tr("Basic report"));copy.label:SetText(Tr("Copy details"))
        RefreshButtons()
    end)
    resources=Button("Resource check",582,78,158,"dark",function()
        if D.IsRunning() then return end
        if resourceView then Render() else RenderResources() end
    end)
    local bottom=frame:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    bottom:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",20,49)
    bottom:SetText(Tr("Nothing is sent automatically. Review your report before sharing."))
    layoutRecovery=Button("Layout recovery",0,0,158,"dark",function()
        if D.IsRunning() then return end
        if layoutView then Render() else RenderLayout() end
    end)
    layoutRecovery:ClearAllPoints();layoutRecovery:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-20,48)
    local function Footer(label,x,w,plate,fn)
        local b=Button(label,x,0,w,plate,fn)
        b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",x,16)
        return b
    end
    copy=Footer("Copy report",20,180,"gold",function()
        if D.IsRunning() or not shareText then return end
        if localDetail and not confirmLocal then
            confirmLocal=true;copy.label:SetText(Tr("Confirm copy"))
            status:SetText(Tr("Technical details may include names or private errors. Confirm after reviewing."))
            return
        end
        if historyView then
            local current=D.BuildHistoryReport()
            if current~=shareText then RenderHistory("Report updated. Review it before copying.");return end
        elseif not localDetail and not D.IsShareReport(shareText) then status:SetText(Tr("Run a new scan to create a valid report."));return end
        confirmLocal=false;copy.label:SetText(Tr(localDetail and "Copy details" or "Copy report"))
        box:SetFocus();box:HighlightText()
        status:SetText(Tr(historyView and "Press Ctrl+C, then paste the report into Discord support or a GitHub issue." or "Report selected. Press Ctrl+C, then paste it into your support request."))
    end)
    availability=Footer("Feature availability",212,202,"dark",function()
        if D.IsRunning() or not ns.Client.GetFeatureCapabilities then return end
        local s=ns.Client.GetFeatureCapabilities(true)
        SetText(ns.Client.FormatFeatureCapabilities(s),nil,false)
        status:SetText(Tr("Current availability • re-open this view to refresh. No gameplay tests performed."))
        details.label:SetText(Tr("Technical details"));copy.label:SetText(Tr("Copy report"))
        RefreshButtons()
    end)
    triage=Footer("Issue summary",422,196,"dark",function()
        if D.IsRunning() then return end
        if triageView then Render();return end
        local r=D.GetLast()
        if not r or not r.triage then return end
        SetText(D.BuildTriageReport(r),nil,false);triageView=true
        status:SetText(Tr("Issue summary and session timeline. Local evidence; live behavior not verified."))
        details.label:SetText(Tr("Technical details"));copy.label:SetText(Tr("Copy report"))
        RefreshButtons()
    end)
    shareHistory=Button("Share diagnostics",20,116,174,"gold",function()
        if D.IsRunning() then return end
        if historyView then Render() else RenderHistory() end
    end)
    clearHistory=Button("Clear history",202,78,180,"dark",function()
        if not historyView or D.IsRunning() then return end
        if not confirmClear then
            confirmClear=true
            status:SetText(Tr("Clear all saved automatic diagnostic history? Click Confirm clear."))
            RefreshButtons();return
        end
        ns.Settings.ClearDiagnosticHistory()
        RenderHistory("Diagnostic history cleared.")
    end)
    clearHistory:Hide()
    Footer("Close",626,114,"hall",function() frame:Hide() end)
    frame:SetScript("OnHide",function()
        D.CancelPending();box:ClearFocus();frame:StopMovingOrSizing()
    end)
    frame:SetScript("OnShow",Render)
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:SetScript("OnEvent",function() if frame:IsShown() then frame:Hide() end end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedDiagnosticsWindow") end
    if ns.Controller then ns.Controller.RegisterWindow(frame) end
end
function View.Open()
    if not frame then Build() end
    local scale=math.min(1,(UIParent:GetWidth()-30)/760,(UIParent:GetHeight()-30)/560)
    frame:SetScale(math.max(.35,scale))
    frame:Show();frame:Raise()
end
function View.OpenRecovery()
    if not ns.LayoutRecovery then return end
    View.Open()
    if not ns.Diagnostics.IsRunning() and View.ShowRecovery then View.ShowRecovery() end
end
ns.Search.Register("diagnostics:open","Diagnostics","Addon Status",
    "Report a problem, addon health, captured Lua errors, copy support report, share diagnostics",View.Open)
