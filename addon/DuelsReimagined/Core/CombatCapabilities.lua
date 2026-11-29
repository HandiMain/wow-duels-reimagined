local _,ns=...
-- Temporary opt-in diagnostic: bounded spell event examples, not a combat recorder or coach.
local function Build(api,detector,client,saveCompleted,readSaved)
    local P={}
    local frame=api.CreateFrame("Frame")
    local current,report,unsubscribe,timer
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
    local function SpellDetails(id,who,event)
        local spell=api.C_Spell or {}
        local status,info=Read(spell.GetSpellInfo,"table",id)
        local ns,name=Field(info,"name","string")
        local is,icon=Field(info,"iconID","number")
        if status~="readable" then ns,is=status,status end
        Count(who.." spell name",ns);Count(who.." spell icon",is)
        local ts,t=Read(api.GetTime,"number")
        Count(who.." event clock",ts)
        if #report.timeline<24 then
            local elapsed=ts=="readable" and current.started and t-current.started or nil
            local label=ns=="readable" and name:gsub("[%c|]"," "):sub(1,80) or "name unavailable"
            report.timeline[#report.timeline+1]=string.format("%s | %s | %s | spell %d | %s | icon %s",
                elapsed and string.format("+%.2fs",elapsed) or "time unavailable",who,event,id,label,
                is=="readable" and tostring(icon) or is)
        else report.omitted=report.omitted+1 end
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
    local function Meter()
        local e=api.Enum or {};local sessions=e.DamageMeterSessionType or {};local types=e.DamageMeterType or {}
        local fn=api.C_DamageMeter and api.C_DamageMeter.GetCombatSessionFromType
        for _,kind in ipairs({"DamageDone","DamageTaken","HealingDone"}) do
            if type(sessions.Current)~="number" or type(types[kind])~="number" then Count("meter "..kind,"missing enum")
            else
                local state,data=Read(fn,"table",sessions.Current,types[kind]);Count("meter "..kind.." session",state)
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
            local ts,t=Read(api.GetTime,"number");current.started=ts=="readable" and t or nil
            local peer=s.active.opponent and s.active.opponent.guid
            if Access(peer) and type(peer)=="string" then current.peer=peer end
            Count("opponent identity available",current.peer and "readable" or "unavailable")
            if Combat()==true then Sample("combat") end
        elseif current.cycle and s.state=="idle" and s.last and s.last.id==current.cycle then
            report.finishObserved=true;report.outcomeObserved=s.last.outcomeObserved==true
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
        if event=="PLAYER_REGEN_DISABLED" then Sample("combat");return end
        if not eventSet[event] and event~="UNIT_AURA" then return end
        if not Access(unit) then Count(event.." unit","restricted");return end
        if unit~="player" and not Opponent(unit) then Count("unattributed target events","skipped");return end
        if event=="UNIT_AURA" then Auras(unit,castGUID);return end
        local who=unit=="player" and "player" or "opponent"
        local state=not Access(spellID) and "restricted" or type(spellID)=="number" and "readable" or "unavailable"
        Count(who.." "..event,state)
        if state=="readable" then SpellDetails(spellID,who,event) end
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
        if Combat()~=false or detector.GetSnapshot().state~="idle" then return false,"Start outside combat before a duel." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        report={state="Waiting for a duel",client=client(),samples={},casts={},detail={},timeline={},omitted=0,cooldownSamples=0,registered={},finishObserved=false,
            meterAPI=type(api.C_DamageMeter)=="table" and type(api.C_DamageMeter.GetCombatSessionFromType)=="function"}
        current={}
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
        local lines={"LOCAL capability probe 2.0 | "..report.client.." | "..report.state,
            "Damage meter API: "..(report.meterAPI and "present (data not tested)" or "not detected"),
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
        lines[#lines+1]="--- First 24 readable spell events (relative to first observed countdown) ---"
        for _,line in ipairs(report.timeline) do lines[#lines+1]=line end
        if #report.timeline==0 then lines[#lines+1]="NOT OBSERVED" end
        lines[#lines+1]="Additional readable events omitted: "..report.omitted
        lines[#lines+1]="Cooldown/charge samples: "..report.cooldownSamples.." (max 24, immediate after success; not cooldown efficiency)."
        lines[#lines+1]="Opponent events require readable matching duel GUID on target; other targets skipped. Aura changes are not attribution, missing entries are NOT OBSERVED."
        lines[#lines+1]="Meter: current combat session queried only after combat; not proven to belong to duel. No amount or player identity retained."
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
