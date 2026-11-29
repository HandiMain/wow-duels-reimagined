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
    local f=setmetatable({parent=p,scripts={},shown=true},{__index=function(_,k)return methods[k] or noop end})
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
local function row(p,click)local f=CreateFrame("Button",nil,p);f.profileHit=CreateFrame("Button",nil,f);rows[#rows+1]=f;return f end
local function place(f,p,x,y,w,h)f.x=x;f.y=y;f:SetSize(w,h)end
local f=ns.HistoryScroll.Create(nil,38,row,noop,place);f:SetSize(900,380)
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
f.Render();coverage();eq(select(2,metrics()),1520)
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
f:Show();f.Render();coverage()
-- Large histories stay viewport-bounded, not one row per match.
for i=41,8192 do items[i]={id=i}end
f.Render();drag(1e9);coverage();assert(#rows==24);assert(rows[1].item.id>8100)
-- A filter refresh must discard an old expanded interval.
items={{id=1},{id=2}};expanded=0;f.Render();eq(f.Offset(),0);coverage();eq(select(2,metrics()),76)
print("History scroll: PASS (expand/collapse, pixel wheel, gap-free coverage, bottom, drag, reduced motion, hide, 8192 rows and filter reset)")
