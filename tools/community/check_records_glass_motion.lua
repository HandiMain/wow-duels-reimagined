-- Run via texlua/lua against the exact shared panel function from Style.lua.
-- Mock frame/texture contracts only; no claim of live-client rendering.
local source=arg[1] or "addon/DuelsReimagined/UI/Style.lua"
local f=assert(io.open(source,"rb"));local contents=f:read("*a");f:close()
local begin=assert(contents:find("function Style.GlassDropdownPanel(parent,opts)",1,true))
local ending=contents:find("function Style.GlassDropdownSelection(button)",begin,true) or (#contents+1)
local code=contents:sub(begin,ending-1)
local Style={}
local animations={}
local reduced=false
local starts=0
local motion={}
function motion.Stop(key) animations[key]=nil end
function motion.Value(key,from,to,duration,apply)
    if reduced then apply(key,to);return end
    starts=starts+1
    animations[key]={duration=duration,apply=apply}
end
local function active()
    local n=0
    for _ in pairs(animations) do n=n+1 end
    return n
end
local function advance(phase,duration)
    local keys={}
    for key,tween in pairs(animations) do
        if not duration or duration==tween.duration then keys[#keys+1]=key end
    end
    for _,key in ipairs(keys) do
        local t=animations[key]
        if t then
            t.apply(key,phase)
            if phase==1 then animations[key]=nil end
        end
    end
end
local function region()
    local t={alpha=1,visible=true}
    function t:Hide() self.visible=false end
    function t:Show() self.visible=true end
    function t:SetAlpha(v) self.alpha=v end
    function t:SetPoint(...) self.point={...} end
    function t:ClearAllPoints() self.point=nil end
    function t:SetWidth(w) self.width=w end
    function t:SetSize(w,h) self.width,self.height=w,h end
    return t
end
local function panel(w,h)
    local p=region();p.width,p.height=w,h;p.visible=false;p.textures={};p.hooks={}
    function p:GetWidth() return self.width end
    function p:GetHeight() return self.height end
    function p:IsVisible() return self.visible end
    function p:HookScript(event,fn) self.hooks[event]=fn end
    function p:Show()
        if self.visible then return end
        self.visible=true;self.hooks.OnShow(self)
    end
    function p:Hide()
        if not self.visible then return end
        self.visible=false;self.hooks.OnHide(self)
    end
    return p
end
local function MenuTexture(parent,path,layer,level)
    local t=region();t.layer,t.level=layer,level;parent.textures[#parent.textures+1]=t;return t
end
local function MenuUV(t,x,y,w,h,aw,ah)
    assert(x>=-1e-8 and y==160 and x+w<=64+1e-8 and h==96 and aw==256 and ah==256)
    t.uv={x,y,w,h}
end
function Style.Plate(parent,kind,opts)
    assert(kind=="glassDropdownPanel" and opts.cornerX==78 and opts.cornerY==31)
    return {}
end
local env=setmetatable({Style=Style,MenuTexture=MenuTexture,MenuUV=MenuUV,PLATE_ROOT="Media/Skin/",
    ns={Motion=motion,Settings={Get=function(key) assert(key=="reduceMotion");return reduced end}},
    ReadableNumber=function(v)return type(v)=="number" end},{__index=_G})
if _VERSION=="Lua 5.1" then
    local chunk=assert(loadstring(code));setfenv(chunk,env);chunk()
else
    assert(load(code,"glass panel","t",env))()
end
for _,w in ipairs({294,330,390}) do
    for _,h in ipairs({82,88,176,308}) do
        local p=panel(w,h);local offset=0
        Style.GlassDropdownPanel(p,{place=function(v) offset=v end})
        local reflection,sweep=p.textures[1],p.textures[2]
        assert(reflection.visible and reflection.alpha==.55 and not sweep.visible)
        reduced=false;p:Show()
        assert(active()==2 and p.alpha==.35 and offset==4)
        local started=starts;p:Show();assert(starts==started,"refresh replayed animation")
        advance(.5,.16);assert(math.abs(p.alpha-.675)<1e-8 and offset==2)
        advance(1,.16);assert(p.alpha==1 and offset==0 and active()==1)
        for _,phase in ipairs({.01,.1,.25,.5,.75,.9,.99}) do
            advance(phase,.38)
            if sweep.visible then
                local x=sweep.point[4]
                assert(x>=12-1e-8 and x+sweep.width<=p.width-12+1e-8)
                assert(sweep.height==p.height-20 and sweep.layer=="BACKGROUND")
            end
        end
        advance(1,.38);assert(active()==0 and not sweep.visible and reflection.visible)
        p:Hide();assert(offset==0 and p.alpha==1)
        p:Show();advance(.3);p:Hide();assert(active()==0 and not sweep.visible and p.alpha==1 and offset==0)
        reduced=true;p:Show();assert(active()==0 and p.alpha==1 and offset==0 and not sweep.visible);p:Hide()
        reduced=false;p:Show();advance(.3);reduced=true;advance(.4)
        assert(active()==0 and p.alpha==1 and offset==0 and not sweep.visible);p:Hide()
    end
end
print("PASS: 12 width/height combinations, opening, refresh, clipping, completion, hide, reduced motion and mid-flight reduce motion")
