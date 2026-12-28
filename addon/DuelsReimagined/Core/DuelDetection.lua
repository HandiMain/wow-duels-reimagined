local _, ns = ...

-- Single owner of LOCAL duel evidence and scoped explicit widget launch.
-- No automatic action, UI, combat-log inference, saved record, rating or peer communication.
-- The same engine runs in independent instances. Only the live instance
-- receives real WoW APIs; the sandbox has its own clock, events and identities.
local function BuildDetector(ns, api)
local GetTime, CreateFrame, C_Timer = api.GetTime, api.CreateFrame, api.C_Timer
local hooksecurefunc, StartDuel = api.hooksecurefunc, api.StartDuel
local Safety=ns.RuntimeSafety
local DUEL_COUNTDOWN, DUEL_WINNER_KNOCKOUT, DUEL_WINNER_RETREAT =
    api.countdown, api.knockout, api.retreat
local D = {}
local listeners, trace, capabilities = {}, {}, {}
local pendingTimers=0
local challenge, active, last
local cycle, revision = 0, 0
local state, reason = "unavailable", "initializing"
local WAIT, EXPIRE, TRACE_LIMIT = 2, 90, 24
local ACK_WAIT=5
local suppressDeath = false
-- Scoped to one synchronous, explicitly clicked native launch. Never persisted.
local widgetLaunch
local tournamentLease
-- Session-only native location refusal. Never saved or shared. The
-- short retry guard is scoped to the same readable map/subzone, and
-- discarded on location changes. Not a complete world eligibility map.
local refusedArea,refusedUntil,widgetArea
local classicCapitals={[1453]=true,[1454]=true,[1455]=true,[1456]=true,[1457]=true,[1458]=true}
local function Plain(v)return Safety.Plain(v,api)end
-- A readable false is required; secret/unsupported values never mean alive.
local function Dead(unit)
    if type(api.unitDead)~="function" then return nil end
    local ok,v=pcall(api.unitDead,unit)
    if not ok then return nil end
    v=Plain(v)
    if v==true or v==1 then return true end
    if v==false or v==0 then return false end
end
local function Text(v)
    v=Plain(v)
    if type(v)=="string" and #v>0 and #v<=2048 then return v end
end
local function Now()
    local ok,t=pcall(GetTime)
    if ok then
        t=Plain(t)
        if type(t)=="number" and t==t then return t end
    end
end
local function CurrentArea()
    if type(api.mapID)~="function" then return nil end
    local ok,id=pcall(api.mapID,"player")
    if not ok then return nil end
    id=Plain(id)
    if type(id)~="number" or id<1 or id%1~=0 then return nil end
    local key
    if type(api.subZone)=="function" then
        local good,sub=pcall(api.subZone)
        if good then
            sub=Plain(sub)
            if type(sub)=="string" and #sub<=256 then key=tostring(id)..":"..sub end
        end
    end
    return id,key
end
local function AreaReason()
    return Text(api.noDueling) or "Challenge refused by game"
end
local function RememberAreaRefusal(key)
    local _,current=CurrentArea()
    local now=Now()
    if key and key==current and now then
        refusedArea,refusedUntil=key,now+15
    end
end
local function Copy(x)
    if type(x)~="table" then return x end
    local out={}
    for k,v in pairs(x) do out[k]=Copy(v) end
    return out
end
-- Read only owned state for presentation guards; no snapshot allocation.
function D.GetState()return state end
function D.IsIdleForPresentation()
    return state=="idle" and not active and not challenge
end
function D.GetSnapshot()
    return Copy({state=state,reason=reason,revision=revision,
        client=ns.Client.Kind(),scope=api.scope,challenge=challenge,active=active,last=last,
        capabilities=capabilities,trace=trace})
end
function D.GetDiagnosticResources()
    local n=0
    for _ in pairs(listeners) do n=n+1 end
    return {subscriptions=n,timers=pendingTimers}
end
function D.Subscribe(fn)
    if type(fn)~="function" then return function() end end
    listeners[fn]=true
    return function() listeners[fn]=nil end
end
-- Sandbox-only arm. A future live bridge must establish the same intent
-- from verified bilateral assignment before enabling this on the real detector.
local function ArmTournament(me,peer,session,expires)
    if state~="idle" or tournamentLease or type(session)~="string"
        or #session>65 or not session:match("^[%w%-]+:[%w%-]+$") or me==peer
        or type(me)~="string" or type(peer)~="string" then return nil end
    local p=ns.Group.ReadPlayerIdentity("player")
    if not p or p.guid~=me then return nil end
    local lease={peer=peer,session=session,expires=expires}
    tournamentLease=lease
    return function() if tournamentLease==lease then tournamentLease=nil end end
end
function D.ArmSimulatedTournament(me,peer,session)
    if api.scope~="SIMULATED" then return nil end
    return ArmTournament(me,peer,session)
end
function D.ArmPrivateTournament(me,peer,session)
    if api.scope~="LOCAL" or not ns.CompetitiveStorage or not (ns.CompetitiveStorage.TournamentEnabled and ns.CompetitiveStorage.TournamentEnabled())
        or not ns.TournamentSession or not ns.TournamentSession.CanArm(me,peer,session) then return nil end
    local n=Now()
    if not n then return nil end
    return ArmTournament(me,peer,session,n+120)
end
local function Publish(nextState,why)
    state,reason=nextState,why
    revision=revision+1
    trace[#trace+1]={time=Now(),state=state,reason=why,
        cycle=active and active.id or last and last.id or nil}
    if #trace>TRACE_LIMIT then table.remove(trace,1) end
    if api.scope=="LOCAL" and nextState=="idle" and ns.Diagnostics and ns.Diagnostics.ObserveDuelTrace then
        pcall(ns.Diagnostics.ObserveDuelTrace,trace)
    end
    for fn in pairs(listeners) do
        local ok=pcall(fn,D.GetSnapshot())
        if not ok and api.scope=="LOCAL" and ns.Diagnostics and ns.Diagnostics.Record then
            ns.Diagnostics.Record("Duel detection callback","A duel lifecycle listener failed")
        end
    end
end

-- Compile only the client's own localized strings. Ordered and positional
-- fields supported; unknown formatting fails closed instead of guessing.
local function Compile(format, expected)
    format=Text(format)
    if not format then return nil end
    local parts, order, used = {"^"}, {}, {}
    local i=1
    while i<=#format do
        local c=format:sub(i,i)
        if c=="%" then
            local rest=format:sub(i)
            if rest:sub(1,2)=="%%" then
                parts[#parts+1]="%%"; i=i+2
            else
                local pos,kind=rest:match("^%%(%d+)%$([sd])")
                local consumed
                if pos then consumed=#pos+3; pos=tonumber(pos)
                else
                    kind=rest:match("^%%([sd])")
                    pos=#order+1; consumed=2
                end
                if not kind or not expected[pos] or used[pos] or expected[pos]~=kind then
                    return nil
                end
                used[pos]=true; order[#order+1]=pos
                parts[#parts+1]=kind=="d" and "(%d+)" or "(.+)"
                i=i+consumed
            end
        else
            if c:match("[%^%$%(%)%%%.%[%]%*%+%-%?]") then c="%"..c end
            parts[#parts+1]=c; i=i+1
        end
    end
    if #order~=#expected then return nil end
    parts[#parts+1]="$"
    return {pattern=table.concat(parts),order=order}
end
local function Match(rule,text)
    if not rule then return nil end
    local captures={text:match(rule.pattern)}
    if #captures~=#rule.order then return nil end
    local args={}
    for i,pos in ipairs(rule.order) do args[pos]=captures[i] end
    return args
end
local rules={
    countdown=Compile(DUEL_COUNTDOWN,{"d"}),
    knockout=Compile(DUEL_WINNER_KNOCKOUT,{"s","s"}),
    retreat=Compile(DUEL_WINNER_RETREAT,{"s","s"}),
}

-- Keep full surnames on Forever; never drop a Retail realm. A short Retail
-- name may correspond to a full name, but ambiguous roles are rejected.
local function Name(value)
    local s=Text(value)
    if not s then return nil end
    s=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
        :gsub("|Hplayer:[^|]+|h%[([^%]]+)%]|h","%1")
        :gsub("^%s+",""):gsub("%s+$","")
    if #s==0 or #s>160 or s:find("[%c|%[%]]") then return nil end
    if ns.Client.IsForever() then
        s=s:gsub("%-"," "):gsub("%s+"," ")
        return {display=s,key=s:lower()}
    end
    local first,realm=s:match("^([^%-]+)%-(.+)$")
    first=first or s
    return {display=s,key=s:lower(),first=first:lower(),
        realm=realm and realm:lower():gsub("[%s%-]","") or nil}
end
local function Same(a,b)
    if not a or not b then return false end
    if ns.Client.IsForever() then return a.key==b.key end
    if a.first~=b.first then return false end
    return not a.realm or not b.realm or a.realm==b.realm
end
-- Keep unit levels local. A cursor, an unknown level or an inaccessible
-- unit cannot be substituted with the current target's level.
local levels=setmetatable({},{__mode="k"})
local function Identity(unit)
    local raw=ns.Group.ReadPlayerIdentity(unit,true)
    if not raw then return nil end
    local n=Name(raw.fullName)
    if n then
        n.guid=raw.guid
        if raw.guid and api.unitLevel then
            local ok,value=pcall(api.unitLevel,unit)
            value=ok and Plain(value)
            if type(value)=="number" and value>=1 and value<=255 and value%1==0 then levels[n]=value end
        end
        if api.scope=="LOCAL" and raw.guid and ns.Group.ReadCompetitiveIdentity then
            local ok,meta=pcall(ns.Group.ReadCompetitiveIdentity,unit,true)
            if ok and meta and meta.guid==raw.guid then n.metadata=meta end
        end
    end
    return n
end
local function Resolve(name)
    if not name then return nil end
    if name.guid then return name end
    local found, ambiguous
    local me=Identity("player")
    local forever=ns.Client.IsForever()
    local function Check(unit)
        local id=Identity(unit)
        if not id then return end
        -- A native short Retail name can be resolved only to a readable
        -- same-realm unit; another visible same-name player is ambiguous.
        -- An explicit cross-realm name still requires an exact realm match.
        if not forever and not name.realm and id.first==name.first then
            if not me or not me.realm or id.realm~=me.realm or not id.guid
                or id.guid==me.guid or me.first==name.first then
                ambiguous=true;return
            end
        end
        local exact=forever and name.key==id.key or not forever and id.realm and
            (name.realm and Same(name,id) or not name.realm and me and id.realm==me.realm and name.first==id.first)
        if exact and id.guid and (not me or id.guid~=me.guid) then
            if found and found.guid~=id.guid then ambiguous=true
            elseif not found then found=id end
        end
    end
    for _,unit in ipairs({"target","focus","mouseover","softfriend","softenemy"}) do Check(unit) end
    -- A character name is also a native unit token for a group member.
    Check(name.display)
    -- One bounded scan at a duel transition only; no nameplate event
    -- subscription, permanent timer or frame updates.
    for i=1,40 do Check("nameplate"..i) end
    if not ambiguous and found then return found end
    return name
end

local function Finalize(why,allowResult)
    local d=active
    if not d then return end
    local result=allowResult and d.result and d.finishSeen and not d.conflict
        and d.result or nil
    active,challenge=nil,nil
    local mine,other=levels[d.player],levels[d.opponent]
    last={id=d.id,levelGap=result and result.outcome=="won" and mine and other and other-mine or nil,client=ns.Client.Kind(),scope=api.scope,
        kind=d.kind,direction=d.direction,opponent=Copy(d.opponent),duelMode=d.duelMode,tournamentSession=d.tournamentSession,
        showdownSession=d.showdownSession,showdownRound=d.showdownRound,
        acceptedAt=d.acceptedAt,endedAt=Now(),
        outcome=result and result.outcome or "unknown",
        endType=result and result.endType or nil,
        outcomeObserved=result~=nil,finishObserved=d.finishSeen==true,
        resultObserved=d.result~=nil,conflict=d.conflict==true,
        reason=why,rankEligible=false}
    local audit=api.scope=="LOCAL" and ns.EventAudit
    if audit then pcall(audit.Begin,last) end
    -- Count only the detector's actual final observation, before callbacks
    -- can change its published snapshot. No identity or result is persisted.
    if api.scope=="LOCAL" and ns.Diagnostics and ns.Diagnostics.ObserveHistory then
        pcall(ns.Diagnostics.ObserveHistory,result and "duel_observed" or "duel_unobserved")
        if d.conflict then pcall(ns.Diagnostics.ObserveHistory,"duel_conflict") end
    end
    Publish("idle",why)
    if audit then pcall(audit.End,last.id) end
end
local function Await(d)
    if d.waiting then return end
    d.waiting=true
    pendingTimers=pendingTimers+1
    C_Timer.After(WAIT,function()
        pendingTimers=pendingTimers-1
        if active~=d then return end
        Finalize(d.conflict and "conflicting_result" or
            (d.finishSeen and "result_not_observed" or "finish_not_observed"),false)
    end)
end
local function ClearAttempt(c,why)
    if challenge~=c or active then return end
    challenge=nil;Publish("idle",why)
end
local function Acknowledge(c)
    if challenge~=c or c.direction~="outgoing" or c.requestConfirmed or active then return end
    c.requestConfirmed=true
    Publish("challenge","outgoing_request_observed")
    pendingTimers=pendingTimers+1
    C_Timer.After(EXPIRE,function()
        pendingTimers=pendingTimers-1
        ClearAttempt(c,"challenge_expired")
    end)
end
local function Challenge(name,direction,kind,rankedWidget,widgetChallenge,showdownSession,showdownRound)
    if active then
        -- Another request during a confirmed countdown is not proof that
        -- our duel ended or switched to another player.
        return
    end
    if challenge and challenge.direction==direction and challenge.kind==kind and
        ((not name and not challenge.opponent) or
         (name and challenge.opponent and (name.key==challenge.requestKey or name.key==challenge.opponent.key))) then
        -- A repeated native outgoing attempt must not inherit a widget token.
        if direction=="outgoing" and challenge.widgetChallenge and not widgetChallenge then
            challenge.rankedWidget=false;challenge.widgetChallenge=false;Publish("challenge","native_outgoing_attempt")
        end
        return -- repeated delivery of the same request
    end
    local c={opponent=Resolve(name),requestKey=name and name.key,direction=direction,kind=kind,time=Now(),rankedWidget=rankedWidget==true,widgetChallenge=widgetChallenge==true}
    local lease=tournamentLease;tournamentLease=nil
    if lease and (not lease.expires or c.time and c.time<=lease.expires)
        and c.opponent and c.opponent.guid==lease.peer and not c.rankedWidget and kind~="death_duel" then
        c.duelMode="tournament";c.tournamentSession=lease.session
    elseif api.scope=="LOCAL" and not c.rankedWidget and kind~="death_duel"
        and c.opponent and c.opponent.guid and ns.ShowdownSession then
        local session,round=ns.ShowdownSession.CanAssign(c.opponent.guid,direction,widgetChallenge==true)
        if session and (direction=="incoming" or showdownSession==session and showdownRound==round) then
            c.duelMode="showdown";c.showdownSession=session;c.showdownRound=round
        end
    end
    challenge=c
    suppressDeath=kind=="death_duel"
    Publish("challenge",direction=="outgoing" and "outgoing_attempt" or "incoming_request")
    -- A challenger may become readable just after the popup appears.
    -- Retry only the same still-pending ordinary incoming request.
    if direction=="incoming" and kind=="standard" and c.opponent and not c.opponent.guid then
        for _,delay in ipairs({.25,1}) do
            pendingTimers=pendingTimers+1
            C_Timer.After(delay,function()
                pendingTimers=pendingTimers-1
                if challenge~=c or active or c.opponent.guid then return end
                local resolved=Resolve(c.opponent)
                if resolved and resolved.guid then
                    c.opponent=resolved
                    Publish("challenge","incoming_request")
                end
            end)
        end
    end
    pendingTimers=pendingTimers+1
    C_Timer.After(direction=="outgoing" and ACK_WAIT or EXPIRE,function()
        pendingTimers=pendingTimers-1
        if direction=="incoming" then ClearAttempt(c,"challenge_expired")
        elseif not c.requestConfirmed then ClearAttempt(c,"request_not_confirmed") end
    end)
    return c
end
local function StartCountdown(n)
    if suppressDeath then return end
    if active then
        if not active.finishSeen and not active.result and
            (not active.countdown or n<active.countdown) then
            active.countdown=n
            if active.opponent and not active.opponent.guid then active.opponent=Resolve(active.opponent) end
            Publish("accepted","countdown_observed")
        end
        return
    end
    -- Never reopen a completed cycle from a repeated tail of its countdown.
    local now=Now()
    if not challenge and last and now and last.endedAt and
        now-last.endedAt<WAIT then return end
    tournamentLease=nil
    cycle=cycle+1
    active={id=cycle,kind=challenge and challenge.kind or "unclassified",
        direction=challenge and challenge.direction or "unknown",
        rankedWidget=challenge and challenge.rankedWidget==true or false,
        widgetChallenge=challenge and challenge.widgetChallenge==true or false,
        opponent=challenge and Resolve(challenge.opponent),
        duelMode=challenge and challenge.duelMode,tournamentSession=challenge and challenge.tournamentSession,
        showdownSession=challenge and challenge.showdownSession,showdownRound=challenge and challenge.showdownRound,
        player=Identity("player"),acceptedAt=now,countdown=n}
    challenge=nil
    Publish("accepted","countdown_observed")
end
local function Result(args,endType)
    local d=active
    if not d or suppressDeath then return end
    local winner,loser=Name(args[1]),Name(args[2])
    local me=d.player or Identity("player")
    if not me or not winner or not loser then return end
    local win,lose=Same(me,winner),Same(me,loser)
    if win==lose or Same(winner,loser) then return end
    local other=win and loser or winner
    if d.opponent and not Same(d.opponent,other) then return end
    if d.result then
        if d.result.endType~=endType or
            d.result.outcome~=(endType=="retreat" and (win and "they_fled" or "fled") or (win and "won" or "lost")) then
            d.conflict=true
            Publish("finishing","conflicting_result")
        end
        return
    end
    -- Keep an already observed explicit realm when the result uses a
    -- short name. A late identity read is local history evidence only.
    local matchName=d.opponent and d.opponent.realm and not other.realm and d.opponent or other
    local resolved=Resolve(matchName)
    if d.opponent and d.opponent.guid and resolved and resolved.guid and
        d.opponent.guid~=resolved.guid then return end
    if not d.opponent or not d.opponent.guid then d.opponent=resolved end
    d.result={endType=endType,outcome=endType=="retreat" and
        (win and "they_fled" or "fled") or (win and "won" or "lost")}
    if d.finishSeen then Finalize("matching_result_and_finish",true)
    else
        Publish("finishing","result_waiting_for_finish")
        Await(d)
    end
end
local function Finish()
    if suppressDeath then
        suppressDeath=false; challenge=nil
        if active then Finalize("death_duel_excluded",false)
        else Publish("idle","death_duel_excluded") end
        return
    end
    if not active then
        if challenge then challenge=nil; Publish("idle","challenge_closed_without_countdown") end
        return
    end
    local d=active
    if d.finishSeen then return end
    d.finishSeen=true
    if d.result then Finalize(d.conflict and "conflicting_result" or "matching_result_and_finish",true)
    else
        Publish("finishing","finish_waiting_for_result")
        Await(d)
    end
end
local function RequestFeedback(message,isError)
    local text=Text(message)
    if not text then return end
    local feedback
    if Text(api.requested)==text then feedback="ack"
    elseif Text(api.cancelled)==text then feedback="cancel"
    elseif isError and Text(api.noDueling)==text then feedback="area"
    elseif isError then
        -- Only explicit known native errors; arbitrary combat/spell errors
        -- cannot terminate an invitation or an active duel.
        for _,value in pairs(api.requestErrors or {}) do
            if Text(value)==text then feedback="refused";break end
        end
        if not feedback and widgetLaunch then
            for _,value in pairs(api.launchErrors or {}) do
                if Text(value)==text then feedback="refused";break end
            end
        end
    end
    if not feedback then return end
    if widgetLaunch then
        if feedback=="area" then RememberAreaRefusal(widgetArea) end
        widgetLaunch.feedback=feedback;return
    end
    local c=challenge
    if not c or active then return end
    if feedback=="ack" then Acknowledge(c)
    elseif feedback=="cancel" then ClearAttempt(c,"challenge_cancelled")
    elseif c.direction=="outgoing" and not c.requestConfirmed then
        if feedback=="area" and c.widgetChallenge then RememberAreaRefusal(widgetArea) end
        ClearAttempt(c,"request_refused")
    end
end
local function System(message)
    local text=Text(message)
    if not text then return end
    RequestFeedback(text,false)
    local countdown=Match(rules.countdown,text)
    if countdown then
        local n=tonumber(countdown[1])
        if n and n>=0 and n<=10 then StartCountdown(n) end
        return
    end
    local knockout=Match(rules.knockout,text)
    if knockout then Result(knockout,"knockout"); return end
    local retreat=Match(rules.retreat,text)
    if retreat then Result(retreat,"retreat") end
end
local function ResetWorld()
    tournamentLease=nil;challenge=nil; suppressDeath=false
    refusedArea,refusedUntil,widgetArea=nil,nil,nil
    if active then Finalize("world_transition",false)
    elseif state~="idle" then Publish("idle","world_transition") end
end
function D.PrintStatus(verbose)
    local s=D.GetSnapshot()
    print("Duels Reimagined | "..api.scope.." detector: "..s.state.." ("..s.reason..") | "..s.client)
    local current=s.active or s.challenge
    if current then
        print("Opponent: "..(current.opponent and current.opponent.display or "not observed"))
    end
    if s.last then
        print("Last local duel #"..s.last.id..": "..s.last.outcome.." | "..
            (s.last.opponent and s.last.opponent.display or "opponent not observed")..
            " | "..s.last.reason.." | rank disabled")
    else print("No completed duel observed this session.") end
    if verbose then
        for _,k in ipairs({"request","finish","system","world","death","outgoing","countdown","knockout","retreat"}) do
            print(k..": "..(s.capabilities[k] and "available" or "not available"))
        end
        for _,e in ipairs(s.trace) do
            print(string.format("%.2f %s: %s",e.time or 0,e.state,e.reason))
        end
    end
end

capabilities.countdown=rules.countdown~=nil
capabilities.knockout=rules.knockout~=nil
capabilities.retreat=rules.retreat~=nil
if not ns.Client.IsSupported() or not ns.Group.ReadPlayerIdentity or
    type(CreateFrame)~="function" or type(GetTime)~="function" or
    not C_Timer or type(C_Timer.After)~="function" then
    Publish("unavailable","unsupported_client_or_api")
    return D
end
local driver=CreateFrame("Frame")
local function Register(key,event)
    local ok=pcall(driver.RegisterEvent,driver,event)
    capabilities[key]=ok
end
Register("request","DUEL_REQUESTED")
Register("finish","DUEL_FINISHED")
Register("system","CHAT_MSG_SYSTEM")
Register("world","PLAYER_ENTERING_WORLD")
Register("death","DUEL_TO_THE_DEATH_REQUESTED")
Register("requestInfo","UI_INFO_MESSAGE")
Register("requestError","UI_ERROR_MESSAGE")
Register("playerDead","PLAYER_DEAD")
Register("unitFlags","UNIT_FLAGS")
-- Optional native area edges. A missing event does not disable detection.
for _,event in ipairs({"ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA"})do
    pcall(driver.RegisterEvent,driver,event)
end
if not (capabilities.finish and capabilities.system and capabilities.world and
    capabilities.countdown and capabilities.knockout and capabilities.retreat) then
    driver:UnregisterAllEvents()
    Publish("unavailable","required_evidence_unavailable")
    return D
end
driver:SetScript("OnEvent",function(_,event,value,message)
    if event=="DUEL_REQUESTED" then
        Challenge(Name(value),"incoming","standard")
    elseif event=="DUEL_TO_THE_DEATH_REQUESTED" then
        Challenge(Name(value),"incoming","death_duel")
    elseif event=="CHAT_MSG_SYSTEM" then System(value)
    elseif event=="UI_INFO_MESSAGE" or event=="UI_ERROR_MESSAGE" then
        RequestFeedback(message or value,event=="UI_ERROR_MESSAGE")
    elseif event=="PLAYER_DEAD" or event=="UNIT_FLAGS" then
        -- A fall or outside kill can leave neither native result event.
        -- Allow the usual evidence window, then release the cycle as unknown.
        -- A death by itself never decides the winner or awards XP.
        if active and not suppressDeath and not active.waiting then
            local peer=active.opponent
            if event=="PLAYER_DEAD" then Await(active)
            elseif value=="target" and peer and peer.guid and Dead("target")==true then
                local id=Identity("target")
                if id and id.guid==peer.guid then Await(active) end
            end
        end
        local c=challenge
        if c and c.direction=="outgoing" and not c.requestConfirmed and not active then
            local target=Identity("target")
            if event=="PLAYER_DEAD" or Dead("player")==true or (value=="target" and target and c.opponent and target.guid==c.opponent.guid and Dead("target")==true) then
                ClearAttempt(c,"request_participant_dead")
            end
        end
    elseif event=="DUEL_FINISHED" then Finish()
    elseif event=="PLAYER_ENTERING_WORLD" then ResetWorld()
    elseif event=="ZONE_CHANGED" or event=="ZONE_CHANGED_INDOORS" or event=="ZONE_CHANGED_NEW_AREA" then
        refusedArea,refusedUntil,widgetArea=nil,nil,nil
    end
end)

if ns.PerformanceInspector then ns.PerformanceInspector.Register(driver,"OnEvent","Duel Detection") end
if type(hooksecurefunc)=="function" and type(StartDuel)=="function" then
    capabilities.outgoing=pcall(hooksecurefunc,"StartDuel",function(unit)
        unit=Text(unit)
        if unit=="player" then return end -- targeting cursor, not an invitation
        local id=unit and Identity(unit)
        local launch=widgetLaunch
        local widget=id and launch and id.guid==launch.guid
        local ranked=widget and launch.ranked==true
        widgetLaunch=nil -- consume on the observed native call, even on mismatch
        if id then
            -- A synchronous native refusal can arrive before the post-hook.
            -- Do not publish a challenge for an already refused widget call.
            if widget and launch.feedback and launch.feedback~="ack" then
                Publish("idle","request_refused");return
            end
            local c=Challenge(id,"outgoing","unclassified",ranked,widget,widget and launch.showdownSession,widget and launch.showdownRound)
            if c and widget and launch.feedback=="ack" then Acknowledge(c)
            elseif c and widget and launch.feedback then ClearAttempt(c,"request_refused") end
        else
            -- Explicit names are supported only when a visible unit supplies
            -- matching full identity. Never silently substitute current target.
            local named=unit and Resolve(Name(unit))
            Challenge(named and named.guid and named or nil,"outgoing","unclassified")
        end
    end)
end
-- The explicit widget click is the only ranked outgoing origin. Native /duel
-- and unit-menu actions are observed by the same hook without this token.
function D.GetChallengeRange(expectedGuid)
    -- CheckInteractDistance is combat restricted. pcall cannot prevent a
    -- native blocked-action event: reject before invoking the API.
    if type(api.inCombat)~="function" then return nil,"Duel range unavailable" end
    local okCombat,combat=pcall(api.inCombat)
    if not okCombat or Plain(combat)~=false then return nil,"Duel range unavailable" end
    local id,me=Identity("target"),Identity("player")
    if not id or not me or not id.guid or id.guid==me.guid or (expectedGuid and id.guid~=expectedGuid) then
        return nil,"Select another player"
    end
    if type(api.interactDistance)~="function" then return nil,"Duel range unavailable" end
    local ok,v=pcall(api.interactDistance,"target",3)
    if not ok then return nil,"Duel range unavailable" end
    v=Plain(v)
    if v==true or v==1 then return true end
    if v==false or v==0 then return false,"Move closer to target" end
    return nil,"Duel range unavailable"
end
-- One preflight for both HUD presentation and the explicit widget click.
-- Unknown or restricted combat state is not evidence that the target is free.
function D.GetAliveAvailability(expectedGuid)
    local player=Dead("player")
    if player==true then return false,"You must be alive","player_dead" end
    if player~=false then return nil,"Your life status unavailable","player_life_unknown" end
    local id=Identity("target")
    if not id or not id.guid or expectedGuid and id.guid~=expectedGuid then return nil,"Select another player","target_changed" end
    local target=Dead("target")
    if target==true then return false,"Opponent is dead","target_dead" end
    if target~=false then return nil,"Opponent life status unavailable","target_life_unknown" end
    return true
end
function D.GetChallengeAvailability(expectedGuid)
    local alive,reason,code=D.GetAliveAvailability(expectedGuid)
    if alive~=true then return alive,reason,code end
    -- Only the six original Forever capital maps are preblocked. Do not
    -- infer restrictions from resting, sanctuary, parent maps or a Retail
    -- city name: designated dueling areas can share those properties.
    local id,key=CurrentArea()
    local now=refusedArea and Now()
    if ns.Client.Kind()=="forever" and classicCapitals[id] or
        key and key==refusedArea and now and now<refusedUntil then
        return false,AreaReason(),"area_restricted"
    end
    local inRange,rangeReason=D.GetChallengeRange(expectedGuid)
    if inRange~=true then return inRange,rangeReason,"range" end
    if type(api.unitCombat)~="function" then return nil,"Player combat status unavailable","target_combat_unknown" end
    local ok,value=pcall(api.unitCombat,"target")
    if not ok then return nil,"Player combat status unavailable","target_combat_unknown" end
    value=Plain(value)
    if value==true then return false,"Player is in combat","target_combat" end
    if value~=false then return nil,"Player combat status unavailable","target_combat_unknown" end
    return true
end
function D.DismissUnconfirmed()
    local c=challenge
    if c and c.direction=="outgoing" and not c.requestConfirmed and not active then
        ClearAttempt(c,"request_dismissed");return true
    end
    return false
end
local function LaunchWidgetChallenge(ranked,expectedGuid,session,round)
    if api.scope~="LOCAL" or state~="idle" or not capabilities.outgoing or
        type(_G.StartDuel)~="function" or widgetLaunch then return false,"unavailable" end
    local id=Identity("target")
    if not id or not id.guid or id.guid~=expectedGuid then return false,"target_changed" end
    if type(InCombatLockdown)=="function" then
        local ok,v=pcall(InCombatLockdown)
        if not ok or Plain(v)~=false then return false,"combat" end
    end
    local available,_,why=D.GetChallengeAvailability(expectedGuid)
    if available~=true then return false,why end
    local series=ns.ShowdownSession
    if session then
        local assigned,assignedRound
        if series then assigned,assignedRound=series.CanAssign(expectedGuid,"outgoing",true)end
        if ranked or assigned~=session or assignedRound~=round or tournamentLease then return false,"showdown_not_ready" end
    elseif series and series.IsEngaged() then return false,"showdown_active" end
    if ranked and (tournamentLease or ns.TournamentSession and ns.TournamentSession.IsActive()
        or not ns.CompetitiveLifecycle or not ns.CompetitiveLifecycle.RankedAvailability(expectedGuid)) then
        return false,"ranked_unavailable"
    end
    local _,area=CurrentArea()
    widgetArea=area
    widgetLaunch={guid=expectedGuid,ranked=ranked==true,showdownSession=session,showdownRound=round}
    -- Call the currently hooked global, not the pre-hook local reference.
    local ok,v=pcall(_G.StartDuel,"target",true)
    widgetLaunch=nil
    if not ok or Plain(v)==false then
        D.DismissUnconfirmed();return false,"native_refused"
    end
    if not challenge or challenge.direction~="outgoing" then
        return false,reason=="request_refused" and "native_refused" or "not_observed"
    end
    if session and (challenge.duelMode~="showdown" or challenge.showdownSession~=session or challenge.showdownRound~=round) then
        return false,"showdown_not_observed"
    end
    return true
end
function D.LaunchWidgetChallenge(ranked,expectedGuid)
    return LaunchWidgetChallenge(ranked,expectedGuid)
end
function D.LaunchShowdownChallenge(expectedGuid,session,round)
    if type(session)~="string" or type(round)~="number" then return false,"showdown_not_ready"end
    return LaunchWidgetChallenge(false,expectedGuid,session,round)
end
-- No automatic actions and no hooks to combat-state events. Actual finish
-- evidence and the localized result line, not combat, decide the outcome.
Publish("idle","detector_ready")

return D
end

local live = BuildDetector(ns,{
    scope="LOCAL", GetTime=GetTime, CreateFrame=CreateFrame, C_Timer=C_Timer,
    hooksecurefunc=hooksecurefunc, StartDuel=StartDuel, issecretvalue=issecretvalue,
    canaccessvalue=canaccessvalue,issecrettable=issecrettable,
    countdown=DUEL_COUNTDOWN, knockout=DUEL_WINNER_KNOCKOUT, retreat=DUEL_WINNER_RETREAT,
    inCombat=InCombatLockdown,interactDistance=CheckInteractDistance,unitCombat=UnitAffectingCombat,unitLevel=UnitLevel,unitDead=UnitIsDeadOrGhost,requested=ERR_DUEL_REQUESTED,cancelled=ERR_DUEL_CANCELLED,
    mapID=C_Map and C_Map.GetBestMapForUnit,subZone=GetSubZoneText,noDueling=SPELL_FAILED_NO_DUELING,
    requestErrors={ERR_OUT_OF_RANGE,ERR_TOO_FAR_TO_INTERACT,ERR_UNIT_NOT_FOUND,ERR_GENERIC_NO_TARGET,
        ERR_INVALID_ATTACK_TARGET,ERR_PLAYER_DEAD,ERR_CLIENT_LOCKED_OUT,ERR_DUEL_IN_PROGRESS,
        SPELL_FAILED_TARGET_DUELING},
    -- These messages can also originate from ordinary spell attempts, so
    -- use them only within the explicit synchronous native widget call.
    launchErrors={SPELL_FAILED_TARGET_AFFECTING_COMBAT,SPELL_FAILED_TARGET_IN_COMBAT},
})
ns.DuelDetection=live

-- Only this explicitly simulated constructor is exposed. No caller can
-- dispatch fake signals into the live instance or replace the real APIs.
function live.NewSandbox(kind, currentLocale, missing)
    if kind~="forever" and kind~="retail" then return nil end
    local clock, timers, hooks = 0, {}, {}
    local targetCombat=false
    local dead={player=false,target=false}
    local inRange=true
    local hidden={}
    local frame={events={},scripts={}}
    function frame:RegisterEvent(event)
        if event==missing then error("SIMULATED unavailable event") end
        self.events[event]=true
    end
    function frame:UnregisterAllEvents() self.events={} end
    function frame:SetScript(key,fn) self.scripts[key]=fn end
    local sep=kind=="forever" and " " or "-"
    local people={
        player={fullName="TestAlpha"..sep.."Home",guid="SIMULATED-1"},
        target={fullName="TestBeta"..sep.."Other",guid="SIMULATED-2"},
    }
    local formats={
        countdown="Duel starting: %d",
        knockout="%1$s has defeated %2$s in a duel",
        retreat="%2$s has fled from %1$s in a duel",
    }
    if currentLocale then
        formats.countdown=DUEL_COUNTDOWN
        formats.knockout=DUEL_WINNER_KNOCKOUT
        formats.retreat=DUEL_WINNER_RETREAT
    end
    local fakeNS={
        RuntimeSafety=ns.RuntimeSafety,
        Client={Kind=function() return kind end,IsSupported=function() return true end,
            IsForever=function() return kind=="forever" end},
        Group={ReadPlayerIdentity=function(unit) return people[unit] end},
    }
    local d=BuildDetector(fakeNS,{
        scope="SIMULATED",GetTime=function() return clock end,
        CreateFrame=function() return frame end,
        C_Timer={After=function(delay,fn)
            timers[#timers+1]={at=clock+delay,fn=fn}
        end},
        hooksecurefunc=function(key,fn) hooks[key]=fn end,
        StartDuel=function() error("SIMULATED action forbidden") end,
        issecretvalue=function(v) return v==hidden end,
        countdown=formats.countdown,knockout=formats.knockout,retreat=formats.retreat,
        inCombat=function()return false end,
        interactDistance=function()return inRange end,
        unitCombat=function()return targetCombat end,
        unitDead=function(unit)return dead[unit] end,
        requested="SIMULATED request acknowledged",
        requestErrors={"SIMULATED target already dueling"},
    })
    local box={detector=d,people=people,hidden=hidden,formats=formats}
    function box.SetTargetCombat(value) targetCombat=value end
    function box.SetDead(unit,value)dead[unit]=value end
    function box.SetInRange(value) inRange=value end
    function box.Fire(event,value)
        if frame.events[event] and frame.scripts.OnEvent then
            frame.scripts.OnEvent(frame,event,value)
        end
    end
    function box.Outgoing(unit)
        local callback=hooks.StartDuel
        if callback then callback(unit) end
    end
    function box.Advance(seconds)
        local untilTime=clock+seconds
        while true do
            local best
            for i,job in ipairs(timers) do
                if job.at<=untilTime and (not best or job.at<timers[best].at) then best=i end
            end
            if not best then break end
            local job=table.remove(timers,best)
            clock=job.at
            job.fn()
        end
        clock=untilTime
    end
    return box
end
