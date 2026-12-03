-- Presentation-only isolated mocks; no client or saved data.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local function Region(parent)
    local t={parent=parent,visible=true,enabled=true,alpha=1,children={},hooks={},scripts={}}
    function t:CreateTexture()local c=Region(self);self.children[#self.children+1]=c;return c end
    function t:IsVisible()return self.visible and (not self.parent or self.parent:IsVisible()) end
    function t:Hide()self.visible=false;if self.hooks.OnHide then self.hooks.OnHide()end end
    function t:Show()self.visible=true end
    function t:SetShown(v)if v then self:Show()else self:Hide()end end
    function t:SetEnabled(v)self.enabled=v end
    function t:SetAlpha(v)self.alpha=v end
    function t:SetText(v)self.text=v end
    function t:SetTexture(v)self.texture=v end
    function t:SetTexCoord(...)self.uv={...}end
    function t:SetSize(w,h)self.w,self.h=w,h end
    function t:SetWidth(w)self.w=w end
    function t:SetPoint(...)self.point={...}end
    function t:HookScript(k,v)self.hooks[k]=v end
    function t:SetScript(k,v)self.scripts[k]=v end
    function t:Click()if self.enabled then self.scripts.OnClick()end end
    function t:SetColorTexture()end
    function t:SetBlendMode()end
    function t:SetVertexColor()end
    function t:ClearAllPoints()end
    function t:SetJustifyH()end
    return t
end
CreateFrame=function(_,_,parent)return Region(parent)end
local buttons,texts={},{}
local reduced=false
local ns={Style={color={},Skin=function()end,ConstrainText=function()end},Chrome={Sharp=function()end},Settings={Get=function()return reduced end}}
function ns.Style.Text(parent,value)local t=Region(parent);t.text=value;texts[#texts+1]=t;return t end
function ns.Style.Action(parent,value)local t=Region(parent);t.label=Region(t);t.label.text=value;buttons[#buttons+1]=t;return t end
local clock,pending=0,nil
GetTime=function()return clock end
C_Timer={NewTimer=function(delay,callback)
    assert(not pending and delay==.10)
    local t={callback=callback};pending=t
    function t:Cancel()if pending==self then pending=nil end end
    return t
end}
local function Step(now)assert(pending);clock=now;local t=pending;pending=nil;t.callback()end
assert(loadfile(base.."UI/CombatReviewPlayback.lua"))("DuelsReimagined",ns)
local d=ns.CombatReviewPlayback.New(Region());local play,restart,speed=buttons[1],buttons[2],buttons[3]
local time,name,meta=texts[2],texts[3],texts[4]
assert(d.Layout(800)==96 and not play.enabled and not pending)
local r={elapsed=3000,rows={{ms=0,id=1,name="First",event="start",icon=1},{ms=1000,id=2,name="Second",event="success",icon=2},{ms=1000,id=3,name="Third",event="channel_start",icon=3},{ms=2500,id=4,name="Fourth",event="channel_stop",icon=4}}}
d.SetRecord(r,1);assert(play.enabled and name.text=="Waiting for recorded events")
play:Click();assert(pending and name.text=="First" and play.label.text=="Pause")
Step(1);assert(name.text=="Third" and time.text:match("3/4$") and meta.text:find("Channel started"))
assert(d.frame.children[3].texture==1 and d.frame.children[4].texture==2 and d.frame.children[5].texture==3)
play:Click();assert(not pending and play.label.text=="Play")
clock=2;play:Click();speed:Click();assert(speed.label.text=="2x")
Step(2.8);assert(name.text=="Fourth" and pending)
Step(3);assert(not pending and play.label.text=="Replay" and time.text:match("4/4$"))
play:Click();assert(pending and name.text=="First");d.SetRecord(r,1);assert(pending)
d.frame:Hide();assert(not pending);d.frame:Show();play:Click();assert(pending)
d.SetRecord({elapsed=1000,rows={}},2);assert(not pending and not play.enabled and name.text=="No recorded events to play")
d.SetRecord(r,3);play:Click();restart:Click();assert(not pending and time.text:match("0/4$"));d.SetRecord(nil,nil);assert(not play.enabled and not pending)
assert(loadfile(base.."UI/VersusClash.lua"))("DuelsReimagined",ns)
local parent,emblem=Region(),Region();local c=ns.VersusClash.New(parent,emblem)
assert(#parent.children==11 and emblem.alpha==1)
c.Draw(0);local a,b,glow=parent.children[1],parent.children[2],parent.children[3]
assert(a.visible and b.visible and emblem.alpha==0 and a.point[4]==-58 and b.point[4]==58 and not glow.visible)
c.Draw(.5);assert(a.point[4]>-15 and b.point[4]<15 and glow.visible and parent.children[4].visible)
c.Draw(.8);assert(emblem.alpha>0 and emblem.alpha<1)
c.Draw(1);assert(emblem.alpha==1);for _,t in ipairs(parent.children)do assert(not t.visible)end
c.Draw(.5);reduced=true;c.Draw(.6);assert(emblem.alpha==1 and not glow.visible)
reduced=false;c.Draw(.5);parent:Hide();assert(emblem.alpha==1);for _,t in ipairs(parent.children)do assert(not t.visible)end
print("Playback and clash: PASS (observed sequence, speed, pause, replay, hide, replacement, empty, clash, cleanup, Reduce Motion)")
