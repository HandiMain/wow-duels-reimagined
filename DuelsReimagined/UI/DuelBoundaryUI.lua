local _,ns=...
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
-- All visuals consume one shared estimate; no additional positional polling.
local U={};ns.DuelBoundaryUI=U
local B,M,S=ns.DuelBoundary,ns.Motion,ns.Settings
local art="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local compass,view,marker,overlay,glow
local dots,cosines,sines={},{},{}
local gaugeCount=24
local targetAlpha,warningWeight
local phaseKey,turnKey={},{}
local turn,stage,side=0,nil,nil
local color={inside={.275,.93,.745},near={1,.675,.20},outside={1,.314,.216},returned={.345,.898,1},unavailable={.65,.62,.56}}
local accessible={inside={.24,.70,1},near={1,.82,.22},outside={1,.36,.15},unavailable=color.unavailable}
local named={green={.30,.90,.38},blue={.24,.70,1},teal={.12,.9,.82},gold={1,.82,.22},orange={1,.49,.15},
    red={1,.18,.12},violet={.78,.42,1},white={1,.96,.85}}
local c=color.unavailable
local function StateColor(state)
    local key=state=="returned" and "inside" or state
    local palette=S.Get("boundaryPalette")=="accessible" and accessible or color
    local pref=key=="inside" and "boundarySafeColor" or key=="near" and "boundaryNearColor" or key=="outside" and "boundaryOutsideColor"
    return pref and named[S.Get(pref)] or palette[state] or palette[key] or palette.unavailable
end
U.StateColor=StateColor
local ringOpacity,warningIntensity=.8,.65
local dragging,freePosition,mouseEnabled=false,nil,false
local function CanDrag()
    return B.IsPreviewing() and S.Get("boundaryCompass")==false
        and S.Get("boundaryShowCompass")==true
end
local function Plain(v)
    if type(issecretvalue)=="function" then local ok,s=pcall(issecretvalue,v);if not ok or s then return nil end end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return end
    local ok,v=pcall(fn,...);if ok then return Plain(v) end
end
local function Num(v)
    v=Plain(v);if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end
end
local function Tex(f,file,layer)
    local t=f:CreateTexture(nil,layer or "ARTWORK")
    t:SetTexture(art..file)
    return t
end
-- One view per surface. The shared motion driver interpolates light, never position data.
local width,height,axis=158,186,27
function U.LayoutSize() return width,height end
local pi,sin,cos=math.pi,math.sin,math.cos
local startArc,spanArc=.68*pi,1.64*pi
local function Pin(t,f,x,y)
    t:ClearAllPoints()
    t:SetPoint("CENTER",f,"CENTER",x,axis+y)
end
local function PlaceLight(t,f,x,y,alpha)
    if alpha<=.003 then t:Hide();return end
    Pin(t,f,x,y);t:SetAlpha(math.min(1,alpha));t:Show()
end
local function Tint(v,r,g,b)
    v.r,v.g,v.b=r,g,b
    for _,t in ipairs(v.tint) do t:SetVertexColor(r,g,b) end
    v.status:SetTextColor(.16+.84*r,.16+.84*g,.16+.84*b)
end
local function Mix(v,p)
    local target=v.color
    Tint(v,v.red+(target[1]-v.red)*p,v.green+(target[2]-v.green)*p,v.blue+(target[3]-v.blue)*p)
end
local function Draw(v,dt)
    local f=v.frame
    if not f:IsVisible() then return false end
    local quiet=S.Get("reduceMotion")
    local alarm=v.state=="outside"
    local alert=alarm or v.state=="near"
    local hot=alert or v.state=="returned"
    local intensity=v.intensity
    local speed=alarm and 6.7 or alert and 4 or 1.8
    v.time=v.time+dt;v.age=v.age+dt;v.phase=v.phase+dt*speed
    v.sweep=(v.sweep+dt*(alarm and .91 or .58))%1
    v.ripple=(v.ripple+dt*(alarm and 1.07 or .66))%1
    local t=v.time
    if v.mixing then
        local p=quiet and 1 or math.min(1,v.age/.42)
        Mix(v,p*p*(3-2*p));v.mixing=p<1
    end
    local breath=quiet and .52 or .5+.5*cos(v.phase)
    local burst=quiet and 0 or math.max(0,1-v.age/1.05)^2
    local flare=math.min(1,burst*1.6+(alarm and breath^3 or breath*.36))
    local light=hot or burst>.01
    v.halo:SetAlpha((alert and .37+flare*.32 or .22+flare*.15)*intensity)
    v.lens:SetAlpha((.14+.24*flare)*intensity)
    v.rail:SetAlpha(light and (.12+.19*flare)*intensity or 0)
    v.flash:SetAlpha(.74*burst*intensity)
    for i,wave in ipairs(v.waves) do
        local u=(v.ripple+(i-1)*.5)%1
        local size=128*(57+u*(alarm and 29 or 22))/56
        local a=(1-u)^1.8*intensity*(alarm and 1 or .54)
        if i==3 then size=128*(57+(1-burst)*39)/56;a=burst*.83
        elseif not hot or i==2 and not alarm then a=0 end
        wave:SetShown(not quiet and a>.005)
        if not quiet and a>.005 then wave:SetSize(size,size);wave:SetAlpha(a) end
    end
    local x=(v.sweep-.5)*140
    local shine=not quiet and light and .83*(1-math.abs(x)/84) or 0
    PlaceLight(v.upper,f,x,-64,shine)
    PlaceLight(v.lower,f,-x,-118,shine)
    local edge=startArc+spanArc*v.fill
    local u=t*.49%1
    local head=startArc+spanArc*v.fill*u
    PlaceLight(v.edge,f,51.5*cos(edge),-51.5*sin(edge),v.fill>0 and .92 or 0)
    PlaceLight(v.runner,f,51.5*cos(head),-51.5*sin(head),not quiet and v.fill>0 and .8*sin(u*pi) or 0)
    local dx,dy=-sin(v.angle),cos(v.angle)
    local power=v.aim and intensity or 0
    PlaceLight(v.beam,f,dx*31,dy*31,power*(.27+flare*.46))
    PlaceLight(v.tip,f,dx*37,dy*37,power*(.7+flare*.3))
    local size=16+14*flare
    v.tip:SetSize(size,size)
    for i,mark in ipairs(v.marks) do
        local p=quiet and .45 or (t*(alarm and 1.58 or .78)+(i-1)*.5)%1
        local r=62+10*p
        PlaceLight(mark,f,dx*r,dy*r,(i==1 or alert) and power*(quiet and .58 or sin(pi*p)) or 0)
    end
    for i,dot in ipairs(v.dust) do
        if not quiet and (light or i<=4) then
            local p=(t*dot.rate+dot.seed)%1
            local r=55+dot.seed*18+p*8+burst*11
            local a=dot.direction+t*.21
            local y=r*sin(a)+p*14
            PlaceLight(dot,f,r*cos(a),y,y> -54 and sin(pi*p)*(.4+.54*dot.seed)*intensity or 0)
        else dot:Hide() end
    end
    for i,tail in ipairs(v.trails) do
        if not quiet and alert and v.aim then
            local p=(t*tail.rate+tail.seed)%1
            local along,across=38-p*61,sin(i*2.4)*p*20+cos(p*5+i)*3
            PlaceLight(tail,f,dx*along+dy*across,dy*along-dx*across,sin(pi*p)*(1-p)*power)
        else tail:Hide() end
    end
    return not quiet
end
local function StopView(v)
    M.Stop(v);v.state=nil;v.color=nil;v.mixing=false
end
function U.CreateCompass(compass)
    compass:SetSize(width,height)
    local v={frame=compass,tint={},waves={},marks={},trails={},dust={},time=0,phase=0,sweep=0,ripple=0,angle=0}
    local function Lit(t)
        v.tint[#v.tint+1]=t;return t
    end
    local function Sprite(x,y,w,h,sizeX,sizeY,layer,level)
        local t=Tex(compass,"BoundarySpectral.png",layer)
        t:SetDrawLayer(layer,level)
        t:SetTexCoord((x+.5)/512,(x+w-.5)/512,(y+.5)/512,(y+h-.5)/512)
        t:SetSize(sizeX,sizeY);Pin(t,compass,0,0)
        if level~=0 then t:SetBlendMode("ADD") end
        return t
    end
    local function Haze(w,h,layer,level)
        return Lit(Sprite(288,206,192,192,w,h,layer,level))
    end
    local function Spark(size)
        return Sprite(266,404,108,108,size,size,"OVERLAY",4)
    end
    local veil=Sprite(0,0,512,202,256,101,"BACKGROUND",0)
    Pin(veil,compass,0,-80.5)
    local left=Sprite(0,208,128,28,54,14,"BACKGROUND",0)
    local right=Sprite(0,208,128,28,54,14,"BACKGROUND",0)
    left:SetTexCoord(127.5/512,.5/512,208.5/512,235.5/512)
    Pin(left,compass,-58,-84);Pin(right,compass,58,-84)
    v.halo=Haze(196,196,"BACKGROUND",1)
    v.rail=Haze(181,67,"BACKGROUND",1);Pin(v.rail,compass,0,-91)
    local function Dial(file,level)
        local t=Tex(compass,file)
        t:SetDrawLayer("ARTWORK",level);t:SetSize(128,128);Pin(t,compass,0,0)
        return t
    end
    Dial("BoundaryDial.tga",0)
    local gaugeBase=Dial("BoundaryGaugeBase.tga",1)
    local gauge={}
    for i=1,gaugeCount do
        local t=Lit(Dial("BoundaryGaugeSegment.tga",2))
        t:SetRotation(-pi/2-startArc-(i-.5)*spanArc/gaugeCount)
        gauge[i]=t
    end
    v.gauge=gauge
    v.lens=Haze(110,110,"ARTWORK",3)
    v.beam=Haze(66,66,"ARTWORK",4)
    for i=1,3 do v.waves[i]=Lit(Sprite(0,256,256,256,128,128,"ARTWORK",5)) end
    local needle=Tex(compass,"BoundaryCompassNeedle.tga","OVERLAY")
    needle:SetSize(96,96);Pin(needle,compass,0,0);Lit(needle)
    local specular=Tex(compass,"BoundaryCompassSpec.tga","OVERLAY");specular:SetAllPoints(needle)
    specular:SetDrawLayer("OVERLAY",2)
    v.tip=Spark(20);v.edge=Spark(25);v.runner=Spark(16)
    v.upper=Spark(25);v.lower=Spark(25)
    v.flash=Haze(246,12,"OVERLAY",3)
    for i=1,2 do v.marks[i]=Lit(Sprite(394,404,108,108,23,23,"OVERLAY",3)) end
    for i=1,14 do
        local dot=i%3==1 and Spark(9+i%5) or Haze(4,7,"OVERLAY",3)
        dot.seed=i*.618%1;dot.direction=i*2.4;dot.rate=.35+.05*(i%6)
        v.dust[i]=dot
    end
    for i=1,10 do
        local tail=Haze(3,10,"OVERLAY",3);tail.rate=1.1+.08*(i%5);tail.seed=i*.618%1
        v.trails[i]=tail
    end
    local function Text(y,size,w,h)
        local label=ns.Style.Text(compass,"",size,{1,.9,.72},true)
        label:SetSize(w,h);Pin(label,compass,0,y);label:SetJustifyH("CENTER")
        if ns.Style.ConstrainText then ns.Style.ConstrainText(label,w,h,9,false) end
        return label
    end
    local label=Text(-84,20,74,26)
    local status=Text(-104,11,156,20)
    v.status=status
    function v.Turn(angle)
        v.angle=angle
        needle:SetRotation(angle);specular:SetRotation(angle)
        -- Rotate the two small chevrons within their own padded atlas cell.
        local x,y=39*cos(angle)/512,39*sin(angle)/512
        local a,b=448/512,458/512
        for _,mark in ipairs(v.marks) do
            mark:SetTexCoord(a-x+y,b-y-x,a-x-y,b-y+x,a+x+y,b+y-x,a+x-y,b+y+x)
        end
    end
    function v.Paint(s,c,t,desc)
        local quiet=S.Get("reduceMotion")
        v.intensity=S.Get("boundaryGlow") or 1
        if v.state~=s.stage or v.color~=c then
            v.age=v.state and 0 or 2
            v.red,v.green,v.blue=v.r or c[1],v.g or c[2],v.b or c[3]
            v.mixing=v.state~=nil and not quiet
            v.color=c;v.state=s.stage
            if not v.mixing then Tint(v,unpack(c)) end
        end
        v.aim=s.angle~=nil
        needle:SetShown(s.angle~=nil);specular:SetShown(s.angle~=nil)
        local dynamic=S.Get("boundaryDynamicRing")~=false
        local filled=s.distance and s.radius and s.radius>0 and math.min(gaugeCount,math.max(0,math.ceil(s.distance/s.radius*gaugeCount))) or 0
        if v.filled~=filled or v.dynamic~=dynamic then
            v.filled,v.dynamic=filled,dynamic
            gaugeBase:SetShown(dynamic)
            for i,g in ipairs(gauge) do g:SetShown(dynamic and i<=filled) end
            v.fill=dynamic and filled/gaugeCount or 0
        end
        if t~=v.text then
            local wide=#t>6
            left:SetShown(not wide);right:SetShown(not wide)
            local w=wide and 138 or 74
            label:SetWidth(w)
            if ns.Style.ConstrainText then ns.Style.ConstrainText(label,w,26,9,false) end
            label:SetText(t);v.text=t
        end
        if desc~=v.desc then status:SetText(desc);v.desc=desc end
        if Draw(v,0) then M.Watch(v,1/60,Draw,"DuelBoundaryUI",StopView,true) else M.Stop(v) end
    end
    compass:SetScript("OnHide",function()StopView(v)end)
    compass:SetScript("OnShow",function()
        if v.state and Draw(v,0) then M.Watch(v,1/60,Draw,"DuelBoundaryUI",StopView,true) end
    end)
    return v
end
local function StopDrag(save)
    if not dragging then return end
    dragging=false;compass:StopMovingOrSizing()
    if save and CanDrag() and Call(InCombatLockdown)==false then
        local x,y=compass:GetCenter()
        x,y=Num(x),Num(y)
        local fs,us=Num(compass:GetEffectiveScale()),Num(UIParent:GetEffectiveScale())
        local w,h=Num(UIParent:GetWidth()),Num(UIParent:GetHeight())
        if x and y and fs and us and us>0 and w and h and w>0 and h>0 then
            local nx,ny=S.ClampVisualLayout(x*fs/us/w,y*fs/us/h,S.Get("boundaryScale"),w,h,width,height)
            if nx then S.SetVisualLayout("boundaryCompass",nx,ny,1) end
        end
        B.ExtendPreview()
    end
    freePosition=nil
end
local function BuildCompass()
    local root=ns.DuelHUD.GetRegularNotificationAnchor()
    if not root then return end
    compass=CreateFrame("Frame",nil,root)
    compass:EnableMouse(false);compass:SetFrameLevel(root:GetFrameLevel()+5)
    view=U.CreateCompass(compass)
    compass:SetMovable(true);compass:RegisterForDrag("LeftButton")
    compass:SetScript("OnDragStart",function()
        if not CanDrag() or Call(InCombatLockdown)~=false then return end
        dragging=true;B.ExtendPreview();compass:StartMoving()
    end)
    compass:SetScript("OnDragStop",function()StopDrag(true)end)
    compass:Hide()
end
local function BuildMap()
    if not Minimap then return end
    overlay=CreateFrame("Frame",nil,Minimap);overlay:SetAllPoints(Minimap)
    overlay:SetFrameLevel(Minimap:GetFrameLevel()+4);overlay:EnableMouse(false)
    for i=1,96 do
        local t=overlay:CreateTexture(nil,"OVERLAY")
        t:SetColorTexture(1,1,1,1);t:Hide();dots[i]=t
        local angle=(i-1)*math.pi*2/96
        cosines[i],sines[i]=math.cos(angle),math.sin(angle)
    end
    marker=Tex(overlay,"BoundaryNeedle.tga","OVERLAY");marker:SetSize(13,13);marker:Hide()
    overlay:Hide()
end
local function BuildGlow()
    glow=CreateFrame("Frame",nil,UIParent);glow:SetAllPoints(UIParent)
    glow:SetFrameStrata("LOW");glow:EnableMouse(false)
    local t=Tex(glow,"BoundaryVignette.tga");t:SetAllPoints(glow)
    glow.texture=t;glow:Hide()
end
local function Hide()
    M.Stop(phaseKey);M.Stop(turnKey)
    if compass then StopDrag(false);compass:EnableMouse(false);mouseEnabled=false;M.Stop(compass);compass:Hide() end
    if overlay then overlay:Hide() end
    if glow then glow:Hide() end
    stage,side=nil,nil;freePosition=nil
    targetAlpha,warningWeight=nil,nil
end
local function ApplyTurn(_,a)
    turn=a
    view.Turn(B.Wrap(a))
end
local function Pulse(_,p)
    local v=.5+.5*math.sin(p*math.pi*2)
    if overlay and overlay:IsShown() then overlay:SetAlpha(ringOpacity*(.78+v*.20)) end
    if glow and glow:IsShown() then
        local strength=stage=="outside" and (S.Get("reduceMotion") and .90 or (.40+.60*v))
            or ((stage=="returned" and .20 or .17)+v*.07)
        glow:SetAlpha(warningIntensity*(warningWeight or 1)*strength)
    end
end
local function Place()
    local root=compass:GetParent()
    local right=Num(root:GetRight())
    local rs=Num(root:GetEffectiveScale())
    local us=Num(UIParent:GetEffectiveScale())
    local screen=Num(UIParent:GetWidth())
    local extra=rs and us and us>0 and (width+5)*(S.Get("boundaryScale") or 1)*rs/us or 0
    local left=right and rs and us and us>0 and screen and right*rs/us+extra>screen
    local want=left and "left" or "right"
    if side==want then return end
    side=want;compass:ClearAllPoints()
    compass:SetPoint(left and "RIGHT" or "LEFT",root,left and "TOPLEFT" or "TOPRIGHT",left and -5 or 5,-height*.5)
end
local function PlaceFree()
    if dragging then return end
    local x,y=S.GetVisualLayout("boundaryCompass")
    local w,h=Num(UIParent:GetWidth()),Num(UIParent:GetHeight())
    if not w or not h then return end
    local nx,ny,scale=S.ClampVisualLayout(x,y,S.Get("boundaryScale") or 1,w,h,width,height)
    if not nx or not scale or scale<=0 then return end
    if freePosition and freePosition[1]==nx and freePosition[2]==ny and freePosition[3]==scale
        and freePosition[4]==w and freePosition[5]==h then return end
    freePosition={nx,ny,scale,w,h}
    compass:SetScale(scale)
    compass:ClearAllPoints()
    compass:SetPoint("CENTER",UIParent,"BOTTOMLEFT",nx*w/scale,ny*h/scale)
end
local function PaintCompass(s)
    local root=ns.DuelHUD.GetRegularNotificationAnchor()
    local attached=S.Get("boundaryCompass")==true
    -- Live guidance follows the current HUD, including a tournament HUD.
    -- If the HUD is disabled/hidden, use the saved free position without
    -- changing the attachment preference or making the live compass movable.
    -- Preview retains the ordinary widget attachment contract.
    if attached and (not s.preview or s.short) then
        local anchor=ns.DuelHUD.GetNotificationAnchor
        if anchor then root=anchor() end
        attached=root~=nil and root:IsShown()
    end
    local visible,visibilityAlpha=B.Visible(S.Get("boundaryVisibility"),s)
    if not S.Get("boundaryShowCompass") or not visible or attached and (not root or not root:IsShown()) then
        if compass then StopDrag(false);compass:EnableMouse(false);mouseEnabled=false;compass:Hide();M.Stop(turnKey);M.Stop(compass) end
        targetAlpha=nil
        return
    end
    if not compass then BuildCompass() end
    if not compass then return end
    local parent=attached and root or UIParent
    if compass:GetParent()~=parent then
        StopDrag(false);compass:ClearAllPoints();compass:SetParent(parent)
        compass:SetFrameStrata("MEDIUM");compass:SetFrameLevel(parent:GetFrameLevel()+5)
        compass:SetClampedToScreen(not attached);side=nil;freePosition=nil
    end
    local movable=s.preview==true and not s.short and not attached and Call(InCombatLockdown)==false
    if mouseEnabled~=movable then
        if not movable then StopDrag(false) end
        compass:EnableMouse(movable);mouseEnabled=movable
    end
    if attached then
        compass:SetScale(S.Get("boundaryScale") or 1);Place()
    else PlaceFree() end
    local fresh=not compass:IsShown()
    if fresh then compass:SetAlpha(0);compass:Show();targetAlpha=nil end
    local alpha=(S.Get("boundaryOpacity") or 1)*visibilityAlpha
    if alpha~=targetAlpha then targetAlpha=alpha;M.Fade(compass,alpha,.18) end
    if s.angle then
        local delta=B.Wrap(s.angle-turn)
        if fresh or not view.aim or S.Get("reduceMotion") then M.Stop(turnKey);ApplyTurn(nil,s.angle)
        elseif math.abs(delta)>.012 then M.Value(turnKey,turn,turn+delta,.12/(S.Get("boundaryResponsiveness") or 1),ApplyTurn) end
    else M.Stop(turnKey) end
    local t,desc=B.DistanceText(s,S.Get("boundaryDistanceUnit"),S.Get("boundaryDistanceMode"),S.Get("boundaryReturnGuidance")~=false,ns.Localization and ns.Localization.Format,Tr)
    if s.outside then desc=desc=="EST. RETURN" and "RETURN NOW • EST." or "RETURN NOW"
    elseif s.returned and S.Get("boundaryReturnFlash")~=false then desc="BACK IN BOUNDS"
    elseif s.predicted then desc="APPROACHING EDGE"
    elseif s.stage=="near" then desc=s.trend=="inward" and "MOVING INWARD" or "NEAR EST. EDGE" end
    if s.preview and not s.short then
        desc=Tr(movable and "DRAG" or (s.outside and "OUTSIDE" or s.returned and "RETURNED" or s.stage=="near" and "NEAR" or "INSIDE"))
    else desc=Tr(desc) end
    view.Paint(s,c,t,desc)
end
local function PaintMap(s)
    if not S.Get("boundaryMinimap") or not Minimap or not Minimap:IsShown() or not s.preview and not s.north then
        if overlay then overlay:Hide() end;return
    end
    local w,h=Num(Minimap:GetWidth()),Num(Minimap:GetHeight())
    if not w or not h or w<=0 or h<=0 then if overlay then overlay:Hide() end;return end
    local half=math.min(w,h)*.5
    local cx,cy,rr
    if s.preview then
        -- Sample geometry only: no coordinate, map scale, or facing API.
        rr=half*.64;cx=-rr*s.distance/s.radius*.8;cy=0
    else
        local radius=Num(Call(C_Minimap and C_Minimap.GetViewRadius))
        local rotate=Call(GetCVar,"rotateMinimap")
        if not radius or radius<=0 or (rotate~="0" and rotate~="1") or rotate=="1" and not s.facing then
            if overlay then overlay:Hide() end;return
        end
        local scale=half/radius
        cx,cy=B.Project(s.north,s.west,rotate=="1" and s.facing or 0)
        cx,cy=cx*scale,cy*scale;rr=s.radius*scale
    end
    if not overlay then BuildMap() end
    if not overlay then return end
    -- Conservative circular clipping works on round and square minimaps.
    local limit=math.max(0,half-3)
    local size=math.max(1.1,math.min(7,math.max(1.7,math.min(4,rr*math.pi*2/#dots+1))*(S.Get("boundaryRingThickness") or 1)))
    for i,t in ipairs(dots) do
        local x,y=cx+rr*cosines[i],cy+rr*sines[i]
        if limit>size and x*x+y*y<=(limit-size)^2 then
            t:SetSize(size,size);t:ClearAllPoints();t:SetPoint("CENTER",overlay,"CENTER",x,y)
            t:SetVertexColor(unpack(c));t:Show()
        else t:Hide() end
    end
    marker:SetShown(limit>7 and cx*cx+cy*cy<=(limit-7)^2)
    marker:ClearAllPoints();marker:SetPoint("CENTER",overlay,"CENTER",cx,cy);marker:SetVertexColor(1,.8,.36)
    overlay:Show()
end
local function Paint(s)
    if not s then Hide();return end
    local changed=stage~=s.stage
    stage=s.stage
    c=StateColor(stage)
    warningWeight=s.trend=="inward" and stage=="near" and .45 or 1
    ringOpacity=S.Get("boundaryRingOpacity") or .8;warningIntensity=S.Get("boundaryWarningIntensity") or .65
    PaintCompass(s);PaintMap(s)
    local warn=S.Get("boundaryVignette") and (stage=="outside" or stage=="near" or stage=="returned" and S.Get("boundaryReturnFlash")~=false)
    if warn then
        if not glow then BuildGlow() end
        glow.texture:SetVertexColor(unpack(c))
        if not s.preview and not glow:IsShown() then
            if ns.DuelCountdown and ns.DuelCountdown.StopEdgeLighting then ns.DuelCountdown.StopEdgeLighting() end
            if ns.DuelResult and ns.DuelResult.SuppressVignette then ns.DuelResult.SuppressVignette() end
        end
        glow:Show()
    elseif glow then glow:Hide() end
    if overlay and overlay:IsShown() or glow and glow:IsShown() then
        if S.Get("reduceMotion") then M.Stop(phaseKey)
        else M.Loop(phaseKey,stage=="outside" and .6 or stage=="returned" and 1.5 or s.predicted and 1.7 or 2.8,Pulse) end
    else M.Stop(phaseKey) end
    if changed or S.Get("reduceMotion") then Pulse(nil,.35) end
end
B.SetPresenter(Paint)
function U.IsWarningVisible() return glow~=nil and glow:IsShown() end
function U.GetDiagnosticResources()
    return {compasses=compass and 1 or 0,mapDots=#dots,vignettes=glow and 1 or 0,
        dragging=dragging and 1 or 0,
        gaugeSegments=view and #view.gauge or 0,
        visible=(compass and compass:IsShown() and 1 or 0)+(overlay and overlay:IsShown() and 1 or 0)+(glow and glow:IsShown() and 1 or 0)}
end
