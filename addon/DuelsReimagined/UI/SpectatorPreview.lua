local _,ns=...
-- Temporary isolated solo rehearsal. No live spectator data calls, match
-- events, networking, records, scores or SavedVariables writes.
local V=ns.SpectatorBroadcast
if not V then return end
local P={};ns.SpectatorPreview=P
local Style,C=ns.Style,ns.Style.color
local function Tr(s) return ns.Localization.Text(s) end
local root,score,teams
local saved={rows={},owner="preview"}
local count,elapsed,accum,paused=5,0,0,false
local optionsOwned=false
local lastIntroDigit
local fixtures={
    {"Aster","MAGE",{45438,190319,118,2139}},
    {"Dain","WARRIOR",{871,118038,107574,6552}},
    {"Rūta","PRIEST",{33206,47585,10060,8122}},
    {"Vesper","ROGUE",{31224,5277,1856,1766}},
    {"Mira","DRUID",{22812,61336,102342,5211}},
    {"Solara","PALADIN",{642,31884,1022,96231}},
    {"Кедр","SHAMAN",{108271,114050,57994,108280}},
    {"Neris","WARLOCK",{104773,108416,48020,19647}},
    {"Kestrel","HUNTER",{186265,109304,19574,147362}},
    {"Arden","DEMONHUNTER",{198589,196555,191427,183752}},
}
local function Texture(parent,layer,atlas)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    if atlas and ns.Client.IsRetail() and t.SetAtlas then pcall(t.SetAtlas,t,atlas) end
    return t
end
local function ClassAtlas(class)
    if ns.Client.IsRetail() and type(GetClassAtlas)=="function" then
        local ok,atlas=pcall(GetClassAtlas,class)
        if ok then return atlas end
    end
end
local function ClassTexture(texture,class)
    local atlas=ClassAtlas(class)
    if atlas and texture.SetAtlas then pcall(texture.SetAtlas,texture,atlas)
    elseif CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
        texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        texture:SetTexCoord(unpack(CLASS_ICON_TCOORDS[class]))
    end
end
local function Label(parent,text,size,clr)
    local l=Style.Text(parent,text,size,clr or C.text,true)
    -- Match the native broadcast's game typography in the isolated
    -- rehearsal; do not change any live commentator font object.
    if l.SetFont and l.GetFont then
        local _,actual=l:GetFont()
        l:SetFont("Fonts\\FRIZQT__.TTF",actual or size,"OUTLINE")
    end
    l:SetJustifyH("CENTER");return l
end
local function Bar(parent,w,h,r,g,b)
    local f=CreateFrame("StatusBar",nil,parent)
    f:SetSize(w,h);f:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    if f.GetStatusBarTexture then
        local tex=f:GetStatusBarTexture()
        if ns.Client.IsRetail() and tex and tex.SetAtlas then pcall(tex.SetAtlas,tex,"_Bar-mid") end
    end
    f:SetStatusBarColor(r,g,b);f:SetMinMaxValues(0,100);f:SetValue(100)
    local bg=Texture(f,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.075,.048,.03,.82)
    return f
end
local function Spell(parent,id,size,round)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(size,size)
    f.icon=Texture(f);f.icon:SetAllPoints()
    local ok,tex=pcall(function()
        if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
        if GetSpellTexture then return GetSpellTexture(id) end
    end)
    if ok and ns.RuntimeSafety.Plain(tex) then f.icon:SetTexture(tex) end
    if round then
        f.icon:ClearAllPoints();f.icon:SetSize(37,37);f.icon:SetPoint("CENTER")
        if ns.Client.IsRetail() and f.CreateMaskTexture and f.icon.AddMaskTexture then
            local mask=f:CreateMaskTexture()
            mask:SetAtlas("CircleMaskScalable");mask:SetAllPoints(f.icon)
            f.icon:AddMaskTexture(mask)
        end
        local rim=Texture(f,"OVERLAY","Trinket-Frame");rim:SetAllPoints(f)
        f.Overlay=rim
    end
    f.timer=Label(f,"",size*.55);f.timer:SetPoint("CENTER")
    return f
end
local function Score(parent)
    local f=CreateFrame("Frame",nil,parent);f:SetSize(500,50)
    f.Bar=Texture(f,"BACKGROUND","_Score-Team-mid");f.Bar:SetAllPoints()
    for i,key in ipairs({"ScoreLeft","ScoreRight"}) do
        local b=CreateFrame("Frame",nil,f);f[key]=b;b:SetSize(52,52)
        b:SetPoint(i==1 and "RIGHT" or "LEFT",f.Bar,i==1 and "LEFT" or "RIGHT",i==1 and 10 or -10,0)
        local bg=Texture(b,"BACKGROUND","Score-Team");bg:SetAllPoints()
        b.Label=Label(b,"0",25);b.Label:SetPoint("CENTER")
    end
    f.Team1Name=Label(f,COMMENTATOR_TEAM_NAME_1 or "Team 1",21)
    f.Team2Name=Label(f,COMMENTATOR_TEAM_NAME_2 or "Team 2",21)
    f.Team1Name:SetPoint("CENTER",f.Bar,"CENTER",-140,0)
    f.Team2Name:SetPoint("CENTER",f.Bar,"CENTER",140,0)
    Style.ConstrainText(f.Team1Name,170,40,12,false)
    Style.ConstrainText(f.Team2Name,170,40,12,false)
    f.Clock=CreateFrame("Frame",nil,f);f.Clock:SetSize(118,52)
    f.Clock:SetPoint("CENTER",f.Bar,"BOTTOM",0,-10)
    local bg=Texture(f.Clock,"BACKGROUND","Frame-Timer");bg:SetAllPoints()
    f.Clock.Label=Label(f.Clock,"00:00",22);f.Clock.Label:SetPoint("CENTER",0,-2)
    f.Dampener=CreateFrame("Frame",nil,f);f.Dampener:SetSize(75,76)
    f.Dampener:SetPoint("CENTER",f.Bar,"CENTER",1,3)
    local circle=Texture(f.Dampener,"BACKGROUND","Healing-BG");circle:SetAllPoints()
    f.Dampener.Background=circle
    f.Dampener.Label=Label(f.Dampener,"",22,{1,.16,.12,1});f.Dampener.Label:SetPoint("CENTER")
    return f
end
local function Row(parent,side,index)
    local data=fixtures[(side-1)*5+index]
    local row=CreateFrame("Frame",nil,parent);row:SetSize(300,100)
    row.previewID="preview:"..side..":"..index
    local left=side==1
    local outer=left and "LEFT" or "RIGHT"
    local dir=left and 1 or -1
    local circle=CreateFrame("Frame",nil,row);row.Circle=circle
    circle:SetSize(119,119);circle:SetPoint("TOP"..outer,row,"TOP"..outer,10*dir,-10)
    circle:SetFrameLevel(row:GetFrameLevel()+10)
    local icon=Texture(circle,"ARTWORK");icon:SetSize(80,80);icon:SetPoint("CENTER")
    -- Native commentator already masks its live class icon. Match that
    -- circular silhouette in the independent preview stand-in.
    if ns.Client.IsRetail() and circle.CreateMaskTexture and icon.AddMaskTexture then
        local mask=circle:CreateMaskTexture()
        mask:SetAtlas("CircleMaskScalable");mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    ClassTexture(icon,data[2])
    row.classIcon=icon
    circle.TrimOverlay=Texture(circle,"OVERLAY","Portrait-Frame");circle.TrimOverlay:SetAllPoints()
    local bars=CreateFrame("Frame",nil,row);row.Bars=bars
    bars:SetSize(239,80);bars:SetPoint(outer,circle,left and "RIGHT" or "LEFT",-68*dir,0)
    bars:SetFrameLevel(math.max(0,row:GetFrameLevel()-1))
    bars.Overlay=Texture(bars,"OVERLAY","Metal-Bar");bars.Overlay:SetAllPoints()
    local col=RAID_CLASS_COLORS and RAID_CLASS_COLORS[data[2]]
    row.health=Bar(bars,161,23,col and col.r or .6,col and col.g or .6,col and col.b or .6)
    row.health:SetPoint("TOP"..outer,bars,"TOP"..outer,56*dir,-21)
    row.power=Bar(bars,161,13,.20,.43,.85)
    row.power:SetPoint("TOP"..outer,bars,"TOP"..outer,56*dir,-45)
    bars.HealthBar=row.health;bars.PowerBar=row.power
    row.Name=Label(row,data[1],19)
    row.Name:SetPoint("BOTTOM"..outer,bars,"TOP"..outer,40*dir,-10)
    row.Name:SetWidth(176);row.Name:SetJustifyH(outer)
    Style.ConstrainText(row.Name,141,25,11,false)
    -- Use a native readable name font, not the scoreboard display face.
    if row.Name.SetFont then
        local nameFont=ns.Fonts and ns.Fonts.Resolve("builtin:Arial Narrow") or STANDARD_TEXT_FONT
        if nameFont then row.Name:SetFont(nameFont,19,"OUTLINE") end
    end
    row.death=Label(row,"",18,C.muted);row.death:SetPoint("CENTER",row.health)
    row.trinket=Spell(row,42292,42,true)
    row.trinket:SetPoint("CENTER",circle,"BOTTOM"..(left and "RIGHT" or "LEFT"),-30*dir,21)
    row.trinket:SetFrameLevel(circle:GetFrameLevel()+2)
    row.CCRemover=row.trinket
    -- Simulated racial icon is a fixture, never inferred in a live match.
    local racials={59752,20594,7744,20589,58984,20572,26297,50613,20549,58984}
    row.RacialAbilityTracker=Spell(row,racials[(side-1)*5+index],42,true)
    row.RacialAbilityTracker:SetFrameLevel(circle:GetFrameLevel()+2)
    row.DefensiveSpellTray=CreateFrame("Frame",nil,row)
    row.DefensiveSpellTray:SetSize(148,36)
    row.DefensiveSpellTray:SetPoint("TOP"..outer,row,"TOP"..outer,132*dir,-108)
    row.spells={}
    row.previewSpells=row.spells
    for k,id in ipairs(data[3]) do
        local sp=Spell(row.DefensiveSpellTray,id,32)
        sp:SetPoint("TOP"..outer,row.DefensiveSpellTray,"TOP"..outer,(k-1)*37*dir,0)
        row.spells[k]=sp
    end
    return row
end
local function Layout()
    if not root or not root:IsShown() then return end
    V.RestorePreview(saved)
    local visible={{},{}}
    for side=1,2 do
        for i,row in ipairs(teams[side]) do
            row:SetShown(i<=count)
            if i<=count then visible[side][#visible[side]+1]=row end
        end
    end
    if not V.ApplyPreview(root,score,visible,saved) then P.Stop() end
end
function P.RefreshScale() Layout() end
local function Cooldown(sp,t)
    if t>0 then sp.icon:SetDesaturated(true);sp.timer:SetText(tostring(math.ceil(t)))
    else sp.icon:SetDesaturated(false);sp.timer:SetText("") end
end
local function Paint()
    local prep=elapsed<10
    local t=math.max(0,elapsed-10)
    if ns.SpectatorIntro and not optionsOwned then
        local digit=math.max(0,10-math.floor(elapsed))
        if digit~=lastIntroDigit then
            lastIntroDigit=digit
            local rosters={{},{}}
            for side=1,2 do
                for i=1,count do
                    local data=fixtures[(side-1)*5+i]
                    -- Deliberately use the local character as a model stand-in in
                    -- this labeled solo simulation. Never infer live appearances.
                    rosters[side][i]={name=data[1],unit="player",atlas=ClassAtlas(data[2]),class=data[2]}
                end
            end
            local ok=pcall(ns.SpectatorIntro.Preview,{COMMENTATOR_TEAM_NAME_1 or Tr("Team 1"),COMMENTATOR_TEAM_NAME_2 or Tr("Team 2")},rosters,digit)
            if not ok then ns.SpectatorIntro.StopPreview() end
        end
    end
    score.Clock.Label:SetText(string.format("%02d:%02d",math.floor(t/60),math.floor(t%60)))
    score.Dampener.Label:SetText(prep and "" or string.format("%d%%",math.floor(t/3)))
    score.ScoreLeft.Label:SetText(t>=50 and "1" or "0")
    for side=1,2 do
        for i=1,count do
            local row=teams[side][i]
            local dead=not prep and side==2 and t>25+i*4
            local health=prep and 100 or dead and 0 or math.max(6,math.min(100,65+32*math.sin(t*.38+i*1.6+side)))
            local power=prep and 100 or dead and 0 or 50+40*math.sin(t*.22+i)
            row.health:SetValue(health);row.power:SetValue(power)
            row.classIcon:SetDesaturated(dead);row:SetAlpha(dead and .58 or 1)
            row.death:SetText(dead and "0%" or "")
            Cooldown(row.trinket,prep and 0 or math.max(0,18-((t+i*3)%25)))
            Cooldown(row.RacialAbilityTracker,prep and 0 or math.max(0,12-((t+i*4)%23)))
            for k,sp in ipairs(row.spells) do
                Cooldown(sp,prep and 0 or math.max(0,13-((t+i+k*4)%19)))
            end
        end
    end
    if ns.SpectatorIntro then ns.SpectatorIntro.MaskRows(teams,"preview") end
end
local previewEvents={"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_REGEN_DISABLED",
    "PLAYER_LEAVING_WORLD","DUEL_REQUESTED","DUEL_INBOUNDS"}
function P.IsActive() return root~=nil and root:IsShown() end
function P.GetDiagnosticResources()
    local visible=0
    for _,side in ipairs(teams or {}) do for _,row in ipairs(side) do
        if P.IsActive() and row:IsShown() then visible=visible+1 end
    end end
    return {active=P.IsActive(),activeRows=visible,driver=root and root:GetScript("OnUpdate")~=nil or false}
end
function P.Stop()
    optionsOwned=false
    lastIntroDigit=nil
    if ns.SpectatorIntro then ns.SpectatorIntro.StopPreview() end
    if not root then return end
    root:SetScript("OnUpdate",nil);root:Hide();V.RestorePreview(saved)
    for _,event in ipairs(previewEvents) do pcall(root.UnregisterEvent,root,event) end
end
local function Build()
    root=CreateFrame("Frame",nil,UIParent);root:SetAllPoints(UIParent)
    root:SetFrameStrata("HIGH");root:EnableMouse(false);root:Hide()
    score=Score(root);teams={{},{}}
    for side=1,2 do for i=1,5 do teams[side][i]=Row(root,side,i) end end
    local notice=Label(score,Tr("SOLO PREVIEW - SIMULATED"),10,C.muted)
    notice:SetPoint("TOP",score.Bar,"CENTER",0,-64)
    notice:SetAlpha(.82)
    root:HookScript("OnSizeChanged",Layout)
    root:SetScript("OnEvent",function(_,event)
        if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then Layout() else P.Stop() end
    end)
end
function P.Start(size,owner)
    if owner=="options" and not ns.Client.IsRetail() then return false end
    if not V.IsEnabled() or V.IsLive() or ns.RuntimeSafety.Plain(InCombatLockdown())~=false then return false end
    if ns.WarGames and ns.WarGames.InArena() then return false end
    if ns.DuelDetection then
        local d=ns.DuelDetection.GetSnapshot()
        if not d or d.state~="idle" or d.active or d.challenge then return false end
    end
    if type(size)~="number" or size<1 or size>5 or size%1~=0 then return false end
    if not root then Build() end
    optionsOwned=owner=="options"
    lastIntroDigit=nil
    if ns.SpectatorIntro then ns.SpectatorIntro.StopPreview() end
    count,elapsed,accum,paused=size,optionsOwned and 17 or 0,0,false
    for _,event in ipairs(previewEvents) do pcall(root.RegisterEvent,root,event) end
    root:Show();Layout()
    if not root:IsShown() then return false end
    Paint()
    -- Settings rehearsal is a static simulated snapshot with live geometry,
    -- not another running match or permanent timer.
    if optionsOwned then root:SetScript("OnUpdate",nil);return true end
    root:SetScript("OnUpdate",function(_,dt)
        if paused then return end
        elapsed=elapsed+dt;accum=accum+dt
        if accum<.10 then return end
        accum=0;if elapsed>=61 then elapsed=0 end
        Paint()
    end)
    return true
end
function P.TogglePause() if P.IsActive() and not optionsOwned then paused=not paused;return true end return false end
function P.ShowOptions()
    if not ns.Client.IsRetail() then return false end
    if P.IsActive() then return true end -- do not replace a manual rehearsal
    local ok,started=pcall(P.Start,5,"options")
    if not ok or not started then P.Stop();return false end
    return true
end
function P.StopOptions()
    if optionsOwned then P.Stop() end
end
