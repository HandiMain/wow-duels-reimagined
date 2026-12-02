local _, ns = ...

-- Shared, addon-only UI help. Do not hook or reskin Blizzard GameTooltip.
-- One frame, one motion owner, one set of theme-aware fonts/colors.
local Style, Motion = ns.Style, ns.Motion
local C = Style.color
local Tooltips = {}
ns.Tooltips = Tooltips

local WIDTH, PAD, GAP = 292, 14, 8
local activeOwner

local tip = CreateFrame("Frame", nil, UIParent)
tip:SetFrameStrata("TOOLTIP")
tip:SetFrameLevel(160)
tip:SetClampedToScreen(true)
tip:EnableMouse(false)
tip:SetSize(WIDTH, 48)
-- Reuse the house skin; an opaque dark face keeps text legible over
-- gameplay. The warm bevel is decoration, not a second tooltip owner.
Style.Skin(tip,C.nav,{corner=10,edge=C.goldDim,
    shine=0,shade=0,rim=1})
-- One static gradient beneath the text and bronze rim. Keep the opaque
-- house face underneath as the fallback on clients without this API.
local gradient=tip:CreateTexture(nil,"BACKGROUND",nil,2)
gradient:SetPoint("TOPLEFT",tip,"TOPLEFT",3,-3)
gradient:SetPoint("BOTTOMRIGHT",tip,"BOTTOMRIGHT",-3,3)
gradient:SetColorTexture(1,1,1,1)
gradient:Hide()
if type(gradient.SetGradient)=="function" and type(CreateColor)=="function" then
    local ok=pcall(function()
        gradient:SetGradient("VERTICAL",
            CreateColor(.055,.055,.062,1),
            CreateColor(.23,.155,.087,1))
    end)
    if ok then gradient:Show() end
end

local divider=Style.Fill(tip,C.goldDim,"ARTWORK")
divider:ClearAllPoints()
divider:SetHeight(1)
divider:SetAlpha(.85)
divider:Hide()

local heading = Style.Text(tip, "", 15, C.pale)
heading:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, -PAD)
heading:SetWidth(WIDTH - PAD * 2)
heading:SetJustifyH("LEFT")
heading:SetWordWrap(true)

local description = Style.Text(tip, "", 12, C.muted)
description:SetWidth(WIDTH - PAD * 2)
description:SetJustifyH("LEFT")
description:SetWordWrap(true)
if description.SetSpacing then description:SetSpacing(2) end
local rankBadge=tip:CreateTexture(nil,"ARTWORK",nil,2)
rankBadge:SetSize(36,36);rankBadge:Hide()
local progressTrack=tip:CreateTexture(nil,"ARTWORK",nil,1)
progressTrack:SetColorTexture(.13,.10,.07,1);progressTrack:Hide()
local progressFill=tip:CreateTexture(nil,"ARTWORK",nil,2)
progressFill:SetColorTexture(unpack(C.gold));progressFill:Hide()
tip:SetAlpha(0)
tip:Hide()

local function Readable(value)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,value)
        if not ok or secret then return false end
    end
    if type(canaccessvalue)=="function" then
        local ok,access=pcall(canaccessvalue,value)
        if not ok or not access then return false end
    end
    return true
end
local function Number(object,method)
    if not object or type(object[method])~="function" then return nil end
    local ok,v=pcall(object[method],object)
    if ok and Readable(v) and type(v)=="number" and v==v and math.abs(v)<math.huge then return v end
end
local function Reduced()
    return ns.Settings and ns.Settings.Get("reduceMotion")==true
end
local function Value(value, owner)
    if not Readable(value) then return end
    if type(value) ~= "function" then return value end
    local ok, result = pcall(value, owner)
    if ok and Readable(result) then return result end
end

local function Content(owner, source)
    local data = Value(source, owner)
    if type(data) == "string" then return data end
    if type(data) ~= "table" then return end
    local title = Value(data.title, owner)
    local body = Value(data.detail, owner)
    local disabled = Value(data.disabled, owner)
    if type(disabled) == "string" and disabled ~= "" and
        (data.unavailable or (owner.IsEnabled and not owner:IsEnabled())) then
        body = disabled
    end
    if type(title) ~= "string" or title == "" then return end
    if type(body) ~= "string" or body == "" then body = nil end
    return title, body, Value(data.anchor,owner)
end

-- Compare both owner and screen bounds in UIParent coordinates, including
-- independently scaled launchers and the user-adjustable menu scale.
local function Place(owner,anchor,ownerScale,parentScale)
    local ratio=ownerScale/parentScale
    local scale=(Number(tip,"GetEffectiveScale") or parentScale)/parentScale
    local left,right=Number(owner,"GetLeft"),Number(owner,"GetRight")
    local top,bottom=Number(owner,"GetTop"),Number(owner,"GetBottom")
    local sl,sr=Number(UIParent,"GetLeft") or 0,Number(UIParent,"GetRight") or Number(UIParent,"GetWidth")
    local st,sb=Number(UIParent,"GetTop") or Number(UIParent,"GetHeight"),Number(UIParent,"GetBottom") or 0
    local w,h=((Number(tip,"GetWidth") or WIDTH)+GAP)*scale,((Number(tip,"GetHeight") or 48)+GAP)*scale
    local l=left and left*ratio-sl or nil
    local r=right and sr and sr-right*ratio or nil
    local up=top and st and st-top*ratio or nil
    local down=bottom and bottom*ratio-sb or nil
    if anchor=="LEFT" or anchor=="RIGHT" then
        local preferred=anchor=="LEFT" and l or r
        local other=anchor=="LEFT" and r or l
        if preferred==nil or preferred>=w then
            if anchor=="LEFT" then tip:SetPoint("RIGHT",owner,"LEFT",-GAP,0)
            else tip:SetPoint("LEFT",owner,"RIGHT",GAP,0) end
            return
        elseif other and other>=w then
            if anchor=="LEFT" then tip:SetPoint("LEFT",owner,"RIGHT",GAP,0)
            else tip:SetPoint("RIGHT",owner,"LEFT",-GAP,0) end
            return
        end
    end
    if up and up<h and (not down or down>=up) then
        tip:SetPoint("TOP",owner,"BOTTOM",0,-GAP)
    else
        tip:SetPoint("BOTTOM",owner,"TOP",0,GAP)
    end
end

function Tooltips.Enabled()
    -- A missing saved entry means enabled; no separate tooltip preference
    -- cache is allowed to drift from the central Settings owner.
    return not ns.Settings or ns.Settings.Get("showTooltips") ~= false
end

function Tooltips.Show(owner, source)
    if not Tooltips.Enabled() then
        Tooltips.Hide(nil, true)
        return
    end
    if not owner or not owner.IsShown or not owner:IsShown() or (owner.IsVisible and not owner:IsVisible()) then
        Tooltips.Hide(owner,true);return
    end
    -- Launcher controls live outside the addon window. Opt them in explicitly;
    -- all in-window controls retain their existing visibility guard.
    local data = Value(source, owner)
    if ns.Window and ns.Window.frame and not ns.Window.frame:IsShown()
        and not (type(data) == "table" and data.outsideWindow) then return end
    local title, body, anchor = Content(owner, data)
    if not title then Tooltips.Hide(owner,true);return end
    Motion.Stop(tip)
    activeOwner = owner
    heading:SetText(title)
    local badge=type(data)=="table" and Value(data.rankBadge,owner)
    local fraction=type(data)=="table" and Value(data.progress,owner)
    local showBadge=type(badge)=="number" and badge>=0 and badge<=7 and badge==math.floor(badge)
    local showProgress=type(fraction)=="number" and fraction>=0 and fraction<=1
    rankBadge:SetShown(showBadge);progressTrack:SetShown(showProgress);progressFill:SetShown(showProgress and fraction>0)
    if showBadge then
        rankBadge:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelCompetitiveAtlas.png")
        rankBadge:SetTexCoord(badge/8,(badge+1)/8,0,.5)
        rankBadge:ClearAllPoints();rankBadge:SetPoint("TOPLEFT",tip,"TOPLEFT",PAD,-PAD)
    end
    description:SetText(body or "")
    description:SetShown(body ~= nil)
    divider:SetShown(body ~= nil)

    -- Measure visible wrapped text, keeping title-only help compact.
    local parentScale=math.max(.01,Number(UIParent,"GetEffectiveScale") or 1)
    local ownerScale=math.max(.01,Number(owner,"GetEffectiveScale") or parentScale)
    local scale=math.max(.25,math.min(2,ownerScale/parentScale))
    tip:SetScale(scale)
    local screenWidth=Number(UIParent,"GetWidth")
    local width=screenWidth and math.max(100,math.min(WIDTH,screenWidth/scale-2*GAP)) or WIDTH
    heading:ClearAllPoints()
    local badgeInset=showBadge and 44 or 0
    heading:SetPoint("TOPLEFT",tip,"TOPLEFT",PAD+badgeInset,-PAD)
    heading:SetWidth(math.max(1,width-2*PAD-badgeInset))
    description:SetWidth(math.max(1,width-2*PAD))
    tip:SetAlpha(0)
    tip:Show()
    local hTitle=math.max(showBadge and 36 or 19,Number(heading,"GetStringHeight") or 19)
    local hDetail=body and math.max(15,Number(description,"GetStringHeight") or 15) or 0
    divider:ClearAllPoints()
    divider:SetPoint("TOPLEFT",tip,"TOPLEFT",PAD,-PAD-hTitle-7)
    divider:SetPoint("TOPRIGHT",tip,"TOPRIGHT",-PAD,-PAD-hTitle-7)
    description:ClearAllPoints()
    description:SetPoint("TOPLEFT",tip,"TOPLEFT",PAD,-PAD-hTitle-15)
    local contentH=hTitle+(body and 15+hDetail or 0)
    if showProgress then
        local barW=math.max(1,width-2*PAD)
        progressTrack:ClearAllPoints();progressTrack:SetPoint("TOPLEFT",tip,"TOPLEFT",PAD,-PAD-contentH-8)
        progressTrack:SetSize(barW,6)
        progressFill:ClearAllPoints();progressFill:SetPoint("TOPLEFT",progressTrack,"TOPLEFT",0,0)
        progressFill:SetSize(math.max(1,barW*fraction),6)
        contentH=contentH+14
    end
    tip:SetSize(width,PAD*2+contentH)
    tip:ClearAllPoints()
    Place(owner,anchor,ownerScale,parentScale)
    if Reduced() then tip:SetAlpha(1) else Motion.Fade(tip,1,.18) end
end

local function FadedOut(_, alpha)
    tip:SetAlpha(alpha)
    if alpha <= 0.001 and not activeOwner then tip:Hide() end
end

function Tooltips.Hide(owner, instant)
    if owner and activeOwner ~= owner then return end
    activeOwner = nil
    if not tip:IsShown() then return end
    if instant or Reduced() then
        Motion.Stop(tip, 0)
        tip:Hide()
    else
        Motion.Value(tip, tip:GetAlpha(), 0, Motion.Duration("quick"), FadedOut)
    end
end

-- Rebind updates descriptions without stacking duplicate hooks.
-- Shared widget factories call this, as should future manually-built buttons.
function Tooltips.Bind(region, info)
    if not region or not region.HookScript then return end
    region._duelsTooltipInfo = info
    if region._duelsTooltipBound then return end
    region._duelsTooltipBound = true
    region:HookScript("OnEnter", function(self)
        Tooltips.Show(self, self._duelsTooltipInfo)
    end)
    -- Immediate dismissal prevents stale help covering the next control.
    region:HookScript("OnLeave", function(self) Tooltips.Hide(self,true) end)
    region:HookScript("OnHide", function(self) Tooltips.Hide(self, true) end)
    region:HookScript("OnMouseDown", function(self) Tooltips.Hide(self, true) end)
end

