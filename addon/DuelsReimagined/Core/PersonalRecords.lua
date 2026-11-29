local _,ns=...
-- Read-only projection of the existing personal match history and season replay.
-- No additional SavedVariables, event subscribers, rating or reward machinery.
local R={};ns.PersonalRecords=R
R.Rows={
    {key="fastest",label="Shortest Victory",description="Fastest recorded win, including countdown."},
    {key="longest",label="Longest Duel",description="Longest recorded duel, including countdown."},
    {key="streak",label="Longest Winning Streak",description="Most consecutive wins in this duel filter."},
    {key="dailyWins",label="Most Wins in a Day",description="Highest number of wins on one UTC day."},
    {key="dailyDuels",label="Most Duels in a Day",description="Highest number of duels on one UTC day."},
    {key="rating",label="Highest Rating",description="Best recorded rating across all seasons."},
    {key="rival",label="Most Wins vs One Opponent",description="Most wins against the same known rival."},
    {key="days",label="Consecutive Days Dueling",description="Most consecutive UTC days with a duel."},
}
local function Num(v) return type(v)=="number" and v==v and v>=0 and v<math.huge end
local function Time(v) return Num(v) and v>=1 and v<=4102444800 and v==math.floor(v) end
local function Max(values,key,n)
    if Num(n) and (values[key]==nil or n>values[key]) then values[key]=n end
end
local function Mode(row,filter)
    if filter=="All Duels" then return true end
    if filter=="Ranked" then return row.confirmed==true and (row.category=="Ranked" or row.category=="Rating capped") end
    return row.category=="Unranked"
end
R.MatchFilter=Mode
function R.Evaluate(data,filter,profile)
    if filter~="Ranked" and filter~="Unranked" then filter="All Duels" end
    local out={filter=filter,values={},count=0,scope=data and data.scope}
    if type(data)~="table" or (data.scope~="LOCAL" and data.scope~="SIMULATED") or data.storageReason then
        out.reason="Personal records unavailable";return out
    end
    if data.scope=="LOCAL" and data.recordingDisabled then
        out.reason="Duel recording is not active";return out
    end
    local v=out.values
    local wins,duels,rivals,seen={},{},{},{}
    local streak=0
    -- The shared competitive preview exposes newest-first rows. Replaying in
    -- reverse preserves observation order, including interrupted streaks.
    for i=#(data.matches or {}),1,-1 do
        local row=data.matches[i]
        if type(row)=="table" and type(row.id)=="string" and not seen[row.id] then
            seen[row.id]=true
            local valid=row.kind=="standard" and (row.outcome=="won" or row.outcome=="lost")
            if not valid then streak=0
            elseif Mode(row,filter) then
                out.count=out.count+1
                local won=row.outcome=="won"
                if Num(row.duration) and row.duration>0 then
                    Max(v,"longest",row.duration)
                    if won and (v.fastest==nil or row.duration<v.fastest) then v.fastest=row.duration end
                end
                if won then
                    streak=streak+1;Max(v,"streak",streak)
                    if type(row.peer)=="string" and row.peer~="" and row.peer~=data.me then
                        rivals[row.peer]=(rivals[row.peer] or 0)+1;Max(v,"rival",rivals[row.peer])
                    end
                else streak=0 end
                if Time(row.time) and (not Time(data.asOf) or row.time<=data.asOf) then
                    local day=math.floor(row.time/86400)
                    duels[day]=(duels[day] or 0)+1;Max(v,"dailyDuels",duels[day])
                    if won then wins[day]=(wins[day] or 0)+1;Max(v,"dailyWins",wins[day]) end
                end
            end
        end
    end
    local dates={};for day in pairs(duels) do dates[#dates+1]=day end;table.sort(dates)
    local previous,run=nil,0
    for _,day in ipairs(dates) do
        run=previous and day==previous+1 and run+1 or 1
        Max(v,"days",run);previous=day
    end
    -- The existing season profile is the only authority for rating peaks.
    if filter~="Unranked" and type(profile)=="table" then
        Max(v,"rating",profile.peakRating)
        for _,season in ipairs(profile.seasons or {}) do Max(v,"rating",season.peakRating) end
    end
    if out.count==0 and v.rating==nil then out.reason="No recorded duels for this filter" end
    return out
end
function R.Format(key,value,filter)
    if key=="rating" and filter=="Unranked" then return "N/A" end
    if not Num(value) then return "—" end
    if key=="fastest" or key=="longest" then
        if value<60 then return string.format("%.1fs",value) end
        local s=math.floor(value)
        if s>=3600 then return string.format("%dh %02dm",math.floor(s/3600),math.floor(s/60)%60) end
        return string.format("%dm %02ds",math.floor(s/60),s%60)
    end
    return tostring(math.floor(value)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end
-- Pure comparison; no initial records, ties, hidden decimal improvements or test writes.
local priority={"rating","streak","fastest","longest","dailyWins","dailyDuels","rival","days"}
function R.Improvements(before,after)
    local changes={}
    if type(before)~="table" or type(after)~="table" then return changes end
    for _,key in ipairs(priority) do
        local old,new=before[key],after[key]
        if Num(old) and Num(new) and (key=="fastest" and new<old or key~="fastest" and new>old)
            and R.Format(key,old)~=R.Format(key,new) then
            for index,row in ipairs(R.Rows) do
                if row.key==key then
                    changes[#changes+1]={key=key,index=index,label=row.label,old=old,new=new};break
                end
            end
        end
    end
    return changes
end
function R.RunNotificationSelfTest()
    local a=R.Improvements({fastest=12.6,streak=16,rating=2400,dailyWins=3},
        {fastest=8.4,streak=17,rating=2450,dailyWins=3,days=1})
    assert(#a==3 and a[1].key=="rating" and a[2].index==3 and a[3].index==1)
    assert(#R.Improvements({fastest=8.4,streak=17},{fastest=9,streak=17})==0)
    assert(#R.Improvements({}, {fastest=8.4,streak=1})==0)
    assert(#R.Improvements({fastest=8.44},{fastest=8.41})==0)
    return true
end
function R.RunSelfTest()
    local t=172800
    local function row(id,outcome,category,duration,day,peer,kind,confirmed)
        return {id=id,outcome=outcome,category=category,duration=duration,time=day and t+day*86400,peer=peer,kind=kind or "standard",confirmed=confirmed}
    end
    local a=row("a","won","Unranked",15,0,"r1")
    local b=row("b","won","Ranked",8.4,0,"r1",nil,true)
    local c=row("c","lost","Ranked",758,1,"r2",nil,true)
    local d=row("d","won","Unranked",20,2,"r1")
    local e=row("e","unknown","Unranked",100,2,"r1")
    local f=row("f","won","Rating capped",10,4,"r2",nil,true)
    local g=row("g","won","Disputed",12,nil,"r2")
    local data={scope="SIMULATED",me="me",matches={g,f,e,d,c,b,a,a},asOf=t+5*86400}
    local p={peakRating=1700,seasons={{peakRating=2450},{peakRating=1800}}}
    local all=R.Evaluate(data,"All Duels",p)
    assert(all.count==6 and all.values.fastest==8.4 and all.values.longest==758)
    assert(all.values.streak==2 and all.values.dailyWins==2 and all.values.dailyDuels==2 and all.values.days==3 and all.values.rival==3 and all.values.rating==2450)
    local ranked=R.Evaluate(data,"Ranked",p)
    assert(ranked.count==3 and ranked.values.streak==1 and ranked.values.rating==2450)
    local unranked=R.Evaluate(data,"Unranked",p)
    assert(unranked.count==2 and unranked.values.fastest==15 and unranked.values.rating==nil and unranked.values.days==1)
    assert(R.Format("rating",nil,"Unranked")=="N/A" and R.Format("longest",758)=="12m 38s" and R.Format("rating",2450)=="2,450")
    local disabled=R.Evaluate({scope="LOCAL",recordingDisabled=true,matches=data.matches},"All Duels",p)
    assert(disabled.count==0 and next(disabled.values)==nil and disabled.reason)
    assert(next(R.Evaluate({scope="LOCAL",storageReason="bad"},"All Duels",p).values)==nil)
    assert(next(R.Evaluate({scope="LOCAL",matches={}},"All Duels").values)==nil)
    return true
end
