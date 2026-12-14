local _,ns=...
-- Options-only presentation. Never uses the notification queue, live duel
-- timers, player coordinates, gameplay frames or persistence.
local P={};ns.OptionsPreview=P
local S,W,M,C=ns.Settings,ns.Widgets,ns.Motion,ns.Style.color
local Style=ns.Style
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local function BindText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) else region:SetText(source) end
    return region
end
local function ChoiceLabels(choices)
    return W.LocalizedChoices and W.LocalizedChoices(choices) or choices
end
local MEDIA="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local function Tex(parent,file,w,h,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    t:SetTexture(MEDIA..file);t:SetSize(w,h);t:SetPoint("CENTER")
    return t
end
local function Text(parent,value,size,color,w,h,x,y)
    local t=Style.Text(parent,Tr(value),size,color)
    t:SetSize(w,h);t:SetPoint("CENTER",parent,"CENTER",x,y);t:SetJustifyH("CENTER")
    return t
end
local function Scene(parent,w,h)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(w,h);f:EnableMouse(false);return f
end
local function Boundary(parent)
    local f=Scene(parent,330,190)
    local compass=Scene(f,124,124);compass:SetPoint("CENTER",f,"CENTER",-70,0)
    local dial=Tex(compass,"BoundaryDial.tga",124,124)
    local gauge=Tex(compass,"BoundaryGaugeBase.tga",124,124)
    local segments={}
    for i=1,24 do
        local t=Tex(compass,"BoundaryGaugeSegment.tga",124,124)
        t:SetRotation(-(i-.5)*math.pi*2/24);segments[i]=t
    end
    local halo=Tex(compass,"BoundaryHalo.tga",124,124,"OVERLAY")
    local needle=Tex(compass,"BoundaryCompassNeedle.tga",72,72,"OVERLAY")
    needle:ClearAllPoints();needle:SetPoint("CENTER",compass,"CENTER",0,6)
    local spec=Tex(compass,"BoundaryCompassSpec.tga",72,72,"OVERLAY");spec:SetAllPoints(needle)
    local label=Text(compass,"",13,C.pale,116,22,0,-33)
    local caption=Text(f,"",12,C.pale,310,24,0,-78)
    local map=Scene(f,130,130);map:SetPoint("CENTER",f,"CENTER",87,0)
    local ground=Tex(map,"BoundaryDial.tga",130,130,"BACKGROUND");ground:SetAlpha(.35)
    local dots={}
    for i=1,64 do
        local t=map:CreateTexture(nil,"ARTWORK");t:SetColorTexture(1,1,1,1);dots[i]=t
    end
    local marker=Tex(map,"BoundaryNeedle.tga",13,13,"OVERLAY")
    local glow=Tex(f,"BoundaryVignette.tga",330,190,"BACKGROUND")
    f.InspectRegions={compass=compass,ring=map,edge=glow}
    function f.Paint(state,p)
        local stage=state=="return" and "inside" or state
        local d=state=="outside" and 88 or state=="near" and 61 or state=="return" and 67 or 26
        local c=ns.DuelBoundaryUI.StateColor(stage)
        local s={stage=stage,distance=d,radius=80,outside=stage=="outside",returned=state=="return",angle=.6}
        local visible,alpha=ns.DuelBoundary.Visible(S.Get("boundaryVisibility"),s)
        compass:SetShown(S.Get("boundaryShowCompass")==true and visible==true)
        compass:SetScale(S.Get("boundaryScale") or 1);compass:SetAlpha((S.Get("boundaryOpacity") or 1)*(alpha or 1))
        needle:SetRotation(.6);spec:SetRotation(.6);needle:SetVertexColor(unpack(c));halo:SetVertexColor(unpack(c))
        for i,t in ipairs(segments) do t:SetShown(i<=math.min(24,math.ceil(d/80*24)));t:SetVertexColor(unpack(c)) end
        local distance=ns.DuelBoundary.DistanceText(s,S.Get("boundaryDistanceUnit"),S.Get("boundaryDistanceMode"),true,Fmt,Tr)
        label:SetText(distance or "")
        caption:SetText(Tr(state=="return" and "BACK IN BOUNDS" or stage=="outside" and "RETURN NOW" or stage=="near" and "APPROACHING EDGE" or "INSIDE BOUNDARY"))
        caption:SetTextColor(unpack(c))
        map:SetShown(S.Get("boundaryMinimap")==true)
        local rr=42;local cx=-rr*d/80*.8;local size=2.5*(S.Get("boundaryRingThickness") or 1)
        for i,t in ipairs(dots) do
            local a=i*math.pi*2/#dots;local x,y=cx+rr*math.cos(a),rr*math.sin(a)
            t:SetShown(x*x+y*y<60*60);t:SetSize(size,size);t:ClearAllPoints();t:SetPoint("CENTER",map,"CENTER",x,y)
            t:SetColorTexture(c[1],c[2],c[3],S.Get("boundaryRingOpacity") or .8)
        end
        marker:ClearAllPoints();marker:SetPoint("CENTER",map,"CENTER",cx,0)
        glow:SetShown(S.Get("boundaryVignette")==true and stage~="inside");glow:SetVertexColor(c[1],c[2],c[3],(S.Get("boundaryWarningIntensity") or .65)*.6)
        f:SetAlpha(p or 1)
    end
    return f
end
local choices={{key="countdown",label="Countdown"},{key="showdown",label="Showdown"},{key="result",label="Duel Result"},{key="ranked",label="Ranked Confrontation"},{key="notification",label="Notifications"},{key="boundary",label="Boundary Assistant"},{key="flow",label="Full Duel Flow"}}
local states={
    showdown={{key="showdown",label="Showdown series"},{key="ranked",label="Ranked duel"},
        {key="placement",label="Placement match"},{key="rivalry",label="Rivalry"},{key="rematch",label="Rematch"}},
    result={{key="won",label="Victory"},{key="lost",label="Defeat"}},
    notification={{key="update",label="Update"},{key="promotion",label="Rank promotion"},
        {key="placement",label="First rank earned"},{key="record",label="Personal record"},
        {key="achievement",label="Achievement"},{key="legendary",label="Legendary achievement"},
        {key="advancement",label="Tournament advancement"},{key="warning",label="Warning"}},
    boundary={{key="inside",label="Safe"},{key="near",label="Approaching"},{key="outside",label="Outside"},{key="return",label="Returning"}}
}
local flowModes={{key="unranked",label="Unranked"},{key="ranked",label="Ranked"},{key="showdown",label="Showdown"}}
-- The plan contains only sample presentation stages, not duel evidence.
function P.FlowStages(mode,outcome,get)
    local stages={}
    local function Add(key,seconds,label,cue,arg,number,style)
        stages[#stages+1]={key=key,seconds=seconds,label=label,cue=cue,arg=arg,number=number,style=style}
    end
    if mode~="unranked" and mode~="ranked" and mode~="showdown" then return stages end
    if outcome~="won" and outcome~="lost" then return stages end
    local context=mode=="unranked" and "countdown" or mode
    local style=get(S.CountdownKey(context,"duelCountdownStyle")) or (context=="showdown" and "showdown" or "impact")
    if get(S.CountdownKey(context,"duelCountdownVisual"))==true then
        for n=3,1,-1 do
            Add(mode=="ranked" and "ranked" or "countdown",1,"Countdown · "..n,"countdown",n,tostring(n),style)
        end
        Add("countdown",.94,"FIGHT!","fight",nil,"FIGHT!",style)
    end
    if get("duelResultVisual")==true then
        if #stages>0 then Add("interval",1.5,"Sample duel · abbreviated") end
        Add("result",5.85,outcome=="won" and "Victory" or "Defeat",outcome=="won" and "victory" or "defeat")
    end
    if get("notificationEnabled")==true then Add("notification",4,"Example achievement","notification","achievement") end
    return stages
end

-- One bounded stage timer with identity checks, driven by the existing
-- Studio's animation key. The detached adapter permits real offline tests.
function P.NewFlow(adapter)
    local F={}
    local token,timer,stages,index,started
    local function CancelTimer()
        local old=timer;timer=nil
        if old then old:Cancel() end
    end
    function F.Stop()
        token=nil;CancelTimer();adapter.stopMotion()
        stages,index,started=nil,nil,nil
    end
    function F.Active()return token~=nil end
    local function Advance(owned)
        if token~=owned then return end
        if not adapter.safe() then F.Stop();adapter.done(false);return end
        index=index+1
        local stage=stages[index]
        if not stage then F.Stop();adapter.done(true);return end
        adapter.stopMotion();started=adapter.now()
        adapter.paint(stage,0,index)
        if stage.cue then adapter.cue(stage.cue,stage.arg) end
        if token~=owned then return end
        -- Timers own stage transitions even under Reduce Motion.
        local armed
        armed=adapter.timer(stage.seconds,function()
            if token~=owned or timer~=armed then return end
            timer=nil;Advance(owned)
        end)
        if not armed then F.Stop();adapter.done(false);return end
        timer=armed
        if not adapter.reduced() and stage.key~="interval" then
            local at=index
            adapter.animate(stage.seconds,function(v)
                if token~=owned or index~=at then return end
                if not adapter.safe() then F.Stop();adapter.done(false);return end
                local p=v>=1 and 1 or math.max(0,math.min(1,(adapter.now()-started)/stage.seconds))
                adapter.paint(stage,p,at)
            end)
        end
    end
    function F.Start(plan)
        F.Stop()
        if #plan==0 or not adapter.safe() then return false end
        token={};stages=plan;index=0
        Advance(token)
        return F.Active()
    end
    return F
end

-- Workbench bounds are independent of effect state and frame construction.
-- The Studio art has a 4:3 image in a square backing texture.
-- The wide Landing art remains useful in compact layouts.
-- Crop to fill the viewport with uniform scale on both axes.
function P.StageArtCrop(w,h,wide)
    local availableW,availableH=math.max(1,w-4),math.max(1,h-4)
    local aspect=availableW/availableH
    if wide==nil then wide=aspect>=1.53 end
    local source=wide and 1266/725 or 4/3
    local contentV=wide and 1 or .75
    local u,v=0,0
    if aspect<source then u=(1-aspect/source)/2
    else v=(1-source/aspect)/2 end
    return u,1-u,v*contentV,(1-v)*contentV,wide
end

function P.WorkbenchLayout(w,h,scale)
    scale=math.max(1,scale or 1)
    if w<820 or h<410 then return nil end
    local rail=math.min(208,math.max(162,math.floor(w*.17)))
    local inspector=math.min(385,math.max(284,math.floor(w*.29)))
    local stage=w-12-rail-10-10-inspector-24
    if stage<math.ceil(285*math.min(scale,1.35)) then return nil end
    local top,bottom=72,12
    local buttonH=math.min(48,math.floor((h-top-bottom-78)/7))
    if buttonH<34 then return nil end
    return {rail=rail,inspector=inspector,stage=stage,
        left=12,stageX=12+rail+10,inspectorX=w-24-inspector,
        top=top,bottom=bottom,buttonH=buttonH}
end

-- One return ticket for an explicit Studio world preview. Never reopen on
-- a stale completion, after manual reopening, or during an unsafe transition.
function P.NewWorldReturn(deps)
    local active
    local R={}
    function R.Cancel(owner)
        if not active or (owner and active.owner~=owner) then return false end
        active=nil;deps.watch(false)
        return true
    end
    function R.Begin(owner)
        R.Cancel()
        active={owner=owner}
        deps.watch(true)
    end
    function R.Complete(owner)
        local ticket=active
        if not ticket or ticket.owner~=owner or ticket.queued then return false end
        ticket.queued=true
        if not deps.defer(function()
            if active~=ticket then return end
            R.Cancel()
            if deps.safe() then deps.reopen() end
        end) then R.Cancel();return false end
        return true
    end
    return R
end

-- C20: Studio-only targets point to real settings, never to invented
-- properties or to live gameplay frames. Quick select also works when an
-- effect is disabled; only visible renderer regions receive mouse hotspots.
function P.InspectTargets(kind,state,context,settings)
    local targets={}
    local function Add(id,label,icon,keys,region,edge,action)
        targets[#targets+1]={id=id,label=label,icon=icon,keys=keys,region=region,edge=edge,action=action}
    end
    if kind=="result" then
        local prefix=state=="lost" and "duelDefeat" or "duelVictory"
        Add("result","Duel Result",3,{"duelResultVisual"},"result")
        Add("edge","Screen-edge glow",5,{"duelResultVignette"},"edge",true)
        Add("camera","Cinematic camera",0,{"duelFinaleCamera"})
        Add("sound","Sounds",6,{prefix.."SoundPack",prefix.."Sounds",prefix.."AudioChannel"})
    elseif kind=="countdown" or kind=="ranked" or kind=="showdown" then
        local function K(key)return settings.CountdownKey(context,key)end
        Add("number","Countdown font",8,{K("duelCountdownFont"),K("duelCountdownVisual")},"number")
        Add("style","Animation style",2,{K("duelCountdownStyle")})
        Add("colors","Colors",4,{},nil,nil,"colors")
        Add("sound","Countdown sounds",6,{K("duelCountdownSoundPack"),K("duelCountdownSounds"),K("duelCountdownAudioChannel")})
        Add("fight","FIGHT! sound",7,{K("duelFightSoundPack"),K("duelFightSounds"),K("duelFightAudioChannel")})
    elseif kind=="notification" then
        local category=({placement="promotion",legendary="achievement",advancement="tournament"})[state] or state or "update"
        Add("notice","Notifications",6,{"notificationEnabled"},"notice")
        Add("sound","Sounds",7,{settings.GetNotificationSoundKey(category) or settings.GetNotificationSoundKey("update"),"notificationSounds"})
    elseif kind=="boundary" then
        local color=state=="outside" and "boundaryOutsideColor" or state=="near" and "boundaryNearColor" or "boundarySafeColor"
        Add("compass","Compass",5,{"boundaryShowCompass","boundaryCompass","boundaryScale","boundaryOpacity","boundaryVisibility","boundaryDistanceUnit","boundaryDistanceMode","boundaryEnabled"},"compass")
        Add("ring","Minimap boundary ring",1,{"boundaryMinimap","boundaryRingOpacity","boundaryRingThickness"},"ring")
        Add("edge","Screen-edge warning",2,{"boundaryVignette","boundaryWarningIntensity","boundaryPalette",color},"edge",true)
        Add("sound","Sounds",6,{"boundarySoundPack","boundarySound"})
    end
    return targets
end
function P.FindInspectTarget(targets,key)
    if not key then return end
    for _,target in ipairs(targets)do
        for _,k in ipairs(target.keys)do if k==key then return target end end
    end
end

-- One pooled interaction layer per Studio. Anchors follow the actual scaled
-- embedded regions; no per-frame allocation or live renderer input changes.
function P.NewInspector(parent,viewport,deps)
    local I={}
    local targets,selected,hovered,rowKey={},nil,nil,nil
    local signature,activeScene,discover,interactive=nil,nil,false,false
    local regionMask
    local quick,hot={},{} 
    local bar=CreateFrame("Frame",nil,parent);bar:EnableMouse(false);bar:Hide()
    Style.Skin(bar,C.nav,{corner=8,edge=C.goldDim,shine=.12,shade=.15})
    local caption=BindText(Style.Text(bar,"Quick select",12,C.gold),"Quick select")
    caption:SetPoint("LEFT",bar,"LEFT",10,0);caption:SetJustifyH("LEFT");caption:SetWordWrap(false)
    local discoverButton=Style.StudioAction(parent,Tr("Discover Mode"),5,false)
    BindText(discoverButton.label,"Discover Mode");discoverButton:Hide()
    local barInfo=Style.Text(bar,"",11,C.muted)
    barInfo:SetJustifyH("RIGHT");barInfo:SetWordWrap(false)
    barInfo:SetPoint("RIGHT",bar,"RIGHT",-10,0)
    local strip=CreateFrame("Frame",nil,parent);strip:EnableMouse(false);strip:Hide()
    Style.Skin(strip,C.nav,{corner=7,edge=C.goldDim,shine=.1,shade=.1})
    local stripLabel=Style.Text(strip,"",13,C.pale)
    stripLabel:SetPoint("LEFT",strip,"LEFT",9,0);stripLabel:SetPoint("RIGHT",strip,"RIGHT",-31,0)
    stripLabel:SetJustifyH("LEFT");stripLabel:SetWordWrap(false)
    local clear=Style.StudioAction(strip,"×",nil,false)
    clear:SetSize(22,22);clear:SetPoint("RIGHT",strip,"RIGHT",-3,0)
    ns.Tooltips.Bind(clear,function()return {title=Tr("Clear selection"),detail=Tr("Remove the preview and setting highlights."),anchor="RIGHT"}end)
    local function Notify()
        if deps.changed then deps.changed(selected,hovered) end
    end
    local function Draw()
        for _,b in ipairs(quick)do
            local t=b.target
            if t then b.plate:SetStyle((t==selected or t==hovered) and "studioSelected" or "studioControl") end
        end
        for _,b in ipairs(hot)do
            local t=b.target
            local function Matches(other)
                return t and other and (t==other or t.region=="number" and (other.id=="style" or other.id=="colors"))
            end
            local chosen,over=Matches(selected),Matches(hovered)
            local lit=t~=nil and (discover or chosen or over)
            for _,line in ipairs(b.lines)do
                line:SetShown(lit==true);line:SetAlpha(chosen and 1 or over and .9 or .48)
            end
            b.marker:SetShown(lit==true)
        end
        discoverButton.plate:SetStyle(discover and "studioSelected" or "studioControl")
        local label=selected and Fmt("Selected element: %s",Tr(selected.label)) or Tr("Select an element")
        stripLabel:SetText(label)
        barInfo:SetText(selected and label or Tr("Hover over elements or use Discover Mode."))
        clear:SetShown(selected~=nil)
        Notify()
    end
    local function Choose(target)
        if not interactive or not target or not deps.safe() then return end
        hovered,rowKey=nil,nil
        if selected==target and not target.action then selected=nil;Draw();return end
        selected=target;Draw()
        if target.action=="colors" then deps.colors()
        elseif deps.reveal then deps.reveal(target) end
    end
    local function Hover(target)
        if not interactive then return end
        hovered=target;rowKey=nil;Draw()
    end
    local function Tip(button)
        local t=button.target
        if not t then return end
        return {title=Tr(t.label),detail=Tr("Click to find its settings."),anchor="TOP"}
    end
    for i=1,5 do
        local b=Style.StudioAction(bar,"",0,false);b:Hide()
        b:SetScript("OnClick",function(self)Choose(self.target)end)
        b:HookScript("OnEnter",function(self)Hover(self.target)end)
        b:HookScript("OnLeave",function(self)if hovered==self.target then Hover(nil)end end)
        ns.Tooltips.Bind(b,function()return Tip(b)end)
        quick[i]=b
    end
    for i=1,4 do
        local b=CreateFrame("Button",nil,viewport);b:SetFrameLevel(viewport:GetFrameLevel()+100)
        b:Hide();b.lines={}
        for k=1,4 do
            local line=b:CreateTexture(nil,"OVERLAY");line:SetColorTexture(1,.73,.27,1);line:Hide()
            if k<=2 then
                local point=k==1 and "TOP" or "BOTTOM"
                line:SetPoint(point.."LEFT",b,point.."LEFT");line:SetPoint(point.."RIGHT",b,point.."RIGHT");line:SetHeight(1)
            else
                local point=k==3 and "LEFT" or "RIGHT"
                line:SetPoint("TOP"..point,b,"TOP"..point);line:SetPoint("BOTTOM"..point,b,"BOTTOM"..point);line:SetWidth(1)
            end
            b.lines[k]=line
        end
        b.marker=Style.Text(b,"◆",13,C.gold);b.marker:SetPoint("TOPRIGHT",b,"TOPRIGHT",-2,-1);b.marker:Hide()
        b:SetScript("OnEnter",function(self)Hover(self.target)end)
        b:SetScript("OnLeave",function(self)if hovered==self.target then Hover(nil)end end)
        b:SetScript("OnClick",function(self)Choose(self.target)end)
        ns.Tooltips.Bind(b,function()return Tip(b)end)
        hot[i]=b
    end
    clear:SetScript("OnClick",function()selected,hovered,rowKey=nil,nil,nil;Draw()end)
    discoverButton:SetScript("OnClick",function()
        if interactive then discover=not discover;Draw()end
    end)
    ns.Tooltips.Bind(discoverButton,function()
        return {title=Tr("Discover Mode"),detail=Tr("Show every customizable element in this preview."),anchor="BOTTOM"}
    end)
    local function HideHot()
        for _,b in ipairs(hot)do b.target=nil;b:Hide()end
    end
    local function SyncTargets()
        local kind,state,context=deps.context()
        local key=kind..":"..tostring(state)..":"..tostring(context)
        if signature~=key then
            signature=key;targets=P.InspectTargets(kind,state,context,S)
            activeScene,regionMask=nil,nil
            selected,hovered,rowKey=nil,nil,nil
            for i,b in ipairs(quick)do
                local t=targets[i];b.target=t;b:SetShown(t~=nil)
                if t then
                    local x,y=t.icon%4,math.floor(t.icon/4)
                    b.studioGlyph:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
                end
            end
            return true
        end
        return false
    end
    function I.Refresh(scene)
        local changed=SyncTargets()
        local allowed=#targets>0 and deps.safe()
        local mask=0
        if allowed and scene and scene:IsVisible() and scene.InspectRegions then
            for i,t in ipairs(targets)do
                local region=t.region and scene.InspectRegions[t.region]
                if region and region:IsShown() then mask=mask+2^(i-1)end
            end
        end
        -- Animation frames do not rebuild or redraw the interaction layer.
        if not changed and interactive==allowed and activeScene==scene and regionMask==mask then return end
        activeScene,regionMask=scene,mask
        interactive=allowed
        if not allowed then hovered,rowKey=nil,nil end
        for _,b in ipairs(quick)do b:SetEnabled(interactive)end
        discoverButton:SetEnabled(interactive)
        HideHot()
        if mask>0 then
            local count=0
            local function Place(t,region,side)
                count=count+1;local b=hot[count];if not b then return end
                b.target=t;b:ClearAllPoints()
                if side then
                    b:SetPoint("TOP"..side,region,"TOP"..side,0,-3)
                    b:SetPoint("BOTTOM"..side,region,"BOTTOM"..side,0,3);b:SetWidth(14)
                else b:SetAllPoints(region) end
                b:Show()
            end
            for _,t in ipairs(targets)do
                local region=t.region and scene.InspectRegions[t.region]
                if region and region:IsShown() then
                    if t.edge then Place(t,region,"LEFT");Place(t,region,"RIGHT") else Place(t,region)end
                end
            end
        end
        Draw()
    end
    function I.RowHover(key,on)
        if not interactive then return end
        if on then
            local t=P.FindInspectTarget(targets,key)
            if t then rowKey=key;hovered=t;Draw()end
        elseif rowKey==key then rowKey=nil;hovered=nil;Draw()end
    end
    function I.RefreshRows()Notify()end
    function I.Hide()
        interactive=false;hovered,rowKey=nil,nil;activeScene,regionMask=nil,nil
        HideHot();bar:Hide();strip:Hide();discoverButton:Hide()
        if deps.changed then deps.changed(nil,nil) end
    end
    function I.Layout(w,bottom,wide,inspectorX,inspectorW,top,compactY)
        local kind=deps.context()
        local show=kind~="flow"
        local editing=deps.editing()
        if not show or editing then bar:Hide();strip:Hide();discoverButton:Hide();return 0 end
        SyncTargets()
        local count=#targets
        if not wide and (w<270 or parent:GetHeight()-compactY<96) then
            bar:Hide();strip:Hide();discoverButton:Hide();return 0
        end
        local reserve=wide and 43 or 36
        bar:ClearAllPoints();bar:SetSize(math.max(1,w-24),reserve-4)
        if wide then bar:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",12,bottom)
        else bar:SetPoint("TOPLEFT",parent,"TOPLEFT",12,-compactY)end
        bar:Show()
        local available=w-44
        local labelW=available>=370 and 92 or 0
        caption:SetShown(labelW>0);caption:SetWidth(math.max(1,labelW-4))
        local start=labelW+8
        if wide then
            discoverButton:SetParent(parent);discoverButton:ClearAllPoints()
            discoverButton:SetSize(126,30);discoverButton:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-118,-11)
        else
            discoverButton:SetParent(bar);discoverButton:ClearAllPoints()
            local dw=available>=370 and 106 or 75
            discoverButton:SetSize(dw,reserve-10);discoverButton:SetPoint("LEFT",bar,"LEFT",start,0)
            start=start+dw+6
        end
        discoverButton:Show()
        local bw=math.max(18,math.min(64,math.floor((available-start-(math.max(1,count)-1)*6)/math.max(1,count))))
        for i,b in ipairs(quick)do
            b:ClearAllPoints();b:SetSize(bw,reserve-10);b:SetPoint("LEFT",bar,"LEFT",start+(i-1)*(bw+6),0)
        end
        local used=start+count*(bw+6)
        barInfo:ClearAllPoints();barInfo:SetPoint("LEFT",bar,"LEFT",used+8,0)
        barInfo:SetPoint("RIGHT",bar,"RIGHT",-10,0)
        barInfo:SetShown(available-used>=200)
        if wide then
            strip:ClearAllPoints();strip:SetPoint("TOPLEFT",parent,"TOPLEFT",inspectorX,-top)
            strip:SetSize(inspectorW,27);strip:Show()
        else strip:Hide()end
        Draw()
        return reserve
    end
    return I
end

function P.Create(parent,onClose)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    Style.Fill(f,{.022,.023,.024,1})
    Style.Plate(f,"studioShell",{corner=14,center=false})
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",f,"TOPLEFT",4,-4);header:SetPoint("TOPRIGHT",f,"TOPRIGHT",-4,-4);header:SetHeight(58)
    Style.LitBand(header,{.060,.024,.016,1},{brightness=.14,light={.62,.26,.09,1},edge=C.goldDim})
    local drape=header:CreateTexture(nil,"ARTWORK",nil,0);drape:SetTexture(MEDIA.."StudioFabric.png")
    drape:SetPoint("TOPRIGHT",header,"TOPRIGHT",-1,0);drape:SetSize(212,58)
    local crest=Style.StudioGlyph(header,0,39)
    crest:SetPoint("LEFT",header,"LEFT",8,0)
    local heading=BindText(Style.Text(header,"Customization Studio",22,C.pale),"Customization Studio");heading:SetPoint("TOPLEFT",header,"TOPLEFT",50,-5);heading:SetPoint("TOPRIGHT",header,"TOPRIGHT",-40,-5);heading:SetHeight(25);heading:SetWordWrap(false)
    local subtitle=BindText(Style.Text(header,"Customize visuals and sounds together.",12,C.text),"Customize visuals and sounds together.")
    subtitle:SetPoint("TOPLEFT",header,"TOPLEFT",53,-33);subtitle:SetPoint("TOPRIGHT",header,"TOPRIGHT",-40,-33);subtitle:SetHeight(18);subtitle:SetWordWrap(false)
    local close=Style.StudioAction(f,Tr("×"),nil,false)
    close:SetSize(26,26);close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-9)
    close:SetFrameLevel(header:GetFrameLevel()+3)
    close:SetScript("OnClick",onClose)
    -- Navigation owns leaving the full Studio page; do not overlap Back.
    close:Hide()
    local kind,state="result","won"
    local scenes={}
    local animationKey={}
    local playing=false
    local stepTimer,worldOwned
    local currentScene,inspect
    local colorEditor,colorButton,appliedColors,previewColors,previewScope
    local syncSounds=true
    local lastCue
    local editor=CreateFrame("ScrollFrame",nil,f)
    editor:EnableMouseWheel(true)
    local editorBody=CreateFrame("Frame",nil,editor);editorBody:SetSize(400,1)
    editor:SetScrollChild(editorBody)
    local bar=W.ScrollBar(editor,function()return editor:GetHeight(),editorBody:GetHeight(),editor:GetVerticalScroll()end,function(v)editor:SetVerticalScroll(v)end,{command=true})
    local function ClampEditor()
        local limit=math.max(0,editorBody:GetHeight()-editor:GetHeight())
        editor:SetVerticalScroll(math.max(0,math.min(limit,editor:GetVerticalScroll())));bar:Refresh()
    end
    editor:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    editor:SetScript("OnMouseWheel",function(_,delta)editor:SetVerticalScroll(editor:GetVerticalScroll()-delta*48);ClampEditor();W.CloseChoices()end)
    f.editorBody,f.editorScroll,f.editorBar=editorBody,editor,bar
    function f.GetEffect()return kind,state end
    function f.RefreshEditor(reset)
        local editorKind=kind=="showdown" and ns.DuelCountdown.CinematicContext and ns.DuelCountdown.CinematicContext(state) or kind
        if f.OnEditorLayout then f.OnEditorLayout(editorKind,state,editorBody:GetWidth()) end
        if editor.UpdateScrollChildRect then editor:UpdateScrollChildRect()end
        if reset then editor:SetVerticalScroll(0)end
        ClampEditor()
        if inspect then inspect.RefreshRows() end
    end
    local viewport=CreateFrame("Frame",nil,f);viewport:EnableMouse(false)
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    Style.Skin(viewport,{.012,.011,.010,1},{corner=8,edge=C.goldDim,shine=0,shade=0})
    -- The stage is decorative only. Every effect still uses its real renderer.
    local stageArt=viewport:CreateTexture(nil,"BACKGROUND",nil,2)
    local studioArena=MEDIA.."StudioArena.png"
    local wideArena="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Landing\\LandingArena.png"
    stageArt:SetPoint("TOPLEFT",viewport,"TOPLEFT",2,-2)
    stageArt:SetPoint("BOTTOMRIGHT",viewport,"BOTTOMRIGHT",-2,2)
    stageArt:SetVertexColor(.38,.38,.38,1)
    local stageWide,studioUnavailable
    local function FitStageArt()
        local w,h=viewport:GetWidth(),viewport:GetHeight()
        if w<=4 or h<=4 then return end
        local u0,u1,v0,v1,wide=P.StageArtCrop(w,h,studioUnavailable and true or nil)
        if stageWide~=wide then
            local ok=stageArt:SetTexture(wide and wideArena or studioArena)
            if ok==false and not wide then
                studioUnavailable=true
                stageArt:SetTexture(wideArena)
                u0,u1,v0,v1,wide=P.StageArtCrop(w,h,true)
            end
            stageWide=wide
        end
        stageArt:SetTexCoord(u0,u1,v0,v1)
    end
    viewport:HookScript("OnSizeChanged",FitStageArt)
    local previewEdge=viewport:CreateTexture(nil,"ARTWORK",nil,-7)
    previewEdge:SetAllPoints(viewport);previewEdge:SetTexture(MEDIA.."DuelResultVignette.tga");previewEdge:Hide()
    local hint=Style.Text(f,Tr("Sample only · no duel activity"),11,C.muted)
    hint:SetPoint("BOTTOM",f,"BOTTOM",0,9);hint:SetJustifyH("CENTER")
    local picker,variant,play,world
    local winButton,loseButton
    local rail=Style.CategoryRail(f)
    local railLabel=BindText(Style.Text(rail,"Effect",13,C.gold),"Effect")
    railLabel:SetPoint("TOPLEFT",rail,"TOPLEFT",12,-12)
    railLabel:SetPoint("TOPRIGHT",rail,"TOPRIGHT",-12,-12)
    railLabel:SetHeight(22);railLabel:SetJustifyH("LEFT")
    local railButtons={}
    local previewLabel=BindText(Style.Text(f,"Preview",15,C.gold),"Preview")
    previewLabel:SetJustifyH("LEFT")
    local flow={mode="ranked"}
    local function Stop()
        if flow.runner then flow.runner.Stop() end
        if flow.unsubscribe and not (colorEditor and colorEditor:IsShown()) then flow.unsubscribe();flow.unsubscribe=nil end
        flow.stage,flow.progress,flow.index=nil,nil,nil
        if play then BindText(play.label,kind=="flow" and "Play full sequence" or "Play preview") end
        M.Stop(animationKey);playing=false;lastCue=nil
        if ns.CountdownAudio then ns.CountdownAudio.ResetCountdownSelection(true,false);ns.CountdownAudio.Stop("preview") end
        if stepTimer then stepTimer:Cancel();stepTimer=nil end
    end
    local function StopWorld()
        if worldOwned and ns.DuelBoundary.IsPreviewing() then ns.DuelBoundary.TogglePreview() end
        worldOwned=false
    end
    local function SafePreviewState()
        if type(InCombatLockdown)~="function" then return false end
        if ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive() then return false end
        local ok,locked=pcall(InCombatLockdown)
        if not ok or (issecretvalue and issecretvalue(locked)) or locked~=false then return false end
        local s=ns.DuelDetection.GetSnapshot()
        return s and s.state=="idle" and not s.active and not s.challenge
    end
    local function CanPlay()return f:IsVisible() and SafePreviewState() end
    local returnEvents=CreateFrame("Frame",nil,f)
    local returner=P.NewWorldReturn({
        watch=function(on)
            if on then
                for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","PLAYER_DEAD"})do
                    pcall(returnEvents.RegisterEvent,returnEvents,event)
                end
            else returnEvents:UnregisterAllEvents() end
        end,
        defer=function(fn)
            return C_Timer and type(C_Timer.After)=="function" and pcall(C_Timer.After,0,fn)
        end,
        safe=function()
            return ns.Window and not ns.Window.frame:IsShown() and f:IsShown() and SafePreviewState()
        end,
        reopen=function()ns.Window.Toggle() end,
    })
    returnEvents:SetScript("OnEvent",function()returner.Cancel()end)
    ns.Window.frame:HookScript("OnShow",function()returner.Cancel()end)
    function P.WorldPreviewFinished(owner)return returner.Complete(owner)end
    function P.WorldPreviewCancelled(owner)return returner.Cancel(owner)end
    local function Context()
        return kind=="flow" and (flow.mode=="unranked" and "countdown" or flow.mode) or kind=="showdown" and ns.DuelCountdown.CinematicContext(state) or kind
    end
    local function Enabled()
        if kind=="flow" then return #P.FlowStages(flow.mode,state,S.Get)>0
        elseif kind=="result" then return S.Get("duelResultVisual")
        elseif kind=="notification" then return S.Get("notificationEnabled")
        elseif kind=="boundary" then return S.Get("boundaryEnabled")
        else return S.GetCountdown(Context(),"duelCountdownVisual") end
    end
    local function ActiveScene(override)
        local key=override or (kind=="showdown" and "ranked" or kind)
        if not scenes[key] then
            local make=key=="countdown" and ns.DuelCountdown.CreateEmbeddedGlyph or key=="ranked" and ns.DuelCountdown.CreateEmbeddedRanked or key=="result" and ns.DuelResult.CreateEmbedded or key=="notification" and ns.Notifications.CreateEmbedded or Boundary
            scenes[key]=make(viewport)
        end
        for k,scene in pairs(scenes) do scene:SetShown(k==key) end
        local scene=scenes[key]
        local w,h=viewport:GetWidth(),viewport:GetHeight()
        if currentScene~=scene or scene.fitW~=w or scene.fitH~=h then
            scene.fitW,scene.fitH=w,h;currentScene=scene
            scene:SetScale(math.max(.01,math.min(1,(w-12)/scene:GetWidth(),(h-12)/scene:GetHeight())))
            scene:ClearAllPoints();scene:SetPoint("CENTER",viewport,"CENTER")
        end
        return scene
    end
    local function ColorConfig()
        return previewColors or appliedColors
    end
    local function ColorEligible()
        return kind=="countdown" or kind=="showdown" or kind=="ranked"
    end
    local function PaintIntro(mode,progress,show)
        previewEdge:Hide()
        if not show or S.Get("reduceMotion") or not S.Get("duelIntroLighting") or not ns.DuelCountdown.GetIntroTint then return end
        local color,alpha=ns.DuelCountdown.GetIntroTint(mode,ColorConfig())
        if not color or alpha<=0 then return end
        previewEdge:SetVertexColor(color[1],color[2],color[3],1)
        previewEdge:SetAlpha(alpha*math.max(0,math.min(1,progress or 1)))
        previewEdge:Show()
    end
    local function PaintFlow()
        local stage=flow.stage or P.FlowStages(flow.mode,state,S.Get)[1]
        if not flow.stage and previewScope=="fight" then
            for _,x in ipairs(P.FlowStages(flow.mode,state,S.Get))do if x.number=="FIGHT!" then stage=x;break end end
        end
        previewEdge:Hide()
        local progress=flow.stage and flow.progress or .38
        if not stage or stage.key=="interval" then
            for _,scene in pairs(scenes)do scene:Hide()end
            hint:SetText(Tr(stage and "Sample duel · abbreviated · no duel activity" or "Enable an effect to preview the sequence."))
        else
            local introduction=(stage.key=="ranked" or stage.key=="countdown") and stage.number~="FIGHT!"
                and ns.DuelCountdown.UsesCinematic(Context())
            local scene=ActiveScene(introduction and "ranked" or stage.key)
            local reduced=S.Get("reduceMotion")==true
            if introduction then
                scene.Paint(progress,stage.number,stage.style,ColorConfig(),flow.mode,Context())
                local q=flow.stage and math.min(1,progress/.82) or .28
                local u=q<.28 and q/.28 or (1-q)/.72
                PaintIntro(flow.mode,u*u*(3-2*u),(not flow.stage and previewScope=="intro") or stage.number=="3" and progress<.82)
            elseif stage.key=="countdown" then
                scene.Paint(stage.style,stage.number,reduced and .38 or progress,flow.mode=="showdown",ColorConfig(),Context())
                local q=flow.stage and math.min(1,progress/.82) or .28
                local u=q<.28 and q/.28 or (1-q)/.72
                PaintIntro("showdown",u*u*(3-2*u),flow.mode=="showdown" and stage.number=="3" and progress<.82)
            elseif stage.key=="result" then
                local elapsed=progress*stage.seconds
                local alpha=not flow.stage and 1 or reduced and 1 or math.min(1,elapsed/.68,math.max(0,(stage.seconds-elapsed)/.55))
                scene.Paint(state,alpha,flow.mode)
            else
                scene.Paint("achievement",not flow.stage and 1 or reduced and 1 or math.min(1,progress*stage.seconds/.32))
            end
            hint:SetText(Fmt("%s · Sample only",flow.stage and stage.cue=="countdown" and Fmt("Countdown · %d",stage.arg) or Tr(flow.stage and stage.label or "Ready to preview")))
        end
        local safe=CanPlay()
        play:SetEnabled(safe and (playing or (Enabled()==true and C_Timer and type(C_Timer.NewTimer)=="function")))
        if not safe then hint:SetText(Tr("Finish combat or your duel to preview.")) end
    end
    local function Paint(p)
        if not f:IsVisible() then return end
        if kind=="flow" then if inspect then inspect.Refresh(nil)end;PaintFlow();return end
        local scene
        previewEdge:Hide()
        if kind=="countdown" or kind=="showdown" or kind=="ranked" then
            local v=math.min(3.9,(p or 0)*3.9)
            local stage=math.floor(v)
            if not playing and previewScope=="fight" then stage=3 end
            local context=Context()
            if playing and syncSounds and lastCue~=stage then
                lastCue=stage
                if stage==3 then ns.CountdownAudio.PreviewCue("fight",nil,context)
                else ns.CountdownAudio.PreviewCue("countdown",3-stage,context) end
            end
            local style=S.GetCountdown(context,"duelCountdownStyle")
            local value=stage>=3 and "FIGHT!" or tostring(3-stage)
            if ns.DuelCountdown.UsesCinematic(context) and stage<3 then
                scene=ActiveScene("ranked")
                scene.Paint(playing and (v-stage) or .85,value,style,ColorConfig(),kind=="showdown" and state or "ranked",context)
            else
                scene=ActiveScene("countdown")
                scene.Paint(style,value,playing and (v-stage) or .38,context=="showdown",ColorConfig(),context)
            end
            if ns.DuelCountdown.UsesCinematic(context) then
                local q=math.min(1,(v-stage)/.82)
                local u=q<.28 and q/.28 or (1-q)/.72
                PaintIntro(context,playing and u*u*(3-2*u) or 1,
                    playing and stage==0 and q<1 or not playing and previewScope=="intro")
            end
        else scene=ActiveScene();scene.Paint(state,p or 1) end
        scene:SetShown(Enabled()==true)
        hint:SetText(Tr(Enabled() and "Sample only · no duel activity" or "Enable this effect to preview it."))
        play:SetEnabled(Enabled()==true and CanPlay())
        if inspect then inspect.Refresh(scene) end
    end
    local function GuardPreview()
        if flow.unsubscribe or not ns.DuelDetection.Subscribe then return end
        flow.unsubscribe=ns.DuelDetection.Subscribe(function(snapshot)
            if (playing or colorEditor and colorEditor:IsShown()) and (not snapshot or snapshot.state~="idle" or snapshot.active or snapshot.challenge) then
                Stop();if colorEditor then colorEditor.Cancel() end
                if flow.unsubscribe then flow.unsubscribe();flow.unsubscribe=nil end
                Paint()
            end
        end)
    end
    local function IsInGamePreview(k)
        return k=="countdown" or k=="showdown" or k=="ranked" or k=="result" or k=="notification"
    end
    function f.Refresh()
        if not f:IsVisible() then return end
        Stop();appliedColors=S.GetEffectColors and S.GetEffectColors(Context()) or nil
        -- Initial construction precedes saved locale resolution.
        picker:SetChoices(ChoiceLabels(choices),kind)
        if kind=="flow" then variant:SetChoices(ChoiceLabels(flowModes),flow.mode)
        elseif states[kind] then variant:SetChoices(ChoiceLabels(states[kind]),state) end
        local showWorld=IsInGamePreview(kind) or kind=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true
        BindText(world.label,IsInGamePreview(kind) and "Preview in-game" or "Position compass")
        if world:IsShown()~=showWorld then world:SetShown(showWorld);f.Layout() end
        Paint();f.RefreshEditor(false)
    end
    function f.Select(k,s)
        Stop();StopWorld();if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end
        if colorEditor and colorEditor:IsShown() and k~=kind then colorEditor.Cancel() end
        kind=k;state=k=="flow" and (s=="lost" and "lost" or "won") or s or (states[k] and states[k][1].key)
        appliedColors=S.GetEffectColors(Context())
        BindText(play.label,k=="flow" and "Play full sequence" or "Play preview")
        picker:SetChoices(ChoiceLabels(choices),kind)
        variant:SetShown(k=="flow" or states[k]~=nil and k~="result")
        BindText(variant.name,k=="flow" and "Mode" or "State")
        winButton:SetShown(k=="result" or k=="flow");loseButton:SetShown(k=="result" or k=="flow")
        winButton:SetAlpha(1);loseButton:SetAlpha(1)
        winButton.plate:SetStyle(state=="won" and "studioSelected" or "studioControl")
        loseButton.plate:SetStyle(state=="lost" and "studioSelected" or "studioControl")
        if k=="flow" then variant:SetChoices(ChoiceLabels(flowModes),flow.mode)
        elseif states[k] then variant:SetChoices(ChoiceLabels(states[k]),state) end
        world:SetShown(IsInGamePreview(k) or k=="boundary" and S.Get("boundaryCompass")==false and S.Get("boundaryShowCompass")==true)
        BindText(world.label,IsInGamePreview(k) and "Preview in-game" or "Position compass")
        if colorButton then colorButton:SetShown(ColorEligible())end
        f.Layout();Paint();f.RefreshEditor(true)
    end
    picker=W.ChoiceRow(f,"Effect","Choose an effect to inspect.",function(v)f.Select(v)end,nil,false)
    variant=W.ChoiceRow(f,"State","Choose a sample state.",function(v)
        if kind=="flow" then flow.mode=v;f.Select(kind,state) else f.Select(kind,v) end
    end,nil,false)
    for _,r in ipairs({picker,variant}) do
        if W.LocalizeRow then W.LocalizeRow(r) end
        r.optionsDense=true;Style.ResizeText(r.name,14);r:UseStudioChrome()
    end
    play=Style.CommandAction(f,"Play preview",{primary=true,slot=7})
    BindText(play.label,"Play preview")
    winButton=Style.StudioAction(f,"Victory",nil,false)
    BindText(winButton.label,"Victory")
    loseButton=Style.StudioAction(f,"Defeat",nil,false)
    BindText(loseButton.label,"Defeat")
    winButton:SetScript("OnClick",function()f.Select(kind=="flow" and "flow" or "result","won")end)
    loseButton:SetScript("OnClick",function()f.Select(kind=="flow" and "flow" or "result","lost")end)
    winButton.plate:SetStyle("studioSelected");loseButton:SetAlpha(1)
    local sync=Style.CommandAction(f,"Sync sounds",{checked=syncSounds})
    BindText(sync.label,"Sync sounds")
    sync:SetScript("OnClick",function()
        Stop();syncSounds=not syncSounds
        sync:SetActionChecked(syncSounds)
        if kind=="flow" then Paint() end
    end)
    flow.runner=P.NewFlow({
        safe=CanPlay,now=GetTime,reduced=function()return S.Get("reduceMotion")==true end,
        timer=function(seconds,fn)if C_Timer and C_Timer.NewTimer then return C_Timer.NewTimer(seconds,fn) end end,
        animate=function(seconds,fn)M.Value(animationKey,0,1,seconds,function(_,v)fn(v)end)end,
        stopMotion=function()M.Stop(animationKey)end,
        paint=function(stage,p,index)
            flow.stage,flow.progress,flow.index=stage,p,index;PaintFlow()
        end,
        cue=function(cue,arg)if syncSounds and ns.CountdownAudio then ns.CountdownAudio.PreviewCue(cue,arg,Context())end end,
        done=function()Stop();Paint()end,
    })
    play:SetScript("OnClick",function()
        if kind=="flow" and playing then Stop();Paint();return end
        if not CanPlay() or not Enabled() then return end
        if kind=="flow" then
            Stop();StopWorld()
            if not C_Timer or type(C_Timer.NewTimer)~="function" then return end
            playing=true;BindText(play.label,"Stop preview")
            GuardPreview()
            if not flow.runner.Start(P.FlowStages(flow.mode,state,S.Get)) then Stop();Paint() end
            return
        end
        Stop();playing=true
        if syncSounds and ns.CountdownAudio then
            if kind=="notification" then ns.CountdownAudio.PreviewCue("notification",state)
            elseif kind=="result" then ns.CountdownAudio.PreviewCue(state=="lost" and "defeat" or "victory")
            elseif kind=="boundary" and state=="outside" then ns.CountdownAudio.PreviewCue("boundary") end
        end
        local countdownSequence=kind=="countdown" or kind=="showdown" or kind=="ranked"
        local duration=countdownSequence and 3.9 or kind=="notification" and ns.Notifications.GetPreviewDuration(state) or .7
        if S.Get("reduceMotion") and countdownSequence and C_Timer and C_Timer.NewTimer then
            local step=0
            local function Next()
                if not CanPlay() then Stop();return end
                if step>3 then Stop();Paint();return end
                Paint((step+.2)/3.9);step=step+1
                stepTimer=C_Timer.NewTimer(1,Next)
            end
            Next();return
        end
        local started=GetTime()
        if duration>1 then Paint(0) end
        M.Value(animationKey,0,1,duration,function(_,v)
            if not CanPlay() then Stop();return end
            local p=v==1 and 1 or math.min(1,math.max(0,(GetTime()-started)/duration))
            Paint(S.Get("reduceMotion") and duration<1 and 1 or p)
            if v>=1 then playing=false;Paint() end
        end)
    end)
    world=Style.StudioAction(f,"Position compass",8,false)
    BindText(world.label,"Position compass")
    world:SetScript("OnClick",function()
        if IsInGamePreview(kind) then
            if not CanPlay() or not Enabled() then return end
            Stop();StopWorld()
            local ok,why
            if kind=="countdown" then
                ok,why=ns.DuelCountdown.Preview(syncSounds,true)
            elseif kind=="showdown" or kind=="ranked" then
                ok,why=ns.DuelCountdown.PreviewCinematic(kind=="ranked" and "ranked" or state,syncSounds)
            elseif kind=="notification" then
                ok,why=ns.Notifications.PreviewInGame(state,syncSounds)
            else
                ok,why=ns.DuelResult.Preview(state,syncSounds,true)
            end
            if ok then
                if ns.Window and ns.Window.frame:IsShown() and C_Timer and type(C_Timer.After)=="function" then
                    returner.Begin(kind=="result" and "result" or kind=="notification" and "notification" or "countdown")
                    ns.Window.Toggle()
                end
            elseif ns.Feedback then ns.Feedback.Toast(Tr(why or "Preview unavailable"),world) end
            return
        end
        if CanPlay() and ns.DuelBoundary then
            local ok,why=ns.DuelBoundary.TogglePreview()
            worldOwned=ok and ns.DuelBoundary.IsPreviewing() or false
            if not ok and ns.Feedback then ns.Feedback.Toast(why,world)end
        end
    end)
    colorButton=Style.CommandAction(f,"Effect colors",{})
    BindText(colorButton.label,"Effect colors")
    colorButton:SetScript("OnClick",function()
        if colorEditor and colorEditor:IsShown() then colorEditor.Cancel();return end
        if not ColorEligible() or not CanPlay() or not ns.EffectColorUI then return end
        Stop();StopWorld()
        if not colorEditor then
            colorEditor=ns.EffectColorUI.Create(f,function(config,scope)
                previewColors,previewScope=config,scope
                if not playing then Paint()end
            end,function()
                previewColors,previewScope=nil,nil;appliedColors=S.GetEffectColors(Context())
                Stop()
                if f:IsVisible() then f.Layout();Paint()end
            end,CanPlay)
        end
        if colorEditor.Open(Context()) then GuardPreview();f.Layout();Paint() end
    end)
    colorButton:SetShown(ColorEligible())
    function f.OpenColors()
        if not ColorEligible() then f.Select("countdown")end
        if not colorEditor or not colorEditor:IsShown() then colorButton:GetScript("OnClick")()end
    end
    inspect=P.NewInspector(f,viewport,{
        context=function()return kind,state,Context()end,
        safe=function()return not playing and not (colorEditor and colorEditor:IsShown()) and CanPlay()end,
        editing=function()return colorEditor and colorEditor:IsShown()end,
        colors=function()f.OpenColors()end,
        reveal=function(t)if f.OnInspectTarget then f.OnInspectTarget(t)end end,
        changed=function(a,b)if f.OnInspectChanged then f.OnInspectChanged(a,b)end end,
    })
    function f.InspectSetting(key,on)inspect.RowHover(key,on)end
    -- Existing Options category plates and selection feedback, with
    -- independent effect emblems. Navigation calls the same Select owner.
    local railGlyphs={countdown=8,showdown=2,result=3,ranked=0,notification=6,boundary=5,flow=7}
    for _,choice in ipairs(choices) do
        local key=choice.key
        local button=Style.CategoryButton(rail,Tr(choice.label),railGlyphs[key],{compact=true,glyph=Style.StudioGlyph})
        BindText(button.label,choice.label)
        button:SetScript("OnClick",function()f.Select(key)end)
        railButtons[key]=button
    end
    local function LayoutWorkbench(g,w,h,scale)
        rail:Show();picker:Hide();previewLabel:Show()
        local reserve=inspect.Layout(w,g.bottom,true,g.inspectorX,g.inspector,g.top)
        local bottom=g.bottom+reserve
        if reserve>0 then
            heading:SetPoint("TOPRIGHT",header,"TOPRIGHT",-250,-5)
            Style.ConstrainText(heading,w-310,27,14,false)
        end
        rail:ClearAllPoints()
        rail:SetPoint("TOPLEFT",f,"TOPLEFT",g.left,-g.top)
        rail:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",g.left,bottom)
        rail:SetWidth(g.rail)
        local bh,gap=math.max(28,math.min(g.buttonH,math.floor((h-g.top-bottom-44-30)/7))),5
        for i,choice in ipairs(choices) do
            local button=railButtons[choice.key]
            button:ClearAllPoints();button:SetPoint("TOPLEFT",rail,"TOPLEFT",7,-40-(i-1)*(bh+gap))
            button:SetPoint("TOPRIGHT",rail,"TOPRIGHT",-7,-40-(i-1)*(bh+gap))
            button:SetHeight(bh)
            button:SetSelected(kind==choice.key)
        end
        local x,y,sw=g.stageX,g.top,g.stage
        local colorsOpen=colorEditor and colorEditor:IsShown()
        -- Give the color inspector more working room only while it is open.
        -- Retain at least 330 pixels of live stage whenever that space exists.
        local colorExtra=colorsOpen and math.max(0,math.min(108,460-g.inspector,sw-330)) or 0
        sw=sw-colorExtra
        if kind=="flow" then sw=sw+g.inspector+10 end
        previewLabel:ClearAllPoints();previewLabel:SetPoint("TOPLEFT",f,"TOPLEFT",x+5,-y-5)
        previewLabel:SetSize(85,26)
        local rowH=34
        if variant:IsShown() then
            local vw=math.min(sw-100,math.max(185,math.floor(sw*.56)))
            variant:ClearAllPoints();variant:SetPoint("TOPRIGHT",f,"TOPLEFT",x+sw,-y)
            variant:SetWidth(vw);variant:LayoutForWidth(vw,true,true)
            rowH=math.max(rowH,variant:GetHeight()+3)
        end
        if kind=="result" or kind=="flow" then
            local bw=math.min(108,math.floor((sw-100)/2))
            local oy=kind=="flow" and y+rowH+2 or y+2
            winButton:ClearAllPoints();winButton:SetSize(bw,29)
            winButton:SetPoint("TOPRIGHT",f,"TOPLEFT",x+sw-bw-5,-oy)
            loseButton:ClearAllPoints();loseButton:SetSize(bw,29)
            loseButton:SetPoint("LEFT",winButton,"RIGHT",5,0)
            if kind=="flow" then rowH=rowH+34 end
        end
        y=y+rowH
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y)
        viewport:SetPoint("BOTTOMRIGHT",f,"BOTTOMLEFT",x+sw,bottom+62)
        FitStageArt()
        local actions={play,sync}
        if world:IsShown() then actions[#actions+1]=world end
        if ColorEligible() then actions[#actions+1]=colorButton;colorButton:Show() else colorButton:Hide() end
        local bw=math.min(164,math.floor((sw-(#actions-1)*7)/#actions))
        local left=x+(sw-#actions*bw-(#actions-1)*7)/2
        for i,b in ipairs(actions) do
            b:ClearAllPoints();b:SetSize(bw,32)
            b:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",left+(i-1)*(bw+7),bottom+22)
        end
        hint:ClearAllPoints();hint:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",x,bottom)
        hint:SetSize(sw,20)
        editor:ClearAllPoints();editor:SetPoint("TOPLEFT",f,"TOPLEFT",g.inspectorX,-g.top-(reserve>0 and 30 or 0))
        editor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-24,bottom)
        editorBody:SetWidth(g.inspector)
        editor:SetShown(kind~="flow" and not colorsOpen)
        if colorsOpen then
            colorEditor:ClearAllPoints()
            colorEditor:SetPoint("TOPLEFT",f,"TOPLEFT",g.inspectorX-colorExtra,-g.top)
            colorEditor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12,g.bottom)
            colorEditor.Layout()
        end
        f.RefreshEditor(false)
        if f:IsVisible() then Paint() end
    end
    function f.Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=1 or h<=1 then return end
        local scale=S.Get("fontScale") or 1
        drape:SetWidth(math.min(222,w*.36));drape:SetShown(w>=440)
        heading:ClearAllPoints();heading:SetPoint("TOPLEFT",header,"TOPLEFT",53,-6)
        heading:SetPoint("TOPRIGHT",header,"TOPRIGHT",w>=570 and -90 or -32,-5)
        Style.ConstrainText(heading,w-(w>=570 and 150 or 90),27,14,false)
        local workbench=P.WorkbenchLayout(w,h,scale)
        if workbench then LayoutWorkbench(workbench,w,h,scale);return end
        rail:Hide();previewLabel:Hide();picker:Show();editor:SetShown(kind~="flow")
        local reserve=0
        if colorEditor and colorEditor:IsShown() then
            local dw=math.min(350,math.max(210,math.floor(w*.40)))
            colorEditor:ClearAllPoints();colorEditor:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12,-65)
            colorEditor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12,11);colorEditor:SetWidth(dw)
            colorEditor.Layout();reserve=dw+10;w=w-reserve
        end
        local y=65
        local horizontal=w>=math.ceil(485*math.max(1,scale))
        local hasState=variant:IsShown() or kind=="result"
        local pickerWidth=horizontal and hasState and math.floor((w-34)*.53) or w-26
        picker:ClearAllPoints();picker:SetPoint("TOPLEFT",f,"TOPLEFT",13,-y)
        picker:SetWidth(pickerWidth);picker:LayoutForWidth(pickerWidth,true,true)
        local pickerControl=math.min(200,math.max(100,pickerWidth-78))
        picker.control:SetWidth(pickerControl)
        picker.name:SetWidth(math.max(45,pickerWidth-pickerControl-25))
        local rowH=picker:GetHeight()
        if variant:IsShown() then
            local rw=horizontal and w-34-pickerWidth or w-26
            variant:ClearAllPoints();variant:SetPoint("TOPLEFT",f,"TOPLEFT",horizontal and pickerWidth+21 or 13,-(horizontal and y or y+rowH+3))
            variant:SetWidth(rw);variant:LayoutForWidth(rw,true,true)
            rowH=horizontal and math.max(rowH,variant:GetHeight()) or rowH+variant:GetHeight()+3
        elseif kind=="result" then
            local room=horizontal and w-34-pickerWidth or w-26
            local sw=math.min(122,(room-6)/2)
            winButton:ClearAllPoints();winButton:SetSize(sw,29)
            winButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-19-sw-reserve,-(horizontal and y or y+rowH+3))
            loseButton:ClearAllPoints();loseButton:SetSize(sw,29);loseButton:SetPoint("LEFT",winButton,"RIGHT",6,0)
            if not horizontal then rowH=rowH+32 end
        end
        if kind=="flow" then
            local sw=math.min(122,(w-32)/2)
            winButton:ClearAllPoints();winButton:SetSize(sw,29);winButton:SetPoint("TOPLEFT",f,"TOPLEFT",(w-2*sw-6)/2,-(y+rowH+4))
            loseButton:ClearAllPoints();loseButton:SetSize(sw,29);loseButton:SetPoint("LEFT",winButton,"RIGHT",6,0)
            rowH=rowH+36
        end
        y=y+rowH+5
        viewport:ClearAllPoints();viewport:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y)
        viewport:SetPoint("TOPRIGHT",f,"TOPRIGHT",-12-reserve,-y)
        -- Fit the wide stage to the remaining room, reserving a useful settings area.
        local vh=math.max(80,math.min(310,math.floor((w-24)/2.8),math.floor(h*.40),h-y-175))
        viewport:SetHeight(vh)
        FitStageArt()
        y=y+vh+7
        local extra=world:IsShown() and world
        local count=(extra and 3 or 2)+(ColorEligible() and 1 or 0)
        local split=count>3 and w<510
        local first=split and 2 or count
        local bw=math.min(164,(w-32-(first-1)*10)/first)
        local start=(w-first*bw-(first-1)*10)/2
        play:ClearAllPoints();play:SetSize(bw,32);play:SetPoint("TOPLEFT",f,"TOPLEFT",start,-y)
        sync:ClearAllPoints();sync:SetSize(bw,32);sync:SetPoint("LEFT",play,"RIGHT",10,0)
        local anchor=sync
        if extra then
            extra:ClearAllPoints();extra:SetSize(bw,32)
            if split then extra:SetPoint("TOPLEFT",play,"BOTTOMLEFT",0,-4)else extra:SetPoint("LEFT",sync,"RIGHT",10,0)end
            anchor=extra
        end
        if ColorEligible() then
            colorButton:ClearAllPoints();colorButton:SetSize(bw,32);colorButton:SetPoint("LEFT",anchor,"RIGHT",10,0)
            colorButton:Show()
        else colorButton:Hide()end
        if split then y=y+36 end
        hint:ClearAllPoints();hint:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y-34);hint:SetWidth(w-24)
        local quickReserve=inspect.Layout(w,11,false,nil,nil,nil,y+52)
        editor:ClearAllPoints();editor:SetPoint("TOPLEFT",f,"TOPLEFT",12,-y-51-quickReserve)
        editor:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-12-reserve,11)
        -- Reserve a real gutter inside the scroll viewport for its thumb.
        editorBody:SetWidth(math.max(1,w-42))
        f.RefreshEditor(false)
        if f:IsVisible() then Paint() end
    end
    picker:SetChoices(ChoiceLabels(choices),kind);variant:SetChoices(ChoiceLabels(states.result),state);variant:Hide()
    world:Hide()
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()Stop();StopWorld();inspect.Hide();if colorEditor then colorEditor.Cancel()end;if ns.CountdownAudio then ns.CountdownAudio.Stop("preview") end end)
    f:SetScript("OnShow",function()f.Layout();f.Refresh()end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent",function(_,event)Stop();StopWorld();if colorEditor and event~="PLAYER_REGEN_ENABLED" then colorEditor.Cancel()end;if f:IsVisible() then Paint()end end)
    return f
end
