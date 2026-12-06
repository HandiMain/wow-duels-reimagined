local _,ns=...
-- Options-only presentation. Never uses the notification queue, live duel
-- timers, player coordinates, gameplay frames or persistence.
local P={};ns.OptionsPreview=P
local S,W,M,C=ns.Settings,ns.Widgets,ns.Motion,ns.Style.color
local Style=ns.Style
local T=ns.PresentationTiming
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
local choices={{key="countdown",label="Countdown"},{key="showdown",label="Showdown"},{key="result",label="Duel Result"},{key="ranked",label="Ranked Confrontation"},{key="notification",label="Notifications"},{key="boundary",label="Boundary Assistant"},{key="flow",label="Full Duel Flow"}}
local states={
    result={{key="won",label="Victory"},{key="lost",label="Defeat"}},
    notification={{key="update",label="Update"},{key="promotion",label="Rank promotion"},{key="achievement",label="Achievement"},{key="warning",label="Warning"}},
    boundary={{key="inside",label="Safe"},{key="near",label="Approaching"},{key="outside",label="Outside"},{key="return",label="Returning"}}
}
local flowModes={{key="unranked",label="Unranked"},{key="ranked",label="Ranked"},{key="showdown",label="Showdown"}}
-- The plan contains only sample presentation stages, not duel evidence.
local function ResultPlan(scope,config,sync,get)
    local plan=T.PreviewPlan(scope,config)
    local prefix=scope=="victory" and "duelVictory" or "duelDefeat"
    if not plan.original and sync and get(prefix.."Sounds") and ns.CountdownAudio and ns.CountdownAudio.GetResultDuration then
        local duration=ns.CountdownAudio.GetResultDuration(scope)
        if type(duration)=="number" then
            plan.hold=math.max(plan.hold,duration-plan.entry-plan.exit);plan.total=plan.entry+plan.hold+plan.exit
        end
    end
    return plan
end
function P.FlowStages(mode,outcome,get,config,sync)
    local stages={}
    local function Add(key,seconds,label,cue,arg,number,style,timing)
        stages[#stages+1]={key=key,seconds=seconds,label=label,cue=cue,arg=arg,number=number,style=style,timing=timing}
    end
    if mode~="unranked" and mode~="ranked" and mode~="showdown" then return stages end
    if outcome~="won" and outcome~="lost" then return stages end
    local style=mode=="showdown" and get("showdownCountdown")==true and "showdown" or get("duelCountdownStyle") or "impact"
    if get("duelCountdownVisual")==true then
        for n=3,1,-1 do
            Add(mode=="ranked" and "ranked" or "countdown",1,"Countdown · "..n,"countdown",n,tostring(n),style,
                mode=="ranked" and T.PreviewPlan("ranked",config) or nil)
        end
        Add("countdown",.94,"FIGHT!","fight",nil,"FIGHT!",style,T.PreviewPlan("fight",config))
    end
    if get("duelResultVisual")==true then
        if #stages>0 then Add("interval",1.5,"Sample duel · abbreviated") end
        local scope=outcome=="won" and "victory" or "defeat"
        local plan=ResultPlan(scope,config,sync,get)
        Add("result",plan.total,outcome=="won" and "Victory" or "Defeat",scope,nil,nil,nil,plan)
    end
    if get("notificationEnabled")==true then
        local plan=T.PreviewPlan("achievement",config)
        Add("notification",plan.total,"Example achievement","notification","achievement",nil,nil,plan)
    end
    return stages
end

-- One bounded stage timer with identity checks, driven by the existing
-- Studio's animation key. The detached adapter permits real offline tests.
function P.NewFlow(adapter)
    local F={}
    local token,timer,stages,index,started
    local function CancelTimer()
        local old=timer;timer=nil
        if old then old:Cancel() end
    end
    function F.Stop()
        token=nil;CancelTimer();adapter.stopMotion()
        stages,index,started=nil,nil,nil
    end
    function F.Active()return token~=nil end
    local function Advance(owned)
        if token~=owned then return end
        if not adapter.safe() then F.Stop();adapter.done(false);return end
        index=index+1
        local stage=stages[index]
        if not stage then F.Stop();adapter.done(true);return end
        adapter.stopMotion();started=adapter.now()
        adapter.paint(stage,0,index)
        if stage.cue then adapter.cue(stage.cue,stage.arg) end
        if token~=owned then return end
        -- Timers own stage transitions even under Reduce Motion.
        local armed
        armed=adapter.timer(stage.seconds,function()
            if token~=owned or timer~=armed then return end
            timer=nil;Advance(owned)
        end)
        if not armed then F.Stop();adapter.done(false);return end
        timer=armed
        if not adapter.reduced() and stage.key~="interval" then
            local at=index
            adapter.animate(stage.seconds,function(v)
                if token~=owned or index~=at then return end
                if not adapter.safe() then F.Stop();adapter.done(false);return end
                local p=v>=1 and 1 or math.max(0,math.min(1,(adapter.now()-started)/stage.seconds))
                adapter.paint(stage,p,at)
            end)
        end
    end
    function F.Start(plan)
        F.Stop()
        if #plan==0 or not adapter.safe() then return false end
        token={};stages=plan;index=0
        Advance(token)
        return F.Active()
    end
    return F
end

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
    -- Navigation owns leaving the full Studio page; do not overlap Back.
    close:Hide()
    local kind,state="result","won"
    local scenes={}
    local animationKey={}
    local playing=false
    local stepTimer,worldOwned
    local currentScene
    local colorEditor,colorButton,appliedColors,previewColors,previewScope
    local timingEditor,timingButton,appliedTiming,previewTiming,timingScope,activeTiming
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
    local previewEdge=viewport:CreateTexture(nil,"ARTWORK",nil,-7)
    previewEdge:SetAllPoints(viewport);previewEdge:SetTexture(MEDIA.."DuelResultVignette.tga");previewEdge:Hide()
    local hint=Style.Text(f,"Sample only · no duel activity",11,C.muted)
    hint:SetPoint("BOTTOM",f,"BOTTOM",0,9);hint:SetJustifyH("CENTER")
    local picker,variant,play,edit,world
    local winButton,loseButton
    local flow={mode="ranked"}
    local function Stop(keepAudio)
        if flow.runner then flow.runner.Stop() end
        if flow.unsubscribe and not (colorEditor and colorEditor:IsShown()) and not (timingEditor and timingEditor:IsShown()) then flow.unsubscribe();flow.unsubscribe=nil end
        flow.stage,flow.progress,flow.index=nil,nil,nil;activeTiming=nil
        if play then play.label:SetText(kind=="flow" and "Play full sequence" or "Play preview") end
        M.Stop(animationKey);playing=false;lastCue=nil
        if ns.CountdownAudio and not keepAudio then ns.CountdownAudio.Stop("preview") end
        if stepTimer then stepTimer:Cancel();stepTimer=nil end
    end
    local function StopWorld()
        if worldOwned and ns.DuelBoundary.IsPreviewing() then ns.DuelBoundary.TogglePreview() end
        worldOwned=false
    end
    local function CanPlay()
        if not f:IsVisible() or type(InCombatLockdown)~="function" then return false end
        if ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive() then return false end
        local ok,locked=pcall(InCombatLockdown)
        if not ok or (issecretvalue and issecretvalue(locked)) or locked~=false then return false end
        local s=ns.DuelDetection.GetSnapshot()
        return s and s.state=="idle" and not s.active and not s.challenge
    end
    local function Enabled()
        if kind=="flow" then return S.Get("duelCountdownVisual")==true or S.Get("duelResultVisual")==true or S.Get("notificationEnabled")==true
        elseif kind=="result" then return S.Get("duelResultVisual")
        elseif kind=="notification" then return S.Get("notificationEnabled")
        elseif kind=="boundary" then return S.Get("boundaryEnabled")
        elseif kind=="showdown" then return S.Get("duelCountdownVisual") and S.Get("showdownCountdown")
        else return S.Get("duelCountdownVisual") end
    end
    local function ActiveScene(override)
        local key=override or (kind=="showdown" and "countdown" or kind)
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
    local function ColorConfig()
        return previewColors or appliedColors
    end
    local function ColorEligible()
        return kind=="countdown" or kind=="showdown" or kind=="ranked" or kind=="flow"
    end
    local function TimingConfig()return previewTiming or appliedTiming end
    local function TimingEligible()
        return kind~="boundary" and not (kind=="notification" and state=="warning")
    end
    local function TimingScope()
        if kind=="result" then return state=="lost" and "defeat" or "victory" end
        if kind=="notification" then return T.NotificationScope(state) end
        if kind=="ranked" then return "ranked" end
        if kind=="countdown" or kind=="showdown" then return "fight" end
        return "all"
    end
    local function SamplePlan()
        local scope=TimingScope()
        if kind=="result" then return ResultPlan(scope,TimingConfig(),syncSounds,S.Get) end
        return T.PreviewPlan(scope,TimingConfig())
    end
    local function FlowPlan()return P.FlowStages(flow.mode,state,S.Get,TimingConfig(),syncSounds)end
    local function PaintIntro(mode,progress,show)
        previewEdge:Hide()
        if not show or S.Get("reduceMotion") or not S.Get("duelIntroLighting") or not ns.DuelCountdown.GetIntroTint then return end
        local color,alpha=ns.DuelCountdown.GetIntroTint(mode,ColorConfig())
        if not color or alpha<=0 then return end
        previewEdge:SetVertexColor(color[1],color[2],color[3],1)
        previewEdge:SetAlpha(alpha*math.max(0,math.min(1,progress or 1)))
        previewEdge:Show()
    end
    local function PaintFlow()
        local stage=flow.stage or FlowPlan()[1]
        if not flow.stage and (previewScope=="fight" or timingScope=="fight") then
            for _,x in ipairs(FlowPlan())do if x.number=="FIGHT!" then stage=x;break end end
        end
        previewEdge:Hide()
        local progress=flow.stage and flow.progress or .38
        if not stage or stage.key=="interval" then
            for _,scene in pairs(scenes)do scene:Hide()end
            hint:SetText(stage and "Sample duel · abbreviated · no duel activity" or "Enable an effect to preview the sequence.")
        else
            local scene=ActiveScene(stage.key)
            local reduced=S.Get("reduceMotion")==true
            if stage.key=="ranked" then
                local timing=stage.timing or T.PreviewPlan("ranked",TimingConfig())
                local p=stage.number=="3" and not reduced and math.min(1,progress*stage.seconds/timing.entry) or 1
                scene.Paint(p*p*(3-2*p),stage.number,stage.style,ColorConfig(),timing)
                local q=flow.stage and math.min(1,progress/.82) or .28
                local u=q<.28 and q/.28 or (1-q)/.72
                PaintIntro("ranked",u*u*(3-2*u),(not flow.stage and previewScope=="intro") or stage.number=="3" and progress<.82)
            elseif stage.key=="countdown" then
                local p=stage.number=="FIGHT!" and math.min(1,progress*stage.seconds/.90) or progress
                scene.Paint(stage.style,stage.number,reduced and .38 or p,stage.style=="showdown",ColorConfig(),stage.timing)
                local q=flow.stage and math.min(1,progress/.82) or .28
                local u=q<.28 and q/.28 or (1-q)/.72
                PaintIntro("showdown",u*u*(3-2*u),stage.style=="showdown" and stage.number=="3" and progress<.82 or not flow.stage and previewScope=="intro")
            elseif stage.key=="result" then
                local timing=stage.timing
                local alpha,exiting=T.Envelope(timing,progress*stage.seconds,reduced or not flow.stage)
                scene.Paint(state,alpha,flow.mode,timing,exiting)
            else
                local timing=stage.timing
                local alpha,exiting=T.Envelope(timing,progress*stage.seconds,reduced or not flow.stage)
                scene.Paint("achievement",alpha,timing,exiting)
            end
            hint:SetText((flow.stage and stage.label or "Ready to preview").." · Sample only")
        end
        local safe=CanPlay()
        play:SetEnabled(safe and (playing or (Enabled()==true and C_Timer and type(C_Timer.NewTimer)=="function")))
        if not safe then hint:SetText("Finish combat or your duel to preview.") end
    end
    local function Paint(p)
        if not f:IsVisible() then return end
        if kind=="flow" then PaintFlow();return end
        local scene=ActiveScene()
        previewEdge:Hide()
        if kind=="countdown" or kind=="showdown" then
            local v=math.min(3.9,(p or 0)*3.9)
            local stage=math.floor(v)
            if not playing and (previewScope=="fight" or timingScope=="fight") then stage=3 end
            if playing and syncSounds and lastCue~=stage then
                lastCue=stage
                if stage==3 then ns.CountdownAudio.PreviewCue("fight") else ns.CountdownAudio.PreviewCue("countdown",3-stage) end
            end
            local timing=stage==3 and (activeTiming or T.PreviewPlan("fight",TimingConfig())) or nil
            local progress=playing and math.min(1,(v-stage)/(stage==3 and .90 or 1)) or .38
            scene.Paint(kind=="showdown" and "showdown" or S.Get("duelCountdownStyle"),stage>=3 and "FIGHT!" or tostring(3-stage),progress,kind=="showdown",ColorConfig(),timing)
            PaintIntro(kind=="showdown" and "showdown" or "ranked",1,not playing and previewScope=="intro")
        elseif kind=="ranked" then
            local timing=activeTiming or SamplePlan()
            local q=playing and p and math.min(1,p*timing.total/timing.entry) or 1
            scene.Paint(q*q*(3-2*q),previewColors and "3" or nil,S.Get("duelCountdownStyle"),ColorConfig(),timing)
            PaintIntro("ranked",1,previewScope=="intro")
        elseif kind=="result" or kind=="notification" then
            local timing=activeTiming or SamplePlan()
            local alpha,exiting=T.Envelope(timing,(p or 1)*timing.total,S.Get("reduceMotion") or not playing)
            if kind=="result" then scene.Paint(state,alpha,nil,timing,exiting)
            else scene.Paint(state,alpha,timing,exiting) end
        else scene.Paint(state,p or 1) end
        scene:SetShown(Enabled()==true)
        hint:SetText(Enabled() and "Sample only · no duel activity" or "Enable this effect to preview it.")
        play:SetEnabled((playing or Enabled()==true) and CanPlay())
    end
    local function GuardPreview()
        if flow.unsubscribe or not ns.DuelDetection.Subscribe then return end
        flow.unsubscribe=ns.DuelDetection.Subscribe(function(snapshot)
            if (playing or colorEditor and colorEditor:IsShown() or timingEditor and timingEditor:IsShown()) and (not snapshot or snapshot.state~="idle" or snapshot.active or snapshot.challenge) then
                Stop();if colorEditor then colorEditor.Cancel() end;if timingEditor then timingEditor.Cancel() end
                if flow.unsubscribe then flow.unsubscribe();flow.unsubscribe=nil end
                Paint()
            end
        end)
    end
    function f.Refresh()
        if not f:IsVisible() then return end
        Stop();appliedColors=S.GetEffectColors and S.GetEffectColors() or nil
        appliedTiming=S.GetPresentationTiming()
        local showWorld=kind=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true
        if world:IsShown()~=showWorld then world:SetShown(showWorld);f.Layout() end
        Paint();f.RefreshEditor(false)
    end
    function f.Select(k,s)
        Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
        if colorEditor and colorEditor:IsShown() and k~=kind then colorEditor.Cancel() end
        kind=k;state=k=="flow" and (s=="lost" and "lost" or "won") or s or (states[k] and states[k][1].key)
        play.label:SetText(k=="flow" and "Play full sequence" or "Play preview")
        picker:SetChoices(choices,kind)
        variant:SetShown(k=="flow" or states[k]~=nil and k~="result")
        variant.name:SetText(k=="flow" and "Mode" or "State")
        winButton:SetShown(k=="result" or k=="flow");loseButton:SetShown(k=="result" or k=="flow")
        winButton:SetAlpha(1);loseButton:SetAlpha(1)
        winButton.plate:SetStyle(state=="won" and "studioSelected" or "studioControl")
        loseButton.plate:SetStyle(state=="lost" and "studioSelected" or "studioControl")
        if k=="flow" then variant:SetChoices(flowModes,flow.mode)
        elseif states[k] then variant:SetChoices(states[k],state) end
        edit:SetShown(k=="countdown" or k=="showdown" or k=="ranked")
        world:SetShown(k=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true)
        if colorButton then colorButton:SetShown(ColorEligible())end
        if timingButton then timingButton:SetShown(TimingEligible())end
        if timingEditor and timingEditor:IsShown() and not TimingEligible() then timingEditor.Cancel()end
        f.Layout();Paint();f.RefreshEditor(true)
    end
    picker=W.ChoiceRow(f,"Effect","Choose an effect to inspect.",function(v)f.Select(v)end,nil,false)
    variant=W.ChoiceRow(f,"State","Choose a sample state.",function(v)
        if kind=="flow" then flow.mode=v;f.Select(kind,state) else f.Select(kind,v) end
    end,nil,false)
    for _,r in ipairs({picker,variant}) do r.optionsDense=true;Style.ResizeText(r.name,14);r:UseStudioChrome() end
    play=Style.StudioAction(f,"Play preview",7,true)
    winButton=Style.StudioAction(f,"Victory",nil,false)
    loseButton=Style.StudioAction(f,"Defeat",nil,false)
    winButton:SetScript("OnClick",function()f.Select(kind=="flow" and "flow" or "result","won")end)
    loseButton:SetScript("OnClick",function()f.Select(kind=="flow" and "flow" or "result","lost")end)
    winButton.plate:SetStyle("studioSelected");loseButton:SetAlpha(1)
    local sync=Style.Action(f,"Sync sounds","footer",{plate="studioControl",studioFeedback=true,plateCorner=8,fontSize=13,text=C.pale,labelLeft=34,labelRight=7})
    local checkBox=CreateFrame("Frame",nil,sync);checkBox:SetSize(20,20);checkBox:SetPoint("LEFT",sync,"LEFT",11,0);checkBox:EnableMouse(false)
    Style.Plate(checkBox,"studioControl",{corner=4,layer="BACKGROUND"})
    sync.studioGlyph=Style.StudioGlyph(checkBox,9,16)
    sync.studioGlyph:SetPoint("CENTER",checkBox,"CENTER")
    sync:SetScript("OnClick",function()
        Stop();syncSounds=not syncSounds
        sync.studioGlyph:SetShown(syncSounds)
        if kind=="flow" then Paint() end
    end)
    flow.runner=P.NewFlow({
        safe=CanPlay,now=GetTime,reduced=function()return S.Get("reduceMotion")==true end,
        timer=function(seconds,fn)if C_Timer and C_Timer.NewTimer then return C_Timer.NewTimer(seconds,fn) end end,
        animate=function(seconds,fn)M.Value(animationKey,0,1,seconds,function(_,v)fn(v)end)end,
        stopMotion=function()M.Stop(animationKey)end,
        paint=function(stage,p,index)
            flow.stage,flow.progress,flow.index=stage,p,index;PaintFlow()
        end,
        cue=function(cue,arg)if syncSounds and ns.CountdownAudio then ns.CountdownAudio.PreviewCue(cue,arg)end end,
        done=function()Stop();Paint()end,
    })
    play:SetScript("OnClick",function()
        if playing then Stop();Paint();return end
        if not CanPlay() or not Enabled() then return end
        if kind=="flow" then
            Stop();StopWorld()
            if not C_Timer or type(C_Timer.NewTimer)~="function" then return end
            playing=true;play.label:SetText("Stop preview")
            GuardPreview()
            if not flow.runner.Start(FlowPlan()) then Stop();Paint() end
            return
        end
        Stop();playing=true;play.label:SetText("Stop preview");GuardPreview()
        if kind=="result" or kind=="notification" or kind=="ranked" or kind=="countdown" or kind=="showdown" then activeTiming=SamplePlan() end
        if syncSounds and ns.CountdownAudio then
            if kind=="notification" then ns.CountdownAudio.PreviewCue("notification",state)
            elseif kind=="result" then ns.CountdownAudio.PreviewCue(state=="lost" and "defeat" or "victory")
            elseif kind=="boundary" and state=="outside" then ns.CountdownAudio.PreviewCue("boundary")
            elseif kind=="ranked" then ns.CountdownAudio.PreviewCue("countdown",3) end
        end
        local duration=(kind=="countdown" or kind=="showdown") and 3.9 or activeTiming and activeTiming.total or .7
        if S.Get("reduceMotion") and kind~="countdown" and kind~="showdown" and C_Timer and C_Timer.NewTimer then
            Paint(0)
            stepTimer=C_Timer.NewTimer(duration,function()stepTimer=nil;Stop();Paint()end)
            return
        end
        if S.Get("reduceMotion") and duration>1 and C_Timer and C_Timer.NewTimer then
            local step=0
            local function Next()
                if not CanPlay() then Stop();return end
                if step>3 then Stop(true);Paint();return end
                Paint((step+.2)/3.9);step=step+1
                stepTimer=C_Timer.NewTimer(step==4 and .9 or 1,Next)
            end
            Next();return
        end
        local started=GetTime()
        Paint(0)
        M.Value(animationKey,0,1,duration,function(_,v)
            if not CanPlay() then Stop();return end
            local p=v==1 and 1 or math.min(1,math.max(0,(GetTime()-started)/duration))
            Paint(S.Get("reduceMotion") and duration<1 and 1 or p)
            if v>=1 then Stop(kind=="countdown" or kind=="showdown");Paint() end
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
    colorButton=Style.StudioAction(f,"Effect colors",nil,false)
    colorButton:SetScript("OnClick",function()
        if colorEditor and colorEditor:IsShown() then colorEditor.Cancel();return end
        if not ColorEligible() or not CanPlay() or not ns.EffectColorUI then return end
        if timingEditor and timingEditor:IsShown() then timingEditor.Cancel()end
        Stop();StopWorld()
        if not colorEditor then
            colorEditor=ns.EffectColorUI.Create(f,function(config,scope)
                previewColors,previewScope=config,scope
                if not playing then Paint()end
            end,function()
                previewColors,previewScope=nil,nil;appliedColors=S.GetEffectColors()
                Stop()
                if f:IsVisible() then f.Layout();Paint()end
            end,CanPlay)
        end
        if colorEditor.Open() then GuardPreview();f.Layout();Paint() end
    end)
    colorButton:SetShown(ColorEligible())
    function f.OpenColors()
        if not ColorEligible() then f.Select("countdown")end
        if not colorEditor or not colorEditor:IsShown() then colorButton:GetScript("OnClick")()end
    end
    timingButton=Style.StudioAction(f,"Presentation",nil,false)
    timingButton:SetScript("OnClick",function()
        if timingEditor and timingEditor:IsShown() then timingEditor.Cancel();return end
        if not TimingEligible() or not CanPlay() then return end
        if colorEditor and colorEditor:IsShown() then colorEditor.Cancel()end
        Stop();StopWorld()
        if not timingEditor then
            timingEditor=ns.PresentationTimingUI.Create(f,function(config,scope)
                local switched=scope~=timingScope
                Stop();previewTiming,timingScope=config,scope
                if switched and scope~="all" and kind~="flow" and scope~=TimingScope() then
                    if scope=="victory" or scope=="defeat" then f.Select("result",scope=="defeat" and "lost" or "won")
                    elseif scope=="ranked" then f.Select("ranked")
                    elseif scope=="fight" then f.Select("countdown")
                    elseif T.IsNotification(scope) then f.Select("notification",scope=="notification" and "update" or scope) end
                end
                GuardPreview();Paint()
            end,function()
                previewTiming,timingScope=nil,nil;appliedTiming=S.GetPresentationTiming()
                Stop()
                if f:IsVisible() then f.Layout();Paint() end
            end,CanPlay)
        end
        if timingEditor.Open(TimingScope()) then GuardPreview();f.Layout();Paint()end
    end)
    timingButton:SetShown(TimingEligible())
    function f.OpenPresentation()
        if not TimingEligible() then f.Select("result","won")end
        if not timingEditor or not timingEditor:IsShown() then timingButton:GetScript("OnClick")()end
    end
    function f.Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=1 or h<=1 then return end
        local scale=S.Get("fontScale") or 1
        drape:SetWidth(math.min(222,w*.36));drape:SetShown(w>=440)
        heading:ClearAllPoints();heading:SetPoint("TOPLEFT",header,"TOPLEFT",53,-6)
        heading:SetPoint("TOPRIGHT",header,"TOPRIGHT",w>=570 and -90 or -32,-5)
        Style.ConstrainText(heading,w-(w>=570 and 150 or 90),27,14,false)
        local reserve=0
        local drawer=colorEditor and colorEditor:IsShown() and colorEditor or timingEditor and timingEditor:IsShown() and timingEditor
        if drawer then
            local dw=math.min(350,math.max(210,math.floor(w*.40)))
            drawer:ClearAllPoints();drawer:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-65)
            drawer:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12,11);drawer:SetWidth(dw)
            drawer.Layout();reserve=dw+10;w=w-reserve
        end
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
            winButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-19-sw-reserve,-(horizontal and y or y+rowH+3))
            loseButton:ClearAllPoints();loseButton:SetSize(sw,29);loseButton:SetPoint("LEFT",winButton,"RIGHT",6,0)
            if not horizontal then rowH=rowH+32 end
        end
        if kind=="flow" then
            local sw=math.min(122,(w-32)/2)
            winButton:ClearAllPoints();winButton:SetSize(sw,29);winButton:SetPoint("TOPLEFT",f,"TOPLEFT",(w-2*sw-6)/2,-(y+rowH+4))
            loseButton:ClearAllPoints();loseButton:SetSize(sw,29);loseButton:SetPoint("LEFT",winButton,"RIGHT",6,0)
            rowH=rowH+36
        end
        y=y+rowH+5
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y)
        viewport:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12-reserve,-y)
        -- Fit the wide stage to the remaining room, reserving a useful settings area.
        local vh=math.max(80,math.min(310,math.floor((w-24)/2.8),math.floor(h*.40),h-y-175))
        viewport:SetHeight(vh)
        y=y+vh+7
        local extra=edit:IsShown() and edit or world:IsShown() and world
        local actions={play,sync}
        if extra then actions[#actions+1]=extra end
        colorButton:SetShown(ColorEligible());timingButton:SetShown(TimingEligible())
        if ColorEligible() then actions[#actions+1]=colorButton end
        if TimingEligible() then actions[#actions+1]=timingButton end
        local cols=math.max(1,math.min(#actions,math.floor((w-22)/118)))
        local bw=math.min(164,math.max(48,(w-32-(cols-1)*10)/cols))
        play:SetSize(bw,32)
        for i,b in ipairs(actions)do
            local row=math.floor((i-1)/cols)
            local count=math.min(cols,#actions-row*cols)
            local start=(w-count*bw-(count-1)*10)/2
            b:ClearAllPoints();b:SetSize(bw,32)
            b:SetPoint("TOPLEFT",f,"TOPLEFT",start+((i-1)%cols)*(bw+10),-y-row*36)
        end
        y=y+36*math.floor((#actions-1)/cols)
        hint:ClearAllPoints();hint:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y-34);hint:SetWidth(w-24)
        editor:ClearAllPoints();editor:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y-51)
        editor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12-reserve,11)
        -- Reserve a real gutter inside the scroll viewport for its thumb.
        editorBody:SetWidth(math.max(1,w-42))
        f.RefreshEditor(false)
        if f:IsVisible() then Paint() end
    end
    picker:SetChoices(choices,kind);variant:SetChoices(states.result,state);variant:Hide()
    edit:Hide();world:Hide()
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()Stop();StopWorld();if colorEditor then colorEditor.Cancel()end;if timingEditor then timingEditor.Cancel()end;if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end end)
    f:SetScript("OnShow",function()f.Layout();f.Refresh()end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent",function(_,event)Stop();StopWorld();if event~="PLAYER_REGEN_ENABLED" then if colorEditor then colorEditor.Cancel()end;if timingEditor then timingEditor.Cancel()end end;if f:IsVisible() then Paint()end end)
    return f
end
