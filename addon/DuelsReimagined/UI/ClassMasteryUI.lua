local _,ns=...
-- One reusable, bounded handbook surface. Existing Academy owns outer scroll.
local S,W,C,K=ns.Style,ns.Widgets,ns.Style.color,ns.AbilityKnowledge
local M={};ns.ClassMasteryUI=M
local tabs={"Overview","Abilities","Talents","Rotation","Matchups","Tips"}
local question="Interface\\Icons\\INV_Misc_QuestionMark"
local shadowArt="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Backgrounds\\shadow.tga"
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Readable(v)
    if type(issecretvalue)=="function" then local ok,secret=pcall(issecretvalue,v);if not ok or secret then return nil end end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...);if ok then return Readable(a),Readable(b) end
end
local function PlayerClass()
    local _,token=Call(UnitClass,"player");if type(token)=="string" then return token end
end
local function ActiveSpec(client)
    if client~="retail" then return nil end
    local api=C_SpecializationInfo
    local index=Call(api and api.GetSpecialization or GetSpecialization)
    if type(index)~="number" or index<1 then return nil end
    local id=Call(api and api.GetSpecializationInfo or GetSpecializationInfo,index)
    if type(id)=="number" then return id end
end
local function Icon(id)
    local v=Call(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,id)
    if type(v)=="number" or type(v)=="string" then return v end
    return question
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    return f
end
local function Label(p,t,size,color,role)
    local f=S.Text(p,t or "",size,color,nil,role);f:SetWordWrap(true);f:SetJustifyV("TOP");return f
end
local function Button(p,label,callback)
    local b=S.Action(p,label,"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,dark=C.window,corner=9,shine=.28,shade=.2,hover=C.gold,text=C.text,fontSize=13,minimumFont=9,tooltip=false,refitOnText=true})
    b:SetScript("OnClick",callback);return b
end
local function TextHeight(f,width,minimum)
    f:SetWidth(math.max(1,width));f:SetHeight(0)
    local value=Call(f.GetStringHeight,f)
    if type(value)~="number" or value~=value or value<=0 then return minimum end
    return math.max(minimum,math.ceil(value)+5)
end
local function Tooltip(button,id)
    if not GameTooltip or not id then return end
    GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then
        local ok=pcall(GameTooltip.SetSpellByID,GameTooltip,id)
        if ok then GameTooltip:Show();return end
    end
    GameTooltip:Hide()
end
local function Lines(values)
    local out={};for _,v in ipairs(values or {}) do out[#out+1]="• "..v end
    return table.concat(out,"\n")
end
local function Contains(specs,id)
    for _,s in ipairs(specs) do if s.id==id then return s end end
end
function M.New(parent,onLayout)
    local D={};local f=CreateFrame("Frame",nil,parent);D.frame=f;f:Hide()
    local client,class,spec,active,tab,guide,spell,rank,enemyClass,enemySpec
    local specs,accent={},C.gold
    local banner=Panel(f)
    local art=banner:CreateTexture(nil,"ARTWORK");art:SetAllPoints();art:SetTexture(shadowArt);art:SetAlpha(.7);art:Hide()
    local shade=banner:CreateTexture(nil,"ARTWORK",nil,1);shade:SetAllPoints();shade:SetColorTexture(0,0,0,.47);shade:Hide()
    local head=Label(banner,"",30,C.pale,"display")
    local tag=Label(banner,"",13,C.text)
    local specsButtons,tabButtons={},{}
    local function Refresh(reset)
        if reset then spell=nil;rank=nil end
        if onLayout then onLayout(reset) end
    end
    for i=1,4 do
        local index=i
        specsButtons[i]=Button(banner,"",function()
            if specs[index] then spec=specs[index].id;guide=K.GetHandbook(client,class,spec);Refresh(true) end
        end)
    end
    local nav=Panel(f)
    for i,name in ipairs(tabs) do
        local index=i
        tabButtons[i]=Button(nav,name,function()tab=index;Refresh(true)end)
    end
    local intro=Label(f,"",14,C.muted)
    local source=Label(f,"",11,C.muted);source:SetWordWrap(true)
    local panels={}
    for i=1,12 do
        local p=Panel(f);p:Hide()
        p.title=Label(p,"",20,C.pale,"display");p.body=Label(p,"",14,C.text)
        if p.body.SetSpacing then p.body:SetSpacing(3) end
        panels[i]=p
    end
    local icons={}
    for i=1,24 do
        local b=CreateFrame("Button",nil,f);b:Hide()
        S.Skin(b,C.nav,{corner=7,edge=C.goldDim,shine=.12,shade=.1})
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",7,-7);b.icon:SetSize(38,38)
        b.label=Label(b,"",13,C.text);b.label:SetJustifyV("MIDDLE")
        b:SetScript("OnEnter",function(self)Tooltip(self,self.spellID)end)
        b:SetScript("OnLeave",function()if GameTooltip then GameTooltip:Hide() end end)
        b:SetScript("OnHide",function(self)if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        b:SetScript("OnClick",function(self)if tab==2 and self.spellID then spell=self.spellID;rank=nil;Refresh(false) end end)
        icons[i]=b
    end
    local opponent=W.ChoiceControl(f,180);opponent:Hide()
    local enemy=W.ChoiceControl(f,180);enemy:Hide()
    local rankPick=W.ChoiceControl(f,150);rankPick:Hide()
    opponent:SetScript("OnClick",function()
        W.OpenChoices(opponent,K.Classes(client),enemyClass,function(key)
            enemyClass=key;local list=K.Specs(client,key);enemySpec=list[1] and list[1].id;Refresh(false)
        end,f)
    end)
    enemy:SetScript("OnClick",function()
        local options={};for _,v in ipairs(K.Specs(client,enemyClass)) do options[#options+1]={key=v.id,label=v.name} end
        W.OpenChoices(enemy,options,enemySpec,function(key)enemySpec=key;Refresh(false)end,f)
    end)
    rankPick:SetScript("OnClick",function()
        local choices={};for _,v in ipairs(K.HandbookRanks(client,spell)) do choices[#choices+1]={key=v.id,label="Rank "..tostring(v.rank or 1)} end
        W.OpenChoices(rankPick,choices,rank or spell,function(key)rank=key;Refresh(false)end,f)
    end)
    local function SyncIdentity()
        local newClient=ns.Client.Kind();local newClass=PlayerClass()
        local newActive=ActiveSpec(newClient)
        local changed=newClient~=client or newClass~=class
        if changed then
            client,class=newClient,newClass;spec=nil;active=nil;tab=1;spell=nil;rank=nil;enemyClass=nil;enemySpec=nil
        end
        specs=K.Specs(client,class)
        if changed or newActive~=active or not Contains(specs,spec) then
            active=newActive
            if Contains(specs,active) then spec=active
            elseif not Contains(specs,spec) then
                -- Forever hybrid builds have no guessed active specialization.
                -- Priest starts at the available guide, explicitly a selected tree.
                spec=class=="PRIEST" and 258 or specs[1] and specs[1].id
            end
        end
        tab=tab or 1;guide=K.GetHandbook(client,class,spec)
        if not enemyClass then enemyClass=client=="forever" and "MAGE" or "WARRIOR";enemySpec=client=="forever" and 64 or 71 end
    end
    function D.Open()
        SyncIdentity();f:Show()
    end
    f:SetScript("OnEvent",function()SyncIdentity();Refresh(true)end)
    f:HookScript("OnShow",function()
        if ns.Client.IsRetail() then pcall(f.RegisterEvent,f,"PLAYER_SPECIALIZATION_CHANGED") end
        SyncIdentity()
    end)
    f:HookScript("OnHide",function()
        f:UnregisterAllEvents();W.CloseChoices()
    end)
    function D.Layout(w)
        w=math.max(1,w);f:SetWidth(w)
        for _,p in ipairs(panels) do p:Hide() end
        for _,b in ipairs(icons) do b:Hide() end
        opponent:Hide();enemy:Hide();rankPick:Hide()
        local selected=Contains(specs,spec)
        accent=guide and guide.theme or C.gold
        local title=selected and (selected.name.." "..(K.ClassName(class) or "")) or "Class Mastery"
        head:SetText(title);tag:SetText((guide and guide.tagline or "YOUR PERSONAL PVP HANDBOOK").."  •  "..(client=="retail" and "Retail" or client=="forever" and "Forever / selected talent tree" or "Unsupported client"))
        head:SetTextColor(unpack(accent))
        art:SetShown(guide~=nil);shade:SetShown(guide~=nil)
        At(banner,f,0,0,w,150);At(head,banner,15,12,w-30,44);At(tag,banner,16,56,w-32,32)
        local sw=math.max(1,math.min(180,(w-32-6*math.max(0,#specs-1))/math.max(1,#specs)))
        for i,b in ipairs(specsButtons) do
            local item=specs[i];b:SetShown(item~=nil)
            if item then b.label:SetText((item.id==spec and "• " or "")..item.name);b.label:SetTextColor(unpack(item.id==spec and accent or C.text));At(b,banner,15+(i-1)*(sw+6),110,sw,30) end
        end
        local columns=w>=670 and 6 or 3;local nh=columns==6 and 38 or 72
        At(nav,f,0,156,w,nh);local tw=(w-12-5*(columns-1))/columns
        for i,b in ipairs(tabButtons) do
            b.label:SetTextColor(unpack(i==tab and C.gold or C.text));b.label:SetText((i==tab and "• " or "")..tabs[i])
            At(b,nav,6+((i-1)%columns)*(tw+5),4+math.floor((i-1)/columns)*34,tw,30)
        end
        local y=156+nh+12;local pi,ii=0,0
        local function Card(x,top,width,titleText,body,min)
            pi=pi+1;local p=assert(panels[pi],"handbook panel limit")
            p.title:SetText(titleText);p.body:SetText(body or "")
            local th=TextHeight(p.title,width-24,28);local bh=TextHeight(p.body,width-24,26)
            local h=math.max(min or 0,th+bh+29)
            At(p,f,x,top,width,h);At(p.title,p,12,8,width-24,th);At(p.body,p,12,th+12,width-24,h-th-20);p:Show();return h
        end
        local function Full(titleText,body,min)
            y=y+Card(0,y,w,titleText,body,min)+10
        end
        local function Pair(a,b)
            if w<650 then Full(a[1],a[2]);Full(b[1],b[2]);return end
            local cw=(w-10)/2
            y=y+math.max(Card(0,y,cw,a[1],a[2]),Card(cw+10,y,cw,b[1],b[2]))+10
        end
        local function SpellRow(items,selectedID)
            local cols=math.max(1,math.min(3,math.floor(w/180)));local bw=(w-8*(cols-1))/cols
            for i,v in ipairs(items) do
                ii=ii+1;local b=assert(icons[ii],"handbook icon limit")
                b.spellID=v[1];b.icon:SetTexture(Icon(v[1]));b.label:SetText(v[2])
                b.label:SetTextColor(unpack(v[1]==selectedID and accent or C.text))
                At(b,f,((i-1)%cols)*(bw+8),y+math.floor((i-1)/cols)*57,bw,51)
                At(b.label,b,51,5,bw-57,41);b:Show()
            end
            y=y+math.ceil(#items/cols)*57+5
        end
        if not guide then
            intro:SetText("Guide availability");At(intro,f,0,y,w,24);y=y+30
            Full("Guide under review",selected and "This specialization's handbook has not been published in this test build. Select another specialization of your own class if available." or "Your class or game version could not be identified. No other class guide will be substituted.")
            source:SetText("No guide content available for this selection.");At(source,f,0,y,w,26);f:SetHeight(y+32);return y+32
        end
        intro:SetText("Research preview  •  "..tabs[tab].."  •  Information may change with talents and patches.")
        At(intro,f,0,y,w,24);y=y+30
        if tab==1 then
            Full("Playstyle overview",guide.overview.."\n\nWin condition: "..guide.win,118)
            Full("Featured abilities","Hover an icon for the in-game spell tooltip. Availability depends on your learned spells.",62)
            SpellRow(guide.featured)
            local steps={};for i,v in ipairs(guide.steps) do steps[#steps+1]=i..". "..v[1].."\n"..v[2] end
            Full("How to win duels",table.concat(steps,"\n\n"),128)
            Pair({"Common mistakes",Lines(guide.mistakes)},{"Key reminders",Lines(guide.reminders)})
        elseif tab==2 then
            local first
            for _,g in ipairs(guide.abilities) do
                Full(g[1],"Select an ability to read about its role.",56)
                local items={};for i=2,#g do items[#items+1]=g[i];first=first or g[i][1] end
                spell=spell or first;SpellRow(items,spell)
            end
            local row=K.Get(client,rank or spell)
            if row then
                local label="Selected ability";for _,g in ipairs(guide.abilities) do for i=2,#g do if g[i][1]==spell then label=g[i][2] end end end
                local ranks=K.HandbookRanks(client,spell)
                if #ranks>1 then rankPick.label:SetText("Rank "..tostring(row.rank or 1).." (preview)");At(rankPick,f,0,y,math.min(180,w),28);rankPick:Show();y=y+35 end
                Full(label.."  •  "..K.CategoryText(row),row.purpose.."\n\nPvP usage: "..row.focus.."\n\nSpell ID: "..row.id..(row.rank and ("  •  Rank "..row.rank) or "").."\nReference entry only; not a claim that you have learned this spell.")
            end
        elseif tab==3 then
            Full("Talent builds","Recommended duel loadouts are still being verified. No fabricated tree or import string is provided.")
            for _,v in ipairs(guide.talents) do Full(v[1],v[2],70) end
            Full("Stat priorities",guide.stats,90)
        elseif tab==4 then
            for _,r in ipairs(guide.rotation) do
                Full(r[1],r[4],80);SpellRow({r[2],r[3]})
            end
            Full("Offensive priorities",Lines({guide.steps[1][2],guide.steps[2][2],guide.steps[3][2]}))
            Full("Adapt to the duel","These examples are contextual choices, not a fixed rotation. Check your learned abilities and opponent responses.")
        elseif tab==5 then
            opponent.label:SetText(K.ClassName(enemyClass) or "Opponent class")
            local es=Contains(K.Specs(client,enemyClass),enemySpec)
            enemy.label:SetText(es and es.name or "Opponent specialization")
            local cw=(w-8)/2;At(opponent,f,0,y,cw,30);At(enemy,f,cw+8,y,cw,30);opponent:Show();enemy:Show();y=y+39
            local match=guide.matchups[enemyClass] and guide.matchups[enemyClass][enemySpec]
            if match then
                Full(guide.title.." vs "..(es and es.name or "").." "..(K.ClassName(enemyClass) or ""),match.strategy,90)
                Pair({"Enemy abilities to watch",match.threats},{"Defensive responses",match.response})
                Full("Counterattack opportunities",match.opportunity)
            else
                Full("Matchup under review","A source-backed guide for this exact specialization pairing is not available yet. No generic strategy has been substituted.")
            end
        else
            for _,tip in ipairs(guide.tips) do Full(tip[1],tip[2],76) end
            Pair({"Common mistakes",Lines(guide.mistakes)},{"Practice focus",Lines(guide.reminders)})
        end
        Full("Sources & last reviewed","Reviewed "..guide.checked.."  •  "..guide.status.."\n"..table.concat(guide.sources,"\n"),100)
        source:SetText("Guide content only. No live combat instructions, rating changes or automatic talent changes.");At(source,f,0,y,w,32)
        f:SetHeight(y+38);return y+38
    end
    return D
end
