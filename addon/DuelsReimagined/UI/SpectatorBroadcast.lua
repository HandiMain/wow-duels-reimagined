local _,ns=...
-- Retail broadcast: native Commentator owns every live player, bar, spell,
-- score, camera and match transition. This module owns only presentation.
if not ns.Client.IsRetail() then return end
local V={};ns.SpectatorBroadcast=V
local S,Style=ns.RuntimeSafety,ns.Style
local C=Style.color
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
    local score=math.min(1.20,w*.49/590,h*.19/155)
    local top=math.max(h*.145,score*146+12)
    local scale=math.min(1,w*.19/400,(h*.84-top)/(n*188))
    if scale<.22 or score<.22 then return end
    return {score=score,scale=scale,top=top,pitch=188*scale,margin=math.max(10,w*.014),scoreTop=12+38*score}
end
-- Same decoration and geometry factories for live frames and solo preview.
local scoreSkins=setmetatable({},{__mode="k"})
local rowSkins=setmetatable({},{__mode="k"})
local function Plate(parent,anchor,dx,dy,below)
    local f=CreateFrame("Frame",nil,parent)
    f:EnableMouse(false);f:SetFrameLevel(math.max(0,parent:GetFrameLevel()-1))
    f:SetPoint("TOPLEFT",anchor,"TOPLEFT",-dx,dy)
    f:SetPoint("BOTTOMRIGHT",anchor,"BOTTOMRIGHT",dx,-below)
    Style.Plate(f,"dark",{corner=14,layer="BACKGROUND",sublevel=0})
    f:Hide()
    return f
end
local function ScoreSkin(score)
    local skin=scoreSkins[score]
    if skin then return skin end
    local plate=Plate(score,score.Bar,42,4,4)
    local brand=CreateFrame("Frame",nil,score)
    brand:EnableMouse(false);brand:SetSize(76,24)
    brand:SetPoint("BOTTOM",score.Bar,"TOP",0,15)
    brand:SetFrameLevel(score:GetFrameLevel()+1)
    Style.Plate(brand,"dark",{corner=11,layer="BACKGROUND",sublevel=0})
    local label=Style.Text(brand,"DR",16,C.pale,true,"display")
    label:SetPoint("CENTER");label:SetJustifyH("CENTER")
    Style.ConstrainText(label,66,22,10,false)
    brand:Hide()
    skin={plate=plate,brand=brand};scoreSkins[score]=skin
    return skin
end
local function RowSkin(row)
    local skin=rowSkins[row]
    if skin then return skin end
    skin={plate=Plate(row.Bars,row.Bars.Overlay,5,16,6)}
    rowSkins[row]=skin
    return skin
end
local function Save(frame)
    local n,scale=Number(frame:GetNumPoints()),Number(frame:GetScale())
    assert(n and n>=0 and n<=8 and scale and scale>0)
    local points={}
    for i=1,n do
        local p,r,rp,x,y=frame:GetPoint(i)
        assert(S.Accessible(p) and S.Accessible(r) and S.Accessible(rp) and S.Accessible(x) and S.Accessible(y))
        x,y=x or 0,y or 0
        assert(Number(x) and Number(y))
        points[i]={p,r,rp,x,y}
    end
    return {frame=frame,scale=scale,points=points,colors={}}
end
local function Tint(saved,tex,r,g,b)
    if not tex or type(tex.GetVertexColor)~="function" then return end
    if not saved.colors[tex] then
        local x,y,z,a=tex:GetVertexColor()
        assert(Number(x) and Number(y) and Number(z) and Number(a))
        saved.colors[tex]={x,y,z,a}
    end
    tex:SetVertexColor(r,g,b,saved.colors[tex][4])
end
local function Restore(saved,anchors)
    if not saved then return end
    local f=saved.frame
    if saved.skin then
        saved.skin.plate:Hide()
        if saved.skin.brand then saved.skin.brand:Hide() end
    end
    if saved.alpha~=nil then pcall(f.Bar.SetAlpha,f.Bar,saved.alpha) end
    for tex,c in pairs(saved.colors) do pcall(tex.SetVertexColor,tex,unpack(c)) end
    pcall(f.SetScale,f,saved.scale)
    if anchors then
        pcall(function()
            f:ClearAllPoints()
            for _,p in ipairs(saved.points) do f:SetPoint(p[1],p[2],p[3],p[4],p[5]) end
        end)
    end
end
local function PaintScore(score,saved)
    saved.skin=ScoreSkin(score)
    if saved.alpha==nil then saved.alpha=Number(score.Bar:GetAlpha());assert(saved.alpha~=nil) end
    score.Bar:SetAlpha(0)
    saved.skin.plate:Show();saved.skin.brand:Show()
    for _,box in ipairs({score.ScoreLeft,score.ScoreRight,score.Clock}) do
        for _,region in ipairs({box:GetRegions()}) do
            if region:GetObjectType()=="Texture" then Tint(saved,region,1,.85,.66) end
        end
    end
end
local function PaintRow(row,saved)
    saved.skin=RowSkin(row);saved.skin.plate:Show()
    Tint(saved,row.Bars.Overlay,1,.87,.70)
    Tint(saved,row.Circle.TrimOverlay,1,.87,.70)
end
local function Place(frame,root,point,scale,x,y)
    frame:SetScale(scale);frame:ClearAllPoints()
    frame:SetPoint(point,root,point,x/scale,y/scale)
end
local function Apply(root,score,teams,saved)
    local g=V.Geometry(root:GetWidth(),root:GetHeight(),math.max(#teams[1],#teams[2]))
    assert(g and score.Bar and score.ScoreLeft and score.ScoreRight and score.Clock)
    saved.score=saved.score or Save(score)
    for side=1,2 do
        for _,row in ipairs(teams[side]) do
            assert(row.Bars and row.Bars.Overlay and row.Circle and row.Name)
            saved.rows[row]=saved.rows[row] or Save(row)
        end
    end
    PaintScore(score,saved.score)
    Place(score,root,"TOP",g.score,0,-g.scoreTop)
    for side=1,2 do
        for i,row in ipairs(teams[side]) do
            PaintRow(row,saved.rows[row])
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
