-- Run with lua tools/community/check_effect_status_runtime.lua
local ns={};assert(loadfile("addon/DuelsReimagined/Core/EffectStatus.lua"))("DuelsReimagined",ns)
local E=ns.EffectStatus
assert(E.Get("camera")==nil)
assert(E.Note("camera","skipped","cameraExpired",false))
assert(E.Note("camera","started","started",true))
assert(E.Get("camera")=="skipped" and E.Get("camera",true)=="started")
assert(not E.Note("camera","unknown","shown",false))
assert(not E.Note("private-name","shown","shown",false))
assert(not E.Note("camera","shown","private-data",false))
local tip=E.Tooltip({"camera"}).detail
assert(tip:find("Last observed",1,true) and tip:find("Last preview",1,true))
assert(E.Note("camera","completed","completed",true))
assert(E.Get("camera")=="skipped")
assert(E.Tooltip({"boundary"}).detail:find("No playback observed",1,true))
local report=E.DiagnosticLines({"camera","result"})
for line in report:gmatch("[^\n]+") do assert(E.ValidResultDiagnostic(line)) end
assert(not E.ValidResultDiagnostic("Effect status: camera / live / skipped / secret"))
assert(not E.ValidResultDiagnostic("Effect status: other / live / skipped / cameraExpired"))
assert(E.Note("boundary","unavailable","position",false))
assert(E.Note("boundary","available","positionAvailable",false))
assert(E.Get("boundary")=="available")
print("Effect status: bounded keys, reasons, independent live/preview and empty state PASS")
