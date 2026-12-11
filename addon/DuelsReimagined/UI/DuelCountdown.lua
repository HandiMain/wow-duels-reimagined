local _,ns=...
-- Passive screen overlay. The detector remains the sole owner of duel state.
local Settings,Motion=ns.Settings,ns.Motion
local V={};ns.DuelCountdown=V
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local root=CreateFrame("Frame","DuelsReimaginedCountdown",UIParent)
root:SetSize(480,240);root:SetPoint("CENTER",UIParent,"CENTER",0,0)
root:SetFrameStrata("FULLSCREEN_DIALOG");root:EnableMouse(false);root:Hide()
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Duel countdown",root) end
local previewLabel=root:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
previewLabel:SetPoint("TOP",root,"BOTTOM",0,12)
previewLabel:SetText("COUNTDOWN PREVIEW");if ns.Localization then ns.Localization.Bind(previewLabel,"COUNTDOWN PREVIEW") end;previewLabel:Hide()
local animKey={}
local timer,cycle,deadline,shown,preview,ready,unsubscribe
local selectedStyle="impact"
local activeContext="countdown"
local fightUntil
local tournamentFinish,showdownFinish
local showdownRound,showdownTitle,showdownEmblem
local SetupShowdown
local layoutDraft
local versus,versusSides,versusData
local rankedPreview,rankedEntrance
local introData,previewScenario,previewAudio,previewControl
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
-- Shared renderer: independent region ownership, no duel state or audio.
local function NewGlyphRenderer(root)
    local selectedStyle="impact"
    local effectIntensity=1
    local showdownEmblem,showdownTitle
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
-- Display artwork uses Blizzard's fantasy font; Options controls remain
-- configurable. Layered real glyphs, not a flattened movie or text image.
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
    local size=value=="FIGHT!" and 100 or compact and 100 or 156
    -- These private display glyphs are not registered with Style/Theme.
    -- Resolve the player's explicit choice directly; never use the global
    -- theme or a provider's automatic font override (even as fallback).
    local key=Settings.GetCountdown(context,"duelCountdownFont") or "builtin:Morpheus"
    local original="Fonts\\MORPHEUS.TTF"
    local path=ns.Fonts.Resolve(key) or original
    local function Apply(face,pt)
        for _,f in ipairs(layers) do
            local ok,result=pcall(f.SetFont,f,face,pt,"OUTLINE")
            if not ok or not result then return false end
        end
        return true
    end
    if not Apply(path,size) then
        path=original
        if not Apply(path,size) then path="Fonts\\FRIZQT__.TTF";Apply(path,size) end
    end
    local display=value=="FIGHT!" and Tr("FIGHT!") or value
    for _,f in ipairs(layers) do f:SetText(display) end
    -- Preserve the approved Morpheus dimensions. Exceptionally wide
    -- alternate fonts fit within the original 440-unit lettering region.
    if path~=original or display~=value then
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
    glyph:SetScale(scale);glyph:SetAlpha(alpha)
    local shock=math.min(1,p/.65)
    local diameter=Lerp(55,fight and 365 or 285,shock)
    ring:SetSize(diameter,diameter);ring:SetAlpha((1-shock)*.74*effectIntensity)
    local flare=math.max(0,1-p/.38)
    glow:SetSize(fight and 440 or 320,fight and 240 or 210)
    glow:SetAlpha(flare*(fight and .69 or .48)*effectIntensity)
    for i,t in ipairs(sparks) do
        local q=math.max(0,math.min(1,(p-.1)/.65))
        local angle=(i-1)*math.pi*2/#sparks+.27
        local distance=Lerp(34,fight and 172 or 118,q)
        t:ClearAllPoints();t:SetPoint("CENTER",root,"CENTER",math.cos(angle)*distance,math.sin(angle)*distance)
        t:SetAlpha(p<.1 and 0 or (1-q)*.8*effectIntensity)
    end
end
-- One palette/choreography catalogue, same stage clock and motion owner.
-- Original Gladiator remains the exact approved renderer.
local palettes={
    slash={.32,1,.66}, forge={1,.39,.09}, arcane={.69,.43,1},
    thunder={.24,.63,1}, cinematic={1,.65,.79}, shatter={.49,.94,1},
    pulse={1,.22,.26}, minimal={.98,.98,.98},
}
local function MoveGlyph(x,y,scale,alpha)
    glyph:ClearAllPoints();glyph:SetPoint("CENTER",root,"CENTER",x,y)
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
        f:SetAlpha(style=="minimal" and i<5 and 0 or 1)
    end
    if color then front:SetShadowColor(color[1]*.2,color[2]*.2,color[3]*.2,1)
    else front:SetShadowColor(.27,.095,.015,1) end
    if effectColor then
        glow:SetVertexColor(effectColor[1],effectColor[2],effectColor[3],1)
        ring:SetVertexColor(effectColor[1],effectColor[2],effectColor[3],1)
    else glow:SetVertexColor(1,.44,.12,1);ring:SetVertexColor(1,.69,.27,1) end
    glow:ClearAllPoints();glow:SetPoint("CENTER",root,"CENTER")
    ring:ClearAllPoints();ring:SetPoint("CENTER",root,"CENTER")
    for _,t in ipairs(sparks) do
        if effectColor then t:SetColorTexture(effectColor[1],effectColor[2],effectColor[3],1)
        else t:SetColorTexture(1,.72,.32,1) end
        t:SetSize(3,3);t:SetAlpha(0)
    end
    glow:SetAlpha(0);ring:SetAlpha(0)
end
local function Spark(t,x,y,w,h,alpha)
    t:ClearAllPoints();t:SetPoint("CENTER",root,"CENTER",x,y)
    t:SetSize(w,h);t:SetAlpha(math.max(0,math.min(1,alpha))*effectIntensity)
end
local function Ring(p,size,alpha)
    ring:SetSize(size,size);ring:SetAlpha(math.max(0,alpha)*effectIntensity)
end
local function Flare(w,h,alpha)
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
        MoveGlyph(0,-12,(.91+.12*Ease(p/.18))*burst,a)
        Ring(p,2*radius,.8*(1-p));Flare(330*burst,130*burst,(1-p)*.6)
        for i,t in ipairs(sparks)do
            local theta=i*math.pi/6+p*1.6
            Spark(t,math.cos(theta)*radius,math.sin(theta)*radius,5,3,(1-p)*.8)
        end
        if showdownEmblem then showdownEmblem:SetAlpha(a);showdownTitle:SetAlpha(a)end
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
        for i,t in ipairs(sparks) do
            local drift=math.sin(i*2.7)*Lerp(20,125,q)
            Spark(t,drift,Lerp(-65,122,q)+(i%4)*11,3+(i%3),6,(1-q)*.93)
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
        for i,t in ipairs(sparks) do
            Spark(t,math.cos(i*2.4)*Lerp(20,145,q),math.sin(i*2.4)*Lerp(15,95,q),2,14,(1-q)*.87)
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
        for i,t in ipairs(sparks) do
            local angle=i*math.pi/6
            local dist=disperse*(fight and 185 or 145)
            Spark(t,math.cos(angle)*dist,math.sin(angle)*dist,5+(i%3)*3,8+(i%4)*3,disperse*.95)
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
        MoveGlyph=MoveGlyph,RenderPreset=RenderPreset,
        SetShowdown=function(emblem,title)showdownEmblem,showdownTitle=emblem,title end}
end
local liveRenderer=NewGlyphRenderer(root)
local glyph,glow,ring,sparks=liveRenderer.glyph,liveRenderer.glow,liveRenderer.ring,liveRenderer.sparks
local Font,ResetLayers,MoveGlyph,RenderPreset=liveRenderer.Font,liveRenderer.ResetLayers,liveRenderer.MoveGlyph,liveRenderer.RenderPreset
function V.CreateEmbeddedGlyph(parent)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetSize(480,240);frame:EnableMouse(false)
    local renderer=NewGlyphRenderer(frame)
    local title=frame:CreateFontString(nil,"OVERLAY")
    title:SetFont("Fonts\\MORPHEUS.TTF",23,"OUTLINE")
    title:SetPoint("TOP",frame,"TOP",0,-5);title:SetTextColor(1,.76,.35)
    local emblem=frame:CreateTexture(nil,"OVERLAY")
    emblem:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDArt.png")
    emblem:SetTexCoord(410.5/512,439.5/512,.5/512,29.5/512)
    emblem:SetSize(40,40);emblem:SetPoint("BOTTOM",title,"TOP",0,2)
    renderer.SetShowdown(emblem,title)
    local previousStyle,previousValue,previousFont,previousMotion,previousConfig,previousContext
    function frame.Paint(style,value,progress,showdown,config,context)
        context=context or (showdown and "showdown" or "countdown")
        local font,reduced=Settings.GetCountdown(context,"duelCountdownFont"),Settings.Get("reduceMotion")
        if style~=previousStyle or value~=previousValue or font~=previousFont or reduced~=previousMotion or config~=previousConfig or context~=previousContext then
            renderer.Font(value,false,context);renderer.ResetLayers(style,value,config,context)
            previousStyle,previousValue,previousFont,previousMotion,previousConfig,previousContext=style,value,font,reduced,config,context
        end
        title:SetText(Fmt("SHOWDOWN  ·  ROUND %d",1));title:SetAlpha(1);emblem:SetAlpha(1)
        title:SetShown(showdown==true);emblem:SetShown(showdown==true)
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
    x,y,scale=Settings.ClampVisualLayout(x,y,scale,w,h,versusData and 840 or BASE_W,versusData and 460 or BASE_H)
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
    end)
end
local function Hide()
    Motion.Stop(animKey);StopEdgeLighting();root:Hide()
end
local function Clear()
    StopTimer();Hide()
    if ns.CountdownAudio then ns.CountdownAudio.Stop("countdown");ns.CountdownAudio.Stop("fight") end
    cycle,deadline,shown,preview,fightUntil=nil,nil,nil,nil,nil
    activeContext="countdown"
    rankedPreview,rankedEntrance,versusData=nil,nil,nil
    introData,previewScenario,previewAudio=nil,nil,nil
    if previewControl then previewControl:Hide() end
    edgeSeen,tournamentFinal=nil,nil
    if versus then versus:Hide() end
    tournamentFinish=nil;showdownFinish=nil;showdownRound=nil
    if showdownTitle then showdownTitle:Hide();showdownEmblem:Hide()end
    previewLabel:SetText(Tr("COUNTDOWN PREVIEW"))
    previewLabel:ClearAllPoints();previewLabel:SetPoint("TOP",root,"BOTTOM",0,12)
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
local function RankSample(rating,placement)
    local rules=ns.SeasonRules
    if not rules or not rules.Rank then return nil end
    return rules.Rank(rating,placement and 0 or rules.PLACEMENT_CREDIT,placement and 0 or rules.MIN_RIVALS)
end
local function SampleData(scenario,livePlayer)
    scenario=SCENARIOS[scenario] and scenario or "ranked"
    local a={name="Shadowweaver",class="PRIEST"}
    local b={name="Ironblade",class="WARRIOR"}
    if livePlayer then
        local identity=ns.Group and Read(ns.Group.ReadCompetitiveIdentity,"player")
        if type(identity)=="table" then
            a.name=type(identity.name)=="string" and identity.name or a.name
            a.class=type(identity.class)=="string" and identity.class or a.class
        else
            local name=Read(UnitName,"player")
            if type(name)=="string" then a.name=name end
        end
        a.guid=type(identity)=="table" and identity.guid or nil
    end
    local ranked=scenario=="ranked" or scenario=="placement" or scenario=="rivalry" or scenario=="rematch"
    if ranked then
        a.rating="1840";b.rating="1865"
        a.rank=RankSample(1840,scenario=="placement");b.rank=RankSample(1865,false)
    end
    local data={a,b,title=SCENARIOS[scenario],short=scenario=="rematch"}
    if scenario=="rivalry" then data.subtitle=Tr("THE RIVALRY CONTINUES");data.detail=Fmt("Sample history: %d - %d",7,5)
    elseif scenario=="rematch" then data.subtitle=Tr("THE REMATCH")
    elseif scenario=="showdown" then data.subtitle=Fmt("ROUND %d",1)
    elseif scenario=="final" then data.subtitle=Tr("GRAND FINAL") end
    return data
end
local function Side(id,fallback,ranked)
    local m=id and (id.metadata or id) or {}
    local name=m.name or (id and (id.display or id.fullName)) or fallback
    if type(name)~="string" or #name>128 or #name==0 then name=Tr(fallback) end
    local class=type(m.class)=="string" and m.class:match("^[A-Z]+$") and m.class or nil
    local guid=id and id.guid
    local H=ns.DuelHUD
    local rating,rank
    if ranked and H then
        rating=Read(H.CachedConfrontationRating,guid)
        rank=Read(H.CachedConfrontationRank,guid)
    end
    return {name=name,class=class,rating=rating,rank=rank,guid=guid}
end
local function RankedData()
    if rankedPreview then return SampleData("ranked") end
    if preview or not cycle or not ns.CompetitiveLifecycle then return end
    local snap=Read(ns.DuelDetection.GetSnapshot)
    if not Live(snap,cycle) then return end
    local a=snap.active
    if a.duelMode~=nil or a.kind=="death_duel" then return end
    local agreement=Read(ns.CompetitiveLifecycle.GetSnapshot)
    if not agreement or agreement.duelMode~="Ranked candidate" or
        agreement.duelReason~="candidate" or agreement.peerState~="accepted" then return end
    return {Side(a.player,"You",true),Side(a.opponent,"Opponent",true),title="RANKED DUEL"}
end
local function PresentationData()
    if introData then return introData end
    local data
    if previewScenario then data=SampleData(previewScenario,true)
    elseif rankedPreview then data=SampleData("ranked")
    elseif preview then
        -- Legacy countdown-only previews keep their existing behavior.
        if showdownRound then data=SampleData("showdown");data.subtitle=Fmt("ROUND %d",showdownRound) end
    else
        local snap=Read(ns.DuelDetection.GetSnapshot)
        if not Live(snap,cycle) then return nil end
        local a=snap.active
        if a.kind~="standard" or not a.player or not a.opponent then return nil end
        if activeContext=="ranked" then data=RankedData() end
        if not data then
            local title=a.duelMode=="showdown" and "SHOWDOWN" or a.duelMode=="tournament" and
                (tournamentFinal and "CHAMPIONSHIP FINAL" or "TOURNAMENT MATCH") or "DUEL"
            data={Side(a.player,"You",false),Side(a.opponent,"Opponent",false),title=title}
        end
        if data[1].rank and data[1].rank.provisional then data.title="PLACEMENT MATCH" end
        if showdownRound then data.subtitle=Fmt("ROUND %d",showdownRound)
        elseif a.duelMode~="tournament" then
            local H=ns.DuelHUD
            if H and H.CachedConfrontationHistory then
                local ok,row,known=pcall(H.CachedConfrontationHistory,a.opponent.guid)
                if ok and known then
                    if row and type(row.total)=="number" and row.total>0 then
                        local now=Read(GetServerTime)
                        data.short=type(now)=="number" and type(row.last)=="number" and now>=row.last and now-row.last<=120
                        data.subtitle=Tr(data.short and "THE REMATCH" or row.total>=5 and "THE RIVALRY CONTINUES" or "FAMILIAR OPPONENT")
                        if type(row.wins)=="number" and type(row.losses)=="number" then data.detail=Fmt("Local history: %d - %d",row.wins,row.losses) end
                    elseif not row then data.subtitle=Tr("FIRST ENCOUNTER") end
                end
            end
        end
    end
    introData=data
    return data
end

-- One passive composition: independently drawn ground, portraits, text and
-- bronze accents. The normal countdown remains the sole time owner.
local VS_ATLAS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDArt.png"
local VS_MASK="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPortraitMask.png"
local VS_SOFT="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga"
local VS_EMBLEMS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RecordNotificationEmblems.png"
local VS_COLORS={PRIEST={.74,.44,1},WARRIOR={.86,.48,.20},MAGE={.30,.72,1},
    WARLOCK={.65,.42,.90},ROGUE={1,.86,.27},DRUID={1,.49,.18},
    HUNTER={.51,.79,.33},PALADIN={1,.54,.75},SHAMAN={.24,.48,1},
    DEATHKNIGHT={.83,.13,.23},MONK={.24,.90,.63},DEMONHUNTER={.68,.37,.87},
    EVOKER={.27,.68,.62}}
local VS_NAMES={DEATHKNIGHT="Death Knight",DEMONHUNTER="Demon Hunter"}
local function NewVersusRenderer(root,name)
    local versus,versusSides,lastData
local function BuildVersus()
    if versus then return end
    local f=CreateFrame("Frame",name,root)
    f:SetSize(820,300);f:SetPoint("CENTER",root,"CENTER",0,68)
    f:EnableMouse(false);f:Hide()
    local function Text(parent,value,size,x,y,w,height,color,font)
        local label=parent:CreateFontString(nil,"OVERLAY")
        label:SetFont(font or "Fonts\\FRIZQT__.TTF",size,"")
        if ns.Localization then ns.Localization.Bind(label,value) else label:SetText(value) end;label:SetTextColor(unpack(color or {1,.86,.64}))
        label:SetShadowColor(0,0,0,.92);label:SetShadowOffset(1,-1)
        label:SetPoint("CENTER",parent,"CENTER",x,y);label:SetSize(w,height)
        label:SetJustifyH("CENTER");label:SetWordWrap(false)
        return label
    end
    -- The existing alpha-feathered texture fades on all four edges,
    -- including on clients without the newer gradient API.
    local function Soft(parent,layer,w,h,x,y,r,g,b,alpha)
        local tex=parent:CreateTexture(nil,layer)
        tex:SetTexture(VS_SOFT);tex:SetSize(w,h)
        tex:SetPoint("CENTER",parent,"CENTER",x,y)
        tex:SetVertexColor(r,g,b,1);tex:SetAlpha(alpha)
        return tex
    end
    -- Original layered composition: no foreign addon art, camera changes or
    -- protected frame manipulation. The existing rank art stays authoritative.
    local function Strip(parent,w,h,x,y,r,g,b,a)
        local tex=parent:CreateTexture(nil,"BORDER")
        tex:SetColorTexture(r,g,b,a);tex:SetSize(w,h)
        tex:SetPoint("CENTER",parent,"CENTER",x,y)
        return tex
    end
    Soft(f,"BACKGROUND",460,130,0,131,.018,.014,.010,.95)
    Soft(f,"BACKGROUND",320,2,-206,124,.74,.51,.25,.70)
    Soft(f,"BACKGROUND",320,2,206,124,.74,.51,.25,.70)
    local title=Text(f,"",27,0,127,470,34,{1,.85,.58},"Fonts\\MORPHEUS.TTF")
    local subtitle=Text(f,"",12,0,98,460,20,{.93,.80,.58})
    local detail=Text(f,"",11,0,-117,400,19,{.85,.78,.62},"Fonts\\ARIALN.TTF")
    f.title,f.subtitle,f.detail=title,subtitle,detail
    local swords=f:CreateTexture(nil,"OVERLAY")
    swords:SetTexture(VS_EMBLEMS);swords:SetTexCoord(.5/512,127.5/512,.5/512,127.5/512)
    swords:SetSize(54,54);swords:SetPoint("CENTER",f,"CENTER",0,168)
    -- The existing clash animation is anchored to the old 104px emblem.
    -- Preserve its renderer contract with a passive host at the new offset.
    local clashHost=CreateFrame("Frame",nil,f);clashHost:SetAllPoints(f)
    clashHost:EnableMouse(false);clashHost:ClearAllPoints()
    clashHost:SetSize(1,1);clashHost:SetPoint("CENTER",f,"CENTER",0,64)
    if ns.VersusClash then f.clash=ns.VersusClash.New(clashHost,swords) end
    Soft(f,"BACKGROUND",154,172,0,-12,.85,.54,.19,.40)
    local vsText=Text(f,"VS",72,0,-14,138,94,{1,.77,.40},"Fonts\\MORPHEUS.TTF")
    local logo=f:CreateTexture(nil,"ARTWORK")
    logo:SetSize(152,152);logo:SetPoint("CENTER",f,"CENTER",0,-14)
    local loaded=logo:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ShowdownVS.png")
    vsText:SetShown(loaded==false);logo:SetShown(loaded~=false)
    f.vsText,f.logo=vsText,logo
    local sides={}
    for i=1,2 do
        local direction=i==1 and -1 or 1
        local side=CreateFrame("Frame",nil,f);side:SetSize(318,264);side:EnableMouse(false)
        side:SetPoint("CENTER",f,"CENTER",direction*213,-12)
        local shade=Soft(side,"BACKGROUND",360,270,0,28,.045,.035,.035,.86)
        local accent=Soft(side,"BORDER",350,248,0,26,1,1,1,.48)
        local portrait=side:CreateTexture(nil,"ARTWORK")
        portrait:SetSize(164,164);portrait:SetPoint("CENTER",side,"CENTER",0,44)
        if side.CreateMaskTexture and portrait.AddMaskTexture then
            pcall(function()
                local mask=side:CreateMaskTexture()
                mask:SetTexture(VS_MASK,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
                mask:SetAllPoints(portrait);portrait:AddMaskTexture(mask)
            end)
        end
        local rim=side:CreateTexture(nil,"OVERLAY")
        local x=i==1 and 342 or 396
        rim:SetTexture(VS_ATLAS);rim:SetTexCoord((x+.5)/512,(x+47.5)/512,238.5/512,285.5/512)
        rim:SetSize(174,174);rim:SetPoint("CENTER",portrait,"CENTER")
        rim:SetVertexColor(.88,.77,.57,1)
        local plate=CreateFrame("Frame",nil,side)
        plate:SetSize(302,66);plate:SetPoint("CENTER",side,"CENTER",0,-64)
        plate:SetFrameLevel(side:GetFrameLevel()+5);plate:EnableMouse(false)
        Strip(plate,302,66,0,0,.020,.017,.014,.93)
        Strip(plate,302,1,0,33,.76,.53,.26,.88)
        Strip(plate,302,1,0,-33,.51,.34,.17,.80)
        local icon=plate:CreateTexture(nil,"ARTWORK")
        icon:SetSize(38,38);icon:SetPoint("CENTER",plate,"CENTER",direction*124,0)
        local name=Text(plate,"",24,-direction*12,12,216,29,{.98,.94,.87},"Fonts\\MORPHEUS.TTF")
        local class=Text(plate,"",13,-direction*12,-15,216,20,{.82,.79,.73},"Fonts\\ARIALN.TTF")
        local rating=Text(side,"",16,18,-116,200,22,{1,.78,.42})
        local rankLabel=Text(side,"",13,18,-96,200,19,{.94,.87,.72})
        local badge
        if ns.CompetitiveUI and ns.CompetitiveUI.CreateRankEmblem then
            badge=ns.CompetitiveUI.CreateRankEmblem(side,52,false)
            badge:SetPoint("CENTER",side,"CENTER",-105,-105);badge:Hide()
        end
        sides[i]={frame=side,shade=shade,energy=accent,portrait=portrait,rim=rim,icon=icon,
            name=name,class=class,rating=rating,rankLabel=rankLabel,badge=badge}
    end
    versus,versusSides=f,sides
end
local function PaintPortrait(texture,data)
    texture:SetTexCoord(0,1,0,1)
    texture:SetTexture(nil)
    -- Only a unit whose accessible GUID matches the frozen identity may
    -- supply a portrait. Restricted/missing units use a class emblem.
    if type(data.guid)=="string" and type(SetPortraitTexture)=="function" then
        for _,unit in ipairs({"player","target","focus","mouseover"}) do
            local guid=Read(UnitGUID,unit)
            if type(guid)=="string" and guid==data.guid then
                local ok=pcall(SetPortraitTexture,texture,unit)
                if ok then return end
            end
        end
    end
    local coords=CLASS_ICON_TCOORDS and data.class and CLASS_ICON_TCOORDS[data.class]
    if type(coords)=="table" then
        texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        texture:SetTexCoord(unpack(coords))
    else
        local path=data.class and "Interface\\Icons\\ClassIcon_"..data.class or "Interface\\Icons\\INV_Misc_QuestionMark"
        texture:SetTexture(path)
    end
end
local function ModelUnit(data)
    if type(data.guid)~="string" then return nil end
    for _,unit in ipairs({"player","target","focus","mouseover"}) do
        if Read(UnitGUID,unit)==data.guid then return unit end
    end
end
local function PaintModel(side,data)
    if side.model then side.model:Hide() end
    side.portrait:Show();side.rim:Show()
    local unit=ModelUnit(data)
    if not unit or Read(InCombatLockdown)~=false then return end
    if not side.model then
        local ok,model=pcall(CreateFrame,"PlayerModel",nil,side.frame)
        if not ok or not model then return end
        model:SetSize(252,218);model:SetPoint("CENTER",side.frame,"CENTER",0,49)
        model:SetFrameLevel(side.frame:GetFrameLevel()+2);model:EnableMouse(false)
        model:Hide();side.model=model
    end
    local model=side.model
    if type(model.SetUnit)~="function" then return end
    local ok=pcall(function()
        if model.ClearModel then model:ClearModel() end
        model:SetUnit(unit)
        if model.SetPortraitZoom then model:SetPortraitZoom(.62) end
        if model.SetRotation then model:SetRotation(0) end
    end)
    if ok then
        model:Show()
        -- Keep the portrait fallback unless a loaded model is observable.
        local file=Read(model.GetModelFileID,model)
        if type(file)=="number" and file>0 then
            side.portrait:Hide();side.rim:Hide()
        end
    end
end
local function PaintVersus(data)
    BuildVersus()
    if versus.clash then versus.clash.Reset() end
    if lastData==data then
        for i,side in ipairs(versusSides) do
            side.energy:SetAlpha(.48)
            side.frame:ClearAllPoints();side.frame:SetPoint("CENTER",versus,"CENTER",i==1 and -213 or 213,-12)
        end
        versus:SetAlpha(1);versus:Show();return
    end
    lastData=data
    versus.title:SetText(Tr(data.title or "RANKED DUEL"))
    versus.subtitle:SetText(data.subtitle or "")
    versus.detail:SetText(data.detail or "")
    for i,v in ipairs(data) do
        local side=versusSides[i]
        side.name:SetText(v.name)
        local class=v.class
        PaintPortrait(side.portrait,v)
        PaintPortrait(side.icon,{class=v.class})
        PaintModel(side,v)
        local label=class and (VS_NAMES[class] or class:sub(1,1)..class:sub(2):lower()) or "Class unknown"
        side.class:SetText(Tr(label))
        side.rating:SetText(v.rating and tostring(v.rating) or "")
        side.rankLabel:SetText(v.rank and Tr(v.rank.label or v.rank.name or "") or "")
        if side.badge then side.badge:SetShown(v.rank~=nil);if v.rank then side.badge.Paint(v.rank) end end
        local color=VS_COLORS[class] or {1,.72,.35}
        side.shade:SetVertexColor(.028+color[1]*.09,.025+color[2]*.09,.025+color[3]*.09,1)
        side.energy:SetVertexColor(color[1],color[2],color[3],1);side.energy:SetAlpha(.48)
        side.frame:SetAlpha(1)
        side.frame:ClearAllPoints()
        side.frame:SetPoint("CENTER",versus,"CENTER",i==1 and -213 or 213,-12)
    end
    versus:SetAlpha(1);versus:Show()
end

    return function(data)
        PaintVersus(data)
        return versus,versusSides
    end
end
local liveVersus=NewVersusRenderer(root,"DuelsReimaginedConfrontation")
local function PaintVersus(data)
    versus,versusSides=liveVersus(data)
end
function V.CreateEmbeddedRanked(parent)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetSize(840,380);frame:EnableMouse(false)
    local scene=NewVersusRenderer(frame)
    local result,numberHost,numberRenderer,lastValue,lastStyle,lastConfig,lastFont,lastMotion,lastScenario,lastContext
    function frame.Paint(progress,value,style,config,scenario,context)
        scenario=scenario or "ranked";context=context or "ranked"
        if not result or lastScenario~=scenario then
            result=scene(SampleData(scenario))
            lastScenario=scenario
        end
        result:SetShown(value~="1" and value~="FIGHT!" and not (scenario=="rematch" and value=="2"))
        if value then
            if not numberHost then
                numberHost=CreateFrame("Frame",nil,frame);numberHost:SetAllPoints(frame);numberHost:EnableMouse(false)
                numberRenderer=NewGlyphRenderer(numberHost)
            end
            result:ClearAllPoints();result:SetPoint("CENTER",frame,"CENTER",0,15)
            numberHost:Show()
            local font,motion=Settings.GetCountdown(context,"duelCountdownFont"),Settings.Get("reduceMotion")
            if value~=lastValue or style~=lastStyle or config~=lastConfig or font~=lastFont or motion~=lastMotion or context~=lastContext then
                numberRenderer.Font(value,result:IsShown(),context);numberRenderer.ResetLayers(style or "impact",value,config,context)
                lastValue,lastStyle,lastConfig,lastFont,lastMotion,lastContext=value,style,config,font,motion,context
            end
            numberRenderer.MoveGlyph(0,result:IsShown() and -160 or 0,result:IsShown() and .72 or 1,1)
            for _,t in ipairs(numberRenderer.sparks)do t:Hide()end
        else
            if numberHost then numberHost:Hide()end
            result:ClearAllPoints();result:SetPoint("CENTER",frame,"CENTER",0,-18)
        end
        local p=progress or 1
        result:SetAlpha(Settings.Get("reduceMotion") and 1 or (value=="2" and .72 or .70+.30*math.min(1,p*3)))
        if result.clash then
            if Settings.Get("reduceMotion") or p>=1 then result.clash.Reset() else result.clash.Draw(p) end
        end
    end
    return frame
end
local function ShowStage(value,seconds)
    Hide()
    local fight=value=="FIGHT!"
    local data=not fight and PresentationData() or nil
    if value=="1" or (data and data.short and value=="2") then data=nil end
    if data then
        local ok=pcall(PaintVersus,data)
        if not ok then data=nil end
    end
    versusData=data
    if not data and versus then versus:Hide() end
    ApplyLayout();Font(value,data~=nil,activeContext);ResetLayers(selectedStyle,value,nil,activeContext)
    if showdownRound and showdownTitle then
        showdownTitle:SetAlpha(data and 0 or 1);showdownEmblem:SetAlpha(data and 0 or 1)
    end
    previewLabel:ClearAllPoints()
    if data then previewLabel:SetPoint("CENTER",root,"CENTER",0,-192)
    else previewLabel:SetPoint("TOP",root,"BOTTOM",0,12) end
    previewLabel:SetShown(preview==true and not layoutDraft)
    root:Show()
    if not fight then
        StartEdgeLighting(tournamentFinal and "final" or (showdownRound or previewScenario=="showdown") and "showdown"
            or activeContext=="ranked" and data and "ranked"
            or data and (data.title=="TOURNAMENT MATCH" and "tournament" or "unranked"),seconds)
    end
    if data then
        -- The detector owns all three seconds. Reveal at 3, fade at 2,
        -- hand the centre back to the existing countdown at 1.
        local firstEntrance=not rankedEntrance
        rankedEntrance=true
        MoveGlyph(0,-144,.72,1)
        for _,t in ipairs(sparks) do t:Hide() end
        versus:SetAlpha(value=="2" and not Settings.Get("reduceMotion") and .72 or 1)
        if firstEntrance and not Settings.Get("reduceMotion") then
            local clash=seconds>=.28 and versus.clash or nil
            local span=math.min(clash and .68 or .18,seconds)
            local function Enter(_,p)
                if Settings.Get("reduceMotion") then
                    versus:SetAlpha(1);if clash then clash.Reset() end;return
                end
                versus:SetAlpha(.70+.30*math.min(1,p*3))
                for _,side in ipairs(versusSides) do side.energy:SetAlpha(.48+.15*math.sin(math.pi*p)) end
                if clash then clash.Draw(p) end
            end
            Enter(nil,0);Motion.Value(animKey,0,1,span,Enter)
        elseif value=="2" and not Settings.Get("reduceMotion") then
            local start=Now()
            Motion.Value(animKey,0,1,math.max(.06,seconds),function(_,v)
                local now=Now()
                local p=v==1 and 1 or start and now and math.max(0,math.min(1,(now-start)/math.max(.06,seconds))) or v
                if Settings.Get("reduceMotion") then versus:SetAlpha(1);return end
                versus:SetAlpha(.72*(1-p))
                for i,side in ipairs(versusSides) do
                    local direction=i==1 and -1 or 1
                    side.frame:ClearAllPoints()
                    side.frame:SetPoint("CENTER",versus,"CENTER",direction*(213+24*p),-12)
                end
            end)
        end
        return
    end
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
    end)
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
            Clear()
            if editing and ns.EditMode and ns.EditMode.IsActive() then ns.EditMode.RestoreSample() end
            if finish then finish() end
            return
        end
        -- Don't play an old fight cue after a long frame stall or reload.
        if remaining<-.5 then Clear();return end
        shown="FIGHT!";ShowStage(shown,.90)
        local duration=(not previewScenario or previewAudio~=false) and ns.CountdownAudio and ns.CountdownAudio.PlayFight(false,activeContext)
        fightUntil=duration and now+duration+.05 or nil
        Arm(.94)
        return
    end
    local stage=math.ceil(remaining-.012)
    if stage>3 then Hide();Arm(remaining-3);return end
    stage=math.max(1,stage)
    local nextIn=math.max(.02,remaining-(stage-1))
    if shown~=stage then
        shown=stage
        ShowStage(tostring(stage),math.min(.95,nextIn))
        if (not previewScenario or previewAudio~=false) and ns.CountdownAudio then ns.CountdownAudio.Play(stage,false,activeContext) end
    end
    Arm(nextIn)
end
local function ObservedFinal(s)
    local T=ns.TournamentSession
    if not s.active or s.active.duelMode~="tournament" or not T or Read(T.IsAssignedDuel,s)~=true then return false end
    local p=Read(T.GetProjection)
    local m=p and p.match
    return p and p.scope=="PRIVATE_TEST" and p.role=="player" and not p.held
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
            if Settings.GetCountdown(activeContext,"duelCountdownVisual") then SetupShowdown(s.active.showdownRound) end
        elseif RankedData() then activeContext="ranked" end
        selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "impact"
    elseif not deadline or candidate<deadline then deadline=candidate end
    if shown~="FIGHT!" then Tick() end
end
-- Layout editing uses the real renderer and a private temporary position.
function V.LayoutSize() return BASE_W,BASE_H end
function V.SetLayoutDraft(x,y,scale)
    layoutDraft={x,y,scale};ApplyLayout()
end
function V.ShowLayoutSample()
    if not layoutDraft then return end
    Clear();ApplyLayout()
    selectedStyle=Settings.Get("duelCountdownStyle") or "impact"
    Font("3");ResetLayers(selectedStyle)
    previewLabel:Hide()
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
local function StartPreview(final)
    if not ready or not ns.Client.IsSupported() or not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Preview unavailable" end
    local s=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or s.state~="idle" or s.active or s.challenge then return false,"Finish combat or your duel first" end
    local now=Now();if not now then return false,"Preview unavailable" end
    Clear();preview=true;deadline=now+3;selectedStyle=Settings.Get("duelCountdownStyle") or "impact"
    tournamentFinal=final==true
    if tournamentFinal then previewLabel:SetText(Tr("LOCAL TEST - TOURNAMENT FINAL")) end
    Tick()
    return true
end
function V.Preview() return StartPreview(false) end
function V.PreviewRanked()
    if not ready or layoutDraft or not Settings.GetCountdown("ranked","duelCountdownVisual") or not ns.Client.IsSupported()
        or not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Countdown unavailable." end
    local snap=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or not snap or snap.state~="idle" or snap.active or snap.challenge then return false,"Finish combat or your duel first." end
    if ns.EditMode and ns.EditMode.IsActive() then return false,"Exit Edit Mode first." end
    local now=Now();if not now then return false,"Countdown unavailable." end
    Clear();preview=true;rankedPreview=true;deadline=now+3;activeContext="ranked"
    selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "impact"
    previewLabel:SetText(Tr("RANKED PREVIEW - SIMULATED"));Tick()
    return true
end
-- Fullscreen solo test uses the same stage clock, renderer and audio owner.
-- No detector injection, storage, network, rating or achievement calls.
function V.PreviewCinematic(scenario,audible)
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
    previewLabel:SetText(Tr("SHOWDOWN PREVIEW - SIMULATED"))
    if type(UISpecialFrames)=="table" then
        if not previewControl then
            previewControl=CreateFrame("Frame","DuelsReimaginedCinematicPreviewControl",UIParent)
            previewControl:SetSize(1,1);previewControl:SetPoint("CENTER",UIParent,"CENTER")
            previewControl:EnableMouse(false)
            previewControl:SetScript("OnHide",function()if previewScenario then Clear() end end)
            table.insert(UISpecialFrames,"DuelsReimaginedCinematicPreviewControl")
        end
        previewControl:Show()
    end
    Tick();return true
end
function V.CancelCinematicPreview()
    if previewScenario then Clear();return true end
    return false
end
SetupShowdown=function(round)
    if not showdownTitle then
        showdownTitle=root:CreateFontString(nil,"OVERLAY")
        showdownTitle:SetFont("Fonts\\MORPHEUS.TTF",23,"OUTLINE")
        showdownTitle:SetPoint("TOP",root,"TOP",0,-5);showdownTitle:SetTextColor(1,.76,.35)
        showdownEmblem=root:CreateTexture(nil,"OVERLAY")
        showdownEmblem:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDArt.png")
        showdownEmblem:SetTexCoord(410.5/512,439.5/512,.5/512,29.5/512)
        showdownEmblem:SetSize(40,40);showdownEmblem:SetPoint("BOTTOM",showdownTitle,"TOP",0,2)
    end
    liveRenderer.SetShowdown(showdownEmblem,showdownTitle)
    showdownRound=round;showdownTitle:SetText(Fmt("SHOWDOWN  ·  ROUND %d",round))
    showdownTitle:SetAlpha(1);showdownEmblem:SetAlpha(1);showdownTitle:Show();showdownEmblem:Show()
end
function V.PreviewShowdown(round,finish)
    if not ready or layoutDraft or tournamentFinish or not Settings.GetCountdown("showdown","duelCountdownVisual") or
        not ns.Client.IsSupported() or not C_Timer or not C_Timer.NewTimer then return false,"Countdown unavailable."end
    local s=ns.DuelDetection.GetSnapshot()
    if Read(InCombatLockdown)~=false or s.state~="idle" or s.active or s.challenge then return false,"Finish combat or your duel first."end
    local now=Now();if not now then return false,"Countdown unavailable."end
    Clear();activeContext="showdown"
    SetupShowdown(round)
    showdownFinish=type(finish)=="function" and finish or nil
    preview=true;deadline=now+3;selectedStyle=Settings.GetCountdown(activeContext,"duelCountdownStyle") or "showdown";previewLabel:SetText(Tr("SHOWDOWN PREVIEW - SIMULATED"));Tick()
    return true
end
function V.CancelShowdownPreview()if preview and showdownRound then Clear()end end
function V.IsTournamentPreviewRunning() return tournamentFinish~=nil end
function V.CancelTournamentPreview()
    if tournamentFinish then Clear() end
end
function V.PreviewTournament(finish,final)
    if type(finish)~="function" or tournamentFinish or layoutDraft or not Settings.Get("duelCountdownVisual") then return false,"Countdown unavailable." end
    local ok,why=StartPreview(final==true)
    if ok then tournamentFinish=finish;previewLabel:SetText(Tr(final==true and "LOCAL TEST - TOURNAMENT FINAL" or "LOCAL TEST - TOURNAMENT")) end
    return ok,why
end
function V.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,timers=timer and 1 or 0}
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
