local _,ns=...
-- Manual visual checkpoint. First-launch persistence and feature previews
-- will be connected after the book shell has been accepted in both clients.
local H={};ns.Handbook=H
local S,M=ns.Style,ns.Motion
local ink={.23,.12,.06,1}
local muted={.40,.26,.13,1}
local red={.39,.11,.07,1}
local gold={.76,.51,.23,1}
local controlText={1,.85,.58,1}
local bookArt="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Handbook\\Book.tga"
local bookmarkIcons={"patchnotes","hall","leaderboard"}
local W,HEIGHT=1080,640
local artX,artW=120,960
local chapters={
    {title="Welcome, Duelist",short="Welcome",right="Getting started",
        intro="Welcome to Duels Reimagined, your companion for dueling in World of Warcraft. Discover your next challenge, follow your progress and learn from your fights.",
        left={{"The Duel Widget","Your quick access to duel challenges and preparation."},{"The Hall","Explore your dueling journey, profile and progress."},{"Combat Review","Inspect your recorded spell events and personal notes."}},
        steps={{"Your first duel","Learn the controls and duel preparation."},{"Competitive journey","Understand ranked and unranked duels."},{"Read at your own pace","Use the bookmarks, Back and Next to explore."}},
        tip="You can close the handbook at any time and reopen it from Options."},
    {title="Your First Duel",short="First Duel",right="Before the fight",
        intro="Open the Duel Widget, select the player you want to challenge and choose an available duel mode. WoW still controls the actual duel invitation.",
        left={{"Select your opponent","Target the duelist you intend to challenge."},{"Prepare","Check the widget for applicable buff reminders."},{"Stay inside the boundary","The boundary assistant can warn you as you approach the edge."}},
        steps={{"Choose a duel mode","A normal /duel is unranked."},{"Accept the challenge","Follow the native duel invitation and countdown."},{"After the duel","Review the available result and recorded observations."}},
        tip="No duel is started by reading this handbook. Some controls depend on your client and the current duel state."},
    {title="The Competitive Journey",short="Competition",right="Ranked & unranked",
        intro="The competitive features are designed around mutual agreement. Ordinary duels remain separate from ranked competition.",
        left={{"Unranked","Challenge players through the normal WoW duel flow."},{"Ranked","Both players must use a compatible addon and agree to the ranked challenge."},{"Placements","The planned ranking system begins with five placement matches."}},
        steps={{"Confirmed results","Only eligible, confirmed ranked results can affect rating."},{"Progress","The Hall is where rating and ranking information belongs."},{"Availability","Ranked play may be unavailable while private testing is locked."}},
        tip="This handbook does not enable competitive play or change your rating. Follow the actual in-game availability messages."},
}
local frame,page,back,nextButton,heading,rightHeading,intro,tip,number
local rows,bookmarks,labels={},{},{}
local dragging=false
local index=1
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
-- Use the same authored bronze plates, hover and click owner as the Hall.
-- The bookmark mount uses leather from the already installed book itself.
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
    heading:SetText(chapter.title);rightHeading:SetText(chapter.right);intro:SetText(chapter.intro);tip:SetText(chapter.tip)
    for i,r in ipairs(rows) do
        local source=i<=3 and chapter.left[i] or chapter.steps[i-3]
        r.title:SetText(source[1]);r.body:SetText(source[2])
    end
    for i,b in ipairs(bookmarks) do
        b:SetAlpha(1)
        b.bookSkin.selected:SetAlpha(i==index and .52 or 0)
        b.label:SetTextColor(unpack(i==index and {1,.92,.72,1} or {.88,.74,.53,1}))
    end
    back:SetEnabled(index>1);back:SetAlpha(index>1 and 1 or .48)
    nextButton.label:SetText(index==#chapters and "Finish preview" or "Next  >")
    number:SetText("Chapter "..index.." / "..#chapters)
    M.Stop(page,1)
    if animate then M.Stop(page,.40);M.Fade(page,1,.20) end
end
local function Select(i)
    if i<1 or i>#chapters or i==index then return end
    index=i;Render(true)
end
local function Close()
    if frame then frame:Hide() end
end
local function Build()
    if frame then return end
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
    -- All bookmarks overlap the book cover and stop before its paper.
    -- The rail is an exact crop of the leather from the existing artwork.
    local mount=f:CreateTexture(nil,"ARTWORK",nil,-2)
    mount:SetTexture(bookArt);mount:SetTexCoord(42/2048,80/2048,246/1024,397/1024)
    At(mount,f,artX-14,142,75,#chapters*42+8)
    local seam=f:CreateTexture(nil,"ARTWORK",nil,-1)
    seam:SetColorTexture(gold[1],gold[2],gold[3],.60)
    At(seam,f,artX+57,142,2,#chapters*42+8)
    local exit=Button(f,"X",Close,nil,true);At(exit,f,artX+875,67,36,32)
    for i,chapter in ipairs(chapters) do
        local target=i
        local b=Button(f,chapter.short,function()Select(target)end,bookmarkIcons[i])
        At(b,f,artX-91,147+(i-1)*42,153,39);bookmarks[i]=b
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
    -- Page text is above the artwork; controls remain native buttons.
    heading=Text(page,"",25,red,true,true);At(heading,page,artX+105,143,342,58);S.ConstrainText(heading,342,58,18,true)
    rightHeading=Text(page,"",25,red,true,true);At(rightHeading,page,artX+515,143,342,58);S.ConstrainText(rightHeading,342,58,18,true)
    intro=Text(page,"",16,ink);At(intro,page,artX+111,209,330,92);S.ConstrainText(intro,330,92,13,true)
    for side=1,2 do
        local x=side==1 and artX+111 or artX+521
        local top=side==1 and 310 or 211
        for i=1,3 do
            local y=top+(i-1)*67
            local row={title=Text(page,"",17,red,true),body=Text(page,"",14,ink)}
            At(row.title,page,x,y,330,23);At(row.body,page,x,y+24,330,41)
            S.ConstrainText(row.title,330,23,12);S.ConstrainText(row.body,330,41,11,true)
            rows[#rows+1]=row
        end
    end
    local rule=page:CreateTexture(nil,"ARTWORK");rule:SetColorTexture(.47,.28,.11,.65);At(rule,page,artX+521,423,330,1)
    tip=Text(page,"",14,muted);At(tip,page,artX+521,436,330,78);S.ConstrainText(tip,330,78,11,true)
    local skip=Button(f,"Skip Tutorial",Close);At(skip,f,artX+112,526,140,30)
    back=Button(f,"<  Back",function()Select(index-1)end);At(back,f,artX+603,526,92,30)
    nextButton=Button(f,"Next",function()if index==#chapters then Close()else Select(index+1)end end);At(nextButton,f,artX+706,526,145,30)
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
    Build();index=1;Fit();Render(false)
    for _,label in ipairs(labels) do S.RefreshFontRegion(label) end
    frame:Show();frame:Raise()
    return true
end
function H.Close()Close()end
function H.IsShown()return frame~=nil and frame:IsShown()end
