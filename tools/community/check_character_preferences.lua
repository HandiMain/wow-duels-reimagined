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
    local ns={Client={IsRetail=function()return true end,IsForever=function()return false end}}
    assert(loadfile(base.."Core/Settings.lua"))("DuelsReimagined",ns)
    local S=ns.Settings
    assert(S.GetStorageHealth()=="SKIP")
    frames[1].fire(frames[1],"ADDON_LOADED","DuelsReimagined")
    return S
end
DuelsReimaginedDB={duelHUDEnabled=false,duelHUDScale=.9,menuScale=.85,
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
assert(A.Get("reduceMotion") and A.Get("diagnosticHistoryEnabled"))
assert(A.GetWorkspace()==nil and not A.PrepareHandbook())
assert(A.GetSoundFavorites("duelCountdownSoundPack")[1]=="pack:VoiceA")
local a=DuelsReimaginedCharacterPreferences
assert(a.sentinel=="preserve" and a.preferenceV1.values.soundFavorites~=account.soundFavorites)
A.Set("duelHUDEnabled",true);A.Set("duelHUDScale",1.15);A.Set("menuScale",1.1)
A.Set("reduceMotion",false)
A.SetWidgetPosition(50,60);A.SetWorkspace("hall","profile",12)
assert(A.ToggleSoundFavorite("duelCountdownSoundPack","pack:VoiceB"))
assert(account.duelHUDEnabled==false and account.duelHUDScale==.9 and account.menuScale==.85)
assert(account.widgetPosition.x==10 and #account.soundFavorites.duelCountdownSoundPack.keys==1)
assert(account.reduceMotion==false and account.untouched.marker==7)
a.preferenceV1.values.duelFinaleCamera=true;a.preferenceV1.values.duelFinaleHideHUD=true
A=Boot()
assert(a.preferenceV1.values.duelFinaleCamera==nil and a.preferenceV1.values.duelFinaleHideHUD==nil)
assert(A.GetPreferenceMigrationState()=="ready" and A.Get("duelHUDEnabled") and A.Get("duelHUDScale")==1.15)
assert(A.Get("duelCountdownFont")=="builtin:Morpheus","explicit post-migration selection survives reload")
assert(A.GetWorkspace()=="hall")
DuelsReimaginedCharacterPreferences=nil
local B=Boot()
assert(B.GetPreferenceMigrationState()=="migrated" and not B.Get("duelHUDEnabled"))
assert(B.Get("duelHUDScale")==.9 and math.abs(B.Get("menuScale")-.85)<.00001 and not B.Get("reduceMotion"))
assert(B.GetWorkspace()==nil and #B.GetSoundFavorites("duelCountdownSoundPack")==1)
local x,y=B.GetWidgetPosition();assert(x==10 and y==20)
B.Set("duelHUDEnabled",true);B.Reset("duelHUDScale")
B.ResetSoundFavorites("duelCountdownSoundPack")
B.SetWidgetPosition(-20,30)
local b=DuelsReimaginedCharacterPreferences
DuelsReimaginedCharacterPreferences=a
A=Boot()
assert(A.Get("duelHUDScale")==1.15 and #A.GetSoundFavorites("duelCountdownSoundPack")==2)
x,y=A.GetWidgetPosition();assert(x==50 and y==60)
DuelsReimaginedCharacterPreferences=b
B=Boot()
assert(B.Get("duelHUDScale")==1 and #B.GetSoundFavorites("duelCountdownSoundPack")==0)
assert(account.duelHUDScale==.9 and DuelsReimaginedCompetitiveDB==competitive and DuelsReimaginedCharacterDB==character)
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
