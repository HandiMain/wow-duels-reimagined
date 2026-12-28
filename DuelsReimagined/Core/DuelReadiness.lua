local _,ns=...
-- Read-only preparation helpers. No frames, timers, CVar writes or
-- Cooldown Manager configuration ownership.
local R={};ns.DuelReadiness=R
local Safety=ns.RuntimeSafety
local Read=Safety.ReadFive
local function Num(v)if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end end
local Field=Safety.Field
local function Value(fn,...)
    local ok,v=Read(fn,...);if ok then return v end
end
local function Get(v,k)
    local ok,a=Field(v,k);if ok then return a end
end
local function End(start,duration,rate,now)
    start,duration,rate=Num(start),Num(duration),Num(rate)
    if not start or not duration or not rate or start<0 or duration<0 or rate<=0 then return nil end
    if duration==0 then return now end
    return start+duration/rate
end
local function Cooldown(id)
    if C_Spell and type(C_Spell.GetSpellCooldown)=="function" then
        local ok,cd=Read(C_Spell.GetSpellCooldown,id)
        if not ok or type(cd)~="table" then return nil,"cooldown_unreadable" end
        local ga,gcd=Field(cd,"isOnGCD")
        local ac,active=Field(cd,"isActive")
        local en,enabled=Field(cd,"isEnabled")
        if not ga or not ac or not en then return nil,"cooldown_flags_unreadable" end
        if enabled==false or enabled==0 then return nil,"cooldown_disabled" end
        local sa,start=Field(cd,"startTime");local da,duration=Field(cd,"duration");local ra,rate=Field(cd,"modRate")
        if not sa or not da or not ra then
            if gcd==true or type(active)=="boolean" and type(gcd)=="boolean" then return {gcd=gcd,active=active}end
            return nil,"cooldown_timing_unreadable"
        end
        return {start=Num(start),duration=Num(duration),rate=rate==nil and 1 or Num(rate),gcd=gcd,active=active}
    end
    local ok,start,duration,enabled,rate=Read(GetSpellCooldown,id)
    if not ok then return nil,type(GetSpellCooldown)=="function" and "cooldown_unreadable" or "cooldown_api_missing" end
    if enabled==0 or enabled==false then return nil,"cooldown_disabled" end
    return {start=Num(start),duration=Num(duration),rate=rate==nil and 1 or Num(rate)}
end
function R.SpellState(id,now)
    if not Num(now) then return "unknown",nil,"clock_unavailable" end
    local charges=C_Spell and C_Spell.GetSpellCharges
    if type(charges)=="function" then
        local ok,info=Read(charges,id)
        if not ok then return "unknown",nil,"charges_unreadable" end
        if info~=nil then
            local ca,current=Field(info,"currentCharges");local ma,max=Field(info,"maxCharges")
            if not ca or not ma or not Num(current) or not Num(max) or max<1 or current<0 or current>max then return "unknown",nil,"charge_count_unreadable" end
            if current>0 then return "ready" end
            local okRate,rate=Field(info,"chargeModRate")
            local deadline=okRate and End(Get(info,"cooldownStartTime"),Get(info,"cooldownDuration"),rate==nil and 1 or rate,now)
            return "recovering",deadline and deadline>now and deadline or nil
        end
    elseif type(GetSpellCharges)=="function" then
        local ok,current,max,start,duration,rate=Read(GetSpellCharges,id)
        if not ok then return "unknown",nil,"charges_unreadable" end
        if current~=nil then
            if not Num(current) or not Num(max) or max<1 or current<0 or current>max then return "unknown",nil,"charge_count_unreadable" end
            if current>0 then return "ready" end
            local deadline=End(start,duration,rate or 1,now)
            return "recovering",deadline and deadline>now and deadline or nil
        end
    end
    local cd,why=Cooldown(id)
    if not cd then return "unknown",nil,why or "cooldown_unreadable" end
    if cd.gcd==true or cd.active==false then return "ready" end
    if cd.duration==0 then return "ready" end
    local deadline=End(cd.start,cd.duration,cd.rate,now)
    if cd.active==true and cd.gcd==false then
        return "recovering",deadline and deadline>now and deadline or nil
    end
    if not deadline or deadline<=now then return "unknown",nil,"cooldown_timing_unreadable" end
    -- Legacy cooldowns have no GCD flag. Match a readable GCD interval,
    -- never interpret a guessed duration threshold as a spell's real cooldown.
    local gcd=Cooldown(61304)
    if gcd and gcd.start==cd.start and gcd.duration==cd.duration then return "ready" end
    if cd.gcd==false or gcd and gcd.duration~=nil then return "recovering",deadline end
    return "unknown",nil,"gcd_unreadable"
end
function R.Action(id,now)
    local state,deadline=R.SpellState(id,now)
    if state=="recovering" then return false,"Ability recovering",deadline end
    local fn=C_Spell and C_Spell.IsSpellUsable or IsUsableSpell
    if type(fn)=="function" then
        local ok,usable,noPower=Read(fn,id)
        if not ok or type(usable)~="boolean" then return false,"Availability unknown" end
        if not usable then return false,noPower==true and "Not enough resources" or "Cannot cast right now" end
    end
    -- Preserve the existing manual secure cast on clients with no usability
    -- API. A readable negative is never converted into a clickable action.
    return true
end
-- Narrow learned-ability families, not every CDM entry or guessed duration.
-- Each inner list represents ranks of ONE spell, not alternatives in
-- an entire offensive/defensive category. Separate learned abilities
-- must remain independently visible. Live learned state gates every ID.
local function Families(role,...)
    local out={}
    for i=1,select("#",...)do
        local id=select(i,...)
        out[#out+1]={role,type(id)=="table" and id or {id}}
    end
    return out
end
local function Class(offense,defense,control,utility)
    local out={}
    for _,v in ipairs({offense,defense,control,utility or {}})do
        for _,family in ipairs(v)do out[#out+1]=family end
    end
    return out
end
local function O(...)return Families("Offense",...)end
local function D(...)return Families("Defense",...)end
local function C(...)return Families("Control",...)end
local function U(...)return Families("Utility",...)end
local catalog={
    retail={
        PRIEST=Class(O(228260,10060,200174,123040),D(47585,15286,19236,33206,47788,586),C(8122,15487,64044,205369),U(32375,73325)),
        WARRIOR=Class(O(1719,107574,227847,118000,376079),D(871,118038,184364,1160,55694),C(107570,5246,46968),U(23920,3411)),
        MAGE=Class(O(190319,12472,12042,365350,55342),D(45438,110960,342245,414658),C(122,31661,157981,113724),U(1953,212653,2139)),
        ROGUE=Class(O(13750,121471,185313,137619,360194),D(31224,5277,1856,1966,185311),C(2094,408,1776),U(2983,1766,76577)),
        PALADIN=Class(O(31884,231895,216331,375576),D(642,498,1022,1044,184662,633),C(853,20066,105421),U(96231,190784)),
        SHAMAN=Class(O(114050,114051,114052,198067,51533,191634),D(108271,108270,98008,108280),C(51514,192058,51490),U(57994,58875,8143)),
        DRUID=Class(O(106951,194223,102543,102560,5217,391528),D(22812,61336,22842,102342,740),C(5211,99,132469,102359),U(106839,1850,77764)),
        HUNTER=Class(O(19574,288613,266779,359844,360952),D(186265,109304,264735,5384),C(187650,19577,147362,109248),U(781,186257,272682)),
        WARLOCK=Class(O(113858,113860,113861,265187,1122,205180,267217),D(104773,108416,48020,6262),C(6789,30283,5484),U(19647,111771)),
        DEATHKNIGHT=Class(O(51271,275699,63560,49206,42650),D(48792,48707,49028,55233,51052,49039),C(221562,108194,207167),U(47528,48265,49576)),
        MONK=Class(O(137639,123904,152173,115080,325197),D(122278,122783,115203,122470,116849),C(119381,115078,116705),U(109132,119996,116841)),
        DEMONHUNTER=Class(O(191427,187827,198013,258925),D(198589,196555,204021,202137),C(179057,217832,202138),U(183752,195072,185123)),
        EVOKER=Class(O(375087,403631,442204),D(363916,374348,370960,357170),C(360806,368970,357214),U(351338,358267,374251)),
    },
    forever={
        PRIEST=Class(O(10060),D(19236,586),C({8122,8124,10888,10890},15487),U(15286)),
        WARRIOR=Class(O(1719,12292,12328,20230),D(871,12975,2565),C(5246,12809),U(18499,6552)),
        MAGE=Class(O(12042,11129,12043,12472),D(45438,11958),C({122,865,6131,10230}),U(1953,2139)),
        ROGUE=Class(O(13750,14177,13877),D(5277,{1856,1857}),C(2094,{408,8643}),U({2983,8696,11305},{1766,1767,1768,1769})),
        PALADIN=Class(O(20216),D({642,1020},{498,5573},{1022,5599,10278},{633,2800,10310}),C({853,5588,5589,10308},20066),U(1044)),
        SHAMAN=Class(O(16166),D(16188),C(8177),U(8143)),
        DRUID=Class(O(17116),D(22812,{22842,22895,22896}),C({5211,6798,8983}),U({1850,9821},29166)),
        HUNTER=Class(O(19574,3045),D(19263,5384),C({1499,14310,14311},19503),U(1543)),
        WARLOCK=Class(O(18708),D({6229,11739,11740},19028),C({6789,17925,17926},{5484,17928}),U(19647)),
    },
}
function R.Families(client,class)return catalog[client] and catalog[client][class] or {}end
local function ActiveOverride(id)
    local fn=C_Spell and C_Spell.GetOverrideSpell
    local v=Value(fn,id)
    if Num(v) and v>0 then return v end
end
-- The available CDM catalogue is not the player's configured layout.
-- Enumerate once per identity invalidation, bounded by category and ID.
-- Only verified learned active identities can become candidates.
function R.Overrides(families)
    local out,wanted,discovered,seen={}, {},{},{}
    for _,family in ipairs(families)do for _,id in ipairs(family[2])do wanted[id]=true end end
    local cv=C_CooldownViewer
    if not cv or not cv.GetCooldownViewerCategorySet or not cv.GetCooldownViewerCooldownInfo then return out,discovered end
    local categories=Enum and Enum.CooldownViewerCategory
    if not categories then return out,discovered end
    for _,name in ipairs({"Essential","Utility"})do
        local category=categories[name]
        if Num(category) then
            local ids=Value(cv.GetCooldownViewerCategorySet,category,false)
            if type(ids)=="table" then
                local ok,count=Read(function()return #ids end)
                if ok and Num(count) then
                    for i=1,math.min(count,128)do
                        local id=Get(ids,i)
                        if Num(id) then
                            local info=Value(cv.GetCooldownViewerCooldownInfo,id)
                            local primary,override=Get(info,"spellID"),Get(info,"overrideSpellID")
                            if Num(primary) and primary>0 then
                                if Num(override) and override>0 and wanted[primary] then out[primary]=override end
                                local live=ActiveOverride(primary) or (Num(override) and override>0 and override) or primary
                                if not seen[live]then
                                    seen[live]=true
                                    discovered[#discovered+1]={id=live,base=primary,role="Cooldown"}
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return out,discovered
end
function R.Candidates(families,overrides,learned,discovered)
    local out,seen={},{}
    local function Add(id,name,icon,role)
        if id and not seen[id]then
            seen[id]=true;out[#out+1]={id=id,name=name,icon=icon,role=role}
        end
    end
    for _,family in ipairs(families)do
        local id,name,icon
        for i=#family[2],1,-1 do
            local base=family[2][i]
            local override=ActiveOverride(base) or overrides[base]
            if override then id,name,icon=learned({override})end
            if not id then id,name,icon=learned({base})end
            if id then break end
        end
        Add(id,name,icon,family[1])
    end
    -- Supplement the curated list with learned CDM abilities with a readable
    -- base cooldown of at least 30s. This is a relevance filter ONLY; actual
    -- availability and end time always come from SpellState, never base data.
    for _,entry in ipairs(discovered or {})do
        if not seen[entry.id] and #out<64 then
            local id,name,icon=learned({entry.id})
            if id then
                local ms=Value(GetSpellBaseCooldown,id)
                if not Num(ms) or ms==0 then ms=Value(GetSpellBaseCooldown,entry.base)end
                if Num(ms) and ms>=30000 then Add(id,name,icon,entry.role)end
            end
        end
    end
    return out
end
function R.Trinkets(now)
    local out={}
    local itemSpell=C_Item and C_Item.GetItemSpell or GetItemSpell
    for _,slot in ipairs({13,14})do
        local item=Value(GetInventoryItemID,"player",slot)
        if Num(item) and item>0 then
            local ok,_,spell=Read(itemSpell,item)
            if ok and (spell==42292 or spell==336126) then
                local good,start,duration,enabled=Read(GetInventoryItemCooldown,"player",slot)
                local deadline=good and enabled~=0 and enabled~=false and End(start,duration,1,now)
                if deadline then
                    local gcd=Cooldown(61304)
                    local ready=duration==0 or gcd and gcd.start==start and gcd.duration==duration
                    if ready or deadline>now and gcd and gcd.duration~=nil then
                        out[#out+1]={slot=slot,ready=not not ready,deadline=not ready and deadline or nil,
                            icon=Value(GetInventoryItemTexture,"player",slot)}
                    end
                end
            end
        end
    end
    return out
end
function R.WeaponEnchant(offHand)
    local modern=C_Item and C_Item.GetWeaponEnchantInfo
    local slots=Enum and Enum.WeaponSlot
    local kinds=Enum and Enum.ItemEnchantType
    local slot=slots and slots[offHand and "OffHand" or "MainHand"]
    if type(modern)=="function" and slot~=nil and kinds then
        local list=Value(modern,slot)
        local count=Safety.Length(list,16)
        if count==nil then return nil end
        local has,latest,unknown=false,nil,false
        for i=1,count do
            local entry=Get(list,i)
            local ok,v=Field(entry,"hasEnchant")
            local kind=Get(entry,"enchantType")
            if not ok or type(v)~="boolean" or kind==nil then return nil end
            if v and (kind==kinds.Imbue or kind==kinds.Temporary) then
                has=true;local time=Num(Get(entry,"timeLeft"))
                if not time then unknown=true elseif time>0 then latest=math.max(latest or 0,time/1000)end
            end
        end
        return has,not unknown and latest or nil
    end
    local ok,has,ms
    if offHand then
        ok,has,ms=Read(function() return select(5,GetWeaponEnchantInfo()) end)
    else ok,has,ms=Read(GetWeaponEnchantInfo) end
    if ok and type(has)=="boolean" then return has,Num(ms) and ms>0 and ms/1000 or nil end
end
