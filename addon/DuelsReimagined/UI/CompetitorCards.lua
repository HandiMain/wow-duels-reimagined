local _,ns=...
-- Presentation only. Existing group, presence and tournament owners supply
-- all facts. Recycled cards never inspect players or send addon messages.
local R={};ns.CompetitorCards=R
local S,C=ns.Style,ns.Style.color
local names={WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",DRUID="Druid",DEATHKNIGHT="Death Knight",MONK="Monk",DEMONHUNTER="Demon Hunter",EVOKER="Evoker"}
function R.KnownClass(token) return names[token or ""]~=nil end
function R.ClassLabel(token)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token or ""]) or names[token or ""] or "Unknown class"
end
function R.Color(token)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[token or ""]
    if c then return c.r,c.g,c.b end
    return C.goldDim[1],C.goldDim[2],C.goldDim[3]
end
function R.New(frame)
    local tint=frame:CreateTexture(nil,"BACKGROUND",nil,2)
    tint:SetAllPoints(frame)
    local accent=frame:CreateTexture(nil,"ARTWORK")
    accent:SetPoint("TOPLEFT",frame,"TOPLEFT",1,-2)
    accent:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",1,2)
    accent:SetWidth(4)
    local edges={}
    for i,edge in ipairs({"TOP","BOTTOM"})do
        local t=frame:CreateTexture(nil,"BORDER")
        t:SetPoint(edge.."LEFT",frame,edge.."LEFT",1,0)
        t:SetPoint(edge.."RIGHT",frame,edge.."RIGHT",-1,0)
        t:SetHeight(1);edges[i]=t
    end
    return {tint=tint,accent=accent,edges=edges}
end
function R.Paint(card,token,own,warning)
    local r,g,b=R.Color(token)
    if own then r,g,b=unpack(C.gold) end
    if warning then card.tint:SetColorTexture(.55,.12,.08,.14)
    else card.tint:SetColorTexture(r,g,b,.09) end
    card.accent:SetColorTexture(r,g,b,1)
    -- Alpha is numeric; class identity and status use separate accents.
    card.accent:SetAlpha(token and .9 or own and .9 or .45)
    for _,edge in ipairs(card.edges)do edge:SetColorTexture(r,g,b,.35)end
end
function R.Icon(texture,token)
    local uv=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token or ""]
    if uv then
        texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        texture:SetTexCoord(unpack(uv))
    else
        texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        texture:SetTexCoord(0,1,0,1)
    end
end
function R.RoleLabel(role)
    return role=="TANK" and "Tank" or role=="HEALER" and "Healer" or role=="DAMAGER" and "DPS" or "Not reported"
end
function R.Composition(members)
    local counts,keys={},{}
    for _,m in ipairs(members or {})do
        local token=m.classFile or m.class
        if not R.KnownClass(token) then token="UNKNOWN" end
        if not counts[token] then keys[#keys+1]=token;counts[token]=0 end
        counts[token]=counts[token]+1
    end
    table.sort(keys)
    local parts={}
    for _,token in ipairs(keys)do
        local label=token=="UNKNOWN" and "Unknown" or R.ClassLabel(token)
        local r,g,b=R.Color(token)
        parts[#parts+1]=string.format("|cff%02x%02x%02x%s %d|r",math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5),label,counts[token])
    end
    return table.concat(parts,"  ·  ")
end
