local _,ns=...
-- All visuals consume one shared estimate; no additional positional polling.
local U={};ns.DuelBoundaryUI=U
local B,M,S=ns.DuelBoundary,ns.Motion,ns.Settings
local art="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local compass,needle,specular,dial,halo,label,status,marker,overlay,mapCaption,glow
local dots,cosines,sines={},{},{}
local gauge={}
local gaugeCount=24
local targetAlpha,lastGauge,warningWeight,gaugeBase
local glowStrength=1
local phaseKey,turnKey={},{}
local turn,stage,lastText,lastStatus,side=0,nil,nil,nil,nil
local color={inside={.30,.90,.38},near={1,.72,.16},outside={1,.18,.12},unavailable={.65,.62,.56}}
local accessible={inside={.24,.70,1},near={1,.82,.22},outside={1,.36,.15},unavailable=color.unavailable}
local named={green={.30,.90,.38},blue={.24,.70,1},teal={.12,.9,.82},gold={1,.82,.22},orange={1,.49,.15},
    red={1,.18,.12},violet={.78,.42,1},white={1,.96,.85}}
local c=color.unavailable
local function StateColor(state)
    local key=state=="returned" and "inside" or state
    local palette=S.Get("boundaryPalette")=="accessible" and accessible or color
    local pref=key=="inside" and "boundarySafeColor" or key=="near" and "boundaryNearColor" or key=="outside" and "boundaryOutsideColor"
    return pref and named[S.Get(pref)] or palette[key] or palette.unavailable
end
U.StateColor=StateColor
local ringOpacity,warningIntensity=.8,.65
local dragging,freePosition,mouseEnabled=false,nil,false
local layoutDraft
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
local function StopDrag(save)
    if not dragging then return end
    dragging=false;compass:StopMovingOrSizing()
    if save and CanDrag() and Call(InCombatLockdown)==false then
        local x,y=compass:GetCenter()
        x,y=Num(x),Num(y)
        local fs,us=Num(compass:GetEffectiveScale()),Num(UIParent:GetEffectiveScale())
        local w,h=Num(UIParent:GetWidth()),Num(UIParent:GetHeight())
        if x and y and fs and us and us>0 and w and h and w>0 and h>0 then
            local nx,ny=S.ClampVisualLayout(x*fs/us/w,y*fs/us/h,S.Get("boundaryScale"),w,h,124,138)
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
    compass:SetSize(124,124);compass:EnableMouse(false);compass:SetFrameLevel(root:GetFrameLevel()+5)
    dial=Tex(compass,"BoundaryDial.tga");dial:SetAllPoints(compass)
    -- Preserve the bronze dial; cover only its original coloured band.
    gaugeBase=Tex(compass,"BoundaryGaugeBase.tga");gaugeBase:SetAllPoints(compass)
    gaugeBase:SetDrawLayer("ARTWORK",1);gaugeBase:Hide()
    for i=1,gaugeCount do
        local a=(i-.5)*math.pi*2/gaugeCount
        local t=Tex(compass,"BoundaryGaugeSegment.tga")
        t:SetAllPoints(compass);t:SetDrawLayer("ARTWORK",2)
        t:SetRotation(-a);t:Hide();gauge[i]=t
    end
    halo=Tex(compass,"BoundaryHalo.tga","OVERLAY");halo:SetAllPoints(compass)
    -- Original beveled body and independently lit metal ridges. Both
    -- rotate together; the highlights retain their warm metallic colour.
    needle=Tex(compass,"BoundaryCompassNeedle.tga","OVERLAY");needle:SetSize(72,72);needle:SetPoint("CENTER",compass,"CENTER",0,6)
    specular=Tex(compass,"BoundaryCompassSpec.tga","OVERLAY");specular:SetAllPoints(needle)
    specular:SetDrawLayer("OVERLAY",2)
    label=ns.Style.Text(compass,"",13,{1,.82,.39});label:SetPoint("CENTER",compass,"CENTER",0,-33)
    status=ns.Style.Text(compass,"",9,{1,.82,.39});status:SetPoint("TOP",compass,"BOTTOM",0,7)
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
    mapCaption=ns.Style.Text(overlay,"PREVIEW",10,{1,.82,.39})
    mapCaption:SetPoint("BOTTOM",overlay,"BOTTOM",0,6);mapCaption:Hide()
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
    stage,lastText,lastStatus,side=nil,nil,nil,nil;freePosition=nil
    targetAlpha,lastGauge,warningWeight=nil,nil,nil
end
local function ApplyTurn(_,a)
    turn=a
    if needle then
        local angle=B.Wrap(a);needle:SetRotation(angle);specular:SetRotation(angle)
    end
end
local function Pulse(_,p)
    local v=.5+.5*math.sin(p*math.pi*2)
    if compass and compass:IsShown() then
        halo:SetAlpha(glowStrength*((stage=="outside" and .55 or stage=="returned" and .64 or .25)+v*.24))
    end
    if overlay and overlay:IsShown() then overlay:SetAlpha(ringOpacity*(.78+v*.20)) end
    if glow and glow:IsShown() then glow:SetAlpha(warningIntensity*(warningWeight or 1)*((stage=="outside" and .52 or stage=="returned" and .20 or .17)+v*(stage=="outside" and .15 or .07))) end
end
local function Place()
    local root=compass:GetParent()
    local right=Num(root:GetRight())
    local rs=Num(root:GetEffectiveScale())
    local us=Num(UIParent:GetEffectiveScale())
    local width=Num(UIParent:GetWidth())
    local extra=rs and us and us>0 and (124*(S.Get("boundaryScale") or 1)-12)*rs/us or 0
    local left=right and rs and us and us>0 and width and right*rs/us+extra>width
    local want=left and "left" or "right"
    if side==want then return end
    side=want;compass:ClearAllPoints()
    compass:SetPoint(left and "RIGHT" or "LEFT",root,left and "TOPLEFT" or "TOPRIGHT",left and 12 or -12,-34)
end
local function PlaceFree()
    if dragging then return end
    local x,y=S.GetVisualLayout("boundaryCompass")
    local requested=S.Get("boundaryScale") or 1
    if layoutDraft then x,y,requested=unpack(layoutDraft) end
    local w,h=Num(UIParent:GetWidth()),Num(UIParent:GetHeight())
    if not w or not h then return end
    local nx,ny,scale=S.ClampVisualLayout(x,y,requested,w,h,124,138)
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
    local visible,visibilityAlpha=B.Visible(S.Get("boundaryVisibility"),s)
    if s.layout then visible,visibilityAlpha=true,1 end
    if (not s.layout and not S.Get("boundaryShowCompass")) or not visible or attached and (not root or not root:IsShown()) then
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
    local movable=s.preview==true and not s.layout and not attached and Call(InCombatLockdown)==false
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
    halo:SetVertexColor(unpack(c));needle:SetVertexColor(unpack(c))
    needle:SetShown(s.angle~=nil);specular:SetShown(s.angle~=nil)
    if s.angle then
        local delta=B.Wrap(s.angle-turn)
        if fresh or S.Get("reduceMotion") then M.Stop(turnKey);ApplyTurn(nil,s.angle)
        elseif math.abs(delta)>.012 then M.Value(turnKey,turn,turn+delta,.12/(S.Get("boundaryResponsiveness") or 1),ApplyTurn) end
    else M.Stop(turnKey) end
    local t,desc=B.DistanceText(s,S.Get("boundaryDistanceUnit"),S.Get("boundaryDistanceMode"),S.Get("boundaryReturnGuidance")~=false)
    if s.outside then desc=desc=="EST. RETURN" and "RETURN NOW • EST." or "RETURN NOW"
    elseif s.returned and S.Get("boundaryReturnFlash")~=false then desc="BACK IN BOUNDS"
    elseif s.predicted then desc="APPROACHING EDGE"
    elseif s.stage=="near" then desc=s.trend=="inward" and "MOVING INWARD" or "NEAR EST. EDGE" end
    if s.layout then desc="LAYOUT PREVIEW"
    elseif s.preview then
        desc="PREVIEW • "..(movable and "DRAG" or (s.outside and "OUTSIDE" or s.returned and "RETURNED" or s.stage=="near" and "NEAR" or "INSIDE"))
    end
    local dynamic=S.Get("boundaryDynamicRing")~=false
    local filled=s.distance and s.radius and s.radius>0 and math.min(gaugeCount,math.max(0,math.ceil(s.distance/s.radius*gaugeCount))) or 0
    local key=(dynamic and tostring(filled) or "off")..":"..tostring(c)
    if key~=lastGauge then
        lastGauge=key
        gaugeBase:SetShown(dynamic)
        for i,g in ipairs(gauge) do
            g:SetShown(dynamic and i<=filled)
            if dynamic and i<=filled then g:SetVertexColor(unpack(c)) end
        end
    end
    if t~=lastText then label:SetText(t);lastText=t end
    if desc~=lastStatus then status:SetText(desc);lastStatus=desc end
    status:SetTextColor(unpack(c))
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
    mapCaption:SetShown(s.preview==true)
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
    if layoutDraft then return end
    if not s then Hide();return end
    local changed=stage~=s.stage
    stage=s.stage
    c=StateColor(stage)
    warningWeight=s.trend=="inward" and stage=="near" and .45 or 1
    ringOpacity=S.Get("boundaryRingOpacity") or .8;warningIntensity=S.Get("boundaryWarningIntensity") or .65
    glowStrength=S.Get("boundaryGlow") or 1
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
    if compass and compass:IsShown() or overlay and overlay:IsShown() or glow and glow:IsShown() then
        M.Loop(phaseKey,stage=="outside" and 1.15 or stage=="returned" and 1.5 or s.predicted and 1.7 or 2.8,Pulse)
    else M.Stop(phaseKey) end
    if changed or S.Get("reduceMotion") then Pulse(nil,.35) end
end
-- Use the existing native compass renderer, not its live tracking/preview
-- session. No map overlay, warning loop, movement save or gameplay sample.
function U.LayoutSize()return 124,138 end
function U.SetLayoutDraft(x,y,scale)
    layoutDraft={x,y,scale}
    if compass and compass:IsShown() then
        if S.Get("boundaryCompass")==true then Place()else PlaceFree()end
    end
end
function U.ShowLayoutSample()
    if not layoutDraft then return end
    M.Stop(phaseKey);M.Stop(turnKey)
    stage="inside";c=StateColor(stage)
    PaintCompass({layout=true,preview=true,stage="inside",distance=26,radius=80,angle=.6})
    if compass and compass:IsShown()then
        M.Stop(compass);compass:SetAlpha(S.Get("boundaryOpacity") or 1)
        M.Stop(turnKey);ApplyTurn(nil,.6);Pulse(nil,.35)
    end
end
function U.LayoutFrame()return compass end
function U.EndLayoutDraft()
    if not layoutDraft then return end
    layoutDraft=nil;Hide()
    if B.Refresh then B.Refresh()end
end
B.SetPresenter(Paint)
function U.IsWarningVisible() return glow~=nil and glow:IsShown() end
function U.GetDiagnosticResources()
    return {compasses=compass and 1 or 0,mapDots=#dots,vignettes=glow and 1 or 0,
        dragging=dragging and 1 or 0,
        gaugeSegments=#gauge,
        visible=(compass and compass:IsShown() and 1 or 0)+(overlay and overlay:IsShown() and 1 or 0)+(glow and glow:IsShown() and 1 or 0)}
end
