local _,ns=...
-- Passive screen overlay. The detector remains the sole owner of duel state.
local Settings,Motion=ns.Settings,ns.Motion
local V={};ns.DuelCountdown=V
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local root=CreateFrame("Frame","DuelsReimaginedCountdown",UIParent)
root:SetSize(480,240);root:SetPoint("CENTER",UIParent,"CENTER",0,0)
root:SetFrameStrata("FULLSCREEN_DIALOG");root:EnableMouse(false);root:Hide()
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Duel countdown",root) end
local animKey={}
local timer,cycle,deadline,shown,preview,ready,unsubscribe,rankedAwait
local selectedStyle="impact"
local activeContext="countdown"
local fightUntil
local tournamentFinish,showdownFinish
local showdownRound
local layoutDraft
local versus,versusData
local rankedPreview
local introData,previewScenario,previewAudio,previewControl,studioCountdownPreview
local edgeFrame,edgeTexture,edgeSeen,tournamentFinal
local edgeKey={}
local BASE_W,BASE_H=480,240
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v)
        if not good or secret then return nil end
    end
    return v
end
local function Now()
    local n=Read(GetTime)
    return type(n)=="number" and n>=0 and n<math.huge and n or nil
end
-- Both renderers have twelve fixed spark slots. Cache only invariant
-- directions, preserving the original trigonometric arguments exactly.
-- Dynamic orbit angles and the approved animation poses remain unchanged.
local sparkVectors={}
for i=1,12 do
    local impact=(i-1)*math.pi*2/12+.27
    local thunder=i*2.4
    local shatter=i*math.pi/6
    local clash=(i-1)*math.pi/6+.19
    sparkVectors[i]={impactX=math.cos(impact),impactY=math.sin(impact),forgeX=math.sin(i*2.7),
        thunderX=math.cos(thunder),thunderY=math.sin(thunder),shatterX=math.cos(shatter),shatterY=math.sin(shatter),
        clashX=math.cos(clash),clashY=math.sin(clash)}
end
-- Shared renderer: independent region ownership, no duel state or audio.
local function NewGlyphRenderer(root,mini)
    local selectedStyle="impact"
    local effectIntensity=1
local art="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelCountdownEffects.tga"
local function Effect(left,right,r,g,b)
    local t=root:CreateTexture(nil,"ARTWORK")
    t:SetTexture(art);t:SetTexCoord(left,right,0,1)
    t:SetPoint("CENTER",root,"CENTER");t:SetVertexColor(r,g,b,1)
    t:SetBlendMode("ADD");return t
end
local glow=Effect(.5,1,1,.44,.12)
local ring=Effect(0,.5,1,.69,.27)
local sparks={}
for i=1,12 do
    local t=root:CreateTexture(nil,"OVERLAY")
    t:SetColorTexture(1,.72,.32,1);t:SetBlendMode("ADD")
    t:SetSize(3,3);t:Hide();sparks[i]=t
end
local glyph=CreateFrame("Frame",nil,root)
glyph:SetSize(440,200);glyph:SetPoint("CENTER",root,"CENTER");glyph:EnableMouse(false)
-- Layered real glyphs follow the interface font unless the player selects
-- a separate countdown face. No flattened text or forced decorative font.
local layers={}
local gold={{.19,.075,.025},{.33,.14,.045},{.53,.25,.075},{.76,.42,.16},{1,.81,.45}}
for i=1,5 do
    local f=glyph:CreateFontString(nil,"OVERLAY",nil,i)
    f:SetPoint("CENTER",glyph,"CENTER",0,-(5-i)*1.8)
    f:SetJustifyH("CENTER");f:SetJustifyV("MIDDLE")
    f:SetTextColor(unpack(gold[i]))
    layers[i]=f
end
local front=layers[5]
front:SetShadowColor(.27,.095,.015,1);front:SetShadowOffset(1,-2)

local function Font(value,compact,context)
    local size=value=="FIGHT!" and 100 or 156
    local key=Settings.GetCountdown(context,"duelCountdownFont") or "default"
    local path=ns.Fonts.GetCountdownPath(key,compact)
    local mode=Settings.Get("fontOutline")
    local outline=mode=="none" and "" or mode=="thick" and "THICKOUTLINE" or "OUTLINE"
    if not mini then size=size*(Settings.Get("fontScale") or 1) end
    local function Apply(face,pt)
        for _,f in ipairs(layers) do
            if not ns.Fonts.ApplyFace(f,face,pt,outline) then return false end
        end
        return true
    end
    if not Apply(path,size) then
        path=ns.Fonts.GetInterfacePath()
        if not Apply(path,size) then path=ns.Fonts.DefaultPath()
            if not Apply(path,size) then path="Fonts\\FRIZQT__.TTF";Apply(path,size) end
        end
    end
    local display=value=="FIGHT!" and Tr("FIGHT!") or value
    for _,f in ipairs(layers) do f:SetText(display) end
    -- Every selected face fits inside the original lettering region.
    do
        local width=Read(front.GetStringWidth,front)
        if type(width)=="number" and width>420 and width<math.huge then
            Apply(path,math.max(12,math.floor(size*420/width)))
        end
    end
end
local function Lerp(a,b,p) return a+(b-a)*math.max(0,math.min(1,p)) end
local function RenderGladiator(p,fight)
    local scale,alpha
    if p<.19 then
        scale=Lerp(1.9,.89,p/.19);alpha=Lerp(0,1,p/.14)
    elseif p<.29 then scale=Lerp(.89,1.06,(p-.19)/.10);alpha=1
    elseif p<.38 then scale=Lerp(1.06,1,(p-.29)/.09);alpha=1
    elseif p<.74 then scale=1;alpha=1
    else scale=Lerp(1,1.13,(p-.74)/.26);alpha=Lerp(1,0,(p-.74)/.26) end
    glyph:SetScale(mini and math.min(scale,1.14) or scale);glyph:SetAlpha(alpha)
    local shock=math.min(1,p/.65)
    local diameter=Lerp(55,fight and 365 or 285,shock)
    ring:SetSize(diameter,diameter);ring:SetAlpha((1-shock)*.74*effectIntensity)
    local flare=math.max(0,1-p/.38)
    glow:SetSize(mini and 256 or fight and 440 or 320,fight and 240 or 210)
    glow:SetAlpha(flare*(fight and .69 or .48)*effectIntensity)
    local q=math.max(0,math.min(1,(p-.1)/.65))
    local distance=Lerp(34,fight and 172 or 118,q)
    local sparkAlpha=p<.1 and 0 or (1-q)*.8*effectIntensity
    for i,t in ipairs(sparks) do
        local vector=sparkVectors[i]
        t:ClearAllPoints();t:SetPoint("CENTER",root,"CENTER",vector.impactX*distance,vector.impactY*distance)
        t:SetAlpha(sparkAlpha)
    end
end
-- One palette/choreography catalogue, same stage clock and motion owner.
-- Original Gladiator remains the exact approved renderer.
local palettes={
    slash={.32,1,.66}, forge={1,.39,.09}, arcane={.69,.43,1},
    thunder={.24,.63,1}, cinematic={1,.65,.79}, shatter={.49,.94,1},
    pulse={1,.22,.26}, minimal={.98,.98,.98},
}
local function MoveGlyph(x,y,scale,alpha,halo)
    if mini then x,y,scale=x*.09,y*.1,math.min(scale,1.14) end
    glyph:ClearAllPoints();glyph:SetPoint("CENTER",halo or root,"CENTER",x,y)
    glyph:SetScale(scale);glyph:SetAlpha(alpha)
end
local function ResetLayers(style,value,config,context)
    selectedStyle=style
    MoveGlyph(0,0,1,1)
    local letter,fx,intensity
    if Settings.ResolveEffectColors then
        letter,fx,intensity=Settings.ResolveEffectColors(value=="FIGHT!" and "fight" or "countdown",config,context)
    end
    effectIntensity=intensity or 1
    local color=letter or palettes[style]
    local effectColor=fx or palettes[style]
    for i,f in ipairs(layers) do
        f:ClearAllPoints();f:SetPoint("CENTER",glyph,"CENTER",0,-(5-i)*1.8)
        if color then
            local tone=({.18,.32,.48,.72,1})[i]
            f:SetTextColor(color[1]*tone,color[2]*tone,color[3]*tone)
        else f:SetTextColor(unpack(gold[i])) end
        -- The integrated number is a clean face and one shallow shadow,
        -- rather than the old five stacked extrusions under sans-serif fonts.
        f:SetAlpha((style=="minimal" and i<5 or mini and i<4) and 0 or 1)
    end
    if color then front:SetShadowColor(color[1]*.2,color[2]*.2,color[3]*.2,1)
    else front:SetShadowColor(.27,.095,.015,1) end
    if effectColor then
        glow:SetVertexColor(effectColor[1],effectColor[2],effectColor[3],1)
        ring:SetVertexColor(effectColor[1],effectColor[2],effectColor[3],1)
    else glow:SetVertexColor(1,.44,.12,1);ring:SetVertexColor(1,.69,.27,1) end
    glow:ClearAllPoints();glow:SetPoint("CENTER",root,"CENTER")
    ring:ClearAllPoints();ring:SetPoint("CENTER",glyph,"CENTER",0,0)
    for _,t in ipairs(sparks) do
        if effectColor then t:SetColorTexture(effectColor[1],effectColor[2],effectColor[3],1)
        else t:SetColorTexture(1,.72,.32,1) end
        t:SetSize(3,3);t:SetAlpha(0)
    end
    glow:SetAlpha(0);ring:SetAlpha(0)
end
local function Spark(t,x,y,w,h,alpha)
    if mini then x,y=math.max(-110,math.min(x,110)),math.max(-110,math.min(y,110)) end
    t:ClearAllPoints();t:SetPoint("CENTER",root,"CENTER",x,y)
    t:SetSize(w,h);t:SetAlpha(math.max(0,math.min(1,alpha))*effectIntensity)
end
local function Ring(p,size,alpha)
    if mini then size=math.min(size,253) end
    ring:SetSize(size,size);ring:SetAlpha(math.max(0,alpha)*effectIntensity)
end
local function Flare(w,h,alpha)
    if mini then w,h=math.min(w,256),math.min(h,256) end
    glow:SetSize(w,h);glow:SetAlpha(math.max(0,alpha)*effectIntensity)
end
local function Ease(p) p=math.max(0,math.min(1,p));return 1-(1-p)^3 end
local function Envelope(p,entry,exit)
    return p<entry and Ease(p/entry) or p>exit and 1-(p-exit)/(1-exit) or 1
end
local function RenderPreset(p,fight,value)
    local style=selectedStyle
    if style=="showdown" then
        local a=math.max(0,Envelope(p,.14,.76))
        local burst=fight and 1.35 or 1
        local radius=54+math.min(1,p/.45)*56*burst
        MoveGlyph(0,0,(.91+.12*Ease(p/.18))*burst,a)
        Ring(p,2*radius,.8*(1-p));Flare(330*burst,130*burst,(1-p)*.6)
        for i,t in ipairs(sparks)do
            local theta=i*math.pi/6+p*1.6
            Spark(t,math.cos(theta)*radius,math.sin(theta)*radius,5,3,(1-p)*.8)
        end
        return
    end
    if style=="impact" or not palettes[style] then RenderGladiator(p,fight);return end
    local a=Envelope(p,.20,.75)
    local q=math.min(1,p/.7)
    local x,y,scale=0,0,1
    local strength=fight and 1.25 or 1
    if style=="slash" then
        local dir=(value=="3" or value=="1") and 1 or -1
        x=p<.22 and Lerp(dir*270,0,Ease(p/.22)) or p>.75 and Lerp(0,-dir*230,(p-.75)/.25) or 0
        scale=p<.22 and Lerp(1.12,1,Ease(p/.22)) or 1
        Flare(410,34,math.max(0,1-p/.32)*.84)
        for i,t in ipairs(sparks) do
            Spark(t,dir*(Lerp(25,210,q)-i*13),(i%4-1.5)*11,18,2,(1-q)*.8)
        end
    elseif style=="forge" then
        scale=p<.32 and Lerp(.58,1.03,Ease(p/.32)) or Lerp(1.03,1.14,math.max(0,(p-.76)/.24))
        y=Lerp(-19,6,Ease(p/.34))
        Flare(270,210,(1-q)*.72)
        local driftRadius,baseY=Lerp(20,125,q),Lerp(-65,122,q)
        for i,t in ipairs(sparks) do
            local drift=sparkVectors[i].forgeX*driftRadius
            Spark(t,drift,baseY+(i%4)*11,3+(i%3),6,(1-q)*.93)
        end
    elseif style=="arcane" then
        scale=p<.3 and Lerp(.12,1.08,Ease(p/.3)) or p>.72 and Lerp(1,.12,(p-.72)/.28) or Lerp(1.08,1,(p-.3)/.14)
        Ring(p,Lerp(55,240,q)*strength,(1-q)*.82)
        Flare(220,220,(1-q)*.42)
        local radius=Lerp(24,134,q)*strength
        for i,t in ipairs(sparks) do
            local angle=i*math.pi/6+p*math.pi*2
            Spark(t,math.cos(angle)*radius,math.sin(angle)*radius,4,4,(1-q)*.92)
        end
    elseif style=="thunder" then
        y=p<.17 and Lerp(210,-12,Ease(p/.17)) or p<.26 and Lerp(-12,6,(p-.17)/.09) or p<.38 and Lerp(6,0,(p-.26)/.12) or 0
        scale=p<.17 and Lerp(1.3,.95,Ease(p/.17)) or p<.3 and Lerp(.95,1,(p-.17)/.13) or 1
        Ring(p,Lerp(35,310,q)*strength,math.max(0,1-p/.5)*.85)
        Flare(145,370,math.max(0,1-p/.27)*.75)
        local rx,ry=Lerp(20,145,q),Lerp(15,95,q)
        for i,t in ipairs(sparks) do
            local vector=sparkVectors[i]
            Spark(t,vector.thunderX*rx,vector.thunderY*ry,2,14,(1-q)*.87)
        end
    elseif style=="cinematic" then
        scale=Lerp(.78,1.22,p)
        a=Envelope(p,.28,.7)
        Flare(290,180,math.sin(p*math.pi)*.18)
    elseif style=="shatter" then
        scale=p<.25 and Lerp(1.28,1,Ease(p/.25)) or p>.74 and Lerp(1,1.24,(p-.74)/.26) or 1
        local disperse=p<.22 and 1-Ease(p/.22) or p>.73 and (p-.73)/.27 or 0
        -- Four embossed text layers converge/separate; shards are independent
        -- reusable regions, not a claim of true per-pixel glyph destruction.
        for i,f in ipairs(layers) do
            local angle=(i-1)*math.pi/2
            local spread=i==5 and 0 or 31*disperse
            f:ClearAllPoints();f:SetPoint("CENTER",glyph,"CENTER",math.cos(angle)*spread,-(5-i)*1.8+math.sin(angle)*spread)
        end
        Ring(p,Lerp(60,245,q),.38*(1-q))
        local dist=disperse*(fight and 185 or 145)
        for i,t in ipairs(sparks) do
            local vector=sparkVectors[i]
            Spark(t,vector.shatterX*dist,vector.shatterY*dist,5+(i%3)*3,8+(i%4)*3,disperse*.95)
        end
    elseif style=="pulse" then
        local beat=math.max(0,1-math.abs(p-.17)/.15)+math.max(0,1-math.abs(p-.43)/.14)
        scale=1+.23*beat*strength
        a=Envelope(p,.1,.76)
        local wave=p<.3 and p/.3 or math.min(1,(p-.3)/.36)
        Ring(p,Lerp(62,220,wave)*strength,math.max(0,1-wave)*.7)
        Flare(300,220,.58*beat)
    elseif style=="minimal" then
        scale=Lerp(.96,1,Ease(p/.13));a=Envelope(p,.13,.84)
    end
    MoveGlyph(x,y,scale,a)
end

    return {glyph=glyph,glow=glow,ring=ring,sparks=sparks,Font=Font,ResetLayers=ResetLayers,
        RenderPreset=RenderPreset}
end
local liveRenderer=NewGlyphRenderer(root)
local glyph,glow,ring,sparks=liveRenderer.glyph,liveRenderer.glow,liveRenderer.ring,liveRenderer.sparks
local Font,ResetLayers,RenderPreset=liveRenderer.Font,liveRenderer.ResetLayers,liveRenderer.RenderPreset
function V.CreateEmbeddedGlyph(parent)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetSize(480,240);frame:EnableMouse(false)
    local renderer=NewGlyphRenderer(frame)
    local previousStyle,previousValue,previousFont,previousMotion,previousConfig,previousContext
    local function FontKey(context,compact)
        return table.concat({Settings.GetCountdown(context,"duelCountdownFont") or "default",
            ns.Fonts.GetInterfacePath(),tostring(Settings.Get("fontScale")),tostring(Settings.Get("fontOutline")),
            tostring(ns.Fonts.Revision or 0),tostring(compact)},"|")
    end
    function frame.Paint(style,value,progress,showdown,config,context)
        context=context or (showdown and "showdown" or "countdown")
        local font,reduced=FontKey(context,false),Settings.Get("reduceMotion")
        if style~=previousStyle or value~=previousValue or font~=previousFont or reduced~=previousMotion or config~=previousConfig or context~=previousContext then
            renderer.Font(value,false,context);renderer.ResetLayers(style,value,config,context)
            previousStyle,previousValue,previousFont,previousMotion,previousConfig,previousContext=style,value,font,reduced,config,context
        end
        for _,t in ipairs(renderer.sparks) do t:SetShown(not Settings.Get("reduceMotion")) end
        if not Settings.Get("reduceMotion") then renderer.RenderPreset(progress,value=="FIGHT!",value) end
    end
    return frame
end

local function ApplyLayout()
    if not Settings.GetVisualLayout or not Settings.ClampVisualLayout then return end
    local x,y,scale
    if layoutDraft then x,y,scale=unpack(layoutDraft)
    else x,y,scale=Settings.GetVisualLayout("countdown") end
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    x,y,scale=Settings.ClampVisualLayout(x,y,scale,w,h,versusData and 736 or BASE_W,versusData and 300 or BASE_H)
    if not x then return end
    root:SetScale(scale);root:ClearAllPoints()
    root:SetPoint("CENTER",UIParent,"CENTER",(x-.5)*w/scale,(y-.5)*h/scale)
end
local function StopTimer()
    if timer then timer:Cancel();timer=nil end
end
local function StopEdgeLighting()
    Motion.Stop(edgeKey)
    if edgeFrame then edgeFrame:SetAlpha(0);edgeFrame:Hide() end
end
V.StopEdgeLighting=StopEdgeLighting
local function EdgeBlocked()
    return Settings.Get("duelIntroLighting")~=true or Settings.Get("reduceMotion")==true
        or Read(InCombatLockdown)~=false
        or ns.DuelBoundaryUI and Read(ns.DuelBoundaryUI.IsWarningVisible)==true
        or ns.DuelResult and Read(ns.DuelResult.IsVignetteVisible)==true
end
local EDGE_COLORS={
    ranked={.85,.49,.20,.32},
    showdown={1,.72,.31,.34},
    final={1,.79,.43,.43},
    unranked={.75,.58,.36,.25},
    tournament={.88,.65,.31,.30},
}
function V.GetIntroTint(kind,config)
    local c=EDGE_COLORS[kind]
    if not c then return nil end
    local _,fx,intensity
    if Settings.ResolveEffectColors then _,fx,intensity=Settings.ResolveEffectColors("intro",config,(kind=="ranked" or kind=="showdown") and kind or "countdown") end
    return fx or c,c[4]*(intensity or 1)
end
local function StartEdgeLighting(kind,seconds)
    if edgeSeen or not EDGE_COLORS[kind] then return end
    edgeSeen=true
    if not Settings.GetCountdown(activeContext,"duelCountdownVisual") or EdgeBlocked() or layoutDraft then return end
    if not edgeFrame then
        edgeFrame=CreateFrame("Frame","DuelsReimaginedIntroLighting",UIParent)
        edgeFrame:SetAllPoints(UIParent);edgeFrame:SetFrameStrata("LOW")
        edgeFrame:EnableMouse(false);edgeFrame:Hide()
        edgeTexture=edgeFrame:CreateTexture(nil,"BACKGROUND")
        edgeTexture:SetAllPoints(edgeFrame)
        edgeTexture:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelResultVignette.tga")
        if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Duel introduction lighting",edgeFrame) end
    end
    local c,alpha=V.GetIntroTint(kind)
    local span=math.min(.82,seconds)
    if span<.18 then return end
    local started=Now()
    edgeTexture:SetVertexColor(c[1],c[2],c[3],1)
    edgeFrame:SetAlpha(0);edgeFrame:Show()
    local blocked=false
    Motion.Value(edgeKey,0,1,span,function(_,v)
        if blocked or EdgeBlocked() then
            blocked=true;edgeFrame:SetAlpha(0);edgeFrame:Hide();return
        end
        local now=Now()
        local p=v==1 and 1 or started and now and math.max(0,math.min(1,(now-started)/span)) or v
        local u=p<.28 and p/.28 or (1-p)/.72
        u=math.max(0,math.min(1,u))
        edgeFrame:SetAlpha(alpha*u*u*(3-2*u))
        if p>=1 then edgeFrame:Hide() end
    end,"Countdown Effects",StopEdgeLighting)
end
local function Hide()
    Motion.Stop(animKey);StopEdgeLighting();root:Hide()
end
local function Clear(completed)
    local wasStudio=previewScenario~=nil or studioCountdownPreview==true
    StopTimer();Hide()
    if ns.CountdownAudio then
        ns.CountdownAudio.ResetCountdownSelection(preview==true,true)
        if preview then ns.CountdownAudio.Stop("countdownPreview")
        else ns.CountdownAudio.Stop("countdown");ns.CountdownAudio.Stop("fight") end
    end
    cycle,deadline,shown,preview,fightUntil,rankedAwait=nil,nil,nil,nil,nil,nil
    activeContext="countdown"
    rankedPreview,versusData=nil,nil
    introData,previewScenario,previewAudio,studioCountdownPreview=nil,nil,nil,nil
    if previewControl then previewControl:Hide() end
    edgeSeen,tournamentFinal=nil,nil
    if versus then versus:Hide() end
    tournamentFinish=nil;showdownFinish=nil;showdownRound=nil
    if wasStudio and ns.OptionsPreview then
        local ended=completed==true and ns.OptionsPreview.WorldPreviewFinished
            or completed~=true and ns.OptionsPreview.WorldPreviewCancelled
        if ended then ended("countdown") end
    end
end
local function Live(s,id)
    return s and s.scope=="LOCAL" and s.state=="accepted" and s.active and
        s.active.id==id and (s.active.kind=="standard" or s.active.kind=="unclassified") and
        not s.active.finishSeen and not s.active.result
end
-- Presentation only: use the frozen detector identities and the competitive
-- agreement state, not the current target or the player's preferred mode.
local SCENARIOS={
    unranked="UNRANKED DUEL",ranked="RANKED DUEL",placement="PLACEMENT MATCH",
    rivalry="RANKED DUEL",rematch="REMATCH",tournament="TOURNAMENT MATCH",
    final="CHAMPIONSHIP FINAL",showdown="SHOWDOWN",
}
function V.CinematicContext(scenario)
    if scenario=="ranked" or scenario=="placement" or scenario=="rivalry" or scenario=="rematch" then return "ranked" end
    return scenario=="showdown" and "showdown" or "countdown"
end
function V.UsesCinematic(context)
    return (context=="ranked" or context=="showdown") and ns.QuickDraw and ns.QuickDraw.Enabled(context) or false
end
local function Side(id,fallback,ranked)
    local m=id and (id.metadata or id) or {}
    local name=m.name or (id and (id.display or id.fullName)) or fallback
    if type(name)~="string" or #name>128 or #name==0 then name=Tr(fallback) end
    local class=type(m.class)=="string" and m.class:match("^[A-Z]+$") and m.class or nil
    local guid=id and id.guid
    local H=ns.DuelHUD
    local rank
    if ranked and H then
        rank=Read(H.CachedConfrontationRank,guid)
    end
    return {name=name,class=class,rank=rank}
end
local function RankedData()
    if preview or not cycle or not ns.CompetitiveLifecycle then return end
    local snap=Read(ns.DuelDetection.GetSnapshot)
    if not Live(snap,cycle) then return end
    local a=snap.active
    if a.duelMode~=nil or not a.player or not a.opponent then return end
    if a.kind~="standard" and not (a.kind=="unclassified" and a.direction=="outgoing" and a.rankedWidget==true) then return end
    if Read(ns.CompetitiveLifecycle.GetRankedCountdownCycle)~=cycle then return end
    local agreement=Read(ns.CompetitiveLifecycle.GetSnapshot)
    if not agreement or agreement.duelMode~="Ranked candidate" or
        agreement.duelReason~="candidate" or agreement.peerState~="accepted" then return end
    return {Side(a.player,"You",true),Side(a.opponent,"Opponent",true),title="RANKED DUEL"}
end
local function QuickData()
    local Q=ns.QuickDraw
    if preview then
        local scenario=previewScenario or rankedPreview and "ranked" or showdownRound and "showdown"
            or tournamentFinal and "final" or tournamentFinish and "tournament" or "unranked"
        return Q.Sample(scenario,showdownRound)
    end
    local s=Read(ns.DuelDetection.GetSnapshot)
    if not Live(s,cycle) then return end
    local a=s.active
    if not a.player or not a.opponent then return end
    local d
    if activeContext=="ranked" then
        d=RankedData()
        if not d then return end
    else
        if a.duelMode=="showdown" then
            if not showdownRound or a.showdownRound~=showdownRound or not a.showdownSession then return end
        elseif a.duelMode~="tournament" then return end
        d={Side(a.player,"You",false),Side(a.opponent,"Opponent",false)}
    end
    return Q.Live(d,s,Read)
end
local function PresentationData()
    if introData then return introData end
    if not ns.QuickDraw then return end
    if not V.UsesCinematic(activeContext) then
        if activeContext~="countdown" or not ns.QuickDraw.Enabled() then return end
        if preview then
            if not (tournamentFinish or tournamentFinal or previewScenario=="tournament") then return end
        else
            local snap=Read(ns.DuelDetection.GetSnapshot)
            if not Live(snap,cycle) or snap.active.duelMode~="tournament" then return end
        end
    end
    introData=QuickData()
    return introData
end

-- The same glyphs and stage clock drive the compact and standalone numbers.
local function NewIntro(parent,name)
    local face=ns.QuickDraw.New(parent,name)
    local mount=CreateFrame("Frame",nil,face)
    mount:SetSize(480,240);mount:SetScale(.31);mount:EnableMouse(false)
    mount:SetFrameLevel(face:GetFrameLevel()+24)
    local digits=NewGlyphRenderer(mount,true)
    local lastValue,lastStyle,lastConfig,lastContext,lastFont,lastStill,lastOutline,lastRevision,lastFace
    function face.PaintDigits(elapsed,progress,value,style,config,context)
        local still=Settings.Get("reduceMotion")==true
        face.Draw(elapsed,still,value==nil)
        mount:SetShown(value~=nil)
        if not value then return end
        local font=Settings.GetCountdown(context,"duelCountdownFont")
        local outline=Settings.Get("fontOutline")
        local path=font=="default" and Settings.Get("fontChoice") or font
        if path~=lastFace or value~=lastValue or style~=lastStyle or config~=lastConfig or context~=lastContext
            or still~=lastStill or font~=lastFont or outline~=lastOutline or ns.Fonts.Revision~=lastRevision then
            lastFace=path
            lastValue,lastStyle,lastConfig,lastContext=value,style,config,context
            lastFont,lastStill,lastOutline,lastRevision=font,still,outline,ns.Fonts.Revision
            -- Offset the thin stem optically, in the same units as the glyph.
            mount:ClearAllPoints();mount:SetPoint("CENTER",face.numberHalo,"CENTER",value=="1" and -8 or 0,0)
            digits.Font(value,true,context)
            digits.ResetLayers(style,value,config,context)
            for _,t in ipairs(digits.sparks) do t:SetShown(not still) end
            if still then digits.glow:SetAlpha(0);digits.ring:SetAlpha(0) end
        end
        if not still then digits.RenderPreset(math.max(0,math.min(1,progress)),false,value) end
    end
    return face
end
local function PaintVersus(data)
    versus=versus or NewIntro(root,"DuelsReimaginedConfrontation")
    versus.Bind(data)
end
function V.CreateEmbeddedRanked(parent)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetSize(1000,460);frame:EnableMouse(false)
    local face=NewIntro(frame)
    face:SetScale(1.3)
    local prior
    function frame.Paint(progress,value,style,config,scenario,context)
        scenario=scenario or "ranked"
        if scenario~=prior then
            local sample=ns.QuickDraw.Sample(scenario)
            if not sample then face:Hide();prior=nil;return end
            face.Bind(sample);prior=scenario
        end
        local n=tonumber(value)
        local elapsed=n and 3-n+(progress or .4) or .85
        face.PaintDigits(elapsed,progress or .4,value,style,config,context or V.CinematicContext(scenario))
    end
    return frame
end

local function ShowStage(value,seconds)
    local fight=value=="FIGHT!"
    local data
    if not fight then
        local ok,view=pcall(PresentationData)
        if ok then data=view end
    end
    if data then
        Motion.Stop(animKey)
        local ok=pcall(PaintVersus,data)
        if not ok then data=nil end
    end
    if not data then Hide();if versus then versus:Hide() end end
    versusData=data
    ApplyLayout()
    glyph:SetShown(not data)
    if not data then
        Font(value,false,activeContext)
        ResetLayers(selectedStyle,value,nil,activeContext)
    end
    root:Show()
    if not fight then
        -- Only the tournament final, Ranked and Showdown have edge lighting.
        StartEdgeLighting(tournamentFinal and "final" or data and V.UsesCinematic(activeContext) and activeContext,seconds)
    end
    if data then
        -- The three observed seconds share one continuous choreography.
        -- Number transitions retarget the same Motion key, not another clock.
        glyph:SetFrameLevel(root:GetFrameLevel()+24)
        glow:SetAlpha(0);ring:SetAlpha(0)
        for _,spark in ipairs(sparks) do spark:Hide() end
        local function Draw()
            local now=Now()
            local elapsed=now and deadline and math.max(0,3-(deadline-now)) or 3-(tonumber(value) or 3)
            versus.PaintDigits(elapsed,elapsed-(3-tonumber(value)),value,selectedStyle,nil,activeContext)
        end
        Draw()
        if not Settings.Get("reduceMotion") then
            local now=Now()
            local span=now and deadline and math.max(.02,deadline-now-math.max(0,(tonumber(value) or 1)-1)) or seconds
            Motion.Value(animKey,0,1,span,function()Draw()end,"Confrontation Effects",function()Clear(false)end)
        end
        return
    end
    glyph:SetFrameLevel(root:GetFrameLevel()+1)
    if Settings.Get("reduceMotion") then
        glyph:SetScale(1);glyph:SetAlpha(1);glow:SetAlpha(0);ring:SetAlpha(0)
        for _,t in ipairs(sparks) do t:Hide() end
        return
    end
    for _,t in ipairs(sparks) do t:Show() end
    local span=math.max(.06,seconds)
    local start=Now()
    RenderPreset(0,fight,value)
    -- Shared driver only. Wall clock gives stage-local keyframes even
    -- though the common numeric tween uses smooth easing.
    Motion.Value(animKey,0,1,span,function(_,v)
        local now=Now()
        local p=v==1 and 1 or start and now and math.max(0,math.min(1,(now-start)/span)) or v
        RenderPreset(p,fight,value)
        if v==1 then root:Hide() end
    end,"Countdown Effects",function()Clear(false)end)
end
local Tick
local function Arm(delay)
    StopTimer()
    if not C_Timer or type(C_Timer.NewTimer)~="function" then Clear();return end
    local armed
    armed=C_Timer.NewTimer(math.max(.02,delay),function() if timer~=armed then return end;timer=nil;Tick() end)
    timer=armed
end
Tick=function()
    local now=Now()
    if not now or not deadline then Clear();return end
    if rankedAwait then
        rankedAwait=nil
        if RankedData() then activeContext="ranked" end
        selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "impact"
    end
    if not preview and (not Settings.GetCountdown(activeContext,"duelCountdownVisual") or not Live(ns.DuelDetection.GetSnapshot(),cycle)) then Clear();return end
    if preview and Read(InCombatLockdown)==true then Clear();return end
    local remaining=deadline-now
    if remaining<=.012 then
        if shown=="FIGHT!" then
            -- The visual finishes at its original time. Let a longer voice
            -- or sword tail finish on the same bounded stage timer.
            if fightUntil and now<fightUntil then Hide();Arm(fightUntil-now);return end
            local editing=preview and layoutDraft
            local finish=tournamentFinish or showdownFinish
            Clear(true)
            if editing and ns.EditMode and ns.EditMode.IsActive() then ns.EditMode.RestoreSample() end
            if finish then finish() end
            return
        end
        -- Don't play an old fight cue after a long frame stall or reload.
        if remaining<-.5 then Clear();return end
        shown="FIGHT!";ShowStage(shown,.90)
        local duration=previewAudio~=false and ns.CountdownAudio and ns.CountdownAudio.PlayFight(preview==true,activeContext,true)
        fightUntil=duration and now+duration+.05 or nil
        Arm(.94)
        return
    end
    local stage=math.ceil(remaining-.012)
    if stage>3 then Hide();Arm(remaining-3);return end
    stage=math.max(1,stage)
    local nextIn=math.max(.02,remaining-(stage-1))
    if shown~=stage then
        -- Accept late agreement only for this cycle, on the next number.
        -- Never restart the timer or replay a cue.
        if not preview and activeContext=="countdown" and RankedData() then
            activeContext="ranked";introData=nil
            if not Settings.GetCountdown(activeContext,"duelCountdownVisual") then Clear();return end
            selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "impact"
        end
        shown=stage
        ShowStage(tostring(stage),math.min(.95,nextIn))
        if previewAudio~=false and ns.CountdownAudio then ns.CountdownAudio.Play(stage,preview==true,activeContext,true) end
    end
    Arm(nextIn)
end
local function ObservedFinal(s)
    local T=ns.TournamentSession
    if not s.active or s.active.duelMode~="tournament" or not T or Read(T.IsAssignedDuel,s)~=true then return false end
    local p=Read(T.GetProjection)
    local m=p and p.match
    return p and (p.scope=="PRIVATE_TEST" or p.scope=="TOURNAMENT") and p.role=="player" and not p.held
        and p.observedDuel==true and m and type(m.round)=="number"
        and type(m.roundCount)=="number" and m.roundCount>=1 and m.round==m.roundCount or false
end
local function Receive(s)
    if s.scope~="LOCAL" then return end
    if layoutDraft and (s.challenge or s.active or s.state~="idle") and ns.EditMode then
        ns.EditMode.Cancel(false)
    end
    if preview and (s.challenge or s.active or s.state~="idle") then Clear() end
    if cycle and not Live(s,cycle) then Clear() end
    if not s.active or not Live(s,s.active.id)
        or s.reason~="countdown_observed" then return end
    local count=s.active.countdown
    local event=s.trace and s.trace[#s.trace]
    local now=Now()
    if type(count)~="number" or count<0 or count>10 or count~=math.floor(count)
        or not event or event.cycle~=s.active.id or event.reason~="countdown_observed"
        or type(event.time)~="number" or not now or now-event.time>1 or event.time>now+.1 then return end
    local candidate=event.time+count
    if cycle~=s.active.id then
        Clear();cycle=s.active.id;deadline=candidate
        tournamentFinal=ObservedFinal(s)
        if s.active.duelMode=="showdown" and type(s.active.showdownRound)=="number" then
            activeContext="showdown"
            if Settings.GetCountdown(activeContext,"duelCountdownVisual") then showdownRound=s.active.showdownRound end
        elseif RankedData() then activeContext="ranked"
        elseif s.active.duelMode==nil and ns.CompetitiveLifecycle then
            local agreement=Read(ns.CompetitiveLifecycle.GetSnapshot)
            -- Detector listeners have no guaranteed order. Give the
            -- competitive owner one dispatch turn to freeze this cycle.
            rankedAwait=s.active.rankedWidget==true or agreement and agreement.requestedMode=="Ranked"
        end
        selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "impact"
    elseif not deadline or candidate<deadline then deadline=candidate end
    if rankedAwait then Arm(.02);return end
    if shown~="FIGHT!" then Tick() end
end
-- Layout editing uses the real renderer and a private temporary position.
function V.LayoutSize()
    if V.UsesCinematic("ranked") or V.UsesCinematic("showdown") then return 736,300 end
    return BASE_W,BASE_H
end
function V.SetLayoutDraft(x,y,scale)
    layoutDraft={x,y,scale};ApplyLayout()
end
function V.ShowLayoutSample()
    if not layoutDraft then return end
    Clear();ApplyLayout()
    if V.UsesCinematic("ranked") or V.UsesCinematic("showdown") then
        versusData=ns.QuickDraw.Sample("ranked")
        PaintVersus(versusData);ApplyLayout()
        versus.PaintDigits(.85,0,nil)
        glyph:SetAlpha(0);glow:SetAlpha(0);ring:SetAlpha(0)
        for _,t in ipairs(sparks) do t:Hide() end
        root:Show()
        return
    end
    selectedStyle=Settings.Get("duelCountdownStyle") or "impact"
    glyph:Show();Font("3");ResetLayers(selectedStyle,"3",nil,"countdown")
    for _,t in ipairs(sparks) do t:Hide() end
    root:Show()
end
function V.EndLayoutDraft()
    if not layoutDraft then return end
    Clear();layoutDraft=nil;ApplyLayout()
end
function V.Refresh(context)
    -- Do not replay a stage mid-duel or interrupt a different context.
    if context and context~=activeContext then return end
    Clear()
    if layoutDraft then V.ShowLayoutSample() end
end
local function ShowPreviewControl()
    if type(UISpecialFrames)~="table" then return end
    if not previewControl then
        previewControl=CreateFrame("Frame","DuelsReimaginedCinematicPreviewControl",UIParent)
        previewControl:SetSize(1,1);previewControl:SetPoint("CENTER",UIParent,"CENTER")
        previewControl:EnableMouse(false)
        previewControl:SetScript("OnHide",function()if previewScenario or studioCountdownPreview then Clear() end end)
        table.insert(UISpecialFrames,"DuelsReimaginedCinematicPreviewControl")
    end
    previewControl:Show()
end
local function LiveResultHeld()
    return ns.DuelResult and ns.DuelResult.BlocksNotifications and Read(ns.DuelResult.BlocksNotifications)==true
end
local function StartPreview(final,audible,studio,tournament)
    if LiveResultHeld() then return false,"Wait for the duel result to finish." end
    if not ready or not ns.Client.IsSupported() or not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Preview unavailable" end
    local s=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or s.state~="idle" or s.active or s.challenge then return false,"Finish combat or your duel first" end
    local now=Now();if not now then return false,"Preview unavailable" end
    Clear();preview=true;deadline=now+3;selectedStyle=Settings.Get("duelCountdownStyle") or "impact"
    tournamentFinal=final==true
    if tournament then tournamentFinish=tournament end
    if studio then
        studioCountdownPreview=true;previewAudio=audible~=false;ShowPreviewControl()
    end
    Tick()
    return true
end
function V.Preview(audible,studio)
    if studio then
        if layoutDraft or not Settings.GetCountdown("countdown","duelCountdownVisual")
            or (ns.EditMode and ns.EditMode.IsActive()) or (ns.ShowdownSession and ns.ShowdownSession.IsEngaged())
            or (ns.CompetitivePreview and ns.CompetitivePreview.IsActive())
            or (ns.ShowdownUI and ns.ShowdownUI.IsActive())
            or (ns.TournamentRegistration and ns.TournamentRegistration.PreviewHasBracket and ns.TournamentRegistration.PreviewHasBracket())
            or tournamentFinish then return false,"Preview unavailable" end
    end
    return StartPreview(false,audible,studio)
end
function V.PreviewRanked()
    if LiveResultHeld() then return false,"Wait for the duel result to finish." end
    if not ready or layoutDraft or not Settings.GetCountdown("ranked","duelCountdownVisual") or not ns.Client.IsSupported()
        or not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Countdown unavailable." end
    local snap=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or not snap or snap.state~="idle" or snap.active or snap.challenge then return false,"Finish combat or your duel first." end
    if ns.EditMode and ns.EditMode.IsActive() then return false,"Exit Edit Mode first." end
    local now=Now();if not now then return false,"Countdown unavailable." end
    Clear();preview=true;rankedPreview=true;deadline=now+3;activeContext="ranked"
    selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "impact"
    Tick()
    return true
end
-- Fullscreen solo test uses the same stage clock, renderer and audio owner.
-- No detector injection, storage, network, rating or achievement calls.
function V.PreviewCinematic(scenario,audible)
    if LiveResultHeld() then return false,"Wait for the duel result to finish." end
    if not SCENARIOS[scenario] or not ready or layoutDraft or not ns.Client.IsSupported()
        or not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Preview unavailable" end
    local s=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or not s or s.state~="idle" or s.active or s.challenge
        or (ns.EditMode and ns.EditMode.IsActive()) or (ns.ShowdownSession and ns.ShowdownSession.IsEngaged())
        or (ns.CompetitivePreview and ns.CompetitivePreview.IsActive())
        or (ns.ShowdownUI and ns.ShowdownUI.IsActive())
        or (ns.TournamentRegistration and ns.TournamentRegistration.PreviewHasBracket and ns.TournamentRegistration.PreviewHasBracket())
        or tournamentFinish then return false,"Finish combat or your duel first." end
    local context=V.CinematicContext(scenario)
    if not Settings.GetCountdown(context,"duelCountdownVisual") then return false,"Enable the duel countdown first." end
    local now=Now();if not now then return false,"Preview unavailable" end
    Clear();preview=true;previewScenario=scenario;previewAudio=audible~=false
    deadline=now+3;activeContext=context;tournamentFinal=scenario=="final"
    selectedStyle=Settings.GetCountdown(context,"duelCountdownStyle") or "impact"
    ShowPreviewControl()
    Tick();return true
end
function V.CancelCinematicPreview()
    if previewScenario or studioCountdownPreview then Clear();return true end
    return false
end
function V.PreviewShowdown(round,finish)
    if LiveResultHeld() then return false,"Wait for the duel result to finish." end
    if not ready or layoutDraft or tournamentFinish or not Settings.GetCountdown("showdown","duelCountdownVisual") or
        not ns.Client.IsSupported() or not C_Timer or not C_Timer.NewTimer then return false,"Countdown unavailable."end
    local s=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or s.state~="idle" or s.active or s.challenge then return false,"Finish combat or your duel first."end
    local now=Now();if not now then return false,"Countdown unavailable."end
    Clear();activeContext="showdown"
    showdownRound=round
    showdownFinish=type(finish)=="function" and finish or nil
    preview=true;deadline=now+3;selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "showdown";Tick()
    return true
end
function V.CancelShowdownPreview()if preview and showdownRound then Clear()end end
function V.IsTournamentPreviewRunning() return tournamentFinish~=nil end
function V.CancelTournamentPreview()
    if tournamentFinish then Clear() end
end
function V.PreviewTournament(finish,final)
    if type(finish)~="function" or tournamentFinish or layoutDraft or not Settings.Get("duelCountdownVisual") then return false,"Countdown unavailable." end
    local ok,why=StartPreview(final==true,nil,nil,finish)
    return ok,why
end
function V.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,timers=timer and 1 or 0,models=0,activeModels=0}
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        events:UnregisterEvent("PLAYER_LOGIN")
        ready=ns.Client.IsSupported()
        if ready then unsubscribe=ns.DuelDetection.Subscribe(Receive);ApplyLayout() end
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then ApplyLayout()
    elseif event=="PLAYER_ENTERING_WORLD" then Clear()
    elseif event=="PLAYER_REGEN_DISABLED" then
        StopEdgeLighting()
        if preview or versusData then Clear() end
    end
end)
