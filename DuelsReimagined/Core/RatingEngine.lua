local _,ns=...
-- One chronological replay. Historical Elo remains bound to its original
-- statements. Ratings are always projections, never saved as match evidence.
local P={}
ns.RatingEngine=P
local START,PLACEMENTS,K_NEW,K_BASE=1500,10,40,24
local RULE="elo-trial-1"
-- Win probability in basis points at positive gaps 0,50,...,800.
-- Frozen integer lookup + interpolation avoids runtime exponent/rounding drift.
local EXPECT={5000,5715,6401,7034,7597,8083,8490,8823,9091,9302,9468,9595,9693,9768,9825,9868,9901}
local function Expected(a,b)
    local gap=a-b;local d=math.min(math.abs(gap),800)
    local i=math.floor(d/50)+1;local rem=d%50
    local p=EXPECT[i]
    if rem>0 then p=p+math.floor(((EXPECT[i+1]-p)*rem+25)/50) end
    return gap<0 and 10000-p or p
end
local function K(n,placements) return n<(placements or PLACEMENTS) and K_NEW or K_BASE end
local function Step(w,l,weight,protected,placements)
    weight=weight or 4
    local p=Expected(w.rating,l.rating)
    if weight==0 then return 0,0,p end
    local wg=protected and w.credit/4 or w.games
    local lg=protected and l.credit/4 or l.games
    local wk,lk=K(wg,placements),K(lg,placements)
    local gain=math.floor((wk*(10000-p)*weight+20000)/40000)
    local loss=math.floor((lk*(10000-p)*weight+20000)/40000)
    w.credit=w.credit+weight;l.credit=l.credit+weight
    w.rating=w.rating+gain;l.rating=l.rating-loss
    w.games=w.games+1;l.games=l.games+1;w.wins=w.wins+1;l.losses=l.losses+1
    return gain,loss,p,wk,lk
end
local function Player() return {rating=START,games=0,wins=0,losses=0,credit=0} end
local Q=math.log(10)/400
local function Round(v) return math.floor(v*1000+.5)/1000 end
local function Inflate(p,t)
    local elapsed=p.lastRated and t-p.lastRated or 0
    return math.min(350,math.sqrt(p.rd*p.rd+1225*elapsed/604800))
end
-- One match per period. Information and score are both fractional.
local function Contribution(skill,peer,peerRD,won,weight)
    local g=1/math.sqrt(1+3*(Q*peerRD/math.pi)^2)
    local e=1/(1+math.exp(-Q*g*(skill-peer)))
    return weight*Q*Q*g*g*e*(1-e),weight*Q*g*(won-e),e
end
local function Posterior(skill,rd,information,score)
    local variance=1/(1/(rd*rd)+information)
    return Round(math.max(-2000,math.min(4000,skill+variance*score))),
        Round(math.max(50,math.min(350,math.sqrt(variance))))
end
local function GlickoStep(w,l,weight,t)
    if weight==0 then return end
    local wr,lr=Inflate(w,t),Inflate(l,t)
    local wi,ws,expected=Contribution(w.rating,l.rating,lr,1,weight/4)
    local li,ls=Contribution(l.rating,w.rating,wr,0,weight/4)
    local function Credit(p,rival,id,priorRD)
        if ns.SeasonRules.Placed(p.credit,p.rivalCount) then
            p.afterReveal=p.afterReveal+weight
        end
        if priorRD<=120 and ns.SeasonRules.Placed(rival.credit,rival.rivalCount)
            and not p.reliable[id] then
            p.reliable[id]=true;p.reliableCount=p.reliableCount+1
        end
    end
    Credit(w,l,l.id,lr);Credit(l,w,w.id,wr)
    w.rating,w.rd=Posterior(w.rating,wr,wi,ws)
    l.rating,l.rd=Posterior(l.rating,lr,li,ls)
    w.lastRated=t;l.lastRated=t
    w.credit=w.credit+weight;l.credit=l.credit+weight
    w.games=w.games+1;l.games=l.games+1;w.wins=w.wins+1;l.losses=l.losses+1
    return math.floor(expected*10000+.5)
end

-- Season-local evidence. Only earlier, credited results can establish a
-- rival. No account guesses, peer scores, extra messages or saved fields.
local function NewIntegrity(policy)
    local players={}
    local function PlayerEvidence(id)
        local e=players[id]
        if not e then
            e={peers={},played=0,distinct=0,beat=0,wins=0,regular=0,broad=0}
            players[id]=e
        end
        return e
    end
    local function Pair(e,id)
        local p=e.peers[id]
        if not p then p={played=0,beat=0,regular=0,broad=0};e.peers[id]=p end
        return p
    end
    local function Met(e,p,weight)
        if p.played<4 and p.played+weight>=4 then e.distinct=e.distinct+1 end
        p.played=p.played+weight;e.played=e.played+weight
    end
    local function Earn(e,p,field,weight)
        local add=math.min(12-p[field],weight)
        p[field]=p[field]+add;e[field]=e[field]+add
    end
    return function(w,l,weight,opponentRating)
        local a,b=PlayerEvidence(w.id),PlayerEvidence(l.id)
        local ab,ba=Pair(a,l.id),Pair(b,w.id)
        local placed=policy.Placed(l.credit,l.rivalCount)
        local regular=placed and b.played-ba.played>=8
        local broad=regular and b.distinct-(ba.played>=4 and 1 or 0)>=2 and b.beat-ba.beat>=4
        if regular then Earn(a,ab,"regular",weight) end
        if broad then Earn(a,ab,"broad",weight) end
        if policy.Placed(w.credit,w.rivalCount) then Met(b,ba,weight) end
        if placed then
            Met(a,ab,weight)
            if b.wins>=4 then a.beat=a.beat+weight;ab.beat=ab.beat+weight end
        end
        a.wins=a.wins+weight
        -- Each full win opens 100 points of headroom, never a bonus.
        -- One rival can supply at most three such wins per tier.
        local base=policy.RIVAL_BASE
        if not regular then return base,"rivals" end
        local limit=math.min(base+25*a.regular,2499)
        if not broad then return limit,"rivals" end
        if a.broad<36 then return math.max(limit,base+25*a.broad),"rivals" end
        return math.max(2999,opponentRating+1700),"stronger"
    end
end
local function IntegrityStep(policy,guard,w,l,weight,t,beforeL)
    if weight==0 then return end
    local limit,why=guard(w,l,weight,beforeL)
    local oldW,oldL=w.rating,l.rating
    local expected=GlickoStep(w,l,weight,t)
    local normal=policy.GlickoRating(4000,w.rd,w.credit,w.reliableCount,w.afterReveal)
    if normal<limit then limit,why=normal,"confidence" end
    -- Limit the estimate itself. No hidden windfall after a single new
    -- opponent. A change in uncertainty cannot demote a winner.
    local maximum=policy.START+(limit-policy.START)/4
    if w.rating>maximum then
        w.rating=math.max(oldW,maximum)
        if policy.SkillPoints(w.rating)==policy.SkillPoints(oldW) then
            -- A blocked win costs neither player rating. Both still get
            -- the same placement credit and evidence for this match.
            w.rating,l.rating=oldW,oldL
            return expected,why
        end
    end
    return expected
end

-- Only an isolated simulation may supply two matching practice views.
-- No local-only history or peer-supplied rating can affect a live replay.
local function Seed(p,views,client,epoch,cutoff,first)
    if type(views)~="table" then return end
    local function Read(view)
        if type(view)~="table" or view.scope~="PRACTICE" or view.cutoff~=cutoff
            or view.first~=first or type(view.entries)~="table" or #view.entries>20 then return end
        local rows,seen={},{}
        for _,entry in ipairs(view.entries) do
            local r=type(entry)=="table" and ns.ResultConfirmation.ValidatePracticeRecord(entry.record)
            if not r or r.client~=client or seen[r.id] or r.time1<epoch or r.time2<epoch
                or r.player1~=p.id and r.player2~=p.id then return end
            seen[r.id]=true
            local t=math.max(r.time1,r.time2)
            local days=math.floor((cutoff-t)/86400)
            if days<=120 and (t<cutoff or t==cutoff and r.id:sub(3)<first) then
                rows[#rows+1]={record=r,time=t,age=ns.SeasonRules.PracticeAge(days)/100,
                    peer=r.player1==p.id and r.player2 or r.player1}
            end
        end
        table.sort(rows,function(a,b)
            if a.time~=b.time then return a.time<b.time end
            return a.record.id<b.record.id
        end)
        return rows
    end
    local a,b=Read(views[1]),Read(views[2])
    if not a or not b or #a~=#b or #a==0 then return end
    local rivals,count={},0
    for i,v in ipairs(a) do
        if v.record.statement1~=b[i].record.statement1 or v.record.statement2~=b[i].record.statement2 then return end
        if not rivals[v.peer] then count=count+1 end
        rivals[v.peer]=(rivals[v.peer] or 0)+1
        if rivals[v.peer]>2 then return end
    end
    local rate=math.min(1/#a,count==1 and .0625 or count==2 and .125 or .25)
    for _,v in ipairs(a) do
        local info,score=Contribution(p.rating,1000,250,v.record.winner==p.id and 1 or 0,rate*v.age)
        p.rating,p.rd=Posterior(p.rating,p.rd,info,score)
    end
end
local function StartGlicko(p,id,previous,season)
    p.id=id;p.rd=250;p.reliable={};p.reliableCount=0;p.afterReveal=0
    if p.credit>0 then
        -- In-season handover. Preserve the old public scale at entry and
        -- the earned credit, rivals, peaks and exact historical deltas.
        p.rating=Round(math.max(-2000,math.min(4000,1000+1.25*(p.rating-1000))))
    elseif previous then
        p.rating=previous.rating
        if previous.rd then
            p.rd=math.max(150,previous.rd);p.lastRated=previous.lastRated
        else
            p.rating=math.max(-2000,math.min(4000,1000+1.25*(p.rating-1000)))
        end
        for _=previous.season+1,season do p.rating=Round((p.rating+1000)/2) end
    end
end
function P.GetSnapshot() return {scope="LOCAL",state="disabled",rankEligible=false,rule=RULE} end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
-- Never persist a downgrade for a player who already crossed the rule
-- boundary. Compare by time and match ID, independent of packet order.
local function Earlier(a,b)
    if a.time~=b.time then return a.time<b.time end
    return a.record.id<b.record.id
end
function P.ValidRuleOrder(entries)
    local first,last={},{}
    local function Track(id,item)
        if item.record.version=="4" then
            if not first[id] or Earlier(item,first[id]) then first[id]=item end
        elseif not last[id] or Earlier(last[id],item) then last[id]=item end
    end
    for _,variants in pairs(entries) do
        if #variants==1 then
            local r=variants[1]
            local item={record=r,time=math.max(r.time1,r.time2)}
            Track(r.player1,item);Track(r.player2,item)
        end
    end
    for id,item in pairs(first) do
        if last[id] and Earlier(item,last[id]) then return false end
    end
    return true
end
-- Simulations supply explicit times. Live chronology must match the two
-- original statements even when replay is called outside LeaderboardSync.
-- Lua 5.1 cannot yield inside a table.sort comparator. Merge bounded
-- runs explicitly during a background rebuild, using the same ordering.
local function Ordered(rows,less,step)
    if not step then table.sort(rows,less);return rows end
    local n,width,other=#rows,1,{}
    while width<n do
        for start=1,n,width*2 do
            local mid=math.min(n+1,start+width)
            local stop=math.min(n+1,mid+width)
            local l,r=start,mid
            for i=start,stop-1 do
                if r>=stop or (l<mid and less(rows[l],rows[r])) then
                    other[i]=rows[l];l=l+1
                else other[i]=rows[r];r=r+1 end
                if i%16==0 then step() end
            end
        end
        rows,other=other,rows;width=width*2
    end
    return rows
end
local function Replay(client,saved,chronology,rule,options,scope,snap,step)
    rule=rule or RULE -- retain the original trial as a reproducible baseline
    local policy=ns.SeasonRules
    local balanced=policy and rule==policy.BALANCED_ID
    local glicko=policy and rule==policy.GLICKO_ID
    local seasonal=policy and (rule==policy.ID or balanced or glicko)
    local schedule
    if seasonal then
        if type(options)~="table" then return nil,"invalid_schedule" end
        schedule=policy.Schedule(options.epoch,options.asOf)
        if not schedule then return nil,"invalid_schedule" end
    end
    local protected=rule==ns.CompetitiveRules.ID or seasonal
    if rule~=RULE and not protected then return nil,"unknown_rule" end
    local pairWeight=protected and ns.CompetitiveRules.NewReplay() or nil
    if type(saved)~="table" or type(chronology)~="table" then return nil,"missing_input" end
    if not snap then
        local open=scope=="PEER" and ns.MatchLedger.OpenPeer or ns.MatchLedger.OpenSimulated
        local ledger,why=open(client,saved)
        if not ledger then return nil,why end
        snap=ledger.Snapshot()
    end
    local known,ordered={},{}
    for _,r in ipairs(snap.disputed) do known[r.id]=true;if step then step() end end
    for _,r in ipairs(snap.matched) do known[r.id]=true;if step then step() end end
    for id,t in pairs(chronology) do
        if step then step() end
        if not known[id] or type(t)~="number" or t<1 or t>9007199254740991 or t~=math.floor(t) then return nil,"invalid_chronology" end
    end
    for _,r in ipairs(snap.matched) do
        if step then step() end
        local t=chronology[r.id];if not t then return nil,"missing_chronology" end
        if scope=="PEER" and t~=math.max(r.time1,r.time2) then return nil,"invalid_chronology" end
        if not seasonal or policy.SeasonOf(schedule,t) then ordered[#ordered+1]={time=t,record=r} end
    end
    ordered=Ordered(ordered,Earlier,step)
    local players,changes={},{}
    local history,carry={},{}
    local season=1
    local guard
    local function Visible(p)
        if guard and p.rd then return policy.SkillPoints(p.rating) end
        if p.rd then return policy.GlickoRating(p.rating,p.rd,p.credit,p.reliableCount,p.afterReveal) end
        return (balanced or glicko) and policy.DisplayRating(p.rating) or p.rating
    end
    local function FinishPlayer(p)
        if balanced or glicko then p.skillRating=p.rating;p.rating=Visible(p) end
    end
    local function Archive()
        if next(players)==nil then return end
        local rows={}
        for id,p in pairs(players) do
            if step then step() end
            if p.credit>0 then
                carry[id]={rating=p.rating,season=season,rd=p.rd,lastRated=p.lastRated}
                FinishPlayer(p)
                p.rank=policy.Rank(p.rating,p.credit,p.rivalCount)
                rows[id]=p
            end
        end
        if next(rows) then history[season]={players=rows} end
    end
    local function NewPlayer(id)
        local p=Player()
        if seasonal then
            p.rating=policy.START
            if carry[id] and not carry[id].rd then
                p.rating=carry[id].rating
                for _=carry[id].season+1,season do p.rating=(balanced or glicko) and policy.ResetSkill(p.rating) or policy.Reset(p.rating) end
            end
            p.rivals={};p.rivalCount=0;p.peakRating=nil;p.peakRank=nil
        end
        return p
    end
    local function UpdatePlayer(p,peer)
        if not p.rivals[peer] then p.rivals[peer]=true;p.rivalCount=p.rivalCount+1 end
        local rating=Visible(p)
        local rank=policy.Rank(rating,p.credit,p.rivalCount)
        if not p.rd or not rank.provisional then p.peakRating=math.max(p.peakRating or rating,rating) end
        if not rank.provisional and (not p.peakRankRating or rating>p.peakRankRating) then p.peakRankRating=rating;p.peakRank=rank end
    end
    local function Prepare(p,id,t,first)
        if p.rd then return end
        StartGlicko(p,id,carry[id],season)
        if guard and p.credit==0 then
            p.rating=math.min(p.rating,policy.START+(policy.RIVAL_BASE-policy.START)/4)
        end
        if scope=="SIMULATED" and not carry[id] and p.games==0 and type(options.practice)=="table" then
            Seed(p,options.practice[id],client,schedule.epoch,t,first)
        end
    end
    local rated,restricted=0,0
    local upgraded={}
    for _,item in ipairs(ordered) do
        if step then step() end
        local r=item.record
        if seasonal then
            local n=policy.SeasonOf(schedule,item.time)
            if n~=season then
                Archive();players={};season=n
                guard=glicko and n>=policy.INTEGRITY_SEASON and NewIntegrity(policy) or nil
            end
        end
        local w,l=players[r.winner],players[r.loser]
        if not w then w=NewPlayer(r.winner);players[r.winner]=w end
        if not l then l=NewPlayer(r.loser);players[r.loser]=l end
        local currentWire=scope=="SIMULATED" or r.version=="4"
        -- A legacy record retains its original Elo scale until the first
        -- modern statement. Never switch back after a modern record.
        local modern=glicko and currentWire
        if not currentWire and (upgraded[r.winner] or upgraded[r.loser]) then
            return nil,"rule_regression"
        end
        local weight,reason=4,"full"
        if pairWeight then weight,reason=pairWeight(r,item.time) end
        local beforeW,beforeL
        if modern then
            -- A capped rematch establishes the wire version only. Defer
            -- converting any prior Elo state until the first rated update.
            upgraded[r.winner]=true;upgraded[r.loser]=true
            if weight>0 then
                if w.credit>0 and not w.rd then beforeW=Visible(w) end
                if l.credit>0 and not l.rd then beforeL=Visible(l) end
                Prepare(w,r.winner,item.time,r.id);Prepare(l,r.loser,item.time,r.id)
            end
        end
        beforeW,beforeL=beforeW or Visible(w),beforeL or Visible(l)
        local beforeWRank,beforeLRank
        if seasonal then
            beforeWRank=policy.Rank(beforeW,w.credit,w.rivalCount or 0).name
            beforeLRank=policy.Rank(beforeL,l.credit,l.rivalCount or 0).name
        end
        local gain,loss,p,wk,lk,limit
        if modern and guard then
            p,limit=IntegrityStep(policy,guard,w,l,weight,item.time,beforeL)
        elseif modern then
            p=GlickoStep(w,l,weight,item.time)
        else
            local oldW,oldL=w.rating,l.rating
            gain,loss,p,wk,lk=Step(w,l,weight,protected,seasonal and policy.PLACEMENT_CREDIT/4 or nil)
            -- Old-format results cannot establish Season 2 rivals. Keep
            -- the Elo handover exact without allowing an alternate climb.
            if guard and weight>0 and policy.DisplayRating(w.rating)>policy.RIVAL_BASE then
                local ceiling=policy.START+math.floor((policy.RIVAL_BASE-policy.START)/5)
                w.rating=math.max(oldW,ceiling)
                if oldW==w.rating then l.rating=oldL;limit="rivals" end
            end
        end
        if seasonal and weight>0 then UpdatePlayer(w,r.loser);UpdatePlayer(l,r.winner) end
        local afterW,afterL=Visible(w),Visible(l)
        if balanced or glicko then gain,loss=afterW-beforeW,beforeL-afterL end
        if weight>0 then rated=rated+1 else restricted=restricted+1 end
        changes[#changes+1]={id=r.id,time=item.time,winner=r.winner,loser=r.loser,
            winnerBefore=beforeW,loserBefore=beforeL,winnerAfter=afterW,loserAfter=afterL,
            gain=gain,loss=loss,expectedWin=p,weight=weight,reason=reason}
        if seasonal then
            local row=changes[#changes];row.season=season;row.winnerK=wk;row.loserK=lk
            if glicko then
                row.rule=modern and (guard and policy.INTEGRITY_ID or policy.GLICKO_ID) or policy.BALANCED_ID
                row.limit=limit
            end
            row.winnerRankBefore=beforeWRank;row.loserRankBefore=beforeLRank
            row.winnerRankAfter=policy.Rank(afterW,w.credit,w.rivalCount or 0).name
            row.loserRankAfter=policy.Rank(afterL,l.credit,l.rivalCount or 0).name
        end
    end
    if seasonal and season~=schedule.season then Archive();players={};season=schedule.season end
    local standings={}
    for id,p in pairs(players) do
        if step then step() end
        FinishPlayer(p)
        if not seasonal or p.credit>0 then
            local row={id=id,rating=p.rating,games=p.games,wins=p.wins,losses=p.losses,credit=p.credit,provisional=p.credit<PLACEMENTS*4}
            if seasonal then p.rank=policy.Rank(p.rating,p.credit,p.rivalCount);row.rank=p.rank;row.provisional=p.rank.provisional;row.rivalCount=p.rivalCount end
            standings[#standings+1]=row
        end
    end
    standings=Ordered(standings,function(a,b) if a.rating~=b.rating then return a.rating>b.rating end;return a.id<b.id end,step)
    local result={scope=scope,client=client,rule=rule,rankEligible=false,players=players,standings=standings,
        changes=changes,matched=#ordered,disputed=#snap.disputed,rated=rated,restricted=restricted}
    if seasonal then result.season=season;result.history=history;result.schedule=schedule;result.completeness="unknown" end
    return result
end
-- The packed reader revalidates the original statements, ID partitions,
-- variant ordering and population. No caller-supplied snapshot is trusted.
function P.ReplayPackedPeer(client,packed,population,schedule,step)
    local snap={scope="PEER",client=client,version=1,rankEligible=false,matched={},disputed={}}
    local times,clocks={},{}
    local ok,err=ns.MatchLedger.VisitPackedPeer(client,packed,population,function(id,v)
        if step then step() end
        clocks[id]=ns.LeaderboardSync.PeerClocks(v)
        if v[2] then snap.disputed[#snap.disputed+1]={id=id,evidence=v}
        else
            snap.matched[#snap.matched+1]=v[1]
            times[id]=math.max(v[1].time1,v[1].time2)
        end
        return true
    end)
    if not ok then return nil,err end
    local function ByID(a,b) return a.id<b.id end
    snap.matched=Ordered(snap.matched,ByID,step)
    snap.disputed=Ordered(snap.disputed,ByID,step)
    local result,why=Replay(client,packed,times,ns.SeasonRules.GLICKO_ID,schedule,"PEER",snap,step)
    if not result then return nil,why end
    result.population=population;result.knownMatched=#snap.matched
    result.missingTime=0;result.timeDisputed=0
    return result,snap,clocks
end
function P.ReplaySimulated(client,saved,chronology,rule,options)
    return Replay(client,saved,chronology,rule,options,"SIMULATED")
end
function P.ReplayPeer(client,saved,chronology,rule,options)
    if rule~=ns.SeasonRules.GLICKO_ID and rule~=ns.SeasonRules.BALANCED_ID then return nil,"unknown_rule" end
    return Replay(client,saved,chronology,ns.SeasonRules.GLICKO_ID,options,"PEER")
end
