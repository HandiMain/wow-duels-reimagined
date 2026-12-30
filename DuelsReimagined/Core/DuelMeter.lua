local _,ns=...
-- Result estimates and optional detailed diagnosis. No direct storage,
-- communication, in-combat queries, CVars or Blizzard resets.
local function Build(api,detector,client)
    local R={}
    local active,frame,timer,last,automaticRemove,lastAutomatic,automaticBuild
    local automaticStatus="Not initialized"
    local WAIT,ATTEMPTS,RECOVERY=1,5,15
    local kinds={"DamageDone","DamageTaken","HealingDone","Absorbs","EnemyDamageTaken"}
    local totalsOnly={"DamageDone","DamageTaken","HealingDone"}
    local Safety=ns.RuntimeSafety
    local function Plain(v,kind)return Safety.Plain(v,api,kind)end
    local function Read(fn,kind,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if ok then return Plain(v,kind) end
    end
    local function Field(t,k,kind)
        local ok,v=Safety.Field(t,k,api)
        if ok and type(v)==kind then return v end
    end
    local function Number(v,max)
        if type(v)=="number" and v==v and v>=0 and v<=max then return v end
    end
    local function Length(t,limit)return Safety.Length(t,limit,api)end
    local function Clock()return Number(Read(api.GetTime,"number"),1e12)end
    local function ClearCombat()
        return Read(api.InCombatLockdown,"boolean")==false and Read(api.UnitAffectingCombat,"boolean","player")==false
    end
    local function OpenWorld()
        return Read(api.IsInInstance,"boolean")==false and Read(api.IsInGroup,"boolean")==false
    end
    local function Meter()
        local m=Plain(api.C_DamageMeter,"table")
        if not m or type(m.GetAvailableCombatSessions)~="function" or type(m.GetCombatSessionFromID)~="function"
            or Read(m.IsDamageMeterAvailable,"boolean")~=true then return nil end
        return m
    end
    local function EnumValue(name)
        return Field(Field(api.Enum,"DamageMeterType","table"),name,"number")
    end
    -- Check capability again for each capture. Identical API names on
    -- different clients do not guarantee that returned numbers are readable.
    local function AutomaticShape()
        local m=Plain(api.C_DamageMeter,"table")
        if not m then return false end
        for _,name in ipairs({"IsDamageMeterAvailable","GetAvailableCombatSessions","GetCombatSessionFromID"}) do
            if not Field(m,name,"function") then return false end
        end
        local seen={}
        for _,name in ipairs(totalsOnly) do
            local value=Number(EnumValue(name),2147483647)
            if value==nil or value%1~=0 or seen[value] then return false end
            seen[value]=true
        end
        return true
    end
    local function Sessions(m)
        if not ClearCombat() or not OpenWorld() then return nil end
        local list=Read(m.GetAvailableCombatSessions,"table")
        local count=Length(list,128);if count==nil then return nil end
        local map={}
        for i=1,count do
            local entry=Field(list,i,"table")
            local id=Number(Field(entry,"sessionID","number"),9007199254740991)
            if not id or id%1~=0 or map[id]~=nil then return nil end
            local seconds=Number(Field(entry,"durationSeconds","number"),86400)
            map[id]=seconds or false
        end
        return map,count
    end
    local function ShowNumber(v)
        if v==nil or v==false then return "unavailable" end
        return string.format("%.2f",v)
    end
    local function Diff(before,after)
        local new,changed,removed={},{},0
        for id,d in pairs(after)do
            if before[id]==nil then new[#new+1]=id
            elseif before[id]~=d then changed[#changed+1]=id end
        end
        for id in pairs(before)do if after[id]==nil then removed=removed+1 end end
        table.sort(new);table.sort(changed)
        local id,kind
        if #new==1 and #changed==0 then id,kind=new[1],"NEW"
        elseif #new==0 and #changed==1 then id,kind=changed[1],"REUSED"
        elseif #new+#changed>0 then kind="AMBIGUOUS"
        else kind="NO CHANGE" end
        return id,kind,#new,#changed,removed
    end
    -- Exact GUID comparisons only for source identity. Target details have
    -- names, not GUIDs; exact name match is reported as evidence, not proof.
    local function Identity(t)
        return Field(t,"guid","string"),Field(t,"display","string")
    end
    local SpellDetails=ns.MeterDiagnosticAdapter and
        ns.MeterDiagnosticAdapter(Plain,Field,Number,Length,Read,ShowNumber,ClearCombat,OpenWorld)
    local function Inspect(m,id,name,a)
        local kind=EnumValue(name)
        if kind==nil then return name..": enum unavailable" end
        if not ClearCombat() or not OpenWorld() then return name..": read canceled" end
        local data=Read(m.GetCombatSessionFromID,"table",id,kind)
        local sources=Field(data,"combatSources","table")
        local n=Length(sources,128)
        if n==nil then return name..": sources unavailable" end
        local own,peer,ownCount,peerCount,other,unknown,otherPlayers=nil,nil,0,0,0,0,0
        for i=1,n do
            local source=Field(sources,i,"table")
            local mine=Field(source,"isLocalPlayer","boolean")
            local guid=Field(source,"sourceGUID","string")
            if (mine==true and (not a.meGuid or not guid or guid==a.meGuid))
                or (mine==nil and guid and guid==a.meGuid) then
                ownCount=ownCount+1;own=source
            elseif mine==false and a.peerGuid and guid==a.peerGuid then
                peerCount=peerCount+1;peer=source
            elseif mine==false and guid and (not a.meGuid or guid~=a.meGuid) then
                other=other+1
                -- Unit type is not ownership. A second readable player is
                -- a reason to reject the isolated duel estimate, not a pet.
                if guid:sub(1,7)=="Player-" then otherPlayers=otherPlayers+1 end
            else unknown=unknown+1 end
        end
        local ownAmount=ownCount==1 and Number(Field(own,"totalAmount","number"),1e15) or nil
        local category=Number(Field(data,"totalAmount","number"),1e15)
        local emptyZero=n==0 and category==0
        -- A single source cannot exceed the entire same-session category.
        -- Wait for the next sample, without dropping other readable stats.
        if a.automatic and ownAmount and category and ownAmount>category then
            a.mismatch=name.." "..ShowNumber(ownAmount).." > "..ShowNumber(category)
            ownAmount=nil
        end
        local peerAmount=peerCount==1 and Number(Field(peer,"totalAmount","number"),1e15) or nil
        local seconds=Number(Field(data,"durationSeconds","number"),86400)
        local line=string.format("%s: sources %d; own %d (%s); peer GUID %d (%s); other %d; unknown %d; duration %s",
            name,n,ownCount,ShowNumber(ownAmount),peerCount,ShowNumber(peerAmount),other,unknown,ShowNumber(seconds))
        if name=="EnemyDamageTaken" then line=line.."; other players "..otherPlayers end
        local counts
        if not a.automatic and SpellDetails and ownCount==1 then
            local details
            details,counts=SpellDetails(m,id,kind,own,a)
            line=line.."; "..details
        end
        return line,{emptyZero=emptyZero,own=ownAmount,peer=peerAmount,ownCount=ownCount,peerCount=peerCount,other=other,unknown=unknown,seconds=seconds,
            peerNames=counts and counts.peerNames or 0,otherPlayers=otherPlayers}
    end
    -- A fresh, stable isolated meter segment is still meter evidence, not
    -- proof of duel-only attribution. Only the settled totals can be passed
    -- to the exact local Combat Review as explicitly marked estimates.
    local function Candidate(a,id,kind,duration,rows)
        if kind~="NEW" then return nil,"session not fresh" end
        if a.starts~=1 or a.ends~=1 then return nil,"combat boundary mismatch" end
        if not a.meGuid then return nil,"player identity unavailable" end
        -- The native segment ends at combat release, not at DUEL_FINISHED.
        -- Compare with observed boundaries, never an arbitrary duration pad.
        local span=a.combatStarted and a.combatEnded and Number(a.combatEnded-a.combatStarted,86400)
        if not a.elapsed or not span or not a.finishedAt or not a.recoveryUntil
            or a.combatEnded>a.recoveryUntil or a.combatStarted<a.started then
            return nil,"combat timing unavailable or outside recovery window"
        end
        if type(duration)~="number" or duration<=0 or duration>span+1 then return nil,"duration outside observed combat window" end
        -- One local total per category. DamageDone includes all targets.
        -- Never sum other sources or infer zero from an empty list.
        local function Own(row)
            if not row or row.seconds~=duration then return end
            if row.ownCount==1 then return row.own end
            -- Missing rows alone are inconclusive. Require an explicit
            -- zero for the entire, independently readable meter category.
            if row.emptyZero then return 0 end
        end
        local d,t,h=Own(rows.DamageDone),Own(rows.DamageTaken),Own(rows.HealingDone)
        if d==nil and t==nil and h==nil then return nil,"no readable local totals" end
        local mixed=false
        if a.peerGuid then
            for _,row in pairs(rows) do if (row.otherPlayers or 0)>0 then mixed=true end end
        end
        return {id=id,seconds=duration,damage=d,taken=t,healing=h,mixed=mixed}
    end
    local function StableTotals(previous,current)
        if not previous or not current or previous.id~=current.id or previous.seconds~=current.seconds then return end
        local totals={}
        for _,key in ipairs({"damage","taken","healing"}) do
            if current[key]==previous[key] then totals[key]=current[key] end
        end
        if next(totals) then
            if previous.mixed or current.mixed then totals.mixed=true end
            return totals
        end
    end
    local function CancelTimer()
        local t=timer;timer=nil
        if t then pcall(function()t:Cancel()end) end
    end
    local function Finish(reason)
        local a=active;if not a then return end
        active=nil;CancelTimer()
        if frame then frame:UnregisterAllEvents() end
        if a.remove then pcall(a.remove) end
        local report={"S24 METER RESEARCH — NOT VERIFIED DUEL STATISTICS", "Client: "..a.client,
            "Result: "..reason.."; outcome "..(a.outcome or "not observed"),
            "Detector: "..(a.kind or "not observed").." / "..(a.direction or "not observed"),
            "Duel elapsed including countdown: "..ShowNumber(a.elapsed).."; combat starts/ends "..a.starts.."/"..a.ends,
            "Observed combat span: "..ShowNumber(a.combatStarted and a.combatEnded and a.combatEnded-a.combatStarted)
                .."; post-duel combat tail: "..ShowNumber(a.finishedAt and a.combatEnded and math.max(0,a.combatEnded-a.finishedAt)),
            "Opponent GUID at countdown: "..(a.peerGuid and "readable" or "unavailable").."; player GUID: "..(a.meGuid and "readable" or "unavailable"),
            "Baseline sessions: "..(a.baselineCount or "unavailable").."; attempts "..#a.attempts.."/"..ATTEMPTS}
        for _,v in ipairs(a.attempts)do report[#report+1]=v end
        if a.mismatch then report[#report+1]="Source above category: "..a.mismatch end
        if a.detail then report[#report+1]="Latest candidate session ONLY (not assigned to the duel):";for _,v in ipairs(a.detail)do report[#report+1]=v end end
        report[#report+1]="No names, GUIDs or spell IDs exported. Missing rows are not zero."
        last=table.concat(report,"\n")
        if a.done then
            local totals
            if reason=="Bounded reads finished; attribution not verified" and a.automatic then
                totals=a.stable
            end
            -- Deliver independently of whether the result banner is still open.
            if api==_G and a.automatic and ns.CombatReviewMetrics and ns.CombatReviewMetrics.Deliver then
                pcall(ns.CombatReviewMetrics.Deliver,a.cycle,a.meGuid,a.outcome,automaticBuild,totals)
            end
            local ok,shown,why=pcall(a.done,reason,a.cycle,totals)
            if a.automatic then
                automaticStatus=totals and (not ok and "Result callback failed" or shown==true and "Meter values delivered" or "Values recovered; "..(type(why)=="string" and why or "result delivery unconfirmed"))
                    or "No values delivered: "..reason.."; "..(a.candidateReason or (a.candidate and "final samples unstable" or "no eligible sample"))
                last=last.."\nAutomatic display: "..automaticStatus
            end
        end
    end
    local function Schedule(seconds,fn)
        CancelTimer()
        local a=active
        local t
        local ok,value=pcall(api.C_Timer.NewTimer,seconds,function()
            if active~=a or timer~=t then return end
            timer=nil
            local good=pcall(fn)
            if not good then Finish("Probe read failed safely") end
        end)
        if not ok or not value then Finish("Timer unavailable");return false end
        t=value;timer=t;return true
    end
    local function Attempt()
        local a=active;if not a or not a.outcome then return end
        if not ClearCombat() or not OpenWorld() then Finish("Combat or world state changed");return end
        local m=Meter()
        local sessions,count
        if a.automatic and not AutomaticShape() then Finish("Meter API changed during capture");return end
        if m then sessions,count=Sessions(m) end
        local detail={}
        local line,candidate,rejection
        if sessions then
            local id,kind,new,changed,removed=Diff(a.baseline,sessions)
            line=string.format("%s; sessions %d; new/changed/removed %d/%d/%d",kind,count,new,changed,removed)
            if id then
                line=line.."; candidate ID "..string.format("%.0f",id).."; duration "..ShowNumber(sessions[id])
                local rows={}
                for _,name in ipairs(a.automatic and totalsOnly or kinds)do
                    local text,row=Inspect(m,id,name,a);detail[#detail+1]=text;rows[name]=row
                end
                if a.automatic then candidate,rejection=Candidate(a,id,kind,sessions[id],rows) end
            end
        else line="Session list unavailable" end
        a.attempts[#a.attempts+1]="Attempt "..(#a.attempts+1)..": "..line
        a.detail=#detail>0 and detail or nil
        a.stable=StableTotals(a.candidate,candidate);a.candidate=candidate
        local early=false
        if a.automatic then
            a.candidateReason=rejection or (not candidate and "no eligible session" or nil)
            a.attempts[#a.attempts]=a.attempts[#a.attempts].."; display gate: "..(a.candidateReason or (a.stable and "stable" or "waiting for stable sample"))
            -- A missing or zero category can fill in late. Only finish early
            -- for three complete, positive, identical readings.
            local settled=a.stable and (a.stable.damage or 0)>0 and (a.stable.taken or 0)>0 and (a.stable.healing or 0)>0
            a.stableCount=settled and (a.stableCount or 1)+1 or 1
            local span=a.combatStarted and a.combatEnded and Number(a.combatEnded-a.combatStarted,86400)
            early=settled and a.stableCount>=3 and span~=nil and math.abs(candidate.seconds-span)<=1
            if early and #a.attempts<ATTEMPTS then a.attempts[#a.attempts]=a.attempts[#a.attempts].."; early stable completion" end
        end
        if early or #a.attempts>=ATTEMPTS then Finish("Bounded reads finished; attribution not verified")
        else
            -- Positive totals can settle by second two. Preserve the final
            -- reads at seconds four and five for late healing or missing rows.
            local interval=a.automatic and ({.75,.75,2,1})[#a.attempts] or WAIT
            Schedule(interval,Attempt)
        end
    end
    local function ReadyToRead()
        local a=active
        if not a or not a.outcome or a.reading then return end
        local now=Clock()
        if not now or not a.recoveryUntil or now>a.recoveryUntil then Finish("Combat did not end in the recovery window");return end
        if ClearCombat() and OpenWorld() then
            a.reading=true;Schedule(a.automatic and .5 or WAIT,Attempt)
        elseif a.ends==1 and now<a.recoveryUntil then
            -- Combat flags may lag the event or the result. Recheck flags
            -- only, inside the existing deadline, on the same single timer.
            local wait=a.flagWait or .15
            a.flagWait=math.min(1,wait*2)
            Schedule(math.min(wait,a.recoveryUntil-now),ReadyToRead)
        else Schedule(math.max(0,a.recoveryUntil-now),function()Finish("Combat did not end in the recovery window")end) end
    end
    local function Observe(s)
        local a=active
        if not a or not s or s.scope~="LOCAL" then return end
        if a.automatic and a.outcome and (s.challenge or s.active) then Finish("Another duel started");return end
        if not a.cycle and s.state=="accepted" and s.active then
            local duel=s.active
            -- Native outgoing calls are deliberately unclassified by the
            -- detector. Allow that observed origin for research only; the
            -- result gate and exact review identity check still apply.
            local ordinary=duel.kind=="standard" or (duel.kind=="unclassified" and duel.direction=="outgoing")
            if not ordinary or duel.duelMode=="tournament" or duel.tournamentSession or duel.duelMode=="showdown" or duel.showdownSession then
                Finish("Not a standard open-world research duel");return
            end
            if not ClearCombat() or not OpenWorld() then Finish("Countdown began in unsafe state");return end
            local m=Meter()
            if not m then Finish("Meter not available at countdown");return end
            a.baseline,a.baselineCount=Sessions(m)
            if not a.baseline then Finish("Baseline session list unreadable");return end
            a.cycle=duel.id;a.started=Clock();a.kind=duel.kind
            a.direction=duel.direction=="outgoing" and "outgoing" or duel.direction=="incoming" and "incoming" or "unknown"
            a.meGuid,a.meName=Identity(duel.player)
            a.peerGuid,a.peerName=Identity(duel.opponent)
            if not a.started then Finish("Clock unavailable");return end
            Schedule(a.automatic and 1800 or 180,function()Finish("Research duel timed out")end)
        elseif a.cycle and s.active and s.active.id~=a.cycle then Finish("Another duel started")
        elseif a.cycle and not a.outcome and s.state=="idle" and s.last and s.last.id==a.cycle then
            local result=s.last
            if not result.finishObserved or not result.outcomeObserved or result.conflict or result.reason=="world_transition"
                or result.kind=="death_duel" or result.duelMode=="tournament" or result.tournamentSession
                or result.duelMode=="showdown" or result.showdownSession then
                Finish("Duel result incomplete");return
            end
            local outcome=Plain(result.outcome,"string")
            if outcome~="won" and outcome~="lost" and outcome~="fled" and outcome~="they_fled" then Finish("Outcome not supported");return end
            a.outcome=outcome
            local now=Clock();a.finishedAt=now;a.elapsed=now and Number(now-a.started,86400) or nil
            a.recoveryUntil=now and now+RECOVERY or nil
            ReadyToRead()
        end
    end
    local function Event(_,event)
        local a=active;if not a then return end
        if event=="DAMAGE_METER_RESET" then Finish("Meter reset during research")
        elseif event=="PLAYER_DEAD" then Finish("Player died during capture")
        elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGOUT" then Finish("World transition")
        elseif event=="GROUP_ROSTER_UPDATE" and not OpenWorld() then Finish("Group state changed")
        elseif event=="PLAYER_REGEN_DISABLED" then
            if not a.cycle or a.outcome then Finish("New combat outside tracked duel")
            else a.starts=a.starts+1;if a.starts==1 then a.combatStarted=Clock() end end
        elseif event=="PLAYER_REGEN_ENABLED" then
            if a.cycle then a.ends=a.ends+1;if a.ends==1 then a.combatEnded=Clock() end end
            if a.outcome then ReadyToRead() end
        end
    end
    function R.IsActive()return active~=nil end
    function R.IsCollecting(cycle)return active~=nil and active.automatic==true and active.cycle==cycle end
    -- A single presentation watchdog covers combat recovery and all reads.
    function R.GetPresentationWaitLimit()return RECOVERY+WAIT*ATTEMPTS+1 end
    function R.GetAutomaticStatus()return automaticStatus end
    function R.CanRead()
        if not ClearCombat() or not OpenWorld() then return false,"Leave combat, your group and any instance first." end
        if not AutomaticShape() then return false,"This client lacks a required meter function or category." end
        local m=Meter()
        if not m then return false,"Blizzard's damage meter is unavailable or disabled." end
        if not Sessions(m) then return false,"WoW did not provide a readable list of fights." end
        return true
    end
    function R.Stop()if active then Finish("Stopped by player")end end
    function R.GetReport()
        if active then return "S24 meter research active. Complete the real duel and leave combat." end
        return last
    end
    function R.GetDiagnosticResources()
        return {subscriptions=active and active.remove and 1 or 0,timers=timer and 1 or 0}
    end
    local function Start(done,snapshot)
        if active then return false,"Research already active." end
        local kind=client()
        if kind~="retail" and kind~="forever" then return false,"Client unsupported." end
        if not ClearCombat() or not OpenWorld() then return false,"Start outside combat, ungrouped and outside instances." end
        if snapshot and not AutomaticShape() then return false,"Meter API or enums unavailable." end
        if not Meter() then return false,"Blizzard's damage meter is unavailable or disabled." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        local s=snapshot or detector.GetSnapshot()
        if not s or s.scope~="LOCAL" or (not snapshot and s.state~="idle") then return false,"Start before challenging someone." end
        last=nil;active={client=kind,starts=0,ends=0,attempts={},done=done,automatic=snapshot~=nil}
        local ok=pcall(function()
            if not frame then
                frame=api.CreateFrame("Frame")
                frame:SetScript("OnEvent",function(...)local good=pcall(Event,...);if not good then Finish("Event read failed safely")end end)
            end
            for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","DAMAGE_METER_RESET","PLAYER_DEAD","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","GROUP_ROSTER_UPDATE"})do frame:RegisterEvent(e) end
            if not snapshot then active.remove=detector.Subscribe(function(v)local good=pcall(Observe,v);if not good then Finish("Detector read failed safely")end end) end
        end)
        if not ok then Finish("Probe setup unavailable");return false,"Research event setup unavailable." end
        if not Schedule(180,function()Finish("No duel started within research window")end) then return false,"Timer unavailable." end
        if snapshot then Observe(snapshot) end
        return true,"Research armed for one normal duel. Do not reset the damage meter or enter other combat."
    end
    if SpellDetails then function R.Arm(done)return Start(done,nil)end end
    -- Require the known Forever build and recheck all meter APIs at capture.
    -- The explicit diagnostic command still takes precedence.
    function R.EnableAutomatic(done)
        if automaticRemove then return true end
        local kind=client()
        local forever=kind=="forever" and (ns.Client.ForeverMeterTrial==true or ns.Client.CombatReviewEnabled==true)
        if (kind~="retail" and not forever) or type(done)~="function" then
            automaticStatus="Unsupported client or callback";return false
        end
        local ok,version,build,_,interface=pcall(api.GetBuildInfo)
        local buildText=ok and Plain(build,"string")
        local buildNumber=buildText and buildText:match("^%d+$") and tonumber(buildText)
        local patch=ok and Plain(version,"string")
        local toc=ok and Plain(interface,"number")
        local supported=forever and patch=="1.60.1" and toc==16001 and buildText=="71619"
            or kind=="retail" and patch=="12.1.7" and toc==120107 and buildNumber
                and buildNumber>=71423 and buildNumber<=2147483647
        if not supported then
            automaticStatus="Unsupported game version or interface";return false
        end
        automaticBuild=buildText
        automaticStatus=AutomaticShape() and "Ready for next eligible duel" or "Waiting for compatible meter APIs"
        automaticRemove=detector.Subscribe(function(v)
            local good=pcall(function()
                if active then
                    if not active.automatic then return end
                    Observe(v)
                    if active then return end
                end
                if not v or v.scope~="LOCAL" or v.state~="accepted" or not v.active or v.active.id==lastAutomatic then return end
                last=nil
                if ns.Settings and ns.Settings.Get("showCombatTotals")==false then automaticStatus="Combat totals turned off";return end
                lastAutomatic=v.active.id
                automaticStatus="Starting automatic meter capture"
                local started,why=Start(done,v)
                if not started then automaticStatus="Capture skipped: "..(why or "unavailable") end
            end)
            if not good then
                if active and active.automatic then Finish("Detector read failed safely")
                else automaticStatus="Automatic detector callback failed" end
            end
        end)
        return true
    end
    return R
end
ns.DuelMeter=Build(_G,ns.DuelDetection,ns.Client.Kind)
if ns.MeterDiagnosticAdapter then
    ns.DuelMeterResearch=ns.DuelMeter
    ns.DuelMeterResearch.NewProbe=Build
end
