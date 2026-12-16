-- Restore the actual Academy modules in TOC order in an isolated namespace.
-- No WoW APIs, live data, or visual verification asserted.
local root=(arg and arg[1]) or "addon/DuelsReimagined"
local frames,checks={},{}
CreateFrame=function()
    local f={events={}}
    function f:SetScript(k,fn) self[k]=fn end
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterAllEvents() self.events={} end
    function f:UnregisterEvent(e) self.events[e]=nil end
    frames[#frames+1]=f
    return f
end
local function forbidden() error("Unexpected live work on Academy load") end
local ns={
    Client={Kind=function()return "retail" end},
    DuelDetection={Subscribe=forbidden,GetSnapshot=forbidden},
    Settings={SaveAcademyRecorderTest=forbidden,SaveCombatProbeReport=forbidden,
        GetAcademyRecorderTest=forbidden,GetCombatProbeReport=forbidden},
    Diagnostics={Register=function(id,kind,fn)
        assert(not checks[id]);checks[id]={kind=kind,run=fn}
    end},
    Style={color={}},Widgets={},
}
C_Timer={NewTimer=forbidden,NewTicker=forbidden}
for _,path in ipairs({"Core/RuntimeSafety","Core/CombatCapabilities","Core/CombatReviewMetrics","Core/BurstReview","Core/CombatRecorder",
    "Core/CombatRecorderSelfTest","Core/AbilityKnowledge","Core/CombatReviewAnalysis","UI/CombatProbeUI",
    "UI/BurstReviewUI","UI/CombatReviewUI","UI/CombatMetricsUI","UI/CombatComparisonUI","UI/CombatReviewDashboard","UI/CombatReviewPage"}) do
    local fixture=path=="Core/CombatCapabilities" or path=="Core/CombatRecorderSelfTest" or path=="UI/CombatProbeUI"
    local file=fixture and ("tools/community/fixtures/"..path:match("[^/]+$")..".lua") or (root.."/"..path..".lua")
    assert(loadfile(file))("DuelsReimagined",ns)
end
assert(ns.CombatReviewPage and ns.CombatReviewUI and ns.CombatProbeUI)
assert(not ns.AcademyUI and not ns.ClassMasteryUI and not ns.TalentPlanner)
assert(not ns.CombatCapabilities.IsActive() and not ns.CombatRecorder.IsActive())
local function Idle()
    local login=0
    for _,f in ipairs(frames) do
        for e in pairs(f.events) do assert(e=="PLAYER_LOGIN","unexpected idle combat event");login=login+1 end
    end
    assert(login==1,"one automatic recorder login registration expected")
    local r=ns.CombatRecorder.GetResources()
    assert(not r.active and r.subscriptions==0 and r.timers==0)
end
Idle()
assert(ns.CombatRecorder.RunSelfTest()==18)
assert(ns.AbilityKnowledge.RunSelfTest())
assert(ns.CombatReviewUI.RunSelfTest==nil and ns.CombatReviewAnalysis.RunSelfTest==nil,
    "test implementations must not ship inside production projection modules")
assert(not checks["Combat Review / observed analysis"] and not checks["Combat Review / isolated projection"],
    "production modules must not register synthetic health checks")
local reviewTests=assert(loadfile("tools/community/fixtures/CombatReviewSelfTests.lua"))("DuelsReimagined",ns)
assert(reviewTests.timeline())
assert(reviewTests.analysis())
local old={version=1,scope="LOCAL_TEST",state="Completed",client="retail",outcome="lost",elapsed=2000,rows={},failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=10}
assert(ns.CombatRecorder.ValidateTestRecord(old).evidence==nil)
do
    local bare="|Hitem:154029:0:0:0:0:0:0:0:80:71:0:0:2:1234:5678|h[Oathsworn Legplates]|h"
    local modern="|cnIQ2:"..bare.."|r"
    local legacy="|cff1eff00"..bare.."|r"
    local r={};for k,v in pairs(old)do r[k]=v end;r.scope="LOCAL"
    r.loadout={version=1,gear={[7]={id=154029,link=modern,level=102},[1]={id=154029,link=legacy},[2]={id=154029,link="|cnIQ2"..bare.."|r"},[3]={id=123,link=modern},[5]={id=154029,link=modern.."|Hspell:1|h[x]|h"},[17]={empty=true}}}
    local g=assert(ns.CombatRecorder.ValidateTestRecord(r)).loadout
    assert(g.gear[7].link==bare and g.gear[7].level==102 and g.gear[1].link==legacy and g.gear[2].link==bare)
    assert(not g.gear[3].link and not g.gear[5].link and g.gearPartial and g.gear[17].empty)
    assert(r.loadout.gear[7].link==modern,"do not mutate saved input")
    assert(ns.CombatRecorder.ValidateTestRecord({version=1,scope="LOCAL",state="Completed",client="retail",outcome="lost",elapsed=2000,rows={},failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=10,loadout=g}).loadout.gear[7].link==bare)
    local keys={"InCombatLockdown","GetInventoryItemLink","GetInventoryItemID","GetInventoryItemTexture","GetInventoryItemQuality","C_Item"}
    local prior={};for _,k in ipairs(keys)do prior[k]=_G[k]end
    InCombatLockdown=function()return false end
    GetInventoryItemLink=function(_,slot)if slot==7 then return modern end end
    GetInventoryItemID=function(_,slot)if slot==7 then return 154029 end end
    GetInventoryItemTexture=function(_,slot)if slot==7 then return 123 end end
    GetInventoryItemQuality=function(_,slot)if slot==7 then return 2 end end
    C_Item={GetDetailedItemLevelInfo=function(link)assert(link==bare);return 102 end}
    local fresh=assert(ns.CombatRecorder.ReadCurrentLoadout())
    assert(fresh.gear[7].link==bare and fresh.gear[7].level==102 and not fresh.gearPartial and fresh.gear[17].empty)
    for _,k in ipairs(keys)do _G[k]=prior[k]end
    print("Historical loadout: PASS (modern/legacy links, full modifiers, mismatched and malformed rejection, current capture and revalidation)")
end
old.evidence={samples={{ms=0,health=100,power=0,powerType=0},{ms=1000,health=101,power=40,powerType=13}},cooldowns={{ms=0,id=589,duration=15,onGCD=false,enabled=true},{ms=1000,id=17,duration=0/0}}}
local safe=assert(ns.CombatRecorder.ValidateTestRecord(old))
assert(safe.evidence.samples[1].power==0 and safe.evidence.samples[2].health==nil and safe.evidence.samples[2].powerType==13)
assert(safe.evidence.cooldowns[1].duration==15 and safe.evidence.cooldowns[2].duration==nil)
old.evidence.opponentClass="WARRIOR"
assert(ns.CombatRecorder.ValidateTestRecord(old).evidence.opponentClass=="WARRIOR")
old.evidence.opponentClass="bad|class"
assert(ns.CombatRecorder.ValidateTestRecord(old).evidence.opponentClass==nil)
old.evidence.opponentClass=nil
old.evidence.samples[1].health=1;assert(safe.evidence.samples[1].health==100)
old.evidence.samples[2].ms=2001;assert(#ns.CombatRecorder.ValidateTestRecord(old).evidence.samples==0)
-- Real recorder with isolated APIs: restricted health never becomes zero;
-- samples stop at first finish and incomplete/simulated records never persist.
local clock,secret,callback,timer=0,{},nil,nil
local state={state="idle",scope="SIMULATED"}
local frame=CreateFrame()
function frame:RegisterUnitEvent(e,u)assert(u=="player");self.events[e]=true end
local api={CreateFrame=function()return frame end,GetTime=function()return clock end,
    InCombatLockdown=function()return false end,issecretvalue=function(v)return v==secret end,
    canaccessvalue=function(v)return v~=secret end,
    UnitHealth=function()return clock>=2 and secret or 50 end,UnitHealthMax=function()return 100 end,
    UnitPowerType=function()return 0 end,UnitPower=function()return 0 end,UnitPowerMax=function()return 100 end,
    C_Spell={GetSpellInfo=function()return {name="Test",iconID=1}end,
        GetSpellCooldown=function()return {duration=secret,isOnGCD=true,isEnabled=true}end},
    C_Timer={NewTimer=function(_,fn)timer={fn=fn,Cancel=function(self)self.cancelled=true end};return timer end}}
local det={GetSnapshot=function()return state end,Subscribe=function(fn)callback=fn;return function()callback=nil end end}
local function Publish(v)v.scope="SIMULATED";state=v;if callback then callback(v)end end
local recorder=ns.CombatRecorder.NewSandbox(api,det,function()return "retail" end)
assert(recorder.Start());Publish({state="accepted",active={id=1}})
clock=1;frame.OnEvent(frame,"UNIT_HEALTH","player")
clock=1.5;frame.OnEvent(frame,"UNIT_POWER_UPDATE","player")
clock=2;frame.OnEvent(frame,"UNIT_SPELLCAST_SUCCEEDED","player","cast",589)
clock=3;Publish({state="finishing",active={id=1}})
clock=4;frame.OnEvent(frame,"UNIT_HEALTH","player")
Publish({state="idle",last={id=1,finishObserved=true,outcomeObserved=true,outcome="won"}})
assert(not recorder.IsActive() and timer.cancelled and callback==nil and not next(frame.events))
assert(recorder.GetReport():find("Context samples: 4 | readable health: 2 | readable power: 4 | immediate cooldown snapshots: 1",1,true))
assert(not recorder.GetLatestCompleted())
-- Automatic capture uses the same recorder and an idle lifecycle subscription.
assert(recorder.EnableAutomatic())
assert(recorder.GetResources().automaticSubscriptions==1 and not recorder.IsActive())
clock=10;Publish({state="accepted",active={id=2,duelMode="unranked"}})
assert(recorder.IsActive() and frame.events.UNIT_SPELLCAST_SUCCEEDED and frame.events.UNIT_AURA)
clock=11;frame.OnEvent(frame,"UNIT_SPELLCAST_SUCCEEDED","player","auto",589)
clock=12;Publish({state="finishing",active={id=2}})
assert(not frame.events.UNIT_SPELLCAST_SUCCEEDED and not frame.events.UNIT_AURA)
Publish({state="idle",last={id=2,finishObserved=true,outcomeObserved=true,outcome="won"}})
assert(not recorder.IsActive() and timer.cancelled and not next(frame.events))
assert(recorder.GetReport():find("Rows: 1 / 256",1,true))
clock=13;Publish({state="accepted",active={id=3,duelMode="tournament"}})
assert(not recorder.IsActive())
Publish({state="idle",last={id=3}})
clock=14;Publish({state="accepted",active={id=4,duelMode="ranked"}})
assert(recorder.IsActive())
recorder.Stop();assert(not recorder.IsActive())
Publish({state="accepted",active={id=4,duelMode="ranked"}})
assert(not recorder.IsActive(),"stopped cycle must not restart")
Publish({state="idle",last={id=4}})
clock=15;Publish({state="accepted",active={id=5,kind="death_duel"}})
assert(not recorder.IsActive())
Publish({state="idle",last={id=5}})
recorder.DisableAutomatic();assert(callback==nil and recorder.GetResources().automaticSubscriptions==0)
assert(not recorder.GetLatestCompleted())
-- Native percentage fallback: only accessible, scaled, in-range values.
local healthCalls,powerCalls=0,0
local scale={}
api.CurveConstants={ScaleTo100=scale}
api.UnitHealth=function()return secret end
api.UnitPower=function()return secret end
api.UnitHealthPercent=function(unit,predicted,curve)
    assert(unit=="player" and predicted==false and curve==scale)
    healthCalls=healthCalls+1
    if healthCalls==1 then return 100 elseif healthCalls==2 then return secret elseif healthCalls==3 then return 101 end
end
api.UnitPowerPercent=function(unit,pt,unmodified,curve)
    assert(unit=="player" and pt==0 and unmodified==false and curve==scale)
    powerCalls=powerCalls+1
    if powerCalls==1 then return 0 elseif powerCalls==2 then return 25 elseif powerCalls==3 then return secret end
end
clock=20;assert(recorder.Start());Publish({state="accepted",active={id=6}})
clock=21;frame.OnEvent(frame,"UNIT_HEALTH","player")
clock=22;Publish({state="finishing",active={id=6}})
Publish({state="idle",last={id=6,finishObserved=true,outcomeObserved=true,outcome="won"}})
assert(healthCalls==3 and powerCalls==3)
assert(recorder.GetReport():find("Context samples: 3 | readable health: 1 | readable power: 2",1,true))
assert(not recorder.IsActive() and not recorder.GetLatestCompleted())
api.CurveConstants=nil;api.UnitHealthPercent=nil;api.UnitPowerPercent=nil
print("Native percentage fallback: PASS (documented scale, zero, secret values, invalid range, cleanup)")
Idle()
assert(checks["Combat capability probe"] and not checks["Combat Review / observed analysis"])
assert(checks["Personal combat recorder / isolated QA"] and checks["Combat Review / ability knowledge"])
print("Combat Review contracts: PASS (idle load, recorder fixtures, catalogue and review projection)")

-- Actual Settings owner, isolated character root, old-record preservation,
-- bounded archive, detached reads, stale note rejection, character isolation.
local isolated={CombatRecorder=ns.CombatRecorder}
_G.DuelsReimaginedDB={};_G.DuelsReimaginedCharacterPreferences={}
assert(loadfile(root.."/Core/Settings.lua"))("DuelsReimagined",isolated)
local loader=frames[#frames];loader.OnEvent(loader,"ADDON_LOADED","DuelsReimagined")
local S=isolated.Settings
assert(S.SaveAcademyRecorderTest(safe))
local first,rev=S.GetAcademyReview()
assert(first and S.SaveAcademyReviewNote(rev,"first note"))
for i=1,10 do
    safe.elapsed=2000+i
    assert(S.SaveAcademyRecorderTest(safe))
    local _,r=S.GetAcademyReview()
    assert(S.SaveAcademyReviewNote(r,"note "..i))
end
local arc=S.GetAcademyReviewArchive()
assert(#arc==4 and arc[1].note=="note 9" and arc[4].note=="note 6")
local recent,saved=S.GetAcademyReviewIDs(false),S.GetAcademyReviewIDs(true)
assert(#recent==5 and #saved==11 and recent[1]>recent[5])
arc[1].record.elapsed=0;assert(S.GetAcademyReviewArchive()[1].record.elapsed==2009)
local firstRecord,firstID,firstNote,pinned=S.GetAcademyReviewByID(rev)
assert(firstRecord and firstID==rev and firstNote=="first note" and pinned)
assert(S.SaveAcademyReviewNote(rev,"edited first note"))
assert(#S.GetAcademyReviewIDs(true)==11)
assert(S.SaveAcademyReviewNote(rev,""))
assert(select(4,S.GetAcademyReviewByID(rev))==true)
assert(S.DeleteAcademySavedReview(rev))
assert(not S.GetAcademyReviewByID(rev) and not S.SaveAcademyReviewNote(rev,"stale"))
assert(#S.GetAcademyReviewIDs(true)==10 and #S.GetAcademyReviewIDs(false)==5)
-- Delete a saved copy still in recent: it remains a personal recent review.
assert(S.DeleteAcademySavedReview(recent[1]))
assert(S.GetAcademyReviewByID(recent[1]) and not select(4,S.GetAcademyReviewByID(recent[1])))
local existing=_G.DuelsReimaginedCharacterPreferences
_G.DuelsReimaginedCharacterPreferences={}
assert(#S.GetAcademyReviewIDs(false)==0 and #S.GetAcademyReviewIDs(true)==0 and not S.GetAcademyReview())
_G.DuelsReimaginedCharacterPreferences=existing
assert(#S.GetAcademyReviewIDs(false)==5 and S.GetAcademyReview())
-- Migrate legacy notes, including an older entry outside recent five.
local legacy={academyRecorderTest=safe,academyRecorderRevision=42,academyReviewNote={revision=42,text="latest legacy"},academyReviewArchive={}}
for i=1,8 do legacy.academyReviewArchive[i]={record=safe,note=i==8 and "old legacy" or ""} end
_G.DuelsReimaginedCharacterPreferences=legacy
assert(#S.GetAcademyReviewIDs(false)==5 and #S.GetAcademyReviewIDs(true)==2)
local _,_,oldNote=S.GetAcademyReviewByID(S.GetAcademyReviewIDs(true)[2])
assert(oldNote=="old legacy" and legacy.academyRecorderTest==nil)
assert(#S.GetAcademyReviewIDs(true)==2,"migration idempotent")
-- B22: reject partial migrations rather than silently deleting the bad source.
local migrated=_G.DuelsReimaginedCharacterPreferences
local bad={academyRecorderTest=safe,academyRecorderRevision=42,academyReviewNote={revision=41,text="unresolved note"}}
_G.DuelsReimaginedCharacterPreferences=bad
assert(S.GetStorageHealth()=="WARN" and not bad.academyReviews)
assert(#S.GetAcademyReviewIDs(false)==0 and not S.SaveAcademyRecorderTest(safe))
assert(bad.academyReviewNote.text=="unresolved note" and bad.academyRecorderTest==safe and not bad.academyReviews)
bad.academyReviewNote.revision=42
bad.academyReviewArchive={{record=safe,note="preserve"}, {record={},note="invalid source"}}
assert(S.GetStorageHealth()=="WARN" and #S.GetAcademyReviewIDs(false)==0)
assert(not bad.academyReviews and #bad.academyReviewArchive==2)
bad.academyReviewArchive[2]=nil
assert(S.GetStorageHealth()=="SKIP" and not bad.academyReviews)
assert(#S.GetAcademyReviewIDs(true)==2 and S.GetStorageHealth()=="PASS")
assert(not bad.academyReviewArchive and not bad.academyReviewNote)
local corrupt={academyReviews={version=1,nextID=1,recent={{id=1,record=safe},{id=1,record=safe}},saved={}}}
_G.DuelsReimaginedCharacterPreferences=corrupt
assert(S.GetStorageHealth()=="WARN" and not S.SaveAcademyRecorderTest(safe))
assert(#corrupt.academyReviews.recent==2 and corrupt.academyReviews.nextID==1)
-- A damaged saved entry used to fall through to a matching recent
-- entry (non-table) or normalize a bad note to empty, allowing implicit
-- overwrite. Refuse targeted writes and retain the original value.
do
    local fixture={academyReviews={version=1,nextID=2,
        recent={{id=2,record=safe},{id=1,record=safe}},saved={}}}
    _G.DuelsReimaginedCharacterPreferences=fixture
    local store=fixture.academyReviews
    for _,badEntry in ipairs({false,"preserve malformed saved value",
        {record=safe,note=string.rep("x",2001)},{record=safe,note={legacy="preserve"}}})do
        store.saved[2]=badEntry
        assert(S.GetStorageHealth()=="WARN")
        assert(not S.GetAcademyReviewByID(2) and not S.GetAcademyReviewSummary(2))
        assert(not S.SaveAcademyReviewNote(2,"replacement"))
        assert(not S.SetAcademyReviewFavorite(2,true))
        assert(store.saved[2]==badEntry and #store.recent==2 and store.nextID==2)
        assert(S.GetAcademyReviewByID(1),"unrelated valid review remains readable")
    end
    store.saved[2]={record=safe,note="restored original"}
    assert(S.GetStorageHealth()=="PASS")
    local _,_,note=S.GetAcademyReviewByID(2);assert(note=="restored original")
    assert(S.SaveAcademyReviewNote(2,"intentional edit"))
    assert(select(3,S.GetAcademyReviewByID(2))=="intentional edit")
end
print("Review damaged saved entry protection: PASS (malformed values, notes, targeted refusal, unaffected review and restored edit)")
_G.DuelsReimaginedCharacterPreferences=migrated
local priorAccount=_G.DuelsReimaginedDB
_G.DuelsReimaginedDB="malformed root fixture"
S.SetWidgetPosition(123,456)
assert(_G.DuelsReimaginedDB=="malformed root fixture" and S.GetStorageHealth()=="WARN")
_G.DuelsReimaginedDB=priorAccount
-- Local automatic records validate separately from manual five-minute tests.
safe.scope="LOCAL";safe.elapsed=600000
assert(ns.CombatRecorder.ValidateTestRecord(safe))
safe.scope="LOCAL_TEST";assert(not ns.CombatRecorder.ValidateTestRecord(safe))
safe.scope="LOCAL";assert(S.SaveAcademyRecorderTest(safe))
assert(#S.GetAcademyReviewIDs(false)==5 and #S.GetAcademyReviewIDs(true)==2)
-- Real Settings owner: bookmarks are independent of note preservation.
do
    local _,id=S.GetAcademyReview()
    assert(S.SetAcademyReviewFavorite(id,true))
    assert(S.GetAcademyReviewSummary(id).favorite)
    assert(S.SaveAcademyReviewNote(id,"") and S.SetAcademyReviewFavorite(id,false))
    assert(S.GetAcademyReviewSummary(id) and not S.GetAcademyReviewSummary(id).saved)
    assert(S.SetAcademyReviewFavorite(id,true))
    assert(S.SaveAcademyReviewNote(id,"keep this note"))
    assert(S.SetAcademyReviewFavorite(id,false))
    local _,_,note,saved,favorite=S.GetAcademyReviewByID(id)
    assert(note=="keep this note" and saved and not favorite)
    assert(S.SetAcademyReviewFavorite(id,true))
    for i=1,6 do assert(S.SaveAcademyRecorderTest(safe)) end
    assert(S.GetAcademyReviewSummary(id).favorite)
    assert(S.SetAcademyReviewFavorite(id,false) and S.GetAcademyReviewByID(id))
    assert(not S.SetAcademyReviewFavorite(-1,true))
    print("Favorite Duels: PASS (bookmark, note preservation, rotation, invalid ID)")
end
print("Combat Review: automatic lifecycle, five-slot rotation, note retention, deletion, migration and character isolation contracts passed")


-- Direct page lifecycle with an isolated dashboard stub. Recorder and storage
-- contracts above exercise real production modules; the page mock verifies
-- routing and empty/reopen behavior, not native WoW visual fidelity.
do
    local function Region(parent)
        local r={parent=parent,w=900,h=600,shown=true,children={},offset=0}
        if parent then parent.children[#parent.children+1]=r end
        function r:SetSize(w,h)self.w,self.h=w,h end
        function r:SetWidth(w)self.w=w end
        function r:SetHeight(h)self.h=h end
        function r:GetWidth()return self.w end
        function r:GetHeight()return self.h end
        function r:SetText(t)self.text=t end
        function r:GetStringHeight()return 32 end
        function r:SetVerticalScroll(v)self.offset=v end
        function r:GetVerticalScroll()return self.offset end
        function r:Show()self.shown=true end
        function r:Hide()self.shown=false end
        function r:IsVisible()return self.shown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible()) end
        function r:SetScript(k,fn)self[k]=fn end
        function r:HookScript(k,fn)self[k]=fn end
        for _,k in ipairs({"SetAllPoints","ClearAllPoints","SetPoint","SetWordWrap","SetJustifyH","EnableMouseWheel","SetClipsChildren","SetScrollChild"}) do r[k]=function()end end
        return r
    end
    CreateFrame=function(_,_,parent)return Region(parent)end
    ns.Window={content=Region()}
    ns.Style.Text=function(parent,value)local r=Region(parent);r:SetText(value);return r end
    ns.Style.Skin=function()end;ns.Style.ConstrainText=function()end
    ns.Chrome={Divider=function(parent)return Region(parent)end}
    ns.Widgets.ScrollBar=function(parent)local r=Region(parent);r.Refresh=function()end;return r end
    ns.Settings=S
    local builds,resets,layouts,recordSets=0,0,0,0
    local real=ns.CombatReviewDashboard
    ns.CombatReviewDashboard={New=function(parent)
        builds=builds+1;local f=Region(parent)
        return {frame=f,Layout=function()layouts=layouts+1;return 800 end,
            ResetSelection=function()resets=resets+1 end,
            SetRecord=function(r,revision,note)assert(r and revision);recordSets=recordSets+1;f:Show() end}
    end}
    local page=ns.CombatReviewPage
    local existing=_G.DuelsReimaginedCharacterPreferences
    _G.DuelsReimaginedCharacterPreferences={}
    page.Show("combat-review");assert(builds==0 and #ns.Window.content.children==1)
    page.Show(nil);assert(not ns.Window.content.children[1].shown)
    _G.DuelsReimaginedCharacterPreferences=existing
    page.Show("combat-review");assert(builds==1 and layouts>0 and recordSets>0)
    page.Show(nil);page.Show("combat-review");assert(builds==1 and resets>0)
    page.Show("class-mastery");assert(not ns.Window.content.children[1].shown)
    ns.CombatReviewDashboard=real
    print("Direct Combat Review page: empty, recorded, reopen, frame reuse and removed route passed")
end

-- Structural guard for the approved library migration (not live UI evidence).
do
    local f=assert(io.open(root.."/UI/CombatReviewDashboard.lua","r"));local src=f:read("*a");f:close()
    assert(src:find("ns.HistoryScroll.Create(selector",1,true))
    assert(src:find("library.list.Configure",1,true) and src:find("viewport:SetScrollChild(content)",1,true))
    assert(not src:find("local cw=(width-24)/5",1,true))
    assert(src:find("ns.CombatReviewUI.New(content)",1,true),"real note owner restored")
    for _,path in ipairs({"UI/CombatReviewDashboard.lua","UI/CombatReviewPage.lua","UI/CombatReviewUI.lua","Core/Commands.lua"}) do
        local f=assert(io.open(root.."/"..path,"r"));local body=f:read("*a");f:close()
        for _,marker in ipairs({"SetFavoriteSample","ToggleFavoritePreview","IsFavoritePreviewActive","favoriteSample","favorite preview","Sample preserved note","TEMPORARY S03","source.SaveAcademyReviewNote(id,text)"}) do
            assert(not body:find(marker,1,true),"S03 sample remains: "..path.." / "..marker)
        end
    end
    print("Recording library structure: PASS")
end

-- Exact persisted join: old and private test recordings never acquire a link.
do
    local S=isolated.Settings
    local record={}
    for k,value in pairs(safe) do record[k]=value end
    record.scope="LOCAL";record.client="retail";record.historyID="run-123:8";record.historyOwner="Player-1-ABC"
    local valid=assert(ns.CombatRecorder.ValidateTestRecord(record))
    assert(valid.historyID==record.historyID and valid.historyOwner==record.historyOwner)
    assert(S.SaveAcademyRecorderTest(valid))
    local _,id=S.GetAcademyReview()
    assert(S.FindAcademyReviewForHistory(record.historyID,record.historyOwner,"retail")==id)
    assert(not S.FindAcademyReviewForHistory(record.historyID,"Player-1-OTHER","retail"))
    assert(not S.FindAcademyReviewForHistory(record.historyID,record.historyOwner,"forever"))
    assert(not S.FindAcademyReviewForHistory("run-124:8",record.historyOwner,"retail"))
    assert(S.SetAcademyReviewFavorite(id,true))
    assert(S.FindAcademyReviewForHistory(record.historyID,record.historyOwner,"retail")==id)
    local other={};for k,value in pairs(record) do other[k]=value end
    other.historyID=nil;other.historyOwner=nil
    for i=1,6 do assert(S.SaveAcademyRecorderTest(other)) end
    assert(S.FindAcademyReviewForHistory(record.historyID,record.historyOwner,"retail")==id,"saved-only link survives rotation")
    assert(S.DeleteAcademySavedReview(id))
    assert(not S.FindAcademyReviewForHistory(record.historyID,record.historyOwner,"retail"),"deleted link unavailable")
    record.scope="LOCAL_TEST";record.elapsed=2000
    local private=assert(ns.CombatRecorder.ValidateTestRecord(record))
    assert(not private.historyID and not private.historyOwner)
    record.scope="LOCAL";record.historyID="run-0001:8"
    assert(not assert(ns.CombatRecorder.ValidateTestRecord(record)).historyID)
    print("Review history identity: PASS (scope, owner, client, run, rotation, deletion, legacy)")
end

do
    local A=ns.CombatReviewAnalysis
    local r={client="retail",outcome="won",elapsed=12000,rows={
        {ms=1000,id=589,name="Pain",event="success"},
        {ms=2000,id=8092,name="Blast",event="success"},
        {ms=5000,id=17,name="Shield",event="success"},
        {ms=6000,id=2061,name="Heal",event="success"},
        {ms=8000,id=8122,name="Fear",event="success"}},
        evidence={samples={{ms=1000,health=90,power=80},{ms=4000,health=75},
            {ms=5000,health=32},{ms=6000},{ms=11000,health=50}},cooldowns={}}}
    local analysis=A.Analyze(r);local s=A.Story(r,analysis)
    assert(s.firstDefense==r.rows[3] and s.defenseHealth==32)
    assert(s.drop and s.drop.amount==43 and s.low.health==32)
    assert(A.ContextAt(analysis,6000).health==nil and A.ContextAt(analysis,9000)==nil,"do not carry forward missing/stale samples")
    for i=2,#s.moments do assert(s.moments[i].ms>=s.moments[i-1].ms) end
    assert(s.moments[#s.moments].kind=="result" and s.moments[#s.moments].ms==12000)
    assert(#r.rows==5 and r.rows[1].title==nil,"projection is read-only")
    local empty=A.Story({client="forever",outcome="unknown",elapsed=0,rows={}})
    assert(#empty.moments==1 and empty.moments[1].title=="Outcome unknown" and empty.defenseHealth==nil)
    print("S06 duel story: PASS (stable events, chronology, context gaps, first defensive, read-only)")
end

-- S06 approved player UI: synthetic data stays in offline tests, not the addon.
do
    for _,path in ipairs({"UI/CombatReviewPage.lua","UI/CombatReviewDashboard.lua","UI/CombatReviewUI.lua"}) do
        local f=assert(io.open(root.."/"..path,"r"));local src=f:read("*a");f:close()
        for _,marker in ipairs({"TEMPORARY S06","TrialRecord","trialButton","SetBreakdownPreview","IsBreakdownPreview","Sample Breakdown","VISUAL TEST / SAMPLE","Review defensive timing in the next duel.","elapsed=72000"}) do
            assert(not src:find(marker,1,true),"S06 sample leaked into "..path..": "..marker)
        end
    end
    print("S06 clean player UI: PASS (structural guard)")
end

-- S23 uses the shipped comparison projection; no in-game fixture.
do
    local A=ns.CombatReviewAnalysis
    local a={client="retail",scope="LOCAL",outcome="won",elapsed=12000,rows={{ms=1000,id=589,name="Pain",event="success"},{ms=5000,id=17,name="Shield",event="success"}},
        evidence={class="PRIEST",spec=258,opponentClass="WARRIOR",samples={{ms=0,health=100},{ms=1000,health=80},{ms=2000},{ms=3000,health=30},{ms=4000,health=60},{ms=10000,health=20}}}}
    local b={client="retail",scope="LOCAL",outcome="lost",elapsed=8000,rows={{ms=2000,id=589,name="Pain",event="success"},{ms=6000,id=17,name="Shield",event="success"}},
        evidence={class="PRIEST",spec=258,opponentClass="WARRIOR",samples={{ms=1000,health=75},{ms=2000,health=50},{ms=8000,health=1}}}}
    local c=assert(A.Compare(a,b))
    assert(c.elapsed==12000 and c.sameSpec and c.sameOpponentClass and not c.sameBuild)
    assert(#c.left.points==5 and #c.left.segments==2 and #c.right.segments==1,"missing samples and long gaps break lines")
    assert(c.left.low.health==20 and c.right.low.health==1 and c.left.defense.ms==5000 and c.right.defense.ms==6000)
    assert(#c.shared==2 and c.shared[1].firstLeft.id==c.shared[1].firstRight.id)
    assert(A.ComparisonPriority(a,{client="retail",scope="LOCAL",class="PRIEST",spec=258,opponentClass="WARRIOR"})==3)
    assert(A.ComparisonPriority(a,{client="retail",scope="LOCAL",class="PRIEST",opponentClass="WARRIOR"})==2)
    assert(A.ComparisonPriority(a,{client="retail",scope="LOCAL",class="PRIEST",spec=258})==1)
    assert(not A.ComparisonPriority(a,{client="forever",scope="LOCAL"}))
    b.scope="LOCAL_TEST";assert(not A.Compare(a,b));b.scope="LOCAL"
    b.evidence=nil;b.rows={};c=assert(A.Compare(a,b))
    assert(not c.right.low and not c.right.defense and #c.right.points==0 and #c.shared==0)
    assert(a.rows[1].name=="Pain" and #a.evidence.samples==6)
    -- Exercise the real renderer with a minimal detached native-frame mock.
    -- In particular, absent left evidence must never inherit the right
    -- timeline target through Lua's nil-falling and/or expression.
    local previousCreate,previousStyle=CreateFrame,ns.Style
    local frames={}
    local function Frame(kind,parent)
        local f={kind=kind,parent=parent,shown=true,scripts={},width=1,height=1}
        frames[#frames+1]=f
        function f:ClearAllPoints()end
        function f:SetPoint(...)self.point={...}end
        function f:SetSize(w,h)self.width,self.height=w,h end
        function f:SetHeight(h)self.height=h end
        function f:Hide()self.shown=false end
        function f:Show()self.shown=true end
        function f:SetShown(v)self.shown=not not v end
        function f:SetText(v)self.text=v end
        function f:SetEnabled(v)self.enabled=v end
        function f:SetScript(k,v)self.scripts[k]=v end
        function f:CreateTexture()return Frame("texture",self)end
        for _,k in ipairs({"SetJustifyH","SetJustifyV","SetWordWrap","SetTexture","SetTexCoord","SetTextColor","SetColorTexture"})do f[k]=function()end end
        return f
    end
    CreateFrame=function(kind,_,parent)return Frame(kind,parent)end
    ns.Style={color={body={},goldDim={},window={},text={1,1,1},pale={1,1,1},muted={.5,.5,.5}},
        Skin=function()end,ConstrainText=function()end,Text=function(parent)return Frame("label",parent)end,
        Action=function(parent)local f=Frame("button",parent);f.label=Frame("label",f);return f end}
    local temp={Style=ns.Style,CombatReviewAnalysis=A}
    assert(loadfile(root.."/UI/CombatComparisonUI.lua"))("DuelsReimagined",temp)
    local clicked={}
    local view=temp.CombatComparisonUI.New(Frame("root"),function(id,ms,row)clicked[#clicked+1]={id=id,ms=ms,row=row}end)
    local empty={client="retail",scope="LOCAL",outcome="unknown",elapsed=12000,rows={}}
    local comparison=assert(A.Compare(empty,a))
    assert(view.Draw(560,36,empty,101,a,102,comparison,1,1)>36)
    local left,right
    for _,f in ipairs(frames)do
        if f.kind=="button" and f.shown and f.id==101 and f.label.text=="Not observed" then
            assert(f.enabled==false and f.ms==nil);left=f
        elseif f.kind=="button" and f.shown and f.id==102 and f.label.text=="5.0s" then right=f end
    end
    assert(left and right and right.enabled)
    left.scripts.OnClick(left);assert(#clicked==0)
    right.scripts.OnClick(right);assert(#clicked==1 and clicked[1].id==102 and clicked[1].ms==5000)
    view.Hide(true);right.scripts.OnClick(right);assert(#clicked==1,"hidden target released")
    assert(view.Draw(400,36,empty,101,nil,nil,nil,1,0)>36)
    view.Hide(true)
    CreateFrame=previousCreate;ns.Style=previousStyle
    print("S23 comparison: PASS (unequal lengths, gaps, no missing-value guesses, exact spells, selection priority, scope and renderer click isolation)")
end

-- Accepted S23 visual preview must not ship. Keep offline comparison tests.
for _,path in ipairs({"UI/CombatComparisonUI.lua","UI/CombatReviewDashboard.lua"})do
    local file=assert(io.open(root.."/"..path,"r"));local source=file:read("*a");file:close()
    for _,marker in ipairs({"VisualPreview","comparisonPreview","Preview two sample duels","TEMPORARY S23 VISUAL PREVIEW"})do
        assert(not source:find(marker,1,true),"S23 preview leaked into "..path)
    end
end

-- S24 production schema, projection and exact-ID writer exercised against
-- a detached, deliberately synthetic policy. The shipped policy remains
-- empty until real client/build attribution evidence is reviewed.
do
    local M=ns.CombatReviewMetrics
    local rec={version=1,scope="LOCAL",state="Completed",client="retail",outcome="won",elapsed=60000,rows={},
        failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=10,evidence={build="12345"},
        historyID="run-1:2",historyOwner="Player-1-Me"}
    local value={version=1,source="BLIZZARD_METER",client="retail",build="12345",rule="detached-policy",
        totals={damage=120,taken=80,healing=0},spells={damage={{id=17,amount=80},{id=589,amount=40}}},
        distribution={direct=80,periodic=40,pet=0,other=0},seconds=30}
    assert(not M.Validate(rec,value),"shipped policy must remain closed")
    local P=M.NewPolicy({retail={["12345"]={rule="detached-policy",metrics={damage=true,taken=true,healing=true,absorbs=true},
        spells={damage=true},distribution=true,duration=true}}})
    for k,v in pairs(M)do if P[k]==nil then P[k]=v end end
    local safe=assert(P.Validate(rec,value));rec.metrics=safe
    local v=P.Project(rec);assert(v.status=="partial" and v.dps==4 and v.rows[3].amount==0 and v.rows[4].amount==nil)
    assert(v.spells.damage.complete and v.distribution.periodic==40)
    assert(P.Compare(rec,rec).rows[4].key=="dps")
    assert(M.Format(248420)=="248,420" and M.Format(0)=="0" and M.Format(nil)=="Not recorded")
    value.spells.damage[2].id=17
    assert(not P.Validate(rec,value).spells.damage,"duplicate spells rejected independently")
    value.spells.damage[2].id=589;value.spells.damage[2].amount=39
    local partial=P.Validate(rec,value);local partialRecord={scope=rec.scope,state=rec.state,client=rec.client,
        elapsed=rec.elapsed,outcome=rec.outcome,evidence=rec.evidence,metrics=partial}
    assert(not P.Project(partialRecord).spells.damage.complete)
    value.spells.damage[2].amount=40;value.distribution.pet=1
    assert(not P.Validate(rec,value).distribution,"overlapping classifications rejected")
    value.distribution.pet=0;value.seconds=61;assert(not P.Validate(rec,value).seconds);value.seconds=30
    value.build="wrong";assert(not P.Validate(rec,value));value.build="12345"
    rec.scope="LOCAL_TEST";assert(not P.Validate(rec,value));rec.scope="LOCAL"
    rec.outcome="fled";assert(not P.Validate(rec,value));rec.outcome="won"
    rec.metrics=nil
    local previousDB=_G.DuelsReimaginedCharacterPreferences
    _G.DuelsReimaginedCharacterPreferences={}
    -- Both actual Settings and recorder validators use the same detached policy.
    ns.CombatReviewMetrics=P;isolated.CombatReviewMetrics=P
    local saved,id=S.SaveAcademyRecorderTest(rec);assert(saved and id)
    local original=assert(S.GetAcademyReviewByID(id))
    assert(S.SaveAcademyReviewNote(id,"preserve note"))
    assert(S.SetAcademyReviewFavorite(id,true))
    local wrong=ns.CombatRecorder.ValidateTestRecord(rec);wrong.historyID="run-1:3"
    assert(not S.AttachAcademyReviewMetrics(id,wrong,value))
    assert(S.AttachAcademyReviewMetrics(id,original,value))
    local out,_,note,pinned,favorite=S.GetAcademyReviewByID(id)
    assert(out.metrics.totals.damage==120 and note=="preserve note" and pinned and favorite)
    assert(not S.AttachAcademyReviewMetrics(id,original,value),"never overwrite")
    assert(S.DeleteAcademySavedReview(id))
    assert(S.GetAcademyReviewByID(id).metrics.totals.damage==120,"recent copy updated too")
    for i=1,6 do assert(S.SaveAcademyRecorderTest(rec))end
    assert(not S.GetAcademyReviewByID(id) and not S.AttachAcademyReviewMetrics(id,original,value),"never recreate expired record")
    -- Render actual production panels with a detached policy and frame mock.
    local previousCreate=CreateFrame
    local frames={}
    local function Frame(kind,parent)
        local f={kind=kind,parent=parent,shown=true,scripts={},width=1,height=1}
        frames[#frames+1]=f
        function f:ClearAllPoints()end
        function f:SetPoint(...)self.point={...}end
        function f:SetSize(w,h)self.width,self.height=w,h end
        function f:SetHeight(h)self.height=h end
        function f:Hide()self.shown=false end
        function f:Show()self.shown=true end
        function f:SetShown(v)self.shown=not not v end
        function f:SetText(v)self.text=v end
        function f:SetEnabled(v)self.enabled=v end
        function f:SetScript(k,v)self.scripts[k]=v end
        function f:CreateTexture()return Frame("texture",self)end
        for _,k in ipairs({"SetJustifyH","SetJustifyV","SetWordWrap","SetTexture","SetTexCoord","SetTextColor","SetColorTexture"})do f[k]=function()end end
        return f
    end
    CreateFrame=function(kind,_,parent)return Frame(kind,parent)end
    local temp={CombatReviewMetrics=P,Style={color={body={},goldDim={},window={},text={1,1,1},pale={1,1,1},muted={.5,.5,.5}},
        Skin=function()end,ConstrainText=function()end,Text=function(parent)return Frame("label",parent)end,
        Action=function(parent)local f=Frame("button",parent);f.label=Frame("label",f);return f end}}
    assert(loadfile(root.."/UI/CombatMetricsUI.lua"))("DuelsReimagined",temp)
    local clicked
    local view=temp.CombatMetricsUI.New(Frame("root"),function(moment)clicked=moment end)
    local cast={id=17,ms=2000,event="success"}
    rec.metrics=assert(P.Validate(rec,value))
    assert(view.Draw(560,100,rec,{activations={{row=cast}}},false)>300)
    local count,enabled=0,0
    for _,f in ipairs(frames)do
        if f.kind=="button" and f.shown then
            count=count+1
            if f.enabled then enabled=enabled+1;f.scripts.OnClick(f);assert(clicked.row==cast) end
        end
    end
    assert(count==2 and enabled==1,"only observed exact spell activation is clickable")
    view.Hide();clicked=nil
    for _,f in ipairs(frames)do if f.kind=="button" then f.scripts.OnClick(f);assert(not clicked) end end
    rec.metrics=nil;assert(view.Draw(400,0,rec,{},false)==98)
    CreateFrame=previousCreate
    ns.CombatReviewMetrics=M;isolated.CombatReviewMetrics=nil
    _G.DuelsReimaginedCharacterPreferences=previousDB
    print("S24 metrics: PASS (closed release policy, partial/zero values, spell sums, classification, duration, exact identity, saved/recent updates, notes and expiry)")
end

-- Release rehearsal: the actual build policy prevents all live recording and
-- peer subscriptions. Keep existing enabled-feature fixture coverage above.
do
    local oldCreate,oldBuild=CreateFrame,GetBuildInfo
    for _,client in ipairs({"retail","forever"})do
        local events,frames=0,0
        GetBuildInfo=function()return "fixture","fixture","fixture",client=="retail" and 120107 or 16001 end
        CreateFrame=function()
            frames=frames+1
            return {SetScript=function()end,RegisterEvent=function()events=events+1 end,
                RegisterUnitEvent=function()events=events+1 end,UnregisterAllEvents=function()end}
        end
        local function forbidden()error("Postponed feature accessed live dependency")end
        local d={DuelDetection={Subscribe=forbidden,GetSnapshot=forbidden},
            Settings={SaveAcademyRecorderTest=forbidden,GetAcademyRecorderTest=forbidden,
                GetAcademyReviewIDs=forbidden,GetAcademyReviewByID=forbidden},
            Communication={Subscribe=forbidden,Send=forbidden},Style={color={}},Widgets={},
            Search={entries={["page:review:combat-review"]={}}}}
        for _,name in ipairs({"Core/RuntimeSafety","Core/Client","Core/ReleaseFeatures","Core/CombatRecorder",
            "Core/DualReview","UI/CombatReviewPage","UI/QuickActions","UI/ActionWheel","UI/HandbookContent","UI/PatchNotesData"})do
            assert(loadfile(root.."/"..name..".lua"))("DuelsReimagined",d)
        end
        assert(d.Client.Kind()==client and d.Client.CombatReviewEnabled==false)
        local R,D,W=d.CombatRecorder,d.DualReview,d.ActionWheel
        assert(not R.Start() and not R.EnableAutomatic())
        local res=R.GetResources();assert(not res.active and res.subscriptions==0 and res.automaticSubscriptions==0 and res.timers==0)
        assert(not D.BeginAutomatic({}) and not D.FinishAutomatic({}) and not D.CanCommunicate() and not D.Share(1))
        assert(D.GetDiagnosticResources().sessions==0 and D.GetDiagnosticResources().timers==0)
        assert(events==0 and frames==1 and not d.CombatReviewPage)
        assert(not d.QuickActions.GetLatestReview())
        assert(not W.GetDispatch("REVIEW") and not W.GetDispatch("LASTREVIEW"))
        local raw={"REVIEW","HISTORY","OPTIONS","TOURNAMENTS","HALL","PROFILE"}
        local projected=assert(W.ValidateLayout(raw,client=="retail"))
        assert(projected[1]=="LEADERBOARD" and raw[1]=="REVIEW" and projected[2]=="HISTORY")
        assert(W.DefaultLayout()[1]=="LEADERBOARD" and not W.AssignLayout(projected,1,"LASTREVIEW",client=="retail"))
        local chapters=d.HandbookChapters(client=="retail")
        assert(#chapters==(client=="retail" and 11 or 10))
        for _,ch in ipairs(chapters)do
            assert(ch.key~="review")
            for _,spread in ipairs(ch.spreads)do
                for _,step in ipairs(spread.steps)do assert(not step[2]:find("Combat Review",1,true)) end
                assert(not spread.tip:find("Combat Review",1,true))
            end
        end
        assert(#d.PatchNotesData[1].features==3)
        for _,feature in ipairs(d.PatchNotesData[1].features)do assert(feature.target~="page:review:combat-review")end
    end
    CreateFrame,GetBuildInfo=oldCreate,oldBuild
    print("Combat Review release pause: PASS (both clients, no events/peer subscriptions, no access, preserved wheel source layout, release handbook/notes)")
end
