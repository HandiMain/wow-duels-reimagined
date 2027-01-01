local _,ns=...
-- One presentation for earned milestones, Hall replays and Studio samples.
-- No ledger, XP, achievement, transport or preference writes.
local R={};ns.RankReveal=R
local S,M,A=ns.Style,ns.Motion,ns.AudioPlayback
local art="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RankReveal\\"
local audio="Interface\\AddOns\\DuelsReimagined\\Media\\Sounds\\Notifications\\"
local palette={
    Aspirant={1,.60,.25},Contender={.36,.60,1},Veteran={1,.61,.15},
    Duelist={.81,.40,.99},Master={.13,.55,1},Grandmaster={.21,.55,1},
}
local gold={1,.85,.55,1}
local frost={.69,.96,1,1}
local root,scene,notice,active,pending,retry,expiry
local motion,unsubscribe={},nil
local function Tr(s)return ns.Localization.Text(s)end
local function Unit(x)return math.min(1,math.max(0,x))end
local function Smooth(x)
    x=Unit(x)
    return x*x*(3-2*x)
end
local function Flash(x)return math.exp(-x*x)end
local function Points(n)return ns.CompetitiveUI.RatingNumber(n)end
local function At(f,p,x,y,w,h)
    f:SetPoint("CENTER",p,"CENTER",x,y);f:SetSize(w,h)
    return f
end
local function Label(p,x,y,w,h,size)
    local t=S.Text(p,"",size,gold,true)
    t:SetJustifyH("CENTER");t:SetWordWrap(false)
    return At(t,p,x,y,w,h)
end
local function Text(t,v)
    t:SetText(v)
    S.ConstrainText(t,t:GetWidth(),t:GetHeight(),10)
end
local function Layer(p,name,x,y,w,h,depth)
    local t=p:CreateTexture(nil,"ARTWORK",nil,depth or 0)
    t:SetTexture(art..name)
    t:SetBlendMode("ADD")
    return At(t,p,x,y,w,h)
end
local function Paint(layer,col,alpha)
    layer:SetVertexColor(col[1],col[2],col[3]);layer:SetAlpha(Unit(alpha))
end
local function BuildScene()
    local f=At(CreateFrame("Frame",nil,root),root,0,0,1000,600)
    local shade=root:CreateTexture(nil,"BACKGROUND")
    shade:SetTexture(art.."Vignette.png");shade:SetVertexColor(.016,.024,.051)
    shade:SetAllPoints(root)
    local shadow=Layer(f,"Bloom.png",0,0,730,780,-8)
    shadow:SetBlendMode("BLEND");shadow:SetVertexColor(.018,.022,.045,.85)
    local s={frame=f,shade=shade,
        rays=Layer(f,"Rays.png",0,25,870,760,-6),
        bloom=Layer(f,"Bloom.png",0,25,700,460,-7),
        orbit=Layer(f,"Orbit.png",0,25,410,410,-4),
        crown=Layer(f,"Crown.png",0,25,410,410,-3),
        ripple=Layer(f,"Ripple.png",0,25,200,200,-2),
        flare=Layer(f,"Bloom.png",0,25,950,44,0),
        title=Label(f,0,241,575,42,26),rating=Label(f,0,-209,244,64,52),
        caption=Label(f,0,-257,450,30,19),particles={},wings={},rings={}}
    for _,side in ipairs({-1,1})do
        local wing=Layer(f,"Ice.png",side*205,25,410,410,-5)
        if side==-1 then wing:SetTexCoord(1,0,0,1) end
        s.wings[#s.wings+1]=wing
        local ring=Layer(f,"Orbit.png",0,25,570,190,-5)
        s.rings[#s.rings+1]=ring
        for _,y in ipairs({241,-209})do
            local x=y==241 and 340 or 183
            local rail=Layer(f,"Bloom.png",side*x,y,178,4)
            Paint(rail,gold,.9)
            Layer(f,"Glint.png",side*(x-76),y,26,26)
        end
    end
    -- Fixed, deterministic particle pool. Never consume gameplay randomness.
    for i=1,62 do
        local angle=i*2.399963
        local size=6+i*5%14
        local t=Layer(f,"Glint.png",0,0,size*1.6,size,-1)
        s.particles[i]={texture=t,x=math.cos(angle),y=math.sin(angle),distance=168+i*73%220,phase=i*.83}
    end
    s.old=ns.CompetitiveUI.CreateRankEmblem(f,349,true)
    s.new=ns.CompetitiveUI.CreateRankEmblem(f,349,true)
    for _,crest in ipairs({s.old,s.new})do
        crest:SetPoint("CENTER",f,"CENTER",0,-4)
        crest:EnableMouse(false)
    end
    local front=CreateFrame("Frame",nil,f);front:SetAllPoints(f)
    front:SetFrameLevel(f:GetFrameLevel()+5)
    s.flash=Layer(front,"Bloom.png",0,25,365,410)
    s.glint=Layer(front,"Glint.png",0,151,145,91)
    return s
end
local function Heading(e)
    if e.kind=="unlock" then return Tr("Ranked unlocked") end
    if e.kind=="placement" then return Tr("Placements complete") end
    if e.kind=="demotion" then return Tr("Rank changed") end
    if e.newRank.name=="Grandmaster" then return Tr("Highest rank earned") end
    return Tr("Rank promotion")
end
local function Setup(e,full)
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if not full then
        if not notice then
            local f=CreateFrame("Frame",nil,root);f:SetSize(490,124)
            f:SetPoint("TOP",root,"TOP",0,-78)
            S.Skin(f,S.color.body,{corner=8,edge=S.color.goldDim})
            notice={frame=f,title=Label(f,53,22,360,35,19),body=Label(f,53,-18,360,42,25),
                emblem=ns.CompetitiveUI.CreateRankEmblem(f,114,true)}
            notice.emblem:SetPoint("LEFT",f,"LEFT",5,0)
        end
        notice.frame:SetScale(math.min(1,w/510,h/300))
        notice.emblem.Paint(e.newRank)
        Text(notice.title,Heading(e))
        Text(notice.body,ns.CompetitiveUI.RankLabel(e.newRank).."  ·  "..Points(e.rating))
        notice.frame:Show()
        return
    end
    scene=scene or BuildScene()
    local s=scene
    s.frame:SetScale(math.min(w/810,h/770))
    s.frame:Show();s.shade:Show()
    s.unlock=e.kind=="unlock"
    s.name=e.newRank.name;s.color=palette[s.name] or gold
    s.major=s.name=="Master" or s.name=="Grandmaster"
    s.ink=s.major and frost or gold
    s.old.Paint(e.oldRank);s.new.Paint(e.newRank)
    Text(s.title,Heading(e));Text(s.caption,Tr(s.unlock and "Duel Level" or "Rating"))
    s.title:SetTextColor(unpack(s.ink));s.caption:SetTextColor(unpack(s.ink))
    s.rating:SetTextColor(1,.96,.81);s.previous=nil
    for _,wing in ipairs(s.wings)do wing:SetShown(s.name=="Grandmaster") end
    for _,ring in ipairs(s.rings)do ring:SetShown(s.name=="Master") end
    s.crown:SetShown(s.major)
    for i,p in ipairs(s.particles) do Paint(p.texture,i%3==0 and s.color or s.ink,0) end
end
-- Both approved mixes share the same normalized cue positions.
local function Draw(t,score,fadeDelay)
    local s=scene
    local dt=t-3.02
    local charge=Smooth((t-1.3)/1.72)*(1-Smooth(dt/.8))
    local flash=Flash(dt/.22)
    local power=math.max(.24,charge,.79*Smooth((dt+.08)/.46))
    root:SetAlpha(Smooth((t-.16)/.99)*(1-Smooth((t-6.43-fadeDelay)/.51)))
    Paint(s.rays,s.ink,.38*power);s.rays:SetRotation(.018*t)
    Paint(s.bloom,s.color,.66*power)
    Paint(s.orbit,s.ink,.73);s.orbit:SetRotation(t*(s.major and .13 or .052))
    local side=410+charge*22+flash*58
    s.orbit:SetSize(side,side)
    if s.major then Paint(s.crown,s.ink,.9);s.crown:SetRotation(-t*.13) end
    if s.name=="Master" then
        for i,r in ipairs(s.rings)do r:SetRotation(i*1.52+t*.42);Paint(r,frost,.6*Smooth(dt/.65)) end
    elseif s.name=="Grandmaster" then
        local spread=Smooth(dt/.76)
        for _,wing in ipairs(s.wings)do
            wing:SetHeight(130+280*spread);Paint(wing,frost,spread*.85)
        end
    end
    local burst=1-math.exp(-math.max(0,dt)*2.5)
    local radius=170+735*burst
    s.ripple:SetSize(radius,radius)
    Paint(s.ripple,s.ink,dt>=0 and .9*(1-Smooth(dt/1.25)) or 0)
    Paint(s.flare,s.ink,.62*power+flash);Paint(s.flash,s.ink,flash)
    s.glint:SetAlpha(Flash((t-5.69)/.30))
    s.old:SetAlpha(Smooth((t-.5)/.74)*(1-Smooth((dt+.23)/.26)))
    s.old:SetScale(.74+.13*Smooth((t-.52)/.98)-.10*charge)
    s.new:SetAlpha(Smooth((dt+.06)/.23))
    s.new:SetScale(dt>0 and 1+.28*math.exp(-dt*4.2)*math.cos(8.7*dt) or 1)
    for i,p in ipairs(s.particles) do
        local scatter=i<=31 and dt>=0
        local d=scatter and (65+p.distance*burst) or p.distance
        local y=scatter and (p.y*d*.72-dt*dt*14) or ((p.y*d+t*(12+i%21)+230)%460-230)
        local alpha=(.28+.7*math.sin(t*2+p.phase)^2)*power
        local tex=p.texture
        tex:ClearAllPoints()
        tex:SetPoint("CENTER",s.frame,"CENTER",p.x*d+8*math.sin(t+p.phase),25+y)
        tex:SetAlpha(alpha*(scatter and (1-Smooth((dt-1.2)/2.4)) or Unit((218-math.abs(y))/55)))
    end
    local opacity=Smooth((dt-.17)/.38)
    s.rating:SetAlpha(opacity);s.caption:SetAlpha(opacity)
    local x=Unit((t-3.53)/2.16)
    local n=s.unlock and 3 or math.floor(score*x*(1.55-.55*x)+.5)
    if s.previous~=n then s.previous=n;s.rating:SetText(Points(n)) end
end

local function Combat()
    return ns.RuntimeSafety.Plain(InCombatLockdown())~=false or ns.RuntimeSafety.Plain(UnitAffectingCombat("player"))~=false
end
local function Blocked()
    if not ns.Client.IsSupported() or not ns.DuelDetection.IsIdleForPresentation() or Combat() then return true end
    if ns.EditMode and ns.EditMode.IsActive() then return true end
    if UnitIsDeadOrGhost and ns.RuntimeSafety.Plain(UnitIsDeadOrGhost("player"))~=false then return true end
    if ns.DuelResult and ns.DuelResult.BlocksNotifications() then return true end
    return (ns.ShowdownUI and ns.ShowdownUI.IsActive()) or (ns.SpectatorBroadcast and ns.SpectatorBroadcast.IsLive())
end
local function Wake()
    if ns.Notifications then ns.Notifications.PresentationChanged(false) end
end
local function Stop(completed)
    if retry then retry:Cancel();retry=nil end
    if expiry then expiry:Cancel();expiry=nil end
    local old=active
    active,pending=nil,nil
    if unsubscribe then unsubscribe();unsubscribe=nil end
    M.Stop(motion)
    if root then
        root:UnregisterAllEvents()
        root:Hide()
        if scene then scene.frame:Hide();scene.shade:Hide() end
        if notice then notice.frame:Hide() end
    end
    if old then
        A.Stop(old.owner)
        if old.studio then
            local finish=completed and ns.OptionsPreview.WorldPreviewFinished or ns.OptionsPreview.WorldPreviewCancelled
            finish("rank")
        elseif old.hall and completed and C_Timer.After then
            C_Timer.After(0,function()
                if not R.Busy() and not Blocked() and not ns.Window.frame:IsShown() then ns.Window.Toggle() end
            end)
        end
    end
    Wake()
end
local function WatchDuel()
    if unsubscribe then return end
    unsubscribe=ns.DuelDetection.Subscribe(function(d)
        if d.state~="idle" or d.active or d.challenge then Stop(false) end
    end)
end
local function Build()
    -- A mouse-transparent sibling of the addon window. Movement, strafing,
    -- jumping, camera input and Automatic Peek do not touch the timeline.
    root=CreateFrame("Frame","DuelsReimaginedRankReveal",UIParent)
    root:Hide();root:SetAllPoints(UIParent);root:SetFrameStrata("FULLSCREEN_DIALOG")
    root:EnableMouse(false)
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Rank reveal",root) end
    if type(UISpecialFrames)=="table" then UISpecialFrames[#UISpecialFrames+1]="DuelsReimaginedRankReveal" end
    root:SetScript("OnHide",function()if active then Stop(true) end end)
    root:SetScript("OnEvent",function()Stop(false)end)
end
local function Begin(item)
    if not root then Build() end
    local e=item.event
    local full=(e.kind=="unlock" or e.kind=="placement" or e.kind=="promotion") and ns.Settings.Get("rankCinematic")
        and not ns.Settings.Get("reduceMotion")
    item.owner=item.cycle and "rankReveal" or "rankPreview"
    active=item;pending=nil
    root:SetAlpha(1)
    Setup(e,full)
    WatchDuel()
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_LEAVING_WORLD","PLAYER_DEAD"})do
        pcall(root.RegisterEvent,root,event)
    end
    root:Show()
    if ns.Notifications then ns.Notifications.PresentationChanged(true) end
    local long=e.kind=="placement" or e.newRank.name=="Master" or e.newRank.name=="Grandmaster"
    -- Keep the original cue clock. Only the fade moves, so the finished
    -- crest stays animated for two extra seconds without slowing the count.
    local cueLength=long and 7.5 or 4.5
    local hold=2
    local duration=full and (cueLength+hold) or 2.5
    local fadeDelay=7*hold/cueLength
    local start=GetTime()
    if full then
        Draw(0,e.rating,fadeDelay)
        if item.sound and ns.Settings.Get("notificationSounds") then
            local file=audio..(e.kind=="unlock" and "RankPromotion.mp3" or long and "RankReveal.ogg" or "RankPromotion.ogg")
            if ns.Notifications and ns.Notifications.GetPreviewSoundPath then
                local custom,_,_,key=ns.Notifications.GetPreviewSoundPath("promotion")
                if custom and key and key~="notification:default" then file=custom end
            end
            A.Play(item.owner,PlaySoundFile,file,"SFX",cueLength,true)
        end
    end
    local function End()
        if active==item then Stop(true) end
    end
    expiry=C_Timer.NewTimer(duration,End)
    if full then
        M.Value(motion,0,1,duration,function(_,v)
            if active~=item then return end
            if not ns.DuelDetection.IsIdleForPresentation() or Combat() then Stop(false);return end
            if v==1 then End();return end
            Draw(7*(GetTime()-start)/cueLength,e.rating,fadeDelay)
        end,"Rank reveal",function()Stop(false)end)
    end
end
local function Show(item)
    local ok=pcall(Begin,item)
    if not ok then
        Stop(false)
        if ns.Diagnostics and ns.Diagnostics.Record then ns.Diagnostics.Record("Rank reveal","Presentation unavailable") end
        return false,"Preview unavailable"
    end
    return true
end
function R.Busy()return active~=nil or pending~=nil end
function R.SettingsChanged(key)
    if active and not ns.Settings.Get("notificationSounds") then A.Stop(active.owner) end
    if (key=="rankCinematic" or key=="reduceMotion" or
        (key=="notificationEnabled" and not ns.Settings.Get(key))) and R.Busy() then Stop(false) end
end
local function Attempt()
    retry=nil
    local item=pending
    if not item then return end
    if GetTime()>=item.deadline or not ns.DuelDetection.IsIdleForPresentation()
        or not ns.Settings.Get("notificationEnabled") then Stop(false);return end
    if Blocked() then retry=C_Timer.NewTimer(.2,Attempt);return end
    Show(item)
end
function R.Settled(cycle,event,first)
    if ns.HallMotion then ns.HallMotion.Settled(cycle,event,first) end
    local old=pending or active
    if old and old.cycle==cycle then
        local a=old.event
        if event and event.id==a.id and event.rating==a.rating and event.kind==a.kind
            and event.oldRank.label==a.oldRank.label then return end
        Stop(false)
    end
    if not first or not event or not ns.Settings.Get("notificationEnabled") then return end
    if R.Busy() then Stop(false) end
    pending={cycle=cycle,event=event,sound=true,deadline=GetTime()+30}
    WatchDuel()
    -- Let the result banner claim its slot even on instant peer agreement.
    retry=C_Timer.NewTimer(.1,Attempt)
end
function R.Unlocked()
    if R.Busy() or not ns.Settings.Get("rankCinematic") or ns.Settings.Get("reduceMotion")
        or not ns.Settings.Get("notificationEnabled") then return false end
    local crest=ns.SeasonRules.Rank(0,0,0)
    R.Settled("unlock",{kind="unlock",id="duel-level-3",oldRank=crest,newRank=crest},true)
    return true
end
-- Studio deliberately has one sample. Higher tiers are earned in play.
function R.Preview(sound)
    if R.Busy() or Blocked() then return false,"Finish your duel or combat first" end
    local rules=ns.SeasonRules
    local e={rating=1280,kind="placement",oldRank=rules.Rank(0,0,0),
        newRank=rules.Rank(1280,rules.PLACEMENT_CREDIT,rules.MIN_RIVALS)}
    return Show({event=e,studio=true,sound=sound})
end
function R.Replay()
    if R.Busy() or Blocked() then return false,"Finish your duel or combat first" end
    local data=ns.CompetitivePreview.Local()
    if not data or data.scope~="LOCAL" or not data.rankReveal then return false,"Preview unavailable" end
    local hall=ns.Window and ns.Window.frame:IsShown()
    local ok,why=Show({event=data.rankReveal,sound=true,hall=hall})
    if ok and hall then ns.Window.Toggle() end
    return ok,why
end
