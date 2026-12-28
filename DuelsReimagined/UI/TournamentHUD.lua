local _,ns=...
local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Fmt(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
-- A distinct presentation, not a new duel engine. DuelHUD alone selects
-- which HUD is active. This view consumes a detached tournament snapshot.
local B={};ns.TournamentHUD=B
local W,H=900,156
local S=ns.Style
local C=S and S.color
local Settings=ns.Settings
local root,fields,draft,editing
local fixtureTimer
local localSpectator
local Safety=ns.RuntimeSafety
local function Round(m)
    local remaining=m.roundCount-m.round
    return remaining==0 and "Final" or remaining==1 and "Semifinal" or remaining==2 and "Quarterfinal" or "Round of "..2^(remaining+1)
end
function B.Project(p)
    if type(p)~="table" or (p.scope~="SIMULATED" and p.scope~="PRIVATE_TEST" and p.scope~="TOURNAMENT") or (p.role~="player" and p.role~="host" and p.role~="spectator")
        or type(p.bracket)~="table" or type(p.event)~="table" or type(p.event.id)~="string"
        or type(p.event.draft)~="table" or type(p.event.draft.name)~="string" then return nil end
    local v=p.bracket
    local private=p.scope=="PRIVATE_TEST" or p.scope=="TOURNAMENT"
    if v.state~="running" and v.state~="disputed" then return nil end
    local rows=v.rounds
    if type(rows)~="table" or #rows<1 or #rows>6 then return nil end
    local m
    for _,round in ipairs(rows) do
        for _,row in ipairs(round) do
            if row.id==p.selected and row.state=="ready" then m=row;break end
        end
    end
    if not m and v.dispute then
        for _,round in ipairs(rows) do for _,row in ipairs(round) do if row.id==v.dispute.match then m=row end end end
    end
    -- Personal journey state is distinct from a featured match. Never
    -- paint a different player's score as the participant's own scoreboard.
    if p.scope=="TOURNAMENT" and p.role=="player" and not p.broadcast and
        (not m or not p.match or p.match.id~=m.id) then
        local j=ns.TournamentJourney and ns.TournamentJourney.Project(p)
        if j then
            return {title=p.event.draft.name,round=j.round,left=p.member.name or "You",right="Awaiting opponent",leftCaption=not p.member.name,rightCaption=true,
                bestOf=v.bestOf,score=0,opponentScore=0,game=1,status=j.status,key=p.event.id..":waiting",
                scope=p.scope,viewer=p.role,canPlay=false,waiting=true}
        end
    end
    if not m then
        return {title=p.event.draft.name,round="Tournament",left="Awaiting match",right="Awaiting match",leftCaption=true,rightCaption=true,
            bestOf=v.bestOf,score=0,opponentScore=0,game=1,status="Waiting for next match",key=p.event.id..":waiting",
            scope=p.scope,broadcast=p.broadcast,canPlay=false,viewer=p.role}
    end
    local function Whole(n,lo,hi) return type(n)=="number" and n>=lo and n<=hi and n==math.floor(n) end
    local best=v.bestOf
    if not (best==1 or best==3 or best==5) or not Whole(m.round,1,#rows) or type(m.wins)~="table" then return nil end
    local needed=math.floor(best/2)+1
    if not Whole(m.wins[1],0,needed) or not Whole(m.wins[2],0,needed) then return nil end
    local names=p.names or {}
    local own=p.role=="player" and p.match and p.match.id==m.id
    local swap=own and p.member and m.b==p.member.guid and not p.broadcast
    local left,right=swap and m.b or m.a,swap and m.a or m.b
    local sa,sb=m.wins[swap and 2 or 1],m.wins[swap and 1 or 2]
    local status
    if p.held or v.state=="disputed" then status="Match on hold"
    elseif private then status=p.graceStatus or (p.observedDuel and "Duel in progress" or p.assignmentStatus or (own and "Your match - snapshot" or "Organizer snapshot"))
    elseif p.broadcast or p.role=="spectator" then status="Featured match ready"
    elseif own then status="It's your turn!"
    elseif p.role=="host" then status="Featured match ready"
    elseif p.state=="eliminated" then status="Eliminated - watching"
    elseif p.upcoming then status="Get ready for next round"
    else status="Waiting for your turn" end
    local demo=not private and p.demo and p.demo.match==m.id and p.demo
    local offline=not private and p.offline and p.offline.match==m.id and p.offline
    local hpA,hpB,elapsed
    if demo then
        elapsed=demo.elapsed
        local progress=math.min(1,elapsed/demo.duration)
        hpA=math.floor(100-progress*(demo.winner==left and 54 or 100))
        hpB=math.floor(100-progress*(demo.winner==right and 54 or 100))
        if not p.broadcast and p.role=="player" and not own then
            status=p.state=="eliminated" and "Eliminated - watching" or p.upcoming and "Get ready for next round" or "Waiting for your turn"
        else status="Simulated fight" end
    elseif offline then
        status="Reconnecting "..string.format("%02d:%02d",math.floor(offline.remaining/60),offline.remaining%60)
    end
    return {title=p.event.draft.name,round=Round({round=m.round,roundCount=#rows}),bestOf=best,
        game=sa+sb+1,left=names[left] or "Awaiting player",right=names[right] or "Awaiting player",leftCaption=not names[left],rightCaption=not names[right],
        score=sa,opponentScore=sb,status=status,key=p.event.id..":"..m.id,scope=p.scope,
        own=not not own,matchID=m.id,canPlay=not private and v.state=="running",broadcast=p.broadcast,viewer=p.role,
        readyCount=p.readyCount or 0,leftGuid=left,rightGuid=right,
        demo=not not demo,offline=not not offline,hpA=hpA,hpB=hpB,elapsed=elapsed,
        spectating=p.broadcast==true and not own and not p.seat}
end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Text(p,x,y,w,h,size,color,align)
    local f=S.Text(p,"",size,color)
    f:SetJustifyH(align or "CENTER");f:SetWordWrap(false)
    At(f,p,x,y,w,h)
    return f
end
local function Emblem(p,x,y,w,h)
    local t=p:CreateTexture(nil,"OVERLAY")
    ns.TournamentUI.PaintEmblem(t);At(t,p,x,y,w,h)
    return t
end
local function Side(p,enemy)
    local side={}
    local cx=enemy and 776 or 124
    local tx=enemy and 566 or 156
    local ring=CreateFrame("Frame",nil,p);At(ring,p,cx-24,54,48,48)
    side.icon=ring:CreateTexture(nil,"ARTWORK")
    At(side.icon,ring,1,1,46,46)
    if ring.CreateMaskTexture and side.icon.AddMaskTexture then
        pcall(function()
            local mask=ring:CreateMaskTexture()
            mask:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPortraitMask.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(side.icon);side.icon:AddMaskTexture(mask);side.mask=mask
        end)
    end
    side.name=Text(p,tx,61,178,21,16,C.pale,enemy and "RIGHT" or "LEFT")
    if S.ConstrainText then S.ConstrainText(side.name,178,21,10) end
    local track=CreateFrame("Frame",nil,p);At(track,p,tx,85,178,17)
    local skin=track:CreateTexture(nil,"BACKGROUND")
    skin:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPremiumParts.png")
    skin:SetTexCoord(26.5/1024,309.5/1024,292.5/512,329.5/512);skin:SetAllPoints(track)
    side.hp=CreateFrame("StatusBar",nil,track);At(side.hp,track,4,3,170,11)
    side.hp:SetStatusBarTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDHealthFill.png")
    side.hp:SetMinMaxValues(0,100);side.hp:SetStatusBarColor(1,1,1)
    local overlay=CreateFrame("Frame",nil,track)
    overlay:SetFrameLevel(side.hp:GetFrameLevel()+1);overlay:SetAllPoints(track)
    side.health=Text(overlay,0,0,178,17,10,C.text)
    return side
end
local function Build()
    if root then return end
    root=CreateFrame("Frame","DuelsReimaginedTournamentHUD",UIParent)
    root:SetSize(W,H);root:SetFrameStrata("MEDIUM");root:SetClampedToScreen(true);root:EnableMouse(false);root:Hide()
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Tournament HUD",root) end
    local art=root:CreateTexture(nil,"BACKGROUND")
    art:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelTournamentScoreboard.tga")
    art:SetTexCoord(0,900/1024,0,156/256);art:SetAllPoints(root)
    ns.Chrome.Sharp(art)
    local front=CreateFrame("Frame",nil,root);front:SetAllPoints(root)
    front:SetFrameLevel(root:GetFrameLevel()+2);front:EnableMouse(false)
    Emblem(front,48,66,40,32);Emblem(front,812,66,40,32)
    Emblem(front,428,0,44,31)
    local left=Side(front,false);local right=Side(front,true)
    local vs=Text(front,402,67,96,38,24,C.gold);vs:SetText("VS")
    local title=Text(front,310,23,280,22,19,C.pale)
    if S.ConstrainText then S.ConstrainText(title,280,22,11) end
    local format=Text(front,310,43,280,15,11,C.pale)
    local score=Text(front,350,67,44,34,24,C.text)
    local opponentScore=Text(front,506,67,44,34,24,C.text)
    local game=Text(front,173,113,166,23,12,C.pale)
    local status=Text(front,340,110,220,29,17,C.gold)
    local sim=S.Action(front,Tr("Simulate game"),"footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    At(sim,front,574,113,149,23)
    sim:SetScript("OnClick",function()
        if editing or not ns.DuelHUD or not ns.DuelHUD.IsTournamentHUDActive() then return end
        local ok,why=B.RequestGame()
        if not ok and ns.Feedback then ns.Feedback.Toast(Tr(why or "Test game unavailable"),sim) end
    end)
    local test=Text(front,10,129,134,20,10,C.muted);test:SetText(Tr("LOCAL TEST"))
    fields={left=left,right=right,title=title,format=format,score=score,opponentScore=opponentScore,game=game,status=status,sim=sim,test=test}
end
local function Layout()
    Build()
    local x,y,scale=Settings.GetVisualLayout("tournamentHUD")
    if draft then x,y,scale=unpack(draft) end
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    x,y,scale=Settings.ClampVisualLayout(x,y,scale,w,h,W,H)
    if not x then return end
    root:SetScale(scale);root:ClearAllPoints()
    root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",w*x/scale,h*y/scale)
end
local observedUnits={}
-- Only the spectator surface may acquire visible non-group player tokens.
-- The regular tournament and Showdown contracts remain unchanged.
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Safety.Plain(v) end
end
local function Identity(unit,guid,skip)
    if type(unit)~="string" or unit==skip or not unit:match("^[%w]+$") then return nil end
    local id=ns.Group.ReadCompetitiveIdentity(unit)
    if id and id.guid==guid then return {unit=unit,class=id.class} end
end
local function VisibleUnit(guid,skip)
    local token=Read(UnitTokenFromGUID,guid)
    local found=Identity(token,guid,skip)
    if found then return found end
    for _,unit in ipairs({"target","focus","mouseover"}) do
        found=Identity(unit,guid,skip)
        if found then return found end
    end
    -- Bounded fallback on identity/lifecycle changes, never on a ticker.
    local plates=Read(C_NamePlate and C_NamePlate.GetNamePlates)
    local n=Safety.Length(plates,100)
    if n then
        for i=1,n do
            local ok,unit=pcall(function()return plates[i].namePlateUnitToken end)
            if ok then
                found=Identity(Safety.Plain(unit,nil,"string"),guid,skip)
                if found then return found end
            end
        end
    end
end
local function ObservedUnit(guid,showdown,spectating,skip)
    if type(guid)~="string" then return nil end
    local g=ns.Group
    if showdown then
        for _,unit in ipairs({"player","target","focus","mouseover"})do
            local id=g.ReadCompetitiveIdentity(unit)
            if id and id.guid==guid then return {unit=unit,class=id.class}end
        end
        return nil
    end
    local roster=g.GetSnapshot()
    local found
    if roster and roster.complete and not roster.stale then
        for _,row in ipairs(roster.members) do
            if row.guid==guid and row.online==true then
                local id=Identity(row.unit,guid,skip)
                if id then
                    if found then return nil end
                    found=id
                end
            end
        end
    end
    return found or (spectating and VisibleUnit(guid,skip) or nil)
end
-- Ceremony models reuse this exact identity resolver, once per reveal.
function B.ResolveObservedPlayer(guid) return ObservedUnit(guid,false,true) end
local function ObservedScope(m)
    return m.scope=="PRIVATE_TEST" or m.scope=="TOURNAMENT" or m.scope=="SHOWDOWN" or m.scope=="OBSERVED" or m.scope=="PUBLIC_SPECTATOR"
end
-- Extend the approved scoreboard only in observer mode. Native bars accept
-- restricted values directly; do not calculate with them, cache or transmit them.
local function Strip(parent,x,y,w,h,r,g,b)
    local bar=CreateFrame("StatusBar",nil,parent)
    At(bar,parent,x,y,w,h)
    local bg=bar:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(bar);bg:SetColorTexture(.05,.04,.04,.9)
    bar:SetStatusBarTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDHealthFill.png")
    bar:SetStatusBarColor(r,g,b);bar:SetMinMaxValues(0,100);bar:SetValue(0);bar:Hide()
    return bar
end
local function ObserverStrips(side,i)
    if side.power then return end
    local x=i==1 and 160 or 570
    local parent=side.name:GetParent()
    side.power=Strip(parent,x,103,170,5,.25,.5,.9)
    side.cast=Strip(parent,x,137,170,13,.83,.57,.23)
    local labelParent=CreateFrame("Frame",nil,side.cast);labelParent:SetAllPoints(side.cast)
    labelParent:SetFrameLevel(side.cast:GetFrameLevel()+1)
    side.castName=Text(labelParent,0,0,170,13,9,C.text)
    -- Separate native shield meter: does not imply health + absorb arithmetic.
    side.shield=Strip(parent,x,109,170,4,.35,.76,.95)
    side.effects={};side.recentIcons={};side.recent={}
    local function Icons(list,y,count)
        for k=1,count do
            local slot=CreateFrame("Frame",nil,parent)
            At(slot,parent,x+52+(k-1)*25,y,23,23)
            local icon=slot:CreateTexture(nil,"ARTWORK");icon:SetAllPoints(slot)
            slot.icon=icon
            local ok,cd=pcall(CreateFrame,"Cooldown",nil,slot,"CooldownFrameTemplate")
            if ok and cd then cd:SetAllPoints(slot);slot.cd=cd end
            slot:Hide();list[k]=slot
        end
    end
    side.effectsLabel=Text(parent,x,157,49,22,10,C.muted,"LEFT")
    side.effectsLabel:SetText(Tr("Effects"));side.effectsLabel:Hide()
    side.recentLabel=Text(parent,x,183,49,22,10,C.muted,"LEFT")
    side.recentLabel:SetText(Tr("Recent"));side.recentLabel:Hide()
    Icons(side.effects,157,4);Icons(side.recentIcons,183,4)
end
local function HideIcons(slots)
    for _,slot in ipairs(slots or {}) do
        if slot.cd and slot.cd.Clear then pcall(slot.cd.Clear,slot.cd) end
        slot:Hide()
    end
end
local function ClearRecent(side)
    side.recent={};HideIcons(side.recentIcons)
    if side.recentLabel then side.recentLabel:Hide() end
end
local function HideStrips(side)
    if not side.power then return end
    side.power:Hide();side.cast:Hide();side.castName:SetText("")
    side.shield:Hide();HideIcons(side.effects);side.effectsLabel:Hide()
    ClearRecent(side);side.observerGuid=nil;side.observerToken=nil
end
local function PaintShield(side,unit)
    side.shield:Hide()
    if not unit or type(UnitGetTotalAbsorbs)~="function" then return end
    local ok,amount,maximum=pcall(function()return UnitGetTotalAbsorbs(unit),UnitHealthMax(unit)end)
    if not ok then return end
    if Safety.Accessible(amount) and (type(amount)~="number" or amount<=0) then return end
    if Safety.Accessible(maximum) and (type(maximum)~="number" or maximum<=0) then return end
    if pcall(function()side.shield:SetMinMaxValues(0,maximum);side.shield:SetValue(amount)end) then side.shield:Show() end
end
local effectFilters={"HARMFUL|CROWD_CONTROL","HELPFUL|BIG_DEFENSIVE","HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE","HELPFUL|IMPORTANT|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE"}
local function PaintEffects(side,unit)
    HideIcons(side.effects);side.effectsLabel:Hide()
    local api=C_UnitAuras
    -- Filters can lose their meaning when a unit is not visible. Do not
    -- label inaccessible or ambiguous auras, and never unwrap secret data.
    if not unit or Read(UnitIsVisible,unit)~=true or not api
        or type(api.GetAuraDataByIndex)~="function" or type(api.IsAuraFilteredOutByInstanceID)~="function" then return end
    local count,seen=0,{}
    for _,filter in ipairs(effectFilters) do
        local aura=Read(api.GetAuraDataByIndex,unit,1,filter)
        local idOK,id=Safety.Field(aura,"auraInstanceID")
        local iconOK,icon=Safety.Field(aura,"icon")
        if idOK and type(id)=="number" and not seen[id] and iconOK
            and (type(icon)=="number" or type(icon)=="string")
            and Read(api.IsAuraFilteredOutByInstanceID,unit,id,filter)==false then
            local slot=side.effects[count+1]
            if pcall(slot.icon.SetTexture,slot.icon,icon) then
                if slot.cd then
                    if type(api.GetAuraDuration)=="function" and type(slot.cd.SetCooldownFromDurationObject)=="function" then
                        pcall(function()slot.cd:SetCooldownFromDurationObject(api.GetAuraDuration(unit,id))end)
                    else
                        local eOK,expires=Safety.Field(aura,"expirationTime")
                        local dOK,duration=Safety.Field(aura,"duration")
                        if eOK and dOK and type(expires)=="number" and type(duration)=="number" and duration>0 then
                            pcall(slot.cd.SetCooldown,slot.cd,expires-duration,duration)
                        end
                    end
                end
                slot:Show();count=count+1;seen[id]=true
            end
        end
    end
    side.effectsLabel:SetShown(count>0)
end
local function AddRecent(side,spellID)
    spellID=Safety.Plain(spellID,nil,"number")
    if not spellID or spellID<=0 then return end
    local icon=Read(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,spellID)
    if type(icon)~="number" and type(icon)~="string" then return end
    -- This is a list of observed successful casts, not a cooldown tracker.
    table.insert(side.recent,1,icon)
    while #side.recent>#side.recentIcons do table.remove(side.recent) end
    HideIcons(side.recentIcons)
    for i,texture in ipairs(side.recent) do
        local slot=side.recentIcons[i];slot.icon:SetTexture(texture);slot:Show()
    end
    side.recentLabel:Show()
end
local function PaintPower(side,unit)
    side.power:Hide()
    if not unit then return end
    local ok,power,maximum=pcall(function()return UnitPower(unit),UnitPowerMax(unit)end)
    if not ok then return end
    if Safety.Accessible(maximum) and (type(maximum)~="number" or maximum<=0) then return end
    if Safety.Accessible(power) and type(power)~="number" then return end
    local painted=pcall(function()
        side.power:SetMinMaxValues(0,maximum);side.power:SetValue(power)
    end)
    if not painted then return end
    local good,kind,token=pcall(UnitPowerType,unit)
    kind=good and Safety.Plain(kind,nil,"number")
    token=good and Safety.Plain(token,nil,"string")
    local color=PowerBarColor and (token and PowerBarColor[token] or kind and PowerBarColor[kind])
    side.power:SetStatusBarColor(color and color.r or .25,color and color.g or .5,color and color.b or .9)
    side.power:Show()
end
local function PaintCast(side,unit)
    side.cast:Hide();side.castName:SetText("")
    if not unit or type(side.cast.SetTimerDuration)~="function" then return end
    for _,channel in ipairs({false,true}) do
        local info=channel and UnitChannelInfo or UnitCastingInfo
        local duration=channel and UnitChannelDuration or UnitCastingDuration
        if type(info)=="function" and type(duration)=="function" then
            local ok,name=pcall(info,unit)
            if ok and (not Safety.Accessible(name) or name~=nil) then
                local direction=Enum and Enum.StatusBarTimerDirection
                if direction then
                    local painted=pcall(function()
                        local timer=duration(unit)
                        side.cast:SetTimerDuration(timer,nil,channel and direction.RemainingTime or direction.ElapsedTime)
                        side.castName:SetText(name)
                    end)
                    if painted then side.cast:Show();return end
                end
            end
        end
    end
end
local function PaintObserver(side,i,m,unit)
    if not m.spectating or m.confirmedWinner then HideStrips(side);return end
    ObserverStrips(side,i)
    local guid=i==1 and m.leftGuid or m.rightGuid
    if side.observerGuid~=guid or side.observerToken~=unit or not unit then ClearRecent(side) end
    side.observerGuid=guid;side.observerToken=unit
    if m.owner=="spectator" and m.scope=="SIMULATED" then
        side.shield:Hide();HideIcons(side.effects);side.effectsLabel:Hide()
        local power=i==1 and m.powerA or m.powerB
        side.power:SetMinMaxValues(0,100);side.power:SetValue(power or 0)
        side.power:SetStatusBarColor(i==1 and .8 or .22,i==1 and .18 or .48,i==1 and .15 or .9);side.power:Show()
        if m.castSide==i then
            side.cast:SetMinMaxValues(0,100);side.cast:SetValue(m.castProgress or 0)
            side.castName:SetText(Tr(m.castName or ""));side.cast:Show()
        else side.cast:Hide();side.castName:SetText("") end
    elseif ObservedScope(m) then
        PaintPower(side,unit);PaintCast(side,unit);PaintShield(side,unit);PaintEffects(side,unit)
    else HideStrips(side) end
end
-- The spectator HUD owns two small, non-interactive world indicators.
-- No new observer, polling loop, raid marker or Blizzard nameplate changes.
local worldColors={{.38,.73,.98,1},{.98,.43,.36,1}}
local worldMarkers={}
local worldHooked
local function WorldPair(m)
    if not m or not m.spectating or m.own or m.confirmedWinner or m.waiting
        or (m.scope~="TOURNAMENT" and m.scope~="PUBLIC_SPECTATOR")
        or type(m.leftGuid)~="string" or type(m.rightGuid)~="string" or m.leftGuid==m.rightGuid then return false end
    local me=ns.Group.ReadPlayerIdentity("player")
    return me and type(me.guid)=="string" and me.guid~=m.leftGuid and me.guid~=m.rightGuid or false
end
local function ClearWorldMarker(i)
    local f=worldMarkers[i]
    if not f then return end
    -- Own frame only. Never change a nameplate or its secure children.
    pcall(f.Hide,f);pcall(f.SetAlpha,f,0)
    if Read(InCombatLockdown)==false then
        pcall(f.ClearAllPoints,f);pcall(f.SetParent,f,root)
    end
    f.boundPlate=nil;f.boundToken=nil;f.boundGuid=nil
end
local function ClearWorldMarkers()
    ClearWorldMarker(1);ClearWorldMarker(2)
end
function B.ClearWorldMarkers() ClearWorldMarkers() end
local function WorldMarker(i)
    local f=worldMarkers[i]
    if f then return f end
    f=CreateFrame("Frame",nil,root);f:Hide();f:SetSize(42,23);f:EnableMouse(false)
    local color=worldColors[i]
    local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(f);bg:SetColorTexture(.025,.033,.043,.94)
    local function Edge(point,w,h,x,y)
        local t=f:CreateTexture(nil,"BORDER");t:SetSize(w,h);t:SetPoint(point,f,point,x,y)
        t:SetColorTexture(unpack(color))
    end
    Edge("TOP",42,1,0,0);Edge("BOTTOM",42,2,0,0)
    Edge("LEFT",1,23,0,0);Edge("RIGHT",1,23,0,0)
    local icon=f:CreateTexture(nil,"ARTWORK");icon:SetSize(16,16);icon:SetPoint("LEFT",4,0)
    f.classIcon=icon
    local label=S.Text(f,i==1 and "A" or "B",12,color,true);label:SetPoint("RIGHT",-5,0)
    label:SetJustifyH("CENTER")
    worldMarkers[i]=f
    if not worldHooked then
        root:HookScript("OnHide",ClearWorldMarkers);worldHooked=true
    end
    return f
end
local function WorldPlate(token,guid,removed)
    if type(token)~="string" or not token:match("^nameplate%d+$") or token==removed then return nil end
    local identity=Identity(token,guid,removed)
    if not identity then return nil end
    -- Only query the native public plate for the exact revalidated token.
    local plate=Read(C_NamePlate and C_NamePlate.GetNamePlateForUnit,token,false)
    if not plate then return nil end
    local ok,allowed=pcall(function()
        return Read(plate.IsForbidden,plate)==false and Read(plate.IsShown,plate)==true
    end)
    if ok and allowed then return plate,identity.class end
end
local function AttachWorldMarker(i,token,guid,plate,class)
    local f=WorldMarker(i)
    if f.boundPlate~=plate or f.boundToken~=token or f.boundGuid~=guid then
        ClearWorldMarker(i)
        local ok=pcall(function()
            f:SetParent(plate);f:ClearAllPoints();f:SetPoint("BOTTOM",plate,"TOP",0,6)
            f:SetFrameLevel(plate:GetFrameLevel()+3)
            if f.SetIgnoreParentScale then f:SetIgnoreParentScale(true) end
        end)
        if not ok then ClearWorldMarker(i);return end
        f.boundPlate=plate;f.boundToken=token;f.boundGuid=guid
    end
    local texture=class and "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark"
    f.classIcon:SetTexture(texture)
    f:SetAlpha(1);f:Show()
end
local function RefreshWorldMarkers(m,removed)
    if editing or not root or not root:IsShown() or not WorldPair(m)
        or Read(InCombatLockdown)~=false or Read(IsInInstance)~=false then ClearWorldMarkers();return end
    local d=ns.DuelDetection.GetSnapshot()
    if not d or d.state~="idle" or d.active or d.challenge then ClearWorldMarkers();return end
    local guids={m.leftGuid,m.rightGuid}
    local found={}
    -- Prefer the existing observation token. A group/target token may not
    -- be a nameplate token, so use one bounded shared plate enumeration
    -- for unresolved sides, only on lifecycle or match projection changes.
    for i=1,2 do
        local u=observedUnits[i]
        if u then
            local plate,class=WorldPlate(u.unit,guids[i],removed)
            if plate then found[i]={token=u.unit,plate=plate,class=class} end
        end
    end
    if not found[1] or not found[2] then
        local plates=Read(C_NamePlate and C_NamePlate.GetNamePlates)
        local n=Safety.Length(plates,100)
        if n then
            for index=1,n do
                local ok,token=pcall(function()return plates[index].namePlateUnitToken end)
                token=ok and Safety.Plain(token,nil,"string")
                if token and token~=removed then
                    for i=1,2 do
                        if not found[i] then
                            local plate,class=WorldPlate(token,guids[i],removed)
                            if plate then found[i]={token=token,plate=plate,class=class} end
                        end
                    end
                end
                if found[1] and found[2] then break end
            end
        end
    end
    for i=1,2 do
        local p=found[i]
        if p then AttachWorldMarker(i,p.token,guids[i],p.plate,p.class) else ClearWorldMarker(i) end
    end
end
local function Paint(m)
    fields.title:SetText((m.owner=="showdown" or m.owner=="spectator") and Tr(m.title) or m.title)
    local round=m.round and m.round:match("^Round of (%d+)$")
    fields.format:SetText(m.scope=="OBSERVED" and Tr("Local observation") or m.owner=="showdown" and Fmt("BEST OF %d",m.bestOf) or Fmt("%s  -  Best of %d",round and Fmt("Round of %d",tonumber(round)) or Tr(m.round or ""),m.bestOf))
    fields.left.name:SetText(m.leftCaption and Tr(m.left) or m.left);fields.right.name:SetText(m.rightCaption and Tr(m.right) or m.right)
    local worldPair=WorldPair(m)
    fields.left.name:SetTextColor(unpack(worldPair and worldColors[1] or C.pale))
    fields.right.name:SetTextColor(unpack(worldPair and worldColors[2] or C.pale))
    fields.score:SetText((m.waiting or m.scoreUnknown) and "—" or tostring(m.score));fields.opponentScore:SetText((m.waiting or m.scoreUnknown) and "—" or tostring(m.opponentScore))
    fields.game:SetText(m.elapsed and (m.scope=="OBSERVED" and Fmt("Watching for %s",string.format("%02d:%02d",math.floor(m.elapsed/60),m.elapsed%60)) or string.format("%02d:%02d",math.floor(m.elapsed/60),m.elapsed%60)) or m.bestOf==1 and "" or (m.owner=="showdown" and Fmt("Round %d of %d",m.game,m.bestOf) or Fmt("Game %d",m.game)))
    if m.waiting then fields.game:SetText("")end
    local reconnect=m.status and m.status:match("^Reconnecting (%d%d:%d%d)$")
    fields.status:SetText(m.confirmedWinner and Fmt(m.forfeit and "%s wins by forfeit" or "%s wins",m.confirmedWinner) or reconnect and Fmt("Reconnecting %s",reconnect) or Tr(m.status))
    fields.test:SetText(Tr(m.owner=="spectator" and (m.scope=="SIMULATED" and "SIMULATED" or "MANUAL") or m.scope=="PUBLIC_SPECTATOR" and "ORGANIZER REPORTED" or m.scope=="TOURNAMENT" and "TOURNAMENT" or m.scope=="SHOWDOWN" and "SHOWDOWN · UNRANKED" or m.owner=="showdown" and "SHOWDOWN PREVIEW" or m.scope=="PRIVATE_TEST" and "PRIVATE TEST" or "LOCAL TEST"))
    -- Class icons are illustrative only in local simulation; private test
    -- snapshots use an unknown portrait until observed class data exists.
    local classes={"WARRIOR","MAGE","ROGUE","PRIEST","DRUID","SHAMAN","WARLOCK","HUNTER","PALADIN"}
    local units={}
    if ObservedScope(m) and not m.confirmedWinner then units[1]=ObservedUnit(m.leftGuid,m.owner=="showdown",m.spectating);units[2]=ObservedUnit(m.rightGuid,m.owner=="showdown",m.spectating) end
    observedUnits=units
    local function Icon(side,name,unit,sampleClass)
        if m.spectating and unit and type(SetPortraitTexture)=="function" then
            if pcall(SetPortraitTexture,side.icon,unit.unit) then return end
        end
        local seed=0;for i=1,#name do seed=seed+name:byte(i) end
        local path=ObservedScope(m) and (unit and unit.class and "Interface\\Icons\\ClassIcon_"..unit.class or "Interface\\Icons\\INV_Misc_QuestionMark") or "Interface\\Icons\\ClassIcon_"..(sampleClass or classes[seed%#classes+1])
        if not SetPortraitToTexture or not pcall(SetPortraitToTexture,side.icon,path) then side.icon:SetTexture(path) end
    end
    Icon(fields.left,m.left,units[1],m.leftClass);Icon(fields.right,m.right,units[2],m.rightClass)
    for i,side in ipairs({fields.left,fields.right}) do
        local hp=i==1 and m.hpA or m.hpB
        if ObservedScope(m) and units[i] and ns.DuelHUD and ns.DuelHUD.PaintObservedHealth then
            ns.DuelHUD.PaintObservedHealth(side.hp,side.health,units[i].unit)
        elseif hp~=nil then
            side.hp:SetMinMaxValues(0,100);side.hp:SetValue(hp);side.hp:Show();side.health:SetText(Fmt("%d%% (test)",hp))
        else
            side.hp:SetValue(0);side.hp:Hide();side.health:SetText(Tr("Health unavailable"))
        end
        PaintObserver(side,i,m,units[i] and units[i].unit)
    end
    fields.sim:SetShown(not editing and m.canPlay==true and not m.broadcast)
    fields.sim:SetEnabled(not m.demo and not m.offline)
end
local function SafeIdle()
    local ok,v=pcall(InCombatLockdown)
    if not ok then return false end
    if type(issecretvalue)=="function" then
        local safe,secret=pcall(issecretvalue,v)
        if not safe or secret then return false end
    end
    if v~=false then return false end
    local d=ns.DuelDetection.GetSnapshot()
    return d and d.state=="idle" and not d.active and not d.challenge
end
-- Private development view state: no registration, persistence, peer traffic
-- or simulated detector events. Manual selection is NOT tournament proof.
function B.CancelLocalSpectator()
    if not localSpectator then return false end
    localSpectator=nil
    if fixtureTimer then fixtureTimer:Cancel();fixtureTimer=nil end
    return true
end
-- Pure visual tests do not depend on the normal widget preference or
-- on knowing whether outdoor duels are allowed in the current zone.
local function LocalSpectatorBlock(mode)
    if not ns.Client.IsSupported() then return "Unsupported client." end
    if editing or ns.EditMode and ns.EditMode.IsActive() then return "Finish editing your layout first." end
    if not SafeIdle() then return "Duel detector is not idle. Finish any duel or challenge first." end
    if ns.TournamentSession and ns.TournamentSession.IsActive() then return "Close your active tournament session before testing." end
    if ns.TournamentRegistration.PreviewHasBracket() then return "Close the tournament rehearsal first." end
    if ns.ShowdownUI and ns.ShowdownUI.IsActive() then return "Close the Showdown preview first." end
    if ns.SpectatorBroadcast and ns.SpectatorBroadcast.IsLive() then return "Leave War Games spectating first." end
    if mode=="watch" then
        if ns.Settings.Get("duelHUDEnabled")~=true then return "Enable the Duel Widget before watching live." end
        if Read(IsInInstance)~=false then return "Live observation requires an outdoor zone." end
    end
end
function B.StartLocalSpectator(mode)
    if mode~="test" and mode~="watch" then return false,"Preview unavailable" end
    if ns.TournamentSpectator and ns.TournamentSpectator.IsWatching() then return false,"Stop watching the tournament first." end
    local why=LocalSpectatorBlock(mode)
    if why then return false,why end
    local now=Read(GetTime)
    if type(now)~="number" or not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Preview unavailable" end
    local state={mode=mode,started=now}
    if mode=="watch" then
        local a,b=ns.Group.ReadCompetitiveIdentity("target"),ns.Group.ReadCompetitiveIdentity("focus")
        local me=ns.Group.ReadPlayerIdentity("player")
        if not a or not b or not me or not me.guid or a.guid==b.guid or a.guid==me.guid or b.guid==me.guid then
            return false,"Target one duelist and focus the other."
        end
        state.a,state.b=a,b
    elseif mode~="test" then return false,"Preview unavailable" end
    B.CancelLocalSpectator()
    localSpectator=state
    ns.DuelHUD.Refresh()
    if localSpectator~=state or not ns.DuelHUD.IsTournamentHUDActive() or not root or not root:IsShown() then
        B.CancelLocalSpectator();return false,"Spectator display could not open."
    end
    return true
end
function B.GetLocalSpectatorModel()
    local s=localSpectator
    if not s then return nil end
    if LocalSpectatorBlock(s.mode) then B.CancelLocalSpectator();return nil end
    local now=Read(GetTime)
    if type(now)~="number" or now<s.started then B.CancelLocalSpectator();return nil end
    local elapsed=math.floor(now-s.started)
    if s.mode=="watch" then
        return {owner="spectator",scope="OBSERVED",spectating=true,broadcast=true,key="local-spectator",
            title="Tournament spectator",round="Local observation",bestOf=1,game=1,scoreUnknown=true,
            left=s.a.fullName,right=s.b.fullName,leftGuid=s.a.guid,rightGuid=s.b.guid,
            elapsed=elapsed,status="Manual selection",canPlay=false}
    end
    -- Two deterministic sample rounds. Values and scores are wholly simulated.
    local round=elapsed>=28 and 2 or 1
    local t=math.min(24,elapsed-(round-1)*28)
    local ending=t>=24
    local winner=round==1 and 1 or 2
    local hpA=math.max(winner==1 and 28 or 0,100-math.floor(t*(winner==1 and 3 or 100/24)))
    local hpB=math.max(winner==2 and 28 or 0,100-math.floor(t*(winner==2 and 3 or 100/24)))
    local castSide=not ending and t%5<3 and (math.floor(t/5)%2+1) or nil
    return {owner="spectator",scope="SIMULATED",spectating=true,broadcast=true,key="solo-spectator",
        title="Iron Ring Cup",round="Semifinal",bestOf=3,game=round,
        left="Thornblade",right="Frostweaver",leftClass="WARRIOR",rightClass="MAGE",
        score=(round==2 or ending) and 1 or 0,opponentScore=round==2 and ending and 1 or 0,
        elapsed=t,status=ending and (winner==1 and "Thornblade wins" or "Frostweaver wins") or t<3 and "Get ready" or "Simulated fight",
        hpA=hpA,hpB=hpB,powerA=20+(t*13)%81,powerB=100-(t*7)%81,
        castSide=castSide,castName=castSide==1 and "Slam" or "Frostbolt",castProgress=(t%5)*33,
        complete=elapsed>=52,canPlay=false}
end
-- The existing countdown timer owns completion; no second timer or
-- fabricated detector events. Revalidate the assignment before scoring.
local function StopFixtureTimer()
    if fixtureTimer then fixtureTimer:Cancel();fixtureTimer=nil end
end
local function PresentResult(result)
    if result and ns.DuelResult then ns.DuelResult.ShowTournamentPreview(result) end
end
local function RefreshFixtureTimer(m)
    if m and m.owner=="spectator" and not editing then
        if m.complete then StopFixtureTimer();return end
        if fixtureTimer or not C_Timer or type(C_Timer.NewTimer)~="function" then return end
        local owner=localSpectator
        local armed
        armed=C_Timer.NewTimer(1,function()
            if fixtureTimer~=armed then return end
            fixtureTimer=nil
            if owner~=localSpectator then return end
            local nextModel=B.GetLocalSpectatorModel()
            if not nextModel or not ns.DuelHUD.IsTournamentHUDActive() then
                ns.DuelHUD.Refresh();return
            end
            if nextModel.scope=="OBSERVED" then
                -- The clock is the only periodic update; identity and unit
                -- data are updated by the existing HUD event owner.
                fields.game:SetText(Fmt("Watching for %s",string.format("%02d:%02d",math.floor(nextModel.elapsed/60),nextModel.elapsed%60)))
                RefreshFixtureTimer(nextModel)
            else B.Show(nextModel) end
        end)
        fixtureTimer=armed;return
    end
    if not m or not (m.demo or m.offline) or editing then StopFixtureTimer();return end
    if fixtureTimer or not C_Timer or type(C_Timer.NewTimer)~="function" then return end
    local action=m.demo and "tick-demo" or "tick-grace"
    fixtureTimer=C_Timer.NewTimer(1,function()
        fixtureTimer=nil
        if not ns.DuelHUD.IsTournamentHUDActive() or not SafeIdle() then
            ns.TournamentRegistration.CancelBroadcastFixture();ns.DuelHUD.Refresh();return
        end
        local ok,why,result,notice=ns.TournamentRegistration.PreviewAction(action)
        if (result or notice or not ok) and ns.TournamentUI.RefreshActive then ns.TournamentUI.RefreshActive() end
        if notice and ns.Notifications and ns.Notifications.OnTournamentGrace then ns.Notifications.OnTournamentGrace(notice) end
        if ok then PresentResult(result) else
            ns.TournamentRegistration.CancelBroadcastFixture();ns.DuelHUD.Refresh()
        end
    end)
end
function B.GetDiagnosticResources() return {subscriptions=0,timers=fixtureTimer and 1 or 0} end
function B.RequestGame()
    if editing or not ns.DuelHUD.IsTournamentHUDActive() or not SafeIdle() then return false,"No assigned test match." end
    if not C_Timer or type(C_Timer.NewTimer)~="function" then return false,"Test clock unavailable." end
    local R=ns.TournamentRegistration
    local m=B.Project(R.PreviewSnapshot())
    if not m or not m.canPlay or m.demo or m.offline then return false,"No ready test match." end
    local function Finish()
        local current=B.Project(R.PreviewSnapshot())
        if not ns.DuelHUD.IsTournamentHUDActive() or not current or not current.canPlay or current.key~=m.key or current.game~=m.game or not SafeIdle() then return false,"Test match changed." end
        local ok,why=R.PreviewAction("start-demo")
        if ns.TournamentUI.RefreshActive then ns.TournamentUI.RefreshActive() end
        return ok,why
    end
    if ns.DuelCountdown.IsTournamentPreviewRunning() then return false,"Countdown already running." end
    if ns.DuelResult then ns.DuelResult.ClearTournamentPreview() end
    if not Settings.Get("duelCountdownVisual") then return Finish() end
    return ns.DuelCountdown.PreviewTournament(Finish,m.round=="Final")
end
local shownModel
function B.RefreshObservedHealth(unit,removed,event,spellID)
    local m=shownModel
    if not root or not root:IsShown() or not m or not ObservedScope(m) or editing or m.confirmedWinner then return end
    local guids={m.leftGuid,m.rightGuid}
    for i,side in ipairs({fields.left,fields.right}) do
        local previous=observedUnits[i]
        if not unit or previous and previous.unit==unit then
            local u
            if unit and m.spectating then
                -- Frequent health/cast events only validate the cached token.
                u=Identity(unit,guids[i],removed)
            else u=ObservedUnit(guids[i],m.owner=="showdown",m.spectating,removed) end
            observedUnits[i]=u
            if event and not u and worldMarkers[i] and worldMarkers[i].boundToken==unit then ClearWorldMarker(i) end
            if not event or event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" or not u then
                ns.DuelHUD.PaintObservedHealth(side.hp,side.health,u and u.unit)
            end
            if m.spectating then
                if side.observerToken~=(u and u.unit) or not u then ClearRecent(side) end
                side.observerToken=u and u.unit
                if not event or not u then
                    local painted=u and type(SetPortraitTexture)=="function" and pcall(SetPortraitTexture,side.icon,u.unit)
                    if not painted then side.icon:SetTexture(u and u.class and "Interface\\Icons\\ClassIcon_"..u.class or "Interface\\Icons\\INV_Misc_QuestionMark") end
                end
                if side.power and (not event or not u or event:find("POWER",1,true)) then PaintPower(side,u and u.unit) end
                if side.cast and (not event or not u or event:find("SPELLCAST",1,true)) then PaintCast(side,u and u.unit) end
                if side.shield and (not event or not u or event=="UNIT_ABSORB_AMOUNT_CHANGED" or event=="UNIT_MAXHEALTH") then PaintShield(side,u and u.unit) end
                if side.effects and (not event or not u or event=="UNIT_AURA") then PaintEffects(side,u and u.unit) end
                if u and side.recent and event=="UNIT_SPELLCAST_SUCCEEDED" then AddRecent(side,spellID) end
            end
        end
    end
    if not event then RefreshWorldMarkers(m,removed) end
end
function B.Frame() return root end
function B.Show(m)
    Build()
    if shownModel and shownModel.key~=m.key then StopFixtureTimer() end
    if shownModel and (shownModel.key~=m.key or shownModel.game~=m.game) and fields then
        ClearRecent(fields.left);ClearRecent(fields.right)
    end
    shownModel=m
    if not editing then Layout();Paint(m);RefreshFixtureTimer(m) end
    root:Show()
    RefreshWorldMarkers(m)
    return root
end
-- Reuse the actual scoreboard frame and skin, but never activate its
-- tournament observer, fixture timer, bracket controls or scoring.
function B.ShowShowdownPreview(best,score,other,round,status)
    if editing or shownModel and (shownModel.owner~="showdown" or shownModel.scope~="SIMULATED") or not SafeIdle() then return false end
    if best~=3 and best~=5 then return false end
    return B.Show({scope="SIMULATED",owner="showdown",title="SHOWDOWN",round="Round "..round,
        bestOf=best,game=round,left="Test Priest",right="Gåsens",score=score,opponentScore=other,
        status=status,hpA=100,hpB=100,canPlay=false})
end
function B.ShowShowdownLive(s,status)
    if editing or shownModel and shownModel.owner~="showdown" or not s or s.scope~="SHOWDOWN" or
        not s.me or not s.peer or not s.id or (s.bestOf~=3 and s.bestOf~=5) then return false end
    return B.Show({scope="SHOWDOWN",owner="showdown",title="SHOWDOWN",round="Round "..s.round,
        bestOf=s.bestOf,game=s.round,left=s.me.name or "You",right=s.peer.name or "Opponent",leftCaption=not s.me.name,rightCaption=not s.peer.name,
        leftGuid=s.me.guid,rightGuid=s.peer.guid,score=s.score,opponentScore=s.opponentScore,
        status=status,canPlay=false})
end
function B.HideShowdownLive()
    if shownModel and shownModel.owner=="showdown" and shownModel.scope=="SHOWDOWN" then
        shownModel=nil;observedUnits={};if root and not editing then root:Hide()end
        StopFixtureTimer()
    end
end
function B.HideShowdownPreview()
    if shownModel and shownModel.owner=="showdown" and shownModel.scope=="SIMULATED" then
        shownModel=nil;observedUnits={};if root and not editing then root:Hide()end
        StopFixtureTimer()
    end
end
function B.Hide()
    ClearWorldMarkers()
    B.CancelLocalSpectator()
    shownModel=nil;observedUnits={}
    if fields then HideStrips(fields.left);HideStrips(fields.right) end
    if root and not editing then root:Hide() end
    StopFixtureTimer()
    if ns.TournamentRegistration then ns.TournamentRegistration.CancelBroadcastFixture() end
    if ns.DuelCountdown then ns.DuelCountdown.CancelTournamentPreview() end
end
function B.Relayout()
    if root and root:IsShown() then Layout() end
end
function B.IsEditing() return editing==true end
function B.LayoutSize() return W,H end
function B.SetLayoutDraft(x,y,scale)
    ClearWorldMarkers()
    B.CancelLocalSpectator()
    if not editing then
        StopFixtureTimer()
        ns.TournamentRegistration.CancelBroadcastFixture()
        ns.DuelCountdown.CancelTournamentPreview()
    end
    editing=true;draft={x,y,scale};Layout()
end
function B.ShowLayoutSample()
    if not editing then return false end
    Build();Layout()
    Paint({title="Iron Ring Cup",round="Semifinal",bestOf=3,game=2,left="Test player",right="Ashwarden",score=1,opponentScore=0,status="Match ready"})
    -- Explicit editor-only sample values, never copied to the actual HUD.
    for _,side in ipairs({fields.left,fields.right}) do side.hp:SetMinMaxValues(0,100);side.hp:SetValue(100);side.hp:Show();side.health:SetText("100%") end
    root:Show();return true
end
function B.EndLayoutDraft()
    editing=nil;draft=nil
    if root then root:Hide() end
    if ns.DuelHUD then ns.DuelHUD.Refresh() end
end
function B.RunSelfTest(emit)
    emit=type(emit)=="function" and emit or function()end
    local pass,fail=0,0
    local function Case(name,fn)
        local ok,err=pcall(fn);if ok then pass=pass+1 else fail=fail+1 end
        emit("DR | SIMULATED | "..(ok and "PASS " or "FAIL ")..name..(ok and "" or ": "..tostring(err)))
    end
    local function Fixture()
        return {scope="SIMULATED",role="player",state="competing",event={id="test",draft={name="Test Cup"}},
            member={name="You",guid="A"},names={A="You",B="Other",C="Third",D="Fourth"},
            bracket={state="running",bestOf=3,rounds={{},{ {id="m1",round=2,state="ready",a="B",b="A",wins={0,1}} },{}}},
            match={id="m1"},selected="m1",readyCount=1}
    end
    Case("persistent competitor, organizer and spectator projection",function()
        local p=Fixture();assert(B.Project(p).own)
        p.role="host";p.match=nil;assert(B.Project(p).viewer=="host")
        p.role="spectator";p.broadcast=true;assert(B.Project(p).broadcast)
        p.role="player";p.broadcast=false;p.state="eliminated";assert(B.Project(p).status=="Eliminated - watching")
        p.bracket.state="completed";assert(not B.Project(p))
        p=Fixture();p.scope="LOCAL";assert(not B.Project(p))
    end)
    Case("series score, game, round and viewing priority",function()
        local p=Fixture();local m=B.Project(p)
        assert(m.game==2 and m.round=="Semifinal" and m.score==1 and m.opponentScore==0 and m.left=="You")
        p.broadcast=true;m=B.Project(p);assert(m.left=="Other" and m.score==0)
        p.bracket.rounds={{ {id="m1",round=1,state="ready",a="A",b="B",wins={0,0}} }}
        p.bracket.bestOf=1;m=B.Project(p);assert(m.game==1 and m.round=="Final" and m.bestOf==1)
        p.selected=nil;p.match=nil;m=B.Project(p);assert(m and not m.canPlay)
    end)
    return pass,fail
end
if ns.Diagnostics then
    ns.Diagnostics.Register("Tournament combat information / capability inventory","deep",function()
        local available={}
        for _,name in ipairs({"UnitGUID","UnitHealth","UnitHealthMax","UnitHealthPercent","UnitIsConnected"}) do
            available[#available+1]=name..": "..(type(_G[name])=="function" and "present" or "unavailable")
        end
        return "SKIP",table.concat(available,"\n").."\nNo verified remote combat observation or transport. Local test samples only."
    end)
    ns.Diagnostics.Register("Tournament scoreboard / isolated projection QA","deep",function()
        local log={};local p,f=B.RunSelfTest(function(line)log[#log+1]=line end)
        return f==0 and p==2 and "PASS" or "FAIL",string.format("%d passed / %d failed (SIMULATED)\n",p,f)..table.concat(log,"\n")
    end)
end
