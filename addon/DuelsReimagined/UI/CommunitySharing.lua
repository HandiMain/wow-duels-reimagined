local _,ns=...
local Share,S,C,W=ns.CommunitySharing,ns.Style,ns.Style.color,ns.Widgets
local modal,dialog,heading,summary,formatButtons,choiceButtons,intro,preview,scroll,hint,copy,chat
local source,format,key,rendered,updating
local rehearsal
local lengthLabel
local L=ns.Localization and ns.Localization.Text or function(v)return v end
local formats={{key="chat",label="In-game"},{key="short",label="Short"},{key="discord",label="Discord"},{key="addon",label="Addon"}}
local function At(f,p,x,y,w,h)
    f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(w,h)
end
local function Text(p,s,size,color,x,y,w,h)
    local t=S.Text(p,L(s),size,color);At(t,p,x,y,w,h);t:SetJustifyH("LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(true);return t
end
local function Button(p,label,x,y,w,h,primary)
    local b=S.Action(p,L(label),"footer",{plate=primary and "hall" or "dark",text=C.pale,edge=C.goldDim,hover=C.gold,tooltip=false})
    At(b,p,x,y,w,h);return b
end
local function Selected(b,selected)
    if b.plate and b.plate.SetStyle then b.plate:SetStyle(selected and "gold" or "dark") end
    b.label:SetTextColor(unpack(selected and C.pale or C.text))
end
local function Read()
    if not source then return nil end
    local ok,m=pcall(source)
    if ok and type(m)=="table" and type(m.options)=="table" and #m.options>0 then return m end
end
local function SetPreview(text)
    text=text or ""
    if rendered==text then return end
    rendered=text;updating=true
    preview:SetText(text)
    local n=0
    for line in (text.."\n"):gmatch("(.-)\n") do n=n+math.max(1,math.ceil(#line/54)) end
    preview:SetHeight(math.max(168,n*19+20))
    scroll:SetVerticalScroll(0)
    updating=false
end
local function Refresh()
    local m=Read()
    if not m then
        heading:SetText(L("Sharing unavailable"));summary:SetText(L("The tournament is no longer available."))
        for _,b in ipairs(choiceButtons) do b:Hide() end
        for _,b in ipairs(formatButtons) do b:Hide() end
        SetPreview("");lengthLabel:SetText("");copy:Disable();chat:Disable();hint:SetText(L("Close this window and select a current event."));return nil
    end
    if not Share.HasChoice(m,key) then key=m.options[1].key end
    if m.kind=="addon" and format=="addon" then format="chat" end
    rehearsal=m.rehearsal==true
    heading:SetText(L(rehearsal and "SIMULATED · Invitation Preview" or m.kind=="addon" and "Share Duels Reimagined" or "Share Tournament"))
    local detail=m.name
    if m.kind=="event" then detail=detail.."  -  "..m.community.."\n"..(m.localStart and m.localStart.." (local time)" or m.utc)
        if m.reported then detail=detail.."  -  Organizer-reported" end
    else detail=L("Introduce your friends to the dueling community.") end
    summary:SetText(detail)
    for i,b in ipairs(formatButtons) do
        b:SetShown(i<4 or m.kind=="event");Selected(b,formats[i].key==format)
    end
    for i,b in ipairs(choiceButtons) do
        local choice=m.options[i]
        b:SetShown(choice~=nil and m.kind=="event")
        if choice then b.label:SetText(L(choice.label));Selected(b,key==choice.key) end
    end
    local text,shortened=Share.Build(m,key,format,intro:GetText())
    SetPreview(text)
    lengthLabel:SetText(text and (format=="discord" and "Discord • scroll to read" or #text.." / "..Share.CHAT_BYTES.." bytes") or "")
    local canChat=text~=nil and format~="discord"
    local available,why=Share.ChatAvailable()
    -- A draft can close without a composer event. Recheck at the actual click,
    -- rather than leaving a valid format permanently disabled.
    copy:SetEnabled(text~=nil and not rehearsal);chat:SetEnabled(canChat and not rehearsal)
    local note=rehearsal and L("SIMULATED event. Preview only; copying and sending are disabled.") or not text and L("The message cannot fit safely. Choose Discord or shorten the introduction.") or
        shortened and L("Shortened to fit chat. Review before sharing.") or
        format=="discord" and L("Copy with Ctrl+C; Discord renders the formatting and emoji.") or
        not available and L(why or "Native chat is unavailable; use Copy.") or L("Choose your channel or recipient in Blizzard chat. Enter sends.")
    hint:SetText(note)
    return text
end
local function Fit()
    if not modal or not modal:IsShown() then return end
    local frame=ns.Window.frame
    local w,h=frame:GetWidth(),frame:GetHeight()
    if w and h and w>40 and h>40 then dialog:SetScale(math.min(1,(w-32)/570,(h-32)/470)) end
end
function Share.Close()
    if modal and modal:IsShown() then modal:Hide() end
end
function Share.RefreshIfOpen()
    if modal and modal:IsVisible() then Refresh() end
end
local function VerifyDisplayed()
    local before=rendered
    local fresh=Refresh()
    if not fresh then return nil end
    if fresh~=before then hint:SetText(L("Event details changed. Review the updated message, then try again."));return nil end
    return fresh
end
local function Build()
    local frame=ns.Window.frame
    modal=CreateFrame("Frame","DuelsReimaginedSharingPopup",frame)
    modal:SetAllPoints(frame);modal:SetFrameLevel(frame:GetFrameLevel()+66);modal:EnableMouse(true)
    S.Fill(modal,{.015,.019,.025,.79})
    dialog=CreateFrame("Frame",nil,modal);dialog:SetSize(570,470);dialog:SetPoint("CENTER",frame,"CENTER")
    dialog:SetFrameLevel(modal:GetFrameLevel()+1);dialog:EnableMouse(true)
    S.Fill(dialog,C.nav);S.Border(dialog,C.goldDim)
    local emblem=dialog:CreateTexture(nil,"ARTWORK")
    emblem:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DuelsDRIcon.png")
    At(emblem,dialog,20,11,34,34);ns.Chrome.Sharp(emblem)
    heading=Text(dialog,"Share Tournament",23,C.pale,62,12,438,32)
    local close=Button(dialog,"X",518,13,34,28);close:SetScript("OnClick",Share.Close)
    summary=Text(dialog,"",13,C.muted,20,48,530,43)
    formatButtons={}
    for i,v in ipairs(formats) do
        local f=v.key
        local b=Button(dialog,v.label,20+(i-1)*134,99,128,31)
        b:SetScript("OnClick",function()format=f;Refresh()end);formatButtons[i]=b
    end
    choiceButtons={}
    for i=1,3 do
        local index=i
        local b=Button(dialog,"",20+(i-1)*178,137,172,29)
        b:SetScript("OnClick",function()
            local m=Read();local choice=m and m.options[index]
            if choice then key=choice.key;Refresh() end
        end)
        choiceButtons[i]=b
    end
    Text(dialog,"Optional introduction",12,C.muted,20,173,530,18)
    intro=CreateFrame("EditBox",nil,dialog);At(intro,dialog,20,193,530,29)
    intro:SetAutoFocus(false);intro:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"")
    S.BindFont(intro,13);intro:SetTextColor(unpack(C.text));intro:SetTextInsets(7,7,0,0);intro:SetMaxLetters(80)
    S.Fill(intro,C.body);S.Border(intro,C.goldDim)
    intro:SetScript("OnTextChanged",function(_,user)if user and not updating then Refresh()end end)
    intro:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    intro:SetScript("OnEscapePressed",Share.Close)
    Text(dialog,"Invitation preview",12,C.muted,20,226,260,18)
    lengthLabel=Text(dialog,"",11,C.muted,290,226,260,18);lengthLabel:SetJustifyH("RIGHT")
    local housing=CreateFrame("Frame",nil,dialog);At(housing,dialog,20,248,530,151)
    S.Fill(housing,C.body);S.Border(housing,C.goldDim)
    scroll=CreateFrame("ScrollFrame",nil,housing);At(scroll,housing,6,5,518,141);scroll:EnableMouseWheel(true)
    preview=CreateFrame("EditBox",nil,scroll);preview:SetSize(516,168);preview:SetMultiLine(true);preview:SetAutoFocus(false)
    preview:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"");S.BindFont(preview,13)
    preview:SetTextColor(unpack(C.text));preview:SetTextInsets(5,5,5,5);preview:SetJustifyH("LEFT")
    scroll:SetScrollChild(preview)
    scroll:SetScript("OnMouseWheel",function(self,d)
        self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*36)))
    end)
    preview:SetScript("OnTextChanged",function(self,user)
        if user and not updating and self:GetText()~=rendered then updating=true;self:SetText(rendered or "");updating=false end
    end)
    preview:SetScript("OnEditFocusGained",function(self)if rehearsal then self:ClearFocus() else self:HighlightText() end end)
    preview:SetScript("OnEscapePressed",Share.Close)
    preview:SetScript("OnEnterPressed",function(self)self:ClearFocus()end)
    hint=Text(dialog,"",11,C.muted,20,401,530,24)
    copy=Button(dialog,"Select to Copy",20,430,258,32)
    chat=Button(dialog,"Open in Chat",292,430,258,32,true)
    copy:SetScript("OnClick",function()
        if rehearsal or not VerifyDisplayed() then return end
        intro:ClearFocus();preview:SetFocus();preview:HighlightText()
        hint:SetText(L("Text selected. Press Ctrl+C (Cmd+C on Mac)."))
    end)
    chat:SetScript("OnClick",function()
        local text=VerifyDisplayed()
        if rehearsal or not text or format=="discord" then return end
        intro:ClearFocus();preview:ClearFocus()
        local ok,why=Share.OpenChat(text)
        if ok then Share.Close() else hint:SetText(L(why or "Native chat unavailable.")) end
    end)
    modal:SetScript("OnMouseDown",Share.Close)
    modal:SetScript("OnEvent",Share.Close)
    modal:SetScript("OnHide",function()
        modal:UnregisterEvent("PLAYER_REGEN_DISABLED")
        intro:ClearFocus();preview:ClearFocus();source=nil;key=nil;rendered=nil;rehearsal=nil
        updating=true;intro:SetText("");preview:SetText("");updating=false
    end)
    modal:Hide()
    frame:HookScript("OnHide",Share.Close)
    frame:HookScript("OnSizeChanged",Fit)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedSharingPopup") end
end
function Share.Open(resolver)
    local readable,combat=ns.RuntimeSafety.ReadFive(InCombatLockdown)
    if not readable or combat~=false or ns.EditMode and ns.EditMode.IsActive() then return false end
    if not ns.Window.frame:IsShown() or ns.Header and ns.Header.IsFolded and ns.Header.IsFolded() then return false end
    if type(resolver)~="function" then return false end
    local ok,m=pcall(resolver);if not ok or type(m)~="table" or not m.options or not m.options[1] then return false end
    if not modal then Build() end
    Share.Close()
    if ns.Footer and ns.Footer.ClosePopup then ns.Footer.ClosePopup() end
    W.CloseChoices();ns.Tooltips.Hide(nil,true)
    source=resolver;format="chat";key=m.options[1].key
    modal:Show();modal:RegisterEvent("PLAYER_REGEN_DISABLED")
    Fit();Refresh();return true
end
function Share.OpenAddon() return Share.Open(Share.Addon) end
