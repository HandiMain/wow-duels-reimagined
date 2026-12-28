-- Offline RP06 tests. Inputs are fictional. No saved data, networking or live UI.
local ns={}
local function loadpart(file)assert(loadfile("addon/DuelsReimagined/"..file..".lua"))("DR",ns)end
loadpart("Core/RuntimeSafety");loadpart("Core/SeasonRules");loadpart("Core/CompetitiveStorage")
local storage=ns.CompetitiveStorage
local row={id="only",season=1,time=1234,weight=4,winner="rival",loser="own",
    winnerBefore=1960,winnerAfter=1975,winnerRankBefore="Veteran",winnerRankAfter="Veteran",
    loserBefore=1650,loserAfter=1614,loserRankBefore="Unranked",loserRankAfter="Contender"}
local placement,before,after,event=storage.DisplayChange(row,"own")
assert(placement and not before and not after and event.kind=="placement" and event.rating==1614)
local p,a,b,none=storage.DisplayChange(row,"rival")
assert(not p and a==1960 and b==1975 and not none)
assert(not storage.DisplayChange(row,"stranger"))
local function change(old,new,oldName,newName,weight)
    local q={id="test",season=1,winner="own",loser="other",weight=weight or 4,winnerBefore=old,
        winnerAfter=new,winnerRankBefore=oldName,winnerRankAfter=newName}
    local _,_,_,e=storage.DisplayChange(q,"own")
    return e
end
assert(not change(1000,1300,"Unranked","Unranked"))
assert(not change(1450,1450,"Contender","Contender",0))
assert(change(1495,1504,"Contender","Contender").kind=="division")
assert(change(2205,2195,"Duelist","Veteran").kind=="demotion")
assert(change(2195,2201,"Veteran","Duelist").kind=="promotion")
assert(change(1000,1240,"Unranked","Aspirant").kind=="placement")
-- Exercise the actual Hall read path, including a qualifying loss, a later
-- correction, a season rollover and an unrelated player's statement.
do
    local record={id=row.id,player1="rival",player2="own",statement1="theirs",statement2="mine"}
    local peer={view={},clocks={only={1234,false}},evidence={matched={record},disputed={}},
        replay={changes={row},history={},scope="PEER",season=1}}
    local history={history={{id="run-1:1",matchID=row.id,statement="mine",outcome="lost"}}}
    local identity={guid="own"}
    local test={Group={ReadPlayerIdentity=function()return identity end},Client={Kind=function()return "retail" end},
        CompetitiveStorage={DisplayChange=storage.DisplayChange,ReadLocalHistory=function()return history end,
            ReadPeerView=function()return peer end,ReadLocalCapacity=function()return {} end,
            LocalRecordingEnabled=function()return true end}}
    local oldTime=GetServerTime
    GetServerTime=function()return 1235 end
    assert(loadfile("addon/DuelsReimagined/UI/CompetitivePreview.lua"))("DR",test)
    local read=test.CompetitivePreview.Local
    local result=read()
    local match=result.matches[1]
    assert(match.confirmed and match.placement and not match.before and not match.after and not match.delta)
    assert(result.rankReveal.rating==1614 and not result.achievementReplay.changes[1].loserBefore)
    peer.clocks.only[2]=true;assert(not read().rankReveal)
    peer.clocks.only[2]=false;peer.replay.season=2;assert(not read().rankReveal)
    peer.replay.season=1;identity.guid="stranger";assert(not read().rankReveal)
    identity=nil;assert(not read().rankReveal)
    GetServerTime=oldTime
end
local clock,combat,idle,held,moving=0,false,true,false,false
local frames,timers,draws,plays,stops,restored={}, {}, {},0,0,0
local function noop()end
local function frame(_,name,parent)
    local f={name=name,parent=parent,scripts={},events={},shown=true}
    frames[#frames+1]=f
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetHeight(h)self.h=h end
    function f:GetHeight()return self.h end
    function f:GetWidth()return self.w end
    function f:SetText(s)self.text=s end
    function f:GetFrameLevel()return 1 end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:RegisterEvent(k)self.events[k]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetAlpha(n)assert(n>=0 and n<=1);self.alpha=n end
    function f:Show()self.shown=true end
    function f:Hide()
        if not self.shown then return end
        self.shown=false
        if self.scripts.OnHide then self.scripts.OnHide(self)end
    end
    function f:EnableMouse(v)assert(not v)end
    function f:SetShown(on)if on then self:Show()else self:Hide()end end
    function f:CreateTexture()return frame()end
    for _,k in ipairs({"SetScale","SetTexture","SetFrameLevel","SetBlendMode","SetRotation","SetPoint",
        "SetFrameStrata","SetJustifyH","SetVertexColor","SetWordWrap","SetTexCoord","SetTextColor",
        "ClearAllPoints","SetAllPoints"})do f[k]=noop end
    return f
end
CreateFrame=frame;UIParent=frame();UIParent:SetSize(1920,1080)
UISpecialFrames={}
GetTime=function()return clock end
InCombatLockdown=function()return combat end
UnitAffectingCombat=InCombatLockdown
GetUnitSpeed=function()return moving and 7 or 0 end
IsPlayerMoving=function()return moving end
C_Timer={NewTimer=function(delay,fn)
    local t={fn=fn,at=clock+delay}
    function t:Cancel()self.cancel=true end
    timers[#timers+1]=t
    return t
end}
local function step(dt)
    clock=clock+dt
    for i=#timers,1,-1 do
        local t=timers[i]
        if t.at<=clock or t.cancel then table.remove(timers,i);if not t.cancel then t.fn() end end
    end
    for k,fn in pairs(draws)do fn(k,.5)end
end
local prefs={notificationEnabled=true,notificationSounds=true,rankCinematic=true}
ns.Settings={Get=function(k)return prefs[k]end}
ns.Motion={Value=function(k,_,_,_,fn)draws[k]=fn end,Stop=function(k)draws[k]=nil end}
ns.Client={Kind=function()return "retail" end,IsSupported=function()return true end}
local listener
ns.DuelDetection={IsIdleForPresentation=function()return idle end,
    Subscribe=function(fn)assert(not listener);listener=fn;return function()listener=nil end end}
ns.DuelResult={BlocksNotifications=function()return held end}
ns.Localization={Text=function(v)return v end}
ns.Style={color={},Text=frame,Skin=noop,ConstrainText=noop}
ns.CompetitiveUI={RankLabel=function(r)return r.label end,
    RatingNumber=function(n)return (tostring(n):gsub("^(%d)(%d%d%d)$","%1,%2")) end,CreateRankEmblem=function()local f=frame();f.Paint=function(r)assert(r.name)end;return f end}
ns.OptionsPreview={WorldPreviewFinished=function(k)assert(k=="rank");restored=restored+1 end,WorldPreviewCancelled=noop}
local last
PlaySoundFile=function(path,channel)
    assert(channel=="SFX");plays=plays+1;last=path;return true,plays
end
StopSound=function()stops=stops+1 end
loadpart("Core/AudioPlayback")
loadpart("UI/RankReveal")
local R=ns.RankReveal
local function has(s)for _,f in ipairs(frames)do if f.text==s then return true end end end
local function fire(ev)
    for _,f in ipairs(frames)do if f.events[ev] then f.scripts.OnEvent(f,ev) end end
end
local function skip()
    for _,f in ipairs(frames)do if f.name==UISpecialFrames[1] then f:Hide();return end end
    error("No Escape handler")
end
local function opacity()
    for _,f in ipairs(frames)do if f.name==UISpecialFrames[1] then return f.alpha end end
end
held=true
R.Settled(11,event,true);step(.2);assert(R.Busy() and plays==0)
held=false;combat=true;step(.3);assert(plays==0)
combat=false;step(.3);assert(plays==1 and last:find("RankReveal.ogg",1,true))
step(3.9);moving=true;fire("PLAYER_STARTED_MOVING");step(1)
assert(R.Busy() and plays==1 and stops==0 and next(draws))
moving=false;fire("PLAYER_STOPPED_MOVING");step(1.4)
assert(R.Busy() and has("1,614") and stops==0)
step(2.5);assert(R.Busy() and opacity()==1 and has("1,614"))
step(.4);assert(R.Busy() and opacity()>0 and opacity()<1)
step(.4);assert(not R.Busy() and not next(draws))
R.Settled(11,event,false);step(1);assert(not R.Busy() and plays==1)
local count=#frames
-- Test every earned tier through settlement, without putting them in Studio.
local scores={1280,1648,1934,2236,2638,3016}
local old={0,0,0,2190,2590,2990}
for tier=1,6 do
    local rules=ns.SeasonRules
    local a=rules.Rank(old[tier],tier<=3 and 0 or rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
    local b=rules.Rank(scores[tier],rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)
    local e=assert(change(old[tier],scores[tier],a.name,b.name))
    R.Settled(20+tier,e,true);step(.11)
    local short=tier==4
    assert(last:find(short and "RankPromotion.ogg" or "RankReveal.ogg",1,true))
    local cue=short and 4.5 or 7.5
    for j=1,41 do step(cue/50) end
    assert(has(ns.CompetitiveUI.RatingNumber(scores[tier])) and opacity()==1)
    step(2);assert(R.Busy() and opacity()==1)
    step(.14*cue);assert(R.Busy() and opacity()>0 and opacity()<1)
    step(.05*cue);assert(not R.Busy() and restored==0 and not listener)
end
local beforeUnlock=plays;assert(R.Unlocked());step(.11);step(3.9);assert(plays==beforeUnlock+1 and last:find("RankPromotion.mp3",1,true),"unlock uses the original cue without rating ticks")
assert(R.Busy() and has("Ranked unlocked") and has("Duel Level") and has("3"))
step(3);assert(not R.Busy() and not listener)
assert(R.Preview(true));step(8.7);assert(has("1,280") and opacity()==1)
step(.9);assert(restored==1 and not R.Busy())
assert(#frames==count and #UISpecialFrames==1)
assert(R.Preview(true));step(8);skip();assert(not R.Busy() and restored==2)
assert(R.Preview(false));idle=false;step(.2);assert(not R.Busy());idle=true
assert(R.Preview(true));fire("PLAYER_REGEN_DISABLED");assert(not R.Busy())
held=true;R.Settled(12,event,true);step(31);assert(not R.Busy());held=false
R.Settled(13,event,true);R.Settled(13,nil,false);step(.4);assert(not R.Busy())
local muted=plays
prefs.rankCinematic=false;assert(not R.Unlocked());assert(R.Preview(true));step(.2)
assert(not next(draws) and has("Aspirant  ·  1,280"));step(3)
prefs.rankCinematic=true;prefs.notificationSounds=false
ns.CompetitivePreview={Local=function()return {scope="LOCAL",rankReveal=event} end}
assert(R.Replay());step(1);assert(next(draws));skip();assert(plays==muted)
ns.CompetitivePreview.Local=function()return {scope="LOCAL"} end
assert(not R.Replay() and not R.Busy() and not listener)
R.Settled(14,event,true);assert(listener);listener({state="idle",challenge={}})
step(.3);assert(not R.Busy() and not listener)
prefs.reduceMotion=true;assert(R.Preview(true));assert(not next(draws))
listener({state="accepted"});assert(not R.Busy() and not listener and plays==muted)
assert(not DuelsReimaginedDB and not DuelsReimaginedCompetitiveDB)
print("RP06 PASS: placement loss, both sides, divisions, six earned tiers, extended hold, Aspirant sample, movement, Escape, combat, delay, repair, silent notices and replay")
