local _,ns=...
-- A single, explicitly selected layout adjustment. Existing owners retain
-- their Settings contracts and rendering. No profile snapshot or raw DB access.
local L={};ns.LayoutRecovery=L
local S,Safe=ns.Settings,ns.RuntimeSafety
local undo
local function Number(v)
    return Safe.Accessible(v) and type(v)=="number" and v==v and math.abs(v)<math.huge and v or nil
end
local function Call(fn,...)
    local ok,x,y,z,u,v,w=pcall(fn,...)
    if ok then return x,y,z,u,v,w end
end
local function Screen()
    if not UIParent then return end
    local w,h=Number(Call(UIParent.GetWidth,UIParent)),Number(Call(UIParent.GetHeight,UIParent))
    if w and h and w>0 and h>0 then return w,h end
end
local function Idle()
    if Safe.Plain(Call(InCombatLockdown),nil,"boolean")~=false then return false,"Finish combat first." end
    local d=ns.DuelDetection and Call(ns.DuelDetection.GetSnapshot)
    if not Safe.Accessible(d) or type(d)~="table" or d.scope~="LOCAL" or d.state~="idle"
        or d.active or d.challenge then return false,"Finish your duel or challenge first." end
    if ns.EditMode and ns.EditMode.IsActive() then return false,"Save or cancel Edit Mode first." end
    if ns.Diagnostics and ns.Diagnostics.IsRunning() then return false,"Finish the health scan first." end
    return true
end
local function Triple(x,y,s)
    if Number(x) and Number(y) and Number(s) then return {x,y,s} end
end
local function Equal(x,y)
    if type(x)~="table" or type(y)~="table" then return false end
    for i=1,3 do if x[i]~=y[i] then return false end end
    return true
end
local function Diff(x,y)
    return math.abs(x[1]-y[1])>0.0001 or math.abs(x[2]-y[2])>0.0001
        or (type(x[3])=="number" and type(y[3])=="number" and math.abs(x[3]-y[3])>0.0001)
        or type(x[3])~=type(y[3])
        or (type(x[3])=="string" and x[3]~=y[3])
end
local visual={{"countdown","Duel countdown","DuelCountdown"},
    {"tournamentHUD","Tournament scoreboard","TournamentHUD"},
    {"duelResult","Duel result","DuelResult"},
    {"boundaryCompass","Detached boundary compass","DuelBoundaryUI"}}
local specs={}
for _,v in ipairs(visual)do
    local key,label,owner=v[1],v[2],v[3]
    specs[#specs+1]={key=key,label=label,units="relative",
        get=function()
            if key=="boundaryCompass" and S.Get("boundaryCompass")~=false then return end
            local x,y,s,saved=S.GetVisualLayout(key)
            if saved then return Triple(x,y,s) end
        end,
        fit=function(old,w,h)
            local o=ns[owner]
            if not o or not o.LayoutSize then return end
            local bw,bh=Call(o.LayoutSize)
            if not Number(bw) or not Number(bh) then return end
            local scale=key=="boundaryCompass" and S.Get("boundaryScale") or old[3]
            if not Number(scale) then return end
            local x,y,s=S.ClampVisualLayout(old[1],old[2],scale,w,h,bw,bh)
            if key=="boundaryCompass" then s=old[3] end -- separate scale preference
            if not Number(s) or s<.5 then return end
            return Triple(x,y,s)
        end,
        write=function(v) return S.SetVisualLayout(key,v[1],v[2],v[3]) end}
end
specs[#specs+1]={key="floating",label="Floating addon icon",units="offset",
    get=function()
        local mode=S.Get("iconMode")
        if mode~="widget" and mode~="both" then return end
        local x,y=S.GetWidgetPosition()
        if Number(x) and Number(y) then return {x,y} end
    end,
    fit=function(v,w,h)
        local a=ns.AccessIcons
        if not a or not a.FitWidgetPosition then return end
        local size=S.Get("widgetSize")
        if not Number(size) then return end
        local x,y=Call(a.FitWidgetPosition,v[1],v[2],w,h,size)
        if Number(x) and Number(y) then return {x,y} end
    end,
    write=function(v)
        S.SetWidgetPosition(v[1],v[2])
        if ns.AccessIcons and ns.AccessIcons.Refresh then ns.AccessIcons.Refresh() end
        return true
    end}
specs[#specs+1]={key="hud",label="Duel Widget",units="anchor",
    get=function()
        local x,y,anchor=S.GetDuelHUDPosition()
        if Number(x) and Number(y) and (anchor==nil or anchor=="TOP" or anchor=="BOTTOM") then return {x,y,anchor} end
    end,
    fit=function(v)
        local o=ns.DuelHUD
        if not o or not o.FitRecoveryPosition then return end
        local x,y,anchor=Call(o.FitRecoveryPosition,v[1],v[2],v[3])
        if Number(x) and Number(y) and (anchor==nil or anchor=="TOP" or anchor=="BOTTOM") then return {x,y,anchor} end
    end,
    write=function(v)
        S.SetDuelHUDPosition(v[1],v[2],v[3])
        ns.DuelHUD.ApplyPosition()
        return true
    end}
specs[#specs+1]={key="size",label="Main window size",units="size",
    get=function()
        local w,h=S.GetWindowSize()
        if Number(w) and Number(h) then return {w,h} end
    end,
    fit=function(v)
        if not ns.Window or not ns.Window.DefaultSize then return end
        local _,_,minW,minH,maxW,maxH=Call(ns.Window.DefaultSize)
        if not (Number(minW) and Number(minH) and Number(maxW) and Number(maxH)) then return end
        local w,h=math.max(minW,math.min(maxW,v[1])),math.max(minH,math.min(maxH,v[2]))
        if w<600 or h<450 then return end -- cannot persist this screen's temporary fit
        return {w,h}
    end,
    write=function(v)
        S.SetWindowSize(v[1],v[2])
        ns.Window.ApplyScale(S.Get("menuScale"))
        return true
    end}
local function Find(key)
    for _,s in ipairs(specs)do if s.key==key then return s end end
end
local function Candidate(spec,w,h)
    local before=Call(spec.get)
    if not before then return nil,"automatic or unavailable" end
    local after=Call(spec.fit,before,w,h)
    if not after then return nil,"unavailable" end
    if not Diff(before,after) then return nil,"fits" end
    return {key=spec.key,label=spec.label,units=spec.units,before=before,after=after,w=w,h=h},"adjustment available"
end
function L.Preview()
    local w,h=Screen()
    local out={items={},rows={},available=w~=nil}
    if not w then return out end
    for _,spec in ipairs(specs)do
        local p,state=Candidate(spec,w,h)
        out.rows[#out.rows+1]={label=spec.label,state=state}
        if p then out.items[#out.items+1]=p end
    end
    return out
end
function L.Apply(plan)
    local ok,why=Idle();if not ok then return false,why end
    if type(plan)~="table" then return false,"Select a layout adjustment first." end
    local spec=Find(plan.key)
    local w,h=Screen()
    if not spec or not w or w~=plan.w or h~=plan.h then return false,"Display changed. Review a new preview." end
    local current=Candidate(spec,w,h)
    if not current or not Equal(current.before,plan.before) or not Equal(current.after,plan.after) then
        return false,"Layout changed. Review a new preview."
    end
    local success,value=pcall(spec.write,current.after)
    local observed=Call(spec.get)
    if not success or value~=true or not Equal(observed,current.after) then
        -- A setter may have committed before its renderer threw. Preserve
        -- a guarded undo for the observed committed state; never blindly retry.
        if Equal(observed,current.after) then undo=current end
        return false,"Adjustment could not be fully verified. Review the current layout."
    end
    undo=current
    return true,current.label.." adjusted. Undo is available this session.",current.label
end
function L.CanUndo() return undo~=nil end
function L.Undo()
    local ok,why=Idle();if not ok then return false,why end
    if not undo then return false,"No layout adjustment to undo." end
    local spec=Find(undo.key)
    if not spec or not Equal(Call(spec.get),undo.after) then
        undo=nil;return false,"Layout was edited after recovery. Undo discarded; newer settings preserved."
    end
    local success,value=pcall(spec.write,undo.before)
    if Equal(Call(spec.get),undo.before) then
        undo=nil
        return success and value==true,success and value==true and "Previous layout values restored." or "Values restored; renderer refresh was not verified."
    end
    return false,"Undo unavailable. Current layout preserved for review."
end
local function Describe(v,units,T,F)
    if units=="size" then return F("%.0f × %.0f",v[1],v[2]) end
    if units=="offset" then return F("X %.0f, Y %.0f",v[1],v[2]) end
    if units=="anchor" then return F("X %.1f%%, Y %.1f%% (%s)",v[1]*100,v[2]*100,T(v[3] or "original center")) end
    return F("X %.1f%%, Y %.1f%%, scale %.0f%%",v[1]*100,v[2]*100,v[3]*100)
end
function L.Report(preview,selected,T,F)
    T=T or function(value)return value end;F=F or string.format
    local r=preview or L.Preview()
    local lines={T("LAYOUT RECOVERY — LOCAL"),
        T("Existing renderers already fit many positions to your screen. Saving a fitted layout is optional."),
        T("Select one adjustment, review its before/after values, then confirm. All other settings are preserved."),
        T("Undo restores the last adjustment only, unless a newer edit changed it."),""}
    if not r.available then lines[#lines+1]=T("Screen dimensions unavailable. Try again outside combat.")
    else
        for _,row in ipairs(r.rows)do lines[#lines+1]=F("%s: %s",T(row.label),T(row.state)) end
        lines[#lines+1]=""
        local p=r.items[selected or 1]
        if p then
            lines[#lines+1]=F("Selected adjustment %d/%d — %s",selected or 1,#r.items,T(p.label))
            lines[#lines+1]=F("Before: %s",Describe(p.before,p.units,T,F))
            lines[#lines+1]=F("After:  %s",Describe(p.after,p.units,T,F))
            lines[#lines+1]=T("This applies only to the selected saved layout value(s).")
        else lines[#lines+1]=T("No eligible adjustment found. Automatic/default layouts are left alone.") end
    end
    lines[#lines+1]="";lines[#lines+1]=T("Main window position and UI scale already use native clamping and existing normalization. Notifications follow their widget anchor.")
    lines[#lines+1]=T("Malformed or unreadable preferences are not rewritten here. Use the existing reset controls if necessary.")
    return table.concat(lines,"\n")
end
function L.Health()
    local p=L.Preview()
    if not p.available then return "SKIP","Layout geometry unavailable." end
    local known=0
    for _,row in ipairs(p.rows)do if row.state=="fits" or row.state=="adjustment available" then known=known+1 end end
    if #p.items>0 then return "WARN",#p.items.." saved layout adjustment(s) available. Renderers may already fit them. Review Options / Layout recovery; no automatic changes." end
    return known>0 and "PASS" or "SKIP","No eligible layout adjustment found in "..known.." readable saved layout(s). Automatic and unavailable layouts are not visually verified."
end
