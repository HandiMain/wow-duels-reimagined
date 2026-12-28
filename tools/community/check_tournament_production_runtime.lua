-- Offline-only production tournament wiring regression. Never loaded by WoW.
-- Uses isolated storage roots, real domain/transport modules, and fake client APIs.
local base=(arg and arg[1]) or "addon/DuelsReimagined/"
local ns={Client={Kind=function()return "retail" end,IsSupported=function()return true end,IsRetail=function()return true end}}
local function Load(path) assert(loadfile(base..path))("DuelsReimagined",ns) end
GetCurrentRegion=function()return 3 end
UnitFactionGroup=function()return "Alliance" end
local now=1795622400
GetServerTime=function()return now end
InCombatLockdown=function()return false end
date=os.date
for _,path in ipairs({"Core/CompetitiveScope.lua","Core/TournamentState.lua","Core/TournamentRecovery.lua",
    "Core/TournamentRegistration.lua","Core/TournamentBracket.lua","Core/CompetitiveStorage.lua"})do Load(path) end
local S,R,T,P=ns.CompetitiveStorage,ns.TournamentRegistration,ns.TournamentState,ns.CompetitiveScope
assert(S.TournamentEnabled() and not S.TournamentTestEnabled())
local scope=P.GetCurrent()
local host={guid="Player-1-00000001",name="Organizer-Realm",level=30,client=scope.client,region=scope.region,ruleset=scope.ruleset,faction=scope.faction}
local account,character,writes=nil,nil,0
local store=S.NewPrivateTournamentFixture(function()return account,character end,
    function(a,c)account,character=a,c;writes=writes+1 end,function()return "retail"end,function()return host.guid end)
store.MarkLoaded()
local draft=T.DraftDefaults()
draft.name="Private fixture";draft.location="Meeting place";draft.startUTC="2026-11-25 18:00";draft.capacity=4
draft=assert(T.ValidateDraft("retail",draft,now,"EU","retail","Alliance"))
local function Open(read,commit)
    return assert(R.OpenRegistrationSession(scope,host,function()return now end,function()return nil end,
        {ReadTournamentJournal=read,CommitTournamentJournal=commit,privateArchive=true},"host"))
end
local old=Open(store.ReadTournamentTestJournal,store.CommitTournamentTestJournal)
assert(old.Publish(draft))
local legacy=assert(store.ReadTournamentTestJournal())
assert(legacy.commitment and character.clients.retail.tournamentTestJournal.scope=="PRIVATE_TEST")
local empty=assert(store.ReadTournamentLiveJournal())
assert(empty.revision==0 and not empty.commitment and not character.clients.retail.tournamentLiveJournal)
local live=Open(store.ReadTournamentLiveJournal,store.CommitTournamentLiveJournal)
local form=T.DraftDefaults()
form.name="Player tournament";form.location="Meeting place";form.startUTC="2026-11-25 19:00";form.capacity=4;form.meeting="37:4260:6580:35"
local production=assert(T.ValidateDraft("retail",form,now,"EU","retail","Alliance"))
assert(live.Publish(production))
local actual=assert(store.ReadTournamentLiveJournal())
assert(actual.commitment and actual.checkpoint.host.ad.draft.name=="Player tournament")
assert(actual.checkpoint.host.ad.draft.meeting=="37:4260:6580:35")
assert(character.clients.retail.tournamentLiveJournal.scope=="TOURNAMENT")
assert(store.ReadTournamentTestJournal().checkpoint.host.ad.draft.name=="Private fixture")
local copy=store.ReadTournamentLiveJournal();copy.checkpoint.host.ad.draft.name="edited"
assert(store.ReadTournamentLiveJournal().checkpoint.host.ad.draft.name=="Player tournament")
local n=writes
assert(not store.CommitTournamentLiveJournal(0,actual,"host_open") and writes==n)
store.MarkLoaded()
assert(Open(store.ReadTournamentLiveJournal,store.CommitTournamentLiveJournal).Snapshot().ad.draft.name=="Player tournament")
assert(store.Snapshot().state=="ready")
-- This completed bracket is explicitly an offline input.
local bracket={event="event",state="completed",champion="a",slots={"a","b"},rounds={{{a="a",b="b",state="done",winner="a",wins={1,0}}}}}
local ad={id="event",draft={name="Cup",bestOf=1}}
local result=assert(R.ProjectPersonalResult(ad,bracket,{a="Alpha",b="Beta"},"a",false,now,"TOURNAMENT"))
assert(result.scope=="TOURNAMENT" and result.placement==1)
-- Test protocol isolation at the actual transport boundary.
local driver,sent
CreateFrame=function()
    driver={RegisterEvent=function()end,SetScript=function(self,_,fn)self.event=fn end}
    return driver
end
C_ChatInfo={RegisterAddonMessagePrefix=function()return true end,
    SendAddonMessage=function(_,payload,channel,target)sent={payload,channel,target};return true end}
ns.TournamentSession={CanCommunicate=function()return true end}
Load("Core/RuntimeSafety.lua");Load("Core/Communication.lua")
local C=ns.Communication
assert(not C.Send("T1","query","WHISPER","Organizer-Realm") and not sent)
assert(not C.Send("T2","query","PARTY") and not sent)
assert(C.Send("T2","query","WHISPER","Organizer-Realm") and sent[1]=="T2|query")
local received=0
C.Subscribe("T2",function(body,channel,sender)
    assert(body=="query" and channel=="WHISPER" and sender=="Organizer-Realm");received=received+1
end)
driver.event(driver,"CHAT_MSG_ADDON",C.PREFIX,"T1|query","WHISPER","Organizer-Realm")
assert(received==0)
driver.event(driver,"CHAT_MSG_ADDON",C.PREFIX,"T2|query","WHISPER","Organizer-Realm")
assert(received==1)
print("Tournament production: PASS (separate journal, detached reads, stale rejection, restore, production projection and protocol isolation)")
assert(loadfile("tools/community/fixtures/TournamentGroupSimulation.lua"))(base)
assert(loadfile("tools/community/fixtures/TournamentResolutionTests.lua"))(base)
assert(loadfile("tools/community/compare_tournament_disputes.lua"))("regression",base)
