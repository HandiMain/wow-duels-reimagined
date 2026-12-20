local _,ns=...
-- Player support: bounded read-only health checks and explicit report sharing.
local D={}
ns.Diagnostics=D
local providers,ids,incidents,last={},{},{},nil
local shareLabels={}
local running=false
local pendingAudit
local triagePrevious
local T=ns.DiagnosticTriage
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function SafeText(v,limit)
    v=Plain(v)
    if type(v)~="string" then return "unavailable" end
    return v:gsub("[%z\1-\8\11\12\14-\31]",""):sub(1,limit or 1200)
end
local function Clock()
    if type(debugprofilestop)=="function" then
        local ok,v=pcall(debugprofilestop)
        if ok and type(Plain(v))=="number" then return v end
    end
    return nil
end
local function Stamp()
    return type(date)=="function" and date("%Y-%m-%d %H:%M:%S") or "session"
end
local function Copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=Copy(v) end
    return out
end
-- Only source-owned failure tokens are shareable; never copy arbitrary
-- saved keys, exception strings or identities into the support report.
local function FixedSet(words)
    local out={};for w in words:gmatch("%S+")do out[w]=true end;return out
end
local storageReasons=FixedSet("not_loaded unsupported_client identity_unavailable invalid_or_unsupported_storage migration_validation_failed unknown")
local rootStates=FixedSet("not_checked empty valid_current valid_legacy invalid_root_type unsupported_schema kind_mismatch owner_mismatch invalid_clients scope_mismatch unexpected_root_field invalid_client_part invalid_run_counter unexpected_client_field invalid_tournament_journal invalid_tournament_envelope invalid_simulated_ledger invalid_simulated_history invalid_run_reference invalid_local_history invalid_showdown_history invalid_session_boundary invalid_challenge_progress invalid_peer_evidence invalid_peer_encoding invalid_peer_populations invalid_peer_population invalid_simulated_season invalid_simulated_identities validation_exception validation_rejected")
local migrationStates=FixedSet("not_checked not_needed roundtrip_pass roundtrip_failed")
local historyStates=FixedSet("not_checked empty present")
local function FixedToken(value,allowed,fallback)
    value=Plain(value)
    return type(value)=="string" and allowed[value] and value or fallback
end
local function StorageEvidence(p)
    local v=Plain(p.validation)
    if type(v)~="table" then v={} end
    return "Storage validation: account="..FixedToken(v.account,rootStates,"not_checked")..
        "; character="..FixedToken(v.character,rootStates,"not_checked")..
        "; migration="..FixedToken(v.migration,migrationStates,"not_checked")..
        "; local_history="..FixedToken(v.history,historyStates,"not_checked").."."
end
local function ValidStorageDetail(value)
    local reason=value:match("^Storage unavailable: ([%a_]+); data preserved%.$")
    if reason then return storageReasons[reason]==true end
    local a,c,m,h=value:match("^Storage validation: account=([%a_]+); character=([%a_]+); migration=([%a_]+); local_history=([%a_]+)%.$")
    return a and rootStates[a] and rootStates[c] and migrationStates[m] and historyStates[h] or false
end
local invariantDetails={
    ["Client and API profile"]={["Invariant failed: unsupported client"]=true},
    ["Module ownership / load order"]={["Invariant failed: Local recording gate closed"]=true,["Invariant failed: Tournament production gate closed"]=true,["Invariant failed: Showdown production gate closed"]=true,["Invariant failed: Player build simulation gate open"]=true,["Invariant failed: Required competitive preference gate closed"]=true},
    ["Duel result presentation"]={["Invariant failed: duel result owner missing"]=true,["Invariant failed: unexpected result resources"]=true},
    ["Optional sound packs"]={["Invariant failed: countdown audio owner missing"]=true},
    ["Detector capability and state"]={["Invariant failed: live scope invalid"]=true,["Invariant failed: native detector must not assign ranking authority"]=true,["Invariant failed: trace bound exceeded"]=true},
    ["Group roster snapshot"]={["Invariant failed: invalid roster"]=true,["Invariant failed: roster exceeds raid limit"]=true},
    ["Addon presence snapshot"]={["Invariant failed: unknown presence status"]=true},
    ["Opponent discovery"]={["Invariant failed: invalid discovery state"]=true},
    ["Competitive storage"]={["Invariant failed: invalid storage scope"]=true},
    ["Feature availability"]={["Invariant failed: Invalid capability projection"]=true,["Invariant failed: Invalid or duplicate feature status"]=true},
    ["Settings / defaults / bounds"]={["Invariant failed: Peek default changed"]=true,["Invariant failed: autoPeekMoving invalid"]=true,["Invariant failed: reduceMotion invalid"]=true,["Invariant failed: showTooltips invalid"]=true,["Invariant failed: showGameMenuButton invalid"]=true,["Invariant failed: showInCompartment invalid"]=true,["Invariant failed: invalid icon mode"]=true,["Invariant failed: minimapSize outside bounds"]=true,["Invariant failed: widgetSize outside bounds"]=true,["Invariant failed: minimapTransparency outside bounds"]=true,["Invariant failed: widgetTransparency outside bounds"]=true,["Invariant failed: menuScale outside bounds"]=true,["Invariant failed: fontScale outside bounds"]=true,["Invariant failed: favorites bound"]=true},
    ["War Games client gate and setup"]={["Invariant failed: Retail module loaded on Forever"]=true,["Invariant failed: War Games missing"]=true,["Invariant failed: no arena list"]=true,["Invariant failed: invalid arena selection"]=true,["Invariant failed: invalid bracket"]=true,["Invariant failed: invalid rules toggle"]=true,["Invariant failed: picker absent"]=true},
    ["Launcher / icon runtime"]={["Invariant failed: unexpected animation owner"]=true,["Invariant failed: minimap size mismatch"]=true,["Invariant failed: widget size mismatch"]=true},
}
local function ValidInvariant(id,value)
    return invariantDetails[id] and invariantDetails[id][value]==true
end
local function Assert(v,why) if not v then error("Invariant failed: "..why,0) end end
local function Check(id,profile,fn)
    if ids[id] then error("Duplicate health check") end
    ids[id]=true
    providers[#providers+1]={id=id,run=fn}
    shareLabels["Health / "..id]=true
end
-- Legacy registration calls cannot add synthetic or third-party scans to support.
function D.Register() return false end
-- Only fixed observation codes cross the persistence boundary. Failure
-- of advisory collection must never interrupt a gameplay owner.
function D.ObserveHistory(key)
    if ns.DeveloperEvidence then pcall(ns.DeveloperEvidence.Observe,key) end
    local S=ns.Settings
    if S and S.RecordDiagnosticEvidence then
        local ok,value=pcall(S.RecordDiagnosticEvidence,key)
        return ok and value==true
    end
    return false
end
function D.ObserveTrace(kind,value)
    if kind=="peer" and ns.DeveloperEvidence then pcall(ns.DeveloperEvidence.Observe,value) end
    local S=ns.Settings
    if S and S.RecordDiagnosticTrace then
        local ok,recorded=pcall(S.RecordDiagnosticTrace,kind,value)
        return ok and recorded==true
    end
    return false
end
function D.ObserveDuelTrace(trace)
    local S=ns.Settings
    if not S or not S.DiagnosticDuelReason or type(trace)~="table" or #trace==0 then return end
    local final=trace[#trace]
    local _,terminal,issue=S.DiagnosticDuelReason(final.reason)
    if final.state~="idle" or not terminal then return end
    local first=#trace
    while first>1 and #trace-first<11 and trace[first-1].state~="idle" and trace[first-1].state~="unavailable" do first=first-1 end
    local base=Plain(trace[first].time)
    local parts,lastTime={},0
    for i=first,#trace do
        local row=trace[i]
        if S.DiagnosticDuelReason(row.reason) then
            local stamp=Plain(row.time)
            local elapsed=type(base)=="number" and type(stamp)=="number" and stamp-base
            local time="?"
            if type(elapsed)=="number" and elapsed==elapsed and elapsed>=lastTime and elapsed<=3600 then
                lastTime=math.floor(elapsed);time=tostring(lastTime)
            end
            parts[#parts+1]=row.reason.."@"..time
        end
    end
    D.ObserveTrace(issue and "duel_issue" or "duel_end",table.concat(parts,","))
end
do
    local codes={
        ADDON_ACTION_BLOCKED="protected_action",ADDON_ACTION_FORBIDDEN="protected_action",
        LUA_WARNING="lua_warning",["Native Lua error"]="native_error",BugGrabber="external_error",
        ["Duel detection callback"]="duel_listener",["Competitive lifecycle"]="competitive_incident",
        ["Showdown history"]="showdown_incident",Coordinator="scan_incident",
    }
    function D.RecordHistoryIncident(kind)
        D.ObserveHistory(codes[kind] or (kind:sub(1,6)=="Check " and "scan_incident" or "other_incident"))
    end
end
function D.Record(kind,message,amount,action)
    kind=SafeText(kind,60); message=SafeText(message,1800)
    amount=Plain(amount)
    if type(amount)~="number" or amount~=amount or amount<1 or amount>1000000 or amount%1~=0 then amount=1 end
    D.RecordHistoryIncident(kind)
    if ns.DeveloperEvidence then pcall(ns.DeveloperEvidence.RecordIncident,kind,message,amount,action) end
    -- Source locations are allowlisted by Settings; never retain raw text.
    local category=kind=="Native Lua error" and "native_error" or kind=="BugGrabber" and "external_error" or kind=="LUA_WARNING" and "lua_warning"
    if category then
        local source,line=message:gsub("\\","/"):match("^Interface/AddOns/DuelsReimagined/([%w_/%-]+)%.lua:(%d+):")
        if not source then source,line=message:match("^DuelsReimagined/([%w_/%-]+)%.lua:(%d+):") end
        if source and line then D.ObserveTrace("error",category.."@"..source..":"..line) end
    end
    for _,item in ipairs(incidents) do
        if item.kind==kind and item.message==message then
            item.count=math.min(1000000,item.count+amount); item.latest=Stamp(); return
        end
    end
    local stamp=Stamp()
    incidents[#incidents+1]={kind=kind,message=message,count=amount,first=stamp,latest=stamp}
    if #incidents>32 then table.remove(incidents,1) end
end
function D.GetIncidents() return Copy(incidents) end
function D.ClearIncidents()
    incidents={};triagePrevious=nil
    if ns.DeveloperEvidence and ns.DeveloperEvidence.ClearIncidents then pcall(ns.DeveloperEvidence.ClearIncidents) end
end
-- Observe attributable protected actions here; automatic native capture is
-- owned by DiagnosticAudit and preserves the previous error handler.
local driver=CreateFrame("Frame")
for _,event in ipairs({"ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN","LUA_WARNING"}) do
    pcall(driver.RegisterEvent,driver,event)
end
driver:SetScript("OnEvent",function(_,event,a,b)
    local name=Plain(a)
    if type(name)~="string" then return end
    if event=="LUA_WARNING" then
        if name:lower():find("duelsreimagined",1,true) then D.Record(event,name) end
    elseif name=="DuelsReimagined" then
        local action=SafeText(b,100)
        local stack=""
        if type(debugstack)=="function" then
            local ok,value=pcall(debugstack,2,20,0)
            if ok then stack=SafeText(value,1600) end
        end
        D.Record(event,action.."\n"..stack,1,action)
    end
end)
local function ImportErrors()
    local bg,why,reader=ns.DiagnosticAudit.BugGrabberAPI()
    if not bg then
        return "SKIP",why=="incompatible" and "BugGrabber public reader incompatible." or
            "BugGrabber not loaded; native capture coverage is checked separately."
    end
    local ok,items=pcall(reader,bg)
    if not ok or type(Plain(items))~="table" then return "SKIP","BugGrabber history unavailable." end
    local found,older=0,0
    local session
    if type(bg.GetSessionId)=="function" then
        local good,value=pcall(bg.GetSessionId,bg)
        if good then session=Plain(value) end
    end
    for _,e in pairs(items) do
        if type(Plain(e))=="table" then
            local m,stack=SafeText(e.message,1800),SafeText(e.stack,3000)
            if (m.." "..stack):lower():find("duelsreimagined",1,true) then
                if type(session)=="number" and Plain(e.session)~=session then
                    older=older+1
                else
                found=found+1
                -- Do not inflate counts by reimporting the same cached error.
                local msg=m.."\n"..stack:sub(1,1200)
                msg=msg:sub(1,1800)
                local previous=0
                for _,item in ipairs(incidents) do
                    if item.kind=="BugGrabber" and item.message==msg then previous=item.count;break end
                end
                local count=Plain(e.counter)
                if type(count)~="number" or count~=count or count<1 or count%1~=0 then count=1 end
                count=math.min(1000000,count)
                if count>previous then D.Record("BugGrabber",msg,count-previous) end
                end
            end
        end
    end
    local paused=false
    if type(bg.IsPaused)=="function" then
        local good,value=pcall(bg.IsPaused,bg);paused=good and Plain(value)==true
    end
    return (found>0 or paused) and "WARN" or "PASS",
        tostring(found).." attributable current-session cached error(s); "..older..
        " older error(s) excluded. "..(paused and "Collector paused. " or "")..
        "Database read only; not proof of no uncaught errors."
end
Check("Client and API profile","health",function()
    local k=ns.Client.Kind()
    Assert(k=="forever" or k=="retail","unsupported client")
    return "PASS",k
end)
-- The owner audit and report validator share the same fixed identifiers.
do
    local owners={"Client","Settings","Group","DuelDetection",
        "Communication","Presence","OpponentDiscovery","PeerAgreement","ResultConfirmation","MatchLedger","PersonalHistory","CompetitiveStorage","CompetitiveRules","RatingEngine","LeaderboardSync","SyncProtocol","CompetitiveIntegrity","SeasonRules","CompetitiveLifecycle","Style","Motion","Widgets","Window","Search",
        "Header","Navigation","Options","AddonStatus","AccessIcons","BlizzardLanding","CompetitivePreview","CompetitiveUI","MyProfile",
        "RuntimeSafety","EventAudit","DuelBoundary","DuelReadiness","DuelPreparation","CombatRecorder","CombatReviewMetrics",
        "BurstReview","DualReview","PublicProfile","ShowdownSession","TournamentSession","TournamentRegistration",
        "Challenges","Achievements","DuelistTitles","DuelistCollections","PersonalRecords","CareerMilestones","Objectives"}
    local methods={
        {"CombatRecorder","EnableAutomatic"},{"CombatRecorder","GetResources"},
        {"DualReview","BeginAutomatic"},{"DualReview","FinishAutomatic"},{"DualReview","Share"},
        {"PublicProfile","RequestFor"},{"PublicProfile","CanCommunicate"},
        {"ShowdownSession","IsEnabled"},{"ShowdownSession","CanCommunicate"},
        {"TournamentSession","GetProjection"},{"TournamentSession","CanCommunicate"},
        {"CompetitiveStorage","ReadLocalHistory"},{"CompetitiveStorage","LocalRecordingEnabled"},
        {"CompetitiveStorage","TournamentEnabled"},{"Achievements","Evaluate"},
        {"DuelistTitles","Read"},{"PersonalRecords","Evaluate"},
        {"CompetitivePreview","TestEnabled"},{"CompetitivePreview","IsActive"}
    }
    local retail={"WarGames","SpectatorBroadcast","SpectatorIntro","SpectatorPreview"}
    local excluded={"WarGames","SpectatorIntro","SpectatorPreview"}
    local known={missing_owner={},missing_callable={},unexpected_owner={}}
    for _,key in ipairs(owners)do known.missing_owner[key]=true end
    for _,key in ipairs(retail)do known.missing_owner[key]=true end
    for _,key in ipairs(excluded)do known.unexpected_owner[key]=true end
    for _,entry in ipairs(methods)do known.missing_callable[entry[1].."."..entry[2]]=true end
    local uiMethods={{"Search","Query"},{"Search","Register"},{"Search","Open"},{"Options","Show"},
        {"Options","Refresh"},{"Navigation","SelectKey"},{"DiagnosticsUI","Open"},{"Header","CloseSearch"},{"DuelHUD","Refresh"},{"OptionsPreview","Create"},{"MyProfile","Render"}}
    for _,entry in ipairs(uiMethods)do known.missing_callable[entry[1].."."..entry[2]]=true end
    function D.ValidOwnerToken(kind,key)
        return known[kind] and known[kind][key]==true or false
    end
    function D.GetOwnershipEvidence()
        local issues={}
        local function Missing(kind,key)issues[#issues+1]={kind=kind,key=key} end
        for _,key in ipairs(owners)do if type(ns[key])~="table" then Missing("missing_owner",key) end end
        local function Methods(list)
            for _,entry in ipairs(list)do
                local owner=ns[entry[1]]
                if type(owner)~="table" or type(owner[entry[2]])~="function" then
                    Missing("missing_callable",entry[1].."."..entry[2])
                end
            end
        end
        Methods(methods)
        Methods(uiMethods)
        if ns.Client and ns.Client.IsRetail and ns.Client.IsRetail() then
            for _,key in ipairs(retail)do if type(ns[key])~="table" then Missing("missing_owner",key) end end
        elseif ns.Client and ns.Client.Kind and ns.Client.Kind()=="forever" then
            for _,key in ipairs(excluded)do if ns[key]~=nil then Missing("unexpected_owner",key) end end
        end
        return issues
    end
    function D.OwnershipLines(issues)
        local lines={}
        for _,kind in ipairs({"missing_owner","missing_callable","unexpected_owner"})do
            local prefix="Owner audit: "..kind.."="
            local line=prefix
            for _,issue in ipairs(issues)do
                if issue.kind==kind and D.ValidOwnerToken(kind,issue.key) then
                    local part=(line==prefix and "" or ",")..issue.key
                    if #line+#part>330 then lines[#lines+1]=line;line=prefix..issue.key
                    else line=line..part end
                end
            end
            if line~=prefix then lines[#lines+1]=line end
        end
        return lines
    end
    function D.ValidOwnershipLine(line)
        local kind,keys=line:match("^Owner audit: ([%a_]+)=(.+)$")
        if not kind or not known[kind] then return false end
        local found,seen={},{}
        for key in keys:gmatch("[^,]+")do
            if not known[kind][key] or seen[key] then return false end
            found[#found+1]=key;seen[key]=true
        end
        return #found>0 and table.concat(found,",")==keys
    end
end
Check("Module ownership / load order","health",function()
    local issues=D.GetOwnershipEvidence()
    if #issues>0 then
        D.Record("Check Module ownership / load order","Required module or callable unavailable.")
        return "FAIL",table.concat(D.OwnershipLines(issues),"\n")
    end
    Assert(ns.CompetitiveStorage.LocalRecordingEnabled()==true,"Local recording gate closed")
    Assert(ns.CompetitiveStorage.TournamentEnabled()==true,"Tournament production gate closed")
    Assert(ns.ShowdownSession.IsEnabled()==true,"Showdown production gate closed")
    Assert(ns.CompetitivePreview.TestEnabled()==false and ns.CompetitivePreview.IsActive()==false,"Player build simulation gate open")
    Assert(ns.Settings.Get("competitiveConsent")==true and ns.Settings.Get("showdownConsent")==true,
        "Required competitive preference gate closed")
    return "PASS","Core/UI owners, production gates and callable progression/exchange boundaries present. Peer delivery and gameplay not tested."
end)
Check("Duel result presentation","health",function()
    Assert(ns.DuelResult and ns.DuelResult.GetDiagnosticResources,"duel result owner missing")
    local r=ns.DuelResult.GetDiagnosticResources()
    Assert(r.timers<=1 and r.subscriptions<=1,"unexpected result resources")
    return "PASS","Read-only local result presentation; no rating or history writes. Live appearance not verified."
end)
Check("Optional sound packs","health",function()
    Assert(ns.CountdownAudio and ns.CountdownAudio.GetPackStatus,"countdown audio owner missing")
    local state,countdown,fight,detail=ns.CountdownAudio.GetPackStatus()
    local victory,defeat=ns.CountdownAudio.GetResultSoundCounts()
    return state=="ready" and "PASS" or "WARN",
        detail.."; "..countdown.." countdown packs / "..fight.." FIGHT! sounds / "..victory.." victory / "..defeat.." defeat / "..ns.CountdownAudio.GetSharedSoundCount().." SharedMedia sounds. Playback not tested."
end)
Check("Media playback evidence","health",function()
    local audio=ns.AudioPlayback
    if not audio or not audio.GetMediaHealth then return "SKIP","Playback observations unavailable." end
    local r=audio.GetMediaHealth()
    local detail=r.observed.." native file playback attempt(s); "..r.rejected.." rejected; "..
        r.suppressed.." retry attempt(s) deferred; "..r.pending.." path/channel cooldown(s) active. "..
        "Native rejection does not establish a missing asset; sound settings or transient errors may be involved. No file paths collected in reports."
    if r.pending>0 then return "WARN",detail end
    if r.observed==0 then return "SKIP",detail end
    return r.rejected>0 and "SKIP" or "PASS",detail
end)
Check("Detector capability and state","health",function()
    local d=ns.DuelDetection.GetSnapshot()
    Assert(d.scope=="LOCAL","live scope invalid")
    Assert(not d.last or d.last.rankEligible==false,"native detector must not assign ranking authority")
    Assert(#d.trace<=24,"trace bound exceeded")
    local flags={}
    for _,k in ipairs({"request","finish","system","world","death","outgoing","countdown","knockout","retreat"}) do
        flags[#flags+1]=k.."="..tostring(d.capabilities[k]==true)
    end
    return d.state=="unavailable" and "WARN" or "PASS",
        d.state.." / "..d.reason.."; "..table.concat(flags,", ")
end)
-- B19: bounded evidence from existing owner callbacks, no synthetic duel.
for _,entry in ipairs({{"Duel final dispatch","dispatch"},{"Local history events","history"},
    {"Combat Review events","review"},{"Result card events","result"}})do
    local name,key=entry[1],entry[2]
    Check(name,"health",function()
        if not ns.EventAudit then return "SKIP","Event accounting unavailable." end
        if key=="review" and ns.Client.CombatReviewEnabled==false then return "SKIP","Disabled" end
        return ns.EventAudit.Check(key)
    end)
end
Check("Group roster snapshot","health",function()
    local g=ns.Group.GetSnapshot()
    Assert(type(g.members)=="table" and type(g.revision)=="number","invalid roster")
    Assert(#g.members<=40,"roster exceeds raid limit")
    return g.complete and "PASS" or "SKIP",g.mode.."; members="..#g.members.."; complete="..tostring(g.complete)
end)
Check("Addon presence snapshot","health",function()
    local p=ns.Presence.GetSnapshot()
    local counts={}
    for _,m in ipairs(p.members) do
        local status=m.status
        Assert(status=="confirmed" or status=="checking" or status=="unknown" or
            status=="self" or status=="offline","unknown presence status")
        counts[status]=(counts[status] or 0)+1
    end
    return p.transport=="ready" and "PASS" or "SKIP",
        "Transport="..tostring(p.transport).."; confirmed="..(counts.confirmed or 0)..
        "; unknown="..(counts.unknown or 0).."; no messages sent."
end)
Check("Opponent discovery","health",function()
    local p=ns.OpponentDiscovery.GetSnapshot()
    Assert(p.scope=="LOCAL" and p.rankEligible==false,"invalid discovery state")
    -- Safe evidence for two-client preference tests: never include a name,
    -- GUID, nonce, route, or raw offer in the support report.
    local localMode=ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.GetPreferredMode and ns.CompetitiveLifecycle.GetPreferredMode()
    local peerMode=p.state=="compatible" and type(p.rankOffer)=="string" and p.rankOffer:match("^([RU])|")
    local resources=ns.OpponentDiscovery.GetDiagnosticResources and ns.OpponentDiscovery.GetDiagnosticResources() or {}
    return "PASS",p.state.." / "..p.reason..
        "; selected="..(localMode=="Ranked" and "Ranked" or localMode=="Unranked" and "Unranked" or "Unknown")..
        "; peer="..(peerMode=="R" and "Ranked" or peerMode=="U" and "Unranked" or "Unknown")..
        "; observers="..math.min(32,math.max(0,tonumber(resources.observers) or 0))..
        "; pending="..math.min(33,math.max(0,tonumber(resources.pending) or 0))
end)
Check("Preference migration protection","health",function()
    if not ns.Settings or not ns.Settings.GetStorageHealth then return "SKIP","Storage audit unavailable." end
    return ns.Settings.GetStorageHealth()
end)
local function PendingSeason(stamp)
    local store=ns.CompetitiveStorage
    if not store or type(store.PeerEpoch)~="function" then return nil end
    local good,epoch=pcall(store.PeerEpoch)
    epoch=good and ns.RuntimeSafety.Plain(epoch,nil,"number")
    stamp=ns.RuntimeSafety.Plain(stamp,nil,"number")
    if type(epoch)~="number" or type(stamp)~="number" or not (stamp<epoch) then return nil end
    local ok,label=pcall(date,"!%Y-%m-%d %H:%M UTC",epoch)
    return "Ranked season has not opened"..(ok and type(label)=="string" and ("; opens "..label) or "").."."
end
Check("Competitive evidence integrity","health",function()
    if not ns.CompetitiveStorage.CheckPeerIntegrity then return "SKIP","Evidence audit unavailable." end
    local ok,stamp=pcall(GetServerTime)
    if not ok or not ns.RuntimeSafety.Plain(stamp,nil,"number") then return "SKIP","Server clock unavailable." end
    local pending=PendingSeason(stamp)
    if pending then return "SKIP",pending.." No peer evidence assessed." end
    return ns.CompetitiveStorage.CheckPeerIntegrity(stamp)
end)
Check("Competitive storage","health",function()
    local p=ns.CompetitiveStorage.GetSnapshot()
    Assert(p.scope=="LOCAL" and p.rankEligible==false,"invalid storage scope")
    local validation=StorageEvidence(p)
    if p.state~="ready" then
        local reason=FixedToken(p.reason,storageReasons,"unknown")
        return reason=="identity_unavailable" and "SKIP" or "FAIL","Storage unavailable: "..reason.."; data preserved.\n"..validation
    end
    local detail="Schema v"..p.version.."; "..(p.prepared and "prepared" or "preparation pending")
    -- Schema validity alone does not mean another duel can be recorded.
    -- Read the existing detached capacity projection; never repair or prune.
    local capacity=ns.CompetitiveStorage.ReadLocalCapacity()
    if not capacity then return "WARN",detail.."; capacity unavailable.\n"..validation end
    local h,l=capacity.history,capacity.ledger
    detail=detail.."; local history "..h.used.."/"..h.limit.."; competitive evidence "..l.used.."/"..l.limit.."."
    if h.state=="full" or l.state=="full" then
        return "WARN",detail.." Storage limit reached; existing data preserved.\n"..validation
    elseif h.state=="near_capacity" or l.state=="near_capacity" then
        return "WARN",detail.." Approaching storage limit.\n"..validation
    end
    return "PASS",detail.."\n"..validation
end)
-- Keep the old fixed label valid when reading previous support reports.
-- It is not a registered provider and cannot run a research probe.
shareLabels["Health / Post-duel meter research"]=true
Check("Duel recording","health",function()
    local p=ns.CompetitiveLifecycle.GetSnapshot()
    return p.localRecording and "PASS" or "WARN",p.localRecording and "Local recording enabled." or "Local duel history is not enabled in this build."
end)
-- The character owner validates identity and history. Never open a second
-- history here or treat a level threshold as permission to play Ranked.
local progressionText={
    waiting="Waiting for character identity.",
    unavailable="Character history unavailable.",
    invalid="Character progression is inconsistent.",
    ready="Character history ready.",
    met="Duel Level requirement met.",
    early="Duel Level requirement pending.",
    full="Character history full. Duel XP continues without new history entries."
}
local function ProgressionDetail()
    local store,H=ns.CompetitiveStorage,ns.PersonalHistory
    if not store or type(store.ReadDuelProgression)~="function" or not H
        or type(H.ProjectDuelLevel)~="function" or type(H.GetCapacity)~="function" then
        return "FAIL",progressionText.unavailable
    end
    local view,why=store.ReadDuelProgression()
    if view==nil then
        if why=="identity_unavailable" then return "SKIP",progressionText.waiting end
        return "FAIL",progressionText.unavailable
    end
    if type(view)~="table" or view.scope~="LOCAL" or view.state~="ready" or view.policy~=1 then
        return "FAIL",progressionText.invalid
    end
    local used,n,limit=view.historyUsed,view.completed,H.GetCapacity()
    local expected=H.ProjectDuelLevel(view.totalXP)
    if not expected or type(used)~="number" or used<0 or used>limit or used~=math.floor(used)
        or type(n)~="number" or n<0 or (n>used and used<limit) or n~=math.floor(n)
        or view.historyLimit~=limit or view.historyFull~=(used==limit)
        -- V1 totals must be possible for this many qualifying outcomes.
        or view.totalXP<n*100 or view.totalXP>n*125 or view.totalXP%25~=0 then
        return "FAIL",progressionText.invalid
    end
    for key,value in pairs(expected) do
        if view[key]~=value then return "FAIL",progressionText.invalid end
    end
    -- Counts remain on separate local-only lines outside the report allowlist.
    local summary=view.historyFull and progressionText.full or progressionText.ready
    local threshold=view.meetsUnlockLevel and progressionText.met or progressionText.early
    return view.historyFull and "WARN" or "PASS",summary..
        "\n"..threshold.."\nQualifying duels: "..n..(view.historyFull and "" or "/"..used).."\nTotal XP: "..view.totalXP
end
Check("Duel progression","health",ProgressionDetail)
Check("Ranked exchange","health",function()
    local p=ns.CompetitiveLifecycle.GetSnapshot()
    if not p.peerEnabled then
        local ok,stamp=pcall(GetServerTime)
        local pending=ok and PendingSeason(stamp)
        return "SKIP",pending or "Ranked exchange configuration is not ready."
    end
    local comm=ns.Communication
    if not comm or not comm.GetAvailability then return "SKIP","Current messaging availability not confirmed." end
    local ready=comm.GetAvailability()
    local detail=ready and "Ranked transport configured and available; peer delivery not verified." or "Ranked configuration ready; addon communication currently unavailable."
    if p.lastCountdownMode=="Ranked candidate" or p.lastCountdownMode=="Unranked" then
        local requested=p.lastRequestedMode=="Ranked" and "Ranked" or p.lastRequestedMode=="Unranked" and "Unranked" or "Unknown"
        detail=detail.."\nLast challenge: "..requested.."; countdown: "..p.lastCountdownMode
    end
    local seconds,path=Plain(p.lastSettlementSeconds),Plain(p.lastSettlementPath)
    if type(seconds)=="number" and seconds>=0 and seconds<=999
        and (path=="acknowledged" or path=="timeout") then
        detail=detail..string.format("\nLast saved ranked confirmation: %.1f s (%s)",seconds,path)
    end
    return ready and "PASS" or "SKIP",detail
end)
Check("Tournament availability","health",function()
    local enabled=ns.CompetitiveStorage.TournamentEnabled()
    return enabled and "PASS" or "SKIP",enabled and "Group tournament feature enabled; peer delivery not tested." or "Tournament transport unavailable in this build."
end)
Check("Feature availability","health",function()
    if not ns.Client.GetFeatureCapabilities then return "SKIP","Feature status provider unavailable." end
    local s=ns.Client.GetFeatureCapabilities(true)
    Assert(type(s)=="table" and type(s.rows)=="table","Invalid capability projection")
    -- PASS is for the read-only status check, never a gameplay claim.
    -- Waiting for a peer and unsupported client features are normal states.
    local expected={detection=true,communication=true,storage=true,history=true,review=true,burst=true,
        readiness=true,ranked=true,profiles=true,tournament=true,boundary=true,wargames=true}
    local known={available=true,limited=true,restricted=true,waiting=true,unsupported=true,
        problem=true,unknown=true,disabled=true}
    local seen,problem,unknown={},false,false
    for _,r in ipairs(s.rows) do
        Assert(type(r)=="table" and type(r.key)=="string" and (expected[r.key] or r.key=="client")
            and not seen[r.key] and known[r.state],"Invalid or duplicate feature status")
        seen[r.key]=true
        if r.state=="problem" then problem=true end
        if r.state=="unknown" then unknown=true end
    end
    for key in pairs(expected) do if not seen[key] then unknown=true end end
    return problem and "WARN" or unknown and "SKIP" or "PASS",ns.Client.FormatFeatureCapabilities(s),s
end)
Check("Settings / defaults / bounds","health",function()
    local S=ns.Settings
    Assert(S.GetDefault("autoPeekMoving")==true,"Peek default changed")
    for _,key in ipairs({"autoPeekMoving","reduceMotion","showTooltips","showGameMenuButton","showInCompartment"}) do
        Assert(type(S.Get(key))=="boolean",key.." invalid")
    end
    local mode=S.Get("iconMode")
    Assert(mode=="minimap" or mode=="widget" or mode=="both" or mode=="none","invalid icon mode")
    for _,v in ipairs({{"minimapSize",24,64},{"widgetSize",24,128},{"minimapTransparency",0,.9},
        {"widgetTransparency",0,.9},{"menuScale",S.MIN_SCALE,S.MAX_SCALE},
        {"fontScale",S.MIN_FONT_SCALE,S.MAX_FONT_SCALE}}) do
        local n=S.Get(v[1]);Assert(type(n)=="number" and n>=v[2] and n<=v[3],v[1].." outside bounds")
    end
    Assert(#S.GetWarGamesArenaFavorites()<=32,"favorites bound")
    return "PASS","Validated current normalized settings; no preferences changed."
end)
Check("War Games client gate and setup","health",function()
    if not ns.Client.IsRetail() then
        Assert(ns.WarGames==nil,"Retail module loaded on Forever")
        return "SKIP","Retail-only by design."
    end
    local W=ns.WarGames;Assert(W,"War Games missing")
    local maps=W.GetMaps();Assert(#maps>0,"no arena list")
    for _,key in ipairs({"player","host"}) do
        local cfg=W.GetConfig(key)
        Assert(cfg and maps[cfg.map],"invalid arena selection")
        Assert(cfg.bracket==2 or cfg.bracket==3 or cfg.bracket==5,"invalid bracket")
        Assert(type(cfg.tournamentRules)=="boolean","invalid rules toggle")
    end
    Assert(ns.WarGamesArenaPicker and type(ns.WarGamesArenaPicker.Open)=="function","picker absent")
    return "PASS",#maps.." reference maps; both setup pages valid. Availability not verified."
end)
Check("Launcher / icon runtime","health",function()
    local a=ns.AccessIcons.GetRuntimeState()
    Assert(a.animationOwner=="UI/Motion.lua","unexpected animation owner")
    Assert(a.minimapSize==ns.Settings.Get("minimapSize"),"minimap size mismatch")
    Assert(a.widgetSize==ns.Settings.Get("widgetSize"),"widget size mismatch")
    return "PASS","Mode="..a.mode.."; minimap="..a.minimapSize.."; widget="..a.widgetSize
end)
Check("Incident history / Lua error integration","health",function()
    return ImportErrors()
end)
Check("Native Lua error capture","health",function()
    return ns.DiagnosticAudit.ErrorCoverage()
end)
Check("Addon CPU metrics","health",function()
    return ns.DiagnosticAudit.Performance()
end)
Check("Layout recovery","health",function()
    if not ns.LayoutRecovery then return "SKIP","Layout preview unavailable." end
    return ns.LayoutRecovery.Health()
end)
Check("Resource ownership trends","health",function()
    if not ns.DiagnosticAudit or not ns.DiagnosticAudit.ResourceHealth then
        return "SKIP","Manual resource comparison unavailable."
    end
    return ns.DiagnosticAudit.ResourceHealth()
end)
Check("UI geometry audit","health",function()
    return "SKIP","UI traversal requires the cancellable player scan."
end)
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Plain(v) end
end
local function Combat()
    if type(InCombatLockdown)~="function" then return false end
    local ok,v=pcall(InCombatLockdown)
    if not ok then return true end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v)
        if not good or secret then return true end
    end
    if type(canaccessvalue)=="function" then
        local good,allowed=pcall(canaccessvalue,v)
        if not good or allowed~=true then return true end
    end
    return v~=false and v~=nil
end
local function Version(v)
    v=Plain(v)
    if type(v)=="string" and #v<=32 and v:match("^v?%d[%d%.]*$") then return v end
    return "unavailable"
end
local function Digits(v)
    v=Plain(v)
    if type(v)=="number" and v==v and v>=0 and v<=999999999 and v%1==0 then return tostring(v) end
    if type(v)=="string" and #v<=9 and v:match("^%d+$") then return v end
    return "unavailable"
end
local function Manifest(v)
    v=Plain(v)
    return type(v)=="string" and #v==64 and v:match("^[0-9a-f]+$") and v or "unavailable"
end
local function Flag(v)return v==true and "enabled" or v==false and "disabled" or "unavailable" end
local function Metadata()
    local v,b,interface
    if type(GetBuildInfo)=="function" then
        local ok,ver,build,_,toc=pcall(GetBuildInfo)
        if ok then v,b,interface=Version(ver),Digits(build),Digits(toc) end
    end
    local lifecycle=Read(ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.GetSnapshot)
    lifecycle=type(lifecycle)=="table" and lifecycle or {}
    local getter=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local metadataOK,declared=false,nil
    if type(getter)=="function" then metadataOK,declared=pcall(getter,"DuelsReimagined","Version") end
    local readable=metadataOK and Plain(declared)
    return {version=Version(readable),versionStatus=metadataOK and type(declared)=="nil" and "not_declared" or nil,
        game=v or "unavailable",build=b or "unavailable",interface=interface or "unavailable",
        manifest=Manifest(ns.CompetitiveManifest and ns.CompetitiveManifest.fingerprint),
        recording=Flag(Plain(lifecycle.localRecording)),exchange=Flag(Plain(lifecycle.peerEnabled))}
end
function D.GetLast() return Copy(last) end
function D.IsRunning() return running or pendingAudit~=nil end
local function NewScan()
    return {mode="health",stamp=Stamp(),client=ns.Client.Kind(),rows={},counts={},metadata=Metadata()}
end
local function Add(r,id,status,detail,ms)
    r.rows[#r.rows+1]={id=id,status=status,detail=SafeText(detail,16000),ms=ms}
    r.counts[status]=(r.counts[status] or 0)+1
end
local function Step(r,i)
    local p=providers[i]
    if not p then return true end
    local t=Clock()
    local ok,status,detail,evidence=pcall(p.run)
    local recorded=false
    -- Only the read-only capability projection may be retried. Never call
    -- gameplay, transport registration, storage writers, or general repair hooks.
    if not ok and p.id=="Feature availability" and not Combat() then
        D.Record("Check "..p.id,SafeText(status));recorded=true
        local good,nextStatus,nextDetail,nextEvidence=pcall(p.run)
        r.recovery=good and "recovered" or "failed"
        ok,status,detail,evidence=good,nextStatus,nextDetail,nextEvidence
    end
    local done=Clock()
    if not ok then
        detail=SafeText(status);status="FAIL"
        if not recorded then D.Record("Check "..p.id,detail) end
        if not ValidInvariant(p.id,detail) then
            if ns.DeveloperEvidence then pcall(ns.DeveloperEvidence.RecordIncident,"Health check error",detail) end
            detail="Check execution exception; source coverage may be incomplete.\n"..detail
        end
    elseif p.id=="Feature availability" then r.capabilities=evidence end
    if status~="PASS" and status~="WARN" and status~="SKIP" and status~="FAIL" then
        status="FAIL";detail="Invalid health check response."
    end
    local ms=t and done and math.max(0,done-t) or nil
    if ms then r.ms=(r.ms or 0)+ms;r.peakSlice=math.max(r.peakSlice or 0,ms) end
    Add(r,"Health / "..p.id,status,detail,ms)
    return false
end
local featureOrder={"client","detection","communication","storage","history","review","burst","readiness","ranked","profiles","tournament","boundary","wargames"}
local featureAllowed={available=true,limited=true,restricted=true,waiting=true,unsupported=true,problem=true,unknown=true,disabled=true}
local integrationOrder={"EllesmereUI","ConsolePort","HorizonSuite"}
local function FeatureProjection(s)
    if type(Plain(s))~="table" or type(Plain(s.rows))~="table" then return nil end
    local byKey={}
    for i=1,math.min(#s.rows,20) do
        local row=Plain(s.rows[i])
        if type(row)=="table" then
            local key,state=Plain(row.key),Plain(row.state)
            if type(key)=="string" and featureAllowed[state] then byKey[key]=state end
        end
    end
    local parts={}
    for _,key in ipairs(featureOrder)do if byKey[key] then parts[#parts+1]=key.."="..byKey[key] end end
    return #parts>0 and "Feature states: "..table.concat(parts,", ") or nil
end
local prepKeys={}
for k in ("prepHealth prepMana prepDurability prepPaladinAura prepShield prepFortitude prepShadowform prepIntellect prepMark prepShout prepSkyfury prepBronze prepLethalPoison prepUtilityPoison prepPet prepPetHealth prepSpirit prepShadowProtection prepThorns prepArmor prepAspect prepBlessing prepInnerFire prepWeapon"):gmatch("%S+")do prepKeys[k]=true end
local prepReasons={}
for k in ("value_unreadable aura_restricted aura_unreadable clock_unavailable charges_unreadable charge_count_unreadable cooldown_unreadable cooldown_flags_unreadable cooldown_disabled cooldown_timing_unreadable cooldown_api_missing gcd_unreadable"):gmatch("%S+")do prepReasons[k]=true end
local function PrepKey(k)
    if type(k)~="string" then return false end
    local id=k:match("^readiness:(%d+)$")
    return prepKeys[k] or id and #id<=8 and tonumber(id)>0 and tostring(tonumber(id))==id
        or k=="readiness:trinket:13" or k=="readiness:trinket:14"
end
local function PrepCount(n)
    return type(n)=="number" and n>=0 and n<=1000 and n%1==0
end
local function ReadinessProjection(s)
    local p=type(Plain(s))=="table" and Plain(s.readinessEvidence)
    if type(p)~="table" then return nil end
    local active,readable,unknown,cooldown=Plain(p.active),Plain(p.readable),Plain(p.unknown),Plain(p.cooldown)
    if type(active)~="boolean" or not PrepCount(readable) or not PrepCount(unknown) or type(cooldown)~="boolean" then return nil end
    if not active and (readable~=0 or unknown~=0) then return nil end
    local lines={"Readiness evidence: active="..tostring(active).."; readable="..readable.."; unknown="..unknown.."; cooldown_api="..(cooldown and "present" or "missing")}
    local checks=Plain(p.checks)
    local parts,seen={},{}
    if active and unknown>0 and type(checks)=="table" then
        for i=1,math.min(6,unknown) do
            local row=Plain(checks[i])
            if type(row)=="table" then
                local k,why=Plain(row.key),Plain(row.reason)
                if PrepKey(k) and type(why)=="string" and prepReasons[why] and not seen[k] then
                    seen[k]=true;parts[#parts+1]=k.."="..why
                end
            end
        end
    end
    if unknown>0 then
        table.sort(parts)
        lines[2]="Readiness unknown: "..(#parts>0 and table.concat(parts,", ") or "none_listed").."; omitted="..(unknown-#parts)
    end
    return lines
end
local function IntegrationProjection()
    local lines={}
    for _,name in ipairs(integrationOrder)do
        local loaded=Read(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded,name)
        local v=Version(Read(C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata,name,"Version"))
        lines[#lines+1]="Integration "..name..": "..(loaded==true and "loaded" or loaded==false and "not loaded" or "unavailable").."; version="..v
    end
    return lines
end
local function Finish(r)
    r.incidents=D.GetIncidents()
    if #r.incidents>0 then Add(r,"Incident ledger","WARN",#r.incidents.." captured incident(s).") end
    if T then
        local ok,analysis=pcall(T.Analyze,r,triagePrevious)
        if ok and type(analysis)=="table" then
            r.triage=analysis;triagePrevious=analysis
        else
            Add(r,"Diagnostic triage","WARN","Issue summary unavailable; individual health results retained.")
        end
    end
    r.featureDetail=FeatureProjection(r.capabilities)
    r.readinessDetails=ReadinessProjection(r.capabilities)
    r.integrationDetails=IntegrationProjection()
    r.capabilities=nil
    r.status=r.counts.FAIL and "FAIL" or r.counts.WARN and "WARN" or "PASS"
    r.previous=last and last.status or "none"
    local previous=last
    D.ObserveHistory("scan_complete")
    if r.status~="PASS" then D.ObserveHistory("scan_issues") end
    -- Tenths of a millisecond of scan work, not wall time.
    if type(r.ms)=="number" and type(r.peakSlice)=="number" and r.ms>=0 and r.ms<=100000 and r.peakSlice>=0 and r.peakSlice<=r.ms then
        D.ObserveTrace("scan",r.status.."@"..math.floor(r.ms*10+.5)..":"..math.floor(r.peakSlice*10+.5))
    end
    if ns.DiagnosticAudit then ns.DiagnosticAudit.MarkScanEnd() end
    if ns.DeveloperEvidence then
        local ok,value=pcall(ns.DeveloperEvidence.Collect,r,previous)
        if ok then r.developerEvidence=value end
    end
    last=r
    return Copy(r)
end
shareLabels["Incident ledger"]=true
shareLabels["Diagnostic triage"]=true
function D.ValidShareLabel(label)return type(label)=="string" and shareLabels[label]==true end
function D.BuildTriageReport(r)
    if not T or not r then return "Run Scan to create an issue summary." end
    local ok,value=pcall(T.Format,r.triage)
    return ok and value or "Issue summary unavailable; individual health checks remain available."
end
function D.Run()
    if D.IsRunning() then return nil,"Scan already running." end
    if Combat() then return nil,"Finish combat before scanning." end
    running=true
    local ok,result=pcall(function()
        local r=NewScan()
        for i=1,#providers do Step(r,i) end
        return Finish(r)
    end)
    running=false
    if not ok then D.Record("Coordinator",SafeText(result));return nil,"Health scan could not finish." end
    return result
end
function D.CancelPending()
    local job=pendingAudit;pendingAudit=nil
    if job and job.timer then job.timer:Cancel() end
end
-- Reuse the existing cancellable 150-object UI traversal. The synchronous
-- emergency scanner deliberately never traverses an entire frame tree.
local function AsyncStep(r,job)
    local p=providers[job.i]
    local A=ns.DiagnosticAudit
    if not p or p.id~="UI geometry audit" or not A or type(A.BeginUIAudit)~="function" then
        return Step(r,job.i),true
    end
    if not job.ui then
        local ok,fn=pcall(A.BeginUIAudit)
        if not ok or type(fn)~="function" then
            Add(r,"Health / UI geometry audit","FAIL","UI traversal could not start.")
            return false,true
        end
        job.ui=fn
    end
    local started=Clock()
    local ok,done,status,detail,summary=pcall(job.ui)
    local ended=Clock()
    if started and ended then
        local ms=math.max(0,ended-started)
        job.uiMs=(job.uiMs or 0)+ms
        r.ms=(r.ms or 0)+ms;r.peakSlice=math.max(r.peakSlice or 0,ms)
    end
    if ok and not done then return false,false end
    if not ok or (status~="PASS" and status~="WARN" and status~="SKIP" and status~="FAIL") then status="FAIL";summary=nil end
    local line="UI traversal could not finish."
    if type(summary)=="table" then
        local fields={summary.frames,summary.regions,summary.visible,summary.issueCount,summary.unreadable,summary.missingRoots,type(summary.deferred)=="table" and #summary.deferred}
        local valid=#fields==7
        for i=1,7 do
            local n=fields[i]
            if type(n)~="number" or n~=n or n<0 or n>1000000 or n%1~=0 then valid=false end
        end
        if valid then
            line=string.format("UI geometry: frames=%d; regions=%d; visible=%d; issues=%d; unreadable=%d; absent=%d; deferred=%d; limited=%s.",fields[1],fields[2],fields[3],fields[4],fields[5],fields[6],fields[7],tostring(summary.limited==true))
        else status="SKIP";line="UI traversal coverage unavailable." end
    end
    Add(r,"Health / UI geometry audit",status,line.."\n"..SafeText(detail,12000),job.uiMs)
    job.ui=nil
    return false,true
end
function D.RunAsync(_,callback,progress)
    if D.IsRunning() then return false,"Scan already running." end
    if Combat() then return false,"Finish combat before scanning." end
    if not C_Timer or type(C_Timer.NewTimer)~="function" then
        local r,err=D.Run();callback(r,err);return true
    end
    local r=NewScan()
    local job={i=1};pendingAudit=job
    local function Next()
        if pendingAudit~=job then return end
        job.timer=nil
        if Combat() then pendingAudit=nil;callback(nil,"Scan stopped for combat.");return end
        local ok,done,advance=pcall(AsyncStep,r,job)
        if not ok then
            pendingAudit=nil;D.Record("Coordinator",SafeText(done));callback(nil,"Health scan could not finish.");return
        end
        if done then
            pendingAudit=nil
            local good,result=pcall(Finish,r)
            if good then callback(result) else D.Record("Coordinator",SafeText(result));callback(nil,"Health scan could not finish.") end
            return
        end
        if progress then progress("Checking addon health ("..job.i.."/"..#providers..")...",job.i,#providers) end
        if advance then job.i=job.i+1 end
        if pendingAudit==job then job.timer=C_Timer.NewTimer(.01,Next) end
    end
    job.timer=C_Timer.NewTimer(.01,Next)
    return true
end
local SHARE_HEADER="Duels Reimagined Support Report | v2"
local TRIAGE_HEADER="Duels Reimagined Support Report | v3"
local UNIFIED_HEADER="Duels Reimagined Support Report | v4"
local EXTENDED_HEADER="Duels Reimagined Support Report | v5"
local LEGACY_DEVELOPER_HEADER="Duels Reimagined Support Report | v6"
local PREVIOUS_DEVELOPER_HEADER="Duels Reimagined Support Report | v7"
local DEVELOPER_HEADER="Duels Reimagined Support Report | v8"
local TECH_HEADER="Technical details (privacy-filtered):"
local HISTORY_PREFIX="Automatic diagnostic history (7 UTC days): "
local OMITTED="Unstructured or private detail omitted."
local SHARE_NOTE="Private details omitted. No data sent automatically. Review before sharing."
local SHARE_LIMIT=100
local function ShareStatus(v)
    v=Plain(v)
    return (v=="PASS" or v=="WARN" or v=="FAIL" or v=="SKIP") and v or "UNKNOWN"
end
local function ShareNumber(v)
    v=Plain(v)
    if type(v)=="number" and v==v and v>=0 and v<=1000000000 then return v end
end
local function ShareCount(v)return math.floor(ShareNumber(v) or 0)end
local function ShareMs(v)
    v=ShareNumber(v)
    return v and string.format("%.2f",v).." ms" or "unavailable"
end
local function MetadataLines(r,developer)
    local m=type(r.metadata)=="table" and r.metadata or {}
    local function State(v)return (v=="enabled" or v=="disabled") and v or "unavailable" end
    return {"Addon version: "..(developer and Version(m.version)=="unavailable" and m.versionStatus=="not_declared" and "not declared" or Version(m.version)),"Game version: "..Version(m.game),
        "Game build: "..Digits(m.build),"Interface: "..Digits(m.interface),
        "Advertised manifest: "..Manifest(m.manifest),
        "Local duel recording: "..State(m.recording),"Ranked exchange: "..State(m.exchange)}
end
-- Technical details are projected by provider-specific schemas. Unknown
-- error strings, arbitrary paths, identity fields and chat never pass.
-- Do not broaden these patterns to accept free text.
local detailExact={
    ["UI geometry audit"]={"UI traversal requires the cancellable player scan.","UI traversal could not start.","UI traversal could not finish.","UI traversal coverage unavailable."},
    ["Client and API profile"]={"retail","forever"},
    ["Module ownership / load order"]={"Core/UI owners, production gates and callable progression/exchange boundaries present. Peer delivery and gameplay not tested."},
    ["Duel result presentation"]={"Read-only local result presentation; no rating or history writes. Live appearance not verified."},
    ["Media playback evidence"]={"Playback observations unavailable."},
    ["Duel recording"]={"Local recording enabled.","Local duel history is not enabled in this build."},
    ["Duel progression"]={progressionText.waiting,progressionText.unavailable,progressionText.invalid,
        progressionText.ready,progressionText.met,progressionText.early,progressionText.full},
    ["Ranked exchange"]={"Ranked exchange configuration is not ready.","Current messaging availability not confirmed.","Ranked transport configured and available; peer delivery not verified.","Ranked configuration ready; addon communication currently unavailable."},
    ["Tournament availability"]={"Group tournament feature enabled; peer delivery not tested.","Tournament transport unavailable in this build."},
    ["Feature availability"]={"Feature status provider unavailable."},
    ["Settings / defaults / bounds"]={"Validated current normalized settings; no preferences changed."},
    ["War Games client gate and setup"]={"Retail-only by design."},
    ["Native Lua error capture"]={"Native handler active; forwards existing handler. Only path-attributable errors captured.","BugGrabber public reader available; its capture ownership is preserved.","BugGrabber global exists but its API is incompatible; handler ownership left untouched.","Another addon replaced the native handler.","Native capture is off. Start Capture to record later Lua errors.","Native error handler unavailable; automatic capture could not start."},
    ["Incident history / Lua error integration"]={"BugGrabber not loaded; native capture is optional.","BugGrabber not loaded; native capture coverage is checked separately.","BugGrabber public reader incompatible.","BugGrabber history unavailable."},
    ["Preference migration protection"]={"Storage audit unavailable.","Preferences not loaded.","Account preferences unreadable; original root preserved. Changes are session-only.","Character preferences unreadable; original root preserved.","Character preference schema unreadable; original root preserved.","Combat Review storage invalid; original archive preserved.","Both current and legacy review archives exist; legacy sources preserved.","Review validator not loaded.","Legacy review migration blocked; original records and notes preserved.","Legacy review migration pending; validation passed without writing.","Saved review metadata exceeds scan coverage; archive preserved.","Saved review metadata invalid; archive preserved.","Account and character preference roots readable; review metadata and migration boundary checked. Not a complete record-content audit."},
    ["Resource ownership trends"]={"Manual resource comparison unavailable.","No manual resource snapshots this session. Open Resource check to compare warmed-up ownership.","Historical manual samples; this health check does not capture resources again."},
    ["Layout recovery"]={"Layout preview unavailable."},
    ["Competitive evidence integrity"]={"Evidence audit unavailable.","Server clock unavailable.",
        "Private fixture scope.","Competitive season not available.","Competitive storage unavailable; evidence preserved.",
        "Competitive population unavailable.","No saved peer evidence for the current population.","Saved season differs; previous evidence preserved.",
        "Peer evidence cannot be reopened; original storage preserved.","Canonical evidence or rating reconstruction inconsistent; no changes made.",
        "Evidence encoding round-trip differs; no changes made.","Canonical peer summary differs after encoding; no changes made."},
}
local detectorStates={idle=true,challenge=true,accepted=true,finishing=true,unavailable=true}
local detectorReasons={}
for _,key in ipairs({"detector_ready","outgoing_request_observed","challenge_expired","native_outgoing_attempt","outgoing_attempt","incoming_request","request_not_confirmed","countdown_observed","conflicting_result","matching_result_and_finish","result_waiting_for_finish","death_duel_excluded","challenge_closed_without_countdown","finish_waiting_for_result","challenge_cancelled","request_refused","world_transition","unsupported_client_or_api","required_evidence_unavailable","request_participant_dead","request_dismissed","result_not_observed","finish_not_observed"})do detectorReasons[key]=true end
local discoveryStates={idle=true,checking=true,compatible=true,incompatible=true,unknown=true}
local discoveryReasons={no_probe=true,no_reply=true,confirmation_expired=true,reset=true,restricted=true,request_sent=true,send_refused=true,preference_updated=true,matching_reply=true,protocol_or_client_mismatch=true}
local detectorFlags={"request","finish","system","world","death","outgoing","countdown","knockout","retreat"}
local eventLabels={["Duel final dispatch"]="Duel final dispatch",["Local history events"]="Local history",["Combat Review events"]="Combat Review",["Result card events"]="Result card dispatch"}
local cpuKeys={SessionAverageTime=true,RecentAverageTime=true,EncounterAverageTime=true,LastTime=true,PeakTime=true}
local function SafeTechnicalDetail(id,value)
    value=Plain(value)
    if type(value)~="string" or #value>350 or value:find("[%c|]") then return nil end
    if value==OMITTED then return value end
    local key=id:match("^Health / (.+)$") or id
    if ValidInvariant(key,value) or (ids[key] and (value=="Check execution exception; source coverage may be incomplete." or value=="Invalid health check response.")) then return value end
    for _,exact in ipairs(detailExact[key] or {})do if exact==value then return value end end
    -- Bound numeric fragments as well as total length.
    for n in value:gmatch("%d+")do if #n>9 then return nil end end
    if key=="Module ownership / load order" then
        if D.ValidOwnershipLine(value) then return value end
    elseif key=="Detector capability and state" then
        local state,reason,flags=value:match("^(%a+) / ([%a_]+); (.+)$")
        if not detectorStates[state] or not detectorReasons[reason] then return nil end
        local expected={}
        for i,name in ipairs(detectorFlags)do
            local v=flags:match(name.."=(%a+)")
            if v~="true" and v~="false" then return nil end
            expected[i]=name.."="..v
        end
        if flags==table.concat(expected,", ") then return value end
    elseif key=="Opponent discovery" then
        local state,reason=value:match("^(%a+) / ([%a_]+)$")
        if discoveryStates[state] and discoveryReasons[reason] then return value end
        local selected,peer,observers,pending
        state,reason,selected,peer,observers,pending=value:match(
            "^(%a+) / ([%a_]+); selected=(%a+); peer=(%a+); observers=(%d+); pending=(%d+)$")
        local modes={Ranked=true,Unranked=true,Unknown=true}
        if discoveryStates[state] and discoveryReasons[reason] and modes[selected] and modes[peer]
            and tonumber(observers)<=32 and tonumber(pending)<=33 then return value end
    elseif eventLabels[key] then
        local label,a,b,c=value:match("^(.-): (%d+) assessed cycle%(s%), (%d+) unknown expectation%(s%), (%d+) inconsistency%(s%)%.$")
        if label==eventLabels[key] and tonumber(a)<=24 and tonumber(b)<=24 and tonumber(c)<=24 then return value end
        if value=="Event accounting unavailable." then return value end
    elseif key=="Incident history / Lua error integration" then
        if value:match("^%d+ attributable current%-session cached error%(s%); %d+ older error%(s%) excluded%. Database read only; not proof of no uncaught errors%.$") or value:match("^%d+ attributable current%-session cached error%(s%); %d+ older error%(s%) excluded%. Collector paused%. Database read only; not proof of no uncaught errors%.$") then return value end
    elseif key=="Group roster snapshot" then
        local mode,n,complete=value:match("^(%a+); members=(%d+); complete=(%a+)$")
        if (mode=="solo" or mode=="party" or mode=="raid") and tonumber(n)<=40 and (complete=="true" or complete=="false") then return value end
    elseif key=="Addon presence snapshot" then
        local transport,a,b=value:match("^Transport=([%a_]+); confirmed=(%d+); unknown=(%d+); no messages sent%.$")
        if (transport=="ready" or transport=="restricted" or transport=="unsupported" or transport=="unavailable" or transport=="not_registered") and tonumber(a)<=40 and tonumber(b)<=40 then return value end
    elseif key=="Competitive storage" then
        if ValidStorageDetail(value) then return value end
        -- Preserve the earlier privacy boundary: report capacity condition,
        -- not personal history/ledger occupancy.
        local version,phase,condition=value:match("^Schema v(%d+); ([%a ]+); capacity=(%a+)$")
        if version and (phase=="prepared" or phase=="preparation pending")
            and (condition=="available" or condition=="near" or condition=="full" or condition=="unavailable") then return value end
        local v,p,a,b,c,e,suffix=value:match("^Schema v(%d+); ([%a ]+); local history (%d+)/(%d+); competitive evidence (%d+)/(%d+)%.(.*)$")
        if v and (p=="prepared" or p=="preparation pending") and tonumber(a)<=tonumber(b) and tonumber(c)<=tonumber(e) then
            local state=suffix=="" and "available" or suffix==" Storage limit reached; existing data preserved." and "full" or suffix==" Approaching storage limit." and "near"
            if state then return "Schema v"..v.."; "..p.."; capacity="..state end
        end
        v,p=value:match("^Schema v(%d+); ([%a ]+); capacity unavailable%.$")
        if v and (p=="prepared" or p=="preparation pending") then return "Schema v"..v.."; "..p.."; capacity=unavailable" end
    elseif key=="Optional sound packs" then
        local state=value:match("^(.-); %d+ countdown packs / %d+ FIGHT! sounds / %d+ victory / %d+ defeat / %d+ SharedMedia sounds%. Playback not tested%.$")
        if state=="Bundled sound manifest missing or invalid" or state=="Bundled sound catalogue detected" or state=="Bundled sound catalogue incomplete" then return value end
    elseif key=="Media playback evidence" then
        local counts=value:match("^(%d+ native file playback attempt%(s%); %d+ rejected; %d+ retry attempt%(s%) deferred; %d+ path/channel cooldown%(s%) active%.) Native rejection does not establish a missing asset; sound settings or transient errors may be involved%. No file paths collected in reports%.$")
        if counts then return counts end
        if value:match("^%d+ native file playback attempt%(s%); %d+ rejected; %d+ retry attempt%(s%) deferred; %d+ path/channel cooldown%(s%) active%.$") then return value end
    elseif key=="Feature availability" then
        local active,readable,unknown,api=value:match("^Readiness evidence: active=(%a+); readable=(%d+); unknown=(%d+); cooldown_api=(%a+)$")
        if (active=="true" or active=="false") and PrepCount(tonumber(readable)) and PrepCount(tonumber(unknown))
            and (active=="true" or tonumber(readable)==0 and tonumber(unknown)==0)
            and (api=="present" or api=="missing") then return value end
        local entries,omitted=value:match("^Readiness unknown: (.+); omitted=(%d+)$")
        if entries and PrepCount(tonumber(omitted)) then
            if entries=="none_listed" and tonumber(omitted)>0 then return value end
            local parts,seen={},{}
            for part in entries:gmatch("[^,]+")do
                local k,why=part:match("^%s*([%w:]+)=([%a_]+)$")
                if not PrepKey(k) or not prepReasons[why] or seen[k] or #parts>=6 then return nil end
                seen[k]=true;parts[#parts+1]=k.."="..why
            end
            table.sort(parts)
            if #parts>0 and #parts+tonumber(omitted)<=1000 and table.concat(parts,", ")==entries then return value end
        end
        local fields=value:match("^Feature states: (.+)$")
        if fields then
            local found={}
            for part in fields:gmatch("[^,]+")do
                local k,state=part:match("^%s*([%a]+)=(%a+)$")
                if not k or not featureAllowed[state] or found[k] then return nil end
                found[k]=state
            end
            local parts={}
            for _,k in ipairs(featureOrder)do if found[k] then parts[#parts+1]=k.."="..found[k] end end
            if #parts>0 and table.concat(parts,", ")==fields then return value end
        end
        local name,state,version=value:match("^Integration ([%w]+): ([%a ]+); version=(.+)$")
        for _,known in ipairs(integrationOrder)do
            if name==known and (state=="loaded" or state=="not loaded" or state=="unavailable")
                and (version=="unavailable" or Version(version)==version) then return value end
        end
    elseif key=="UI geometry audit" then
        local f,g,v,i,u,a,d,l=value:match("^UI geometry: frames=(%d+); regions=(%d+); visible=(%d+); issues=(%d+); unreadable=(%d+); absent=(%d+); deferred=(%d+); limited=(%a+)%.$")
        if f and (l=="true" or l=="false") and tonumber(f)+tonumber(g)<=32000 and tonumber(v)<=tonumber(f) and tonumber(i)<=1000000 and tonumber(u)<=1000000 and tonumber(a)<=100 and tonumber(d)<=1000 then return value end
    elseif key=="Layout recovery" then
        if value=="Layout geometry unavailable." then return value end
        local n=value:match("^(%d+) saved layout adjustment%(s%) available%. Renderers may already fit them%. Review Options / Layout recovery; no automatic changes%.$")
        if n and tonumber(n)<=100 then return value end
        n=value:match("^No eligible layout adjustment found in (%d+) readable saved layout%(s%)%. Automatic and unavailable layouts are not visually verified%.$")
        if n and tonumber(n)<=100 then return value end
    elseif key=="Addon CPU metrics" then
        local metric=value:match("^(%a+): %d+%.%d%d%d%d ms$")
        if value=="Client-reported CPU sample; memory is refreshed manually only. No profiler reset or performance threshold certification." then return value end
        if cpuKeys[metric] or value:match("^Recent CPU: %d+%.%d%d%% of current frame%-time budget %(estimate%)$")
            or value=="Memory: not manually sampled this session. Use Sample Memory."
            or value:match("^Memory: %d+%.%d KiB %(manual cached sample, age %d+ s%)$")
            or value:match("^Memory: %d+%.%d KiB %(manual cached sample, age unknown%)$") then return value end
    elseif key=="Launcher / icon runtime" then
        local mode,a,b=value:match("^Mode=(%a+); minimap=(%d+); widget=(%d+)$")
        if (mode=="minimap" or mode=="widget" or mode=="both" or mode=="none") and tonumber(a)>=24 and tonumber(a)<=64 and tonumber(b)>=24 and tonumber(b)<=128 then return value end
    elseif key=="War Games client gate and setup" then
        if value:match("^%d+ reference maps; both setup pages valid%. Availability not verified%.$") then return value end
    elseif key=="Incident ledger" then
        local n=value:match("^(%d+) captured incident%(s%)%.$")
        if n and tonumber(n)<=32 then return value end
    elseif key=="Ranked exchange" or key=="Competitive evidence integrity" then
        if key=="Ranked exchange" then
            local requested,mode=value:match("^Last challenge: (%a+); countdown: ([%a ]+)$")
            if (requested=="Ranked" or requested=="Unranked" or requested=="Unknown")
                and (mode=="Ranked candidate" or mode=="Unranked") then return value end
            local seconds,path=value:match("^Last saved ranked confirmation: (%d+%.%d) s %((%a+)%)$")
            if seconds and tonumber(seconds)<=999 and (path=="acknowledged" or path=="timeout") then return value end
        end
        if key=="Competitive evidence integrity" and value:match("^%d+ matched; %d+ disputed; %d+ missing clock; %d+ clock disputes%. Local reconstruction and existing peer summary verified; origin and completeness unknown%. No cheating determination%.$") then return value end
        if value=="Ranked season has not opened." or value=="Ranked season has not opened. No peer evidence assessed." then return value end
        if value:match("^Ranked season has not opened; opens %d%d%d%d%-%d%d%-%d%d %d%d:%d%d UTC%.$") or value:match("^Ranked season has not opened; opens %d%d%d%d%-%d%d%-%d%d %d%d:%d%d UTC%. No peer evidence assessed%.$") then return value end
    end
end
local function TechnicalLines(rows,r)
    local lines={TECH_HEADER}
    for i=1,math.min(SHARE_LIMIT,#rows) do
        local row=Plain(rows[i])
        if type(row)=="table" then
            local id,detail=Plain(row.id),Plain(row.detail)
            if type(id)=="string" and shareLabels[id] and type(detail)=="string" then
                local count,seen=0,{}
                for part in detail:gmatch("[^\n]+")do
                    local safe=SafeTechnicalDetail(id,part)
                    if safe and not seen[safe] and count<6 then
                        seen[safe]=true;count=count+1
                        lines[#lines+1]="Technical | "..id.." | "..safe
                    end
                end
                if id=="Health / Feature availability" then
                    local extra={}
                    if type(Plain(r.featureDetail))=="string" then extra[#extra+1]=r.featureDetail end
                    if type(Plain(r.readinessDetails))=="table" then
                        for j=1,2 do extra[#extra+1]=Plain(r.readinessDetails[j]) end
                    end
                    if type(Plain(r.integrationDetails))=="table" then
                        for j=1,3 do extra[#extra+1]=Plain(r.integrationDetails[j]) end
                    end
                    for _,part in ipairs(extra)do
                        local safe=SafeTechnicalDetail(id,part)
                        if safe and not seen[safe] and count<6 then
                            seen[safe]=true;count=count+1
                            lines[#lines+1]="Technical | "..id.." | "..safe
                        end
                    end
                end
                if count==0 then lines[#lines+1]="Technical | "..id.." | "..OMITTED end
            end
        end
    end
    return lines
end
local function HistoryLines(client,metadata)
    local S=ns.Settings
    if S and S.DiagnosticHistoryShareLines then
        local ok,lines=pcall(S.DiagnosticHistoryShareLines,client,Version(metadata.version),Digits(metadata.build),Manifest(metadata.manifest))
        if ok and type(lines)=="table" then return lines end
    end
    return {HISTORY_PREFIX.."unavailable","Recent technical sequences: 0"}
end
function D.BuildShareReport(r)
    if type(Plain(r))~="table" then return nil end
    local client=Plain(ns.Client.Kind())
    if client~="forever" and client~="retail" then client="unknown" end
    local counts=type(Plain(r.counts))=="table" and r.counts or {}
    local rows=type(Plain(r.rows))=="table" and r.rows or {}
    local incidents=type(Plain(r.incidents))=="table" and r.incidents or {}
    local triageLines
    if T and type(Plain(r.triage))=="table" then
        local ok,value=pcall(T.ShareLines,r.triage,shareLabels)
        if ok then triageLines=value end
    end
    local E=ns.DeveloperEvidence
    local evidence=E and E.ShareLines(r.developerEvidence)
    local lines={evidence and DEVELOPER_HEADER or EXTENDED_HEADER,"Client: "..client}
    for _,line in ipairs(MetadataLines(r,evidence~=nil)) do lines[#lines+1]=line end
    lines[#lines+1]="Health: "..ShareStatus(r.status)
    lines[#lines+1]=string.format("PASS %d | WARN %d | FAIL %d | SKIP %d",ShareCount(counts.PASS),ShareCount(counts.WARN),ShareCount(counts.FAIL),ShareCount(counts.SKIP))
    lines[#lines+1]="Measured work: "..ShareMs(r.ms)
    lines[#lines+1]="Distinct incidents: "..math.min(32,#incidents)
    lines[#lines+1]="Checks shown: "..math.min(SHARE_LIMIT,#rows).."/"..#rows
    lines[#lines+1]=SHARE_NOTE
    for i=1,math.min(SHARE_LIMIT,#rows) do
        local row=Plain(rows[i])
        if type(row)=="table" then
            local id=Plain(row.id)
            local label=type(id)=="string" and shareLabels[id] and id or ("Additional check #"..i)
            lines[#lines+1]=ShareStatus(row.status).." | "..label.." | "..ShareMs(row.ms)
        else lines[#lines+1]="UNKNOWN | Additional check #"..i.." | unavailable" end
    end
    if triageLines then for _,line in ipairs(triageLines)do lines[#lines+1]=line end end
    for _,line in ipairs(TechnicalLines(rows,r))do lines[#lines+1]=line end
    if evidence then for _,line in ipairs(evidence)do lines[#lines+1]=line end end
    local metadata=type(Plain(r.metadata))=="table" and r.metadata or {}
    for _,line in ipairs(HistoryLines(client,metadata))do lines[#lines+1]=line end
    return table.concat(lines,"\n")
end
function D.BuildReport(r,technical)
    local safe=D.BuildShareReport(r)
    if not safe then return "No report yet. Run Scan to check the addon." end
    if not technical then return safe end
    local lines={safe,"\nTECHNICAL DETAILS — may contain identifying information. Review before copying."}
    for _,row in ipairs(r.rows or {}) do
        if row.status~="PASS" or row.id=="Health / Feature availability" then lines[#lines+1]=row.id..": "..row.detail end
    end
    lines[#lines+1]="\nCaptured errors and blocked actions:"
    local incidents=r.incidents or {}
    if #incidents==0 then lines[#lines+1]="No captured incidents; error coverage may be incomplete." end
    for i=math.max(1,#incidents-7),#incidents do
        local e=incidents[i]
        lines[#lines+1]=e.kind.." x"..e.count.." | first: "..SafeText(e.first,40).." | latest: "..SafeText(e.latest,40).."\n"..SafeText(e.message,1800)
    end
    return table.concat(lines,"\n"):sub(1,32768)
end
-- Accept v2/v3 historical reports and the unified v4 technical report.
-- Each section validates its own allowlisted fields; raw details never qualify.
function D.IsShareReport(value)
    value=Plain(value)
    if type(value)~="string" or #value>65536 or value:sub(-1)=="\n" then return false end
    local lines={}
    for line in (value.."\n"):gmatch("(.-)\n") do lines[#lines+1]=line end
    local v8=lines[1]==DEVELOPER_HEADER
    local v7=v8 or lines[1]==PREVIOUS_DEVELOPER_HEADER
    if not v7 and #value>32768 then return false end
    local v6=v7 or lines[1]==LEGACY_DEVELOPER_HEADER
    local v5=lines[1]==EXTENDED_HEADER or v6
    local v3,v4=lines[1]==TRIAGE_HEADER,lines[1]==UNIFIED_HEADER or v5
    if #lines<15 or #lines>(v4 and 15+SHARE_LIMIT*7+(v8 and 500 or v7 and 260 or 180) or 15+SHARE_LIMIT+74) or
        (lines[1]~=SHARE_HEADER and not v3 and not v4) or lines[15]~=SHARE_NOTE then return false end
    if lines[2]~="Client: retail" and lines[2]~="Client: forever" and lines[2]~="Client: unknown" then return false end
    local validators={{"Addon version: ",Version},{"Game version: ",Version},{"Game build: ",Digits},{"Interface: ",Digits},{"Advertised manifest: ",Manifest}}
    for i,item in ipairs(validators) do
        local line=lines[i+2];local prefix,fn=item[1],item[2]
        if line:sub(1,#prefix)~=prefix then return false end
        local v=line:sub(#prefix+1)
        if v~="unavailable" and not (v6 and i==1 and v=="not declared") and fn(v)~=v then return false end
    end
    for i,prefix in ipairs({"Local duel recording: ","Ranked exchange: "}) do
        local line=lines[7+i]
        local v=line:sub(#prefix+1)
        if line:sub(1,#prefix)~=prefix or (v~="enabled" and v~="disabled" and v~="unavailable") then return false end
    end
    local function Status(v)return v~=nil and ShareStatus(v)==v end
    local function Ms(v)return v=="unavailable" or (v and v:match("^%d+%.%d%d ms$")~=nil)end
    if not Status(lines[10]:match("^Health: (%u+)$")) then return false end
    if not lines[11]:match("^PASS %d+ | WARN %d+ | FAIL %d+ | SKIP %d+$") then return false end
    if not Ms(lines[12]:match("^Measured work: (.+)$")) then return false end
    if not lines[13]:match("^Distinct incidents: %d+$") then return false end
    local shown,total=lines[14]:match("^Checks shown: (%d+)/(%d+)$");shown,total=tonumber(shown),tonumber(total)
    if not shown or not total or shown~=math.min(SHARE_LIMIT,total)
        or (not v3 and not v4 and shown~=#lines-15) or ((v3 or v4) and #lines<15+shown+2) then return false end
    local present={}
    for i=16,15+shown do
        local state,label,ms=lines[i]:match("^(%u+) | (.-) | (.+)$")
        if not Status(state) or not Ms(ms) or not (shareLabels[label] or label=="Additional check #"..(i-15)) then return false end
        if shareLabels[label] then present[label]=true end
    end
    if v3 then return T~=nil and T.ValidateShare(lines,16+shown,shareLabels) end
    if not v4 then return true end
    local at=16+shown
    local techStart
    for i=at,#lines do if lines[i]==TECH_HEADER then techStart=i;break end end
    if not techStart then return false end
    if techStart>at then
        local triage={}
        for i=at,techStart-1 do triage[#triage+1]=lines[i] end
        if not T or not T.ValidateShare(triage,1,shareLabels) then return false end
    end
    local seen,counts={},{}
    local developerSeen,developerEnd=false,0
    for i=techStart+1,#lines do
        if i<=developerEnd then
            -- Validated as one typed block.
        elseif lines[i]=="Developer evidence (structured):" then
            if not v6 or developerSeen or not ns.DeveloperEvidence then return false end
            local ending=i+1
            while ending<=#lines and lines[ending]:sub(1,#HISTORY_PREFIX)~=HISTORY_PREFIX do ending=ending+1 end
            if not ns.DeveloperEvidence.ValidateLines(lines,i,ending-1,not v7,v7 and not v8) then return false end
            developerSeen=true;developerEnd=ending-1
        else
        if lines[i]:sub(1,#HISTORY_PREFIX)==HISTORY_PREFIX then
            if v6 and not developerSeen then return false end
            local S=ns.Settings
            if S and S.ValidateDiagnosticHistoryShare then return S.ValidateDiagnosticHistoryShare(lines,i,v5,v7) end
            return lines[i]==HISTORY_PREFIX.."unavailable" and ((not v5 and i==#lines) or (v5 and i==#lines-1 and lines[i+1]=="Recent technical sequences: 0"))
        end
        local id,detail=lines[i]:match("^Technical | (.-) | (.+)$")
        if not present[id] or seen[lines[i]] or SafeTechnicalDetail(id,detail)~=detail then return false end
        counts[id]=(counts[id] or 0)+1
        if counts[id]>6 then return false end
        seen[lines[i]]=true
        end
    end
    return false
end

