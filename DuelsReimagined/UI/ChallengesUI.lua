local _,ns=...
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
local function F(s,...)return (ns.Localization and ns.Localization.Format or string.format)(s,...)end
local U={};ns.ChallengesUI=U
local S,C=ns.Style,ns.Style.color
-- Approved original artwork; one atlas and one mapping shared by all challenge surfaces.
local ART="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ChallengeIcons.png"
local objectives={unique=0,defeated=0,duels=1,wins=3,best=3,rematch=2,long60=4,long120=4,classes=5,winclasses=5}
local rewards={["challenge-d21"]=6,["challenge-w36"]=6,["challenge-w9"]=7,["challenge-d100"]=8,["challenge-d400"]=8}
local factions={Alliance=10,Horde=11}
local function PaintCell(texture,slot)
    texture:SetTexture(ART)
    local x,y=(slot%4)*128,math.floor(slot/4)*128
    texture:SetTexCoord((x+.5)/512,(x+127.5)/512,(y+.5)/512,(y+127.5)/512)
    if ns.Chrome and ns.Chrome.Sharp then ns.Chrome.Sharp(texture) end
end
function U.PaintObjective(texture,key)
    PaintCell(texture,objectives[key] or 1)
    return objectives[key]~=nil
end
function U.PaintReward(texture,id)
    PaintCell(texture,rewards[id] or 6)
    return rewards[id]~=nil
end
function U.IsReward(id) return rewards[id]~=nil end
function U.PaintCategory(texture) PaintCell(texture,1) end
function U.PaintFaction(texture,faction)
    local slot=factions[faction]
    if slot then PaintCell(texture,slot);texture:Show()
    else texture:SetTexture(nil);texture:Hide() end
    return slot~=nil
end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Panel(p)
    local f=CreateFrame("Frame",nil,p)
    S.Skin(f,C.body,{corner=8,edge=C.goldDim,shine=.10,shade=.10,rim=.65});return f
end
local function Text(p,size,color,align)
    local t=S.Text(p,"",size,color or C.text)
    t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE");t:SetWordWrap(false);return t
end
local function Now()
    if type(GetServerTime)~="function" then return nil end
    local ok,v=pcall(GetServerTime)
    if ok and (not issecretvalue or not issecretvalue(v)) and type(v)=="number" and v>=1 and v<=4102444800 then return math.floor(v) end
end
local function Clock(n)
    if not n then return L("Reset unavailable") end
    n=math.max(0,n);local days=math.floor(n/86400);local hours=math.floor(n/3600)%24;local minutes=math.floor(n/60)%60
    return days>0 and F("Resets in %dd %dh",days,hours) or F("Resets in %dh %02dm",hours,minutes)
end
local function Progress(parent)
    local f=CreateFrame("StatusBar",nil,parent)
    f:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    f:SetStatusBarColor(.73,.46,.20,1);f:SetMinMaxValues(0,1)
    local bg=f:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(f);bg:SetColorTexture(.08,.065,.045,1)
    return f
end
local function Row(parent)
    local f=Panel(parent)
    f.icon=f:CreateTexture(nil,"ARTWORK");f.icon:SetTexCoord(.07,.93,.07,.93)
    f.name=Text(f,15,C.pale);f.desc=Text(f,12,C.text);f.desc:SetWordWrap(true)
    f.count=Text(f,13,C.text,"RIGHT");f.bar=Progress(f)
    if ns.ObjectiveUI then f.bookmark=ns.ObjectiveUI.Bookmark(f) end
    function f.Layout(w,h)
        local icon=math.min(42,h-12)
        Place(f.icon,f,6,6,icon,icon)
        local x=icon+14
        Place(f.name,f,x,2,w-x-(f.bookmark and 32 or 8),20)
        if f.bookmark then Place(f.bookmark,f,w-28,2,24,20) end
        Place(f.desc,f,x,21,w-x-8,math.max(22,h-40))
        Place(f.bar,f,x,h-15,w-x-66,7)
        Place(f.count,f,w-62,h-24,54,22)
    end
    function f.Paint(r,kind,reset,enabled)
        if f.bookmark then f.bookmark.Paint(enabled and r and ns.Objectives.ChallengeKey(kind,reset,r.key) or nil,r and r.complete) end
        f:SetShown(r~=nil);if not r then return end
        f.name:SetText(L(r.name));local template=ns.Challenges.DescriptionTemplate(r.key)
        f.desc:SetText(template and F(template,r.target) or L(r.description))
        U.PaintObjective(f.icon,r.key)
        f.count:SetText(r.complete and L("Done") or r.progress.."/"..r.target)
        f.count:SetTextColor(r.complete and .49 or 1,r.complete and .92 or .84,r.complete and .30 or .60)
        f.bar:SetValue(r.target>0 and r.progress/r.target or 0)
    end
    return f
end
local function Column(parent,label)
    local f=Panel(parent);f.title=Text(f,17,C.pale);f.title:SetText(L(label))
    f.clock=Text(f,11,C.text,"RIGHT")
    f.rows={Row(f),Row(f),Row(f)}
    function f.Layout(w,h)
        Place(f.title,f,10,3,w*.52,24);Place(f.clock,f,w*.52,4,w*.48-10,23)
        local rh=math.floor((h-39)/3)
        for i,r in ipairs(f.rows) do Place(r,f,7,31+(i-1)*rh,w-14,rh-5);r.Layout(w-14,rh-5) end
    end
    return f
end
local function Reward(parent)
    local f=Panel(parent)
    f.icon=f:CreateTexture(nil,"ARTWORK");f.icon:SetTexCoord(.07,.93,.07,.93)
    f.name=Text(f,15,C.pale);f.kind=Text(f,12,C.text);f.kind:SetWordWrap(true)
    f.count=Text(f,14,C.pale,"RIGHT");f.bar=Progress(f)
    function f.Layout(w,h)
        local icon=math.min(46,h-12)
        Place(f.icon,f,9,7,icon,icon)
        local x=icon+19
        Place(f.name,f,x,4,w-x-60,22)
        Place(f.count,f,w-62,4,54,22)
        Place(f.kind,f,x,26,w-x-8,math.max(22,h-42))
        Place(f.bar,f,x,h-12,w-x-10,7)
    end
    function f.Paint(r,total)
        f.name:SetText(L(r and r.name or "All milestones completed"))
        f.kind:SetText(L(r and r.kind or "Lifetime progress retained"))
        f.count:SetText(r and (r.progress.."/"..r.target) or tostring(total))
        f.bar:SetValue(r and r.progress/r.target or 1)
        U.PaintReward(f.icon,r and r.id)
    end
    return f
end
function U.Create(parent)
    local f=CreateFrame("Frame",nil,parent);f:Hide()
    local hero=Panel(f);local portrait=hero:CreateTexture(nil,"ARTWORK")
    local name=Text(hero,22,C.pale);local identity=Text(hero,13,C.text)
    local faction=hero:CreateTexture(nil,"ARTWORK")
    local daily,weekly=Column(f,"Daily Challenges"),Column(f,"Weekly Challenges")
    local hint=Text(f,12,C.text,"CENTER")
    local dr,wr=Reward(f),Reward(f)
    local model,data,id,info,spec
    local function Layout()
        local w,h=f:GetWidth(),f:GetHeight()
        local col=math.floor((w-10)/2)
        local heroH=62;local rewardH=math.min(82,math.max(70,h*.17))
        local listsH=math.max(198,h-heroH-rewardH-42)
        Place(hero,f,0,0,w,heroH)
        Place(portrait,hero,9,8,46,46);Place(name,hero,65,5,w-125,28);Place(identity,hero,65,34,w-125,22)
        Place(faction,hero,w-65,2,58,58)
        Place(daily,f,0,heroH+8,col,listsH);daily.Layout(col,listsH)
        Place(weekly,f,col+10,heroH+8,w-col-10,listsH);weekly.Layout(w-col-10,listsH)
        Place(hint,f,0,heroH+listsH+10,w,23)
        Place(dr,f,0,h-rewardH,col,rewardH);dr.Layout(col,rewardH)
        Place(wr,f,col+10,h-rewardH,w-col-10,rewardH);wr.Layout(w-col-10,rewardH)
    end
    local function Render(now)
        if not data then return end
        if data.scope=="LOCAL" and ns.CompetitiveStorage.ReadChallenges then
            model=ns.CompetitiveStorage.ReadChallenges(now)
        else
            model=ns.Challenges.Model(nil,now,data.client,true)
        end
        model=model or {daily={},weekly={},dailyTotal=0,weeklyTotal=0,reason="Challenge progress unavailable"}
        if data.scope=="LOCAL" and model.available and f:IsVisible() and ns.Feedback and ns.Feedback.Acknowledge then
            ns.Feedback.Acknowledge("profile-challenges-v1")
        end
        for i=1,3 do
            daily.rows[i].Paint(model.daily[i],"daily",model.dailyReset,model.available and data.scope=="LOCAL")
            weekly.rows[i].Paint(model.weekly[i],"weekly",model.weeklyReset,model.available and data.scope=="LOCAL")
        end
        dr.Paint(model.dailyReward,model.dailyTotal);wr.Paint(model.weeklyReward,model.weeklyTotal)
        if not model.dailyReset then dr:Hide();wr:Hide() else dr:Show();wr:Show() end
        hint:SetText(L(data.scope~="LOCAL" and "Local test — no challenge progress or rewards saved"
            or model.reason or "Complete challenges to unlock cosmetic rewards."))
        daily.clock:SetText(Clock(now and model.dailyReset and model.dailyReset-now))
        weekly.clock:SetText(Clock(now and model.weeklyReset and model.weeklyReset-now))
    end
    function f.Paint(d,playerId,v,specialization)
        data,id,info,spec=d,playerId,v,specialization
        Layout()
        name:SetText(v and (v.name or v.fullName) or L("Unknown player"))
        local race=ns.PlayerShowcase.Race(id,d.scope)
        identity:SetText(v and ((race and race.." " or "")..(v.class or "Unknown class")..
            (spec and "  •  "..spec or "").."  •  "..(v.faction or "Unknown faction")) or "Identity unavailable")
        ns.PlayerShowcase.PaintPortrait(portrait,id,d.scope,v)
        local fact=v and v.faction
        U.PaintFaction(faction,fact)
        Render(Now())
    end
    -- Only tick text while this tab is visible; re-read state at reset.
    local elapsed=0
    f:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt;if elapsed<1 then return end;elapsed=0
        local now=Now()
        if not now or not model then return end
        if (model.dailyReset and now>=model.dailyReset) or (model.weeklyReset and now>=model.weeklyReset) then Render(now)
        else
            daily.clock:SetText(Clock(model.dailyReset and model.dailyReset-now))
            weekly.clock:SetText(Clock(model.weeklyReset and model.weeklyReset-now))
        end
    end)
    f:SetScript("OnHide",function()elapsed=0;data=nil;model=nil end)
    return f
end
