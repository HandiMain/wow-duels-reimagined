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
for _,path in ipairs({"Core/CombatCapabilities","Core/CombatRecorder",
    "Core/CombatRecorderSelfTest","Core/AbilityKnowledge","Core/TalentPlanner","Core/CombatReviewAnalysis","UI/CombatProbeUI",
    "UI/CombatReviewUI","UI/CombatReviewDashboard","UI/ClassBuildsUI","UI/ClassMasteryUI","UI/AcademyUI"}) do
    assert(loadfile(root.."/"..path..".lua"))("DuelsReimagined",ns)
end
assert(ns.AcademyUI and ns.ClassMasteryUI and ns.CombatReviewUI and ns.CombatProbeUI)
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
assert(ns.AbilityKnowledge.RunHandbookTest())
assert(ns.TalentPlanner.RunSelfTest())
do
    local P=ns.TalentPlanner
    local g=P.Graph("forever","PRIEST")
    local ranks=P.Presets("forever","PRIEST",258)[1].ranks
    local ids,byNode={},{}
    for spell,n in pairs(g.nodes) do
        ids[#ids+1]=n.node
        byNode[n.node]={entryIDs={spell},activeRank=ranks[spell] or 0,currentRank=ranks[spell] or 0,maxRanks=n.cap,groupIDs={},visibleEdges={},isVisible=true}
    end
    for group,list in pairs(g.groups) do
        for _,id in ipairs(list) do table.insert(byNode[g.nodes[id].node].groupIDs,group) end
    end
    for _,edge in ipairs(g.edges) do
        table.insert(byNode[g.nodes[edge[1]].node].visibleEdges,{type=3,targetNode=g.nodes[edge[2]].node})
    end
    local oldTraits,oldTalents,oldSpecs=C_Traits,C_ClassTalents,C_SpecializationInfo
    C_ClassTalents={GetActiveConfigID=function()return 1 end}
    C_SpecializationInfo=nil
    C_Traits={GetTreeNodes=function()return ids end,GetNodeInfo=function(_,id)return byNode[id] end,
        GetEntryInfo=function(_,id)return {definitionID=id}end,GetDefinitionInfo=function(id)return {spellID=id}end}
    assert(P.ReadForever("forever","PRIEST"),"matching reference graph")
    local n=byNode[g.nodes[15326].node];local cap=n.maxRanks;n.maxRanks=cap+1
    assert(not P.ReadForever("forever","PRIEST"),"changed max rank rejected");n.maxRanks=cap
    local group=n.groupIDs;n.groupIDs=nil
    assert(not P.ReadForever("forever","PRIEST"),"missing group evidence rejected");n.groupIDs=group
    local edge=byNode[g.nodes[g.edges[1][1]].node];local e=edge.visibleEdges;edge.visibleEdges={}
    assert(not P.ReadForever("forever","PRIEST"),"missing prerequisite rejected");edge.visibleEdges=e
    n.currentRank=0;assert(P.ReadForever("forever","PRIEST").staged)
    C_Traits,C_ClassTalents,C_SpecializationInfo=oldTraits,oldTalents,oldSpecs
    print("Talent planner: matching native fixture, rank, edge and group mismatch gates passed")
end
assert(ns.CombatReviewUI.RunSelfTest())
assert(ns.CombatReviewAnalysis.RunSelfTest())
local old={version=1,scope="LOCAL_TEST",state="Completed",client="retail",outcome="lost",elapsed=2000,rows={},failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=10}
assert(ns.CombatRecorder.ValidateTestRecord(old).evidence==nil)
old.evidence={samples={{ms=0,health=100,power=0,powerType=0},{ms=1000,health=101,power=40,powerType=13}},cooldowns={{ms=0,id=589,duration=15,onGCD=false,enabled=true},{ms=1000,id=17,duration=0/0}}}
local safe=assert(ns.CombatRecorder.ValidateTestRecord(old))
assert(safe.evidence.samples[1].power==0 and safe.evidence.samples[2].health==nil and safe.evidence.samples[2].powerType==13)
assert(safe.evidence.cooldowns[1].duration==15 and safe.evidence.cooldowns[2].duration==nil)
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
assert(recorder.IsActive() and frame.events.UNIT_SPELLCAST_SUCCEEDED)
clock=11;frame.OnEvent(frame,"UNIT_SPELLCAST_SUCCEEDED","player","auto",589)
clock=12;Publish({state="finishing",active={id=2}})
assert(not frame.events.UNIT_SPELLCAST_SUCCEEDED)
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
assert(ns.AcademyUI.RunSelfTest())
Idle()
assert(checks["Combat capability probe"] and checks["Academy layout geometry"])
assert(checks["Personal combat recorder / isolated QA"] and checks["Academy / handbook data"])
print("Restored Academy contracts: PASS (idle load, recorder fixtures, catalogue, handbook, review projection and geometry)")

-- Actual Settings owner, isolated character root, old-record preservation,
-- bounded archive, detached reads, stale note rejection, character isolation.
local isolated={CombatRecorder=ns.CombatRecorder,TalentPlanner=ns.TalentPlanner}
_G.DuelsReimaginedDB={};_G.DuelsReimaginedCharacterPreferences={}
assert(loadfile(root.."/Core/Settings.lua"))("DuelsReimagined",isolated)
local loader=frames[#frames];loader.OnEvent(loader,"ADDON_LOADED","DuelsReimagined")
local S=isolated.Settings
do
    local g=ns.TalentPlanner.Graph("forever","PRIEST")
    local preset=ns.TalentPlanner.Presets("forever","PRIEST",258)[1]
    local value={client="forever",class="PRIEST",spec=258,graph=g.key,name="Tanky draft",ranks=preset.ranks}
    local id=assert(S.SaveTalentTemplate(value))
    assert(#S.GetTalentTemplates("forever","PRIEST",258)==1)
    local detached=S.GetTalentTemplates("forever","PRIEST",258)[1];detached.ranks[15326]=1
    assert(S.GetTalentTemplates("forever","PRIEST",258)[1].ranks[15326]==5)
    value.name="Renamed";assert(S.SaveTalentTemplate(value,id)==id)
    assert(S.GetTalentTemplates("forever","PRIEST",258)[1].name=="Renamed")
    local second=assert(S.SaveTalentTemplate(value));assert(second~=id)
    assert(#S.GetTalentTemplates("forever","PRIEST",257)==0)
    local db=_G.DuelsReimaginedCharacterPreferences;_G.DuelsReimaginedCharacterPreferences={}
    assert(#S.GetTalentTemplates("forever","PRIEST",258)==0);_G.DuelsReimaginedCharacterPreferences=db
    assert(#S.GetTalentTemplates("forever","PRIEST",258)==2)
    assert(not S.DeleteTalentTemplate("forever","PRIEST",257,id))
    assert(S.DeleteTalentTemplate("forever","PRIEST",258,id))
    value.ranks={[15473]=1};assert(not S.SaveTalentTemplate(value))
    value.ranks=preset.ranks;value.graph="old";assert(not S.SaveTalentTemplate(value))
    print("Virtual talent template storage: detached reads, rename, duplicate, delete, invalid tree and character isolation passed")
end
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
-- Local automatic records validate separately from manual five-minute tests.
safe.scope="LOCAL";safe.elapsed=600000
assert(ns.CombatRecorder.ValidateTestRecord(safe))
safe.scope="LOCAL_TEST";assert(not ns.CombatRecorder.ValidateTestRecord(safe))
safe.scope="LOCAL";assert(S.SaveAcademyRecorderTest(safe))
assert(#S.GetAcademyReviewIDs(false)==5 and #S.GetAcademyReviewIDs(true)==2)
print("Expanded Academy: automatic lifecycle, five-slot rotation, note retention, deletion, migration and character isolation contracts passed")


-- Construct the actual Class Mastery renderer in an isolated geometry model.
-- Font wrapping is approximate: checks layout contracts, not rendered fidelity.
do
    local M=ns.ClassMasteryUI
    local narrow,normal,large=M.OverviewMetrics(620),M.OverviewMetrics(950),M.OverviewMetrics(1600)
    assert(narrow.banner<=normal.banner and normal.banner<large.banner)
    assert(normal.story<large.story and normal.lessons<large.lessons)
    local function Region(parent,size)
        local r={parent=parent,w=1,h=1,x=0,y=0,shown=true,children={},fontSize=size or 14}
        if parent then parent.children[#parent.children+1]=r end
        function r:SetParent(p)
            if self.parent then for i,c in ipairs(self.parent.children) do if c==self then table.remove(self.parent.children,i);break end end end
            self.parent=p;p.children[#p.children+1]=self
        end
        function r:GetFrameLevel()return self.level or (self.parent and self.parent:GetFrameLevel()+1 or 0) end
        function r:SetFrameLevel(level)self.level=level end
        function r:ClearAllPoints()end
        function r:SetPoint(a,p,b,x,y) self.x=x or 0;self.y=-(y or 0) end
        function r:SetSize(w,h) self.w=w;self.h=h end
        function r:SetWidth(w)self.w=w end
        function r:SetHeight(h)self.h=h end
        function r:GetWidth()return self.w end
        function r:GetHeight()return self.h end
        function r:SetText(s)self.text=s end
        function r:GetStringHeight()
            local value=(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            local perLine=math.max(1,math.floor(self.w/(self.fontSize*.56)))
            local n=0
            for line in (value.."\n"):gmatch("(.-)\n") do n=n+math.max(1,math.ceil(#line/perLine)) end
            return n*(self.fontSize+2)
        end
        function r:SetTexture(s)self.texture=s end
        function r:SetVerticalScroll(v)self.offset=v end
        function r:GetVerticalScroll()return self.offset or 0 end
        function r:SetScrollChild(c)self.scrollChild=c end
        function r:EnableMouseWheel()end
        function r:SetClipsChildren()end
        function r:SetTexCoord(...)self.uv={...}end
        function r:SetShown(b)self.shown=not not b end
        function r:Show()self.shown=true end
        function r:Hide()self.shown=false end
        function r:IsShown()return self.shown end
        function r:GetText()return self.text or "" end
        function r:SetEnabled(v)self.enabled=v end
        function r:CreateLine()return Region(self)end
        function r:SetScript(k,fn)self[k]=fn end
        function r:HookScript()end
        function r:UnregisterAllEvents()end
        function r:RegisterEvent()end
        function r:CreateTexture()return Region(self)end
        for _,name in ipairs({"SetWordWrap","SetJustifyV","SetJustifyH","SetSpacing","SetTextColor","SetVertexColor","SetColorTexture","SetAllPoints","SetGradientAlpha","EnableMouse","SetAutoFocus","SetMaxLetters","ClearFocus","SetFocus","HighlightText","SetMultiLine","SetAlpha","SetDesaturated","SetStartPoint","SetEndPoint","SetThickness"}) do r[name]=function()end end
        return r
    end
    local function Mask()return {regions={},SetAlpha=function()end} end
    local col={1,.8,.5}
    local style=ns.Style
    for _,key in ipairs({"pale","text","muted","gold","goldDim","nav","window"}) do style.color[key]=col end
    style.Skin=function()return Mask()end;style.SkinMask=Mask;style.FeedbackOverlay=Mask
    style.Text=function(p,text,size) local l=Region(p,size);l:SetText(text);return l end
    style.Action=function(p,text) local b=Region(p);b.label=style.Text(b,text,14);return b end
    style.ConstrainText=function()end
    ns.Widgets.ChoiceControl=function(p) local b=Region(p);b.label=style.Text(b,"",14);return b end
    ns.Widgets.CloseChoices=function()end
    ns.Widgets.ScrollBar=function(p,metrics,offset)
        local b=Region(p);b.Refresh=function()end;b.metrics=metrics;b.offset=offset;return b
    end
    ns.Widgets.OpenChoices=function(_,choices,current,callback)ns.testChoices={choices=choices,current=current,select=callback}end
    local kind,classToken,activeSpec="retail","PRIEST",258
    ns.Client.Kind=function()return kind end;ns.Client.IsRetail=function()return kind=="retail"end
    CreateFrame=function(_,_,parent)return Region(parent)end
    UnitClass=function()return classToken,classToken end
    GetSpecialization=function()return 3 end
    GetSpecializationInfo=function()return activeSpec end
    GetSpellTexture=function(id)return id end
    -- Use distinct test-only texture IDs; these do not assert Blizzard file IDs.
    local specTextures={[256]=900256,[257]=900257,[258]=900258,[63]=900063}
    C_SpecializationInfo={GetSpecializationInfoByID=function(id)
        if specTextures[id] then return id,"Native","Description",specTextures[id] end
    end}
    local treeMode="legacy"
    GetNumTalentTabs=function()return treeMode=="missing" and 0 or 3 end
    GetTalentTabInfo=function(i)
        if treeMode=="legacy" then return "Tree "..i,910000+i,0,"Background" end
        if treeMode=="extended" then return i,"Tree "..i,"Description",920000+i,0 end
    end
    local rootFrame=Region()
    local callbackReset
    local D=M.New(rootFrame,function(reset)callbackReset=reset end)
    D.Open()
    local function VisibleTitle(name)
        for _,p in ipairs(D.frame.children) do
            if p.shown and p.title and p.title.text==name then return p end
        end
    end
    local function VisibleButton(name)
        for _,p in ipairs(D.frame.children) do
            for _,b in ipairs(p.children) do if b.shown and b.label and b.label.text==name and b.OnClick then return b end end
        end
    end
    local function Verify(width,expected)
        local height=D.Layout(width)
        local visible={}
        for _,p in ipairs(D.frame.children) do
            if p.shown and (p.title or p.spellID) then
                assert(p.x>=-1 and p.x+p.w<=width+1 and p.y>=0 and p.y+p.h<=height+1,"overview region out of bounds")
                for _,prev in ipairs(visible) do
                    local overlapX=math.min(p.x+p.w,prev.x+prev.w)-math.max(p.x,prev.x)
                    local overlapY=math.min(p.y+p.h,prev.y+prev.h)-math.max(p.y,prev.y)
                    assert(overlapX<=1 or overlapY<=1,"overview cards overlap")
                end
                visible[#visible+1]=p
            end
        end
        local community=assert(VisibleTitle("Community Perspective"))
        local o=assert(ns.AbilityKnowledge.GetHandbook(kind,"PRIEST",258)).overviewPage
        assert(community.body.text==o.communityDetail,"full editorial summary missing")
        assert(community.w==width and community.body.h>=community.body:GetStringHeight(),"community text does not fit")
        assert(not VisibleButton("Community"),"removed tab still exists")
        local nav=assert(VisibleButton("Overview")).parent
        local visibleTabs=0
        for _,b in ipairs(nav.children) do
            if b.shown and b.label and b.OnClick then
                visibleTabs=visibleTabs+1
                assert(b.x>=0 and b.x+b.w<=nav.w+1 and b.y>=0 and b.y+b.h<=nav.h+1,"tab outside navigation")
            end
        end
        assert(visibleTabs==5)
        local crop={{2,2,60},{2,2,60},{2,2,60},{15,11,44},{2,2,60}}
        for index,name in ipairs({"Overview","Abilities","Builds","Combat","Matchups"}) do
            local b=assert(VisibleButton(name));assert(b.symbol.texture:find("DRMasteryEmblems.png",1,true))
            local x,y=((index-1)%4)*64,math.floor((index-1)/4)*64
            local l,top,size=unpack(crop[index])
            local uv={(x+l+.5)/256,(x+l+size-.5)/256,(y+top+.5)/128,(y+top+size-.5)/128}
            for i=1,4 do assert(math.abs(b.symbol.uv[i]-uv[i])<.00001) end
            assert(b.symbol.w==24 and b.symbol.h==24 and b.symbolRim.w==26 and b.h>=30)
        end
        for index,name in ipairs({"Discipline","Holy","Shadow"}) do
            local b=assert(VisibleButton(name))
            local fallback={17,2050,15407}
            local expectedTexture=kind=="retail" and specTextures[255+index] or
                treeMode=="legacy" and 910000+index or treeMode=="extended" and 920000+index or fallback[index]
            assert(b.symbol.texture==expectedTexture,"native spec icon mismatch")
            assert(b.symbol.w==24 and b.symbol.h==24 and b.symbolRim.w==26 and b.h>=30)
            assert(b.symbol.uv[1]==.07 and b.symbol.uv[2]==.93 and b.symbol.uv[3]==.07 and b.symbol.uv[4]==.93)
        end
        local sources=assert(VisibleTitle("Sources & last reviewed"))
        assert(sources.y>=community.y+community.h-1)
        assert(sources.body.text:find(o.communityContext,1,true))
        for _,entry in ipairs(o.communitySources) do
            for _,field in ipairs(entry) do assert(sources.body.text:find(field,1,true),"community evidence missing") end
        end
        local steps=assert(VisibleTitle("How to win duels"))
        local mistakes=assert(VisibleTitle("Common mistakes"))
        local reminders=assert(VisibleTitle("Key reminders"))
        if width>=900 then assert(steps.y==mistakes.y and steps.y==reminders.y and steps.h==mistakes.h and steps.h==reminders.h) end
        assert(community.y>=reminders.y+reminders.h-1)
        local found={}
        for _,p in ipairs(visible) do if p.spellID then found[p.spellID]=true end end
        for _,id in ipairs(expected) do assert(found[id],"missing featured spell") end
        local count=0;for _ in pairs(found) do count=count+1 end;assert(count==3)
        local artCount=0
        for _,p in ipairs(D.frame.children) do
            for _,r in ipairs(p.children) do
                if r.shown and r.texture and type(r.texture)=="string" and r.texture:find("shadow%-hero%.png") then artCount=artCount+1 end
            end
        end
        assert(artCount==(width>=740 and 1 or 0),"shared artwork count")
        return height
    end
    Verify(950,{34914,8092,47585});Verify(1600,{34914,8092,47585});Verify(620,{34914,8092,47585})
    local holy=assert(VisibleButton("Holy"));holy.OnClick(holy);D.Layout(950)
    assert(VisibleTitle("Guide under review") and not VisibleTitle("Community Perspective"))
    local shadow=assert(VisibleButton("Shadow"));shadow.OnClick(shadow);Verify(950,{34914,8092,47585})
    local function AbilityPanel()
        for _,p in ipairs(D.frame.children) do if p.shown and p.rows and p.detail then return p end end
    end
    local function VerifyAbilities(width,client)
        local height=D.Layout(width,650);local p=assert(AbilityPanel())
        assert(p.y+p.h<=height and p.list.w>0 and p.detail.w>0)
        if width>=740 then assert(p.list.x+p.list.w<=p.detail.x and p.list.y==p.detail.y)
        else assert(p.list.y+p.list.h<=p.detail.y) end
        local ids={};local count=0
        for _,b in ipairs(p.rows) do if b.shown then
            assert(b.lesson and not ids[b.spellID] and b.icon.texture==b.spellID)
            assert(b.y+b.h<=p.canvas.h);ids[b.spellID]=b;count=count+1
        end end
        assert(count>=20 and ids[8092])
        assert(client=="retail" and ids[335467] and not ids[2944] or client=="forever" and ids[2944] and not ids[335467])
        for _,c in ipairs(p.cards) do
            assert(c.y+c.h<=p.detail.h and c.body.h>=c.body:GetStringHeight())
        end
        assert(not VisibleTitle("Community Perspective"))
        return p,ids
    end
    local abilities=assert(VisibleButton("Abilities"));abilities.OnClick(abilities)
    local p,ids=VerifyAbilities(950,"retail")
    assert(p.name.text=="Mind Blast" and p.cards[2].body.text:find("Mind Devourer",1,true))
    local allocated=#p.rows
    p.scroll.OnMouseWheel(p.scroll,-3);assert(p.scroll:GetVerticalScroll()>0)
    local offset=p.scroll:GetVerticalScroll()
    ids[47585].OnClick(ids[47585]);p=VerifyAbilities(950,"retail")
    assert(p.name.text=="Dispersion" and p.scroll:GetVerticalScroll()==offset and #p.rows==allocated)
    VerifyAbilities(620,"retail");VerifyAbilities(1600,"retail")
    kind="forever";D.Open();assert(VisibleButton("Abilities")).OnClick(VisibleButton("Abilities"))
    p,ids=VerifyAbilities(950,"forever");assert(p.name.text=="Mind Blast")
    ids[15407].OnClick(ids[15407]);p=VerifyAbilities(950,"forever")
    assert(p.name.text=="Mind Flay" and p.cards[2].body.text:find("Dark Inspiration",1,true))
    local rankButton
    for _,b in ipairs(p.detail.children) do if b.shown and b.label and b.label.text=="Rank 1 (preview)" then rankButton=b end end
    assert(rankButton and rankButton:GetFrameLevel()>p.detail:GetFrameLevel());rankButton.OnClick(rankButton);assert(#ns.testChoices.choices==6)
    ns.testChoices.select(18807);p=VerifyAbilities(950,"forever");assert(p.icon.spellID==18807)
    VerifyAbilities(620,"forever")
    kind="retail";D.Open();D.Layout(950)
    local overview=assert(VisibleButton("Overview"));overview.OnClick(overview)
    assert(callbackReset==true);Verify(950,{34914,8092,47585})
    kind="forever";D.Open();Verify(950,{589,8092,17});Verify(1600,{589,8092,17});Verify(620,{589,8092,17})
    treeMode="extended";Verify(950,{589,8092,17})
    treeMode="missing";Verify(950,{589,8092,17})
    treeMode="legacy"
    kind="retail";D.Open();Verify(950,{34914,8092,47585})
    -- Exercise the real Builds renderer on both clients and all shared sections.
    local previousSettings=ns.Settings;ns.Settings=S
    local B
    B=ns.ClassBuildsUI.New(rootFrame,function()end,function(icon,_,_,id)icon:SetTexture(specTextures[id])end)
    local function FindControl(frame,label)
        if frame.shown==false then return nil end
        if frame.label and frame.label.text==label and frame.OnClick then return frame end
        for _,child in ipairs(frame.children) do local found=FindControl(child,label);if found then return found end end
    end
    local function CheckBuilds(client)
        local function CheckTree(frame,found)
            for _,b in ipairs(frame.children) do
                if b.badge and b.spellID and b.shown then
                    assert(b.rank.parent==b.badge and b.badge.y>=b.icon.y+b.icon.h)
                    assert(b.badge.y+b.badge.h<=b.h and b.rank.h<=b.badge.h)
                    assert(b.icon.texture==b.spellID and b.rank.text:match("^%d+/%d+$"))
                    found[b.spellID]=true
                end
                CheckTree(b,found)
            end
        end
        for _,width in ipairs({620,950,1600}) do
            local height=B.Layout(client,"PRIEST",258,width,{.6,.4,.8})
            assert(height>0 and B.frame.h==height)
            if client=="forever" then
                local found={};CheckTree(B.frame,found)
                local count=0;for _ in pairs(found) do count=count+1 end;assert(count==52,"all real talent nodes and detached rank badges")
            end
        end
        for _,section in ipairs({"Stats","Gear","Enhancements","Racials","Macros","Talents"}) do
            local button=assert(FindControl(B.frame,section),section);button.OnClick(button)
            assert(B.Layout(client,"PRIEST",258,950,{.6,.4,.8})>0)
        end
        B.Hide();assert(not B.frame:IsShown())
    end
    CheckBuilds("forever");CheckBuilds("retail");ns.Settings=previousSettings
    print("Builds: both client renderers and six sections exercised in isolated layout")
    local shadowTheme=M.ThemeFor("PRIEST",258,"overview")
    assert(shadowTheme.fill[1]==.065 and shadowTheme.fill[2]==.044 and shadowTheme.fill[3]==.090)
    local mageTheme=M.ThemeFor("MAGE",63,"overview")
    assert(mageTheme.fill[3]>mageTheme.fill[1] and mageTheme.fill[2]>mageTheme.fill[1])
    local warriorTheme=M.ThemeFor("WARRIOR",71,"overview")
    assert(warriorTheme.fill[1]>warriorTheme.fill[3])
    for _,cl in ipairs(ns.AbilityKnowledge.Classes("retail")) do
        for _,sp in ipairs(ns.AbilityKnowledge.Specs("retail",cl.key)) do
            local theme=assert(M.ThemeFor(cl.key,sp.id,"featured"))
            for _,rgb in ipairs({theme.fill,theme.edge,theme.light}) do for i=1,3 do assert(rgb[i]>=0 and rgb[i]<=1) end end
            local warning=M.ThemeFor(cl.key,sp.id,"mistakes")
            local reminder=M.ThemeFor(cl.key,sp.id,"reminders")
            assert(warning.edge[1]==.57 and reminder.edge[2]==.49)
        end
    end
    -- Unsupported class must not inherit Priest art, content or spec glyphs.
    classToken,activeSpec="MAGE",63;D.Open();D.Layout(950)
    assert(VisibleTitle("Guide under review") and not VisibleTitle("Community Perspective"))
    assert(VisibleButton("Fire") and not VisibleButton("Shadow"))
    assert(VisibleButton("Fire").symbol.texture==specTextures[63])
    for _,p in ipairs(D.frame.children) do
        for _,r in ipairs(p.children) do
            assert(not (r.shown and type(r.texture)=="string" and r.texture:find("shadow%-hero%.png")))
        end
    end
    -- Test-only fixture: the renderer accepts a non-Priest handbook from the same
    -- lookup without creating another UI. It is never registered in live data.
    local K=ns.AbilityKnowledge;local real=K.GetHandbook
    local sample={title="Mock Fire",tagline="MOCK",checked="TEST",status="TEST",sources={"test-only"},overviewPage={title="Mock introduction",checked="TEST",overview="Mock",win="Mock",featured={{1,"Mock A","Mock"},{2,"Mock B","Mock"},{3,"Mock C","Mock"}},steps={{"Mock","Mock"}},mistakes={"Mock"},reminders={"Mock"},communityDetail="Mock community",communityContext="Mock",sources={},communitySources={}}}
    K.GetHandbook=function(c,cl,sp)if c=="retail" and cl=="MAGE" and sp==63 then return sample end;return real(c,cl,sp)end
    D.Open();D.Layout(950)
    assert(VisibleTitle("Mock introduction") and VisibleTitle("Community Perspective").body.text=="Mock community")
    assert(not VisibleTitle("Master the Void"))
    K.GetHandbook=real
    classToken,activeSpec="PRIEST",258;D.Open();Verify(950,{34914,8092,47585})
    print("Class Mastery: reusable class template, five cropped navigation icons, native spec icons and fallbacks, semantic colors, geometry and client isolation contracts passed")
end
