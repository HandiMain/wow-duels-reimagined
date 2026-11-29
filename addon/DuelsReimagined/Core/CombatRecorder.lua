local _,ns=...
-- One-duel opt-in test only. Never writes competitive history or sends peer data.
local LIMIT, TIMEOUT, NEAR_END=256,300,.75
local eventMap={UNIT_SPELLCAST_SUCCEEDED="success",UNIT_SPELLCAST_START="start",
    UNIT_SPELLCAST_STOP="stop",UNIT_SPELLCAST_INTERRUPTED="interrupted",
    UNIT_SPELLCAST_CHANNEL_START="channel_start",UNIT_SPELLCAST_CHANNEL_STOP="channel_stop",
    UNIT_SPELLCAST_EMPOWER_START="empower_start",UNIT_SPELLCAST_EMPOWER_STOP="empower_stop",
    UNIT_SPELLCAST_FAILED="failed",UNIT_SPELLCAST_FAILED_QUIET="failed"}
local labels={success="Successful cast event",start="Cast started",stop="Cast stopped",interrupted="Cast interrupted (cause unknown)",
    channel_start="Channel started",channel_stop="Channel stopped",empower_start="Empower started",empower_stop="Empower stopped"}
-- Provisional classifications from our own Warrior probe observations. Keep rows;
-- neither an observed success nor a same-name spell is proof of a button press.
local secondary={ [126664]=true,[385060]=true,[385061]=true,[385062]=true }
local function Category(id)
    if id==1283376 then return "noncombat" end
    if secondary[id] then return "secondary_candidate" end
    return "unclassified"
end
local function Finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
local function Int(v,max) return Finite(v) and v>=0 and v<=max and v%1==0 end
local function Clean(v,max) if type(v)=="string" then return v:gsub("[%c|]"," "):sub(1,max) end end
local outcomes={won=true,lost=true,fled=true,they_fled=true,unknown=true}
-- Validate and copy only known fields; no raw GUID, secret values or extra fields saved.
-- SavedVariables are plain serialized data. The live path checks accessibility first.
local function Validate(v)
    if type(v)~="table" or v.version~=1 or v.scope~="LOCAL_TEST" or v.state~="Completed"
        or (v.client~="retail" and v.client~="forever") or not outcomes[v.outcome]
        or not Int(v.elapsed,300000) or type(v.rows)~="table" or #v.rows>LIMIT then return nil end
    local o={version=1,scope=v.scope,state=v.state,client=v.client,outcome=v.outcome,elapsed=v.elapsed,rows={}}
    for _,k in ipairs({"failed","duplicates","restricted","omitted","unavailable","registered"}) do
        if not Int(v[k],1000000) then return nil end;o[k]=v[k]
    end
    local last=-1
    for i,r in ipairs(v.rows) do
        if type(r)~="table" or not labels[r.event] or not Int(r.ms,300000) or r.ms<last or r.ms>v.elapsed
            or not Int(r.id,2147483647) or r.id==0 or type(r.name)~="string" or #r.name>80
            or (r.icon~=nil and not Int(r.icon,2147483647)) or (r.ref~=nil and not Int(r.ref,LIMIT)) then return nil end
        last=r.ms
        o.rows[i]={ms=r.ms,id=r.id,name=Clean(r.name,80),icon=r.icon,event=r.event,ref=r.ref,
            category=Category(r.id),nearEnd=r.event=="interrupted" and v.elapsed-r.ms<=NEAR_END*1000 or nil}
    end
    return o
end
local function Build(api,detector,client,save,read,blocked,scope)
    local R={};local frame=api.CreateFrame("Frame")
    local current,report,remove,timer
    local function Access(v)
        if type(api.issecretvalue)=="function" then local ok,s=pcall(api.issecretvalue,v);if not ok or s~=false then return false end end
        if type(api.canaccessvalue)=="function" then local ok,s=pcall(api.canaccessvalue,v);if not ok or s~=true then return false end end
        return true
    end
    local function Plain(v,kind) if Access(v) and type(v)==kind then return v end end
    local function Now()
        local ok,v=pcall(api.GetTime);if ok and Access(v) and Finite(v) then return v end
    end
    local function Count(k) report[k]=math.min(1000000,(report[k] or 0)+1) end
    local function Elapsed()
        local t=Now();if not t or not current or not current.started then return nil end
        return math.max(0,math.min(300000,math.floor((t-current.started)*1000+.5)))
    end
    local function Cleanup()
        current=nil;frame:UnregisterAllEvents()
        if remove then local f=remove;remove=nil;pcall(f) end
        if timer then local t=timer;timer=nil;pcall(t.Cancel,t) end
    end
    local function Finish(state,result)
        if not current then return end
        report.elapsed=current.boundary or Elapsed() or 0
        report.outcome=result and outcomes[result] and result or "unknown"
        report.state=state
        for _,r in ipairs(report.rows) do
            if r.ms>report.elapsed then report.elapsed=r.ms end
        end
        for _,r in ipairs(report.rows) do
            r.nearEnd=r.event=="interrupted" and report.elapsed-r.ms<=NEAR_END*1000 and state=="Completed" or nil
        end
        Cleanup()
        if state=="Completed" and scope=="LOCAL_TEST" and save then
            local safe=Validate(report);if safe then local ok,saved=pcall(save,safe);report.saved=ok and saved==true else report.saved=false end
        end
    end
    local function Field(t,k,kind)
        if not Access(t) or type(t)~="table" then return nil end
        local ok,v=pcall(function()return t[k]end);if ok then return Plain(v,kind) end
    end
    local function Spell(id)
        local info=api.C_Spell and api.C_Spell.GetSpellInfo
        if type(info)~="function" then return "Spell "..id end
        local ok,data=pcall(info,id);if not ok then return "Spell "..id end
        local name,icon=Field(data,"name","string"),Field(data,"iconID","number")
        return name and Clean(name,80) or "Spell "..id,Int(icon,2147483647) and icon or nil
    end
    local function Event(_,event,unit,guid,id)
        if not current then return end
        if event=="PLAYER_ENTERING_WORLD" then Finish("World transition; not saved");return end
        if not current.started or current.boundary then return end
        local kind=eventMap[event];if not kind then return end
        if not Access(unit) then Count("restricted");return end
        if unit~="player" then return end
        if kind=="failed" then Count("failed");return end
        if not Access(id) then Count("restricted");return end
        if not Int(id,2147483647) or id==0 then Count("unavailable");return end
        local ms=Elapsed();if not ms then Count("unavailable");return end
        if #report.rows>0 then ms=math.max(ms,report.rows[#report.rows].ms) end
        local ref,key
        local cast=Plain(guid,"string")
        if cast and #cast>0 and #cast<=160 then
            key=cast..":"..id;local seen=current.seen[key]
            if seen and seen[kind] then Count("duplicates");return end
            if #report.rows>=LIMIT then Count("omitted");return end
            if not seen then current.nextRef=current.nextRef+1;seen={ref=current.nextRef};current.seen[key]=seen end
            seen[kind]=true;ref=seen.ref
        elseif #report.rows>=LIMIT then Count("omitted");return end
        local name,icon=Spell(id)
        report.rows[#report.rows+1]={ms=ms,id=id,name=name,icon=icon,event=kind,ref=ref,category=Category(id)}
    end
    local function Observe(s)
        if not current or s.scope~=(scope=="SIMULATED" and "SIMULATED" or "LOCAL") then return end
        if s.active and s.state=="accepted" and not current.cycle then
            if blocked and blocked() then Finish("Test unavailable; not saved");return end
            if s.active.duelMode=="tournament" or s.active.kind=="death_duel" then Finish("Excluded duel; not saved");return end
            local t=Now();if not t then Finish("Clock unavailable; not saved");return end
            current.cycle=s.active.id;current.started=t;report.state="Recording test duel"
            for e in pairs(eventMap) do
                local ok=pcall(frame.RegisterUnitEvent,frame,e,"player")
                if ok then Count("registered") elseif e=="UNIT_SPELLCAST_SUCCEEDED" then Finish("Success event unavailable; not saved");return end
            end
        elseif current.cycle and s.active and s.active.id==current.cycle and s.state=="finishing" and not current.boundary then
            current.boundary=Elapsed() or (#report.rows>0 and report.rows[#report.rows].ms or 0)
            report.state="Waiting for duel result"
            -- Stop spell intake at first detector end evidence. No unrelated post-duel casts.
            for e in pairs(eventMap) do pcall(frame.UnregisterEvent,frame,e) end
        elseif current.cycle and s.state=="idle" and s.last and s.last.id==current.cycle then
            if s.last.finishObserved and s.last.outcomeObserved and not s.last.conflict and s.last.reason~="world_transition" then
                Finish("Completed",s.last.outcome)
            else Finish("Incomplete duel evidence; not saved") end
        elseif current.cycle and (not s.active or s.active.id~=current.cycle) then Finish("Duel changed; not saved") end
    end
    frame:SetScript("OnEvent",function(...)local ok=pcall(Event,...);if not ok then Finish("Event error; not saved")end end)
    function R.IsActive()return current~=nil end
    function R.Start()
        if current then return false,"Recorder test already active." end
        local kind=client();if kind~="retail" and kind~="forever" then return false,"Client unsupported." end
        if blocked then local why=blocked();if why then return false,why end end
        local ok,v=pcall(api.InCombatLockdown)
        if not ok or Plain(v,"boolean")~=false or detector.GetSnapshot().state~="idle" then return false,"Start outside combat before a duel." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        report={version=1,scope=scope,client=kind,state="Waiting for a duel",rows={},elapsed=0,outcome="unknown",failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=0}
        current={seen={},nextRef=0}
        local ready=pcall(function()
            frame:RegisterEvent("PLAYER_ENTERING_WORLD")
            remove=detector.Subscribe(function(s)local good=pcall(Observe,s);if not good then Finish("Detector callback error; not saved")end end)
            timer=api.C_Timer.NewTimer(TIMEOUT,function()Finish("Timed out; not saved")end)
        end)
        if not ready then Finish("Setup unavailable; not saved");return false,"Recorder setup unavailable." end
        return true,"Recorder armed for one test duel (5-minute limit)."
    end
    function R.Stop()if current then Finish("Stopped; not saved")end end
    function R.GetResources() return {active=current~=nil,subscriptions=remove and 1 or 0,timers=timer and 1 or 0} end
    function R.GetLatestCompleted() return read and Validate(read()) or nil end
    function R.GetReport()
        local r=report or R.GetLatestCompleted()
        if not r then return "No recorder test yet. Start a test before a duel." end
        local elapsed=current and (current.boundary or Elapsed()) or r.elapsed
        local lines={r.scope.." | Personal Combat Recorder 1.0 | "..r.client.." | "..r.state,
            "Diagnostic only; live history, ranking and peer sharing remain disabled.",
            "Outcome: "..r.outcome.." | Observed elapsed (includes countdown): "..string.format("%.2fs",(elapsed or 0)/1000),
            "Rows: "..#r.rows.." / "..LIMIT.." | Registered event types: "..r.registered,
            "Failed events (not mistakes): "..r.failed.." | Exact duplicates excluded: "..r.duplicates.." | Restricted: "..r.restricted.." | Unavailable: "..r.unavailable.." | Capacity omissions: "..r.omitted,
            "--- Observed spell events (not verified button presses) ---"}
        for _,row in ipairs(r.rows) do
            local label=labels[row.event]
            if row.nearEnd then label="Cast interrupted near duel end (cause unknown)" end
            local category=row.category=="secondary_candidate" and " | Secondary effect candidate" or row.category=="noncombat" and " | Non-combat event" or ""
            lines[#lines+1]=string.format("+%.2fs | %s | %s (%d) | %s%s",row.ms/1000,label,row.name,row.id,row.ref and ("cast #"..row.ref) or "cast identity unavailable",category)
        end
        lines[#lines+1]="Only one completed diagnostic is saved per character; incomplete tests never replace it."
        if r.saved==false then lines[#lines+1]="Completed test could not be saved." end
        lines[#lines+1]="No opponent identity, raw cast GUID, damage attribution, enemy spells, or coaching claims retained."
        return table.concat(lines,"\n")
    end
    return R
end
local R=Build(_G,ns.DuelDetection,ns.Client.Kind,ns.Settings.SaveAcademyRecorderTest,ns.Settings.GetAcademyRecorderTest,function()
    if ns.CombatCapabilities and ns.CombatCapabilities.IsActive() then return "Stop the capability probe first." end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive() then return "Stop the solo simulation before testing a real duel." end
end,"LOCAL_TEST")
ns.CombatRecorder=R
R.ValidateTestRecord=Validate
function R.NewSandbox(api,detector,client)return Build(api,detector,client,nil,nil,nil,"SIMULATED")end
