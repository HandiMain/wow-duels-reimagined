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
    Style.Fill(f,{.022,.023,.024,1})
    Style.Plate(f,"studioShell",{corner=14,center=false})
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",f,"TOPLEFT",4,-4);header:SetPoint("TOPRIGHT",f,"TOPRIGHT",-4,-4);header:SetHeight(58)
    Style.LitBand(header,{.060,.024,.016,1},{brightness=.14,light={.62,.26,.09,1},edge=C.goldDim})
    local drape=header:CreateTexture(nil,"ARTWORK",nil,0);drape:SetTexture(MEDIA.."StudioFabric.png")
    drape:SetPoint("TOPRIGHT",header,"TOPRIGHT",-1,0);drape:SetSize(212,58)
    local crest=Style.StudioGlyph(header,0,39)
    crest:SetPoint("LEFT",header,"LEFT",8,0)
    local heading=Style.Text(header,"Customization Studio",22,C.pale);heading:SetPoint("TOPLEFT",header,"TOPLEFT",50,-5);heading:SetPoint("TOPRIGHT",header,"TOPRIGHT",-40,-5);heading:SetHeight(25);heading:SetWordWrap(false)
    local subtitle=Style.Text(header,"Customize visuals and sounds together.",12,C.text)
    subtitle:SetPoint("TOPLEFT",header,"TOPLEFT",53,-33);subtitle:SetPoint("TOPRIGHT",header,"TOPRIGHT",-40,-33);subtitle:SetHeight(18);subtitle:SetWordWrap(false)
    local close=Style.StudioAction(f,"×",nil,false)
    close:SetSize(26,26);close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-9)
    close:SetFrameLevel(header:GetFrameLevel()+3)
    close:SetScript("OnClick",onClose)
    local kind,state="result","won"
    local scenes={}
    local animationKey={}
    local playing=false
    local stepTimer,worldOwned
    local currentScene
    local syncSounds=true
    local lastCue
    local editor=CreateFrame("ScrollFrame",nil,f)
    editor:EnableMouseWheel(true)
    local editorBody=CreateFrame("Frame",nil,editor);editorBody:SetSize(400,1)
    editor:SetScrollChild(editorBody)
    local bar=W.ScrollBar(editor,function()return editor:GetHeight(),editorBody:GetHeight(),editor:GetVerticalScroll()end,function(v)editor:SetVerticalScroll(v)end,{})
    local function ClampEditor()
        local limit=math.max(0,editorBody:GetHeight()-editor:GetHeight())
        editor:SetVerticalScroll(math.max(0,math.min(limit,editor:GetVerticalScroll())));bar:Refresh()
    end
    editor:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    editor:SetScript("OnMouseWheel",function(_,delta)editor:SetVerticalScroll(editor:GetVerticalScroll()-delta*48);ClampEditor();W.CloseChoices()end)
    f.editorBody,f.editorScroll,f.editorBar=editorBody,editor,bar
    function f.GetEffect()return kind,state end
    function f.RefreshEditor(reset)
        if f.OnEditorLayout then f.OnEditorLayout(kind,state,editorBody:GetWidth()) end
        if editor.UpdateScrollChildRect then editor:UpdateScrollChildRect()end
        if reset then editor:SetVerticalScroll(0)end
        ClampEditor()
    end
    local viewport=CreateFrame("Frame",nil,f);viewport:EnableMouse(false)
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    Style.Skin(viewport,{.012,.011,.010,1},{corner=8,edge=C.goldDim,shine=0,shade=0})
    local hint=Style.Text(f,"Sample only · no duel activity",11,C.muted)
    hint:SetPoint("BOTTOM",f,"BOTTOM",0,9);hint:SetJustifyH("CENTER")
    local picker,variant,play,edit,world
    local winButton,loseButton
    local function Stop()
        M.Stop(animationKey);playing=false;lastCue=nil
        if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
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
        elseif kind=="showdown" then return S.Get("duelCountdownVisual") and S.Get("showdownCountdown")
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
            if playing and syncSounds and lastCue~=stage then
                lastCue=stage
                if stage==3 then ns.CountdownAudio.PreviewCue("fight") else ns.CountdownAudio.PreviewCue("countdown",3-stage) end
            end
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
        Paint();f.RefreshEditor(false)
    end
    function f.Select(k,s)
        Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
        kind=k;state=s or (states[k] and states[k][1].key)
        picker:SetChoices(choices,kind)
        variant:SetShown(states[k]~=nil and k~="result")
        winButton:SetShown(k=="result");loseButton:SetShown(k=="result")
        winButton:SetAlpha(1);loseButton:SetAlpha(1)
        winButton.plate:SetStyle(state=="won" and "studioSelected" or "studioControl")
        loseButton.plate:SetStyle(state=="lost" and "studioSelected" or "studioControl")
        winButton.selection:SetAlpha(state=="won" and .12 or 0);loseButton.selection:SetAlpha(state=="lost" and .12 or 0)
        if states[k] then variant:SetChoices(states[k],state) end
        edit:SetShown(k=="countdown" or k=="showdown" or k=="ranked")
        world:SetShown(k=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true)
        f.Layout();Paint();f.RefreshEditor(true)
    end
    picker=W.ChoiceRow(f,"Effect","Choose an effect to inspect.",function(v)f.Select(v)end,nil,false)
    variant=W.ChoiceRow(f,"State","Choose a sample state.",function(v)f.Select(kind,v)end,nil,false)
    for _,r in ipairs({picker,variant}) do r.optionsDense=true;Style.ResizeText(r.name,14);r:UseStudioChrome() end
    play=Style.StudioAction(f,"Play preview",7,true)
    winButton=Style.StudioAction(f,"Victory",nil,false)
    loseButton=Style.StudioAction(f,"Defeat",nil,false)
    winButton:SetScript("OnClick",function()f.Select("result","won")end)
    loseButton:SetScript("OnClick",function()f.Select("result","lost")end)
    winButton.selection=Style.FeedbackOverlay(winButton,{corner=8,inset=2,fill=C.gold,edge=C.gold,shine=.45,rim=.9})
    loseButton.selection=Style.FeedbackOverlay(loseButton,{corner=8,inset=2,fill=C.gold,edge=C.gold,shine=.45,rim=.9})
    winButton.plate:SetStyle("studioSelected");winButton.selection:SetAlpha(.12);loseButton:SetAlpha(1)
    local sync=Style.Action(f,"Sync sounds","footer",{plate="browseCard",fontSize=13,text=C.pale,labelLeft=31,labelRight=7})
    sync.plate:SetAlpha(0)
    local checkBox=CreateFrame("Frame",nil,sync);checkBox:SetSize(17,17);checkBox:SetPoint("LEFT",sync,"LEFT",12,0);checkBox:EnableMouse(false)
    Style.Plate(checkBox,"studioControl",{corner=4,layer="BACKGROUND"})
    sync.studioGlyph=Style.StudioGlyph(checkBox,9,16)
    sync.studioGlyph:SetPoint("CENTER",checkBox,"CENTER")
    sync:SetScript("OnClick",function()
        Stop();syncSounds=not syncSounds
        sync.studioGlyph:SetShown(syncSounds)
    end)
    play:SetScript("OnClick",function()
        if not CanPlay() or not Enabled() then return end
        Stop();playing=true
        if syncSounds and ns.CountdownAudio then
            if kind=="notification" then ns.CountdownAudio.PreviewCue("notification",state)
            elseif kind=="result" then ns.CountdownAudio.PreviewCue(state=="lost" and "defeat" or "victory")
            elseif kind=="boundary" and state=="outside" then ns.CountdownAudio.PreviewCue("boundary")
            elseif kind=="ranked" then ns.CountdownAudio.PreviewCue("countdown",3) end
        end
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
        if duration>1 then Paint(0) end
        M.Value(animationKey,0,1,duration,function(_,v)
            if not CanPlay() then Stop();return end
            local p=v==1 and 1 or math.min(1,math.max(0,(GetTime()-started)/duration))
            Paint(S.Get("reduceMotion") and duration<1 and 1 or p)
            if v>=1 then playing=false;Paint() end
        end)
    end)
    edit=Style.StudioAction(f,"Edit layout",8,false)
    edit:SetScript("OnClick",function()if CanPlay() then Stop();ns.EditMode.Open("countdown")end end)
    world=Style.StudioAction(f,"Position compass",8,false)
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
        local scale=S.Get("fontScale") or 1
        drape:SetWidth(math.min(222,w*.36));drape:SetShown(w>=440)
        heading:ClearAllPoints();heading:SetPoint("TOPLEFT",header,"TOPLEFT",53,-6)
        heading:SetPoint("TOPRIGHT",header,"TOPRIGHT",w>=570 and -90 or -32,-5)
        Style.ConstrainText(heading,w-(w>=570 and 150 or 90),27,14,false)
        local y=65
        local horizontal=w>=math.ceil(485*math.max(1,scale))
        local hasState=variant:IsShown() or kind=="result"
        local pickerWidth=horizontal and hasState and math.floor((w-34)*.53) or w-26
        picker:ClearAllPoints();picker:SetPoint("TOPLEFT",f,"TOPLEFT",13,-y)
        picker:SetWidth(pickerWidth);picker:LayoutForWidth(pickerWidth,true,true)
        local pickerControl=math.min(200,math.max(100,pickerWidth-78))
        picker.control:SetWidth(pickerControl)
        picker.name:SetWidth(math.max(45,pickerWidth-pickerControl-25))
        local rowH=picker:GetHeight()
        if variant:IsShown() then
            local rw=horizontal and w-34-pickerWidth or w-26
            variant:ClearAllPoints();variant:SetPoint("TOPLEFT",f,"TOPLEFT",horizontal and pickerWidth+21 or 13,-(horizontal and y or y+rowH+3))
            variant:SetWidth(rw);variant:LayoutForWidth(rw,true,true)
            rowH=horizontal and math.max(rowH,variant:GetHeight()) or rowH+variant:GetHeight()+3
        elseif kind=="result" then
            local room=horizontal and w-34-pickerWidth or w-26
            local sw=math.min(122,(room-6)/2)
            winButton:ClearAllPoints();winButton:SetSize(sw,29)
            winButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-19-sw,-(horizontal and y or y+rowH+3))
            loseButton:ClearAllPoints();loseButton:SetSize(sw,29);loseButton:SetPoint("LEFT",winButton,"RIGHT",6,0)
            if not horizontal then rowH=rowH+32 end
        end
        y=y+rowH+5
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y)
        viewport:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-y)
        -- Fit the wide stage to the remaining room, reserving a useful settings area.
        local vh=math.max(80,math.min(220,math.floor((w-24)/3.35),math.floor(h*.30),h-y-175))
        viewport:SetHeight(vh)
        y=y+vh+7
        local extra=edit:IsShown() and edit or world:IsShown() and world
        local count=extra and 3 or 2
        local bw=math.min(164,(w-32-(count-1)*10)/count)
        local start=(w-count*bw-(count-1)*10)/2
        play:ClearAllPoints();play:SetSize(bw,32);play:SetPoint("TOPLEFT",f,"TOPLEFT",start,-y)
        sync:ClearAllPoints();sync:SetSize(bw,32);sync:SetPoint("LEFT",play,"RIGHT",10,0)
        if extra then extra:ClearAllPoints();extra:SetSize(bw,32);extra:SetPoint("LEFT",sync,"RIGHT",10,0) end
        hint:ClearAllPoints();hint:SetPoint("TOP",f,"TOP",0,-y-34)
        editor:ClearAllPoints();editor:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y-51)
        editor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12,11)
        -- Reserve a real gutter inside the scroll viewport for its thumb.
        editorBody:SetWidth(math.max(1,w-42))
        f.RefreshEditor(false)
        if f:IsVisible() then Paint() end
    end
    picker:SetChoices(choices,kind);variant:SetChoices(states.result,state);variant:Hide()
    edit:Hide();world:Hide()
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end end)
    f:SetScript("OnShow",function()f.Layout();f.Refresh()end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent",function(_,event)Stop();StopWorld();if f:IsVisible() then Paint()end end)
    return f
end
