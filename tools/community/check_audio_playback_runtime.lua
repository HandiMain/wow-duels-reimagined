-- Detached policy and native-handle contract, without WoW or player data.
local ns={}
local now,fail=10,false
local calls,stopped,playing={},{},{}
GetTime=function()return now end
PlaySoundFile=function(path,channel)
    if fail then return false end
    local id=#calls+1;calls[id]={path=path,channel=channel};playing[id]=true;return true,id
end
StopSound=function(id,fade)stopped[#stopped+1]={id=id,fade=fade};playing[id]=false end
C_Sound={IsPlaying=function(id)return playing[id]end}
assert(loadfile("addon/DuelsReimagined/Core/AudioPlayback.lua"))("DuelsReimagined",ns)
local A=ns.AudioPlayback
local function play(owner)return A.Play(owner,PlaySoundFile,owner,"SFX")end
assert(play("preview") and A.HasHandle("preview"))
assert(play("notification") and stopped[1].id==1 and not A.HasHandle("preview"))
assert(not play("preview") and #calls==2)
assert(play("countdown") and stopped[2].id==2)
assert(not play("notification") and not play("preview"))
assert(play("interface") and playing[3] and #stopped==2)
assert(play("interface") and stopped[3].id==4 and stopped[3].fade==40 and playing[3])
assert(play("fight") and stopped[4].id==3)
assert(play("boundary") and playing[6] and playing[7])
assert(not play("warning") and not play("preview"))
A.Stop("notification");A.Stop("preview");assert(playing[6] and playing[7])
assert(play("victory") and not playing[6] and playing[7])
A.Stop("boundary");assert(playing[8])
assert(play("warning") and playing[8] and playing[9])
A.Stop("victory");A.Stop("warning");assert(play("notification"))
assert(play("boundary") and not playing[10] and playing[11])
A.Stop("boundary")
assert(play("preview"));fail=true;assert(not play("fight") and playing[12]);fail=false
assert(play("fight"));playing[13]=false;assert(play("preview"))
A.Stop("fight");assert(playing[14])
A.Stop("preview")
-- Forever/unknown handle API: bounded estimated activity, no polling.
C_Sound=nil;IsSoundHandlePlaying=nil
assert(A.Play("fight",function()return true,nil end,"unknown","SFX",1.5))
assert(not A.CanPlay("preview"));now=11.6;assert(A.CanPlay("preview"))
assert(play("preview"));A.Stop("preview")
-- Protected values and native failures must never enter the handle table.
local secret={};issecretvalue=function(v)return v==secret end
assert(not A.Play("countdown",function()return secret,secret end,"bad","SFX"))
assert(A.Play("fight",function()return true,secret end,"protected","SFX",1))
assert(not A.HasHandle("fight") and not A.CanPlay("preview"))
A.Stop("fight");assert(A.CanPlay("preview"))
-- Actual-position samples are lower-priority and have independent
-- cancellation identities within the existing main lane.
issecretvalue=nil
C_Sound={IsPlaying=function(id)return playing[id]end}
for _,owner in ipairs({"countdownPreview","resultPreview","notificationPreview"}) do
    assert(play("victory"))
    local live=#calls
    assert(not play(owner) and playing[live])
    A.Stop(owner);assert(playing[live])
    A.Stop("victory")
    assert(play(owner))
    local sample=#calls
    A.Stop("preview");A.Stop("countdown");A.Stop("fight");A.Stop("defeat")
    assert(playing[sample] and A.HasHandle(owner))
    assert(play("notification") and not playing[sample])
    A.Stop(owner);assert(A.HasHandle("notification"))
    A.Stop("notification")
    assert(play(owner))
    sample=#calls
    assert(play("boundary") and not playing[sample])
    assert(not play(owner))
    A.Stop("boundary")
    assert(play(owner));A.Stop(owner);assert(not A.HasHandle(owner))
end
print("C07 preview audio ownership: PASS")
print("Audio playback: PASS (priority, alert and interface isolation, owner-safe cleanup, native status, bounded fallback, failure and secret guards)")

-- C18: one-shot limits for standalone previews and custom notifications.
-- No effect on existing world countdown/result/notification lifecycles.
local timers={}
C_Timer={NewTimer=function(seconds,fn)
    local t={seconds=seconds,fn=fn};function t:Cancel()self.cancelled=true end
    timers[#timers+1]=t;return t
end}
assert(A.Play("preview",PlaySoundFile,"long","SFX",2))
local t=timers[#timers];local id=#calls
assert(t.seconds==2 and playing[id] and A.GetDiagnosticResources().timers==1)
t.fn();assert(not playing[id] and not A.HasHandle("preview") and A.GetDiagnosticResources().timers==0)
-- Cancelled/replaced timers cannot cut a subsequent sound, even with reused native IDs.
assert(A.Play("preview",PlaySoundFile,"old","SFX",2))
local old=timers[#timers]
assert(A.Play("preview",PlaySoundFile,"new","SFX",3))
local fresh=timers[#timers];id=#calls
assert(old.cancelled and A.GetDiagnosticResources().timers==1)
old.fn();assert(playing[id] and A.HasHandle("preview"))
fail=true;assert(not A.Play("preview",PlaySoundFile,"rejected","SFX",1));fail=false
assert(playing[id] and A.GetDiagnosticResources().timers==1)
A.Stop("preview");assert(fresh.cancelled and not playing[id] and A.GetDiagnosticResources().timers==0)
assert(A.Play("preview",PlaySoundFile,"preview","SFX",2))
old=timers[#timers];assert(play("victory"));id=#calls
assert(old.cancelled and A.GetDiagnosticResources().timers==0)
old.fn();assert(playing[id] and A.HasHandle("victory"));A.Stop("victory")
assert(A.Play("notification",PlaySoundFile,"custom","SFX",9,true))
t=timers[#timers];id=#calls
assert(t.seconds==9 and A.GetDiagnosticResources().timers==1)
t.fn();assert(not playing[id] and not A.HasHandle("notification"))
assert(A.Play("notification",PlaySoundFile,"original","SFX",9))
assert(A.GetDiagnosticResources().timers==0);A.Stop("notification")
assert(A.Play("notificationPreview",PlaySoundFile,"custom","SFX",8,true))
old=timers[#timers];assert(play("boundary"))
assert(old.cancelled and A.GetDiagnosticResources().timers==0)
old.fn();assert(A.HasHandle("boundary"));A.Stop("boundary")
-- Missing handle/scheduler cannot be made stoppable by an invented handle.
assert(A.Play("preview",function()return true,nil end,"unknown","SFX",1))
assert(A.GetDiagnosticResources().timers==0);A.Stop("preview")
C_Timer.NewTimer=function()error("unavailable")end
assert(A.Play("preview",PlaySoundFile,"no timer","SFX",2))
assert(A.GetDiagnosticResources().timers==0);A.Stop("preview")
assert(A.GetDiagnosticResources().timers==0)
-- The longest original result sample exceeds the old ten-second clamp.
-- No second limit timer is added to actual world result sound.
C_Timer.NewTimer=function(seconds,fn)
    local t={seconds=seconds,fn=fn};function t:Cancel()self.cancelled=true end
    timers[#timers+1]=t;return t
end
assert(A.Play("preview",PlaySoundFile,"long-result","SFX",10.464))
t=timers[#timers];id=#calls
assert(math.abs(t.seconds-10.464)<.001 and playing[id] and A.GetDiagnosticResources().timers==1)
A.Stop("preview");assert(t.cancelled and A.GetDiagnosticResources().timers==0)
assert(A.Play("victory",PlaySoundFile,"long-result","SFX",10.464))
id=#calls;assert(A.GetDiagnosticResources().timers==0)
A.Stop("victory",550);assert(stopped[#stopped].id==id and stopped[#stopped].fade==550)
assert(A.Play("notification",PlaySoundFile,"long-notification","SFX",11,true))
assert(timers[#timers].seconds==10,"other audio owners keep their former bound")
A.Stop("notification")
print("C18 sound deadlines: PASS (expiry, cancellation, replacement, rejection, preemption, custom-only, unavailable handle/scheduler)")

-- Result exit uses the real visual duration, not a second audio deadline.
do
    assert(play("victory"));local id=#calls
    A.Stop("defeat",550);assert(playing[id])
    A.Stop("victory",550);assert(stopped[#stopped].id==id and stopped[#stopped].fade==550)
    assert(play("defeat"));id=#calls;A.Stop("defeat");assert(stopped[#stopped].id==id and stopped[#stopped].fade==0)
    assert(play("resultPreview"));id=#calls;A.Stop("resultPreview",550);assert(stopped[#stopped].id==id and stopped[#stopped].fade==550)
    assert(play("interface"));A.Stop("interface",550);assert(stopped[#stopped].fade==40)
    assert(A.GetDiagnosticResources().timers==0)
end
