local _,ns=...
local U={};ns.AchievementUI=U
local S,C,W=ns.Style,ns.Style.color,ns.Widgets
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelAchievementArt.png"
local FRAMED_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\AchievementFramedArt.png"
local COMMON_FRAME="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\AchievementCommonFrame.png"
local tourSlots={tourbegin=0,tourfinal=1,tourwin=2,tourreign=3,toursweep=4,tourarena=5,tourhost=6,tourveteran=7,tourlegend=8}
local expansionSlots={rematch=10,familiar=11,eternalrival=12,regular=13,wayoflife=14,nemesis=15,revenge=16,rankedrivals=17,
    tourcontender=18,tourbacktoback=19,tourstalwart=20,tourceremonies=21,tourgrandhost=22,tourbigstage=23,tourpath=24,collector=25}
local rims=setmetatable({},{__mode="k"})
local BADGE_MASK="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\AchievementBadgeMask.tga"
local badgeMasks=setmetatable({},{__mode="k"})
-- Original badge and ornamental rim share one silhouette mask. Keep
-- interior shading, but never let opaque atlas corners cover the UI.
local function MaskBadge(t,parent)
    parent=parent or (t.GetParent and t:GetParent())
    if not parent or not parent.CreateMaskTexture or not t.AddMaskTexture or not t.RemoveMaskTexture then return end
    local entry=badgeMasks[t]
    if not entry then
        local ok,mask=pcall(function()
            local m=parent:CreateMaskTexture()
            m:SetTexture(BADGE_MASK,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(t)
            return m
        end)
        if not ok or not mask then return end
        entry={mask=mask};badgeMasks[t]=entry
    end
    if not entry.applied then
        local ok=pcall(t.AddMaskTexture,t,entry.mask)
        entry.applied=ok
    end
    local rim=rims[t]
    if rim and rim.AddMaskTexture and entry.rim~=rim then
        if pcall(rim.AddMaskTexture,rim,entry.mask) then entry.rim=rim end
    end
end
local function ClearBadgeMask(t)
    local entry=badgeMasks[t]
    if entry and entry.applied then
        if pcall(t.RemoveMaskTexture,t,entry.mask) then entry.applied=false end
    end
end
local colors={{.65,.65,.65,1},{.42,.85,.28,1},{.34,.68,1,1},{.73,.38,1,1},{1,.65,.16,1}}
-- Stable artwork keys, independent of catalogue ordering or unlock logic.
local iconSlots={
    begin=0,first=1,tested=2,rising=3,seasoned=4,born=5,thousand=6,
    double=7,spree=8,unstoppable=9,untouchable=10,perfection=11,
    placement=12,aspirant=13,contender=14,veteran=15,duelist=16,master=17,grandmaster=18,rated=19,
    meet=20,challenger=21,fearless=22,conqueror=23,giant=24,
    dedicated=25,warveteran=26,addict=27,eternal=28,legend=29,
}
local HIDDEN_SLOT=35
local function Sample(t,x,y,w,h)
    t:SetTexture(ART)
    t:SetTexCoord((x+.5)/1024,(x+w-.5)/1024,(y+.5)/1024,(y+h-.5)/1024)
end
-- One authored border, identical for every badge. The expansion atlas has
-- the same frame baked in; older illustrations use the shared transparent rim.
-- Never show an entire unrelated badge underneath the new center.
local function FrameOverlay(t,parent)
    local rim=rims[t]
    if not rim and parent then
        rim=parent:CreateTexture(nil,"OVERLAY",nil,4)
        ns.Chrome.Sharp(rim);rim:SetTexture(COMMON_FRAME)
        rim:SetTexCoord(0,1,0,1);rim:Hide();rims[t]=rim
    end
    return rim
end
local function HideFrame(t)
    local rim=rims[t];if rim then rim:Hide() end
end
local function ShowFrame(t,parent)
    local rim=FrameOverlay(t,parent)
    if not rim then return end
    MaskBadge(t,parent)
    rim:ClearAllPoints();rim:SetAllPoints(t)
    rim:SetVertexColor(1,1,1,1);rim:Show()
end
local function PaintIcon(t,slot,parent)
    -- Inset sample suppresses the old outer frame; the new rim covers its
    -- remaining perimeter while retaining each original illustration.
    Sample(t,(slot%6)*128+8,math.floor(slot/6)*128+8,112,112)
    ShowFrame(t,parent)
end
local function Framed(t,slot,parent)
    HideFrame(t);MaskBadge(t,parent)
    local x,y=(slot%8)*128,math.floor(slot/8)*128
    t:SetTexture(FRAMED_ART)
    t:SetTexCoord((x+.5)/1024,(x+127.5)/1024,(y+.5)/512,(y+127.5)/512)
end
local challengeIcons={["challenge-d21"]="INV_Misc_Book_09",["challenge-w9"]="INV_Helmet_06",["challenge-d100"]="INV_Sword_48",["challenge-w36"]="INV_Misc_Book_11",["challenge-d400"]="INV_BannerPVP_02",["challenge-w78"]="INV_Sword_2H_ArcaniteChampion"}
local function ChallengeIcon(t,icon,parent)
    t:SetTexture("Interface\\Icons\\"..icon);t:SetTexCoord(.07,.93,.07,.93);ShowFrame(t,parent)
end
function U.PaintAchievementIcon(t,id,hidden,parent)
    if not hidden and challengeIcons[id] then
        local art=ns.ChallengesUI
        if art and art.IsReward(id) then HideFrame(t);ClearBadgeMask(t);art.PaintReward(t,id)
        else ChallengeIcon(t,challengeIcons[id],parent) end
        return
    end
    local slot=not hidden and (tourSlots[id] or expansionSlots[id])
    if slot then Framed(t,slot,parent);return end
    PaintIcon(t,hidden and HIDDEN_SLOT or iconSlots[id] or HIDDEN_SLOT,parent)
end
local function CategoryIcon(t,cat,index)
    if cat=="Tournaments" then Framed(t,9)
    elseif cat=="Challenges" then
        if ns.ChallengesUI then HideFrame(t);ClearBadgeMask(t);ns.ChallengesUI.PaintCategory(t)
        else ChallengeIcon(t,"INV_Misc_Book_09") end
    else PaintIcon(t,29+index) end
end
local function CollectionIcon(t)
    Sample(t,794,154,80,80);ShowFrame(t)
end
local function TintFrame(t,value)
    local rim=rims[t];if rim then rim:SetVertexColor(value,value,value,1) end
end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Crop(p,layer,sub,x,y,w,h)
    local t=p:CreateTexture(nil,layer,nil,sub);ns.Chrome.Sharp(t)
    Sample(t,x,y,w,h);return t
end
local function Label(p,txt,size,color,align)
    local f=S.Text(p,txt,size,color);f:SetJustifyH(align or "LEFT");f:SetJustifyV("MIDDLE");f:SetWordWrap(false);return f
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);f.skin=S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.12,rim=.8});return f
end
local function Icon(p)
    local t=p:CreateTexture(nil,"ARTWORK",nil,2);ns.Chrome.Sharp(t);FrameOverlay(t,p);return t
end
local function Button(p,fn)
    local b=CreateFrame("Button",nil,p);local plate=S.Plate(b,"dark",{corner=8})
    b.label=Label(b,"",14,C.pale,"CENTER");b:SetScript("OnClick",fn)
    -- Same separate chosen/hover/press layers and durations as main navigation.
    -- Motion owns reduced-motion behavior. Render never restarts an unchanged tween.
    local M=ns.Motion
    local selected=S.FeedbackOverlay(b,{corner=10,inset=2,fill=C.goldDim,edge=C.gold,shine=.46,rim=.86})
    local hover=S.FeedbackOverlay(b,{corner=10,inset=2,fill=C.gold,edge=C.gold,shine=.67,rim=.75})
    selected:SetAlpha(0);hover:SetAlpha(0)
    b.achievementSelected=selected;b.achievementHover=hover
    b:SetScript("OnEnter",function()M.Fade(hover,b.chosen and .16 or .42,M.Duration("quick"))end)
    b:SetScript("OnLeave",function()M.Fade(hover,0,M.Duration("gentle"))end)
    W.PressFeedback(b,hover,{corner=11,hoverAlpha=.25,clickAlpha=.52})
    function b.Active(on)
        if b.chosen==on then return end
        local initial=b.chosen==nil
        b.chosen=on
        if plate and plate.SetStyle then plate:SetStyle(on and "gold" or "dark") end
        if initial then M.Stop(selected,on and .13 or 0)
        else M.Fade(selected,on and .13 or 0,.18);M.Fade(hover,0,.13) end
    end
    function b.ResetMotion()
        M.Stop(hover,0);M.Stop(selected,b.chosen and .13 or 0)
        if b._duelsPressFlash then M.Stop(b._duelsPressFlash,0) end
    end
    b:HookScript("OnHide",b.ResetMotion)
    return b
end
local view
if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterDeferredUIRoot then ns.DiagnosticAudit.RegisterDeferredUIRoot("Achievements") end
local function BuildPage()
local page=CreateFrame("Frame",nil,ns.Window.content)
page:SetPoint("TOPLEFT",ns.Window.content,"TOPLEFT",22,-17);page:SetPoint("BOTTOMRIGHT",ns.Window.content,"BOTTOMRIGHT",-22,14)
page:Hide()
if page.SetClipsChildren then page:SetClipsChildren(true) end
local hero=Crop(page,"ARTWORK",1,778,154,112,80)
local title=Label(page,"Achievements",26,C.pale)
local subtitle=Label(page,"Prove your dueling skill and earn unique achievements.",13,C.text)
local pointsPanel=CreateFrame("Frame",nil,page)
local pointsPlaque=Crop(pointsPanel,"ARTWORK",1,0,784,384,126);pointsPlaque:SetAllPoints(pointsPanel)
local pointsTitle=Label(pointsPanel,"Achievement Points",13,C.pale,"CENTER")
local points=Label(pointsPanel,"0",29,C.pale,"CENTER")
local status=Label(page,"",11,C.muted)
local showcaseCount=Label(page,"Showcase: 0 / 3",12,C.gold,"RIGHT")
local left=Panel(page);local categoryTitle=Label(left,"All Achievements",18,C.pale)
local categoryEmblem=Icon(left)
local list=CreateFrame("Frame",nil,page);if list.SetClipsChildren then list:SetClipsChildren(true) end
local empty=Label(list,"No achievements in this category",15,C.muted,"CENTER");empty:SetAllPoints(list);empty:Hide()
local tabs,filters,rows={}, {}, {}
local category="All";local offset,visible,total=0,1,0
local rowStep=143
local data,shown=false,false
local showcaseModel
-- Presentation-only baseline for this visible page; no rewards or saved state.
local seenScope,seenEarned
local Render
local function Select(cat)
    category=cat;offset=0;Render()
end
for i,cat in ipairs(ns.Achievements.Categories) do
    local key=cat;local b=Button(page,function()Select(key)end);b.icon=Icon(b);CategoryIcon(b.icon,cat,i)
    b.count=Label(b,"",12,C.text,"CENTER");tabs[i]=b
end
local all={"All"};for _,cat in ipairs(ns.Achievements.Categories) do all[#all+1]=cat end
for i,cat in ipairs(all) do
    local key=cat;local b=Button(left,function()Select(key)end);b.icon=Icon(b)
    if i==1 then CollectionIcon(b.icon) else CategoryIcon(b.icon,cat,i-1) end
    filters[i]=b
end
local function StopSweep(f)
    local sweep=f.completionSweep
    ns.Motion.Stop(sweep)
    sweep.left:Hide();sweep.right:Hide();sweep.bar:Hide()
end
local function ReducedMotion()
    return ns.Settings and ns.Settings.Get and ns.Settings.Get("reduceMotion")==true
end
local function SweepHalf(f,reverse)
    local t=f:CreateTexture(nil,"OVERLAY",nil,5)
    ns.Chrome.Sharp(t)
    t:SetColorTexture(1,.75,.30,.11)
    if type(t.SetGradient)=="function" and type(CreateColor)=="function" then
        local clear,lit=CreateColor(1,.75,.30,0),CreateColor(1,.75,.30,.24)
        if not pcall(t.SetGradient,t,"HORIZONTAL",reverse and lit or clear,reverse and clear or lit) then
            t:SetColorTexture(1,.75,.30,.11)
        end
    end
    t:Hide();return t
end
local function StartSweep(f)
    StopSweep(f)
    if ReducedMotion() or not f:IsVisible() then return end
    local sweep=f.completionSweep
    ns.Motion.Value(sweep,0,1,.62,function(_,p)
        if p>=1 or ReducedMotion() or not f:IsVisible() then StopSweep(f);return end
        local w,h=f:GetWidth(),f:GetHeight()
        local half=math.max(18,math.min(46,w*.075))
        local center=2-half+(w-4+2*half)*p
        local alpha=math.min(1,p*8,(1-p)*8)
        local function Half(t,a,b)
            local left,right=math.max(2,a),math.min(w-2,b)
            if right-left>=1 and h>4 then
                Place(t,f,left,2,right-left,h-4);t:SetAlpha(alpha);t:Show()
            else t:Hide() end
        end
        Half(sweep.left,center-half,center)
        Half(sweep.right,center,center+half)
        sweep.bar:SetAlpha(.24*math.sin(math.pi*p))
        sweep.bar:Show()
    end)
end
local function Row()
    local f=Panel(list);f.icon=Icon(f)
    f.name=Label(f,"",16,C.pale);f.desc=Label(f,"",12,C.text)
    f.reward=Label(f,"",12,C.gold)
    f.cosmetic=Label(f,"",12,C.gold);f.cosmetic:SetWordWrap(true)
    f.track=Panel(f);f.fill=f.track:CreateTexture(nil,"ARTWORK",nil,2)
    f.fill:SetColorTexture(1,.73,.25,1);f.counter=Label(f.track,"",12,C.text,"CENTER")
    f.counter:SetAllPoints(f.track)
    local barLight=f.track:CreateTexture(nil,"OVERLAY",nil,1)
    barLight:SetAllPoints(f.fill);barLight:SetColorTexture(1,.84,.40,1);barLight:Hide()
    f.completionSweep={left=SweepHalf(f,false),right=SweepHalf(f,true),bar=barLight}
    f:HookScript("OnHide",StopSweep)
    f.medallion=Crop(f,"ARTWORK",1,768,274,128,92)
    f.points=Label(f,"",21,C.pale,"CENTER");f.pointsLabel=Label(f,"Points",11,C.text,"CENTER")
    f.state=Label(f,"",12,C.pale,"CENTER");f.when=Label(f,"",11,C.muted,"CENTER")
    f.pin=ns.AchievementShowcaseUI.CreatePin(f,function()
        Render()
        if ns.CompetitiveUI and ns.CompetitiveUI.RefreshPlayerShowcase then ns.CompetitiveUI.RefreshPlayerShowcase() end
    end)
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,d)U.SetPageScroll(nil,offset-(d>0 and 1 or -1))end)
    f:Hide();return f
end
local MAX_VISIBLE_ROWS=18
local bar=W.ScrollBar(list,function()return visible,total,offset end,function(v)U.SetPageScroll(nil,v)end,{rowPixels=function()return rowStep end,rowGap=5})
list:EnableMouseWheel(true);list:SetScript("OnMouseWheel",function(_,d)U.SetPageScroll(nil,offset-(d>0 and 1 or -1))end)
local function Paint(f,r,w,h)
    if f.sweepID~=r.id or f.sweepScope~=data.scope or not r.earned or r.unavailable or r.testOnly then
        StopSweep(f)
    end
    f.sweepID,f.sweepScope=r.id,data.scope
    local color=r.earned and C.gold or colors[r.rarity] or C.gold
    if r.unavailable or r.progress==0 then color=C.muted end
    local rim=f.skin and f.skin.groups and f.skin.groups[4]
    if rim then for _,t in ipairs(rim.regions) do t:SetVertexColor(color[1],color[2],color[3],1) end end
    local sz=h-10;Place(f.icon,f,5,5,sz,sz)
    U.PaintAchievementIcon(f.icon,r.id,r.hidden)
    local locked=r.unavailable or (not r.earned and r.progress==0)
    -- Keep authored metal and colored silhouettes readable even when locked.
    -- The existing state text and subdued rim distinguish unavailable rows.
    f.icon:SetDesaturated(false)
    f.icon:SetVertexColor(locked and .86 or 1,locked and .86 or 1,locked and .86 or 1,1)
    TintFrame(f.icon,locked and .86 or 1)
    local x=sz+17;local stateW=w>=530 and 130 or 90
    local pX=w-stateW-81
    local textW=math.max(55,pX-x-10)
    f.name:SetText(r.title);f.name:SetTextColor(unpack(r.earned and C.pale or color))
    f.desc:SetText(r.description);f.desc:SetWordWrap(h>=82)
    local reward=ns.DuelistTitles and ns.DuelistTitles.Reward(r.id)
    local cosmetic=ns.DuelistCollections and ns.DuelistCollections.Rewards(r.id)
    Place(f.name,f,x,5,textW,22);Place(f.desc,f,x,28,textW,reward and 28 or h>=82 and 28 or 18)
    f.reward:SetShown(reward~=nil)
    f.reward:SetText(reward and ("Unlocks title: "..reward) or "")
    f.reward:SetTextColor(unpack(r.earned and not r.testOnly and data.scope=="LOCAL" and C.gold or C.muted))
    Place(f.reward,f,x,h-(cosmetic and 76 or 42),textW,18)
    f.cosmetic:SetShown(cosmetic~=nil)
    f.cosmetic:SetText(cosmetic and ("Unlocks "..cosmetic) or "")
    f.cosmetic:SetTextColor(unpack(r.earned and not r.testOnly and data.scope=="LOCAL" and C.gold or C.muted))
    Place(f.cosmetic,f,x,h-56,textW,32)
    Place(f.track,f,x,h-23,textW,16)
    local progress=r.progress/r.target
    Place(f.fill,f.track,3,3,math.max(1,(textW-6)*progress),10)
    f.fill:SetColorTexture(color[1],color[2],color[3],1);f.fill:SetShown(progress>0 and not r.unavailable)
    f.counter:SetText(r.unavailable and "Unavailable" or r.hidden and "?" or r.progress.." / "..r.target)
    -- A single sculpted open wreath; no baked-in shield, label or number.
    local medW=math.min(81,(h-6)*128/92)
    local medH=medW*92/128
    local medY=(h-medH)/2
    Place(f.medallion,f,pX+(81-medW)/2,medY,medW,medH)
    f.medallion:SetDesaturated(locked)
    f.medallion:SetVertexColor(locked and .91 or 1,locked and .91 or 1,locked and .91 or 1,1)
    Place(f.points,f,pX+12,medY+3,57,25);Place(f.pointsLabel,f,pX+12,medY+25,57,15)
    f.points:SetText(tostring(r.points));f.points:SetTextColor(unpack(locked and C.muted or C.pale))
    f.pointsLabel:SetTextColor(unpack(locked and C.muted or C.text))
    Place(f.state,f,w-stateW-4,15,stateW,22);Place(f.when,f,w-stateW-4,37,stateW,18)
    f.state:SetText(r.unavailable and "Unavailable" or r.testOnly and (r.earned and "Test completed" or r.progress>0 and "Test progress" or "Test locked") or r.earned and "Completed" or r.progress>0 and "In progress" or "Locked")
    f.state:SetTextColor(unpack(r.earned and C.pale or C.muted))
    local dateFn=date or (os and os.date)
    f.when:SetText(r.earned and (r.earnedAt and dateFn and dateFn("!%b %d, %Y",r.earnedAt) or "Date unavailable") or "")
    Place(f.pin,f,w-37,h-36,30,28);f.pin.Paint(r,showcaseModel)
end
Render=function()
    if not shown or not data or not page:IsVisible() then return end
    local w,h=page:GetWidth(),page:GetHeight()
    if w<10 or h<10 then return end
    showcaseModel=ns.AchievementShowcase.Model(data)
    local narrow=w<700;local heroW=narrow and 55 or 68
    Place(hero,page,0,2,heroW,heroW*80/112)
    Place(title,page,heroW+8,0,math.max(90,w*.48-heroW),34)
    Place(subtitle,page,heroW+8,32,math.max(100,w*.57-heroW),20)
    local pw=math.min(230,w*.34)
    -- Natural ribbon proportions and a safe gap to the category strip.
    local ph=pw*126/384
    Place(pointsPanel,page,w-pw-75,0,pw,ph)
    Place(pointsTitle,pointsPanel,pw*.16,ph*.295,pw*.68,ph*.23)
    Place(points,pointsPanel,pw*.30,ph*.575,pw*.40,ph*.32)
    points:SetText(tostring(data.points))
    Place(status,page,0,57,w-145,16)
    Place(showcaseCount,page,w-140,57,140,16)
    showcaseCount:SetText("Showcase: "..#showcaseModel.saved.." / 3")
    status:SetText(data.scope=="SIMULATED" and "SOLO TEST - SIMULATED" or data.storageReason and "Local history unavailable" or data.recordingDisabled and "Local recording disabled - achievements unavailable" or "Duel achievements - local records")
    if data.tournamentTest then
        status:SetText((data.tournamentScope=="SIMULATED" and "LOCAL TEST" or "PRIVATE NETWORK TEST").." - Tournament progress does not award achievement points")
    elseif category=="Tournaments" then status:SetText("Tournament achievements unavailable until multiplayer verification") end
    local columns=w>=940 and #tabs or w>=650 and 4 or 3
    local tw=(w-(columns-1)*6)/columns
    local contentY=140+(math.ceil(#tabs/columns)-1)*54
    for i,b in ipairs(tabs) do
        local cat=ns.Achievements.Categories[i];local c=data.categories[cat]
        Place(b,page,((i-1)%columns)*(tw+6),78+math.floor((i-1)/columns)*54,tw,48);Place(b.icon,b,6,7,34,34);CategoryIcon(b.icon,cat,i)
        Place(b.label,b,40,2,tw-43,24);b.label:SetText(cat)
        Place(b.count,b,40,24,tw-43,20);b.count:SetText(c.earned.." / "..c.total)
        b.Active(category==cat)
    end
    local lw=math.min(200,w*.235)
    Place(left,page,0,contentY,lw,math.max(1,h-contentY))
    Place(categoryEmblem,left,9,8,29,26)
    if category=="All" then CollectionIcon(categoryEmblem)
    else for i,cat in ipairs(ns.Achievements.Categories) do if cat==category then CategoryIcon(categoryEmblem,cat,i);break end end end
    Place(categoryTitle,left,42,8,lw-50,31);categoryTitle:SetText(category=="All" and "Collection" or category)
    for i,b in ipairs(filters) do
        local cat=all[i];local c=cat=="All" and data or data.categories[cat]
        local step=math.max(24,math.min(33,math.floor((h-contentY-45)/#filters)))
        Place(b,left,7,45+(i-1)*step,lw-14,step-2);Place(b.icon,b,5,math.max(1,(step-25)/2),23,23);Place(b.label,b,29,0,lw-48,step-2)
        if cat=="All" then CollectionIcon(b.icon) else CategoryIcon(b.icon,cat,i-1) end
        b.label:SetText((cat=="All" and "All" or cat).."   "..c.earned.." / "..c.total);b.Active(category==cat)
    end
    local listW=w-lw-10
    Place(list,page,lw+10,contentY,listW,math.max(1,h-contentY))
    local selected={}
    for _,r in ipairs(data.rows) do if category=="All" or r.category==category then selected[#selected+1]=r end end
    local rowH=math.max(138,math.min(148,math.floor((h-contentY)/3)-5))
    rowStep=rowH+5
    visible=math.max(1,math.min(MAX_VISIBLE_ROWS,math.floor((h-contentY)/rowStep)))
    for i=#rows+1,visible do rows[i]=Row() end
    total=#selected;offset=math.max(0,math.min(offset,math.max(0,total-visible)))
    for i,f in ipairs(rows) do
        local r=i<=visible and selected[offset+i]
        f:SetShown(not not r)
        if r then Place(f,list,0,(i-1)*(rowH+5),listW-18,rowH);Paint(f,r,listW-18,rowH)
        else f.sweepID,f.sweepScope=nil,nil;StopSweep(f) end
    end
    empty:SetShown(total==0);bar:Refresh()
end
local function GetPageScroll()return offset end
local function SetPageScroll(_,v)offset=math.max(0,math.floor(tonumber(v) or 0));Render()end
local function RefreshPage()
    if not shown or not page:IsVisible() then data=nil;seenScope,seenEarned=nil,nil;return end
    local ok,result=pcall(ns.Achievements.Current)
    if ok then data=result else
        data=ns.Achievements.Evaluate({scope="LOCAL",storageReason="unavailable"})
        if ns.Diagnostics then ns.Diagnostics.Record("Achievements","Data provider unavailable") end
    end
    local newly={}
    if data and not data.storageReason and not data.recordingDisabled then
        local previous=seenScope==data.scope and seenEarned or nil
        local nextEarned={}
        for _,r in ipairs(data.rows) do
            if not r.unavailable and not r.testOnly then
                nextEarned[r.id]=r.earned==true
                if previous and previous[r.id]==false and r.earned then newly[r.id]=true end
            end
        end
        seenScope,seenEarned=data.scope,nextEarned
    else
        seenScope,seenEarned=nil,nil
    end
    Render()
    if data and page:GetWidth()>=10 and page:GetHeight()>=10 then
        for _,f in ipairs(rows) do
            if f.sweepScope==data.scope and f:IsVisible() and newly[f.sweepID] then StartSweep(f) end
        end
    end
end
local function ShowPage(on)
    local wasShown=page:IsShown()
    shown=on==true;page:SetShown(shown)
    if shown and wasShown then U.Refresh() elseif not shown then data=nil end
end
page:SetScript("OnSizeChanged",Render)
page:SetScript("OnShow",function()if shown then U.Refresh()end end)
page:HookScript("OnHide",function()
    data=nil;showcaseModel=nil;seenScope,seenEarned=nil,nil
    for _,f in ipairs(rows) do StopSweep(f) end
    for _,b in ipairs(tabs) do b.ResetMotion() end
    for _,b in ipairs(filters) do b.ResetMotion() end
end)

if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Achievements",page) end
return {Show=ShowPage,Refresh=RefreshPage,Render=Render,GetPageScroll=GetPageScroll,SetPageScroll=SetPageScroll}
end
-- Art and notification evaluation remain available even before the page exists.
function U.GetPageScroll()return view and view.GetPageScroll() or 0 end
function U.SetPageScroll(key,v)if view then view.SetPageScroll(key,v) end end
function U.Refresh()
    if ns.Notifications and ns.Notifications.CheckAchievements then ns.Notifications.CheckAchievements() end
    if view then view.Refresh() end
end
function U.RefreshShowcase() if view then view.Render() end end
function U.Show(on)
    if on==true and not view then view=BuildPage() end
    if view then view.Show(on) end
end
