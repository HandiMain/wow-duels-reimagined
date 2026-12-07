local _,ns=...
-- The regular Duel Widget owns the layout and cadence. This child never
-- registers events, starts a timer, changes challenge eligibility or saves data.
local U={};ns.OpponentRangeUI=U
local panel,guid,simulated,lastKey
local function text(parent,value,size,color,x,y,w,h,align)
    local f=ns.Style.Text(parent,value,size,color)
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
    f:SetJustifyH(align);f:SetWordWrap(false)
    ns.Style.ConstrainText(f,w,h,8)
    return f
end
local function texture(parent,r,g,b,a)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetColorTexture(r,g,b,a);return t
end
function U.Hide()
    guid,simulated,lastKey=nil,nil,nil
    if panel then panel:Hide();panel.band:Hide() end
end
function U.Refresh()
    if not panel or not panel:IsVisible() or ns.Settings.Get("duelHUDRange")~=true then return end
    local lo,hi
    if simulated then lo,hi=15,20
    elseif guid then lo,hi=ns.OpponentRange.Sample(guid,"target") end
    local unit=ns.Settings.Get("boundaryDistanceUnit")
    local label=ns.OpponentRange.Label(lo,hi,unit)
    local key=label..":"..tostring(lo)..":"..tostring(hi)..":"..tostring(simulated)
    if key==lastKey then return end
    lastKey=key
    panel.heading:SetText(simulated and "OPPONENT RANGE · PREVIEW" or "OPPONENT DISTANCE")
    panel.value:SetText(label)
    local known=lo~=nil or hi~=nil
    panel.value:SetTextColor(unpack(known and {1,.84,.53,1} or ns.Style.color.muted))
    if not known then panel.band:Hide();return end
    local cap=ns.OpponentRange.MaxRange
    local width=panel.track:GetWidth()
    local start=(lo or 0)/cap*width
    local finish=(hi or cap)/cap*width
    panel.band:ClearAllPoints()
    panel.band:SetPoint("LEFT",panel.track,"LEFT",math.min(width-1,start),0)
    panel.band:SetSize(math.max(1,finish-start),6)
    panel.band:SetAlpha(lo and hi and 1 or .55);panel.band:Show()
end
function U.Layout(parent,width,base,expected,isPreview)
    if ns.Settings.Get("duelHUDRange")~=true or not (expected or isPreview) then U.Hide();return base end
    if not panel then
        panel=CreateFrame("Frame",nil,parent)
        panel:SetSize(width,38);panel:EnableMouse(false)
        local c=ns.Style.color
        local line=texture(panel,.48,.32,.16,.85)
        line:SetPoint("TOPLEFT",panel,"TOPLEFT",18,0);line:SetSize(width-36,1)
        panel.heading=text(panel,"OPPONENT DISTANCE",10,c.muted,18,4,150,15,"LEFT")
        panel.value=text(panel,"Unavailable",12,c.pale,165,3,width-183,17,"RIGHT")
        panel.track=texture(panel,.19,.15,.10,1)
        panel.track:SetPoint("TOPLEFT",panel,"TOPLEFT",18,-23);panel.track:SetSize(width-36,6)
        panel.band=texture(panel,.82,.62,.31,1);panel.band:Hide()
    end
    if guid~=expected or simulated~=isPreview then lastKey=nil end
    guid,simulated=expected,isPreview
    panel:ClearAllPoints();panel:SetPoint("TOPLEFT",parent,"TOPLEFT",0,-(base-14));panel:Show()
    U.Refresh()
    return base+38
end
