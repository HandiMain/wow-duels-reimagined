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
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorIntroMetalwork.png"
local hiddenRows={}
local function Texture(parent,layer)
    return parent:CreateTexture(nil,layer or "ARTWORK")
end
local function Art(parent,side,kind)
    local t=Texture(parent,"BACKGROUND")
    t:SetTexture(ART)
    local x=side==1 and 0 or (kind=="banner" and 512 or 160)
    if kind=="banner" then
        t:SetTexCoord(x/1024,(x+512)/1024,0,105/256)
    else
        t:SetTexCoord(x/1024,(x+154)/1024,120/256,245/256)
    end
    return t
end
-- Do not hide pooled native frames: their visibility drives events. Mask
-- only their alpha, restoring the exact saved value before pool release.
function I.RestoreRows(owner)
    if owner and mode~=owner then return end
    for row,alpha in pairs(hiddenRows) do pcall(row.SetAlpha,row,alpha) end
    hiddenRows={}
end
function I.MaskRows(teams,owner)
    if mode~=owner or not root or not root:IsShown() then return end
    for side=1,2 do
        for _,row in ipairs(teams[side] or {}) do
            if hiddenRows[row]==nil then hiddenRows[row]=Number(Read(row.GetAlpha,row)) end
            if hiddenRows[row]~=nil then pcall(row.SetAlpha,row,0) end
        end
    end
end
local function ModelAlpha(row)
    if row.model then row.model:SetAlpha(row.ready and root:GetAlpha()*(row.reveal or 1) or 0) end
end
local function ClearModel(row)
    row.identity,row.unit,row.guid,row.ready=nil,nil,nil,nil
    if row.model then
        row.model:SetAlpha(0)
        row.model:Hide()
        pcall(row.model.ClearModel,row.model)
    end
end
local function ModelReady(row)
    if not mode or not row.identity or not row.unit or not row.model then return end
    -- A late model callback must not reveal a different or recycled unit.
    if Read(UnitGUID,row.unit)~=row.guid then return end
    local id=Number(Read(row.model.GetModelFileID,row.model))
    if not id or id<=0 then return end
    row.ready=true
    row.icon:Hide()
    ModelAlpha(row)
end
local function CanModel(unit)
    if not unit or Read(UnitExists,unit)~=true or Read(UnitIsVisible,unit)~=true then return end
    if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret
        and Read(C_Secrets.ShouldUnitIdentityBeSecret,unit)~=false then return end
    return Plain(Read(UnitGUID,unit),"string")
end
local function LoadModel(row,player,side)
    local unit=Plain(player.unit,"string")
    local guid=CanModel(unit)
    local identity=guid and guid..":"..player.name
    if identity and row.identity==identity then
        row.icon:SetShown(not row.ready and player.atlas~=nil)
        return
    end
    ClearModel(row)
    row.icon:SetShown(player.atlas~=nil)
    if not identity then return end
    if not row.model then
        local ok,model=pcall(CreateFrame,"PlayerModel",nil,row)
        if not ok or not model then return end
        row.model=model
        model:EnableMouse(false);model:SetSize(118,232)
        model:SetPoint("BOTTOM",row,"BOTTOM",0,82)
        model:SetScript("OnModelLoaded",function() pcall(ModelReady,row) end)
    end
    local model=row.model
    row.identity,row.unit,row.guid=identity,unit,guid
    local ok=pcall(function()
        model:SetAlpha(0);model:Show()
        model:ClearModel();model:SetUnit(unit)
        -- Camera options vary across model widgets; a failed cosmetic
        -- adjustment must not discard an otherwise valid native model.
        if model.SetCamera then pcall(model.SetCamera,model,0) end
        pcall(model.SetPortraitZoom,model,0)
        pcall(model.SetCamDistanceScale,model,1.02)
        pcall(model.SetFacing,model,side==1 and .18 or -.18)
        if model.SetPosition then pcall(model.SetPosition,model,0,0,0) end
        ModelReady(row)
    end)
    if not ok then ClearModel(row);row.icon:SetShown(player.atlas~=nil) end
end
local function Build()
    root=CreateFrame("Frame",nil,UIParent);root:SetAllPoints(UIParent)
    root:SetFrameStrata("HIGH");root:EnableMouse(false);root:Hide()
    -- Shade below the original scoreboard only. No fixed background image.
    local shade=Texture(root,"BACKGROUND")
    shade:SetPoint("TOPLEFT",root,"TOPLEFT",0,-180)
    shade:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",0,0)
    shade:SetColorTexture(.008,.012,.02,.78)
    canvas=CreateFrame("Frame",nil,root);canvas:SetSize(1440,450)
    canvas:SetPoint("CENTER",root,"CENTER");canvas:EnableMouse(false)
    panels={}
    for side=1,2 do
        local p=CreateFrame("Frame",nil,canvas);p:SetSize(600,384);p:EnableMouse(false)
        local banner=Art(p,side,"banner");banner:SetSize(575,118)
        banner:SetPoint("TOP",p,"TOP",0,14)
        p.title=Label(p,27,C.pale);p.title:SetPoint("TOP",p,"TOP",0,-37)
        Style.ConstrainText(p.title,330,38,12,false)
        p.rows={}
        for i=1,5 do
            local row=CreateFrame("Frame",nil,p);row:SetSize(116,315)
            row:SetPoint("BOTTOM",p,"BOTTOM",(i-3)*116,0)
            local glow=Texture(row,"BACKGROUND")
            glow:SetSize(114,205);glow:SetPoint("BOTTOM",row,"BOTTOM",0,90)
            if side==1 then glow:SetColorTexture(.04,.19,.40,.25)
            else glow:SetColorTexture(.40,.065,.025,.25) end
            if glow.SetGradient and CreateColor then
                local c=side==1 and {.03,.25,.6} or {.7,.055,.02}
                glow:SetGradient("VERTICAL",CreateColor(c[1],c[2],c[3],.38),CreateColor(c[1],c[2],c[3],0))
            end
            -- Class artwork remains visible until a genuine unit model loads.
            row.icon=Texture(row);row.icon:SetSize(86,86);row.icon:SetPoint("CENTER",row,"CENTER",0,33)
            local bezel=CreateFrame("Frame",nil,row);bezel:SetSize(116,94)
            bezel:SetPoint("BOTTOM",row,"BOTTOM",0,0)
            bezel:SetFrameLevel(row:GetFrameLevel()+15)
            local plate=Art(bezel,side,"plate");plate:SetAllPoints(bezel)
            row.name=Label(bezel,17,C.pale);row.name:SetPoint("TOP",bezel,"TOP",0,-17)
            Style.ConstrainText(row.name,112,29,9,false)
            row.spec=Texture(bezel);row.spec:SetSize(34,34);row.spec:SetPoint("BOTTOM",bezel,"BOTTOM",0,12)
            row.class=Texture(bezel);row.class:SetSize(32,32);row.class:SetPoint("BOTTOM",bezel,"BOTTOM",0,12)
            p.rows[i]=row
        end
        panels[side]=p
    end
    caption=Label(canvas,25,C.pale);caption:SetText(Tr("Match introduction"))
    local vs=Label(canvas,42,C.pale);vs:SetText("VS");vs:SetPoint("CENTER",canvas,"CENTER",0,-102)
    simNumber=Label(canvas,72,C.pale)
    simLabel=Label(canvas,10,C.muted);simLabel:SetText(Tr("SOLO PREVIEW - SIMULATED"))
    root:HookScript("OnSizeChanged",function() if mode then I.Relayout() end end)
end
function I.Relayout()
    if not root or not mode then return end
    local w,h=Number(root:GetWidth()),Number(root:GetHeight())
    if not w or not h then return end
    local gap=math.min(240,w*.20)
    local scale=math.min(1.15,(w*.97-gap)/1200,h*.66/450)
    if scale<.35 then I.Hide();return end
    canvas:SetScale(scale)
    canvas:SetSize(1200+gap/scale,450)
    for side,p in ipairs(panels) do
        p:ClearAllPoints()
        p:SetPoint("CENTER",canvas,"CENTER",(side==1 and -1 or 1)*(300+gap/(2*scale)),-36)
    end
    caption:ClearAllPoints();caption:SetPoint("TOP",canvas,"TOP",0,24)
    simNumber:ClearAllPoints();simNumber:SetPoint("CENTER",canvas,"CENTER",0,0)
    simLabel:ClearAllPoints();simLabel:SetPoint("BOTTOM",canvas,"BOTTOM",0,-14)
end
function I.Hide()
    mode,liveTimer,deadline,fade=nil,nil,nil,nil
    I.RestoreRows()
    if root then
        if ns.Motion then ns.Motion.Stop(root,1) end
        root:SetScript("OnUpdate",nil);root:Hide()
        for _,p in ipairs(panels) do for _,row in ipairs(p.rows) do ClearModel(row) end end
    end
end
function I.StopLive() if mode=="live" then I.Hide() end end
function I.StopPreview() if mode=="preview" then I.Hide() end end
function I.IsActive() return mode~=nil and root and root:IsShown() end
local function SetOpacity(v,stagger)
    root:SetAlpha(v)
    for side,p in ipairs(panels) do
        for i,row in ipairs(p.rows) do
            local a=stagger and math.max(0,math.min(1,v*2-(side-1)*.32-(i-1)*.10)) or 1
            row.reveal=a;row:SetAlpha(a);ModelAlpha(row)
        end
    end
end
local function FadeOut()
    if not mode or fade then return end
    fade=true
    if ns.Motion then
        ns.Motion.Value(root,root:GetAlpha(),0,.16,function(_,v)
            SetOpacity(v,false)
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
    if entering then root:SetAlpha(0) end
    root:Show()
    for side,p in ipairs(panels) do
        p.title:SetText(teamNames[side] or "")
        local n=#rosters[side]
        for i,row in ipairs(p.rows) do
            local player=rosters[side][i]
            row:SetShown(player~=nil)
            if player then
                row:ClearAllPoints();row:SetPoint("BOTTOM",p,"BOTTOM",(i-(n+1)/2)*116,0)
                row.name:SetText(player.name)
                if player.atlas then row.icon:SetAtlas(player.atlas);row.class:SetAtlas(player.atlas) end
                row.class:SetShown(not player.spec and player.atlas~=nil)
                row.spec:SetShown(player.spec~=nil)
                if player.spec then row.spec:SetTexture(player.spec) end
                LoadModel(row,player,side)
            else ClearModel(row) end
        end
    end
    simNumber:SetShown(mode=="preview");simLabel:SetShown(mode=="preview")
    I.Relayout()
    if not mode then return false end
    root:Show()
    if entering then
        if ns.Motion then ns.Motion.Stop(root,0);ns.Motion.Value(root,0,1,.65,function(_,v)SetOpacity(v,true)end)
        else SetOpacity(1,false) end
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
                    rosters[side][#rosters[side]+1]={name=name,atlas=atlas,spec=SpecIcon(row.playerData),unit=Plain(row.unitToken,"string")}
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
    I.MaskRows(c.unitFrames,"live")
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
