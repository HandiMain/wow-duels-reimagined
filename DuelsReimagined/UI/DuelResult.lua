local _,ns=...
-- Local result presentation only. No gameplay decisions, persistence,
-- combat-log interpretation or peer/rating writes.
local R={};ns.DuelResult=R
local S,Style,M=ns.Settings,ns.Style,ns.Motion
local C=Style.color
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local W,H=800,345
local root,edge,card,crest,heading,subtitle,meta,rank,detail,strip,statValues
local scene,background,stripSkin,parts
local Clear,ResolveVisibleCombat
local seriesScore,seriesCaption,seriesGlow
local lastSeriesKey
local timer,combatRetry,unsubscribe,pending,current,tracked,deadline
local lastSeen,visibleProgress=0,0
local vignettePulse=false
local animation={}
local ending
local sampleStats={124600,37200,18900}
local statTargets,statsSettled
local lastMeterPaint="No live meter presentation observed"
local presentationStatus="not_observed"
local function Presentation(data,status)
    if data and data.live and data.auditCycle==lastSeen then presentationStatus=status end
end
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
local function FormatTotal(n)
    if n>=999950 then return string.format("%.1fM",n/1000000) end
    if n>=1000 then return string.format("%.1fK",n/1000) end
    return tostring(n)
end

local function Label(parent,value,size,w,h,y,color,role)
    local t=Style.Text(parent,Tr(value),size,color or C.text,false,role)
    t:SetSize(w,h);t:SetPoint("TOP",parent,"TOP",0,y)
    t:SetJustifyH("CENTER");t:SetWordWrap(false)
    if Style.ConstrainText then Style.ConstrainText(t,w,h,10) end
    return t
end
local function BuildResultScene(root)
    local scene,background,card,crest,heading,subtitle,seriesScore,seriesCaption,seriesGlow,meta,rank,detail,strip,stripSkin,statValues
    -- Scene and its cosmetic effect layer sit below every label and stat.
    scene=CreateFrame("Frame",nil,root);scene:SetAllPoints(root);scene:EnableMouse(false)
    -- Painted ornaments extend 35 pixels above the live result content.
    if scene.SetClipsChildren then scene:SetClipsChildren(false) end
    background=scene:CreateTexture(nil,"BACKGROUND");background:SetSize(W,230)
    background:SetPoint("TOP",scene,"TOP",0,-45)
    card=CreateFrame("Frame",nil,root);card:SetAllPoints(root);card:EnableMouse(false)
    card:SetFrameLevel(scene:GetFrameLevel()+3)
    background:SetTexture(MEDIA.."DuelResultBanner.tga")
    if ns.Chrome.Sharp then ns.Chrome.Sharp(background) end
    crest=ns.Chrome.Icon(card,"Hall");crest:SetSize(64,64);crest:SetPoint("TOP",card,"TOP",0,-1)
    heading=Label(card,"VICTORY",48,590,58,-74,C.pale,"display")
    subtitle=Label(card,"",21,600,36,-133,C.text)
    -- Separate score text and a feathered accent share the default result.
    seriesScore=Label(card,"",66,440,82,-157,C.pale,"display");seriesScore:Hide()
    seriesCaption=Label(card,"",15,590,26,-244,C.muted);seriesCaption:Hide()
    seriesGlow=scene:CreateTexture(nil,"ARTWORK")
    seriesGlow:SetTexture(MEDIA.."ProfileEffectGlow.tga");seriesGlow:SetBlendMode("ADD")
    seriesGlow:SetSize(480,128);seriesGlow:SetPoint("TOP",scene,"TOP",0,-142);seriesGlow:Hide()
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
    local labels={"Damage dealt","Damage taken","Healing done"}
    statValues={}
    for i=1,3 do
        local cell=CreateFrame("Frame",nil,strip)
        cell:SetSize(176,52);cell:SetPoint("LEFT",strip,"LEFT",6+(i-1)*176,0)
        local icon=cell:CreateTexture(nil,"ARTWORK");icon:SetSize(34,34);icon:SetPoint("LEFT",cell,"LEFT",7,0)
        icon:SetTexture(MEDIA.."DuelResultStatIcons.tga");icon:SetTexCoord(unpack(icons[i]))
        if ns.Chrome.Sharp then ns.Chrome.Sharp(icon) end
        local name=Style.Text(cell,Tr(labels[i]),13,C.pale);name:SetSize(128,18);name:SetPoint("TOPLEFT",cell,"TOPLEFT",45,-7)
        local value=Style.Text(cell,Tr("Not available"),19,C.pale,false,"display");value:SetSize(128,23);value:SetPoint("TOPLEFT",cell,"TOPLEFT",45,-25)
        if Style.ConstrainText then Style.ConstrainText(name,128,18,10);Style.ConstrainText(value,128,23,10) end
        statValues[i]=value
        if i>1 then
            local rule=cell:CreateTexture(nil,"ARTWORK");rule:SetColorTexture(.55,.37,.16,.58)
            rule:SetSize(1,34);rule:SetPoint("LEFT",cell,"LEFT",0,0)
        end
    end
    return {scene=scene,background=background,card=card,crest=crest,heading=heading,subtitle=subtitle,seriesScore=seriesScore,seriesCaption=seriesCaption,seriesGlow=seriesGlow,meta=meta,rank=rank,detail=detail,strip=strip,stripSkin=stripSkin,statValues=statValues}
end
-- Existing art at its original resting size/position. Motion is limited
-- to the reveal and exit and shares the existing result animation clock.
local function ResultPose(p,v)
    local reduced=S.Get("reduceMotion")==true
    local q=reduced and 1 or 1-(1-v)^3
    local offset=1-q
    p.background:SetSize(W*(.89+.11*q),230*(.89+.11*q))
    p.crest:SetSize(64*(.76+.24*q),64*(.76+.24*q))
    p.heading:ClearAllPoints();p.heading:SetPoint("TOP",p.card,"TOP",0,-74+24*offset)
    p.subtitle:ClearAllPoints();p.subtitle:SetPoint("TOP",p.card,"TOP",0,-133-14*offset)
end
-- An independent result scene shares the original artwork, text and stat layout.
function R.CreateEmbedded(parent,layoutOnly)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetSize(W,H);frame:EnableMouse(false)
    local vignette=frame:CreateTexture(nil,"BACKGROUND")
    vignette:SetPoint("TOPLEFT",parent,"TOPLEFT",1,-1);vignette:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-1,1)
    vignette:SetTexture(MEDIA.."DuelResultVignette.tga");vignette:SetBlendMode("ADD")
    local p=BuildResultScene(frame)
    local sample
    if ns.DuelEnding then
        p.decorate=ns.DuelEnding.Decorate(p)
        sample=ns.DuelEnding.Attach(p)
    end
    local lastWin,lastMode,lastLocale
    function frame.Paint(outcome,progress,mode)
        local win=outcome~="lost"
        local L=ns.Localization
        local locale=L and L.GetLocale and L.GetLocale()
        -- Sample content is independent of animation progress. Keep dynamic
        -- appearance and preference reads below on their original path.
        if win~=lastWin or mode~=lastMode or locale~=lastLocale then
            if sample then sample.clear() end
            p.background:SetVertexColor(1,win and 1 or .39,win and 1 or .36)
            p.heading:SetText(Tr(win and "VICTORY" or "DEFEAT"))
            p.subtitle:SetText(Fmt(win and "You defeated %s" or "You were defeated by %s","Thornblade"))
            p.meta:SetText(Fmt("Duel duration: %02d:%02d",0,28))
            p.rank.label:SetText(mode=="unranked" and Tr("Unranked") or mode=="showdown" and Tr("Showdown round · Unranked") or Fmt("%+d Rating",win and 10 or -9))
            p.detail:SetText("")
            for j,v in ipairs(p.statValues) do v:SetText(FormatTotal(sampleStats[j])) end
            if sample then sample.start({preview=true,win=win,mode=mode,opponent="Thornblade",duration=28}) end
            lastWin,lastMode,lastLocale=win,mode,locale
        end
        p.strip:SetShown(S.Get("showCombatTotals")~=false)
        p.heading:SetTextColor(1,win and .79 or .53,win and .37 or .42)
        vignette:SetVertexColor(win and .95 or .66,win and .58 or .09,win and .14 or .07,.11)
        vignette:SetShown(not layoutOnly and S.Get("duelResultVignette")==true)
        ResultPose(p,progress or 1)
        if sample then sample.paint(progress or 1) end
        p.card:SetAlpha(progress or 1)
        p.scene:SetAlpha(progress or 1)
    end
    return frame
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
    parts=BuildResultScene(root)
    if ns.DuelEnding then
        parts.decorate=ns.DuelEnding.Decorate(parts)
        ending=ns.DuelEnding.Attach(parts,function()
            local reviewed=current and current.reviewed
            Clear()
            if reviewed then reviewed() end
        end)
    end
    if type(UISpecialFrames)=="table" then
        table.insert(UISpecialFrames,"DuelsReimaginedResult")
        root:SetScript("OnHide",function()if current then Clear() end end)
    end
    scene,background,card,crest,heading,subtitle,seriesScore,seriesCaption,seriesGlow,meta,rank,detail,strip,stripSkin,statValues=parts.scene,parts.background,parts.card,parts.crest,parts.heading,parts.subtitle,parts.seriesScore,parts.seriesCaption,parts.seriesGlow,parts.meta,parts.rank,parts.detail,parts.strip,parts.stripSkin,parts.statValues
    if ns.DiagnosticAudit then
        ns.DiagnosticAudit.RegisterUIRoot("Duel Result",root)
        ns.DiagnosticAudit.RegisterUIRoot("Duel Result Vignette",edge)
    end
end
local function CancelTimer()
    if timer then timer:Cancel();timer=nil end
end
local function CancelCombatRetry()
    if combatRetry then combatRetry:Cancel();combatRetry=nil end
end
-- The result owner supplies the reservation; notifications retain their queue.
local function WakeNotifications(hold)
    if ns.Notifications and ns.Notifications.PresentationChanged then ns.Notifications.PresentationChanged(hold) end
end
Clear=function(nextData,completed)
    local prior=current or pending
    if prior and prior~=nextData and not prior.revealed and presentationStatus~="expired" and presentationStatus~="failed" then
        Presentation(prior,"cancelled")
    end
    local endedStudio=prior and prior.worldPreview and prior~=nextData
    if endedStudio and completed~=true and ns.OptionsPreview and ns.OptionsPreview.WorldPreviewCancelled then
        ns.OptionsPreview.WorldPreviewCancelled("result")
    end
    local held=(pending and pending.live) or (current and current.live)
    CancelTimer();CancelCombatRetry();pending=nil;current=nil;visibleProgress=0;vignettePulse=false
    M.Stop(animation);statTargets=nil;statsSettled=false
    if ending then M.Stop(rank);M.Stop(ending);ending.clear() end
    if ns.CountdownAudio then
        ns.CountdownAudio.Stop("resultPreview")
        if held then ns.CountdownAudio.Stop("victory");ns.CountdownAudio.Stop("defeat") end
    end
    if root then root:Hide();edge:SetAlpha(0);edge:Hide() end
    if held then WakeNotifications(false) end
    if endedStudio and completed==true and ns.OptionsPreview and ns.OptionsPreview.WorldPreviewFinished then
        ns.OptionsPreview.WorldPreviewFinished("result")
    end
end
local function Finish()
    local done=current and current.finish
    Clear(nil,true)
    if done then done() end
end
local function Arm(seconds,fn)
    CancelTimer()
    if not C_Timer or type(C_Timer.NewTimer)~="function" then Clear();return end
    local armed
    armed=C_Timer.NewTimer(seconds,function()if timer~=armed then return end;timer=nil;fn()end)
    timer=armed
end
local function Layout()
    if not root then return end
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if not Number(w) or not Number(h) or w<=0 or h<=0 then return end
    local x,y,scale,saved
    if S.GetVisualLayout then x,y,scale,saved=S.GetVisualLayout("duelResult")end
    if saved then
        x,y,scale=S.ClampVisualLayout(x,y,scale,w,h,W,H)
        if not x then return end
        root:SetScale(scale);root:ClearAllPoints()
        root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",w*x/scale,h*y/scale)
    else
        scale=math.min(1,w*.84/W,h*.6/H)
        root:SetScale(scale);root:ClearAllPoints()
        root:SetPoint("TOP",UIParent,"TOP",0,-h*(current and (current.tournament or current.privateTournament) and .20 or .09)/scale)
    end
end
-- Without a saved override, preserve the original automatic positioning.
function R.DefaultLayout()
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if not Number(w) or not Number(h) or w<=0 or h<=0 then return .5,.74,1 end
    local scale=math.min(1,w*.84/W,h*.6/H)
    return .5,.91-H*scale/(2*h),scale
end
function R.LayoutSize()return W,H end
-- Use the existing reveal progress as the only pulse clock. The pulse
-- is consumed once, so the hold, exit and setting refresh cannot replay it.
local function PaintVignette()
    if not edge then return end
    if not current or current.edgeSuppressed or not S.Get("duelResultVignette") then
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

-- Only Studio samples are animated. Beta meter-session values are shown
-- separately after bounded recovery, without altering the observed result.
local function PaintStats(p)
    if not statTargets or statsSettled then return end
    local fraction=S.Get("reduceMotion") and 1 or math.max(0,math.min(1,(p-.34)/.66))
    for i,value in ipairs(statTargets) do
        local n=math.floor(value*fraction+.5)
        statValues[i]:SetText(FormatTotal(n))
    end
    statsSettled=fraction>=1
end
local function ShowRating(data,label,delta)
    if data.rankText==label then return end
    data.rankText=label
    if ending then M.Stop(rank) end
    if not ending or not delta or delta==0 or data.exiting or S.Get("reduceMotion") then
        rank.label:SetText(label);return
    end
    -- A late confirmation gets its own short roll without replaying the result.
    local last
    local function paint(_,fraction)
        if current~=data or data.rankText~=label then return end
        local amount=math.max(1,math.floor(math.abs(delta)*fraction+.5))
        if fraction==1 then rank.label:SetText(label)
        elseif amount~=last then rank.label:SetText(Fmt("%+d Rating",delta<0 and -amount or amount)) end
        last=amount
    end
    paint(nil,0)
    M.Value(rank,0,1,.95,paint,"Duel rating",function()rank.label:SetText(label)end)
end
local function RefreshRankLabel(data)
    if not data or not data.live or data.series or data.privateTournament or data.tournament then return end
    local L=ns.CompetitiveLifecycle
    local state,delta,hint
    if L and L.GetResultRating then
        local rating,deadline
        state,delta,rating,deadline,hint=L.GetResultRating(data.auditCycle)
    elseif L and L.GetRematchMode and L.GetRematchMode(data.auditCycle)=="unranked" then state="unranked" end
    local label=state=="confirmed" and Fmt("%+d Rating",delta)
        or Tr(state=="placement" and "Placement" or state=="unranked" and "Unranked duel" or state=="pending" and "Confirming result..." or "Rating not confirmed")
    if hint=="day" then label=Tr("Daily rematch limit")
    elseif hint=="week" then label=Tr("Weekly rematch limit")
    elseif hint=="partial" then label=Tr("Partial placement credit")
    elseif hint=="rivals" then label=Tr("Face more ranked rivals")
    elseif hint=="stronger" then label=Tr("Face a stronger rival")
    elseif hint=="confidence" then label=Tr("More ranked duels needed")
    elseif hint=="protected" then label=Tr("No rating lost") end
    data.rankState=state
    ShowRating(data,label,state=="confirmed" and not hint and delta or nil)
end
local function Progress(v)
    local p=math.max(0,math.min(1,v))
    visibleProgress=p
    ResultPose(parts,p)
    root:SetAlpha(p)
    crest:SetAlpha(math.min(1,p*1.8))
    heading:SetAlpha(math.min(1,p*1.6))
    subtitle:SetAlpha(math.max(0,math.min(1,(p-.12)*1.7)))
    strip:SetAlpha(math.max(0,math.min(1,(p-.34)*1.6)))
    PaintVignette()
    PaintStats(p)
    RefreshRankLabel(current)
    if current and current.live and not current.revealed and p>=1 then
        current.revealed=true;Presentation(current,"displayed")
    end
    if current and current.series then
        local scoreAlpha=math.max(0,math.min(1,(p-.20)*2.1))
        seriesScore:SetAlpha(scoreAlpha)
        seriesCaption:SetAlpha(scoreAlpha)
        seriesGlow:SetAlpha(.24*scoreAlpha)
    end
end
local function PaintMeterTotals(data)
    if not data.live or data.series or data.privateTournament or data.tournament then return end
    local totals=data.meterTotals
    if totals then detail:SetText(Tr(totals.mixed and "Combat totals include other players" or "Estimated combat totals"))
    elseif data.meterCollecting then detail:SetText(Tr("Calculating results..."))
    else detail:SetText("") end
    for i,key in ipairs({"damage","taken","healing"}) do
        local n=totals and totals[key]
        local value=Number(n) and n>=0 and FormatTotal(n)
            or Tr(data.meterCollecting and "Collecting..." or "Not available")
        statValues[i]:SetText(value)
    end
end
-- Read back the live font strings, not just the callback return value.
-- No identity, raw API data or persistence.
local function ObserveMeterPaint(data)
    if not data.live or data.series or data.privateTournament or data.tournament then return end
    if data.hideStats then lastMeterPaint="Damage report disabled";return end
    local values={}
    for i=1,3 do
        local v=Read(statValues[i].GetText,statValues[i])
        values[i]=type(v)=="string" and v or "unavailable"
    end
    lastMeterPaint=(root:IsShown() and "Banner shown" or "Banner hidden")..": "..table.concat(values," / ")
end
function R.GetMeterPresentationStatus()return lastMeterPaint end
local function FadeResultSound(data)
    if current~=data or not data.soundOwner then return end
    local owner=data.soundOwner;data.soundOwner=nil
    if ns.CountdownAudio then ns.CountdownAudio.Stop(owner,550) end
end
-- Cosmetic frames are independent of protected gameplay actions. Only
-- the confirmed ordinary live result may reveal during known lockdown.
function R.ReadingTime(series)
    local mode=S.Get("resultDuration")
    return (series and 6.5 or 5.3)+(mode=="short" and -2 or mode=="extended" and 3 or 0)
end
local function HoldResult(data,seconds)
    data.exiting=false
    local started=Now();data.holdUntil=started and started+seconds or nil
    Arm(seconds,function()
        -- A missing callback must still resolve into a readable result.
        -- Never keep the banner or its notification reservation indefinitely.
        if data.meterCollecting then
            data.meterFinished=true;data.meterCollecting=false
            PaintMeterTotals(data);ObserveMeterPaint(data)
            HoldResult(data,R.ReadingTime(false))
            return
        end
        local L=ns.CompetitiveLifecycle
        if data.live and not data.privateTournament and not data.series and L and L.GetResultRating and not data.rankWaited then
            local state,_,_,untilTime=L.GetResultRating(data.auditCycle)
            local now=Now()
            if state=="pending" and now and Number(untilTime) and untilTime>=now then
                -- Keep the exact result visible until the existing bounded
                -- peer window closes; never extend its sound or replay it.
                data.rankWaited=true;data.waitingRank=true
                FadeResultSound(data)
                HoldResult(data,math.min(13,untilTime-now+.75))
                return
            end
        end
        data.waitingRank=nil
        data.exiting=true
        if ending then
            M.Stop(rank);M.Stop(ending)
            if data.rankText then rank.label:SetText(data.rankText) end
            ending.refresh()
        end
        CancelCombatRetry()
        FadeResultSound(data)
        M.Value(animation,1,0,.55,function(_,p)
            Progress(p)
            if p<=0 then Finish() end
        end,"Duel Result Effects",function()if current==data then Clear()end end)
    end)
end
local function Show(data)
    if not data.live and R.BlocksNotifications() then return false,"Wait for the duel result to finish." end
    if not S.Get("duelResultVisual") or (not Idle() and not data.combatBanner) then return false end
    Clear(data);Build();current=data;Layout()
    if data.live then
        data.edgeSuppressed=ns.DuelBoundaryUI and Read(ns.DuelBoundaryUI.IsWarningVisible)==true or false
        WakeNotifications(true)
    end
    local win=data.outcome=="won" or data.outcome=="they_fled"
    data.win=win
    background:SetVertexColor(1,win and 1 or .39,win and 1 or .36)
    heading:SetText(Tr(data.series and (win and "SERIES VICTORY" or "SERIES DEFEAT") or data.champion and "CHAMPION" or data.spectated and "MATCH WINNER" or win and "VICTORY" or "DEFEAT"))
    if win then heading:SetTextColor(1,.79,.37);edge.texture:SetVertexColor(.95,.58,.14)
    else heading:SetTextColor(1,.53,.42);edge.texture:SetVertexColor(.66,.09,.07) end
    local opponent=data.opponent or Tr("your opponent")
    if data.series then subtitle:SetText(Fmt("Showdown complete  ·  %s",opponent))
    elseif data.champion then subtitle:SetText(Fmt("%s wins the tournament",data.champion))
    elseif data.spectated then subtitle:SetText(Fmt("%s defeated %s",data.winnerName or Tr("Winner"),opponent))
    elseif data.outcome=="they_fled" then subtitle:SetText(Fmt("%s retreated",opponent))
    elseif data.outcome=="fled" then subtitle:SetText(Fmt("You retreated from %s",opponent))
    else subtitle:SetText(Fmt(win and "You defeated %s" or "You were defeated by %s",opponent)) end
    local series=data.series==true
    meta:SetShown(not series);rank:SetShown(not series);detail:SetShown(not series);data.hideStats=S.Get("showCombatTotals")==false and not data.privateTournament and not data.tournament
    strip:SetShown(not series and not data.hideStats)
    seriesScore:SetShown(series);seriesCaption:SetShown(series);seriesGlow:SetShown(series)
    if series then
        local gold=win and "|cffffd987" or "|cffe28c83"
        seriesScore:SetText(gold..data.score.."|r  |cffb9a17c:|r  |cffd1c9bc"..data.opponentScore.."|r")
        seriesCaption:SetText(Fmt("BEST OF %d  ·  UNRANKED",data.bestOf))
        seriesGlow:SetVertexColor(win and 1 or .85,win and .63 or .12,win and .18 or .07,1)
    end
    local duration=data.duration
    meta:SetText(duration and Fmt("Duel duration: %02d:%02d",math.floor(duration/60),math.floor(duration%60)) or Tr("Duration not observed"))
    if data.privateTournament then
        rank.label:SetText(Tr("Tournament result"))
        detail:SetText(Tr("PRIVATE TEST  •  Awaiting organizer confirmation"))
    elseif data.tournament then
        rank.label:SetText(Fmt("Series: %d - %d",data.score,data.opponentScore))
        detail:SetText(Fmt("LOCAL TEST  •  %s",Tr(data.champion and "Tournament complete" or data.spectated and (data.complete and "Series complete" or "Tournament game") or data.complete and (data.advanced and "Series won" or "Series lost") or "Tournament game")))
    else
        if data.preview then ShowRating(data,Fmt("%+d Rating",win and 10 or -9),win and 10 or -9)
        else rank.label:SetText(Tr("Rating not confirmed")) end
        detail:SetText("")
    end
    statTargets=data.preview and not data.tournament and not series and sampleStats or nil
    statsSettled=false
    for i,v in ipairs(statValues) do v:SetText(Tr("Not available")) end
    data.meterCollecting=not data.hideStats and data.live and not data.privateTournament and not series and not data.meterFinished
        and ns.DuelMeter and ns.DuelMeter.IsCollecting(data.auditCycle) or false
    PaintMeterTotals(data)
    vignettePulse=S.Get("duelResultVignette")==true and not S.Get("reduceMotion")
    root:Show();edge:SetShown(S.Get("duelResultVignette")==true and not data.edgeSuppressed)
    Progress(0)
    if ending then
        parts.decorate(win,0,not data.privateTournament and not data.tournament)
        ending.start(data)
    end
    if data.live and data.auditCycle and ns.EventAudit then pcall(ns.EventAudit.Display,data.auditCycle) end
    if ns.CountdownAudio and data.audible~=false then
        local cue=win and "victory" or "defeat"
        if ns.CountdownAudio.PlayResult(win and "victory" or "defeat",not data.live,true) then
            data.soundOwner=data.live and cue or "resultPreview"
        end
    end
    -- One reveal, one hold, one exit on the existing shared driver.
    local function FailedResult()
        if current==data then
            if not data.revealed then Presentation(data,"failed") end
            Clear()
        end
    end
    if M.Value(animation,0,1,.68,function(_,p)Progress(p)end,"Duel Result Effects",FailedResult)==false then
        if not data.revealed then Presentation(data,"failed") end
        return false
    end
    if ending and not data.privateTournament and not data.tournament then
        M.Value(ending,0,1,series and 2.8 or 1.48,function(_,p)
            if current==data and not data.exiting then ending.paint(p) end
        end,"Duel ending",function()ending.clear()end)
    end
    ObserveMeterPaint(data)
    local wait=data.meterCollecting and ns.DuelMeter.GetPresentationWaitLimit()
    HoldResult(data,wait or R.ReadingTime(data.series))
    return true
end
-- Keep confirmed ordinary knockout banners independent of combat lockdown.
-- Other results retain the existing bounded combat deferral.
local RESULT_DEFER_LIMIT=5
local LIVE_COMBAT_DEFER_LIMIT=12
local function PendingValid(data)
    if not S.Get("duelResultVisual") or not ns.Client.IsSupported()
        or (ns.EditMode and ns.EditMode.IsActive()) then return false end
    local snap=Read(ns.DuelDetection.GetSnapshot)
    if not snap or snap.scope~="LOCAL" or snap.state~="idle" or snap.active or snap.challenge then return false end
    if data.live and not data.series and (not snap.last or snap.last.id~=data.auditCycle) then return false end
    return true
end
local function ResolvePending(regen)
    local data=pending
    if not data then return end
    local t=Now()
    if not t or not PendingValid(data) then Clear();return end
    local idle=Idle()
    if t>data.presentationUntil+.25 or (t>=data.presentationUntil and not idle) then
        Presentation(data,"expired");Clear();return
    end
    if idle then
        if not Show(data) and pending==data then Presentation(data,"failed");Clear() end
    else
        -- Combat-end events can precede a readable idle flag. Retry once,
        -- then wait for the original deadline, never a permanent ticker.
        local remaining=data.presentationUntil-t
        Arm(regen==true and math.min(.15,remaining) or remaining,ResolvePending)
    end
end
local function PresentOrDefer(data)
    if not data.live and R.BlocksNotifications() then return false,"Wait for the duel result to finish." end
    local idle=Idle()
    if data.live and not data.privateTournament and not data.series and not data.tournament
        and (data.outcome=="won" or data.outcome=="lost") and Read(InCombatLockdown)==true then
        data.combatBanner=true
        return Show(data)
    end
    if idle then return Show(data) end
    local t=Now()
    if not t or not C_Timer or type(C_Timer.NewTimer)~="function" then
        return false
    end
    Clear();pending=data
    data.presentationUntil=t+(data.live and not idle and LIVE_COMBAT_DEFER_LIMIT or RESULT_DEFER_LIMIT)
    if data.live then Presentation(data,"queued");WakeNotifications(true) end
    Arm(data.presentationUntil-t,ResolvePending)
    return true
end
-- A visible combat banner can receive final meter data after regen. Keep
-- the existing one-shot retry for early regen flags.
ResolveVisibleCombat=function(regen)
    local data=current
    if not data or data.exiting or not data.combatBanner then return end
    if not PendingValid(data) or not root or not root:IsShown() then return end
    if Idle() then
        data.combatBanner=nil
        CancelCombatRetry()
        if ending then ending.refresh() end
        -- The collection watchdog already covers the full recovery window.
        -- Do not restart it when combat ends.
    elseif regen and not data.combatRetried and C_Timer and type(C_Timer.NewTimer)=="function" then
        data.combatRetried=true
        CancelCombatRetry()
        local armed
        armed=C_Timer.NewTimer(.15,function()
            if combatRetry~=armed then return end
            combatRetry=nil
            if current==data then ResolveVisibleCombat(false) end
        end)
        combatRetry=armed
    end
end
local function CaptureDuration(s)
    local a=s.active
    if not a then return end
    if tracked~=a.id then
        tracked=a.id;deadline=nil
        if ns.DuelEnding then ns.DuelEnding.Begin(a) end
    end
    if s.reason=="countdown_observed" and Number(a.countdown) and a.countdown>=0 and a.countdown<=10 then
        local e=s.trace and s.trace[#s.trace]
        if e and e.cycle==a.id and e.reason=="countdown_observed" and Number(e.time) then
            local start=e.time+a.countdown
            deadline=deadline and math.min(deadline,start) or start
        end
    end
end
-- Pure eligibility is shared with the notification gate. Detector listeners
-- run in unspecified order, so an eligible unconsumed result reserves its
-- presentation even before this owner's own Receive callback executes.
local function Eligible(s)
    local l=s and s.last
    if not s or s.scope~="LOCAL" or s.state~="idle" or s.active or s.challenge
        or not S.Get("duelResultVisual") or not l or not Number(l.id)
        or l.duelMode=="showdown" or (l.kind~="standard" and l.kind~="unclassified")
        or l.reason~="matching_result_and_finish" or l.outcomeObserved~=true
        or l.finishObserved~=true or l.resultObserved~=true or l.conflict~=false
        or (l.outcome~="won" and l.outcome~="lost" and l.outcome~="fled" and l.outcome~="they_fled") then return nil end
    local n=Now()
    if not n or not Number(l.endedAt) or n-l.endedAt>2 or l.endedAt>n+.1 then return nil end
    return l
end
function R.GetEventExpectation(r)
    if not unsubscribe then return false end
    return Eligible({scope="LOCAL",state="idle",last=r})~=nil
end
-- Cycle-scoped read-only reservation for the regular duel widget. Pending,
-- visible, extended meter hold and exit all use this same presentation owner.
-- Expose only the ending's validated award for this exact live duel.
function R.GetWidgetXP(cycle)
    local data=current
    if data and data.live and not data.preview and not data.series and data.auditCycle==cycle
        and type(data.xp)=="number" and data.xp>0 then return data.xp end
end
function R.GetWidgetResultHold(cycle)
    if not unsubscribe or not S.Get("duelResultVisual") then return nil end
    local data=current or pending
    if data and data.live and data.auditCycle==cycle and not data.series then return true end
    if lastSeen==cycle then
        if presentationStatus=="displayed" then return false end
        return nil
    end
    if Number(cycle) and cycle>lastSeen then
        local l=Eligible(ns.DuelDetection.GetSnapshot())
        if l and l.id==cycle then return true end
    end
end
function R.BlocksNotifications()
    if not unsubscribe or not S.Get("duelResultVisual") then return false end
    local s=ns.DuelDetection.GetSnapshot()
    if not s or s.state~="idle" or s.active or s.challenge then return false end
    if (pending and pending.live) or (current and current.live) then return true end
    local l=Eligible(s)
    return l~=nil and l.id>lastSeen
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
    local duration=start and Number(l.endedAt) and l.endedAt>=start and l.endedAt-start or nil
    if l.duelMode=="showdown" and ns.DuelEnding then ns.DuelEnding.Round(l,duration) end
    -- Series results are shown only after the Showdown engine confirms both observations.
    if not Eligible(s) then presentationStatus="not_eligible";return end
    presentationStatus="detected"
    local opponent=l.opponent and l.opponent.display
    if type(opponent)~="string" or #opponent>128 or #opponent==0 then opponent=nil end
    local data={live=true,outcome=l.outcome,opponent=opponent,duration=duration,privateTournament=l.duelMode=="tournament",auditCycle=l.id}
    if l.opponent then
        data.guid=l.opponent.guid
        local meta=l.opponent.metadata
        if meta and meta.guid==data.guid and meta.scope=="LOCAL" then data.class=meta.class end
    end
    local audit=ns.EventAudit
    if audit then pcall(audit.Mark,l.id,"result","attempted") end
    local accepted=PresentOrDefer(data)
    if accepted and audit then pcall(audit.Mark,l.id,"result","completed") end
    if not accepted and presentationStatus=="detected" then Presentation(data,"failed") end
end
-- The single meter owner supplies only the exact active result cycle.
-- This is temporary session evidence, not persisted duel statistics.
local function MeterResult(_,cycle,totals)
    local data=current or pending
    if not data or not data.live or data.auditCycle~=cycle or data.privateTournament or data.series then return false,"matching result unavailable" end
    if data.hideStats or data.meterFinished then return false,"meter presentation already resolved" end
    local wasCollecting=data.meterCollecting
    data.waitingRank=nil;data.rankWaited=nil
    data.meterFinished=true;data.meterCollecting=false;data.meterTotals=totals
    if pending==data then return false,"queued for deferred banner" end
    if current~=data or not root or not root:IsShown() then return false,"result no longer visible" end
    if not totals then
        PaintMeterTotals(data);ObserveMeterPaint(data)
        if wasCollecting and not data.exiting then HoldResult(data,R.ReadingTime(false)) end
        return false,"no eligible totals"
    end
    -- A late update may arrive during the exit animation. Stop that
    -- animation before extending the hold, without replaying the cue.
    M.Stop(animation);Progress(1)
    PaintMeterTotals(data);ObserveMeterPaint(data)
    -- Keep the normal full reading interval AFTER the final numbers arrive.
    HoldResult(data,R.ReadingTime(false))
    return true
end
function R.Preview(outcome,audible,worldPreview)
    if R.BlocksNotifications() then return false,"Wait for the duel result to finish." end
    if not ns.Client.IsSupported() or not Idle() then return false,"Finish combat first" end
    local snap=ns.DuelDetection.GetSnapshot()
    if snap.state~="idle" or snap.challenge or snap.active then return false,"Finish your duel first" end
    if ns.EditMode and ns.EditMode.IsActive() then return false,"Exit Edit Mode first" end
    if not S.Get("duelResultVisual") then return false,"Enable the duel result first" end
    if ns.DuelCountdown then ns.DuelCountdown.CancelCinematicPreview() end
    local data={preview=true,outcome=outcome=="lost" and "lost" or "won",opponent="Thornblade",duration=28,audible=audible,worldPreview=worldPreview==true}
    if data.worldPreview then return PresentOrDefer(data) end
    return Show(data)
end
function R.CancelPreview()
    if (pending and pending.preview) or (current and current.preview and not current.series) then Clear();return true end
    return false
end
-- A series finale never trusts a caller-supplied live score. Read the
-- completed, mutually committed engine snapshot and verify its round totals.
local function SeriesData(s,preview,finish)
    if type(s)~="table" or s.state~="complete" or s.rankEligible~=false
        or (s.bestOf~=3 and s.bestOf~=5) or type(s.peer)~="table"
        or type(s.peer.name)~="string" or #s.peer.name==0 or #s.peer.name>128
        or not Number(s.score) or not Number(s.opponentScore)
        or s.score~=math.floor(s.score) or s.opponentScore~=math.floor(s.opponentScore)
        or s.score<0 or s.opponentScore<0 or type(s.rounds)~="table" then return nil end
    local needed=(s.bestOf+1)/2
    if not ((s.score==needed and s.opponentScore<needed) or (s.opponentScore==needed and s.score<needed)) then return nil end
    if #s.rounds~=s.score+s.opponentScore then return nil end
    local won,lost=0,0
    for _,row in ipairs(s.rounds) do
        if type(row)~="table" then return nil end
        if row.outcome=="won" then won=won+1 elseif row.outcome=="lost" then lost=lost+1 else return nil end
    end
    if won~=s.score or lost~=s.opponentScore then return nil end
    local rounds,title
    if ns.DuelEnding then
        rounds,title=ns.DuelEnding.Series(s)
        if not rounds then return nil end
    end
    return {series=true,preview=preview,outcome=won==needed and "won" or "lost",rounds=rounds,title=title,class=s.peer.class,
        opponent=s.peer.name,guid=s.peer.guid,score=won,opponentScore=lost,bestOf=s.bestOf,finish=finish}
end
local function SeriesIdle(live)
    local snap=ns.DuelDetection.GetSnapshot()
    return (Idle() or live and Read(InCombatLockdown)==true) and ns.Client.IsSupported() and snap and snap.state=="idle" and not snap.active and not snap.challenge
        and not (ns.EditMode and ns.EditMode.IsActive())
end
-- Studio's countdown, finale and recap all follow the same sample series.
function R.ShowdownSample(outcome,best)
    if (best~=3 and best~=5) or (outcome~="won" and outcome~="lost") then return end
    local s={state="complete",rankEligible=false,bestOf=best,peer={name="Gåsens"},score=0,opponentScore=0,rounds={}}
    local path=best==5 and "LLWWW" or "WLW"
    for i=1,best do
        local won=(path:sub(i,i)=="W")==(outcome=="won")
        if won then s.score=s.score+1 else s.opponentScore=s.opponentScore+1 end
        s.rounds[i]={outcome=won and "won" or "lost"}
    end
    return s
end
function R.PreviewShowdownFinale(outcome,best,finish)
    if not SeriesIdle() then return false end
    local data=SeriesData(R.ShowdownSample(outcome,best),true,finish)
    return data and Show(data) or false
end
function R.ShowShowdownFinale(finish,reviewed)
    local L=ns.ShowdownSession
    if not SeriesIdle(true) or not L or not L.IsEnabled() then return false end
    local s=L.GetSnapshot()
    if not s or s.scope~="SHOWDOWN" or type(s.id)~="string" or type(s.peer)~="table"
        or type(s.peer.guid)~="string" then return false end
    local key=s.id..":"..s.peer.guid
    if lastSeriesKey==key then return false end
    local data=SeriesData(s,false,finish)
    if not data then return false end
    data.live=true;data.combatBanner=not Idle();data.reviewed=reviewed
    if not Show(data) then return false end
    lastSeriesKey=key
    return true
end
function R.IsShowdownFinaleVisible() return current~=nil and current.series==true and root and root:IsShown() end
function R.CancelShowdownFinale() if current and current.series then Clear() end end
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
function R.RecordingSaved()
    if ending and current and current.live and not current.exiting then ending.refresh() end
end
function R.Refresh()
    if not S.Get("duelResultVisual") then if current and current.series then Finish() else Clear() end;return end
    local prior=current and current.rankState
    RefreshRankLabel(current)
    if ending and current then ending.refresh() end
    if current and not current.exiting and current.rankState~="pending"
        and (current.waitingRank or prior=="pending") then
        local now=Now()
        local waiting=current.waitingRank;current.waitingRank=nil
        if waiting or now and current.holdUntil and current.holdUntil<now+3.2 then
            HoldResult(current,3.2)
        end
    end
    if edge then
        edge:SetShown(current~=nil and S.Get("duelResultVignette")==true and not current.edgeSuppressed)
        PaintVignette()
        if current and S.Get("reduceMotion") then
            PaintStats(1);ResultPose(parts,1)
            if ending then
                M.Stop(rank);M.Stop(ending)
                if current.rankText then rank.label:SetText(current.rankText) end
                ending.paint(1)
            end
        end
    end
end
function R.SuppressVignette()
    if current and current.live and not current.edgeSuppressed then
        current.edgeSuppressed=true;vignettePulse=false
        if edge then edge:SetAlpha(0);edge:Hide() end
    end
end
function R.IsVignetteVisible() return edge~=nil and edge:IsShown() end
function R.GetDiagnosticResources()
    return {subscriptions=unsubscribe and 1 or 0,timers=(timer and 1 or 0)+(combatRetry and 1 or 0),presentationStatus=presentationStatus}
end
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do events:RegisterEvent(e) end
pcall(events.RegisterEvent,events,"PLAYER_LOGOUT")
pcall(events.RegisterEvent,events,"PLAYER_DEAD")
pcall(events.RegisterEvent,events,"RESURRECT_REQUEST")
events:SetScript("OnEvent",function(self,event)
    if event=="PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        if ns.Client.IsSupported() then
            local s=ns.DuelDetection.GetSnapshot()
            lastSeen=s.last and s.last.id or 0
            unsubscribe=ns.DuelDetection.Subscribe(Receive)
            if ns.UpdateNotices and ns.DuelMeter then
                local _,channel=ns.UpdateNotices.GetBuild()
                if channel=="beta" or channel=="dev" or channel=="release" and ns.Client.ReleaseMeterEnabled then
                    ns.DuelMeter.EnableAutomatic(MeterResult)
                end
            end
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        ResolvePending(true);ResolveVisibleCombat(true)
    elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGOUT"
        or event=="PLAYER_DEAD" or event=="RESURRECT_REQUEST" then Clear()
    else Layout() end
end)
