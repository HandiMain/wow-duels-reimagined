local _,ns=...
-- One handbook renderer; Academy still owns scrolling, navigation and lifecycle.
local S,W,C,K=ns.Style,ns.Widgets,ns.Style.color,ns.AbilityKnowledge
local M={};ns.ClassMasteryUI=M
local tabs={"Overview","Abilities","Builds","Combat","Matchups"}
local iconRoot="Interface\\Icons\\"
local question=iconRoot.."INV_Misc_QuestionMark"
local artRoot="Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Academy\\"
-- Original approved navigation glyphs. Specializations use client artwork.
local emblemAtlas="Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DRMasteryEmblems.png"
local tabArt={1,2,3,4,5}
local headingArt={overview="Spell_Shadow_Shadowform",featured="INV_Misc_Book_09",steps="Ability_DualWield",mistakes="Spell_Holy_Excorcism",reminders="INV_Misc_Note_01",Offensive="INV_Sword_04",Defensive="Spell_Holy_PowerWordShield",["Crowd Control"]="Spell_Shadow_PsychicScream",Utility="Spell_Arcane_Blink",talents="INV_Misc_Book_09",stats="INV_Misc_Gem_Amethyst_02",rotation="Ability_Warrior_Whirlwind",opponent="Ability_DualWield",tips="INV_Misc_Note_01",sources="INV_Misc_Book_09"}
local purple={.72,.45,1};local green={.65,.88,.40};local red={1,.52,.45}
-- Presentation only. Handbook content and class/spec eligibility remain in AbilityKnowledge.
-- Register one shared class banner, optionally an already-approved story crop,
-- and optional native spell-icon fallbacks where client APIs are absent.
local presentations={
    WARRIOR={accent={.78,.61,.43}},
    PALADIN={accent={.96,.55,.73}},
    HUNTER={accent={.67,.83,.45}},
    ROGUE={accent={1,.96,.41}},
    PRIEST={accent={.91,.91,.91},defaultSpec=258,
        specs={[256]={accent={.82,.74,.55},fallbackSpell=17},[257]={accent={1,.82,.39},fallbackSpell=2050},[258]={accent=purple,fallbackSpell=15407}},
        banner={file="shadow-hero.png",aspect=756/137},
        story={file="shadow-story.png",aspect=464/130}},
    SHAMAN={accent={0,.44,.87}},
    MAGE={accent={.41,.80,.94}},
    WARLOCK={accent={.58,.51,.79}},
    DRUID={accent={1,.49,.04}},
    DEATHKNIGHT={accent={.77,.12,.23}},
    MONK={accent={0,1,.59}},
    DEMONHUNTER={accent={.64,.19,.79}},
    EVOKER={accent={.20,.58,.50}},
}
local function Presentation(class,spec)
    local p=presentations[class] or {}
    local s=p.specs and p.specs[spec] or {}
    return p,s,s.accent or p.accent or C.gold
end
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
-- Square sampling bounds in each 64px atlas cell, measured from the
-- existing approved artwork. Keep aspect ratios and avoid adjacent cells.
local emblemCrop={{2,2,60},{2,2,60},{2,2,60},{15,11,44},{2,2,60}}
local function SetEmblem(t,slot)
    t:SetTexture(emblemAtlas)
    local x,y=((slot-1)%4)*64,math.floor((slot-1)/4)*64
    local crop=emblemCrop[slot];local l,top,size=crop[1],crop[2],crop[3]
    t:SetTexCoord((x+l+.5)/256,(x+l+size-.5)/256,(y+top+.5)/128,(y+top+size-.5)/128)
    t:SetVertexColor(1,1,1,1)
end
local function ValidIcon(v)
    return (type(v)=="number" and v>0) or (type(v)=="string" and v~="")
end
local function NativeSpecIcon(client,class,id)
    local _,s=Presentation(class,id)
    if client=="forever" and class==PlayerClass() then
        local specs=K.Specs(client,class)
        -- The Forever tree order is the existing class registry order. Only
        -- use a tab index if the number of native tabs matches that registry.
        local count=Call(GetNumTalentTabs)
        if count==#specs then
            for index,entry in ipairs(specs) do
                if entry.id==id then
                    local a,b,_,d=Call(GetTalentTabInfo,index)
                    -- Legacy Classic: name, icon, points, background.
                    -- Extended: id, name, description, icon, points.
                    if type(a)=="string" and ValidIcon(b) then return b end
                    if type(a)=="number" and type(b)=="string" and ValidIcon(d) then return d end
                    break
                end
            end
        end
    elseif client=="retail" then
        local api=C_SpecializationInfo
        local found,_,_,icon=Call(api and api.GetSpecializationInfoByID,id)
        if found==id and ValidIcon(icon) then return icon end
        found,_,_,icon=Call(GetSpecializationInfoByID,id)
        if found==id and ValidIcon(icon) then return icon end
    end
    -- Genuine spell art, not a claim that the character has learned the spell
    -- or that this is the official tree emblem. Only approved native fallbacks.
    return s.fallbackSpell and Icon(s.fallbackSpell) or question
end
local function SetSpecIcon(t,client,class,id)
    t:SetTexture(NativeSpecIcon(client,class,id))
    t:SetTexCoord(.07,.93,.07,.93)
    t:SetVertexColor(1,1,1,1)
end
local function Sharp(t)if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(t) end end
local function Texture(p,layer,sub)
    local t=p:CreateTexture(nil,layer or "ARTWORK",nil,sub or 0);Sharp(t);return t
end
local overviewThemes={
    overview={fill={.065,.044,.090,1},edge={.60,.37,.76,1},light={.29,.15,.41,1},ornament=true},
    steps={fill={.055,.046,.071,1},edge={.47,.31,.59,1},light={.22,.13,.33,1}},
    mistakes={fill={.058,.040,.043,1},edge={.57,.28,.25,1},light={.32,.12,.12,1}},
    reminders={fill={.041,.055,.039,1},edge={.34,.49,.24,1},light={.15,.26,.12,1}},
    community={fill={.076,.044,.108,1},edge={.58,.35,.72,1},light={.27,.14,.40,1},ornament=true},
    featured={fill={.105,.070,.143,1},edge={.50,.34,.63,1},light={.30,.19,.43,1}},
}
-- Keep the approved Shadow colors exactly; derive the same dark surface and
-- rim contrast for other classes. Semantic red/green never change.
local function Tint(rgb,accent)
    if accent[1]==purple[1] and accent[2]==purple[2] and accent[3]==purple[3] then
        return {rgb[1],rgb[2],rgb[3],rgb[4]}
    end
    local lo=math.min(rgb[1],rgb[2],rgb[3])
    local hi=math.max(rgb[1],rgb[2],rgb[3])
    local peak=math.max(.001,accent[1],accent[2],accent[3])
    local function Channel(i)return lo+(hi-lo)*accent[i]/peak end
    return {Channel(1),Channel(2),Channel(3),rgb[4]}
end
function M.ThemeFor(class,spec,key)
    local base=overviewThemes[key]
    if not base then return nil end
    local _,_,accent=Presentation(class,spec)
    local semantic=key=="mistakes" or key=="reminders"
    local function Color(c)
        if semantic then return {c[1],c[2],c[3],c[4]} end
        return Tint(c,accent)
    end
    return {fill=Color(base.fill),edge=Color(base.edge),light=Color(base.light),ornament=base.ornament}
end
local function RecolorGroup(group,color)
    if not group then return end
    for _,t in ipairs(group.regions or {}) do t:SetVertexColor(unpack(color)) end
    if group.alpha then group:SetAlpha(group.alpha) end
end
local function RecolorSkin(skin,theme)
    if not skin or not skin.groups or not theme then return end
    RecolorGroup(skin.groups[1],theme.fill)
    RecolorGroup(skin.groups[2],theme.light)
    RecolorGroup(skin.groups[4],theme.edge)
end
local function Panel(p,theme)
    local f=CreateFrame("Frame",nil,p)
    f.skin=S.Skin(f,theme and theme.fill or {.055,.046,.071,1},{corner=10,edge=theme and theme.edge or C.goldDim,light=theme and theme.light or {.22,.13,.31,1},dark=C.window,shine=theme and .29 or .17,shade=theme and .32 or .18,rim=theme and 1 or .9})
    return f
end
local function Label(p,t,size,color)
    local f=S.Text(p,t or "",size,color);f:SetWordWrap(true);f:SetJustifyV("TOP");return f
end
local function Button(p,label,callback)
    local b=S.Action(p,label,"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,dark=C.window,corner=9,shine=.30,shade=.2,hover=C.gold,text=C.text,fontSize=14,minimumFont=9,tooltip=false,refitOnText=true,labelLeft=36,labelRight=7})
    b:SetScript("OnClick",callback)
    -- Fixed 24 UI-unit glyph, one-pixel-style bronze lip, no larger buttons.
    b.symbolRim=Texture(b,"ARTWORK",0);b.symbolRim:SetPoint("LEFT",b,"LEFT",5,0);b.symbolRim:SetSize(26,26)
    b.symbolRim:SetColorTexture(.48,.33,.18,1)
    b.symbolBack=Texture(b,"ARTWORK",1);b.symbolBack:SetPoint("CENTER",b.symbolRim,"CENTER");b.symbolBack:SetSize(24,24)
    b.symbolBack:SetColorTexture(.035,.028,.022,1)
    b.symbol=Texture(b,"ARTWORK",2);b.symbol:SetPoint("CENTER",b.symbolRim,"CENTER");b.symbol:SetSize(24,24)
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
    b.symbolRim:SetColorTexture(yes and .72 or .48,yes and .53 or .33,yes and .27 or .18,1)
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
local function Lines(values,bullet,separator)
    local out={};for _,v in ipairs(values or {}) do out[#out+1]=(bullet or "•").."  "..v end;return table.concat(out,separator or "\n\n")
end
local function Contains(specs,id)for _,s in ipairs(specs) do if s.id==id then return s end end end
local function FadeEdge(t)
    -- Only the short transition strip is faded, never the character or eclipse.
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    t:SetVertexColor(1,1,1,1)
    if type(t.SetGradient)=="function" and type(CreateColor)=="function" then
        local ok=pcall(t.SetGradient,t,"HORIZONTAL",CreateColor(.055,.046,.071,1),CreateColor(.055,.046,.071,0))
        if ok then return true end
    end
    if type(t.SetGradientAlpha)=="function" then
        return pcall(t.SetGradientAlpha,t,"HORIZONTAL",.055,.046,.071,1,.055,.046,.071,0)
    end
    return false
end
local function ArtCrop(t,asset,w,h)
    t:SetTexture(artRoot..asset.file)
    local aspect=asset.aspect
    local target=w/math.max(1,h);local u,v=1,1
    if target>aspect then v=aspect/target else u=target/aspect end
    t:SetTexCoord((1-u)/2,(1+u)/2,(1-v)/2,(1+v)/2)
end
-- Reference content width 1400px: banner 142, introduction 132, featured
-- cards 82, teaching panels 155, community strip 58. Compact widths keep
-- readable font sizes and expand measured text, rather than clipping.
function M.OverviewMetrics(w)
    w=math.max(1,w)
    local scale=math.max(.78,math.min(1.10,w/1400))
    local function Size(n,min)return math.max(min or 1,math.floor(n*scale+.5)) end
    return {banner=Size(142,122),story=Size(132,104),featured=Size(82,68),
        lessons=Size(155,122),community=Size(58,54),gap=Size(12,9),
        navButton=Size(34,30),title=Size(26,22)}
end
function M.New(parent,onLayout)
    local D={};local f=CreateFrame("Frame",nil,parent);D.frame=f;f:Hide()
    local client,class,spec,active,tab,guide,spell,rank,enemyClass,enemySpec
    local specs,accent={},purple
    local abilityPane,selectedLesson,listOffset= nil,nil,0
    local buildsPane
    local presentation={}
    local banner=Panel(f)
    local classArt=Texture(banner,"ARTWORK",0);classArt:Hide()
    local bannerFade=Texture(banner,"ARTWORK",1);bannerFade:Hide()
    local head=Label(banner,"",30,C.pale);local tag=Label(banner,"",12,C.text)
    local emblem=Texture(banner,"ARTWORK",2)
    local specsButtons,tabButtons={},{}
    local function Refresh(reset)
        if reset then spell=nil;rank=nil;selectedLesson=nil;listOffset=0 end
        if onLayout then onLayout(reset) end
    end
    for i=1,4 do local index=i
        specsButtons[i]=Button(banner,"",function()
            if specs[index] then spec=specs[index].id;guide=K.GetHandbook(client,class,spec);Refresh(true) end
        end)
    end
    local nav=Panel(f)
    for i,name in ipairs(tabs) do local index=i
        local b=Button(nav,name,function()tab=index;Refresh(true)end);SetEmblem(b.symbol,tabArt[i]);tabButtons[i]=b
    end
    local pageLabels={intro=Label(f,"",12,C.muted),source=Label(f,"",11,C.muted),section=Label(f,"",22,C.pale),sectionRule=Texture(f,"ARTWORK",0)}
    pageLabels.sectionRule:Hide()
    local panels,overviewPanels={},{}
    local function NewPanel(theme)
        local p=Panel(f,theme);p:Hide()
        p.title=Label(p,"",theme and 22 or 19,C.pale);p.body=Label(p,"",theme and 14 or 13,C.text)
        if p.body.SetSpacing then p.body:SetSpacing(2) end
        p.symbol=Texture(p,"ARTWORK",2);p.rule=Texture(p,"ARTWORK",1);p.art=Texture(p,"ARTWORK",0);p.art:Hide()
        if theme and theme.ornament then
            p.inner=S.SkinMask(p,theme.edge,"rim","OVERLAY",0,10,3);p.inner:SetAlpha(.32)
        end
        return p
    end
    for i=1,20 do panels[i]=NewPanel() end
    local icons,overviewIcons={},{}
    local function NewIcon(theme)
        local b=CreateFrame("Button",nil,f);b:Hide()
        b.skin=S.Skin(b,theme and theme.fill or {.11,.085,.14,1},{corner=8,edge=theme and theme.edge or C.goldDim,light=theme and theme.light or nil,shine=theme and .32 or .17,shade=theme and .29 or .15,rim=theme and 1 or .8})
        b.icon=Texture(b,"ARTWORK",1);b.label=Label(b,"",theme and 18 or 14,C.pale);b.description=Label(b,"",theme and 14 or 12,C.text)
        if theme then
            b.iconFrame=CreateFrame("Frame",nil,b);b.iconFrame:EnableMouse(false)
            b.iconRim=S.SkinMask(b.iconFrame,{.66,.52,.79,1},"rim","OVERLAY",1,7,0)
        end
        b.highlight=S.FeedbackOverlay(b,{corner=8,fill=purple,edge=purple,shine=.3,rim=1})
        b:SetScript("OnEnter",function(self) self.highlight:SetAlpha(1);Tooltip(self,self.spellID) end)
        b:SetScript("OnLeave",function(self)self.highlight:SetAlpha(self.chosen and .85 or 0);if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then GameTooltip:Hide() end end)
        b:SetScript("OnHide",function(self)if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        b:SetScript("OnClick",function(self)if tab==2 and self.spellID then spell=self.spellID;rank=nil;Refresh(false) end end)
        return b
    end
    for i=1,32 do icons[i]=NewIcon() end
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
        local choices={};for _,v in ipairs(K.LessonRanks(client,selectedLesson)) do choices[#choices+1]={key=v.id,label="Rank "..tostring(v.rank or 1)} end
        W.OpenChoices(rankPick,choices,rank or spell,function(key)rank=key;Refresh(false)end,f)
    end)
    local function SyncIdentity()
        local newClient=ns.Client.Kind();local newClass=PlayerClass();local newActive=ActiveSpec(newClient)
        local changed=newClient~=client or newClass~=class
        if changed then client,class=newClient,newClass;spec=nil;active=nil;tab=1;spell=nil;rank=nil;selectedLesson=nil;listOffset=0;enemyClass=nil;enemySpec=nil end
        specs=K.Specs(client,class)
        if changed or newActive~=active or not Contains(specs,spec) then
            active=newActive
            if Contains(specs,active) then spec=active
            elseif not Contains(specs,spec) then
                local p=Presentation(class)
                spec=Contains(specs,p.defaultSpec) and p.defaultSpec or specs[1] and specs[1].id
            end
        end
        tab=tab or 1;guide=K.GetHandbook(client,class,spec)
        if not enemyClass then enemyClass=client=="forever" and "MAGE" or "WARRIOR";enemySpec=client=="forever" and 64 or 71 end
    end
    function D.Open()SyncIdentity();if buildsPane then buildsPane.Invalidate() end;f:Show() end
    f:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_SPECIALIZATION_CHANGED" then SyncIdentity();if buildsPane then buildsPane.Invalidate() end;Refresh(true)
        elseif buildsPane then buildsPane.Invalidate();if tab==3 then Refresh(false) end end
    end)
    f:HookScript("OnShow",function()
        if ns.Client.IsRetail() then pcall(f.RegisterEvent,f,"PLAYER_SPECIALIZATION_CHANGED") end
        pcall(f.RegisterEvent,f,"TRAIT_CONFIG_UPDATED");pcall(f.RegisterEvent,f,"PLAYER_TALENT_UPDATE")
        SyncIdentity()
    end)
    f:HookScript("OnHide",function()f:UnregisterAllEvents();if buildsPane then buildsPane.Hide() end;W.CloseChoices()end)
    -- One independently scrolling spell list, created only when the page is opened.
    local function EnsureAbilityPane()
        if abilityPane then return abilityPane end
        local p=CreateFrame("Frame",nil,f);p:Hide()
        p.list=Panel(p);p.detail=Panel(p)
        -- The rank picker must share the details pane's frame layering, not
        -- sit underneath its background as a sibling of the entire pane.
        rankPick:SetParent(p.detail);rankPick:SetFrameLevel(p.detail:GetFrameLevel()+2)
        p.scroll=CreateFrame("ScrollFrame",nil,p.list)
        if p.scroll.SetClipsChildren then p.scroll:SetClipsChildren(true) end
        p.scroll:EnableMouseWheel(true)
        p.canvas=CreateFrame("Frame",nil,p.scroll);p.canvas:SetSize(1,1);p.scroll:SetScrollChild(p.canvas)
        local function SetOffset(value)
            listOffset=math.max(0,math.min(math.max(0,p.canvas:GetHeight()-p.scroll:GetHeight()),value or 0))
            p.scroll:SetVerticalScroll(listOffset)
        end
        p.offset=SetOffset
        p.bar=W.ScrollBar(p.list,function()return p.scroll:GetHeight(),p.canvas:GetHeight(),listOffset end,SetOffset)
        local function Wheel(_,delta)SetOffset(listOffset-delta*36);p.bar:Refresh()end
        p.scroll:SetScript("OnMouseWheel",Wheel)
        p.rows={};p.groups={}
        p.icon=CreateFrame("Button",nil,p.detail)
        p.icon.texture=Texture(p.icon,"ARTWORK",1);p.icon.texture:SetAllPoints()
        p.icon:SetScript("OnEnter",function(self)Tooltip(self,self.spellID)end)
        local function ClearTip(self)if GameTooltip and (not GameTooltip.IsOwned or GameTooltip:IsOwned(self)) then GameTooltip:Hide() end end
        p.icon:SetScript("OnLeave",ClearTip);p.icon:SetScript("OnHide",ClearTip)
        p.name=Label(p.detail,"",30,C.pale);p.role=Label(p.detail,"",15,C.text)
        p.summary=Label(p.detail,"",16,C.text);p.rule=Texture(p.detail,"ARTWORK")
        p.hint=Label(p.detail,"",12,C.muted)
        p.cards={}
        for i,desc in ipairs({{"When to use","reminders",green},{"Talent interaction","overview",nil},{"Common mistake","mistakes",red}}) do
            local card=Panel(p.detail,M.ThemeFor(class,spec,desc[2]))
            card.title=Label(card,desc[1],21,desc[3] or accent);card.body=Label(card,"",14,C.text)
            card.symbol=Texture(card,"ARTWORK",1)
            card.symbol:SetTexture(i==1 and "Interface\\RaidFrame\\ReadyCheck-Ready" or i==3 and "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" or iconRoot.."INV_Misc_Book_09")
            card.rule=Texture(card,"ARTWORK")
            card.key=desc[2];card.heading=desc[1];card.tint=desc[3]
            p.cards[i]=card
        end
        function p:Row(index)
            local b=self.rows[index]
            if b then return b end
            b=CreateFrame("Button",nil,self.canvas)
            b.icon=Texture(b,"ARTWORK",1);b.label=Label(b,"",14,C.text)
            b.highlight=S.FeedbackOverlay(b,{corner=5,fill=purple,edge=purple,shine=.15,rim=.9})
            b:SetScript("OnEnter",function(self)self.highlight:SetAlpha(1);Tooltip(self,self.spellID)end)
            b:SetScript("OnLeave",function(self)self.highlight:SetAlpha(self.chosen and .85 or 0);ClearTip(self)end)
            b:SetScript("OnHide",ClearTip)
            b:SetScript("OnClick",function(self)
                if tab~=2 or not self.lesson then return end
                spell=self.lesson.id;rank=nil;Refresh(false)
            end)
            b:EnableMouseWheel(true);b:SetScript("OnMouseWheel",Wheel)
            self.rows[index]=b;return b
        end
        function p:Group(index)
            local g=self.groups[index];if g then return g end
            g=CreateFrame("Frame",nil,self.canvas)
            g.icon=Texture(g,"ARTWORK",1);g.title=Label(g,"",18,C.pale);g.rule=Texture(g,"ARTWORK")
            self.groups[index]=g;return g
        end
        abilityPane=p;return p
    end
    local function LayoutAbilities(w,top,viewport)
        local page=guide.abilityPage
        if not page or not page.groups then return nil end
        local p=EnsureAbilityPane()
        local lesson,first
        for _,g in ipairs(page.groups) do for _,entry in ipairs(g.lessons) do
            first=first or entry
            if entry.id==(spell or page.default) then lesson=entry end
        end end
        lesson=lesson or first;if not lesson then return nil end
        if spell~=lesson.id then rank=nil end
        spell=lesson.id;selectedLesson=lesson
        local ranks=K.LessonRanks(client,lesson)
        local rankLabel
        if #ranks>1 then
            local found=false
            for _,entry in ipairs(ranks) do if entry.id==(rank or spell) then found=true;rankLabel=entry.rank end end
            if not found then rank=nil;rankLabel=ranks[1].rank end
        else rank=nil end
        local two=w>=740;local gap=10
        local left=two and math.floor(w*.38) or w;local right=two and w-left-gap or w
        local listH=two and math.max(320,math.min(560,(viewport or 650)-top-12)) or 270
        local lw=math.max(1,left-28)
        At(p.list,p,0,0,left,listH);At(p.scroll,p.list,8,7,lw,listH-14)
        local pos,n=0,0
        local categoryIcons={"Ability_DualWield","Spell_Holy_PowerWordShield","Spell_Shadow_PsychicScream","INV_Misc_Note_01"}
        for gi,g in ipairs(page.groups) do
            local group=p:Group(gi)
            At(group,p.canvas,0,pos,lw,28);group.title:SetText(g.name)
            group.icon:SetTexture(iconRoot..(categoryIcons[gi] or categoryIcons[4]))
            At(group.icon,group,5,4,20,20);At(group.title,group,31,2,lw-37,24)
            group.rule:SetColorTexture(C.gold[1],C.gold[2],C.gold[3],.38)
            At(group.rule,group,5,26,lw-10,1);group:Show();pos=pos+30
            for _,entry in ipairs(g.lessons) do
                n=n+1;local b=p:Row(n);b.lesson=entry;b.spellID=entry.id
                b.icon:SetTexture(Icon(entry.id));b.label:SetText(entry.name);b.chosen=entry.id==spell
                if b.highlight.SetColors then b.highlight:SetColors(accent,accent) end
                b.highlight:SetAlpha(b.chosen and .85 or 0)
                b.label:SetTextColor(unpack(b.chosen and C.pale or C.text))
                local textW=math.max(1,lw-47);local height=math.max(32,TextHeight(b.label,textW,22)+6)
                At(b,p.canvas,3,pos,lw-6,height);At(b.icon,b,5,(height-26)/2,26,26)
                At(b.label,b,39,3,textW,height-6);b:Show();pos=pos+height+2
            end
            pos=pos+4
        end
        for i=n+1,#p.rows do p.rows[i]:Hide();p.rows[i].lesson=nil;p.rows[i].spellID=nil end
        for i=#page.groups+1,#p.groups do p.groups[i]:Hide() end
        p.canvas:SetSize(lw,math.max(1,pos));p.offset(listOffset)
        At(p.bar,p.list,left-15,7,12,listH-14);p.bar:Refresh()
        local dx=two and left+gap or 0;local dy=two and 0 or listH+gap
        local inner=math.max(1,right-28);local displayID=rank or lesson.id
        local sz=right>=450 and 74 or 54
        p.icon.spellID=displayID;p.icon.texture:SetTexture(Icon(displayID))
        At(p.icon,p.detail,14,14,sz,sz)
        local hx=sz+28;local hw=math.max(1,right-hx-14)
        p.name:SetText(lesson.name);local nh=TextHeight(p.name,hw,32)
        At(p.name,p.detail,hx,10,hw,nh)
        p.role:SetText(lesson.role);local rh=TextHeight(p.role,hw,22)
        At(p.role,p.detail,hx,nh+12,hw,rh)
        local at=math.max(sz+22,nh+rh+20)
        p.rule:SetColorTexture(accent[1],accent[2],accent[3],.65);At(p.rule,p.detail,14,at,inner,1);at=at+9
        p.summary:SetText(lesson.summary);local sh=TextHeight(p.summary,inner,25)
        At(p.summary,p.detail,14,at,inner,sh);at=at+sh+10
        if #ranks>1 then
            rankPick.label:SetText("Rank "..tostring(rankLabel or 1).." (preview)")
            At(rankPick,p.detail,14,at,math.min(190,inner),30);rankPick:Show();at=at+38
        end
        local values={lesson.use,lesson.synergy,lesson.mistake}
        for i,card in ipairs(p.cards) do
            local theme=M.ThemeFor(class,spec,card.key);RecolorSkin(card.skin,theme)
            card.title:SetTextColor(unpack(card.tint or accent))
            card.body:SetText(values[i]);local cw=inner-24
            local th=TextHeight(card.title,cw-27,24);local bh=TextHeight(card.body,cw,26)
            local ch=th+bh+26
            At(card,p.detail,14,at,inner,ch);At(card.symbol,card,11,7,22,22)
            At(card.title,card,37,5,cw-27,th)
            card.rule:SetColorTexture(theme.edge[1],theme.edge[2],theme.edge[3],.55)
            At(card.rule,card,11,th+7,cw,1);At(card.body,card,11,th+11,cw,bh)
            at=at+ch+10
        end
        p.hint:SetText("Hover spell icons for native tooltips. "..(client=="forever" and "Rank previews are not learned-state checks." or "Check learned talents and abilities."))
        local hintH=TextHeight(p.hint,inner,24);At(p.hint,p.detail,14,at,inner,hintH);at=at+hintH+12
        if two then
            local height=math.max(at,listH)
            At(p.list,p,0,0,left,height);At(p.scroll,p.list,8,7,lw,height-14);At(p.bar,p.list,left-15,7,12,height-14)
            p.offset(listOffset);p.bar:Refresh()
            At(p.detail,p,dx,dy,right,height);At(p,f,0,top,w,height)
            p:Show();return top+height+gap
        end
        At(p.detail,p,dx,dy,right,at);At(p,f,0,top,w,dy+at);p:Show();return top+dy+at+gap
    end
    local function PreparePage()
        if abilityPane then abilityPane:Hide() end
        if buildsPane and (tab~=3 or not guide) then buildsPane.Hide() end
    end
    local function LayoutBuilds(w,y)
        if not buildsPane then buildsPane=ns.ClassBuildsUI.New(f,Refresh,SetSpecIcon) end
        local height=buildsPane.Layout(client,class,spec,w,accent)
        At(buildsPane.frame,f,0,y,w,height);return height
    end
    function D.Layout(w,viewport)
        w=math.max(1,w);f:SetWidth(w)
        PreparePage()
        for _,p in ipairs(panels) do p:Hide() end
        for _,p in pairs(overviewPanels) do p:Hide() end
        for _,b in ipairs(icons) do b:Hide() end
        for _,b in ipairs(overviewIcons) do b:Hide() end
        for _,l in ipairs(arrows) do l:Hide() end
        opponent:Hide();enemy:Hide();rankPick:Hide();pageLabels.section:Hide();pageLabels.sectionRule:Hide()
        local selected=Contains(specs,spec)
        local specPresentation
        presentation,specPresentation,accent=Presentation(class,spec)
        head:SetText(selected and (selected.name.." "..(K.ClassName(class) or "")) or "Class Mastery")
        head:SetTextColor(unpack(C.pale));tag:SetText((guide and guide.tagline or "YOUR PERSONAL PVP HANDBOOK").."  •  "..(client=="retail" and "Retail" or client=="forever" and "Forever / selected tree" or "Unsupported client"))
        local wide=w>=740;local metrics=M.OverviewMetrics(w)
        local bannerH=wide and metrics.banner or 132
        At(banner,f,0,0,w,bannerH)
        classArt:Hide();bannerFade:Hide()
        local hasClassArt=false
        if presentation.banner and wide then
            local hh=bannerH-8;local aw=math.floor(w*.60)
            local ax=w-aw-4
            At(classArt,banner,ax,4,aw,hh);ArtCrop(classArt,presentation.banner,aw,hh)
            classArt:SetVertexColor(1,1,1,1);classArt:Show()
            At(bannerFade,banner,ax,4,math.min(92,aw*.16),hh)
            bannerFade:SetShown(FadeEdge(bannerFade))
            hasClassArt=true
        end
        SetSpecIcon(emblem,client,class,spec);local es=wide and 54 or 36;At(emblem,banner,14,17,es,es)
        local tx=24+es;local titleW=hasClassArt and math.max(120,w*.40-tx+35) or w-tx-8
        At(head,banner,tx,13,titleW,42);S.ConstrainText(head,titleW,42,18)
        local tagY=bannerH<140 and 53 or 58;local tagH=bannerH<140 and 24 or 34
        At(tag,banner,tx,tagY,titleW,tagH);S.ConstrainText(tag,titleW,tagH,10)
        local sw=math.max(1,math.min(166,(w-28-6*math.max(0,#specs-1))/math.max(1,#specs)))
        for i,b in ipairs(specsButtons) do local item=specs[i];b:SetShown(item~=nil)
            if item then b.label:SetText(item.name);SetSpecIcon(b.symbol,client,class,item.id);Select(b,item.id==spec,accent);At(b,banner,14+(i-1)*(sw+6),bannerH-metrics.navButton-8,sw,metrics.navButton) end
        end
        local columns=w>=670 and #tabs or 3;local bh=metrics.navButton;local rows=math.ceil(#tabs/columns);local nh=rows*bh+4*(rows-1)+8
        At(nav,f,0,bannerH+5,w,nh);local tw=(w-10-4*(columns-1))/columns
        for i,b in ipairs(tabButtons) do Select(b,i==tab,C.gold);At(b,nav,5+((i-1)%columns)*(tw+4),4+math.floor((i-1)/columns)*(bh+4),tw,bh) end
        local y=bannerH+nh+13;local pi,ii,ai=0,0,0;local gap=tab==1 and metrics.gap or 10
        local function Take(title,key,body,color)
            local p
            local theme=tab==1 and M.ThemeFor(class,spec,key)
            if theme then
                p=overviewPanels[key]
                if not p then p=NewPanel(theme);overviewPanels[key]=p end
                RecolorSkin(p.skin,theme);RecolorGroup(p.inner,theme.edge)
            else pi=pi+1;p=assert(panels[pi],"handbook panel limit") end
            p.title:SetText(title);p.body:SetText(body or "");p.body:Show();p.title:SetTextColor(unpack(color or C.pale))
            p.symbol:SetTexture(iconRoot..(headingArt[key] or headingArt.tips));p.symbol:SetTexCoord(0,1,0,1);p.symbol:SetVertexColor(1,1,1,1)
            if tab==1 and key=="community" then
                -- Reuse the established Community emblem from the addon's menu atlas.
                p.symbol:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Icons\\DRMenuEmblems.png")
                p.symbol:SetTexCoord(430/512,465/512,3/128,30/128)
            elseif tab==1 and key=="overview" then
                if guide and guide.overviewPage.iconID then p.symbol:SetTexture(Icon(guide.overviewPage.iconID))
                else SetSpecIcon(p.symbol,client,class,spec) end
            elseif tab==1 and key=="mistakes" then p.symbol:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
            elseif tab==1 and key=="reminders" then p.symbol:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready") end
            p.symbol:Show();p.art:Hide();local tone=theme and theme.edge or accent;p.rule:SetColorTexture(tone[1],tone[2],tone[3],.65)
            return p
        end
        local function Card(x,top,width,title,body,key,min,asset,color)
            local p=Take(title,key,body,color)
            local aw=asset and width>=310 and math.min(width*.34,tab==1 and width*.34 or 330) or 0
            local lx=aw>0 and aw+15 or 13;local bw=math.max(1,width-lx-13)
            local th=TextHeight(p.title,bw-28,24);local bh=TextHeight(p.body,bw,26)
            local h=math.max(min or 0,th+bh+29)
            At(p,f,x,top,width,h);At(p.symbol,p,lx,9,22,22);At(p.title,p,lx+28,7,bw-28,th)
            At(p.rule,p,lx,th+9,bw,1);At(p.body,p,lx,th+14,bw,h-th-21)
            if aw>0 then
                p.art:SetVertexColor(1,1,1,1)
                At(p.art,p,3,3,aw,h-6);ArtCrop(p.art,asset,aw,h-6);p.art:Show()
            end
            p:Show();return h
        end
        local function Full(title,body,key,min,asset,color)y=y+Card(0,y,w,title,body,key,min,asset,color)+gap end
        local function Pair(a,b)
            if not wide then Full(unpack(a));Full(unpack(b));return end
            local cw=(w-gap)/2;y=y+math.max(Card(0,y,cw,unpack(a)),Card(cw+gap,y,cw,unpack(b)))+gap
        end
        local function IconCard(x,top,bw,h,v,mode,selectedID)
            ii=ii+1;local b
            if tab==1 then
                local theme=M.ThemeFor(class,spec,"featured")
                b=overviewIcons[ii];if not b then b=NewIcon(theme);overviewIcons[ii]=b end
                RecolorSkin(b.skin,theme)
                RecolorGroup(b.iconRim,Tint({.66,.52,.79,1},accent))
            else b=assert(icons[ii],"handbook icon limit") end
            if b.highlight.SetColors then b.highlight:SetColors(accent,accent) end
            b.spellID=v[1];b.icon:SetTexture(Icon(v[1]));b.label:SetText(v[2]);b.chosen=v[1]==selectedID;b.highlight:SetAlpha(b.chosen and .85 or 0)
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
            pageLabels.section:SetText("Featured Abilities");At(pageLabels.section,f,4,y,w-8,26);pageLabels.section:Show()
            if w>=540 then
                local start=math.min(w-20,244)
                pageLabels.sectionRule:SetColorTexture(C.gold[1],C.gold[2],C.gold[3],.58)
                At(pageLabels.sectionRule,f,start,y+14,w-start-3,1);pageLabels.sectionRule:Show()
            end
            y=y+29
            local cols=wide and 3 or (w>=540 and 2 or 1);local bw=(w-gap*(cols-1))/cols
            local index=1
            while index<=#items do
                local rowH=metrics.featured;local row={}
                for col=1,cols do
                    local item=items[index];if not item then break end
                    local b=IconCard((col-1)*(bw+gap),y,bw,96,item,"featured")
                    local sz=math.min(w<1200 and 48 or 62,math.max(36,bw*.17));At(b.icon,b,12,10,sz,sz)
                    if b.iconFrame then At(b.iconFrame,b,9,7,sz+6,sz+6) end
                    local lx=sz+24;local textW=math.max(1,bw-lx-12)
                    local th=TextHeight(b.label,textW,21)
                    local dh=TextHeight(b.description,textW,24)
                    At(b.label,b,lx,8,textW,th);At(b.description,b,lx,th+10,textW,dh)
                    rowH=math.max(rowH,th+dh+18,sz+20)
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
            pageLabels.intro:SetText("Guide availability");At(pageLabels.intro,f,0,y,w,22);y=y+28
            Full("Guide under review",selected and "This specialization's handbook has not been published in this test build. Select another specialization of your own class if available." or "Your class or game version could not be identified. No other class guide will be substituted.","overview",112)
            pageLabels.source:SetText("No guide content available for this selection.");At(pageLabels.source,f,0,y,w,26);f:SetHeight(y+32);return y+32
        end
        pageLabels.intro:SetText("Research preview  •  "..tabs[tab].."  •  Not live verified");At(pageLabels.intro,f,4,y,w-8,20);y=y+24
        if tab==1 then
            local o=guide.overviewPage
            Full(o.title or "Playstyle",o.overview.."\n|cffffd36aWin condition:|r "..o.win,"overview",metrics.story,presentation.story or presentation.banner)
            Featured(o.featured)
            local steps={};for _,item in ipairs(o.steps) do steps[#steps+1]=item[2] end
            local st=Lines(steps,"•","\n")
            local mistakes=Lines(o.mistakes,"•","\n")
            local reminders=Lines(o.reminders,"•","\n")
            if w>=900 then
                local cw=(w-2*gap)/3
                local a=Card(0,y,cw,"How to win duels",st,"steps",metrics.lessons)
                local b=Card(cw+gap,y,cw,"Common mistakes",mistakes,"mistakes",metrics.lessons,nil,red)
                local c=Card(2*(cw+gap),y,cw,"Key reminders",reminders,"reminders",metrics.lessons,nil,green)
                local h=math.max(a,b,c)
                for _,key in ipairs({"steps","mistakes","reminders"}) do overviewPanels[key]:SetHeight(h) end
                y=y+h+gap
            else
                Full("How to win duels",st,"steps",115)
                Pair({"Common mistakes",mistakes,"mistakes",nil,nil,red},{"Key reminders",reminders,"reminders",nil,nil,green})
            end
            -- One editorial summary in the existing Overview card. Give the
            -- full text the whole width; the shared Card measures wrapped height.
            Full("Community Perspective",o.communityDetail or o.community or "A source-backed community summary is not available yet.","community",metrics.community)
        elseif tab==2 then
            local finish=LayoutAbilities(w,y,viewport)
            if finish then y=finish
            else Full("Abilities under review","Source-backed lessons for this specialization are not available yet.","overview",100) end
        elseif tab==3 then
            y=y+LayoutBuilds(w,y)+gap
        elseif tab==4 then
            local left=wide and math.floor(w*.56) or w;local right=w-left-gap;local ly=y;local top=y
            for _,r in ipairs(guide.rotation) do ly=ly+Sequence(0,ly,left,r)+gap end
            local x=wide and left+gap or 0;local ry=wide and top or ly;local rw=wide and right or w
            ry=ry+Card(x,ry,rw,"Offensive priorities",Lines({guide.steps[1][2],guide.steps[2][2],guide.steps[3][2]}),"rotation",120)+gap
            ry=ry+Card(x,ry,rw,"Defensive planning","These are contextual choices, not a required cast order. Check your learned abilities and the opponent's response.","Defensive",90)+gap
            ry=ry+Card(x,ry,rw,"Key notes",Lines(guide.reminders,"✓"),"reminders",110)+gap;y=math.max(ly,ry)
            local lessonText={};for _,tip in ipairs(guide.tips) do lessonText[#lessonText+1]="|cffffd36a"..tip[1].."|r\n"..tip[2] end
            Full("Additional techniques",table.concat(lessonText,"\n\n"),"tips",100)
        elseif tab==5 then
            opponent.label:SetText(K.ClassName(enemyClass) or "Opponent class");local es=Contains(K.Specs(client,enemyClass),enemySpec);enemy.label:SetText(es and es.name or "Opponent specialization")
            local cw=(w-8)/2;At(opponent,f,0,y,cw,30);At(enemy,f,cw+8,y,cw,30);opponent:Show();enemy:Show();y=y+39
            local match=guide.matchups[enemyClass] and guide.matchups[enemyClass][enemySpec]
            local title=guide.title.."  vs  "..(es and es.name or "").." "..(K.ClassName(enemyClass) or "")
            if match then Full(title,match.strategy,"opponent",115,presentation.story or presentation.banner);Pair({"Enemy abilities to watch",match.threats,"Offensive"},{"Defensive responses",match.response,"Defensive"});Full("Counterattack opportunities",match.opportunity,"rotation",86)
            else Full(title,"A source-backed guide for this exact specialization pairing is not available yet. No generic strategy has been substituted.","opponent",110,presentation.story or presentation.banner) end
        end
        local reviewed,links=guide.checked,table.concat(guide.sources,"\n")
        if tab==1 and guide.overviewPage then
            local o=guide.overviewPage
            reviewed=o.checked
            links=o.communityContext.."\n"..links.."\n"..table.concat(o.sources,"\n")
            for _,entry in ipairs(o.communitySources or {}) do
                links=links.."\n\n|cffffd36a"..entry[1].."|r\n"..entry[2].."\n"..entry[3]
            end
        end
        if tab==2 and guide.abilityPage then
            reviewed=guide.abilityPage.checked;links=table.concat(guide.abilityPage.sources,"\n")
        end
        if tab==3 then
            local b=K.GetBuildGuide(client,class,spec)
            if b then reviewed=b.checked;links=table.concat(b.sources,"\n") end
        end
        Full("Sources & last reviewed","Reviewed "..reviewed.."  •  "..guide.status.."\n"..links,"sources",90)
        pageLabels.source:SetText("Guide content only. No live combat instructions or automatic talent changes.");At(pageLabels.source,f,3,y,w-6,28);f:SetHeight(y+34);return y+34
    end
    return D
end
