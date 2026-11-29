local _,ns=...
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
    b:SetScript("OnClick",fn);return b
end
local function Enable(b,enabled,label)
    if enabled then b:Enable() else b:Disable() end
    b:SetAlpha(enabled and 1 or .5);b.label:SetText(label)
end
local function ClassName(class)
    return class and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class) or "Class not recorded"
end
local function ClassColor(class)
    local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and {c.r,c.g,c.b,1} or C.text
end
local function Identity(parent)
    local f=Panel(parent)
    f.crest=f:CreateTexture(nil,"ARTWORK");f.icon=f:CreateTexture(nil,"OVERLAY")
    f.name=Text(f,20,C.pale,"LEFT");f.class=Text(f,12,C.muted,"LEFT")
    function f.Paint(w,h,info,name,class)
        local icon=math.min(48,h-10)
        Place(f.icon,f,8,(h-icon)/2,icon,icon)
        local shown=ns.ClassMatchupsUI.PaintClassIcon(f.icon,class)
        if not shown then ns.Chrome.Sharp(f.icon);f.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark");f.icon:SetTexCoord(.07,.93,.07,.93);f.icon:Show() end
        Place(f.crest,f,w-h-2,4,h-8,h-8)
        ns.ChallengesUI.PaintFaction(f.crest,info and info.faction);f.crest:SetAlpha(.27)
        local x=icon+15
        Put(f.name,f,x,3,w-x-h+8,math.floor(h*.55),name,ClassColor(class))
        Put(f.class,f,x,math.floor(h*.55),w-x-h+8,math.floor(h*.40),ClassName(class),C.muted)
    end
    return f
end
local function Metric(parent,label)
    local f=Panel(parent);f.label=Text(f,12,C.muted);f.label:SetText(label)
    f.value=Text(f,20,C.pale);f.sub=Text(f,11,C.muted)
    return f
end
local function MetricLayout(f,w,h)
    Place(f.label,f,4,0,w-8,17);Place(f.value,f,4,17,w-8,math.max(14,h-32));Place(f.sub,f,4,h-16,w-8,16)
    if S.ConstrainText then S.ConstrainText(f.value,w-8,math.max(14,h-32),9);S.ConstrainText(f.sub,w-8,16,9) end
end
function U.Create(parent,actions)
    local f=Panel(parent);f:Hide()
    local result=Text(f,22,C.pale);local elapsed=Text(f,18,C.pale);local caption=Text(f,10,C.muted)
    local own,opponent=Identity(f),Identity(f)
    local swords=ns.Chrome.Icon(f,"Hall")
    local rating,rival,recent=Metric(f,"Rating change"),Metric(f,"Lifetime vs opponent"),Metric(f,"Latest 5 encounters")
    recent.value:Hide();recent.sub:Hide()
    local cells={}
    for i=1,5 do local p=Panel(recent);p.label=Text(p,15,C.pale);cells[i]=p end
    local reason=Text(f,11,C.muted)
    local item
    local profileButton=Button(f,"View Opponent Profile",function()if item then actions.profile(item.peer) end end)
    local rivalButton=Button(f,"View Rivalry",function()if item then actions.rival(item.peer) end end)
    function f.Paint(m,w,h,d,r,explanation,canProfile)
        item=m
        local ownInfo=d.identities and d.identities[d.me]
        if d.scope=="LOCAL" and ns.Group.ReadCompetitiveIdentity then
            local v=ns.Group.ReadCompetitiveIdentity("player");if v and v.guid==d.me then ownInfo=v end
        end
        local info=m.identity
        local won,lost=m.outcome=="won",m.outcome=="lost"
        local outcome=won and "VICTORY" or lost and "DEFEAT" or m.outcome=="fled" and "RETREATED" or m.outcome=="they_fled" and "OPPONENT RETREATED" or "OUTCOME UNKNOWN"
        local color=won and GREEN or lost and RED or C.pale
        -- Normal window fits the full recap. On very small screens keep
        -- the result, explanation and existing navigation accessible.
        local tiny=h<176
        for _,region in ipairs({own,opponent,swords,caption,rating,rival,recent}) do region:SetShown(not tiny) end
        if tiny then
            Put(result,f,8,2,w*.48-12,24,outcome,color)
            Put(elapsed,f,w*.48,2,w*.52-8,24,ns.PersonalRecords.Format("longest",m.duration).." elapsed",C.pale)
            Put(reason,f,8,29,w-16,math.max(15,h-63),explanation,C.muted)
            local bw=math.min(255,(w-30)/2)
            Place(profileButton,f,w/2-bw-6,h-30,bw,24);Place(rivalButton,f,w/2+6,h-30,bw,24)
            Enable(profileButton,canProfile,canProfile and "View Opponent Profile" or "Opponent profile unavailable")
            Enable(rivalButton,r~=nil,r and "View Rivalry" or "Rivalry unavailable")
            return
        end
        local compact=h<207
        local topH=compact and 52 or 73
        local midW=math.min(w*.30,220);local sideW=(w-midW-24)/2
        Place(own,f,8,7,sideW,topH);own.Paint(sideW,topH,ownInfo,"You (current)",ownInfo and ownInfo.class)
        Place(opponent,f,w-sideW-8,7,sideW,topH);opponent.Paint(sideW,topH,info,info and (info.name or info.fullName) or "Unknown opponent",ns.HistoryRecap.Class(m))
        local cx=(w-midW)/2
        Put(result,f,cx,3,midW,compact and 22 or 26,outcome,color)
        local icon=compact and 18 or 28
        Place(swords,f,cx+3,compact and 25 or 32,icon,icon)
        Put(elapsed,f,cx+icon+5,compact and 24 or 30,midW-icon-10,23,ns.PersonalRecords.Format("longest",m.duration),C.pale)
        Put(caption,f,cx,compact and 46 or 56,midW,15,"Elapsed (incl. countdown)",C.muted)
        local my=topH+12;local mh=compact and 47 or 60;local mw=(w-32)/3
        for i,p in ipairs({rating,rival,recent}) do Place(p,f,8+(i-1)*(mw+8),my,mw,mh);MetricLayout(p,mw,mh) end
        local confirmed=m.confirmed and type(m.before)=="number" and type(m.after)=="number" and type(m.delta)=="number"
        rating.value:SetText(confirmed and string.format("%+d",m.delta) or "—")
        rating.value:SetTextColor(unpack(confirmed and (m.delta>0 and GREEN or m.delta<0 and RED or C.pale) or C.muted))
        rating.sub:SetText(confirmed and (ns.PersonalRecords.Format("rating",m.before).." to "..ns.PersonalRecords.Format("rating",m.after)) or (m.category=="Unranked" and "Unranked • No rating" or "No confirmed rating"))
        rival.value:SetText(r and ("|cff7deb4d"..r.wins.." W|r / |cffff4733"..r.losses.." L|r") or "—")
        rival.sub:SetText(r and string.format("%.1f%% win rate",r.rate*100) or "No recorded rivalry")
        local size=math.min(25,(mw-20)/5-3);local start=(mw-5*size-4*3)/2
        for i,p in ipairs(cells) do
            local e=r and r.recent[i]
            Place(p,recent,start+(i-1)*(size+3),20,size,math.min(25,mh-23));Place(p.label,p,0,0,size,math.min(25,mh-23))
            p.label:SetText(e and (e.outcome=="won" and "W" or "L") or "—");p.label:SetTextColor(unpack(e and (e.outcome=="won" and GREEN or RED) or C.muted))
        end
        local by=h-34;local bw=math.min(255,(w-30)/2)
        Place(profileButton,f,w/2-bw-6,by,bw,26);Place(rivalButton,f,w/2+6,by,bw,26)
        Enable(profileButton,canProfile,canProfile and "View Opponent Profile" or "Opponent profile unavailable")
        Enable(rivalButton,r~=nil,r and "View Rivalry" or "Rivalry unavailable")
        Put(reason,f,8,my+mh+2,w-16,math.max(14,by-my-mh-4),explanation,C.muted)
    end
    return f
end
