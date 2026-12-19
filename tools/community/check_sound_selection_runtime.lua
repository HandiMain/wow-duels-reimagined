-- Run with Lua 5.1 from the repository root. Actual settings/catalogue/handle
-- owners, isolated SavedVariables and native audio mocks; no game data.
local root="addon/DuelsReimagined/"
local ns={}
local loader
CreateFrame=function()
    local f={RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function(self,_,fn)self.fire=fn end}
    if not loader then loader=f end
    return f
end
DuelsReimaginedDB={duelCountdownSoundPack="pack:VoiceA",soundFavorites={duelCountdownSoundPack={keys={"pack:VoiceB"},random=true}}}
DuelsReimaginedCharacterPreferences={sentinel="unchanged"}
local now=100
GetTime=function()return now end
local played={}
PlaySoundFile=function(path,channel)played[#played+1]={path,channel};return true,#played end
StopSound=function()end
ns.SoundPacks={version=1,groups={{label="Voices",packs={
    {key="VoiceA",label="Voice A"},{key="VoiceB",label="Voice B"},
}}},fight={
    {key="one",label="One",category="Voices",duration=.5},
    {key="two",label="Two",category="Voices",duration=.6},
},results={victory={{key="one",label="One",duration=.5},{key="two",label="Two",duration=.6}}},
notifications={achievement={{key="chime",label="Chime",duration=2},{key="../bad",label="Bad",duration=2}}}}
assert(loadfile(root.."Core/Settings.lua"))("DuelsReimagined",ns)
loader.fire(loader,"ADDON_LOADED","DuelsReimagined")
assert(loadfile(root.."Core/AudioPlayback.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."Core/CountdownAudio.lua"))("DuelsReimagined",ns)
local S,A=ns.Settings,ns.CountdownAudio
local key="duelCountdownSoundPack"
local checks=0
local function check(value,label)assert(value,label);checks=checks+1 end
check(S.Get(key)=="pack:VoiceA" and DuelsReimaginedDB.soundFavorites==nil,"legacy account shuffle removed; single selection preserved")
check(S.GetSoundFavorites==nil and A.SelectSound==nil,"retired APIs absent")
check(DuelsReimaginedCharacterPreferences.sentinel=="unchanged","character storage untouched")
local function countdown(preview)
    A.ResetCountdownSelection(preview,true)
    local prefix
    for stage=3,1,-1 do
        check(A.Play(stage,preview,"countdown",true),"countdown played")
        local path=played[#played][1]
        local voice=path:match("(Voice[AB])")
        check(voice~=nil,"catalogue choice")
        if prefix then check(voice==prefix,"one voice per countdown")else prefix=voice end
        check(path:find(tostring(stage)..".ogg",1,true)~=nil,"correct number")
        now=now+1
    end
    A.Stop(preview and "countdownPreview" or "countdown")
    return prefix
end
check(countdown(false)=="VoiceA" and countdown(false)=="VoiceA","stable selected voice")
check(countdown(true)=="VoiceA","world preview uses selected voice")
InCombatLockdown=function()return false end
ns.DuelDetection={GetSnapshot=function()return {state="idle"}end}
local function studioCue()
    check(A.PreviewCue("countdown",3,"countdown"),"Studio sound preview played")
    local path=played[#played][1]
    A.Stop("preview");now=now+1;return path
end
check(studioCue()==studioCue(),"Studio previews selected voice")
S.Set(key,"pack:VoiceB")
check(countdown(false)=="VoiceB" and countdown(true)=="VoiceB","explicit selection updates live and preview")
S.Set("duelFightSoundPack","fight:one")
local function fight()
    check(A.PlayFight(false,"countdown")~=nil,"fight played")
    local path=played[#played][1];A.Stop("fight");now=now+1;return path
end
check(fight()==fight(),"fight uses selected cue")
S.Set("duelVictorySoundPack","victory:one")
local function result()
    check(A.PlayResult("victory",false),"result played")
    local path=played[#played][1];A.Stop("victory");now=now+6;return path
end
check(result()==result(),"victory uses selected cue")
-- Use the shipped original catalogue, not fabricated short fixture media,
-- to verify that Studio resolves the longest result and allows its full length.
local priorManifest=ns.SoundPacks
local sampleTimers={}
C_Timer={NewTimer=function(seconds,fn)
    local timer={seconds=seconds,fn=fn};function timer:Cancel()self.cancelled=true end
    sampleTimers[#sampleTimers+1]=timer;return timer
end}
assert(loadfile(root.."Core/SoundPacks.lua"))("DuelsReimagined",ns)
S.Set("duelVictorySoundPack","victory:victory8")
check(A.PreviewCue("victory"),"long original result preview")
local sample=sampleTimers[#sampleTimers]
check(played[#played][1]:find("Victory\\victory8.mp3",1,true)~=nil,"original MP3 path")
check(sample and math.abs(sample.seconds-10.464)<.001,"full source duration plus cleanup margin")
A.Stop("preview");check(sample.cancelled,"explicit sample cancellation")
S.Set("duelDefeatSoundPack","defeat:defeat1")
check(A.PreviewCue("defeat"),"long original defeat preview")
sample=sampleTimers[#sampleTimers]
check(played[#played][1]:find("Defeat\\defeat1.mp3",1,true)~=nil and math.abs(sample.seconds-9.523)<.001,"full defeat preview")
A.Stop("preview")
ns.SoundPacks=priorManifest
C_Timer=nil
local nk=S.GetNotificationSoundKey("achievement")
check(S.Get(nk)=="notification:default","notification default")
local choices=A.GetNotificationChoices("achievement",S.Get(nk))
check(#choices==2 and choices[2].key=="notification:chime","validated notification manifest")
check(A.IsNotificationAvailable("achievement","notification:chime"),"new clip available")
check(not A.IsNotificationAvailable("warning","notification:chime"),"notification categories isolated")
S.Set(nk,"notification:chime")
local path,duration=A.ResolveNotificationSound("achievement",S.Get(nk))
check(path and path:find("achievement\\chime.ogg",1,true) and duration==2,"notification path and duration")
ns.Notifications={GetPreviewSoundPath=function()
    return A.ResolveNotificationSound("achievement",S.Get(nk))
end}
check(A.PreviewCue("notification","achievement"),"notification Studio sample")
local prior=played[#played][1];A.Stop("preview");now=now+1
check(A.PreviewCue("notification","achievement"),"notification second Studio sample")
check(played[#played][1]==prior,"notification uses selected sound")
A.Stop("preview")
S.Reset(nk);check(S.Get(nk)=="notification:default","notification reset")
S.Reset(key);check(S.Get(key)=="pack:Overwatch/Wrecking Ball","reset restores category default")
check(S.Get("duelFightSoundPack")=="fight:one","other cue unchanged")
DuelsReimaginedCharacterPreferences.preferenceV1.values.duelCountdownSoundPack="builtin:tick"
check(S.Get(key)=="pack:Overwatch/Wrecking Ball","legacy tick resolves to new default")
print("Direct sound selection runtime: PASS ("..checks.." checks)")
