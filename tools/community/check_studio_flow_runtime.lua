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

-- C20: one target map and one passive, pooled interaction layer. No
-- native gameplay calls, persisted changes, or timers in this fixture.
do
    local frames,assertions={},0
    local function Check(v,msg)assert(v,msg);assertions=assertions+1 end
    local function Frame(kind,parent)
        local f={kind=kind,parent=parent,shown=true,scripts={},width=100,height=100}
        function f:Show()self.shown=true end
        function f:Hide()self.shown=false end
        function f:SetShown(v)self.shown=v==true end
        function f:IsShown()return self.shown end
        function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
        function f:SetParent(p)self.parent=p end
        function f:SetSize(w,h)self.width,self.height=w,h end
        function f:SetWidth(w)self.width=w end
        function f:SetHeight(h)self.height=h end
        function f:GetHeight()return self.height end
        function f:GetFrameLevel()return 1 end
        function f:SetFrameLevel()end
        function f:EnableMouse()end
        function f:SetPoint(...)self.point={...}end
        function f:ClearAllPoints()self.point=nil;self.anchor=nil end
        function f:SetAllPoints(region)self.anchor=region end
        function f:SetColorTexture()end
        function f:SetTexCoord()end
        function f:SetAlpha(a)self.alpha=a end
        function f:SetJustifyH()end
        function f:SetWordWrap()end
        function f:SetEnabled(v)self.enabled=v end
        function f:SetText(s)self.text=s end
        function f:SetScript(event,fn)self.scripts[event]=fn end
        function f:HookScript(event,fn)
            local old=self.scripts[event]
            self.scripts[event]=function(...)if old then old(...)end;fn(...)end
        end
        function f:CreateTexture()return Frame("Texture",self)end
        frames[#frames+1]=f
        return f
    end
    local priorCreate=CreateFrame
    CreateFrame=function(kind,_,parent)return Frame(kind,parent)end
    ns.Style.Skin=function()end
    ns.Style.Text=function(parent,value)local t=Frame("Text",parent);t.text=value;return t end
    ns.Style.StudioAction=function(parent,label,slot)
        local b=Frame("Action",parent);b.label=Frame("Text",b);b.label.text=label
        b.plate={SetStyle=function(_,style)b.style=style end}
        if slot~=nil then b.studioGlyph=Frame("Glyph",b)end
        return b
    end
    ns.Tooltips={Bind=function()end}
    local S=ns.Settings
    local function Target(kind,state,context,key,id)
        local list=P.InspectTargets(kind,state,context,S)
        local t=P.FindInspectTarget(list,key)
        Check(t and t.id==id,"real key routes: "..tostring(key))
        return list,t
    end
    for _,context in ipairs({"countdown","ranked","showdown"})do
        for _,item in ipairs({{"duelCountdownFont","number"},{"duelCountdownVisual","number"},
            {"duelCountdownStyle","style"},{"duelCountdownSoundPack","sound"},{"duelFightSoundPack","fight"}})do
            Target(context,nil,context,S.CountdownKey(context,item[1]),item[2])
        end
    end
    Target("showdown","ranked","ranked",S.CountdownKey("ranked","duelCountdownFont"),"number")
    local win=Target("result","won","result","duelVictorySoundPack","sound")
    Check(not P.FindInspectTarget(win,"duelDefeatSoundPack"),"no cross-outcome target")
    Target("result","lost","result","duelDefeatSoundPack","sound")
    Target("result","won","result","duelResultVignette","edge")
    for state,category in pairs({update="update",promotion="promotion",placement="promotion",
        record="record",achievement="achievement",legendary="achievement",advancement="tournament",warning="warning"})do
        Target("notification",state,"notification",S.GetNotificationSoundKey(category),"sound")
    end
    Target("boundary","outside","boundary","boundaryOutsideColor","edge")
    Target("boundary","near","boundary","boundaryNearColor","edge")
    Target("boundary","inside","boundary","boundarySafeColor","edge")
    Check(#P.InspectTargets("flow","won","ranked",S)==0)
    local parent=Frame("Frame");parent:SetSize(1070,590)
    local viewport=Frame("Frame",parent)
    local scene=Frame("Frame",viewport)
    scene.InspectRegions={result=Frame("Text",scene),edge=Frame("Texture",scene)}
    local kind,state,context="result","won","result"
    local safe,editing=true,false
    local selected,hovered,revealed,colors
    local calls=0
    local I=P.NewInspector(parent,viewport,{
        context=function()return kind,state,context end,
        safe=function()return safe and not editing end,
        editing=function()return editing end,
        colors=function()colors=(colors or 0)+1 end,
        reveal=function(t)revealed=t end,
        changed=function(a,b)selected,hovered=a,b;calls=calls+1 end,
    })
    Check(I.Layout(1070,12,true,730,300,72)==43)
    I.Refresh(scene)
    local n=#frames
    local function Hot(id)
        for _,f in ipairs(frames)do
            if f.kind=="Button" and f.target and f.target.id==id and f:IsVisible()then return f end
        end
    end
    local function Quick(id)
        for _,f in ipairs(frames)do
            if f.kind=="Action" and f.target and f.target.id==id and f:IsVisible()then return f end
        end
    end
    local function Action(label)
        for _,f in ipairs(frames)do
            if f.kind=="Action" and f.label and f.label.text==label then return f end
        end
    end
    local result,edge=Hot("result"),Hot("edge")
    Check(result and edge and result.anchor==scene.InspectRegions.result)
    Check(not result.lines[1]:IsShown() and not edge.lines[1]:IsShown())
    result.scripts.OnEnter(result)
    Check(hovered.id=="result" and result.lines[1]:IsShown())
    result.scripts.OnLeave(result);Check(not hovered)
    edge.scripts.OnClick(edge)
    Check(selected.id=="edge" and revealed==selected and edge.lines[1]:IsShown())
    I.RowHover("duelResultVisual",true)
    Check(hovered.id=="result" and result.lines[1]:IsShown())
    I.RowHover("duelResultVisual",false);Check(not hovered)
    edge.scripts.OnClick(edge);Check(not selected)
    local discover=Action("Discover Mode")
    discover.scripts.OnClick(discover);Check(result.lines[1]:IsShown() and edge.lines[1]:IsShown())
    discover.scripts.OnClick(discover);Check(not result.lines[1]:IsShown() and not edge.lines[1]:IsShown())
    local before=calls;for _=1,20 do I.Refresh(scene)end
    Check(calls==before and #frames==n,"no repeated redraw or frame growth")
    scene.InspectRegions.edge:Hide();I.Refresh(scene)
    Check(not Hot("edge") and Quick("edge"),"hidden effect keeps quick selection")
    Quick("edge").scripts.OnClick(Quick("edge"));Check(selected.id=="edge")
    state="lost";I.Layout(1070,12,true,730,300,72);I.Refresh(scene)
    Check(not selected and Quick("sound").target.keys[1]=="duelDefeatSoundPack")
    safe=false;I.Refresh(scene);Check(not Hot("result") and not Quick("sound").enabled)
    safe=true;I.Refresh(scene);Check(Hot("result"))
    kind,state,context="countdown",nil,"countdown"
    scene.InspectRegions={number=Frame("Text",scene)}
    I.Layout(1070,12,true,730,300,72);I.Refresh(scene)
    local number=Hot("number")
    Check(number and Quick("style") and not Quick("result"))
    I.RowHover("duelCountdownStyle",true)
    Check(number.lines[1]:IsShown() and hovered.id=="style")
    I.RowHover("duelCountdownStyle",false)
    Quick("colors").scripts.OnClick(Quick("colors"));Check(colors==1)
    editing=true;Check(I.Layout(1070,12,true,730,300,72)==0)
    I.Refresh(scene);Check(not Hot("number"))
    editing=false;I.Layout(1070,12,true,730,300,72);I.Refresh(scene)
    kind,state,context="flow","won","ranked"
    Check(I.Layout(1070,12,true,730,300,72)==0)
    I.Refresh(nil);Check(not Hot("number") and not Quick("sound"))
    kind,state,context="result","won","result"
    scene.InspectRegions={result=Frame("Text",scene)}
    Check(I.Layout(500,11,false,nil,nil,nil,300)==36)
    I.Refresh(scene);Check(Quick("camera") and Hot("result"))
    I.Hide();Check(not Hot("result") and not Quick("camera") and not selected and not hovered)
    CreateFrame=priorCreate
    print("C20 Studio inspection: PASS ("..assertions.." assertions, scoped keys, selection, discover, reverse hover, hidden/unsafe states, compact layout, no redraw/frame growth)")
end
