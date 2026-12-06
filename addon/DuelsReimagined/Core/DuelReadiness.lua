local _,ns=...
-- Read-only preparation helpers. No frames, timers, CVar writes or
-- Cooldown Manager configuration ownership.
local R={};ns.DuelReadiness=R
local function Accessible(v)
    for _,k in ipairs({"issecretvalue","canaccessvalue"})do
        local fn=_G[k]
        if type(fn)=="function" then
            local ok,result=pcall(fn,v)
            if not ok or result~=(k=="canaccessvalue") then return false end
        end
    end
    return true
end
local function Read(fn,...)
    if type(fn)~="function" then return false end
    local ok,a,b,c,d,e=pcall(fn,...)
    if not ok or not Accessible(a) or not Accessible(b) or not Accessible(c) or not Accessible(d) or not Accessible(e) then return false end
    return true,a,b,c,d,e
end
local function Num(v)if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end end
local function Field(v,k)
    if type(v)~="table" then return false end
    return Read(function()return v[k]end)
end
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
        if not ok or type(cd)~="table" then return nil end
        local ga,gcd=Field(cd,"isOnGCD")
        local ac,active=Field(cd,"isActive")
        local en,enabled=Field(cd,"isEnabled")
        if not ga or not ac or not en or enabled==false or enabled==0 then return nil end
        local sa,start=Field(cd,"startTime");local da,duration=Field(cd,"duration");local ra,rate=Field(cd,"modRate")
        if not sa or not da or not ra then
            if gcd==true or type(active)=="boolean" and type(gcd)=="boolean" then return {gcd=gcd,active=active}end
            return nil
        end
        return {start=Num(start),duration=Num(duration),rate=rate==nil and 1 or Num(rate),gcd=gcd,active=active}
    end
    local ok,start,duration,enabled,rate=Read(GetSpellCooldown,id)
    if not ok or enabled==0 or enabled==false then return nil end
    return {start=Num(start),duration=Num(duration),rate=rate==nil and 1 or Num(rate)}
end
function R.SpellState(id,now)
    if not Num(now) then return "unknown" end
    local charges=C_Spell and C_Spell.GetSpellCharges
    if type(charges)=="function" then
        local ok,info=Read(charges,id)
        if not ok then return "unknown" end
        if info~=nil then
            local ca,current=Field(info,"currentCharges");local ma,max=Field(info,"maxCharges")
            if not ca or not ma or not Num(current) or not Num(max) or max<1 or current<0 or current>max then return "unknown" end
            if current>0 then return "ready" end
            local okRate,rate=Field(info,"chargeModRate")
            local deadline=okRate and End(Get(info,"cooldownStartTime"),Get(info,"cooldownDuration"),rate==nil and 1 or rate,now)
            return "recovering",deadline and deadline>now and deadline or nil
        end
    elseif type(GetSpellCharges)=="function" then
        local ok,current,max,start,duration,rate=Read(GetSpellCharges,id)
        if not ok then return "unknown" end
        if current~=nil then
            if not Num(current) or not Num(max) or max<1 or current<0 or current>max then return "unknown" end
            if current>0 then return "ready" end
            local deadline=End(start,duration,rate or 1,now)
            return "recovering",deadline and deadline>now and deadline or nil
        end
    end
    local cd=Cooldown(id)
    if not cd then return "unknown" end
    if cd.gcd==true or cd.active==false then return "ready" end
    if cd.duration==0 then return "ready" end
    local deadline=End(cd.start,cd.duration,cd.rate,now)
    if cd.active==true and cd.gcd==false then
        return "recovering",deadline and deadline>now and deadline or nil
    end
    if not deadline or deadline<=now then return "unknown" end
    -- Legacy cooldowns have no GCD flag. Match a readable GCD interval,
    -- never interpret a guessed duration threshold as a spell's real cooldown.
    local gcd=Cooldown(61304)
    if gcd and gcd.start==cd.start and gcd.duration==cd.duration then return "ready" end
    if cd.gcd==false or gcd and gcd.duration~=nil then return "recovering",deadline end
    return "unknown"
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
local catalog={
    retail={
        PRIEST={{"Offense",{228260} },{"Defense",{47585,33206,47788}},{"Control",{8122}}},
        WARRIOR={{"Offense",{1719,107574}},{"Defense",{871,118038,184364}},{"Control",{107570}}},
        MAGE={{"Offense",{190319,12472,12042}},{"Defense",{45438,110960}},{"Control",{122}}},
        ROGUE={{"Offense",{13750,121471}},{"Defense",{31224,5277}},{"Control",{2094}}},
        PALADIN={{"Offense",{31884,231895}},{"Defense",{642,498}},{"Control",{853}}},
        SHAMAN={{"Offense",{114050,114051,114052}},{"Defense",{108271}},{"Control",{51514}}},
        DRUID={{"Offense",{106951,194223}},{"Defense",{22812,61336}},{"Control",{5211}}},
        HUNTER={{"Offense",{19574,288613,266779}},{"Defense",{186265}},{"Control",{187650}}},
        WARLOCK={{"Offense",{113858,113860,113861,265187}},{"Defense",{104773}},{"Control",{6789}}},
        DEATHKNIGHT={{"Offense",{51271,275699,63560}},{"Defense",{48792,48707}},{"Control",{221562}}},
        MONK={{"Offense",{137639,123904}},{"Defense",{122278,122783,115203}},{"Control",{119381}}},
        DEMONHUNTER={{"Offense",{191427,187827}},{"Defense",{198589,196555}},{"Control",{179057}}},
        EVOKER={{"Offense",{375087,403631}},{"Defense",{363916,374348}},{"Control",{360806}}},
    },
    forever={
        PRIEST={{"Offense",{10060}},{"Defense",{19236}},{"Control",{8122,8124,10888,10890}}},
        WARRIOR={{"Offense",{1719,12292}},{"Defense",{871,12975}},{"Control",{5246}}},
        MAGE={{"Offense",{12042,11129}},{"Defense",{45438}},{"Control",{122,865,6131,10230}}},
        ROGUE={{"Offense",{13750,14177}},{"Defense",{5277,1856,1857}},{"Control",{2094}}},
        PALADIN={{"Offense",{20216}},{"Defense",{642,1020}},{"Control",{853,5588,5589,10308}}},
        SHAMAN={{"Offense",{16166}},{"Defense",{16188}},{"Control",{8177}}},
        DRUID={{"Offense",{17116}},{"Defense",{22812}},{"Control",{5211,6798,8983}}},
        HUNTER={{"Offense",{19574,3045}},{"Defense",{19263}},{"Control",{14311,14310,1499}}},
        WARLOCK={{"Offense",{18708}},{"Defense",{6229,11739,11740}},{"Control",{6789,17925,17926}}},
    },
}
function R.Families(client,class)return catalog[client] and catalog[client][class] or {}end
-- Optional identity catalogue, not a claim about a player's custom CDM layout.
-- Read bounded categories only on identity invalidation; never inspect frames.
function R.Overrides(families)
    local out,wanted={},{}
    for _,family in ipairs(families)do for _,id in ipairs(family[2])do wanted[id]=true end end
    local cv=C_CooldownViewer
    if not cv or not cv.GetCooldownViewerCategorySet or not cv.GetCooldownViewerCooldownInfo then return out end
    local categories=Enum and Enum.CooldownViewerCategory
    if not categories then return out end
    for _,name in ipairs({"Essential","Utility"})do
        local category=categories[name]
        if Num(category) then
            local ids=Value(cv.GetCooldownViewerCategorySet,category,false)
            if type(ids)=="table" then
                for i=1,math.min(#ids,128)do
                    local id=Get(ids,i)
                    if Num(id) then
                        local info=Value(cv.GetCooldownViewerCooldownInfo,id)
                        local primary,override=Get(info,"spellID"),Get(info,"overrideSpellID")
                        if Num(primary) and wanted[primary] and Num(override) and override>0 then out[primary]=override end
                    end
                end
            end
        end
    end
    return out
end
function R.Candidates(families,overrides,learned)
    local out,seen={},{}
    for _,family in ipairs(families)do
        local id,name,icon
        for i=#family[2],1,-1 do
            local base=family[2][i]
            local override=overrides[base]
            if override then id,name,icon=learned({override})end
            if not id then id,name,icon=learned({base})end
            if id then break end
        end
        if id and not seen[id]then
            seen[id]=true;out[#out+1]={id=id,name=name,icon=icon,role=family[1]}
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
function R.WeaponEnchant()
    local modern=C_Item and C_Item.GetWeaponEnchantInfo
    local slots=Enum and Enum.WeaponSlot
    local kinds=Enum and Enum.ItemEnchantType
    if type(modern)=="function" and slots and kinds and slots.MainHand~=nil then
        local list=Value(modern,slots.MainHand)
        if type(list)~="table" or #list>16 then return nil end
        local has,latest,unknown=false,nil,false
        for i=1,math.min(#list,16)do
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
    local ok,has,ms=Read(GetWeaponEnchantInfo)
    if ok and type(has)=="boolean" then return has,Num(ms) and ms>0 and ms/1000 or nil end
end
