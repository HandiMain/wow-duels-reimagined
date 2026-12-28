local _,ns=...
-- Read-only projection of validated personal snapshots. No new storage.
local E={};ns.LoadoutEvolution=E
E.slots={{1,"Head"},{2,"Neck"},{3,"Shoulders"},{15,"Back"},{5,"Chest"},{9,"Wrists"},{10,"Hands"},{6,"Waist"},{7,"Legs"},{8,"Feet"},{11,"Ring 1"},{12,"Ring 2"},{13,"Trinket 1"},{14,"Trinket 2"},{16,"Main Hand"},{17,"Off Hand"}}
local function ItemID(g)
    return g and (g.id or g.link and tonumber(g.link:match("|Hitem:(%d+)")))
end
local function Payload(g)return g and g.link and g.link:match("|H(item:[%d:%-]+)|h")end
local function Exact(a,b)
    if not a or not b then return false end
    if a.empty or b.empty then return a.empty==true and b.empty==true end
    return Payload(a)~=nil and Payload(a)==Payload(b) and (not a.level or not b.level or a.level==b.level)
end
-- Compare the documented enchant/socket prefix only when both links
-- retain the complete numeric prefix. Missing trailing fields are unknown.
-- https://warcraft.wiki.gg/wiki/ItemLink ; client-specific extensions
-- remain opaque and temporary enchants are not represented.
local function ModificationFields(payload)
    local f={}
    for v in (payload:sub(6)..":"):gmatch("(.-):")do f[#f+1]=v end
    if #f<6 then return nil end
    for i=1,6 do
        if f[i]~="" and not f[i]:match("^%d+$")then return nil end
        f[i]=tonumber(f[i]) or 0
    end
    return f
end
local function GearChange(a,b)
    if not a or not b then return "unknown","Not recorded on both sides" end
    if a.empty and b.empty then return "same","Both empty" end
    if a.empty then return "replaced","Equipped" end
    if b.empty then return "replaced","Removed" end
    local x,y=ItemID(a),ItemID(b)
    if x and y and x~=y then return "replaced","Different item" end
    if not x or not y then return "unknown","Item identity unavailable" end
    local detail={}
    if a.level and b.level and a.level~=b.level then detail[#detail+1]="Recorded item level changed" end
    local l,r=Payload(a),Payload(b)
    if l and r and l~=r then
        local p,q=ModificationFields(l),ModificationFields(r)
        if p and q then
            if p[2]~=q[2] then detail[#detail+1]="Enchant field changed" end
            for i=3,6 do if p[i]~=q[i] then detail[#detail+1]="Gem field changed";break end end
        end
        if #detail==0 then detail[1]="Item link variant changed" end
    end
    if #detail>0 then return "modified",table.concat(detail,"; ") end
    if not l or not r then return "unknown","Same item ID; full variant not recorded" end
    return "same","Same recorded item link"
end
local function TalentMap(rows)
    local map,trees={},{}
    for _,n in ipairs(rows or {})do map[n.id]=n;trees[n.tree]=true end
    return map,trees
end
local function SameKeys(a,b)
    for k in pairs(a)do if not b[k]then return false end end
    for k in pairs(b)do if not a[k]then return false end end
    return true
end
local function Union(a,b)
    local keys,seen={},{}
    for _,m in ipairs({a,b})do for k in pairs(m)do if not seen[k]then keys[#keys+1]=k;seen[k]=true end end end
    table.sort(keys);return keys
end
function E.Compare(a,b)
    if not a or not b or a.client~=b.client or a.scope~=b.scope or not a.loadout or not b.loadout then return nil end
    local x,y=a.loadout,b.loadout
    local out={gear={},talents={},pvp={},counts={same=0,replaced=0,modified=0,moved=0,unknown=0},specLeft=x.spec,specRight=y.spec}
    local gx,gy=x.gear or {},y.gear or {}
    for _,s in ipairs(E.slots)do
        local id,name=s[1],s[2];local old,new=gx[id],gy[id]
        local kind,detail=GearChange(old,new)
        local other=({[11]=12,[12]=11,[13]=14,[14]=13})[id]
        if kind=="replaced" and other and old and new and not old.empty and not new.empty and Exact(old,gy[other]) and Exact(gx[other],new) then
            kind,detail="moved","Swapped paired slots"
        end
        out.gear[#out.gear+1]={slot=id,name=name,left=old,right=new,kind=kind,detail=detail}
        out.counts[kind]=out.counts[kind]+1
    end
    local mx,tx=TalentMap(x.talents);local my,ty=TalentMap(y.talents)
    out.talentKnown=x.talentRead==true and y.talentRead==true and not x.talentPartial and not y.talentPartial
        and next(tx)~=nil and SameKeys(tx,ty) and not (x.spec and y.spec and x.spec~=y.spec)
    if out.talentKnown then
        for _,id in ipairs(Union(mx,my))do
            local l,r=mx[id],my[id]
            -- Missing nodes may be invisible choices, not zero ranks.
            if not l or not r or l.tree~=r.tree then out.talentKnown=false
            elseif l.rank~=r.rank or (l.rank>0 and r.rank>0 and l.spell and r.spell and l.spell~=r.spell) then
                out.talents[#out.talents+1]={left=l,right=r,name=r.name or l.name or ("Talent #"..id),
                    detail=l.rank~=r.rank and ("Rank "..l.rank.." -> "..r.rank) or "Selected spell changed",
                    nameKey=not (r.name or l.name) and "Talent #%d" or nil,nameID=id,
                    rankFrom=l.rank~=r.rank and l.rank or nil,rankTo=l.rank~=r.rank and r.rank or nil}
            elseif l.rank>0 and r.rank>0 and (not l.spell or not r.spell) then out.talentKnown=false end
        end
    end
    out.pvpKnown=a.client=="retail" and x.pvpRead==true and y.pvpRead==true and not (x.spec and y.spec and x.spec~=y.spec)
    if out.pvpKnown then
        local l,r={},{}
        for _,v in ipairs(x.pvp or {})do l[v.id]=v end
        for _,v in ipairs(y.pvp or {})do r[v.id]=v end
        for _,id in ipairs(Union(l,r))do if not l[id] or not r[id]then
            local v=r[id] or l[id];out.pvp[#out.pvp+1]={left=l[id],right=r[id],name=v.name or ("PvP talent #"..id),detail=r[id] and "Selected" or "Removed",nameKey=not v.name and "PvP talent #%d" or nil,nameID=id}
        end end
    end
    out.same=out.counts.same==#E.slots and not x.gearPartial and not y.gearPartial and out.talentKnown and #out.talents==0
        and (a.client~="retail" or out.pvpKnown and #out.pvp==0) and x.spec==y.spec
    return out
end
function E.Candidates(record,id,settings)
    local rows,seen={},{}
    for _,saved in ipairs({false,true})do
        for _,key in ipairs(settings.GetAcademyReviewIDs(saved))do
            if key~=id and not seen[key]then
                seen[key]=true
                local s=settings.GetAcademyReviewSummary(key)
                if s and s.client==record.client and s.scope==record.scope then rows[#rows+1]={id=key,summary=s}end
            end
        end
    end
    table.sort(rows,function(a,b)
        local e=record.evidence or {}
        local function Score(s)return e.opponentClass and e.opponentClass==s.opponentClass and 1 or 0 end
        local x,y=Score(a.summary),Score(b.summary)
        if x~=y then return x>y end
        return a.id>b.id
    end)
    return rows
end
function E.Performance(a,b)
    if not a or not b or a.scope~=b.scope or a.client~=b.client then return {} end
    local rows={{label="Result",left=a.outcome,right=b.outcome},{label="Elapsed (including countdown)",left=a.elapsed,right=b.elapsed,time=true},{label="Recorded events",left=#a.rows,right=#b.rows}}
    local metrics=ns.CombatReviewMetrics and ns.CombatReviewMetrics.Compare(a,b)
    for _,v in ipairs(metrics and metrics.rows or {})do rows[#rows+1]=v end
    return rows
end
