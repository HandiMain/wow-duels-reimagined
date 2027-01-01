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

-- Shared character progression. All dimensions are local to the host panel.
-- Reuse the same regions across level changes, target changes and resizes.
local function Box(r,parent,x,y,w,h)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    r:SetSize(math.max(1,w),math.max(1,h))
end
local function Band(parent,layer,r,g,b,a)
    local t=parent:CreateTexture(nil,layer)
    t:SetColorTexture(r,g,b,a or 1)
    return t
end
function S.DuelLock(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(12,14);f:EnableMouse(false)
    local function Part(x,y,w,h,r,g,b)
        Box(Band(f,"ARTWORK",r,g,b),f,x,y,w,h)
    end
    Part(3,1,6,2,1,.83,.43)
    Part(2,2,2,5,.95,.69,.27);Part(8,2,2,5,.95,.69,.27)
    Part(1,6,10,7,.90,.57,.15);Part(1,6,10,1,1,.88,.53)
    Part(5,8,2,4,.18,.09,.03)
    return f
end
function S.DuelLevelBar(parent,spectral)
    local f=CreateFrame("Frame",nil,parent);f:EnableMouse(false)
    local function Label(color,align)
        local t=S.Text(f,"",13,color)
        t:SetJustifyH(align);t:SetJustifyV("MIDDLE");t:SetWordWrap(false)
        return t
    end
    local level,xp,hint=Label(C.pale,"LEFT"),Label(C.text,"RIGHT"),Label(C.gold,"CENTER")
    local lock=S.DuelLock(f)
    local rim=Band(f,"BACKGROUND",.68,.46,.17)
    local track=Band(f,"BORDER",.072,.053,.041)
    local fill=f:CreateTexture(nil,"ARTWORK")
    fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    fill:SetVertexColor(1,.66,.13,1)
    local shine=Band(f,"OVERLAY",1,.91,.50,.66)
    local function Fit(t,x,y,w,h,text)
        Box(t,f,x,y,w,h);t:SetText(text)
        if S.ConstrainText then S.ConstrainText(t,math.max(1,w),math.max(1,h),8) end
    end
    local function Num(n)
        local value=tostring(n):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
        return value
    end
    -- Spectral uses the same progression, text fitting and lock rules as
    -- the standard bar. Only the widget opts into this thin track.
    local glow
    if spectral then
        track:SetColorTexture(.31,.24,.21,.70)
        fill:SetColorTexture(1,.80,.62,1)
        shine:SetColorTexture(1,.92,.72,1)
        glow=f:CreateTexture(nil,"OVERLAY")
        glow:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RankReveal\\Bloom.png")
        glow:SetBlendMode("ADD");glow:SetVertexColor(1,.55,.16,1)
    end
    function f.Paint(v,w,h,inline,compact)
        f:SetSize(w,h)
        local L=ns.Localization and ns.Localization.Text or function(t)return t end
        local F=ns.Localization and ns.Localization.Format or string.format
        local locked=v and not v.meetsUnlockLevel
        local showHint=locked and not inline and not compact
        local line=math.min(21,math.floor(h/(showHint and 3 or 2)))
        level:SetShown(v~=nil);xp:SetShown(v~=nil)
        hint:SetShown(not v or showHint==true)
        local icon=showHint and h>=60
        lock:SetShown(icon==true)
        if not v then Fit(hint,0,0,w,h,L("Duel Level unavailable"))
        elseif showHint then
            local pad=icon and 16 or 0
            Fit(hint,pad,h-line,w-pad,line,L("Ranked unlocks at Duel Level 3"))
            if icon then
                local width
                if hint.GetStringWidth then
                    local ok,value=pcall(hint.GetStringWidth,hint)
                    if ok and (not issecretvalue or not issecretvalue(value)) and type(value)=="number" then width=value end
                end
                Box(lock,f,math.max(0,(w-pad-(width or w))/2),h-line/2-7,12,14)
            end
        end
        rim:SetShown(v~=nil and not spectral);track:SetShown(v~=nil)
        local filled=v and v.levelXP>0
        fill:SetShown(filled==true);shine:SetShown(filled==true)
        if glow then glow:SetShown(filled==true) end
        if not v then return end
        local left=math.floor(w*(inline and .29 or compact and .43 or .51))
        local right=inline and math.floor(w*.33) or w-left
        local labelH=inline and h or compact and 14 or line
        Fit(level,0,0,left,labelH,F("Duel Level %d",v.level))
        Fit(xp,w-right,0,right,labelH,F("%s / %s XP",Num(v.levelXP),Num(v.nextLevelXP)))
        if spectral then
            local y=compact and 16 or labelH+5
            Box(track,f,0,y,w,2)
            if filled then
                local pixels=math.max(1,math.min(w,w*v.levelXP/v.nextLevelXP))
                Box(fill,f,0,y,pixels,2)
                Box(glow,f,pixels-11,y-10,22,22)
                Box(shine,f,pixels-1,y-2,2,6)
            end
            return
        end
        local x=inline and left+3 or 0
        local width=inline and w-left-right-6 or w
        local height=math.max(6,math.min(13,math.floor((inline and h*.52 or (h-line-(showHint and line or 0))*.66))))
        local y=math.floor(((inline and h or h+line-(showHint and line or 0))-height)/2)
        Box(rim,f,x,y,width,height);Box(track,f,x+1,y+1,width-2,height-2)
        if filled then
            local pixels=(width-4)*v.levelXP/v.nextLevelXP
            Box(fill,f,x+2,y+2,pixels,height-4);Box(shine,f,x+2,y+2,pixels,1)
        end
    end
    return f
end
