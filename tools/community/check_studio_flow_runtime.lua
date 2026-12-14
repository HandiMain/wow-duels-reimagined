-- B02 detached adapter tests exercise the real production sequence owner.
-- No WoW installation, fake player records, or simulated live events.
local ns={Widgets={},Motion={},Style={color={}}}
local savedCreate=CreateFrame
CreateFrame=function()return {RegisterEvent=function()end,SetScript=function()end}end
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",ns)
CreateFrame=savedCreate
assert(loadfile("addon/DuelsReimagined/UI/OptionsPreview.lua"))("DuelsReimagined",ns)
local P=ns.OptionsPreview
local prefs={duelCountdownVisual=true,showdownCountdownVisual=true,rankedCountdownVisual=true,
    duelCountdownStyle="arcane",showdownCountdownStyle="showdown",rankedCountdownStyle="forge",
    duelResultVisual=true,notificationEnabled=true}
local function Get(k)return prefs[k]end
for _,mode in ipairs({"unranked","ranked","showdown"})do
    for _,outcome in ipairs({"won","lost"})do
        local plan=P.FlowStages(mode,outcome,Get)
        assert(#plan==7 and plan[1].number=="3" and plan[3].number=="1" and plan[4].number=="FIGHT!")
        assert(plan[1].key==(mode=="ranked" and "ranked" or "countdown"))
        assert(plan[1].style==(mode=="showdown" and "showdown" or mode=="ranked" and "forge" or "arcane"))
        assert(plan[5].key=="interval" and plan[6].key=="result" and plan[7].key=="notification")
        assert(plan[6].cue==(outcome=="won" and "victory" or "defeat"))
    end
end
prefs.showdownCountdownStyle="slash"
assert(P.FlowStages("showdown","won",Get)[1].style=="slash")
prefs.duelCountdownVisual=false
assert(#P.FlowStages("ranked","won",Get)==7 and #P.FlowStages("showdown","won",Get)==7)
prefs.rankedCountdownVisual=false;assert(#P.FlowStages("ranked","won",Get)==2)
prefs.duelResultVisual=false;assert(#P.FlowStages("ranked","won",Get)==1)
prefs.notificationEnabled=false;assert(#P.FlowStages("ranked","won",Get)==0)
assert(#P.FlowStages("invalid","won",Get)==0)
prefs.duelCountdownVisual=true;prefs.rankedCountdownVisual=true;prefs.duelResultVisual=true;prefs.notificationEnabled=true
local function Fixture(reduced)
    local now,safe=100,true
    local timers,paints,cues,done={},{},{},{}
    local animation
    local F=P.NewFlow({
        safe=function()return safe end,now=function()return now end,reduced=function()return reduced end,
        timer=function(seconds,fn)
            local t={seconds=seconds,fn=fn};function t:Cancel()self.cancelled=true end
            timers[#timers+1]=t;return t
        end,
        paint=function(stage,p,index)paints[#paints+1]={stage=stage,p=p,index=index}end,
        cue=function(cue,arg)cues[#cues+1]={cue,arg}end,
        done=function(ok)done[#done+1]=ok end,
        animate=function(_,fn)animation=fn end,stopMotion=function()animation=nil end,
    })
    local x={F=F,timers=timers,paints=paints,cues=cues,done=done}
    function x.Fire()local t=timers[#timers];assert(t and not t.cancelled);now=now+t.seconds;t.fn();return t end
    function x.Animate()if animation then now=now+.1;animation(.3)end end
    function x.Safe(v)safe=v end
    function x.Animation()return animation end
    return x
end
for _,reduced in ipairs({true,false})do
    local x=Fixture(reduced);local plan=P.FlowStages("ranked","lost",Get)
    assert(x.F.Start(plan) and x.F.Active() and x.F.HasTimer())
    if reduced then assert(not x.Animation()) else x.Animate();assert(x.paints[#x.paints].p>0) end
    for i=1,#plan do
        assert(x.paints[#x.paints].stage==plan[i]);local old=x.Fire()
        local n=#x.paints;old.fn();assert(#x.paints==n,"stale stage ignored")
    end
    assert(not x.F.Active() and x.done[1]==true and not x.Animation())
    assert(#x.cues==6 and x.cues[4][1]=="fight" and x.cues[5][1]=="defeat" and x.cues[6][1]=="notification")
end
do
    local x=Fixture(false);local plan=P.FlowStages("unranked","won",Get)
    assert(x.F.Start(plan));local old=x.timers[#x.timers];local stale=x.Animation()
    x.F.Stop();assert(old.cancelled and not x.F.Active() and not x.Animation())
    assert(x.F.Start(plan));local n=#x.paints;old.fn();stale(1);assert(#x.paints==n)
    x.Safe(false);x.Fire();assert(not x.F.Active() and x.done[1]==false)
    assert(not x.F.Start(plan) and not x.F.Start({}))
end
print("B02 Studio flow: PASS (three modes, both outcomes, disabled stages, bounded sequencing, reduced motion, stale timers, cancel/restart and unsafe context)")

-- World preview return is a one-shot Studio session, not a duration guess.
do
    local callbacks,watching,opened={},false,0
    local safe,canDefer=true,true
    local R=P.NewWorldReturn({
        watch=function(v)watching=v end,
        defer=function(fn)if not canDefer then return false end;callbacks[#callbacks+1]=fn;return true end,
        safe=function()return safe end,reopen=function()opened=opened+1 end,
    })
    local function flush()local q=callbacks;callbacks={};for _,fn in ipairs(q)do fn() end end
    for _,owner in ipairs({"countdown","notification","result"})do
        local before=opened
        R.Begin(owner);assert(watching and not R.Complete("unrelated"))
        assert(R.Complete(owner) and not R.Complete(owner) and opened==before)
        flush();assert(opened==before+1 and not watching)
    end
    R.Begin("result");assert(not R.Cancel("countdown") and watching)
    R.Complete("result");assert(R.Cancel("result"));flush()
    assert(opened==3 and not watching)
    R.Begin("countdown");assert(R.Cancel("countdown"));assert(not R.Complete("countdown"));flush()
    assert(opened==3 and not watching)
    R.Begin("countdown");R.Complete("countdown");R.Begin("notification");flush()
    assert(opened==3 and watching)
    R.Complete("notification");flush();assert(opened==4 and not watching)
    R.Begin("result");R.Complete("result");safe=false;flush()
    assert(opened==4 and not watching)
    safe=true;canDefer=false;R.Begin("result");assert(not R.Complete("result") and not watching)
    print("Studio world return: PASS (one completion, stale callbacks, owner, manual cancellation, unsafe state, failed scheduling)")
end

-- C25: same-context sample changes keep the draft; crossing a context closes it.
do
    local function Resolve(s)
        if s=="ranked" or s=="placement" or s=="rivalry" or s=="rematch" then return "ranked" end
        return s=="showdown" and "showdown" or "countdown"
    end
    assert(P.ColorDraftContextChanged("showdown","showdown","showdown","ranked",Resolve))
    assert(P.ColorDraftContextChanged("showdown","ranked","showdown","showdown",Resolve))
    assert(not P.ColorDraftContextChanged("showdown","ranked","showdown","placement",Resolve))
    assert(not P.ColorDraftContextChanged("showdown","rivalry","showdown","rematch",Resolve))
    assert(P.ColorDraftContextChanged("showdown","ranked","ranked",nil,Resolve))
    assert(P.ColorDraftContextChanged("countdown",nil,"result","won",Resolve))
    assert(not P.ColorDraftContextChanged("countdown",nil,"countdown",nil,Resolve))
    print("C25 color draft context: PASS (7 assertions)")
end
