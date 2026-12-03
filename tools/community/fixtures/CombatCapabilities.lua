local _,ns=...
-- Temporary opt-in diagnostic: bounded spell event examples, not a combat recorder or coach.
local function Build(api,detector,client,saveCompleted,readSaved)
    local P={}
    local frame=api.CreateFrame("Frame")
    local current,report,unsubscribe,timer,castTicker
    local function Access(v)
        if type(api.issecretvalue)=="function" then
            local ok,secret=pcall(api.issecretvalue,v)
            if not ok or secret~=false then return false end
        end
        if type(api.canaccessvalue)=="function" then
            local ok,allowed=pcall(api.canaccessvalue,v)
            if not ok or allowed~=true then return false end
        end
        return true
    end
    local function Read(fn,expected,...)
        if type(fn)~="function" then return "missing" end
        local ok,v=pcall(fn,...)
        if not ok then return "error" end
        if not Access(v) then return "restricted" end
        if type(v)~=expected then return "unavailable" end
        return "readable",v
    end
    -- Guard each container and field independently; never index or iterate secret tables.
    local function Field(t,k,expected)
        if not Access(t) then return "restricted" end
        if type(t)~="table" then return "unavailable" end
        local ok,v=pcall(function()return t[k]end)
        if not ok then return "error" end
        if not Access(v) then return "restricted" end
        if type(v)~=expected then return "unavailable" end
        return "readable",v
    end
    local function Count(label,status)
        local c=report.detail[label] or {};report.detail[label]=c
        c[status]=(c[status] or 0)+1
    end
    local events={"UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_FAILED_QUIET",
        "UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_EMPOWER_START","UNIT_SPELLCAST_EMPOWER_STOP"}
    local eventSet={};for _,e in ipairs(events) do eventSet[e]=true end
    local function Opponent(unit)
        if unit~="target" or not current.peer then return false end
        local status,guid=Read(api.UnitGUID,"string",unit)
        return status=="readable" and guid==current.peer
    end
    local function Finite(v)
        return type(v)=="number" and v==v and v>-math.huge and v<math.huge
    end
    -- Only public, accessible fields of cast-bar queries; absence is not a cast.
    local function CastBars()
        if not current or not current.cycle or current.finished then return end
        if report.barSamples>=1500 then return end
        report.barSamples=report.barSamples+1
        if not Opponent("target") then Count("cast bar target","not matched");return end
        Count("cast bar target","matched")
        for _,def in ipairs({{"cast",api.UnitCastingInfo,9},{"channel",api.UnitChannelInfo,8}}) do
            local prefix="opponent bar "..def[1].." "
            if type(def[2])~="function" then Count(prefix.."query","missing")
            else
                local ok,name,display,icon,startMS,endMS,a,b,c,d=pcall(def[2],"target")
                local id
                if def[3]==9 then id=d else id=c end
                if not ok then Count(prefix.."query","error")
                elseif not Access(name) then Count(prefix.."query","restricted")
                elseif name==nil then Count(prefix.."query","empty")
                elseif type(name)~="string" then Count(prefix.."query","unavailable")
                else
                    Count(prefix.."query","readable")
                    local function Check(field,v,expected)
                        local state=not Access(v) and "restricted" or type(v)~=expected and "unavailable" or "readable"
                        Count(prefix..field,state);return state=="readable"
                    end
                    local idOK=Check("spell ID",id,"number")
                    Check("icon",icon,"number")
                    local startOK=Check("start ms",startMS,"number")
                    local endOK=Check("end ms",endMS,"number")
                    -- Do not deduplicate observations using a restricted field.
                    if idOK and startOK and Finite(id) and id>=0 and id<=2147483647 and id==math.floor(id) and Finite(startMS) then
                        local key=def[1]..":"..tostring(id)..":"..tostring(startMS)
                        if current.lastBar[def[1]]~=key then
                            current.lastBar[def[1]]=key
                            report.barDistinct=report.barDistinct+1
                            if #report.barExamples<12 then
                                local label=name:gsub("[%c|]"," "):sub(1,64)
                                local relative=current.started and startMS/1000-current.started
                                local duration=endOK and Finite(endMS) and endMS>=startMS and (endMS-startMS)/1000
                                report.barExamples[#report.barExamples+1]=string.format("%s | %s | spell %d | %s | duration %s",relative and string.format("%+.2fs",relative) or "time unavailable",def[1],id,label,duration and string.format("%.2fs",duration) or "unavailable")
                            end
                        end
                    end
                end
            end
        end
    end
    -- Temporary five-Hz diagnostic sampling only; no permanent driver.
    local function StopBars()
        if castTicker then castTicker:Cancel();castTicker=nil end
    end
    local function StartBars()
        CastBars()
        if api.C_Timer and type(api.C_Timer.NewTicker)=="function" then
            local ok,t=pcall(api.C_Timer.NewTicker,.2,CastBars)
            if ok and t then castTicker=t;Count("cast bar sampler","started")
            else Count("cast bar sampler","unavailable") end
        else Count("cast bar sampler","missing ticker") end
    end
    local function SpellDetails(id,who,event,castGUID)
        local spell=api.C_Spell or {}
        local status,info=Read(spell.GetSpellInfo,"table",id)
        local ns,name=Field(info,"name","string")
        local is,icon=Field(info,"iconID","number")
        if status~="readable" then ns,is=status,status end
        Count(who.." spell name",ns);Count(who.." spell icon",is)
        local ts,t=Read(api.GetTime,"number")
        Count(who.." event clock",ts)
        local useful=event~="UNIT_SPELLCAST_FAILED" and event~="UNIT_SPELLCAST_FAILED_QUIET"
        local duplicate=false
        -- Only exact repeated event + readable cast GUID; no timing heuristics.
        if useful and Access(castGUID) and type(castGUID)=="string" and #castGUID>0 and #castGUID<=128 then
            local key=who..":"..event..":"..castGUID..":"..id
            if current.eventKeys[key] then duplicate=true
            else
                current.eventKeys[key]=true
                local pos=current.eventKeyPos
                local old=current.eventKeyRing[pos]
                if old then current.eventKeys[old]=nil end
                current.eventKeyRing[pos]=key;current.eventKeyPos=pos%128+1
            end
        end
        if not useful then report.filteredFailed=report.filteredFailed+1
        elseif duplicate then report.filteredDuplicate=report.filteredDuplicate+1
        end
        if useful and not duplicate and #report.timeline<24 then
            local elapsed=ts=="readable" and Finite(t) and current.started and t-current.started or nil
            local label=ns=="readable" and name:gsub("[%c|]"," "):sub(1,80) or "name unavailable"
            report.timeline[#report.timeline+1]=string.format("%s | %s | %s | spell %d | %s | icon %s",
                elapsed and string.format("+%.2fs",elapsed) or "time unavailable",who,event,id,label,
                is=="readable" and tostring(icon) or is)
        elseif useful and not duplicate then report.omitted=report.omitted+1 end
        if who~="player" or event~="UNIT_SPELLCAST_SUCCEEDED" or report.cooldownSamples>=24 then return end
        report.cooldownSamples=report.cooldownSamples+1
        for _,def in ipairs({{"cooldown",spell.GetSpellCooldown,{"startTime","duration"}},
            {"charges",spell.GetSpellCharges,{"currentCharges","maxCharges","cooldownStartTime","cooldownDuration"}}}) do
            local state,data=Read(def[2],"table",id)
            Count(def[1].." response",state)
            if state=="readable" then for _,key in ipairs(def[3]) do Count(def[1].." "..key,Field(data,key,"number")) end end
        end
    end
    local function Auras(unit,update)
        local who=unit=="player" and "player" or "opponent"
        local prefix=who.." aura "
        local predicate=api.C_Secrets and api.C_Secrets.ShouldAurasBeSecret
        if predicate then
            local state,restricted=Read(predicate,"boolean")
            if state~="readable" or restricted then Count(prefix.."payload",restricted and "restricted" or state);return end
        end
        if not Access(update) then Count(prefix.."payload","restricted");return end
        if type(update)~="table" then Count(prefix.."payload","unavailable");return end
        Count(prefix.."payload","readable")
        local fs,full=Field(update,"isFullUpdate","boolean")
        if fs=="readable" and full then Count(prefix.."full update","observed");return end
        for _,def in ipairs({{"addedAuras","added","table"},{"updatedAuraInstanceIDs","updated","number"},{"removedAuraInstanceIDs","removed","number"}}) do
            local state,list=Field(update,def[1],"table")
            if state=="restricted" or state=="error" then Count(prefix..def[2].." list",state) end
            if state=="readable" then
                for i=1,40 do
                    local ok,value=pcall(function()return list[i]end)
                    if not ok then Count(prefix..def[2],"error");break end
                    if not Access(value) then Count(prefix..def[2],"restricted");break end
                    if value==nil then break end
                    if type(value)~=def[3] then Count(prefix..def[2],"unavailable")
                    else
                        Count(prefix..def[2],"readable")
                        if def[2]=="added" then
                            for _,key in ipairs({"spellId","duration","expirationTime"}) do Count(prefix..key,Field(value,key,"number")) end
                            Count(prefix.."isHarmful",Field(value,"isHarmful","boolean"))
                        end
                    end
                end
            end
        end
    end
    -- Baseline and final archived session lists: read-only, no reset, no names/identities retained.
    local function SessionList(stage)
        local meter=api.C_DamageMeter or {}
        local status,rows=Read(meter.GetAvailableCombatSessions,"table")
        Count("meter "..stage.." list",status)
        if status~="readable" then return nil end
        local result={};local complete=true
        for i=1,65 do
            local ok,row=pcall(function()return rows[i]end)
            if not ok or not Access(row) then complete=false;break end
            if row==nil then break end
            if i>64 then complete=false;break end
            local st,id=Field(row,"sessionID","number")
            Count("meter "..stage.." session ID",st)
            if st~="readable" or not Finite(id) or id<0 or id~=math.floor(id) or result[id] then complete=false
            else
                local ds,duration=Field(row,"durationSeconds","number")
                Count("meter "..stage.." session duration",ds)
                result[id]={duration=ds=="readable" and Finite(duration) and duration or nil}
            end
        end
        Count("meter "..stage.." list coverage",complete and "complete" or "partial")
        return complete and result or nil
    end
    -- Diagnostic only: retain bounded, readable own-source totals from the API.
    -- Neither a unique archived ID nor matching duration proves duel ownership.
    local function Amount(status,value)
        if status=="readable" and Finite(value) and value>=0 and value<=1e15 then return value end
    end
    local function Breakdown(label,fn,...)
        local status,data=Read(fn,"table",...);Count(label.." response",status)
        if status~="readable" then return end
        local observation={label=label,examples={},readable=0,unreadable=0,complete=false}
        report.meterBreakdowns[#report.meterBreakdowns+1]=observation
        local totalState,total=Field(data,"totalAmount","number")
        observation.total=Amount(totalState,total)
        local state,rows=Field(data,"combatSpells","table");Count(label.." spells",state)
        if state~="readable" then return end
        for i=1,41 do
            local ok,row=pcall(function()return rows[i]end)
            if not ok or not Access(row) then Count(label.." row",ok and "restricted" or "error");break end
            if row==nil then observation.complete=true;break end
            if i>40 then break end
            local idStatus,id=Field(row,"spellID","number")
            local amountStatus,value=Field(row,"totalAmount","number")
            Count(label.." spell ID",idStatus);Count(label.." amount",amountStatus)
            local amount=Amount(amountStatus,value)
            if idStatus=="readable" and Finite(id) and id>=1 and id<=2147483647 and id%1==0 and amount~=nil then
                observation.readable=observation.readable+1
                if #observation.examples<8 then
                    observation.examples[#observation.examples+1]={id=id,amount=amount}
                end
            else observation.unreadable=observation.unreadable+1 end
        end
    end
    local function CurrentMeterDuration(stage)
        local meter=api.C_DamageMeter or {};local sessions=api.Enum and api.Enum.DamageMeterSessionType or {}
        if type(sessions.Current)~="number" then Count("meter "..stage.." current duration","missing enum");return nil end
        local status,duration=Read(meter.GetSessionDurationSeconds,"number",sessions.Current)
        Count("meter "..stage.." current duration",status)
        if status=="readable" and Finite(duration) and duration>=0 then return string.format("%.2fs",duration) end
    end
    local function Meter()
        local lockStatus,locked=Read(api.InCombatLockdown,"boolean")
        if lockStatus~="readable" or locked~=false then Count("meter after combat","skipped; combat state uncertain");return end
        report.afterCurrentDuration=CurrentMeterDuration("after")
        local ts,t=Read(api.GetTime,"number")
        if ts=="readable" and Finite(t) then
            if current.started then report.meterReadElapsed=math.max(0,t-current.started) end
            if current.ended then report.meterReadDelay=math.max(0,t-current.ended) end
        end
        local e=api.Enum or {};local sessions=e.DamageMeterSessionType or {};local types=e.DamageMeterType or {}
        local meter=api.C_DamageMeter or {};local fn=meter.GetCombatSessionFromType
        local final=SessionList("after")
        local candidate,count=nil,0
        if current.beforeSessions and final then
            for id,entry in pairs(final) do
                if not current.beforeSessions[id] then count=count+1;candidate=id end
            end
            report.newSessions=count
            if count==1 then
                local elapsed=final[candidate].duration
                report.candidateDuration=elapsed and string.format("%.2fs",elapsed) or "unavailable"
            else candidate=nil end
        end
        -- Compare countdown and arm baselines. Never substitute Current for an archived candidate.
        if current.beforeSessions and current.countdownSessions then
            local added=0
            for id in pairs(current.countdownSessions) do if not current.beforeSessions[id] then added=added+1 end end
            report.preDuelNewSessions=added
        end
        local guidStatus,guid=Read(api.UnitGUID,"string","player")
        Count("meter local source GUID",guidStatus)
        for _,kind in ipairs({"DamageDone","DamageTaken","HealingDone"}) do
            if type(sessions.Current)~="number" or type(types[kind])~="number" then Count("meter "..kind,"missing enum")
            else
                local state,data=Read(fn,"table",sessions.Current,types[kind]);Count("meter "..kind.." session",state)
                if guidStatus=="readable" then
                    Breakdown("meter current "..kind.." breakdown",meter.GetCombatSessionSourceFromType,sessions.Current,types[kind],guid)
                    if candidate then
                        local cs,session=Read(meter.GetCombatSessionFromID,"table",candidate,types[kind]);Count("meter candidate "..kind.." session",cs)
                        if cs=="readable" then Count("meter candidate "..kind.." duration",Field(session,"durationSeconds","number")) end
                        Breakdown("meter candidate "..kind.." breakdown",meter.GetCombatSessionSourceFromID,candidate,types[kind],guid)
                    end
                end
                if state=="readable" then
                    Count("meter "..kind.." duration",Field(data,"durationSeconds","number"))
                    local cs,rows=Field(data,"combatSources","table");Count("meter "..kind.." sources",cs)
                    if cs=="readable" then
                        for i=1,40 do
                            local ok,row=pcall(function()return rows[i]end)
                            if not ok or not Access(row) then Count("meter "..kind.." row",ok and "restricted" or "error");break end
                            if row==nil then break end
                            local st,own=Field(row,"isLocalPlayer","boolean")
                            if st=="readable" and own then Count("meter "..kind.." own amount",Field(row,"totalAmount","number"));break end
                        end
                    end
                end
            end
        end
    end
    local function Combat()
        local state,v=Read(api.InCombatLockdown,"boolean")
        if state~="readable" then return nil end
        return v
    end
    local function Sample(stage)
        if not report then return end
        local row=report.samples[stage] or {count=0,fields={}}
        report.samples[stage]=row
        if row.count>=4 then return end
        row.count=row.count+1
        for _,def in ipairs({{"player health",api.UnitHealth,"player"},{"player max health",api.UnitHealthMax,"player"},
            {"player power",api.UnitPower,"player"},{"player max power",api.UnitPowerMax,"player"}}) do
            local status=Read(def[2],"number",def[3])
            local counts=row.fields[def[1]] or {};row.fields[def[1]]=counts
            counts[status]=(counts[status] or 0)+1
        end
        -- Target is not necessarily the opponent. Do not query or retain its identity.
    end
    local function Finish(reason)
        if not current then return end
        StopBars()
        current=nil
        frame:UnregisterAllEvents()
        if unsubscribe then unsubscribe();unsubscribe=nil end
        if timer then timer:Cancel();timer=nil end
        report.state=reason
        if reason=="Completed" and saveCompleted then pcall(saveCompleted,P.GetReport()) end
    end
    local function Observe(s)
        if not current or s.scope~="LOCAL" then return end
        if s.active and s.state=="accepted" and not current.cycle then
            if s.active.duelMode=="tournament" then Finish("Tournament excluded");return end
            current.cycle=s.active.id;report.state="Duel observed";Sample("countdown")
            local ts,t=Read(api.GetTime,"number");current.started=ts=="readable" and Finite(t) and t or nil
            if Combat()==false then
                current.countdownSessions=SessionList("countdown")
                report.countdownCurrentDuration=CurrentMeterDuration("countdown")
            end
            local peer=s.active.opponent and s.active.opponent.guid
            if Access(peer) and type(peer)=="string" then current.peer=peer end
            Count("opponent identity available",current.peer and "readable" or "unavailable")
            StartBars()
            if Combat()==true then Sample("combat") end
        elseif current.cycle and s.state=="idle" and s.last and s.last.id==current.cycle then
            StopBars()
            report.finishObserved=true;report.outcomeObserved=s.last.outcomeObserved==true
            local ts,t=Read(api.GetTime,"number")
            if ts=="readable" and Finite(t) and current.started then
                current.ended=t;report.observedElapsed=string.format("%.2fs",math.max(0,t-current.started))
            end
            Sample("duel finish")
            if Combat()==false then Sample("after combat");Meter();Finish("Completed")
            else current.finished=true;report.state="Waiting for combat to end" end
        end
    end
    frame:SetScript("OnEvent",function(_,event,unit,castGUID,spellID,arg4,arg5)
        if not current then return end
        if event=="PLAYER_ENTERING_WORLD" then Finish("World transition");return end
        if event=="PLAYER_REGEN_ENABLED" and current.finished then Sample("after combat");Meter();Finish("Completed");return end
        if not current.cycle or current.finished then return end
        if event=="PLAYER_REGEN_DISABLED" then
            report.combatEntries=report.combatEntries+1;Sample("combat");return
        end
        if event=="PLAYER_REGEN_ENABLED" then report.combatExits=report.combatExits+1;return end
        if not eventSet[event] and event~="UNIT_AURA" then return end
        if not Access(unit) then Count(event.." unit","restricted");return end
        if unit~="player" and not Opponent(unit) then Count("unattributed target events","skipped");return end
        if event=="UNIT_AURA" then Auras(unit,castGUID);return end
        local who=unit=="player" and "player" or "opponent"
        local state=not Access(spellID) and "restricted" or type(spellID)=="number" and "readable" or "unavailable"
        Count(who.." "..event,state)
        if state=="readable" then SpellDetails(spellID,who,event,castGUID) end
        if event=="UNIT_SPELLCAST_INTERRUPTED" or event=="UNIT_SPELLCAST_CHANNEL_STOP" or event=="UNIT_SPELLCAST_EMPOWER_STOP" then
            local by=arg4;if event=="UNIT_SPELLCAST_EMPOWER_STOP" then by=arg5 end
            Count(who.." interrupt source field",not Access(by) and "restricted" or type(by)=="string" and "readable" or "unavailable")
        end
        if event~="UNIT_SPELLCAST_SUCCEEDED" or who~="player" then return end
        -- Preserve the original success readability counters.
        local phase=Combat();local bucket=phase==true and "combat" or phase==false and "outside combat" or "combat state unavailable"
        local counts=report.casts[bucket] or {readable=0,restricted=0,unavailable=0};report.casts[bucket]=counts
        if not Access(unit) or not Access(spellID) then counts.restricted=counts.restricted+1
        elseif unit=="player" and type(spellID)=="number" then counts.readable=counts.readable+1
        else counts.unavailable=counts.unavailable+1 end
        if phase==true then Sample("combat") end
    end)
    function P.Start()
        if current then return false,"Probe already active." end
        if api==_G and ns.CombatRecorder and ns.CombatRecorder.IsActive() then return false,"Stop the recorder test first." end
        if Combat()~=false or detector.GetSnapshot().state~="idle" then return false,"Start outside combat before a duel." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        report={state="Waiting for a duel",client=client(),samples={},casts={},detail={},timeline={},omitted=0,cooldownSamples=0,registered={},finishObserved=false,
            meterAPI=type(api.C_DamageMeter)=="table" and type(api.C_DamageMeter.GetCombatSessionFromType)=="function"}
        report.barSamples=0;report.barDistinct=0;report.barExamples={};report.filteredFailed=0;report.filteredDuplicate=0
        report.meterBreakdowns={};report.combatEntries=0;report.combatExits=0
        current={lastBar={},eventKeys={},eventKeyRing={},eventKeyPos=1}
        current.beforeSessions=SessionList("before")
        report.beforeCurrentDuration=CurrentMeterDuration("before")
        Sample("before duel")
        local ok=pcall(function()
            -- Optional events must not disable the baseline probe on older clients.
            for _,e in ipairs(events) do
                local ok=pcall(frame.RegisterUnitEvent,frame,e,"player","target")
                if ok then report.registered[e]="registered"
                else
                    local ownOK=pcall(frame.RegisterUnitEvent,frame,e,"player")
                    report.registered[e]=ownOK and "player only" or "unavailable"
                end
            end
            local auraOK=pcall(frame.RegisterUnitEvent,frame,"UNIT_AURA","player","target")
            if auraOK then report.registered.UNIT_AURA="registered"
            else report.registered.UNIT_AURA=pcall(frame.RegisterUnitEvent,frame,"UNIT_AURA","player") and "player only" or "unavailable" end
            if report.registered.UNIT_SPELLCAST_SUCCEEDED=="unavailable" then error("baseline event unavailable") end
            frame:RegisterEvent("PLAYER_REGEN_DISABLED");frame:RegisterEvent("PLAYER_REGEN_ENABLED");frame:RegisterEvent("PLAYER_ENTERING_WORLD")
            unsubscribe=detector.Subscribe(Observe)
            timer=api.C_Timer.NewTimer(300,function()Finish("Timed out; incomplete")end)
        end)
        if not ok then Finish("Setup unavailable");return false,"Probe setup unavailable; stopped." end
        return true,"Probe armed for one duel (5-minute limit)."
    end
    function P.Stop() if current then Finish("Stopped; incomplete") end end
    function P.IsActive()return current~=nil end
    function P.GetReport()
        if not report then
            local saved=readSaved and readSaved()
            if saved then return "SAVED COMPLETED PROBE | Previous session\n"..saved end
            return "NOT OBSERVED: start the combat capability probe."
        end
        local lines={"LOCAL capability probe 3.1 | "..report.client.." | "..report.state,
            "Damage meter API: "..(report.meterAPI and "present (see readability counts)" or "not detected"),
            "Duel finish observed: "..tostring(report.finishObserved).."; outcome observed: "..tostring(report.outcomeObserved==true)}
        for _,stage in ipairs({"before duel","countdown","combat","duel finish","after combat"}) do
            local row=report.samples[stage]
            lines[#lines+1]=stage..": "..(row and (row.count.." sample(s)") or "NOT OBSERVED")
            if row then
                for _,field in ipairs({"player health","player max health","player power","player max power"}) do
                    local c=row.fields[field];local parts={}
                    for _,key in ipairs({"readable","restricted","missing","error","unavailable"}) do if c[key] then parts[#parts+1]=key.."="..c[key] end end
                    lines[#lines+1]="  "..field..": "..table.concat(parts,", ")
                end
            end
        end
        for _,stage in ipairs({"combat","outside combat","combat state unavailable"}) do
            local c=report.casts[stage]
            lines[#lines+1]="Player successful cast events ("..stage.."): "..(c and ("readable="..c.readable..", restricted="..c.restricted..", unavailable="..c.unavailable) or "NOT OBSERVED")
        end
        lines[#lines+1]="--- Event registration (not evidence of delivery) ---"
        for _,e in ipairs(events) do lines[#lines+1]=e..": "..(report.registered[e] or "NOT OBSERVED") end
        lines[#lines+1]="UNIT_AURA: "..(report.registered.UNIT_AURA or "NOT OBSERVED")
        lines[#lines+1]="--- Expanded capability counts ---"
        local keys,seen={},{}
        for k in pairs(report.detail) do keys[#keys+1]=k;seen[k]=true end
        for _,who in ipairs({"player","opponent"}) do
            for _,e in ipairs(events) do local k=who.." "..e;if not seen[k] then keys[#keys+1]=k end end
            local k=who.." aura payload";if not seen[k] then keys[#keys+1]=k end
        end
        table.sort(keys)
        for _,k in ipairs(keys) do
            local c=report.detail[k] or {};local statuses={};for status in pairs(c) do statuses[#statuses+1]=status end;table.sort(statuses)
            local parts={};for _,status in ipairs(statuses) do parts[#parts+1]=status.."="..c[status] end
            lines[#lines+1]=k..": "..(#parts>0 and table.concat(parts,", ") or "NOT OBSERVED")
        end
        if #keys==0 then lines[#lines+1]="NOT OBSERVED" end
        lines[#lines+1]="--- First 24 selected readable spell events (relative to first observed countdown) ---"
        for _,line in ipairs(report.timeline) do lines[#lines+1]=line end
        if #report.timeline==0 then lines[#lines+1]="NOT OBSERVED" end
        lines[#lines+1]="Additional readable events omitted: "..report.omitted
        lines[#lines+1]="Failed/quiet-failed events excluded from examples: "..report.filteredFailed.." (not mistakes). Exact repeated event/GUID examples excluded: "..report.filteredDuplicate
        lines[#lines+1]="--- Opponent cast-bar samples (not successful casts) ---"
        lines[#lines+1]="Samples: "..report.barSamples.."; distinct readable cast/channel starts: "..report.barDistinct.." (max 12 examples)."
        for _,line in ipairs(report.barExamples) do lines[#lines+1]=line end
        if #report.barExamples==0 then lines[#lines+1]="NOT OBSERVED" end
        lines[#lines+1]="--- Damage meter session comparison ---"
        lines[#lines+1]="New archived session IDs: "..(report.newSessions~=nil and tostring(report.newSessions) or "unavailable / incomplete lists")
        lines[#lines+1]="Single new candidate duration: "..(report.candidateDuration or "NOT OBSERVED").."; detector elapsed (includes countdown): "..(report.observedElapsed or "NOT OBSERVED")
        lines[#lines+1]="Current session duration before / after: "..(report.beforeCurrentDuration or "unavailable").." / "..(report.afterCurrentDuration or "unavailable")
        lines[#lines+1]="Current session duration at countdown: "..(report.countdownCurrentDuration or "unavailable")
        lines[#lines+1]="New archived sessions before countdown: "..(report.preDuelNewSessions~=nil and tostring(report.preDuelNewSessions) or "unavailable")
        lines[#lines+1]="Combat entries / exits before final read: "..report.combatEntries.." / "..report.combatExits
        lines[#lines+1]="Meter read delay after detector finish: "..(report.meterReadDelay and string.format("%.2fs",report.meterReadDelay) or "unavailable")
        lines[#lines+1]="--- Own-source meter amounts (SESSION ONLY; NOT VERIFIED DUEL DAMAGE) ---"
        for _,o in ipairs(report.meterBreakdowns) do
            lines[#lines+1]=o.label..": total="..(o.total~=nil and string.format("%.2f",o.total) or "unavailable").."; readable rows="..o.readable.."; unreadable rows="..o.unreadable.."; list="..(o.complete and "complete" or "partial")
            for _,v in ipairs(o.examples) do
                lines[#lines+1]=string.format("  spell %d | session amount %.2f",v.id,v.amount)
            end
            if o.readable>#o.examples then lines[#lines+1]="  Additional readable rows not exported: "..(o.readable-#o.examples) end
        end
        if #report.meterBreakdowns==0 then lines[#lines+1]="NOT OBSERVED" end
        lines[#lines+1]="Candidate does NOT establish duel ownership. No session IDs or player identities exported; no reset performed."
        lines[#lines+1]="Cooldown/charge samples: "..report.cooldownSamples.." (max 24, immediate after success; not cooldown efficiency)."
        lines[#lines+1]="Opponent events require readable matching duel GUID on target; other targets skipped. Aura changes are not attribution, missing entries are NOT OBSERVED."
        lines[#lines+1]="Meter: baseline lists before duel/countdown, final list and breakdowns after combat only; session attribution NOT VERIFIED. Only bounded readable own-source amount examples retained in the diagnostic report."
        lines[#lines+1]="Diagnostic observations only; no combat-log access, interrupt attribution, damage attribution or coaching verified."
        return table.concat(lines,"\n")
    end
    return P
end
local P=Build(_G,ns.DuelDetection,ns.Client.Kind,ns.Settings and ns.Settings.SaveCombatProbeReport,ns.Settings and ns.Settings.GetCombatProbeReport);ns.CombatCapabilities=P
function P.NewSandbox(api,detector,client)return Build(api,detector,client)end
ns.Diagnostics.Register("Combat capability probe","deep",function()
    return "SKIP",P.GetReport()
end)
