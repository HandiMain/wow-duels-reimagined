local _, ns = ...
-- Small UI-only feedback layer. All transitions use the existing Motion owner,
-- all persistent discovery acknowledgements go through Settings, and nothing
-- here updates gameplay, networking, character data or minimap positioning.
local Style, Motion, Settings = ns.Style, ns.Motion, ns.Settings
local C, Window = Style.color, ns.Window
local Feedback = {}
ns.Feedback = Feedback

local function Later(seconds, callback)
    if C_Timer and C_Timer.After then C_Timer.After(seconds, callback) end
end

-- Two nonintrusive pulses around the exact setting found by Search/Patch Notes.
-- One target at a time; stale animation cancels when a different item is opened.
local targetLines = setmetatable({}, { __mode = "k" })
local activeTarget
local function Lines(target)
    if targetLines[target] then return targetLines[target] end
    local result = {}
    for i = 1, 4 do
        local tex = Style.Fill(target, C.gold, "OVERLAY")
        tex:ClearAllPoints()
        tex:SetAlpha(0)
        if i == 1 then
            tex:SetPoint("TOPLEFT", target, "TOPLEFT", 0, 0)
            tex:SetPoint("TOPRIGHT", target, "TOPRIGHT", 0, 0)
            tex:SetHeight(2)
        elseif i == 2 then
            tex:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", 0, 0)
            tex:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, 0)
            tex:SetHeight(2)
        elseif i == 3 then
            tex:SetPoint("TOPLEFT", target, "TOPLEFT", 0, 0)
            tex:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", 0, 0)
            tex:SetWidth(2)
        else
            tex:SetPoint("TOPRIGHT", target, "TOPRIGHT", 0, 0)
            tex:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 0, 0)
            tex:SetWidth(2)
        end
        result[#result + 1] = tex
    end
    targetLines[target] = result
    target:HookScript("OnHide", function(self)
        Motion.Stop(self)
        for _, tex in ipairs(result) do tex:SetAlpha(0) end
    end)
    return result
end
local function ClearTarget(target)
    if not target then return end
    Motion.Stop(target)
    local lines = targetLines[target]
    if lines then for _, tex in ipairs(lines) do tex:SetAlpha(0) end end
end
function Feedback.PulseTarget(target)
    if not target or not target:IsShown() then return false end
    if activeTarget and activeTarget ~= target then ClearTarget(activeTarget) end
    activeTarget = target
    local lines = Lines(target)
    if Settings.Get("reduceMotion") then
        for _, tex in ipairs(lines) do tex:SetAlpha(0.70) end
        local marked = (target.duelsPulseToken or 0) + 1
        target.duelsPulseToken = marked
        Later(0.32, function()
            if target.duelsPulseToken == marked then ClearTarget(target) end
        end)
    else
        Motion.Value(target, 0, 1, 0.96, function(_, progress)
            local alpha = 0.88 * math.sin(progress * math.pi * 2)^2
            for _, tex in ipairs(lines) do tex:SetAlpha(alpha) end
            if progress >= 1 and activeTarget == target then activeTarget = nil end
        end)
    end
    return true
end

-- A single reusable, non-blocking toast inside the existing Duels window.
local toast = CreateFrame("Frame", nil, Window.frame)
toast:SetSize(218, 38)
toast:SetClampedToScreen(true)
toast:SetFrameLevel(Window.frame:GetFrameLevel() + 43)
toast:EnableMouse(false)
Style.Skin(toast, C.nav, { corner=9, edge=C.goldDim, shine=0.22, shade=0.24 })
local toastLabel = Style.Text(toast, "", 13, C.text)
toastLabel:SetPoint("CENTER")
toastLabel:SetWidth(202)
toastLabel:SetJustifyH("CENTER")
toast:Hide()
local toastToken = 0
function Feedback.Toast(message, button)
    -- The notification belongs by the actual action, never in page center.
    if type(message) ~= "string" or message == "" or
        not button or not button:IsVisible() or
        not Window.frame:IsShown() then return false end
    toastToken = toastToken + 1
    local token = toastToken
    toastLabel:SetText(message)
    toast:ClearAllPoints()
    toast:SetPoint("BOTTOMLEFT", button, "TOPLEFT", -2, 8)
    Motion.Stop(toast, 1)
    toast:Show()
    Later(1.8, function()
        if token ~= toastToken then return end
        Motion.Fade(toast, 0, 0.22)
        Later(0.25, function()
            if token == toastToken then toast:Hide() end
        end)
    end)
    return true
end

-- Action confirmation changes only the original real button's label.
local actionTokens = setmetatable({}, {__mode="k"})
function Feedback.ConfirmAction(button, message)
    if not button or not button.label or type(message) ~= "string" then return false end
    if button.duelsOriginalLabel == nil then
        button.duelsOriginalLabel = button.label:GetText()
    end
    local token = (actionTokens[button] or 0) + 1
    actionTokens[button] = token
    button.label:SetText(message)
    Later(1.45, function()
        if actionTokens[button] ~= token then return end
        button.label:SetText(button.duelsOriginalLabel)
        button.duelsOriginalLabel = nil
    end)
    return true
end

-- Feature NEW labels apply to real, newly-added controls only.
local badges = {}
function Feedback.NewBadge(parent, id, nearTitle)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(31, 15)
    if nearTitle and parent.name then
        badge:SetPoint("LEFT", parent.name, "LEFT", 112, 0)
    else
        badge:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 6, 7)
    end
    Style.Fill(badge, C.gold)
    local text = Style.Text(badge, "NEW", 10, C.buttonText)
    text:SetPoint("CENTER")
    text:SetJustifyH("CENTER")
    badges[id] = badge
    -- A NEW marker is an introduction, not a permanent attention demand.
    -- Acknowledge after a brief on-screen appearance or directly on hover.
    local function Seen()
        if Settings.HasSeenDiscovery(id) or not parent:IsVisible() or
            not Window.frame:IsVisible() then return end
        local owner = parent.optionsScroll
        if owner and owner:IsVisible() then
            local upper, lower = parent:GetTop(), parent:GetBottom()
            local top, bottom = owner:GetTop(), owner:GetBottom()
            if upper and lower and top and bottom and
                (lower > top or upper < bottom) then return end
        end
        Feedback.Acknowledge(id)
    end
    badge:HookScript("OnShow", function(self)
        self.duelsSeenToken = (self.duelsSeenToken or 0) + 1
        local token = self.duelsSeenToken
        Later(2.0, function()
            if self.duelsSeenToken == token and self:IsVisible() then
                Seen()
            end
        end)
    end)
    badge:HookScript("OnHide", function(self)
        self.duelsSeenToken = (self.duelsSeenToken or 0) + 1
    end)
    parent:HookScript("OnEnter", Seen)
    badge:SetShown(not Settings.HasSeenDiscovery(id))
    return badge
end
function Feedback.RefreshDiscovery()
    for id, badge in pairs(badges) do
        badge:SetShown(not Settings.HasSeenDiscovery(id))
    end
    if Feedback.RefreshContextHint then Feedback.RefreshContextHint() end
end
function Feedback.Acknowledge(id)
    Settings.MarkDiscoverySeen(id)
end

-- A faithful miniature of the EXISTING DR widget (not a fake gameplay UI).
local preview = CreateFrame("Frame", nil, Window.frame)
preview:SetSize(208, 114)
preview:SetFrameLevel(Window.frame:GetFrameLevel() + 40)
preview:EnableMouse(false)
Style.Skin(preview, C.nav, { corner=9, edge=C.goldDim, shine=0.21, shade=0.18 })
local title = Style.Text(preview, "WIDGET PREVIEW", 12, C.gold)
title:SetPoint("TOPLEFT", preview, "TOPLEFT", 13, -10)
local badgeIcon = preview:CreateTexture(nil, "ARTWORK")
badgeIcon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
badgeIcon:SetPoint("LEFT", preview, "LEFT", 19, -6)
local previewInfo = Style.Text(preview, "", 12, C.text)
previewInfo:SetPoint("LEFT", preview, "LEFT", 102, -6)
previewInfo:SetWidth(92)
previewInfo:SetJustifyH("LEFT")
preview:Hide()
function Feedback.HidePreview() preview:Hide() end
local function PaintWidgetPreview()
    -- Read only the current SavedVariables values, never change a setting.
    local size = math.min(67, Settings.Get("widgetSize"))
    badgeIcon:SetSize(size, size)
    badgeIcon:SetAlpha(math.max(0.10, 1 - Settings.Get("widgetTransparency")))
    previewInfo:SetText(math.floor(Settings.Get("widgetSize") + 0.5) ..
        " px\n" .. math.floor(Settings.Get("widgetTransparency") * 100 + 0.5) ..
        "% fade")
end
function Feedback.RefreshWidgetPreview()
    if preview:IsShown() then PaintWidgetPreview() end
end
function Feedback.ShowWidgetPreview(row)
    if not Window.frame:IsShown() or not row or not row:IsShown() or
        not row.available then return end
    local mode = Settings.Get("iconMode")
    if mode ~= "widget" and mode ~= "both" then return end
    preview:ClearAllPoints()
    preview:SetPoint("BOTTOMRIGHT", Window.content, "BOTTOMRIGHT", -20, 18)
    PaintWidgetPreview()
    preview:Show()
    Feedback.Acknowledge("widget-preview-v1")
end
function Feedback.BindWidgetPreview(row)
    if not row then return end
    row:HookScript("OnEnter", function() Feedback.ShowWidgetPreview(row) end)
    row:HookScript("OnLeave", Feedback.HidePreview)
    row:HookScript("OnHide", Feedback.HidePreview)
    if row.slider then
        row.slider:HookScript("OnEnter", function() Feedback.ShowWidgetPreview(row) end)
        row.slider:HookScript("OnLeave", Feedback.HidePreview)
    end
end
Window.frame:HookScript("OnHide", function()
    toastToken = toastToken + 1
    Motion.Stop(toast, 1)
    toast:Hide()
    Feedback.HidePreview()
    ClearTarget(activeTarget)
    activeTarget = nil
end)

-- Contextual discovery is a read-only projection of real character evidence.
-- Opening the main window is the only offer point; Settings owns acknowledgements.
local contextual = {
    review = {id="combat-review-first-v1", anchor="review", title="Review your duels",
        body="See your abilities, defensive cooldowns and important combat moments after a recorded duel."},
    favorite = {id="review-favorite-v1", anchor="review", title="Keep a duel worth revisiting",
        body="Bookmark a combat review to keep it beyond your latest five recordings."},
    career = {id="career-first-v1", anchor="hall", title="Your duelist journey begins",
        body="Open Hall, then My Profile > Career to revisit your earned milestones."},
    showcase = {id="achievement-showcase-v1", anchor="achievements", title="Show your achievements",
        body="Pin up to three earned achievements to display on your Duelist Profile."},
    collection = {id="profile-collection-v1", anchor="hall", title="Make your profile your own",
        body="Open Hall, then My Profile > Collections to equip your unlocked rewards."},
    comparison = {id="review-comparison-v1", anchor="review", title="Compare your duels",
        body="Open Combat Review > Comparison to compare your recorded ability usage across two duels."},
    sessions = {id="history-sessions-v1", anchor="matchhistory", title="Review your whole session",
        body="Open Match History > Sessions to see duels grouped by time, with wins, losses and opponents."},
    rivals = {id="profile-rivalries-v1", anchor="hall", title="Get to know your rivals",
        body="Open Hall > My Profile > Statistics, then Rivalries, to see your head-to-head record."},
    challenges = {id="profile-challenges-v1", anchor="hall", title="Make your duels count",
        body="Open Hall > My Profile > Challenges to track daily and weekly objectives and cosmetic rewards."},
    showdowns = {id="history-showdowns-v1", anchor="matchhistory", title="Revisit your Showdowns",
        body="Open Match History > Showdowns to review the rounds and results of completed Best of 3 or Best of 5 series."},
}
local anchors, hint, hintTitle, hintBody, hintEvents = {}
local activeHint, offered
local offerToken=0
-- TEMPORARY S15 VISUAL TEST: session-only queue; remove after owner approval.
local previewOrder={"review","favorite","career","showcase","collection","comparison","sessions","rivals","challenges","showdowns"}
local previewIndex=1
local queuedPreview,activePreview
function Feedback.QueueDiscoveryPreview()
    if Settings.Get("showFeatureHints")==false then return nil end
    queuedPreview=contextual[previewOrder[previewIndex]]
    return queuedPreview.title,previewIndex,#previewOrder
end
local function Pending(spec)
    local anchor=anchors[spec.anchor]
    return anchor and anchor:IsVisible() and not Settings.HasSeenDiscovery(spec.id)
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local function Blocked()
    -- Missing/secret combat state must not permit an unsolicited hint.
    if type(InCombatLockdown)~="function" then return true end
    local function Safe(fn)
        local ok,value=pcall(fn)
        if not ok then return false end
        if type(issecretvalue)=="function" then
            local readable,secret=pcall(issecretvalue,value)
            if not readable or secret then return false end
        end
        return value==nil or value==false
    end
    if not Safe(InCombatLockdown) then return true end
    if type(InCinematic)=="function" and not Safe(InCinematic) then return true end
    if type(IsInCinematicScene)=="function" and not Safe(IsInCinematicScene) then return true end
    if ns.EditMode and ns.EditMode.IsActive and ns.EditMode.IsActive() then return true end
    if ns.Handbook and ns.Handbook.IsShown and ns.Handbook.IsShown() then return true end
    if ns.CompetitiveUI and ns.CompetitiveUI.IsPlayerCardOpen and ns.CompetitiveUI.IsPlayerCardOpen() then return true end
    return false
end
local function RealReview(record)
    return type(record)=="table" and record.scope=="LOCAL" and record.state=="Completed"
end
local function ReviewEvidence(wantFavorite)
    local count, favorite, seen=0,false,{}
    for _,saved in ipairs({false,true}) do
        local ids=Read(Settings.GetAcademyReviewIDs,saved)
        for _,id in ipairs(type(ids)=="table" and ids or {}) do
            if not seen[id] then
                seen[id]=true
                -- Full validation for candidate records; after two, use the
                -- lightweight index to avoid copying unrelated event arrays.
                local summary=wantFavorite and not favorite and Read(Settings.GetAcademyReviewSummary,id)
                if count<2 or type(summary)=="table" and summary.favorite==true then
                    local record,_,_,_,fav=Read(Settings.GetAcademyReviewByID,id)
                    if RealReview(record) then
                        count=math.min(2,count+1);favorite=favorite or fav==true
                    end
                end
                if count>=2 and (not wantFavorite or favorite) then return count,favorite end
                if count>=1 and not wantFavorite then return count,false end
            end
        end
    end
    return count,favorite
end
-- Validate two same-client local recordings, without analyzing spell arrays
-- or counting test records. The selector still owns the actual comparison.
local function ComparableReviews()
    local client=ns.Client and Read(ns.Client.Kind)
    if client~="retail" and client~="forever" then return false end
    local count,seen=0,{}
    for _,saved in ipairs({false,true}) do
        local ids=Read(Settings.GetAcademyReviewIDs,saved)
        for _,id in ipairs(type(ids)=="table" and ids or {}) do
            if not seen[id] then
                seen[id]=true
                local summary=Read(Settings.GetAcademyReviewSummary,id)
                if type(summary)=="table" and summary.scope=="LOCAL" and summary.client==client then
                    local record=Read(Settings.GetAcademyReviewByID,id)
                    if RealReview(record) and record.client==client then
                        count=count+1
                        if count>=2 then return true end
                    end
                end
            end
        end
    end
    return false
end
local function Choose()
    local source=ns.CompetitivePreview
    if source and source.IsActive and Read(source.IsActive)~=false then return nil end
    local review=ns.CombatReviewPage and Pending(contextual.review)
    local favorite=ns.CombatReviewPage and Pending(contextual.favorite)
    if review or favorite then
        local count,bookmarked=ReviewEvidence(favorite)
        if bookmarked then Settings.MarkDiscoverySeen(contextual.favorite.id);favorite=false end
        if review and count>0 then return contextual.review end
        if favorite and count>=2 and Settings.HasSeenDiscovery(contextual.review.id) then return contextual.favorite end
    end
    local comparison=ns.CombatReviewPage and ns.CombatReviewDashboard and Pending(contextual.comparison)
    if comparison and Settings.HasSeenDiscovery(contextual.review.id) and ComparableReviews() then return contextual.comparison end
    local career=ns.CareerMilestonesUI and ns.CareerMilestones and Pending(contextual.career)
    local showcase=ns.AchievementShowcase and ns.AchievementShowcaseUI and Pending(contextual.showcase)
    local collection=ns.DuelistCollections and ns.DuelistCollectionsUI and Pending(contextual.collection)
    local sessions=ns.HistoryRecap and ns.HistoryRecap.SessionGroups and Pending(contextual.sessions)
    local rivals=ns.Rivalries and ns.PersonalRecordsUI and Pending(contextual.rivals)
    local challenges=ns.ChallengesUI and ns.CompetitiveStorage and Pending(contextual.challenges)
    local showdowns=ns.HistoryRecap and ns.HistoryRecap.ShowdownRows and ns.CompetitiveStorage and Pending(contextual.showdowns)
    if not (career or showcase or collection or sessions or rivals or challenges or showdowns) or not source then return nil end
    -- One fresh read on an actual open, shared by all history/profile candidates.
    local data=Read(source.Local)
    if type(data)~="table" or data.scope~="LOCAL" or not data.me or data.storageReason or data.recordingDisabled then return nil end
    local awards
    if (career or showcase or collection) and ns.Achievements then awards=Read(ns.Achievements.Current,data) end
    local validAwards=type(awards)=="table" and awards.scope=="LOCAL" and not awards.storageReason and not awards.recordingDisabled
    if career and validAwards then
        local model=Read(ns.CareerMilestones.Project,data,awards)
        if model and type(model.rows)=="table" and #model.rows>0 then return contextual.career end
    end
    if showcase and validAwards then
        local model=Read(ns.AchievementShowcase.Model,awards)
        if model and model.editable and model.available then
            if type(model.saved)=="table" and #model.saved>0 then
                Settings.MarkDiscoverySeen(contextual.showcase.id)
            elseif type(model.byId)=="table" and next(model.byId) then return contextual.showcase end
        end
    end
    if collection and validAwards then
        local K=ns.DuelistCollections
        local model=Read(K.Model,awards)
        if model and model.editable and type(model.rows)=="table" then
            local earned, equipped=false,false
            for _,r in ipairs(model.rows) do
                if r.achievement and r.earned and (r.kind~="effect" or model.effectEditable) then
                    earned=true
                    if model.saved and model.saved[r.kind]==r.id then equipped=true end
                end
            end
            if equipped then Settings.MarkDiscoverySeen(contextual.collection.id)
            elseif earned then return contextual.collection end
        end
    end
    if sessions then
        local groups=Read(ns.HistoryRecap.SessionGroups,data.matches)
        for _,group in ipairs(type(groups)=="table" and groups or {}) do
            if type(group.members)=="table" and #group.members>=3 then return contextual.sessions end
        end
    end
    if rivals then
        local model=Read(ns.Rivalries.Evaluate,data,"All Duels")
        if type(model)=="table" and model.highlights and model.highlights.greatest then return contextual.rivals end
    end
    if challenges then
        local model=Read(ns.CompetitiveStorage.ReadChallenges,data.asOf)
        if type(model)=="table" and model.available then
            for _,kind in ipairs({"daily","weekly"}) do
                for _,row in ipairs(model[kind] or {}) do
                    if type(row.progress)=="number" and row.progress>0 then return contextual.challenges end
                end
            end
        end
    end
    if showdowns then
        local archive=Read(ns.CompetitiveStorage.ReadShowdownHistory)
        if type(archive)=="table" and #archive>0 then
            local groups=Read(ns.HistoryRecap.ShowdownRows,data,archive)
            if type(groups)=="table" and #groups>0 then return contextual.showdowns end
        end
    end
end
function Feedback.HideDiscovery()
    offerToken=offerToken+1
    activeHint=nil;activePreview=nil
    if hintEvents then hintEvents:UnregisterAllEvents() end
    if hint then hint:Hide() end
end
function Feedback.RefreshContextHint()
    if Settings.Get("showFeatureHints")==false then
        queuedPreview=nil
        Feedback.HideDiscovery()
    elseif activeHint and not activePreview and Settings.HasSeenDiscovery(activeHint.id) then Feedback.HideDiscovery() end
end
function Feedback.RegisterDiscoveryAnchor(key,button)
    if key~="review" and key~="hall" and key~="achievements" and key~="matchhistory" then return end
    if not button or anchors[key]==button then return end
    anchors[key]=button
    button:HookScript("OnHide",function(self)
        if activeHint and anchors[activeHint.anchor]==self then Feedback.HideDiscovery() end
    end)
end
local function BuildDiscovery()
    if hint then return end
    hint=CreateFrame("Frame",nil,Window.frame)
    hint:SetSize(328,146);hint:SetClampedToScreen(true)
    hint:SetFrameLevel(Window.frame:GetFrameLevel()+45)
    hint:EnableMouse(true)
    Style.Skin(hint,C.body or C.nav,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.09,shade=.15,rim=0})
    Style.Plate(hint,"shellCopper",{corner=15,center=false,layer="BORDER",sublevel=4})
    local pointer=hint:CreateTexture(nil,"ARTWORK",nil,2)
    pointer:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Discovery\\DiscoveryPointer.png")
    pointer:SetSize(38,42);pointer:SetPoint("RIGHT",hint,"LEFT",9,0)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(pointer) end
    hintTitle=Style.Text(hint,"",19,C.pale,nil,"display")
    hintTitle:SetPoint("TOPLEFT",hint,"TOPLEFT",16,-12);hintTitle:SetSize(268,26)
    hintTitle:SetWordWrap(false)
    hintBody=Style.Text(hint,"",13,C.text)
    hintBody:SetPoint("TOPLEFT",hint,"TOPLEFT",16,-43);hintBody:SetSize(296,57)
    hintBody:SetJustifyV("TOP");hintBody:SetWordWrap(true)
    local function Dismiss()
        local spec=activeHint
        if spec and not activePreview then Settings.MarkDiscoverySeen(spec.id) end
        Feedback.HideDiscovery()
    end
    local close=Style.Action(hint,"X","footer",{plate="studioControl",fontSize=12,text=C.pale,tooltip=false})
    close:SetSize(24,22);close:SetPoint("TOPRIGHT",hint,"TOPRIGHT",-10,-9);close:SetScript("OnClick",Dismiss)
    local got=Style.Action(hint,"Got it","footer",{plate="studioPrimary",fontSize=13,text=C.buttonText,tooltip=false})
    got:SetSize(96,28);got:SetPoint("BOTTOMRIGHT",hint,"BOTTOMRIGHT",-14,11);got:SetScript("OnClick",Dismiss)
    hintEvents=CreateFrame("Frame")
    hintEvents:SetScript("OnEvent",Feedback.HideDiscovery)
    hint:HookScript("OnHide",function() activeHint=nil;activePreview=nil;hintEvents:UnregisterAllEvents() end)
    hint:Hide()
end
function Feedback.ShowDiscoveryOnOpen()
    if offered or not Window.frame:IsVisible() then return false end
    offered=true
    if Settings.Get("showFeatureHints")==false or Blocked() then return false end
    local testing=queuedPreview~=nil
    local spec=queuedPreview or Read(Choose)
    if not spec or Blocked() then return false end
    local target=anchors[spec.anchor]
    if testing then
        if not target or not target:IsVisible() then return false end
    elseif not Pending(spec) then return false end
    BuildDiscovery()
    -- Only one delayed presentation per opening; invalidate on navigation,
    -- window close, combat, cinematic or settings changes.
    if not C_Timer or type(C_Timer.After)~="function" then return false end
    offerToken=offerToken+1
    local token=offerToken
    hintEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
    hintEvents:RegisterEvent("CINEMATIC_START")
    C_Timer.After(1,function()
        if token~=offerToken then return end
        local current=anchors[spec.anchor]
        if not Window.frame:IsVisible() or Settings.Get("showFeatureHints")==false or Blocked()
            or not current or not current:IsVisible() or (not testing and not Pending(spec)) then
            Feedback.HideDiscovery();return
        end
        hintTitle:SetText(spec.title);hintBody:SetText(spec.body)
        if Style.ConstrainText then
            Style.ConstrainText(hintTitle,268,26,13,false)
            Style.ConstrainText(hintBody,296,57,11,true)
        end
        hint:ClearAllPoints();hint:SetPoint("LEFT",current,"RIGHT",24,0)
        activeHint=spec;activePreview=testing
        if testing then
            queuedPreview=nil;previewIndex=previewIndex%#previewOrder+1
        end
        hint:Show()
        -- Sound belongs to each actual arrival, not to window-open or build.
        if ns.InterfaceAudio then ns.InterfaceAudio.Play("page") end
    end)
    return true
end
Window.frame:HookScript("OnHide",function()
    offered=false
    Feedback.HideDiscovery()
end)
