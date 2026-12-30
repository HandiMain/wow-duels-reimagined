local _,ns=...
-- Explicit post-combat spell-event exchange. Never gameplay authority.
local D={};ns.DualReview=D
local TAG,TTL,MAX_ROWS,MAX_PACKET='J2',180,256,237
local events={'success','start','stop','interrupted','channel_start','channel_stop','empower_start','empower_stop'}
local codes={};for i,v in ipairs(events) do codes[v]=i end
local opposites={won='lost',lost='won',fled='they_fled',they_fled='fled'}
local function Int(v,min,max)return type(v)=='number' and v==v and v>=min and v<=max and v%1==0 end
local function Guid(v)return type(v)=='string' and #v<=64 and v:match('^Player%-%w[%w%-]*$')~=nil end
local function Code(v)return type(v)=='string' and #v<=22 and v:match('^%d+%-%d+$')~=nil end
local function Copy(v)if type(v)~='table' then return v end;local o={};for k,x in pairs(v)do o[k]=Copy(x)end;return o end
local function Number(v,min,max)if type(v)~='string' or not v:match('^%d+$') or #v>12 then return nil end;local n=tonumber(v);return Int(n,min,max) and n or nil end
local function Split(s,sep,cap)
    local out={};local at=1
    while true do
        if #out>=cap then return nil end
        local i=s:find(sep,at,true);out[#out+1]=s:sub(at,i and i-1 or #s)
        if not i then return out end;at=i+1
    end
end
local function Build(api)
    local function Evidence(code) if api.evidence then pcall(api.evidence,code) end end
    local M={};local s;local last='Complete an eligible duel to share its recording.'
    local function CancelTimer(x)
        if not x then return end
        x.stepTicket=nil;x.transfer=nil;x.sending=false
        if x.timer then local t=x.timer;x.timer=nil;pcall(t.Cancel,t)end
    end
    local function Clear(why)
        local x=s;s=nil;CancelTimer(x);last=why or 'Review exchange cleared.'
    end
    local function Current()
        if not s then return nil end
        local now=api.now()
        if type(now)~='number' or now~=now or now<0 or now==math.huge or now>=s.expires then Clear('Review exchange expired.');return nil end
        return s
    end
    local function Excluded(d)
        return d.kind=='death_duel' or d.reason=='death_duel_excluded'
            or d.duelMode=='tournament' or d.tournamentSession
            or d.duelMode=='showdown' or d.showdownSession
    end
    -- StartDuel hooks (including the widget) report outgoing challenges
    -- as unclassified. Only a known outgoing origin with a confirmed
    -- matching end can use that path. An orphan countdown never qualifies.
    local function NativeOutgoing(d)
        return d.kind=='unclassified' and d.direction=='outgoing'
    end
    local function Ready(x)
        if not x or x.armed or not x.record or not api.available() then return false end
        local now=api.now();if type(now)~='number' or now~=now or now<0 or now==math.huge or now>=x.expires then return false end
        local snap=api.snapshot()
        local r=snap and snap.last
        return snap and snap.scope=='LOCAL' and snap.state=='idle' and r and r.id==x.cycle
            and not Excluded(r) and (not x.outgoing or NativeOutgoing(r))
            and r.opponent and r.opponent.guid==x.peer and r.outcome==x.record.outcome
            and r.finishObserved==true and r.resultObserved==true and r.outcomeObserved==true and r.conflict==false
            and api.revision()==x.revision
    end
    function M.CanCommunicate()local ok,v=pcall(function()return Ready(Current())end);return ok and v==true end
    function M.Begin(active)
        Clear('Recording this duel locally.')
        if type(active)~='table' or Excluded(active) then return false end
        local outgoing=NativeOutgoing(active) and api.client()=='retail'
        if active.kind~='standard' and not outgoing then return false end
        local me,peer=active.player,active.opponent
        local epoch,now,client=api.epoch(),api.now(),api.client()
        if not me or not peer or not Guid(me.guid) or not Guid(peer.guid) or me.guid==peer.guid
            or not Int(active.id,1,2147483647) or not Int(active.countdown,1,10)
            or not Int(epoch,1,9999999999) or type(now)~='number' or now~=now or now<0 or now==math.huge
            or (client~='retail' and client~='forever') then return false end
        local route=peer.display
        if client=='retail' and (type(route)~='string' or not route:find('-',1,true)) then
            local target=api.identity('target')
            if target and target.guid==peer.guid then route=target.fullName end
        end
        if type(route)~='string' or #route<1 or #route>160 or route:find('[%c|]')
            or client=='retail' and not route:find('-',1,true) then return false end
        local sender=api.normalize(route)
        if not sender then return false end
        s={code=tostring(epoch)..'-'..tostring(active.id),me=me.guid,peer=peer.guid,target=route,
            sender=sender,client=client,armed=true,outgoing=outgoing,cycle=active.id,epoch=epoch,countdown=active.countdown,expires=now+1810}
        return true
    end
    function M.Finish(record,saved)
        local x=Current()
        if not x or not x.armed then return false end
        x.armed=false
        if not saved or type(record)~='table' or record.scope~='LOCAL' or not opposites[record.outcome]
            or record.client~=x.client then Clear('No completed matching recording; nothing shared.');return false end
        local rev,n=api.revision(),api.now()
        if not Int(rev,1,2147483647) or type(n)~='number' or n~=n or n<0 or n==math.huge then Clear('Review revision unavailable.');return false end
        -- Keep the J2 wire and packet budget compatible. Only the explicit
        -- share action sends this projection. No gear, notes or meter data.
        local send={elapsed=record.elapsed,outcome=record.outcome,restricted=math.min(1000000,record.restricted+(record.unavailable or 0)),
            omitted=math.min(1000000,record.omitted+math.max(0,#record.rows-MAX_ROWS)),rows={}}
        local refs,nextRef={},0
        for i=1,math.min(#record.rows,MAX_ROWS) do
            local j=i
            if #record.rows>MAX_ROWS and i>MAX_ROWS/2 then
                if i==MAX_ROWS/2+1 then refs={} end
                j=#record.rows-MAX_ROWS+i
            end
            local row=record.rows[j]
            local ref=row.ref
            if ref then
                if not refs[ref] then nextRef=nextRef+1;refs[ref]=nextRef end
                ref=refs[ref]
            end
            send.rows[i]={id=row.id,event=row.event,ms=row.ms,ref=ref}
        end
        x.revision=rev;x.record=send;x.expires=n+TTL
        -- Transport can still be unavailable just after the duel; recheck on explicit sharing.
        last='Recording ready. Share it after combat to compare spell events.'
        return true
    end
    function M.CanShare(revision)
        local x=Current()
        return x~=nil and x.revision==revision and Ready(x) and not x.sending and not x.timer
            and (x.attempts or 0)<3 and (not x.lastAttempt or api.now()-x.lastAttempt>=5)
    end
    local function Header(x)
        local r=x.record
        return table.concat({'H',x.code,x.client,x.me,x.peer,x.epoch,x.countdown,r.elapsed,r.outcome,#r.rows,r.restricted,r.omitted},';')
    end
    local function Pack(x)
        local head=Header(x);if #head>MAX_PACKET then return nil end
        local packets={head};local chunk={};local prefix='R;'..x.code..';';local seq=1
        local function Flush()
            if #chunk==0 then return end
            packets[#packets+1]=prefix..seq..';'..table.concat(chunk,'/');seq=seq+1;chunk={}
        end
        for _,r in ipairs(x.record.rows) do
            local row=table.concat({r.ms,r.id,codes[r.event],r.ref or 0},',')
            if #prefix+#tostring(seq)+1+#table.concat(chunk,'/')+#row+1>MAX_PACKET then Flush() end
            chunk[#chunk+1]=row
        end
        Flush();return packets
    end
    function M.Share(revision)
        local x=Current();if not x or x.revision~=revision or not Ready(x) then return false,'No matching completed recording, or communication is unavailable.' end
        if x.timer or x.sending then return false,'Transfer already running.' end
        if (x.attempts or 0)>=3 then return false,'Review transfer attempt limit reached.' end
        local now=api.now();if x.lastAttempt and now-x.lastAttempt<5 then return false,'Wait at least five seconds between explicit transfer attempts.' end
        if type(api.after)~='function' then return false,'Paced transfer unavailable.' end
        local packets=Pack(x);if not packets then return false,'Recording too large.' end
        local i=1;local transfer={};x.transfer=transfer;x.sending=true;x.sent=nil;x.attempts=(x.attempts or 0)+1;x.lastAttempt=now
        last='Submitting bounded post-duel recording.'
        local function Step()
            -- A stale callback must not touch the new session or its timer.
            if s~=x or x.transfer~=transfer or not x.sending then return end
            x.timer=nil
            if Current()~=x then return end
            if not Ready(x) then x.sending=false;last='Transfer stopped: combat, expiry or review changed.';Evidence('review_interrupted');return end
            local ok,accepted=pcall(api.send,packets[i],x.target)
            if not ok or not accepted then x.sending=false;last='Transfer refused; explicitly retry after combat.';Evidence('review_refused');return end
            i=i+1
            if i>#packets then x.sending=false;x.sent=true;last='Packets submitted; receipt not confirmed.';Evidence('review_submitted');return end
            local ticket={};x.stepTicket=ticket
            local ok,t=pcall(api.after,.35,function()
                if s~=x or x.transfer~=transfer or x.stepTicket~=ticket then return end
                x.stepTicket=nil;Step()
            end)
            if s==x and x.transfer==transfer and x.stepTicket==ticket then
                if ok and t then x.timer=t
                else x.stepTicket=nil;x.sending=false;last='Transfer stopped: pacing unavailable.' end
            end
        end
        Step();return x.sending or i>#packets,last
    end
    function M.Receive(body,sender)
        local x=Current()
        if not Ready(x) or type(body)~='string' or #body>MAX_PACKET or api.normalize(sender)~=x.sender then return false end
        local fields=Split(body,';',12)
        if not fields or not Code(fields[2]) then return false end
        if fields[1]=='H' then
            if #fields~=12 or fields[3]~=x.client or fields[4]~=x.peer or fields[5]~=x.me then return false end
            local epoch=Number(fields[6],1,9999999999);local cd=Number(fields[7],1,10);local elapsed=Number(fields[8],0,1800000)
            local count=Number(fields[10],0,MAX_ROWS);local restricted=Number(fields[11],0,1000000);local omitted=Number(fields[12],0,1000000)
            if not epoch or not cd or not elapsed or not count or not restricted or not omitted or fields[9]~=opposites[x.record.outcome] then return false end
            if fields[2]:match('^(%d+)%-')~=tostring(epoch) then return false end
            if math.abs(epoch+cd-x.epoch-x.countdown)>2 or math.abs(elapsed-cd*1000-x.record.elapsed+x.countdown*1000)>3000 then return false end
            if x.received then return false end
            if x.incoming and x.incoming.header~=body then x.incoming=nil;last='Conflicting header rejected.';Evidence('review_conflict');return false end
            x.incoming={header=body,code=fields[2],count=count,seq=1,rows={},countdown=cd,epoch=epoch,elapsed=elapsed,restricted=restricted,omitted=omitted}
            if count==0 then x.received=x.incoming;x.incoming=nil;last='Peer reported no readable events.';Evidence('review_received') end
            return true
        end
        local a=x.incoming
        if fields[1]~='R' or #fields~=4 or not a or fields[2]~=a.code or x.received then return false end
        local seq=Number(fields[3],1,MAX_ROWS);if seq~=a.seq then return false end
        local rows=Split(fields[4],'/',MAX_ROWS);if not rows or #rows+#a.rows>a.count then x.incoming=nil;return false end
        local parsed={};local lastMS=#a.rows>0 and a.rows[#a.rows].ms or -1
        for _,str in ipairs(rows) do
            local f=Split(str,',',4)
            if not f or #f~=4 then x.incoming=nil;return false end
            local ms=Number(f[1],0,a.elapsed);local id=Number(f[2],1,2147483647);local e=Number(f[3],1,#events);local ref=Number(f[4],0,MAX_ROWS)
            if not ms or not id or not e or not ref or ms<lastMS then x.incoming=nil;return false end
            lastMS=ms;parsed[#parsed+1]={ms=ms,id=id,event=events[e],ref=ref>0 and ref or nil}
        end
        for _,r in ipairs(parsed) do a.rows[#a.rows+1]=r end;a.seq=a.seq+1
        if #a.rows==a.count then x.received=a;x.incoming=nil;last='Opponent-shared recording received (peer reported; not independently verified).';Evidence('review_received') end
        return true
    end
    function M.Pair(revision)
        local x=Current()
        if not Ready(x) or x.revision~=revision or not x.received then return nil end
        local a=x.received
        return {localCountdown=x.countdown,peerCountdown=a.countdown,localElapsed=x.record.elapsed,peerElapsed=a.elapsed,rows=Copy(a.rows),restricted=a.restricted,omitted=a.omitted}
    end
    function M.Status(translate,revision)
        local x=Current();translate=translate or function(v)return v end
        if not revision then return translate(last) end
        if not x or x.armed or x.revision~=revision then return translate('Sharing unavailable'),false end
        local state=x.sending and 'Sharing your recording…' or x.sent and 'Recording sent.'
            or x.lastAttempt and 'Sharing stopped.' or 'Ready'
        local message=translate(state)
        if x.received then message=message..' • '..translate("Opponent's recording received.") end
        -- Only an open Dual Review needs to notice completion, retry or
        -- expiry. This reads the local clock, never the network or archive.
        return message,true,not x.sending and (x.attempts or 0)<3 and (not x.lastAttempt or api.now()-x.lastAttempt>=5)
    end
    function M.GetDiagnosticResources()
        return {sessions=s and 1 or 0,timers=s and s.timer and 1 or 0,
            sending=s and s.sending==true or false,
            incoming=s and s.incoming and 1 or 0,receipts=s and s.received and 1 or 0}
    end
    function M.Stop()Clear('Review exchange cleared.')end
    function M.Combat()if s and not s.armed then Clear('Review exchange cleared on entering combat.')end end
    return M
end
D.NewSandbox=Build
-- Keep the isolated test owner, but do not register transport or events.
if ns.Client.CombatReviewEnabled==false then
    local function Disabled()return false end
    D.CanCommunicate=Disabled;D.BeginAutomatic=Disabled;D.FinishAutomatic=Disabled
    D.CanShare=Disabled;D.Share=Disabled
    function D.GetPair()return nil end
    function D.Status(translate)return (translate or function(v)return v end)("Disabled")end
    function D.GetDiagnosticResources()return {sessions=0,timers=0,sending=false,incoming=0,receipts=0}end
    return
end
local function Read(fn,...)
    if type(fn)~='function' then return nil end
    local ok,v=pcall(fn,...);if not ok then return nil end
    if type(issecretvalue)=='function' then local good,secret=pcall(issecretvalue,v);if not good or secret then return nil end end
    if type(canaccessvalue)=='function' then local good,allowed=pcall(canaccessvalue,v);if not good or not allowed then return nil end end
    return v
end
local function Available()
    return Read(InCombatLockdown)==false and Read(IsInInstance)==false and ns.Client.IsSupported()
        and not (ns.CompetitivePreview and ns.CompetitivePreview.IsActive()) and ns.Communication.IsAvailable()==true
end
-- The recorder already validated the saved record. During packet pacing
-- compare only its revision instead of copying the entire fight per packet.
local function Revision()return ns.Settings.GetAcademyReviewIDs(false)[1] end
local live=Build({evidence=function(code) if ns.Diagnostics and ns.Diagnostics.ObserveTrace then pcall(ns.Diagnostics.ObserveTrace,"peer",code) end end,now=function()return Read(GetTime)end,epoch=function()return Read(GetServerTime)end,
    client=ns.Client.Kind,identity=ns.Group.ReadPlayerIdentity,normalize=ns.OpponentDiscovery.NormalizeSender,
    available=Available,snapshot=ns.DuelDetection.GetSnapshot,revision=Revision,
    send=function(body,target)return ns.Communication.Send(TAG,body,'WHISPER',target)end,
    after=function(delay,fn)if C_Timer and type(C_Timer.NewTimer)=='function' then return C_Timer.NewTimer(delay,fn)end end})
D.CanCommunicate=live.CanCommunicate;D.GetPair=live.Pair;D.Status=live.Status
D.GetDiagnosticResources=live.GetDiagnosticResources
D.BeginAutomatic=live.Begin;D.FinishAutomatic=live.Finish;D.CanShare=live.CanShare;D.Share=live.Share
ns.Communication.Subscribe(TAG,function(body,channel,sender)if channel=='WHISPER' then live.Receive(body,sender)end end)
local f=CreateFrame('Frame');f:RegisterEvent('PLAYER_ENTERING_WORLD');f:RegisterEvent('PLAYER_REGEN_DISABLED')
f:SetScript('OnEvent',function(_,event)if event=='PLAYER_ENTERING_WORLD' then live.Stop() else live.Combat() end end)
