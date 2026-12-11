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
