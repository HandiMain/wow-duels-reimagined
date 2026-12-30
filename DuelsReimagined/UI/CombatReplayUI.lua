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
        if v then return v.row,self.client,L(v.side==1 and "You - LOCAL" or self.ghost and "Ghost" or "Opponent - PEER REPORTED").." | "..Clock(v.ms) end
    end) end
    return b
end
local function Side(root,track,color,align,Medal,click)
    local s={pool={},color=color}
    local p=Panel(root);s.panel=p
    s.wash=Wash(p,color,.09);s.line=Wash(p,color,.8,"ARTWORK")
    s.icon=p:CreateTexture(nil,"ARTWORK");s.rim=Medal(p,s.icon)
    s.name=Label(p,16,color,align);s.class=Label(p,12,C.muted,align)
    s.cast=SpellButton(p,color,click);s.spell=Label(p,15,C.pale,align)
    s.time=Label(p,12,C.muted,align)
    s.needle=Wash(track,C.gold,1,"OVERLAY");s.halo=Wash(track,C.gold,.14,"ARTWORK")
    s.band=Wash(track,color,.09);s.title=Label(track,12,color);s.empty=Label(track,12,C.muted)
    return s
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
        Fit(title,f,0,427,w,19)
        Place(strip.prev,f,0,448,27,46);Place(strip.next,f,w-27,448,27,46)
        local bw=(w-59)/size
        for i=1,size do
            local b=strip.buttons[i]
            Place(b,f,32+(i-1)*bw,448,bw-5,46)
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
        Place(loop.first,f,0,392,bw-5,30);Place(loop.last,f,bw,392,bw-5,30)
        Fit(loop.range,f,bw*2,392,rw-5,30);Place(loop.toggle,f,w-bw,392,bw,30)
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
    vs:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ShowdownVS.png")
    local clock=Label(f,15,C.pale)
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
    local rates,clips={},{}
    for i,rate in ipairs({.5,1,2}) do
        local value=rate
        rates[i]=Button(f,tostring(rate).."x",function()
            speed=value
            for _,b in ipairs(rates) do b:SetAlpha(b.rate==speed and 1 or .58) end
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
        if current then
            local pulse=reduced and 0 or math.max(0,1-(pos-current.ms)/430)
            s.cast.rim:SetAlpha(.6+.4*pulse)
            s.line:SetAlpha(.5+.5*pulse)
        else s.line:SetAlpha(.5) end
        local first,last=anchor-span/(2*scale),anchor+span/(2*scale)
        local count=0
        for k=R.Index(s.groups,first-1)+1,#s.groups do
            local group=s.groups[k]
            if group.ms>last then break end
            local x=left+(group.ms-first)*scale
            local v=group[math.max(1,R.Index(group,pos))]
            if current and group[current.order-group[1].order+1]==current then v=current end
            count=count+1
            local b=s.pool[count]
            if not b then b=SpellButton(track,s.color,Jump);s.pool[count]=b end
            Bind(b,v)
            if b.group~=group then b.group=group;b.count:SetText(#group>1 and tostring(#group) or "") end
            b:ClearAllPoints();b:SetPoint("CENTER",track,"TOPLEFT",x,-s.y)
            b:SetAlpha(v.ms>pos and .36 or current==v and 1 or .78)
            b.rim:SetAlpha(current==v and 1 or .48)
        end
        for j=count+1,#s.pool do
            local b=s.pool[j];if b.item then Clear(b);b:Hide() end
        end
    end
    Paint=function()
        local reduced=ns.Settings.Get and ns.Settings.Get("reduceMotion")
        -- Reduced motion advances in fixed pages instead of panning the view.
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
                Place(s.needle,track,x-1,s.y-24,2,48);Place(s.halo,track,x-6,s.y-24,12,48)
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
                Place(t,track,tx-24,4,48,16);Place(ticks[k],track,tx,20,1,109)
            end
        end
        for i,s in ipairs(sides) do Lane(s,i,anchor,reduced) end
        if lastClock~=math.floor(pos/100) then
            lastClock=math.floor(pos/100);clock:SetText(Clock(pos));elapsed:SetText(Clock(pos))
        end
        setting=true;slider:SetValue(pos);setting=false
        fill:SetWidth(math.max(.01,(width-156)*pos/math.max(1,model.duration)))
        previous:SetEnabled(R.Step(model,pos,focus,-1)~=nil)
        nextCast:SetEnabled(R.Step(model,pos,focus,1)~=nil)
    end
    Run=function(active,at,item,section)
        playing=active and model.playable
        pos=math.max(0,math.min(model.duration,at));focus=item;clip=section;frameTime=0
        play.label:SetText(L(playing and "Pause" or "Play"))
        for _,b in ipairs(clips) do b:SetAlpha((not clip or b.clip==clip) and 1 or .62) end
        loop.Refresh();Paint();Driver()
    end
    local function Position(s,i)
        local w=width*.5-math.min(47,width*.085)
        local right=i==2
        local p=s.panel
        local function SideX(x,size)return right and w-x-size or x end
        Place(p,f,right and width-w or 0,0,w,137)
        Place(s.wash,p,5,5,w-10,127);Place(s.line,p,12,67,w-24,1)
        Place(s.rim,p,SideX(4,64),2,64,64);Place(s.icon,p,SideX(17,38),15,38,38)
        Fit(s.name,p,SideX(68,w-78),10,w-78,24);Fit(s.class,p,SideX(68,w-78),34,w-78,20)
        Place(s.cast,p,SideX(14,42),81,42,42)
        Fit(s.spell,p,SideX(64,w-74),78,w-74,25);Fit(s.time,p,SideX(64,w-74),103,w-74,19)
        s.y=right and 103 or 51
        Place(s.band,track,7,s.y-23,width-14,46)
        Fit(s.title,track,10,s.y-12,left-32,24);Fit(s.empty,track,left-16,s.y-12,span+32,24)
        local evidence=record.evidence or {}
        local class=evidence.class
        if right then class=evidence.opponentClass end
        local name=L(right and "Opponent" or "You")
        local info=classes[class] and L(classes[class]) or ""
        if model.ghost then
            local other=right and library.ghost.record or record
            class=other.evidence.class
            local outcome=({won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated"})[other.outcome]
            name=L(right and "Ghost" or "You").." #"..tostring(right and library.ghost.id or revision)
            info=L(outcome or "Unknown").." • "..Clock(other.elapsed)
        end
        s.name:SetText(name);s.title:SetText(name);s.class:SetText(info)
        s.icon:SetTexture(classes[class] and "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark")
        s.icon:SetTexCoord(.07,.93,.07,.93)
        local lane=model.lanes[i]
        s.needle:SetShown(#lane>0);s.halo:SetShown(#lane>0)
        s.empty:SetText(#lane>0 and "" or right and not model.shared and not model.ghost and L(pair and "Mine only" or "No shared recording") or L("No spells recorded"))
        s.groups=R.Clusters(lane,39/scale)
    end
    local function LayoutControls()
        local rw=math.min(53,width*.085)
        local bw=(width-3*rw-35)/4
        for i,b in ipairs({restart,previous,play,nextCast}) do Place(b,f,(i-1)*(bw+5),311,bw,35) end
        for i,b in ipairs(rates) do
            Place(b,f,width-(4-i)*(rw+5)+5,311,rw,35);b:SetAlpha(b.rate==speed and 1 or .58)
        end
        local enabled=model.playable
        restart:SetEnabled(enabled);play:SetEnabled(enabled)
        local cw=(width+6)/#model.clips
        for i,b in ipairs(clips) do
            local section=model.clips[i];b.clip=section;b:SetShown(section~=nil)
            if section then
                Place(b,f,(i-1)*cw,353,cw-6,32);b.label:SetText(L(section.key));b:SetEnabled(enabled)
            end
        end
        loop.Draw(width);strip.Draw(model,record.client,width,sides,slider)
        local mw=math.min(160,width*.27)
        local option=model.ghost or pair~=nil
        mode:SetShown(option);mode.label:SetText(L(model.ghost and "Change duel" or mine and "Both recordings" or "Mine only"))
        Place(mode,f,width-2*mw-5,501,mw,31)
        ghostButton.label:SetText(L(model.ghost and "Exit ghost" or "Ghost Replay"))
        ghostButton:SetEnabled(model.ghost or library.ghostID~=nil)
        Place(ghostButton,f,width-mw,501,mw,31)
        Fit(status,f,0,500,width-(option and 2*mw+15 or mw+6),32)
        local text=L(model.shared and "Both recordings" or "Mine only")
        if model.ghost then text=L(model.aligned and "Duel starts aligned" or "Recording starts aligned") end
        if model.partial then text=text.."  •  "..L("Partial recording") end
        status:SetText(text)
    end
    local function Layout()
        local mid=width/2
        left=math.min(108,width*.19);span=math.max(1,width-left-30)
        scale=math.max(.04,math.min(.1,span/9000));interval=scale<.057 and 2000 or 1000
        f:SetSize(width,538);Place(vs,f,mid-35,12,70,70);Fit(clock,f,mid-41,85,82,24)
        Place(track,f,0,142,width,137)
        for i,s in ipairs(sides) do Position(s,i) end
        for i=#ruler+1,math.ceil(span/(scale*interval))+1 do
            ruler[i]=Label(track,10,C.muted);ticks[i]=Wash(track,C.goldDim,.25)
        end
        Place(slider,f,71,282,width-142,24);Place(rail,slider,7,10,width-156,4)
        Place(fill,slider,7,10,1,4)
        Fit(elapsed,f,0,282,70,24);Fit(total,f,width-70,282,70,24)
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
        if frameTime<1/30 then return end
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
        return 538
    end
    function view.Watch(ms)
        if not model or not model.playable then return end
        local range=R.Clip(model,ms+model.offset)
        loop.Reset();Run(true,range.first,nil,range)
    end
    return view
end
