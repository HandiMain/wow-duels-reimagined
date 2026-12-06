local _,ns=...
-- Detached draft editor; the existing Studio owns playback and lifecycle.
local U={};ns.PresentationTimingUI=U
local S,W,Style,T=ns.Settings,ns.Widgets,ns.Style,ns.PresentationTiming
local C=Style.color
local scopes={
    {key="all",label="All effects (default)"},{key="victory",label="Victory"},{key="defeat",label="Defeat"},
    {key="ranked",label="Ranked confrontation"},{key="achievement",label="Achievement"},
    {key="promotion",label="Rank promotion"},{key="notification",label="General notifications"},
    {key="fight",label="FIGHT!"},
}
local modes={{key="original",label="Original"},{key="competitive",label="Competitive"},
    {key="cinematic",label="Cinematic"},{key="custom",label="Custom"}}
local entrances={{key="original",label="Original reveal"},{key="fade",label="Soft fade"},{key="impact",label="Impact"}}
local exits={{key="original",label="Original exit"},{key="fade",label="Soft fade"},{key="retract",label="Retract"}}
local function At(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),h)
end
local function LabelOf(list,key)
    for _,v in ipairs(list)do if v.key==key then return v.label end end
    return ""
end
function U.NewDraft()
    local D={value=S.GetPresentationTiming(),scope="all"}
    function D.Profile()return T.Profile(D.scope,D.value)end
    function D.Mode()
        local p=D.scope=="all" and D.value.global or D.value.effects[D.scope]
        return p and p.preset or "inherit"
    end
    function D.Select(scope)
        if LabelOf(scopes,scope)=="" then return false end
        D.scope=scope;return true
    end
    local function Put(p)
        if D.scope=="all" then D.value.global=p else D.value.effects[D.scope]=p end
    end
    function D.SetMode(mode)
        if mode=="inherit" then
            if D.scope=="all" then return false end
            Put(nil);return true
        end
        if mode=="custom" then
            local p=D.Profile();p.preset="custom";Put(p);return true
        end
        local p=T.Preset(mode);if not p then return false end
        Put(p);return true
    end
    function D.Change(key,value)
        if D.Mode()~="custom" then return false end
        local p=D.Profile();p[key]=value
        local old=D.scope=="all" and D.value.global or D.value.effects[D.scope]
        Put(p)
        if not T.Validate(D.value) then Put(old);return false end
        return true
    end
    function D.Reset()
        D.SetMode(D.scope=="all" and "original" or "inherit")
    end
    function D.Preview()return T.Validate(D.value)end
    function D.Apply()return S.SavePresentationTiming(D.value)end
    return D
end
function U.Create(parent,changed,closed,canEdit)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    Style.Fill(f,{.018,.015,.013,1});Style.Plate(f,"studioCard",{corner=10})
    local header=CreateFrame("Frame",nil,f);header:SetPoint("TOPLEFT",f,"TOPLEFT",5,-5);header:SetPoint("TOPRIGHT",f,"TOPRIGHT",-5,-5);header:SetHeight(34)
    Style.LitBand(header,{.12,.065,.023,1},{brightness=.16,edge=C.goldDim})
    local title=Style.Text(header,"Presentation Director",16,C.pale);title:SetPoint("LEFT",header,"LEFT",10,0);title:SetPoint("RIGHT",header,"RIGHT",-5,0)
    title:SetJustifyH("LEFT");title:SetWordWrap(false)
    local scroll=CreateFrame("ScrollFrame",nil,f);scroll:EnableMouseWheel(true)
    local body=CreateFrame("Frame",nil,scroll);body:SetSize(1,1);scroll:SetScrollChild(body)
    local bar=W.ScrollBar(scroll,function()return scroll:GetHeight(),body:GetHeight(),scroll:GetVerticalScroll()end,function(v)scroll:SetVerticalScroll(v)end,{})
    local function ClampScroll()
        scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScroll(),body:GetHeight()-scroll:GetHeight())));bar:Refresh()
    end
    scroll:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    scroll:SetScript("OnMouseWheel",function(_,d)scroll:SetVerticalScroll(math.max(0,math.min(body:GetHeight()-scroll:GetHeight(),scroll:GetVerticalScroll()-d*40)));bar:Refresh();W.CloseChoices()end)
    local draft,refresh
    local function Notify()
        if draft then changed(draft.Preview(),draft.scope) end
    end
    local function Pick(label,list,get,set)
        local text=Style.Text(body,label,12,C.gold);text:SetJustifyH("LEFT")
        local b,value=W.ChoiceControl(body,180)
        b:SetScript("OnClick",function()
            if draft and canEdit() then W.OpenChoices(b,list,get(),function(k)
                if draft and canEdit() then set(k);refresh();Notify()end
            end)end
        end)
        return {text=text,button=b,value=value}
    end
    local scope=Pick("Edit presentation for",scopes,function()return draft.scope end,function(k)draft.Select(k)end)
    local presetTitle=Style.Text(body,"Personality",13,C.gold);presetTitle:SetJustifyH("LEFT")
    local buttons={}
    for i,entry in ipairs(modes)do
        local key=entry.key
        local b=Style.StudioAction(body,entry.label,nil,false);buttons[i]=b
        b:SetScript("OnClick",function()if draft and canEdit() and draft.SetMode(key) then refresh();Notify()end end)
    end
    local inherit=Style.StudioAction(body,"Use global preset",nil,false)
    inherit:SetScript("OnClick",function()if draft and canEdit() and draft.SetMode("inherit")then refresh();Notify()end end)
    local timelineTitle=Style.Text(body,"Effect timeline",13,C.gold);timelineTitle:SetJustifyH("LEFT")
    local timeline=CreateFrame("Frame",nil,body);Style.Fill(timeline,{.065,.047,.028,1})
    local segments={}
    for i,col in ipairs({{.36,.55,.72,1},{.79,.57,.26,1},{.57,.43,.70,1}})do
        local tex=timeline:CreateTexture(nil,"ARTWORK");tex:SetColorTexture(unpack(col));segments[i]=tex
    end
    local total=Style.Text(body,"",12,C.pale);total:SetJustifyH("LEFT");total:SetWordWrap(true)
    local sliders={}
    for i,item in ipairs({{"entry","Entrance"},{"hold","Display"},{"exit","Exit"}})do
        local key=item[1]
        local r=W.SliderRow(body,item[2],"Adjust this phase relative to the original presentation.",50,150,5,function(v)
            if draft and canEdit() and draft.Change(key,v)then refresh();Notify()end
        end,nil,function(v)return tostring(v).."%"end,true)
        r.optionsDense=true;Style.ResizeText(r.name,13);sliders[i]=r
    end
    local enter=Pick("Entrance style",entrances,function()return draft.Profile().enterStyle end,function(k)draft.Change("enterStyle",k)end)
    local exit=Pick("Exit style",exits,function()return draft.Profile().exitStyle end,function(k)draft.Change("exitStyle",k)end)
    local note=Style.Text(body,"",11,C.muted);note:SetJustifyH("LEFT");note:SetWordWrap(true)
    local apply=Style.StudioAction(f,"Apply",nil,true)
    local cancel=Style.StudioAction(f,"Cancel",nil,false)
    local reset=Style.StudioAction(f,"Reset",nil,false)
    local function Close()
        if not draft then f:Hide();return end
        draft=nil;W.CloseChoices();f:Hide();closed()
    end
    function f.Cancel()Close()end
    apply:SetScript("OnClick",function()if draft and canEdit() and draft.Apply()then Close()end end)
    cancel:SetScript("OnClick",Close)
    reset:SetScript("OnClick",function()if draft and canEdit()then draft.Reset();refresh();Notify()end end)
    local function RenderTimeline()
        local p=T.PreviewPlan(draft.scope=="all" and "victory" or draft.scope,draft.value)
        local width=timeline:GetWidth();local x=0
        for i,v in ipairs({p.entry,p.hold,p.exit})do
            local tex=segments[i];local w=width*v/p.total
            tex:ClearAllPoints();tex:SetPoint("TOPLEFT",timeline,"TOPLEFT",x,0);tex:SetSize(math.max(.1,w),timeline:GetHeight())
            tex:SetShown(v>0);x=x+w
        end
        total:SetText(string.format("In %.2fs  |  Hold %.2fs  |  Out %.2fs\n%.2fs total",p.entry,p.hold,p.exit,p.total))
    end
    refresh=function()
        if not draft then return end
        local p=draft.Profile();local mode=draft.Mode();local custom=mode=="custom";local safe=canEdit()
        local ranked=draft.scope=="ranked"
        scope.value:SetText(LabelOf(scopes,draft.scope))
        for i,b in ipairs(buttons)do b.plate:SetStyle(mode==modes[i].key and "studioSelected" or "studioControl");b:SetEnabled(safe)end
        inherit.plate:SetStyle(mode=="inherit" and "studioSelected" or "studioControl");inherit:SetEnabled(safe)
        for i,key in ipairs({"entry","hold","exit"})do
            local row=sliders[i]
            if not row:IsDragging()then row:SetValue(p[key])end
            row:SetAvailable(safe and custom and (not ranked or i==1))
        end
        enter.value:SetText(LabelOf(entrances,p.enterStyle));exit.value:SetText(LabelOf(exits,p.exitStyle))
        enter.button:SetEnabled(safe and custom);exit.button:SetEnabled(safe and custom and not ranked)
        scope.button:SetEnabled(safe);apply:SetEnabled(safe);reset:SetEnabled(safe)
        local info=ranked and "The duel countdown stays fixed. Only the first reveal can change."
            or draft.scope=="fight" and "FIGHT! keeps its original deadline. Adjust the phases inside it."
            or T.IsNotification(draft.scope) and "Reading and audio minimums are protected. Updates still wait for dismissal."
            or draft.scope=="all" and "Timeline shows Victory as an example. Effects inherit this preset unless overridden."
            or "Sample timing. Long result sounds can extend the live display."
        if mode~="custom" then info=info.." Choose Custom to adjust individual phases." end
        if S.Get("reduceMotion") then info=info.." Reduce Motion is active." end
        note:SetText(info)
        f.Layout()
    end
    function f.Open(key)
        if not canEdit()then return false end
        draft=U.NewDraft();draft.Select(key or "all");f:Show();refresh();Notify();return true
    end
    function f.Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        if w<=1 or h<=1 then return end
        scroll:ClearAllPoints();scroll:SetPoint("TOPLEFT",f,"TOPLEFT",8,-43);scroll:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-9,44)
        local width=math.max(1,w-33);body:SetWidth(width)
        local y=4
        local function Choice(row)
            At(row.text,body,0,y,width,17);y=y+20;At(row.button,body,0,y,width,28);y=y+32
        end
        Choice(scope);At(presetTitle,body,0,y,width,18);y=y+20
        local bw=(width-5)/2
        for i,b in ipairs(buttons)do At(b,body,((i-1)%2)*(bw+5),y+math.floor((i-1)/2)*31,bw,27)end
        y=y+62
        inherit:SetShown(draft and draft.scope~="all" or false)
        if inherit:IsShown()then At(inherit,body,0,y,width,28);y=y+32 end
        At(timelineTitle,body,0,y,width,19);y=y+22
        At(timeline,body,0,y,width,18);y=y+22
        At(total,body,0,y,width,36);y=y+39
        local ranked=draft and draft.scope=="ranked"
        local custom=draft and draft.Mode()=="custom"
        for i,r in ipairs(sliders)do
            local show=custom==true and (not ranked or i==1)
            r:SetShown(show)
            if show then At(r,body,0,y,width,32);r:LayoutForWidth(width,true,true);y=y+r:GetHeight()+3 end
        end
        enter.text:SetShown(custom==true);enter.button:SetShown(custom==true)
        exit.text:SetShown(custom==true and not ranked);exit.button:SetShown(custom==true and not ranked)
        if custom then Choice(enter);if not ranked then Choice(exit)end end
        At(note,body,0,y,width,84);y=y+88;body:SetHeight(y)
        local buttonWidth=(w-24)/3
        for i,b in ipairs({apply,cancel,reset})do
            b:ClearAllPoints();b:SetSize(buttonWidth,29);b:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",8+(i-1)*(buttonWidth+4),8)
        end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect()end
        ClampScroll()
        if draft then RenderTimeline()end
    end
    f:SetScript("OnSizeChanged",f.Layout)
    f:SetScript("OnHide",function()if draft then draft=nil;W.CloseChoices();f:Hide();closed()end end)
    return f
end
