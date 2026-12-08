local _,ns=...
-- Retail broadcast: native Commentator owns every live player, bar, spell,
-- score, camera and match transition. This module owns only presentation.
if not ns.Client.IsRetail() then return end
local V={};ns.SpectatorBroadcast=V
local S=ns.RuntimeSafety
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok then return S.Plain(v) end
end
local function Number(v)
    v=S.Plain(v,nil,"number")
    if v and v==v and v>-math.huge and v<math.huge then return v end
end
local function Combat() return Read(InCombatLockdown)~=false end
local function Active()
    return Read(C_Commentator and C_Commentator.IsSpectating)==true
        and Read(IsWargame)==true
end
function V.IsLive() return Active() end
-- Native XML frame 300x100; two spell rows extend to ~177 units,
-- and seven tracked icons can extend inward to ~390 units.
function V.Geometry(w,h,n)
    w,h,n=Number(w),Number(h),Number(n)
    if not w or not h or not n or w<240 or h<200 or n<1 or n>5 or n%1~=0 then return end
    -- The approved crop is wider and shallower than the generic plate.
    -- The second native spell tray may extend below the housing, so leave
    -- room for it before the next row's name/bars and reserve the last tail.
    local score=math.min(1.40,w*.49/594,h*.18/115)
    local top=math.max(h*.13,score*94+8)
    local scale=math.min(1,w*.19/430,(h*.79-top)/(n*200+10))
    if scale<.22 or score<.22 then return end
    return {score=score,scale=scale,top=top,pitch=200*scale,margin=math.max(10,w*.023),scoreTop=8+35.5*score}
end
-- Literal component-scoped extraction from the approved 2026-12-08
-- concept. Full-resolution RGBA art; only fixed DR letters are in pixels.
-- Native score/name/health/cooldown data never appears in the texture.
local ATLAS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorMetalwork.png"
local REGIONS={
    scoreboard={2,834,2,163},
    housing={2,166,2,96},
    portrait={170,252,2,84},
    backing={170,252,90,172},
    medallion={2,44,100,142},
    cooldown={48,81,100,133},
}
local ROW_ATLAS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorPlayerMetalwork.png"
local scoreSkins=setmetatable({},{__mode="k"})
local rowSkins=setmetatable({},{__mode="k"})
local function UV(tex,key,mirror)
    local r=REGIONS[key]
    local width=key=="scoreboard" and 1024 or 256
    local l,h=r[1]/width,r[2]/width
    if mirror then l,h=h,l end
    tex:SetTexCoord(l,h,r[3]/256,r[4]/256)
end
local function Art(parent,key,layer,sublevel)
    local tex=parent:CreateTexture(nil,layer,nil,sublevel)
    tex:Hide()
    local loaded=tex:SetTexture(key=="scoreboard" and ATLAS or ROW_ATLAS)
    assert(loaded~=false)
    UV(tex,key,false)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(tex) end
    return tex
end
local function ScoreSkin(score)
    local skin=scoreSkins[score]
    if skin then return skin end
    local plate=Art(score,"scoreboard","BACKGROUND",2)
    plate:SetSize(594,115)
    plate:SetPoint("CENTER",score.Bar,"CENTER",0,3)
    skin={plate=plate};scoreSkins[score]=skin
    return skin
end
local function RowSkin(row)
    local skin=rowSkins[row]
    if skin then return skin end
    local plate=Art(row.Bars,"housing","BACKGROUND",2)
    local backing=Art(row.Circle,"backing","BACKGROUND",0)
    backing:SetSize(123,123);backing:SetPoint("CENTER",row.Circle,"CENTER",1,-2)
    local ring=Art(row.Circle,"portrait","OVERLAY",4)
    ring:SetSize(123,123);ring:SetPoint("CENTER",row.Circle,"CENTER",1,-2)
    skin={plate=plate,ring=ring,backing=backing,trackers={},spells={}}
    rowSkins[row]=skin
    return skin
end
local function Points(region)
    local n=Number(region:GetNumPoints())
    assert(n and n>=0 and n<=8)
    local points={}
    for i=1,n do
        local p,r,rp,x,y=region:GetPoint(i)
        assert(S.Accessible(p) and S.Accessible(r) and S.Accessible(rp) and S.Accessible(x) and S.Accessible(y))
        x,y=x or 0,y or 0
        assert(Number(x) and Number(y))
        points[i]={p,r,rp,x,y}
    end
    return points
end
local function Save(frame)
    local scale=Number(frame:GetScale())
    assert(scale and scale>0)
    return {frame=frame,scale=scale,points=Points(frame),opacity={},regions={}}
end
local function PutPoints(region,points)
    region:ClearAllPoints()
    for _,p in ipairs(points) do region:SetPoint(p[1],p[2],p[3],p[4],p[5]) end
end
local function HideOriginal(saved,tex)
    if not tex then return end
    if saved.opacity[tex]==nil then
        local a=Number(tex:GetAlpha());assert(a~=nil)
        saved.opacity[tex]=a
    end
    tex:SetAlpha(0)
end
local function Anchor(saved,region,points,width,justify,height)
    local s=saved.regions[region]
    if not s then
        s={points=Points(region)}
        if width then s.width=Number(region:GetWidth());assert(s.width~=nil) end
        if height then s.height=Number(region:GetHeight());assert(s.height~=nil) end
        if justify then s.justify=S.Plain(region:GetJustifyH(),nil,"string");assert(s.justify) end
        saved.regions[region]=s
    end
    if width then region:SetWidth(width) end
    if height then region:SetHeight(height) end
    if justify then region:SetJustifyH(justify) end
    PutPoints(region,points)
end
local function Restore(saved,anchors)
    if not saved then return end
    local f=saved.frame
    if saved.skin then
        saved.skin.plate:Hide()
        if saved.skin.ring then saved.skin.ring:Hide() end
        if saved.skin.backing then saved.skin.backing:Hide() end
        for _,parts in pairs(saved.skin.trackers or {}) do parts.ring:Hide();parts.backing:Hide() end
        for _,tex in pairs(saved.skin.spells or {}) do tex:Hide() end
    end
    for tex,a in pairs(saved.opacity) do pcall(tex.SetAlpha,tex,a) end
    -- Restore native child anchors even when Blizzard has already released
    -- the row itself. Its next Init/SetAlignment must see original anchors.
    for region,s in pairs(saved.regions) do
        pcall(function()
            if s.width then region:SetWidth(s.width) end
            if s.height then region:SetHeight(s.height) end
            if s.scale then region:SetScale(s.scale) end
            if s.justify then region:SetJustifyH(s.justify) end
            PutPoints(region,s.points)
        end)
    end
    pcall(f.SetScale,f,saved.scale)
    if anchors then pcall(PutPoints,f,saved.points) end
end
local function PaintScore(score,saved)
    saved.skin=ScoreSkin(score)
    -- Replace only chrome. Do not copy, reformat or recompute any of
    -- Blizzard's actual names, score labels, timer or dampening values.
    HideOriginal(saved,score.Bar)
    for _,box in ipairs({score.ScoreLeft,score.ScoreRight,score.Clock}) do
        for _,region in ipairs({box:GetRegions()}) do
            if region:GetObjectType()=="Texture" then HideOriginal(saved,region) end
        end
    end
    HideOriginal(saved,score.Dampener.Background)
    -- Anchor the existing native regions to the extracted compartments.
    Anchor(saved,score.ScoreLeft,{{"CENTER",score.Bar,"CENTER",-244,0}})
    Anchor(saved,score.ScoreRight,{{"CENTER",score.Bar,"CENTER",244,0}})
    Anchor(saved,score.Team1Name,{{"CENTER",score.Bar,"CENTER",-128,0}},174,"CENTER")
    Anchor(saved,score.Team2Name,{{"CENTER",score.Bar,"CENTER",137,0}},174,"CENTER")
    Anchor(saved,score.Clock,{{"CENTER",score.Bar,"CENTER",0,-37}})
    Anchor(saved,score.Dampener,{{"CENTER",score.Bar,"CENTER",0,0}})
    -- Keep native dampening icon/label animation, logo and score controls.
    saved.skin.plate:Show()
end
-- Scale complete native control frames, not their displayed data.
-- Store each original scale and all anchors for pooled reuse/fallback.
local function ScaledAnchor(saved,region,point,root,relative,x,y,scale)
    Anchor(saved,region,{{point,root,relative,x/scale,y/scale}})
    local original=saved.regions[region]
    if not original.scale then original.scale=Number(region:GetScale());assert(original.scale and original.scale>0) end
    region:SetScale(scale)
end
local function PaintTracker(saved,tracker,row,top,x,y)
    if not tracker then return end
    local parts=saved.skin.trackers[tracker]
    if not parts then
        local back=Art(tracker,"backing","BACKGROUND",-1)
        back:SetSize(42,42);back:SetPoint("CENTER")
        local ring=Art(tracker,"medallion","OVERLAY",3)
        ring:SetSize(44,44);ring:SetPoint("CENTER")
        parts={backing=back,ring=ring};saved.skin.trackers[tracker]=parts
    end
    HideOriginal(saved,tracker.Overlay)
    ScaledAnchor(saved,tracker,"CENTER",row,top,x,y,1.42)
    parts.backing:Show();parts.ring:Show()
end
local function PaintRow(row,saved,side)
    saved.skin=RowSkin(row)
    local health,power=row.Bars.HealthBar,row.Bars.PowerBar
    local plate=saved.skin.plate
    local left=side==1
    local outer=left and "LEFT" or "RIGHT"
    local dir=left and 1 or -1
    local top="TOP"..outer
    -- Exact coordinate system from the approved original 285x110 crop:
    -- 1.5 logical units per source pixel. Both sides share the same
    -- compartments: housing x82/y12, health x95/y37, power x95/y58,
    -- trinket center x85/y82, racial center x254/y35.
    -- No stretching of the plate to fit unrelated native bar anchors.
    UV(plate,"housing",not left)
    plate:ClearAllPoints();plate:SetSize(246,141)
    plate:SetPoint(top,row,top,123*dir,-18)
    HideOriginal(saved,row.Bars.Overlay)
    HideOriginal(saved,row.Circle.TrimOverlay)
    Anchor(saved,row.Circle,{{top,row,top,22*dir,-6}})
    Anchor(saved,health,{{top,row,top,142.5*dir,-55.5}},207,nil,27)
    Anchor(saved,power,{{top,row,top,142.5*dir,-87}},207,nil,10.5)
    Anchor(saved,row.Name,{
        {"BOTTOMLEFT",health,"TOPLEFT",left and 9 or 2,7},
        {"BOTTOMRIGHT",health,"TOPRIGHT",left and -2 or -9,7},
    },nil,outer)
    if row.Name.ApplyFontObjects then row.Name:ApplyFontObjects() end
    PaintTracker(saved,row.CCRemover,row,top,127.5*dir,-123)
    PaintTracker(saved,row.RacialAbilityTracker,row,top,381*dir,-52.5)
    -- Native trays retain ownership of all pooled spells, icons, charge
    -- counts, cooldowns and debuffs. The tray root moves as a single unit.
    -- Preserve the native width and mirror/order; reserve a second row.
    if row.DefensiveSpellTray then
        ScaledAnchor(saved,row.DefensiveSpellTray,top,row,top,168*dir,-107,1.20)
    end
    if row.DebuffSpellTray then
        -- Preserve the existing relative alignment to the defensive tray.
        local tray=row.DebuffSpellTray
        local original=saved.regions[tray]
        if not original then original={points=Points(tray)};saved.regions[tray]=original end
        if not original.scale then original.scale=Number(tray:GetScale());assert(original.scale and original.scale>0) end
        tray:SetScale(1.20)
    end
    if row.OffensiveSpellTray then
        ScaledAnchor(saved,row.OffensiveSpellTray,top,row,top,168*dir,-151,1.20)
    end
    -- Fixture spell frames use the extracted bezel; live spells retain
    -- Blizzard's own square border and cooldown rendering.
    for _,spell in ipairs(row.previewSpells or {}) do
        local tex=saved.skin.spells[spell]
        if not tex then
            tex=Art(spell,"cooldown","OVERLAY",1)
            tex:SetSize(36,36);tex:SetPoint("CENTER")
            saved.skin.spells[spell]=tex
        end
        tex:Show()
    end
    plate:Show();saved.skin.backing:Show();saved.skin.ring:Show()
end
local function Place(frame,root,point,scale,x,y)
    frame:SetScale(scale);frame:ClearAllPoints()
    frame:SetPoint(point,root,point,x/scale,y/scale)
end
local function Apply(root,score,teams,saved)
    local g=V.Geometry(root:GetWidth(),root:GetHeight(),math.max(#teams[1],#teams[2]))
    assert(g and score.Bar and score.ScoreLeft and score.ScoreRight and score.Clock
        and score.Team1Name and score.Team2Name and score.Dampener)
    saved.score=saved.score or Save(score)
    for side=1,2 do
        for _,row in ipairs(teams[side]) do
            assert(row.Bars and row.Bars.Overlay and row.Bars.HealthBar and row.Bars.PowerBar
                and row.Circle and row.Circle.TrimOverlay and row.Name)
            saved.rows[row]=saved.rows[row] or Save(row)
        end
    end
    PaintScore(score,saved.score)
    Place(score,root,"TOP",g.score,0,-g.scoreTop)
    for side=1,2 do
        for i,row in ipairs(teams[side]) do
            PaintRow(row,saved.rows[row],side)
            Place(row,root,side==1 and "TOPLEFT" or "TOPRIGHT",g.scale,
                side==1 and g.margin or -g.margin,-g.top-(i-1)*g.pitch)
        end
    end
end
function V.ApplyPreview(root,score,teams,saved) return pcall(Apply,root,score,teams,saved) end
local function ResetRows(saved,released)
    for _,row in pairs(saved.rows) do Restore(row,not released) end
    saved.rows={}
end
function V.RestorePreview(saved)
    ResetRows(saved,false);Restore(saved.score,true);saved.score=nil
end
local state={rows={}}
local bound,failed,status=nil,false,"idle"
local function Reset() V.RestorePreview(state) end
local function Fail(reason)
    failed=true;status=reason
    if not Combat() then pcall(Reset) end
    if ns.Diagnostics and ns.Diagnostics.Record then pcall(ns.Diagnostics.Record,"Spectator broadcast",reason) end
end
local function Update()
    if Combat() then return end
    if failed then Reset();return end
    if not Active() then Reset();status="native";return end
    if ns.SpectatorPreview and ns.SpectatorPreview.IsActive() then ns.SpectatorPreview.Stop() end
    if not bound or not bound.Scoreboard or not bound.Scoreboard:IsShown() then
        Reset();status="waiting";return
    end
    local teams=bound.unitFrames
    if not S.Accessible(teams) or type(teams)~="table" or type(teams[1])~="table" or type(teams[2])~="table" then
        Fail("native_frame_contract");return
    end
    if #teams[1]==0 or #teams[2]==0 then Reset();status="waiting";return end
    if #teams[1]>5 or #teams[2]>5 then Reset();status="unsupported_roster";return end
    for side=1,2 do
        for _,row in ipairs(teams[side]) do
            local unit=S.Plain(row.unitToken,nil,"string")
            if not unit or unit=="" then Reset();status="waiting";return end
        end
    end
    Apply(bound,bound.Scoreboard,teams,state)
    status="styled_unverified"
end
local function SafeUpdate()
    if not pcall(Update) then Fail("presentation_error") end
end
local function Bind()
    if bound or not Active() then return end
    local root=_G.Commentator
    if not root then status="waiting";return end
    if type(hooksecurefunc)~="function" or type(root.InitUnitFrames)~="function"
        or type(root.ClearUnitFrames)~="function" or type(root.Shutdown)~="function"
        or type(root.HookScript)~="function" or not root.Scoreboard then
        Fail("native_frame_contract");return
    end
    bound=root
    -- Post-hooks preserve Blizzard's sorted-index camera mapping. Released
    -- pooled rows must not have their obsolete anchors resurrected.
    hooksecurefunc(root,"ClearUnitFrames",function()
        if not pcall(ResetRows,state,true) then Fail("release_error") end
    end)
    hooksecurefunc(root,"InitUnitFrames",SafeUpdate)
    hooksecurefunc(root,"Shutdown",function()
        if not Combat() then pcall(Reset) end
        status="native"
    end)
    root:HookScript("OnSizeChanged",SafeUpdate)
    root.Scoreboard:HookScript("OnShow",SafeUpdate)
end
local function Refresh()
    if not pcall(Bind) then Fail("hook_error");return end
    SafeUpdate()
end
function V.GetStatus() return status end
local driver=CreateFrame("Frame")
for _,event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD",
    "COMMENTATOR_ENTER_WORLD","COMMENTATOR_PLAYER_UPDATE","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_REGEN_ENABLED"}) do
    pcall(driver.RegisterEvent,driver,event)
end
driver:SetScript("OnEvent",function(_,event,arg)
    if event=="ADDON_LOADED" and arg~="Blizzard_Commentator" then return end
    if event=="PLAYER_LEAVING_WORLD" then
        if not Combat() then pcall(Reset) end
        status="native";return
    elseif event=="PLAYER_ENTERING_WORLD" and not Active() then failed=false end
    Refresh()
end)
