local _,ns=...
-- Unprotected visuals are owned by the HUD. Protected spell hitboxes are
-- independent UIParent children, anchored to UIParent coordinates only.
local U={};ns.PreparationUI=U
local P,S,M,Style=ns.DuelPreparation,ns.Settings,ns.Motion,ns.Style
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Fmt(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
-- Only authored sentence templates are translated; native spell names
-- are interpolation arguments, never translation keys or secure attributes.
local function Display(row,field,fallback)
    local p=row.presentation
    if p then
        if field=="title" and p.titleNative then return row.title end
        local key,arg=p[field.."Key"],p[field.."Arg"]
        if key and arg~=nil then
            if p[field.."Authored"] then arg=Tr(arg) end
            return Fmt(key,arg)
        end
    end
    return Tr(row[field] or fallback or "")
end
local panel,heading,summary,advisory
local rows,buttons={},{}
local displayed={}
-- Only one warning may expand; this is transient presentation state.
local openKey
local available=false
local owner,content
local amber={1,.72,.24}
local green={.47,.85,.48}
local spectral="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\SpectralHUD.png"
local function Ribbon(t)
    t:SetTexture(spectral)
    t:SetTexCoord(0,300/512,70/128,106/128)
end
local warningGlow=.20
local resolvedGlow=.32
local function SafeNumber(v)
    if type(issecretvalue)=="function" then local ok,s=pcall(issecretvalue,v);if not ok or s then return end end
    if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end
end
local function CanModify()
    if type(InCombatLockdown)~="function" then return false end
    local ok,v=pcall(InCombatLockdown)
    if not ok or (issecretvalue and issecretvalue(v)) then return false end
    return v==false
end
local function HideButton(b)
    if not b or not CanModify() then return end
    b:SetAttribute("type1",nil);b:SetAttribute("spell",nil);b:SetAttribute("unit",nil);b:Hide()
    b:SetAttribute("item",nil);b:SetAttribute("target-slot",nil)
    b.prepSpell=nil;b.prepUnit=nil
end
-- A visual cue only. The existing secure click target still covers the row.
local function CastCue(row,show)
    if row.cued==show then return end
    row.cued=show
    row.castPlate:SetShown(show)
    row.castText:SetShown(show)
    row.detail:SetShown(not show)
    row.mark:SetShown(not show and not row.resolved and not row.isChoice)
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT",row,"TOPLEFT",36,show and -8 or -2)
    local w=show and 158 or row.isChoice and 225 or 237
    row.title:SetWidth(w)
    if Style.ConstrainText then Style.ConstrainText(row.title,w,16,9) end
end
function U.Disarm()
    available=false
    for _,b in pairs(buttons) do HideButton(b) end
    for _,row in ipairs(rows) do
        CastCue(row,false)
        if row.toggle then row.toggle:Hide() end
    end
end
local function CreateButton(i)
    if not CanModify() or type(RegisterStateDriver)~="function" then return end
    local ok,b=pcall(CreateFrame,"Button",nil,UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
    if not ok or not b then return end
    b:Hide();b:RegisterForClicks("LeftButtonUp","LeftButtonDown")
    b:SetFrameStrata("MEDIUM");b:EnableMouse(true)
    -- Native secure state removes the action and hides the hitbox upon
    -- combat entry. Combat exit never auto-shows stale actions.
    b:SetAttribute("_onstate-prepcombat",[[if newstate == "combat" then
        self:SetAttribute("type1", nil)
        self:Hide()
    end]])
    if not pcall(RegisterStateDriver,b,"prepcombat","[combat] combat; clear") then return end
    local highlight=b:CreateTexture(nil,"HIGHLIGHT")
    highlight:SetAllPoints(b);Ribbon(highlight);highlight:SetVertexColor(1,.77,.34,.15)
    buttons[i]=b
    return b
end
local function Position(b,row)
    local x,y=row:GetCenter()
    x,y=SafeNumber(x),SafeNumber(y)
    local rs,us=SafeNumber(row:GetEffectiveScale()),SafeNumber(UIParent:GetEffectiveScale())
    local w,h=SafeNumber(row:GetWidth()),SafeNumber(row:GetHeight())
    if not x or not y or not rs or not us or us<=0 or not w or not h then return false end
    local ratio=rs/us
    b:SetScale(1);b:ClearAllPoints()
    b:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x*ratio,y*ratio)
    b:SetSize(w*ratio,h*ratio)
    b:SetFrameLevel(row:GetFrameLevel()+5)
    return true
end
function U.Align(settled)
    available=settled==true
    if not CanModify() then return end
    local allow=available and owner and owner:IsShown() and content and content:IsShown() and panel and panel:IsShown()
        and P.IsLive() and S.Get("prepClickCast")==true
    for i,row in ipairs(rows) do
        local v=displayed[i]
        local b=buttons[i]
        local cue=false
        local expandable=allow and v and v.choices and not v.resolved and row:IsShown()
        if row.toggle then row.toggle:SetShown(expandable and true or false) end
        if expandable then
            if v.parts then
                local parts={}
                for _,part in ipairs(v.parts) do
                    parts[#parts+1]=Tr(part.label)..(part.count and " × "..part.count or "")
                end
                row.detail:SetText(#parts>0 and table.concat(parts,"   •   ") or Tr("Choose a poison"))
            else row.detail:SetText(Tr("Choose a spell")) end
        elseif v and v.choices then
            row.detail:SetText(Display(v,"detail","Prepare manually"))
        end
        local valid=allow and v and (v.spell or v.item) and not v.resolved and row:IsShown()
        if valid then
            b=b or CreateButton(i)
            if b and Position(b,row) then
                -- A recycled hitbox can switch between a spell and a carried
                -- poison. Clear the other action and weapon target every time.
                b:SetAttribute("type1",v.item and "item" or "spell")
                b:SetAttribute("item",v.item and "item:"..v.item or nil)
                b:SetAttribute("target-slot",v.slot)
                b:SetAttribute("spell",v.spell)
                b:SetAttribute("unit",v.unit)
                b.prepSpell=v.spell;b.prepUnit=v.unit
                b:Show()
                cue=panel.rowTop==5 and not v.item and not v.category
                local action=v.item and Tr(v.detail) or Tr("Click to cast")
                if not cue then row.detail:SetText(v.category and Tr(v.category).."   •   "..action or action) end
            else
                HideButton(b)
                row.detail:SetText(Display(v,"detail","Prepare manually"))
            end
        else
            HideButton(b)
            if v and v.spell and not v.resolved then row.detail:SetText(Display(v,"detail","Prepare manually")) end
        end
        CastCue(row,cue)
    end
end
local function Text(parent,text,size,color,x,y,w,h,align)
    local t=Style.Text(parent,Tr(text),size,color)
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);t:SetSize(w,h)
    t:SetJustifyH(align or "LEFT");t:SetWordWrap(false)
    return t
end
local function Build(parent)
    panel=CreateFrame("Frame",nil,parent);panel:EnableMouse(false);panel:Hide()
    panel:SetWidth(308)
    local divider=panel:CreateTexture(nil,"ARTWORK")
    divider:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RankReveal\\Bloom.png")
    divider:SetTexCoord(0,1,.48,.52);divider:SetVertexColor(1,.70,.38,.55)
    divider:SetPoint("TOPLEFT",panel,"TOPLEFT",0,0);divider:SetSize(308,1)
    panel.divider=divider
    heading=Text(panel,"Preparation Check",13,Style.color.pale,0,4,308,19,"CENTER")
    summary=Text(panel,"",11,amber,0,24,308,18,"CENTER")
    advisory=Text(panel,"Warnings are advisory. You can still duel.",10,Style.color.muted,0,0,308,16,"CENTER")
end
local function BuildRow(i)
    local f=CreateFrame("Frame",nil,panel)
    f:SetSize(300,33);f:EnableMouse(false);f:Hide()
    local back=f:CreateTexture(nil,"BACKGROUND");back:SetAllPoints(f);Ribbon(back)
    f.back=back
    f.icon=f:CreateTexture(nil,"ARTWORK");f.icon:SetSize(25,25);f.icon:SetPoint("LEFT",f,"LEFT",5,0)
    f.icon:SetTexCoord(.07,.93,.07,.93)
    if f.CreateMaskTexture and f.icon.AddMaskTexture then
        local ok,mask=pcall(function()
            local m=f:CreateMaskTexture()
            m:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelHUDPortraitMask.png","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(f.icon);f.icon:AddMaskTexture(m)
            return m
        end)
        if ok then
            f.mask=mask
            local ring=f:CreateTexture(nil,"OVERLAY")
            ring:SetTexture(spectral);ring:SetTexCoord(3/8,4/8,0,.5)
            ring:SetSize(64,64);ring:SetPoint("CENTER",f.icon,"CENTER",0,0)
        end
    end
    -- Native timer rendering; the model owns the single refresh deadline.
    local ok,cd=pcall(CreateFrame,"Cooldown",nil,f,"CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints(f.icon);cd:EnableMouse(false);cd:SetDrawEdge(false);cd:SetDrawSwipe(false)
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false)end
        cd:Hide();f.cooldown=cd
    end
    -- A separate feathered icon accent; never part of a protected hitbox.
    f.glow=f:CreateTexture(nil,"OVERLAY",nil,2)
    f.glow:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ProfileEffectGlow.tga")
    f.glow:SetBlendMode("ADD");f.glow:SetSize(37,37)
    f.glow:SetPoint("CENTER",f.icon,"CENTER",0,0);f.glow:SetAlpha(0)
    f.title=Text(f,"",12,Style.color.pale,36,2,237,16)
    f.detail=Text(f,"",10,Style.color.muted,36,17,237,13)
    f.mark=Text(f,"!",16,amber,274,3,22,25,"CENTER")
    f.castPlate=f:CreateTexture(nil,"ARTWORK")
    f.castPlate:SetTexture(spectral)
    f.castPlate:SetTexCoord(312/512,408/512,76/128,100/128)
    f.castPlate:SetPoint("TOPRIGHT",f,"TOPRIGHT",-5,-5);f.castPlate:SetSize(96,24)
    f.castText=Text(f,"Click to cast",11,Style.color.pale,201,5,92,23,"CENTER")
    if Style.ConstrainText then Style.ConstrainText(f.castText,92,23,8) end
    f.castText:Hide();f.castPlate:Hide();f.cued=false
    -- A texture, not a Unicode glyph: custom game fonts may lack U+2713.
    f.check=f:CreateTexture(nil,"OVERLAY")
    f.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    f.check:SetVertexColor(unpack(green))
    f.check:SetSize(22,22)
    f.check:SetPoint("CENTER",f.mark,"CENTER",0,0)
    f.check:Hide()
    -- This button only expands UI; casts use existing independently
    -- positioned secure buttons. No protected child/parent link.
    f.toggle=CreateFrame("Button",nil,f)
    f.toggle:SetAllPoints(f);f.toggle:SetFrameLevel(f:GetFrameLevel()+2)
    f.toggle:RegisterForClicks("LeftButtonUp")
    local highlight=f.toggle:CreateTexture(nil,"HIGHLIGHT")
    highlight:SetAllPoints(f.toggle);Ribbon(highlight);highlight:SetVertexColor(1,.77,.34,.15)
    f.toggle:SetScript("OnClick",function()
        if not available or not CanModify() or not P.IsLive() or not S.Get("prepClickCast") or not f.choiceKey then return end
        local key=f.choiceKey
        U.Disarm()
        if openKey==key then openKey=nil else openKey=key end
        if ns.DuelHUD and ns.DuelHUD.PreparationChanged then ns.DuelHUD.PreparationChanged() end
    end)
    f.toggle:Hide()
    rows[i]=f
    return f
end
local function StaticAccent(f)
    f:SetAlpha(1)
    f.glow:SetAlpha(f.resolved and resolvedGlow or warningGlow)
end
local function ResetRow(f)
    M.Stop(f);f:Hide();f:SetAlpha(1);f.glow:SetAlpha(0)
    f.check:Hide();f.mark:Show()
    if f.cooldown then f.cooldown:Hide()end
    f.key=nil;f.resolved=nil;f.expiresAt=nil;f.choiceKey=nil
    if f.toggle then f.toggle:Hide() end
end
local function PaintRow(f,v,i,previous)
    local changed=f.key~=v.key or f.resolved~=v.resolved or f.expiresAt~=v.expiresAt
    local fresh=not previous or previous.resolved~=v.resolved
    f.key,f.resolved,f.expiresAt=v.key,v.resolved,v.expiresAt
    f.isChoice=v.choice
    f.choiceKey=v.choices and not v.resolved and v.key or nil
    f:SetWidth(v.choice and 288 or 300)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",panel,"TOPLEFT",v.choice and 16 or 4,-(panel.rowTop+(i-1)*35))
    f.title:SetWidth(v.choice and 225 or 237)
    f.detail:SetWidth(v.choice and 225 or 237)
    if Style.ConstrainText then
        Style.ConstrainText(f.title,v.choice and 225 or 237,16,9)
        Style.ConstrainText(f.detail,v.choice and 225 or 237,13,8)
    end
    f.mark:ClearAllPoints();f.mark:SetPoint("TOPLEFT",f,"TOPLEFT",v.choice and 262 or 274,-3)
    f.icon:SetTexture(v.icon or 134400)
    if f.cooldown then
        local now=GetTime and SafeNumber(GetTime())
        local deadline=SafeNumber(v.deadline)
        if not v.resolved and now and deadline and deadline>now then
            f.cooldown:SetCooldown(now,deadline-now);f.cooldown:Show()
        else f.cooldown:Hide()end
    end
    f.title:SetText(v.resolved and Tr("Resolved") or Display(v,"title"))
    f.title:SetTextColor(unpack(v.resolved and green or Style.color.pale))
    f.mark:SetText(v.choices and (openKey==v.key and "-" or "+") or "!")
    if v.resolved then f.mark:Hide();f.check:Show()
    elseif v.choice and (v.spell or v.item) then f.mark:Hide();f.check:Hide()
    else f.mark:Show();f.check:Hide() end
    f.detail:SetText(Display(v,v.resolved and "title" or "detail"))
    if v.resolved then f.back:SetVertexColor(.15,.55,.31,.38)
    else f.back:SetVertexColor(.82,.40,.12,.33) end
    f:Show()
    if changed then
        M.Stop(f)
        f.glow:SetVertexColor(unpack(v.resolved and green or amber))
        StaticAccent(f)
        if not S.Get("reduceMotion") then
            if v.resolved then
                -- Keep the visual independent of the immediately disarmed
                -- spell button. Deadline follows the model, even if rows move.
                local remaining=P.ResolvedRemaining(v)
                local function PaintResolved()
                    if S.Get("reduceMotion") then StaticAccent(f);return end
                    local left=P.ResolvedRemaining(v)
                    local entry=math.max(0,math.min(1,(left-1.76)/.24))
                    local fade=math.max(0,math.min(1,left/.35))
                    f.glow:SetAlpha(resolvedGlow+(.56-resolvedGlow)*entry)
                    f:SetAlpha(fade*fade*(3-2*fade))
                end
                PaintResolved()
                if remaining>0 then M.Value(f,0,1,remaining,PaintResolved) end
            elseif fresh then
                f:SetAlpha(.55);f.glow:SetAlpha(.46)
                M.Value(f,0,1,.24,function(_,p)
                    if S.Get("reduceMotion") then StaticAccent(f);return end
                    f:SetAlpha(.55+.45*p)
                    f.glow:SetAlpha(warningGlow+.22*(1-p)+.12*math.sin(math.pi*p))
                end)
            end
        end
    end
end
-- Return extra height to the sole HUD layout owner. Nothing changes the
-- existing challenge/ranking eligibility or countdown/result position.
function U.Layout(root,parent,kind,top,allowed)
    owner,content=root,parent
    P.SetContext(allowed)
    local mode=P.Mode()
    local list,count=P.GetRows()
    local show=allowed and (#list>0 or mode~=nil)
    if not show then U.Hide();return 0 end
    if not panel then Build(parent) end
    U.Disarm()
    panel:ClearAllPoints();panel:SetPoint("TOPLEFT",parent,"TOPLEFT",14,-top)
    -- Revalidate the open group against the live model before displaying
    -- alternatives. Resolution or invalid context closes the entire group.
    local expanded
    if openKey and P.IsLive() and S.Get("prepClickCast")==true then
        for _,v in ipairs(list) do
            if v.key==openKey and v.choices and not v.resolved then expanded=v;break end
        end
    end
    if not expanded then openKey=nil end
    local visible={}
    for _,v in ipairs(list) do
        visible[#visible+1]=v
        if v==expanded then for _,choice in ipairs(v.choices) do visible[#visible+1]=choice end end
    end
    -- One ordinary warning already names the missing buff and its action.
    -- Keep the advisory and never collapse recovery, choices or preview help.
    local single=kind=="selected" and mode~="preview" and mode~="recovery"
        and #visible==1 and (count==1 or visible[1].resolved) and not visible[1].choices
    panel.divider:SetShown(not single)
    heading:SetShown(not single);summary:SetShown(not single)
    panel.rowTop=single and 5 or 45
    local height=panel.rowTop+(single and 24 or 20)+#visible*35
    panel.fullHeight=height;panel:SetHeight(height)
    if panel.SetClipsChildren then panel:SetClipsChildren(false) end
    heading:SetText(Tr(mode=="recovery" and "Duel Recovery" or "Duel Readiness"))
    summary:SetText(count>0 and Fmt(count==1 and "%d readiness warning" or "%d readiness warnings",count)
        or Tr(#list>0 and "Preparation updated" or "No readable warnings detected"))
    summary:SetTextColor(unpack(count>0 and amber or green))
    advisory:ClearAllPoints();advisory:SetPoint("TOPLEFT",panel,"TOPLEFT",0,-(height-17))
    advisory:SetText(mode=="preview" and "" or Tr("Warnings are advisory. You can still duel."))
    local previous={}
    for _,v in ipairs(displayed) do previous[v.key]=v end
    displayed=visible
    for i,v in ipairs(visible) do PaintRow(rows[i] or BuildRow(i),v,i,previous[v.key]) end
    for i=#visible+1,#rows do ResetRow(rows[i]) end
    panel:Show()
    return height+5
end
-- Reveal only the changing warning rows while the rest of the HUD stays
-- visible. Secure buttons stay disarmed until Align sees the final height.
function U.Reveal(pixels)
    if not panel or not panel:IsShown() or not panel.SetClipsChildren then return end
    local h=panel.fullHeight
    local partial=pixels and pixels<h
    panel:SetClipsChildren(partial==true)
    panel:SetHeight(partial and math.max(1,pixels) or h)
end
function U.Hide()
    U.Disarm();displayed={};openKey=nil
    if panel then panel:Hide() end
    for _,f in ipairs(rows) do ResetRow(f) end
end
function U.RefreshMotion()
    for _,f in ipairs(rows) do
        M.Stop(f)
        if f:IsShown() then StaticAccent(f) end
    end
end
function U.Stop()
    U.Hide();P.Stop()
end
function U.GetDiagnosticResources()
    local shown=0
    local count=0
    for _,b in pairs(buttons) do count=count+1;if b:IsShown() then shown=shown+1 end end
    return {panels=panel and 1 or 0,rows=#rows,secureButtons=count,armed=shown,expandedChoice=openKey~=nil}
end

P.SetListener(function()if ns.DuelHUD and ns.DuelHUD.PreparationChanged then ns.DuelHUD.PreparationChanged() end end)
