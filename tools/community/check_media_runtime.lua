-- Offline file-playback failure accounting: not sound output verification.
local ns={}
local now=100
GetTime=function()return now end
local calls,stopped=0,0
local reject=true
PlaySoundFile=function(path,channel)
    calls=calls+1
    if reject then return false end
    return true,calls
end
StopSound=function()stopped=stopped+1 end
assert(loadfile("addon/DuelsReimagined/Core/AudioPlayback.lua"))("DuelsReimagined",ns)
local A=ns.AudioPlayback
local p="Interface/fixture.ogg"
assert(not A.Play("interface",PlaySoundFile,p,"SFX") and calls==1)
assert(not A.Play("interface",PlaySoundFile,p,"SFX") and calls==1)
local h=A.GetMediaHealth()
assert(h.observed==1 and h.rejected==1 and h.suppressed==1 and h.pending==1)
assert(not A.Play("interface",PlaySoundFile,p,"Master") and calls==2)
now=130;reject=false
assert(A.Play("interface",PlaySoundFile,p,"SFX") and calls==3)
assert(A.GetMediaHealth().pending==0)
-- A live high-priority cue is not a file failure and remains untouched.
assert(A.Play("fight",PlaySoundFile,"fight.ogg","SFX",5))
local before=calls
assert(not A.Play("preview",PlaySoundFile,"preview.ogg","SFX"))
assert(calls==before and A.HasHandle("fight") and A.GetMediaHealth().rejected==2)
A.Stop("fight")
reject=true
local criticalCalls=calls
assert(not A.Play("fight",PlaySoundFile,"fight.ogg","SFX",5))
reject=false
assert(A.Play("fight",PlaySoundFile,"fight.ogg","SFX",5) and calls==criticalCalls+2)
A.Stop("fight")
-- A failed interface cue must not block a live cue using the same path.
reject=true
assert(not A.Play("interface",PlaySoundFile,"shared.ogg","SFX"))
reject=false
assert(A.Play("fight",PlaySoundFile,"shared.ogg","SFX",5))
A.Stop("fight")
reject=true
for i=1,80 do assert(not A.Play("interface",PlaySoundFile,"fixture"..i..".ogg","SFX")) end
assert(A.GetMediaHealth().pending==64)
before=calls
assert(not A.Play("interface",PlaySoundFile,"fixture80.ogg","SFX") and calls==before)
A.ClearMediaFailures();assert(A.GetMediaHealth().pending==0)
assert(not A.Play("interface",PlaySoundFile,"fixture80.ogg","SFX") and calls==before+1)
-- Unknown native result must not produce a false missing-file diagnosis.
PlaySoundFile=function()calls=calls+1;return nil end
before=calls
local rejected=A.GetMediaHealth().rejected
assert(not A.Play("interface",PlaySoundFile,"unknown.ogg","SFX"))
assert(not A.Play("interface",PlaySoundFile,"unknown.ogg","SFX") and calls==before+2)
assert(A.GetMediaHealth().rejected==rejected)
print("Media runtime: PASS (bounded retry, independent channel, lane priority, expiry, reset, unknown native response)")

-- Optional SharedMedia font errors never prevent the default choices.
assert(loadfile("addon/DuelsReimagined/UI/Fonts.lua"))("DuelsReimagined",ns)
local F=ns.Fonts
LibStub=function()error("fixture missing provider")end
assert(F.Resolve("lsm:Missing")==nil)
local choices=F.GetChoices("lsm:Missing")
assert(choices[#choices].label=="Missing (unavailable)")
LibStub=function()return {List=function()return {"Valid","Broken",false} end,
    Fetch=function(_,_,name)if name=="Broken" then error("fixture invalid font")end return "Fonts\\FRIZQT__.TTF" end}end
assert(F.Resolve("lsm:Valid")=="Fonts\\FRIZQT__.TTF" and F.Resolve("lsm:Broken")==nil)
choices=F.GetChoices("lsm:Broken")
assert(choices[#choices].label=="Broken (unavailable)")
LibStub=function()return {List=function()error("fixture unavailable list")end}end
assert(#F.GetChoices("default")==5)
print("Optional font provider: PASS (throwing discovery, list, fetch, retained missing choice)")
