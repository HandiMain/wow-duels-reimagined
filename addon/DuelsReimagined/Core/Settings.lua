local addonName, ns = ...

-- Single owner for account and character preferences. Read the SavedVariables global
-- on every access: WoW may replace its table after addon files have executed.
local Settings = {}
ns.Settings = Settings

Settings.MIN_SCALE = 0.65
Settings.MAX_SCALE = 1.20
Settings.SCALE_STEP = 0.05
-- Relative size of the Hero Broadcast Cards, not the scoreboard.
Settings.MIN_SPECTATOR_SCALE, Settings.MAX_SPECTATOR_SCALE = .60, 1
Settings.SPECTATOR_SCALE_STEP, Settings.DEFAULT_SPECTATOR_SCALE = .04, .72
local function NormalizeSpectatorScale(v)
    if type(v)~="number" or v~=v or math.abs(v)==math.huge then
        return Settings.DEFAULT_SPECTATOR_SCALE
    end
    v=math.max(Settings.MIN_SPECTATOR_SCALE,math.min(Settings.MAX_SPECTATOR_SCALE,v))
    return (60+4*math.floor((v*100-60)/4+.5))/100
end
-- Vertical spacing is independent of card scale. 100% uses the
-- available five-slot column; 0% retains the compact minimum gap.
local function NormalizeSpectatorSpacing(v)
    if type(v)~="number" or v~=v or math.abs(v)==math.huge then return 1 end
    return math.floor(math.max(0,math.min(1,v))*20+.5)/20
end
local function NormalizeSpectatorScoreScale(v)
    if type(v)~="number" or v~=v or math.abs(v)==math.huge then return 1 end
    return math.floor(math.max(.60,math.min(1,v))*20+.5)/20
end
-- Independent type scale: keep 100% as the Blizzard/Ellesmere default.
Settings.MIN_FONT_SCALE = 0.75
Settings.MAX_FONT_SCALE = 1.50
Settings.FONT_SCALE_STEP = 0.05

-- From earlier project's proven minimap + floating-access-widget design.
-- Access appearance is character-owned; UI modules never write roots.
Settings.MIN_WIDGET_SIZE, Settings.MAX_WIDGET_SIZE = 24, 128
Settings.WIDGET_SIZE_STEP = 2
Settings.MAX_WIDGET_TRANSPARENCY = 0.90
Settings.MIN_MINIMAP_SIZE, Settings.MAX_MINIMAP_SIZE = 24, 64
Settings.MINIMAP_SIZE_STEP = 2
Settings.MAX_MINIMAP_TRANSPARENCY = 0.90
local accessDefaults = {
    iconMode = "minimap", widgetSize = 42,
    widgetTransparency = 0, minimapAngle = 225,
    minimapSize = 36, minimapTransparency = 0,
}
local allowedModes = { minimap = true, widget = true, both = true, none = true }
local countdownStyles = {
    {key="impact",label="Gladiator"}, {key="slash",label="Blade Strike"},
    {key="forge",label="Molten Forge"}, {key="arcane",label="Arcane Rift"},
    {key="thunder",label="Thunderstrike"}, {key="cinematic",label="Cinematic"},
    {key="shatter",label="Shatter"}, {key="pulse",label="Heartbeat"},
    {key="minimal",label="Minimal"},
}
local countdownChannels={{key="SFX",label="Effects"},{key="Master",label="Master"},
    {key="Ambience",label="Ambience"},{key="Music",label="Music"},{key="Dialog",label="Dialog"}}
local allowedCountdownChannels={}
for _,choice in ipairs(countdownChannels) do allowedCountdownChannels[choice.key]=true end
function Settings.GetCountdownChannels()
    local out={}
    for i,v in ipairs(countdownChannels) do out[i]={key=v.key,label=v.label} end
    return out
end
local function ValidSharedSound(value)
    return type(value)=="string" and #value>4 and #value<=128 and
        value:sub(1,4)=="lsm:" and not value:find("%c")
end
local function ValidRecordSound(value)
    return value=="achievement" or value=="promotion" or value=="update" or value=="silent" or ValidSharedSound(value)
end
local function ValidCountdownPack(value)
    return type(value)=="string" and #value<=128 and
        (value:match("^pack:[%w _%-%/]+$")~=nil or ValidSharedSound(value))
end
local function ValidFightPack(value)
    return type(value)=="string" and #value<=128 and
        (value:match("^fight:[%w_%-]+$")~=nil or ValidSharedSound(value))
end
local notificationSoundKeys={
    notificationUpdateSoundPack="update",notificationPromotionSoundPack="promotion",
    notificationAchievementSoundPack="achievement",notificationRecordSoundPack="record",
    notificationTournamentSoundPack="tournament",notificationWarningSoundPack="warning",
}
local function ValidNotificationPack(value)
    return type(value)=="string" and #value<=128 and
        (value:match("^notification:[%w_%-]+$")~=nil or ValidSharedSound(value))
end
local resultSoundKeys={
    duelVictorySoundPack="victory",duelDefeatSoundPack="defeat",
}
local resultChannelKeys={duelVictoryAudioChannel="victory",duelDefeatAudioChannel="defeat"}
local resultDefaults={victory="victory:victory1",defeat="defeat:defeat4"}
local function ValidResultSound(value,kind)
    return type(value)=="string" and #value<=128 and
        (ValidSharedSound(value) or value:match("^"..kind..":[%w_%-]+$")~=nil)
end
local allowedCountdownStyles={}
for _,choice in ipairs(countdownStyles) do allowedCountdownStyles[choice.key]=true end
function Settings.GetCountdownStyles(context)
    local out={}
    if context=="showdown" then out[1]={key="showdown",label="Showdown"} end
    for _,v in ipairs(countdownStyles) do out[#out+1]={key=v.key,label=v.label} end
    return out
end

-- Separate preferences, not separate countdown engines. The original keys
-- remain authoritative for ordinary duels and legacy callers.
local countdownFields={
    duelCountdownVisual="CountdownVisual",duelCountdownStyle="CountdownStyle",
    duelCountdownFont="CountdownFont",duelCountdownSounds="CountdownSounds",
    duelCountdownSoundPack="CountdownSoundPack",duelCountdownAudioChannel="CountdownAudioChannel",
    duelFightSounds="FightSounds",duelFightSoundPack="FightSoundPack",duelFightAudioChannel="FightAudioChannel",
}
local scopedCountdown={}
for _,context in ipairs({"showdown","ranked"}) do
    for base,suffix in pairs(countdownFields) do
        scopedCountdown[context..suffix]={context=context,base=base}
    end
end
function Settings.CountdownKey(context,key)
    local suffix=countdownFields[key]
    if suffix and (context=="showdown" or context=="ranked") then return context..suffix end
    return key
end
function Settings.GetCountdown(context,key)
    return Settings.Get(Settings.CountdownKey(context,key))
end

-- Every persistent Options toggle belongs here, including future ones.
-- Retired preferences remain readable for existing runtime callers, but cannot
-- be disabled by legacy SavedVariables or written as user settings.
local fixedPreferences = {
    profileFactionBackdrop = true,
    patchNotesReminder = true,
    boundaryPredictive = true,
    boundaryReturnGuidance = true,
    boundaryReturnFlash = true,
    boundaryDynamicRing = true,
    personalRecordNotifications = true,
    duelIntroLighting = true,
    boundaryResponsiveness = 1,
    boundaryGlow = 1,
    boundaryPreviewScenario = "auto",
    personalRecordNotificationSound = "achievement",
    competitiveConsent = true,
    duelHUDAdaptive = true,
    duelHUDRematch = true,
    showdownConsent = true,
    duelHUDHideDungeon = true,
    duelHUDHideRaid = true,
    duelHUDHideBattleground = true,
    duelHUDHideArena = true,
    duelHUDInstanceNotice = false,
    prepClickCast = true,
    prepHealth = true,
    prepMana = true,
    prepDurability = true,
    prepFortitude = true,
    prepInnerFire = true,
    prepShadowform = true,
    prepIntellect = true,
    prepMark = true,
    prepShout = true,
    prepSkyfury = true,
    prepBronze = true,
    prepLethalPoison = true,
    prepUtilityPoison = true,
    prepWeapon = true,
    prepPet = true,
    prepSpirit = true,
    prepShadowProtection = true,
    prepArmor = true,
    prepThorns = true,
    prepAspect = true,
    prepPaladinAura = true,
    prepBlessing = true,
    prepShield = true,
}
local boolDefaults = {
    matchFont = false,
    profileShowModel = true,
    inspectCompanionEnabled = true,
    autoPeekMoving = true,
    reduceMotion = false,
    interfaceSounds = false,
    showFeatureHints = true,
    diagnosticHistoryEnabled = true,
    practiceDuels = false,
    duelHUDEnabled = true,
    duelHUDHideInstances = true,
    duelHUDHideCombat = false,
    duelHUDAutoExpand = false,
    duelHUDHideSpectator = false,
    duelHUDLocked = false,
    duelHUDFolded = false,
    duelHUDGrowUp = false,
    duelHUDSessionStats = true,
    duelHUDFamiliar = true,
    showdownCountdown = true,
    boundaryEnabled = true,
    prepEnabled = true,
    boundaryCompass = true, -- attachment, not visibility
    boundaryShowCompass = true,
    boundaryMinimap = true,
    boundaryVignette = true,
    boundarySound = false,
    duelCountdownVisual = true,
    duelCountdownSounds = true,
    duelFightSounds = true,
    duelResultVisual = true,
    duelResultVignette = true,
    duelVictorySounds = true,
    duelDefeatSounds = true,
    warGamesConsent = false,
    spectatorBroadcastEnabled = true,
    spectatorIntroEnabled = true,
    showTooltips = true,
    playerTooltipEnabled = true,
    notificationEnabled = true,
    notificationOutOfBounds = true,
    notificationSounds = true,
    showGameMenuButton = true,
    -- This is our membership in Blizzard's addon compartment, NOT the
    -- visibility of Blizzard's own compartment button.
    showInCompartment = true,
}

-- Only Addon Compartment membership needs a reload: Blizzard exposes a
-- registration API but no reliable in-session unregister contract.
local reloadRequired, loadValues = {}, {}
local ReadDB

-- Ellesmere integration is an optional capability, not a fixed user default.
-- No saved override: follow availability. Explicit stored choices persist.
local function EllesmereReady()
    return ns.Theme and type(ns.Theme.IsAvailable) == "function"
        and ns.Theme.IsAvailable() or false
end

local boundaryNumbers={boundaryScale={1,.75,1.25},boundaryRingOpacity={.8,.2,1},boundaryWarningIntensity={.65,.1,1},
    boundaryOpacity={1,.3,1},boundaryRingThickness={1,.5,2}}
local boundaryChoices={
    boundaryDistanceUnit={"yards","meters"},
    boundaryDistanceMode={"center","edge","both"},
    boundaryVisibility={"always","adaptive","warning","emergency"},
    boundaryPalette={"classic","accessible"},
    boundarySafeColor={"default","green","blue","teal","gold","orange","red","violet","white"},
    boundaryNearColor={"default","green","blue","teal","gold","orange","red","violet","white"},
    boundaryOutsideColor={"default","green","blue","teal","gold","orange","red","violet","white"},
}
local function BoundaryChoice(key,v)
    for _,choice in ipairs(boundaryChoices[key]) do if v==choice then return choice end end
end
local function BoundaryNumber(key,v)
    local a=boundaryNumbers[key]
    if type(v)~="number" or v~=v or math.abs(v)==math.huge then return a[1] end
    return math.max(a[2],math.min(a[3],math.floor(v*20+.5)/20))
end
local function IsMatchPreference(key)
    return key == "matchFont"
end

function Settings.GetDefault(key)
    if notificationSoundKeys[key] then return "notification:default" end
    local scoped=scopedCountdown[key]
    if scoped then
        if key=="showdownCountdownStyle" then return "showdown" end
        return Settings.GetDefault(scoped.base)
    end
    if key=="addonLanguage" or key=="handbookLanguage" then return "auto" end
    if fixedPreferences[key]~=nil then return fixedPreferences[key] end
    if boundaryNumbers[key] then return boundaryNumbers[key][1] end
    if boundaryChoices[key] then return boundaryChoices[key][1] end
    if key=="boundarySoundPack" then return "builtin:warning" end
    if resultSoundKeys[key] then return resultDefaults[resultSoundKeys[key]] end
    if resultChannelKeys[key] then return "SFX" end
    if key=="duelCountdownStyle" then return "impact" end
    if key=="duelCountdownSoundPack" then return "pack:Overwatch/Wrecking Ball" end
    if key=="duelCountdownAudioChannel" or key=="duelFightAudioChannel" or key=="interfaceSoundChannel" then return "SFX" end
    if key=="duelFightSoundPack" then return "fight:mortal_kombat" end
    if key=="duelCountdownFont" then return "default" end
    if key == "duelHUDScale" or key == "duelHUDOpacity" then return 1 end
    if key == "menuScale" then return 1 end
    if key == "spectatorCardScale" then return Settings.DEFAULT_SPECTATOR_SCALE end
    if key == "spectatorCardSpacing" or key == "spectatorScoreScale" then return 1 end
    if key == "fontChoice" then return "default" end
    if key == "fontScale" then return 1 end
    if key == "fontOutline" then return "default" end
    if accessDefaults[key] ~= nil then return accessDefaults[key] end
    -- Only optional font matching remains; colors always use Duel Hall.
    if key == "matchFont" then return EllesmereReady() end
    return boolDefaults[key]
end

function Settings.IsModified(key)
    if Settings.GetSoundFavorites then
        local favorites,random=Settings.GetSoundFavorites(key)
        if random or #favorites>0 then return true end
    end
    local default = Settings.GetDefault(key)
    return default ~= nil and Settings.Get(key) ~= default
end

function Settings.Reset(key)
    if Settings.ResetSoundFavorites then Settings.ResetSoundFavorites(key) end
    if IsMatchPreference(key) then
        -- Reset means AUTO: remove the override rather than saving whatever
        -- the third-party addon happens to report in this session.
        local db = ReadDB()
        if db and db[key] ~= nil then
            db[key] = nil
            if ns.Theme and ns.Theme.Refresh then ns.Theme.Refresh() end
        end
        return
    end
    local default = Settings.GetDefault(key)
    if default ~= nil then Settings.Set(key, default) end
end

function Settings.RegisterReloadRequired(key)
    if Settings.GetDefault(key) == nil then return end
    reloadRequired[key] = true
    loadValues[key] = Settings.Get(key)
end

function Settings.NeedsReload()
    for key in pairs(reloadRequired) do
        if Settings.Get(key) ~= loadValues[key] then return true end
    end
    return false
end

-- A malformed non-nil root is not permission to erase it. Preferences
-- remain usable in a session-only fallback until the original is restored.
local fallbackPreferences={}
local characterPreferencesLoaded=false
local characterHadPreferences=false
local characterFallback={}
local preferenceScopes={}
-- Explicit account exceptions; all registered gameplay/presentation
-- preferences are character-owned. Fixed runtime policy has no saved scope.
local accountKeys={addonLanguage=true,handbookLanguage=true,reduceMotion=true,
    diagnosticHistoryEnabled=true,showFeatureHints=true,
    patchNotesSeenId=true,discoverySeen=true,updateNoticeSnooze=true,
    shareDuelistProfile=true,uiTheme=true,matchColors=true}
for key in pairs(accountKeys)do preferenceScopes[key]="account" end
local function RegisterCharacter(keys)
    for key in pairs(keys)do if not preferenceScopes[key] then preferenceScopes[key]="character" end end
end
RegisterCharacter(boolDefaults);RegisterCharacter(boundaryNumbers);RegisterCharacter(boundaryChoices)
RegisterCharacter(accessDefaults);RegisterCharacter(notificationSoundKeys);RegisterCharacter(resultSoundKeys)
RegisterCharacter(resultChannelKeys);RegisterCharacter(scopedCountdown)
for key in ([[
    boundarySoundPack duelCountdownStyle duelCountdownSoundPack duelCountdownAudioChannel
    duelFightSoundPack duelFightAudioChannel interfaceSoundChannel duelCountdownFont
    duelHUDScale duelHUDOpacity menuScale spectatorCardScale spectatorCardSpacing spectatorScoreScale
    fontChoice fontScale fontOutline soundFavorites windowSize quickActionFavorites actionWheelRetail
    actionWheelForever warGamesArenaFavorites lastWorkspace effectColors showdownEffectColors rankedEffectColors
    widgetPosition visualLayouts duelHUDPosition diagnosticHistory diagnosticReports diagnosticBaselines
    playerTooltipMode handbookWelcome
]]):gmatch("%S+")do preferenceScopes[key]="character" end
for key in pairs(fixedPreferences)do preferenceScopes[key]="fixed" end
function Settings.GetPreferenceScope(key)return preferenceScopes[key] end
local function Account(create)
    local db=_G.DuelsReimaginedDB
    if type(db)=="table" then return db end
    if db~=nil then return fallbackPreferences end
    if create and characterPreferencesLoaded then db={};_G.DuelsReimaginedDB=db;return db end
    return fallbackPreferences
end
-- Migrate only known preferences, never records or historical support
-- reports. Detached bounded copies prevent aliases into account storage.
local function CopyPreference(value,depth,budget,seen)
    local t=type(value)
    if t=="boolean" then return value,true end
    if t=="number" then return value,value==value and math.abs(value)<math.huge end
    if t=="string" then return value,#value<=1024 and not value:find("%c") end
    if t~="table" or depth>=8 or seen[value] or getmetatable(value)~=nil then return nil,false end
    seen[value]=true
    local out={}
    for key,v in pairs(value)do
        budget.n=budget.n+1
        if budget.n>8192 or (type(key)~="string" and type(key)~="number") then return nil,false end
        local k,ok=CopyPreference(key,depth+1,budget,seen)
        if not ok then return nil,false end
        local clean,valid=CopyPreference(v,depth+1,budget,seen)
        if not valid then return nil,false end
        out[k]=clean
    end
    seen[value]=nil
    return out,true
end
local characterStatus="not_loaded"
local function Character()
    if not characterPreferencesLoaded then return characterFallback end
    local root=_G.DuelsReimaginedCharacterPreferences
    if type(root)=="table" and type(root.preferenceV1)=="table"
        and root.preferenceV1.version==1 and type(root.preferenceV1.values)=="table" then
        return root.preferenceV1.values
    end
    return characterFallback
end
local function PrepareCharacterPreferences()
    local root=_G.DuelsReimaginedCharacterPreferences
    characterHadPreferences=type(root)=="table"
    if root~=nil and type(root)~="table" then characterStatus="root_unreadable";return end
    if root and root.preferenceV1~=nil then
        local p=root.preferenceV1
        characterStatus=type(p)=="table" and p.version==1 and type(p.values)=="table" and "ready" or "schema_unreadable"
        return
    end
    local source=_G.DuelsReimaginedDB
    if source~=nil and type(source)~="table" then characterStatus="account_unreadable";return end
    source=source or {}
    local values={}
    for key,scope in pairs(preferenceScopes)do
        if scope=="character" and key~="diagnosticHistory" and key~="diagnosticReports" and key~="diagnosticBaselines"
            and key~="lastWorkspace" and key~="handbookWelcome" and source[key]~=nil then
            local value,ok=CopyPreference(source[key],0,{n=0},{})
            if ok then values[key]=value end
        end
    end
    -- Existing review, title, cosmetic and bookmark keys remain untouched.
    root=root or {}
    root.preferenceV1={version=1,values=values}
    _G.DuelsReimaginedCharacterPreferences=root
    characterStatus="migrated"
end
function Settings.GetPreferenceMigrationState()return characterStatus end
-- This private view is never saved or iterated. All existing getters,
-- normalizers, resetters and nested preference helpers use the same routing.
local view=setmetatable({},{
    __index=function(_,key)
        local scope=preferenceScopes[key]
        if scope=="character" then return Character()[key] end
        if scope=="account" then return Account(false)[key] end
    end,
    __newindex=function(_,key,value)
        local scope=preferenceScopes[key]
        if scope=="character" then Character()[key]=value
        elseif scope=="account" then Account(true)[key]=value
        elseif scope=="fixed" and value==nil then Account(false)[key]=nil end
    end,
})
ReadDB=function()return view end
local function WriteDB()return view end

-- Audio choices are character preferences, independent of competitive records.
-- Unknown keys and malformed entries are never propagated to playback.
local MAX_SOUND_FAVORITES=64
local function SoundFavoriteValidator(key)
    local base=scopedCountdown[key] and scopedCountdown[key].base or key
    if base=="duelCountdownSoundPack" then return ValidCountdownPack end
    if base=="duelFightSoundPack" then return ValidFightPack end
    local kind=resultSoundKeys[base]
    if kind then return function(value)return ValidResultSound(value,kind)end end
    if notificationSoundKeys[key] and notificationSoundKeys[key]~="warning" then return ValidNotificationPack end
end
local function SoundFavoriteEntry(key)
    local valid=SoundFavoriteValidator(key)
    local db=ReadDB()
    local store=db and db.soundFavorites
    local entry=type(store)=="table" and store[key]
    local list,seen={},{}
    if not valid or type(entry)~="table" then return list,false end
    if type(entry.keys)=="table" then
        for i=1,MAX_SOUND_FAVORITES do
            local value=entry.keys[i]
            if valid(value) and not seen[value] then
                list[#list+1]=value;seen[value]=true
            end
        end
    end
    return list,entry.random==true
end
function Settings.GetSoundFavorites(key)
    return SoundFavoriteEntry(key)
end
local function SaveSoundFavorites(key,list,random)
    if not SoundFavoriteValidator(key) then return false end
    local db=WriteDB()
    if type(db.soundFavorites)~="table" then db.soundFavorites={} end
    if #list==0 and not random then db.soundFavorites[key]=nil
    else db.soundFavorites[key]={keys=list,random=random==true} end
    return true
end
function Settings.ToggleSoundFavorite(key,value)
    local valid=SoundFavoriteValidator(key)
    if not valid or not valid(value) then return false end
    local list,random=SoundFavoriteEntry(key)
    for i,existing in ipairs(list)do
        if existing==value then table.remove(list,i);return SaveSoundFavorites(key,list,random) end
    end
    if #list>=MAX_SOUND_FAVORITES then return false end
    list[#list+1]=value
    return SaveSoundFavorites(key,list,random)
end
function Settings.SetSoundRandom(key,random)
    if not SoundFavoriteValidator(key) or type(random)~="boolean" then return false end
    local list=SoundFavoriteEntry(key)
    return SaveSoundFavorites(key,list,random)
end
function Settings.ResetSoundFavorites(key)
    if not SoundFavoriteValidator(key) then return end
    local db=ReadDB()
    if db and type(db.soundFavorites)=="table" then db.soundFavorites[key]=nil end
end
function Settings.GetNotificationSoundKey(kind)
    for key,value in pairs(notificationSoundKeys)do if value==kind then return key end end
end

-- Character-owned cosmetic choices are separate from competitive evidence.
-- No state is seeded before ADDON_LOADED; unknown selections are never equipped.

-- A single completed local probe report, separate from competitive records.
function Settings.GetCombatProbeReport()
    if not characterPreferencesLoaded then return nil end
    local db=_G.DuelsReimaginedCharacterPreferences
    local v=type(db)=="table" and db.combatProbeReport or nil
    if type(v)=="string" and #v>0 and #v<=16384 then return v end
end
function Settings.SaveCombatProbeReport(text)
    if not characterPreferencesLoaded or type(text)~="string" or #text==0 or #text>16384 then return false end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db~=nil and type(db)~="table" then return false end
    if not db then db={};_G.DuelsReimaginedCharacterPreferences=db end
    db.combatProbeReport=text
    return true
end
-- Character-local review storage. Recent entries rotate; saved entries never do.
local REVIEW_LIMIT=5
local REVIEW_FAVORITE_LIMIT=100
local function ReviewID(v)
    return type(v)=="number" and v>=1 and v<=2147483647 and v%1==0
end
local function ReviewNote(v)
    return type(v)=="string" and #v<=2000 and v or ""
end
local function HasLegacyReview(db)
    return db.academyRecorderTest~=nil or db.academyRecorderRevision~=nil
        or db.academyReviewNote~=nil or db.academyReviewArchive~=nil
end
local function ReviewHeader(store)
    if type(store)~="table" or store.version~=1 or type(store.recent)~="table"
        or type(store.saved)~="table" or not (store.nextID==0 or ReviewID(store.nextID)) then return false end
    local seen,n={},0
    for i,item in pairs(store.recent)do
        n=n+1
        if n>REVIEW_LIMIT or not ReviewID(i) or i>REVIEW_LIMIT or type(item)~="table"
            or not ReviewID(item.id) or item.id>store.nextID or seen[item.id]
            or type(item.record)~="table" then return false end
        seen[item.id]=true
    end
    for i=1,n do if not store.recent[i] then return false end end
    return true
end
-- Construct a detached migration and refuse ambiguous or incomplete inputs.
-- Never clear legacy notes/records when any source cannot be validated.
local function StageLegacyReviews(db)
    local legacy={}
    local function Add(record,note)
        if note~=nil and (type(note)~="string" or #note>2000) then return false end
        local ok,safe=pcall(ns.CombatRecorder.ValidateTestRecord,record)
        if not ok or not safe then return false end
        legacy[#legacy+1]={record=safe,note=note or ""}
        return true
    end
    local n=db.academyReviewNote
    if n~=nil and (type(n)~="table" or n.revision~=db.academyRecorderRevision
        or type(n.text)~="string" or #n.text>2000 or db.academyRecorderTest==nil) then return nil end
    if db.academyRecorderTest~=nil then
        if not Add(db.academyRecorderTest,n and n.text) then return nil end
    elseif db.academyRecorderRevision~=nil then return nil end
    local archive=db.academyReviewArchive
    if archive~=nil then
        if type(archive)~="table" then return nil end
        local count=0
        for i in pairs(archive)do
            count=count+1
            if count>8 or not ReviewID(i) or i>8 then return nil end
        end
        for i=1,count do
            local item=archive[i]
            if type(item)~="table" or not Add(item.record,item.note) then return nil end
        end
    end
    local store={version=1,nextID=#legacy,recent={},saved={}}
    for i,item in ipairs(legacy) do
        local id=#legacy-i+1
        if i<=REVIEW_LIMIT then store.recent[#store.recent+1]={id=id,record=item.record} end
        -- Preserve every legacy note, even beyond the recent rotation cap.
        if item.note~="" then store.saved[id]={record=item.record,note=item.note} end
    end
    if ReviewHeader(store) then return store end
end
local function ReviewStore(create)
    if not characterPreferencesLoaded or not ns.CombatRecorder then return nil end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db==nil and create then db={};_G.DuelsReimaginedCharacterPreferences=db end
    if type(db)~="table" then return nil end
    local store=db.academyReviews
    if store~=nil then
        if not ReviewHeader(store) then return nil end
        return store
    end
    if not create and not HasLegacyReview(db) then return nil end
    store=StageLegacyReviews(db)
    if not store then return nil end
    -- Publish the complete result before retiring only its migrated keys.
    db.academyReviews=store
    db.academyRecorderTest=nil;db.academyRecorderRevision=nil;db.academyReviewNote=nil;db.academyReviewArchive=nil
    return store
end
-- Check one saved entry at the access boundary as well as in diagnostics.
-- A damaged saved copy must not be silently replaced by its recent copy.
local function ValidSavedReview(store,id,item)
    return ReviewID(id) and id<=store.nextID and type(item)=="table"
        and type(item.record)=="table" and type(item.note)=="string" and #item.note<=2000
end
-- Scalar preference audit only. Account copies can be intentionally retained
-- by migration; report their count without treating them as corruption.
function Settings.GetDiagnosticPreferenceType(key)
    local scope=preferenceScopes[key]
    if scope~="account" and scope~="character" then return nil end
    local ok,default=pcall(Settings.GetDefault,key)
    if ok and (type(default)=="boolean" or type(default)=="number") then return type(default),scope end
end
function Settings.GetDiagnosticPreferenceAudit()
    local out={registered=0,scalar_checked=0,saved=0,missing_defaults=0,normalized=0,type_mismatch=0,unavailable=0,legacy_account_copies=0,modified=0,changed={}}
    if not characterPreferencesLoaded or characterStatus=="root_unreadable" or characterStatus=="schema_unreadable" or characterStatus=="account_unreadable" then out.unavailable=1;return out end
    local a,c=Account(false),Character()
    for key,scope in pairs(preferenceScopes)do
        if scope~="fixed" then
            out.registered=out.registered+1
            local ok,default=pcall(Settings.GetDefault,key)
            if not ok then out.unavailable=out.unavailable+1
            elseif type(default)=="boolean" or type(default)=="number" then
                out.scalar_checked=out.scalar_checked+1
                local good,current=pcall(Settings.Get,key)
                if good and current~=default then
                    local value=type(current)=="boolean" and tostring(current)
                        or type(current)=="number" and current==current and current>=0 and current<=1000 and tostring(math.floor(current*1000+.5))
                    if value then
                        out.modified=out.modified+1
                        out.changed[#out.changed+1]={key=key,scope=scope,value=value}
                    end
                end
                local raw=(scope=="account" and a or c)[key]
                if raw==nil then out.missing_defaults=out.missing_defaults+1
                else
                    out.saved=out.saved+1
                    if type(raw)~=type(default) or (type(raw)=="number" and (raw~=raw or math.abs(raw)==math.huge)) then
                        out.type_mismatch=out.type_mismatch+1
                    else
                        local good,current=pcall(Settings.Get,key)
                        if not good then out.unavailable=out.unavailable+1
                        elseif current~=raw then out.normalized=out.normalized+1 end
                    end
                end
                if scope=="character" and a[key]~=nil then out.legacy_account_copies=out.legacy_account_copies+1 end
            end
        end
    end
    table.sort(out.changed,function(a,b)return a.key<b.key end)
    return out
end
-- Explicit, read-only diagnostics. Do not trigger migration from a scan.
function Settings.GetStorageHealth()
    if not characterPreferencesLoaded then return "SKIP","Preferences not loaded." end
    local a,c=_G.DuelsReimaginedDB,_G.DuelsReimaginedCharacterPreferences
    if characterStatus=="schema_unreadable" then return "WARN","Character preference schema unreadable; original root preserved." end
    if characterStatus=="account_unreadable" then return "WARN","Account preferences unreadable; original root preserved. Changes are session-only." end
    if a~=nil and type(a)~="table" then
        return "WARN","Account preferences unreadable; original root preserved. Changes are session-only."
    end
    if c~=nil and type(c)~="table" then return "WARN","Character preferences unreadable; original root preserved." end
    if c then
        local store=c.academyReviews
        if store~=nil and not ReviewHeader(store) then return "WARN","Combat Review storage invalid; original archive preserved." end
        if HasLegacyReview(c) then
            if store~=nil then return "WARN","Both current and legacy review archives exist; legacy sources preserved." end
            if not ns.CombatRecorder then return "SKIP","Review validator not loaded." end
            if not StageLegacyReviews(c) then return "WARN","Legacy review migration blocked; original records and notes preserved." end
            return "SKIP","Legacy review migration pending; validation passed without writing."
        end
        if store then
            local count=0
            for id,item in pairs(store.saved)do
                count=count+1
                if count>2000 then return "SKIP","Saved review metadata exceeds scan coverage; archive preserved." end
                if not ValidSavedReview(store,id,item) then
                    return "WARN","Saved review metadata invalid; archive preserved."
                end
            end
        end
    end
    return "PASS","Account and character preference roots readable; review metadata and migration boundary checked. Not a complete record-content audit."
end
local function FindReview(store,id)
    if not store or not ReviewID(id) then return nil end
    local saved=store.saved[id]
    if saved~=nil then
        if not ValidSavedReview(store,id,saved) then return nil end
        return saved.record,saved.note,true,saved.favorite==true
    end
    for i=1,math.min(REVIEW_LIMIT,#store.recent) do
        local item=store.recent[i]
        if type(item)=="table" and item.id==id then return item.record,"",false end
    end
end
function Settings.GetAcademyReviewByID(id)
    local record,note,saved,favorite=FindReview(ReviewStore(false),id)
    local safe=ns.CombatRecorder and ns.CombatRecorder.ValidateTestRecord(record)
    if safe then return safe,id,note,saved,favorite==true end
end
-- Lightweight selector metadata: no full event-array copy during resize.
function Settings.GetAcademyReviewSummary(id)
    local record,_,saved,favorite=FindReview(ReviewStore(false),id)
    if type(record)~="table" or type(record.elapsed)~="number" or record.elapsed~=record.elapsed or record.elapsed<0 or record.elapsed>1800000 then return nil end
    local e=type(record.evidence)=="table" and record.evidence or {}
    local function Token(v)if type(v)=="string" and #v<=20 and v:match("^[A-Z]+$") then return v end end
    return {outcome=type(record.outcome)=="string" and record.outcome or "unknown",elapsed=record.elapsed,saved=saved==true,favorite=favorite==true,scope=record.scope=="LOCAL_TEST" and "LOCAL_TEST" or "LOCAL",
        client=(record.client=="retail" or record.client=="forever") and record.client or nil,
        opponentClass=Token(e.opponentClass),class=Token(e.class),spec=type(e.spec)=="number" and e.spec>0 and e.spec<=100000 and e.spec%1==0 and e.spec or nil}
end
function Settings.GetAcademyReviewIDs(saved)
    local out={};local store=ReviewStore(false)
    if not store then return out end
    if saved then
        for id,item in pairs(store.saved) do
            if ReviewID(id) and type(item)=="table" and type(item.record)=="table" then out[#out+1]=id end
        end
        table.sort(out,function(a,b)return a>b end)
    else
        for i=1,math.min(REVIEW_LIMIT,#store.recent) do
            local item=store.recent[i]
            if type(item)=="table" and ReviewID(item.id) then out[#out+1]=item.id end
        end
    end
    return out
end
-- Read-only join of the existing recent/saved archive against an exact
-- local history key. Duplicate IDs in the two collections count once;
-- conflicting distinct recordings fail closed rather than choose one.
function Settings.FindAcademyReviewForHistory(historyID,owner,client)
    if type(historyID)~="string" or type(owner)~="string" or (client~="retail" and client~="forever") then return nil end
    local store=ReviewStore(false)
    if not store then return nil end
    local found,seen
    seen={}
    local function Check(id)
        if seen[id] then return true end
        seen[id]=true
        local record=FindReview(store,id)
        if type(record)=="table" and record.scope=="LOCAL" and record.client==client
            and record.historyID==historyID and record.historyOwner==owner then
            local safe=ns.CombatRecorder.ValidateTestRecord(record)
            if safe and safe.historyID==historyID and safe.historyOwner==owner then
                if found and found~=id then return false end
                found=id
            end
        end
        return true
    end
    for _,id in ipairs(Settings.GetAcademyReviewIDs(true)) do if not Check(id) then return nil end end
    for _,id in ipairs(Settings.GetAcademyReviewIDs(false)) do if not Check(id) then return nil end end
    return found
end
function Settings.GetAcademyReview()
    local ids=Settings.GetAcademyReviewIDs(false)
    if ids[1] then return Settings.GetAcademyReviewByID(ids[1]) end
end
function Settings.GetAcademyRecorderTest()
    return Settings.GetAcademyReview()
end
function Settings.SaveAcademyRecorderTest(record)
    if not ns.CombatRecorder then return false end
    local safe=ns.CombatRecorder.ValidateTestRecord(record)
    if not safe then return false end
    local store=ReviewStore(true)
    if not store or store.nextID>=2147483647 then return false end
    store.nextID=store.nextID+1
    table.insert(store.recent,1,{id=store.nextID,record=safe})
    while #store.recent>REVIEW_LIMIT do table.remove(store.recent) end
    return true,store.nextID
end
-- A future verified collector may attach once to the exact original
-- recording. All existing copies are staged before any is changed.
-- Never create a deleted/rotated recording, change notes, or replace totals.
function Settings.AttachAcademyReviewMetrics(id,expected,metrics)
    local M=ns.CombatReviewMetrics
    if not M or not ReviewID(id) or not M.Validate(expected,metrics) then return false end
    local store=ReviewStore(false)
    if not store or not ns.CombatRecorder then return false end
    local staged={}
    local function Stage(item)
        if type(item)~="table" or type(item.record)~="table" or item.record.metrics~=nil then return false end
        local safe=ns.CombatRecorder.ValidateTestRecord(item.record)
        if not safe or not M.SameRecording(safe,expected) then return false end
        safe.metrics=M.Validate(safe,metrics)
        if not safe.metrics then return false end
        staged[#staged+1]={item=item,record=safe};return true
    end
    if store.saved[id]~=nil and (not ValidSavedReview(store,id,store.saved[id])
        or not Stage(store.saved[id])) then return false end
    local seen=false
    for _,item in ipairs(store.recent)do
        if type(item)=="table" and item.id==id then
            if seen or not Stage(item) then return false end
            seen=true
        end
    end
    if #staged==0 then return false end
    for _,v in ipairs(staged)do v.item.record=v.record end
    return true
end
-- Compatibility accessor for diagnostics; no separate comparison store.
function Settings.GetAcademyReviewArchive()
    local out={};local ids=Settings.GetAcademyReviewIDs(false)
    for i=2,#ids do
        local record,_,note=Settings.GetAcademyReviewByID(ids[i])
        if record then out[#out+1]={record=record,note=note} end
    end
    return out
end
function Settings.SaveAcademyReviewNote(expected,text)
    if type(text)~="string" or #text>2000 then return false end
    local store=ReviewStore(false)
    local record,_,saved=FindReview(store,expected)
    local safe=ns.CombatRecorder and ns.CombatRecorder.ValidateTestRecord(record)
    if not safe then return false end
    if text:find("%S") or saved then
        local old=store.saved[expected]
        local favorite=old and old.favorite==true
        -- Legacy saved entries (including cleared notes) retain protection.
        local noteSaved=not not (text:find("%S") or old and (old.noteSaved==true or old.favorite~=true))
        store.saved[expected]={record=safe,note=text,favorite=favorite or nil,noteSaved=noteSaved or nil}
    end
    return true
end
-- Bookmarking uses the existing archive, not a second SavedVariables store.
-- Limit only new explicit favorites; never evict a saved note or legacy entry.
function Settings.SetAcademyReviewFavorite(id,enabled)
    if type(enabled)~="boolean" then return false,"Invalid bookmark" end
    local store=ReviewStore(false)
    local record,note,saved,favorite=FindReview(store,id)
    local safe=ns.CombatRecorder and ns.CombatRecorder.ValidateTestRecord(record)
    if not safe or safe.scope~="LOCAL" then return false,"Recording unavailable" end
    if (favorite==true)==enabled then return true end
    local old=store.saved[id]
    if enabled then
        local count=0
        for _,item in pairs(store.saved) do if type(item)=="table" and item.favorite==true then count=count+1 end end
        if count>=REVIEW_FAVORITE_LIMIT then return false,"Favorite limit reached (100). Unbookmark a duel first." end
        store.saved[id]={record=safe,note=note or "",favorite=true,
            noteSaved=(saved or note and note:find("%S")) and true or nil}
        Settings.MarkDiscoverySeen("review-favorite-v1")
    elseif old and (old.noteSaved==true or (note and note:find("%S"))) then
        old.favorite=nil;old.noteSaved=true
    else
        store.saved[id]=nil
    end
    return true
end
function Settings.DeleteAcademySavedReview(id)
    local store=ReviewStore(false)
    if not store or not ReviewID(id) or store.saved[id]==nil then return false end
    store.saved[id]=nil
    return true
end
function Settings.GetCharacterTitle()
    local db=_G.DuelsReimaginedCharacterPreferences
    local id=type(db)=="table" and db.equippedTitle or nil
    if characterPreferencesLoaded and type(id)=="string" and ns.DuelistTitles and ns.DuelistTitles.IsKnown(id) then return id end
end
function Settings.SetCharacterTitle(id)
    if not characterPreferencesLoaded or (id~=nil and
        (type(id)~="string" or not ns.DuelistTitles or not ns.DuelistTitles.IsKnown(id))) then return false end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db~=nil and type(db)~="table" then return false end
    if id==nil and not db then return true end
    if not db then db={};_G.DuelsReimaginedCharacterPreferences=db end
    db.equippedTitle=id
    return true
end

-- Ordered cosmetic IDs, never achievement progress or a SavedVariables alias.
function Settings.GetCharacterShowcase()
    if not characterPreferencesLoaded then return nil,"Showcase preferences unavailable." end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db==nil then return {} end
    if type(db)~="table" or not ns.AchievementShowcase then return nil,"Showcase preferences unavailable." end
    if db.showcase==nil then return {} end
    local clean=ns.AchievementShowcase.Validate(db.showcase)
    if not clean then return nil,"Showcase preferences unavailable." end
    return clean
end
function Settings.SetCharacterShowcase(ids)
    if not characterPreferencesLoaded or not ns.AchievementShowcase then return false end
    local clean=ns.AchievementShowcase.Validate(ids)
    if not clean then return false end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db~=nil and type(db)~="table" then return false end
    if not db and #clean==0 then return true end
    if not db then db={};_G.DuelsReimaginedCharacterPreferences=db end
    db.showcase=#clean>0 and clean or nil
    if ns.InspectCompanion then ns.InspectCompanion.InvalidateLocal() end
    return true
end

-- Character-owned objective references only; progress is never persisted here.
function Settings.GetObjectiveBookmarks()
    if not characterPreferencesLoaded or not ns.Objectives then return nil end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db==nil then return {} end
    if type(db)~="table" then return nil end
    if db.objectiveBookmarks==nil then return {} end
    return ns.Objectives.Validate(db.objectiveBookmarks)
end
function Settings.SetObjectiveBookmarks(value)
    if not characterPreferencesLoaded or not ns.Objectives then return false end
    local clean=ns.Objectives.Validate(value)
    if not clean then return false end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db~=nil and type(db)~="table" then return false end
    if db and db.objectiveBookmarks~=nil and not ns.Objectives.Validate(db.objectiveBookmarks) then return false end
    if not db and #clean==0 then return true end
    if not db then db={};_G.DuelsReimaginedCharacterPreferences=db end
    db.objectiveBookmarks=#clean>0 and clean or nil
    return true
end

-- Collection choices share the character cosmetic preferences owner.
local collectionKeys={background="profileBackground",border="profileBorder",effect="profileEffect"}
function Settings.GetCharacterCosmetic(kind)
    local key=collectionKeys[kind]
    if not characterPreferencesLoaded or not key or not ns.DuelistCollections then return nil,false end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db==nil then return nil,true end
    if type(db)~="table" then return nil,false end
    local id=db[key]
    -- An old class/spec choice is retired, not corrupt storage. Leave it on disk
    -- until the player explicitly equips or removes a background.
    if ns.DuelistCollections.IsRetired(kind,id) then return nil,true end
    if id~=nil and not ns.DuelistCollections.IsKnown(kind,id) then return nil,false end
    return id,true
end
function Settings.SetCharacterCosmetic(kind,id)
    local key=collectionKeys[kind]
    if not characterPreferencesLoaded or not key or not ns.DuelistCollections or
        (id~=nil and not ns.DuelistCollections.IsKnown(kind,id)) then return false end
    local db=_G.DuelsReimaginedCharacterPreferences
    if db~=nil and type(db)~="table" then return false end
    if not db and id==nil then return true end
    if not db then db={};_G.DuelsReimaginedCharacterPreferences=db end
    db[key]=id;return true
end

-- Patch Notes is account-wide presentation state, not a real addon version.
-- The stable content ID is stored alongside other preferences, by this owner.
-- One bounded account-wide acknowledgement. Preview never calls this.
function Settings.IsUpdateSnoozed(version,now)
    local db=ReadDB();local v=db and db.updateNoticeSnooze
    return type(version)=="string" and type(now)=="number" and type(v)=="table"
        and v.version==version and type(v.untilTime)=="number"
        and v.untilTime>now and v.untilTime<=now+86400
end
function Settings.SnoozeUpdate(version,now)
    if type(version)~="string" or #version>24 or not version:match("^%d+%.%d+%.%d+$")
        or type(now)~="number" or now~=now or now<=0 or now>=math.huge then return end
    WriteDB().updateNoticeSnooze={version=version,untilTime=now+86400}
end
function Settings.GetPatchNotesSeenId()
    local db = ReadDB()
    local id = db and db.patchNotesSeenId
    return type(id) == "string" and #id <= 128 and id or nil
end

-- Feature discovery acknowledgements are account-wide and owned by this
-- storage module. Only actual, installed controls may use these stable IDs.
local discoveries = {
    ["navigation-back-v1"] = true, ["widget-preview-v1"] = true,
    ["combat-review-first-v1"] = true, ["review-favorite-v1"] = true,
    ["career-first-v1"] = true, ["achievement-showcase-v1"] = true,
    ["profile-collection-v1"] = true,
    ["review-comparison-v1"] = true, ["history-sessions-v1"] = true,
    ["profile-rivalries-v1"] = true, ["profile-challenges-v1"] = true,
    ["history-showdowns-v1"] = true,
}
function Settings.HasSeenDiscovery(id)
    if not discoveries[id] then return true end
    local db = ReadDB()
    return type(db and db.discoverySeen) == "table" and db.discoverySeen[id] == true or false
end
function Settings.MarkDiscoverySeen(id)
    if not discoveries[id] then return false end
    local db = WriteDB()
    if type(db.discoverySeen) ~= "table" then db.discoverySeen = {} end
    if db.discoverySeen[id] then return false end
    db.discoverySeen[id] = true
    if ns.Feedback then ns.Feedback.RefreshDiscovery() end
    return true
end

function Settings.MarkPatchNotesSeen(id)
    if type(id) ~= "string" or #id < 1 or #id > 128 then return end
    local db = WriteDB()
    if db.patchNotesSeenId == id then return end
    db.patchNotesSeenId = id
    if ns.PatchNotes and ns.PatchNotes.RefreshReminder then
        ns.PatchNotes.RefreshReminder()
    end
end

function Settings.NormalizeScale(value)
    if type(value) ~= "number" or value ~= value then return 1 end
    local step = Settings.SCALE_STEP
    return math.max(Settings.MIN_SCALE, math.min(Settings.MAX_SCALE,
        math.floor(value / step + 0.5) * step))
end

function Settings.NormalizeFontScale(value)
    if type(value) ~= "number" or value ~= value then return 1 end
    local step = Settings.FONT_SCALE_STEP
    return math.max(Settings.MIN_FONT_SCALE, math.min(Settings.MAX_FONT_SCALE,
        math.floor(value / step + 0.5) * step))
end

-- Separate, optional character window dimensions. A missing entry
-- requests the existing screen-fitted default. Never return the database table.
local function CleanWindowSize(size)
    if type(size) ~= "table" then return nil end
    local w, h = size.width, size.height
    if type(w) ~= "number" or type(h) ~= "number" or w ~= w or h ~= h or
        w < 600 or h < 450 or w > 6000 or h > 6000 then return nil end
    return math.floor(w + 0.5), math.floor(h + 0.5)
end

function Settings.GetWindowSize()
    local db = ReadDB()
    return CleanWindowSize(db and db.windowSize)
end

function Settings.HasWindowSize()
    return Settings.GetWindowSize() ~= nil
end

function Settings.SetWindowSize(w, h)
    local db = WriteDB()
    local nw, nh = CleanWindowSize({ width = w, height = h })
    local ow, oh = CleanWindowSize(db.windowSize)
    if nw == ow and nh == oh then return end
    db.windowSize = nw and { width = nw, height = nh } or nil
    if ns.Footer and ns.Footer.Refresh then ns.Footer.Refresh() end
end

-- Only the most recent real page and its scroll offset persist. Navigation
-- validates these stable page keys before ever displaying a saved destination.
-- Missing/older SavedVariables are safely treated as the Hall default.
local function WorkspaceKey(value)
    return type(value) == "string" and #value > 0 and #value <= 64
        and value:match("^[%w%-]+$") ~= nil
end
local function WorkspaceScroll(value)
    if type(value) ~= "number" or value ~= value or
        value == math.huge or value == -math.huge then return 0 end
    return math.floor(math.max(0, math.min(60000, value)) + 0.5)
end
-- Arena favorites are the only persistent part of the visual War Games
-- chooser. Settings remains the one storage owner, not the transient picker.
local function CleanArenaFavorites(source)
    local out, seen = {}, {}
    if type(source) ~= "table" then return out end
    for i=1,math.min(#source,32) do
        local name=source[i]
        if type(name)=="string" and #name>=3 and #name<=96 and
            not name:find("[%c]") and not seen[name] then
            out[#out+1]=name
            seen[name]=true
        end
    end
    return out
end
-- Character UI preferences only; never save context, activity or navigation callbacks.
function Settings.GetQuickActionFavorites()
    local db=ReadDB()
    local raw=db and db.quickActionFavorites
    local result,seen={},{}
    if type(raw)=="table" then
        for i=1,3 do
            local key=raw[i]
            if ns.QuickActions and ns.QuickActions.IsShortcut(key) and not seen[key] then
                result[#result+1]=key;seen[key]=true
            end
        end
    end
    return result
end
function Settings.SetQuickActionFavorites(value)
    if type(value)~="table" or not ns.QuickActions then return false end
    local result,seen={},{}
    for i,key in pairs(value) do
        if type(i)~="number" or i%1~=0 or i<1 or i>3 or
            not ns.QuickActions.IsShortcut(key) or seen[key] then return false end
        result[i]=key;seen[key]=true
    end
    local n=0;for _ in pairs(result)do n=n+1 end
    for i=1,n do if not result[i] then return false end end
    local raw=_G.DuelsReimaginedCharacterPreferences
    if not characterPreferencesLoaded or raw~=nil and type(raw)~="table" then return false end
    WriteDB().quickActionFavorites=n>0 and result or nil
    return true
end
-- The wheel layout is a character UI preference scoped to the current
-- client. Never overwrite the other client's slots or competitive records.
local function WheelLayoutKey()
    if ns.Client.IsRetail() then return "actionWheelRetail" end
    if ns.Client.IsForever() then return "actionWheelForever" end
end
function Settings.GetActionWheelLayout()
    local W,key=ns.ActionWheel,WheelLayoutKey()
    if not W then return nil end
    local db=ReadDB()
    local value=key and db and db[key]
    return W.ValidateLayout(value,ns.Client.IsRetail()) or W.DefaultLayout()
end
function Settings.SetActionWheelLayout(value)
    local W,key=ns.ActionWheel,WheelLayoutKey()
    if not characterPreferencesLoaded or not W or not key then return false end
    local clean=W.ValidateLayout(value,ns.Client.IsRetail())
    if not clean then return false end
    local raw=_G.DuelsReimaginedCharacterPreferences
    if raw~=nil and type(raw)~="table" then return false end
    local db=WriteDB()
    if W.IsDefaultLayout(clean) then db[key]=nil else db[key]=clean end
    return true
end
function Settings.GetWarGamesArenaFavorites()
    local db=ReadDB()
    return CleanArenaFavorites(db and db.warGamesArenaFavorites)
end
function Settings.IsWarGamesArenaFavorite(name)
    if type(name)~="string" then return false end
    for _,item in ipairs(Settings.GetWarGamesArenaFavorites()) do
        if item==name then return true end
    end
    return false
end
function Settings.ToggleWarGamesArenaFavorite(name)
    if type(name)~="string" or #name<3 or #name>96 or
        name:find("[%c]") then return false end
    local list=Settings.GetWarGamesArenaFavorites()
    local nextList={}
    local removed=false
    for _,item in ipairs(list) do
        if item==name then removed=true
        else nextList[#nextList+1]=item end
    end
    if not removed then
        if #nextList>=32 then return false end
        nextList[#nextList+1]=name
    end
    WriteDB().warGamesArenaFavorites=nextList
    return true,not removed
end

-- Automatic local support history. Fixed numeric counters only; no
-- identities, raw errors, timestamps within a day, peer packets or duel IDs.
-- Seven UTC day slots, two clients, one build/version per client.
do
    local schema={
        {"duel_observed","Finalized duels with observed result"},
        {"duel_unobserved","Finalized duels without observed result"},
        {"duel_conflict","Conflicting duel result observations"},
        {"discovery_attempt","Opponent checks attempted"},
        {"discovery_compatible","Compatible replies"},
        {"discovery_incompatible","Incompatible replies"},
        {"discovery_no_reply","Opponent checks without reply"},
        {"discovery_send_refused","Opponent check sends refused"},
        {"protected_action","Blocked or forbidden addon actions"},
        {"lua_warning","Addon Lua warnings"},
        {"native_error","Captured addon Lua errors"},
        {"external_error","Imported addon errors"},
        {"duel_listener","Duel event listener errors"},
        {"competitive_incident","Competitive lifecycle incidents"},
        {"showdown_incident","Showdown history incidents"},
        {"scan_incident","Health check incidents"},
        {"other_incident","Other addon incident observations"},
        {"scan_complete","Completed health scans"},
        {"scan_issues","Health scans with warnings or failures"},
        {"rank_candidate","Ranked candidate accepted"},
        {"rank_agreement_timeout","Ranked agreement deadline expired"},
        {"rank_missing_evidence","Ranked settlement prerequisites missing"},
        {"rank_epoch_mismatch","Ranked evidence outside season"},
        {"rank_observation_refused","Ranked observation refused"},
        {"rank_saved","Ranked peer evidence saved"},
        {"rank_store_failed","Ranked peer evidence save failed"},
        {"tournament_sync_complete","Tournament snapshot accepted"},
        {"tournament_sync_timeout","Tournament snapshot request expired"},
        {"tournament_sync_rejected","Tournament inconsistent progress rejected"},
        {"tournament_send_refused","Tournament snapshot send refused"},
        {"showdown_archive_saved","Showdown archive saved"},
        {"showdown_archive_failed","Showdown archive save failed"},
        {"profile_request","Profile request attempted"},
        {"profile_refused","Profile request send refused"},
        {"profile_reply","Profile reply accepted"},
        {"profile_no_reply","Profile request expired"},
        {"review_submitted","Review packets submitted (receipt not confirmed)"},
        {"review_received","Review peer recording accepted"},
        {"review_interrupted","Review transfer interrupted"},
        {"review_refused","Review transfer send refused"},
        {"review_conflict","Review conflicting header rejected"},
        {"recorder_saved","Combat Review local save completed"},
        {"recorder_save_failed","Combat Review local save failed"},
        {"recorder_incomplete","Combat Review recording not completed"},
    }
    local keys,labels={},{}
    for i,v in ipairs(schema)do keys[v[1]]=true;labels[v[2]]=i end
    -- Older saved support exports remain valid.
    labels["Manually captured addon Lua errors"]=labels["Captured addon Lua errors"]
    local DAYS,CAP=7,99999
    local header="Automatic diagnostic history (7 UTC days): "
    local traceHeader="Recent technical sequences: "
    local traceKinds={"duel_issue","duel_end","peer","error","scan","incident"}
    local traceLimits={duel_issue=6,duel_end=4,peer=8,error=6,scan=4,incident=8}
    local duelReasons={["challenge_expired"]=true,["request_not_confirmed"]=true,["conflicting_result"]=true,["matching_result_and_finish"]=true,["death_duel_excluded"]=true,["challenge_closed_without_countdown"]=true,["challenge_cancelled"]=true,["request_refused"]=true,["world_transition"]=true,["request_participant_dead"]=true,["request_dismissed"]=true,["result_not_observed"]=true,["finish_not_observed"]=true,["outgoing_request_observed"]=true,["native_outgoing_attempt"]=true,["outgoing_attempt"]=true,["incoming_request"]=true,["countdown_observed"]=true,["result_waiting_for_finish"]=true,["finish_waiting_for_result"]=true}
    local terminalReasons={["challenge_expired"]=true,["request_not_confirmed"]=true,["conflicting_result"]=true,["matching_result_and_finish"]=true,["death_duel_excluded"]=true,["challenge_closed_without_countdown"]=true,["challenge_cancelled"]=true,["request_refused"]=true,["world_transition"]=true,["request_participant_dead"]=true,["request_dismissed"]=true,["result_not_observed"]=true,["finish_not_observed"]=true}
    local issueReasons={["request_not_confirmed"]=true,["conflicting_result"]=true,["result_not_observed"]=true,["finish_not_observed"]=true}
    local peerCodes={["rank_candidate"]=true,["rank_agreement_timeout"]=true,["rank_missing_evidence"]=true,["rank_epoch_mismatch"]=true,["rank_observation_refused"]=true,["rank_saved"]=true,["rank_store_failed"]=true,["tournament_sync_complete"]=true,["tournament_sync_timeout"]=true,["tournament_sync_rejected"]=true,["tournament_send_refused"]=true,["showdown_archive_saved"]=true,["showdown_archive_failed"]=true,["profile_request"]=true,["profile_refused"]=true,["profile_reply"]=true,["profile_no_reply"]=true,["review_submitted"]=true,["review_received"]=true,["review_interrupted"]=true,["review_refused"]=true,["review_conflict"]=true,["recorder_saved"]=true,["recorder_save_failed"]=true,["recorder_incomplete"]=true}
    local sourceFiles={["Core/AbilityKnowledge"]=true,["Core/AchievementShowcase"]=true,["Core/Achievements"]=true,["Core/AudioPlayback"]=true,["Core/BurstReview"]=true,["Core/CareerMilestones"]=true,["Core/Challenges"]=true,["Core/ClassMatchups"]=true,["Core/Client"]=true,["Core/CombatRecorder"]=true,["Core/CombatReviewAnalysis"]=true,["Core/CombatReviewMetrics"]=true,["Core/Commands"]=true,["Core/Communication"]=true,["Core/CommunitySharing"]=true,["Core/CompetitiveIntegrity"]=true,["Core/CompetitiveLifecycle"]=true,["Core/CompetitiveManifest"]=true,["Core/CompetitiveRules"]=true,["Core/CompetitiveScope"]=true,["Core/CompetitiveStorage"]=true,["Core/CountdownAudio"]=true,["Core/DiagnosticAudit"]=true,["Core/DiagnosticTriage"]=true,["Core/Diagnostics"]=true,["Core/DualReview"]=true,["Core/DuelBoundary"]=true,["Core/DuelDetection"]=true,["Core/DuelPreparation"]=true,["Core/DuelReadiness"]=true,["Core/DuelistCollections"]=true,["Core/DuelistTitles"]=true,["Core/EventAudit"]=true,["Core/FeatureCapabilities"]=true,["Core/Group"]=true,["Core/HistoryRecap"]=true,["Core/InterfaceAudio"]=true,["Core/LeaderboardSync"]=true,["Core/LoadoutEvolution"]=true,["Core/Localization"]=true,["Core/MatchLedger"]=true,["Core/Objectives"]=true,["Core/OpponentDiscovery"]=true,["Core/PeerAgreement"]=true,["Core/PerformanceInspector"]=true,["Core/PersonalHistory"]=true,["Core/PersonalRecords"]=true,["Core/PreparationRules"]=true,["Core/Presence"]=true,["Core/PublicProfile"]=true,["Core/RatingEngine"]=true,["Core/ResultConfirmation"]=true,["Core/Rivalries"]=true,["Core/RuntimeSafety"]=true,["Core/SeasonRules"]=true,["Core/Settings"]=true,["Core/Showdown"]=true,["Core/ShowdownSession"]=true,["Core/SoundPacks"]=true,["Core/SyncProtocol"]=true,["Core/TournamentBracket"]=true,["Core/TournamentGameplay"]=true,["Core/TournamentLobby"]=true,["Core/TournamentRecovery"]=true,["Core/TournamentRegistration"]=true,["Core/TournamentSession"]=true,["Core/TournamentState"]=true,["Core/UpdateNotices"]=true,["Core/WarGames"]=true,["UI/AccessIcons"]=true,["UI/AchievementShowcaseUI"]=true,["UI/AchievementUI"]=true,["UI/AddonStatus"]=true,["UI/BlizzardSettings"]=true,["UI/BracketView"]=true,["UI/BurstReviewUI"]=true,["UI/CareerMilestonesUI"]=true,["UI/ChallengesUI"]=true,["UI/Chrome"]=true,["UI/ClassMatchupsUI"]=true,["UI/CombatComparisonUI"]=true,["UI/CombatMetricsUI"]=true,["UI/CombatReviewDashboard"]=true,["UI/CombatReviewPage"]=true,["UI/CombatReviewUI"]=true,["UI/Community"]=true,["UI/CommunitySharing"]=true,["UI/CompetitivePreview"]=true,["UI/CompetitiveUI"]=true,["UI/CompetitorCards"]=true,["UI/Controller"]=true,["UI/Diagnostics"]=true,["UI/DuelBoundaryUI"]=true,["UI/DuelCountdown"]=true,["UI/DuelHUD"]=true,["UI/DuelResult"]=true,["UI/DuelistCollectionsUI"]=true,["UI/DuelistTitleUI"]=true,["UI/EditMode"]=true,["UI/EffectColorUI"]=true,["UI/Feedback"]=true,["UI/Fonts"]=true,["UI/Footer"]=true,["UI/GameMenu"]=true,["UI/Handbook"]=true,["UI/HandbookContent"]=true,["UI/Header"]=true,["UI/HistoryRecapUI"]=true,["UI/HistoryScroll"]=true,["UI/InspectCompanion"]=true,["UI/InfoPanel"]=true,["UI/LayoutRecovery"]=true,["UI/LivingSurfaces"]=true,["UI/LoadoutEvolution"]=true,["UI/Motion"]=true,["UI/Narrative"]=true,["UI/Navigation"]=true,["UI/NotificationContent"]=true,["UI/Notifications"]=true,["UI/ObjectiveUI"]=true,["UI/Options"]=true,["UI/OptionsPreview"]=true,["UI/PatchNotes"]=true,["UI/PatchNotesData"]=true,["UI/PersonalRecordsUI"]=true,["UI/PlayerDuelTooltip"]=true,["UI/PlayerShowcase"]=true,["UI/PreparationUI"]=true,["UI/ProfileMenu"]=true,["UI/QuickActions"]=true,["UI/RefreshQueue"]=true,["UI/RivalriesUI"]=true,["UI/Search"]=true,["UI/ShowdownUI"]=true,["UI/SpectatorBroadcast"]=true,["UI/SpectatorIntro"]=true,["UI/SpectatorPreview"]=true,["UI/Style"]=true,["UI/Theme"]=true,["UI/Tooltips"]=true,["UI/TournamentBrowse"]=true,["UI/TournamentChampions"]=true,["UI/TournamentHUD"]=true,["UI/TournamentHost"]=true,["UI/TournamentJourney"]=true,["UI/TournamentLobby"]=true,["UI/TournamentMeetingMap"]=true,["UI/TournamentOrganizer"]=true,["UI/TournamentOverview"]=true,["UI/TournamentPlayer"]=true,["UI/TournamentUI"]=true,["UI/VersusClash"]=true,["UI/WarGames"]=true,["UI/WarGamesArenaPicker"]=true,["UI/Widgets"]=true,["UI/Window"]=true}
    local function Plain(v)
        if type(issecretvalue)=="function" then
            local ok,secret=pcall(issecretvalue,v)
            if not ok or secret then return nil end
        end
        return v
    end
    local function ValidInt(v,lo,hi)
        v=Plain(v)
        return type(v)=="number" and v==v and v>=lo and v<=hi and v%1==0
    end
    -- One schema validates persistence and export; no free-text traces.
    local function ValidTrace(kind,value)
        kind,value=Plain(kind),Plain(value)
        if type(kind)~="string" or not traceLimits[kind] or type(value)~="string" or #value==0 or #value>600 then return false end
        if kind=="peer" then return peerCodes[value]==true end
        if kind=="incident" then
            local E=ns.DeveloperEvidence
            return E and E.ValidateIncidentTrace and E.ValidateIncidentTrace(value)==true or false
        end
        if kind=="error" then
            local category,source,line=value:match("^([%a_]+)@([%w_/%-]+):(%d+)$")
            return (category=="native_error" or category=="external_error" or category=="lua_warning")
                and sourceFiles[source]==true and #line<=5 and ValidInt(tonumber(line),1,99999) or false
        end
        if kind=="scan" then
            local state,work,peak=value:match("^(%u+)@(%d+):(%d+)$")
            return (state=="PASS" or state=="WARN" or state=="FAIL") and #work<=7 and #peak<=7
                and ValidInt(tonumber(work),0,1000000) and ValidInt(tonumber(peak),0,tonumber(work)) or false
        end
        local parts,lastTime,lastReason={},-1,nil
        for part in value:gmatch("[^,]+")do
            local reason,elapsed=part:match("^([%a_]+)@([%d?]+)$")
            if not duelReasons[reason] or #parts>=12 then return false end
            if elapsed~="?" then
                local n=tonumber(elapsed)
                if #elapsed>4 or not ValidInt(n,0,3600) or n<lastTime then return false end
                lastTime=n
            end
            parts[#parts+1]=part;lastReason=reason
        end
        return #parts>0 and table.concat(parts,",")==value and terminalReasons[lastReason]==true
            and ((kind=="duel_issue")== (issueReasons[lastReason]==true))
    end
    function Settings.DiagnosticDuelReason(reason)
        reason=Plain(reason)
        if type(reason)~="string" or not duelReasons[reason] then return false end
        return true,terminalReasons[reason]==true,issueReasons[reason]==true
    end
    local function Day()
        if type(GetServerTime)~="function" then return nil end
        local ok,v=pcall(GetServerTime)
        if ok and ValidInt(v,1,4102444800) then return math.floor(v/86400) end
    end
    local function Version(v)
        v=Plain(v)
        return type(v)=="string" and #v<=32 and v:match("^v?%d[%d%.]*$") and v or "unavailable"
    end
    local function Build(v)
        v=Plain(v)
        if ValidInt(v,1,999999999) then return tostring(v) end
        return type(v)=="string" and #v<=9 and v:match("^%d+$") and v or "unavailable"
    end
    local function Manifest(v)
        v=Plain(v)
        return type(v)=="string" and #v==64 and v:match("^[0-9a-f]+$") and v or "unavailable"
    end
    local function Context()
        if not characterPreferencesLoaded or Settings.Get("diagnosticHistoryEnabled")~=true then return nil,"disabled" end
        local day=Day()
        local client=ns.Client and ns.Client.Kind and ns.Client.Kind()
        if not day or (client~="retail" and client~="forever") then return nil,"unavailable" end
        local build="unavailable"
        if type(GetBuildInfo)=="function" then
            local ok,_,v=pcall(GetBuildInfo)
            if ok then build=Build(v) end
        end
        local version="unavailable"
        local getter=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
        if type(getter)=="function" then
            local ok,v=pcall(getter,addonName,"Version")
            if ok then version=Version(v) end
        end
        local manifest=Manifest(ns.CompetitiveManifest and ns.CompetitiveManifest.fingerprint)
        if build=="unavailable" then return nil,"unavailable" end
        return {day=day,client=client,build=build,version=version,manifest=manifest}
    end
    local function CleanClient(v,day)
        v=Plain(v)
        if type(v)~="table" or type(Plain(v.days))~="table" then return nil end
        local out={build=Build(v.build),version=Version(v.version),manifest=Manifest(v.manifest),days={},traces={}}
        if out.build=="unavailable" then return nil end
        for i=1,DAYS do
            local bucket=Plain(v.days[i])
            if type(bucket)=="table" and ValidInt(bucket.day,day-DAYS+1,day)
                and bucket.day%DAYS+1==i and type(Plain(bucket.counts))=="table" then
                local counts={}
                for _,spec in ipairs(schema)do
                    local k=spec[1];local n=Plain(bucket.counts[k])
                    if ValidInt(n,1,CAP) then counts[k]=n end
                end
                if next(counts) then out.days[i]={day=bucket.day,counts=counts} end
            end
        end
        local traces=Plain(v.traces)
        if type(traces)=="table" then
            for _,kind in ipairs(traceKinds)do
                local list=Plain(traces[kind])
                if type(list)=="table" then
                    local clean={}
                    for i=1,traceLimits[kind] do
                        local row=Plain(list[i])
                        if type(row)=="table" and ValidInt(row.day,day-DAYS+1,day) and ValidTrace(kind,row.value) then
                            clean[#clean+1]={day=row.day,value=row.value}
                        end
                    end
                    if #clean>0 then out.traces[kind]=clean end
                end
            end
        end
        return out
    end
    local function CleanRoot(day)
        local db=ReadDB()
        local root=db and Plain(db.diagnosticHistory)
        local out={}
        if type(root)=="table" then
            for _,client in ipairs({"forever","retail"})do
                out[client]=CleanClient(root[client],day)
            end
        end
        return out
    end
    local function Same(v,c)
        return v and v.build==c.build and v.version==c.version and v.manifest==c.manifest
    end
    function Settings.ClearDiagnosticHistory()
        if not characterPreferencesLoaded then return false end
        Account(false).diagnosticHistory=nil -- retire legacy shared history on opt-out/clear
        local db=ReadDB()
        if db then db.diagnosticHistory=nil end
        return true
    end
    function Settings.PruneDiagnosticHistory()
        if not characterPreferencesLoaded then return end
        if Settings.Get("diagnosticHistoryEnabled")~=true then Settings.ClearDiagnosticHistory();return end
        local day=Day();local db=ReadDB()
        if day and db and db.diagnosticHistory~=nil then db.diagnosticHistory=CleanRoot(day) end
    end
    local function Record(key,kind,value)
        if key~=nil and (type(key)~="string" or not keys[key]) then return false end
        if kind~=nil and not ValidTrace(kind,value) then return false end
        if key==nil and kind==nil then return false end
        local c=Context()
        if not c then return false end
        local root=CleanRoot(c.day)
        local v=root[c.client]
        if not Same(v,c) then v={build=c.build,version=c.version,manifest=c.manifest,days={},traces={}};root[c.client]=v end
        if key then
            local i=c.day%DAYS+1
            local bucket=v.days[i]
            if not bucket or bucket.day~=c.day then bucket={day=c.day,counts={}};v.days[i]=bucket end
            bucket.counts[key]=math.min(CAP,(bucket.counts[key] or 0)+1)
        end
        if kind then
            local list=v.traces[kind] or {};v.traces[kind]=list
            if kind=="error" or kind=="incident" then
                for i=#list,1,-1 do if list[i].value==value then table.remove(list,i) end end
            end
            list[#list+1]={day=c.day,value=value}
            while #list>traceLimits[kind] do table.remove(list,1) end
        end
        WriteDB().diagnosticHistory=root
        return true
    end
    function Settings.RecordDiagnosticEvidence(key)
        return Record(Plain(key),nil,nil)
    end
    function Settings.RecordDiagnosticTrace(kind,value)
        kind,value=Plain(kind),Plain(value)
        if not ValidTrace(kind,value) then return false end
        return Record(kind=="peer" and value or nil,kind,value)
    end
    function Settings.GetDiagnosticHistory()
        local c,why=Context()
        if not c then return {state=why,rows={},traces={},total=0} end
        local root=CleanRoot(c.day)
        local v=root[c.client]
        local out={state="empty",client=c.client,version=c.version,build=c.build,manifest=c.manifest,rows={},traces={},total=0}
        if not Same(v,c) then return out end
        for _,spec in ipairs(schema)do
            local sum=0
            for i=1,DAYS do
                local bucket=v.days[i]
                if bucket then sum=sum+(bucket.counts[spec[1]] or 0) end
            end
            if sum>0 then
                out.rows[#out.rows+1]={key=spec[1],label=spec[2],count=sum}
                out.total=out.total+sum
            end
        end
        for _,kind in ipairs(traceKinds)do
            for _,row in ipairs(v.traces[kind] or {})do
                out.traces[#out.traces+1]={kind=kind,value=row.value}
            end
        end
        if out.total>0 or #out.traces>0 then out.state="ready" end
        return out
    end
    -- Share projection and parser use the same schema as persistence.
    function Settings.DiagnosticHistoryShareLines(client,version,build,manifest)
        local h=Settings.GetDiagnosticHistory()
        local state=h.state
        if state=="ready" or state=="empty" then
            if h.client~=client or h.version~=version or h.build~=build or h.manifest~=manifest then state="unavailable" end
        end
        local lines={header..state}
        if state=="ready" then
            for _,row in ipairs(h.rows)do
                lines[#lines+1]=row.label..": "..row.count
            end
        end
        local traces=state=="ready" and h.traces or {}
        lines[#lines+1]=traceHeader..#traces
        for _,row in ipairs(traces)do lines[#lines+1]="Sequence | "..row.kind.." | "..row.value end
        return lines
    end
    function Settings.ValidateDiagnosticHistoryShare(lines,start,requireSequences,allowIncidents)
        local line=lines[start]
        if type(line)~="string" or line:sub(1,#header)~=header then return false end
        local state=line:sub(#header+1)
        if state~="ready" and state~="disabled" and state~="empty" and state~="unavailable" then return false end
        local at=start+1
        local lastIndex=0
        while at<=#lines and lines[at]:sub(1,#traceHeader)~=traceHeader do
            if state~="ready" then return false end
            local label,count=lines[at]:match("^(.-): (%d+)$")
            local index=labels[label]
            if not index or index<=lastIndex or #count>6 or not ValidInt(tonumber(count),1,DAYS*CAP) then return false end
            lastIndex=index;at=at+1
        end
        if at>#lines then return not requireSequences and (state~="ready" or lastIndex>0) end
        local n=lines[at]:match("^Recent technical sequences: (%d+)$")
        if not n or #n>2 or tonumber(n)~=#lines-at or tonumber(n)>(allowIncidents and 36 or 28) then return false end
        n=tonumber(n)
        if state~="ready" then return lastIndex==0 and n==0 end
        if lastIndex==0 and n==0 then return false end
        local counts={}
        for i=at+1,#lines do
            local kind,value=lines[i]:match("^Sequence | ([%a_]+) | (.+)$")
            if (kind=="incident" and not allowIncidents) or not ValidTrace(kind,value) then return false end
            counts[kind]=(counts[kind] or 0)+1
            if counts[kind]>traceLimits[kind] then return false end
        end
        return true
    end
end

-- Explicit diagnostic exports only. One storage owner, bounded text,
-- no live duel records or automatic writes from scanning.
function Settings.GetDiagnosticReports()
    local db=ReadDB()
    local out={}
    local list=db and db.diagnosticReports
    if type(list)=="table" then
        for i=1,3 do
            local item=list[i]
            if type(item)=="table" and type(item.text)=="string" and
                #item.text<=98304 and type(item.label)=="string" and #item.label<=80 then
                out[#out+1]={text=item.text,label=item.label}
            end
        end
    end
    return out
end
function Settings.SaveDiagnosticReport(label,report)
    if type(label)~="string" or #label>80 or type(report)~="string" or
        #report==0 or #report>98304 then return false end
    local list=Settings.GetDiagnosticReports()
    table.insert(list,1,{label=label,text=report})
    while #list>3 do table.remove(list) end
    WriteDB().diagnosticReports=list
    return true
end
-- Explicit reference baselines; bounded and separated by client.
local function CleanBaseline(value)
    if type(value)~="table" or type(value.stamp)~="string" or #value.stamp>80
        or value.mode~="complete" or type(value.rows)~="table" then return nil end
    local out={stamp=value.stamp,mode="complete",rows={}}
    for i=1,math.min(#value.rows,200) do
        local row=value.rows[i]
        if type(row)=="table" and type(row.id)=="string" and #row.id<=180 and
            (row.status=="PASS" or row.status=="WARN" or row.status=="SKIP" or row.status=="FAIL") then
            out.rows[#out.rows+1]={id=row.id,status=row.status}
        end
    end
    if #out.rows==0 then return nil end
    return out
end
function Settings.GetDiagnosticBaseline(kind)
    if kind~="forever" and kind~="retail" then return nil end
    local db=ReadDB()
    local b=db and db.diagnosticBaselines
    return type(b)=="table" and CleanBaseline(b[kind]) or nil
end
function Settings.SaveDiagnosticBaseline(kind,value)
    if kind~="forever" and kind~="retail" then return false end
    local b=CleanBaseline(value)
    if not b then return false end
    for _,row in ipairs(b.rows) do
        if row.status=="FAIL" or row.status=="WARN" then return false end
    end
    local db=WriteDB()
    if type(db.diagnosticBaselines)~="table" then db.diagnosticBaselines={} end
    db.diagnosticBaselines[kind]=b
    return true
end
function Settings.ClearDiagnosticReports()
    local db=ReadDB()
    if db then db.diagnosticReports=nil end
end

function Settings.GetWorkspace()
    local db = ReadDB()
    local state = db and db.lastWorkspace
    if type(state) ~= "table" or
        not WorkspaceKey(state.section) or
        not WorkspaceKey(state.page) then return nil end
    return state.section, state.page, WorkspaceScroll(state.scroll)
end
-- Character-owned onboarding, independent of the Hall and preference resets.
-- Preserve prior account acknowledgement for established characters only;
-- a new character must not inherit another character's acknowledgement.
function Settings.PrepareHandbook()
    if not characterPreferencesLoaded then return false end
    local db=WriteDB()
    local state=db.handbookWelcome
    if state~="pending" and state~="acknowledged" and state~="existing" then
        local legacy=Account(false).handbookWelcome
        db.handbookWelcome=characterHadPreferences and legacy~="pending" and "existing" or "pending"
    end
    return db.handbookWelcome=="pending"
end
function Settings.AcknowledgeHandbook()
    if characterPreferencesLoaded then WriteDB().handbookWelcome="acknowledged" end
end

function Settings.SetWorkspace(section, page, scroll)
    if not WorkspaceKey(section) or not WorkspaceKey(page) then return end
    local offset = WorkspaceScroll(scroll)
    local db = WriteDB()
    local old = db.lastWorkspace
    if type(old) == "table" and old.section == section and
        old.page == page and old.scroll == offset then return end
    db.lastWorkspace = { section = section, page = page, scroll = offset }
end

-- Character cosmetic preferences. Drafts are detached; there is one
-- explicit write, never a setting change for each picker movement.
do
    local scopes={"all","countdown","fight","intro"}
    local function Hex(v)
        if type(v)~="string" or #v>7 then return nil end
        v=v:gsub("^#","")
        if #v==6 and v:match("^%x+$") then return v:upper() end
    end
    Settings.EffectHex=Hex
    local function Color(v)
        return v=="default" and v or Hex(v)
    end
    local function DefaultPalette()
        return {letter="default",glow="default",linked=true,intensity=100}
    end
    local function Default()
        local p={version=1,shared=true,palettes={},recent={},favorites={}}
        for _,k in ipairs(scopes)do p.palettes[k]=DefaultPalette()end
        return p
    end
    Settings.DefaultEffectColors=Default
    local function CleanPalette(p)
        if type(p)~="table" then return nil end
        local l,g=Color(p.letter),Color(p.glow)
        local n=p.intensity
        if not l or not g or type(p.linked)~="boolean" or type(n)~="number"
            or n~=n or n<0 or n>100 then return nil end
        return {letter=l,glow=p.linked and l or g,linked=p.linked,intensity=math.floor(n+.5)}
    end
    local function CleanList(list,limit)
        if type(list)~="table" then return nil end
        local out,seen={},{}
        for i=1,math.min(#list,limit)do
            local color=Hex(list[i])
            if not color then return nil end
            if not seen[color] then seen[color]=true;out[#out+1]=color end
        end
        return out
    end
    function Settings.ValidateEffectColors(p)
        if type(p)~="table" or p.version~=1 or type(p.shared)~="boolean" or type(p.palettes)~="table" then return nil end
        local out=Default();out.shared=p.shared
        for _,k in ipairs(scopes)do
            local q=CleanPalette(p.palettes[k])
            if not q then return nil end
            out.palettes[k]=q
        end
        out.recent=CleanList(p.recent,6);out.favorites=CleanList(p.favorites,4)
        if not out.recent or not out.favorites then return nil end
        return out
    end
    local function ColorKey(context)
        return context=="showdown" and "showdownEffectColors" or context=="ranked" and "rankedEffectColors" or "effectColors"
    end
    function Settings.GetEffectColors(context)
        local db=ReadDB()
        return Settings.ValidateEffectColors(db and db[ColorKey(context)]) or Default()
    end
    function Settings.SaveEffectColors(p,context)
        local safe=Settings.ValidateEffectColors(p)
        if not safe then return false end
        WriteDB()[ColorKey(context)]=safe
        return true
    end
    function Settings.EffectRGB(v)
        local h=Hex(v)
        if not h then return nil end
        return {tonumber(h:sub(1,2),16)/255,tonumber(h:sub(3,4),16)/255,tonumber(h:sub(5,6),16)/255}
    end
    function Settings.ResolveEffectColors(scope,config,context)
        local p=config or Settings.GetEffectColors(context)
        if type(p)~="table" or type(p.palettes)~="table" then return nil,nil,1 end
        local palette=CleanPalette(p.palettes[p.shared and "all" or scope])
        if not palette then return nil,nil,1 end
        local letter,glow=Settings.EffectRGB(palette.letter),Settings.EffectRGB(palette.glow)
        -- Retain a readable front layer for extremely dark text selections.
        if letter then
            local high=math.max(letter[1],letter[2],letter[3])
            if high<.32 then
                local add=.32-high
                for i=1,3 do letter[i]=math.min(1,letter[i]+add)end
            end
        end
        return letter,glow,palette.intensity/100
    end
end

local function ValidCountdownFont(value)
    return type(value)=="string" and #value<=128 and
        (value=="default" or value:match("^builtin:.+")~=nil or value:match("^lsm:.+")~=nil)
end
local function ValidScopedCountdown(key,value)
    local entry=scopedCountdown[key]
    if not entry then return false end
    local base=entry.base
    if base=="duelCountdownStyle" then
        return type(value)=="string" and (allowedCountdownStyles[value] or entry.context=="showdown" and value=="showdown")
    elseif base=="duelCountdownFont" then return ValidCountdownFont(value)
    elseif base=="duelCountdownSoundPack" then return ValidCountdownPack(value)
    elseif base=="duelFightSoundPack" then return ValidFightPack(value)
    elseif base=="duelCountdownAudioChannel" or base=="duelFightAudioChannel" then
        return type(value)=="string" and allowedCountdownChannels[value]==true
    end
    return type(value)=="boolean"
end

-- Only seed absent keys once. Later edits and resets never read another
-- context's current preferences. Validation also repairs malformed values.
function Settings.MigrateCountdownPreferences()
    local db=WriteDB()
    for key,entry in pairs(scopedCountdown) do
        if db[key]==nil then
            local value=Settings.Get(entry.base)
            if key=="showdownCountdownStyle" and db.showdownCountdown~=false then value="showdown" end
            if ValidScopedCountdown(key,value) then db[key]=value else db[key]=Settings.GetDefault(key) end
        elseif not ValidScopedCountdown(key,db[key]) then db[key]=Settings.GetDefault(key) end
    end
    for _,context in ipairs({"showdown","ranked"}) do
        local key=context.."EffectColors"
        if db[key]==nil then db[key]=Settings.GetEffectColors()
        else db[key]=Settings.GetEffectColors(context) end
    end
end

function Settings.Get(key)
    if fixedPreferences[key]~=nil then return fixedPreferences[key] end
    local db = ReadDB()
    if notificationSoundKeys[key] then
        local value=db and db[key]
        return ValidNotificationPack(value) and value or "notification:default"
    end
    if scopedCountdown[key] then
        local value=db and db[key]
        if ValidScopedCountdown(key,value) then return value end
        return Settings.GetDefault(key)
    end
    if key=="addonLanguage" or key=="handbookLanguage" then
        local L=ns.Localization
        return L and L.NormalizeChoice(db and db[key]) or "auto"
    end
    if boundaryNumbers[key] then return BoundaryNumber(key,db and db[key]) end
    if boundaryChoices[key] then return BoundaryChoice(key,db and db[key]) or boundaryChoices[key][1] end
    if key=="boundarySoundPack" then
        local v=db and db[key]
        return (v=="builtin:warning" or ValidSharedSound(v)) and v or "builtin:warning"
    end
    local kind=resultSoundKeys[key]
    if kind then
        local value=db and db[key]
        return ValidResultSound(value,kind) and value or resultDefaults[kind]
    end
    if resultChannelKeys[key] then
        local value=db and db[key]
        return type(value)=="string" and allowedCountdownChannels[value] and value or "SFX"
    end
    if key=="duelCountdownSoundPack" then
        local v=db and db[key]
        return ValidCountdownPack(v) and v or Settings.GetDefault(key)
    end
    if key=="duelFightSoundPack" then
        local v=db and db[key]
        return ValidFightPack(v) and v or "fight:mortal_kombat"
    end
    if key=="duelCountdownAudioChannel" or key=="duelFightAudioChannel" or key=="interfaceSoundChannel" then
        local v=db and db[key]
        return type(v)=="string" and allowedCountdownChannels[v] and v or "SFX"
    end
    if key=="duelCountdownFont" then
        local v=db and db[key]
        return ValidCountdownFont(v) and v or Settings.GetDefault(key)
    end
    if key=="duelCountdownStyle" then
        local v=db and db[key]
        return type(v)=="string" and allowedCountdownStyles[v] and v or "impact"
    end
    if key == "duelHUDOpacity" then
        local v=db and db.duelHUDOpacity
        if type(v)~="number" or v~=v then return 1 end
        return math.max(.3,math.min(1,math.floor(v*20+.5)/20))
    end
    if key == "duelHUDScale" then
        local v=db and db.duelHUDScale
        if type(v)~="number" or v~=v then return 1 end
        return math.max(.8,math.min(1.2,math.floor(v*20+.5)/20))
    end
    if key == "spectatorCardScale" then
        return NormalizeSpectatorScale(db and db[key])
    end
    if key == "spectatorCardSpacing" then
        return NormalizeSpectatorSpacing(db and db[key])
    end
    if key == "spectatorScoreScale" then
        return NormalizeSpectatorScoreScale(db and db[key])
    end
    if key == "menuScale" then
        return Settings.NormalizeScale(db and db.menuScale)
    end
    if key == "fontScale" then
        return Settings.NormalizeFontScale(db and db.fontScale)
    end
    if key == "iconMode" then
        local value = db and db.iconMode
        return allowedModes[value] and value or accessDefaults.iconMode
    end
    if key == "minimapSize" then
        local value = db and db.minimapSize
        if type(value) ~= "number" or value ~= value then return accessDefaults.minimapSize end
        local low, high, step = Settings.MIN_MINIMAP_SIZE,
            Settings.MAX_MINIMAP_SIZE, Settings.MINIMAP_SIZE_STEP
        return math.max(low, math.min(high, low + step *
            math.floor((value - low) / step + 0.5)))
    end
    if key == "minimapTransparency" then
        local value = db and db.minimapTransparency
        if type(value) ~= "number" or value ~= value then return accessDefaults.minimapTransparency end
        return math.max(0, math.min(Settings.MAX_MINIMAP_TRANSPARENCY,
            math.floor(value / 0.05 + 0.5) * 0.05))
    end
    if key == "widgetSize" then
        local value = db and db.widgetSize
        if type(value) ~= "number" or value ~= value then return accessDefaults.widgetSize end
        return math.max(24, math.min(128, 24 + 2 *
            math.floor((value - 24) / 2 + 0.5)))
    end
    if key == "widgetTransparency" then
        local value = db and db.widgetTransparency
        if type(value) ~= "number" or value ~= value then return 0 end
        return math.max(0, math.min(0.9, math.floor(value / 0.05 + 0.5) * 0.05))
    end
    if key == "minimapAngle" then
        local value = db and db.minimapAngle
        if type(value) ~= "number" or value ~= value or
            value == math.huge or value == -math.huge then return 225 end
        return value % 360
    end
    if key == "fontChoice" then
        local value = db and db.fontChoice
        if type(value) ~= "string" or #value > 128 or value == "" then return "default" end
        return value
    end
    if key == "fontOutline" then
        local value = db and db.fontOutline
        if value == "none" or value == "outline" or value == "thick" then return value end
        return "default"
    end
    if boolDefaults[key] == nil then return nil end
    -- When the integration is unavailable, the EFFECTIVE setting is OFF.
    -- Preserve any saved ON override for when EllesmereUI is enabled again.
    if IsMatchPreference(key) and not EllesmereReady() then return false end
    local stored = db and db[key]
    if type(stored) == "boolean" then return stored end
    return Settings.GetDefault(key)
end

-- Return numeric coordinates, not the mutable SavedVariables table.
function Settings.GetWidgetPosition()
    local db = ReadDB()
    local position = db and db.widgetPosition
    if type(position) ~= "table" then return 280, 0 end
    local x, y = position.x, position.y
    if type(x) ~= "number" or type(y) ~= "number" or
        x ~= x or y ~= y or math.abs(x) > 10000 or math.abs(y) > 10000 then
        return 280, 0
    end
    return x, y
end

function Settings.SetWidgetPosition(x, y)
    if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y or
        math.abs(x) > 10000 or math.abs(y) > 10000 then return end
    WriteDB().widgetPosition = { x = x, y = y }
end

-- Shared screen-layout storage. Only explicitly registered visual keys may
-- be saved; editor drafts never touch SavedVariables.
local visualKeys={countdown=true,tournamentHUD=true,boundaryCompass=true,duelResult=true}
function Settings.DefaultVisualLayout(key)
    if key=="tournamentHUD" then return .5,.94,1 end
    if key=="boundaryCompass" then return .45,.35,1 end
    if key=="duelResult" then return .5,.74,1 end
    return .5,.5,1
end
local function LayoutNumber(n)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,n)
        if not ok or secret then return false end
    end
    return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge
end
local function Clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
function Settings.GetVisualLayout(key)
    local db=ReadDB()
    local p=visualKeys[key] and db and type(db.visualLayouts)=="table" and db.visualLayouts[key]
    if type(p)=="table" and LayoutNumber(p.x) and LayoutNumber(p.y) and LayoutNumber(p.scale) then
        return Clamp(p.x,0,1),Clamp(p.y,0,1),Clamp(p.scale,.5,2),true
    end
    return Settings.DefaultVisualLayout(key)
end
function Settings.SetVisualLayout(key,x,y,scale)
    if not visualKeys[key] or not LayoutNumber(x) or not LayoutNumber(y) or not LayoutNumber(scale) then return false end
    local db=WriteDB()
    if type(db.visualLayouts)~="table" then db.visualLayouts={} end
    db.visualLayouts[key]={x=Clamp(x,0,1),y=Clamp(y,0,1),scale=Clamp(scale,.5,2)}
    return true
end
-- Removing an override restores the renderer's original automatic default.
function Settings.ResetVisualLayout(key)
    if not visualKeys[key] then return false end
    local db=ReadDB()
    if db and type(db.visualLayouts)=="table" then db.visualLayouts[key]=nil end
    return true
end
-- UIParent units, not scaled child units. Clamp the settled visual's
-- footprint, keeping stored relative coordinates portable across resolutions.
function Settings.ClampVisualLayout(x,y,scale,w,h,bw,bh)
    if not (LayoutNumber(x) and LayoutNumber(y) and LayoutNumber(scale) and
        LayoutNumber(w) and LayoutNumber(h) and LayoutNumber(bw) and LayoutNumber(bh)) or
        w<=0 or h<=0 or bw<=0 or bh<=0 then return nil end
    scale=math.min(Clamp(scale,.5,2),w/bw,h/bh)
    local hx,hy=bw*scale/(2*w),bh*scale/(2*h)
    return Clamp(x,hx,1-hx),Clamp(y,hy,1-hy),scale
end

function Settings.GetDuelHUDPosition()
    local db=ReadDB();local p=db and db.duelHUDPosition
    if type(p)=="table" and type(p.x)=="number" and type(p.y)=="number"
        and p.x==p.x and p.y==p.y and p.x>=0 and p.x<=1 and p.y>=0 and p.y<=1 then
        local anchor=(p.anchor=="TOP" or p.anchor=="BOTTOM") and p.anchor or nil
        return p.x,p.y,anchor
    end
    return .30,.52
end
-- Untagged positions retain their original virtual expanded-centre format.
-- New edge-pinned positions are normalized to the UIParent dimensions.
function Settings.SetDuelHUDPosition(x,y,anchor)
    if type(x)~="number" or type(y)~="number" or x~=x or y~=y or math.abs(x)==math.huge or math.abs(y)==math.huge then return end
    WriteDB().duelHUDPosition={x=math.max(0,math.min(1,x)),y=math.max(0,math.min(1,y)),
        anchor=(anchor=="TOP" or anchor=="BOTTOM") and anchor or nil}
end
function Settings.ResetDuelHUDPosition()
    WriteDB().duelHUDPosition=nil
    if ns.DuelHUD then ns.DuelHUD.ApplyPosition() end
end
function Settings.SetMinimapAngle(value)
    if type(value) ~= "number" or value ~= value then return end
    WriteDB().minimapAngle = value % 360
end

function Settings.ResetAccessPositions()
    local db = WriteDB()
    db.minimapAngle = accessDefaults.minimapAngle
    db.widgetPosition = nil
    if ns.AccessIcons and ns.AccessIcons.Refresh then ns.AccessIcons.Refresh() end
    if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
end

function Settings.Set(key, value)
    if fixedPreferences[key]~=nil then return end
    local notificationKind=notificationSoundKeys[key]
    if notificationKind then
        if not ValidNotificationPack(value) or value~="notification:default" and
            (not ns.CountdownAudio or not ns.CountdownAudio.IsNotificationAvailable(notificationKind,value)) then return end
        local db=WriteDB()
        if db[key]==value then return end
        db[key]=value
        if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    local scoped=scopedCountdown[key]
    if scoped then
        if not ValidScopedCountdown(key,value) then return end
        local base=scoped.base
        if base=="duelCountdownSoundPack" and value~=Settings.GetDefault(key) and
            (not ns.CountdownAudio or not ns.CountdownAudio.IsAvailable(value)) then return end
        if base=="duelFightSoundPack" and value~="fight:mortal_kombat" and
            (not ns.CountdownAudio or not ns.CountdownAudio.IsFightAvailable(value)) then return end
        local db=WriteDB()
        if db[key]==value then return end
        db[key]=value
        if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
        if base=="duelCountdownVisual" or base=="duelCountdownFont" or base=="duelCountdownStyle" then
            if ns.DuelCountdown then ns.DuelCountdown.Refresh(scoped.context) end
        end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if key=="addonLanguage" or key=="handbookLanguage" then
        local L=ns.Localization
        value=L and L.NormalizeChoice(value)
        if not characterPreferencesLoaded or not value then return false end
        local db=WriteDB()
        if value=="auto" then db[key]=nil else db[key]=value end
        if key=="addonLanguage" and ns.Footer and ns.Footer.Refresh then ns.Footer.Refresh() end
        return true
    end
    if key=="interfaceSoundChannel" then
        if type(value)~="string" or not allowedCountdownChannels[value] then return end
        local db=WriteDB();if db[key]==value then return end;db[key]=value
        if ns.InterfaceAudio then ns.InterfaceAudio.Stop() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if boundaryChoices[key] then
        if not BoundaryChoice(key,value) then return end
        local db=WriteDB();if db[key]==value then return end;db[key]=value
        if ns.DuelBoundary then ns.DuelBoundary.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if key=="boundarySoundPack" then
        if value~="builtin:warning" and not (ValidSharedSound(value) and ns.CountdownAudio and ns.CountdownAudio.ResolveRecordNotificationSound(value)) then return end
        local db=WriteDB();if db[key]==value then return end;db[key]=value
        if ns.CountdownAudio then ns.CountdownAudio.Stop("boundary") end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if boundaryNumbers[key] then
        if type(value)~="number" or value~=value or math.abs(value)==math.huge then return end
        local db=WriteDB();local v=BoundaryNumber(key,value)
        if db[key]==v then return end;db[key]=v
        if ns.DuelBoundary then ns.DuelBoundary.Refresh() end
        if ns.Options and ns.Options.RefreshBoundaryModified then ns.Options.RefreshBoundaryModified() end
        return
    end
    local kind=resultSoundKeys[key] or resultChannelKeys[key]
    if kind then
        if resultSoundKeys[key] then
            if not ValidResultSound(value,kind) or value~=resultDefaults[kind] and
                (not ns.CountdownAudio or not ns.CountdownAudio.IsResultAvailable(kind,value)) then return end
        elseif type(value)~="string" or not allowedCountdownChannels[value] then return end
        local db=WriteDB();if db[key]==value then return end
        db[key]=value
        if ns.CountdownAudio then ns.CountdownAudio.Stop(kind) end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if key=="duelCountdownSoundPack" or key=="duelCountdownAudioChannel" or
        key=="duelFightSoundPack" or key=="duelFightAudioChannel" then
        if key=="duelCountdownSoundPack" then
            if not ValidCountdownPack(value) or value~=Settings.GetDefault(key) and
                (not ns.CountdownAudio or not ns.CountdownAudio.IsAvailable(value)) then return end
        elseif key=="duelFightSoundPack" then
            if not ValidFightPack(value) or value~="fight:mortal_kombat" and
                (not ns.CountdownAudio or not ns.CountdownAudio.IsFightAvailable(value)) then return end
        elseif type(value)~="string" or not allowedCountdownChannels[value] then return end
        local db=WriteDB();if db[key]==value then return end
        db[key]=value
        if ns.CountdownAudio then ns.CountdownAudio.Stop(key:find("duelFight",1,true) and "fight" or "countdown") end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if key=="duelCountdownFont" then
        if not ValidCountdownFont(value) then return end
        local db=WriteDB();if db[key]==value then return end
        db[key]=value
        if ns.DuelCountdown then ns.DuelCountdown.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if key=="duelCountdownStyle" then
        if type(value)~="string" or not allowedCountdownStyles[value] then return end
        local db=WriteDB();if db[key]==value then return end
        db[key]=value
        if ns.DuelCountdown then ns.DuelCountdown.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
        return
    end
    if key=="spectatorCardScale" or key=="spectatorCardSpacing" or key=="spectatorScoreScale" then
        if type(value)~="number" or value~=value or math.abs(value)==math.huge then return end
        local db=WriteDB()
        local v=key=="spectatorCardScale" and NormalizeSpectatorScale(value)
            or key=="spectatorScoreScale" and NormalizeSpectatorScoreScale(value)
            or NormalizeSpectatorSpacing(value)
        if db[key]==v then return end
        db[key]=v
        if ns.SpectatorBroadcast then ns.SpectatorBroadcast.RefreshScale() end
        if ns.Options and ns.Options.RefreshSpectatorScale then ns.Options.RefreshSpectatorScale() end
        return
    end
    if key=="duelHUDScale" or key=="duelHUDOpacity" then
        if type(value)~="number" or value~=value then return end
        local normalized=key=="duelHUDScale" and math.max(.8,math.min(1.2,math.floor(value*20+.5)/20)) or math.max(.3,math.min(1,math.floor(value*20+.5)/20))
        local db=WriteDB()
        if db[key]==normalized then return end
        db[key]=normalized
        if ns.DuelHUD then
            if key=="duelHUDOpacity" then ns.DuelHUD.ApplyOpacity()
            else ns.DuelHUD.Refresh() end
        end
        if ns.Options and ns.Options.RefreshHUDModified then ns.Options.RefreshHUDModified() end
        return
    end
    if accessDefaults[key] ~= nil then
        if key == "minimapAngle" then
            Settings.SetMinimapAngle(value)
            if ns.AccessIcons then ns.AccessIcons.Refresh() end
            return
        end
        if key == "iconMode" then
            if not allowedModes[value] then return end
        elseif type(value) ~= "number" or value ~= value then
            return
        elseif key == "minimapSize" then
            local low, high, step = Settings.MIN_MINIMAP_SIZE,
                Settings.MAX_MINIMAP_SIZE, Settings.MINIMAP_SIZE_STEP
            value = math.max(low, math.min(high, low + step *
                math.floor((value - low) / step + 0.5)))
        elseif key == "minimapTransparency" then
            value = math.max(0, math.min(Settings.MAX_MINIMAP_TRANSPARENCY,
                math.floor(value / 0.05 + 0.5) * 0.05))
        elseif key == "widgetSize" then
            value = math.max(24, math.min(128, 24 +
                2 * math.floor((value - 24) / 2 + 0.5)))
        elseif key == "widgetTransparency" then
            value = math.max(0, math.min(0.9,
                math.floor(value / 0.05 + 0.5) * 0.05))
        end
        local db = WriteDB()
        if db[key] == value then return end
        db[key] = value
        if ns.AccessIcons and ns.AccessIcons.Refresh then ns.AccessIcons.Refresh() end
        if ns.Options then
            if key == "iconMode" and ns.Options.Refresh then
                ns.Options.Refresh()
            elseif ns.Options.RefreshAccessModified then
                ns.Options.RefreshAccessModified()
            end
        end
        return
    end
    if key == "menuScale" then
        local nextValue = Settings.NormalizeScale(value)
        local db = WriteDB()
        if db.menuScale == nextValue then return end
        db.menuScale = nextValue
        if ns.Window and ns.Window.ApplyScale then
            ns.Window.ApplyScale(nextValue)
        end
        if ns.Window and ns.Window.RefreshScaleMarker then ns.Window.RefreshScaleMarker() end
        if ns.Footer and ns.Footer.Refresh then ns.Footer.Refresh() end
        return
    end
    -- Typography shares this settings owner and persists immediately.
    if key == "fontChoice" or key == "fontScale" or key == "fontOutline" then
        local nextValue
        if key == "fontChoice" then
            if type(value) ~= "string" or #value > 128 or value == "" then return end
            nextValue = value
        elseif key == "fontScale" then
            if type(value) ~= "number" or value ~= value then return end
            nextValue = Settings.NormalizeFontScale(value)
        else
            if value ~= "default" and value ~= "none" and
                value ~= "outline" and value ~= "thick" then return end
            nextValue = value
        end
        local db = WriteDB()
        if Settings.Get(key) == nextValue then return end
        db[key] = nextValue
        if ns.Theme and ns.Theme.Refresh then ns.Theme.Refresh() end
        return
    end
    if boolDefaults[key] == nil or type(value) ~= "boolean" then return end
    local db = WriteDB()
    if db[key] == value then return end
    db[key] = value
    if key == "diagnosticHistoryEnabled" then
        if not value then Settings.ClearDiagnosticHistory() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "showFeatureHints" then
        if ns.Feedback and ns.Feedback.RefreshContextHint then ns.Feedback.RefreshContextHint() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "interfaceSounds" then
        if not value and ns.InterfaceAudio then ns.InterfaceAudio.Stop() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "inspectCompanionEnabled" then
        if ns.InspectCompanion then ns.InspectCompanion.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "profileShowModel" or key == "profileFactionBackdrop" then
        if ns.CompetitiveUI and ns.CompetitiveUI.RefreshPlayerShowcase then ns.CompetitiveUI.RefreshPlayerShowcase() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "patchNotesReminder" then
        if ns.PatchNotes and ns.PatchNotes.RefreshReminder then
            ns.PatchNotes.RefreshReminder()
        end
    elseif key == "duelCountdownSounds" or key=="duelFightSounds" then
        if ns.CountdownAudio then ns.CountdownAudio.Stop(key=="duelFightSounds" and "fight" or "countdown") end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key=="duelVictorySounds" or key=="duelDefeatSounds" then
        if ns.CountdownAudio then ns.CountdownAudio.Stop(key=="duelVictorySounds" and "victory" or "defeat") end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key=="duelResultVisual" or key=="duelResultVignette" then
        if ns.DuelResult then ns.DuelResult.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key=="duelIntroLighting" then
        if ns.DuelCountdown then ns.DuelCountdown.StopEdgeLighting() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "duelCountdownVisual" or key=="showdownCountdown" then
        if ns.DuelCountdown then ns.DuelCountdown.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "notificationEnabled" or key == "notificationSounds" or key=="personalRecordNotifications" or key=="notificationOutOfBounds" then
        if ns.Notifications then ns.Notifications.Refresh() end
        if key~="notificationSounds" and ns.DuelBoundary then ns.DuelBoundary.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "autoPeekMoving" then
        if ns.Header and ns.Header.RefreshAutoPeek then
            ns.Header.RefreshAutoPeek()
        end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "showdownConsent" then
        if ns.ShowdownSession then ns.ShowdownSession.PreferenceChanged() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "spectatorIntroEnabled" then
        if not value and ns.SpectatorIntro then ns.SpectatorIntro.Hide() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "spectatorBroadcastEnabled" then
        if not value and ns.SpectatorIntro then ns.SpectatorIntro.Hide() end
        if ns.SpectatorBroadcast then ns.SpectatorBroadcast.RefreshScale() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "warGamesConsent" then
        if ns.WarGames then ns.WarGames.PreferenceChanged() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key=="duelHUDFolded" then
        -- The widget owns its live fold transition; this setting only saves it.
        return
    elseif key=="duelHUDGrowUp" then
        if ns.DuelHUD then ns.DuelHUD.ApplyGrowthDirection() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "duelHUDEnabled" or key == "duelHUDLocked" or key == "duelHUDAdaptive" or key == "duelHUDSessionStats" or key=="duelHUDFamiliar"
        or key:match("^duelHUDHide") or key=="duelHUDAutoExpand" or key=="duelHUDInstanceNotice" or key=="duelHUDRematch" then
        if ns.DuelHUD then ns.DuelHUD.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key:match("^prep") then
        if ns.DuelPreparation then ns.DuelPreparation.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key:match("^boundary") then
        if (key=="boundarySound" or key=="boundaryEnabled") and not value and ns.CountdownAudio then ns.CountdownAudio.Stop("boundary") end
        if ns.DuelBoundary then ns.DuelBoundary.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "practiceDuels" then
        if ns.OpponentDiscovery and ns.OpponentDiscovery.PublishOffer then ns.OpponentDiscovery.PublishOffer() end
        if ns.DuelHUD then ns.DuelHUD.Refresh() end
        -- The live lifecycle captures the choice on the next challenge.
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "competitiveConsent" then
        if ns.CompetitiveLifecycle then ns.CompetitiveLifecycle.PreferenceChanged() end
        if ns.OpponentDiscovery and ns.OpponentDiscovery.PublishOffer then ns.OpponentDiscovery.PublishOffer() end
        if ns.DuelHUD then ns.DuelHUD.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "playerTooltipEnabled" then
        if ns.PlayerDuelTooltip then ns.PlayerDuelTooltip.PreferenceChanged() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "showTooltips" then
        if not value and ns.Tooltips then ns.Tooltips.Hide(nil, true) end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "showGameMenuButton" then
        -- GameMenu owns the native button. A hidden menu refreshes on next open.
        if ns.GameMenu and ns.GameMenu.Refresh then ns.GameMenu.Refresh() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif key == "showInCompartment" then
        -- Registration is applied on PLAYER_LOGIN after /reload. The footer
        -- shows Reload UI because RegisterReloadRequired tracks this key.
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    elseif ns.Theme then
        ns.Theme.Refresh()
    end
    if key == "reduceMotion" and ns.PlayerShowcase and ns.PlayerShowcase.RefreshEffects then ns.PlayerShowcase.RefreshEffects() end
    if key == "reduceMotion" and ns.DuelCountdown then ns.DuelCountdown.Refresh() end
    if key == "reduceMotion" and ns.DuelHUD then ns.DuelHUD.RefreshReactiveAccent() end
    if key == "reduceMotion" and ns.PreparationUI then ns.PreparationUI.RefreshMotion() end
    if key == "reduceMotion" and ns.DuelResult then ns.DuelResult.Refresh() end
    if key == "reduceMotion" and ns.DuelBoundary then ns.DuelBoundary.Refresh() end
    if key == "reduceMotion" and ns.PatchNotes and
        ns.PatchNotes.RefreshReminder then
        ns.PatchNotes.RefreshReminder()
    end
    if ns.Footer and ns.Footer.Refresh then ns.Footer.Refresh() end
end

-- SavedVariables are authoritative only once this addon's ADDON_LOADED fires.
-- Seed missing/invalid values then repaint UI built from earlier defaults.
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, loadedName)
    if loadedName ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    characterPreferencesLoaded=true
    PrepareCharacterPreferences()
    Settings.PrepareHandbook()
    -- Competitive storage owns its separate roots; this only forwards lifecycle.
    if ns.CompetitiveStorage then ns.CompetitiveStorage.MarkLoaded() end
    local db = WriteDB()
    -- Public profile appearance no longer has a player preference.
    db.shareDuelistProfile = nil
    -- Retire both old world-camera preferences in readable preference roots.
    -- Do not overwrite malformed roots or touch competitive/history records.
    local account,character=Account(false),Character()
    account.duelFinaleCamera=nil;account.duelFinaleHideHUD=nil
    character.duelFinaleCamera=nil;character.duelFinaleHideHUD=nil
    for key in pairs(fixedPreferences) do db[key]=nil end
    -- Preserve an explicit off choice from the initial tooltip build.
    if type(db.playerTooltipEnabled)~="boolean" and db.playerTooltipMode=="disabled" then db.playerTooltipEnabled=false end
    db.playerTooltipMode=nil
    for key, default in pairs(boolDefaults) do
        if IsMatchPreference(key) then
            -- Keep nil for automatic detection. Legacy true/false choices
            -- remain intact; invalid saved types become auto.
            if db[key] ~= nil and type(db[key]) ~= "boolean" then
                db[key] = nil
            end
        elseif type(db[key]) ~= "boolean" then
            db[key] = default
        end
    end
    Settings.PruneDiagnosticHistory()
    for key in pairs(boundaryNumbers) do db[key]=Settings.Get(key) end
    for key in pairs(boundaryChoices) do db[key]=Settings.Get(key) end
    db.spectatorCardScale = Settings.Get("spectatorCardScale")
    db.spectatorCardSpacing = Settings.Get("spectatorCardSpacing")
    db.spectatorScoreScale = Settings.Get("spectatorScoreScale")
    db.duelHUDScale = Settings.Get("duelHUDScale")
    db.duelHUDOpacity = Settings.Get("duelHUDOpacity")
    db.menuScale = Settings.NormalizeScale(db.menuScale)
    -- Normalize through the same getters, keeping existing SavedVariables.
    -- Retire old theme/color overrides; retain font and other player settings.
    db.uiTheme = nil
    db.matchColors = nil
    db.fontChoice = Settings.Get("fontChoice")
    db.fontScale = Settings.Get("fontScale")
    db.fontOutline = Settings.Get("fontOutline")
    if db.effectColors~=nil then db.effectColors=Settings.GetEffectColors() end
    db.duelCountdownStyle = Settings.Get("duelCountdownStyle")
    db.duelCountdownFont = Settings.Get("duelCountdownFont")
    db.duelCountdownSoundPack = Settings.Get("duelCountdownSoundPack")
    db.duelCountdownAudioChannel = Settings.Get("duelCountdownAudioChannel")
    db.interfaceSoundChannel = Settings.Get("interfaceSoundChannel")
    db.duelFightSoundPack = Settings.Get("duelFightSoundPack")
    db.duelFightAudioChannel = Settings.Get("duelFightAudioChannel")
    Settings.MigrateCountdownPreferences()
    -- Legacy Morpheus was seeded automatically, so old selections of that
    -- exact default cannot be distinguished from explicit choices.
    local prefRoot=_G.DuelsReimaginedCharacterPreferences
    local pref=type(prefRoot)=="table" and prefRoot.preferenceV1
    if type(pref)=="table" and pref.version==1 and type(pref.values)=="table" and not pref.fontInheritanceV1 then
        for _,key in ipairs({"duelCountdownFont","showdownCountdownFont","rankedCountdownFont"})do
            if db[key]=="builtin:Morpheus" then db[key]="default" end
        end
        pref.fontInheritanceV1=true
    end
    db.boundarySoundPack=Settings.Get("boundarySoundPack")
    for key in pairs(resultSoundKeys) do db[key]=Settings.Get(key) end
    for key in pairs(resultChannelKeys) do db[key]=Settings.Get(key) end
    for key in pairs(accessDefaults) do db[key] = Settings.Get(key) end
    if type(db.patchNotesSeenId) ~= "string" or
        #db.patchNotesSeenId > 128 then
        db.patchNotesSeenId = nil
    end
    local position = db.widgetPosition
    if position ~= nil then
        local valid = type(position) == "table" and
            type(position.x) == "number" and type(position.y) == "number" and
            position.x == position.x and position.y == position.y and
            math.abs(position.x) <= 10000 and math.abs(position.y) <= 10000
        if not valid then db.widgetPosition = nil end
    end
    if type(db.discoverySeen) ~= "table" then
        db.discoverySeen = {}
    else
        for id, seen in pairs(db.discoverySeen) do
            if not discoveries[id] or seen ~= true then db.discoverySeen[id] = nil end
        end
    end
    if not Settings.HasWindowSize() then db.windowSize = nil end
    if ns.Localization then
        for _,key in ipairs({"addonLanguage","handbookLanguage"}) do
            local choice=Settings.Get(key)
            db[key]=choice~="auto" and choice or nil
        end
        -- Main interface remains consistent until an explicit Reload UI.
        reloadRequired.addonLanguage=true
        local before=ns.Localization.GetLocale()
        ns.Localization.Initialize()
        -- The header art is created before the saved locale is available.
        if ns.Window and ns.Window.RefreshBrandLanguage then ns.Window.RefreshBrandLanguage() end
        if before~=ns.Localization.GetLocale() then
            if ns.Search and ns.Search.RefreshLanguage then ns.Search.RefreshLanguage() end
            if ns.Navigation and ns.Navigation.RefreshLanguage then ns.Navigation.RefreshLanguage() end
        end
    end
    for key in pairs(reloadRequired) do loadValues[key] = Settings.Get(key) end
    if ns.Window and ns.Window.ApplyScale then
        ns.Window.ApplyScale(db.menuScale)
    end
    if ns.Theme and ns.Theme.Refresh then ns.Theme.Refresh() end
    if ns.Header and ns.Header.RefreshAutoPeek then
        ns.Header.RefreshAutoPeek()
    end
    if ns.Window and ns.Window.RefreshScaleMarker then ns.Window.RefreshScaleMarker() end
    if ns.Footer and ns.Footer.Refresh then ns.Footer.Refresh() end
    if ns.AccessIcons and ns.AccessIcons.Refresh then ns.AccessIcons.Refresh() end
    if ns.PatchNotes and ns.PatchNotes.RefreshReminder then
        ns.PatchNotes.RefreshReminder()
    end
    if ns.Feedback then ns.Feedback.RefreshDiscovery() end
    if ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.Initialize then
        ns.CompetitiveLifecycle.Initialize()
    end
end)
