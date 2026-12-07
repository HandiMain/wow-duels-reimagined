local _,ns=...
-- Temporary, owner-authorized screenshot surface. Remove after H21 in-game visual verification.
-- These examples never enter a gameplay owner, roster, storage or transport.
local P={};ns.RosterScreenshot=P
local active
local shields={}
local S=ns.RuntimeSafety
function P.Is(k)return active==k end
function P.End(k)
    if active~=k then return end
    active=nil
    if shields[k]then shields[k]:Hide()end
end
function P.Stop()
    if active then P.End(active) end
end
function P.Safe()
    local ok,combat=S.ReadFive(InCombatLockdown)
    if not ok or combat~=false then return false,"Finish combat first." end
    if ns.TournamentSession and ns.TournamentSession.IsActive() then return false,"Leave your active tournament before using screenshot mode." end
    if ns.DuelDetection and ns.DuelDetection.GetSnapshot().state~="idle" then return false,"Finish the current duel first." end
    if ns.ShowdownSession and ns.ShowdownSession.IsEngaged and ns.ShowdownSession.IsEngaged() then return false,"Finish the active Showdown first." end
    if ns.WarGames and ns.WarGames.InArena and ns.WarGames.InArena() then return false,"Leave the arena first." end
    return true
end
function P.Start(k)
    local ok,why=P.Safe();if not ok then return false,why end
    P.Stop();active=k;return true
end
function P.Shield(k,root,scrollFn)
    if not P.Is(k) then return end
    local f=shields[k]
    if not f then
        f=CreateFrame("Frame",nil,root);shields[k]=f
        f:SetAllPoints(root);f:SetFrameLevel(root:GetFrameLevel()+500)
        f:EnableMouse(true);f:EnableMouseWheel(true)
        local banner=ns.Style.Text(f,"SCREENSHOT PREVIEW - SAMPLE DATA / NO ACTIONS",12,ns.Style.color.gold)
        banner:SetPoint("TOPRIGHT",f,"TOPRIGHT",-18,-12)
        root:HookScript("OnHide",function() P.End(k) end)
    end
    f:SetScript("OnMouseWheel",function(_,d)if P.Is(k) and scrollFn then scrollFn(d)end end)
    f:Show()
end
local people={
    {"Sample Priest","PRIEST"},{"Sample Warrior","WARRIOR"},{"Sample Mage","MAGE"},{"Sample Rogue","ROGUE"},
    {"Sample Paladin","PALADIN"},{"Sample Druid","DRUID"},{"Sample Hunter","HUNTER"},{"Sample Warlock","WARLOCK"},
}
function P.Organizer()
    local roster,names={},{}
    local now=1796659200
    local ok,v=S.ReadFive(GetServerTime);if ok and type(v)=="number" and v>0 then now=math.floor(v)end
    local start=now+1200
    local utc="2026-12-07 17:00"
    if type(date)=="function" then local good,t=pcall(date,"!%Y-%m-%d %H:%M",start);if good and type(t)=="string" then utc=t end end
    for i,p in ipairs(people)do
        local id="screenshot-only-"..i
        roster[i]={guid=id,name=p[1],class=p[2],level=nil,checkedIn=i<=5}
        names[id]=p[1]
    end
    return {visualOnly=true,scope="TOURNAMENT",role="host",now=now,canCommunicate=true,roster=roster,names=names,
        offline={player=roster[8].guid,remaining=222},
        event={id="screenshot-only",count=#roster,draft={name="Sample Tournament - Visual Only",location="Example meeting place",capacity=16,bestOf=3,startAt=start,startUTC=utc,registrationClosesAt=start-900,closeBefore=15}}}
end
function P.Team()
    local rows={}
    local specs,roles={"Discipline","Protection","Fire"},{"HEALER","TANK","DAMAGER"}
    for i=1,3 do rows[i]={name=people[i][1],classFile=people[i][2],isLeader=i==1,specName=specs[i],assignedRole=roles[i]}end
    return rows,{active=true,ready=2,total=3,rows={"Ready","Ready","Not ready"}}
end
function P.Status()
    local rows={}
    local states={"self","confirmed","checking","unknown","offline"}
    for i=1,5 do rows[i]={name=people[i][1],fullName=people[i][1],classFile=people[i][2],status=states[i]}end
    return {mode="party",complete=true,members=rows,transport="screenshot"}
end
local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_DISABLED");f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent",function()
    if active then P.Stop();if ns.Window.frame:IsShown()then ns.Window.Toggle()end end
end)
