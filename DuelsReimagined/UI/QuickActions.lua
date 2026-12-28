local _,ns=...
-- Stable shortcuts and a bounded, on-demand projection. No activity history,
-- timers, auto-navigation or alternative gameplay action owners.
local Q={};ns.QuickActions=Q
local routes={
    {key="profile",label="My Profile",icon="INV_Misc_Book_09"},
    {key="challenges",label="Challenges",icon="Ability_DualWield"},
    {key="page:matchhistory:history",label="Match History",icon="INV_Scroll_03"},
    {key="page:review:combat-review",label="Combat Review",icon="INV_Misc_Book_07"},
    {key="page:tournaments:overview",label="Tournaments",icon="INV_Misc_Trophy_01"},
    {key="page:options:options",label="Options",icon="INV_Misc_Gear_01"},
}
local byKey={};for _,r in ipairs(routes)do byKey[r.key]=r end
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if not ok then return nil end
    if ns.RuntimeSafety then return ns.RuntimeSafety.Plain(v) end
    return v
end
function Q.IsShortcut(key)return type(key)=="string" and byKey[key]~=nil end
function Q.Allowed()
    if type(InCombatLockdown)~="function" or Read(InCombatLockdown)~=false then return false end
    return not (ns.EditMode and ns.EditMode.IsActive and Read(ns.EditMode.IsActive)~=false)
end
local function Entry(key)
    if ns.Client and ns.Client.CombatReviewEnabled==false and key=="page:review:combat-review" then return nil end
    local e=ns.Search and ns.Search.entries[key]
    if e and (not e.available or Read(e.available)==true) then return e end
end
local function Available(key)
    if key=="profile" then return ns.CompetitiveUI and type(ns.CompetitiveUI.OpenMyProfile)=="function" end
    if key=="challenges" then return ns.CompetitiveUI and type(ns.CompetitiveUI.OpenMyChallenges)=="function" end
    return Entry(key)~=nil
end
local function Review(id)
    if ns.Client and ns.Client.CombatReviewEnabled==false then return nil end
    local client=ns.Client and Read(ns.Client.Kind)
    local record=Read(ns.Settings.GetAcademyReviewByID,id)
    if type(record)=="table" and record.scope=="LOCAL" and record.state=="Completed"
        and (client=="retail" or client=="forever") and record.client==client then return record end
end
function Q.GetLatestReview()
    if ns.Client and ns.Client.CombatReviewEnabled==false then return nil end
    if not Q.Allowed() or ns.CompetitivePreview and Read(ns.CompetitivePreview.IsActive)~=false then return end
    if ns.CombatReviewPage and type(ns.CombatReviewPage.OpenRecording)=="function" and Available("page:review:combat-review") then
        local ids=Read(ns.Settings.GetAcademyReviewIDs,false)
        if type(ids)=="table" then
            for i=1,math.min(5,#ids)do
                local id=ids[i];local record=Review(id)
                if record then
                    return {key="recording",id=id,label=L("Review Last Duel"),detail=L("Your latest recorded duel"),icon="INV_Misc_Book_07",group="latest-review"}
                end
            end
        end
    end
end
local function Recommended()
    if ns.CompetitivePreview and Read(ns.CompetitivePreview.IsActive)~=false then return end
    -- A real active tournament's own page is the only supported tournament
    -- shortcut; do not infer match readiness from preview brackets.
    local session=ns.TournamentSession
    if session and Read(session.IsActive)==true and session.GetOverviewProjection then
        local p=Read(session.GetOverviewProjection)
        if type(p)=="table" and p.scope=="TOURNAMENT" and p.role=="player" and p.member
            and not p.finalized and not p.held and p.canCommunicate==true
            and p.event and type(p.event.id)=="string" and p.match and type(p.match.id)=="string"
            and Available("page:tournaments:my-tournament") then
            return {key="page:tournaments:my-tournament",id=p.event.id..":"..p.match.id,
                label=L("View Your Match"),detail=L("View your current tournament match."),icon="INV_Misc_Trophy_01",group="recommended"}
        end
    end
    local review=Q.GetLatestReview()
    if review then review.group="recommended";return review end
    local latest=ns.PatchNotesData and ns.PatchNotesData[1]
    if latest and ns.Settings.Get("patchNotesReminder")==true and ns.Settings.GetPatchNotesSeenId()~=latest.id then
        local key="page:patchnotes:"..latest.key
        if Available(key) then return {key=key,label=L("Read Patch Notes"),detail=L("New patch notes available"),icon="INV_Scroll_03",group="recommended"} end
    end
end
function Q.Build()
    local rows,seen={},{}
    if not Q.Allowed() then return rows end
    local r=Recommended()
    if r then rows[#rows+1]=r end
    local favorites=ns.Settings.GetQuickActionFavorites()
    for _,key in ipairs(favorites) do
        local s=byKey[key]
        if s and Available(key) and not seen[key] then
            seen[key]=true;rows[#rows+1]={key=key,label=L(s.label),icon=s.icon,group="favorites",favorite=true,canFavorite=true}
        end
    end
    for _,s in ipairs(routes) do
        if not seen[s.key] and Available(s.key) then
            seen[s.key]=true;rows[#rows+1]={key=s.key,label=L(s.label),icon=s.icon,group="shortcuts",canFavorite=true}
        end
    end
    -- Reuse the one existing workspace pointer. Never create a browsing log.
    local section,page=ns.Settings.GetWorkspace()
    if type(section)=="string" and type(page)=="string" then
        local key="page:"..section..":"..page
        local entry=not seen[key] and Entry(key)
        if entry and (not r or r.key~=key) then
            rows[#rows+1]={key=key,label=entry.title,detail=L("Recently visited"),group="recent",icon="INV_Scroll_03"}
        end
    end
    return rows
end
function Q.Favorite(key,reorder)
    if not Q.Allowed() or not Q.IsShortcut(key) or not Available(key) then return false,L("Shortcut unavailable") end
    local old=ns.Settings.GetQuickActionFavorites()
    local found
    for i,v in ipairs(old)do if v==key then found=i;break end end
    if reorder then
        if not found or found==1 then return false,L("Already first or not a favorite") end
        old[found],old[found-1]=old[found-1],old[found]
    elseif found then table.remove(old,found)
    elseif #old>=3 then return false,L("Choose up to three favorites")
    else old[#old+1]=key end
    if not ns.Settings.SetQuickActionFavorites(old) then return false,L("Favorites unavailable") end
    return true
end
function Q.Open(row)
    if not Q.Allowed() or type(row)~="table" then return false end
    local key=row.key
    if row.group=="recommended" then
        local fresh=Recommended()
        if not fresh or fresh.key~=key or fresh.id~=row.id then return false end
    elseif row.group=="latest-review" then
        local fresh=Q.GetLatestReview()
        if not fresh or fresh.key~=key or fresh.id~=row.id then return false end
    elseif not Q.IsShortcut(key) then
        local section,page=ns.Settings.GetWorkspace()
        if type(section)~="string" or type(page)~="string" or key~="page:"..section..":"..page then return false end
    end
    if key=="recording" then
        if not Review(row.id) then return false end
    elseif not Available(key) then return false end
    if not ns.Window or not ns.Window.frame then return false end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() or not Q.Allowed() then return false end
    if key=="profile" then return ns.CompetitiveUI.OpenMyProfile()==true
    elseif key=="challenges" then return ns.CompetitiveUI.OpenMyChallenges()==true
    else
        if ns.CompetitiveUI and ns.CompetitiveUI.ClosePlayerCard then ns.CompetitiveUI.ClosePlayerCard() end
        if key=="recording" then return ns.CombatReviewPage.OpenRecording(row.id)==true end
        return ns.Search.Open(Entry(key))==true
    end
end
