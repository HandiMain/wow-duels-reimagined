-- Mock diagnostic provider/report contracts; not a live UI test.
local function Check(ok,why) if not ok then error(why,2) end end
local ns={Client={Kind=function() return "forever" end,IsRetail=function() return false end}}
local driver
CreateFrame=function()
    driver={events={},scripts={}}
    function driver:RegisterEvent(event) self.events[event]=true end
    function driver:SetScript(key,fn) self.scripts[key]=fn end
    return driver
end
local t=0
debugprofilestop=function() t=t+1;return t end
issecretvalue=function()return false end
local original=_G.DuelsReimaginedDB
_G.DuelsReimaginedDB={autoPeekMoving=false,unrelated="keep"}
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",ns)
local S=ns.Settings
Check(#S.GetDiagnosticReports()==0,"empty export history")
for i=1,4 do Check(S.SaveDiagnosticReport("test"..i,"report"..i),"save report") end
local reports=S.GetDiagnosticReports()
Check(#reports==3 and reports[1].text=="report4" and reports[3].text=="report2","bounded recent reports")
reports[1].text="changed"
Check(S.GetDiagnosticReports()[1].text=="report4","copy isolation")
Check(not S.SaveDiagnosticReport("test",string.rep("a",98305)),"oversize rejected")
local baseline={stamp="fixture",mode="complete",rows={{id="first",status="PASS"},{id="pending",status="SKIP"}}}
Check(S.SaveDiagnosticBaseline("forever",baseline),"save healthy baseline")
Check(not S.GetDiagnosticBaseline("retail"),"client baseline isolation")
baseline.rows[1].status="FAIL"
Check(not S.SaveDiagnosticBaseline("forever",baseline),"reject failing baseline")
Check(S.GetDiagnosticBaseline("forever").rows[1].status=="PASS","preserve healthy baseline")
S.ClearDiagnosticReports()
Check(#S.GetDiagnosticReports()==0 and _G.DuelsReimaginedDB.unrelated=="keep","clear only reports")
Check(S.GetDiagnosticBaseline("forever")~=nil,"clearing reports preserves baseline")
_G.DuelsReimaginedDB=original

assert(loadfile("addon/DuelsReimagined/Core/DiagnosticTriage.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Diagnostics.lua"))("DuelsReimagined",ns)
local D=ns.Diagnostics
local oldGet,oldSet,oldBG,oldStack=geterrorhandler,seterrorhandler,_G.BugGrabber,debugstack
local forwarded,installs=0,0
local originalHandler=function() forwarded=forwarded+1 end
local current=originalHandler
geterrorhandler=function() return current end
seterrorhandler=function(fn) current=fn;installs=installs+1 end
_G.BugGrabber=nil
debugstack=nil
assert(loadfile("addon/DuelsReimagined/Core/DiagnosticAudit.lua"))("DuelsReimagined",ns)
local A=ns.DiagnosticAudit
local calls=0
Check(not D.Register("fixture","health",function()calls=calls+1 end),"unapproved health provider rejected")
Check(not D.Register("fixture","deep",function()calls=calls+1 end),"developer provider rejected")
ns.DuelResult={GetDiagnosticResources=function()calls=calls+1;error("expected failure")end}
driver.scripts.OnEvent(driver,"ADDON_ACTION_BLOCKED","OtherAddon","ignored")
Check(#D.GetIncidents()==0,"other addon incident ignored")
driver.scripts.OnEvent(driver,"ADDON_ACTION_BLOCKED","DuelsReimagined","fixture")
driver.scripts.OnEvent(driver,"ADDON_ACTION_BLOCKED","DuelsReimagined","fixture")
Check(D.GetIncidents()[1].count==2,"incident deduplication")
local result=D.Run("health")
Check(result.status=="FAIL" and calls==1 and not D.IsRunning(),"isolated provider failure and runner cleanup")
local report=D.BuildReport(result,true)
Check(report:find("Health / Duel result presentation",1,true) and report:find("expected failure",1,true),"report includes failure evidence")
local again=D.Run("health")
Check(again.previous=="FAIL" and calls==2,"repeat / previous summary")
result.status="changed"
Check(D.GetLast().status=="FAIL","last result copy")
D.ClearIncidents()
Check(#D.GetIncidents()==0,"session ledger clear")
-- Loading the module starts capture even if the Diagnostics UI never opens.
Check(A.CaptureState()=="active" and installs==1,"native capture starts automatically")
current("Interface/AddOns/OtherAddon/Core.lua:1: fixture")
Check(#D.GetIncidents()==0 and forwarded==1,"unrelated error forwarded only")
current("Interface/AddOns/DuelsReimagined/Core.lua:1: fixture")
current("Interface/AddOns/DuelsReimagined/Core.lua:1: fixture")
Check(#D.GetIncidents()==1 and D.GetIncidents()[1].count==2 and forwarded==3,"attributable errors grouped and forwarded")
D.ClearIncidents()
local wrapper=current
local other=function() end
current=other
Check(A.CaptureState()=="replaced" and A.ErrorCoverage()=="WARN" and current==other and installs==1,"never reclaim a newer handler")
-- A late collector supersedes native capture even if it chains our wrapper.
_G.BugGrabber={GetDB=function()return {}end}
wrapper("Interface/AddOns/DuelsReimagined/Core.lua:1: fixture")
Check(A.CaptureState()=="external" and #D.GetIncidents()==0 and forwarded==4,"late collector prevents duplicate native capture")
-- Existing compatible/incompatible collectors and refused APIs are fail-safe.
local function AuditFixture()
    local isolated={Diagnostics=D}
    assert(loadfile("addon/DuelsReimagined/Core/DiagnosticAudit.lua"))("DuelsReimagined",isolated)
    return isolated.DiagnosticAudit
end
Check(AuditFixture().CaptureState()=="external" and current==other and installs==1,"defer to existing collector on load")
_G.BugGrabber={}
Check(AuditFixture().CaptureState()=="external_unknown" and installs==1,"unknown external handler preserved on load")
_G.BugGrabber=nil
seterrorhandler=function()error("refused")end
Check(AuditFixture().CaptureState()=="off" and current==other,"refused handler leaves original in place")
seterrorhandler=nil
Check(AuditFixture().ErrorCoverage()=="SKIP","missing API is explicitly unavailable")
geterrorhandler,seterrorhandler,_G.BugGrabber,debugstack=oldGet,oldSet,oldBG,oldStack
-- Actual BugGrabber v12.1.1 API: GetDB, GetSessionId, IsPaused.
local oldBG2=_G.BugGrabber
local cache={
    {message="Interface/AddOns/DuelsReimagined/Core.lua:1: old",session=1,counter=1},
    {message="Interface/AddOns/DuelsReimagined/Core.lua:2: current",session=2,counter=1},
    {message="Interface/AddOns/Other/Core.lua:1: unrelated",session=2,counter=1},
}
_G.BugGrabber=setmetatable({}, {__index={
    GetDB=function()return cache end,
    GetSessionId=function()return 2 end,
    IsPaused=function()return false end,
}})
Check(A.CaptureState()=="external","GetDB collector recognized")
local bg,why,reader=A.BugGrabberAPI()
Check(bg and why=="available" and reader(bg)==cache,"read actual public database")
D.ClearIncidents()
D.Run("health")
local imported=0
for _,item in ipairs(D.GetIncidents()) do
    if item.kind=="BugGrabber" then
        imported=imported+1
        Check(item.message:find("current",1,true),"only current-session attributable errors")
    end
end
Check(imported==1 and #cache==3,"collector import is read only")
_G.BugGrabber={}
Check(A.CaptureState()=="external_unknown","incompatible global explicitly marked")
Check(A.ErrorCoverage()=="SKIP","unknown external handler coverage is not claimed")
_G.BugGrabber=oldBG2

-- No expensive refresh from normal sampling; manual history is bounded.
local oldTime,oldRefresh,oldMemory=GetTime,UpdateAddOnMemoryUsage,GetAddOnMemoryUsage
local now,refreshes=100,0
GetTime=function()return now end
UpdateAddOnMemoryUsage=function()refreshes=refreshes+1 end
GetAddOnMemoryUsage=function()return 5000+refreshes end
A.Performance();A.Performance()
Check(refreshes==0,"periodic CPU never refreshes memory")
A.MarkScanEnd()
Check(not A.SampleMemory(),"reject immediate post-scan sample")
now=106
Check(A.SampleMemory() and refreshes==1,"manual refresh")
Check(not A.SampleMemory() and refreshes==1,"manual refresh throttled")
now=122
Check(A.SampleMemory() and refreshes==2,"second spaced sample")
Check(A.MemoryText():find("+1.0 KiB",1,true),"memory comparison")
A.Performance()
Check(refreshes==2,"report uses cached memory")
GetTime,UpdateAddOnMemoryUsage,GetAddOnMemoryUsage=oldTime,oldRefresh,oldMemory

-- Batched walk and page buckets with mock frame tree. No real UI mutation.
local oldRoot=_G.DuelsReimaginedWindow
local function Node(regions,children,kind)
    return {GetRegions=function()return unpack(regions or {})end,
        GetNumRegions=function()return #(regions or {})end,
        GetChildren=function()return unpack(children or {})end,
        GetObjectType=function()return kind or "Frame" end,
        IsVisible=function()return false end}
end
local regions={}
for i=1,320 do regions[i]=Node(nil,nil,i%2==0 and "Texture" or "FontString") end
local page=Node(regions)
_G.DuelsReimaginedWindow=Node({}, {page})
A.RegisterUIRoot("Fixture page",page)
A.RegisterDeferredUIRoot("Deferred fixture")
local step=A.BeginUIAudit()
local done,st,report=step()
Check(not done,"audit actually yields")
local slices=1
while not done do done,st,report=step();slices=slices+1;Check(slices<20,"audit terminates") end
Check(report:find("Fixture page: 1 frames, 320 regions, 160 textures, 160 font strings",1,true),"page counts correct")
Check(report:find("Deferred views at audit start (not visually inspected): Deferred fixture",1,true),"explicit deferred coverage")
A.RegisterUIRoot("Deferred fixture",page)
local _,audit=A.UIAudit()
Check(not audit:find("Deferred views at audit start",1,true),"constructed root clears deferred status")
-- Explicit cold profile absence is expected; a missing constructed root is not.
local oldCard=_G.DuelsReimaginedPlayerCard
_G.DuelsReimaginedPlayerCard=nil
local _,missing=A.UIAudit()
local function MissingRoots(report)return tonumber(report:match("(%d+) roots absent")) end
local absent=assert(MissingRoots(missing))
A.RegisterDeferredUIRoot("Competitive / Duelist Profile")
local _,cold=A.UIAudit()
Check(MissingRoots(cold)==absent-1 and cold:find("Competitive / Duelist Profile",1,true),"cold profile explicitly deferred")
local profileNode=Node({})
_G.DuelsReimaginedPlayerCard=Node({}, {profileNode})
A.RegisterUIRoot("Competitive / Duelist Profile",profileNode)
local _,warm=A.UIAudit()
Check(MissingRoots(warm)==absent-1 and not warm:find("Deferred views at audit start",1,true),"constructed profile audited normally")
_G.DuelsReimaginedPlayerCard=nil
local _,lost=A.UIAudit()
Check(MissingRoots(lost)==absent,"unexpected missing profile is not suppressed")
_G.DuelsReimaginedPlayerCard=oldCard
_G.DuelsReimaginedWindow=oldRoot

local equal,detail=A.CompareResources({frames=2,timers=1},{frames=2,timers=2})
Check(not equal and detail:find("timers",1,true),"resource difference detected")
Check(A.CompareResources({frames=2},{frames=2}),"unchanged resources")
local status=A.CompareBaseline({rows={{id="a",status="FAIL"}}},{stamp="fixture",rows={{id="a",status="PASS"}}})
Check(status=="WARN","regression surfaced")
Check(A.CompareBaseline({rows={{id="a",status="PASS"}}},{stamp="fixture",rows={{id="a",status="PASS"}}})=="PASS","matching baseline")
Check(A.CompareBaseline({rows={}},nil)=="SKIP","missing baseline is not pass")
Check(A.ReleaseGate({mode="complete",counts={PASS=1}}):find("RELEASE BLOCKED",1,true),"runtime never certifies release")
Check(A.ReleaseGate({mode="complete",counts={FAIL=1}}):find("BLOCKED",1,true),"failed runtime gate")
print("Diagnostics provider, native capture, baseline, resource and storage contracts: PASS")

-- One bounded health provider per timer; no development suites.
local queued={}
local combat=false
InCombatLockdown=function()return combat end
C_Timer={NewTimer=function(_,fn)
    local timer={fn=fn,cancelled=false}
    function timer:Cancel()self.cancelled=true end
    queued[#queued+1]=timer
    return timer
end}
local function Next()
    local timer=table.remove(queued,1);Check(timer~=nil,"scheduled slice")
    if not timer.cancelled then timer.fn() end
end
local callbacks=0
Check(D.RunAsync("complete",function()callbacks=callbacks+1 end),"start async")
Check(D.IsRunning() and not D.RunAsync("health",function()end),"reject overlap")
Next()
Check(D.IsRunning() and callbacks==0,"scan yields")
D.CancelPending();Check(not D.IsRunning(),"cancel releases runner")
while #queued>0 do Next() end
Check(callbacks==0,"cancel prevents stale callback")
local completed
Check(D.RunAsync("health",function(r)completed=r;callbacks=callbacks+1 end),"restart")
local limit=0
while #queued>0 do Next();limit=limit+1;Check(limit<100,"scan terminates") end
Check(callbacks==1 and completed and completed.mode=="health" and not D.IsRunning(),"completed real health scan")
local geometry
for _,row in ipairs(completed.rows)do if row.id=="Health / UI geometry audit" then geometry=row end end
Check(geometry and geometry.detail:find("UI geometry:",1,true),"batched geometry included in player scan")
for _,row in ipairs(completed.rows)do
    Check(not row.id:find("QA",1,true) and not row.id:find("Release Gate",1,true),"no developer suite")
end
Check(D.RunAsync("health",function(r,why)Check(not r and why,"combat cancellation");callbacks=callbacks+1 end),"start before combat")
combat=true;Next()
Check(callbacks==2 and not D.IsRunning() and #queued==0,"combat stopped async scan")
Check(not D.Run("health") and not D.RunAsync("health",function()end),"refuse scans during combat")
combat=false
GetBuildInfo=function()return "12.0.7","123456","fixture",120107 end
GetAddOnMetadata=function()return "1.2.3" end
ns.CompetitiveManifest={fingerprint=string.rep("a",64)}
ns.CompetitiveLifecycle={GetSnapshot=function()return {localRecording=true,peerEnabled=false} end}
local actual=D.BuildShareReport(D.Run("health"))
Check(D.IsShareReport(actual),"actual report validates")
Check(actual:find("Support Report | v5",1,true) and actual:find("Triage | groups=",1,true),"triage report extension")
local old=actual:match("^(.-)\nTechnical details %(privacy%-filtered%):")
Check(old and D.IsShareReport((old:gsub("Support Report | v5","Support Report | v3"))),"legacy v3 still validates")
Check(not D.IsShareReport(actual:gsub("Diagnostic read retry: none","Diagnostic read retry: PrivateCharacter")),"triage privacy validation")
Check(actual:find("Addon version: 1.2.3",1,true) and actual:find("Game build: 123456",1,true),"safe version metadata")
Check(actual:find("Local duel recording: enabled",1,true) and actual:find("Ranked exchange: disabled",1,true),"live gate metadata")
-- Preference diagnosis is read-only and sanitized; never share the actual opponent.
do
    local discovery=ns.OpponentDiscovery
    ns.CompetitiveLifecycle.GetPreferredMode=function()return "Ranked" end
    ns.OpponentDiscovery={
        GetSnapshot=function()return {scope="LOCAL",rankEligible=false,state="compatible",reason="matching_reply",
            opponent={guid="PrivateCharacter"},rankOffer="U|1000|"..string.rep("a",64)}end,
        GetDiagnosticResources=function()return {observers=10,pending=2,timers=1}end}
    local share=D.BuildShareReport(D.Run("health"))
    Check(share:find("compatible / matching_reply; selected=Ranked; peer=Unranked; observers=10; pending=2",1,true),
        "independent preference evidence exported")
    Check(D.IsShareReport(share) and not share:find("PrivateCharacter",1,true),"preference report privacy")
    Check(not D.IsShareReport((share:gsub("observers=10","observers=99"))),"observer count must be bounded")
    Check(not D.IsShareReport((share:gsub("peer=Unranked","peer=PrivateCharacter"))),"only known mode labels")
    local previous,comm=ns.CompetitiveLifecycle.GetSnapshot,ns.Communication
    ns.CompetitiveLifecycle.GetSnapshot=function()return {localRecording=true,peerEnabled=true,lastRequestedMode="Ranked",lastCountdownMode="Unranked",
        lastSettlementSeconds=1.5,lastSettlementPath="acknowledged"}end
    ns.Communication={GetAvailability=function()return true end}
    share=D.BuildShareReport(D.Run("health"))
    Check(share:find("Last challenge: Ranked; countdown: Unranked",1,true),"last ranked handshake evidence exported")
    Check(share:find("Last saved ranked confirmation: 1.5 s (acknowledged)",1,true),"ranked confirmation timing exported")
    Check(not D.IsShareReport((share:gsub("1.5 s %(acknowledged%)","1.5 s (PrivateCharacter)"))),"only known confirmation path labels")
    Check(not D.IsShareReport((share:gsub("1.5 s %(acknowledged%)","9999.0 s (acknowledged)"))),"confirmation timing bounded")
    Check(D.IsShareReport(share) and not D.IsShareReport((share:gsub("countdown: Unranked","countdown: PrivateCharacter"))),"only safe recorded mode labels")
    ns.CompetitiveLifecycle.GetSnapshot=previous;ns.Communication=comm
    ns.OpponentDiscovery=discovery;ns.CompetitiveLifecycle.GetPreferredMode=nil
end
print("Player diagnostic scan: PASS (bounded health checks, rejected synthetic providers, overlap, cancellation, combat and metadata)")

-- Privacy projection must omit all untrusted strings, not just recognizable
-- name/GUID patterns, including unknown provider IDs, timestamps and traces.
local private="PrivateCharacter-Realm Player-123-456 SECRET_CHAT C:\\Users\\PrivateUser\\"
local fixture={stamp=private,mode="complete",status="FAIL",previous=private,release=private,peakOwner=private,
    ms=1.25,peakSlice=0.25,counts={PASS=1,FAIL=1},trace={private},
    metadata={version=private,game=private,build=private,interface=private,manifest=private,recording=private,exchange=private},
    incidents={{kind=private,message=private,latest=private,count=1}},
    rows={{id="Health / Client and API profile",status="PASS",detail=private,ms=0.15},
        {id=private,status="FAIL",detail=private,ms=0.20}}}
local public=D.BuildShareReport(fixture)
Check(public and D.IsShareReport(public),"structured report roundtrip")
Check(public:find("PASS | Health / Client and API profile | 0.15 ms",1,true),"known check retained")
Check(public:find("FAIL | Additional check #2 | 0.20 ms",1,true),"unknown provider label withheld")
Check(public:find("Distinct incidents: 1",1,true),"incident count retained")
for _,marker in ipairs({"PrivateCharacter","Player-123-456","SECRET_CHAT","PrivateUser"})do
    Check(not public:find(marker,1,true),"private string escaped: "..marker)
end
Check(not D.IsShareReport(public.."\n"..private),"appended text rejected")
Check(not D.IsShareReport(public:gsub("Additional check #2",private)),"forged label rejected")
Check(not D.IsShareReport(public:gsub("Client: forever","Client: "..private)),"forged header field rejected")
Check(not D.IsShareReport(public:gsub("Addon version: unavailable","Addon version: "..private)),"forged metadata rejected")
Check(not D.IsShareReport(D.BuildReport(result,true)),"legacy detailed report not classified as shareable")
Check(D.BuildShareReport(nil)==nil,"empty report")
Check(fixture.rows[1].detail==private and fixture.incidents[1].message==private,"local evidence untouched")
fixture.rows[1].status=private;fixture.rows[1].ms=math.huge
fixture.mode=private;fixture.status=private
Check(D.IsShareReport(D.BuildShareReport(fixture)),"invalid fields reduced to known placeholders")
local bulk={rows={},counts={},status="PASS",mode="health"}
for i=1,240 do bulk.rows[i]={id=private,status="PASS"}end
local bounded=D.BuildShareReport(bulk)
Check(D.IsShareReport(bounded) and bounded:find("Checks shown: 100/240",1,true),"bounded share report")
print("Diagnostic privacy: PASS (allowlisted labels, numeric projection, raw details excluded, legacy/forged text rejected)")

-- B18: exact capability dependencies, context-aware grouping and bounded scan history.
local T=ns.DiagnosticTriage
local function Evidence(state,check)
    return {client="forever",metadata={build="123",interface="16001",manifest=string.rep("a",64)},
        rows={{id="Health / Competitive storage",status=check or "PASS"}},
        capabilities={rows={{key="communication",state=state},
            {key="ranked",state=state,dependency="communication"},
            {key="profiles",state=state=="available" and "available" or "limited",dependency=state~="available" and "communication" or nil},
            {key="wargames",state="unsupported"},
            {key="storage",state="available"}}}}
end
local waiting=T.Analyze(Evidence("waiting"))
Check(#waiting.history==0,"normal wait and unsupported client feature are not incidents")
local failed=T.Analyze(Evidence("problem","FAIL"),waiting)
local byKey={};for _,g in ipairs(failed.groups)do byKey[g.key]=g end
Check(byKey["feature/communication"].confidence=="confirmed" and #byKey["feature/communication"].affected==3,"explicit dependency grouping")
Check(byKey["check/Health / Competitive storage"].state=="critical","storage check severity; no data mutation")
Check(#failed.history==2 and failed.new==2,"track only actual failed checks")
local unknown=T.Analyze(Evidence("restricted","SKIP"),failed)
Check(unknown.recovered==0,"restricted or skipped checks cannot establish recovery")
local healthy=T.Analyze(Evidence("available"),unknown)
Check(healthy.recovered==2,"later positive evidence closes both observed check issues")
local again=T.Analyze(Evidence("problem","FAIL"),healthy)
Check(again.regressed==2 and again.new==0,"reopened incidents are regressions")
for i=1,12 do
    again=T.Analyze(Evidence(i%2==0 and "problem" or "available",i%2==0 and "FAIL" or "PASS"),again)
end
for _,h in ipairs(again.history)do Check(#h.timeline<=8,"bounded timeline")end
local different=Evidence("problem");different.metadata.build="124"
Check(not T.Analyze(different,again).comparable,"different build not compared")
local malformed=Evidence("problem")
malformed.capabilities.rows[1].dependency="ranked"
local cyclic=T.Analyze(malformed)
Check(#cyclic.groups>0,"cyclic dependency fails closed")
local labels={["Health / Competitive storage"]=true}
local extension=T.ShareLines(again,labels)
Check(extension and T.ValidateShare(extension,1,labels),"bounded triage projection roundtrip")
extension[3]="Root | feature/PrivateCharacter | failed | unknown | -"
Check(not T.ValidateShare(extension,1,labels),"unknown root rejected")
local saved=ns.Client.GetFeatureCapabilities
local savedFormat=ns.Client.FormatFeatureCapabilities
local attempts=0
ns.Client.GetFeatureCapabilities=function()
    attempts=attempts+1
    if attempts==1 then error("transient diagnostic read")end
    return Evidence("available").capabilities
end
ns.Client.FormatFeatureCapabilities=function()return "Capability fixture"end
local retried=D.Run()
Check(attempts==2 and retried.triage.retry=="recovered","one safe read retry")
local firstError=false
for _,e in ipairs(retried.incidents)do
    if e.kind=="Check Feature availability" and e.message:find("transient diagnostic read",1,true) then firstError=true end
end
Check(firstError,"initial read failure retained")
attempts=0
ns.Client.GetFeatureCapabilities=function()attempts=attempts+1;error("persistent diagnostic read")end
local blocked=D.Run()
Check(attempts==2 and blocked.triage.retry=="failed","persistent failure bounded to one retry")
ns.Client.GetFeatureCapabilities=saved;ns.Client.FormatFeatureCapabilities=savedFormat
Check(D.IsShareReport(D.BuildShareReport(blocked)),"actual triage with failed retry validates")
D.ClearIncidents()
local cleared=D.Run()
Check(cleared.triage and not cleared.triage.comparable,"explicit history clear resets comparison")
print("Diagnostic triage: PASS (dependency confidence, normal limitations, critical severity, session comparison, bounds, privacy and safe retry)")
-- Load Settings into a separate namespace and a disposable SavedVariables
-- root. No test calls the real client's stores or touches player data.
do
    local previousCharacter=_G.DuelsReimaginedCharacterPreferences
    local previousDB,previousFrame,previousTime,previousBuild,previousMeta,previousAddOns=
        _G.DuelsReimaginedDB,CreateFrame,GetServerTime,GetBuildInfo,GetAddOnMetadata,C_AddOns
    local clock,client,build,version=1700000000,"retail","12345","1.2.3"
    local loader
    CreateFrame=function()
        local f={};loader=f
        function f:RegisterEvent()end
        function f:UnregisterEvent()end
        function f:SetScript(_,fn)self.fn=fn end
        return f
    end
    GetServerTime=function()return clock end
    GetBuildInfo=function()return "12.0.0",build,nil,120000 end
    C_AddOns={GetAddOnMetadata=function()return version end}
    _G.DuelsReimaginedDB={unrelated="keep"}
    _G.DuelsReimaginedCharacterPreferences=nil
    local isolated={Client={Kind=function()return client end}}
    assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",isolated)
    local S=isolated.Settings
    Check(not S.RecordDiagnosticEvidence("duel_observed"),"no history writes before load")
    loader.fn(loader,"ADDON_LOADED","DuelsReimagined")
    Check(S.Get("diagnosticHistoryEnabled")==true,"default local collection")
    Check(not S.RecordDiagnosticEvidence("PrivateCharacter-Realm"),"unknown codes refused")
    Check(S.RecordDiagnosticEvidence("duel_observed"),"record fixed count")
    Check(S.RecordDiagnosticEvidence("duel_observed"),"increment fixed count")
    local h=S.GetDiagnosticHistory()
    Check(h.state=="ready" and h.rows[1].count==2,"history counts")
    h.rows[1].count=999
    Check(S.GetDiagnosticHistory().rows[1].count==2,"copy isolation")
    local slot=math.floor(clock/86400)%7+1
    local bucket=_G.DuelsReimaginedCharacterPreferences.preferenceV1.values.diagnosticHistory.retail.days[slot]
    bucket.counts["PrivateCharacter-Realm"]=100
    bucket.counts.duel_observed=99999
    Check(S.RecordDiagnosticEvidence("duel_observed"),"record saturating count")
    Check(S.GetDiagnosticHistory().rows[1].count==99999,"cap")
    Check(_G.DuelsReimaginedCharacterPreferences.preferenceV1.values.diagnosticHistory.retail.days[slot].counts["PrivateCharacter-Realm"]==nil,"strip unknown data")
    client="forever";Check(S.GetDiagnosticHistory().state=="empty","client isolation")
    Check(S.RecordDiagnosticEvidence("discovery_no_reply"),"forever count")
    client="retail";Check(S.GetDiagnosticHistory().rows[1].count==99999,"retail preserved")
    build="12346";Check(S.GetDiagnosticHistory().state=="empty","build isolation")
    Check(S.RecordDiagnosticEvidence("scan_complete"),"new build count")
    clock=clock+7*86400
    S.PruneDiagnosticHistory()
    Check(S.GetDiagnosticHistory().state=="empty","seven day expiry")
    Check(S.RecordDiagnosticEvidence("duel_unobserved"),"record after expiry")
    S.Set("diagnosticHistoryEnabled",false)
    Check(not S.RecordDiagnosticEvidence("duel_observed"),"disabled collection")
    Check(S.GetDiagnosticHistory().state=="disabled" and _G.DuelsReimaginedCharacterPreferences.preferenceV1.values.diagnosticHistory==nil,"disable clears")
    S.Set("diagnosticHistoryEnabled",true)
    Check(S.GetDiagnosticHistory().state=="empty","reenable starts empty")
    Check(S.RecordDiagnosticEvidence("lua_warning"),"new evidence")
    assert(loadfile("addon/DuelsReimagined/Core/Diagnostics.lua"))("DuelsReimagined",isolated)
    local D=isolated.Diagnostics
    D.Record("Native Lua error","PrivateCharacter-Realm Player-123-SECRET")
    D.Record("PrivateCharacter-Realm","private message")
    local fixture={status="PASS",counts={PASS=1},rows={{id="Health / Client and API profile",status="PASS",detail="retail",ms=.1}},
        metadata={version=version,build=build,manifest="unavailable",game="12.0.0",interface="120000"}}
    local report=D.BuildShareReport(fixture)
    Check(D.IsShareReport(report) and #report<32768,"unified report validates")
    Check(S.RecordDiagnosticTrace("duel_issue","incoming_request@0,countdown_observed@2,finish_waiting_for_result@30,result_not_observed@32"),"bounded duel sequence")
    Check(S.RecordDiagnosticTrace("peer","profile_no_reply"),"peer evidence")
    Check(S.RecordDiagnosticTrace("scan","PASS@24:12"),"scan measurement")
    Check(not S.RecordDiagnosticTrace("peer","PrivateCharacter"),"unknown peer code refused")
    Check(not S.RecordDiagnosticTrace("duel_issue","incoming_request@0,PrivateCharacter@1"),"private sequence rejected")
    Check(not S.RecordDiagnosticTrace("scan","PASS@1:99"),"invalid peak refused")
    D.Record("Native Lua error","Interface/AddOns/DuelsReimagined/Core/DuelDetection.lua:249: private message")
    Check(not S.RecordDiagnosticTrace("error","native_error@Core/PrivateCharacter:12"),"unknown source rejected")
    report=D.BuildShareReport(fixture)
    Check(D.IsShareReport(report),"expanded report validates")
    Check(report:find("Sequence | duel_issue | incoming_request@0,countdown_observed@2",1,true),"ordered duel observations")
    Check(report:find("Sequence | error | native_error@Core/DuelDetection:249",1,true),"allowlisted error source")
    Check(report:find("Profile request expired: 1",1,true),"peer counter")
    Check(not D.IsShareReport((report:gsub("profile_no_reply","PrivateCharacter"))),"forged sequence refused")
    local legacy=report:match("^(.-)\nRecent technical sequences:")
    Check(legacy and D.IsShareReport((legacy:gsub("Support Report | v5","Support Report | v4"))),"legacy v4 validates")
    Check(not D.IsShareReport(legacy),"v5 requires sequence section")
    for i=1,10 do Check(S.RecordDiagnosticTrace("duel_end","matching_result_and_finish@"..i),"normal trace") end
    local h=S.GetDiagnosticHistory()
    local normal,issues=0,0
    for _,row in ipairs(h.traces)do if row.kind=="duel_end" then normal=normal+1 elseif row.kind=="duel_issue" then issues=issues+1 end end
    Check(normal==4 and issues==1,"issue evidence retained independently")
    Check(S.GetDiagnosticHistory().state=="ready","trace state ready")
    Check(report:find("Technical | Health / Client and API profile | retail",1,true)~=nil,"safe technical detail")
    Check(report:find("Automatic diagnostic history (7 UTC days): ready",1,true)~=nil,"history merged")
    Check(not D.IsShareReport(report.."\nPrivateCharacter: 1"),"appended history label rejected")
    Check(not D.IsShareReport(report:gsub("Captured addon Lua errors: 2","Captured addon Lua errors: 9999999")),"history count bound")
    Check(not D.IsShareReport(report:gsub("Technical | Health / Client and API profile | retail","Technical | Health / Client and API profile | PrivateCharacter")),"unsafe technical detail rejected")
    Check(report:find("Captured addon Lua errors: 2",1,true)~=nil,"incident projection")
    Check(D.IsShareReport(report:gsub("Captured addon Lua errors: 2","Manually captured addon Lua errors: 2")),"legacy error label remains accepted")
    Check(report:find("Other addon incident observations: 1",1,true)~=nil,"unknown category projected")
    Check(not report:find("PrivateCharacter",1,true) and not report:find("SECRET",1,true) and not report:find("private message",1,true),"private strings excluded")
    Check(not D.ObserveHistory("Player-123-SECRET"),"unapproved observation rejected")
    Check(S.ClearDiagnosticHistory() and S.GetDiagnosticHistory().state=="empty","manual clear")
    local cleared=D.BuildShareReport(fixture)
    Check(D.IsShareReport(cleared) and cleared:find("Automatic diagnostic history (7 UTC days): empty",1,true) and not cleared:find("Captured addon Lua errors:",1,true),"no stale export after clear")
    S.Set("diagnosticHistoryEnabled",false)
    local disabled=D.BuildShareReport(fixture)
    Check(D.IsShareReport(disabled) and disabled:find("Automatic diagnostic history (7 UTC days): disabled",1,true),"disabled collection still allows report")
    Check(_G.DuelsReimaginedDB.unrelated=="keep","unrelated data preserved")
    _G.DuelsReimaginedDB,CreateFrame,GetServerTime,GetBuildInfo,GetAddOnMetadata,C_AddOns=
        previousDB,previousFrame,previousTime,previousBuild,previousMeta,previousAddOns
    _G.DuelsReimaginedCharacterPreferences=previousCharacter
end
print("Automatic diagnostic history: PASS (local numeric allowlist, limits, retention, client/build isolation, deletion and preference)")


-- Player health reports must retain real availability detail, not a
-- permanently skipped research check or a gameplay certification.
do
    local original=ns.Client.GetFeatureCapabilities
    local originalFormat=ns.Client.FormatFeatureCapabilities
    local status="waiting"
    local function Projection()
        local rows={}
        for _,k in ipairs({"detection","communication","storage","history","review","burst","readiness","ranked","profiles","tournament","boundary","wargames"}) do
            rows[#rows+1]={key=k,state=k=="wargames" and "unsupported" or k=="ranked" and status or "available"}
        end
        return {rows=rows,readinessEvidence={active=true,readable=3,unknown=3,cooldown=true,checks={{key="readiness:228260",reason="charges_unreadable"},{key="prepHealth",reason="value_unreadable"},{key="PrivateCharacter",reason="PrivateValue"}}}}
    end
    ns.Client.GetFeatureCapabilities=Projection
    ns.Client.FormatFeatureCapabilities=function()return "Read-only capability detail; not gameplay verification."end
    local function Row(r)
        for _,v in ipairs(r.rows)do
            Check(v.id~="Health / Post-duel meter research","retired research not scanned")
            if v.id=="Health / Feature availability" then return v end
        end
    end
    local r=D.Run()
    Check(Row(r).status=="PASS","normal peer wait and unsupported feature do not fail projection")
    Check(D.BuildReport(r,true):find("Read-only capability detail",1,true),"passing projection still includes technical detail")
    local report=D.BuildReport(r)
    Check(report:find("Readiness evidence: active=true; readable=3; unknown=3; cooldown_api=present",1,true),"readiness counts exported")
    Check(report:find("Readiness unknown: prepHealth=value_unreadable, readiness:228260=charges_unreadable; omitted=1",1,true),"bounded readiness reasons exported")
    Check(D.IsShareReport(report) and not report:find("PrivateCharacter",1,true),"readiness report privacy")
    Check(not D.IsShareReport(report:gsub("charges_unreadable","PrivateValue")),"unapproved reason rejected")
    status="unknown";Check(Row(D.Run()).status=="SKIP","unknown feature evidence remains skipped")
    status="problem";Check(Row(D.Run()).status=="WARN","explicit feature problem remains visible")
    ns.Client.GetFeatureCapabilities=original;ns.Client.FormatFeatureCapabilities=originalFormat
    D.ClearIncidents()
end
print("Player availability health: PASS (retired probe, known wait, unknown evidence, feature problem and technical detail)")

-- Required player paths are checked without invoking gameplay or transport.
do
    local owners={"Client","Settings","Group","DuelDetection","Communication","Presence","OpponentDiscovery","PeerAgreement",
        "ResultConfirmation","MatchLedger","PersonalHistory","CompetitiveStorage","CompetitiveRules","RatingEngine","LeaderboardSync",
        "SyncProtocol","CompetitiveIntegrity","SeasonRules","CompetitiveLifecycle","Style","Motion","Widgets","Window","Search",
        "Header","Navigation","Options","AddonStatus","AccessIcons","BlizzardLanding","CompetitivePreview","CompetitiveUI","MyProfile",
        "RuntimeSafety","EventAudit","DuelBoundary","DuelReadiness","DuelPreparation","CombatRecorder","CombatReviewMetrics","BurstReview",
        "DualReview","PublicProfile","ShowdownSession","TournamentSession","TournamentRegistration","Challenges","Achievements",
        "DuelistTitles","DuelistCollections","PersonalRecords","CareerMilestones","Objectives"}
    local previous={}
    owners[#owners+1]="DiagnosticsUI";owners[#owners+1]="DuelHUD";owners[#owners+1]="OptionsPreview"
    for _,k in ipairs(owners)do previous[k]=ns[k];ns[k]={}end
    local function noAction()error("diagnostic invoked a gameplay boundary")end
    local function yes()return true end
    local function no()return false end
    ns.Client.Kind=function()return "forever"end;ns.Client.IsRetail=no
    ns.Settings.Get=yes
    ns.CompetitiveStorage={ReadLocalHistory=noAction,LocalRecordingEnabled=yes,TournamentEnabled=yes}
    ns.CompetitivePreview={TestEnabled=no,IsActive=no}
    ns.ShowdownSession={IsEnabled=yes,CanCommunicate=noAction}
    ns.CombatRecorder={EnableAutomatic=noAction,GetResources=noAction}
    ns.DualReview={BeginAutomatic=noAction,FinishAutomatic=noAction,Share=noAction}
    ns.PublicProfile={RequestFor=noAction,CanCommunicate=noAction}
    ns.TournamentSession={GetProjection=noAction,CanCommunicate=noAction}
    ns.Achievements.Evaluate=noAction;ns.DuelistTitles.Read=noAction;ns.PersonalRecords.Evaluate=noAction
    ns.Search.Query=noAction;ns.Search.Register=noAction;ns.Search.Open=noAction
    ns.Options.Show=noAction;ns.Options.Refresh=noAction;ns.Navigation.SelectKey=noAction
    ns.DiagnosticsUI.Open=noAction;ns.Header.CloseSearch=noAction;ns.DuelHUD.Refresh=noAction;ns.OptionsPreview.Create=noAction;ns.MyProfile.Render=noAction
    local function OwnerCheck()
        for _,row in ipairs(D.Run().rows)do
            if row.id=="Health / Module ownership / load order" then return row.status,row.detail end
        end
    end
    Check(OwnerCheck()=="PASS","all intended shared owners and production gates")
    ns.MyProfile.Render=nil
    local profileState,profileDetail=OwnerCheck()
    Check(profileState=="FAIL" and profileDetail:find("MyProfile.Render",1,true),"missing personal profile renderer fails health")
    ns.MyProfile.Render=noAction
    local saved=ns.DualReview.Share;ns.DualReview.Share=nil
    Check(OwnerCheck()=="FAIL","missing exchange boundary fails health");ns.DualReview.Share=saved
    ns.Search.Query=nil;ns.Options.Show=nil
    local state,detail=OwnerCheck()
    Check(state=="FAIL" and detail:find("Search.Query",1,true) and detail:find("Options.Show",1,true),"all missing callable boundaries retained")
    local exported=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(exported) and exported:find("Search.Query",1,true) and exported:find("Options.Show",1,true),"allowlisted owner details survive export")
    ns.Search.Query=noAction;ns.Options.Show=noAction
    ns.ShowdownSession.IsEnabled=no;Check(OwnerCheck()=="FAIL","closed Showdown gate fails health");ns.ShowdownSession.IsEnabled=yes
    ns.CompetitivePreview.TestEnabled=yes;Check(OwnerCheck()=="FAIL","simulation cannot be a player build");ns.CompetitivePreview.TestEnabled=no
    ns.SpectatorIntro={};Check(OwnerCheck()=="FAIL","Forever cannot load Retail cinematic owner");ns.SpectatorIntro=nil
    ns.Client.Kind=function()return "retail"end;ns.Client.IsRetail=yes
    Check(OwnerCheck()=="FAIL","missing Retail owners fail health")
    for _,k in ipairs({"WarGames","SpectatorBroadcast","SpectatorIntro","SpectatorPreview"})do ns[k]={}end
    Check(OwnerCheck()=="PASS","Retail paths present")
    for _,k in ipairs({"WarGames","SpectatorBroadcast","SpectatorIntro","SpectatorPreview"})do ns[k]=nil end
    for _,k in ipairs(owners)do ns[k]=previous[k]end
    D.ClearIncidents()
end
print("Player feature activation contract: PASS (owners, missing boundaries, gates and client isolation)")

-- Existing storage health must expose capacity without creating a new scan,
-- mutating saves, or copying raw diagnostic detail into the share report.
do
    local previous=ns.CompetitiveStorage
    local history,ledger=0,0
    local missing=false
    local function Cap(n)
        return {used=n,limit=8192,state=n>=8192 and "full" or n>=8192*.9 and "near_capacity" or "available"}
    end
    ns.CompetitiveStorage={
        GetSnapshot=function()return {scope="LOCAL",rankEligible=false,state="ready",prepared=true,version=2}end,
        ReadLocalCapacity=function()
            if not missing then return {history=Cap(history),ledger=Cap(ledger)} end
        end
    }
    local function StorageRow()
        for _,r in ipairs(D.Run().rows)do
            if r.id=="Health / Competitive storage" then return r end
        end
        error("missing existing storage provider")
    end
    Check(StorageRow().status=="PASS","normal capacity")
    history=7373
    Check(StorageRow().status=="WARN" and StorageRow().detail:find("Approaching storage limit",1,true),"near personal capacity")
    history=8192
    Check(StorageRow().status=="WARN" and StorageRow().detail:find("existing data preserved",1,true),"full personal capacity")
    history=0;ledger=7373
    Check(StorageRow().status=="WARN","near peer capacity")
    ledger=8192
    Check(StorageRow().status=="WARN","full peer capacity")
    local fullShare=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(fullShare) and fullShare:find("capacity=full",1,true) and not fullShare:find("8192/8192",1,true),"full capacity safely projected")
    Check(not D.IsShareReport((fullShare:gsub("Schema v2; prepared; capacity=full","Schema v2; prepared; local history 0/8192; competitive evidence 8192/8192. Storage limit reached; existing data preserved."))),"raw occupancy rejected")
    missing=true
    Check(StorageRow().status=="WARN","unavailable capacity not falsely green")
    local share=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(share) and share:find("capacity=unavailable",1,true) and not share:find("8192/8192",1,true),"capacity counts remain local detail")
    ns.CompetitiveStorage=previous
    D.ClearIncidents()
end
print("Storage capacity health: PASS (existing provider, near/full, unavailable and share privacy)")

-- A scan reads the same character projection as gameplay. Only fixed health
-- messages should survive a copy, even if a provider returns private text.
do
    local oldStore,oldHistory,oldKind=ns.CompetitiveStorage,ns.PersonalHistory,ns.Client.Kind
    assert(loadfile("addon/DuelsReimagined/Core/PersonalHistory.lua"))("DuelsReimagined",ns)
    local H=ns.PersonalHistory
    local view,reason,reads
    ns.CompetitiveStorage={ReadDuelProgression=function()
        reads=reads+1
        return view,reason
    end}
    local function Scan(expected,phrase)
        reads=0
        local scan=D.Run()
        local found
        for _,row in ipairs(scan.rows)do
            if row.id=="Health / Duel progression" then
                Check(not found,"duplicate progression check")
                found=row
            end
        end
        Check(found and reads==1 and found.status==expected,"progression scan "..expected)
        local share=D.BuildShareReport(scan)
        Check(D.IsShareReport(share) and share:find("Technical | Health / Duel progression | "..phrase,1,true),"safe progression status")
        for _,token in ipairs({"PrivateCharacter","Player-1-ABC","rating=2718","Qualifying duels:","Total XP:"})do
            Check(not share:find(token,1,true),"private progression detail escaped")
        end
        return found.detail,share
    end
    for _,client in ipairs({"retail","forever"})do
        ns.Client.Kind=function()return client end
        local history=assert(H.OpenLocal(client,"Player-1-ABC"))
        view=history.ReadDuelProgression()
        local detail=Scan("PASS","Duel Level requirement pending.")
        Check(detail:find("Qualifying duels: 0/0",1,true) and detail:find("Total XP: 0",1,true),"known zero")
        for _,case in ipairs({{1,25},{1,50},{1,100},{1,125},{2,175},{3,150},{2,75},{1,75},{1,150},{1,175,false},{1,76,false},{1,0,false},{2,25,false}}) do
            view=H.ProjectDuelLevel(case[2])
            view.state="ready";view.scope="LOCAL";view.completed=case[1];view.historyUsed=case[1]
            view.historyLimit=H.GetCapacity();view.historyFull=false
            if case[3]==false then Scan("FAIL","Character progression is inconsistent.")
            else Scan("PASS","Duel Level requirement pending.") end
        end
        view=H.ProjectDuelLevel(2000)
        view.state="ready";view.scope="LOCAL";view.completed=16;view.historyUsed=18
        view.historyLimit=H.GetCapacity();view.historyFull=false;view.owner="PrivateCharacter"
        detail=Scan("PASS","Duel Level requirement met.")
        Check(detail:find("Qualifying duels: 16/18",1,true) and detail:find("Total XP: 2000",1,true),"local progress counts")
        view.completed=13
        Scan("FAIL","Character progression is inconsistent.")
        view.completed=16
        view.historyUsed=view.historyLimit;view.historyFull=true
        local _,share=Scan("WARN","Character history full.")
        Check(not D.IsShareReport((share:gsub("Character history full%.","Total XP: 2000"))),"forged XP rejected")
        for k,bad in pairs({scope="PEER",state="missing",policy=2,historyUsed=-1,completed=1.5,
            historyLimit=99,historyFull=false,level=1,levelXP=-1,totalXP=0/0,meetsUnlockLevel=false})do
            local saved=view[k];view[k]=bad
            Scan("FAIL","Character progression is inconsistent.")
            view[k]=saved
        end
        view=nil;reason="identity_unavailable"
        Scan("SKIP","Waiting for character identity.")
        reason="invalid_or_unsupported_storage"
        Scan("FAIL","Character history unavailable.")
        reason="PrivateCharacter Player-1-ABC rating=2718"
        Scan("FAIL","Character history unavailable.")
        -- Exercise the real read boundary as well as hostile projections.
        local isolated={PersonalHistory=H}
        assert(loadfile("addon/DuelsReimagined/Core/CompetitiveStorage.lua"))("DuelsReimagined",isolated)
        local current,writes="Player-1-ABC",0
        local character={version=2,scope="LOCAL",kind="character",owner=current,clients={}}
        local adapter=isolated.CompetitiveStorage.NewPrivateTournamentFixture(
            function()return nil,character end,function()writes=writes+1 end,
            function()return client end,function()return current end)
        adapter.MarkLoaded()
        local previous=ns.CompetitiveStorage.ReadDuelProgression
        ns.CompetitiveStorage.ReadDuelProgression=function()
            reads=reads+1
            return adapter.ReadDuelProgression()
        end
        Scan("PASS","Character history ready.")
        current="Player-2-DEF"
        Scan("FAIL","Character history unavailable.")
        current=nil
        Scan("SKIP","Waiting for character identity.")
        Check(writes==0,"diagnostic must never prepare or repair storage")
        ns.CompetitiveStorage.ReadDuelProgression=previous
    end
    ns.CompetitiveStorage,ns.PersonalHistory,ns.Client.Kind=oldStore,oldHistory,oldKind
    D.ClearIncidents()
end
print("Duel progression health: PASS (both profiles, local counts, requirement, capacity, unavailable, malformed and private data)")


-- V6 uses the same scanner and share validator. Keep previous fixtures
-- exercising historical V5 compatibility; attach the real evidence owner here.
do
    local oldSearch,oldOptions,oldSlash=ns.Search,ns.Options,SlashCmdList
    local oldCombat=InCombatLockdown
    SlashCmdList={}
    assert(loadfile("addon/DuelsReimagined/Core/BuildIdentity.lua"))("DuelsReimagined",ns)
    assert(loadfile("addon/DuelsReimagined/Core/DeveloperEvidence.lua"))("DuelsReimagined",ns)
    local E=ns.DeveloperEvidence
    Check(type(SlashCmdList.DUELSREIMAGINEDEMERGENCY)=="function","independent native report entry")
    function driver:UnregisterEvent(event)self.events[event]=nil end
    driver.scripts.OnEvent(driver,"ADDON_LOADED","OtherAddon")
    driver.scripts.OnEvent(driver,"ADDON_LOADED","DuelsReimagined")
    driver.scripts.OnEvent(driver,"PLAYER_LOGIN")
    driver.scripts.OnEvent(driver,"PLAYER_ENTERING_WORLD")
    ns.Search=nil;ns.Options=nil
    local private="PrivateCharacter-Realm SECRET_CHAT C:\\Users\\PrivateUser\\"
    local message="Interface/AddOns/DuelsReimagined/UI/Search.lua:116: unexpected symbol near 'do' "..private
    E.Observe("profile_request")
    D.Record("Native Lua error",message)
    D.Record("Native Lua error",message)
    D.Record("ADDON_ACTION_BLOCKED","Show()\nInterface/AddOns/DuelsReimagined/UI/DuelHUD.lua:42:",1,"Show()")
    E.Observe("profile_no_reply")
    E.Observe(private)
    local result=D.Run()
    local report=D.BuildShareReport(result)
    Check(D.IsShareReport(report),"V8 generated report validates")
    Check(report:find("Support Report | v8",1,true),"V8 header")
    Check(report:find("Observation | peer_delivery | not_observed",1,true),"peer coverage explicit")
    Check(report:find("Memory coverage | ",1,true),"memory cache coverage")
    Check(report:find("Profile summary | ",1,true),"profile coverage")
    Check(not report:find("Camera compatibility | ",1,true) and not report:find("Camera trace | ",1,true),"retired camera evidence not exported")
    for _,name in ipairs({"DynamicCam","Cinematic","CameraPlus","ActionCam"})do
        Check(E.ValidateLines({"Developer evidence (structured):","Camera compatibility | protected | "..name},1,2),"known camera guard accepted")
    end
    Check(E.ValidateLines({"Developer evidence (structured):","Camera compatibility | clear | none"},1,2),"clear camera status")
    Check(not E.ValidateLines({"Developer evidence (structured):","Camera compatibility | protected | PrivateCharacter"},1,2),"unknown camera owner rejected")
    Check(not E.ValidateLines({"Developer evidence (structured):","Camera compatibility | clear | Cinematic"},1,2),"inconsistent camera state rejected")
    do
        local header="Developer evidence (structured):"
        local safeTrace="Camera trace | 1 | 0 | lost | guard_player_combat | true | true | false | unknown"
        local unsafeTrace="Camera trace | 2 | 20 | lost | PrivateCharacter | true | true | false | unknown"
        Check(E.ValidateLines({header,safeTrace},1,2),"typed camera trace accepted")
        Check(not E.ValidateLines({header,unsafeTrace},1,2),"free-form camera trace rejected")
        Check(not E.ValidateLines({header,safeTrace:gsub("| 0 |","| 60001 |")},1,2),"out-of-range camera elapsed rejected")
        Check(not E.ValidateLines({header,safeTrace},1,2,false,true),"previous format rejects camera trace")
        local previous=ns.DuelResult
        ns.DuelResult=previous or {}
        local old=ns.DuelResult.GetCameraTrace
        local calls=0
        ns.DuelResult.GetCameraTrace=function()calls=calls+1;return {safeTrace,unsafeTrace} end
        local captured=table.concat(E.Collect(),"\n")
        ns.DuelResult.GetCameraTrace=old;ns.DuelResult=previous
        Check(calls==0 and not captured:find("Camera trace | ",1,true),"legacy camera trace accepted but never collected")
        Check(E.ValidateLines({header,"Preference change | duelFinaleCamera | character | true"},1,2),"historical camera preference remains readable")
    end
    Check(report:find("Scan comparison | ",1,true),"scan comparison coverage")
    local safe={"Developer evidence (structured):","Memory coverage | sampled","Profile owner | Duel_Detection | 3 | 1.000 | 2.000 | 1.000 | 0","Observation | peer_delivery | not_observed","Error coverage | off","Check change | Health / Client and API profile | PASS | WARN"}
    Check(E.ValidateLines(safe,1,#safe),"new typed report sections")
    Check(not E.ValidateLines(safe,1,#safe,false,true),"v7 rejects v8 typed lines")
    safe[3]="Profile owner | PrivateCharacter | 3 | 1.000 | 2.000 | 1.000 | 0"
    Check(not E.ValidateLines(safe,1,#safe),"unapproved profiler names rejected")
    safe[3]="Profile owner | Duel_Detection | 3 | 3.000 | 2.000 | 1.000 | 0"
    Check(not E.ValidateLines(safe,1,#safe),"invalid timing relation rejected")
    local repeatReport=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(repeatReport) and repeatReport:find("Scan comparison | compared",1,true),"same-session comparison")
    Check(E.ValidateLines({"Developer evidence (structured):","Build evidence | unavailable | world | off","Event | 1 | startup_begin | loading | 1"},1,3,false,true),"previous v7 block readable")
    Check(not D.IsShareReport((report:gsub("Observation | peer_delivery | not_observed","Observation | peer_delivery | PrivateCharacter"))),"unknown observation rejected")
    Check(report:find("Incident sites | ",1,true),"allowlisted incident call sites")
    Check(report:find("Incident activity | ",1,true) and report:find("profile_request@",1,true),"incident context retained")
    Check(report:find("Show | profile_request",1,true),"protected action and prior non-incident activity")
    Check(E.ValidateIncidentTrace("blocked~protected_call~world~UI/DuelHUD.lua:42~Show~true~profile_request@0"),"safe incident trace")
    Check(not E.ValidateIncidentTrace("blocked~protected_call~world~UI/DuelHUD.lua:42~PrivateCharacter~true~profile_request@0"),"private incident action rejected")
    Check(report:find("Environment | locale | ",1,true),"explicit client context")
    Check(report:find("Evidence limits | ",1,true),"collector coverage counters")
    Check(report:find("Resource coverage | DuelDetection | ",1,true),"resource provider availability")
    for _,owner in ipairs({"Controller","LivingSurfaces","OptionsPreview","TournamentSpectator","TournamentCeremony","DuelCountdown","SpectatorIntro"})do
        Check(report:find("Resource coverage | "..owner.." | ",1,true),"lifecycle coverage "..owner)
    end
    Check(E.ValidateLines({"Developer evidence (structured):","Snapshot | Controller | driver | 0","Snapshot | DuelResult | movementEvents | 2","Snapshot | LivingSurfaces | settled | 1","Resource change | OptionsPreview | returnTickets | 0 | 1"},1,5),"lifecycle fields validated")
    Check(not E.ValidateLines({"Developer evidence (structured):","Snapshot | Controller | driver | PlayerName"},1,2),"private lifecycle value rejected")
    Check(report:find("Addon inventory | ",1,true),"bounded inventory coverage")
    -- Low-priority integration details can be omitted from a bounded export.
    -- Exercise the real collector with loaded integrations as well as the
    -- validator; missing optional rows must never be silently unexplained.
    local previousAPI=C_AddOns
    C_AddOns={IsAddOnLoaded=function(name)return name=="DBM-Core" or name=="Leatrix_Plus" end,
        GetAddOnMetadata=function(name,key)if key=="Version" and (name=="DBM-Core" or name=="Leatrix_Plus")then return "v1.2" end end}
    local integrationReport=table.concat(E.Collect(),"\n")
    C_AddOns=previousAPI
    for _,name in ipairs({"DBM-Core","Leatrix_Plus"})do
        Check(integrationReport:find("Integration overlap | "..name.." | true",1,true),"loaded punctuated integration retained")
        local versionLine="Integration version | "..name.." | v1.2"
        Check(integrationReport:find(versionLine,1,true) or (tonumber(integrationReport:match("omitted_rows=(%d+)")) or 0)>0,
            "optional version collected or export omission disclosed")
        for _,prefix in ipairs({"Integration overlap","Integration version"})do
            Check(report:find(prefix.." | "..name.." | ",1,true) or (tonumber(report:match("omitted_rows=(%d+)")) or 0)>0,
                "optional integration row retained or omission disclosed")
        end
        local rows={"Developer evidence (structured):","Integration overlap | "..name.." | true",versionLine}
        Check(E.ValidateLines(rows,1,#rows),"punctuated integration validated")
        rows[2]="Integration overlap | Unknown_"..name.." | true"
        Check(not E.ValidateLines(rows,1,#rows),"unknown punctuated integration rejected")
        rows[2]="Integration overlap | "..name.." | true"
        rows[3]="Integration version | Unknown_"..name.." | v1.2"
        Check(not E.ValidateLines(rows,1,#rows),"unknown version owner rejected")
    end
    Check(report:find("Evidence collection work | ",1,true),"separate evidence collection cost")
    Check(not D.IsShareReport((report:gsub("Environment | locale | [%w_]+","Environment | locale | PrivateCharacter"))),"unknown locale rejected")
    Check(report:find("Owner | missing_owner | Search",1,true),"missing Search owner")
    Check(report:find("Owner | missing_owner | Options",1,true),"missing Options owner")
    Check(report:find("Dependency candidate | Options | Search",1,true),"candidate dependency")
    Check(report:find("Error | native_error | syntax | world | UI/Search.lua:116 | 2 | ",1,true),"source and deduplication")
    Check(report:find("profile_no_reply",1,true),"real existing peer event code")
    Check(report:find("Peer delivery: NOT OBSERVED by transport counters",1,true),"local transport not peer proof")
    Check(report:find(ns.BuildIdentity.sourceFingerprint,1,true),"full package fingerprint")
    Check(not report:find("PrivateCharacter",1,true) and not report:find("SECRET_CHAT",1,true) and not report:find("PrivateUser",1,true),"no raw private incident text")
    Check(not D.IsShareReport((report:gsub("UI/Search.lua:116","UI/PrivateCharacter.lua:116"))),"unapproved error path rejected")
    Check(not D.IsShareReport((report:gsub("Owner | missing_owner | Search","Owner | missing_owner | PrivateCharacter"))),"unknown module rejected")
    Check(not D.IsShareReport((report:gsub("Dependency candidate | Options | Search","Dependency candidate | Options | PrivateCharacter"))),"forged dependency rejected")
    local clean=E.ShareLines({"Developer evidence (structured):",private})
    Check(#clean==2 and clean[2]=="Evidence coverage: unavailable","untrusted evidence discarded")
    for i=1,100 do E.Observe(i%2==0 and "profile_request" or "profile_no_reply") end
    local rows=E.Collect()
    local events=0
    for _,line in ipairs(rows)do if line:match("^Event | ")then events=events+1 end end
    Check(events<=64 and events>0 and E.ValidateLines(rows,1,#rows),"bounded event sequence")
    Check(table.concat(rows,"\n"):match("event_evictions=[1-9]"),"evictions disclosed")
    -- Fill the incident ring with distinct addon-owned synthetic locations.
    -- Do not write these fixture incidents to the real player's history.
    local previousTrace=ns.Settings.RecordDiagnosticTrace
    ns.Settings.RecordDiagnosticTrace=function()return true end
    for i=1,24 do E.RecordIncident("Native Lua error","Interface/AddOns/DuelsReimagined/UI/Search.lua:"..(200+i)..": nil value") end
    ns.Settings.RecordDiagnosticTrace=previousTrace
    local dense=E.Collect()
    local errors,activity=0,0
    for _,line in ipairs(dense)do
        if line:match("^Error | ") then errors=errors+1 end
        if line:match("^Incident activity | ") then activity=activity+1 end
    end
    Check(errors==24 and activity==24,"full incident ring retains summaries and context")
    Check(#dense<=341 and #table.concat(dense,"\n")<=36000 and E.ValidateLines(dense,1,#dense),"bounded priority export")
    Check(dense[#dense-1]:match("^Evidence collection work | ") and dense[#dense]:match("^Evidence limits | "),"coverage and timing retained")
    D.ClearIncidents()
    InCombatLockdown=function()return true end
    Check(not E.OpenFallback(),"emergency report refuses combat")
    InCombatLockdown=function()return false end
    local oldStorage=ns.CompetitiveStorage
    local oldMeta=GetAddOnMetadata
    local storageState="invalid_challenge_progress"
    ns.CompetitiveStorage={GetSnapshot=function()
        return {scope="LOCAL",state="unavailable",reason="invalid_or_unsupported_storage",rankEligible=false,
            validation={account=storageState,character="empty",migration="not_checked",history="not_checked"}}
    end}
    local rejected=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(rejected),"storage failure report validates")
    Check(rejected:find("Storage unavailable: invalid_or_unsupported_storage; data preserved.",1,true),"safe storage rejection reason retained")
    Check(rejected:find("account=invalid_challenge_progress; character=empty",1,true),"fresh character and shared account distinguished")
    Check(not D.IsShareReport((rejected:gsub("account=invalid_challenge_progress","account=PrivateCharacter"))),"unknown root code rejected")
    storageState=private
    local sanitized=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(sanitized) and sanitized:find("account=not_checked; character=empty",1,true),"unknown raw root detail withheld")
    Check(not sanitized:find("PrivateCharacter",1,true),"private root reason not exported")
    ns.CompetitiveStorage={GetSnapshot=function()return {scope="LOCAL",state="ready",prepared=true,version=2,rankEligible=false,
        validation={account="valid_current",character="empty",migration="roundtrip_pass",history="empty"}}end,
        ReadLocalCapacity=function()return {history={used=0,limit=8192,state="available"},ledger={used=0,limit=8192,state="available"}}end}
    local healthy=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(healthy) and healthy:find("local_history=empty",1,true) and healthy:find("capacity=available",1,true),"zero-duel storage is healthy and identifiable")
    ns.CompetitiveStorage={GetSnapshot=function()return {scope="SIMULATED",rankEligible=false}end}
    local invalid=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(invalid) and invalid:find("Invariant failed: invalid storage scope",1,true),"fixed assertion survives export")
    ns.CompetitiveStorage=oldStorage
    GetAddOnMetadata=function()return nil end
    local noVersion=D.BuildShareReport(D.Run())
    Check(D.IsShareReport(noVersion) and noVersion:find("Addon version: not declared",1,true),"unversioned development metadata is explicit")
    GetAddOnMetadata=oldMeta
    InCombatLockdown=oldCombat
    ns.Search=oldSearch;ns.Options=oldOptions;SlashCmdList=oldSlash
    D.ClearIncidents()
end
print("Developer evidence V8: PASS (module audit, source attribution, bounded sequence, peer evidence, fingerprint, privacy and fallback gate)")

