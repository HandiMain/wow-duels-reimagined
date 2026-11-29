local _,ns=...
-- Read-only class projection of canonical local history. No storage or observers.
local M={};ns.ClassMatchups=M
M.MIN_ENCOUNTERS=5
local classic={{"WARRIOR","Warrior"},{"PALADIN","Paladin"},{"HUNTER","Hunter"},{"ROGUE","Rogue"},{"PRIEST","Priest"},{"SHAMAN","Shaman"},{"MAGE","Mage"},{"WARLOCK","Warlock"},{"DRUID","Druid"}}
local extra={{"DEATHKNIGHT","Death Knight"},{"MONK","Monk"},{"DEMONHUNTER","Demon Hunter"},{"EVOKER","Evoker"}}
function M.Roster(client)
    local rows={}
    if client~="forever" and client~="retail" then return rows end
    for _,v in ipairs(classic) do rows[#rows+1]={class=v[1],name=v[2]} end
    if client=="retail" then for _,v in ipairs(extra) do rows[#rows+1]={class=v[1],name=v[2]} end end
    return rows
end
local function NameLess(a,b) return a.name<b.name or (a.name==b.name and a.class<b.class) end
local function More(a,b) if a.total~=b.total then return a.total>b.total end;return NameLess(a,b) end
local function RateMore(a,b)
    if a.total==0 or b.total==0 then return More(a,b) end
    local x,y=a.wins*b.total,b.wins*a.total
    if x~=y then return x>y end;return More(a,b)
end
local function RateLess(a,b)
    local x,y=a.wins*b.total,b.wins*a.total
    if x~=y then return x<y end;return More(a,b)
end
function M.Evaluate(data,filter)
    if filter~="Ranked" and filter~="Unranked" then filter="All Duels" end
    local out={rows=M.Roster(type(data)=="table" and data.client),byClass={},unknown=0,count=0,filter=filter}
    for _,r in ipairs(out.rows) do r.total=0;r.wins=0;r.losses=0;out.byClass[r.class]=r end
    if type(data)~="table" or (data.scope~="LOCAL" and data.scope~="SIMULATED") or data.storageReason or #out.rows==0 then
        out.reason="Class matchup history unavailable";return out
    end
    if data.scope=="LOCAL" and data.recordingDisabled then out.reason="Duel recording is not active";return out end
    local seen={}
    local matches=data.matches or {}
    for i=#matches,1,-1 do
        local m=matches[i]
        if type(m)=="table" and type(m.id)=="string" and not seen[m.id] then
            seen[m.id]=true
            if m.kind=="standard" and (m.outcome=="won" or m.outcome=="lost") and ns.PersonalRecords.MatchFilter(m,filter) then
                out.count=out.count+1
                local class=m.opponentClass or (type(m.identity)=="table" and m.identity.class)
                local r=out.byClass[class]
                if r then
                    r.total=r.total+1
                    if m.outcome=="won" then r.wins=r.wins+1 else r.losses=r.losses+1 end
                else out.unknown=out.unknown+1 end
            end
        end
    end
    for _,r in ipairs(out.rows) do
        if r.total>0 then r.rate=r.wins/r.total end
        if r.total>=M.MIN_ENCOUNTERS then
            if r.wins>r.losses and (not out.strongest or RateMore(r,out.strongest)) then out.strongest=r end
            if r.losses>r.wins and (not out.weakest or RateLess(r,out.weakest)) then out.weakest=r end
        end
    end
    if out.count==0 then out.reason="No recorded duels for this filter" end
    return out
end
function M.Sorted(model,sort)
    local rows={};for i,r in ipairs(model.rows) do rows[i]=r end
    table.sort(rows,sort=="Win rate" and RateMore or sort=="Duels" and More or NameLess)
    return rows
end
function M.RunSelfTest()
    local d={scope="SIMULATED",client="retail",matches={}}
    local function add(id,class,outcome,category,kind,confirmed)
        table.insert(d.matches,1,{id=id,identity=class and {class=class} or nil,outcome=outcome,category=category or "Unranked",kind=kind or "standard",confirmed=confirmed})
    end
    for i=1,10 do add("a"..i,"WARRIOR",i<=8 and "won" or "lost") end
    for i=1,10 do add("b"..i,"MAGE",i<=2 and "won" or "lost","Ranked",nil,true) end
    for i=1,4 do add("c"..i,"ROGUE","won") end
    add("a1","WARRIOR","won");add("unknown",nil,"won");add("evoker","EVOKER","lost","Pending")
    add("death","MAGE","won",nil,"unclassified");add("unfinished","MAGE","unknown")
    local m=M.Evaluate(d,"All Duels")
    assert(#m.rows==13 and m.count==26 and m.unknown==1)
    assert(m.byClass.WARRIOR.total==10 and m.byClass.WARRIOR.rate==.8 and m.strongest.class=="WARRIOR")
    assert(m.weakest.class=="MAGE" and m.byClass.MAGE.rate==.2 and m.byClass.DRUID.rate==nil)
    assert(M.Sorted(m,"Win rate")[1].class=="ROGUE")
    assert(M.Evaluate(d,"Ranked").count==10 and M.Evaluate(d,"Unranked").count==15)
    d.client="forever";m=M.Evaluate(d,"All Duels");assert(#m.rows==9 and m.unknown==2 and not m.byClass.EVOKER)
    table.insert(d.matches,1,{id="class-only",opponentClass="PRIEST",kind="standard",outcome="won",category="Unranked"})
    assert(M.Evaluate(d,"All Duels").byClass.PRIEST.wins==1)
    d.scope="LOCAL";d.recordingDisabled=true;m=M.Evaluate(d,"All Duels");assert(m.count==0 and #m.rows==9 and not m.strongest)
    d.recordingDisabled=false;d.storageReason="bad";assert(M.Evaluate(d,"All Duels").count==0)
    return true
end
