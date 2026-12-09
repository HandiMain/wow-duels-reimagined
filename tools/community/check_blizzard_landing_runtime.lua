local root=(arg and arg[1]) or "addon/DuelsReimagined"
unpack=unpack or table.unpack
local frames,buttons,labels,textures={},{},{},{}
local function noop() end
local methods={}
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:GetScript(event) return self.scripts[event] end
function methods:HookScript(event,fn)
    local old=self.scripts[event]
    self.scripts[event]=function(...) if old then old(...) end;fn(...) end
end
function methods:Fire(event,...) if self.scripts[event] then self.scripts[event](self,...) end end
function methods:SetSize(w,h) self.width=w;self.height=h end
function methods:GetWidth() return self.width end
function methods:SetWidth(w) self.width=w end
function methods:ClearAllPoints() self.point=nil end
function methods:SetPoint(...) self.point={...} end
function methods:GetHeight() return self.height end
function methods:GetCenter()return self.width/2,self.height/2 end
function methods:GetEffectiveScale()return self.scale or 1 end
function methods:SetScale(v) self.scale=v end
function methods:SetAlpha(v) self.alpha=v end
function methods:GetAlpha() return self.alpha or 1 end
function methods:Show() if not self.shown then self.shown=true;self:Fire("OnShow") end end
function methods:Hide() if self.shown then self.shown=false;self:Fire("OnHide") end end
function methods:IsShown() return self.shown end
function methods:SetText(v) self.text=v end
function methods:SetTexture(v) self.texture=v end
function methods:SetFont(face,size,flags) self.face,self.fontSize,self.flags=face,size,flags;return true end
function methods:GetFont() return self.face,self.fontSize,self.flags end
function methods:GetUnboundedStringWidth()
    return #(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")*(self.fontSize or 10)*(.58 + (rawget(self,"extraWidth") or 0))
end
function methods:SetColorTexture(...) self.color={...} end
function methods:IsVisible() return self.shown and (not rawget(self,"parent") or self.parent:IsVisible()) end
function methods:RegisterEvent(event) self.events[event]=true end
function methods:UnregisterEvent(event) self.events[event]=nil end
function methods:Dispatch(event) if self.events[event] then self:Fire("OnEvent",event) end end
function methods:IsMouseOver() return false end
local function Node(kind,parent)
    local r=setmetatable({kind=kind,parent=parent,scripts={},events={},width=640,height=580,shown=true},
        {__index=function(_,k) return methods[k] or noop end})
    return r
end
function methods:CreateTexture()
    local r=Node("Texture",self);textures[#textures+1]=r;return r
end
function methods:CreateFontString()
    local r=Node("FontString",self);labels[#labels+1]=r;return r
end
CreateFrame=function(kind,_,parent)
    local r=Node(kind,parent);frames[#frames+1]=r;return r
end
local loop,loopKey,stops,combat,reduced,edit=false,nil,0,false,false,false
local watch,watchKey
GetCursorPosition=function()return 10000,10000 end
local shown,raises,profiles,diagnostics,shares=false,0,0,0,0
local profileAvailable=true
local categories,registrations,notices,hidden=0,0,0,0
Settings={RegisterCanvasLayoutCategory=function(p,name)assert(name=="Duels Reimagined");categories=categories+1;return p end,
    RegisterAddOnCategory=function()registrations=registrations+1 end}
SettingsPanel=Node("SettingsPanel");GameMenuFrame=Node("GameMenuFrame")
HideUIPanel=function(f)hidden=hidden+1;f:Hide()end
InCombatLockdown=function()return combat end
DEFAULT_CHAT_FRAME={AddMessage=function()notices=notices+1 end}
local queue={};C_Timer={After=function(_,fn)queue[#queue+1]=fn end}
local function Drain() while #queue>0 do table.remove(queue,1)() end end
local ns={Style={Action=function(parent,caption,variant)
        assert(variant=="landing-art");local b=Node("Button",parent);b.label=b:CreateFontString();b.label:SetText(caption);buttons[#buttons+1]=b;return b end},
    Chrome={Sharp=noop},Motion={Duration=function()return 0 end,
        Fade=function(r,a)r:SetAlpha(a)end,Stop=function(key,a)if key==loopKey then loop=false;stops=stops+1 end;if key==watchKey then watch=nil end;if a then key:SetAlpha(a)end end,
        Watch=function(key,interval,fn)assert(interval==1/30);watchKey=key;watch=fn end,
        Loop=function(key,_,fn)assert(not loop);loop=true;loopKey=key;fn(key,.3)end},
    Settings={Get=function(key)assert(key=="reduceMotion");return reduced end},
    Window={frame={IsShown=function()return shown end,Raise=function()raises=raises+1 end},Toggle=function()shown=true end},
    EditMode={IsActive=function()return edit end},Header={IsFolded=function()return false end},
    CompetitiveUI={OpenMyProfile=function() assert(shown);profiles=profiles+1;return profileAvailable end},
    DiagnosticsUI={Open=function()diagnostics=diagnostics+1 end},
    CommunitySharing={OpenAddon=function()assert(shown);shares=shares+1 end},
    Theme={Refresh=noop},Tooltips={Hide=noop}}
assert(loadfile(root.."/UI/LivingSurfaces.lua"))("DuelsReimagined",ns)
assert(loadfile(root.."/UI/BlizzardSettings.lua"))("DuelsReimagined",ns)
local panel=ns.BlizzardLanding.panel
assert(#frames==2 and #buttons==0 and #textures==0 and #labels==0,"login only allocates native category shell and event frame")
frames[2]:Fire("OnEvent");frames[2]:Fire("OnEvent")
assert(categories==1 and registrations==1 and #frames==2 and #textures==0)
panel:Show()
assert(#buttons==4 and buttons[1].label.text=="Open Addon" and buttons[2].label.text=="My Profile" and buttons[3].label.text=="Diagnostics" and buttons[4].label.text=="Share Addon")
assert(buttons[3].width<buttons[1].width and buttons[3].point[4]+buttons[3].width/2==312)
local surface,layout=frames[3],frames[4]
assert(loop and watch and layout.scale==math.min(640/624,580/357.5))
local warmFrames,warmLabels=#frames,#labels
for i=1,40 do if watch and watch(watchKey,1/30)==false then watch=nil end end
assert(not watch,"landing intro does not retire")
assert(panel.events.UI_SCALE_CHANGED and panel.events.DISPLAY_SIZE_CHANGED)
local commands,dividers=0,0
local commandText,commandLines={},{}
for _,label in ipairs(labels) do
    if label.text and label.text:find("/duels",1,true) then
        commands=commands+1;commandText[#commandText+1]=label
        assert(label:GetUnboundedStringWidth()<=label:GetWidth()-3,"command text clips")
        assert(not label.text:find("│",1,true) and not label.text:find("–",1,true))
    end
end
for _,texture in ipairs(textures) do if texture.color and texture.width==.75 and texture.height==11 then dividers=dividers+1;commandLines[#commandLines+1]=texture end end
assert(commands==3 and dividers==2)
local function CheckSpacing()
    local function edge(region,side,ink)
        return region.point[4]+side*(ink and region:GetUnboundedStringWidth() or region:GetWidth())/2
    end
    for i,line in ipairs(commandLines) do
        local left=edge(line,-1)-edge(commandText[i],1,true)
        local right=edge(commandText[i+1],-1,true)-edge(line,1)
        assert(math.abs(left-14)<1e-8 and math.abs(right-left)<1e-8,"uneven command gaps")
    end
    assert(math.abs(edge(commandText[1],-1,true)+edge(commandText[3],1,true)-624)<1e-8,"group not centered")
    for _,label in ipairs(commandText) do
        assert(label:GetUnboundedStringWidth()<=label:GetWidth()-3)
        assert(label.fontSize==commandText[1].fontSize,"inconsistent fonts")
    end
end
CheckSpacing()
-- Simulate unequal measured font widths at a new scale.
commandText[1].extraWidth=.19;commandText[2].extraWidth=.08
surface:Fire("OnSizeChanged");CheckSpacing()
commandText[1].extraWidth=0;commandText[2].extraWidth=0
local function CheckFit(w,h,parentScale)
    assert(math.abs(layout.scale-math.min(w/624,h/357.5))<1e-9)
    assert(624*layout.scale*parentScale<=w*parentScale+1e-8)
    assert(357.5*layout.scale*parentScale<=h*parentScale+1e-8)
    for _,button in ipairs(buttons) do assert(button.parent==layout) end
end
for _,case in ipairs({{940,620,.64},{640,580,1},{400,200,1.15},{280,510,1.4},{900,180,.8}}) do
    local w,h,scale=unpack(case)
    panel:Dispatch("UI_SCALE_CHANGED");panel:Dispatch("DISPLAY_SIZE_CHANGED")
    assert(#queue==1,"scale events should coalesce")
    surface:SetSize(w,h) -- geometry settles after the event, not before
    Drain();CheckFit(w,h,scale);CheckSpacing()
end
surface:SetSize(400,200);surface:Fire("OnSizeChanged");CheckFit(400,200,1)
local previousScale=layout.scale
surface:SetSize(0,0);surface:Fire("OnSizeChanged");assert(layout.scale==previousScale)
surface:SetSize(400,200)
panel:Dispatch("UI_SCALE_CHANGED");assert(#queue==1)
panel:Hide();assert(not loop and not watch and stops>=1 and not next(panel.events))
surface:SetSize(200,100);Drain();assert(layout.scale==previousScale,"hidden queued fit must be ignored")
panel:Dispatch("DISPLAY_SIZE_CHANGED");assert(#queue==0)
surface:SetSize(400,200)
reduced=true;panel:Show();assert(not loop and not watch);panel:Hide();reduced=false
local before=#textures
buttons[1]:Fire("OnEnter");buttons[1]:Fire("OnLeave");buttons[1]:Fire("OnHide");assert(#textures==before)
combat=true;buttons[1]:Fire("OnClick");Drain();assert(not shown and notices==1 and hidden==0)
combat=false;edit=true;buttons[1]:Fire("OnClick");Drain();assert(not shown and notices==2)
edit=false;buttons[1]:Fire("OnClick");combat=true;Drain();assert(not shown and hidden==0)
combat=false;buttons[1]:Fire("OnClick");Drain();assert(shown and hidden==2 and profiles==0 and diagnostics==0)
buttons[2]:Fire("OnClick");Drain();assert(profiles==1 and raises==1 and diagnostics==0)
profileAvailable=false;buttons[2]:Fire("OnClick");Drain();assert(profiles==2 and notices==3)
shown=false;SettingsPanel:Show();GameMenuFrame:Show()
buttons[3]:Fire("OnClick");Drain();assert(diagnostics==1 and not shown and profiles==2 and hidden==4)
combat=true;buttons[3]:Fire("OnClick");Drain();assert(diagnostics==1 and notices==4)
combat=false;buttons[2]:Fire("OnClick");edit=true;Drain();assert(profiles==2 and not shown);edit=false
buttons[4]:Fire("OnClick");Drain();assert(shares==1 and shown)
combat=true;buttons[4]:Fire("OnClick");Drain();assert(shares==1);combat=false
for i=1,5 do panel:Show();assert(loop and watch);panel:Hide();assert(not loop and not watch) end
assert(#textures==before and #frames==warmFrames and #labels==warmLabels and #buttons==4)
print("Native landing runtime: PASS (registration, fit, four distinct actions, equal command gaps, handoff, combat, reduced motion, cleanup)")
