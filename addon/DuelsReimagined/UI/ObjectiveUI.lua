local _,ns=...
local U={};ns.ObjectiveUI=U
local S,C=ns.Style,ns.Style.color
local function L(v)return ns.Localization and ns.Localization.Text(v) or v end
local panel,timer,collapsed
local function Safe()
    if type(InCombatLockdown)~="function" then return false end
    local ok,v=pcall(InCombatLockdown)
    if ok and ns.RuntimeSafety then v=ns.RuntimeSafety.Plain(v,nil,"boolean") end
    return ok and v==false
end
local function Refresh()
    if ns.DuelHUD and ns.DuelHUD.ObjectivesChanged then ns.DuelHUD.ObjectivesChanged() end
end
local function Place(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function StopTimer()
    if timer then timer:Cancel();timer=nil end
end
function U.TimerCount()return timer and 1 or 0 end
function U.Suspend()
    StopTimer()
    if panel then panel:Hide() end
end
function U.Bookmark(parent)
    local b=S.Action(parent,"+", "footer")
    b:Hide()
    local key,complete
    local function Paint()
        local on=key and ns.Objectives.IsBookmarked(key)
        b.label:SetText(on and "−" or "+")
        b:SetShown(key~=nil and (on or not complete))
        b:SetEnabled(key~=nil and (on or not complete))
    end
    b.Paint=function(id,done)key,complete=id,done;Paint() end
    if ns.Tooltips then ns.Tooltips.Bind(b,function()
        return {title=L(key and ns.Objectives.IsBookmarked(key) and "Remove bookmark" or "Bookmark objective"),
            detail=L("Track this objective inside the Duel Widget. Up to three objectives.")}
    end) end
    b:SetScript("OnClick",function()
        if not key or not Safe() then return end
        local ok,why=ns.Objectives.Toggle(key)
        Paint()
        if ok then Refresh()
        elseif ns.Feedback and ns.Feedback.Toast then ns.Feedback.Toast(L(why),b) end
    end)
    return b
end
local colors={daily={.83,.57,.23},weekly={.34,.62,.86},achievement={.83,.66,.28}}
local function Open(row)
    if not Safe() then return end
    if not ns.Window or not ns.Window.frame then return end
    if not ns.Window.frame:IsShown() then ns.Window.Toggle() end
    if not ns.Window.frame:IsShown() then return end
    if row.kind=="achievement" then
        if ns.AchievementUI then ns.AchievementUI.OpenAchievement(row.id) end
    elseif ns.CompetitiveUI then ns.CompetitiveUI.OpenMyChallenges() end
end
local Schedule
local function Build(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:Hide()
    f.header=S.Action(f,L("Objectives"),"footer")
    f.header:SetScript("OnClick",function() if Safe() then collapsed=not collapsed;Refresh() end end)
    f.rows={}
    for i=1,3 do
        local r=CreateFrame("Button",nil,f)
        r:RegisterForClicks("LeftButtonUp")
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.label=S.Text(r,"",11,C.text)
        r.label:SetJustifyH("LEFT");r.label:SetWordWrap(false)
        r.count=S.Text(r,"",11,C.pale)
        r.count:SetJustifyH("RIGHT")
        r.bar=CreateFrame("StatusBar",nil,r)
        r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        r.bar:SetMinMaxValues(0,1)
        local bg=r.bar:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(r.bar);bg:SetColorTexture(.16,.11,.07,1)
        r.remove=U.Bookmark(r)
        r:SetScript("OnClick",function() if r.row then Open(r.row) end end)
        if ns.Tooltips then ns.Tooltips.Bind(r,function()
            return r.row and {title=L(r.row.title),detail=L("Click to open the objective.")}
        end) end
        f.rows[i]=r
    end
    f:HookScript("OnHide",StopTimer)
    f:HookScript("OnShow",function()
        if f.model and f.completed then Schedule(f.model,f.completed) end
    end)
    return f
end
Schedule=function(model,completed)
    StopTimer()
    if not panel or not panel:IsVisible() or not C_Timer or not C_Timer.NewTimer then return end
    local now=ns.Objectives.Now()
    local delay=completed[1] and 2 or now and model.nextReset and math.max(1,model.nextReset-now)
    if not delay then return end
    timer=C_Timer.NewTimer(delay,function()
        timer=nil
        if not panel:IsVisible() then return end
        if completed[1] then ns.Objectives.Remove(completed) end
        ns.Objectives.Invalidate();Refresh()
    end)
end
function U.Layout(parent,width,y,allowed)
    if not allowed or not Safe() then U.Suspend();return 0 end
    local model=ns.Objectives.Model()
    local rows=model.rows
    if #rows==0 then U.Suspend();return 0 end
    if not panel then panel=Build(parent) end
    local count=collapsed and 0 or #rows
    local height=28+count*42
    Place(panel,parent,12,y,width-24,height)
    Place(panel.header,panel,0,0,width-24,24)
    panel.header.label:SetText(L("Objectives").." ("..#rows..") "..(collapsed and "+" or "−"))
    local done={}
    for i,r in ipairs(panel.rows) do
        local row=rows[i]
        r.row=row;r:SetShown(i<=count)
        if row then
            local color=colors[row.kind] or C.gold
            Place(r,panel,4,26+(i-1)*42,width-32,40)
            Place(r.icon,r,2,4,30,30)
            Place(r.label,r,38,1,width-144,18)
            S.ConstrainText(r.label,width-144,18,8)
            Place(r.bar,r,38,24,width-144,7)
            Place(r.count,r,width-103,2,46,19)
            Place(r.remove,r,width-55,1,20,20)
            r.remove.Paint(row.key,row.complete)
            r.label:SetText(L(row.title))
            r.count:SetText(row.unavailable and "—" or tostring(row.progress).."/"..row.target)
            r.bar:SetValue(row.unavailable and 0 or row.progress/row.target)
            r.bar:SetStatusBarColor(unpack(row.complete and {1,.78,.28} or color))
            r.label:SetTextColor(unpack(row.complete and C.gold or C.text))
            if row.kind=="achievement" and ns.AchievementUI then ns.AchievementUI.PaintAchievementIcon(r.icon,row.id,false)
            elseif ns.ChallengesUI then ns.ChallengesUI.PaintObjective(r.icon,row.id) end
            if row.complete then done[#done+1]=row.key end
        end
    end
    local changed=panel.model~=model
    panel.model,panel.completed=model,done
    panel:Show()
    -- Do not restart the completion delay or reset timer on ordinary health paints.
    if changed or not timer then Schedule(model,done) end
    return height+4
end
