local _,ns=...
-- Presentation only. The existing ranked introduction owns the stage clock.
local V={};ns.VersusClash=V
local BLADE="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\VersusBlade.tga"
local SOFT="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga"
local function Clamp(p)return math.max(0,math.min(1,p))end
function V.New(parent,emblem)
    local D={};local blades,particles={},{}
    for i=1,2 do
        local t=parent:CreateTexture(nil,"OVERLAY",nil,2);t:Hide()
        t:SetTexture(BLADE);t:SetSize(58,58)
        if i==2 then t:SetTexCoord(1,0,0,1) end
        blades[i]=t
    end
    local glow=parent:CreateTexture(nil,"OVERLAY",nil,3);glow:Hide()
    glow:SetTexture(SOFT);glow:SetBlendMode("ADD");glow:SetVertexColor(1,.70,.30)
    glow:SetPoint("CENTER",parent,"CENTER",0,111)
    for i=1,8 do
        local t=parent:CreateTexture(nil,"OVERLAY",nil,4);t:Hide()
        t:SetColorTexture(1,.78,.40,1);t:SetBlendMode("ADD");particles[i]=t
    end
    function D.Reset()
        for _,t in ipairs(blades) do t:Hide() end
        for _,t in ipairs(particles) do t:Hide() end
        glow:Hide();emblem:SetAlpha(1);emblem:Show()
    end
    function D.Draw(p)
        if p>=1 or (ns.Settings and ns.Settings.Get("reduceMotion")) or not parent:IsVisible() then D.Reset();return end
        local travel=Clamp(p/.47)
        travel=1-(1-travel)^2
        local separation=58-50*travel+4*math.sin(math.pi*Clamp((p-.47)/.22))
        local fade=Clamp((p-.72)/.28)
        emblem:SetAlpha(fade)
        for i,t in ipairs(blades) do
            local dir=i==1 and -1 or 1
            t:ClearAllPoints();t:SetPoint("CENTER",parent,"CENTER",dir*separation,104)
            t:SetAlpha(1-fade);t:Show()
        end
        local burst=Clamp((p-.42)/.46)
        if p>=.42 and p<.88 then
            local strength=math.sin(math.pi*burst)*(1-burst)
            glow:SetSize(36+60*burst,26+42*burst);glow:SetAlpha(.7*strength);glow:Show()
            for i,t in ipairs(particles) do
                local angle=(i-1)*math.pi/4+.18
                local distance=(12+(i%3)*5)*burst*2.4
                t:ClearAllPoints();t:SetPoint("CENTER",parent,"CENTER",math.cos(angle)*distance,111+math.sin(angle)*distance)
                t:SetSize(2+(i%2),2+(i%2));t:SetAlpha((1-burst)^2*.85);t:Show()
            end
        else
            glow:Hide();for _,t in ipairs(particles) do t:Hide() end
        end
    end
    parent:HookScript("OnHide",D.Reset)
    D.Reset()
    return D
end
