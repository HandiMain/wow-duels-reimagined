local _,ns=...
local R=ns.CombatReplay
if not R then return end
local UI={};ns.CombatReplayUI=UI
local S,C=ns.Style,ns.Style.color
local function L(key)return ns.Localization and ns.Localization.Text(key) or key end
local function Clock(ms)
    return string.format("%02d:%02d.%d",math.floor(ms/60000),math.floor(ms/1000)%60,math.floor(ms/100)%10)
end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),h)
end
local function Label(p,size,color,align)
    local l=S.Text(p,"",size,color)
    l:SetJustifyH(align or "CENTER");l:SetWordWrap(false)
    return l
end
local function Fit(l,p,x,y,w,h)
    Place(l,p,x,y,w,h);S.ConstrainText(l,w,h,9)
end
local function Wash(p,color,alpha,layer)
    local t=p:CreateTexture(nil,layer or "BACKGROUND",nil,2)
    t:SetColorTexture(color[1],color[2],color[3],alpha)
    return t
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    return f
end
local function Button(p,title,fn,primary)
    local b=S.Action(p,L(title),"footer",{plate=primary and "studioPrimary" or "dark",tooltip=false,
        minimumFont=9,refitOnText=true,labelLeft=5,labelRight=5})
    b:SetScript("OnClick",fn)
    return b
end
local function Clear(b)
    if b.item and ns.Tooltips then ns.Tooltips.ClearReviewSpell(b) end
    b.item,b.group=nil,nil
end
local function SpellButton(p,color,click)
    local b=CreateFrame("Button",nil,p)
    b:SetSize(34,34);b:SetScript("OnClick",click)
    b.rim=Wash(b,color,1);b.rim:SetAllPoints()
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("TOPLEFT",2,-2);b.icon:SetPoint("BOTTOMRIGHT",-2,2)
    b.icon:SetTexCoord(.07,.93,.07,.93)
    b.count=Label(b,11,C.pale,"RIGHT");b.count:SetPoint("BOTTOMRIGHT",-2,1)
    if ns.Tooltips then ns.Tooltips.BindReviewSpell(b,function(self)
        local v=self.item
        if v then return v.row,self.client,L(v.side==1 and "You" or self.ghost and "Ghost" or "Opponent").." | "..Clock(v.ms) end
    end) end
    return b
end
local skin="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local function Sprite(parent,x,y,w,h,layer,level,light)
    local t=parent:CreateTexture(nil,layer,nil,level)
    t:SetTexture(skin.."ReplayLight.png")
    t:SetTexCoord((x+.5)/1024,(x+w-.5)/1024,(y+.5)/512,(y+h-.5)/512)
    if light then t:SetBlendMode("ADD") end
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false);t:SetTexelSnappingBias(0) end
    return t
end
local function Glow(p,layer,level)
    return Sprite(p,256,0,256,256,layer,level,true)
end
local function SetTint(t,c)t:SetVertexColor(c[1],c[2],c[3])end
local function Side(root,track,color,align,Medal,click)
    local s={pool={},color=color,dust={},lit={}}
    local p=CreateFrame("Frame",nil,root);s.panel=p
    local function Lit(t)
        s.lit[#s.lit+1]=t
        return t
    end
    s.wash=Lit(Glow(p,"BACKGROUND",0))
    s.flare=Lit(Glow(p,"BACKGROUND",1))
    s.wave=Lit(Sprite(p,0,256,512,128,"BACKGROUND",2,true))
    s.pulse=Lit(Sprite(p,512,0,256,256,"BACKGROUND",3,true))
    s.orbit=Lit(Sprite(p,512,0,256,256,"BACKGROUND",4,true))
    s.line=Wash(p,color,.8,"ARTWORK")
    s.icon=p:CreateTexture(nil,"ARTWORK")
    -- Keep the dashboard's round class mask. Use the replay bezel in place of its badge.
    local badge=Medal(p,s.icon);badge:Hide()
    s.rim=Sprite(p,0,0,256,256,"OVERLAY",1)
    for i=1,16 do
        local dot=Lit(Glow(p,"OVERLAY",2));s.dust[i]=dot
        local d=i%4==0 and 8 or 4;dot:SetSize(d,d)
    end
    s.name=Label(p,21,color,align);s.class=Label(p,13,C.pale,align)
    s.cast=SpellButton(p,color,click);s.spell=Label(p,16,C.pale,align)
    s.time=Label(p,12,color,align)
    s.needle=Wash(track,C.gold,1,"OVERLAY");s.halo=Glow(track,"ARTWORK",2)
    s.halo:SetVertexColor(1,.58,.12)
    s.band=Wash(track,color,.09);s.title=Label(track,13,color);s.empty=Label(track,12,C.muted)
    s.baseline=Wash(track,color,.28,"BORDER")
    s.trail=Lit(Sprite(track,126,417,384,62,"ARTWORK",1,true))
    s.gap=Wash(track,C.window,.84,"ARTWORK")
    s.ended=Wash(track,C.window,.76,"ARTWORK")
    s.gapText=Label(track,11,C.muted)
    s.gapText:SetText(L("Recording gap"))
    return s
end

local function Palette(s,class,ghost,right)
    local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local base=s.color
    local r,g,b=base[1],base[2],base[3]
    if ghost then r,g,b=.77,.63,1
    elseif c then r,g,b=.52*r+.48*c.r,.52*g+.48*c.g,.52*b+.48*c.b end
    local tint={r,g,b}
    for _,v in ipairs(s.lit) do SetTint(v,tint) end
    for _,v in ipairs({s.title,s.time,s.name}) do v:SetTextColor(.17+.83*r,.17+.83*g,.17+.83*b) end
    s.band:SetColorTexture(r,g,b,.12);s.baseline:SetColorTexture(r,g,b,.34)
    s.line:SetColorTexture(r,g,b,.45)
    s.cast.rim:SetColorTexture(r,g,b,1)
    s.tint=tint
    s.dir=right and -1 or 1
end

-- Effects are a pure function of the replay clock, including after a seek.
local function PortraitLight(s,pos,current,reduced)
    local t=pos*.001
    local hot=current and not reduced and math.max(0,1-(pos-current.ms)/(current.burst and 1750 or 900))^2 or 0
    local x,r=s.cx,s.radius
    s.cast.rim:SetAlpha(.7+.3*hot);s.line:SetAlpha(.65+.35*hot)
    s.wash:SetAlpha(.46+.36*hot);s.flare:SetAlpha(.29+.56*hot)
    s.orbit:SetAlpha(.38+.55*hot)
    s.wave:SetShown(not reduced and current~=nil)
    s.pulse:SetShown(hot>0)
    if hot>0 then
        local k=r*(1.15+.72*(1-hot))
        Place(s.pulse,s.panel,x-k,70-k,k*2,k*2);s.pulse:SetAlpha(hot)
    end
    if not reduced then
        local w=s.width-2*r
        Place(s.wave,s.panel,s.dir==1 and 2*r or 0,106+math.sin(t*3)*3,w,28)
        s.wave:SetAlpha(.38+.58*hot)
    end
    if s.quiet~=reduced then
        for _,v in ipairs(s.dust) do v:SetShown(not reduced) end
        s.quiet=reduced
    end
    if reduced then return end
    for j,dot in ipairs(s.dust) do
        local u=(t*(.22+.023*(j%8))+j*.618)%1
        local a=j*2.39+t*.27*s.dir
        local radius=(1.03+u*.36)*r
        local size=j%4==0 and 8 or 4
        local dx,dy=math.cos(a)*radius,math.sin(a)*radius
        dot:ClearAllPoints();dot:SetPoint("TOPLEFT",s.panel,"TOPLEFT",x+dx-size/2,dy-70+size/2)
        dot:SetAlpha(math.sin(u*math.pi)*(.7+.3*hot))
    end
end
local function F(key,...)return (ns.Localization and ns.Localization.Format or string.format)(key,...) end
local function Seconds(ms)return F("%.1fs",math.abs(ms)/1000)end
local function Insight(model,Spell)
    local h=model.turn
    if not h then
        if model.partial then return L("Partial recording"),L("Missing casts make the timing unclear.") end
        if model.ghost and not model.aligned then return L("Recording starts aligned"),L("These duels have no shared starting point.") end
        if model.ghost then return L("Ghost Replay"),L("No matching spells to compare.") end
        return L("Highlights"),L(#model.events>0 and "No timing comparison for this duel." or "No spells recorded")
    end
    local a,b=h.a,h.b
    local name=Spell(a.row)
    local gap=b and a.ms-b.ms
    if h.kind=="compare" then
        local prompt=L("Would you keep that timing in your next duel?")
        if math.abs(gap)<100 then return F("You used %s at about the same time in both duels.",name),prompt end
        if gap>0 then return F("You used %s about %s later than in the other duel.",name,Seconds(gap)),prompt end
        return F("You used %s about %s earlier than in the other duel.",name,Seconds(gap)),prompt
    elseif h.kind=="shared" then
        local enemy=Spell(b.row)
        return F("You used %s about %s after %s.",name,Seconds(gap),enemy),
            L("Watch the gap between the two casts. Would you change your timing?")
    elseif h.kind=="defense" and b then
        local earlier=Spell(b.row)
        return F("You used %s %s after %s.",name,Seconds(gap),earlier),
            L("Would you save your defensive for later or use it sooner?")
    end
    local question=h.kind=="defense" and L("What were you trying to avoid?")
        or h.kind=="burst" and L("Which spells did you follow up with?")
        or L("Would you open the same way next time?")
    return F("You used %s at %s.",name,Clock(a.ms)),question
end

local function TurningCard(f,track,Spell,watch)
    local box=CreateFrame("Frame",nil,f)
    local bg=Wash(box,{.17,.085,.067},1);bg:SetAllPoints()
    local light=Glow(box,"BACKGROUND",3);light:SetVertexColor(.65,.23,.05);light:SetAlpha(.36)
    local border=Wash(box,C.goldDim,.6,"BORDER")
    local sign=Sprite(box,0,384,126,126,"ARTWORK",1)
    local topic=Label(box,12,C.gold,"LEFT")
    local text=Label(box,17,C.pale,"LEFT")
    local hint=Label(box,12,C.text,"LEFT")
    local slow=Button(box,"Watch at 0.5x",watch,true)
    local curve=Sprite(track,516,264,506,240,"ARTWORK",4,true)
    local lightPoint=Glow(track,"ARTWORK",5)
    local band=Wash(track,C.gold,.14,"BORDER")
    curve:SetVertexColor(1,.72,.26);lightPoint:SetVertexColor(1,.82,.39)
    local card={}
    function card.Layout(w,m)
        Place(box,f,0,405,w,70);Place(border,box,0,0,w,1)
        Place(light,box,-30,1,w*.68,68);Place(sign,box,7,9,52,52)
        local wide=w>=585
        sign:SetShown(wide)
        local x=wide and 66 or 10
        local bw=math.min(w*.23,142)
        local tw=w-x-(m.turn and bw+26 or 12)
        Fit(topic,box,x,4,tw,17);Fit(text,box,x,21,tw,24);Fit(hint,box,x,45,tw,20)
        local title,detail=Insight(m,Spell)
        topic:SetText(m.turn and L("Turning point").."  •  "..Clock(m.turn.a.ms) or L("Combat Review"))
        text:SetText(title);hint:SetText(detail)
        Place(slow,box,w-bw-12,16,bw,38);slow:SetShown(m.turn~=nil)
    end
    function card.Paint(h,pos,anchor,scale,left,span,reduced,sides)
        local pair=h and h.b and h.b.side==2 and sides[1].marked and sides[2].marked
        local x=pair and left+span*.5+(h.a.ms-anchor)*scale
        local y=pair and left+span*.5+(h.b.ms-anchor)*scale
        local visible=pair and math.abs(x-y)>31 and math.min(x,y)>=left and math.max(x,y)<=left+span
        curve:SetShown(visible==true);band:SetShown(visible==true)
        if not visible then lightPoint:Hide();return end
        local start,size=math.min(x,y),math.abs(x-y)
        Place(band,track,start,26,size,122)
        local a,b=516/1024,1022/1024
        if x<y then a,b=b,a end
        curve:SetTexCoord(a,b,264/512,504/512)
        Place(curve,track,start,53,size,69)
        local p=(pos-h.b.ms)/(h.a.ms-h.b.ms)
        local moving=not reduced and p>0 and p<1
        lightPoint:SetShown(moving)
        curve:SetAlpha(reduced and .7 or .38+.6*math.min(1,math.max(0,p)))
        if moving then
            local u=p*p*(3-2*p)
            local dx=p*1.8-2.4*p*p+1.6*p*p*p
            Place(lightPoint,track,y+(x-y)*dx-10,118-u*61-10,20,20)
        end
    end
    return card
end

-- A fixed-size strip gives even very crowded recordings a readable,
-- clickable entry for each highlight, including events on the same tick.
local function Highlights(f,Spell,watch)
    local strip={offset=0,buttons={},pins={}}
    local title=Label(f,12,C.gold)
    local function Side(m,h)
        if h.side==2 then return L(m.ghost and "Ghost" or "Opponent") end
        return L("You")
    end
    local function Refresh()
        local m=strip.model
        if not m then return end
        local n=#m.marks
        local size=strip.size
        strip.prev:SetEnabled(strip.offset>0)
        strip.next:SetEnabled(strip.offset+size<n)
        title:SetText(L("Highlights")..(n>size and "   "..(strip.offset+1).."–"..math.min(n,strip.offset+size).." / "..n or ""))
        for i,b in ipairs(strip.buttons) do
            local h=i<=size and m.marks[strip.offset+i] or nil
            if ns.Tooltips and b.mark then ns.Tooltips.ClearReviewSpell(b) end
            b.mark=h;b:SetShown(h~=nil)
            if h then
                local name,icon
                if h.row then name,icon=Spell(h.row) end
                b.icon:SetTexture(icon or "Interface\\Icons\\Achievement_Arena_2v2_7")
                b.caption:SetText(Clock(h.ms).."   "..L(h.key))
                b.detail:SetText(Side(m,h)..(name and " • "..name or ""))
                b.detail:SetTextColor(unpack(h.side==1 and strip.mine or strip.other))
            end
        end
    end
    strip.prev=Button(f,"<",function()strip.offset=math.max(0,strip.offset-strip.size);Refresh() end)
    strip.next=Button(f,">",function()
        if strip.model and strip.offset+strip.size<#strip.model.marks then strip.offset=strip.offset+strip.size;Refresh() end
    end)
    for i=1,3 do
        local b=Button(f,"",function(self)if self.mark then watch(self.mark.ms) end end)
        b.icon=b:CreateTexture(nil,"OVERLAY");b.icon:SetTexCoord(.07,.93,.07,.93)
        b.caption=Label(b,11,C.pale,"LEFT");b.detail=Label(b,11,C.text,"LEFT")
        if ns.Tooltips then ns.Tooltips.BindReviewSpell(b,function(self)
            local h=self.mark
            if h and h.row then return h.row,strip.client,Side(strip.model,h).." • "..Clock(h.ms) end
        end) end
        strip.buttons[i]=b
    end
    function strip.Draw(m,client,w,sides,slider)
        strip.mine,strip.other=sides[1].color,sides[2].color
        local size=w>=612 and 3 or 2
        if strip.model~=m or strip.size~=size then strip.offset=0 end
        strip.model,strip.client,strip.size=m,client,size
        local show=#m.marks>0
        title:SetShown(show);strip.prev:SetShown(show);strip.next:SetShown(show)
        Fit(title,f,0,551,w,19)
        Place(strip.prev,f,0,571,27,46);Place(strip.next,f,w-27,571,27,46)
        local bw=(w-59)/size
        for i=1,size do
            local b=strip.buttons[i]
            Place(b,f,32+(i-1)*bw,571,bw-5,46)
            Place(b.icon,b,8,9,28,28);Fit(b.caption,b,42,4,bw-55,19);Fit(b.detail,b,42,23,bw-55,18)
        end
        local n=0
        local last={-10,-10}
        for _,h in ipairs(m.marks) do
            local x=7+(w-156)*h.ms/math.max(1,m.duration)
            if x-last[h.side]>=5 then
                n=n+1;last[h.side]=x
                local t=strip.pins[n]
                if not t then t=slider:CreateTexture(nil,"ARTWORK");strip.pins[n]=t end
                local c=sides[h.side].color
                t:SetColorTexture(c[1],c[2],c[3],.95)
                Place(t,slider,x-1,h.side==1 and 3 or 15,2,6);t:Show()
            end
        end
        for i=n+1,#strip.pins do strip.pins[i]:Hide() end
        Refresh()
    end
    function strip.Clear()
        strip.model=nil
        for _,b in ipairs(strip.buttons) do
            if ns.Tooltips then ns.Tooltips.ClearReviewSpell(b) end
            b.mark=nil;b.detail:SetText("");b.caption:SetText("");b:Hide()
        end
    end
    return strip
end

local function LoopControls(f,read,run)
    local loop={}
    local function Refresh()
        local m,pos,clip=read()
        loop.toggle.label:SetText(L(loop.active and "Loop on" or "Loop off"))
        loop.toggle:SetEnabled(m.playable and not loop.start)
        loop.first.label:SetText(loop.start and L("Cancel") or L("Set start"))
        loop.first:SetEnabled(loop.start~=nil or m.playable and pos<=m.duration-250)
        loop.last:SetEnabled(loop.start~=nil and pos-loop.start>=250)
        local a=loop.start or clip and clip.first or 0
        local b=not loop.start and (clip and clip.last or m.duration)
        loop.range:SetText(Clock(a).." – "..(b and Clock(b) or "…"))
    end
    loop.first=Button(f,"Set start",function()
        local _,pos=read()
        if loop.start then loop.start=nil else loop.start=pos end
        loop.active=false;run(false,pos)
    end)
    loop.last=Button(f,"Set end",function()
        local _,pos=read()
        if not loop.start or pos-loop.start<250 then return end
        local a=loop.start;loop.start=nil;loop.active=true
        run(true,a,nil,{first=a,last=pos})
    end)
    loop.toggle=Button(f,"Loop off",function()
        local m,pos,clip,playing=read()
        loop.active=not loop.active
        if loop.active and (not playing or pos>=(clip and clip.last or m.duration)) then
            run(true,clip and clip.first or 0,nil,clip)
        else Refresh() end
    end)
    loop.range=Label(f,12,C.gold)
    loop.Refresh=Refresh
    function loop.Draw(w)
        local rw=math.min(w*.36,202);local bw=(w-rw)/3
        Place(loop.first,f,0,519,bw-5,30);Place(loop.last,f,bw,519,bw-5,30)
        Fit(loop.range,f,bw*2,519,rw-5,30);Place(loop.toggle,f,w-bw,519,bw,30)
        Refresh()
    end
    function loop.Reset()loop.active=false;loop.start=nil end
    return loop
end

function UI.New(parent,classes,Medal,Spell,library)
    local view={}
    local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT");f:Hide()
    local track=Panel(f)
    local vs=f:CreateTexture(nil,"ARTWORK")
    vs:SetTexture(skin.."DuelBrand.png")
    vs:SetTexCoord(0,80/512,25/128,93/128)
    local clock=Label(f,21,C.pale)
    local phase=Label(f,11,C.gold)
    local hall=f:CreateTexture(nil,"BACKGROUND")
    hall:SetTexture(skin.."Hall\\HallVeteran.png")
    local shade=Wash(f,{.055,.031,.048},.57)
    local rule=Wash(f,C.goldDim,.72,"BORDER")
    local header=Wash(f,{.15,.043,.039},1)
    local logo=f:CreateTexture(nil,"ARTWORK")
    logo:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
    local ruler,ticks={},{}
    local pointer=Wash(track,C.gold,1,"OVERLAY")
    local slider=CreateFrame("Slider",nil,f);slider:SetOrientation("HORIZONTAL")
    local rail=Wash(slider,C.goldDim,.6);local fill=Wash(slider,C.gold,1,"ARTWORK")
    local thumb=slider:CreateTexture(nil,"OVERLAY")
    thumb:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Textures\\SliderThumb.tga")
    thumb:SetSize(14,14);slider:SetThumbTexture(thumb);slider:SetValueStep(1)
    local elapsed=Label(f,12,C.pale);local total=Label(f,12,C.muted)
    local status=Label(f,12,C.muted)
    local record,revision,analysis,pair,model,watch,exchange
    local pos,speed,playing,focus,clip,mine,setting=0,1,false
    local width,left,span,scale,interval,frameTime,checkTime,lastClock
    local Paint,Run,Load,Update
    local loop=LoopControls(f,function()return model,pos,clip,playing end,function(...)Run(...)end)
    local strip=Highlights(f,Spell,function(ms)
        local range=R.Clip(model,ms);loop.start=nil;Run(true,range.first,nil,range)
    end)
    local ghostButton=Button(f,"Ghost Replay",function()library.ToggleGhost()end)
    local function Driver()
        f:SetScript("OnUpdate",(playing or watch) and Update or nil)
    end
    local function Jump(self)
        local v=self.item
        if not v then return end
        loop.active=false
        local group=self.group
        if group and focus and group[focus.order-group[1].order+1]==focus then
            v=group[(focus.order-group[1].order+1)%#group+1]
        end
        Run(false,v.ms,v)
    end
    local sides={Side(f,track,{.48,.81,1},"LEFT",Medal,Jump),Side(f,track,{1,.57,.34},"RIGHT",Medal,Jump)}
    local function Step(dir)
        local v=R.Step(model,pos,focus,dir)
        if v then loop.active=false;Run(false,v.ms,v) end
    end
    local restart=Button(f,"Full duel",function()loop.Reset();Run(true,0)end)
    local previous=Button(f,"Previous",function()Step(-1)end)
    local play=Button(f,"Play",function()
        if playing then Run(false,pos,nil,clip)
        elseif pos>=(clip and clip.last or model.duration) then Run(true,clip and clip.first or 0,nil,clip)
        else Run(true,pos,nil,clip) end
    end,true)
    local nextCast=Button(f,"Next",function()Step(1)end)
    local mode=Button(f,"Mine only",function()
        if model.ghost then library.ChooseGhost() elseif pair then mine=not mine;Load() end
    end)
    local motion=Button(f,"Reduce Motion",function()
        ns.Settings.Set("reduceMotion",not ns.Settings.Get("reduceMotion"))
        if model then Paint() end
    end)
    local rates,clips={},{}
    local function SetSpeed(value)
        speed=value
        for _,b in ipairs(rates) do b:SetAlpha(b.rate==speed and 1 or .58) end
    end
    local card=TurningCard(f,track,Spell,function()
        if not model or not model.turn then return end
        loop.start=nil;SetSpeed(.5);Run(true,model.turn.first,nil,model.turn)
    end)
    for i,rate in ipairs({.5,1,2}) do
        local value=rate
        rates[i]=Button(f,tostring(rate).."x",function()
            SetSpeed(value)
        end)
        rates[i].rate=rate
        clips[i]=Button(f,"",function(self)loop.start=nil;Run(true,self.clip.first,nil,self.clip)end)
    end
    slider:HookScript("OnMouseDown",function()if playing then Run(false,pos,nil,clip) end end)
    slider:SetScript("OnValueChanged",function(_,v)
        if model and not setting then
            local inside=clip and v>=clip.first and v<=clip.last
            if not inside and clip then loop.active=false end
            Run(false,v,nil,inside and clip or nil)
        end
    end)
    local function Bind(b,v)
        if b.item~=v then
            Clear(b);b.item=v;b.client=record.client;b.ghost=model.ghost
            if not v.icon or v.icon=="Interface\\Icons\\INV_Misc_QuestionMark" then v.name,v.icon=Spell(v.row) end
            b.icon:SetTexture(v.icon);b:Show()
        end
    end
    local function Release(s)
        Clear(s.cast);s.cast:Hide();s.groups=nil;s.key=nil
        for _,b in ipairs(s.pool) do Clear(b);b:Hide() end
    end
    local function Lane(s,i,anchor,reduced)
        local lane=model.lanes[i]
        local current,gap=R.At(lane,pos,focus)
        local ended=lane.finish and pos>lane.finish
        local key=current or gap or ended and "done" or false
        if s.key~=key then
            s.key=key
            if current then
                Bind(s.cast,current);s.spell:SetText(current.name);s.time:SetText(Clock(current.ms))
            else
                Clear(s.cast);s.cast:Hide()
                s.spell:SetText(ended and L("Recording ended.") or gap and L("Recording gap") or "—");s.time:SetText("")
            end
        end
        PortraitLight(s,pos,current,reduced)
        local first,last=anchor-span/(2*scale),anchor+span/(2*scale)
        local l=lane.left and math.max(first,lane.left)
        local r=lane.right and math.min(last,lane.right)
        local gapWidth=l and (r-l)*scale or 0
        s.gap:SetShown(gapWidth>0);s.gapText:SetShown(gapWidth>=105)
        if gapWidth>0 then
            local x=left+(l-first)*scale
            Place(s.gap,track,x,s.y-29,gapWidth,58)
            Place(s.gapText,track,x,s.y-10,gapWidth,20)
        end
        local tail=lane.finish and math.max(first,lane.finish)
        s.ended:SetShown(tail~=nil and tail<last)
        if tail and tail<last then Place(s.ended,track,left+(tail-first)*scale,s.y-29,(last-tail)*scale,58) end
        local currentX=current and left+(current.ms-first)*scale
        local trailWidth=currentX and math.min(102,currentX-left+16) or 0
        local shine=not reduced and trailWidth>5 and currentX<=left+span
        s.trail:SetShown(shine==true)
        if shine then
            Place(s.trail,track,currentX-trailWidth,s.y-13,trailWidth,26)
            s.trail:SetAlpha(math.max(.22,1-(pos-current.ms)*.0004))
        end
        local count=0
        s.marked=false
        for k=R.Index(s.groups,first-1)+1,#s.groups do
            local group=s.groups[k]
            if group.ms>last then break end
            local x=left+(group.ms-first)*scale
            local v=group[math.max(1,R.Index(group,pos))]
            if current and group[current.order-group[1].order+1]==current then v=current end
            count=count+1
            local b=s.pool[count]
            -- Position reserves every visible slot, including a split across a gap.
            Bind(b,v)
            if b.group~=group then b.group=group;b.count:SetText(#group>1 and tostring(#group) or "") end
            b:ClearAllPoints();b:SetPoint("CENTER",track,"TOPLEFT",x,-s.y)
            local hot=current==v
            local key=model.turn and (model.turn.a==v or model.turn.b==v)
            -- A cluster can be displaying a different spell. Never draw a
            -- timing link to that icon or to a different point in time.
            if key and group.ms==v.ms then s.marked=true end
            local size=hot and 42 or 36
            if b.diameter~=size then b:SetSize(size,size);b.diameter=size end
            local tint=(key or v.burst) and C.gold or s.tint
            if b.tint~=tint then b.rim:SetColorTexture(unpack(tint));b.tint=tint end
            local opacity=v.ms>pos and .55 or hot and 1 or .86
            if b.opacity~=opacity then b:SetAlpha(opacity);b.opacity=opacity end
            local rim=(hot or key or v.burst) and 1 or .61
            if b.edgeAlpha~=rim then b.rim:SetAlpha(rim);b.edgeAlpha=rim end
        end
        for j=count+1,#s.pool do
            local b=s.pool[j];if b.item then Clear(b);b:Hide() end
        end
    end
    Paint=function()
        local reduced=ns.Settings.Get and ns.Settings.Get("reduceMotion")
        -- Reduced motion advances in fixed pages instead of panning the view.
        if view.quiet~=(reduced==true) then
            view.quiet=reduced==true
            motion.label:SetText(L(view.quiet and "Reduce Motion: On" or "Reduce Motion: Off"))
        end
        local anchor=pos
        if reduced then
            local page=span/scale
            anchor=(math.floor(pos/page)+.5)*page
        end
        local center=left+span/2
        local x=center+(pos-anchor)*scale
        Place(pointer,track,x-3,20,6,5)
        for i,s in ipairs(sides) do
            if #model.lanes[i]>0 then
                Place(s.needle,track,x-1,s.y-30,2,60);Place(s.halo,track,x-10,s.y-32,20,64)
            end
        end
        local tick=math.ceil((anchor-span/(2*scale))/interval)
        for k,t in ipairs(ruler) do
            local at=(tick+k-1)*interval
            local tx=center+(at-anchor)*scale
            local show=at>=0 and at<=model.duration and tx<=left+span
            t:SetShown(show);ticks[k]:SetShown(show)
            if show then
                if t.stamp~=at then t.stamp=at;t:SetText(string.format("%d:%02d",math.floor(at/60000),at/1000%60)) end
                Place(t,track,tx-24,4,48,16);Place(ticks[k],track,tx,20,1,128)
            end
        end
        for i,s in ipairs(sides) do Lane(s,i,anchor,reduced) end
        card.Paint(model.turn,pos,anchor,scale,left,span,reduced,sides)
        if lastClock~=math.floor(pos/100) then
            lastClock=math.floor(pos/100);clock:SetText(Clock(pos));elapsed:SetText(Clock(pos))
            local a,b=sides[1].key,sides[2].key
            local burst=type(a)=="table" and a.burst and pos-a.ms<2500 or type(b)=="table" and b.burst and pos-b.ms<2500
            phase:SetText(L(pos>=model.duration and "Duel ended" or burst and "Burst" or model.turn and pos>=model.turn.first and pos<model.turn.last and "Turning point" or "Replay"))

        end
        setting=true;slider:SetValue(pos);setting=false
        fill:SetWidth(math.max(.01,(width-156)*pos/math.max(1,model.duration)))
        previous:SetEnabled(R.Step(model,pos,focus,-1)~=nil)
        nextCast:SetEnabled(R.Step(model,pos,focus,1)~=nil)
    end
    Run=function(active,at,item,section)
        playing=active and model.playable
        pos=math.max(0,math.min(model.duration,at));focus=item;clip=section;frameTime=0;view.carry=0
        play.label:SetText(L(playing and "Pause" or "Play"))
        for _,b in ipairs(clips) do b:SetAlpha((not clip or b.clip==clip) and 1 or .62) end
        loop.Refresh();Paint();Driver()
    end
    local function Position(s,i)
        local w=width*.5-math.min(55,width*.087)
        local right=i==2
        local p=s.panel
        local function SideX(x,size)return right and w-x-size or x end
        Place(p,f,right and width-w or 0,36,w,140)
        local diameter=math.min(102,w*.32)
        local radius=diameter*.5
        local x=SideX(diameter*.27,diameter)+radius
        s.width,s.cx,s.radius=w,x,radius
        Place(s.wash,p,x-diameter,0,2*diameter,140)
        Place(s.flare,p,x-diameter,45,diameter*2,50)
        local function Center(tex,d)Place(tex,p,x-d*.5,70-d*.5,d,d)end
        Center(s.rim,diameter*1.26);Center(s.icon,diameter*.90);Center(s.orbit,diameter*1.28)
        local offset=diameter*1.45
        local tw=w-offset-4
        Place(s.line,p,SideX(offset,tw),64,tw,1)
        Fit(s.name,p,SideX(offset,tw),11,tw,29);Fit(s.class,p,SideX(offset,tw),39,tw,21)
        local size=math.min(40,tw*.27)
        Place(s.cast,p,SideX(offset,size),91-size/2,size,size)
        local sw=tw-size-7
        Fit(s.spell,p,SideX(offset+size+7,sw),69,sw,24);Fit(s.time,p,SideX(offset+size+7,sw),94,sw,18)
        s.y=right and 118 or 57
        Place(s.band,track,5,s.y-30,width-10,60)
        Place(s.baseline,track,left-17,s.y,span+34,1)
        Fit(s.title,track,8,s.y-12,left-36,24);Fit(s.empty,track,left-16,s.y-12,span+32,24)
        local evidence=record.evidence or {}
        local class=evidence.class
        if right then class=evidence.opponentClass end
        local name=L(right and "Opponent" or "You")
        local info=classes[class] and L(classes[class]) or ""
        if model.ghost then
            local other=right and library.ghost.record or record
            class=other.evidence and other.evidence.class
            local outcome=({won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated"})[other.outcome]
            name=L(right and "Ghost" or "You").." #"..tostring(right and library.ghost.id or revision)
            info=L(outcome or "Unknown").." • "..Clock(other.elapsed)
        end
        Palette(s,class,model.ghost and right,right)
        s.name:SetText(name);s.title:SetText(name);s.class:SetText(info)
        s.icon:SetTexture(classes[class] and "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark")
        s.icon:SetTexCoord(.07,.93,.07,.93)
        local lane=model.lanes[i]
        s.needle:SetShown(#lane>0);s.halo:SetShown(#lane>0)
        s.empty:SetText(#lane>0 and "" or right and not model.shared and not model.ghost and L(pair and "Mine only" or "No shared recording") or L("No spells recorded"))
        s.groups=R.Clusters(lane,45/scale)
        -- At most one extra group can straddle the recording gap.
        local slots=math.min(#s.groups,math.ceil(span/45)+2)
        for k=#s.pool+1,slots do
            local button=SpellButton(track,s.color,Jump)
            button:Hide();s.pool[k]=button
        end
    end
    local function LayoutControls()
        local rw=math.min(53,width*.085)
        local bw=(width-3*rw-35)/4
        for i,b in ipairs({restart,previous,play,nextCast}) do Place(b,f,(i-1)*(bw+5),364,bw,35) end
        for i,b in ipairs(rates) do
            Place(b,f,width-(4-i)*(rw+5)+5,364,rw,35);b:SetAlpha(b.rate==speed and 1 or .58)
        end
        local enabled=model.playable
        restart:SetEnabled(enabled);play:SetEnabled(enabled)
        local cw=(width+6)/(#model.clips+1)
        Place(motion,f,width-cw+6,481,cw-6,32)
        for i,b in ipairs(clips) do
            local section=model.clips[i];b.clip=section;b:SetShown(section~=nil)
            if section then
                Place(b,f,(i-1)*cw,481,cw-6,32);b.label:SetText(L(section.key));b:SetEnabled(enabled)
            end
        end
        loop.Draw(width);strip.Draw(model,record.client,width,sides,slider)
        local mw=math.min(160,width*.27)
        local option=model.ghost or pair~=nil
        mode:SetShown(option);mode.label:SetText(L(model.ghost and "Change duel" or mine and "Both recordings" or "Mine only"))
        Place(mode,f,width-2*mw-5,2,mw,31)
        ghostButton.label:SetText(L(model.ghost and "Exit ghost" or "Ghost Replay"))
        ghostButton:SetEnabled(model.ghost or library.ghostID~=nil)
        Place(ghostButton,f,width-mw,2,mw,31)
        Fit(status,f,38,2,width-38-(option and 2*mw+15 or mw+6),32)
        local text=L(model.shared and "Both recordings" or "Mine only")
        if model.ghost then text=L(model.aligned and "Duel starts aligned" or "Recording starts aligned") end
        if model.partial then text=text.."  •  "..L("Partial recording") end
        status:SetText(text)
    end
    local function Layout()
        lastClock=nil
        local mid=width/2
        left=math.min(122,width*.19);span=math.max(1,width-left-30)
        scale=math.max(.043,math.min(.1,span/11000));interval=scale<.057 and 2000 or 1000
        f:SetSize(width,620)
        Place(header,f,0,0,width,36);Place(logo,f,7,5,26,26)
        Place(hall,f,0,36,width,140);Place(shade,f,0,36,width,140);Place(rule,f,0,175,width,1)
        local slice=math.min(.48,140/width)
        hall:SetTexCoord(0,1,.48-slice,.48+slice)
        Place(vs,f,mid-29,52,58,50);Fit(clock,f,mid-48,110,96,26)
        Fit(phase,f,mid-45,137,90,20)
        Place(track,f,0,177,width,155)
        card.Layout(width,model)
        for i,s in ipairs(sides) do Position(s,i) end
        for i=#ruler+1,math.ceil(span/(scale*interval))+1 do
            ruler[i]=Label(track,10,C.muted);ticks[i]=Wash(track,C.goldDim,.25)
        end
        Place(slider,f,71,335,width-142,24);Place(rail,slider,7,10,width-156,4)
        Place(fill,slider,7,10,1,4)
        Fit(elapsed,f,0,335,70,24);Fit(total,f,width-70,335,70,24)
        total:SetText(Clock(model.duration))
        setting=true;slider:SetMinMaxValues(0,math.max(1,model.duration));setting=false
        LayoutControls()
    end
    Load=function()
        local at=pos-(model and model.offset or 0)
        local initial=not model
        for _,s in ipairs(sides) do Release(s) end
        loop.Reset()
        model=R.Build(record,analysis,not mine and pair or nil,library.ghost and library.ghost.record)
        view.ghost=library.ghost
        Layout();Run(playing,initial and 0 or at+model.offset)
    end
    local function CheckPair(force)
        local d=ns.DualReview
        if library.ghost then
            pair,watch,exchange,mine=nil,nil,nil,nil
            return view.ghost~=library.ghost
        end
        if not d or record.scope~="LOCAL" or not revision then return false end
        local message,live=d.Status(L,revision)
        watch=live
        local ready=live and (not d.CanCommunicate or d.CanCommunicate())
        if force or exchange~=message or not live or ready~=view.ready then
            view.ready=ready
            exchange=message
            local previousPair=pair
            pair=ready and d.GetPair(revision) or nil
            if not pair then mine=false end
            return (previousPair~=nil)~=(pair~=nil)
        end
        return false
    end
    Update=function(_,dt)
        if watch then
            checkTime=checkTime+dt
            if checkTime>=.5 then
                checkTime=0
                if CheckPair(false) then Load() elseif not watch then Driver() end
            end
        end
        if not playing then return end
        frameTime=frameTime+dt
        local due=frameTime+(view.carry or 0)
        if due+1e-8<1/60 then return end
        view.carry=dt<1/60 and math.max(0,due-1/60) or 0
        local done
        pos,done=R.Advance(pos,frameTime*speed*1000,clip,model.duration,loop.active)
        frameTime=0
        if done then Run(false,pos,nil,clip) else Paint() end
    end
    local function Stop()
        f:SetScript("OnUpdate",nil);view.ready=nil;view.ghost=nil
        loop.Reset();strip.Clear()
        playing,watch,exchange,pair,model,focus,clip,mine=nil,nil,nil,nil,nil,nil,nil,nil
        for _,s in ipairs(sides) do Release(s);s.spell:SetText("");s.time:SetText("") end
        for _,b in ipairs(clips) do b.clip=nil end
        pos,checkTime,frameTime=0,0,0
    end
    f:SetScript("OnHide",Stop)
    f:SetScript("OnShow",function()
        if record and (CheckPair(true) or not model) then Load() end
    end)
    function view.Hide()
        record,revision,analysis=nil,nil,nil
        f:Hide();if model then Stop() end
    end
    function view.Draw(w,r,id,a)
        if r~=record or id~=revision or view.ghost~=library.ghost then Stop() end
        record,revision,analysis,width=r,id,a,w
        if CheckPair(true) or not model then Load() else Layout();Paint();Driver() end
        f:Show()
        return 620
    end
    function view.Watch(ms)
        if not model or not model.playable then return end
        local range=R.Clip(model,ms+model.offset)
        loop.Reset();Run(true,range.first,nil,range)
    end
    return view
end
