local _,ns=...
-- Pure post-duel projection: no events, API reads, persistence or gameplay ownership.
local A={};ns.CombatReviewAnalysis=A
A.roles={"Offense","Defense","Control","Healing","Utility","Other"}
A.colors={{.86,.34,.26,1},{.33,.60,.86,1},{.71,.47,.86,1},{.36,.74,.43,1},{.82,.69,.36,1},{.60,.60,.60,1}}
local tags={offense=1,defense=2,control=3,healing=4,utility=5}
function A.Role(client,row)
    if ns.AbilityKnowledge.NonActivationLabel(client,row) then return 6 end
    return tags[ns.AbilityKnowledge.PrimaryRole(client,row.id)] or 6
end
-- Project explicit player channel boundaries, not spell tooltip cast times.
-- A missing cast reference is common on Forever. Associate only an uninterrupted
-- observed start/end window for the same spell, never a guessed nominal duration.
-- Differing readable boundary references fail closed. Preserve every raw row.
function A.Channels(record)
    local rows=record.rows
    local groups,map={},{}
    local active
    for i,r in ipairs(rows) do
        if record.gapAfter and i==record.gapAfter+1 then active=nil end
        -- Retail Demolish can emit START, SUCCESS, START on one tick
        -- followed by a single STOP. Preserve all four raw events.
        local success,stop=rows[i-1],rows[i+1]
        if record.client=="retail" and r.id==436358 and r.event=="channel_start"
            and active and active.first==i-2 and not active.start.ref and not r.ref
            and active.start.id==r.id and active.start.ms==r.ms
            and success.event=="success" and success.id==r.id and success.ms==r.ms
            and stop and stop.event=="channel_stop" and stop.id==r.id and not stop.ref
            and record.gapAfter~=i then
            active.indices[#active.indices+1]=i;map[i]=active
        elseif r.event=="channel_start" then
            active={first=i,start=r,indices={i}}
            groups[#groups+1]=active;map[i]=active
        elseif active then
            if r.event=="start" or r.event=="empower_start" then
                active=nil
            elseif r.id==active.start.id and (r.event=="channel_stop" or r.event=="interrupted") then
                if not active.start.ref or not r.ref or active.start.ref==r.ref then
                    active.finish=r;active.finishIndex=i
                    active.approximate=not (active.start.ref and r.ref and active.start.ref==r.ref)
                    for j=active.first+1,i do
                        local v=rows[j]
                        if v.id==r.id and (v.event=="success" or j==i) then
                            if j==i or not active.start.ref or not v.ref or v.ref==active.start.ref or r.event=="channel_stop" then
                                active.indices[#active.indices+1]=j;map[j]=active
                                if v.ref~=active.start.ref or not v.ref then active.approximate=true end
                            end
                        end
                    end
                    -- Some clients report the initial success just before channel start.
                    -- Only join an adjacent exact-reference or same-timestamp success.
                    local j=active.first-1;local prev=rows[j]
                    if prev and j~=record.gapAfter and not map[j] and prev.id==r.id and prev.event=="success"
                        and ((prev.ref and prev.ref==active.start.ref)
                            or (prev.ms==active.start.ms and (not prev.ref or not active.start.ref))) then
                        active.indices[#active.indices+1]=j;map[j]=active
                        if not prev.ref or prev.ref~=active.start.ref then active.approximate=true end
                    end
                    table.sort(active.indices)
                end
                active=nil
            end
        end
    end
    -- A cast reference is allocated per observed spell ID and cast identity.
    -- Link remaining ordinary cast edges only to one unambiguous channel.
    -- This also covers a success separated from CHANNEL_START by another event.
    -- Do not infer a boundary, join different IDs, or attach unreferenced rows.
    local exact={}
    for _,g in ipairs(groups) do
        if g.start.ref then
            local key=g.start.id..":"..g.start.ref
            if exact[key]~=nil then exact[key]=false else exact[key]=g end
        end
    end
    for i,r in ipairs(rows) do
        if not map[i] and r.ref and (r.event=="success" or r.event=="start" or r.event=="stop") then
            local g=exact[r.id..":"..r.ref]
            if g then map[i]=g;g.indices[#g.indices+1]=i end
        end
    end
    for _,g in ipairs(groups)do table.sort(g.indices)end
    return groups,map
end
-- Only group the exact two Retail Execute IDs seen together in local
-- Warrior recordings. A distinct timestamp or ambiguous run stays separate.
-- A group is a display unit, never proof of a hit or a single keypress.
function A.ExecutePairs(record)
    local links={}
    if record.client~="retail" then return links end
    local function Candidate(r)
        return r and r.event=="success" and (r.id==260798 or r.id==281000)
    end
    for i,r in ipairs(record.rows) do
        if r.id==260798 and Candidate(r) and i~=record.gapAfter then
            local prev,b,after=record.rows[i-1],record.rows[i+1],record.rows[i+2]
            if Candidate(b) and b.id==281000 and r.ms==b.ms
                and not (Candidate(prev) and prev.ms==r.ms)
                and not (Candidate(after) and after.ms==r.ms) then
                links[r]=r;links[b]=r
            end
        end
    end
    return links
end
function A.Missing(r)
    return (r.omitted or 0)+(r.restricted or 0)+(r.unavailable or 0)
end

-- Draw at most 600 points per series. Preserve both ends and the lowest
-- health observation. Keep raw samples intact for inspection and analysis.
function A.PlotSamples(samples)
    if #samples<=600 then return samples end
    local keep,points={},{}
    local low,high,first,last={},{},{},{}
    for i,p in ipairs(samples) do
        if p.health or p.power then
            points[#points+1]=i
            for _,key in ipairs({"health","power"}) do
                if p[key] then
                    first[key]=first[key] or i;last[key]=i
                    if not low[key] or p[key]<samples[low[key]][key] then low[key]=i end
                    if not high[key] or p[key]>samples[high[key]][key] then high[key]=i end
                end
            end
        end
    end
    if #points<=600 then return samples end
    for _,set in ipairs({first,last,low,high}) do
        for _,i in pairs(set) do keep[i]=true end
    end
    for i=0,591 do keep[points[1+math.floor(i*(#points-1)/591)]]=true end
    local out={}
    for i,p in ipairs(samples) do if keep[i] then out[#out+1]=p end end
    return out
end

function A.IsActivation(record,row,index,channels,pairs)
    if ns.AbilityKnowledge.NonActivationLabel(record.client,row) then return false end
    local channel=channels[index]
    return (row.event=="channel_start" and channel.first==index)
        or (row.event=="success" and not channel and (not pairs[row] or pairs[row]==row))
end
function A.Analyze(record)
    local out={activations={},counts={0,0,0,0,0,0},success=0,interrupts=0,uses={},moments={},sequences={},prompts={},samples=record.evidence and record.evidence.samples or {},cooldowns=record.evidence and record.evidence.cooldowns or {},health=0,power=0}
    local seen,bySpell,byFamily={}, {},{}
    local _,channels=A.Channels(record)
    out.pairs=A.ExecutePairs(record)
    out.rawSuccess=0;out.channelStarts=0;out.effectEvents=0
    local function Moment(row,label)
        if not seen[row] then seen[row]=true;out.moments[#out.moments+1]={row=row,label=label} end
    end
    local first,chain={},{}
    local function CloseChain()
        if #chain>=2 then out.sequences[#out.sequences+1]=chain end
        chain={}
    end
    for index,row in ipairs(record.rows) do
        if record.gapAfter and index==record.gapAfter+1 then CloseChain() end
        local role=A.Role(record.client,row)
        if row.event=="success" then out.rawSuccess=out.rawSuccess+1 end
        if row.event=="channel_start" then out.channelStarts=out.channelStarts+1 end
        local effect=ns.AbilityKnowledge.NonActivationLabel(record.client,row)
        if effect then
            out.effectEvents=out.effectEvents+1
        elseif A.IsActivation(record,row,index,channels,out.pairs) then
            out.activations[#out.activations+1]={row=row,role=role}
            out.success=out.success+1;out.counts[role]=out.counts[role]+1
            local k=ns.AbilityKnowledge.Get(record.client,row.id)
            local use=bySpell[row.id]
            if not use then use={id=row.id,name=row.name,role=role,times={},knowledge=k};bySpell[row.id]=use;out.uses[#out.uses+1]=use end
            use.times[#use.times+1]=row.ms
            if k then
                local family=byFamily[k.key] or {};byFamily[k.key]=family;family[#family+1]=row
                if k.key=="gladiators-medallion" and not first.trinket then first.trinket=true;Moment(row,"Trinket use observed") end
            end
            if not first[role] and role<6 then first[role]=true;Moment(row,({"First offense activation","First defense activation","First control activation","First healing activation","First utility activation"})[role]) end
            if role==1 then
                if #chain>0 and row.ms-chain[#chain].ms>4000 then CloseChain() end
                chain[#chain+1]=row
            elseif role==2 or role==3 or role==4 then CloseChain() end
        elseif row.event=="interrupted" then
            out.interrupts=out.interrupts+1
            if out.interrupts<=3 then Moment(row,"Interrupted cast event") end
        end
    end
    CloseChain()
    if #record.rows>0 then Moment(record.rows[#record.rows],"Final observed event") end
    table.sort(out.moments,function(a,b)return a.row.ms<b.row.ms end)
    table.sort(out.uses,function(a,b)if #a.times==#b.times then return a.id<b.id end;return #a.times>#b.times end)
    for _,sample in ipairs(out.samples) do if sample.health~=nil then out.health=out.health+1 end;if sample.power~=nil then out.power=out.power+1 end end
    local e=record.evidence
    -- Retain the existing observed spell-pair comparison without loading a handbook.
    if A.Missing(record)==0 and e and e.class=="PRIEST" and e.spec==258 and (record.client=="retail" or record.client=="forever") then
        local count=0
        for _,x in ipairs(byFamily["shadow-word-pain"] or {}) do
            for _,y in ipairs(byFamily["mind-blast"] or {}) do if y.ms>=x.ms and y.ms-x.ms<=8000 then count=count+1;break end end
        end
        out.pattern={name="Opening pressure",first="Shadow Word: Pain",second="Mind Blast",matches=count,
            detail=record.client=="forever" and "An observed spell pair, not a fixed sequence. Use appropriate learned ranks and cast when safe." or "An observed spell pair, not a guaranteed opener. Choose direct casts around interrupts.",checked="2026-11-29"}
    end
    if out.interrupts>0 then out.prompts[#out.prompts+1]="Review interrupted casts: what casting opportunity were you looking for? Cause and enemy response are not recorded." end
    for _,u in ipairs(out.uses) do
        if #out.prompts>=5 then break end
        if u.name and u.knowledge and u.role<6 then out.prompts[#out.prompts+1]=u.name..": "..u.knowledge.focus end
    end
    if #out.prompts==0 then out.prompts[1]="Review your recorded spell sequence and note one question to practice next. No reliable ability-specific guidance is available." end
    return out
end
-- Read-only inspection shared by the timeline and private peer detail.
-- A cooldown snapshot is an immediate observation, never a reconstructed timer.
function A.Inspect(record,row,analysis)
    local result={times={},cooldowns={},knowledge=ns.AbilityKnowledge.Get(record.client,row.id)}
    analysis=analysis or A.Analyze(record)
    local primary=analysis.pairs and analysis.pairs[row] or row
    for _,u in ipairs(analysis.uses) do
        if u.id==primary.id then for _,ms in ipairs(u.times) do result.times[#result.times+1]=ms end;break end
    end
    for _,v in ipairs(analysis.cooldowns) do
        if v.id==row.id and v.ms==row.ms and (v.duration~=nil or v.charges~=nil) then result.cooldowns[#result.cooldowns+1]=v end
    end
    return result
end
-- Research prompts, not recommendations inferred from opponent actions or assumed talents.
-- Only names of the player's observed researched abilities are surfaced.
function A.Counterplay(record,enemy,analysis,translate,format)
    translate=translate or function(v)return v end;format=format or string.format
    local k=ns.AbilityKnowledge.Get(record.client,enemy.id)
    if not k or A.Role(record.client,enemy)==6 then return translate("No reviewed counterplay for this exact ability and client.") end
    local role=A.Role(record.client,enemy)
    local specific=k.counterplay
    for _,tag in ipairs(k.tags)do
        if specific then break end
        if tag=="interrupt" then specific="Review when you began your next cast. An interrupt or lockout is not established.";break
        elseif tag=="major" and role==1 then specific="Review your available defensive options around this offensive cooldown. Its actual effect is not observed."
        elseif tag=="mobility" then specific="Review distance and positioning around this movement ability. Actual movement is not recorded."
        elseif tag=="escape" or tag=="dispel" then specific="Review control and recovery timing. Removal or prevention of an effect is not established."
        end
    end
    local prompt=specific or ({
        "Review the pressure around this activation. Consider creating space or preparing a defensive response.",
        "Review whether you committed major offense around this defensive activation. Its actual effect or end is not observed.",
        "Review your positioning and possible escape options. A control application or duration is not established.",
        "Review whether you could create a safe opportunity to disrupt recovery; the heal and its target are not observed.",
        "Review how this utility activation changed your plan. Its actual effect is not observed.",
    })[role]
    local wanted=role==1 and {[2]=true,[3]=true} or role==4 and {[3]=true} or role==3 and {[2]=true,[5]=true} or nil
    local names={}
    if wanted then
        for _,u in ipairs((analysis or A.Analyze(record)).uses) do
            if u.knowledge and wanted[u.role] and #names<3 then
                local duplicate=false;for _,name in ipairs(names) do if name==u.name then duplicate=true;break end end
                if not duplicate then names[#names+1]=u.name end
            end
        end
    end
    prompt=translate(prompt)
    if #names>0 then prompt=prompt.."\n"..format("Your recorded tools to review: %s. Availability, range and effectiveness are not established.",table.concat(names,", ")) end
    return prompt
end
-- One shared comparison projection; no new archive or opponent inference.
-- The same normalized activation analysis supplies both sides.
function A.Compare(a,b,current)
    if not a or not b or a.client~=b.client or a.scope~=b.scope then return nil end
    local x,y=current or A.Analyze(a),A.Analyze(b)
    local delta={};for i=1,6 do delta[i]=x.counts[i]-y.counts[i] end
    local ea,eb=a.evidence,b.evidence
    local out={delta=delta,current=x,previous=y,sameSpec=ea and eb and ea.class and ea.class==eb.class and ea.spec and ea.spec==eb.spec or false,
        sameBuild=ea and eb and ea.build and ea.build==eb.build or false,
        sameOpponentClass=ea and eb and ea.opponentClass and ea.opponentClass==eb.opponentClass or false,
        elapsed=math.max(a.elapsed,b.elapsed),shared={}}
    local function Detail(r,m)
        local d={points={},segments={},samples=m.health,defense=A.Missing(r)==0 and A.FirstDefense(r,m) or nil}
        local previous
        for _,sample in ipairs(A.PlotSamples(m.samples)) do
            if type(sample.health)=="number" and sample.health>=0 and sample.health<=100 and sample.ms>=0 and sample.ms<=r.elapsed then
                d.points[#d.points+1]=sample
                if not d.low or sample.health<d.low.health then d.low=sample end
                if previous and sample.ms>previous.ms and sample.ms-previous.ms<=1500 then
                    d.segments[#d.segments+1]={previous,sample}
                end
                previous=sample
            else previous=nil end
        end
        return d
    end
    out.left=Detail(a,x);out.right=Detail(b,y)
    if ns.BurstReview then out.burst=ns.BurstReview.Compare(a,b,x,y)end
    if ns.CombatReviewMetrics then out.metrics=ns.CombatReviewMetrics.Compare(a,b) end
    local map={};for _,u in ipairs(y.uses) do map[u.id]=u end
    local firstA,firstB={},{}
    for _,v in ipairs(x.activations)do firstA[v.row.id]=firstA[v.row.id] or v.row end
    for _,v in ipairs(y.activations)do firstB[v.row.id]=firstB[v.row.id] or v.row end
    for _,u in ipairs(x.uses)do
        local v=map[u.id]
        if v then out.shared[#out.shared+1]={id=u.id,name=u.name,left=#u.times,right=#v.times,
            firstLeft=firstA[u.id],firstRight=firstB[u.id]} end
    end
    return out
end
-- Ranking candidates uses known player specialization, not an inferred
-- opponent specialization. Unknown metadata never counts as a match.
function A.ComparisonPriority(record,summary)
    if not record or not summary or summary.client~=record.client or summary.scope~=record.scope then return nil end
    local e=record.evidence or {}
    local opponent=e.opponentClass and e.opponentClass==summary.opponentClass
    local spec=e.class and e.class==summary.class and e.spec and e.spec==summary.spec
    return (opponent and 2 or 0)+(spec and 1 or 0)
end

-- S06: pure post-duel projection; timestamps retain the recorder's origin
-- (including countdown). No interpolation, enemy inference or skill grades.
function A.ContextAt(analysis,ms)
    local result
    for _,sample in ipairs(analysis.samples or {}) do
        if sample.ms>ms then break end
        -- The most recent sample is authoritative, even if unreadable.
        result=sample
    end
    if result and ms-result.ms<=1500 then return result end
end
function A.FirstDefense(record,analysis)
    analysis=analysis or A.Analyze(record)
    for _,event in ipairs(analysis.activations) do
        if event.role==2 then
            local sample=A.ContextAt(analysis,event.row.ms)
            return event.row,sample and sample.health,sample
        end
    end
end
function A.Story(record,analysis,translate,format)
    translate=translate or function(v)return v end;format=format or string.format
    analysis=analysis or A.Analyze(record)
    local out={moments={},uses=analysis.uses,health=analysis.health,power=analysis.power}
    local seen,chosen={},{}
    local function Add(row,title,kind,body)
        if not row or seen[row] then return end
        seen[row]=true
        out.moments[#out.moments+1]={row=row,ms=row.ms,title=title,kind=kind,body=body,
            context=A.ContextAt(analysis,row.ms)}
    end
    local first=analysis.activations[1]
    if first then Add(first.row,"Opening ability","opening",first.row.name) end
    local longest
    for _,chain in ipairs(analysis.sequences) do
        if not longest or #chain>#longest then longest=chain end
    end
    if longest then
        local row=longest[1]
        local message=format("%d offensive activations across %s.",#longest,format("%.1fs",(longest[#longest].ms-row.ms)/1000))
        if seen[row] then
            for _,moment in ipairs(out.moments) do if moment.row==row then moment.body=moment.body.." • "..message end end
        else Add(row,"Offensive sequence","offense",message) end
    end
    local titles={[2]={"Defensive activation","defense"},[3]={"Control activation","control"},[4]={"Healing activation","healing"}}
    for _,event in ipairs(analysis.activations) do
        local kind=titles[event.role]
        if kind and not chosen[event.role] then
            chosen[event.role]=true
            Add(event.row,kind[1],kind[2],event.row.name)
        end
        local knowledge=ns.AbilityKnowledge.Get(record.client,event.row.id)
        if knowledge and knowledge.key=="gladiators-medallion" and not chosen.trinket then
            chosen.trinket=true;Add(event.row,"Trinket activation","utility",event.row.name)
        end
    end
    for _,row in ipairs(record.rows) do
        if row.event=="interrupted" then Add(row,"Interrupted cast","interrupted",format("%s — cause not established.",row.name));break end
    end
    local previous,drop,low
    for _,sample in ipairs(analysis.samples) do
        if sample.health~=nil then
            if not low or sample.health<low.health then low=sample end
            if previous and sample.ms-previous.ms<=2000 and previous.health-sample.health>=20
                and (not drop or previous.health-sample.health>drop.amount) then
                drop={before=previous,after=sample,amount=previous.health-sample.health}
            end
            previous=sample
        else previous=nil end
    end
    out.low=low;out.drop=drop
    if drop then
        out.moments[#out.moments+1]={ms=drop.after.ms,title="Health drop observed",kind="health",
            body=format("%.0f%% to %.0f%% in %.1fs",drop.before.health,drop.after.health,(drop.after.ms-drop.before.ms)/1000),context=drop.after}
    end
    table.sort(out.moments,function(x,y)
        if x.ms~=y.ms then return x.ms<y.ms end
        return x.kind<y.kind
    end)
    local labels={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Outcome unknown"}
    out.moments[#out.moments+1]={ms=record.elapsed,title=labels[record.outcome] or labels.unknown,kind="result",
        body=translate("Recording ended."),context=A.ContextAt(analysis,record.elapsed)}
    out.firstDefense,out.defenseHealth,out.defenseSample=A.FirstDefense(record,analysis)
    return out
end
