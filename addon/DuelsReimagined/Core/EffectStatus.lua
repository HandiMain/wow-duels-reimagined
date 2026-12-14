local _,ns=...
-- Bounded session-only presentation observations. No saved variables,
-- timers, events, gameplay, or input ownership.
local E={};ns.EffectStatus=E
local names={countdown="Countdown",showdown="Showdown",ranked="Ranked Confrontation",result="Duel Result",camera="Cinematic camera",notification="Notifications",boundary="Boundary Assistant",wheel="Action Wheel",audio="Sound effects (all effects)",preview="Preview"}
local states={available="Available",shown="Shown",started="Started",completed="Completed",delayed="Delayed",skipped="Skipped",simplified="Simplified",unavailable="Unavailable",interrupted="Interrupted"}
local reasons={positionAvailable="Position estimate available.",cameraMoving="You were still moving when the camera grace period ended.",cameraCombat="Combat continued beyond the camera grace period.",shown="Presentation shown.",started="Presentation requested; completion not established.",completed="Camera movement and recovery completed.",disabled="Effect disabled in settings.",reduced="Reduce Motion simplifies this effect.",cameraReduced="Disable Reduce motion to use the cinematic camera.",cameraDisabled="Cinematic camera is disabled.",cameraUnsafe="Camera requires a fresh result while stationary and out of combat.",cameraGrace="Waiting briefly for you to stop moving.",cameraExpired="Safe camera conditions were not met before the grace period ended.",cameraUnavailable="Camera controls are unavailable on this client.",cameraFailed="Camera recovery could not be confirmed.",cameraBlocked="Camera movement was not observed.",interrupted="Presentation interrupted or cancelled.",combat="Waiting for combat to finish.",resultHeld="Wait for the duel result to finish.",blocked="Current game state prevents this presentation.",position="Position information unavailable.",wheelDuel="Finish your duel first",audioPriority="Another sound has priority.",audioRejected="The client did not confirm sound playback.",audioAPI="Sound playback is unavailable.",previewUnsafe="Finish your duel or combat first.",previewDisabled="Enable the selected effect first.",notApplicable="This effect does not apply to this result."}
local last={live={},preview={}}
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
function E.Note(key,state,reason,preview)
    if not names[key] or not states[state] or not reasons[reason] then return false end
    local bucket=last[preview==true and "preview" or "live"]
    local old=bucket[key]
    if not old or old.state~=state or old.reason~=reason then bucket[key]={state=state,reason=reason} end
    return true
end
function E.Get(key,preview)
    local x=last[preview==true and "preview" or "live"][key]
    if x then return x.state,x.reason end
end
function E.Line(key,preview)
    local s,why=E.Get(key,preview)
    if s then return L(states[s]).." — "..L(reasons[why]) end
end
function E.Tooltip(keys,availability)
    local lines={}
    if availability then lines[#lines+1]=L("Current availability")..": "..L(availability) end
    local observed=false
    for _,key in ipairs(keys)do
        local live,sample=E.Line(key,false),E.Line(key,true)
        if names[key] and (live or sample) then
            observed=true;lines[#lines+1]=L(names[key])
            if live then lines[#lines+1]=L("Last observed")..": "..live end
            if sample then lines[#lines+1]=L("Last preview")..": "..sample end
        end
    end
    if not observed then lines[#lines+1]=L("No playback observed this session.") end
    return {title=L("Effect status"),detail=table.concat(lines,"\n"),anchor="LEFT"}
end
-- Strict, code-owned diagnostic projection; no names, paths, timestamps or raw error text.
function E.DiagnosticLines(keys)
    local out={}
    for _,key in ipairs(keys)do
        for _,scope in ipairs({"live","preview"})do
            local s,why=E.Get(key,scope=="preview")
            if s then out[#out+1]="Effect status: "..key.." / "..scope.." / "..s.." / "..why end
        end
    end
    return table.concat(out,"\n")
end
function E.ValidResultDiagnostic(line)
    local key,scope,s,why=line:match("^Effect status: (%a+) / (%a+) / (%a+) / (%a+)$")
    return (key=="camera" or key=="result") and (scope=="live" or scope=="preview") and states[s]~=nil and reasons[why]~=nil
end
function E.Indicator(parent,keys,availability,captionKey)
    local f=CreateFrame("Frame",nil,parent);f:EnableMouse(true)
    local text=ns.Style.Text(f,"",12,ns.Style.color.gold)
    text:SetAllPoints(f);text:SetJustifyH("LEFT");text:SetWordWrap(false)
    function f.Refresh()
        local s=captionKey and E.Get(captionKey,false)
        local caution=s=="delayed" or s=="skipped" or s=="unavailable" or s=="interrupted" or s=="simplified"
        local label=captionKey and (s=="skipped" and L("Last observed: Camera skipped") or caution and L("Last observed")..": "..L(states[s]) or L("Effect status")) or ""
        text:SetText("(i) "..label)
        if caution then text:SetTextColor(1,.72,.30) else text:SetTextColor(.78,.68,.48) end
    end
    f:SetScript("OnEnter",function()f.Refresh()end)
    ns.Tooltips.Bind(f,function()return E.Tooltip(keys(),availability and availability())end)
    f.Refresh()
    return f
end
