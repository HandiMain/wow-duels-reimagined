local _,ns=...
-- One recorder for automatic personal reviews and explicit private tests. No competitive writes or peer sends.
local Safety=ns.RuntimeSafety
local LIMIT, TIMEOUT, AUTO_TIMEOUT, NEAR_END=1024,300,1800,.75
local eventMap={UNIT_SPELLCAST_SUCCEEDED="success",UNIT_SPELLCAST_START="start",
    UNIT_SPELLCAST_STOP="stop",UNIT_SPELLCAST_INTERRUPTED="interrupted",
    UNIT_SPELLCAST_CHANNEL_START="channel_start",UNIT_SPELLCAST_CHANNEL_STOP="channel_stop",
    UNIT_SPELLCAST_EMPOWER_START="empower_start",UNIT_SPELLCAST_EMPOWER_STOP="empower_stop",
    UNIT_SPELLCAST_FAILED="failed",UNIT_SPELLCAST_FAILED_QUIET="failed"}
local labels={success="Successful cast event",start="Cast started",stop="Cast stopped",interrupted="Cast interrupted (cause unknown)",
    channel_start="Channel started",channel_stop="Channel stopped",empower_start="Empower started",empower_stop="Empower stopped"}
-- Provisional classifications from our own Warrior probe observations. Keep rows;
-- neither an observed success nor a same-name spell is proof of a button press.
local secondary={ [126664]=true,[385060]=true,[385061]=true,[385062]=true }
local function Category(id,client)
    -- These provisional IDs were observed on Retail only.
    if client~="retail" then return "unclassified" end
    if id==1283376 then return "noncombat" end
    if secondary[id] then return "secondary_candidate" end
    return "unclassified"
end
local function Finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
local function Int(v,max) return Finite(v) and v>=0 and v<=max and v%1==0 end
local function Clean(v,max) if type(v)=="string" then return v:gsub("[%c|]"," "):sub(1,max) end end

-- Personal loadout snapshots. Read once at the confirmed countdown; never
-- query live equipment to fill an older record.
local loadoutSlots={1,2,3,15,5,9,10,6,7,8,11,12,13,14,16,17}
local function ItemLink(v)
    if type(v)~="string" or #v>1024 or v:find("[%c]") then return nil end
    if v:match("^|c%x%x%x%x%x%x%x%x|Hitem:[%d:%-]+|h%[[^|]+%]|h|r$") or v:match("^|Hitem:[%d:%-]+|h%[[^|]+%]|h$") then return v end
    -- Retail 11.1.5 introduced named quality colors. Strip only the
    -- outer color wrapper, retaining the complete item payload and name.
    -- The normalized hyperlink remains compatible with existing readers.
    return v:match("^|cnIQ[0-8]:?(|Hitem:[%d:%-]+|h%[[^|]+%]|h)|r$")
end
local function ValidateLoadout(v,client)
    if type(v)~="table" or v.version~=1 then return nil end
    local out={version=1,gear={},talents={},pvp={}}
    if Int(v.level,1000) and v.level>0 then out.level=v.level end
    out.spec=Clean(v.spec,80)
    for _,slot in ipairs(loadoutSlots) do
        local g=type(v.gear)=="table" and v.gear[slot]
        if type(g)=="table" then
            local link=ItemLink(g.link)
            local id=Int(g.id,2147483647) and g.id>0 and g.id or nil
            if link and id and tonumber(link:match("|Hitem:(%d+)"))~=id then link=nil end
            if id and not link then out.gearPartial=true end
            if link or id then
                out.gear[slot]={link=link,id=id,name=Clean(g.name,120),icon=Int(g.icon,2147483647) and g.icon or nil,
                    quality=Int(g.quality,8) and g.quality or nil,level=Int(g.level,10000) and g.level or nil}
            elseif g.empty==true then out.gear[slot]={empty=true} end
        end
    end
    if v.gearPartial==true then out.gearPartial=true end
    if type(v.talents)=="table" and #v.talents<=512 then
        local seen={}
        for _,n in ipairs(v.talents) do
            if type(n)~="table" or not Int(n.id,2147483647) or n.id==0 or seen[n.id] or
                not Int(n.tree,2147483647) or n.tree==0 or not Int(n.rank,100) then
                out.talents={};out.talentPartial=true;break
            end
            seen[n.id]=true
            local row={id=n.id,tree=n.tree,rank=n.rank,max=Int(n.max,100) and n.max or nil,
                spell=Int(n.spell,2147483647) and n.spell>0 and n.spell or nil,
                icon=Int(n.icon,2147483647) and n.icon or nil,name=Clean(n.name,120)}
            if Finite(n.x) and Finite(n.y) and math.abs(n.x)<=100000 and math.abs(n.y)<=100000 then row.x,row.y=n.x,n.y end
            if Int(n.subtree,2147483647) and n.subtree>0 then row.subtree=n.subtree end
            out.talents[#out.talents+1]=row
        end
        out.talentRead=v.talentRead==true and not out.talentPartial or nil
    end
    if v.talentPartial==true then out.talentPartial=true end
    if client=="retail" and type(v.pvp)=="table" and #v.pvp<=12 then
        local seen={}
        for _,p in ipairs(v.pvp) do
            if type(p)=="table" and Int(p.id,2147483647) and p.id>0 and not seen[p.id] then
                seen[p.id]=true
                out.pvp[#out.pvp+1]={id=p.id,name=Clean(p.name,120),icon=Int(p.icon,2147483647) and p.icon or nil}
            else out.pvp={};return out end
        end
        out.pvpRead=v.pvpRead==true or nil
    end
    return out
end
local function CaptureLoadout(api,client)
    local function Plain(v,kind)return Safety.Plain(v,api,kind)end
    local function Read(fn,kind,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if ok then return Plain(v,kind) end
    end
    local function Field(t,k,kind)
        if not Plain(t,"table") then return nil end
        local ok,v=pcall(function()return t[k]end)
        if ok then return Plain(v,kind) end
    end
    local function ID(v) return Int(v,2147483647) and v>0 and v or nil end
    local function Array(t,limit)
        if not Plain(t,"table") then return nil end
        local ok,n=pcall(function()return #t end)
        if not ok or not Int(Plain(n,"number"),limit) then return nil end
        return n
    end
    local o={version=1,gear={},talents={},pvp={}}
    o.level=Read(api.UnitLevel,"number","player")
    if client=="retail" then
        local spec=Read(api.GetSpecialization,"number")
        if spec and type(api.GetSpecializationInfo)=="function" then
            local ok,_,name=pcall(api.GetSpecializationInfo,spec)
            if ok then o.spec=Plain(name,"string") end
        end
    end
    local items=api.C_Item or {}
    for _,slot in ipairs(loadoutSlots) do
        local link=ItemLink(Read(api.GetInventoryItemLink,"string","player",slot))
        local id=ID(Read(api.GetInventoryItemID,"number","player",slot))
        local icon=ID(Read(api.GetInventoryItemTexture,"number","player",slot))
        if link and id and tonumber(link:match("|Hitem:(%d+)"))~=id then link=nil end
        if link or id then
            o.gear[slot]={id=id,link=link,name=link and link:match("|h%[([^|]+)%]|h"),
                icon=icon,quality=Read(api.GetInventoryItemQuality,"number","player",slot),
                level=link and Read(items.GetDetailedItemLevelInfo or api.GetDetailedItemLevelInfo,"number",link)}
            if not link then o.gearPartial=true end
        else
            -- Do not equate inaccessible equipment with an empty slot.
            local empty=false
            if type(api.GetInventoryItemID)=="function" then
                local ok,v=pcall(api.GetInventoryItemID,"player",slot)
                if ok then
                    if Safety.Accessible(v,api) and v==nil and not icon then empty=true end
                end
            end
            if empty then o.gear[slot]={empty=true} else o.gearPartial=true end
        end
    end
    local function CaptureTalents()
        local traits=api.C_Traits
        if not traits then return end
        local spec=api.C_SpecializationInfo or {}
        local class=api.C_ClassTalents or {}
        local config
        if client=="forever" then
            local group=Read(spec.GetActiveSpecGroup,"number")
            if group then config=ID(Read(spec.GetCombatConfigIDForSpecGroup,"number",group)) end
        end
        config=config or ID(Read(class.GetActiveConfigID,"number"))
        if not config then return end
        -- Selection swaps may be staged even where ranks are unchanged. Do
        -- not claim a pending build as historical equipment/talent evidence.
        if type(traits.GetStagedChanges)=="function" then
            local ok,a,b,c=pcall(traits.GetStagedChanges,config)
            if not ok then o.talentPartial=true;return end
            for _,list in ipairs({a or {},b or {},c or {}}) do
                local count=Array(list,512)
                if not count or count>0 then o.talentPartial=true;return end
            end
        end
        local info=Read(traits.GetConfigInfo,"table",config)
        local trees=Field(info,"treeIDs","table")
        local count=Array(trees,16)
        if not count or count==0 then return end
        local seen={}
        for i=1,count do
            local tree=ID(Field(trees,i,"number"))
            local ids=tree and Read(traits.GetTreeNodes,"table",tree)
            local n=Array(ids,512)
            if not n or n==0 then o.talentPartial=true
            else
                for j=1,n do
                    local id=ID(Field(ids,j,"number"))
                    local node=id and Read(traits.GetNodeInfo,"table",config,id)
                    local rank=Field(node,"activeRank","number")
                    local visible=Field(node,"isVisible","boolean")
                    if not Int(rank,100) then o.talentPartial=true
                    elseif not seen[id] and (rank>0 or visible==true) then
                        if #o.talents>=512 then o.talentPartial=true;return end
                        seen[id]=true
                        local active=Field(node,"activeEntry","table")
                        local entry=ID(Field(active,"entryID","number"))
                        if not entry then
                            local options=Field(node,"entryIDs","table")
                            if Array(options,16)==1 then entry=ID(Field(options,1,"number")) end
                        end
                        local e=entry and Read(traits.GetEntryInfo,"table",config,entry)
                        local definition=ID(Field(e,"definitionID","number"))
                        local d=definition and Read(traits.GetDefinitionInfo,"table",definition)
                        local spell=ID(Field(d,"spellID","number"))
                        local spells=api.C_Spell or {}
                        local name=Field(d,"overrideName","string")
                        if not name or name=="" then name=spell and Read(spells.GetSpellName,"string",spell) end
                        local icon=spell and Read(spells.GetSpellTexture,"number",spell)
                        if rank>0 and not spell and not name then o.talentPartial=true end
                        o.talents[#o.talents+1]={id=id,tree=tree,rank=rank,max=Field(node,"maxRanks","number"),
                            spell=spell,name=name,icon=icon,x=Field(node,"posX","number"),y=Field(node,"posY","number"),
                            subtree=Field(node,"subTreeID","number")}
                    end
                end
            end
        end
        o.talentRead=#o.talents>0 and not o.talentPartial
    end
    local ok=pcall(CaptureTalents)
    if not ok then o.talentPartial=true end
    if client=="retail" then
        local spec=api.C_SpecializationInfo or {}
        local ids=Read(spec.GetAllSelectedPvpTalentIDs,"table")
        local count=Array(ids,12)
        if count then
            o.pvpRead=true
            for i=1,count do
                local id=ID(Field(ids,i,"number"))
                if not id then o.pvpRead=nil;break end
                local p={id=id}
                if type(api.GetPvpTalentInfoByID)=="function" then
                    local good,_,name,icon=pcall(api.GetPvpTalentInfoByID,id)
                    if good then p.name=Plain(name,"string");p.icon=Plain(icon,"number") end
                end
                o.pvp[#o.pvp+1]=p
            end
        end
    end
    return ValidateLoadout(o,client)
end

local outcomes={won=true,lost=true,fled=true,they_fled=true,unknown=true}
local SAMPLE_LIMIT,COOLDOWN_LIMIT=AUTO_TIMEOUT+1,LIMIT
local readKeys={"missing","restricted","failed","unusable","percentHealth","percentPower",
    "cooldownUpdates","cooldownUnavailable","cooldownOmitted","sampleOmitted","burstUnavailable"}
local function ValidateEvidence(e,elapsed,client)
    if type(e)~="table" then return nil end
    local out={samples={},cooldowns={}}
    if type(e.reads)=="table" then
        out.reads={}
        for _,k in ipairs(readKeys) do
            if Int(e.reads[k],1000000) then out.reads[k]=e.reads[k] end
        end
    end
    if ns.BurstReview then out.burst=ns.BurstReview.Validate(e.burst,client,elapsed)end
    if type(e.class)=="string" and #e.class<=20 and e.class:match("^[A-Z]+$") then out.class=e.class end
    if Int(e.spec,100000) and e.spec>0 then out.spec=e.spec end
    if type(e.opponentClass)=="string" and #e.opponentClass<=20 and e.opponentClass:match("^[A-Z]+$") then out.opponentClass=e.opponentClass end
    if type(e.build)=="string" and #e.build<=32 and e.build:match("^[%d%.]+$") then out.build=e.build end
    local function Percent(v) if Finite(v) and v>=0 and v<=100 then return v end end
    local last=-1
    if type(e.samples)=="table" and #e.samples<=SAMPLE_LIMIT then
        for _,s in ipairs(e.samples) do
            if type(s)~="table" or not Int(s.ms,elapsed) or s.ms<last then out.samples={};break end
            last=s.ms
            local p=Int(s.powerType,100) and s.powerType or nil
            out.samples[#out.samples+1]={ms=s.ms,health=Percent(s.health),power=p and Percent(s.power) or nil,powerType=p}
        end
    end
    last=-1
    if type(e.cooldowns)=="table" and #e.cooldowns<=COOLDOWN_LIMIT then
        for _,s in ipairs(e.cooldowns) do
            if type(s)~="table" or not Int(s.ms,elapsed) or s.ms<last or not Int(s.id,2147483647) or s.id==0 then out.cooldowns={};break end
            last=s.ms
            local v={ms=s.ms,id=s.id}
            if Int(s.delay,1000) and s.ms+s.delay<=elapsed then v.delay=s.delay end
            if Finite(s.duration) and s.duration>=0 and s.duration<=86400 then v.duration=s.duration end
            if type(s.onGCD)=="boolean" then v.onGCD=s.onGCD end
            if type(s.enabled)=="boolean" then v.enabled=s.enabled end
            if Int(s.charges,100) and Int(s.maxCharges,100) and s.charges<=s.maxCharges and s.maxCharges>0 then v.charges=s.charges;v.maxCharges=s.maxCharges end
            out.cooldowns[#out.cooldowns+1]=v
        end
    end
    return out
end
-- Validate and copy only known fields; no raw GUID, secret values or extra fields saved.
-- SavedVariables are plain serialized data. The live path checks accessibility first.
local function HistoryKey(id,owner)
    if type(id)~="string" or #id>40 or type(owner)~="string" or #owner>64
        or not owner:match("^Player%-%w[%w%-]*$") then return nil end
    local a,b=id:match("^run%-(%d+):(%d+)$")
    a,b=tonumber(a),tonumber(b)
    if not Int(a,2147483647) or a==0 or not Int(b,2147483647) or b==0
        or id~="run-"..a..":"..b then return nil end
    return id,owner
end
local function Validate(v)
    if type(v)~="table" or v.version~=1 or (v.scope~="LOCAL_TEST" and v.scope~="LOCAL") or v.state~="Completed"
        or (v.client~="retail" and v.client~="forever") or not outcomes[v.outcome]
        or not Int(v.elapsed,v.scope=="LOCAL" and AUTO_TIMEOUT*1000 or TIMEOUT*1000) or type(v.rows)~="table" or #v.rows>LIMIT then return nil end
    local o={version=1,scope=v.scope,state=v.state,client=v.client,outcome=v.outcome,elapsed=v.elapsed,rows={}}
    for _,k in ipairs({"failed","duplicates","restricted","omitted","unavailable","registered"}) do
        if not Int(v[k],1000000) then return nil end;o[k]=v[k]
    end
    if #v.rows==LIMIT and o.omitted>0 and v.gapAfter==LIMIT/2 then o.gapAfter=v.gapAfter end
    local last=-1
    for i,r in ipairs(v.rows) do
        if type(r)~="table" or not labels[r.event] or not Int(r.ms,v.elapsed) or r.ms<last or r.ms>v.elapsed
            or not Int(r.id,2147483647) or r.id==0 or type(r.name)~="string" or #r.name>80
            or (r.icon~=nil and not Int(r.icon,2147483647)) or (r.ref~=nil and not Int(r.ref,LIMIT)) then return nil end
        last=r.ms
        o.rows[i]={ms=r.ms,id=r.id,name=Clean(r.name,80),icon=r.icon,event=r.event,ref=r.ref,
            category=Category(r.id,v.client),nearEnd=r.event=="interrupted" and v.elapsed-r.ms<=NEAR_END*1000 or nil}
    end
    -- Old records remain readable. Optional evidence is validated independently.
    o.evidence=ValidateEvidence(v.evidence,v.elapsed,v.client)
    if v.scope=="LOCAL" then
        o.loadout=ValidateLoadout(v.loadout,v.client)
        if Int(v.countdown,10) and v.countdown>=1 then o.countdown=v.countdown end
    end
    if v.scope=="LOCAL" then
        o.historyID,o.historyOwner=HistoryKey(v.historyID,v.historyOwner)
        if o.historyID and ns.CombatReviewMetrics then o.metrics=ns.CombatReviewMetrics.Validate(o,v.metrics) end
    end
    return o
end
local function Build(api,detector,client,save,read,blocked,scope,autoHooks)
    local R={};local frame=api.CreateFrame("Frame")
    local spellResolver=api==_G and ns.ReviewSpellInfo or Safety.NewReviewSpellResolver(api)
    local current,report,remove,timer,autoRemove,lastAttempt
    local function Access(v)return Safety.Accessible(v,api)end
    local function Plain(v,kind)return Safety.Plain(v,api,kind)end
    local function Now()
        local ok,v=pcall(api.GetTime);if ok and Access(v) and Finite(v) then return v end
    end
    local function Count(k) report[k]=math.min(1000000,(report[k] or 0)+1) end
    local function Elapsed()
        local t=Now();if not t or not current or not current.started then return nil end
        return math.max(0,math.min((current.automatic and AUTO_TIMEOUT or TIMEOUT)*1000,math.floor((t-current.started)*1000+.5)))
    end
    local function Cleanup()
        current=nil;frame:UnregisterAllEvents()
        if remove then local f=remove;remove=nil;pcall(f) end
        if timer then local t=timer;timer=nil;pcall(function()t:Cancel()end) end
    end
    -- Keep the first half and a rotating final half. Evict spell GUIDs
    -- with their last retained event. Never persist a GUID or stitch a
    -- cast/channel across the missing middle.
    local function Chronological()
        local ordered,refs,nextID,details={},{},0,{}
        for i=1,#report.rows do
            local j=i
            if current.cursor and i>LIMIT/2 then
                if i==LIMIT/2+1 then refs={} end
                j=LIMIT/2+1+(current.cursor-1+i-LIMIT/2-1)%(LIMIT/2)
            end
            local row=report.rows[j]
            if current.cursor and row.ref then
                local copy={}
                for k,v in pairs(row) do copy[k]=v end
                if not refs[row.ref] then nextID=nextID+1;refs[row.ref]=nextID end
                copy.ref=refs[row.ref];row=copy
            end
            ordered[i]=row
            if current.cooldowns[j] then details[#details+1]=current.cooldowns[j] end
        end
        return ordered,details
    end
    local function Finish(state,result)
        if not current then return end
        local audit=api==_G and current.automatic and report.scope=="LOCAL" and ns.EventAudit
        local observed=api==_G and current.automatic and report.scope=="LOCAL"
        local cycle=current.cycle
        if audit and cycle and state=="Completed" then pcall(audit.Mark,cycle,"review","attempted") end
        report.rows,report.evidence.cooldowns=Chronological()
        if current.cursor then report.gapAfter=LIMIT/2 end
        report.elapsed=current.boundary or Elapsed() or 0
        report.outcome=result and outcomes[result] and result or "unknown"
        report.state=state
        for _,r in ipairs(report.rows) do
            if r.ms>report.elapsed then report.elapsed=r.ms end
        end
        for _,r in ipairs(report.rows) do
            r.nearEnd=r.event=="interrupted" and report.elapsed-r.ms<=NEAR_END*1000 and state=="Completed" or nil
        end
        if current.burst and not current.boundary and state=="Completed" then
            local ok,value=pcall(function()return current.burst.Finish(report.elapsed,ns.BurstReview.Snapshot(api,report.client))end)
            if ok then report.evidence.burst=value end
        end
        local hooks=current.hooks
        Cleanup()
        local safe
        if state=="Completed" and scope=="LOCAL_TEST" and save then
            safe=Validate(report)
            report.saved=false
            if safe then
                local ok,saved,id=pcall(save,safe)
                report.saved=ok and saved==true
                if observed and report.saved and ns.CombatReviewMetrics and ns.CombatReviewMetrics.Expect then
                    pcall(ns.CombatReviewMetrics.Expect,cycle,id,safe)
                end
            end
        end
        if audit and cycle and state=="Completed" and report.saved==true then
            pcall(audit.Mark,cycle,"review","completed")
        end
        if observed and ns.Diagnostics and ns.Diagnostics.ObserveTrace then
            pcall(ns.Diagnostics.ObserveTrace,"peer",state~="Completed" and "recorder_incomplete" or report.saved==true and "recorder_saved" or "recorder_save_failed")
        end
        -- Exchange receives only a completed, validated save result.
        if hooks then pcall(hooks.finish,safe,report.saved==true) end
        if observed and report.saved and ns.CombatReviewPage and ns.CombatReviewPage.RecordingSaved then
            pcall(ns.CombatReviewPage.RecordingSaved)
        end
    end
    local function Field(t,k,kind)
        if not Access(t) or type(t)~="table" then return nil end
        local ok,v=pcall(function()return t[k]end);if ok then return Plain(v,kind) end
    end
    local function Read(fn,kind,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if ok then return Plain(v,kind) end
    end
    local function Identity()

        local e=report.evidence
        if type(api.UnitClass)=="function" then
            local ok,_,token=pcall(api.UnitClass,"player")
            if ok then token=Plain(token,"string");if token and #token<=20 and token:match("^[A-Z]+$") then e.class=token end end
        end
        if type(api.GetBuildInfo)=="function" then
            local ok,_,build=pcall(api.GetBuildInfo)
            if ok then build=Plain(build,"string");if build and #build<=32 and build:match("^[%d%.]+$") then e.build=build end end
        end
        if report.client=="retail" then
            local index=Read(api.GetSpecialization,"number")
            if index and Int(index,10) and index>0 then
                local id=Read(api.GetSpecializationInfo,"number",index)
                if Int(id,100000) and id>0 then e.spec=id end
            end
        end
    end
    -- Only reuse the detector's already identity-checked LOCAL class metadata.
    -- No opponent names, GUIDs, spec guesses or extra unit scans are saved.
    local function OpponentClass(opponent)
        local m=opponent and opponent.metadata
        if not m or m.scope~="LOCAL" or type(opponent.guid)~="string" or m.guid~=opponent.guid then return end
        local c=Plain(m.class,"string")
        if c and #c<=20 and c:match("^[A-Z]+$") then
            local old=report.evidence.opponentClass
            if old and old~=c then current.opponentClassConflict=true;report.evidence.opponentClass=nil
            elseif not current.opponentClassConflict then report.evidence.opponentClass=c end
        end
    end
    -- Only diagnostic counts survive. Never store or format a protected value.
    local function Note(k)
        local e=report.evidence
        e.reads=e.reads or {}
        e.reads[k]=math.min(1000000,(e.reads[k] or 0)+1)
    end
    local function NumberFrom(fn,...)
        if type(fn)~="function" then Note("missing");return end
        local ok,value=pcall(fn,...)
        if not ok then Note("failed");return end
        if not Access(value) then Note("restricted");return end
        if not Finite(value) then Note("unusable");return end
        return value
    end
    local function Sample(ms)
        if not current or not ms or current.boundary then return end
        local list=report.evidence.samples
        if #list>=SAMPLE_LIMIT then Note("sampleOmitted");return end
        if #list>0 and ms-list[#list].ms<1000 then return end
        if not api.UnitHealth and not api.UnitPower and not api.UnitHealthPercent and not api.UnitPowerPercent then Note("missing");return end
        local function Ratio(a,b)
            if Finite(a) and Finite(b) and b>0 and a>=0 and a<=b then return math.floor(1000*a/b+.5)/10 end
        end
        local hp=Ratio(NumberFrom(api.UnitHealth,"player"),NumberFrom(api.UnitHealthMax,"player"))
        local pt=NumberFrom(api.UnitPowerType,"player")
        if not Int(pt,100) then pt=nil end
        local power=pt and Ratio(NumberFrom(api.UnitPower,"player",pt),NumberFrom(api.UnitPowerMax,"player",pt)) or nil
        -- Both native percentage forms can be restricted. With no scale
        -- curve the documented unit is a fraction. Never guess the scale.
        if hp==nil or (pt and power==nil) then
            local curve
            if type(api.CurveConstants)=="table" then
                local ok,v=Safety.Field(api.CurveConstants,"ScaleTo100",api)
                if ok then curve=v end
            end
            local scale=curve and 100 or 1
            if hp==nil then
                hp=Ratio(NumberFrom(api.UnitHealthPercent,"player",false,curve),scale)
                if hp~=nil then Note("percentHealth") end
            end
            if pt and power==nil then
                power=Ratio(NumberFrom(api.UnitPowerPercent,"player",pt,false,curve),scale)
                if power~=nil then Note("percentPower") end
            end
        end
        -- Missing observations remain gaps, never zeros or carried forward.
        list[#list+1]={ms=ms,health=hp,power=power,powerType=pt}
    end
    local function ReadCooldown(id,ms,delay)
        local v={id=id,ms=ms,delay=delay}
        local spell=api.C_Spell
        if spell and type(spell.GetSpellCooldown)=="function" then
            local ok,t=pcall(spell.GetSpellCooldown,id)
            if ok then
                v.duration=Field(t,"duration","number")
                v.enabled=Field(t,"isEnabled","boolean")
                if delay then v.onGCD=Field(t,"isOnGCD","boolean") end
            end
        elseif type(api.GetSpellCooldown)=="function" then
            local ok,_,duration,enabled=pcall(api.GetSpellCooldown,id)
            if ok then v.duration=Plain(duration,"number");local en=Plain(enabled,"number");if en==0 or en==1 then v.enabled=en==1 end end
        end
        if spell and type(spell.GetSpellCharges)=="function" then
            local ok,t=pcall(spell.GetSpellCharges,id)
            if ok then v.charges=Field(t,"currentCharges","number");v.maxCharges=Field(t,"maxCharges","number") end
        end
        if not Finite(v.duration) or v.duration<0 or v.duration>86400 then v.duration=nil end
        if not Int(v.charges,100) or not Int(v.maxCharges,100) or v.charges>v.maxCharges or v.maxCharges==0 then
            v.charges=nil;v.maxCharges=nil
        end
        return v
    end
    -- A success event may precede the native cooldown refresh. Use the
    -- next update for this exact cast, never a delayed poll in another duel.
    local function Cooldown(id,ms,slot)
        local v=ReadCooldown(id,ms)
        current.cooldowns[slot]=v
        if v.duration==nil and v.charges==nil then Note("cooldownUnavailable") end
        if current.watchCooldown then
            current.waiting=current.waiting or {}
            current.waiting[id]=slot
        end
    end
    local function UpdateCooldowns()
        local waiting=current.waiting
        current.waiting=nil
        if not waiting then return end
        local now=Elapsed()
        if not now then return end
        local list=current.cooldowns
        for id,index in pairs(waiting) do
            local old=list[index]
            local delay=now-old.ms
            if delay>=0 and delay<=1000 then
                local updated=ReadCooldown(id,old.ms,delay)
                if updated.duration~=nil or (old.duration==nil and updated.charges~=nil) then
                    list[index]=updated;Note("cooldownUpdates")
                end
            end
        end
    end
    local function Spell(id)
        local name,icon=spellResolver.Identity(id)
        return name and Clean(name,80) or "Spell "..id,icon
    end
    local function Event(_,event,unit,guid,id)
        if not current then return end
        if event=="PLAYER_ENTERING_WORLD" then Finish("World transition; not saved");return end
        if not current.started or current.boundary then return end
        if event=="SPELL_UPDATE_COOLDOWN" then UpdateCooldowns();return end
        if not Access(unit) then Count("restricted");return end
        if unit~="player" then return end
        if event=="UNIT_AURA" then
            if current.burst then
                local ms=Elapsed()
                if ms then
                    local ok=pcall(function()current.burst.Observe(ms,ns.BurstReview.Snapshot(api,report.client))end)
                    if not ok then current.burst.Observe(ms,nil)end
                end
            end
            return
        end
        if event=="UNIT_HEALTH" or event=="UNIT_POWER_UPDATE" or event=="UNIT_DISPLAYPOWER" then Sample(Elapsed());return end
        local kind=eventMap[event];if not kind then return end
        if kind=="failed" then Count("failed");return end
        if not Access(id) then Count("restricted");return end
        if not Int(id,2147483647) or id==0 then Count("unavailable");return end
        local ms=Elapsed();if not ms then Count("unavailable");return end
        if current.lastMS then ms=math.max(ms,current.lastMS) end
        local ref,key
        local cast=Plain(guid,"string")
        if cast and #cast>0 and #cast<=160 then
            key=cast..":"..id;local seen=current.seen[key]
            if seen and seen[kind] then Count("duplicates");return end
            if not seen then current.nextRef=current.nextRef+1;seen={ref=current.nextRef,n=0};current.seen[key]=seen end
            seen[kind]=true;seen.n=seen.n+1;ref=seen.ref
        end
        local slot=#report.rows+1
        if slot>LIMIT then
            local cursor=current.cursor or 1
            slot=LIMIT/2+cursor
            current.cursor=cursor%(LIMIT/2)+1
            Count("omitted")
            -- Drop the snapshot and any deferred refresh with its cast.
            local cd=current.cooldowns[slot]
            if cd then
                if current.waiting and current.waiting[cd.id]==slot then current.waiting[cd.id]=nil end
                current.cooldowns[slot]=nil;Note("cooldownOmitted")
            end
            local oldKey=current.keys[slot]
            local old=oldKey and current.seen[oldKey]
            if old then
                old.n=old.n-1
                if old.n==0 then current.seen[oldKey]=nil end
            end
        end
        current.keys[slot]=key;current.lastMS=ms
        local name,icon=Spell(id)
        report.rows[slot]={ms=ms,id=id,name=name,icon=icon,event=kind,ref=ref,category=Category(id,report.client)}
        if kind=="success" then Sample(ms);Cooldown(id,ms,slot) end
    end
    local function Observe(s)
        if not current or s.scope~=(scope=="SIMULATED" and "SIMULATED" or "LOCAL") then return end
        if s.active and s.state=="accepted" and not current.cycle then
            if blocked and blocked() then Finish("Test unavailable; not saved");return end
            if s.active.duelMode=="tournament" or s.active.kind=="death_duel" then Finish("Excluded duel; not saved");return end
            local t=Now();if not t then Finish("Clock unavailable; not saved");return end
            if report.scope=="LOCAL" and Int(s.active.countdown,10) and s.active.countdown>=1 then
                report.countdown=s.active.countdown
            end
            current.cycle=s.active.id;lastAttempt=s.active.id;current.started=t;report.state="Recording duel"
            if current.hooks then pcall(current.hooks.begin,s.active) end
            Identity();OpponentClass(s.active.opponent);Sample(0)
            if ns.BurstReview then
                local ok=pcall(function()
                    current.burst=ns.BurstReview.New(report.client)
                    assert(frame:RegisterUnitEvent("UNIT_AURA","player")~=false)
                    current.burst.Observe(0,ns.BurstReview.Snapshot(api,report.client))
                end)
                if not ok then current.burst=nil;Note("burstUnavailable") end
            end
            if report.scope=="LOCAL" then
                local ok,value=pcall(CaptureLoadout,api,report.client)
                if ok then report.loadout=value end
            end
            for _,e in ipairs({"UNIT_HEALTH","UNIT_POWER_UPDATE","UNIT_DISPLAYPOWER"}) do
                pcall(frame.RegisterUnitEvent,frame,e,"player")
            end
            local okUpdate,updateResult=pcall(frame.RegisterEvent,frame,"SPELL_UPDATE_COOLDOWN")
            current.watchCooldown=okUpdate and updateResult~=false
            for e in pairs(eventMap) do
                local ok,registered=pcall(frame.RegisterUnitEvent,frame,e,"player")
                if ok and registered~=false then Count("registered") elseif e=="UNIT_SPELLCAST_SUCCEEDED" then Finish("Success event unavailable; not saved");return end
            end
        elseif current.cycle and s.active and s.active.id==current.cycle and s.state=="finishing" and not current.boundary then
            OpponentClass(s.active.opponent)
            local boundary=Elapsed() or current.lastMS or 0
            Sample(boundary)
            if current.burst then
                local ok,value=pcall(function()return current.burst.Finish(boundary,ns.BurstReview.Snapshot(api,report.client))end)
                if ok then report.evidence.burst=value end
            end
            pcall(frame.UnregisterEvent,frame,"UNIT_AURA")
            pcall(frame.UnregisterEvent,frame,"SPELL_UPDATE_COOLDOWN")
            current.waiting=nil
            current.boundary=boundary
            report.state="Waiting for duel result"
            -- Stop spell intake at first detector end evidence. No unrelated post-duel casts.
            for e in pairs(eventMap) do pcall(frame.UnregisterEvent,frame,e) end
            for _,e in ipairs({"UNIT_HEALTH","UNIT_POWER_UPDATE","UNIT_DISPLAYPOWER"}) do pcall(frame.UnregisterEvent,frame,e) end
        elseif current.cycle and s.state=="idle" and s.last and s.last.id==current.cycle then
            if s.last.finishObserved and s.last.outcomeObserved and not s.last.conflict and s.last.reason~="world_transition" then
                OpponentClass(s.last.opponent)
                if current.automatic and report.scope=="LOCAL" and autoHooks and autoHooks.historyIdentity then
                    local ok,id,owner=pcall(autoHooks.historyIdentity,s.last)
                    if ok then report.historyID,report.historyOwner=HistoryKey(id,owner) end
                end
                Finish("Completed",s.last.outcome)
            else Finish("Incomplete duel evidence; not saved") end
        elseif current.cycle and (not s.active or s.active.id~=current.cycle) then Finish("Duel changed; not saved") end
    end
    frame:SetScript("OnEvent",function(...)local ok=pcall(Event,...);if not ok then Finish("Event error; not saved")end end)
    function R.IsActive()return current~=nil end
    function R.GetEventExpectation(r)
        if api~=_G then return nil end
        if not autoRemove then return false end
        if not current or not current.automatic or current.cycle~=r.id then
            -- Automatic recording may legitimately have been blocked at start.
            return nil
        end
        return r.finishObserved==true and r.outcomeObserved==true and not r.conflict
            and r.reason~="world_transition"
    end
    local function Start(hooks,snapshot)
        if api==_G and ns.Client.CombatReviewEnabled==false then return false,"Combat Review disabled." end
        if current then return false,"Recorder test already active." end
        if hooks~=nil and (scope~="LOCAL_TEST" or type(hooks)~="table" or type(hooks.begin)~="function" or type(hooks.finish)~="function") then return false,"Invalid private recorder test." end
        local kind=client();if kind~="retail" and kind~="forever" then return false,"Client unsupported." end
        if blocked then local why=blocked();if why then return false,why end end
        local ok,v=pcall(api.InCombatLockdown)
        if not ok or Plain(v,"boolean")~=false then return false,"Start outside combat before a duel." end
        if not snapshot and detector.GetSnapshot().state~="idle" then return false,"Start outside combat before a duel." end
        if snapshot and api==_G and Read(api.IsInInstance,"boolean")~=false then return false,"Automatic review is for open-world duels." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        report={version=1,scope=snapshot and scope=="LOCAL_TEST" and "LOCAL" or scope,client=kind,state="Waiting for a duel",rows={},elapsed=0,outcome="unknown",failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=0,evidence={samples={},cooldowns={}}}
        current={seen={},keys={},cooldowns={},nextRef=0,hooks=hooks or (snapshot and autoHooks),automatic=snapshot~=nil}
        local owner=current
        local ready=pcall(function()
            assert(frame:RegisterEvent("PLAYER_ENTERING_WORLD")~=false)
            if not snapshot then
                remove=detector.Subscribe(function(s)
                    if current~=owner then return end
                    local good=pcall(Observe,s)
                    if not good and current==owner then Finish("Detector callback error; not saved") end
                end)
                assert(type(remove)=="function")
            end
            timer=api.C_Timer.NewTimer(snapshot and AUTO_TIMEOUT or TIMEOUT,function()
                if current==owner then Finish("Timed out; not saved") end
            end)
            assert(timer and type(timer.Cancel)=="function")
        end)
        if not ready then Finish("Setup unavailable; not saved");return false,"Recorder setup unavailable." end
        if snapshot then Observe(snapshot);if current~=owner then return false,"Recorder setup unavailable." end end
        return true,snapshot and "Recording eligible duel." or "Recorder armed for one test duel (5-minute limit)."
    end
    function R.Start(hooks)return Start(hooks,nil)end
    -- One lightweight lifecycle listener; spell and unit events exist only during a duel.
    -- A manual/private test always owns its recording, never a second engine.
    function R.EnableAutomatic()
        if api==_G and ns.Client.CombatReviewEnabled==false then return false end
        if autoRemove then return true end
        autoRemove=detector.Subscribe(function(s)
            local ok=pcall(function()
                if s.scope~=(scope=="SIMULATED" and "SIMULATED" or "LOCAL") then return end
                if current then
                    if current.automatic then Observe(s)
                    elseif s.state=="accepted" and s.active then lastAttempt=s.active.id end
                    return
                end
                if s.state~="accepted" or not s.active or s.active.id==lastAttempt then return end
                lastAttempt=s.active.id
                if s.active.duelMode=="tournament" or s.active.tournamentSession or s.active.kind=="death_duel" then return end
                Start(nil,s)
            end)
            if not ok and current and current.automatic then Finish("Detector callback error; not saved") end
        end)
        return true
    end
    function R.DisableAutomatic()
        if current and current.automatic then Finish("Stopped; not saved") end
        if autoRemove then local off=autoRemove;autoRemove=nil;off() end
    end
    function R.Stop()if current then Finish("Stopped; not saved")end end
    function R.GetResources() return {active=current~=nil,subscriptions=remove and 1 or 0,automaticSubscriptions=autoRemove and 1 or 0,timers=timer and 1 or 0} end
    function R.GetLatestCompleted() return read and Validate(read()) or nil end
    function R.GetReport()
        local r=report or R.GetLatestCompleted()
        if not r then return "No review yet. Complete an eligible duel." end
        local elapsed=current and (current.boundary or Elapsed()) or r.elapsed
        local lines={r.scope.." | Personal Combat Recorder 1.0 | "..r.client.." | "..r.state,
            "Personal review only; no competitive history or ranking changes. Spell-event sharing is explicit after a completed eligible duel.",
            "Outcome: "..r.outcome.." | Observed elapsed (includes countdown): "..string.format("%.2fs",(elapsed or 0)/1000),
            "Rows: "..#r.rows.." / "..LIMIT.." | Registered event types: "..r.registered,
            "Failed events (not mistakes): "..r.failed.." | Exact duplicates excluded: "..r.duplicates.." | Restricted: "..r.restricted.." | Unavailable: "..r.unavailable.." | Capacity omissions: "..r.omitted,
            "--- Observed spell events (not verified button presses) ---"}
        local rows,details=r.rows,nil
        if current then rows,details=Chronological() end
        for _,row in ipairs(rows) do
            local label=labels[row.event]
            if row.nearEnd then label="Cast interrupted near duel end (cause unknown)" end
            local category=row.category=="secondary_candidate" and " | Secondary effect candidate" or row.category=="noncombat" and " | Non-combat event" or ""
            lines[#lines+1]=string.format("+%.2fs | %s | %s (%d) | %s%s",row.ms/1000,label,row.name,row.id,row.ref and ("cast #"..row.ref) or "cast identity unavailable",category)
        end
        local e=r.evidence
        if e then
            local h,p=0,0
            for _,s in ipairs(e.samples or {}) do if s.health~=nil then h=h+1 end;if s.power~=nil then p=p+1 end end
            lines[#lines+1]="Context samples: "..#e.samples.." | readable health: "..h.." | readable power: "..p.." | immediate cooldown snapshots: "..#(details or e.cooldowns)
        end
        if e and e.reads then
            local counters={}
            for _,k in ipairs(readKeys) do
                if e.reads[k] then counters[#counters+1]=k.."="..e.reads[k] end
            end
            lines[#lines+1]="Review reads: "..table.concat(counters,", ")
        end
        lines[#lines+1]="Latest five completed reviews are retained per character. Saved notes preserve their duels separately. Incomplete recordings never replace them."
        if r.saved==false then lines[#lines+1]="Completed review could not be saved." end
        lines[#lines+1]="Only your own events are saved. Meter estimates are separate from spell events."
        return table.concat(lines,"\n")
    end
    return R
end
local R=Build(_G,ns.DuelDetection,ns.Client.Kind,ns.Settings.SaveAcademyRecorderTest,ns.Settings.GetAcademyRecorderTest,function()
    if ns.CombatCapabilities and ns.CombatCapabilities.IsActive() then return "Stop the capability probe first." end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive() then return "Stop the solo simulation before testing a real duel." end
end,"LOCAL_TEST",{
    historyIdentity=function(result)
        if ns.CompetitiveLifecycle and ns.CompetitiveLifecycle.ReviewHistoryIdentity then
            return ns.CompetitiveLifecycle.ReviewHistoryIdentity(result)
        end
    end,
    begin=function(active)if ns.DualReview then ns.DualReview.BeginAutomatic(active) end end,
    finish=function(record,saved)if ns.DualReview then ns.DualReview.FinishAutomatic(record,saved) end end,
})
ns.CombatRecorder=R
R.ValidateTestRecord=Validate
-- Explicit read-only current comparison. Never writes a historical snapshot.
function R.ReadCurrentLoadout()
    local client=ns.Client.Kind()
    if client~="retail" and client~="forever" or R.IsActive() then return nil end
    local ok,combat=Safety.ReadFive(InCombatLockdown)
    if not ok or combat~=false then return nil end
    local good,value=pcall(CaptureLoadout,_G,client)
    if good then return value,client end
end
function R.NewSandbox(api,detector,client)return Build(api,detector,client,nil,nil,nil,"SIMULATED")end
if ns.Client.CombatReviewEnabled==false then return end
local login=CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent",function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if ns.Client.Kind()=="retail" or ns.Client.Kind()=="forever" then R.EnableAutomatic() end
end)
