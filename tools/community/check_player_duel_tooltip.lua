local ns={}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DR",ns)
assert(loadfile("addon/DuelsReimagined/Core/Rivalries.lua"))("DR",ns)
local enabled=true;local combat=false;local who="Player-1-AAAA";local me="Player-1-BBBB"
local queue,events={},{};local scans=0
CreateFrame=function()return {RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function(_,_,fn)events.on=fn end}end
ns.Client={Kind=function()return "forever"end,IsSupported=function()return true end}
ns.Settings={Get=function(key)assert(key=="playerTooltipEnabled");return enabled end}
ns.CompetitiveStorage={ReadLocalHistory=function()
    scans=scans+1
    return {scope="LOCAL",character=me,client="forever",history={{id="1",kind="standard",opponent="Player-1-AAAA",outcome="won",time=100},{id="2",kind="standard",opponent="Player-1-AAAA",outcome="unknown",time=101},{id="3",kind="standard",opponent="Player-1-AAAA",outcome="lost",time=102}}}
end}
InCombatLockdown=function()return combat end
UnitGUID=function(unit)return unit=="player" and me or who end
UnitIsPlayer=function()return true end
UnitTokenFromGUID=function(g)return g==who and "mouseover" or nil end
C_Timer={After=function(_,fn)queue[#queue+1]=fn end}
Enum={TooltipDataType={Unit=2,Item=1}}
local callback
TooltipDataProcessor={AddTooltipPostCall=function(_,fn)callback=fn end}
local lines,hooks={},{}
local t={}
GameTooltip=t
function t:GetName()return "GameTooltip"end
function t:NumLines()return #lines end
function t:GetUnit()return "Player","mouseover"end
function t:GetTooltipData()return {type=2,guid=who}end
function t:IsForbidden()return false end
function t:IsShown()return true end
function t:Show()end
function t:HookScript(k,fn)hooks[k]=fn end
function t:AddLine(s)
    lines[#lines+1]=s;local i=#lines
    _G["GameTooltipTextLeft"..i]={GetText=function()return lines[i]end}
end
function t:AddDoubleLine(s,v)self:AddLine(s.." "..v)end
local function Flush()local q=queue;queue={};for _,fn in ipairs(q)do fn()end end
local function Clear()lines={};hooks.OnTooltipCleared()end
local function Has(v)for _,s in ipairs(lines)do if s:find(v,1,true)then return true end end end
function t:RefreshData()Clear();callback(self,self:GetTooltipData())end
C_AddOns={IsAddOnLoaded=function()return false end,GetAddOnInfo=function()return nil end}
assert(loadfile("addon/DuelsReimagined/UI/PlayerDuelTooltip.lua"))("DR",ns)
local T=ns.PlayerDuelTooltip
assert(T.Register() and not T.Register())
assert(not T.HorizonStatus().installed)
callback(t,t:GetTooltipData());callback(t,t:GetTooltipData());Flush()
assert(Has("Your record 1W / 1L") and Has("Last recorded duel Defeat") and scans==1)
local n=#lines;callback(t,t:GetTooltipData());Flush();assert(#lines==n and scans==1)
assert(Has("Unknown results 1") and Has("Current decisive streak 1L") and Has("Win rate (decided duels) 50.0%") and not Has("Hold Shift"))
Clear();callback(t,t:GetTooltipData());who="Player-1-CCCC";Flush();assert(#lines==0)
who="Player-1-AAAA";Clear();combat=true;callback(t,t:GetTooltipData());Flush();assert(#lines==0);combat=false
enabled=false;callback(t,t:GetTooltipData());Flush();assert(#lines==0)
enabled=true;local styles,sizes=0,0
C_AddOns.IsAddOnLoaded=function()return true end
HorizonSuite={Insight={IsInsightEnabled=function()return true end,StyleFonts=function()styles=styles+1 end,FixTooltipSize=function()sizes=sizes+1 end}}
assert(T.HorizonStatus().active);callback(t,t:GetTooltipData());Flush();assert(styles==1 and sizes>=1 and Has("Your record"))
T.InvalidateHistory();Clear();callback(t,t:GetTooltipData());Flush();assert(scans==2)
enabled=false;Clear();callback(t,t:GetTooltipData());Flush();assert(#lines==0)
-- A queued draw must honor disabling before the callback executes.
enabled=true;callback(t,t:GetTooltipData());enabled=false;T.PreferenceChanged();Flush();assert(#lines==0)
print("Native duel tooltip: PASS (exact identity, duplicate prevention, full default details, on/off, combat, cache, Horizon styling hooks)")
