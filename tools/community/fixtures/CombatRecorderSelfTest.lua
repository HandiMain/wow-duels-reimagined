local _,ns=...
local R=ns.CombatRecorder
local function Setup(kind,missing)
    local clock,callback,cancelled=0,nil,false
    local secret={};local frame={events={}}
    function frame:SetScript(_,fn)self.fire=fn end
    function frame:RegisterEvent(e)self.events[e]=true end
    function frame:RegisterUnitEvent(e,u)assert(u=="player");if e==missing then error("missing")end;self.events[e]=true end
    function frame:UnregisterEvent(e)self.events[e]=nil end
    function frame:UnregisterAllEvents()self.events={}end
    local state={state="idle",scope="SIMULATED"}
    local timer
    local api={CreateFrame=function()return frame end,GetTime=function()return clock end,
        InCombatLockdown=function()return false end,issecretvalue=function(v)return v==secret end,
        canaccessvalue=function(v)return v~=secret end,
        C_Spell={GetSpellInfo=function(id)return {name="Spell "..id,iconID=secret}end},
        C_Timer={NewTimer=function(_,fn)timer=fn;return {Cancel=function()cancelled=true end}end}}
    local detector={GetSnapshot=function()return state end,Subscribe=function(fn)callback=fn;return function()callback=nil end end}
    local x={r=R.NewSandbox(api,detector,function()return kind end),secret=secret}
    function x.at(t)clock=t end
    function x.publish(s)s.scope="SIMULATED";state=s;if callback then callback(s)end end
    function x.begin(mode)x.publish({state="accepted",active={id=1,duelMode=mode}})end
    function x.event(e,id,guid,unit)if frame.events[e]then frame.fire(frame,e,unit or "player",guid,id)end end
    function x.finish(outcome,observed)x.publish({state="idle",last={id=1,finishObserved=true,outcomeObserved=observed~=false,outcome=outcome or "won"}})end
    function x.timeout()if timer and not cancelled then timer()end end
    function x.clean()local res=x.r.GetResources();assert(not res.active and res.subscriptions==0 and res.timers==0 and not next(frame.events) and not callback and cancelled,"cleanup failed")end
    return x
end
function R.RunSelfTest()
    local n=0
    for _,kind in ipairs({"retail","forever"})do
        local x=Setup(kind);assert(x.r.Start());x.event("UNIT_SPELLCAST_SUCCEEDED",100,"before");x.begin();x.at(1)
        x.event("UNIT_SPELLCAST_SUCCEEDED",100,"a");x.event("UNIT_SPELLCAST_SUCCEEDED",100,"a")
        x.event("UNIT_SPELLCAST_SUCCEEDED",126664,"b");x.event("UNIT_SPELLCAST_SUCCEEDED",1283376,"c")
        x.event("UNIT_SPELLCAST_SUCCEEDED",x.secret,"d");x.event("UNIT_SPELLCAST_SUCCEEDED",100,"e","target")
        x.event("UNIT_SPELLCAST_FAILED",100,"f");x.event("UNIT_SPELLCAST_START",8092,"cast");x.at(2)
        x.event("UNIT_SPELLCAST_INTERRUPTED",8092,"cast");x.at(2.2);x.publish({state="finishing",active={id=1}})
        x.at(4);x.event("UNIT_SPELLCAST_SUCCEEDED",999,"after");x.finish("lost");x.clean()
        local s=x.r.GetReport();assert(s:find("SIMULATED",1,true) and s:find("Rows: 5 / 256",1,true));assert(s:find("Exact duplicates excluded: 1",1,true) and s:find("Restricted: 1",1,true))
        assert((s:find("Secondary effect candidate",1,true)~=nil)==(kind=="retail"))
        assert((s:find("Non-combat event",1,true)~=nil)==(kind=="retail"))
        assert(s:find("Cast interrupted near duel end (cause unknown)",1,true))
        assert(not s:find("Spell 999",1,true) and not x.r.GetLatestCompleted());n=n+1
        x=Setup(kind);assert(x.r.Start());x.begin();for i=1,300 do x.event("UNIT_SPELLCAST_SUCCEEDED",100,"cast"..i)end;x.finish();x.clean();s=x.r.GetReport();assert(s:find("Rows: 256 / 256",1,true) and s:find("Capacity omissions: 44",1,true));n=n+1
        x=Setup(kind);assert(x.r.Start());x.timeout();x.clean();assert(x.r.GetReport():find("Timed out",1,true));n=n+1
        x=Setup(kind);assert(x.r.Start());x.begin("tournament");x.clean();assert(x.r.GetReport():find("Excluded duel",1,true));n=n+1
        x=Setup(kind);assert(x.r.Start());x.begin();x.finish("unknown",false);x.clean();assert(x.r.GetReport():find("Incomplete duel evidence",1,true));n=n+1
        x=Setup(kind);assert(x.r.Start());x.begin();x.event("PLAYER_ENTERING_WORLD");x.clean();n=n+1
        x=Setup(kind,"UNIT_SPELLCAST_SUCCEEDED");assert(x.r.Start());x.begin();x.clean();n=n+1
        x=Setup(kind);assert(x.r.Start());x.r.Stop();x.clean();n=n+1
    end
    local data={version=1,scope="LOCAL_TEST",state="Completed",client="retail",outcome="lost",elapsed=2000,rows={{ms=1700,id=8092,name="Mind Blast",event="interrupted",ref=1,rawGUID="bad"}},failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=10}
    local safe=assert(R.ValidateTestRecord(data));assert(safe.rows[1].nearEnd and not safe.rows[1].rawGUID);data.rows[1].name="changed";assert(safe.rows[1].name=="Mind Blast");data.scope="SIMULATED";assert(not R.ValidateTestRecord(data));n=n+1
    data.scope="LOCAL_TEST";data.rows[1].ms=2001;assert(not R.ValidateTestRecord(data));n=n+1
    for _,kind in ipairs({"retail","forever"})do
        local old={version=1,scope="LOCAL_TEST",state="Completed",client=kind,outcome="won",elapsed=1000,
            rows={{ms=100,id=126664,name="Observed",event="success",category="secondary_candidate"},
                  {ms=200,id=1283376,name="Observed",event="success",category="noncombat"}},
            failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=10}
        local safe=assert(R.ValidateTestRecord(old))
        assert(#safe.rows==2 and safe.rows[1].category==(kind=="retail" and "secondary_candidate" or "unclassified"))
        assert(safe.rows[2].category==(kind=="retail" and "noncombat" or "unclassified"))
        assert(old.rows[1].category=="secondary_candidate" and old.rows[2].category=="noncombat")
    end
    return n
end
if ns.Diagnostics then ns.Diagnostics.Register("Personal combat recorder / isolated QA","health",function()
    local ok,result=pcall(R.RunSelfTest)
    return ok and "PASS" or "FAIL",ok and (result.." isolated checks; live behavior unverified") or tostring(result)
end)end
