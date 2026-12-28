-- Mock frame geometry only. Actual history scroll controller and shared Motion.
local root=(arg and arg[1]) or "addon/DuelsReimagined/UI/"
local ns={};local frames={};local noop=function()end
local methods={}
function methods:SetSize(w,h)self.w=w;self.h=h end
function methods:GetWidth()return self.w or 0 end
function methods:GetHeight()return self.h or 0 end
function methods:SetScript(k,v)self.scripts[k]=v end
function methods:HookScript(k,v)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;v(...)end end
function methods:SetShown(v)if v then self:Show()else self:Hide()end end
function methods:Show()self.shown=true end
function methods:Hide()local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self)end end
function methods:IsShown()return self.shown end
function methods:SetText(v)self.text=v end
CreateFrame=function(_,_,p)
    local f=setmetatable({parent=p,scripts={},shown=true},{__index=function(_,k)return methods[k] or (type(k)=="string" and k:match("^[A-Z]") and noop or nil) end})
    frames[#frames+1]=f;return f
end
local reduce=false
ns.Settings={Get=function(k)return k=="reduceMotion" and reduce end}
ns.Style={color={muted={1,1,1,1}},Text=function(p,v)local f=CreateFrame("Frame",nil,p);f:SetText(v);return f end}
local metrics,drag
ns.Widgets={ScrollBar=function(p,m,d)metrics,drag=m,d;return {Refresh=noop} end}
assert(loadfile(root.."Motion.lua"))("DuelsReimagined",ns)
local driver=frames[1]
local function tick(dt)if driver.scripts.OnUpdate then driver.scripts.OnUpdate(driver,dt)end end
assert(loadfile(root.."HistoryScroll.lua"))("DuelsReimagined",ns)
local rows={};local paints=0
local resets=0
local clicked
local function row(p,click)
    local f=CreateFrame("Button",nil,p);f.profileHit=CreateFrame("Button",nil,f)
    f:SetScript("OnClick",function(self)if self.item then clicked=self.item.id end end)
    function f.ResetForReuse()assert(f.item==nil);f.marked=nil;f.profileHit:Hide();resets=resets+1 end
    rows[#rows+1]=f;return f
end
local function place(f,p,x,y,w,h)f.x=x;f.y=y;f:SetSize(w,h)end
local f=ns.HistoryScroll.Create(nil,38,row,noop,place);f:SetSize(900,380)
assert(#rows==0,"cold pool must allocate no rows")
local detail=CreateFrame("Frame",nil,f.DetailParent)
local items={};for i=1,40 do items[i]={id=i}end
local expanded=0;local detailPaints=0
f.Configure(function()return items,expanded end,function(r,item)r.item=item;paints=paints+1 end,{frame=detail,Height=function()return 224 end,Paint=function(item)detail.item=item;detailPaints=detailPaints+1 end})
local function eq(a,b)assert(math.abs(a-b)<.001,tostring(a).." != "..tostring(b))end
local function coverage()
    local view,total,offset=metrics();local spans={}
    for _,r in ipairs(rows) do if r:IsShown() then spans[#spans+1]={r.y,r.y+r.h}end end
    local c=f.DetailParent;if c:IsShown()then spans[#spans+1]={c.y,c.y+c.h}end
    table.sort(spans,function(a,b)return a[1]<b[1]end)
    local endY=0
    for _,s in ipairs(spans) do if s[2]>0 then assert(s[1]<=endY+.001,"blank viewport gap");endY=math.max(endY,s[2])end end
    eq(math.min(view,endY),math.min(view,total-offset))
end
f.Render();coverage();eq(select(2,metrics()),1520);assert(#rows==11 and f.GetPoolState()==11)
rows[1].marked=true;rows[1].scripts.OnClick(rows[1]);assert(clicked==1)
drag(38);assert(rows[1].item.id==2 and rows[1].marked==nil and resets>0)
rows[1].scripts.OnClick(rows[1]);assert(clicked==2);drag(0)
expanded=4;f.Render(true,4);tick(.08);coverage();assert(f.DetailParent:IsShown());assert(f.DetailParent.h>0 and f.DetailParent.h<224)
tick(.2);coverage();eq(select(2,metrics()),1744);assert(detail.item.id==4)
local initial=detailPaints;f.Wheel(-1);tick(.04);assert(f.Offset()>0 and f.Offset()<64);coverage();tick(.2);coverage();eq(f.Offset(),64)
f.Wheel(-1);f.Wheel(-1);tick(.2);eq(f.Offset(),192);coverage()
assert(detailPaints==initial,"recap must not repaint during scroll")
drag(1000);coverage();assert(not f.DetailParent:IsShown());assert(rows[1].item.id>4)
drag(1364);coverage();eq(f.Offset(),1364)
drag(0);coverage();expanded=0;f.Render(true);tick(.08);coverage();tick(.2);coverage();eq(select(2,metrics()),1520);assert(not f.DetailParent:IsShown())
-- Opening last match, reveal and clamp at true bottom.
expanded=40;f.Render(true,40);tick(.2);coverage();eq(f.Offset(),1364);assert(detail.item.id==40 and f.DetailParent:IsShown())
-- Wheel/drag interrupt animation; reduced motion snaps.
f.Wheel(1);tick(.03);drag(22);tick(.3);eq(f.Offset(),22);coverage()
reduce=true;f.Wheel(-1);eq(f.Offset(),86);coverage();expanded=0;f.Render(true);eq(select(2,metrics()),1520);coverage()
reduce=false;f.Wheel(-1);f:Hide();assert(not ns.Motion.GetRuntimeState().driver)
for _,r in ipairs(rows)do assert(not r.item and not r:IsShown())end
local oldClick=clicked;rows[1].scripts.OnClick(rows[1]);assert(clicked==oldClick)
f:Show();f.Render();coverage();assert(#rows==11)
-- Large histories stay viewport-bounded, not one row per match.
for i=41,8192 do items[i]={id=i}end
f.Render();drag(1e9);coverage();assert(#rows==11);assert(rows[1].item.id>8100)
-- Resizing may grow the pool once, never with dataset size or repeated scrolls.
f:SetSize(900,570);f.Render();assert(#rows==16);coverage()
for i=1,30 do drag(i*55);coverage() end
assert(#rows==16)
f:SetSize(900,380);f.Render();assert(#rows==16);coverage()
-- A filter refresh must discard an old expanded interval.
items={{id=1},{id=2}};expanded=0;f.Render();eq(f.Offset(),0);coverage();eq(select(2,metrics()),76)
for i=3,#rows do assert(rows[i].item==nil and not rows[i]:IsShown())end
items={};f.Render();assert(select(2,f.GetPoolState())==0 and #rows==16)
for _,r in ipairs(rows)do assert(r.item==nil)end
-- Verify the actual history scroll empty-state setter with the real locale.
do
    local previousSettings,previousLocale=ns.Settings,GetLocale
    ns.Settings={Get=function(k)if k=="addonLanguage" then return "ltLT" end return previousSettings.Get(k)end}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",ns)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",ns)
    assert(ns.Localization.Initialize())
    f.SetEmptyText("Local history unavailable")
    local found=false
    for _,region in ipairs(frames)do if region.text=="Vietinė istorija nepasiekiama" then found=true end end
    assert(found,"history empty-state bypassed localization")
    ns.Settings=previousSettings;GetLocale=previousLocale
end
print("H28 history pool: PASS (cold empty, viewport bound, resize plateau, released identities, stale click and hover cleanup)")
print("History scroll: PASS (expand/collapse, pixel wheel, gap-free coverage, bottom, drag, reduced motion, hide, 8192 rows and filter reset)")


-- The shared scrollbar owns optional non-interactive edge gradients.
-- Test real Widgets.ScrollBar with native-region mocks, not live rendering.
local widgetsNS={Settings=ns.Settings,Style={color={gold={1,.8,.2,1},goldDim={.5,.4,.2,1},body={.06,.07,.07,1}}},Tooltips={Bind=noop}}
local made={}
local function Fake(parent)
    local r={parent=parent,shown=true,alpha=1,level=0,h=200,scripts={},textures={},points={}}
    function r:SetFrameLevel(v)self.level=v end
    function r:GetFrameLevel()return self.level end
    function r:SetHeight(v)self.h=v end
    function r:GetHeight()return self.h end
    function r:SetAlpha(v)self.alpha=v end
    function r:SetPoint(...)self.points[#self.points+1]={...} end
    function r:ClearAllPoints()self.points={}end
    function r:EnableMouse(v)self.mouse=v end
    function r:IsVisible()local p=rawget(self,"parent");return self.shown and (not p or p:IsVisible())end
    function r:IsShown()return self.shown end
    function r:IsMouseOver()return false end
    function r:Show()self.shown=true end
    function r:Hide()local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self)end end
    function r:SetScript(k,v)self.scripts[k]=v end
    function r:HookScript(k,v)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;v(...)end end
    function r:SetColorTexture(...)self.color={...}end
    function r:SetGradient(direction,a,b)self.gradient={direction,a,b}end
    function r:CreateTexture()local t=Fake(self);self.textures[#self.textures+1]=t;return t end
    return setmetatable(r,{__index=function()return noop end})
end
CreateFrame=function(_,_,parent)local r=Fake(parent);made[#made+1]=r;return r end
CreateColor=function(...)return {...}end
widgetsNS.Style.Fill=function(parent)return parent:CreateTexture()end
assert(loadfile(root.."Widgets.lua"))("DuelsReimagined",widgetsNS)
local viewport=Fake()
local view,content,offset=200,500,0
reduce=false
local bar=widgetsNS.Widgets.ScrollBar(viewport,function()return view,content,offset end,noop,{})
local overlay=made[#made]
local top,bottom=overlay.textures[1],overlay.textures[2]
assert(overlay.parent==viewport and overlay.mouse==false and #overlay.textures==2)
assert(top.color[4]==1 and bottom.color[4]==1,"gradient requires a drawable texture")
assert(top.gradient[2][4]==0 and top.gradient[3][4]==.78)
assert(bottom.gradient[2][4]==.78 and bottom.gradient[3][4]==0)
bar:Refresh();eq(top.alpha,0);eq(bottom.alpha,1)
offset=9;bar:Refresh();eq(top.alpha,.5);eq(bottom.alpha,1)
offset=300;bar:Refresh();eq(top.alpha,1);eq(bottom.alpha,0)
content=200;offset=0;bar:Refresh();assert(not overlay.shown)
content=500;offset=100;bar:Refresh();assert(overlay.shown)
reduce=true;bar:Refresh();assert(not overlay.shown)
reduce=false;bar:Refresh();viewport:Hide();assert(not overlay.shown)
viewport:Show();bar:Refresh();assert(overlay.shown and not overlay.scripts.OnUpdate)
local host=Fake();local inner=Fake(host)
view,content,offset=4,10,1
bar=widgetsNS.Widgets.ScrollBar(host,function()return view,content,offset end,noop,{viewport=inner,rowPixels=37,rowGap=5})
overlay=made[#made];top,bottom=overlay.textures[1],overlay.textures[2]
bar:Refresh();assert(overlay.parent==inner);eq(top.alpha,1);eq(bottom.alpha,1)
eq(bottom.points[1][5],57)
offset=6;bar:Refresh();eq(bottom.alpha,0)
local before=#made
widgetsNS.Widgets.ScrollBar(host,function()return 1,1,0 end,noop)
assert(#made==before+1,"non-opted scrollbar has no fade overlay")
CreateColor=nil;before=#made
widgetsNS.Widgets.ScrollBar(host,function()return 1,1,0 end,noop,{})
assert(#made==before+1,"unsupported gradient API preserves ordinary scrollbar")
print("Scroll edge fading: PASS (pixel/row units, endpoints, empty, reduce motion, hide, external viewport, opt-in and fallback)")
