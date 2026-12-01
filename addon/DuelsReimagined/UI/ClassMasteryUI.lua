local _,ns=...
-- One handbook renderer; Academy still owns scrolling, navigation and lifecycle.
local S,W,C,K=ns.Style,ns.Widgets,ns.Style.color,ns.AbilityKnowledge
local M={};ns.ClassMasteryUI=M
local tabs={"Overview","Abilities","Talents","Rotation","Matchups","Tips"}
local iconRoot="Interface\\Icons\\"
local question=iconRoot.."INV_Misc_QuestionMark"
local artRoot="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Academy\\"
local tabArt={"INV_Misc_Book_09","INV_Sword_04","Ability_Marksmanship","Ability_Warrior_Whirlwind","Ability_DualWield","INV_Misc_Note_01"}
local headingArt={overview="Spell_Shadow_Shadowform",featured="INV_Misc_Book_09",steps="Ability_DualWield",mistakes="Spell_Holy_Excorcism",reminders="INV_Misc_Note_01",Offensive="INV_Sword_04",Defensive="Spell_Holy_PowerWordShield",["Crowd Control"]="Spell_Shadow_PsychicScream",Utility="Spell_Arcane_Blink",talents="INV_Misc_Book_09",stats="INV_Misc_Gem_Amethyst_02",rotation="Ability_Warrior_Whirlwind",opponent="Ability_DualWield",tips="INV_Misc_Note_01",sources="INV_Misc_Book_09"}
local priestSpecIcons={[256]=17,[257]=2050,[258]=15407}
local purple={.72,.45,1};local green={.65,.88,.40};local red={1,.52,.45}
-- Native Blizzard specialization artwork; no bundled images required.
-- Names are from Blizzard_ClassSpecializationsFrame.lua (Retail).
local priestAtlases={"spec-thumbnail-priest-discipline","spec-thumbnail-priest-holy","spec-thumbnail-priest-shadow"}
local priestAccents={[256]={.82,.74,.55},[257]={1,.82,.39},[258]=purple}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Readable(v)
    if type(issecretvalue)=="function" then local ok,secret=pcall(issecretvalue,v);if not ok or secret then return nil end end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...);if ok then return Readable(a),Readable(b),Readable(c),Readable(d),Readable(e) end
end
local function PlayerClass()local _,token=Call(UnitClass,"player");if type(token)=="string" then return token end end
local function ActiveSpec(client)
    if client~="retail" then return nil end
    local api=C_SpecializationInfo
    local index=Call(api and api.GetSpecialization or GetSpecialization)
    if type(index)~="number" or index<1 then return nil end
    local id=Call(api and api.GetSpecializationInfo or GetSpecializationInfo,index)
    if type(id)=="number" then return id end
end
local function Icon(id)
    if not id then return question end
    local v=Call(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,id)
    if type(v)=="number" or type(v)=="string" then return v end
    return question
end
local function SpecIcon(id)
    local found,_,_,v=Call(C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfoByID or GetSpecializationInfoByID,id)
    if found==id and (type(v)=="number" or type(v)=="string") then return v end
    if priestSpecIcons[id] then return Icon(priestSpecIcons[id]) end
    return question
end
local function Sharp(t)if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(t) end end
local function Texture(p,layer,sub)
    local t=p:CreateTexture(nil,layer or "ARTWORK",nil,sub or 0);Sharp(t);return t
end
local function AtlasInfo(name)
    local info=Call(C_Texture and C_Texture.GetAtlasInfo,name)
    if type(info)~="table" then return nil end
    local w,h=Readable(info.width),Readable(info.height)
    if type(w)~="number" or type(h)~="number" or w<=0 or h<=0 or w~=w or h~=h then return nil end
    return info
end
local function NativeArt(t,p,name,x,y,w,h)
    local info=AtlasInfo(name)
    t:Hide()
    if not info or type(t.SetAtlas)~="function" then return false end
    local ok=pcall(t.SetAtlas,t,name,false)
    if not ok then return false end
    -- Fit within slot without stretching or sampling outside the atlas.
    local scale=math.min(w/info.width,h/info.height)
    local aw,ah=info.width*scale,info.height*scale
    At(t,p,x+(w-aw)/2,y+(h-ah)/2,aw,ah)
    t:SetVertexColor(1,1,1,1);t:Show()
    return true
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,{.055,.046,.071,1},{corner=10,edge=C.goldDim,light={.22,.13,.31,1},dark=C.window,shine=.17,shade=.18,rim=.9})
    return f
end
local function Label(p,t,size,color)
    local f=S.Text(p,t or "",size,color);f:SetWordWrap(true);f:SetJustifyV("TOP");return f
end
local function Button(p,label,callback)
    local b=S.Action(p,label,"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,dark=C.window,corner=9,shine=.30,shade=.2,hover=C.gold,text=C.text,fontSize=14,minimumFont=9,tooltip=false,refitOnText=true,labelLeft=32,labelRight=7})
    b:SetScript("OnClick",callback)
    b.symbol=Texture(b,"ARTWORK",1);b.symbol:SetPoint("LEFT",b,"LEFT",8,0);b.symbol:SetSize(20,20)
    b.selectedFill=Texture(b,"BACKGROUND",4);b.selectedFill:SetPoint("TOPLEFT",b,"TOPLEFT",3,-3);b.selectedFill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-3,3);b.selectedFill:Hide()
    b.selectedRim=S.SkinMask(b,purple,"rim","OVERLAY",1,9,0);b.selectedRim:SetAlpha(0)
    b.selectedBar=Texture(b,"OVERLAY",2);b.selectedBar:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",8,2);b.selectedBar:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-8,2);b.selectedBar:SetHeight(2);b.selectedBar:Hide()
    return b
end
local function Select(b,yes,col)
    col=col or purple
    b.selectedFill:SetColorTexture(col[1],col[2],col[3],.22);b.selectedFill:SetShown(yes)
    b.selectedBar:SetColorTexture(col[1],col[2],col[3],.95);b.selectedBar:SetShown(yes)
    for _,t in ipairs(b.selectedRim.regions or {}) do t:SetVertexColor(col[1],col[2],col[3],1) end
    b.selectedRim:SetAlpha(yes and 1 or 0)
    b.label:SetTextColor(unpack(yes and C.pale or C.text))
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
    if GameTooltip.SetSpellByID then local ok=pcall(GameTooltip.SetSpellByID,GameTooltip,id);if ok then GameTooltip:Show();return end end
    GameTooltip:Hide()
end
local function Lines(values,bullet)
    local out={};for _,v in ipairs(values or {}) do out[#out+1]=(bullet or "•").."  "..v end;return table.concat(out,"\n\n")
end
local function Contains(specs,id)for _,s in ipairs(specs) do if s.id==id then return s end end end
local function ArtCrop(t,asset,w,h,aspect)
    t:SetTexture(artRoot..asset..".png")
    local target=w/math.max(1,h);local u,v=1,1
    if target>aspect then v=aspect/target else u=target/aspect end
    t:SetTexCoord((1-u)/2,(1+u)/2,(1-v)/2,(1+v)/2)
end
function M.New(parent,onLayout)
    local D={};local f=CreateFrame("Frame",nil,parent);D.frame=f;f:Hide()
    local client,class,spec,active,tab,guide,spell,rank,enemyClass,enemySpec
    local specs,accent={},purple
    local banner=Panel(f)
    local classArt={}
    for i=1,3 do classArt[i]=Texture(banner,"ARTWORK");classArt[i]:Hide() end
    local head=Label(banner,"",30,C.pale);local tag=Label(banner,"",12,C.text)
    local emblem=Texture(banner,"ARTWORK",2)
    local specsButtons,tabButtons={},{}
    local function Refresh(reset)
        if reset then spell=nil;rank=nil end
        if onLayout then onLayout(reset) end
    end
    for i=1,4 do local index=i
        specsButtons[i]=Button(banner,"",function()
            if specs[index] then spec=specs[index].id;guide=K.GetHandbook(client,class,spec);Refresh(true) end
        end)
    end
    local nav=Panel(f)
    for i,name in ipairs(tabs) do local index=i
        local b=Button(nav,name,function()tab=index;Refresh(true)end);b.symbol:SetTexture(iconRoot..tabArt[i]);tabButtons[i]=b
    end
    local intro=Label(f,"",12,C.muted);local source=Label(f,"",11,C.muted)
    local section=Label(f,"",20,C.pale)
    local panels={}
    for i=1,20 do
        local p=Panel(f);p:Hide()
        p.title=Label(p,"",19,C.pale);p.body=Label(p,"",13,C.text)
        if p.body.SetSpacing then p.body:SetSpacing(2) end
        p.symbol=Texture(p,"ARTWORK",2);p.rule=Texture(p,"ARTWORK",1);p.art=Texture(p,"ARTWORK",0);p.art:Hide()
        panels[i]=p
    end
    local icons={}
    for i=1,32 do
        local b=CreateFrame("Button",nil,f);b:Hide()
        S.Skin(b,{.11,.085,.14,1},{corner=8,edge=C.goldDim,shine=.17,shade=.15})
        b.icon=Texture(b,"ARTWORK",1);b.label=Label(b,"",14,C.pale);b.description=Label(b,"",12,C.text)
        b.highlight=S.FeedbackOverlay(b,{corner=8,fill=purple,edge=purple,shine=.3,rim=1})
        b:SetScript("OnEnter",function(self) self.highlight:SetAlpha(1);Tooltip(self,self.spellID) end)
        b:SetScript("OnLeave",function(self)self.highlight:SetAlpha(self.chosen and .85 or 0);if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then GameTooltip:Hide() end end)
        b:SetScript("OnHide",function(self)if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        b:SetScript("OnClick",function(self)if tab==2 and self.spellID then spell=self.spellID;rank=nil;Refresh(false) end end)
        icons[i]=b
    end
    local arrows={};for i=1,12 do local l=Label(f,"»",22,C.pale);l:SetJustifyH("CENTER");l:Hide();arrows[i]=l end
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
        local newClient=ns.Client.Kind();local newClass=PlayerClass();local newActive=ActiveSpec(newClient)
        local changed=newClient~=client or newClass~=class
        if changed then client,class=newClient,newClass;spec=nil;active=nil;tab=1;spell=nil;rank=nil;enemyClass=nil;enemySpec=nil end
        specs=K.Specs(client,class)
        if changed or newActive~=active or not Contains(specs,spec) then
            active=newActive
            if Contains(specs,active) then spec=active
            elseif not Contains(specs,spec) then spec=class=="PRIEST" and 258 or specs[1] and specs[1].id end
        end
        tab=tab or 1;guide=K.GetHandbook(client,class,spec)
        if not enemyClass then enemyClass=client=="forever" and "MAGE" or "WARRIOR";enemySpec=client=="forever" and 64 or 71 end
    end
    function D.Open()SyncIdentity();f:Show() end
    f:SetScript("OnEvent",function()SyncIdentity();Refresh(true)end)
    f:HookScript("OnShow",function()if ns.Client.IsRetail() then pcall(f.RegisterEvent,f,"PLAYER_SPECIALIZATION_CHANGED") end;SyncIdentity()end)
    f:HookScript("OnHide",function()f:UnregisterAllEvents();W.CloseChoices()end)
    function D.Layout(w)
        w=math.max(1,w);f:SetWidth(w)
        for _,p in ipairs(panels) do p:Hide() end
        for _,b in ipairs(icons) do b:Hide() end
        for _,l in ipairs(arrows) do l:Hide() end
        opponent:Hide();enemy:Hide();rankPick:Hide();section:Hide()
        local selected=Contains(specs,spec)
        accent=class=="PRIEST" and (priestAccents[spec] or C.gold) or C.gold
        head:SetText(selected and (selected.name.." "..(K.ClassName(class) or "")) or "Class Mastery")
        head:SetTextColor(unpack(C.pale));tag:SetText((guide and guide.tagline or "YOUR PERSONAL PVP HANDBOOK").."  •  "..(client=="retail" and "Retail" or client=="forever" and "Forever / selected tree" or "Unsupported client"))
        local wide=w>=740;local bannerH=wide and 142 or 148
        At(banner,f,0,0,w,bannerH)
        for _,t in ipairs(classArt) do t:Hide() end
        local hasClassArt=false
        if class=="PRIEST" and w>=740 then
            local available=true
            for _,name in ipairs(priestAtlases) do if not AtlasInfo(name) then available=false end end
            if available then
                local aw=math.floor(w*.53);local tile=aw/3
                hasClassArt=true
                for i,t in ipairs(classArt) do
                    if not NativeArt(t,banner,priestAtlases[i],w-aw-6+(i-1)*tile,4,tile-2,bannerH-8) then hasClassArt=false end
                end
            end
            if not hasClassArt then for _,t in ipairs(classArt) do t:Hide() end end
        end
        emblem:SetTexture(SpecIcon(spec));local es=wide and 54 or 36;At(emblem,banner,14,17,es,es)
        local tx=24+es;local titleW=hasClassArt and math.max(120,w*.46-tx) or w-tx-8
        At(head,banner,tx,13,titleW,42);S.ConstrainText(head,titleW,42,18)
        At(tag,banner,tx,58,titleW,34);S.ConstrainText(tag,titleW,34,10)
        local sw=math.max(1,math.min(166,(w-28-6*math.max(0,#specs-1))/math.max(1,#specs)))
        for i,b in ipairs(specsButtons) do local item=specs[i];b:SetShown(item~=nil)
            if item then b.label:SetText(item.name);b.symbol:SetTexture(SpecIcon(item.id));Select(b,item.id==spec,accent);At(b,banner,14+(i-1)*(sw+6),bannerH-43,sw,34) end
        end
        local columns=w>=670 and 6 or 3;local nh=columns==6 and 42 or 78
        At(nav,f,0,bannerH+5,w,nh);local tw=(w-10-4*(columns-1))/columns
        for i,b in ipairs(tabButtons) do Select(b,i==tab,C.gold);At(b,nav,5+((i-1)%columns)*(tw+4),4+math.floor((i-1)/columns)*36,tw,34) end
        local y=bannerH+nh+13;local pi,ii,ai=0,0,0;local gap=10
        local function Take(title,key,body,color)
            pi=pi+1;local p=assert(panels[pi],"handbook panel limit")
            p.title:SetText(title);p.body:SetText(body or "");p.body:Show();p.title:SetTextColor(unpack(color or C.pale));p.symbol:SetTexture(iconRoot..(headingArt[key] or headingArt.tips));p.symbol:Show();p.art:Hide();p.rule:SetColorTexture(accent[1],accent[2],accent[3],.55)
            return p
        end
        local function Card(x,top,width,title,body,key,min,asset,color)
            local p=Take(title,key,body,color);local native=asset=="native-shadow"
            local aw=asset and width>=310 and (not native or AtlasInfo(priestAtlases[3])) and math.min(width*.34,(native or asset=="shadow-story") and 330 or 145) or 0
            local lx=aw>0 and aw+15 or 12;local bw=math.max(1,width-lx-12)
            local th=TextHeight(p.title,bw-27,24);local bh=TextHeight(p.body,bw,26)
            local h=math.max(min or 0,th+bh+29)
            At(p,f,x,top,width,h);At(p.symbol,p,lx,9,22,22);At(p.title,p,lx+28,7,bw-28,th)
            At(p.rule,p,lx,th+9,bw,1);At(p.body,p,lx,th+14,bw,h-th-21)
            if aw>0 then
                if native then
                    if not NativeArt(p.art,p,priestAtlases[3],3,3,aw,h-6) then
                        -- Reclaim the slot if the texture cannot be shown.
                        p:Hide();pi=pi-1
                        return Card(x,top,width,title,body,key,min,nil,color)
                    end
                else
                    p.art:SetVertexColor(1,1,1,1)
                    At(p.art,p,3,3,aw,h-6);ArtCrop(p.art,asset,aw,h-6,asset=="shadow-story" and 2 or 1);p.art:Show()
                end
            end
            p:Show();return h
        end
        local function Full(title,body,key,min,asset,color)y=y+Card(0,y,w,title,body,key,min,asset,color)+gap end
        local function Pair(a,b)
            if not wide then Full(unpack(a));Full(unpack(b));return end
            local cw=(w-gap)/2;y=y+math.max(Card(0,y,cw,unpack(a)),Card(cw+gap,y,cw,unpack(b)))+gap
        end
        local function IconCard(x,top,bw,h,v,mode,selectedID)
            ii=ii+1;local b=assert(icons[ii],"handbook icon limit");b.spellID=v[1];b.icon:SetTexture(Icon(v[1]));b.label:SetText(v[2]);b.chosen=v[1]==selectedID;b.highlight:SetAlpha(b.chosen and .85 or 0)
            b.label:SetTextColor(unpack(b.chosen and accent or C.pale));At(b,f,x,top,bw,h)
            if mode=="grid" or mode=="sequence" then
                local sz=math.min(43,math.max(20,bw-14));At(b.icon,b,(bw-sz)/2,7,sz,sz);b.label:SetJustifyH("CENTER");At(b.label,b,3,sz+11,bw-6,h-sz-12);b.description:Hide()
            else
                local sz=math.min(45,h-14);At(b.icon,b,8,8,sz,sz);b.label:SetJustifyH("LEFT");At(b.label,b,sz+16,7,bw-sz-24,24)
                local row=K.Get(client,v[1]);b.description:SetText(v[3] or (row and row.purpose) or "");At(b.description,b,sz+16,32,bw-sz-24,h-36);b.description:Show()
            end
            b:Show();return b
        end
        local function Featured(items)
            section:SetText("Featured Abilities");At(section,f,4,y,w-8,26);section:Show();y=y+30
            local cols=wide and 3 or (w>=450 and 2 or 1);local bw=(w-gap*(cols-1))/cols
            local index=1
            while index<=#items do
                local rowH=80;local row={}
                for col=1,cols do
                    local item=items[index];if not item then break end
                    local b=IconCard((col-1)*(bw+gap),y,bw,96,item,"featured")
                    local textW=math.max(1,bw-69)
                    local th=TextHeight(b.label,textW,20)
                    local dh=TextHeight(b.description,textW,30)
                    At(b.label,b,61,7,textW,th);At(b.description,b,61,th+11,textW,dh)
                    rowH=math.max(rowH,th+dh+19)
                    row[#row+1]=b;index=index+1
                end
                for _,b in ipairs(row) do b:SetHeight(rowH) end
                y=y+rowH+gap
            end
        end
        local function Sequence(x,top,width,r)
            local h=Card(x,top,width,r[1],r[4],"rotation",75)
            local rowTop=top+h+5;local bw=math.max(1,(width-38)/2)
            IconCard(x,rowTop,bw,86,r[2],"sequence");IconCard(x+bw+38,rowTop,bw,86,r[3],"sequence")
            ai=ai+1;local l=arrows[ai];l:SetText("/");At(l,f,x+bw,rowTop+28,38,30);l:Show()
            return h+96
        end
        if not guide then
            intro:SetText("Guide availability");At(intro,f,0,y,w,22);y=y+28
            Full("Guide under review",selected and "This specialization's handbook has not been published in this test build. Select another specialization of your own class if available." or "Your class or game version could not be identified. No other class guide will be substituted.","overview",112)
            source:SetText("No guide content available for this selection.");At(source,f,0,y,w,26);f:SetHeight(y+32);return y+32
        end
        intro:SetText("Research preview  •  "..tabs[tab].."  •  Not live verified");At(intro,f,4,y,w-8,20);y=y+24
        if tab==1 then
            local o=guide.overviewPage
            Full(client=="retail" and "Master the Void" or "Master Shadow Magic",o.overview.."\n\n|cffffd36aWin condition:|r "..o.win,"overview",124,"native-shadow")
            Featured(o.featured)
            local steps={};for i,item in ipairs(o.steps) do steps[#steps+1]="|cffffd36a"..i..". "..item[1].."|r\n"..item[2] end
            local st=table.concat(steps,"\n\n")
            if w>=900 then
                local cw=(w-2*gap)/3
                local first=pi+1
                local a=Card(0,y,cw,"How to win duels",st,"steps",134)
                local b=Card(cw+gap,y,cw,"Common mistakes",Lines(o.mistakes,"×"),"mistakes",134,nil,red)
                local c=Card(2*(cw+gap),y,cw,"Key reminders",Lines(o.reminders,"•"),"reminders",134,nil,green)
                local h=math.max(a,b,c)
                for i=first,pi do panels[i]:SetHeight(h) end
                y=y+h+gap
            else
                Full("How to win duels",st,"steps",100)
                Pair({"Common mistakes",Lines(o.mistakes,"×"),"mistakes"},{"Key reminders",Lines(o.reminders,"•"),"reminders"})
            end
            Full("Community Perspective",o.community.."\n\n"..o.communityContext,"tips",82)
        elseif tab==2 then
            local left=wide and math.floor(w*.56) or w;local right=w-left-gap;local top=y;local leftY=y;local name
            for _,g in ipairs(guide.abilities) do
                if not spell and g[2] then spell=g[2][1] end
                for i=2,#g do if g[i][1]==spell then name=g[i][2] end end
                local p=Take(g[1],g[1],"")
                local cols=math.max(1,math.min(#g-1,math.floor((left-20)/84)));local bw=(left-20-6*(cols-1))/cols
                local height=43+math.ceil((#g-1)/cols)*88
                At(p,f,0,leftY,left,height);At(p.symbol,p,10,8,20,20);At(p.title,p,36,7,left-48,26);At(p.rule,p,10,33,left-20,1);p.body:Hide();p:Show()
                for i=2,#g do local j=i-2;IconCard(10+(j%cols)*(bw+6),leftY+40+math.floor(j/cols)*88,bw,81,g[i],"grid",spell) end
                leftY=leftY+height+gap
            end
            local x=wide and left+gap or 0;local detailW=wide and right or w;local detailY=wide and top or leftY
            local row=K.Get(client,rank or spell)
            if row then
                local display={rank or spell,name or "Selected ability"};IconCard(x,detailY,detailW,92,display,"featured",nil);detailY=detailY+102
                local ranks=K.HandbookRanks(client,spell)
                if #ranks>1 then rankPick.label:SetText("Rank "..tostring(row.rank or 1).." (preview)");At(rankPick,f,x,detailY,math.min(180,detailW),30);rankPick:Show();detailY=detailY+39 end
                detailY=detailY+Card(x,detailY,detailW,"PvP Usage",row.focus,"rotation",90)+gap
                detailY=detailY+Card(x,detailY,detailW,"Ability role",K.CategoryText(row).."\n"..row.purpose,"overview",92)+gap
                detailY=detailY+Card(x,detailY,detailW,"Reference details","Spell ID: "..row.id..(row.rank and ("  •  Rank "..row.rank) or "").."\nAvailability depends on your learned abilities.","sources",78)+gap
            end
            y=math.max(leftY,detailY)
        elseif tab==3 then
            Full("Talent builds","Verified duel loadouts and talent-tree previews are not available yet. We will not substitute leveling or arena builds as confirmed duel builds.","talents",76)
            local left=wide and math.floor(w*.55) or w;local right=w-left-gap;local top=y
            local lh=Card(0,y,left,"Build preview","|cffffd36aUnder review|r\n\nExact node layout, point allocation and client-specific build recommendations are pending verification.","talents",140)
            local ty=wide and top or y+lh+gap;local x=wide and left+gap or 0;local rw=wide and right or w
            for _,v in ipairs(guide.talents) do ty=ty+Card(x,ty,rw,v[1],v[2],"talents",65)+gap end
            if wide then local sy=top+lh+gap;local sh=Card(0,sy,left,"Stat priorities",guide.stats,"stats",120);y=math.max(ty,sy+sh+gap)
            else y=ty;Full("Stat priorities",guide.stats,"stats",100) end
        elseif tab==4 then
            local left=wide and math.floor(w*.56) or w;local right=w-left-gap;local ly=y;local top=y
            for _,r in ipairs(guide.rotation) do ly=ly+Sequence(0,ly,left,r)+gap end
            local x=wide and left+gap or 0;local ry=wide and top or ly;local rw=wide and right or w
            ry=ry+Card(x,ry,rw,"Offensive priorities",Lines({guide.steps[1][2],guide.steps[2][2],guide.steps[3][2]}),"rotation",120)+gap
            ry=ry+Card(x,ry,rw,"Defensive planning","These are contextual choices, not a required cast order. Check your learned abilities and the opponent's response.","Defensive",90)+gap
            ry=ry+Card(x,ry,rw,"Key notes",Lines(guide.reminders,"✓"),"reminders",110)+gap;y=math.max(ly,ry)
        elseif tab==5 then
            opponent.label:SetText(K.ClassName(enemyClass) or "Opponent class");local es=Contains(K.Specs(client,enemyClass),enemySpec);enemy.label:SetText(es and es.name or "Opponent specialization")
            local cw=(w-8)/2;At(opponent,f,0,y,cw,30);At(enemy,f,cw+8,y,cw,30);opponent:Show();enemy:Show();y=y+39
            local match=guide.matchups[enemyClass] and guide.matchups[enemyClass][enemySpec]
            local title=guide.title.."  vs  "..(es and es.name or "").." "..(K.ClassName(enemyClass) or "")
            if match then Full(title,match.strategy,"opponent",115,"shadow-story");Pair({"Enemy abilities to watch",match.threats,"Offensive"},{"Defensive responses",match.response,"Defensive"});Full("Counterattack opportunities",match.opportunity,"rotation",86)
            else Full(title,"A source-backed guide for this exact specialization pairing is not available yet. No generic strategy has been substituted.","opponent",110,"shadow-story") end
        else
            local list={};for _,tip in ipairs(guide.tips) do list[#list+1]="|cffffd36a"..tip[1].."|r\n"..tip[2] end
            local first=list[1] or "";local rest={};for i=2,#list do rest[#rest+1]=list[i] end
            Pair({"Advanced techniques",first,"tips",100},{"Situational tricks",table.concat(rest,"\n\n"),"Utility",100})
            Pair({"Common mistakes",Lines(guide.mistakes,"×"),"mistakes",110},{"Key reminders",Lines(guide.reminders,"✓"),"reminders",110})
            Full("Practice focus",Lines(guide.reminders),"steps",105,"shadow-practice")
        end
        local reviewed,links=guide.checked,table.concat(guide.sources,"\n")
        if tab==1 and guide.overviewPage then
            reviewed=guide.overviewPage.checked
            links=links.."\n"..table.concat(guide.overviewPage.sources,"\n")
        end
        Full("Sources & last reviewed","Reviewed "..reviewed.."  •  "..guide.status.."\n"..links,"sources",90)
        source:SetText("Guide content only. No live combat instructions or automatic talent changes.");At(source,f,3,y,w-6,28);f:SetHeight(y+34);return y+34
    end
    return D
end
