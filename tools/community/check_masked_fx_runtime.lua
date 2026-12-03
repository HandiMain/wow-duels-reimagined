-- Isolated mock: verifies control flow and bounds, not native rendering.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local reduced=false
local active,starts={},0
local ns={Settings={Get=function(key)assert(key=="reduceMotion");return reduced end},Motion={}}
function ns.Motion.Stop(key)active[key]=nil end
function ns.Motion.Value(key,from,to,duration,apply)
    assert(from==0 and to==1 and duration==.85)
    active[key]=apply;starts=starts+1
end
local function Step(p)
    local key,fn=next(active);assert(key and fn);fn(key,p)
end
CreateColor=function(...)return {...}end
local function Region()
    local r={shown=true}
    function r:Hide()self.shown=false end
    function r:Show()self.shown=true end
    function r:SetTexture(...)self.texture={...}end
    function r:SetTexCoord(...)self.coords={...}end
    function r:SetAllPoints(art)self.art=art end
    function r:SetColorTexture()end
    function r:SetBlendMode(mode)assert(mode=="ADD")end
    function r:AddMaskTexture(mask)self.mask=mask end
    function r:SetGradient(axis,a,b)assert(axis=="HORIZONTAL");self.gradient={a,b}end
    function r:ClearAllPoints()end
    function r:SetPoint(_,parent,_,x,y)self.parent=parent;self.x=x;self.y=y end
    function r:SetSize(w,h)self.w=w;self.h=h end
    function r:SetAlpha(a)self.alpha=a end
    return r
end
local function Frame()
    local f={visible=true,regions={},hooks={},w=100,h=100}
    function f:CreateMaskTexture()self.mask=Region();return self.mask end
    function f:CreateTexture()local r=Region();self.regions[#self.regions+1]=r;return r end
    function f:HookScript(name,fn)self.hooks[name]=fn end
    function f:IsVisible()return self.visible end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    return f
end
assert(loadfile(base.."UI/MaskedFX.lua"))("DuelsReimagined",ns)
local f=Frame();local art={};local fx=assert(ns.MaskedFX.Rank(f,art,"Atlas.png",false,f))
local l,r=f.regions[1],f.regions[2]
assert(not l.shown and not r.shown and l.mask==f.mask and r.mask==f.mask and f.mask.art==art)
fx.Paint(2);assert(starts==1 and f.mask.coords[1]==.25 and f.mask.coords[2]==.375)
Step(.5);assert(l.shown and r.shown and l.x==35 and l.w==15 and r.w==15 and r.parent==l and l.alpha>.29)
fx.Paint(2);assert(starts==1)
Step(1);assert(not next(active) and not l.shown and not r.shown)
f.hooks.OnEnter();assert(starts==2);f.visible=false;f.hooks.OnHide();assert(not next(active) and not l.shown)
f.visible=true;f.hooks.OnShow();assert(starts==3);reduced=true;Step(.2);assert(not next(active) and not l.shown)
f.hooks.OnEnter();assert(starts==3);reduced=false
local row=Frame();local owner=Frame();local small=assert(ns.MaskedFX.Rank(row,{},"Atlas.png",true,owner))
small.Paint(3);assert(starts==3 and not row.hooks.OnShow);owner.hooks.OnEnter();assert(starts==4)
small.Paint(4);assert(not next(active) and not row.regions[1].shown and row.mask.coords[1]==.5)
owner.hooks.OnEnter();assert(starts==5);row.visible=false;Step(.4);assert(not next(active))
local missing=Frame();missing.CreateMaskTexture=nil;assert(ns.MaskedFX.Rank(missing,{},"Atlas.png",false,missing)==nil)
local bad=Frame();function bad:CreateTexture()local r=Region();r.AddMaskTexture=nil;self.regions[#self.regions+1]=r;return r end
assert(ns.MaskedFX.Rank(bad,{},"Atlas.png",false,bad)==nil)
for _,t in ipairs(bad.regions)do assert(not t.shown)end
print("Masked FX: PASS (atlas crop, shared mask, bounded sweep, same-rank refresh, hover, hide, reduce motion, row recycling, missing APIs)")
