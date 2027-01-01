local _,ns=...
-- Read-only duel companion; never owns results, ranking, or peer transport.
local S,C,Settings=ns.Style,ns.Style.color,ns.Settings
local H={};ns.DuelHUD=H
function H.PresentationText(s)return ns.Localization and ns.Localization.Text(s) or s end
function H.PresentationFormat(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
function H.BindPresentationText(region,source)
    if ns.Localization then ns.Localization.Bind(region,source) end
    return region
end
local WIDTH,HEIGHT,FOLDED_HEIGHT=336,310,42
local folded=false
-- Session-only visibility/fold projection. Settings remains the owner of
-- saved player intent. A hidden widget never drives its normal update loop.
local visibility={expanded=false,override=false}
function H.ResolveVisibility(enabled,inInstance,hideCombat,inCombat,engaged,hideSpectator,spectating)
    if not enabled then return "disabled" end
    if inInstance then return "instance" end
    if hideSpectator and spectating then return "spectator" end
    if hideCombat and inCombat==true and not engaged then return "combat" end
end
function H.ResolveAutoFold(saved,enabled,engaged,hold,expanded,override)
    saved=saved==true
    if not enabled or not engaged and not hold then return saved,false,false end
    if override then return saved,false,engaged and true or false end
    if saved and (engaged or expanded and hold) then return false,true,false end
    return saved,false,false
end
-- Session-only visibility policy; never rewrite the saved Show Widget toggle.
local instanceKind,instanceID,instanceNotified,instanceHidden=nil,nil,false,false
local instancePrefs={party="duelHUDHideDungeon",raid="duelHUDHideRaid",pvp="duelHUDHideBattleground",arena="duelHUDHideArena"}
local tournamentActive,tournamentSuspended,switchingAnchor=false,false,false
local tournamentUnsubscribe,tournamentRetry
local tournamentKey
local HEIGHTS={idle=80,selected=246,pending=238,incoming=211,active=159,result=249}
local root=CreateFrame("Frame","DuelsReimaginedDuelHUD",UIParent)
root:SetSize(WIDTH,HEIGHT);root:SetFrameStrata("MEDIUM")
if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Duel HUD",root) end
root:SetClampedToScreen(true);root:SetMovable(true);root:EnableMouse(true);root:Hide()
local body=CreateFrame("Frame",nil,root)
body:SetPoint("TOPLEFT",root,"TOPLEFT");body:SetSize(WIDTH,HEIGHT)
local headerLayer=CreateFrame("Frame",nil,root)
headerLayer:SetPoint("TOPLEFT",root,"TOPLEFT");headerLayer:SetSize(WIDTH,FOLDED_HEIGHT)
headerLayer:SetFrameLevel(root:GetFrameLevel()+3)
local surface=body
-- One authored skin owner. In particular, do not use Style.Fill followed
-- by a second anchor: its original opposing anchors stretch the region.
local ATLAS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDArt.png"
local PREMIUM="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPremiumParts.png"
local HEALTH_FILL="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDHealthFill.png"
local HEALTH_MASK="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDHealthMask.png"
-- The button art is unchanged. The shell uses the approved sculpted
-- corner extraction, cleaned alpha and matching edge profiles.
local GARNET="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDGarnetParts.tga"
local prestigeArt={
    normalCap={0,194,40,56},normalMid={44,194,8,56},
    selectedCap={56,194,40,56},selectedMid={100,194,8,56},
    challengeCap={112,194,40,56},challengeMid={156,194,8,56},
    shellParts={
        topLeft={0,0,24,24},topRight={26,0,24,24},
        bottomLeft={0,26,24,24},bottomRight={26,26,24,24},
        topEdge={52,0,2,24},bottomEdge={52,26,2,24},
        sideEdge={0,52,24,2},rightEdge={26,52,24,2},
        topCrest={3,56,38,24},bottomCrest={49,56,38,24},
    },
    -- Separate, source-derived sweeps with premultiplied interpolation and
    -- fully transparent outer texels. No baked trim or text.
    fabricParts={topFabric={0,0,256,64},bottomFabric={0,64,256,64}},
}
-- Native health track, timer and red forfeit retain the original artwork.
local premiumArt={
    timerBlade={172,82,103,32},
    red={594,224,280,64},healthTrack={26,292,284,38}}
local art={playerRing={342,238,48,48},enemyRing={396,238,48,48}}
local function Place(f,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",f:GetParent(),"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Region(t,key,flip)
    local prestige,premium,sculpted=prestigeArt[key],premiumArt[key],prestigeArt.shellParts[key]
    local fabric=prestigeArt.fabricParts[key]
    local a=fabric or sculpted or prestige or premium or assert(art[key])
    local atlasWidth,atlasHeight=prestige and 512 or premium and 1024 or 512,prestige and 256 or 512
    if sculpted then atlasWidth,atlasHeight=128,128 end
    if fabric then atlasWidth,atlasHeight=256,128 end
    t:SetTexture(fabric and "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDFabricBlend.tga" or sculpted and "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDSculptedClean.png" or prestige and GARNET or premium and PREMIUM or ATLAS)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    local left,right=(a[1]+.5)/atlasWidth,(a[1]+a[3]-.5)/atlasWidth
    t:SetTexCoord(flip and right or left,flip and left or right,(a[2]+.5)/atlasHeight,(a[2]+a[4]-.5)/atlasHeight)
end
local function Artwork(key,x,y,w,h,layer,flip)
    local t=surface:CreateTexture(nil,layer or "ARTWORK");Region(t,key,flip);Place(t,x,y,w,h);return t
end
-- Spectral uses the Hall wordmark and the same ornament atlas as the ending.
-- The legacy fixed-height preference applies only while expanded.
local spectral={media="Interface\\AddOns\\DuelsReimagined\\Media\\"}
function spectral.Art(parent,layer,file,x,y,w,h,sub)
    local t=parent:CreateTexture(nil,layer,nil,sub or 0)
    t:SetTexture(spectral.media..file)
    Place(t,x,y,w,h)
    return t
end
-- Native-size, antialiased rings. Match the circular portrait without
-- reducing the thin metallic strokes of the large victory banner.
function spectral.Rim(parent,layer,column,x,y,size)
    local t=spectral.Art(parent,layer,"Skin\\SpectralHUD.png",x,y,size,size)
    t:SetTexCoord(column/8,(column+1)/8,0,.5)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end
function spectral.Trim(parent,layer,x,y,w,h,u,v,tw,th)
    local t=spectral.Art(parent,layer,"Skin\\DuelEnding.png",x,y,w,h)
    t:SetTexCoord(u/512,(u+tw)/512,v/512,(v+th)/512)
    return t
end
-- Each band fades to transparent at both ends, including on clients without
-- gradient support. Nothing in this layer owns a mouse target.
function spectral.Band(host,r,g,b,a)
    local t=host:CreateTexture(nil,"BACKGROUND",nil,-6)
    t:SetTexture(spectral.media.."Skin\\DuelEnding.png")
    t:SetTexCoord(0,1,266/512,310/512)
    t:SetVertexColor(r,g,b,a)
    return t
end
-- Fixed-size corners with matching, independently stretched edges.
-- There is no rectangular backing behind the transparent outer corners.
-- Both heights use this single shell builder; the content owns no skin.
function prestigeArt.BuildShell(host,height,isFolded)
    local shell={}
    local function Piece(key,layer)
        local tex=host:CreateTexture(nil,layer)
        Region(tex,key);return tex
    end
    for _,key in ipairs({"topLeft","topRight","bottomLeft","bottomRight","topEdge","bottomEdge","sideEdge","rightEdge"}) do
        shell[key]=Piece(key,"BACKGROUND")
    end
    shell.fill=host:CreateTexture(nil,"BACKGROUND")
    shell.fill:SetColorTexture(20/255,17/255,15/255,1)
    shell.topFabric=Piece("topFabric","ARTWORK")
    shell.bottomFabric=Piece("bottomFabric","ARTWORK")
    shell.topCrest=Piece("topCrest","OVERLAY")
    shell.bottomCrest=Piece("bottomCrest","OVERLAY")
    local trim={}
    for _,part in pairs(shell) do trim[#trim+1]=part end
    local shadow=spectral.Trim(host,"BACKGROUND",-25,-28,386,height+56,0,350,512,162)
    local field=spectral.Band(host,.78,.85,1,.84)
    local ribbon=spectral.Band(host,1,.48,.52,.88)
    local warmth=spectral.Art(host,"BORDER","Skin\\RankReveal\\Bloom.png",0,0,WIDTH,34)
    warmth:SetVertexColor(.65,.07,.07,.34);warmth:SetBlendMode("ADD")
    -- A pair of narrow highlights gives the strip a defined edge without
    -- enclosing the game in a metal frame. The bloom fades at both ends.
    local edges={}
    for i=1,2 do
        local edge=spectral.Art(host,"BORDER","Skin\\RankReveal\\Bloom.png",20,0,296,1)
        edge:SetTexCoord(0,1,.48,.52);edge:SetBlendMode("ADD");edge:SetVertexColor(1,.70,.32,.94)
        edges[i]=edge
    end
    local function Skin(h)
        local soft=isFolded or Settings.Get("duelHUDAdaptive")~=false
        for _,t in ipairs(trim) do t:SetShown(not soft) end
        shadow:SetShown(soft);field:SetShown(soft)
        local quiet=isFolded and h==FOLDED_HEIGHT or not isFolded and spectral.kind=="idle"
        local heading=soft and not quiet and (isFolded or spectral.kind~="active")
        edges[1]:SetShown(soft and quiet);edges[2]:SetShown(soft and quiet)
        ribbon:SetShown(heading);warmth:SetShown(heading)
        if not soft then return end
        -- The base atlas is nearly black. Tint the header separately.
        shadow:SetAlpha(quiet and .40 or .61)
        Place(shadow,-31,-12,398,h+24)
        Place(field,-9,0,354,h)
        Place(edges[2],20,h-1,296,1)
        Place(ribbon,0,0,WIDTH,34)
    end
    function shell.Layout(h)
        local c=20
        local span=math.max(1,h-2*c)
        Place(shell.topLeft,0,0,c,c)
        Place(shell.topRight,WIDTH-c,0,c,c)
        Place(shell.bottomLeft,0,h-c,c,c)
        Place(shell.bottomRight,WIDTH-c,h-c,c,c)
        Place(shell.topEdge,c,0,WIDTH-2*c,c)
        Place(shell.bottomEdge,c,h-c,WIDTH-2*c,c)
        Place(shell.sideEdge,0,c,c,span)
        Place(shell.rightEdge,WIDTH-c,c,c,span)
        Place(shell.fill,c,c,WIDTH-2*c,span)
        -- Fabric can extend into the inner field, with feathered ends
        -- inset from the metal silhouette. Never stretch the corner art.
        Place(shell.topFabric,12,5,WIDTH-24,isFolded and 30 or 39)
        Place(shell.bottomFabric,12,h-37,WIDTH-24,31)
        shell.bottomFabric:SetShown(not isFolded)
        Place(shell.topCrest,WIDTH/2-16,-9,32,20)
        Place(shell.bottomCrest,WIDTH/2-16,h-11,32,20)
        Skin(h)
        if isFolded then shell.bottomFabric:Hide() end
    end
    shell.Layout(height)
    return shell
end
local expandedShell=prestigeArt.BuildShell(body,HEIGHT,false)
local leftRail,rightRail=expandedShell.sideEdge,expandedShell.rightEdge
function prestigeArt.LayoutShell(height)
    spectral.skinKind=spectral.kind;spectral.adaptive=Settings.Get("duelHUDAdaptive")
    expandedShell.Layout(height)
end
local content=CreateFrame("Frame",nil,body)
content:SetPoint("TOPLEFT",body,"TOPLEFT");content:SetSize(WIDTH,HEIGHT)
local timerGroup=CreateFrame("Frame",nil,content)
timerGroup:SetPoint("TOPLEFT",content,"TOPLEFT");timerGroup:SetSize(WIDTH,HEIGHT)
surface=timerGroup
prestigeArt.leftBlade=Artwork("timerBlade",69,101,48,15)
prestigeArt.rightBlade=Artwork("timerBlade",219,101,48,15,nil,true)
local participants=CreateFrame("Frame",nil,content)
participants:SetPoint("TOPLEFT",content,"TOPLEFT");participants:SetSize(WIDTH,HEIGHT)
surface=participants
surface=content
local function Rect(x,y,w,h,r,g,b,a)
    local t=surface:CreateTexture(nil,"BORDER")
    t:SetColorTexture(r,g,b,a or 1);Place(t,x,y,w,h);return t
end
local function Label(value,size,color,x,y,w,h,align)
    local f=H.BindPresentationText(S.Text(surface,value,size,color or C.text),value)
    f:SetJustifyH(align or "CENTER");f:SetWordWrap(false);Place(f,x,y,w,h)
    S.ConstrainText(f,w,h,8);return f
end
-- Leave the middle between the two portrait columns free for the clock.
surface=participants
prestigeArt.versus=Label("VS",17,C.pale,143,81,50,32)
prestigeArt.leftLine=Rect(123,96,19,1,.87,.61,.27,.68)
prestigeArt.rightLine=Rect(194,96,19,1,.87,.61,.27,.68)
surface=content
-- Three-piece pill art: caps keep their aspect ratio; only the centre
-- stretches. The native button remains the sole interaction owner.
function prestigeArt.Pill(parent,height)
    local p={}
    for i=1,3 do p[i]=parent:CreateTexture(nil,"BACKGROUND") end
    local cap=height*20/28
    p[1]:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
    p[1]:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",0,0)
    p[1]:SetWidth(cap)
    p[2]:SetPoint("TOPLEFT",parent,"TOPLEFT",cap,0)
    p[2]:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-cap,0)
    p[3]:SetPoint("TOPRIGHT",parent,"TOPRIGHT",0,0)
    p[3]:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",0,0)
    p[3]:SetWidth(cap)
    return p
end
function prestigeArt.PaintPill(p,style,v,shown)
    for i,tex in ipairs(p) do
        if shown then
            Region(tex,style..(i==2 and "Mid" or "Cap"),i==3)
            tex:SetVertexColor(v,v,v,1)
        end
        tex:SetShown(shown)
    end
end
local function Action(value,x,y,w,h,fn,red)
    local b=CreateFrame("Button",nil,surface);Place(b,x,y,w,h)
    b:RegisterForClicks("LeftButtonUp")
    local parts=prestigeArt.Pill(b,h)
    local legacy=red and b:CreateTexture(nil,"BACKGROUND") or nil
    if legacy then legacy:SetAllPoints(b);legacy:Hide() end
    local isMode=value=="Ranked" or value=="Unranked"
    local label=H.BindPresentationText(S.Text(b,value,value=="Challenge Target" and 15 or 12,C.text),value);label:SetAllPoints(b);label:SetJustifyH("CENTER");label:SetWordWrap(false)
    S.ConstrainText(label,w-8,h-4,8)
    b.label=label;b.selected=false;b.usable=true
    b.Paint=function()
        local normal=value=="Challenge Target" and "challenge" or "normal"
        if b.rematch then normal="challenge" end
        local useLegacy=red and b.usable and not b.selected
        local v=not b.usable and not b.selected and .69 or b.pressed and .78 or b.hovered and b.usable and 1 or .98
        prestigeArt.PaintPill(parts,b.selected and "selected" or normal,v,not useLegacy and (not isMode or b.selected))
        if value=="Challenge Target" or b.rematch then
            local hot=b.usable and 1 or .52
            for _,tex in ipairs(parts) do tex:SetVertexColor(v*1.5,v*.54,v*.54,hot) end
            if b.blades then b.blades:SetAlpha(hot) end
        end
        if legacy then
            legacy:SetShown(useLegacy==true)
            if useLegacy then Region(legacy,"red");legacy:SetVertexColor(v,v,v,1) end
        end
        label:SetTextColor(unpack((b.usable or b.selected) and C.text or C.muted))
    end
    b:SetScript("OnEnter",function() b.hovered=true;b.Paint() end)
    b:SetScript("OnLeave",function() b.hovered=false;b.pressed=false;b.Paint() end)
    b:SetScript("OnMouseDown",function() b.pressed=true;b.Paint() end)
    b:SetScript("OnMouseUp",function() b.pressed=false;b.Paint() end)
    b:SetScript("OnClick",fn)
    if ns.InterfaceAudio then ns.InterfaceAudio.Bind(b) end
    b.Paint();return b
end
-- One continuous unselected plate behind two independent native mode buttons.
-- Their hitboxes touch but never overlap.
do
    local track=CreateFrame("Frame",nil,content)
    Place(track,16,40,304,30)
    track:SetFrameLevel(content:GetFrameLevel())
    track:EnableMouse(false)
    prestigeArt.PaintPill(prestigeArt.Pill(track,30),"normal",1,true)
    track:Hide()
    prestigeArt.modeTrack=track
end
local function Secret(v)
    if type(issecretvalue)~="function" then return false end
    local ok,flag=pcall(issecretvalue,v)
    return not ok or flag==true
end
local function Plain(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and not Secret(v) then return v end
end
local function Now() return Plain(GetTime) end
local function Combat() return type(InCombatLockdown)=="function" and Plain(InCombatLockdown)~=false end
local function Identity(unit)
    return ns.Group.ReadCompetitiveIdentity(unit)
end
local function MatchUnit(id)
    if not id or not id.guid then return nil end
    for _,unit in ipairs({"target","focus","mouseover"}) do
        if Plain(UnitGUID,unit)==id.guid then return unit end
    end
end
-- Folded and expanded shells share the same art and live controls.
surface=root
local foldedTrim=CreateFrame("Frame",nil,root)
Place(foldedTrim,0,0,WIDTH,FOLDED_HEIGHT)
foldedTrim:EnableMouse(false)
prestigeArt.foldShell=prestigeArt.BuildShell(foldedTrim,FOLDED_HEIGHT,true)
foldedTrim:Hide()
surface=headerLayer
local header=CreateFrame("Frame",nil,headerLayer)
Place(header,0,0,230,35);header:EnableMouse(true);header:RegisterForDrag("LeftButton")
-- Keep the same Hall wordmark when folding with a duel or a target.
spectral.swords=spectral.Art(headerLayer,"ARTWORK","Skin\\DuelBrand.png",20,3,33,28)
spectral.swords:SetTexCoord(0,80/512,25/128,93/128)
spectral.logo=spectral.Art(headerLayer,"ARTWORK","Skin\\DuelBrand.png",54,9,130,17)
spectral.logo:SetTexCoord(80/512,384/512,25/128,65/128)
local function OpenOptions()
    if Combat() then return end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    ns.Navigation.SelectKey("options","widget")
end
local gear=ns.Header.CreateHUDButton(headerLayer,"Options",22)
Place(gear,236,6,22,22)
gear:SetScript("OnClick",OpenOptions)
local foldButton=ns.Header.CreateHUDButton(headerLayer,"FoldUp",22)
Place(foldButton,262,6,22,22)
local close=ns.Header.CreateHUDButton(headerLayer,"Close",22)
Place(close,288,6,22,22)
close:SetScript("OnClick",function()Settings.Set("duelHUDEnabled",false)end)
-- Presentation-only accents follow the existing HUD state. The glass
-- skin, content, hit targets and adaptive layout are never repainted.
local reactiveKey={}
local reactiveParts={}
local reactiveState="idle"
local reactiveAlpha=0
local reactiveColors={
    idle={1,.66,.30,0,0},
    pending={.82,.48,.20,.10,0},
    incoming={1,.73,.32,.38,.20},
    ranked={1,.64,.24,.34,.19},
    countdown={1,.75,.39,.27,.15},
    rankedCountdown={1,.68,.26,.35,.17},
    active={.95,.58,.23,.17,0},
    victory={1,.79,.34,.40,.23},
    defeat={.94,.18,.12,.32,.13},
}
local function AccentTexture(parent)
    local tex=parent:CreateTexture(nil,"OVERLAY",nil,2)
    tex:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga")
    tex:SetBlendMode("ADD");tex:SetAlpha(0);tex:Hide()
    return tex
end
do
local headerAccent=AccentTexture(headerLayer)
Place(headerAccent,12,22,WIDTH-24,16)
reactiveParts[1]={texture=headerAccent,weight=1}
end
for _,rail in ipairs({leftRail,rightRail}) do
    local tex=AccentTexture(body);tex:SetAllPoints(rail)
    reactiveParts[#reactiveParts+1]={texture=tex,weight=.72}
end
local function PaintReactiveAlpha(alpha)
    reactiveAlpha=alpha
    for _,part in ipairs(reactiveParts) do
        part.texture:SetAlpha(alpha*part.weight)
        part.texture:SetShown(alpha>.001)
    end
end
local function ClearReactiveAccent()
    ns.Motion.Stop(reactiveKey);reactiveState="idle";PaintReactiveAlpha(0)
end
local function SetReactiveAccent(kind)
    if folded or not root:IsShown() then return end
    if kind==reactiveState then return end
    local c=reactiveColors[kind] or reactiveColors.idle
    local from=reactiveAlpha
    ns.Motion.Stop(reactiveKey);reactiveState=kind
    for _,part in ipairs(reactiveParts) do part.texture:SetVertexColor(c[1],c[2],c[3],1) end
    -- No moving or flashing treatment once combat starts. Reduced motion
    -- preserves the static palette, and a repeated paint never restarts it.
    if Settings.Get("reduceMotion") or Combat() then PaintReactiveAlpha(c[4]);return end
    ns.Motion.Value(reactiveKey,0,1,.48,function(_,p)
        if Settings.Get("reduceMotion") or Combat() then PaintReactiveAlpha(c[4]);return end
        local alpha=from+(c[4]-from)*p+c[5]*math.sin(math.pi*p)
        PaintReactiveAlpha(math.max(0,math.min(.65,alpha)))
    end)
end
function H.RefreshReactiveAccent()
    if Settings.Get("reduceMotion") and spectral.Stop then spectral.Stop() end
    ns.Motion.Stop(reactiveKey)
    if folded or not root:IsShown() then ClearReactiveAccent();return end
    PaintReactiveAlpha((reactiveColors[reactiveState] or reactiveColors.idle)[4])
end
local function PaintFold()
    local dy=folded and 4 or 0
    local branded=folded and foldedTrim:GetHeight()>FOLDED_HEIGHT or not folded and spectral.kind~="idle"
    spectral.swords:SetShown(branded);spectral.logo:SetShown(branded)
    headerLayer:SetShown(folded or spectral.kind~="active")
    if folded and spectral.stats then spectral.stats:Hide() end
    Place(spectral.swords,20,3+dy,33,28)
    Place(spectral.logo,54,9+dy,130,17)
    Place(gear,236,6+dy,22,22)
    Place(foldButton,262,6+dy,22,22)
    Place(close,288,6+dy,22,22)
    Place(header,0,0,folded and 230 or 198,folded and FOLDED_HEIGHT or 35)
    local up=Settings.Get("duelHUDGrowUp")==true
    foldButton:SetGlyph((folded~=up) and "FoldDown" or "FoldUp")
    ns.Motion.Fade(foldButton.chosen,folded and .42 or 0,ns.Motion.Duration("quick"))
end
PaintFold()
foldButton:SetScript("OnClick",function()H.Fold(not folded)end)
if ns.Tooltips then
    ns.Tooltips.Bind(gear,function()return {title=H.PresentationText("Duel HUD options"),detail=H.PresentationText("Open Widget settings.")}end)
    ns.Tooltips.Bind(close,function()return {title=H.PresentationText("Hide Duel HUD")}end)
    ns.Tooltips.Bind(foldButton,function()return {title=H.PresentationText("Fold / unfold Duel HUD"),detail=H.PresentationText(folded and "Unfold window" or "Fold window")}end)
end
surface=content
local modeRank,modePractice
local snap,shownResult,activeID,acceptedAt,countdownUntil
-- No new timer or polling owner: the existing visible-widget update checks
-- the live banner's exact cycle, otherwise retains the normal short hold.
function H.ResultExpired(result,now)
    local owner=ns.DuelResult
    local hold=owner and owner.GetWidgetResultHold and owner.GetWidgetResultHold(result.cycle)
    if hold==true then result.bannerHeld=true;return false end
    if hold==false or result.bannerHeld then return true end
    return now>=result.untilTime
end
local selectedTargetGuid
local familiar={}
local ready,preview,dragging,rankDirty=false,false,false,true
local rankView,rankSeason
local function Mode(practice)
    if preview or ns.CompetitivePreview.IsActive() or Combat() or not snap or snap.state~="idle" then return end
    local target=Identity("target")
    if not target or target.guid~=selectedTargetGuid then return end
    if not practice then
        if not modeRank.usable then return end
        local available=ns.CompetitiveLifecycle.RankedAvailability(target.guid)
        if not available then H.Refresh();return end
    end
    Settings.Set("practiceDuels",practice)
end
modeRank=Action("Ranked",16,40,152,30,function() Mode(false) end)
modePractice=Action("Unranked",168,40,152,30,function() Mode(true) end)
H.levelBar=S.DuelLevelBar(content,true)
H.gain=S.Text(H.levelBar,"",15,C.gold)
H.gain:Hide()
function H.ClearGain()
    if H.gainTimer then H.gainTimer:Cancel();H.gainTimer=nil end
    ns.Motion.Stop(H.gain);H.gain:Hide()
end
function H.UpdateGain(level)
    local total=level and level.totalXP
    local previous=H.lastXP
    H.lastXP=total
    if not previous or not total or total<=previous or preview or folded
        or not H.levelBar:IsShown() or ns.CompetitivePreview.IsActive() then return end
    local label=H.gain
    local function Position(rise)
        label:ClearAllPoints()
        if H.gainOverBar then
            label:SetPoint("CENTER",H.levelBar,"TOP",0,-10+rise)
        else label:SetPoint("BOTTOM",H.levelBar,"TOP",0,rise) end
    end
    H.ClearGain()
    label:SetText(H.PresentationFormat("+%d XP",total-previous))
    label:Show()
    if Settings.Get("reduceMotion") then
        Position(0);label:SetAlpha(1)
        local timer
        timer=C_Timer.NewTimer(1.8,function()
            if H.gainTimer==timer then H.gainTimer=nil;label:Hide() end
        end)
        H.gainTimer=timer;return
    end
    ns.Motion.Value(label,0,1,1.8,function(_,p)
        Position(Settings.Get("reduceMotion") and 0 or p*(H.gainOverBar and 4 or 12))
        label:SetAlpha(math.min(1,(1-p)*3))
        if p>=1 then label:Hide() end
    end)
end
H.lockHint=Label("",11,C.gold,14,74,308,18)
modeRank.lock=S.DuelLock(modeRank)
modeRank.lock:SetPoint("LEFT",modeRank,"LEFT",6,0)
local state=Label("Select a player to duel",13,C.pale,10,77,WIDTH-20,18)
surface=timerGroup
local timer=Label("00:00",20,C.text,121,96,94,27)
surface=participants
local function Side(x,enemy)
    local side={}
    local ix=x+47
    side.enemy=enemy
    side.halo=participants:CreateTexture(nil,"BACKGROUND")
    side.halo:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga")
    side.halo:SetBlendMode("ADD");side.halo:SetAlpha(.38);Place(side.halo,x-13,41,168,132)
    local tint=enemy and {1,.38,.12} or {.15,.66,1}
    side.halo:SetVertexColor(unpack(tint))
    local light=spectral.Art(participants,"BACKGROUND","Skin\\RankReveal\\Bloom.png",x-12,31,166,135)
    light:SetVertexColor(tint[1],tint[2],tint[3],.38);light:SetBlendMode("ADD")
    local ray=spectral.Art(participants,"BACKGROUND","Skin\\RankReveal\\Bloom.png",x-12,97,166,1)
    ray:SetTexCoord(0,1,.48,.52);ray:SetBlendMode("ADD");ray:SetVertexColor(unpack(tint))
    side.icon=participants:CreateTexture(nil,"ARTWORK")
    Place(side.icon,ix,73,48,48)
    if participants.CreateMaskTexture and side.icon.AddMaskTexture then
        pcall(function()
            local mask=participants:CreateMaskTexture()
            mask:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPortraitMask.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(side.icon);side.icon:AddMaskTexture(mask)
            side.mask=mask
        end)
    end
    side.ring=spectral.Rim(participants,"OVERLAY",enemy and 1 or 0,ix-8,65,64)
    local stone=spectral.Trim(participants,"OVERLAY",ix+18,116,12,12,245,323,22,22)
    stone:SetVertexColor(enemy and 1 or .57,enemy and .72 or .88,enemy and .43 or 1)
    side.crown=spectral.Trim(participants,"OVERLAY",ix+11,58,26,17,256,0,256,160)
    side.crown:Hide()
    side.name=Label("",17,C.pale,x,126,142,20)
    -- Use one line beneath each name. A known peer level has its own
    -- space below VS, so it cannot collide with rating or protected HP.
    side.rating=Label("",12,C.pale,x+84,146,58,17)
    if enemy then
        side.level=Label("",10,C.gold,148,121,40,16)
        function side.ShowLevel(level)
            side.level:SetShown(level~=nil)
            if level then side.level:SetText(H.PresentationFormat("Lv. %d",level)) end
        end
    end
    side.rank=Label("Rank unknown",11,C.text,x,146,80,17)
    -- Pill-shaped track and alpha-shaped fill, driven by Blizzard's native
    -- StatusBar. Do not size textures from restricted health values.
    side.track=Artwork("healthTrack",x+5,181,132,9)
    -- The primary fill is always the exact latest native health value.
    -- The separate amber trail is cosmetic and receives readable numbers only.
    side.trail=CreateFrame("StatusBar",nil,participants);Place(side.trail,x+3,184,136,13)
    side.trail:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    side.trail:SetStatusBarColor(.95,.60,.21,.76);side.trail:SetMinMaxValues(0,1);side.trail:SetValue(0);side.trail:Hide()
    side.hp=CreateFrame("StatusBar",nil,participants);Place(side.hp,x+3,184,136,13)
    side.hp:SetFrameLevel(side.trail:GetFrameLevel()+1)
    side.hp:SetStatusBarTexture(HEALTH_FILL)
    side.hp:SetStatusBarColor(1,1,1);side.hp:SetMinMaxValues(0,1);side.hp:SetValue(0)
    -- The static mask clips the whole native fill to the rounded track.
    -- Alpha-shaped fill still renders when a client lacks mask support.
    if participants.CreateMaskTexture and side.hp.GetStatusBarTexture then
        pcall(function()
            local tex=side.hp:GetStatusBarTexture()
            if not tex or not tex.AddMaskTexture then return end
            local mask=participants:CreateMaskTexture()
            mask:SetTexture(HEALTH_MASK,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(side.hp);tex:AddMaskTexture(mask)
            local trailTex=side.trail:GetStatusBarTexture()
            if trailTex and trailTex.AddMaskTexture then trailTex:AddMaskTexture(mask) end
            side.healthMask=mask
        end)
    end
    local overlay=CreateFrame("Frame",nil,participants)
    overlay:SetFrameLevel(side.hp:GetFrameLevel()+1);Place(overlay,x,181,142,19)
    side.hpText=S.Text(overlay,"",11,{1,1,1,1});side.hpText:SetAllPoints(overlay);side.hpText:SetJustifyH("CENTER")
    if side.hpText.SetJustifyV then side.hpText:SetJustifyV("MIDDLE") end
    -- Health text may be client-restricted. It stays in the shared font
    -- registry but is never measured or fitted on text change.
    -- The complete identity panel opens the existing profile. Keep the
    -- native health bar readable and place input above its text overlay.
    local click=CreateFrame("Button",nil,participants);Place(click,x,68,142,132)
    click:SetFrameLevel(overlay:GetFrameLevel()+1)
    click:RegisterForClicks("LeftButtonUp")
    click:SetEnabled(false)
    click:SetScript("OnClick",function()
        if Combat() or preview or not side.profile or not side.id or ns.CompetitivePreview.IsActive() then return end
        if ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
        ns.CompetitiveUI.OpenContextProfile(side.id)
    end)
    side.click=click
    -- Health percentages are native text sinks. Keep them out of text fitting.
    side.track:SetAlpha(.4)
    if enemy and side.hp.SetReverseFill and side.trail.SetReverseFill then
        side.hp:SetReverseFill(true);side.trail:SetReverseFill(true)
    end
    Place(overlay,x,161,142,19)
    side.overlay=overlay
    return side
end
local me,other=Side(6,false),Side(188,true)
surface=content
-- Damage is not available per duel on the supported clients. No empty rows.
local note=Label("",10,C.muted,16,251,WIDTH-32,15)
-- Match the existing Addon Status panel's confirmed/checking/unknown tones.
-- This is presentation only: eligibility remains CompetitiveLifecycle's.
local recognitionColors={confirmed={.46,.85,.44},checking={.96,.71,.25},
    unknown={.62,.64,.68},incompatible={1,.43,.38}}
local function OpponentStatus(guid,canRank,why,unranked)
    local d=ns.OpponentDiscovery.GetSnapshot()
    if not guid or not d or not d.opponent or d.opponent.guid~=guid then
        return H.PresentationText("Opponent not checked"),recognitionColors.unknown
    end
    if d.state=="checking" then return H.PresentationText("Checking opponent..."),recognitionColors.checking end
    if d.state=="incompatible" then return H.PresentationText("Incompatible addon version"),recognitionColors.incompatible end
    if d.state=="unknown" then
        if d.reason=="no_reply" then return H.PresentationText("Addon not detected (no reply)"),recognitionColors.unknown end
        if d.reason=="confirmation_expired" then return H.PresentationText("Addon confirmation expired"),recognitionColors.unknown end
        return H.PresentationText("Addon check unavailable"),recognitionColors.unknown
    end
    if d.state~="compatible" then return H.PresentationText("Opponent not checked"),recognitionColors.unknown end
    if unranked and (why=="Opponent needs Duel Level 3" or why=="Opponent progression unavailable" or why=="Opponent prefers Unranked") then
        return H.PresentationText("Addon detected"),recognitionColors.confirmed
    end
    if why=="Ranked unlocks at Duel Level 3" or why=="Duel Level unavailable" then
        return H.PresentationText("Addon detected"),recognitionColors.confirmed
    end
    if why=="Opponent needs Duel Level 3" or why=="Opponent progression unavailable" then
        return H.PresentationText(why),recognitionColors.checking
    end
    if why=="Opponent prefers Unranked" then
        return H.PresentationText("You chose Ranked. They prefer Unranked."),recognitionColors.checking
    end
    if canRank then
        if unranked and type(d.rankOffer)=="string" and d.rankOffer:sub(1,2)=="R|" then
            return H.PresentationText("You chose Unranked. They prefer Ranked."),recognitionColors.confirmed
        end
        return H.PresentationText(unranked and "Ranked available - Unranked selected" or "Ranked available"),recognitionColors.confirmed
    end
    if why=="Ranked compatibility not confirmed" then
        if type(d.rankOffer)=="string" then
            return H.PresentationText("Incompatible ranked rules"),recognitionColors.incompatible
        end
        return H.PresentationText("Addon detected - Ranked unconfirmed"),recognitionColors.checking
    end
    -- A successful discovery does not override consent, storage, season,
    -- communication, or other local ranked gates.
    return H.PresentationFormat("Addon detected - %s",H.PresentationText(why or "Ranked unavailable")),recognitionColors.checking
end
local rankHelp="Select another player"
if ns.Tooltips then
    ns.Tooltips.Bind(modeRank,function()
        return ns.Tooltips.Context.Ranked(modeRank.rankAvailable,rankHelp)
    end,true)
    ns.Tooltips.Bind(modePractice,function()return ns.Tooltips.Context.Unranked()end,true)
end
local challenge,forfeit
local lastRequest
local function Native(fn,unit)
    note:SetTextColor(unpack(C.muted))
    if type(fn)~="function" then note:SetText(H.PresentationText("Native action unavailable."));return false end
    local ok,result
    if unit then ok,result=pcall(fn,unit) else ok,result=pcall(fn) end
    if not ok or Secret(result) or result==false then
        note:SetText(H.PresentationText("Blizzard action unavailable; use native controls."));return false
    end
    note:SetText(H.PresentationText("Request sent to Blizzard; awaiting observation."));return true
end
challenge=Action("Challenge Target",16,244,304,32,function()
    if preview or ns.CompetitivePreview.IsActive() or ns.ShowdownSession and ns.ShowdownSession.IsEngaged() or Combat() or not snap or snap.state~="idle" then return end
    local id=Identity("target");local self=Identity("player")
    local now=Now()
    if not id or not self or id.guid==self.guid or id.guid~=selectedTargetGuid or not now or (lastRequest and now-lastRequest<5) then return end
    -- Use the action's displayed mode, not the independently selected
    -- preference. Do not silently change a launch when a peer reply arrives.
    local ranked=challenge.ranked==true
    if ranked and (Settings.Get("practiceDuels") or not ns.CompetitiveLifecycle.RankedAvailability(id.guid)) then
        H.Refresh();return
    end
    local available,unavailableReason=ns.DuelDetection.GetChallengeAvailability(id.guid)
    if available~=true then H.Refresh();note:SetText(H.PresentationText(unavailableReason or "Challenge unavailable"));return end
    lastRequest=now
    local ok,why=ns.DuelDetection.LaunchWidgetChallenge(ranked,id.guid)
    if not ok then
        note:SetTextColor(unpack(C.muted))
        if why=="range" then note:SetText(H.PresentationText("Move closer or range unavailable"))
        elseif why=="target_combat" then note:SetText(H.PresentationText("Player is in combat"))
        elseif why=="target_combat_unknown" then note:SetText(H.PresentationText("Player combat status unavailable"))
        elseif why=="player_dead" then note:SetText(H.PresentationText("You must be alive"))
        elseif why=="target_dead" then note:SetText(H.PresentationText("Opponent is dead"))
        elseif why=="player_life_unknown" or why=="target_life_unknown" then note:SetText(H.PresentationText("Life status unavailable"))
        elseif why=="native_refused" then note:SetText(H.PresentationText("Challenge refused by game"))
        else note:SetText(H.PresentationText("Request not confirmed; try again")) end
    end
end,false)
-- The selected mode is already beside the action. Keep its explicit
-- wording in the tooltip and revalidate the very same mode at click time.
challenge.blades=spectral.Art(challenge,"ARTWORK","Skin\\DuelBrand.png",13,5,25,22)
challenge.blades:SetTexCoord(0,80/512,25/128,93/128)
Place(challenge.label,38,1,86,30)
if ns.Tooltips then ns.Tooltips.Bind(challenge,function()
    return {title=H.PresentationText(challenge.ranked and "Challenge Ranked" or "Challenge Unranked")}
end) end
forfeit=Action("Forfeit",174,268,124,25,function()
    if preview or ns.CompetitivePreview.IsActive() or not snap or snap.state=="finishing" then return end
    if snap.challenge and snap.challenge.direction=="outgoing" then
        if not snap.challenge.requestConfirmed then ns.DuelDetection.DismissUnconfirmed()
        elseif not Combat() then Native(CancelDuel) end
    elseif snap.active then Native(ForfeitDuel) end
end,true)
local function Enable(b,value) b.usable=value==true;b:SetEnabled(b.usable);b.Paint() end
local function ResetHealthTrail(side)
    if not side.trail then return end
    ns.Motion.Stop(side.trail);side.trail:Hide()
    side.healthGuid,side.healthMax,side.healthValue,side.trailValue=nil,nil,nil,nil
end
local function UpdateHealthTrail(side,unit,value,maximum,wasVisible)
    if not side.trail then return end
    local guid=Plain(UnitGUID,unit)
    if type(guid)~="string" or guid~=side.id or not side.hp:IsVisible()
        or Settings.Get("reduceMotion") or value~=value or maximum~=maximum
        or value<0 or value>maximum or maximum==math.huge then
        ResetHealthTrail(side);return
    end
    local same=wasVisible and side.healthGuid==guid and side.healthMax==maximum
    local previous=same and side.healthValue or nil
    if not previous or value>previous then
        ResetHealthTrail(side)
    elseif value<previous then
        local from=math.max(previous,side.trailValue or previous)
        local trail=side.trail
        trail:SetMinMaxValues(0,maximum);trail:SetValue(from);trail:Show()
        side.trailValue=from
        ns.Motion.Value(trail,from,value,.30,function(_,v)
            if Settings.Get("reduceMotion") or not side.hp:IsVisible() or v<=value then
                ns.Motion.Stop(trail);trail:Hide();side.trailValue=nil;return
            end
            side.trailValue=v;trail:SetValue(v)
        end)
    end
    side.healthGuid,side.healthMax,side.healthValue=guid,maximum,value
end
participants:HookScript("OnHide",function()ResetHealthTrail(me);ResetHealthTrail(other)end)
local function Health(side,unit)
    local wasVisible=side.hp:IsVisible()
    side.hp:Hide()
    if side.overlay then side.overlay:SetShown(side.showPercent==true) end
    side.hpText:SetText(H.PresentationText("Unavailable"))
    if not unit or type(UnitHealth)~="function" or type(UnitHealthMax)~="function" then ResetHealthTrail(side);return end
    -- Readable numbers can be formatted; secret values go directly to native
    -- statusbar setters, not into arithmetic, comparisons or SavedVariables.
    local ok,value,max=pcall(function() return UnitHealth(unit),UnitHealthMax(unit) end)
    if not ok then ResetHealthTrail(side);return end
    local restricted=Secret(value) or Secret(max)
    if restricted then ResetHealthTrail(side)
    elseif type(value)~="number" or type(max)~="number" or max<=0 or max~=max or value~=value or max==math.huge or value==math.huge or value==-math.huge then ResetHealthTrail(side);return end
    local painted=pcall(function()
        side.hp:SetMinMaxValues(0,max);side.hp:SetValue(value)
    end)
    if not painted then ResetHealthTrail(side);return end
    side.hp:Show()
    if side.overlay then side.overlay:SetShown(side.showPercent==true) end
    if not restricted then
        UpdateHealthTrail(side,unit,value,max,wasVisible)
        side.hpText:SetText(string.format("%d%%",math.floor(math.max(0,math.min(100,100*value/max))+.5)))
        return
    end
    -- Modern clients may calculate the percentage internally, even when
    -- the underlying health values are secret. Never inspect or compute on
    -- a secret percentage in Lua. Try native formatted text directly; if
    -- the API or sink refuses it, leave the native bar visible without text.
    side.hpText:SetText("")
    if type(UnitHealthPercent)~="function" or not CurveConstants or not CurveConstants.ScaleTo100 then return end
    local available,percent=pcall(UnitHealthPercent,unit,false,CurveConstants.ScaleTo100)
    if not available then return end
    if Secret(percent) then
        if side.hpText.SetFormattedText then pcall(side.hpText.SetFormattedText,side.hpText,"%.0f%%",percent) end
    elseif type(percent)=="number" and percent>=0 and percent<=100 then
        side.hpText:SetText(string.format("%.0f%%",percent))
    end
end
function H.PaintObservedHealth(bar,label,unit)
    Health({hp=bar,hpText=label},unit)
end
local function ReadRanks()
    if not rankDirty then return end
    rankDirty=false;rankView,rankSeason=nil,nil;H.rankReadReason=nil
    local time=Plain(GetServerTime)
    if type(time)~="number" then return end
    local ok,data,reason=pcall(ns.CompetitiveStorage.ReadPeerView,time,true)
    if ok then H.rankReadReason=reason end
    if ok and data and data.view and data.replay then rankView,rankSeason=data.view,data.replay.season end
end
-- Read-only projection for the ranked countdown. Never rebuild a view
-- on the critical countdown path, or substitute preview/estimated data.
function H.CachedConfrontationRating(guid)
    if preview or rankDirty or not rankView or not rankSeason or type(guid)~="string" then return nil end
    local p=rankView.ProfileSummary(guid,rankSeason)
    local rating=p and p.rank and not p.rank.provisional and p.rating
    if type(rating)=="number" and rating==rating and rating>=0 and rating<math.huge then return rating end
end
-- Read-only cinematic projections. Never build a rank or history view here.
function H.CachedConfrontationRank(guid)
    if preview or rankDirty or not rankView or not rankSeason or type(guid)~="string" then return nil end
    local p=rankView.ProfileSummary(guid,rankSeason)
    return p and p.rank or nil
end
function H.CachedConfrontationHistory(guid)
    if preview or type(guid)~="string" or not familiar.index or not familiar.indexKnown
        or not ns.CompetitiveStorage or not ns.CompetitiveStorage.LocalRecordingEnabled
        or not ns.CompetitiveStorage.LocalRecordingEnabled() then return nil,false end
    return familiar.index[guid],true
end
function prestigeArt.Portrait(side,class)
    local icon=class and "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark"
    if type(SetPortraitToTexture)~="function" or not pcall(SetPortraitToTexture,side.icon,icon) then side.icon:SetTexture(icon) end
    local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    local r,g,b=c and c.r or 1,c and c.g or .81,c and c.b or .56
    if side.halo then
        if side.enemy then side.name:SetTextColor(1,.76,.58) else side.name:SetTextColor(.53,.89,1) end
    else side.name:SetTextColor(r,g,b) end
end
function prestigeArt.SettlePortrait(side)
    ns.Motion.Stop(side.halo);side.halo:SetAlpha(.38)
end
function prestigeArt.Entrance(side)
    if not participants:IsVisible() or Combat() or Settings.Get("reduceMotion") then return end
    ns.Motion.Value(side.halo,0,1,.36,function(_,p)
        if not participants:IsVisible() or Combat() or Settings.Get("reduceMotion") then
            prestigeArt.SettlePortrait(side);return
        end
        side.halo:SetAlpha(.38+.25*math.sin(math.pi*p))
    end)
end
participants:HookScript("OnShow",function()
    prestigeArt.Entrance(me);prestigeArt.Entrance(other)
end)
participants:HookScript("OnHide",function()
    prestigeArt.SettlePortrait(me);prestigeArt.SettlePortrait(other)
end)
local function PaintSide(side,id,unit,own)
    local changed=side.id and id and side.id~=id.guid
    side.id=id and id.guid;side.profile=false
    local v=id and (id.metadata or id)
    side.name:SetText(id and (v.name or id.display or id.fullName) or H.PresentationText(own and "You" or "No target"))
    if side.ShowLevel then
        local d=spectral.kind=="selected" and side.id and Settings.Get("duelHUDLevels")~=false and ns.OpponentDiscovery.GetSnapshot()
        side.ShowLevel(d and d.state=="compatible" and d.opponent and d.opponent.guid==side.id and d.duelLevel or nil)
    end
    prestigeArt.Portrait(side,v and v.class)
    if changed then prestigeArt.Entrance(side) end
    local held=side.rankProjection
    local engaged=snap and (snap.challenge or snap.active)
    if not engaged or not held or held.guid~=side.id then
        local rank,rating=ns.OpponentDiscovery.ProjectLocalRank(rankView,rankSeason,side.id,own,H.rankReadReason)
        if not own and not rank then rank,rating=ns.OpponentDiscovery.PeerDisplayRank(side.id) end
        held={guid=side.id,rank=rank,rating=rating}
        side.rankProjection=held
    end
    side.profile=side.id~=nil
    side.click:SetEnabled(side.profile and not Combat() and not ns.CompetitivePreview.IsActive())
    local stats=spectral.kind~="active" and spectral.kind~="result"
    side.rank:SetText(H.PresentationText(held.rank and held.rank.label or (not id and "—" or "Rank unknown")))
    side.rating:SetText(held.rating and tostring(held.rating) or "")
    side.showPercent=spectral.kind=="active" or stats and held.rating==nil
    if spectral.kind=="result" then
        local outcome=shownResult.outcome
        local won=outcome=="won" and own or outcome=="lost" and not own
        side.crown:SetShown(won==true)
        side.rank:SetText(H.PresentationText((outcome=="won" or outcome=="lost") and (won and "Victory" or "Defeat") or "—"))
        -- Never borrow live health from a new target for a finished fight.
        ResetHealthTrail(side);side.hp:Hide()
    else Health(side,unit) end
end
local function PreviewSide(side,name,class,rank,value,health)
    ResetHealthTrail(side)
    side.id,side.profile=nil,false
    side.click:SetEnabled(false)
    side.name:SetText(name)
    if side.ShowLevel then side.ShowLevel(nil) end
    prestigeArt.Portrait(side,class)
    side.rank:SetText(H.PresentationText(rank.label));side.rating:SetText(tostring(value))
    side.hp:SetMinMaxValues(0,100);side.hp:SetValue(health);side.hp:Show();side.hpText:SetText(health.."%")
end
local function TimeText(n)
    if type(n)~="number" then return "—" end
    n=math.max(0,math.floor(n))
    return string.format("%02d:%02d",math.floor(n/60),n%60)
end
local layoutKey,layoutHeight,collapseTimer={},nil,nil
local function CancelCollapse()
    if collapseTimer then collapseTimer:Cancel();collapseTimer=nil end
end
local function StopLayout()
    CancelCollapse();ns.Motion.Stop(layoutKey);layoutHeight=nil
    spectral.slide=nil;spectral.extra=nil;spectral.layoutTarget=nil
    if body.SetClipsChildren then body:SetClipsChildren(false) end
end
local function AlignPreparation()
    if ns.PreparationUI then ns.PreparationUI.Align(not folded and not dragging and root:IsShown() and layoutHeight~=nil and math.abs(root:GetHeight()-layoutHeight)<.02) end
end
local function ApplyHeight(height)
    root:SetHeight(height);body:SetHeight(height)
    prestigeArt.LayoutShell(height)
    -- Clip just the incoming lower edge while growing. Never hide the
    -- portraits, labels or buttons to resize a warning or open statistics.
    if body.SetClipsChildren then body:SetClipsChildren(height<layoutHeight-.01) end
    content:SetShown(not folded)
    if spectral.slide then spectral.SlideRows(height-layoutHeight) end
    AlignPreparation()
    if ns.Notifications then ns.Notifications.Reanchor(true) end
end
local function Resize(height,quietIdle)
    if layoutHeight==height then
        if spectral.skinKind~=spectral.kind or spectral.adaptive~=Settings.Get("duelHUDAdaptive") then
            prestigeArt.LayoutShell(root:GetHeight())
        end
        if spectral.slide then spectral.SlideRows(root:GetHeight()-height) end
        return
    end
    local first=layoutHeight==nil
    CancelCollapse();ns.Motion.Stop(layoutKey);layoutHeight=height
    if ns.PreparationUI then ns.PreparationUI.Disarm() end
    local function Move()
        if folded or not root:IsShown() or layoutHeight~=height then return end
        local from=root:GetHeight()
        if first or not body.SetClipsChildren or spectral.kind=="result" then ApplyHeight(height);return end
        ApplyHeight(from)
        ns.Motion.Value(layoutKey,from,height,ns.Motion.Duration("normal"),function(_,v)
            ApplyHeight(v)
        end,"Duel widget resize",function()
            if layoutHeight==height and not folded then ApplyHeight(height) end
        end)
    end
    -- A brief target gap must not repeatedly collapse and expand the HUD.
    if quietIdle and not first and root:GetHeight()>height and C_Timer and C_Timer.NewTimer then
        content:Show()
        collapseTimer=C_Timer.NewTimer(.18,function() collapseTimer=nil;Move() end)
    else Move() end
end
-- One optional panel; existing HUD resize owns its entire footprint.
local sessionPanel=CreateFrame("Frame",nil,content)
sessionPanel:SetSize(WIDTH,104);sessionPanel:Hide()
-- Options and both HUD buttons have exactly one saved source of truth.
-- Settings.Set refreshes the HUD and Options together.
function spectral.ToggleStats()
    Settings.Set("duelHUDSessionStats",Settings.Get("duelHUDSessionStats")~=true)
end
spectral.stats=CreateFrame("Button",nil,headerLayer)
Place(spectral.stats,195,5,36,24)
spectral.stats:SetScript("OnClick",spectral.ToggleStats)
for i,h in ipairs({7,14,10}) do
    local bar=spectral.stats:CreateTexture(nil,"ARTWORK")
    bar:SetColorTexture(1,.79,.43,1);Place(bar,6+i*5,18-h,3,h)
end
if ns.Tooltips then ns.Tooltips.Bind(spectral.stats,function()return {title=H.PresentationText("Show session statistics")}end) end
spectral.stats:Hide()
surface=sessionPanel
-- Session stats sit directly on the widget face; only a quiet separator.
Rect(20,0,296,1,.48,.32,.16,.45)
local sessionHeading=Label("CURRENT SESSION",11,C.pale,20,5,262,17,"LEFT")
sessionPanel.toggle=CreateFrame("Button",nil,sessionPanel)
Place(sessionPanel.toggle,16,2,304,23)
sessionPanel.indicator=Label("−",15,C.gold,284,3,29,20)
sessionPanel.toggle:SetScript("OnClick",spectral.ToggleStats)
if ns.InterfaceAudio then ns.InterfaceAudio.Bind(sessionPanel.toggle) end
sessionPanel.details=CreateFrame("Frame",nil,sessionPanel)
Place(sessionPanel.details,0,0,WIDTH,104)
sessionPanel.details:EnableMouse(false)
surface=sessionPanel.details
local sessionValues={}
for i,name in ipairs({"Duels","Wins","Losses","Rating"}) do
    local x=20+(i-1)*74
    sessionValues[i]=Label("—",17,C.text,x,24,74,25)
    Label(name,10,C.muted,x,50,74,15)
end
for i=1,3 do Rect(20+i*74,25,1,38,.48,.32,.16,.38) end
sessionPanel.track=Rect(22,70,292,5,.44,.17,.13,1)
sessionPanel.fill=Rect(22,70,1,5,.38,.64,.31,1)
local sessionNote=Label("",10,C.muted,20,79,296,15)
surface=content
local sessionCache
local function PaintSession()
    if not sessionCache then
        local store=ns.CompetitiveStorage
        sessionCache=store and store.ReadSessionStats and store.ReadSessionStats(Plain(GetServerTime))
            or {state="unavailable"}
    end
    local v=sessionCache
    sessionHeading:SetText(H.PresentationText("CURRENT SESSION"))
    local available=v.state=="ready"
    sessionValues[1]:SetText(available and tostring(v.total) or "—")
    sessionValues[2]:SetText(available and tostring(v.wins) or "—")
    sessionValues[3]:SetText(available and tostring(v.losses) or "—")
    sessionValues[4]:SetText(available and v.rating~=nil and string.format("%+d",v.rating) or "—")
    sessionValues[2]:SetTextColor(.46,.85,.44);sessionValues[3]:SetTextColor(1,.43,.38)
    sessionValues[4]:SetTextColor(unpack(C.text))
    if available and v.rating~=nil then
        if v.rating>0 then sessionValues[4]:SetTextColor(.46,.85,.44)
        elseif v.rating<0 then sessionValues[4]:SetTextColor(1,.43,.38) end
    end
    sessionPanel.track:SetShown(available and v.winRate~=nil)
    sessionPanel.fill:SetShown(available and v.winRate~=nil and v.winRate>0)
    if available and v.winRate then sessionPanel.fill:SetWidth(math.max(1,292*v.winRate)) end
    sessionNote:SetText(not available and H.PresentationText(v.state=="disabled" and "Duel recording not enabled yet" or "Session data unavailable")
        or not v.winRate and H.PresentationText(v.total==0 and "No duels recorded yet" or "No confirmed outcomes")
        or (v.unknown>0 and H.PresentationFormat("%.1f%% win rate · %d unknown",v.winRate*100,v.unknown) or H.PresentationFormat("%.1f%% win rate",v.winRate*100)))
end
-- The normal adaptive layout owns the extra post-duel lane. Preview
-- controls are explicitly separated from live native rematch actions.
function H.RequestRematch(guid)
    local now=Now()
    if not now or lastRequest and now-lastRequest<5 then return false,"Rematch unavailable" end
    lastRequest=now
    return ns.Showdown.Rematch(guid)
end
local rematchPanel
local function LayoutRematch(base,actions)
    if not actions then
        if rematchPanel then rematchPanel:Hide();rematchPanel.open=false;rematchPanel.data=nil end
        return base
    end
    if not rematchPanel then
        local panel=CreateFrame("Frame",nil,content);rematchPanel=panel
        surface=panel
        Rect(18,0,300,1,.48,.32,.16,.85)
        panel.heading=Label("",12,C.pale,14,4,308,18)
        panel.reason=Label("",10,C.muted,14,23,308,15)
        panel.rematch=Action("Rematch",14,41,145,25,function()
            local data=panel.data
            if not data or not root:IsShown() or folded then return end
            if data.preview then
                if ns.Feedback then ns.Feedback.Toast(H.PresentationText("Preview only - no duel sent"),panel.rematch)end
                return
            end
            local ok,why=H.RequestRematch(data.guid)
            if not ok and ns.Feedback then ns.Feedback.Toast(H.PresentationText(why or "Rematch unavailable"),panel.rematch)end
        end)
        panel.showdown=Action("Showdown  v",177,41,145,25,function()
            local data=panel.data
            if not data or not root:IsShown() or folded then return end
            if data.preview then
                if not ns.ShowdownUI.WidgetProjection() then return end
            elseif not ns.ShowdownSession or not ns.ShowdownSession.IsPeerCompatible(data.guid) or not data.canShowdown then return end
            panel.open=not panel.open;H.Refresh()
        end)
        panel.showdown.selected=true
        local function Invite(best)
            local data=panel.data
            if not data or not root:IsShown() or folded or not panel.open then return end
            if data.preview then
                if ns.ShowdownUI.WidgetProjection() then ns.ShowdownUI.Preview("invite",best)end
                return
            end
            if not ns.ShowdownSession or not data.canShowdown then return end
            local ok,why=ns.ShowdownSession.Invite(data.guid,best)
            if not ok and ns.Feedback then ns.Feedback.Toast(H.PresentationText(why or "Showdown unavailable"),panel.showdown)end
        end
        panel.three=Action("Best of 3",177,70,145,25,function()Invite(3)end)
        panel.five=Action("Best of 5",177,98,145,25,function()Invite(5)end)
        surface=content
    end
    local panel=rematchPanel
    if not panel.data or panel.data.guid~=actions.guid then panel.open=false end
    panel.data=actions
    local menu=actions.showdown and (actions.preview or actions.canShowdown) and panel.open
    panel.heading:SetText(H.PresentationFormat("Previous opponent · %s",actions.name or H.PresentationText("Unknown")))
    panel.reason:SetText(H.PresentationText(actions.reason or ""))
    panel.showdown:SetShown(actions.showdown==true)
    panel.three:SetShown(menu==true);panel.five:SetShown(menu==true)
    Place(panel.rematch,actions.showdown and 14 or 84,41,actions.showdown and 145 or 168,25)
    Enable(panel.rematch,actions.canRematch)
    Enable(panel.showdown,actions.showdown and (actions.preview or actions.canShowdown))
    panel.rematch.label:SetText(H.PresentationText(actions.preview and "Rematch" or actions.ranked and "Rematch Ranked" or "Rematch Unranked"))
    local h=menu and 130 or 72
    panel.restY=base-14;Place(panel,0,panel.restY,WIDTH,h);panel:Show()
    return base+h
end
-- Familiar opponents share the existing adaptive height and history owner.
-- Only the compact derived index survives a paint; no peer lookup or polling.
function familiar.Lookup(guid)
    if not guid or Combat() or Settings.Get("duelHUDFamiliar")==false or ns.CompetitivePreview.IsActive() then return nil end
    if not familiar.index then
        local store=ns.CompetitiveStorage
        if not (ns.Rivalries and ns.Rivalries.FamiliarIndex and store and store.ReadLocalHistory and store.LocalRecordingEnabled and store.LocalRecordingEnabled()) then return nil end
        local ok,snapshot=pcall(store.ReadLocalHistory)
        familiar.indexKnown=ok and type(snapshot)=="table" and snapshot.scope=="LOCAL"
            and type(snapshot.character)=="string" and type(snapshot.history)=="table" or false
        familiar.index=familiar.indexKnown and ns.Rivalries.FamiliarIndex(snapshot) or {}
    end
    return familiar.index[guid]
end
function familiar.Layout(base,data)
    if not data then
        if familiar.panel then familiar.panel:Hide();familiar.panel.guid=nil end
        return base
    end
    if not familiar.panel then
        local p=CreateFrame("Frame",nil,content);familiar.panel=p
        surface=p
        Rect(18,0,300,1,.48,.32,.16,.85)
        p.heading=Label("FAMILIAR OPPONENT",11,C.pale,14,4,308,15)
        p.total=Label("",13,C.text,16,22,92,18)
        p.wins=Label("",13,{.46,.85,.44,1},116,22,92,18)
        p.losses=Label("",13,{1,.43,.38,1},216,22,104,18)
        p.last=Label("",10,C.muted,18,42,166,15,"LEFT")
        p.recent={}
        for i=1,5 do
            local x=201+(i-1)*23
            p.recent[i]={back=Rect(x,42,20,15,.20,.16,.10,1),label=Label("",10,C.text,x,42,20,15)}
        end
        p.link=Action("View Rivalry",90,62,156,22,function()
            if Combat() or folded or not root:IsShown() or not p:IsShown() or not p.guid or not snap or snap.state~="idle" then return end
            local id=Identity("target")
            if not id or id.guid~=p.guid or id.guid~=selectedTargetGuid then return end
            if ns.CompetitiveUI.OpenCurrentRivalry then ns.CompetitiveUI.OpenCurrentRivalry(id.guid) end
        end)
        surface=content
    end
    local p=familiar.panel
    p.guid=selectedTargetGuid
    p.heading:SetText(H.PresentationText("FAMILIAR OPPONENT"))
    p.total:SetText(H.PresentationFormat("%d Duels",data.total));p.wins:SetText(H.PresentationFormat("%d Wins",data.wins));p.losses:SetText(H.PresentationFormat("%d Losses",data.losses))
    local stamp=data.last
    local now=Plain(GetServerTime)
    local last=H.PresentationText("Last result: date unknown")
    if type(stamp)=="number" and type(now)=="number" and stamp>=1 and stamp<=now then
        local days=math.floor((now-stamp)/86400)
        last=days==0 and H.PresentationText("Last result: today") or days==1 and H.PresentationText("Last result: 1 day ago") or H.PresentationFormat("Last result: %d days ago",days)
    end
    p.last:SetText(last)
    for i,cell in ipairs(p.recent) do
        local result=data.recent[i]
        local won=result=="won"
        cell.label:SetText(result and H.PresentationText(won and "W" or "L") or "-")
        cell.label:SetTextColor(unpack(result and (won and {.55,.86,.48,1} or {1,.53,.45,1}) or C.muted))
        if result then if won then cell.back:SetColorTexture(.16,.29,.12,1) else cell.back:SetColorTexture(.36,.13,.10,1) end
        else cell.back:SetColorTexture(.20,.16,.10,1) end
    end
    Enable(p.link,p.guid~=nil)
    p.restY=base-14;Place(p,0,p.restY,WIDTH,90);p:Show()
    return base+90
end
-- Compact personal strip. No idle discovery, extra subscription or polling.
spectral.badge=ns.CompetitiveUI.CreateRankEmblem(content,46,false)
Place(spectral.badge,12,11,56,56)
spectral.personal=Label("",16,C.pale,75,7,90,21,"LEFT")
spectral.score=Label("",13,C.pale,166,7,42,21,"RIGHT")
spectral.headline=Label("",20,C.gold,34,32,268,25)
spectral.medal=spectral.Art(content,"OVERLAY","Artwork\\Landing\\LandingArenaCrest.png",136,-43,64,45)
spectral.aura=spectral.Art(participants,"BACKGROUND","Skin\\RankReveal\\Bloom.png",124,53,88,88)
spectral.aura:SetVertexColor(1,.54,.12,.43);spectral.aura:SetBlendMode("ADD")
spectral.center=spectral.Rim(participants,"ARTWORK",2,136,65,64)
spectral.cross=spectral.Art(participants,"ARTWORK","Artwork\\Landing\\LandingArenaCrest.png",150,84,36,26)
spectral.dismiss=Action("Dismiss",24,199,134,29,function()
    if not shownResult or not snap or snap.active or snap.challenge then return end
    shownResult=nil;H.Refresh()
end)
spectral.again=Action("Rematch",172,199,140,29,function()
    local r=shownResult
    if not r or not r.opponent or not snap or not snap.last or snap.last.id~=r.cycle
        or snap.state~="idle" or preview or folded or Combat() then return end
    local ok,why=H.RequestRematch(r.opponent.guid)
    if not ok and ns.Feedback then ns.Feedback.Toast(H.PresentationText(why or "Rematch unavailable"),spectral.again) end
end)
spectral.again.rematch=true;spectral.again.Paint()
-- Folded exploration uses the same personal summary and XP line, without
-- a second expanded body or a discovery subscription.
spectral.small=CreateFrame("Frame",nil,foldedTrim)
Place(spectral.small,0,0,230,FOLDED_HEIGHT)
spectral.small:EnableMouse(false)
spectral.small.emblem=ns.CompetitiveUI.CreateRankEmblem(spectral.small,35,false)
Place(spectral.small.emblem,15,3,35,35)
surface=spectral.small
spectral.small.name=Label("",13,C.pale,56,2,122,16,"LEFT")
spectral.small.points=Label("",12,C.pale,179,2,48,16,"RIGHT")
spectral.small.level=S.DuelLevelBar(spectral.small,true)
Place(spectral.small.level,56,18,171,21)
surface=content
function spectral.Personal(own,small)
    ReadRanks()
    local rank,rating=ns.OpponentDiscovery.ProjectLocalRank(rankView,rankSeason,own and own.guid,true,H.rankReadReason)
    local badge=small and small.emblem or spectral.badge
    local name=small and small.name or spectral.personal
    local points=small and small.points or spectral.score
    name:SetText(H.PresentationText(rank and rank.label or "Rank unknown"))
    points:SetText(rating and tostring(rating) or "")
    badge.Paint(rank);badge:SetShown(rank~=nil)
    if small then
        local enabled=Settings.Get("duelHUDLevels")~=false
        Place(name,56,enabled and 2 or 12,122,16)
        Place(points,179,enabled and 2 or 12,48,16)
        small.level:SetShown(enabled)
        if enabled then
            if not H.levelRead then H.level=ns.CompetitiveLifecycle.ReadDuelProgression();H.levelRead=H.level~=nil end
            small.level.Paint(H.level,171,21,false,true)
        end
    end
end
function spectral.Sides(kind)
    local active=kind=="active"
    local result=kind=="result"
    local browsing=not active and not result
    local selected=kind=="selected"
    for _,side in ipairs({me,other}) do
        side.crown:Hide()
        side.rating:SetShown(browsing)
        side.rank:SetShown(not active)
        side.overlay:SetShown(active)
        side.track:SetShown(not result)
        if side.level then side.level:Hide() end
        local x=side==me and 6 or 188
        local meta=selected and 151 or 146
        Place(side.name,x,selected and 128 or 126,142,20)
        Place(side.rank,x,meta,browsing and 80 or 142,17)
        Place(side.rating,x+84,meta,58,17)
        S.ConstrainText(side.rank,browsing and 80 or 142,17,8)
        local y=selected and 173 or browsing and 165 or 167
        Place(side.track,x+7,y,128,7)
        Place(side.hp,x+8,y+1,126,5)
        Place(side.trail,x+8,y+1,126,5)
        Place(side.overlay,browsing and x+80 or x,meta,browsing and 62 or 142,17)
        Place(side.click,x,68,142,selected and 112 or browsing and 104 or 107)
    end
    prestigeArt.versus:SetText("VS")
    prestigeArt.versus:SetShown(not active)
    spectral.cross:SetShown(active)
    prestigeArt.leftLine:SetColorTexture(.65,.88,1,.74)
    prestigeArt.rightLine:SetColorTexture(1,.66,.36,.78)
    Place(prestigeArt.leftLine,104,97,41,1)
    Place(prestigeArt.rightLine,191,97,41,1)
end
-- One bounded, noninteractive effect layer. A repaint, health update or
-- duplicate countdown cannot replay a collision or a victory celebration.
do
    local layer=CreateFrame("Frame",nil,content)
    layer:SetFrameLevel(root:GetFrameLevel()+10)
    Place(layer,0,0,WIDTH,HEIGHT);layer:EnableMouse(false);layer:Hide()
    local effects={}
    -- Mirror the existing blade art around the centre of the VS medallion.
    local blades={}
    for i=1,2 do
        local blade=spectral.Art(layer,"OVERLAY","Skin\\VersusBlade.tga",142,7,52,52)
        if i==2 then blade:SetTexCoord(1,0,0,1) end
        effects[i]=blade;blades[i]=blade
    end
    local function sprite(name)
        local t=spectral.Art(layer,"ARTWORK","Skin\\RankReveal\\"..name..".png",0,0,1,1)
        t:SetBlendMode("ADD");t:Hide()
        effects[#effects+1]=t
        return t
    end
    local bloom,ripple,ray=sprite("Bloom"),sprite("Ripple"),sprite("Bloom")
    local trails={}
    for i=1,2 do
        trails[i]={sprite("Bloom"),sprite("Bloom")}
        for _,t in ipairs(trails[i]) do
            if i==1 then t:SetVertexColor(.32,.78,1) else t:SetVertexColor(1,.43,.12) end
        end
    end
    local sparks={}
    for i=1,20 do
        local angle=i*2.399963
        local t=sprite("Glint")
        t:SetVertexColor(1,.61+.12*(i%4),.28)
        sparks[i]={t=t,x=math.cos(angle)*(50+(i*29)%99),y=math.sin(angle)*(26+(i*19)%53),size=6+(i*7)%11}
    end
    local function put(t,x,y,w,h,alpha)
        t:SetShown(alpha>.005)
        if alpha<=.005 then return end
        Place(t,x-w*.5,y-h*.5,w,h);t:SetAlpha(math.min(1,alpha))
    end
    function spectral.Stop()
        ns.Motion.Stop(layer);layer:Hide()
    end
    function spectral.Burst(event)
        spectral.Stop()
        if not content:IsVisible() or folded or Settings.Get("reduceMotion") or preview then return end
        for _,t in ipairs(effects) do t:Hide() end
        local prize=event=="won"
        local hit=event=="clash"
        local center=prize and -17 or hit and 33 or 70
        local start=prize and .17 or .38
        bloom:SetVertexColor(1,.69,.29);ripple:SetVertexColor(1,.81,.47);ray:SetVertexColor(1,.81,.54)
        layer:Show()
        ns.Motion.Value(layer,0,1,prize and 1.65 or hit and 1.2 or .92,function(_,p)
            if p>=1 or not content:IsVisible() or folded or Settings.Get("reduceMotion") then spectral.Stop();return end
            if not prize then
                local q=math.min(1,p/start)
                for i,pair in ipairs(trails) do
                    local sign=i==1 and -1 or 1
                    local x=168+sign*85*(1-q)
                    local y=center+sign*17*math.sin(math.pi*q)
                    local opacity=math.sin(math.pi*q)
                    put(pair[1],x,y,29,25,opacity)
                    put(pair[2],x+sign*13,y,62,5,opacity)
                end
            end
            if hit then
                local travel=math.min(1,p/start)
                local fade=math.max(0,math.min(1,(p-start-.07)/.26))
                local distance=5+75*(1-travel)^2
                for i,blade in ipairs(blades) do
                    local direction=i==1 and -1 or 1
                    if blade.SetRotation then blade:SetRotation(direction*(1-travel)*.56) end
                    put(blade,168+direction*distance,center+4-15*(1-travel),52,52,1-fade)
                end
            end
            if p<start then return end
            local q=(p-start)/(1-start)
            local fade=(1-q)^2
            local radius=32+(hit and 169 or 136)*(1-fade)
            put(bloom,168,center,127,99,fade^3)
            put(ray,168,center,304,13,fade^4)
            put(ripple,168,center,radius,radius,fade*.76)
            for _,s in ipairs(sparks) do
                put(s.t,168+s.x*(1-fade),center+s.y*(1-fade)+(prize and 96 or 20)*q*q,s.size,s.size,fade)
            end
        end,"Spectral Duel Widget",spectral.Stop)
    end
    function spectral.Cue()
        if not content:IsVisible() or not spectral.pending then return end
        local event=spectral.pending;spectral.pending=nil
        spectral.Burst(event)
    end
    content:HookScript("OnShow",spectral.Cue)
    content:HookScript("OnHide",spectral.Stop)
end
-- When only the warning height changes, keep the same target and header
-- in place and slide all lower rows together. No new animation driver.
function spectral.PositionActions(y)
    Place(prestigeArt.modeTrack,25,y+1,144,30)
    Place(modeRank,25,y+1,72,30);Place(modePractice,97,y+1,72,30)
    Place(challenge,176,y,135,32)
end
function spectral.MoveRow(f,dy)
    if f and f:IsShown() and f.restY then
        f:ClearAllPoints();f:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(f.restY+dy))
    end
end
function spectral.SlideRows(dy)
    dy=math.max(-spectral.extra,dy)
    spectral.PositionActions(spectral.actionY+dy)
    spectral.MoveRow(rematchPanel,dy)
    spectral.MoveRow(familiar.panel,dy)
    spectral.MoveRow(sessionPanel,dy)
    if ns.PreparationUI and ns.PreparationUI.Reveal then ns.PreparationUI.Reveal(spectral.extra+dy) end
    if math.abs(dy)<.01 then spectral.slide=nil end
end
local function Layout(kind,actions,familiarData,peerLocked)
    local selected=kind=="selected"
    local pending=kind=="pending" or kind=="incoming"
    local active=kind=="active"
    local result=kind=="result"
    local idle=kind=="idle"
    local browse=selected
    local level=H.level
    local adaptive=Settings.Get("duelHUDAdaptive")~=false
    if kind~=spectral.kind then spectral.Stop();spectral.pending=nil end
    if selected and selectedTargetGuid and (spectral.kind~=kind or spectral.target~=selectedTargetGuid) and not Combat() then
        spectral.pending="meet"
    elseif result and shownResult.outcome=="won" and spectral.reward~=shownResult.cycle then
        spectral.reward=shownResult.cycle;spectral.pending="won"
    end
    spectral.target=selectedTargetGuid
    spectral.kind=kind
    headerLayer:SetShown(not active)
    spectral.logo:SetShown(not idle);spectral.swords:SetShown(not idle)
    spectral.personal:SetShown(idle);spectral.score:SetShown(idle)
    spectral.badge:SetShown(idle)
    spectral.medal:SetShown(result and shownResult and shownResult.outcome=="won")
    spectral.headline:SetShown(result)
    if result then
        local color=shownResult.outcome=="won" and C.gold or shownResult.outcome=="lost" and {1,.42,.31} or C.pale
        spectral.headline:SetTextColor(unpack(color))
        spectral.headline:SetText(H.PresentationText(shownResult.text))
    end
    spectral.lastCaption=nil
    if not result then spectral.caption=nil end
    local locked=not level or not level.meetsUnlockLevel
    local levels=Settings.Get("duelHUDLevels")~=false
    local showLevels=levels and (idle and snap.state~="unavailable" or selected and locked)
    local offset=selected and locked and (levels and 58 or 25) or 0
    local base=HEIGHTS[kind]+offset
    H.gainOverBar=selected
    H.levelBar:SetShown(showLevels)
    H.lockHint:Hide()
    if showLevels then
        local w,h=idle and 234 or 280,locked and (idle and 43 or 50) or 31
        Place(H.levelBar,idle and 75 or 28,idle and (locked and 30 or 34) or 165,w,h)
        H.levelBar.Paint(level,w,h,false)
        if not preview then H.UpdateGain(level) end
    else
        H.ClearGain()
        if not levels then H.lastXP=nil end
        if locked and (selected or idle) then
            Place(H.lockHint,idle and 75 or 14,idle and 53 or 165,idle and 234 or 308,18)
            H.lockHint:SetText(H.PresentationText(level and "Ranked unlocks at Duel Level 3" or "Duel Level unavailable"))
            H.lockHint:Show()
        end
    end
    modeRank:SetShown(browse);modePractice:SetShown(browse)
    prestigeArt.modeTrack:SetShown(browse)
    modeRank.lock:SetShown(peerLocked==true or level~=nil and not level.meetsUnlockLevel)
    modeRank.label:ClearAllPoints()
    modeRank.label:SetPoint("LEFT",modeRank,"LEFT",modeRank.lock:IsShown() and 19 or 4,0)
    modeRank.label:SetPoint("RIGHT",modeRank,"RIGHT",-4,0)
    S.ConstrainText(modeRank.label,modeRank.lock:IsShown() and 49 or 64,24,8)
    participants:SetShown(not idle)
    spectral.Sides(kind)
    Place(participants,0,active and -64 or result and -3 or selected and -27 or -32,WIDTH,HEIGHT)
    timerGroup:SetShown(active or result)
    prestigeArt.leftBlade:SetShown(result);prestigeArt.rightBlade:SetShown(result)
    Place(timerGroup,0,0,WIDTH,HEIGHT)
    Place(timer,active and 172 or 130,active and 116 or 164,active and 57 or 76,17)
    S.ConstrainText(timer,active and 57 or 76,17,10)
    Place(prestigeArt.leftBlade,76,164,45,14);Place(prestigeArt.rightBlade,215,164,45,14)
    challenge:SetShown(selected)
    forfeit:SetShown(kind=="pending" or active)
    note:SetShown(not idle and not active)
    timer:Show()
    state:SetShown(not result and (not idle or not levels or snap.state=="unavailable"))
    Place(state,active and 8 or selected and 12 or idle and 75 or 10,selected and 165+offset or idle and 32 or active and 116 or 159,
        active and 159 or selected and 133 or idle and 234 or WIDTH-20,18)
    S.ConstrainText(state,active and 157 or selected and 131 or idle and 232 or WIDTH-22,18,8)
    Place(note,selected and 149 or 16,selected and 166+offset or pending and 177 or 180,selected and 175 or WIDTH-32,15)
    S.ConstrainText(note,selected and 173 or WIDTH-34,15,8)
    Place(forfeit,active and 235 or 106,active and 114 or 193,active and 88 or 124,25)
    S.ConstrainText(forfeit.label,active and 78 or 114,21,8)
    spectral.dismiss:SetShown(result)
    local rematch=result and shownResult and shownResult.opponent and shownResult.outcome
        and ns.Showdown and ns.Showdown.GetRematchState and ns.Showdown.GetRematchState(snap)
    local offer=rematch and rematch.guid==shownResult.opponent.guid and rematch.canRematch
    if offer then
        spectral.again.label:SetText(H.PresentationText(rematch.ranked and "Rematch Ranked" or "Rematch Unranked"))
    end
    spectral.again:SetShown(offer==true)
    Place(spectral.dismiss,offer and 24 or 101,199,134,29)
    local prep=ns.DuelPreparation
    local prepUI=ns.PreparationUI
    local extra=0
    if prep and prepUI then
        if (idle or selected and visibility.expanded) and not preview and not (actions and actions.preview) and not Combat() and prep.BeginRecovery then prep.BeginRecovery()end
        local allowed=(selected or idle and prep.Mode()~=nil) and not preview and not (actions and actions.preview) and not Combat() and prep.Safe()
        extra=prepUI.Layout(root,content,kind,offset+(selected and 189 or 74),allowed)
        if allowed and (selected or idle) then base=base+extra end
    end
    if selected then
        local y=194+offset+extra
        spectral.actionY=y
        spectral.PositionActions(y)
        S.ConstrainText(modePractice.label,64,26,8)
        S.ConstrainText(challenge.label,86,27,9)
    end
    if not adaptive then base=math.max(base,340) end
    base=LayoutRematch(base,actions)
    base=familiar.Layout(base,selected and familiarData or nil)
    local show=not preview and not (actions and actions.preview) and (idle or selected)
    spectral.stats:SetShown(show)
    Place(spectral.stats,199,6,36,22)
    local details=show and Settings.Get("duelHUDSessionStats")==true
    spectral.stats:SetAlpha(details and 1 or .58)
    sessionPanel:SetShown(details)
    local sessionHeight=details and 104 or 0
    if details then
        sessionPanel.restY=base-10;Place(sessionPanel,0,sessionPanel.restY,WIDTH,sessionHeight)
        PaintSession()
    end
    local objectiveExtra=ns.ObjectiveUI and ns.ObjectiveUI.Layout(content,WIDTH,base-10+sessionHeight,
        (kind=="idle" or kind=="selected") and not preview and not (actions and actions.preview)
        and not Combat() and not tournamentActive and not tournamentSuspended) or 0
    local total=base+sessionHeight+objectiveExtra
    if not selected or not selectedTargetGuid or spectral.layoutTarget~=selectedTargetGuid or not adaptive or objectiveExtra>0 then
        spectral.slide=nil
    elseif total~=layoutHeight then
        spectral.slide=spectral.extra and extra~=spectral.extra and total-layoutHeight==extra-spectral.extra
            and math.abs(root:GetHeight()-total)<=math.max(extra,spectral.extra)
    end
    spectral.layoutTarget=selected and selectedTargetGuid or nil
    spectral.extra=extra
    Resize(base+sessionHeight+objectiveExtra,adaptive and kind=="idle")
    spectral.Cue()
    AlignPreparation()
end
function prestigeArt.Pending(requested,agreement)
    local c=snap.challenge
    if c.kind=="death_duel" then return "Death duel - excluded" end
    local outgoing=c.direction=="outgoing"
    if outgoing and not c.requestConfirmed then return "Checking request" end
    if requested=="Ranked" then return outgoing and "Ranked challenge sent" or "Incoming Ranked Duel" end
    if requested=="Unranked" then return outgoing and "Unranked challenge sent" or "Incoming Unranked Duel" end
    return not outgoing and c.kind=="standard" and H.InviteFallback(c,agreement) or "Challenge pending"
end
-- A passive score strip. Folding never requests a peer reply, opens a
-- profile, or keeps the expanded controls alive underneath the strip.
do
    local strip=CreateFrame("Frame",nil,foldedTrim)
    Place(strip,0,41,WIDTH,65);strip:EnableMouse(false);strip:Hide()
    surface=strip
    Rect(16,0,304,1,.65,.42,.18,.52)
    local function Player(enemy)
        local x=enemy and 185 or 15
        local ix=enemy and x+108 or x+2
        local tx=enemy and x or x+36
        local side={name=Label("",13,C.pale,tx,4,100,18,enemy and "RIGHT" or "LEFT")}
        local halo=spectral.Art(strip,"BACKGROUND","Skin\\RankReveal\\Bloom.png",ix-22,-12,70,70)
        halo:SetVertexColor(enemy and 1 or .15,enemy and .38 or .66,enemy and .12 or 1,.45)
        halo:SetBlendMode("ADD")
        side.icon=strip:CreateTexture(nil,"ARTWORK");Place(side.icon,ix,8,26,26)
        Artwork(enemy and "enemyRing" or "playerRing",ix-4,4,34,34,"BORDER")
        spectral.Rim(strip,"OVERLAY",3,ix-19,-11,64)
        Rect(tx,24,100,12,.06,.12,.06,1)
        side.hp=CreateFrame("StatusBar",nil,strip);Place(side.hp,tx,24,100,12)
        side.hp:SetStatusBarTexture(HEALTH_FILL);side.hp:SetStatusBarColor(1,1,1)
        -- The native fill is hidden when health cannot be read. Keep its
        -- label on a sibling so that Unavailable stays visible.
        local overlay=CreateFrame("Frame",nil,strip)
        Place(overlay,tx,23,100,14);overlay:SetFrameLevel(side.hp:GetFrameLevel()+1)
        side.hpText=S.Text(overlay,"",11,{1,1,1,1})
        side.hpText:SetAllPoints(overlay);side.hpText:SetJustifyH("CENTER")
        side.hpText:SetWordWrap(false)
        return side
    end
    strip.me,strip.other=Player(false),Player(true)
    strip.timer=Label("VS",13,C.gold,151,9,34,23)
    strip.status=Label("",12,C.pale,12,40,312,17)
    prestigeArt.strip=strip
    surface=content
    local function Face(side,id,unit,own)
        local v=id and (id.metadata or id)
        side.name:SetText(id and (v.name or id.display or id.fullName) or H.PresentationText(own and "You" or "No target"))
        prestigeArt.Portrait(side,v and v.class)
        Health(side,unit)
    end
    function prestigeArt.Compact(own,id,engaged)
        if shownResult and not engaged then id=shownResult.opponent end
        local show=not not (engaged or id or shownResult)
        local height=show and 110 or FOLDED_HEIGHT
        strip:SetShown(show)
        spectral.small:SetShown(not show)
        spectral.swords:SetShown(show);spectral.logo:SetShown(show)
        if not show then spectral.Personal(own,spectral.small) end
        if foldedTrim:GetHeight()~=height or root:GetHeight()~=height then
            prestigeArt.foldShell.Layout(height)
            foldedTrim:SetHeight(height);root:SetHeight(height)
            if ns.Notifications then ns.Notifications.Reanchor(true) end
        end
        if not show then return end
        Face(strip.me,own,"player",true)
        Face(strip.other,id,MatchUnit(id),false)
        if snap.active then return end
        strip.timer:SetText("VS")
        if snap.challenge then
            local mode=ns.CompetitiveLifecycle.GetChallengeMode and ns.CompetitiveLifecycle.GetChallengeMode()
            strip.status:SetText(H.PresentationText(prestigeArt.Pending(mode,ns.CompetitiveLifecycle.GetSnapshot())))
        elseif shownResult then strip.status:SetText(H.PresentationText(shownResult.text))
        else
            local record=Settings.Get("duelHUDFamiliar")~=false and H.CachedConfrontationHistory(id.guid)
            strip.status:SetText(record and (H.PresentationFormat("%d Wins",record.wins).."  ·  "..H.PresentationFormat("%d Losses",record.losses))
                or H.PresentationText("Unfold window"))
        end
    end
end
function spectral.Rewards()
    if not shownResult or not spectral.caption then return end
    local owner=ns.DuelResult
    local xp=owner and owner.GetWidgetXP and owner.GetWidgetXP(shownResult.cycle)
    if xp then shownResult.xp=xp else xp=shownResult.xp end
    if spectral.caption==spectral.lastCaption and spectral.xp==xp and spectral.lastCycle==shownResult.cycle then return end
    spectral.lastCaption,spectral.xp,spectral.lastCycle=spectral.caption,xp,shownResult.cycle
    note:SetText(xp and Settings.Get("duelHUDLevels")~=false and
        spectral.caption.."   ·   "..H.PresentationFormat("+%d Duel XP",xp) or spectral.caption)
end
local function Tick()
    if preview then return end
    local now=Now()
    if not now then return end
    if snap and snap.active then
        local state=folded and prestigeArt.strip.status or state
        local timer=folded and prestigeArt.strip.timer or timer
        local remaining=countdownUntil and countdownUntil-now
        if remaining and remaining<=0 and spectral.clash~=activeID then
            spectral.clash=activeID
            if not folded and remaining>-.5 and snap.state~="finishing" then spectral.Burst("clash") end
        end
        if not folded then
            local counting=remaining and remaining>0
            spectral.cross:SetShown(not counting)
            timer:SetShown(not counting)
            prestigeArt.versus:SetShown(counting==true)
            if counting then prestigeArt.versus:SetText(tostring(math.ceil(remaining))) end
        end
        local agreement=ns.CompetitiveLifecycle.GetSnapshot()
        local mode=agreement.duelMode
        local ranked=mode=="Ranked candidate"
        local agreed=ranked and agreement.duelReason=="candidate" and agreement.peerState=="accepted"
        if snap.state=="finishing" then SetReactiveAccent("active")
        elseif remaining and remaining>0 then SetReactiveAccent(agreed and "rankedCountdown" or "countdown")
        elseif not countdownUntil and agreed and snap.state=="accepted" then SetReactiveAccent("ranked")
        else SetReactiveAccent("active") end
        local failed=agreement.requestedMode=="Ranked" and mode=="Unranked"
        local label=ranked and "Ranked duel" or failed and "Unranked this time" or mode=="Unranked" and "Unranked duel" or "Duel in progress"
        if snap.state=="finishing" then state:SetText(H.PresentationText("Awaiting observed result"))
        elseif remaining and remaining>0 then state:SetText(H.PresentationText(ranked and "Ranked countdown" or failed and "Unranked this time" or "Duel countdown"))
        else state:SetText(H.PresentationText(label)) end
        timer:SetText(remaining and remaining>0 and tostring(math.ceil(remaining)) or TimeText(remaining and -remaining))
    elseif shownResult then
        if H.ResultExpired(shownResult,now) then shownResult=nil;H.Refresh()
        elseif not folded then spectral.Rewards() end
    end
end
-- Notifications have their own UIParent frame, not the HUD's alpha.
function H.ApplyOpacity(hovered)
    local engaged=snap and (snap.active or snap.challenge)
    local over=hovered==true or Plain(root.IsMouseOver,root)==true
    local opacity=Settings.Get("duelHUDOpacity") or 1
    root:SetAlpha((over or dragging or engaged or shownResult or preview) and 1 or opacity)
end
local hoverGeneration=0
local function Enter()
    hoverGeneration=hoverGeneration+1;H.ApplyOpacity(true)
end
local function Leave()
    hoverGeneration=hoverGeneration+1
    local generation=hoverGeneration
    local function Apply()
        if generation==hoverGeneration and root:IsShown() then H.ApplyOpacity() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0,Apply) else Apply() end
end
for _,f in ipairs({root,header,gear,foldButton,close,spectral.stats,modeRank,modePractice,challenge,forfeit,me.click,other.click,sessionPanel.toggle}) do
    f:HookScript("OnEnter",Enter);f:HookScript("OnLeave",Leave)
end
-- Read Blizzard's invite only. This label has no mouse input and never
-- changes the popup's position, buttons, scripts or acceptance behavior.
do
    local badge=CreateFrame("Frame",nil,UIParent)
    badge:Hide();badge:EnableMouse(false);badge:SetFrameStrata("DIALOG");badge:SetSize(284,34)
    H.requestBadge=badge
    local rim=badge:CreateTexture(nil,"BACKGROUND")
    rim:SetAllPoints()
    local body=badge:CreateTexture(nil,"BORDER")
    body:SetPoint("TOPLEFT",1,-1);body:SetPoint("BOTTOMRIGHT",-1,1)
    local label=S.Text(badge,"",15,C.pale)
    label:SetPoint("CENTER");label:SetWidth(274);label:SetJustifyH("CENTER")
    function H.InviteFallback(request,state)
        if state.peerState=="settling" or state.state=="pending" then return "Previous result pending" end
        local now=Now()
        if now and request.time and now-request.time>=8 and state.peerState~="challenge" then
            return "Incoming Unranked Duel"
        end
        return "Checking opponent..."
    end
    function H.RefreshInvite()
        local request=not preview and snap and snap.challenge
        if Settings.Get("showDuelInvite")==false or not request or request.direction~="incoming" or request.kind~="standard" or request.duelMode then badge:Hide();return end
        local popup=Plain(StaticPopup_FindVisible,"DUEL_REQUESTED")
        if not popup then
            for i=1,4 do
                local f=_G["StaticPopup"..i]
                if f and Plain(function()return f.which end)=="DUEL_REQUESTED" and Plain(f.IsShown,f) then popup=f;break end
            end
        end
        if (type(popup)~="table" and type(popup)~="userdata") or not Plain(popup.IsShown,popup) then badge:Hide();return end
        local owner=ns.CompetitiveLifecycle
        local mode=owner.GetChallengeMode and owner.GetChallengeMode()
        local state=owner.GetSnapshot()
        local ranked=mode=="Ranked" and state.state~="unranked"
        local title=ranked and (state.peerState=="ready" and "Ranked ready" or "Waiting for Ranked")
            or mode=="Unranked" and "Incoming Unranked Duel"
            or mode=="Ranked" and "Ranked was not confirmed" or H.InviteFallback(request,state)
        if ranked then
            rim:SetColorTexture(1,.7,.21,1);body:SetColorTexture(.16,.075,.025,.97)
            label:SetTextColor(1,.84,.42)
        else
            rim:SetColorTexture(.48,.45,.39,.92);body:SetColorTexture(.045,.044,.05,.97)
            label:SetTextColor(.9,.89,.83)
        end
        label:SetText(H.PresentationText(title))
        if not badge:IsShown() or badge.popup~=popup then
            badge:ClearAllPoints()
            if not pcall(badge.SetPoint,badge,"TOP",popup,"BOTTOM",0,-5) then badge:Hide();return end
            badge.popup=popup;badge:Show()
        end
    end
end
local lastRange,lastRangeReason
local function Paint()
    if not root:IsShown() or not snap then return end
    H.ApplyOpacity();H.RefreshInvite()
    if folded then ns.OpponentDiscovery.SetRenewalTarget(nil) end
    note:SetTextColor(unpack(C.muted))
    if preview and not folded then
        ns.OpponentDiscovery.SetRenewalTarget(nil)
        rankHelp="Visual preview only";modeRank.rankAvailable=false
        SetReactiveAccent("active")
        selectedTargetGuid=nil;Layout("active")
        modeRank.selected=true;modePractice.selected=false
        state:SetText(H.PresentationText("Ranked duel"));timer:SetText("00:32")
        PreviewSide(me,"Handi","PRIEST",{name="Contender",division=2,label="Contender II"},1660,76)
        PreviewSide(other,"Thornblade","MAGE",{name="Veteran",division=3,label="Veteran III"},1925,43)
        challenge.label:SetText(H.PresentationText("Challenge"))
        note:SetText("")
        Enable(challenge,false);Enable(forfeit,false);Enable(modeRank,false);Enable(modePractice,false)
        return
    end
    local sample=not folded and ns.ShowdownUI and ns.ShowdownUI.WidgetProjection()
    if sample then
        ns.OpponentDiscovery.SetRenewalTarget(nil)
        rankHelp="Visual preview only";modeRank.rankAvailable=false
        SetReactiveAccent("idle")
        selectedTargetGuid=nil;Layout("selected",sample)
        state:SetText(H.PresentationText("Previous duel · Victory"))
        PreviewSide(me,"Handi","PRIEST",{name="Contender",division=2,label="No active rank"},0,100)
        PreviewSide(other,"Gåsens","WARRIOR",{name="Contender",division=2,label="Rank unknown"},0,100)
        me.rating:SetText("");other.rating:SetText("")
        modeRank.selected=false;modePractice.selected=true
        note:SetText("")
        Enable(challenge,false);Enable(forfeit,false);Enable(modeRank,false);Enable(modePractice,false)
        return
    end
    local self=Identity("player")
    local engaged=snap.active or snap.challenge
    local target=not engaged and Identity("target") or nil
    if target and (not self or target.guid==self.guid) then target=nil end
    -- Native cursor challenges sometimes supply no usable unit. Freeze a
    -- display-only target for this attempt. Never publish it to discovery,
    -- results, XP or matchmaking, or follow a target switch during combat.
    if not engaged or engaged.opponent or engaged.direction=="incoming" then H.nativeView=nil
    elseif not H.nativeView or (engaged.id and H.nativeView.id and engaged.id~=H.nativeView.id) then
        local visible=Identity("target")
        H.nativeView={id=engaged.id,unit=self and visible and visible.guid~=self.guid and visible or nil}
    else H.nativeView.id=engaged.id end
    local opponent=engaged and engaged.opponent or target
    local display=opponent or H.nativeView and H.nativeView.unit
    local now=Now()
    if shownResult and now and H.ResultExpired(shownResult,now) then shownResult=nil;H.ApplyOpacity() end
    if folded then
        selectedTargetGuid=nil
        prestigeArt.Compact(self,display,engaged)
        if snap.active then Tick() end
        return
    end
    local outgoing=snap.challenge and snap.challenge.direction=="outgoing"
    local kind=snap.active and "active" or snap.challenge and (outgoing and "pending" or "incoming") or shownResult and "result" or snap.state=="idle" and target and "selected" or "idle"
    if kind~="active" then
        local result=kind=="result" and shownResult and shownResult.outcome
        SetReactiveAccent(kind=="incoming" and "incoming" or kind=="pending" and "pending"
            or result=="won" and "victory" or result=="lost" and "defeat" or "idle")
    end
    selectedTargetGuid=kind=="selected" and target.guid or nil
    ns.OpponentDiscovery.SetRenewalTarget(not Combat() and selectedTargetGuid and
        (not ns.DuelDetection.GetAliveAvailability or ns.DuelDetection.GetAliveAvailability(selectedTargetGuid)==true) and selectedTargetGuid or nil)
    local actions=kind=="selected" and ns.Showdown and ns.Showdown.GetRematchState(snap)
    local canRank,why,_,level=ns.CompetitiveLifecycle.RankedAvailability(opponent and opponent.guid)
    if level or not H.levelRead then
        H.level=level or ns.CompetitiveLifecycle.ReadDuelProgression()
        H.levelRead=H.level~=nil
    end
    local peerLocked=kind=="selected" and (why=="Opponent needs Duel Level 3" or why=="Opponent progression unavailable")
    Layout(kind,actions,kind=="selected" and familiar.Lookup(selectedTargetGuid) or nil,peerLocked)
    if kind=="idle" then spectral.Personal(self) end
    if kind=="result" then
        ReadRanks()
        PaintSide(me,self,nil,true)
        PaintSide(other,shownResult.opponent,nil,false)
    elseif kind=="selected" or engaged then
        ReadRanks()
        PaintSide(me,self,"player",true)
        PaintSide(other,display,engaged and MatchUnit(display) or not engaged and target and "target" or nil,false)
        if display and not opponent then other.profile=false;other.click:SetEnabled(false) end
    end
    local intent=Settings.Get("practiceDuels")==true
    local idle=snap.state=="idle"
    local unlocked=H.level and H.level.meetsUnlockLevel==true
    if not unlocked then
        canRank=false
        why=H.level and "Ranked unlocks at Duel Level 3" or "Duel Level unavailable"
    end
    rankHelp=why;modeRank.rankAvailable=canRank==true
    local liveMode=ns.CompetitiveLifecycle.GetDuelMode()
    local effectiveRank=idle and canRank and not intent or not idle and liveMode=="Ranked candidate"
    -- A locked target temporarily shows Unranked without changing the saved preference.
    local selectedRank=effectiveRank
    modeRank.selected=selectedRank==true;modePractice.selected=not selectedRank
    local canChoose=kind=="selected" and not Combat() and not ns.CompetitivePreview.IsActive()
    Enable(modeRank,canChoose and unlocked and canRank);Enable(modePractice,canChoose)
    challenge.ranked=effectiveRank==true
    challenge.label:SetText(H.PresentationText("Challenge"))
    lastRange,lastRangeReason=nil,nil
    if kind=="selected" and opponent and self and opponent.guid~=self.guid then
        lastRange,lastRangeReason=ns.DuelDetection.GetChallengeAvailability(opponent.guid)
    end
    local seriesBusy=ns.ShowdownSession and ns.ShowdownSession.IsEngaged()
    Enable(challenge,kind=="selected" and not seriesBusy and not Combat() and lastRange==true and
        type(StartDuel)=="function" and not ns.CompetitivePreview.IsActive())
    forfeit.label:SetText(H.PresentationText(outgoing and (snap.challenge.requestConfirmed and "Cancel Request" or "Dismiss") or "Forfeit"))
    Enable(forfeit,not ns.CompetitivePreview.IsActive() and
        ((snap.active~=nil and snap.state~="finishing" and type(ForfeitDuel)=="function")
        or (outgoing and (not snap.challenge.requestConfirmed or (not Combat() and type(CancelDuel)=="function")))) or false)
    if snap.active then
        Tick()
    elseif snap.challenge then
        local outgoing=snap.challenge.direction=="outgoing"
        local lifecycle=ns.CompetitiveLifecycle
        local requested=lifecycle.GetChallengeMode and lifecycle.GetChallengeMode()
        local agreement=lifecycle.GetSnapshot()
        state:SetText(H.PresentationText(prestigeArt.Pending(requested,agreement)))
        timer:SetText("00:00")
        note:SetText(H.PresentationText(outgoing and not snap.challenge.requestConfirmed and "Waiting for client confirmation" or
            requested=="Ranked" and agreement.state=="unranked" and "Ranked was not confirmed" or
            requested=="Ranked" and (agreement.peerState=="ready" and "Ranked ready" or "Waiting for Ranked") or "Waiting for Blizzard countdown"))
    elseif shownResult then
        timer:SetText(shownResult.duration)
        local lifecycle=ns.CompetitiveLifecycle
        local mode=lifecycle and lifecycle.GetRematchMode and lifecycle.GetRematchMode(shownResult.cycle)
        local requested=lifecycle and lifecycle.GetLastRequestedMode and lifecycle.GetLastRequestedMode(shownResult.cycle)
        local ratingState,delta
        if lifecycle and lifecycle.GetResultRating then ratingState,delta=lifecycle.GetResultRating(shownResult.cycle) end
        spectral.caption=ratingState=="placement" and H.PresentationText("Placement") or ratingState=="confirmed" and H.PresentationFormat("%+d Rating",delta)
            or H.PresentationText((mode=="unranked" or ratingState=="unranked") and (requested=="Ranked" and "Ranked was not confirmed" or "Unranked duel")
                or ratingState=="pending" and "Confirming result..." or shownResult.rating)
        spectral.Rewards()
    elseif seriesBusy then
        state:SetText(H.PresentationText("Showdown active"));timer:SetText("00:00");note:SetText(H.PresentationText("Use the Showdown controls"))
    else
        local refusal=snap.reason=="request_not_confirmed" or snap.reason=="request_dismissed"
        local readyText=snap.reason=="request_refused" and "Challenge refused by game" or refusal and "Previous request not confirmed" or "Ready to challenge"
        state:SetText(H.PresentationText(snap.state=="unavailable" and "Duel detection unavailable" or
            kind=="selected" and (lastRange==true and readyText or lastRangeReason or "Range unavailable") or "Select a player to duel"))
        timer:SetText("00:00")
        if kind=="selected" then
            local text,color=OpponentStatus(selectedTargetGuid,canRank,why,intent)
            note:SetTextColor(unpack(color));note:SetText(text)
        else note:SetText("") end
    end
end
local function SetProfiledUpdate(fn)
    if ns.PerformanceInspector then return ns.PerformanceInspector.Bind(root,"OnUpdate","Duel Widget",fn) end
    return root:SetScript("OnUpdate",fn)
end
local function UpdateDriver()
    local incoming=snap and snap.challenge and snap.challenge.direction=="incoming"
    if (folded and not incoming and not (snap and snap.active or shownResult)) or not root:IsShown() then SetProfiledUpdate(nil);H.elapsed=0;return end
    -- Range changes while moving without a target-change event. A lightweight
    -- probe only while visible, idle and targeting another player; no full
    -- refresh unless the range state changes.
    local id=not folded and not preview and snap and snap.state=="idle" and Identity("target")
    local me=id and Identity("player")
    local checkRange=id and me and id.guid~=me.guid and not shownResult and not Combat()
    SetProfiledUpdate(not preview and snap and (snap.active or shownResult or checkRange or incoming) and function(_,dt)
        H.elapsed=(H.elapsed or 0)+dt
        if H.elapsed<.25 then return end
        H.elapsed=0
        if incoming then H.RefreshInvite() end
        if snap.active or shownResult then Tick() end
        if snap.state=="idle" and selectedTargetGuid and not Combat() then
            local v,why=ns.DuelDetection.GetChallengeAvailability()
            if v~=lastRange or why~=lastRangeReason then Paint() end
        end
    end or nil)
end
local retryTimer
local function CancelProbeRetry()
    if retryTimer then retryTimer:Cancel();retryTimer=nil end
end
function H.SyncAutoFold(s)
    local enabled=Settings.Get("duelHUDAutoExpand")==true
    if not enabled and not visibility.expanded and not visibility.override then return end
    local engaged=s and (s.active or s.challenge)
    local hold=shownResult~=nil
    if not engaged and (visibility.expanded or visibility.override) then
        local prep=ns.DuelPreparation
        hold=hold or (ns.ShowdownSession and ns.ShowdownSession.IsEngaged())
            or (prep and ((prep.Mode and prep.Mode()=="recovery") or (prep.RecoveryWanted and prep.RecoveryWanted()))) or false
    end
    local want,expanded,override=H.ResolveAutoFold(Settings.Get("duelHUDFolded"),enabled,engaged,hold,visibility.expanded,visibility.override)
    visibility.expanded,visibility.override=expanded,override
    if want~=folded then H.Fold(want,false,true) end
end
local function Receive(s)
    snap=s
    if s.active or s.challenge or s.state~="idle" then
        CancelProbeRetry()
        preview=false
    end
    if s.active then
        if activeID~=s.active.id then
            activeID=s.active.id;acceptedAt=s.active.acceptedAt
            countdownUntil=nil;shownResult=nil
        end
        -- Use the detector's observed countdown event timestamps, never
        -- restart the countdown on a repaint, unfold or health event.
        if type(s.active.countdown)=="number" then
            local observedAt
            for i=#(s.trace or {}),1,-1 do
                local e=s.trace[i]
                if e.cycle==activeID and e.reason=="countdown_observed" and type(e.time)=="number" then
                    observedAt=e.time;break
                end
            end
            observedAt=observedAt or acceptedAt
            if type(observedAt)=="number" then
                local finish=observedAt+s.active.countdown
                if not countdownUntil or finish<countdownUntil then countdownUntil=finish end
            end
        end
    elseif activeID then
        if s.last and s.last.id==activeID and Now() then
            local labels={won="Victory",lost="Defeat",fled="You retreated",they_fled="Opponent retreated",unknown="Result unknown"}
            local confirmed=s.last.reason=="matching_result_and_finish" and s.last.outcomeObserved==true
                and s.last.finishObserved==true and s.last.resultObserved==true and s.last.conflict==false
            shownResult={text=confirmed and (labels[s.last.outcome] or "Result unknown") or "Result unknown",opponent=s.last.opponent,
                duration=TimeText(type(s.last.endedAt)=="number" and countdownUntil and s.last.endedAt-countdownUntil or nil),
                rating="Rating not confirmed",cycle=s.last.id,untilTime=Now()+6,outcome=confirmed and s.last.outcome or nil}
        end
        activeID,acceptedAt,countdownUntil=nil,nil,nil
    end
    if s.challenge then shownResult=nil end
    H.SyncAutoFold(s)
    Paint()
    -- A recovery scan may finish synchronously without a change callback.
    if visibility.expanded and not s.active and not s.challenge then H.SyncAutoFold(s) end
    UpdateDriver()
    if not switchingAnchor and Settings.Get("duelHUDHideCombat")==true and Plain(InCombatLockdown)==true
        and not s.active and not s.challenge and not (ns.ShowdownSession and ns.ShowdownSession.IsEngaged()) then
        H.ScheduleTournamentRefresh()
    end
    if tournamentSuspended and not switchingAnchor and s.state=="idle" and not s.active and not s.challenge and not Combat() then
        H.ScheduleTournamentRefresh()
    end
end
function H.IsTournamentHUDActive() return tournamentActive end
function H.IsSwitchingNotificationAnchor() return switchingAnchor end
function H.GetNotificationAnchor()
    return tournamentActive and ns.TournamentHUD.Frame() or root
end
function H.GetNotificationScale() return root:GetScale() end
function H.GetRegularNotificationAnchor() return root end
function H.ScheduleTournamentRefresh()
    if tournamentRetry or not C_Timer or not C_Timer.NewTimer then return end
    tournamentRetry=C_Timer.NewTimer(0,function()
        tournamentRetry=nil;H.Refresh()
    end)
end
-- Preview the current visible widget footprint using the same anchor format
-- and scale units as ApplyPosition. Do not guess hidden or tournament sizes.
function H.FitRecoveryPosition(x,y,format)
    if dragging or tournamentActive or not root:IsShown() then return end
    local point=Settings.Get("duelHUDGrowUp")==true and "BOTTOM" or "TOP"
    if point~=(format or "TOP") then return end
    local ratio=UIParent:GetEffectiveScale()/root:GetEffectiveScale()
    local w,h=UIParent:GetWidth()*ratio,UIParent:GetHeight()*ratio
    local rw,rh=root:GetWidth(),root:GetHeight()
    if w<=0 or h<=0 or rw>w or rh>h then return end
    local px,py=w*x,h*y+(format and 0 or HEIGHT/2)
    local nx=math.max(rw/2,math.min(w-rw/2,px))
    local ny=point=="TOP" and math.max(rh,math.min(h,py)) or math.max(0,math.min(h-rh,py))
    if math.abs(nx-px)<.01 and math.abs(ny-py)<.01 then return x,y,format end
    return nx/w,ny/h,point
end
function H.ApplyPosition()
    if dragging then return end
    local x,y,format=Settings.GetDuelHUDPosition()
    local ratio=UIParent:GetEffectiveScale()/root:GetEffectiveScale()
    local w,h=UIParent:GetWidth()*ratio,UIParent:GetHeight()*ratio
    if w<=0 or h<=0 then return end
    local point=Settings.Get("duelHUDGrowUp")==true and "BOTTOM" or "TOP"
    local oldPoint=format or "TOP"
    local px,py=w*x,h*y+(format and 0 or HEIGHT/2)
    if point~=oldPoint then
        -- Re-pin at the opposite edge of the CURRENT visible rectangle.
        -- Do not flip the contents or move the window when changing modes.
        local height=root:GetHeight()
        local cx,cy
        if root:IsShown() and H.positionAnchor==oldPoint then cx,cy=root:GetCenter() end
        if cx and cy then px=cx;py=cy+(point=="TOP" and height/2 or -height/2)
        else py=py+(point=="TOP" and height or -height) end
        px=math.max(0,math.min(w,px));py=math.max(0,math.min(h,py))
        format=point
        Settings.SetDuelHUDPosition(px/w,py/h,format)
    end
    root:ClearAllPoints()
    root:SetPoint(point,UIParent,"BOTTOMLEFT",px,py)
    H.positionAnchor,H.positionFormat=point,format
    if ns.Notifications then ns.Notifications.Reanchor() end
    AlignPreparation()
end
local function StopDrag()
    if not dragging then return end
    dragging=false;root:StopMovingOrSizing()
    local x,y=root:GetCenter()
    local point=H.positionAnchor or "TOP"
    local format=H.positionFormat
    local ratio=root:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if x and y and UIParent:GetWidth()>0 and UIParent:GetHeight()>0 then
        local edge=y+(point=="TOP" and root:GetHeight()/2 or -root:GetHeight()/2)
        local savedY=edge-(format and 0 or HEIGHT/2)
        local normalized=savedY*ratio/UIParent:GetHeight()
        if not format and (normalized<0 or normalized>1) then
            -- A legacy virtual centre cannot express every screen-edge placement.
            format=point;normalized=edge*ratio/UIParent:GetHeight()
        end
        Settings.SetDuelHUDPosition(x*ratio/UIParent:GetWidth(),normalized,format)
    end
    -- StartMoving can replace the original anchor. Restore the chosen pin
    -- immediately so the next adaptive resize uses the correct edge.
    H.ApplyPosition()
    H.ApplyOpacity();AlignPreparation()
end
function H.ApplyGrowthDirection()
    if not ready then return end
    StopDrag();PaintFold();H.ApplyPosition()
end
header:SetScript("OnDragStart",function()
    if Settings.Get("duelHUDLocked") or Combat() then return end
    dragging=true;if ns.PreparationUI then ns.PreparationUI.Disarm() end;root:StartMoving();H.ApplyOpacity(true)
end)
header:SetScript("OnDragStop",StopDrag)
local unsubscribe,unsubscribeDiscovery
local function ProbeSelected()
    CancelProbeRetry()
    if folded or preview or ns.ShowdownUI and ns.ShowdownUI.WidgetProjection() or not snap or snap.state~="idle" or Combat() then return end
    local id=Identity("target");local own=Identity("player")
    if not id or not own or id.guid==own.guid then return end
    if ns.DuelDetection.GetAliveAvailability and ns.DuelDetection.GetAliveAvailability(id.guid)~=true then return end
    -- Reuse a still-valid confirmation; discovery owns its silent renewal.
    -- One throttled retry on rapid target changes.
    local ok,reason,remaining=ns.OpponentDiscovery.ProbeTarget(false)
    if not ok and reason=="cooldown" and C_Timer and C_Timer.NewTimer then
        retryTimer=C_Timer.NewTimer(remaining and remaining+.1 or 3.1,function()
            retryTimer=nil
            if not root:IsShown() or folded or preview or Combat() or not snap or snap.state~="idle" then return end
            local current=Identity("target")
            if current and current.guid==id.guid and (not ns.DuelDetection.GetAliveAvailability or ns.DuelDetection.GetAliveAvailability(id.guid)==true) then ns.OpponentDiscovery.ProbeTarget(false);Paint() end
        end)
    end
end
function H.IsFolded() return folded end
function H.Fold(value,restoring,automatic)
    local want=value==true
    if not restoring and not automatic then
        if visibility.expanded or Settings.Get("duelHUDAutoExpand")==true and snap and (snap.active or snap.challenge) then visibility.override=true end
        visibility.expanded=false
        if want~=folded or Settings.Get("duelHUDFolded")~=want then Settings.Set("duelHUDFolded",want) end
    end
    if want==folded then return end
    StopDrag();StopLayout();CancelProbeRetry();ClearReactiveAccent();folded=want
    if folded then ns.OpponentDiscovery.SetRenewalTarget(nil) end
    if ns.PreparationUI then ns.PreparationUI.Stop() end
    if folded then if ns.ShowdownUI and ns.ShowdownUI.IsActive() then ns.ShowdownUI.Stop(true)end end
    body:SetShown(not folded);foldedTrim:SetShown(folded)
    content:Hide()
    if folded then
        root:SetHeight(FOLDED_HEIGHT)
        if not automatic and root:IsShown() then Paint() end
    end
    PaintFold()
    if not restoring then H.ApplyPosition() end
    if not folded and root:IsShown() then
        rankDirty=true
        if not automatic then Receive(ns.DuelDetection.GetSnapshot());ProbeSelected() end
    end
    UpdateDriver()
end
local events={"PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST","UNIT_FLAGS","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","UPDATE_MOUSEOVER_UNIT","UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_NAME_UPDATE","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA"}
root:SetScript("OnEvent",function(_,event,unit)
    if event=="PLAYER_REGEN_DISABLED" then StopDrag();CancelProbeRetry();H.RefreshReactiveAccent();preview=false end
    if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then H.ApplyPosition() end
    if event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
        if preview or shownResult and not folded or not (folded and prestigeArt.strip or participants):IsShown() then return end
        if unit=="player" then Health(folded and prestigeArt.strip.me or me,"player")
        elseif snap then
            local engaged=snap.active or snap.challenge
            local observed=engaged or folded and shownResult
            local id=observed and (observed.opponent or H.nativeView and H.nativeView.unit) or not observed and Identity("target") or nil
            local expected=observed and MatchUnit(id) or not observed and id and "target" or nil
            if expected and unit==expected then Health(folded and prestigeArt.strip.other or other,expected) end
        end
        return
    end
    if event=="PLAYER_TARGET_CHANGED" then
        local c=snap and snap.challenge
        local id=Identity("target")
        if c and c.direction=="outgoing" and not c.requestConfirmed and
            (not id or not c.opponent or id.guid~=c.opponent.guid) then ns.DuelDetection.DismissUnconfirmed() end
    end
    if event=="UNIT_FLAGS" and unit~="player" and unit~="target" then return end
    if event=="PLAYER_DEAD" then CancelProbeRetry() end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" or event=="UNIT_FLAGS" then ProbeSelected() end
    if event=="PLAYER_REGEN_ENABLED" and tournamentSuspended then H.ScheduleTournamentRefresh() end
    Paint();UpdateDriver()
end)
if ns.PerformanceInspector then ns.PerformanceInspector.Register(root,"OnEvent","Duel Widget") end
root:SetScript("OnShow",function()
    rankDirty=true;H.levelRead=nil
    for _,event in ipairs(events) do pcall(root.RegisterEvent,root,event) end
    unsubscribe=ns.DuelDetection.Subscribe(Receive)
    unsubscribeDiscovery=ns.OpponentDiscovery.Subscribe(Paint)
    Receive(ns.DuelDetection.GetSnapshot());ProbeSelected();Paint()
end)
root:SetScript("OnHide",function()
    spectral.Stop();spectral.pending=nil;spectral.target=nil
    H.ClearGain();H.lastXP=nil;H.nativeView=nil
    if H.requestBadge then H.requestBadge:Hide() end
    if ns.ShowdownUI and ns.ShowdownUI.IsActive() then ns.ShowdownUI.Stop(true)end
    if ns.PreparationUI then ns.PreparationUI.Stop() end
    StopDrag();StopLayout();ClearReactiveAccent();ResetHealthTrail(me);ResetHealthTrail(other);hoverGeneration=hoverGeneration+1
    sessionCache=nil;familiar.index=nil
    if ns.ObjectiveUI then ns.ObjectiveUI.Suspend() end
    if ns.Objectives then ns.Objectives.Invalidate() end
    if familiar.panel then familiar.panel:Hide();familiar.panel.guid=nil end
    if unsubscribe then unsubscribe();unsubscribe=nil end
    if unsubscribeDiscovery then unsubscribeDiscovery();unsubscribeDiscovery=nil end
    ns.OpponentDiscovery.SetRenewalTarget(nil)
    CancelProbeRetry()
    root:UnregisterAllEvents();SetProfiledUpdate(nil)
    preview=false;activeID,acceptedAt,countdownUntil,shownResult=nil,nil,nil,nil
    snap,rankView,rankSeason,selectedTargetGuid=nil,nil,nil,nil;rankDirty=true
    me.rankProjection,other.rankProjection=nil,nil
end)
local function StopTournament()
    if tournamentRetry then tournamentRetry:Cancel();tournamentRetry=nil end
    if tournamentUnsubscribe then tournamentUnsubscribe();tournamentUnsubscribe=nil end
    local f=ns.TournamentHUD.Frame()
    if f then f:UnregisterAllEvents();f:SetScript("OnEvent",nil) end
    ns.TournamentHUD.Hide()
    tournamentActive=false;tournamentKey=nil
end
local function RefreshInstancePolicy()
    if type(IsInInstance)=="function" then
        local ok,inside,kind=pcall(IsInInstance)
        if ok and not Secret(inside) and not Secret(kind) then
            if inside==false or inside==true and type(kind)=="string" and not instancePrefs[kind] then
                instanceKind,instanceID,instanceNotified=nil,nil,false
            elseif inside==true and type(kind)=="string" and instancePrefs[kind] then
                local id
                if type(GetInstanceInfo)=="function" then
                    local good,_,_,_,_,_,_,_,v=pcall(GetInstanceInfo)
                    if good and not Secret(v) and type(v)=="number" and v>0 then id=v end
                end
                if instanceKind~=kind or id and instanceID and id~=instanceID then
                    instanceNotified=false;instanceID=nil
                end
                instanceKind=kind;instanceID=id or instanceID
            end
        end
    end
    local hide=ns.Client.IsSupported() and Settings.Get("duelHUDHideInstances")==true
        and instanceKind~=nil and Settings.Get(instancePrefs[instanceKind])==true
    hide=hide==true
    if hide and not instanceHidden and ns.DuelBoundary and ns.DuelBoundary.StopForInstance then
        ns.DuelBoundary.StopForInstance()
    end
    instanceHidden=hide
end
function H.IsInstanceHidden()return instanceHidden end
function H.GetDiagnosticVisibilityReason()return visibility.reason or "none" end
function H.IsTemporarilyHidden()
    return Settings.Get("duelHUDEnabled")==true and (visibility.reason=="combat" or visibility.reason=="spectator")
end
function H.NativeSpectating()
    local broadcast=ns.SpectatorBroadcast
    return broadcast and Plain(broadcast.IsLive)==true or false
end
function H.UpdateVisibilityWake()
    -- The regular observer is detached on hide. A lightweight wake listener
    -- exists only for combat suppression; defer frame/subscription mutations
    -- until the detector has finished dispatching its current snapshot.
    if visibility.reason=="combat" then
        if not visibility.wake then
            visibility.wake=ns.DuelDetection.Subscribe(function(d)
                if d.active or d.challenge then H.ScheduleTournamentRefresh() end
            end)
        end
    elseif visibility.wake then visibility.wake();visibility.wake=nil end
end
function H.RestoreSavedFold()
    if not visibility.expanded and not visibility.override then return end
    visibility.expanded,visibility.override=false,false
    H.Fold(Settings.Get("duelHUDFolded")==true,true,true)
end
local function UpdateInstanceNotice(enabled,tournament)
    local n=ns.Notifications
    if not n then return end
    if not enabled or not instanceHidden or tournament or Settings.Get("duelHUDInstanceNotice")~=true then
        if n.HideInstanceNotice then n.HideInstanceNotice() end
    elseif not instanceNotified and n.ShowInstanceNotice then
        if n.ShowInstanceNotice(instanceKind) then instanceNotified=true end
    end
end
function H.Refresh()
    if not ready or switchingAnchor then return end
    RefreshInstancePolicy()
    local B=ns.TournamentHUD
    if B.IsEditing() then
        if instanceHidden then root:Hide() end
        UpdateInstanceNotice(false,true)
        return
    end
    sessionCache=nil
    if ns.Objectives then ns.Objectives.Invalidate() end
    local enabled=Settings.Get("duelHUDEnabled") and ns.Client.IsSupported()
    local d=ns.DuelDetection.GetSnapshot()
    local p=ns.TournamentRegistration.PreviewHasBracket() and ns.TournamentRegistration.PreviewSnapshot() or nil
    if not p and ns.TournamentSession then p=ns.TournamentSession.GetProjection() end
    local model=enabled and B.Project(p)
    -- A real tournament always takes precedence over a temporary local
    -- spectator test. Keep the existing HUD selector as the only owner.
    if p then B.CancelLocalSpectator()
    elseif not model then
        local localModel=B.GetLocalSpectatorModel()
        if localModel and localModel.scope=="SIMULATED" then
            model=localModel -- Explicit test, without modifying saved preferences.
        elseif enabled and not instanceHidden then model=localModel
        else B.CancelLocalSpectator() end
    end
    -- A read-only organizer snapshot is an explicit viewing choice. The
    -- module refuses assigned competitors and combat before returning it.
    local observer=ns.TournamentSpectator
    if observer and enabled and not instanceHidden then
        local public=observer.GetModel()
        if public then model=public end
    elseif observer then observer.Cancel() end

    local assigned=model and (model.scope=="PRIVATE_TEST" or model.scope=="TOURNAMENT") and ns.TournamentSession.IsAssignedDuel(d)
    local want=model and (assigned or d.state=="idle" and not d.active and not d.challenge and not Combat())
    tournamentSuspended=not not (model and not want)
    local regularWasShown=root:IsShown()
    local oldReason=visibility.reason
    visibility.spectating=Settings.Get("duelHUDHideSpectator")==true and H.NativeSpectating() or false
    local engaged=d.active or d.challenge or (ns.ShowdownSession and ns.ShowdownSession.IsEngaged())
    -- A confirmed duel's active result banner can outlive combat lockdown.
    -- Do not hide its companion mid-result; ordinary unrelated combat still
    -- follows the normal hide policy when the banner is cleared.
    local resultOwner=ns.DuelResult
    local resultHold=shownResult and resultOwner and resultOwner.GetWidgetResultHold
        and resultOwner.GetWidgetResultHold(shownResult.cycle)==true
    engaged=engaged or resultHold
    visibility.reason=nil
    if not want then
        visibility.reason=H.ResolveVisibility(enabled,instanceHidden,Settings.Get("duelHUDHideCombat")==true,
            Plain(InCombatLockdown),engaged,Settings.Get("duelHUDHideSpectator")==true,visibility.spectating)
    end
    H.UpdateVisibilityWake()
    switchingAnchor=true
    local changed=false
    if want then
        if ns.ShowdownUI and ns.ShowdownUI.IsActive() then ns.ShowdownUI.Stop(true)end
        local f=B.Show(model)
        if not tournamentActive then
            tournamentActive=true;changed=true
            -- Only one duel observer is active at a time. Defer switching out
            -- of a detector notification so its listener iteration stays safe.
            root:Hide()
            H.RestoreSavedFold()
            tournamentUnsubscribe=ns.DuelDetection.Subscribe(function(s)
                if s.state~="idle" or s.active or s.challenge or ns.TournamentSession and ns.TournamentSession.IsActive() then H.ScheduleTournamentRefresh() end
            end)
            for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do f:RegisterEvent(e) end
            for _,e in ipairs({"UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_CONNECTION","GROUP_ROSTER_UPDATE"}) do pcall(f.RegisterEvent,f,e) end
            f:SetScript("OnEvent",function(_,e,unit,castGUID,spellID)
                if e=="PLAYER_LEAVING_WORLD" then
                    if B.ClearWorldMarkers then B.ClearWorldMarkers() end
                elseif e=="UI_SCALE_CHANGED" or e=="DISPLAY_SIZE_CHANGED" then B.Relayout();if ns.Notifications then ns.Notifications.Reanchor() end
                elseif e=="NAME_PLATE_UNIT_REMOVED" then
                    if not Secret(unit) and type(unit)=="string" then B.RefreshObservedHealth(nil,unit) end
                elseif e=="NAME_PLATE_UNIT_ADDED" or e=="PLAYER_TARGET_CHANGED" or e=="PLAYER_FOCUS_CHANGED" or e=="UPDATE_MOUSEOVER_UNIT"
                    or e=="UNIT_NAME_UPDATE" or e=="UNIT_CONNECTION" or e=="GROUP_ROSTER_UPDATE" then B.RefreshObservedHealth()
                elseif e=="UNIT_HEALTH" or e=="UNIT_MAXHEALTH" or e=="UNIT_AURA" or e=="UNIT_ABSORB_AMOUNT_CHANGED" or e:find("POWER",1,true) or e:find("SPELLCAST",1,true) then
                    if not Secret(unit) and type(unit)=="string" then B.RefreshObservedHealth(unit,nil,e,spellID) end
                else
                    if e=="PLAYER_REGEN_DISABLED" or e=="PLAYER_ENTERING_WORLD" then
                        if B.ClearWorldMarkers then B.ClearWorldMarkers() end
                        B.CancelLocalSpectator()
                    end
                    H.Refresh()
                end
            end)
        end
        -- Subscribe only for active spectator views. Names and tokens are
        -- re-resolved by lifecycle events, never by the display clock.
        for _,e in ipairs({"NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED",
            "UPDATE_MOUSEOVER_UNIT","UNIT_NAME_UPDATE","UNIT_POWER_UPDATE","UNIT_MAXPOWER","UNIT_DISPLAYPOWER",
            "UNIT_AURA","UNIT_ABSORB_AMOUNT_CHANGED","UNIT_SPELLCAST_SUCCEEDED",
            "UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED",
            "UNIT_SPELLCAST_DELAYED","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_UPDATE","UNIT_SPELLCAST_CHANNEL_STOP",
            "UNIT_SPELLCAST_EMPOWER_START","UNIT_SPELLCAST_EMPOWER_UPDATE","UNIT_SPELLCAST_EMPOWER_STOP"}) do
            if model.spectating then pcall(f.RegisterEvent,f,e) else pcall(f.UnregisterEvent,f,e) end
        end
        tournamentKey=model.key
    else
        if tournamentActive then changed=true;StopTournament() end
        if visibility.reason then
            root:Hide()
            if visibility.reason~="combat" then H.RestoreSavedFold() end
        else
            if Settings.Get("duelHUDLocked") then StopDrag() end
            if not dragging then root:SetScale(Settings.Get("duelHUDScale"));H.ApplyPosition() end
            H.ApplyOpacity()
            if not root:IsShown() then root:Show()
            else Receive(d) end
        end
    end
    switchingAnchor=false
    if ns.ShowdownUI and ns.ShowdownUI.RefreshLive and ns.ShowdownSession and ns.ShowdownSession.IsEnabled() then ns.ShowdownUI.RefreshLive(ns.ShowdownSession.GetSnapshot()) end
    if ns.Notifications then
        if changed and not tournamentActive and (not p or not p.bracket or p.bracket.state~="completed") then
            ns.Notifications.ClearTournamentPreview(tournamentSuspended and p and p.scope=="TOURNAMENT")
        end
        if changed or regularWasShown~=root:IsShown() or oldReason~=visibility.reason then
            ns.Notifications.Reanchor();ns.Notifications.Refresh()
        end
        local detached=ns.NotificationLayout and ns.NotificationLayout.Detached()
        ns.Notifications.OnTournamentProgress(p,enabled and (tournamentActive or p and p.bracket and p.bracket.state=="completed")
            or detached and p and p.scope=="TOURNAMENT" and not instanceHidden and ns.Client.IsSupported())
    end
    UpdateInstanceNotice(enabled,tournamentActive)
end
function H.ObjectivesChanged()
    if root:IsShown() and not folded and not tournamentActive then Paint();UpdateDriver() end
end
function H.PreparationChanged()
    if root:IsShown() and not folded then
        Paint()
        if visibility.expanded then H.SyncAutoFold(snap) end
        UpdateDriver()
    end
end
function H.InvalidateRank()
    -- Lazy refresh avoids replaying the ledger on repeated Hall resizes.
    rankDirty=true;sessionCache=nil;familiar.index=nil;H.levelRead=nil
    if ns.Objectives then ns.Objectives.Invalidate() end
    if root:IsShown() and not preview then Paint() end
end
function H.ResetSession()
    if Combat() or ns.DuelDetection.GetSnapshot().state~="idle" then return false,"Finish your duel first" end
    local ok,why=ns.CompetitiveStorage.StartSession(true)
    if not ok then return false,why=="disabled" and "Duel recording not enabled yet" or "Session reset unavailable" end
    H.Refresh();return true
end
function H.GetDiagnosticResources()
    return {subscriptions=(unsubscribe and 1 or 0)+(unsubscribeDiscovery and 1 or 0)+(tournamentUnsubscribe and 1 or 0)+(visibility.wake and 1 or 0),timers=(H.gainTimer and 1 or 0)+(root:GetScript("OnUpdate") and 1 or 0)+(collapseTimer and 1 or 0)+(retryTimer and 1 or 0)+(tournamentRetry and 1 or 0)+(ns.TournamentHUD.GetDiagnosticResources().timers or 0)+(ns.ObjectiveUI and ns.ObjectiveUI.TimerCount() or 0)}
end
-- The Options entry must supersede the ordinary HUD sample rather than
-- leaving it above the Showdown sample in Paint's priority order.
function H.BeginShowdownWidgetPreview()
    if not ready or folded or tournamentActive or instanceHidden or H.IsTemporarilyHidden() or not Settings.Get("duelHUDEnabled") or Combat() then return false end
    preview=false;CancelProbeRetry()
    H.Refresh()
    return root:IsShown() and ns.ShowdownUI.WidgetProjection()~=nil
end
local PREVIEW_ENABLED=true
function H.TogglePreview()
    if instanceHidden or H.IsTemporarilyHidden() then return end
    if tournamentActive or not PREVIEW_ENABLED or not ready or Combat() or ns.DuelDetection.GetSnapshot().state~="idle" then return end
    if not Settings.Get("duelHUDEnabled") then Settings.Set("duelHUDEnabled",true) end
    preview=not preview
    if preview then CancelProbeRetry() end
    H.Refresh()
end
local login=CreateFrame("Frame");login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        login:UnregisterAllEvents();ready=true
        -- SavedVariables are available by PLAYER_LOGIN. Restore user intent
        -- before showing the widget, without writing defaults over saved data.
        if Settings.Get("duelHUDFolded")==true then H.Fold(true,true) else PaintFold() end
        -- The visibility owner stays subscribed while its HUD is hidden.
        pcall(login.RegisterEvent,login,"PLAYER_ENTERING_WORLD")
        pcall(login.RegisterEvent,login,"ZONE_CHANGED_NEW_AREA")
        for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"})do pcall(login.RegisterEvent,login,e) end
        if ns.Client.IsRetail and ns.Client.IsRetail() then
            for _,e in ipairs({"COMMENTATOR_ENTER_WORLD","COMMENTATOR_PLAYER_UPDATE"})do pcall(login.RegisterEvent,login,e)end
        end
    elseif event=="COMMENTATOR_ENTER_WORLD" or event=="COMMENTATOR_PLAYER_UPDATE" then
        if Settings.Get("duelHUDHideSpectator")~=true then return end
        if H.NativeSpectating()~=visibility.spectating then H.ScheduleTournamentRefresh() end
        return
    elseif event~="PLAYER_ENTERING_WORLD" and event~="ZONE_CHANGED_NEW_AREA" then
        if Settings.Get("duelHUDHideCombat")==true or Settings.Get("duelHUDAutoExpand")==true or visibility.reason=="combat" then
            H.ScheduleTournamentRefresh()
        end
        return
    end
    H.Refresh()
end)

