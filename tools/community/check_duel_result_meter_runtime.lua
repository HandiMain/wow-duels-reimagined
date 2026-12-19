-- Exercise the shipped result owner with a clock, frames and meter callback.
-- No game APIs, stored data, camera controls or live combat claims.
local frames={}
local noop=function()end
local methods={}
function methods:SetScript(k,v)self.scripts[k]=v end
function methods:RegisterEvent(e)self.events[e]=true end
function methods:UnregisterEvent(e)self.events[e]=nil end
function methods:SetSize(w,h)self.w=w;self.h=h end
function methods:GetWidth()return self.w or 0 end
function methods:GetHeight()return self.h or 0 end
function methods:GetFrameLevel()return self.level or 1 end
function methods:SetFrameLevel(n)self.level=n end
function methods:SetText(v)self.text=v end
function methods:GetText()return self.text end
function methods:SetAlpha(v)self.alpha=v end
function methods:Show()self.shown=true end
function methods:Hide()local old=self.shown;self.shown=false;if old and self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:SetShown(v)if v then self:Show() else self:Hide() end end
function methods:IsShown()return self.shown end
local function Frame(parent)
    local f=setmetatable({parent=parent,scripts={},events={},shown=true},{__index=function(_,k)return methods[k] or (type(k)=="string" and k:match("^[A-Z]") and noop or nil)end})
    frames[#frames+1]=f;return f
end
function methods:CreateTexture()return Frame(self)end
CreateFrame=function(_,name,p)local f=Frame(p);if name then _G[name]=f end;return f end
UIParent=Frame();UIParent:SetSize(1440,900);UISpecialFrames={}
local now=100;GetTime=function()return now end
local busy=false
InCombatLockdown=function()return busy end
local timers={}
C_Timer={NewTimer=function(delay,fn)local t={at=now+delay,fn=fn};function t:Cancel()self.cancelled=true end;timers[#timers+1]=t;return t end}
local function Advance(to)
    while true do
        local pick
        for _,t in ipairs(timers)do if not t.cancelled and t.at<=to and (not pick or t.at<pick.at) then pick=t end end
        if not pick then break end
        now=pick.at;pick.cancelled=true;pick.fn()
    end
    now=to
end
local listener,deliver,collecting
local snapshot={scope="LOCAL",state="idle"}
local plays,fades=0,{}
local color=setmetatable({}, {__index=function()return {1,1,1,1}end})
local ns={Settings={Get=function(k)return k=="duelResultVisual" or k=="reduceMotion" end},
    Style={color=color,Text=function(p,t)local f=Frame(p);f:SetText(t);return f end,Skin=noop,Plate=noop},
    Chrome={Icon=function(p)return Frame(p)end},
    Client={IsSupported=function()return true end},
    Motion={Stop=noop,Value=function(k,_,to,_,fn)fn(k,to);return true end},
    UpdateNotices={GetBuild=function()return "1.0.0","beta" end},
    CompetitiveLifecycle={GetRematchMode=function(id)if id==1 then return "unranked" end end},
    DuelDetection={GetSnapshot=function()return snapshot end,Subscribe=function(fn)listener=fn;return noop end},
    DuelMeterResearch={IsCollecting=function(id)return collecting==id end,GetPresentationWaitLimit=function()return 21 end,
        EnableAutomatic=function(fn)deliver=fn;return true end},
    CountdownAudio={Stop=function(owner,fade)if fade then fades[#fades+1]={owner=owner,fade=fade,time=now} end end,PlayResult=function()plays=plays+1;return true end}}
assert(loadfile("addon/DuelsReimagined/UI/DuelResult.lua"))("DuelsReimagined",ns)
for _,f in ipairs(frames)do if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f,"PLAYER_LOGIN")end end
assert(listener and deliver)
local R=ns.DuelResult
local function FinishDuel(id,outcome,available)
    if available==false then collecting=nil else collecting=id end
    snapshot={scope="LOCAL",state="idle",last={id=id,kind="standard",reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false,outcome=outcome or "won",endedAt=now,opponent={display="Test opponent"}}}
    listener(snapshot)
end
FinishDuel(1)
assert(DuelsReimaginedResult:IsShown() and plays==1)
local function Seen(value)for _,f in ipairs(frames)do if f.text==value then return true end end end
assert(Seen("Unranked duel"))
assert(R.GetMeterPresentationStatus()=="Banner shown: Collecting... / Collecting... / Collecting...")
Advance(105);collecting=nil
assert(deliver("complete",1,{damage=163560,taken=33455})==true)
assert(R.GetMeterPresentationStatus()=="Banner shown: 163.6K / 33.5K / Not observed")
assert(Seen("Estimated combat totals"),"native estimates must be labeled")
assert(Seen("Damage to opponent"),"recipient-only metric must be labeled explicitly")
assert(plays==1 and DuelsReimaginedResult:IsShown())
Advance(109);assert(DuelsReimaginedResult:IsShown(),"full final reading interval")
assert(#fades==0,"meter extension must not fade the sound on its original deadline")
Advance(111);assert(not DuelsReimaginedResult:IsShown() and R.GetDiagnosticResources().timers==0)
assert(#fades==1 and fades[1].owner=="victory" and fades[1].fade==550 and math.abs(fades[1].time-110.3)<.001)
FinishDuel(2)
assert(R.GetMeterPresentationStatus():find("Collecting",1,true))
assert(not deliver("stale",1,{damage=999}))
assert(R.GetMeterPresentationStatus():find("Collecting",1,true))
collecting=nil;assert(not deliver("unavailable",2,nil))
assert(R.GetMeterPresentationStatus()=="Banner shown: Not observed / Not observed / Not observed")
Advance(120);assert(not DuelsReimaginedResult:IsShown())
print("Duel result meter handoff: PASS (exact-cycle pending, actual label readback, partial totals, stale callback rejected, no replay, final hold and cleanup)")

assert(#fades==2 and fades[2].owner=="victory")
FinishDuel(3)
snapshot={scope="LOCAL",state="idle",challenge={}}
listener(snapshot);assert(not DuelsReimaginedResult:IsShown())
Advance(130);assert(#fades==2,"cancelled result must not trigger delayed fade")

-- Ordinary confirmed result banners are cosmetic and immediate in combat.
-- Meter data is still asynchronous and bound to the exact result cycle.
local function Fire(event)
    for _,f in ipairs(frames)do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f,event) end end
end
local before=plays
busy=true;FinishDuel(4,"lost")
assert(R.GetDiagnosticResources().presentationStatus=="displayed")
assert(DuelsReimaginedResult:IsShown() and plays==before+1 and Seen("DEFEAT"))
Advance(136)
assert(DuelsReimaginedResult:IsShown(),"collecting banner remains visible")
Fire("PLAYER_REGEN_ENABLED");busy=false;Advance(136.2)
assert(DuelsReimaginedResult:IsShown() and plays==before+1,"combat wake must not replay result")
Advance(141);collecting=nil
assert(deliver("complete",4,{damage=58294})==true,"meter collected after prolonged combat reaches visible banner")
assert(R.GetMeterPresentationStatus()=="Banner shown: 58.3K / Not observed / Not observed")
Advance(147);assert(not DuelsReimaginedResult:IsShown() and R.GetDiagnosticResources().timers==0)
busy=true;FinishDuel(5,"lost");Fire("PLAYER_REGEN_ENABLED")
snapshot={scope="LOCAL",state="idle",challenge={}}
listener(snapshot);busy=false;Fire("PLAYER_REGEN_ENABLED");Advance(160)
assert(plays==before+2 and R.GetDiagnosticResources().timers==0 and not DuelsReimaginedResult:IsShown())
busy=true;FinishDuel(6,"lost");Advance(175)
assert(plays==before+3 and DuelsReimaginedResult:IsShown(),"visible throughout bounded recovery")
busy=false;Fire("PLAYER_REGEN_ENABLED")
Advance(181.1)
assert(DuelsReimaginedResult:IsShown() and R.GetMeterPresentationStatus()=="Banner shown: Not observed / Not observed / Not observed")
assert(not deliver("too late",6,{damage=999}),"watchdog finalizes exact cycle")
Advance(187)
assert(plays==before+3 and not DuelsReimaginedResult:IsShown() and R.GetDiagnosticResources().timers==0)
Fire("PLAYER_REGEN_ENABLED")
assert(not DuelsReimaginedResult:IsShown() and plays==before+3,"closed result never replays")
print("Confirmed result separation: PASS (immediate combat banner, late meter handoff, single retry, cancellation, bounded hold)")

-- A fresh result must not need any world-camera or movement API. Even a
-- stationary/moving distinction that cannot be read in combat is irrelevant.
ns.Settings.Get=function(k)return k=="duelResultVisual" or k=="duelFinaleCamera" end
local forbiddenCalls=0
local function Forbidden()forbiddenCalls=forbiddenCalls+1;error("retired camera API called")end
for _,name in ipairs({"GetUnitSpeed","IsMouselooking","IsMouseButtonDown","GetCameraZoom","CameraZoomIn","CameraZoomOut","MoveViewLeftStart","MoveViewLeftStop","MoveViewRightStart","MoveViewRightStop","MoveViewUpStart","MoveViewUpStop","MoveViewDownStart","MoveViewDownStop","hooksecurefunc"})do _G[name]=Forbidden end
ns.Motion.Watch=Forbidden
local start=now;local cueCount=plays
busy=true;FinishDuel(7,"lost")
assert(DuelsReimaginedResult:IsShown() and plays==cueCount+1,"defeat immediately visible in lingering combat")
Advance(start+6.566)
busy=false;Fire("PLAYER_REGEN_ENABLED")
assert(DuelsReimaginedResult:IsShown() and plays==cueCount+1,"late combat release must not replay result")
collecting=nil;assert(deliver("complete",7,{taken=33455})==true)
Advance(now+6)
assert(not DuelsReimaginedResult:IsShown() and R.GetDiagnosticResources().timers==0)
assert(forbiddenCalls==0,"result does not access retired camera APIs")
for _,f in ipairs(frames)do
    assert(not f.events.UNIT_FLAGS and not f.events.PLAYER_STARTED_MOVING and not f.events.PLAYER_STOPPED_MOVING)
end
local res=R.GetDiagnosticResources()
assert(res.cameraActive==nil and res.cameraQueued==nil and res.cameraStatus==nil and res.movementEvents==nil)
assert(R.CameraAvailable==nil and R.CameraCompatibility==nil and R.GetCameraTrace==nil)
-- Unavailable collectors never show a pending label or extend the banner.
local noMeter=now
FinishDuel(8,"won",false)
assert(R.GetMeterPresentationStatus()=="Banner shown: Not observed / Not observed / Not observed")
Advance(noMeter+5.4)
assert(not DuelsReimaginedResult:IsShown())
-- Confirm a late failure resolves visibly without waiting for watchdog.
local failed=now
FinishDuel(9,"lost");Advance(failed+12)
assert(DuelsReimaginedResult:IsShown() and R.GetMeterPresentationStatus():find("Collecting",1,true))
collecting=nil;assert(not deliver("unavailable",9,nil))
assert(R.GetMeterPresentationStatus()=="Banner shown: Not observed / Not observed / Not observed")
Advance(failed+16);assert(DuelsReimaginedResult:IsShown())
Advance(failed+18);assert(not DuelsReimaginedResult:IsShown())
print("Result meter recovery: PASS (no collector, late failure, watchdog, no stale update)")
-- World Studio sample returns only after natural visual completion.
local completed,cancelled=0,0
ns.OptionsPreview={WorldPreviewFinished=function(owner)assert(owner=="result");completed=completed+1 end,
    WorldPreviewCancelled=function(owner)assert(owner=="result");cancelled=cancelled+1 end}
assert(R.Preview("won",true,true))
Advance(now+6)
assert(completed==1 and cancelled==0)
assert(R.Preview("lost",true,true))
assert(R.CancelPreview());Advance(now+6)
assert(completed==1 and cancelled==1 and R.GetDiagnosticResources().timers==0 and forbiddenCalls==0)
print("Result-only presentation: PASS (no world-camera APIs, delayed combat release, preserved meter/audio, preview completion/cancel, cleanup)")

-- Peer settlement normally completes after the original result hold. Keep
-- exactly the same banner, then show the committed signed delta once.
local rankCycle,rankState,rankDeadline=10,"pending",now+12
ns.CompetitiveLifecycle.GetResultRating=function(id)
    if id==rankCycle then return rankState,rankState=="confirmed" and -91 or nil,909,rankDeadline end
end
ns.Settings.Get=function(k)return k=="duelResultVisual" or k=="reduceMotion" end
start=now;cueCount=plays
FinishDuel(10,"lost",false)
assert(Seen("Previous result pending"))
Advance(start+6)
assert(DuelsReimaginedResult:IsShown() and R.GetWidgetResultHold(10))
Advance(start+12);rankState="confirmed";R.Refresh()
assert(Seen("-91 Rating") and plays==cueCount+1 and R.GetWidgetResultHold(10))
Advance(start+14);assert(DuelsReimaginedResult:IsShown())
Advance(start+16);assert(not DuelsReimaginedResult:IsShown() and not R.GetWidgetResultHold(10))
rankCycle,rankState,rankDeadline=11,"pending",now+12
start=now;FinishDuel(11,"won",false)
Advance(start+6);assert(DuelsReimaginedResult:IsShown())
Advance(start+12);rankState="unconfirmed";R.Refresh()
assert(Seen("Rating not confirmed"));Advance(start+16);assert(not DuelsReimaginedResult:IsShown())
rankCycle,rankState,rankDeadline=12,"pending",now+12
start=now;FinishDuel(12,"won",false)
Advance(start+14);assert(not DuelsReimaginedResult:IsShown(),"missing settlement callback is bounded")
print("Ranked result: PASS (delayed signed delta, one sound, exact-cycle hold, failed confirmation, bounded watchdog)")

-- Exercise the production lifecycle's commit-to-presentation boundary with
-- isolated mock replay rows. This is not peer exchange or a rating formula.
do
    local committed=true
    local row={id="exact-match",season=1,winner="Player-1-A",loser="Player-2-B",
        gain=100,loss=91,winnerAfter=1100,loserAfter=909}
    local replay={season=1,changes={row}}
    local store={CommitPeerNode=function()return committed,"fixture" end,CurrentPeerSchedule=function()return {season=1}end}
    local isolated={CompetitiveStorage=store}
    assert(loadfile("addon/DuelsReimagined/Core/CompetitiveLifecycle.lua"))("DuelsReimagined",isolated)
    local L=isolated.CompetitiveLifecycle
    local function Up(fn,want,value,set)
        for i=1,255 do
            local k,v=debug.getupvalue(fn,i)
            if not k then break end
            if k==want then
                if set then debug.setupvalue(fn,i,value) end
                return v
            end
        end
        error("missing fixture upvalue: "..want)
    end
    local commit=Up(Up(L.Initialize,"ReceiveResult"),"CommitNode")
    local node={ReplaySeasonPeer=function()return replay end}
    Up(L.GetResultRating,"lastRematchID",17,true)
    Up(L.GetResultRating,"lastRematchMode","ranked",true)
    local identity={cycle=17,matchID=row.id,me=row.winner,peer=row.loser}
    Up(L.GetResultRating,"lastRankPresentation",identity,true)
    Up(L.GetResultRating,"match",{cycle=17,phase="settling",deadline=12},true)
    assert(L.GetResultRating(17)=="pending" and L.GetResultRating(16)==nil)
    Up(L.GetResultRating,"match",nil,true)
    Up(commit,"node",node,true)
    assert(L.GetResultRating(17)=="unconfirmed")
    assert(commit())
    local state,delta,rating=L.GetResultRating(17)
    assert(state=="confirmed" and delta==100 and rating==1100)
    identity.me,identity.peer=row.loser,row.winner
    assert(commit());state,delta,rating=L.GetResultRating(17)
    assert(state=="confirmed" and delta==-91 and rating==909)
    replay.changes={{id="other-match",season=1,winner=row.winner,loser=row.loser,gain=99,winnerAfter=1099}}
    assert(commit() and L.GetResultRating(17)=="unconfirmed")
    replay.changes={row};committed=false
    assert(not commit() and L.GetResultRating(17)=="unconfirmed")
    assert(L.GetResultRating(18)==nil)
end
print("Committed rating readback: PASS (exact canonical match, both signs, pending, unrelated cycle, refused commit)")
