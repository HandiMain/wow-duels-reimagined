local _,ns=...
-- Temporary local diagnostic only; not a combat recorder or coaching engine.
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
            if Combat()==true then Sample("combat") end
        elseif current.cycle and s.state=="idle" and s.last and s.last.id==current.cycle then
            report.finishObserved=true;report.outcomeObserved=s.last.outcomeObserved==true
            Sample("duel finish")
            if Combat()==false then Sample("after combat");Finish("Completed")
            else current.finished=true;report.state="Waiting for combat to end" end
        end
    end
    frame:SetScript("OnEvent",function(_,event,unit,_,spellID)
        if not current then return end
        if event=="PLAYER_ENTERING_WORLD" then Finish("World transition");return end
        if event=="PLAYER_REGEN_ENABLED" and current.finished then Sample("after combat");Finish("Completed");return end
        if not current.cycle or current.finished then return end
        if event=="PLAYER_REGEN_DISABLED" then Sample("combat");return end
        if event~="UNIT_SPELLCAST_SUCCEEDED" then return end
        -- Never compare or retain restricted data. No spell ID, GUID or amount is stored.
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
        report={state="Waiting for a duel",client=client(),samples={},casts={},finishObserved=false,
            meterAPI=type(api.C_DamageMeter)=="table" and type(api.C_DamageMeter.GetCombatSessionFromType)=="function"}
        current={}
        Sample("before duel")
        local ok=pcall(function()
            frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED","player")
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
        local lines={"LOCAL capability probe | "..report.client.." | "..report.state,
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
        lines[#lines+1]="Readability only; no spell identity, combat-log access, damage attribution or coaching verified."
        return table.concat(lines,"\n")
    end
    return P
end
local P=Build(_G,ns.DuelDetection,ns.Client.Kind,ns.Settings.SaveCombatProbeReport,ns.Settings.GetCombatProbeReport);ns.CombatCapabilities=P
function P.NewSandbox(api,detector,client)return Build(api,detector,client)end
ns.Diagnostics.Register("Combat capability probe","deep",function()
    return "SKIP",P.GetReport()
end)
