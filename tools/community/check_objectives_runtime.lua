local ns={}
local now=1000
GetServerTime=function()return now end
local saved={}
ns.Settings={GetObjectiveBookmarks=function()local v={};for i,k in ipairs(saved)do v[i]=k end;return v end,
    SetObjectiveBookmarks=function(v)saved=v;return true end}
local wins=1
ns.CompetitiveStorage={ReadChallenges=function()
    return {available=true,dailyReset=2000,weeklyReset=3000,
        daily={{key="wins",description="Win 5 duels",progress=wins,target=5,complete=wins==5}},
        weekly={{key="duels",description="Complete 10 duels",progress=2,target=10}}}
end}
ns.Achievements={Current=function()return {scope="LOCAL",rows={{id="wins",title="Win 50 duels",progress=2,target=50},{id="hidden",hidden=true},{id="other",title="Another",progress=1,target=2}}}end}
assert(loadfile("addon/DuelsReimagined/Core/Objectives.lua"))("DuelsReimagined",ns)
local O=ns.Objectives
assert(#O.Model().rows==0 and #saved==0)
local d=O.ChallengeKey("daily",2000,"wins")
local w=O.ChallengeKey("weekly",3000,"duels")
local a=O.AchievementKey("wins")
assert(not O.Validate({d,d}) and not O.Validate({[2]=d}) and not O.Validate({d,w,a,"achievement:other"}))
assert(O.Toggle(d) and O.Toggle(w) and O.Toggle(a))
assert(#saved==3 and O.IsBookmarked(d) and #O.Model().rows==3)
assert(not O.Toggle("achievement:other"))
assert(O.Model().rows[1].progress==1)
wins=5;O.Invalidate();assert(O.Model().rows[1].complete)
assert(O.Remove({d}) and #saved==2)
now=3000;O.Invalidate();assert(#O.Model().rows==1 and #saved==1)
ns.Achievements.Current=function()return nil end;O.Invalidate()
assert(O.Model().rows[1].unavailable and #saved==1)
assert(O.Toggle(a) and #O.Model().rows==0 and #saved==0)
assert(not O.Toggle("achievement:hidden"))
print("Objectives: PASS (opt-in, cap, duplicate rejection, source progress, expiry, unavailable preservation)")

-- Visual layout contract: icon-only page controls, display-only heading,
-- no per-row bookmark controls inside the HUD, and all chosen rows visible.
local function Region(kind,parent)
    local f={kind=kind,parent=parent,children={},shown=true,scripts={},hooks={}}
    if parent then parent.children[#parent.children+1]=f end
    for _,k in ipairs({"ClearAllPoints","SetPoint","SetAllPoints","RegisterForClicks",
        "SetJustifyH","SetWordWrap","SetMinMaxValues","SetStatusBarTexture","SetEnabled"}) do f[k]=function()end end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetText(s)self.text=s end
    function f:SetTextColor(...)self.textColor={...}end
    function f:SetTexture(s)self.texture=s end
    function f:SetTexCoord(...)self.uv={...}end
    function f:SetColorTexture(...)self.color={...}end
    function f:SetVertexColor(...)self.color={...}end
    function f:SetStatusBarColor(...)self.color={...}end
    function f:SetValue(v)self.value=v end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:HookScript(k,fn)self.hooks[k]=fn end
    function f:Show()local changed=not self.shown;self.shown=true;if changed and self.hooks.OnShow then self.hooks.OnShow(self)end end
    function f:Hide()local changed=self.shown;self.shown=false;if changed and self.hooks.OnHide then self.hooks.OnHide(self)end end
    function f:SetShown(v)if v then self:Show()else self:Hide()end end
    function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
    function f:CreateTexture()return Region("Texture",self)end
    return f
end
CreateFrame=function(kind,_,parent)return Region(kind,parent)end
InCombatLockdown=function()return false end
ns.Style={color={gold={1,.8,.4},pale={1,.9,.6},text={1,1,1}},
    Text=function(parent,s)local f=Region("FontString",parent);f:SetText(s);return f end,
    ConstrainText=function()end,
    Action=function()error("Objectives must not create footer buttons")end}
assert(loadfile("addon/DuelsReimagined/UI/ObjectiveUI.lua"))("DuelsReimagined",ns)
local U=ns.ObjectiveUI
now=1000;wins=1;O.Invalidate()
local parent=Region("Frame")
assert(U.Layout(parent,336,100,true)==0 and #parent.children==0)
local page=Region("Frame")
local bookmark=U.Bookmark(page);bookmark.Paint(d,false)
local glyph=bookmark.children[1]
assert(glyph.texture:find("ObjectiveBookmarks.png",1,true) and glyph.uv[1]<.5 and bookmark.shown)
bookmark.scripts.OnClick()
assert(O.IsBookmarked(d) and glyph.uv[1]>.5)
assert(O.Toggle(w))
assert(U.Layout(parent,336,100,true)==100)
local panel=parent.children[1]
assert(panel.header.kind=="FontString" and panel.header.text=="OBJECTIVES")
assert(not panel.header.scripts.OnClick and panel.divider.kind=="Texture")
for i,row in ipairs(panel.rows)do
    assert(not row.remove and row.shown==(i<=2))
    if i<=2 then assert(row.bar.w==262 and row.count.w==50 and row.label.w==208) end
end
assert(panel.rows[1].count.text=="1/5" and panel.rows[2].count.text=="2/10")
bookmark.scripts.OnClick()
assert(not O.IsBookmarked(d) and glyph.uv[1]<.5)
assert(U.Layout(parent,336,100,true)==64)
assert(O.Remove({w}) and U.Layout(parent,336,100,true)==0 and not panel.shown)
assert(U.TimerCount()==0)
print("Objectives visual layout: PASS (transparent bookmark glyph states, static heading, full-width rows, no HUD bookmark controls, zero-height empty)")
