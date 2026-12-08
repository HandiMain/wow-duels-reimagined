local _,ns=...
-- Presentation only. Existing group, presence and tournament owners supply
-- all facts. Recycled cards never inspect players or send addon messages.
local R={};ns.CompetitorCards=R
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local S,C=ns.Style,ns.Style.color
local names={WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",DRUID="Druid",DEATHKNIGHT="Death Knight",MONK="Monk",DEMONHUNTER="Demon Hunter",EVOKER="Evoker"}
function R.KnownClass(token) return names[token or ""]~=nil end
function R.ClassLabel(token)
    local source=names[token or ""] or "Unknown class"
    local translated=L(source)
    if translated~=source then return translated end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token or ""]) or source
end
function R.Color(token)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[token or ""]
    if c then return c.r,c.g,c.b end
    return C.goldDim[1],C.goldDim[2],C.goldDim[3]
end
-- Reuse the house nine-slice geometry. Class-specific colors live on each
-- recycled card and are updated in place, never in the global palette.
function R.New(frame)
    local face={.055,.055,.06,1}
    local light={.24,.24,.25,1}
    local rim={.44,.36,.25,1}
    local skin=S.Skin(frame,face,{corner=7,edge=rim,light=light,depth=false,shine=.65,shade=0,rim=.94})
    local accent=frame:CreateTexture(nil,"ARTWORK")
    accent:SetPoint("TOPLEFT",frame,"TOPLEFT",3,-6)
    accent:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",3,6)
    accent:SetWidth(2)
    return {skin=skin,face=face,light=light,rim=rim,accent=accent}
end
local function Tint(group,color,r,g,b)
    color[1],color[2],color[3]=r,g,b
    for _,tex in ipairs(group.regions)do tex:SetVertexColor(r,g,b,1)end
end
function R.Paint(card,token,own,warning,sectionColor)
    local r,g,b=R.Color(token)
    if own then r,g,b=unpack(C.gold) end
    if warning then r,g,b=.91,.25,.19 end
    if sectionColor then r,g,b=unpack(sectionColor) end
    local strength=sectionColor and .09 or .14
    Tint(card.skin.groups[1],card.face,.027+r*strength,.028+g*strength,.033+b*strength)
    Tint(card.skin.groups[2],card.light,.12+r*.27,.12+g*.27,.13+b*.27)
    Tint(card.skin.groups[4],card.rim,.15+r*.48,.15+g*.48,.15+b*.48)
    card.accent:SetColorTexture(r,g,b,1)
    card.accent:SetAlpha(sectionColor and .65 or own and 1 or token and .8 or .35)
end
function R.FrameIcon(parent,icon)
    local rim=parent:CreateTexture(nil,"BACKGROUND",nil,6)
    rim:SetPoint("TOPLEFT",icon,"TOPLEFT",-2,2)
    rim:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",2,-2)
    rim:SetColorTexture(.55,.41,.23,.95)
    return rim
end
function R.StatusIcon(texture,key)
    local files={confirmed="ReadyCheck-Ready",ready="ReadyCheck-Ready",
        checking="ReadyCheck-Waiting",waiting="ReadyCheck-Waiting",
        offline="ReadyCheck-NotReady",notready="ReadyCheck-NotReady"}
    local file=files[key]
    if file then
        texture:SetTexture("Interface\\RaidFrame\\"..file)
        texture:SetTexCoord(0,1,0,1);texture:SetVertexColor(1,1,1,1)
    elseif key=="self" then
        texture:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
        texture:SetTexCoord(0,1,0,1);texture:SetVertexColor(1,1,1,1)
    else
        texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        texture:SetTexCoord(0,1,0,1);texture:SetVertexColor(.65,.65,.65,1)
    end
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
    return L(role=="TANK" and "Tank" or role=="HEALER" and "Healer" or role=="DAMAGER" and "DPS" or "Not reported")
end
local function ClassCounts(members)
    local counts,keys={},{}
    for _,m in ipairs(members or {})do
        local token=m.classFile or m.class
        if not R.KnownClass(token) then token="UNKNOWN" end
        if not counts[token] then keys[#keys+1]=token;counts[token]=0 end
        counts[token]=counts[token]+1
    end
    table.sort(keys)
    return counts,keys
end
function R.Composition(members)
    local counts,keys=ClassCounts(members)
    local parts={}
    for _,token in ipairs(keys)do
        local label=token=="UNKNOWN" and L("Unknown") or R.ClassLabel(token)
        local r,g,b=R.Color(token)
        parts[#parts+1]=string.format("|cff%02x%02x%02x%s %d|r",math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5),label,counts[token])
    end
    return table.concat(parts,"  ·  ")
end

-- Blizzard's portrait-role atlas layout, checked against Horizon Suite's
-- EssenceCore.lua. Unknown assignments have no icon.
function R.RoleIcon(role,size)
    local crop=role=="TANK" and "0:19:22:41" or role=="HEALER" and "20:39:1:20" or role=="DAMAGER" and "20:39:22:41"
    if not crop then return "" end
    return ("|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:%d:%d:0:0:64:64:%s|t "):format(size,size,crop)
end
function R.NewCompositionStrip(parent)
    local strip=CreateFrame("Frame",nil,parent)
    strip.chips={}
    return strip
end
function R.PaintCompositionStrip(strip,members,width,height)
    local counts,keys=ClassCounts(members)
    local chipW,chipH,gap=44,26,4
    local cols=math.max(1,math.floor((width+gap)/(chipW+gap)))
    local fit=#keys>0 and math.ceil(#keys/cols)*(chipH+gap)-gap<=height
    strip:SetShown(fit)
    for i,chip in ipairs(strip.chips)do chip:SetShown(false)end
    if not fit then return false end
    for i,key in ipairs(keys)do
        local chip=strip.chips[i]
        if not chip then
            chip=CreateFrame("Frame",nil,strip)
            S.Skin(chip,C.nav,{corner=5,edge=C.goldDim,light=C.goldDim,shine=.30,shade=0,rim=.9})
            chip.icon=chip:CreateTexture(nil,"ARTWORK");chip.icon:SetSize(20,20);chip.icon:SetPoint("LEFT",chip,"LEFT",3,0)
            chip.count=S.Text(chip,"",14,C.pale,true);chip.count:SetPoint("RIGHT",chip,"RIGHT",-5,0)
            chip:EnableMouse(true)
            ns.Tooltips.Bind(chip,function(self)return {title=self.caption,detail=L("Participants with this reported or previously recorded class.")}end)
            strip.chips[i]=chip
        end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT",strip,"TOPLEFT",((i-1)%cols)*(chipW+gap),-math.floor((i-1)/cols)*(chipH+gap))
        chip:SetSize(chipW,chipH)
        R.Icon(chip.icon,key)
        chip.count:SetText(tostring(counts[key]))
        chip.caption=F("%s (%d)",key=="UNKNOWN" and L("Unknown class") or R.ClassLabel(key),counts[key])
        chip:Show()
    end
    return true
end
