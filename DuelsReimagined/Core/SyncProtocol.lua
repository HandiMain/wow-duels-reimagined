local _,ns=...
-- Simulated wire codec and request lifecycle. Never calls Communication.Send.
local P={}
ns.SyncProtocol=P
local CHUNK,MAX_PARTS,MAX_BODY,TTL,GAP=160,128,237,120,0.5
local MAX_PAGE=ns.LeaderboardSync.GetPageLimit()
local function Client(v) return v=='forever' or v=='retail' end
local function Guid(v) return type(v)=='string' and #v<=64 and v:match('^Player%-%w[%w%-]*$')~=nil end
local function Token(v) return type(v)=='string' and #v<=32 and v:match('^[%w%-]+$')~=nil end
local function Integer(v,max)
    local n=tonumber(v);if n and n>=1 and n<=max and n==math.floor(n) and tostring(n)==v then return n end
end
local function Time(v) return type(v)=='number' and v>=0 and v<math.huge end
local function Safe(v) return type(v)=='string' and #v<=MAX_BODY and not v:find('%c') end
local function Split(s,sep)
    local out={};local pos=1
    while true do local i=s:find(sep,pos,true);if not i then out[#out+1]=s:sub(pos);return out end
        out[#out+1]=s:sub(pos,i-1);pos=i+1 end
end
local function Record(a,b,client,scope)
    local decode=scope=="PEER" and ns.ResultConfirmation.DecodePeerStatements or ns.ResultConfirmation.DecodeStatementsSimulated
    return decode(client,a,b)
end
local function Scope(node) return node.GetScope and node.GetScope() or "SIMULATED" end
local function Encode(page)
    local rows={}
    for _,e in ipairs(page.entries) do
        local fields={};for _,r in ipairs(e.records) do fields[#fields+1]=r.statement1;fields[#fields+1]=r.statement2 end
        local clocks={};for _,c in ipairs(e.clocks or {}) do clocks[#clocks+1]=c[1]..','..c[2] end
        rows[#rows+1]=table.concat(fields,';')..'~'..table.concat(clocks,';')
    end
    return #rows==0 and '-' or table.concat(rows,'/')
end
local function EncodeDelta(page)
    if page.scope~="PEER" or not page.population then return Encode(page) end
    local rows={}
    for i,e in ipairs(page.entries) do rows[i]=e.id.."~"..ns.ResultConfirmation.PackPeer(e.records) end
    return "!"..table.concat(rows,"/")
end
local function Decode(body,client,token,page,total,scope,population,delta)
    local p={version=1,scope=scope,client=client,rule='elo-trial-2',token=token,index=page,total=total,entries={},population=population}
    if delta and scope=="PEER" and population and body:sub(1,1)=="!" then
        local rows=Split(body:sub(2),"/")
        if #rows>16 then return nil end
        for i,row in ipairs(rows) do
            local id,value=row:match("^([^~]+)~([^~]+)$")
            local records=ns.ResultConfirmation.UnpackPeer(client,id,value)
            if not records then return nil end
            p.entries[i]={id=id,records=records,clocks=ns.LeaderboardSync.PeerClocks(records)}
        end
        return p
    end
    if body=='-' then return p end
    local rows=Split(body,'/');if #rows>16 then return nil end
    for _,row in ipairs(rows) do
        local f=Split(row,'~');if #f~=2 then return nil end
        local s=Split(f[1],';');if #s~=2 and #s~=4 then return nil end
        local records={};for i=1,#s,2 do local r=Record(s[i],s[i+1],client,scope);if not r then return nil end;records[#records+1]=r end
        local clocks
        if f[2]~='' then
            clocks={};local cs=Split(f[2],';');if #cs>2 then return nil end
            for _,v in ipairs(cs) do local a,b=v:match('^(%d+),(%d+)$');a=Integer(a,4102444800);b=Integer(b,4102444800)
                if not a or not b then return nil end;clocks[#clocks+1]={a,b} end
        end
        p.entries[#p.entries+1]={id=records[1].id,records=records,clocks=clocks}
    end
    if Encode(p)~=body then return nil end
    return p -- existing merge owner validates entire page before mutation
end
-- Revision 2 binds the request and the assembled response to the same
-- immutable fixture calendar and advertised build. No extra live transport.
local function Context(client,node)
    local epoch=node.GetSeasonEpoch()
    if epoch==nil then return '1','' end
    local descriptor
    if Scope(node)=="PEER" then
        descriptor=ns.CompetitiveIntegrity.ScopedSeasonDescriptor(client,epoch,node.GetPopulation and node.GetPopulation())
    else descriptor=ns.CompetitiveIntegrity.SeasonDescriptor(client,epoch) end
    if descriptor then
        return '2','|'..descriptor..(Scope(node)=="PEER" and '|P' or '')
    end
end
-- The same request/fragment lifecycle carries summary and group pages.
-- Summary has exactly one logical page, independent of its packet count.
local function EncodeSummary(summary)
    local rows={}
    for _,g in ipairs(summary.groups) do rows[#rows+1]=table.concat({g.count,g.a,g.b},',') end
    return table.concat(rows,';')
end
local function DecodeSummary(payload,context,scope)
    local rows=Split(payload,';')
    if #rows~=ns.LeaderboardSync.GetGroupCount() then return nil end
    local summary={version=1,scope=scope,context=context:sub(2),groups={}}
    for i,row in ipairs(rows) do
        local c,a,b=row:match('^(%d+),(%d+),(%d+)$')
        c,a,b=tonumber(c),tonumber(a),tonumber(b)
        if not c or not a or not b then return nil end
        summary.groups[i]={count=c,a=a,b=b}
    end
    if EncodeSummary(summary)~=payload then return nil end
    return summary -- PlanDelta checks bounds and canonical shape.
end
local function DecodeSpec(spec)
    local g,c,a,b=spec:match('^(%d+),(%d+),(%d+),(%d+)$')
    g,c,a,b=tonumber(g),tonumber(c),tonumber(a),tonumber(b)
    local expected={count=c,a=a,b=b}
    if ns.LeaderboardSync.DeltaGroupSpec(g,expected)~=spec then return nil end
    return g,expected
end
local function ParseRequest(body,client,rev,context)
    if not Safe(body) then return nil end
    if rev=='2' then
        if body:sub(-#context)~=context then return nil end
        body=body:sub(1,#body-#context)
    end
    local k,t,p,suffix=body:match('^Q|'..rev..'|(%a+)|([%w%-]+)|(%d+)(.*)$')
    if k~=client or not Token(t) then return nil end
    p=Integer(p,MAX_PAGE);if not p then return nil end
    if suffix=='' then return t,p,'page' end
    if rev~='2' then return nil end
    if suffix=='|S' and p==1 then return t,p,'summary' end
    if suffix=='|A' and p==1 then return t,p,'audit_start' end
    local session,generation=suffix:match('^|A|([%w%-]+)|(%d+)$')
    generation=Integer(generation,2147483647)
    if Token(session) and generation then return t,p,'audit',session,generation end
    local spec=suffix:match('^|D|(.+)$')
    if spec then
        local group,expected=DecodeSpec(spec)
        if group then return t,p,'delta',group,expected,spec end
    end
end
local function Frames(node,client,body,rev,context,audit,sender,now)
    local token,index,mode,group,expected,spec=ParseRequest(body,client,rev,context)
    if not token then return nil,'request' end
    local data,total,nextAudit
    if mode=='audit_start' or mode=='audit' then
        local generation=node.GetEvidenceRevision()
        if not Integer(tostring(generation),2147483647) then return nil,'capacity' end
        local session=token
        if mode=='audit' then
            session=group
            if not audit or audit.peer~=sender or audit.session~=session or audit.generation~=expected
                or generation~=expected or now>=audit.deadline then return nil,'stale_audit' end
        end
        local page,why=node.ExportPage(token,index)
        if not page then return nil,why end
        if mode=='audit' and page.total~=audit.total then return nil,'stale_audit' end
        total=page.total
        data=context..'|A|'..session..'|'..generation..'|'..Encode(page)
        nextAudit={peer=sender,session=session,generation=generation,total=total,deadline=now+TTL+60}
    elseif mode=='summary' then
        local summary=node.DeltaSummary();if not summary then return nil,'summary' end
        data=context..'|S|'..EncodeSummary(summary);total=1
    else
        local page,why
        if mode=='delta' then page,why=node.ExportDeltaPage(token,group,expected,index)
        else page,why=node.ExportPage(token,index) end
        if not page then return nil,why or 'page' end
        total=page.total;data=mode=="delta" and EncodeDelta(page) or Encode(page)
        if rev=='2' then
            data=context..'|'..(mode=='delta' and ('D|'..spec..'|') or '')..data
        end
    end
    local count=math.ceil(#data/CHUNK)
    if count>MAX_PARTS then return nil,'capacity' end
    local out={};for i=1,count do
        local msg=table.concat({'R',rev,client,token,index,total,i,count,data:sub((i-1)*CHUNK+1,i*CHUNK)},'|')
        if not Safe(msg) then return nil,'capacity' end;out[i]=msg
    end
    return out,nil,nextAudit
end
-- One outstanding request per fixture; prefix must be unique per simulated run.
function P.NewRequester(client,node,prefix)
    if not Client(client) or not Token(prefix) or #prefix>20 then return nil end
    local rev,context=Context(client,node);if not rev then return nil end
    local D,seq,pending={},0,nil
    local scope=Scope(node)
    function D.Status(now)
        if pending and Time(now) and now>=pending.deadline then pending=nil;return 'expired' end
        return pending and 'waiting' or 'idle'
    end
    function D.Cancel() pending=nil end
    local function Begin(peer,page,now,mode,group,expected,spec,auditTotal)
        if not Time(now) or not Guid(peer) or type(page)~='number' or not Integer(tostring(page),MAX_PAGE) then return nil,'invalid' end
        if D.Status(now)=='waiting' then return nil,'busy' end
        if seq>=2147483647 then return nil,'capacity' end
        seq=seq+1;local token=prefix..'-'..seq
        local suffix=mode=='summary' and '|S' or mode=='delta' and ('|D|'..spec)
            or mode=='audit_start' and '|A' or mode=='audit' and ('|A|'..spec) or ''
        local body='Q|'..rev..'|'..client..'|'..token..'|'..page..suffix..context
        if not Safe(body) then return nil,'capacity' end
        pending={peer=peer,page=page,token=token,deadline=now+TTL,last=now,parts={},received=0,
            mode=mode,group=group,expected=expected,spec=spec,auditTotal=auditTotal,
            stale=mode=='delta' and 'N'..body:sub(2) or nil}
        return body
    end
    function D.Begin(peer,page,now) return Begin(peer,page,now,'page') end
    function D.BeginSummary(peer,now)
        if rev~='2' then return nil,'season_context_required' end
        return Begin(peer,1,now,'summary')
    end
    function D.BeginDelta(peer,group,expected,page,now)
        if rev~='2' then return nil,'season_context_required' end
        local spec=ns.LeaderboardSync.DeltaGroupSpec(group,expected)
        if not spec then return nil,'invalid_group' end
        local g,info=DecodeSpec(spec)
        if type(page)~='number' or page>math.ceil(info.count/16) then return nil,'page' end
        return Begin(peer,page,now,'delta',g,info,spec)
    end
    function D.BeginAudit(peer,now)
        if rev~='2' then return nil,'season_context_required' end
        return Begin(peer,1,now,'audit_start')
    end
    function D.BeginAuditPage(peer,audit,page,now)
        if rev~='2' or type(audit)~='table' or audit.scope~=scope or audit.peer~=peer
            or audit.context~=context or not Token(audit.session) or type(audit.generation)~='number'
            or not Integer(tostring(audit.generation),2147483647) or type(audit.total)~='number'
            or not Integer(tostring(audit.total),MAX_PAGE) or type(page)~='number' or page>audit.total then
            return nil,'invalid_audit'
        end
        return Begin(peer,page,now,'audit',audit.session,audit.generation,
            audit.session..'|'..audit.generation,audit.total)
    end
    function D.Receive(body,sender,now)
        if not Time(now) or D.Status(now)~='waiting' then return false,'no_request' end
        local q=pending
        if now<q.last or sender~=q.peer or not Safe(body) then return false,'sender_or_packet' end
        -- A peer may have merged our records since its summary was sent.
        -- An exact refusal carries no evidence and cannot complete a page.
        if q.stale==body and q.received==0 then
            pending=nil
            return true,'delta_changed'
        end
        local k,t,p,total,i,n,data=body:match('^R|'..rev..'|(%a+)|([%w%-]+)|(%d+)|(%d+)|(%d+)|(%d+)|(.+)$')
        p=Integer(p,MAX_PAGE);total=Integer(total,MAX_PAGE);i=Integer(i,MAX_PARTS);n=Integer(n,MAX_PARTS)
        if k~=client or t~=q.token or p~=q.page or not total or p>total or not i or not n or i>n
            or #data>CHUNK or (i<n and #data~=CHUNK) then return false,'packet' end
        if q.count and (q.count~=n or q.total~=total) then pending=nil;return false,'conflict' end
        q.count=n;q.total=total;q.last=now
        if q.parts[i] then
            if q.parts[i]~=data then pending=nil;return false,'conflict' end
            return true,'duplicate'
        end
        q.parts[i]=data;q.received=q.received+1
        if q.received<n then return true,'partial' end
        pending=nil
        local payload=table.concat(q.parts)
        if rev=='2' then
            local header=context..'|'
            if payload:sub(1,#header)~=header then return false,'season_context' end
            payload=payload:sub(#header+1)
        end
        if q.mode=='summary' then
            if total~=1 or payload:sub(1,2)~='S|' then return false,'summary_context' end
            local summary=DecodeSummary(payload:sub(3),context,scope)
            if not summary then return false,'summary_decode' end
            local plan,why=node.PlanDelta(summary)
            if not plan then return false,why end
            return true,'summary_complete',plan
        end
        local auditResult
        if q.mode=='audit_start' or q.mode=='audit' then
            local session,generation,rest=payload:match('^A|([%w%-]+)|(%d+)|(.+)$')
            generation=Integer(generation,2147483647)
            if not generation or not Token(session) then return false,'audit_context' end
            if q.mode=='audit_start' then
                if session~=q.token then return false,'audit_context' end
            elseif session~=q.group or generation~=q.expected or total~=q.auditTotal then
                return false,'audit_context'
            end
            auditResult={scope=scope,peer=q.peer,context=context,session=session,
                generation=generation,total=total,index=q.page}
            payload=rest
        end
        if q.mode=='delta' then
            local header='D|'..q.spec..'|'
            if payload:sub(1,#header)~=header then return false,'delta_context' end
            payload=payload:sub(#header+1)
        end
        local page=Decode(payload,client,q.token,q.page,total,scope,node.GetPopulation and node.GetPopulation(),q.mode=="delta")
        if not page then return false,'decode' end
        if q.mode=='delta' and not ns.LeaderboardSync.ValidateDeltaPage(q.group,q.expected,page) then
            return false,'delta_page'
        end
        local ok,why=node.Receive(page,sender,q.peer,q.token)
        if not ok then return false,why end
        if auditResult then return true,'audit_page_complete',auditResult end
        return true,'page_complete',total -- NOT global completeness
    end
    return D
end
-- One bounded frozen response; caller injects recognized peer identity and time.
-- Pull-based pacing only, no background timers, no game API.
function P.NewResponder(client,node,background)
    if not Client(client) then return nil end
    local rev,context=Context(client,node);if not rev then return nil end
    local D,stream,lastStart,audit={},nil,nil,nil
    function D.Cancel() stream=nil;audit=nil end
    function D.Begin(body,sender,expected,now,notifyStale)
        if not Time(now) or not Guid(sender) or sender~=expected then return false,'sender' end
        if stream and now>=stream.deadline then stream=nil end
        if stream or (lastStart and now-lastStart<2) then return false,'busy' end
        if background then
            local _,_,mode=ParseRequest(body,client,rev,context)
            if mode=="summary" and not node.PrepareDelta(64) then
                stream={summary=body,next=1,at=now,deadline=now+TTL,peer=sender}
                lastStart=now
                return true
            end
        end
        local frames,why,nextAudit=Frames(node,client,body,rev,context,audit,sender,now)
        if not frames and why=='stale_group' and notifyStale and Scope(node)=='PEER' then
            -- Only echo a validated request to its owner at normal response pacing.
            frames={'N'..body:sub(2)}
        end
        if not frames then return false,why end
        audit=nextAudit
        stream={frames=frames,next=1,at=now,deadline=now+TTL,peer=sender};lastStart=now;return true
    end
    function D.Next(now)
        if not stream or not Time(now) then return nil,'idle' end
        if now>=stream.deadline then stream=nil;return nil,'expired' end
        if now<stream.at then return nil,'paced' end
        if stream.summary then
            if not node.PrepareDelta(64) then return nil,"paced" end
            stream.frames=Frames(node,client,stream.summary,rev,context,nil,stream.peer,now)
            if not stream.frames then stream=nil;return nil,"invalid_summary" end
            stream.summary=nil;audit=nil
        end
        local s=stream;local body=s.frames[s.next];s.next=s.next+1;s.at=now+GAP
        if s.next>#s.frames then stream=nil end
        return body,s.peer
    end
    return D
end
-- One explicit, caller-driven catch-up session. No send API, timer or
-- automatic peer selection. Retain valid merged pages on retry/cancel.
-- A hint, never a receipt. Recompare all groups on each session and
-- resume only an acknowledged page of the identical advertised group.
local function Cursor(book,key)
    for i,item in ipairs(book) do
        if item.key==key then table.remove(book,i);table.insert(book,1,item);return item end
    end
    local item={key=key,group=1}
    table.insert(book,1,item);book[9]=nil
    return item
end
local function NewCatchup(client,node,prefix,peer,mode,book)
    if not Guid(peer) or (mode~='delta' and mode~='audit') or not node.GetSeasonEpoch() then return nil end
    local q=P.NewRequester(client,node,prefix);if not q then return nil end
    local D={}
    local state='working'
    local task=mode=='delta' and 'summary' or 'audit_start'
    local requests,restarts,rounds,pages=0,0,0,0
    local plan,groupIndex,pageIndex,audit
    local cursor
    if book and mode=="delta" and node.GetPopulation and node.GetPopulation() then
        cursor=Cursor(book,table.concat({client,node.GetPopulation(),node.GetSeasonEpoch(),peer},"|"))
    end
    local comparedRevision
    local last,due=0,0
    local function Restart(now)
        q.Cancel();restarts=restarts+1
        if restarts>2 then state='retry_exhausted';return end
        task=mode=='delta' and 'summary' or 'audit_start'
        plan,groupIndex,pageIndex,audit=nil,nil,nil,nil
        due=now+2
    end
    function D.GetStatus()
        return {scope=Scope(node),state=state,mode=mode,requests=requests,restarts=restarts,
            rounds=rounds,pages=pages,completeness='unknown',rankEligible=false,
            client=client,domain='ranked',context=(node.GetPopulation and node.GetPopulation() and node.GetPopulation()..':' or '')..tostring(node.GetSeasonEpoch()),peer=peer,
            comparedRevision=comparedRevision}
    end
    function D.Cancel() q.Cancel();state='cancelled';plan=nil;audit=nil end
    function D.Poll(now)
        if not Time(now) or now<last then return nil,'clock' end
        last=now
        if state~='working' then return nil,state end
        local status=q.Status(now)
        if status=='waiting' then return nil,'waiting' end
        if status=='expired' then Restart(now);return nil,state=='working' and 'backoff' or state end
        if now<due then return nil,'backoff' end
        if requests>=2048 then state='request_limit';return nil,state end
        local body,why
        if task=='summary' then
            local ready=node.PrepareDelta(32)
            if not ready then return nil,'preparing' end
            body,why=q.BeginSummary(peer,now)
        elseif task=='delta' then
            local g=plan.pulls[groupIndex]
            body,why=q.BeginDelta(peer,g.group,g.expected,pageIndex,now)
        elseif task=='audit_start' then body,why=q.BeginAudit(peer,now)
        else body,why=q.BeginAuditPage(peer,audit,pageIndex,now) end
        if not body then state='request_rejected';return nil,why end
        requests=requests+1
        return body,'request'
    end
    function D.Receive(body,sender,now)
        if state~='working' or not Time(now) or now<last then return false,'inactive_or_clock' end
        last=now
        -- Check expiry before delegation so a late fragment cannot lose the
        -- timeout signal and bypass the session retry budget.
        if q.Status(now)=='expired' then Restart(now);return false,'expired' end
        local ok,why,value=q.Receive(body,sender,now)
        if not ok then
            if q.Status(now)=='idle' and (why~='no_request') then Restart(now) end
            return false,why
        end
        if why=='summary_complete' then
            if value.different==0 then state='summary_agrees';comparedRevision=node.GetEvidenceRevision()
            elseif #value.pulls==0 or rounds>=3 then state='differences_remaining';comparedRevision=node.GetEvidenceRevision()
            else
                rounds=rounds+1;plan=value;groupIndex=1;pageIndex=1;task='delta'
                if cursor then
                    local n=ns.LeaderboardSync.GetGroupCount()
                    table.sort(plan.pulls,function(a,b)
                        return (a.group-cursor.group)%n<(b.group-cursor.group)%n
                    end)
                    local g=plan.pulls[1]
                    if cursor.spec==ns.LeaderboardSync.DeltaGroupSpec(g.group,g.expected)
                        and cursor.page<=g.pages then pageIndex=cursor.page end
                end
            end
            due=now+2
        elseif why=='page_complete' or why=='delta_changed' then
            if why=='delta_changed' then
                -- Skip the obsolete group until the mandatory fresh comparison.
                pageIndex=plan.pulls[groupIndex].pages+1
            else pages=pages+1;pageIndex=pageIndex+1 end
            if pageIndex>plan.pulls[groupIndex].pages then
                groupIndex=groupIndex+1;pageIndex=1
            end
            if cursor then
                local g=plan.pulls[groupIndex]
                cursor.group=g and g.group or 1
                cursor.spec=g and ns.LeaderboardSync.DeltaGroupSpec(g.group,g.expected)
                cursor.page=pageIndex
            end
            if groupIndex>#plan.pulls then task='summary';plan=nil end
            due=now+2
        elseif why=='audit_page_complete' then
            pages=pages+1;audit=value;pageIndex=value.index+1
            if pageIndex>value.total then state='audit_received';audit=nil
            else task='audit' end
            due=now+2
        end
        return true,why
    end
    return D
end
function P.GetSnapshot() return {scope='LOCAL',state='disabled',rankEligible=false,version=1} end
function P.GetDiagnosticResources() return {pending=0,subscriptions=0,timers=0} end
function P.NewCatchupSimulated(client,node,prefix,peer,mode)
    if Scope(node)~="SIMULATED" then return nil end
    return NewCatchup(client,node,prefix,peer,mode)
end
local resumes=setmetatable({},{__mode="k"})
function P.NewCatchupPeer(client,node,prefix,peer,mode,book)
    if Scope(node)~="PEER" then return nil end
    if not book then resumes[node]=resumes[node] or {};book=resumes[node] end
    return NewCatchup(client,node,prefix,peer,mode,book)
end
