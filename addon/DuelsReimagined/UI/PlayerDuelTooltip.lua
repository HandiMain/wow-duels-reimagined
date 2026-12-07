local _,ns=...
-- Native GameTooltip extension only. Do not intercept or replace Blizzard
-- or Horizon's tooltip, inspect units, send messages, or replay rank data.
local T={};ns.PlayerDuelTooltip=T
local S=ns.RuntimeSafety
local function Read(fn,...)local ok,v=S.ReadFive(fn,...);if ok then return v end end
local function Guid(v)
    return S.Accessible(v) and type(v)=="string" and #v<=64 and v:match("^Player%-%w[%w%-]*$") and v or nil
end
local function Insight()
    local h=_G.HorizonSuite
    if not S.Accessible(h) or type(h)~="table" then return nil end
    local i=h.Insight
    if S.Accessible(i) and type(i)=="table" and Read(i.IsInsightEnabled)==true then return i end
end
function T.HorizonStatus()
    local api=C_AddOns or {}
    local loaded=Read(api.IsAddOnLoaded or IsAddOnLoaded,"HorizonSuite")==true
    local ok,name,_,_,_,reason=S.ReadFive(api.GetAddOnInfo or GetAddOnInfo,"HorizonSuite")
    local installed=loaded or ok and name=="HorizonSuite" and reason~="MISSING"
    return {installed=installed==true,loaded=loaded,active=loaded and Insight()~=nil or false}
end
-- Invalidate only when the existing history owner accepts an observation,
-- at a world transition, or on explicit preference changes. Derived rows
-- are session-local and never written to SavedVariables.
local cache
function T.InvalidateHistory()cache=nil end
function T.Index(snapshot)
    local result={}
    if type(snapshot)~="table" or snapshot.scope~="LOCAL" or not Guid(snapshot.character) then return result end
    local seen={}
    for _,r in ipairs(snapshot.history or {})do
        local peer=Guid(r.opponent)
        if peer and peer~=snapshot.character and r.kind=="standard" and type(r.id)=="string" and not seen[r.id] then
            seen[r.id]=true
            local v=result[peer]
            if not v then v={matches={},streak=0};result[peer]=v end
            v.matches[#v.matches+1]={id=r.id,peer=peer,kind=r.kind,outcome=r.outcome,time=r.time}
            if r.outcome=="won" then v.streak=math.max(0,v.streak)+1
            elseif r.outcome=="lost" then v.streak=math.min(0,v.streak)-1
            else v.streak=0 end
        end
    end
    for peer,v in pairs(result)do
        local m=ns.Rivalries.HistoryTogether({scope="LOCAL",me=snapshot.character,matches=v.matches},peer)
        m.streak=v.streak;m.lastObserved=v.matches[#v.matches].outcome
        result[peer]=m
    end
    return result
end
local function Lookup(id)
    local me=Guid(Read(UnitGUID,"player"))
    if not me or me==id then return nil end
    local client=ns.Client.Kind()
    if not cache or cache.me~=me or cache.client~=client then
        local ok,snapshot=pcall(ns.CompetitiveStorage.ReadLocalHistory)
        if not ok or not snapshot or snapshot.character~=me or snapshot.client~=client then return nil end
        cache={me=me,client=client,rows=T.Index(snapshot)}
    end
    return cache.rows[id]
end
local function Safe(t)
    if t~=GameTooltip or not t or not ns.Client.IsSupported() or Read(InCombatLockdown)~=false then return false end
    if t.IsForbidden and Read(t.IsForbidden,t)~=false then return false end
    if ns.EditMode and ns.EditMode.IsActive() then return false end
    if ns.CompetitivePreview and ns.CompetitivePreview.IsActive() then return false end
    return true
end
local function Identity(t,data)
    if not Safe(t) then return nil end
    local raw
    if data~=nil then
        local ok,g=S.Field(data,"guid");if not ok then return nil end
        if g~=nil then raw=Guid(g);if not raw then return nil end end
    end
    -- Exact data GUID first. Resolve via the native token API or the
    -- tooltip's own unit. Never substitute target/mouseover by name.
    local unit=raw and Read(UnitTokenFromGUID,raw)
    if type(unit)~="string" then
        local ok,_,u=S.ReadFive(t.GetUnit,t);if ok then unit=u end
    end
    if type(unit)~="string" or not S.Accessible(unit) or Read(UnitIsPlayer,unit)~=true then return nil end
    local id=Guid(Read(UnitGUID,unit))
    if not id or raw and raw~=id or id==Guid(Read(UnitGUID,"player")) then return nil end
    return id,unit
end
local title="Duels Reimagined"
local function Count(t)
    local n=Read(t.NumLines,t)
    if type(n)=="number" and n>=0 and n<=200 and n%1==0 then return n end
end
local function HeaderPresent(t)
    local n=Count(t)
    if not n then return nil end
    local name=Read(t.GetName,t)
    if type(name)~="string" then return nil end
    for i=1,n do
        local line=_G[name.."TextLeft"..i]
        if line and Read(line.GetText,line)==title then return true end
    end
    return false
end
local function Mode()return ns.Settings.Get("playerTooltipMode")end
local outcomes={won="Victory",lost="Defeat",fled="Retreated",they_fled="Opponent retreated",unknown="Unknown"}
local function Add(t,id,shift)
    if not Safe(t) or Mode()=="disabled" or Mode()=="shift" and not shift then return false end
    local row=Lookup(id)
    local receipt=ns.PublicProfile and ns.PublicProfile.Cached and ns.PublicProfile.Cached(id)
    -- Cached public appearance/aggregate is a reply, not a rank or rating.
    -- No profile data is fetched merely because this tooltip was displayed.
    if (not row or row.total==0) and not receipt then return false end
    if HeaderPresent(t)~=false then return false end
    t:AddLine(" ")
    t:AddLine(title,.90,.72,.39)
    if row and row.total>0 then
        t:AddDoubleLine("Recorded encounters",tostring(row.total),.82,.82,.82,1,1,1)
        t:AddDoubleLine("Your record",row.wins.."W / "..row.losses.."L",.82,.82,.82,1,1,1)
        local outcome=row.lastObserved or row.last and row.last.outcome
        if outcomes[outcome] then
            local win=outcome=="won" or outcome=="they_fled"
            local loss=outcome=="lost" or outcome=="fled"
            t:AddDoubleLine("Last recorded duel",outcomes[outcome],.82,.82,.82,win and .54 or 1,loss and .44 or win and .83 or .82,loss and .43 or win and .43 or .82)
        end
        if shift then
            if row.rate then t:AddDoubleLine("Win rate (decided duels)",string.format("%.1f%%",row.rate*100),.82,.82,.82,1,1,1)end
            if row.unknown>0 then t:AddDoubleLine("Unknown results",tostring(row.unknown),.82,.82,.82,.75,.75,.75)end
            if row.streak~=0 then t:AddDoubleLine("Current decisive streak",math.abs(row.streak)..(row.streak>0 and "W" or "L"),.82,.82,.82,1,1,1)end
            if row.wins+row.losses>=ns.Rivalries.MIN_ENCOUNTERS then t:AddLine("Familiar rival",.85,.70,.42)end
        else t:AddLine("Hold Shift for details",.58,.58,.58)end
    end
    if receipt then t:AddLine("Addon profile reply (cached)",.57,.79,.55)end
    local i=Insight()
    -- Horizon owns its native styling and size. Only call its existing
    -- guarded functions after our section is added, not its rebuild logic.
    if i and type(i.StyleFonts)=="function" then pcall(i.StyleFonts,t)end
    if i and type(i.FixTooltipSize)=="function" then pcall(i.FixTooltipSize,t)end
    return true
end
local generation=0
local pending=false
local lastGuid,lastUnit
local function Cancel()
    generation=generation+1;pending=false;lastGuid=nil;lastUnit=nil
end
local function CurrentIdentity(t)
    -- Modern tooltip data is authoritative when readable. On legacy
    -- clients use only the native GetUnit binding.
    if type(t.GetTooltipData)=="function" then
        local ok,data=S.ReadFive(t.GetTooltipData,t)
        if not ok then return nil end
        if data then
            local good,kind=S.Field(data,"type")
            local unitType=Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
            if not good or unitType and kind~=unitType then return nil end
            return Identity(t,data)
        end
    end
    return Identity(t,nil)
end
local function Queue(t,data)
    if Mode()=="disabled" then return end
    local id,unit=Identity(t,data)
    if not id then Cancel();return end
    if pending and lastGuid==id and lastUnit==unit then return end
    generation=generation+1;local token=generation
    pending=true;lastGuid,lastUnit=id,unit
    local function Draw()
        if token~=generation then return end
        pending=false
        if not Safe(t) or Read(t.IsShown,t)~=true then return end
        local current=CurrentIdentity(t)
        if current~=id then return end
        local ok,added=pcall(Add,t,id,Read(IsShiftKeyDown)==true)
        if ok and added then
            -- Native refresh sizing only; never Show a hidden tooltip.
            if Read(t.IsShown,t)==true then pcall(t.Show,t)end
            local i=Insight()
            if i and type(i.FixTooltipSize)=="function" then pcall(i.FixTooltipSize,t)end
        end
    end
    if C_Timer and type(C_Timer.After)=="function" then C_Timer.After(0,Draw)else pending=false end
end
local registered=false
function T.Register()
    if registered or not ns.Client.IsSupported() or not GameTooltip then return false end
    local t=GameTooltip
    local P,unit=TooltipDataProcessor,Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if P and type(P.AddTooltipPostCall)=="function" and unit then
        local ok=pcall(P.AddTooltipPostCall,unit,function(tt,data)if tt==GameTooltip then Queue(tt,data)end end)
        if not ok then return false end
    elseif type(t.HookScript)=="function" then
        local ok=pcall(t.HookScript,t,"OnTooltipSetUnit",function(tt)Queue(tt,nil)end)
        if not ok then return false end
    else return false end
    registered=true
    for _,event in ipairs({"OnTooltipCleared","OnHide"})do pcall(t.HookScript,t,event,Cancel)end
    return true
end
local function RefreshVisible()
    if not Safe(GameTooltip) or Read(GameTooltip.IsShown,GameTooltip)~=true or not CurrentIdentity(GameTooltip) then return end
    -- Insight v6.17 owns its own Shift rebuild. Avoid a competing rebuild.
    if Insight() then return end
    if type(GameTooltip.RefreshData)=="function" then pcall(GameTooltip.RefreshData,GameTooltip)end
end
function T.PreferenceChanged()
    Cancel();T.InvalidateHistory()
    -- No forcing SetUnit or hiding another addon's tooltip.
    RefreshVisible()
end
local f=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","MODIFIER_STATE_CHANGED","ADDON_LOADED"})do f:RegisterEvent(e)end
f:SetScript("OnEvent",function(self,e,key)
    if e=="PLAYER_LOGIN" then T.Register();self:UnregisterEvent(e)
    elseif e=="PLAYER_ENTERING_WORLD" then Cancel();T.InvalidateHistory()
    elseif e=="PLAYER_REGEN_DISABLED" then Cancel()
    elseif e=="MODIFIER_STATE_CHANGED" and (key=="LSHIFT" or key=="RSHIFT") then RefreshVisible()
    elseif e=="ADDON_LOADED" and key=="HorizonSuite" and ns.Options and ns.Options.RefreshIntegrations then ns.Options.RefreshIntegrations()end
end)
