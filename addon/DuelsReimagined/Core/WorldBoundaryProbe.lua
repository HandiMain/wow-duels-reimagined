local _, ns = ...
-- Development-only, manually requested evidence. No frame, driver, persistence,
-- waypoint writes, projection, or changes to the existing boundary estimate.
local P = {}; ns.WorldBoundaryProbe = P
local FLAG_ID = 21680 -- candidate: ordinary Duel spell 7266
local Safety = ns.RuntimeSafety

local function Read(env, fn, ...)
    if type(fn) ~= "function" then return "missing" end
    local ok,a,b,c,d = pcall(fn,...)
    if not ok then return "call-error" end
    if not Safety.Accessible(a,env) or not Safety.Accessible(b,env)
        or not Safety.Accessible(c,env) or not Safety.Accessible(d,env) then
        return "unreadable"
    end
    if a == nil and b == nil and c == nil and d == nil then return "no-data" end
    return "readable",a,b,c,d
end
local function Finite(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function Has(fn) return type(fn)=="function" end

function P.Sample(env)
    env=env or _G
    if not ns.Client.IsSupported() then return {status="unsupported-client"} end
    if not Safety or not Safety.Accessible then return {status="safety-unavailable"} end
    local mode,instance=Read(env,env.IsInInstance)
    if mode~="readable" or instance~=false then return {status="outdoor-required"} end
    local result={}
    local state,x,y,distance=Read(env,env.ClosestGameObjectPosition,FLAG_ID)
    result.status=state
    if state=="readable" then
        if not Finite(x) or not Finite(y) or not Finite(distance) or distance<0 then
            result.status="invalid-values"
        else
            result.distance=distance
            -- The API does not document the coordinate convention here.
            -- Compare both axis orders with the player's world position,
            -- but never choose one or treat nearest as the player's own flag.
            local pos,n,w,_,map=Read(env,env.UnitPosition,"player")
            result.player=pos
            if pos=="readable" and Finite(n) and Finite(w) and Finite(map) then
                local direct=math.sqrt((x-n)^2+(y-w)^2)
                local swapped=math.sqrt((y-n)^2+(x-w)^2)
                if Finite(direct) and Finite(swapped) then
                    result.direct=direct;result.swapped=swapped
                end
            end
        end
    end
    -- Presence only: a navigation marker is not evidence that it tracks
    -- a duel flag. Do not query, create, clear, or supertrack any marker.
    local nav=env.C_Navigation
    result.navigation=type(nav)=="table" and Has(nav.GetFrame) and Has(nav.GetDistance)
    result.zoom=Has(env.GetCameraZoom)
    result.facing=Has(env.GetPlayerFacing)
    result.yaw=Has(env.GetCameraYaw)
    result.pitch=Has(env.GetCameraPitch)
    return result
end

function P.Report(env)
    local r=P.Sample(env)
    local lines={"WORLD BOUNDARY PROBE | candidate flag 21680 | "..r.status}
    if r.distance then
        lines[#lines+1]=string.format("API distance: %.2f | player position: %s",r.distance,r.player or "not observed")
        if r.direct then
            lines[#lines+1]=string.format("World-distance hypotheses: direct %.2f / swapped %.2f",r.direct,r.swapped)
        end
    end
    if r.navigation~=nil then
        local function yes(v) return v and "present" or "missing" end
        lines[#lines+1]="API presence only: navigation "..yes(r.navigation)..", zoom "..yes(r.zoom)..", facing "..yes(r.facing)..", yaw "..yes(r.yaw)..", pitch "..yes(r.pitch)
    end
    return lines
end
