local _,ns=...
-- Single direct Review page; dashboard owns the timeline and review selection.
local S,W,C=ns.Style,ns.Widgets,ns.Style.color
local A={};ns.CombatReviewPage=A
local root,scroll,canvas,bar,status,empty,emptyTitle,emptyText,review,active,hasReview
local trial,trialButton
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,txt,size,color)
    local f=S.Text(p,txt,size,color);f:SetWordWrap(true);return f
end
local function Offset(v)
    if scroll then scroll:SetVerticalScroll(math.max(0,math.min(math.max(0,canvas:GetHeight()-scroll:GetHeight()),tonumber(v) or 0))) end
end
local function Layout()
    if not active or not root then return end
    local width=scroll:GetWidth();if width<=1 then return end
    canvas:SetWidth(width)
    if hasReview and review then canvas:SetHeight(review.Layout(width,scroll:GetHeight()))
    else
        local textWidth=math.max(1,width-48)
        emptyText:SetWidth(textWidth);emptyText:SetHeight(0)
        local bodyHeight=math.max(66,emptyText:GetStringHeight()+12)
        local height=math.max(180,bodyHeight+100)
        canvas:SetHeight(math.max(height,scroll:GetHeight()))
        At(empty,canvas,0,0,width,height)
        At(emptyTitle,empty,12,32,width-24,34);emptyTitle:SetJustifyH("CENTER")
        At(emptyText,empty,24,76,textWidth,bodyHeight);emptyText:SetJustifyH("CENTER")
    end
    Offset(scroll:GetVerticalScroll());bar:Refresh()
end
-- TEMPORARY S06 VISUAL TRIAL. Never call any save API.
local function TrialRecord()
    local client=ns.Client.Kind()
    local spells={{2000,589,"Shadow Word: Pain"},{3500,8092,"Mind Blast"},{14000,589,"Shadow Word: Pain"},{16000,8092,"Mind Blast"},
        {24000,17,"Power Word: Shield"},{28000,8122,"Psychic Scream"},{35000,139,"Renew"},{48000,8122,"Psychic Scream"},{51000,8092,"Mind Blast"}}
    if client=="retail" then spells[7]={35000,2061,"Flash Heal"} end
    local rows,samples={},{}
    for _,v in ipairs(spells) do rows[#rows+1]={ms=v[1],id=v[2],name=v[3],event="success"} end
    for sec=0,72 do
        local health=sec<20 and 100-sec*1.2 or sec<25 and 76-(sec-20)*11 or sec<36 and 32+(sec-25)*3.1 or 66-(sec-36)*1.1
        samples[#samples+1]={ms=sec*1000,health=math.max(0,math.min(100,health)),power=math.max(10,83-sec*.8),powerType=0}
    end
    return ns.CombatRecorder.ValidateTestRecord({version=1,scope="LOCAL_TEST",state="Completed",client=client,outcome="won",
        elapsed=72000,rows=rows,failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=0,
        evidence={class="PRIEST",opponentClass="WARRIOR",samples=samples,cooldowns={}}})
end
local function Build()
    root=CreateFrame("Frame",nil,ns.Window.content);root:SetAllPoints();root:Hide()
    local title=Label(root,"Combat Review",27,C.pale);title:SetPoint("TOPLEFT",root,"TOPLEFT",24,-19)
    local sub=Label(root,"Review your recorded duels.",13,C.text);sub:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-3)
    local pill=CreateFrame("Frame",nil,root);pill:SetSize(174,24);pill:SetPoint("TOPRIGHT",root,"TOPRIGHT",-101,-25)
    S.Skin(pill,C.nav,{corner=10,edge=C.goldDim,shine=.12,shade=.12,rim=.75})
    status=Label(pill,"Personal recording",12,C.muted);status:SetPoint("TOPLEFT",pill,"TOPLEFT",6,-2);status:SetPoint("BOTTOMRIGHT",pill,"BOTTOMRIGHT",-6,2);status:SetJustifyH("CENTER");status:SetWordWrap(false);S.ConstrainText(status,162,20,10)
    trialButton=S.Action(root,"Sample Breakdown","footer",{plate="studioControl",text=C.pale,tooltip=false,fontSize=12})
    trialButton:SetPoint("TOPRIGHT",pill,"TOPLEFT",-8,0);trialButton:SetSize(150,24)
    trialButton:SetScript("OnClick",function()trial=not trial;if review then review.ResetSelection() end;A.RefreshRecording()end)
    local rule=ns.Chrome.Divider(root,430,14);rule:SetPoint("TOPLEFT",root,"TOPLEFT",24,-65);rule:SetPoint("TOPRIGHT",root,"TOPRIGHT",-24,-65)
    scroll=CreateFrame("ScrollFrame",nil,root);scroll:SetPoint("TOPLEFT",root,"TOPLEFT",22,-82);scroll:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",-30,15)
    scroll:EnableMouseWheel(true);if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
    canvas=CreateFrame("Frame",nil,scroll);canvas:SetSize(1,1);scroll:SetScrollChild(canvas)
    bar=W.ScrollBar(root,function()return scroll:GetHeight(),canvas:GetHeight(),scroll:GetVerticalScroll() end,Offset,{viewport=scroll})
    bar:ClearAllPoints();bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",3,0);bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",3,0)
    empty=CreateFrame("Frame",nil,canvas)
    S.Skin(empty,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    emptyTitle=Label(empty,"No combat reviews yet",22,C.pale)
    emptyText=Label(empty,"Complete an eligible duel to see your personal recording. Your latest five reviews are kept automatically; bookmarking a duel or adding a note preserves it.",14,C.muted)
    scroll:SetScript("OnMouseWheel",function(_,delta)Offset(scroll:GetVerticalScroll()-delta*42);bar:Refresh()end)
    scroll:HookScript("OnSizeChanged",Layout)
    root:HookScript("OnShow",function() A.RefreshRecording() end)
end
function A.RefreshRecording()
    if not root or not active then return end
    if trial then
        local record=TrialRecord()
        if record then
            if not review then review=ns.CombatReviewDashboard.New(canvas,function()Offset(0);Layout()end);review.frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,0) end
            hasReview=true;empty:Hide();status:SetText("VISUAL TEST / SAMPLE");trialButton.label:SetText("Real recordings")
            if not review.IsBreakdownPreview() then review.SetBreakdownPreview(record) end;Layout();return
        end
        trial=false
    end
    trialButton.label:SetText("Sample Breakdown")
    local record,revision,note=ns.Settings.GetAcademyReview()
    if not record then
        local ids=ns.Settings.GetAcademyReviewIDs(true)
        if ids[1] then record,revision,note=ns.Settings.GetAcademyReviewByID(ids[1]) end
    end
    hasReview=record~=nil
    if hasReview then
        if not review then
            review=ns.CombatReviewDashboard.New(canvas,function()Offset(0);Layout()end)
            review.frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,0)
        end
        empty:Hide();status:SetText("Personal review")
        review.SetRecord(record,revision,note)
    else
        if review then review.ResetSelection();review.frame:Hide() end
        empty:Show();status:SetText("Automatic duel review")
    end
    Layout()
end
function A.Show(key)
    active=key=="combat-review"
    if not active then trial=nil;if review then review.ResetSelection() end;if root then root:Hide() end;return end
    if not root then Build() end
    trial=nil
    if review then review.ResetSelection() end
    A.RefreshRecording();root:Show();Offset(0);Layout()
end
-- Exact local history navigation. Recheck availability at click time.
function A.OpenHistoryReview(historyID,owner,client)
    trial=nil
    local id=ns.Settings.FindAcademyReviewForHistory(historyID,owner,client)
    if not id or not ns.Navigation.SelectKey("review","combat-review") then return false end
    if not active or not review then return false end
    return review.OpenRecording(id)
end
function A.GetPageScroll()return hasReview and review and review.GetScroll and review.GetScroll() or scroll and scroll:GetVerticalScroll() or 0 end
function A.SetPageScroll(_,value)if hasReview and review and review.SetScroll then review.SetScroll(value) elseif scroll then Offset(value);bar:Refresh() end end
