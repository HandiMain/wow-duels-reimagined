local _,ns=...
-- Career is a read-only selection of meaningful, already earned milestones.
-- No counters, saved variables, notifications or new accomplishment evaluator.
local K={};ns.CareerMilestones=K
local chapters={
    {"first","Where It All Began","Your earliest retained duel victory.","gladiator","duel"},
    {"placement","The Competitive Journey","Earned a competitive rank.","gladiator","rank"},
    {"unstoppable","Unstoppable","Reached a ten-duel winning streak.","inferno","achievement"},
    {"tourwin","A Champion Is Born","Won a recorded tournament.","coliseum","tournament"},
    {"grandmaster","Among the Elite","Reached Grandmaster rank.","grandmaster","rank"},
    {"tested","Battle Tested","Completed 50 recorded duels.","gladiator","achievement"},
    {"seasoned","Seasoned Fighter","Won 100 recorded duels.","gladiator","achievement"},
    {"untouchable","Untouchable","Won 20 consecutive duels.","inferno","achievement"},
    {"perfection","Perfection","Won 30 consecutive duels.","inferno","achievement"},
    {"born","Born to Duel","Won 500 recorded duels.","glory","achievement"},
    {"thousand","A Thousand Victories","Won 1,000 recorded duels.","glory","achievement"},
    {"tourreign","Reigning Champion","Won five recorded tournaments.","coliseum","tournament"},
    {"legend","Living Legend","Reached Grandmaster in three completed seasons.","grandmaster","rank"},
}
local function Date(n,asOf)
    return type(n)=="number" and n>=1 and n<=4102444800 and n==math.floor(n)
        and (type(asOf)~="number" or n<=asOf) and n or nil
end
function K.Project(data,awards)
    local result={rows={},scope="LOCAL"}
    if not data or data.scope~="LOCAL" or data.storageReason then
        result.reason="Career history is unavailable.";return result
    end
    if not awards or awards.scope~="LOCAL" or awards.storageReason then
        result.reason="Milestone evidence is unavailable.";return result
    end
    local earned={}
    for _,a in ipairs(awards.rows or {}) do
        if a.earned==true and not a.unavailable and not a.testOnly and not a.hidden then
            earned[a.id]=a
        end
    end
    for order,spec in ipairs(chapters) do
        local a=earned[spec[1]]
        if a and (spec[5]~="tournament" or awards.tournamentScope=="TOURNAMENT") then
            local when=Date(a.earnedAt,data.asOf)
            local item={id=spec[1],title=spec[2],body=spec[3],art=spec[4],kind=spec[5],time=when,order=order}
            if item.kind=="duel" and when then
                -- Only enable a direct duel link when the existing dated
                -- achievement uniquely identifies a retained local victory.
                local found,count=nil,0
                for _,duel in ipairs(data.matches or {}) do
                    if duel.kind=="standard" and duel.outcome=="won" and duel.time==when and type(duel.id)=="string" then
                        found=duel.id;count=count+1
                    end
                end
                if count==1 then item.recordID=found end
            end
            if item.kind=="duel" and not item.recordID then item.body="A recorded victory milestone." end
            result.rows[#result.rows+1]=item
        end
    end
    table.sort(result.rows,function(a,b)
        if a.time and b.time and a.time~=b.time then return a.time<b.time end
        if (a.time~=nil)~=(b.time~=nil) then return a.time~=nil end
        return a.order<b.order
    end)
    if #result.rows==0 then result.reason="Your story starts with your first recorded victory." end
    return result
end
