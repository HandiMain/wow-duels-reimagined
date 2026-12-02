local _,ns=...
local P={};ns.PlayerShowcase=P
local S,C=ns.Style,ns.Style.color
local function Read(v)
    return not (type(issecretvalue)=="function" and issecretvalue(v))
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and Read(v) then return v end
end
local function Method(object,key,...)
    if not object or type(object[key])~="function" then return false end
    return pcall(object[key],object,...)
end
local function Safe()
    if type(InCombatLockdown)~="function" then return true end
    local ok,v=pcall(InCombatLockdown)
    return ok and Read(v) and not v
end
local function UnitFor(id,scope)
    if scope~="LOCAL" or type(id)~="string" or not Safe() then return nil end
    for _,unit in ipairs({"player","target","focus"}) do
        if Call(UnitGUID,unit)==id and Call(UnitIsPlayer,unit)==true then return unit end
    end
end
function P.PaintPortrait(texture,id,scope,info)
    local class=info and info.class
    texture:SetTexture(type(class)=="string" and class:match("^[A-Z]+$") and
        "Interface\\Icons\\ClassIcon_"..class or "Interface\\Icons\\INV_Misc_QuestionMark")
    texture:SetTexCoord(.07,.93,.07,.93)
    local unit=UnitFor(id,scope)
    return unit and type(SetPortraitTexture)=="function" and pcall(SetPortraitTexture,texture,unit)
end
function P.Race(id,scope)
    local unit=UnitFor(id,scope)
    local race=unit and Call(UnitRace,unit)
    return type(race)=="string" and race or nil
end
function P.Specialization(id,scope)
    if not ns.Client or type(ns.Client.IsRetail)~="function" or not ns.Client.IsRetail() or scope~="LOCAL" or not Safe() then return nil end
    if Call(UnitGUID,"player")~=id then return nil end
    local getSpec=C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or GetSpecialization
    local getInfo=C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo or GetSpecializationInfo
    local index=Call(getSpec)
    if type(index)~="number" or index<1 or type(getInfo)~="function" then return nil end
    local ok,_,name=pcall(getInfo,index)
    return ok and Read(name) and type(name)=="string" and name~="" and name or nil
end
-- One painter for landscape tiles and dedicated character showcase scenes.
-- SetTexture's boolean is not a file-existence check. Resolve native paths
-- through the client when possible and validate its returned texture value.
local nativeIds={}
local function NativeTexture(texture,path)
    if type(path)~="string" then return false end
    local id=nativeIds[path]
    if not id then
        local file=Call(GetFileIDFromPath,path..".blp") or Call(GetFileIDFromPath,path)
        if type(file)=="number" and file>0 then id=file;nativeIds[path]=id end
    end
    if not Method(texture,"SetTexture",id or path) then return false end
    local resolved=Call(texture.GetTexture,texture)
    if type(resolved)=="number" then return resolved>0 end
    if type(resolved)=="string" then return resolved~="" and resolved~="?" and resolved~="Solid Texture" end
    return id~=nil and type(texture.GetTexture)~="function"
end
local function FitUV(texture,w,h,sourceAspect,l,r,t,b)
    l,r,t,b=l or 0,r or 1,t or 0,b or 1
    local target=type(w)=="number" and type(h)=="number" and w>0 and h>0 and w/h or sourceAspect
    if target<sourceAspect then
        local inset=(r-l)*(1-target/sourceAspect)/2;l=l+inset;r=r-inset
    elseif target>sourceAspect then
        local inset=(b-t)*(1-sourceAspect/target)/2;t=t+inset;b=b-inset
    end
    texture:SetTexCoord(l,r,t,b)
end
function P.FactionForArt(art,faction)
    if not art then return nil end
    if art.faction=="Alliance" or art.faction=="Horde" then return art.faction end
    if art.autoFaction or art.id=="faction" then return faction end
end
local function CustomPath(art,faction)
    local K=ns.DuelistCollections
    return K and K.TextureFor and K.TextureFor(art,faction) or art and art.texture
end
function P.PaintBackdrop(texture,art,faction,w,h,showcase)
    texture:SetVertexColor(1,1,1,1)
    local path,aspect=CustomPath(art,faction),2
    local K=ns.DuelistCollections
    if showcase and K and K.ShowcaseTextureFor then
        path,aspect=K.ShowcaseTextureFor(art,faction)
    end
    if path and Method(texture,"SetTexture",path) then
        FitUV(texture,w,h,aspect or 2)
        texture:SetVertexColor(.85,.85,.85,1)
        return "custom"
    end
    if art and art.atlas then
        local info=Call(C_Texture and C_Texture.GetAtlasInfo,art.atlas)
        if type(info)=="table" and Method(texture,"SetAtlas",art.atlas,false) then
            local fields={info.width,info.height,info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord}
            local valid=true
            for i=1,6 do if not Read(fields[i]) or type(fields[i])~="number" then valid=false;break end end
            if valid and fields[1]>0 and fields[2]>0 and fields[3]<fields[4] and fields[5]<fields[6] then
                FitUV(texture,w,h,fields[1]/fields[2],fields[3],fields[4],fields[5],fields[6])
            end
            texture:SetVertexColor(.78,.78,.78,1);return "native"
        end
    end
    if art and art.native then
        for _,path in ipairs(art.native) do
            if NativeTexture(texture,path) then
                FitUV(texture,w,h,art.spec and 1 or 1.5)
                texture:SetVertexColor(.76,.76,.76,1)
                return "native"
            end
        end
    end
    if art and art.icon and NativeTexture(texture,art.icon) then
        FitUV(texture,w,h,1);texture:SetVertexColor(.42,.42,.42,1);return "alternate"
    end
    local color=art and art.color or {.065,.055,.048}
    local heraldry=P.FactionForArt(art,faction)
    if heraldry=="Horde" then color={.13,.045,.035}
    elseif heraldry=="Alliance" then color={.045,.07,.12} end
    texture:SetTexCoord(0,1,0,1)
    texture:SetColorTexture(color[1],color[2],color[3],1)
    return (path or art and (art.native or art.atlas or art.icon)) and "alternate" or "default"
end
function P.PaintFactionCrest(crest,faction)
    if faction~="Alliance" and faction~="Horde" then crest:Hide();return 1 end
    local name="talenttree-"..string.lower(faction).."-cornerlogo"
    local info=Call(C_Texture and C_Texture.GetAtlasInfo,name)
    local aspect=1
    local painted=false
    if type(info)=="table" and Read(info.width) and Read(info.height)
        and type(info.width)=="number" and type(info.height)=="number"
        and info.width>0 and info.height>0 then
        painted=Method(crest,"SetAtlas",name,false)
        if painted then aspect=info.width/info.height end
    end
    if not painted then
        crest:SetTexture("Interface\\Timer\\"..faction.."-Logo")
        crest:SetTexCoord(0,1,0,1)
    end
    if faction=="Alliance" then crest:SetVertexColor(.83,.69,.43)
    else crest:SetVertexColor(.88,.52,.40) end
    crest:Show();return aspect
end
-- Custom scenes already contain their own imagery; do not layer native marks over them.
function P.PaintBackdropMark(mark,art,faction,thumbnail)
    mark:Hide()
    if CustomPath(art,faction) then return end
    local heraldry=P.FactionForArt(art,faction)
    if heraldry=="Alliance" or heraldry=="Horde" then
        local aspect=P.PaintFactionCrest(mark,heraldry)
        mark:SetAlpha(thumbnail and .6 or .14)
        return aspect
    end
    if art and art.figure and NativeTexture(mark,art.figure) then
        mark:SetTexCoord(0,1,0,1);mark:SetVertexColor(.85,.85,.85,1)
        mark:SetAlpha(thumbnail and .92 or .66);mark:Show()
        return 1.5
    end
end
function P.CreateBorder(parent)
    local skin=S.Skin(parent,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.82})
    local inner=S.SkinMask and S.SkinMask(parent,C.goldDim,"rim","BORDER",1,7,3)
    if inner then inner:SetAlpha(0) end
    return {skin=skin,inner=inner}
end
function P.PaintBorder(border,art)
    if not border then return end
    local rim=border.skin and border.skin.groups and border.skin.groups[4]
    local color=art and art.color or C.goldDim
    if rim then for _,texture in ipairs(rim.regions) do texture:SetVertexColor(color[1],color[2],color[3],1) end end
    if border.inner then
        local accent=art and art.accent or color
        for _,texture in ipairs(border.inner.regions) do texture:SetVertexColor(accent[1],accent[2],accent[3],1) end
        border.inner:SetAlpha(art and art.id~="bronze" and .85 or 0)
    end
end
-- Four small original transparent masks, reused for every effect.
local masks={
    glow="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga",
    spark="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectSpark.tga",
    mist="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectMist.tga",
    arc="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectArc.tga",
}
local effectHosts=setmetatable({},{__mode="k"})
function P.RefreshEffects()
    for panel,refresh in pairs(effectHosts) do if panel:IsVisible() then refresh() end end
end
-- Static thumbnails and the live preview share the painter; only the latter loops.
function P.CreateEffectLayer(parent,anchor)
    local f=CreateFrame("Frame",nil,parent)
    f:SetAllPoints(anchor or parent);f:EnableMouse(false)
    if f.SetClipsChildren then f:SetClipsChildren(true) end
    local particles={}
    local ambient
    local lockedColor={.82,.82,.82}
    local current,w,h,muted,animated
    local lastPhase
    local function Draw(_,phase)
        if not current or current.style=="none" or not current.particles then return end
        lastPhase=phase
        local style=current.style
        local color=muted and lockedColor or current.color
        local unit=math.min(w,h)
        -- A broad atmospheric layer makes the effect legible even over busy
        -- portrait art. It shares the same phase and never owns a driver.
        local baseY=(style=="snow" or style=="rays") and .24 or .78
        local cloud=style=="mist" or style=="wind" or style=="flow"
        local aw,ah=w*.94,math.min(h*.60,unit*.85)
        if cloud then baseY=.58;ah=math.min(h*.78,unit*1.1) end
        local ambientTex=cloud and masks.mist or masks.glow
        if ambient.texture~=ambientTex then ambient.region:SetTexture(ambientTex);ambient.texture=ambientTex end
        local ax,ay=w*.5,math.max(ah/2,math.min(h-ah/2,h*baseY))
        if ambient.w~=aw or ambient.h~=ah then
            ambient.region:SetSize(aw,ah);ambient.w,ambient.h=aw,ah
        end
        if ambient.x~=ax or ambient.y~=ay then
            ambient.region:ClearAllPoints();ambient.region:SetPoint("CENTER",f,"TOPLEFT",ax,-ay)
            ambient.x,ambient.y=ax,ay
        end
        if ambient.id~=current.id or ambient.locked~=muted then
            ambient.region:SetVertexColor(color[1],color[2],color[3]);ambient.id=current.id;ambient.locked=muted
        end
        ambient.region:SetAlpha((animated and .36 or .55)+.10*math.sin(phase*6.283185307))
        ambient.region:Show()
        for i=1,current.particles do
            local particle=particles[i]
            local t=particle.region
            local u=(phase+i*.61803398875)%1
            local x=(i*.38196601125)%1
            local y=(i*.271828)%1
            local edge=i%2==0 and .18 or .82
            local size=unit*(.17+.045*(i%3))
            local width,height=size,size
            local tex=masks.spark
            local alpha=.94
            if style=="snow" then
                x=.12+.76*x+.035*math.sin(u*6.283+i);y=.05+.9*u;alpha=.93
            elseif style=="ember" or style=="flame" then
                x=.12+.76*x+.05*math.sin(u*6.283+i);y=.94-.8*u
                size=unit*(style=="flame" and .34 or (.20+.04*(i%3)));width,height=size,size
                tex=style=="flame" and masks.glow or masks.spark;alpha=.95
            elseif style=="mist" or style=="wind" or style=="flow" then
                tex=masks.mist;x=.12+.76*u;y=.15+.70*y
                width=math.min(w*.90,unit*1.05);height=unit*.38;alpha=style=="mist" and .72 or .88
            elseif style=="rays" then
                tex=masks.glow;x=.14+.72*x;y=.16+.18*y
                width=unit*.40;height=math.min(h*.80,unit*1.15);alpha=.74
            elseif style=="arc" then
                tex=masks.arc;x=edge;y=.15+.70*y
                width=unit*.35;height=unit*.65;alpha=.94
            elseif style=="void" then
                tex=masks.glow;x=.5+.36*math.cos(u*6.283+i);y=.5+.4*math.sin(u*6.283+i)
                width,height=unit*.36,unit*.36;alpha=.85
            else
                x=.12+.76*x;y=.92-.83*u
            end
            -- Keep the entire mask inside the image (also on clients without clipping).
            local px=math.max(width/2,math.min(w-width/2,x*w))
            local py=math.max(height/2,math.min(h-height/2,y*h))
            if particle.texture~=tex then t:SetTexture(tex);particle.texture=tex end
            if particle.colorKey~=current.id or particle.locked~=muted then
                t:SetVertexColor(color[1],color[2],color[3]);particle.colorKey=current.id;particle.locked=muted
            end
            if particle.w~=width or particle.h~=height then
                t:SetSize(math.max(1,width),math.max(1,height));particle.w,particle.h=width,height
            end
            t:ClearAllPoints()
            t:SetPoint("CENTER",f,"TOPLEFT",px,-py)
            -- Keep a strong visible core for the middle of each lifetime.
            local envelope=math.sin(math.pi*u)
            t:SetAlpha(alpha*math.sqrt(math.max(0,envelope)));t:Show()
        end
    end
    local function Stop()
        if ns.Motion and ns.Motion.Stop then ns.Motion.Stop(f) end
        f:Hide()
    end
    local function Refresh()
        if not animated or not f:IsVisible() then return end
        if ns.Motion and ns.Motion.Loop then ns.Motion.Loop(f,7,Draw) else Draw(f,.35) end
    end
    function f.Paint(art,width,height,run,locked)
        if not art or art.style=="none" or not art.particles or art.particles<=0 or width<=0 or height<=0 then
            current=nil;animated=false;Stop();return
        end
        if not current or current.id~=art.id then lastPhase=nil end
        current,w,h,muted,animated=art,width,height,locked,run
        if not ambient then
            local t=f:CreateTexture(nil,"ARTWORK");t:SetBlendMode("ADD");ambient={region=t}
        end
        for i=1,math.min(10,art.particles) do
            if not particles[i] then
                local t=f:CreateTexture(nil,"OVERLAY");t:SetBlendMode("BLEND");particles[i]={region=t}
            end
        end
        for i=art.particles+1,#particles do particles[i].region:Hide() end
        f:Show()
        Draw(f,lastPhase or .35)
        if animated then Refresh() end
    end
    function f.Stop() animated=false;Stop() end
    f:SetScript("OnHide",function() if ns.Motion and ns.Motion.Stop then ns.Motion.Stop(f) end end)
    f.Refresh=Refresh
    f:Hide();return f
end
-- Approved profile-specific artwork. Each texture samples only its own
-- isolated decorative component; no complete screenshot or baked data.
local PROFILE_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileCinematicParts.png"
local profileCells={
    header={0,0,128,24},hero={0,24,128,28},graph={0,52,128,32},
    tabOn={128,0,80,20},tabOff={128,20,80,20},
    topLeft={128,40,24,24},topRight={152,40,24,24},
    bottomLeft={176,40,24,24},bottomRight={200,40,24,24},
    topRail={128,64,48,8},bottomRail={128,72,48,8},
    leftRail={176,64,8,48},rightRail={184,64,8,48},
    portraitCorner={192,64,24,24},jewel={216,64,32,24},
    allianceBanner={0,84,32,44},
}
function P.PaintProfilePart(tex,key,flipX,flipY)
    local c=assert(profileCells[key])
    local l,r=(c[1]+.5)/256,(c[1]+c[3]-.5)/256
    local top,bottom=(c[2]+.5)/128,(c[2]+c[4]-.5)/128
    tex:SetTexture(PROFILE_ART)
    tex:SetTexCoord(flipX and r or l,flipX and l or r,flipY and bottom or top,flipY and top or bottom)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
end
function P.CreateCinematicTrim(parent,corner,jewel)
    local host=CreateFrame("Frame",nil,parent)
    host:SetAllPoints(parent);host:EnableMouse(false)
    host:SetFrameLevel(parent:GetFrameLevel()+4)
    local function Part(key,fx,fy)
        local tex=host:CreateTexture(nil,"OVERLAY")
        P.PaintProfilePart(tex,key,fx,fy)
        return tex
    end
    local tl=Part(jewel and "portraitCorner" or "topLeft")
    local tr=Part(jewel and "portraitCorner" or "topRight",jewel)
    local bl=Part(jewel and "portraitCorner" or "bottomLeft",false,jewel)
    local br=Part(jewel and "portraitCorner" or "bottomRight",jewel,jewel)
    for _,v in ipairs({{tl,"TOPLEFT"},{tr,"TOPRIGHT"},{bl,"BOTTOMLEFT"},{br,"BOTTOMRIGHT"}}) do
        v[1]:SetSize(corner,corner);v[1]:SetPoint(v[2],host,v[2])
    end
    local top,bottom=Part("topRail"),Part("bottomRail")
    top:SetPoint("TOPLEFT",tl,"TOPRIGHT",-1,0);top:SetPoint("TOPRIGHT",tr,"TOPLEFT",1,0);top:SetHeight(jewel and 6 or 9)
    bottom:SetPoint("BOTTOMLEFT",bl,"BOTTOMRIGHT",-1,0);bottom:SetPoint("BOTTOMRIGHT",br,"BOTTOMLEFT",1,0);bottom:SetHeight(jewel and 6 or 10)
    local left,right=Part("leftRail"),Part("rightRail")
    left:SetPoint("TOPLEFT",tl,"BOTTOMLEFT",0,1);left:SetPoint("BOTTOMLEFT",bl,"TOPLEFT",0,-1);left:SetWidth(jewel and 6 or 9)
    right:SetPoint("TOPRIGHT",tr,"BOTTOMRIGHT",0,1);right:SetPoint("BOTTOMRIGHT",br,"TOPRIGHT",0,-1);right:SetWidth(jewel and 6 or 9)
    if jewel then
        local upper,lower=Part("jewel"),Part("jewel")
        upper:SetSize(37,25);upper:SetPoint("TOP",host,"TOP",0,9)
        lower:SetSize(37,25);lower:SetPoint("BOTTOM",host,"BOTTOM",0,-9)
    end
    return host
end
function P.Create(parent)
    local panel=CreateFrame("Frame",nil,parent)
    local border=P.CreateBorder(panel)
    -- Separate decorative trim, above the live model and existing effects.
    local trimHost=P.CreateCinematicTrim(panel,29,true)
    local backdrop=panel:CreateTexture(nil,"BACKGROUND",nil,2)
    backdrop:SetPoint("TOPLEFT",panel,"TOPLEFT",6,-6);backdrop:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-6,38)
    backdrop:SetColorTexture(.065,.055,.048,1)
    local ambient=panel:CreateTexture(nil,"ARTWORK",nil,0)
    ambient:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga")
    ambient:SetBlendMode("ADD");ambient:SetVertexColor(.94,.64,.31)
    ambient:SetPoint("TOPLEFT",backdrop,"TOPLEFT",4,-16)
    ambient:SetPoint("BOTTOMRIGHT",backdrop,"BOTTOMRIGHT",-4,38)
    ambient:SetAlpha(.13)
    local baseShade=panel:CreateTexture(nil,"ARTWORK",nil,1)
    baseShade:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectMist.tga")
    baseShade:SetVertexColor(.035,.025,.02);baseShade:SetAlpha(.55)
    baseShade:SetPoint("BOTTOMLEFT",backdrop,"BOTTOMLEFT")
    baseShade:SetPoint("BOTTOMRIGHT",backdrop,"BOTTOMRIGHT")
    baseShade:SetHeight(66)
    -- Reserved overlay for non-custom artwork.
    local crest=panel:CreateTexture(nil,"ARTWORK",nil,0)
    local crestAspect=1
    local function FitCrest()
        local w,h=panel:GetWidth(),panel:GetHeight()
        if not Read(w) or not Read(h) or type(w)~="number" or type(h)~="number" or w<=0 or h<=0 then return end
        local width=math.min(w*.86,math.max(1,h-64)*crestAspect)
        crest:SetSize(width,width/crestAspect)
        crest:ClearAllPoints()
        crest:SetPoint("TOP",panel,"TOP",0,-math.max(20,h*.12))
    end
    panel:HookScript("OnSizeChanged",FitCrest)
    crest:SetAlpha(.14);crest:Hide()
    local art,artFaction,artMode,effectArt,effectLayer
    local function FitEffect()
        if not effectArt or effectArt.style=="none" then if effectLayer then effectLayer.Stop() end;return end
        if not panel:IsVisible() then return end
        local w,h=panel:GetWidth()-12,panel:GetHeight()-44
        if w<=0 or h<=0 then return end
        if not effectLayer then effectLayer=P.CreateEffectLayer(panel,backdrop) end
        effectLayer:SetFrameLevel(panel:GetFrameLevel()+3)
        effectLayer.Paint(effectArt,w,h,true,false)
    end
    -- RefreshEffects continues to own the shared Reduce Motion setting.
    local revealKey,sceneKey={},{}
    local revealed=false
    local lastScene
    local function Reduced() return ns.Settings and ns.Settings.Get("reduceMotion")==true end
    panel:HookScript("OnSizeChanged",FitEffect)
    local function PaintMark()
        local aspect=P.PaintBackdropMark(crest,art,artFaction,false)
        if aspect then crestAspect=aspect;FitCrest() end
        if art and art.figure and not aspect then artMode="alternate" end
    end
    local function FitBackdrop()
        local w,h=panel:GetWidth(),panel:GetHeight()
        if art and Read(w) and Read(h) and type(w)=="number" and type(h)=="number" then
            artMode=P.PaintBackdrop(backdrop,art,artFaction,w-12,h-44,true)
        end
    end
    panel:HookScript("OnSizeChanged",FitBackdrop)
    local portrait=panel:CreateTexture(nil,"ARTWORK",nil,1)
    portrait:SetSize(118,118);portrait:SetPoint("CENTER",panel,"CENTER",0,16)
    local caption=S.Text(panel,"Character display",11,C.muted)
    caption:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",7,10);caption:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-7,10)
    caption:SetJustifyH("CENTER");caption:SetWordWrap(false)
    local model,overlay,dragging,lastX,facing,zoom=nil,nil,false,nil,0,0
    local identity,scope,metadata,unit,requestedModel
    local ready=false
    effectHosts[panel]=function()
        if effectLayer then effectLayer.Refresh() end
        if Reduced() then
            if ns.Motion then ns.Motion.Stop(revealKey);ns.Motion.Stop(sceneKey) end
            if model and ready then model:SetAlpha(1) end
            backdrop:SetAlpha(1);ambient:SetAlpha(.13)
        end
    end
    local events=CreateFrame("Frame",nil,panel)
    local function StopDrag()
        dragging=false;lastX=nil
        if overlay then overlay:SetScript("OnUpdate",nil) end
    end
    local function Clear()
        ready=false;requestedModel=nil;StopDrag()
        if ns.Motion then ns.Motion.Stop(revealKey) end
        if model then model:SetAlpha(0);Method(model,"ClearModel");model:Hide() end
        if overlay then overlay:Hide() end
    end
    local function Current()
        return unit and UnitFor(identity,scope)==unit
    end
    local function Camera()
        if not model or not Current() then return end
        Method(model,"RefreshCamera")
        Method(model,"SetPortraitZoom",zoom)
        Method(model,"SetFacing",facing)
        Method(model,"SetPosition",0,0,0)
    end
    local function CreateModel()
        if model then return true end
        local ok,frame=pcall(CreateFrame,"PlayerModel",nil,panel)
        if not ok or not frame then return false end
        model=frame
        model:SetPoint("TOPLEFT",panel,"TOPLEFT",8,-8)
        model:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-8,40)
        model:SetFrameLevel(panel:GetFrameLevel()+1)
        model:SetAlpha(0);model:Hide()
        overlay=CreateFrame("Frame",nil,panel)
        overlay:SetAllPoints(model);overlay:SetFrameLevel(model:GetFrameLevel()+1)
        overlay:EnableMouse(true);overlay:EnableMouseWheel(true);overlay:Hide()
        model:SetScript("OnModelLoaded",function()
            if not panel:IsVisible() or not requestedModel or not Current() then return end
            ready=true;Camera();portrait:Hide();overlay:Show()
            if not revealed and ns.Motion and not Reduced() then
                model:SetAlpha(.22)
                ns.Motion.Value(revealKey,.22,1,.28,function(_,alpha)
                    if ready and Current() and panel:IsVisible() then model:SetAlpha(alpha) end
                end)
            else model:SetAlpha(1) end
            revealed=true
            caption:SetText("Drag to rotate - Scroll to zoom")
        end)
        overlay:SetScript("OnMouseDown",function(self,button)
            if button~="LeftButton" or not ready or not Current() then return end
            local x=Call(GetCursorPosition)
            if type(x)~="number" then return end
            dragging=true;lastX=x
            self:SetScript("OnUpdate",function()
                if not dragging or not Current() or Call(IsMouseButtonDown,"LeftButton")==false then StopDrag();return end
                local cx=Call(GetCursorPosition)
                if type(cx)~="number" then StopDrag();return end
                local scale=Call(self.GetEffectiveScale,self) or 1
                if type(scale)~="number" or scale<=0 then scale=1 end
                facing=(facing+(cx-lastX)/scale*.012)%(2*math.pi);lastX=cx
                Method(model,"SetFacing",facing)
            end)
        end)
        overlay:SetScript("OnMouseUp",StopDrag);overlay:SetScript("OnHide",StopDrag)
        overlay:SetScript("OnMouseWheel",function(_,delta)
            if not ready or not Current() or not Read(delta) or type(delta)~="number" then return end
            zoom=math.max(0,math.min(1,zoom+delta*.1));Method(model,"SetPortraitZoom",zoom)
        end)
        return true
    end
    local function Refresh(force)
        if not panel:IsVisible() then return end
        local nextUnit=UnitFor(identity,scope)
        local useModel=nextUnit and (not ns.Settings or ns.Settings.Get("profileShowModel")~=false)
        if nextUnit==unit and requestedModel==useModel and ready and not force then return end
        Clear();unit=nextUnit
        local hasPortrait=P.PaintPortrait(portrait,identity,scope,metadata)
        portrait:Show()
        caption:SetText(hasPortrait and "Character portrait" or "Character model unavailable")
        if useModel and CreateModel() then
            requestedModel=useModel
            model:Show()
            if not Method(model,"SetUnit",unit) then Clear() end
        end
    end
    local registered=false
    local function Register()
        if registered then return end
        registered=true
        for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","UNIT_MODEL_CHANGED","UPDATE_SHAPESHIFT_FORM","PLAYER_TARGET_CHANGED","PLAYER_FOCUS_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do
            pcall(events.RegisterEvent,events,event)
        end
    end
    local function Stop()
        if effectLayer then effectLayer.Stop() end
        if ns.Motion then ns.Motion.Stop(sceneKey) end
        backdrop:SetAlpha(1);ambient:SetAlpha(.13);lastScene=nil;revealed=false
        Clear();unit=nil;registered=false;events:UnregisterAllEvents()
    end
    events:SetScript("OnEvent",function(_,event,changed)
        if event=="UNIT_MODEL_CHANGED" and changed~=unit then return end
        if event=="PLAYER_EQUIPMENT_CHANGED" or event=="UPDATE_SHAPESHIFT_FORM" then
            if unit~="player" then return end
        end
        Refresh(true)
    end)
    panel:SetScript("OnHide",Stop)
    function panel.Stop() Stop() end
    function panel.Reparent(host)
        if panel:GetParent()==host then return end
        panel:SetParent(host);panel:SetFrameLevel(host:GetFrameLevel()+1)
        if model then model:SetFrameLevel(panel:GetFrameLevel()+1) end
        if overlay then overlay:SetFrameLevel(model:GetFrameLevel()+1) end
        trimHost:SetFrameLevel(panel:GetFrameLevel()+4)
    end
    function panel.Paint(id,kind,info,appearance)
        if id~=identity or kind~=scope then Clear();unit=nil;facing=0;zoom=0;revealed=false;lastScene=nil end
        identity,scope,metadata=id,kind,info
        local faction=info and info.faction
        local tint=not ns.Settings or ns.Settings.Get("profileFactionBackdrop")~=false
        art=appearance and appearance.background or {id=tint and "faction" or "bronze"}
        artFaction=faction
        FitBackdrop()
        PaintMark()
        local borderArt=appearance and appearance.border
        P.PaintBorder(border,borderArt)
        trimHost:SetShown(not borderArt or borderArt.id=="bronze")
        effectArt=appearance and appearance.effect;FitEffect()
        local scene=tostring(art.id or art.texture or "")..":"..tostring(faction or "")
        if lastScene and lastScene~=scene and panel:IsVisible() and ns.Motion and not Reduced() then
            backdrop:SetAlpha(.75);ambient:SetAlpha(.26)
            ns.Motion.Value(sceneKey,0,1,.26,function(_,p)
                backdrop:SetAlpha(.75+.25*p);ambient:SetAlpha(.26-.13*p)
            end)
        elseif not lastScene then backdrop:SetAlpha(1);ambient:SetAlpha(.13) end
        lastScene=scene
        if panel:IsVisible() then
            if kind=="LOCAL" then Register() end
            Refresh(false)
        end
        return artMode
    end
    panel:Hide()
    return panel
end
