local _,ns=...
-- Private editor for the existing Studio. No live effect, sound, detector,
-- settings mutation or shared native color-picker ownership while drafting.
local U={};ns.EffectColorUI=U
local S,Style,W=ns.Settings,ns.Style,ns.Widgets
local C=Style.color
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Choices(items)return W.LocalizedChoices and W.LocalizedChoices(items) or items end
local modes={{key="countdown",label="Countdown"},{key="fight",label="FIGHT!"},{key="intro",label="Intro glow"}}
local presets={
    {"Original","default","default"},{"Frost","D7F4FF","459EFF"},{"Fel","D6FF9B","54CF38"},
    {"Arcane","F2D5FF","A25AFF"},{"Blood","FFC6AE","E33B43"},{"Holy","FFFBE8","F6D565"},
}
local function Hex(r,g,b)
    return string.format("%02X%02X%02X",math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
end
local function RGB(h,s,v)
    h=(h%1)*6
    local i=math.floor(h);local f=h-i
    local a,b,c=v*(1-s),v*(1-s*f),v*(1-s*(1-f))
    if i==0 then return v,c,a elseif i==1 then return b,v,a elseif i==2 then return a,v,c
    elseif i==3 then return a,b,v elseif i==4 then return c,a,v else return v,a,b end
end
local function HSV(r,g,b)
    local hi,lo=math.max(r,g,b),math.min(r,g,b)
    local d=hi-lo;local h=0
    if d>0 then
        if hi==r then h=((g-b)/d)%6 elseif hi==g then h=(b-r)/d+2 else h=(r-g)/d+4 end
    end
    return h/6,hi>0 and d/hi or 0,hi
end
local function Clamp(v)return math.max(0,math.min(1,v))end
-- Fine tuning and the square edit the same HSV color, not new saved fields.
function U.ComposeColor(h,s,v)
    return Hex(RGB(Clamp(h),Clamp(s),Clamp(v)))
end
function U.ColorComponents(value)
    local rgb=S.EffectRGB(value) or {1,.81,.45}
    return HSV(rgb[1],rgb[2],rgb[3])
end
function U.NewDraft(context)
    local D={original=S.GetEffectColors(context),context=context,scope="countdown",target="letter",compare=false}
    D.value=S.ValidateEffectColors(D.original)
    function D.Palette()return D.value.palettes[D.value.shared and "all" or D.scope]end
    function D.Target()
        if D.scope=="intro" and not D.Palette().linked then return "glow" end
        return D.Palette().linked and "letter" or D.target
    end
    function D.SetColor(value)
        local h=S.EffectHex(value)
        if not h then return false end
        local p=D.Palette();p[D.Target()]=h
        if p.linked then p.glow=p.letter end
        D.compare=false
        return true
    end
    function D.SetShared(on)
        if D.value.shared==on then return end
        if not on then
            local p=D.value.palettes.all
            for _,k in ipairs({"countdown","fight","intro"})do
                D.value.palettes[k]={letter=p.letter,glow=p.glow,linked=p.linked,intensity=p.intensity}
            end
        else
            local p=D.Palette()
            D.value.palettes.all={letter=p.letter,glow=p.glow,linked=p.linked,intensity=p.intensity}
        end
        D.value.shared=on;D.compare=false
    end
    function D.Preset(i)
        local x=presets[i];if not x then return end
        local p=D.Palette()
        p.letter,p.glow,p.linked=x[2],x[3],i==1
        if i==1 then p.intensity=100 end
        D.compare=false
    end
    function D.Pin(value)
        local h=S.EffectHex(value)
        if not h then return false end
        local list=D.value.favorites
        for i=#list,1,-1 do if list[i]==h then table.remove(list,i);return true end end
        table.insert(list,1,h);while #list>4 do table.remove(list)end
        return true
    end
    function D.Apply()
        local p=D.value;local list=p.recent
        for _,k in ipairs({"all","countdown","fight","intro"})do
            local row=p.palettes[k];local old=D.original.palettes[k]
            if p.shared and k=="all" or not p.shared and k~="all" then
                for _,field in ipairs({"letter","glow"})do
                    local h=S.EffectHex(row[field])
                    if h and row[field]~=old[field] then
                        for i=#list,1,-1 do if list[i]==h then table.remove(list,i)end end
                        table.insert(list,1,h)
                    end
                end
            end
        end
        while #list>6 do table.remove(list)end
        return S.SaveEffectColors(p,D.context)
    end
    function D.Preview()return S.ValidateEffectColors(D.compare and D.original or D.value)end
    -- Each Studio page edits only its own independently saved palettes.
    -- Convert a legacy linked palette into identical independent swatches
    -- inside the draft; Cancel still leaves storage untouched.
    if context then D.SetShared(false) end
    return D
end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Gradient(t,axis,r1,g1,b1,a1,r2,g2,b2,a2)
    if t.SetGradient and CreateColor then
        local ok=pcall(t.SetGradient,t,axis,CreateColor(r1,g1,b1,a1),CreateColor(r2,g2,b2,a2))
        if ok then return true end
    end
    if t.SetGradientAlpha then
        local ok=pcall(t.SetGradientAlpha,t,axis,r1,g1,b1,a1,r2,g2,b2,a2)
        if ok then return true end
    end
    return false
end
-- Dedicated Effect Colors button art. Only this inspector uses these plates;
-- the shared font, input feedback, audio and tooltip machinery stays intact.
local BUTTON_ART="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\EffectColorButtons.tga"
local function ButtonPlate(button,layer,slot)
    local host=CreateFrame("Frame",nil,button)
    host:SetAllPoints(button);host:EnableMouse(false)
    host:SetFrameLevel(button:GetFrameLevel())
    local parts={}
    local xs,ys={0,8,56,64},{0,8,24,32}
    local function Paint(index)
        local ox,oy=(index%2)*64,math.floor(index/2)*32
        for row=1,3 do for col=1,3 do
            local t=parts[(row-1)*3+col]
            t:SetTexCoord((ox+xs[col]+.5)/128,(ox+xs[col+1]-.5)/128,
                (oy+ys[row]+.5)/128,(oy+ys[row+1]-.5)/128)
        end end
    end
    for i=1,9 do
        local t=host:CreateTexture(nil,layer,nil,0);t:SetTexture(BUTTON_ART)
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
        if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
        parts[i]=t
    end
    local function Fit()
        local w,h=button:GetWidth(),button:GetHeight()
        local c=math.min(8,w/2,h/2)
        local widths,heights={c,math.max(0,w-2*c),c},{c,math.max(0,h-2*c),c}
        local y=0
        for row=1,3 do
            local x=0
            for col=1,3 do
                local t=parts[(row-1)*3+col]
                t:ClearAllPoints();t:SetPoint("TOPLEFT",host,"TOPLEFT",x,-y)
                t:SetSize(math.max(.01,widths[col]),math.max(.01,heights[row]))
                t:SetShown(widths[col]>0 and heights[row]>0)
                x=x+widths[col]
            end
            y=y+heights[row]
        end
    end
    button:HookScript("OnSizeChanged",Fit)
    Paint(slot);Fit()
    host.Paint=Paint
    return host
end
local function PickerButton(parent,source,opts)
    opts=opts or {}
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(100,30);b:RegisterForClicks("LeftButtonUp")
    local face=ButtonPlate(b,"BACKGROUND",opts.primary and 2 or 0)
    local hover=ButtonPlate(b,"BACKGROUND",4);hover:SetAlpha(0)
    local flash=ButtonPlate(b,"BORDER",5);flash:SetAlpha(0)
    local label=Style.Text(b,Tr(source),opts.fontSize or 13,C.pale)
    b.label=label
    local place=Style.ConstrainButtonLabel(b,label,opts.left or 7,opts.right or 7,9,true)
    label:SetJustifyH("CENTER")
    if ns.Localization and source~="" then ns.Localization.Bind(label,source) end
    local selected=false
    local function Paint()
        face.Paint(not b:IsEnabled() and 3 or (selected and 1 or (opts.primary and 2 or 0)))
        label:SetAlpha(b:IsEnabled() and 1 or .42)
    end
    function b:SetPickerSelected(on)selected=on==true;Paint()end
    b:SetScript("OnEnter",function(self)
        if self:IsEnabled() then ns.Motion.Fade(hover,.50,.12) end
    end)
    b:SetScript("OnLeave",function()ns.Motion.Fade(hover,0,.12);place(0)end)
    b:SetScript("OnMouseDown",function(self,mouse)
        if mouse=="LeftButton" and self:IsEnabled() then place(S.Get("reduceMotion") and 0 or -1) end
    end)
    b:SetScript("OnMouseUp",function()place(0)end)
    b:HookScript("OnEnable",Paint)
    b:HookScript("OnDisable",function()Paint();place(0);ns.Motion.Stop(hover,0);ns.Motion.Stop(flash,0)end)
    b:HookScript("OnHide",function()place(0);ns.Motion.Stop(hover,0);ns.Motion.Stop(flash,0)end)
    W.PressFeedback(b,hover,{hoverAlpha=.50,downHover=.30,downAlpha=.7,clickAlpha=.4,
        flashFactory=function()return flash end})
    if ns.Tooltips and source~="" then
        ns.Tooltips.Bind(b,{title=function()return label:GetText() end})
    end
    Paint()
    return b
end
function U.Create(parent,changed,closed,canEdit)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    -- The Options card is the only outer frame/header owner.
    local header=CreateFrame("Frame",nil,f)
    header:SetPoint("TOPLEFT",f,"TOPLEFT",1,-1);header:SetPoint("TOPRIGHT",f,"TOPRIGHT",-1,-1);header:SetHeight(34)
    Style.CommandCardSkin(f,header)
    local function Label(parent,source,size,color)
        local text=Style.Text(parent,Tr(source),size,color)
        if ns.Localization then ns.Localization.Bind(text,source) end
        return text
    end
    local icon=Style.CategoryGlyph(header,0,26,false)
    icon:SetPoint("LEFT",header,"LEFT",10,0)
    local title=Label(header,"Effect Colors",18,C.pale)
    title:SetPoint("LEFT",icon,"RIGHT",6,0)
    title:SetPoint("RIGHT",header,"RIGHT",-10,0)
    title:SetJustifyH("LEFT")
    local scroll=CreateFrame("ScrollFrame",nil,f);scroll:EnableMouseWheel(true)
    local body=CreateFrame("Frame",nil,scroll);body:SetSize(1,1);scroll:SetScrollChild(body)
    local bar=W.ScrollBar(scroll,function()return scroll:GetHeight(),body:GetHeight(),scroll:GetVerticalScroll()end,function(v)scroll:SetVerticalScroll(v)end,{command=true})
    local function ClampScroll()
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScroll(),body:GetHeight()-scroll:GetHeight())))
        bar:Refresh()
    end
    scroll:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    scroll:SetScript("OnMouseWheel",function(_,d)scroll:SetVerticalScroll(math.max(0,math.min(body:GetHeight()-scroll:GetHeight(),scroll:GetVerticalScroll()-d*40)));bar:Refresh();W.CloseChoices()end)
    local draft,preview,updating
    local scope,link,intensity,hue,saturation,brightness,hex,apply,cancel,reset,compare
    local swatches,presetButtons,recents,favorites={},{},{},{}
    local function Section(source,slot)
        local card=CreateFrame("Frame",nil,body)
        local band=CreateFrame("Frame",nil,card)
        band:SetPoint("TOPLEFT",card,"TOPLEFT",1,-1);band:SetPoint("TOPRIGHT",card,"TOPRIGHT",-1,-1);band:SetHeight(28)
        Style.CommandCardSkin(card,band)
        local glyph=Style.CategoryGlyph(band,slot,21,false)
        glyph:SetPoint("LEFT",band,"LEFT",8,0)
        local heading=Label(band,source,14,C.pale)
        heading:SetPoint("LEFT",glyph,"RIGHT",5,0);heading:SetPoint("RIGHT",band,"RIGHT",-8,0)
        heading:SetJustifyH("LEFT")
        return card
    end
    local presetCard=Section("Color presets",0)
    local channelCard=Section("Channel selection",3)
    local colorCard=Section("Main color",0)
    local tuningCard=Section("Fine tuning",1)
    local savedCard=Section("Saved swatches",2)
    local note=Style.Text(body,"",11,C.muted);note:SetWordWrap(true)
    local recentTitle=Label(savedCard,"Recent colors",12,C.gold)
    local favoriteTitle=Label(savedCard,"Favorites",12,C.gold)
    -- Separate the interactive pad from its frame, leaving no colored
    -- pixels outside the rounded border. The existing gradient fallback stays.
    local squareFrame=CreateFrame("Frame",nil,colorCard)
    Style.Plate(squareFrame,"studioControl",{corner=6,center=false,layer="OVERLAY"})
    local square=CreateFrame("Frame",nil,squareFrame);square:EnableMouse(true)
    square:SetPoint("TOPLEFT",squareFrame,"TOPLEFT",4,-4);square:SetPoint("BOTTOMRIGHT",squareFrame,"BOTTOMRIGHT",-4,4)
    local fill=square:CreateTexture(nil,"BACKGROUND");fill:SetAllPoints(square)
    local white=square:CreateTexture(nil,"ARTWORK",nil,0);white:SetAllPoints(square);white:SetColorTexture(1,1,1,1)
    local black=square:CreateTexture(nil,"ARTWORK",nil,1);black:SetAllPoints(square);black:SetColorTexture(0,0,0,1)
    local squareOK=Gradient(white,"HORIZONTAL",1,1,1,1,1,1,1,0) and Gradient(black,"VERTICAL",0,0,0,1,0,0,0,0)
    local marker=CreateFrame("Frame",nil,square);marker:SetSize(12,12);marker:EnableMouse(false)
    for _,spec in ipairs({{"TOP",1,5,0,0},{"BOTTOM",1,5,0,0},{"LEFT",5,1,0,0},{"RIGHT",5,1,0,0}})do
        local shadow=marker:CreateTexture(nil,"OVERLAY",nil,1)
        shadow:SetColorTexture(0,0,0,.9);shadow:SetSize(spec[2]+2,spec[3]+2);shadow:SetPoint(spec[1],marker,spec[1],0,0)
        local line=marker:CreateTexture(nil,"OVERLAY",nil,2)
        line:SetColorTexture(1,1,1,1);line:SetSize(spec[2],spec[3]);line:SetPoint(spec[1],marker,spec[1],0,0)
    end
    local H,Sat,Val=0,0,1
    local function Current()
        if not draft then return nil end
        return draft.Palette()[draft.Target()]
    end
    local Refresh
    local function Notify()
        if not draft then return end
        preview=draft.Preview();changed(preview,draft.scope)
    end
    local function SetColor(value)
        if not draft or not canEdit() or not draft.SetColor(value) then return end
        Refresh(true);Notify()
    end
    local function SetHSV(h,s,v)
        if not draft or updating or not canEdit() then return end
        h,s,v=Clamp(h),Clamp(s),Clamp(v)
        if H==h and Sat==s and Val==v and not draft.compare then return end
        H,Sat,Val=h,s,v
        if not draft.SetColor(U.ComposeColor(H,Sat,Val)) then return end
        -- Preserve the exact cursor/slider values, including hue at black
        -- or zero saturation, instead of round-tripping through 8-bit hex.
        Refresh(true,true);Notify()
    end
    local function Pick()
        if not draft or not squareOK or not canEdit() then return end
        local ok,x,y=pcall(GetCursorPosition)
        if not ok or type(x)~="number" or type(y)~="number" then return end
        local sc,left,bottom=square:GetEffectiveScale(),square:GetLeft(),square:GetBottom()
        if not sc or sc<=0 or not left or not bottom or square:GetWidth()<=0 or square:GetHeight()<=0 then return end
        SetHSV(H,(x/sc-left)/square:GetWidth(),(y/sc-bottom)/square:GetHeight())
    end
    local function StopPick()square:SetScript("OnUpdate",nil)end
    square:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" or not squareOK or not canEdit() then return end
        Pick()
        square:SetScript("OnUpdate",function()
            if not draft or not canEdit() or not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then StopPick();return end
            Pick()
        end)
    end)
    square:SetScript("OnMouseUp",function(_,button)if button=="LeftButton" then StopPick();Pick()end end)
    square:HookScript("OnHide",StopPick)
    scope=W.ChoiceRow(body,"Effect","Choose which cosmetic effect to preview.",function(v)
        if draft and canEdit() then draft.scope=v;draft.compare=false;Refresh(true);Notify()end
    end,nil,false)
    link=W.ToggleRow(channelCard,"Link lettering and glow","Use one color for lettering and decorative energy.",function(v)
        if draft and canEdit() then local p=draft.Palette();p.linked=v;if v then p.glow=p.letter end;draft.compare=false;Refresh(true);Notify()end
    end)
    intensity=W.SliderRow(colorCard,"Intensity","Relative strength of decorative light, never above the original.",0,100,5,function(v)
        if draft and canEdit() then draft.Palette().intensity=v;draft.compare=false;Notify()end
    end,nil,function(v)return v.."%"end,true)
    hue=W.SliderRow(colorCard,"Hue","Select a color family, then choose saturation and brightness.",0,359,1,function(v)
        SetHSV(v/360,Sat,Val)
    end,nil,function(v)return tostring(v)end,true)
    saturation=W.SliderRow(tuningCard,"Saturation","Adjust color saturation.",0,100,1,function(v)
        SetHSV(H,v/100,Val)
    end,nil,function(v)return v.."%"end,true)
    brightness=W.SliderRow(tuningCard,"Brightness","Adjust color brightness.",0,100,1,function(v)
        SetHSV(H,Sat,v/100)
    end,nil,function(v)return v.."%"end,true)
    -- Paint only the Hue track. Dragging, thumb, keyboard and wheel still
    -- belong to the existing shared slider.
    local hueSegments={}
    hue.fill:Hide()
    for i=1,6 do
        local t=hue.slider:CreateTexture(nil,"ARTWORK",nil,2)
        local r1,g1,b1=RGB((i-1)/6,1,1)
        local r2,g2,b2=RGB(i/6,1,1)
        t:SetColorTexture(r1,g1,b1,1)
        Gradient(t,"HORIZONTAL",r1,g1,b1,1,r2,g2,b2,1)
        hueSegments[i]=t
    end
    local function FitHueTrack()
        local w=math.max(1,hue.slider:GetWidth())
        for i,t in ipairs(hueSegments)do
            t:ClearAllPoints()
            t:SetPoint("LEFT",hue.slider,"LEFT",(i-1)*w/6,0)
            t:SetSize(w/6,4)
        end
    end
    for _,row in ipairs({scope,link,intensity,hue,saturation,brightness})do
        if W.LocalizeRow then W.LocalizeRow(row) end
        row.optionsDense=true
        if row.UseStudioChrome then row:UseStudioChrome() end
        Style.ResizeText(row.name,13)
    end
    local function Swatch(parent,label)
        local b=PickerButton(parent,label,{fontSize=14,left=30,right=7})
        local t=b:CreateTexture(nil,"ARTWORK");t:SetSize(16,16);t:SetPoint("LEFT",b,"LEFT",8,0)
        t:SetColorTexture(.7,.5,.25,1)
        b.swatch=t
        return b
    end
    for i,field in ipairs({"letter","glow"})do
        local b=Swatch(channelCard,field=="letter" and "Text" or "Glow")
        b:SetScript("OnClick",function()
            if draft and canEdit() then draft.target=field;draft.compare=false;Refresh(true);Notify()end
        end)
        swatches[i]=b
    end
    for i,x in ipairs(presets)do
        local b=PickerButton(presetCard,x[1],{left=20,right=5})
        local chip=b:CreateTexture(nil,"ARTWORK");chip:SetSize(10,10);chip:SetPoint("LEFT",b,"LEFT",6,0)
        local rgb=S.EffectRGB(x[3]) or {1,.71,.3}
        chip:SetColorTexture(rgb[1],rgb[2],rgb[3],1)
        b:SetScript("OnClick",function()if draft and canEdit() then draft.Preset(i);Refresh(true);Notify()end end)
        presetButtons[i]=b
    end
    local hexLabel=Style.Text(colorCard,"HEX",12,C.gold)
    hex=CreateFrame("EditBox",nil,colorCard);hex:SetAutoFocus(false);hex:SetMaxLetters(7)
    hex:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"");Style.BindFont(hex,13)
    hex:SetTextColor(unpack(C.text));hex:SetJustifyH("CENTER")
    Style.Plate(hex,"glassDropdownPanel",{cornerX=14,cornerY=8,layer="BACKGROUND",sublevel=1})
    local invalid=false
    hex:SetScript("OnTextChanged",function(self,userInput)
        if updating or not userInput or not draft then return end
        local h=S.EffectHex(self:GetText())
        invalid=not h
        if h and canEdit() then draft.SetColor(h);Refresh(false);Notify()
        else apply:SetEnabled(false);note:SetText(Tr("Enter six hexadecimal digits.")) end
    end)
    hex:SetScript("OnEnterPressed",function(self)
        if S.EffectHex(self:GetText()) then self:ClearFocus() end
    end)
    hex:SetScript("OnEscapePressed",function(self)self:ClearFocus();Refresh(true)end)
    local function ListButton(list,index)
        local b=PickerButton(savedCard,"")
        local t=b:CreateTexture(nil,"ARTWORK");t:SetPoint("TOPLEFT",b,"TOPLEFT",4,-4);t:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-4,4);b.swatch=t
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(_,button)
            if not draft or not canEdit() then return end
            local h=draft.value[list][index]
            if h and button=="RightButton" and ns.InterfaceAudio then ns.InterfaceAudio.Play("click") end
            if h and button=="RightButton" and list=="favorites" then draft.Pin(h);Refresh(true);Notify()
            elseif h then SetColor(h) end
        end)
        ns.Tooltips.Bind(b,function()
            return {title=Tr(list=="favorites" and "Favorite color" or "Recent color"),
                detail=Tr(list=="favorites" and "Click to use. Right-click to remove." or "Click to reuse this applied color.")}
        end)
        return b
    end
    for i=1,6 do recents[i]=ListButton("recent",i)end
    for i=1,4 do favorites[i]=ListButton("favorites",i)end
    local pin=PickerButton(savedCard,"Pin color")
    pin:SetScript("OnClick",function()if draft and canEdit() then draft.Pin(Current());Refresh(true);Notify()end end)
    compare=PickerButton(savedCard,"Before / after")
    compare:SetScript("OnClick",function()if draft then draft.compare=not draft.compare;Refresh(true);Notify()end end)
    apply=PickerButton(f,"Apply",{primary=true})
    cancel=PickerButton(f,"Cancel")
    reset=PickerButton(f,"Reset")
    local function Close()
        if not draft then if f:IsShown() then f:Hide() end;return end
        StopPick();draft=nil;preview=nil;hex:ClearFocus();W.CloseChoicesFor(scope.control)
        f:Hide();closed()
    end
    function f.Cancel()Close()end
    function f.GetPreview()return preview,draft and draft.scope end
    apply:SetScript("OnClick",function()
        if draft and not invalid and canEdit() and draft.Apply() then Close() end
    end)
    cancel:SetScript("OnClick",Close)
    reset:SetScript("OnClick",function()
        if draft and canEdit() then draft.Preset(1);Refresh(true);Notify()end
    end)
    local function PaintList(list,data)
        for i,b in ipairs(list)do
            local rgb=S.EffectRGB(data[i])
            b:SetEnabled(rgb~=nil);b.swatch:SetShown(rgb~=nil)
            if rgb then b.swatch:SetColorTexture(rgb[1],rgb[2],rgb[3],1)end
        end
    end
    Refresh=function(rewrite,keepHSV)
        if not draft then return end
        updating=true
        local p=draft.Palette()
        local value=Current()
        if not keepHSV then
            local h,sat,val=U.ColorComponents(value)
            if sat>0 and val>0 then H=h end
            Sat,Val=sat,val
        end
        local r,g,b=RGB(H,1,1);fill:SetColorTexture(r,g,b,1)
        marker:ClearAllPoints();marker:SetPoint("CENTER",square,"BOTTOMLEFT",Sat*square:GetWidth(),Val*square:GetHeight())
        if rewrite then hex:SetText(value=="default" and "Default" or value);invalid=false end
        scope:SetChoices(Choices(draft.context=="countdown" and {modes[1],modes[2]} or modes),draft.scope);link:SetChecked(p.linked)
        if not intensity:IsDragging() then intensity:SetValue(p.intensity)end
        if not hue:IsDragging() then hue:SetValue(math.min(359,math.floor(H*360+.5)))end
        if not saturation:IsDragging() then saturation:SetValue(math.floor(Sat*100+.5))end
        if not brightness:IsDragging() then brightness:SetValue(math.floor(Val*100+.5))end
        for i,b in ipairs(presetButtons)do
            local x=presets[i]
            b:SetPickerSelected(p.letter==x[2] and p.glow==x[3])
        end
        for i,b in ipairs(swatches)do
            local field=i==1 and "letter" or "glow";local col=S.EffectRGB(p[field]) or {1,.81,.45}
            b.swatch:SetColorTexture(col[1],col[2],col[3],1)
            b:SetEnabled(draft.scope=="intro" and (p.linked and i==1 or not p.linked and i==2) or draft.scope~="intro" and (not p.linked or i==1))
            b:SetPickerSelected(field==draft.Target())
        end
        PaintList(recents,draft.value.recent);PaintList(favorites,draft.value.favorites)
        local pinned=false;for _,h in ipairs(draft.value.favorites)do if h==value then pinned=true end end
        pin.label:SetText(Tr(pinned and "Unpin color" or "Pin color"));pin:SetEnabled(S.EffectHex(value)~=nil)
        compare:SetPickerSelected(draft.compare)
        note:SetText(Tr(draft.compare and "Previously applied colors · select before/after again to compare." or
            (invalid and "Enter six hexadecimal digits." or "Sample only. Very dark text is brightened for readability.")))
        apply:SetEnabled(not invalid and canEdit())
        updating=false
    end
    function f.Open(context)
        if not canEdit() then return false end
        draft=U.NewDraft(context);invalid=false;H,Sat,Val=0,0,1
        f:Show();scroll:SetVerticalScroll(0);f.Layout();Refresh(true);Notify();return true
    end
    function f.Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=1 or h<=1 then return end
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT",f,"TOPLEFT",8,-43);scroll:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-19,46)
        local width=math.max(1,w-27);body:SetWidth(width)
        local y=3
        local pad,gap=8,7
        local inner=math.max(1,width-2*pad)
        local function Row(r,parent,x,top,rw)
            At(r,parent,x,top,rw,32);r:LayoutForWidth(rw,true,true)
            if r.slider then
                local sw=math.min(220,math.floor(rw*.36))
                r.name:ClearAllPoints()
                r.name:SetWordWrap(true)
                if rw<200 then
                    r.name:SetPoint("TOPLEFT",r,"TOPLEFT",1,-4)
                    r.name:SetWidth(math.max(1,rw-4));r.name:SetHeight(0)
                    local labelH=math.max(17,math.ceil(r.name:GetStringHeight() or 0))
                    r.name:SetHeight(labelH);r:SetHeight(labelH+30)
                    r.slider:ClearAllPoints();r.slider:SetWidth(math.max(1,rw-60))
                    r.slider:SetPoint("BOTTOMRIGHT",r,"BOTTOMRIGHT",-55,0)
                else
                    r.name:SetPoint("LEFT",r,"LEFT",1,0)
                    r.name:SetWidth(math.max(1,rw-sw-62));r.name:SetHeight(0)
                    r:SetHeight(math.max(32,math.ceil(r.name:GetStringHeight() or 0)+8))
                    r.slider:SetWidth(sw)
                end
            elseif r==link then
                r.name:SetWordWrap(true);r.name:SetHeight(0)
                r:SetHeight(math.max(32,math.ceil(r.name:GetStringHeight() or 0)+12))
            elseif r==scope and rw<260 and r.LayoutInspector then
                r:LayoutInspector(rw)
            end
            return top+r:GetHeight()+3
        end
        local function Begin(card)
            At(card,body,0,y,width,40)
            return 35
        end
        local function Finish(card,top)
            card:SetHeight(top+pad);y=y+card:GetHeight()+gap
        end
        y=Row(scope,body,1,y,width-2)+2

        local top=Begin(presetCard)
        local columns=inner>=252 and 3 or 2
        local pw=(inner-(columns-1)*4)/columns
        for i,b in ipairs(presetButtons)do
            At(b,presetCard,pad+((i-1)%columns)*(pw+4),top+math.floor((i-1)/columns)*31,pw,27)
        end
        top=top+math.ceil(#presetButtons/columns)*31-4
        Finish(presetCard,top)

        top=Begin(channelCard)
        local half=(inner-6)/2
        At(swatches[1],channelCard,pad,top,half,30);At(swatches[2],channelCard,pad+half+6,top,half,30)
        top=Row(link,channelCard,pad,top+36,inner)
        Finish(channelCard,top)

        top=Begin(colorCard)
        local colorX,colorWidth=pad,inner
        local split=squareOK and inner>=350
        if split then
            colorWidth=math.max(205,math.floor(inner*.55))
            colorX=pad+inner-colorWidth
        elseif squareOK then
            local sh=math.min(150,math.max(86,math.floor(inner*.42)))
            At(squareFrame,colorCard,pad,top,inner,sh);squareFrame:Show();top=top+sh+6
        else squareFrame:Hide()end
        local startColor=top
        top=Row(hue,colorCard,colorX,top,colorWidth);FitHueTrack()
        At(hexLabel,colorCard,colorX,top,42,28)
        At(hex,colorCard,colorX+46,top,math.max(1,colorWidth-46),28);top=top+33
        top=Row(intensity,colorCard,colorX,top,colorWidth)
        if split then
            At(squareFrame,colorCard,pad,startColor,inner-colorWidth-8,top-startColor-3)
            squareFrame:Show()
        end
        Finish(colorCard,top)

        top=Begin(tuningCard)
        top=Row(saturation,tuningCard,pad,top,inner)
        top=Row(brightness,tuningCard,pad,top,inner)
        Finish(tuningCard,top)

        top=Begin(savedCard)
        if inner>=350 then
            local left=math.floor((inner-10)*.54)
            local right=inner-left-10
            local rx=pad+left+10
            local size=math.max(1,math.min(27,math.floor((left-20)/6),math.floor((right-12)/4)))
            At(recentTitle,savedCard,pad,top,left,20)
            At(favoriteTitle,savedCard,rx,top,right,20);top=top+23
            for i,b in ipairs(recents)do At(b,savedCard,pad+(i-1)*(size+4),top,size,size)end
            for i,b in ipairs(favorites)do At(b,savedCard,rx+(i-1)*(size+4),top,size,size)end
            top=top+size+8
            At(compare,savedCard,pad,top,left,28);At(pin,savedCard,rx,top,right,28);top=top+28
        else
            local size=math.max(1,math.min(30,math.floor((inner-20)/6)))
            At(recentTitle,savedCard,pad,top,inner,20);top=top+23
            for i,b in ipairs(recents)do At(b,savedCard,pad+(i-1)*(size+4),top,size,size)end
            top=top+size+7
            At(favoriteTitle,savedCard,pad,top,inner,20);top=top+23
            for i,b in ipairs(favorites)do At(b,savedCard,pad+(i-1)*(size+4),top,size,size)end
            local pinWidth=inner-4*(size+4)
            if pinWidth>=74 then
                At(pin,savedCard,pad+4*(size+4),top,pinWidth,size);top=top+size+8
            else
                top=top+size+5;At(pin,savedCard,pad,top,inner,27);top=top+33
            end
            At(compare,savedCard,pad,top,inner,29);top=top+29
        end
        Finish(savedCard,top)
        At(note,body,4,y,width-8,48);y=y+51
        body:SetHeight(y)

        local bw=math.max(1,(w-32)/3)
        for i,b in ipairs({apply,cancel,reset})do
            b:ClearAllPoints();b:SetSize(bw,30);b:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",12+(i-1)*(bw+4),8)
        end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect()end
        ClampScroll()
        if draft then Refresh(false,true)end
    end
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()
        StopPick()
        if draft then draft=nil;preview=nil;hex:ClearFocus();W.CloseChoicesFor(scope.control);closed()end
    end)
    return f
end
