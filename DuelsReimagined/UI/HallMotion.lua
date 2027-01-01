local _,ns=...
local L=ns.LivingSurfaces
local H={}
ns.HallMotion=H
local floor,min,max=math.floor,math.min,math.max
local unpack=unpack or table.unpack
local started=GetServerTime and GetServerTime()
local gainColor,lossColor={.65,.91,.53},{1,.57,.51}

-- Only the newest local duel can supply the chip. No inferred awards from
-- changes to the leaderboard, a placement, or a historical replay.
function H.Latest(d,p)
    if not d or d.scope~="LOCAL" or not d.me or d.storageReason or d.peerReason
        or not p or not p.rank or p.rank.provisional then return end
    local r=d.matches and d.matches[1]
    if not r or not r.id or not r.peer or r.kind~="standard" or not r.confirmed or r.placement
        or r.category~="Ranked" or r.after~=p.rating or type(r.before)~="number"
        or type(r.delta)~="number" or r.before+r.delta~=p.rating
        or r.season~=d.current or d.current<=0 then return end
    return r
end

local function anchor(t,parent,x,y,w,h)
    t:ClearAllPoints()
    t:SetPoint("CENTER",parent,"CENTER",x,y)
    t:SetSize(w,h)
end

-- A settlement can leave one small receipt. No window, timer, audio or
-- animation starts here. Studio samples and manual replays never settle.
local receipt,lastCycle
function H.Settled(cycle,event,first)
    if not cycle or cycle=="unlock" then return end
    if receipt and receipt.cycle==cycle and (not event or event.id~=receipt.id
        or event.rating~=receipt.rating or event.kind~=receipt.kind or event.season~=receipt.season) then
        receipt=nil
    end
    if not first or lastCycle==cycle then return end
    receipt=nil
    if not event then return end
    lastCycle=cycle
    if event.id and (event.kind=="promotion" or event.kind=="placement")
        and ns.Settings.Get("notificationEnabled") and ns.Settings.Get("rankCinematic")
        and not ns.Settings.Get("reduceMotion") then
        receipt={cycle=cycle,id=event.id,rating=event.rating,kind=event.kind,season=event.season}
    end
end
local function Promotion(d,p)
    if not receipt or d.scope~="LOCAL" or d.peerReason=="rebuilding" then return false end
    local token=receipt
    receipt=nil
    local e,r=d.rankReveal,d.matches and d.matches[1]
    return d.me and not d.storageReason and not d.peerReason and d.current==token.season
        and p and p.rank and not p.rank.provisional and p.rating==token.rating
        and e and e.id==token.id and e.kind==token.kind and e.season==d.current
        and e.rating==p.rating and e.newRank and e.newRank.label==p.rank.label
        and r and r.confirmed and r.kind=="standard" and r.category=="Ranked"
        and r.season==d.current and r.milestoneID==token.id
        and ns.Settings.Get("notificationEnabled") and ns.Settings.Get("rankCinematic")
end

local skin="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local palette={
    [0]={1,.76,.44}, {1,.42,.09}, {1,.86,.54}, {.38,.86,1},
    {1,.59,.79}, {.29,.85,1}, {.63,.88,1},
}
local sin,cos,pi=math.sin,math.cos,math.pi
local function fx(parent,file,layer,level)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND",nil,level or -3)
    t:SetTexture(skin..file)
    t:SetBlendMode("ADD");t:SetAlpha(0)
    return t
end
local function move(t,parent,x,y)
    t:ClearAllPoints();t:SetPoint("CENTER",parent,"TOPLEFT",x,-y)
end
-- Positions are measured on the visible 736 x 414 paintings, before the
-- Hall crops them. Crest accents use a separate 256 x 256 coordinate space.
-- Contiguous clips in the 32 x 16 sheet from tools/community/generate_hall_light.py.
local clipFrames={[0]=68,52,132,200,1,1,20,38}
local firstTile={[0]=0}
for i=1,7 do firstTile[i]=firstTile[i-1]+clipFrames[i-1] end
local flame,stream,embers,snow,light,star,reflection,mist=0,1,2,3,4,5,6,7
local amber,gold,ice,blue,violet={1,.35,.08},{1,.76,.35},{.63,.88,1},{.12,.62,1},{.67,.27,1}
local function scenes()
    local rooms,room,cap,crestCap={},nil,0,0
    local function start(slot)
        room={world={},crest={},blends=0}
        rooms[slot]=room
    end
    local function add(list,row,x,y,w,h,color,alpha,rate,phase,mode)
        local blend=row==mist or row==reflection or (row==snow and rate*clipFrames[row]<60)
        list[#list+1]={first=firstTile[row],frames=clipFrames[row],blend=blend,
            x=x,y=y,w=w,h=h,color=color,alpha=alpha,
            rate=rate or 0,phase=phase or 0,mode=mode}
        if blend then room.blends=room.blends+1 end
        if list==room.world then cap=max(cap,#list+room.blends) else crestCap=max(crestCap,#list) end
    end
    local function at(...) add(room.world,...) end
    local function crest(x,y,w,h,color,alpha,phase,mode)
        add(room.crest,mode=="glint" and star or light,x,y,w,h,color,alpha,0,phase,mode)
    end
    local function fire(x,y,w,h,rx,ry)
        local phase=x*.347
        at(light,x,y-h*.33,w*5,h*3.6,amber,.62,0,phase,"fire")
        at(flame,x,y-h*.48,w*1.12,h,{1,1,1},.85,1.08+.18*sin(x),phase,"fire")
        if w>=10 then at(embers,x+w*.17,y-h,w*1.55,h*2,gold,.94,.46,phase) end
        if rx then at(reflection,rx,ry,w*2.7,54,amber,.64,.53,phase,"fire") end
    end
    local function falls(x,y,w,h)
        at(stream,x,y+h*.5,w,h,ice,.65,1.22,x*.11)
        at(mist,x,y+h,w*2.3,h*.37,ice,.54,.42,x)
    end
    local function wind(y,speed)
        for i=0,5 do
            at(snow,72+120*i,y+sin(i)*28,167,235,ice,.73,speed+.04*cos(i),i*.36)
        end
    end

    start(0)
    fire(193,180,13,28,226,344);fire(495,177,14,30,496,368)
    fire(226,202,6,13);fire(251,215,4,9);fire(267,221,3,7)
    fire(390,222,3,7);fire(410,214,5,11);fire(444,201,7,15)
    fire(47,274,5,14);fire(61,282,5,12,137,374);fire(69,293,4,9)
    at(light,56,260,116,194,amber,.46,0,47*.347,"fire")
    at(mist,315,285,112,22,blue,.33,.13)
    at(light,317,215,37,177,blue,.15,0,3,"pulse")
    crest(89,61,125,133,amber,.37,193*.347,"fire")
    crest(130,24,34,32,gold,.75,2,"glint")

    start(1)
    fire(60,174,42,52,101,275);fire(676,174,44,52,619,275)
    fire(381,170,16,24,366,265);fire(518,169,16,24,509,272)
    falls(364,136,9,34)
    at(mist,505,164,103,41,ice,.27,.15)
    crest(126,107,13,141,gold,.48,381*.347,"fire")
    crest(126,60,54,42,gold,.92,.35,"glint")
    for d=-1,1,2 do crest(127+d*66,125,23,85,amber,.33,(d<0 and 60 or 676)*.347,"fire") end

    start(2)
    fire(79,222,39,42,161,311);fire(544,150,13,19);fire(727,126,17,18,710,277)
    falls(128,105,10,57);falls(255,121,13,28);falls(274,130,10,46);falls(264,149,10,32)
    wind(149,.26)
    at(mist,230,179,224,45,ice,.28,.15)
    at(mist,480,171,140,51,ice,.31,.16,2)
    for d=-1,1,2 do
        crest(127+d*54,82,60,23,ice,.49,d,"glint")
        crest(127+d*73,68,42,47,ice,.85,d+.21,"glint")
    end

    start(3)
    fire(246,88,27,28,353,255);fire(581,87,27,28,511,273)
    fire(59,217,27,29,60,277);fire(350,175,21,25);fire(514,175,22,25)
    falls(429,143,16,52)
    for d=-1,1,2 do
        local x,phase=d<0 and 157 or 692,(d<0 and 246 or 581)*.347
        at(light,x,180,103,179,amber,.41,0,phase,"fire")
        at(light,x,123,12,133,gold,.46,0,phase,"fire")
        at(reflection,x,264,44,53,amber,.37,.36,phase,"fire")
        for j=0,4 do crest(128+d*(61+5*j),144-j*21,25,53,gold,.56,-j*.57+d*.15,"glint") end
        crest(128+d*82,49,32,49,gold,.89,-2.62+d*.15,"glint")
    end
    crest(128,87,18,146,gold,.41,246*.347,"fire")

    start(4)
    falls(254,109,33,51);falls(241,166,32,57)
    falls(494,169,6,26);falls(571,136,6,24)
    fire(87,214,40,47,94,288);fire(669,214,38,43,617,281)
    at(light,112,140,97,105,amber,.62,0,1,"fire")
    at(light,625,134,97,105,amber,.62,0,2,"fire")
    at(star,530,54,96,116,ice,.95,0,0,"pulse")
    at(mist,255,225,91,21,ice,.4,.31)
    crest(128,72,65,66,violet,.92,0,"pulse")
    crest(128,72,42,56,ice,.73,0,"pulse")
    for d=-1,1,2 do
        crest(128+d*44,131,17,56,violet,.51,0,"pulse")
        crest(128+d*74,195,31,37,violet,.9,.8+d*.2,"glint")
    end

    start(5)
    falls(219,125,11,39);falls(271,133,19,54)
    fire(204,195,27,37,206,270);fire(592,195,28,41,563,275)
    fire(393,198,12,19);fire(531,198,12,18)
    at(light,477,88,16,229,blue,.58,0,0,"pulse")
    at(star,476,128,134,105,ice,.98,0,0,"pulse")
    at(light,476,128,77,77,blue,.56,0,0,"pulse")
    for i=1,3 do at(star,476,128,17,14,ice,.93,0,i*2*pi/3,"orbit") end
    local function crystal(x,y)
        local phase=-math.abs(x-476)*.022
        at(light,x,y,60,84,violet,.65,0,phase,"pulse")
        at(embers,x,y-18,32,54,violet,.86,.29,x)
    end
    crystal(70,143);crystal(91,167);crystal(56,248);crystal(692,185);crystal(663,211)
    crest(127,87,74,78,blue,.9,0,"pulse")
    crest(127,174,78,49,ice,.92,1.6,"glint")
    for d=-1,1,2 do
        crest(128+d*40,143,15,73,blue,.51,0,"pulse")
        crest(128+d*74,197,36,37,ice,.94,1.4,"glint")
    end

    start(6)
    wind(125,.49);wind(250,.58)
    for i,x in ipairs({51,134,670,611,566}) do
        local y=({43,163,72,55,158})[i]
        at(light,x,y,46,158,blue,.46,0,x*.045,"pulse")
    end
    for i=0,4 do at(mist,65+i*152,265+sin(i)*8,220,36,ice,.51,.29,-.16*i) end
    -- One cold ripple runs along each of the two painted fracture lines.
    for i,x in ipairs({38,78,130,171,203}) do
        at(light,x,({346,342,325,313,302})[i],46,11,blue,.77,0,-.48*i,"glint")
    end
    for i,x in ipairs({547,524,555,526,497,475}) do
        at(light,x,({386,366,359,339,317,314})[i],42,14,ice,.74,0,2.1-.48*i,"glint")
    end
    for d=-1,1,2 do
        crest(129+d*20,118,43,13,blue,.91,1.3,"pulse")
        crest(129+d*20,118,47,8,ice,.86,1.3,"pulse")
    end
    crest(129,105,23,29,blue,.8,1.3,"pulse")
    crest(129,172,54,36,ice,.82,2,"glint")
    return rooms,cap,crestCap
end

-- Static anchors and clipping are resolved only when the layout changes.
-- Animation advances UVs within one atlas. Only the three orbiting motes move.
local function environment(hall,emblem,sceneUV)
    local rooms,worldCount,crestCount=scenes()
    local world,crest,visible={},{},{}
    local function pool(list,parent,count,layer,level)
        for i=1,count do
            local t=fx(parent,"Hall\\LivingLight.png",layer,level)
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
            if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
            list[i]={art=t}
        end
    end
    pool(world,hall,worldCount,"BACKGROUND",-3)
    pool(crest,emblem,crestCount,"OVERLAY",1)
    local function clear()
        for i=#visible,1,-1 do
            local obj=visible[i]
            obj.art:SetAlpha(0)
            if obj.partner then obj.partner:SetAlpha(0);obj.partner=nil end
            visible[i]=nil
        end
    end
    local function place(list,defs,parent,x0,y0,sx,sy,left,top,right,bottom)
        local spare=#defs
        for i,d in ipairs(defs) do
            local w,h=d.w*sx,d.h*sy
            local x,y=x0+sx*d.x-w*.5,y0+sy*d.y-h*.5
            local l,r,u,b=max(left,x),min(right,x+w),max(top,y),min(bottom,y+h)
            local orbit=d.mode=="orbit"
            if r-l>=1 and b-u>=1 and (not orbit or
                (x-32*sx>=left and x+w+32*sx<=right and y-18*sy>=top and y+h+18*sy<=bottom)) then
                local obj=list[i]
                local t=obj.art
                obj.def,obj.frame=d,nil
                obj.x,obj.y,obj.sx,obj.sy=(l+r)*.5,(u+b)*.5,sx,sy
                obj.l,obj.r=(2+60*(l-x)/w)/2048,(2+60*(r-x)/w)/2048
                obj.u,obj.b=(2+60*(u-y)/h)/1024,(2+60*(b-y)/h)/1024
                move(t,parent,obj.x,obj.y);t:SetSize(r-l,b-u)
                t:SetVertexColor(unpack(d.color))
                if d.blend then
                    -- Interpolate slow clips using the unused tail of the same pool.
                    spare=spare+1
                    local partner=list[spare].art
                    obj.partner=partner
                    move(partner,parent,obj.x,obj.y);partner:SetSize(r-l,b-u)
                    partner:SetVertexColor(unpack(d.color))
                elseif not d.mode then t:SetAlpha(d.alpha) end
                visible[#visible+1]=obj
            end
        end
    end
    local function layout(slot,w,h,size,painted)
        clear()
        local room=rooms[slot]
        if not room then return end
        if painted then
            local x,y,sw,sh=-22,-17,w+44,h+17
            if slot~=0 then
                -- Invert exactly the same crop used by the underlying texture.
                local l,r,u,b=sceneUV(sw,sh)
                sw,sh=sw*1672/(2048*(r-l)),sh*941/(1024*(b-u))
                x,y=x-sw*(2048*l-188)/1672,y-sh*(1024*u-41)/941
            end
            place(world,room.world,hall,x,y,sw/736,sh/414,-22,-17,w+22,h)
        end
        place(crest,room.crest,emblem,0,0,size/256,size/256,0,0,size,size)
    end
    local function tile(obj,art,index)
        local x,y=(index%32)/32,floor(index/32)/16
        art:SetTexCoord(x+obj.l,x+obj.r,y+obj.u,y+obj.b)
    end
    local function animate(t)
        for i=1,#visible do
            local obj=visible[i]
            local d,a=obj.def,obj.art
            local pos=((d.rate*t+d.phase)%1)*d.frames
            local frame=floor(pos)
            if frame~=obj.frame then
                tile(obj,a,d.first+frame)
                if obj.partner then tile(obj,obj.partner,d.first+(frame+1)%d.frames) end
                obj.frame=frame
            end
            local f=1
            if d.mode then
                if d.mode=="fire" then
                    local s=t+d.phase
                    f=.7+.12*sin(s*12.7)+.08*sin(21*s+.6)+.1*sin(s*6.1)
                elseif d.mode=="glint" then
                    f=(.5+.5*sin(t*1.43+d.phase))^9
                elseif d.mode=="pulse" then
                    f=.58+.42*sin(t*2.1+d.phase)
                elseif d.mode=="orbit" then
                    local angle=t*1.8+d.phase
                    local dx=31*cos(angle)
                    move(a,hall,obj.x+dx*obj.sx,obj.y+(9*sin(angle)-.25*dx)*obj.sy)
                    f=.71+.28*sin(angle)
                end
            end
            if obj.partner then
                local mix=pos-frame
                a:SetAlpha(d.alpha*f*(1-mix))
                obj.partner:SetAlpha(d.alpha*f*mix)
            elseif d.mode then
                a:SetAlpha(d.alpha*f)
            end
        end
    end
    return layout,animate,clear
end

-- V02 promotion, path and placement accents share the same driver.
function H.Scene(hall,cells,links,sockets,emblem,sceneUV)
    local M=ns.Motion
    local key={}
    local aura,wave,spot,trail,edge,layoutRoom,atmosphere,clearRoom
    local slot,season,clock,width,height,cx,cy,radius,painted
    local flash,flashID,route,active,partial
    local function build()
        aura=fx(hall,"RankReveal\\Bloom.png","BACKGROUND",-4)
        wave=fx(hall,"RankReveal\\Ripple.png")
        spot=fx(cells[1].f:GetParent(),"RankReveal\\Bloom.png","BACKGROUND",1)
        trail=fx(cells[1].f:GetParent(),"RankReveal\\Glint.png","OVERLAY",2)
        edge=fx(sockets[1].fill:GetParent(),"RankReveal\\Glint.png","ARTWORK",3)
        layoutRoom,atmosphere,clearRoom=environment(hall,emblem,sceneUV)
    end
    local function stop()
        if active then M.Stop(key) end
        active,slot,flash,flashID,partial=nil,nil,nil,nil,nil
        if not aura then return end
        aura:SetAlpha(0);wave:SetAlpha(0);clearRoom()
        trail:SetAlpha(0);spot:SetAlpha(0);edge:SetAlpha(0)
    end
    local function tint(t,color) t:SetVertexColor(color[1],color[2],color[3]) end
    local function configure()
        local color=palette[slot]
        tint(aura,color);tint(wave,color);tint(spot,color)
        layoutRoom(slot,width,height,radius*2,painted)
        move(aura,hall,cx,cy);aura:SetSize(radius*3.4,radius*2.15)
        move(wave,hall,cx,cy)
        local icon=cells[slot+1].icon
        local w=icon:GetWidth()
        anchor(spot,icon,0,0,w*1.6,w*1.32)
        trail:SetSize(30,14);trail:SetVertexColor(1,.79,.34)
    end
    local function canPlay()
        if not hall:IsVisible() then stop();return false end
        if L.IsAllowed() then return true end
        stop()
        -- Combat suspends the shared queue. Ask for one layout on resume.
        -- CompetitiveUI cancels this request if the player leaves the Hall.
        if ns.Settings and ns.UIRefresh and ns.RuntimeSafety and not ns.Settings.Get("reduceMotion") then
            local ok,fighting=ns.RuntimeSafety.ReadFive(InCombatLockdown)
            if ok and fighting==true then ns.UIRefresh.Request("Competitive layout") end
        end
        return false
    end
    local function tick(_,dt)
        if not canPlay() then return false end
        clock=clock+dt
        local t=clock
        local pulse=0
        if flash then
            local f=min(1,(t-flash)/1.7)
            pulse=sin(f*pi)
            local size=radius*(1.15+1.24*f)
            wave:SetSize(size,size);wave:SetAlpha(pulse*.67)
            if f>=1 then flash,flashID=nil,nil;wave:SetAlpha(0) end
        end
        aura:SetAlpha(.29+.065*sin(t*1.48)+pulse*.48)
        spot:SetAlpha(.38+.08*sin(t*1.8)+pulse*.29)
        if partial then edge:SetAlpha(.63+.21*sin(t*2.3)) end
        if route then
            local f=t/1.26*slot
            local n=floor(f)+1
            local link=links[n]
            if n>slot then route=nil;trail:SetAlpha(0)
            elseif link:IsShown() then
                local p=f-floor(f)
                move(trail,link,p*link:GetWidth(),1)
                trail:SetAlpha(sin(pi*p)*.95)
            else trail:SetAlpha(0) end
        end
        atmosphere(t)
        return true
    end
    hall:HookScript("OnHide",stop)
    return function(d,p,current,w,g,hasScene)
        if not hall:IsVisible() then stop();return end
        local promoted=Promotion(d,p)
        if not canPlay() or not M.Watch then stop();return end
        if slot~=current or season~=d.current then stop() end
        local layout=not active or width~=w or height~=g.topH or radius~=g.emblemSize*.5
            or cx~=g.cx or cy~=g.heroY+g.emblemSize*.46 or painted~=hasScene
        if not active then
            if not aura then build() end
            active,slot,season,clock,route=true,current,d.current,0,current>0
        end
        if layout then
            width,height,cx,cy,radius=w,g.topH,g.cx,g.heroY+g.emblemSize*.46,g.emblemSize*.5
            painted=hasScene
            configure()
        end
        if promoted and slot>0 then
            flash,flashID=clock,d.rankReveal.id
        elseif flash and (not d.rankReveal or d.rankReveal.id~=flashID or not p or d.rankReveal.rating~=p.rating
            or not d.matches[1] or d.matches[1].milestoneID~=flashID) then
            flash,flashID=nil,nil
            wave:SetAlpha(0)
        end
        partial=nil;edge:SetAlpha(0)
        if current==0 then
            for _,s in ipairs(sockets) do
                if s.fill:IsShown() and s.fill:GetHeight()<s.base:GetHeight()-.1 then
                    partial=true;edge:ClearAllPoints();edge:SetPoint("CENTER",s.fill,"TOP")
                    edge:SetSize(s.fill:GetWidth()*.83,9);edge:SetVertexColor(1,.81,.39)
                    break
                end
            end
        end
        if (layout or promoted) and not tick(key,0) then return end
        M.Watch(key,1/60,tick,"The Hall",stop,true)
    end
end

function H.Create(hall,emblem,hero,rating,bar,formatNumber)
    local play,stop=L.Pass(hall)
    local roll,finish=L.Pass(hero)
    local ring=L.Light(emblem,"Orbit","BACKGROUND")
    local halo=L.Light(emblem,"Bloom","BACKGROUND")
    local glint=L.Light(emblem,"Glint")
    local tip=L.Light(hero,"Glint")
    local sparks={}
    local lastTime,lastId,open,final,width,amount,distance
    local function clear()
        ring:SetAlpha(0);halo:SetAlpha(0);glint:SetAlpha(0)
    end
    local function intro(t)
        local size=min(emblem:GetWidth(),emblem:GetHeight())
        local a=math.sin(t*math.pi)
        local span=size*(.81+.42*t)
        anchor(ring,emblem,0,size*.06,span,span)
        ring:SetRotation(t*.52);ring:SetAlpha(.56*a)
        anchor(halo,emblem,0,0,size*1.6,size*1.4)
        halo:SetAlpha(.27*a)
        anchor(glint,emblem,size*(t-.5)*.8,size*(.3-t*.18),size*.29,size*.21)
        glint:SetAlpha(.78*a*a)
    end
    local function done()
        tip:SetAlpha(0)
        for _,s in ipairs(sparks) do s:SetAlpha(0) end
        if final then rating:SetText(formatNumber(final));bar:SetWidth(width) end
        final=nil
    end
    local function paint(t)
        local p=min(1,t/.72)
        local value=floor(amount*p+.5)
        rating:SetText(formatNumber(final-amount+value))
        bar:SetWidth(max(1,width*(1-(1-p)*distance)))
        tip:SetAlpha(math.sin(t*math.pi))
        if t>=.68 then
            local f=(t-.68)/.32
            for i,s in ipairs(sparks) do
                s:ClearAllPoints()
                s:SetPoint("CENTER",bar,"RIGHT",(i-5)*6*f,-(9+i*11%21)*f)
                s:SetAlpha(math.sin(f*math.pi)*.91)
            end
        end
    end
    tip:SetSize(28,18);tip:SetPoint("CENTER",bar,"RIGHT")
    hall:HookScript("OnHide",function() open=false;stop();finish() end)
    emblem:HookScript("OnEnter",function()play(.7,intro,clear)end)
    return function(d,p,r,fraction,plateWidth,progress)
        -- Layout always supplies authoritative values, including on a
        -- mid-animation resize. Never restore an old width over new data.
        final=nil;finish()
        if not open then open=true;play(1.05,intro,clear) end
        if not r or not started or type(r.time)~="number" or r.time<=started
            or not d.asOf or r.time>d.asOf or d.asOf-r.time>300
            or lastTime and (r.time<lastTime or r.id==lastId) then return end
        lastId,lastTime=r.id,r.time
        if r.delta<=0 or r.rankChanged or not progress or fraction<=0 or not L.IsAllowed() then return end
        local previous=ns.SeasonRules.RankProgress(r.before,p.rank)
        if not previous or previous.nextRating~=progress.nextRating then return end
        for i=#sparks+1,9 do
            sparks[i]=L.Light(hero,"Glint")
            sparks[i]:SetSize(7+i%3,6+i%3)
        end
        final,width,amount=r.after,max(1,plateWidth*fraction),r.delta
        distance=1-previous.fraction/fraction
        paint(0)
        roll(1.36,paint,done)
    end
end

-- A single dismissible detail card in the Hall. Resolve the matching
-- encounter only when the player opens it, never on a layout pass.
function H.Quick(hall,place,action,panel,text,number,duration,outcome)
    local S,C=ns.Style,ns.Style.color
    local chip,card,latest,data,render
    local function hide()
        if card then card:Hide() end
    end
    local function create()
        card=panel(hall,"shellCopper",12)
        card:SetFrameLevel(hall:GetFrameLevel()+16)
        card:EnableMouse(true)
        card:SetSize(298,160)
        card:SetPoint("TOPRIGHT",chip,"BOTTOMRIGHT",0,-5)
        card:Hide()
        local close=ns.Header.CreateCloseButton(card)
        close:SetPoint("TOPRIGHT",card,"TOPRIGHT",-7,-7)
        close:SetScript("OnClick",hide)
        local heading=text(card,17,C.pale,"LEFT")
        local summary=text(card,14,C.text,"LEFT")
        local change=text(card,15,C.gold,"LEFT")
        local recent=text(card,13,C.muted,"LEFT")
        place(heading,card,15,10,235,24)
        place(summary,card,15,37,268,20)
        place(change,card,15,60,268,22)
        place(recent,card,15,85,268,20)
        local link=action(card,"View History",function()
            local item=latest
            hide()
            if item then ns.CompetitiveUI.OpenRecordedDuel(item.id,item.peer,false,true) end
        end)
        place(link,card,14,115,270,31)
        local animate=L.Pass(card)
        local function settle()card:SetAlpha(1)end
        local function show(t)card:SetAlpha(.55+.45*min(1,t*1.35))end
        function render()
            local r=latest
            local name=r.identity and r.identity.name or ns.Localization.Text("Unknown")
            heading:SetText(name)
            local label,color=outcome(r.outcome)
            summary:SetText(label.."   ·   "..duration(r.duration))
            summary:SetTextColor(unpack(color))
            change:SetText(ns.Localization.Text("Rating").."   "..number(r.before).."  →  "..number(r.after))
            local series=ns.HistoryRecap.EncounterIndex(data.matches)[r.id]
            local results={}
            if series then
                for i=min(3,#series.members),1,-1 do
                    local title=outcome(series.members[i].outcome)
                    results[#results+1]=title
                end
            end
            recent:SetText(series and table.concat(results,"   ·   ") or ns.Localization.Text("Ranked"))
            for _,labelRegion in ipairs({heading,summary,change,recent}) do
                S.ConstrainText(labelRegion,labelRegion:GetWidth(),labelRegion:GetHeight(),10)
            end
            if not card:IsShown() then
                card:Show()
                animate(.22,show,settle)
            end
        end
    end
    chip=action(hall,"Rating change",function()
        if card and card:IsShown() then hide();return end
        if not latest then return end
        if not card then create() end
        render()
    end)
    chip:Hide()
    hall:HookScript("OnHide",function()hide();latest,data=nil,nil;chip:Hide()end)
    return function(d,r,w,h,g)
        if not r or not latest or latest.id~=r.id then hide() end
        latest=r or nil;data=r and d or nil
        chip:SetShown(latest~=nil)
        if not latest then return end
        local cw=min(g.rightW,160)
        local y=h*.075+min(30,h*.065)+6
        local ch=min(28,g.statsY-y-5)
        if ch<18 then chip:Hide();hide();return end
        place(chip,hall,w-cw,y,cw,ch)
        chip.label:SetText(ns.Localization.Format("%+d Rating",r.delta).."  ...")
        chip.label:SetTextColor(unpack(r.delta>0 and gainColor or r.delta<0 and lossColor or C.pale))
        S.ConstrainText(chip.label,cw-16,ch-3,9)
        if card and card:IsShown() then render() end
    end
end
