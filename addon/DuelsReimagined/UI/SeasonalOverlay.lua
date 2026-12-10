local _,ns=...
-- Seasonal decoration only. Root owners retain all layout/input/state.
local O={};ns.SeasonalOverlay=O
local S=ns.Settings
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local art={
    MainCrownLeft={350,115,512,128},MainCrownCenter={140,115,256,128},MainCrownRight={800,115,1024,128},
    HeaderFringe={1230,78,2048,128},FooterGarland={1250,80,2048,128},FooterSnow={1230,49,2048,64},
    WidgetCrown={338,108,512,128},WidgetGarland={338,85,512,128},PanelCap={496,33,512,64},
    Lantern={52,92,64,128},Frost={41,69,64,128},
}
local roots,panels={},{}
local ready=false
local function Visible(frame)return frame:IsVisible() end
local function Moving()
    return not S.Get("reduceMotion") and (not InCombatLockdown or InCombatLockdown()==false)
end
local function Texture(parent,key,layer,flip)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    if key=="flake" then
        -- Keep the previous native-animation particle artwork, not the rejected trim.
        t:SetTexture(MEDIA.."HolidayOverlayParts.tga")
        t:SetTexCoord(190.5/256,209.5/256,40.5/128,59.5/128)
    else
        local a=assert(art[key],key)
        t:SetTexture(MEDIA.."Holiday\\"..key..".tga")
        local l,r=.5/a[3],(a[1]-.5)/a[3]
        t:SetTexCoord(flip and r or l,flip and l or r,.5/a[4],(a[2]-.5)/a[4])
    end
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
    t:SetSize(math.max(.1,w),math.max(.1,h));t:Show()
end
local function Piece(s,id,key,anchor,point,x,y,w,h,flip,show)
    local t=s.pieces[id]
    if not show then if t then t:Hide() end;return end
    if not t then t=Texture(s.art,key,"ARTWORK",flip);s.pieces[id]=t end
    Seat(t,anchor,point,x,y,w,h)
end
local function Folded(s)
    if s.widget then return ns.DuelHUD.IsFolded() or s.root:GetHeight()<=45 end
    return ns.Header and ns.Header.IsFolded() or s.root:GetHeight()<100
end
local function LayoutArt(s)
    local r=s.root;local w,h=r:GetWidth(),r:GetHeight();local folded=Folded(s)
    if w<1 or h<1 then return false end
    if not s.art then s.art=Layer(r,20);s.pieces={} end
    if s.width==w and s.height==h and s.folded==folded then s.art:Show();return false end
    s.width,s.height,s.folded=w,h,folded
    -- Polestar-style independent trim anchors: align the visible artwork,
    -- not the transparent padded texture rectangles. Never move native frames.
    if s.widget then
        local k=math.min(1.15,w/290)
        local over=23*k
        Piece(s,"top","WidgetCrown",r,"TOPLEFT",-over,36*k,w+2*over,108*k,false,true)
        -- Source bow centre is x=178 in a 338px crop, not x=169.
        local bw=w+18*k
        Piece(s,"base","WidgetGarland",r,"BOTTOMLEFT",w/2-bw*178/338,46*k,bw,72*k,false,not folded)
        local f=not folded and h>115
        Piece(s,"left","Frost",r,"BOTTOMLEFT",3,65*k,30*k,62*k,false,f)
        Piece(s,"right","Frost",r,"BOTTOMRIGHT",-33*k,65*k,30*k,62*k,true,f)
    else
        local W=ns.Window
        local k=math.max(.76,math.min(1.16,w/1200))
        -- The source crown crops are contiguous (350 + 140 + 800).
        -- Visible alpha bounds x=15..1284: allow only a small corner overhang.
        local sx=(w+30*k)/1269
        local x=-15*k-15*sx
        local y=57*k
        Piece(s,"crownLeft","MainCrownLeft",r,"TOPLEFT",x,y,350*sx,115*k,false,true)
        Piece(s,"crownCenter","MainCrownCenter",r,"TOPLEFT",x+350*sx,y,140*sx,115*k,false,true)
        Piece(s,"crownRight","MainCrownRight",r,"TOPLEFT",x+490*sx,y,800*sx,115*k,false,true)
        Piece(s,"header","HeaderFringe",W.header,"BOTTOMLEFT",0,20*k,W.header:GetWidth(),62*k,false,not folded)
        Piece(s,"leftLantern","Lantern",r,"TOPLEFT",-30*k,-54*k,46*k,82*k,false,not folded)
        Piece(s,"rightLantern","Lantern",r,"TOPRIGHT",-16*k,-54*k,46*k,82*k,true,not folded)
        -- The snow/garland is one composition, sitting on the actual footer seam.
        -- Alpha spans x=23..1237 of the 1250px artwork; align these to the footer.
        local fw=W.footer:GetWidth()*1250/1214
        Piece(s,"footer","FooterGarland",W.footer,"TOPLEFT",-23*fw/1250,37*k,fw,64*k,false,not folded)
        -- The separate lower snow patches sit directly on the frame's bottom rim,
        -- ending before the resize grip; never float below the frame as a strip.
        Piece(s,"snowBase","FooterSnow",r,"BOTTOMLEFT",0,20*k,math.max(1,w-52*k),49*k,false,not folded)
        Piece(s,"railLeft","Frost",W.rail,"BOTTOMLEFT",4,75*k,36*k,69*k,false,not folded)
        Piece(s,"railRight","Frost",W.rail,"BOTTOMRIGHT",-40*k,75*k,36*k,69*k,true,not folded)
    end
    s.art:Show();return true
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
            pulse:SetFromAlpha(.10);pulse:SetToAlpha(.55);pulse:SetDuration(1.7+i*.17)
            pulse:SetSmoothing("IN_OUT")
            s.lights[i]={tex=t,anim=a}
        end
    end
    local w=s.root:GetWidth()
    -- Light positions use the source garland's actual horizontal rhythm.
    local pos=s.widget and {.18,.49,.79} or {.095,.16,.28,.40,.52,.65,.79,.92}
    for i,l in ipairs(s.lights) do
        Seat(l.tex,s.root,"TOPLEFT",w*pos[i]-8,12,16,16)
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
-- Existing native Translation animations and bounded particle pools.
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
    if not root or roots[root] then return end
    local s={root=root,widget=widget};roots[root]=s
    root:HookScript("OnShow",function()RefreshRoot(s,true)end)
    root:HookScript("OnHide",function()HideRoot(s)end)
    root:HookScript("OnSizeChanged",function()
        if ready and S.Get("holidayOverlay")==true and Visible(root) then
            local changed=LayoutArt(s)
            if changed and s.lightRunning then StopLights(s) end
            Lights(s);RefreshSnow(s,true)
        end
    end)
end
local function RefreshPanel(s)
    local p=s.root
    if not ready or S.Get("holidayOverlay")~=true or not Visible(p) then
        if s.art then s.art:Hide() end;return
    end
    if not s.art then s.art=Layer(p,4);s.pieces={} end
    local w=p:GetWidth()
    if s.width~=w then
        s.width=w
        Piece(s,"cap","PanelCap",p,"TOPLEFT",-2,16,w+4,29,false,w>4)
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
