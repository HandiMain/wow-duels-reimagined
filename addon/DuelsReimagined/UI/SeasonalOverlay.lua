local _,ns=...
-- Seasonal decoration only. Root owners retain all layout/input/state.
local O={};ns.SeasonalOverlay=O
local S=ns.Settings
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\HolidayOverlayParts.tga"
local art={garland={0,0,128,38},snow={128,0,124,23},bow={0,40,66,72},
    bells={70,40,56,32},lantern={130,40,26,46},frost={160,40,22,40},flake={190,40,20,20}}
local roots,panels={},{}
local ready=false
local function Visible(frame)return frame:IsVisible() end
local function Moving()
    return not S.Get("reduceMotion") and (not InCombatLockdown or InCombatLockdown()==false)
end
local function Texture(parent,key,layer,flip)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    t:SetTexture(MEDIA)
    local a=art[key];local l,r=(a[1]+.5)/256,(a[1]+a[3]-.5)/256
    t:SetTexCoord(flip and r or l,flip and l or r,(a[2]+.5)/128,(a[2]+a[4]-.5)/128)
    if t.EnableMouse then t:EnableMouse(false) end
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end
local function Layer(parent,offset)
    local f=CreateFrame("Frame",nil,parent)
    f:SetAllPoints(parent);f:EnableMouse(false)
    f:SetFrameLevel(parent:GetFrameLevel()+offset);f:Hide()
    return f
end
local function Seat(t,anchor,point,x,y,w,h)
    t:ClearAllPoints();t:SetPoint("TOPLEFT",anchor,point,x,y)
    t:SetSize(w,h);t:Show()
end
-- Repeat mirrored tiles, not one stretched screenshot. Adjacent tile ends
-- meet the same source edge; bounded pools survive every resize/fold.
local function Strip(s,id,key,anchor,point,x,y,width,height,target)
    local pool=s.strips[id]
    if not pool then pool={};s.strips[id]=pool end
    local n=width>1 and math.min(24,math.max(1,math.ceil(width/target))) or 0
    local step=n>0 and width/n or 0
    for i=1,n do
        if not pool[i] then pool[i]=Texture(s.art,key,"ARTWORK",i%2==0) end
        Seat(pool[i],anchor,point,x+(i-1)*step,y,step+.35,height)
    end
    for i=n+1,#pool do pool[i]:Hide() end
end
local function Ornament(s,id,key,anchor,point,x,y,w,h,flip,show)
    local t=s.ornaments[id]
    if not show then if t then t:Hide() end;return end
    if not t then t=Texture(s.art,key,"OVERLAY",flip);s.ornaments[id]=t end
    Seat(t,anchor,point,x,y,w,h)
end
local function Folded(s)
    if s.widget then return ns.DuelHUD.IsFolded() or s.root:GetHeight()<=45 end
    return ns.Header and ns.Header.IsFolded() or s.root:GetHeight()<100
end
local function LayoutArt(s)
    local r=s.root;local w=r:GetWidth();local folded=Folded(s)
    if w<1 then return end
    if not s.art then s.art=Layer(r,20);s.strips={};s.ornaments={} end
    if s.width==w and s.folded==folded then s.art:Show();return false end
    s.width,s.folded=w,folded
    if s.widget then
        Strip(s,"top","garland",r,"TOPLEFT",0,23,w,29,116)
        Strip(s,"bottom","garland",r,"BOTTOMLEFT",0,folded and 5 or 12,w,folded and 11 or 26,116)
        Ornament(s,"bells","bells",r,"BOTTOMLEFT",w/2-28,18,56,32,false,not folded)
        Ornament(s,"left","frost",r,"BOTTOMLEFT",5,61,24,44,false,not folded)
        Ornament(s,"right","frost",r,"BOTTOMLEFT",w-29,61,24,44,true,not folded)
    else
        local W=ns.Window
        Strip(s,"top","garland",r,"TOPLEFT",0,32,w,39,145)
        Ornament(s,"bow","bow",r,"TOPLEFT",w*.31-43,70,86,94,false,true)
        Ornament(s,"leftLantern","lantern",r,"TOPLEFT",-26,-61,32,57,false,not folded)
        Ornament(s,"rightLantern","lantern",r,"TOPLEFT",w-6,-61,32,57,true,not folded)
        -- Keep the title, header controls and native resize grip clear.
        Strip(s,"header","garland",W.header,"BOTTOMLEFT",0,9,folded and 0 or math.max(0,w-12),18,135)
        Strip(s,"footerTop","garland",W.footer,"TOPLEFT",0,19,folded and 0 or math.max(0,w-64),26,145)
        Strip(s,"footerBottom","snow",r,"BOTTOMLEFT",0,7,folded and 0 or math.max(0,w-52),15,142)
        Ornament(s,"bells","bells",W.footer,"TOPLEFT",w*.38-36,28,72,41,false,not folded)
        Ornament(s,"railLeft","frost",W.rail,"BOTTOMLEFT",5,72,34,62,false,not folded)
        Ornament(s,"railRight","frost",W.rail,"BOTTOMRIGHT",-39,72,34,62,true,not folded)
    end
    for i,light in ipairs(s.lights or {}) do
        local x=w*(i-.5)/#s.lights
        Seat(light.tex,r,"TOPLEFT",x-8,15,16,16)
        light.tex:Hide()
    end
    s.art:Show()
    return true
end
local function StopLights(s)
    for _,l in ipairs(s.lights or {}) do l.anim:Stop();l.tex:Hide() end
    s.lightRunning=false
end
local function Lights(s)
    if not Moving() or not s.art or not Visible(s.root) or Folded(s) then StopLights(s);return end
    if s.lightRunning then return end
    if not s.lights then
        s.lights={}
        for i=1,s.widget and 3 or 8 do
            local t=Texture(s.art,"flake","OVERLAY")
            t:SetBlendMode("ADD");t:SetVertexColor(1,.62,.21,1)
            local a=t:CreateAnimationGroup();a:SetLooping("BOUNCE")
            local pulse=a:CreateAnimation("Alpha")
            pulse:SetFromAlpha(.12);pulse:SetToAlpha(.72);pulse:SetDuration(1.7+i*.17)
            pulse:SetSmoothing("IN_OUT")
            s.lights[i]={tex=t,anim=a}
        end
    end
    local w=s.root:GetWidth()
    for i,l in ipairs(s.lights) do
        Seat(l.tex,s.root,"TOPLEFT",w*(i-.5)/#s.lights-8,15,16,16)
        l.anim:Play()
    end
    s.lightRunning=true
end
local function StopSnow(s)
    if s.timer then s.timer:Cancel();s.timer=nil end
    s.running=false
    for i=1,s.count or 0 do local f=s.pool[i];f.anim:Stop();f.tex:Hide() end
    s.count=0
    if s.snow then s.snow:Hide() end
end
local function WantSnow(s)
    return ready and S.Get("holidayOverlay")==true and S.Get("holidaySnowfall")==true
        and Moving() and Visible(s.root) and not Folded(s)
end
local function Rand(a,b)return a+(b-a)*math.random() end
-- Native Translation animations perform the fall; Lua runs only on a
-- completed fall or an explicit lifecycle/geometry/settings change.
local layers={{2.5,5,12,24,.35,.65,12000},{5,8,25,40,.35,.7,36000},{9,15,45,70,.22,.48,125000}}
local density={low=.55,normal=1,high=1.65}
local function Fall(s,f,initial)
    if not s.running or not f.layer then return end
    local l=f.layer
    local size=math.min(s.h*.4,Rand(l[1],l[2]))
    local radius=size*.5
    local y=initial and Rand(radius,s.h-radius) or radius
    local x=Rand(radius,math.max(radius,s.w-radius))
    local dx=math.max(radius-x,math.min(s.w-radius-x,Rand(-18,26)))
    local dist=math.max(.1,s.h-radius-y)
    f.tex:ClearAllPoints();f.tex:SetPoint("CENTER",s.snow,"TOPLEFT",x,-y)
    f.tex:SetSize(size,size);f.tex:SetAlpha(Rand(l[5],l[6]));f.tex:Show()
    f.fall:SetOffset(dx,-dist);f.fall:SetDuration(math.max(.12,dist/Rand(l[3],l[4])))
    f.anim:Play()
end
local function NewFlake(s)
    local f={tex=Texture(s.snow,"flake","ARTWORK")}
    f.anim=f.tex:CreateAnimationGroup()
    f.fall=f.anim:CreateAnimation("Translation")
    f.anim:SetScript("OnFinished",function()
        if s.running and Visible(s.snow) then Fall(s,f,false) end
    end)
    return f
end
local function StartSnow(s)
    if not WantSnow(s) then return end
    local r=s.root
    if not s.snow then
        s.snow=CreateFrame("Frame",nil,r);s.snow:EnableMouse(false);s.snow:Hide()
        if s.snow.SetClipsChildren then s.snow:SetClipsChildren(true) end
        s.pool={}
    end
    local f=s.snow;f:ClearAllPoints()
    if s.widget then
        f:SetPoint("TOPLEFT",r,"TOPLEFT",9,-42);f:SetPoint("BOTTOMRIGHT",r,"BOTTOMRIGHT",-9,12)
    else
        f:SetPoint("TOPLEFT",ns.Window.body,"TOPLEFT",5,-8)
        f:SetPoint("BOTTOMRIGHT",ns.Window.body,"BOTTOMRIGHT",-5,8)
    end
    f:SetFrameLevel(r:GetFrameLevel()+(S.Get("holidaySnowLayer")=="behind" and 2 or 14))
    local w,h=f:GetWidth(),f:GetHeight()
    if w<20 or h<20 then return end
    s.w,s.h=w,h;s.running=true;f:Show()
    local cap=s.widget and 32 or 144
    local factor=density[S.Get("holidaySnowDensity")] or 1
    local n=0
    for _,l in ipairs(layers) do
        local count=math.min(cap-n,math.max(0,math.floor(w*h/l[7]*factor+.5)))
        if n==0 then count=math.max(1,count) end
        for _=1,count do
            n=n+1;s.pool[n]=s.pool[n] or NewFlake(s)
            local flake=s.pool[n];flake.layer=l;Fall(s,flake,true)
        end
    end
    s.count=n
end
local function RefreshSnow(s,delay)
    StopSnow(s)
    if not WantSnow(s) then return end
    if delay and C_Timer and C_Timer.NewTimer then
        s.timer=C_Timer.NewTimer(.18,function()s.timer=nil;StartSnow(s)end)
    else StartSnow(s) end
end
local function HideRoot(s)
    StopSnow(s);StopLights(s)
    if s.art then s.art:Hide() end
end
local function RefreshRoot(s,delay)
    if not ready or S.Get("holidayOverlay")~=true or not Visible(s.root) then HideRoot(s);return end
    local changed=LayoutArt(s)
    if changed and s.lightRunning then StopLights(s) end
    Lights(s);RefreshSnow(s,delay)
end
local function Attach(root,widget)
    if roots[root] then return end
    local s={root=root,widget=widget};roots[root]=s
    root:HookScript("OnShow",function()RefreshRoot(s,true)end)
    root:HookScript("OnHide",function()HideRoot(s)end)
    root:HookScript("OnSizeChanged",function()
        if ready and S.Get("holidayOverlay")==true and Visible(root) then
            local wasLit=s.lightRunning
            local changed=LayoutArt(s)
            if changed and wasLit then StopLights(s) end
            Lights(s);RefreshSnow(s,true)
        end
    end)
end
local function RefreshPanel(s)
    local p=s.root
    if not ready or S.Get("holidayOverlay")~=true or not Visible(p) then
        if s.art then s.art:Hide() end;return
    end
    if not s.art then s.art=Layer(p,4);s.strips={} end
    local w=p:GetWidth()
    if s.width~=w then
        s.width=w
        Strip(s,"cap","snow",p,"TOPLEFT",2,13,math.max(0,w-4),15,120)
    end
    s.art:Show()
end
function O.RegisterPanel(panel)
    if not panel or panels[panel] then return end
    local s={root=panel};panels[panel]=s
    panel:HookScript("OnShow",function()RefreshPanel(s)end)
    panel:HookScript("OnHide",function()if s.art then s.art:Hide()end end)
    panel:HookScript("OnSizeChanged",function()RefreshPanel(s)end)
    RefreshPanel(s)
end
function O.Refresh()
    if not ready then return end
    for _,s in pairs(roots) do RefreshRoot(s,false) end
    for _,s in pairs(panels) do RefreshPanel(s) end
end
function O.GetDiagnosticResources()
    local out={surfaces=0,flakes=0,pooled=0,lights=0,timers=0}
    for _,s in pairs(roots) do
        if s.art and s.art:IsVisible() then out.surfaces=out.surfaces+1 end
        out.flakes=out.flakes+(s.count or 0);out.pooled=out.pooled+#(s.pool or {})
        if s.lightRunning then out.lights=out.lights+#s.lights end
        if s.timer then out.timers=out.timers+1 end
    end
    return out
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN");events:RegisterEvent("PLAYER_REGEN_DISABLED");events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        Attach(ns.Window.frame,false);Attach(ns.DuelHUD.GetRegularNotificationAnchor(),true)
        ready=true
    end
    O.Refresh()
end)
