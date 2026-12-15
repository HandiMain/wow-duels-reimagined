local _,ns=...
-- A single view of BurstReview's detached observations. Native spell icons,
-- bronze panels and the existing timeline/scroll lifecycle; no API tracking.
local U={};ns.BurstReviewUI=U
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local S,C=ns.Style,ns.Style.color
local violet={.70,.47,.94,1}
local gold={.89,.67,.29,1}
local unknown="Interface\\Icons\\INV_Misc_QuestionMark"
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(p,t,n,c)
    local f=S.Text(p,L(t),n,c or C.text);f:SetWordWrap(false);return f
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
    local b=S.Action(p,L(title),"footer",{plate="dark",fontSize=12,minimumFont=9,tooltip=false})
    b:SetScript("OnClick",fn);return b
end
local function Texture(p,layer,color,level)
    local t=p:CreateTexture(nil,layer,nil,level);t:SetColorTexture(unpack(color));return t
end
-- Native gradient when available, otherwise a readable solid fill. The
-- gradient sits above the face mask, below icons and native text.
local function Gradient(t,c,selected)
    local low=selected and .35 or .23
    local high=selected and .83 or .55
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    t:SetVertexColor(1,1,1,1)
    if t.SetGradient and CreateColor then
        local ok=pcall(function()
            t:SetGradient("VERTICAL",CreateColor(c[1]*low,c[2]*low,c[3]*low,1),
                CreateColor(c[1]*high,c[2]*high,c[3]*high,1))
        end)
        if ok then return end
    end
    t:SetColorTexture(c[1]*high,c[2]*high,c[3]*high,1)
end
local function Outline(p,color,thickness)
    local edges={}
    for i=1,4 do edges[i]=Texture(p,"OVERLAY",color,2)end
    edges[1]:SetPoint("TOPLEFT",p,"TOPLEFT",1,-1);edges[1]:SetPoint("TOPRIGHT",p,"TOPRIGHT",-1,-1);edges[1]:SetHeight(thickness)
    edges[2]:SetPoint("BOTTOMLEFT",p,"BOTTOMLEFT",1,1);edges[2]:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-1,1);edges[2]:SetHeight(thickness)
    edges[3]:SetPoint("TOPLEFT",p,"TOPLEFT",1,-1);edges[3]:SetPoint("BOTTOMLEFT",p,"BOTTOMLEFT",1,1);edges[3]:SetWidth(thickness)
    edges[4]:SetPoint("TOPRIGHT",p,"TOPRIGHT",-1,-1);edges[4]:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",-1,1);edges[4]:SetWidth(thickness)
    return edges
end
local function SetOutline(edges,c,shown)
    for _,e in ipairs(edges)do e:SetColorTexture(unpack(c));e:SetShown(shown)end
end
local function Icon(p)
    local t=p:CreateTexture(nil,"ARTWORK",nil,3);t:SetTexCoord(.07,.93,.07,.93);return t
end
local function SpellIcon(w,client)
    if w.icon then return w.icon end
    if ns.ReviewSpellInfo and ns.Client and ((client=="retail" and ns.Client.IsRetail and ns.Client.IsRetail()) or (client=="forever" and ns.Client.IsForever and ns.Client.IsForever())) then local _,icon=ns.ReviewSpellInfo.Identity(w.id);if icon then return icon end end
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
    local title=Text(parent,"Burst windows",13,violet);title:Hide()
    local shade=Texture(parent,"BACKGROUND",{.56,.29,.86,.20},5);shade:Hide()
    local edges={Texture(parent,"ARTWORK",{.70,.47,.94,.65},0),Texture(parent,"ARTWORK",{.70,.47,.94,.65},0)}
    for _,e in ipairs(edges)do e:Hide()end
    local function Item(i)
        if pool[i]then return pool[i]end
        local b=CreateFrame("Button",nil,parent);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,{.16,.09,.24,1},{corner=5,edge=violet,light=violet,dark=C.window,shine=.38,shade=.18,rim=.82})
        b.fill=Texture(b,"BACKGROUND",{.38,.19,.61,.8},4)
        b.fill:SetPoint("TOPLEFT",b,"TOPLEFT",3,-3);b.fill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,3)
        b.icon=Icon(b);b.label=Text(b,"",12,C.pale)
        b.rim=Outline(b,gold,1.5)
        b:HookScript("OnEnter",function(self)if self.window then Gradient(self.fill,Tint(self.window),true)end end)
        b:HookScript("OnLeave",function(self)if self.window then Gradient(self.fill,Tint(self.window),self.selected)end end)
        b:SetScript("OnClick",function(self)
            if self.window then
                if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click")end
                select(self.window.index)
            end
        end)
        b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",wheel)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(b,function(self)
            local w=self.window;if not w then return nil end
            return w,self.client,L(ns.BurstReview.Status(w)).." • "..Time(w.start)..(w.status=="activation" and "" or " – "..Time(w.finish)).."\n"..L("Click to inspect observed events.")
        end)
        elseif ns.Tooltips then ns.Tooltips.Bind(b,function(self)
            local w=self.window;if not w then return nil end
            return {title=w.name,detail=L(ns.BurstReview.Status(w)).." • "..Time(w.start)}
        end)end
        pool[i]=b;return b
    end
    function D.Hide()
        title:Hide();shade:Hide()
        for _,e in ipairs(edges)do e:Hide()end
        for _,b in ipairs(pool)do b.window=nil;b.selected=false;b:Hide()end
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
                local h=count*28+lanesHeight
                local c=Tint(current)
                shade:SetColorTexture(c[1],c[2]*.74,c[3],.19)
                At(shade,parent,Position(a),top,Position(b)-Position(a),h)
                shade:Show()
                for i,e in ipairs(edges)do
                    e:SetColorTexture(c[1],c[2],c[3],.62)
                    At(e,parent,Position(i==1 and a or b),top,1,h);e:Show()
                end
            end
        end
        local used=0
        for i,w in ipairs(model.windows)do
            if w.finish>=start and w.start<=finish then
                local a,b=math.max(start,w.start),math.min(finish,w.finish)
                local x=Position(a)
                local ww=math.min(trackWidth,math.max(16,Position(b)-x))
                x=math.max(left,math.min(left+trackWidth-ww,x))
                local item=Item(used+1);used=used+1;item.window=w;item.client=model.client
                local c=Tint(w);item.selected=i==selected;Gradient(item.fill,c,item.selected)
                At(item,parent,x,top+(tracks[i]-1)*28,ww,25)
                At(item.icon,item,4,3,19,19);item.icon:SetTexture(SpellIcon(w,model.client));item.icon:SetShown(ww>=25)
                local text=w.name.."  "..Time(w.start)..(w.status=="activation" and "" or " – "..Time(w.finish))
                if ww<160 then text=w.name end
                item.label:SetText(text);Fit(item.label,item,27,1,ww-30,23,9);item.label:SetShown(ww>=69)
                SetOutline(item.rim,item.selected and {1,.80,.36,1} or {c[1],c[2],c[3],.64},true)
                item:Show()
            end
        end
    end
    return D
end
-- Shared stable geometry: switching windows must not move the lower
-- review panels. Narrow views stack instead of shrinking the labels.
function U.DetailGeometry(w)
    w=math.max(1,w)
    local wide=w>=970
    local dw=wide and math.floor(w*.45) or w
    local cw=wide and math.floor((w-dw-16)*.49) or math.floor((w-8)/2)
    local ow=wide and w-dw-cw-16 or w-cw-8
    local h=254
    return {dw=dw,cw=cw,ow=ow,cx=wide and dw+8 or 0,ox=wide and dw+cw+16 or cw+8,
        yy=wide and 0 or h+8,h=h,total=wide and h or h*2+8}
end
function U.OverlapRows(model,window)
    local rows={{id=window.id,name=window.name,icon=window.icon,start=window.start,finish=window.finish,primary=true}}
    for _,v in ipairs(window.overlaps or {})do
        for _,other in ipairs(model.windows)do
            if other.id==v.id and other.status~="activation" and math.max(window.start,other.start)==v.start
                and math.min(window.finish,other.finish)==v.finish then
                rows[#rows+1]={id=other.id,name=other.name,icon=other.icon,start=other.start,finish=other.finish,
                    overlapStart=v.start,overlapEnd=v.finish}
                break
            end
        end
        if #rows>=4 then break end
    end
    local first,last=window.start,window.finish
    for _,v in ipairs(rows)do first=math.min(first,v.start);last=math.max(last,v.finish)end
    return rows,first,math.max(1,last-first)
end
function U.Observations(window)
    local out={}
    local function Add(title,body,kind)out[#out+1]={title=L(title),body=body,kind=kind}end
    if window.status=="activation" then
        Add("Activation only",L("Active state and expiry unavailable."),"info")
        return out
    end
    if window.status=="boundary" then
        Add("Duel ended",L(not window.started and "Active at the recorded duel boundary. Start not observed." or "Active at the recorded duel boundary."),"info")
    elseif window.status=="gap" then
        Add("Incomplete evidence",L("Aura observations became unavailable."),"warn")
    elseif not window.started then
        Add("Partial window",L("Start was not observed."),"info")
    end
    Add("First offensive event",window.first and F("+%s after observed start.",Time(window.first)) or L("No researched offensive event observed."),"info")
    if window.interrupts>0 then Add("Interrupted casts",F("%d observed; cause unknown.",window.interrupts),"warn")end
    local context={}
    if window.lowHealth~=nil then context[#context+1]=F("Low health %.0f%%",window.lowHealth)end
    if window.resource~=nil then context[#context+1]=F("Resource %.0f%% @ %s",window.resource,Time(window.resourceMS))end
    if #context>0 then Add("Recorded context",table.concat(context," • "),"context")end
    return out
end
function U.NewDetails(parent,select,jump)
    local D={};local root=CreateFrame("Frame",nil,parent);D.frame=root;root:Hide()
    local details,combined,observations=Panel(root),Panel(root),Panel(root)
    local function Heading(p,t)
        local title=Text(p,t,16,C.pale)
        local line=Texture(p,"ARTWORK",{.72,.49,.20,.43},0)
        return title,line
    end
    local header,headerLine=Heading(details,"Burst Window Details")
    local hero=Panel(details)
    local icon=Icon(hero);local name=Text(hero,"",20,C.pale);local status=Text(hero,"",12,violet)
    local prev=Button(hero,"‹",function()select((D.index or 1)-1)end)
    local nextButton=Button(hero,"›",function()select((D.index or 1)+1)end)
    local metrics={}
    for i,n in ipairs({"Observed span","Known offense","First offense","Interruptions"})do
        local tile=Panel(details)
        local t=Text(tile,n,11,C.muted);t:SetJustifyH("CENTER")
        local v=Text(tile,"",24,C.pale);v:SetJustifyH("CENTER")
        metrics[i]={tile=tile,title=t,value=v}
    end
    local sequenceTitle=Text(details,"Observed spell sequence",13,C.pale)
    local seq={}
    for i=1,7 do
        local b=CreateFrame("Button",nil,details);b:RegisterForClicks("LeftButtonUp")
        S.Skin(b,C.nav,{corner=5,edge=C.goldDim,shine=.18,shade=.12})
        b.icon=Icon(b);b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",3,-3);b.icon:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,3)
        b.time=Text(details,"",11,C.muted);b.time:SetJustifyH("CENTER")
        b.arrow=Text(details,"›",15,gold);b.arrow:SetJustifyH("CENTER")
        b:SetScript("OnClick",function(self)if self.row and jump then
            if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click")end;jump(self.row)
        end end)
        if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(b,function(self)
            if self.row and D.model then return self.row,D.model.client,F("Recorded event at %s. Click to inspect.",Time(self.row.ms)) end
        end)
        elseif ns.Tooltips then ns.Tooltips.Bind(b,function(self)
            if self.row then return {title=self.row.name,detail=F("Recorded event at %s. Click to inspect.",Time(self.row.ms))}end
        end)end
        seq[i]=b
    end
    local combinedTitle,combinedLine=Heading(combined,"Combined Effects")
    local overlaps={}
    for i=1,4 do
        local row=Panel(combined)
        local o={row=row,icon=Icon(row),label=Text(row,"",13,C.pale),time=Text(row,"",11,C.muted),
            track=Texture(row,"BACKGROUND",{.11,.085,.07,1},5),fill=Texture(row,"ARTWORK",gold,1),
            intersect=Texture(row,"OVERLAY",{1,.78,.28,.8},1)}
        overlaps[i]=o
    end
    local combinedNote=Text(combined,"",12,gold);combinedNote:SetWordWrap(true)
    local observationsTitle,observationsLine=Heading(observations,"Observations")
    local obs={}
    local tones={info={.42,.65,.95,1},warn={.96,.68,.26,1},context={.52,.79,.43,1}}
    for i=1,4 do
        local row=Panel(observations)
        local emblem=Text(row,"i",15,tones.info);emblem:SetJustifyH("CENTER")
        local title=Text(row,"",13,C.pale)
        local text=Text(row,"",12,C.text);text:SetWordWrap(true);text:SetJustifyV("TOP")
        obs[i]={row=row,emblem=emblem,title=title,text=text}
    end
    local observationNote=Text(observations,"",11,C.muted);observationNote:SetWordWrap(true)
    local empty=Text(root,"",12,C.muted);empty:SetWordWrap(true);empty:SetJustifyV("TOP")
    local function Layout(w)
        local g=U.DetailGeometry(w)
        local dw,cw,ow=g.dw,g.cw,g.ow
        At(details,root,0,0,dw,g.h);At(combined,root,g.cx,g.yy,cw,g.h);At(observations,root,g.ox,g.yy,ow,g.h)
        for _,v in ipairs({{details,header,headerLine,dw},{combined,combinedTitle,combinedLine,cw},{observations,observationsTitle,observationsLine,ow}})do
            Fit(v[2],v[1],12,8,v[4]-24,24,12);At(v[3],v[1],12,34,v[4]-24,1)
        end
        At(hero,details,10,42,dw-20,58)
        At(icon,hero,8,7,44,44);Fit(name,hero,61,6,dw-156,25,12);Fit(status,hero,61,31,dw-156,20,10)
        At(prev,hero,dw-90,16,27,26);At(nextButton,hero,dw-59,16,27,26)
        local mw=(dw-20-15)/4
        for i,m in ipairs(metrics)do
            At(m.tile,details,10+(i-1)*(mw+5),108,mw,53)
            Fit(m.title,m.tile,3,4,mw-6,17,9);Fit(m.value,m.tile,3,21,mw-6,29,14)
        end
        Fit(sequenceTitle,details,12,168,dw-24,20,11)
        local cell=(dw-24)/7
        local sw=math.min(39,math.max(23,cell-10))
        for i,b in ipairs(seq)do
            local x=12+(i-1)*cell+(cell-sw)/2
            At(b,details,x,190,sw,sw);At(b.time,details,x-(cell-sw)/2,191+sw,cell,16)
            At(b.arrow,details,x+sw,190,math.max(1,cell-sw),sw)
        end
        for i,o in ipairs(overlaps)do
            At(o.row,combined,9,42+(i-1)*43,cw-18,40)
            At(o.icon,o.row,5,4,27,27)
            Fit(o.label,o.row,38,2,cw-63,17,10);Fit(o.time,o.row,38,18,cw-63,14,9)
            At(o.track,o.row,6,33,cw-30,5)
        end
        At(combinedNote,combined,12,218,cw-24,30)
        for i,o in ipairs(obs)do
            At(o.row,observations,9,42+(i-1)*43,ow-18,41)
            At(o.emblem,o.row,3,4,21,24);Fit(o.title,o.row,27,2,ow-51,17,10)
            At(o.text,o.row,27,17,ow-51,24)
        end
        At(observationNote,observations,12,218,ow-24,31)
        return g
    end
    function D.Paint(model,index,w)
        D.index=index;D.model=model;D.width=w
        local window=model and model.windows[index]
        root:Show()
        for _,p in ipairs({details,combined,observations})do p:SetShown(window~=nil)end
        empty:SetShown(window==nil)
        if not window then
            local message=model and model.recorded and (model.reads>0 and "No supported offensive windows observed in this recording." or "Aura evidence was unavailable or restricted.") or "Burst windows were not recorded for this duel."
            empty:SetText(L(message).." "..L("Known activations remain in the timeline."))
            At(empty,root,8,2,w-16,40);return 44
        end
        local g=Layout(w)
        icon:SetTexture(SpellIcon(window,model.client));name:SetText(window.name)
        status:SetText(F("%s • %d / %d",L(ns.BurstReview.Status(window)),index,#model.windows))
        prev:SetEnabled(index>1);nextButton:SetEnabled(index<#model.windows)
        local active=window.status~="activation"
        metrics[1].value:SetText(active and Time(window.finish-window.start) or "—")
        metrics[1].value:SetTextColor(unpack(violet))
        metrics[2].value:SetText(active and tostring(window.offense) or "—")
        metrics[3].value:SetText(window.first and "+"..Time(window.first) or "—")
        metrics[4].value:SetText(active and tostring(window.interrupts) or "—")
        metrics[4].value:SetTextColor(unpack(window.interrupts>0 and gold or C.pale))
        for i,b in ipairs(seq)do
            local row=window.sequence[i];if ns.Tooltips and ns.Tooltips.ClearReviewSpell and b.row~=row then ns.Tooltips.ClearReviewSpell(b)end;b.row=row;b:SetShown(row~=nil);b.time:SetShown(row~=nil)
            b.arrow:SetShown(i<7 and window.sequence[i+1]~=nil)
            if row then b.icon:SetTexture(SpellIcon(row,model.client));b.time:SetText("+"..Time(row.ms-window.start))end
        end
        sequenceTitle:SetText(L(#window.sequence>7 and "Observed sequence • first 7" or active and "Observed spell sequence" or "No confirmed active duration"))
        local rows,first,span=U.OverlapRows(model,window)
        for i,o in ipairs(overlaps)do
            local v=active and rows[i] or nil
            o.row:SetShown(v~=nil)
            if v then
                o.icon:SetTexture(SpellIcon(v,model.client));o.label:SetText(v.name)
                o.time:SetText(v.primary and (Time(v.start).." – "..Time(v.finish)) or F("%s overlap",Time(v.overlapEnd-v.overlapStart)))
                local c=Tint(v);local tw=g.cw-30
                Gradient(o.fill,c,true)
                At(o.fill,o.row,6+tw*(v.start-first)/span,33,math.max(1,tw*(v.finish-v.start)/span),5)
                o.fill:Show()
                o.intersect:SetShown(not v.primary)
                if not v.primary then
                    At(o.intersect,o.row,6+tw*(v.overlapStart-first)/span,33,math.max(1,tw*(v.overlapEnd-v.overlapStart)/span),5)
                end
            end
        end
        local count=#window.overlaps
        local note=not active and L("Duration unavailable.") or count==0 and L("No observed overlap.") or
            count==1 and F("Overlap: %s",Time(window.overlaps[1].finish-window.overlaps[1].start)) or
            count>3 and F("Showing 3 of %d observed overlaps.",count) or F("%d observed overlaps",count)
        combinedNote:SetText(note)
        local rows=U.Observations(window)
        for i,o in ipairs(obs)do
            local v=rows[i];o.row:SetShown(v~=nil)
            if v then
                local c=tones[v.kind]
                o.emblem:SetText(v.kind=="warn" and "!" or v.kind=="context" and "+" or "i")
                o.emblem:SetTextColor(unpack(c));o.title:SetText(v.title);o.text:SetText(v.body)
            end
        end
        observationNote:SetText(L(model.omitted>0 and "Some windows exceeded recording capacity." or "Observed data only • no efficiency score."))
        Layout(w)
        return g.total+8
    end
    function D.Draw(model,index,y,w)
        local h=D.Paint(model,index,w)
        At(root,parent,0,y,w,h);return y+h+8
    end
    function D.Hide()root:Hide();D.model=nil;for _,b in ipairs(seq)do b.row=nil end end
    return D
end
