local _,ns=...
-- Temporary solo projection experiment; no waypoint writes or live duel changes.
local P={};ns.WorldBoundaryPreview=P
local S=ns.RuntimeSafety
local pi,sin,cos,sqrt,abs=math.pi,math.sin,math.cos,math.sqrt,math.abs
local function num(v)
    return type(v)=="number" and v==v and abs(v)<math.huge and v or nil
end
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d=pcall(fn,...)
    if not ok or not S.Accessible(a) or not S.Accessible(b) or not S.Accessible(c) or not S.Accessible(d) then return end
    return a,b,c,d
end
local function field(o,k)
    if not S.Accessible(o) or o==nil then return end
    return read(function()return o[k] end)
end
local function method(o,k,...)return read(field(o,k),o,...)end
local function xy(v)
    local x,y=method(v,"GetXY")
    if x==nil then x,y=field(v,"x"),field(v,"y") end
    return num(x),num(y)
end
local function atan2(y,x)
    if math.atan2 then return math.atan2(y,x) end
    if x>0 then return math.atan(y/x) end
    if x<0 then return math.atan(y/x)+(y>=0 and pi or -pi) end
    return y>=0 and pi/2 or -pi/2
end
-- Analytic pinhole inversion: squared pivot-to-marker length determines
-- depth by quadratic; recover pitch from its vertical component and yaw
-- from its horizontal bearing. Restrict to a distant marker and down-view.
function P.Solve(dx,dy,dz,zoom,focal,w,h,sx,sy,pivot)
    local u,v=(sx-w/2)/focal,(sy-h/2)/focal
    local z=dz-pivot
    if sqrt(dx*dx+dy*dy)<=zoom+8 then return end
    local s=u*u+v*v
    local disc=(1+s)*(dx*dx+dy*dy+z*z)-s*zoom*zoom
    if disc<=0 then return end
    local depth=(zoom+sqrt(disc))/(1+s)
    local a,b=depth-zoom,depth*v
    if a<=0 then return end
    local norm=sqrt(a*a+b*b)
    if norm<=0 or abs(z)>norm then return end
    local pitch=atan2(b,a)-math.asin(z/norm)
    if pitch<.035 or pitch>1.22 then return end
    local forward=a*cos(pitch)+b*sin(pitch)
    if forward<=0 then return end
    local yaw=atan2(dy,dx)+atan2(depth*u,forward)
    return {yaw=yaw,pitch=pitch,zoom=zoom,focal=focal,w=w,h=h,pivot=pivot}
end
function P.Project(c,dx,dy,dz)
    local a=dx*cos(c.yaw)+dy*sin(c.yaw)
    local b=dx*sin(c.yaw)-dy*cos(c.yaw)
    local z=dz-c.pivot
    local d=c.zoom+a*cos(c.pitch)-z*sin(c.pitch)
    if d<2 then return end
    local x=c.w/2+c.focal*b/d
    local y=c.h/2+c.focal*(a*sin(c.pitch)+z*cos(c.pitch))/d
    if num(x) and num(y) then return x,y,d end
end
local function pos()
    local n,w,z,m=read(UnitPosition,"player")
    if num(n) and num(w) and num(z) and num(m) then return n,w,z,m end
end
local function world(m,v)
    if not m or not v then return end
    local id,p=read(C_Map and C_Map.GetWorldPosFromMapPos,m,v)
    local n,w=xy(p)
    if num(id) and n and w then return id,n,w end
end
local function pin()
    local p=read(C_Map and C_Map.GetUserWaypoint)
    local m,v=num(field(p,"uiMapID")),field(p,"position")
    local x,y=xy(v)
    if not m or not x or not y then return end
    local id,n,w=world(m,v)
    if id then return {m=m,x=x,y=y,id=id,n=n,w=w} end
end
local function same(a,b)
    return a and b and a.m==b.m and abs(a.x-b.x)<1e-6 and abs(a.y-b.y)<1e-6
end
local function tracked()
    local s=C_SuperTrack
    if not s then return false end
    local v=read(s.IsSuperTrackingUserWaypoint)
    if v~=nil then return v==true end
    local k=Enum and Enum.SuperTrackingType and Enum.SuperTrackingType.UserWaypoint
    return k~=nil and read(s.GetHighestPrioritySuperTrackingType)==k
end
local function eligible()
    if not ns.Client.IsSupported() or read(IsInInstance)~=false or read(InCombatLockdown)~=false then return false end
    if read(UnitIsDeadOrGhost,"player")~=false or read(IsMounted)~=false or read(IsSwimming)~=false or read(IsFlying)~=false then return false end
    if type(IsIndoors)=="function" and read(IsIndoors)~=false then return false end
    local s=ns.DuelDetection.GetSnapshot()
    return s.state=="idle" and not s.active and not s.challenge
end
local RADIUS,COUNT,SECONDS=20,96,60
local frame,caption,dots,session
local function clear()
    if dots then for i=1,#dots do dots[i]:Hide() end end
end
local function stop()
    session=nil
    if frame then frame:SetScript("OnUpdate",nil);frame:UnregisterAllEvents();clear();frame:Hide() end
end
local function status(s)
    clear();caption:SetText("WORLD CIRCLE PREVIEW - "..s)
end
local function makeFrame()
    if frame then return end
    frame=CreateFrame("Frame",nil,UIParent)
    frame:SetAllPoints(UIParent);frame:SetFrameStrata("BACKGROUND");frame:SetFrameLevel(1)
    frame:EnableMouse(false);frame:Hide()
    caption=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
    caption:SetPoint("TOP",frame,"TOP",0,-100)
    dots={}
    for i=1,COUNT do
        local d=frame:CreateTexture(nil,"ARTWORK")
        d:SetColorTexture(1,.72,.24,.85);d:Hide();dots[i]=d
    end
    frame:SetScript("OnEvent",stop)
end
local function paint()
    local s=session
    if not eligible() then stop();return end
    local n,w,z,m=pos()
    if not n then status("player position unavailable");return end
    if m~=s.map or not same(pin(),s.pin) then stop();return end
    if not tracked() then status("track the original waypoint");return end
    local nav=C_Navigation
    if not nav or read(nav.WasClampedToScreen)~=false or read(nav.HasValidScreenPosition)~=true then
        status("waypoint off screen or validity unavailable");return
    end
    local marker=read(nav.GetFrame)
    if method(marker,"IsShown")~=true then status("waypoint not visible");return end
    local x,y=method(marker,"GetCenter")
    local scale,own=num(method(marker,"GetEffectiveScale")),num(method(frame,"GetEffectiveScale"))
    local width,height=num(method(frame,"GetWidth")),num(method(frame,"GetHeight"))
    x,y=num(x),num(y)
    if not x or not y or not scale or not own or own<=0 or scale<=0 or not width or not height or width<=0 or height<=0 then
        status("screen geometry unavailable");return
    end
    x,y=x*scale/own,y*scale/own
    if x<20 or y<20 or x>width-20 or y>height-20 then status("waypoint near screen edge");return end
    local zoom=num(read(GetCameraZoom))
    if not zoom or zoom<2 or zoom>40 then status("use third-person camera");return end
    local d=num(read(nav.GetDistance))
    local dx,dy=s.pn-n,s.pw-w
    local horizontal=sqrt(dx*dx+dy*dy)
    if not d or horizontal<zoom+8 or horizontal>180 or abs(d-horizontal)>3 then
        status("use a visible waypoint farther ahead on level ground");return
    end
    if abs(z-s.z)>1.5 then status("return to level ground");return end
    local fov=tonumber(read(GetCVar,"cameraFov"))
    if not num(fov) or fov<30 or fov>150 then fov=90 end
    -- Experimental diagonal FOV assumption, not measured on Retail.
    local focal=height*sqrt(337)/(18*math.tan(fov*pi/360))
    local c=P.Solve(dx,dy,s.z-z,zoom,focal,width,height,x,y,1.8)
    if not c then status("camera solution unavailable");return end
    local mx,my=P.Project(c,dx,dy,s.z-z)
    if not mx or abs(mx-x)>2 or abs(my-y)>2 then status("camera residual too large");return end
    local visible=0
    for i=1,COUNT do
        local a=(i-1)*2*pi/COUNT
        local px,py,depth=P.Project(c,s.n-n+RADIUS*cos(a),s.w-w+RADIUS*sin(a),s.z-z)
        local dot=dots[i]
        if px and px>=8 and py>=8 and px<=width-8 and py<=height-8 then
            local size=math.max(2,math.min(8,160/depth))
            dot:ClearAllPoints();dot:SetPoint("CENTER",frame,"BOTTOMLEFT",px,py)
            dot:SetSize(size,size*.65);dot:Show();visible=visible+1
        else dot:Hide() end
    end
    caption:SetText(string.format("WORLD CIRCLE PREVIEW - ESTIMATED / FLAT GROUND | %d/%d dots",visible,COUNT))
end
function P.Toggle()
    if session then stop();return "World circle preview stopped." end
    if not eligible() then return "World circle preview: stand outdoors, alive, unmounted, out of combat and not dueling." end
    local n,w,z,m=pos()
    if not n then return "World circle preview: player position unavailable." end
    local p=pin()
    if not p or not tracked() then return "World circle preview: place and track a manual map waypoint 40-100 yards ahead on flat ground." end
    local ui=read(C_Map and C_Map.GetBestMapForUnit,"player")
    local vec=ui and read(C_Map and C_Map.GetPlayerMapPosition,ui,"player")
    local id,a,b=world(ui,vec)
    if not id or id~=m or p.id~=m then return "World circle preview: map coordinates unavailable or incompatible." end
    local direct=(a-n)^2+(b-w)^2
    local swapped=(b-n)^2+(a-w)^2
    if math.min(direct,swapped)>25 or abs(direct-swapped)<1 then return "World circle preview: coordinate axes not verified." end
    local pn,pw=p.n,p.w
    if swapped<direct then pn,pw=pw,pn end
    makeFrame()
    session={n=n,w=w,z=z,map=m,pin=p,pn=pn,pw=pw,elapsed=0,age=0}
    frame:RegisterEvent("PLAYER_ENTERING_WORLD");frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:SetScript("OnUpdate",function(_,dt)
        local s=session
        if not s then return end
        s.age=s.age+dt;s.elapsed=s.elapsed+dt
        if s.age>=SECONDS then stop();return end
        if s.elapsed>=.05 then s.elapsed=0;paint() end
    end)
    frame:Show();paint()
    return "World circle preview: estimated 20-yard ring, 60 seconds. Repeat command to stop. No waypoint changes."
end
