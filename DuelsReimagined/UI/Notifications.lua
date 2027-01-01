local _,ns=...
-- Shared, bounded presentation queue. Update producer and simulated promotion preview.
-- No gameplay, network, patch-catalogue or ranking writes.
local N={};ns.Notifications=N
local S,C,M,Settings=ns.Style,ns.Style.color,ns.Motion,ns.Settings
local Audio=ns.AudioPlayback
-- Edit Mode percentages multiply the smaller base, including existing saves.
local ATTACHED_SCALE,DETACHED_SCALE=.80,.70
local WIDTH,BODY=620*DETACHED_SCALE,308*DETACHED_SCALE
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectralAlerts.png"
local SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\General.mp3"
local PROMOTION_SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\RankPromotion.mp3"
local RECORD_SOUND=SOUND:gsub("General%.mp3$","Record.mp3")
local TOURNAMENT_SOUND=SOUND:gsub("General%.mp3$","Tournament.mp3")
-- Keep the existing minimum reading times independent of shorter cues.
local PROMOTION_SOUND_SECONDS=8.04
local ACHIEVEMENT_SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\Achievement.mp3"
local ACHIEVEMENT_SOUND_SECONDS=6.426094
local WARNING_SOUND="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\Warning.mp3"
local WARNING_SOUND_SECONDS=1.227750
local card=CreateFrame("Frame","DuelsReimaginedNotificationCard",UIParent)
card:SetSize(WIDTH,BODY);card:SetFrameStrata("HIGH")
card:SetClampedToScreen(true);card:EnableMouse(true);card:Hide()
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Notifications",card) end
local function Position(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
end
-- Shared timeline bound: used by renderer, live celebration and Studio playback.
local function Clamp(v)return math.max(0,math.min(1,v)) end
-- The card has one visual owner. All layouts use the same event, text,
-- expiry and sound. The height includes the crest above a detached card.
local Content=ns.NotificationContent
local function Dimensions(m,free)
    local compact=m.kind=="warning" or m.kind=="instance" or
        m.kind=="tournament" and not m.advancement and m.title~="Tournament complete" and m.title~="Your match is ready"
    if free then
        if compact then return 537,216,62,99 end
        return 620,not m.kind and 308 or 290,84,131
    end
    return 456,not m.kind and 166 or compact and 124 or 146,0,compact and 81 or 98
end
local hues={
    gold={{1,.71,.24},{1,.9,.61}},amber={{1,.52,.15},{1,.81,.49}},
    jade={{.25,.85,.59},{.70,1,.83}},ice={{.26,.62,1},{.67,.91,1}},
    silver={{.57,.69,.85},{.84,.91,1}},violet={{.74,.35,1},{.94,.76,1}},
    aqua={{.13,.84,.81},{.62,1,.98}},orange={{1,.47,.15},{1,.82,.53}},
    red={{1,.22,.18},{1,.67,.51}}
}
local parchment,ivory={1,.95,.81},{.95,.91,.86}
local rarityHues={"gold","jade","ice","violet","amber"}
local recordCells={fastest=2,longest=2,streak=8,dailyWins=9,dailyDuels=9,rating=7,rival=13,days=9}
local eventCells={
    ["Player disconnected"]={12,"orange"},["Player reconnected"]={11,"jade"},
    ["Match forfeited"]={6,"red"},["Your match is ready"]={13,"gold"},
    ["Get ready for the next round"]={2,"ice"},["Tournament result"]={6,"silver"},
    ["Final result reported"]={1,"silver"},["Tournament complete"]={1,"gold"}
}
local function Identity(m)
    if m.achievement then
        local a=m.achievement
        local cell=(a.category=="Challenges" or a.id=="tested") and 3 or a.category=="Tournaments" and 1 or a.id=="rising" and 6 or 13
        local tag=m.testTournament and (m.privateTest and "PRIVATE TEST: Achievement" or "LOCAL TEST: Achievement")
            or a.category=="Challenges" and "CHALLENGE MILESTONE" or a.rarity==5 and "Legendary achievement" or "ACHIEVEMENT UNLOCKED"
        return cell,rarityHues[a.rarity] or "gold",tag,a.title
    elseif m.record then
        return recordCells[m.record.key] or 2,"aqua","NEW PERSONAL RECORD",m.record.label
    elseif m.kind=="promotion" then
        local hue=m.placement and "amber" or m.newRank.name=="Duelist" and "violet" or "ice"
        local header=m.placement and "FIRST RANK EARNED" or "Rank promotion"
        if not m.placement and m.rankContext and m.rankContext~="Congratulations!" then header=m.rankContext end
        return nil,hue,header,m.newRank.name or m.newRank.label
    elseif m.kind=="progression" then return 5,"gold","Duel Level 3",m.title
    elseif m.kind=="instance" then return 10,"silver","Duel Widget",m.title
    elseif m.advancement then return 1,m.advancement.round==m.advancement.total and "gold" or "ice","TOURNAMENT ADVANCEMENT",m.advancement.label
    elseif m.kind=="warning" or m.kind=="tournament" then
        local spec=eventCells[m.title]
        local category=m.kind=="warning" and not spec and (m.boundaryCycle or m.boundarySample) and "Boundary Assistant"
            or m.kind=="warning" and not spec and "Warning" or "Tournament"
        if m.tournamentPreview and not m.productionTournament then category=m.privateTest and "PRIVATE TEST: Tournament" or "LOCAL TEST: Tournament" end
        return spec and spec[1] or 4,spec and spec[2] or (m.boundaryCycle or m.boundarySample) and "red" or "orange",category,m.title
    end
    return nil,"gold","Duels Reimagined","New update available"
end
local function NewNotificationView(card,actions)
    local panel=CreateFrame("Frame",nil,card);panel:EnableMouse(false)
    local function Frame(parent,level)
        local f=CreateFrame("Frame",nil,parent)
        f:EnableMouse(false);f:SetFrameLevel(parent:GetFrameLevel()+level)
        return f
    end
    local function Sprite(parent,layer,level)
        local t=parent:CreateTexture(nil,layer,nil,level or 0)
        t:SetTexture(ART)
        if t.SetSnapToPixelGrid and t.SetTexelSnappingBias then t:SetSnapToPixelGrid(false);t:SetTexelSnappingBias(0) end
        return t
    end
    local function Crop(t,x,y,w,h)
        t:SetTexCoord((x+.5)/2048,(x+w-.5)/2048,(y+.5)/1024,(y+h-.5)/1024)
        return t
    end
    local function Cell(t,i)return Crop(t,i%8*256+4,math.floor(i/8)*256+4,248,248)end
    local function Center(t,parent,w,h,x,y)
        t:ClearAllPoints();t:SetSize(w,h);t:SetPoint("CENTER",parent,"CENTER",x or 0,y or 0)
    end
    local function Light(parent,layer,level)
        local t=Crop(Sprite(parent,layer,level),1158,776,240,240)
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        return t
    end
    local veil=Sprite(panel,"BACKGROUND",-5)
    local wash=Light(panel,"BACKGROUND",-4)
    local edges,glints={},{}
    for i=1,2 do
        edges[i]=Crop(Sprite(panel,"BORDER"),8,752+1,1008,94)
        glints[i]=Light(panel,"ARTWORK",0)
    end
    local wings=Crop(Sprite(panel,"BORDER",1),4,516,1016,218)
    local icon=Frame(panel,1)
    local halo=Light(icon,"BACKGROUND",-1)
    local dial=Cell(Sprite(icon,"ARTWORK",1),0)
    local mark=Sprite(icon,"ARTWORK",2)
    local hand=Sprite(icon,"ARTWORK",3)
    local logo=Sprite(icon,"ARTWORK",3)
    logo:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
    local oldRankArt=ns.CompetitiveUI.CreateRankEmblem(icon,106,false)
    local rankArt=ns.CompetitiveUI.CreateRankEmblem(icon,106,false)
    oldRankArt:SetPoint("CENTER",icon,"CENTER");rankArt:SetPoint("CENTER",icon,"CENTER")
    local copy=Frame(panel,3)
    local function Label(size,parent)
        local f=S.Text(parent or copy,"",size,C.pale)
        if f.SetShadowOffset then f:SetShadowOffset(1,-1);f:SetShadowColor(.02,.01,.03,1) end
        if f.SetJustifyV then f:SetJustifyV("MIDDLE") end
        return f
    end
    local tag,title,body,reward=Label(12),Label(24),Label(14),Label(15)
    local arrow=Crop(Sprite(copy,"ARTWORK"),1578,841,184,110)
    local recordOld,recordNew=Label(15),Label(18)
    local star=Crop(Sprite(copy,"ARTWORK"),1798,784,224,224)
    local rewardHit
    local function Button(text,primary,fn)
        local b=CreateFrame("Button",nil,panel)
        b:SetFrameLevel(panel:GetFrameLevel()+6);b:RegisterForClicks("LeftButtonUp")
        local face=Crop(Sprite(b,"BACKGROUND"),primary and 4 or 516,878,504,129)
        face:SetAllPoints(b)
        local label=Content.BindText(S.Text(b,text,14,C.pale),text)
        label:SetAllPoints(b);label:SetJustifyH("CENTER");label:SetWordWrap(false)
        if S.ConstrainText then S.ConstrainText(label,139,27,9) end
        b:SetScript("OnEnter",function()face:SetVertexColor(1,1,1)end)
        b:SetScript("OnLeave",function()face:SetVertexColor(.94,.94,.94)end)
        b:SetScript("OnMouseDown",function()face:SetVertexColor(.78,.78,.78)end)
        b:SetScript("OnMouseUp",function()face:SetVertexColor(1,1,1)end)
        b:SetScript("OnClick",fn)
        return b
    end
    local updateAction=Button("Get update",true,function()if actions.open then actions.open()end end)
    local updateDismiss=Button("Remind tomorrow",false,function()if actions.dismiss then actions.dismiss(true)end end)
    local close=CreateFrame("Button",nil,panel);close:SetFrameLevel(panel:GetFrameLevel()+6)
    local closeText=S.Text(close,"×",18,C.pale);closeText:SetAllPoints(close);closeText:SetJustifyH("CENTER")
    close:SetScript("OnClick",function()if actions.dismiss then actions.dismiss(false)end end)
    if actions.interactive then
        if ns.InterfaceAudio then
            ns.InterfaceAudio.Bind(updateAction);ns.InterfaceAudio.Bind(updateDismiss,"close");ns.InterfaceAudio.Bind(close,"close")
        end
        rewardHit=CreateFrame("Button",nil,panel);rewardHit:SetFrameLevel(panel:GetFrameLevel()+6)
        rewardHit:SetAllPoints(body);rewardHit:RegisterForClicks("LeftButtonUp")
        rewardHit:SetScript("OnClick",function()if actions.reward then actions.reward()end end)
        rewardHit:Hide()
        if ns.Tooltips then ns.Tooltips.Bind(rewardHit,function()return {title=Content.Text("Unlocked reward"),detail=Content.Text("Click to open your reward collection."),outsideWindow=true}end) end
        actions.hoverTargets={rewardHit,updateAction,updateDismiss,close}
    else
        for _,button in ipairs({updateAction,updateDismiss,close}) do button:EnableMouse(false) end
    end
    local fx=Frame(panel,2);fx:SetAllPoints(panel)
    local function Effect(file)
        local t=fx:CreateTexture(nil,"ARTWORK")
        t:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"..file)
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:Hide();return t
    end
    local shock=Effect("BoundaryHalo.tga")
    local arc=Effect("ProfileEffectArc.tga")
    local flash=Effect("ProfileEffectGlow.tga")
    local rays={Light(fx,"ARTWORK"),Light(fx,"ARTWORK")}
    local sparks={}
    for i=1,16 do
        local a=i*2.399963
        local t=Effect("ProfileEffectSpark.tga")
        sparks[i]={t=t,x=math.cos(a),y=math.sin(a),phase=i*17%23/23,drift=i*29%37/37}
    end
    local w,h,cap,size,cx,cy,free,cell,hot,bright,tw,tx,ty,wingWidth
    local function StopFX()
        fx:Hide();flash:Hide();arc:Hide();shock:Hide()
        for _,t in ipairs(rays) do t:Hide() end
        for _,s in ipairs(sparks) do s.t:Hide() end
    end
    local function Spot(t,x,y,width,height,a)
        if a<.002 then t:Hide();return end
        Position(t,panel,x-width*.5,y-height*.5,width,height);t:SetAlpha(Clamp(a));t:Show()
    end
    local function EffectsPose(m,p,level)
        if p>=1 or Settings.Get("reduceMotion") then StopFX();return end
        local alarm=m.kind=="warning"
        local u=Clamp(p*2.4)
        local travel=1-(1-u)^3
        local power=level==3 and 1 or level==2 and .85 or .62
        fx:Show()
        local pulse=math.sin(2*math.pi*p)^2
        local r=size*(.81+travel*(level==3 and 1.15 or .79))
        Spot(shock,cx,cy,r,r,alarm and pulse*.88 or (1-u)^2*power)
        Spot(flash,cx,cy,w*.7,15,math.max(0,1-math.abs(u-.24)*4)*power)
        if arc.SetRotation then arc:SetRotation(p*4.8) end
        Spot(arc,cx,cy,size*1.14,size*1.14,level>=2 and math.sin(math.pi*p)*.68 or 0)
        for i,t in ipairs(rays) do Spot(t,w*(.5+(i==1 and -1 or 1)*.43*travel),cap,98,6,math.sin(u*math.pi)) end
        local n=level==3 and 16 or 12
        if level<2 then n=alarm and 6 or 5 end
        for i,s in ipairs(sparks) do
            if i>n then s.t:Hide() else
                local k=Clamp((p-s.phase*.21)/(.79+s.phase*.18))
                local d=1-(1-k)^3
                local radius=size*(.32+d*(.22+s.drift*.52))
                local x,y=cx+radius*s.x,cy+radius*s.y-24*k*k
                if i%3==0 then x=w*(.12+.76*s.drift);y=cap+(h-cap)*(.9-.64*s.phase)-k*57
                elseif m.record then x=cx+114*k-44*s.drift;y=cy+46*s.y end
                local a=math.sin(math.pi*k)^.65*(.72+.28*math.sin(19*p+i))
                local len=(i%4==0 and 24 or i%3==0 and 15 or 8)*(.65+.45*a)
                Spot(s.t,x,y,len,len,a*power)
            end
        end
    end
    local function Tint(t,c)t:SetVertexColor(c[1],c[2],c[3],1)end
    local function Ease(t)return 1-(1-Clamp(t))^3 end
    local function Pose(m,p)
        if not w then return end
        if Settings.Get("reduceMotion") then p=1 end
        local level=Content.Intensity(m)
        if m.title=="Tournament complete" or m.kind=="progression" then level=3 end
        local bloom=Ease(p*(m.kind=="promotion" and 4 or 2.7))
        local beat=math.sin(math.pi*bloom)
        local reveal=Ease((p-.11)*3)
        local scale=.82+.18*bloom+.16*beat
        local r=size*scale
        Center(dial,icon,r*.92,r*.92)
        if dial.SetRotation then dial:SetRotation(.7*(1-bloom)) end
        Center(halo,icon,r*1.86,r*1.86)
        halo:SetAlpha(.38+beat*.29)
        if cell then
            local d=r*(cell==13 and .78 or .70)
            Center(mark,icon,d,d)
            if cell==2 or cell==5 then
                Center(hand,icon,d,d,0,cell==5 and -d*.14*(1-bloom) or 0)
                if hand.SetRotation then hand:SetRotation(cell==2 and (1-bloom)*4.7 or 0) end
            end
        elseif m.kind=="promotion" then
            local old=not m.placement and reveal<1
            oldRankArt:SetShown(old)
            if old then oldRankArt:SetAlpha(1-reveal) end
            rankArt:SetAlpha(m.placement and 1 or reveal)
            rankArt:SetScale(.93+.07*bloom+.12*math.sin(math.pi*reveal))
        else Center(logo,icon,r*.61,r*.61) end
        if wingWidth then
            local span=wingWidth*(.1+.9*bloom+.045*beat)
            Position(wings,panel,(w-span)*.5,cap-span*45/420,span,span*90/420)
            wings:SetAlpha(bloom)
        end
        local rise=Ease(p*3.5)
        copy:ClearAllPoints();copy:SetPoint("TOPLEFT",panel,"TOPLEFT",tx,-ty-6*(1-rise))
        title:SetAlpha(.62+.38*rise);body:SetAlpha(.43+.57*reveal)
        reward:SetAlpha(Ease((p-.18)*3));star:SetAlpha(reward:GetAlpha())
        if m.record then
            arrow:SetAlpha(bloom);recordNew:SetAlpha(reveal)
            recordNew:SetTextColor(bright[1],bright[2],bright[3],1)
        end
        for i,t in ipairs(glints) do
            local x=w*(.5+(i==1 and -1 or 1)*.41)
            Spot(t,x,cap,112,6,.45+beat*.55)
        end
        EffectsPose(m,p,level)
    end
    local rule,mirror=Light(copy,"ARTWORK"),Light(copy,"ARTWORK")
    local function Line(f,words,y,height,pt,color,wrap,x,width,justify)
        width=width or tw
        Position(f,copy,x or 0,y,width,height)
        f:SetJustifyH(justify or (free and "CENTER" or "LEFT"))
        f:SetWordWrap(wrap==true)
        if S.ResizeText then S.ResizeText(f,pt) end
        f:SetTextColor(color[1],color[2],color[3],1)
        Content.Fit(f,type(words)=="table" and words or {words},width,height,math.max(9,math.floor(pt*.62)),wrap)
    end
    local accents={wash,halo,arc,shock,flash,rule,mirror,edges[1],edges[2]}
    local highlights={star,arrow,hand,dial,rays[1],rays[2],glints[1],glints[2],wings}
    local function ApplyPalette(hue)
        hot,bright=hues[hue][1],hues[hue][2]
        for _,t in ipairs(accents) do Tint(t,hot) end
        for _,t in ipairs(highlights) do Tint(t,bright) end
        for _,s in ipairs(sparks) do Tint(s.t,bright) end
    end
    local function PaintArt(m,detached)
        free=detached==true
        w,h,cap,size=Dimensions(m,free)
        local hue,category,name
        cell,hue,category,name=Identity(m)
        ApplyPalette(hue)
        local compact=size==81 or size==99
        local rank=m.kind=="promotion"
        local update=not m.kind
        card:SetSize(w,h);Position(panel,card,0,0,w,h)
        Crop(veil,free and 1540 or 1028,516,504,248)
        Position(veil,panel,0,cap,w,h-cap)
        cx=free and w*.5 or 31+size*.5
        cy=free and cap-(compact and 11 or 18) or update and 62 or h*.5
        Position(icon,panel,cx-size*.5,cy-size*.5,size,size)
        Position(wash,panel,cx-145,cy-85,290,170);wash:SetAlpha(.29)
        for i,t in ipairs(edges) do
            Position(t,panel,w*.01,(i==1 and cap or h)-12,w*.98,24)
        end
        wingWidth=free and m.kind~="warning" and m.kind~="instance" and (compact and 320 or 420) or nil
        wings:SetShown(wingWidth~=nil)
        mark:SetShown(cell~=nil);logo:SetShown(update)
        dial:SetShown(not rank);hand:SetShown(cell==2 or cell==5)
        if cell then Cell(mark,cell);Tint(mark,cell==13 and {1,1,1} or bright) end
        if cell==2 or cell==5 then Cell(hand,cell==2 and 14 or 15) end
        oldRankArt:Hide();rankArt:SetShown(rank)
        if rank then
            local d=size*1.07
            rankArt:SetSize(d,d);oldRankArt:SetSize(d,d)
            rankArt.Paint(m.newRank);oldRankArt.Paint(m.oldRank)
        end
        return category,name,compact,rank,update
    end
    local function Paint(m,detached)
        local category,name,compact,rank,update=PaintArt(m,detached)
        local record=m.record~=nil
        local words=Content.Words(m)
        local bonus
        if rank then
            words=m.placement and Content.Text(m.rankContext or "Congratulations!") or
                Content.Format("%s > %s",Content.Text(m.oldRank.label),Content.Text(m.newRank.label))
            bonus=Content.RatingText(m)
        elseif m.advancement then
            words=Content.Format("Round %d / %d",m.advancement.round,m.advancement.total)
        elseif m.achievement then
            bonus=m.testTournament and Content.Text("TEST") or "+"..(m.combinedPoints or m.achievement.points).." "..Content.Text("Achievement Points")
        elseif record and (m.extra or 0)>0 then
            bonus=Content.Format(m.extra==1 and "+%d more record" or "+%d more records",m.extra)
        end
        tx=free and 63 or 31+size+15
        tw=free and w-126 or w-tx-41
        ty=free and cap+(compact and 39 or 51) or update and 10 or compact and 15 or bonus and 16 or 24
        Position(copy,panel,tx,ty,tw,h-ty)
        local heading=free and not compact and 44 or 32
        local textY=20+heading
        local lines=free and not compact and 44 or 40
        Line(tag,string.upper(Content.Text(category)),0,18,free and 13 or 12,bright)
        local len=tag.GetStringWidth and tag:GetStringWidth() or tw
        local dash=math.min(62,(tw-len)*(free and .5 or 1)-7)
        rule:SetShown(dash>8);mirror:SetShown(free and dash>8)
        if dash>8 then
            local x=free and (tw-len)*.5 or 0
            Position(rule,copy,x+len+5,8,dash,2)
            if free then Position(mirror,copy,x-5-dash,8,dash,2) end
        end
        Line(title,m.version and Content.Title(m) or Content.Text(name),19,heading,free and (compact and 29 or 34) or compact and 23 or 25,parchment)
        body:SetShown(not record)
        recordOld:SetShown(record);recordNew:SetShown(record);arrow:SetShown(record)
        if record then
            local x=free and tw*.5 or tw*.44
            local R=ns.PersonalRecords
            Line(recordOld,R.Format(m.record.key,m.record.old),textY,lines,free and 20 or 17,C.pale,false,0,x-23,"RIGHT")
            Position(arrow,copy,x-15,textY+lines*.5-9,30,18)
            Line(recordNew,R.Format(m.record.key,m.record.new),textY,lines,free and 23 or 20,bright,false,x+23,tw-x-23,"LEFT")
        else
            Line(body,words,textY,lines,free and not compact and 16 or 14,ivory,true)
        end
        reward:SetShown(bonus~=nil);star:SetShown(bonus~=nil)
        if bonus then
            local y=textY+lines
            Line(reward,bonus,y,22,free and 17 or 15,bright,false,free and 0 or 20,tw-20)
            local length=reward.GetStringWidth and reward:GetStringWidth() or tw-20
            Position(star,copy,free and (tw-length)*.5-29 or 0,y+3,16,16)
        end
        if rewardHit then rewardHit:SetShown(m.achievement~=nil and Content.Destination(m,true)~=nil and m.rewardTarget~=nil) end
        updateAction:SetShown(update);updateDismiss:SetShown(update)
        if update then
            Position(updateAction,panel,w*.5-158,h-53,154,34)
            Position(updateDismiss,panel,w*.5+4,h-53,154,34)
        end
        Position(close,panel,w-(free and 103 or 53),cap+5,28,28);close:SetShown(not actions.passive)
        Pose(m,1)
    end
    return {panel=panel,Paint=Paint,Pose=Pose,StopFX=StopFX,Detached=function()return free end}
end
local liveActions={interactive=true}
local liveView=NewNotificationView(card,liveActions)
local panel,Paint=liveView.panel,liveView.Paint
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
local rankGlowKey,celebrated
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
local function Detached()
    return ns.NotificationLayout and ns.NotificationLayout.Detached() or false
end
function N.LayoutSize()return WIDTH,BODY end
local function HUDVisible()
    if Detached() then return true end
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
    if ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive() then return true end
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
    if state=="promotion" or state=="placement" or state=="rankup" then return "promotion" end
    if state=="achievement" or state=="legendary" then return "achievement" end
    if state=="tournament" or state=="advancement" or state=="ready" then return "tournament" end
    if state=="outside" then return "warning" end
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
-- Compare the two connected positions only on arrival or an explicit
-- relayout. Never inspect chat contents or change Blizzard frame anchors.
local obstacles={"ChatFrame1","ChatFrame2","ChatFrame3","ChatFrame4","ChatFrame5",
    "ChatFrame6","ChatFrame7","ChatFrame8","ChatFrame9","ChatFrame10","MainMenuBar",
    "MainActionBar","MultiBarBottomLeft","MultiBarBottomRight","MultiBarLeft",
    "MultiBarRight","MultiBar5","MultiBar6","MultiBar7","PetActionBar","StanceBar"}
local function PreferBelow(hud,hf,w,h)
    local top,bottom=hud:GetTop()*hf,hud:GetBottom()*hf
    local up,down=UIParent:GetHeight()-top,bottom
    local prefer=ns.DuelHUD.IsTournamentHUDActive()
    if up+.01<h+8 or down+.01<h+8 then
        if up~=down then return down>up end
        return prefer
    end
    local x=Plain(hud.GetCenter,hud)
    if type(x)~="number" then return prefer end
    local left=math.max(0,math.min(UIParent:GetWidth()-w,x*hf-w/2))
    local above,below=0,0
    for _,key in ipairs(obstacles) do
        local f=_G[key]
        if type(f)=="table" and (not f.IsForbidden or Plain(f.IsForbidden,f)==false) and Plain(f.IsVisible,f) then
            local scale=Plain(f.GetEffectiveScale,f)
            local l,r=Plain(f.GetLeft,f),Plain(f.GetRight,f)
            local b,t=Plain(f.GetBottom,f),Plain(f.GetTop,f)
            if type(scale)=="number" and type(l)=="number" and type(r)=="number"
                and type(b)=="number" and type(t)=="number" then
                scale=scale/UIParent:GetEffectiveScale()
                local span=math.max(0,math.min(left+w,r*scale+6)-math.max(left,l*scale-6))
                b,t=b*scale-6,t*scale+6
                above=above+span*math.max(0,math.min(top+h+2,t)-math.max(top+2,b))
                below=below+span*math.max(0,math.min(bottom-2,t)-math.max(bottom-h-2,b))
            end
        end
    end
    -- A chat margin touching a corner must not reverse the entire stack.
    -- Preserve the existing fallback for a genuinely obstructed upper lane.
    if not prefer and above-below<w*h*.5 then return false end
    if above==below then return prefer end
    return below<above
end
local below
local function Place(animate,resizing)
    local detached=Detached()
    local width,body=Dimensions(current,detached)
    if liveView.Detached()~=detached then Paint(current,detached) end
    if detached then
        local x,y,scale=ns.NotificationLayout.Get()
        local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        x,y,scale=Settings.ClampVisualLayout(x,y,scale,w,h,WIDTH,BODY)
        if not x then return false end
        scale=scale*DETACHED_SCALE
        below=false
        card:SetScale(scale);card:ClearAllPoints()
        card:SetPoint("CENTER",UIParent,"BOTTOMLEFT",w*x/scale,h*y/scale-offset)
    else
        local hud=ns.DuelHUD and ns.DuelHUD.GetNotificationAnchor()
        if not HUDVisible() or not hud:GetTop() or not hud:GetBottom() then return false end
        local scale=ATTACHED_SCALE*(ns.DuelHUD.GetNotificationScale and ns.DuelHUD.GetNotificationScale() or hud:GetScale())
        local hf=hud:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local room=UIParent:GetHeight()-hud:GetTop()*hf-8
        -- Allow a modest size adjustment near the top edge before flipping.
        if not ns.DuelHUD.IsTournamentHUDActive() and room>=body*scale*.8 then
            scale=math.min(scale,room/body)
        end
        card:SetScale(scale)
        local factor=card:GetEffectiveScale()/UIParent:GetEffectiveScale()
        if not animate then
            if resizing and not ns.DuelHUD.IsTournamentHUDActive() then
                below=room+0.01<body*factor and hud:GetBottom()*hf>room+8
            else below=PreferBelow(hud,hf,width*factor,body*factor) end
        end
        card:ClearAllPoints()
        if below then card:SetPoint("TOP",hud,"BOTTOM",0,-2+offset)
        else card:SetPoint("BOTTOM",hud,"TOP",0,2-offset) end
    end
    local inset=math.floor(width*.2)
    lifetime.span=width-inset*2
    Position(lifetime.track,panel,inset,body-8,lifetime.span,2)
    lifetime.fill:ClearAllPoints();lifetime.fill:SetPoint("TOPLEFT",lifetime.track,"TOPLEFT")
    return true
end
function N.Reanchor(resizing)
    if card:IsShown() and not (resizing and Detached()) then Place(false,resizing) end
end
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
        Place(true)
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
    CancelExpiry(false);lifetime.hovered=nil;StopRankGlow(failed);celebrated=nil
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
    if m.kind=="progression" or m.title=="Tournament complete" then return 2.2 end
    local level=ns.NotificationContent.Intensity(m)
    return level==3 and 2.2 or level==2 and 1.8 or .95
end
local function Celebrate()
    StopRankGlow()
    local m=current
    if not m then return end
    if Settings.Get("reduceMotion") then liveView.Pose(m,1);return end
    local key={};rankGlowKey=key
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
        if v==1 then rankGlowKey=nil end
    end,"Notification Effects",function()if current==m then AnimationFailed()end end)
end
local function ShowCurrent()
    if not current or card:IsShown() then return end
    Paint(current,Detached());offset=18;if not Place() then return end;card:SetAlpha(0);card:Show()
    if not current.preview and not current.boundaryCycle and not Retired(current.id,true) then seen[current.id]=true end
    local firstAppearance=not celebrated
    celebrated=true
    if firstAppearance then liveView.Pose(current,0) end
    -- A paused alert resumes at rest, without another burst or sound.
    if Animate(0,1,.32,firstAppearance and Celebrate or nil)==false then return end
    if not current then return end
    Play()
    if current.kind or current.studioPreview then StartExpiry() end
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
    if m.kind=="record" and m.record and ns.DuelEnding and ns.DuelEnding.Celebrated(m.id,m.record.key) then
        if not m.alternate then return false end
        m.record,m.alternate,m.extra=m.alternate,nil,m.extra-1
    end
    return (m.preview or not seen[m.id]) and not Snoozed(m)
        and WantsNotice(m.kind)
end
-- One suspended card belongs to the existing queue, not another renderer.
-- Preserve the exact remaining lifetime and sound/celebration flags.
local function HoldCurrent(slot)
    lifetime[slot or "held"]={message=current,remaining=lifetime.remaining,total=lifetime.total,
        sound=shownSound,soundDuration=lifetime.soundDuration,celebrated=celebrated}
    Clear()
end
local function RestoreHeld(slot)
    local h=lifetime[slot];lifetime[slot]=nil
    if h and not Snoozed(h.message) and WantsNotice(h.message.kind) then
        current=h.message;shownSound=h.sound;celebrated=h.celebrated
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
            current=h.message;shownSound=h.sound;celebrated=h.celebrated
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
    return {me=d.me,client=d.client,values=model.values,count=model.count,row=d.matches[1],rank=ns.NotificationContent.RankSnapshot(profile,d.current),
        streak=d.personal and d.personal.signedStreak,rival=d.latestRival}
end
function N.PrepareRecordNotice(before,after,outcome)
    local row=after and after.row
    if not before or not row or before.me~=after.me or before.client~=after.client or
        before.row and before.row.id==row.id or after.count~=before.count+1 or
        row.kind~="standard" or row.outcome~=outcome or (outcome~="won" and outcome~="lost") then return nil end
    if ns.DuelEnding then pcall(ns.DuelEnding.Highlight,before,after) end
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
    return Enqueue({id="record:"..notice.id,kind="record",record=changes[1],alternate=changes[2],extra=#changes-1}) or promoted
end
function N.Preview()
    if not PREVIEW_ENABLED or not ready then return false,"Preview unavailable" end
    if Blocked() then return false,"Finish your duel or combat first" end
    if not Settings.Get("notificationEnabled") then return false,"Notifications are disabled" end
    if not HUDVisible() then return false,"Show the Duel HUD to receive notifications" end
    if current or lifetime.held or #queue>0 or ResultHeld() then return false,"Dismiss the current notification first" end
    return Enqueue({id="preview:update",preview=true,title="New update available",
        body="CurseForge  /  GitHub"})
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
        title="Disputed result",body="Rating was not changed.",warningAction="history"})
end
-- Visibility notice belongs to Notifications, but is deliberately not queued
-- against the hidden HUD. It has no sound or mouse capture; existing alerts
-- retain their own queue/anchor and are not replayed by this notice.
local instanceNotice,instanceView,instanceProgress,instanceTimer
local instanceLabels={party="Hidden in this dungeon.",raid="Hidden in this raid.",pvp="Hidden in this battleground.",arena="Hidden in this arena."}
function N.HideInstanceNotice()
    if instanceTimer then local old=instanceTimer;instanceTimer=nil;pcall(old.Cancel,old) end
    if instanceNotice then
        M.Stop(instanceProgress);instanceView.StopFX();instanceNotice:Hide()
    end
end
local function BuildInstanceNotice()
    instanceNotice=CreateFrame("Frame","DuelsReimaginedInstanceNotice",UIParent)
    local f=instanceNotice
    f:SetFrameStrata("HIGH");f:SetClampedToScreen(true);f:EnableMouse(false)
    f:SetPoint("TOP",UIParent,"TOP",0,-112)
    instanceView=NewNotificationView(f,{passive=true})
    instanceProgress=instanceView.panel:CreateTexture(nil,"OVERLAY")
    instanceProgress:SetColorTexture(.68,.81,1,.85)
    f:Hide()
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Instance visibility notice",f) end
end
function N.ShowInstanceNotice(kind)
    local label=instanceLabels[kind]
    if not label or Settings.Get("duelHUDInstanceNotice")~=true or not C_Timer or type(C_Timer.NewTimer)~="function" then return false end
    N.HideInstanceNotice()
    if not instanceNotice then BuildInstanceNotice() end
    local m={kind="instance",title="Duel Widget hidden",localizedBody=true,
        body=Content.Text(label).." "..Content.Text("Returns when you leave.")}
    -- This separate, silent lane remains clear of queued detached alerts.
    local detached=Detached()
    instanceNotice:SetScale(detached and DETACHED_SCALE or ATTACHED_SCALE)
    instanceView.Paint(m,detached)
    Position(instanceProgress,instanceView.panel,(instanceNotice:GetWidth()-312)*.5,instanceNotice:GetHeight()-8,312,2)
    instanceProgress:SetShown(not Settings.Get("reduceMotion"))
    instanceNotice:Show()
    local t
    t=C_Timer.NewTimer(5,function()
        if instanceTimer==t then instanceTimer=nil;N.HideInstanceNotice() end
    end)
    instanceTimer=t
    if Settings.Get("reduceMotion")~=true then
        local settled=false
        M.Value(instanceProgress,312,0,5,function(_,v)
            if instanceTimer~=t then return end
            instanceProgress:SetSize(math.max(.1,v),2)
            if not settled then
                local p=Clamp((312-v)/100)
                instanceView.Pose(m,p);settled=p==1
            end
        end,"Notification Effects",N.HideInstanceNotice)
    end
    return true
end
-- One explicit sample factory for embedded and actual-position previews.
-- No calls to the rank settlement, grant, record, or tournament producers.
local function Sample(state)
    local m={id="preview:studio:"..state,preview=true,title="New update available",body="CurseForge  /  GitHub"}
    if state=="unlock" then
        m.kind="progression";m.title="Ranked unlocked";m.body="Challenge another Level 3 duelist to begin placements."
    elseif state=="ready" then
        m.kind="tournament";m.title="Your match is ready";m.body=Content.Format("%s\nBest of %d","Thornblade",3);m.localizedBody=true
    elseif state=="outside" then
        m.kind="warning";m.boundarySample=true;m.title="OUT OF BOUNDS!";m.body="Return to the duel area immediately!"
    elseif state=="promotion" or state=="placement" or state=="rankup" then
        local rules=ns.SeasonRules
        m.kind="promotion";m.placement=state=="placement"
        m.oldRank=rules.Rank(m.placement and 1186 or state=="rankup" and 1788 or 2188,m.placement and 0 or rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
        m.rating=m.placement and 1280 or state=="rankup" and 1812 or 2212
        m.newRank=rules.Rank(m.rating,rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
        m.gain=24;m.rankContext=m.placement and "Rank earned this season!" or state=="rankup" and "Congratulations!" or "New season rating peak!"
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
        m.title=m.advancement.label;m.body=""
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
    return .32+CelebrationDuration(m)
end
-- Isolated, inert sample view: uses exactly the live art and Pose routine.
function N.CreateEmbedded(parent,layoutOnly)
    local host=CreateFrame("Frame",nil,parent);host:EnableMouse(false)
    host:SetSize(layoutOnly and WIDTH or 660,layoutOnly and BODY or 336)
    local sample=CreateFrame("Frame",nil,host);sample:EnableMouse(false)
    sample:SetPoint("CENTER",host,"CENTER")
    local view=NewNotificationView(sample,{})
    local prior,m,duration,priorDetached
    function host.Paint(state,p)
        local detached=layoutOnly or Detached()
        if prior~=state or priorDetached~=detached then
            m=Sample(state)
            if not m then return end
            sample:SetScale(detached and DETACHED_SCALE or 1.30*ATTACHED_SCALE)
            view.Paint(m,detached);prior=state;priorDetached=detached
            duration=N.GetPreviewDuration(state)
        end
        if not m then return end
        local v=p or 1
        local elapsed=v*duration
        local alpha=Settings.Get("reduceMotion") and 1 or math.min(1,elapsed/.32)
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
