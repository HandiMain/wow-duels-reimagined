local _,ns=...
-- Countdown media catalogue and existing cue lifecycle. Native handles
-- belong to AudioPlayback, and duel timing stays with the countdown controller.
local A={};ns.CountdownAudio=A
local Settings,Audio=ns.Settings,ns.AudioPlayback
local PACK_ROOT="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Packs\\"
local groups,available,fightPacks,fightOrder={},{},{},{}
local resultPacks,resultOrder={victory={},defeat={}},{victory={},defeat={}}
local notificationPacks,notificationOrder={},{}
local previous,previousGroups,previousFight,previousResults,previousNotifications=false
-- The private manifest is loaded by the main TOC before either sound owner.
-- Keep stable selection IDs and bounded catalog validation, not addon discovery.
local function RefreshCatalog()
    local manifest=ns.SoundPacks
    local BASE=PACK_ROOT.."Countdown\\"
    local FIGHT_BASE=PACK_ROOT.."Fight\\"
    local g=type(manifest)=="table" and manifest.groups
    local f=type(manifest)=="table" and manifest.fight
    local results=type(manifest)=="table" and manifest.results
    local notices=type(manifest)=="table" and manifest.notifications
    if manifest==previous and g==previousGroups and f==previousFight and results==previousResults and notices==previousNotifications then return false end
    previous,previousGroups,previousFight,previousResults,previousNotifications=manifest,g,f,results,notices
    if Audio.ClearMediaFailures then Audio.ClearMediaFailures() end
    groups,available,fightPacks,fightOrder={},{},{},{}
    resultPacks,resultOrder={victory={},defeat={}},{victory={},defeat={}}
    notificationPacks,notificationOrder={},{}
    if type(manifest)=="table" and manifest.version==1 and type(notices)=="table" then
        for _,kind in ipairs({"update","promotion","achievement","record","tournament","warning"})do
            local map,order={},{}
            notificationPacks[kind],notificationOrder[kind]=map,order
            if type(notices[kind])=="table" then
                for i,p in ipairs(notices[kind])do
                    if i>128 then break end
                    if type(p)=="table" and type(p.key)=="string" and #p.key<=80 and
                        p.key~="default" and p.key:match("^[%w_%-]+$") and
                        type(p.label)=="string" and #p.label<=80 and
                        type(p.duration)=="number" and p.duration>=.05 and p.duration<=10 then
                        local key="notification:"..p.key
                        if not map[key] then
                            local entry={key=key,label=p.label,duration=p.duration,
                                path=PACK_ROOT.."Notifications\\"..kind.."\\"..p.key..".ogg"}
                            map[key]=entry;order[#order+1]=entry
                        end
                    end
                end
            end
        end
    end
    if type(manifest)=="table" and manifest.version==1 and type(manifest.groups)=="table" then
        local count=0
        for i,g in ipairs(manifest.groups) do
            if i>24 or count>=512 then break end
            if type(g)=="table" and type(g.label)=="string" and #g.label<=64 and type(g.packs)=="table" then
                local group={label=g.label,key="group:"..i,packs={}}
                for _,p in ipairs(g.packs) do
                    if count>=512 then break end
                    if type(p)=="table" and type(p.key)=="string" and #p.key<=120 and
                        p.key:match("^[%w _%-]+/?[%w _%-]*$") and type(p.label)=="string" and #p.label<=80 then
                        local key="pack:"..p.key
                        if not available[key] then
                            local entry={key=key,label=p.label,displayLabel=g.label.." / "..p.label,group=group.key,
                                folder=BASE..p.key:gsub("/","\\").."\\"}
                            available[key]=entry;group.packs[#group.packs+1]=entry;count=count+1
                        end
                    end
                end
                if #group.packs>0 then groups[#groups+1]=group end
            end
        end
    end
    if type(manifest)=="table" and manifest.version==1 and type(manifest.fight)=="table" then
        for i,p in ipairs(manifest.fight) do
            if i>128 then break end
            if type(p)=="table" and type(p.key)=="string" and #p.key<=80 and p.key:match("^[%w_%-]+$") and
                type(p.label)=="string" and #p.label<=80 and type(p.category)=="string" and #p.category<=64 and
                type(p.duration)=="number" and p.duration>=.05 and p.duration<=5 then
                local key="fight:"..p.key
                if not fightPacks[key] then
                    local entry={key=key,label=p.label,category=p.category,duration=p.duration,path=FIGHT_BASE..p.key..".ogg"}
                    fightPacks[key]=entry;fightOrder[#fightOrder+1]=entry
                end
            end
        end
    end
    if type(manifest)=="table" and manifest.version==1 and type(results)=="table" then
        for _,kind in ipairs({"victory","defeat"}) do
            if type(results[kind])=="table" then
                for i,p in ipairs(results[kind]) do
                    if i>128 then break end
                    if type(p)=="table" and type(p.key)=="string" and #p.key<=80 and p.key:match("^[%w_%-]+$") and
                        type(p.label)=="string" and #p.label<=80 and type(p.duration)=="number" and
                        p.duration>=.05 and p.duration<=12 then
                        local key=kind..":"..p.key
                        if not resultPacks[kind][key] then
                            local folder=kind=="victory" and "Victory" or "Defeat"
                            local entry={key=key,label=p.label,duration=p.duration,path=PACK_ROOT..folder.."\\"..p.key..".mp3"}
                            resultPacks[kind][key]=entry;resultOrder[kind][#resultOrder[kind]+1]=entry
                        end
                    end
                end
            end
        end
    end
    return true
end
-- SharedMedia registers individual sound names, not three-number packs.
-- Resolve exact names from its registry without substituting a library default.
-- Do not copy third-party assets, or require a particular sound-pack addon.
local function SharedLibrary()
    if type(LibStub)~="function" and type(LibStub)~="table" then return nil end
    local ok,lib=pcall(function()return LibStub("LibSharedMedia-3.0",true)end)
    if ok and type(lib)=="table" then return lib end
end
local function SharedName(key)
    if type(key)=="string" and #key>4 and #key<=128 and key:sub(1,4)=="lsm:" and not key:find("%c") then
        return key:sub(5)
    end
end
local function SharedPath(key,lib)
    local name=SharedName(key)
    if not name then return nil end
    lib=lib or SharedLibrary()
    if not lib then return nil end
    local ok,path
    if type(lib.HashTable)=="function" then
        local registered
        ok,registered=pcall(lib.HashTable,lib,"sound")
        if ok and type(registered)=="table" then path=registered[name] end
    elseif type(lib.Fetch)=="function" then
        ok,path=pcall(lib.Fetch,lib,"sound",name,true)
    end
    if ok and type(path)=="string" and path~="" then return path end
end
local function SharedChoices()
    local lib=SharedLibrary()
    local out,seen={},{}
    if not lib or type(lib.List)~="function" then return out end
    local ok,names=pcall(lib.List,lib,"sound")
    if not ok or type(names)~="table" then return out end
    for _,name in ipairs(names) do
        if type(name)=="string" then
            local key="lsm:"..name
            if not seen[key] and SharedPath(key,lib) then
                seen[key]=true
                out[#out+1]={key=key,label=name,displayLabel=name,group="sharedmedia:sounds"}
            end
        end
    end
    table.sort(out,function(a,b)
        local x,y=a.label:lower(),b.label:lower()
        if x==y then return a.label<b.label end
        return x<y
    end)
    return out
end
local function AppendShared(out)
    local choices=SharedChoices()
    if #choices>0 then
        out[#out+1]={key="sharedmedia:sounds",label="SharedMedia ("..#choices..")",heading=true}
        for _,choice in ipairs(choices) do out[#out+1]=choice end
    end
end
-- SharedMedia registry is resolved by the existing audio catalogue, while
-- Notifications retains ownership of its cue choices and queue.
-- Notification categories retain their existing defaults in Notifications.
-- Optional additional bundled clips use the same validated manifest.
function A.ResolveNotificationSound(kind,key)
    RefreshCatalog()
    local path=SharedPath(key)
    if path then return path,7 end
    local entry=notificationPacks[kind] and notificationPacks[kind][key]
    if entry then return entry.path,entry.duration end
end
function A.IsNotificationAvailable(kind,key)
    return key=="notification:default" or A.ResolveNotificationSound(kind,key)~=nil
end
function A.GetNotificationChoices(kind,selected)
    RefreshCatalog()
    local function Tr(v)return ns.Localization and ns.Localization.Text(v) or v end
    local out={{key="notification:default",label=Tr("Default sound")}}
    for _,entry in ipairs(notificationOrder[kind] or {})do
        out[#out+1]={key=entry.key,label=entry.label}
    end
    AppendShared(out)
    if selected and not A.IsNotificationAvailable(kind,selected) then
        out[#out+1]={key=selected,label=(SharedName(selected) or selected).." ("..Tr("Unavailable")..")"}
    end
    return out
end

-- Selection history is session-only and isolated from samples.
-- The settings owner stores stable IDs; no playback, timers or media handles here.
local lastLive,lastPreview={},{}
function A.SelectSound(key,preview,isAvailable)
    local fallback=Settings.Get(key)
    local list,random=Settings.GetSoundFavorites(key)
    if not random then return fallback end
    local history=preview and lastPreview or lastLive
    local valid,alternate={},{}
    for _,value in ipairs(list)do
        if isAvailable(value) then
            valid[#valid+1]=value
            if value~=history[key] then alternate[#alternate+1]=value end
        end
    end
    local pool=#alternate>0 and alternate or valid
    return #pool>0 and pool[math.random(#pool)] or fallback
end
function A.RememberSound(key,value,preview)
    local history=preview and lastPreview or lastLive
    if key then history[key]=value end
end
local countdownSelections={}
function A.ResetCountdownSelection(preview,world)
    local owner=preview and (world and "countdownPreview" or "preview") or "countdown"
    countdownSelections[owner]=nil
end
function A.GetRecordNotificationChoices(selected)
    local out={{key="achievement",label="Achievement chime (default)"},
        {key="promotion",label="Rank promotion"},{key="update",label="Update chime"},{key="silent",label="No sound"}}
    AppendShared(out)
    if SharedName(selected) and not SharedPath(selected) then
        out[#out+1]={key=selected,label=SharedName(selected).." (unavailable)"}
    end
    return out
end
function A.GetBoundarySoundChoices(selected)
    local out={{key="builtin:warning",label="Blizzard warning (default)"}}
    AppendShared(out)
    if SharedName(selected) and not SharedPath(selected) then
        out[#out+1]={key=selected,label=SharedName(selected).." (unavailable)"}
    end
    return out
end
function A.ResolveRecordNotificationSound(key) return SharedPath(key) end
function A.GetSharedSoundCount() return #SharedChoices() end
function A.IsAvailable(key)
    RefreshCatalog()
    return available[key]~=nil or SharedPath(key)~=nil
end
function A.GetChoices(selected)
    RefreshCatalog()
    local out={}
    for _,g in ipairs(groups) do
        out[#out+1]={key=g.key,label=g.label.." ("..#g.packs..")",heading=true}
        for _,p in ipairs(g.packs) do
            out[#out+1]={key=p.key,label=p.label,displayLabel=p.displayLabel,group=p.group}
        end
    end
    AppendShared(out)
    if selected and selected~="builtin:tick" and not A.IsAvailable(selected) then
        out[#out+1]={key=selected,label=(SharedName(selected) or selected:gsub("^pack:","")).." (unavailable)"}
    end
    return out
end
function A.IsFightAvailable(key)
    RefreshCatalog()
    return fightPacks[key]~=nil or SharedPath(key)~=nil
end
function A.GetFightChoices(selected)
    RefreshCatalog()
    local out={}
    local cats,order={},{}
    for _,p in ipairs(fightOrder) do
        if not cats[p.category] then cats[p.category]={};order[#order+1]=p.category end
        local list=cats[p.category];list[#list+1]=p
    end
    for i,category in ipairs(order) do
        local group="fightgroup:"..i
        out[#out+1]={key=group,label=category,heading=true}
        for _,p in ipairs(cats[category]) do
            out[#out+1]={key=p.key,label=p.label,group=group,displayLabel=p.label}
        end
    end
    AppendShared(out)
    if selected and selected~="builtin:tick" and not A.IsFightAvailable(selected) then
        local name=SharedName(selected)
        out[#out+1]={key=selected,label=name and (name.." (unavailable)") or (selected=="fight:mortal_kombat" and "Mortal Kombat" or selected:gsub("^fight:","")).." (pack unavailable)"}
    end
    return out
end
function A.IsResultAvailable(kind,key)
    RefreshCatalog()
    return resultPacks[kind]~=nil and (resultPacks[kind][key]~=nil or SharedPath(key)~=nil)
end
function A.GetResultChoices(kind,selected)
    RefreshCatalog()
    local out={}
    local choices=resultOrder[kind] or {}
    if #choices>0 then
        local group="result:"..kind
        out[#out+1]={key=group,label=kind=="victory" and "Victory sounds" or "Defeat sounds",heading=true}
        for _,p in ipairs(choices) do out[#out+1]={key=p.key,label=p.label,group=group,displayLabel=p.label} end
    end
    AppendShared(out)
    if selected and selected~="builtin:tick" and not A.IsResultAvailable(kind,selected) then
        local name=SharedName(selected) or selected:gsub("^"..kind..":",""):gsub("^(%a+)(%d+)$","%1 %2")
        out[#out+1]={key=selected,label=name.." (unavailable)"}
    end
    return out
end
function A.GetResultSoundCounts()
    RefreshCatalog()
    return #resultOrder.victory,#resultOrder.defeat
end
local owners={"countdown","fight","victory","defeat","boundary","preview","countdownPreview","resultPreview"}
local boundaryTimer,boundaryOwner
function A.Stop(which,fade)
    if boundaryTimer and (not which or which==boundaryOwner) then
        boundaryTimer:Cancel();boundaryTimer,boundaryOwner=nil,nil
    end
    if which then
        for _,owner in ipairs(owners)do if owner==which then Audio.Stop(which,fade);break end end
    else
        for _,owner in ipairs(owners)do Audio.Stop(owner)end
    end
end
local function PlayPath(path,channel,owner,seconds)
    if not path then return false end
    return Audio.Play(owner,PlaySoundFile,path,channel,seconds)
end
-- Resolve the saved selection first; unavailable providers retain their saved
-- key, but play the category default when the bundled catalogue has it.
local function ResolveCue(map,setting,key)
    local shared=SharedPath(key)
    local choice=map[key]
    if not shared and not choice then
        key=Settings.GetDefault(setting)
        choice=map[key]
    end
    return key,choice,shared
end
local function BeginStage(preview,owner)
    if preview and not Audio.CanPlay(owner) then return false end
    A.Stop(preview and owner or "preview")
    if not preview then A.Stop("countdown");A.Stop("fight") end
    return true
end
function A.PlayBoundary(preview)
    -- Warnings have their own bounded lane: never cut an important duel
    -- sound just to play a boundary cue, or let a preview interrupt either.
    if Settings.Get("boundaryEnabled")~=true or Settings.Get("boundarySound")~=true then return false end
    if preview and not Audio.CanPlay("preview") then return false end
    if not C_Timer or type(C_Timer.NewTimer)~="function" then return false end
    local key=Settings.Get("boundarySoundPack")
    local path=SharedPath(key)
    local builtin=key=="builtin:warning" and SOUNDKIT and SOUNDKIT.RAID_WARNING
    if not path and not builtin then return false end
    if preview then A.Stop("preview") end
    local owner=preview and "preview" or "boundary"
    local played
    if path then played=PlayPath(path,"SFX",owner,5)
    else played=Audio.Play(owner,PlaySound,builtin,"SFX",5) end
    if played then
        if boundaryTimer then boundaryTimer:Cancel() end
        local timer
        timer=C_Timer.NewTimer(5,function()
            if boundaryTimer==timer then boundaryTimer,boundaryOwner=nil,nil;A.Stop(owner) end
        end)
        boundaryTimer,boundaryOwner=timer,owner
    end
    return played
end
function A.Play(stage,preview,context,world)
    local owner=preview and (world and "countdownPreview" or "preview") or "countdown"
    if not BeginStage(preview,owner) then return false end
    if stage~=1 and stage~=2 and stage~=3 then return false end
    if not Settings.GetCountdown(context,"duelCountdownVisual") or not Settings.GetCountdown(context,"duelCountdownSounds") then return false end
    RefreshCatalog()
    local setting=Settings.CountdownKey(context,"duelCountdownSoundPack")
    local selection=countdownSelections[owner]
    if not selection or selection.setting~=setting or stage>=selection.stage then
        selection={setting=setting,key=A.SelectSound(setting,preview,A.IsAvailable)}
        countdownSelections[owner]=selection
    end
    selection.stage=stage
    local key,choice,shared=ResolveCue(available,setting,selection.key)
    local path=shared or (choice and choice.folder..stage..".ogg")
    local played=PlayPath(path,Settings.GetCountdown(context,"duelCountdownAudioChannel") or "SFX",owner,1)
    if played then A.RememberSound(setting,key,preview) end
    return played
end
function A.PlayFight(preview,context,world)
    local owner=preview and (world and "countdownPreview" or "preview") or "fight"
    if not BeginStage(preview,owner) then return nil end
    if not Settings.GetCountdown(context,"duelCountdownVisual") or not Settings.GetCountdown(context,"duelFightSounds") then return nil end
    RefreshCatalog()
    local setting=Settings.CountdownKey(context,"duelFightSoundPack")
    local key,choice,shared=ResolveCue(fightPacks,setting,A.SelectSound(setting,preview,A.IsFightAvailable))
    -- SharedMedia supplies no duration metadata. Keep the existing bounded
    -- stage timer and allow up to five seconds for an arbitrary clip.
    local duration=shared and 4.95 or choice and choice.duration or .5
    if PlayPath(shared or (choice and choice.path),Settings.GetCountdown(context,"duelFightAudioChannel") or "SFX",owner,duration+.05) then
        A.RememberSound(setting,key,preview)
        return duration
    end
end
function A.PlayResult(which,preview,world)
    if not resultPacks[which] then return false end
    local prefix=which=="victory" and "duelVictory" or "duelDefeat"
    if Settings.Get("duelResultVisual")~=true or Settings.Get(prefix.."Sounds")~=true then return false end
    RefreshCatalog()
    local setting=prefix.."SoundPack"
    local key,choice,shared=ResolveCue(resultPacks[which],setting,A.SelectSound(setting,preview,function(v)return A.IsResultAvailable(which,v)end))
    local owner=preview and (world and "resultPreview" or "preview") or which
    if preview and not Audio.CanPlay(owner) then return false end
    A.Stop(preview and owner or "preview")
    -- A standalone sample gets the complete bundled recording plus a
    -- small cleanup margin. World result sound remains owned by the
    -- presentation's existing fade/exit, not by a fixed audio cutoff.
    local seconds=choice and choice.duration+.25 or 5.85
    local played=PlayPath(shared or (choice and choice.path),
        Settings.Get(prefix.."AudioChannel") or "SFX",owner,seconds)
    if played then A.RememberSound(setting,key,preview) end
    return played
end
-- Never preempt a live cue. The normal cue functions can preempt this sample.
function A.PreviewCue(which,state,context)
    if type(InCombatLockdown)~="function" then return false end
    local ok,locked=pcall(InCombatLockdown)
    if not ok or (issecretvalue and issecretvalue(locked)) or locked~=false then return false end
    local d=ns.DuelDetection and ns.DuelDetection.GetSnapshot()
    if not d or d.state~="idle" or d.active or d.challenge then return false end
    if not Audio.CanPlay("preview") then return false end
    if which=="countdown" then return A.Play(state==1 and 1 or state==2 and 2 or 3,true,context)
    elseif which=="fight" then return A.PlayFight(true,context)~=nil
    elseif which=="victory" or which=="defeat" then return A.PlayResult(which,true)
    elseif which=="boundary" then return A.PlayBoundary(true)
    elseif which=="notification" and ns.Notifications and ns.Notifications.GetPreviewSoundPath then
        local path,duration,setting,key=ns.Notifications.GetPreviewSoundPath(state)
        if path then
            A.Stop("preview")
            local played=PlayPath(path,"SFX","preview",duration or 10)
            if played then A.RememberSound(setting,key,true) end
            return played
        end
    end
    return false
end
function A.GetDiagnosticResources()
    local handles=0
    for _,owner in ipairs(owners)do if Audio.HasHandle(owner)then handles=handles+1 end end
    return {handles=handles,timers=boundaryTimer and 1 or 0}
end

-- Inspect the bundled catalogue, not inferred file playback. A damaged
-- installation leaves SharedMedia choices usable; missing bundled defaults are silent.
function A.GetPackStatus()
    RefreshCatalog()
    local countdown=0
    for _,group in ipairs(groups) do countdown=countdown+#group.packs end
    local fight=#fightOrder
    local manifest=ns.SoundPacks
    if type(manifest)~="table" or manifest.version~=1 then
        return "invalid",countdown,fight,"Bundled sound manifest missing or invalid"
    end
    if countdown>0 and fight>0 and #resultOrder.victory>0 and #resultOrder.defeat>0 then
        return "ready",countdown,fight,"Bundled sound catalogue detected"
    end
    return "partial",countdown,fight,"Bundled sound catalogue incomplete"
end
