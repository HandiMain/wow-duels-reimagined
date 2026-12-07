local _,ns=...
-- The regular Duel Widget owns the layout and cadence. This child never
-- registers events, starts a timer, changes challenge eligibility or saves data.
local U={};ns.OpponentRangeUI=U
local panel,guid,simulated,lastKey
local elapsed,previewAge=0,0
local INTERVAL=.125
-- TEMPORARY GR01 visual test; remove the sample sequence after acceptance.
local samples={{15,20},{nil,30},{35,nil},{}}
local function text(parent,value,size,color,x,y,w,h,align)
    local f=ns.Style.Text(parent,value,size,color)
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,h)
    f:SetJustifyH(align);f:SetWordWrap(false)
    ns.Style.ConstrainText(f,w,h,8)
    return f
end
local function texture(parent,r,g,b,a,layer,sub)
    local t=parent:CreateTexture(nil,layer or "ARTWORK",nil,sub or 0)
    t:SetColorTexture(r,g,b,a);return t
end
local function place(t,parent,x,y,w,h)
    t:ClearAllPoints();t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);t:SetSize(w,h)
end
local function hideEvidence()
    panel.band:Hide();panel.shine:Hide();panel.leftCap:Hide();panel.rightCap:Hide()
end
function U.Hide()
    guid,simulated,lastKey=nil,nil,nil
    elapsed,previewAge=0,0
    if panel then panel:Hide();hideEvidence() end
end
local function visible()
    return panel and panel:IsVisible() and ns.Settings.Get("duelHUDRange")==true
end
function U.Refresh()
    if not visible() then return end
    local lo,hi
    if simulated then
        local sample=samples[math.floor(previewAge/2.5)%#samples+1]
        lo,hi=sample[1],sample[2]
    elseif guid then lo,hi=ns.OpponentRange.Sample(guid,"target") end
    local unit=ns.Settings.Get("boundaryDistanceUnit")
    local label=ns.OpponentRange.Label(lo,hi,unit)
    local key=label..":"..tostring(lo)..":"..tostring(hi)..":"..tostring(simulated)
    if key==lastKey then return end
    lastKey=key
    panel.heading:SetText(simulated and "DISTANCE · PREVIEW" or "Opponent Distance")
    panel.value:SetText(label)
    local known=lo~=nil or hi~=nil
    panel.value:SetTextColor(unpack(known and {1,.86,.61,1} or ns.Style.color.muted))
    if not known then hideEvidence();return end
    local cap=ns.OpponentRange.MaxRange
    local width=panel.track:GetWidth()
    local start=math.min(width-1,(lo or 0)/cap*width)
    local finish=math.min(width,(hi or cap)/cap*width)
    local span=math.max(1,finish-start)
    -- Lit region is a possible interval, never a progress-to-target bar.
    -- Only an actually measured bound receives a bright end cap.
    panel.band:ClearAllPoints()
    panel.band:SetPoint("LEFT",panel.track,"LEFT",start,0)
    panel.band:SetSize(span,5)
    panel.band:SetAlpha(lo and hi and 1 or .57);panel.band:Show()
    panel.shine:ClearAllPoints()
    panel.shine:SetPoint("TOPLEFT",panel.band,"TOPLEFT",0,0)
    panel.shine:SetSize(span,1)
    panel.shine:SetAlpha(lo and hi and .9 or .45);panel.shine:Show()
    panel.leftCap:ClearAllPoints();panel.leftCap:SetPoint("CENTER",panel.track,"LEFT",start,0)
    panel.rightCap:ClearAllPoints();panel.rightCap:SetPoint("CENTER",panel.track,"LEFT",finish,0)
    panel.leftCap:SetShown(lo~=nil);panel.rightCap:SetShown(hi~=nil)
end
-- Called by the existing HUD OnUpdate. Keep the range and timer/challenge
-- cadences separate, with no catch-up burst after a slow frame.
function U.Tick(dt)
    if not visible() then elapsed=0;return end
    elapsed=elapsed+dt
    if simulated then previewAge=previewAge+dt end
    if elapsed<INTERVAL then return end
    elapsed=0
    U.Refresh()
end
function U.Layout(parent,width,base,expected,isPreview)
    if ns.Settings.Get("duelHUDRange")~=true or not (expected or isPreview) then U.Hide();return base end
    if not panel then
        panel=CreateFrame("Frame",nil,parent)
        panel:SetSize(width-36,36);panel:EnableMouse(false)
        local c=ns.Style.color
        local rim=texture(panel,.45,.30,.15,.78,"BACKGROUND",0)
        rim:SetAllPoints(panel)
        local face=texture(panel,.095,.073,.049,1,"BACKGROUND",1)
        place(face,panel,1,1,width-38,34)
        local top=texture(panel,.68,.45,.22,.46,"BACKGROUND",2)
        place(top,panel,3,1,width-42,1)
        local shade=texture(panel,.035,.025,.018,.8,"BACKGROUND",2)
        place(shade,panel,2,32,width-40,3)
        panel.heading=text(panel,"Opponent Distance",11,c.muted,9,3,124,16,"LEFT")
        panel.value=text(panel,"Range unavailable",13,c.pale,136,2,width-181,18,"RIGHT")
        local groove=texture(panel,.037,.029,.021,1,"ARTWORK",0)
        place(groove,panel,8,22,width-52,9)
        panel.track=texture(panel,.23,.17,.10,1,"ARTWORK",1)
        place(panel.track,panel,9,24,width-54,5)
        panel.band=texture(panel,.78,.51,.22,1,"ARTWORK",2)
        panel.shine=texture(panel,1,.83,.49,1,"ARTWORK",3)
        panel.leftCap=texture(panel,1,.83,.49,1,"ARTWORK",4)
        panel.rightCap=texture(panel,1,.83,.49,1,"ARTWORK",4)
        panel.leftCap:SetSize(2,9);panel.rightCap:SetSize(2,9)
        hideEvidence()
    end
    if guid~=expected or simulated~=isPreview then
        lastKey=nil;elapsed,previewAge=0,0
        -- Never briefly show the previous opponent while layout is animating.
        panel.heading:SetText(isPreview and "DISTANCE · PREVIEW" or "Opponent Distance")
        panel.value:SetText("Range unavailable")
        panel.value:SetTextColor(unpack(ns.Style.color.muted))
        hideEvidence()
    end
    guid,simulated=expected,isPreview
    panel:ClearAllPoints();panel:SetPoint("TOPLEFT",parent,"TOPLEFT",18,-(base-12));panel:Show()
    U.Refresh()
    return base+42
end
