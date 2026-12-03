local _,ns=...
-- Advisory, personal-only preparation. No network, casts, inventory writes or
-- competitive state. Scan only during an explicit check or selected duel target.
local P={};ns.DuelPreparation=P
local S,R=ns.Settings,ns.PreparationRules
local function Secret(v)
    if type(issecretvalue)~="function" then return false end
    local ok,s=pcall(issecretvalue,v);return not ok or s==true
end
local function Read(fn,...)
    if type(fn)~="function" then return false end
    local ok,a,b,c,d,e=pcall(fn,...)
    if not ok or Secret(a) or Secret(b) or Secret(c) or Secret(d) or Secret(e) then return false end
    return true,a,b,c,d,e
end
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
-- Read only complete, accessible helpful aura lists. Nil after a guarded
-- query is not evidence that a buff is absent. No secret-value bypass.
local function Auras()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and Value(C_Secrets.ShouldAurasBeSecret)~=false then return nil end
    local ids,names={},{}
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i=1,80 do
            local ok,a=Read(C_UnitAuras.GetAuraDataByIndex,"player",i,"HELPFUL")
            if not ok then return nil end
            if a==nil then return ids,names end
            if type(a)~="table" then return nil end
            local readable,id,name=Read(function()return a.spellId,a.name end)
            if not readable or type(id)~="number" or type(name)~="string" then return nil end
            ids[id]=true;names[name]=true
        end
    elseif UnitAura then
        for i=1,80 do
            local ok,name,_,_,_,_,_,_,_,_,id=pcall(UnitAura,"player",i,"HELPFUL")
            if not ok or Secret(name) or Secret(id) then return nil end
            if name==nil then return ids,names end
            if type(name)~="string" or type(id)~="number" then return nil end
            ids[id]=true;names[name]=true
        end
    end
    return nil
end
local function HasAura(ids,names,candidates)
    if not ids then return nil end
    for _,id in ipairs(candidates) do
        if ids[id] then return true end
        local name=Spell(id)
        if name and names[name] then return true end
    end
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
function P.Evaluate()
    local rows,states={},{}
    local function Add(key,ok,title,detail,icon,id,unit)
        if S.Get(key)~=true then return end
        states[key]=ok==nil and "unknown" or ok and "ready" or "warning"
        if ok==false then rows[#rows+1]={key=key,title=title,detail=detail,icon=icon,spell=id,unit=unit} end
    end
    if S.Get("prepHealth")==true then
        local h=Percent(UnitHealth,UnitHealthMax,"player")
        Add("prepHealth",h and h>=90,"Low health",h and h.."% health",135953)
    end
    if S.Get("prepMana")==true and Value(UnitPowerType,"player")==0 then
        local m=Percent(UnitPower,UnitPowerMax,"player",0)
        Add("prepMana",m and m>=80,"Low mana",m and m.."% mana",136075)
    end
    if S.Get("prepDurability")==true then
        local d=Durability()
        Add("prepDurability",d and d>=25,"Low durability",d and d.."% lowest equipped item",136241)
    end
    local class,spec=Class(),Spec()
    local ids,names,aurasRead
    for _,r in ipairs(R.ForClient(ns.Client.Kind())) do
        if r.class==class and (not r.spec or spec==r.spec) and (not r.specs or r.specs[spec]) and S.Get(r.key)==true then
            local id,name,icon=Learned(r.ids)
            if id then
                if r.kind=="aura" or r.kind=="choiceAura" then
                    if not aurasRead then ids,names=Auras();aurasRead=true end
                    local has=HasAura(ids,names,r.auras or r.ids)
                    Add(r.key,has,r.label or name.." missing",r.detail or (r.kind=="choiceAura" and "Apply your preferred poison" or "Prepare your character"),
                        icon,r.kind=="aura" and id or nil,r.kind=="aura" and "player" or nil)
                elseif r.kind=="weapon" then
                    local ok,has=Read(GetWeaponEnchantInfo)
                    local equipped=Value(GetInventoryItemID,"player",16)
                    if ok and type(has)=="boolean" and type(equipped)=="number" then
                        Add(r.key,has,"Main-hand enhancement missing","Apply your preferred poison or imbue",icon)
                    end
                elseif r.kind=="pet" then
                    local exists=Value(UnitExists,"pet")
                    local dead=exists==true and Value(UnitIsDeadOrGhost,"pet")
                    if exists==false then Add(r.key,false,"Pet not active","Summon your preferred pet",icon)
                    elseif exists==true and dead==true then
                        local revive=r.revive and Known(r.revive) and r.revive or nil
                        Add(r.key,false,"Pet needs reviving","Revive your pet",revive and select(2,Spell(revive)) or icon,revive,nil)
                    elseif exists==true and dead==false then Add(r.key,true) end
                end
            end
        end
    end
    return rows,states
end
local events=CreateFrame("Frame")
local active,mode,requestTimer,scanTimer,clearTimer,rows,states,cleared=false,nil,nil,nil,nil,{}, {},{}
local listener
local RESOLVED_DURATION=2
function P.ResolvedRemaining(v)
    local now=Num(Value(GetTime))
    return now and v and Num(v.expiresAt) and math.max(0,v.expiresAt-now) or 0
end
local function Cancel(t)if t then t:Cancel() end end
local function Notify()if listener then listener() end end
local function Clear()
    Cancel(scanTimer);scanTimer=nil;Cancel(clearTimer);clearTimer=nil
    rows,states,cleared={},{},{}
end
local function Signature(list)
    local s={}
    for _,r in ipairs(list) do s[#s+1]=r.key..":"..tostring(r.detail)..":"..tostring(r.spell) end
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
        cleared=keep;ArmResolvedExpiry();Notify()
    end)
end
local function Scan(animate)
    local nextRows,nextStates=P.Evaluate()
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
                keep[#keep+1]={key=r.key,title=r.title,icon=r.icon,resolved=true,expiresAt=now+RESOLVED_DURATION}
                resolutionChanged=true
            end
        end
    end
    rows,states,cleared=nextRows,nextStates,keep
    if resolutionChanged then ArmResolvedExpiry() end
    return changed or resolutionChanged
end
function P.SetListener(fn) listener=fn end
function P.Mode()return mode end
function P.IsLive()return active and mode~="preview" and Safe() end
function P.Stop()
    active=false;mode=nil;Cancel(requestTimer);requestTimer=nil
    events:UnregisterAllEvents();Clear()
end
local eventList={"UNIT_AURA","UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_POWER_UPDATE","UNIT_MAXPOWER","UNIT_DISPLAYPOWER","UNIT_PET","PET_BAR_UPDATE","PLAYER_EQUIPMENT_CHANGED","UPDATE_INVENTORY_DURABILITY","UNIT_INVENTORY_CHANGED","SPELLS_CHANGED","PLAYER_SPECIALIZATION_CHANGED","CHARACTER_POINTS_CHANGED","PLAYER_TALENT_UPDATE","UPDATE_SHAPESHIFT_FORM","PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD"}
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
    if event:sub(1,5)=="UNIT_" and unit~="player" and unit~="pet" then return end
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
function P.GetDiagnosticResources()
    return {sessions=active and 1 or 0,previews=mode=="preview" and 1 or 0,
        timers=(requestTimer and 1 or 0)+(scanTimer and 1 or 0)+(clearTimer and 1 or 0),warnings=#rows}
end
