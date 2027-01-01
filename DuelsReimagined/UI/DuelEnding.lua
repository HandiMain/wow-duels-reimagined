local _,ns=...
-- One presentation, owned and timed by DuelResult. No independent listener,
-- challenge mode, rating calculation, saved progress or background ticker.
local E={}
ns.DuelEnding=E
local S=ns.Style
local media="Interface\\AddOns\\DuelsReimagined\\Media\\"
local min,max,floor=math.min,math.max,math.floor
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local function F(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local function safe(fn,...)
    if type(fn)~="function" then return end
    local ok,v=pcall(fn,...)
    if ok and (not issecretvalue or not issecretvalue(v)) then return v end
end
local function free()
    return safe(InCombatLockdown)==false and not (ns.EditMode and ns.EditMode.IsActive())
end
local latest,celebrated,recordKey,cycle,prior
local rounds={}
function E.Celebrated(id,key)
    return id~=nil and id==celebrated and key==recordKey
end
-- Use the same memoized progress read as the widget. The detector and the
-- history owner may finish in either order. Wait for this cycle's mode,
-- then accept only one completed duel since its opening snapshot.
function E.Begin(a)
    if cycle==a.id then return end
    cycle,prior=a.id,nil
    if a.duelMode=="tournament" or a.duelMode=="showdown" or not ns.Settings.Get("duelResultVisual") then return end
    local l=ns.CompetitiveLifecycle
    prior=l and safe(l.ReadDuelProgression)
end
local function progress(d)
    local l=ns.CompetitiveLifecycle
    if d.readProgress or not l or cycle~=d.auditCycle or not safe(l.GetRematchMode,cycle) then return end
    d.readProgress=true
    local updated=prior and safe(l.ReadDuelProgression)
    if prior and updated and type(prior.totalXP)=="number" and type(updated.totalXP)=="number"
        and type(prior.completed)=="number" and updated.completed==prior.completed+1 then
        local delta=updated.totalXP-prior.totalXP
        if delta>0 then d.xp=delta end
        local snap=safe(ns.DuelDetection.GetSnapshot)
        if snap and snap.last and snap.last.id==d.auditCycle then
            d.historyID=safe(l.ReviewHistoryIdentity,snap.last)
        end
    end
end
-- Reuse the notification owner's validated before/after pair. Keep only the
-- winning headline, never an entire profile or list of matches.
function E.Highlight(before,after)
    local r=after.row
    local v={id=r.id,outcome=r.outcome}
    latest=v
    local a,b=before.values,after.values
    local rival=after.rival
    if r.outcome=="won" and a.fastest and b.fastest and b.fastest<a.fastest
        and ns.PersonalRecords.Format("fastest",a.fastest)~=ns.PersonalRecords.Format("fastest",b.fastest) then
        v.story,v.key="Shortest Victory","fastest"
    elseif r.outcome=="won" and after.streak and after.streak>=3 and
        (ns.Settings.Get("recordFrequency")=="all" or after.streak%5==0) then
        v.story,v.n,v.key="%d wins in a row",after.streak,"streak"
    elseif r.outcome=="won" and before.streak and before.streak<=-3 then
        v.story="Back on track"
    elseif rival and rival.wins and rival.wins>0 and rival.wins==rival.losses then
        v.story,v.n="Rivalry tied · %d–%d",rival.wins
    end
end

function E.Round(r,duration)
    if not duration or not r.showdownSession or not r.showdownRound or not r.opponent or not r.opponent.guid then return end
    if #rounds>=5 then table.remove(rounds,1) end
    rounds[#rounds+1]={session=r.showdownSession,round=r.showdownRound,guid=r.opponent.guid,outcome=r.outcome,duration=duration}
end
-- No time is inferred for an unobserved countdown. Round wins and links
-- come exclusively from the finished, mutually confirmed series.
function E.Series(s)
    local list,wins,losses={},0,0
    local target=(s.bestOf+1)/2
    for i,r in ipairs(s.rounds) do
        if wins>=target or losses>=target then return end
        local won=r.outcome=="won"
        if won then wins=wins+1 else losses=losses+1 end
        local row={won=won,wins=wins,losses=losses,id=r.historyID}
        for _,saved in ipairs(rounds) do
            if saved.session==s.id and saved.round==i and saved.guid==s.peer.guid and saved.outcome==r.outcome then
                row.duration=saved.duration
            end
        end
        list[i]=row
    end
    if wins~=s.score or losses~=s.opponentScore then return end
    local title
    if wins==target then
        if losses==0 then title="Clean Sweep"
        elseif list[target-1].losses==target-1 then title="The Comeback" end
    end
    return list,title
end
local function at(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOP",parent,"TOP",x,-y);f:SetSize(w,h)
end
local function label(parent,x,y,w,h,size,color)
    local f=S.Text(parent,"",size,color or S.color.pale)
    at(f,parent,x,y,w,h);f:SetJustifyH("CENTER");f:SetWordWrap(false)
    if S.ConstrainText then S.ConstrainText(f,w,h,10) end
    return f
end
local function action(parent,name,fn)
    local b=S.Action(parent,L(name),"footer",{plate="studioControl",text=S.color.pale,fontSize=13,tooltip=false})
    b:SetScript("OnClick",fn);b:Hide()
    return b
end
local function light(parent,name)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetTexture(media.."Skin\\RankReveal\\"..name..".png")
    t:SetBlendMode("ADD");t:SetAlpha(0)
    return t
end
local function ornament(parent,layer,x,y,w,h)
    local t=parent:CreateTexture(nil,layer)
    t:SetTexture(media.."Skin\\DuelEnding.png")
    t:SetTexCoord(x/512,(x+w)/512,y/512,(y+h)/512)
    return t
end
local function portrait(parent,x,blue)
    local f=CreateFrame("Frame",nil,parent)
    at(f,parent,x,90,156,135);f:EnableMouse(false)
    local halo=light(f,"Bloom");at(halo,f,0,-44,172,157)
    local color=blue and {.44,.85,1} or {1,.71,.39}
    local icon=f:CreateTexture(nil,"ARTWORK");at(icon,f,0,10,69,69)
    local ring=ornament(f,"OVERLAY",0,0,256,256);at(ring,f,0,1,87,87)
    local crown=ornament(f,"OVERLAY",256,0,256,160)
    local title=label(f,0,84,150,27,21,color)
    local className=label(f,0,111,145,19,13)
    if type(f.CreateMaskTexture)=="function" and type(icon.AddMaskTexture)=="function" then
        local mask=f:CreateMaskTexture()
        if mask then
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask");mask:SetAllPoints(icon)
            icon:AddMaskTexture(mask)
        end
    end
    local function fill(name,class,series)
        at(f,parent,series and (blue and -310 or 310) or x,90,156,135)
        title:SetText(name)
        if class and type(class)=="string" and class:match("^[A-Z]+$") and ns.ClassMatchupsUI then
            ns.ClassMatchupsUI.PaintClassIcon(icon,class)
            className:SetText(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or "")
        else
            icon:SetTexture(media.."Skin\\DuelResultStatIcons.tga")
            icon:SetTexCoord(blue and 0 or .5,blue and .5 or 1,0,.5);className:SetText("")
        end
    end
    local function award(winner,fraction)
        crown:SetShown(winner)
        if winner then
            local t=min(1,max(0,(fraction-.12)*2))
            crown:SetAlpha(t)
            at(crown,f,0,-17-16*(1-t)^3,46,29)
            halo:SetVertexColor(1,.58,.12);halo:SetAlpha(.42+.47*t)
            ring:SetVertexColor(1,1,1)
        else
            halo:SetVertexColor(unpack(color));halo:SetAlpha(.21)
            ring:SetVertexColor(.8,.8,.8)
        end
    end
    return {fill=fill,award=award}
end

-- Same art and bounded burst for Studio and the live banner.
function E.Decorate(p)
    local shade=ornament(p.scene,"BACKGROUND",0,352,512,160)
    at(shade,p.scene,0,-70,884,468)
    local rule=ornament(p.scene,"BORDER",0,322,512,24)
    at(rule,p.scene,0,121,462,24)
    local layer=CreateFrame("Frame",nil,p.scene);layer:SetAllPoints(p.scene);layer:EnableMouse(false)
    local bloom=light(layer,"Bloom");at(bloom,layer,0,-4,345,210)
    local shine=light(layer,"Glint");at(shine,layer,0,18,635,96)
    local sparks={}
    for i=1,24 do sparks[i]=light(layer,"Bloom") end
    local crest=p.card:CreateTexture(nil,"ARTWORK")
    local half=p.card:CreateTexture(nil,"ARTWORK")
    local function prepare(win)
        rule:Show()
        p.crest:Hide()
        half:SetShown(not win)
        if win then
            crest:SetTexture(media.."Artwork\\Landing\\LandingArenaCrest.png")
            crest:SetTexCoord(0,1,0,1);crest:SetRotation(0)
        else
            for i,t in ipairs({crest,half}) do
                t:SetTexture(media.."Artwork\\Ranks\\Unranked.png")
                t:SetTexCoord(i==1 and .1 or .5,i==1 and .5 or .9,0,.73)
            end
        end
        bloom:SetVertexColor(1,win and .61 or .17,.09)
        shine:SetVertexColor(1,.77,.39)
        for i,t in ipairs(sparks) do t:SetVertexColor(1,win and .64+i%4*.09 or .28,.13) end
    end
    local function paint(win,f)
        local a=math.sin(math.pi*f)
        if win then
            local w=72+32*(1-f)^4
            at(crest,p.card,0,4,w,w*.75)
        else
            local split=f*1.5
            at(crest,p.card,-13-split,5,27,49);at(half,p.card,13+split,5+f*2,27,49)
            crest:SetRotation(.09*f);half:SetRotation(-.09*f)
        end
        bloom:SetAlpha(.17+a*(win and .54 or .23));shine:SetAlpha(win and a*(1-f) or 0)
        for i,t in ipairs(sparks) do
            local k=i*.618034*math.pi*2
            local u=(i*17%29)/29
            local x=(1-(1-f)^3)*(96+235*u)
            if win then
                at(t,layer,math.cos(k)*x,54+math.sin(k)*x*.19+f*f*62,5+u*7,4+u*4)
            else
                at(t,layer,math.cos(k)*(39+f*120),40+f*(46+u*113),4,7)
            end
            t:SetAlpha(a*(1-f)*1.1)
        end
    end
    local lastFraction
    return function(win,f,enabled)
        shade:SetShown(enabled);p.background:SetShown(not enabled)
        if not enabled then
            rule:Hide()
            layer:Hide();crest:Hide();half:Hide();p.crest:Show();p.endingWin=nil;return
        end
        f=ns.Settings.Get("reduceMotion") and 1 or f
        if p.endingWin==win and lastFraction==f then return end
        lastFraction=f
        layer:Show();crest:Show()
        if p.endingWin~=win then prepare(win);p.endingWin=win end
        paint(win,f)
    end
end

local function eligible(d)
    if not d or d.series or not d.live or d.exiting or not free() or not ns.Showdown or not d.guid then return end
    local snap=safe(ns.DuelDetection.GetSnapshot)
    if not snap or not snap.last or snap.last.id~=d.auditCycle then return end
    local result=safe(ns.Showdown.GetRematchState,snap)
    if result and result.guid==d.guid and result.canRematch then return result end
end
local function identity()
    return ns.Group and safe(ns.Group.ReadCompetitiveIdentity,"player")
end
local function opponentClass(d)
    if d.class then return d.class end
    if not d.guid or not ns.Group then return end
    local target=safe(ns.Group.ReadCompetitiveIdentity,"target")
    if target and target.guid==d.guid then return target.class end
    if GetPlayerInfoByGUID then
        local ok,_,class=pcall(GetPlayerInfoByGUID,d.guid)
        if ok and (not issecretvalue or not issecretvalue(class)) then return class end
    end
end
local function reviewKey(d)
    if not d or not d.live or d.exiting or not free() or not ns.CombatReviewPage then return end
    local id=d.selected and d.rounds[d.selected].id or d.historyID
    local me=id and identity()
    if not me or not me.guid then return end
    local client=ns.Client.Kind()
    if safe(ns.Settings.FindAcademyReviewForHistory,id,me.guid,client) then return id,me.guid,client end
end
function E.Attach(p,close)
    local layer=CreateFrame("Frame",nil,p.card);layer:SetAllPoints(p.card);layer:EnableMouse(false)
    local left,right=portrait(layer,-211,true),portrait(layer,211,false)
    local mode=label(layer,-110,16,146,22,12)
    local clock=label(layer,75,16,69,22,13)
    local classic=p.rank.label
    local rating=label(layer,0,149,264,39,28)
    local xp=label(layer,0,188,253,25,16,{1,.84,.42})
    local strip=ornament(p.strip,"BACKGROUND",0,256,512,64)
    at(strip,p.strip,0,-2,622,64)
    local highlight=label(layer,0,53,325,20,14)
    local track=layer:CreateTexture(nil,"BACKGROUND")
    track:SetColorTexture(.82,.64,.34,.82)
    local d,review,rematch,refresh
    local buttons={}
    local function selectRound(i,manual)
        if not d or not d.rounds or not d.rounds[i] or d.exiting then return end
        if manual then d.picked=true end
        local r=d.rounds[i]
        d.selected=i
        local last=i==#d.rounds
        if manual then
            left.award(last and d.win,1);right.award(last and not d.win,1)
        end
        p.seriesScore:SetText("|cff8ee4ff"..r.wins.."|r  –  |cffffb573"..r.losses.."|r")
        p.heading:SetText(last and d.title and L(d.title) or d.heading)
        p.subtitle:SetText(last and d.finale or F("Round %d • %s",i,L(r.won and "Win" or "Loss")))
        for j,b in ipairs(buttons) do
            b:SetAlpha(j==i and 1 or j<i and .82 or .4)
            b.focus:SetAlpha(j==i and .7 or 0)
        end
        if manual or last then refresh() else review:Hide() end
    end
    review=action(layer,"Combat Review",function()
        local id,owner,client=reviewKey(d)
        if not id then refresh();return end
        close()
        if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
        if ns.Window.frame:IsShown() then ns.CombatReviewPage.OpenHistoryReview(id,owner,client) end
    end)
    rematch=action(layer,"Rematch",function()
        local state=eligible(d)
        if not state or state.ranked~=d.offer then refresh();return end
        local old=d
        local ok,why=ns.DuelHUD.RequestRematch(state.guid)
        if d==old then
            if ok then close()
            elseif ns.Feedback then ns.Feedback.Toast(L(why or "Rematch unavailable"),rematch) end
        end
    end)
    for j=1,5 do
        local i=j
        local b=action(layer,"",function()selectRound(i,true)end)
        b.focus=light(b,"Bloom");b.focus:SetAllPoints(b)
        buttons[j]=b
    end
    local function story()
        if not d or d.series or not d.live then return end
        progress(d)
        if not d.historyID or not latest or latest.id~=d.historyID or latest.outcome~=d.outcome then return end
        local busy=ns.RankReveal and ns.RankReveal.Busy and ns.RankReveal.Busy()
        local text=d.subtitle
        if latest.story and not busy and d.rankState~="pending" and ns.Settings.Get("personalRecordNotifications")
            and ns.Settings.Get("recordFrequency")~="off" then
            text=latest.n and F(latest.story,latest.n,latest.n) or L(latest.story)
            if latest.key and d.revealed then celebrated,recordKey="record:"..latest.id,latest.key end
        end
        if text~=d.subtitle then highlight:SetText(text)
        else highlight:SetText(d.retreat or "") end
    end
    refresh=function()
        if not d then return end
        story()
        if not d.series then
            local l=ns.CompetitiveLifecycle
            local kind=d.preview and (d.mode or "ranked") or l and safe(l.GetRematchMode,d.auditCycle)
            local key=kind=="ranked" and "Ranked duel" or kind=="unranked" and "Unranked duel"
                or kind=="showdown" and "Showdown series"
            mode:SetText(key and (strupper or string.upper)(L(key)) or "")
        end
        local state=eligible(d)
        local can=reviewKey(d)~=nil
        d.offer=state and state.ranked
        review:SetShown(can);rematch:SetShown(state~=nil)
        -- Keep duel buttons in fixed lanes even if the recording arrives late.
        if can then at(review,layer,d.series and 0 or -95,d.series and 313 or 312,182,28) end
        if state then
            at(rematch,layer,95,312,182,28)
            rematch.label:SetText(L(state.ranked and "Rematch Ranked" or "Rematch Unranked"))
        end
        if d.xp and d.settled and d.shownXP~=d.xp then xp:SetText(F("+%d Duel XP",d.xp));d.shownXP=d.xp end
    end
    local function clear()
        layer:UnregisterAllEvents();layer:Hide();d=nil
        p.rank.label=classic
    end
    layer:SetScript("OnEvent",refresh)
    local function start(data)
        clear()
        local tournament=data.privateTournament or data.tournament
        local ordinary=not tournament and not data.series
        p.subtitle:SetShown(not ordinary)
        p.stripSkin:SetShown(not ordinary);strip:SetShown(ordinary)
        at(p.strip,p.card,0,ordinary and 246 or 279,540,60)
        local width=tournament and 600 or 430
        p.subtitle:SetWidth(width)
        local titleWidth=ordinary and 326 or tournament and 590 or 490
        p.heading:SetWidth(titleWidth)
        if S.ConstrainText then
            S.ConstrainText(p.heading,titleWidth,58,18)
            S.ConstrainText(p.subtitle,width,36,10)
            S.ConstrainText(p.detail,tournament and 610 or 263,tournament and 28 or 23,10)
        end
        if tournament then at(p.detail,p.card,0,214,610,28);return end
        d=data;layer:Show()
        if d.live and not d.series then layer:RegisterEvent("PLAYER_TARGET_CHANGED") end
        d.subtitle=p.subtitle:GetText()
        at(p.detail,p.card,0,214,263,23)
        highlight:SetText("");mode:SetText("");clock:SetText("")
        rating:SetShown(ordinary)
        if ordinary then
            -- The same rating owner can still update the label after the reveal.
            rating:SetText(classic:GetText())
            rating:SetTextColor(1,d.win and .86 or .74,d.win and .53 or .66)
            p.rank.label=rating
            p.rank:Hide();p.meta:Hide()
            clock:SetText(d.duration and string.format("%d:%02d",floor(d.duration/60),floor(d.duration%60)) or "—")
            if d.outcome=="fled" or d.outcome=="they_fled" then d.retreat=d.subtitle;highlight:SetText(d.retreat) end
        end
        local me=d.live and identity()
        local sampleName=d.series and "Handi" or L("You")
        local sampleClass=d.series and "PRIEST" or "MAGE"
        left.fill(d.series and (d.preview and sampleName or me and me.name) or L("You"),d.preview and sampleClass or me and me.class,d.series)
        right.fill(d.opponent or L("Opponent"),d.preview and "WARRIOR" or opponentClass(d),d.series)
        left.award(false,0);right.award(false,0)
        xp:SetText("")
        if d.preview and not d.series then d.xp=d.win and 125 or 50 end
        for i,b in ipairs(buttons) do
            local row=d.rounds and d.rounds[i]
            b:SetShown(row~=nil)
            if row then
                at(b,layer,(i-(#d.rounds+1)/2)*112,274,105,31)
                local duration=row.duration and F("%d sec",floor(row.duration)) or ""
                b.label:SetText((row.won and "|cff8ee4ff" or "|cffffb573")..i.." · "..L(row.won and "Win" or "Loss").."|r "..duration)
                if S.ConstrainText then S.ConstrainText(b.label,93,26,10) end
            end
        end
        track:SetShown(d.series==true)
        if d.series then
            at(track,layer,0,289,(#d.rounds-1)*112,2)
            d.heading=p.heading:GetText()
            d.finale=d.title and d.heading or d.subtitle
            selectRound(1,false)
        end
        refresh()
    end
    local function paint(f)
        if not d then return end
        if ns.Settings.Get("reduceMotion") then f=1 end
        if not d.exiting then
            if d.rounds and not d.picked then
                local i=min(#d.rounds,1+floor(f*#d.rounds))
                if i~=d.selected then selectRound(i,false) end
            end
            local progress=min(1,max(0,(f-.15)/.85))
            if d.xp then
                local amount=max(1,floor(d.xp*progress+.5))
                if amount~=d.shownXP then xp:SetText(F("+%d Duel XP",amount));d.shownXP=amount end
            end
            if f==1 then d.settled=true;refresh() end
        end
        local impact=d.series and max(0,(f-.75)*4) or f
        local final=not d.series or d.selected==#d.rounds
        left.award(final and d.win,impact);right.award(final and not d.win,impact)
        p.decorate(d.win,d.exiting and 1 or impact,true)
    end
    return {start=start,paint=paint,clear=clear,refresh=refresh}
end
