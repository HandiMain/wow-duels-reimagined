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
function U.Create(parent,changed)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local hero=Panel(f);local portrait=hero:CreateTexture(nil,"ARTWORK")
    local name=Text(hero,22,C.pale);local identity=Text(hero,13,C.text)
    local crest=hero:CreateTexture(nil,"ARTWORK")
    local heading=Text(f,17,C.pale);local mark=f:CreateTexture(nil,"ARTWORK")
    U.PaintIcon(mark,1)
    local filters,buttons={"All Duels","Ranked","Unranked"},{}
    local selected,opponents="All Duels",false
    for i,filter in ipairs(filters) do
        local key=filter
        buttons[i]=Button(f,key,function()selected=key;opponents=false;changed()end)
    end
    local toggle=Button(f,"Competitive Opponents",function()opponents=not opponents;changed()end)
    local hint=Text(f,11,C.muted,"CENTER")
    local rows={}
    for i,def in ipairs(ns.PersonalRecords.Rows) do
        local row=Panel(f);row.icon=row:CreateTexture(nil,"ARTWORK");U.PaintIcon(row.icon,i)
        row.name=Text(row,14,C.pale);row.name:SetText(def.label)
        row.desc=Text(row,11,C.text);row.desc:SetWordWrap(true);row.desc:SetText(def.description)
        row.value=Text(row,22,C.pale,"RIGHT");rows[i]=row
    end
    function f.Reset()selected="All Duels";opponents=false end
    function f.ShowingOpponents()return opponents end
    function f.Paint(data,player,info,spec,profile)
        local w,h=f:GetWidth(),f:GetHeight()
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
            b:SetAlpha(not opponents and filters[i]==selected and 1 or .72);b:SetShown(not opponents)
        end
        toggle.label:SetText(opponents and "Back to Records" or "Competitive Opponents")
        Place(toggle,f,w-toggleW,headerY+2,toggleW,26)
        local model=ns.PersonalRecords.Evaluate(data,selected,profile)
        local hintText=data.scope=="SIMULATED" and "Local test — no personal records saved" or model.reason or "Recorded duels • Countdown included • UTC days"
        hint:SetText(hintText);Place(hint,f,0,h-18,w,17);hint:SetShown(not opponents)
        local startY=176;local col=math.floor((w-10)/2)
        local rh=math.floor((h-startY-22-3*6)/4)
        for i,row in ipairs(rows) do
            row:SetShown(not opponents)
            if not opponents then
                local x=(i-1)%2*(col+10);local y=startY+math.floor((i-1)/2)*(rh+6)
                local cw=(i-1)%2==0 and col or w-col-10
                Place(row,f,x,y,cw,rh)
                local icon=math.min(50,rh-10);local left=icon+14;local valueW=math.min(100,cw*.29)
                Place(row.icon,row,6,(rh-icon)/2,icon,icon)
                Place(row.name,row,left,3,cw-left-valueW-8,20)
                Place(row.desc,row,left,24,cw-left-valueW-8,math.max(16,rh-27))
                Place(row.value,row,cw-valueW-8,4,valueW,rh-8)
                row.value:SetText(ns.PersonalRecords.Format(ns.PersonalRecords.Rows[i].key,model.values[ns.PersonalRecords.Rows[i].key],selected))
            end
        end
    end
    return f
end
