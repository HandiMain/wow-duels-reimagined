-- Exercise the shipped shared menu renderer, not a second visual implementation.
local ns={}
local scale=1
local reduced=false
ns.Settings={Get=function(key)if key=="fontScale" then return scale elseif key=="reduceMotion" then return reduced end end}
ns.Chrome={Sharp=function(t)return t end}
local tweens={}
ns.Motion={
    Fade=function(region,value)region:SetAlpha(value)end,
    Duration=function()return 0 end,
    Value=function(key,from,to,duration,apply)
        tweens[key]={from=from,to=to,apply=apply}
    end,
    Stop=function(key,value)tweens[key]=nil;if value~=nil then key:SetAlpha(value) end end,
}
local function Advance(progress)
    for key,entry in pairs(tweens) do
        entry.apply(key,entry.from+(entry.to-entry.from)*progress)
        if progress==1 then tweens[key]=nil end
    end
end
local function Region()
    local r={alpha=1,points={},width=0,height=0}
    function r:SetTexture(v) self.path=v end
    function r:SetTexCoord(...) self.uv={...} end
    function r:SetVertexColor(...) self.vertex={...} end
    function r:SetBlendMode(v) self.blend=v end
    function r:SetAlpha(v) self.alpha=v end
    function r:GetAlpha()return self.alpha end
    function r:SetAllPoints(v) self.all=v end
    function r:ClearAllPoints() self.points={} end
    function r:SetPoint(...)self.points[#self.points+1]={...} end
    function r:SetSize(w,h)self.width,self.height=w,h end
    function r:SetWidth(w)self.width=w end
    function r:Hide()self.hidden=true end
    function r:SetFont(path,size,flags)self.face,self.size,self.flags=path,size,flags;return true end
    function r:GetFont()return self.face,self.size,self.flags end
    function r:SetTextColor(...)self.color={...} end
    function r:SetJustifyH(v)self.justify=v end
    function r:SetJustifyV(v)self.justifyV=v end
    function r:SetText(v)self.text=v end
    function r:SetWordWrap(v)self.wrap=v end
    function r:GetUnboundedStringWidth()return #self.text*self.size*.55 end
    return r
end
local function Button(w,h)
    local b={width=w,height=h,textures={},labels={},hooks={},enabled=true}
    function b:GetWidth()return self.width end
    function b:GetHeight()return self.height end
    function b:CreateTexture(_,layer,_,level)
        local r=Region();r.layer=layer;r.level=level;self.textures[#self.textures+1]=r;return r
    end
    function b:CreateFontString()
        local r=Region();self.labels[#self.labels+1]=r;return r
    end
    function b:HookScript(event,fn)
        self.hooks[event]=self.hooks[event] or {};table.insert(self.hooks[event],fn)
    end
    function b:Fire(event,...)for _,fn in ipairs(self.hooks[event] or {}) do fn(self,...) end end
    function b:SetSize(x,y)self.width,self.height=x,y;self:Fire("OnSizeChanged")end
    function b:RegisterForClicks(v)self.clicks=v end
    function b:IsEnabled()return self.enabled end
    function b:IsVisible()return self.visible~=false end
    function b:IsMouseOver()return self.over==true end
    function b:EnableMouse(v)self.mouse=v end
    function b:SetPoint(...)self.point={...} end
    function b:ClearAllPoints()self.point=nil end
    function b:SetScale(v)self.visualScale=v end
    b.visualScale=1
    return b
end
function CreateFrame(kind,name,parent)
    local b=Button(0,0)
    b.parent=parent
    return b
end
assert(loadfile("addon/DuelsReimagined/UI/Style.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/UI/Widgets.lua"))("DuelsReimagined",ns)
local S=ns.Style
local uvSeen={}
local function CheckButton(key,title,primary,danger)
    local b=Button(primary and 166 or 112,primary and 68 or 30)
    local v=S.MenuButton(b,key,title,{primary=primary,danger=danger})
    local surface=v.surface
    assert(surface.parent==b and surface.mouse==false and #b.textures==0)
    assert(#surface.labels==1 and b.label==v.label and b.icon==v.icon)
    assert(v.label.text==(primary and title:upper() or title) and not v.label.wrap)
    -- Patch Notes uses the shared footer medallion atlas; uniqueness is atlas-local.
    local expectedAtlas=not primary and key=="patchnotes" and "FooterMedallions.tga" or "DRMenuEmblems.png"
    assert(v.icon.path:find(expectedAtlas,1,true),key.." wrong emblem atlas")
    local uv=table.concat(v.icon.uv,",")
    local atlasUV=v.icon.path..":"..uv
    assert(not uvSeen[atlasUV],key.." duplicate emblem");uvSeen[atlasUV]=true
    local light
    local reflections={}
    for _,r in ipairs(surface.textures) do
        if r~=v.icon then
            if r.path:find("DRMenuEmblems.png",1,true) then
                assert(primary and not light and r.blend=="ADD" and r.all==v.icon)
                assert(table.concat(r.uv,",")==uv and r:GetAlpha()==0)
                light=r
            else
                assert(r.path:find("DRMenuPlates.png",1,true))
                if r.level==2 then
                    assert(r.blend=="ADD" and r:GetAlpha()==0)
                    reflections[#reflections+1]=r
                end
            end
        end
    end
    assert(#reflections==(primary and 5 or 15))
    assert(#surface.textures==(primary and 10 or 25))
    local function LitCount()
        local count=0
        for _,r in ipairs(reflections) do
            if r:GetAlpha()>0 then
                count=count+1
                local p=r.points[1]
                assert(p and p[4]>=0 and p[4]+r.width<=b.width+.001)
                assert(r.height==b.height and r.uv[1]<r.uv[2])
            end
        end
        return count
    end
    assert(v.base:GetAlpha()==1 and v.hover:GetAlpha()==0 and v.selected:GetAlpha()==0)
    local restWidth=v.icon.width
    v.selected:SetAlpha(.32);b:Fire("OnEnter")
    assert(v.hover:GetAlpha()==.24 and v.selected:GetAlpha()==.32)
    Advance(.5)
    assert(LitCount()>0)
    if light then assert(light:GetAlpha()>0 and v.icon.width>restWidth) end
    b:Fire("OnLeave");assert(v.hover:GetAlpha()==0 and v.selected:GetAlpha()==.32)
    Advance(1)
    assert(LitCount()==0 and not next(tweens))
    -- Check the reflection on footer buttons as well as gameplay emblems.
    b:Fire("OnEnter");Advance(.5);assert(LitCount()>0)
    b.visible=false;b:Fire("OnHide");assert(LitCount()==0 and not next(tweens));b.visible=true
    reduced=true;b:Fire("OnEnter");assert(LitCount()==0 and not next(tweens))
    reduced=false;b:Fire("OnLeave");Advance(1)
    b:Fire("OnEnter");Advance(.5);b:Fire("OnLeave");b.enabled=false;b:Fire("OnDisable")
    assert(LitCount()==0 and not next(tweens));b.enabled=true
    if light then
        assert(light:GetAlpha()==0 and v.icon.width==restWidth and not next(tweens))
        b:Fire("OnEnter");Advance(.5);b.visible=false;b:Fire("OnHide")
        assert(light:GetAlpha()==0 and v.icon.width==restWidth and not next(tweens))
        b.visible=true
        reduced=true;b:Fire("OnEnter")
        assert(light:GetAlpha()==0 and v.icon.width==restWidth and not next(tweens))
        reduced=false;b:Fire("OnLeave");Advance(1)
        b:Fire("OnEnter");Advance(.5);b:Fire("OnLeave");b.enabled=false;b:Fire("OnDisable")
        assert(light:GetAlpha()==0 and v.icon.width==restWidth and not next(tweens))
    end
    b.enabled=false;b:Fire("OnEnter");assert(v.hover:GetAlpha()==0 and LitCount()==0 and not next(tweens))
    local flash=b._duelsPressFlash
    assert(flash:GetAlpha()==0 and v.selected:GetAlpha()==.32 and v.hover:GetAlpha()==0)
    assert(b.clicks=="LeftButtonUp")
    local bw,bh=b.width,b.height
    b:Fire("OnMouseDown","LeftButton");Advance(1);assert(surface.visualScale==1)
    b.enabled=true
    b:Fire("OnMouseDown","RightButton");Advance(1);assert(surface.visualScale==1)
    b:Fire("OnMouseDown","LeftButton");Advance(1)
    assert(math.abs(surface.visualScale-.96)<.00001)
    assert(b.width==bw and b.height==bh and surface.width==bw and surface.height==bh)
    assert(surface.textures[1].vertex[1]<1)
    b:Fire("OnMouseUp","LeftButton");Advance(.6);assert(surface.visualScale>1)
    Advance(1);assert(surface.visualScale==1 and not next(tweens))
    b:Fire("OnMouseDown","LeftButton");Advance(.5);b:Fire("OnLeave");Advance(1)
    assert(surface.visualScale==1 and not next(tweens))
    b:Fire("OnMouseDown","LeftButton");Advance(.5);b.visible=false;b:Fire("OnHide")
    assert(surface.visualScale==1 and flash:GetAlpha()==0 and not next(tweens));b.visible=true
    b:Fire("OnMouseDown","LeftButton");Advance(.5);b.enabled=false;b:Fire("OnDisable")
    assert(surface.visualScale==1 and flash:GetAlpha()==0 and not next(tweens));b.enabled=true
    reduced=true;b:Fire("OnMouseDown","LeftButton");Advance(1)
    assert(surface.visualScale==1 and not next(tweens))
    b:Fire("OnMouseUp","LeftButton");reduced=false
    local texCount=#surface.textures
    b:SetSize(primary and 142 or 94,primary and 57 or 30)
    assert(#surface.textures==texCount and #surface.labels==1)
    assert(surface.width==b.width and surface.height==b.height)
    assert(v.label:GetUnboundedStringWidth()<=v.label.width and v.label.size<=v.label.height,
        key.." label exceeds resized bounds: "..v.label:GetUnboundedStringWidth().."/"..v.label.width)
    return b,v
end
local buttons={}
for _,row in ipairs({
    {"hall","Hall"},{"leaderboard","Leaderboard"},{"matchhistory","Match History"},
    {"review","Combat Review"},{"achievements","Achievements"},{"tournaments","Tournaments"},{"wargames","War Games"},
    {"addonstatus","Addon Status"},{"community","Community"},{"patchnotes","Patch Notes"},{"options","Options"},{"close","Close"},
}) do
    local primary=#buttons<7
    local b,v=CheckButton(row[1],row[2],primary,row[1]=="close")
    buttons[#buttons+1]={b=b,v=v}
end
scale=1.5
S.ApplyTheme("Fonts\\ARIALN.TTF")
for _,entry in ipairs(buttons) do
    assert(entry.v.label.face=="Fonts\\ARIALN.TTF")
    assert(entry.v.label:GetUnboundedStringWidth()<=entry.v.label.width)
    assert(entry.v.label.size<=entry.v.label.height)
end
scale=.75
S.ApplyTheme("Fonts\\FRIZQT__.TTF")
for _,entry in ipairs(buttons) do assert(entry.v.label.face=="Fonts\\FRIZQT__.TTF")end
-- A future feature needs no new plate, just independent icon and label.
local future=Button(166,68)
local v=S.MenuButton(future,"future","Duel Arena",{primary=true,emblemTexture="Interface\\Icons\\INV_Misc_QuestionMark",emblemAspect=1})
assert(v.icon.path=="Interface\\Icons\\INV_Misc_QuestionMark")
assert(v.label.text=="DUEL ARENA" and v.surface.textures[1].path:find("DRMenuPlates.png",1,true))
-- The opt-in navigation glow preserves the V01 light owner and does not
-- affect handbook or ordinary controls. No geometry changes on selection.
for _,key in ipairs({"hall","options"}) do
    local primary=key=="hall"
    local b=Button(primary and 166 or 112,primary and 68 or 30)
    local v=S.MenuButton(b,key,key,{primary=primary,selectionGlow=true})
    local light
    for _,tex in ipairs(v.surface.textures) do
        if tex.blend=="ADD" and tex.all==v.icon then assert(not light);light=tex end
    end
    assert(light and light:GetAlpha()==0)
    local width=v.icon.width
    v.selected:SetAlpha(primary and .76 or .58)
    assert(light:GetAlpha()>.15 and v.icon.width==width and not next(tweens))
    reduced=true
    v.selected:SetAlpha(.5)
    assert(light:GetAlpha()>.15 and not next(tweens))
    reduced=false
    b.enabled=false;b:Fire("OnDisable");assert(light:GetAlpha()==0)
    b.enabled=true;b:Fire("OnEnable");assert(light:GetAlpha()>.15)
    v.selected:SetAlpha(0);assert(light:GetAlpha()==0 and not next(tweens))
end
print("Shared menu button renderer: PASS (12 destinations, live font scaling, resize, independent states, emblem, reflection and physical press lifecycle, future destination)")
