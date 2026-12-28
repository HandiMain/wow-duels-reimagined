local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local P={};ns.PlayerShowcase=P
local S,C=ns.Style,ns.Style.color
local function Read(v)
    if ns.RuntimeSafety then return ns.RuntimeSafety.Accessible(v) end
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return false end
    end
    if type(canaccessvalue)=="function" then
        local ok,allowed=pcall(canaccessvalue,v)
        if not ok or allowed~=true then return false end
    end
    return true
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
-- The personal Overview has a wide artwork stage but a portrait-shaped
-- native model viewport. Keep the 3D projection independent of the scenery.
-- Other showcases (inspect, gallery) retain their original full-width bounds.
function P.ProfileViewport(w,h,identityInset)
    local top=8
    local bottom=identityInset+18
    local height=math.max(1,h-top-bottom)
    local width=math.max(1,math.min(w-16,height*.70))
    return width,height,top,bottom
end
function P.Create(parent,profileDecor)
    local panel=CreateFrame("Frame",nil,parent)
    local border=P.CreateBorder(panel)
    -- Separate extracted rim on a non-interactive layer above the live
    -- PlayerModel. Non-default collectible borders keep their own painter.
    local portraitFrame,portraitPlate,profileFrameWanted
    local defaultRim=border.skin and border.skin.groups and border.skin.groups[4]
    local defaultRimAlpha=defaultRim and defaultRim:GetAlpha()
    if profileDecor then
        portraitFrame=CreateFrame("Frame",nil,panel)
        portraitFrame:SetAllPoints(panel);portraitFrame:EnableMouse(false)
        portraitFrame:SetFrameLevel(panel:GetFrameLevel()+4)
        portraitPlate=S.Plate(portraitFrame,"profilePortrait",{corner=23,center=false,layer="ARTWORK",sublevel=1})
        if S.ProfileMark then
            local top=S.ProfileMark(portraitFrame,5,"OVERLAY")
            top:SetSize(82,82);top:SetPoint("CENTER",portraitFrame,"TOP",0,-1)
            local bottom=S.ProfileMark(portraitFrame,6,"OVERLAY")
            bottom:SetSize(82,82);bottom:SetPoint("CENTER",portraitFrame,"BOTTOM",0,-3)
        end
        portraitFrame:Hide()
    end
    function panel.SetProfileFrame(on,ornate)
        profileFrameWanted=on==true
        if portraitPlate then portraitPlate:SetStyle(ornate and "profileShell" or "profilePortrait") end
        if portraitFrame and not profileFrameWanted then
            portraitFrame:Hide()
            if defaultRim then defaultRim:SetAlpha(defaultRimAlpha) end
        end
    end
    local backdrop=panel:CreateTexture(nil,"BACKGROUND",nil,2)
    backdrop:SetPoint("TOPLEFT",panel,"TOPLEFT",6,-6);backdrop:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-6,38)
    backdrop:SetColorTexture(.065,.055,.048,1)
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
    panel:HookScript("OnSizeChanged",function()if panel:IsVisible() then FitCrest() end end)
    crest:SetAlpha(.14);crest:Hide()
    local art,artFaction,artMode,effectArt,effectLayer
    local identityInset=0
    local function SceneInset()return identityInset>0 and identityInset+16 or 38 end
    local function FitEffect()
        if not effectArt or effectArt.style=="none" then if effectLayer then effectLayer.Stop() end;return end
        if not panel:IsVisible() then return end
        local w,h=panel:GetWidth()-12,panel:GetHeight()-6-SceneInset()
        if w<=0 or h<=0 then return end
        if not effectLayer then effectLayer=P.CreateEffectLayer(panel,backdrop) end
        effectLayer:SetFrameLevel(panel:GetFrameLevel()+3)
        effectLayer.Paint(effectArt,w,h,true,false)
    end
    effectHosts[panel]=function() if effectLayer then effectLayer.Refresh() end end
    panel:HookScript("OnSizeChanged",FitEffect)
    local function PaintMark()
        local aspect=P.PaintBackdropMark(crest,art,artFaction,false)
        if aspect then crestAspect=aspect;FitCrest() end
        if art and art.figure and not aspect then artMode="alternate" end
    end
    local function FitBackdrop()
        local w,h=panel:GetWidth(),panel:GetHeight()
        if art and Read(w) and Read(h) and type(w)=="number" and type(h)=="number" then
            artMode=P.PaintBackdrop(backdrop,art,artFaction,w-12,h-6-SceneInset(),true)
        end
    end
    panel:HookScript("OnSizeChanged",function()if panel:IsVisible() then FitBackdrop() end end)
    local portrait=panel:CreateTexture(nil,"ARTWORK",nil,1)
    portrait:SetSize(118,118);portrait:SetPoint("CENTER",panel,"CENTER",0,16)
    local caption=S.Text(panel,L("Character display"),11,C.muted)
    local captionInset=profileDecor and 14 or 10
    caption:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",7,captionInset);caption:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-7,captionInset)
    caption:SetJustifyH("CENTER");caption:SetWordWrap(false)
    local model,overlay,dragging,lastX,facing,zoom=nil,nil,false,nil,0,0
    local identity,scope,metadata,unit,requestedModel,requestedAt
    local ready=false
    local events=CreateFrame("Frame",nil,panel)
    local function StopDrag()
        dragging=false;lastX=nil
        if overlay then overlay:SetScript("OnUpdate",nil) end
    end
    local function Clear()
        ready=false;requestedModel=nil;requestedAt=nil;StopDrag()
        if model then model:SetScript("OnUpdate",nil);model:SetAlpha(0);Method(model,"ClearModel");model:Hide() end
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
    -- The model can load before anchor-driven dimensions settle. Refit once
    -- on the next visible frame, after load or size changes, without another
    -- SetUnit or permanent update loop. Retain the user's facing and zoom.
    local function QueueCamera()
        if not model or not ready or not panel:IsVisible() then return end
        model:SetScript("OnUpdate",function(self)
            self:SetScript("OnUpdate",nil)
            if not panel:IsVisible() or not ready or not requestedModel or not Current() then return end
            Camera();portrait:Hide();model:SetAlpha(1);overlay:Show()
            caption:SetText(L("Drag to rotate - Scroll to zoom"))
        end)
    end
    local modelW,modelH,modelTop,modelBottom
    local function FitModel()
        if not model then return end
        local w,h=panel:GetWidth(),panel:GetHeight()
        if not Read(w) or not Read(h) or type(w)~="number" or type(h)~="number" or w<=16 or h<=46 then return end
        if identityInset>0 then
            local width,height,top,bottom=P.ProfileViewport(w,h,identityInset)
            if modelW==width and modelH==height and modelTop==top and modelBottom==bottom then return end
            modelW,modelH,modelTop,modelBottom=width,height,top,bottom
            model:ClearAllPoints()
            model:SetSize(width,height)
            model:SetPoint("TOP",panel,"TOP",0,-top)
        else
            if modelW==false then return end
            modelW,modelH,modelTop,modelBottom=false,nil,nil,nil
            model:ClearAllPoints()
            model:SetPoint("TOPLEFT",panel,"TOPLEFT",8,-8)
            model:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-8,40)
        end
        QueueCamera()
    end
    -- Reflow native model bounds first, then the existing deferred camera fit.
    panel:HookScript("OnSizeChanged",function()FitModel();QueueCamera()end)
    function panel.SetIdentityInset(height)
        local nextInset=math.max(0,tonumber(height) or 0)
        if nextInset==identityInset then return end
        identityInset=nextInset
        backdrop:ClearAllPoints()
        backdrop:SetPoint("TOPLEFT",panel,"TOPLEFT",6,-6)
        backdrop:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-6,SceneInset())
        caption:ClearAllPoints()
        local captionY=identityInset>0 and identityInset+1 or captionInset
        caption:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",7,captionY)
        caption:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-7,captionY)
        portrait:ClearAllPoints()
        portrait:SetPoint("CENTER",panel,"CENTER",0,16+identityInset/2)
        FitModel()
        if panel:IsVisible() then FitBackdrop();FitCrest();FitEffect();QueueCamera() end
    end
    local function CreateModel()
        if model then return true end
        local ok,frame=pcall(CreateFrame,"PlayerModel",nil,panel)
        if not ok or not frame then return false end
        model=frame
        FitModel()
        model:SetFrameLevel(panel:GetFrameLevel()+1)
        model:SetAlpha(0);model:Hide()
        overlay=CreateFrame("Frame",nil,panel)
        overlay:SetAllPoints(model);overlay:SetFrameLevel(model:GetFrameLevel()+1)
        overlay:EnableMouse(true);overlay:EnableMouseWheel(true);overlay:Hide()
        model:SetScript("OnModelLoaded",function()
            if not panel:IsVisible() or not requestedModel or not Current() then return end
            ready=true;requestedAt=nil;QueueCamera()
        end)
        model:HookScript("OnSizeChanged",QueueCamera)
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
        if nextUnit==unit and requestedModel==useModel and not force then
            if ready then return end
            -- Do not keep restarting a model which is still loading. Retry
            -- on the next real paint after a bounded grace period, not a timer.
            local now=Call(GetTime)
            if requestedModel and type(now)=="number" and type(requestedAt)=="number"
                and now>=requestedAt and now-requestedAt<1 then return end
        end
        Clear();unit=nextUnit
        local hasPortrait=P.PaintPortrait(portrait,identity,scope,metadata)
        portrait:Show()
        caption:SetText(L(hasPortrait and "Character portrait" or "Character model unavailable"))
        if useModel and CreateModel() then
            requestedModel=useModel;requestedAt=Call(GetTime)
            FitModel()
            model:Show()
            if not Method(model,"SetUnit",unit) then Clear() end
        end
    end
    -- Only the owning player's profile exposes this preference. The model
    -- mouse overlay and decorative effects remain below the control.
    local modelToggle=S.Action(panel,"3D","footer")
    modelToggle:SetSize(36,26)
    modelToggle:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-10,-10)
    modelToggle:SetFrameLevel(panel:GetFrameLevel()+5)
    modelToggle:Hide()
    local function PaintModelToggle()
        local enabled=not ns.Settings or not ns.Settings.Get or ns.Settings.Get("profileShowModel")~=false
        modelToggle:SetAlpha(enabled and 1 or .65)
    end
    modelToggle:SetScript("OnClick",function()
        if not ns.Settings or not ns.Settings.Get or not ns.Settings.Set then return end
        ns.Settings.Set("profileShowModel",not ns.Settings.Get("profileShowModel"))
        PaintModelToggle()
        Refresh(true)
    end)
    ns.Tooltips.Bind(modelToggle,function()
        return {title=L("Live character model"),detail=L((not ns.Settings or not ns.Settings.Get or ns.Settings.Get("profileShowModel")) and "Switch to the static portrait." or "Switch to the live 3D model.")}
    end)
    function panel.FocusModelToggle()
        if modelToggle:IsVisible() and ns.Feedback then ns.Feedback.PulseTarget(modelToggle) end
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
        Clear();unit=nil;registered=false;events:UnregisterAllEvents()
    end
    events:SetScript("OnEvent",function(_,event,changed)
        if event=="UNIT_MODEL_CHANGED" and (not Read(changed) or changed~=unit) then return end
        if event=="PLAYER_EQUIPMENT_CHANGED" or event=="UPDATE_SHAPESHIFT_FORM" then
            if unit~="player" then return end
        end
        -- A target/focus switch cannot change an already verified model
        -- whose unit token is still the same (especially the local player).
        if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_FOCUS_CHANGED" then
            if UnitFor(identity,scope)==unit then return end
        end
        Refresh(true)
    end)
    panel:SetScript("OnHide",Stop)
    function panel.Stop() Stop() end
    function panel.Reparent(host)
        if panel:GetParent()==host then return end
        panel:SetParent(host);panel:SetFrameLevel(host:GetFrameLevel()+1)
        panel.SetIdentityInset(0)
        if model then model:SetFrameLevel(panel:GetFrameLevel()+1) end
        if overlay then overlay:SetFrameLevel(model:GetFrameLevel()+1) end
        modelToggle:SetFrameLevel(panel:GetFrameLevel()+5)
        if portraitFrame then portraitFrame:SetFrameLevel(panel:GetFrameLevel()+4) end
    end
    function panel.Paint(id,kind,info,appearance,own)
        if id~=identity or kind~=scope then Clear();unit=nil;facing=0;zoom=0 end
        identity,scope,metadata=id,kind,info
        modelToggle:SetShown(own==true and kind=="LOCAL" and ns.Settings~=nil and type(ns.Settings.Get)=="function" and type(ns.Settings.Set)=="function")
        PaintModelToggle()
        local faction=info and info.faction
        local tint=not ns.Settings or ns.Settings.Get("profileFactionBackdrop")~=false
        art=appearance and appearance.background or {id=tint and "faction" or "bronze"}
        artFaction=faction
        FitBackdrop()
        PaintMark()
        P.PaintBorder(border,appearance and appearance.border)
        if portraitFrame then
            local selected=appearance and appearance.border
            local ornate=profileFrameWanted and (not selected or selected.id=="bronze")
            portraitFrame:SetShown(ornate)
            if defaultRim then defaultRim:SetAlpha(ornate and 0 or defaultRimAlpha) end
        end
        effectArt=appearance and appearance.effect;FitEffect()
        if panel:IsVisible() then
            if kind=="LOCAL" then Register()
            elseif registered then registered=false;events:UnregisterAllEvents() end
            Refresh(false)
        end
        return artMode
    end
    panel:Hide()
    return panel
end
