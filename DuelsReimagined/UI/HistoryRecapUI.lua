local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local U={};ns.HistoryRecapUI=U
local S,C=ns.Style,ns.Style.color
local GREEN,RED={.49,.92,.30,1},{1,.28,.20,1}
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text);t:SetJustifyH(align or "CENTER");t:SetJustifyV("MIDDLE");t:SetWordWrap(false);return t
end
local function Put(t,p,x,y,w,h,value,color)
    Place(t,p,x,y,w,h)
    if S.ConstrainText then S.ConstrainText(t,w,h,9) end
    t:SetText(value or "");t:SetTextColor(unpack(color or C.text))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Button(p,label,fn)
    local b=S.Action(p,label,"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false})
    if ns.Localization then ns.Localization.Bind(b.label,label) end
    b:SetScript("OnClick",fn);return b
end
local function Enable(b,enabled,label)
    if enabled then b:Enable() else b:Disable() end
    b:SetAlpha(enabled and 1 or .5);b.label:SetText(L(label))
end
local function ClassName(class)
    return class and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class) or L("Class not recorded")
end
local function ClassColor(class)
    local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and {c.r,c.g,c.b,1} or C.text
end
local function Identity(parent)
    local f=CreateFrame("Frame",nil,parent)
    f.tint=f:CreateTexture(nil,"BACKGROUND");f.tint:SetColorTexture(1,1,1,1)
    f.crest=f:CreateTexture(nil,"ARTWORK");f.icon=f:CreateTexture(nil,"OVERLAY")
    f.name=Text(f,20,C.pale,"LEFT");f.class=Text(f,12,C.muted,"LEFT")
    function f.Paint(w,h,info,name,class,right,noFaction)
        local faction=not noFaction and info and info.faction or nil
        local r,g,b=.16,.13,.09
        if faction=="Alliance" then r,g,b=.12,.26,.48 elseif faction=="Horde" then r,g,b=.43,.11,.08 end
        Place(f.tint,f,0,0,w,h)
        -- Existing native gradient support; no new image or faction assumption.
        if f.tint.SetGradient and CreateColor then
            local edge=CreateColor(r,g,b,.6);local center=CreateColor(r,g,b,0)
            if not pcall(f.tint.SetGradient,f.tint,"HORIZONTAL",right and center or edge,right and edge or center) then f.tint:SetColorTexture(r,g,b,.22) end
        else f.tint:SetColorTexture(r,g,b,.22) end
        local icon=math.min(48,h-12)
        Place(f.crest,f,right and w-h-4 or 4,3,h-6,h-6)
        ns.ChallengesUI.PaintFaction(f.crest,faction);f.crest:SetAlpha(.18)
        Place(f.icon,f,right and w-icon-12 or 12,(h-icon)/2,icon,icon)
        local shown=ns.ClassMatchupsUI.PaintClassIcon(f.icon,class)
        if not shown then ns.Chrome.Sharp(f.icon);f.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark");f.icon:SetTexCoord(.07,.93,.07,.93);f.icon:Show() end
        local x=right and 10 or icon+22
        f.name:SetJustifyH(right and "RIGHT" or "LEFT");f.class:SetJustifyH(right and "RIGHT" or "LEFT")
        Put(f.name,f,x,8,w-icon-34,math.floor(h*.46),name,ClassColor(class))
        Put(f.class,f,x,math.floor(h*.53),w-icon-34,math.floor(h*.34),ClassName(class),C.muted)
    end
    return f
end
local function Metric(parent,label)
    local f=CreateFrame("Frame",nil,parent);f.label=Text(f,12,C.muted)
    if ns.Localization then ns.Localization.Bind(f.label,label) else f.label:SetText(label) end
    f.value=Text(f,20,C.pale);f.sub=Text(f,11,C.muted)
    return f
end
local function MetricLayout(f,w,h)
    Place(f.label,f,4,0,w-8,17);Place(f.value,f,4,17,w-8,math.max(14,h-32));Place(f.sub,f,4,h-16,w-8,16)
    if S.ConstrainText then S.ConstrainText(f.value,w-8,math.max(14,h-32),9);S.ConstrainText(f.sub,w-8,16,9) end
end
function U.Create(parent,actions)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local backing=S.Fill(f,C.body,"BACKGROUND");backing:SetAllPoints(f)
    S.Plate(f,"shellCopper",{corner=15,layer="ARTWORK",sublevel=1})
    local line= S.Fill(f,C.goldDim,"ARTWORK");line:SetAlpha(.55)
    local separators={S.Fill(f,C.goldDim,"ARTWORK"),S.Fill(f,C.goldDim,"ARTWORK")}
    for _,v in ipairs(separators) do v:SetAlpha(.35) end
    -- Integrate the outcome into the recap itself, without a second rim or plaque.
    local result=Text(f,22,C.pale);local elapsed=Text(f,18,C.pale);local caption=Text(f,10,C.muted)
    local own,opponent=Identity(f),Identity(f)
    local swords=ns.Chrome.Icon(f,"Hall")
    local rating,rival,recent=Metric(f,"Rating change"),Metric(f,"Lifetime vs opponent"),Metric(f,"Latest 5 encounters")
    recent.value:Hide();recent.sub:Hide()
    local cells={}
    for i=1,5 do local p=Panel(recent);p.label=Text(p,15,C.pale);cells[i]=p end
    local reason=Text(f,11,C.muted);reason:SetWordWrap(true)
    local narrativeTitle=Text(f,14,C.gold,"LEFT")
    local narrativeBody=Text(f,12,C.text,"LEFT");narrativeBody:SetWordWrap(true)
    local item,reviewKey,reviewOwner,reviewClient
    local profileButton=Button(f,"View Opponent Profile",function()if item then actions.profile(item.peer) end end)
    local rivalButton=Button(f,"View Rivalry",function()if item then actions.rival(item.peer) end end)
    local reviewButton
    reviewButton=Button(f,"Open Combat Review",function()
        if reviewKey and ns.CombatReviewPage then
            if not ns.CombatReviewPage.OpenHistoryReview(reviewKey,reviewOwner,reviewClient) then reviewButton:Hide() end
        end
    end)
    if ns.Tooltips then
        ns.Tooltips.Bind(profileButton,function(self)return ns.Tooltips.Context.History("profile",self:IsEnabled())end,true)
        ns.Tooltips.Bind(rivalButton,function(self)return ns.Tooltips.Context.History("rival",self:IsEnabled())end,true)
        ns.Tooltips.Bind(reviewButton,function()return ns.Tooltips.Context.History("review",true)end)
    end
    reviewButton:Hide()
    local function Actions(w,y,height,hasRecording)
        local count=hasRecording and 3 or 2
        local bw=math.min(255,(w-30-(count-1)*6)/count)
        local x=(w-count*bw-(count-1)*6)/2
        Place(profileButton,f,x,y,bw,height)
        Place(rivalButton,f,x+bw+6,y,bw,height)
        if hasRecording then Place(reviewButton,f,x+2*(bw+6),y,bw,height) end
        reviewButton:SetShown(hasRecording)
    end
    function f.BindWheel(wheel)
        for _,b in ipairs({f,profileButton,rivalButton,reviewButton}) do b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",function(_,delta)wheel(delta)end) end
    end
    function f.Paint(m,w,h,d,r,explanation,canProfile,noFaction,narrativeData)
        item=m
        narrativeTitle:Hide();narrativeBody:Hide()
        reviewKey,reviewOwner,reviewClient=nil,nil,nil
        local hasRecording=d.scope=="LOCAL" and ns.CombatReviewPage and ns.Settings.FindAcademyReviewForHistory
            and ns.Settings.FindAcademyReviewForHistory(m.id,d.me,d.client)~=nil
        if hasRecording then reviewKey,reviewOwner,reviewClient=m.id,d.me,d.client end
        local ownInfo=d.identities and d.identities[d.me]
        if d.scope=="LOCAL" and ns.Group.ReadCompetitiveIdentity then
            local v=ns.Group.ReadCompetitiveIdentity("player");if v and v.guid==d.me then ownInfo=v end
        end
        local info=m.identity
        local won,lost=m.outcome=="won",m.outcome=="lost"
        local outcome=L(won and "VICTORY" or lost and "DEFEAT" or m.outcome=="fled" and "RETREATED" or m.outcome=="they_fled" and "OPPONENT RETREATED" or "OUTCOME UNKNOWN")
        local color=won and GREEN or lost and RED or C.pale
        -- Normal window fits the full recap. On very small screens keep
        -- the result, explanation and existing navigation accessible.
        local tiny=h<176
        for _,region in ipairs({own,opponent,swords,caption,rating,rival,recent,line,separators[1],separators[2]}) do region:SetShown(not tiny) end
        if tiny then
            Put(result,f,8,4,w*.48-12,24,outcome,color)
            Put(elapsed,f,w*.48,2,w*.52-8,24,F("%s elapsed",ns.PersonalRecords.Format("longest",m.duration)),C.pale)
            Put(reason,f,8,29,w-16,math.max(15,h-63),explanation,C.muted)
            Actions(w,h-30,24,hasRecording)
            Enable(profileButton,canProfile,canProfile and "View Opponent Profile" or "Opponent profile unavailable")
            Enable(rivalButton,r~=nil,r and "View Rivalry" or "Rivalry unavailable")
            return
        end
        local compact=h<207
        local topH=compact and 52 or 73
        local midW=math.min(w*.30,220);local sideW=(w-midW-24)/2
        Place(own,f,8,7,sideW,topH);own.Paint(sideW,topH,ownInfo,L("You (current)"),ownInfo and ownInfo.class,false,noFaction)
        Place(opponent,f,w-sideW-8,7,sideW,topH);opponent.Paint(sideW,topH,info,info and (info.name or info.fullName) or L("Unknown opponent"),ns.HistoryRecap.Class(m),true,noFaction)
        local cx=(w-midW)/2
        Put(result,f,cx+4,compact and 5 or 9,midW-8,compact and 21 or 25,outcome,color)
        local icon=compact and 16 or 22
        local groupW=math.min(midW-8,132);local gx=(w-groupW)/2
        local durationY=compact and 26 or 35
        Place(swords,f,gx,durationY+(20-icon)/2,icon,icon)
        Put(elapsed,f,gx+icon+5,durationY,groupW-icon-5,20,ns.PersonalRecords.Format("longest",m.duration),C.pale)
        Put(caption,f,cx,compact and 46 or 57,midW,15,L("Elapsed (incl. countdown)"),C.muted)
        local my=topH+12;local mh=compact and 47 or 60;local mw=(w-32)/3
        Place(line,f,10,my-3,w-20,1)
        for i,v in ipairs(separators) do Place(v,f,8+i*(mw+8)-4,my+8,1,mh-16) end
        for i,p in ipairs({rating,rival,recent}) do Place(p,f,8+(i-1)*(mw+8),my,mw,mh);MetricLayout(p,mw,mh) end
        local confirmed=m.confirmed and not m.placement and type(m.before)=="number" and type(m.after)=="number" and type(m.delta)=="number"
        rating.value:SetText(confirmed and string.format("%+d",m.delta) or "—")
        rating.value:SetTextColor(unpack(confirmed and (m.delta>0 and GREEN or m.delta<0 and RED or C.pale) or C.muted))
        rating.sub:SetText(confirmed and F("%s to %s",ns.PersonalRecords.Format("rating",m.before),ns.PersonalRecords.Format("rating",m.after)) or L(m.placement and "Placement" or m.category=="Unranked" and "Unranked • No rating" or "No confirmed rating"))
        rival.value:SetText(r and ("|cff7deb4d"..F("%d W",r.wins).."|r / |cffff4733"..F("%d L",r.losses).."|r") or "—")
        rival.sub:SetText(r and F("%.1f%% win rate",r.rate*100) or L("No recorded rivalry"))
        local size=math.min(25,(mw-20)/5-3);local start=(mw-5*size-4*3)/2
        for i,p in ipairs(cells) do
            local e=r and r.recent[i]
            Place(p,recent,start+(i-1)*(size+3),20,size,math.min(25,mh-23));Place(p.label,p,0,0,size,math.min(25,mh-23))
            p.label:SetText(e and L(e.outcome=="won" and "W" or "L") or "—");p.label:SetTextColor(unpack(e and (e.outcome=="won" and GREEN or RED) or C.muted))
        end
        local by=h-34;Actions(w,by,26,hasRecording)
        Enable(profileButton,canProfile,canProfile and "View Opponent Profile" or "Opponent profile unavailable")
        Enable(rivalButton,r~=nil,r and "View Rivalry" or "Rivalry unavailable")
        local story=ns.Narrative and ns.Narrative.Duel(m,narrativeData or d)
        local textY=my+mh+2
        if story and by-textY>=78 then
            narrativeTitle:SetText(story.title);Place(narrativeTitle,f,12,textY,w-24,20)
            narrativeTitle:Show()
            narrativeBody:SetText(story.body);Place(narrativeBody,f,12,textY+20,w-24,32)
            narrativeBody:Show()
            if S.ConstrainText then S.ConstrainText(narrativeTitle,w-24,20,10);S.ConstrainText(narrativeBody,w-24,32,9) end
            textY=textY+54
        end
        Put(reason,f,8,textY,w-16,math.max(14,by-textY-2),explanation,C.muted)
    end
    return f
end
