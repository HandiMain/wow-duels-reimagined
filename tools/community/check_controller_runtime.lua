-- Offline controller geometry and Retail gate; no real client input claimed.
local path="addon/DuelsReimagined/UI/Controller.lua"
local n={Client={IsForever=function()return false end}}
assert(loadfile(path))("DuelsReimagined",n)
assert(n.Controller==nil,"Retail must not allocate a controller input owner")
local scripts={}
local function Frame()
    local f={shown=false}
    function f:Hide()self.shown=false end
    function f:SetShown(v)self.shown=v end
    function f:IsVisible()return self.shown end
    function f:HookScript()end
    function f:SetScript(key,fn)scripts[key]=fn end
    function f:RegisterEvent()end
    return f
end
local oldCreate=CreateFrame
CreateFrame=Frame
n={Client={IsForever=function()return true end},Window={frame=Frame()}}
assert(loadfile(path))("DuelsReimagined",n)
local choose=assert(n.Controller.Choose)
local a={x=0,y=0,l=-10,t=10}
local b={x=30,y=0,l=20,t=10}
local c={x=15,y=40,l=5,t=50}
local d={x=0,y=-30,l=-10,t=-20}
local rows={a,b,c,d}
assert(choose(rows,nil,0,1)==c)
assert(choose(rows,a,1,0)==b)
assert(choose(rows,a,0,1)==c)
assert(choose(rows,a,0,-1)==d)
assert(choose(rows,a,-1,0)==nil)
assert(not n.Controller.IsActive())
scripts.OnEvent(nil,"PLAYER_REGEN_DISABLED")
assert(not n.Controller.IsActive())
CreateFrame=oldCreate
print("Forever controller focus geometry and Retail gate: PASS (offline)")

-- Isolated client environments: exercise the shipped provider lifecycle with
-- real module loading and mock frame/ConsolePort APIs, never live input.
local function Integration(forever,initialCore,initialCursor)
    local env=setmetatable({}, {__index=_G})
    env._G=env
    local loaded={ConsolePort=initialCore,ConsolePort_Cursor=initialCursor}
    local calls,frames={},{}
    local combat=false
    local devices={1}
    local function Frame(name,parent)
        local f={shown=false,name=name,parent=parent,scripts={},enabled=false}
        frames[#frames+1]=f
        if name then env[name]=f end
        function f:GetName()return self.name end
        function f:GetParent()return self.parent end
        function f:SetParent(p)self.parent=p end
        function f:IsVisible()return self.shown end
        function f:IsProtected()return false end
        function f:IsForbidden()return false end
        function f:GetFrameStrata()return "DIALOG" end
        function f:GetFrameLevel()return 1 end
        function f:GetObjectType()return "Frame" end
        function f:GetChildren()end
        function f:GetScript(key)return self.scripts[key]end
        function f:SetScript(key,fn)self.scripts[key]=fn end
        function f:HookScript(key,fn)
            local old=self.scripts[key]
            self.scripts[key]=function(...)if old then old(...) end;fn(...)end
        end
        function f:SetShown(v)
            local old=self.shown;self.shown=v
            if old~=v then local fn=self.scripts[v and "OnShow" or "OnHide"];if fn then fn(self)end end
        end
        function f:Show()self:SetShown(true)end
        function f:Hide()self:SetShown(false)end
        function f:RegisterEvent()end
        function f:EnableGamePadButton(v)self.enabled=v end
        function f:EnableGamePadStick(v)self.sticks=v end
        function f:EnableMouse()end
        function f:SetPoint()end
        function f:ClearAllPoints()end
        function f:SetAllPoints()end
        function f:SetFrameLevel()end
        function f:SetFrameStrata()end
        return f
    end
    env.CreateFrame=function(_,name,parent)return Frame(name,parent)end
    env.UIParent=Frame()
    env.C_AddOns={IsAddOnLoaded=function(name)return loaded[name]==true end}
    env.C_GamePad={IsEnabled=function()return true end,GetAllDeviceIDs=function()return devices end}
    env.InputUtil={IsGamepadUIEnabled=function()return true end}
    env.IsUsingGamepad=function()return true end
    env.InCombatLockdown=function()return combat end
    env.issecretvalue=function()return false end
    env.GetCurrentKeyBoardFocus=function()return nil end
    env.GameMenuFrame=false;env.SettingsPanel=false;env.InterfaceOptionsFrame=false
    env.StaticPopup_Visible=function()return false end
    for i=1,4 do env["StaticPopup"..i]=false end
    local root=Frame("DuelsReimaginedWindow")
    env.UISpecialFrames={"DuelsReimaginedWindow","OtherAddonWindow"}
    Frame("OtherAddonWindow")
    local hud=Frame("DuelsReimaginedDuelHUD")
    local function EnableCore()
        loaded.ConsolePort=true
        env.ConsolePort={AddInterfaceCursorFrame=function(self,name)
            assert(loaded.ConsolePort_Cursor and not combat,"register only loaded cursor outside combat")
            assert(self==env.ConsolePort and env[name] and name:match("^DuelsReimagined"))
            for _,f in ipairs(frames) do assert(not f.enabled and not f.sticks,"native catcher must be released before ConsolePort") end
            calls[#calls+1]=name;return true
        end}
    end
    if initialCore then EnableCore() end
    local n={Client={IsForever=function()return forever end,IsRetail=function()return not forever end},
        Window={frame=root},Style={Border=function()end,color={gold={},pale={}},Text=function()return Frame()end}}
    local fn=assert(loadfile(path));setfenv(fn,env);fn("DuelsReimagined",n)
    local driver=frames[#frames]
    -- Only the event driver is allocated at load; no native catcher on Retail.
    assert(driver.scripts.OnEvent)
    local function Event(event,arg)driver.scripts.OnEvent(driver,event,arg)end
    local function Count(name)local count=0;for _,v in ipairs(calls)do if v==name then count=count+1 end end;return count end
    root:Show()
    if initialCore then assert(not n.Controller.IsActive())
    elseif forever then assert(n.Controller.Provider()=="FOREVER_NATIVE" and n.Controller.IsActive())
    else assert(n.Controller.Provider()=="NONE" and not n.Controller.IsActive() and not driver.shown) end
    if forever and not initialCore then
        devices={};Event("GAME_PAD_DISCONNECTED")
        assert(not driver.shown and n.Controller.GetDiagnosticResources().capture==0,"no connected pad sleeps")
        devices={1};Event("GAME_PAD_CONNECTED");assert(driver.shown,"device event wakes polling")
        Event("GAME_PAD_ACTIVE_CHANGED",true);assert(n.Controller.IsActive(),"native input reacquires")
        combat=true;Event("PLAYER_REGEN_DISABLED");assert(not driver.shown and not n.Controller.IsActive())
        combat=false;Event("PLAYER_REGEN_ENABLED");assert(driver.shown and n.Controller.IsActive())
    end
    if initialCore and initialCursor then assert(Count(root.name)==1)
    else assert(#calls==0) end
    if not initialCore then EnableCore();Event("ADDON_LOADED","ConsolePort") end
    assert(not n.Controller.IsActive())
    if not initialCursor then
        assert(n.Controller.Provider()=="CONSOLEPORT_PENDING" and #calls==0)
        combat=true;Event("PLAYER_REGEN_DISABLED")
        loaded.ConsolePort_Cursor=true;Event("ADDON_LOADED","ConsolePort_Cursor")
        assert(#calls==0,"combat defers cursor registration")
        combat=false;Event("PLAYER_REGEN_ENABLED")
    end
    assert(n.Controller.Provider()=="CONSOLEPORT" and Count(root.name)==1)
    local lazy=Frame("DuelsReimaginedPlayerCard")
    n.Controller.RegisterWindow(lazy);lazy:Show();lazy:Hide();lazy:Show()
    assert(Count(lazy.name)==1,"lazy root registered once")
    local popup=Frame("DuelsReimaginedChoicePopup1")
    env.UISpecialFrames[#env.UISpecialFrames+1]=popup.name
    n.Controller.RegisterWindow(popup);popup:Show();popup:Hide()
    assert(Count(popup.name)==1)
    Event("ADDON_LOADED","ConsolePort_Cursor")
    assert(#calls==3 and Count(hud.name)==0 and Count("OtherAddonWindow")==0)
    assert(not n.Controller.IsActive() and not driver.shown)
end
Integration(false,false,false)
Integration(false,true,true)
Integration(true,false,false)
Integration(true,true,false)
Integration(true,true,true)
print("ConsolePort provider integration: PASS (Retail/Forever, late load, combat defer, lazy windows, no double catcher)")
