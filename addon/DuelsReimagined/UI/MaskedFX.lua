local _,ns=...
-- A full-size cosmetic reflection clipped to the existing emblem alpha.
-- Motion owns timing; unsupported mask APIs leave the art static.
local F={};ns.MaskedFX=F
local M=ns.Motion
local SHEEN="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RankSheen.tga"
local function Reduced()
    return ns.Settings and ns.Settings.Get("reduceMotion")==true
end
function F.Rank(frame,art,atlas,hoverOnly,hoverOwner)
    if not frame.CreateMaskTexture or not M then return end
    local sheen,mask
    local ok=pcall(function()
        mask=frame:CreateMaskTexture()
        mask:SetTexture(atlas,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(art)
        sheen=frame:CreateTexture(nil,"ARTWORK",nil,2)
        sheen:Hide()
        sheen:SetTexture(SHEEN)
        sheen:SetAllPoints(art)
        sheen:SetBlendMode("ADD")
        sheen:AddMaskTexture(mask)
        mask:SetTexCoord(0,1/8,0,.5)
    end)
    if not ok then
        if sheen then sheen:Hide() end
        return
    end
    local slot,running
    local key={}
    local function Stop()
        M.Stop(key);running=false
        sheen:Hide()
    end
    local function Draw(_,p)
        if p>=1 or Reduced() or not frame:IsVisible() then Stop();return end
        local w,h=frame:GetWidth(),frame:GetHeight()
        if w<1 or h<1 then Stop();return end
        -- Full-size overlay and mask never move relative to one another.
        -- Sample a broad diagonal band traveling across the entire cell.
        local u=.60*(1-p)
        sheen:SetTexCoord(u,u+.40,0,1)
        sheen:SetAlpha((slot==0 and .13 or .23)*math.sin(math.pi*p))
        sheen:Show()
    end
    local function Play()
        if slot==nil or running or Reduced() or not frame:IsVisible() then return end
        running=true
        Draw(key,0)
        if running then M.Value(key,0,1,1.2,Draw) end
    end
    frame:HookScript("OnHide",Stop)
    if not hoverOnly then frame:HookScript("OnShow",Play) end
    if hoverOwner then hoverOwner:HookScript("OnEnter",Play) end
    return {
        Paint=function(nextSlot)
            if slot==nextSlot then return end
            Stop()
            local good=pcall(mask.SetTexCoord,mask,nextSlot/8,(nextSlot+1)/8,0,.5)
            if not good then slot=nil;return end
            slot=nextSlot
            if not hoverOnly then Play() end
        end,
        Stop=Stop,
    }
end
