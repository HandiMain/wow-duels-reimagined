-- Actual Studio renderer and shared Motion driver, exercised with mocked
-- frames. This does not verify how WoW renders the gradient.
local function read(path)
    local f=assert(io.open(path,"rb"));local s=f:read("*a");f:close();return s
end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a).." ~= "..tostring(b))end
local function frame(width,height)
    local f={width=width or 214,height=height or 38,alpha=0,visible=true,hooks={},scripts={},textures={}}
    function f:GetWidth()return self.width end
    function f:GetHeight()return self.height end
    function f:GetAlpha()return self.alpha end
    function f:SetAlpha(a)assert(a>=0 and a<=1);self.alpha=a end
    function f:IsVisible()return self.visible end
    function f:EnableMouse()end
    function f:SetAllPoints(parent)self.anchor=parent end
    function f:SetColorTexture()end
    function f:SetTexture(path)self.path=path end
    function f:SetTexCoord(a,b,c,d)self.uv={a,b,c,d} end
    function f:SetDesaturated(v)self.desaturated=v end
    function f:SetBlendMode(v)self.blend=v end
    function f:SetVertexColor(r,g,b,a)self.rgb={r,g,b,a} end
    function f:SetGradient(direction,a,b)self.direction=direction;self.colors={a,b} end
    function f:SetSize(w,h)self.width,self.height=w,h end
    function f:HookScript(k,fn)
        self.hooks[k]=self.hooks[k] or {}
        self.hooks[k][#self.hooks[k]+1]=fn
    end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:GetScript(k)return self.scripts[k] end
    function f:ClearAllPoints()end
    function f:SetPoint(_,_,_,x,y)self.x,self.y=x,-y end
    function f:Fire(k)for _,fn in ipairs(self.hooks[k] or {}) do fn(self) end end
    function f:CreateTexture()
        local t=frame()
        self.textures[#self.textures+1]=t
        return t
    end
    return f
end
local driver=frame()
local reduced=false
local ns={Settings={Get=function(k)return k=="reduceMotion" and reduced end}}
_G.CreateFrame=function()return driver end
assert(loadfile("addon/DuelsReimagined/UI/Motion.lua"))("DuelsReimagined",ns)
_G.CreateFrame=function()return frame()end
_G.CreateColor=function(r,g,b,a)return {r,g,b,a}end
local compile=loadstring or load
local style=read("addon/DuelsReimagined/UI/Style.lua")
local a=assert(style:find("local recordsRimStrips={",1,true))
local b=assert(style:find("function Style.RecordsMenuButton(",a,true))
local prefix=[[
local ReadableNumber=function(v)return type(v)=="number" end
local RECORDS_SELECTED="RecordsSelected.png"
local function MenuTexture(parent,path)
    local t=parent:CreateTexture();t:SetTexture(path);return t
end
local function MenuUV(t,x,y,w,h,aw,ah)
    t:SetTexCoord(x/aw,(x+w)/aw,y/ah,(y+h)/ah)
end
]]
local makeRing=assert(compile(prefix..style:sub(a,b-1).."\nreturn StudioRainbow"))()
local surface=frame()
local ring=makeRing(surface)
local face=assert(surface.textures[1])
local function rgbEqual(a,b)
    for i=1,3 do near(a[i],b[i]) end
end
local function checkFace()
    assert(#surface.textures==1)
    assert(face.anchor==surface)
    assert(face.path=="RecordsSelected.png" and face.desaturated and face.blend=="BLEND")
    local u=face.uv
    near(u[1],1/256);near(u[2],226/256)
    near(u[3],1/128);near(u[4],73/128)
    assert(face.direction=="HORIZONTAL")
    for _,color in ipairs(face.colors) do
        for i=1,3 do assert(color[i]>=0 and color[i]<=1)end
    end
end
for _,size in ipairs({{100,20},{214,38},{250,72}}) do
    surface:SetSize(size[1],size[2]);surface:Fire("OnSizeChanged")
    for p=0,179 do ring:Paint(p);checkFace() end
end
rgbEqual({ring:Paint(0)},{ring:Paint(180)})
-- If native gradient support is absent, the same full face cycles hue.
_G.CreateColor=nil
local fallbackSurface=frame()
local fallback=makeRing(fallbackSurface)
fallback:Paint(17)
assert(#fallbackSurface.textures==1 and fallbackSurface.textures[1].rgb)
_G.CreateColor=function(r,g,b,a)return {r,g,b,a}end
local Window={frame=frame(),rail=frame()}
local source=read("addon/DuelsReimagined/UI/Navigation.lua")
a=assert(source:find("local function StudioAccent(",1,true))
b=assert(source:find("for index, section in ipairs(sections) do",a,true))
local make=assert(compile("local ns,Window,Motion=...;\n"..source:sub(a,b-1).."\nreturn StudioAccent"))(ns,Window,ns.Motion)
local button=frame()
local visual={accent=frame(),studioBorder=ring,surface=surface,selected=frame()}
visual.selected:SetAlpha(1)
local refresh=make(button,visual)
local function state(n)assert(ns.Motion.GetRuntimeState().active==n)end
local function clear()
    near(visual.accent.alpha,0);near(face.alpha,0);near(visual.selected.alpha,1)
end
local function step(dt)local tick=assert(driver:GetScript("OnUpdate"));tick(driver,dt)end
state(1);near(face.alpha,1);near(visual.accent.alpha,.88)
local initial=visual.accent.rgb
step(1);assert(math.abs(visual.accent.rgb[2]-initial[2])>.01)
step(5);rgbEqual(initial,visual.accent.rgb)
for i=1,360 do step(1/60);checkFace() end
refresh();state(1)
Window.frame.visible=false;Window.frame:Fire("OnHide");state(0);clear()
Window.frame.visible=true;Window.frame:Fire("OnShow");state(1)
reduced=true;step(.1);state(0);clear()
refresh();state(0);clear()
reduced=false;refresh();state(1)
button.visible=false;button:Fire("OnHide");state(0);clear()
button.visible=true;button:Fire("OnShow");state(1)
Window.rail:Fire("OnHide");state(0);clear()
assert(not driver:GetScript("OnUpdate"))
print("PASS: one full selected face, exact UV/anchor, rainbow continuity, fallback, six-second loop, selected layer independence, hide and Reduce Motion cleanup")
