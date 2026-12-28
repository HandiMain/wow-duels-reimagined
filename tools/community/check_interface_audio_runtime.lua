-- Pure mock: no real player state, game sounds or audio files are read.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local enabled,combat,now,channel,fail=false,false,1,"SFX",false
local calls,stopped={},{}
local ns={Settings={Get=function(key)
    if key=="interfaceSounds" then return enabled end
    if key=="interfaceSoundChannel" then return channel end
end}}
C_AddOns={IsAddOnLoaded=function()error("bundled audio must not query a companion")end}
InCombatLockdown=function()return combat end
GetTime=function()return now end
PlaySoundFile=function(path,bus)
    calls[#calls+1]={path,bus}
    if fail then error("Missing asset") end
    return true,#calls
end
StopSound=function(handle)stopped[#stopped+1]=handle end
assert(loadfile(base.."Core/AudioPlayback.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/InterfaceAudio.lua"))("DuelsReimagined",ns)
local A=ns.InterfaceAudio
assert(not A.Available() and not A.Play("open") and #calls==0)
assert(loadfile(base.."Core/SoundPacks.lua"))("DuelsReimagined",ns)
assert(A.Available() and not A.Play("open") and #calls==0)
enabled=true;combat=true;assert(not A.Play("open") and #calls==0)
combat=false;assert(A.Play("open"))
assert(calls[1][1]=="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Packs\\Interface\\Open.ogg" and calls[1][2]=="SFX")
assert(not A.Play("click") and #calls==1)
now=2;channel="Dialog";assert(A.Play("page") and calls[2][2]=="Dialog" and stopped[1]==1)
A.Stop();assert(stopped[2]==2)
now=3;fail=true;assert(not A.Play("book") and #calls==3)
fail=false;now=4
local b={enabled=true,visible=true,available=true}
function b:HookScript(name,fn)
    assert(name=="PreClick" or name=="OnClick" or name=="PostClick" or name=="OnMouseDown" or name=="OnLeave")
    self[name]=fn;self.binds=(self.binds or 0)+1
end
function b:Click(mouse,action)
    self:PreClick(mouse)
    if action then action(self) end
    self:OnClick(mouse)
    self:PostClick(mouse)
end
function b:IsEnabled()return self.enabled end
function b:IsVisible()return self.visible end
A.Bind(b);A.Bind(b);assert(b.binds==5)
b:Click("RightButton");assert(#calls==3)
b.enabled=false;b:Click("LeftButton");assert(#calls==3)
b.enabled=true;b.visible=false;b:Click("LeftButton");assert(#calls==3)
b.visible=true;b:Click("LeftButton");assert(#calls==4 and calls[4][1]:match("Click%.ogg$"))
now=5;b._duelsInterfaceSoundSilent=true;b:Click("LeftButton");assert(#calls==4)
b._duelsInterfaceSoundSilent=false
b.available=false;b:Click("LeftButton");assert(#calls==4)
b.available=true
b:Click("LeftButton",function(self) self.visible=false end)
assert(#calls==5 and calls[5][1]:match("Click%.ogg$"))
now=6;b.visible=true
b:Click("LeftButton",function(self) self.enabled=false;assert(A.Play("confirm")) end)
assert(#calls==6 and calls[6][1]:match("Confirm%.ogg$"))
now=7;b.enabled=true;b:OnClick("LeftButton");assert(#calls==6)
-- Different physical clicks at identical clock times are not duplicates.
b:Click("LeftButton");b:Click("LeftButton");assert(#calls==8)
b:Click("LeftButton",function()assert(A.UserClick("page"))end);assert(#calls==9)
b:PreClick("LeftButton");b:PostClick("LeftButton");assert(#calls==10)
b:OnMouseDown("LeftButton");b:OnClick("LeftButton");b:PostClick("LeftButton");assert(#calls==11)
b:OnMouseDown("LeftButton");b:OnLeave();b:OnClick("LeftButton");assert(#calls==11)
enabled=false;assert(not A.Play("cancel") and #calls==11)
A.Stop();assert(stopped[#stopped]==11)
print("Interface audio: PASS (off, missing manifest, combat, channel, paths, cooldown, cleanup, failed asset, bind guards)")
