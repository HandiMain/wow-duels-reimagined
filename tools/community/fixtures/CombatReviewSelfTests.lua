local _,ns=...
-- Offline-only regression fixtures for the real Combat Review projections.
-- This file is not in the distributed addon or its TOC.
local A,R=ns.CombatReviewAnalysis,ns.CombatReviewUI
local function TestA()
    local rec={client="retail",elapsed=12000,rows={{id=589,ms=1000,name="Pain",event="success"},{id=8092,ms=2000,name="Blast",event="success"},{id=17,ms=3000,name="Shield",event="success"},{id=8122,ms=4000,name="Fear",event="success"},{id=2061,ms=5000,name="Heal",event="success"},{id=1706,ms=6000,name="Levitate",event="success"},{id=999,ms=7000,name="Unknown",event="success"},{id=126664,ms=8000,name="Effect",event="success"},{id=8092,ms=9000,name="Blast",event="interrupted"}},evidence={class="PRIEST",spec=258,build="123",samples={{ms=0,health=100},{ms=1000,power=0,powerType=0}},cooldowns={}}}
    local a=A.Analyze(rec);assert(a.success==7 and a.rawSuccess==8 and a.effectEvents==1 and a.interrupts==1 and a.counts[1]==2 and a.counts[2]==1 and a.counts[3]==1 and a.counts[4]==1 and a.counts[5]==1 and a.counts[6]==1)
    assert(#a.sequences==1 and #a.sequences[1]==2 and a.health==1 and a.power==1 and a.pattern.matches==1)
    assert(#a.moments>=5 and #a.prompts>0)
    local b=A.Compare(rec,rec);assert(b.sameSpec and b.sameBuild and b.delta[1]==0)
    assert(not A.Compare(rec,{client="forever"}))
    assert(not b.sameOpponentClass)
    rec.evidence.opponentClass="WARRIOR"
    assert(A.Compare(rec,rec).sameOpponentClass)
    rec.evidence.cooldowns={{id=589,ms=1000,duration=15,onGCD=false},{id=589,ms=1100,duration=20}}
    local inspect=A.Inspect(rec,rec.rows[1])
    assert(#inspect.times==1 and #inspect.cooldowns==1 and inspect.cooldowns[1].duration==15)
    assert(#A.Inspect(rec,{id=589,ms=3000}).cooldowns==0)
    assert(A.Counterplay(rec,{id=999,ms=0}):find("No reviewed",1,true))
    assert(A.Counterplay(rec,{id=8092,ms=0}):find("recorded tools",1,true))
    -- Detached presentation fixtures: authored sentences translate, spell names and observations do not.
    local function tr(s)return ({["Recording ended."]="TEST END",["No reviewed counterplay for this exact ability and client."]="TEST UNKNOWN"})[s] or s end
    local function fmt(s,...)return string.format(({["%d offensive activations across %s."]="TEST %d / %s",["Your recorded tools to review: %s. Availability, range and effectiveness are not established."]="TEST TOOLS %s",["%s — cause not established."]="TEST INTERRUPT %s"})[s] or s,...) end
    local canonical,localized=A.Story(rec,a),A.Story(rec,a,tr,fmt)
    assert(#canonical.moments==#localized.moments and canonical.moments[1].body=="Pain • 2 offensive activations across 1.0s.")
    assert(localized.moments[1].body=="Pain • TEST 2 / 1.0s" and localized.moments[#localized.moments].body=="TEST END")
    for i,m in ipairs(localized.moments) do assert(m.row==canonical.moments[i].row and m.ms==canonical.moments[i].ms and m.kind==canonical.moments[i].kind) end
    assert(A.Counterplay(rec,{id=999,ms=0},a,tr,fmt)=="TEST UNKNOWN")
    assert(A.Counterplay(rec,{id=8092,ms=0},a,tr,fmt):find("TEST TOOLS Shield, Fear",1,true))
    local knowledge=ns.AbilityKnowledge
    local category={tags={"offense","utility"}}
    assert(knowledge.CategoryText(category)=="Offensive / Utility")
    assert(knowledge.CategoryText(category,function(v)return ({Offensive="TEST OFFENSE",Utility="TEST UTILITY"})[v] or v end)=="TEST OFFENSE / TEST UTILITY")
    assert(knowledge.CategoryText(category)=="Offensive / Utility" and category.tags[1]=="offense")
    assert(A.Role("forever",{id=47585})==6)
    local channel={client="forever",elapsed=12000,rows={
        {id=10797,ms=1000,name="Starshards",event="success",ref=1},
        {id=10797,ms=1000,name="Starshards",event="channel_start"},
        {id=10797,ms=2000,name="Starshards",event="success",ref=2},
        {id=10797,ms=3000,name="Starshards",event="channel_stop"},
        {id=10797,ms=4000,name="Starshards",event="channel_start",ref=3},
        {id=10797,ms=4500,name="Starshards",event="success",ref=3},
        {id=10797,ms=5000,name="Starshards",event="interrupted",ref=3},
        {id=10797,ms=6000,name="Starshards",event="channel_start"},
        {id=10797,ms=9000,name="Starshards",event="success",ref=4}}}
    local g,m=A.Channels(channel)
    assert(#g==3 and g[1].approximate and g[1].finish.ms-g[1].start.ms==2000)
    assert(m[1]==g[1] and m[3]==g[1] and m[6]==g[2] and not m[9])
    local c=A.Analyze(channel)
    assert(c.success==4 and c.rawSuccess==4 and c.channelStarts==3 and c.interrupts==1 and c.counts[1]==4)
    local mismatch={rows={{id=1,event="channel_start",ms=0,ref=1},{id=1,event="channel_stop",ms=1000,ref=2}}}
    local bad,indices=A.Channels(mismatch)
    assert(not bad[1].finish and not indices[2])
    return true
end

local function TestR()
    local notes=R.NoteMarkers({rows={{ms=1000,id=1},{ms=2000,id=2}}},"[2.00s] later\n[1.00s] earlier\n[2.00s] duplicate\n[9.00s] unknown\n[1.00s] ")
    assert(#notes==2 and notes[1].ms==1000 and notes[2].ms==2000)
    assert(#R.NoteMarkers({rows={{ms=1000}}},"[1.00s] ")==0)
    local rec={elapsed=27240,rows={{ms=3540,id=594,name="Shadow Word: Pain",event="success",ref=1},{ms=10800,id=8092,name="Mind Blast",event="start",ref=4},{ms=12670,id=8092,name="Mind Blast",event="success",ref=4},{ms=12670,id=8092,name="Mind Blast",event="stop",ref=4},{ms=12870,id=10797,name="Starshards",event="channel_start"},{ms=12870,id=10797,name="Starshards",event="success",ref=5},{ms=15220,id=10797,name="Starshards",event="channel_stop"}}}
    local a=R.Project(rec,false,"all","");assert(#a==3 and R.Duration(a[2].group)==1870)
    assert(R.Duration(a[3].group)==2350 and a[3].group.channel.approximate)
    assert(#R.Project(rec,true,"all","")==7);assert(#R.Project(rec,false,"success","")==3)
    assert(#R.Project(rec,false,"cast","")==1);assert(#R.Project(rec,false,"channel","")==1)
    assert(#R.Project(rec,false,"all","mind blast")==1 and #R.Project(rec,false,"all","8092")==1)
    assert(#R.Project(rec,false,"all","%[")==0)
    local b,n,start,span=R.Bins(a,rec.elapsed,1,0,720);local total=0;for _,g in pairs(b) do total=total+#g end;assert(total==#a and n<=40 and start==0 and span==rec.elapsed)
    local _,_,p,s=R.Bins(a,rec.elapsed,4,999999,720);assert(p+s==rec.elapsed)
    local e={elapsed=0,rows={}};assert(#R.Project(e,false,"all","")==0);local _,k=R.Bins({},0,1,0,0);assert(k==0)
    local z,left=R.ZoomAt(10000,1,0,2,.25);assert(z==2 and left==1250)
    z,left=R.ZoomAt(10000,2,1250,1,.25);assert(z==1 and left==0)
    assert(R.PanBy(10000,2,2500,100,500)==1500)
    assert(R.PanBy(10000,2,0,999,500)==0 and R.PanBy(10000,2,0,-999,500)==5000)
    local _,_,_,_,pos=R.Bins(a,rec.elapsed,2,1000,720)
    local _,_,_,_,pos2=R.Bins(a,rec.elapsed,2,1100,720)
    assert(math.abs(pos[1]-pos2[1]-100/(rec.elapsed/2)*720)<.001)
    return true
end

return {analysis=TestA,timeline=TestR}
