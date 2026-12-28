-- Exercise actual production resolver, catalogue and pure review projection.
local root="addon/DuelsReimagined/"
local ns={Style={color={}},Widgets={},Client={IsRetail=function()return true end}}
local function Load(path)assert(loadfile(root..path))("DR",ns)end
Load("Core/RuntimeSafety.lua")
Load("Core/AbilityKnowledge.lua")
Load("Core/CombatReviewAnalysis.lua")
Load("UI/CombatReviewUI.lua")
local S,K,A,U=ns.RuntimeSafety,ns.AbilityKnowledge,ns.CombatReviewAnalysis,ns.CombatReviewUI
local now,combat,ready=1,false,false
local identity,description,requests=0,0,0
local api={InCombatLockdown=function()return combat end,GetTime=function()return now end,
    issecretvalue=function(v)return v==987654 end,
    C_Spell={
        GetSpellInfo=function(id)identity=identity+1;if id==999 then return nil end;return {name="Name "..id,iconID=123}end,
        GetSpellDescription=function(id)description=description+1;if ready then return "|cffffffffDescription "..id.."|r"end end,
        RequestLoadSpellData=function(id)requests=requests+1 end,
        GetOverrideSpell=function()error("Historical IDs must not be overridden")end}}
local R=S.NewReviewSpellResolver(api)
local name,icon=R.Identity(118);assert(name=="Name 118" and icon==123)
assert(R.Identity(118)=="Name 118" and identity==1 and description==0 and requests==0)
assert(not R.Identity(987654));assert(not R.Identity(0));assert(not R.Identity("118"))
assert(not R.Identity(999));assert(not R.Identity(999));assert(identity==2)
combat=true;local text,state=R.Describe(118,true);assert(not text and state=="unavailable" and description==0 and requests==0);combat=false
text,state=R.Describe(118,true);assert(not text and state=="pending" and description==1 and requests==1)
text,state=R.Describe(118,true);assert(not text and state=="pending" and description==1 and requests==1)
ready=true;assert(R.Arrived(118));assert(not R.Arrived(118));assert(R.Describe(118,true)=="Description 118");assert(requests==1)
now=12;assert(R.Describe(118,true)=="Description 118")
for id=1000,1300 do R.Identity(id)end
local n,cap=R.Stats();assert(n==256 and cap==256 and not R.PeekIdentity(118))
local legacy=S.NewReviewSpellResolver({GetSpellInfo=function(id)return "Legacy "..id,"Rank",45 end,
    InCombatLockdown=function()return false end,GetSpellDescription=function()return "Legacy description"end})
local a,b=legacy.Identity(72);assert(a=="Legacy 72" and b==45 and legacy.Describe(72,true)=="Legacy description")
assert(K.RunSelfTest());assert(K.Count("retail")>=390 and K.Count("forever")>=850)
-- Sample every Retail class; current hand-reviewed entries retain precedence.
for _,v in ipairs({{436358,"offense"},{1966,"defense"},{48743,"healing"},{179057,"control"},{33786,"control"},{358267,"utility"},{109304,"healing"},{11426,"defense"},{119381,"control"},{853,"control"},{33206,"defense"},{51514,"control"},{30283,"control"}})do
    assert(K.PrimaryRole("retail",v[1])==v[2],tostring(v[1]))
end
assert(K.Get("retail",436358).class=="Warrior" and not K.Get("forever",436358))

-- Active trainer data is client scoped; preserve known families and old guidance.
assert(K.PrimaryRole("forever",11567)=="offense" and K.PrimaryRole("forever",10329)=="healing")
assert(K.PrimaryRole("forever",14326)=="control" and K.PrimaryRole("forever",11305)=="utility")
assert(K.PrimaryRole("forever",10917)=="healing" and K.PrimaryRole("forever",10468)=="healing")
assert(K.PrimaryRole("forever",10151)=="offense" and K.PrimaryRole("forever",11740)=="defense")
assert(K.PrimaryRole("forever",9841)=="healing" and not K.Get("retail",11567))
assert(K.Family("forever",284)==K.Family("forever",11567))
assert(K.Family("forever",139)==K.Family("forever",10929))
assert(not K.Get("forever",12963) and not K.Get("forever",28271))

assert(K.PrimaryRole("retail",163201)=="offense" and K.PrimaryRole("retail",280735)=="offense")
assert(K.Get("retail",50622).tags[1]=="secondary" and not K.PrimaryRole("retail",50622))
assert(K.Get("retail",45438).key=="ice-block" and not K.Get("forever",45438))
assert(K.Family("forever",118)==K.Family("forever",12824))
assert(K.Family("retail",1953)==K.Family("retail",212653))
assert(K.Family("forever",118)~=K.Family("retail",118))
assert(K.Family("forever",500000)~=K.Family("forever",500001))
assert(K.Matches("retail",{id=1766},"interrupt") and K.Matches("retail",{id=45438},"important"))
assert(not K.Matches("retail",{id=126664,category="secondary_candidate"},"important"))
assert(K.Matches("forever",{id=500000},"unknown"))
local rows={{ms=100,id=118,name="Polymorph",event="success",ref=1},{ms=200,id=12824,name="Polymorph",event="success",ref=2},
    {ms=300,id=2139,name="Counterspell",event="success",ref=3},{ms=400,id=500000,name="Unknown",event="success",ref=4},
    {ms=500,id=500001,name="Unknown",event="start",ref=5}}
local rec={client="forever",rows=rows,elapsed=1000,restricted=3,omitted=2,unavailable=1}
local analysis=A.Analyze(rec)
local all=U.Project(rec,false,"all","");assert(#all==5)
local control=U.Project(rec,false,"all","","control");assert(#control==3)
local interrupts=U.Project(rec,false,"all","","interrupt");assert(#interrupts==1 and interrupts[1].row==rows[3])
local unknown=U.Project(rec,false,"all","","unknown");assert(#unknown==2)
local lib=U.Library(rec,all,analysis);assert(#lib==4 and #lib[1].variants==2 and lib[1].activations==2 and lib[1].items[2].row==rows[2])
local filtered=U.Project(rec,false,"all","12824","all");assert(#filtered==1 and filtered[1].row.id==12824)
local coverage=K.Coverage(rec);assert(coverage.known==3 and coverage.unknown==2 and coverage.restricted==3 and coverage.omitted==2 and coverage.unavailable==1)
local counter=A.Counterplay(rec,rows[3],analysis);assert(counter:find("lockout is not established",1,true))
assert(rows[1].id==118 and rows[2].id==12824 and rows[1].name=="Polymorph" and #rows==5)
print("Review spell resolver / knowledge / filter / library: PASS")

-- Extract the actual appended native tooltip owner; the earlier custom help
-- renderer is mocked so this tests ownership rather than frame art.
local f=assert(io.open(root.."UI/Tooltips.lua","r"));local src=f:read("*a");f:close()
local start=assert(src:find("-- Native review spell tooltips:",1,true))
local compile=loadstring or load
local Tooltips={Enabled=function()return true end,Hide=function()end,Show=function()end}
ns.ReviewSpellInfo=R
InCombatLockdown=function()return combat end
local driver
CreateFrame=function()
    driver={events={},scripts={}}
    function driver:SetScript(k,v)self.scripts[k]=v end
    function driver:RegisterEvent(k)self.events[k]=true end
    function driver:UnregisterAllEvents()self.events={}end
    return driver
end
GameTooltip={owner=nil,lines=0,hides=0}
function GameTooltip:IsOwned(v)return self.owner==v end
function GameTooltip:SetOwner(v)self.owner=v;self.lines=0 end
function GameTooltip:SetSpellByID(id)self.id=id;self.lines=ready and 1 or 0 end
function GameTooltip:NumLines()return self.lines end
function GameTooltip:SetText()self.lines=1 end
function GameTooltip:AddLine()self.lines=self.lines+1 end
function GameTooltip:Show()self.shown=true end
function GameTooltip:Hide()self.owner=nil;self.shown=false;self.hides=self.hides+1 end
assert(compile("local ns,Tooltips,L=...;\n"..src:sub(start)))(ns,Tooltips,function(v)return v end)
local owner={hooks={},visible=true}
function owner:HookScript(k,v)self.hooks[k]=v end
function owner:IsVisible()return self.visible end
local row={id=999,name="Recorded"}
ready=false;Tooltips.BindReviewSpell(owner,function()return row,"retail","Observed"end)
owner.hooks.OnEnter(owner);assert(GameTooltip.owner==owner and GameTooltip.id==999 and driver.events.SPELL_DATA_LOAD_RESULT)
ready=true;driver.scripts.OnEvent(driver,"SPELL_DATA_LOAD_RESULT",999)
assert(GameTooltip.owner==owner and not driver.events.SPELL_DATA_LOAD_RESULT)
local external={};GameTooltip.owner=external;local hides=GameTooltip.hides
owner.hooks.OnLeave(owner);assert(GameTooltip.owner==external and GameTooltip.hides==hides and not next(driver.events))
owner.hooks.OnEnter(owner);assert(GameTooltip.owner==owner)
driver.scripts.OnEvent(driver,"PLAYER_REGEN_DISABLED");assert(not GameTooltip.owner and not next(driver.events))
combat=true;owner.hooks.OnEnter(owner);assert(not GameTooltip.owner);combat=false
print("Review spell native tooltip owner: PASS")
do
    function GameTooltip:SetHyperlink(link)self.link=link;self.lines=1 end
    function GameTooltip:SetItemByID(id)self.itemID=id;self.lines=1 end
    local exact="|Hitem:154029:0:0|h[Recorded Helm]|h"
    assert(Tooltips.ShowReviewItem(owner,{id=154029,link=exact},false) and GameTooltip.link==exact)
    assert(Tooltips.ShowReviewItem(owner,{id=154029},false) and GameTooltip.itemID==154029)
    assert(not Tooltips.ShowReviewItem(owner,{empty=true},false))
    combat=true;assert(not Tooltips.ShowReviewItem(owner,{id=154029},false));combat=false
    print("Historical item tooltip: PASS")
end

-- Reusing prepared groups must preserve raw and grouped behavior, including
-- channel links, exact event keys and query/category intersections.
do
    local sample={client="retail",elapsed=12000,rows={
        {ms=100,id=589,name="Pain",event="success",ref=1},
        {ms=200,id=8092,name="Blast",event="start",ref=2},
        {ms=500,id=8092,name="Blast",event="success",ref=2},
        {ms=1000,id=263165,name="Torrent",event="channel_start",ref=3},
        {ms=1001,id=263165,name="Torrent",event="success",ref=3},
        {ms=2000,id=263165,name="Torrent",event="channel_stop",ref=3},
        {ms=2500,id=45438,name="Ice Block",event="success",ref=4},
        {ms=3000,id=500001,name="Spell 500001",event="success"}}}
    local prepared=U.Prepare(sample)
    local channels=A.Channels;local rebuilds=0
    A.Channels=function(...)rebuilds=rebuilds+1;return channels(...)end
    local count=0
    for _,raw in ipairs({true,false})do
        for _,filter in ipairs({"all","burst","success","cast","channel"})do
            for _,query in ipairs({"","blast","torrent","500001","loaded"})do
                for _,category in ipairs({"all","important","offense","defense","unknown"})do
                    local names={[500001]="Loaded"}
                    local expected,map=U.Project(sample,raw,filter,query,category,names)
                    local before=rebuilds
                    local got,gotMap=U.Project(sample,raw,filter,query,category,names,prepared)
                    assert(rebuilds==before and #got==#expected)
                    for i,item in ipairs(got)do
                        local v=expected[i];assert(item.key==v.key and item.row==v.row and item.ms==v.ms and item.label==v.label and #item.group.rows==#v.group.rows)
                        assert(U.Duration(item.group)==U.Duration(v.group))
                    end
                    for key,v in pairs(map)do assert(gotMap[key] and gotMap[key].row==v.row)end
                    count=count+1
                end
            end
        end
    end
    local other={client="retail",elapsed=10,rows={}}
    assert(#U.Project(other,false,"all","",nil,nil,prepared)==0,"prepared data must never cross records")
    A.Channels=channels
    assert(count==250)
    assert(K.PrimaryRole("retail",45438)=="defense" and K.PrimaryRole("retail",500001)==nil)
    local get=K.Get;K.Get=function()error("role lookup must not copy catalogue entries")end
    assert(A.Role("retail",sample.rows[7])==2 and A.Role("retail",{id=45438,category="secondary_candidate"})==6)
    K.Get=get
    print("Review projection reuse: PASS (250 combinations, record isolation, scalar roles)")
end

-- LIVE-08 observed Bladestorm IDs: preserve raw effects and independent casts.
do
    local rec={client="retail",elapsed=25000,rows={
        {ms=19900,id=50622,name="Bladestorm",event="success",ref=5},
        {ms=19900,id=227847,name="Bladestorm",event="success",ref=6},
        {ms=20720,id=50622,name="Bladestorm",event="success",ref=7},
        {ms=21600,id=50622,name="Bladestorm",event="success",ref=8},
        {ms=22300,id=500001,name="Unknown",event="success",ref=9},
        {ms=24000,id=227847,name="Bladestorm",event="success",ref=10}
    }}
    local a=A.Analyze(rec)
    assert(a.rawSuccess==6 and a.success==3 and a.effectEvents==3 and a.counts[1]==2 and a.counts[6]==1)
    local normal=U.Project(rec,false,"all","")
    local raw=U.Project(rec,true,"all","")
    assert(#normal==3 and #raw==6 and raw[1].label=="Secondary effect candidate")
    assert(normal[1].row.ref==6 and normal[3].row.ref==10)
    assert(#U.Project(rec,false,"all","50622")==0 and #U.Project(rec,true,"all","50622")==3)
    assert(#U.Project(rec,false,"all","500001")==1 and #rec.rows==6)
    assert(#A.Inspect(rec,rec.rows[1],a).times==0 and #A.Inspect(rec,rec.rows[2],a).times==2)
    assert(not K.NonActivationLabel("forever",rec.rows[1]),"no cross-client effect inference")
    assert(K.NonActivationLabel("forever",{id=5019})=="Automatic attack")
    print("Review effect projection: PASS (raw preserved, primary counts, unknowns retained, client scope)")
end

-- SIMULATED: exact identity bridges ordinary cast edges to one observed channel.
-- A different reference/ID and an unknown event must not disappear from review.
do
    local rec={client="retail",elapsed=1200,rows={
        {ms=100,id=436358,name="Demolish",event="start",ref=1},
        {ms=110,id=436358,name="Demolish",event="success",ref=1},
        {ms=115,id=500001,name="Unknown",event="success",ref=2},
        {ms=120,id=436358,name="Demolish",event="channel_start",ref=1},
        {ms=600,id=436358,name="Demolish",event="channel_stop",ref=1},
        {ms=610,id=436358,name="Demolish",event="stop",ref=1},
        {ms=700,id=436358,name="Demolish",event="success",ref=3}
    }}
    local groups,map=A.Channels(rec)
    assert(#groups==1 and #groups[1].indices==5 and groups[1].finish==rec.rows[5])
    assert(map[1]==groups[1] and map[2]==groups[1] and map[6]==groups[1])
    assert(not map[3] and not map[7])
    local analysis=A.Analyze(rec)
    assert(analysis.success==3 and analysis.rawSuccess==3 and analysis.channelStarts==1)
    local normal=U.Project(rec,false,"all","")
    local raw=U.Project(rec,true,"all","")
    assert(#normal==3 and normal[1].row==rec.rows[3] and normal[2].row==rec.rows[4])
    assert(normal[3].row==rec.rows[7] and U.Duration(normal[2].group)==480)
    assert(#normal[2].group.rows==5 and #raw==#rec.rows)
    for i,v in ipairs(raw)do assert(v.row==rec.rows[i])end
    assert(#U.Project(rec,false,"all","436358")==2)
    assert(#U.Project(rec,true,"all","436358")==6)
    local incomplete={client="retail",elapsed=1000,rows={
        {ms=100,id=436358,name="Demolish",event="start",ref=1},
        {ms=120,id=436358,name="Demolish",event="channel_start",ref=1},
        {ms=400,id=436358,name="Demolish",event="channel_stop",ref=2},
        {ms=500,id=436358,name="Demolish",event="success"},
        {ms=600,id=500001,name="Unknown",event="success",ref=1}
    }}
    local gs,m=A.Channels(incomplete)
    assert(#gs==1 and not gs[1].finish and m[1]==gs[1] and not m[3] and not m[4] and not m[5])
    assert(#U.Project(incomplete,true,"all","")==5)
    local ambiguous={client="retail",elapsed=1000,rows={
        {ms=50,id=436358,name="Demolish",event="success",ref=1},
        {ms=60,id=500001,name="Unknown",event="success",ref=2},
        {ms=100,id=436358,name="Demolish",event="channel_start",ref=1},
        {ms=200,id=436358,name="Demolish",event="channel_start",ref=1}
    }}
    local ag,am=A.Channels(ambiguous)
    assert(#ag==2 and not am[1],"ambiguous channel reference must not absorb a cast")
    print("Review channel reference projection: PASS (exact links, chronological list, raw preservation, ambiguous boundaries)")
end

-- Exact racial families and client exclusions: never infer a player's race,
-- spec, or cooldown from the presence of a catalogue entry.
do
    for _,client in ipairs({"retail","forever"})do
        assert(K.PrimaryRole(client,7744)=="utility" and K.Matches(client,{id=7744},"escape"))
        assert(K.PrimaryRole(client,20549)=="control")
        assert(K.PrimaryRole(client,20572)=="offense")
        assert(K.PrimaryRole(client,20594)=="defense" and K.Matches(client,{id=20594},"dispel"))
    end
    assert(K.PrimaryRole("retail",26297)=="offense" and not K.Get("forever",26297))
    assert(K.PrimaryRole("forever",20554)=="offense" and not K.Get("retail",20554))
    assert(K.Get("forever",1259718) and not K.Get("retail",1259718))
    assert(K.Get("retail",59752) and not K.Get("forever",59752))
    assert(K.Get("retail",58984) and not K.Get("forever",58984))
    assert(K.Get("forever",20580) and not K.Get("retail",20580))
    assert(K.Family("retail",20572)==K.Family("retail",33702))
    assert(K.Family("retail",28880)==K.Family("retail",59544))
    assert(K.PrimaryRole("retail",28880)=="healing")
    assert(K.Matches("retail",{id=28730},"dispel") and not K.Get("forever",28730))
    assert(not K.Get("retail",65116),"mapped aura must not become an active racial")
    local record={client="forever",elapsed=1000,rows={
        {ms=100,id=126664,name="Unknown",event="success",category="unclassified"},
        {ms=200,id=20554,name="Berserking",event="success",ref=2}
    }}
    assert(A.Analyze(record).success==2 and #U.Project(record,false,"all","")==2)
    assert(#U.Project(record,true,"all","")==2)
    print("Review racial coverage: PASS (client variants, families, active IDs, unknown visibility)")
end
