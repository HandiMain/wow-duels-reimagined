local _,ns=...
-- Reusable local Combat Review panel. No collection or persistence here.
local S,C=ns.Style,ns.Style.color
local M=ns.CombatReviewMetrics
local U={};ns.CombatMetricsUI=U
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local function F(v,...)return (ns.Localization and ns.Localization.Format or string.format)(v,...)end
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p);S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9});return f
end
local function Text(p,size,color,align,wrap)
    local t=S.Text(p,"",size,color or C.text);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(wrap==true);return t
end
local function Put(t,p,x,y,w,h,value,color,wrap)
    At(t,p,x,y,w,h);t:SetText(value or "");if color then t:SetTextColor(unpack(color))end
    S.ConstrainText(t,w,h,9,wrap==true)
end
local function SpellInfo(id,client)
    local current=ns.Client and ((client=="retail" and ns.Client.IsRetail and ns.Client.IsRetail()) or (client=="forever" and ns.Client.IsForever and ns.Client.IsForever()))
    local name=current and ns.ReviewSpellInfo and ns.ReviewSpellInfo.Identity(id)
    return name or F("Spell #%s",tostring(id))
end
local palette={{.91,.42,.29,1},{.85,.64,.34,1},{.47,.8,.49,1},{.43,.68,.87,1}}
function U.New(parent,jump,formatter)
    local root=Panel(parent);root:Hide()
    local V={};local title=Text(root,18,C.pale);local hint=Text(root,12,C.muted,"LEFT",true)
    local cards,rows,sections={},{},{}
    for i=1,4 do
        local p=Panel(root);p.label=Text(p,12,C.muted,"CENTER",true);p.value=Text(p,22,palette[i],"CENTER");cards[i]=p
    end
    local distribution=Panel(root);distribution.title=Text(distribution,16,C.pale);distribution.rows={}
    for i=1,4 do
        local row={name=Text(distribution,12,C.text),value=Text(distribution,12,C.text,"RIGHT")}
        row.track=distribution:CreateTexture(nil,"BACKGROUND");row.track:SetColorTexture(.16,.12,.08,1)
        row.fill=distribution:CreateTexture(nil,"ARTWORK");row.fill:SetColorTexture(unpack(palette[i]));distribution.rows[i]=row
    end
    local function Row(i)
        local b=rows[i]
        if not b then
            b=S.Action(root,"","footer",{plate="dark",tooltip=false,minimumFont=9,refitOnText=true})
            b.name=Text(b,12,C.text);b.value=Text(b,12,C.pale,"RIGHT");b.bar=b:CreateTexture(nil,"ARTWORK");b.bar:SetColorTexture(.75,.55,.27,.68)
            b:SetScript("OnClick",function(self)if self.moment then jump(self.moment)end end)
            if ns.Tooltips and ns.Tooltips.BindReviewSpell then ns.Tooltips.BindReviewSpell(b,function(self)
                if self.spell then return self.spell,self.client,L("Recorded combat statistics.") end
            end)end
            rows[i]=b
        end
        return b
    end
    local function Clear()
        for _,p in ipairs(cards)do p:Hide()end
        for _,p in ipairs(rows)do p.moment=nil;p.spell=nil;p.client=nil;p:Hide()end
        for _,p in ipairs(sections)do p:Hide()end
        distribution:Hide()
    end
    function V.Hide()Clear();root:Hide()end
    function V.Draw(w,y,record,analysis,pending)
        Clear();root:Show();At(root,parent,0,y,w,1)
        local view=M.Project(record)
        Put(title,root,12,8,w-24,25,L("Combat Performance"))
        if view.status=="unavailable" then
            Put(hint,root,12,39,w-24,40,L(pending and "Finalizing combat statistics…" or "Damage and healing were not recorded for this duel."),C.muted,true)
            root:SetHeight(88);return y+98
        end
        local label=view.status=="partial" and "Partial combat statistics • only attributable values are shown." or "Recorded combat statistics • Blizzard damage meter."
        if view.estimate then label=view.metrics.mixed and "Combat totals include other players" or "Estimated combat totals" end
        Put(hint,root,12,38,w-24,37,L(label),C.muted,true)
        local cols=view.estimate and (w>=450 and 3 or 1) or w>=680 and 4 or 2
        local cw=(w-24-(cols-1)*8)/cols
        for i,d in ipairs(view.rows)do
            local p=cards[i]
            At(p,root,12+((i-1)%cols)*(cw+8),80+math.floor((i-1)/cols)*82,cw,74);p:Show()
            Put(p.label,p,5,7,cw-10,23,L(d.label))
            Put(p.value,p,5,34,cw-10,32,d.amount==nil and L(view.estimate and "Not available" or "Not recorded") or M.Format(d.amount),d.amount==nil and C.muted or palette[i])
        end
        local yy=80+math.ceil(#view.rows/cols)*82
        if view.dps~=nil then
            local t=sections[1] or Text(root,12,C.text,"LEFT",true);sections[1]=t
            Put(t,root,12,yy,w-24,26,F("Damage per second: %s • observed combat duration %.1fs",M.Format(view.dps),view.seconds));t:Show();yy=yy+30
        end
        if view.distribution and view.metrics.totals.damage>0 then
            At(distribution,root,12,yy,w-24,151);distribution:Show()
            Put(distribution.title,distribution,10,7,w-44,25,L("Damage sources"))
            local total=view.metrics.totals.damage
            for i,c in ipairs(M.categories)do
                local r=distribution.rows[i];local v=view.distribution[c.key]
                local rw=w-44;local ly=38+(i-1)*26
                Put(r.name,distribution,10,ly,rw*.42,21,L(c.label))
                Put(r.value,distribution,10+rw*.75,ly,rw*.25,21,string.format("%.1f%%",100*v/total))
                At(r.track,distribution,10+rw*.43,ly+8,rw*.30,7)
                At(r.fill,distribution,10+rw*.43,ly+8,rw*.30*v/total,7);r.fill:SetShown(v>0)
            end
            yy=yy+159
        end
        local moments={}
        for _,v in ipairs(analysis and analysis.activations or {})do moments[v.row.id]=moments[v.row.id] or v.row end
        local used,section=0,2
        for _,d in ipairs(M.definitions)do
            local group=view.spells[d.key]
            if group then
                local text=sections[section] or Text(root,15,C.pale,"LEFT",true);sections[section]=text;section=section+1
                local count=math.min(12,#group.rows)
                local label=F("%s by ability",L(d.label))..(not group.complete and " • "..L("partial") or "")..(#group.rows>count and " • "..L("top 12") or "")
                Put(text,root,12,yy,w-24,26,label);text:Show();yy=yy+30
                for i=1,count do
                    local v=group.rows[i];used=used+1;local b=Row(used)
                    b.spell={id=v.id,name=SpellInfo(v.id,record.client)};b.client=record.client
                    b.moment=moments[v.id] and {row=moments[v.id]} or nil;b:SetEnabled(b.moment~=nil);b.label:SetText("")
                    At(b,root,12,yy,w-24,32);b:Show()
                    Put(b.name,b,8,2,(w-40)*.58,23,b.spell.name)
                    Put(b.value,b,8+(w-40)*.58,2,(w-40)*.42,23,M.Format(v.amount))
                    At(b.bar,b,8,27,(w-40)*(group.total>0 and v.amount/group.total or 0),3);b.bar:SetShown(v.amount>0)
                    yy=yy+36
                end
            end
        end
        local words=not view.estimate and formatter and formatter(view)
        if words then
            local text=sections[section] or Text(root,12,C.text,"LEFT",true);sections[section]=text
            local h=math.max(42,math.ceil(#words/math.max(12,(w-24)/8))*17+12)
            Put(text,root,12,yy,w-24,h,words,C.text,true);text:Show();yy=yy+h+5
        end
        root:SetHeight(yy+10);return y+yy+20
    end
    return V
end
