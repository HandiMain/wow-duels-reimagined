local _,ns=...
-- A single transient native world-map overlay. Never tracks player positions,
-- takes ownership of third-party navigation or changes the actual duel boundary.
local M={};ns.TournamentMeetingMap=M
local T,S,C,safe=ns.TournamentState,ns.Style,ns.Style.color,ns.RuntimeSafety
local v={radius=35,dots={}}
local function Read(fn,...)
    local ok,a,b=safe.ReadFive(fn,...)
    if ok then return a,b end
end
local function CanOpen()
    local ok,combat=safe.ReadFive(InCombatLockdown)
    if not ok or combat~=false then return false end
    if type(IsInInstance)=="function" then
        local readable,inside=safe.ReadFive(IsInInstance)
        if not readable or inside~=false then return false end
    end
    return true
end
local function Zone(map)
    if not C_Map then return nil end
    local info=Read(C_Map.GetMapInfo,map)
    local ok,kind=safe.Field(info,"mapType")
    if not ok or kind~=(Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3) then return nil end
    return info
end
local function Dimensions(map)
    local w,h=Read(C_Map and C_Map.GetMapWorldSize,map)
    if type(w)=="number" and type(h)=="number" and w>0 and h>0 and w<1e8 and h<1e8 then return w,h end
end
-- The normal DR window is DIALOG, while the native map can be lower.
-- Yield only our own frame, without hiding it (which ends rehearsals and
-- other UI lifecycles), or changing Blizzard's strata/parent/scale.
local layers={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
local function RestoreWindowLayer()
    local lease=v.windowLayer;v.windowLayer=nil
    if not lease then return end
    -- Do not overwrite another owner's subsequent intentional layer change.
    if Read(lease.frame.GetFrameStrata,lease.frame)==lease.temporary then
        pcall(lease.frame.SetFrameStrata,lease.frame,lease.original)
    end
end
local function YieldWindowLayer(map)
    local frame=ns.Window and ns.Window.frame
    if not frame or not frame:IsShown() then return true end
    local current=Read(frame.GetFrameStrata,frame)
    local native=Read(map.GetFrameStrata,map)
    if not layers[current] or not layers[native] then return false end
    if layers[native]>layers[current] then return true end
    local target="BACKGROUND"
    if current~=target then
        v.windowLayer={frame=frame,original=current,temporary=target}
        if not pcall(frame.SetFrameStrata,frame,target) or Read(frame.GetFrameStrata,frame)~=target then
            RestoreWindowLayer();return false
        end
    end
    if native==target then
        if not pcall(map.Raise,map) then RestoreWindowLayer();return false end
    end
    return true
end
local function Close()
    v.resolver=nil;v.callback=nil;v.token=nil;v.mode=nil;v.armed=nil
    if v.capture then v.capture:Hide() end
    if v.pin then v.pin:Hide() end
    if v.ring then v.ring:Hide() end
    if v.panel then v.panel:Hide();v.panel:UnregisterEvent("PLAYER_REGEN_DISABLED");v.coords:ClearFocus() end
    RestoreWindowLayer()
end
local function Current()
    if v.mode=="view" then
        local ok,t=pcall(v.resolver)
        return ok and T.ParseMeeting(t) and t or nil
    end
    return v.token
end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Label(p,size,color,x,y,w,h)
    local f=S.Text(p,"",size,color);Place(f,p,x,y,w,h);f:SetJustifyH("LEFT");f:SetWordWrap(true);return f
end
local function Button(p,label,x,y,w,h,fn)
    local b=S.Action(p,label,"footer",{plate="dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    Place(b,p,x,y,w,h);b:SetScript("OnClick",fn);return b
end
local function Update()
    if not v.panel or not v.panel:IsShown() then return end
    if not CanOpen() then Close();return end
    local token=Current()
    if v.mode=="view" and not token then Close();return end
    local p=T.ParseMeeting(token)
    local map=Read(v.map.GetMapID,v.map)
    local valid=map and Zone(map)
    v.pin:Hide();v.ring:Hide()
    local w,h=Read(v.canvas.GetWidth,v.canvas),Read(v.canvas.GetHeight,v.canvas)
    local note=v.mode=="edit" and "Navigate to a zone map, then choose its meeting center." or "Organizer's published meeting point."
    if v.armed then note="Click the map to select the center. Cancel pick to navigate again." end
    v.capture:SetShown(v.armed==true and valid~=nil)
    if p then
        if not valid or map~=p.map then
            note="Open the selected zone to see the meeting area."
        elseif type(w)=="number" and type(h)=="number" and w>0 and h>0 then
            local cx,cy=p.x*w,p.y*h
            local zoom=Read(v.map.GetCanvasScale,v.map)
            if type(zoom)~="number" or zoom<=0 or zoom>100 then zoom=1 end
            local half=12/zoom
            Place(v.pin,v.canvas,cx-half,cy-half,half*2,half*2);v.pin:Show()
            if p.radius>0 then
                local mw,mh=Dimensions(map)
                if mw then
                    local rx,ry=p.radius*w/mw,p.radius*h/mh
                    -- Parent canvas scales with native pan/zoom. A symbolic ring
                    -- only when the true radius is too small to read; say so.
                    local symbolic=math.min(rx,ry)*zoom<15
                    if symbolic then rx,ry=18/zoom,18/zoom end
                    for i,dot in ipairs(v.dots) do
                        local a=(i-1)*math.pi*2/#v.dots
                        dot:ClearAllPoints();dot:SetPoint("CENTER",v.canvas,"TOPLEFT",cx+math.cos(a)*rx,-cy+math.sin(a)*ry)
                        dot:SetSize(2/zoom,2/zoom)
                    end
                    v.ring:Show()
                    note=symbolic and "Symbolic ring at this map scale · planned area, not duel boundary." or "Scaled meeting area · not the actual duel boundary."
                else note="Map size unavailable; center shown without a radius." end
            elseif not v.armed then note="Point only · no meeting radius." end
        end
    end
    if v.armed then note="Click a zone map to choose the center, or cancel pick." end
    local text=token and T.MeetingText(token) or "No meeting point selected"
    if v.coords:GetText()~=text then v.coords:SetText(text) end
    v.note:SetText(note)
    local edit=v.mode=="edit"
    v.pick:SetShown(edit);v.confirm:SetShown(edit);v.clear:SetShown(edit)
    v.pick:SetEnabled(valid~=nil or v.armed==true)
    v.pick.label:SetText(v.armed and "Cancel Pick" or "Pick Center")
    v.confirm:SetEnabled(p~=nil);v.clear:SetEnabled(p~=nil)
    v.showMap:SetShown(p~=nil and map~=p.map);v.waypoint:SetShown(not edit and p~=nil)
    v.waypoint:SetEnabled(p~=nil and C_Map~=nil and type(C_Map.SetUserWaypoint)=="function" and Zone(p.map)~=nil and Read(C_Map and C_Map.CanSetUserWaypointOnMap,p.map)==true and UiMapPoint~=nil and type(UiMapPoint.CreateFromCoordinates)=="function")
    for i,b in ipairs(v.radii) do
        b:SetShown(edit)
        if b.plate and b.plate.SetStyle then b.plate:SetStyle(v.radius==v.presets[i] and "gold" or "dark") end
    end
end
M.Refresh=Update
local function ShowZone()
    if not CanOpen() then return end
    local p=T.ParseMeeting(Current())
    if p and Zone(p.map) then pcall(v.map.SetMapID,v.map,p.map);Update() end
end
local function SetWaypoint()
    if not CanOpen() then return end
    local p=T.ParseMeeting(Current())
    if not p or not Zone(p.map) or Read(C_Map and C_Map.CanSetUserWaypointOnMap,p.map)~=true
        or not UiMapPoint or type(UiMapPoint.CreateFromCoordinates)~="function" then return end
    local point=Read(UiMapPoint.CreateFromCoordinates,p.map,p.x,p.y)
    if not point then return end
    local ok=pcall(C_Map.SetUserWaypoint,point)
    if ok then
        if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint)=="function" then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint,true) end
        v.note:SetText("Waypoint requested. Use the native navigation indicator.")
    else v.note:SetText("Waypoint unavailable; copy the coordinates instead.") end
end
local function Build(map,canvas)
    v.map,v.canvas=map,canvas
    v.ring=CreateFrame("Frame",nil,canvas);v.ring:SetAllPoints(canvas);v.ring:EnableMouse(false);v.ring:Hide()
    for i=1,48 do
        local t=v.ring:CreateTexture(nil,"OVERLAY");t:SetColorTexture(1,.75,.26,.88);v.dots[i]=t
    end
    v.pin=CreateFrame("Frame",nil,canvas);v.pin:EnableMouse(false);v.pin:Hide()
    local icon=v.pin:CreateTexture(nil,"OVERLAY");icon:SetAllPoints()
    icon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
    v.capture=CreateFrame("Button",nil,canvas);v.capture:SetAllPoints(canvas);v.capture:SetFrameLevel(canvas:GetFrameLevel()+50);v.capture:Hide()
    v.capture:RegisterForClicks("LeftButtonUp")
    v.capture:SetScript("OnClick",function()
        if not v.armed or v.mode~="edit" or not CanOpen() then return end
        local id=Read(map.GetMapID,map)
        if not id or not Zone(id) then return end
        local x,y=Read(map.GetNormalizedCursorPosition,map)
        local token=T.MakeMeeting(id,x,y,v.radius)
        if token then v.token=token;v.armed=nil;Update() end
    end)
    local p=CreateFrame("Frame",nil,map);v.panel=p;p:SetSize(352,226);p:SetPoint("TOPLEFT",map,"TOPLEFT",12,-74)
    p:SetFrameStrata("FULLSCREEN_DIALOG");p:EnableMouse(true);S.Fill(p,C.body);S.Border(p,C.goldDim)
    v.title=Label(p,19,C.pale,12,8,290,27)
    Button(p,"X",312,8,30,27,Close)
    v.coords=CreateFrame("EditBox",nil,p);Place(v.coords,p,12,40,328,30);v.coords:SetAutoFocus(false)
    v.coords:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",12,"");S.BindFont(v.coords,12);v.coords:SetTextColor(unpack(C.text))
    S.Fill(v.coords,C.nav);S.Border(v.coords,C.goldDim);v.coords:SetTextInsets(5,5,0,0)
    v.coords:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
    v.coords:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    v.coords:SetScript("OnTextChanged",function(self,user)if user then self:SetText(T.MeetingText(Current()) or "No meeting point selected") end end)
    v.note=Label(p,12,C.muted,12,75,328,45)
    v.presets={0,20,35,50};v.radii={}
    for i,r in ipairs(v.presets) do
        local radius=r
        v.radii[i]=Button(p,r==0 and "Point" or r.." yd",12+(i-1)*83,124,80,27,function()
            v.radius=radius;local point=T.ParseMeeting(v.token)
            if point then v.token=T.MakeMeeting(point.map,point.x,point.y,radius) end
            Update()
        end)
    end
    v.pick=Button(p,"Pick Center",12,156,158,29,function()v.armed=not v.armed;Update()end)
    v.confirm=Button(p,"Confirm Zone",182,156,158,29,function()
        if v.mode~="edit" or not CanOpen() or not T.ParseMeeting(v.token) then return end
        local fn,token=v.callback,v.token;Close();if fn then fn(token) end
    end)
    v.clear=Button(p,"Clear Zone",12,190,158,27,function()
        if v.mode~="edit" then return end
        local fn=v.callback;Close();if fn then fn(nil) end
    end)
    v.showMap=Button(p,"Show Zone Map",182,190,158,27,ShowZone)
    v.waypoint=Button(p,"Set Waypoint",12,124,328,35,SetWaypoint)
    v.copy=Button(p,"Select Coordinates",12,164,158,30,function()v.coords:SetFocus();v.coords:HighlightText();v.note:SetText("Press Ctrl+C (Cmd+C on Mac) to copy.")end)
    -- Separate copy placement in the read-only player view; no click overlap.
    v.copy:Hide()
    p:SetScript("OnEvent",Close)
    p:SetScript("OnHide",function()if v.mode then Close() end end)
    map:HookScript("OnHide",Close)
    if ns.Window and ns.Window.frame then
        ns.Window.frame:HookScript("OnHide",function()if v.mode then Close()end end)
    end
    canvas:HookScript("OnSizeChanged",Update)
    if EventRegistry and type(EventRegistry.RegisterCallback)=="function" then
        EventRegistry:RegisterCallback("MapCanvas.MapSet",function()Update()end,M)
    elseif type(hooksecurefunc)=="function" then hooksecurefunc(map,"SetMapID",Update) end
    if type(hooksecurefunc)=="function" and type(map.OnCanvasScaleChanged)=="function" then
        hooksecurefunc(map,"OnCanvasScaleChanged",Update)
    end
    p:Hide()
end
local function Open(mode,token,resolver,callback,rehearsal)
    if not CanOpen() then return false end
    if not WorldMapFrame or not WorldMapFrame:IsShown() then
        if type(ToggleWorldMap)~="function" or not pcall(ToggleWorldMap) then return false end
    end
    local map=WorldMapFrame
    if not map or not map:IsShown() or type(map.GetCanvas)~="function" or type(map.GetMapID)~="function"
        or type(map.SetMapID)~="function" or type(map.GetNormalizedCursorPosition)~="function" then return false end
    local canvas=Read(map.GetCanvas,map)
    if not canvas then return false end
    Close()
    if not v.panel then Build(map,canvas) end
    if v.canvas~=canvas or not YieldWindowLayer(map) then return false end
    v.mode,v.token,v.resolver,v.callback=mode,token,resolver,callback
    local point=T.ParseMeeting(token);v.radius=point and point.radius or 35
    v.title:SetText(rehearsal and (mode=="edit" and "TEST · Choose Meeting Zone" or "TEST · Published Meeting Zone") or mode=="edit" and "Choose Meeting Zone" or "Tournament Meeting Zone")
    v.copy:SetShown(mode=="view")
    v.panel:Show();v.panel:RegisterEvent("PLAYER_REGEN_DISABLED")
    if point then ShowZone() end
    Update();return true
end
function M.Edit(token,callback,rehearsal)
    if type(callback)~="function" then return false end
    return Open("edit",token,nil,callback,rehearsal)
end
function M.View(resolver,rehearsal)
    if type(resolver)~="function" then return false end
    local ok,token=pcall(resolver)
    if not ok or not T.ParseMeeting(token) then return false end
    return Open("view",token,resolver,nil,rehearsal)
end
M.Close=Close
