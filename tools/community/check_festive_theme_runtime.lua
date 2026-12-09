-- Offline native-animation and calendar lifecycle mock; no WoW data.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
for _,client in ipairs({"forever","retail"})do
    local groups,timers,frames={},{},{}
    local settings={festiveTheme=true,reduceMotion=false}
    local combat,foldMain,foldWidget=false,false,false
    local now=1796774400 -- 2026-12-09 UTC
    GetServerTime=function()return now end
    date=os.date
    C_DateAndTime=nil
    InCombatLockdown=function()return combat end
    issecretvalue=nil;canaccessvalue=nil;issecrettable=nil
    C_Timer={NewTimer=function(delay,fn)
        assert(delay>0 and delay<=86401)
        local t={fn=fn,delay=delay}
        function t:Cancel()self.cancelled=true end
        timers[#timers+1]=t;return t
    end}
    local function Region(parent,w,h,shown)
        local r={parent=parent,w=w or 0,h=h or 0,shown=shown~=false,level=1,hooks={},scripts={},events={}}
        function r:GetWidth()return self.w end
        function r:GetHeight()return self.h end
        function r:GetFrameLevel()return self.level end
        function r:SetFrameLevel(n)self.level=n end
        function r:SetAllPoints(p)self.all=p end
        function r:EnableMouse(v)assert(v==false);self.mouse=v end
        function r:SetClipsChildren(v)self.clips=v end
        function r:SetPoint(...)self.point={...}end
        function r:ClearAllPoints()self.point=nil end
        function r:SetSize(w,h)
            assert(w>0 and h>0)
            local changed=self.w~=w or self.h~=h;self.w,self.h=w,h
            if changed then for _,f in ipairs(self.hooks.OnSizeChanged or {})do f(self,w,h)end end
        end
        function r:HookScript(k,f)
            self.hooks[k]=self.hooks[k] or {};self.hooks[k][#self.hooks[k]+1]=f
        end
        function r:SetScript(k,f)assert(k~="OnUpdate");self.scripts[k]=f end
        function r:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
        function r:Show()
            if self.shown then return end
            self.shown=true;for _,f in ipairs(self.hooks.OnShow or {})do f(self)end
        end
        function r:Hide()
            if not self.shown then return end
            self.shown=false;for _,f in ipairs(self.hooks.OnHide or {})do f(self)end
        end
        function r:RegisterEvent(e)self.events[e]=true end
        function r:UnregisterEvent(e)self.events[e]=nil end
        function r:SetTexture(p)assert(p:find("WinterVeilAtlas.png",1,true));self.texture=p end
        function r:SetTexCoord(a,b,c,d)
            assert(a>=0 and a<b and b<=1 and c>=0 and c<d and d<=1)
            self.uv={a,b,c,d}
        end
        function r:SetAlpha(n)assert(n>=0 and n<=1);self.alpha=n end
        function r:SetText(t)self.text=t end
        function r:SetJustifyH()end
        function r:SetWordWrap()end
        function r:CreateTexture()local t=Region(self);frames[#frames+1]=t;return t end
        function r:CreateAnimationGroup()
            local g={region=self,playing=false}
            function g:SetLooping(k)assert(k=="REPEAT")end
            function g:CreateAnimation(k)
                assert(k=="Translation")
                local a={}
                function a:SetOrder(n)assert(n==1)end
                function a:SetOffset(x,y)assert(math.abs(x)<=4 and y<=-24);self.y=y end
                function a:SetDuration(n)assert(n>=2);self.duration=n end
                self.anim=a;return a
            end
            function g:Play(_,offset)
                if client=="forever" and offset then error("older optional phase signature")end
                assert(self.anim.duration);self.playing=true
            end
            function g:Stop()self.playing=false end
            groups[#groups+1]=g;return g
        end
        return r
    end
    CreateFrame=function(_,_,parent)
        local f=Region(parent);frames[#frames+1]=f;return f
    end
    local main=Region(nil,1400,770,false)
    local widget=Region(nil,336,188,true)
    local brand=Region(main,650,70,true)
    local footer=Region(main,1400,50,true)
    local festiveBrand=false
    local ns={
        Settings={Get=function(k)return settings[k]end},
        Window={frame=main,brandArea=brand,footer=footer,SetFestiveBrand=function(v)festiveBrand=v end},
        Header={IsFolded=function()return foldMain end},
        DuelHUD={GetRegularNotificationAnchor=function()return widget end,IsFolded=function()return foldWidget end},
        Style={color={gold={1,.8,.5}},Text=function(p)return Region(p)end,ConstrainText=function()end},
        Localization={Bind=function(r,k)r:SetText(k)end},
    }
    assert(loadfile(base.."Core/RuntimeSafety.lua"))("DR",ns)
    assert(loadfile(base.."UI/FestiveTheme.lua"))("DR",ns)
    local F=ns.FestiveTheme
    assert(F.ThemeForDate(11,30)==nil and F.ThemeForDate(12,1)=="winter")
    assert(F.ThemeForDate(12,25)=="winter" and F.ThemeForDate(1,7)=="winter" and F.ThemeForDate(1,8)==nil)
    assert(not F.ThemeForDate(nil,1) and not F.ThemeForDate(12,0) and not F.ThemeForDate(13,1))
    local function Counts(p,a,s,t)
        local r=F.GetDiagnosticResources()
        assert(r.particles==p and r.animations==a and r.surfaces==s and r.timers==t,
            string.format("%s: expected %d/%d/%d/%d got %d/%d/%d/%d",client,p,a,s,t,r.particles,r.animations,r.surfaces,r.timers))
        local running=0
        for _,g in ipairs(groups)do
            if g.playing then running=running+1;assert(g.region:IsVisible(),"hidden snow still playing")end
        end
        assert(running==a)
        local live=0
        for _,timer in ipairs(timers)do if not timer.cancelled and not timer.fired then live=live+1 end end
        assert(live==t,"calendar timer ownership")
    end
    Counts(0,0,0,0)
    local events=frames[#frames];assert(events.events.PLAYER_LOGIN)
    events.scripts.OnEvent(events,"PLAYER_LOGIN")
    Counts(10,10,1,1);assert(not festiveBrand)
    -- Real regression: the old widget spawned every flake near one edge.
    -- Check coverage and bounded positions after resize in both clients.
    local function WidgetSnow(w)
        local n,interior,left,right=0,0,false,false
        local seen={}
        for _,g in ipairs(groups)do
            local t=g.region
            if g.playing and t.parent.parent==widget then
                local p=t.point
                assert(p[3]=="TOPLEFT" and p[4]>=12 and p[4]<=w-12)
                assert(not seen[p[4]],"duplicate widget flake column");seen[p[4]]=true
                if p[4]>w*.25 and p[4]<w*.75 then interior=interior+1 end
                left=left or p[4]<w*.25;right=right or p[4]>w*.75
                n=n+1
            end
        end
        assert(n==10 and interior>=4 and left and right,"widget snow must cover the center")
    end
    WidgetSnow(336)
    widget:SetSize(380,188);WidgetSnow(380);Counts(10,10,1,1)
    widget:SetSize(336,188);WidgetSnow(336);Counts(10,10,1,1)
    main:Show();Counts(34,34,2,1);assert(festiveBrand)
    local function ArtBounds()
        local count=0
        for _,t in ipairs(frames)do
            if t.texture and t.parent and t.parent.parent==main and t.point
                and t.point[1]=="BOTTOMLEFT" and t.point[3]=="BOTTOMLEFT" then
                assert(t.point[4]+t.w<=main:GetWidth()-96,"footer art obstructs resize corner")
                count=count+1
            end
            if t.texture and t.parent and t.parent.parent==brand and t:IsVisible() then
                local p=t.point
                local left=p[4]-(p[1]=="TOP" and t.w/2 or 0)
                assert(left>=0 and left+t.w<=brand:GetWidth(),"festive brand overlaps live header controls")
            end
        end
        assert(count==4,"three bottom frost segments and left accent")
    end
    ArtBounds()
    local warmed=#frames
    for _=1,3 do main:Hide();Counts(34,10,1,1);assert(not festiveBrand);main:Show();Counts(34,34,2,1)end
    assert(#frames==warmed and #groups==34,"opening reused all decoration and native groups")
    settings.reduceMotion=true;F.Refresh();Counts(34,0,2,1);assert(festiveBrand)
    settings.reduceMotion=false;F.Refresh();Counts(34,34,2,1)
    combat=true;events.scripts.OnEvent(events,"PLAYER_REGEN_DISABLED");Counts(34,0,2,1)
    combat=false;events.scripts.OnEvent(events,"PLAYER_REGEN_ENABLED");Counts(34,34,2,1)
    foldMain=true;main:SetSize(1400,92);Counts(34,10,2,1)
    foldWidget=true;widget:SetSize(336,42);Counts(34,0,2,1)
    foldMain=false;main:SetSize(1050,650);Counts(34,24,2,1)
    foldWidget=false;widget:SetSize(336,188);Counts(34,34,2,1)
    brand:SetSize(260,70);assert(not festiveBrand)
    brand:SetSize(430,70);assert(festiveBrand);ArtBounds()
    brand:SetSize(650,70);assert(festiveBrand);ArtBounds();WidgetSnow(336)
    -- Date boundary while both windows stay open. Old timer cannot restart it.
    now=1799366400 -- 2027-01-08 00:00 UTC
    local timer=timers[#timers];timer.fired=true;timer.fn()
    Counts(34,0,0,1);assert(not festiveBrand)
    timer.fn();Counts(34,0,0,1)
    now=1798156800;F.Refresh();Counts(34,34,2,1)
    settings.festiveTheme=false;F.Refresh();Counts(34,0,0,0);assert(not festiveBrand)
    settings.festiveTheme=true;F.Refresh();Counts(34,34,2,1)
    main:Hide();widget:Hide();Counts(34,0,0,0)
    -- No usable date: normal skin. Realm calendar fallback is cosmetic.
    GetServerTime=function()return nil end
    widget:Show();Counts(34,0,0,0)
    C_DateAndTime={GetCurrentCalendarTime=function()return {month=12,monthDay=9,hour=12,minute=0}end}
    F.Refresh();Counts(34,10,1,1)
    widget:Hide();Counts(34,0,0,0)
    print(client..": Winter Veil lifecycle PASS (calendar, full-width widget snow, header bounds, resize clearance, native phases/fallback, pools, fold, resize, combat, reduce motion, disable, expiry)")
end
