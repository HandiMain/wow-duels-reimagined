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
assert(K.RunSelfTest());assert(K.Count("retail")>=79 and K.Count("forever")>=114)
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

-- Temporary visual rehearsal factory is pure; no storage or networking.
ns.Style={color={}};ns.Widgets={}
assert(loadfile(root.."UI/CombatReviewPage.lua"))("DR",ns)
for _,client in ipairs({"retail","forever"})do
    local record,pair=ns.CombatReviewPage.MakeRehearsal(client)
    assert(record.rehearsal and record.scope=="LOCAL_TEST" and record.client==client and record.state=="Completed")
    assert(#record.rows==24 and #pair.rows==8 and not record.historyID and not record.metrics)
    local prior=-1
    for _,row in ipairs(record.rows)do assert(row.ms>=prior and row.ms<=record.elapsed);prior=row.ms end
    local analysis=A.Analyze(record)
    assert(#analysis.uses>5 and analysis.interrupts==1)
    local filtered=U.Project(record,false,"all","","unknown");assert(#filtered>=1)
    local lib=U.Library(record,U.Project(record,false,"all",""),analysis);assert(#lib>5)
    assert(ns.CombatReviewPage.MakeRehearsal(client)~=record)
end
assert(not ns.CombatReviewPage.MakeRehearsal("unsupported"))
print("Combat Review simulated rehearsal factory: PASS")
