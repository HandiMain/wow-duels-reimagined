local _,ns=...
local U={};ns.CareerMilestonesUI=U
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
U.PresentationText,U.PresentationFormat=L,F
local S,C=ns.Style,ns.Style.color
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\"
local FACE={.064,.045,.030,1}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,s,n,color,align,wrap,role)
    local t=S.Text(p,L(s),n,color,nil,role);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(wrap==true);return t
end
local function CareerArt(p,name,layer,sublevel)
    local t=p:CreateTexture(nil,layer,nil,sublevel)
    t:SetTexture(MEDIA.."Artwork\\Career\\"..name)
    ns.Chrome.Sharp(t)
    return t
end
local function Fit(t,w,h,min)
    if S.ConstrainText then S.ConstrainText(t,math.max(1,w),h,min or 9) end
end
local function Date(t)
    if ns.Localization and ns.Localization.Date then return ns.Localization.Date("!%b %d, %Y",t) or L("Date unavailable") end
    if t and type(date)=="function" then local ok,v=pcall(date,"!%b %d, %Y",t);if ok and type(v)=="string" then return v end end
    return L("Date unavailable")
end
local function Action(p,label,fn)
    local b=S.Action(p,L(label),"footer",{plate="studioControl",text=C.pale,fontSize=11,minimumFont=9,tooltip=false,refitOnText=true})
    b:SetScript("OnClick",fn);return b
end
-- Presentation only: use a small dedicated scene palette for earned
-- milestones, independent of collectible profile cosmetics and unlocks.
local artByID={
    first="careerFirst", tested="careerBattle", seasoned="careerBattle",
    unstoppable="careerStreak", untouchable="careerStreak", perfection="careerStreak",
    born="careerLegacy", thousand="careerLegacy",
    placement="careerRank", grandmaster="careerRank", legend="careerRank",
    tourwin="careerChampion", tourreign="careerChampion",
}
local function Surface(p,style)
    S.Skin(p,FACE,{corner=10,edge=C.goldDim,light={.18,.11,.06,1},dark=C.window,shine=.04,shade=.04,rim=0})
    S.Plate(p,style or "shellCopper",{corner=11,center=false,layer="BORDER",sublevel=4})
end
local function Scene(p,key,header)
    if p.atmosphere then p.atmosphere:SetScene(key);return end
    if S.Atmosphere then
        -- Keep the existing date and action column on plain dark material.
        -- The scene contains its own gentle left-edge fade.
        p.atmosphere=S.Atmosphere(p,key,{fit="right",top=4,inset=4,right=header and 4 or 112,
            alpha=header and .38 or .55,tint=.92})
    end
end
local function Jewel(p)
    local t=p:CreateTexture(nil,"OVERLAY",nil,2)
    t:SetTexture(MEDIA.."Skin\\DuelCornerJewel.tga")
    -- Keep only the central diamond, not its horizontal wings.
    t:SetTexCoord(18/64,46/64,0,49/64)
    if t.SetDesaturated then t:SetDesaturated(true) end
    t:SetVertexColor(1,.79,.34,1);ns.Chrome.Sharp(t);return t
end
function U.New(parent,open)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local state={rows={},offset=0}
    -- Independent, text-free pieces of the approved Career design.
    local hero=CreateFrame("Frame",nil,f)
    local left=CareerArt(hero,"CareerHeaderLeft.png","ARTWORK",0)
    local right=CareerArt(hero,"CareerHeaderRight.png","ARTWORK",0)
    local plaque=CareerArt(hero,"CareerHeaderPlaque.png","ARTWORK",1)
    local title=Text(hero,"Your Duelist Journey",26,C.pale,"CENTER",false,"display")
    local subtitle=Text(hero,"KEY MOMENTS THAT SHAPED YOUR CAREER.",11,C.pale,"CENTER")
    local emptyScene=CareerArt(f,"CareerEmptyScene.png","BACKGROUND",0)
    local emptyDivider=CareerArt(f,"CareerEmptyDivider.png","ARTWORK",2)
    local emptyTitle=Text(f,"",19,C.pale,"CENTER",true,"display")
    local emptyMessage=Text(f,"Complete duels to build your career, track your progress,\nand relive your key moments.",13,C.text,"CENTER",true)
    local emptyArt={emptyScene,emptyDivider,emptyTitle,emptyMessage}
    for _,region in ipairs(emptyArt) do region:Hide() end
    local note=Text(f,"",10,C.muted,"LEFT")
    local viewport=CreateFrame("ScrollFrame",nil,f);viewport:EnableMouseWheel(true)
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local content=CreateFrame("Frame",nil,viewport);content:SetSize(1,1);viewport:SetScrollChild(content)
    local spine=content:CreateTexture(nil,"ARTWORK",nil,0);spine:SetColorTexture(.77,.52,.21,.65)
    -- Native card content remains available immediately. Only its decorative
    -- connector reveals, once per visible journey, through shared Motion.
    local motion=ns.Motion
    local trace={length=0,progress=1,played=false}
    local function Reduced()
        return not motion or ns.Settings and ns.Settings.Get("reduceMotion")==true
    end
    local function DrawSpine(_,progress)
        if Reduced() or not f:IsVisible() then
            if motion then motion.Stop(trace) end
            progress=1
        end
        trace.progress=progress
        local length=trace.length*progress
        spine:SetShown(length>0)
        if length>0 then spine:SetHeight(math.max(1,length)) end
    end
    local function ResetSpine()
        if motion then motion.Stop(trace) end
        trace.played=false;trace.length=0;trace.progress=1;spine:Hide()
    end
    f:HookScript("OnHide",ResetSpine)
    local function RevealSpine(count,step,top)
        trace.length=math.max(0,(count-1)*step)
        At(spine,content,10,top,1,math.max(1,trace.length))
        if trace.length==0 then
            if motion then motion.Stop(trace) end
            trace.progress=1;spine:Hide()
        elseif not f:IsVisible() or Reduced() then
            if motion then motion.Stop(trace) end
            if f:IsVisible() then trace.played=true end
            DrawSpine(trace,1)
        elseif not trace.played then
            trace.played=true
            DrawSpine(trace,0)
            motion.Value(trace,0,1,.60,DrawSpine)
        else
            DrawSpine(trace,trace.progress)
        end
    end
    local empty=Text(content,"",14,C.muted,"CENTER",true)
    local function Offset(v)
        state.offset=math.max(0,math.min(v or 0,math.max(0,content:GetHeight()-viewport:GetHeight())))
        viewport:SetVerticalScroll(state.offset)
    end
    local bar=ns.Widgets.ScrollBar(f,function()return viewport:GetHeight(),content:GetHeight(),state.offset end,Offset,{viewport=viewport})
    viewport:SetScript("OnMouseWheel",function(_,d)Offset(state.offset-d*62);bar:Refresh()end)
    local function Row(i)
        if state.rows[i] then return state.rows[i] end
        local row=CreateFrame("Frame",nil,content)
        Surface(row)
        row.icon=row:CreateTexture(nil,"ARTWORK",nil,2)
        row.title=Text(row,"",15,C.pale)
        row.body=Text(row,"",11,C.text,"LEFT",true)
        row.date=Text(row,"",10,C.pale,"RIGHT")
        row.jewel=Jewel(row)
        row.button=Action(row,"",function()
            if not row.item then return end
            open(row.item)
        end)
        row.hover=row:CreateTexture(nil,"ARTWORK",nil,0)
        row.hover:SetColorTexture(.82,.56,.25,.07);row.hover:SetAllPoints(row);row.hover:Hide()
        row.button:HookScript("OnEnter",function()row.hover:Show()end)
        row.button:HookScript("OnLeave",function()row.hover:Hide()end)
        row.button:HookScript("OnHide",function()row.hover:Hide()end)
        row.button:EnableMouseWheel(true);row.button:SetScript("OnMouseWheel",function(_,d)Offset(state.offset-d*62);bar:Refresh()end)
        state.rows[i]=row;return row
    end
    function f.Reset()
        ResetSpine()
        state.offset=0
        for _,row in ipairs(state.rows) do row.item=nil;row:Hide() end
    end
    function f.Paint(data,awards,w,h)
        local L=ns.CareerMilestonesUI.PresentationText
        local model=ns.CareerMilestones.Project(data,awards)
        if f:IsVisible() and #model.rows>0 and ns.Feedback and ns.Feedback.Acknowledge then
            ns.Feedback.Acknowledge("career-first-v1")
        end
        local headerH=math.floor(w*.085+5)
        At(hero,f,0,0,w,headerH)
        At(left,hero,0,0,w*.270,w*.0845)
        At(right,hero,w*.710,0,w*.290,w*.0845)
        At(plaque,hero,w*.216,-w*.0437,w*.541,w*.1415)
        At(title,hero,w*.296,w*.002,w*.40,w*.043);Fit(title,w*.40,w*.043,12)
        At(subtitle,hero,w*.286,w*.044,w*.42,w*.025);Fit(subtitle,w*.42,w*.025,9)
        -- Only a genuinely empty local journey gets the welcome artwork.
        -- An unavailable record still reports its actual reason.
        local illustrated=#model.rows==0 and model.reason=="Your story starts with your first recorded victory."
        for _,region in ipairs(emptyArt) do region:SetShown(illustrated) end
        if illustrated then
            local sceneY=headerH+12
            local sceneH=math.max(1,h-sceneY)
            At(emptyScene,f,0,sceneY,w,sceneH)
            emptyTitle:SetText(L(model.reason))
            local titleW,dividerW,messageW=w*.55,w*.486,w*.51
            At(emptyTitle,f,(w-titleW)/2,sceneY+sceneH*.383,titleW,sceneH*.10);Fit(emptyTitle,titleW,sceneH*.10,11)
            At(emptyDivider,f,(w-dividerW)/2,sceneY+sceneH*.463,dividerW,sceneH*.072)
            At(emptyMessage,f,(w-messageW)/2,sceneY+sceneH*.552,messageW,sceneH*.11);Fit(emptyMessage,messageW,sceneH*.11,9)
        end
        viewport:SetShown(not illustrated)
        note:SetText(L("Recorded career • dates in UTC"))
        At(note,f,5,headerH+4,w-10,22);Fit(note,w-10,22,8)
        local vy=headerH+31
        At(viewport,f,0,vy,w-14,h-vy);At(bar,f,w-12,vy,10,h-vy)
        local cw=w-14;local rh=68;local step=rh+6
        content:SetSize(math.max(1,cw),math.max(1,#model.rows*step+4,viewport:GetHeight()))
        for i,item in ipairs(model.rows) do
            local row=Row(i);row.item=item;row:Show()
            local rw=cw-25;At(row,content,23,2+(i-1)*step,rw,rh)
            Scene(row,artByID[item.id],false)
            At(row.jewel,row,-19,(rh-15)/2,13,15)
            At(row.icon,row,6,9,48,48)
            if ns.AchievementUI and ns.AchievementUI.PaintAchievementIcon then
                ns.AchievementUI.PaintAchievementIcon(row.icon,item.id,false,row)
            else row.icon:SetTexture("Interface\\Icons\\INV_Sword_04");row.icon:SetTexCoord(0,1,0,1) end
            local aw=math.min(104,math.max(80,rw*.24));local textW=rw-62-aw-9
            row.title:SetText(L(item.title));row.body:SetText(ns.Narrative and ns.Narrative.Career(item,data) or L(item.body))
            At(row.title,row,60,7,textW,22);Fit(row.title,textW,22,10)
            At(row.body,row,60,30,textW,32);Fit(row.body,textW,32,9)
            row.date:SetText(Date(item.time));At(row.date,row,rw-aw-6,7,aw,19);Fit(row.date,aw,19,8)
            local label=item.kind=="rank" and "Rating & Seasons" or item.kind=="tournament" and "Champions" or item.recordID and "View Duel" or "Achievements"
            row.button.label:SetText(L(label));At(row.button,row,rw-aw-6,34,aw,24)
        end
        for i=#model.rows+1,#state.rows do state.rows[i].item=nil;state.rows[i]:Hide() end
        RevealSpine(#model.rows,step,2+rh/2)
        empty:SetText(L(model.reason or ""));At(empty,content,15,28,cw-30,95);empty:SetShown(#model.rows==0 and not illustrated)
        Offset(state.offset);bar:Refresh()
        if illustrated then bar:Hide() end
    end
    return f
end
