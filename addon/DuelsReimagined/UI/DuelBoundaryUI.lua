local _,ns=...
-- All visuals consume one shared estimate; no additional positional polling.
local U={};ns.DuelBoundaryUI=U
local B,M,S=ns.DuelBoundary,ns.Motion,ns.Settings
local art="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local compass,needle,specular,dial,halo,label,status,marker,overlay,glow
local dots,cosines,sines={},{},{}
local phaseKey,turnKey={},{}
local turn,stage,lastText,lastStatus,side=0,nil,nil,nil,nil
local color={inside={.30,.90,.38},near={1,.72,.16},outside={1,.18,.12},unavailable={.65,.62,.56}}
local c=color.unavailable
local ringOpacity,warningIntensity=.8,.65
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
local function BuildCompass()
    local root=ns.DuelHUD.GetRegularNotificationAnchor()
    if not root then return end
    compass=CreateFrame("Frame",nil,root)
    compass:SetSize(124,124);compass:EnableMouse(false);compass:SetFrameLevel(root:GetFrameLevel()+5)
    dial=Tex(compass,"BoundaryDial.tga");dial:SetAllPoints(compass)
    halo=Tex(compass,"BoundaryHalo.tga","OVERLAY");halo:SetAllPoints(compass)
    -- Original beveled body and independently lit metal ridges. Both
    -- rotate together; the highlights retain their warm metallic colour.
    needle=Tex(compass,"BoundaryCompassNeedle.tga","OVERLAY");needle:SetSize(72,72);needle:SetPoint("CENTER",compass,"CENTER",0,6)
    specular=Tex(compass,"BoundaryCompassSpec.tga","OVERLAY");specular:SetAllPoints(needle)
    specular:SetDrawLayer("OVERLAY",2)
    label=ns.Style.Text(compass,"",13,{1,.82,.39});label:SetPoint("CENTER",compass,"CENTER",0,-33)
    status=ns.Style.Text(compass,"",9,{1,.82,.39});status:SetPoint("TOP",compass,"BOTTOM",0,7)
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
    if compass then M.Stop(compass);compass:Hide() end
    if overlay then overlay:Hide() end
    if glow then glow:Hide() end
    stage,lastText,lastStatus,side=nil,nil,nil,nil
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
        halo:SetAlpha((stage=="outside" and .55 or .25)+v*.24)
    end
    if overlay and overlay:IsShown() then overlay:SetAlpha(ringOpacity*(.78+v*.20)) end
    if glow and glow:IsShown() then glow:SetAlpha(warningIntensity*((stage=="outside" and .52 or .17)+v*(stage=="outside" and .15 or .07))) end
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
local function PaintCompass(s)
    local root=ns.DuelHUD.GetRegularNotificationAnchor()
    if not S.Get("boundaryCompass") or not root or not root:IsShown() then
        if compass then compass:Hide();M.Stop(turnKey);M.Stop(compass) end
        return
    end
    if not compass then BuildCompass() end
    if not compass then return end
    compass:SetScale(S.Get("boundaryScale") or 1)
    Place()
    local fresh=not compass:IsShown()
    if fresh then compass:SetAlpha(0);compass:Show();M.Fade(compass,1,.18) end
    halo:SetVertexColor(unpack(c));needle:SetVertexColor(unpack(c))
    needle:SetShown(s.angle~=nil);specular:SetShown(s.angle~=nil)
    if s.angle then
        local delta=B.Wrap(s.angle-turn)
        if fresh or S.Get("reduceMotion") then M.Stop(turnKey);ApplyTurn(nil,s.angle)
        elseif math.abs(delta)>.012 then M.Value(turnKey,turn,turn+delta,.12,ApplyTurn) end
    else M.Stop(turnKey) end
    local t=s.distance and ("~"..math.floor(s.distance+.5).." yd") or "—"
    local desc=s.preview and "PREVIEW" or s.stage=="outside" and "RETURN NOW"
        or s.stage=="near" and "EST. EDGE" or s.distance and "EST. CENTER" or "POSITION UNAVAILABLE"
    if t~=lastText then label:SetText(t);lastText=t end
    if desc~=lastStatus then status:SetText(desc);lastStatus=desc end
    status:SetTextColor(unpack(c))
end
local function PaintMap(s)
    if not S.Get("boundaryMinimap") or s.preview or not s.north or not Minimap or not Minimap:IsShown() then
        if overlay then overlay:Hide() end;return
    end
    local radius=Num(Call(C_Minimap and C_Minimap.GetViewRadius))
    local w,h=Num(Minimap:GetWidth()),Num(Minimap:GetHeight())
    local rotate=Call(GetCVar,"rotateMinimap")
    if not radius or radius<=0 or not w or not h or w<=0 or h<=0 or (rotate~="0" and rotate~="1") or rotate=="1" and not s.facing then
        if overlay then overlay:Hide() end;return
    end
    if not overlay then BuildMap() end
    if not overlay then return end
    local half=math.min(w,h)*.5
    local scale=half/radius
    local f=rotate=="1" and s.facing or 0
    local cx,cy=B.Project(s.north,s.west,f)
    cx,cy=cx*scale,cy*scale
    local rr=s.radius*scale
    -- Conservative circular clipping works on round and square minimaps.
    local limit=math.max(0,half-3)
    local size=math.max(1.7,math.min(4,rr*math.pi*2/#dots+1))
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
    stage=s.stage;c=color[stage] or color.unavailable
    ringOpacity=S.Get("boundaryRingOpacity") or .8;warningIntensity=S.Get("boundaryWarningIntensity") or .65
    PaintCompass(s);PaintMap(s)
    local warn=S.Get("boundaryVignette") and (stage=="outside" or stage=="near")
    if warn then
        if not glow then BuildGlow() end
        glow.texture:SetVertexColor(1,stage=="outside" and .15 or .55,.09)
        glow:Show()
    elseif glow then glow:Hide() end
    if compass and compass:IsShown() or overlay and overlay:IsShown() or glow and glow:IsShown() then
        M.Loop(phaseKey,stage=="outside" and 1.15 or 2.8,Pulse)
    else M.Stop(phaseKey) end
    if changed or S.Get("reduceMotion") then Pulse(nil,.35) end
end
B.SetPresenter(Paint)
function U.GetDiagnosticResources()
    return {compasses=compass and 1 or 0,mapDots=#dots,vignettes=glow and 1 or 0,
        visible=(compass and compass:IsShown() and 1 or 0)+(overlay and overlay:IsShown() and 1 or 0)+(glow and glow:IsShown() and 1 or 0)}
end
