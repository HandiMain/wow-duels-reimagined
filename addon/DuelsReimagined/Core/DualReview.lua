local _,ns=...
-- Private, one-duel, post-combat exchange. Never a source of gameplay state.
local D={};ns.DualReview=D
local TAG,TTL,MAX_ROWS,MAX_PACKET='J1',180,256,237
local events={'success','start','stop','interrupted','channel_start','channel_stop','empower_start','empower_stop'}
local codes={};for i,v in ipairs(events) do codes[v]=i end
local opposites={won='lost',lost='won',fled='they_fled',they_fled='fled'}
local function Int(v,min,max)return type(v)=='number' and v==v and v>=min and v<=max and v%1==0 end
local function Guid(v)return type(v)=='string' and #v<=64 and v:match('^Player%-%w[%w%-]*$')~=nil end
local function Code(v)return type(v)=='string' and #v>=6 and #v<=16 and v:match('^[a-z0-9]+$')~=nil end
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
    local M={};local s;local last='No private dual-review test armed.'
    local function CancelTimer(x)if x and x.timer then local t=x.timer;x.timer=nil;pcall(t.Cancel,t)end end
    local function Clear(why,stop)
        local x=s;s=nil;CancelTimer(x);last=why or 'Private test cleared.'
        if stop and x and x.armed then api.stop() end
        if x and x.received and api.pairChanged then api.pairChanged() end
    end
    local function Current()
        if not s then return nil end
        local now=api.now()
        if type(now)~='number' or now~=now or now>s.expires then Clear('Private test expired.',true);return nil end
        return s
    end
    local function Ready(x)
        if not x or x.armed or not x.record or not api.available() then return false end
        local now=api.now();if type(now)~='number' or now~=now or now>x.expires then return false end
        local snap=api.snapshot()
        return snap and snap.scope=='LOCAL' and snap.state=='idle' and snap.last and snap.last.id==x.cycle and snap.last.outcomeObserved and not snap.last.conflict and api.revision()==x.revision
    end
    function M.CanCommunicate()local ok,v=pcall(function()return Ready(Current())end);return ok and v==true end
    function M.Start(code)
        if not Code(code) then return false,'Use a new shared 6-16 character letters/digits code.' end
        if not api.available() then return false,'Private test requires open-world, out-of-combat availability.' end
        if api.active() then return false,'Stop the current recorder test first.' end
        local snap=api.snapshot();if not snap or snap.scope~='LOCAL' or snap.state~='idle' then return false,'Arm before a normal duel.' end
        local me,peer=api.identity('player'),api.identity('target')
        if not me or not peer or not Guid(me.guid) or not Guid(peer.guid) or me.guid==peer.guid or type(peer.fullName)~='string' or #peer.fullName<1 or #peer.fullName>160 or peer.fullName:find('[%c|]') then return false,'Target the other test player first.' end
        local sender=api.normalize(peer.fullName);local now=api.now()
        local client=api.client()
        if not sender or type(now)~='number' or now~=now or (client~='retail' and client~='forever') then return false,'Peer identity or client unavailable.' end
        Clear('New private test.',false)
        local x={code=code,me=me.guid,peer=peer.guid,target=peer.fullName,sender=sender,client=client,armed=true,expires=now+310}
        s=x
        local ok,why=api.start({begin=function(active)
            if s~=x then return end
            local o=active.opponent;local p=active.player
            local epoch=api.epoch()
            if not o or o.guid~=x.peer or not p or p.guid~=x.me or not Int(active.id,1,2147483647) or not Int(active.countdown,1,10) or not Int(epoch,1,9999999999) then
                Clear('Duel identity or countdown unavailable; local review only.',false);return
            end
            if active.duelMode=='tournament' or active.showdownSession or active.kind=='death_duel' then Clear('Not an eligible private test duel.',false);return end
            x.cycle=active.id;x.epoch=epoch;x.countdown=active.countdown
        end,finish=function(record,saved)
            if s~=x then return end;x.armed=false
            if not saved or not record or not x.cycle or not opposites[record.outcome] or record.client~=x.client then Clear('No completed matching local test; nothing shared.',false);return end
            local rev=api.revision();local n=api.now()
            if not Int(rev,0,2147483647) or type(n)~='number' or n~=n then Clear('Review revision unavailable.',false);return end
            x.revision=rev;x.record=Copy(record);x.expires=n+TTL
            last='Local test complete. Use /duels coach dual share after combat to send your spell events.'
        end})
        if not ok then Clear(why,false);return false,why end
        last='Armed for one duel. No packets until explicit post-duel sharing.'
        return true,last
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
    function M.Share()
        local x=Current();if not Ready(x) then return false,'No matching completed test, or communication is unavailable.' end
        if x.timer or x.sending then return false,'Transfer already running.' end
        if (x.attempts or 0)>=3 then return false,'Private test transfer attempt limit reached.' end
        local now=api.now();if x.lastAttempt and now-x.lastAttempt<5 then return false,'Wait at least five seconds between explicit transfer attempts.' end
        if type(api.after)~='function' then return false,'Paced transfer unavailable.' end
        local packets=Pack(x);if not packets then return false,'Recording too large.' end
        local i=1;x.sending=true;x.attempts=(x.attempts or 0)+1;x.lastAttempt=now
        last='Submitting bounded post-duel recording.'
        local function Step()
            x.timer=nil
            if Current()~=x then return end
            if not Ready(x) then x.sending=false;last='Transfer stopped: combat, expiry or review changed.';return end
            local ok,accepted=pcall(api.send,packets[i],x.target)
            if not ok or not accepted then x.sending=false;last='Transfer refused; explicitly retry after combat.';return end
            i=i+1
            if i>#packets then x.sending=false;last='Packets submitted; receipt not confirmed.';return end
            local ok,t=pcall(api.after,.35,Step);if ok then x.timer=t end
            if not x.timer then x.sending=false;last='Transfer stopped: pacing unavailable.' end
        end
        Step();return x.sending or i>#packets,last
    end
    function M.Receive(body,sender)
        local x=Current()
        if not Ready(x) or type(body)~='string' or #body>MAX_PACKET or api.normalize(sender)~=x.sender then return false end
        local fields=Split(body,';',12)
        if not fields or fields[2]~=x.code then return false end
        if fields[1]=='H' then
            if #fields~=12 or fields[3]~=x.client or fields[4]~=x.peer or fields[5]~=x.me then return false end
            local epoch=Number(fields[6],1,9999999999);local cd=Number(fields[7],1,10);local elapsed=Number(fields[8],0,300000)
            local count=Number(fields[10],0,MAX_ROWS);local restricted=Number(fields[11],0,1000000);local omitted=Number(fields[12],0,1000000)
            if not epoch or not cd or not elapsed or not count or not restricted or not omitted or fields[9]~=opposites[x.record.outcome] then return false end
            if math.abs(epoch+cd-x.epoch-x.countdown)>2 or math.abs(elapsed-cd*1000-x.record.elapsed+x.countdown*1000)>3000 then return false end
            if x.received then return false end
            if x.incoming and x.incoming.header~=body then x.incoming=nil;last='Conflicting header rejected.';return false end
            x.incoming={header=body,count=count,seq=1,rows={},countdown=cd,epoch=epoch,elapsed=elapsed,restricted=restricted,omitted=omitted}
            if count==0 then
                x.received=x.incoming;x.incoming=nil;last='Peer reported no readable events.'
                if api.pairChanged then api.pairChanged() end
            end
            return true
        end
        local a=x.incoming
        if fields[1]~='R' or #fields~=4 or not a or x.received then return false end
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
        if #a.rows==a.count then
            x.received=a;x.incoming=nil;last='Opponent-shared recording received (private test; not independently verified).'
            if api.pairChanged then api.pairChanged() end
        end
        return true
    end
    function M.Pair(revision)
        local x=Current()
        if not Ready(x) or x.revision~=revision or not x.received then return nil end
        local a=x.received
        return {localCountdown=x.countdown,peerCountdown=a.countdown,localElapsed=x.record.elapsed,peerElapsed=a.elapsed,rows=Copy(a.rows),restricted=a.restricted,omitted=a.omitted},x.expires
    end
    function M.HasPair(revision)
        local x=Current()
        return Ready(x) and x.revision==revision and x.received~=nil or false
    end
    function M.Status()local x=Current();return last..(x and x.received and ' | Peer data received.' or '') end
    function M.Stop()Clear('Private dual-review test cleared.',true)end
    function M.Combat()if s and not s.armed then Clear('Private review cleared on entering combat.',false)end end
    return M
end
D.NewSandbox=Build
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
local function Revision()local _,r=ns.Settings.GetAcademyReview();return r end
local pairListeners={}
function D.SubscribePairChanged(fn)
    if type(fn)~='function' then return function()end end
    pairListeners[fn]=true
    return function()pairListeners[fn]=nil end
end
local function PairChanged()
    local list={};for fn in pairs(pairListeners)do list[#list+1]=fn end
    for _,fn in ipairs(list)do if pairListeners[fn] then pcall(fn)end end
end
local live=Build({pairChanged=PairChanged,now=function()return Read(GetTime)end,epoch=function()return Read(GetServerTime)end,
    client=ns.Client.Kind,identity=ns.Group.ReadPlayerIdentity,normalize=ns.OpponentDiscovery.NormalizeSender,
    available=Available,snapshot=ns.DuelDetection.GetSnapshot,revision=Revision,
    active=ns.CombatRecorder.IsActive,start=ns.CombatRecorder.Start,stop=ns.CombatRecorder.Stop,
    send=function(body,target)return ns.Communication.Send(TAG,body,'WHISPER',target)end,
    after=function(delay,fn)if C_Timer and type(C_Timer.NewTimer)=='function' then return C_Timer.NewTimer(delay,fn)end end})
D.CanCommunicate=live.CanCommunicate;D.GetPair=live.Pair;D.HasPair=live.HasPair;D.Status=live.Status
function D.Command(action)
    local code=action:match('^start ([a-z0-9]+)$')
    if code then return live.Start(code) elseif action=='share' then return live.Share() elseif action=='off' then live.Stop();return true,live.Status() elseif action=='status' then return true,live.Status() end
    return false,'Use /duels coach dual start CODE, share, status, or off. Both players must consent before the duel.'
end
ns.Communication.Subscribe(TAG,function(body,channel,sender)if channel=='WHISPER' then live.Receive(body,sender)end end)
local f=CreateFrame('Frame');f:RegisterEvent('PLAYER_ENTERING_WORLD');f:RegisterEvent('PLAYER_REGEN_DISABLED')
f:SetScript('OnEvent',function(_,event)if event=='PLAYER_ENTERING_WORLD' then live.Stop() else live.Combat() end end)
