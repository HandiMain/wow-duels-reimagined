-- C25: exercise the real shared slider and reset owner with detached UI mocks.
local checks=0
local function Check(value)assert(value);checks=checks+1 end
local scale,tip=1,nil
local function Frame()
    local f={width=100,height=20,value=0,enabled=true,scripts={},shown=true}
    function f:SetHeight(v)self.height=v end
    function f:SetWidth(v)self.width=v end
    function f:SetSize(w,h)self.width,self.height=w,h end
    function f:GetWidth()return self.width end
    function f:GetHeight()return self.height end
    function f:SetPoint(...)self.point={...}end
    function f:ClearAllPoints()self.point=nil end
    function f:SetAllPoints()end
    function f:SetOrientation()end
    function f:SetMinMaxValues()end
    function f:SetValueStep()end
    function f:SetObeyStepOnDrag()end
    function f:EnableMouseWheel()end
    function f:EnableMouse()end
    function f:SetColorTexture()end
    function f:SetVertexColor()end
    function f:SetTexture()end
    function f:SetThumbTexture()end
    function f:SetAlpha(v)self.alpha=v end
    function f:SetEnabled(v)self.enabled=v end
    function f:Hide()self.shown=false end
    function f:SetShown(v)self.shown=v end
    function f:SetText(s)self.text=s end
    function f:GetText()return self.text end
    function f:GetStringHeight()return 38 end
    function f:SetWordWrap()end
    function f:RegisterForClicks()end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:HookScript(k,fn)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;fn(...)end end
    function f:CreateTexture()return Frame()end
    function f:Fire(k,...)if self.scripts[k] then self.scripts[k](self,...)end end
    function f:SetValue(v)self.value=v;self:Fire("OnValueChanged",v,false)end
    function f:GetValue()return self.value end
    function f:User(v)self.value=v;self:Fire("OnValueChanged",v,true)end
    return f
end
local savedCreate=CreateFrame
CreateFrame=Frame
local mock={Style={color={gold={1,.8,.4},track={.2,.2,.2},text={},muted={}},Text=function(_,s)local f=Frame();f.text=s;return f end},Chrome={Sharp=function()end},Motion={},Settings={Get=function()return scale end},Tooltips={Bind=function(f,fn)f.tip=fn end,Show=function(_,t)tip=t end,Hide=function()end}}
assert(loadfile("addon/DuelsReimagined/UI/Widgets.lua"))("DuelsReimagined",mock)
local function Test(live)
    local values,resets={},0
    local row=mock.Widgets.SliderRow(Frame(),"Long localized label","Help",0,10,1,function(v)values[#values+1]=v end,function()resets=resets+1 end,tostring,live)
    local s=row.slider
    row:SetValue(3);Check(#values==0)
    row:SetModified(true);Check(row.resetButton.enabled==true)
    row:SetAvailable(false,"Unavailable")
    Check(not s.enabled and not row.resetButton.enabled and row.resetButton.alpha==.4)
    row:Fire("OnEnter");Check(tip.detail=="Unavailable")
    Check(s.tip().detail=="Unavailable")
    s:Fire("OnMouseWheel",1);s:Fire("OnMouseDown","LeftButton");s:User(4);s:Fire("OnMouseUp","LeftButton")
    row.resetButton:Fire("OnClick");Check(#values==0 and resets==0 and not row:IsDragging())
    row:SetAvailable(true);Check(row.resetButton.enabled and row.resetButton.alpha==1)
    row:SetValue(3);s:Fire("OnMouseDown","LeftButton");s:User(5)
    Check(row:IsDragging());Check(#values==(live and 1 or 0))
    s:Fire("OnMouseUp","LeftButton");Check(#values==1 and values[1]==5 and not row:IsDragging())
    s:Fire("OnMouseWheel",1);Check(#values==2 and values[2]==6)
    s:Fire("OnMouseDown","LeftButton");s:User(7);row:SetAvailable(false,"Disabled mid-drag")
    local count=#values;s:Fire("OnMouseUp","LeftButton");Check(#values==count and not row:IsDragging())
    row:SetAvailable(true);s:Fire("OnMouseDown","LeftButton");s:User(8);row:Fire("OnHide")
    count=#values;s:Fire("OnMouseUp","LeftButton");Check(#values==count and not row:IsDragging())
    row.resetButton:Fire("OnClick");Check(resets==1)
    for _,factor in ipairs({1,1.25,1.5})do
        scale=factor
        for _,w in ipairs({130,200,260,340})do
            row:LayoutInspector(w)
            Check(row.name.width==w-4 and row.height>=row.name.height+34)
            Check(s.point[1]=="BOTTOMLEFT" and s.width+32+math.max(55,math.ceil(50*factor))<=w)
        end
    end
    row:LayoutForWidth(400,true,true);Check(s.point[1]=="RIGHT" and row.height==32)
end
Test(false);Test(true)
CreateFrame=savedCreate
print("C25 shared slider controls: PASS ("..checks.." assertions)")
