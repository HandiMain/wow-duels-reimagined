local _, ns = ...
-- One controller owner: ConsolePort's public interface cursor on supported
-- clients, or the native Forever navigation fallback. Never capture both.
-- No saved/override bindings, gameplay shortcuts or Blizzard focus hooks.
local forever=ns.Client.IsForever()
if not forever and not (ns.Client.IsRetail and ns.Client.IsRetail()) then return end
local P = {}; ns.Controller=P
local directions={PADUP={0,1},PADDOWN={0,-1},PADLEFT={-1,0},PADRIGHT={1,0}}
local function plain(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return plain(v) end
end
local function method(obj,key,...)
    return obj and call(obj[key],obj,...)
end
local function num(v)
    return type(v)=="number" and v==v and math.abs(v)<math.huge
end
local function visible(f)
    return method(f,"IsVisible")==true
end
local function cvar(name)
    return call(C_CVar and C_CVar.GetCVar or GetCVar,name)
end
local function native()
    if InputUtil and type(InputUtil.IsGamepadUIEnabled)=="function" then
        local enabled=call(InputUtil.IsGamepadUIEnabled)
        if enabled~=nil then return enabled==true end
    end
    local kind=Enum and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad
    if kind~=nil and C_InputInterfaceStyle then
        local style=call(C_InputInterfaceStyle.GetCurrentStyle)
        if style~=nil then return style==kind end
    end
    return cvar("InputDeviceInterfaceStyle")=="1"
end
local fighting=false
local function combat()
    return fighting or (type(InCombatLockdown)=="function" and call(InCombatLockdown)~=false)
end
local function addonLoaded(name)
    return call(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded,name)==true
end
local function consolePortPresent()
    return addonLoaded("ConsolePort") or (type(_G.ConsolePort)=="table"
        and type(_G.ConsolePort.AddInterfaceCursorFrame)=="function")
end
local function padAvailable()
    if not forever or consolePortPresent() or not native() or not C_GamePad then return false end
    local enabled=call(C_GamePad.IsEnabled)
    if enabled==nil then enabled=cvar("GamePadEnable")=="1" end
    local ids=call(C_GamePad.GetAllDeviceIDs)
    return enabled==true and type(ids)=="table" and #ids>0
end
local function blocked()
    if consolePortPresent() or combat() or (ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive()) then return true end
    if type(GetCurrentKeyBoardFocus)=="function" then
        local ok,focus=pcall(GetCurrentKeyBoardFocus)
        if not ok or (focus~=nil) then return true end
    end
    if visible(GameMenuFrame) or visible(SettingsPanel) or visible(InterfaceOptionsFrame) then return true end
    if type(StaticPopup_Visible)=="function" and call(StaticPopup_Visible) then return true end
    for i=1,4 do if visible(_G["StaticPopup"..i]) then return true end end
    return false
end
-- Focus geometry is expressed in screen coordinates; mixed frame scales
-- must not affect directional scoring. No synthetic data or storage owner.
local function rect(f)
    local l,b,w,h=method(f,"GetLeft"),method(f,"GetBottom"),method(f,"GetWidth"),method(f,"GetHeight")
    local scale=method(f,"GetEffectiveScale") or 1
    if not (num(l) and num(b) and num(w) and num(h) and num(scale)) or w<=0 or h<=0 or scale<=0 then return nil end
    return {l=l*scale,b=b*scale,r=(l+w)*scale,t=(b+h)*scale,x=(l+w/2)*scale,y=(b+h/2)*scale}
end
local function overlap(a,b)
    return a and b and a.l<b.r and a.r>b.l and a.b<b.t and a.t>b.b
end
local function kind(f) return method(f,"GetObjectType") end
local function usable(f)
    if not visible(f) or method(f,"IsProtected")~=false or method(f,"IsForbidden")==true then return false end
    if method(f,"IsEnabled")==false or method(f,"IsMouseEnabled")==false then return false end
    local k=kind(f)
    if k=="Button" or k=="CheckButton" then return type(method(f,"GetScript","OnClick"))=="function" end
    if k=="Slider" then return type(method(f,"GetScript","OnMouseWheel"))=="function" end
    if k=="EditBox" then return method(f,"IsEnabled")~=false end
    return false
end
local function eligible(f,host,r)
    local p=f
    while p and p~=host do
        p=method(p,"GetParent")
        if p and (kind(p)=="ScrollFrame" or method(p,"DoesClipChildren")==true) and not overlap(r,rect(p)) then return false end
    end
    return p==host and overlap(r,rect(host))
end
local function children(f)
    if not f or type(f.GetChildren)~="function" then return {} end
    local a={pcall(f.GetChildren,f)}
    if not table.remove(a,1) then return {} end
    return a
end
local function collect(host)
    local result={}
    local function walk(parent)
        for _,f in ipairs(children(parent)) do
            if visible(f) and not f.drControllerDecoration and method(f,"IsForbidden")~=true then
                if usable(f) then
                    local r=rect(f)
                    if r and eligible(f,host,r) then r.frame=f;result[#result+1]=r end
                end
                -- Nested reset/favorite controls remain distinct, rather
                -- than silently dropping their existing actions.
                walk(f)
            end
        end
    end
    walk(host)
    return result
end
local function first(items)
    local best
    for _,v in ipairs(items) do
        if not best or v.t>best.t+5 or math.abs(v.t-best.t)<=5 and v.l<best.l then best=v end
    end
    return best
end
function P.Choose(items,current,dx,dy)
    if not current then return first(items) end
    local best,score
    for _,v in ipairs(items) do
        if v~=current then
            local x,y=v.x-current.x,v.y-current.y
            local ahead=x*dx+y*dy
            local across=math.abs(x*dy-y*dx)
            if ahead>2 then
                local n=ahead+across*2+across*across/math.max(ahead,10)
                if not score or n<score then best,score=v,n end
            end
        end
    end
    return best
end
local registered=setmetatable({}, {__mode="k"})
local cursorRegistered=setmetatable({}, {__mode="k"})
-- ConsolePort 3.3.20 API.lua:143-151. Its cursor tracks visibility and owns
-- navigation, scrolling, clicks, text entry and combat restrictions.
-- Wait for its optional cursor module; never force-load or enable it.
local function syncConsolePort()
    if combat() or not addonLoaded("ConsolePort_Cursor") then return end
    local cp=_G.ConsolePort
    if type(cp)~="table" or type(cp.AddInterfaceCursorFrame)~="function" then return end
    local function register(f)
        if not f or cursorRegistered[f] or method(f,"IsForbidden")==true or method(f,"IsProtected")~=false then return end
        local name=method(f,"GetName")
        if type(name)~="string" or not name:match("^DuelsReimagined") or _G[name]~=f then return end
        if call(cp.AddInterfaceCursorFrame,cp,name)==true then cursorRegistered[f]=true end
    end
    for f in pairs(registered) do register(f) end
    -- Named addon modals use the existing special-frame lifecycle. Do not
    -- register the duel HUD, world objects, protected or other-addon frames.
    for _,name in ipairs(UISpecialFrames or {}) do
        if type(name)=="string" and name:match("^DuelsReimagined") then register(_G[name]) end
    end
end
local host,focus,catcher,ring,legend
local held,stick={},nil
local inHand,mouseGrace,lastUsing=false,0,nil
local driver=CreateFrame("Frame")
driver:Hide()
local refresh,stop
local deviceWake={}
-- Sleep only on a readable empty device list and registered wake events.
-- Unknown APIs keep the existing fallback polling behavior.
local function NoConnectedPad()
    if not deviceWake.GAME_PAD_CONNECTED or not deviceWake.GAME_PAD_CONFIGS_CHANGED then return false end
    local ids=call(C_GamePad and C_GamePad.GetAllDeviceIDs)
    return type(ids)=="table" and next(ids)==nil
end
local function top()
    local best,rank,level
    local strata={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
    local function consider(f)
        if not visible(f) then return end
        local a=strata[method(f,"GetFrameStrata")] or 0
        local b=method(f,"GetFrameLevel") or 0
        if not num(b) then return end
        if not best or a>rank or a==rank and b>=level then best,rank,level=f,a,b end
    end
    for f in pairs(registered) do consider(f) end
    -- Existing special-frame registration owns dropdowns and modal windows.
    -- Restrict discovery to this addon's named windows.
    for _,name in ipairs(UISpecialFrames or {}) do
        if type(name)=="string" and name:match("^DuelsReimagined") then
            consider(_G[name])
        end
    end
    return best
end
local function paint(target)
    focus=target and target.frame or nil
    if not ring then return end
    ring:Hide()
    if not focus or not visible(focus) then return end
    ring:ClearAllPoints()
    ring:SetPoint("TOPLEFT",focus,"TOPLEFT",-2,2)
    ring:SetPoint("BOTTOMRIGHT",focus,"BOTTOMRIGHT",2,-2)
    ring:SetFrameLevel(math.max(catcher:GetFrameLevel(),focus:GetFrameLevel()+2))
    ring:Show()
end
local function current(items)
    for _,v in ipairs(items) do if v.frame==focus then return v end end
end
local function repair()
    if not host then return end
    local items=collect(host)
    paint(current(items) or first(items))
end
local function wheel(target,delta,slider)
    local f=target or host
    while f do
        local fn=method(f,"GetScript","OnMouseWheel")
        if type(fn)=="function" and (slider or kind(f)~="Slider") then
            fn(f,delta)
            return true
        end
        if f==host then break end
        f=method(f,"GetParent")
    end
    return false
end
local function scroll(delta)
    if wheel(focus,delta,false) then repair();return true end
    -- A page with only passive text can still contain a scroll viewport.
    local function find(parent)
        for _,f in ipairs(children(parent)) do
            if visible(f) and not f.drControllerDecoration then
                if kind(f)=="ScrollFrame" and type(method(f,"GetScript","OnMouseWheel"))=="function" then return f end
                local nested=find(f);if nested then return nested end
            end
        end
    end
    local f=host and find(host)
    if f and wheel(f,delta,false) then repair();return true end
    return false
end
local function move(key)
    local d=directions[key];if not host or not d then return end
    if focus and kind(focus)=="Slider" and d[1]~=0 and usable(focus) then
        wheel(focus,d[1],true);repair();return
    end
    local list=collect(host)
    local cur=current(list)
    local target=P.Choose(list,cur,d[1],d[2])
    if target then paint(target)
    elseif d[2]~=0 then scroll(d[2]) end
end
local function back()
    if not host then return end
    if host==ns.Window.frame then
        if ns.Header and ns.Header.CloseSearch then ns.Header.CloseSearch(true) end
        if ns.Navigation and ns.Navigation.Back and ns.Navigation.Back() then return end
        ns.Window.Toggle()
    elseif ns.Handbook and host==ns.Handbook.frame then ns.Handbook.Close()
    elseif host==_G.DuelsReimaginedPlayerCard and ns.CompetitiveUI then ns.CompetitiveUI.ClosePlayerCard()
    elseif host:GetName() and host:GetName():match("^DuelsReimagined") then host:Hide() end
end
local function tabs(direction)
    if host==ns.Window.frame and ns.Navigation and ns.Navigation.StepTab then ns.Navigation.StepTab(direction)
    elseif host==_G.DuelsReimaginedPlayerCard and ns.CompetitiveUI and ns.CompetitiveUI.StepProfileTab then ns.CompetitiveUI.StepProfileTab(direction) end
end
local function act(key)
    if not host or blocked() then return end
    if directions[key] then move(key)
    elseif key=="PAD1" then
        if focus and usable(focus) then
            if kind(focus)=="EditBox" then focus:SetFocus()
            elseif kind(focus)~="Slider" then focus:Click("LeftButton") end
        end
    elseif key=="PAD2" or key==cvar("GamePadEmulateEsc") then back()
    elseif key=="PADLSHOULDER" then tabs(-1)
    elseif key=="PADRSHOULDER" then tabs(1)
    elseif key=="PAD3" then
        -- A contextual right-click is only allowed on explicitly opted-in
        -- addon controls; never infer or run a gameplay action.
        if focus and usable(focus) and focus.drControllerContext then focus:Click("RightButton") end
    end
end
local function release()
    held={};stick=nil
    if catcher then
        catcher:EnableGamePadButton(false)
        if catcher.EnableGamePadStick then catcher:EnableGamePadStick(false) end
        catcher:Hide()
    end
    if ring then ring:Hide() end
    if legend then legend:Hide() end
    host,focus=nil,nil
end
stop=release
local function acquire(nextHost)
    if nextHost==host then return true end
    release()
    if not catcher then
        catcher=CreateFrame("Frame",nil,UIParent)
        catcher.drControllerDecoration=true
        catcher:Hide()
        if type(catcher.EnableGamePadButton)~="function" then return false end
        local downOK=pcall(catcher.SetScript,catcher,"OnGamePadButtonDown",function(_,key)
            if blocked() or not host then release();return false end
            if type(key)~="string" or held[key] then return false end
            held[key]={time=0}
            if directions[key] then act(key) end
            return false
        end)
        local upOK=pcall(catcher.SetScript,catcher,"OnGamePadButtonUp",function(_,key)
            if not held[key] then return false end
            held[key]=nil
            if not directions[key] then act(key) end
            refresh()
            return false
        end)
        if not downOK or not upOK then catcher=nil;return false end
        catcher:EnableGamePadButton(false)
        if catcher.EnableGamePadStick then
            pcall(catcher.SetScript,catcher,"OnGamePadStick",function(_,name,x,y,len)
                if name=="Right" or name=="RIGHT" or name=="right" then
                    stick=num(y) and math.abs(y)>.35 and y or nil
                end
                return false
            end)
            catcher:EnableGamePadStick(false)
        end
        ring=CreateFrame("Frame",nil,catcher)
        ring.drControllerDecoration=true
        ring:EnableMouse(false);ns.Style.Border(ring,ns.Style.color.gold,2)
        legend=ns.Style.Text(catcher,"D-pad: Move  •  A: Select  •  B: Back  •  LB/RB: Tabs  •  R stick: Scroll",12,ns.Style.color.pale)
        if ns.Localization then ns.Localization.Bind(legend,"D-pad: Move  •  A: Select  •  B: Back  •  LB/RB: Tabs  •  R stick: Scroll") end
        legend:SetPoint("BOTTOM",catcher,"BOTTOM",0,6)
    end
    if not catcher or not catcher.EnableGamePadButton then return false end
    host=nextHost
    catcher:SetParent(host);catcher:ClearAllPoints();catcher:SetAllPoints(host)
    catcher:SetFrameStrata(host:GetFrameStrata())
    catcher:SetFrameLevel(host:GetFrameLevel()+90)
    catcher:Show();catcher:EnableGamePadButton(true)
    if catcher.EnableGamePadStick then catcher:EnableGamePadStick(true) end
    legend:Show();repair()
    return true
end
refresh=function()
    if consolePortPresent() then
        -- Release the native catcher BEFORE handing off to ConsolePort.
        stop();driver:Hide();syncConsolePort();return
    end
    if not forever then stop();driver:Hide();return end
    local nextHost=top()
    local sleep=not nextHost or combat() or NoConnectedPad()
    driver:SetShown(not sleep)
    if sleep or not inHand or not padAvailable() or blocked() then stop();return end
    if acquire(nextHost) and (not focus or not usable(focus)) then repair() end
end
function P.RegisterWindow(f)
    if not f or registered[f] then return end
    registered[f]=true
    f:HookScript("OnShow",function()
        if call(IsUsingGamepad)==true and mouseGrace<=0 then inHand=true end
        refresh()
    end)
    f:HookScript("OnHide",function()if host==f then stop() end;refresh() end)
    if consolePortPresent() then refresh() end
end
-- Reports the chosen provider, not whether a real controller is connected.
function P.Provider()
    if consolePortPresent() then
        return addonLoaded("ConsolePort_Cursor") and type(_G.ConsolePort)=="table"
            and type(_G.ConsolePort.AddInterfaceCursorFrame)=="function" and "CONSOLEPORT" or "CONSOLEPORT_PENDING"
    end
    return forever and "FOREVER_NATIVE" or "NONE"
end
function P.IsActive()return host~=nil end
function P.HasWindow()return host~=nil end
function P.GetDiagnosticResources()
    return {driver=visible(driver) and 1 or 0,capture=host and 1 or 0}
end
function P.Stop()inHand=false;stop()end
local elapsed,scrollWait=0,0
driver:SetScript("OnUpdate",function(_,dt)
    mouseGrace=math.max(0,mouseGrace-dt)
    elapsed=elapsed+dt;scrollWait=scrollWait-dt
    -- Connected or uncertain devices retain a bounded input-discovery fallback.
    local interval=(host or inHand or mouseGrace>0) and .15 or .35
    if elapsed>=interval then
        elapsed=0
        local using=call(IsUsingGamepad)
        if using~=lastUsing then lastUsing=using;if using==true and mouseGrace<=0 then inHand=true end end
        if mouseGrace<=0 and not inHand and padAvailable() then
            for key in pairs(directions) do if call(IsKeyDown,key)==true then inHand=true;break end end
        end
        refresh()
        if host then repair() end
    end
    if host and not blocked() then
        for key,state in pairs(held) do
            if directions[key] then
                state.time=state.time+dt
                if state.time>=.38 then state.time=.29;move(key) end
            end
        end
        if stick and scrollWait<=0 then scrollWait=.12;scroll(stick>0 and 1 or -1) end
    end
end)
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" then
        if arg=="ConsolePort" or arg=="ConsolePort_Cursor" then
            refresh()
            if ns.Options and ns.Options.RefreshIntegrations then ns.Options.RefreshIntegrations() end
        end
        return
    elseif event=="PLAYER_REGEN_DISABLED" then fighting=true;stop();driver:Hide();return
    elseif event=="PLAYER_REGEN_ENABLED" then fighting=false
    elseif event=="GAME_PAD_ACTIVE_CHANGED" then inHand=arg==true
    elseif event=="INPUT_DEVICE_INTERFACE_TRANSITION" then
        if call(IsUsingGamepad)==true and mouseGrace<=0 then inHand=true end
    elseif event=="GLOBAL_MOUSE_DOWN" then
        if call(IsGamePadCursorControlEnabled)~=true then mouseGrace=.5;inHand=false;stop();return end
    elseif event=="GAME_PAD_DISCONNECTED" then inHand=false;stop()
    elseif event=="PLAYER_ENTERING_WORLD" then inHand=false;stop() end
    refresh()
end)
for _,event in ipairs({"ADDON_LOADED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do
    pcall(driver.RegisterEvent,driver,event)
end
if forever then
    for _,event in ipairs({"GAME_PAD_ACTIVE_CHANGED","GAME_PAD_CONNECTED","GAME_PAD_DISCONNECTED","GAME_PAD_CONFIGS_CHANGED","INPUT_DEVICE_INTERFACE_TRANSITION","CVAR_UPDATE","GLOBAL_MOUSE_DOWN","PLAYER_ENTERING_WORLD"}) do
        local ok,result=pcall(driver.RegisterEvent,driver,event)
        deviceWake[event]=ok and result~=false
    end
end
P.RegisterWindow(ns.Window.frame)
for _,name in ipairs({"DuelsReimaginedHandbook","DuelsReimaginedPlayerCard","DuelsReimaginedDiagnosticsWindow"}) do
    if _G[name] then P.RegisterWindow(_G[name]) end
end

refresh()
if ns.Options and ns.Options.RefreshIntegrations then ns.Options.RefreshIntegrations() end
