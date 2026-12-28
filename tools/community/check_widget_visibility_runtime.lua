-- Exercise exact production visibility, fold and notification gates using
-- detached native-frame and settings mocks. No player saves or WoW APIs.
local count=0
local function Check(value,message)assert(value,message);count=count+1 end
local function ReadFile(path)local f=assert(io.open("addon/DuelsReimagined/UI/"..path,"r"));local s=f:read("*a");f:close();return s end
local function Slice(s,a,b)
    local first=assert(s:find(a,1,true));local last=b and assert(s:find(b,first+1,true)) or #s+1
    return s:sub(first,last-1)
end
local compile=loadstring or load
local hud=ReadFile("DuelHUD.lua")
local code=table.concat({
    Slice(hud,"function H.ResolveVisibility","-- Session-only visibility policy"),
    Slice(hud,"function H.SyncAutoFold","local function Receive"),
    Slice(hud,"function H.Fold(value","local events="),
    Slice(hud,"function H.IsTemporarilyHidden","local function UpdateInstanceNotice"),
    Slice(hud,"local login=CreateFrame"),
},"\n")
local setup=assert(compile([[
local ns,H,Settings,visibility,root,body,foldedTrim,content,Plain,CreateFrame=...
local folded,ready,shownResult,snap,rankDirty=false,false,nil,nil,false
local FOLDED_HEIGHT=42
local function noop()end
local StopDrag,StopLayout,CancelProbeRetry,ClearReactiveAccent,PaintFold,ProbeSelected,UpdateDriver,Receive=noop,noop,noop,noop,noop,noop,noop,noop
]]..code..[[
return {Folded=function()return folded end,SetSnap=function(s)snap=s end,
    SetResult=function(s)shownResult=s end,Driver=login}
]]))
local prefs={duelHUDEnabled=true,duelHUDFolded=true,notificationEnabled=true}
local writes,wakes,refreshes,subscriptions=0,0,0,0
local listener,spectating,recovery,showdown=nil,false,false,false
local combat,inside=false,false
local snap={state="idle"}
InCombatLockdown=function()return combat end
IsInInstance=function()return inside end
local H,visibility={}, {expanded=false,override=false}
local Settings={Get=function(k)return prefs[k]end,Set=function(k,v)writes=writes+1;prefs[k]=v end}
local function Region()
    local f={shown=true,events={}}
    function f:SetShown(v)self.shown=v end
    function f:IsShown()return self.shown end
    function f:IsVisible()return self.shown end
    function f:Hide()self.shown=false end
    function f:SetHeight(v)self.height=v end
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetScript(_,fn)self.event=fn end
    return f
end
local root=Region()
local function Plain(fn,...)if type(fn)~="function" then return end;local ok,v=pcall(fn,...);if ok then return v end end
local ns={DuelHUD=H,OpponentDiscovery={SetRenewalTarget=function()end},Client={IsSupported=function()return true end,IsRetail=function()return true end},
    DuelDetection={GetSnapshot=function()return snap end,GetState=function()return snap.state end,Subscribe=function(fn)
        subscriptions=subscriptions+1;listener=fn
        return function()subscriptions=subscriptions-1;listener=nil end
    end},
    DuelPreparation={Mode=function()return recovery and "recovery" or nil end,RecoveryWanted=function()return recovery end},
    ShowdownSession={IsEngaged=function()return showdown end},SpectatorBroadcast={IsLive=function()return spectating end}}
H.ApplyPosition=function()end;H.Refresh=function()refreshes=refreshes+1 end
H.ScheduleTournamentRefresh=function()wakes=wakes+1 end
H.GetNotificationAnchor=function()return root end
local ctx=setup(ns,H,Settings,visibility,root,Region(),Region(),Region(),Plain,Region)
local bool={false,true}
for _,enabled in ipairs(bool)do for _,instance in ipairs(bool)do
for _,hideCombat in ipairs(bool)do for _,inCombat in ipairs({false,true,"unknown"})do
for _,engaged in ipairs(bool)do for _,hideSpectator in ipairs(bool)do for _,spectatingNow in ipairs(bool)do
    local reason=H.ResolveVisibility(enabled,instance,hideCombat,inCombat,engaged,hideSpectator,spectatingNow)
    local expected=not enabled and "disabled" or instance and "instance" or hideSpectator and spectatingNow and "spectator" or hideCombat and inCombat==true and not engaged and "combat" or nil
    Check(reason==expected,"visibility precedence")
end end end end end end end
for _,saved in ipairs(bool)do for _,enabled in ipairs(bool)do for _,engaged in ipairs(bool)do
for _,hold in ipairs(bool)do for _,expanded in ipairs(bool)do for _,override in ipairs(bool)do
    local want,auto,manual=H.ResolveAutoFold(saved,enabled,engaged,hold,expanded,override)
    local window=enabled and (engaged or hold)
    local expectAuto=window and not override and saved and (engaged or expanded and hold) or false
    Check(auto==expectAuto and want==(saved and not expectAuto) and manual==(window and engaged and override or false),"fold policy")
end end end end end end
local driver=ctx.Driver;driver.event(driver,"PLAYER_LOGIN")
Check(ctx.Folded() and writes==0 and refreshes==1)
for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","COMMENTATOR_ENTER_WORLD","COMMENTATOR_PLAYER_UPDATE"})do Check(driver.events[e])end
local pending={state="requested",challenge={direction="incoming"}}
local active={state="accepted",active={id=1}}
local idle={state="idle"}
local function Sync(s)ctx.SetSnap(s);H.SyncAutoFold(s)end
Sync(pending);Check(ctx.Folded() and writes==0,"default off")
prefs.duelHUDAutoExpand=true;Sync(pending);Check(not ctx.Folded() and visibility.expanded and prefs.duelHUDFolded and writes==0)
Sync(active);Check(not ctx.Folded())
ctx.SetResult({});Sync(idle);Check(not ctx.Folded())
ctx.SetResult(nil);recovery=true;Sync(idle);Check(not ctx.Folded())
recovery=false;Sync(idle);Check(ctx.Folded() and not visibility.expanded and writes==0)
Sync(pending);Check(not ctx.Folded());H.Fold(true);Check(ctx.Folded() and visibility.override)
Sync(active);Check(ctx.Folded(),"manual override respected")
ctx.SetResult({});Sync(idle);Check(not visibility.override and ctx.Folded())
Sync(pending);Check(not ctx.Folded());ctx.SetResult(nil);prefs.duelHUDAutoExpand=false;Sync(active);Check(ctx.Folded())
prefs.duelHUDAutoExpand=true;Sync(active);showdown=true;Sync(idle);Check(not ctx.Folded());showdown=false;Sync(idle);Check(ctx.Folded())
Sync(active);H.RestoreSavedFold();Check(ctx.Folded() and prefs.duelHUDFolded and not visibility.expanded)
H.Fold(false);Check(not prefs.duelHUDFolded and not ctx.Folded());Sync(active);Sync(idle);Check(not ctx.Folded())
local before=wakes
visibility.reason="combat";H.UpdateVisibilityWake();H.UpdateVisibilityWake();Check(subscriptions==1 and listener~=nil)
listener(idle);Check(wakes==before);listener(pending);Check(wakes==before+1)
listener(active);Check(wakes==before+2)
visibility.reason="spectator";H.UpdateVisibilityWake();Check(subscriptions==0 and listener==nil)
Check(H.IsTemporarilyHidden());prefs.duelHUDEnabled=false;Check(not H.IsTemporarilyHidden());prefs.duelHUDEnabled=true
visibility.reason="instance";Check(not H.IsTemporarilyHidden());visibility.reason=nil
prefs.duelHUDHideCombat=true;before=wakes
for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"})do driver.event(driver,e)end
Check(wakes==before+5)
prefs.duelHUDHideCombat=false;prefs.duelHUDAutoExpand=false;before=wakes;driver.event(driver,"PLAYER_REGEN_DISABLED");Check(wakes==before)
prefs.duelHUDHideSpectator=true;visibility.spectating=false;spectating=true;driver.event(driver,"COMMENTATOR_ENTER_WORLD");Check(wakes==before+1)
visibility.spectating=true;driver.event(driver,"COMMENTATOR_PLAYER_UPDATE");Check(wakes==before+1)
spectating=false;driver.event(driver,"COMMENTATOR_PLAYER_UPDATE");Check(wakes==before+2)
ns.SpectatorBroadcast.IsLive=function()error("unknown API")end;Check(not H.NativeSpectating())
local notificationCode=Slice(ReadFile("Notifications.lua"),"local function HUDVisible","local function ResultHeld")
local gate=assert(compile("local ns,Settings,Plain=...;\n"..notificationCode.."\nreturn {Enabled=Enabled,Blocked=Blocked}"))(ns,Settings,Plain)
root.shown=true;visibility.reason=nil;Check(gate.Enabled() and not gate.Blocked())
root.shown=false;visibility.reason="combat";Check(gate.Enabled() and gate.Blocked(),"preserve queue and pause while combat-hidden")
visibility.reason="spectator";Check(gate.Enabled() and gate.Blocked())
prefs.notificationEnabled=false;Check(not gate.Enabled());prefs.notificationEnabled=true
prefs.duelHUDEnabled=false;Check(not gate.Enabled());prefs.duelHUDEnabled=true
visibility.reason="instance";Check(not gate.Enabled());visibility.reason=nil;Check(not gate.Enabled())
root.shown=true;combat=true;Check(gate.Enabled() and gate.Blocked());combat=false
inside=true;Check(gate.Blocked());inside=false;snap=pending;Check(gate.Blocked());snap=idle;Check(not gate.Blocked())
print("C30 visibility/fold/notification gates: PASS ("..count.." assertions)")
