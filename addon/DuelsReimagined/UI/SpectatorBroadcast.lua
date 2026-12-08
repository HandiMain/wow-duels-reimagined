local _,ns=...
-- Retail broadcast: native Commentator owns every live player, bar, spell,
-- score, camera and match transition. This module owns only presentation.
local retail=ns.Client.IsRetail()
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
    return retail and Read(C_Commentator and C_Commentator.IsSpectating)==true
        and Read(IsWargame)==true
end
function V.IsLive() return Active() end
function V.IsEnabled() return ns.Settings.Get("spectatorBroadcastEnabled")==true end
-- Native XML frame 300x100; two spell rows extend to ~177 units,
-- and seven tracked icons can extend inward to ~390 units.
function V.Geometry(w,h,n,extraRow)
    w,h,n=Number(w),Number(h),Number(n)
    if not w or not h or not n or w<240 or h<200 or n<1 or n>5 or n%1~=0 then return end
    -- The approved crop is wider and shallower than the generic plate.
    -- The second native spell tray may extend below the housing, so leave
    -- room for it before the next row's name/bars and reserve the last tail.
    local score=math.min(1.40,w*.49/594,h*.18/115)
    local top=math.max(h*.13,score*94+8)
    -- The approved Hero Card is 377x120 source pixels. Reserve a
    -- separate native offensive row when Blizzard exposes one.
    local pitch=extraRow and 164 or 124
    local fit=math.min(1.45,w*.225/377,(h*.81-top)/(n*pitch+4))
    if fit<.22 or score<.22 then return end
    local preference=ns.Settings.Get("spectatorCardScale")
    local scale=fit*preference
    -- Card size and vertical spacing are independent. The minimum pitch
    -- reserves the entire card plus any native second tray. The maximum
    -- uses five slots (even for smaller teams) so 5v5 reaches ~90% height
    -- and departures do not wildly redistribute a short roster.
    local minPitch=pitch*scale
    local maxPitch=math.max(minPitch,(h*.90-top-minPitch)/4)
    local spacing=ns.Settings.Get("spectatorCardSpacing")
    local rowPitch=minPitch+(maxPitch-minPitch)*spacing
    -- Reserve the original scoreboard clearance even when it is smaller:
    -- the scoreboard slider must not change card size or position.
    local scoreScale=score*ns.Settings.Get("spectatorScoreScale")
    return {score=scoreScale,scale=scale,top=top,pitch=rowPitch,rowExtent=minPitch,margin=math.max(10,w*.018),scoreTop=8+35.5*scoreScale}
end
-- Literal component-scoped extraction from the approved 2026-12-08
-- concept. Full-resolution RGBA art; only fixed DR letters are in pixels.
-- Native score/name/health/cooldown data never appears in the texture.
local ATLAS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorMetalwork.png"
local REGIONS={
    scoreboard={2,834,2,163},
    housing={2,379,2,122},
    cooldown={2,42,130,169},
}
local ROW_ATLAS="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectatorHeroCards.png"
local scoreSkins=setmetatable({},{__mode="k"})
local rowSkins=setmetatable({},{__mode="k"})
local function UV(tex,key,mirror)
    local r=REGIONS[key]
    local width=key=="scoreboard" and 1024 or 512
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
    -- The portrait ring, paired utility rings, bar channels and gold
    -- silhouette are one continuous piece of extracted card metalwork.
    local plate=Art(row.Bars,"housing","BACKGROUND",2)
    plate:SetSize(377,120)
    skin={plate=plate,spells={}}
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
    -- Native icon and radial cooldown remain intact; use the integrated
    -- gold ring in the card instead of a duplicate native rim.
    HideOriginal(saved,tracker.Overlay)
    ScaledAnchor(saved,tracker,"CENTER",row,top,x,y,.95)
end
local function TrayWidth(tray)
    if not tray then return 0 end
    local w=Number(tray:GetWidth())
    assert(w and w>=0)
    return w<=1 and 0 or w
end
local function PaintTrays(row,saved,top,dir)
    local defensive,debuff,offensive=row.DefensiveSpellTray,row.DebuffSpellTray,row.OffensiveSpellTray
    local dw,bw,ow=TrayWidth(defensive),TrayWidth(debuff),TrayWidth(offensive)
    local total=dw+bw
    -- Four fixture slots match the source crop. If a native tray contains
    -- more icons, fit its complete width, not an arbitrary first-four list.
    local start=total*1.10<=186 and 168 or 116
    local scale=math.min(1.10,(354-start)/math.max(1,total))
    assert(scale>=.42)
    if defensive then ScaledAnchor(saved,defensive,top,row,top,start*dir,-77,scale) end
    if debuff then ScaledAnchor(saved,debuff,top,row,top,(start+dw*scale)*dir,-77,scale) end
    if offensive then
        local offScale=math.min(1.10,238/math.max(1,ow))
        assert(offScale>=.42)
        ScaledAnchor(saved,offensive,top,row,top,116*dir,-120,offScale)
    end
end
local function PaintRow(row,saved,side)
    saved.skin=RowSkin(row)
    local health,power=row.Bars.HealthBar,row.Bars.PowerBar
    local plate=saved.skin.plate
    local left=side==1
    local outer=left and "LEFT" or "RIGHT"
    local dir=left and 1 or -1
    local top="TOP"..outer
    -- Coordinates relative to the approved 377x120 extraction. Portrait
    -- centre (61,56), health (118,41), power (118,57), utility (286,35)
    -- and (331,35), cooldown strip (168,77). Mirror the actual row.
    UV(plate,"housing",not left)
    plate:ClearAllPoints()
    plate:SetPoint(top,row,top,0,0)
    HideOriginal(saved,row.Bars.Overlay)
    HideOriginal(saved,row.Circle.TrimOverlay)
    Anchor(saved,row.Circle,{{"CENTER",row,top,61*dir,-56}})
    Anchor(saved,health,{{top,row,top,118*dir,-41}},141,nil,13)
    Anchor(saved,power,{{top,row,top,118*dir,-57}},141,nil,13)
    Anchor(saved,row.Name,{
        {"BOTTOMLEFT",health,"TOPLEFT",0,6},
        {"BOTTOMRIGHT",health,"TOPRIGHT",0,6},
    },nil,outer)
    if row.Name.ApplyFontObjects then row.Name:ApplyFontObjects() end
    PaintTracker(saved,row.CCRemover,row,top,286*dir,-35)
    PaintTracker(saved,row.RacialAbilityTracker,row,top,331*dir,-35)
    PaintTrays(row,saved,top,dir)
    -- The fixture has no native border; use the isolated source bezel.
    -- Live spell borders, cooldown swipes, charges and glows stay native.
    for _,spell in ipairs(row.previewSpells or {}) do
        local tex=saved.skin.spells[spell]
        if not tex then
            tex=Art(spell,"cooldown","OVERLAY",1)
            tex:SetSize(36,35);tex:SetPoint("CENTER")
            saved.skin.spells[spell]=tex
        end
        tex:Show()
    end
    plate:Show()
end
local function Place(frame,root,point,scale,x,y)
    frame:SetScale(scale);frame:ClearAllPoints()
    frame:SetPoint(point,root,point,x/scale,y/scale)
end
local function Apply(root,score,teams,saved)
    local extraRow=false
    local current={}
    for side=1,2 do
        for _,row in ipairs(teams[side]) do
            current[row]=true
            if TrayWidth(row.OffensiveSpellTray)>0 then extraRow=true end
        end
    end
    for row,old in pairs(saved.rows) do
        if not current[row] then Restore(old,false);saved.rows[row]=nil end
    end
    local g=V.Geometry(root:GetWidth(),root:GetHeight(),math.max(#teams[1],#teams[2]),extraRow)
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
    if ns.SpectatorIntro then
        ns.SpectatorIntro.MaskRows(teams,saved.owner)
    end
end
function V.ApplyPreview(root,score,teams,saved) return pcall(Apply,root,score,teams,saved) end
local function ResetRows(saved,released)
    if ns.SpectatorIntro then ns.SpectatorIntro.RestoreRows(saved.owner) end
    for _,row in pairs(saved.rows) do Restore(row,not released) end
    saved.rows={}
end
function V.RestorePreview(saved)
    ResetRows(saved,false);Restore(saved.score,true);saved.score=nil
end
local state={rows={},owner="live"}
local bound,failed,status=nil,false,"idle"
local hookedRows=setmetatable({},{__mode="k"})
local SafeUpdate
local function Reset()
    if ns.SpectatorIntro then ns.SpectatorIntro.StopLive() end
    V.RestorePreview(state)
end
local function Fail(reason)
    failed=true;status=reason
    if not Combat() then pcall(Reset) end
    if ns.Diagnostics and ns.Diagnostics.Record then pcall(ns.Diagnostics.Record,"Spectator broadcast",reason) end
end
local function Update()
    if Combat() then return end
    if not V.IsEnabled() then
        Reset();status="disabled";return
    end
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
    for side=1,2 do
        for _,row in ipairs(teams[side]) do
            if not hookedRows[row] and type(row.InitSpells)=="function" then
                hooksecurefunc(row,"InitSpells",function()
                    if state.rows[row] and Active() and not Combat() then SafeUpdate() end
                end)
                hookedRows[row]=true
            end
        end
    end
    status="styled_unverified"
end
SafeUpdate=function()
    if not pcall(Update) then Fail("presentation_error") end
end
local function Bind()
    if bound or not Active() or not V.IsEnabled() then return end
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
function V.RefreshScale()
    if not V.IsEnabled() then
        if ns.SpectatorPreview and ns.SpectatorPreview.IsActive() then ns.SpectatorPreview.Stop() end
        if not Combat() then SafeUpdate() end
        return
    end
    if Combat() then return end
    if ns.SpectatorPreview and ns.SpectatorPreview.IsActive() then
        ns.SpectatorPreview.RefreshScale()
    elseif Active() then
        Refresh()
    end
end
function V.GetStatus() return status end
function V.GetDiagnosticResources()
    local rows=0;for _ in pairs(state.rows) do rows=rows+1 end
    return {activeRows=rows,activeScore=state.score~=nil}
end
-- Forever exposes only the independent rehearsal renderer, never native hooks.
if not retail then return end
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
