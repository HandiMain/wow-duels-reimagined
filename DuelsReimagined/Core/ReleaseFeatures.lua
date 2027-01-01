local addon,ns=...
-- Experimental Combat Review is a build policy, never a saved preference.
local metadata=C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local retail=ns.Client.IsRetail and ns.Client.IsRetail()
local forever=ns.Client.IsForever and ns.Client.IsForever()
ns.Client.CombatReviewEnabled=false
ns.Client.ForeverMeterTrial=false
if (retail or forever) and type(metadata)=="function" then
    local ok,channel=pcall(metadata,addon,"X-DR-Channel")
    if ok and channel=="release" then
        local known,version=pcall(metadata,addon,"Version")
        ns.Client.CombatReviewEnabled=known and (version=="1.1.0" or version=="1.2.0")
    elseif ok and (channel=="beta" or channel=="dev") then
        ns.Client.CombatReviewEnabled=retail==true
        ns.Client.ForeverMeterTrial=forever and channel=="dev" or false
    end
end
-- The meter also checks game build, interface and native APIs per client.
ns.Client.ReleaseMeterEnabled=true
