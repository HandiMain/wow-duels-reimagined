local _,ns=...
-- Optional beta-only detail reader. The ordinary banner never requests
-- spell targets, and keeps working when this file is left out of the TOC.
function ns.MeterDiagnosticAdapter(Plain,Field,Number,Length,Read,ShowNumber,ClearCombat,OpenWorld)
    local function TargetCounts(detail,a,counts)
        if not Plain(detail,"table") then counts.missingDetails=counts.missingDetails+1;return end
        local function Count(t)
            local amount=Number(Field(t,"amount","number"),1e15)
            local name=Field(t,"unitName","string")
            if amount==nil then counts.unreadableTargets=counts.unreadableTargets+1;return end
            counts.targets=counts.targets+1
            if name and name~="" then
                if a.peerName and name==a.peerName then counts.peerNames=counts.peerNames+1
                elseif a.meName and name==a.meName then counts.selfNames=counts.selfNames+1
                else counts.otherNames=counts.otherNames+1 end
            else counts.unnamed=counts.unnamed+1 end
            if Field(t,"isPet","boolean")==true then counts.pets=counts.pets+1 end
            if Field(t,"isMob","boolean")==true then counts.mobs=counts.mobs+1 end
        end
        -- Generated documentation describes a target structure; builds
        -- may expose a list. Probe both readable shapes without guessing.
        if Field(detail,"amount","number")~=nil or Field(detail,"unitName","string")~=nil then
            counts.singleDetails=counts.singleDetails+1;Count(detail)
        else
            local n=Length(detail,128)
            if not n or n==0 then counts.missingDetails=counts.missingDetails+1;return end
            counts.listDetails=counts.listDetails+1
            for i=1,n do
                local t=Field(detail,i,"table")
                if t then Count(t) else counts.unreadableTargets=counts.unreadableTargets+1 end
            end
        end
    end
    local function SpellDetails(m,id,kind,source,a)
        if type(m.GetCombatSessionSourceFromID)~="function" then return "spell API unavailable" end
        local guid=Field(source,"sourceGUID","string")
        local creature=Field(source,"sourceCreatureID","number")
        -- Never pass a restricted or guessed identity to the API.
        if not guid and not creature then return "source identity unavailable" end
        if not ClearCombat() or not OpenWorld() then return "read canceled" end
        local info=Read(m.GetCombatSessionSourceFromID,"table",id,kind,guid,creature)
        local spells=Field(info,"combatSpells","table")
        local n=Length(spells,256)
        if n==nil then return "spell rows unavailable" end
        local counts={readable=0,unreadable=0,targets=0,unreadableTargets=0,peerNames=0,selfNames=0,otherNames=0,unnamed=0,pets=0,mobs=0,
            singleDetails=0,listDetails=0,missingDetails=0}
        local sum=0
        for i=1,n do
            local row=Field(spells,i,"table")
            local spellID=Number(Field(row,"spellID","number"),2147483647)
            local amount=Number(Field(row,"totalAmount","number"),1e15)
            if spellID and amount then
                counts.readable=counts.readable+1;sum=sum+amount
                TargetCounts(Field(row,"combatSpellDetails","table"),a,counts)
            else counts.unreadable=counts.unreadable+1 end
        end
        return string.format("spells %d/%d; readable sum %s; target rows %d (peer name %d, self name %d, other %d, unnamed %d, pet %d, mob %d, unreadable %d); detail shapes single/list/missing %d/%d/%d",
            counts.readable,n,ShowNumber(sum),counts.targets,counts.peerNames,counts.selfNames,counts.otherNames,counts.unnamed,counts.pets,counts.mobs,counts.unreadableTargets,
            counts.singleDetails,counts.listDetails,counts.missingDetails),counts
    end
    return SpellDetails
end
