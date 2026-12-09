-- Runtime contract: read-only projection of actual owners, never a new gate.
local root="addon/DuelsReimagined/Core/"
local client,build,interface="retail","71263",120107
local combat,restricted,registered,sends=false,false,0,0
local frames=0
CreateFrame=function()
    frames=frames+1
    return {RegisterEvent=function()end,SetScript=function()end}
end
InCombatLockdown=function()return combat end
GetBuildInfo=function()return "12.1.7",build,"fixture",interface end
IsTrialAccount=function()return restricted end
IsVeteranTrialAccount=function()return false end
IsInInstance=function()return false,"none" end
C_ChatInfo={RegisterAddonMessagePrefix=function()registered=registered+1;return 0 end,
    SendAddonMessage=function()sends=sends+1;error("No capability probe may send")end}
C_UnitAuras={GetAuraDataByIndex=function()error("No aura scanning")end}
C_Spell={GetSpellCooldown=function()error("No spell scanning")end}
C_CooldownViewer={GetCooldownViewerCategorySet=function()error("No CDM scanning")end,
    GetCooldownViewerCooldownInfo=function()error("No CDM scanning")end}
C_Secrets={ShouldAurasBeSecret=function()return restricted end}
UnitPosition=function()error("No position scanning")end
StartWarGameByName=function()error("No requests")end
local det={scope="LOCAL",state="idle",last={scope="LOCAL",finishObserved=true}}
local store={state="ready"}
local life={localRecording=true,peerEnabled=true}
local discovery={state="compatible",opponent={name="PRIVATE"}}
local preparation={active=true,readable=3,unknown=0}
local saved={scope="LOCAL",client="retail",evidence={build="71263",burst={reads=4}}}
local recordReads=0
local ns={Client={Kind=function()return client end,IsSupported=function()return client~="unsupported" end,IsRetail=function()return client=="retail"end},
    DuelDetection={GetSnapshot=function()return det end},
    CompetitiveStorage={GetSnapshot=function()return store end,TournamentEnabled=function()return true end},
    CompetitiveLifecycle={GetSnapshot=function()return life end},
    OpponentDiscovery={GetSnapshot=function()return discovery end},
    CombatRecorder={GetResources=function()return {automaticSubscriptions=1}end,
        GetLatestCompleted=function()recordReads=recordReads+1;return saved end},
    DuelPreparation={GetCapabilityEvidence=function()return preparation end},
    DuelBoundary={},WarGames={},Settings={Get=function()return true end}}
assert(loadfile(root.."RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Communication.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."FeatureCapabilities.lua"))("DuelsReimagined",ns)
local C=ns.Client
local function Snapshot(evidence)return C.GetFeatureCapabilities(evidence)end
local s=Snapshot()
assert(s.byKey.communication.state=="waiting" and registered==0 and recordReads==0)
assert(ns.Communication.IsAvailable() and registered==1)
s=Snapshot(true)
assert(s.byKey.communication.state=="available" and s.byKey.ranked.state=="waiting")
assert(s.byKey.review.evidence:find("matches this build",1,true))
assert(s.byKey.burst.evidence:find("Aura snapshots",1,true))
assert(s.byKey.detection.evidence:find("observed this session",1,true))
assert(s.baseline=="matching_interface" and recordReads==1)
restricted=true;s=Snapshot()
assert(s.byKey.communication.state=="restricted")
assert(s.byKey.ranked.dependency=="communication" and s.byKey.tournament.dependency=="communication")
assert(s.byKey.profiles.state=="limited" and s.byKey.burst.state=="limited")
assert(s.byKey.history.state=="available" and s.byKey.review.state=="available")
restricted=false;s=Snapshot()
assert(s.byKey.communication.state=="available" and s.byKey.tournament.state=="available")
discovery.state="unknown";discovery.reason="no_reply";s=Snapshot()
assert(s.byKey.ranked.reason:find("absence is not proven",1,true))
discovery.state="incompatible";assert(Snapshot().byKey.ranked.state=="limited")
C_CooldownViewer=nil;assert(Snapshot().byKey.readiness.state=="available")
preparation.unknown=2;assert(Snapshot().byKey.readiness.state=="limited")
local get=ns.Settings.Get
ns.Settings.Get=function(k)if k=="prepEnabled" then return false end;return get(k)end
assert(Snapshot().byKey.readiness.state=="disabled")
ns.Settings.Get=function(k)if k=="prepEnabled" then return nil end;return get(k)end
assert(Snapshot().byKey.readiness.state=="unknown")
ns.Settings.Get=get
combat=true;s=Snapshot(true)
assert(recordReads==1 and s.byKey.readiness.state=="restricted" and s.byKey.wargames.state=="restricted")
combat=false;store.state="unavailable";store.reason="identity_unavailable"
s=Snapshot();assert(s.byKey.history.dependency=="storage" and s.byKey.review.dependency=="history")
assert(s.byKey.burst.dependency=="review")
store.state="ready";store.reason=nil
build="99999";interface=120108;s=Snapshot(true)
assert(s.baseline=="recheck" and not s.byKey.review.evidence:find("matches this build",1,true))
client="forever";interface=16001;s=Snapshot(true)
assert(s.byKey.wargames.state=="unsupported" and s.baseline=="matching_interface")
assert(s.byKey.burst.evidence=="Live behavior not verified by this check")
local secret={}
issecretvalue=function(v)return v==secret end
preparation.unknown=secret
C_Secrets.ShouldAurasBeSecret=function()return secret end
assert(Snapshot().byKey.burst.state=="limited")
ns.DuelDetection.GetSnapshot=function()error("owner error")end
assert(Snapshot().byKey.detection.state=="problem")
local text=C.FormatFeatureCapabilities(Snapshot())
assert(not text:find("PRIVATE",1,true) and not text:find("owner error",1,true))
assert(frames==1 and registered==1 and sends==0)
client="unsupported";assert(#Snapshot().rows==1)
print("Adaptive feature intelligence: PASS (read-only status, dependency fallbacks, recovery, build evidence, client gate, privacy, no packets)")
