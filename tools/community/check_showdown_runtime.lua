-- Isolated two-peer protocol and rematch adapter contract. No WoW or network.
local ns={}
assert(loadfile("addon/DuelsReimagined/Core/Showdown.lua"))("DuelsReimagined",ns)
local P=ns.Showdown
local passed,failed=P.RunSelfTest(print)
assert(passed==19 and failed==0,"Showdown peer simulation failed")
local enabled,combat,range,target,launch,tournament,rank=false,false,true,"Player-2-BBB",0,false,false
local snap={scope="LOCAL",state="idle",last={scope="LOCAL",kind="standard",opponent={guid=target},
    reason="matching_result_and_finish",outcomeObserved=true,finishObserved=true,resultObserved=true,conflict=false}}
ns.Settings={Get=function(k)return k=="duelHUDRematch" and enabled end}
ns.Group={ReadPlayerIdentity=function(unit)assert(unit=="target");return {guid=target,name="Previous"}end}
ns.CompetitiveStorage={PeerEpoch=function()return rank and 123 or nil end}
ns.TournamentSession={IsActive=function()return tournament end}
ns.DuelDetection={GetSnapshot=function()return snap end,GetChallengeAvailability=function(guid)
    assert(guid==target);return range,range and nil or "Move closer"
end,LaunchWidgetChallenge=function(ranked,guid)assert(not ranked and guid==target);launch=launch+1;return true end}
function InCombatLockdown()return combat end
assert(not P.GetRematchState(snap));enabled=true
assert(P.GetRematchState(snap).canRematch and not P.GetRematchState(snap).showdown)
assert(not P.Rematch("Player-3-CCC") and launch==0)
assert(P.Rematch(target) and launch==1)
combat=true;assert(not P.Rematch(target));combat=false
range=false;assert(not P.Rematch(target));range=true
target="Player-3-CCC";assert(not P.GetRematchState(snap));target="Player-2-BBB"
tournament=true;assert(not P.GetRematchState(snap));tournament=false
rank=true;assert(not P.GetRematchState(snap).canRematch and not P.Rematch(target));rank=false
snap.last.conflict=true;assert(not P.GetRematchState(snap));snap.last.conflict=false
snap.last.duelMode="tournament";assert(not P.GetRematchState(snap));snap.last.duelMode=nil
snap.state="accepted";assert(not P.GetRematchState(snap));assert(launch==1)
print("Showdown simulation and guarded Quick Rematch contracts: PASS")
