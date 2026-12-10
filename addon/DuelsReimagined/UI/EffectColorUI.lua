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
function U.Create(parent,changed,closed,canEdit)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    Style.Fill(f,{.018,.015,.013,1});Style.Plate(f,"studioCard",{corner=10})
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",f,"TOPLEFT",5,-5);header:SetPoint("TOPRIGHT",f,"TOPRIGHT",-5,-5);header:SetHeight(34)
    Style.LitBand(header,{.12,.065,.023,1},{brightness=.16,edge=C.goldDim})
    local title=Style.Text(header,Tr("Effect Colors"),18,C.pale);title:SetPoint("LEFT",header,"LEFT",10,0)
    local scroll=CreateFrame("ScrollFrame",nil,f);scroll:EnableMouseWheel(true)
    local body=CreateFrame("Frame",nil,scroll);body:SetSize(1,1);scroll:SetScrollChild(body)
    local bar=W.ScrollBar(scroll,function()return scroll:GetHeight(),body:GetHeight(),scroll:GetVerticalScroll()end,function(v)scroll:SetVerticalScroll(v)end,{})
    local function ClampScroll()
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScroll(),body:GetHeight()-scroll:GetHeight())))
        bar:Refresh()
    end
    scroll:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    scroll:SetScript("OnMouseWheel",function(_,d)scroll:SetVerticalScroll(math.max(0,math.min(body:GetHeight()-scroll:GetHeight(),scroll:GetVerticalScroll()-d*40)));bar:Refresh();W.CloseChoices()end)
    local draft,preview,updating
    local scope,link,intensity,hue,hex,apply,cancel,reset,compare
    local swatches,presetButtons,recents,favorites={},{},{},{}
    local pickerTitle=Style.Text(body,Tr("Color presets"),13,C.gold)
    local note=Style.Text(body,"",11,C.muted);note:SetWordWrap(true)
    local recentTitle=Style.Text(body,Tr("Recent colors"),12,C.gold)
    local favoriteTitle=Style.Text(body,Tr("Favorites"),12,C.gold)
    local square=CreateFrame("Frame",nil,body);square:EnableMouse(true)
    local fill=square:CreateTexture(nil,"BACKGROUND");fill:SetAllPoints(square)
    local white=square:CreateTexture(nil,"ARTWORK",nil,0);white:SetAllPoints(square);white:SetColorTexture(1,1,1,1)
    local black=square:CreateTexture(nil,"ARTWORK",nil,1);black:SetAllPoints(square);black:SetColorTexture(0,0,0,1)
    local squareOK=Gradient(white,"HORIZONTAL",1,1,1,1,1,1,1,0) and Gradient(black,"VERTICAL",0,0,0,1,0,0,0,0)
    local marker=square:CreateTexture(nil,"OVERLAY");marker:SetColorTexture(1,1,1,1);marker:SetSize(7,7)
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
    local function Pick()
        if not draft or not squareOK or not canEdit() then return end
        local ok,x,y=pcall(GetCursorPosition)
        if not ok or type(x)~="number" or type(y)~="number" then return end
        local sc,left,bottom=square:GetEffectiveScale(),square:GetLeft(),square:GetBottom()
        if not sc or sc<=0 or not left or not bottom or square:GetWidth()<=0 or square:GetHeight()<=0 then return end
        Sat=Clamp((x/sc-left)/square:GetWidth());Val=Clamp((y/sc-bottom)/square:GetHeight())
        SetColor(Hex(RGB(H,Sat,Val)))
    end
    square:SetScript("OnMouseDown",function(_,button)if button=="LeftButton" then Pick() end end)
    square:SetScript("OnMouseUp",function(_,button)if button=="LeftButton" then Pick() end end)
    scope=W.ChoiceRow(body,"Effect","Choose which cosmetic effect to preview.",function(v)
        if draft and canEdit() then draft.scope=v;draft.compare=false;Refresh(true);Notify()end
    end,nil,false)
    link=W.ToggleRow(body,"Link lettering and glow","Use one color for lettering and decorative energy.",function(v)
        if draft and canEdit() then local p=draft.Palette();p.linked=v;if v then p.glow=p.letter end;draft.compare=false;Refresh(true);Notify()end
    end)
    intensity=W.SliderRow(body,"Intensity","Relative strength of decorative light, never above the original.",0,100,5,function(v)
        if draft and canEdit() then draft.Palette().intensity=v;draft.compare=false;Notify()end
    end,nil,function(v)return v.."%"end,true)
    hue=W.SliderRow(body,"Hue","Select a color family, then choose saturation and brightness.",0,359,1,function(v)
        if draft and canEdit() then H=v/360;SetColor(Hex(RGB(H,Sat,Val)))end
    end,nil,function(v)return tostring(v)end,true)
    for _,row in ipairs({scope,link,intensity,hue})do
        if W.LocalizeRow then W.LocalizeRow(row) end
        row.optionsDense=true
        if row.UseStudioChrome then row:UseStudioChrome() end
        Style.ResizeText(row.name,13)
    end
    local function Swatch(parent,label)
        local b=Style.StudioAction(parent,Tr(label),nil,false)
        local t=b:CreateTexture(nil,"ARTWORK");t:SetSize(18,18);t:SetPoint("LEFT",b,"LEFT",7,0)
        t:SetColorTexture(.7,.5,.25,1)
        b.swatch=t
        return b
    end
    for i,field in ipairs({"letter","glow"})do
        local b=Swatch(body,field=="letter" and "Text" or "Glow")
        b:SetScript("OnClick",function()
            if draft and canEdit() then draft.target=field;draft.compare=false;Refresh(true);Notify()end
        end)
        swatches[i]=b
    end
    for i,x in ipairs(presets)do
        local b=Style.StudioAction(body,Tr(x[1]),nil,false)
        local chip=b:CreateTexture(nil,"ARTWORK");chip:SetSize(9,9);chip:SetPoint("LEFT",b,"LEFT",4,0)
        local rgb=S.EffectRGB(x[3]) or {1,.71,.3}
        chip:SetColorTexture(rgb[1],rgb[2],rgb[3],1)
        b:SetScript("OnClick",function()if draft and canEdit() then draft.Preset(i);Refresh(true);Notify()end end)
        presetButtons[i]=b
    end
    local hexLabel=Style.Text(body,"HEX",12,C.gold)
    hex=CreateFrame("EditBox",nil,body);hex:SetAutoFocus(false);hex:SetMaxLetters(7)
    hex:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"");Style.BindFont(hex,13)
    hex:SetTextColor(unpack(C.text));hex:SetJustifyH("CENTER")
    Style.Fill(hex,C.body);Style.Border(hex,C.goldDim)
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
        local b=Style.StudioAction(body,"",nil,false)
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
    local pin=Style.StudioAction(body,Tr("Pin color"),nil,false)
    pin:SetScript("OnClick",function()if draft and canEdit() then draft.Pin(Current());Refresh(true);Notify()end end)
    compare=Style.StudioAction(body,Tr("Before / after"),nil,false)
    compare:SetScript("OnClick",function()if draft then draft.compare=not draft.compare;Refresh(true);Notify()end end)
    apply=Style.StudioAction(f,Tr("Apply"),nil,true);cancel=Style.StudioAction(f,Tr("Cancel"),nil,false);reset=Style.StudioAction(f,Tr("Reset"),nil,false)
    local function Close()
        if not draft then if f:IsShown() then f:Hide() end;return end
        draft=nil;preview=nil;hex:ClearFocus();W.CloseChoicesFor(scope.control)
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
    Refresh=function(rewrite)
        if not draft then return end
        updating=true
        local p=draft.Palette()
        local value=Current()
        local rgb=S.EffectRGB(value) or {1,.81,.45}
        local h,sat,val=HSV(rgb[1],rgb[2],rgb[3])
        if sat>0 and val>0 then H=h end
        Sat,Val=sat,val
        local r,g,b=RGB(H,1,1);fill:SetColorTexture(r,g,b,1)
        marker:ClearAllPoints();marker:SetPoint("CENTER",square,"BOTTOMLEFT",Sat*square:GetWidth(),Val*square:GetHeight())
        if rewrite then hex:SetText(value=="default" and "Default" or value);invalid=false end
        scope:SetChoices(Choices(draft.context=="countdown" and {modes[1],modes[2]} or modes),draft.scope);link:SetChecked(p.linked)
        if not intensity:IsDragging() then intensity:SetValue(p.intensity)end
        if not hue:IsDragging() then hue:SetValue(math.floor(H*359+.5))end
        for i,b in ipairs(swatches)do
            local field=i==1 and "letter" or "glow";local col=S.EffectRGB(p[field]) or {1,.81,.45}
            b.swatch:SetColorTexture(col[1],col[2],col[3],1)
            b:SetEnabled(draft.scope=="intro" and (p.linked and i==1 or not p.linked and i==2) or draft.scope~="intro" and (not p.linked or i==1))
            b.plate:SetStyle(field==draft.Target() and "studioSelected" or "studioControl")
        end
        PaintList(recents,draft.value.recent);PaintList(favorites,draft.value.favorites)
        local pinned=false;for _,h in ipairs(draft.value.favorites)do if h==value then pinned=true end end
        pin.label:SetText(Tr(pinned and "Unpin color" or "Pin color"));pin:SetEnabled(S.EffectHex(value)~=nil)
        compare.plate:SetStyle(draft.compare and "studioSelected" or "studioControl")
        note:SetText(Tr(draft.compare and "Previously applied colors · select before/after again to compare." or
            (invalid and "Enter six hexadecimal digits." or "Sample only. Very dark text is brightened for readability.")))
        apply:SetEnabled(not invalid and canEdit())
        updating=false
    end
    function f.Open(context)
        if not canEdit() then return false end
        draft=U.NewDraft(context);invalid=false;f:Show();f.Layout();Refresh(true);Notify();return true
    end
    function f.Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=1 or h<=1 then return end
        scroll:ClearAllPoints();scroll:SetPoint("TOPLEFT",f,"TOPLEFT",8,-43);scroll:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-9,44)
        local width=math.max(1,w-33);body:SetWidth(width)
        local y=4
        local function Row(r)
            At(r,body,0,y,width,32);r:LayoutForWidth(width,true,true);y=y+r:GetHeight()+3
        end
        Row(scope)
        At(pickerTitle,body,0,y,width,20);y=y+23
        local pw=(width-8)/3
        for i,b in ipairs(presetButtons)do At(b,body,((i-1)%3)*(pw+4),y+math.floor((i-1)/3)*30,pw,26)end
        y=y+64
        At(swatches[1],body,0,y,(width-6)/2,28);At(swatches[2],body,(width+6)/2,y,(width-6)/2,28);y=y+32
        Row(link)
        if squareOK then
            local sh=math.min(112,math.max(62,width*.42));At(square,body,0,y,width,sh);square:Show();y=y+sh+5
        else square:Hide()end
        Row(hue)
        At(hexLabel,body,0,y,48,26);At(hex,body,52,y,math.max(60,width-52),26);y=y+30
        Row(intensity)
        At(recentTitle,body,0,y,width,18);y=y+20
        local size=math.min(27,(width-20)/6)
        for i,b in ipairs(recents)do At(b,body,(i-1)*(size+4),y,size,size)end
        y=y+size+7
        At(favoriteTitle,body,0,y,width,18);y=y+20
        for i,b in ipairs(favorites)do At(b,body,(i-1)*(size+4),y,size,size)end
        At(pin,body,4*(size+4),y,math.max(1,width-4*(size+4)),size);y=y+size+8
        At(compare,body,0,y,width,28);y=y+32
        At(note,body,0,y,width,48);y=y+51
        body:SetHeight(y)
        local bw=(w-24)/3
        for i,b in ipairs({apply,cancel,reset})do
            b:ClearAllPoints();b:SetSize(bw,29);b:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",8+(i-1)*(bw+4),8)
        end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect()end
        ClampScroll()
        if draft then Refresh(false)end
    end
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()
        if draft then draft=nil;preview=nil;hex:ClearFocus();W.CloseChoicesFor(scope.control);f:Hide();closed()end
    end)
    return f
end
