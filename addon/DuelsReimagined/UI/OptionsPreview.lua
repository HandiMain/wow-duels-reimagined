local _,ns=...
-- Options-only presentation. Never uses the notification queue, live duel
-- timers, player coordinates, gameplay frames or persistence.
local P={};ns.OptionsPreview=P
local S,W,M,C=ns.Settings,ns.Widgets,ns.Motion,ns.Style.color
local Style=ns.Style
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local function Tex(parent,file,w,h,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    t:SetTexture(MEDIA..file);t:SetSize(w,h);t:SetPoint("CENTER")
    return t
end
local function Text(parent,value,size,color,w,h,x,y)
    local t=Style.Text(parent,value,size,color)
    t:SetSize(w,h);t:SetPoint("CENTER",parent,"CENTER",x,y);t:SetJustifyH("CENTER")
    return t
end
local function Scene(parent,w,h)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(w,h);f:EnableMouse(false);return f
end
local function Boundary(parent)
    local f=Scene(parent,330,190)
    local compass=Scene(f,124,124);compass:SetPoint("CENTER",f,"CENTER",-70,0)
    local dial=Tex(compass,"BoundaryDial.tga",124,124)
    local gauge=Tex(compass,"BoundaryGaugeBase.tga",124,124)
    local segments={}
    for i=1,24 do
        local t=Tex(compass,"BoundaryGaugeSegment.tga",124,124)
        t:SetRotation(-(i-.5)*math.pi*2/24);segments[i]=t
    end
    local halo=Tex(compass,"BoundaryHalo.tga",124,124,"OVERLAY")
    local needle=Tex(compass,"BoundaryCompassNeedle.tga",72,72,"OVERLAY")
    needle:ClearAllPoints();needle:SetPoint("CENTER",compass,"CENTER",0,6)
    local spec=Tex(compass,"BoundaryCompassSpec.tga",72,72,"OVERLAY");spec:SetAllPoints(needle)
    local label=Text(compass,"",13,C.pale,116,22,0,-33)
    local caption=Text(f,"",12,C.pale,310,24,0,-78)
    local map=Scene(f,130,130);map:SetPoint("CENTER",f,"CENTER",87,0)
    local ground=Tex(map,"BoundaryDial.tga",130,130,"BACKGROUND");ground:SetAlpha(.35)
    local dots={}
    for i=1,64 do
        local t=map:CreateTexture(nil,"ARTWORK");t:SetColorTexture(1,1,1,1);dots[i]=t
    end
    local marker=Tex(map,"BoundaryNeedle.tga",13,13,"OVERLAY")
    local glow=Tex(f,"BoundaryVignette.tga",330,190,"BACKGROUND")
    function f.Paint(state,p)
        local stage=state=="return" and "inside" or state
        local d=state=="outside" and 88 or state=="near" and 61 or state=="return" and 67 or 26
        local c=ns.DuelBoundaryUI.StateColor(stage)
        local s={stage=stage,distance=d,radius=80,outside=stage=="outside",returned=state=="return",angle=.6}
        local visible,alpha=ns.DuelBoundary.Visible(S.Get("boundaryVisibility"),s)
        compass:SetShown(S.Get("boundaryShowCompass")==true and visible==true)
        compass:SetScale(S.Get("boundaryScale") or 1);compass:SetAlpha((S.Get("boundaryOpacity") or 1)*(alpha or 1))
        needle:SetRotation(.6);spec:SetRotation(.6);needle:SetVertexColor(unpack(c));halo:SetVertexColor(unpack(c))
        for i,t in ipairs(segments) do t:SetShown(i<=math.min(24,math.ceil(d/80*24)));t:SetVertexColor(unpack(c)) end
        local distance=ns.DuelBoundary.DistanceText(s,S.Get("boundaryDistanceUnit"),S.Get("boundaryDistanceMode"),true)
        label:SetText(distance or "")
        caption:SetText(state=="return" and "BACK IN BOUNDS" or stage=="outside" and "RETURN NOW" or stage=="near" and "APPROACHING EDGE" or "INSIDE BOUNDARY")
        caption:SetTextColor(unpack(c))
        map:SetShown(S.Get("boundaryMinimap")==true)
        local rr=42;local cx=-rr*d/80*.8;local size=2.5*(S.Get("boundaryRingThickness") or 1)
        for i,t in ipairs(dots) do
            local a=i*math.pi*2/#dots;local x,y=cx+rr*math.cos(a),rr*math.sin(a)
            t:SetShown(x*x+y*y<60*60);t:SetSize(size,size);t:ClearAllPoints();t:SetPoint("CENTER",map,"CENTER",x,y)
            t:SetColorTexture(c[1],c[2],c[3],S.Get("boundaryRingOpacity") or .8)
        end
        marker:ClearAllPoints();marker:SetPoint("CENTER",map,"CENTER",cx,0)
        glow:SetShown(S.Get("boundaryVignette")==true and stage~="inside");glow:SetVertexColor(c[1],c[2],c[3],(S.Get("boundaryWarningIntensity") or .65)*.6)
        f:SetAlpha(p or 1)
    end
    return f
end
local choices={{key="countdown",label="Countdown"},{key="showdown",label="Showdown"},{key="result",label="Duel Result"},{key="ranked",label="Ranked Confrontation"},{key="notification",label="Notifications"},{key="boundary",label="Boundary Assistant"}}
local states={
    result={{key="won",label="Victory"},{key="lost",label="Defeat"}},
    notification={{key="update",label="Update"},{key="promotion",label="Rank promotion"},{key="achievement",label="Achievement"},{key="warning",label="Warning"}},
    boundary={{key="inside",label="Safe"},{key="near",label="Approaching"},{key="outside",label="Outside"},{key="return",label="Returning"}}
}
function P.Create(parent,onClose)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    Style.Plate(f,"cardBody",{corner=9})
    local heading=Style.Text(f,"Live Preview",20,C.pale);heading:SetPoint("TOPLEFT",f,"TOPLEFT",16,-12)
    local close=Style.Action(f,"×","footer",{plate="dark",fontSize=16,text=C.pale})
    close:SetSize(28,26);close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-9)
    close:SetScript("OnClick",onClose)
    local kind,state="result","won"
    local scenes={}
    local animationKey={}
    local playing=false
    local stepTimer,worldOwned
    local currentScene
    local viewport=CreateFrame("Frame",nil,f);viewport:EnableMouse(false)
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    Style.Skin(viewport,C.window,{corner=8,edge=C.goldDim,shine=0,shade=0})
    local hint=Style.Text(f,"Sample only · no duel activity",11,C.muted)
    hint:SetPoint("BOTTOM",f,"BOTTOM",0,9);hint:SetJustifyH("CENTER")
    local picker,variant,play,edit,world
    local function Stop()
        M.Stop(animationKey);playing=false
        if stepTimer then stepTimer:Cancel();stepTimer=nil end
    end
    local function StopWorld()
        if worldOwned and ns.DuelBoundary.IsPreviewing() then ns.DuelBoundary.TogglePreview() end
        worldOwned=false
    end
    local function CanPlay()
        if not f:IsVisible() or type(InCombatLockdown)~="function" then return false end
        local ok,locked=pcall(InCombatLockdown)
        if not ok or (issecretvalue and issecretvalue(locked)) or locked~=false then return false end
        local s=ns.DuelDetection.GetSnapshot()
        return s and s.state=="idle" and not s.active and not s.challenge
    end
    local function Enabled()
        if kind=="result" then return S.Get("duelResultVisual")
        elseif kind=="notification" then return S.Get("notificationEnabled")
        elseif kind=="boundary" then return S.Get("boundaryEnabled")
        else return S.Get("duelCountdownVisual") end
    end
    local function ActiveScene()
        local key=(kind=="showdown" and "countdown" or kind)
        if not scenes[key] then
            local make=key=="countdown" and ns.DuelCountdown.CreateEmbeddedGlyph or key=="ranked" and ns.DuelCountdown.CreateEmbeddedRanked or key=="result" and ns.DuelResult.CreateEmbedded or key=="notification" and ns.Notifications.CreateEmbedded or Boundary
            scenes[key]=make(viewport)
        end
        for k,scene in pairs(scenes) do scene:SetShown(k==key) end
        local scene=scenes[key]
        local w,h=viewport:GetWidth(),viewport:GetHeight()
        if currentScene~=scene or scene.fitW~=w or scene.fitH~=h then
            scene.fitW,scene.fitH=w,h;currentScene=scene
            scene:SetScale(math.max(.01,math.min(1,(w-12)/scene:GetWidth(),(h-12)/scene:GetHeight())))
            scene:ClearAllPoints();scene:SetPoint("CENTER",viewport,"CENTER")
        end
        return scene
    end
    local function Paint(p)
        if not f:IsVisible() then return end
        local scene=ActiveScene()
        if kind=="countdown" or kind=="showdown" then
            local v=math.min(3.9,(p or 0)*3.9)
            local stage=math.floor(v)
            scene.Paint(kind=="showdown" and "showdown" or S.Get("duelCountdownStyle"),stage>=3 and "FIGHT!" or tostring(3-stage),playing and (v-stage) or .38,kind=="showdown")
        elseif kind=="ranked" then scene.Paint(p or 1)
        else scene.Paint(state,p or 1) end
        scene:SetShown(Enabled()==true)
        hint:SetText(Enabled() and "Sample only · no duel activity" or "Enable this effect to preview it.")
        play:SetEnabled(Enabled()==true and CanPlay())
    end
    function f.Refresh()
        if not f:IsVisible() then return end
        Stop();local showWorld=kind=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true
        if world:IsShown()~=showWorld then world:SetShown(showWorld);f.Layout() end
        Paint()
    end
    function f.Select(k,s)
        Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
        kind=k;state=s or (states[k] and states[k][1].key)
        picker:SetChoices(choices,kind)
        variant:SetShown(states[k]~=nil)
        if states[k] then variant:SetChoices(states[k],state) end
        edit:SetShown(k=="countdown" or k=="showdown" or k=="ranked")
        world:SetShown(k=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true)
        f.Layout();Paint()
    end
    picker=W.ChoiceRow(f,"Preview","Choose an effect to inspect.",function(v)f.Select(v)end,nil,false)
    variant=W.ChoiceRow(f,"State","Choose a sample state.",function(v)f.Select(kind,v)end,nil,false)
    local palette={plate="dark",fontSize=13,text=C.pale}
    play=Style.Action(f,"Play preview","footer",palette)
    play:SetScript("OnClick",function()
        if not CanPlay() or not Enabled() then return end
        Stop();playing=true
        if kind=="notification" and ns.CountdownAudio then ns.CountdownAudio.PreviewCue("notification",state) end
        local duration=(kind=="countdown" or kind=="showdown") and 3.9 or .7
        if S.Get("reduceMotion") and duration>1 and C_Timer and C_Timer.NewTimer then
            local step=0
            local function Next()
                if not CanPlay() then Stop();return end
                if step>3 then Stop();Paint();return end
                Paint((step+.2)/3.9);step=step+1
                stepTimer=C_Timer.NewTimer(1,Next)
            end
            Next();return
        end
        local started=GetTime()
        M.Value(animationKey,0,1,duration,function(_,v)
            if not CanPlay() then Stop();return end
            local p=v==1 and 1 or math.min(1,math.max(0,(GetTime()-started)/duration))
            Paint(S.Get("reduceMotion") and duration<1 and 1 or p)
            if v>=1 then playing=false;Paint() end
        end)
    end)
    edit=Style.Action(f,"Edit layout","footer",palette)
    edit:SetScript("OnClick",function()if CanPlay() then Stop();ns.EditMode.Open("countdown")end end)
    world=Style.Action(f,"Position compass","footer",palette)
    world:SetScript("OnClick",function()
        if CanPlay() and ns.DuelBoundary then
            local ok,why=ns.DuelBoundary.TogglePreview()
            worldOwned=ok and ns.DuelBoundary.IsPreviewing() or false
            if not ok and ns.Feedback then ns.Feedback.Toast(why,world)end
        end
    end)
    function f.Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=1 or h<=1 then return end
        local y=45
        for _,r in ipairs({picker,variant}) do
            if r:IsShown() then
                r:ClearAllPoints();r:SetPoint("TOPLEFT",f,"TOPLEFT",14,-y);r:SetWidth(w-28);r:LayoutForWidth(w-28,true,true)
                y=y+r:GetHeight()+3
            end
        end
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y)
        viewport:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12,66)
        local extra=edit:IsShown() and edit or world:IsShown() and world
        play:ClearAllPoints();play:SetHeight(28);play:SetWidth(math.min(135,(w-36)/2))
        if extra then
            play:SetPoint("BOTTOMRIGHT",f,"BOTTOM", -4,29)
            extra:ClearAllPoints();extra:SetSize(math.min(150,(w-36)/2),28);extra:SetPoint("BOTTOMLEFT",f,"BOTTOM",4,29)
        else play:SetPoint("BOTTOM",f,"BOTTOM",0,29) end
        if f:IsVisible() then Paint() end
    end
    picker:SetChoices(choices,kind);variant:SetChoices(states.result,state)
    edit:Hide();world:Hide()
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end end)
    f:SetScript("OnShow",function()f.Layout();f.Refresh()end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent",function()Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end end)
    return f
end
