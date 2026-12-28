-- Exercise the production wheel with detached native frame and route mocks.
local count=0
local function Check(value,why)assert(value,why);count=count+1 end
local frames={}
local function Region(parent)
    local f={parent=parent,scripts={},events={},shown=true,enabled=true,width=440,height=440,alpha=1,children={}}
    function f:Hide()local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self)end end
    function f:Show()self.shown=true end
    function f:IsShown()return self.shown end
    function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
    function f:SetShown(v)if v then self:Show()else self:Hide()end end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    function f:Fire(k,...)if self.scripts[k]then self.scripts[k](self,...)end end
    function f:RegisterEvent(k)self.events[k]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetFrameLevel(v)self.level=v end
    function f:GetFrameLevel()return self.level or 1 end
    function f:GetEffectiveScale()return 2 end
    function f:GetCenter()return self.cx or 500,self.cy or 400 end
    function f:GetLeft()return 0 end
    function f:GetBottom()return 0 end
    function f:SetPoint(point,relative,anchor,x,y)
        if point=="CENTER" and anchor=="BOTTOMLEFT" then self.cx,self.cy=x,y end
    end
    function f:SetSize(w,h)self.width,self.height=w,h end
    function f:SetWidth(v)self.width=v end
    function f:SetHeight(v)self.height=v end
    function f:GetWidth()return self.width end
    function f:GetHeight()return self.height end
    function f:SetEnabled(v)self.enabled=v end
    function f:IsEnabled()return self.enabled end
    function f:SetAlpha(v)self.alpha=v end
    function f:SetTexCoord(...)self.uv={...}end
    function f:SetText(v)self.text=v end
    function f:SetTexture(v)self.texture=v;return true end
    function f:CreateTexture()return Region(self)end
    for _,k in ipairs({"SetFrameStrata","ClearAllPoints","EnableMouse","SetAllPoints","RegisterForClicks","SetJustifyH","Raise"})do f[k]=function()end end
    return f
end
UIParent=Region();UIParent:SetSize(1000,800)
UISpecialFrames={}
CreateFrame=function(kind,name,parent)local f=Region(parent);f.kind=kind;if name then _G[name]=f end;frames[#frames+1]=f;if parent then parent.children[#parent.children+1]=f end;return f end
local allowed,supported,focus,active=true,true,nil,false
local cursorX,cursorY=1000,800
local subscription,opened,registered,stops=nil,{},0,0
local snapshot={state="idle"}
GetCurrentKeyBoardFocus=function()return focus end
GetCursorPosition=function()return cursorX,cursorY end
local ns={RuntimeSafety={Plain=function(v,_,kind)if type(v)==kind then return v end end,ReadFive=function(fn,...)if not fn then return false end;return pcall(fn,...)end},
    Client={IsSupported=function()return supported end},QuickActions={Allowed=function()return allowed end},
    DuelDetection={GetSnapshot=function()return snapshot end,Subscribe=function(fn)subscription=fn;return function()subscription=nil end end},
    Style={color={pale={1,1,1}},Text=function(parent,label)local f=Region(parent);f.text=label;return f end,ConstrainText=function()end,RecordsPageGlyph=function(_,key)return key~=nil,1 end},
    Chrome={Sharp=function()end},Tooltips={Bind=function()end},Controller={IsActive=function()return active end,RegisterWindow=function()registered=registered+1 end},
    CompetitiveUI={OpenMyProfile=function()end},Search={entries={}},Motion={Stop=function(f,v)stops=stops+1;f:SetAlpha(v)end,Fade=function(f,v)f:SetAlpha(v)end}}
for _,key in ipairs({"review:combat-review","matchhistory:history","options:options","tournaments:overview","hall:overview"})do ns.Search.entries["page:"..key]={}end
assert(loadfile("addon/DuelsReimagined/UI/ActionWheel.lua"))("DuelsReimagined",ns)
local W=ns.ActionWheel
local ids={"REVIEW","HISTORY","OPTIONS","TOURNAMENTS","HALL","PROFILE"}
for i=1,6 do
    local a=-(i-1)*math.pi/3
    for _,r in ipairs({.31,.65,.93})do Check(W.Pick(math.cos(a)*r*200,math.sin(a)*r*200,200)==i,"sector")end
end
Check(W.Pick(0,0,200)==0);Check(W.Pick(59,0,200)==0);Check(W.Pick(190,0,200)==nil)
Check(W.Pick(200,200,200)==nil);Check(W.Pick(0,0,0)==nil);Check(W.Pick(0/0,0,200)==nil)
Check(W.Pick(math.huge,0,200)==nil);Check(W.Pick("1",0,200)==nil)
local function Invoke(id)opened[#opened+1]=id end
local function Open(x,y)
    cursorX,cursorY=x or 1000,y or 800
    Check(W.HandleBinding("down",Invoke));return _G.DuelsReimaginedActionWheel
end
local function Clean(f)
    Check(not f:IsShown());Check(not frames[2]:IsShown());Check(not subscription);Check(not f:GetScript("OnUpdate"));Check(not next(f.events));local r=W.GetDiagnosticResources();Check(r.subscriptions==0 and r.updates==0)
end
allowed=false;Check(not W.HandleBinding("down",Invoke) and #frames==0);allowed=true
focus={};Check(not W.HandleBinding("down",Invoke));focus=nil
snapshot={state="countdown",active={}};Check(not W.HandleBinding("down",Invoke));snapshot={state="idle"}
supported=false;Check(not W.HandleBinding("down",Invoke));supported=true
local f=Open();local catcher=frames[2];Check(catcher:IsShown());Check(registered==1 and #UISpecialFrames==1);Check(subscription~=nil and f:GetScript("OnUpdate")~=nil)
local buttons={};for _,child in ipairs(f.children)do if child.kind=="Button" then buttons[#buttons+1]=child end end
Check(#buttons==7);local n=#frames
for i=1,6 do
    if i>1 then Open()end
    buttons[i]:Fire("OnClick","LeftButton");Check(opened[#opened]==ids[i]);Check(#opened==i);Clean(f)
end
Open();buttons[7]:Fire("OnClick","LeftButton");Clean(f);Check(#opened==6)
Open();Check(W.HandleBinding("down",Invoke));Check(f:IsShown());Check(W.HandleBinding("up",Invoke));Clean(f)
Open();f:Fire("OnEvent","PLAYER_REGEN_DISABLED");Clean(f)
Open();subscription({state="requested",challenge={}});Clean(f)
Open();focus={};f:Fire("OnUpdate",.13);Clean(f);focus=nil
Open();allowed=false;buttons[1]:Fire("OnClick","LeftButton");Clean(f);Check(#opened==6);allowed=true
Open();ns.Search.entries["page:review:combat-review"]=nil;f:Fire("OnUpdate",.13);Check(not buttons[1]:IsEnabled());buttons[1]:Fire("OnClick","LeftButton");Clean(f);Check(#opened==6)
ns.Search.entries["page:review:combat-review"]={}
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;f:Fire("OnMouseDown","LeftButton");f:Fire("OnMouseUp","LeftButton");Check(opened[#opened]=="REVIEW" and #opened==7);Clean(f)
Open();cursorX,cursorY=1000,800;f:Fire("OnMouseUp","LeftButton");Clean(f)
Open();f:Fire("OnMouseUp","RightButton");Clean(f)
Open();f:Hide();Clean(f)
Open();catcher:Fire("OnMouseUp","LeftButton");Clean(f);Check(#opened==7)
-- Hold/release must use the final cursor position, not the last painted hover.
for i=1,6 do
    Open(1200,900);local cx,cy=f:GetCenter();Check(cx==600 and cy==450)
    local a=-(i-1)*math.pi/3
    cursorX,cursorY=2*cx+math.cos(a)*f:GetWidth()*.65,2*cy+math.sin(a)*f:GetWidth()*.65
    local before=#opened;Check(W.HandleBinding("up",Invoke));Check(#opened==before+1 and opened[#opened]==ids[i]);Clean(f)
end
Check(buttons[6].icon.texture:find("DuelistWheelProfile.png",1,true)~=nil)
-- All four corners stay on screen. Stationary release is always a cancel.
for _,pt in ipairs({{2,2},{1998,2},{2,1598},{1998,1598}})do
    Open(pt[1],pt[2]);local cx,cy=f:GetCenter();local half=f:GetWidth()/2+4
    Check(cx>=half and cy>=half and cx<=1000-half and cy<=800-half)
    local before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before)
end
Open(2,2);local cx,cy=f:GetCenter();cursorX,cursorY=2*cx+f:GetWidth()*.65,2*cy
local before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before+1 and opened[#opened]=="REVIEW")
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;f:Fire("OnUpdate",.13)
Check(buttons[7].label.text=="Combat Review" and buttons[7].keyLabel.text=="Release")
cursorX,cursorY=1000,800;f:Fire("OnUpdate",.01);Check(buttons[7].label.text=="Cancel")
before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before)
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;f:Hide();Check(not W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before)
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;allowed=false;Check(not W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before);allowed=true
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;focus={};Check(not W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before);focus=nil
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;ns.Search.entries["page:review:combat-review"]=nil
Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before);ns.Search.entries["page:review:combat-review"]={}
Open();cursorX,cursorY=1000+f:GetWidth()*.65,800;active=true;Check(not W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before);active=false
Open();f:Fire("OnEvent","UPDATE_BINDINGS");Clean(f);Check(not W.HandleBinding("up",Invoke))
Check(#frames==n and registered==1,"one reusable frame set")
-- Stabilize only a previously highlighted wedge. Exact Studio geometry,
-- cancel radius, outside radius and decisive new directions stay unchanged.
local function AtAngle(deg,r)
    local a=deg*math.pi/180
    local cx,cy=f:GetCenter()
    cursorX,cursorY=2*cx+math.cos(a)*f:GetWidth()*r,2*cy-math.sin(a)*f:GetWidth()*r
end
for i=1,6 do
    local a=(i-1)*60
    local j=i%6+1
    local k=(i+4)%6+1
    for _,side in ipairs({-1,1})do
        local nextIndex=side==1 and j or k
        local theta=(a+side*31)*math.pi/180
        local x,y=math.cos(theta)*130,-math.sin(theta)*130
        Check(W.Pick(x,y,200)==nextIndex,"raw sector unchanged")
        Check(W.Pick(x,y,200,i)==i,"boundary overlap")
        theta=(a+side*35)*math.pi/180
        Check(W.Pick(math.cos(theta)*130,-math.sin(theta)*130,200,i)==nextIndex,"decisive crossing")
    end
    Check(W.Pick(0,0,200,i)==0 and W.Pick(200,0,200,i)==nil,"cancellation wins")
end
Open();AtAngle(29,.65);f:Fire("OnUpdate",.01);Check(W.GetDiagnosticResources().selected==1)
AtAngle(31,.65);f:Fire("OnUpdate",.01);Check(W.GetDiagnosticResources().selected==1)
before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before+1 and opened[#opened]==ids[1],"release agrees with stabilized highlight")
Open();AtAngle(29,.65);f:Fire("OnUpdate",.01);AtAngle(35,.65)
before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before+1 and opened[#opened]==ids[2],"fresh release crosses overlap")
Open();AtAngle(29,.65);f:Fire("OnUpdate",.01);AtAngle(31,.1);f:Fire("OnUpdate",.01)
Check(W.GetDiagnosticResources().selected==0)
AtAngle(31,.65);before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before+1 and opened[#opened]==ids[2],"cancel clears overlap")
-- All wedges remain reachable after clamping in all four corners.
for _,pt in ipairs({{2,2},{1998,2},{2,1598},{1998,1598}})do
    for i=1,6 do
        Open(pt[1],pt[2]);AtAngle((i-1)*60,.65)
        before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before+1 and opened[#opened]==ids[i],"corner wedge reachable")
    end
end
-- ConsolePort reports provider ownership separately from the native host.
local gamepad=true
ns.Controller.Provider=function()return "CONSOLEPORT"end
IsUsingGamepad=function()return gamepad end
Open();AtAngle(0,.65);f:Fire("OnUpdate",.01);Check(W.GetDiagnosticResources().selected==0)
before=#opened;Check(not W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before,"no stale mouse dispatch in gamepad mode")
Open();buttons[2]:Fire("OnClick","LeftButton");Clean(f);Check(#opened==before+1 and opened[#opened]==ids[2],"controller button dispatch preserved")
gamepad=false;Open();AtAngle(0,.65);before=#opened;Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before+1 and opened[#opened]==ids[1],"mouse works with ConsolePort loaded")
ns.Controller.Provider=nil;IsUsingGamepad=nil
print("C27 action wheel: PASS ("..count.." assertions)")

-- C27 Studio: use the real layout validator, storage functions and shared
-- face. Native frame APIs and the rest of the addon remain detached mocks.
local prior=count
local retail=false
ns.Client.IsRetail=function()return retail end
ns.Client.IsForever=function()return not retail end
ns.Settings={Get=function()return 1 end}
local source=assert(io.open("addon/DuelsReimagined/Core/Settings.lua","r"))
local code=source:read("*a");source:close()
local a=assert(code:find("local function WheelLayoutKey()",1,true))
local b=assert(code:find("function Settings.GetWarGamesArenaFavorites()",a,true))
local compile=loadstring or load
local install=assert(compile("local ns,Settings,ReadDB,WriteDB,characterPreferencesLoaded=...;\n"..code:sub(a,b-1)))
local function ReadDB()return type(DuelsReimaginedCharacterPreferences)=="table" and DuelsReimaginedCharacterPreferences.preferenceV1.values or nil end
local function WriteDB()return ReadDB() end
install(ns,ns.Settings,ReadDB,WriteDB,true)
local prefs=ns.Settings
local originalDB,originalCharacter=DuelsReimaginedDB,DuelsReimaginedCharacterPreferences
DuelsReimaginedDB={untouched=17};DuelsReimaginedCharacterPreferences={untouched=18,preferenceV1={version=1,values={}}}
local function same(a,b)for i=1,6 do if a[i]~=b[i]then return false end end;return true end
local default=W.DefaultLayout()
Check(same(default,ids));Check(W.IsDefaultLayout(default));Check(same(prefs.GetActionWheelLayout(),default))
local all={"HALL","LEADERBOARD","HISTORY","REVIEW","ACHIEVEMENTS","LASTREVIEW","PROFILE","CHALLENGES","TITLES","COLLECTIONS","TOURNAMENTS","BROWSETOURNAMENTS","MYTOURNAMENT","BRACKETS","HOSTTOURNAMENT","MANAGETOURNAMENT","TOURNAMENTLOBBY","CHAMPIONS","WARGAMES","WARGAMESHOST","COUNTDOWNSTUDIO","SHOWDOWNSTUDIO","RESULTSTUDIO","RANKEDSTUDIO","NOTIFICATIONSTUDIO","BOUNDARYSTUDIO","FLOWSTUDIO","COLORSTUDIO","WHEELSTUDIO","OPTIONS","HUD","EDIT","HANDBOOK","COMMUNITY","PATCHNOTES","STATUS","DIAGNOSTICS","DISCORD"}
Check(#all==38)
for _,client in ipairs({false,true})do
    for i=1,6 do
        for _,id in ipairs(all)do
            local out=W.AssignLayout(default,i,id,client)
            if not client and (id=="WARGAMES" or id=="WARGAMESHOST") then Check(out==nil)
            else
                Check(out and out[i]==id and W.ValidateLayout(out,client)~=nil)
                for j,old in ipairs(default)do if j~=i and old==id then Check(out[j]==default[i])end end
                Check(same(default,ids))
            end
        end
    end
end
Check(not W.ValidateLayout({"REVIEW","REVIEW","OPTIONS","TOURNAMENTS","HALL","PROFILE"},false))
Check(not W.ValidateLayout({"REVIEW","HISTORY","OPTIONS","TOURNAMENTS","HALL"},false))
local malformed=W.DefaultLayout();malformed[7]="HANDBOOK";Check(not W.ValidateLayout(malformed,true))
malformed=W.DefaultLayout();malformed[3]="WHEEL";Check(not W.ValidateLayout(malformed,true))
Check(not W.AssignLayout(default,0,"HALL",true));Check(not W.AssignLayout(default,1.5,"HALL",true))
Check(not W.AssignLayout(default,1,"TOGGLE",true));Check(not W.AssignLayout(default,1,"WARGAMES",false))
local replacement=W.AssignLayout(default,1,"ACHIEVEMENTS",false)
Check(prefs.SetActionWheelLayout(replacement));Check(same(prefs.GetActionWheelLayout(),replacement))
replacement[1]="PROFILE";Check(prefs.GetActionWheelLayout()[1]=="ACHIEVEMENTS")
local copy=prefs.GetActionWheelLayout();copy[1]="HALL";Check(prefs.GetActionWheelLayout()[1]=="ACHIEVEMENTS")
retail=true;Check(same(prefs.GetActionWheelLayout(),default))
Check(prefs.SetActionWheelLayout(W.AssignLayout(default,2,"WARGAMES",true)))
retail=false;Check(prefs.GetActionWheelLayout()[1]=="ACHIEVEMENTS")
Check(prefs.SetActionWheelLayout(default));Check(DuelsReimaginedCharacterPreferences.preferenceV1.values.actionWheelForever==nil)
retail=true;Check(prefs.GetActionWheelLayout()[2]=="WARGAMES")
Check(DuelsReimaginedDB.untouched==17 and DuelsReimaginedCharacterPreferences.untouched==18)
retail=false;DuelsReimaginedCharacterPreferences.preferenceV1.values.actionWheelForever=malformed
Check(same(prefs.GetActionWheelLayout(),default) and DuelsReimaginedCharacterPreferences.preferenceV1.values.actionWheelForever==malformed)
Check(not prefs.SetActionWheelLayout(malformed));Check(prefs.SetActionWheelLayout(default))
local preserved=DuelsReimaginedCharacterPreferences;DuelsReimaginedCharacterPreferences="corrupt";Check(not prefs.SetActionWheelLayout(default) and DuelsReimaginedCharacterPreferences=="corrupt");DuelsReimaginedCharacterPreferences=preserved
install(ns,prefs,ReadDB,WriteDB,false);Check(not prefs.SetActionWheelLayout(default));install(ns,prefs,ReadDB,WriteDB,true)
-- The live wheel snapshots saved assignments at open and keeps the same
-- hold/release path. No action may be executed by the embedded preview.
ns.Search.entries["page:achievements:achievements"]={}
Check(prefs.SetActionWheelLayout(W.AssignLayout(default,1,"ACHIEVEMENTS",false)))
Open();Check(buttons[1].label.text=="Achievements");local liveBefore=#opened
cursorX,cursorY=1000+f:GetWidth()*.65,800
Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==liveBefore+1 and opened[#opened]=="ACHIEVEMENTS")
Check(prefs.SetActionWheelLayout(default))
ns.Style.CommandCardSkin=function()end
ns.Style.ApplyStudioGlyph=function(texture,slot)texture.studioGlyph=slot end
local routes={BROWSETOURNAMENTS="page:tournaments:browse",MYTOURNAMENT="page:tournaments:my-tournament",BRACKETS="page:tournaments:brackets",HOSTTOURNAMENT="page:tournaments:host",MANAGETOURNAMENT="page:tournaments:manage",TOURNAMENTLOBBY="page:tournaments:lobby",WARGAMESHOST="page:wargames:host",COUNTDOWNSTUDIO="studio:effect:countdown",SHOWDOWNSTUDIO="studio:effect:showdown",RESULTSTUDIO="studio:effect:result",RANKEDSTUDIO="studio:effect:ranked",NOTIFICATIONSTUDIO="studio:effect:notification",BOUNDARYSTUDIO="studio:effect:boundary",FLOWSTUDIO="studio:effect:flow",COLORSTUDIO="studio:effect-colors",WHEELSTUDIO="studio:action-wheel",EDIT="footer:edit-mode",COMMUNITY="page:community:community",STATUS="page:addonstatus:status",DISCORD="footer:discord"}
retail=true
for id,route in pairs(routes)do
    ns.Search.entries[route]={available=function()return true end}
    local kind,value=W.GetDispatch(id);Check(kind=="route" and value==route)
    ns.Search.entries[route].available=function()return false end;Check(not W.GetDispatch(id))
    ns.Search.entries[route].available=nil
end
retail=false;Check(not W.GetDispatch("WARGAMESHOST"))
Check(not W.GetDispatch("WHEEL") and not W.GetDispatch("/reload") and not W.GetDispatch("TOGGLE"))
ns.PatchNotesData={{key="current"}};ns.Search.entries["page:patchnotes:current"]={}
local kind,value=W.GetDispatch("PATCHNOTES");Check(kind=="route" and value=="page:patchnotes:current")
ns.PatchNotesData={{key="new"}};Check(not W.GetDispatch("PATCHNOTES"));ns.Search.entries["page:patchnotes:new"]={}
kind,value=W.GetDispatch("PATCHNOTES");Check(kind=="route" and value=="page:patchnotes:new")
ns.CompetitiveUI.OpenMyChallenges=function()end;ns.ChallengesUI={}
ns.CompetitiveUI.OpenMyTitles=function()end;ns.CompetitiveUI.OpenMyCollections=function()end
ns.DiagnosticsUI={Open=function()end}
kind,value=W.GetDispatch("CHALLENGES");Check(kind=="quick" and value=="challenges")
for id,command in pairs({TITLES="titles",COLLECTIONS="collections",DIAGNOSTICS="diagnostics"})do
    kind,value=W.GetDispatch(id);Check(kind=="command" and value==command)
end
local reviewCalls=0;local reviewID=4
ns.QuickActions.GetLatestReview=function()reviewCalls=reviewCalls+1;if reviewID then return {key="recording",id=reviewID,group="latest-review"}end end
Check(W.GetDispatch("LASTREVIEW")=="review")
Check(prefs.SetActionWheelLayout(W.AssignLayout(default,1,"LASTREVIEW",false)))
Open();local calls=reviewCalls;f:Fire("OnUpdate",.13);Check(reviewCalls==calls,"no repeated full record validation")
reviewID=nil;local before=#opened;cursorX,cursorY=1000+f:GetWidth()*.65,800
Check(W.HandleBinding("up",Invoke));Clean(f);Check(#opened==before and not W.GetDispatch("LASTREVIEW"))
Check(prefs.SetActionWheelLayout(default))
ns.Style.Action=function(parent,label)
    local button=CreateFrame("Button",nil,parent);button.label=ns.Style.Text(button,label)
    button.plate={SetStyle=function(_,style)button.style=style end}
    return button
end
ns.Style.StudioAction=ns.Style.Action
local function Editor(retailMode)
    retail=retailMode
    local viewport=CreateFrame("Frame",nil,UIParent);viewport:SetSize(430,420)
    local host=CreateFrame("Frame",nil,UIParent)
    local editable=true;local changed=0
    local E=W.CreateStudio(viewport,host,function()return editable end,function()changed=changed+1 end)
    E.Show(310,450)
    local surface=viewport.children[1];local gallery=host.children[1]
    local actions,headers,reset={},{},nil
    for _,button in ipairs(gallery.children)do
        if button.wheelAction then actions[button.wheelAction.id]=button
        elseif button.kind=="Button" and button.label then
            if button.label.text=="Restore Defaults" then reset=button
            else headers[#headers+1]=button end
        end
    end
    Check(surface:IsShown() and gallery:IsShown());Check(reset and not reset:IsEnabled())
    Check((actions.WARGAMES~=nil)==retailMode and (actions.WARGAMESHOST~=nil)==retailMode)
    local totalActions=0;for _ in pairs(actions)do totalActions=totalActions+1 end
    Check(totalActions==(retailMode and 38 or 36));Check(#headers==(retailMode and 7 or 6))
    for _,button in pairs(actions)do Check(not button:IsShown())end
    local original=prefs.GetActionWheelLayout();local before=#opened
    surface.wheelButtons[1]:Fire("OnClick","LeftButton")
    Check(surface.wheelSelection:IsShown() and actions[original[1]].style=="studioSelected")
    Check(actions.REVIEW:IsShown() and not actions.HANDBOOK:IsShown())
    local initialHeight=host:GetHeight()
    headers[1]:Fire("OnClick","LeftButton");Check(not actions.REVIEW:IsShown())
    headers[1]:Fire("OnClick","LeftButton");Check(actions.REVIEW:IsShown())
    for _,header in ipairs(headers)do
        Check(header:IsShown())
        if header.label.text:sub(1,1)=="+" then header:Fire("OnClick","LeftButton")end
    end
    Check(host:GetHeight()>initialHeight)
    for _,button in pairs(actions)do Check(button:IsShown() and button:IsEnabled())end
    Check(actions.LASTREVIEW.alpha==.58 and actions.LASTREVIEW:IsEnabled())
    Check(actions.COUNTDOWNSTUDIO.icon.studioGlyph==8 and actions.RESULTSTUDIO.icon.studioGlyph==3)
    actions.HANDBOOK:Fire("OnClick","LeftButton")
    Check(prefs.GetActionWheelLayout()[1]=="HANDBOOK" and surface.wheelButtons[1].label.text=="Handbook")
    actions.HALL:Fire("OnClick","LeftButton")
    local nextLayout=prefs.GetActionWheelLayout();Check(nextLayout[1]=="HALL" and nextLayout[5]=="HANDBOOK")
    Check(surface.wheelButtons[5].label.text=="Handbook" and actions.HALL.style=="studioSelected")
    if retailMode then actions.WARGAMES:Fire("OnClick","LeftButton");Check(prefs.GetActionWheelLayout()[1]=="WARGAMES")end
    editable=false;E.Show(310,450);Check(not actions.HALL:IsEnabled() and not reset:IsEnabled())
    local current=prefs.GetActionWheelLayout();actions.HALL:Fire("OnClick","LeftButton");reset:Fire("OnClick","LeftButton");Check(same(prefs.GetActionWheelLayout(),current))
    editable=true;E.Show(190,240);Check(host:GetHeight()>240 and reset:IsEnabled())
    reset:Fire("OnClick","LeftButton");Check(same(prefs.GetActionWheelLayout(),default))
    surface.wheelCancel:Fire("OnClick","LeftButton");Check(not surface.wheelSelection:IsShown() and not actions.HALL:IsShown())
    local total=#frames;E.Hide();Check(not surface:IsShown() and not gallery:IsShown())
    E.Show(310,450);Check(#frames==total and not actions.HALL:IsShown())
    Check(#opened==before and not subscription and not f:GetScript("OnUpdate") and changed>=5)
    E.Hide()
end
retail=false;Editor(false)
retail=true;Check(prefs.SetActionWheelLayout(default));Editor(true)
DuelsReimaginedDB,DuelsReimaginedCharacterPreferences=originalDB,originalCharacter
print("C27 Studio customization: PASS ("..(count-prior).." assertions)")
