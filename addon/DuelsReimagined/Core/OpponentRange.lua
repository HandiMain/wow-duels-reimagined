local _,ns=...
-- Local, read-only distance evidence. No positions, item probes, packets or
-- predictions. A spell's advertised reach is an estimate, not world geometry.
local R={};ns.OpponentRange=R
local safety=ns.RuntimeSafety
local function read(fn,...)
    local ok,v=safety.ReadFive(fn,...)
    if ok then return v end
end
local function field(t,k)
    local ok,v=safety.Field(t,k)
    if ok then return v end
end
local function num(v)
    return type(v)=="number" and v==v and v>=0 and v<math.huge
end
local function answer(v)
    v=safety.Plain(v)
    if v==true or v==1 then return true end
    if v==false or v==0 then return false end
    return nil
end
R.MaxRange=60
-- All explicit answers contribute. Inconsistent bounds are discarded rather
-- than forcing the data into an attractive but unsupported interval.
function R.Bounds(probes,check)
    local lower,upper
    for _,p in ipairs(probes) do
        if num(p.range) and p.range>0 and p.range<=R.MaxRange then
            local v=answer(check(p))
            if v==true then upper=upper and math.min(upper,p.range) or p.range
            elseif v==false then lower=lower and math.max(lower,p.range) or p.range end
        end
    end
    if lower and upper and lower>=upper then return nil,nil,"conflict" end
    return lower,upper,(lower or upper) and "estimated" or "unavailable"
end
local cache
function R.Invalidate() cache=nil end
local function build()
    local b,s=C_SpellBook,C_Spell
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local spell=Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
    local out={harm={},help={}}
    if not b or not s or bank==nil or spell==nil then return out end
    local lines=read(b.GetNumSpellBookSkillLines)
    if not num(lines) then return out end
    local seen={}
    for line=1,math.min(lines,32) do
        local info=read(b.GetSpellBookSkillLineInfo,line)
        local offset,count=field(info,"itemIndexOffset"),field(info,"numSpellBookItems")
        if num(offset) and num(count) and field(info,"shouldHide")~=true then
            for i=offset+1,offset+math.min(count,256) do
                local entry=read(b.GetSpellBookItemInfo,i,bank)
                local id=field(entry,"spellID")
                if num(id) and id>0 and field(entry,"itemType")==spell
                    and field(entry,"isPassive")~=true and field(entry,"isOffSpec")~=true then
                    local override=read(b.FindSpellOverrideByID,id)
                    if num(override) and override>0 then id=override end
                    if not seen[id] then
                        seen[id]=true
                        local si=read(s.GetSpellInfo,id)
                        local mn,mx=field(si,"minRange"),field(si,"maxRange")
                        -- A minimum-range ability can answer false on either
                        -- side of its usable band. Never use it as a rung.
                        if mn==0 and num(mx) and mx>0 and mx<=R.MaxRange then
                            if answer(read(s.IsSpellHarmful,id))==true then
                                out.harm[#out.harm+1]={id=id,range=mx}
                            end
                            if answer(read(s.IsSpellHelpful,id))==true then
                                out.help[#out.help+1]={id=id,range=mx}
                            end
                        end
                    end
                end
            end
        end
    end
    -- At most two learned spells per reach and 16 calls per sample. Keep
    -- one candidate for each distinct reach before filling spare slots.
    for _,key in ipairs({"harm","help"}) do
        local all=out[key]
        table.sort(all,function(a,b)
            if a.range==b.range then return a.id<b.id end
            return a.range<b.range
        end)
        local first,second,counts={},{},{}
        for _,p in ipairs(all) do
            local n=(counts[p.range] or 0)+1;counts[p.range]=n
            if n==1 then first[#first+1]=p elseif n==2 then second[#second+1]=p end
        end
        local chosen={}
        for _,list in ipairs({first,second}) do
            for _,p in ipairs(list) do
                if #chosen<16 then chosen[#chosen+1]=p end
            end
        end
        out[key]=chosen
    end
    return out
end
function R.Sample(guid,unit)
    if not ns.Client.IsSupported() or type(safety.Plain(guid))~="string" or not unit
        or read(IsInInstance)~=false or read(UnitGUID,unit)~=guid then return nil,nil,"unavailable" end
    local attack=answer(read(UnitCanAttack,"player",unit))
    local combat=read(InCombatLockdown)
    if combat~=false and (combat~=true or attack~=true) then return nil,nil,"unavailable" end
    local key=attack==true and "harm" or attack==false
        and answer(read(UnitCanAssist,"player",unit))==true and "help"
    if not key or not C_Spell or type(C_Spell.IsSpellInRange)~="function" then return nil,nil,"unavailable" end
    -- Rebuild spellbook metadata only out of combat, on demand after
    -- invalidation. An empty cache is also a valid (unavailable) result.
    if not cache and combat==false then cache=build() end
    if not cache then return nil,nil,"unavailable" end
    local lo,hi,status=R.Bounds(cache[key],function(p)
        return read(C_Spell.IsSpellInRange,p.id,unit)
    end)
    if read(UnitGUID,unit)~=guid then return nil,nil,"unavailable" end
    return lo,hi,status
end
function R.Label(lo,hi,unit)
    local metric=unit=="meters"
    local factor=metric and .9144 or 1
    local suffix=metric and " m" or " yd"
    local low=lo and math.floor(lo*factor)
    local high=hi and math.ceil(hi*factor)
    if low and high then return "~"..low.."–"..high..suffix end
    if high then return "~"..high..suffix.." or closer" end
    if low then return "~"..low..suffix.." or farther" end
    return "Unavailable"
end
