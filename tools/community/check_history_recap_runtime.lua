local ns={}
assert(loadfile("addon/DuelsReimagined/Core/HistoryRecap.lua"))("DuelsReimagined",ns)
assert(ns.HistoryRecap.RunSelfTest==nil,"HistoryRecap.RunSelfTest must not ship")
local tests=assert(loadfile("tools/community/fixtures/StatisticsSelfTests.lua"))("DuelsReimagined",ns)
assert(tests.HistoryRecap.RunSelfTest())
print("Duel Recap: PASS (filtered totals, dates, classes, duplicates and ranked cap)")

-- Offline regression only. These rows are never part of the installed addon.
do
    local H=ns.HistoryRecap
    local function row(id,peer,time,duration,outcome,reason)
        return {id=id,peer=peer,time=time,duration=duration or 60,
            kind="standard",outcome=outcome or "won",rankReason=reason,
            category="Unranked",identity={name=peer,class="WARRIOR"}}
    end
    local a,b,c=row("a","P",5000,100,"won"),row("b","P",4000,60,"lost"),row("c","P",3039,60,"won")
    local barrier=row("d","Q",3000,60)
    local e,f=row("e","P",2500,60),row("f","P",2200,60)
    local ambiguous=row("g","P",2000,60,"won","practice_agreed")
    local missing=row("h","P",nil,60)
    local rows={a,b,c,barrier,e,f,ambiguous,missing}
    local index=H.EncounterIndex(rows)
    assert(index.a==index.b and index.a and not index.c,"900-second boundary and >900 split")
    assert(index.e==index.f and index.e~=index.a and not index.g and not index.h,"intervening opponent, ambiguous mode and missing time split")
    local collapsed,children=H.EncounterRows(rows,index,nil)
    assert(#collapsed==6 and collapsed[1].encounter and collapsed[1].count==2 and collapsed[1].wins==1 and collapsed[1].losses==1)
    local expanded,child=H.EncounterRows(rows,index,index.a.id)
    assert(#expanded==8 and expanded[2]==a and expanded[3]==b and child.a and child.b)
    local filtered=H.EncounterRows({b,e},index,index.a.id)
    assert(#filtered==3 and filtered[1].count==1 and filtered[1].total==2 and filtered[2]==b and filtered[1].losses==1)
    local sorted=H.EncounterRows({b,a},index,index.a.id)
    assert(sorted[2]==a and sorted[3]==b,"original chronological order")
    assert(a.encounter==nil and a.id=="a","canonical observations unchanged")
    print("Duel Encounters: PASS (group boundaries, filtering, expansion, ambiguous practice, immutable observations)")
end

-- Installed UI must never retain the temporary S01 visual trial after approval.
do
    local f=assert(io.open("addon/DuelsReimagined/UI/CompetitiveUI.lua","r"))
    local source=f:read("*a");f:close()
    for _,marker in ipairs({"historyState.sampleButton","historyState.Sample(","historyState.fixture","TEMPORARY S01 VISUAL TEST","Thornblade","Show real history"}) do
        assert(not source:find(marker,1,true),"S01 sample leaked into installed UI: "..marker)
    end
    assert(source:find("ascending=false,encounters=true",1,true),"Encounters default")
    print("S01 clean player UI: PASS (temporary sample removed)")
end
