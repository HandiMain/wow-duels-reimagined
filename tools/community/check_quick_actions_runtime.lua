local ns={}
InCombatLockdown=function()return false end
local prefs={}
local workspace={"hall","overview"}
local reviewID=4
local opened
ns.Settings={GetQuickActionFavorites=function()local t={};for i,k in ipairs(prefs)do t[i]=k end;return t end,
 SetQuickActionFavorites=function(t)prefs=t;return true end,GetWorkspace=function()return unpack(workspace)end,
 GetAcademyReviewIDs=function()return {reviewID}end,
 GetAcademyReviewByID=function(id)if id==reviewID then return {scope="LOCAL",state="Completed",client="retail"}end end,
 Get=function()return true end,GetPatchNotesSeenId=function()return "old"end}
ns.Client={Kind=function()return "retail"end}
ns.CompetitivePreview={IsActive=function()return false end}
ns.CompetitiveUI={OpenMyProfile=function()opened="profile";return true end,OpenMyChallenges=function()opened="challenges";return true end}
ns.CombatReviewPage={OpenRecording=function(id)opened=id;return true end}
ns.Window={frame={IsShown=function()return true end}}
ns.Search={entries={},Open=function(e)if e then opened=e.title;return true end end}
for _,k in ipairs({"page:matchhistory:history","page:review:combat-review","page:tournaments:overview","page:options:options","page:hall:overview","page:patchnotes:new"})do ns.Search.entries[k]={title=k}end
ns.PatchNotesData={{key="new",id="new"}}
assert(loadfile("addon/DuelsReimagined/UI/QuickActions.lua"))("DuelsReimagined",ns)
local Q=ns.QuickActions
local rows=Q.Build()
assert(#rows==8 and rows[1].key=="recording" and rows[1].id==4 and rows[8].group=="recent")
assert(Q.Open(rows[1]) and opened==4)
reviewID=5;assert(not Q.Open(rows[1]))
assert(Q.Favorite("profile") and Q.Favorite("challenges") and Q.Favorite("page:options:options"))
assert(not Q.Favorite("page:matchhistory:history"))
assert(Q.Favorite("challenges",true) and prefs[1]=="challenges")
rows=Q.Build();assert(rows[2].key=="challenges" and rows[2].favorite and rows[3].key=="profile")
assert(Q.Favorite("profile") and #prefs==2)
ns.Settings.GetAcademyReviewByID=function()return {scope="LOCAL_TEST",state="Completed",client="retail"}end
rows=Q.Build();assert(rows[1].key=="page:patchnotes:new")
ns.Search.entries["page:patchnotes:new"].available=function()return false end
assert(Q.Build()[1].group=="favorites")
ns.Search.entries["page:options:options"].available=function()return false end
for _,r in ipairs(Q.Build())do assert(r.key~="page:options:options")end
local match="M1"
ns.Search.entries["page:tournaments:my-tournament"]={title="My Tournament"}
ns.TournamentSession={IsActive=function()return true end,GetOverviewProjection=function()
 return {scope="TOURNAMENT",role="player",member={},canCommunicate=true,event={id="E1"},match={id=match}}
end}
local current=Q.Build()[1]
assert(current.label=="View Your Match" and current.id=="E1:M1")
match="M2";assert(not Q.Open(current))
ns.TournamentSession.GetOverviewProjection=function()return {scope="SIMULATED",role="player",member={},canCommunicate=true,event={id="E1"},match={id="M2"}}end
assert(Q.Build()[1].group=="favorites")
InCombatLockdown=function()return true end
assert(#Q.Build()==0 and not Q.Open(rows[1]) and not Q.Favorite("profile"))
print("Quick Actions: PASS (stable favorites, bounded order, exact real review, stale rejection, unread notes, recent route, combat gate)")

-- Exercise the actual launcher presentation, not a second fake navigation owner.
local function Region(parent)
    local f={parent=parent,children={},shown=true,scripts={},w=1,h=1}
    if parent then parent.children[#parent.children+1]=f end
    for _,k in ipairs({"ClearAllPoints","SetPoint","SetAllPoints","EnableMouse","SetClampedToScreen","SetFrameStrata","SetFrameLevel","RegisterForClicks","SetJustifyH","SetWordWrap","SetTexCoord","SetColorTexture","SetEnabled"})do f[k]=function()end end
    function f:SetParent(p)self.parent=p end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:GetFrameLevel()return 1 end
    function f:GetBottom()return 500 end
    function f:GetRight()return 1000 end
    function f:SetText(s)self.text=s end
    function f:SetTexture(s)self.texture=s end
    function f:SetTexCoord(...)self.uv={...}end
    function f:SetAlpha(a)self.alpha=a end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:Show()self.shown=true end
    function f:Hide()local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self)end end
    function f:SetShown(v)if v then self:Show()else self:Hide()end end
    function f:IsShown()return self.shown end
    function f:CreateTexture()return Region(self)end
    return f
end
InCombatLockdown=function()return false end
UIParent=Region();UISpecialFrames={}
CreateFrame=function(_,_,parent)return Region(parent)end
ns.Style={color={gold={1,.8,.4},goldDim={.5,.4,.2},pale={1,.9,.7},text={1,1,1},muted={.6,.6,.6},window={.1,.1,.1},hover={.2,.2,.2}},
    Skin=function()return Region()end,Text=function(parent,s)local f=Region(parent);f:SetText(s);return f end,ConstrainText=function()end}
ns.Motion={Fade=function()end,Stop=function()end,Duration=function()return .1 end}
ns.Chrome={Sharp=function()end}
assert(loadfile("addon/DuelsReimagined/UI/Widgets.lua"))("DuelsReimagined",ns)
ns.Widgets.PressFeedback=function()end
local anchor=Region(UIParent)
ns.Widgets.OpenSmartLauncher(anchor,Q,UIParent)
local popup
for _,f in ipairs(UIParent.children)do if f.rows and f.provider==Q then popup=f end end
assert(popup and popup:IsShown() and popup:GetWidth()==280 and popup:GetHeight()<440)
assert(popup.title.text=="Quick Actions")
assert(popup.top.texture:find("QuickActionSurfaces.png",1,true) and popup.top.h==64)
assert(popup.bottom.h==20 and popup.left.h==popup:GetHeight()-84)
assert(popup.rows[1].row and popup.rows[1].icon.texture:find("QuickActionGlyphs.png",1,true))
assert(popup.rows[1].surface.texture:find("QuickActionSurfaces.png",1,true) and popup.rows[1].surface.h==36)
assert(popup.rows[1].icon.w==30 and popup.rows[1].icon.h==30)
assert(popup.rows[1].arrow.texture:find("QuickActionGlyphs.png",1,true) and popup.rows[1].arrow.uv[3]>.5)
assert(popup.rows[1].star.glyph.texture==popup.rows[1].arrow.texture)
assert(popup.headers.shortcuts.emblem and popup.headers.favorites.emblem)
assert(popup.title.h==33)
assert(not popup.headers.recommended:IsShown())
local favorite=popup.rows[1]
assert(favorite.row.favorite and favorite.star.glyph.alpha==1 and not favorite.arrow:IsShown())
local regular
for _,b in ipairs(popup.rows)do if b.row and b.row.group=="shortcuts" then regular=b;break end end
assert(regular and regular.star.glyph.alpha==0 and regular.arrow:IsShown())
regular.scripts.OnEnter()
assert(regular.star.glyph.alpha==1 and not regular.arrow:IsShown())
regular.scripts.OnLeave()
assert(regular.star.glyph.alpha==0 and regular.arrow:IsShown())
local count=#UIParent.children
ns.Widgets.OpenSmartLauncher(anchor,Q,UIParent)
assert(not popup:IsShown() and not popup.provider)
ns.Widgets.OpenSmartLauncher(anchor,Q,UIParent)
assert(popup:IsShown() and #UIParent.children==count)
ns.Widgets.CloseChoicesFor(anchor)
assert(not popup:IsShown() and not popup._duelsAnchor and not popup.provider)
print("Quick Actions popup: PASS (bounded rows, original glyphs, shared close, lazy reuse)")

-- A real recording changes only the relevant recommended plate and heading.
ns.Settings.GetAcademyReviewByID=function(id)
    if id==reviewID then return {scope="LOCAL",state="Completed",client="retail"}end
end
ns.Widgets.OpenSmartLauncher(anchor,Q,UIParent)
assert(popup.headers.recommended:IsShown() and popup.rows[1].row.group=="recommended")
assert(popup.rows[1].surface.h==48 and popup.rows[1].surface.uv[3]>(.6))
ns.Widgets.CloseChoices()
print("Quick Actions concept surfaces: PASS (frame caps, dynamic rails, permanent row plates, favorite affordance, conditional recommendation)")
