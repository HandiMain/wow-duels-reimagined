local _,ns=...
-- Release-facing illustrated handbook. Manual access is kept until the
-- once-only first-launch lifecycle is enabled in its own checkpoint.
local H={};ns.Handbook=H
local S,M=ns.Style,ns.Motion
local ink={.23,.12,.06,1}
local muted={.40,.26,.13,1}
local red={.39,.11,.07,1}
local controlText={1,.85,.58,1}
local bookArt="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Handbook\\Book.tga"
local sketchArt="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Handbook\\HandbookSketches.png"
local tabArt="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Handbook\\HandbookTabs.png"
local W,HEIGHT=1120,640
local artX,artW=160,960
local chapters

local frame,page,back,nextButton,heading,rightHeading,intro,tip,number,note,sketch
local rows,bookmarks,labels={},{},{}
local dragging=false
local index,spread=1,1
local function Blocked()
    for _,fn in ipairs({InCombatLockdown or function()return true end,InCinematic or function()return false end,IsInCinematicScene or function()return false end}) do
        local ok,v=pcall(fn)
        if not ok then return true end
        if type(issecretvalue)=="function" then local good,secret=pcall(issecretvalue,v);if not good or secret then return true end end
        if v then return true end
    end
    return ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive() or false
end
local function At(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Text(parent,value,size,color,display,center)
    local f=S.Text(parent,value,size,color,false,display and "display" or nil)
    f:SetJustifyH(center and "CENTER" or "LEFT");f:SetJustifyV("TOP");f:SetWordWrap(true)
    labels[#labels+1]=f
    return f
end
-- The footer retains the shared authored bronze controls.
local function Button(parent,value,fn,key,danger)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(150,34)
    local skin=S.MenuButton(b,key or "close",value,{
        textOnly=not key,danger=danger,labelColor=controlText,labelSize=14,outline=false,
    })
    b.bookSkin=skin;labels[#labels+1]=b.label
    b:SetScript("OnClick",fn)
    return b
end
-- The book's own extracted beveled leather tab artwork is kept apart
-- from live text and independent gold emblems. Use the shared press owner.
local function Emblem(parent,cell,x,y,size,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK",nil,2)
    t:SetTexture(tabArt)
    local u,v=(cell%8)/8,.5+math.floor(cell/8)/8
    t:SetTexCoord(u,u+.125,v,v+.125);At(t,parent,x,y,size,size)
    if ns.Chrome then ns.Chrome.Sharp(t) end
    return t
end
local function Bookmark(parent,chapter,fn)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(183,32);b:RegisterForClicks("LeftButtonUp")
    local function Plate(active,level)
        local t=b:CreateTexture(nil,"ARTWORK",nil,level)
        t:SetTexture(tabArt)
        t:SetTexCoord(0,1,active and 0 or .25,active and .25 or .5)
        if active then t:SetAllPoints(b)
        else At(t,b,4,0,174,32) end
        if ns.Chrome then ns.Chrome.Sharp(t) end
        return t
    end
    b.base=Plate(false,-2)
    b.selected=Plate(true,-1);b.selected:SetAlpha(0)
    local hover=Plate(true,0);hover:SetAlpha(0)
    Emblem(b,chapter.art-1,12,4,24)
    b.label=Text(b,chapter.short,13,controlText,false,false)
    b.label:SetJustifyV("MIDDLE");At(b.label,b,40,2,130,28)
    S.ConstrainText(b.label,130,28,10)
    b:SetScript("OnClick",fn)
    b:HookScript("OnEnter",function(self)
        if self:IsEnabled() then M.Fade(hover,.25,M.Duration("quick")) end
    end)
    b:HookScript("OnLeave",function()M.Fade(hover,0,M.Duration("quick"))end)
    ns.Widgets.PressFeedback(b,hover,{hoverAlpha=.25,clickAlpha=.30,
        flashFactory=function()return Plate(true,1)end})
    return b
end
local function StopDrag()
    if dragging and frame then frame:StopMovingOrSizing() end
    dragging=false
end
local function Fill(parent,x,y,w,h,r,g,b,a)
    local t=parent:CreateTexture(nil,"BACKGROUND");t:SetColorTexture(r,g,b,a or 1)
    At(t,parent,x,y,w,h);return t
end
local function Fit()
    if not frame then return end
    StopDrag()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if type(w)=="number" and type(h)=="number" and w>40 and h>40 then
        frame:SetScale(math.min(1,(w-32)/W,(h-32)/HEIGHT))
    end
end
local function Render(animate)
    local chapter=chapters[index]
    local content=chapter.spreads[spread]
    heading:SetText(content.title);rightHeading:SetText(content.right);intro:SetText(content.intro);tip:SetText(content.tip);note:SetText(content.note)
    local artIndex=chapter.art-1
    local x,y=artIndex%4,math.floor(artIndex/4)
    sketch:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
    for i,r in ipairs(rows) do
        local source=content.steps[i]
        r.title:SetText(source[1]);r.body:SetText(source[2])
    end
    local cell=chapter.art-1
    local u,v=(cell%8)/8,.5+math.floor(cell/8)/8
    page.chapterEmblem:SetTexCoord(u,u+.125,v,v+.125)
    for i,b in ipairs(bookmarks) do
        b:SetAlpha(1)
        b.selected:SetAlpha(i==index and 1 or 0)
        b.label:SetTextColor(unpack(i==index and {1,.92,.72,1} or {.88,.74,.53,1}))
    end
    local canBack=index>1 or spread>1
    local last=index==#chapters and spread==#chapter.spreads
    back:SetEnabled(canBack);back:SetAlpha(canBack and 1 or .48)
    nextButton.label:SetText(last and "Finish" or "Next  >")
    number:SetText("Chapter "..index.."/"..#chapters.."  |  "..spread.."/"..#chapter.spreads)
    for _,label in ipairs(labels) do S.RefreshFontRegion(label) end
    M.Stop(page,1)
    if animate then M.Stop(page,.40);M.Fade(page,1,.20) end
end
local function Select(i)
    if i<1 or i>#chapters or (i==index and spread==1) then return end
    index,spread=i,1;Render(true)
end
local function Close()
    if frame then frame:Hide() end
end
local function Turn(direction)
    if direction>0 then
        if spread<#chapters[index].spreads then spread=spread+1
        elseif index<#chapters then index,spread=index+1,1
        else Close();return end
    elseif spread>1 then spread=spread-1
    elseif index>1 then index=index-1;spread=#chapters[index].spreads
    else return end
    Render(true)
end
local function Build()
    if frame then return end
    chapters=ns.HandbookChapters(ns.Client.IsRetail())
    local f=CreateFrame("Frame","DuelsReimaginedHandbook",UIParent);frame=f;H.frame=f
    f:SetSize(W,HEIGHT);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG");f:SetToplevel(true)
    f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true);f:Hide()
    -- The fallback is confined to the paper and plaque footprint; missing
    -- optional preview art does not make the controls unreadable.
    Fill(f,artX+90,109,780,449,.88,.76,.53)
    Fill(f,artX+285,49,390,48,.22,.11,.07)
    Fill(f,artX+478,112,4,442,.55,.37,.18,.7)
    local art=f:CreateTexture(nil,"BORDER")
    art:SetTexture(bookArt)
    art:SetTexCoord(0,.75,0,1);At(art,f,artX,0,artW,HEIGHT)
    local leftTitle=Text(f,"The Duelist's",17,{1,.84,.48,1},true,true)
    local rightTitle=Text(f,"Handbook",17,{1,.84,.48,1},true,true)
    At(leftTitle,f,artX+291,57,130,28);At(rightTitle,f,artX+541,57,130,28)
    -- The index sits against the cover. Selected tabs extend toward the paper.
    local mount=f:CreateTexture(nil,"ARTWORK",nil,-2)
    mount:SetTexture(bookArt);mount:SetTexCoord(42/2048,80/2048,246/1024,397/1024)
    local tabTop,tabStep=129,33
    At(mount,f,artX-24,tabTop-5,84,#chapters*tabStep+7)
    local exit=Button(f,"X",Close,nil,true);At(exit,f,artX+875,67,36,32)
    for i,chapter in ipairs(chapters) do
        local target=i
        local b=Bookmark(f,chapter,function()Select(target)end)
        At(b,f,artX-125,tabTop+(i-1)*tabStep,183,32);bookmarks[i]=b
    end
    local grip=CreateFrame("Frame",nil,f)
    grip:SetFrameLevel(f:GetFrameLevel()+5)
    At(grip,f,artX+65,8,796,113)
    grip:EnableMouse(true);grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart",function()
        if Blocked() then return end
        dragging=true;f:StartMoving()
    end)
    grip:SetScript("OnDragStop",StopDrag)
    grip:HookScript("OnHide",StopDrag)
    page=CreateFrame("Frame",nil,f);page:SetAllPoints(f);page:EnableMouse(false)
    -- One two-page layout for every spread. Native text and controls remain
    -- independent of the transparent manuscript illustration atlas.
    heading=Text(page,"",25,red,true,true);At(heading,page,artX+105,139,342,51);S.ConstrainText(heading,342,51,18,true)
    rightHeading=Text(page,"",23,red,true,true);At(rightHeading,page,artX+547,139,310,51);S.ConstrainText(rightHeading,310,51,17,true)
    page.chapterEmblem=Emblem(page,0,artX+520,142,27)
    local function Rule(x,y)
        local line=page:CreateTexture(nil,"ARTWORK")
        line:SetColorTexture(.47,.28,.11,.63);At(line,page,x,y,330,1)
    end
    Rule(artX+111,190);Rule(artX+521,190)
    intro=Text(page,"",15,ink);At(intro,page,artX+111,200,330,132);S.ConstrainText(intro,330,132,12,true)
    sketch=page:CreateTexture(nil,"ARTWORK")
    sketch:SetTexture(sketchArt);At(sketch,page,artX+135,329,282,141)
    if ns.Chrome then ns.Chrome.Sharp(sketch) end
    note=Text(page,"",16,red,true,true);At(note,page,artX+111,474,330,44);S.ConstrainText(note,330,44,12,true)
    for i=1,3 do
        local x,y=artX+521,200+(i-1)*94
        local row={title=Text(page,"",17,red,true),body=Text(page,"",14,ink)}
        At(row.title,page,x,y,330,22);At(row.body,page,x,y+25,330,66)
        S.ConstrainText(row.title,330,22,12);S.ConstrainText(row.body,330,66,11,true)
        rows[#rows+1]=row
        if i<3 then Rule(x,y+91) end
    end
    Rule(artX+521,485)
    Emblem(page,11,artX+521,492,22)
    tip=Text(page,"",12,muted);At(tip,page,artX+548,491,303,32);S.ConstrainText(tip,303,32,10,true)
    local skip=Button(f,"Skip Tutorial",Close);At(skip,f,artX+112,526,140,30)
    back=Button(f,"<  Back",function()Turn(-1)end);At(back,f,artX+603,526,92,30)
    nextButton=Button(f,"Next",function()Turn(1)end);At(nextButton,f,artX+706,526,145,30)
    number=Text(f,"",13,muted,false,true);At(number,f,artX+283,533,205,20);S.ConstrainText(number,205,20,10)
    for _,label in ipairs(labels) do S.RefreshFontRegion(label) end
    -- Only a shown window owns these lifecycle events; no keyboard capture
    -- or idle polling. Escape is handled by the normal special-frame list.
    f:SetScript("OnEvent",function(_,event)
        if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" then Fit() else Close() end
    end)
    f:SetScript("OnShow",function(self)
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        pcall(self.RegisterEvent,self,"CINEMATIC_START")
        pcall(self.RegisterEvent,self,"DISPLAY_SIZE_CHANGED")
        pcall(self.RegisterEvent,self,"UI_SCALE_CHANGED")
    end)
    f:SetScript("OnHide",function(self)
        StopDrag();self:UnregisterAllEvents();M.Stop(page,1)
    end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedHandbook") end
end
function H.Open()
    if Blocked() then return false,"Finish combat or layout editing before opening the handbook." end
    Build();index,spread=1,1;Fit();Render(false)
    frame:Show();frame:Raise()
    return true
end
function H.Close()Close()end
function H.IsShown()return frame~=nil and frame:IsShown()end
