local _,ns=...
-- Seasonal decoration only. No gameplay, frame position, input, or save owner.
-- The approved Winter Veil artwork is an extracted transparent atlas.
-- Future holidays can provide another atlas, calendar predicate and layout.
local F={};ns.FestiveTheme=F
local Settings,Safety=ns.Settings,ns.RuntimeSafety
local winter={
    id="winter",atlas="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\WinterVeilAtlas.png",
    size=512,caption="WINTER VEIL CLASSIC",
    regions={
        frost={4,4,418,30},crest={4,42,328,57},left={4,108,148,90},right={160,108,346,93},
        title={4,310,255,27},widgetTop={4,212,315,21},widgetBow={330,212,147,28},
        widgetBottom={4,242,294,36},mainLeft={306,248,81,32},mainRight={398,248,60,56},
        flake={490,312,16,16},
    },
    -- December 1 through January 7, inclusive; independent of ranked seasons.
    matches=function(month,day)return month==12 or month==1 and day<=7 end,
    mainParticles=24,widgetParticles=6,
}
local templates={winter}
function F.ThemeForDate(month,day)
    if type(month)~="number" or type(day)~="number" or month%1~=0 or day%1~=0
        or month<1 or month>12 or day<1 or day>31 then return nil end
    for _,theme in ipairs(templates)do if theme.matches(month,day) then return theme.id end end
end
local function Read(fn,...)
    local ok,value=Safety.ReadFive(fn,...)
    if ok then return value end
end
local function Calendar()
    local now=Read(GetServerTime)
    if type(now)=="number" and now==now and now>=0 and now<math.huge then
        local d=Read(date,"!*t",now)
        if type(d)=="table" then
            local a,m=Safety.Field(d,"month")
            local b,day=Safety.Field(d,"day")
            if a and b then return F.ThemeForDate(m,day),86400-now%86400+1,math.floor(now/86400)+1 end
        end
    end
    -- Cosmetic fallback for a client with no readable UTC date conversion.
    -- Do not use a fabricated date, or let a restricted value reach arithmetic.
    local d=Read(C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime)
    if type(d)=="table" then
        local a,m=Safety.Field(d,"month");local b,day=Safety.Field(d,"monthDay")
        local c,h=Safety.Field(d,"hour");local e,minute=Safety.Field(d,"minute")
        local delay
        if c and e and type(h)=="number" and type(minute)=="number" and h>=0 and h<24
            and minute>=0 and minute<60 then delay=(1440-h*60-minute)*60+1 end
        if a and b then return F.ThemeForDate(m,day),delay,delay and ("realm:"..tostring(m)..":"..tostring(day)) end
    end
end
local function Layer(parent,level)
    local f=CreateFrame("Frame",nil,parent)
    f:SetAllPoints(parent);f:SetFrameLevel(parent:GetFrameLevel()+level)
    f:EnableMouse(false);f:Hide()
    return f
end
local function BindTexture(t,key,theme)
    local r=theme.regions[key]
    t:SetTexture(theme.atlas)
    local n=theme.size
    t:SetTexCoord((r[1]+.5)/n,(r[1]+r[3]-.5)/n,(r[2]+.5)/n,(r[2]+r[4]-.5)/n)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
end
local function Texture(parent,key,theme)
    local t=parent:CreateTexture(nil,"OVERLAY")
    BindTexture(t,key,theme)
    return t
end
local function Put(t,parent,point,anchor,x,y,w,h)
    t:ClearAllPoints();t:SetPoint(point,parent,anchor,x,y);t:SetSize(w,h)
end
local function Show(t,on) if on then t:Show() else t:Hide() end end
local function Visible(root)
    return root and root:IsVisible()
end
local main={root=ns.Window.frame,kind="main",pool={}}
local widget={root=ns.DuelHUD.GetRegularNotificationAnchor(),kind="widget",pool={}}
local surfaces={main,widget}
local active,ready=false,false
local boundaryTimer,boundaryKey
local function StopParticles(s)
    for _,p in ipairs(s.pool)do
        if p.group then pcall(p.group.Stop,p.group) end
        p.texture:Hide()
    end
    s.running=0;s.distance=nil
end
local function Clear(s)
    StopParticles(s)
    if s.layer then s.layer:Hide() end
    if s.brand then s.brand:Hide() end
    if s==main then ns.Window.SetFestiveBrand(false) end
    s.visible=false
end
local function Make(s,theme)
    if s.layer then
        if s.theme~=theme then
            StopParticles(s)
            for key,texture in pairs(s.art)do BindTexture(texture,type(key)=="number" and "frost" or key=="lowerLeft" and "mainLeft" or key=="lowerRight" and "mainRight" or key,theme)end
            for _,p in ipairs(s.pool)do BindTexture(p.texture,"flake",theme)end
            if s.caption then
                if ns.Localization then ns.Localization.Bind(s.caption,theme.caption)else s.caption:SetText(theme.caption)end
            end
            s.theme=theme
        end
        return
    end
    s.theme=theme
    -- Above the existing rim, never above the independent grip / tooltip.
    s.layer=Layer(s.root,s==main and 23 or 9)
    s.art={}
    if s==main then
        for i=1,3 do s.art[i]=Texture(s.layer,"frost",theme)end
        s.art.lowerLeft=Texture(s.layer,"mainLeft",theme)
        s.art.lowerRight=Texture(s.layer,"mainRight",theme)
        s.brand=Layer(ns.Window.brandArea,2)
        -- Crest must sit OVER the copper rim and frost strip, as in the
        -- approved image, rather than letting a horizontal edge cut it.
        s.brand:SetFrameLevel(s.root:GetFrameLevel()+25)
        for _,k in ipairs({"crest","left","right","title"})do s.art[k]=Texture(s.brand,k,theme)end
        s.caption=ns.Style.Text(s.brand,"",13,ns.Style.color.gold,false,"display")
        s.caption:SetJustifyH("CENTER");s.caption:SetWordWrap(false)
        if ns.Localization then ns.Localization.Bind(s.caption,theme.caption) else s.caption:SetText(theme.caption) end
    else
        for _,k in ipairs({"widgetTop","widgetBow","widgetBottom"})do s.art[k]=Texture(s.layer,k,theme)end
    end
    s.snow=Layer(s.root,s==main and 24 or 10)
    if s.snow.SetClipsChildren then s.snow:SetClipsChildren(true) end
end
local function LayoutMain(s,folded)
    local w=s.root:GetWidth()
    local segment=w/3
    for i=1,3 do
        Put(s.art[i],s.layer,"TOPLEFT","TOPLEFT",(i-1)*segment,11,segment+1,26)
    end
    Put(s.art.lowerLeft,ns.Window.footer,"BOTTOMLEFT","TOPLEFT",0,-6,86,34)
    Put(s.art.lowerRight,s.layer,"BOTTOMRIGHT","BOTTOMRIGHT",0,0,66,61)
    Show(s.art.lowerLeft,not folded);Show(s.art.lowerRight,not folded)
    local brand=ns.Window.brandArea
    local bw=brand:GetWidth()
    -- The main window keeps its existing search field, scaling controls and
    -- drag surface. Only the wordmark is swapped while this art fits.
    local fits=bw>=270
    ns.Window.SetFestiveBrand(fits)
    Show(s.brand,fits)
    if not fits then return end
    local center=bw*.64
    local scale=math.min(1.09,(center-9)/255,(bw-center-9)/205)
    scale=math.max(.39,scale)
    local lanterns=bw>=410
    Put(s.art.crest,brand,"TOP","TOPLEFT",center,40*scale,328*scale,57*scale)
    Put(s.art.title,brand,"TOP","TOPLEFT",center,-15*scale,255*scale,27*scale)
    Put(s.caption,brand,"TOP","TOPLEFT",center,-43*scale,math.max(1,270*scale),20*scale)
    if ns.Style.ConstrainText then ns.Style.ConstrainText(s.caption,math.max(1,270*scale),20*scale,8,false) end
    Put(s.art.left,brand,"TOPLEFT","TOPLEFT",center-255*scale,12*scale,148*scale,90*scale)
    -- The original right lantern's long ribbon continues along the bottom
    -- header edge, below the search field; hide it in compact layouts.
    Put(s.art.right,brand,"TOPLEFT","TOPLEFT",center+116*scale,12*scale,346*scale,93*scale)
    Show(s.art.left,lanterns);Show(s.art.right,lanterns)
end
local function LayoutWidget(s,folded)
    local w=s.root:GetWidth()
    Put(s.art.widgetTop,s.layer,"TOP","TOP",0,9,w+8,23)
    Put(s.art.widgetBow,s.layer,"TOP","TOP",0,-24,132,22)
    Put(s.art.widgetBottom,s.layer,"BOTTOM","BOTTOM",0,-7,w,39)
    Show(s.art.widgetBow,not folded);Show(s.art.widgetBottom,not folded)
end
-- Native translation groups move the flakes; no Lua OnUpdate, no repeating
-- frame timer, and no external addon textures. Each trajectory stays inside
-- the root even on clients without child clipping. Depth is size/speed/alpha.
local function NewFlake(s,theme)
    local t=Texture(s.snow,"flake",theme)
    t:Hide()
    local p={texture=t}
    if type(t.CreateAnimationGroup)~="function" then return p end
    local ok=pcall(function()
        p.group=t:CreateAnimationGroup()
        p.group:SetLooping("REPEAT")
        p.fall=p.group:CreateAnimation("Translation")
        p.fall:SetOrder(1)
    end)
    if not ok then
        if p.group then pcall(p.group.Stop,p.group)end
        p.group,p.fall=nil,nil
    end
    return p
end
local function StartParticles(s,theme,folded)
    if folded or Settings.Get("reduceMotion")==true or Read(InCombatLockdown)~=false then
        if s.running~=0 then StopParticles(s)end
        s.snow:Hide();return
    end
    local height=s.root:GetHeight()
    local travel=math.floor(math.max(0,math.min(height-27,s==main and 720 or 176))/24)*24
    if travel<24 then
        if s.running~=0 then StopParticles(s)end
        s.snow:Hide();return
    end
    if s.distance==travel then return end
    StopParticles(s)
    s.distance=travel;s.snow:Show()
    local count=s==main and theme.mainParticles or theme.widgetParticles
    for i=1,count do
        local p=s.pool[i] or NewFlake(s,theme);s.pool[i]=p
        if p.group and p.fall then
            local depth=(i%7==0 and 3 or i%3==0 and 2 or 1)
            local size=depth==1 and 3 or depth==2 and 5 or 7
            local speed=depth==1 and 18 or depth==2 and 30 or 45
            local drift=(i%5-2)*2
            local side=i%2==0 and "TOPLEFT" or "TOPRIGHT"
            local x=(11+(i*7)%13)*(side=="TOPLEFT" and 1 or -1)
            local distance=travel
            local headerFlake=s==main and i%3==0
            if headerFlake then
                side="TOP";x=(i*41)%401-200;distance=48
            end
            local duration=math.max(2,distance/(speed+(i%4)*2))
            p.texture:ClearAllPoints()
            p.texture:SetPoint("CENTER",s.snow,side,x,-12)
            p.texture:SetSize(size,size);p.texture:SetAlpha(headerFlake and .23 or depth==1 and .30 or depth==2 and .43 or .52)
            local ok=pcall(function()
                p.fall:SetOffset(drift,-distance);p.fall:SetDuration(duration)
                p.texture:Show()
                -- Staggered native phases make the initial opening look
                -- natural, not a row of flakes simultaneously starting.
                local played=pcall(p.group.Play,p.group,false,duration*((i*13)%31)/31)
                if not played then p.group:Play()end
            end)
            if ok then s.running=s.running+1 else
                pcall(p.group.Stop,p.group);p.texture:Hide()
            end
        end
    end
    if s.running==0 then s.snow:Hide() end
end
local function Apply(s)
    if not active or not Visible(s.root) then Clear(s);if s.snow then s.snow:Hide()end;return end
    Make(s,active)
    local folded=s==main and ns.Header.IsFolded() or s==widget and ns.DuelHUD.IsFolded()
    if s==main then LayoutMain(s,folded) else LayoutWidget(s,folded) end
    s.layer:Show();s.visible=true
    StartParticles(s,active,folded)
end
local function CancelBoundary()
    if boundaryTimer then boundaryTimer:Cancel();boundaryTimer=nil end
    boundaryKey=nil
end
local function Schedule(delay,key)
    if not delay or not key or not C_Timer or type(C_Timer.NewTimer)~="function" then CancelBoundary();return end
    if boundaryTimer and boundaryKey==key then return end
    CancelBoundary()
    local token
    token=C_Timer.NewTimer(math.max(1,delay),function()
        if boundaryTimer~=token then return end
        boundaryTimer=nil;boundaryKey=nil;F.Refresh()
    end)
    boundaryTimer=token;boundaryKey=key
end
function F.Refresh()
    if not ready then return end
    local enabled=Settings.Get("festiveTheme")==true
    local id,delay,key
    if enabled and (Visible(main.root) or Visible(widget.root)) then id,delay,key=Calendar() end
    active=nil
    for _,theme in ipairs(templates)do if theme.id==id then active=theme;break end end
    for _,s in ipairs(surfaces)do Apply(s)end
    if enabled and (Visible(main.root) or Visible(widget.root)) then Schedule(delay,key)else CancelBoundary()end
end
function F.GetDiagnosticResources()
    local pooled,animated,visible=0,0,0
    for _,s in ipairs(surfaces)do
        pooled=pooled+#s.pool;animated=animated+(s.running or 0)
        if s.visible then visible=visible+1 end
    end
    return {particles=pooled,animations=animated,surfaces=visible,timers=boundaryTimer and 1 or 0}
end
-- OnSizeChanged only repositions owned art; native particle groups are
-- rebuilt at a bounded distance change, not on page repaint or every tick.
for _,s in ipairs(surfaces)do
    s.root:HookScript("OnShow",F.Refresh)
    s.root:HookScript("OnHide",F.Refresh)
    s.root:HookScript("OnSizeChanged",function()if ready and active then Apply(s)end end)
end
ns.Window.brandArea:HookScript("OnSizeChanged",function()if ready and active and Visible(main.root)then Apply(main)end end)
local events=CreateFrame("Frame")
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"})do events:RegisterEvent(event)end
events:SetScript("OnEvent",function(self,event)
    if event=="PLAYER_LOGIN" then ready=true;self:UnregisterEvent(event)end
    F.Refresh()
end)
