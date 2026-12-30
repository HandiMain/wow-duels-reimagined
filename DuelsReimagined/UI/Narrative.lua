local _,ns=...
-- Presentation only: one vocabulary for retained local evidence. No new
-- recording, settings, achievement, transport, event or persistence owner.
local N={};ns.Narrative=N
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function number(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function count(v) return number(v) and v>=0 and v==math.floor(v) end
local function localData(d) return type(d)=="table" and d.scope=="LOCAL" and not d.storageReason end
local function standard(r) return type(r)=="table" and r.kind=="standard" and type(r.id)=="string" and r.id~="" end
local function decision(r) return standard(r) and r.category~="Disputed" and (r.outcome=="won" or r.outcome=="lost") end
local function timed(r) return standard(r) and r.category~="Disputed" and number(r.duration) and r.duration>0 end
local function duration(v) return ns.PersonalRecords.Format("longest",v) end
local function choose(key,words)
    -- Stable choice by record ID; never random, never stored, no dependence
    -- on time of viewing. Whole sentences are future localization units.
    local seed=0
    for i=1,#key do seed=(seed*31+key:byte(i))%65521 end
    return words[seed%#words+1]
end
local function outcome(r)
    if r.category=="Disputed" then return L("The outcome is disputed.") end
    if r.outcome=="won" then return L("You won this recorded duel.")
    elseif r.outcome=="lost" then return L("You lost this recorded duel.")
    elseif r.outcome=="they_fled" then return L("Your opponent retreated.")
    elseif r.outcome=="fled" then return L("You retreated.")
    else return L("The duel's outcome was not established.") end
end
local function model(title,body) return {title=L(title),body=body} end
-- History is canonical newest-first. Find the exact record and consult only
-- older retained observations. A future result or a view filter cannot
-- retrospectively create a milestone. Unknowns/retreats break streaks.
function N.Duel(row,data)
    if not localData(data) or not standard(row) then return nil end
    local matches=data.matches or {}
    local at
    for i,r in ipairs(matches) do if r.id==row.id then at=i;row=r;break end end
    if not at or not standard(row) then return nil end
    local title="A Recorded Duel"
    local body=outcome(row)
    if not decision(row) then return model(title,body) end
    local won=row.outcome=="won"
    local olderWins,olderPeer,peerWins,peerLosses,losses,winStreak=0,0,0,0,0,0
    local shortest,longest
    local openLoss,openWin,openPeerWin,openPeerLoss=true,true,true,true
    local peerKnown=type(row.peer)=="string" and row.peer~="" and row.peer~=data.me
    local seen={[row.id]=true}
    for i=at+1,#matches do
        local r=matches[i]
        if standard(r) and not seen[r.id] then
            seen[r.id]=true
            local eligible=decision(r)
            if eligible and r.outcome=="won" then olderWins=olderWins+1 end
            if openLoss then if eligible and r.outcome=="lost" then losses=losses+1 else openLoss=false end end
            if openWin then if eligible and r.outcome=="won" then winStreak=winStreak+1 else openWin=false end end
            if peerKnown and r.peer==row.peer then
                olderPeer=olderPeer+1
                if openPeerWin then if eligible and r.outcome=="won" then peerWins=peerWins+1 else openPeerWin=false end end
                if openPeerLoss then if eligible and r.outcome=="lost" then peerLosses=peerLosses+1 else openPeerLoss=false end end
            end
            if eligible and timed(r) then
                longest=math.max(longest or r.duration,r.duration)
                if r.outcome=="won" then shortest=math.min(shortest or r.duration,r.duration) end
            end
        end
    end
    if won and olderWins==0 then
        title="First Blood";body=L("This is your earliest victory in retained duel history.")
    elseif won and peerLosses>=2 then
        title="Breaking the Pattern";body=F("You won after %d consecutive recorded losses to this opponent.",peerLosses)
    elseif won and losses>=2 then
        title=choose(row.id,{"Back on Your Feet","Turning the Tide"})
        body=F("You ended a streak of %d recorded defeats.",losses)
    elseif won and timed(row) and shortest and row.duration<shortest then
        title="Swift Victory";body=L("This was your shortest timed victory in retained history at that point.")
    elseif timed(row) and longest and row.duration>longest then
        title="A Battle of Endurance";body=L("This was your longest timed, resolved duel in retained history at that point.")
    elseif peerKnown and olderPeer==0 then
        title="A New Challenger";body=body.." "..L("Your first retained encounter with this opponent.")
    elseif won and peerWins>=1 then
        title="A Familiar Rival";body=F("You recorded %d consecutive victories against this opponent.",peerWins+1)
    elseif won and winStreak>=1 then
        title=choose(row.id,{"The Winning Streak Continues","Another Victory"})
        body=F(choose(row.id,{"You won %d recorded duels in a row.","This victory brought your recorded winning streak to %d."}),winStreak+1)
    elseif peerKnown then
        body=body.." "..F("Recorded encounter %d with this opponent.",olderPeer+1)
    end
    return model(title,body)
end
-- Sample values are observations, not reconstructed health curves. No
-- causal claims about spells, tactical errors, intent or continuous health.
function N.Combat(record,story,analysis)
    if type(record)~="table" or record.scope~="LOCAL" or record.state~="Completed" then return nil end
    local low=story and story.low
    if not low or not number(low.health) or low.health<0 or low.health>100 or not number(low.ms) or not number(record.elapsed) or low.ms<0 or low.ms>record.elapsed then
        return nil
    end
    local hp=F("%.0f%%",low.health)
    if record.outcome=="won" and low.health>0 and low.health<=10 and low.ms<record.elapsed then
        local later
        for _,sample in ipairs(analysis and analysis.samples or {}) do
            if number(sample.ms) and sample.ms>low.ms and sample.ms<=record.elapsed and number(sample.health)
                and sample.health>=low.health+10 and sample.health<=100 then later=sample;break end
        end
        if later then
            return model("Against the Odds",F("Your recorded health reached %s, then rose to %.0f%% before the victory.",hp,later.health))
        end
        return model("Against the Odds",F("You won after a recorded health sample of %s.",hp))
    end
    return model("Your Duel in Focus",F("Your lowest recorded health sample was %s.",hp))
end
function N.Rival(row,data)
    if not localData(data) or type(row)~="table" or not count(row.total) or row.total==0 or not count(row.wins) or not count(row.losses) or row.wins+row.losses~=row.total then return nil end
    local recent=row.recent or {}
    local body=F("You've won %d of %d retained resolved duels against this rival.",row.wins,row.total)
    if #recent>=5 then
        local wins=0
        for i=1,5 do if recent[i].outcome=="won" then wins=wins+1 end end
        local earlyLosses=#recent>=8
        if earlyLosses then
            for i=#recent-2,#recent do if recent[i].outcome~="lost" then earlyLosses=false;break end end
        end
        if earlyLosses then body=body..F(" Your earliest three retained results were losses; you won %d of the last five.",wins)
        else body=body..F(" You won %d of the latest five.",wins) end
    end
    local earliest=recent[#recent]
    if earliest and number(earliest.time) and earliest.time>=1 and earliest.time<=4102444800 and ns.HistoryRecap then
        local label=ns.HistoryRecap.DayLabel(math.floor(earliest.time/86400))
        if label then body=body.." "..F("Earliest retained result: %s (UTC).",label) end
    end
    return model("A Familiar Rival",body)
end
-- Use the existing insights owner's equal, non-overlapping eligible samples.
function N.Progress(m)
    if type(m)~="table" or m.scope~="LOCAL" or not count(m.count) or m.count==0 or not count(m.wins) or m.wins>m.count then return nil end
    local body=F("You've won %d of %d eligible retained duels in this view.",m.wins,m.count)
    if (m.period==20 or m.period==50) and m.count==m.period and number(m.rateDelta) and number(m.previousRate) and math.abs(m.rateDelta)<=1 then
        local pp=math.floor(math.abs(m.rateDelta)*100+.5)
        if pp==0 then body=body.." "..F("Your win rate matches the preceding %d eligible duels.",m.period)
        else body=body.." "..F(m.rateDelta>0 and "Your win rate rose by %d percentage points versus the preceding %d." or "Your win rate fell by %d percentage points versus the preceding %d.",pp,m.period) end
    end
    return model("Your Recent Form",body)
end
function N.Session(item,data)
    if not localData(data) or type(item)~="table" or not count(item.wins) or not count(item.losses) or not count(item.unknown) or not count(item.total)
        or item.wins+item.losses+item.unknown~=item.total or item.total==0 then return nil end
    local title=item.unknown==0 and item.wins>item.losses and "A Winning Session" or "Your Dueling Session"
    local body=F("You recorded %d wins and %d losses.",item.wins,item.losses)
    local members=item.members or {}
    local best,run,shortest,retreat=0,0,nil,false
    for i=#members,1,-1 do
        local r=members[i]
        if r.outcome=="fled" or r.outcome=="they_fled" then retreat=true end
        if decision(r) and r.outcome=="won" then
            run=run+1;best=math.max(best,run)
            if timed(r) then shortest=math.min(shortest or r.duration,r.duration) end
        else run=0 end
    end
    if retreat then body=F("You recorded %d wins and %d losses (retreats included).",item.wins,item.losses) end
    if item.unknown>0 then body=body..F(" %d unresolved.",item.unknown) end
    if best>=2 then body=body..F(" Best knockout streak: %d wins.",best) end
    -- Compare only with timed wins before the oldest session member; never
    -- compare a past session against future records or announce a lifetime PB.
    if shortest and #members>0 then
        local oldest=members[#members].id
        local found,prior=false,nil
        local seen={}
        for _,r in ipairs(data.matches or {}) do
            if found and decision(r) and r.outcome=="won" and timed(r) and not seen[r.id] then prior=math.min(prior or r.duration,r.duration) end
            seen[r.id]=true
            if r.id==oldest then found=true end
        end
        if prior and shortest<prior then body=body.." "..F("New shortest timed victory in retained history: %s.",duration(shortest)) end
    end
    return model(title,body)
end
function N.Career(item,data)
    if not localData(data) or not item or item.kind~="duel" or type(item.recordID)~="string" then return nil end
    for _,row in ipairs(data.matches or {}) do
        if row.id==item.recordID and decision(row) and row.outcome=="won" and timed(row) then
            return L(item.body).." "..F("Elapsed: %s (countdown included).",duration(row.duration))
        end
    end
end

-- Actual attributable totals only. Missing fields are omitted, not zero.
function N.Metrics(view)
    if not view or not view.metrics or not ns.CombatReviewMetrics then return nil end
    local M=ns.CombatReviewMetrics
    local t=view.metrics.totals;local words={}
    if t.damage~=nil then words[#words+1]=F("You dealt %s recorded damage.",M.Format(t.damage)) end
    if t.healing~=nil then words[#words+1]=F("Your recorded healing done was %s.",M.Format(t.healing)) end
    if t.taken~=nil then words[#words+1]=F("You took %s recorded damage.",M.Format(t.taken)) end
    if t.absorbs~=nil then words[#words+1]=F("The meter recorded %s absorbs.",M.Format(t.absorbs)) end
    local group=view.spells.damage
    if group and group.complete and group.rows[1] and group.total>0 then
        words[#words+1]=F("Your largest recorded spell share was %.1f%% of damage.",100*group.rows[1].amount/group.total)
    end
    return #words>0 and table.concat(words," ") or nil
end

-- Comparison wording describes observations, not skill, causal claims or
-- an unrecorded opponent's behavior.
function N.Comparison(model)
    if not model then return L("Complete another eligible duel to compare recordings.") end
    local a,b=model.left,model.right
    local words={}
    if a.defense and b.defense then
        local delta=a.defense.ms-b.defense.ms
        words[#words+1]=delta==0 and L("Your first recorded defensive activation occurred at the same elapsed time.")
            or F(delta<0 and "Your first recorded defensive activation occurred %.1fs earlier in the selected duel." or "Your first recorded defensive activation occurred %.1fs later in the selected duel.",math.abs(delta)/1000)
    end
    if a.low and b.low then
        words[#words+1]=F("Your lowest recorded health samples were %.0f%% and %.0f%%.",a.low.health,b.low.health)
    end
    if model.current.interrupts~=model.previous.interrupts then
        words[#words+1]=F("Recorded interrupted cast events: %d versus %d. Their cause is not established.",model.current.interrupts,model.previous.interrupts)
    end
    if model.metrics and not model.metrics.estimate and ns.CombatReviewMetrics then
        for _,r in ipairs(model.metrics.rows)do
            if r.key=="damage" and r.left~=r.right then
                words[#words+1]=F("Recorded damage: %s versus %s. Totals depend on duel length.",ns.CombatReviewMetrics.Format(r.left),ns.CombatReviewMetrics.Format(r.right))
                break
            end
        end
    end
    if #words==0 then words[1]=L("Compare the recorded spell counts and timings. There is not enough shared context for a more specific observation.") end
    return table.concat(words,"\n").."\n"..L("Different situations, duel lengths and recording coverage can affect these observations.")
end
