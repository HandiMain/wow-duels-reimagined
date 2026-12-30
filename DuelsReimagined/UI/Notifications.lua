local _,ns=...
-- Shared, bounded presentation queue. Update producer and simulated promotion preview.
-- No gameplay, network, patch-catalogue or ranking writes.
local N={};ns.Notifications=N
local S,C,M,Settings=ns.Style,ns.Style.color,ns.Motion,ns.Settings
local Audio=ns.AudioPlayback
local WIDTH,BODY,CONNECTOR=410,183,35
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\NotificationArt.png"
local SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\General.mp3"
local PROMOTION_SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\RankPromotion.mp3"
local PROMOTION_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RankPromotionArt.tga"
local RECORD_SOUND=SOUND:gsub("General%.mp3$","Record.mp3")
local TOURNAMENT_SOUND=SOUND:gsub("General%.mp3$","Tournament.mp3")
-- Keep the existing minimum reading times independent of shorter cues.
local PROMOTION_SOUND_SECONDS=8.04
local ACHIEVEMENT_SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\Achievement.mp3"
local ACHIEVEMENT_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\AchievementNotificationArt.png"
local ACHIEVEMENT_SOUND_SECONDS=6.426094
local ACH_BODY,ACH_CONNECTOR,ACH_OVERLAP=140,51,19
local WARNING_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\WarningNotificationArt.png"
local WARNING_SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\Warning.mp3"
local WARNING_SOUND_SECONDS=1.227750
local WARN_WIDTH,WARN_BODY,WARN_EXTENSION=320,72,14
local card=CreateFrame("Frame","DuelsReimaginedNotificationCard",UIParent)
card:SetSize(WIDTH,BODY+CONNECTOR);card:SetFrameStrata("HIGH")
card:SetClampedToScreen(true);card:EnableMouse(true);card:Hide()
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Notifications",card) end
local function Position(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
end
-- Shared timeline bound: used by renderer, live celebration and Studio playback.
local function Clamp(v)return math.max(0,math.min(1,v)) end
-- Shared visual construction and paint; each view owns its own regions.
local function NewNotificationView(card,actions)
local panel=CreateFrame("Frame",nil,card);panel:SetSize(WIDTH,BODY)
-- Padded, 2x notification art and clean shared HUD buttons. Do not sample
-- neighbouring atlas cells or baked-over text from the original mockup.
local function SmoothTexture(t)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
end
local function Region(parent,layer,x,y,w,h,ax,ay,aw,ah)
    local t=parent:CreateTexture(nil,layer);t:SetTexture(ART);SmoothTexture(t)
    t:SetTexCoord((ax+.5)/1024,(ax+aw-.5)/1024,(ay+.5)/512,(ay+ah-.5)/512)
    Position(t,parent,x,y,w,h);return t
end
local defaultBackground=Region(panel,"BACKGROUND",0,0,WIDTH,BODY,8,8,792,356)
-- Ornaments have their own alpha cells, no rectangular backdrop baked into
-- the frame. Reserve a clean centered text lane between their inner tips.
local ornamentLeft=Region(panel,"ARTWORK",32,14,88,20,820,112,192,44)
local ornamentRight=Region(panel,"ARTWORK",290,14,88,20,820,168,192,44)
local connector=Region(card,"ARTWORK",0,BODY,WIDTH,CONNECTOR,8,372,792,66)
local glow=Region(panel,"OVERLAY",WIDTH/2-88,-38,176,58,820,8,192,88)
glow:SetAlpha(0)
local emblem=panel:CreateTexture(nil,"ARTWORK")
emblem:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
SmoothTexture(emblem)
Position(emblem,panel,37,53,69,69)
local function Label(text,size,color,x,y,w,h)
    local v=ns.NotificationContent.BindText(S.Text(panel,text,size,color),text);v:SetJustifyH("CENTER");Position(v,panel,x,y,w,h);return v
end
local category=Label("Addon update",13,C.pale,118,12,174,24)
local heading=Label("",18,C.pale,120,48,264,32)
local description=Label("",12,C.text,120,82,264,56)
description:SetWordWrap(true)
-- The approved rank card is a distinct content layer inside the SAME card.
-- Text and the shared rank emblem remain live, never baked into artwork.
local promotion=CreateFrame("Frame",nil,panel);promotion:SetAllPoints(panel);promotion:Hide()
local function PromotionArt(x,y,w,h,u1,u2,v1,v2,layer,sub)
    local t=promotion:CreateTexture(nil,layer or "ARTWORK",nil,sub or 0)
    t:SetTexture(PROMOTION_ART);SmoothTexture(t);t:SetTexCoord(u1,u2,v1,v2)
    Position(t,promotion,x,y,w,h);return t
end
-- The promotion's glows must be visible above the parent card's artwork.
local rankHeaderGlow=PromotionArt(64,-58,282,94,0,1,352/512,1,"BACKGROUND")
PromotionArt(37,12,125,158,0,.5,96/512,352/512,"ARTWORK")
local rankHalo=PromotionArt(28,25,143,143,.5,1,96/512,352/512,"ARTWORK",1)
rankHeaderGlow:SetAlpha(0);rankHalo:SetAlpha(0)
PromotionArt(55,-20,300,47,0,1,0,96/512,"ARTWORK",2)
local rankStage=CreateFrame("Frame",nil,promotion)
Position(rankStage,promotion,43,39,113,113);rankStage:EnableMouse(false)
local oldRankArt=ns.CompetitiveUI.CreateRankEmblem(rankStage,113,false)
oldRankArt:ClearAllPoints();oldRankArt:SetSize(113,113);oldRankArt:SetPoint("CENTER",rankStage,"CENTER");oldRankArt:Hide()
local rankArt=ns.CompetitiveUI.CreateRankEmblem(rankStage,113,false)
rankArt:ClearAllPoints();rankArt:SetSize(113,113);rankArt:SetPoint("CENTER",rankStage,"CENTER")
local function RankLabel(value,size,color,x,y,w,h,parent)
    parent=parent or promotion
    local t=ns.NotificationContent.BindText(S.Text(parent,value,size,color),value);t:SetJustifyH("CENTER")
    Position(t,parent,x,y,w,h);return t
end
local rankCategory=RankLabel("",13,C.pale,76,-9,258,27)
local congrats=RankLabel("Congratulations!",15,C.text,169,38,222,24)
local newRank=RankLabel("",25,C.pale,166,65,228,36)
local transition=RankLabel("",13,C.pale,155,107,243,24)
local ratingGain=RankLabel("",16,{.49,.92,.30,1},164,137,232,25)
-- The existing rank pennant owns the backing. The notification-specific
-- atlas contains only transparent emblems; the Statistics icons stay intact.
local RECORD_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RecordNotificationEmblems.png"
local function RecordCell(t,index)
    if type(index)~="number" or index~=math.floor(index) or index<1 or index>9 then
        t:SetTexture(nil);return false
    end
    local x,y=(index-1)%4*128,math.floor((index-1)/4)*128
    t:SetTexture(RECORD_ART)
    t:SetTexCoord((x+.5)/512,(x+127.5)/512,(y+.5)/512,(y+127.5)/512)
    return true
end
local recordIcon=promotion:CreateTexture(nil,"OVERLAY");SmoothTexture(recordIcon)
Position(recordIcon,promotion,49,47,101,101);recordIcon:Hide()
local recordArrow=promotion:CreateTexture(nil,"OVERLAY");SmoothTexture(recordArrow)
Position(recordArrow,promotion,263,92,30,30);RecordCell(recordArrow,9);recordArrow:Hide()
local recordTitle=RankLabel("",21,{.45,.79,1,1},163,40,230,47)
local recordOld=RankLabel("",21,{1,.79,.38,1},163,88,100,38)
recordOld:SetJustifyH("RIGHT")
local recordStage=CreateFrame("Frame",nil,promotion)
Position(recordStage,promotion,293,88,100,38);recordStage:EnableMouse(false)
local recordValue=CreateFrame("Frame",nil,recordStage)
recordValue:SetSize(100,38);recordValue:SetPoint("CENTER",recordStage,"CENTER");recordValue:EnableMouse(false)
local recordNew=RankLabel("",21,{1,.79,.38,1},0,0,100,38,recordValue)
recordNew:SetJustifyH("LEFT")
local recordExtra=RankLabel("",13,C.pale,163,137,230,25)
for _,entry in ipairs({{recordTitle,230,47},{recordOld,100,38},{recordNew,100,38},{recordExtra,230,25}}) do
    entry[1]:Hide()
    if S.ConstrainText then S.ConstrainText(entry[1],entry[2],entry[3],9) end
end
-- Qualification uses the shared competitive plaque and the existing
-- tournament trophy art, not another toast frame or external asset.
local qualification=CreateFrame("Frame",nil,promotion);qualification:SetAllPoints(promotion);qualification:Hide()
local trophy=qualification:CreateTexture(nil,"OVERLAY");SmoothTexture(trophy)
Position(trophy,qualification,62,54,76,76)
local bracketLines={}
for i,rect in ipairs({{31,54,22,2},{31,130,22,2},{51,54,2,78},{52,92,10,2},{137,92,10,2},{146,77,2,32},{147,77,12,2},{147,107,12,2}}) do
    local t=qualification:CreateTexture(nil,"ARTWORK")
    t:SetColorTexture(.8,.61,.29,.8);Position(t,qualification,unpack(rect));bracketLines[i]=t
end
local qualTitle=RankLabel("",23,C.pale,165,48,230,54)
local qualRound=RankLabel("",14,C.text,165,112,230,34)
local rankColors={Aspirant={.76,.53,.32,1},Contender={.77,.81,.86,1},
    Veteran={.97,.77,.36,1},Duelist={.45,.79,1,1},
    Master={.58,.81,1,1},Grandmaster={1,.65,.28,1}}
-- Achievement artwork is extracted from the approved rendered concept.
-- Only the art is static. All strings and the achievement icon are live.
local achievement=CreateFrame("Frame",nil,panel);achievement:SetAllPoints(panel);achievement:Hide()
local function AchArt(parent,layer,x,y,w,h,ax,ay,aw,ah)
    local t=parent:CreateTexture(nil,layer);t:SetTexture(ACHIEVEMENT_ART);SmoothTexture(t)
    t:SetTexCoord((ax+.5)/1024,(ax+aw-.5)/1024,(ay+.5)/512,(ay+ah-.5)/512)
    Position(t,parent,x,y,w,h);return t
end
local achGlow=AchArt(achievement,"BACKGROUND",77,-36,256,58,400,300,512,116)
local achBody=AchArt(achievement,"ARTWORK",0,0,WIDTH,ACH_BODY,8,8,820,280)
local achConnector=AchArt(card,"ARTWORK",122,ACH_BODY-ACH_OVERLAP,166,ACH_CONNECTOR,8,300,332,103)
achConnector:Hide();achGlow:SetAlpha(0)
local achIcon=achievement:CreateTexture(nil,"OVERLAY");SmoothTexture(achIcon)
Position(achIcon,achievement,11,35,96,96)
local function AchLabel(value,size,color,x,y,w,h)
    local t=ns.NotificationContent.BindText(S.Text(achievement,value,size,color),value);t:SetJustifyH("CENTER")
    Position(t,achievement,x,y,w,h)
    if S.ConstrainText then S.ConstrainText(t,w,h,8) end
    return t
end
local achCategory=AchLabel("ACHIEVEMENT UNLOCKED",13,C.pale,71,13,268,24)
local achTitle=AchLabel("",22,C.pale,110,49,208,38)
local achDescription=AchLabel("",12,C.text,110,86,208,40);achDescription:SetWordWrap(true)
-- Align the live labels to the wreath artwork optical center.
local achPoints=AchLabel("",20,C.pale,326,58,61,28)
local achPointsLabel=AchLabel("Points",11,C.pale,326,83,61,18)
-- Compact warning: independent alpha plaque, sculpted medallion,
-- connector and close art. No world pixels or sample text are used.
local warning=CreateFrame("Frame",nil,panel);warning:SetAllPoints(panel);warning:Hide()
local function WarnArt(parent,layer,x,y,w,h,ax,ay,aw,ah)
    local t=parent:CreateTexture(nil,layer);t:SetTexture(WARNING_ART);SmoothTexture(t)
    t:SetTexCoord((ax+.5)/1024,(ax+aw-.5)/1024,(ay+.5)/256,(ay+ah-.5)/256)
    Position(t,parent,x,y,w,h);return t
end
WarnArt(warning,"BACKGROUND",52,5,268,64,4,4,516,128)
local warningIconStage=CreateFrame("Frame",nil,warning)
warningIconStage:SetSize(74,70);warningIconStage:SetPoint("CENTER",warning,"TOPLEFT",37,-36)
warningIconStage:EnableMouse(false)
WarnArt(warningIconStage,"ARTWORK",0,0,74,70,528,4,148,140)
local warningConnector=WarnArt(card,"ARTWORK",147,64,26,22,684,4,52,43)
warningConnector:Hide()
local function WarnLabel(value,size,color,x,y,w,h)
    local t=ns.NotificationContent.BindText(S.Text(warning,value,size,color),value);t:SetJustifyH("LEFT")
    Position(t,warning,x,y,w,h)
    if S.ConstrainText then S.ConstrainText(t,w,h,8) end
    return t
end
local warningTitle=WarnLabel("",15,{1,.79,.38,1},82,13,207,23)
local warningDescription=WarnLabel("",12,C.text,82,37,213,23)
warningDescription:SetWordWrap(true)

local function Button(text,x,w,gold,fn)
    local b=CreateFrame("Button",nil,panel);Position(b,panel,x,142,w,27)
    b:RegisterForClicks("LeftButtonUp")
    local tx=b:CreateTexture(nil,"BACKGROUND");tx:SetAllPoints(b);tx:SetTexture(ART);SmoothTexture(tx)
    local function Paint()
        -- Derived from the existing HUD buttons; independent alpha padding
        -- eliminates the abrupt opaque rectangle around the gold face.
        local ax=gold and 320 or 8
        tx:SetTexCoord((ax+.5)/1024,(ax+279.5)/1024,448.5/512,503.5/512)
        local v=b.down and .74 or b.hover and 1 or .91;tx:SetVertexColor(v,v,v,1)
    end
    local label=ns.NotificationContent.BindText(S.Text(b,text,12,C.text),text);label:SetAllPoints(b);label:SetJustifyH("CENTER")
    if label.SetJustifyV then label:SetJustifyV("MIDDLE") end
    b:SetScript("OnEnter",function() b.hover=true;Paint() end)
    b:SetScript("OnLeave",function() b.hover=false;b.down=false;Paint() end)
    b:SetScript("OnMouseDown",function() b.down=true;Paint() end)
    b:SetScript("OnMouseUp",function() b.down=false;Paint() end)
    b:SetScript("OnClick",fn);Paint();return b
end
local updateAction=Button("Get update",62,147,false,function()if actions.open then actions.open()end end)
local updateDismiss=Button("Remind tomorrow",224,140,true,function()if actions.dismiss then actions.dismiss(true)end end)
local close=CreateFrame("Button",nil,panel);Position(close,panel,WIDTH-35,12,18,18)
local closeText=S.Text(close,"×",14,C.pale);closeText:SetAllPoints(close);closeText:SetJustifyH("CENTER")
close:SetScript("OnClick",function()if actions.dismiss then actions.dismiss(false)end end)
local function Visible(region,show) if show then region:Show() else region:Hide() end end
local rankClose=close:CreateTexture(nil,"BACKGROUND")
rankClose:SetAllPoints(close);rankClose:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDArt.png")
rankClose:SetTexCoord(372.25/512,395.75/512,205.25/512,228.75/512)
SmoothTexture(rankClose);rankClose:Hide()
local warningClose=WarnArt(close,"BACKGROUND",0,0,21,22,744,4,42,44)
warningClose:Hide()
local function Ease(v)v=Clamp(v);return v*v*(3-2*v) end
-- Reuse our original DR effect textures. One bounded, mouse-inert layer
-- per existing live/embedded card; no timers, frame allocation during a
-- reveal, global flashes, copied assets or extra animation driver.
local FX_ROOT="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local fx=CreateFrame("Frame",nil,panel)
fx:SetAllPoints(panel);fx:SetFrameLevel(panel:GetFrameLevel()+8);fx:EnableMouse(false)
if fx.SetClipsChildren then fx:SetClipsChildren(true) end
local function Effect(asset,sub)
    local t=fx:CreateTexture(nil,"OVERLAY",nil,sub or 0)
    t:SetTexture(FX_ROOT..asset);SmoothTexture(t)
    if t.SetBlendMode then t:SetBlendMode("ADD") end
    t:Hide();return t
end
local charge=Effect("ProfileEffectGlow.tga",0)
local halo=Effect("BoundaryHalo.tga",1)
local shock=Effect("BoundaryHalo.tga",2)
local flash=Effect("ProfileEffectGlow.tga",3)
local sweep=Effect("ProfileEffectGlow.tga",4)
local arc=Effect("ProfileEffectArc.tga",4)
local sparks={}
for i=1,16 do
    sparks[i]={texture=Effect("ProfileEffectSpark.tga",5),
        angle=(i-1)*math.pi*2/16,travel=.75+(i%5)*.065,spin=i%2==0 and 1 or -1}
end
fx:Hide()
-- Red Alert is another pose of this same card, not another toast/clock.
-- Thin nested edge bands sit on the existing compact plaque; the text
-- and button regions remain unobstructed. All regions are allocated once.
local warningAlert=CreateFrame("Frame",nil,warning)
warningAlert:SetAllPoints(warning);warningAlert:SetFrameLevel(warning:GetFrameLevel()+3)
warningAlert:EnableMouse(false);warningAlert:Hide()
local warningBands={}
for i,thickness in ipairs({7,4,1.5}) do
    local x,y,w,h=56,7,260,60
    local band={}
    for j,rect in ipairs({{x,y,w,thickness},{x,y+h-thickness,w,thickness},
        {x,y+thickness,thickness,h-thickness*2},{x+w-thickness,y+thickness,thickness,h-thickness*2}}) do
        local t=warningAlert:CreateTexture(nil,"OVERLAY",nil,i)
        t:SetColorTexture(1,.055,.025,1);Position(t,warningAlert,unpack(rect));band[j]=t
    end
    warningBands[i]=band
end
local function WarningLight()
    local t=warningAlert:CreateTexture(nil,"OVERLAY",nil,4)
    t:SetTexture(FX_ROOT.."ProfileEffectGlow.tga");SmoothTexture(t)
    if t.SetBlendMode then t:SetBlendMode("ADD") end
    t:Hide();return t
end
local warningSweep,warningBurst=WarningLight(),WarningLight()
local function WarningPose(p)
    -- Exactly two smooth pulses in the 1.5-second alert, then steady red.
    -- Reduced motion supplies p=1, so it never pulses or moves.
    local pulse=math.sin(2*math.pi*p)^2
    warningAlert:Show()
    for i,band in ipairs(warningBands) do
        local base=i==1 and .055 or i==2 and .09 or .24
        local peak=i==1 and .14 or i==2 and .28 or .66
        for _,t in ipairs(band) do t:SetAlpha(base+peak*pulse) end
    end
    warningIconStage:SetScale(1-.10*(1-Ease(p/.22)))
    if p>=1 then warningSweep:Hide();warningBurst:Hide();return end
    local travel=p*640
    local x,y,w,h
    if travel<260 then x,y,w,h=56+travel,9,36,7
    elseif travel<320 then x,y,w,h=314,7+travel-260,7,24
    elseif travel<580 then x,y,w,h=316-(travel-320),65,36,7
    else x,y,w,h=58,67-(travel-580),7,24 end
    -- Keep the moving light inside the 320 x 72 card, even at corners.
    x=math.max(w/2,math.min(WARN_WIDTH-w/2,x))
    y=math.max(h/2,math.min(WARN_BODY-h/2,y))
    Position(warningSweep,warningAlert,x-w/2,y-h/2,w,h)
    warningSweep:SetVertexColor(1,.19,.075,1)
    warningSweep:SetAlpha(.72*math.sin(math.pi*p));warningSweep:Show()
    Position(warningBurst,warningAlert,4,3,66,66)
    warningBurst:SetVertexColor(1,.14,.045,1)
    warningBurst:SetAlpha(.75*pulse);warningBurst:Show()
end
local function PlaceEffect(t,x,y,w,h,alpha,r,g,b,rotation)
    alpha=Clamp(alpha)
    if alpha<=.002 then t:Hide();return end
    Position(t,fx,x-w/2,y-h/2,w,h)
    t:SetVertexColor(r,g,b,1);t:SetAlpha(alpha)
    if t.SetRotation then t:SetRotation(rotation or 0) end
    t:Show()
end
local function StopFX()
    warningAlert:Hide();warningSweep:Hide();warningBurst:Hide();warningIconStage:SetScale(1)
    fx:Hide()
    for _,t in ipairs({charge,halo,shock,flash,sweep,arc}) do t:Hide() end
    for _,v in ipairs(sparks) do v.texture:Hide() end
end
local function EffectsPose(m,p,level)
    if level<2 or p>=1 or Settings.Get("reduceMotion") then StopFX();return end
    local rank=m.kind=="promotion"
    local record=m.kind=="record"
    local rare=m.kind=="achievement"
    local qualified=m.kind=="tournament" and m.advancement
    if not (rank or record or rare or qualified) then StopFX();return end
    local x,y,maxRadius=99.5,95.5,70
    if rare then x,y,maxRadius=59,83,49 elseif qualified then x,y,maxRadius=100,92,60 end
    local r,g,b=1,.72,.28
    if rare then
        local colors={{1,.78,.36},{.57,1,.43},{.39,.70,1},{.80,.48,1},{1,.67,.22}}
        local c=colors[m.achievement.rarity] or colors[1];r,g,b=c[1],c[2],c[3]
    elseif record then r,g,b=.45,.78,1 end
    -- Rank milestones alone get the longer, brighter gold transition.
    local strength=level==3 and 1 or rank and .96 or .82
    if rank then r,g,b=1,.79,.34 end
    local impact=qualified and .56 or record and .54 or .44
    local before=Ease(p/impact)
    local q=Clamp((p-impact)/(1-impact))
    local blast=math.max(0,1-q*(rank and (m.placement and 1.40 or 1.65) or 3.1))
    local pulse=p<impact and 0 or blast*blast
    local tail=(1-q)^(rank and 1.25 or 2)
    fx:Show()
    -- Anticipation: rotating arc and converging sparks around the emblem.
    local gather=p<impact and before or 0
    local orbit=p<impact and (1-before)*.36+.64 or 1
    PlaceEffect(charge,x,y,maxRadius*2,maxRadius*2,
        strength*(p<impact and (rank and .16+.68*gather or .10+.55*gather) or (rank and .66 or .42)*tail),r,g,b)
    PlaceEffect(halo,x,y,maxRadius*2*orbit,maxRadius*2*orbit,
        strength*(p<impact and (rank and .20+.68*gather or .16+.52*gather) or (rank and .54 or .34)*tail),r,g,b,p*math.pi)
    PlaceEffect(arc,x,y,maxRadius*1.35,maxRadius*1.35,
        strength*(p<impact and (rank and .92 or .72)*gather or (rank and .38 or .26)*tail),r,g,b,p*math.pi*3)
    -- Impact: two expanding rings and a short localized core flash.
    local expansion=Ease(q/(rank and .78 or .58))
    PlaceEffect(shock,x,y,maxRadius*(.85+1.15*expansion),maxRadius*(.85+1.15*expansion),
        p>=impact and strength*(1-expansion)*.95 or 0,r,g,b)
    local flashSize=maxRadius*(rank and (m.placement and 1.95 or 1.78) or 1.45)
    PlaceEffect(flash,x,y,flashSize,flashSize,pulse*(rank and 1 or .94),1,.91,.65)
    -- Deterministic sparks converge, then scatter outward. Every coordinate
    -- stays within the icon lane of its existing card; no off-card debris.
    for i,sp in ipairs(sparks) do
        local use=i<=(level==3 and 16 or 12)
        local angle=sp.angle+sp.spin*(p<impact and before*.8 or .8+q*.5)
        local radius=p<impact and maxRadius*(.82-.49*before) or maxRadius*(.30+.58*Ease(q))*sp.travel
        local size=(i%3==0 and 12 or 8)*(p<impact and .65+.35*before or 1-.55*q)
        local alpha=use and strength*(p<impact and gather*.78 or tail*.98) or 0
        PlaceEffect(sp.texture,x+math.cos(angle)*radius,y+math.sin(angle)*radius,
            size,size,alpha,r,g,b,angle)
    end
    -- A narrow traveling light accent rather than an unmasked full-card
    -- flash: record path follows the arrow, other milestones sweep the icon.
    local sweepSpan=rank and .50 or .38
    local sweepP=record and Clamp(p/.54) or Clamp((p-impact)/sweepSpan)
    local activeSweep=record and p<.58 or not record and p>=impact and p<impact+sweepSpan
    local sweepX=record and (253+49*sweepP) or (x-maxRadius*.5+maxRadius*sweepP)
    local sweepY=record and 107 or y
    PlaceEffect(sweep,sweepX,sweepY,record and 42 or rank and 32 or 24,record and 16 or maxRadius*1.32,
        activeSweep and strength*math.sin(math.pi*sweepP)*(rank and 1 or .85) or 0,1,.94,.76,
        record and 0 or -.28)
end
-- Pure timeline pose shared by live and Studio. Text never rolls invented
-- values, and all geometry, alpha and transient effects reset at rest.
local function Pose(m,p)
    p=Clamp(p or 1)
    if Settings.Get("reduceMotion") then p=1 end
    local level=ns.NotificationContent.Intensity(m)
    local rank=m.kind=="promotion"
    local record=m.kind=="record"
    local rare=m.kind=="achievement" and level>=2
    local qualified=m.kind=="tournament" and m.advancement
    local impact=qualified and .56 or record and .54 or .44
    local reveal=Ease((p-impact)/.22)
    local finish=Ease((p-.69)/.26)
    local pop=math.sin(math.pi*Clamp((p-impact)/.30))
    local oldFade=1-Ease((p-.30)/.18)
    oldRankArt:SetShown(rank and p<.48)
    oldRankArt:SetAlpha(rank and oldFade or 0)
    oldRankArt:SetScale(rank and p<.48 and 1-.10*Ease((p-.20)/.28) or 1)
    rankArt:SetScale(rank and (1+.13*pop) or 1)
    rankArt:SetAlpha(rank and reveal or 1)
    newRank:SetAlpha(rank and reveal or 1)
    transition:SetAlpha(rank and .45+.55*reveal or 1)
    ratingGain:SetAlpha(rank and finish or 1)
    recordArrow:SetAlpha(record and Ease(p/.54) or 1)
    recordNew:SetAlpha(record and reveal or 1)
    recordValue:SetScale(record and 1+.12*pop or 1)
    recordNew:SetTextColor(1,record and .79+.19*pop or .79,record and .38+.46*pop or .38,1)
    recordExtra:SetAlpha(record and finish or 1)
    achIcon:SetAlpha(rare and .18+.82*reveal or 1)
    achDescription:SetAlpha(rare and .30+.70*finish or 1)
    achPoints:SetAlpha(rare and finish or 1)
    trophy:SetAlpha(qualified and reveal or 1)
    qualTitle:SetAlpha(qualified and reveal or 1)
    qualRound:SetAlpha(qualified and finish or 1)
    for i,line in ipairs(bracketLines) do
        local light=Ease((p-(i-1)*.045)/.20)
        line:SetAlpha(qualified and light or 1)
        if qualified then
            local peak=math.sin(math.pi*light)
            line:SetVertexColor(1,.70+.26*peak,.33+.42*peak,1)
        end
    end
    if level>=2 then
        local pulse=math.sin(math.pi*p)
        if rare then achGlow:SetAlpha(.72+.28*pulse)
        elseif rank or qualified or record then
            rankHeaderGlow:SetAlpha(.72+.28*pulse)
            rankHalo:SetAlpha(.58+.42*pulse)
        end
    end
    if m.kind=="warning" then
        if fx:IsShown() then StopFX() end
        WarningPose(p)
    else
        warningAlert:Hide();warningSweep:Hide();warningBurst:Hide();warningIconStage:SetScale(1)
        EffectsPose(m,p,level)
    end
end

-- Visibility is shared by the same live and preview view; leave content and motion separate.
local function PaintVisibility(record,ranked,qualified,rankFrame,achieved,warned,tournament)
    for _,region in ipairs({ornamentLeft,ornamentRight,emblem,category,heading,description,updateAction,updateDismiss,closeText}) do
        Visible(region,not rankFrame and not achieved and not warned)
    end
    if tournament then Visible(updateAction,false);Visible(updateDismiss,false) end
    Visible(defaultBackground,not achieved and not warned);Visible(connector,not achieved and not warned)
    Visible(warning,warned);Visible(warningConnector,warned);Visible(warningClose,warned)
    Visible(achievement,achieved);Visible(achConnector,achieved)
    Visible(promotion,rankFrame);Visible(rankClose,rankFrame or achieved)
    Visible(qualification,qualified);Visible(qualTitle,qualified);Visible(qualRound,qualified)
    for _,region in ipairs({rankArt,congrats,newRank,transition,ratingGain}) do Visible(region,ranked) end
    for _,region in ipairs({recordIcon,recordArrow,recordTitle,recordOld,recordNew,recordExtra}) do Visible(region,record) end
end

local function PaintAdvancement(m,content)
    ns.AchievementUI.PaintAchievementIcon(trophy,"tourfinal",false,qualification)
    Position(close,panel,WIDTH-29,8,23,23)
    rankCategory:SetText(content.Text(m.preview and "PREVIEW: Tournament advancement" or "TOURNAMENT ADVANCEMENT"))
    qualTitle:SetText(content.Text(m.advancement.label))
    qualRound:SetText(content.Format("Round %d / %d",m.advancement.round,m.advancement.total))
    rankHalo:SetVertexColor(1,.73,.28,1)
    if S.ConstrainText then S.ConstrainText(qualTitle,230,54,12,true);S.ConstrainText(qualRound,230,34,10) end
end
local function Paint(m)
    local content=ns.NotificationContent
    local record=m.kind=="record"
    local ranked=m.kind=="promotion"
    local qualified=m.kind=="tournament" and m.advancement~=nil
    local rankFrame=ranked or record or qualified
    local achieved=m.kind=="achievement"
    local warned=m.kind=="warning"
    local tournament=m.kind=="tournament"
    PaintVisibility(record,ranked,qualified,rankFrame,achieved,warned,tournament or m.kind=="progression")
    if qualified then
        PaintAdvancement(m,content)
    elseif record then
        Position(close,panel,WIDTH-29,8,23,23)
        rankCategory:SetText(content.Text(m.preview and "PREVIEW: Personal record" or "NEW PERSONAL RECORD"))
        RecordCell(recordIcon,m.record.index)
        recordTitle:SetText(content.Text(m.record.label))
        local R=ns.PersonalRecords
        recordOld:SetText(R.Format(m.record.key,m.record.old))
        recordNew:SetText(R.Format(m.record.key,m.record.new))
        recordExtra:SetText(m.extra>0 and content.Format(m.extra==1 and "+%d more record" or "+%d more records",m.extra) or "")
        rankHalo:SetVertexColor(1,.73,.28,1)
    elseif warned then
        Position(close,panel,294,9,21,22)
        warningTitle:SetText(content.Title(m))
        content.Fit(warningDescription,content.Words(m),213,23,8,true)
    elseif achieved then
        Position(close,panel,WIDTH-27,32,19,19)
        achCategory:SetText(content.Text(m.testTournament and (m.privateTest and "PRIVATE TEST: Achievement" or "LOCAL TEST: Achievement") or m.preview and "PREVIEW: Achievement unlocked" or m.achievement.category=="Challenges" and "CHALLENGE MILESTONE" or "ACHIEVEMENT UNLOCKED"))
        Visible(achIcon,true);Visible(achDescription,true);Visible(achPoints,true);Visible(achPointsLabel,true)
        ns.AchievementUI.PaintAchievementIcon(achIcon,m.achievement.id,false,achievement)
        achTitle:SetText(content.Text(m.achievement.title))
        content.Fit(achDescription,content.Words(m),208,40,8,true)
        achPoints:SetText(m.testTournament and content.Text("TEST") or "+"..(m.combinedPoints or m.achievement.points))
        local rarityColors={{1,.78,.36},{.57,1,.43},{.39,.70,1},{.80,.48,1},{1,.67,.22}}
        local color=rarityColors[m.achievement.rarity] or rarityColors[1]
        achGlow:SetVertexColor(color[1],color[2],color[3],1)
    elseif ranked then
        Position(close,panel,WIDTH-29,8,23,23)
        rankCategory:SetText(content.Text(m.placement and (m.preview and "PREVIEW: First rank" or "FIRST RANK EARNED") or m.preview and "PREVIEW: Rank promotion" or "RANK PROMOTION"))
        rankArt.Paint(m.newRank);oldRankArt.Paint(m.oldRank)
        newRank:SetText(content.Text(m.newRank.label))
        local color=rankColors[m.newRank.name] or C.pale
        newRank:SetTextColor(unpack(color))
        rankHalo:SetVertexColor(color[1],color[2],color[3],1)
        transition:SetText(content.Format("%s > %s",content.Text(m.oldRank.label),content.Text(m.newRank.label)))
        congrats:SetText(content.Text(m.rankContext or "Congratulations!"))
        ratingGain:SetText(content.RatingText(m))
        if S.ConstrainText then S.ConstrainText(congrats,222,24,9);S.ConstrainText(ratingGain,232,25,9) end
    else
        Position(close,panel,WIDTH-35,12,18,18)
        category:SetText(content.Text(m.kind=="progression" and "Duel Level 3" or tournament and (m.productionTournament and "Tournament" or m.privateTest and "PRIVATE TEST: Tournament" or "LOCAL TEST: Tournament") or m.preview and "PREVIEW: Addon update" or "Addon update"))
        heading:SetText(content.Title(m))
        content.Fit(description,content.Words(m),264,56,9,true)
    end
    if panel.rewardHit then panel.rewardHit:SetShown(achieved and content.Destination(m,true)~=nil and m.rewardTarget~=nil) end
    Pose(m,1)
end

    if actions.interactive then
        if ns.InterfaceAudio then
            ns.InterfaceAudio.Bind(updateAction)
            ns.InterfaceAudio.Bind(updateDismiss,"close")
            ns.InterfaceAudio.Bind(close,"close")
        end
        panel.rewardHit=CreateFrame("Button",nil,achievement)
        panel.rewardHit:SetAllPoints(achDescription)
        panel.rewardHit:RegisterForClicks("LeftButtonUp")
        panel.rewardHit:SetScript("OnClick",function()if actions.reward then actions.reward()end end)
        panel.rewardHit:Hide()
        if ns.Tooltips then ns.Tooltips.Bind(panel.rewardHit,function()return {title=ns.NotificationContent.Text("Unlocked reward"),detail=ns.NotificationContent.Text("Click to open your reward collection."),outsideWindow=true}end) end
        actions.hoverTargets={panel.rewardHit,updateAction,updateDismiss,close}
    else
        for _,button in ipairs({updateAction,updateDismiss,close}) do button:EnableMouse(false) end
    end
    return {panel=panel,connector=connector,glow=glow,rankHeaderGlow=rankHeaderGlow,rankHalo=rankHalo,achGlow=achGlow,achConnector=achConnector,warningConnector=warningConnector,Paint=Paint,Pose=Pose,StopFX=StopFX}
end
local liveActions={interactive=true}
local liveView=NewNotificationView(card,liveActions)
local panel,connector,glow,rankHeaderGlow,rankHalo,achGlow,achConnector,warningConnector,Paint=liveView.panel,liveView.connector,liveView.glow,liveView.rankHeaderGlow,liveView.rankHalo,liveView.achGlow,liveView.achConnector,liveView.warningConnector,liveView.Paint
local current,closing,shownSound,animationKey
local queue,seen={},{}
local ready,loginDone=false,false
local unsubscribePresence,unsubscribeDuel
local delayCount=0
local lifetime={total=nil,span=1}
-- Record and promotion IDs are monotone run/cycle pairs. Remember recent
-- deliveries plus the retired prefix, so an old replay cannot celebrate again.
local function Retired(id,delivered)
    local kind,run,cycle=id:match("^(%a+):run%-(%d+):(%d+)$")
    if kind~="record" and kind~="promotion" then return false end
    run,cycle=tonumber(run),tonumber(cycle)
    local window=lifetime[kind.."IDs"]
    if not window then
        if not delivered then return false end
        window={run=run,low=0,recent={}};lifetime[kind.."IDs"]=window
    end
    if run<window.run or run==window.run and cycle<=window.low then return true end
    if delivered then
        local low=math.max(run==window.run and window.low or 0,cycle-64)
        for n,key in pairs(window.recent) do
            if run~=window.run or n<=low then seen[key]=nil;window.recent[n]=nil end
        end
        window.run,window.low,window.recent[cycle]=run,low,id
    end
    return false
end
-- Shared toast expiry owns the timing; this texture is presentation only.
lifetime.layer=CreateFrame("Frame",nil,card)
lifetime.layer:SetAllPoints(panel);lifetime.layer:SetFrameLevel(panel:GetFrameLevel()+5);lifetime.layer:EnableMouse(false)
lifetime.track=lifetime.layer:CreateTexture(nil,"OVERLAY",nil,3)
lifetime.fill=lifetime.layer:CreateTexture(nil,"OVERLAY",nil,4)
lifetime.track:SetColorTexture(.13,.095,.055,.78);lifetime.fill:SetColorTexture(.86,.64,.29,.88)
lifetime.track:Hide();lifetime.fill:Hide()
local rankGlowKey,promotionCelebrated
local lastSound,lastWarning,lastPreviewSound=-math.huge,-math.huge,-math.huge
local function Plain(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...);if not ok then return nil end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v)
        if not good or secret then return nil end
    end
    return v
end
local function HUDVisible()
    local hud=ns.DuelHUD and ns.DuelHUD.GetNotificationAnchor()
    return hud and hud:IsShown() and (not hud.IsVisible or hud:IsVisible())
end
local function TemporarilyHidden()
    return ns.DuelHUD and ns.DuelHUD.IsTemporarilyHidden and ns.DuelHUD.IsTemporarilyHidden()==true
end
local function Enabled()
    return Settings.Get("notificationEnabled") and (HUDVisible() or TemporarilyHidden())
end
local function Blocked()
    if TemporarilyHidden() or not ns.Client.IsSupported() then return true end
    if type(InCombatLockdown)=="function" and Plain(InCombatLockdown)~=false then return true end
    if type(IsInInstance)=="function" and Plain(IsInInstance)~=false then return true end
    return ns.DuelDetection.GetState()~="idle"
end
local function ResultHeld()
    return (ns.RankReveal and ns.RankReveal.Busy()) or (ns.DuelResult and Plain(ns.DuelResult.BlocksNotifications)==true) or false
end
local function Later(fn,delay)
    if not C_Timer or type(C_Timer.After)~="function" then return false end
    local pending=true
    delayCount=delayCount+1
    local function Run()
        if not pending then return end
        pending=false;delayCount=delayCount-1
        fn()
    end
    local ok=pcall(C_Timer.After,delay or 0,Run)
    if not ok and pending then pending=false;delayCount=delayCount-1 end
    return ok
end
local soundRetry
local function StopAudio()
    if soundRetry then soundRetry:Cancel();soundRetry=nil end
    Audio.Stop("notification");Audio.Stop("warning");Audio.Stop("notificationPreview")
end
-- Match the existing live kinds and sample-state aliases. Each category
-- has its own sound preference; defaults retain the original artwork timing.
local function NotificationKind(state)
    if state=="promotion" or state=="placement" then return "promotion" end
    if state=="achievement" or state=="legendary" then return "achievement" end
    if state=="tournament" or state=="advancement" then return "tournament" end
    if state=="warning" or state=="record" then return state end
    return "update"
end
local function DefaultNotificationSound(kind)
    local path=kind=="promotion" and PROMOTION_SOUND or kind=="achievement" and ACHIEVEMENT_SOUND
        or kind=="warning" and WARNING_SOUND or kind=="tournament" and TOURNAMENT_SOUND or SOUND
    if kind=="record" then
        local selected=Settings.Get("personalRecordNotificationSound")
        if selected=="silent" then return nil end
        path=selected=="promotion" and PROMOTION_SOUND or selected=="update" and SOUND
            or selected=="achievement" and RECORD_SOUND
            or ns.CountdownAudio.ResolveRecordNotificationSound(selected)
    end
    local duration=path==PROMOTION_SOUND and PROMOTION_SOUND_SECONDS or path==ACHIEVEMENT_SOUND and ACHIEVEMENT_SOUND_SECONDS
        or path==WARNING_SOUND and WARNING_SOUND_SECONDS or path==RECORD_SOUND and 3.6 or path==TOURNAMENT_SOUND and 2.3 or path==SOUND and 1.2 or 7
    return path,duration
end
local function NotificationSound(state)
    local kind=NotificationKind(state)
    local setting=Settings.GetNotificationSoundKey(kind)
    local catalogue=ns.CountdownAudio
    local key=Settings.Get(setting)
    local path,duration=catalogue.ResolveNotificationSound(kind,key)
    if not path then
        path,duration=DefaultNotificationSound(kind)
        key="notification:default"
    end
    return path,duration,setting,key
end
function N.GetPreviewSoundPath(state)
    if not Settings.Get("notificationSounds") then return nil end
    return NotificationSound(state)
end
local function Play(retried)
    if shownSound or soundRetry or not Settings.Get("notificationSounds") then return end
    -- The explicit boundary sound already owns this crossing if enabled.
    if current and current.boundaryCycle and Settings.Get("boundarySound")==true then return end
    if current and current.preview and current.previewSound==false then return end
    local now=Plain(GetTime)
    local sample=current and current.preview==true
    local warning=current and current.kind=="warning" and not sample
    -- Samples must not consume the real notice's sound throttle.
    local previous=sample and lastPreviewSound or warning and lastWarning or lastSound
    if type(now)~="number" then return end
    local wait=previous+(warning and WARNING_SOUND_SECONDS or 4.1)-now
    -- A just-finished duel can still own the audio channel. Try the
    -- current live card once after it clears, never a stale or muted one.
    if not sample and not warning and Audio.CanPlay and not Audio.CanPlay("notification") then
        wait=math.max(wait,.65)
    end
    if wait>0 then
        if not sample and not retried and C_Timer and C_Timer.NewTimer then
            local message=current
            local timer
            timer=C_Timer.NewTimer(wait+.02,function()
                if timer~=soundRetry then return end
                soundRetry=nil
                if current==message and card:IsShown() and not closing and not Blocked() then Play(true) end
            end)
            soundRetry=timer
        end
        return
    end
    local path,duration,_,key=NotificationSound(current and current.kind)
    if not path then return end
    local custom=key~="notification:default"
    if Audio.Play(sample and "notificationPreview" or warning and "warning" or "notification",PlaySoundFile,path,"SFX",duration,custom) then
        shownSound=true
        -- Only an accepted custom cue extends the card's existing reading time.
        -- SharedMedia's duration is a bounded estimate, not measured playback.
        lifetime.soundDuration=custom and duration or nil
        if sample then lastPreviewSound=now elseif warning then lastWarning=now else lastSound=now end
    end
end
local offset=0
local function Place()
    local hud=ns.DuelHUD and ns.DuelHUD.GetNotificationAnchor()
    local scale=ns.DuelHUD and ns.DuelHUD.GetNotificationScale() or (hud and hud:GetScale() or 1)
    card:SetScale(scale)
    local factor=card:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local below=false
    local isAch=current and current.kind=="achievement"
    local isWarning=current and current.kind=="warning"
    local width=isWarning and WARN_WIDTH or WIDTH
    local body=isWarning and WARN_BODY or isAch and ACH_BODY or BODY
    local extension=isWarning and WARN_EXTENSION or isAch and ACH_CONNECTOR-ACH_OVERLAP or CONNECTOR
    card:SetSize(width,body+extension);panel:SetSize(width,body)
    if not HUDVisible() or not hud:GetTop() or not hud:GetBottom() then return false end
    local hf=hud:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local top=hud:GetTop()*hf
    below=ns.DuelHUD.IsTournamentHUDActive() or (UIParent:GetHeight()-top<(body+extension+8)*factor and hud:GetBottom()*hf>(body+extension+8)*factor)
    card:ClearAllPoints()
    if below then card:SetPoint("TOP",hud,"BOTTOM",0,-2+offset)
    else card:SetPoint("BOTTOM",hud,"TOP",0,2-offset) end
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT",card,"TOPLEFT",0,below and -extension or 0)
    local inset=isWarning and 82 or isAch and 113 or 36
    lifetime.span=math.max(1,width-inset-22)
    Position(lifetime.track,panel,inset,body-(isWarning and 9 or 12),lifetime.span,2)
    lifetime.fill:ClearAllPoints();lifetime.fill:SetPoint("TOPLEFT",lifetime.track,"TOPLEFT")
    if isAch then
        Position(achConnector,card,122,below and 0 or body-ACH_OVERLAP,166,ACH_CONNECTOR)
        achConnector:SetTexCoord(8.5/1024,339.5/1024,(below and 402.5 or 300.5)/512,(below and 300.5 or 402.5)/512)
    end
    if isWarning then
        Position(warningConnector,card,147,below and 0 or body-8,26,22)
        warningConnector:SetTexCoord(684.5/1024,735.5/1024,(below and 46.5 or 4.5)/256,(below and 4.5 or 46.5)/256)
    end
    Position(connector,card,0,below and 0 or BODY,WIDTH,CONNECTOR)
    if below then connector:SetTexCoord(8.5/1024,799.5/1024,437.5/512,372.5/512)
    else connector:SetTexCoord(8.5/1024,799.5/1024,372.5/512,437.5/512) end
    return true
end
function N.Reanchor() if card:IsShown() then Place() end end
local function StopAnimation()
    if animationKey then M.Stop(animationKey);animationKey=nil end
end
local AnimationFailed
local function Animate(from,to,duration,done)
    StopAnimation();local key={};animationKey=key
    local owner=current
    local function Apply(_,v)
        if animationKey~=key then return end
        offset=(1-v)*18;card:SetAlpha(v)
        if current and (current.kind=="promotion" or current.kind=="record" or current.advancement) then
            glow:SetAlpha(0);rankHeaderGlow:SetAlpha(v*.82);rankHalo:SetAlpha(v*.68)
        elseif current and current.kind=="achievement" then
            glow:SetAlpha(0);achGlow:SetAlpha(v*.85)
        elseif current and current.kind=="warning" then glow:SetAlpha(0)
        else glow:SetAlpha(v*.85) end
        Place()
        if v==to then animationKey=nil;if done then done() end end
    end
    Apply(key,from)
    if animationKey==key then return M.Value(key,from,to,duration,Apply,"Notification Effects",function()
        if current==owner then AnimationFailed() end
    end) end
end
local function StopLifetime()
    M.Stop(lifetime);lifetime.track:Hide();lifetime.fill:Hide()
end
local function PaintLifetime()
    if not lifetime.at or not lifetime.total or Settings.Get("reduceMotion") or not card:IsShown() then StopLifetime();return end
    local now=Plain(GetTime)
    if type(now)~="number" then StopLifetime();return end
    local fraction=math.max(0,math.min(1,(lifetime.at-now)/lifetime.total))
    lifetime.fill:SetSize(math.max(.1,lifetime.span*fraction),2)
    lifetime.track:Show();lifetime.fill:SetShown(fraction>0)
end
local function CancelExpiry(pause)
    StopLifetime()
    if lifetime.timer then
        if pause then
            local now=Plain(GetTime)
            if type(now)=="number" and lifetime.at then lifetime.remaining=math.max(0,lifetime.at-now) end
        end
        local old=lifetime.timer;lifetime.timer=nil;delayCount=delayCount-1
        pcall(old.Cancel,old)
    end
    lifetime.at=nil
    if not pause then lifetime.remaining=nil;lifetime.total=nil end
end
local function StopRankGlow(skipPose)
    if rankGlowKey then M.Stop(rankGlowKey);rankGlowKey=nil end
    liveView.StopFX()
    if current and not skipPose then liveView.Pose(current,1) end
end
local function Clear(completed,failed)
    local wasStudio=current and current.studioPreview
    CancelExpiry(false);lifetime.hovered=nil;StopRankGlow(failed);promotionCelebrated=nil
    StopAnimation();StopAudio();card:Hide()
    current,closing,shownSound=nil,false,false;offset=0;lifetime.soundDuration=nil
    if wasStudio and ns.OptionsPreview then
        local ended=completed==true and ns.OptionsPreview.WorldPreviewFinished
            or completed~=true and ns.OptionsPreview.WorldPreviewCancelled
        if ended then ended("notification") end
    end
end
local Pump
AnimationFailed=function()
    Clear(false,true);Later(Pump)
end
local function Dismiss(snooze,completed)
    if not current or closing then return end
    local m=current
    if snooze and not m.preview and m.version then
        local now=Plain(GetServerTime)
        if type(now)=="number" then Settings.SnoozeUpdate(m.version,now) end
    end
    closing=true
    CancelExpiry(false);StopRankGlow()
    Animate(card:GetAlpha(),0,.19,function()
        Clear(completed==true);Later(Pump)
    end)
end
liveActions.open=function()
    if Blocked() or not current then return end
    -- Even previews use the same fixed download choices.
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if ns.Footer.ShowReleaseLink() then Dismiss(false) end
end
liveActions.dismiss=Dismiss
local function ReadingTime(m,soundDuration)
    local base=((m.kind=="tournament" or m.kind=="record") and 7 or m.kind=="warning" and (WARNING_SOUND_SECONDS+2) or m.kind=="achievement" and ACHIEVEMENT_SOUND_SECONDS+2 or PROMOTION_SOUND_SECONDS+2)
    if m.studioPreview and not m.kind then base=6.1 end
    local mode=Settings.Get("noticeDuration")
    if mode=="extended" then base=base+3
    elseif mode=="short" and m.kind~="warning" then base=math.max(4,base-2) end
    return ns.NotificationContent.Duration(m,ns.NotificationContent.AudioBase(base,soundDuration))
end
local function StartExpiry()
    if current and current.boundaryCycle then return end -- native return/finish owns lifetime
    if not current or (not current.studioPreview and current.kind~="promotion" and current.kind~="achievement" and current.kind~="warning" and current.kind~="tournament" and current.kind~="progression" and current.kind~="record") or not C_Timer or not C_Timer.NewTimer then return end
    if lifetime.hovered or lifetime.timer or closing then return end
    local seconds=lifetime.remaining or ReadingTime(current,lifetime.soundDuration)
    local now=Plain(GetTime)
    lifetime.at=type(now)=="number" and now+seconds or nil
    lifetime.total=lifetime.total or seconds
    local m=current
    delayCount=delayCount+1
    local timer
    timer=C_Timer.NewTimer(seconds,function()
        if lifetime.timer~=timer then return end
        lifetime.timer=nil;lifetime.at=nil;lifetime.remaining=nil;delayCount=delayCount-1
        StopLifetime()
        if current==m and card:IsShown() then Dismiss(false,true) end
    end)
    lifetime.timer=timer
    if lifetime.at and seconds>0 and not Settings.Get("reduceMotion") then
        PaintLifetime()
        -- Use absolute expiry, not eased tween progress, for the remaining time.
        M.Value(lifetime,0,1,seconds,function() PaintLifetime() end,"Notification Effects",StopLifetime)
    end
end
-- Hover is a pause of the same timer, never a second lifetime engine.
local function Hover()
    if not current or closing or not card:IsShown() then return end
    lifetime.hovered=true;CancelExpiry(true)
end
local function Leave()
    if not lifetime.hovered then return end
    if Plain(card.IsMouseOver,card)==true then return end
    lifetime.hovered=nil
    if current and card:IsShown() and not Blocked() then StartExpiry() end
end
card:HookScript("OnEnter",Hover);card:HookScript("OnLeave",Leave)
for _,b in ipairs(liveActions.hoverTargets or {})do b:HookScript("OnEnter",Hover);b:HookScript("OnLeave",Leave)end
local function Navigate(reward)
    if Blocked() or not current or closing then return end
    local route,id=ns.NotificationContent.Destination(current,reward)
    if not route then return end
    if ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive() then return end
    if type(GetCurrentKeyBoardFocus)=="function" then
        local ok,focus=pcall(GetCurrentKeyBoardFocus)
        if not ok or (issecretvalue and issecretvalue(focus)) or focus~=nil then return end
    end
    local wasOpen=ns.Window.frame:IsShown()
    if not wasOpen then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() then return end
    local ui=ns.CompetitiveUI
    local done
    if route=="achievement" and ns.AchievementUI and ns.AchievementUI.OpenAchievement then done=ns.AchievementUI.OpenAchievement(id)
    elseif route=="profile" and ui.OpenMyProfile then done=ui.OpenMyProfile()
    elseif route=="challenges" and ui.OpenMyChallenges then done=ui.OpenMyChallenges()
    elseif route=="titles" and ui.OpenMyTitles then done=ui.OpenMyTitles()
    elseif route=="collections" and ui.OpenMyCollections then done=ui.OpenMyCollections()
    elseif route=="patchnotes" and ns.Navigation and ns.PatchNotesData and ns.PatchNotesData[1] then done=ns.Navigation.SelectKey("patchnotes",ns.PatchNotesData[1].key)
    elseif route=="tournaments" and ns.Navigation then done=ns.Navigation.SelectKey("tournaments","brackets") end
    if done then
        if wasOpen and ns.InterfaceAudio then ns.InterfaceAudio.Play("page") end
        Dismiss(false)
    end
end
liveActions.reward=function()Navigate(true)end
card:SetScript("OnMouseUp",function(_,button)if button=="LeftButton" then Navigate(false) end end)
if ns.Tooltips then ns.Tooltips.Bind(card,function()return ns.NotificationContent.Tooltip(current)end) end
local function CelebrationDuration(m)
    if m.kind=="promotion" then return m.placement and 4 or 3 end
    if m.kind=="warning" then return 1.5 end
    local level=ns.NotificationContent.Intensity(m)
    return level==3 and 2.2 or level==2 and 1.8 or .95
end
local function Celebrate()
    StopRankGlow()
    local m=current
    if not m then return end
    if Settings.Get("reduceMotion") then liveView.Pose(m,1);return end
    local key={};rankGlowKey=key
    local level=ns.NotificationContent.Intensity(m)
    -- Shared Motion still owns the tween; use elapsed time for cinematic
    -- beats rather than easing the entire clock and compressing the impact.
    local duration=CelebrationDuration(m)
    local started=Plain(GetTime)
    liveView.Pose(m,0)
    M.Value(key,0,1,duration,function(_,v)
        if rankGlowKey~=key or current~=m then return end
        local now=Plain(GetTime)
        local p=v==1 and 1 or type(now)=="number" and type(started)=="number" and Clamp((now-started)/duration) or v
        liveView.Pose(m,p)
        if level==1 and m.kind=="achievement" then achGlow:SetAlpha(.72+.28*(1-v)) end
        if v==1 then rankGlowKey=nil end
    end,"Notification Effects",function()if current==m then AnimationFailed()end end)
end
local function ShowCurrent()
    if not current or card:IsShown() then return end
    Paint(current);offset=18;if not Place() then return end;card:SetAlpha(0);card:Show()
    if not current.preview and not current.boundaryCycle and not Retired(current.id,true) then seen[current.id]=true end
    local isPromotion=current.kind=="promotion" or current.kind=="achievement" or current.kind=="record" or current.advancement~=nil or current.kind=="warning"
    local firstAppearance=not promotionCelebrated
    if isPromotion then
        promotionCelebrated=true
        if firstAppearance and (ns.NotificationContent.Intensity(current)>=2 or current.kind=="warning") then liveView.Pose(current,0) end
    end
    -- The shared entrance owns the glow until complete; celebration owns
    -- it only afterwards and never replays on a combat resume.
    if Animate(0,1,.32,isPromotion and firstAppearance and Celebrate or nil)==false then return end
    if not current then return end
    Play()
    if isPromotion or current.kind=="progression" or current.kind=="warning" or current.kind=="tournament" or current.studioPreview then StartExpiry() end
end
local function Snoozed(m)
    local now=Plain(GetServerTime)
    return not m.preview and m.version and type(now)=="number" and Settings.IsUpdateSnoozed(m.version,now)
end
local function PauseCurrent()
    if current and card:IsShown() then
        if closing then Clear()
        else CancelExpiry(true);lifetime.hovered=nil;StopRankGlow();StopAnimation();StopAudio();card:Hide() end
    end
end
-- Only tagged real match-ready notices are conditional. Check the current
-- projection once per pump, and never query it for ordinary notifications.
local function PruneReady(projection)
    local checked,key,event
    local function stale(m)
        if not m or not m.readyAssignment then return false end
        if not checked then
            local source=projection or Plain(ns.TournamentSession and ns.TournamentSession.GetProjection)
            key,event=ns.NotificationContent.TournamentReadyKey(source)
            checked=true
        end
        return m.readyAssignment~=key or m.readyEvent~=event
    end
    local changed=false
    for i=#queue,1,-1 do
        if stale(queue[i]) then table.remove(queue,i);changed=true end
    end
    if lifetime.held and stale(lifetime.held.message) then lifetime.held=nil;changed=true end
    if lifetime.boundaryHeld and stale(lifetime.boundaryHeld.message) then lifetime.boundaryHeld=nil;changed=true end
    if stale(current) then Clear();changed=true end
    return changed
end
local function WantsNotice(kind)
    if kind=="record" then return Settings.Get("personalRecordNotifications")==true and Settings.Get("recordFrequency")~="off" end
    return kind~="achievement" or Settings.Get("achievementNotices")~=false
end
local function EligibleMessage(m)
    return (m.preview or not seen[m.id]) and not Snoozed(m)
        and WantsNotice(m.kind)
end
-- One suspended card belongs to the existing queue, not another renderer.
-- Preserve the exact remaining lifetime and sound/celebration flags.
local function HoldCurrent(slot)
    lifetime[slot or "held"]={message=current,remaining=lifetime.remaining,total=lifetime.total,
        sound=shownSound,soundDuration=lifetime.soundDuration,celebrated=promotionCelebrated}
    Clear()
end
local function RestoreHeld(slot)
    local h=lifetime[slot];lifetime[slot]=nil
    if h and not Snoozed(h.message) and WantsNotice(h.message.kind) then
        current=h.message;shownSound=h.sound;promotionCelebrated=h.celebrated
        lifetime.soundDuration=h.soundDuration
        lifetime.remaining=h.remaining;lifetime.total=h.total
    end
end
-- Only the native local boundary owner supplies this short-lived notice.
-- A preview, peer message, generic warning or stale cycle cannot bypass combat.
local function BoundaryValid()
    local b=lifetime.boundary
    if not b or Settings.Get("notificationOutOfBounds")~=true or Settings.Get("boundaryEnabled")~=true
        or not ns.Client.IsSupported() or TemporarilyHidden()
        or Plain(IsInInstance)~=false then return false end
    local snap=Plain(ns.DuelDetection.GetSnapshot)
    return snap and snap.scope=="LOCAL" and snap.state=="accepted" and snap.active and snap.active.id==b.cycle
end
local function HasPresentation()
    return current~=nil or lifetime.held~=nil or lifetime.boundary~=nil or lifetime.boundaryHeld~=nil or #queue>0 or lifetime.timer~=nil
        or animationKey~=nil or rankGlowKey~=nil or card:IsShown()
end
Pump=function()
    if not ready or not HasPresentation() then return end
    if not Enabled() then Clear();queue={};lifetime.held=nil;lifetime.boundary=nil;lifetime.boundaryHeld=nil;return end
    PruneReady()
    if lifetime.boundary and not BoundaryValid() then lifetime.boundary=nil end
    if current and current.boundaryCycle and not lifetime.boundary then Clear() end
    if lifetime.boundary and not lifetime.boundary.shown then
        if current and not current.boundaryCycle then
            PauseCurrent()
            if current and current.preview then Clear()
            elseif current then HoldCurrent("boundaryHeld") end
        end
        local b=lifetime.boundary
        if not current then
            current={id="boundary:"..b.cycle,kind="warning",boundaryCycle=b.cycle,
                title="OUT OF BOUNDS!",body="Return to the duel area immediately!"}
            shownSound=false
        end
        ShowCurrent()
        if current and current.boundaryCycle and card:IsShown() then b.shown=true end
        return
    end
    if current and current.boundaryCycle then return end
    if not current and lifetime.boundaryHeld then RestoreHeld("boundaryHeld") end
    if Blocked() then PauseCurrent();return end
    local held=ResultHeld()
    if held and current and current.kind~="warning" then
        PauseCurrent()
        if current and current.preview then Clear() end
        -- Allow an eligible real warning through while a celebration is
        -- paused. Never evict the paused card or replay its sound.
        if current and not lifetime.held then
            for _,m in ipairs(queue)do
                if m.kind=="warning" and not m.preview and EligibleMessage(m) then HoldCurrent();break end
            end
        end
        if current then return end
    end
    if current then
        if not closing then ShowCurrent() end
        return
    end
    if not held and lifetime.held then
        local h=lifetime.held;lifetime.held=nil
        if not Snoozed(h.message) and WantsNotice(h.message.kind) then
            current=h.message;shownSound=h.sound;promotionCelebrated=h.celebrated
            lifetime.soundDuration=h.soundDuration
            lifetime.remaining=h.remaining;lifetime.total=h.total
            ShowCurrent();return
        end
    end
    local i=1
    while i<=#queue do
        local m=queue[i]
        if not EligibleMessage(m) then table.remove(queue,i)
        elseif held and (m.kind~="warning" or m.preview) then i=i+1
        else
            table.remove(queue,i);current=m;shownSound=false;ShowCurrent();return
        end
    end
end
function N.SetBoundaryWarning(cycle)
    if cycle==nil then
        if not lifetime.boundary and not (current and current.boundaryCycle) then return end
        lifetime.boundary=nil
    elseif type(cycle)=="number" and cycle>0 and cycle%1==0 then
        if lifetime.boundary and lifetime.boundary.cycle==cycle then return end
        if current and current.boundaryCycle then Clear() end
        lifetime.boundary={cycle=cycle}
    else return end
    Pump()
end
function N.PresentationChanged(hold)
    if not ready or not HasPresentation() then return end
    if hold then Pump();return end
    -- Releasing one result can be part of showing another in the same
    -- call stack. Defer the wake, then recheck the actual reservation.
    if lifetime.resultWake then return end
    lifetime.resultWake=true
    if not Later(function() lifetime.resultWake=nil;Pump() end) then
        -- A failed schedule must not permanently suppress later wakeups.
        lifetime.resultWake=nil
    end
end
local function Enqueue(m)
    if not Enabled() or not ready or seen[m.id] or Retired(m.id) or Snoozed(m) or not WantsNotice(m.kind) then return false end
    if current and current.id==m.id then return false end
    for _,v in ipairs(queue) do if v.id==m.id then return false end end
    -- Snapshot at enqueue, not when the card eventually becomes visible.
    local snapshot=ns.NotificationContent.Snapshot(m)
    if not ns.NotificationContent.Insert(queue,snapshot) then return false end
    Pump();return true
end
local function Update()
    if not ready or not loginDone or not Enabled() then return end
    local n=ns.UpdateNotices.GetNotice()
    if n then
        -- A newer hint replaces queued older update hints, not other categories.
        for i=#queue,1,-1 do
            if not queue[i].preview and queue[i].version and
                ns.UpdateNotices.Compare(n.version,queue[i].version)==1 then table.remove(queue,i) end
        end
        Enqueue({id="update:"..n.version,version=n.version,mine=n.mine,title="Version "..n.version.." reported",
            body="Other players have a newer version.\nYou have "..n.mine.."."})
    end
    Pump()
end
function N.RecordSoundChanged()
    if current and current.kind=="record" then StopAudio() end
end
function N.Refresh()
    if Settings.Get("reduceMotion") then
        StopLifetime();StopRankGlow()
        if current then liveView.Pose(current,1) end
    end
    if not Settings.Get("notificationSounds") then StopAudio() end
    for i=#queue,1,-1 do if not WantsNotice(queue[i].kind) then table.remove(queue,i) end end
    if current and not WantsNotice(current.kind) then Clear() end
    if lifetime.held and not WantsNotice(lifetime.held.message.kind) then lifetime.held=nil end
    if lifetime.boundaryHeld and not WantsNotice(lifetime.boundaryHeld.message.kind) then lifetime.boundaryHeld=nil end
    Pump();Update()
end
local PREVIEW_ENABLED=true
function N.PreviewPersonalRecord()
    if not PREVIEW_ENABLED or not ready or not ns.PersonalRecordsUI then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") or not WantsNotice("record") then return false,"Personal record notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    return Enqueue({id="preview:record",kind="record",preview=true,record={key="fastest",index=1,label="Shortest Victory",old=12.6,new=8.4},extra=2})
end
-- Explicit lifecycle boundary only. No polling, login replay, or simulated
-- records. The record engine owns all calculations.
function N.CaptureRecordBaseline()
    if not ready or not Enabled() or
        not ns.PersonalRecords or not ns.CompetitivePreview or ns.CompetitivePreview.IsActive() or
        not ns.CompetitiveStorage.LocalRecordingEnabled() then return nil end
    local d=ns.CompetitivePreview.Local()
    if d.scope~="LOCAL" or d.recordingDisabled or d.storageReason or not d.me then return nil end
    local profile=d.current>0 and d.view.Profile(d.me,d.current) or nil
    local model=ns.PersonalRecords.Evaluate(d,"All Duels",profile)
    return {me=d.me,client=d.client,values=model.values,count=model.count,row=d.matches[1],rank=ns.NotificationContent.RankSnapshot(profile,d.current)}
end
function N.PrepareRecordNotice(before,after,outcome)
    local row=after and after.row
    if not before or not row or before.me~=after.me or before.client~=after.client or
        before.row and before.row.id==row.id or after.count~=before.count+1 or
        row.kind~="standard" or row.outcome~=outcome or (outcome~="won" and outcome~="lost") then return nil end
    return {id=row.id,me=after.me,client=after.client,before=before.values,after=after.values,rankBefore=before.rank}
end
function N.RankedUnlocked()
    if ns.RankReveal and ns.RankReveal.Unlocked and ns.RankReveal.Unlocked() then return true end
    return Enqueue({id="duel-level-3",kind="progression",title="Ranked unlocked",
        body="Challenge another Level 3 duelist to begin placements."})
end
function N.EmitRecordNotice(notice,settled)
    if not notice or not ns.CompetitiveStorage.LocalRecordingEnabled() or ns.CompetitivePreview.IsActive() then return end
    -- Only a directly settled own result can add a rating improvement.
    -- A later imported peak or unrelated peer sync is never a celebration.
    local promoted
    if settled then
        local latest=N.CaptureRecordBaseline()
        -- The rank presentation owns the entire tier change, including the
        -- silent card. Do not follow it with a second rating celebration.
        if ns.RankReveal then
            promoted=latest and latest.row and latest.row.id==notice.id and latest.row.rankChanged
        else
            local promotion=ns.NotificationContent.Promotion(notice,latest)
            if promotion then promoted=Enqueue(promotion) end
        end
        local row=latest and latest.row
        if row and row.id==notice.id and latest.me==notice.me and latest.client==notice.client and
            row.confirmed==true and row.after and latest.values.rating==row.after then
            notice.after.rating=latest.values.rating
        end
    end
    local changes=ns.PersonalRecords.Improvements(notice.before,notice.after)
    for i=#changes,1,-1 do
        local key=changes[i].key
        local frequent=key=="dailyWins" or key=="dailyDuels" or key=="streak" or key=="rival"
        local skip=frequent and Settings.Get("recordFrequency")~="all"
            and math.floor(changes[i].new/5)<=math.floor((changes[i].old or 0)/5)
        if skip or (promoted and key=="rating") then table.remove(changes,i) end
    end
    if #changes==0 then return promoted end
    return Enqueue({id="record:"..notice.id,kind="record",record=changes[1],extra=#changes-1}) or promoted
end
function N.Preview()
    if not PREVIEW_ENABLED or not ready then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    return Enqueue({id="preview:update",preview=true,title="New update available",
        body="Example version 0.2.0.\nSimulated preview — not a real release."})
end
function N.PreviewPromotion()
    if not PREVIEW_ENABLED or not ready then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    -- Fictional values through the existing read-only rank policy. Never insert
    -- a ledger result or mutate rating. Live promotion requires exact settlement evidence.
    local rules=ns.SeasonRules
    local previous=rules.Rank(2188,rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
    local nextRank=rules.Rank(2212,rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
    return Enqueue({id="preview:promotion",kind="promotion",preview=true,
        oldRank=previous,newRank=nextRank,gain=24,rating=2212,rankContext="New season rating peak!"})
end
-- Only the achievement engine decides what is earned. The notification
-- bridge keeps ephemeral observed state, not a second progression database.
-- Existing earned rows are silently baselined, including after reload.
local observedLive,observedSim={},{}
local function ReadAchievements()
    if not ns.Achievements or not ns.CompetitivePreview then return end
    local source=ns.CompetitivePreview
    if not source.IsActive() and not ns.CompetitiveStorage.LocalRecordingEnabled() then return end
    local ok,data=pcall(function()
        local d=source.Get();local progress
        if d.scope=="LOCAL" and ns.CompetitiveStorage.ReadChallenges then progress=ns.CompetitiveStorage.ReadChallenges(d.asOf) end
        return ns.Achievements.Evaluate(d,nil,nil,progress)
    end)
    if ok and not data.storageReason and not data.recordingDisabled then return data end
end
-- The catalogue owners already provide the names. One achievement event
-- carries every earned cosmetic and title in its original notification.
local function RewardText(row)
    if row.testOnly or row.hidden or row.unavailable then return nil end
    local cosmetics=ns.DuelistCollections and ns.DuelistCollections.Rewards(row.id,ns.NotificationContent.Text)
    local title=ns.DuelistTitles and ns.DuelistTitles.Reward(row.id)
    local caption=title and ns.NotificationContent.Format("Title: %s",ns.NotificationContent.Text(title))
    return cosmetics and (cosmetics..(caption and "; "..caption or "")) or caption,cosmetics and "collections" or title and "titles" or nil
end
function N.CheckAchievements()
    if not ready then return end
    local data=ReadAchievements()
    if not data then return end
    local simulated=data.scope=="SIMULATED"
    local observed=simulated and observedSim or observedLive
    local batch={}
    for _,row in ipairs(data.rows) do
        if not row.unavailable then
            local previous=observed[row.id]
            if previous==nil then observed[row.id]=row.earned
            elseif row.earned and not previous then
                observed[row.id]=true
                local reward,target
                if not simulated then reward,target=RewardText(row) end
                ns.NotificationContent.Relate(batch,{id=(simulated and "sim:achievement:" or "achievement:")..row.id,
                    kind="achievement",preview=simulated,simulated=simulated,achievement=row,
                    rewardText=reward,rewardTarget=target})
            end
        end
    end
    for _,m in ipairs(batch) do Enqueue(m) end
end
function N.ResetAchievementPreview()
    observedSim={}
    for i=#queue,1,-1 do if queue[i].simulated then table.remove(queue,i) end end
    if current and current.simulated then Clear() end
    if lifetime.held and lifetime.held.message.simulated then lifetime.held=nil end
    Pump()
end
function N.PreviewAchievement()
    if not PREVIEW_ENABLED or not ready then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    local sample=ns.Achievements.Evaluate({scope="SIMULATED",matches={{id="preview",kind="standard",outcome="won"}}})
    for _,row in ipairs(sample.rows) do if row.id=="first" and row.earned then
        return Enqueue({id="preview:achievement",kind="achievement",preview=true,achievement=row,rewardText=RewardText(row)})
    end end
    return false,"Preview unavailable"
end
-- Preview-only warning catalogue. No automatic producer until actual duel
-- result/recording evidence is verified. Never warn for merely targeting.
local tournamentEvent,tournamentAnnouncements=nil,{}
-- Baseline first accepted projection per event; no login/reload replay.
local advancementEvent,advancementSeen=nil,{}
local localAwardEvent
local function TournamentMessage(m)
    return m and (m.kind=="tournament" or m.tournamentPreview==true)
end
function N.ClearTournamentPreview(preserveReady)
    -- A temporary HUD suspension isn't a tournament departure. Preserve
    -- real action notices only; Pump will discard obsolete assignments.
    local function discard(m)
        return TournamentMessage(m) and not (preserveReady and m.readyAssignment)
    end
    for i=#queue,1,-1 do if discard(queue[i]) then table.remove(queue,i) end end
    if lifetime.held and discard(lifetime.held.message) then lifetime.held=nil end
    if discard(current) then Clear();Pump() end
end
local function Announce(event,key,title,body,warning,personal,private,production,warningAction,assignment)
    if type(event)~="string" or type(key)~="string" then return false end
    if tournamentEvent~=event then
        tournamentEvent=event;tournamentAnnouncements={}
        N.ClearTournamentPreview()
    end
    if not assignment and tournamentAnnouncements[key] then return false end
    local ok=Enqueue({id="preview:tournament:"..event..":"..key,kind=warning and "warning" or "tournament",
        tournamentPreview=true,productionTournament=production==true,privateTest=private==true and not production,personalTournament=personal==true,preview=not production,title=title,warningAction=warningAction,body=body..(production and "" or "\n"..ns.NotificationContent.Text(private and "Private test only" or "Local test only")),localizedBody=true,
        readyAssignment=assignment,readyEvent=assignment and event or nil})
    -- The queue/current/seen ledger already deduplicates action notices.
    -- If discarded before presentation, a truly ready assignment may return.
    if ok and not assignment then tournamentAnnouncements[key]=true end
    return ok
end
-- Only explicitly completed rehearsal data or a newly committed private
-- archive can produce a labelled test popup; no ordinary points/seen writes.
function N.CheckTournamentAwards(event,p)
    if not ready or not ns.Achievements or not ns.TournamentRegistration or type(event)~="string" then return end
    if p and (p.scope~="SIMULATED" or p.event.id~=event or localAwardEvent==event) then return end
    local rows,scope=ns.TournamentRegistration.ReadPersonalArchive(p)
    if scope~="SIMULATED" and scope~="PRIVATE_TEST" and scope~="TOURNAMENT" then return end
    local before,found={},false
    for _,r in ipairs(rows) do
        if r.id==event and r.scope==scope then found=true else before[#before+1]=r end
    end
    if not found then return end
    if p then localAwardEvent=event end
    local input={scope="LOCAL",recordingDisabled=true}
    local old=ns.Achievements.Evaluate(input,before,scope)
    local model=ns.Achievements.Evaluate(input,rows,scope)
    local earned={}
    for _,r in ipairs(old.rows) do if r.earned then earned[r.id]=true end end
    for _,r in ipairs(model.rows) do
        if scope=="TOURNAMENT" and r.category=="Tournaments" and r.earned and not r.testOnly and not earned[r.id] and not observedLive[r.id] then
            observedLive[r.id]=true
            local reward,target=RewardText(r)
            Enqueue({id="achievement:"..r.id,kind="achievement",achievement=r,rewardText=reward,rewardTarget=target})
        elseif r.testOnly and r.earned and not earned[r.id] then
            Enqueue({id="test:tournament-achievement:"..scope..":"..event..":"..r.id,kind="achievement",
                preview=true,testTournament=true,privateTest=scope=="PRIVATE_TEST",
                tournamentPreview=scope=="SIMULATED",achievement=r})
        end
    end
end
function N.OnTournamentProgress(p,visible)
    if not p or (p.scope~="SIMULATED" and p.scope~="PRIVATE_TEST" and p.scope~="TOURNAMENT") or not p.bracket then
        localAwardEvent=nil;advancementEvent=nil;advancementSeen={}
        if tournamentEvent then tournamentEvent=nil;tournamentAnnouncements={};N.ClearTournamentPreview() end
        return
    end
    if PruneReady(p) then Pump() end
    if not p.event then return end
    local id=p.event.id
    local newAdvancements
    if p.scope=="TOURNAMENT" and p.role=="player" and not p.broadcast then
        local wins=ns.NotificationContent.Advancements(p)
        if advancementEvent~=id then
            advancementEvent=id;advancementSeen={}
            for _,win in ipairs(wins) do advancementSeen[win.id]=true end
        else
            for _,win in ipairs(wins) do
                if not advancementSeen[win.id] then
                    advancementSeen[win.id]=true
                    if visible then
                        newAdvancements=newAdvancements or {}
                        newAdvancements[#newAdvancements+1]=win
                    end
                end
            end
        end
    end
    if not visible then return end
    if p.scope=="PRIVATE_TEST" or p.scope=="TOURNAMENT" then
        local production=p.scope=="TOURNAMENT"
        if p.bracket.state=="completed" and p.bracket.champion then
            Announce(id,p.finalized and "finalized" or "private-final",p.finalized and "Tournament complete" or "Final result reported",ns.NotificationContent.Format(p.finalized and "%s - finalized result" or "%s - organizer log; awaiting confirmation",p.names[p.bracket.champion] or ns.NotificationContent.Text("Winner")),false,false,true,production)
        elseif production then
            local assignment=ns.NotificationContent.TournamentReadyKey(p)
            if assignment then
                Announce(id,"private-ready:"..assignment,"Your match is ready",ns.NotificationContent.Text("Challenge your assigned opponent."),false,true,true,true,nil,assignment)
            end
        elseif p.role=="player" and not p.broadcast and p.assignmentStatus=="Both players ready" and p.match then
            Announce(id,"private-ready:"..p.match.id..":"..p.bracket.revision,"Your match is ready",ns.NotificationContent.Text("Challenge your assigned opponent."),false,true,true,false)
        end
        -- Actionable match-ready notice is offered before celebration.
        for _,win in ipairs(newAdvancements or {}) do
            Enqueue({id="advancement:"..id..":"..win.id,kind="tournament",productionTournament=true,
                personalTournament=true,title=win.label,body=ns.NotificationContent.Format("Round %d / %d",win.round,win.total),
                localizedBody=true,advancement=win})
        end
        return
    end
    if p.broadcast then
        for i=#queue,1,-1 do if queue[i].personalTournament then table.remove(queue,i) end end
        if lifetime.held and lifetime.held.message.personalTournament then lifetime.held=nil end
        if current and current.personalTournament then Clear();Pump() end
    end
    if p.bracket.state=="completed" and p.bracket.champion then
        Announce(id,"champion","Tournament complete",ns.NotificationContent.Format("%s is champion",p.names[p.bracket.champion] or ns.NotificationContent.Text("Winner")))
        N.CheckTournamentAwards(id,p)
    elseif p.role=="player" and not p.broadcast then
        if p.state=="eliminated" then
            Announce(id,"eliminated","Tournament result",ns.NotificationContent.Text("You are eliminated. Keep watching the remaining matches."),false,true)
        elseif p.match then
            Announce(id,"ready:"..p.match.id,"Your match is ready",ns.NotificationContent.Format("%s\nBest of %d",p.match.opponent,p.match.bestOf),false,true)
        elseif p.upcoming then
            Announce(id,"upcoming:"..p.upcoming.id,"Get ready for the next round",ns.NotificationContent.Text("Your opponent is being decided."),false,true)
        end
    end
end
function N.OnTournamentGrace(o)
    if type(o)~="table" or o.scope~="SIMULATED" or not o.notice then return end
    local p=ns.TournamentRegistration.PreviewSnapshot()
    if not p or p.event.id~=o.event then return end
    local name=p.names[o.player] or "Test player"
    local key="grace:"..o.match..":"..tostring(o.sequence or 0)..":"..o.notice
    if o.notice=="started" then
        Announce(o.event,key,"Player disconnected",ns.NotificationContent.Format("%s has five minutes to reconnect.",name),true)
    elseif o.notice=="reconnected" then
        Announce(o.event,key,"Player reconnected",ns.NotificationContent.Format("%s is back.",name),false)
    elseif o.notice=="forfeited" then
        Announce(o.event,key,"Match forfeited",ns.NotificationContent.Format("%s did not reconnect in time.",name),true)
    end
end
function N.ClearPrivateTournamentGrace(event,match,sequence)
    local id="preview:tournament:"..tostring(event)..":private-grace:"..tostring(match)..":"..tostring(sequence)..":started"
    for i=#queue,1,-1 do if queue[i].id==id then table.remove(queue,i) end end
    if current and current.id==id then Clear();Pump() end
end
function N.OnPrivateTournamentGrace(o)
    if type(o)~="table" or (o.scope~="PRIVATE_TEST" and o.scope~="TOURNAMENT") or not o.notice then return end
    if o.notice~="started" then N.ClearPrivateTournamentGrace(o.event,o.match,o.sequence) end
    if o.notice=="interrupted" then return end
    local p=ns.TournamentSession and ns.TournamentSession.GetProjection()
    if not p or p.event.id~=o.event then return end
    local name=p.names[o.player] or "Player"
    local key="private-grace:"..o.match..":"..tostring(o.sequence or 0)..":"..o.notice
    local function Report(text)
        return o.reported and ns.NotificationContent.Format("Organizer reports: %s",text) or text
    end
    local production=o.scope=="TOURNAMENT"
    if o.notice=="started" then
        Announce(o.event,key,"Player disconnected",Report(ns.NotificationContent.Format("%s has a reconnect window.",name)),true,false,true,production,"reconnect")
    elseif o.notice=="reconnected" then
        Announce(o.event,key,"Player reconnected",Report(ns.NotificationContent.Format("%s is back.",name)),false,false,true,production)
    elseif o.notice=="forfeited" then
        Announce(o.event,key,"Match forfeited",Report(ns.NotificationContent.Format("%s did not reconnect in time.",name)),true,false,true,production,"bracket")
    end
end
function N.PreviewTournamentReady()
    if not ready or Blocked() then return false,"Finish your duel or combat first." end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled." end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications." end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first." end
    local p=ns.TournamentRegistration and ns.TournamentRegistration.PreviewSnapshot()
    if not p or p.scope~="SIMULATED" or p.role~="player" or not p.match then return false,"No local test match ready." end
    return Enqueue({id="preview:tournament-ready",kind="tournament",preview=true,
        title="Your match is ready",body=ns.NotificationContent.Format("%s\nBest of %d - Local test only",p.match.opponent,p.match.bestOf),localizedBody=true})
end
function N.PreviewWarning()
    if not PREVIEW_ENABLED or not ready then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    return Enqueue({id="preview:warning",kind="warning",preview=true,
        title="Preview: Disputed result",body="Rating was not changed.",warningAction="history"})
end
-- Visibility notice belongs to Notifications, but is deliberately not queued
-- against the hidden HUD. It has no sound or mouse capture; existing alerts
-- retain their own queue/anchor and are not replayed by this notice.
local instanceNotice,instanceLine,instanceProgress,instanceTimer
local instanceLabels={party="Hidden in this dungeon.",raid="Hidden in this raid.",pvp="Hidden in this battleground.",arena="Hidden in this arena."}
function N.HideInstanceNotice()
    if instanceTimer then local old=instanceTimer;instanceTimer=nil;pcall(old.Cancel,old) end
    if instanceNotice then
        M.Stop(instanceProgress);instanceNotice:Hide()
    end
end
local function BuildInstanceNotice()
    instanceNotice=CreateFrame("Frame","DuelsReimaginedInstanceNotice",UIParent)
    local f=instanceNotice
    f:SetSize(340,76);f:SetFrameStrata("HIGH");f:SetClampedToScreen(true);f:EnableMouse(false)
    f:SetPoint("TOP",UIParent,"TOP",0,-112)
    local back=f:CreateTexture(nil,"BACKGROUND")
    back:SetAllPoints(f);back:SetColorTexture(.075,.045,.026,.97)
    S.Plate(f,"shellCopper",{corner=12,layer="ARTWORK",sublevel=1})
    local icon=f:CreateTexture(nil,"ARTWORK")
    icon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
    Position(icon,f,14,17,40,40)
    local function Line(value,size,color,y,h)
        local label=ns.NotificationContent.BindText(S.Text(f,value,size,color),value)
        Position(label,f,66,y,256,h);label:SetJustifyH("LEFT");label:SetWordWrap(false)
        if S.ConstrainText then S.ConstrainText(label,256,h,8) end
        return label
    end
    Line("Duel Widget hidden",15,C.pale,9,23)
    instanceLine=Line("",12,C.text,32,17)
    Line("Returns when you leave.",11,C.muted or C.text,49,16)
    instanceProgress=f:CreateTexture(nil,"OVERLAY")
    instanceProgress:SetColorTexture(.78,.56,.27,.85)
    Position(instanceProgress,f,14,70,312,2)
    f:Hide()
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Instance visibility notice",f) end
end
function N.ShowInstanceNotice(kind)
    local label=instanceLabels[kind]
    if not label or Settings.Get("duelHUDInstanceNotice")~=true or not C_Timer or type(C_Timer.NewTimer)~="function" then return false end
    N.HideInstanceNotice()
    if not instanceNotice then BuildInstanceNotice() end
    instanceLine:SetText(ns.NotificationContent.Text(label))
    instanceProgress:SetSize(312,2)
    instanceNotice:Show()
    local t
    t=C_Timer.NewTimer(5,function()
        if instanceTimer==t then instanceTimer=nil;N.HideInstanceNotice() end
    end)
    instanceTimer=t
    if Settings.Get("reduceMotion")~=true then
        M.Value(instanceProgress,312,0,5,function(_,v)instanceProgress:SetSize(math.max(.1,v),2)end,"Notification Effects",N.HideInstanceNotice)
    end
    return true
end
-- One explicit sample factory for embedded and actual-position previews.
-- No calls to the rank settlement, grant, record, or tournament producers.
local function Sample(state)
    local m={id="preview:studio:"..state,preview=true,title="New update available",body="Sample notification — not a real release."}
    if state=="promotion" or state=="placement" then
        local rules=ns.SeasonRules
        m.kind="promotion";m.placement=state=="placement"
        m.oldRank=rules.Rank(m.placement and 1186 or 2188,m.placement and 0 or rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
        m.rating=m.placement and 1280 or 2212
        m.newRank=rules.Rank(m.rating,rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
        m.gain=24;m.rankContext=m.placement and "Rank earned this season!" or "New season rating peak!"
    elseif state=="record" then
        m.kind="record";m.record={key="fastest",index=1,label="Shortest Victory",old=12.6,new=8.4};m.extra=2
    elseif state=="achievement" or state=="legendary" then
        local id=state=="legendary" and "thousand" or "first"
        local row=ns.Achievements.Describe(id)
        if not row then return nil end
        local _,target,category=ns.Achievements.GetRequirement(id)
        row.earned=true;row.target=target;row.category=category
        m.kind="achievement";m.achievement=row
        m.rewardText,m.rewardTarget=RewardText(row)
    elseif state=="advancement" then
        m.kind="tournament";m.advancement={label="Final qualified",round=3,total=3}
        m.title=m.advancement.label;m.body="Sample notification — no tournament activity."
    elseif state=="warning" then
        m.kind="warning";m.title="Disputed result";m.body="Rating was not changed.";m.warningAction="history"
    elseif state~="update" then return nil end
    return m
end
function N.PreviewInGame(state,audible)
    if not PREVIEW_ENABLED or not ready or type(state)~="string" then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled" end
    if state=="achievement" or state=="legendary" then
        if not WantsNotice("achievement") then return false,"Achievement alerts are disabled" end
    end
    if state=="record" and not WantsNotice("record") then return false,"Personal record notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    local m=Sample(state)
    if not m then return false,"Preview unavailable" end
    m.previewSound=audible~=false;m.studioPreview=true
    if not Enqueue(m) then return false,"Preview unavailable" end
    -- Do not hide Studio if its sample could not actually be placed.
    if current and current.studioPreview and card:IsShown() then return true end
    if current and current.studioPreview then Clear() end
    for i=#queue,1,-1 do if queue[i].studioPreview then table.remove(queue,i) end end
    return false,"Preview unavailable"
end
-- Embedded preview runs the exact same entrance and celebration timeline.
function N.SampleReadingTime(state)
    if state=="placement" or state=="update" then return end
    local m=Sample(state)
    if m then return ReadingTime(m) end
end
function N.GetPreviewDuration(state)
    local m=Sample(state)
    if not m then return .7 end
    if m.kind=="promotion" or m.kind=="record" or m.kind=="achievement" or m.advancement or m.kind=="warning" then
        return .32+CelebrationDuration(m)
    end
    return .7
end
-- Isolated, inert sample view: uses exactly the live art and Pose routine.
function N.CreateEmbedded(parent)
    local host=CreateFrame("Frame",nil,parent);host:SetSize(450,265);host:EnableMouse(false)
    local sample=CreateFrame("Frame",nil,host);sample:EnableMouse(false)
    sample:SetPoint("CENTER",host,"CENTER",0,-12)
    local view=NewNotificationView(sample,{})
    local prior,m,duration
    function host.Paint(state,p)
        if prior~=state then
            m=Sample(state)
            if not m then return end
            local width=m.kind=="warning" and WARN_WIDTH or WIDTH
            local height=m.kind=="warning" and WARN_BODY or m.kind=="achievement" and ACH_BODY or BODY
            local extension=m.kind=="warning" and WARN_EXTENSION or m.kind=="achievement" and ACH_CONNECTOR-ACH_OVERLAP or CONNECTOR
            sample:SetSize(width,height+extension)
            view.panel:SetSize(width,height);view.panel:ClearAllPoints();view.panel:SetPoint("TOPLEFT",sample,"TOPLEFT")
            view.Paint(m);prior=state
            duration=N.GetPreviewDuration(state)
        end
        if not m then return end
        local v=p or 1
        local elapsed=v*duration
        local alpha=Settings.Get("reduceMotion") and 1 or math.min(1,elapsed/.32)
        local rank=m.kind=="promotion" or m.kind=="record" or m.advancement
        view.glow:SetAlpha(m.kind==nil and .85*alpha or 0)
        view.rankHeaderGlow:SetAlpha(rank and .82*alpha or 0)
        view.rankHalo:SetAlpha(rank and .68*alpha or 0)
        view.achGlow:SetAlpha(m.kind=="achievement" and .85*alpha or 0)
        view.Pose(m,Clamp((elapsed-.32)/math.max(.01,duration-.32)))
        sample:SetAlpha(alpha)
    end
    host:HookScript("OnHide",function()
        if m then view.Pose(m,1) else view.StopFX() end
    end)
    return host
end
function N.GetDiagnosticBlocked()return not Enabled() or Blocked() end
function N.GetDiagnosticResources()
    return {subscriptions=(unsubscribePresence and 1 or 0)+(unsubscribeDuel and 1 or 0),
        timers=delayCount+(soundRetry and 1 or 0)+(instanceTimer and 1 or 0),queued=#queue+(lifetime.held and 1 or 0)+(lifetime.boundaryHeld and 1 or 0),instanceNotice=instanceNotice and instanceNotice:IsShown() and 1 or 0}
end
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do
    pcall(events.RegisterEvent,events,event)
end
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        ready=true;events:UnregisterEvent("PLAYER_LOGIN")
        unsubscribePresence=ns.Presence.Subscribe(function(snapshot) ns.UpdateNotices.Observe(snapshot);Update() end)
        unsubscribeDuel=ns.DuelDetection.Subscribe(function() Pump() end)
        local hud=ns.DuelHUD.GetRegularNotificationAnchor()
        local function RefreshAnchor()
            if not ns.DuelHUD.IsSwitchingNotificationAnchor() then N.Refresh() end
        end
        hud:HookScript("OnShow",RefreshAnchor);hud:HookScript("OnHide",RefreshAnchor)
        ns.UpdateNotices.Observe(ns.Presence.GetSnapshot())
        if ns.UpdateNotices.StartDiscovery then ns.UpdateNotices.StartDiscovery(Update) end
        N.CheckAchievements()
        if not Later(function()loginDone=true;Update()end,10) then
            loginDone=true;Update()
        end
    else
        Pump();N.Reanchor()
    end
end)

if ns.PerformanceInspector then ns.PerformanceInspector.Register(events,"OnEvent","Notifications") end
