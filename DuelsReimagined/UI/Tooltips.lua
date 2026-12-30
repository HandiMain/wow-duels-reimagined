local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end

-- Shared, addon-only UI help. Do not hook or reskin Blizzard GameTooltip.
-- One frame, one motion owner, one set of theme-aware fonts/colors.
local Style, Motion = ns.Style, ns.Motion
local C = Style.color
local Tooltips = {}
ns.Tooltips = Tooltips

-- Explanations describe the real action or its current availability.
-- The caller supplies already-known state; hovering never requests peer
-- data, reads combat logs, evaluates rating or writes preferences.
local Context={}
Tooltips.Context=Context
local sectionHelp={
    hall="Your dueling journey, rank and progress.",
    profile="Player Statistics",
    leaderboard="Browse competitive standings based on confirmed ranked results.",
    matchhistory="Find individual duels, grouped encounters, sessions and completed Showdowns.",
    review="Inspect your own recorded abilities, combat moments and saved recordings.",
    achievements="Track accomplishments and discover cosmetic rewards you can earn.",
    tournaments="Browse, host or join eligible duel tournaments and follow their brackets.",
    wargames="Arrange private arena matches or spectate two teams on Retail.",
    addonstatus="Check which party or raid members are recognized by the addon.",
    community="Meet contributors and players helping shape Duels Reimagined.",
    patchnotes="See what has changed in recent addon updates.",
    options="Adjust the interface, Duel Widget, preparation and integrations.",
    studio="Customize and preview duel visuals, colors and sounds.",
}
function Context.Section(key,title)
    return {title=L(title),detail=sectionHelp[key] and L(sectionHelp[key])}
end
local rankReasons={
    ["Select a player"]="Select another player to check ranked availability.",
    ["Select another player"]="Select another player to check ranked availability.",
    ["Checking opponent"]="Waiting for the other player's addon to respond.",
    ["Addon not confirmed"]="The opponent's addon has not been confirmed. No reply does not mean they do not have it.",
    ["Incompatible addon"]="The other player's addon is incompatible with this version.",
    ["Opponent prefers Unranked"]="Opponent prefers Unranked",
    ["Ranked unlocks at Duel Level 3"]="Ranked unlocks at Duel Level 3",
    ["Duel Level unavailable"]="Duel Level unavailable",
    ["Opponent needs Duel Level 3"]="Opponent needs Duel Level 3",
    ["Opponent progression unavailable"]="Opponent progression unavailable",
    ["Ranked compatibility not confirmed"]="Matching ranked rules have not been confirmed.",
    ["Ranked exchange unavailable"]="Ranked communication is unavailable.",
    ["Communication unavailable"]="Ranked communication is unavailable right now.",
    ["Competitive season unavailable"]="There is no available competitive season.",
    ["Competitive storage unavailable"]="Local competitive history is unavailable.",
    ["Competitive storage full"]="Local competitive history has reached its limit.",
    ["Ranked history belongs to another calendar"]="Your saved ranked history belongs to a different competitive calendar.",
    ["Previous result pending"]="Wait for the previous ranked result to finish processing.",
    ["Tournament session active"]="Finish your tournament session before starting a ranked duel.",
    ["Showdown active"]="Finish your Showdown before starting a ranked duel.",
    ["Visual preview only"]="Actions are unavailable in this visual preview.",
}
function Context.Ranked(available,reason)
    local detail="Ranked duels can affect your rating. Both players must agree and the result must be confirmed."
    local status=available and "Ranked availability confirmed." or rankReasons[reason] or "Ranked availability has not been confirmed."
    return {title=L("Ranked duels"),detail=L(detail).."\n\n"..L(status),outsideWindow=true}
end
function Context.Unranked()
    return {title=L("Unranked duels"),detail=L("Duel without affecting your rating. Eligible completed duels still count toward personal history and achievements."),outsideWindow=true}
end
function Context.Bookmark(favorite)
    if favorite then
        return {title=L("Remove bookmark"),detail=L("Remove this duel from your bookmarks. Saved notes still protect the recording; otherwise it only remains while retained in Recent Duels.")}
    end
    return {title=L("Save duel"),detail=L("Bookmark this recording so it stays in Saved Duels after rotating out of your latest five recent recordings.")}
end
local reviewHelp={
    Replay="Watch your spells in order. Dual Review adds your opponent's spells if they share.",
    Timeline="Follow observed abilities and combat moments in chronological order. Select a moment to inspect it.",
    ["Duel Breakdown"]="Explore observed ability usage and important moments. Missing evidence is not treated as a mistake.",
    Comparison="Compare two recordings from the same game client. Different duel lengths and evidence coverage affect the comparison.",
    ["Dual Review"]="Inspect the latest matching opponent-shared recording when available. Your own review remains usable without it.",
    Loadout="Inspect the equipment and talents recorded at duel start, where available.",
    ["Recent Duels"]="Browse the latest five completed recordings. Bookmark or add a note to preserve a recording.",
    ["Saved Duels"]="Browse recordings protected by a bookmark or saved note.",
    ["Delete saved"]="Remove the selected saved entry and its protection, after confirming. A recent copy can still remain until it rotates out.",
}
function Context.Review(key)
    return {title=L(key),detail=reviewHelp[key] and L(reviewHelp[key])}
end
function Context.History(key,available)
    if key=="profile" then
        return {title=L("View Opponent Profile"),detail=L(available and "Inspect the opponent's available Duelist Profile." or "No accessible profile is available for this opponent right now.")}
    elseif key=="rival" then
        return {title=L("View Rivalry"),detail=L(available and "Open your recorded head-to-head results against this opponent." or "No usable head-to-head history is available for this opponent.")}
    elseif key=="review" then
        return {title=L("Open Combat Review"),detail=L("Open the recording linked to this exact duel, not just your most recent review.")}
    end
end

local WIDTH, PAD, GAP = 292, 16, 8
local activeOwner

local tip = CreateFrame("Frame", nil, UIParent)
tip:SetFrameStrata("TOOLTIP")
tip:SetFrameLevel(160)
tip:SetClampedToScreen(true)
tip:EnableMouse(false)
tip:SetSize(WIDTH, 48)
-- Keep the dark face, but give the perimeter to the same transparent
-- copper nine-slice used by Chrome.Shell. Smaller fixed corners preserve
-- the metal detail without stretching it across variable tooltip heights.
Style.Skin(tip,C.nav,{corner=8,edge=C.goldDim,
    shine=0,shade=0,rim=0})
Style.Plate(tip,"shellCopper",{corner=18,center=false,layer="BORDER",sublevel=4})
-- Keep the gradient inside the rim and retain the opaque face fallback.
local gradient=tip:CreateTexture(nil,"BACKGROUND",nil,2)
gradient:SetPoint("TOPLEFT",tip,"TOPLEFT",4,-4)
gradient:SetPoint("BOTTOMRIGHT",tip,"BOTTOMRIGHT",-4,4)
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
    local showBadge=type(badge)=="number" and badge>=0 and badge<=6 and badge==math.floor(badge) and Style.PaintRankArt~=nil
    local showProgress=type(fraction)=="number" and fraction>=0 and fraction<=1
    rankBadge:SetShown(showBadge);progressTrack:SetShown(showProgress);progressFill:SetShown(showProgress and fraction>0)
    if showBadge then
        Style.PaintRankArt(rankBadge,badge,true,36)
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
function Tooltips.Bind(region, info, whileDisabled)
    if not region or not region.HookScript then return end
    -- Native hover support when available; never enable a disabled action.
    if whileDisabled and type(region.SetMotionScriptsWhileDisabled)=="function" then
        pcall(region.SetMotionScriptsWhileDisabled,region,true)
    end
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

-- Native review spell tooltips: no global hooks, no styling of Blizzard's
-- tooltip, and no effect claims based on the displayed current description.
local reviewOwner,reviewID,reviewWatch
local function ReviewOwns(owner)
    local t=GameTooltip
    if not t or not owner or type(t.IsOwned)~="function" then return false end
    local ok,v=pcall(t.IsOwned,t,owner)
    return ok and v==true
end
function Tooltips.ClearReviewSpell(owner)
    if owner and reviewOwner~=owner then return end
    if reviewOwner and ReviewOwns(reviewOwner) then pcall(GameTooltip.Hide,GameTooltip) end
    reviewOwner,reviewID=nil,nil
    if reviewWatch then reviewWatch:UnregisterAllEvents() end
end
local function ReviewCurrent(client)
    return ns.Client and ((client=="retail" and ns.Client.IsRetail and ns.Client.IsRetail()) or (client=="forever" and ns.Client.IsForever and ns.Client.IsForever()))
end
local function ReviewSpell(owner)
    local row,client,detail=owner._drReviewSpell(owner)
    if not row or not row.id then return end
    if not Tooltips.Enabled() then return end
    Tooltips.ClearReviewSpell()
    Tooltips.Hide(nil,true)
    local fallback={title=row.name or tostring(row.id),detail=detail or L("Current spell information unavailable.")}
    if not ns.ReviewSpellInfo or not ReviewCurrent(client) or not GameTooltip or not owner:IsVisible()
        or not ns.RuntimeSafety then Tooltips.Show(owner,fallback);return end
    local safe,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    if not safe or combat~=false then Tooltips.Show(owner,fallback);return end
    local id=ns.RuntimeSafety.Plain(row.id,nil,"number")
    if not id or id~=id or id<1 or id>2147483647 or id%1~=0 then return end
    local _,state=ns.ReviewSpellInfo.Describe(id,true)
    local t=GameTooltip
    local ok=pcall(function()
        t:SetOwner(owner,"ANCHOR_RIGHT")
        if type(t.SetSpellByID)=="function" then t:SetSpellByID(id)
        elseif type(t.SetHyperlink)=="function" then t:SetHyperlink("spell:"..id)
        else error("unavailable") end
        if type(t.NumLines)=="function" then
            local lines=ns.RuntimeSafety.Plain(t:NumLines(),nil,"number")
            if lines==0 then
                t:SetText(row.name or tostring(id))
                t:AddLine(L(state=="pending" and "Loading spell information…" or "Current spell information unavailable."),.8,.8,.8,true)
            end
        end
        t:AddLine(L("Current spell information; historical effects may differ."),.85,.75,.53,true)
        if detail then t:AddLine(detail,.8,.8,.8,true) end
        t:Show()
    end)
    if not ok or not ReviewOwns(owner) then
        if ReviewOwns(owner) then pcall(t.Hide,t) end
        Tooltips.Show(owner,fallback);return
    end
    reviewOwner,reviewID=owner,id
    do
        if not reviewWatch then
            reviewWatch=CreateFrame("Frame")
            reviewWatch:SetScript("OnEvent",function(_,event,loaded)
                local safeID=ns.RuntimeSafety.Plain(loaded,nil,"number")
                if event=="PLAYER_REGEN_DISABLED" then Tooltips.ClearReviewSpell();return end
                if safeID~=reviewID then return end
                local o=reviewOwner
                ns.ReviewSpellInfo.Arrived(safeID)
                if o and o:IsVisible() and ReviewOwns(o) and o._drReviewSpell then
                    local current=o._drReviewSpell(o)
                    if current and current.id==safeID then ReviewSpell(o);return end
                end
                Tooltips.ClearReviewSpell()
            end)
        end
        if state=="pending" then pcall(reviewWatch.RegisterEvent,reviewWatch,"SPELL_DATA_LOAD_RESULT")end
        pcall(reviewWatch.RegisterEvent,reviewWatch,"PLAYER_REGEN_DISABLED")
    end
end
function Tooltips.BindReviewSpell(region,source)
    if not region or not region.HookScript then return end
    region._drReviewSpell=source
    if region._drReviewSpellBound then return end
    region._drReviewSpellBound=true
    region:HookScript("OnEnter",ReviewSpell)
    local function Clear(self)Tooltips.ClearReviewSpell(self);Tooltips.Hide(self,true)end
    region:HookScript("OnLeave",Clear)
    region:HookScript("OnHide",Clear)
    region:HookScript("OnMouseDown",Clear)
end

-- Shared native equipment tooltip for historical loadouts and comparisons.
-- Prefer the saved hyperlink. Base item data is not the historical variant.
function Tooltips.ShowReviewItem(owner,item,current)
    local t=GameTooltip
    if not t or not owner or type(item)~="table" or item.empty or not ns.RuntimeSafety then return false end
    local safe,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    if not safe or combat~=false then return false end
    local link=ns.RuntimeSafety.Plain(item.link,nil,"string")
    local id=ns.RuntimeSafety.Plain(item.id,nil,"number")
    local validID=id and id>=1 and id<=2147483647 and id%1==0
    local function Try(fn,value)
        if type(fn)~="function" then return false end
        local ok=pcall(function()
            t:SetOwner(owner,"ANCHOR_RIGHT")
            fn(t,value)
        end)
        if not ok or not ReviewOwns(owner) then return false end
        if type(t.NumLines)=="function" then
            local good,n=pcall(t.NumLines,t)
            local count=good and ns.RuntimeSafety.Plain(n,nil,"number")
            if not count or count<=0 then return false end
        end
        return true
    end
    local exact=link and #link<=1024 and not link:find("[%c]") and
        (link:match("^|c%x%x%x%x%x%x%x%x|Hitem:[%d:%-]+|h%[[^|]+%]|h|r$") or link:match("^|Hitem:[%d:%-]+|h%[[^|]+%]|h$"))
    local full=exact and Try(t.SetHyperlink,link)
    if not full and not (validID and (Try(t.SetItemByID,id) or Try(t.SetHyperlink,"item:"..id))) then
        if ReviewOwns(owner) then pcall(t.Hide,t) end
        return false
    end
    t:AddLine(L(full and (current and "Current snapshot" or "Recorded at duel start") or "Base item shown; some recorded details are missing."),.85,.75,.53,true)
    t:Show()
    return ReviewOwns(owner)
end
