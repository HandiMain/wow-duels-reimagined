local _,ns=...
-- A read-only projection of existing owners. No events, timers, probes,
-- registrations, automatic repairs, packets or persistence. Re-evaluated
-- on demand; the owning gameplay modules remain the action authority.
local C=ns.Client
local Safety=ns.RuntimeSafety
local Plain=Safety.Plain
local function Read(fn,...)
    if type(fn)~="function" then return nil,nil,"missing" end
    local ok,a,b=pcall(fn,...)
    if not ok then return nil,nil,"error" end
    return Plain(a),Plain(b)
end
local function Field(t,k)
    local ok,v=Safety.Field(t,k)
    if ok then return v end
    return nil
end
local Owner=Field
local function Has(t,k)return type(Owner(t,k))=="function"end
local function Digits(v)
    v=Plain(v)
    if type(v)=="number" and v>=0 and v<=999999999 and v%1==0 then return tostring(v)end
    if type(v)=="string" and #v<=9 and v:match("^%d+$")then return v end
end
local function Build()
    if type(GetBuildInfo)~="function" then return end
    local ok,_,b,_,i=pcall(GetBuildInfo)
    if ok then return Digits(b),Digits(i)end
end
local labels={available="Available",limited="Limited",restricted="Temporarily unavailable",
    waiting="Waiting",unsupported="Unsupported",problem="Problem detected",unknown="Not confirmed",disabled="Disabled"}
C.CapabilityLabels=labels
-- includeEvidence is reserved for an explicit out-of-combat diagnostic
-- request. Reading the latest validated record can copy bounded history.
function C.GetFeatureCapabilities(includeEvidence)
    local kind=C.Kind()
    local build,interface=Build()
    local expected=kind=="retail" and "120107" or kind=="forever" and "16001"
    local out={client=kind,build=build,interface=interface,
        baseline=expected and interface==expected and "matching_interface" or "recheck",
        rows={},byKey={}}
    local function Add(key,name,state,reason,dependency,evidence)
        local row={key=key,name=name,state=state,reason=reason,dependency=dependency,
            evidence=evidence or "Live behavior not verified by this check"}
        out.rows[#out.rows+1]=row;out.byKey[key]=row
        return row
    end
    local function Dep(key,name,root)
        return Add(key,name,root.state,"Depends on "..root.name..".",root.key)
    end
    if not C.IsSupported() then
        Add("client","Game client","unsupported","This game client is not supported.")
        return out
    end
    local detector,_,derr=Read(Owner(ns.DuelDetection,"GetSnapshot"))
    local detectorState=Field(detector,"state")
    local finish=Field(Field(detector,"last"),"finishObserved")==true
        and Field(Field(detector,"last"),"scope")=="LOCAL"
    local detect=Add("detection","Duel detection",
        derr=="error" and "problem" or detectorState=="unavailable" and "limited" or type(detectorState)=="string" and "available" or "unknown",
        derr=="error" and "The detector status could not be read." or detectorState=="unavailable" and "Required duel events are unavailable." or
        type(detectorState)=="string" and "Local duel event owner is responding." or "Duel detector status unavailable.",nil,
        finish and "A local duel finish was observed this session; result and multiplayer proof are separate." or nil)
    local commOK,commWhy,commError=Read(Owner(ns.Communication,"GetAvailability"))
    local commState=commError=="error" and "problem" or commOK==true and "available" or
        commWhy=="restricted" and "restricted" or commWhy=="not_registered" and "waiting" or
        commWhy=="unsupported" and "unsupported" or commWhy=="unavailable" and "limited" or "unknown"
    local comm=Add("communication","Addon communication",commState,
        commState=="available" and "Message transport is ready; delivery is not proven." or
        commState=="restricted" and "Blizzard restricts messaging for this account or area, or its restriction state cannot be read." or
        commState=="waiting" and "Waiting for the normal message prefix registration." or
        commState=="problem" and "The communication status check failed." or "Message transport is unavailable or not confirmed.")
    local storage,_,serr=Read(Owner(ns.CompetitiveStorage,"GetSnapshot"))
    local st=Field(storage,"state")
    local storageRow=Add("storage","Saved duel data",serr=="error" and "problem" or st=="ready" and "available" or
        Field(storage,"reason")=="identity_unavailable" and "waiting" or st=="unavailable" and "limited" or "unknown",
        st=="ready" and "Local storage reports ready." or "Saved duel data cannot currently be confirmed; existing data is preserved.")
    local lifecycle=Read(Owner(ns.CompetitiveLifecycle,"GetSnapshot"))
    local recording=Field(lifecycle,"localRecording")
    local history
    if storageRow.state~="available" then history=Dep("history","Duel history",storageRow)
    elseif detect.state~="available" then history=Dep("history","Duel history",detect)
    else history=Add("history","Duel history",recording==true and "available" or recording==false and "disabled" or "unknown",
        recording==true and "Local history is enabled; completed results still require observed evidence." or "Local history is not currently enabled or confirmed.")end
    local record
    if C.CombatReviewEnabled~=false and includeEvidence and Read(InCombatLockdown)==false then
        record=Read(Owner(ns.CombatRecorder,"GetLatestCompleted"))
        if Field(record,"scope")~="LOCAL" or Field(record,"client")~=kind then record=nil end
    end
    local ev=Field(record,"evidence")
    local current=build~=nil and Digits(Field(ev,"build"))==build
    local rec=Read(Owner(ns.CombatRecorder,"GetResources"))
    local review
    if C.CombatReviewEnabled==false then review=Add("review","Combat Review","disabled","Disabled")
    elseif history.state~="available" then review=Dep("review","Combat Review",history)
    elseif Field(rec,"automaticSubscriptions")==1 then
        review=Add("review","Combat Review","available","Automatic recording is armed for eligible open-world duels.",nil,
            record and (current and "A saved local review matches this build." or "Saved local review exists; current-build evidence not confirmed.") or nil)
    else review=Add("review","Combat Review","waiting","Automatic recorder readiness is not confirmed.")end
    if review.state~="available" then Dep("burst","Burst Intelligence",review)
    else
        local aura=Has(C_UnitAuras,"GetAuraDataByIndex") or kind=="forever" and type(UnitAura)=="function"
        local gate=Owner(C_Secrets,"ShouldAurasBeSecret")
        local restricted=type(gate)=="function" and Read(gate)~=false
        local noGate=kind=="retail" and type(gate)~="function" and (type(issecretvalue)=="function" or type(canaccessvalue)=="function")
        local burst=Field(ev,"burst")
        local reads=Field(burst,"reads")
        local observed=current and type(reads)=="number" and reads>0
        Add("burst","Burst Intelligence",aura and not restricted and not noGate and "available" or "limited",
            aura and not restricted and not noGate and "Aura reading path present; actual windows depend on readable duel data." or
            "Aura windows may be unavailable; readable spell activations remain usable.",nil,
            observed and "Aura snapshots were recorded in the latest local review on this build; complete windows are not guaranteed." or nil)
    end
    local prep=Read(Owner(ns.DuelPreparation,"GetCapabilityEvidence"))
    local cooldown=Has(C_Spell,"GetSpellCooldown") or type(GetSpellCooldown)=="function"
    local cdm=Has(C_CooldownViewer,"GetCooldownViewerCategorySet") and Has(C_CooldownViewer,"GetCooldownViewerCooldownInfo")
    local prepActive=Field(prep,"active")==true
    local unknown=Field(prep,"unknown")
    local readable=Field(prep,"readable")
    local busy=Read(InCombatLockdown)
    local prepEnabled=Read(Owner(ns.Settings,"Get"),"prepEnabled")
    out.readinessEvidence={active=prepActive,readable=readable,unknown=unknown,cooldown=cooldown,checks=Field(prep,"checks")}
    Add("readiness","Duel readiness",not ns.DuelPreparation and "problem" or prepEnabled==false and "disabled" or prepEnabled~=true and "unknown" or
        busy~=false and "restricted" or not cooldown and "limited" or
        prepActive and type(unknown)=="number" and unknown>0 and "limited" or "available",
        not ns.DuelPreparation and "Preparation module missing." or prepEnabled==false and "Disabled in Options." or
        prepEnabled~=true and "Preparation preference not confirmed." or
        busy~=false and "Preparation checks wait until combat ends." or not cooldown and "Cooldown API missing; other preparation checks can continue." or
        prepActive and type(unknown)=="number" and unknown>0 and "Some current preparation values cannot be read." or
        cdm and "Cooldown and optional Cooldown Manager identity paths present." or "Curated learned spells remain available without Cooldown Manager.",nil,
        prepEnabled==true and prepActive and type(readable)=="number" and readable>0 and "Readable values observed in the current preparation session." or nil)
    local peer=Field(lifecycle,"peerEnabled")
    if comm.state~="available" then Dep("ranked","Ranked duels",comm)
    elseif storageRow.state~="available" then Dep("ranked","Ranked duels",storageRow)
    elseif peer~=true then Add("ranked","Ranked duels","waiting","Ranked configuration or season readiness is not confirmed.")
    else
        local discovery=Read(Owner(ns.OpponentDiscovery,"GetSnapshot"))
        local ds,why=Field(discovery,"state"),Field(discovery,"reason")
        Add("ranked","Ranked duels",ds=="incompatible" and "limited" or "waiting",
            ds=="incompatible" and "The last responding opponent uses an incompatible addon protocol." or
            why=="no_reply" and "No response from the last checked opponent; addon absence is not proven." or
            ds=="compatible" and "Compatible response observed; mutual agreement and eligibility still required." or
            "Waiting for a compatible opponent and mutual agreement.")
    end
    if comm.state~="available" then
        Add("profiles","Opponent profiles","limited","Local information remains available; peer exchange depends on addon communication.",comm.key)
        Dep("tournament","Tournament synchronization",comm)
    else
        Add("profiles","Opponent profiles","waiting","Local information remains available; full profile needs a compatible peer response.")
        local enabled=Read(Owner(ns.CompetitiveStorage,"TournamentEnabled"))
        if storageRow.state~="available" then Dep("tournament","Tournament synchronization",storageRow)
        else Add("tournament","Tournament synchronization",enabled==true and "available" or enabled==false and "disabled" or "unknown",
            enabled==true and "Tournament transport is configured; real group delivery is not verified." or "Tournament transport is not enabled or confirmed.")end
    end
    local boundary=type(UnitPosition)=="function"
    local enabled=Read(Owner(ns.Settings,"Get"),"boundaryEnabled")
    Add("boundary","Boundary Assistant",not ns.DuelBoundary and "problem" or enabled==false and "disabled" or boundary and "available" or "limited",
        not ns.DuelBoundary and "Boundary module missing." or enabled==false and "Disabled in Options." or boundary and "Position API present; distance is only an estimate when readable during an eligible duel." or
        "Position data unavailable; distance cannot be established.")
    if kind~="retail" then Add("wargames","War Games","unsupported","Retail only, regardless of API namespaces.")
    else
        local player=type(StartWarGameByName)=="function"
        -- Host support is assessed by its existing setup owner, not inferred
        -- from player challenge availability or a namespace.
        Add("wargames","War Games",not ns.WarGames and "problem" or busy~=false and "restricted" or player and "available" or "limited",
            not ns.WarGames and "Retail War Games module missing." or busy~=false and "Requests wait until combat ends." or
            player and "Player challenge API present; team/host setup and actual match entry require separate checks." or
            "Player challenge API unavailable; setup may still be browsed.")
    end
    return out
end
function C.FormatFeatureCapabilities(s)
    local lines={"FEATURE AVAILABILITY","Current client: "..s.client.." | Build: "..(s.build or "unknown"),
        s.baseline=="matching_interface" and "Interface matches the declared client target; not proof of live compatibility." or
        "Interface differs from the declared target or is unknown. Recheck affected features; no automatic disabling.",
        "Availability is not live verification. No test messages or gameplay actions performed.",""}
    for _,r in ipairs(s.rows)do
        lines[#lines+1]=r.name.." — "..(labels[r.state] or labels.unknown)
        lines[#lines+1]=r.reason
        if r.evidence~="Live behavior not verified by this check" then lines[#lines+1]=r.evidence end
        lines[#lines+1]=""
    end
    return table.concat(lines,"\n")
end
