local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
-- Single direct Review page; dashboard owns the timeline and review selection.
local S,W,C=ns.Style,ns.Widgets,ns.Style.color
local A={};ns.CombatReviewPage=A
local root,scroll,canvas,bar,status,empty,emptyTitle,emptyText,review,active,hasReview
local rehearsal
-- Temporary, explicit visual QA. Never pass the sample to Settings, the
-- recorder, the competitive ledger, or DualReview. No player data involved.
function A.MakeRehearsal(client)
    if client~="retail" and client~="forever" then return nil end
    local modern=client=="retail"
    local function Rows(source)
        local out={}
        for i,v in ipairs(source)do
            out[i]={ms=v[1],id=v[2],name=v[3],event=v[4] or "success",ref=v[5] or i}
        end
        return out
    end
    local mine=modern and {
        {1000,589,"Shadow Word: Pain"},{2200,8092,"Mind Blast","start",2},{3500,8092,"Mind Blast","success",2},
        {5000,228260,"Voidform"},{6200,335467,"Shadow Word: Madness"},{7700,8092,"Mind Blast"},
        {9300,17,"Power Word: Shield"},{10900,15487,"Silence"},{12600,8122,"Psychic Scream"},
        {14000,263165,"Void Torrent","channel_start",10},{14010,263165,"Void Torrent","success",10},
        {16000,263165,"Void Torrent","channel_stop",10},{17400,47585,"Dispersion"},
        {20700,2061,"Flash Heal","start",14},{21400,2061,"Flash Heal","interrupted",14},
        {23500,19236,"Desperate Prayer"},{25000,527,"Purify"},{26700,336126,"Gladiator's Medallion"},
        {28000,585,"Smite"},{29600,589,"Shadow Word: Pain"},{31800,8092,"Mind Blast"},
        {33500,17,"Power Word: Shield"},{35000,1706,"Levitate"},{37000,2147483000,"Spell 2147483000"}
    } or {
        {1000,589,"Shadow Word: Pain"},{2400,8092,"Mind Blast","start",2},{3700,8092,"Mind Blast","success",2},
        {5100,594,"Shadow Word: Pain"},{6400,8102,"Mind Blast"},{8200,17,"Power Word: Shield"},
        {9600,592,"Power Word: Shield"},{10900,8122,"Psychic Scream"},{12200,10797,"Starshards","channel_start",9},
        {12210,10797,"Starshards","success",9},{15300,10797,"Starshards","channel_stop",9},
        {16600,139,"Renew"},{18200,527,"Dispel Magic"},{19600,8092,"Mind Blast","start",14},
        {20500,8092,"Mind Blast","interrupted",14},{22400,2944,"Devouring Plague"},
        {24100,8102,"Mind Blast"},{25900,8124,"Psychic Scream"},{27800,585,"Smite"},
        {29600,5019,"Shoot"},{31000,594,"Shadow Word: Pain"},{33000,17,"Power Word: Shield"},
        {35000,1309595,"Shadow Word: Death"},{37000,2147483000,"Spell 2147483000"}
    }
    local theirs=modern and {
        {1600,133,"Fireball"},{4800,1953,"Blink"},{8500,2139,"Counterspell"},{12100,45438,"Ice Block"},
        {18800,212653,"Shimmer"},{21500,190319,"Combustion"},{26700,1953,"Blink"},{35000,2139,"Counterspell"}
    } or {
        {1500,133,"Fireball"},{4700,1953,"Blink"},{8100,118,"Polymorph"},{12400,2139,"Counterspell"},
        {17500,12824,"Polymorph"},{21300,122,"Frost Nova"},{27000,1953,"Blink"},{35200,2139,"Counterspell"}
    }
    local record={rehearsal=true,version=1,scope="LOCAL_TEST",state="Completed",client=client,outcome="won",
        elapsed=40000,rows=Rows(mine),failed=1,duplicates=0,restricted=0,omitted=0,unavailable=1,registered=0,
        evidence={class="PRIEST",opponentClass="MAGE",samples={},cooldowns={}}}
    for i,hp in ipairs({100,94,83,66,72,48,30,51,65,58,72,45,38,61,73,55,64,78,70,83,90})do
        record.evidence.samples[i]={ms=(i-1)*2000,health=hp,power=(i*17)%90,powerType=0}
    end
    local row=record.rows[7]
    record.evidence.cooldowns[1]={ms=row.ms,id=row.id,duration=12,onGCD=false,enabled=true}
    local pair={localCountdown=3,peerCountdown=3,localElapsed=40000,peerElapsed=40000,rows=Rows(theirs),restricted=0,omitted=0}
    return record,pair
end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,txt,size,color)
    local f=S.Text(p,L(txt),size,color);f:SetWordWrap(true);return f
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
local function Build()
    root=CreateFrame("Frame",nil,ns.Window.content);root:SetAllPoints();root:Hide()
    local title=Label(root,"Combat Review",27,C.pale);title:SetPoint("TOPLEFT",root,"TOPLEFT",24,-19)
    local sub=Label(root,"Review your recorded duels.",13,C.text);sub:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-3)
    local pill=CreateFrame("Frame",nil,root);pill:SetSize(174,24);pill:SetPoint("TOPRIGHT",root,"TOPRIGHT",-101,-25)
    S.Skin(pill,C.nav,{corner=10,edge=C.goldDim,shine=.12,shade=.12,rim=.75})
    status=Label(pill,"Personal recording",12,C.muted);status:SetPoint("TOPLEFT",pill,"TOPLEFT",6,-2);status:SetPoint("BOTTOMRIGHT",pill,"BOTTOMRIGHT",-6,2);status:SetJustifyH("CENTER");status:SetWordWrap(false);S.ConstrainText(status,162,20,10)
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
    root:HookScript("OnHide",function()
        if rehearsal then rehearsal=nil;if review then review.ResetSelection() end end
    end)
end
function A.RefreshRecording()
    if not root or not active then return end
    if rehearsal then
        if not review then
            review=ns.CombatReviewDashboard.New(canvas,function()Offset(0);Layout()end)
            review.frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,0)
        end
        hasReview=true;empty:Hide();status:SetText(L("SIMULATED TEST DATA"))
        review.SetRehearsal(rehearsal.record,rehearsal.pair)
        Layout();return
    end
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
        empty:Hide();status:SetText(L("Personal review"))
        review.SetRecord(record,revision,note)
        if root:IsVisible() and record.scope=="LOCAL" and record.state=="Completed"
            and ns.Feedback and ns.Feedback.Acknowledge then
            ns.Feedback.Acknowledge("combat-review-first-v1")
        end
    else
        if review then review.ResetSelection();review.frame:Hide() end
        empty:Show();status:SetText(L("Automatic duel review"))
    end
    Layout()
end
function A.Show(key)
    active=key=="combat-review"
    if not active then
        if rehearsal then rehearsal=nil;if review then review.ResetSelection() end end
        if root then root:Hide() end;return
    end
    if not root then Build() end
    if review then review.ResetSelection() end
    A.RefreshRecording();root:Show();Offset(0);Layout()
end
function A.StartRehearsal()
    if not active or not root or not root:IsVisible() then return false end
    local ok,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    if not ok or combat~=false then return false end
    local record,pair=A.MakeRehearsal(ns.Client.Kind())
    if not record then return false end
    if review then review.ResetSelection() end
    rehearsal={record=record,pair=pair}
    A.RefreshRecording();Offset(0);return true
end
function A.EndRehearsal()
    if not rehearsal then return false end
    rehearsal=nil
    if review then review.ResetSelection() end
    A.RefreshRecording();return true
end
-- Exact local history navigation. Recheck availability at click time.
function A.OpenHistoryReview(historyID,owner,client)
    local id=ns.Settings.FindAcademyReviewForHistory(historyID,owner,client)
    if not id or not ns.Navigation.SelectKey("review","combat-review") then return false end
    if not active or not review then return false end
    A.EndRehearsal();return review and review.OpenRecording(id) or false
end
-- Exact stored review, validated again on explicit navigation.
function A.OpenRecording(id)
    local record=ns.Settings.GetAcademyReviewByID(id)
    if not record or record.scope~="LOCAL" or record.state~="Completed" or
        record.client~=ns.Client.Kind() then return false end
    if not ns.Navigation.SelectKey("review","combat-review") or not active or not review then return false end
    A.EndRehearsal();return review and review.OpenRecording(id) or false
end
function A.GetPageScroll()return hasReview and review and review.GetScroll and review.GetScroll() or scroll and scroll:GetVerticalScroll() or 0 end
function A.SetPageScroll(_,value)if hasReview and review and review.SetScroll then review.SetScroll(value) elseif scroll then Offset(value);bar:Refresh() end end
