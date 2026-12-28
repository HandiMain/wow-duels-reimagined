local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
-- Append one native action to supported player menus. The existing profile
-- owner remains responsible for all data, requests, receipt and cache lifetime.
local P={}
ns.ProfileMenu=P
local tags={"SELF","PLAYER","ENEMY_PLAYER","PARTY","RAID_PLAYER","RAID","FRIEND","GUILD",
    "CHAT_ROSTER","COMMUNITIES_WOW_MEMBER","COMMUNITIES_GUILD_MEMBER","TARGET","FOCUS"}
local registered={}
local function Plain(v)
    if ns.RuntimeSafety then return ns.RuntimeSafety.Plain(v) end
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function Guid(v)
    v=Plain(v)
    return type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$") and v or nil
end
local function Safe()
    if not ns.Client.IsSupported() or type(InCombatLockdown)~="function" then return false end
    local ok,combat=pcall(InCombatLockdown)
    if not ok or Plain(combat)~=false then return false end
    if ns.EditMode and ns.EditMode.IsActive() then return false end
    return not ns.CompetitivePreview.IsActive()
end
local function UnitIdentity(unit)
    local identity=ns.Group.ReadPlayerIdentity(unit,true)
    return identity and Guid(identity.guid),identity
end
local function Resolve(context)
    context=Plain(context)
    if type(context)~="table" then return nil end
    local ok,rawUnit,rawGuid=pcall(function()return context.unit,context.guid end)
    if not ok then return nil end
    local unit,explicit=Plain(rawUnit),Guid(rawGuid)
    -- If a supplied value was restricted or malformed, do not substitute a
    -- different source, infer from a name, or switch the player's target.
    local function Accessible(v)
        if ns.RuntimeSafety then return ns.RuntimeSafety.Accessible(v) end
        if type(issecretvalue)~="function" then return true end
        local ok,secret=pcall(issecretvalue,v)
        return ok and not secret
    end
    if not Accessible(rawUnit) or not Accessible(rawGuid) then return nil end
    if rawGuid~=nil and not explicit then return nil end
    if unit~=nil then
        if type(unit)~="string" then return nil end
        local id=UnitIdentity(unit)
        if not id or (explicit and explicit~=id) then return nil end
        return id,unit
    end
    return explicit
end
local function Tell(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffd8b36aDuels Reimagined|r "..message)
    end
end
local function Add(_,root,context)
    if not Safe() or not root or type(root.CreateButton)~="function" then return end
    local id,unit=Resolve(context)
    if not id then return end
    -- Building the menu does not read profile history or send a request.
    root:CreateButton(L("View Duelist Profile"),function()
        if not Safe() then Tell(L("Finish combat, layout editing or solo testing first."));return end
        local observed
        if unit then
            local current,identity=UnitIdentity(unit)
            if current~=id then Tell(L("Player is no longer available."));return end
            observed=identity
        end
        if not ns.CompetitiveUI.OpenContextProfile(id,observed) then
            Tell(L("Profile unavailable."))
        end
    end)
end
function P.Register()
    if not ns.Client.IsSupported() or not Menu or type(Menu.ModifyMenu)~="function" then return end
    for _,tag in ipairs(tags) do
        if not registered[tag] then
            Menu.ModifyMenu("MENU_UNIT_"..tag,Add)
            registered[tag]=true
        end
    end
end
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent",function(self)
    self:UnregisterAllEvents()
    P.Register()
end)
