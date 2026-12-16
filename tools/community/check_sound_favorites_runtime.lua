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
DuelsReimaginedDB={duelCountdownSoundPack="pack:VoiceA"}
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
local function add(k,a,b)
    check(S.ToggleSoundFavorite(k,a),"star A")
    check(S.ToggleSoundFavorite(k,b),"star B")
    check(S.SetSoundRandom(k,true),"shuffle enabled")
end
local f,random=S.GetSoundFavorites(key)
check(#f==0 and not random and S.Get(key)=="pack:VoiceA","old single preference preserved")
add(key,"pack:VoiceA","pack:VoiceB")
f,random=S.GetSoundFavorites(key)
check(#f==2 and random and S.IsModified(key),"saved favorites")
f[1]="bad"
check(S.GetSoundFavorites(key)[1]=="pack:VoiceA","get returns a copy")
check(#S.GetSoundFavorites("showdownCountdownSoundPack")==0,"scopes independent")
check(not S.ToggleSoundFavorite("duelFightSoundPack","pack:VoiceA"),"reject wrong cue kind")
check(not S.ToggleSoundFavorite("notificationWarningSoundPack","notification:default"),"warning not shuffled")
check(not S.ToggleSoundFavorite("badKey","pack:VoiceA"),"reject unknown setting")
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
local first=countdown(false)
local previewFirst=countdown(true)
check(countdown(true)~=previewFirst,"world preview avoids consecutive repeats")
InCombatLockdown=function()return false end
ns.DuelDetection={GetSnapshot=function()return {state="idle"}end}
local function studioCue()
    check(A.PreviewCue("countdown",3,"countdown"),"Studio sound preview played")
    local path=played[#played][1]
    A.Stop("preview");now=now+1;return path
end
check(studioCue()~=studioCue(),"Studio Play Preview uses shuffle")
local second=countdown(false)
check(second~=first,"preview did not consume live shuffle history")
check(countdown(false)~=second,"no consecutive live repeat")
check(S.SetSoundRandom(key,false),"single mode")
check(countdown(false)=="VoiceA","original single choice restored")
check(#S.GetSoundFavorites(key)==2,"single mode retains stars")
check(S.SetSoundRandom(key,true),"restore random")
S.ToggleSoundFavorite(key,"pack:VoiceB")
S.ToggleSoundFavorite(key,"pack:Missing")
check(countdown(false)=="VoiceA","missing favorite skipped")
S.ToggleSoundFavorite(key,"pack:VoiceA")
check(countdown(false)=="VoiceA","all unavailable falls back to original selection")
check(#S.GetSoundFavorites(key)==1,"unavailable favorite retained")
add("duelFightSoundPack","fight:one","fight:two")
local function fight()
    check(A.PlayFight(false,"countdown")~=nil,"fight played")
    local path=played[#played][1];A.Stop("fight");now=now+1;return path
end
check(fight()~=fight(),"fight shuffle")
add("duelVictorySoundPack","victory:one","victory:two")
local function result()
    check(A.PlayResult("victory",false),"result played")
    local path=played[#played][1];A.Stop("victory");now=now+6;return path
end
check(result()~=result(),"victory shuffle")
-- Use the shipped original catalogue, not fabricated short fixture media,
-- to verify that Studio resolves the longest result and allows its full length.
local priorManifest=ns.SoundPacks
local sampleTimers={}
C_Timer={NewTimer=function(seconds,fn)
    local timer={seconds=seconds,fn=fn};function timer:Cancel()self.cancelled=true end
    sampleTimers[#sampleTimers+1]=timer;return timer
end}
assert(loadfile(root.."Core/SoundPacks.lua"))("DuelsReimagined",ns)
S.SetSoundRandom("duelVictorySoundPack",false)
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
add(nk,"notification:default","notification:chime")
local function available(v)return A.IsNotificationAvailable("achievement",v)end
local one=A.SelectSound(nk,false,available)
A.RememberSound(nk,one,false)
local sample=A.SelectSound(nk,true,available);A.RememberSound(nk,sample,true)
check(A.SelectSound(nk,false,available)~=one,"notification preview isolated")
check(A.SelectSound(nk,true,available)~=sample,"notification preview avoids repeats")
ns.Notifications={GetPreviewSoundPath=function()
    local v=A.SelectSound(nk,true,available)
    return v,2,nk,v
end}
check(A.PreviewCue("notification","achievement"),"notification Studio sample")
local prior=played[#played][1];A.Stop("preview");now=now+1
check(A.PreviewCue("notification","achievement"),"notification second Studio sample")
check(played[#played][1]~=prior,"notification direct preview remembers accepted sample")
A.Stop("preview")
S.Reset(nk);check(S.Get(nk)=="notification:default" and #S.GetSoundFavorites(nk)==0,"notification reset")
DuelsReimaginedCharacterPreferences.preferenceV1.values.soundFavorites[key]={keys={"pack:VoiceA","pack:VoiceA",false,"wrong","builtin:tick","pack:VoiceB"},random=true}
check(#S.GetSoundFavorites(key)==2,"corrupt entries and duplicates filtered")
local saved=DuelsReimaginedCharacterPreferences;DuelsReimaginedCharacterPreferences={preferenceV1={version=1,values={duelCountdownSoundPack="pack:VoiceB"}}}
check(#S.GetSoundFavorites(key)==0 and S.Get(key)=="pack:VoiceB","new saved root read")
DuelsReimaginedCharacterPreferences=saved
S.Reset(key);f,random=S.GetSoundFavorites(key)
check(#f==0 and not random and S.Get(key)=="pack:Overwatch/Wrecking Ball","reset clears only associated favorites")
check(#S.GetSoundFavorites("duelFightSoundPack")==2,"other cue favorites preserved")
check(not S.ToggleSoundFavorite(key,"builtin:tick"),"retired tick cannot be starred")
DuelsReimaginedCharacterPreferences.preferenceV1.values.duelCountdownSoundPack="builtin:tick"
check(S.Get(key)=="pack:Overwatch/Wrecking Ball","legacy tick resolves to new default")
print("Sound favorites runtime: PASS ("..checks.." checks)")
