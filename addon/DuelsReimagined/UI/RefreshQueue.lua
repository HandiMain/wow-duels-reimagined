local _,ns=...
-- Presentation-only, bounded by the fixed registered scopes. No gameplay
-- callbacks, saved state, repeating timers or permanent OnUpdate.
local Q={};ns.UIRefresh=Q
function Q.New(adapter)
    local A={}
    local scopes,pending={},{}
    local ticket,handle
    local function Mark(key,metric,n)
        if adapter.record then pcall(adapter.record,key,metric,n or 1) end
    end
    local function Disarm()
        local old=handle;ticket,handle=nil,nil
        if old then pcall(old.Cancel,old) end
    end
    local function Report(key,err)
        Mark(key,"errors");if adapter.error then pcall(adapter.error,err) end
    end
    local function Visible(key,scope)
        local ok,value=pcall(scope.visible)
        if not ok then Report(key,value);return false end
        return not not value
    end
    local function Safe()
        local ok,value=pcall(adapter.safe);return ok and value==true
    end
    local function Time()
        if not adapter.clock then return end
        local ok,value=pcall(adapter.clock)
        if ok and type(value)=="number" and value==value and math.abs(value)<math.huge then return value end
    end
    local function Paint(key)
        local scope=scopes[key]
        if not Visible(key,scope) then Mark(key,"hidden");return end
        local start=Time()
        local ok,err=pcall(scope.paint)
        local finish=start and Time()
        Mark(key,"actual")
        if finish and finish>=start then Mark(key,"milliseconds",finish-start) end
        if not ok then Report(key,err) end
    end
    local Arm
    local function Flush(id)
        if ticket~=id then return end
        ticket,handle=nil,nil
        if not Safe() then return end
        local batch=pending;pending={}
        for _,key in ipairs(batch)do
            local scope=scopes[key]
            if scope.pending==batch then scope.pending=nil;Paint(key)end
        end
        Arm()
    end
    Arm=function()
        if ticket or #pending==0 or not Safe() then return end
        local id={};ticket=id
        local ok,t=pcall(adapter.schedule,function()Flush(id)end)
        if not ok then t=nil end
        if ticket==id then
            if t then handle=t else Flush(id)end
        end
    end
    function A.Register(key,visible,paint)
        assert(not scopes[key],"Duplicate UI refresh scope")
        scopes[key]={visible=visible,paint=paint}
    end
    function A.Cancel(key)
        local scope=scopes[key]
        if not scope or not scope.pending then return end
        local batch=scope.pending;scope.pending=nil
        if batch==pending then
            for i=#batch,1,-1 do if batch[i]==key then table.remove(batch,i);break end end
        end
        Mark(key,"cancelled")
        if #pending==0 then Disarm()end
    end
    function A.Request(key)
        local scope=assert(scopes[key],"Unknown UI refresh scope")
        Mark(key,"requested")
        if not Visible(key,scope) then A.Cancel(key);Mark(key,"hidden");return end
        if scope.pending then Mark(key,"coalesced");Arm();return end
        scope.pending=pending;pending[#pending+1]=key;Arm()
    end
    function A.Run(key)
        Mark(key,"requested");A.Cancel(key);Paint(key)
    end
    function A.Suspend()Disarm()end
    function A.Resume()Arm()end
    function A.Mark(key,metric,n)Mark(key,metric,n)end
    function A.GetDiagnosticResources()
        local count=0;for _ in pairs(scopes)do count=count+1 end
        return {scopes=count,pending=#pending,timers=ticket and 1 or 0}
    end
    return A
end
function Q.Same(a,b,fields)
    if not a or not b then return false end
    for _,key in ipairs(fields)do if a[key]~=b[key] then return false end end
    return true
end
local function Record(key,metric,n)
    local p=ns.PerformanceInspector
    if p and p.RecordRefresh then p.RecordRefresh(key,metric,n)end
end
local function Clock()
    if ns.PerformanceInspector and ns.PerformanceInspector.IsActive() and type(debugprofilestop)=="function" then
        local ok,v=ns.RuntimeSafety.ReadFive(debugprofilestop)
        if ok and type(v)=="number" then return v end
    end
end
local live=Q.New({
    safe=function()
        local ok,v=ns.RuntimeSafety.ReadFive(InCombatLockdown)
        return ok and v==false
    end,
    schedule=function(fn)
        if C_Timer and type(C_Timer.NewTimer)=="function" then return C_Timer.NewTimer(0,fn)end
    end,
    record=Record,clock=Clock,
    error=function(err)if type(geterrorhandler)=="function" then geterrorhandler()(err)end end,
})
for _,key in ipairs({"Register","Request","Run","Cancel","Suspend","Resume","Mark","GetDiagnosticResources"})do Q[key]=live[key]end
local driver=CreateFrame("Frame")
driver:RegisterEvent("PLAYER_REGEN_DISABLED");driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_DISABLED" then Q.Suspend()else Q.Resume()end
end)
