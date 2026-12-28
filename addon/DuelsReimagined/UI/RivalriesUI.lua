local _,ns=...
local U={};ns.RivalriesUI=U
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
U.PresentationText,U.PresentationFormat=L,F
local S,C,W=ns.Style,ns.Style.color,ns.Widgets
local GREEN,RED={.49,.92,.30,1},{1,.28,.20,1}
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\RecordNotificationEmblems.png"
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Text(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false);return t
end
local function Fit(t,w,h) if S.ConstrainText then S.ConstrainText(t,w,h,9) end end
local function Button(p,label,fn)
    local b=S.Action(p,L(label),"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false,fontSize=13})
    b:SetScript("OnClick",fn);return b
end
local function Icon(t,index)
    local x,y=(index-1)%4*128,math.floor((index-1)/4)*128
    t:SetTexture(ART);t:SetTexCoord((x+.5)/512,(x+127.5)/512,(y+.5)/512,(y+127.5)/512)
    ns.Chrome.Sharp(t)
end
local function Name(row) return row and row.identity and (row.identity.fullName or row.identity.name) or L("Unknown opponent") end
local function Rate(row) return string.format("%.1f%%",row.rate*100) end
local function WL(row) return "|cff7deb4d"..row.wins.."|r / |cffff4733"..row.losses.."|r" end
local function Streak(n,win)
    if n==0 and win==nil then return "—" end
    if win==nil then win=n>0 end
    if math.abs(n)==1 then return L(win and "1 win" or "1 loss") end
    return F(win and "%d wins" or "%d losses",math.abs(n))
end
local function Enable(b,on) if on then b:Enable() else b:Disable() end;b:SetAlpha(on and 1 or .45) end
local function Identity(t,row,data)
    if not ns.PlayerShowcase.PaintPortrait(t,row.id,data.scope,row.identity) then Icon(t,7) end
end
local function DateText(row)
    if type(row.time)~="number" or row.time<1 or row.time>4102444800 or type(date)~="function" then return L("Date not recorded") end
    if ns.Localization and ns.Localization.Date then
        local value=ns.Localization.Date("!%d %b %Y %H:%M",row.time)
        return value and F("%s UTC",value) or L("Date not recorded")
    end
    local ok,s=pcall(date,"!%d %b %Y %H:%M",row.time)
    return ok and type(s)=="string" and F("%s UTC",s) or L("Date not recorded")
end
local function Hit(parent,fn,wheel)
    local b=CreateFrame("Button",nil,parent);b:SetAllPoints(parent)
    local hover=S.Fill(b,C.selected,"OVERLAY");hover:SetAlpha(0)
    b:SetScript("OnEnter",function()hover:SetAlpha(.18)end)
    b:SetScript("OnLeave",function()hover:SetAlpha(0)end)
    b:SetScript("OnClick",fn)
    if W.PressFeedback then W.PressFeedback(b,hover) end
    b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",wheel)
    return b
end
-- Group stateless formatting helpers so Paint captures one shared upvalue.
local paintHelpers={Name=Name,Rate=Rate,WL=WL,Streak=Streak,DateText=DateText,Glyph=S.RecordsCommandGlyph}
function U.Create(parent,changed,openProfile,wheel,design)
    local f=CreateFrame("Frame",nil,parent)
    local function Surface(p,kind,accent)if design then return design.Surface(p,kind,accent) end;return Panel(p) end
    local function Action(p,label,fn)if design then return design.Action(p,label,fn,13) end;return Button(p,label,fn) end
    local header=design and Surface(f,"header")
    local title=Text(header or f,20,C.pale);title:SetText(L("Rivalries"))
    local mark=(header or f):CreateTexture(nil,"ARTWORK");Icon(mark,1)
    local subtitle=Text(header or f,11,C.muted,"RIGHT");subtitle:SetText(L("Highlights require 5 recorded encounters"))
    local selected,sort,page,historyPage=nil,"Most duels",1,1
    local model,requested
    local pageSize,historySize=6,5
    local function Toggle(item)
        if not item then return end
        if selected==item.id then selected=nil else requested=item.id end
        historyPage=1
        changed()
    end
    local cards={}
    for i,def in ipairs({{"greatest","Greatest Rival",1},{"nemesis","Nemesis",7},{"dominant","Dominant Rivalry",6}}) do
        local p=Surface(f,"card",({1,2,1})[i]);p.icon=p:CreateTexture(nil,"ARTWORK");Icon(p.icon,def[3])
        p.title=Text(p,13,C.pale);p.title:SetText(L(def[2]));p.name=Text(p,design and 18 or 16,C.text);p.detail=Text(p,12,C.muted)
        p.key=def[1]
        p.hit=Hit(p,function()Toggle(p.item)end,wheel)
        cards[i]=p
    end
    local sortButton=Action(f,"Most duels",function()
        sort=sort=="Most duels" and "Win rate" or sort=="Win rate" and "Name" or "Most duels";page=1;selected=nil;changed()
    end)
    local hint=Text(f,12,C.muted)
    local columns=design and Surface(f,"row")
    local headers={}
    for i,label in ipairs({"Rival","Duels","W / L","Win rate","Last 5"}) do headers[i]=Text(columns or f,design and 12 or 11,C.pale,i==1 and "LEFT" or "CENTER");headers[i]:SetText(L(label)) end
    local rows={}
    for i=1,pageSize do
        local r=Surface(f,"row");r.icon=r:CreateTexture(nil,"ARTWORK");r.name=Text(r,14,C.pale);r.class=Text(r,11,C.muted)
        r.total=Text(r,14,C.text,"CENTER");r.wl=Text(r,14,C.text,"CENTER");r.rate=Text(r,14,C.text,"CENTER")
        r.last={}
        for j=1,5 do
            local cell=Surface(r,"row");cell.label=Text(cell,12,C.text,"CENTER");r.last[j]=cell
        end
        if design then
            r.selectedFill=r:CreateTexture(nil,"BACKGROUND",nil,4);r.selectedFill:SetColorTexture(.30,.19,.07,.45)
            r.selectedFill:SetPoint("TOPLEFT",r,"TOPLEFT",4,-4);r.selectedFill:SetPoint("BOTTOMRIGHT",r,"BOTTOMRIGHT",-4,4);r.selectedFill:Hide()
        end
        r.selectedMark=r:CreateTexture(nil,"OVERLAY");r.selectedMark:SetColorTexture(1,.69,.25,1)
        r.arrow=r:CreateTexture(nil,"OVERLAY")
        r.arrow:SetPoint("RIGHT",r,"RIGHT",-9,0);ns.Chrome.Sharp(r.arrow)
        r.hit=Hit(r,function()Toggle(r.item)end,wheel)
        rows[i]=r
    end
    local previous=Action(f,"Previous",function()page=math.max(1,page-1);selected=nil;changed()end)
    local nextPage=Action(f,"Next",function()page=page+1;selected=nil;changed()end)
    local pageText=Text(f,12,C.muted,"CENTER")
    local detail=Surface(f,"major")
    local detailTitle=Text(detail,18,C.pale)
    local detailInfo=Text(detail,12,C.text)
    detail.narrativeText=Text(detail,12,C.text);detail.narrativeText:SetWordWrap(true)
    local detailIcon=detail:CreateTexture(nil,"ARTWORK")
    local profileButton
    profileButton=Action(detail,"View Profile",function()
        if profileButton.CanInspect() then openProfile(selected) end
    end)
    function profileButton.CanInspect()
        return profileButton.localRival and selected and model.byId[selected] and openProfile
            and ns.CompetitiveUI.CanOpenPlayerCard(selected)
    end
    local profileHint=Text(detail,11,C.muted,"RIGHT")
    local streaks={}
    for i,label in ipairs({"Current streak","Longest win streak","Longest loss streak"}) do
        local p=Surface(detail,"card");p.title=Text(p,11,C.muted,"CENTER");p.title:SetText(L(label));p.value=Text(p,18,C.pale,"CENTER");streaks[i]=p
    end
    local recentTitle=Text(detail,15,C.pale);recentTitle:SetText(L("Recent Encounters"))
    local encounters={}
    for i=1,historySize do
        local r=Surface(detail,"row");r.icon=r:CreateTexture(nil,"ARTWORK");Icon(r.icon,1)
        r.outcome=Text(r,14,C.text);r.date=Text(r,11,C.muted);r.duration=Text(r,12,C.pale,"RIGHT");r.mode=Text(r,11,C.muted,"RIGHT");encounters[i]=r
    end
    local hp=Action(detail,"Previous",function()historyPage=math.max(1,historyPage-1);changed()end)
    local hn=Action(detail,"Next",function()historyPage=historyPage+1;changed()end)
    local ht=Text(detail,12,C.muted,"CENTER")
    local function WheelForward(b) b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",wheel) end
    for _,b in ipairs({sortButton,previous,nextPage,profileButton,hp,hn}) do WheelForward(b) end
    function f.Collapse()selected=nil;requested=nil;historyPage=1 end
    function f.Reset()f.Collapse();sort="Most duels";page=1 end
    function f.Select(id)requested=id;historyPage=1 end
    local function PaintHighlights(d,w,L,F,Name,WL)
        if header then Place(header,f,0,0,w,32) end
        Place(mark,f,design and 8 or 0,1,29,29);Place(title,f,design and 44 or 36,0,170,32);Place(subtitle,f,design and 218 or 210,0,w-(design and 226 or 210),32);Fit(subtitle,w-(design and 226 or 210),32)
        local cardW=math.floor((w-16)/3)
        for i,p in ipairs(cards) do
            local x=(i-1)*(cardW+8);local cw=i==3 and w-x or cardW
            Place(p,f,x,38,cw,84);Place(p.icon,p,6,12,56,56)
            Place(p.title,p,68,6,cw-75,19);Fit(p.title,cw-75,19)
            Place(p.name,p,68,27,cw-75,25);Fit(p.name,cw-75,25)
            Place(p.detail,p,68,54,cw-75,20);Fit(p.detail,cw-75,20)
            p.item=model.highlights[p.key];p.name:SetText(p.item and Name(p.item) or L("Not established"))
            p.detail:SetText(p.item and (p.key=="greatest" and F("%d duels",p.item.total) or WL(p.item)) or L("5 encounters required"))
            Enable(p.hit,p.item~=nil);p.icon:SetAlpha(p.item and 1 or .55)
        end
        Place(sortButton,f,w-126,130,126,26);sortButton.label:SetText(L(sort))
        Place(hint,f,0,130,w-134,26)
        hint:SetText(d.scope=="SIMULATED" and F("LOCAL TEST — %s",L(model.reason or "no rivalry data saved")) or L(model.reason or "Select a rival to view head-to-head history"))
        Fit(hint,w-134,26)
    end
    function f.Paint(d,filter,w)
        local L,F=ns.RivalriesUI.PresentationText,ns.RivalriesUI.PresentationFormat
        local Name,Rate,WL,Streak,DateText=paintHelpers.Name,paintHelpers.Rate,paintHelpers.WL,paintHelpers.Streak,paintHelpers.DateText
        model=ns.Rivalries.Evaluate(d,filter)
        local sorted=ns.Rivalries.Sorted(model,sort)
        if requested then
            selected=nil
            if model.byId[requested] then
                selected=requested;historyPage=1
                for i,row in ipairs(sorted) do if row.id==selected then page=math.ceil(i/pageSize);break end end
            end
            requested=nil
        end
        local pages=math.max(1,math.ceil(#sorted/pageSize));page=math.max(1,math.min(page,pages))
        local item=selected and model.byId[selected]
        local detailY,story,extra,dh,hpCount,visible
        if item then
            local count=#item.recent
            hpCount=math.max(1,math.ceil(count/historySize))
            historyPage=math.max(1,math.min(historyPage,hpCount))
            visible=math.min(historySize,count-(historyPage-1)*historySize)
            story=ns.Narrative and ns.Narrative.Rival(item,d)
            extra=story and 65 or 0
            dh=155+extra+visible*48+(hpCount>1 and 31 or 0)
        end
        PaintHighlights(d,w,L,F,Name,WL)
        if columns then Place(columns,f,0,158,w,23) end
        local xs={0,.35,.46,.60,.73};local ws={.35,.11,.14,.13,.27}
        for i,h in ipairs(headers) do Place(h,f,w*xs[i]+(i==1 and 8 or 0),161,w*ws[i]-(i==1 and 8 or 0),19) end
        local y=183
        for i,r in ipairs(rows) do
            local item=sorted[(page-1)*pageSize+i];r.item=item;r:SetShown(item~=nil)
            if item then
                Place(r,f,0,y,w,42);y=y+46
                Place(r.icon,r,6,5,32,32);Identity(r.icon,item,d)
                Place(r.name,r,44,2,w*.35-48,20);Fit(r.name,w*.35-48,20);r.name:SetText(Name(item))
                Place(r.class,r,44,21,w*.35-48,18);Fit(r.class,w*.35-48,18);r.class:SetText(item.identity and item.identity.class or L("Class not observed"))
                Place(r.total,r,w*.35,0,w*.11,42);r.total:SetText(item.total)
                Place(r.wl,r,w*.46,0,w*.14,42);r.wl:SetText(WL(item))
                Place(r.rate,r,w*.60,0,w*.13,42);r.rate:SetText(Rate(item))
                local cell=math.min(24,(w*.27-32)/5-2)
                for j,c in ipairs(r.last) do
                    local match=item.recent[j];c:SetShown(match~=nil)
                    Place(c,r,w*.73+4+(j-1)*(cell+2),9,cell,24);Place(c.label,c,0,0,cell,24)
                    c.label:SetText(match and L(match.outcome=="won" and "W" or "L") or "")
                    c.label:SetTextColor(unpack(match and match.outcome=="won" and GREEN or RED))
                end
                paintHelpers.Glyph(r.arrow,item.id==selected and "FoldUp" or "FoldDown",12)
                if item.id==selected then detailY=y;y=y+dh+4 end
                Place(r.selectedMark,r,0,4,3,34);r.selectedMark:SetShown(item.id==selected)
                if r.selectedFill then r.selectedFill:SetShown(item.id==selected) end
            end
        end
        if #sorted==0 and not design then y=y+22 end
        local paged=pages>1
        previous:SetShown(paged);nextPage:SetShown(paged);pageText:SetShown(paged)
        if paged then
            Place(previous,f,0,y,90,25);Place(nextPage,f,w-90,y,90,25);Place(pageText,f,92,y,w-184,25)
            pageText:SetText(page.." / "..pages);Enable(previous,page>1);Enable(nextPage,page<pages);y=y+31
        end
        -- Never keep a stale selection when the page or source changes.
        if not detailY then selected=nil;item=nil end
        detail:SetShown(item~=nil)
        if not item then return y+4 end
        local dw=w-18
        Place(detail,f,0,detailY,w,dh)
        Place(detailIcon,detail,9,8,40,40);Identity(detailIcon,item,d)
        Place(detailTitle,detail,56,5,w-190,25);Fit(detailTitle,w-190,25);detailTitle:SetText(F("Head-to-Head: %s",Name(item)))
        Place(detailInfo,detail,56,30,w-190,22);Fit(detailInfo,w-190,22);detailInfo:SetText(F("%d duels   %s   %s",item.total,WL(item),Rate(item)))
        Place(profileButton,detail,w-126,8,116,24)
        profileButton.localRival=d.scope=="LOCAL"
        local available=profileButton.CanInspect()
        Enable(profileButton,not not available)
        Place(profileHint,detail,w-148,33,138,20);Fit(profileHint,138,20);profileHint:SetText(available and "" or L("Profile unavailable"))
        local sw=math.floor((dw-12)/3)
        local values={Streak(item.streak),Streak(item.bestWin,true),Streak(item.bestLoss,false)}
        for i,p in ipairs(streaks) do
            Place(p,detail,9+(i-1)*(sw+6),61,sw,51);Place(p.title,p,4,3,sw-8,20);Fit(p.title,sw-8,20)
            Place(p.value,p,4,24,sw-8,23);Fit(p.value,sw-8,23);p.value:SetText(values[i])
            p.value:SetTextColor(unpack(i==2 and GREEN or i==3 and RED or item.streak>0 and GREEN or item.streak<0 and RED or C.pale))
        end
        detail.narrativeText:SetShown(story~=nil)
        if story then detail.narrativeText:SetText(story.body);Place(detail.narrativeText,detail,9,116,dw,59);Fit(detail.narrativeText,dw,59) end
        Place(recentTitle,detail,9,120+extra,dw,23)
        for i,r in ipairs(encounters) do
            local m=item.recent[(historyPage-1)*historySize+i];r:SetShown(m~=nil)
            if m then
                Place(r,detail,9,146+extra+(i-1)*48,dw,43);Place(r.icon,r,6,5,32,32)
                Place(r.outcome,r,44,2,dw*.48-44,20);r.outcome:SetText(L(m.outcome=="won" and "Victory" or "Defeat"));r.outcome:SetTextColor(unpack(m.outcome=="won" and GREEN or RED))
                Place(r.date,r,44,21,dw*.62-44,20);Fit(r.date,dw*.62-44,20);r.date:SetText(DateText(m))
                Place(r.duration,r,dw*.64,2,dw*.36-8,20);r.duration:SetText(ns.PersonalRecords.Format("longest",m.duration))
                Place(r.mode,r,dw*.62,21,dw*.38-8,20);Fit(r.mode,dw*.38-8,20)
                r.mode:SetText(L(m.category or "Not observed")..(m.confirmed and type(m.delta)=="number" and string.format("  %+d",m.delta) or ""))
            end
        end
        local hPaged=hpCount>1;hp:SetShown(hPaged);hn:SetShown(hPaged);ht:SetShown(hPaged)
        if hPaged then
            local yy=146+extra+visible*48
            Place(hp,detail,9,yy,90,25);Place(hn,detail,w-99,yy,90,25);Place(ht,detail,104,yy,w-208,25)
            ht:SetText(historyPage.." / "..hpCount);Enable(hp,historyPage>1);Enable(hn,historyPage<hpCount)
        end
        return y+4
    end
    return f
end
