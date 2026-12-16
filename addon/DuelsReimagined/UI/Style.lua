local _, ns = ...

-- ONE look owner for the entire addon. Every color is a semantic token;
-- no page, theme or integration makes an independent paint engine.
local Style = {}
ns.Style = Style

-- Shared rank artwork: the approved full crests and a compact, aspect-safe
-- crop of their upper insignia. The compact mode omits the baked nameplate
-- and empty division plaque; surrounding native text carries the rank.
do
    local root="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Ranks\\"
    local art={
        [0]={"Unranked.png",60,16,452,394},
        [1]={"Aspirant.png",65,12,442,364},
        [2]={"Contender.png",64,12,446,356},
        [3]={"Veteran.png",44,12,468,364},
        [4]={"Duelist.png",73,12,440,355},
        [5]={"Master.png",33,12,479,372},
        [6]={"Grandmaster.png",18,12,494,352},
    }
    function Style.PaintRankArt(texture,slot,compact,size)
        local entry=art[slot]
        if not entry then texture:Hide();return false end
        texture:SetTexture(root..entry[1])
        local x1,y1,x2,y2=0,0,512,512
        if compact then x1,y1,x2,y2=entry[2],entry[3],entry[4],entry[5] end
        texture:SetTexCoord(x1/512,x2/512,y1/512,y2/512)
        local w,h=x2-x1,y2-y1
        local scale=math.max(1,size)/math.max(w,h)
        texture:SetSize(w*scale,h*scale)
        if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
        if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
        texture:Show()
        return true
    end

    -- Exact source nameplate bounds (512px artwork) and a text-free
    -- horizontal strip from the same plaque. The approved English crest
    -- stays untouched; only full crests with a real translation need a cover.
    local plaques={
        [0]={"Unranked",94,411,420,457,459},
        [1]={"Aspirant",122,374,390,409,410},
        [2]={"Contender",123,372,390,406,407},
        [3]={"Veteran",126,374,390,409,410},
        [4]={"Duelist",127,373,385,405,408},
        [5]={"Master",127,375,385,407,409},
        [6]={"Grandmaster",104,363,408,395,397},
    }
    function Style.PaintRankNameplate(host,texture,slot,compact,size)
        local entry=not compact and plaques[slot]
        local source=entry and entry[1]
        local title=source and ns.Localization and ns.Localization.Text(source)
        local parts=host.localizedRankNameplate
        if not title or title==source then
            if parts then parts.cover:Hide();parts.label:Hide() end
            return
        end
        local x1,y1,x2,y2,strip=entry[2],entry[3],entry[4],entry[5],entry[6]
        local scale=math.max(1,size)/512
        local w,h=(x2-x1)*scale,(y2-y1)*scale
        local fontSize=math.max(6,math.min(24,math.floor(h*.90+.5)))
        if not parts then
            local cover=host:CreateTexture(nil,"ARTWORK",nil,2)
            local label=Style.Text(host,"",fontSize,Style.color.pale,true)
            label:SetJustifyH("CENTER");label:SetWordWrap(false)
            parts={cover=cover,label=label};host.localizedRankNameplate=parts
        end
        local cover,label=parts.cover,parts.label
        cover:SetTexture(root..art[slot][1])
        cover:SetTexCoord(x1/512,x2/512,(strip+.5)/512,(strip+1.5)/512)
        cover:ClearAllPoints();cover:SetPoint("TOPLEFT",texture,"TOPLEFT",x1*scale,-y1*scale)
        cover:SetSize(w,h)
        label:ClearAllPoints();label:SetAllPoints(cover)
        Style.ResizeText(label,fontSize)
        label:SetText(title)
        Style.ConstrainText(label,w,h,6)
        cover:Show();label:Show()
    end
end

local function Hex(code)
    return {
        tonumber(code:sub(1, 2), 16) / 255,
        tonumber(code:sub(3, 4), 16) / 255,
        tonumber(code:sub(5, 6), 16) / 255, 1,
    }
end

-- Duel Hall is the single, user-approved house look. Keep one semantic
-- palette and one repaint owner; future looks can join this registry later.
-- Reference: approved in-game artwork (2026-11-21), not legacy preview skins.
local duelHall = {
        -- Source-matched near-black + gilt, not the former sepia/brown wash.
        gold="E7B53D", goldDim="986E38", red="BB1712",
        pale="FFDA8B", text="F4F1EB", muted="B8B6B4",
        window="0F1011", rail="0D0E0F", nav="171719",
        body="101112", header="090A0B", footer="090A0B",
        selected="5B3706", hover="2D251B", button="690D09",
        shellEdge="B88A48", border="4F4132",
        tabActive="744800", tabText="FFF0D0", tabMuted="DDD7CB",
        headerText="F7F5F0", headerMuted="BFC0BF",
        footerText="F4F1EB", footerMuted="A7A9AA",
        buttonText="FFE6B5", track="4F5052",
}

-- Stable table identities are important. Registered widgets hold references
-- to these colors and repaint in place on live look changes.
Style.color = {}
for token, code in pairs(duelHall) do Style.color[token] = Hex(code) end
local C = Style.color
local colorTextures, fontStrings, pixelEdges = {}, {}, {}
local activeThemeFont
local themeApplied=false
-- Shared bounded-label measurement; no permanent OnUpdate or duplicate font engine.
-- Restricted text can produce a secret width even from ordinary font APIs.
-- Check before EVERY comparison or arithmetic, and fail closed on refusal.
local function ReadableNumber(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return false end
    end
    return type(v)=="number"
end
local function FitLabelFont(entry)
    local fit = entry.fit
    if not fit then return end
    local fs = entry.label
    local face, size, flags = fs:GetFont()
    if not face or not ReadableNumber(size) then return end
    local room = fit.width
    if not room then
        local ok,width=pcall(fit.button.GetWidth,fit.button)
        if not ok or not ReadableNumber(width) then return end
        room=width-fit.left-fit.right-3
    end
    room=math.max(1,room)
    local wrapped = fit.wrap and fit.height and type(fs.GetStringHeight)=="function"
    local measure = wrapped and fs.GetStringHeight or fs.GetUnboundedStringWidth or fs.GetStringWidth
    local limit = wrapped and fit.height or room
    if not measure then return end
    -- A bounded FontString can report only the displayed lines, concealing
    -- its ellipsis. Measure the natural wrapped height at the same width.
    -- Restore geometry even if a font/client does not expose a readable size.
    if wrapped then
        local natural=measure
        measure=function(region)
            local h=region:GetHeight()
            if not ReadableNumber(h) then return nil end
            region:SetHeight(0)
            local good,value=pcall(natural,region)
            pcall(region.SetHeight,region,h)
            if good then return value end
        end
    end
    local current = size
    -- The wrap opt-in may need a little additional room at very large
    -- user font scales. Do not change the ordinary single-line policy.
    local minimum=fit.minimum
    while true do
        local ok,width=pcall(measure,fs)
        if not ok or not ReadableNumber(width) then return end
        local truncated=false
        if wrapped and type(fs.IsTruncated)=="function" then
            local known,value=pcall(fs.IsTruncated,fs)
            if known and type(value)=="boolean" and (type(issecretvalue)~="function" or not issecretvalue(value)) then truncated=value end
        end
        if width<=limit and (not fit.height or current<=fit.height) and not truncated then return end
        if current<=minimum then return end
        current = math.max(minimum, current - 0.75)
        if not fs:SetFont(face, current, flags or "") then break end
    end
end

function Style.Pixel(region, physicalPixels)
    local scale = region and region.GetEffectiveScale and region:GetEffectiveScale() or 1
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    return (physicalPixels or 1) / scale
end

function Style.RefreshPixelEdges()
    for _, entry in ipairs(pixelEdges) do
        local unit = Style.Pixel(entry.parent, entry.pixels)
        for _, region in ipairs(entry.horizontal) do region:SetHeight(unit) end
        for _, region in ipairs(entry.vertical) do region:SetWidth(unit) end
    end
end

local function RegisterTexture(region, color, mode)
    for token, value in pairs(C) do
        if value == color then
            colorTextures[#colorTextures+1] = { region=region, token=token, mode=mode }
            return
        end
    end
end

local function RegisterFont(label, size, color, outline, role)
    local token
    for name, value in pairs(C) do if value == color then token = name; break end end
    local entry = {
        label=label, token=token, size=size, outline=outline, role=role,
    }
    fontStrings[#fontStrings+1] = entry
    -- Deferred windows/tabs may be created long after the active theme has
    -- been selected. Inherit it now, without repainting every other label.
    if themeApplied and Style.RefreshFontEntry then Style.RefreshFontEntry(entry) end
end

function Style.Fill(parent, color, layer)
    local region = parent:CreateTexture(nil, layer or "BACKGROUND")
    region:SetAllPoints(parent)
    region:SetColorTexture(unpack(color))
    RegisterTexture(region, color)
    return region
end

-- A tiny neutral icon shares the same live tint registry as all other skins.
function Style.TintedImage(parent, path, color, layer)
    local tex = parent:CreateTexture(nil, layer or "ARTWORK")
    tex:SetTexture(path)
    tex:SetVertexColor(unpack(color))
    RegisterTexture(tex, color, "vertex")
    return tex
end

function Style.Border(parent, color, thickness)
    local c, physical = color or C.border, thickness or 1
    local w = Style.Pixel(parent, physical)
    local edges = {}
    for _, spec in ipairs({
        { "TOPLEFT", "TOPRIGHT", true },
        { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false },
        { "TOPRIGHT", "BOTTOMRIGHT", false },
    }) do
        local edge = parent:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(unpack(c))
        RegisterTexture(edge, c)
        edge:SetPoint(spec[1], parent, spec[1])
        edge:SetPoint(spec[2], parent, spec[2])
        if spec[3] then edge:SetHeight(w) else edge:SetWidth(w) end
        edges[#edges+1] = edge
    end
    pixelEdges[#pixelEdges+1] = {
        parent=parent, pixels=physical,
        horizontal={edges[1], edges[2]}, vertical={edges[3], edges[4]},
    }
end


-- Neutral 128x128 TGA atlas: four 64x64 alpha masks (solid, sheen,
-- lower shade and beveled rim). All RGB is WHITE. These are geometry only:
-- the theme owner supplies every color through vertex tint on each repaint.
local SKIN_ATLAS = "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\NeutralMasks.tga"
local masks = {
    face = { 0, 0 }, shine = { 64, 0 },
    shade = { 0, 64 }, rim = { 64, 64 },
}
local cuts = { 0, 16, 48, 64 }

-- Nine-slice geometry keeps soft corners a constant physical UI size when
-- a panel or tab grows. Every piece is a normal non-interactive texture on
-- its existing owner, so no child frame can cover icons or mouse targets.
function Style.SkinMask(parent, color, mask, layer, sublevel, corner, inset)
    local origin = masks[mask]
    assert(origin, "Unknown Duels skin mask: " .. tostring(mask))
    corner = corner or 11
    inset = inset or 0
    local tiles = {}
    for y = 1, 3 do
        for x = 1, 3 do
            local tex = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 1)
            tex:SetTexture(SKIN_ATLAS)
            tex:SetTexCoord(
                (origin[1] + cuts[x]) / 128, (origin[1] + cuts[x + 1]) / 128,
                (origin[2] + cuts[y]) / 128, (origin[2] + cuts[y + 1]) / 128)
            tex:SetVertexColor(unpack(color))
            RegisterTexture(tex, color, "vertex")
            tiles[#tiles + 1] = tex
        end
    end
    local tl, t, tr, l, m, r, bl, b, br = unpack(tiles)
    tl:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
    tl:SetSize(corner, corner)
    tr:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -inset)
    tr:SetSize(corner, corner)
    bl:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, inset)
    bl:SetSize(corner, corner)
    br:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
    br:SetSize(corner, corner)

    t:SetPoint("TOPLEFT", tl, "TOPRIGHT")
    t:SetPoint("TOPRIGHT", tr, "TOPLEFT")
    t:SetHeight(corner)
    b:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT")
    b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    b:SetHeight(corner)
    l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT")
    l:SetPoint("BOTTOMLEFT", bl, "TOPLEFT")
    l:SetWidth(corner)
    r:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT")
    r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    r:SetWidth(corner)
    m:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT")
    m:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")

    local group = { regions=tiles, alpha=1 }
    function group:SetAlpha(alpha)
        self.alpha = math.max(0, math.min(1, alpha or 0))
        for _, tex in ipairs(self.regions) do tex:SetAlpha(self.alpha) end
    end
    function group:GetAlpha() return self.alpha end
    return group
end

-- A single skin primitive for tab selections, action buttons, content
-- surfaces, Options cards, Community cards and Patch Notes panels.
-- It also exposes the standard GetAlpha/SetAlpha contract used by Motion,
-- preserving existing hover, pressed and selected-state animations.
-- Restrained second metal lip: pixel-width bevel lines, all theme-bound.
-- Unlike a stretched bitmap these anchors follow resizing and UI scale.
-- Shared static depth policy. Keep all existing masks, alpha contracts and
-- zero-strength opt-outs; artwork-backed/private palettes retain their paint.
-- Reference: Polestar's semantic surface roles and Social Diary's single
-- surface owner. This is our existing skin renderer, not a second theme.
local depthProfiles={
    [C.body]={shine=.24,shade=.24,rim=.82},
    [C.nav]={shine=.32,shade=.28,rim=.86},
    [C.button]={shine=.52,shade=.42,rim=.97},
    [C.selected]={shine=.38,shade=.30,rim=.92},
}
local function DepthStrength(value,baseline,minimum)
    if value==nil then return baseline end
    if value<=0 or not minimum then return value end
    return math.max(value,minimum)
end
function Style.Skin(parent, fill, opts)
    opts = opts or {}
    local corner, inset = opts.corner or 11, opts.inset or 0
    local depth=not opts.smooth and opts.depth~=false and depthProfiles[fill] or nil
    local strengths = {
        1, DepthStrength(opts.shine,.40,depth and depth.shine),
        DepthStrength(opts.shade,.28,depth and depth.shade),
        DepthStrength(opts.rim,.80,depth and depth.rim),
    }
    if opts.smooth then strengths[2], strengths[3] = 0, 0 end
    local function Layer(index,color,mask,layer,sublevel)
        if strengths[index]<=0 then
            -- A permanently invisible nine-slice never needs native regions.
            -- Keep the group contract/order for existing callers and motion.
            return {regions={},alpha=0,SetAlpha=function()end,GetAlpha=function()return 0 end}
        end
        return Style.SkinMask(parent,color,mask,layer,sublevel,corner,inset)
    end
    local face = Layer(1,fill,"face","BACKGROUND",1)
    local shine = Layer(2,opts.light or C.headerText,"shine","BACKGROUND",2)
    local shade = Layer(3,opts.dark or C.window,"shade","BACKGROUND",3)
    local rim = Layer(4,opts.edge or C.goldDim,"rim","BORDER",0)
    -- Large window canvases must not scale the 64px shine/shade masks
    -- across hundreds of pixels: their quantized rows become horizontal
    -- bands. Keep the rounded face/rim, with short edge fades and a neutral
    -- solid center. This is deliberately opt-in: small interactive controls
    -- retain their established 9-slice lighting and feedback.
    if opts.smooth then
        local function EdgeFade(top, height, bright, alpha)
            local tex = parent:CreateTexture(nil, "BACKGROUND", nil, 4)
            tex:SetTexture("Interface\\Buttons\\WHITE8X8")
            tex:SetVertexColor(1, 1, 1, 1)
            local edge = corner + inset
            if top then
                tex:SetPoint("TOPLEFT", parent, "TOPLEFT", edge, -inset)
                tex:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -edge, -inset)
            else
                tex:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", edge, inset)
                tex:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -edge, inset)
            end
            tex:SetHeight(height)
            if tex.SetGradient and CreateColor then
                local r = bright and 1 or 0
                local lit = CreateColor(r, r, r, alpha)
                local clear = CreateColor(r, r, r, 0)
                -- WoW gradient arguments are bottom color then top color.
                tex:SetGradient("VERTICAL", top and clear or lit,
                    top and lit or clear)
            else
                -- Unsupported clients get an even, line-free dark fill.
                tex:Hide()
            end
        end
        EdgeFade(true, 112, true, 0.024)
        EdgeFade(false, 88, false, 0.045)
    end
    local groups = { face, shine, shade, rim }
    local skin = { alpha=1, groups=groups }
    function skin:SetAlpha(a)
        self.alpha = math.max(0, math.min(1, a or 0))
        for i, part in ipairs(self.groups) do
            part:SetAlpha(self.alpha * strengths[i])
        end
    end
    function skin:GetAlpha() return self.alpha end
    skin:SetAlpha(opts.alpha == nil and 1 or opts.alpha)
    return skin
end

-- Optional atmospheric scenery, deliberately separate from panel geometry,
-- controls, unlock state and gameplay. A single reusable non-interactive
-- texture per owner; anchor inside the rim and crop, never stretch a scene.
-- Decorative panel artwork has its own visual registry. Profile rewards
-- and player background selections never control these scenes.
-- Unknown keys leave the normal skin intact; no profile art fallback.
do
local sceneRoot="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Atmosphere\\"
local scenes={
    activity={path=sceneRoot.."HallActivity.png",aspect=4,alpha=.52},
    leaderboard={path=sceneRoot.."HallLeaderboard.png",aspect=4,alpha=.52},
    progression={path=sceneRoot.."HallProgression.png",aspect=8,alpha=.47},
    profileGraph={path="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileGraph.png",aspect=4.76,alpha=.55},
    placement={path="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelPlacementPanel.png",aspect=3,alpha=.94,maxAlpha=.94},
    careerFirst={path=sceneRoot.."CareerFirstVictory.png",aspect=4,alpha=.55},
    careerBattle={path=sceneRoot.."CareerBattleTested.png",aspect=4,alpha=.55},
    careerStreak={path=sceneRoot.."CareerStreak.png",aspect=4,alpha=.55},
    careerLegacy={path=sceneRoot.."CareerVictoryLegacy.png",aspect=4,alpha=.55},
    careerRank={path=sceneRoot.."CareerRank.png",aspect=4,alpha=.55},
    careerChampion={path=sceneRoot.."CareerChampion.png",aspect=4,alpha=.55},
}
function Style.Atmosphere(parent,scene,opts)
    opts=opts or {}
    local existing=parent._duelsAtmosphere
    if existing then existing:SetScene(scene);return existing end
    local texture=parent:CreateTexture(nil,"BACKGROUND",nil,4)
    local inset=opts.inset or 6
    local top=opts.top or inset
    local right=opts.right or inset
    local rightFit=opts.fit=="right"
    local leftCrop=opts.fit=="left"
    if rightFit then
        texture:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-right,-top)
    else
        texture:SetPoint("TOPLEFT",parent,"TOPLEFT",inset,-top)
    end
    texture:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-right,inset)
    local tint=math.max(0,math.min(1,opts.tint or .88))
    texture:SetVertexColor(tint,tint,tint,1)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    local view={texture=texture,enabled=true,populated=false,strength=0,sourceAspect=1}
    parent._duelsAtmosphere=view
    -- Feather the scene itself rather than paint a rectangular image over
    -- the skin. A single optional mask follows the actual scene geometry;
    -- its gradient remains independent of the scene's aspect crop.
    if opts.integrated and parent.CreateMaskTexture and texture.AddMaskTexture then
        local ok,mask=pcall(function()
            local m=parent:CreateMaskTexture()
            if not m then return nil end
            m:SetTexture(sceneRoot.."PanelFadeMask.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(texture)
            texture:AddMaskTexture(m)
            return m
        end)
        if ok then view.mask=mask end
    end
    local function Fit()
        local w,h=parent:GetWidth()-inset-right,parent:GetHeight()-top-inset
        if w<=0 or h<=0 then texture:Hide();return end
        local aspect=w/h
        local sourceAspect=view.sourceAspect
        local l,r,t,b=0,1,0,1
        if rightFit then
            -- Narrative cards keep the whole height of their illustration.
            -- On narrow cards crop the quiet left edge, never the subject.
            texture:SetWidth(math.min(w,h*sourceAspect))
            l=math.max(0,1-aspect/sourceAspect)
        elseif aspect<sourceAspect then
            if leftCrop then r=aspect/sourceAspect
            else local crop=(1-aspect/sourceAspect)/2;l,r=crop,1-crop end
        elseif aspect>sourceAspect then
            local crop=(1-sourceAspect/aspect)/2;t,b=crop,1-crop
        end
        texture:SetTexCoord(l,r,t,b)
        texture:SetShown(view.enabled and view.available==true)
    end
    local function PaintAlpha()
        texture:SetAlpha(view.strength*(view.populated and .44 or 1))
    end
    function view:SetScene(id)
        -- A rejected optional scene stays on the existing bronze panel.
        -- Do not repeatedly submit a rejected path during ordinary refreshes.
        if self.scene==id and self.resolved then return end
        self.resolved=true
        self.scene=id
        local art=scenes[id]
        self.available=false
        if art then
            local ok,result=pcall(texture.SetTexture,texture,art.path)
            self.available=ok and result~=false
            if not self.available then
                -- Hide and detach the rejected optional art; never replace the
                -- player's scene with unrelated art or remove the base skin.
                pcall(texture.SetTexture,texture,nil)
            end
            self.sourceAspect=opts.aspect or art.aspect
            self.strength=math.max(0,math.min(art.maxAlpha or .55,opts.alpha or art.alpha))
        else
            self.strength=0
        end
        PaintAlpha();Fit()
    end
    -- Populated panels retain atmosphere at a substantially lower contrast.
    -- This uses the same texture and does not alter child controls or text.
    function view:SetPopulated(populated)
        self.populated=populated==true;PaintAlpha()
    end
    function view:SetShown(shown)
        self.enabled=shown==true;Fit()
    end
    parent:HookScript("OnSizeChanged",Fit)
    view:SetScene(scene)
    return view
end
end -- atmospheric artwork registry scope

-- Opt-in entrance for a small group of already constructed content cards.
-- One transient tween; existing shine/rim textures, no geometry or timers.
function Style.PanelEntrance(owner,cards)
    local M=ns.Motion
    local key={}
    local played,running=false,false
    local entries={}
    for i,card in ipairs(cards) do
        local skin=card.skin
        entries[i]={frame=card.frame,shine=skin.groups[2],rim=skin.groups[4],
            alpha=card.frame:GetAlpha(),shineAlpha=skin.groups[2]:GetAlpha(),
            rimAlpha=skin.groups[4]:GetAlpha()}
    end
    local function Reduced()
        return ns.Settings and ns.Settings.Get("reduceMotion")==true
    end
    local function Finish()
        M.Stop(key)
        if running then
            running=false
            for _,e in ipairs(entries) do
                e.frame:SetAlpha(e.alpha)
                e.shine:SetAlpha(e.shineAlpha)
                e.rim:SetAlpha(e.rimAlpha)
                e.phase=nil
            end
        end
    end
    owner:HookScript("OnHide",function()
        Finish();played=false
    end)
    local function Paint(_,p)
        if p>=1 or Reduced() or not owner:IsVisible() then Finish();return end
        local elapsed=p*.475
        for i,e in ipairs(entries) do
            local q=math.max(0,math.min(1,(elapsed-(i-1)*.065)/.28))
            -- Avoid writing unchanged cards while waiting or after arrival.
            if q~=e.phase then
                e.phase=q
                local pulse=math.sin(math.pi*q)
                e.frame:SetAlpha(e.alpha*(.78+.22*q))
                e.shine:SetAlpha(e.shineAlpha+(1-e.shineAlpha)*.72*pulse)
                e.rim:SetAlpha(e.rimAlpha+(1-e.rimAlpha)*pulse)
            end
        end
    end
    return function(skip)
        if played or not owner:IsVisible() then return end
        played=true
        if skip or Reduced() or #entries==0 then return end
        running=true
        Paint(nil,0)
        M.Value(key,0,1,.475,Paint)
    end
end

-- One reusable live feedback surface ABOVE 9-sliced painted buttons.
-- The older Style.Skin overlays lived in BACKGROUND/BORDER and were hidden
-- by the approved ARTWORK-level artwork plaque. All hover/selected colors
-- now stay visible while native buttons and icons retain their input owner.
function Style.FeedbackOverlay(parent, opts)
    opts = opts or {}
    local corner, inset = opts.corner or 10, opts.inset or 2
    local sheen = Style.SkinMask(parent, opts.fill or C.gold,
        "shine", "OVERLAY", 0, corner, inset)
    local edge = Style.SkinMask(parent, opts.edge or C.gold,
        "rim", "OVERLAY", 1, corner, inset)
    local region = { alpha=0 }
    function region:SetAlpha(value)
        self.alpha = math.max(0, math.min(1, value or 0))
        sheen:SetAlpha(self.alpha * (opts.shine or 0.65))
        edge:SetAlpha(self.alpha * (opts.rim or 0.90))
    end
    function region:GetAlpha() return self.alpha end
    function region:SetColors(fill, rim)
        for _, t in ipairs(sheen.regions) do t:SetVertexColor(unpack(fill)) end
        for _, t in ipairs(edge.regions) do t:SetVertexColor(unpack(rim)) end
        self:SetAlpha(self.alpha)
    end
    region:SetAlpha(opts.alpha or 0)
    return region
end

-- Purpose-built texture atlas pieces, authored independently from the
-- approved screenshot. Each surface is a 9-slice so corners keep their
-- sculpted depth at different window sizes; buttons and labels stay native.
-- Artwork-derived artwork supplied by the project owner (2026-11-21).
-- Sprite boundaries refer to the actual approved screenshot extraction, not
-- imagined brush strokes. The native Lua state and controls still own input.
local PLATE_ROOT = "Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local PLATE_ATLAS = PLATE_ROOT .. "DuelAtlas.png"
local PROFILE_PLATES="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfilePlates.png"
local RECORDS_HEADER = PLATE_ROOT .. "RecordsHeader.png"
local RECORDS_SELECTED = PLATE_ROOT .. "RecordsSelected.png"
local PLATES = {
    glassDropdownPanel = {path=PLATE_ROOT.."RecordsGlass.png",w=176,h=80,cutX=80,cutY=32,atlasX=0,atlasY=0,atlasW=256,atlasH=256},
    glassDropdownSelection = {path=PLATE_ROOT.."RecordsGlass.png",w=128,h=48,cutX=16,cutY=12,atlasX=0,atlasY=96,atlasW=256,atlasH=256},
    glassDropdownKeycap = {path=PLATE_ROOT.."RecordsGlass.png",w=48,h=28,cutX=8,cutY=8,atlasX=144,atlasY=128,atlasW=256,atlasH=256},
    profileShell = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=64, atlasY=64, atlasW=1024, atlasH=512 },
    profilePortrait = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=320, atlasY=64, atlasW=1024, atlasH=512 },

    profilePanel = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=832, atlasY=64, atlasW=1024, atlasH=512 },
    profileTabOn = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=64, atlasY=320, atlasW=1024, atlasH=512 },
    profileTabOff = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=320, atlasY=320, atlasW=1024, atlasH=512 },
    profileMetrics = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=576, atlasY=320, atlasW=1024, atlasH=512 },
    profileSlot = { path=PROFILE_PLATES, w=128, h=128, cutX=32, cutY=32, atlasX=832, atlasY=320, atlasW=1024, atlasH=512 },
    -- Original button surfaces share identical padded slice geometry across states.
    -- Panel and shell art retain their approved independent atlas.
    studioAccordion = { path=PLATE_ROOT .. "StudioButtons.png", w=120, h=120, cutX=32, cutY=32, atlasX=4, atlasY=4, atlasW=256, atlasH=256 },
    studioExpanded = { path=PLATE_ROOT .. "StudioPlates.png", w=64, h=64, cutX=14, cutY=14, atlasX=64, atlasY=0, atlasW=256, atlasH=128 },
    studioCard = { path=PLATE_ROOT .. "StudioPlates.png", w=64, h=64, cutX=14, cutY=14, atlasX=128, atlasY=0, atlasW=256, atlasH=128 },
    studioShell = { path=PLATE_ROOT .. "StudioPlates.png", w=64, h=64, cutX=14, cutY=14, atlasX=192, atlasY=0, atlasW=256, atlasH=128 },
    studioPrimary = { path=PLATE_ROOT .. "StudioButtons.png", w=120, h=120, cutX=32, cutY=32, atlasX=4, atlasY=132, atlasW=256, atlasH=256 },
    commandCard = { path=PLATE_ROOT .. "CommandCenterFinish.png", w=64, h=64, cutX=12, cutY=12, atlasX=0, atlasY=144, atlasW=1024, atlasH=256 },
    commandBanner = { path=PLATE_ROOT .. "CommandCenterFinish.png", w=64, h=64, cutX=14, cutY=14, atlasX=72, atlasY=144, atlasW=1024, atlasH=256 },
    commandSelected = { path=PLATE_ROOT .. "CommandCenterEdges.png", w=244, h=75, cutX=23, cutY=20, atlasX=0, atlasY=0, atlasW=256, atlasH=128 },
    commandUtility = { path=PLATE_ROOT .. "UtilityAction.tga", w=240, h=112, cutX=56, cutY=44, atlasX=8, atlasY=8, atlasW=256, atlasH=128 },
    commandActionSecondary = { path=PLATE_ROOT .. "UtilityActionNeutral.tga", w=240, h=112, cutX=56, cutY=44, atlasX=8, atlasY=8, atlasW=256, atlasH=128 },
    commandTrack = { path=PLATE_ROOT .. "CommandCenterPolish.png", w=24, h=48, cutX=10, cutY=12, atlasX=420, atlasY=170, atlasW=1024, atlasH=512 },
    commandThumb = { path=PLATE_ROOT .. "CommandCenterPolish.png", w=24, h=48, cutX=10, cutY=12, atlasX=456, atlasY=170, atlasW=1024, atlasH=512 },
    studioSelected = { path=PLATE_ROOT .. "StudioButtons.png", w=120, h=120, cutX=32, cutY=32, atlasX=132, atlasY=4, atlasW=256, atlasH=256 },
    studioControl = { path=PLATE_ROOT .. "StudioButtons.png", w=120, h=120, cutX=32, cutY=32, atlasX=132, atlasY=132, atlasW=256, atlasH=256 },
    organizerHero = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=20, cutY=20, atlasX=0, atlasY=0, atlasW=512, atlasH=512 },
    organizerPanel = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=20, cutY=20, atlasX=256, atlasY=0, atlasW=512, atlasH=512 },
    organizerClockGreen = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=20, cutY=20, atlasX=0, atlasY=128, atlasW=512, atlasH=512 },
    organizerClockNeutral = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=20, cutY=20, atlasX=256, atlasY=128, atlasW=512, atlasH=512 },
    organizerStageIdle = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=34, cutY=34, atlasX=0, atlasY=256, atlasW=512, atlasH=512 },
    organizerStageActive = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=34, cutY=34, atlasX=256, atlasY=256, atlasW=512, atlasH=512 },
    organizerStageDone = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=34, cutY=34, atlasX=0, atlasY=384, atlasW=512, atlasH=512 },
    organizerStageWarning = { path=PLATE_ROOT .. "TournamentOrganizerArt.tga", w=256, h=128, cutX=34, cutY=34, atlasX=256, atlasY=384, atlasW=512, atlasH=512 },
    -- A dedicated, power-of-two copper rim with a transparent center:
    -- 9-sliced on ONE non-interactive frame, not repeated corner stamps.
    shellCopper = { path=PLATE_ROOT .. "DuelFrameRim.png",
        w=512, h=512, cutX=56, cutY=56 },
    languageShell = { path=PLATE_ROOT .. "LanguagePickerArt.tga",
        w=64, h=64, cutX=24, cutY=24, atlasX=0, atlasY=0, atlasW=128, atlasH=128 },
    -- Procedural hall is kept ONLY for generic red controls (Close, header X).
    -- The primary Hall destination has its own literal artwork-image region.
    hall = { path=PLATE_ROOT .. "DuelHallButton.tga", w=256, h=128, cutX=30, cutY=28 },
    gold = { path=PLATE_ATLAS, w=256, h=64, cutX=24, cutY=16,
        atlasX=256, atlasY=0, atlasW=512, atlasH=256 },
    dark = { path=PLATE_ATLAS, w=256, h=64, cutX=24, cutY=16,
        atlasX=256, atlasY=64, atlasW=512, atlasH=256 },
    -- Showdown archive uses isolated, existing detailed artwork. Keep the
    -- metalwork separate from the material and all dynamic text.
    showdownArchiveRim = { path=PLATE_ROOT .. "NotificationArt.png",
        w=792,h=356,cutX=58,cutY=48,atlasX=8,atlasY=8,atlasW=1024,atlasH=512 },
    showdownArchivePlaque = { path=PLATE_ROOT .. "DuelHUDPremiumParts.png",
        w=618,h=58,cutX=25,cutY=18,atlasX=26,atlasY=162,atlasW=1024,atlasH=512 },
    -- Browse-only metallic relief, transparent corners and no baked labels.
    browsePrimary = { path=PLATE_ROOT .. "TournamentBrowseArt.png",
        w=256, h=64, cutX=20, cutY=16, atlasX=256, atlasY=120, atlasW=512, atlasH=256 },
    browseCard = { path=PLATE_ROOT .. "TournamentBrowseArt.png",
        w=256, h=64, cutX=20, cutY=16, atlasX=256, atlasY=190, atlasW=512, atlasH=256 },
    cardBody = { path=PLATE_ATLAS, w=256, h=128, cutX=20, cutY=18,
        atlasX=0, atlasY=128, atlasW=512, atlasH=256 },
    cardHeading = { path=PLATE_ATLAS, w=256, h=64, cutX=22, cutY=12,
        atlasX=256, atlasY=128, atlasW=512, atlasH=256 },
}
-- Studio artwork uses the already approved sculpted tournament plates.
-- The icon atlas contains isolated decorative artwork, never baked UI text.
function Style.ApplyStudioGlyph(tex,slot)
    tex:SetTexture(PLATE_ROOT.."StudioDecor.png")
    local x,y=slot%4,math.floor(slot/4)
    tex:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
end
function Style.StudioGlyph(parent,slot,size)
    local tex=parent:CreateTexture(nil,"ARTWORK",nil,6)
    Style.ApplyStudioGlyph(tex,slot)
    tex:SetSize(size,size)
    return tex
end

local PLATE_REGIONS = {
    hall = { 0, 0.5, 0, 0.5 },
    corner = { 0.5, 0.625, 0.75, 1 },
}
function Style.PlateImage(parent, region, layer, sublevel)
    local coords = assert(PLATE_REGIONS[region],
        "Unknown extracted artwork region: " .. tostring(region))
    local tex = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or 1)
    tex:SetTexture(PLATE_ATLAS)
    tex:SetTexCoord(unpack(coords))
    -- Avoid forcing fractional extracted-image pixels onto a second grid.
    if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false) end
    if tex.SetTexelSnappingBias then tex:SetTexelSnappingBias(0) end
    return tex
end

function Style.Plate(parent, kind, opts)
    opts = opts or {}
    local data = assert(PLATES[kind], "Unknown Duel Hall plate: " .. tostring(kind))
    local corner = opts.corner or 11
    local cornerX,cornerY=opts.cornerX or corner,opts.cornerY or corner
    local inset = opts.inset or 0
    local tiles = {}
    local function Coord(spec, x, y)
        local xs = { 0, spec.cutX, spec.w-spec.cutX, spec.w }
        local ys = { 0, spec.cutY, spec.h-spec.cutY, spec.h }
        local u, v = spec.atlasX or 0, spec.atlasY or 0
        local aw, ah = spec.atlasW or spec.w, spec.atlasH or spec.h
        return (u+xs[x])/aw, (u+xs[x+1])/aw,
            (v+ys[y])/ah, (v+ys[y+1])/ah
    end
    for y = 1, 3 do
        for x = 1, 3 do
            local tex = parent:CreateTexture(nil, opts.layer or "BORDER", nil,
                opts.sublevel or 4)
            tex:SetTexture(data.path)
            tex:SetTexCoord(Coord(data, x, y))
            if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false) end
            if tex.SetTexelSnappingBias then tex:SetTexelSnappingBias(0) end
            tiles[#tiles+1] = { tex=tex, x=x, y=y }
        end
    end
    local tl,t,tr,l,m,r,bl,b,br =
        tiles[1].tex,tiles[2].tex,tiles[3].tex,
        tiles[4].tex,tiles[5].tex,tiles[6].tex,
        tiles[7].tex,tiles[8].tex,tiles[9].tex
    tl:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset); tl:SetSize(cornerX, cornerY)
    tr:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -inset); tr:SetSize(cornerX, cornerY)
    bl:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, inset); bl:SetSize(cornerX, cornerY)
    br:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset); br:SetSize(cornerX, cornerY)
    t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("TOPRIGHT", tr, "TOPLEFT"); t:SetHeight(cornerY)
    b:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT"); b:SetHeight(cornerY)
    l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMLEFT", bl, "TOPLEFT"); l:SetWidth(cornerX)
    r:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT"); r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT"); r:SetWidth(cornerX)
    m:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); m:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
    if opts.center==false then m:Hide() end
    local group = {}
    local currentKind=kind
    function group:SetStyle(newKind)
        if currentKind==newKind then return end
        local spec = assert(PLATES[newKind], "Unknown Duel Hall plate")
        currentKind=newKind
        for _, tile in ipairs(tiles) do
            tile.tex:SetTexture(spec.path)
            tile.tex:SetTexCoord(Coord(spec, tile.x, tile.y))
        end
    end
    function group:SetAlpha(value)
        for _, tile in ipairs(tiles) do tile.tex:SetAlpha(value) end
    end
    function group:SetShown(value)
        for _,tile in ipairs(tiles) do
            tile.tex:SetShown(value and (opts.center~=false or tile.x~=2 or tile.y~=2))
        end
    end
    function group:SetTint(r,g,b)
        for _,tile in ipairs(tiles) do tile.tex:SetVertexColor(r,g,b,1) end
    end
    return group
end

-- Individual marks isolated from the approved Profile composition. The
-- caller owns native text, data and geometry; no baked values.
function Style.ProfileMark(parent,slot,layer,sublevel)
    local t=parent:CreateTexture(nil,layer or "ARTWORK",nil,sublevel or 1)
    t:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Profile\\ProfileMarks.png")
    local x,y=slot%4,math.floor(slot/4)
    t:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    return t
end

-- Two animation channels, one painted surface. Tint the actual nine-slice
-- instead of layering a differently shaped rectangular flash over the art.
function Style.PlateFeedback(plate)
    local hover,press={alpha=0},{alpha=0}
    local function Paint()
        local h,p=hover.alpha,press.alpha
        plate:SetTint(1-.22*p,1-.10*h-.30*p,1-.22*h-.38*p)
    end
    local function Bind(channel)
        function channel:GetAlpha()return self.alpha end
        function channel:SetAlpha(value)
            self.alpha=math.max(0,math.min(1,value or 0))
            Paint()
        end
    end
    Bind(hover);Bind(press)
    return hover,press
end

function Style.LitBand(parent, base, opts)
    opts = opts or {}
    Style.Fill(parent, base)
    -- A stepped stack of seven 5px strips produced visible horizontal
    -- seams across the header and footer. One native gradient per edge
    -- gives the same restrained relief without banding or ongoing updates.
    local function Fade(top, height, color, strength)
        local tex = parent:CreateTexture(nil, "BACKGROUND", nil, 2)
        tex:SetTexture("Interface\\Buttons\\WHITE8X8")
        tex:SetVertexColor(1, 1, 1, 1)
        if top then
            tex:SetPoint("TOPLEFT", parent, "TOPLEFT")
            tex:SetPoint("TOPRIGHT", parent, "TOPRIGHT")
        else
            tex:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT")
            tex:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT")
        end
        tex:SetHeight(height)
        if tex.SetGradient and CreateColor then
            local lit = CreateColor(color[1], color[2], color[3], strength)
            local clear = CreateColor(color[1], color[2], color[3], 0)
            tex:SetGradient("VERTICAL", top and clear or lit,
                top and lit or clear)
        else
            tex:Hide()
        end
    end
    Fade(true, 35, opts.light or C.headerText,
        (opts.brightness or 0.08) * 0.5)
    Fade(false, 12, opts.dark or C.window, 0.16)
    local line = Style.Fill(parent, opts.edge or C.goldDim, "BORDER")
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    line:SetHeight(1)
    line:SetAlpha(0.47)
end

function Style.BindFont(region, size, outline, color, role)
    -- Explicit text role allows the dark header's search box to stay legible
    -- even when EllesmereUI applies a light content-panel palette.
    RegisterFont(region, size or 13, color or C.text, outline, role)
end

function Style.ResizeText(label,size)
    for _,entry in ipairs(fontStrings) do
        if entry.label==label then
            entry.size=size
            local face,_,flags=label:GetFont()
            local scale=ns.Settings and ns.Settings.Get("fontScale") or 1
            if face then label:SetFont(face,size*scale,flags or "") end
            return
        end
    end
end

function Style.Text(parent, value, size, color, outline, role)
    local label = parent:CreateFontString(nil, "OVERLAY")
    local defaultPath = role == "display" and "Fonts\\MORPHEUS.TTF" or
        (STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF")
    if not label:SetFont(defaultPath, size or 14, outline and "OUTLINE" or "") then
        label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
            size or 14, outline and "OUTLINE" or "")
    end
    local c = color or C.text
    label:SetTextColor(unpack(c))
    label:SetJustifyH("LEFT")
    label:SetJustifyV("MIDDLE")
    label:SetText(value or "")
    RegisterFont(label, size or 14, c, outline, role)
    return label
end

-- Fixed-size HUD labels share the same theme font registration and bounded
-- measurement as the main window. Refit changing player names and timers
-- on text change, without an additional font provider or update loop.
function Style.ConstrainText(label,width,height,minimum,wrap)
    for _,entry in ipairs(fontStrings) do
        if entry.label==label then
            local fitWidth,fitHeight=math.max(1,width-3),math.max(1,height-2)
            local old=entry.fit
            if old and old.width==fitWidth and old.height==fitHeight and old.minimum==(minimum or 8) and old.wrap==(wrap==true) then return end
            entry.fit={width=fitWidth,height=fitHeight,minimum=minimum or 8,wrap=wrap==true}
            local function Refit()
                local path,_,flags=label:GetFont()
                local scale=ns.Settings and ns.Settings.Get("fontScale") or 1
                if path then label:SetFont(path,entry.size*scale,flags or "") end
                FitLabelFont(entry)
            end
            -- A responsive header may update bounds repeatedly. Install
            -- only one SetText hook and restore the preferred size on reflow.
            if not entry.textFitHook and type(hooksecurefunc)=="function" then
                entry.textFitHook=pcall(hooksecurefunc,label,"SetText",Refit)
            end
            Refit()
            return
        end
    end
end

-- Footer, action, and category labels share one source of truth for their
-- live font bounds. A font change refits; an on-size event refits. Selected,
-- hover, disabled, and click behavior remain owned by the original Button.
function Style.ConstrainButtonLabel(button, label, left, right, minimum, refitOnText, offsetY)
    left, right = left or 8, right or 8
    label:SetWordWrap(false)
    local function Anchor(y)
        label:ClearAllPoints()
        local center=(y or 0)+(offsetY or 0)
        label:SetPoint("LEFT", button, "LEFT", left, center)
        label:SetPoint("RIGHT", button, "RIGHT", -right, center)
    end
    Anchor(0)
    for _, entry in ipairs(fontStrings) do
        if entry.label == label then
            entry.fit = { button=button, left=left, right=right,
                minimum=minimum or 9 }
            FitLabelFont(entry)
            local function Refit()
                local path, _, flags = label:GetFont()
                local scale = ns.Settings and ns.Settings.Get("fontScale") or 1
                if path then label:SetFont(path, entry.size * scale, flags or "") end
                FitLabelFont(entry)
            end
            button:HookScript("OnSizeChanged", Refit)
            if refitOnText and type(hooksecurefunc)=="function" then
                pcall(hooksecurefunc,label,"SetText",Refit)
            end
            break
        end
    end
    return Anchor
end

-- Approved bronze navigation artwork, separated into one reusable plate
-- atlas and independent emblems. No baked lettering or per-destination plate.
local MENU_PLATES="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DRMenuPlates.png"
local MENU_EMBLEMS="Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DRMenuEmblems.png"
local FOOTER_EMBLEMS="Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\FooterMedallions.tga"
local footerEmblems={book={0,0,64,64},move={64,0,64,64},patchnotes={128,0,64,64}}
local menuPlates={sidebar={2,2,202,84},footer={2,90,164,39},close={2,133,132,39}}
local menuEmblems={
    hall={7,3,114,42},leaderboard={135,3,114,42},matchhistory={263,3,114,42},
    achievements={7,67,114,47},tournaments={135,67,114,46},wargames={263,67,114,47},
    review={470,3,35,27},addonstatus={390,3,34,27},community={430,3,35,27},patchnotes={470,3,35,27},
    options={390,43,33,27},close={430,43,35,27},
}
local function MenuTexture(button,path,layer,level)
    local t=button:CreateTexture(nil,layer,nil,level)
    t:SetTexture(path)
    if ns.Chrome then ns.Chrome.Sharp(t) end
    return t
end
local function MenuUV(t,x,y,w,h,aw,ah)
    t:SetTexCoord(x/aw,(x+w)/aw,y/ah,(y+h)/ah)
end
local function MenuPlate(button,kind,level,glow)
    local spec=menuPlates[kind]
    local x,y,w,h=unpack(spec)
    local textures={}
    local function Tile(tx,tw)
        local t=MenuTexture(button,MENU_PLATES,"ARTWORK",level)
        MenuUV(t,tx,y,tw,h,256,256)
        if glow then t:SetBlendMode("ADD");t:SetVertexColor(1,.82,.59) end
        textures[#textures+1]=t
        return t
    end
    if kind=="sidebar" then
        Tile(x,w):SetAllPoints(button)
    else
        -- Stretch only the center strip; compact footer bevels never deform
        -- when the label's width changes or more destinations are added.
        local cap=12
        local left,center,right=Tile(x,cap),Tile(x+cap,w-2*cap),Tile(x+w-cap,cap)
        left:SetPoint("TOPLEFT",button,"TOPLEFT");left:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT");left:SetWidth(10)
        right:SetPoint("TOPRIGHT",button,"TOPRIGHT");right:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT");right:SetWidth(10)
        center:SetPoint("TOPLEFT",left,"TOPRIGHT");center:SetPoint("BOTTOMRIGHT",right,"BOTTOMLEFT")
    end
    local group={alpha=glow and 0 or 1}
    function group:SetAlpha(value)
        self.alpha=math.max(0,math.min(1,value or 0))
        for _,t in ipairs(textures) do t:SetAlpha(self.alpha) end
    end
    function group:GetAlpha() return self.alpha end
    function group:SetTint(value)
        for _,t in ipairs(textures) do t:SetVertexColor(value,value,value,1) end
    end
    group:SetAlpha(group.alpha)
    return group
end
-- V03: a single moving highlight on the original plate artwork. The
-- five tapered bands sample exactly the corresponding part of the plate,
-- including the footer's fixed-width caps. No glow can spill outside it.
-- All motion is owned by ns.Motion, separate from emblems and press feedback.
local function ReflectMenuPlate(button,surface,kind)
    local spec=menuPlates[kind]
    local x,y,w,h=unpack(spec)
    local motion=ns.Motion
    local weights={.12,.34,.82,.34,.12}
    local segments
    if kind=="sidebar" then
        segments={{source=x,span=w}}
    else
        segments={{source=x,span=12},{source=x+12,span=w-24},{source=x+w-12,span=12}}
    end
    for _,segment in ipairs(segments) do
        segment.bands={}
        for i=1,#weights do
            local band=MenuTexture(surface,MENU_PLATES,"ARTWORK",2)
            band:SetBlendMode("ADD")
            band:SetVertexColor(1,.86,.65)
            band:SetAlpha(0)
            segment.bands[i]=band
        end
    end
    local key={}
    local phase=1
    local function Reduced()
        return ns.Settings and ns.Settings.Get("reduceMotion")==true
    end
    local function Draw()
        local width,height=button:GetWidth(),button:GetHeight()
        local visible=phase>0 and phase<1 and not Reduced() and
            button:IsEnabled() and button:IsVisible() and width>0 and height>0
        local bandWidth=width*.045
        local head=-#weights*bandWidth+(width+#weights*bandWidth)*phase
        local cap=math.min(10,width/2)
        for index,segment in ipairs(segments) do
            local left,right=0,width
            if kind~="sidebar" then
                if index==1 then right=cap
                elseif index==2 then left,right=cap,width-cap
                else left=width-cap end
            end
            local span=right-left
            for i,band in ipairs(segment.bands) do
                local first=math.max(left,head+(i-1)*bandWidth)
                local last=math.min(right,head+i*bandWidth)
                if visible and span>0 and last>first then
                    local source=segment.source+(first-left)*segment.span/span
                    local length=(last-first)*segment.span/span
                    MenuUV(band,source,y,length,h,256,256)
                    band:ClearAllPoints()
                    band:SetPoint("TOPLEFT",surface,"TOPLEFT",first,0)
                    band:SetSize(last-first,height)
                    band:SetAlpha(weights[i]*(kind=="close" and .70 or 1))
                else
                    band:SetAlpha(0)
                end
            end
        end
    end
    local function SetPhase(_,value)
        phase=value
        Draw()
    end
    local function Reset()
        motion.Stop(key)
        phase=1
        Draw()
    end
    button:HookScript("OnEnter",function(self)
        if not self:IsEnabled() or not self:IsVisible() or Reduced() then
            Reset()
            return
        end
        -- Rapid re-entry continues an existing sweep instead of jumping.
        local from=phase<1 and phase or 0
        motion.Value(key,from,1,(kind=="sidebar" and .86 or .68)*(1-from),SetPhase)
    end)
    button:HookScript("OnLeave",function()
        if phase<1 then
            motion.Value(key,phase,1,.20,SetPhase)
        end
    end)
    button:HookScript("OnHide",Reset)
    button:HookScript("OnDisable",Reset)
    button:HookScript("OnSizeChanged",Draw)
end

-- V01: one independently drawn emblem and a short-lived light layer per
-- gameplay destination. The existing Motion owner handles every tween.
-- No plate, label, selection, navigation or hit-target geometry is animated.
local emblemMotion={
    hall={lift=.040,zoom=.085,glow=.34,flash=.55,seconds=.82,r=1,g=.94,b=.78},
    leaderboard={lift=.044,zoom=.095,glow=.39,flash=.53,seconds=.94,r=1,g=.84,b=.44},
    matchhistory={lift=.042,zoom=.065,glow=.28,flash=.46,seconds=.86,r=1,g=.89,b=.63},
    review={lift=.042,zoom=.090,glow=.33,flash=.50,seconds=.76,r=1,g=.88,b=.60},
    achievements={lift=.040,zoom=.105,glow=.40,flash=.57,seconds=.80,r=1,g=.91,b=.56},
    tournaments={lift=.044,zoom=.080,glow=.36,flash=.52,seconds=1.00,r=1,g=.78,b=.42},
    wargames={lift=.040,zoom=.075,glow=.31,flash=.48,seconds=.90,r=1,g=.85,b=.62},
}
local function LivingMenuEmblem(button,surface,icon,key,spec)
    local profile=emblemMotion[key]
    if not profile or not spec then return end
    local motion=ns.Motion
    local light=MenuTexture(surface,MENU_EMBLEMS,"ARTWORK",4)
    MenuUV(light,spec[1],spec[2],spec[3],spec[4],512,128)
    light:SetAllPoints(icon)
    light:SetBlendMode("ADD")
    light:SetVertexColor(profile.r,profile.g,profile.b)
    light:SetAlpha(0)
    local state={amount=0,spark=0,selection=0}
    local pulse={}
    local function Reduced()
        return ns.Settings and ns.Settings.Get("reduceMotion")==true
    end
    local function DrawLight()
        local amount=Reduced() and 0 or state.amount
        local spark=Reduced() and 0 or state.spark
        local selected=button:IsEnabled() and state.selection or 0
        light:SetAlpha(math.min(.90,selected+profile.glow*amount+profile.flash*spark))
    end
    local function Draw()
        if not state.width then return end
        local amount=Reduced() and 0 or state.amount
        local scale=1+profile.zoom*amount
        icon:ClearAllPoints()
        icon:SetSize(state.width*scale,state.height*scale)
        icon:SetPoint("TOP",surface,"TOP",0,-state.buttonHeight*.055+state.buttonHeight*profile.lift*amount)
        DrawLight()
    end
    local function SetAmount(_,value)
        state.amount=value
        Draw()
    end
    local function SetSpark(_,value)
        state.spark=value
        Draw()
    end
    local function SetPulse(_,value)
        -- One soft highlight: rise and return, not a repeating glow.
        SetSpark(nil,math.sin(math.pi*value))
    end
    local function Reset()
        motion.Stop(state)
        motion.Stop(pulse)
        state.amount,state.spark=0,0
        Draw()
    end
    button:HookScript("OnEnter",function(self)
        if not self:IsEnabled() or not self:IsVisible() or Reduced() then
            Reset()
            return
        end
        motion.Value(state,state.amount,1,.24,SetAmount)
        motion.Stop(pulse)
        motion.Value(pulse,0,1,profile.seconds,SetPulse)
    end)
    button:HookScript("OnLeave",function(self)
        if not self:IsEnabled() or not self:IsVisible() or Reduced() then Reset();return end
        motion.Value(state,state.amount,0,.32,SetAmount)
        motion.Value(pulse,state.spark,0,.27,SetSpark)
    end)
    button:HookScript("OnHide",Reset)
    button:HookScript("OnDisable",Reset)
    return function(width,height,buttonHeight)
        state.width,state.height,state.buttonHeight=width,height,buttonHeight
        Draw()
    end,function(alpha)
        -- Selection changes light only, never emblem geometry.
        state.selection=.52*alpha
        DrawLight()
    end
end

-- One shared renderer for every main sidebar/footer destination and Close.
-- Future destinations specify a label and an atlas key, or supply an
-- independent transparent emblem (opts.emblemTexture / emblemAspect).
-- Navigation, page availability and clicks stay with their existing owners.
-- Records rail: extracted relief only. Native controls own input and labels.
-- A single shared row, independent of the selected destination and client.
-- Artwork only: the window and existing controls retain all input ownership.
-- One neutral field and one responsive diagonal brand face, no baked text.
-- A single painted face with independent animation channels; no rectangular
-- feedback overlay can spill outside the approved cut corners.
-- Long search and scale surfaces use the extracted angular ends.
-- The anchor may be a non-interactive layout frame; artwork stays on the
-- owning header so its native slider and labels always render above it.
function Style.RecordsCommandSurface(parent,anchor,capWidth,level)
    anchor=anchor or parent
    local function Tile(x,w)
        local t=MenuTexture(parent,PLATE_ROOT.."RecordsCommand.png","BACKGROUND",level or 1)
        MenuUV(t,x,0,w,58,256,128)
        return t
    end
    local left,middle,right=Tile(0,32),Tile(32,96),Tile(128,32)
    left:SetPoint("TOPLEFT",anchor,"TOPLEFT")
    left:SetPoint("BOTTOMLEFT",anchor,"BOTTOMLEFT")
    left:SetWidth(capWidth)
    right:SetPoint("TOPRIGHT",anchor,"TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT")
    right:SetWidth(capWidth)
    middle:SetPoint("TOPLEFT",left,"TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT",right,"BOTTOMLEFT")
    local surface={}
    function surface:SetTint(r,g,b)
        left:SetVertexColor(r,g,b,1)
        middle:SetVertexColor(r,g,b,1)
        right:SetVertexColor(r,g,b,1)
    end
    return surface
end

-- Both compact and elongated controls share one feedback owner, not one
-- forced silhouette. Fixed-size faces must not be split into narrow tiles.
local function RecordsCommandFeedback(plate)
    local hover,chosen,flash={alpha=0},{alpha=0},{alpha=0}
    local function Paint()
        local lit=math.max(hover.alpha,chosen.alpha)
        local gain=math.min(1,.83+.17*math.min(1,lit*2+flash.alpha))
        plate:SetTint(gain,gain,gain)
    end
    for _,state in ipairs({hover,chosen,flash}) do
        function state:GetAlpha() return self.alpha end
        function state:SetAlpha(value)
            self.alpha=math.max(0,math.min(1,value or 0))
            Paint()
        end
    end
    Paint()
    return hover,chosen,flash
end

function Style.RecordsCommandButton(parent,anchor,capWidth,level)
    return RecordsCommandFeedback(Style.RecordsCommandSurface(parent,anchor,capWidth or (parent:GetWidth()>40 and 15 or 13),level))
end

-- Full uninterrupted faces extracted from the approved compact controls.
-- The native button still owns its hit rectangle, glyphs and actions.
local compactCommandFaces={utility={2,2,80,56},language={86,2,112,56},close={2,62,64,64}}
function Style.RecordsCompactButton(parent,kind)
    -- assert returns all its arguments on success; do not pass its
    -- diagnostic string as unpack's optional starting index.
    local spec=assert(compactCommandFaces[kind],"Unknown compact header face")
    local x,y,w,h=unpack(spec)
    local face=MenuTexture(parent,PLATE_ROOT.."RecordsCompact.png","BACKGROUND",1)
    MenuUV(face,x,y,w,h,256,128)
    face:SetAllPoints(parent)
    return RecordsCommandFeedback({SetTint=function(_,r,g,b) face:SetVertexColor(r,g,b,1) end})
end

function Style.RecordsCommandSearch(parent)
    return Style.RecordsCommandSurface(parent,parent,23)
end

-- The glyph rectangles are the measured nontransparent pixel bounds.
-- All callers center the visible art, not a padded source square.
local commandGlyphs={Eye={5,15,54,34},FoldUp={9,16,46,27},FoldDown={9,22,46,26}}
function Style.RecordsCommandGlyph(texture,glyph,width)
    local x,y,w,h=unpack(commandGlyphs[glyph])
    texture:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Header\\"..glyph..".png")
    MenuUV(texture,x,y,w,h,64,64)
    texture:SetSize(width,width*h/w)
end

function Style.RecordsCommandGlobe(texture)
    texture:SetTexture(PLATE_ROOT.."RecordsCommand.png")
    MenuUV(texture,3,67,26,25,256,128)
    texture:SetSize(15,15*25/26)
end

-- Search presentation only. Registry entries retain their original routes and
-- availability predicates; no new icon or action registry is maintained.
-- Glass Modern: reusable dropdown surfaces. Callers own layout, text,
-- selection and actions. Fixed asymmetric caps preserve the corner ribbons.
-- Panel minimum size: 156 x 62; row minimum size: 24 x 18.
function Style.GlassDropdownPanel(parent,opts)
    opts=opts or {}
    local plate=Style.Plate(parent,"glassDropdownPanel",{
        cornerX=opts.compact and 28 or 78,cornerY=opts.compact and 12 or 31,layer="BACKGROUND",sublevel=1,
    })
    -- Reflections live behind the rows and text. One finite opening pass
    -- shares Motion's driver; no new timer, loop or per-panel OnUpdate.
    local reflection=MenuTexture(parent,PLATE_ROOT.."RecordsGlass.png","BACKGROUND",2)
    MenuUV(reflection,0,160,64,96,256,256)
    reflection:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-12,-10)
    reflection:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-12,10)
    reflection:SetWidth(88)
    reflection:SetAlpha(.55)
    -- Choice popups retain their existing visibility and motion lifecycle.
    -- The search's default animated mode is unchanged.
    if opts.compact then return plate end
    local sweep=MenuTexture(parent,PLATE_ROOT.."RecordsGlass.png","BACKGROUND",3)
    sweep:Hide()
    local motion=ns.Motion
    local openKey,sweepKey={},{}
    local function Reduced()
        return ns.Settings and ns.Settings.Get("reduceMotion")==true
    end
    local function PaintOpen(_,phase)
        if Reduced() then
            phase=1
            motion.Stop(openKey)
        end
        parent:SetAlpha(.35+.65*phase)
        if opts.place then opts.place(4*(1-phase)) end
    end
    local function PaintSweep(_,phase)
        if Reduced() or phase<=0 or phase>=1 or not parent:IsVisible() then
            sweep:Hide()
            if Reduced() then motion.Stop(sweepKey) end
            return
        end
        local w,h=parent:GetWidth(),parent:GetHeight()
        if not ReadableNumber(w) or not ReadableNumber(h) or w<=24 or h<=20 then
            sweep:Hide();return
        end
        -- Crop the moving texture to the inset glass interior, including
        -- on narrow/short menus and while the result count changes.
        local span=w-24
        local band=math.min(100,span*.36)
        local head=-band+(span+band)*phase
        local first,last=math.max(0,head),math.min(span,head+band)
        if last<=first then sweep:Hide();return end
        MenuUV(sweep,(first-head)/band*64,160,(last-first)/band*64,96,256,256)
        sweep:ClearAllPoints()
        sweep:SetPoint("TOPLEFT",parent,"TOPLEFT",12+first,-10)
        sweep:SetSize(last-first,h-20)
        sweep:SetAlpha(.85)
        sweep:Show()
    end
    local function Reset()
        motion.Stop(openKey)
        motion.Stop(sweepKey)
        sweep:Hide()
        parent:SetAlpha(1)
        if opts.place then opts.place(0) end
    end
    parent:HookScript("OnShow",function()
        Reset()
        if Reduced() then return end
        PaintOpen(openKey,0)
        motion.Value(openKey,0,1,.16,PaintOpen)
        motion.Value(sweepKey,0,1,.38,PaintSweep)
    end)
    parent:HookScript("OnHide",Reset)
    return plate
end

function Style.GlassDropdownSelection(button)
    local plate=Style.Plate(button,"glassDropdownSelection",{
        cornerX=11,cornerY=8,inset=2,layer="BACKGROUND",sublevel=1,
    })
    local selected,flash={alpha=0},{alpha=0}
    local function Paint()
        -- Tint can restore texture alpha on some clients. Visibility and
        -- alpha are applied after tint, and inactive slices are hidden.
        local gain=1-.12*flash.alpha
        plate:SetTint(1,gain,gain)
        plate:SetAlpha(selected.alpha)
        plate:SetShown(selected.alpha>0)
    end
    for _,state in ipairs({selected,flash}) do
        function state:GetAlpha() return self.alpha end
        function state:SetAlpha(value)
            self.alpha=math.max(0,math.min(1,value or 0))
            Paint()
        end
    end
    Paint()
    return selected,flash
end

function Style.GlassDropdownKeycap(parent,key,width)
    local cap=CreateFrame("Frame",nil,parent)
    cap:SetSize(width,18)
    cap:EnableMouse(false)
    Style.Plate(cap,"glassDropdownKeycap",{corner=4,layer="BACKGROUND",sublevel=1})
    local label=Style.Text(cap,key,10,C.gold)
    label:SetAllPoints(cap)
    label:SetJustifyH("CENTER")
    label:SetJustifyV("MIDDLE")
    return cap
end

function Style.RecordsSearchRow(button)
    local selected,flash=Style.GlassDropdownSelection(button)
    local divider=button:CreateTexture(nil,"BACKGROUND",nil,-1)
    divider:SetColorTexture(.38,.34,.33,.32)
    divider:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",16,0)
    divider:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-16,0)
    divider:SetHeight(1)
    local enter=MenuTexture(button,PLATE_ROOT.."RecordsGlass.png","ARTWORK",2)
    MenuUV(enter,144,96,32,24,256,256)
    enter:SetSize(18,13.5)
    enter:SetPoint("RIGHT",button,"RIGHT",-15,0)
    enter:Hide()
    local title=Style.Text(button,"",14,C.text)
    local where=Style.Text(button,"",11,C.muted)
    title:SetPoint("TOPLEFT",button,"TOPLEFT",19,-5)
    title:SetPoint("TOPRIGHT",button,"TOPRIGHT",-37,-5)
    title:SetHeight(20); title:SetWordWrap(false); title:SetJustifyH("LEFT")
    where:SetPoint("TOPLEFT",button,"TOPLEFT",19,-25)
    where:SetPoint("TOPRIGHT",button,"TOPRIGHT",-37,-25)
    where:SetHeight(15); where:SetWordWrap(false); where:SetJustifyH("LEFT")
    local row={button=button,title=title,where=where,enter=enter,
        divider=divider,selected=selected,flash=flash}
    function row.Fit(width)
        Style.ConstrainText(title,width-56,20,9)
        Style.ConstrainText(where,width-56,15,8)
    end
    return row
end

function Style.RecordsHeader(parent)
    local dark=MenuTexture(parent,RECORDS_HEADER,"BACKGROUND",0)
    MenuUV(dark,600,0,40,80,1024,128)
    dark:SetAllPoints(parent)
    local brand=MenuTexture(parent,RECORDS_HEADER,"BACKGROUND",1)
    MenuUV(brand,0,0,592,80,1024,128)
    brand:SetPoint("TOPLEFT",parent,"TOPLEFT")
    brand:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT")
    brand:SetWidth(500)
    return brand
end

function Style.RecordsRail(parent)
    local art=MenuTexture(parent,PLATE_ROOT.."RecordsRail.png","ARTWORK",-2)
    MenuUV(art,0,0,482,1564,512,2048)
    art:SetAllPoints(parent)
    return art
end

do
    -- Native-resolution extracted icon pixels. The one atlas serves both
    -- navigation groups and visible footer links; native buttons own input.
    local unifiedGlyphs={
        hall={14,12,35,39},
        leaderboard={74,16,43,32},
        matchhistory={141,13,37,38},
        review={210,14,28,35},
        achievements={14,78,36,35},
        tournaments={75,79,42,34},
        wargames={138,78,43,36},
        options={205,77,37,37},
        studio={15,142,34,35},
        discord={76,146,39,28},
        book={143,146,33,28},
        community={206,147,36,25},
        patchnotes={18,208,27,31},
        addonstatus={81,207,30,33},
    }
    function Style.RecordsPageGlyph(texture,key)
        if key=="profile" then
            -- Reuse the character bust from the Duelist Action Wheel.
            texture:SetTexture(PLATE_ROOT.."DuelistWheelProfile.png")
            texture:SetTexCoord(0,1,0,1)
            if ns.Chrome then ns.Chrome.Sharp(texture) end
            return true,1,38,38
        end
        local spec=unifiedGlyphs[key]
        if not spec then return false end
        local x,y,w,h=unpack(spec)
        texture:SetTexture(PLATE_ROOT.."UnifiedMenuIcons.png")
        MenuUV(texture,x,y,w,h,256,256)
        if ns.Chrome then ns.Chrome.Sharp(texture) end
        return true,w/h,w,h
    end
    -- One rim definition for hover, press and Studio. All coordinates
    -- are relative to the same 225x72 selected-row sampling rectangle.
    local recordsRimStrips={
        {0,0,225,12},
        {0,60,225,12},
        {0,12,14,48},
        {211,12,14,48},
    }
    function Style.RecordsMenuButton(button,key,caption,opts)
        opts=opts or {}
        local surface=CreateFrame("Frame",nil,button)
        surface:EnableMouse(false)
        surface:SetPoint("CENTER",button,"CENTER")
        local function Relief(level,edgeOnly)
            if not edgeOnly then
                local t=MenuTexture(surface,RECORDS_SELECTED,"ARTWORK",level)
                MenuUV(t,1,1,225,72,256,128)
                t:SetAllPoints(surface)
                t:SetAlpha(0)
                return t
            end
            -- Reuse only the actual metal rim for transient illumination.
            -- Leave the entire center transparent: no second cloth/face wash.
            local strips=recordsRimStrips
            local regions={}
            for i,spec in ipairs(strips) do
                local x,y,w,h=unpack(spec)
                local t=MenuTexture(surface,RECORDS_SELECTED,"ARTWORK",level)
                MenuUV(t,1+x,1+y,w,h,256,128)
                t:SetAlpha(0)
                regions[i]=t
            end
            local function Fit()
                local w,h=surface:GetWidth(),surface:GetHeight()
                if not ReadableNumber(w) or not ReadableNumber(h) or w<=0 or h<=0 then return end
                for i,spec in ipairs(strips) do
                    local x,y,sw,sh=unpack(spec)
                    local t=regions[i]
                    t:ClearAllPoints()
                    t:SetPoint("TOPLEFT",surface,"TOPLEFT",w*x/225,-h*y/72)
                    t:SetSize(w*sw/225,h*sh/72)
                end
            end
            surface:HookScript("OnSizeChanged",Fit)
            Fit()
            local rim={alpha=0}
            function rim:GetAlpha()return self.alpha end
            function rim:SetAlpha(value)
                self.alpha=math.max(0,math.min(1,value or 0))
                for _,t in ipairs(regions) do t:SetAlpha(self.alpha) end
            end
            return rim
        end
        local selected,hover=Relief(0),Relief(1,true)
        local divider=surface:CreateTexture(nil,"ARTWORK",nil,-1)
        divider:SetColorTexture(.47,.32,.21,.56)
        divider:SetPoint("BOTTOMLEFT",surface,"BOTTOMLEFT",9,0)
        divider:SetPoint("BOTTOMRIGHT",surface,"BOTTOMRIGHT",-9,0)
        divider:SetHeight(1)
        if key=="wargames" or key=="studio" then divider:Hide() end
        local icon=surface:CreateTexture(nil,"ARTWORK",nil,3)
        local found,aspect,sourceW,sourceH=Style.RecordsPageGlyph(icon,key)
        if not found then
            found,aspect,sourceW,sourceH=Style.RecordsPageGlyph(icon,"hall")
        end
        -- Studio alone has an independent cosmetic layer under selection.
        -- Use the approved row relief and glyph; no new plate or icon.
        local accent,studioBorder,studioSweep
        if key=="studio" then
            studioBorder=Relief(-1,true)
            accent=surface:CreateTexture(nil,"ARTWORK",nil,4)
            Style.RecordsPageGlyph(accent,key)
            accent:SetAllPoints(icon)
            accent:SetBlendMode("ADD")
            accent:SetVertexColor(1,.86,.63,1)
            accent:SetAlpha(0)
            -- A small native gradient reflection follows the existing row rim.
            studioSweep=CreateFrame("Frame",nil,surface)
            studioSweep:EnableMouse(false)
            studioSweep:SetSize(1,2)
            studioSweep:SetPoint("BOTTOMLEFT",surface,"BOTTOMLEFT",10,2)
            studioSweep:SetAlpha(0)
            if CreateColor then
                local clear=CreateColor(1,.72,.24,0)
                local bright=CreateColor(1,.91,.65,.95)
                for i=1,2 do
                    local light=studioSweep:CreateTexture(nil,"OVERLAY")
                    light:SetColorTexture(1,1,1,1)
                    if i==1 then
                        light:SetPoint("TOPLEFT",studioSweep,"TOPLEFT")
                        light:SetPoint("BOTTOMRIGHT",studioSweep,"BOTTOM")
                    else
                        light:SetPoint("TOPLEFT",studioSweep,"TOP")
                        light:SetPoint("BOTTOMRIGHT",studioSweep,"BOTTOMRIGHT")
                    end
                    if light.SetGradient then
                        light:SetGradient("HORIZONTAL",i==1 and clear or bright,i==1 and bright or clear)
                        light:SetBlendMode("ADD")
                    else
                        light:Hide()
                    end
                end
            end
        end
        local label=Style.Text(surface,string.upper(caption),14,C.tabMuted,true,"display")
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        local function Layout()
            local w,h=button:GetWidth(),button:GetHeight()
            if not ReadableNumber(w) or not ReadableNumber(h) or w<=0 or h<=0 then return end
            surface:SetSize(w,h)
            -- Keep the relative sizes and proportions of the approved source
            -- rather than stretching each glyph to a different square.
            local scale=math.max(.01,math.min(h/55,w/290,1.15))
            icon:ClearAllPoints()
            icon:SetSize(sourceW*scale,sourceH*scale)
            icon:SetPoint("CENTER",surface,"LEFT",w*.195,0)
            if studioSweep then studioSweep:SetWidth(math.max(1,math.min(48,w*.24))) end
            local inset=w*.36
            local tw,th=math.max(1,w-inset-8),math.max(1,h-8)
            label:ClearAllPoints()
            label:SetPoint("LEFT",surface,"LEFT",inset,0)
            label:SetSize(tw,th)
            Style.ConstrainText(label,tw,th,8)
        end
        button:HookScript("OnSizeChanged",Layout)
        button:RegisterForClicks("LeftButtonUp")
        Layout()
        button:HookScript("OnEnter",function(self)
            if self:IsEnabled() then
                ns.Motion.Fade(hover,selected:GetAlpha()>0 and .12 or .28,ns.Motion.Duration("quick"))
            end
        end)
        button:HookScript("OnLeave",function()
            ns.Motion.Fade(hover,0,ns.Motion.Duration("gentle"))
        end)
        ns.Widgets.PressFeedback(button, hover, {
            hoverAlpha=.24,clickAlpha=.38,downAlpha=.06,downHover=.12,
            flashFactory=function() return Relief(2,true) end,
            pressVisual=function(amount)
                surface:SetScale(1-.025*amount)
            end,
        })
        button.label,button.icon=label,icon
        return {selected=selected,hover=hover,icon=icon,label=label,surface=surface,
            accent=accent,studioBorder=studioBorder,studioSweep=studioSweep}
    end
end


-- One continuous extracted footer: crimson wings, black center, gold
-- perimeter and the dock share a single source. No floating group plate.
local FOOTER_COMMAND=PLATE_ROOT.."FooterCommandRail.png"
function Style.FooterCommandRail(parent)
    local art=MenuTexture(parent,FOOTER_COMMAND,"ARTWORK",-2)
    MenuUV(art,0,12,1514,47,2048,128)
    art:SetAllPoints(parent)
    -- Only the small crest projects above the top seam. A noninteractive
    -- child keeps it above the content without painting over live controls.
    local crest=CreateFrame("Frame",nil,parent)
    crest:EnableMouse(false)
    crest:SetFrameLevel(parent:GetParent():GetFrameLevel()+13)
    local jewel=MenuTexture(crest,FOOTER_COMMAND,"ARTWORK",0)
    MenuUV(jewel,727,0,39,12,2048,128)
    jewel:SetAllPoints(crest)
    local function Fit()
        local w,h=parent:GetWidth(),parent:GetHeight()
        if not ReadableNumber(w) or not ReadableNumber(h) or w<=0 or h<=0 then return end
        crest:ClearAllPoints()
        crest:SetPoint("BOTTOMLEFT",parent,"TOPLEFT",w*727/1514,0)
        crest:SetSize(w*39/1514,h*12/47)
    end
    parent:HookScript("OnSizeChanged",Fit)
    Fit()
end
function Style.FooterCommandBadge(parent)
    local t=MenuTexture(parent,FOOTER_COMMAND,"BACKGROUND",0)
    MenuUV(t,0,76,59,28,2048,128)
    t:SetAllPoints(parent)
end
function Style.FooterDockGrip(texture)
    texture:SetTexture(FOOTER_COMMAND)
    MenuUV(texture,68,76,51,49,2048,128)
    if ns.Chrome then ns.Chrome.Sharp(texture) end
end
function Style.FooterDockButton(button,key,caption,opts)
    opts=opts or {}
    local surface=CreateFrame("Frame",nil,button)
    surface:EnableMouse(false);surface:SetPoint("CENTER",button,"CENTER")
    -- Flat at rest: the shared command rail is the only persistent plate.
    local selected=Style.FeedbackOverlay(surface,{corner=5,inset=2,shine=.30,rim=.36})
    local hover=Style.FeedbackOverlay(surface,{corner=5,inset=2,shine=.22,rim=.25})
    local medal=footerEmblems[key]
    local spec=medal or menuEmblems[key]
    local atlas=medal and FOOTER_EMBLEMS or MENU_EMBLEMS
    local icon=MenuTexture(surface,opts.emblemTexture or (spec and atlas or "Interface\\Icons\\INV_Misc_QuestionMark"),"ARTWORK",3)
    local aspect=opts.emblemAspect or 1
    if spec and not opts.emblemTexture then
        MenuUV(icon,spec[1],spec[2],spec[3],spec[4],medal and 256 or 512,medal and 64 or 128)
        aspect=spec[3]/spec[4]
    elseif opts.emblemTexture and opts.emblemUV then
        icon:SetTexCoord(unpack(opts.emblemUV))
    end
    local extracted,extractedAspect=Style.RecordsPageGlyph(icon,key)
    if extracted then aspect=extractedAspect
    elseif opts.tint then icon:SetVertexColor(unpack(opts.tint)) end
    local label=Style.Text(surface,caption,12,C.footerText)
    label:SetWordWrap(false);label:SetJustifyH("LEFT")
    local function Layout()
        local w,h=button:GetWidth(),button:GetHeight()
        if w<=0 or h<=0 then return end
        surface:SetSize(w,h)
        icon:ClearAllPoints();label:ClearAllPoints()
        local compact=w<64
        label:SetShown(not compact)
        if compact then
            local ih=math.max(1,math.min(24,h-8,(w-8)/aspect))
            icon:SetSize(ih*aspect,ih);icon:SetPoint("CENTER",surface,"CENTER")
        else
            local ih=math.max(1,math.min((extracted or medal) and 25 or 22,h-8,w*.25/aspect))
            icon:SetSize(ih*aspect,ih);icon:SetPoint("LEFT",surface,"LEFT",8,0)
            local inset=8+ih*aspect+5
            local tw,th=math.max(1,w-inset-6),math.max(1,h-8)
            label:SetSize(tw,th);label:SetPoint("LEFT",surface,"LEFT",inset,0)
            Style.ConstrainText(label,tw,th,8)
        end
    end
    button:HookScript("OnSizeChanged",Layout);Layout()
    button:RegisterForClicks("LeftButtonUp")
    button:HookScript("OnEnter",function(self)
        if self:IsEnabled() then ns.Motion.Fade(hover,.34,ns.Motion.Duration("quick")) end
    end)
    button:HookScript("OnLeave",function()ns.Motion.Fade(hover,0,ns.Motion.Duration("gentle"))end)
    ns.Widgets.PressFeedback(button,hover,{
        hoverAlpha=.24,clickAlpha=.38,downAlpha=.12,downHover=.18,
        flashFactory=function()return Style.FeedbackOverlay(surface,{corner=5,inset=2,shine=.35,rim=.28})end,
        pressVisual=function(amount)
            surface:SetScale(1-.025*amount);surface:ClearAllPoints()
            surface:SetPoint("CENTER",button,"CENTER",0,-amount)
        end,
    })
    button.label,button.icon,button.hover=label,icon,hover
    return {selected=selected,hover=hover,icon=icon,label=label,surface=surface}
end

function Style.MenuButton(button,key,caption,opts)
    opts=opts or {}
    if opts.footerDock then return Style.FooterDockButton(button,key,caption,opts) end
    if opts.primary and opts.recordsSidebar then return Style.RecordsMenuButton(button,key,caption,opts) end
    local primary=opts.primary==true
    local kind=primary and "sidebar" or opts.danger and "close" or "footer"
    -- Artwork moves on a non-interactive child; the real button keeps
    -- its hit rectangle, routing and anchors.
    local surface=CreateFrame("Frame",nil,button)
    surface:EnableMouse(false)
    surface:SetPoint("CENTER",button,"CENTER")
    local base=MenuPlate(surface,kind,-2,false)
    local selected=MenuPlate(surface,kind,-1,true)
    local hover=MenuPlate(surface,kind,0,true)
    ReflectMenuPlate(button,surface,kind)
    local medal=not primary and footerEmblems[key]
    local spec=medal or menuEmblems[key]
    local atlas=medal and FOOTER_EMBLEMS or MENU_EMBLEMS
    local aw,ah=medal and 256 or 512,medal and 64 or 128
    local icon=MenuTexture(surface,opts.emblemTexture or (spec and atlas or "Interface\\Icons\\INV_Misc_QuestionMark"),"ARTWORK",3)
    local aspect=opts.emblemAspect or 1
    if spec and not opts.emblemTexture then
        MenuUV(icon,spec[1],spec[2],spec[3],spec[4],aw,ah)
        aspect=spec[3]/spec[4]
    elseif opts.emblemTexture and opts.emblemUV then
        icon:SetTexCoord(unpack(opts.emblemUV))
    end
    local layoutEmblem,selectionLight
    if primary and not opts.textOnly and not opts.emblemTexture then
        layoutEmblem,selectionLight=LivingMenuEmblem(button,surface,icon,key,spec)
    end
    if opts.selectionGlow and not opts.textOnly then
        -- Primary emblems reuse V01's existing additive texture. Footer
        -- emblems need only one static overlay, sampled from the same art.
        if not selectionLight and spec and not opts.emblemTexture then
            local light=MenuTexture(surface,atlas,"ARTWORK",4)
            MenuUV(light,spec[1],spec[2],spec[3],spec[4],aw,ah)
            light:SetAllPoints(icon)
            light:SetBlendMode("ADD");light:SetVertexColor(1,.86,.66)
            light:SetAlpha(0)
            selectionLight=function(alpha)
                light:SetAlpha(button:IsEnabled() and .36*alpha or 0)
            end
        end
        if selectionLight then
            local setPlateAlpha=selected.SetAlpha
            function selected:SetAlpha(value)
                setPlateAlpha(self,value)
                selectionLight(self:GetAlpha())
            end
            button:HookScript("OnDisable",function() selectionLight(0) end)
            button:HookScript("OnEnable",function() selectionLight(selected:GetAlpha()) end)
        end
    end
    local label=Style.Text(surface,primary and string.upper(caption) or caption,opts.labelSize or (primary and 17 or opts.danger and 14 or 12),
        opts.labelColor or (primary and C.tabMuted or C.footerText),opts.outline~=false)
    label:SetJustifyH((primary or opts.textOnly) and "CENTER" or "LEFT")
    if opts.textOnly then icon:Hide() end
    label:SetWordWrap(false)
    local function Layout()
        local w,h=button:GetWidth(),button:GetHeight()
        if not ReadableNumber(w) or not ReadableNumber(h) or w<=0 or h<=0 then return end
        surface:SetSize(w,h)
        icon:ClearAllPoints();label:ClearAllPoints()
        local compact=not primary and opts.compactBelow and w<opts.compactBelow
        if opts.compactBelow then
            if compact then label:Hide() else label:Show() end
        end
        if compact then
            local ih=math.max(1,math.min(22,h-6,(w-8)/aspect))
            icon:SetSize(ih*aspect,ih);icon:SetPoint("CENTER",surface,"CENTER")
        elseif opts.textOnly then
            local tw,th=math.max(1,w-14),math.max(1,h-6)
            label:SetPoint("CENTER",surface,"CENTER");label:SetSize(tw,th)
            Style.ConstrainText(label,tw,th,9)
        elseif primary then
            local ih=math.max(1,math.min(h*.52,w*.57/aspect))
            if layoutEmblem then
                layoutEmblem(ih*aspect,ih,h)
            else
                icon:SetSize(ih*aspect,ih)
                icon:SetPoint("TOP",surface,"TOP",0,-h*.055)
            end
            local tw,th=math.max(1,w-12),math.max(1,h*.29)
            label:SetSize(tw,th);label:SetPoint("TOP",surface,"TOP",0,-h*.565)
            Style.ConstrainText(label,tw,th,8)
        else
            -- Keep the compact icon from stealing the label's minimum
            -- readable width when footer destinations share a smaller budget.
            local ih=math.max(1,math.min(medal and 23 or 20,h*.76,w*(medal and .24 or .20)/aspect))
            icon:SetSize(ih*aspect,ih)
            icon:SetPoint("LEFT",surface,"LEFT",8,0)
            local inset=8+ih*aspect+5
            local tw,th=math.max(1,w-inset-6),math.max(1,h-8)
            label:SetPoint("LEFT",surface,"LEFT",inset,0);label:SetSize(tw,th)
            Style.ConstrainText(label,tw,th,8)
        end
    end
    button:HookScript("OnSizeChanged",Layout)
    button:RegisterForClicks("LeftButtonUp")
    Layout()
    button:HookScript("OnEnter",function(self)
        if self:IsEnabled() then
            ns.Motion.Fade(hover,selected:GetAlpha()>0 and .24 or .34,ns.Motion.Duration("quick"))
        end
    end)
    button:HookScript("OnLeave",function()
        ns.Motion.Fade(hover,0,ns.Motion.Duration("gentle"))
    end)
    -- Same event-driven press owner as every other interactive control.
    -- The transient sheen uses this exact artwork, not a second border.
    ns.Widgets.PressFeedback(button, hover, {
        hoverAlpha=.24,clickAlpha=.38,downAlpha=.06,downHover=.12,
        flashFactory=function() return MenuPlate(surface,kind,1,true) end,
        pressVisual=function(amount)
            surface:SetScale(1-.04*amount)
            surface:ClearAllPoints()
            surface:SetPoint("CENTER",button,"CENTER",0,-(primary and 1.8 or 1.0)*amount)
            base:SetTint(1-.16*math.max(0,amount))
        end,
    })
    button.label,button.icon=label,icon
    return {base=base,selected=selected,hover=hover,icon=icon,label=label,surface=surface}
end

-- Interactive buttons own native text/callbacks; only the decorative relief
-- uses nine-sliced art, never image-based labels or hit targets.
-- Optional fixed-brand palette keeps a specific action independent of theme
-- recoloring while reusing this shared button's input/motion/tooltip owner.
function Style.Action(parent, caption, variant, palette)
    local footer = variant == "footer"
    local community = variant == "community"
    -- Art-backed Community buttons still use this one interaction owner,
    -- but their exact approved image supplies the one visible frame/rim.
    local communityArt = variant == "community-art"
    -- The landing page paints a shaped plate and uses image-matched feedback.
    -- Its native button still shares labels, click and font sizing with Action.
    local landingArt = variant == "landing-art"
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(footer and 112 or 204, footer and 32 or 36)
    button:RegisterForClicks("LeftButtonUp")
    -- Raised, theme-tintable capsule by default. A private landing palette
    -- passes ALL paint roles explicitly, including the hidden gloss/shade,
    -- so EllesmereUI and theme refresh cannot silently recolor the buttons.
    local hover
    -- An optional house plate keeps themed modal actions visually identical
    -- to the existing footer Close button. All other callers keep their
    -- current Skin/Plate choice and the SAME input, label and motion owner.
    if palette and palette.plate then
        button.plate = Style.Plate(button, palette.plate, { corner=palette.plateCorner or (footer and 9 or 11) })
    elseif palette then
        Style.Skin(button, palette.fill, {
            corner=palette.corner or 11, edge=palette.edge, light=palette.light,
            dark=palette.dark, shine=palette.shine or 0.28, shade=palette.shade or 0.20, rim=palette.rim or 0.88,
        })
    elseif footer then
        Style.Plate(button, "hall", { corner=9 })
    elseif not communityArt and not landingArt then
        Style.Skin(button, C.button, {
            corner=9, edge=C.gold, shine=0.52, shade=0.42, rim=0.97,
        })
    end
    local feedback=palette and palette.feedback
    local studioFeedback=palette and palette.studioFeedback and button.plate
    if studioFeedback then
        local press
        hover,press=Style.PlateFeedback(button.plate)
        feedback={flashFactory=function()return press end,hoverAlpha=.24,downAlpha=.64,clickAlpha=.40,downHover=.32}
    elseif not landingArt then
        hover = Style.FeedbackOverlay(button, {
            corner=footer and 10 or 11, inset=2,
            fill=palette and palette.hover or C.gold,
            edge=palette and palette.edge or C.gold,
            shine=0.58, rim=0.78,
        })
    end
    local label = Style.Text(button, caption, palette and palette.fontSize or 15,
        palette and palette.text or C.buttonText)
    local placeLabel = Style.ConstrainButtonLabel(button, label,
        palette and palette.labelLeft or 9,palette and palette.labelRight or 9,
        palette and palette.minimumFont or 9,palette and palette.refitOnText,palette and palette.labelOffsetY)
    label:SetJustifyH("CENTER")
    if not landingArt then
        button:SetScript("OnEnter", function()
            if not feedback or button:IsEnabled() then
                ns.Motion.Fade(hover, feedback and feedback.hoverAlpha or 0.20, 0.16)
            end
        end)
        button:SetScript("OnLeave", function()
            ns.Motion.Fade(hover, 0, 0.18)
        end)
    end
    button:SetScript("OnMouseDown", function(_,mouse)
        if not feedback or (mouse=="LeftButton" and button:IsEnabled()) then
            if studioFeedback then
                placeLabel(ns.Settings and ns.Settings.Get("reduceMotion") and 0 or -1)
            else placeLabel(feedback and -2 or -1) end
        end
    end)
    button:SetScript("OnMouseUp", function() placeLabel(0) end)
    if feedback then
        button:HookScript("OnHide",function() placeLabel(0) end)
        button:HookScript("OnLeave",function() placeLabel(0) end)
        button:HookScript("OnDisable",function()
            placeLabel(0)
            if hover then ns.Motion.Stop(hover,0) end
            if button._duelsPressFlash then ns.Motion.Stop(button._duelsPressFlash,0) end
        end)
    end
    if not landingArt and ns.Widgets and ns.Widgets.PressFeedback then
        ns.Widgets.PressFeedback(button, hover, feedback)
    elseif landingArt and ns.InterfaceAudio then
        ns.InterfaceAudio.Bind(button,"confirm")
    end
    -- The fixed landing calls-to-action already identify themselves; avoid
    -- the boxed help tooltip obscuring their illustration on hover.
    if not landingArt and ns.Tooltips and
        not (palette and palette.tooltip == false) then
        -- Title-only fallback retains the label when a compact button truncates it.
        -- Feature owners supply meaningful help instead of generic click instructions.
        ns.Tooltips.Bind(button, { title = function()return label:GetText() or caption end })
    end
    button.label = label
    return button
end

-- Keep native Action input, press feedback, tooltips and font fitting.
-- The icon is a texture, so it remains readable with any SharedMedia font.
function Style.StudioAction(parent,caption,slot,primary)
    local button=Style.Action(parent,caption,"footer",{
        plate=primary and "studioPrimary" or "studioControl",
        studioFeedback=true,plateCorner=caption=="" and 7 or 8,
        fontSize=14,text=C.pale,labelLeft=slot and caption~="" and 29 or 7,
        labelRight=7,minimumFont=9})
    if slot then
        local glyph=Style.StudioGlyph(button,slot,16)
        if caption=="" then glyph:SetPoint("CENTER",button,"CENTER")
        else glyph:SetPoint("LEFT",button,"LEFT",9,0) end
        button.studioGlyph=glyph
    end
    return button
end


-- Shared command-centre components. Callers own data, category selection,
-- navigation history and all actual input callbacks.
do
    local PARTS=PLATE_ROOT.."CommandCenterParts.png"
    local FINISH=PLATE_ROOT.."CommandCenterFinish.png"
    local function Part(parent,x,y,w,h,layer,sublevel,finished)
        -- Never compete with a solid fill on the same draw layer/sublevel.
        local tex=parent:CreateTexture(nil,layer or "ARTWORK",nil,sublevel or 0)
        tex:SetTexture(finished and FINISH or PARTS)
        local atlasH=finished and 256 or 512
        tex:SetTexCoord((x+.5)/1024,(x+w-.5)/1024,(y+.5)/atlasH,(y+h-.5)/atlasH)
        if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
        return tex
    end
    local POLISH=PLATE_ROOT.."CommandCenterPolish.png"
    local function PolishPart(parent,x,y,w,h,layer,sublevel)
        local tex=parent:CreateTexture(nil,layer or "ARTWORK",nil,sublevel or 0)
        tex:SetTexture(POLISH)
        tex:SetTexCoord((x+.5)/1024,(x+w-.5)/1024,(y+.5)/512,(y+h-.5)/512)
        if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
        return tex
    end
    local railGlyphs={[0]=160,[3]=204,[9]=248}
    local cardGlyphs={[0]=244,[2]=284,[1]=324,[8]=364}
    function Style.CategoryGlyph(parent,slot,size,railIcon)
        local tex
        if railIcon and railGlyphs[slot] then
            tex=Part(parent,railGlyphs[slot],144,40,40,"ARTWORK",3,true)
        elseif railIcon==false and cardGlyphs[slot] then
            tex=PolishPart(parent,cardGlyphs[slot],170,32,34,"ARTWORK",3)
        else
            tex=Style.TintedImage(parent,PLATE_ROOT.."DuelOptionsIcons.tga",C.gold,"ARTWORK")
            local x,y=slot%4,math.floor(slot/4)
            tex:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
        end
        tex:SetSize(size,size)
        if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
        return tex
    end
    function Style.CategoryRail(parent)
        local f=CreateFrame("Frame",nil,parent)
        -- The full extracted rail is the only visible plate. No inset
        -- rectangle or second rim can interrupt its crimson lower fabric.
        local art=PolishPart(f,0,0,241,512,"ARTWORK",0)
        art:SetAllPoints(f)
        function f:Layout(width,height)
            -- Native anchoring updates the full plate with the rail bounds.
        end
        return f
    end
    function Style.CategoryButton(parent,caption,slot,opts)
        opts=opts or {}
        local compact=opts.compact==true
        local b=Style.Action(parent,caption,"footer",{
            plate="commandSelected",plateCorner=12,studioFeedback=true,
            fontSize=compact and 14 or 16,text=C.text,labelLeft=compact and 43 or 57,labelRight=12,minimumFont=9,refitOnText=true,labelOffsetY=opts.labelOffsetY})
        b.label:SetJustifyH("LEFT")
        local size=compact and 30 or 40
        b.glyph=opts.glyph and opts.glyph(b,slot,size) or Style.CategoryGlyph(b,slot,size,true)
        b.glyph:SetPoint("LEFT",b,"LEFT",compact and 8 or 11,0)
        local seam=b:CreateTexture(nil,"ARTWORK")
        seam:SetColorTexture(.75,.60,.37,.16)
        seam:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",14,0)
        seam:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-14,0)
        seam:SetHeight(Style.Pixel(b,1))
        local wash=b:CreateTexture(nil,"BACKGROUND",nil,2)
        wash:SetColorTexture(.95,.68,.26,.075)
        wash:SetPoint("TOPLEFT",b,"TOPLEFT",5,-3)
        wash:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-5,3)
        wash:Hide()
        function b:SetSelected(on)
            self.categorySelected=on==true
            -- PlateFeedback calls SetTint, which can restore texture alpha.
            -- Visibility, not alpha, is the selected plate's state contract.
            self.plate:SetShown(self.categorySelected)
            seam:SetShown(not self.categorySelected)
            wash:Hide()
        end
        b:HookScript("OnEnter",function(self) wash:SetShown(not self.categorySelected) end)
        b:HookScript("OnLeave",function()wash:Hide()end)
        b:HookScript("OnHide",function()wash:Hide()end)
        b:SetSelected(false)
        return b
    end
    -- All four Options categories share the original castle/fabric spans.
    -- The label-free variant atlas replaces only the left emblem span.
    local categoryBannerLeft={[3]=0,[9]=256}
    local categoryBannerArt=PLATE_ROOT.."CategoryBannerEmblems.png"
    function Style.CategoryBanner(parent)
        local f=CreateFrame("Frame",nil,parent)
        local base=Style.Fill(f,{.13,.043,.045,1})
        local left=Part(f,0,0,254,136,"ARTWORK",0,true)
        local middle=Part(f,254,0,386,136,"ARTWORK",0,true)
        local right=Part(f,640,0,320,136,"ARTWORK",0,true)
        local scene=f:CreateTexture(nil,"ARTWORK",nil,0)
        scene:SetVertexColor(.66,.45,.36,1)
        local shade=f:CreateTexture(nil,"ARTWORK",nil,1)
        shade:SetColorTexture(.13,.043,.045,1)
        if shade.SetGradient and CreateColor then
            shade:SetGradient("HORIZONTAL",CreateColor(.13,.043,.045,1),CreateColor(.13,.043,.045,0))
        else shade:SetAlpha(.40) end
        local emblem=CreateFrame("Frame",nil,f)
        emblem:EnableMouse(false)
        local icon=Style.CategoryGlyph(emblem,0,66);icon:SetPoint("CENTER",emblem,"CENTER")
        local genericRim=Style.Plate(f,"commandBanner",{corner=14,center=false,layer="OVERLAY",sublevel=-2})
        local title=Style.Text(f,"",32,C.gold)
        title:SetJustifyH("LEFT")
        local detail=Style.Text(f,"",16,C.text)
        detail:SetJustifyH("LEFT");detail:SetJustifyV("TOP");detail:SetWordWrap(true)
        function f:SetCategory(name,help,slot,art)
            local variant=categoryBannerLeft[slot]
            local finished=art==nil
            if slot==6 then
                -- Reuse the finished banner spans with the arena crest cap.
                -- If the client rejects the cap, keep the old scene fallback.
                finished=left:SetTexture(PLATE_ROOT.."WarGamesBannerEmblem.png")~=false
                left:SetTexCoord(.5/256,253.5/256,.5/256,135.5/256)
            elseif variant~=nil then
                -- Explicit false means the client rejected the texture.
                -- Retain the old generic scene as a safe fallback.
                finished=left:SetTexture(categoryBannerArt)~=false
                left:SetTexCoord((variant+.5)/512,(variant+253.5)/512,.5/256,135.5/256)
            else
                left:SetTexture(FINISH)
                left:SetTexCoord(.5/1024,253.5/1024,.5/256,135.5/256)
            end
            left:SetShown(finished);middle:SetShown(finished);right:SetShown(finished)
            base:SetShown(not finished);genericRim:SetShown(not finished)
            emblem:SetShown(not finished);scene:SetShown(not finished);shade:SetShown(not finished)
            if art and not finished then scene:SetTexture(art) end
            local x,y=slot%4,math.floor(slot/4)
            icon:SetTexCoord(x/4,(x+1)/4,y/4,(y+1)/4)
            if ns.Localization then
                ns.Localization.Bind(title,name);ns.Localization.Bind(detail,help or "")
            else title:SetText(name);detail:SetText(help or "") end
        end
        function f:Layout(w,h)
            local artWidth=math.max(1,math.min(w*.31,h*254/136))
            local rightWidth=math.max(1,math.min(w*.37,h*320/136))
            left:ClearAllPoints();left:SetPoint("TOPLEFT",f,"TOPLEFT");left:SetSize(artWidth,h)
            middle:ClearAllPoints();middle:SetPoint("TOPLEFT",left,"TOPRIGHT");middle:SetSize(math.max(1,w-artWidth-rightWidth),h)
            right:ClearAllPoints();right:SetPoint("TOPRIGHT",f,"TOPRIGHT");right:SetSize(rightWidth,h)
            scene:ClearAllPoints();scene:SetPoint("TOPRIGHT",f,"TOPRIGHT",-4,-4);scene:SetSize(math.min(w*.56,(h-8)*2.8),h-8)
            scene:SetTexCoord(.12,.88,.25,.75)
            shade:ClearAllPoints();shade:SetPoint("TOPLEFT",scene,"TOPLEFT");shade:SetPoint("BOTTOMRIGHT",scene,"BOTTOMRIGHT")
            emblem:ClearAllPoints();emblem:SetPoint("LEFT",f,"LEFT",5,0);emblem:SetSize(artWidth,h-8)
            local glyphSize=math.min(74,h*.67,artWidth*.68);icon:SetSize(glyphSize,glyphSize)
            local x=artWidth+10;local tw=math.max(1,w-x-18)
            title:ClearAllPoints();title:SetPoint("TOPLEFT",f,"TOPLEFT",x,-math.floor(h*.22));title:SetSize(tw,math.floor(h*.33))
            detail:ClearAllPoints();detail:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-3);detail:SetSize(tw,math.max(20,math.floor(h*.38)))
            Style.ConstrainText(title,tw,math.floor(h*.33),13,false)
            Style.ConstrainText(detail,tw,math.max(20,math.floor(h*.38)),10,true)
        end
        return f
    end
    -- One uninterrupted header image owns the top corners, the gold
    -- upper rim and the divider. The body rim begins at its bottom edge.
    -- No sliced joins or second card border are drawn over the heading.
    function Style.CommandCardSkin(card,band)
        if card.commandCard then return end
        if card.optionsPlate then card.optionsPlate:SetShown(false) end
        if card.optionsFace then card.optionsFace:Hide() end
        if card.optionsSeam then card.optionsSeam:Hide() end

        local fill=Style.Fill(card,{.055,.054,.049,1})
        fill:ClearAllPoints()
        fill:SetPoint("TOPLEFT",band,"BOTTOMLEFT",2,0)
        fill:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",-3,3)

        local header=PolishPart(card,244,80,462,40,"ARTWORK",0)
        header:SetPoint("TOPLEFT",card,"TOPLEFT")
        header:SetPoint("BOTTOMRIGHT",band,"BOTTOMRIGHT",1,0)

        local bl=Part(card,0,196,12,12,"ARTWORK",2,true)
        local br=Part(card,52,196,12,12,"ARTWORK",2,true)
        bl:SetPoint("BOTTOMLEFT",card,"BOTTOMLEFT");bl:SetSize(12,12)
        br:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT");br:SetSize(12,12)
        local bottom=Part(card,12,196,40,12,"ARTWORK",2,true)
        bottom:SetPoint("BOTTOMLEFT",bl,"BOTTOMRIGHT")
        bottom:SetPoint("TOPRIGHT",br,"TOPLEFT")
        local sideL=Part(card,0,180,12,4,"ARTWORK",2,true)
        local sideR=Part(card,52,180,12,4,"ARTWORK",2,true)
        sideL:SetPoint("TOPLEFT",header,"BOTTOMLEFT")
        sideL:SetPoint("BOTTOMLEFT",bl,"TOPLEFT");sideL:SetWidth(12)
        sideR:SetPoint("TOPRIGHT",header,"BOTTOMRIGHT")
        sideR:SetPoint("BOTTOMRIGHT",br,"TOPRIGHT");sideR:SetWidth(12)
        card.commandCard=true
    end

    -- Exact extracted red utility surface; input, font fitting and
    -- motion feedback still belong to Style.Action.
    -- One visual factory for labeled actions and local checked actions.
    -- Style.Action remains the native click, feedback, font and tooltip owner.
    function Style.CommandAction(parent,caption,opts)
        opts=opts or {}
        local icon,slot=opts.icon,opts.slot
        local hasCheck=opts.checked~=nil
        local b=Style.Action(parent,caption,"footer",{
            plate=opts.primary and "commandUtility" or "commandActionSecondary",
            plateCorner=10,studioFeedback=true,
            fontSize=opts.compact and 13 or 14,text=C.text,
            labelLeft=hasCheck and 34 or ((icon or slot~=nil) and 29 or 12),
            labelRight=12,minimumFont=9,refitOnText=true})
        if hasCheck then
            local checkBox=CreateFrame("Frame",nil,b)
            checkBox:SetSize(20,20);checkBox:SetPoint("LEFT",b,"LEFT",11,0)
            checkBox:EnableMouse(false)
            Style.Plate(checkBox,"studioControl",{corner=4,layer="BACKGROUND"})
            local mark=Style.StudioGlyph(checkBox,9,16)
            mark:SetPoint("CENTER",checkBox,"CENTER")
            function b:SetActionChecked(value)
                mark:SetShown(value==true)
            end
            b:SetActionChecked(opts.checked)
        elseif icon then
            local glyph=Style.TintedImage(b,icon,C.gold,"ARTWORK")
            glyph:SetSize(15,15)
            glyph:SetPoint("LEFT",b,"LEFT",12,0)
            if ns.Chrome then ns.Chrome.Sharp(glyph) end
            b.utilityGlyph=glyph
        elseif slot~=nil then
            local glyph=Style.StudioGlyph(b,slot,16)
            glyph:SetPoint("LEFT",b,"LEFT",9,0)
            b.studioGlyph=glyph
        end
        if opts.onClick then b:SetScript("OnClick",opts.onClick) end
        return b
    end

    function Style.UtilityAction(parent,caption,onClick,opts)
        opts=opts or {}
        local icon=opts.icon
        if icon==nil then icon="Interface\\AddOns\\DuelsReimagined\\Media\\Controls\\reset.tga" end
        local b=Style.CommandAction(parent,caption,{primary=true,compact=true,icon=icon,onClick=onClick})
        function b:LayoutUtility(available,scale)
            scale=math.max(1,scale or 1)
            local width=math.floor(174*scale+.5)
            self:SetSize(math.min(available or width,width),scale>1.2 and 30 or 26)
        end
        b:LayoutUtility()
        return b
    end

    -- Reusable opt-in cosmetic scrollbar treatment. Widgets.ScrollBar
    -- continues to own the geometry, mouse capture and scroll offset.
    function Style.CommandScrollSkin(bar,thumb)
        local track=CreateFrame("Frame",nil,bar)
        track:EnableMouse(false);track:SetFrameLevel(bar:GetFrameLevel())
        track:SetPoint("TOP",bar,"TOP");track:SetPoint("BOTTOM",bar,"BOTTOM");track:SetWidth(8)
        Style.Plate(track,"commandTrack",{cornerX=3,cornerY=7})
        local handle=CreateFrame("Frame",nil,bar)
        handle:EnableMouse(false);handle:SetFrameLevel(bar:GetFrameLevel()+1)
        handle:SetPoint("TOPLEFT",thumb,"TOPLEFT")
        handle:SetPoint("BOTTOMRIGHT",thumb,"BOTTOMRIGHT")
        Style.Plate(handle,"commandThumb",{cornerX=3,cornerY=7})
        return function(active)
            handle:SetAlpha(active and 1 or .79)
        end
    end
    function Style.BackButton(parent,caption,onClick)
        local b=Style.Action(parent,caption or "Back","footer",{
            plate="studioControl",plateCorner=8,studioFeedback=true,
            text=C.text,fontSize=14,minimumFont=9,refitOnText=true})
        b:SetSize(64,27)
        if onClick then b:SetScript("OnClick",onClick) end
        return b
    end
end

-- One permanent Duel Hall palette. Font repaint may run after the optional
-- EllesmereUI font changes, but it cannot tint our panels or copper artwork.
function Style.ApplyTheme(fontPath)
    for name, hex in pairs(duelHall) do
        local value, target = Hex(hex), C[name]
        target[1], target[2], target[3], target[4] = unpack(value)
    end
    for _, entry in ipairs(colorTextures) do
        local value = C[entry.token]
        -- WoW may overwrite a texture's alpha while changing its color.
        -- Preserve transient hover/selected/gloss opacity across theme
        -- changes, including palettes received from EllesmereUI.
        local opacity = entry.region:GetAlpha()
        if entry.mode == "vertex" then
            entry.region:SetVertexColor(unpack(value))
        else
            entry.region:SetColorTexture(unpack(value))
        end
        entry.region:SetAlpha(opacity)
    end
    activeThemeFont=fontPath
    themeApplied=true
    for _,entry in ipairs(fontStrings) do Style.RefreshFontEntry(entry) end
end

-- Lazy windows may be built after the last theme repaint. Reuse the resolved
-- face and the same sizing/outline policy without repainting unrelated pages.
function Style.RefreshFontEntry(entry)
    local fs=entry.label
    local fontPath = activeThemeFont
    local path = fontPath or (entry.role == "display" and "Fonts\\MORPHEUS.TTF")
        or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local scale=ns.Settings and ns.Settings.Get("fontScale") or 1
    local mode = ns.Settings and ns.Settings.Get("fontOutline") or "default"
    local size=entry.size*scale
    local outline=entry.outline and "OUTLINE" or ""
    if mode == "none" then outline = ""
    elseif mode == "outline" then outline = "OUTLINE"
    elseif mode == "thick" then outline = "THICKOUTLINE" end
    if not fs:SetFont(path,size,outline) then
        fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,outline)
    end
    if entry.token then fs:SetTextColor(unpack(C[entry.token])) end
    FitLabelFont(entry)
end
-- A pooled label can switch presentation without duplicate font registrations.
function Style.SetRegisteredFontSize(region,size)
    for _,entry in ipairs(fontStrings) do
        if entry.label==region then
            if entry.size~=size then
                entry.size=size
                Style.RefreshFontEntry(entry)
            end
            return true
        end
    end
    return false
end

function Style.RefreshFontRegion(region)
    for _,entry in ipairs(fontStrings) do
        if entry.label==region then Style.RefreshFontEntry(entry);return true end
    end
    return false
end
