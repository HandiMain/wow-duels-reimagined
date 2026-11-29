local _,ns=...
-- Local, account-wide challenge projection. CompetitiveStorage owns all writes.
-- Reference: Polestar 0.4.1.1 Quests/Tracker.lua and Quests/Timed.lua:
-- event-driven updates and visible-only countdowns; no borrowed implementation.
local Q={};ns.Challenges=Q
local floor,min,max=math.floor,math.min,math.max
local DAY=86400
local function Int(v,lo,hi) return type(v)=="number" and v>=lo and v<=hi and v==floor(v) end
local function Guid(v) return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil end
local function Copy(v)
    if type(v)~="table" then return v end
    local out={};for k,x in pairs(v) do out[k]=Copy(x) end;return out
end
local function Periods(t) return floor(t/DAY),floor((t/DAY+3)/7) end
local function End(id,weekly) return (weekly and ((id+1)*7-3) or id+1)*DAY end
local definitions={
 duels={"The Challenger","Complete %d eligible duels.","Ability_DualWield"},
 wins={"Battleborn","Win %d eligible duels.","INV_Sword_04"},
 unique={"A Worthy Opponent","Duel %d different opponents.","INV_BannerPVP_02"},
 defeated={"Conqueror","Defeat %d different opponents.","INV_Helmet_03"},
 classes={"Know Your Enemy","Duel %d different classes.","INV_Helmet_06"},
 winclasses={"Class Conqueror","Defeat %d different classes.","INV_Sword_48"},
 best={"Unstoppable","Win %d consecutive eligible duels.","Ability_Warrior_BloodBath"},
 rematch={"No Hard Feelings","Win %d rematches after a loss.","Ability_Warrior_Riposte"},
 long60={"Endurance","Complete %d duels lasting at least 1 minute.","INV_Misc_PocketWatch_01"},
 long120={"Lasting Resolve","Complete %d duels lasting at least 2 minutes.","INV_Misc_PocketWatch_01"},
}
local function Pool(spec)
    local p={}
    for _,entry in ipairs(spec) do
        local bucket={};p[#p+1]=bucket
        for n=entry[2],entry[3] do
            local d=definitions[entry[1]]
            bucket[#bucket+1]={key=entry[1],target=n,name=d[1],description=string.format(d[2],n),icon=d[3]}
        end
    end
    return p
end
-- Stable v1 rotation: never reorder these pools without a state migration.
local daily={
 Pool({{"duels",3,7},{"unique",2,4},{"long60",2,4}}),
 Pool({{"wins",2,5},{"best",2,3},{"defeated",2,4}}),
 Pool({{"classes",2,4},{"winclasses",2,3},{"rematch",1,2},{"long120",1,2}}),
}
local weekly={
 Pool({{"duels",15,30},{"unique",6,12},{"long60",5,12}}),
 Pool({{"wins",10,25},{"best",3,5},{"defeated",5,10}}),
 Pool({{"classes",4,7},{"winclasses",3,6},{"rematch",3,8},{"long120",4,10}}),
}
local function Rotation(id,isWeek,client)
    local rows={};local pools=isWeek and weekly or daily
    local salt=client=="forever" and 7 or 0
    for i,pool in ipairs(pools) do
        local offset=id+salt+i*11
        local bucket=pool[offset%#pool+1]
        rows[i]=Copy(bucket[floor(offset/#pool)%#bucket+1])
    end
    -- Rotate objective types first, then targets. Never repeat the same
    -- objective type in a slot in consecutive periods.
    return rows
end
Q.Rotation=Rotation
Q.Rewards={
 daily={{id="challenge-d21",target=21,name="The Challengebound",kind="Exclusive title",icon="INV_Misc_Book_09"},
 {id="challenge-d100",target=100,name="Forged in Battle",kind="Profile background (artwork pending)",icon="INV_Sword_48"},
 {id="challenge-d400",target=400,name="Eternal Champion",kind="Animated background (artwork pending)",icon="INV_BannerPVP_02"}},
 weekly={{id="challenge-w9",target=9,name="Challenger's Crest",kind="Exclusive border",icon="INV_Helmet_06"},
 {id="challenge-w36",target=36,name="The Resolute Challenger",kind="Exclusive title",icon="INV_Misc_Book_09"},
 {id="challenge-w78",target=78,name="Legendary Triumph",kind="Victory effect (artwork pending)",icon="INV_Sword_2H_ArcaniteChampion"}},
}
local function Empty(id)
    return {id=id,duels=0,wins=0,streak=0,best=0,rematch=0,long60=0,long120=0,
        peers={},defeated={},classes={},winclasses={}}
end
local function Size(t) local n=0;for _ in pairs(t) do n=n+1 end;return n end
local function Metrics(p)
    return {duels=p.duels,wins=p.wins,unique=Size(p.peers),defeated=Size(p.defeated),
        classes=Size(p.classes),winclasses=Size(p.winclasses),best=p.best,rematch=p.rematch,
        long60=p.long60,long120=p.long120}
end
local function Class(v) return type(v)=="string" and #v<=24 and v:match("^[A-Z]+$")~=nil end
local function ValidatePeriod(p,week)
    if type(p)~="table" or not Int(p.id,0,50000) then return nil end
    local cap=week and 9 or 3
    local out=Empty(p.id)
    for _,k in ipairs({"duels","wins","streak","best","rematch","long60","long120"}) do
        if not Int(p[k],0,10000) then return nil end;out[k]=p[k]
    end
    if p.wins>p.duels or p.streak>p.best or p.best>p.wins or p.rematch>p.wins or p.long120>p.long60 or p.long60>p.duels then return nil end
    local total=0
    for _,key in ipairs({"peers","defeated","classes","winclasses"}) do
        if type(p[key])~="table" then return nil end
        local n=0
        for k,v in pairs(p[key]) do
            n=n+1
            if key=="peers" then
                if n>1000 or not Guid(k) or not Int(v,1,cap) then return nil end
                total=total+v
            elseif key=="defeated" then
                if n>1000 or not Guid(k) or v~=true or not p.peers[k] then return nil end
            elseif n>32 or not Class(k) or v~=true or (key=="winclasses" and not p.classes[k]) then return nil end
            out[key][k]=v
        end
    end
    if total~=p.duels or Size(p.defeated)>p.wins or Size(p.winclasses)>p.wins or Size(p.classes)>p.duels then return nil end
    if p.priorPeer~=nil or p.priorActor~=nil or p.priorOutcome~=nil then
        if not Guid(p.priorPeer) or not Guid(p.priorActor) or not p.peers[p.priorPeer]
            or (p.priorOutcome~="won" and p.priorOutcome~="lost") then return nil end
        out.priorPeer=p.priorPeer;out.priorActor=p.priorActor;out.priorOutcome=p.priorOutcome
    end
    for k in pairs(p) do if out[k]==nil then return nil end end
    return out
end
function Q.Validate(raw)
    if type(raw)~="table" or raw.version~=1 or not Int(raw.dailyTotal,0,150003)
        or not Int(raw.weeklyTotal,0,25003) then return nil end
    local day,week=ValidatePeriod(raw.day,false),ValidatePeriod(raw.week,true)
    if not day or not week or floor((day.id+3)/7)~=week.id then return nil end
    local clean={version=1,dailyTotal=raw.dailyTotal,weeklyTotal=raw.weeklyTotal,day=day,week=week}
    for k in pairs(raw) do if clean[k]==nil then return nil end end
    return clean
end
local function At(raw,t)
    if not Int(t,1,4102444800) then return nil end
    local day,week=Periods(t)
    local s
    if raw~=nil then s=Q.Validate(raw);if not s then return nil end
    else s={version=1,dailyTotal=0,weeklyTotal=0,day=Empty(day),week=Empty(week)} end
    if s.day.id>day or s.week.id>week then return nil end
    if s.day.id<day then s.day=Empty(day) end
    if s.week.id<week then s.week=Empty(week) end
    return s
end
local function ResetStreak(p)
    p.streak=0;p.priorPeer=nil;p.priorActor=nil;p.priorOutcome=nil
end
local function Complete(p,rows)
    local m=Metrics(p);local n=0
    for _,r in ipairs(rows) do if m[r.key]>=r.target then n=n+1 end end
    return n
end
local function Add(p,row,actor,cap)
    local peer=row.opponent
    if row.kind~="standard" or (row.outcome~="won" and row.outcome~="lost") or not Guid(peer)
        or (p.peers[peer] or 0)>=cap or (not p.peers[peer] and Size(p.peers)>=1000) then
        ResetStreak(p);return false
    end
    p.peers[peer]=(p.peers[peer] or 0)+1;p.duels=p.duels+1
    local class=Class(row.class) and row.class or nil
    if class and (p.classes[class] or Size(p.classes)<32) then p.classes[class]=true else class=nil end
    if type(row.duration)=="number" and row.duration>=60 then
        p.long60=p.long60+1;if row.duration>=120 then p.long120=p.long120+1 end
    end
    if row.outcome=="won" then
        p.wins=p.wins+1;p.defeated[peer]=true
        if class then p.winclasses[class]=true end
        if p.priorPeer==peer and p.priorActor==actor and p.priorOutcome=="lost" then p.rematch=p.rematch+1 end
        p.streak=p.streak+1;p.best=max(p.best,p.streak)
    else p.streak=0 end
    p.priorPeer=peer;p.priorActor=actor;p.priorOutcome=row.outcome
    return true
end
-- Called exactly once, after PersonalHistory accepts a canonical local row,
-- inside the same account/character storage transaction. No fixture path.
function Q.Observe(raw,row,actor,client)
    if type(row)~="table" or not Guid(actor) or row.opponent==actor or not Int(row.time,1,4102444800) then return nil end
    local s=At(raw,row.time);if not s then return nil end
    local d,w=Rotation(s.day.id,false,client),Rotation(s.week.id,true,client)
    local db,wb=Complete(s.day,d),Complete(s.week,w)
    if Add(s.day,row,actor,3) then Add(s.week,row,actor,9) else ResetStreak(s.week) end
    s.dailyTotal=s.dailyTotal+Complete(s.day,d)-db
    s.weeklyTotal=s.weeklyTotal+Complete(s.week,w)-wb
    return Q.Validate(s)
end
function Q.Model(raw,t,client,disabled)
    local out={available=false,daily={},weekly={},dailyTotal=0,weeklyTotal=0}
    local s=At(raw,t)
    if not s then out.reason="Challenge time or progress unavailable";return out end
    out.available=not disabled;out.reason=disabled and "Duel recording is not active" or nil
    out.dailyTotal=s.dailyTotal;out.weeklyTotal=s.weeklyTotal
    for _,kind in ipairs({"daily","weekly"}) do
        local week=kind=="weekly";local p=week and s.week or s.day
        local m=Metrics(p);local rows=Rotation(p.id,week,client)
        for _,r in ipairs(rows) do r.progress=min(r.target,m[r.key]);r.complete=r.progress==r.target end
        out[kind]=rows;out[kind.."Reset"]=End(p.id,week)
        local total=out[kind.."Total"];local reward
        for _,r in ipairs(Q.Rewards[kind]) do if total<r.target then reward=Copy(r);break end end
        if reward then reward.progress=total end
        out[kind.."Reward"]=reward
    end
    return out
end
function Q.RunSelfTest()
    for _,client in ipairs({"retail","forever"}) do
        for _,week in ipairs({false,true}) do
            for i=1,120 do
                local a,b=Rotation(i,week,client),Rotation(i+1,week,client)
                for slot=1,3 do assert(a[slot].key~=b[slot].key) end
            end
        end
    end
    local t=1764547200 -- UTC Monday
    local actor,peer="Player-1-A","Player-1-B"
    local function row(time,outcome,p) return {kind="standard",time=time,outcome=outcome,opponent=p or peer,class="MAGE",duration=120} end
    local a=assert(Q.Observe(nil,row(t,"lost"),actor,"retail"))
    a=assert(Q.Observe(a,row(t+1,"won"),actor,"retail"))
    a=assert(Q.Observe(a,row(t+2,"won"),actor,"retail"))
    local b=assert(Q.Observe(a,row(t+3,"won"),"Player-1-C","retail"))
    assert(b.day.duels==3 and b.week.duels==3 and b.day.rematch==1 and b.day.streak==0)
    local nextDay=assert(Q.Observe(b,row(t+DAY,"won"),actor,"retail"))
    assert(nextDay.day.duels==1 and nextDay.week.duels==4 and nextDay.dailyTotal>=b.dailyTotal)
    local nextWeek=assert(Q.Observe(nextDay,row(t+7*DAY,"won"),actor,"retail"))
    assert(nextWeek.week.duels==1 and nextWeek.weeklyTotal>=nextDay.weeklyTotal)
    assert(not Q.Observe(nextWeek,row(t,"won"),actor,"retail"))
    local model=Q.Model(nextWeek,t+7*DAY,"retail",true)
    assert(not model.available and #model.daily==3 and #model.weekly==3)
    return true
end
