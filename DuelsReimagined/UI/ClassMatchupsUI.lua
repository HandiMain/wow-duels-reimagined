local _,ns=...
local U={};ns.ClassMatchupsUI=U
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
U.PresentationText,U.PresentationFormat=L,F
local S,C=ns.Style,ns.Style.color
local GREEN,RED={.49,.92,.30,1},{1,.28,.20,1}
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Text(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false);return t
end
local function Fit(t,w,h) if S.ConstrainText then S.ConstrainText(t,w,h,9) end end
local function ClassName(row)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[row.class]) or row.name
end
local function ClassColor(row)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[row.class]
    return c and {c.r,c.g,c.b,1} or C.text
end
function U.PaintClassIcon(t,class)
    if not class then t:SetTexture(nil);t:Hide();return false end
    -- Official game class textures; same client path used by PlayerShowcase.
    t:SetTexture("Interface\\Icons\\ClassIcon_"..class)
    t:SetTexCoord(.07,.93,.07,.93);ns.Chrome.Sharp(t);t:Show();return true
end
local function Rate(r) return r.rate and string.format("%.1f%%",r.rate*100) or "—" end
local function WL(r) return r.total>0 and ("|cff7deb4d"..r.wins.."|r / |cffff4733"..r.losses.."|r") or "— / —" end
local function Button(p,label,fn,wheel)
    local b=S.Action(p,L(label),"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false,fontSize=12})
    b:SetScript("OnClick",fn);b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",wheel);return b
end
function U.Create(parent,changed,wheel,design)
    local f=CreateFrame("Frame",nil,parent)
    local function Surface(p,kind,accent)if design then return design.Surface(p,kind,accent) end;return Panel(p) end
    local header=design and Surface(f,"header")
    local title=Text(header or f,20,C.pale);title:SetText(L("Class Matchups"))
    local mark=(header or f):CreateTexture(nil,"ARTWORK");ns.PersonalRecordsUI.PaintIcon(mark,1)
    local filterLabel=Text(header or f,12,C.muted,"RIGHT")
    local hint=Text(f,12,C.muted)
    local cards={}
    for i,label in ipairs({"Strongest matchup","Weakest matchup"}) do
        local p=Surface(f,"card",i==1 and 1 or 2);p.icon=p:CreateTexture(nil,"ARTWORK");p.title=Text(p,13,C.pale);p.title:SetText(L(label))
        p.name=Text(p,19,C.text);p.detail=Text(p,12,C.muted);cards[i]=p
    end
    local sort="Duels"
    local function SortAction(p,label,fn)
        if not design then return Button(p,label,fn,wheel) end
        local b=design.Action(p,label,fn,12);b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",wheel);return b
    end
    local sortButton=SortAction(f,"Sort: Duels",function()
        sort=sort=="Duels" and "Win rate" or sort=="Win rate" and "Class" or "Duels";changed()
    end)
    local columns=design and Surface(f,"row")
    local heads={}
    for i,label in ipairs({"Class","Duels","W / L","Win rate"}) do heads[i]=Text(columns or f,12,C.pale,i==1 and "LEFT" or "CENTER");heads[i]:SetText(L(label)) end
    local rows={}
    for i=1,13 do
        local r=Surface(f,"row");r.icon=r:CreateTexture(nil,"ARTWORK");r.name=Text(r,14,C.text)
        r.total=Text(r,13,C.text,"CENTER");r.wl=Text(r,13,C.text,"CENTER");r.rate=Text(r,13,C.text,"CENTER")
        r.track=r:CreateTexture(nil,"ARTWORK");r.track:SetColorTexture(.13,.12,.10,1)
        r.loss=r:CreateTexture(nil,"ARTWORK",nil,1);r.loss:SetColorTexture(.73,.18,.12,1)
        r.win=r:CreateTexture(nil,"ARTWORK",nil,2);r.win:SetColorTexture(.33,.73,.16,1)
        if design and CreateColor then
            for _,entry in ipairs({{r.win,{.17,.43,.09,1},{.45,.87,.22,1}},{r.loss,{.42,.09,.07,1},{.90,.27,.19,1}}}) do
                local t=entry[1]
                if t.SetGradient then
                    t:SetTexture("Interface\\Buttons\\WHITE8X8")
                    local ok=pcall(t.SetGradient,t,"VERTICAL",CreateColor(unpack(entry[2])),CreateColor(unpack(entry[3])))
                    if not ok then t:SetColorTexture(unpack(entry[3])) end
                end
            end
        end
        rows[i]=r
    end
    local footer=Text(f,11,C.muted)
    function f.Reset()sort="Duels" end
    function f.Paint(data,filter,w)
        local L,F=ns.ClassMatchupsUI.PresentationText,ns.ClassMatchupsUI.PresentationFormat
        local m=ns.ClassMatchups.Evaluate(data,filter)
        if header then Place(header,f,0,0,w,32) end
        local titleX=design and 44 or 36;local rightPad=design and 8 or 0
        Place(mark,f,design and 8 or 0,1,29,29);Place(title,f,titleX,0,w*.58-titleX,32)
        Place(filterLabel,f,w*.58,0,w*.42-rightPad,32);Fit(filterLabel,w*.42-rightPad,32)
        filterLabel:SetText(data.scope=="SIMULATED" and F("LOCAL TEST  •  %s",L(m.filter)) or L(m.filter))
        local cw=math.floor((w-10)/2)
        for i,p in ipairs(cards) do
            local r=i==1 and m.strongest or (i==2 and m.weakest or nil)
            local x=(i-1)*(cw+10);local width=i==2 and w-x or cw
            Place(p,f,x,38,width,84);Place(p.icon,p,10,13,56,56)
            Place(p.title,p,76,5,width-84,22);Fit(p.title,width-84,22)
            Place(p.name,p,76,27,width-84,29);Fit(p.name,width-84,29)
            Place(p.detail,p,76,56,width-84,22);Fit(p.detail,width-84,22)
            U.PaintClassIcon(p.icon,r and r.class)
            if not r then ns.PersonalRecordsUI.PaintIcon(p.icon,i==1 and 6 or 7);p.icon:Show();p.icon:SetAlpha(.45) else p.icon:SetAlpha(1) end
            p.name:SetText(r and ClassName(r) or L("Not established"));p.name:SetTextColor(unpack(r and ClassColor(r) or C.text))
            p.detail:SetText(r and F("%d / %d wins (%s)",r.wins,r.total,Rate(r)) or L("5 duels required; above/below 50%"))
        end
        Place(hint,f,0,128,w-140,26);Fit(hint,w-140,26);hint:SetText(L(m.reason or "Highlights require 5 recorded encounters"))
        Place(sortButton,f,w-132,128,132,26);sortButton.label:SetText(F("Sort: %s",L(sort)))
        if columns then Place(columns,f,0,156,w,24) end
        local xs={0,.36,.48,.62};local ws={.36,.12,.14,.12}
        for i,h in ipairs(heads) do Place(h,f,w*xs[i]+(i==1 and 8 or 0),159,w*ws[i]-(i==1 and 8 or 0),20) end
        local sorted=ns.ClassMatchups.Sorted(m,sort);local y=182
        for i,r in ipairs(rows) do
            local item=sorted[i];r:SetShown(item~=nil)
            if item then
                Place(r,f,0,y,w,36);y=y+40
                Place(r.icon,r,6,5,26,26);U.PaintClassIcon(r.icon,item.class)
                Place(r.name,r,40,0,w*.36-44,36);Fit(r.name,w*.36-44,36);r.name:SetText(ClassName(item));r.name:SetTextColor(unpack(ClassColor(item)))
                Place(r.total,r,w*.36,0,w*.12,36);r.total:SetText(item.total>0 and item.total or "—")
                Place(r.wl,r,w*.48,0,w*.14,36);r.wl:SetText(WL(item))
                Place(r.rate,r,w*.62,0,w*.12,36);r.rate:SetText(Rate(item));if design then r.rate:SetTextColor(unpack(item.rate and (item.rate>.5 and GREEN or item.rate<.5 and RED or C.pale) or C.muted)) end
                local bx,bw=w*.75,w*.25-10
                local barH=design and 12 or 8;local barY=(36-barH)/2
                Place(r.track,r,bx,barY,bw,barH);Place(r.loss,r,bx,barY,bw,barH)
                Place(r.win,r,bx,barY,bw*(item.rate or 0),barH)
                r.loss:SetShown(item.rate~=nil and item.rate<1);r.win:SetShown(item.rate~=nil and item.rate>0)
            end
        end
        Place(footer,f,0,y,w,24);Fit(footer,w,24)
        footer:SetText((m.unknown>0 and (F("%d encounter(s) with unknown or unsupported class excluded.",m.unknown).." ") or "")..L("Class only; opponent specializations not recorded."))
        return y+28
    end
    return f
end
