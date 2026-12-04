local _,ns=...
local U={};ns.CareerMilestonesUI=U
local S,C=ns.Style,ns.Style.color
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\"
local FACE={.064,.045,.030,1}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,s,n,color,align,wrap)
    local t=S.Text(p,s,n,color);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(wrap==true);return t
end
local function Fit(t,w,h,min)
    if S.ConstrainText then S.ConstrainText(t,math.max(1,w),h,min or 9) end
end
local function Date(t)
    if t and type(date)=="function" then local ok,v=pcall(date,"!%b %d, %Y",t);if ok and type(v)=="string" then return v end end
    return "Date unavailable"
end
local function Action(p,label,fn)
    local b=S.Action(p,label,"footer",{plate="studioControl",text=C.pale,fontSize=11,minimumFont=9,tooltip=false,refitOnText=true})
    b:SetScript("OnClick",fn);return b
end
-- A single continuous bronze face, a separately cropped scene and a
-- translucent rim. Fade the scene into the face rather than paste rectangles.
local function Surface(p,style)
    S.Skin(p,FACE,{corner=10,edge=C.goldDim,light={.18,.11,.06,1},dark=C.window,shine=.04,shade=.04,rim=0})
    p.scene=p:CreateTexture(nil,"BACKGROUND",nil,2)
    p.fade=p:CreateTexture(nil,"BORDER",nil,0);p.fade:SetColorTexture(1,1,1,1)
    p.wash=p:CreateTexture(nil,"BORDER",nil,1);p.wash:SetColorTexture(.025,.018,.012,.22)
    S.Plate(p,style or "shellCopper",{corner=11,center=false,layer="BORDER",sublevel=4})
    p.blend=false
    if p.fade.SetGradient and CreateColor then
        local ok=pcall(function()
            p.fade:SetGradient("HORIZONTAL",CreateColor(FACE[1],FACE[2],FACE[3],1),CreateColor(FACE[1],FACE[2],FACE[3],0))
        end)
        p.blend=ok
    end
end
local function Scene(p,key,w,h,start)
    local x=math.floor(w*start);local width=math.max(1,w-x-4)
    At(p.scene,p,x,4,width,h-8);At(p.fade,p,x,4,width,h-8);At(p.wash,p,x,4,width,h-8)
    local art=ns.DuelistCollections and ns.DuelistCollections.Art("background",key)
    local show=p.blend and art~=nil and ns.PlayerShowcase and ns.PlayerShowcase.PaintBackdrop
    if show then
        ns.PlayerShowcase.PaintBackdrop(p.scene,art,nil,width,h-8,false)
        p.scene:SetVertexColor(.83,.77,.71,1)
    end
    p.scene:SetShown(not not show);p.fade:SetShown(not not show);p.wash:SetShown(not not show)
end
local function Jewel(p)
    local t=p:CreateTexture(nil,"OVERLAY",nil,2)
    t:SetTexture(MEDIA.."Skin\\DuelCornerJewel.tga")
    -- Keep only the central diamond, not its horizontal wings.
    t:SetTexCoord(18/64,46/64,0,49/64)
    if t.SetDesaturated then t:SetDesaturated(true) end
    t:SetVertexColor(1,.79,.34,1);ns.Chrome.Sharp(t);return t
end
-- TEMPORARY S07 VISUAL TRIAL. Display-only entries, no storage or links.
local function Sample()
    return {scope="SAMPLE",rows={
        {id="first",title="Where It All Began",body="Your earliest recorded duel victory.",art="gladiator",kind="duel",time=1795219200},
        {id="placement",title="The Competitive Journey",body="Earned your first competitive rank.",art="gladiator",kind="rank",time=1795392000},
        {id="unstoppable",title="Unstoppable",body="Reached a ten-duel winning streak.",art="inferno",kind="achievement",time=1795564800},
        {id="tourwin",title="A Champion Is Born",body="Won your first tournament.",art="coliseum",kind="tournament",time=1795824000},
        {id="grandmaster",title="Among the Elite",body="Reached Grandmaster rank.",art="grandmaster",kind="rank",time=1796083200},
    }}
end
function U.New(parent,open)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local state={rows={},offset=0}
    local hero=CreateFrame("Frame",nil,f);Surface(hero)
    local title=Text(hero,"Your Duelist Journey",21,C.pale,"CENTER")
    local subtitle=Text(hero,"Key moments that shaped your career.",11,C.text,"CENTER")
    local left=hero:CreateTexture(nil,"ARTWORK",nil,1);local right=hero:CreateTexture(nil,"ARTWORK",nil,1)
    for _,tex in ipairs({left,right}) do tex:SetTexture(MEDIA.."Skin\\TournamentBrowseArt.png");ns.Chrome.Sharp(tex) end
    left:SetTexCoord(311.5/512,341.5/512,32.5/256,68.5/256)
    right:SetTexCoord(341.5/512,311.5/512,32.5/256,68.5/256)
    local trial=Action(f,"Sample Journey",function()
        state.sample=not state.sample;state.offset=0
        if state.data then f.Paint(state.data,state.awards,state.w,state.h) end
    end)
    local note=Text(f,"",10,C.muted,"LEFT")
    local viewport=CreateFrame("ScrollFrame",nil,f);viewport:EnableMouseWheel(true)
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local content=CreateFrame("Frame",nil,viewport);content:SetSize(1,1);viewport:SetScrollChild(content)
    local spine=content:CreateTexture(nil,"ARTWORK",nil,0);spine:SetColorTexture(.77,.52,.21,.65)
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
            if state.sample or not row.item then return end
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
        state.sample=nil;state.data=nil;state.awards=nil;state.offset=0
        for _,row in ipairs(state.rows) do row.item=nil;row:Hide() end
    end
    function f.Paint(data,awards,w,h)
        state.data,state.awards,state.w,state.h=data,awards,w,h
        local model=state.sample and Sample() or ns.CareerMilestones.Project(data,awards)
        local headerH=64
        At(hero,f,0,0,w,headerH);Scene(hero,"gladiator",w,headerH,.30)
        local leaf=math.min(25,w*.055)
        At(left,hero,w*.14,11,leaf,36);At(right,hero,w*.86-leaf,11,leaf,36)
        At(title,hero,w*.21,4,w*.58,32);Fit(title,w*.58,32,12)
        At(subtitle,hero,w*.16,35,w*.68,22);Fit(subtitle,w*.68,22,9)
        trial.label:SetText(state.sample and "Real Journey" or "Sample Journey")
        At(trial,f,w-114,headerH+4,114,22)
        note:SetText(state.sample and "VISUAL TEST / SAMPLE" or "Recorded career • dates in UTC")
        At(note,f,5,headerH+4,w-123,22);Fit(note,w-123,22,8)
        local vy=headerH+31
        At(viewport,f,0,vy,w-14,h-vy);At(bar,f,w-12,vy,10,h-vy)
        local cw=w-14;local rh=68;local step=rh+6
        content:SetSize(math.max(1,cw),math.max(1,#model.rows*step+4,viewport:GetHeight()))
        for i,item in ipairs(model.rows) do
            local row=Row(i);row.item=item;row:Show()
            local rw=cw-25;At(row,content,23,2+(i-1)*step,rw,rh)
            Scene(row,item.art,rw,rh,.34)
            At(row.jewel,row,-19,(rh-15)/2,13,15)
            At(row.icon,row,6,9,48,48)
            if ns.AchievementUI and ns.AchievementUI.PaintAchievementIcon then
                ns.AchievementUI.PaintAchievementIcon(row.icon,item.id,false,row)
            else row.icon:SetTexture("Interface\\Icons\\INV_Sword_04");row.icon:SetTexCoord(0,1,0,1) end
            local aw=math.min(104,math.max(80,rw*.24));local textW=rw-62-aw-9
            row.title:SetText(item.title);row.body:SetText(item.body)
            At(row.title,row,60,7,textW,22);Fit(row.title,textW,22,10)
            At(row.body,row,60,30,textW,32);Fit(row.body,textW,32,9)
            row.date:SetText(Date(item.time));At(row.date,row,rw-aw-6,7,aw,19);Fit(row.date,aw,19,8)
            local label=item.kind=="rank" and "Rating & Seasons" or item.kind=="tournament" and "Champions" or item.recordID and "View Duel" or "Achievements"
            if state.sample and item.kind=="duel" then label="View Duel" end
            row.button.label:SetText(label);At(row.button,row,rw-aw-6,34,aw,24)
            row.button:SetEnabled(not state.sample)
        end
        for i=#model.rows+1,#state.rows do state.rows[i].item=nil;state.rows[i]:Hide() end
        At(spine,content,10,2+rh/2,1,math.max(1,(#model.rows-1)*step));spine:SetShown(#model.rows>1)
        empty:SetText(model.reason or "");At(empty,content,15,28,cw-30,95);empty:SetShown(#model.rows==0)
        Offset(state.offset);bar:Refresh()
    end
    return f
end
