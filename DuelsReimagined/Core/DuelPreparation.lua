local _,ns=...
-- Advisory, personal-only preparation. No network, casts, inventory writes or
-- competitive state. Scan only during an explicit check or selected duel target.
local P={};ns.DuelPreparation=P
local S,R=ns.Settings,ns.PreparationRules
local D=ns.DuelReadiness
local identityCache,recoveredID
local Safety=ns.RuntimeSafety
local function Secret(v)return not Safety.Accessible(v)end
local Read=Safety.ReadFive
local function Value(fn,...)
    local ok,v=Read(fn,...);if ok then return v end
end
local function Num(v)if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end end
local function Safe()
    if not ns.Client.IsSupported() or S.Get("prepEnabled")~=true or Value(InCombatLockdown)~=false then return false end
    if Value(UnitIsDeadOrGhost,"player")~=false or Value(IsInInstance)~=false then return false end
    if UnitInVehicle and Value(UnitInVehicle,"player")~=false then return false end
    if UnitAffectingCombat and Value(UnitAffectingCombat,"player")~=false then return false end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive() then return false end
    local s=ns.DuelDetection.GetSnapshot()
    return s and s.scope=="LOCAL" and s.state=="idle" and not s.active and not s.challenge
end
P.Safe=Safe
local function Class()
    local ok,_,class=Read(UnitClass,"player")
    return ok and type(class)=="string" and class or nil
end
local function Spec()
    local i=Value(GetSpecialization)
    if type(i)=="number" and i>0 then return Value(GetSpecializationInfo,i) end
end
local function Known(id)
    if Value(IsPlayerSpell,id)==true or Value(IsSpellKnown,id)==true then return true end
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if bank~=nil and C_SpellBook and Value(C_SpellBook.IsSpellKnown,id,bank)==true then return true end
    return false
end
local function Spell(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local v=Value(C_Spell.GetSpellInfo,id)
        if type(v)=="table" then
            local ok,name,icon=Read(function()return v.name,v.iconID end)
            if ok and type(name)=="string" then return name,icon end
        end
    end
    local ok,name,_,icon=Read(GetSpellInfo,id)
    if ok and type(name)=="string" then return name,icon end
end
local function Learned(ids)
    for i=#ids,1,-1 do
        if Known(ids[i]) then
            local name,icon=Spell(ids[i])
            if name then return ids[i],name,icon end
        end
    end
end
-- Deduplicate known ranks by their native spell name. Rule IDs are
-- ordered low to high within each spell family, not across alternatives.
local function ChoiceSpells(ids)
    local out,byName={},{}
    for _,id in ipairs(ids) do
        if Known(id) then
            local name,icon=Spell(id)
            if name then
                local slot=byName[name]
                if not slot then slot=#out+1;byName[name]=slot end
                out[slot]={id=id,name=name,icon=icon}
            end
        end
    end
    return out
end
-- Read only complete, accessible helpful aura lists. Nil after a guarded
-- query is not evidence that a buff is absent. No secret-value bypass.
local function Auras()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and Value(C_Secrets.ShouldAurasBeSecret)~=false then return nil,nil,nil,"aura_restricted" end
    local ids,names,expires={}, {},{}
    local function Remember(id,name,expiration)
        ids[id]=true;names[name]=true
        local value=Num(expiration) or false
        expires[id]=value
        if expires[name]==nil then expires[name]=value
        elseif type(expires[name])~="number" or type(value)~="number" or expires[name]<=0 or value<=0 then expires[name]=false
        else expires[name]=math.max(expires[name],value)end
    end
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i=1,80 do
            local ok,a=Read(C_UnitAuras.GetAuraDataByIndex,"player",i,"HELPFUL")
            if not ok then return nil end
            if a==nil then return ids,names,expires end
            if type(a)~="table" then return nil end
            local readable,id,name=Read(function()return a.spellId,a.name end)
            if not readable or type(id)~="number" or type(name)~="string" then return nil end
            local readableTime,expiration=Read(function()return a.expirationTime end)
            Remember(id,name,readableTime and expiration or nil)
        end
    elseif UnitAura then
        for i=1,80 do
            local ok,name,_,_,_,_,expiration,_,_,_,id=pcall(UnitAura,"player",i,"HELPFUL")
            if not ok or Secret(name) or Secret(id) then return nil end
            if name==nil then return ids,names,expires end
            if type(name)~="string" or type(id)~="number" then return nil end
            Remember(id,name,not Secret(expiration) and expiration or nil)
        end
    end
    return nil
end
local function HasAura(ids,names,candidates,expires)
    if not ids then return nil end
    local found,latest,unknown
    for _,id in ipairs(candidates)do
        if ids[id]then
            found=true
            local expiration=expires and expires[id]
            if type(expiration)~="number" or expiration<=0 then unknown=true
            else latest=math.max(latest or 0,expiration)end
        else
            local name=Spell(id)
            if name and names[name]then
                found=true
                local expiration=expires and expires[name]
                if type(expiration)~="number" or expiration<=0 then unknown=true
                else latest=math.max(latest or 0,expiration)end
            end
        end
    end
    if found then return true,not unknown and latest or nil end
    return false
end
local function Percent(fn,maxfn,...)
    local a,b=Num(Value(fn,...)),Num(Value(maxfn,...))
    if a and b and b>0 and a>=0 then return math.floor(math.min(100,a/b*100)+.5) end
end
local function Durability()
    local lowest,unknown
    for slot=1,18 do
        local ok,a,b=Read(GetInventoryItemDurability,slot)
        if not ok then unknown=true
        elseif Num(a) and Num(b) and b>0 then
            local p=math.floor(math.max(0,math.min(100,a/b*100))+.5)
            if not lowest or p<lowest then lowest=p end
        end
    end
    -- A readable worn item proves a warning. Unknown slots never prove ready.
    if lowest and lowest<25 then return lowest end
    if not unknown then return lowest end
end
function P.ChecksForClass()
    local out={}
    local class=Class()
    for _,r in ipairs(R.ForClient(ns.Client.Kind())) do
        if r.class==class then out[r.key]=true end
    end
    return out
end
-- Only carried consumables can coat a weapon. A recipe is not a coating.
local function CarriedPoisons()
    local items={}
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    local info=C_Item and C_Item.GetItemInfo or GetItemInfo
    local usable=C_Item and C_Item.IsUsableItem or IsUsableItem
    for _,family in ipairs(R.poisonItems) do
        for i=#family,1,-1 do
            local id=family[i]
            local n=Num(Value(count,id,false))
            if n and n>0 and (not usable or Value(usable,id)==true) then
                local name=Value(info,id)
                if type(name)=="string" then
                    local icon=Value(C_Item and C_Item.GetItemIconByID or GetItemIcon,id)
                    items[#items+1]={id=id,name=name,icon=icon}
                    break
                end
            end
        end
    end
    return items
end
function P.Evaluate()
    local rows,states,unknownReasons={},{},{}
    local now=Num(Value(GetTime))
    local nextDeadline
    local function Schedule(at)
        if now and Num(at) and at>now then nextDeadline=math.min(nextDeadline or at,at)end
    end
    local function Add(key,ok,title,detail,icon,id,unit,extra,deadline,presentation,unknownReason)
        if not extra and S.Get(key)~=true then return end
        states[key]=ok==nil and "unknown" or ok and "ready" or "warning"
        unknownReasons[key]=ok==nil and (unknownReason or "value_unreadable") or nil
        if ok==false then
            if id and D and now then
                local allowed,why,at=D.Action(id,now);Schedule(at)
                if not allowed then
                    id=nil;detail=why or detail;deadline=at
                    if why and presentation then presentation.detailKey=nil;presentation.detailArg=nil end
                end
            end
            rows[#rows+1]={key=key,title=title,detail=detail,icon=icon,spell=id,unit=unit,deadline=deadline,presentation=presentation}
        end
    end
    local function SpellChoice(key,spell,category)
        local allowed,why,at=true,nil,nil
        if D and now then allowed,why,at=D.Action(spell.id,now);Schedule(at) end
        return {key=key..":"..spell.id,title=spell.name,icon=spell.icon,
            spell=allowed and spell.id or nil,unit="player",choice=true,category=category,
            detail=allowed and "Click to cast" or why or "Prepare manually",
            deadline=at,presentation={titleNative=true}}
    end
    local function AddChoice(r,title,detail,icon,presentation)
        local spells=ChoiceSpells(r.ids)
        if #spells==1 then
            Add(r.key,false,title,detail,icon,spells[1].id,"player",nil,nil,presentation)
        else
            Add(r.key,false,title,detail,icon,nil,nil,nil,nil,presentation)
            local row=rows[#rows]
            if #spells==0 or not row or row.key~=r.key then return end
            row.choices={}
            for _,spell in ipairs(spells) do
                row.choices[#row.choices+1]=SpellChoice(r.key,spell)
            end
        end
    end
    if S.Get("prepHealth")==true then
        local h=Percent(UnitHealth,UnitHealthMax,"player")
        Add("prepHealth",h and h>=90,"Low health",h and h.."% health",135953,nil,nil,nil,nil,{detailKey="%d%% health",detailArg=h})
    end
    if S.Get("prepMana")==true and Value(UnitPowerType,"player")==0 then
        local m=Percent(UnitPower,UnitPowerMax,"player",0)
        Add("prepMana",m and m>=80,"Low mana",m and m.."% mana",136075,nil,nil,nil,nil,{detailKey="%d%% mana",detailArg=m})
    end
    if S.Get("prepDurability")==true then
        local d=Durability()
        Add("prepDurability",d and d>=25,"Low durability",d and d.."% lowest equipped item",136241,nil,nil,nil,nil,{detailKey="%d%% lowest equipped item",detailArg=d})
    end
    local class,spec=Class(),Spec()
    local ids,names,expires,aurasRead,auraReason
    local poisons
    local function Group()
        if not poisons then poisons={missing=0,choices={},refresh={},parts={}} end
        return poisons
    end
    local function RetailPoisons(rule)
        -- A spec can replace a base poison. Only count the current form.
        local current={}
        for _,id in ipairs(rule.ids) do
            local override=Num(Value(C_Spell and C_Spell.GetOverrideSpell,id))
            current[#current+1]=override and override>0 and override or id
        end
        local learned=ChoiceSpells(current)
        if #learned==0 then return end
        if not aurasRead then ids,names,expires,auraReason=Auras();aurasRead=true end
        if not ids then
            Add(rule.key,nil,nil,nil,nil,nil,nil,nil,nil,nil,auraReason or "aura_unreadable")
            return
        end
        local group=Group()
        local active,available,expiring=0,{},false
        for _,spell in ipairs(learned) do
            local has,at=HasAura(ids,names,{spell.id},expires)
            if has then
                active=active+1
                if now and at and at>now then
                    Schedule(at-now>60 and at-60 or at)
                    if at-now<=60 then
                        expiring=true
                        group.refresh[#group.refresh+1]=SpellChoice(rule.key,spell,rule.label)
                    end
                end
            else available[#available+1]=spell end
        end
        local slots=Known(R.extraPoisonTalent) and 2 or 1
        local missing=math.max(0,math.min(slots,#learned)-active)
        states[rule.key]=(missing>0 or expiring) and "warning" or "ready"
        if missing==0 then return end
        group.missing=group.missing+missing
        group.parts[#group.parts+1]={label=rule.label,count=missing}
        for _,spell in ipairs(available) do
            group.choices[#group.choices+1]=SpellChoice(rule.key,spell,rule.label)
        end
    end
    local function ForeverPoisons(rule)
        local hands,refresh={},{}
        local info=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        local unknown=false
        for slot=16,17 do
            local ok,item=Read(GetInventoryItemID,"player",slot)
            if not ok then unknown=true
            elseif item then
                local readable,_,_,_,loc=Read(info,item)
                if not readable or not loc then unknown=true
                elseif loc=="INVTYPE_WEAPON" or loc=="INVTYPE_WEAPONMAINHAND" or loc=="INVTYPE_WEAPONOFFHAND" then
                    local has,left=D.WeaponEnchant(slot==17)
                    if has==false then hands[#hands+1]=slot
                    elseif has==nil then unknown=true
                    elseif now and left and left>0 then
                        Schedule(now+(left>60 and left-60 or left))
                        if left<=60 then refresh[#refresh+1]=slot end
                    end
                end
            end
        end
        if #hands==0 and #refresh==0 then
            if unknown then Add(rule.key,nil) else Group();Add(rule.key,true) end
            return
        end
        local items=CarriedPoisons()
        if #items==0 and not Learned(rule.ids) then return end
        local group=Group()
        group.missing=#hands
        group.items=true
        local choices=#hands>0 and group.choices or group.refresh
        for _,slot in ipairs(#hands>0 and hands or refresh) do
            local label=slot==16 and "Main hand" or "Off hand"
            group.parts[#group.parts+1]={label=label}
            for _,item in ipairs(items) do
                choices[#choices+1]={key=rule.key..":"..slot..":"..item.id,choice=true,
                    item=item.id,slot=slot,title=item.name,icon=item.icon,detail=label,
                    presentation={titleNative=true}}
            end
        end
        states[rule.key]="warning"
    end
    for _,r in ipairs(R.ForClient(ns.Client.Kind())) do
        if r.class==class and (not r.spec or spec==r.spec) and (not r.specs or r.specs[spec]) and S.Get(r.key)==true then
            if r.kind=="poison" then RetailPoisons(r)
            elseif r.kind=="poisonItem" then ForeverPoisons(r)
            else
                local id,name,icon=Learned(r.ids)
                if id then
                    if r.kind=="aura" or r.kind=="choiceAura" then
                        if not aurasRead then ids,names,expires,auraReason=Auras();aurasRead=true end
                        local has,expiration=HasAura(ids,names,r.auras or r.ids,expires)
                        local expiring=has==true and now and expiration and expiration>now and expiration-now<=60
                        if expiration and now and expiration>now then
                            Schedule(expiration-now>60 and expiration-60 or expiration)
                        end
                        if expiring then
                            Add(r.key,false,name.." expiring","Refresh before dueling",icon,r.kind=="aura" and id or nil,r.kind=="aura" and "player" or nil,false,expiration,{titleKey="%s expiring",titleArg=name})
                        else
                            local title=r.label or name.." missing"
                            local detail=r.detail or "Prepare your character"
                            local presentation=not r.label and {titleKey="%s missing",titleArg=name} or nil
                            if has==false and r.kind=="choiceAura" then
                                AddChoice(r,title,detail,icon,presentation)
                            else
                                Add(r.key,has,title,detail,icon,r.kind=="aura" and id or nil,r.kind=="aura" and "player" or nil,nil,nil,presentation,auraReason or "aura_unreadable")
                            end
                        end
                    elseif r.kind=="weapon" then
                        local equipped=Value(GetInventoryItemID,"player",16)
                        if type(equipped)=="number" then
                            local has,left
                            if D then has,left=D.WeaponEnchant()else local ok,v=Read(GetWeaponEnchantInfo);if ok then has=v end end
                            if has==true and now and left and left>0 then
                                Schedule(now+(left>60 and left-60 or left))
                                if left<=60 then Add(r.key,false,"Weapon enhancement expiring","Refresh before dueling",icon,nil,nil,false,now+left)
                                else Add(r.key,true)end
                            elseif type(has)=="boolean" then Add(r.key,has,"Main-hand enhancement missing","Apply your preferred poison or imbue",icon)end
                        elseif equipped==nil and type(GetInventoryItemID)=="function" then
                            -- Absence is asserted only from a successful readable slot query.
                            local ok,item=Read(GetInventoryItemID,"player",16)
                            if ok and item==nil then Add(r.key,false,"Main-hand weapon missing","Equip your weapon",icon)end
                        end
                    elseif r.kind=="pet" then
                        local exists=Value(UnitExists,"pet")
                        local dead=exists==true and Value(UnitIsDeadOrGhost,"pet")
                        if exists==false then Add(r.key,false,"Pet not active","Summon your preferred pet",icon)
                        elseif exists==true and dead==true then
                            local revive=r.revive and Known(r.revive) and r.revive or nil
                            Add(r.key,false,"Pet needs reviving","Revive your pet",revive and select(2,Spell(revive)) or icon,revive,nil)
                        elseif exists==true and dead==false then
                            Add(r.key,true)
                            local hp=Percent(UnitHealth,UnitHealthMax,"pet")
                            Add("prepPetHealth",hp and hp>=90,"Low pet health",hp and hp.."% health",icon,nil,nil,true,nil,{detailKey="%d%% health",detailArg=hp})
                        end
                    end
                end
            end
        end
    end
    if poisons then
        local choices=poisons.missing>0 and poisons.choices or poisons.refresh
        local needed=poisons.missing>0 or #choices>0 or poisons.items
        local title=poisons.missing>0 and "Missing poisons: %d" or "Poison expiring"
        if needed then
            local row={key="prepPoisons",title=title,detail="Choose a poison",parts=poisons.parts,
                icon=choices[1] and choices[1].icon or 132273,missing=poisons.missing}
            if poisons.missing>0 then row.presentation={titleKey=title,titleArg=poisons.missing} end
            if #choices>0 then row.choices=choices else row.detail="No usable poison in bags" end
            rows[#rows+1]=row
        else states.prepPoisons="ready" end
    end
    if D and now then
        local client=ns.Client.Kind()
        if not identityCache or identityCache.class~=class or identityCache.spec~=spec or identityCache.client~=client then
            local families=D.Families(client,class)
            local overrides,discovered=D.Overrides(families)
            identityCache={class=class,spec=spec,client=client,candidates=D.Candidates(families,overrides,Learned,discovered)}
        end
        for _,ability in ipairs(identityCache.candidates)do
            local state,at,why=D.SpellState(ability.id,now);Schedule(at)
            local key="readiness:"..ability.id
            if state=="recovering" then
                Add(key,false,ability.name,ability.role.." • Recovering",ability.icon,nil,nil,true,at,{titleNative=true,detailKey="%s • Recovering",detailArg=ability.role,detailAuthored=true})
            else Add(key,state=="ready" and true or nil,nil,nil,nil,nil,nil,true,nil,nil,why)end
        end
        for _,item in ipairs(D.Trinkets(now))do
            Schedule(item.deadline)
            Add("readiness:trinket:"..item.slot,item.ready,"PvP escape trinket","Recovering",item.icon,nil,nil,true,item.deadline)
        end
    end
    return rows,states,nextDeadline,unknownReasons
end
local events=CreateFrame("Frame")
local active,mode,requestTimer,scanTimer,clearTimer,rows,states,cleared=false,nil,nil,nil,nil,{}, {},{}
local listener
local lastUnknown={}
local readinessTimer
local Scan
local function EndRecovery()
    if mode~="recovery" then return end
    local s=ns.DuelDetection.GetSnapshot()
    recoveredID=s and s.last and s.last.id
    mode=nil
end
local RESOLVED_DURATION=2
function P.ResolvedRemaining(v)
    local now=Num(Value(GetTime))
    return now and v and Num(v.expiresAt) and math.max(0,v.expiresAt-now) or 0
end
local function Cancel(t)if t then t:Cancel() end end
local function Notify()if listener then listener() end end
local function Clear()
    Cancel(scanTimer);scanTimer=nil;Cancel(clearTimer);clearTimer=nil;Cancel(readinessTimer);readinessTimer=nil
    identityCache=nil;rows,states,cleared={},{},{};lastUnknown={}
end
local function Signature(list)
    local s={}
    for _,r in ipairs(list) do
        for _,part in ipairs(r.parts or {}) do s[#s+1]=part.label..tostring(part.count) end
        s[#s+1]=r.key..":"..tostring(r.missing)..":"..tostring(r.detail)..":"..tostring(r.spell)..":"..tostring(r.deadline)
        for _,c in ipairs(r.choices or {}) do
            s[#s+1]=c.key..":"..tostring(c.detail)..":"..tostring(c.spell)..":"..tostring(c.deadline)
        end
    end
    return table.concat(s,"|")
end
-- One expiry timer for all confirmed rows. A later buff or unrelated
-- health update cannot erase an earlier confirmation or restart its hold.
local function ArmResolvedExpiry()
    Cancel(clearTimer);clearTimer=nil
    if #cleared==0 then return end
    if not C_Timer or type(C_Timer.NewTimer)~="function" then cleared={};return end
    local soonest
    for _,r in ipairs(cleared) do
        local remaining=P.ResolvedRemaining(r)
        soonest=soonest and math.min(soonest,remaining) or remaining
    end
    clearTimer=C_Timer.NewTimer(math.max(.01,soonest),function()
        clearTimer=nil
        if not active or not Safe() then P.Stop();Notify();return end
        local keep={}
        for _,r in ipairs(cleared) do
            if P.ResolvedRemaining(r)>0 and states[r.key]=="ready" then keep[#keep+1]=r end
        end
        cleared=keep;ArmResolvedExpiry()
        if mode=="recovery" and #rows==0 and #cleared==0 then EndRecovery();P.Stop()end
        Notify()
    end)
end
Scan=function(animate)
    local nextRows,nextStates,deadline,nextUnknown=P.Evaluate()
    Cancel(readinessTimer);readinessTimer=nil
    local now=Num(Value(GetTime))
    if mode=="recovery" and now then
        local s=ns.DuelDetection.GetSnapshot();local ended=s and s.last and Num(s.last.endedAt)
        if not ended or now>=ended+300 then EndRecovery();P.Stop();return true end
        deadline=math.min(deadline or ended+300,ended+300)
    end
    if active and now and C_Timer and C_Timer.NewTimer and deadline and deadline>now then
        readinessTimer=C_Timer.NewTimer(math.max(.1,deadline-now+.1),function()
            readinessTimer=nil
            if not active or not Safe() then P.Stop();Notify();return end
            Scan(true);Notify()
        end)
    end
    local changed=Signature(nextRows)~=Signature(rows)
    local keep={}
    local resolutionChanged=false
    for _,r in ipairs(cleared) do
        if nextStates[r.key]=="ready" and P.ResolvedRemaining(r)>0 then keep[#keep+1]=r
        else resolutionChanged=true end
    end
    local now=Num(Value(GetTime))
    if animate and changed and now and C_Timer and type(C_Timer.NewTimer)=="function" then
        for _,r in ipairs(rows) do
            if nextStates[r.key]=="ready" then
                keep[#keep+1]={key=r.key,title=r.title,icon=r.icon,resolved=true,expiresAt=now+RESOLVED_DURATION,presentation=r.presentation}
                resolutionChanged=true
            end
        end
    end
    rows,states,cleared=nextRows,nextStates,keep;lastUnknown=nextUnknown
    if mode=="recovery" and #rows==0 and #cleared==0 then
        EndRecovery();P.Stop()
    end
    if resolutionChanged then ArmResolvedExpiry() end
    return changed or resolutionChanged
end
function P.SetListener(fn) listener=fn end
function P.Mode()return mode end
function P.RecoveryWanted()
    if not Safe() then return false end
    local s=ns.DuelDetection.GetSnapshot()
    local last=s and s.last
    local now=Num(Value(GetTime))
    return last and last.id~=nil and last.id~=recoveredID and last.finishObserved==true
        and now and Num(last.endedAt) and now>=last.endedAt and now-last.endedAt<=300 or false
end
function P.BeginRecovery()
    if not mode and P.RecoveryWanted() then
        mode="recovery"
        if active then Scan(false)end
    end
end
function P.IsLive()return active and mode~="preview" and Safe() end
function P.Stop()
    active=false;mode=nil;Cancel(requestTimer);requestTimer=nil
    events:UnregisterAllEvents();Clear()
end
local eventList={"UNIT_AURA","UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_POWER_UPDATE","UNIT_MAXPOWER","UNIT_DISPLAYPOWER","UNIT_PET","PET_BAR_UPDATE","PLAYER_EQUIPMENT_CHANGED","UPDATE_INVENTORY_DURABILITY","UNIT_INVENTORY_CHANGED","SPELLS_CHANGED","PLAYER_SPECIALIZATION_CHANGED","CHARACTER_POINTS_CHANGED","PLAYER_TALENT_UPDATE","UPDATE_SHAPESHIFT_FORM","SPELL_UPDATE_COOLDOWN","SPELL_UPDATE_CHARGES","SPELL_UPDATE_USABLE","BAG_UPDATE_COOLDOWN","BAG_UPDATE_DELAYED","COOLDOWN_VIEWER_DATA_LOADED","COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED","PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD"}
function P.SetContext(want)
    if not want or not Safe() then P.Stop();return end
    if mode=="preview" then
        active=false;events:UnregisterAllEvents();Clear()
        pcall(events.RegisterEvent,events,"PLAYER_REGEN_DISABLED")
        pcall(events.RegisterEvent,events,"PLAYER_ENTERING_WORLD")
        return
    end
    if not active then
        active=true
        for _,e in ipairs(eventList) do pcall(events.RegisterEvent,events,e) end
        if ns.Client.Kind()=="forever" and Class()=="ROGUE" then
            pcall(events.RegisterEvent,events,"GET_ITEM_INFO_RECEIVED")
        end
        Scan(false)
    end
end
function P.GetRows()
    if mode=="preview" then return {
        {key="sampleBuff",title="Inner Fire missing",detail="Sample spell — no casting",icon=135926},
        {key="sampleGear",title="Low durability",detail="18% — sample",icon=136241}},2 end
    local out={}
    for _,r in ipairs(rows) do out[#out+1]=r end
    for _,r in ipairs(cleared) do out[#out+1]=r end
    return out,#rows
end
function P.Request(sample)
    if not Safe() then return false,"Finish combat or your duel first; enable preparation checks." end
    if not ns.DuelHUD or not ns.DuelHUD.GetRegularNotificationAnchor():IsShown() or ns.DuelHUD.IsFolded() then return false,"Show and unfold the Duel Widget first." end
    if sample and mode=="preview" then P.Stop();Notify();return true end
    P.Stop();mode=sample and "preview" or "manual"
    if C_Timer and C_Timer.NewTimer then
        requestTimer=C_Timer.NewTimer(sample and 30 or 12,function()requestTimer=nil;mode=nil;active=false;events:UnregisterAllEvents();Clear();Notify()end)
    end
    Notify();return true
end
function P.Refresh()
    if not Safe() then P.Stop()
    elseif active then Scan(false) end
    Notify()
end
events:SetScript("OnEvent",function(_,event,unit)
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_ENTERING_WORLD" or not Safe() then P.Stop();Notify();return end
    if event=="GET_ITEM_INFO_RECEIVED" then
        local item=Num(Safety.Plain(unit))
        local relevant=false
        for _,family in ipairs(R.poisonItems) do
            for _,id in ipairs(family) do if id==item then relevant=true;break end end
            if relevant then break end
        end
        if not relevant then return end
    end
    if event:sub(1,5)=="UNIT_" and unit~="player" and unit~="pet" then return end
    if event=="SPELLS_CHANGED" or event=="PLAYER_SPECIALIZATION_CHANGED" or event=="PLAYER_TALENT_UPDATE"
        or event=="CHARACTER_POINTS_CHANGED" or event=="COOLDOWN_VIEWER_DATA_LOADED" or event=="COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED" then identityCache=nil end
    if not active or scanTimer then return end
    if C_Timer and C_Timer.NewTimer then
        scanTimer=C_Timer.NewTimer(.08,function()
            scanTimer=nil
            if not active or not Safe() then P.Stop();Notify();return end
            if Scan(true) then Notify() end
        end)
    elseif Scan(true) then Notify() end
end)

if ns.PerformanceInspector then ns.PerformanceInspector.Register(events,"OnEvent","Preparation Reminders") end
-- Report only the existing live scan, not the sample or a new spell scan.
function P.GetCapabilityEvidence()
    local out={active=P.IsLive(),readable=0,unknown=0,checks={}}
    if not out.active then return out end
    for key,state in pairs(states)do
        if state=="unknown" then
            out.unknown=out.unknown+1
            out.checks[#out.checks+1]={key=key,reason=lastUnknown[key] or "value_unreadable"}
        elseif state=="ready" or state=="warning" then out.readable=out.readable+1 end
    end
    table.sort(out.checks,function(a,b)return a.key<b.key end)
    -- Bounded detached report; omitted count is derived from the total.
    for i=#out.checks,7,-1 do out.checks[i]=nil end
    return out
end
function P.GetDiagnosticResources()
    return {sessions=active and 1 or 0,previews=mode=="preview" and 1 or 0,
        timers=(requestTimer and 1 or 0)+(scanTimer and 1 or 0)+(clearTimer and 1 or 0)+(readinessTimer and 1 or 0),warnings=#rows}
end
