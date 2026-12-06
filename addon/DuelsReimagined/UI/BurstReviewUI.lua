local _,ns=...
-- A single view of BurstReview's detached observations. Native spell icons,
-- bronze panels and the existing timeline/scroll lifecycle; no API tracking.
local U={};ns.BurstReviewUI=U
local S,C=ns.Style,ns.Style.color
local violet={.70,.47,.94,1}
local gold={.89,.67,.29,1}
local unknown="Interface\\Icons\\INV_Misc_QuestionMark"
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,t,n,c)
    local f=S.Text(p,t,n,c or C.text);f:SetWordWrap(false);return f
end
local function Fit(f,p,x,y,w,h,n)
    At(f,p,x,y,w,h);S.ConstrainText(f,math.max(1,w),math.max(1,h),n or 9)
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.15,rim=.9})
    return f
end
local function Button(p,title,fn)
    local b=S.Action(p,title,"footer",{plate="dark",fontSize=12,minimumFont=9,tooltip=false})
    b:SetScript("OnClick",fn);return b
end
local function Texture(p,layer,color)
    local t=p:CreateTexture(nil,layer);t:SetColorTexture(unpack(color));return t
end
local function Icon(p)
    local t=p:CreateTexture(nil,"ARTWORK",nil,3);t:SetTexCoord(.07,.93,.07,.93);return t
end
local function SpellIcon(w)
    if w.icon then return w.icon end
    local fn=C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    if type(fn)=="function" then
        local ok,id=pcall(fn,w.id)
        if ok then
            local readable=true
            if type(issecretvalue)=="function" then local good,secret=pcall(issecretvalue,id);readable=good and secret==false end
            if readable and type(canaccessvalue)=="function" then local good,access=pcall(canaccessvalue,id);readable=good and access==true end
            if readable and (type(id)=="number" or type(id)=="string")then return id end
        end
    end
    return unknown
end
local function Time(ms)return string.format("%.1fs",ms/1000)end
local function Tint(w)
    if w.status=="activation" then return {.64,.64,.65,1}end
    return w.id==10060 and gold or violet
end
function U.Tracks(model)
    local ends,tracks={},{}
    for i,w in ipairs(model and model.windows or {})do
        local slot=1
        while ends[slot] and ends[slot]>=w.start do slot=slot+1 end
        tracks[i]=slot;ends[slot]=w.finish
    end
    return tracks,#ends
end
function U.NewTimeline(parent,select,wheel)
    local D={};local pool={}
    local title=Text(parent,"Burst windows",11,violet);title:Hide()
    local shade=Texture(parent,"BACKGROUND",{.56,.29,.86,.12});shade:Hide()
    local function Item(i)
        if pool[i]then return pool[i]end
        local b=CreateFrame("Button",nil,parent);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,{.16,.09,.24,1},{corner=5,edge=violet,light=violet,dark=C.window,shine=.38,shade=.18,rim=.82})
        b.fill=Texture(b,"BACKGROUND",{.38,.19,.61,.8})
        b.fill:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2);b.fill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-2,2)
        b.icon=Icon(b);b.label=Text(b,"",11,C.text)
        b.rim=Texture(b,"OVERLAY",gold);b.rim:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",1,1);b.rim:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,1);b.rim:SetHeight(2)
        b:SetScript("OnClick",function(self)
            if self.window then
                if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click")end
                select(self.window.index)
            end
        end)
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",wheel)
        if ns.Tooltips then ns.Tooltips.Bind(b,function(self)
            local w=self.window;if not w then return nil end
            return {title=w.name,detail=ns.BurstReview.Status(w).." • "..Time(w.start)..(w.status=="activation" and "" or " – "..Time(w.finish)).."\nClick to inspect observed events."}
        end)end
        pool[i]=b;return b
    end
    function D.Hide()
        title:Hide();shade:Hide()
        for _,b in ipairs(pool)do b.window=nil;b:Hide()end
    end
    function D.Paint(model,selected,start,span,left,trackWidth,top,lanesHeight)
        D.Hide()
        local tracks,count=U.Tracks(model)
        if count==0 then return end
        Fit(title,parent,10,top,86,24,9);title:Show()
        local finish=start+span
        local function Position(ms)return left+(ms-start)/span*trackWidth end
        local current=model.windows[selected]
        if current and current.status~="activation" then
            local a,b=math.max(start,current.start),math.min(finish,current.finish)
            if b>a then
                At(shade,parent,Position(a),top,Position(b)-Position(a),count*24+lanesHeight)
                shade:Show()
            end
        end
        local used=0
        for i,w in ipairs(model.windows)do
            if w.finish>=start and w.start<=finish then
                local a,b=math.max(start,w.start),math.min(finish,w.finish)
                local x=Position(a)
                local ww=math.min(trackWidth,math.max(16,Position(b)-x))
                x=math.max(left,math.min(left+trackWidth-ww,x))
                local item=Item(used+1);used=used+1;item.window=w
                local c=Tint(w);item.fill:SetColorTexture(c[1]*.45,c[2]*.34,c[3]*.55,.91)
                At(item,parent,x,top+(tracks[i]-1)*24,ww,21)
                At(item.icon,item,3,2,17,17);item.icon:SetTexture(SpellIcon(w));item.icon:SetShown(ww>=23)
                local text=w.name.."  "..Time(w.start)..(w.status=="activation" and "" or " – "..Time(w.finish))
                item.label:SetText(text);Fit(item.label,item,23,1,ww-26,19,8);item.label:SetShown(ww>=63)
                item.rim:SetShown(i==selected);item:Show()
            end
        end
    end
    return D
end
function U.NewDetails(parent,select,jump)
    local D={};local root=CreateFrame("Frame",nil,parent);D.frame=root;root:Hide()
    local details,combined,observations=Panel(root),Panel(root),Panel(root)
    local header=Text(details,"Burst Window Details",16,C.pale)
    local icon=Icon(details);local name=Text(details,"",16,C.pale);local status=Text(details,"",11,violet)
    local prev=Button(details,"‹",function()select((D.index or 1)-1)end)
    local nextButton=Button(details,"›",function()select((D.index or 1)+1)end)
    local metrics={}
    for i,n in ipairs({"Observed span","Known offense","First offense","Interruptions"})do
        metrics[i]={title=Text(details,n,10,C.muted),value=Text(details,"",17,C.pale)}
    end
    local sequenceTitle=Text(details,"Observed spell sequence",12,C.pale)
    local seq={}
    for i=1,7 do
        local b=CreateFrame("Button",nil,details);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,C.nav,{corner=4,edge=C.goldDim,shine=.1,shade=.1})
        b.icon=Icon(b);b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2);b.icon:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-2,2)
        b.time=Text(details,"",10,C.muted);b.time:SetJustifyH("CENTER")
        b:SetScript("OnClick",function(self)if self.row and jump then
            if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click")end;jump(self.row)
        end end)
        if ns.Tooltips then ns.Tooltips.Bind(b,function(self)
            if self.row then return {title=self.row.name,detail="Recorded event at "..Time(self.row.ms)..". Click to inspect."}end
        end)end
        seq[i]=b
    end
    local combinedTitle=Text(combined,"Combined Effects",15,C.pale)
    local overlaps={}
    for i=1,3 do
        local o={icon=Icon(combined),label=Text(combined,"",12,C.text),time=Text(combined,"",10,C.muted),
            track=Texture(combined,"BACKGROUND",{.17,.13,.09,1}),fill=Texture(combined,"ARTWORK",gold)}
        overlaps[i]=o
    end
    local combinedNote=Text(combined,"",11,C.muted);combinedNote:SetWordWrap(true)
    local observationsTitle=Text(observations,"Observations",15,C.pale)
    local body=Text(observations,"",12,C.text);body:SetWordWrap(true);body:SetJustifyV("TOP")
    local empty=Text(root,"",12,C.muted);empty:SetWordWrap(true);empty:SetJustifyV("TOP")
    local function Layout(w)
        local wide=w>=720
        local dw=wide and math.floor(w*.44) or w
        local cw=wide and math.floor((w-dw-16)*.49) or math.floor((w-8)/2)
        local ow=wide and w-dw-cw-16 or w-cw-8
        local cx=wide and dw+8 or 0
        local ox=wide and dw+cw+16 or cw+8
        local yy=wide and 0 or 191
        local dh=183
        At(details,root,0,0,dw,dh);At(combined,root,cx,yy,cw,dh);At(observations,root,ox,yy,ow,dh)
        Fit(header,details,10,7,dw-20,21,11)
        At(icon,details,12,34,36,36);Fit(name,details,55,33,dw-128,22,10);Fit(status,details,55,55,dw-128,17,9)
        At(prev,details,dw-64,37,25,24);At(nextButton,details,dw-34,37,25,24)
        local mw=(dw-20)/4
        for i,m in ipairs(metrics)do Fit(m.title,details,10+(i-1)*mw,78,mw-3,16,8);Fit(m.value,details,10+(i-1)*mw,94,mw-3,24,10)end
        Fit(sequenceTitle,details,10,121,dw-20,18,9)
        local sw=math.min(29,math.max(15,(dw-26)/7-5))
        for i,b in ipairs(seq)do
            local x=10+(i-1)*(sw+5)
            At(b,details,x,141,sw,sw);At(b.time,details,x-2,142+sw,sw+4,13)
        end
        Fit(combinedTitle,combined,10,7,cw-20,21,10)
        for i,o in ipairs(overlaps)do
            local y=32+(i-1)*38;At(o.icon,combined,10,y+2,26,26)
            Fit(o.label,combined,42,y,cw-52,16,9);Fit(o.time,combined,42,y+16,cw-52,15,8)
            At(o.track,combined,10,y+32,cw-20,3)
        end
        At(combinedNote,combined,10,151,cw-20,26)
        Fit(observationsTitle,observations,10,7,ow-20,21,10);At(body,observations,10,34,ow-20,140)
        return wide and dh or yy+dh,cw
    end
    function D.Paint(model,index,w)
        D.index=index;D.model=model;D.width=w
        local window=model and model.windows[index]
        root:Show()
        for _,p in ipairs({details,combined,observations})do p:SetShown(window~=nil)end
        empty:SetShown(window==nil)
        if not window then
            local message=model and model.recorded and (model.reads>0 and "No supported offensive windows observed in this recording." or "Aura evidence was unavailable or restricted.") or "Burst windows were not recorded for this duel."
            empty:SetText(message.." Known activations remain in the timeline.")
            At(empty,root,8,2,w-16,40);return 44
        end
        local h,cw=Layout(w)
        icon:SetTexture(SpellIcon(window));name:SetText(window.name)
        status:SetText(ns.BurstReview.Status(window).." • "..index.." / "..#model.windows)
        prev:SetEnabled(index>1);nextButton:SetEnabled(index<#model.windows)
        local active=window.status~="activation"
        metrics[1].value:SetText(active and Time(window.finish-window.start) or "—")
        metrics[1].value:SetTextColor(unpack(violet))
        metrics[2].value:SetText(active and tostring(window.offense) or "—")
        metrics[3].value:SetText(window.first and "+"..Time(window.first) or "—")
        metrics[4].value:SetText(active and tostring(window.interrupts) or "—")
        for i,b in ipairs(seq)do
            local row=window.sequence[i];b.row=row;b:SetShown(row~=nil);b.time:SetShown(row~=nil)
            if row then b.icon:SetTexture(SpellIcon(row));b.time:SetText("+"..Time(row.ms-window.start))end
        end
        sequenceTitle:SetText(#window.sequence>7 and "Observed sequence • first 7" or active and "Observed spell sequence" or "No confirmed active duration")
        for i,o in ipairs(overlaps)do
            local v=window.overlaps[i]
            for _,r in pairs(o)do r:SetShown(v~=nil)end
            if v then
                o.icon:SetTexture(SpellIcon(v));o.label:SetText(v.name);o.time:SetText(Time(v.finish-v.start).." overlap")
                At(o.fill,combined,10,64+(i-1)*38,math.max(1,(cw-20)*(v.finish-v.start)/math.max(1,window.finish-window.start)),3)
            end
        end
        combinedNote:SetText(#window.overlaps==0 and "No observed overlap." or #window.overlaps>3 and "Showing 3 of "..#window.overlaps.." overlaps." or "Observed overlaps only.")
        local lines={}
        if window.status=="activation"then lines[1]="Activation recorded; active state and expiry unavailable."
        else
            lines[#lines+1]=window.first and "First researched offensive event +"..Time(window.first).."." or "No researched offensive event observed."
            if window.interrupts>0 then lines[#lines+1]=window.interrupts.." interrupted cast event(s); cause unknown."end
            if window.status=="boundary"then lines[#lines+1]="Active at recorded duel boundary."end
            if not window.started then lines[#lines+1]="Start was not observed."end
            if window.status=="gap"then lines[#lines+1]="Aura evidence became unavailable."end
            if window.lowHealth~=nil then lines[#lines+1]=string.format("Lowest observed health: %.0f%%.",window.lowHealth)end
            if window.resource~=nil then lines[#lines+1]=string.format("Last resource: %.0f%% @ %s.",window.resource,Time(window.resourceMS))end
        end
        if model.omitted>0 then lines[#lines+1]="Some windows exceeded recording capacity."end
        lines[#lines+1]="No efficiency score or damage inferred."
        body:SetText(table.concat(lines,"\n"))
        Layout(w)
        return h+8
    end
    function D.Draw(model,index,y,w)
        local h=D.Paint(model,index,w)
        At(root,parent,0,y,w,h);return y+h+8
    end
    function D.Hide()root:Hide();D.model=nil;for _,b in ipairs(seq)do b.row=nil end end
    return D
end
