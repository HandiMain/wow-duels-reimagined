local _,ns=...
local S,C=ns.Style,ns.Style.color
local ROOT="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local hallOnly={TrainingRoom=true,EmptyHistory=true,Socket=true,CreditPlateL=true,CreditPlateM=true,CreditPlateR=true,TitleLeft=true,TitleRight=true,ProgressRail=true,IconRivals=true}
local function Art(parent,name,layer,sub)
    local t=parent:CreateTexture(nil,layer or "ARTWORK",nil,sub or 0)
    t:SetTexture(ROOT..(hallOnly[name] and "Hall\\" or "InfoPanel\\")..name..".png")
    if ns.Chrome then ns.Chrome.Sharp(t) end
    return t
end
S.InfoArt=Art
-- The shared house panel owns its own background, 4 separate corners, 4
-- separate edges, header surface and divider. Only straight runs stretch.
-- Future pages may put any native widgets inside panel.Body.
function S.InformationPanel(parent,title,icon)
    local f=CreateFrame("Frame",nil,parent)
    -- One uninterrupted body ground; the header is an independent image.
    local body=Art(f,"Body","BACKGROUND",-5)
    local header=Art(f,"Header","BACKGROUND",-3)
    local divider=Art(f,"Divider","BORDER",0)
    -- The transparent, extracted metal is the uppermost surface, never a
    -- backing for a padded rectangle. Keep it independent of content frames.
    local rim=CreateFrame("Frame",nil,f);rim:SetAllPoints(f);rim:SetFrameLevel(f:GetFrameLevel()+3);rim:EnableMouse(false)
    local pieces={}
    for _,key in ipairs({"TL","TR","BL","BR"}) do pieces[key]=Art(rim,"Corner"..key,"OVERLAY",2) end
    for _,key in ipairs({"Top","Bottom","Left","Right"}) do pieces[key]=Art(rim,"Edge"..key,"OVERLAY",1) end
    local label=S.Text(f,title,18,C.pale,nil,"display")
    label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE");label:SetWordWrap(false)
    if ns.Localization then ns.Localization.Bind(label,title) end
    local glyph=type(icon)=="function" and icon(f) or icon and Art(f,icon,"ARTWORK",1)
    local content=CreateFrame("Frame",nil,f);f.Body=content;f.Title=label
    local bodyArt
    function f.SetBodyArt(name)
        if not bodyArt then bodyArt=Art(f,name,"BACKGROUND",-3)
        else bodyArt:SetTexture(ROOT..(hallOnly[name] and "Hall\\" or "InfoPanel\\")..name..".png") end
        f.Layout();return bodyArt
    end
    local function Fit()
        local w,h=f:GetWidth(),f:GetHeight();if w<1 or h<1 then return end
        local corner=math.min(22,w/3,h/3);local edge=corner*10/26
        local points={TL="TOPLEFT",TR="TOPRIGHT",BL="BOTTOMLEFT",BR="BOTTOMRIGHT"}
        for k,p in pairs(points) do local t=pieces[k];t:ClearAllPoints();t:SetPoint(p,f,p);t:SetSize(corner,corner) end
        local function Horizontal(t,p)
            t:ClearAllPoints();t:SetPoint(p.."LEFT",f,p.."LEFT",corner,0);t:SetPoint(p.."RIGHT",f,p.."RIGHT",-corner,0);t:SetHeight(edge)
        end
        local function Vertical(t,p)
            t:ClearAllPoints();t:SetPoint("TOP"..p,f,"TOP"..p,0,-corner);t:SetPoint("BOTTOM"..p,f,"BOTTOM"..p,0,corner);t:SetWidth(edge)
        end
        Horizontal(pieces.Top,"TOP");Horizontal(pieces.Bottom,"BOTTOM")
        Vertical(pieces.Left,"LEFT");Vertical(pieces.Right,"RIGHT")
        local hh=math.min(38,math.max(24,h*.40));f.HeaderHeight=hh
        -- Art extends beneath the transparent rim, not merely to content padding.
        local inset=1.5
        body:ClearAllPoints();body:SetPoint("TOPLEFT",f,"TOPLEFT",inset,-inset);body:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-inset,inset)
        if bodyArt then
            bodyArt:ClearAllPoints();bodyArt:SetPoint("TOPLEFT",f,"TOPLEFT",inset,-hh);bodyArt:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-inset,inset)
        end
        header:ClearAllPoints();header:SetPoint("TOPLEFT",f,"TOPLEFT",inset,-inset);header:SetPoint("TOPRIGHT",f,"TOPRIGHT",-inset,-inset);header:SetHeight(math.max(1,hh-inset))
        divider:ClearAllPoints();divider:SetPoint("TOPLEFT",f,"TOPLEFT",inset,-hh);divider:SetPoint("TOPRIGHT",f,"TOPRIGHT",-inset,-hh);divider:SetHeight(2)
        if glyph then glyph:ClearAllPoints();glyph:SetPoint("LEFT",f,"TOPLEFT",12,-hh/2);glyph:SetSize(hh-10,hh-10) end
        local x=glyph and hh+9 or 14
        label:ClearAllPoints();label:SetPoint("TOPLEFT",f,"TOPLEFT",x,-3);label:SetSize(math.max(1,w-x-(f.TitleReserve or 12)),hh-5)
        if S.ConstrainText then S.ConstrainText(label,math.max(1,w-x-(f.TitleReserve or 12)),hh-5,10) end
        content:ClearAllPoints();content:SetPoint("TOPLEFT",f,"TOPLEFT",11,-hh-3);content:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-11,9)
    end
    f.Layout=Fit;f:HookScript("OnSizeChanged",Fit)
    function f.ReserveTitle(width) f.TitleReserve=width;Fit() end
    return f
end
