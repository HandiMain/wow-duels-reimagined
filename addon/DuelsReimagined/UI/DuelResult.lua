local _,ns=...
-- Local result presentation only. No gameplay decisions, persistence,
-- combat-log interpretation or peer/rating writes.
local R={};ns.DuelResult=R
local S,Style,M=ns.Settings,ns.Style,ns.Motion
local C=Style.color
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local W,H=800,345
local root,edge,card,crest,heading,subtitle,meta,rank,detail,strip,statValues
local scene,background,stripSkin,parts
local Clear,ResolveVisibleCombat
local seriesScore,seriesCaption,seriesGlow
local lastSeriesKey
local timer,combatRetry,unsubscribe,pending,current,tracked,deadline
local lastSeen,visibleProgress=0,0
local vignettePulse=false
local animation={}
local sampleStats={124600,37200,18900}
local statTargets,statsSettled
local lastMeterPaint="No live meter presentation observed"
local presentationStatus="not_observed"
local function Presentation(data,status)
    if data and data.live and data.auditCycle==lastSeen then presentationStatus=status end
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if type(issecretvalue)=="function" then
        local safe,secret=pcall(issecretvalue,v)
        if not safe or secret then return nil end
    end
    return v
end
local function Number(n)
    return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge
end
local function Now() local n=Read(GetTime);return Number(n) and n or nil end
local function Idle() return Read(InCombatLockdown)==false end

-- One optional camera owner, local to the confirmed result consumer.
-- Native controls only. Zoom is measured; yaw and pitch are estimates of
-- commands sent, NOT measured camera angles. Never write CVars or saved views.
local camera={key={},active=false,own=false,status="idle",trace={}}
-- Latest confirmed ordinary result only; no saved data or free-form strings.
-- Log transitions, not motion frames. Preserve the opening observation.
function R.TraceCamera(step,data)
    if not camera.traceCycle then return end
    data=data or current or pending
    if data then
        if not data.live or data.auditCycle~=camera.traceCycle then return end
    elseif not camera.active or camera.liveCycle~=camera.traceCycle then return end
    if camera.traceLast==step or camera.traceSeq>=1000000 then return end
    local function Flag(v) return type(v)=="boolean" and tostring(v) or "unknown" end
    local t=Now()
    local elapsed=t and camera.traceAt and math.min(60000,math.max(0,math.floor((t-camera.traceAt)*1000+.5))) or 0
    local speed=Read(GetUnitSpeed,"player")
    local moving=Number(speed) and Flag(speed~=0) or "unknown"
    local a,b,c=Read(IsMouselooking),Read(IsMouseButtonDown,"LeftButton"),Read(IsMouseButtonDown,"RightButton")
    local mouse="unknown"
    if a==true or b==true or c==true then mouse="true"
    elseif a==false and b==false and c==false then mouse="false" end
    camera.traceLast=step;camera.traceSeq=camera.traceSeq+1
    local row=table.concat({"Camera trace",camera.traceSeq,elapsed,camera.traceOutcome,step,
        Flag(Read(InCombatLockdown)),Flag(Read(UnitAffectingCombat,"player")),moving,mouse}," | ")
    if #camera.trace>=16 then table.remove(camera.trace,2) end
    camera.trace[#camera.trace+1]=row
end
function R.GetCameraTrace()
    local rows={}
    for i,v in ipairs(camera.trace)do rows[i]=v end
    return rows
end
local events
local movementEvents={}
local combatFlagEvent=false
-- Grace waits and owned camera restoration share the same two wake events.
-- No movement subscriptions are needed for ordinary result cards.
local function SyncMovementEvents()
    if not events then return end
    local want=camera.active or (pending and pending.cameraGraceUntil~=nil) or (current and current.cameraGraceUntil~=nil)
    for _,event in ipairs({"PLAYER_STARTED_MOVING","PLAYER_STOPPED_MOVING"})do
        if want and not movementEvents[event] then
            local ok,result=pcall(events.RegisterEvent,events,event)
            if ok and result~=false then movementEvents[event]=true end
        elseif not want and movementEvents[event] then
            events:UnregisterEvent(event);movementEvents[event]=nil
        end
    end
    -- Only a fresh visible knockout may wait for the readable player
    -- combat flag. Release this event on start, expiry or cancellation.
    local watch=current and current.combatBanner and current.cameraAwaitingCombat
    if watch and not combatFlagEvent then
        local ok,result=pcall(events.RegisterEvent,events,"UNIT_FLAGS")
        combatFlagEvent=ok and result~=false
    elseif not watch and combatFlagEvent then
        events:UnregisterEvent("UNIT_FLAGS");combatFlagEvent=false
    end
end
local studioReturnPending
local function MaybeStudioReturn()
    if not studioReturnPending or camera.active or current and current.worldPreview or pending and pending.worldPreview then return end
    studioReturnPending=nil
    if ns.OptionsPreview and ns.OptionsPreview.WorldPreviewFinished then
        ns.OptionsPreview.WorldPreviewFinished("result")
    end
end
local axes={
    yaw={positive="MoveViewLeft",negative="MoveViewRight",cvar="cameraYawMoveSpeed"},
    pitch={positive="MoveViewUp",negative="MoveViewDown",cvar="cameraPitchMoveSpeed"},
}
-- The guard and its explanatory projection use the same fixed candidates.
-- A loaded addon is a conservative overlap, not evidence of an actual clash.
function R.CameraCompatibility()
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(loaded)~="function" then return "unknown","none" end
    for _,name in ipairs({"DynamicCam","Cinematic","CameraPlus","ActionCam"}) do
        local state=Read(loaded,name)
        if state==true then return "protected",name end
        if state~=false then return "unknown",name end
    end
    return "clear","none"
end
local function CameraConflict()
    return R.CameraCompatibility()~="clear"
end
local function AxisSpeed(kind)
    local v=Read(C_CVar and C_CVar.GetCVar or GetCVar,axes[kind].cvar)
    local n=(type(v)=="string" or type(v)=="number") and tonumber(v)
    return Number(n) and n>=1 and n<=720 and n or nil
end
function R.CameraAvailable()
    if CameraConflict() then return false,"Another camera addon is active or camera availability cannot be checked." end
    if type(GetCameraZoom)~="function" or type(CameraZoomIn)~="function" or type(CameraZoomOut)~="function"
        or type(GetUnitSpeed)~="function" or type(IsMouselooking)~="function"
        or type(IsMouseButtonDown)~="function" or type(hooksecurefunc)~="function" or not M.Watch then
        return false,"Camera controls are unavailable on this client."
    end
    for kind,a in pairs(axes) do
        if not AxisSpeed(kind) or type(_G[a.positive.."Start"])~="function" or type(_G[a.positive.."Stop"])~="function"
            or type(_G[a.negative.."Start"])~="function" or type(_G[a.negative.."Stop"])~="function" then
            return false,"Camera controls are unavailable on this client."
        end
    end
    return true
end
local function CameraInputHeld()
    return Read(IsMouselooking)~=false or Read(IsMouseButtonDown,"LeftButton")~=false
        or Read(IsMouseButtonDown,"RightButton")~=false
end
local function CameraSafe(allowMoving,allowMouse,residualCycle)
    local speed=Read(GetUnitSpeed,"player")
    if not Number(speed) then R.TraceCamera("guard_speed_unknown");return false end
    if not allowMoving and speed~=0 then R.TraceCamera("guard_moving");return false end
    if not allowMouse and CameraInputHeld() then R.TraceCamera("guard_mouse");return false end
    if CameraConflict() then R.TraceCamera("guard_conflict");return false end
    if ns.EditMode and ns.EditMode.IsActive() then R.TraceCamera("guard_edit");return false end
    local D=ns.DuelDetection
    local cycle=residualCycle or (camera.active and camera.residualCycle)
    if cycle then
        -- These native zoom/view controls are cosmetic, not protected
        -- actions. Permit only a readable non-fighting player on the
        -- exact confirmed result, even if lockdown has not caught up.
        -- Never assume a secret or unavailable combat flag is false.
        local lockdown=Read(InCombatLockdown)
        if type(lockdown)~="boolean" then R.TraceCamera("guard_combat_unknown");return false end
        if Read(UnitAffectingCombat,"player")~=false then R.TraceCamera("guard_player_combat");return false end
        local snap=Read(D.GetSnapshot)
        local valid=snap and snap.scope=="LOCAL" and snap.state=="idle" and not snap.active and not snap.challenge
            and snap.last and snap.last.id==cycle and snap.last.reason=="matching_result_and_finish"
            and snap.last.outcomeObserved==true and snap.last.finishObserved==true and snap.last.resultObserved==true
            and snap.last.conflict==false and (snap.last.outcome=="won" or snap.last.outcome=="lost")
        if not valid then R.TraceCamera("guard_cycle") end
        return valid
    end
    if not Idle() then R.TraceCamera("guard_lockdown");return false end
    if D.IsIdleForPresentation then
        local valid=Read(D.IsIdleForPresentation)==true
        if not valid then R.TraceCamera("guard_duel_busy") end
        return valid
    end
    local snap=Read(D.GetSnapshot)
    local valid=snap and snap.state=="idle" and not snap.active and not snap.challenge
    if not valid then R.TraceCamera("guard_duel_busy") end
    return valid
end
local function CameraCall(fn,...)
    if type(fn)~="function" then return false end
    camera.own=true
    local ok=pcall(fn,...)
    camera.own=false
    if not ok then R.TraceCamera("native_failed") end
    return ok
end
local function TrackAxis(t)
    local motor=camera.motor
    if motor and Number(t) then
        local dt=math.max(0,t-motor.at)
        camera[motor.kind]=camera[motor.kind]+motor.rate*dt
        motor.at=t
    end
end
local function StopAxis(t,external)
    local motor=camera.motor
    if not motor then return true end
    TrackAxis(t);camera.motor=nil
    -- A post-hook for the same directional input must not stop the player's
    -- newly started movement. Every other owned motor is explicitly stopped.
    if external==motor.direction.."Start" or external==motor.direction.."Stop" then return true end
    return CameraCall(_G[motor.direction.."Stop"])
end
local function MoveAxis(kind,target,t,limit)
    TrackAxis(t)
    local err=target-camera[kind]
    local motor=camera.motor
    if math.abs(err)<=1.25 then return StopAxis(t) end
    local a=axes[kind]
    local direction=err>0 and a.positive or a.negative
    -- Hold the native motor for the entire sweep. Reissuing Start to change
    -- speed can restart the game's interpolation and look like key taps.
    if motor and motor.kind==kind and motor.direction==direction then return true end
    if motor and not StopAxis(t) then return false end
    local native=AxisSpeed(kind)
    if not native then return false end
    local magnitude=math.min(limit,math.max(4,math.abs(err)*2))
    if not CameraCall(_G[direction.."Start"],magnitude/native) then
        CameraCall(_G[direction.."Stop"]);return false
    end
    camera.motor={kind=kind,direction=direction,rate=err>0 and magnitude or -magnitude,at=t}
    return true
end
local function ZoomToward(target,z,t)
    -- Keep only a small amount of unobserved travel in flight. Feed the
    -- camera along the moving shot, rather than waiting at each intermediate
    -- distance. Actual zoom can differ from requested travel.
    local moved=z-camera.zoomSample
    local pending=camera.zoomPending
    if moved*pending>0 then
        pending=(pending>0 and 1 or -1)*math.max(0,math.abs(pending)-math.abs(moved))
    elseif math.abs(moved)>.025 and moved*pending<0 then
        pending=0
    end
    camera.zoomSample=z
    -- Reconcile native commands that finished short (or were clamped).
    if t-camera.lastMotion>=.20 and t-camera.lastRequest>=.20 then pending=0 end
    camera.zoomPending=pending
    local err=target-z
    if math.abs(err)<=.07 or t-camera.lastRequest<.030 then return true end
    local sign=err>0 and 1 or -1
    -- Do not fight already queued movement or build up a large native target.
    if pending*sign<0 then return true end
    local remaining=math.abs(err)-math.abs(pending)
    local budget=.60-math.abs(pending)
    local amount=math.min(.30,budget,remaining,math.abs(err)*.30)
    if amount<.025 then return true end
    camera.lastRequest=t
    if not CameraCall(sign>0 and CameraZoomOut or CameraZoomIn,amount) then return false end
    camera.zoomPending=pending+sign*amount
    return true
end
local function EndCamera(reason,external)
    if not camera.active then return end
    if not StopAxis(Now(),external) then reason="restore_failed" end
    R.TraceCamera(reason)
    camera.active=false;camera.original=nil;camera.started=nil;camera.residualCycle=nil;camera.liveCycle=nil
    camera.restoreAt=nil;camera.status=reason
    SyncMovementEvents();M.Stop(camera.key)
    MaybeStudioReturn()
end
local function StopCamera(restore,reason,external)
    if not camera.active then return end
    if not restore then EndCamera(reason or "interrupted",external);return end
    local t=Now()
    if not t or not CameraSafe(camera.movementYield,camera.movementYield) then EndCamera("restore_unsafe");return end
    if camera.restoreAt then return end
    if not StopAxis(t) then EndCamera("restore_failed");return end
    -- Keep the shared watch alive until measured zoom is stable at its saved
    -- value and our estimated motor displacement has been reversed, or timeout.
    camera.restoreAt=t;camera.returnZoom=Read(GetCameraZoom)
    if not Number(camera.returnZoom) then EndCamera("restore_unsafe");return end
    camera.status="restoring";camera.stableSince=nil
    R.TraceCamera("restore_started")
    camera.recoverySample=nil;camera.recoveryAmount=nil;camera.angularFailed=false
    camera.recoveryLimit=math.min(12,math.max(6,math.abs(camera.original-camera.returnZoom)/2.5+4))
end
-- Walking relinquishes artistic rotation immediately, but does not mean
-- the player chose a different zoom. Only restore the saved distance.
-- Explicit camera input, combat and a new duel still relinquish all control.
local function YieldMovement(external)
    if not camera.active or camera.movementYield then return end
    camera.movementYield=true
    R.TraceCamera("input_movement")
    if not CameraSafe(true,true) then EndCamera("interrupted",external);return end
    -- Mouse steering and native motor stops can accompany character movement.
    -- Keep the saved distance; never reverse yaw while the player steers.
    if not StopAxis(Now(),external) then EndCamera("restore_failed");return end
    StopCamera(true)
end
local movementInputs={MoveForwardStart=true,MoveBackwardStart=true,
    StrafeLeftStart=true,StrafeRightStart=true,TurnLeftStart=true,TurnRightStart=true,
    JumpOrAscendStart=true,ToggleAutoRun=true,MouselookStart=true,
    CameraOrSelectOrMoveStart=true,TurnOrActionStart=true,
    MoveViewLeftStart=true,MoveViewRightStart=true,MoveViewUpStart=true,MoveViewDownStart=true,
    MoveViewLeftStop=true,MoveViewRightStop=true,MoveViewUpStop=true,MoveViewDownStop=true}
local function CameraHooks()
    if camera.hooked then return true end
    if camera.hookFailed then return false end
    for _,name in ipairs({"CameraZoomIn","CameraZoomOut","MouselookStart","MoveViewLeftStart",
        "MoveViewRightStart","MoveViewUpStart","MoveViewDownStart","MoveViewLeftStop",
        "MoveViewRightStop","MoveViewUpStop","MoveViewDownStop","CameraOrSelectOrMoveStart",
        "SetView","ResetView","NextView","PrevView","TurnLeftStart","TurnRightStart",
        "MoveForwardStart","MoveBackwardStart","StrafeLeftStart","StrafeRightStart",
        "JumpOrAscendStart","ToggleAutoRun","TurnOrActionStart"}) do
        if type(_G[name])=="function" then
            local observed=name
            if not pcall(hooksecurefunc,name,function()
                if camera.active and not camera.own then
                    if movementInputs[observed] then YieldMovement(observed)
                    else R.TraceCamera("input_camera");StopCamera(false,nil,observed) end
                end
            end) then camera.hookFailed=true;return false end
        end
    end
    camera.hooked=true
    return true
end
local function SmoothCamera(p)
    p=math.max(0,math.min(1,p));return p*p*(3-2*p)
end
-- Recovery has its own settling phase. A native request may be accepted
-- without moving the view. If the measured distance stalls, retry a larger
-- bounded correction rather than feeding the same tiny request forever.
local function RecoverZoom(z,t)
    local elapsed=t-camera.restoreAt
    local duration=camera.movementYield and .8 or 2
    if elapsed<duration then
        local target=camera.returnZoom+(camera.original-camera.returnZoom)*SmoothCamera(elapsed/duration)
        return ZoomToward(target,z,t)
    end
    local err=camera.original-z
    if math.abs(err)<=.15 then return true end
    if t-camera.lastRequest<.25 or t-camera.lastMotion<.18 then return true end
    camera.zoomPending=0;camera.zoomSample=z
    camera.lastRequest=t
    local amount=math.min(3,math.max(.15,math.abs(err)*.55))
    if camera.recoverySample and math.abs(z-camera.recoverySample)<.025 then
        amount=math.min(3,math.max(amount,camera.recoveryAmount*1.6))
    end
    camera.recoverySample=z;camera.recoveryAmount=amount
    return CameraCall(err>0 and CameraZoomOut or CameraZoomIn,amount)
end
local function WatchCamera()
    if not camera.active then return false end
    local t=Now()
    if not t or not CameraSafe(true,true) then EndCamera("restore_unsafe");return false end
    local speed=Read(GetUnitSpeed,"player")
    if not Number(speed) then EndCamera("restore_unsafe");return false end
    local held=CameraInputHeld()
    if (speed>0 or held) and not camera.movementYield then YieldMovement() end
    if not camera.active then return false end
    -- Preserve the saved distance while mouse steering; resume once released.
    if held and camera.movementYield then
        camera.pausedAt=camera.pausedAt or t
        if t-camera.pausedAt>15 then EndCamera("restore_unsafe");return false end
        return true
    elseif camera.pausedAt then
        local pause=t-camera.pausedAt
        if camera.restoreAt then camera.restoreAt=camera.restoreAt+pause end
        camera.pausedAt=nil;camera.stableSince=nil
    end
    local z=Read(GetCameraZoom)
    if not Number(z) or z<0 or z>50 then EndCamera("restore_unsafe");return false end
    if math.abs(z-camera.lastZoom)>.025 then camera.lastMotion=t;camera.stableSince=nil end
    camera.lastZoom=z
    TrackAxis(t)
    if math.abs(z-camera.original)>=.18 then
        if not camera.observed then R.TraceCamera("zoom_observed") end
        camera.observed=true
    end
    if S.Get("reduceMotion") or S.Get("duelFinaleCamera")~=true then StopCamera(true) end
    if not camera.active then return false end
    local elapsed=t-camera.started
    if not camera.restoreAt and elapsed>=1.45 and not camera.observed then EndCamera("blocked");return false end
    if not camera.restoreAt and elapsed>=3.65 then StopCamera(true) end
    if not camera.active then return false end
    if camera.restoreAt then
        -- Reverse yaw first, then pitch. The estimates cannot detect camera
        -- clipping, pitch limits or auto-follow, so never certify actual angles.
        local ok=true
        if not camera.angularFailed and not camera.movementYield then
            if math.abs(camera.yaw)>1.25 then ok=MoveAxis("yaw",0,t,40)
            elseif math.abs(camera.pitch)>1.25 then ok=MoveAxis("pitch",0,t,22)
            else ok=StopAxis(t) end
            if not ok then
                StopAxis(t);camera.angularFailed=true
            end
        end
        -- A failed angular return must not cancel distance recovery.
        if not RecoverZoom(z,t) then EndCamera("restore_failed");return false end
        local anglesDone=camera.movementYield or camera.angularFailed or (math.abs(camera.yaw)<=1.25 and math.abs(camera.pitch)<=1.25)
        local duration=camera.movementYield and .8 or 2
        if t-camera.restoreAt>=duration and not camera.motor and anglesDone
            and math.abs(z-camera.original)<=.15 and t-camera.lastMotion>=.25 and t-camera.lastRequest>=.25 then
            camera.stableSince=camera.stableSince or t
            if t-camera.stableSince>=.2 then EndCamera(camera.angularFailed and "restore_failed" or "finished");return false end
        else camera.stableSince=nil end
        if t-camera.restoreAt>=camera.recoveryLimit then EndCamera("restore_failed");return false end
        return true
    end
    -- Start a held yaw sweep alongside the first inward movement. Native
    -- pitch blocks yaw on some clients; omit the separate tilt beat so the
    -- finale is a single spiral rather than a zoom/tilt/turn handoff.
    local push=SmoothCamera((elapsed+.15)/2.35)
    local target=camera.original+(camera.close-camera.original)*push
    if not camera.win then
        target=target+(camera.original*.72-camera.close)*SmoothCamera((elapsed-2.0)/1.65)
    end
    if not ZoomToward(target,z,t) then StopCamera(true);return camera.active end
    local ok=MoveAxis("yaw",camera.win and 95 or -72,t,camera.win and 30 or 23)
    if not ok then StopCamera(true);return camera.active end
    camera.status=camera.observed and "observed" or "moving"
    return true
end
-- The failed watch has already been retired. Make at most one attempt to
-- return through the existing guarded recovery path; never start a second
-- camera driver or take control after combat/manual input.
local function CameraFailure()
    if not camera.active then return end
    R.TraceCamera("driver_failed")
    if not camera.failureRecovery then
        camera.failureRecovery=true
        local ok=pcall(StopCamera,true)
        if ok and not camera.active then return end
        if ok and camera.restoreAt then
            M.Watch(camera.key,1/30,WatchCamera,"Cinematic Camera",CameraFailure)
            if M.HasActive(camera.key) then return end
        end
    end
    -- If the recovery path itself failed, stop only our known held motor.
    -- Do not issue speculative zoom/rotation commands or certify restoration.
    local motor=camera.motor
    camera.motor=nil
    if motor then
        local direction=motor.direction
        if direction=="MoveViewLeft" or direction=="MoveViewRight"
            or direction=="MoveViewUp" or direction=="MoveViewDown" then
            CameraCall(_G[direction.."Stop"])
        end
    end
    EndCamera("restore_failed")
end
local function WantsCamera(data)
    return S.Get("duelFinaleCamera")==true and not S.Get("reduceMotion")
        and not camera.active and not data.cameraDelayed and not data.series
        and not data.tournament and not data.privateTournament
        and (data.live or data.worldPreview==true)
        and (data.outcome=="won" or data.outcome=="lost") and R.CameraAvailable()==true
end
local function StartCamera(data)
    R.TraceCamera("start_attempt",data)
    if S.Get("duelFinaleCamera")~=true then R.TraceCamera("disabled",data);return false,"Cinematic camera is disabled." end
    if S.Get("reduceMotion") then R.TraceCamera("reduce_motion",data);return false,"Disable Reduce motion to use the cinematic camera." end
    local ready,why=R.CameraAvailable()
    if not ready then R.TraceCamera("api_unavailable",data);return false,why end
    local residualCycle=data.combatBanner and not Idle() and data.auditCycle or nil
    if camera.active or not CameraSafe(nil,nil,residualCycle) or data.cameraDelayed or data.series or data.tournament or data.privateTournament
        or (not data.live and not data.preview) or (data.outcome~="won" and data.outcome~="lost") then R.TraceCamera("start_rejected",data);return false,"Camera requires a fresh result while stationary and out of combat." end
    local original,t=Read(GetCameraZoom),Now()
    if not Number(original) or original<3 or original>40 or not t or not CameraHooks() then
        R.TraceCamera("zoom_or_hooks",data)
        return false,"Camera zoom or input hooks are unavailable."
    end
    camera.active=true;camera.original=original;camera.started=t;camera.failureRecovery=false;camera.residualCycle=residualCycle
    camera.liveCycle=data.live and data.auditCycle or nil
    R.TraceCamera("started",data)
    camera.win=data.outcome=="won";camera.close=math.max(2.5,original*(camera.win and .34 or .43))
    camera.yaw=0;camera.pitch=0;camera.motor=nil;camera.restoreAt=nil;camera.stableSince=nil
    camera.status="moving";camera.observed=false;camera.lastZoom=original;camera.movementYield=false;camera.pausedAt=nil
    camera.zoomSample=original;camera.zoomPending=0
    camera.lastRequest=t-1;camera.lastMotion=t-1
    SyncMovementEvents();M.Watch(camera.key,1/30,WatchCamera,"Cinematic Camera",CameraFailure)
    return true,"Camera preview started."
end
local function Label(parent,value,size,w,h,y,color,role)
    local t=Style.Text(parent,Tr(value),size,color or C.text,false,role)
    t:SetSize(w,h);t:SetPoint("TOP",parent,"TOP",0,y)
    t:SetJustifyH("CENTER");t:SetWordWrap(false)
    if Style.ConstrainText then Style.ConstrainText(t,w,h,10) end
    return t
end
local function BuildResultScene(root)
    local scene,background,card,crest,heading,subtitle,seriesScore,seriesCaption,seriesGlow,meta,rank,detail,strip,stripSkin,statValues
    -- Scene and its cosmetic effect layer sit below every label and stat.
    scene=CreateFrame("Frame",nil,root);scene:SetAllPoints(root);scene:EnableMouse(false)
    -- Painted ornaments extend 35 pixels above the live result content.
    if scene.SetClipsChildren then scene:SetClipsChildren(false) end
    background=scene:CreateTexture(nil,"BACKGROUND");background:SetSize(W,230)
    background:SetPoint("TOP",scene,"TOP",0,-45)
    card=CreateFrame("Frame",nil,root);card:SetAllPoints(root);card:EnableMouse(false)
    card:SetFrameLevel(scene:GetFrameLevel()+3)
    background:SetTexture(MEDIA.."DuelResultBanner.tga")
    if ns.Chrome.Sharp then ns.Chrome.Sharp(background) end
    crest=ns.Chrome.Icon(card,"Hall");crest:SetSize(64,64);crest:SetPoint("TOP",card,"TOP",0,-1)
    heading=Label(card,"VICTORY",48,590,58,-74,C.pale,"display")
    subtitle=Label(card,"",21,600,36,-133,C.text)
    -- Separate score text and a feathered accent share the default result.
    seriesScore=Label(card,"",66,440,82,-157,C.pale,"display");seriesScore:Hide()
    seriesCaption=Label(card,"",15,590,26,-244,C.muted);seriesCaption:Hide()
    seriesGlow=scene:CreateTexture(nil,"ARTWORK")
    seriesGlow:SetTexture(MEDIA.."ProfileEffectGlow.tga");seriesGlow:SetBlendMode("ADD")
    seriesGlow:SetSize(480,128);seriesGlow:SetPoint("TOP",scene,"TOP",0,-142);seriesGlow:Hide()
    local metaRow=CreateFrame("Frame",nil,card)
    metaRow:SetSize(490,38);metaRow:SetPoint("TOP",card,"TOP",0,-172)
    meta=Style.Text(metaRow,"",15,C.pale);meta:SetSize(238,30);meta:SetPoint("LEFT")
    meta:SetJustifyH("CENTER");meta:SetWordWrap(false)
    rank=CreateFrame("Frame",nil,metaRow);rank:SetSize(236,29);rank:SetPoint("RIGHT")
    Style.Skin(rank,C.nav,{corner=10,edge=C.goldDim,shine=.26,shade=.24,rim=.9})
    rank.label=Label(rank,"Rating not confirmed",14,224,26,-1,C.pale)
    detail=Label(card,"",14,610,28,-214,C.muted)
    strip=CreateFrame("Frame",nil,card);strip:SetSize(540,60);strip:SetPoint("TOP",card,"TOP",0,-279)
    strip:EnableMouse(false)
    -- Classic and tournament results retain the original stat surround.
    -- A child at the strip's own level follows the original strip fade.
    stripSkin=CreateFrame("Frame",nil,strip);stripSkin:SetAllPoints(strip)
    stripSkin:SetFrameLevel(strip:GetFrameLevel());stripSkin:EnableMouse(false)
    Style.Skin(stripSkin,C.nav,{corner=13,edge=C.goldDim,shine=.32,shade=.26,rim=.95})
    Style.Plate(stripSkin,"shellCopper",{corner=13,layer="BORDER",sublevel=4})
    -- Transparent gold artwork: crossed swords, shield, healing pulse.
    local icons={{0,.5,0,.5},{.5,1,0,.5},{0,.5,.5,1}}
    local labels={"Damage done","Damage taken","Healing done"}
    statValues={}
    for i=1,3 do
        local cell=CreateFrame("Frame",nil,strip)
        cell:SetSize(176,52);cell:SetPoint("LEFT",strip,"LEFT",6+(i-1)*176,0)
        local icon=cell:CreateTexture(nil,"ARTWORK");icon:SetSize(34,34);icon:SetPoint("LEFT",cell,"LEFT",7,0)
        icon:SetTexture(MEDIA.."DuelResultStatIcons.tga");icon:SetTexCoord(unpack(icons[i]))
        if ns.Chrome.Sharp then ns.Chrome.Sharp(icon) end
        local name=Style.Text(cell,Tr(labels[i]),11,C.muted);name:SetSize(128,18);name:SetPoint("TOPLEFT",cell,"TOPLEFT",45,-7)
        local value=Style.Text(cell,Tr("Not observed"),15,C.text);value:SetSize(128,23);value:SetPoint("TOPLEFT",cell,"TOPLEFT",45,-25)
        statValues[i]=value
        if i>1 then
            local rule=cell:CreateTexture(nil,"ARTWORK");rule:SetColorTexture(.55,.37,.16,.58)
            rule:SetSize(1,34);rule:SetPoint("LEFT",cell,"LEFT",0,0)
        end
    end
    return {scene=scene,background=background,card=card,crest=crest,heading=heading,subtitle=subtitle,seriesScore=seriesScore,seriesCaption=seriesCaption,seriesGlow=seriesGlow,meta=meta,rank=rank,detail=detail,strip=strip,stripSkin=stripSkin,statValues=statValues}
end
-- Existing art at its original resting size/position. Motion is limited
-- to the reveal and exit and shares the existing result animation clock.
local function ResultPose(p,v)
    local reduced=S.Get("reduceMotion")==true
    local q=reduced and 1 or 1-(1-v)^3
    local offset=1-q
    p.background:SetSize(W*(.89+.11*q),230*(.89+.11*q))
    p.crest:SetSize(64*(.76+.24*q),64*(.76+.24*q))
    p.heading:ClearAllPoints();p.heading:SetPoint("TOP",p.card,"TOP",0,-74+24*offset)
    p.subtitle:ClearAllPoints();p.subtitle:SetPoint("TOP",p.card,"TOP",0,-133-14*offset)
end
-- An independent result scene shares the original artwork, text and stat layout.
function R.CreateEmbedded(parent,layoutOnly)
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetSize(W,H);frame:EnableMouse(false)
    local vignette=frame:CreateTexture(nil,"BACKGROUND")
    vignette:SetPoint("TOPLEFT",parent,"TOPLEFT",1,-1);vignette:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-1,1)
    vignette:SetTexture(MEDIA.."DuelResultVignette.tga");vignette:SetBlendMode("ADD")
    local p=BuildResultScene(frame)
    local lastWin,lastMode,lastLocale
    function frame.Paint(outcome,progress,mode)
        local win=outcome~="lost"
        local L=ns.Localization
        local locale=L and L.GetLocale and L.GetLocale()
        -- Sample content is independent of animation progress. Keep dynamic
        -- appearance and preference reads below on their original path.
        if win~=lastWin or mode~=lastMode or locale~=lastLocale then
            p.heading:SetText(Tr(win and "VICTORY" or "DEFEAT"))
            p.subtitle:SetText(Fmt(win and "You defeated %s" or "You were defeated by %s","Thornblade"))
            p.meta:SetText(Fmt("Duel duration: %02d:%02d",0,28))
            p.rank.label:SetText(mode=="unranked" and Tr("Unranked") or mode=="showdown" and Tr("Showdown round · Unranked") or Fmt("%+d Rating",win and 10 or -9))
            p.detail:SetText(Tr("PREVIEW  •  SAMPLE DATA"))
            for j,v in ipairs(p.statValues) do v:SetText(string.format("%.1fK",sampleStats[j]/1000)) end
            lastWin,lastMode,lastLocale=win,mode,locale
        end
        p.heading:SetTextColor(1,win and .79 or .53,win and .37 or .42)
        vignette:SetVertexColor(win and .95 or .66,win and .58 or .09,win and .14 or .07,.11)
        vignette:SetShown(not layoutOnly and S.Get("duelResultVignette")==true)
        ResultPose(p,progress or 1)
        p.card:SetAlpha(progress or 1)
        p.scene:SetAlpha(progress or 1)
    end
    return frame
end
local function Build()
    if root then return end
    edge=CreateFrame("Frame","DuelsReimaginedResultVignette",UIParent)
    edge:SetAllPoints(UIParent);edge:SetFrameStrata("LOW");edge:EnableMouse(false);edge:Hide()
    local tex=edge:CreateTexture(nil,"BACKGROUND")
    tex:SetAllPoints(edge);tex:SetTexture(MEDIA.."DuelResultVignette.tga")
    if ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
    edge.texture=tex
    root=CreateFrame("Frame","DuelsReimaginedResult",UIParent)
    root:SetSize(W,H);root:SetFrameStrata("FULLSCREEN_DIALOG");root:EnableMouse(false);root:Hide()
    parts=BuildResultScene(root)
    if type(UISpecialFrames)=="table" then
        table.insert(UISpecialFrames,"DuelsReimaginedResult")
        root:SetScript("OnHide",function()if current then Clear(true) end end)
    end
    scene,background,card,crest,heading,subtitle,seriesScore,seriesCaption,seriesGlow,meta,rank,detail,strip,stripSkin,statValues=parts.scene,parts.background,parts.card,parts.crest,parts.heading,parts.subtitle,parts.seriesScore,parts.seriesCaption,parts.seriesGlow,parts.meta,parts.rank,parts.detail,parts.strip,parts.stripSkin,parts.statValues
    if ns.DiagnosticAudit then
        ns.DiagnosticAudit.RegisterUIRoot("Duel Result",root)
        ns.DiagnosticAudit.RegisterUIRoot("Duel Result Vignette",edge)
    end
end
local function CancelTimer()
    if timer then timer:Cancel();timer=nil end
end
local function CancelCombatRetry()
    if combatRetry then combatRetry:Cancel();combatRetry=nil end
end
-- The result owner supplies the reservation; notifications retain their queue.
local function WakeNotifications(hold)
    if ns.Notifications and ns.Notifications.PresentationChanged then ns.Notifications.PresentationChanged(hold) end
end
Clear=function(restoreCamera,nextData,completed)
    local prior=current or pending
    if prior and prior~=nextData and completed~=true then R.TraceCamera("result_clear",prior) end
    if prior and prior~=nextData and not prior.revealed and presentationStatus~="expired" and presentationStatus~="failed" then
        Presentation(prior,"cancelled")
    end
    local endedStudio=prior and prior.worldPreview and prior~=nextData
    -- Cancellation must revoke the return before camera cleanup can finish.
    if completed~=true and (endedStudio or studioReturnPending) then
        studioReturnPending=nil
        if ns.OptionsPreview and ns.OptionsPreview.WorldPreviewCancelled then
            ns.OptionsPreview.WorldPreviewCancelled("result")
        end
    end
    StopCamera(restoreCamera==true)
    local held=(pending and pending.live) or (current and current.live)
    CancelTimer();CancelCombatRetry();pending=nil;current=nil;visibleProgress=0;vignettePulse=false
    SyncMovementEvents()
    M.Stop(animation);statTargets=nil;statsSettled=false
    if ns.CountdownAudio then
        ns.CountdownAudio.Stop("resultPreview")
        if held then ns.CountdownAudio.Stop("victory");ns.CountdownAudio.Stop("defeat") end
    end
    if root then root:Hide();edge:SetAlpha(0);edge:Hide() end
    if held then WakeNotifications(false) end
    if endedStudio and completed==true then studioReturnPending=true;MaybeStudioReturn() end
end
local function Finish()
    local done=current and current.finish
    Clear(true,nil,true)
    if done then done() end
end
local function Arm(seconds,fn)
    CancelTimer()
    if not C_Timer or type(C_Timer.NewTimer)~="function" then Clear();return end
    local armed
    armed=C_Timer.NewTimer(seconds,function()if timer~=armed then return end;timer=nil;fn()end)
    timer=armed
end
local function Layout()
    if not root then return end
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if not Number(w) or not Number(h) or w<=0 or h<=0 then return end
    local x,y,scale,saved
    if S.GetVisualLayout then x,y,scale,saved=S.GetVisualLayout("duelResult")end
    if saved then
        x,y,scale=S.ClampVisualLayout(x,y,scale,w,h,W,H)
        if not x then return end
        root:SetScale(scale);root:ClearAllPoints()
        root:SetPoint("CENTER",UIParent,"BOTTOMLEFT",w*x/scale,h*y/scale)
    else
        scale=math.min(1,w*.84/W,h*.6/H)
        root:SetScale(scale);root:ClearAllPoints()
        root:SetPoint("TOP",UIParent,"TOP",0,-h*(current and (current.tournament or current.privateTournament) and .20 or .09)/scale)
    end
end
-- Without a saved override, preserve the original automatic positioning.
function R.DefaultLayout()
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if not Number(w) or not Number(h) or w<=0 or h<=0 then return .5,.74,1 end
    local scale=math.min(1,w*.84/W,h*.6/H)
    return .5,.91-H*scale/(2*h),scale
end
function R.LayoutSize()return W,H end
-- Use the existing reveal progress as the only pulse clock. The pulse
-- is consumed once, so the hold, exit and setting refresh cannot replay it.
local function PaintVignette()
    if not edge then return end
    if not current or current.edgeSuppressed or not S.Get("duelResultVignette") then
        vignettePulse=false;edge:SetAlpha(0);return
    end
    local win=current.outcome=="won" or current.outcome=="they_fled"
    local p=visibleProgress
    -- Preserve the original persistent vignette throughout the result.
    -- The optional entrance accent settles to this same opacity.
    local resting=.28
    if S.Get("reduceMotion") or not vignettePulse or p>=1 then
        vignettePulse=false;edge:SetAlpha(resting*p);return
    end
    -- Rise to one bounded peak, then smoothly settle into the original
    -- vignette. The existing reveal/exit clock owns all opacity changes.
    local peak=.32
    local intensity=win and .52 or .38
    local u=p<=peak and p/peak or (1-p)/(1-peak)
    u=math.max(0,math.min(1,u))
    local envelope=u*u*(3-2*u)
    edge:SetAlpha(p<=peak and intensity*envelope or resting+(intensity-resting)*envelope)
end

-- Only Studio samples are animated. Beta meter-session values are shown
-- separately after bounded recovery, without altering the observed result.
local function PaintStats(p)
    if not statTargets or statsSettled then return end
    local fraction=S.Get("reduceMotion") and 1 or math.max(0,math.min(1,(p-.34)/.66))
    for i,value in ipairs(statTargets) do
        local n=math.floor(value*fraction+.5)
        statValues[i]:SetText(n>=1000 and string.format("%.1fK",n/1000) or tostring(n))
    end
    statsSettled=fraction>=1
end
local function RefreshRankLabel(data)
    if not data or not data.live or data.series or data.privateTournament or data.tournament then return end
    local L=ns.CompetitiveLifecycle
    if not data.unranked and L and L.GetRematchMode and L.GetRematchMode(data.auditCycle)=="unranked" then
        data.unranked=true;rank.label:SetText(Tr("Unranked duel"))
    end
end
local function Progress(v)
    local p=math.max(0,math.min(1,v))
    visibleProgress=p
    ResultPose(parts,p)
    root:SetAlpha(p)
    crest:SetAlpha(math.min(1,p*1.8))
    heading:SetAlpha(math.min(1,p*1.6))
    subtitle:SetAlpha(math.max(0,math.min(1,(p-.12)*1.7)))
    strip:SetAlpha(math.max(0,math.min(1,(p-.34)*1.6)))
    PaintVignette()
    PaintStats(p)
    RefreshRankLabel(current)
    if current and current.live and not current.revealed and p>=1 then
        current.revealed=true;Presentation(current,"displayed")
    end
    if current and current.series then
        local scoreAlpha=math.max(0,math.min(1,(p-.20)*2.1))
        seriesScore:SetAlpha(scoreAlpha)
        seriesCaption:SetAlpha(scoreAlpha)
        seriesGlow:SetAlpha(.24*scoreAlpha)
    end
end
local function PaintMeterTotals(data)
    if not data.live or data.series or data.privateTournament or data.tournament then return end
    local totals=data.meterTotals
    if totals then detail:SetText(Tr("Estimated combat totals"))
    elseif data.meterCollecting then detail:SetText(Tr("Calculating results..."))
    else detail:SetText(Tr("Locally observed result")) end
    for i,key in ipairs({"damage","taken","healing"}) do
        local n=totals and totals[key]
        local value=Number(n) and n>=0 and (n>=1000 and string.format("%.1fK",n/1000) or tostring(n))
            or Tr(data.meterCollecting and "Collecting..." or "Not observed")
        statValues[i]:SetText(value)
    end
end
-- Read back the live font strings, not just the callback return value.
-- No identity, raw API data or persistence.
local function ObserveMeterPaint(data)
    if not data.live or data.series or data.privateTournament or data.tournament then return end
    local values={}
    for i=1,3 do
        local v=Read(statValues[i].GetText,statValues[i])
        values[i]=type(v)=="string" and v or "unavailable"
    end
    lastMeterPaint=(root:IsShown() and "Banner shown" or "Banner hidden")..": "..table.concat(values," / ")
end
function R.GetMeterPresentationStatus()return lastMeterPaint end
local function FadeResultSound(data)
    if current~=data or not data.soundOwner then return end
    local owner=data.soundOwner;data.soundOwner=nil
    if ns.CountdownAudio then ns.CountdownAudio.Stop(owner,550) end
end
-- Cosmetic frames are independent of protected gameplay actions. Only
-- the confirmed ordinary live result may reveal during known lockdown.
local function HoldResult(data,seconds)
    data.exiting=false
    local t=Now();data.holdUntil=t and t+seconds or nil
    Arm(seconds,function()
        local now=Now()
        -- A confirmed combat result may still be waiting for readable state.
        -- Keep the existing card only until its bounded camera deadline.
        -- Fade the original cue at its ordinary hold boundary, never replay it.
        if current==data and data.cameraAwaitingCombat and data.cameraStartUntil
            and now and now<data.cameraStartUntil then
            FadeResultSound(data)
            HoldResult(data,data.cameraStartUntil-now)
            return
        end
        data.exiting=true
        if data.cameraAwaitingCombat then
            R.TraceCamera(now and data.cameraStartUntil and now>=data.cameraStartUntil and "grace_expired" or "wait_cancelled",data)
            if not camera.active then camera.status="blocked" end
        end
        data.cameraGraceUntil=nil;data.cameraAwaitingCombat=nil
        CancelCombatRetry();SyncMovementEvents()
        FadeResultSound(data)
        M.Value(animation,1,0,.55,function(_,p)
            Progress(p)
            if p<=0 then Finish() end
        end,"Duel Result Effects",function()if current==data then Clear(true)end end)
    end)
end
local function Show(data)
    if not data.live and R.BlocksNotifications() then return false,"Wait for the duel result to finish." end
    if not S.Get("duelResultVisual") or (not Idle() and not data.combatBanner) then return false end
    Clear(true,data);Build();current=data;Layout()
    if data.live then
        data.edgeSuppressed=ns.DuelBoundaryUI and Read(ns.DuelBoundaryUI.IsWarningVisible)==true or false
        WakeNotifications(true)
    end
    local win=data.outcome=="won" or data.outcome=="they_fled"
    heading:SetText(Tr(data.series and (win and "SERIES VICTORY" or "SERIES DEFEAT") or data.champion and "CHAMPION" or data.spectated and "MATCH WINNER" or win and "VICTORY" or "DEFEAT"))
    if win then heading:SetTextColor(1,.79,.37);edge.texture:SetVertexColor(.95,.58,.14)
    else heading:SetTextColor(1,.53,.42);edge.texture:SetVertexColor(.66,.09,.07) end
    local opponent=data.opponent or Tr("your opponent")
    if data.series then subtitle:SetText(Fmt("Showdown complete  ·  %s",opponent))
    elseif data.champion then subtitle:SetText(Fmt("%s wins the tournament",data.champion))
    elseif data.spectated then subtitle:SetText(Fmt("%s defeated %s",data.winnerName or Tr("Winner"),opponent))
    elseif data.outcome=="they_fled" then subtitle:SetText(Fmt("%s retreated",opponent))
    elseif data.outcome=="fled" then subtitle:SetText(Fmt("You retreated from %s",opponent))
    else subtitle:SetText(Fmt(win and "You defeated %s" or "You were defeated by %s",opponent)) end
    local series=data.series==true
    meta:SetShown(not series);rank:SetShown(not series);detail:SetShown(not series);strip:SetShown(not series)
    seriesScore:SetShown(series);seriesCaption:SetShown(series);seriesGlow:SetShown(series)
    if series then
        local gold=win and "|cffffd987" or "|cffe28c83"
        seriesScore:SetText(gold..data.score.."|r  |cffb9a17c:|r  |cffd1c9bc"..data.opponentScore.."|r")
        seriesCaption:SetText(Fmt(data.preview and "BEST OF %d  ·  UNRANKED  ·  SIMULATED" or "BEST OF %d  ·  UNRANKED",data.bestOf))
        seriesGlow:SetVertexColor(win and 1 or .85,win and .63 or .12,win and .18 or .07,1)
    end
    local duration=data.duration
    meta:SetText(duration and Fmt("Duel duration: %02d:%02d",math.floor(duration/60),math.floor(duration%60)) or Tr("Duration not observed"))
    if data.privateTournament then
        rank.label:SetText(Tr("Tournament result"))
        detail:SetText(Tr("PRIVATE TEST  •  Awaiting organizer confirmation"))
    elseif data.tournament then
        rank.label:SetText(Fmt("Series: %d - %d",data.score,data.opponentScore))
        detail:SetText(Fmt("LOCAL TEST  •  %s",Tr(data.champion and "Tournament complete" or data.spectated and (data.complete and "Series complete" or "Tournament game") or data.complete and (data.advanced and "Series won" or "Series lost") or "Tournament game")))
    else
        rank.label:SetText(data.preview and Fmt("%+d Rating",win and 10 or -9) or Tr("Rating not confirmed"))
        detail:SetText(Tr(data.preview and "PREVIEW  •  SAMPLE DATA" or "Locally observed result"))
    end
    statTargets=data.preview and not data.tournament and not series and sampleStats or nil
    statsSettled=false
    for i,v in ipairs(statValues) do v:SetText(Tr("Not observed")) end
    data.meterCollecting=data.live and not data.privateTournament and not series and not data.meterFinished
        and ns.DuelMeterResearch and ns.DuelMeterResearch.IsCollecting(data.auditCycle) or false
    PaintMeterTotals(data)
    vignettePulse=S.Get("duelResultVignette")==true and not S.Get("reduceMotion")
    root:Show();edge:SetShown(S.Get("duelResultVignette")==true and not data.edgeSuppressed)
    if data.live and data.auditCycle and ns.EventAudit then pcall(ns.EventAudit.Display,data.auditCycle) end
    Progress(0)
    local cameraStarted,cameraWhy
    if not data.combatBanner or data.cameraAwaitingCombat then cameraStarted,cameraWhy=StartCamera(data) end
    if cameraStarted then data.cameraAwaitingCombat=nil end
    if ns.CountdownAudio and data.audible~=false then
        local cue=win and "victory" or "defeat"
        if ns.CountdownAudio.PlayResult(win and "victory" or "defeat",not data.live,true) then
            data.soundOwner=data.live and cue or "resultPreview"
        end
    end
    -- One reveal, one hold, one exit on the existing shared driver.
    local function FailedResult()
        if current==data then
            if not data.revealed then Presentation(data,"failed") end
            Clear(true)
        end
    end
    if M.Value(animation,0,1,.68,function(_,p)Progress(p)end,"Duel Result Effects",FailedResult)==false then
        if not data.revealed then Presentation(data,"failed") end
        return false
    end
    ObserveMeterPaint(data)
    HoldResult(data,data.series and 3.2 or data.meterCollecting and 7.5 or 5.3)
    return true,data.worldPreview and Tr(cameraWhy or "Camera controls are unavailable on this client.") or nil,cameraStarted
end
-- Idle moving results and previews retain their existing grace. Ordinary
-- confirmed knockouts in lockdown show immediately. Their camera may wait
-- for readable combat release, but only within the absolute live result limit.
local CAMERA_GRACE=1.5
local RESULT_DEFER_LIMIT=5
local LIVE_COMBAT_DEFER_LIMIT=12
local function PendingValid(data)
    if not S.Get("duelResultVisual") or not ns.Client.IsSupported()
        or (ns.EditMode and ns.EditMode.IsActive()) then return false end
    local snap=Read(ns.DuelDetection.GetSnapshot)
    if not snap or snap.scope~="LOCAL" or snap.state~="idle" or snap.active or snap.challenge then return false end
    if data.live and (not snap.last or snap.last.id~=data.auditCycle) then return false end
    return true
end
local function ResolvePending(regen)
    local data=pending
    if not data then return end
    local t=Now()
    if not t or not PendingValid(data) then Clear();return end
    local idle=Idle()
    if t>data.presentationUntil+.25 or (t>=data.presentationUntil and not idle) then
        Presentation(data,"expired");Clear();return
    end
    -- Combat lockdown can outlast the duel. Reserve the existing camera
    -- grace for the moment the confirmed result can actually be shown.
    -- The original presentation deadline remains the absolute limit.
    if idle and data.cameraAwaitingCombat then
        data.cameraAwaitingCombat=nil
        if WantsCamera(data) and not CameraSafe() and t<data.presentationUntil then
            data.cameraGraceUntil=math.min(t+CAMERA_GRACE,data.presentationUntil)
            SyncMovementEvents();Arm(data.cameraGraceUntil-t,ResolvePending)
            return
        end
    end
    if data.cameraGraceUntil then
        if not WantsCamera(data) or t>=data.cameraGraceUntil then
            R.TraceCamera(t>=data.cameraGraceUntil and "grace_expired" or "wait_cancelled",data)
            if not camera.active then camera.status="blocked" end
            data.cameraGraceUntil=nil;data.cameraDelayed=true;SyncMovementEvents()
        elseif CameraSafe() then
            data.cameraGraceUntil=nil
            Show(data);return
        else
            -- Existing grace timer remains armed; movement/combat events
            -- may try again without extending the deadline.
            return
        end
    end
    if idle then
        if not Show(data) and pending==data then Presentation(data,"failed");Clear() end
    else
        -- Combat-end events can precede a readable idle flag. Retry once,
        -- then wait for the original deadline, never a permanent ticker.
        local remaining=data.presentationUntil-t
        Arm(regen==true and math.min(.15,remaining) or remaining,ResolvePending)
    end
end
local function PresentOrDefer(data)
    if not data.live and R.BlocksNotifications() then return false,"Wait for the duel result to finish." end
    local wants=WantsCamera(data)
    R.TraceCamera(wants and "request" or "not_requested",data)
    local idle=Idle()
    if data.live and not data.privateTournament and not data.series and not data.tournament
        and (data.outcome=="won" or data.outcome=="lost") and Read(InCombatLockdown)==true then
        data.combatBanner=true
        local t=Now()
        data.cameraStartUntil=t and math.min(t,data.endedAt or t)+LIVE_COMBAT_DEFER_LIMIT or nil
        data.cameraAwaitingCombat=wants and t~=nil and t<data.cameraStartUntil or false
        local accepted,why,started=Show(data)
        if accepted then ResolveVisibleCombat(false) end
        return accepted,why,started
    end
    if idle and (not wants or CameraSafe()) then return Show(data) end
    local t=Now()
    if not t or not C_Timer or type(C_Timer.NewTimer)~="function" then
        if idle then data.cameraDelayed=true;return Show(data) end
        return false
    end
    Clear();pending=data
    data.presentationUntil=t+(data.live and not idle and LIVE_COMBAT_DEFER_LIMIT or RESULT_DEFER_LIMIT)
    if data.live then Presentation(data,"queued");WakeNotifications(true) end
    if wants then
        if data.live and not idle then
            data.cameraAwaitingCombat=true
        else
            data.cameraGraceUntil=t+CAMERA_GRACE
            SyncMovementEvents();Arm(CAMERA_GRACE,ResolvePending)
            return true,data.worldPreview and Tr("Waiting briefly for you to stop moving.") or nil,false
        end
    else
        data.cameraDelayed=true
    end
    Arm(data.presentationUntil-t,ResolvePending)
    return true
end
-- A confirmed visible knockout may acquire the camera once, within the
-- absolute combat-release window. The short stationary grace begins at
-- readable idle; never extend the original absolute deadline.
ResolveVisibleCombat=function(regen)
    local data=current
    if not data or data.exiting or not (data.combatBanner or data.cameraAwaitingCombat or data.cameraGraceUntil) then return end
    if not PendingValid(data) or not root or not root:IsShown() then return end
    local t=Now();if not t then return end
    local function Wake(seconds)
        CancelCombatRetry()
        if C_Timer and type(C_Timer.NewTimer)=="function" then
            local armed
            armed=C_Timer.NewTimer(seconds,function()
                if combatRetry~=armed then return end
                combatRetry=nil
                if current==data then ResolveVisibleCombat(false) end
            end)
            combatRetry=armed
        end
    end
    local idle=Idle()
    local released=idle and data.combatBanner
    if released then
        data.combatBanner=nil
        if data.cameraAwaitingCombat and data.cameraStartUntil then
            data.cameraStartUntil=math.min(data.cameraStartUntil,t+CAMERA_GRACE)
        end
        if data.meterCollecting then HoldResult(data,7.5) end
    end
    if not data.cameraAwaitingCombat or not WantsCamera(data) or not data.cameraStartUntil or t>=data.cameraStartUntil then
        if data.cameraAwaitingCombat then
            R.TraceCamera(data.cameraStartUntil and t>=data.cameraStartUntil and "grace_expired" or "wait_cancelled",data)
            if not camera.active then camera.status="blocked" end
        end
        data.cameraAwaitingCombat=nil;data.cameraGraceUntil=nil
        CancelCombatRetry();SyncMovementEvents()
        -- Meter hold needs the same one-shot early-regen retry even if
        -- the camera has expired or was disabled.
        if regen and not idle and data.combatBanner and not data.combatRetried then
            data.combatRetried=true;Wake(.15)
        end
        return
    end
    local residual=data.combatBanner and data.auditCycle or nil
    if CameraSafe(nil,nil,residual) then
        data.cameraAwaitingCombat=nil;data.cameraGraceUntil=nil;CancelCombatRetry()
        local started=StartCamera(data)
        if not started and not camera.active then camera.status="blocked" end
        SyncMovementEvents()
        if started and data.holdUntil and data.holdUntil<t+5.3 then HoldResult(data,5.3) end
        if regen and not idle and data.combatBanner and not data.combatRetried then
            data.combatRetried=true;Wake(.15)
        end
        return
    end
    -- UNIT_FLAGS and regen can wake a stationary player without a poller.
    -- Movement wakes are only needed once the player is actually clear.
    if idle or (residual and Read(UnitAffectingCombat,"player")==false) then
        data.cameraGraceUntil=data.cameraStartUntil
    else data.cameraGraceUntil=nil end
    SyncMovementEvents()
    local remaining=data.cameraStartUntil-t
    if regen and not data.combatRetried and not idle then
        data.combatRetried=true;Wake(math.min(.15,remaining))
    elseif released or not combatRetry then Wake(remaining) end
end
local function CaptureDuration(s)
    local a=s.active
    if not a then return end
    if tracked~=a.id then tracked=a.id;deadline=nil end
    if s.reason=="countdown_observed" and Number(a.countdown) and a.countdown>=0 and a.countdown<=10 then
        local e=s.trace and s.trace[#s.trace]
        if e and e.cycle==a.id and e.reason=="countdown_observed" and Number(e.time) then
            local start=e.time+a.countdown
            deadline=deadline and math.min(deadline,start) or start
        end
    end
end
-- Pure eligibility is shared with the notification gate. Detector listeners
-- run in unspecified order, so an eligible unconsumed result reserves its
-- presentation even before this owner's own Receive callback executes.
local function Eligible(s)
    local l=s and s.last
    if not s or s.scope~="LOCAL" or s.state~="idle" or s.active or s.challenge
        or not S.Get("duelResultVisual") or not l or not Number(l.id)
        or l.duelMode=="showdown" or (l.kind~="standard" and l.kind~="unclassified")
        or l.reason~="matching_result_and_finish" or l.outcomeObserved~=true
        or l.finishObserved~=true or l.resultObserved~=true or l.conflict~=false
        or (l.outcome~="won" and l.outcome~="lost" and l.outcome~="fled" and l.outcome~="they_fled") then return nil end
    local n=Now()
    if not n or not Number(l.endedAt) or n-l.endedAt>2 or l.endedAt>n+.1 then return nil end
    return l
end
function R.GetEventExpectation(r)
    if not unsubscribe then return false end
    return Eligible({scope="LOCAL",state="idle",last=r})~=nil
end
function R.BlocksNotifications()
    if not unsubscribe or not S.Get("duelResultVisual") then return false end
    local s=ns.DuelDetection.GetSnapshot()
    if not s or s.state~="idle" or s.active or s.challenge then return false end
    if (pending and pending.live) or (current and current.live) then return true end
    local l=Eligible(s)
    return l~=nil and l.id>lastSeen
end
local function Receive(s)
    if s.scope~="LOCAL" then return end
    if s.challenge or s.active then
        if current or pending then R.TraceCamera("cancel_duel");Clear() end
        if s.active then CaptureDuration(s) end
        return
    end
    local l=s.last
    if not l or not Number(l.id) or l.id<=lastSeen then return end
    lastSeen=l.id
    camera.trace={};camera.traceCycle=nil;camera.traceLast=nil;camera.traceSeq=0
    if not camera.active then camera.status="idle" end
    local start=tracked==l.id and deadline or nil
    tracked,deadline=nil,nil
    -- Series results are shown only after the Showdown engine confirms both observations.
    if not Eligible(s) then presentationStatus="not_eligible";return end
    presentationStatus="detected"
    local opponent=l.opponent and l.opponent.display
    if type(opponent)~="string" or #opponent>128 or #opponent==0 then opponent=nil end
    local duration=start and l.endedAt>=start and l.endedAt-start or nil
    local data={live=true,outcome=l.outcome,opponent=opponent,duration=duration,privateTournament=l.duelMode=="tournament",auditCycle=l.id,endedAt=l.endedAt}
    if not data.privateTournament and (l.outcome=="won" or l.outcome=="lost") then
        camera.traceCycle=l.id;camera.traceOutcome=l.outcome;camera.traceAt=l.endedAt
        R.TraceCamera("result",data)
    end
    local audit=ns.EventAudit
    if audit then pcall(audit.Mark,l.id,"result","attempted") end
    local accepted=PresentOrDefer(data)
    if accepted and audit then pcall(audit.Mark,l.id,"result","completed") end
    if not accepted and presentationStatus=="detected" then Presentation(data,"failed") end
end
-- The single meter owner supplies only the exact active result cycle.
-- This is temporary session evidence, not persisted duel statistics.
local function MeterResult(_,cycle,totals)
    local data=current or pending
    if not data or not data.live or data.auditCycle~=cycle or data.privateTournament or data.series then return false,"matching result unavailable" end
    data.meterFinished=true;data.meterCollecting=false;data.meterTotals=totals
    if pending==data then return false,"queued for deferred banner" end
    if current~=data or not root or not root:IsShown() then return false,"result no longer visible" end
    if not totals then PaintMeterTotals(data);ObserveMeterPaint(data);return false,"no eligible totals" end
    -- A late update may arrive during the exit animation. Stop that
    -- animation before extending the hold, without replaying camera/audio.
    M.Stop(animation);Progress(1)
    PaintMeterTotals(data);ObserveMeterPaint(data)
    -- Keep the normal full reading interval AFTER the final numbers arrive.
    HoldResult(data,5.3)
    return true
end
function R.Preview(outcome,audible,worldPreview)
    if R.BlocksNotifications() then return false,"Wait for the duel result to finish." end
    if not ns.Client.IsSupported() or not Idle() then return false,"Finish combat first" end
    local snap=ns.DuelDetection.GetSnapshot()
    if snap.state~="idle" or snap.challenge or snap.active then return false,"Finish your duel first" end
    if ns.EditMode and ns.EditMode.IsActive() then return false,"Exit Edit Mode first" end
    if not S.Get("duelResultVisual") then return false,"Enable the duel result first" end
    if ns.DuelCountdown then ns.DuelCountdown.CancelCinematicPreview() end
    local data={preview=true,outcome=outcome=="lost" and "lost" or "won",opponent="Thornblade",duration=28,audible=audible,worldPreview=worldPreview==true}
    if data.worldPreview then return PresentOrDefer(data) end
    return Show(data)
end
function R.CancelPreview()
    if (pending and pending.preview) or (current and current.preview and not current.series) then Clear(true);return true end
    return false
end
-- A series finale never trusts a caller-supplied live score. Read the
-- completed, mutually committed engine snapshot and verify its round totals.
local function SeriesData(s,preview,finish)
    if type(s)~="table" or s.state~="complete" or s.rankEligible~=false
        or (s.bestOf~=3 and s.bestOf~=5) or type(s.peer)~="table"
        or type(s.peer.name)~="string" or #s.peer.name==0 or #s.peer.name>128
        or not Number(s.score) or not Number(s.opponentScore)
        or s.score~=math.floor(s.score) or s.opponentScore~=math.floor(s.opponentScore)
        or s.score<0 or s.opponentScore<0 or type(s.rounds)~="table" then return nil end
    local needed=(s.bestOf+1)/2
    if not ((s.score==needed and s.opponentScore<needed) or (s.opponentScore==needed and s.score<needed)) then return nil end
    if #s.rounds~=s.score+s.opponentScore then return nil end
    local won,lost=0,0
    for _,row in ipairs(s.rounds) do
        if type(row)~="table" then return nil end
        if row.outcome=="won" then won=won+1 elseif row.outcome=="lost" then lost=lost+1 else return nil end
    end
    if won~=s.score or lost~=s.opponentScore then return nil end
    return {series=true,preview=preview,outcome=won==needed and "won" or "lost",
        opponent=s.peer.name,score=won,opponentScore=lost,bestOf=s.bestOf,finish=finish}
end
local function SeriesIdle()
    local snap=ns.DuelDetection.GetSnapshot()
    return Idle() and ns.Client.IsSupported() and snap and snap.state=="idle" and not snap.active and not snap.challenge
        and not (ns.EditMode and ns.EditMode.IsActive())
end
function R.PreviewShowdownFinale(outcome,best,finish)
    if not SeriesIdle() or (best~=3 and best~=5) or (outcome~="won" and outcome~="lost") then return false end
    local needed=(best+1)/2
    local rounds={}
    for i=1,needed+1 do rounds[i]={outcome=i==2 and (outcome=="won" and "lost" or "won") or outcome} end
    local data=SeriesData({state="complete",rankEligible=false,bestOf=best,peer={name="Gåsens"},
        score=outcome=="won" and needed or 1,opponentScore=outcome=="won" and 1 or needed,rounds=rounds},true,finish)
    return data and Show(data) or false
end
function R.ShowShowdownFinale(finish)
    local L=ns.ShowdownSession
    if not SeriesIdle() or not L or not L.IsEnabled() then return false end
    local s=L.GetSnapshot()
    if not s or s.scope~="SHOWDOWN" or type(s.id)~="string" or type(s.peer)~="table"
        or type(s.peer.guid)~="string" then return false end
    local key=s.id..":"..s.peer.guid
    if lastSeriesKey==key then return false end
    local data=SeriesData(s,false,finish)
    if not data then return false end
    data.live=true
    if not Show(data) then return false end
    lastSeriesKey=key
    return true
end
function R.IsShowdownFinaleVisible() return current~=nil and current.series==true and root and root:IsShown() end
function R.CancelShowdownFinale() if current and current.series then Clear() end end
function R.ClearTournamentPreview()
    if current and current.tournament then Clear() end
end
function R.ShowTournamentPreview(data)
    if type(data)~="table" or data.scope~="SIMULATED" or not Idle() or not ns.Client.IsSupported() then return false end
    local s=ns.DuelDetection.GetSnapshot()
    if not s or s.state~="idle" or s.active or s.challenge or ns.EditMode and ns.EditMode.IsActive() then return false end
    if (data.outcome~="won" and data.outcome~="lost") or type(data.opponent)~="string" or
        not Number(data.score) or not Number(data.opponentScore) or data.score<0 or data.opponentScore<0 or data.score>3 or data.opponentScore>3 then return false end
    return Show({tournament=true,outcome=data.outcome,opponent=data.opponent,score=data.score,opponentScore=data.opponentScore,
        complete=data.complete==true,advanced=data.advanced==true,spectated=data.spectated==true,
        winnerName=type(data.winnerName)=="string" and data.winnerName or nil,
        champion=type(data.champion)=="string" and data.champion or nil,
        duration=Number(data.duration) and data.duration>=0 and data.duration<=60 and data.duration or nil})
end
function R.Refresh()
    if S.Get("reduceMotion") or S.Get("duelFinaleCamera")~=true then StopCamera(true) end
    if not S.Get("duelResultVisual") then if current and current.series then Finish() else Clear(true) end;return end
    if pending and pending.cameraGraceUntil and not WantsCamera(pending) then ResolvePending() end
    if current and current.cameraAwaitingCombat and not WantsCamera(current) then ResolveVisibleCombat(false) end
    RefreshRankLabel(current)
    if edge then
        edge:SetShown(current~=nil and S.Get("duelResultVignette")==true and not current.edgeSuppressed)
        PaintVignette()
        if current and S.Get("reduceMotion") then PaintStats(1);ResultPose(parts,1) end
    end
end
function R.SuppressVignette()
    if current and current.live and not current.edgeSuppressed then
        current.edgeSuppressed=true;vignettePulse=false
        if edge then edge:SetAlpha(0);edge:Hide() end
    end
end
function R.IsVignetteVisible() return edge~=nil and edge:IsShown() end
function R.GetDiagnosticResources()
    local movement=0;for _ in pairs(movementEvents)do movement=movement+1 end
    return {movementEvents=movement,combatFlagEvents=combatFlagEvent and 1 or 0,subscriptions=unsubscribe and 1 or 0,timers=(timer and 1 or 0)+(combatRetry and 1 or 0),cameraActive=camera.active,cameraStatus=camera.status,
        cameraQueued=(pending~=nil and (pending.cameraGraceUntil~=nil or pending.cameraAwaitingCombat==true)) or (current~=nil and (current.cameraGraceUntil~=nil or current.cameraAwaitingCombat==true)),presentationStatus=presentationStatus}
end
events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do events:RegisterEvent(e) end
pcall(events.RegisterEvent,events,"PLAYER_LOGOUT")
pcall(events.RegisterEvent,events,"PLAYER_DEAD")
pcall(events.RegisterEvent,events,"RESURRECT_REQUEST")
events:SetScript("OnEvent",function(self,event,unit)
    if event=="PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        if ns.Client.IsSupported() then
            local s=ns.DuelDetection.GetSnapshot()
            lastSeen=s.last and s.last.id or 0
            unsubscribe=ns.DuelDetection.Subscribe(Receive)
            if ns.UpdateNotices and ns.DuelMeterResearch then
                local _,channel=ns.UpdateNotices.GetBuild()
                if channel=="beta" or channel=="dev" then ns.DuelMeterResearch.EnableAutomatic(MeterResult) end
            end
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        R.TraceCamera("event_regen")
        ResolvePending(true);ResolveVisibleCombat(true)
    elseif event=="PLAYER_STOPPED_MOVING" then ResolvePending();R.TraceCamera("event_stop_move");ResolveVisibleCombat(false)
    elseif event=="PLAYER_STARTED_MOVING" then R.TraceCamera("event_start_move");YieldMovement()
    elseif event=="UNIT_FLAGS" then if unit=="player" then R.TraceCamera("event_flags");ResolveVisibleCombat(false) end
    elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGOUT"
        or event=="PLAYER_DEAD" or event=="RESURRECT_REQUEST" then
        R.TraceCamera(event=="PLAYER_REGEN_DISABLED" and "cancel_combat" or (event=="PLAYER_DEAD" or event=="RESURRECT_REQUEST") and "cancel_death" or "cancel_world")
        Clear()
    else Layout() end
end)
