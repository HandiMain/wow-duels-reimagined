-- B02 detached adapter tests exercise the real production sequence owner.
-- No WoW installation, fake player records, or simulated live events.
local ns={Settings={},Widgets={},Motion={},Style={color={}}}
assert(loadfile("addon/DuelsReimagined/UI/OptionsPreview.lua"))("DuelsReimagined",ns)
local P=ns.OptionsPreview
local prefs={duelCountdownVisual=true,showdownCountdown=true,duelCountdownStyle="arcane",duelResultVisual=true,notificationEnabled=true}
local function Get(k)return prefs[k]end
for _,mode in ipairs({"unranked","ranked","showdown"})do
    for _,outcome in ipairs({"won","lost"})do
        local plan=P.FlowStages(mode,outcome,Get)
        assert(#plan==7 and plan[1].number=="3" and plan[3].number=="1" and plan[4].number=="FIGHT!")
        assert(plan[1].key==(mode=="ranked" and "ranked" or "countdown"))
        assert(plan[1].style==(mode=="showdown" and "showdown" or "arcane"))
        assert(plan[5].key=="interval" and plan[6].key=="result" and plan[7].key=="notification")
        assert(plan[6].cue==(outcome=="won" and "victory" or "defeat"))
    end
end
prefs.showdownCountdown=false
assert(P.FlowStages("showdown","won",Get)[1].style=="arcane")
prefs.duelCountdownVisual=false;assert(#P.FlowStages("ranked","won",Get)==2)
prefs.duelResultVisual=false;assert(#P.FlowStages("ranked","won",Get)==1)
prefs.notificationEnabled=false;assert(#P.FlowStages("ranked","won",Get)==0)
assert(#P.FlowStages("invalid","won",Get)==0)
prefs.duelCountdownVisual=true;prefs.duelResultVisual=true;prefs.notificationEnabled=true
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
    assert(x.F.Start(plan) and x.F.Active())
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

-- H23: use actual production geometry, including the two-control-row case.
assert(P.DockHeight(800,650,104,false,false)==math.max(80,math.min(310,math.floor((800-24)/2.8),math.floor(650*.40),650-104-175)))
assert(P.DockHeight(1300,850,104,false,false)>P.DockHeight(800,650,104,false,false))
assert(P.DockHeight(800,650,104,true,false)==463)
assert(P.DockHeight(480,650,140,true,true)==391)
assert(P.DockHeight(480,150,140,true,true)==1)
assert(P.DockSceneScale(1000,600,400,200,false)==1)
assert(P.DockSceneScale(1000,600,400,200,true)==1.8)
assert(P.DockSceneScale(212,112,400,200,true)==.5)
print("H23 Studio dock geometry: PASS (default/wide/expanded, control reserve, bounded scene fit)")
