-- Production Settings owner; isolated roots and explicit game lifecycle.
local base="addon/DuelsReimagined/"
local function Boot()
    local frames={}
    CreateFrame=function()
        local f={}
        function f:RegisterEvent(event)self.event=event end
        function f:UnregisterEvent()self.event=nil end
        function f:SetScript(_,fn)self.fire=fn end
        frames[#frames+1]=f;return f
    end
    local ns={CountdownAudio={IsAvailable=function()return true end,Stop=function()end},Client={IsRetail=function()return true end,IsForever=function()return false end}}
    assert(loadfile(base.."Core/Settings.lua"))("DuelsReimagined",ns)
    local S=ns.Settings
    assert(S.GetStorageHealth()=="SKIP")
    frames[1].fire(frames[1],"ADDON_LOADED","DuelsReimagined")
    return S
end
DuelsReimaginedDB={duelHUDSessionStats=false,duelHUDLevels=false,duelHUDEnabled=false,duelHUDScale=.9,menuScale=.85,
    duelCountdownSoundPack="pack:VoiceA",
    soundFavorites={duelCountdownSoundPack={keys={"pack:VoiceA"},random=true}},
    widgetPosition={x=10,y=20},reduceMotion=true,diagnosticHistoryEnabled=true,
    lastWorkspace={section="hall",page="history",scroll=45},handbookWelcome="acknowledged",
    duelFinaleCamera=true,duelFinaleHideHUD=true,duelCountdownFont="builtin:Morpheus",untouched={marker=7}}
DuelsReimaginedCharacterPreferences={sentinel="preserve"}
DuelsReimaginedCompetitiveDB={sentinel="account data"}
DuelsReimaginedCharacterDB={sentinel="character data"}
local competitive,character=DuelsReimaginedCompetitiveDB,DuelsReimaginedCharacterDB
local account=DuelsReimaginedDB
local A=Boot()
assert(A.GetPreferenceMigrationState()=="migrated")
assert(A.GetPreferenceScope("duelFinaleCamera")==nil and account.duelFinaleCamera==nil and account.duelFinaleHideHUD==nil)
assert(DuelsReimaginedCharacterPreferences.preferenceV1.values.duelFinaleCamera==nil)
assert(A.Get("duelCountdownFont")=="default" and A.Get("showdownCountdownFont")=="default" and A.Get("rankedCountdownFont")=="default")
A.Set("duelCountdownFont","builtin:Morpheus")
assert(A.GetPreferenceScope("duelHUDEnabled")=="character" and A.GetPreferenceScope("reduceMotion")=="account")
assert(A.GetPreferenceScope("competitiveConsent")=="fixed")
assert(not A.Get("duelHUDEnabled") and A.Get("duelHUDScale")==.9 and math.abs(A.Get("menuScale")-.85)<.00001)
assert(A.GetPreferenceScope("duelHUDSessionStats")=="character" and not A.Get("duelHUDSessionStats"))
assert(A.Get("reduceMotion") and A.Get("diagnosticHistoryEnabled"))
assert(A.GetWorkspace()==nil and not A.PrepareHandbook())
assert(A.Get("duelCountdownSoundPack")=="pack:VoiceA" and account.soundFavorites==nil)
local a=DuelsReimaginedCharacterPreferences
assert(a.sentinel=="preserve" and a.preferenceV1.values.soundFavorites==nil)
A.Set("duelHUDEnabled",true);A.Set("duelHUDScale",1.15);A.Set("menuScale",1.1)
A.Set("reduceMotion",false)
A.SetWidgetPosition(50,60);A.SetWorkspace("hall","profile",12)
A.Set("duelCountdownSoundPack","pack:VoiceB")
a.preferenceV1.values.soundFavorites={duelCountdownSoundPack={keys={"pack:VoiceA"},random=true}}
assert(account.duelHUDEnabled==false and account.duelHUDScale==.9 and account.menuScale==.85)
assert(account.widgetPosition.x==10 and account.duelCountdownSoundPack=="pack:VoiceA")
assert(account.reduceMotion==false and account.untouched.marker==7)
a.preferenceV1.values.duelFinaleCamera=true;a.preferenceV1.values.duelFinaleHideHUD=true
A=Boot()
assert(a.preferenceV1.values.duelFinaleCamera==nil and a.preferenceV1.values.duelFinaleHideHUD==nil)
assert(a.preferenceV1.values.soundFavorites==nil and A.Get("duelCountdownSoundPack")=="pack:VoiceB")
assert(A.GetPreferenceMigrationState()=="ready" and A.Get("duelHUDEnabled") and A.Get("duelHUDScale")==1.15)
assert(A.Get("duelCountdownFont")=="builtin:Morpheus","explicit post-migration selection survives reload")
assert(A.GetWorkspace()=="hall" and not A.Get("duelHUDSessionStats"))
DuelsReimaginedCharacterPreferences=nil
local B=Boot()
assert(B.Get("duelHUDSessionStats")==true and B.Get("duelHUDLevels")==true and B.Get("duelHUDEnabled")==true)
assert(B.Get("duelHUDScale")==1 and B.Get("menuScale")==1 and not B.Get("reduceMotion"))
assert(B.GetWorkspace()==nil and B.Get("duelCountdownSoundPack")==B.GetDefault("duelCountdownSoundPack"))
local x,y=B.GetWidgetPosition();assert(x==280 and y==0)
B.Set("duelHUDSessionStats",false)
B=Boot()
assert(B.Get("duelHUDSessionStats")==false)
B.Reset("duelHUDSessionStats")
B=Boot()
assert(B.Get("duelHUDSessionStats")==true and account.duelHUDSessionStats==false)
B.SetWidgetPosition(-20,30)
local b=DuelsReimaginedCharacterPreferences
DuelsReimaginedCharacterPreferences=a
A=Boot()
assert(not A.Get("duelHUDSessionStats"))
assert(A.Get("duelHUDScale")==1.15 and A.Get("duelCountdownSoundPack")=="pack:VoiceB")
x,y=A.GetWidgetPosition();assert(x==50 and y==60)
DuelsReimaginedCharacterPreferences=b
B=Boot()
assert(B.Get("duelHUDScale")==1 and B.Get("duelCountdownSoundPack")=="pack:Overwatch/Wrecking Ball")
assert(account.duelHUDScale==.9 and DuelsReimaginedCompetitiveDB==competitive and DuelsReimaginedCharacterDB==character)
DuelsReimaginedCharacterPreferences={}
local fresh=Boot()
assert(fresh.Get("duelHUDSessionStats")==true and fresh.PrepareHandbook())
-- Invalid root must remain intact; no copying from another character or account.
DuelsReimaginedCharacterPreferences={preferenceV1={version=999,values={duelHUDEnabled=false}}}
local bad=DuelsReimaginedCharacterPreferences
local C=Boot()
assert(C.GetPreferenceMigrationState()=="schema_unreadable" and C.GetStorageHealth()=="WARN")
C.Set("duelHUDEnabled",true)
assert(DuelsReimaginedCharacterPreferences==bad and bad.preferenceV1.version==999 and not bad.preferenceV1.values.duelHUDEnabled)
-- A malformed account migration source is not committed as a completed migration.
DuelsReimaginedDB="preserve invalid account"
DuelsReimaginedCharacterPreferences=nil
C=Boot()
assert(C.GetPreferenceMigrationState()=="account_unreadable" and DuelsReimaginedDB=="preserve invalid account")
assert(DuelsReimaginedCharacterPreferences==nil)
print("Character preferences: PASS (one-time detached migration, alts, reload, resets, account exceptions, malformed roots and competitive data isolation)")
