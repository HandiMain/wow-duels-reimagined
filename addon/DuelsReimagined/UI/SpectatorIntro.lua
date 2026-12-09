local _,ns=...
-- SP12: presentation only. The native countdown owns timing and numbers.
local V=ns.SpectatorBroadcast
if not V then return end
local I={};ns.SpectatorIntro=I
local S,Style,C=ns.RuntimeSafety,ns.Style,ns.Style.color
local root,canvas,panels,caption,heading,simNumber,simLabel,center,halo,scene
local mode,liveTimer,deadline,fade,hookedNumbers,hookedFree,lastDigit
local ambientKey,pulseKey={},{}
local function Clamp(v) return math.max(0,math.min(1,v)) end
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
local function Label(parent,size,color,role)
    local f=Style.Text(parent,"",size,color or C.text,true,role)
    f:SetJustifyH("CENTER")
    return f
end
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorIntroMetalwork.png"
local hiddenRows={}
local function Texture(parent,layer)
    return parent:CreateTexture(nil,layer or "ARTWORK")
end
-- Source-coordinate atlas extracted from the approved 1672x941 stage.
-- The scene contains reconstructed environment only, never player data.
local SCENE="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorIntroScene.png"
local PARTS={
    banner1={8,8,606,161},banner2={640,8,608,161},
    plate1={8,190,136,118},plate2={160,190,136,118},
    pedestal1={8,330,124,30},pedestal2={160,330,126,30},
    vs={330,190,188,213},ring={550,190,210,204},
    rule={8,400,374,23},glow={800,190,256,128},
}
local function Part(parent,key,layer)
    local t=Texture(parent,layer or "ARTWORK")
    t:SetTexture(ART)
    local p=assert(PARTS[key])
    t:SetTexCoord(p[1]/2048,(p[1]+p[3])/2048,p[2]/1024,(p[2]+p[4])/1024)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(t) end
    return t
end
local function Glow(parent,layer) return Part(parent,"glow",layer or "BACKGROUND") end
local function Place(part,parent,w,h,x,y)
    part:SetSize(w,h)
    part:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    return part
end
local GOLD={1,.84,.49,1}
-- Do not hide pooled native frames: their visibility drives events. Mask
-- only their alpha, restoring the exact saved value before pool release.
function I.RestoreRows(owner)
    if owner and mode~=owner then return end
    for row,alpha in pairs(hiddenRows) do pcall(row.SetAlpha,row,alpha) end
    hiddenRows={}
end
function I.MaskRows(teams,owner)
    if mode~=owner or not root or not root:IsShown() then return end
    local current={}
    for side=1,2 do
        for _,row in ipairs(teams[side] or {}) do
            current[row]=true
            if hiddenRows[row]==nil then hiddenRows[row]=Number(Read(row.GetAlpha,row)) end
            if hiddenRows[row]~=nil then pcall(row.SetAlpha,row,0) end
        end
    end
    -- A roster may change without a native ClearUnitFrames event.
    for row,alpha in pairs(hiddenRows) do
        if not current[row] then pcall(row.SetAlpha,row,alpha);hiddenRows[row]=nil end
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
    if not id or id<=0 then
        -- Legacy model widgets may expose a path rather than a file ID.
        local path=Plain(Read(row.model.GetModel,row.model),"string")
        if ns.Client.IsRetail() or not path or path=="" then return end
    end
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
local function HasIcon(player)
    return player.atlas~=nil or (player.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[player.class]~=nil)
end
local function SetClassIcon(texture,player)
    texture:SetTexture(nil);texture:SetTexCoord(0,1,0,1)
    if player.atlas and texture.SetAtlas then pcall(texture.SetAtlas,texture,player.atlas)
    elseif HasIcon(player) then
        texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        texture:SetTexCoord(unpack(CLASS_ICON_TCOORDS[player.class]))
    end
end
local function LoadModel(row,player,side)
    local unit=Plain(player.unit,"string")
    local guid=CanModel(unit)
    local identity=guid and guid..":"..player.name
    if identity and row.identity==identity and row.unit==unit then
        row.icon:SetShown(not row.ready and not not HasIcon(player))
        return
    end
    ClearModel(row)
    row.icon:SetShown(not not HasIcon(player))
    if not identity then return end
    if not row.model then
        local ok,model=pcall(CreateFrame,"PlayerModel",nil,row)
        if not ok or not model then return end
        row.model=model
        model:EnableMouse(false);model:SetSize(144,278)
        -- Bring the actual render down onto the pedestal rather than
        -- leaving a conspicuous gap between the model and its name.
        model:SetPoint("BOTTOM",row,"BOTTOM",0,97)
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
        pcall(model.SetCamDistanceScale,model,.92)
        pcall(model.SetFacing,model,side==1 and .18 or -.18)
        if model.SetPosition then pcall(model.SetPosition,model,0,0,0) end
        ModelReady(row)
    end)
    if not ok then ClearModel(row);row.icon:SetShown(not not HasIcon(player)) end
end
local function PlaceTeam(p,side)
    p:ClearAllPoints()
    p:SetPoint("CENTER",canvas,"CENTER",p.baseX+(p.slide or 0),-44)
end
local function PlaceRow(row)
    local scale=row.pop or 1
    row:SetScale(scale)
    row:ClearAllPoints()
    row:SetPoint("BOTTOM",row.stage,"BOTTOM",row.x/scale,(row.lift or 0)/scale)
end
local function Build()
    root=CreateFrame("Frame",nil,UIParent);root:SetAllPoints(UIParent)
    root:SetFrameStrata("HIGH");root:EnableMouse(false);root:Hide()
    local shade=Texture(root,"BACKGROUND")
    shade:SetAllPoints(root)
    shade:SetColorTexture(.008,.010,.016,.60)
    scene=Texture(root,"ARTWORK")
    scene:SetAllPoints(root)
    scene:SetTexture(SCENE)
    scene:SetTexCoord(0,1672/2048,0,941/1024)
    scene:SetAlpha(.94)
    canvas=CreateFrame("Frame",nil,root);canvas:SetSize(1648,928)
    canvas:SetPoint("CENTER",root,"CENTER");canvas:EnableMouse(false)
    panels={}
    for side=1,2 do
        local p=CreateFrame("Frame",nil,canvas);p:SetSize(640,504);p:EnableMouse(false)
        local blue=side==1
        local r,g,b=blue and .20 or 1,blue and .53 or .21,blue and 1 or .09
        -- Banner, plinth and socket are the actual separate source crops.
        -- No background pixels containing the example roster are used.
        local banner=Part(p,"banner"..side)
        banner:SetSize(blue and 598 or 600,159)
        banner:SetPoint("TOP",p,"TOP",blue and 8 or -21,0)
        p.title=Label(p,35,GOLD,"display")
        p.title:SetPoint("TOP",p,"TOP",blue and 8 or -21,-70)
        Style.ConstrainText(p.title,360,40,12,false)
        p.light=Glow(p);p.light:SetSize(630,232)
        p.light:SetPoint("BOTTOM",p,"BOTTOM",0,110)
        p.light:SetVertexColor(r,g,b,.25)
        p.rows={}
        for k=1,5 do
            local row=CreateFrame("Frame",nil,p);row:SetSize(134,345)
            row.stage,row.x=p,(k-3)*127;PlaceRow(row)
            row:SetFrameLevel(p:GetFrameLevel()+4)
            local glow=Glow(row)
            glow:SetSize(132,208);glow:SetPoint("BOTTOM",row,"BOTTOM",0,133)
            glow:SetVertexColor(r,g,b,.20)
            row.icon=Texture(row);row.icon:SetSize(82,82);row.icon:SetPoint("CENTER",row,"CENTER",0,34)
            local bezel=CreateFrame("Frame",nil,row);bezel:SetSize(134,140)
            bezel:SetPoint("BOTTOM",row,"BOTTOM",0,0)
            bezel:SetFrameLevel(row:GetFrameLevel()+15)
            local plate=Part(bezel,"plate"..side,"BACKGROUND")
            plate:SetSize(134,116);plate:SetPoint("BOTTOM",bezel,"BOTTOM",0,0)
            local pedestal=Part(bezel,"pedestal"..side,"ARTWORK")
            pedestal:SetSize(122,30);pedestal:SetPoint("TOP",bezel,"TOP",0,0)
            row.name=Label(bezel,22,GOLD,"display")
            row.name:SetPoint("TOP",bezel,"TOP",0,-36)
            Style.ConstrainText(row.name,126,30,10,false)
            row.spec=Texture(bezel,"OVERLAY");row.spec:SetSize(38,37)
            row.spec:SetPoint("BOTTOM",bezel,"BOTTOM",0,29)
            row.class=Texture(bezel,"OVERLAY");row.class:SetSize(38,37)
            row.class:SetPoint("BOTTOM",bezel,"BOTTOM",0,29)
            p.rows[k]=row
        end
        panels[side]=p
    end
    heading=Label(canvas,54,GOLD,"display");heading:SetText(Tr("War Games"))
    heading:SetPoint("TOP",canvas,"TOP",0,-201)
    Style.ConstrainText(heading,700,62,20,false)
    caption=Label(canvas,23,GOLD,"display");caption:SetText(Tr("Match introduction"))
    caption:SetPoint("TOP",canvas,"TOP",0,-264)
    Style.ConstrainText(caption,520,30,12,false)
    local rule=Part(canvas,"rule")
    Place(rule,canvas,368,23,642,290)
    local vs=Part(canvas,"vs")
    Place(vs,canvas,186,210,734,529)
    center=CreateFrame("Frame",nil,canvas);center:SetSize(207,201)
    center:SetPoint("CENTER",canvas,"CENTER",2,3);center:EnableMouse(false)
    local ring=Part(center,"ring","BACKGROUND");ring:SetAllPoints(center)
    halo=Glow(center,"ARTWORK");halo:SetSize(176,164);halo:SetPoint("CENTER")
    halo:SetVertexColor(.86,.59,.22,.48);halo:SetAlpha(.35)
    simNumber=Label(center,96,GOLD,"display");simNumber:SetPoint("CENTER")
    simLabel=Label(canvas,10,C.muted);simLabel:SetText(Tr("SOLO PREVIEW - SIMULATED"))
    simLabel:SetPoint("BOTTOM",canvas,"BOTTOM",0,14)
    root:HookScript("OnSizeChanged",function() if mode then I.Relayout() end end)
end
function I.Relayout()
    if not root or not mode then return end
    local w,h=Number(root:GetWidth()),Number(root:GetHeight())
    if not w or not h or w<=0 or h<=0 then return end
    local scale=math.min(w/1648,h/928)
    if scale<.35 then I.Hide();return end
    canvas:SetScale(scale)
    canvas:SetSize(1648,928)
    -- Full-screen scene without stretching: trim only excess aspect ratio.
    local u,v=1672/2048,941/1024
    local view,source=w/h,1672/941
    if view>source then
        local trim=(1-source/view)*v/2
        scene:SetTexCoord(0,u,trim,v-trim)
    else
        local trim=(1-view/source)*u/2
        scene:SetTexCoord(trim,u-trim,0,v)
    end
    for side,p in ipairs(panels) do
        p.baseX=side==1 and -425 or 437;PlaceTeam(p,side)
    end
end
function I.Hide()
    mode,liveTimer,deadline,fade,lastDigit=nil,nil,nil,nil,nil
    I.RestoreRows()
    if root then
        if ns.Motion then
            ns.Motion.Stop(root,1);ns.Motion.Stop(ambientKey);ns.Motion.Stop(pulseKey)
        end
        root:SetScript("OnUpdate",nil);root:Hide()
        for _,p in ipairs(panels or {}) do
            p.slide=0
            for _,row in ipairs(p.rows) do
                row.pop,row.lift,row.reveal=1,0,1
                ClearModel(row)
            end
        end
    end
end
function I.StopLive() if mode=="live" then I.Hide() end end
function I.StopPreview() if mode=="preview" then I.Hide() end end
function I.IsActive() return mode~=nil and root and root:IsShown() end
function I.GetDiagnosticResources()
    local models,active,masked=0,0,0
    for _,p in ipairs(panels or {}) do for _,row in ipairs(p.rows) do
        if row.model then models=models+1 end
        if row.identity then active=active+1 end
    end end
    for _ in pairs(hiddenRows) do masked=masked+1 end
    return {models=models,activeModels=active,maskedRows=masked,active=mode~=nil,
        driver=root and root:GetScript("OnUpdate")~=nil or false}
end
local function Entrance(v)
    if not mode or fade then return end
    root:SetAlpha(Clamp(v*2.6))
    local arrive=Clamp(v*1.6)
    for side,p in ipairs(panels) do
        p.slide=(side==1 and -1 or 1)*72*(1-arrive)
        PlaceTeam(p,side)
        for i,row in ipairs(p.rows) do
            local a=Clamp((v-.10-(i-1)*.075-(side-1)*.045)/.43)
            row.reveal,row.pop,row.lift=a,.95+.05*a,-12*(1-a)
            PlaceRow(row);row:SetAlpha(a);ModelAlpha(row)
        end
    end
end
local function Ambient(_,phase)
    if not mode or fade then return end
    local glow=.65+.22*math.sin(phase*math.pi*2)
    for _,p in ipairs(panels) do p.light:SetAlpha(glow) end
end
local function Pulse(digit)
    if lastDigit==digit or not mode or fade then return end
    lastDigit=digit
    local function Paint(_,v)
        if not mode or fade then return end
        local punch=1-v
        halo:SetAlpha(.28+.52*punch)
        -- Only our simulated number is scaled. The real Blizzard
        -- digits already have their own animation and stay untouched.
        center:SetScale(1+.055*punch)
    end
    if ns.Motion then ns.Motion.Value(pulseKey,0,1,.30,Paint) else Paint(nil,1) end
end
local function FadeOut()
    if not mode or fade then return end
    fade=true
    local alpha=root:GetAlpha()
    local starts={panels[1].slide or 0,panels[2].slide or 0}
    if ns.Motion then
        ns.Motion.Stop(ambientKey);ns.Motion.Stop(pulseKey)
        ns.Motion.Value(root,0,1,.24,function(_,v)
            root:SetAlpha(alpha*(1-v))
            for side,p in ipairs(panels) do
                p.slide=starts[side]+(side==1 and -1 or 1)*52*v
                PlaceTeam(p,side)
                for _,row in ipairs(p.rows) do ModelAlpha(row) end
            end
            if v>=1 then I.Hide() end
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
        p.light:SetWidth(math.max(180,n*127))
        for i,row in ipairs(p.rows) do
            local player=rosters[side][i]
            row:SetShown(player~=nil)
            if player then
                row.x=(i-(n+1)/2)*127;PlaceRow(row)
                row.name:SetText(player.name)
                SetClassIcon(row.icon,player);SetClassIcon(row.class,player)
                row.class:SetShown(not player.spec and not not HasIcon(player))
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
        if ns.Motion then
            ns.Motion.Stop(root,0);Entrance(0)
            ns.Motion.Value(root,0,1,1.05,function(_,v)Entrance(v)end)
            ns.Motion.Loop(ambientKey,4,Ambient)
        else Entrance(1);Ambient(nil,.35) end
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
local function CheckLiveDeadline()
    local t=Number(Read(GetTime))
    if not LiveGate() or not TimerValid(liveTimer) or not t or t>deadline then I.StopLive() end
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
    Pulse(digit)
    liveTimer=timer
    local now=Number(Read(GetTime))
    if not now then I.StopLive();return end
    -- A bounded cleanup guard, not a second countdown. Native digit callbacks
    -- own the timing; stop immediately on native state change or cancellation.
    deadline=now+remaining+1
    if root:GetScript("OnUpdate")~=CheckLiveDeadline then
        root:SetScript("OnUpdate",CheckLiveDeadline)
    end
end
local function Install()
    if not ns.Client.IsRetail() then return end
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
    if Render(teamNames,rosters,"preview") then
        simNumber:SetText(tostring(digit));Pulse(digit)
    end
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
