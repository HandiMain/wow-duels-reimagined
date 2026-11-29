local _,ns=...
local U={};ns.PersonalRecordsUI=U
local S,C=ns.Style,ns.Style.color
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\PersonalRecordIcons.png"
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Text(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text)
    t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false);return t
end
local function Button(p,label,fn)
    local b=S.Action(p,label,"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false,fontSize=13})
    b:SetScript("OnClick",fn);return b
end
function U.PaintIcon(t,index)
    if type(index)~="number" or index<1 or index>8 or index~=math.floor(index) then t:SetTexture(nil);return false end
    local x,y=(index-1)%4*64,math.floor((index-1)/4)*64
    t:SetTexture(ART);t:SetTexCoord((x+.5)/256,(x+63.5)/256,(y+.5)/128,(y+63.5)/128)
    ns.Chrome.Sharp(t);return true
end
function U.Create(parent,changed,openProfile)
    local viewport=CreateFrame("ScrollFrame",nil,parent);viewport:Hide()
    local f=CreateFrame("Frame",nil,viewport);f:SetSize(1,1);viewport:SetScrollChild(f)
    local offset,contentHeight,bar=0,1,nil
    local function Offset(v)
        offset=math.max(0,math.min(v,math.max(0,contentHeight-viewport:GetHeight())))
        viewport:SetVerticalScroll(offset);if bar then bar:Refresh() end
    end
    local function Wheel(_,delta) Offset(offset-delta*42) end
    viewport:EnableMouseWheel(true);viewport:SetScript("OnMouseWheel",Wheel)
    bar=ns.Widgets.ScrollBar(viewport,function()return viewport:GetHeight(),contentHeight,offset end,Offset)
    viewport.Content=f
    function viewport.ContentWidth(w)return math.max(1,w-18) end
    local hero=Panel(f);local portrait=hero:CreateTexture(nil,"ARTWORK")
    local name=Text(hero,22,C.pale);local identity=Text(hero,13,C.text)
    local crest=hero:CreateTexture(nil,"ARTWORK")
    local heading=Text(f,17,C.pale);local mark=f:CreateTexture(nil,"ARTWORK")
    U.PaintIcon(mark,1)
    local filters,buttons={"All Duels","Ranked","Unranked"},{}
    local selected="All Duels"
    local rivalryY=0
    local jumpRival=false
    local rival=ns.RivalriesUI.Create(f,changed,openProfile,Wheel)
    local matchups=ns.ClassMatchupsUI.Create(f,changed,Wheel)
    for i,filter in ipairs(filters) do
        local key=filter
        buttons[i]=Button(f,key,function()selected=key;rival.Reset();matchups.Reset();changed()end)
        buttons[i]:EnableMouseWheel(true);buttons[i]:SetScript("OnMouseWheel",Wheel)
    end
    local toggle=Button(f,"Rivalries",function()Offset(rivalryY)end)
    toggle:EnableMouseWheel(true);toggle:SetScript("OnMouseWheel",Wheel)
    local hint=Text(f,11,C.muted,"CENTER")
    local rows={}
    for i,def in ipairs(ns.PersonalRecords.Rows) do
        local row=Panel(f);row.icon=row:CreateTexture(nil,"ARTWORK");U.PaintIcon(row.icon,i)
        row.name=Text(row,14,C.pale);row.name:SetText(def.label)
        row.desc=Text(row,11,C.text);row.desc:SetWordWrap(true);row.desc:SetText(def.description)
        row.value=Text(row,22,C.pale,"RIGHT");rows[i]=row
    end
    function viewport.Reset()selected="All Duels";jumpRival=false;rival.Reset();matchups.Reset();Offset(0) end
    function viewport.SelectRival(id)
        selected="All Duels";rival.Reset();rival.Select(id);matchups.Reset();jumpRival=true
    end
    function viewport.Paint(data,player,info,spec,profile)
        local w=viewport.ContentWidth(viewport:GetWidth())
        f:SetWidth(w)
        Place(hero,f,0,0,w,62);Place(portrait,hero,9,8,46,46)
        Place(name,hero,65,5,w-135,28);Place(identity,hero,65,34,w-135,22)
        Place(crest,hero,w-65,2,58,58)
        name:SetText(info and (info.name or info.fullName) or "Unknown player")
        local race=ns.PlayerShowcase.Race(player,data.scope)
        identity:SetText(info and ((race and race.." " or "")..(info.class or "Unknown class")..(spec and "  •  "..spec or "").."  •  "..(info.faction or "Unknown faction")) or "Identity unavailable")
        if not ns.PlayerShowcase.PaintPortrait(portrait,player,data.scope,info) then
            U.PaintIcon(portrait,1)
        end
        if ns.ChallengesUI then ns.ChallengesUI.PaintFaction(crest,info and info.faction) else crest:Hide() end
        local headerY=140
        Place(mark,f,0,headerY+1,28,28);Place(heading,f,34,headerY,195,30)
        heading:SetText("Personal Records")
        local toggleW=math.min(190,w*.26)
        local filterW=math.min(92,math.floor((w-toggleW-235)/3))
        for i,b in ipairs(buttons) do
            Place(b,f,w-toggleW-12-3*filterW+(i-1)*filterW,headerY+2,filterW-4,26)
            b:SetAlpha(filters[i]==selected and 1 or .72);b:Show()
        end
        toggle.label:SetText("Rivalries")
        Place(toggle,f,w-toggleW,headerY+2,toggleW,26)
        local model=ns.PersonalRecords.Evaluate(data,selected,profile)
        local hintText=data.scope=="SIMULATED" and "Local test — no personal records saved" or model.reason or "Recorded duels • Countdown included • UTC days"
        local startY=176;local col=math.floor((w-10)/2)
        local fontScale=ns.Settings and ns.Settings.Get("fontScale") or 1
        local rh=math.max(66,math.floor(fontScale*54))
        local hintY=startY+4*(rh+6)
        hint:SetText(hintText);Place(hint,f,0,hintY,w,17);hint:Show()
        for i,row in ipairs(rows) do
            row:Show()
            do
                local x=(i-1)%2*(col+10);local y=startY+math.floor((i-1)/2)*(rh+6)
                local cw=(i-1)%2==0 and col or w-col-10
                Place(row,f,x,y,cw,rh)
                local icon=math.min(50,rh-10);local left=icon+14;local valueW=math.min(100,cw*.29)
                Place(row.icon,row,6,(rh-icon)/2,icon,icon)
                Place(row.name,row,left,3,cw-left-valueW-8,20)
                Place(row.desc,row,left,24,cw-left-valueW-8,math.max(16,rh-27))
                Place(row.value,row,cw-valueW-8,4,valueW,rh-8)
                if S.ConstrainText then S.ConstrainText(row.name,cw-left-valueW-8,20,9);S.ConstrainText(row.value,valueW,rh-8,9) end
                row.value:SetText(ns.PersonalRecords.Format(ns.PersonalRecords.Rows[i].key,model.values[ns.PersonalRecords.Rows[i].key],selected))
            end
        end
        rivalryY=hintY+26
        local height=rival.Paint(data,selected,w)
        Place(rival,f,0,rivalryY,w,height)
        local matchupY=rivalryY+height+12
        local matchupHeight=matchups.Paint(data,selected,w)
        Place(matchups,f,0,matchupY,w,matchupHeight)
        contentHeight=matchupY+matchupHeight+6
        f:SetHeight(contentHeight)
        if viewport.UpdateScrollChildRect then viewport:UpdateScrollChildRect() end
        if jumpRival then jumpRival=false;Offset(rivalryY) else Offset(offset) end
    end
    return viewport
end
