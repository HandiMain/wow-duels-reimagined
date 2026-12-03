local _,ns=...
-- Single direct Review page; dashboard owns the timeline and review selection.
local S,W,C=ns.Style,ns.Widgets,ns.Style.color
local A={};ns.CombatReviewPage=A
local root,scroll,canvas,bar,status,empty,emptyTitle,emptyText,review,active,hasReview
local favoriteSample=false -- TEMPORARY S03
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
    root:HookScript("OnHide",function()if favoriteSample and review then favoriteSample=false;review.SetFavoriteSample(false) end end)
end
function A.RefreshRecording()
    if not root or not active then return end
    if favoriteSample then Layout();return end
    local record,revision,note=ns.Settings.GetAcademyReview()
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
-- TEMPORARY S03 VISUAL TEST: existing dashboard, isolated source.
function A.IsFavoritePreviewActive()return favoriteSample end
function A.ToggleFavoritePreview()
    if not active or not root then return end
    favoriteSample=not favoriteSample
    if favoriteSample then
        if not review then
            review=ns.CombatReviewDashboard.New(canvas,function()Offset(0);Layout()end)
            review.frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,0)
        end
        hasReview=true;empty:Hide();status:SetText("SAMPLE DATA")
        review.SetFavoriteSample(true);Layout()
    else
        review.SetFavoriteSample(false);A.RefreshRecording()
    end
end
function A.Show(key)
    active=key=="combat-review"
    if favoriteSample then favoriteSample=false;review.SetFavoriteSample(false) end
    if not active then if root then root:Hide() end;return end
    if not root then Build() end
    if review then review.ResetSelection() end
    A.RefreshRecording();root:Show();Offset(0);Layout()
end
function A.GetPageScroll()return hasReview and review and review.GetScroll and review.GetScroll() or scroll and scroll:GetVerticalScroll() or 0 end
function A.SetPageScroll(_,value)if hasReview and review and review.SetScroll then review.SetScroll(value) elseif scroll then Offset(value);bar:Refresh() end end
