local _,ns=...
-- Optional paper interface cues. Audio assets belong to SoundPacks, not
-- this addon. Never play from a refresh, hover, or background event.
local A={};ns.InterfaceAudio=A
local S=ns.Settings
local BASE="Interface\\AddOns\\DuelsReimagined_SoundPacks\\Interface\\"
local cues={open="Open",close="Close",page="Page",click="Click",confirm="Confirm",cancel="Cancel",on="On",off="Off",book="Book"}
local last=-math.huge
local handle
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local good,secret=pcall(issecretvalue,v)
        if not good or secret then return nil end
    end
    return v
end
function A.Available()
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if loaded then return Read(loaded,"DuelsReimagined_SoundPacks")==true end
    return type(DuelsReimaginedSoundPacks)=="table" and DuelsReimaginedSoundPacks.version==1
end
function A.Stop()
    if handle and type(StopSound)=="function" then pcall(StopSound,handle,40) end
    handle=nil
end
function A.Play(cue)
    if S.Get("interfaceSounds")~=true or not cues[cue] or not A.Available()
        or Read(InCombatLockdown)~=false or type(PlaySoundFile)~="function" then return false end
    local now=Read(GetTime)
    if type(now)~="number" or now~=now or now==math.huge then return false end
    -- Specific action sounds are emitted before the shared click hook.
    -- Suppress a second click and avoid unbounded overlap on rapid inputs.
    local elapsed=now-last
    if elapsed>=0 and elapsed<(cue=="click" and .20 or .055) then return false end
    last=now
    A.Stop()
    local ok,played,nextHandle=pcall(PlaySoundFile,BASE..cues[cue]..".ogg",S.Get("interfaceSoundChannel"))
    if ok and played==true then handle=type(nextHandle)=="number" and nextHandle or nil;return true end
    return false
end
function A.Bind(button,cue)
    if not button or button._duelsInterfaceSoundBound then return end
    button._duelsInterfaceSoundBound=true
    button:HookScript("OnClick",function(self,mouse)
        if mouse~="LeftButton" or self._duelsInterfaceSoundSilent or self.available==false or
            (self.IsEnabled and not self:IsEnabled()) or (self.IsVisible and not self:IsVisible()) then return end
        A.Play(cue or "click")
    end)
end
