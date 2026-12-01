local _,ns=...
-- Academy presentation and routing. The review module renders validated diagnostic data.
local S,W,C=ns.Style,ns.Widgets,ns.Style.color
local A={};ns.AcademyUI=A
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\AcademyArt.png"
local sections={
    {key="combat-review",title="Combat Review",detail="Review your recorded spell timeline, cast events and locally observed combat details.",action="Open Review",empty="No combat reviews yet",why="Automatic recording is disabled. You can try the personal recorder through its one-duel diagnostic test."},
    {key="class-mastery",title="Class Mastery",detail="Learn your class abilities, offensive combinations, defensives and dueling techniques.",action="Open Handbook",empty="No lessons available yet",why="Class lessons will be added after client-specific ability research."},
    {key="counterplay",title="Counterplay",detail="Study dangerous enemy abilities, matchup strategies and ways to respond.",action="Browse Matchups",empty="No matchup lessons available yet",why="Research-based matchup lessons are not available in this build."},
    {key="training-journal",title="Training Journal",detail="Keep personal notes, set goals and focus your practice on specific skills.",action="Open Journal",empty="Training journal not available yet",why="Notes and personal goals will be added in a later Academy update."},
}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Label(p,txt,size,color)
    local f=S.Text(p,txt,size,color);f:SetWordWrap(true);return f
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    return f
end
local function Button(p,txt,key)
    local b=S.Action(p,txt,"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,dark=C.window,corner=12,shine=.36,shade=.24,rim=.96,hover=C.gold,text=C.text,fontSize=14,minimumFont=10,tooltip=false})
    b:SetScript("OnClick",function() if ns.Navigation then ns.Navigation.SelectKey("academy",key) end end)
    return b
end
local function Art(p,index)
    local t=p:CreateTexture(nil,"ARTWORK");t:SetTexture(ART);ns.Chrome.Sharp(t)
    local col=(index-1)%2;local row=math.floor((index-1)/2)
    t:SetTexCoord(col*.5,(col+1)*.5,row*96/256,(row+1)*96/256)
    return t
end
local function SmallArt(p,index)
    local t=p:CreateTexture(nil,"ARTWORK");t:SetTexture(ART);ns.Chrome.Sharp(t)
    local x=index==1 and 20 or 432
    t:SetTexCoord(x/512,(x+60)/512,420/512,480/512)
    return t
end
-- Pure geometry, independent of live game data. Two columns, bounded text and scroll on small windows.
local function Geometry(w)
    w=math.max(1,w);local gap=12;local columns=w>=620 and 2 or 1
    local cw=(w-gap*(columns-1))/columns
    local h=cw<400 and 202 or 184
    local art=math.min(190,math.max(80,cw*.39))
    local x=art+12;local tw=math.max(1,cw-x-14)
    local rows=math.ceil(4/columns);local bottom=rows*(h+gap)
    return {gap=gap,columns=columns,cw=cw,h=h,art=art,x=x,tw=tw,bottom=bottom,total=bottom+math.ceil(2/columns)*108}
end
local root,scroll,canvas,bar,title,sub,status,statusPill,rule,overview,empty,emptyTitle,emptyText,back,testButton,cards,lower,active,review,hasReview,master
local function Offset(v)
    if not scroll then return end
    scroll:SetVerticalScroll(math.max(0,math.min(math.max(0,canvas:GetHeight()-scroll:GetHeight()),tonumber(v) or 0)))
end
local function Layout()
    if not active or not root then return end
    local width=scroll:GetWidth();if width<=1 then return end
    canvas:SetWidth(width)
    if active=="overview" then
        local g=Geometry(width)
        overview:SetSize(width,g.total);canvas:SetHeight(g.total)
        for i,c in ipairs(cards) do
            local col=(i-1)%g.columns;local row=math.floor((i-1)/g.columns)
            At(c.frame,overview,col*(g.cw+g.gap),row*(g.h+g.gap),g.cw,g.h)
            local ah=g.art*.75
            At(c.art,c.frame,4,(g.h-ah)*.5,g.art,ah)
            At(c.title,c.frame,g.x,10,g.tw,30);S.ConstrainText(c.title,g.tw,30,14)
            At(c.desc,c.frame,g.x,46,g.tw,g.h-94);c.desc:SetJustifyV("TOP")
            At(c.button,c.frame,g.x,g.h-41,math.min(172,g.tw),30)
        end
        for i,c in ipairs(lower) do
            local col=(i-1)%g.columns;local row=math.floor((i-1)/g.columns)
            At(c.frame,overview,col*(g.cw+g.gap),g.bottom+row*108,g.cw,96)
            local bw=math.min(132,g.cw*.39)
            At(c.art,c.frame,11,9,26,26)
            At(c.title,c.frame,43,9,g.cw-bw-61,25);S.ConstrainText(c.title,g.cw-bw-61,25,12)
            At(c.button,c.frame,g.cw-bw-12,9,bw,25)
            At(c.desc,c.frame,13,43,g.cw-26,40)
        end
    elseif active=="class-mastery" and master then
        canvas:SetHeight(master.Layout(width))
    elseif active=="combat-review" and hasReview and review then
        canvas:SetHeight(review.Layout(width,scroll:GetHeight()))
    else
        canvas:SetHeight(math.max(220,scroll:GetHeight()))
        At(empty,canvas,0,0,width,218)
        At(emptyTitle,empty,18,38,width-36,34);emptyTitle:SetJustifyH("CENTER")
        At(emptyText,empty,24,80,width-48,62);emptyText:SetJustifyH("CENTER")
        if active=="combat-review" then
            At(back,empty,(width-340)/2,155,164,30)
            At(testButton,empty,(width-340)/2+176,155,164,30)
        else
            At(back,empty,(width-164)/2,155,164,30)
        end
    end
    Offset(scroll:GetVerticalScroll());bar:Refresh()
end
local function Build()
    root=CreateFrame("Frame",nil,ns.Window.content);root:SetAllPoints();root:Hide()
    title=Label(root,"Duelist Academy",27,C.pale);title:SetPoint("TOPLEFT",root,"TOPLEFT",24,-19)
    sub=Label(root,"Learn, practice, and improve.",13,C.text);sub:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-3)
    statusPill=CreateFrame("Frame",nil,root);statusPill:SetSize(174,24);statusPill:SetPoint("TOPRIGHT",root,"TOPRIGHT",-101,-25)
    S.Skin(statusPill,C.nav,{corner=10,edge=C.goldDim,shine=.12,shade=.12,rim=.75})
    status=Label(statusPill,"Local | Recording disabled",12,C.muted);status:SetPoint("TOPLEFT",statusPill,"TOPLEFT",6,-2);status:SetPoint("BOTTOMRIGHT",statusPill,"BOTTOMRIGHT",-6,2);status:SetJustifyH("CENTER");status:SetWordWrap(false);S.ConstrainText(status,162,20,10)
    rule=ns.Chrome.Divider(root,430,14);rule:SetPoint("TOPLEFT",root,"TOPLEFT",24,-65);rule:SetPoint("TOPRIGHT",root,"TOPRIGHT",-24,-65)
    scroll=CreateFrame("ScrollFrame",nil,root);scroll:SetPoint("TOPLEFT",root,"TOPLEFT",22,-82);scroll:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",-30,15)
    scroll:EnableMouseWheel(true);if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
    canvas=CreateFrame("Frame",nil,scroll);canvas:SetSize(1,1);scroll:SetScrollChild(canvas)
    bar=W.ScrollBar(root,function()return scroll:GetHeight(),canvas:GetHeight(),scroll:GetVerticalScroll() end,Offset)
    bar:ClearAllPoints();bar:SetPoint("TOPLEFT",scroll,"TOPRIGHT",3,0);bar:SetPoint("BOTTOMLEFT",scroll,"BOTTOMRIGHT",3,0)
    overview=CreateFrame("Frame",nil,canvas);overview:SetPoint("TOPLEFT",canvas,"TOPLEFT");cards={};lower={}
    for i,d in ipairs(sections) do
        local f=Panel(overview)
        cards[i]={frame=f,art=Art(f,i),title=Label(f,d.title,21,C.pale),desc=Label(f,d.detail,13,C.text),button=Button(f,d.action,d.key)}
        if cards[i].desc.SetSpacing then cards[i].desc:SetSpacing(2) end
    end
    for i,d in ipairs({{"Latest Review","No recorded reviews yet.","Open Review","combat-review"},{"Class Mastery","Explore your specialization guide.","Open Handbook","class-mastery"}}) do
        local f=Panel(overview)
        lower[i]={frame=f,art=SmallArt(f,i),title=Label(f,d[1],19,C.pale),desc=Label(f,d[2],13,C.muted),button=Button(f,d[3],d[4])}
    end
    empty=Panel(canvas);empty:Hide()
    emptyTitle=Label(empty,"",22,C.pale);emptyText=Label(empty,"",14,C.muted)
    back=Button(empty,"Back to Academy","overview")
    testButton=Button(empty,"Recorder Test","combat-review")
    testButton:SetScript("OnClick",function()ns.CombatProbeUI.Open(nil,"recorder")end)
    testButton:Hide()
    scroll:SetScript("OnMouseWheel",function(_,delta)Offset(scroll:GetVerticalScroll()-delta*42);bar:Refresh()end)
    scroll:HookScript("OnSizeChanged",Layout)
    root:HookScript("OnShow",function() A.RefreshRecording() end)
end
function A.RefreshRecording()
    if not root or not active then return end
    local record,revision,note=ns.Settings.GetAcademyReview()
    hasReview=record~=nil
    if hasReview then
        local outcomes={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown result"}
        lower[1].desc:SetText((record.client=="retail" and "Retail" or "Forever").." • "..(outcomes[record.outcome] or "Unknown result").." • "..string.format("%.2fs",record.elapsed/1000).."\n"..#record.rows.." recorded events • Local test")
    else
        lower[1].desc:SetText("No recorded reviews yet.")
    end
    if active=="combat-review" and hasReview then
        if not review then
            review=ns.CombatReviewDashboard.New(canvas,function()Offset(0);Layout()end)
            review.frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,0)
        end
        empty:Hide()
        status:SetText("Local test recording")
        review.SetRecord(record,revision,note)
    else
        if review then
            if not hasReview then review.SetRecord(nil) else review.frame:Hide() end
        end
        if active=="combat-review" then empty:Show() end
        status:SetText("Local | Recording disabled")
    end
    if statusPill then statusPill:SetShown(active~="class-mastery") end
    Layout()
end
function A.Show(key)
    active=key
    if not key then if master then master.frame:Hide() end;if root then root:Hide() end;return end
    if not root then Build() end
    local selected
    for _,d in ipairs(sections) do if d.key==key then selected=d;break end end
    if not selected then active="overview" end
    title:SetText(selected and selected.title or "Duelist Academy")
    sub:SetText(selected and "Duelist Academy" or "Learn, practice, and improve.")
    overview:SetShown(not selected);empty:SetShown(selected~=nil and active~="class-mastery")
    if active=="class-mastery" then
        if not master then master=ns.ClassMasteryUI.New(canvas,function(reset)if reset then Offset(0) end;Layout()end);master.frame:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,0) end
        master.Open()
    elseif master then master.frame:Hide() end
    testButton:SetShown(key=="combat-review")
    if selected then emptyTitle:SetText(selected.empty);emptyText:SetText(selected.why) end
    A.RefreshRecording();root:Show();Offset(0);Layout()
end
function A.GetPageScroll()return scroll and scroll:GetVerticalScroll() or 0 end
function A.SetPageScroll(_,value)if scroll then Offset(value);bar:Refresh() end end
function A.RunSelfTest()
    for _,w in ipairs({300,620,740,800,960,1280}) do
        local g=Geometry(w)
        assert(g.cw>0 and g.tw>0 and g.total>g.bottom,"invalid Academy geometry")
        assert(g.x+g.tw+14<=g.cw+.01,"card text exceeds bounds")
        assert(g.columns*g.cw+(g.columns-1)*g.gap<=w+.01,"card row exceeds viewport")
        assert(g.h-94>0,"description has no space")
        assert(4+g.art<=g.x,"art overlaps text")
        assert(g.art*.75<=g.h-16,"art exceeds card")
        assert(g.cw-math.min(132,g.cw*.39)-61>0,"lower heading has no space")
    end
    return true
end
if ns.Diagnostics then ns.Diagnostics.Register("Academy layout geometry","health",function()
    local ok,result=pcall(A.RunSelfTest);return ok and result and "PASS" or "FAIL",ok and "Layout bounds only; in-game appearance not verified" or tostring(result)
end) end
