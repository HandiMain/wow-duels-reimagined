local _,ns=...
-- SP12: presentation only. The native countdown owns timing and numbers.
local V=ns.SpectatorBroadcast
if not V then return end
local I={};ns.SpectatorIntro=I
local S,Style,C=ns.RuntimeSafety,ns.Style,ns.Style.color
local root,canvas,panels,caption,simNumber,simLabel
local mode,liveTimer,deadline,fade,hookedNumbers,hookedFree
local function Tr(s) return ns.Localization.Text(s) end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return S.Plain(v) end
end
local function Plain(v,kind) return S.Plain(v,nil,kind) end
local function Enabled()
    return V.IsEnabled() and ns.Settings.Get("spectatorIntroEnabled")==true
end
local function Number(v)
    v=Plain(v,"number")
    if v and v==v and math.abs(v)<math.huge then return v end
end
local function Label(parent,size,color)
    local f=Style.Text(parent,"",size,color or C.text,true)
    f:SetJustifyH("CENTER")
    return f
end
local function Texture(parent)
    local t=parent:CreateTexture(nil,"ARTWORK")
    return t
end
local function Build()
    root=CreateFrame("Frame",nil,UIParent);root:SetAllPoints(UIParent)
    root:SetFrameStrata("HIGH");root:EnableMouse(false);root:Hide()
    canvas=CreateFrame("Frame",nil,root);canvas:SetSize(690,340);canvas:SetPoint("CENTER",root,"CENTER");canvas:EnableMouse(false)
    panels={}
    for side=1,2 do
        local p=CreateFrame("Frame",nil,canvas);p:SetSize(250,340);p:EnableMouse(false)
        Style.Plate(p,"organizerPanel",{corner=20})
        p.title=Label(p,22,C.pale);p.title:SetPoint("TOP",p,"TOP",0,-13)
        Style.ConstrainText(p.title,220,32,12,false)
        local rule=Texture(p);rule:SetColorTexture(.82,.61,.29,.8)
        rule:SetPoint("TOPLEFT",p,"TOPLEFT",18,-48);rule:SetPoint("TOPRIGHT",p,"TOPRIGHT",-18,-48);rule:SetHeight(1)
        p.rows={}
        for i=1,5 do
            local row=CreateFrame("Frame",nil,p);row:SetSize(224,49)
            row:SetPoint("TOP",p,"TOP",0,-54-(i-1)*53)
            Style.Plate(row,"studioCard",{corner=9})
            row.icon=Texture(row);row.icon:SetSize(37,37);row.icon:SetPoint("LEFT",row,"LEFT",8,0)
            row.spec=Texture(row);row.spec:SetSize(24,24);row.spec:SetPoint("RIGHT",row,"RIGHT",-9,0)
            row.name=Label(row,17,C.pale)
            row.name:SetPoint("LEFT",row,"LEFT",53,0);row.name:SetJustifyH("LEFT")
            Style.ConstrainText(row.name,136,35,10,false)
            p.rows[i]=row
        end
        panels[side]=p
    end
    caption=Label(canvas,19,C.pale);caption:SetText(Tr("Match introduction"))
    simNumber=Label(canvas,72,C.pale)
    simLabel=Label(canvas,10,C.muted);simLabel:SetText(Tr("SOLO PREVIEW - SIMULATED"))
    root:HookScript("OnSizeChanged",function() if mode then I.Relayout() end end)
end
function I.Relayout()
    if not root or not mode then return end
    local w,h=Number(root:GetWidth()),Number(root:GetHeight())
    if not w or not h then return end
    -- Keep the middle gap clear for Blizzard's DIALOG-strata countdown,
    -- and leave the outer ~23% of each edge to the existing player cards.
    local gap=math.min(200,w*.23)
    local scale=math.min(1.15,(w*.51-gap)/500,h*.48/340)
    if scale<.40 then I.Hide();return end
    canvas:SetScale(scale)
    canvas:SetSize(500+gap/scale,340)
    for side,p in ipairs(panels) do
        p:ClearAllPoints()
        p:SetPoint("CENTER",canvas,"CENTER",(side==1 and -1 or 1)*(125+gap/(2*scale)),0)
    end
    caption:ClearAllPoints();caption:SetPoint("CENTER",canvas,"CENTER",0,194)
    simNumber:ClearAllPoints();simNumber:SetPoint("CENTER",canvas,"CENTER",0,0)
    simLabel:ClearAllPoints();simLabel:SetPoint("TOP",simNumber,"BOTTOM",0,-5)
end
function I.Hide()
    mode,liveTimer,deadline,fade=nil,nil,nil,nil
    if root then
        if ns.Motion then ns.Motion.Stop(root,1) end
        root:SetScript("OnUpdate",nil);root:Hide()
    end
end
function I.StopLive() if mode=="live" then I.Hide() end end
function I.StopPreview() if mode=="preview" then I.Hide() end end
function I.IsActive() return mode~=nil and root and root:IsShown() end
local function FadeOut()
    if not mode or fade then return end
    fade=true
    if ns.Motion then
        ns.Motion.Value(root,root:GetAlpha(),0,.16,function(_,v)
            root:SetAlpha(v)
            if v<=0 then I.Hide() end
        end)
    else I.Hide() end
end
local function Render(teamNames,rosters,nextMode)
    if not Enabled() or #rosters[1]==0 or #rosters[2]==0 then I.Hide();return false end
    if not root then Build() end
    if mode~=nextMode or fade then I.Hide() end
    local entering=not mode
    mode=nextMode
    local n=math.max(#rosters[1],#rosters[2])
    for side,p in ipairs(panels) do
        p:SetHeight(65+53*n)
        p.title:SetText(teamNames[side] or "")
        for i,row in ipairs(p.rows) do
            local player=rosters[side][i]
            row:SetShown(player~=nil)
            if player then
                row.name:SetText(player.name)
                row.icon:SetShown(player.atlas~=nil)
                if player.atlas then row.icon:SetAtlas(player.atlas) end
                row.spec:SetShown(player.spec~=nil)
                if player.spec then row.spec:SetTexture(player.spec) end
            end
        end
    end
    simNumber:SetShown(mode=="preview");simLabel:SetShown(mode=="preview")
    I.Relayout()
    if not mode then return false end
    root:Show()
    if entering then
        if ns.Motion then ns.Motion.Stop(root,0);ns.Motion.Fade(root,1,.24) else root:SetAlpha(1) end
    end
    return true
end
local function SpecIcon(data)
    if not S.Accessible(data) or type(data)~="table" then return nil end
    local id=Number(data.specialization)
    if not id or id<=0 or type(GetSpecializationInfoByID)~="function" then return nil end
    local ok,_,_,_,icon=pcall(GetSpecializationInfoByID,id)
    if ok then return Number(icon) end
end
local function NativeRoster(commentator)
    local teams=commentator.unitFrames
    if not S.Accessible(teams) or type(teams)~="table" then return end
    local names,rosters={},{{},{}}
    for side=1,2 do
        local rows=teams[side]
        if not S.Accessible(rows) or type(rows)~="table" or #rows>5 then return end
        names[side]=Plain(Read(commentator.Scoreboard.GetTeamName,commentator.Scoreboard,side),"string")
        if not names[side] or names[side]=="" then return end
        for _,row in ipairs(rows) do
            if S.Accessible(row) then
                local name=Plain(Read(row.GetPlayerName,row),"string")
                local icon=row.Circle and row.Circle.ClassIcon
                local atlas=icon and Plain(Read(icon.GetAtlas,icon),"string")
                if name and name~="" then
                    rosters[side][#rosters[side]+1]={name=name,atlas=atlas,spec=SpecIcon(row.playerData)}
                end
            end
        end
    end
    return names,rosters
end
local function LiveGate()
    local c=_G.Commentator
    if not Enabled() or not V.IsLive() or V.GetStatus()~="styled_unverified"
        or Read(InCombatLockdown)~=false or not c or Plain(c.state,"string")~="prematch"
        or not c.Scoreboard or Read(c.Scoreboard.IsShown,c.Scoreboard)~=true then return end
    return c
end
local function TimerKind()
    return Enum and Enum.StartTimerType and Enum.StartTimerType.PvPBeginTimer
end
local function TimerValid(timer)
    local kind=TimerKind()
    return kind~=nil and S.Accessible(timer) and timer
        and Number(timer.type)==kind and Plain(timer.isFree,"boolean")==false
        and Read(timer.IsShown,timer)==true
end
local function OnNativeNumber(timer)
    if not TimerValid(timer) then return end
    local remaining=Number(timer.time)
    local c=LiveGate()
    if not remaining or not c then I.StopLive();return end
    local digit=math.floor(remaining)
    if digit<=1 then if mode=="live" and liveTimer==timer then FadeOut() end;return end
    if digit>10 then return end
    local names,rosters=NativeRoster(c)
    if not names or not Render(names,rosters,"live") then I.StopLive();return end
    liveTimer=timer
    local now=Number(Read(GetTime))
    if not now then I.StopLive();return end
    -- A bounded cleanup guard, not a second countdown. Native digit callbacks
    -- own the timing; stop immediately on native state change or cancellation.
    deadline=now+remaining+1
    root:SetScript("OnUpdate",function()
        local t=Number(Read(GetTime))
        if not LiveGate() or not TimerValid(liveTimer) or not t or t>deadline then I.StopLive() end
    end)
end
local function Install()
    if not hookedNumbers and type(StartTimer_SetTexNumbers)=="function" and type(hooksecurefunc)=="function" then
        hookedNumbers=pcall(hooksecurefunc,_G,"StartTimer_SetTexNumbers",function(timer)
            if not pcall(OnNativeNumber,timer) then I.StopLive() end
        end)
    end
    if not hookedFree and type(FreeTimerTrackerTimer)=="function" and type(hooksecurefunc)=="function" then
        hookedFree=pcall(hooksecurefunc,_G,"FreeTimerTrackerTimer",function(timer)
            if timer==liveTimer then I.StopLive() end
        end)
    end
end
function I.Preview(teamNames,rosters,digit)
    if not Enabled() or V.IsLive() then I.StopPreview();return end
    if digit<=1 then if mode=="preview" then FadeOut() end;return end
    if digit>10 then I.StopPreview();return end
    if Render(teamNames,rosters,"preview") then simNumber:SetText(tostring(digit)) end
end
local driver=CreateFrame("Frame")
for _,event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD",
    "PVP_MATCH_ACTIVE","PVP_MATCH_COMPLETE","ARENA_MATCH_START","STOP_TIMER_OF_TYPE",
    "PLAYER_REGEN_DISABLED"}) do pcall(driver.RegisterEvent,driver,event) end
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" then Install()
    elseif event=="STOP_TIMER_OF_TYPE" then
        if TimerKind()~=nil and Number(arg)==TimerKind() then I.StopLive() end
    else
        I.Hide()
        if event=="PLAYER_ENTERING_WORLD" then Install() end
    end
end)
Install()
