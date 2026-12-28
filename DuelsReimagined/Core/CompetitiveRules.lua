local _,ns=...
-- Trial policy only; chronology is supplied by the isolated rating replay.
local P={}
ns.CompetitiveRules=P
local DAY,WEEK=86400,604800
local WEIGHTS={4,4,4,2,2,1,1}
local BUDGET=48 -- quarters of full rating weight per trailing week and pair
P.ID="elo-trial-2"
function P.NewReplay()
    local pairsByID={}
    return function(record,time)
        local key=record.player1.."|"..record.player2
        local previous=pairsByID[key] or {}
        local keep,day,used={},0,0
        for _,e in ipairs(previous) do
            if time-e.time<WEEK then
                keep[#keep+1]=e;used=used+e.weight
                if time-e.time<DAY then day=day+1 end
            end
        end
        local daily=WEIGHTS[day+1] or 0
        local weight=math.min(daily,BUDGET-used)
        if weight>0 then keep[#keep+1]={time=time,weight=weight} end
        pairsByID[key]=keep
        local reason=weight==4 and "full" or daily==0 and "pair_day" or weight<daily and "pair_week" or "reduced"
        return weight,reason
    end
end
function P.GetSnapshot() return {scope="LOCAL",state="disabled",rankEligible=false,rule=P.ID} end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
