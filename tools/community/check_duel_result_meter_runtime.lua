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
    DuelMeterResearch={IsCollecting=function(id)return collecting==id end,EnableAutomatic=function(fn)deliver=fn;return true end},
    CountdownAudio={Stop=function(owner,fade)if fade then fades[#fades+1]={owner=owner,fade=fade,time=now} end end,PlayResult=function()plays=plays+1;return true end}}
assert(loadfile("addon/DuelsReimagined/UI/DuelResult.lua"))("DuelsReimagined",ns)
for _,f in ipairs(frames)do if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f,"PLAYER_LOGIN")end end
assert(listener and deliver)
local R=ns.DuelResult
local function FinishDuel(id,outcome)
    collecting=id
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
busy=true;FinishDuel(6,"lost");Advance(173)
assert(plays==before+3 and not DuelsReimaginedResult:IsShown() and R.GetDiagnosticResources().timers==0)
busy=false;Fire("PLAYER_REGEN_ENABLED")
assert(not DuelsReimaginedResult:IsShown() and plays==before+3,"closed result never replays")
print("Confirmed result separation: PASS (immediate combat banner, late meter handoff, single retry, cancellation, bounded hold)")

-- Trace the real residual-lock guard and expiry using only detached mocks.
ns.Settings.Get=function(k)return k=="duelResultVisual" or k=="duelFinaleCamera" end
local fighting=true
UnitAffectingCombat=function()return fighting end
GetUnitSpeed=function()return 0 end
IsMouselooking=function()return false end
IsMouseButtonDown=function()return false end
GetCameraZoom=function()return 15 end
GetCVar=function()return "90" end
C_AddOns={IsAddOnLoaded=function()return false end}
hooksecurefunc=noop
for _,name in ipairs({"CameraZoomIn","CameraZoomOut","MoveViewLeftStart","MoveViewLeftStop","MoveViewRightStart","MoveViewRightStop","MoveViewUpStart","MoveViewUpStop","MoveViewDownStart","MoveViewDownStop"})do _G[name]=noop end
ns.Motion.Watch=noop
local function TraceHas(step)
    for _,line in ipairs(R.GetCameraTrace())do if line:find(" | "..step.." | ",1,true) then return true end end
    return false
end
busy=true;FinishDuel(7,"lost")
assert(TraceHas("guard_player_combat") and not TraceHas("started"),"trace identifies actual combat gate")
Advance(175)
assert(not TraceHas("grace_expired") and R.GetDiagnosticResources().cameraQueued,"combat wait survives original grace")
Advance(186)
assert(TraceHas("grace_expired") and not TraceHas("started"),"absolute deadline prevents stale camera")
assert(R.GetDiagnosticResources().cameraStatus=="blocked" and not R.GetDiagnosticResources().cameraQueued)
busy=false;fighting=false;Fire("PLAYER_REGEN_ENABLED")
assert(not TraceHas("started"),"trace must not replay expired camera")
local copy=R.GetCameraTrace();assert(#copy<=16 and copy[1]:find(" | lost | result | ",1,true))
copy[1]="tampered";assert(R.GetCameraTrace()[1]~="tampered","trace export is detached")
snapshot={scope="LOCAL",state="idle",challenge={}};listener(snapshot)
-- Match the live failed trace: speed unreadable during combat, regen 6.566s after result.
GetUnitSpeed=function()if busy then return nil end return 0 end
busy=true;fighting=true
local start=now;local cueCount=plays
FinishDuel(8,"lost")
assert(TraceHas("guard_speed_unknown") and not TraceHas("started"))
Advance(start+1.5)
assert(R.GetDiagnosticResources().cameraQueued and R.GetDiagnosticResources().cameraStatus=="idle")
Advance(start+6.566)
busy=false;fighting=false;Fire("PLAYER_REGEN_ENABLED")
assert(TraceHas("started") and R.GetDiagnosticResources().cameraActive and plays==cueCount+1,"late safe release starts camera once")
assert(R.GetDiagnosticResources().cameraStatus=="moving")
snapshot={scope="LOCAL",state="idle",challenge={}};listener(snapshot)
assert(TraceHas("cancel_duel") and TraceHas("interrupted"),"cancellation recorded without replay")
-- A longer fight must retain the card even when its ordinary audio hold ends.
busy=true;fighting=true;start=now;cueCount=plays;local fadeCount=#fades
FinishDuel(9,"lost")
collecting=nil;deliver("unavailable",9,nil)
Advance(start+8)
assert(DuelsReimaginedResult:IsShown() and #fades==fadeCount+1 and R.GetDiagnosticResources().cameraQueued,"bounded camera wait retains card but fades original audio")
Advance(start+9)
busy=false;fighting=false;Fire("PLAYER_REGEN_ENABLED")
assert(TraceHas("started") and plays==cueCount+1,"late camera must not replay audio")
snapshot={scope="LOCAL",state="idle",challenge={}};listener(snapshot)
-- Immediate idle victory and next-result diagnostic reset are unchanged.
FinishDuel(10,"won")
assert(TraceHas("started") and not TraceHas("guard_speed_unknown"),"next result resets trace")
assert(R.GetCameraTrace()[1]:find(" | won | result | ",1,true))
snapshot={scope="LOCAL",state="idle",challenge={}};listener(snapshot)
assert(TraceHas("cancel_duel") and TraceHas("interrupted"))
-- A new duel/combat must cancel a still-waiting result.
busy=true;fighting=true;FinishDuel(11,"lost")
snapshot={scope="LOCAL",state="idle",challenge={}};listener(snapshot)
busy=false;fighting=false;Fire("PLAYER_REGEN_ENABLED");Advance(now+13)
assert(not TraceHas("started") and not R.GetDiagnosticResources().cameraQueued and R.GetDiagnosticResources().timers==0)
print("Camera transition evidence: PASS (absolute combat expiry, observed 6.566s release, bounded card hold, no replay, next-result reset, cancellation)")
