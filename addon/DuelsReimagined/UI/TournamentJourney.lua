local _,ns=...
-- Presentation of the authoritative participant snapshot. No new persistence,
-- result ledger, timer, network message or duel controller.
local J={};ns.TournamentJourney=J
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local function F(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
J.Format=F
local function Reconnect(value)
    local timer=value and value:match("^Reconnecting (%d%d:%d%d)$")
    if timer then return F("Reconnecting %s",timer) end
    timer=value and value:match("^Organizer reports reconnecting (%d%d:%d%d)$")
    return timer and F("Organizer reports reconnecting %s",timer) or ns.TournamentPlayer.Caption(value)
end
local function Round(i,n)
    local distance=n-i
    return distance==0 and L("Grand Final") or distance==1 and L("Semifinal") or distance==2 and L("Quarterfinal") or F("Round of %d",2^(distance+1))
end
local function Whole(v)return type(v)=="number" and v>=0 and v<=3 and v%1==0 end
local function Score(r,own)
    if type(r.wins)~="table" or not Whole(r.wins[1]) or not Whole(r.wins[2]) then return end
    local i=r.a==own and 1 or 2
    return r.wins[i],r.wins[3-i]
end
local function ValidParticipant(p)
    return type(p)=="table" and p.role=="player" and type(p.member)=="table"
        and type(p.member.guid)=="string" and type(p.event)=="table" and type(p.event.id)=="string"
        and type(p.event.draft)=="table" and type(p.now)=="number"
end
function J.Eligible(p)
    return ValidParticipant(p) and p.scope=="TOURNAMENT"
end
function J.Project(p)
    if not J.Eligible(p) then return nil end
    local m=ns.TournamentPlayer.Project(p)
    if not m then return nil end
    local b=p.bracket;local rounds=b and b.rounds or {};local n=#rounds
    if n>6 then return nil end
    local own=p.member.guid
    local j={event=p.event.id,name=m.name,member=p.member,opponent=p.opponent,match=p.match,
        state=m.state,status=L(m.status),hint=ns.TournamentPlayer.Caption(m.hint),round=ns.TournamentPlayer.Caption(m.round),format=F("Single elimination · Best of %d",m.bestOf),location=m.location,
        checked=m.checked,nodes={},matches={},won=0,lost=0,duelsWon=0,duelsLost=0,scoreKnown=true,
        timerLabel=L(m.timerLabel),timer=L(m.timer),startAt=p.event.draft.startAt,hasBracket=b~=nil,
        actions=m.actions,finished=b and b.state=="completed" and p.finalized==true or false,
        finalPending=b and b.state=="completed" and p.finalized~=true or false}
    local function Node(title,state,detail)j.nodes[#j.nodes+1]={title=title,state=state,detail=detail}end
    Node(L("Registration"),"done",L("Confirmed"))
    Node(L("Check-In"),m.checked and "done" or not b and "active" or "pending",m.checked and L("Complete") or not b and (j.timer or L("Pending")) or L("Not confirmed"))
    Node(L("Bracket"),b and "done" or m.checked and "active" or "pending",b and L("Drawn") or m.checked and (j.timer or L("Pending")) or L("Pending"))
    local eliminated=false
    local last,current
    for i,round in ipairs(rounds) do
        local ownRow
        for _,r in ipairs(round)do if r.a==own or r.b==own then ownRow=r;break end end
        local title=Round(i,n);local state,detail="pending",L("Locked")
        if ownRow and ownRow.unresolved then
            state="done";detail=L("No winner");last=title
        elseif ownRow and ownRow.state=="done" and ownRow.winner then
            local r=ownRow;local won=r.winner==own
            local a,c=Score(r,own)
            local bye=r.bye==true
            local forfeit=not not r.forfeit
            state=won and "done" or "lost"
            detail=bye and L("Bye · advanced") or forfeit and (won and L("Advanced by forfeit") or L("Forfeit loss"))
                or (a and c and F("%d–%d · %s",a,c,L(won and "Victory" or "Defeat")) or L(won and "Victory" or "Defeat"))
            if not bye then
                local peer=r.a==own and r.b or r.a
                j.matches[#j.matches+1]={id=r.id,round=title,opponent=p.names and p.names[peer] or L("Unknown player"),
                    detail=detail,state=state,score=a and c and a.."–"..c or nil,forfeit=forfeit}
                if not forfeit then
                    if won then j.won=j.won+1 else j.lost=j.lost+1 end
                    if a~=nil and c~=nil then j.duelsWon=j.duelsWon+a;j.duelsLost=j.duelsLost+c else j.scoreKnown=false end
                end
            end
            last=title
            if not won then eliminated=true end
            if j.finalPending and i==n then state="active";detail=L("Result reported") end
        elseif ownRow and p.match and ownRow.id==p.match.id and not eliminated then
            state="active";current=title
            local a,c=Score(ownRow,own)
            detail=a~=nil and c~=nil and F("%d–%d · %s",a,c,L("In progress")) or L("Current match")
            if a~=nil and c~=nil then j.duelsWon=j.duelsWon+a;j.duelsLost=j.duelsLost+c else j.scoreKnown=false end
        elseif ownRow and not eliminated then
            state="active";current=title;detail=L("Awaiting assignment")
        end
        if eliminated and state=="pending" then detail=L("Not reached") end
        Node(title,state,detail)
    end
    j.eliminated=eliminated or p.state=="eliminated"
    j.round=current or last or j.round
    if p.state=="unresolved" then j.status=L("No winner");j.hint=L("Neither player advances. No loss was recorded.")
    elseif j.finalPending then j.status=L("Final result awaiting confirmation");j.hint=L("Wait for the organizer to finalize the result.")
    elseif j.finished then
        j.status=b.champion==own and L("Tournament champion") or L("Tournament complete")
        j.hint=L("View your confirmed tournament result.")
    elseif j.eliminated then j.status=L("Eliminated");j.hint=L("Your matches are complete. You can continue watching.")
    elseif p.held or b and b.state=="disputed" then
        j.status=L("Tournament on hold")
        if p.canConsentReplay then j.hint=L("Both duelists must agree to replay this game.")
        elseif p.replayAvailable then j.hint=L("Waiting for both duelists to agree to a replay.")
        else j.hint=L("Wait for the organizer.") end
    elseif p.match then
        if p.offline and p.offline.match==p.match.id then
            j.status=L("Waiting for reconnect");j.hint=Reconnect(p.graceStatus or m.hint)
        elseif p.observedDuel then j.status=L("Duel in progress");j.hint=L("Finish your assigned duel.")
        elseif p.seat=="reported" or p.awaitingResult then j.status=L("Awaiting result confirmation");j.hint=L("Wait for both results before dueling again.")
        elseif p.expiredReady then j.status=L("Readiness expired");j.hint=L("Ask the organizer to pause, resume and reassign this match.")
        elseif p.assignmentStatus=="Both players ready" then j.status=L("Both players ready");j.hint=L("Challenge your assigned opponent normally.")
        elseif p.seat=="armed" then j.status=L("Readiness submitted");j.hint=L("Wait for the organizer to confirm both players are ready.")
        elseif p.offer then j.status=L("Assignment received");j.hint=L("Confirm your readiness.")
        else j.status=L("Match assigned");j.hint=L("Request your current match assignment.") end
    elseif b then j.status=L("Waiting for next match");j.hint=L("Your next opponent has not been assigned.")
    else j.hint=m.timerLabel and m.timer and F("%s: %s  ·  %s",j.timerLabel,j.timer,j.hint) or j.hint end
    local byKey={};for _,a in ipairs(j.actions)do byKey[a.key]=a end
    local key
    if j.finalPending then key=byKey.ack and "ack" or "brackets"
    elseif j.finished then key="history"
    elseif j.eliminated then key="brackets"
    elseif p.held or b and b.state=="disputed" then key=byKey["consent-replay"] and "consent-replay" or byKey.ack and "ack" or "brackets"
    elseif p.match and p.offline and p.offline.match==p.match.id then key="brackets"
    elseif p.match and p.observedDuel then key="brackets"
    elseif p.match and p.seat=="reported" then key="report"
    elseif p.match and (p.awaitingResult or p.expiredReady) then key="sync"
    elseif p.match and p.assignmentStatus=="Both players ready" then key="brackets"
    elseif p.match and p.seat=="armed" then key="offer"
    elseif p.match and p.offer then key="ready"
    elseif p.match then key="offer"
    elseif not b then key=m.checked and "sync" or byKey.checkin and byKey.checkin.enabled and "checkin" or "refresh"
    else key="brackets" end
    j.primary=key=="history" and {key="history",label=L("View Tournament History"),enabled=true} or byKey[key]
    if j.primary and key=="brackets" then
        j.primary={key=key,label=j.eliminated and L("Continue Watching") or L("View Bracket"),enabled=true}
    end
    j.secondary=byKey.brackets and j.primary and j.primary.key~="brackets" and byKey.brackets or nil
    if p.match and not j.eliminated and not j.finished and not j.finalPending then
        local r=p.match
        j.current={id=r.id,round=Round(r.round,r.roundCount),opponent=r.opponent or L("Unknown player"),
            score=Whole(r.score) and Whole(r.opponentScore) and r.score.." – "..r.opponentScore or "—",
            format=F("Best of %d",r.bestOf),status=j.status,
            bothReady=p.assignmentStatus=="Both players ready",
            selfStatus=p.expiredReady and L("Readiness expired") or p.awaitingResult and L("Result pending")
                or p.assignmentStatus=="Both players ready" and L("Ready") or p.seat=="armed" and L("Readiness submitted") or L("Readiness unconfirmed"),
            peerStatus=p.awaitingResult and L("Result pending") or p.assignmentStatus=="Both players ready" and L("Ready") or L("Readiness unconfirmed")}
    end
    j.locationFormat=F("%s · %s",j.location or "",j.format)
    j.totals=F("Matches won: %d  ·  Lost: %d",j.won,j.lost)
    if j.scoreKnown and ((j.won+j.lost)>0 or j.current) then j.totals=j.totals.."   ·   "..F("Duel score: %d–%d",j.duelsWon,j.duelsLost) end
    return j
end
-- The UI is one lazy, movable view of the same snapshot on Overview and
-- My Tournament. The host, full bracket and recovery controls stay intact.
local S,C=ns.Style,ns.Style.color
local chrome=ns.TournamentBrowse.Chrome
local green={.57,.96,.29,1};local gold={1,.8,.39,1};local red={1,.44,.34,1}
local function Color(state)return state=="done" and green or state=="active" and gold or state=="lost" and red or C.muted end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,size,color,align)
    local f=S.Text(p,"",size,color or C.text);f:SetJustifyH(align or "LEFT");f:SetJustifyV("MIDDLE");f:SetWordWrap(true);return f
end
local function Put(f,p,x,y,w,h,value,color,min)
    At(f,p,x,y,w,h);f:SetText(value or "");if color then f:SetTextColor(unpack(color))end
    if S.ConstrainText then S.ConstrainText(f,math.max(1,w),math.max(1,h),min or 11)end
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.16,shade=.15,rim=1})
    return f
end
local function Heading(p,icon)
    local f=Panel(p);f.icon=chrome.Art(f,icon);f.heading=Text(f,19,gold)
    f.rule=S.Fill(f,C.goldDim,"BORDER");f.rule:SetAlpha(.6);return f
end
local function Head(f,w,title)
    At(f.icon,f,12,8,27,27);Put(f.heading,f,47,5,w-59,32,L(title),gold,13)
    At(f.rule,f,12,39,w-24,1)
end
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\TournamentJourneyAtlas.png"
-- Matching, text-free crops from the approved purple tournament camp.
-- The inner edges share the same baked ground; no separate scene or tint.
local BANNER="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\TournamentJourneyBanner.png"
local BACK={19/255,16/255,24/255}
local function NewScene(p)
    local a={base=p:CreateTexture(nil,"BACKGROUND",nil,2)}
    a.base:SetColorTexture(BACK[1],BACK[2],BACK[3],1)
    for _,key in ipairs({"left","right"})do
        local t=p:CreateTexture(nil,"BACKGROUND",nil,3)
        t:SetTexture(BANNER)
        local first,last=key=="left" and 0 or 352,key=="left" and 352 or 512
        t:SetTexCoord((first+.5)/512,(last-.5)/512,.5/128,127.5/128)
        if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(t) end
        a[key]=t
    end
    return a
end
function J.BannerGeometry(w)
    w=math.max(1,w)
    local sideActions=w>=920
    local h=sideActions and 142 or 204
    local buttonW=sideActions and 228 or math.max(1,(w-34)/2)
    local tx=sideActions and buttonW+24 or 12
    local tw=math.max(1,w-tx*2)
    local scale=math.min(136/128,math.max(1,w-8)/512)
    return {h=h,sideActions=sideActions,tx=tx,tw=tw,
        artH=128*scale,leftW=352*scale,rightW=160*scale,
        buttonW=buttonW,primaryX=sideActions and w-buttonW-12 or 12,secondaryX=sideActions and w-buttonW-12 or (w+10)/2,
        primaryY=sideActions and 30 or 155,secondaryY=sideActions and 76 or 155}
end
local function PaintScene(a,p,w,g)
    At(a.base,p,4,3,w-8,g.h-6)
    At(a.left,p,4,3,g.leftW,g.artH)
    At(a.right,p,w-g.rightW-4,3,g.rightW,g.artH)
end
local function StageArt(t,state)
    local cell=state=="done" and 0 or state=="active" and 1 or 2
    t:SetTexture(ART);t:SetTexCoord((cell*32+.5)/256,(cell*32+31.5)/256,96.5/128,127.5/128)
end
local function Portrait(p)
    local f=Panel(p);local t=f:CreateTexture(nil,"ARTWORK");At(t,f,4,4,64,64);f.image=t;return f
end
local function PaintPortrait(f,member)
    -- Real unit identity only; a decorative fictional character is never a
    -- portrait of the participant. Reuse an observed class icon when known.
    f.image:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    local guid=member and member.guid
    if not guid or not ns.RuntimeSafety then return end
    for _,unit in ipairs({"player","target","party1","party2","party3","party4"})do
        local ok,g=pcall(UnitGUID,unit)
        if ok and ns.RuntimeSafety.Plain(g,nil,"string")==guid then
            if type(SetPortraitTexture)=="function" then pcall(SetPortraitTexture,f.image,unit) end
            return
        end
    end
end
function J.New(parent,cb)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local hero=Panel(f);local scene=NewScene(hero)
    local title,subtitle,status,hint=Text(hero,28,gold,"CENTER"),Text(hero,15,C.pale,"CENTER"),Text(hero,17,gold,"CENTER"),Text(hero,15,C.text,"CENTER")
    local primary,secondary=chrome.Action(hero,true,17),chrome.Action(hero,false,16)
    local track=Panel(f);local nodes,links={},{}
    for i=1,9 do
        local a=CreateFrame("Frame",nil,track)
        nodes[i]={frame=a,icon=a:CreateTexture(nil,"ARTWORK"),mark=Text(a,18,red,"CENTER"),title=Text(track,14,C.pale,"CENTER"),detail=Text(track,12,C.muted,"CENTER")}
        if i<9 then links[i]=S.Fill(track,C.goldDim,"BACKGROUND")end
    end
    local match=Heading(f,"swords")
    local selfPortrait,peerPortrait=Portrait(match),Portrait(match)
    local selfName,selfStatus=Text(match,20,C.pale),Text(match,13,C.text)
    local peerName,peerStatus=Text(match,20,C.pale,"RIGHT"),Text(match,13,C.text,"RIGHT")
    local score,format,game=Text(match,36,gold,"CENTER"),Text(match,14,C.pale,"CENTER"),Text(match,13,C.text,"CENTER")
    local la,ra=chrome.Art(match,"laurelL"),chrome.Art(match,"laurelR")
    local opponent=Heading(f,"players");local portrait=Portrait(opponent)
    local opponentName,opponentInfo=Text(opponent,19,C.pale),Text(opponent,13,C.text)
    local profile=chrome.Action(opponent,false,15)
    local recap=Heading(f,7);local totals=Text(recap,16,gold,"RIGHT")
    local entries={}
    for i=1,6 do
        local cell=Panel(recap);entries[i]={frame=cell,icon=chrome.Art(cell,"swords"),name=Text(cell,15,C.pale),detail=Text(cell,13,C.text)}
    end
    local bottom=Panel(f);local calendar=chrome.Art(bottom,2);local nextLabel=Text(bottom,16,gold);local nextText=Text(bottom,15,C.text)
    local controls=Heading(f,1);local buttons={}
    for i=1,10 do buttons[i]=chrome.Action(controls,false,15)end
    local detail=Text(controls,14,C.text)
    local current,confirm,clockTimer
    local function StopClock()if clockTimer then clockTimer:Cancel();clockTimer=nil end end
    local function ArmClock()
        if clockTimer or not current or current.hasBracket or not f:IsVisible() or
            not C_Timer or type(C_Timer.NewTimer)~="function" or current.timer=="Ready" then return end
        clockTimer=C_Timer.NewTimer(1,function()
            clockTimer=nil
            if not current or not f:IsVisible() or current.hasBracket then return end
            local fresh=cb.snapshot();local j=J.Project(fresh)
            if not j or j.event~=current.event or j.hasBracket or j.timerLabel~=current.timerLabel or
                (j.primary and j.primary.key)~=(current.primary and current.primary.key) then cb.refresh();return end
            current=j
            hint:SetText(j.hint);nextText:SetText(j.hint)
            nodes[2].detail:SetText(j.nodes[2].detail);nodes[3].detail:SetText(j.nodes[3].detail)
            ArmClock()
        end)
    end
    local function Bind(button,action)
        button:SetShown(action~=nil)
        if not action then return end
        button.label:SetText(L(action.label));button:SetEnabled(action.enabled==true);button:SetAlpha(action.enabled and 1 or .52)
        button:SetScript("OnClick",function()
            if not current or not action.enabled then return end
            local fresh=cb.snapshot();local j=J.Project(fresh)
            if not j or j.event~=current.event or (j.current and j.current.id)~=(current.current and current.current.id) then cb.refresh();return end
            local allowed=action.key=="history" and j.finished
            for _,a in ipairs(j.actions)do if a.key==action.key and a.enabled then allowed=true;break end end
            if not allowed then cb.refresh();return end
            local key=j.event..":"..action.key
            if action.key=="leave" or action.key=="consent-replay" then
                if confirm~=key then confirm=key;button.label:SetText(J.Format("Confirm %s",L(action.label)));return end
            end
            confirm=nil;cb.action(action.key)
        end)
        button.journeyTip=action.reason and L(action.reason)
        if not button.journeyBound and ns.Tooltips then
            button.journeyBound=true
            ns.Tooltips.Bind(button,function(owner)if not owner:IsEnabled() then return {title=owner.label:GetText(),disabled=owner.journeyTip or L("Action unavailable")} end end)
        end
    end
    profile.label:SetText(L("Inspect Duelist Profile"))
    profile:SetScript("OnClick",function()
        if not current then return end
        local fresh=cb.snapshot()
        if current and J.Eligible(fresh) and fresh.event.id==current.event and fresh.match and current.current and fresh.match.id==current.current.id and fresh.opponent then cb.profile() else cb.refresh() end
    end)
    local D={}
    function D.Hide()
        if f:IsShown() then f:Hide();if ns.CompetitiveUI then ns.CompetitiveUI.CloseTournamentPlayerCard()end end
        StopClock();current=nil;confirm=nil
    end
    f:HookScript("OnHide",function()StopClock();confirm=nil;if ns.CompetitiveUI then ns.CompetitiveUI.CloseTournamentPlayerCard()end end)
    local function PaintHero(j,w)
        local g=J.BannerGeometry(w)
        At(hero,f,0,0,w,g.h)
        PaintScene(scene,hero,w,g)
        -- Both edges reserve equal width, so every line is truly centered.
        Put(title,hero,g.tx,7,g.tw,39,j.name,gold,17)
        Put(subtitle,hero,g.tx,46,g.tw,24,L("Your Tournament Journey"),C.pale)
        Put(status,hero,g.tx,72,g.tw,27,j.round.."  ·  "..j.status,gold,12)
        Put(hint,hero,g.tx,102,g.tw,34,j.hint,C.text,11)
        local px=g.primaryX
        if not g.sideActions and not j.secondary then px=(w-g.buttonW)/2 end
        At(primary,hero,px,g.primaryY,g.buttonW,36);Bind(primary,j.primary)
        At(secondary,hero,g.secondaryX,g.secondaryY,g.buttonW,36);Bind(secondary,j.secondary)
        return g.h+10
    end
    local function PaintTrack(j,w,y)
        local count=#j.nodes;local cols=math.min(count,math.max(2,math.floor(w/104)))
        local rows=math.ceil(count/cols);local trackH=rows*84+12
        At(track,f,0,y,w,trackH)
        local cw=(w-20)/cols
        for i,node in ipairs(nodes)do
            local r=j.nodes[i];local on=r~=nil
            node.frame:SetShown(on);node.title:SetShown(on);node.detail:SetShown(on)
            if on then
                local cx=10+((i-1)%cols+.5)*cw;local cy=6+math.floor((i-1)/cols)*84
                At(node.frame,track,cx-18,cy,36,36)
                node.icon:SetShown(r.state~="lost");StageArt(node.icon,r.state)
                At(node.icon,node.frame,0,0,36,36)
                Put(node.mark,node.frame,0,0,36,36,r.state=="lost" and "×" or "",Color(r.state))
                Put(node.title,track,cx-cw/2+2,cy+38,cw-4,20,r.title,Color(r.state),10)
                Put(node.detail,track,cx-cw/2+2,cy+58,cw-4,23,r.detail,Color(r.state),9)
                if links[i] then
                    local visible=i<count and i%cols~=0;links[i]:SetShown(visible)
                    if visible then At(links[i],track,cx+19,cy+17,cw-38,2);links[i]:SetColorTexture(unpack(r.state=="done" and green or C.goldDim))end
                end
            elseif links[i]then links[i]:Hide()end
        end
        y=y+trackH+10
        return y
    end
    local function PaintMatch(p,j,w,wide,y)
        local r=j.current;match:SetShown(r~=nil);opponent:SetShown(r~=nil)
        if r then
            local mw=wide and math.floor(w*.70)-5 or w
            local ow=wide and w-mw-10 or w
            local mh=mw>=610 and 150 or 188
            At(match,f,0,y,mw,mh);Head(match,mw,"CURRENT MATCH")
            local center=mw/2
            At(selfPortrait,match,13,51,72,72);PaintPortrait(selfPortrait,p.member)
            At(peerPortrait,match,mw-85,51,72,72);PaintPortrait(peerPortrait,p.opponent)
            local sw=math.max(55,center-160)
            Put(selfName,match,93,48,sw,35,p.member.name or L("You"),C.pale,11)
            Put(selfStatus,match,93,82,sw,38,r.selfStatus,r.bothReady and green or gold,10)
            Put(peerName,match,mw-93-sw,48,sw,35,r.opponent,C.pale,11)
            Put(peerStatus,match,mw-93-sw,82,sw,38,r.peerStatus,r.bothReady and green or gold,10)
            Put(score,match,center-67,45,134,48,r.score,gold,20)
            Put(format,match,center-62,93,124,21,r.format,C.pale,11)
            At(la,match,center-88,50,24,52);At(ra,match,center+64,50,24,52)
            Put(game,match,12,mh-25,mw-24,23,r.status,C.text,10)
            if mw<610 then
                Put(selfName,match,8,125,mw*.32,30,p.member.name or L("You"),C.pale,10)
                Put(peerName,match,mw*.68,125,mw*.32-8,30,r.opponent,C.pale,10)
                Put(selfStatus,match,8,151,mw*.32,28,r.selfStatus,gold,9)
                Put(peerStatus,match,mw*.68,151,mw*.32-8,28,r.peerStatus,gold,9)
                Put(game,match,center-65,118,130,50,r.status,C.text,9)
                la:Hide();ra:Hide()
            else la:Show();ra:Show()end
            At(opponent,f,wide and mw+10 or 0,wide and y or y+mh+10,ow,150);Head(opponent,ow,"Next Opponent")
            At(portrait,opponent,12,48,72,72);PaintPortrait(portrait,p.opponent)
            Put(opponentName,opponent,92,46,ow-104,35,r.opponent,C.pale,12)
            Put(opponentInfo,opponent,92,80,ow-104,34,p.opponent and p.opponent.level and J.Format("Level %s",tostring(p.opponent.level)) or L("Profile details unavailable"),C.muted,10)
            At(profile,opponent,wide and 92 or 92,116,ow-104,27)
            profile:SetEnabled(p.opponent~=nil);profile:SetAlpha(p.opponent and 1 or .5)
            y=y+(wide and math.max(150,mh) or mh+160)+10
        end
        return y
    end
    local function PaintRecap(j,w,y)
        local recent={};for _,r in ipairs(j.matches)do recent[#recent+1]=r end
        if j.current then recent[#recent+1]={round=j.current.round,opponent=j.current.opponent,detail=j.current.score.." · "..L("In progress"),state="active"}end
        local recCount=#recent;local rc=math.max(1,math.min(3,math.floor(w/240)))
        local recRows=math.max(1,math.ceil(recCount/rc));local rh=48+recRows*58+32
        At(recap,f,0,y,w,rh);Head(recap,w,j.finished and "Tournament Recap" or "Journey So Far")
        local rw=(w-24-(rc-1)*8)/rc
        for i,e in ipairs(entries)do
            local row=recent[i];e.frame:SetShown(row~=nil)
            if row then
                At(e.frame,recap,12+((i-1)%rc)*(rw+8),46+math.floor((i-1)/rc)*58,rw,52)
                At(e.icon,e.frame,7,12,28,28);Put(e.name,e.frame,42,1,rw-48,23,row.round.." · "..(row.opponent or ""),C.pale,10)
                Put(e.detail,e.frame,42,24,rw-48,26,row.detail,Color(row.state),10)
            end
        end
        local total=j.totals
        Put(totals,recap,12,recCount==0 and 46 or rh-31,w-24,recCount==0 and 50 or 28,recCount==0 and L("No completed matches yet") or total,gold,11)
        y=y+rh+10
        return y
    end
    local function PaintBottom(j,w,y)
        At(bottom,f,0,y,w,48);At(calendar,bottom,12,10,26,26)
        Put(nextLabel,bottom,45,3,170,42,L("Tournament Status"),gold,12)
        Put(nextText,bottom,218,3,w-230,42,j.hint,C.text,11)
        y=y+58
        return y
    end
    local function PaintControls(j,w,y,feedback)
        -- Keep all original eligible participant operations and details below
        -- the compact hero. Overview additionally retains recovery controls.
        local rest={}
        for _,action in ipairs(j.actions)do if (not j.primary or action.key~=j.primary.key) and (not j.secondary or action.key~=j.secondary.key)then rest[#rest+1]=action end end
        local ac=math.max(1,math.min(3,math.floor(w/218)));local ah=math.ceil(#rest/ac)*39+86
        At(controls,f,0,y,w,ah);Head(controls,w,"Tournament Details")
        Put(detail,controls,12,42,w-24,39,j.locationFormat..(feedback and feedback~="" and "\n"..feedback or ""),C.text,11)
        local aw=(w-24-(ac-1)*8)/ac
        for i,b in ipairs(buttons)do
            local action=rest[i]
            At(b,controls,12+((i-1)%ac)*(aw+8),84+math.floor((i-1)/ac)*39,aw,34);Bind(b,action)
        end
        y=y+ah
        return y
    end
    function D.Show(host,p,w,feedback)
        local j=J.Project(p);if not j then D.Hide();return 1 end
        feedback=feedback and L(feedback)
        if current and current.event~=j.event then confirm=nil end
        StopClock();current=j
        if f:GetParent()~=host then f:SetParent(host) end
        local wide=w>=740
        local y=PaintHero(j,w)
        y=PaintTrack(j,w,y)
        y=PaintMatch(p,j,w,wide,y)
        y=PaintRecap(j,w,y)
        y=PaintBottom(j,w,y)
        y=PaintControls(j,w,y,feedback)
        At(f,host,0,0,w,y);f:Show();ArmClock()
        return y
    end
    return D
end
