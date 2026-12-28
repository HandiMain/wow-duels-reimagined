local _,ns=...
local S,C,W,M,Search,Settings,Window=ns.Style,ns.Style.color,ns.Widgets,ns.Motion,ns.Search,ns.Settings,ns.Window
local function Tr(s)return ns.Localization and ns.Localization.Text(s) or s end
local function Bind(t,s)if ns.Localization then ns.Localization.Bind(t,s)end;return t end
local media="Interface\\AddOns\\DuelsReimagined\\Media\\"
local releases=ns.PatchNotesData or {}
local byKey={}
for index,release in ipairs(releases)do byKey[release.key]={index=index,data=release} end
local PatchNotes={};ns.PatchNotes=PatchNotes
function PatchNotes.RefreshReminder()
    local latest=ns.UpdateNotices.LatestPublished(releases)
    local unread=latest and Settings.Get("patchNotesReminder") and Settings.GetPatchNotesSeenId()~=latest.id or false
    if ns.Navigation and ns.Navigation.SetPatchUnread then ns.Navigation.SetPatchUnread(unread) end
    if ns.AccessIcons and ns.AccessIcons.NotifyPatchNotes then ns.AccessIcons.NotifyPatchNotes(unread) end
end
-- Pure layout: two illustrated cards per row on normal widths, one when
-- narrow. A version with only fixes needs no empty feature section.
function PatchNotes.Geometry(width,features,entries,start)
    local compact=width<620
    local columns=compact and 1 or 2
    local cardW=math.max(1,(width-8-(columns-1)*12)/columns)
    local cardH=math.max(124,math.min(154,math.floor(cardW*.29)))
    local heroH=compact and 174 or 160
    local y=heroH+15
    local featureY
    if features>0 then featureY=y+32;y=featureY+math.ceil(features/columns)*(cardH+12) end
    local entryY
    if entries>0 then entryY=y+32;y=entryY+entries*70 end
    local actionY
    if start then actionY=y+2;y=actionY+(compact and 112 or 78)+12 end
    return {compact=compact,columns=columns,cardW=cardW,cardH=cardH,heroH=heroH,
        featureY=featureY,entryY=entryY,actionY=actionY,legalY=y+3,height=y+30}
end
local function Box(f,parent,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Text(parent,size,color,align)
    local t=S.Text(parent,"",size,color)
    t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");return t
end
local function Fit(t,parent,x,y,w,h,wrap)
    Box(t,parent,x,y,w,h);t:SetWordWrap(wrap==true)
    S.ConstrainText(t,math.max(1,w),math.max(1,h),9,wrap==true)
end
local function Skin(f)
    S.Skin(f,{.055,.042,.038,1},{corner=11,edge=C.gold,light={.23,.10,.045,1},shine=.18,shade=.10,rim=.94})
end
local function Art(parent)
    -- Pictures stay below the single gold rim; they cannot paint over corners.
    local t=parent:CreateTexture(nil,"BACKGROUND",nil,4)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(t)end
    return t
end
local function PaintArt(t,art)
    t.patchArt=art
    if not art or not art.path then t:Hide();t:SetTexture(nil);return end
    t:SetTexture(media..art.path);t:SetTexCoord(unpack(art.uv or {0,1,0,1}))
    t:SetAlpha(art.alpha or 1);t:Show()
end
-- Feather the native artwork into the same dark ground on both clients.
-- The approved custom PNGs also contain their own alpha transitions, so
-- the artwork remains legible even if a client lacks gradient support.
local function Fade(parent,reverse)
    local t=parent:CreateTexture(nil,"BACKGROUND",nil,5)
    if t.SetGradient and CreateColor then
        local clear=CreateColor(.055,.042,.038,0)
        local solid=CreateColor(.055,.042,.038,1)
        t:SetColorTexture(1,1,1,1)
        t:SetGradient("HORIZONTAL",reverse and solid or clear,reverse and clear or solid)
    else t:Hide() end
    return t
end
local function PlaceArt(t,fade,parent,x,y,w,h,reverse)
    local a=t.patchArt
    if a and a.fit=="contain" and a.aspect and w>0 and h>0 then
        local actualH=math.min(h,w/a.aspect)
        local actualW=actualH*a.aspect
        x,y,w,h=x+(w-actualW)/2,y+(h-actualH)/2,actualW,actualH
    end
    Box(t,parent,x,y,w,h)
    if a and a.aspect and w>0 and h>0 then
        local u,v,s,e=unpack(a.uv or {0,1,0,1})
        local dest=w/h
        if dest<a.aspect then
            local trim=(v-u)*(1-dest/a.aspect)/2;u,v=u+trim,v-trim
        elseif dest>a.aspect then
            local trim=(e-s)*(1-a.aspect/dest)/2;s,e=s+trim,e-trim
        end
        t:SetTexCoord(u,v,s,e)
    end
    if fade then
        local fw=math.max(1,math.floor(w*(reverse and .40 or .30)))
        Box(fade,parent,reverse and x or x+w-fw,y,fw,h)
    end
end
local function Jewel(parent)
    local t=parent:CreateTexture(nil,"ARTWORK",nil,3)
    t:SetTexture(media.."Skin\\DuelCornerJewel.tga");t:SetSize(15,15)
    return t
end
local function Chevron(parent)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(24,24);f:EnableMouse(false)
    if f.CreateLine then
        local top,bottom=f:CreateLine(nil,"ARTWORK"),f:CreateLine(nil,"ARTWORK")
        for _,line in ipairs({top,bottom})do line:SetColorTexture(C.gold[1],C.gold[2],C.gold[3],1);line:SetThickness(2.6)end
        top:SetStartPoint("CENTER",f,-4,8);top:SetEndPoint("CENTER",f,4,0)
        bottom:SetStartPoint("CENTER",f,4,0);bottom:SetEndPoint("CENTER",f,-4,-8)
    else
        local label=S.Text(f,">",24,C.gold);label:SetAllPoints(f);label:SetJustifyH("CENTER")
    end
    return f
end
local featureGlyphs={
    ["page:hall:overview"]="addonstatus",["page:profile:profile"]="achievements",
    ["page:review:combat-review"]="leaderboard",["page:tournaments:overview"]="wargames",
}
local function Glyph(parent,key)
    local t=parent:CreateTexture(nil,"ARTWORK",nil,3)
    local ok,aspect=S.RecordsPageGlyph(t,key)
    if not ok then S.RecordsPageGlyph(t,"patchnotes");aspect=1 end
    t.glyphAspect=aspect or 1
    return t
end
local function SetGlyph(t,key)
    local ok,aspect=S.RecordsPageGlyph(t,key or "patchnotes")
    if not ok then ok,aspect=S.RecordsPageGlyph(t,"patchnotes")end
    t.glyphAspect=aspect or 1
end
local function PlaceGlyph(t,parent,x,y,size)
    local a=t.glyphAspect or 1
    local h=math.min(size,size/a)
    Box(t,parent,x+(size-h*a)/2,y+(size-h)/2,h*a,h)
end
local function Icon(parent,symbol,size)
    local t=parent:CreateTexture(nil,"ARTWORK",nil,3)
    t:SetTexture(media.."Artwork\\PatchNotesAtlas.tga");t:SetSize(size,size)
    local coords={scroll={0,.5,0,.5},parchment={.5,1,0,.5},gear={0,.5,.5,1},swords={.5,1,.5,1}}
    function t:SetSymbol(v)self:SetTexCoord(unpack(coords[v] or coords.scroll))end
    t:SetSymbol(symbol);return t
end
local function Link(target)
    return target and Search.entries[target] or nil
end
local function Open(target)
    local item=Link(target)
    if item then Search.Open(item) end
end
local function Scroller(parent)
    local sf=CreateFrame("ScrollFrame",nil,parent)
    sf:EnableMouseWheel(true)
    local body=CreateFrame("Frame",nil,sf);body:SetSize(1,1);sf:SetScrollChild(body)
    local bar=W.ScrollBar(sf,function()return sf:GetHeight(),body:GetHeight(),sf:GetVerticalScroll()end,
        function(offset)sf:SetVerticalScroll(offset)end)
    local function Clamp()
        if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect()end
        sf:SetVerticalScroll(math.max(0,math.min(math.max(0,body:GetHeight()-sf:GetHeight()),sf:GetVerticalScroll())))
        bar:Refresh()
    end
    sf:SetScript("OnVerticalScroll",function()bar:Refresh()end)
    sf:SetScript("OnMouseWheel",function(_,d)
        sf:SetVerticalScroll(math.max(0,math.min(math.max(0,body:GetHeight()-sf:GetHeight()),sf:GetVerticalScroll()-d*54)))
        bar:Refresh()
    end)
    return sf,body,Clamp
end
local function Section(parent,source)
    local f=CreateFrame("Frame",nil,parent)
    f.label=Bind(Text(f,18,C.gold,"CENTER"),source);f.label:SetText(Tr(source))
    f.left=S.Fill(f,C.goldDim,"ARTWORK");f.right=S.Fill(f,C.goldDim,"ARTWORK")
    f.left:ClearAllPoints();f.right:ClearAllPoints()
    local leftJewel,rightJewel=Jewel(f),Jewel(f)
    leftJewel:SetPoint("RIGHT",f.label,"LEFT",-7,0)
    rightJewel:SetPoint("LEFT",f.label,"RIGHT",7,0)
    f.left:SetPoint("LEFT",f,"LEFT",10,0);f.left:SetPoint("RIGHT",leftJewel,"CENTER");f.left:SetHeight(2)
    f.right:SetPoint("LEFT",rightJewel,"CENTER");f.right:SetPoint("RIGHT",f,"RIGHT",-10,0);f.right:SetHeight(2)
    return f
end
local function BuildPage()
    local root=CreateFrame("Frame",nil,Window.content);root:SetAllPoints(Window.content);root:Hide()
    local heading=Bind(S.Text(root,"Patch Notes",24,C.pale,nil,"display"),"Patch Notes")
    heading:SetPoint("TOP",root,"TOP",0,-13)
    local headingRule=ns.Chrome.Divider(root,300,12);headingRule:SetPoint("TOP",heading,"BOTTOM",0,-3)
    local subheading=Bind(S.Text(root,"Updates and release history.",12,C.text),"Updates and release history.")
    subheading:SetPoint("TOP",headingRule,"BOTTOM",0,-1)
    -- Same plate, selection behavior and feedback as the Options category rail.
    local rail=S.CategoryRail(root)
    local railTitle=Bind(Text(rail,18,C.pale,"CENTER"),"Versions");railTitle:SetText(Tr("Versions"))
    local versionScroll,versionCanvas,ClampVersions=Scroller(rail)
    versionScroll:SetPoint("TOPLEFT",rail,"TOPLEFT",7,-48)
    versionScroll:SetPoint("BOTTOMRIGHT",rail,"BOTTOMRIGHT",-7,12)
    local versions={}
    local railY=0
    for index,release in ipairs(releases)do
        local button=S.CategoryButton(versionCanvas,release.version or "?",0,{compact=true,labelOffsetY=10,
            glyph=function(parent,_,size)return Icon(parent,"scroll",size)end})
        button.label:SetHeight(22)
        local detail=Bind(Text(button,11,C.muted),release.navTitle or "Update")
        detail:SetText(Tr(release.navTitle or "Update"))
        detail:SetPoint("TOPLEFT",button,"TOPLEFT",43,-28);detail:SetPoint("TOPRIGHT",button,"TOPRIGHT",-8,-28)
        detail:SetHeight(17);detail:SetWordWrap(false)
        button:SetPoint("TOPLEFT",versionCanvas,"TOPLEFT",0,-railY)
        button:SetPoint("TOPRIGHT",versionCanvas,"TOPRIGHT",0,-railY)
        button:SetHeight(55)
        button:SetScript("OnClick",function()
            if ns.InterfaceAudio then ns.InterfaceAudio.UserClick("click")end
            ns.Navigation.SelectKey("patchnotes",release.key)
        end)
        ns.Tooltips.Bind(button,function()
            return {title=release.version or "?",detail=Tr(release.candidate and "Development notes. This build has not been released."
                or release.demo==false and "Release notes. Select to read this version."
                or "Demo content only — not an actual changelog or released addon version.")}
        end)
        versions[index]={button=button,detail=detail,offset=railY}
        railY=railY+60
    end
    versionCanvas:SetHeight(math.max(1,railY))
    local scroll,canvas,Clamp=Scroller(root)
    local banner=CreateFrame("Frame",nil,canvas);Skin(banner)
    local left,right=Art(banner),Art(banner)
    local leftFade,rightFade=Fade(banner,false),Fade(banner,true)
    local title=S.Text(banner,"",34,C.pale,nil,"display")
    title:SetJustifyH("LEFT");title:SetJustifyV("MIDDLE")
    local badgePlate=CreateFrame("Frame",nil,banner)
    S.Skin(badgePlate,{.20,.103,.015,1},{corner=7,edge=C.gold,shine=.18,shade=.10,rim=.9})
    local badge=Text(badgePlate,14,C.gold,"CENTER")
    local summary=Text(banner,14,C.text)
    local featureHeading=Section(canvas,"FEATURE HIGHLIGHTS")
    local changesHeading=Section(canvas,"WHAT CHANGED")
    local cards,rows={},{}
    local maxFeatures,maxEntries=0,0
    for _,release in ipairs(releases)do
        maxFeatures=math.max(maxFeatures,#(release.features or {}))
        maxEntries=math.max(maxEntries,#(release.entries or {}))
    end
    local function Entry(parent,illustrated)
        local f=CreateFrame("Button",nil,parent);Skin(f)
        f:RegisterForClicks("LeftButtonUp")
        local image=illustrated and Art(f) or Icon(f,"scroll",36)
        local imageFade=illustrated and Fade(f,false) or nil
        local glyph=illustrated and Glyph(f,"patchnotes") or nil
        local label=Text(f,illustrated and 21 or 16,C.pale)
        local desc=Text(f,illustrated and 14 or 12,C.text)
        local category=not illustrated and Text(f,10,C.gold) or nil
        local arrow=Chevron(f)
        local hover=S.FeedbackOverlay(f,{corner=10,inset=2,fill=C.gold,edge=C.goldDim,shine=.16,rim=.4})
        f:SetScript("OnClick",function(self)Open(self.target)end)
        f:SetScript("OnEnter",function(self)if self.target then M.Fade(hover,.16,.12)end end)
        f:SetScript("OnLeave",function()M.Fade(hover,0,.15)end)
        f:SetScript("OnHide",function()M.Stop(hover,0)end)
        W.PressFeedback(f,hover)
        ns.Tooltips.Bind(f,function()
            if f.target then return {title=f.entryTitle,detail=f.entryDescription}end
        end)
        return {frame=f,image=image,imageFade=imageFade,glyph=glyph,title=label,description=desc,category=category,arrow=arrow}
    end
    for i=1,maxFeatures do cards[i]=Entry(canvas,true)end
    for i=1,maxEntries do rows[i]=Entry(canvas,false)end
    local cta=CreateFrame("Frame",nil,canvas);Skin(cta)
    local ctaArt=Art(cta)
    local ctaIcon=Icon(cta,"parchment",48)
    local ctaTitle=Bind(Text(cta,22,C.pale),"Ready to duel?");ctaTitle:SetText(Tr("Ready to duel?"))
    local ctaDesc=Bind(Text(cta,12,C.text),"Learn the essentials and set up your experience.")
    ctaDesc:SetText(Tr("Learn the essentials and set up your experience."))
    local function Action(label,target,key)
        local b=S.Action(cta,Tr(label),"footer",{plate="commandSelected",plateCorner=9,studioFeedback=true,fontSize=13,text=C.text,labelLeft=36,labelRight=8,refitOnText=true})
        local glyph=Glyph(b,key)
        glyph:SetSize(23*glyph.glyphAspect,23);glyph:SetPoint("LEFT",b,"LEFT",8,0)
        Bind(b.label,label);b:SetScript("OnClick",function()Open(target)end)
        return b
    end
    local handbook=Action("Open the Handbook","footer:handbook","book")
    local options=Action("Explore Options","page:options:options","options")
    local legal=Text(canvas,11,C.muted,"CENTER")
    local activeRelease
    local function Layout()
        if not activeRelease then return end
        local width=math.max(1,math.min(1000,scroll:GetWidth()-14))
        canvas:SetWidth(width)
        local features,entries=activeRelease.features or {},activeRelease.entries or {}
        local g=PatchNotes.Geometry(width,#features,#entries,activeRelease.gettingStarted==true)
        local bw=width-8
        Box(banner,canvas,4,0,bw,g.heroH)
        local crestW=math.floor(bw*(g.compact and .25 or .26))
        local sceneW=math.floor(bw*(g.compact and .32 or .46))
        PlaceArt(left,leftFade,banner,4,4,crestW,g.heroH-8,false)
        PlaceArt(right,rightFade,banner,bw-sceneW-4,4,sceneW,g.heroH-8,true)
        local tx=crestW+11
        -- Only the feathered portion of the scene is inside the copy column.
        local textW=math.max(1,bw-tx-math.floor(sceneW*.65)-8)
        Fit(title,banner,tx,12,textW,g.compact and 76 or 78,true)
        local badgeW=math.min(bw-tx-8,math.max(140,math.min(240,(badge.GetUnboundedStringWidth and badge:GetUnboundedStringWidth() or 150)+22)))
        Box(badgePlate,banner,tx,g.compact and 91 or 94,badgeW,25)
        Fit(badge,badgePlate,4,0,badgeW-8,25,false)
        Fit(summary,banner,tx,g.compact and 119 or 122,textW,34,true)
        featureHeading:SetShown(g.featureY~=nil)
        if g.featureY then
            Box(featureHeading,canvas,4,g.featureY-32,bw,28)
            local labelW=math.min(290,bw*.56)
            Fit(featureHeading.label,featureHeading,(bw-labelW)/2,0,labelW,28,false)
        end
        for i,item in ipairs(cards)do
            local visible=features[i]~=nil
            item.frame:SetShown(visible)
            if visible then
                local x=4+((i-1)%g.columns)*(g.cardW+12)
                local y=g.featureY+math.floor((i-1)/g.columns)*(g.cardH+12)
                Box(item.frame,canvas,x,y,g.cardW,g.cardH)
                local iw=math.floor(g.cardW*.48)
                PlaceArt(item.image,item.imageFade,item.frame,4,4,iw,g.cardH-8,false)
                local gx=iw-2
                local iconSize=math.min(34,math.max(24,g.cardW*.077))
                PlaceGlyph(item.glyph,item.frame,gx,12,iconSize)
                local tx=gx+iconSize+6
                local tw=math.max(1,g.cardW-tx-10)
                Fit(item.title,item.frame,tx,9,tw,49,true)
                local dx=iw+8
                Fit(item.description,item.frame,dx,60,math.max(1,g.cardW-dx-(item.frame.target and 32 or 10)),g.cardH-69,true)
                item.arrow:ClearAllPoints();item.arrow:SetPoint("RIGHT",item.frame,"RIGHT",-7,-17)
            end
        end
        changesHeading:SetShown(g.entryY~=nil)
        if g.entryY then
            Box(changesHeading,canvas,4,g.entryY-32,bw,28)
            local labelW=math.min(290,bw*.56)
            Fit(changesHeading.label,changesHeading,(bw-labelW)/2,0,labelW,28,false)
        end
        for i,item in ipairs(rows)do
            local visible=entries[i]~=nil;item.frame:SetShown(visible)
            if visible then
                Box(item.frame,canvas,4,g.entryY+(i-1)*70,bw,62)
                Box(item.image,item.frame,12,12,38,38)
                local tw=bw-70-(item.frame.target and 25 or 0)
                Fit(item.category,item.frame,60,3,tw,14,false)
                Fit(item.title,item.frame,60,17,tw,19,false)
                Fit(item.description,item.frame,60,36,tw,23,true)
                item.arrow:ClearAllPoints();item.arrow:SetPoint("RIGHT",item.frame,"RIGHT",-7,0)
            end
        end
        cta:SetShown(g.actionY~=nil)
        if g.actionY then
            local h=g.compact and 112 or 78
            Box(cta,canvas,4,g.actionY,bw,h)
            Box(ctaArt,cta,3,3,bw-6,h-6)
            Box(ctaIcon,cta,15,12,48,48)
            local tw=g.compact and bw-82 or math.max(1,bw*.53-78)
            Fit(ctaTitle,cta,77,8,tw,28,false)
            Fit(ctaDesc,cta,77,36,tw,32,true)
            local buttonW=math.min(190,math.max(100,math.floor((bw-(g.compact and 30 or bw*.55))/2)-8))
            local buttonY=g.compact and 73 or 21
            Box(options,cta,bw-buttonW-12,buttonY,buttonW,35)
            Box(handbook,cta,bw-2*buttonW-22,buttonY,buttonW,35)
        end
        Fit(legal,canvas,4,g.legalY,bw,24,true)
        canvas:SetHeight(g.height);Clamp()
    end
    local function LayoutWorkspace()
        local total=math.max(1,root:GetWidth())
        local usable=math.min(1230,math.max(1,total-34))
        local inset=math.max(17,(total-usable)/2)
        local railW=math.max(160,math.min(205,math.floor(usable*.18)))
        rail:ClearAllPoints();rail:SetPoint("TOPLEFT",root,"TOPLEFT",inset,-88)
        rail:SetPoint("BOTTOMLEFT",root,"BOTTOMLEFT",inset,18);rail:SetWidth(railW)
        rail:Layout(railW,rail:GetHeight())
        Fit(railTitle,rail,5,8,railW-10,28,false)
        versionCanvas:SetWidth(math.max(1,versionScroll:GetWidth()-10))
        for _,v in ipairs(versions)do
            S.ConstrainText(v.button.label,math.max(1,railW-75),22,9)
            S.ConstrainText(v.detail,math.max(1,railW-75),17,9)
        end
        scroll:ClearAllPoints();scroll:SetPoint("TOPLEFT",rail,"TOPRIGHT",13,0)
        scroll:SetPoint("BOTTOMRIGHT",root,"BOTTOMRIGHT",-inset,18)
        ClampVersions();Layout()
    end
    local function Populate(release,index)
        activeRelease=release
        local heading=Tr(release.title or release.version or "Patch Notes")
        -- Preserve the localized wording, but keep the brand on its own
        -- line wherever the translated launch title ends in the brand.
        if release.gettingStarted then heading=heading:gsub(" Duels Reimagined$","\nDuels Reimagined")end
        title:SetText(heading)
        local candidate=release.candidate==true
        local demo=not candidate and release.demo~=false
        badge:SetText((release.version or "?")..(candidate and " • BETA" or demo and " • "..Tr("DEMO NOTES") or " • "..(release.date or "")))
        summary:SetText(Tr(release.overview or release.summary or ""))
        legal:SetText(Tr(candidate and "Development notes. This build has not been released."
            or demo and "Demo content only — not an actual changelog or released addon version." or ""))
        legal:SetShown(candidate or demo)
        local hero=release.hero or {}
        -- An incomplete local rehearsal still has an honest generic crest.
        -- The release guard rejects any published record lacking its own art.
        PaintArt(left,hero.left or {path="Artwork\\PatchNotesHero.png",uv={.028,.27,.15,.85}})
        PaintArt(right,hero.right)
        PaintArt(ctaArt,release.gettingStartedArt)
        for i,v in ipairs(versions)do v.button:SetSelected(i==index)end
        local function PopulateEntries(items,data,illustrated)
            for i,item in ipairs(items)do
                local entry=data[i]
                local f=item.frame
                f:SetShown(entry~=nil)
                f.target=entry and Link(entry.target) and entry.target or nil
                f:EnableMouse(f.target~=nil)
                item.arrow:SetShown(f.target~=nil)
                if entry then
                    if illustrated then
                        PaintArt(item.image,entry.art)
                        SetGlyph(item.glyph,entry.glyph or featureGlyphs[entry.target])
                    else item.image:SetSymbol(entry.symbol);item.category:SetText(Tr(entry.category or "UPDATE"))end
                    f.entryTitle=Tr(entry.title or "");f.entryDescription=Tr(entry.description or "")
                    item.title:SetText(f.entryTitle);item.description:SetText(f.entryDescription)
                else f.entryTitle=nil;f.entryDescription=nil end
            end
        end
        PopulateEntries(cards,release.features or {},true)
        PopulateEntries(rows,release.entries or {},false)
        handbook:SetEnabled(Link("footer:handbook")~=nil)
        options:SetEnabled(Link("page:options:options")~=nil)
        LayoutWorkspace()
    end
    scroll:SetScript("OnSizeChanged",Layout)
    versionScroll:SetScript("OnSizeChanged",function(self)versionCanvas:SetWidth(math.max(1,self:GetWidth()-10));ClampVersions()end)
    root:HookScript("OnSizeChanged",LayoutWorkspace)
    root:HookScript("OnShow",LayoutWorkspace)
    root:HookScript("OnHide",function()M.Stop(canvas,1)end)
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Patch Notes",root)end
    return {
        Show=function(key)
            local item=byKey[key];root:SetShown(item~=nil)
            if not item then return end
            Populate(item.data,item.index);scroll:SetVerticalScroll(0);Clamp()
            local v=versions[item.index]
            if v then versionScroll:SetVerticalScroll(math.max(0,v.offset-versionScroll:GetHeight()/3));ClampVersions()end
            local latest=ns.UpdateNotices.LatestPublished(releases)
            if latest and item.data.id==latest.id then Settings.MarkPatchNotesSeen(item.data.id)end
            PatchNotes.RefreshReminder();M.Stop(canvas,.68);M.Fade(canvas,1,M.Duration("gentle"))
        end,
        GetPageScroll=function(key)return byKey[key] and scroll:GetVerticalScroll() or 0 end,
        SetPageScroll=function(key,offset)if byKey[key] and type(offset)=="number" then scroll:SetVerticalScroll(offset);Clamp()end end,
    }
end
local view
if ns.DiagnosticAudit and ns.DiagnosticAudit.RegisterDeferredUIRoot then ns.DiagnosticAudit.RegisterDeferredUIRoot("Patch Notes")end
function PatchNotes.GetPageScroll(key)return view and view.GetPageScroll(key) or 0 end
function PatchNotes.SetPageScroll(key,offset)if view then view.SetPageScroll(key,offset)end end
function PatchNotes.Show(key)
    if byKey[key] and not view then view=BuildPage()end
    if view then view.Show(key)end
end
PatchNotes.RefreshReminder()
