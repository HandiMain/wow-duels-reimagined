local _,ns=...
local A={}
ns.DiagnosticAudit=A
local function Plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return Plain(v) end
end
local function Number(v)
    return type(v)=="number" and v==v and v>=0 and v<math.huge and v or nil
end
local function Text(v)
    v=Plain(v);return type(v)=="string" and v or ""
end

-- Opt-in session capture. Forward to the prior handler, never suppress errors
-- or replace another addon's subsequently installed handler.
local capture
-- BugGrabber 12.1.1 exposes GetDB, GetSessionId and IsPaused.
-- The presence of its global alone is not evidence that the API is readable.
function A.BugGrabberAPI()
    local bg=Plain(_G.BugGrabber)
    if type(bg)~="table" then return nil,"absent" end
    local ok,reader=pcall(function() return bg.GetDB or bg.GetErrors end)
    if not ok or type(reader)~="function" then return nil,"incompatible" end
    return bg,"available",reader
end
function A.CaptureState()
    local bg,why=A.BugGrabberAPI()
    if bg then return "external" end
    if why=="incompatible" then return "external_unknown" end
    if not capture or not capture.enabled then return "off" end
    return Call(geterrorhandler)==capture.wrapper and "active" or "replaced"
end
function A.StopCapture()
    if not capture then return true end
    local old=capture
    old.enabled=false
    if Call(geterrorhandler)==old.wrapper then
        if not pcall(seterrorhandler,old.previous) then return false end
    end
    capture=nil
    return true
end
function A.StartCapture()
    local bg,why=A.BugGrabberAPI()
    if bg or why=="incompatible" then return false,"External error collector detected; leaving its handler untouched." end
    if A.CaptureState()=="active" then return true,"Capture already active." end
    if capture then A.StopCapture() end
    local previous=Call(geterrorhandler)
    if type(previous)~="function" or type(seterrorhandler)~="function" then
        return false,"Client error-handler API unavailable."
    end
    local state={previous=previous,enabled=true,busy=false}
    state.wrapper=function(msg)
        if state.busy then return end
        state.busy=true
        local _,external=A.BugGrabberAPI()
        if state.enabled and external=="absent" then
            pcall(function()
                local m=Text(msg)
                local stack=Text(Call(debugstack,2,12,4))
                local messageOwned=m:lower():gsub("\\","/"):find("duelsreimagined/",1,true)
                local stackOwned=false
                for path in stack:lower():gsub("\\","/"):gmatch("duelsreimagined/([%w_/%-]+%.lua)")do
                    if path~="core/diagnosticaudit.lua" and path~="core/diagnostics.lua" and path~="core/developerevidence.lua" then
                        stackOwned=true;break
                    end
                end
                if messageOwned or stackOwned then
                    -- Stack association is evidence of an involved addon frame,
                    -- not proof it caused the original exception.
                    ns.Diagnostics.Record("Native Lua error",m:sub(1,1000).."\n"..stack:sub(1,750))
                end
            end)
        end
        local ok,result=pcall(state.previous,msg)
        state.busy=false
        if ok then return result end
        -- An error handler must not recursively invoke itself.
        if type(print)=="function" then print("Duels Reimagined: previous Lua error handler failed.") end
    end
    local ok=pcall(seterrorhandler,state.wrapper)
    if not ok or Call(geterrorhandler)~=state.wrapper then
        state.enabled=false
        return false,"Client refused the error handler."
    end
    capture=state
    return true,"Native capture active for this session."
end
function A.ErrorCoverage()
    local state=A.CaptureState()
    if state=="active" then return "PASS","Native handler active; forwards existing handler. Only path-attributable errors captured." end
    if state=="external" then return "SKIP","BugGrabber public reader available; its capture ownership is preserved." end
    if state=="external_unknown" then return "SKIP","BugGrabber global exists but its API is incompatible; handler ownership left untouched." end
    if state=="replaced" then return "WARN","Another addon replaced the native handler." end
    return "SKIP","Native capture is off. Start Capture to record later Lua errors."
end

local roots={"DuelsReimaginedWindow","DuelsReimaginedDiagnosticsWindow",
    "DuelsReimaginedBlizzardSettingsPanel","DuelsReimaginedMinimapButton","DuelsReimaginedAccessWidget","DuelsReimaginedArenaPicker","DuelsReimaginedPlayerCard","DuelsReimaginedActionWheel"}
-- Retail includes War Games; previous 20k ceiling truncated the audit.
local LIMIT=32000
local pageRoots,deferredRoots={},{}
function A.RegisterDeferredUIRoot(label)
    if type(label)=="string" then deferredRoots[label]=true end
end
function A.RegisterUIRoot(label,frame)
    if type(label)=="string" and frame then pageRoots[frame]=label;deferredRoots[label]=nil end
end
local function Inspect(check,slice)
    local processed=0
    local function Budget()
        if not slice then return end
        processed=processed+1
        if processed>=150 then processed=0;coroutine.yield() end
    end
    local r={frames=0,regions=0,visible=0,textureSources=0,unknownTextures=0,
        problems={},issueCount=0,missingRoots=0,limited=false,unreadable=0,pages={},deferred={}}
    for label in pairs(deferredRoots) do r.deferred[#r.deferred+1]=label end
    table.sort(r.deferred)
    local seen={}
    local function Issue(label,msg)
        r.issueCount=r.issueCount+1
        if #r.problems<30 then r.problems[#r.problems+1]=label..": "..msg end
    end
    local function Walk(f,label,isRoot,page)
        if not f or seen[f] then return end
        Budget()
        page=pageRoots[f] or page or label
        if not r.pages[page] then r.pages[page]={frames=0,regions=0,textures=0,fonts=0} end
        local bucket=r.pages[page]
        if r.frames+r.regions>=LIMIT then r.limited=true;return end
        seen[f]=true;r.frames=r.frames+1;bucket.frames=bucket.frames+1
        local visible=Call(f.IsVisible,f)==true
        if visible then
            r.visible=r.visible+1
            if check then
                local width,height=Number(Call(f.GetWidth,f)),Number(Call(f.GetHeight,f))
                if not width or not height then r.unreadable=r.unreadable+1
                else
                    local kind=Call(f.GetObjectType,f)
                    local control=isRoot or kind=="Button" or kind=="EditBox"
                    if control and (width==0 or height==0) then Issue(label,"visible root/control has zero dimension") end
                    if control and Call(f.GetNumPoints,f)==0 then Issue(label,"visible root/control has no anchor") end
                end
            end
        end
        -- Count-only snapshots avoid allocating/inspecting thousands of regions.
        local count=not check and Number(Call(f.GetNumRegions,f))
        if count then
            r.regions=r.regions+count;bucket.regions=bucket.regions+count
            if r.frames+r.regions>=LIMIT then r.limited=true end
        elseif type(f.GetRegions)=="function" then
            local ok,regions=pcall(function()return {f:GetRegions()} end)
            if ok then
                for _,region in ipairs(regions) do
                    if r.frames+r.regions>=LIMIT then r.limited=true;break end
                    if not seen[region] then
                        Budget()
                        seen[region]=true;r.regions=r.regions+1;bucket.regions=bucket.regions+1
                        local objectType=check and Call(region.GetObjectType,region)
                        if objectType=="Texture" then bucket.textures=bucket.textures+1
                        elseif objectType=="FontString" then bucket.fonts=bucket.fonts+1 end
                        if objectType=="Texture" and Call(region.IsVisible,region)==true then
                            local texture,atlas=Call(region.GetTexture,region),Call(region.GetAtlas,region)
                            if texture~=nil or atlas~=nil then r.textureSources=r.textureSources+1
                            else r.unknownTextures=r.unknownTextures+1 end
                            if type(atlas)=="string" and #atlas>0 and C_Texture and C_Texture.GetAtlasInfo then
                                local ok,info=pcall(C_Texture.GetAtlasInfo,atlas)
                                if ok and Plain(info)==nil then Issue(label,"unresolved atlas "..atlas) end
                            end
                        end
                    end
                end
            else r.unreadable=r.unreadable+1 end
        end
        if type(f.GetChildren)=="function" and not r.limited then
            local ok,children=pcall(function()return {f:GetChildren()} end)
            if ok then
                for i,child in ipairs(children) do Walk(child,label.."/"..i,false,page);if r.limited then break end end
            else r.unreadable=r.unreadable+1 end
        end
    end
    -- Attribute nested roots to the nearest registered page, never double count.
    for _,name in ipairs(roots) do
        local root=_G[name]
        if root then Walk(root,name,true)
        elseif name=="DuelsReimaginedPlayerCard" and deferredRoots["Competitive / Duelist Profile"] then
            -- Explicitly deferred until first profile open; not a missing required root.
        elseif name=="DuelsReimaginedActionWheel" and deferredRoots["Interface / Duelist Action Wheel"] then
            -- Optional modal remains cold until the player invokes its binding.
        elseif name~="DuelsReimaginedArenaPicker" or ns.Client.IsRetail() then r.missingRoots=r.missingRoots+1 end
    end
    -- Registered standalone roots (world effects, notifications, etc.) may
    -- be siblings of the main window rather than its descendants. Count
    -- them once, preserving the existing seen set and traversal limit.
    local registered={}
    for frame,label in pairs(pageRoots)do
        if not seen[frame] then registered[#registered+1]={frame=frame,label=label} end
    end
    table.sort(registered,function(a,b)return a.label<b.label end)
    for _,entry in ipairs(registered)do
        if r.limited then break end
        Walk(entry.frame,entry.label,true)
    end
    return r
end
local function FormatAudit(r)
    local pages={}
    for name,v in pairs(r.pages) do pages[#pages+1]={name=name,v=v} end
    table.sort(pages,function(x,y)
        if x.v.regions==y.v.regions then return x.name<y.name end
        return x.v.regions>y.v.regions
    end)
    local breakdown={"\nOwned page breakdown (non-overlapping; hidden included):"}
    for _,entry in ipairs(pages) do
        local v=entry.v
        breakdown[#breakdown+1]=string.format("%s: %d frames, %d regions, %d textures, %d font strings",
            entry.name,v.frames,v.regions,v.textures,v.fonts)
    end
    local detail=string.format("%d frames, %d regions, %d visible frames, %d texture sources, %d unclassified textures, %d unreadable, %d roots absent.",
        r.frames,r.regions,r.visible,r.textureSources,r.unknownTextures,r.unreadable,r.missingRoots)
    detail=detail..table.concat(breakdown,"\n")
    if #r.deferred>0 then detail=detail.."\nDeferred views at audit start (not visually inspected): "..table.concat(r.deferred,", ") end
    if r.limited then detail=detail.."\nObject limit reached ("..LIMIT.."); coverage incomplete." end
    if #r.problems>0 then return "WARN",detail.."\n"..table.concat(r.problems,"\n") end
    if r.limited or r.unreadable>0 or r.frames==0 or r.missingRoots>0 then
        return "SKIP",detail.." Partial traversal; visual/pixel validation not performed."
    end
    return "PASS",detail.." Visible root/control geometry and readable atlas references checked; texture presence does not prove image loading."
end
function A.UIAudit()
    return FormatAudit(Inspect(true))
end
-- Yield only outside protected calls. Each slice processes at most 150
-- objects; scheduler exists only for an explicitly requested scan.
function A.BeginUIAudit()
    local co=coroutine.create(function()
        local r=Inspect(true,true)
        local status,detail=FormatAudit(r)
        return status,detail,r
    end)
    return function()
        local ok,status,detail,summary=coroutine.resume(co)
        if not ok then return true,"FAIL",Text(status) end
        if coroutine.status(co)=="dead" then return true,status,detail,summary end
        return false
    end
end
-- Count only registered ownership, not the global frame tree or untracked timers.
local resourceOwners={"DuelDetection","DuelBoundary","DuelBoundaryUI","DuelPreparation","PreparationUI","Group","Presence","Communication","OpponentDiscovery","PublicProfile","PeerAgreement","ResultConfirmation","MatchLedger","PersonalHistory","CompetitiveStorage","CompetitiveRules","RatingEngine","LeaderboardSync","SyncProtocol","CompetitiveIntegrity","SeasonRules","CompetitiveLifecycle","WarGames","DuelHUD","Notifications","DuelCountdown","EditMode","CountdownAudio","DuelResult","TournamentSession","Showdown","ShowdownSession","ShowdownUI"}
local function ResourceReadable(v)
    local S=ns.RuntimeSafety
    if S then return S.Accessible(v) end
    return Plain(v)~=nil or v==nil
end
local function ResourceCount(v)
    if not ResourceReadable(v) then return nil end
    if type(v)=="boolean" then return v and 1 or 0 end
    if type(v)=="number" and v==v and v>=0 and v<=1000000000 and v%1==0 then return v end
end
local function ResourceProbe(out,name,method)
    local owner=ns[name]
    if not owner or type(owner[method])~="function" then return false end
    local ok,values=pcall(owner[method])
    if not ok or not ResourceReadable(values) or type(values)~="table" then return false end
    local good,clean=pcall(function()
        local result,n={},0
        for k,v in pairs(values)do
            n=n+1
            if n>64 or not ResourceReadable(k) or type(k)~="string" or #k>64
                or not k:match("^[%a][%w_]*$") then
                return nil
            end
            -- DuelResult's descriptive state belongs to the structured report.
            if name=="DuelResult" and (k=="cameraStatus" or k=="presentationStatus") then
                if not ResourceReadable(v) or type(v)~="string" then return nil end
            else
                if ResourceCount(v)==nil then return nil end
                result[name.."."..k]=v
            end
        end
        return result
    end)
    if not good or not clean then return false end
    for k,v in pairs(clean)do out[k]=v end
    return true
end
function A.Resources()
    local out={}
    local coverage={owners=0,expected=0,missing={},uiComplete=false}
    local ok,r=pcall(Inspect,false)
    if ok and r then
        out.frames,out.regions=r.frames,r.regions
        coverage.uiComplete=not r.limited and r.unreadable==0 and r.missingRoots==0 and r.frames>0
        -- Missing cold roots do not invalidate counts from identical, readable
        -- constructed roots; their absence remains explicit partial coverage.
        if not r.limited and r.unreadable==0 and r.frames>0 then
            local scope,counts={},{}
            for _,name in ipairs(roots)do
                if _G[name] then scope[#scope+1]="root:"..name end
            end
            for name,v in pairs(r.pages)do
                scope[#scope+1]="page:"..name
                counts["UI/"..name..".frames"]=v.frames
                counts["UI/"..name..".regions"]=v.regions
            end
            for _,name in ipairs(r.deferred)do scope[#scope+1]="deferred:"..name end
            table.sort(scope)
            coverage.uiKey=table.concat(scope,"\n")
            coverage.pageCounts=counts
        end
    end
    local function Probe(name,method)
        coverage.expected=coverage.expected+1
        if ResourceProbe(out,name,method) then coverage.owners=coverage.owners+1
        else coverage.missing[#coverage.missing+1]=name end
    end
    for _,name in ipairs(resourceOwners)do
        if name~="WarGames" or ns.Client.IsRetail() then Probe(name,"GetDiagnosticResources") end
    end
    for _,name in ipairs({"UIRefresh","SpectatorBroadcast","SpectatorIntro","SpectatorPreview","DualReview","TournamentCeremony","AudioPlayback","ActionWheel","Controller","LivingSurfaces","OptionsPreview","TournamentSpectator"}) do
        if ns[name] then Probe(name,"GetDiagnosticResources") end
    end
    Probe("Motion","GetRuntimeState")
    Probe("CombatRecorder","GetResources")
    return out,coverage.uiComplete and coverage.owners==coverage.expected,coverage
end
function A.CompareResources(before,after)
    local changes,keys={},{}
    for k in pairs(before) do keys[k]=true end
    for k in pairs(after) do keys[k]=true end
    for k in pairs(keys) do
        if before[k]~=after[k] then changes[#changes+1]=k..": "..tostring(before[k]).." -> "..tostring(after[k]) end
    end
    table.sort(changes)
    return #changes==0,table.concat(changes,"\n")
end
function A.ResourceText(values)
    local lines={}
    for k,v in pairs(values) do lines[#lines+1]=k.."="..tostring(v) end
    table.sort(lines)
    return table.concat(lines,", ")
end
local memorySamples={}
local lastScanEnd
function A.MarkScanEnd() lastScanEnd=Number(Call(GetTime)) end
function A.SampleMemory()
    local now=Number(Call(GetTime))
    local prior=memorySamples[#memorySamples]
    if not now then return false,"Session clock unavailable." end
    if ns.Diagnostics.IsRunning() then return false,"Finish diagnostics first." end
    if lastScanEnd and now-lastScanEnd<5 then return false,"Wait at least 5 seconds after a scan to sample memory." end
    if prior and now-prior.time<15 then return false,"Wait 15 seconds between manual memory samples." end
    if type(UpdateAddOnMemoryUsage)~="function" then return false,"Memory refresh API unavailable." end
    local start=Number(Call(debugprofilestop))
    local ok=pcall(UpdateAddOnMemoryUsage)
    local kb=ok and Number(Call(GetAddOnMemoryUsage,"DuelsReimagined"))
    local finish=Number(Call(debugprofilestop))
    if not kb then return false,"Client memory measurement unavailable." end
    memorySamples[#memorySamples+1]={time=now,kb=kb,ms=start and finish and finish-start or nil}
    if #memorySamples>8 then table.remove(memorySamples,1) end
    return true,"Memory sample captured. Compare repeated quiet samples; not proof of a leak."
end
-- Reuse the manually refreshed memory cache. No refresh or GC from a scan.
function A.GetDiagnosticMemory()
    local out={}
    local now=Number(Call(GetTime))
    for i,v in ipairs(memorySamples)do
        out[i]={kb=v.kb,age=now and now>=v.time and now-v.time or nil,ms=v.ms}
    end
    return out
end
function A.MemoryText()
    local last=memorySamples[#memorySamples]
    if not last then return "Memory: not manually sampled this session. Use Sample Memory." end
    local first=memorySamples[1]
    local now=Number(Call(GetTime))
    local lines={string.format("Memory: %.1f KiB (manual cached sample, age %s)",last.kb,
        now and string.format("%.0f s",math.max(0,now-last.time)) or "unknown"),
        string.format("Quiet-sample history: %d/8; delta from oldest: %+.1f KiB",#memorySamples,last.kb-first.kb)}
    for i,v in ipairs(memorySamples) do
        lines[#lines+1]=string.format("Sample %d: %.1f KiB%s",i,v.kb,
            v.ms and string.format(" (refresh %.2f ms)",v.ms) or "")
    end
    lines[#lines+1]="Samples are spaced and taken outside scans; GC and game activity can change memory. No leak verdict."
    return table.concat(lines,"\n")
end
-- B20: explicit quiet snapshots. No automatic scenario execution, timer,
-- garbage collection, frame destruction, SavedVariables, or global hooks.
local resourceSamples={}
local RESOURCE_LIMIT,RESOURCE_FIELDS,RESOURCE_INTERVAL=5,256,15
local transientFields={timers=true,subscriptions=true,automaticSubscriptions=true,
    active=true,driver=true,pending=true,queued=true,instanceNotice=true}
-- Explicit visual-owner counters; never classify arbitrary gameplay fields
-- as resources. Allocated model slots may legitimately plateau after warming.
local visualTransient={
    ["ActionWheel.updates"]=true,["ActionWheel.visible"]=true,
    ["OptionsPreview.animation"]=true,["OptionsPreview.returnTickets"]=true,
    ["LivingSurfaces.settled"]=true,["DuelResult.movementEvents"]=true,
    ["DuelResult.cameraActive"]=true,["DuelResult.cameraQueued"]=true,
    ["SpectatorIntro.activeModels"]=true,["SpectatorIntro.maskedRows"]=true,
    ["TournamentCeremony.activeModels"]=true,["TournamentCeremony.visible"]=true,
    ["DuelCountdown.activeModels"]=true,["SpectatorBroadcast.activeRows"]=true,
    ["SpectatorBroadcast.activeScore"]=true,
}
local modelPools={["DuelCountdown.models"]=true,["TournamentCeremony.models"]=true,["SpectatorIntro.models"]=true}
local function IsUIResource(key)
    return key=="frames" or key=="regions" or key:sub(1,3)=="UI/"
end
local function ResourceContext()
    if ns.Diagnostics and ns.Diagnostics.IsRunning and ns.Diagnostics.IsRunning() then
        return nil,"Finish the health scan first."
    end
    if Call(InCombatLockdown)~=false then return nil,"Finish combat before sampling." end
    if Call(IsInInstance)~=false then return nil,"Use an open-world location for comparable snapshots." end
    local p=ns.PerformanceInspector
    if p and p.IsActive and Call(p.IsActive)~=false then
        return nil,"Stop the performance recording before sampling."
    end
    local detector=ns.DuelDetection and Call(ns.DuelDetection.GetSnapshot)
    if type(detector)~="table" or detector.scope~="LOCAL" or detector.state~="idle"
        or detector.active or detector.challenge then return nil,"Finish the duel or challenge first." end
    local main=_G.DuelsReimaginedWindow
    if not main then return nil,"Open and close the main window and the pages you want to test first." end
    if Call(main.IsShown,main)~=false then return nil,"Close the main window before sampling." end
    local group=ns.Group and Call(ns.Group.GetSnapshot)
    if type(group)~="table" or group.complete~=true or ResourceCount(group.revision)==nil
        or (group.mode~="solo" and group.mode~="party" and group.mode~="raid") then
        return nil,"Wait for the group roster to settle."
    end
    local client=ns.Client and Call(ns.Client.Kind)
    if client~="forever" and client~="retail" then return nil,"Client context unavailable." end
    return client..":"..group.mode..":"..group.revision
end
local function ResourceKeys(values)
    local keys={};for k in pairs(values)do keys[#keys+1]=k end
    table.sort(keys);return keys
end
function A.ResetResourceSentinel()
    resourceSamples={}
end
function A.TakeResourceSnapshot()
    local context,why=ResourceContext()
    if not context then return false,why end
    local now=Number(Call(GetTime))
    if not now then return false,"Session clock unavailable." end
    local base,last=resourceSamples[1],resourceSamples[#resourceSamples]
    if base and base.context~=context then
        return false,"The group or client context changed. Reset the baseline after warming the same pages."
    end
    if last and now-last.time<RESOURCE_INTERVAL then
        return false,"Wait at least 15 seconds between snapshots and let animations and timers settle."
    end
    local ok,values,complete,coverage=pcall(A.Resources)
    if not ok or type(values)~="table" or type(coverage)~="table" then
        return false,"Resource snapshot unavailable; previous evidence retained."
    end
    if ResourceContext()~=context then return false,"Context changed during capture; snapshot discarded." end
    local metrics={}
    for k,v in pairs(values)do
        if type(k)=="string" and ((coverage.uiKey and IsUIResource(k))
            or transientFields[k:match("%.([%w_]+)$")] or visualTransient[k] or modelPools[k]) then
            local count=ResourceCount(v)
            if count~=nil then metrics[k]=count end
        end
    end
    for k,v in pairs(coverage.pageCounts or {})do
        local count=ResourceCount(v)
        if count~=nil then metrics[k]=count end
    end
    local keys=ResourceKeys(metrics)
    if #keys==0 then return false,"No readable resource counters; previous evidence retained." end
    for i=RESOURCE_FIELDS+1,#keys do metrics[keys[i]]=nil end
    local entry={time=now,context=context,values=metrics,uiKey=coverage.uiKey,
        complete=complete==true and #keys<=RESOURCE_FIELDS,owners=coverage.owners,
        expected=coverage.expected,uiComplete=coverage.uiComplete,missing=coverage.missing}
    resourceSamples[#resourceSamples+1]=entry
    if #resourceSamples>RESOURCE_LIMIT then table.remove(resourceSamples,2) end
    return true,base and "Comparison snapshot captured." or "Warm baseline captured. Repeat the same actions twice, sampling after each settled batch."
end
local function CompareSentinel()
    local n=#resourceSamples
    local r={samples=n,compared=0,issues=0,changes=0,gaps=0,lines={},status="SKIP"}
    if n==0 then return r end
    local first,last,prior=resourceSamples[1],resourceSamples[n],resourceSamples[n-1]
    r.latest=last
    if n<2 then return r end
    local uiSame=first.uiKey~=nil and first.uiKey==last.uiKey
        and (not prior or prior.uiKey==first.uiKey)
    r.uiChanged=not uiSame
    local keys={}
    for k in pairs(first.values)do keys[k]=true end
    for k in pairs(last.values)do keys[k]=true end
    if prior then for k in pairs(prior.values)do keys[k]=true end end
    for _,key in ipairs(ResourceKeys(keys))do
        local b,v,p=first.values[key],last.values[key],prior and prior.values[key]
        local ui=IsUIResource(key)
        local allocation=ui or modelPools[key]
        if b==nil or v==nil or p==nil or (ui and not uiSame) then
            r.gaps=r.gaps+1
        else
            r.compared=r.compared+1
            local reason
            local warning=false
            if v>b then
                if n>=3 and allocation and p>b and v>p then
                    reason="repeated allocation growth";warning=true
                elseif n>=3 and not allocation and p>b then
                    reason="retained above warm baseline";warning=true
                elseif n>=3 and allocation and p==v then
                    reason="allocation plateau; possible reusable pool"
                elseif n>=3 and v<p then reason="settling toward baseline"
                else reason="increase; repeat before interpreting" end
            elseif v<b then reason="below baseline; resource released"
            elseif p~=b then reason="returned to baseline" end
            if reason then
                r.changes=r.changes+1
                if warning then r.issues=r.issues+1 end
                r.lines[#r.lines+1]={key=key,text=string.format("%s: %d / %d / %d — %s%s",
                    key,b,p,v,reason,warning and " (review)" or ""),warning=warning}
            end
        end
    end
    table.sort(r.lines,function(a,b)
        if a.warning~=b.warning then return a.warning end
        return a.key<b.key
    end)
    -- Partial coverage, warm allocation changes, or one comparison cannot
    -- establish stable overall ownership. Warnings are evidence, not proof.
    if r.issues>0 then r.status="WARN"
    elseif n>=3 and r.compared>0 and r.gaps==0 and uiSame
        and first.complete and prior.complete and last.complete and r.changes==0 then
        r.status="PASS"
    end
    return r
end
function A.ResourceReport()
    local r=CompareSentinel()
    local lines={"RESOURCE CHECK — LOCAL SESSION",
        "Warm and close the target pages. Wait until effects and legitimate timers settle.",
        "Take a baseline, close Diagnostics, repeat the same operation batch, then take another snapshot.",
        "Repeat once more with identical group and UI context. Wait at least 15 seconds between samples.",
        "No automatic actions or cleanup. Counts cover registered owners and constructed UI roots only.","",
        string.format("Snapshots retained: %d/%d (warm baseline retained)",r.samples,RESOURCE_LIMIT)}
    if r.samples==0 then lines[#lines+1]="No baseline captured."
    else
        local l=r.latest
        lines[#lines+1]=string.format("Latest owner probes: %d/%d; UI coverage: %s.",l.owners,l.expected,
            l.uiComplete and "complete for declared roots" or "partial")
        if #l.missing>0 then lines[#lines+1]="Unmeasured owners: "..table.concat(l.missing,", ") end
        if r.samples<2 then lines[#lines+1]="Baseline ready; repeat a settled operation batch."
        else
            lines[#lines+1]=string.format("Compared counters: %d; incomplete/unmatched: %d; review findings: %d.",r.compared,r.gaps,r.issues)
            if r.uiChanged then lines[#lines+1]="Constructed UI scope changed or was unreadable; allocation comparisons withheld. Warm the target pages and reset if needed." end
            if r.samples<3 then lines[#lines+1]="One comparison only. Repeat the same settled operation batch." end
            if r.changes==0 and r.compared>0 then lines[#lines+1]="Comparable counters match the baseline in the latest readings." end
            if r.changes>0 then
                lines[#lines+1]="Baseline / previous / latest:"
                for i=1,math.min(40,#r.lines)do lines[#lines+1]=r.lines[i].text end
                if #r.lines>40 then lines[#lines+1]="Additional changes omitted: "..(#r.lines-40) end
            end
        end
    end
    lines[#lines+1]="";lines[#lines+1]="Status: "..r.status.." — observed resource trends, not a confirmed memory leak or complete coverage."
    lines[#lines+1]="";lines[#lines+1]=A.MemoryText()
    return table.concat(lines,"\n")
end
function A.ResourceHealth()
    local r=CompareSentinel()
    if r.samples==0 then return "SKIP","No manual resource snapshots this session. Open Resource check to compare warmed-up ownership." end
    return r.status,A.ResourceReport().."\nHistorical manual samples; this health check does not capture resources again."
end
function A.SampleResourceMemory()
    local context,why=ResourceContext()
    if not context then return false,why end
    return A.SampleMemory()
end
function A.Performance()
    local lines={}
    -- The native memory refresh is expensive and cannot be time-sliced.
    -- Never invoke it in the periodic monitor or Complete Check.
    local metrics=Enum and Enum.AddOnProfilerMetric
    local fn=C_AddOnProfiler and C_AddOnProfiler.GetAddOnMetric
    local recent
    for _,key in ipairs({"SessionAverageTime","RecentAverageTime","EncounterAverageTime","LastTime","PeakTime"}) do
        local id=metrics and metrics[key]
        local v=id~=nil and Number(Call(fn,"DuelsReimagined",id))
        if v then
            lines[#lines+1]=string.format("%s: %.4f ms",key,v)
            if key=="RecentAverageTime" then recent=v end
        end
    end
    local fps=Number(Call(GetFramerate))
    if recent and fps and fps>0 then
        lines[#lines+1]=string.format("Recent CPU: %.2f%% of current frame-time budget (estimate)",recent*fps/10)
    end
    local available=#lines>0
    lines[#lines+1]=A.MemoryText()
    return available and "PASS" or "SKIP",table.concat(lines,"\n")..
        "\nClient-reported CPU sample; memory is refreshed manually only. No profiler reset or performance threshold certification."
end
function A.CompareBaseline(current,baseline)
    if not baseline then return "SKIP","No matching complete baseline. Save a healthy Complete Check first." end
    local old,new={},{}
    for _,r in ipairs(baseline.rows) do if r.id~="Regression Intelligence / baseline" then old[r.id]=r.status end end
    for _,r in ipairs(current.rows) do if r.id~="Regression Intelligence / baseline" then new[r.id]=r.status end end
    local lines,regressions={},0
    for id,status in pairs(old) do
        local n=new[id]
        if n~=status then
            lines[#lines+1]=id..": "..status.." -> "..(n or "NOT RUN")
            if status=="PASS" and n~="PASS" then regressions=regressions+1 end
        end
    end
    for id,status in pairs(new) do if not old[id] then lines[#lines+1]="NEW "..id..": "..status end end
    table.sort(lines)
    return regressions>0 and "WARN" or "PASS",
        "Compared with "..baseline.stamp.."; "..regressions.." previous PASS checks no longer pass. "..(#lines==0 and "No status changes." or "\n"..table.concat(lines,"\n"))
end
function A.ReleaseGate(r)
    local c=r and r.counts or {}
    if (c.FAIL or 0)>0 or (c.WARN or 0)>0 then return "BLOCKED: runtime warnings/failures require review." end
    if not r or r.mode~="complete" then return "NOT READY: run Complete Check." end
    return "DEVELOPMENT CHECKS PASS; RELEASE BLOCKED: CI, full visual/resource coverage and real Retail/Forever multiplayer evidence require separate verification."
end
