-- Restore the actual Academy modules in TOC order in an isolated namespace.
-- No WoW APIs, live data, or visual verification asserted.
local root=(arg and arg[1]) or "addon/DuelsReimagined"
local frames,checks={},{}
CreateFrame=function()
    local f={events={}}
    function f:SetScript(k,fn) self[k]=fn end
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterAllEvents() self.events={} end
    frames[#frames+1]=f
    return f
end
local function forbidden() error("Unexpected live work on Academy load") end
local ns={
    Client={Kind=function()return "retail" end},
    DuelDetection={Subscribe=forbidden,GetSnapshot=forbidden},
    Settings={SaveAcademyRecorderTest=forbidden,SaveCombatProbeReport=forbidden,
        GetAcademyRecorderTest=forbidden,GetCombatProbeReport=forbidden},
    Diagnostics={Register=function(id,kind,fn)
        assert(not checks[id]);checks[id]={kind=kind,run=fn}
    end},
    Style={color={}},Widgets={},
}
C_Timer={NewTimer=forbidden,NewTicker=forbidden}
for _,path in ipairs({"Core/CombatCapabilities","Core/CombatRecorder",
    "Core/CombatRecorderSelfTest","Core/AbilityKnowledge","UI/CombatProbeUI",
    "UI/CombatReviewUI","UI/ClassMasteryUI","UI/AcademyUI"}) do
    assert(loadfile(root.."/"..path..".lua"))("DuelsReimagined",ns)
end
assert(ns.AcademyUI and ns.ClassMasteryUI and ns.CombatReviewUI and ns.CombatProbeUI)
assert(not ns.CombatCapabilities.IsActive() and not ns.CombatRecorder.IsActive())
local function Idle()
    for _,f in ipairs(frames) do assert(next(f.events)==nil,"live event registration at login") end
    local r=ns.CombatRecorder.GetResources()
    assert(not r.active and r.subscriptions==0 and r.timers==0)
end
Idle()
assert(ns.CombatRecorder.RunSelfTest()==18)
assert(ns.AbilityKnowledge.RunSelfTest())
assert(ns.AbilityKnowledge.RunHandbookTest())
assert(ns.CombatReviewUI.RunSelfTest())
assert(ns.AcademyUI.RunSelfTest())
Idle()
assert(checks["Combat capability probe"] and checks["Academy layout geometry"])
assert(checks["Personal combat recorder / isolated QA"] and checks["Academy / handbook data"])
print("Restored Academy contracts: PASS (idle load, recorder fixtures, catalogue, handbook, review projection and geometry)")
