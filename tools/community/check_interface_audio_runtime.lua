-- Pure mock: no real player state, game sounds or audio files are read.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local enabled,installed,combat,now,channel,fail=false,false,false,1,"SFX",false
local calls,stopped={},{}
local ns={Settings={Get=function(key)
    if key=="interfaceSounds" then return enabled end
    if key=="interfaceSoundChannel" then return channel end
end}}
C_AddOns={IsAddOnLoaded=function(name)assert(name=="DuelsReimagined_SoundPacks");return installed end}
InCombatLockdown=function()return combat end
GetTime=function()return now end
PlaySoundFile=function(path,bus)
    calls[#calls+1]={path,bus}
    if fail then error("Missing asset") end
    return true,#calls
end
StopSound=function(handle)stopped[#stopped+1]=handle end
assert(loadfile(base.."Core/InterfaceAudio.lua"))("DuelsReimagined",ns)
local A=ns.InterfaceAudio
assert(not A.Available() and not A.Play("open") and #calls==0)
installed=true;assert(A.Available() and not A.Play("open") and #calls==0)
enabled=true;combat=true;assert(not A.Play("open") and #calls==0)
combat=false;assert(A.Play("open"))
assert(calls[1][1]=="Interface\\AddOns\\DuelsReimagined_SoundPacks\\Interface\\Open.ogg" and calls[1][2]=="SFX")
assert(not A.Play("click") and #calls==1)
now=2;channel="Dialog";assert(A.Play("page") and calls[2][2]=="Dialog" and stopped[1]==1)
A.Stop();assert(stopped[2]==2)
now=3;fail=true;assert(not A.Play("book") and #calls==3)
fail=false;now=4
local b={enabled=true,visible=true,available=true}
function b:HookScript(name,fn)assert(name=="OnClick");self.hook=fn;self.binds=(self.binds or 0)+1 end
function b:IsEnabled()return self.enabled end
function b:IsVisible()return self.visible end
A.Bind(b);A.Bind(b);assert(b.binds==1)
b:hook("RightButton");assert(#calls==3)
b.enabled=false;b:hook("LeftButton");assert(#calls==3)
b.enabled=true;b.visible=false;b:hook("LeftButton");assert(#calls==3)
b.visible=true;b:hook("LeftButton");assert(#calls==4 and calls[4][1]:match("Click%.ogg$"))
now=5;b._duelsInterfaceSoundSilent=true;b:hook("LeftButton");assert(#calls==4)
enabled=false;assert(not A.Play("cancel") and #calls==4)
A.Stop();assert(stopped[#stopped]==4)
print("Interface audio: PASS (off, missing companion, combat, channel, paths, cooldown, cleanup, failed asset, bind guards)")
