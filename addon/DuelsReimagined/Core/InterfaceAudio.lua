local _,ns=...
-- Optional paper interface cues. Audio assets belong to SoundPacks, not
-- this addon. Never play from a refresh, hover, or background event.
local A={};ns.InterfaceAudio=A
local S=ns.Settings
local BASE="Interface\\AddOns\\DuelsReimagined_SoundPacks\\Interface\\"
local cues={open="Open",close="Close",page="Page",click="Click",confirm="Confirm",cancel="Cancel",on="On",off="Off",book="Book"}
local last=-math.huge
local serial=0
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
local function Play(cue,userClick)
    if S.Get("interfaceSounds")~=true or not cues[cue] or not A.Available()
        or Read(InCombatLockdown)~=false or type(PlaySoundFile)~="function" then return false end
    local now=Read(GetTime)
    if type(now)~="number" or now~=now or now==math.huge then return false end
    -- Deliberate clicks bypass the old global .20s cooldown; a physical
    -- click transaction, not elapsed time, deduplicates action feedback.
    local elapsed=now-last
    if not userClick and elapsed>=0 and elapsed<.055 then return false end
    local ok,played,nextHandle=pcall(PlaySoundFile,BASE..cues[cue]..".ogg",S.Get("interfaceSoundChannel"))
    if (not ok or played~=true) and cue=="page" then
        ok,played,nextHandle=pcall(PlaySoundFile,BASE..cues.click..".ogg",S.Get("interfaceSoundChannel"))
    end
    if ok and played==true then
        A.Stop();handle=type(nextHandle)=="number" and nextHandle or nil
        last=now;serial=serial+1;return true
    end
    return false
end
function A.Play(cue)return Play(cue,false)end
-- Explicit user navigation callbacks may play before replacing their own
-- frame. The generic hook observes the successful cue's serial and stays quiet.
function A.UserClick(cue)return Play(cue or "click",true)end
function A.Bind(button,cue)
    if not button or button._duelsInterfaceSoundBound then return end
    button._duelsInterfaceSoundBound=true
    local press,click
    local function Eligible(self,mouse)
        return mouse=="LeftButton" and not self._duelsInterfaceSoundSilent and self.available~=false and
            (not self.IsEnabled or self:IsEnabled()) and (not self.IsVisible or self:IsVisible())
    end
    button:HookScript("OnMouseDown",function(self,mouse)
        press=Eligible(self,mouse) and {serial=serial,at=Read(GetTime)} or nil
    end)
    button:HookScript("OnLeave",function()press=nil end)
    button:HookScript("PreClick",function(self,mouse)
        click={accepted=Eligible(self,mouse),serial=serial}
        press=nil
    end)
    local function Finish(self,mouse)
        local event=click
        click=nil
        if not event and press then
            local now=Read(GetTime)
            event={accepted=type(now)=="number" and type(press.at)=="number" and now>=press.at and now-press.at<=2,
                serial=press.serial}
        end
        press=nil
        if not event or not event.accepted or mouse~="LeftButton" or self._duelsInterfaceSoundSilent then return end
        if event.serial==serial then A.UserClick(cue) end
    end
    -- PostClick is an independent native fallback if an action replaces
    -- its OnClick script. Either completion path consumes the same input.
    button:HookScript("OnClick",Finish)
    button:HookScript("PostClick",Finish)
end
