local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local U={};ns.DuelistCollectionsUI=U
local S,C,W,K,P=ns.Style,ns.Style.color,ns.Widgets,ns.DuelistCollections,ns.PlayerShowcase
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Text(p,t,size,color,align,wrap)
    local f=S.Text(p,L(t),size,color);f:SetJustifyH(align or "LEFT");f:SetJustifyV("MIDDLE");f:SetWordWrap(wrap==true);return f
end
local function Button(p,label,fn)
    local b=S.Action(p,L(label),"footer",{fill=C.nav,hover=C.selected,edge=C.goldDim,light=C.goldDim,dark=C.window,text=C.text,tooltip=false})
    b:SetScript("OnClick",fn);return b
end
function U.Create(parent,callbacks,owner)
    local f=CreateFrame("Frame",nil,parent)
    local title=Text(f,"Duelist Collections",22,C.pale)
    local subtitle=Text(f,"Earn cosmetic rewards through dueling.",12,C.muted)
    local count=Text(f,"",15,C.gold,"RIGHT")
    local categories,filters,tiles={},{},{}
    local model,identity,playerId,scope
    local kind,filter,group,offset,visible,total="background","All","All",0,6,0
    local selected,render
    local list=CreateFrame("Frame",nil,f)
    if list.SetClipsChildren then list:SetClipsChildren(true) end
    local details=Panel(f)
    local preview=CreateFrame("Frame",nil,details)
    local previewLabel=Text(details,"PREVIEW",12,C.gold,"CENTER")
    local name=Text(details,"",18,C.pale,"CENTER")
    local requirement=Text(details,"",12,C.text,"CENTER",true)
    local state=Text(details,"",12,C.muted,"CENTER",true)
    local notice=Text(f,"",11,C.muted,"CENTER",true)
    local empty=Text(list,"No collectibles in this filter",13,C.muted,"CENTER",true)
    local function Scroll(delta)
        if type(delta)~="number" or delta==0 then return end
        offset=math.max(0,math.min(math.max(0,total-visible),offset+(delta>0 and -2 or 2)));render()
    end
    list:EnableMouseWheel(true);list:SetScript("OnMouseWheel",function(_,d)Scroll(d)end)
    local bar=W.ScrollBar(list,function()return visible,total,offset end,function(v)offset=v;render()end)
    for _,pair in ipairs({{"background","Backgrounds"},{"border","Borders"},{"effect","Effects"},{"title","Titles"}}) do
        local k,label=pair[1],pair[2]
        categories[#categories+1]={key=k,label=label,button=Button(f,label,function()
            if k=="title" then callbacks.titles();return end
            kind=k;filter="All";group="All";offset=0;selected=nil;W.CloseChoices();render()
        end)}
    end
    for _,key in ipairs({"All","Collected","Locked"}) do
        local k=key
        filters[#filters+1]={key=k,button=Button(f,key,function()filter=k;selected=nil;offset=0;render()end)}
    end
    local groupControl,groupLabel=W.ChoiceControl(f,180,{fontSize=12})
    groupControl:SetScript("OnClick",function()
        if not model or kind~="background" then return end
        local choices=K.Groups(model)
        for _,choice in ipairs(choices) do choice.label=L(choice.label) end
        W.OpenChoices(groupControl,choices,group,function(key)
            group=key;selected=nil;offset=0;render()
        end,owner or parent)
    end)
    local equip=Button(details,"Equip",function()
        if not selected or not model then return end
        local r=model.byKind[kind][selected]
        if not r or not r.earned or not model.editable or (kind=="effect" and not model.effectEditable) then return end
        local ok,why=K.Equip(kind,r.id)
        if ok then callbacks.changed() else notice:SetText(L(why or "Unable to equip.")) end
    end)
    local remove=Button(details,"Remove",function()
        if not model or not model.editable or (kind=="effect" and not model.effectEditable) then return end
        local ok,why=K.Equip(kind,nil)
        if ok then callbacks.changed() else notice:SetText(L(why or "Unable to remove.")) end
    end)
    local hovered
    local motion=ns.Motion
    local function Reduced()
        return not motion or ns.Settings and ns.Settings.Get and ns.Settings.Get("reduceMotion")==true
    end
    local function PaintSample(tile,run)
        if run==nil then run=hovered==tile end
        local r=tile.item
        if not tile.effectSample then return end
        if r and r.kind=="effect" and tile:IsVisible() then
            tile.effectSample.Paint(r,tile.art:GetWidth(),tile.art:GetHeight(),run and not Reduced(),not r.earned)
        else tile.effectSample.Stop() end
    end
    local function ResetHover(tile,static)
        if hovered==tile then hovered=nil end
        if motion then motion.Stop(tile.previewLight,0) else tile.previewLight:SetAlpha(0) end
        if tile.effectSample then tile.effectSample.Stop() end
        if static then PaintSample(tile,false) end
    end
    local function Hover(tile)
        if not tile.item or not tile:IsVisible() then return end
        if hovered and hovered~=tile then ResetHover(hovered,true) end
        hovered=tile
        PaintSample(tile,true)
        if tile.item.kind~="effect" then
            if motion then motion.Fade(tile.previewLight,.19,.18) else tile.previewLight:SetAlpha(.19) end
        end
    end
    for i=1,8 do
        local tile=Button(list,"",function(self)
            if self.item then selected=self.item.id;render() end
        end)
        tile.picture=CreateFrame("Frame",nil,tile)
        tile.trim=P.CreateBorder(tile.picture)
        tile.art=tile.picture:CreateTexture(nil,"ARTWORK",nil,0)
        tile.crest=tile.picture:CreateTexture(nil,"ARTWORK",nil,1)
        tile.state=Text(tile.picture,"",10,C.pale,"RIGHT")
        tile.previewLight=tile.picture:CreateTexture(nil,"OVERLAY",nil,2)
        tile.previewLight:SetAllPoints(tile.art)
        tile.previewLight:SetColorTexture(1,.80,.42,1)
        tile.previewLight:SetAlpha(0)
        tile:HookScript("OnEnter",Hover)
        tile:HookScript("OnLeave",function(self)ResetHover(self,true)end)
        tile:HookScript("OnHide",function(self)ResetHover(self,false)end)
        tile:EnableMouseWheel(true);tile:SetScript("OnMouseWheel",function(_,d)Scroll(d)end)
        if ns.Tooltips then ns.Tooltips.Bind(tile,function()
            local r=tile.item
            if r then return {title=L(r.name),detail=L(r.requirement).."\n"..L(r.earned and "Collected" or "Locked - click to preview")} end
        end) end
        tile:Hide();tiles[i]=tile
    end
    -- Detail presentation is separate from list layout; both read the same model.
    local function PaintDetails(chosen,w,h,left,right)
        local dh=h-86
        Place(details,f,left+10,86,right,dh)
        local previewH=math.max(1,dh-116)
        Place(previewLabel,details,8,2,right-16,17)
        Place(preview,details,8,20,right-16,previewH-16)
        local appearance={background=K.Art("background",model.equipped.background),border=K.Art("border",model.equipped.border),effect=K.Art("effect",model.equipped.effect)}
        if chosen then appearance[kind]=chosen end
        local mode=callbacks.preview(preview,playerId,scope,identity,appearance,kind)
        previewLabel:SetText(L(mode=="alternate" and "PREVIEW - fallback artwork" or "PREVIEW"))
        Place(name,details,6,previewH+7,right-12,24);name:SetText(L(chosen and chosen.name or "Select a collectible"))
        Place(requirement,details,6,previewH+32,right-12,36);requirement:SetText(L(chosen and chosen.requirement or ""))
        Place(state,details,6,previewH+68,right-12,16)
        state:SetText(chosen and (model.equipped[kind]==chosen.id and L("Equipped") or chosen.earned and L("Collected") or chosen.available and F("Locked - %d / %d",chosen.progress,chosen.target) or L("Locked - progress unavailable")) or "")
        Place(equip,details,7,dh-29,(right-20)/2,24);Place(remove,details,right/2+3,dh-29,(right-20)/2,24)
        local editable=model.editable and (kind~="effect" or model.effectEditable)
        equip:SetEnabled(not not (chosen and chosen.earned and editable and model.equipped[kind]~=chosen.id))
        remove:SetEnabled(editable and model.saved[kind]~=nil)
    end
    function render()
        if not model or not f:IsVisible() then return end
        local w,h=f:GetWidth(),f:GetHeight()
        if w<10 or h<10 then return end
        local left=math.floor(w*.56);local right=w-left-10
        Place(title,f,0,0,w-130,28)
        Place(subtitle,f,1,29,w-140,18)
        Place(count,f,w-145,2,145,28);count:SetText(F("Collected: %d / %d",model.earned,model.total))
        for i,item in ipairs(categories) do
            local q=model.counts[item.key]
            local label=item.label
            item.button.label:SetText(F("%s %d/%d",L(label),q.earned,q.total))
            item.button:SetAlpha(item.key==kind and 1 or .78)
            Place(item.button,f,(i-1)*(w/#categories+1),52,w/#categories-4,27)
        end
        for i,item in ipairs(filters) do
            item.button:SetAlpha(item.key==filter and 1 or .72)
            Place(item.button,f,(i-1)*(left/3+1),86,left/3-4,25)
        end
        local grouped=kind=="background"
        groupControl:SetShown(grouped)
        if grouped then
            local choices=K.Groups(model)
            local label
            for _,choice in ipairs(choices) do if choice.key==group then label=choice.label;break end end
            if not label then group="All";label="All backgrounds";selected=nil;offset=0 end
            groupLabel:SetText(L(label))
            Place(groupControl,f,0,116,left-4,25)
        end
        local listY=grouped and 146 or 116
        local listH=math.max(1,h-listY-28)
        Place(list,f,0,listY,left,listH)
        local filtered,matching={},{}
        for _,r in ipairs(model.rows) do
            if r.kind==kind and (not grouped or K.InGroup(r,group)) and
                (filter=="All" or (filter=="Collected" and r.earned) or (filter=="Locked" and not r.earned)) then
                filtered[#filtered+1]=r;matching[r.id]=r
            end
        end
        total=#filtered
        local tw=math.max(1,(left-24)/2)
        local th=math.max(80,math.min(108,math.floor(listH/3)-5))
        visible=math.max(2,math.min(#tiles,math.floor(listH/(th+5))*2))
        offset=math.max(0,math.min(math.floor(offset or 0),math.max(0,total-visible)))
        if not selected or not matching[selected] then
            local first=matching[model.equipped[kind]] or filtered[1]
            selected=first and first.id or nil
        end
        local chosen=selected and matching[selected]
        for i,tile in ipairs(tiles) do
            local r=i<=visible and filtered[offset+i] or nil
            local changed=not r or not tile.item or tile.item.id~=r.id or tile.item.kind~=r.kind
            if changed then
                ResetHover(tile,false)
                if ns.Tooltips then ns.Tooltips.Hide(tile,true) end
            end
            tile.item=r;tile:SetShown(r~=nil)
            if tile.effectSample and (not r or r.kind~="effect") then tile.effectSample.Stop() end
            if r then
                local x=((i-1)%2)*(tw+6);local y=math.floor((i-1)/2)*(th+5)
                Place(tile,list,x,y,tw,th)
                Place(tile.picture,tile,4,4,tw-8,th-27)
                Place(tile.art,tile.picture,5,5,tw-18,th-37)
                local faction=identity and identity.faction
                local bg=r.kind=="background" and r or K.Art("background",model.equipped.background)
                P.PaintBackdrop(tile.art,bg,faction,tw-18,th-37)
                P.PaintBorder(tile.trim,r.kind=="border" and r or nil)
                local aspect=P.PaintBackdropMark(tile.crest,bg,faction,true)
                if aspect then
                    local ch=math.max(1,math.min(th-40,(tw-18)/aspect))
                    Place(tile.crest,tile.picture,(tw-8-ch*aspect)/2,4,ch*aspect,ch)
                end
                if r.kind=="effect" then
                    tile.art:SetColorTexture(.025,.025,.035,1);tile.art:SetTexCoord(0,1,0,1)
                    tile.art:SetVertexColor(1,1,1,1);tile.crest:Hide()
                    if not tile.effectSample then tile.effectSample=P.CreateEffectLayer(tile.picture,tile.art) end
                    PaintSample(tile)
                end
                tile.crest:SetDesaturated(not r.earned)
                tile.art:SetDesaturated(not r.earned)
                tile.art:SetAlpha(r.earned and 1 or .67)
                Place(tile.label,tile,3,th-22,tw-6,19)
                tile.label:SetText(L(r.name));tile.label:SetTextColor(unpack(r.earned and C.pale or C.muted))
                Place(tile.state,tile.picture,2,2,tw-15,16)
                tile.state:SetText(L(model.equipped[kind]==r.id and "Equipped" or r.earned and "Collected" or "Locked"))
                tile.state:SetTextColor(unpack(r.earned and C.gold or C.text))
                tile:SetAlpha(chosen and chosen.id==r.id and 1 or .83)
            end
        end
        Place(empty,list,2,0,left-20,listH);empty:SetShown(total==0);bar:Refresh()
        PaintDetails(chosen,w,h,left,right)
        Place(notice,f,0,h-26,left,24)
        if ns.ConnectedInterface then ns.ConnectedInterface.Validate() end
    end
    function f.GetConnectedTarget(rewardKind,id,sample)
        if not model or model.scope~="LOCAL" or not f:IsVisible() or kind~=rewardKind then return end
        for _,tile in ipairs(tiles)do
            local item=tile.item
            if item and item.kind==rewardKind and item.id==id
                and (sample==true or item.earned==true) and tile:IsVisible() then
                return tile,tile.art,list
            end
        end
    end
    -- Use the actual cosmetic model's achievement relationship. If several
    -- items share a requirement, reveal the first eligible catalogue item;
    -- never equip it or claim the rest arrived.
    function f.RevealConnectedReward(achievement,sample)
        if not model or model.scope~="LOCAL" or not f:IsVisible() then return end
        local item
        for _,row in ipairs(model.rows)do
            if row.achievement==achievement and (sample==true or row.earned==true) then item=row;break end
        end
        if not item then return end
        kind=item.kind;filter="All";group="All";selected=item.id
        local index=0
        for _,row in ipairs(model.rows)do
            if row.kind==kind then
                index=index+1
                if row.id==item.id then break end
            end
        end
        offset=math.max(0,math.floor((index-1)/2)*2)
        W.CloseChoices();render()
        if f.GetConnectedTarget(item.kind,item.id,sample) then return item.kind,item.id end
    end
    function f.Paint(nextModel,id,info)
        model=nextModel;playerId=id;identity=info;scope=model.scope
        notice:SetText(L(scope=="SIMULATED" and "Preview only - test rewards do not unlock cosmetics." or not model.editable and "Collection preferences unavailable." or "Select any collectible to preview it."))
        render()
    end
    local function ClearPreviews()
        for _,tile in ipairs(tiles) do ResetHover(tile,false);tile.item=nil end
    end
    function f.Reset()ClearPreviews();model=nil;identity=nil;playerId=nil;selected=nil;kind="background";filter="All";group="All";offset=0 end
    f:SetScript("OnSizeChanged",render)
    f:SetScript("OnHide",function()
        ClearPreviews();model=nil;identity=nil;playerId=nil;W.CloseChoices()
        if ns.ConnectedInterface then ns.ConnectedInterface.Validate() end
    end)
    f:Hide();return f
end
