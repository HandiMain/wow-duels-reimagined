-- Actual deterministic competitive fixtures and page controllers, mocked
-- frame APIs only. Not a WoW render, API availability or live PvP test.
local base="addon/DuelsReimagined/"
local ns={}
for _,name in ipairs({"ResultConfirmation","MatchLedger","PersonalHistory","CompetitiveStorage","CompetitiveRules","SeasonRules","RatingEngine","LeaderboardSync","CompetitiveManifest","CompetitiveIntegrity","SyncProtocol"}) do
    assert(loadfile(base.."Core/"..name..".lua"))("DuelsReimagined",ns)
end
assert(loadfile(base.."UI/CompetitivePreview.lua"))("DuelsReimagined",ns)
assert(not ns.CompetitivePreview.TestEnabled() and not ns.CompetitivePreview.IsActive() and ns.CompetitivePreview.Command==nil and ns.CompetitivePreview.Build==nil)
assert(loadfile("tools/community/fixtures/competitive_preview.lua"))("DuelsReimagined",ns)
local P=ns.CompetitivePreview
assert(not P.IsActive())
for _,client in ipairs({"forever","retail"}) do
    local empty=P.Build(client)
    assert(empty.scope=="SIMULATED" and empty.current==1 and #empty.matches==0)
    assert(empty.view.Leaderboard(1,0,100,"","rating").total==0)
    local events={}
    for i=1,5 do
        events[i]={outcome=i==2 and "lost" or "won",opponent=i}
        local d=P.Build(client,events)
        local p=assert(d.view.ProfileSummary(d.me,1))
        assert(d.personal.total==i and #d.matches==i and p.credit==i*4 and p.rivalCount==i)
        assert(p.rank.provisional==(i<5))
        assert(d.view.Leaderboard(1,0,100,"","rating").total==(i==5 and 1 or 0))
        assert(d.matches[1].outcome==events[i].outcome and d.matches[1].category=="Ranked")
        assert(d.matches[1].delta==d.matches[1].after-d.matches[1].before)
    end
    local repeated={}
    for i=1,8 do repeated[i]={outcome="won",opponent=1} end
    local d=P.Build(client,repeated);local p=d.view.ProfileSummary(d.me,1)
    assert(p.rank.provisional and p.rivalCount==1 and p.credit<32)
    assert(d.matches[1].category=="Rating capped" and d.matches[1].delta==0)
    local unranked=P.Build(client,{{outcome="won",mode="unranked",opponent=1}})
    assert(unranked.personal.total==1 and unranked.personal.wins==1)
    assert(unranked.matches[1].category=="Unranked" and unranked.matches[1].delta==nil)
    assert(unranked.matches[1].identity.name=="Test Rival 1")
    assert(not unranked.view.ProfileSummary(unranked.me,1))
    assert(unranked.view.Leaderboard(1,0,100,"","rating").total==0)
    local mixed=P.Build(client,{{outcome="won",mode="practice",opponent=1},
        {outcome="lost",mode="unranked",opponent=2},{outcome="unknown",opponent=3},
        {outcome="fled",opponent=4},{outcome="won",mode="pending",opponent=5}})
    assert(mixed.personal.total==5 and mixed.personal.wins==2 and mixed.personal.losses==2 and mixed.personal.unknown==1)
    assert(mixed.matches[5].category=="Unranked" and mixed.matches[5].delta==nil)
    assert(mixed.matches[1].category=="Pending" and mixed.matches[1].delta==nil)
    assert(mixed.view.Leaderboard(1,0,100,"","rating").total==0)
    assert(mixed.matches[1].identity.name=="Test Rival 5")
    local both=P.Build(client,{{outcome="won",mode="ranked",opponent=1},
        {outcome="won",mode="unranked",opponent=2},{outcome="lost",mode="pending",opponent=3}})
    assert(both.personal.total==3 and both.personal.wins==2 and both.personal.losses==1)
    assert(both.view.ProfileSummary(both.me,1).stats.games==1)
    assert(both.view.ProfileSummary(both.matches[3].peer,1).identity.name=="Test Rival 1")
    assert(not both.view.ProfileSummary(both.matches[2].peer,1))
    assert(not both.view.ProfileSummary(both.matches[1].peer,1))
    assert(both.matches[2].identity.name=="Test Rival 2" and both.matches[1].identity.name=="Test Rival 3")
end
-- Minimal frame mock: tracks scripts, visibility, sizes and text; rendering
-- is deliberately not certified here. Parent anchors get content dimensions.
local frames={}
local noop=function()end
local methods={}
function methods:SetSize(w,h)self.w=w;self.h=h end
function methods:SetWidth(w)self.w=w end
function methods:SetHeight(h)self.h=h end
function methods:SetScrollChild(child)self.scrollChild=child end
function methods:SetVerticalScroll(value)self.scrollOffset=value end
function methods:GetParent()return self.parent end
function methods:SetParent(p)self.parent=p end
function methods:GetWidth()return self.w or 0 end
function methods:GetHeight()return self.h or 0 end
function methods:SetPoint(...)self.point={...};if not self.w then self.w=960 end;if not self.h then self.h=620 end end
function methods:ClearAllPoints()self.point=nil end
function methods:SetAllPoints()end
function methods:SetScript(k,f)self.scripts[k]=f end
function methods:HookScript(k,f)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...)end;f(...)end end
function methods:SetShown(v)if v then self:Show()else self:Hide()end end
function methods:Show()local old=self.shown;self.shown=true;if not old and self.scripts.OnShow then self.scripts.OnShow(self)end end
function methods:Hide()local old=self.shown;self.shown=false;if old and self.scripts.OnHide then self.scripts.OnHide(self)end end
function methods:IsShown()return self.shown end
function methods:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetText(t)self.text=t end
function methods:GetText()return self.text end
function methods:GetAlpha()return self.alpha or 1 end
function methods:SetAlpha(a)self.alpha=a end
function methods:SetColorTexture(r,g,b,a)self.colorTexture={r,g,b,a} end
function methods:SetTexture(t)self.texture=t end
function methods:GetTexture()return rawget(self,"texture")end
function methods:SetTexCoord(...)self.uv={...}end
function methods:GetFrameLevel()return 1 end
function methods:GetEffectiveScale()return 1 end
local function Frame(parent)
    local f=setmetatable({parent=parent,scripts={},shown=true}, {__index=function(_,k)
        -- Custom optional panel data is not a native frame method.
        if k=="TitleReserve" then return nil end
        return methods[k] or (type(k)=="string" and k:match("^[A-Z]") and noop or nil)
    end})
    f.allocation=debug.traceback("Mock frame allocation",2)
    frames[#frames+1]=f;return f
end
function methods:CreateTexture()return Frame(self)end
function methods:CreateFontString()return Frame(self)end
CreateFrame=function(_,name,parent)local f=Frame(parent);if name then _G[name]=f end;return f end
local C=setmetatable({}, {__index=function(t,k)local v={1,1,1,1};rawset(t,k,v);return v end})
local tooltipHides=0
ns.Tooltips={Bind=noop,Hide=function(owner,instant)
    assert(owner and instant==true,"recycled showcase tooltip must hide immediately")
    tooltipHides=tooltipHides+1
end,Show=function(owner,info)assert(owner and info,"tooltip requires owner and content")end}
ns.Style={color=C,RecordsCommandGlyph=function(t,key)t.glyph=key end,Text=function(parent,t)local f=Frame(parent);f:SetText(t);return f end,Fill=function(parent)return Frame(parent)end,
    Skin=noop,Plate=noop,PanelEntrance=function()return noop end,ProfileMark=function(parent)return Frame(parent)end,
    Action=function(parent,t,_,palette)local f=Frame(parent);f.label=Frame(f);f.label:SetText(t)
        if palette and palette.plate then f.plate={SetStyle=noop,SetTint=noop} end
        return f end,BindFont=noop}
local activeTweens={}
local revealStarts=0
ns.Motion={
    Fade=function(f,a) f:SetAlpha(a) end,
    Stop=function(f,a) activeTweens[f]=nil;if a~=nil then f:SetAlpha(a) end end,
    Value=function(f,from,to,_,apply)
        revealStarts=revealStarts+1
        activeTweens[f]=function() apply(f,to) end
        apply(f,from)
    end,
}
local function FinishTweens()
    local pending=activeTweens;activeTweens={}
    for _,finish in pairs(pending) do finish() end
end
ns.Chrome={Sharp=noop,Icon=function(parent)return Frame(parent)end,Divider=function(parent)return Frame(parent)end}
ns.Widgets={PressFeedback=noop,ChoiceControl=function(parent)local f=Frame(parent);return f,Frame(f)end,OpenChoices=noop,
    CloseChoices=noop,ScrollBar=function(parent)local f=Frame(parent);f.Refresh=noop;return f end}
UIParent=Frame(nil);UIParent:SetSize(1440,900)
local main=Frame(UIParent)
ns.Window={frame=main,content=Frame(main)}
ns.Window.content:SetSize(960,620)
ns.Header={CreateCloseButton=function(parent)return Frame(parent)end}
UISpecialFrames={"OtherBefore","DuelsReimaginedWindow","OtherAfter"}
local registeredPages,deferredPages={},{}
ns.DiagnosticAudit={RegisterDeferredUIRoot=function(label)deferredPages[label]=true end,
    RegisterUIRoot=function(label,frame)registeredPages[label]=frame;deferredPages[label]=nil end}
ns.Diagnostics={Record=function(_,detail)error(detail)end}
local navigations=0
ns.Navigation={SelectKey=function(section,key)
    navigations=navigations+1
    if section=="profile" and key=="profile" then ns.CompetitiveUI.Show("profile") end
    return true
end}
ns.Client={Kind=function()return "retail" end}
ns.Group={ReadPlayerIdentity=function()return {guid="Player-1-LOCAL"}end}
assert(not P.IsActive() and P.Get().scope=="LOCAL")
assert(not P.Command("win"))
assert(P.Command("start") and P.IsActive())
assert(P.Get().personal.total==0)
assert(loadfile(base.."Core/Achievements.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/DuelistTitles.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/AchievementShowcase.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/DuelistCollections.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/PlayerShowcase.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/DuelistTitleUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/AchievementShowcaseUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/DuelistCollectionsUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/Challenges.lua"))("DuelsReimagined",ns)
GetServerTime=function()return 1764547200 end
assert(loadfile(base.."UI/ChallengesUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/PersonalRecords.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/Rivalries.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/ClassMatchups.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."Core/HistoryRecap.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/Narrative.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/RivalriesUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/ClassMatchupsUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/PersonalRecordsUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/HistoryRecapUI.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/HistoryScroll.lua"))("DuelsReimagined",ns)
ns.Motion.Duration=function()return .17 end
-- Instrument the real constructors; distinguish cold allocation from reuse.
local deferredCounts,deferredFrames={},{}
for _,name in ipairs({"PersonalRecordsUI","ChallengesUI","DuelistTitleUI","DuelistCollectionsUI"}) do
    local module=ns[name]
    local create=module.Create
    deferredCounts[name]=0;deferredFrames[name]=0
    module.Create=function(...)
        local before=#frames
        local frame=create(...)
        deferredCounts[name]=deferredCounts[name]+1
        deferredFrames[name]=deferredFrames[name]+#frames-before
        return frame
    end
end
local function DeferredTotal()
    local total=0
    for _,n in pairs(deferredFrames) do total=total+n end
    return total
end
assert(loadfile(base.."Core/CareerMilestones.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/CareerMilestonesUI.lua"))("DuelsReimagined",ns)
-- Load the real shared presentation dependency in production TOC order.
assert(loadfile(base.."Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile(base.."UI/RefreshQueue.lua"))("DuelsReimagined",ns)
GetLocale=function()return "enUS" end
assert(loadfile(base.."Core/Localization.lua"))("DuelsReimagined",ns)
-- Keep the existing frame fixture but load the real shared rank artist.
-- Its namespace is detached so other already-constructed fixture widgets
-- retain their original Style table and lightweight drawing methods.
local rankStyle=setmetatable({}, {__index=ns})
assert(loadfile(base.."UI/Style.lua"))("DuelsReimagined",rankStyle)
ns.Style.PaintRankArt=assert(rankStyle.Style.PaintRankArt)
ns.Style.PaintRankNameplate=assert(rankStyle.Style.PaintRankNameplate)
-- Follow the installed TOC: the actual shared panel provider owns Hall art.
assert(loadfile(base.."UI/InfoPanel.lua"))("DuelsReimagined",ns)
assert(type(ns.Style.InfoArt)=="function" and type(ns.Style.InformationPanel)=="function")
assert(loadfile(base.."UI/CompetitiveUI.lua"))("DuelsReimagined",ns)
local U=ns.CompetitiveUI
assert(loadfile(base.."UI/MyProfile.lua"))("DuelsReimagined",ns)
-- The actual UI controller supplies authoritative slots and division text
-- to the shared artist. No player data or rank requirements are changed.
do
    local prev=ns.Style.PaintRankArt
    local calls={}
    ns.Style.PaintRankArt=function(t,slot,compact,size)
        local ok=prev(t,slot,compact,size)
        assert(ok and type(t:GetTexture())=="string" and t.uv and t:IsShown(),"real rank artwork painted")
        calls[#calls+1]={slot=slot,compact=compact,size=size}
        return ok
    end
    local hero=U.CreateRankEmblem(ns.Window.content,150,true)
    local small=U.CreateRankEmblem(ns.Window.content,30,false)
    for i,name in ipairs({"Aspirant","Contender","Veteran","Duelist","Master"}) do
        hero.Paint({name=name,division=3,provisional=false})
        assert(calls[#calls].slot==i and not calls[#calls].compact)
        local tag
        for _,f in ipairs(frames) do if f.parent==hero and f.text=="III" then tag=f;break end end
        assert(tag and tag:IsShown() and tag.point[1]=="CENTER")
        small.Paint({name=name,division=3,provisional=false})
        assert(calls[#calls].slot==i and calls[#calls].compact)
    end
    hero.Paint({name="Grandmaster",provisional=false})
    assert(calls[#calls].slot==6)
    for _,f in ipairs(frames) do if f.parent==hero and f.text~=nil then assert(not f:IsShown(),"Grandmaster must have no division") end end
    hero.Paint(nil);assert(calls[#calls].slot==0)
    hero:Hide();small:Hide()
    ns.Style.PaintRankArt=prev
    print("S13 rank renderer: PASS (all tier slots, live divisions, compact display, Grandmaster and unranked)")
end
local count=#frames
assert(not DuelsReimaginedPlayerCard and not U.IsPlayerCardOpen(),"profile shell must not allocate at login")
assert(deferredPages["Competitive / Duelist Profile"])
assert(DeferredTotal()==0,"login must not allocate private profile tabs")
U.ClosePlayerCard();U.CloseTournamentPlayerCard();U.RefreshPlayerShowcase();U.Refresh()
assert(#frames==count and not DuelsReimaginedPlayerCard,"closed profile operations must not allocate")
U.Show("overview")
local function HasText(t)
    for _,f in ipairs(frames) do if f.text==t and f:IsVisible() then return true end end
end
assert(HasText("0 / 5 placement matches"))
assert(HasText("Rematches may count less"))
do
    -- The real page and real queue share one owner. Only timer/frames are mocks.
    local savedTimer,savedCombat=C_Timer,InCombatLockdown
    local scheduled={}
    InCombatLockdown=function()return false end
    C_Timer={NewTimer=function(delay,fn)
        assert(delay==0)
        local t={fn=fn};function t:Cancel()self.cancelled=true end
        scheduled[#scheduled+1]=t;return t
    end}
    U.RequestRefresh();U.RequestRefresh()
    assert(#scheduled==1 and U.dataDirty,"one pending refresh")
    scheduled[1].fn();assert(not U.dataDirty,"visible page repainted")
    U.RequestRefresh();assert(#scheduled==2 and U.dataDirty)
    U.Show(nil);assert(scheduled[2].cancelled,"hidden page cancels queued repaint")
    scheduled[2].fn();assert(U.dataDirty,"obsolete callback must not consume dirty state")
    U.Show("overview");assert(not U.dataDirty and HasText("0 / 5 placement matches"))
    local hall=assert(registeredPages["Competitive / The Hall"])
    local render=hall.Render;local paints=0
    hall.Render=function(...)paints=paints+1;return render(...)end
    for _=1,100 do hall.scripts.OnSizeChanged(hall) end
    assert(#scheduled==3 and paints==0,"resize burst must queue one layout")
    scheduled[3].fn();assert(paints==1)
    hall.scripts.OnSizeChanged(hall)
    U.Show(nil);assert(scheduled[4].cancelled)
    scheduled[4].fn();assert(paints==1,"hidden resize must not repaint")
    U.Show("overview");assert(paints==2)
    hall.Render=render
    C_Timer,InCombatLockdown=savedTimer,savedCombat
    print("H27 competitive real-page mock: PASS (batch, hide, stale callback, fresh reopen)")
end
do
    local hall=assert(registeredPages["Competitive / The Hall"])
    local placement,season,stats,recent,ladder
    for _,f in ipairs(frames) do
        if f:IsVisible() then
            if f.text=="0 / 5 placement matches" then placement=f.parent
            elseif f.text=="Season Overview" then season=f.parent
            elseif f.text=="Dueling Statistics" then stats=f.parent
            elseif f.text=="Recent Duels" then recent=f.parent
            elseif f.text=="Rank Progression" then ladder=f.parent end
        end
    end
    local hero=assert(placement).parent
    assert(season and stats and recent and ladder and hero~=stats,"rank and stats must have independent surfaces")
    local savedW,savedH=hall:GetWidth(),hall:GetHeight()
    for _,size in ipairs({{1118,606},{760,490},{1240,670}}) do
        hall:SetSize(size[1],size[2]);U.Refresh()
        assert(hero.w>stats.w and hero.h>stats.h and hero.h>=110,"rank must dominate the first row")
        assert(season.point[4]==0 and season.point[4]+season.w<hero.point[4],"season card belongs on the left")
        assert(stats.point[4]>hero.point[4]+hero.w,"stats card belongs on the right")
        assert(-recent.point[5]>-hero.point[5]+hero.h,"recent duels belongs below the hero")
        assert(ladder.point[4]>recent.point[4]+recent.w and ladder.point[5]==recent.point[5])
        assert(-ladder.point[5]+ladder.h<=size[2]+.01)
        assert(placement.point[4]>=0 and placement.point[4]+placement.w<=hero.w and -placement.point[5]+placement.h<=hero.h)
    end
    hall:SetSize(savedW,savedH);U.Refresh()
    assert(#frames==count,"Hall hierarchy resize must reuse existing surfaces")
    print("S13 Hall hierarchy: PASS (dominant rank, independent stats, responsive layout, pooled refresh)")
end
local function VisiblePlacementFills()
    local n=0
    for _,f in ipairs(frames) do
        local texture=f:GetTexture()
        if type(texture)=="string" and texture:find("DuelPlacementEffects.png",1,true) and f:IsVisible() then n=n+1 end
    end
    return n
end
assert(VisiblePlacementFills()==0)
for i=1,5 do
    assert(P.Command(i==2 and "loss" or "win"))
    assert(#P.Get().matches==i)
    if i<5 then
        assert(HasText(i.." / 5 placement matches") and VisiblePlacementFills()==i)
        U.Refresh();assert(VisiblePlacementFills()==i,"refresh changed credited sockets")
    end
end
assert(VisiblePlacementFills()==0 and HasText("Rating"),"qualified rank replaces placement tracker")
assert(not HasText("5 / 5 placement matches"))
assert(not P.Command("win 21") and #P.Get().matches==5)
-- The history viewport now allocates its reusable rows only on first use.
U.Show("history")
local historyWarmCount=#frames
assert(historyWarmCount>count and not DuelsReimaginedPlayerCard,"first history visit warms rows, not profile")
U.Show("overview");U.Show("history");assert(#frames==historyWarmCount,"second history visit reuses warmed viewport")
count=historyWarmCount
for _,key in ipairs({"overview","standings","history","standings","overview"}) do
    U.Show(key);U.Refresh();U.SetPageScroll(key,3)
end
U.Show("standings");U.SetPageScroll("standings",3)
local before=U.GetPageScroll("standings")
local d=P.Get()
local row=d.view.Leaderboard(d.current,0,5,"","rating").rows[1]
assert(#frames==count and not DuelsReimaginedPlayerCard,"Hall navigation must not allocate profile")
assert(U.OpenPlayerCard(d.matches[1].peer))
local shellCount=#frames-count
assert(shellCount>0 and DuelsReimaginedPlayerCard and registeredPages["Competitive / Duelist Profile"] and not deferredPages["Competitive / Duelist Profile"])
local profileCard=DuelsReimaginedPlayerCard
assert(profileCard:GetWidth()==1136 and profileCard:GetHeight()==724,"approved profile shell dimensions")
do
    -- Count actual Lua closure captures in the real renderer, not source
    -- tokens. Mock frames expose the page's original Render function.
    local renderer
    for _,f in ipairs(frames) do
        if f:GetParent()==profileCard and type(rawget(f,"Render"))=="function" then
            assert(not renderer,"multiple profile page renderers")
            renderer=rawget(f,"Render")
        end
    end
    assert(renderer,"profile renderer missing")
    local captures=0
    while debug.getupvalue(renderer,captures+1) do captures=captures+1 end
    assert(captures<=40,"profile renderer exceeds 40-upvalue budget: "..captures)
    print("Profile renderer headroom: "..captures.." / 60 upvalues")
end
assert(U.IsPlayerCardOpen() and navigations==0 and U.GetPageScroll("standings")==before)
assert(table.concat(UISpecialFrames,",")=="OtherBefore,OtherAfter,DuelsReimaginedPlayerCard")
U.OpenPlayerCard(d.matches[1].peer);U.Refresh()
assert(U.IsPlayerCardOpen() and navigations==0)
do
    local page=assert(registeredPages["Competitive / Duelist Profile"])
    local savedTimer,savedCombat=C_Timer,InCombatLockdown
    local scheduled={}
    InCombatLockdown=function()return false end
    C_Timer={NewTimer=function(delay,fn)
        assert(delay==0)
        local t={fn=fn};function t:Cancel()self.cancelled=true end
        scheduled[#scheduled+1]=t;return t
    end}
    local render=page.Render;local paints=0
    page.Render=function(...)paints=paints+1;return render(...)end
    for _=1,100 do page.scripts.OnSizeChanged(page) end
    assert(#scheduled==1 and paints==0)
    scheduled[1].fn();assert(paints==1)
    page.scripts.OnSizeChanged(page)
    U.ClosePlayerCard();assert(scheduled[2].cancelled)
    scheduled[2].fn();assert(paints==1)
    page.Render=render
    C_Timer,InCombatLockdown=savedTimer,savedCombat
    assert(U.OpenPlayerCard(d.matches[1].peer))
    for _,f in ipairs(frames) do
        assert(f.text~="Competitive Opponents" and f.text~="No competitive opponents recorded",
            "unused legacy panel must not allocate")
    end
    print("Profile layout: PASS (100 resize events, one paint, hide cancellation, no dead panel)")
end
do
    local profilePage=assert(registeredPages["Competitive / Duelist Profile"])
    local name,rank,graph,showcaseTitle
    for _,f in ipairs(frames) do
        if f:IsVisible() then
            if f.text=="Rating status" then rank=f
            elseif f.text=="Rating Progression" or (type(f.text)=="string" and f.text:find("Rating Progression",1,true)==1) then graph=f
            elseif f.text=="Achievement Showcase" then showcaseTitle=f end
        end
    end
    assert(rank and graph and showcaseTitle,"overview's live sections")
    assert(rank.parent:GetParent()==profilePage and graph.parent:GetParent()==profilePage)
    assert(-graph.parent.point[5]>=-rank.parent.point[5]+rank.parent.h)
    assert(-showcaseTitle.parent.point[5]>=-graph.parent.point[5]+graph.parent.h)
    assert(-showcaseTitle.parent.point[5]+showcaseTitle.parent.h<profilePage:GetHeight())
    print("S13 Profile overview geometry: PASS (native rank, graph, showcase and footer)")
end
local function ClickVisible(label)
    for _,f in ipairs(frames) do
        if f:IsVisible() and type(f.label)=="table" and f.label:GetText()==label and f.scripts.OnClick then f.scripts.OnClick();return true end
    end
end
assert(DeferredTotal()==0 and #frames==count+shellCount,"opening Overview must not allocate private tabs")
assert(U.OpenPlayerCard(d.matches[1].peer))
assert(not ClickVisible("Titles") and not ClickVisible("Collections") and not ClickVisible("Challenges"))
local beforeTogether=#frames
assert(ClickVisible("Statistics") and DeferredTotal()==0,"remote statistics must not allocate private tabs")
assert(HasText("Your History Together") and HasText("Your local duel history is unavailable."),"simulated data is not real shared history")
shellCount=shellCount+(#frames-beforeTogether)
U.ClosePlayerCard()
assert(U.OpenTournamentPlayerCard({name="Test entrant"},"Test event","SIMULATED"))
assert(DeferredTotal()==0)
U.CloseTournamentPlayerCard()
U.ClosePlayerCard();U.Show("history")
local historyRow
for _,f in ipairs(frames) do
    if f:IsVisible() and f.item and f.item.id==d.matches[1].id and f.profileHit and f.scripts.OnClick then historyRow=f;break end
end
assert(historyRow)
historyRow.scripts.OnClick();FinishTweens();assert(HasText("Rating change") and HasText("Latest 5 encounters") and HasText("Rivalry unavailable"),"simulated recap cannot claim a real local rivalry")
-- Row pool can recycle after reveal; locate the selected row again.
local function SelectedHistoryRow()
    for _,f in ipairs(frames) do
        if f:IsVisible() and f.item and f.item.id==d.matches[1].id and f.profileHit and f.scripts.OnClick then return f end
    end
end
assert(SelectedHistoryRow()).scripts.OnClick();FinishTweens();assert(not HasText("Latest 5 encounters"))
assert(SelectedHistoryRow()).scripts.OnClick();FinishTweens()
assert(HasText("Rivalry unavailable") and not HasText("View Rivalry") and not U.IsPlayerCardOpen())
-- Direct rivalry navigation was independently exercised above. Do not
-- authorize a real-history link solely from this simulated fixture.
U.ClosePlayerCard();U.Show("standings");U.OpenPlayerCard(d.matches[1].peer)
assert(table.concat(UISpecialFrames,",")=="OtherBefore,OtherAfter,DuelsReimaginedPlayerCard")
U.ClosePlayerCard()
assert(not U.IsPlayerCardOpen() and U.GetPageScroll("standings")==before)
assert(table.concat(UISpecialFrames,",")=="OtherBefore,DuelsReimaginedWindow,OtherAfter")
U.OpenPlayerCard(d.matches[1].peer);main:Hide()
assert(not U.IsPlayerCardOpen() and table.concat(UISpecialFrames,",")=="OtherBefore,DuelsReimaginedWindow,OtherAfter")
main:Show()
U.Show("overview")
assert(P.Command("reset") and #P.Get().matches==0 and HasText("0 / 5 placement matches"))
assert(P.Command("stop") and not P.IsActive() and P.Get().scope=="LOCAL")
assert(HasText("Duel Level unavailable") and not HasText("0 / 5 placement matches"))
-- This mock never loads the live SavedVariables roots. Preserve the
-- unavailable-data label instead of claiming a successfully read empty store.
assert(P.Get().storageReason and HasText("Local history unavailable"))
assert(P.Get().current==0 and #P.Get().matches==0)
-- Exercise the new main-window personal route with detached offline fixture
-- observations. This scope override exists ONLY in this external mock harness;
-- no SavedVariables or installed simulation paths are created.
local realLocal=P.Local
do
    U.Show("standings");U.Refresh()
    assert(HasText("Leaderboard unavailable"))
    local sample=realLocal()
    sample.storageReason=nil;sample.peerReason="season_unavailable"
    P.Local=function()
        local snapshot={}
        for key,value in pairs(sample) do snapshot[key]=value end
        return snapshot
    end
    U.Refresh();assert(HasText("No active season"))
    local known,seen=0,nil
    sample.view.Leaderboard=function(season)
        seen=season;return {rows={},total=0,knownRanked=known}
    end
    sample.current=1;sample.peerReason="no_evidence"
    sample.duelLevel=ns.PersonalHistory.ProjectDuelLevel(850)
    U.Refresh();assert(HasText("No players have placed yet.\n\nRanked unlocks at Duel Level 3"))
    sample.duelLevel=ns.PersonalHistory.ProjectDuelLevel(2700)
    sample.view.ProfileSummary=function()return {credit=16,rivalCount=1} end
    U.Refresh();assert(HasText("No players have placed yet.\n\n4 / 5 placement matches\nRematches may count less"))
    known=3;U.Refresh();assert(HasText("No matching active players\n\nTry All players to include older results."))
    known=0;sample.current=2;U.Refresh()
    assert(seen==2 and HasText("Based on shared Ranked results. Other players may see different standings."))
    P.Local=realLocal;U.Show("overview");U.Refresh()
end
local levelXP=850
P.Local=function()
    local copy={}
    for key,value in pairs(d)do copy[key]=value end
    copy.duelLevel=ns.PersonalHistory.ProjectDuelLevel(levelXP)
    copy.scope="LOCAL";copy.rankEligible=false;copy.storageReason=nil;copy.recordingDisabled=false
    return copy
end
U.Refresh()
assert(HasText("Duel Level 2") and HasText("350 / 1,500 XP") and HasText("Ranked unlocks at Duel Level 3"))
assert(not HasText("0 / 5 placement matches"))
levelXP=2700;U.Refresh()
assert(HasText("Duel Level 3") and HasText("700 / 1,750 XP") and not HasText("Ranked unlocks at Duel Level 3"))
levelXP=850;U.Refresh()
assert(U.OpenRivalry(d.matches[1].peer),"direct rivalry must work on a cold Statistics tab")
assert(deferredCounts.PersonalRecordsUI==1 and deferredFrames.PersonalRecordsUI>0)
assert(HasText("Head-to-Head: "..d.matches[1].identity.fullName))
assert(U.OpenMyProfile() and HasText("Duel Level 2") and HasText("350 / 1,500 XP"))
local modelCalls={awards=0,titles=0,collections=0}
for _,entry in ipairs({{ns.Achievements,"Current","awards"},{ns.DuelistTitles,"Model","titles"},{ns.DuelistCollections,"Model","collections"}}) do
    local owner,key,label=entry[1],entry[2],entry[3]
    local original=owner[key]
    owner[key]=function(...)modelCalls[label]=modelCalls[label]+1;return original(...)end
end
assert(ClickVisible("Statistics"))
assert(modelCalls.awards==0 and modelCalls.titles==0 and modelCalls.collections==0,"records must not evaluate hidden cosmetics")
assert(HasText("Performance Insights") and HasText("Win Rate Progression") and HasText("Last 20 duels"))
local function InsightLabel(label)
    for _,f in ipairs(frames) do
        if f:IsVisible() and f:GetText()==label then return f end
    end
end
local chart=assert(InsightLabel("Win Rate Progression")).parent
local left=assert(InsightLabel("Strongest matchup")).parent
local right=assert(InsightLabel("Most challenging matchup")).parent
-- The first strongest matchup in allocation order belongs to the existing
-- table; locate the highlight belonging to the insights container instead.
for _,f in ipairs(frames)do
    if f:IsVisible() and f:GetText()=="Strongest matchup" and f.parent.parent==chart.parent then left=f.parent end
end
assert(chart.parent==left.parent and chart.parent==right.parent)
assert(chart:GetWidth()>left:GetWidth()*2 and chart:GetWidth()>right:GetWidth()*2)
assert(chart:GetHeight()==left:GetHeight() and chart:GetHeight()==right:GetHeight())
assert(HasText("No progression recorded") and HasText("100%") and HasText("0%"))

assert(HasText("Personal Records") and HasText("Greatest Rival") and not HasText("Recent Encounters"))
assert(HasText("Class Matchups") and HasText("Strongest matchup") and HasText("Weakest matchup") and HasText("Evoker"))
local statsScroll
for _,f in ipairs(frames) do if f.scrollChild and f:IsVisible() then statsScroll=f;break end end
assert(statsScroll and statsScroll.scrollOffset==0)
assert(ClickVisible("Rivalries") and statsScroll.scrollOffset>0)
do
    local rows={}
    for _,r in ipairs(frames) do
        if r:IsVisible() and r.selectedMark and r.hit and r.item and r.arrow then rows[#rows+1]=r end
    end
    assert(#rows>=2 and rows[1].arrow.glyph=="FoldDown" and not HasText("Recent Encounters"))
    local height=statsScroll.scrollChild:GetHeight()
    rows[1].hit.scripts.OnClick()
    assert(rows[1].arrow.glyph=="FoldUp" and HasText("Recent Encounters") and statsScroll.scrollChild:GetHeight()>height)
    assert(HasText("Head-to-Head: "..rows[1].item.identity.fullName))
    assert(HasText("1 win") and not HasText("1 wins") and not HasText("1 losses"))
    rows[2].hit.scripts.OnClick()
    assert(rows[1].arrow.glyph=="FoldDown" and rows[2].arrow.glyph=="FoldUp")
    assert(HasText("Head-to-Head: "..rows[2].item.identity.fullName))
    rows[2].hit.scripts.OnClick()
    assert(not HasText("Recent Encounters") and statsScroll.scrollChild:GetHeight()==height)
    -- The ordinary, unranked rival has local history but no season summary.
    local previous=P.Local
    local unranked=P.Build("retail",{{outcome="lost",mode="unranked",opponent=1}})
    local id=unranked.matches[1].peer
    assert(not unranked.view.ProfileSummary(id,1))
    unranked.scope="LOCAL"
    P.Local=function()return unranked end
    U.Refresh()
    assert(rows[1].item.id==id and not HasText("Recent Encounters"))
    rows[1].hit.scripts.OnClick()
    assert(HasText("1 loss") and not HasText("1 losses") and not HasText("Profile unavailable"))
    assert(not U.IsPlayerCardOpen() and ClickVisible("View Profile") and U.IsPlayerCardOpen())
    U.ClosePlayerCard()
    P.Local=previous
    U.Refresh()
end
assert(ClickVisible("Overview") and not statsScroll:IsVisible())
assert(ClickVisible("Statistics") and statsScroll:IsVisible() and not HasText("Recent Encounters"))
assert(ClickVisible("Overview"))
assert(modelCalls.awards>0 and modelCalls.titles>0 and modelCalls.collections>0,"Overview still projects equipped cosmetics")
local beforeCareer=modelCalls.collections
assert(ClickVisible("Career") and modelCalls.collections==beforeCareer,"Career must not evaluate hidden collections")
assert(not U.IsPlayerCardOpen(),"personal page never opens the opponent shell")
assert(U.OpenMyProfile() and HasText("Achievement Highlights") and HasText("Recent Activity"))
assert(HasText("Personal Records") and HasText("Longest Winning Streak"))
P.Local=realLocal
U.Show("overview");U.Refresh()
assert(U.OpenMyProfile() and not U.IsPlayerCardOpen() and HasText("Achievement Highlights"))
assert(HasText("Local history unavailable"))
local beforeChallenges={awards=modelCalls.awards,titles=modelCalls.titles,collections=modelCalls.collections}
assert(ClickVisible("Challenges"))
for key,n in pairs(beforeChallenges) do assert(modelCalls[key]==n,"Challenges must not evaluate hidden "..key) end
assert(HasText("Daily Challenges") and HasText("Weekly Challenges"))
assert(deferredCounts.ChallengesUI==1 and deferredFrames.ChallengesUI>0)
assert(deferredCounts.DuelistTitleUI==0 and deferredCounts.DuelistCollectionsUI==0)
assert(HasText("Duel recording is not active") or HasText("Challenge progress unavailable"))
assert(U.OpenMyProfile() and HasText("Empty") and HasText("Achievement Highlights"))
assert(not U.IsPlayerCardOpen())
assert(U.OpenMyTitles() and HasText("0 / 42") and HasText("The Challenger") and HasText("Locked"))
assert(HasText("Complete your first duel."))
assert(deferredCounts.DuelistTitleUI==1 and deferredFrames.DuelistTitleUI>0 and deferredCounts.DuelistCollectionsUI==0)
assert(U.OpenMyCollections() and HasText("Duelist Collections") and HasText("Collected: 7 / 81"))
assert(HasText("Classic Bronze") and HasText("Faction Pride (Auto)"))
assert(deferredCounts.DuelistCollectionsUI==1 and deferredFrames.DuelistCollectionsUI>0)
assert(ClickVisible("Achievements"))
U.Show(nil)
local warmed=#frames
for i=1,3 do
    assert(U.OpenMyProfile())
    for _,tab in ipairs({"Statistics","Challenges","Customization","Titles","Collections","Achievements","Overview"}) do
        assert(ClickVisible(tab));U.Refresh()
    end
    U.Show(nil)
    assert(#frames==warmed,"reopened profile tabs must reuse frames")
end
for name,n in pairs(deferredCounts) do assert(n==1,name.." must construct exactly once") end
assert(DuelsReimaginedPlayerCard==profileCard,"all opponent openings reuse one shell")
assert(not U.IsPlayerCardOpen())
print("Personal profile route: PASS (normal page, visible-only cosmetic projections, direct rivalry and customization, empty states and reuse)")
-- Inject a received, explicitly peer-reported test receipt. No delivery or
-- actual unlock is asserted. Keep the existing shell and private tabs isolated.
local oldTimer=C_Timer
local receipt,subscriber,expiry
local cachedReceipt
local testPeer,testState,requests=nil,"off",0
local function TestSnapshot()
    return {profile=receipt,remaining=receipt and 30 or nil,peer=testPeer,enabled=testPeer~=nil,
        state=testState,waitRemaining=testState=="checking" and 8 or nil}
end
C_Timer={NewTimer=function(_,fn)
    expiry={fire=fn,cancelled=false,Cancel=function(self)self.cancelled=true end};return expiry
end}
-- Use the shipped pure rank and receipt helpers, not a second mock policy.
local helpersNS={SeasonRules=ns.SeasonRules,Client=ns.Client,Group=ns.Group,
    Communication={Subscribe=noop},OpponentDiscovery={NormalizeSender=function(s)return s:lower()end}}
local oldCreate=CreateFrame
CreateFrame=function()return {RegisterEvent=noop,SetScript=noop}end
assert(loadfile(base.."Core/PublicProfile.lua"))("DuelsReimagined",helpersNS)
CreateFrame=oldCreate
ns.PublicProfile={
    ValidReceipt=helpersNS.PublicProfile.ValidReceipt,DisplayRank=helpersNS.PublicProfile.DisplayRank,
    Snapshot=TestSnapshot,
    HasReceipt=function(id)return receipt~=nil and receipt.peer.guid==id end,
    HasCached=function(id)return cachedReceipt~=nil and cachedReceipt.peer.guid==id end,
    Cached=function(id)
        if cachedReceipt and (not id or cachedReceipt.peer.guid==id) then
            return {profile=cachedReceipt,cached=true,remaining=180,age=120}
        end
    end,
    CanRequest=function(id)return testPeer~=nil and testPeer.guid==id end,
    RequestFor=function(id)
        assert(testPeer and id==testPeer.guid)
        if testState~="checking" then requests=requests+1;testState="checking" end
        if subscriber then subscriber(TestSnapshot()) end
        return true
    end,
    Subscribe=function(fn)subscriber=fn;return function()subscriber=nil end end,
}
assert(not U.OpenPrivateProfile())
receipt={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer={guid="Player-1-REMOTE",route="Remote-Realm"},
    appearance={title="first",background="bronze",border="bronze",effect="none",pins={"first","begin"}}}
local savedCount=#frames
receipt.scope="PRIVATE_TEST";assert(not U.OpenPrivateProfile(),"legacy receipt must not open production card")
receipt.scope="PUBLIC_PROFILE"
assert(U.CanOpenPlayerCard("Player-1-REMOTE") and not U.CanOpenPlayerCard("Player-1-OTHER"))
assert(not U.OpenPrivateProfile("Player-1-OTHER") and not U.OpenPlayerCard("Player-1-OTHER"))
assert(not U.IsPlayerCardOpen() and #frames==savedCount,"unmatched receipt must not open or allocate")
main:Hide()
assert(U.OpenContextProfile("Player-1-REMOTE") and U.IsPlayerCardOpen() and DuelsReimaginedPlayerCard==profileCard and not main:IsShown(),"context route must not open main")
main:Show()
assert(HasText("Profile at time of inspection") and not HasText("SHARED PROFILE • PEER REPORTED") and HasText("Remote-Realm"))
assert(HasText("First Blood") and HasText("The Beginning") and HasText("Rating unavailable"))
assert(expiry==nil,"received view must not schedule an expiry timer")
assert(ClickVisible("Statistics") and HasText("Your History Together") and HasText("Player Statistics") and HasText("No totals shared"))
assert(HasText("Detailed records not shared or unavailable.") and not HasText("60.0%"),"legacy profile must not invent records")
assert(not ClickVisible("Titles") and not ClickVisible("Edit Showcase"))
assert(ClickVisible("Overview"))
assert(#frames==savedCount,"remote preview should reuse the existing shell")
U.Refresh();assert(U.IsPlayerCardOpen())
receipt=nil;subscriber({});assert(U.IsPlayerCardOpen() and subscriber and not expiry)
assert(HasText("Remote-Realm"),"expired receipt preserves the open snapshot")
U.ClosePlayerCard();assert(not U.IsPlayerCardOpen() and subscriber==nil)
receipt={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer={guid="Player-1-REMOTE",route="Remote-Realm"},appearance={background="bronze",border="bronze",effect="none",pins={}},stats={wins=36,losses=24,unknown=0,total=60,winRate=.6,details={signedStreak=-2,bestStreak=4,worstStreak=3,averageDuration=72,fastest=18,longest=120,dailyWins=6,dailyDuels=9,rival=4,days=3}}}
assert(U.OpenPrivateProfile() and ClickVisible("Statistics") and HasText("Player Statistics") and HasText("Peer-reported totals • Not verified") and HasText("60.0%"))
assert(HasText("Personal Records") and HasText("2L") and HasText("18.0s") and HasText("1m 12s") and HasText("2m 00s"),"expanded statistics must render received values")
assert(HasText("Your History Together") and HasText("Peer-reported retained duels • Countdown included • UTC days"))
assert(not ClickVisible("Collections") and not ClickVisible("Titles") and not ClickVisible("Edit Showcase"))
assert(#frames==savedCount,"expanded details must reuse the warmed opponent statistics pane")
assert(not expiry and U.IsPlayerCardOpen())
U.ClosePlayerCard();assert(subscriber==nil)
receipt.unranked=true
assert(U.OpenPrivateProfile());assert(HasText("Unranked") and HasText("No active rating"))
assert(U.OpenMyProfile())
assert(U.IsPlayerCardOpen() and subscriber~=nil and not expiry and HasText("Profile at time of inspection"))
assert(HasText("Achievement Highlights"),"both independent presentations must remain visible")
main:Hide();assert(U.IsPlayerCardOpen(),"real opponent card is independent")
U.ClosePlayerCard();U.Show(nil);main:Show()
assert(subscriber==nil and not expiry)
-- Even an identical GUID in a simulated tournament is not a real peer.
local entrant={guid="Player-1-REMOTE",name="Test entrant"}
assert(U.OpenTournamentPlayerCard(entrant,"Local tournament","SIMULATED"))
assert(HasText("Test entrant") and not HasText("SHARED PROFILE • PEER REPORTED") and subscriber==nil)
U.CloseTournamentPlayerCard();assert(not U.IsPlayerCardOpen())
assert(U.OpenTournamentPlayerCard({guid="Player-1-OTHER",name="Other entrant"},"Tournament","TOURNAMENT"))
assert(HasText("Other entrant") and not HasText("SHARED PROFILE • PEER REPORTED") and subscriber==nil)
U.CloseTournamentPlayerCard()
assert(U.OpenTournamentPlayerCard(entrant,"Tournament","TOURNAMENT"))
assert(HasText("Remote-Realm") and HasText("Profile at time of inspection"))
U.CloseTournamentPlayerCard();assert(not U.IsPlayerCardOpen() and subscriber==nil and not expiry)
assert(P.Command("start"))
assert(not U.OpenPlayerCard("Player-1-REMOTE") and not U.OpenPrivateProfile())
assert(P.Command("stop"))
assert(#frames==savedCount,"list routes must reuse existing profile frames")
receipt=nil;testPeer={guid="Player-1-REMOTE",route="Remote-Realm"};testState="ready"
assert(U.CanOpenPlayerCard(testPeer.guid) and requests==0,"list eligibility does not send")
assert(U.OpenPlayerCard(testPeer.guid) and HasText("Requesting profile...") and requests==1)
assert(U.OpenPlayerCard(testPeer.guid) and requests==1,"repeat click reuses request")
assert(not ClickVisible("Statistics"))
local oldExpiry=expiry
U.ClosePlayerCard();assert(subscriber==nil and oldExpiry.cancelled)
receipt={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer=testPeer,appearance={background="bronze",border="bronze",effect="none",pins={}}}
testState="received";oldExpiry.fire();assert(not U.IsPlayerCardOpen(),"late timer cannot reopen closed window")
assert(U.OpenPlayerCard(testPeer.guid) and requests==1 and HasText("Profile at time of inspection"))
U.ClosePlayerCard()
receipt=nil;testState="ready"
assert(U.OpenPlayerCard(testPeer.guid) and requests==2)
testState="no_reply";expiry.fire()
assert(U.IsPlayerCardOpen() and HasText("Profile unavailable") and not HasText("Not shared"))
U.ClosePlayerCard()
testState="ready"
assert(U.OpenTournamentPlayerCard({guid=testPeer.guid,name="Test entrant"},"Tournament","TOURNAMENT"))
assert(requests==3 and HasText("Requesting profile..."))
receipt={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer=testPeer,appearance={background="bronze",border="bronze",effect="none",pins={"first"}}}
testState="received";subscriber(TestSnapshot())
assert(U.IsPlayerCardOpen() and HasText("First Blood") and HasText("Profile at time of inspection"))
U.CloseTournamentPlayerCard();assert(subscriber==nil and expiry.cancelled and not U.IsPlayerCardOpen())
receipt=nil;testState="ready"
assert(U.OpenPlayerCard(testPeer.guid) and requests==4)
testPeer=nil;testState="off";subscriber(TestSnapshot());assert(not U.IsPlayerCardOpen())
assert(#frames==savedCount,"loading and unavailable views reuse existing details pane")
-- Previously received appearance is display-only, not an observed online
-- state, and may be reopened without a target or active viewing session.
cachedReceipt={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer={guid="Player-1-REMOTE",route="Remote-Realm"},
    appearance={background="bronze",border="bronze",effect="none",pins={"first"}}}
local oldShowcaseRace=ns.PlayerShowcase.Race
ns.PlayerShowcase.Race=function(id,scope)
    assert(scope~="LOCAL","cached profile must not consult live model identity")
    return oldShowcaseRace(id,scope)
end
assert(U.CanOpenPlayerCard("Player-1-REMOTE") and not U.CanOpenPlayerCard("Player-1-OTHER"))
assert(U.OpenPlayerCard("Player-1-REMOTE") and HasText("Last received profile") and HasText("First Blood") and requests==4)
assert(ClickVisible("Statistics") and HasText("Your History Together") and not ClickVisible("Edit Showcase"))
assert(ClickVisible("Overview"))
assert(not U.OpenCachedProfile("Player-1-OTHER"))
U.ClosePlayerCard();assert(subscriber==nil and expiry.cancelled)
assert(U.OpenCachedProfile());cachedReceipt=nil;subscriber(TestSnapshot());assert(U.IsPlayerCardOpen() and HasText("First Blood"))
U.ClosePlayerCard();assert(subscriber==nil)
cachedReceipt={scope="PUBLIC_PROFILE",source="PEER_REPORTED",peer={guid="Player-1-REMOTE",route="Remote-Realm"},
    appearance={background="bronze",border="bronze",effect="none",pins={"first"}}}
testPeer=cachedReceipt.peer;testState="ready"
assert(U.OpenPlayerCard(testPeer.guid) and requests==5 and HasText("Requesting profile..."))
testState="no_reply";expiry.fire()
assert(HasText("Last received profile") and HasText("First Blood"),"failed refresh falls back to cache")
U.ClosePlayerCard()
testPeer=nil;testState="off"
assert(U.OpenCachedProfile());expiry.fire();assert(U.IsPlayerCardOpen() and HasText("First Blood"),"old request timer cannot close cached view")
profileCard.scripts.OnEvent(profileCard,"PLAYER_REGEN_DISABLED")
assert(not U.IsPlayerCardOpen() and subscriber==nil,"combat closes standalone profile")
ns.PlayerShowcase.Race=oldShowcaseRace
assert(#frames==savedCount,"cached preview reuses profile shell")
U.ClosePlayerCard()
do
    local observed={guid="Player-2-PARTY",fullName="Friend-SecondRealm"}
    local sent=0
    ns.PublicProfile.CanRequest=function(id,known)return known==observed and observed.guid==id end
    ns.PublicProfile.RequestFor=function(id,known)
        assert(id==observed.guid and known==observed)
        sent=sent+1;testPeer={guid=id,route=known.fullName};testState="checking";return true
    end
    assert(U.OpenContextProfile(observed.guid,observed) and HasText("Friend-SecondRealm") and sent==1)
    U.ClosePlayerCard()
    assert(not subscriber and expiry.cancelled and not U.IsPlayerCardOpen())
    assert(not U.OpenContextProfile("Player-2-CHANGED",observed) and sent==1)
    testPeer=nil;testState="off"
end
ns.PublicProfile=nil;C_Timer=oldTimer
print("Private profile cache preview: PASS (offline lookup, expired/cleared receipt, no live model, failed refresh, reuse)")
print("Automatic private profile request: PASS (one click, no render send, timeout, late close, tournament and target cleanup)")
-- Native menu adapter: no profile work while generating the menu; only a
-- fresh exact GUID can reach the same existing context-card route.
do
    local savedMenu,savedGroup,savedClient,savedCombat,savedChat,savedSecret=Menu,ns.Group,ns.Client,InCombatLockdown,DEFAULT_CHAT_FRAME,issecretvalue
    local callbacks,opens,messages={}, {}, {}
    local supported,combat,editing,simulated=true,false,false,false
    local target="Player-1-REMOTE"
    local secret={}
    local fake={
        Client={IsSupported=function()return supported end},
        Group={ReadPlayerIdentity=function(unit)
            if unit=="target" then return {guid=target} end
            if unit=="party1" then return {guid="Player-1-PARTY",fullName="Friend-SecondRealm"} end
        end},
        EditMode={IsActive=function()return editing end},
        CompetitivePreview={IsActive=function()return simulated end},
        CompetitiveUI={OpenContextProfile=function(id)opens[#opens+1]=id;return id=="Player-1-REMOTE" end},
    }
    Menu={ModifyMenu=function(tag,fn)assert(not callbacks[tag]);callbacks[tag]=fn end}
    InCombatLockdown=function()return combat end
    issecretvalue=function(v)return v==secret end
    DEFAULT_CHAT_FRAME={AddMessage=function(_,message)messages[#messages+1]=message end}
    local menuBefore=#frames
    assert(loadfile(base.."UI/ProfileMenu.lua"))("DuelsReimagined",fake)
    assert(#frames==menuBefore+1 and type(frames[#frames].scripts.OnEvent)=="function",
        "native profile menu owns exactly one login frame")
    local menuWarmed=#frames
    fake.ProfileMenu.Register();fake.ProfileMenu.Register()
    local function Build(tag,context)
        local entry
        callbacks["MENU_UNIT_"..tag](nil,{CreateButton=function(_,text,fn)
            assert(not entry and text=="View Duelist Profile");entry=fn
        end},context)
        return entry
    end
    local click=assert(Build("PLAYER",{unit="target",guid=target}))
    assert(#opens==0);click();assert(#opens==1 and opens[1]==target)
    click=assert(Build("ENEMY_PLAYER",{unit="target"}));target="Player-1-OTHER"
    click();assert(#opens==1 and #messages==1)
    target="Player-1-REMOTE"
    assert(not Build("PLAYER",{unit="target",guid="Player-1-OTHER"}))
    assert(not Build("PLAYER",{unit="target",guid=secret}))
    assert(not Build("FRIEND",{name="Remote"}))
    assert(not Build("PLAYER",{unit=secret}))
    assert(not Build("PLAYER",{unit="npc"}))
    assert(not Build("GUILD",{guid="Creature-1-ABC"}))
    click=assert(Build("GUILD",{guid="Player-1-OTHER"}));click()
    assert(#opens==2 and #messages==2)
    click=assert(Build("PARTY",{unit="party1"}));combat=true
    assert(not Build("PLAYER",{unit="target"}));click();assert(#opens==2)
    combat=false
    fake.CompetitiveUI.OpenContextProfile=function(id,observed)
        assert(id=="Player-1-PARTY" and observed.guid==id and observed.fullName=="Friend-SecondRealm")
        opens[#opens+1]=id;return true
    end
    click();assert(#opens==3)
    assert(not Build("PLAYER",setmetatable({},{__index=function()error("restricted menu")end})))
    editing=true;assert(not Build("PLAYER",{unit="target"}))
    editing=false;simulated=true;assert(not Build("PLAYER",{unit="target"}))
    simulated=false;supported=false;assert(not Build("PLAYER",{unit="target"}))
    supported=true;Menu=nil;fake.ProfileMenu.Register()
    Menu,ns.Group,ns.Client,InCombatLockdown,DEFAULT_CHAT_FRAME,issecretvalue=savedMenu,savedGroup,savedClient,savedCombat,savedChat,savedSecret
    assert(not U.OpenContextProfile("Player-1-UNKNOWN"))
    assert(P.Command("start") and not U.OpenContextProfile("Player-1-REMOTE"))
    assert(P.Command("stop"))
    assert(#frames==menuWarmed,"native menu actions must not allocate frames")
    assert(menuBefore==warmed,"no unexpected competitive UI allocation before menu load")
    warmed=menuWarmed
    print("Native profile menu: PASS (one login frame, exact identity, no build-time requests, stale target, combat, simulation, missing API)")
end
print("Private profile access: PASS (exact receipt, row route, tournament isolation, solo guard, reuse)")
print("Private profile preview: PASS (shared shell, read-only claims, no local rating, expiry and cleanup)")
assert(P.Command("start"))
for i=1,5 do assert(P.Command("win")) end
U.Show("history")
assert(not next(activeTweens),"page hide must cancel any pending tween")
assert(P.Command("win 6") and P.Command("loss 7"))
U.Show("overview")
assert(VisiblePlacementFills()==0 and HasText("Rating"),"ranked state must reopen without placement tracker")
local graphFixture=P.Get()
assert(P.Command("stop"))
local realGraphLocal=P.Local
P.Local=function()
    local copy={}
    for key,value in pairs(graphFixture)do copy[key]=value end
    copy.scope="LOCAL";copy.rankEligible=false;copy.storageReason=nil;copy.recordingDisabled=false
    return copy
end
local startsBeforeGraph=revealStarts
assert(U.OpenMyProfile("Career","rating"))
local graphTween
for f in pairs(activeTweens) do
    if type(rawget(f,"Paint"))=="function" then graphTween=f;break end
end
assert(graphTween and revealStarts==startsBeforeGraph+1,"rating graph must animate on opening")
U.Refresh()
assert(activeTweens[graphTween] and revealStarts==startsBeforeGraph+1,"refresh must not restart graph reveal")
U.Show(nil)
assert(not activeTweens[graphTween],"closed profile must stop its graph tween")
assert(U.OpenMyProfile("Career","rating"))
assert(activeTweens[graphTween] and revealStarts==startsBeforeGraph+2,"reopened graph must animate once")
FinishTweens()
U.Refresh()
assert(not activeTweens[graphTween] and revealStarts==startsBeforeGraph+2,"completed graph must remain static")
do
    local fills={}
    for _,region in ipairs(frames) do
        if region.parent==graphTween and region:IsShown() and region.colorTexture and region.colorTexture[4]==.22 then
            fills[#fills+1]=region
        end
    end
    assert(#fills>=2 and #fills<=384,"ordinary texture fill must render without vertex deformation")
    table.sort(fills,function(a,b)return a.point[4]<b.point[4] end)
    local changed,adjacent=0,0
    local bottom=-fills[1].point[5]+fills[1].h
    for i=2,#fills do
        local left,right=fills[i-1],fills[i]
        assert(math.abs(-right.point[5]+right.h-bottom)<.001,"fill columns must share baseline")
        assert(right.w<=math.max(2,graphTween:GetWidth()/384)+.001,"fill must use narrow columns")
        if math.abs(left.point[4]+left.w-right.point[4])<.001 then adjacent=adjacent+1 end
        if math.abs(left.point[5]-right.point[5])>.001 then changed=changed+1 end
    end
    assert(adjacent>0 and changed>0,"fill must follow changing ratings instead of block averages")
end
local savedGraphSettings=ns.Settings
ns.Settings={Get=function(key)return key=="reduceMotion" end}
U.Show(nil);assert(U.OpenMyProfile("Career","rating"))
assert(not activeTweens[graphTween] and revealStarts==startsBeforeGraph+2,"Reduce Motion must skip graph animation")
ns.Settings=savedGraphSettings
U.Show(nil)
P.Local=realGraphLocal
if #frames~=warmed then
    local sources={}
    for i=warmed+1,#frames do
        local key=frames[i].allocation
        sources[key]=(sources[key] or 0)+1
    end
    for source,n in pairs(sources) do print("Unexpected allocations: "..n.."\n"..source) end
end
assert(#frames==warmed,"page navigation must reuse frames: "..#frames.." vs "..warmed)
assert(_G.DuelsReimaginedCompetitiveDB==nil and _G.DuelsReimaginedCharacterDB==nil)
print("Competitive UI simulated data and mocked page controllers: PASS")

-- Real controller with the existing isolated test data and a small test-only
-- locale. Complete the English checks above before changing the language.
do
    local T=ns.Localization
    local originalSettings=ns.Settings
    ns.Settings={Get=function(k)
        if k=="addonLanguage" then return "ltLT" end
        return originalSettings and originalSettings.Get and originalSettings.Get(k)
    end}
    assert(T.Register("ltLT",{
        ["The Hall"]="Bandomoji salė",
        ["%s placement matches"]="Bandomosios dvikovos: %s",
        ["Rematches may count less"]="Pakartotinės dvikovos gali būti vertos mažiau",
        ["Ranked"]="Reitinginė",
        ["All duels"]="Visos dvikovos",
        ["Player"]="Žaidėjas",
        ["Test Rival 1"]="MUST NOT TRANSLATE PLAYER NAME"
    }))
    assert(T.Initialize())
    ns.Settings=originalSettings
    assert(P.Command("start"))
    U.Show("overview")
    assert(HasText("Bandomoji salė") and HasText("Bandomosios dvikovos: 0 / 5"))
    assert(HasText("Pakartotinės dvikovos gali būti vertos mažiau"))
    assert(P.Command("win"))
    U.Show("history")
    -- Select the individual-duel tab, so group captions cannot obscure the
    -- raw player name in this identity test.
    for _,f in ipairs(frames) do
        if f.text=="Individual Duels" and f:IsVisible() and f.parent.scripts.OnClick then
            f.parent.scripts.OnClick(f.parent);break
        end
    end
    assert(HasText("Test Rival 1") and not HasText("MUST NOT TRANSLATE PLAYER NAME"))
    assert(HasText("Reitinginė") and P.Get().matches[1].category=="Ranked")
    local savedChoices=ns.Widgets.OpenChoices
    local called=false
    ns.Widgets.OpenChoices=function(_,choices,_,choose)
        for _,option in ipairs(choices) do
            if option.key=="Ranked" then
                assert(option.label=="Reitinginė")
                called=true;choose(option.key);return
            end
        end
    end
    for _,f in ipairs(frames) do
        if f.text=="Visos dvikovos" and f:IsVisible() and f.parent.scripts.OnClick then
            f.parent.scripts.OnClick(f.parent);break
        end
    end
    ns.Widgets.OpenChoices=savedChoices
    assert(called and HasText("Reitinginė") and HasText("Test Rival 1"))
    U.Show("standings")
    assert(HasText("Žaidėjas"))
    assert(P.Command("stop"));U.Show(nil)
    ns.Localization=nil;GetLocale=nil
    print("L02 competitive presentation: PASS (static captions, formatted placement, display-only categories, filter keys, untouched player identity)")
end

-- Run the actual Achievements controller against the same reusable frame
-- mock and the actual simulation provider. No artwork rendering claimed.
assert(loadfile(base.."Core/Achievements.lua"))("DuelsReimagined",ns)
ns.Style.Plate=function()return {SetStyle=noop}end
ns.Style.FeedbackOverlay=function()return Frame(main)end
ns.Motion.Duration=function()return .1 end
assert(loadfile(base.."UI/AchievementUI.lua"))("DuelsReimagined",ns)
local Ach=ns.AchievementUI
local beforeAchievements=#frames
Ach.Show(false);Ach.Refresh();assert(Ach.GetPageScroll()==0 and #frames==beforeAchievements)
assert(P.Command("start"))
assert(#frames==beforeAchievements,"background progression must not construct page")
local beforeTooltipHides=tooltipHides
Ach.Show(true)
assert(tooltipHides>beforeTooltipHides,"showcase refresh must invalidate old tooltips")
local frameCount=#frames
assert(frameCount>beforeAchievements,"first open constructs the view")
assert(HasText("Achievements") and HasText("The Beginning") and HasText("SOLO TEST - SIMULATED"))
assert(HasText("Unlocks title: The Challenger"))
assert(HasText("Showcase: 0 / 3"))
assert(not HasText("Completed"))
assert(P.Command("win"))
assert(HasText("Completed") and HasText("1 / 1"))
Ach.SetPageScroll("achievements",15)
assert(Ach.GetPageScroll()>0)
Ach.SetPageScroll("achievements",0)
assert(HasText("The Beginning"))
local selected=false
local categoryButton
for _,f in ipairs(frames) do
    if f.text=="Competitive" and f:IsVisible() and f.parent and f.parent.scripts.OnClick then
        categoryButton=f.parent
        local b=categoryButton
        assert(b.achievementHover:GetAlpha()==0 and b.achievementSelected:GetAlpha()==0)
        b.scripts.OnEnter();assert(b.achievementHover:GetAlpha()==.42)
        b.scripts.OnLeave();assert(b.achievementHover:GetAlpha()==0)
        b.scripts.OnClick();selected=true
        assert(b.chosen and b.achievementSelected:GetAlpha()==.13)
        b.scripts.OnEnter();assert(b.achievementHover:GetAlpha()==.16)
        Ach.Refresh();assert(b.achievementHover:GetAlpha()==.16,"refresh must not restart feedback")
        break
    end
end
assert(selected and HasText("Into the Arena") and not HasText("The Beginning"))
assert(P.Command("stop"))
assert(HasText("Local history unavailable") and not HasText("Completed"))
Ach.Show(false);assert(categoryButton.achievementHover:GetAlpha()==0)
Ach.Show(true);Ach.Show(false)
assert(#frames==frameCount,"Achievement navigation must reuse frames")
assert(_G.DuelsReimaginedCompetitiveDB==nil and _G.DuelsReimaginedCharacterDB==nil)
print("Achievements UI mocked controllers: PASS (scope, updates, filters, scroll, reuse)")

-- Patch notes unread state works without allocating the page at login.
local patchAllocations=#frames
local reminder
local patchNS={Style=ns.Style,Chrome=ns.Chrome,Widgets=ns.Widgets,Motion=ns.Motion,Window=ns.Window,
    Search={entries={}},Settings={Get=function()return true end,GetPatchNotesSeenId=function()return nil end},
    Navigation={SetPatchUnread=function(v)reminder=v end},DiagnosticAudit={RegisterDeferredUIRoot=noop,RegisterUIRoot=noop}}
assert(loadfile(base.."Core/UpdateNotices.lua"))("DuelsReimagined",patchNS)
assert(loadfile(base.."UI/PatchNotesData.lua"))("DuelsReimagined",patchNS)
assert(loadfile(base.."UI/PatchNotes.lua"))("DuelsReimagined",patchNS)
assert(reminder==false and #frames==patchAllocations,"candidate notes cannot trigger a published release reminder")
local candidateKey=patchNS.PatchNotesData[1].key
patchNS.PatchNotes.Show(nil);patchNS.PatchNotes.SetPageScroll(candidateKey,50);patchNS.PatchNotes.RefreshReminder()
assert(patchNS.PatchNotes.GetPageScroll(candidateKey)==0 and #frames==patchAllocations)
-- Synthetic published entry is confined to this external mock.
local catalogue=patchNS.PatchNotesData
catalogue[#catalogue+1]={id="fixture-published",version="v1.0.0",demo=false}
patchNS.PatchNotes.RefreshReminder()
assert(reminder==true and #frames==patchAllocations,"unread published entry triggers reminder")
catalogue[#catalogue]=nil
patchNS.PatchNotes.RefreshReminder()
assert(reminder==false and #frames==patchAllocations,"candidate alone remains silent")
print("Deferred Patch Notes: PASS (unread reminder and hidden navigation allocate no view)")

-- Real editor callbacks with isolated character choice and achievement data.
-- These are injected local-shaped fixtures, not a live duel or a real unlock.
local choices={"begin","first","double"}
ns.Settings={GetCharacterShowcase=function()
    local copy={};for i,id in ipairs(choices) do copy[i]=id end;return copy
end,SetCharacterShowcase=function(ids)
    choices={};for i,id in ipairs(ids) do choices[i]=id end;return true
end}
local awarded=ns.Achievements.Evaluate({scope="LOCAL",recordingDisabled=false,matches={
    {id="one",kind="standard",outcome="won",time=1790000000},
    {id="two",kind="standard",outcome="won",time=1790000001}
}})
local changed,cancelled=0,0
local editor=ns.AchievementShowcaseUI.Create(main,{
    edit=noop,customize=noop,browse=noop,
    changed=function()changed=changed+1 end,cancel=function()cancelled=cancelled+1 end,
})
editor:SetSize(720,330);editor:Show()
editor.Paint(ns.AchievementShowcase.Model(awarded),true,true,"LOCAL")
assert(HasText("The Beginning") and HasText("First Blood") and HasText("Double Trouble"))
local function Click(label)
    for _,f in ipairs(frames) do
        if f.text==label and f:IsVisible() and f.parent and f.parent.scripts.OnClick then
            f.parent.scripts.OnClick(f.parent);return true
        end
    end
    return false
end
assert(Click(">") and choices[1]=="begin","draft changed persistence before save")
assert(Click("Save Showcase") and choices[1]=="first" and choices[2]=="begin")
assert(changed==1 and cancelled==1)
editor.Paint(ns.AchievementShowcase.Model(awarded),true,true,"LOCAL")
assert(Click("Clear All") and #choices==3)
assert(Click("Save Showcase") and #choices==0)
assert(changed==2 and cancelled==2)
editor.Paint(ns.AchievementShowcase.Model(awarded),true,true,"LOCAL")
assert(HasText("Empty"))
editor:Hide()
ns.Settings=nil
print("Achievement Showcase editor: PASS (three slots, staged reorder and clear, save callbacks)")

-- Gallery selection is a read-only preview; only Equip/Remove may write.
local Cx=ns.DuelistCollections
local cosmetic={}
ns.Settings={GetCharacterCosmetic=function(kind)return cosmetic[kind],true end,
    SetCharacterCosmetic=function(kind,id)cosmetic[kind]=id;return true end,
    Get=function()return true end}
local previewed,refreshes
local gallery=ns.DuelistCollectionsUI.Create(main,{
    preview=function(_,_,_,_,appearance)previewed=appearance end,
    changed=function()refreshes=(refreshes or 0)+1 end,titles=noop
})
gallery:SetSize(748,475);gallery:Show()
gallery.Paint(Cx.Model({scope="LOCAL",recordingDisabled=true}),"Player-1-LOCAL",{faction="Alliance"})
assert(HasText("Collected: 7 / 81") and previewed.background.id=="faction")
assert(Click("Locked") and Click("Blackrock Depths") and previewed.background.id=="blood")
assert(not cosmetic.background,"preview persisted a locked cosmetic")
assert(Click("Equip") and not cosmetic.background and not refreshes)
assert(Click("All") and Click("Classic Bronze") and previewed.background.id=="bronze")
assert(Click("Equip") and cosmetic.background=="bronze" and refreshes==1)
gallery.Paint(Cx.Model({scope="LOCAL",recordingDisabled=true}),"Player-1-LOCAL",{faction="Alliance"})
assert(Click("Remove") and not cosmetic.background and refreshes==2)
local oldChoices=ns.Widgets.OpenChoices
ns.Widgets.OpenChoices=function(_,choices,_,choose)
    local found=false
    for _,entry in ipairs(choices) do
        assert(entry.key~="Priest" and entry.key~="spec" and entry.key~="Warrior")
        if entry.key=="Faction" then found=true end
    end
    assert(found);choose("Faction")
end
assert(Click("All backgrounds") and HasText("Faction"))
assert(HasText("Alliance Pride") and HasText("Horde Pride") and not HasText("Classic Bronze"))
assert(Click("Horde Pride") and previewed.background.id=="horde" and not cosmetic.background)
ns.Widgets.OpenChoices=oldChoices
assert(Click("Effects 2/12") and previewed.effect.id=="none")
assert(Click("Golden Shimmer") and previewed.effect.id=="golden" and not cosmetic.effect)
assert(Click("Equip") and cosmetic.effect=="golden")
gallery.Paint(Cx.Model({scope="LOCAL",recordingDisabled=true}),"Player-1-LOCAL",{faction="Alliance"})
assert(Click("Remove") and not cosmetic.effect)
assert(Click("Locked") and Click("Frostfall") and previewed.effect.id=="frostfall")
assert(Click("Equip") and not cosmetic.effect)
-- V17 retired result cosmetics. Check both the public catalogue and UI
-- reject the old route, including an explicit attempt to equip a retired ID.
assert(not HasText("Result Styles 1/8") and not HasText("Test Victory") and not HasText("Test Defeat"))
assert(previewed.result==nil and not Cx.IsKnown("result","frozen"))
assert(not Cx.Equip("result","frozen") and cosmetic.result==nil)
gallery:Hide();ns.Settings=nil
print("Duelist Collections gallery: PASS (faction groups, no spec filter, locked preview, explicit equip and remove)")

-- Exercise the real preview renderer, not just the gallery callbacks.
function methods:GetScript(k)return self.scripts[k] end
local settings={duelResultVisual=true,duelResultVignette=true,reduceMotion=false}
ns.Settings={Get=function(k)return settings[k] end,GetCharacterCosmetic=function(k)return cosmetic[k],true end}
ns.Client.IsSupported=function()return true end
local combat=false
InCombatLockdown=function()return combat end
local duelState={state="idle"}
ns.DuelDetection={GetSnapshot=function()return duelState end}
local lastTimer
C_Timer={NewTimer=function(_,fn)
    local t={callback=fn,cancelled=false}
    function t:Cancel()self.cancelled=true end
    lastTimer=t;return t
end}
assert(loadfile(base.."UI/Motion.lua"))("DuelsReimagined",ns)
local resultMotion=ns.Motion
local resultDriver=frames[#frames]
assert(loadfile(base.."UI/DuelResult.lua"))("DuelsReimagined",ns)
local resultEvents=frames[#frames]
local R=ns.DuelResult
-- Single default result renderer, with no collection style parameter.
assert(R.Preview("won"))
assert(DuelsReimaginedResult:IsVisible() and HasText("VICTORY") and HasText("PREVIEW  •  SAMPLE DATA"))
assert(resultMotion.GetRuntimeState().active==1)
assert(not HasText("124.6K"),"preview totals should start below the final value")
resultDriver.scripts.OnUpdate(resultDriver,.68)
assert(HasText("124.6K") and HasText("37.2K") and HasText("18.9K"),"sample statistics must settle to exact final display")
assert(R.Preview("lost") and HasText("DEFEAT"))
assert(resultMotion.GetRuntimeState().active==1 and not cosmetic.result)
combat=true
resultEvents.scripts.OnEvent(resultEvents,"PLAYER_REGEN_DISABLED")
assert(not DuelsReimaginedResult:IsVisible() and resultMotion.GetRuntimeState().active==0 and lastTimer.cancelled)
assert(not R.Preview("won"))
combat=false;duelState.active=true
assert(not R.Preview("won"))
duelState.active=nil
settings.reduceMotion=true
assert(R.Preview("won") and resultMotion.GetRuntimeState().active==0)
assert(HasText("124.6K") and HasText("37.2K") and HasText("18.9K"),"Reduce Motion must show final totals immediately")
settings.duelResultVisual=false;R.Refresh()
assert(not DuelsReimaginedResult:IsVisible() and resultMotion.GetRuntimeState().active==0)
print("Default duel result: PASS (victory/defeat, retired cosmetic isolation, combat/duel gates, reduced motion and cleanup)")

-- S07 projection: dated, retained evidence, no simulation or duplicate grants.
do
    local K=ns.CareerMilestones
    local d={scope="LOCAL",asOf=1000,matches={{id="run-1",kind="standard",outcome="won",time=100}}}
    local a={scope="LOCAL",tournamentScope="PRIVATE_TEST",rows={
        {id="first",earned=true,earnedAt=100},{id="placement",earned=true,earnedAt=200},
        {id="unstoppable",earned=true,earnedAt=300},{id="tourwin",earned=true,earnedAt=400,testOnly=true},
        {id="grandmaster",earned=true},{id="tested",earned=false,earnedAt=500}}}
    local model=K.Project(d,a)
    assert(#model.rows==4 and model.rows[1].recordID=="run-1" and model.rows[4].time==nil)
    d.matches[2]={id="run-2",kind="standard",outcome="won",time=100}
    assert(K.Project(d,a).rows[1].recordID==nil,"ambiguous timestamp must not link wrong duel")
    a.tournamentScope="TOURNAMENT";a.rows[4].testOnly=nil
    assert(#K.Project(d,a).rows==5)
    d.scope="SIMULATED";assert(#K.Project(d,a).rows==0)
    d.scope="LOCAL";d.storageReason="unavailable";assert(#K.Project(d,a).rows==0)
    print("S07 Career Milestones: PASS (scope, dates, source identity, ambiguity, test exclusion)")
end

-- Installed S07 journey uses real evidence only; offline fixture above remains.
do
    local f=assert(io.open(base.."UI/CareerMilestonesUI.lua","r"))
    local src=f:read("*a");f:close()
    for _,marker in ipairs({"TEMPORARY S07","local function Sample()","state.sample","Sample Journey","Real Journey","VISUAL TEST / SAMPLE","1795219200","1795392000","1795564800","1795824000","1796083200"}) do
        assert(not src:find(marker,1,true),"S07 sample leaked: "..marker)
    end
    assert(src:find("ns.CareerMilestones.Project(data,awards)",1,true))
    assert(src:find("open(row.item)",1,true))
    print("S07 clean player UI: PASS (structural guard)")
end


-- S14 Career: art belongs only to a genuinely empty local journey.
do
    local oldTexture=methods.SetTexture
    methods.SetTexture=function(self,path)self.texture=path end
    local start=#frames
    local journey=ns.CareerMilestonesUI.New(UIParent,function()end)
    journey:Show()
    local d={scope="LOCAL",matches={}}
    local awards={scope="LOCAL",rows={}}
    local function Art(name)
        for i=start+1,#frames do
            local region=frames[i]
            if type(region.texture)=="string" and region.texture:find(name..".png",1,true) then return region end
        end
        error("Missing Career texture: "..name)
    end
    local function VisibleText(value)
        for i=start+1,#frames do
            if frames[i].text==value and frames[i]:IsVisible() then return true end
        end
        return false
    end
    journey.Paint(d,awards,790,510)
    local scene=Art("CareerEmptyScene")
    local divider=Art("CareerEmptyDivider")
    local plaque=Art("CareerHeaderPlaque")
    assert(scene:IsVisible() and divider:IsVisible() and plaque:IsVisible())
    assert(VisibleText("Your story starts with your first recorded victory."),"Native welcome label missing")
    assert(Art("CareerHeaderLeft"):IsVisible() and Art("CareerHeaderRight"):IsVisible())
    awards.rows={{id="first",earned=true,earnedAt=100}}
    journey.Paint(d,awards,790,510)
    assert(not scene:IsVisible() and not divider:IsVisible() and plaque:IsVisible(),"Milestones must replace welcome art")
    assert(not VisibleText("Your story starts with your first recorded victory."))
    d.storageReason="unavailable"
    journey.Paint(d,awards,790,510)
    assert(not scene:IsVisible() and not divider:IsVisible() and VisibleText("Career history is unavailable."),"Unavailable is not an empty career")
    d.storageReason=nil;awards.rows={}
    journey.Paint(d,awards,790,510)
    assert(scene:IsVisible() and divider:IsVisible(),"Welcome art must restore")
    journey:Hide();assert(not scene:IsVisible())
    methods.SetTexture=oldTexture
    print("S14 Career empty state: PASS (native labels, art, evidence, transitions)")
end
