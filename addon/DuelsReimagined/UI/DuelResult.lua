local _,ns=...
-- Local result presentation only. No gameplay decisions, persistence,
-- combat-log interpretation or peer/rating writes.
local R={};ns.DuelResult=R
local S,Style,M=ns.Settings,ns.Style,ns.Motion
local C=Style.color
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local W,H=800,345
local root,edge,card,crest,heading,subtitle,meta,rank,detail,strip,statValues
local scene,background,ornament,ornamentShade,ornamentPulse,stripSkin
local styleParticles,styleMotion,styleMotionKey={},nil,{}
local timer,unsubscribe,pending,current,tracked,deadline
local lastSeen,visibleProgress=0,0
local vignettePulse=false
local animation={}
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local safe,secret=pcall(issecretvalue,v)
        if not safe or secret then return nil end
    end
    return v
end
local function Number(n)
    return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge
end
local function Now() local n=Read(GetTime);return Number(n) and n or nil end
local function Idle() return Read(InCombatLockdown)==false end
local function Label(parent,value,size,w,h,y,color,role)
    local t=Style.Text(parent,value,size,color or C.text,false,role)
    t:SetSize(w,h);t:SetPoint("TOP",parent,"TOP",0,y)
    t:SetJustifyH("CENTER");t:SetWordWrap(false)
    if Style.ConstrainText then Style.ConstrainText(t,w,h,10) end
    return t
end
local function Build()
    if root then return end
    edge=CreateFrame("Frame","DuelsReimaginedResultVignette",UIParent)
    edge:SetAllPoints(UIParent);edge:SetFrameStrata("LOW");edge:EnableMouse(false);edge:Hide()
    local tex=edge:CreateTexture(nil,"BACKGROUND")
    tex:SetAllPoints(edge);tex:SetTexture(MEDIA.."DuelResultVignette.tga")
    if ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
    edge.texture=tex
    root=CreateFrame("Frame","DuelsReimaginedResult",UIParent)
    root:SetSize(W,H);root:SetFrameStrata("FULLSCREEN_DIALOG");root:EnableMouse(false);root:Hide()
    -- Scene and its cosmetic effect layer sit below every label and stat.
    scene=CreateFrame("Frame",nil,root);scene:SetAllPoints(root);scene:EnableMouse(false)
    -- Painted ornaments extend 35 pixels above the live result content.
    if scene.SetClipsChildren then scene:SetClipsChildren(false) end
    background=scene:CreateTexture(nil,"BACKGROUND");background:SetSize(W,230)
    background:SetPoint("TOP",scene,"TOP",0,-45)
    ornamentShade=scene:CreateTexture(nil,"BACKGROUND",nil,1)
    ornamentShade:SetTexture(MEDIA.."ProfileEffectGlow.tga");ornamentShade:SetVertexColor(0,0,0,1)
    ornamentShade:SetSize(640,245);ornamentShade:SetPoint("TOP",scene,"TOP",0,-36)
    ornamentShade:SetAlpha(.56);ornamentShade:Hide()
    ornament=scene:CreateTexture(nil,"ARTWORK",nil,0)
    ornament:SetSize(W,410);ornament:SetPoint("TOP",scene,"TOP",0,35);ornament:Hide()
    ornamentPulse=scene:CreateTexture(nil,"OVERLAY",nil,0)
    ornamentPulse:SetAllPoints(ornament);ornamentPulse:SetBlendMode("ADD");ornamentPulse:Hide()
    card=CreateFrame("Frame",nil,root);card:SetAllPoints(root);card:EnableMouse(false)
    card:SetFrameLevel(scene:GetFrameLevel()+3)
    background:SetTexture(MEDIA.."DuelResultBanner.tga")
    if ns.Chrome.Sharp then ns.Chrome.Sharp(background) end
    crest=ns.Chrome.Icon(card,"Hall");crest:SetSize(64,64);crest:SetPoint("TOP",card,"TOP",0,-1)
    heading=Label(card,"VICTORY",48,590,58,-74,C.pale,"display")
    subtitle=Label(card,"",21,600,36,-133,C.text)
    local metaRow=CreateFrame("Frame",nil,card)
    metaRow:SetSize(490,38);metaRow:SetPoint("TOP",card,"TOP",0,-172)
    meta=Style.Text(metaRow,"",15,C.pale);meta:SetSize(238,30);meta:SetPoint("LEFT")
    meta:SetJustifyH("CENTER");meta:SetWordWrap(false)
    rank=CreateFrame("Frame",nil,metaRow);rank:SetSize(236,29);rank:SetPoint("RIGHT")
    Style.Skin(rank,C.nav,{corner=10,edge=C.goldDim,shine=.26,shade=.24,rim=.9})
    rank.label=Label(rank,"Rating not confirmed",14,224,26,-1,C.pale)
    detail=Label(card,"",14,610,28,-214,C.muted)
    strip=CreateFrame("Frame",nil,card);strip:SetSize(540,60);strip:SetPoint("TOP",card,"TOP",0,-279)
    strip:EnableMouse(false)
    -- Classic and tournament results retain the original stat surround.
    -- A child at the strip's own level follows the original strip fade.
    stripSkin=CreateFrame("Frame",nil,strip);stripSkin:SetAllPoints(strip)
    stripSkin:SetFrameLevel(strip:GetFrameLevel());stripSkin:EnableMouse(false)
    Style.Skin(stripSkin,C.nav,{corner=13,edge=C.goldDim,shine=.32,shade=.26,rim=.95})
    Style.Plate(stripSkin,"shellCopper",{corner=13,layer="BORDER",sublevel=4})
    -- Transparent gold artwork: crossed swords, shield, healing pulse.
    local icons={{0,.5,0,.5},{.5,1,0,.5},{0,.5,.5,1}}
    local labels={"Damage done","Damage taken","Healing done"}
    statValues={}
    for i=1,3 do
        local cell=CreateFrame("Frame",nil,strip)
        cell:SetSize(176,52);cell:SetPoint("LEFT",strip,"LEFT",6+(i-1)*176,0)
        local icon=cell:CreateTexture(nil,"ARTWORK");icon:SetSize(34,34);icon:SetPoint("LEFT",cell,"LEFT",7,0)
        icon:SetTexture(MEDIA.."DuelResultStatIcons.tga");icon:SetTexCoord(unpack(icons[i]))
        if ns.Chrome.Sharp then ns.Chrome.Sharp(icon) end
        local name=Style.Text(cell,labels[i],11,C.muted);name:SetSize(128,18);name:SetPoint("TOPLEFT",cell,"TOPLEFT",45,-7)
        local value=Style.Text(cell,"Not observed",15,C.text);value:SetSize(128,23);value:SetPoint("TOPLEFT",cell,"TOPLEFT",45,-25)
        statValues[i]=value
        if i>1 then
            local rule=cell:CreateTexture(nil,"ARTWORK");rule:SetColorTexture(.55,.37,.16,.58)
            rule:SetSize(1,34);rule:SetPoint("LEFT",cell,"LEFT",0,0)
        end
    end
    if ns.DiagnosticAudit then
        ns.DiagnosticAudit.RegisterUIRoot("Duel Result",root)
        ns.DiagnosticAudit.RegisterUIRoot("Duel Result Vignette",edge)
    end
end
-- One repeating phase on Motion, fixed texture pool, no separate updater.
-- The result motifs use their own paths rather than replaying profile effects.
local FX={
    frozen={mask="ProfileEffectSpark.tga",duration=5.1,n=10,w=30,h=30},
    infernal={mask="ProfileEffectSpark.tga",duration=3.1,n=10,w=28,h=28},
    arcane={mask="ProfileEffectSpark.tga",duration=4.3,n=9,w=27,h=27},
    fel={mask="ProfileEffectMist.tga",duration=3.8,n=8,w=112,h=36},
    celestial={mask="ProfileEffectGlow.tga",duration=4.8,n=8,w=70,h=42},
    horde={mask="ProfileEffectArc.tga",duration=3.4,n=8,w=32,h=55},
    alliance={mask="ProfileEffectMist.tga",duration=4.6,n=8,w=90,h=31},
}
local function StopStyleEffects()
    if styleMotion then M.Stop(styleMotionKey) end;styleMotion=nil
    if ornamentPulse then ornamentPulse:Hide() end
    for _,p in ipairs(styleParticles) do p:Hide() end
end
local function DrawStyle(_,phase)
    if not styleMotion then return end
    local id,cfg=styleMotion.id,styleMotion.config
    local tau=2*math.pi
    ornamentPulse:SetAlpha(.08+.13*(.5+.5*math.sin(phase*tau)))
    for i=1,cfg.n do
        local p=styleParticles[i]
        local u=(phase+i*.61803398875)%1
        local side=i%2==0 and 1 or -1
        local v=(i*.38196601125)%1
        local x,y,angle
        if id=="frozen" then
            x=400+side*(155+185*v+12*math.sin(tau*u));y=18+245*u
        elseif id=="infernal" then
            x=400+side*(150+190*v+16*math.sin(tau*u));y=264-232*u
        elseif id=="arcane" then
            angle=tau*u;x=400+322*math.cos(angle);y=150+108*math.sin(angle)
        elseif id=="fel" then
            x=400+side*(235+78*math.sin(tau*u+i));y=255-210*u
        elseif id=="celestial" then
            x=400+side*(45+285*u);y=50+48*math.sin(math.pi*u)+10*math.sin(tau*u+i)
        elseif id=="horde" then
            x=400+side*(210+117*u);y=66+155*u
        else
            x=400+side*(110+230*u);y=52+68*math.sin(math.pi*u)
        end
        x=math.max(cfg.w/2,math.min(W-cfg.w/2,x))
        y=math.max(cfg.h/2,math.min(H-cfg.h/2,y))
        p:ClearAllPoints();p:SetPoint("CENTER",scene,"TOPLEFT",x,-y)
        local alpha=.88*math.sin(math.pi*u)
        p:SetAlpha(alpha);p:Show()
    end
end
local function RefreshStyleEffects()
    if styleMotion then M.Loop(styleMotionKey,styleMotion.config.duration,DrawStyle) end
end
local function StartStyleEffects(style)
    local cfg=style and FX[style.motion]
    if not cfg then return end
    local c=style.color
    for i=1,cfg.n do
        local p=styleParticles[i]
        if not p then p=scene:CreateTexture(nil,"OVERLAY",nil,1);styleParticles[i]=p end
        p:SetTexture(MEDIA..cfg.mask);p:SetBlendMode("ADD");p:SetVertexColor(c[1],c[2],c[3],1)
        p:SetSize(cfg.w,cfg.h)
    end
    styleMotion={id=style.motion,config=cfg}
    RefreshStyleEffects()
end
local function CancelTimer()
    if timer then timer:Cancel();timer=nil end
end
local function Clear()
    CancelTimer();pending=nil;current=nil;visibleProgress=0;vignettePulse=false
    M.Stop(animation)
    StopStyleEffects()
    if ns.CountdownAudio then ns.CountdownAudio.Stop("victory");ns.CountdownAudio.Stop("defeat") end
    if root then root:Hide();edge:SetAlpha(0);edge:Hide() end
end
local function Arm(seconds,fn)
    CancelTimer()
    if not C_Timer or type(C_Timer.NewTimer)~="function" then Clear();return end
    timer=C_Timer.NewTimer(seconds,function()timer=nil;fn()end)
end
local function Layout()
    if not root then return end
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if not Number(w) or not Number(h) or w<=0 or h<=0 then return end
    local scale=math.min(1,w*.84/W,h*.6/H)
    root:SetScale(scale);root:ClearAllPoints()
    root:SetPoint("TOP",UIParent,"TOP",0,-h*(current and (current.tournament or current.privateTournament) and .20 or .09)/scale)
end
-- Use the existing reveal progress as the only pulse clock. The pulse
-- is consumed once, so the hold, exit and setting refresh cannot replay it.
local function PaintVignette()
    if not edge then return end
    if not current or not S.Get("duelResultVignette") then
        vignettePulse=false;edge:SetAlpha(0);return
    end
    local win=current.outcome=="won" or current.outcome=="they_fled"
    local p=visibleProgress
    -- Preserve the original persistent vignette throughout the result.
    -- The optional entrance accent settles to this same opacity.
    local resting=.28
    if S.Get("reduceMotion") or not vignettePulse or p>=1 then
        vignettePulse=false;edge:SetAlpha(resting*p);return
    end
    -- Rise to one bounded peak, then smoothly settle into the original
    -- vignette. The existing reveal/exit clock owns all opacity changes.
    local peak=.32
    local intensity=win and .52 or .38
    local u=p<=peak and p/peak or (1-p)/(1-peak)
    u=math.max(0,math.min(1,u))
    local envelope=u*u*(3-2*u)
    edge:SetAlpha(p<=peak and intensity*envelope or resting+(intensity-resting)*envelope)
end

local function Progress(v)
    local p=math.max(0,math.min(1,v))
    visibleProgress=p
    root:SetAlpha(p)
    crest:SetAlpha(math.min(1,p*1.8))
    heading:SetAlpha(math.min(1,p*1.6))
    subtitle:SetAlpha(math.max(0,math.min(1,(p-.12)*1.7)))
    strip:SetAlpha(math.max(0,math.min(1,(p-.34)*1.6)))
    PaintVignette()
end
-- A style override is only accepted by the explicit, read-only preview.
local function ResolveStyle(data)
    local K=ns.DuelistCollections
    if not K then return nil end
    if data.tournament or data.privateTournament then return K.Art("result","classic") end
    if data.preview and data.styleId then return K.Art("result",data.styleId) end
    return K.EquippedResult()
end
local function PaintStyle(style,win,legacy)
    local K=ns.DuelistCollections
    local art=not legacy and style and style.id~="classic" and K and K.ResultTexture(style)
    StopStyleEffects()
    background:SetShown(not art);crest:SetShown(not art);stripSkin:SetShown(not art)
    ornament:SetShown(not not art);ornamentShade:SetShown(not not art)
    if not art then return end
    ornament:SetTexture(art);ornament:SetTexCoord(0,1,0,1)
    ornament:SetDesaturated(not win)
    ornament:SetVertexColor(win and 1 or .83,win and 1 or .58,win and 1 or .58,1)
    ornament:SetAlpha(win and 1 or .72)
    -- Defeat stays subdued and static: no celebratory particles.
    if win then
        ornamentPulse:SetTexture(art);ornamentPulse:SetTexCoord(0,1,0,1)
        ornamentPulse:SetVertexColor(1,1,1,1);ornamentPulse:SetAlpha(.12);ornamentPulse:Show()
        StartStyleEffects(style)
    end
end
local function Show(data)
    if not S.Get("duelResultVisual") or not Idle() then return false end
    Clear();Build();current=data;Layout()
    local win=data.outcome=="won" or data.outcome=="they_fled"
    heading:SetText(data.champion and "CHAMPION" or data.spectated and "MATCH WINNER" or win and "VICTORY" or "DEFEAT")
    local style=ResolveStyle(data)
    if win then
        if style and style.id~="classic" and style.motion and not data.tournament and not data.privateTournament then
            local c=style.color;heading:SetTextColor(c[1],c[2],c[3]);edge.texture:SetVertexColor(c[1],c[2],c[3])
        else heading:SetTextColor(1,.79,.37);edge.texture:SetVertexColor(.95,.58,.14) end
    else heading:SetTextColor(1,.53,.42);edge.texture:SetVertexColor(.66,.09,.07) end
    local opponent=data.opponent or "your opponent"
    if data.champion then subtitle:SetText(data.champion.." wins the tournament")
    elseif data.spectated then subtitle:SetText((data.winnerName or "Winner").." defeated "..opponent)
    elseif data.outcome=="they_fled" then subtitle:SetText(opponent.." retreated")
    elseif data.outcome=="fled" then subtitle:SetText("You retreated from "..opponent)
    else subtitle:SetText(win and "You defeated "..opponent or "You were defeated by "..opponent) end
    local duration=data.duration
    meta:SetText(duration and string.format("Duel duration: %02d:%02d",math.floor(duration/60),math.floor(duration%60)) or "Duration not observed")
    if data.privateTournament then
        rank.label:SetText("Tournament result")
        detail:SetText("PRIVATE TEST  •  Awaiting organizer confirmation")
    elseif data.tournament then
        rank.label:SetText("Series: "..data.score.." - "..data.opponentScore)
        detail:SetText("LOCAL TEST  •  "..(data.champion and "Tournament complete" or data.spectated and (data.complete and "Series complete" or "Tournament game") or data.complete and (data.advanced and "Series won" or "Series lost") or "Tournament game"))
    else
        rank.label:SetText(data.preview and (win and "+10 Rating" or "-9 Rating") or "Rating not confirmed")
        detail:SetText(data.preview and "PREVIEW  •  SAMPLE DATA" or "Locally observed result")
    end
    local stats=data.preview and not data.tournament and {"124.6K","37.2K","18.9K"} or {"Not observed","Not observed","Not observed"}
    for i,v in ipairs(statValues) do v:SetText(stats[i]) end
    vignettePulse=S.Get("duelResultVignette")==true and not S.Get("reduceMotion")
    root:Show();edge:SetShown(S.Get("duelResultVignette")==true)
    PaintStyle(style,win,data.tournament or data.privateTournament)
    Progress(0)
    if ns.CountdownAudio then ns.CountdownAudio.PlayResult(win and "victory" or "defeat") end
    -- One reveal, one hold, one exit on the existing shared driver.
    M.Value(animation,0,1,.68,function(_,p)Progress(p)end)
    Arm(5.3,function()
        M.Value(animation,1,0,.55,function(_,p)
            Progress(p)
            if p<=0 then Clear() end
        end)
    end)
    return true
end
local function CaptureDuration(s)
    local a=s.active
    if not a then return end
    if tracked~=a.id then tracked=a.id;deadline=nil end
    if s.reason=="countdown_observed" and Number(a.countdown) and a.countdown>=0 and a.countdown<=10 then
        local e=s.trace and s.trace[#s.trace]
        if e and e.cycle==a.id and e.reason=="countdown_observed" and Number(e.time) then
            local start=e.time+a.countdown
            deadline=deadline and math.min(deadline,start) or start
        end
    end
end
local function Receive(s)
    if s.scope~="LOCAL" then return end
    if s.challenge or s.active then
        if current or pending then Clear() end
        if s.active then CaptureDuration(s) end
        return
    end
    local l=s.last
    if not l or not Number(l.id) or l.id<=lastSeen then return end
    lastSeen=l.id
    local start=tracked==l.id and deadline or nil
    tracked,deadline=nil,nil
    -- Series results are shown only after the Showdown engine confirms both observations.
    if l.duelMode=="showdown" then return end
    if not S.Get("duelResultVisual") or s.state~="idle" or
        (l.kind~="standard" and l.kind~="unclassified") or
        l.reason~="matching_result_and_finish" or l.outcomeObserved~=true or
        l.finishObserved~=true or l.resultObserved~=true or l.conflict~=false or
        (l.outcome~="won" and l.outcome~="lost" and l.outcome~="fled" and l.outcome~="they_fled") then return end
    local n=Now()
    if not n or not Number(l.endedAt) or n-l.endedAt>2 or l.endedAt>n+.1 then return end
    local opponent=l.opponent and l.opponent.display
    if type(opponent)~="string" or #opponent>128 or #opponent==0 then opponent=nil end
    local duration=start and l.endedAt>=start and l.endedAt-start or nil
    local data={outcome=l.outcome,opponent=opponent,duration=duration,privateTournament=l.duelMode=="tournament"}
    if Idle() then Show(data)
    else
        Clear();pending=data
        Arm(5,function()pending=nil end)
    end
end
function R.Preview(outcome,styleId)
    if styleId~=nil and (not ns.DuelistCollections or not ns.DuelistCollections.IsKnown("result",styleId)) then return false,"Unknown result style" end
    if not ns.Client.IsSupported() or not Idle() then return false,"Finish combat first" end
    local snap=ns.DuelDetection.GetSnapshot()
    if snap.state~="idle" or snap.challenge or snap.active then return false,"Finish your duel first" end
    if ns.EditMode and ns.EditMode.IsActive() then return false,"Exit Edit Mode first" end
    if not S.Get("duelResultVisual") then return false,"Enable the duel result first" end
    if ns.DuelCountdown then ns.DuelCountdown.Refresh() end
    return Show({preview=true,styleId=styleId,outcome=outcome=="lost" and "lost" or "won",opponent="Thornblade",duration=28})
end
function R.ClearTournamentPreview()
    if current and current.tournament then Clear() end
end
function R.ShowTournamentPreview(data)
    if type(data)~="table" or data.scope~="SIMULATED" or not Idle() or not ns.Client.IsSupported() then return false end
    local s=ns.DuelDetection.GetSnapshot()
    if not s or s.state~="idle" or s.active or s.challenge or ns.EditMode and ns.EditMode.IsActive() then return false end
    if (data.outcome~="won" and data.outcome~="lost") or type(data.opponent)~="string" or
        not Number(data.score) or not Number(data.opponentScore) or data.score<0 or data.opponentScore<0 or data.score>3 or data.opponentScore>3 then return false end
    return Show({tournament=true,outcome=data.outcome,opponent=data.opponent,score=data.score,opponentScore=data.opponentScore,
        complete=data.complete==true,advanced=data.advanced==true,spectated=data.spectated==true,
        winnerName=type(data.winnerName)=="string" and data.winnerName or nil,
        champion=type(data.champion)=="string" and data.champion or nil,
        duration=Number(data.duration) and data.duration>=0 and data.duration<=60 and data.duration or nil})
end
function R.Refresh()
    if not S.Get("duelResultVisual") then Clear();return end
    if current then RefreshStyleEffects() end
    if edge then
        edge:SetShown(current~=nil and S.Get("duelResultVignette")==true)
        PaintVignette()
    end
end
function R.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,timers=timer and 1 or 0}
end
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do events:RegisterEvent(e) end
events:SetScript("OnEvent",function(self,event)
    if event=="PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        if ns.Client.IsSupported() then
            local s=ns.DuelDetection.GetSnapshot()
            lastSeen=s.last and s.last.id or 0
            unsubscribe=ns.DuelDetection.Subscribe(Receive)
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        if pending then
            local data=pending
            local s=ns.DuelDetection.GetSnapshot()
            if Idle() and s.state=="idle" and not s.active and not s.challenge then Show(data) else Clear() end
        end
    elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_ENTERING_WORLD" then Clear()
    else Layout() end
end)
