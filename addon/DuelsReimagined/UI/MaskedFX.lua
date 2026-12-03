local _,ns=...
-- A bounded cosmetic sweep over the existing emblem alpha silhouette.
-- Motion owns timing; unsupported mask/gradient APIs leave the art static.
local F={};ns.MaskedFX=F
local M=ns.Motion
local function Reduced()
    return ns.Settings and ns.Settings.Get("reduceMotion")==true
end
function F.Rank(frame,art,atlas,hoverOnly,hoverOwner)
    if not frame.CreateMaskTexture or not CreateColor or not M then return end
    local left,right,mask
    local ok=pcall(function()
        mask=frame:CreateMaskTexture()
        mask:SetTexture(atlas,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(art)
        left=frame:CreateTexture(nil,"ARTWORK",nil,2)
        right=frame:CreateTexture(nil,"ARTWORK",nil,2)
        for _,t in ipairs({left,right}) do
            t:Hide()
            t:SetColorTexture(1,1,1,1)
            t:SetBlendMode("ADD")
            t:AddMaskTexture(mask)
        end
        local clear=CreateColor(1,.86,.54,0)
        local lit=CreateColor(1,.86,.54,1)
        left:SetGradient("HORIZONTAL",clear,lit)
        right:SetGradient("HORIZONTAL",lit,clear)
        mask:SetTexCoord(0,1/8,0,.5)
    end)
    if not ok then
        if left then left:Hide() end
        if right then right:Hide() end
        return
    end
    local slot,running
    local key={}
    local function Stop()
        M.Stop(key);running=false
        left:Hide();right:Hide()
    end
    local function Draw(_,p)
        if p>=1 or Reduced() or not frame:IsVisible() then Stop();return end
        local w,h=frame:GetWidth(),frame:GetHeight()
        if w<1 or h<1 then Stop();return end
        -- Keep the whole strip inside the selected atlas cell, even at
        -- either end of the sweep. The shared mask clips its silhouette.
        local half=w*.15
        local x=(w-2*half)*p
        left:ClearAllPoints()
        left:SetPoint("TOPLEFT",frame,"TOPLEFT",x,0)
        left:SetSize(half,h)
        right:ClearAllPoints()
        right:SetPoint("TOPLEFT",left,"TOPRIGHT",0,0)
        right:SetSize(half,h)
        local alpha=(slot==0 and .17 or .30)*math.sin(math.pi*p)
        left:SetAlpha(alpha);right:SetAlpha(alpha)
        left:Show();right:Show()
    end
    local function Play()
        if slot==nil or running or Reduced() or not frame:IsVisible() then return end
        running=true
        Draw(key,0)
        if running then M.Value(key,0,1,.85,Draw) end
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
