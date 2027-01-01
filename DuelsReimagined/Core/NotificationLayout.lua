local _,ns=...
-- A character-local presentation preference. Keep the optional layout separate
-- from the competitive settings and never create or migrate a preference root.
local L={}
ns.NotificationLayout=L
local function Root()
    local state=ns.Settings.GetPreferenceMigrationState()
    if state~="ready" and state~="migrated" then return end
    local db=_G.DuelsReimaginedCharacterPreferences
    if type(db)=="table" and type(db.preferenceV1)=="table" and db.preferenceV1.version==1
        and type(db.preferenceV1.values)=="table" then return db end
end
local function Entry(create)
    local db=Root()
    if not db then return end
    local p=db.notificationLayoutV1
    if create and p==nil then p={};db.notificationLayoutV1=p end
    if type(p)=="table" then return p end
end
function L.Detached()
    local p=Entry()
    return p~=nil and p.detached==true
end
function L.Default()return .5,.62,1 end
function L.Get()
    local p=Entry()
    if p and ns.Notifications then
        local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        local bw,bh=ns.Notifications.LayoutSize()
        local x,y,s=ns.Settings.ClampVisualLayout(p.x,p.y,p.scale,w,h,bw,bh)
        if x then return x,y,s,true end
    end
    return L.Default()
end
function L.SetDetached(value)
    if type(value)~="boolean" then return false end
    local p=Entry(true)
    if not p then return false end
    p.detached=value
    if ns.Notifications then ns.Notifications.Refresh();ns.Notifications.Reanchor() end
    return true
end
function L.Save(x,y,s,reset)
    local p=Entry()
    if not p or not p.detached then return false end
    if reset then p.x,p.y,p.scale=nil,nil,nil;return true end
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    local bw,bh=ns.Notifications.LayoutSize()
    x,y,s=ns.Settings.ClampVisualLayout(x,y,s,w,h,bw,bh)
    if not x then return false end
    p.x,p.y,p.scale=x,y,s
    return true
end
