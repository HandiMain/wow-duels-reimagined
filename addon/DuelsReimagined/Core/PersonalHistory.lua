local _,ns=...
-- Private simulated character history. No game events, network or storage writes.
local P={}
ns.PersonalHistory=P
-- Separate character observation capacity; not a shared community ledger.
local LIMIT,PAGE=32768,128
-- Previous builds kept awarding XP after the last stored row.
function P.LegacyOverflowBoundary() return 8192 end
function P.GetPageSize() return PAGE end
function P.GetCapacity() return LIMIT end
-- Only normalized, local outcomes qualify. Legacy awards stay earned.
local awards={won=125,lost=50,they_fled=25}
local legacyAwards={won=125,lost=100}
-- Opponent's WoW character level minus ours. Only new knockout wins
-- vary. Unknown levels and close matches keep the normal reward.
function P.WinXP(gap)
    if not gap then return awards.won end
    if gap<=-10 then return 25 end
    if gap<=-7 then return 50 end
    if gap<=-5 then return 75 end
    if gap<=-3 then return 100 end
    if gap>=7 then return 150 end
    return awards.won
end
function P.PossibleTotal(count,xp)
    return xp>=count*awards.they_fled and xp<=count*150 and xp%awards.they_fled==0
end
function P.OverflowXP(x)
    return (x.winXP or awards.won*x.wins)+legacyAwards.lost*x.losses
        +awards.lost*(x.defeats or 0)+awards.they_fled*(x.retreatWins or 0)
end
-- Preserve the Level 3 eligibility policy. After 2,000 XP, n completed
-- levels cost 125*n*(n+13). Invert once, even for long-lived characters.
function P.ProjectDuelLevel(xp)
    if type(xp)~="number" or xp<0 or xp>9007199254740991 or xp~=math.floor(xp) then return nil,"invalid_xp" end
    local level,base,span=1,0,500
    if xp>=2000 then
        local n=math.floor((math.sqrt(169+4*((xp-2000)/125))-13)/2)
        local function threshold(i)return 2000+125*i*(i+13) end
        if threshold(n)>xp then n=n-1 elseif threshold(n+1)<=xp then n=n+1 end
        level,base,span=3+n,threshold(n),1750+250*n
    elseif xp>=500 then level,base,span=2,500,1500 end
    return {policy=1,level=level,totalXP=xp,levelXP=xp-base,nextLevelXP=span,
        meetsUnlockLevel=level>=3}
end
function P.GetSnapshot() return {scope="LOCAL",state="disabled",rankEligible=false} end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
local function Guid(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$")~=nil
end
local function Run(v)
    return type(v)=="string" and #v<=64 and v:match("^[%w%-]+$")~=nil
end
local function Cycle(v)
    return type(v)=="number" and v>=1 and v<=2147483647 and v==math.floor(v)
end
local function Time(v) return type(v)=="number" and v>=0 and v<math.huge end
local function Copy(t)
    local o={};for k,v in pairs(t) do o[k]=type(v)=="table" and Copy(v) or v end;return o
end
local function Same(a,b)
    for k,v in pairs(a) do if b[k]~=v then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function Counter() return {total=0,wins=0,losses=0,unknown=0,fled=0,theyFled=0,currentStreak=0,bestStreak=0,
    signedStreak=0,worstStreak=0,durationCount=0,totalDuration=0} end
local function Tally(c,r)
    c.total=c.total+1
    c.durationCount=c.durationCount+1;c.totalDuration=c.totalDuration+r.duration
    if r.outcome=="won" or r.outcome=="they_fled" then
        c.wins=c.wins+1;c.currentStreak=c.currentStreak+1
        c.bestStreak=math.max(c.bestStreak,c.currentStreak)
        c.signedStreak=math.max(0,c.signedStreak)+1
        if r.outcome=="they_fled" then c.theyFled=c.theyFled+1 end
    else
        c.currentStreak=0
        if r.outcome=="lost" or r.outcome=="fled" then
            c.losses=c.losses+1;if r.outcome=="fled" then c.fled=c.fled+1 end
            c.signedStreak=math.min(0,c.signedStreak)-1;c.worstStreak=math.max(c.worstStreak,-c.signedStreak)
        else c.unknown=c.unknown+1;c.signedStreak=0 end
    end
end
local function Rate(c)
    local n=c.wins+c.losses
    if n>0 then c.winRate=c.wins/n end
    if c.durationCount>0 then c.averageDuration=c.totalDuration/c.durationCount end
end
local rankReasons={practice_selected=true,practice_agreed=true,native_unranked=true,not_agreed=true,
    capacity=true,storage_unavailable=true,retreat=true,unknown_result=true,confirmation_unavailable=true}
local endReasons={world_transition=true,conflicting_result=true,result_not_observed=true,
    finish_not_observed=true,not_observed=true}
local function Build(client,me,ledger,cap,scope)
    scope=scope or "SIMULATED"
    assert((client=="forever" or client=="retail") and Guid(me))
    local D,rows,ids,linked,sources={}, {},{},{},{}
    cap=cap or LIMIT
    function D.Observe(run,r,agreement)
        if not Run(run) or type(r)~="table" or r.scope~=scope or r.client~=client
            or r.rankEligible~=false or not Cycle(r.id) or not Time(r.acceptedAt) or not Time(r.endedAt)
            or r.endedAt<r.acceptedAt or (r.kind~="standard" and r.kind~="unclassified") then return false,"invalid_observation" end
        local peer=type(r.opponent)=="table" and r.opponent.guid or nil
        if not Guid(peer) then peer=nil end
        if peer==me then return false,"self" end
        local out="unknown"
        if r.reason=="matching_result_and_finish" and r.outcomeObserved==true and r.finishObserved==true
            and r.resultObserved==true and r.conflict==false then
            if r.endType=="knockout" and (r.outcome=="won" or r.outcome=="lost") then out=r.outcome
            elseif r.endType=="retreat" and (r.outcome=="fled" or r.outcome=="they_fled") then out=r.outcome end
        end
        local id=run..":"..r.id
        local row={id=id,cycle=r.id,run=run,kind=r.kind,opponent=peer,outcome=out,duration=r.endedAt-r.acceptedAt}
        if r.levelGap~=nil then
            local gap=r.levelGap
            if scope~="LOCAL" or not peer or out~="won" or type(gap)~="number"
                or gap%1~=0 or math.abs(gap)>254 then return false,"invalid_level_gap" end
            row.levelGap=gap
        end
        if r.duelMode~=nil and r.duelMode~="practice" then return false,"invalid_mode" end
        if r.duelMode=="practice" and agreement~=nil then return false,"practice_cannot_rank" end
        if r.rankReason~=nil and not rankReasons[r.rankReason] then return false,"invalid_rank_reason" end
        if r.endReason~=nil and not endReasons[r.endReason] then return false,"invalid_end_reason" end
        row.duelMode=r.duelMode;row.rankReason=r.rankReason;row.endReason=r.endReason
        -- Real candidates are explicitly PEER-scoped; fixture agreements
        -- must never be accepted into local history.
        if scope=="LOCAL" and agreement~=nil and
            (type(agreement)~="table" or agreement.scope~="PEER") then return false,"local_only" end
        if scope=="LOCAL" then
            local opponent=type(r.opponent)=="table" and r.opponent or {}
            local meta=type(opponent.metadata)=="table" and opponent.metadata or {}
            local function Text(v,limit)
                return type(v)=="string" and #v>0 and #v<=limit and not v:find("[%c|]") and v or nil
            end
            row.name=Text(opponent.display,160)
            if type(r.observedAt)=="number" and r.observedAt>=1 and
                r.observedAt<=4102444800 and r.observedAt==math.floor(r.observedAt) then
                row.time=r.observedAt
            end
            if peer and meta.guid==peer and meta.scope=="LOCAL" then
                row.name=Text(meta.name,160) or row.name
                row.fullName=Text(meta.fullName,160)
                row.realm=client=="retail" and Text(meta.realm,64) or nil
                row.class=Text(meta.class,24)
                if row.class and not row.class:match("^[A-Z]+$") then row.class=nil end
                if meta.faction=="Alliance" or meta.faction=="Horde" or meta.faction=="Neutral" then row.faction=meta.faction end
            end
        end
        if agreement and peer then
            local make=scope=="LOCAL" and ns.ResultConfirmation.MakePeerStatement or ns.ResultConfirmation.MakeSimulatedStatement
            local body=make({scope=scope=="LOCAL" and "PEER" or "SIMULATED",client=client,
                me=me,peer=peer,cycle=r.id,agreement=agreement},r)
            if body then
                local a,b=me,peer;if b<a then a,b=b,a end
                row.matchID=client.."|"..a.."|"..b.."|"..agreement.session
                row.statement=body
            end
        end
        if ids[id] then return false,Same(ids[id],row) and "duplicate" or "conflicting_observation" end
        if row.matchID and linked[row.matchID] then return false,"duplicate_session" end
        if #rows>=cap then return false,"capacity" end
        -- Retain bounded evidence, not the derived counters or ledger status.
        local source={run=run,result={scope=scope,client=client,id=r.id,kind=r.kind,
            opponent=peer and {guid=peer} or nil,acceptedAt=r.acceptedAt,endedAt=r.endedAt,
            outcome=out,endType=out=="unknown" and nil or r.endType,
            reason=r.reason=="matching_result_and_finish" and r.reason or "not_observed",
            outcomeObserved=r.outcomeObserved==true,finishObserved=r.finishObserved==true,
            resultObserved=r.resultObserved==true,conflict=r.conflict~=false,rankEligible=false}}
        -- Unknown outcome never needs an end type, including malformed input.
        if out=="unknown" then source.result.endType=nil end
        if scope=="LOCAL" and (peer or row.name) then
            source.result.opponent={guid=peer,display=row.name}
            if peer and (row.fullName or row.realm or row.class or row.faction) then
                source.result.opponent.metadata={scope="LOCAL",guid=peer,name=row.name,
                    fullName=row.fullName,realm=row.realm,class=row.class,faction=row.faction}
            end
        end
        if scope=="LOCAL" then source.result.observedAt=row.time end
        source.result.levelGap=row.levelGap
        source.result.duelMode=row.duelMode
        source.result.rankReason=row.rankReason
        source.result.endReason=row.endReason
        if row.matchID then source.agreement={scope=scope=="LOCAL" and "PEER" or "SIMULATED",state="candidate",candidate=true,
            rankEligible=false,session=agreement.session} end
        sources[#sources+1]=source
        rows[#rows+1]=row;ids[id]=row
        if row.matchID then linked[row.matchID]=true end
        return true
    end
    function D.Save()
        return {version=1,scope=scope,client=client,character=me,observations=Copy(sources)}
    end
    -- Lossless local disk encoding only; canonical sources and append order
    -- remain owned by this history. A candidate session reconstructs only
    -- the exact fixed agreement fields, never a remote result.
    local function CompactSource(src)
        local r=Copy(src.result)
        r.scope=nil;r.client=nil;r.rankEligible=nil
        return {run=src.run,result=r,session=src.agreement and src.agreement.session or nil}
    end
    function D.SaveCompact()
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local out={version=2,scope=scope,client=client,character=me,observations={}}
        for i,src in ipairs(sources) do out.observations[i]=CompactSource(src) end
        return out
    end
    -- Fixed append-order pages, not timestamp partitions: late/unknown
    -- clocks and session row boundaries must never reorder observations.
    function D.SavePaged()
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local out={version=3,scope=scope,client=client,character=me,count=#sources,pages={}}
        for i,src in ipairs(sources) do
            local p=math.floor((i-1)/PAGE)+1
            if not out.pages[p] then out.pages[p]={} end
            local page=out.pages[p];page[#page+1]=CompactSource(src)
        end
        return out
    end
    function D.GetCount() return #sources end
    -- Backfill only from retained, fully validated ordinary native results.
    -- The prefix was recorded before reduced knockout losses and retreat wins.
    -- A missing or conflicting result is normalized to unknown by Observe.
    function D.ReadDuelProgression(extra,legacyCount)
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local xp,completed=0,0
        for i,r in ipairs(rows) do
            local amount=(i<=(legacyCount or 0) and legacyAwards or awards)[r.outcome]
            if r.outcome=="won" and i>(legacyCount or 0) then amount=P.WinXP(r.levelGap) end
            if amount then
                xp=xp+amount
                completed=completed+1
            end
        end
        if extra then
            xp=xp+P.OverflowXP(extra)
            completed=completed+extra.wins+extra.losses+(extra.defeats or 0)+(extra.retreatWins or 0)
        end
        local view=P.ProjectDuelLevel(xp)
        if not view then return nil end
        view.scope="LOCAL";view.state="ready";view.completed=completed
        view.historyUsed=#rows;view.historyLimit=cap;view.historyFull=#rows>=cap
        return view
    end
    function D.GetRunAt(i)
        local src=Cycle(i) and sources[i] or nil
        return src and src.run or nil
    end
    -- Detached local observation rows from one already validated history.
    -- Candidate status here is local/pending, not a peer settlement claim.
    -- An ordinary native knockout with matching finish/result evidence is
    -- already verified by Observe: only then is outcome won/lost. An unknown
    -- invitation type is not an unknown outcome. Normalize the read view for
    -- local progression, not the saved source or peer agreement.
    local function ProjectRow(r)
        local row=Copy(r)
        if scope=="LOCAL" and r.kind=="unclassified" and (r.outcome=="won" or r.outcome=="lost") then
            row.observedKind=r.kind
            row.kind="standard"
        end
        return row
    end
    local function LocalRow(r)
        if not r then return nil end
        local row=ProjectRow(r)
        row.category=r.matchID and "pending" or r.duelMode=="practice" and "practice" or "unranked"
        return row
    end
    -- Exact single-row access avoids constructing a page or statistics snapshot
    -- when a transaction only needs its latest observation or a linked ID.
    function D.ReadLocalRow(index)
        if scope~="LOCAL" then return nil,"wrong_scope" end
        if not Cycle(index) then return nil,"row" end
        return LocalRow(rows[index])
    end
    function D.FindLocalRow(id)
        if scope~="LOCAL" then return nil,"wrong_scope" end
        if type(id)~="string" or #id>80 then return nil,"row" end
        return LocalRow(ids[id])
    end
    function D.ReadLocalPage(index)
        if scope~="LOCAL" then return nil,"wrong_scope" end
        local total=math.ceil(#rows/PAGE)
        if not Cycle(index) or index>math.max(1,total) then return nil,"page" end
        local out={scope=scope,client=client,character=me,index=index,total=total,count=#rows,history={}}
        for i=(index-1)*PAGE+1,math.min(index*PAGE,#rows) do
            out.history[#out.history+1]=LocalRow(rows[i])
        end
        return out
    end
    function D.Snapshot()
        local matched,disputed={},{}
        if scope=="SIMULATED" then
            local snapshot=ledger.Snapshot()
            assert(snapshot.scope=="SIMULATED" and snapshot.client==client and snapshot.rankEligible==false)
            for _,r in ipairs(snapshot.matched) do matched[r.id]=r end
            for _,r in ipairs(snapshot.disputed) do disputed[r.id]=true end
        end
        local s={scope=scope,client=client,character=me,rankEligible=false,history={},overall=Counter(),
            categories={unranked=Counter(),practice=Counter(),pending=Counter(),matched=Counter(),disputed=Counter(),ranked=Counter()},opponents={}}
        -- Append order is local observation order, not cross-client replay time.
        for _,r in ipairs(rows) do
            local row=ProjectRow(r);local category=r.duelMode=="practice" and "practice" or "unranked"
            if r.matchID then
                local rec=matched[r.matchID]
                if disputed[r.matchID] then category="disputed"
                elseif rec then
                    local body=rec.player1==me and rec.statement1 or rec.player2==me and rec.statement2
                    category=body==r.statement and "matched" or "disputed"
                else category="pending" end
            end
            row.category=category;s.history[#s.history+1]=row
            Tally(s.overall,r);Tally(s.categories[category],r)
            if r.opponent then
                local c=s.opponents[r.opponent] or Counter();s.opponents[r.opponent]=c;Tally(c,r)
            end
        end
        Rate(s.overall);for _,c in pairs(s.categories) do Rate(c) end;for _,c in pairs(s.opponents) do Rate(c) end
        return s
    end
    return D
end
-- Compare only against the bounded canonical tree; untrusted nested data is
-- never copied recursively. Extra fields and sparse arrays fail closed.
local function EqualSaved(clean,raw)
    if type(clean)~=type(raw) then return false end
    if type(clean)~="table" then return clean==raw end
    for k,v in pairs(clean) do if not EqualSaved(v,raw[k]) then return false end end
    for k in pairs(raw) do if clean[k]==nil then return false end end
    return true
end
local function Open(client,me,ledger,stored,cap,scope)
    if (client~="forever" and client~="retail") or not Guid(me) then return nil,"identity" end
    if cap==nil then cap=LIMIT end
    if type(cap)~="number" or cap<1 or cap>LIMIT or cap~=math.floor(cap) then return nil,"invalid_capacity" end
    local d=Build(client,me,ledger,cap,scope)
    if stored==nil then return d end
    if type(stored)~="table" or stored.version~=1 or stored.scope~=scope
        or stored.client~=client or stored.character~=me or type(stored.observations)~="table" then return nil,"schema" end
    local n=0
    for k in pairs(stored.observations) do
        n=n+1;if not Cycle(k) or k>cap or n>cap then return nil,"invalid_observations" end
    end
    for i=1,n do
        local src=stored.observations[i]
        if type(src)~="table" or not d.Observe(src.run,src.result,src.agreement) then return nil,"invalid_observation" end
    end
    if not EqualSaved(d.Save(),stored) then return nil,"noncanonical_history" end
    return d
end
function P.OpenSimulated(client,me,ledger,stored,cap)
    return Open(client,me,ledger,stored,cap,"SIMULATED")
end
-- Local observations may carry their own PEER candidate statement, never a
-- fixture or independently supplied ranking result.
local function ArrayCount(raw,max)
    if type(raw)~="table" then return nil end
    local n=0
    for k in pairs(raw) do
        n=n+1;if not Cycle(k) or k>max or n>max then return nil end
    end
    for i=1,n do if raw[i]==nil then return nil end end
    return n
end
local function ObserveCompact(d,src,client)
    if type(src)~="table" or type(src.result)~="table" then return false end
    local r={scope="LOCAL",client=client,rankEligible=false}
    for k,v in pairs(src.result) do
        if r[k]~=nil then return false end
        r[k]=v
    end
    local agreement
    if src.session~=nil then
        if type(src.session)~="string" then return false end
        agreement={scope="PEER",state="candidate",candidate=true,rankEligible=false,session=src.session}
    end
    return d.Observe(src.run,r,agreement)
end
function P.OpenLocal(client,me,stored,cap)
    if type(stored)~="table" or (stored.version~=2 and stored.version~=3) then
        return Open(client,me,nil,stored,cap,"LOCAL")
    end
    if stored.scope~="LOCAL" or stored.client~=client or stored.character~=me then return nil,"schema" end
    local d,why=Open(client,me,nil,nil,cap,"LOCAL")
    if not d then return nil,why end
    cap=cap or LIMIT
    if stored.version==2 then
        local n=ArrayCount(stored.observations,cap)
        if not n then return nil,"invalid_observations" end
        for i=1,n do
            if not ObserveCompact(d,stored.observations[i],client) then return nil,"invalid_observation" end
        end
        if not EqualSaved(d.SaveCompact(),stored) then return nil,"noncanonical_history" end
    else
        local count=stored.count
        if type(count)~="number" or count<0 or count>cap or count~=math.floor(count) then return nil,"invalid_count" end
        local pages=ArrayCount(stored.pages,math.ceil(cap/PAGE))
        if not pages or pages~=math.ceil(count/PAGE) then return nil,"invalid_pages" end
        for p=1,pages do
            local page=stored.pages[p]
            local n=ArrayCount(page,PAGE)
            if n~=math.min(PAGE,count-(p-1)*PAGE) then return nil,"invalid_page" end
            for i=1,n do
                if not ObserveCompact(d,page[i],client) then return nil,"invalid_observation" end
            end
        end
        if not EqualSaved(d.SavePaged(),stored) then return nil,"noncanonical_history" end
    end
    return d
end
