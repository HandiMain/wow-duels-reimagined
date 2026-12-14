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
print("C27 action wheel: PASS ("..count.." assertions)")
