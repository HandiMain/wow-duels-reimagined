-- Mocked frame/runtime checks for the installed contextual discovery block.
-- No live account data, saved variables, sounds or WoW rendering are involved.
local source=arg[1] or "addon/DuelsReimagined/UI/Feedback.lua"
local file=assert(io.open(source,"r"));local contents=file:read("*a");file:close()
local marker="-- Contextual discovery is a read-only projection of real character evidence."
local first=assert(contents:find(marker,1,true),"Missing contextual discovery owner")
local code=contents:sub(first)
local function check()
    local frames={}
    local methods={}
    local function Frame(parent)
        local f=setmetatable({parent=parent,scripts={},events={},shown=true}, {__index=function(_,k)
            if methods[k] then return methods[k] end
            if type(k)=="string" and k:match("^[A-Z]") then return function()end end
        end})
        frames[#frames+1]=f;return f
    end
    function methods:Show() self.shown=true end
    function methods:Hide()
        local was=self.shown;self.shown=false
        if was and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function methods:GetFrameLevel()return 1 end
    function methods:HookScript(k,f)local old=self.scripts[k];self.scripts[k]=function(...)if old then old(...) end;f(...)end end
    function methods:SetScript(k,f)self.scripts[k]=f end
    function methods:SetText(v)self.text=v end
    function methods:SetPoint(...)self.point={...} end
    function methods:CreateTexture()return Frame(self)end
    function methods:RegisterEvent(e)self.events[e]=true end
    function methods:UnregisterAllEvents()self.events={}end
    local Window={frame=Frame(nil)};Window.frame:Hide()
    local Feedback={}
    local C=setmetatable({}, {__index=function()return {1,1,1,1}end})
    local Style={Skin=function()end,Plate=function()end,ConstrainText=function()end,
        Text=function(p,v)local f=Frame(p);f.text=v;return f end,
        Action=function(p,v)local f=Frame(p);f.caption=v;return f end}
    local seen,reviews,favorites={},{},{}
    local localData={scope="LOCAL",me="Player-1",personal={},matches={}}
    local awards={scope="LOCAL",rows={}}
    local milestones={rows={}}
    local showcase={available=true,editable=true,saved={},byId={}}
    local collection={editable=true,effectEditable=true,rows={},saved={}}
    local combat,cinematic,handbook,simulated=false,false,false,false
    local hintsEnabled=true
    local groups,rivalModel,challengeModel,archive,showdownGroups={},{highlights={}},{available=true,daily={},weekly={}},{},{}
    local Settings={Get=function(key)assert(key=="showFeatureHints");return hintsEnabled end,HasSeenDiscovery=function(id)return seen[id]==true end,
        MarkDiscoverySeen=function(id)seen[id]=true;if Feedback.RefreshContextHint then Feedback.RefreshContextHint()end;return true end,
        GetAcademyReviewIDs=function(saved)local out={};for id in pairs(reviews)do if not saved or favorites[id] then out[#out+1]=id end end;table.sort(out);return out end,
        GetAcademyReviewSummary=function(id)local record=reviews[id] or {};return {favorite=favorites[id]==true,scope=record.scope,client=record.client}end,
        GetAcademyReviewByID=function(id)return reviews[id],id,"",favorites[id]==true,favorites[id]==true end}
    local ns={Settings=Settings,CombatReviewPage={},CombatReviewDashboard={},Client={Kind=function()return "retail" end},
        HistoryRecap={SessionGroups=function()return groups end,ShowdownRows=function()return showdownGroups end},
        Rivalries={Evaluate=function()return rivalModel end},PersonalRecordsUI={},ChallengesUI={},
        CompetitiveStorage={ReadChallenges=function()return challengeModel end,ReadShowdownHistory=function()return archive end},
        CompetitivePreview={Local=function()return localData end,IsActive=function()return simulated end},
        Achievements={Current=function()return awards end},CareerMilestonesUI={},CareerMilestones={Project=function()return milestones end},
        AchievementShowcaseUI={},AchievementShowcase={Model=function()return showcase end},
        DuelistCollectionsUI={},DuelistCollections={Model=function()return collection end},
        Handbook={IsShown=function()return handbook end},EditMode={IsActive=function()return false end},
        CompetitiveUI={IsPlayerCardOpen=function()return false end},Chrome={Sharp=function()end}}
    local pendingTimers,sounds={},{}
    ns.InterfaceAudio={Play=function(cue)
        assert(cue=="page","discovery uses the shared page cue")
        sounds[#sounds+1]=cue
        return true
    end}
    local env=setmetatable({Feedback=Feedback,Window=Window,Settings=Settings,Style=Style,C=C,ns=ns,
        C_Timer={After=function(delay,callback)
            assert(delay==1,"hint delay must be one second")
            pendingTimers[#pendingTimers+1]=callback
        end},
        CreateFrame=function(_,_,parent)return Frame(parent)end,
        InCombatLockdown=function()return combat end,InCinematic=function()return cinematic end},{__index=_G})
    if setfenv and loadstring then
        local chunk=assert(loadstring(code,"discovery"));setfenv(chunk,env);chunk()
    else
        assert(load(code,"discovery","t",env))()
    end
    local anchors={hall=Frame(Window.frame),review=Frame(Window.frame),achievements=Frame(Window.frame),matchhistory=Frame(Window.frame)}
    for key,anchor in pairs(anchors)do Feedback.RegisterDiscoveryAnchor(key,anchor)end
    local function Advance()
        local callbacks=pendingTimers;pendingTimers={}
        for _,callback in ipairs(callbacks) do callback() end
    end
    local function Open()
        Window.frame:Show()
        local result=Feedback.ShowDiscoveryOnOpen()
        Advance()
        return result
    end
    local function Close()Window.frame:Hide()end
    local function HasText(value)
        for _,f in ipairs(frames)do if f.text==value and f:IsVisible() then return true end end
        return false
    end
    local function Click(caption)
        for _,f in ipairs(frames)do if f.caption==caption and f:IsVisible() then f.scripts.OnClick(f);return end end
        error("Visible action missing: "..caption)
    end
    local function Event(name)
        for _,f in ipairs(frames)do if f.events[name] then f.scripts.OnEvent(f,name);return end end
        error("Missing event registration: "..name)
    end
    local function LocalReview(id)reviews[id]={scope="LOCAL",state="Completed"}end
    local reviewID="combat-review-first-v1"
    local favoriteID="review-favorite-v1"
    local careerID="career-first-v1"
    local showcaseID="achievement-showcase-v1"
    local collectionID="profile-collection-v1"
    assert(not Open(),"fresh account has no earned evidence")
    reviews[1]={scope="LOCAL_TEST",state="Completed"}
    assert(not Feedback.ShowDiscoveryOnOpen(),"no refresh offers")
    Close();assert(not Open(),"test review cannot qualify")
    LocalReview(2);assert(not Feedback.ShowDiscoveryOnOpen(),"earning while open does not offer")
    Close();combat=true;assert(not Open(),"combat gate")
    combat=false;assert(not Feedback.ShowDiscoveryOnOpen(),"no delayed popup in same opening")
    Close();cinematic=true;assert(not Open(),"cinematic gate")
    Close();cinematic=false;handbook=true;assert(not Open(),"handbook wins")
    Close();handbook=false;simulated=true;assert(not Open(),"simulation gate")
    Close();simulated=false;assert(Open() and HasText("Review your duels"))
    assert(not Feedback.ShowDiscoveryOnOpen(),"only one offer per opening")
    Event("PLAYER_REGEN_DISABLED");assert(not HasText("Review your duels") and not seen[reviewID])
    Close();assert(Open());Close();assert(not seen[reviewID],"closing window is not acknowledgement")
    assert(Open());Click("Got it");assert(seen[reviewID] and not HasText("Review your duels"))
    LocalReview(3);assert(not Feedback.ShowDiscoveryOnOpen(),"dismiss does not chain another hint")
    Close();assert(Open() and HasText("Keep a duel worth revisiting"))
    Click("X");assert(seen[favoriteID]);Close()
    milestones.rows={{id="first"}};showcase.byId.first=true
    collection.rows={{id="reward",kind="border",achievement="first",earned=true}}
    assert(Open() and HasText("Your duelist journey begins"))
    Settings.MarkDiscoverySeen(careerID);assert(not HasText("Your duelist journey begins"),"feature use retires active hint")
    Close();assert(Open() and HasText("Show your achievements"))
    Click("Got it");assert(seen[showcaseID]);Close()
    assert(Open() and HasText("Make your profile your own"));Click("Got it");Close()
    assert(seen[collectionID] and not Open(),"acknowledged hints remain retired")
    Close();seen[favoriteID]=nil;favorites[2]=true
    assert(not Open() and seen[favoriteID],"existing bookmark retires hint")
    Close();seen[showcaseID]=nil;showcase.saved={"first"}
    assert(not Open() and seen[showcaseID],"existing pin retires hint")
    Close();seen[collectionID]=nil;collection.saved={border="reward"}
    assert(not Open() and seen[collectionID],"existing equipped reward retires hint")
    Close();seen[careerID]=nil;localData.storageReason="unavailable"
    assert(not Open(),"unavailable history must not offer career hint")
    Close();localData.storageReason=nil;assert(Open())
    anchors.hall:Hide();assert(not HasText("Your duelist journey begins") and not seen[careerID],"hidden anchor retires presentation only")
    Close();anchors.hall:Show();assert(Open());Event("CINEMATIC_START")
    assert(not HasText("Your duelist journey begins") and not seen[careerID])
    Close()
    seen[careerID]=true
    -- New discoveries are conditional on meaningful, validated evidence.
    local compareID="review-comparison-v1"
    reviews[2].client="retail";reviews[3].client="forever";reviews[1].client="retail"
    assert(not Open(),"test records and other-client reviews are not comparable");Close()
    reviews[3].client="retail";assert(Open() and HasText("Compare your duels"))
    hintsEnabled=false;Feedback.RefreshContextHint()
    assert(not HasText("Compare your duels") and not seen[compareID],"disabling hides without acknowledgement")
    assert(not Feedback.QueueDiscoveryPreview(),"preview respects disabled preference")
    Close();assert(not Open(),"disabled suppresses eligible hints")
    hintsEnabled=true;Feedback.RefreshContextHint();assert(not Feedback.ShowDiscoveryOnOpen(),"enable waits for another opening")
    Close();assert(Open() and HasText("Compare your duels"));Click("Got it");assert(seen[compareID]);Close()
    groups={{members={1,2}}};assert(not Open(),"two duels are not enough for session hint");Close()
    groups={{members={1,2,3}}};assert(Open() and HasText("Review your whole session"));Click("Got it");Close()
    assert(seen["history-sessions-v1"])
    rivalModel.highlights.greatest={total=5};assert(Open() and HasText("Get to know your rivals"));Click("Got it");Close()
    assert(seen["profile-rivalries-v1"])
    challengeModel={available=false,daily={{progress=1}},weekly={}};assert(not Open());Close()
    challengeModel.available=true;challengeModel.daily[1].progress=0;assert(not Open());Close()
    challengeModel.daily[1].progress=1;assert(Open() and HasText("Make your duels count"));Click("Got it");Close()
    assert(seen["profile-challenges-v1"])
    archive={{rounds={}}};assert(not Open(),"archive without retained matching rounds is not enough");Close()
    showdownGroups={{id="showdown"}};assert(Open() and HasText("Revisit your Showdowns"));Click("Got it");Close()
    assert(seen["history-showdowns-v1"] and not Open());Close()
    print("S15 expanded discovery: PASS (real comparison, sessions, rivals, challenges, showdowns, master setting)")
    -- TEMPORARY S15 VISUAL TEST: exercise the exact production renderer.
    for key in pairs(seen) do seen[key]=nil end
    for key in pairs(reviews) do reviews[key]=nil end
    milestones.rows={};showcase.byId={};showcase.saved={};collection.rows={};collection.saved={}
    groups={};rivalModel={highlights={}};challengeModel={available=true,daily={},weekly={}};archive={};showdownGroups={}
    assert(not Open())
    local title,index,total=Feedback.QueueDiscoveryPreview()
    assert(title=="Review your duels" and index==1 and total==10)
    assert(not Feedback.ShowDiscoveryOnOpen() and not HasText(title),"preview must wait until reopen")
    Close();combat=true;assert(not Open());Close();combat=false
    -- Opening queues exactly one hint; before the timer, neither UI nor sound.
    Window.frame:Show()
    local before=#sounds
    assert(Feedback.ShowDiscoveryOnOpen() and #pendingTimers==1)
    assert(not HasText(title) and #sounds==before)
    Close();Advance()
    assert(not HasText(title) and #sounds==before,"close cancels pending sound")
    Window.frame:Show();assert(Feedback.ShowDiscoveryOnOpen())
    Event("PLAYER_REGEN_DISABLED");Advance()
    assert(not HasText(title) and #sounds==before,"combat cancels pending sound")
    Close()
    Window.frame:Show();assert(Feedback.ShowDiscoveryOnOpen())
    hintsEnabled=false;Feedback.RefreshContextHint();Advance()
    assert(not HasText(title) and #sounds==before,"setting cancels pending sound")
    Close();hintsEnabled=true
    assert(Feedback.QueueDiscoveryPreview()==title)
    assert(Open() and HasText(title) and #sounds==before+1)
    Click("Got it");assert(not seen[reviewID] and not HasText(title));Close()
    local expected={"Keep a duel worth revisiting","Your duelist journey begins","Show your achievements","Make your profile your own",
        "Compare your duels","Review your whole session","Get to know your rivals","Make your duels count","Revisit your Showdowns"}
    for i,name in ipairs(expected) do
        local actual,index=Feedback.QueueDiscoveryPreview()
        assert(actual==name and index==i+1)
        local before=#sounds
        assert(Open() and HasText(name) and #sounds==before+1,"every preview plays its own arrival cue")
        Click("X");Close()
    end
    assert(next(seen)==nil,"preview must not acknowledge real discoveries")
    assert(not Open(),"preview cannot enable real hints");Close()
    seen[reviewID]=true;assert(Feedback.QueueDiscoveryPreview()=="Review your duels")
    assert(Open() and HasText("Review your duels"));Feedback.RefreshContextHint()
    assert(HasText("Review your duels"),"preview works after real acknowledgement")
    Event("PLAYER_REGEN_DISABLED");assert(not HasText("Review your duels"));Close()
    print("S15 temporary preview: PASS (open-only, all ten, combat, no acknowledgement, repeatability)")
end
check()
print("S15 contextual discovery: PASS (evidence, open-only, one offer, acknowledgement, existing use, combat, cinematic, handbook, unavailable)")
