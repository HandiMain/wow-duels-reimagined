local _,ns=...
-- Versioned season policy. No calendar is activated until a release defines an epoch.
local P={ID="elo-season-1",START=1000,PLACEMENT_CREDIT=20,MIN_RIVALS=1,DURATION=84*86400}
ns.SeasonRules=P
P.BALANCED_ID="elo-season-2"
P.GLICKO_ID="g1-season-1"
P.INTEGRITY_ID="g1-season-2"
P.INTEGRITY_SEASON=2
P.RIVAL_BASE=2199
function P.PracticeAge(days)
    if days<0 or days>120 then return 0 end
    return days<=30 and 100 or days<=60 and 75 or days<=90 and 50 or 25
end
-- Glicko uses the same quarter-credit units and division thresholds as Elo.
-- Season 1 uses display ceilings. Later seasons apply them during the rated step.
function P.SkillPoints(skill)
    local gap=skill-P.START
    local raw=gap>=0 and P.START+4*gap or 1000000/(P.START-4*gap)
    return math.max(1,math.floor(raw+.5))
end
function P.GlickoRating(skill,rd,credit,reliable,afterReveal)
    local rating=P.SkillPoints(skill)
    local master=reliable>=3 and rd<=190 or credit>=48 and rd<=155
    if not master then return math.min(2599,rating) end
    if credit<60 or afterReveal<40 or rd>120 then return math.min(2999,rating) end
    return rating
end
function P.Placed(credit,rivals)
    return credit>=P.PLACEMENT_CREDIT and rivals>=P.MIN_RIVALS
end
local function Int(v,lo,hi) return type(v)=="number" and v>=lo and v<=hi and v==math.floor(v) end
function P.Schedule(epoch,asOf)
    if not Int(epoch,1,4102444800) or not Int(asOf,epoch,4102444800) then return nil end
    local n=math.floor((asOf-epoch)/P.DURATION)+1
    if n>64 then return nil end -- development bound, not permanent history capacity
    return {epoch=epoch,asOf=asOf,season=n}
end
function P.SeasonOf(schedule,t)
    if not Int(t,schedule.epoch,schedule.asOf) then return nil end
    return math.floor((t-schedule.epoch)/P.DURATION)+1
end
function P.Reset(rating) return math.floor((P.START+rating)/2+0.5) end
-- Monotone presentation scale, not a second skill engine. Rounding is explicit.
function P.DisplayRating(skill)
    if skill>=P.START then return P.START+5*(skill-P.START) end
    local denominator=P.START+5*(P.START-skill)
    return math.max(1,math.floor((1000000+denominator/2)/denominator))
end
function P.ResetSkill(skill)
    -- Reset in visible points; invert to nearest whole skill unit (<= 2 points error).
    local target=P.Reset(P.DisplayRating(skill))
    if target>=P.START then return P.START+math.floor((target-P.START)/5+0.5) end
    return math.floor(P.START-(1000000/target-P.START)/5+0.5)
end
local names={"Contender","Veteran","Duelist","Master"}
local roman={"I","II","III","IV"}
local grandmasterRating=3000
function P.Rank(rating,credit,rivals)
    if not P.Placed(credit,rivals) then return {name="Unranked",label="Unranked",provisional=true} end
    if rating<1400 then return {name="Aspirant",label="Aspirant",provisional=false} end
    if rating>=grandmasterRating then return {name="Grandmaster",label="Grandmaster",provisional=false} end
    local i=math.floor((rating-1400)/400)+1
    local division=4-math.floor(((rating-1400)%400)/100)
    return {name=names[i],division=division,label=names[i].." "..roman[division],provisional=false}
end
-- Presentation only: find the exact division boundaries through Rank,
-- so inspection cannot drift from the canonical rank policy.
function P.RankProgress(rating,rank)
    if not Int(rating,0,1000000000) or type(rank)~="table" or rank.provisional then return nil end
    local function Label(v) return P.Rank(v,P.PLACEMENT_CREDIT,P.MIN_RIVALS).label end
    local label=Label(rating)
    if label~=rank.label or rating>=grandmasterRating then return nil end
    local lo,hi=0,rating
    while lo<hi do
        local mid=math.floor((lo+hi)/2)
        if Label(mid)==label then hi=mid else lo=mid+1 end
    end
    local first=lo
    lo,hi=rating+1,grandmasterRating
    while lo<hi do
        local mid=math.floor((lo+hi)/2)
        if Label(mid)==label then lo=mid+1 else hi=mid end
    end
    return {nextLabel=Label(lo),remaining=lo-rating,fraction=(rating-first)/(lo-first),nextRating=lo}
end
function P.GetSnapshot() return {scope="LOCAL",state="disabled",rankEligible=false,rule=P.ID} end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
