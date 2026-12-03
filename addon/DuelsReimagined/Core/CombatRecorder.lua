local _,ns=...
-- One recorder for automatic personal reviews and explicit private tests. No competitive writes or peer sends.
local LIMIT, TIMEOUT, AUTO_TIMEOUT, NEAR_END=256,300,1800,.75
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
local SAMPLE_LIMIT,COOLDOWN_LIMIT=301,64
local function ValidateEvidence(e,elapsed)
    if type(e)~="table" then return nil end
    local out={samples={},cooldowns={}}
    if type(e.class)=="string" and #e.class<=20 and e.class:match("^[A-Z]+$") then out.class=e.class end
    if Int(e.spec,100000) and e.spec>0 then out.spec=e.spec end
    if type(e.opponentClass)=="string" and #e.opponentClass<=20 and e.opponentClass:match("^[A-Z]+$") then out.opponentClass=e.opponentClass end
    if type(e.build)=="string" and #e.build<=32 and e.build:match("^[%d%.]+$") then out.build=e.build end
    local function Percent(v) if Finite(v) and v>=0 and v<=100 then return v end end
    local last=-1
    if type(e.samples)=="table" and #e.samples<=SAMPLE_LIMIT then
        for _,s in ipairs(e.samples) do
            if type(s)~="table" or not Int(s.ms,elapsed) or s.ms<last then out.samples={};break end
            last=s.ms
            local p=Int(s.powerType,100) and s.powerType or nil
            out.samples[#out.samples+1]={ms=s.ms,health=Percent(s.health),power=p and Percent(s.power) or nil,powerType=p}
        end
    end
    last=-1
    if type(e.cooldowns)=="table" and #e.cooldowns<=COOLDOWN_LIMIT then
        for _,s in ipairs(e.cooldowns) do
            if type(s)~="table" or not Int(s.ms,elapsed) or s.ms<last or not Int(s.id,2147483647) or s.id==0 then out.cooldowns={};break end
            last=s.ms
            local v={ms=s.ms,id=s.id}
            if Finite(s.duration) and s.duration>=0 and s.duration<=86400 then v.duration=s.duration end
            if type(s.onGCD)=="boolean" then v.onGCD=s.onGCD end
            if type(s.enabled)=="boolean" then v.enabled=s.enabled end
            if Int(s.charges,100) and Int(s.maxCharges,100) and s.charges<=s.maxCharges and s.maxCharges>0 then v.charges=s.charges;v.maxCharges=s.maxCharges end
            out.cooldowns[#out.cooldowns+1]=v
        end
    end
    return out
end
-- Validate and copy only known fields; no raw GUID, secret values or extra fields saved.
-- SavedVariables are plain serialized data. The live path checks accessibility first.
local function HistoryKey(id,owner)
    if type(id)~="string" or #id>40 or type(owner)~="string" or #owner>64
        or not owner:match("^Player%-%w[%w%-]*$") then return nil end
    local a,b=id:match("^run%-(%d+):(%d+)$")
    a,b=tonumber(a),tonumber(b)
    if not Int(a,2147483647) or a==0 or not Int(b,2147483647) or b==0
        or id~="run-"..a..":"..b then return nil end
    return id,owner
end
local function Validate(v)
    if type(v)~="table" or v.version~=1 or (v.scope~="LOCAL_TEST" and v.scope~="LOCAL") or v.state~="Completed"
        or (v.client~="retail" and v.client~="forever") or not outcomes[v.outcome]
        or not Int(v.elapsed,v.scope=="LOCAL" and AUTO_TIMEOUT*1000 or TIMEOUT*1000) or type(v.rows)~="table" or #v.rows>LIMIT then return nil end
    local o={version=1,scope=v.scope,state=v.state,client=v.client,outcome=v.outcome,elapsed=v.elapsed,rows={}}
    for _,k in ipairs({"failed","duplicates","restricted","omitted","unavailable","registered"}) do
        if not Int(v[k],1000000) then return nil end;o[k]=v[k]
    end
    local last=-1
    for i,r in ipairs(v.rows) do
        if type(r)~="table" or not labels[r.event] or not Int(r.ms,v.elapsed) or r.ms<last or r.ms>v.elapsed
            or not Int(r.id,2147483647) or r.id==0 or type(r.name)~="string" or #r.name>80
            or (r.icon~=nil and not Int(r.icon,2147483647)) or (r.ref~=nil and not Int(r.ref,LIMIT)) then return nil end
        last=r.ms
        o.rows[i]={ms=r.ms,id=r.id,name=Clean(r.name,80),icon=r.icon,event=r.event,ref=r.ref,
            category=Category(r.id),nearEnd=r.event=="interrupted" and v.elapsed-r.ms<=NEAR_END*1000 or nil}
    end
    -- Old records remain readable. Optional evidence is validated independently.
    o.evidence=ValidateEvidence(v.evidence,v.elapsed)
    if v.scope=="LOCAL" then o.historyID,o.historyOwner=HistoryKey(v.historyID,v.historyOwner) end
    return o
end
local function Build(api,detector,client,save,read,blocked,scope,autoHooks)
    local R={};local frame=api.CreateFrame("Frame")
    local current,report,remove,timer,autoRemove,lastAttempt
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
        return math.max(0,math.min((current.automatic and AUTO_TIMEOUT or TIMEOUT)*1000,math.floor((t-current.started)*1000+.5)))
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
        local hooks=current.hooks
        Cleanup()
        local safe
        if state=="Completed" and scope=="LOCAL_TEST" and save then
            safe=Validate(report);if safe then local ok,saved=pcall(save,safe);report.saved=ok and saved==true else report.saved=false end
        end
        -- Exchange receives only a completed, validated save result.
        if hooks then pcall(hooks.finish,safe,report.saved==true) end
    end
    local function Field(t,k,kind)
        if not Access(t) or type(t)~="table" then return nil end
        local ok,v=pcall(function()return t[k]end);if ok then return Plain(v,kind) end
    end
    local function Read(fn,kind,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if ok then return Plain(v,kind) end
    end
    local function Identity()

        local e=report.evidence
        if type(api.UnitClass)=="function" then
            local ok,_,token=pcall(api.UnitClass,"player")
            if ok then token=Plain(token,"string");if token and #token<=20 and token:match("^[A-Z]+$") then e.class=token end end
        end
        if type(api.GetBuildInfo)=="function" then
            local ok,_,build=pcall(api.GetBuildInfo)
            if ok then build=Plain(build,"string");if build and #build<=32 and build:match("^[%d%.]+$") then e.build=build end end
        end
        if report.client=="retail" then
            local index=Read(api.GetSpecialization,"number")
            if index and Int(index,10) and index>0 then
                local id=Read(api.GetSpecializationInfo,"number",index)
                if Int(id,100000) and id>0 then e.spec=id end
            end
        end
    end
    -- Only reuse the detector's already identity-checked LOCAL class metadata.
    -- No opponent names, GUIDs, spec guesses or extra unit scans are saved.
    local function OpponentClass(opponent)
        local m=opponent and opponent.metadata
        if not m or m.scope~="LOCAL" or type(opponent.guid)~="string" or m.guid~=opponent.guid then return end
        local c=Plain(m.class,"string")
        if c and #c<=20 and c:match("^[A-Z]+$") then
            local old=report.evidence.opponentClass
            if old and old~=c then current.opponentClassConflict=true;report.evidence.opponentClass=nil
            elseif not current.opponentClassConflict then report.evidence.opponentClass=c end
        end
    end
    local function Sample(ms)
        if not current or not ms or current.boundary then return end
        local list=report.evidence.samples
        if #list>=SAMPLE_LIMIT or (#list>0 and ms-list[#list].ms<1000) then return end
        if not api.UnitHealth and not api.UnitPower then return end
        local function Ratio(a,b)
            if Finite(a) and Finite(b) and b>0 and a>=0 and a<=b then return math.floor(1000*a/b+.5)/10 end
        end
        local hp=Ratio(Read(api.UnitHealth,"number","player"),Read(api.UnitHealthMax,"number","player"))
        local pt=Read(api.UnitPowerType,"number","player")
        if not Int(pt,100) then pt=nil end
        local power=pt and Ratio(Read(api.UnitPower,"number","player",pt),Read(api.UnitPowerMax,"number","player",pt)) or nil
        -- Missing observations remain gaps, never zeros or carried forward.
        list[#list+1]={ms=ms,health=hp,power=power,powerType=pt}
    end
    local function Cooldown(id,ms)
        local list=report.evidence.cooldowns
        if #list>=COOLDOWN_LIMIT then return end
        local v={id=id,ms=ms}
        local spell=api.C_Spell
        if spell and type(spell.GetSpellCooldown)=="function" then
            local ok,t=pcall(spell.GetSpellCooldown,id)
            if ok then
                v.duration=Field(t,"duration","number")
                v.enabled=Field(t,"isEnabled","boolean")
                v.onGCD=Field(t,"isOnGCD","boolean")
            end
        elseif type(api.GetSpellCooldown)=="function" then
            local ok,_,duration,enabled=pcall(api.GetSpellCooldown,id)
            if ok then v.duration=Plain(duration,"number");local en=Plain(enabled,"number");if en==0 or en==1 then v.enabled=en==1 end end
        end
        if spell and type(spell.GetSpellCharges)=="function" then
            local ok,t=pcall(spell.GetSpellCharges,id)
            if ok then v.charges=Field(t,"currentCharges","number");v.maxCharges=Field(t,"maxCharges","number") end
        end
        list[#list+1]=v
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
        if not Access(unit) then Count("restricted");return end
        if unit~="player" then return end
        if event=="UNIT_HEALTH" or event=="UNIT_POWER_UPDATE" or event=="UNIT_DISPLAYPOWER" then Sample(Elapsed());return end
        local kind=eventMap[event];if not kind then return end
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
        if kind=="success" then Sample(ms);Cooldown(id,ms) end
    end
    local function Observe(s)
        if not current or s.scope~=(scope=="SIMULATED" and "SIMULATED" or "LOCAL") then return end
        if s.active and s.state=="accepted" and not current.cycle then
            if blocked and blocked() then Finish("Test unavailable; not saved");return end
            if s.active.duelMode=="tournament" or s.active.kind=="death_duel" then Finish("Excluded duel; not saved");return end
            local t=Now();if not t then Finish("Clock unavailable; not saved");return end
            current.cycle=s.active.id;lastAttempt=s.active.id;current.started=t;report.state="Recording duel"
            if current.hooks then pcall(current.hooks.begin,s.active) end
            Identity();OpponentClass(s.active.opponent);Sample(0)
            for _,e in ipairs({"UNIT_HEALTH","UNIT_POWER_UPDATE","UNIT_DISPLAYPOWER"}) do
                pcall(frame.RegisterUnitEvent,frame,e,"player")
            end
            for e in pairs(eventMap) do
                local ok=pcall(frame.RegisterUnitEvent,frame,e,"player")
                if ok then Count("registered") elseif e=="UNIT_SPELLCAST_SUCCEEDED" then Finish("Success event unavailable; not saved");return end
            end
        elseif current.cycle and s.active and s.active.id==current.cycle and s.state=="finishing" and not current.boundary then
            OpponentClass(s.active.opponent)
            local boundary=Elapsed() or (#report.rows>0 and report.rows[#report.rows].ms or 0)
            Sample(boundary);current.boundary=boundary
            report.state="Waiting for duel result"
            -- Stop spell intake at first detector end evidence. No unrelated post-duel casts.
            for e in pairs(eventMap) do pcall(frame.UnregisterEvent,frame,e) end
            for _,e in ipairs({"UNIT_HEALTH","UNIT_POWER_UPDATE","UNIT_DISPLAYPOWER"}) do pcall(frame.UnregisterEvent,frame,e) end
        elseif current.cycle and s.state=="idle" and s.last and s.last.id==current.cycle then
            if s.last.finishObserved and s.last.outcomeObserved and not s.last.conflict and s.last.reason~="world_transition" then
                OpponentClass(s.last.opponent)
                if current.automatic and report.scope=="LOCAL" and autoHooks and autoHooks.historyIdentity then
                    local ok,id,owner=pcall(autoHooks.historyIdentity,s.last)
                    if ok then report.historyID,report.historyOwner=HistoryKey(id,owner) end
                end
                Finish("Completed",s.last.outcome)
            else Finish("Incomplete duel evidence; not saved") end
        elseif current.cycle and (not s.active or s.active.id~=current.cycle) then Finish("Duel changed; not saved") end
    end
    frame:SetScript("OnEvent",function(...)local ok=pcall(Event,...);if not ok then Finish("Event error; not saved")end end)
    function R.IsActive()return current~=nil end
    local function Start(hooks,snapshot)
        if current then return false,"Recorder test already active." end
        if hooks~=nil and (scope~="LOCAL_TEST" or type(hooks)~="table" or type(hooks.begin)~="function" or type(hooks.finish)~="function") then return false,"Invalid private recorder test." end
        local kind=client();if kind~="retail" and kind~="forever" then return false,"Client unsupported." end
        if blocked then local why=blocked();if why then return false,why end end
        local ok,v=pcall(api.InCombatLockdown)
        if not ok or Plain(v,"boolean")~=false then return false,"Start outside combat before a duel." end
        if not snapshot and detector.GetSnapshot().state~="idle" then return false,"Start outside combat before a duel." end
        if snapshot and api==_G and Read(api.IsInInstance,"boolean")~=false then return false,"Automatic review is for open-world duels." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        report={version=1,scope=snapshot and scope=="LOCAL_TEST" and "LOCAL" or scope,client=kind,state="Waiting for a duel",rows={},elapsed=0,outcome="unknown",failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=0,evidence={samples={},cooldowns={}}}
        current={seen={},nextRef=0,hooks=hooks or (snapshot and autoHooks),automatic=snapshot~=nil}
        local ready=pcall(function()
            frame:RegisterEvent("PLAYER_ENTERING_WORLD")
            if not snapshot then remove=detector.Subscribe(function(s)local good=pcall(Observe,s);if not good then Finish("Detector callback error; not saved")end end) end
            timer=api.C_Timer.NewTimer(snapshot and AUTO_TIMEOUT or TIMEOUT,function()Finish("Timed out; not saved")end)
        end)
        if not ready then Finish("Setup unavailable; not saved");return false,"Recorder setup unavailable." end
        if snapshot then Observe(snapshot) end
        return true,snapshot and "Recording eligible duel." or "Recorder armed for one test duel (5-minute limit)."
    end
    function R.Start(hooks)return Start(hooks,nil)end
    -- One lightweight lifecycle listener; spell and unit events exist only during a duel.
    -- A manual/private test always owns its recording, never a second engine.
    function R.EnableAutomatic()
        if autoRemove then return true end
        autoRemove=detector.Subscribe(function(s)
            local ok=pcall(function()
                if s.scope~=(scope=="SIMULATED" and "SIMULATED" or "LOCAL") then return end
                if current then
                    if current.automatic then Observe(s)
                    elseif s.state=="accepted" and s.active then lastAttempt=s.active.id end
                    return
                end
                if s.state~="accepted" or not s.active or s.active.id==lastAttempt then return end
                lastAttempt=s.active.id
                if s.active.duelMode=="tournament" or s.active.tournamentSession or s.active.kind=="death_duel" then return end
                Start(nil,s)
            end)
            if not ok and current and current.automatic then Finish("Detector callback error; not saved") end
        end)
        return true
    end
    function R.DisableAutomatic()
        if current and current.automatic then Finish("Stopped; not saved") end
        if autoRemove then local off=autoRemove;autoRemove=nil;off() end
    end
    function R.Stop()if current then Finish("Stopped; not saved")end end
    function R.GetResources() return {active=current~=nil,subscriptions=remove and 1 or 0,automaticSubscriptions=autoRemove and 1 or 0,timers=timer and 1 or 0} end
    function R.GetLatestCompleted() return read and Validate(read()) or nil end
    function R.GetReport()
        local r=report or R.GetLatestCompleted()
        if not r then return "No review yet. Complete an eligible duel." end
        local elapsed=current and (current.boundary or Elapsed()) or r.elapsed
        local lines={r.scope.." | Personal Combat Recorder 1.0 | "..r.client.." | "..r.state,
            "Personal review only; no competitive history or ranking changes. Spell-event sharing is explicit after a completed eligible duel.",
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
        local e=r.evidence
        if e then
            local h,p=0,0
            for _,s in ipairs(e.samples or {}) do if s.health~=nil then h=h+1 end;if s.power~=nil then p=p+1 end end
            lines[#lines+1]="Context samples: "..#e.samples.." | readable health: "..h.." | readable power: "..p.." | immediate cooldown snapshots: "..#e.cooldowns
        end
        lines[#lines+1]="Latest five completed reviews are retained per character. Saved notes preserve their duels separately. Incomplete recordings never replace them."
        if r.saved==false then lines[#lines+1]="Completed review could not be saved." end
        lines[#lines+1]="Only verified detector opponent class when available; no opponent identity, raw cast GUID, damage attribution, enemy spells, or coaching claims retained."
        return table.concat(lines,"\n")
    end
    return R
end
local R=Build(_G,ns.DuelDetection,ns.Client.Kind,ns.Settings.SaveAcademyRecorderTest,ns.Settings.GetAcademyRecorderTest,function()
    if ns.CombatCapabilities and ns.CombatCapabilities.IsActive() then return "Stop the capability probe first." end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive() then return "Stop the solo simulation before testing a real duel." end
end,"LOCAL_TEST",{
    historyIdentity=function(result)
        if ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.ReviewHistoryIdentity then
            return ns.CompetitiveLifecycle.ReviewHistoryIdentity(result)
        end
    end,
    begin=function(active)if ns.DualReview then ns.DualReview.BeginAutomatic(active) end end,
    finish=function(record,saved)if ns.DualReview then ns.DualReview.FinishAutomatic(record,saved) end end,
})
ns.CombatRecorder=R
R.ValidateTestRecord=Validate
function R.NewSandbox(api,detector,client)return Build(api,detector,client,nil,nil,nil,"SIMULATED")end
local login=CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent",function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if ns.Client.Kind()=="retail" or ns.Client.Kind()=="forever" then R.EnableAutomatic() end
end)
