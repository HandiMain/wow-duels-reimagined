local _,ns=...
-- Temporary beta-only live diagnosis. This is an opt-in observation
-- instrument, not a damage meter or duel statistics writer. No fake records,
-- SavedVariables, communication, combat queries, CVars or Blizzard resets.
local function Build(api,detector,client)
    local R={}
    local active,frame,timer,last,automaticRemove,lastAutomatic
    local automaticStatus="Not initialized"
    local WAIT,ATTEMPTS,RECOVERY=1,5,15
    local kinds={"DamageDone","DamageTaken","HealingDone","Absorbs","EnemyDamageTaken"}
    local Safety=ns.RuntimeSafety
    local function Plain(v,kind)return Safety.Plain(v,api,kind)end
    local function Read(fn,kind,...)
        if type(fn)~="function" then return nil end
        local ok,v=pcall(fn,...);if ok then return Plain(v,kind) end
    end
    local function Field(t,k,kind)
        local ok,v=Safety.Field(t,k,api)
        if ok and type(v)==kind then return v end
    end
    local function Number(v,max)
        if type(v)=="number" and v==v and v>=0 and v<=max then return v end
    end
    local function Length(t,limit)return Safety.Length(t,limit,api)end
    local function Clock()return Number(Read(api.GetTime,"number"),1e12)end
    local function ClearCombat()
        return Read(api.InCombatLockdown,"boolean")==false and Read(api.UnitAffectingCombat,"boolean","player")==false
    end
    local function OpenWorld()
        return Read(api.IsInInstance,"boolean")==false and Read(api.IsInGroup,"boolean")==false
    end
    local function Meter()
        local m=Plain(api.C_DamageMeter,"table")
        if not m or type(m.GetAvailableCombatSessions)~="function" or type(m.GetCombatSessionFromID)~="function"
            or Read(m.IsDamageMeterAvailable,"boolean")~=true then return nil end
        return m
    end
    local function EnumValue(name)
        return Field(Field(api.Enum,"DamageMeterType","table"),name,"number")
    end
    -- Beta estimates are supported on the observed Retail patch/interface
    -- family, with runtime API and enum checks at each eligible capture.
    local function AutomaticShape()
        local m=Plain(api.C_DamageMeter,"table")
        if not m then return false end
        for _,name in ipairs({"IsDamageMeterAvailable","GetAvailableCombatSessions","GetCombatSessionFromID","GetCombatSessionSourceFromID"}) do
            if not Field(m,name,"function") then return false end
        end
        local seen={}
        for _,name in ipairs(kinds) do
            local value=Number(EnumValue(name),2147483647)
            if value==nil or value%1~=0 or seen[value] then return false end
            seen[value]=true
        end
        return true
    end
    local function Sessions(m)
        if not ClearCombat() or not OpenWorld() then return nil end
        local list=Read(m.GetAvailableCombatSessions,"table")
        local count=Length(list,128);if count==nil then return nil end
        local map={}
        for i=1,count do
            local entry=Field(list,i,"table")
            local id=Number(Field(entry,"sessionID","number"),9007199254740991)
            if not id or id%1~=0 or map[id]~=nil then return nil end
            local seconds=Number(Field(entry,"durationSeconds","number"),86400)
            map[id]=seconds or false
        end
        return map,count
    end
    local function ShowNumber(v)
        if v==nil or v==false then return "unavailable" end
        return string.format("%.2f",v)
    end
    local function Diff(before,after)
        local new,changed,removed={},{},0
        for id,d in pairs(after)do
            if before[id]==nil then new[#new+1]=id
            elseif before[id]~=d then changed[#changed+1]=id end
        end
        for id in pairs(before)do if after[id]==nil then removed=removed+1 end end
        table.sort(new);table.sort(changed)
        local id,kind
        if #new==1 and #changed==0 then id,kind=new[1],"NEW"
        elseif #new==0 and #changed==1 then id,kind=changed[1],"REUSED"
        elseif #new+#changed>0 then kind="AMBIGUOUS"
        else kind="NO CHANGE" end
        return id,kind,#new,#changed,removed
    end
    -- Exact GUID comparisons only for source identity. Target details have
    -- names, not GUIDs; exact name match is reported as evidence, not proof.
    local function Identity(t)
        return Field(t,"guid","string"),Field(t,"display","string")
    end
    -- A pet is associated only through readable live unit identities and
    -- an affirmative ownership/controller API result. Cache evidence for
    -- this duel only, since a pet may disappear before the meter settles.
    local function VerifiedToken(guid)
        if not guid then return nil end
        local token=Read(api.UnitTokenFromGUID,"string",guid)
        if token and Read(api.UnitGUID,"string",token)==guid then return token end
    end
    local function PeerControls(a,guid,token)
        if not guid or guid==a.peerGuid or guid==a.meGuid then return false end
        if a.peerControlled and a.peerControlled[guid] then return true end
        if not ClearCombat() or not OpenWorld() then return false end
        local peer=VerifiedToken(a.peerGuid)
        token=token or VerifiedToken(guid)
        if peer and token and Read(api.UnitGUID,"string",token)==guid
            and Read(api.UnitIsOwnerOrControllerOfUnit,"boolean",peer,token)==true then
            a.peerControlled=a.peerControlled or {}
            a.peerControlled[guid]=true
            return true
        end
        return false
    end
    local function RememberVisiblePets(a)
        if not a.peerGuid or type(api.UnitIsOwnerOrControllerOfUnit)~="function"
            or not VerifiedToken(a.peerGuid) then return end
        -- One bounded pre-combat snapshot; no polling or pet-name guesses.
        for i=1,40 do
            local token="nameplate"..i
            local guid=Read(api.UnitGUID,"string",token)
            if guid then PeerControls(a,guid,token) end
        end
    end
    local function TargetCounts(detail,a,counts)
        if not Plain(detail,"table") then counts.missingDetails=counts.missingDetails+1;return end
        local function Count(t)
            local amount=Number(Field(t,"amount","number"),1e15)
            local name=Field(t,"unitName","string")
            if amount==nil then counts.unreadableTargets=counts.unreadableTargets+1;return end
            counts.targets=counts.targets+1
            if name and name~="" then
                if a.peerName and name==a.peerName then counts.peerNames=counts.peerNames+1
                elseif a.meName and name==a.meName then counts.selfNames=counts.selfNames+1
                else counts.otherNames=counts.otherNames+1 end
            else counts.unnamed=counts.unnamed+1 end
            if Field(t,"isPet","boolean")==true then counts.pets=counts.pets+1 end
            if Field(t,"isMob","boolean")==true then counts.mobs=counts.mobs+1 end
        end
        -- Generated documentation describes a target structure; builds
        -- may expose a list. Probe both readable shapes without guessing.
        if Field(detail,"amount","number")~=nil or Field(detail,"unitName","string")~=nil then
            counts.singleDetails=counts.singleDetails+1;Count(detail)
        else
            local n=Length(detail,128)
            if not n or n==0 then counts.missingDetails=counts.missingDetails+1;return end
            counts.listDetails=counts.listDetails+1
            for i=1,n do
                local t=Field(detail,i,"table")
                if t then Count(t) else counts.unreadableTargets=counts.unreadableTargets+1 end
            end
        end
    end
    local function SpellDetails(m,id,kind,source,a)
        if type(m.GetCombatSessionSourceFromID)~="function" then return "spell API unavailable" end
        local guid=Field(source,"sourceGUID","string")
        local creature=Field(source,"sourceCreatureID","number")
        -- Never pass a restricted or guessed identity to the API.
        if not guid and not creature then return "source identity unavailable" end
        if not ClearCombat() or not OpenWorld() then return "read canceled" end
        local info=Read(m.GetCombatSessionSourceFromID,"table",id,kind,guid,creature)
        local spells=Field(info,"combatSpells","table")
        local n=Length(spells,256)
        if n==nil then return "spell rows unavailable" end
        local counts={readable=0,unreadable=0,targets=0,unreadableTargets=0,peerNames=0,selfNames=0,otherNames=0,unnamed=0,pets=0,mobs=0,
            singleDetails=0,listDetails=0,missingDetails=0}
        local sum=0
        for i=1,n do
            local row=Field(spells,i,"table")
            local spellID=Number(Field(row,"spellID","number"),2147483647)
            local amount=Number(Field(row,"totalAmount","number"),1e15)
            if spellID and amount then
                counts.readable=counts.readable+1;sum=sum+amount
                TargetCounts(Field(row,"combatSpellDetails","table"),a,counts)
            else counts.unreadable=counts.unreadable+1 end
        end
        return string.format("spells %d/%d; readable sum %s; target rows %d (peer name %d, self name %d, other %d, unnamed %d, pet %d, mob %d, unreadable %d); detail shapes single/list/missing %d/%d/%d",
            counts.readable,n,ShowNumber(sum),counts.targets,counts.peerNames,counts.selfNames,counts.otherNames,counts.unnamed,counts.pets,counts.mobs,counts.unreadableTargets,
            counts.singleDetails,counts.listDetails,counts.missingDetails),counts
    end
    local function Inspect(m,id,name,a)
        local kind=EnumValue(name)
        if kind==nil then return name..": enum unavailable" end
        if not ClearCombat() or not OpenWorld() then return name..": read canceled" end
        local data=Read(m.GetCombatSessionFromID,"table",id,kind)
        local sources=Field(data,"combatSources","table")
        local n=Length(sources,128)
        if n==nil then return name..": sources unavailable" end
        local own,peer,ownCount,peerCount,other,unknown,peerPets=nil,nil,0,0,0,0,0
        for i=1,n do
            local source=Field(sources,i,"table")
            local mine=Field(source,"isLocalPlayer","boolean")
            local guid=Field(source,"sourceGUID","string")
            if mine==true and (not a.meGuid or not guid or guid==a.meGuid) then
                ownCount=ownCount+1;own=source
            elseif mine==false and a.peerGuid and guid==a.peerGuid then
                peerCount=peerCount+1;peer=source
            elseif mine==false and guid and (not a.meGuid or guid~=a.meGuid) then
                if name=="EnemyDamageTaken" and PeerControls(a,guid) then peerPets=peerPets+1
                else other=other+1 end
            else unknown=unknown+1 end
        end
        local ownAmount=ownCount==1 and Number(Field(own,"totalAmount","number"),1e15) or nil
        local peerAmount=peerCount==1 and Number(Field(peer,"totalAmount","number"),1e15) or nil
        local seconds=Number(Field(data,"durationSeconds","number"),86400)
        local line=string.format("%s: sources %d; own %d (%s); peer GUID %d (%s); other %d; unknown %d; duration %s",
            name,n,ownCount,ShowNumber(ownAmount),peerCount,ShowNumber(peerAmount),other,unknown,ShowNumber(seconds))
        if name=="EnemyDamageTaken" then line=line.."; verified controlled units "..peerPets end
        local counts
        if ownCount==1 then
            local details
            details,counts=SpellDetails(m,id,kind,own,a)
            line=line.."; "..details
        end
        return line,{own=ownAmount,peer=peerAmount,ownCount=ownCount,peerCount=peerCount,other=other,unknown=unknown,seconds=seconds,
            peerNames=counts and counts.peerNames or 0}
    end
    -- A fresh, stable isolated meter segment is still meter evidence, not
    -- proof of duel-only attribution. Never attach these values to storage.
    local function Candidate(a,id,kind,duration,rows)
        if kind~="NEW" then return nil,"session not fresh" end
        if a.starts~=1 or a.ends~=1 then return nil,"combat boundary mismatch" end
        if not a.meGuid or not a.peerGuid then return nil,"identity unavailable" end
        -- The native segment ends at combat release, not at DUEL_FINISHED.
        -- Compare with observed boundaries, never an arbitrary duration pad.
        local span=a.combatStarted and a.combatEnded and Number(a.combatEnded-a.combatStarted,86400)
        if not a.elapsed or not span or not a.finishedAt or not a.recoveryUntil
            or a.combatEnded>a.recoveryUntil or a.combatStarted<a.started then
            return nil,"combat timing unavailable or outside recovery window"
        end
        if type(duration)~="number" or duration<=0 or duration>math.max(a.elapsed,span)+1 then return nil,"duration outside observed combat window" end
        local function Own(row)
            if row and row.ownCount==1 and row.peerCount==0 and row.other==0 and row.unknown==0 and row.seconds==duration then return row.own end
        end
        local d,e,t=rows.DamageDone,rows.EnemyDamageTaken,rows.DamageTaken
        local outgoing=Own(d)
        -- Outgoing evidence uses the exact rival GUID. For an incoming-only
        -- duel the native spell detail may supply only a matching name.
        -- This establishes association, not proof of per-opponent amounts.
        -- Never assign unknown or other details to the rival.
        local incoming=Own(t)
        local incomingEvidence=incoming~=nil and t.peerNames>0
        -- Verified rival-controlled recipients are not unrelated enemies.
        -- Extra enemy entries are not added to the local player source.
        -- Require independent incoming association as well as an exact
        -- rival GUID before allowing a mixed-enemy combat-session estimate.
        local outgoingEvidence=outgoing~=nil and e and e.peerCount==1 and e.ownCount==0
            and (e.other==0 or incomingEvidence) and e.peer~=nil and e.seconds==duration
        if not outgoingEvidence and not incomingEvidence then return nil,"damage source attribution mismatch" end
        return {id=id,seconds=duration,damage=outgoingEvidence and outgoing or nil,
            taken=(incomingEvidence or outgoingEvidence) and incoming or nil,healing=Own(rows.HealingDone)}
    end
    local function Same(a,b)
        return a and b and a.id==b.id and a.seconds==b.seconds and a.damage==b.damage
            and a.taken==b.taken and a.healing==b.healing
    end
    local function CancelTimer()
        local t=timer;timer=nil
        if t then pcall(function()t:Cancel()end) end
    end
    local function Finish(reason)
        local a=active;if not a then return end
        active=nil;CancelTimer()
        if frame then frame:UnregisterAllEvents() end
        if a.remove then pcall(a.remove) end
        local report={"S24 METER RESEARCH — NOT VERIFIED DUEL STATISTICS", "Client: "..a.client,
            "Result: "..reason.."; outcome "..(a.outcome or "not observed"),
            "Detector: "..(a.kind or "not observed").." / "..(a.direction or "not observed"),
            "Duel elapsed including countdown: "..ShowNumber(a.elapsed).."; combat starts/ends "..a.starts.."/"..a.ends,
            "Observed combat span: "..ShowNumber(a.combatStarted and a.combatEnded and a.combatEnded-a.combatStarted)
                .."; post-duel combat tail: "..ShowNumber(a.finishedAt and a.combatEnded and math.max(0,a.combatEnded-a.finishedAt)),
            "Opponent GUID at countdown: "..(a.peerGuid and "readable" or "unavailable").."; player GUID: "..(a.meGuid and "readable" or "unavailable"),
            "Baseline sessions: "..(a.baselineCount or "unavailable").."; attempts "..#a.attempts.."/"..ATTEMPTS}
        for _,v in ipairs(a.attempts)do report[#report+1]=v end
        if a.detail then report[#report+1]="Latest candidate session ONLY (not assigned to the duel):";for _,v in ipairs(a.detail)do report[#report+1]=v end end
        report[#report+1]="No names, GUIDs or spell IDs exported. No saved record changed. Missing rows are not zero."
        last=table.concat(report,"\n")
        if a.done then
            local totals
            if reason=="Bounded reads finished; attribution not verified" and a.automatic and a.stable and a.candidate then
                local c=a.candidate
                totals={damage=c.damage,taken=c.taken,healing=c.healing}
            end
            local ok,shown,why=pcall(a.done,reason,a.cycle,totals)
            if a.automatic then
                automaticStatus=totals and (not ok and "Result callback failed" or shown==true and "Meter values delivered" or "Values recovered; "..(type(why)=="string" and why or "result delivery unconfirmed"))
                    or "No values delivered: "..reason.."; "..(a.candidateReason or (a.candidate and "final samples unstable" or "no eligible sample"))
                last=last.."\nAutomatic display: "..automaticStatus
            end
        end
    end
    local function Schedule(seconds,fn)
        CancelTimer()
        local a=active
        local t
        local ok,value=pcall(api.C_Timer.NewTimer,seconds,function()
            if active~=a or timer~=t then return end
            timer=nil
            local good=pcall(fn)
            if not good then Finish("Probe read failed safely") end
        end)
        if not ok or not value then Finish("Timer unavailable");return false end
        t=value;timer=t;return true
    end
    local function Attempt()
        local a=active;if not a or not a.outcome then return end
        if not ClearCombat() or not OpenWorld() then Finish("Combat or world state changed");return end
        local m=Meter()
        local sessions,count
        if a.automatic and not AutomaticShape() then Finish("Meter API changed during capture");return end
        if m then sessions,count=Sessions(m) end
        local detail={}
        local line,candidate,rejection
        if sessions then
            local id,kind,new,changed,removed=Diff(a.baseline,sessions)
            line=string.format("%s; sessions %d; new/changed/removed %d/%d/%d",kind,count,new,changed,removed)
            if id then
                line=line.."; candidate ID "..string.format("%.0f",id).."; duration "..ShowNumber(sessions[id])
                local rows={}
                for _,name in ipairs(kinds)do
                    local text,row=Inspect(m,id,name,a);detail[#detail+1]=text;rows[name]=row
                end
                if a.automatic then candidate,rejection=Candidate(a,id,kind,sessions[id],rows) end
            end
        else line="Session list unavailable" end
        a.attempts[#a.attempts+1]="Attempt "..(#a.attempts+1)..": "..line
        a.detail=#detail>0 and detail or nil
        a.stable=Same(a.candidate,candidate);a.candidate=candidate
        if a.automatic then
            a.candidateReason=rejection or (not candidate and "no eligible session" or nil)
            a.attempts[#a.attempts]=a.attempts[#a.attempts].."; display gate: "..(a.candidateReason or (a.stable and "stable" or "waiting for stable sample"))
        end
        if #a.attempts>=ATTEMPTS then Finish("Bounded reads finished; attribution not verified")
        else Schedule(WAIT,Attempt) end
    end
    local function ReadyToRead(regen)
        local a=active
        if not a or not a.outcome or a.reading then return end
        local now=Clock()
        if not now or not a.recoveryUntil or now>a.recoveryUntil then Finish("Combat did not end in the recovery window");return end
        if ClearCombat() and OpenWorld() then
            a.reading=true;Schedule(WAIT,Attempt)
        elseif regen and not a.regenRetried and now<a.recoveryUntil then
            a.regenRetried=true;Schedule(math.min(.15,a.recoveryUntil-now),ReadyToRead)
        else Schedule(math.max(0,a.recoveryUntil-now),function()Finish("Combat did not end in the recovery window")end) end
    end
    local function Observe(s)
        local a=active
        if not a or not s or s.scope~="LOCAL" then return end
        if a.automatic and a.outcome and (s.challenge or s.active) then Finish("Another duel started");return end
        if not a.cycle and s.state=="accepted" and s.active then
            local duel=s.active
            -- Native outgoing calls are deliberately unclassified by the
            -- detector. Allow that observed origin for research only; the
            -- verified result gate still applies and no stats are saved.
            local ordinary=duel.kind=="standard" or (duel.kind=="unclassified" and duel.direction=="outgoing")
            if not ordinary or duel.duelMode=="tournament" or duel.tournamentSession or duel.duelMode=="showdown" or duel.showdownSession then
                Finish("Not a standard open-world research duel");return
            end
            if not ClearCombat() or not OpenWorld() then Finish("Countdown began in unsafe state");return end
            local m=Meter()
            if not m then Finish("Meter not available at countdown");return end
            a.baseline,a.baselineCount=Sessions(m)
            if not a.baseline then Finish("Baseline session list unreadable");return end
            a.cycle=duel.id;a.started=Clock();a.kind=duel.kind
            a.direction=duel.direction=="outgoing" and "outgoing" or duel.direction=="incoming" and "incoming" or "unknown"
            a.meGuid,a.meName=Identity(duel.player)
            a.peerGuid,a.peerName=Identity(duel.opponent)
            RememberVisiblePets(a)
            if not a.started then Finish("Clock unavailable");return end
            Schedule(180,function()Finish("Research duel timed out")end)
        elseif a.cycle and s.active and s.active.id~=a.cycle then Finish("Another duel started")
        elseif a.cycle and not a.outcome and s.state=="idle" and s.last and s.last.id==a.cycle then
            local result=s.last
            if not result.finishObserved or not result.outcomeObserved or result.conflict or result.reason=="world_transition"
                or result.kind=="death_duel" or result.duelMode=="tournament" or result.tournamentSession
                or result.duelMode=="showdown" or result.showdownSession then
                Finish("Duel result incomplete");return
            end
            local outcome=Plain(result.outcome,"string")
            if outcome~="won" and outcome~="lost" and outcome~="fled" and outcome~="they_fled" then Finish("Outcome not supported");return end
            a.outcome=outcome
            local now=Clock();a.finishedAt=now;a.elapsed=now and Number(now-a.started,86400) or nil
            a.recoveryUntil=now and now+RECOVERY or nil
            ReadyToRead()
        end
    end
    local function Event(_,event)
        local a=active;if not a then return end
        if event=="DAMAGE_METER_RESET" then Finish("Meter reset during research")
        elseif event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGOUT" then Finish("World transition")
        elseif event=="GROUP_ROSTER_UPDATE" and not OpenWorld() then Finish("Group state changed")
        elseif event=="PLAYER_REGEN_DISABLED" then
            if not a.cycle or a.outcome then Finish("New combat outside tracked duel")
            else a.starts=a.starts+1;if a.starts==1 then a.combatStarted=Clock() end end
        elseif event=="PLAYER_REGEN_ENABLED" then
            if a.cycle then a.ends=a.ends+1;if a.ends==1 then a.combatEnded=Clock() end end
            if a.outcome then ReadyToRead(true) end
        end
    end
    function R.IsActive()return active~=nil end
    function R.IsCollecting(cycle)return active~=nil and active.automatic==true and active.cycle==cycle end
    -- A single presentation watchdog covers combat recovery and all reads.
    function R.GetPresentationWaitLimit()return RECOVERY+WAIT*ATTEMPTS+1 end
    function R.GetAutomaticStatus()return automaticStatus end
    function R.Stop()if active then Finish("Stopped by player")end end
    function R.GetReport()
        if active then return "S24 meter research active. Complete the real duel and leave combat." end
        return last
    end
    function R.GetDiagnosticResources()
        return {subscriptions=active and active.remove and 1 or 0,timers=timer and 1 or 0}
    end
    local function Start(done,snapshot)
        if active then return false,"Research already active." end
        local kind=client()
        if kind~="retail" and kind~="forever" then return false,"Client unsupported." end
        if not ClearCombat() or not OpenWorld() then return false,"Start outside combat, ungrouped and outside instances." end
        if snapshot and not AutomaticShape() then return false,"Meter API or enums unavailable." end
        if not Meter() then return false,"Blizzard's damage meter is unavailable or disabled." end
        if not api.C_Timer or type(api.C_Timer.NewTimer)~="function" then return false,"Timed cleanup unavailable." end
        local s=snapshot or detector.GetSnapshot()
        if not s or s.scope~="LOCAL" or (not snapshot and s.state~="idle") then return false,"Start before challenging someone." end
        last=nil;active={client=kind,starts=0,ends=0,attempts={},done=done,automatic=snapshot~=nil}
        local ok=pcall(function()
            if not frame then
                frame=api.CreateFrame("Frame")
                frame:SetScript("OnEvent",function(...)local good=pcall(Event,...);if not good then Finish("Event read failed safely")end end)
            end
            for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","DAMAGE_METER_RESET","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","GROUP_ROSTER_UPDATE"})do frame:RegisterEvent(e) end
            if not snapshot then active.remove=detector.Subscribe(function(v)local good=pcall(Observe,v);if not good then Finish("Detector read failed safely")end end) end
        end)
        if not ok then Finish("Probe setup unavailable");return false,"Research event setup unavailable." end
        if not Schedule(180,function()Finish("No duel started within research window")end) then return false,"Timer unavailable." end
        if snapshot then Observe(snapshot) end
        return true,"Research armed for one normal duel. Do not reset the damage meter or enter other combat."
    end
    function R.Arm(done)return Start(done,nil)end
    -- Temporary ordinary beta estimates on the observed 12.1.7 API
    -- family. Same-patch hotfix builds still require the live read gates;
    -- a changed version/interface requires a new compatibility review.
    -- The explicit diagnostic command still takes precedence.
    function R.EnableAutomatic(done)
        if automaticRemove then return true end
        if client()~="retail" or type(done)~="function" then automaticStatus="Unsupported client or callback";return false end
        local ok,version,build,_,interface=pcall(api.GetBuildInfo)
        local buildText=ok and Plain(build,"string")
        local buildNumber=buildText and buildText:match("^%d+$") and tonumber(buildText)
        if not ok or Plain(version,"string")~="12.1.7" or Plain(interface,"number")~=120107
            or not buildNumber or buildNumber<71423 or buildNumber>2147483647 then
            automaticStatus="Unsupported game version or interface";return false
        end
        automaticStatus=AutomaticShape() and "Ready for next eligible duel" or "Waiting for compatible meter APIs"
        automaticRemove=detector.Subscribe(function(v)
            local good=pcall(function()
                if active then if active.automatic then Observe(v) end;return end
                if not v or v.scope~="LOCAL" or v.state~="accepted" or not v.active or v.active.id==lastAutomatic then return end
                lastAutomatic=v.active.id
                automaticStatus="Starting automatic meter capture"
                local started,why=Start(done,v)
                if not started then automaticStatus="Capture skipped: "..(why or "unavailable") end
            end)
            if not good then
                if active and active.automatic then Finish("Detector read failed safely")
                else automaticStatus="Automatic detector callback failed" end
            end
        end)
        return true
    end
    return R
end
ns.DuelMeterResearch=Build(_G,ns.DuelDetection,ns.Client.Kind)
ns.DuelMeterResearch.NewProbe=Build
