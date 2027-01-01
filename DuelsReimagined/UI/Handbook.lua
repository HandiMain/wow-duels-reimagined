local _,ns=...
local L=ns.Localization and ns.Localization.HandbookText or function(s)return s or "" end
-- Illustrated handbook: manual access plus character first-login offer.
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
-- Center the open pages. The bookmarks extend only to the left, so
-- reserve the larger distance from the spine on both sides when fitting.
local spine=artX+artW/2
local fitWidth=2*math.max(spine,W-spine)
local chapters

local frame,page,back,nextButton,heading,rightHeading,intro,tip,number,note,sketch
local rows,bookmarks,labels,staticLabels={},{},{},{}
local dragging=false
local index,spread=1,1
local tour,step,destination
local route={{"duel",1},{"duel",2},{"rank",1}}
local fitScale=1
local windowKey,turnKey={},{}
local opening,closing,turning,swapped=false,false,false,false
local leaf
local leafBands={}
local LEAF_BANDS=24
local function Reduced()
    return ns.Settings and ns.Settings.Get("reduceMotion")==true
end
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
    local f=S.Text(parent,L(value),size,color,false,display and "display" or nil)
    f:SetJustifyH(center and "CENTER" or "LEFT");f:SetJustifyV("TOP");f:SetWordWrap(true)
    labels[#labels+1]=f
    if value~="" then staticLabels[f]=value end
    return f
end
-- The footer retains the shared authored bronze controls.
local function Button(parent,value,fn,key,danger)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(150,34)
    local skin=S.MenuButton(b,key or "close",L(value),{
        textOnly=not key,danger=danger,labelColor=controlText,labelSize=14,outline=false,
    })
    b.bookSkin=skin;labels[#labels+1]=b.label
    staticLabels[b.label]=value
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
        fitScale=math.min(1,(w-32)/fitWidth,(h-32)/HEIGHT)
        frame:SetScale(fitScale)
    end
end
local function Render()
    local chapter=chapters[index]
    local content=chapter.spreads[spread]
    heading:SetText(L(content.title));rightHeading:SetText(L(content.right));intro:SetText(L(content.intro));tip:SetText(L(content.tip));note:SetText(L(content.note))
    local artIndex=chapter.art-1
    local x,y=artIndex%4,math.floor(artIndex/4)
    sketch:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
    for i,r in ipairs(rows) do
        local source=content.steps[i]
        r.title:SetText(L(source[1]));r.body:SetText(L(source[2]))
    end
    local cell=chapter.art-1
    local u,v=(cell%8)/8,.5+math.floor(cell/8)/8
    page.chapterEmblem:SetTexCoord(u,u+.125,v,v+.125)
    for label,english in pairs(staticLabels) do label:SetText(L(english)) end
    for i,b in ipairs(bookmarks) do
        b:SetAlpha(1)
        b.selected:SetAlpha(i==index and 1 or 0)
        b.label:SetTextColor(unpack(i==index and {1,.92,.72,1} or {.88,.74,.53,1}))
    end
    local canBack=(step or 0)>0 or index>1 or spread>1
    local last=index==#chapters and spread==#chapter.spreads
    back:SetEnabled(canBack);back:SetAlpha(canBack and 1 or .48)
    nextButton.label:SetText(last and L("Finish") or L("Next  >"))
    local format="Chapter %d/%d  |  %d/%d"
    local F=ns.Localization and ns.Localization.HandbookFormat or string.format
    if step then
        tour:Hide()
        At(number,frame,artX+335,533,184,20)
        number:SetText(L("Quick Tour").."     "..step.." / "..#route)
        if step==#route then
            nextButton.label:SetText(L(destination=="matchhistory" and "Match History" or "The Hall"))
        end
    else
        tour:Show()
        At(number,frame,artX+257,533,184,20)
        number:SetText(F(format,index,#chapters,spread,#chapter.spreads))
    end
    for _,label in ipairs(labels) do S.RefreshFontRegion(label) end
end

-- One transient paper leaf, using the existing parchment rather than a
-- screenshot or baked letters. The spine is the pivot. Only the leaf
-- compresses horizontally; the live type is never scaled sideways.
local function ResetTurn()
    M.Stop(turnKey)
    turning,swapped=false,false
    if leaf then leaf:Hide();leaf:SetAlpha(0) end
    if page then page:SetAlpha(1) end
end
local function FinishTurn()
    if not turning then return end
    if not swapped then Render() end
    ResetTurn()
end
local function PaintLeaf(direction,p)
    local first=p<.5
    local half=first and p*2 or (p-.5)*2
    local side=first and direction or -direction
    local reach=first and math.cos(half*math.pi/2) or math.sin(half*math.pi/2)
    local curl=math.sin(math.pi*p)
    local top,height=127+4*curl,395-8*curl
    local u1,u2=side>0 and 520/1280 or 110/1280,side>0 and 870/1280 or 440/1280
    for i,band in ipairs(leafBands) do
        local v=(i-.5)/LEAF_BANDS
        -- The upper free corner leads the turn. The middle bows outward
        -- and the two corners taper as the paper flexes.
        local bow=math.sin(math.pi*v)
        local taper=.10*(1-v)+.15*(1-bow)^2
        local width=math.max(1,386*reach*(1-curl*taper))
        local y=top+(i-1)*height/LEAF_BANDS
        local h=height/LEAF_BANDS+.25
        local x=side>0 and spine or spine-width
        At(band.paper,leaf,x,y,width,h)
        local tv1=130/640+395/640*(i-1)/LEAF_BANDS
        local tv2=130/640+395/640*i/LEAF_BANDS
        band.paper:SetTexCoord(u1,u2,tv1,tv2)
        if first then band.paper:SetVertexColor(1,.98,.94,1)
        else band.paper:SetVertexColor(.93,.88,.79,1) end
        local sw=math.max(.5,math.min(32,width*.24))
        local outer=side>0 and x+width or x
        if band.gradient then
            local shade=side>0 and band.rightShade or band.leftShade
            local other=side>0 and band.leftShade or band.rightShade
            other:Hide();shade:Show()
            At(shade,leaf,side>0 and outer-sw or outer,y,sw,h)
            shade:SetAlpha(.44+.30*curl)
        else
            for j,shade in ipairs(band.shades) do
                local w=sw*j/3
                At(shade,leaf,side>0 and outer-w or outer,y,w,h)
                shade:SetAlpha((.13-.028*j)*(.55+.45*curl))
            end
        end
        local edge=math.max(.4,math.min(1.7,width*.08))
        At(band.edge,leaf,side>0 and outer-edge or outer,y,edge,h)
        band.edge:SetAlpha(.20+.27*curl)
    end
    -- Crossfade only at the endpoints; the fold is opaque in between.
    leaf:SetAlpha(math.min(1,p*22,(1-p)*22))
end
local function StartTurn(i,s)
    if ns.InterfaceAudio then ns.InterfaceAudio.Play("book") end
    local direction=(i>index or (i==index and s>spread)) and 1 or -1
    index,spread=i,s
    if Reduced() then Render();ResetTurn();return end
    turning,swapped=true,false
    leaf:Show();PaintLeaf(direction,0)
    M.Value(turnKey,0,1,.38,function(_,p)
        if not turning then return end
        if Reduced() or p>=1 then FinishTurn();return end
        if p>=.5 and not swapped then swapped=true;Render() end
        page:SetAlpha(p<.5 and math.max(0,1-p*2.7) or math.min(1,(p-.5)*3.2))
        PaintLeaf(direction,p)
    end)
end
local function Select(i)
    if closing or i<1 or i>#chapters then return end
    FinishTurn()
    if step then step=nil;Render() end
    if i==index and spread==1 then return end
    StartTurn(i,1)
end

local function SnapWindow()
    M.Stop(windowKey)
    opening,closing=false,false
    if frame then frame:SetAlpha(1);frame:SetScale(fitScale) end
end
local function Close()
    -- Native Escape, combat, cinematic and external forced closes must not
    -- leave a fading or clickable window behind.
    if frame then frame:Hide() end
end
local function AnimateClose()
    if not frame or not frame:IsShown() or closing then return end
    if ns.InterfaceAudio then ns.InterfaceAudio.Play("close") end
    FinishTurn();StopDrag()
    local alpha=frame:GetAlpha()
    SnapWindow()
    if Reduced() or Blocked() then Close();return end
    closing=true;frame:SetAlpha(alpha)
    M.Value(windowKey,0,1,.18,function(_,p)
        if not closing then return end
        if Reduced() or p>=1 then Close();return end
        frame:SetAlpha(alpha*(1-p));frame:SetScale(fitScale*(1-.035*p))
    end)
end
local function AnimateOpen()
    if Reduced() then SnapWindow();return end
    opening=true
    frame:SetAlpha(0);frame:SetScale(fitScale*.96)
    M.Value(windowKey,0,1,.24,function(_,p)
        if not opening then return end
        if Reduced() or p>=1 then SnapWindow();return end
        frame:SetAlpha(p);frame:SetScale(fitScale*(.96+.04*p))
    end)
end
-- Follow the existing translated pages without creating a second tutorial
-- or storing progress. Clicking a bookmark returns to free reading.
local function TourPage(n)
    if closing or Blocked() then return end
    FinishTurn()
    if n==0 then
        step=nil;StartTurn(1,1);return
    end
    if n>#route then
        local section=destination
        Close()
        if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
        if ns.Window.frame:IsShown() then
            ns.Navigation.SelectKey(section,section=="matchhistory" and "history" or "overview")
        end
        return
    end
    if n==#route then
        local store=ns.CompetitiveStorage
        local snapshot=store and store.ReadLocalHistory and store.ReadLocalHistory()
        destination=snapshot and snapshot.history and #snapshot.history>0 and "matchhistory" or "hall"
    end
    local target=route[n]
    for i,chapter in ipairs(chapters) do
        if chapter.key==target[1] then
            step=n
            if i==index and spread==target[2] then Render() else StartTurn(i,target[2]) end
            return
        end
    end
end
local function Turn(direction)
    if closing then return end
    FinishTurn()
    if step then TourPage(step+direction);return end
    if direction>0 then
        if spread<#chapters[index].spreads then StartTurn(index,spread+1)
        elseif index<#chapters then StartTurn(index+1,1)
        else AnimateClose() end
    elseif spread>1 then StartTurn(index,spread-1)
    elseif index>1 then StartTurn(index-1,#chapters[index-1].spreads) end
end
-- Keep the language repaint outside the already large constructor.
function H.RefreshLanguage()
    if not frame or not frame:IsShown() then return end
    FinishTurn();SnapWindow();Render()
end
local function BuildPages(f)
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
        local x,y=artX+521,198+(i-1)*95
        local row={title=Text(page,"",17,red,true),body=Text(page,"",14,ink)}
        At(row.title,page,x,y,330,22);At(row.body,page,x,y+24,330,69)
        S.ConstrainText(row.title,330,22,12);S.ConstrainText(row.body,330,69,10,true)
        rows[#rows+1]=row
        if i<3 then Rule(x,y+93) end
    end
    Rule(artX+521,485)
    Emblem(page,11,artX+521,492,22)
    tip=Text(page,"",12,muted);At(tip,page,artX+548,491,303,32);S.ConstrainText(tip,303,32,10,true)
    -- One non-interactive leaf above the ink. Allocate the fixed samples
    -- once; Motion owns all updates and stops completely between turns.
    leaf=CreateFrame("Frame",nil,f)
    leaf:SetAllPoints(f);leaf:SetFrameLevel(page:GetFrameLevel()+3);leaf:EnableMouse(false)
    local function Shade()
        local t=leaf:CreateTexture(nil,"ARTWORK")
        t:SetColorTexture(.28,.13,.04,1);return t
    end
    local function Gradient(t,left)
        if type(t.SetGradient)~="function" or type(CreateColor)~="function" then return false end
        local dark,clear=CreateColor(.28,.13,.04,.62),CreateColor(.28,.13,.04,0)
        return pcall(t.SetGradient,t,"HORIZONTAL",left and dark or clear,left and clear or dark)
    end
    for i=1,LEAF_BANDS do
        local band={}
        band.paper=leaf:CreateTexture(nil,"BACKGROUND");band.paper:SetTexture(bookArt)
        band.leftShade,band.rightShade=Shade(),Shade()
        band.gradient=Gradient(band.leftShade,true) and Gradient(band.rightShade,false)
        band.leftShade:Hide();band.rightShade:Hide()
        if not band.gradient then band.shades={Shade(),Shade(),Shade()} end
        band.edge=leaf:CreateTexture(nil,"OVERLAY");band.edge:SetColorTexture(.97,.84,.57,1)
        leafBands[i]=band
    end
    leaf:Hide();leaf:SetAlpha(0)
end
local function Build()
    if frame then return end
    chapters=ns.HandbookChapters(ns.Client.IsRetail())
    local f=CreateFrame("Frame","DuelsReimaginedHandbook",UIParent);frame=f;H.frame=f
    f:SetSize(W,HEIGHT)
    f:SetPoint("CENTER",UIParent,"CENTER",W/2-artX-artW/2,0)
    f:SetFrameStrata("DIALOG");f:SetToplevel(true)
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
    S.ConstrainText(leftTitle,130,28,11);S.ConstrainText(rightTitle,130,28,11)
    -- The index sits against the cover. Selected tabs extend toward the paper.
    local mount=f:CreateTexture(nil,"ARTWORK",nil,-2)
    mount:SetTexture(bookArt);mount:SetTexCoord(42/2048,80/2048,246/1024,397/1024)
    local tabTop,tabStep=129,33
    At(mount,f,artX-24,tabTop-5,84,#chapters*tabStep+7)
    local exit=Button(f,"X",AnimateClose,nil,true);At(exit,f,artX+875,67,36,32)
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
        if Blocked() or closing then return end
        if opening then SnapWindow() end
        dragging=true;f:StartMoving()
    end)
    grip:SetScript("OnDragStop",StopDrag)
    grip:HookScript("OnHide",StopDrag)
    if ns.Widgets.LanguageSelector then
        local language=ns.Widgets.LanguageSelector(f,f,"handbook",H.RefreshLanguage,function()
            if Blocked() or closing then return false end
            FinishTurn();StopDrag();return true
        end)
        if language then
            At(language,f,artX+809,67,54,32)
            language:SetFrameLevel(f:GetFrameLevel()+8)
            H.languageButton=language
        end
    end
    BuildPages(f)
    local skip=Button(f,"Skip Tutorial",AnimateClose);At(skip,f,artX+112,526,140,30)
    back=Button(f,"<  Back",function()Turn(-1)end);At(back,f,artX+603,526,92,30)
    nextButton=Button(f,"Next",function()Turn(1)end);At(nextButton,f,artX+706,526,145,30)
    S.ConstrainText(nextButton.label,128,24,10)
    number=Text(f,"",13,muted,false,true);At(number,f,artX+257,533,184,20);S.ConstrainText(number,184,20,10)
    tour=Button(f,"Quick Tour",function()TourPage(1)end);At(tour,f,artX+446,526,146,30)
    S.ConstrainText(tour.label,130,24,10)
    for _,label in ipairs(labels) do S.RefreshFontRegion(label) end
    -- Only a shown window owns these lifecycle events; no keyboard capture
    -- or idle polling. Escape is handled by the normal special-frame list.
    f:SetScript("OnEvent",function(_,event)
        if event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" then
            if closing then Close() else FinishTurn();SnapWindow();Fit() end
        else Close() end
    end)
    f:SetScript("OnShow",function(self)
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        pcall(self.RegisterEvent,self,"CINEMATIC_START")
        pcall(self.RegisterEvent,self,"DISPLAY_SIZE_CHANGED")
        pcall(self.RegisterEvent,self,"UI_SCALE_CHANGED")
    end)
    f:SetScript("OnHide",function(self)
        step,destination=nil,nil
        StopDrag();self:UnregisterAllEvents();ResetTurn();SnapWindow()
    end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedHandbook") end
    if ns.Controller then ns.Controller.RegisterWindow(f) end
end
function H.CanOpen() return not Blocked() end
function H.Open(chapterKey,spreadIndex)
    if Blocked() then return false,"Finish combat or layout editing before opening the handbook." end
    if ns.Feedback and ns.Feedback.HideDiscovery then ns.Feedback.HideDiscovery() end
    Build();ResetTurn();SnapWindow();index,spread=1,1
    step,destination=nil,nil
    if type(chapterKey)=="string" then
        for i,chapter in ipairs(chapters) do
            if chapter.key==chapterKey then
                index=i;spread=math.max(1,math.min(#chapter.spreads,math.floor(tonumber(spreadIndex) or 1)));break
            end
        end
    end
    Fit();Render()
    frame:Show();frame:Raise();AnimateOpen()
    -- Mark only a window that was actually shown. Closing it through Escape,
    -- combat or a reload must not trigger the first-login offer again.
    if frame:IsShown() and ns.Settings and ns.Settings.PrepareHandbook and
        ns.Settings.PrepareHandbook() and ns.Settings.AcknowledgeHandbook then
        ns.Settings.AcknowledgeHandbook()
    end
    if ns.InterfaceAudio then ns.InterfaceAudio.Play("open") end
    return true
end
function H.MaybeOpen()
    if not ns.Settings or not ns.Settings.PrepareHandbook or
        not ns.Settings.PrepareHandbook() then return false end
    if H.IsShown() then return true end
    if Blocked() then return false end
    return H.Open()
end
function H.Close()Close()end
function H.IsShown()return frame~=nil and frame:IsShown()end

-- One short startup wake, independent of the main window. On a blocked
-- entry, use native safe-transition events rather than an idle polling loop.
local login=CreateFrame("Frame")
local entered,scheduled,finished=false,false,false
local function StopLogin()
    finished=true
    login:UnregisterAllEvents()
end
local function ScheduleLogin()
    if finished or scheduled or not entered then return end
    scheduled=true
    C_Timer.After(.75,function()
        scheduled=false
        if finished then return end
        if not ns.Settings or not ns.Settings.PrepareHandbook or not ns.Settings.PrepareHandbook() then
            StopLogin();return
        end
        if H.MaybeOpen() then StopLogin() end
    end)
end
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(login.RegisterEvent,login,"CINEMATIC_STOP")
pcall(login.RegisterEvent,login,"STOP_MOVIE")
login:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_ENTERING_WORLD" then entered=true end
    ScheduleLogin()
end)
