local _,ns=...
-- Read-only game adapter and offline allocation rules. No protected talent writes.
local P={};ns.TalentPlanner=P
-- Factual Priest trait IDs, ranks, positions, counted gates and prerequisite
-- relationships: Forever 1.60.1.70450 client snapshot (Wago trait tables;
-- Polestar v0.4.4.1 Talents/Builds.lua and forge-data talents.rs reference).
-- Reorganized by spell identity. No reference addon implementation or art reused.
-- Current tree identity is checked before interactive planning is enabled.
local graph={key="forever-priest-70450-r1",treeID=1114,class="PRIEST",budget=51}
graph.nodes={
    [1309969]={node=110853,name="Power in Light",cap=5,column=1,tier=1,slot=1},
    [14524]={node=105850,name="Wand Specialization",cap=2,column=1,tier=1,slot=2},
    [1225132]={node=105849,name="Twin Disciplines",cap=5,column=1,tier=1,slot=3},
    [14523]={node=105848,name="Silent Resolve",cap=3,column=1,tier=2,slot=1,gate=12764,need=5},
    [1309957]={node=110852,name="Holy Precision",cap=3,column=1,tier=2,slot=2,gate=12764,need=5},
    [18551]={node=105837,name="Mental Strength",cap=5,column=1,tier=2,slot=3,gate=12764,need=5},
    [14531]={node=105845,name="Martyrdom",cap=2,column=1,tier=2,slot=4,gate=12764,need=5},
    [14520]={node=105842,name="Mental Agility",cap=3,column=1,tier=3,slot=1,gate=12763,need=10},
    [14751]={node=105844,name="Inner Focus",cap=1,column=1,tier=3,slot=2,gate=12763,need=10},
    [14748]={node=105846,name="Improved Power Word: Shield",cap=3,column=1,tier=3,slot=3,gate=12763,need=10},
    [14521]={node=105843,name="Meditation",cap=3,column=1,tier=3,slot=4,gate=12763,need=10},
    [14747]={node=105841,name="Improved Inner Fire",cap=3,column=1,tier=4,slot=1,gate=12762,need=15},
    [14750]={node=105838,name="Improved Mana Burn",cap=2,column=1,tier=4,slot=2,gate=12762,need=15},
    [402000]={node=105839,name="Soul Warding",cap=1,column=1,tier=4,slot=3,gate=12762,need=15},
    [402174]={node=105834,name="Penance",cap=1,column=1,tier=5,slot=2,gate=12761,need=20},
    [425280]={node=105835,name="Renewed Hope",cap=5,column=1,tier=5,slot=3,gate=12761,need=20},
    [431622]={node=105840,name="Divine Aegis",cap=3,column=1,tier=6,slot=3,gate=12760,need=25},
    [10060]={node=105836,name="Power Infusion",cap=1,column=1,tier=7,slot=2,gate=11608,need=30},
    [14913]={node=105867,name="Twilight Focus",cap=3,column=2,tier=1,slot=1},
    [14908]={node=105866,name="Improved Renew",cap=3,column=2,tier=1,slot=2},
    [14889]={node=110855,name="Holy Specialization",cap=5,column=2,tier=1,slot=3},
    [27900]={node=105864,name="Spell Warding",cap=5,column=2,tier=2,slot=2,gate=12769,need=5},
    [18530]={node=105863,name="Divine Fury",cap=5,column=2,tier=2,slot=3,gate=12769,need=5},
    [15237]={node=105862,name="Holy Nova",cap=1,column=2,tier=3,slot=1,gate=12768,need=10},
    [27811]={node=105861,name="Blessed Recovery",cap=3,column=2,tier=3,slot=2,gate=12768,need=10},
    [14892]={node=105860,name="Inspiration",cap=3,column=2,tier=3,slot=4,gate=12768,need=10},
    [27789]={node=105859,name="Holy Reach",cap=2,column=2,tier=4,slot=1,gate=12767,need=15},
    [14912]={node=105858,name="Improved Healing",cap=3,column=2,tier=4,slot=2,gate=12767,need=15},
    [14909]={node=105857,name="Searing Light",cap=2,column=2,tier=4,slot=3,gate=12767,need=15},
    [401937]={node=105856,name="Binding Heal",cap=1,column=2,tier=4,slot=4,gate=12767,need=15},
    [1317006]={node=105855,name="Litany of Light",cap=2,column=2,tier=5,slot=1,gate=12766,need=20},
    [20711]={node=105854,name="Spirit of Redemption",cap=1,column=2,tier=5,slot=2,gate=12766,need=20},
    [14901]={node=105853,name="Spiritual Guidance",cap=5,column=2,tier=5,slot=3,gate=12766,need=20},
    [14898]={node=105852,name="Spiritual Healing",cap=3,column=2,tier=6,slot=3,gate=12765,need=25},
    [401859]={node=105851,name="Prayer of Mending",cap=1,column=2,tier=7,slot=2,gate=11615,need=30},
    [15260]={node=110851,name="Shadow Focus",cap=5,column=3,tier=1,slot=1},
    [15326]={node=105832,name="Blackout",cap=5,column=3,tier=1,slot=2},
    [15270]={node=105833,name="Spirit Tap",cap=5,column=3,tier=1,slot=3},
    [15273]={node=105831,name="Improved Mind Blast",cap=5,column=3,tier=2,slot=1,gate=12774,need=5},
    [15275]={node=105830,name="Improved Shadow Word: Pain",cap=2,column=3,tier=2,slot=3,gate=12774,need=5},
    [17322]={node=105829,name="Shadow Reach",cap=2,column=3,tier=2,slot=4,gate=12774,need=5},
    [15392]={node=105828,name="Improved Psychic Scream",cap=2,column=3,tier=3,slot=2,gate=12773,need=10},
    [15407]={node=105826,name="Mind Flay",cap=1,column=3,tier=3,slot=3,gate=12773,need=10},
    [1225139]={node=105825,name="Improved Mind Flay",cap=2,column=3,tier=3,slot=4,gate=12773,need=10},
    [1326159]={node=105823,name="Dark Inspiration",cap=5,column=3,tier=4,slot=1,gate=12772,need=15},
    [15286]={node=105820,name="Vampiric Embrace",cap=1,column=3,tier=4,slot=2,gate=12772,need=15},
    [15257]={node=105821,name="Shadow Weaving",cap=3,column=3,tier=4,slot=3,gate=12772,need=15},
    [15487]={node=105824,name="Silence",cap=1,column=3,tier=5,slot=1,gate=12771,need=20},
    [1309950]={node=105819,name="Devouring Contagion",cap=2,column=3,tier=5,slot=3,gate=12771,need=20},
    [1310076]={node=110854,name="Early Demise",cap=2,column=3,tier=6,slot=1,gate=12770,need=25},
    [15259]={node=105818,name="Darkness",cap=5,column=3,tier=6,slot=3,gate=12770,need=25},
    [15473]={node=105817,name="Shadowform",cap=1,column=3,tier=7,slot=2,gate=11622,need=30},
}
graph.groups={
    [11608]={402174,425280,10060,18551,14750,402000,431622,14747,14520,14521,14751,14531,14748,14523,1225132,14524,1309957,1309969},
    [11615]={401859,14898,14901,20711,1317006,401937,14909,14912,27789,14892,27811,15237,18530,27900,14908,14913,14889},
    [11622]={15473,15259,1309950,15286,15257,1326159,15487,1225139,15407,15392,17322,15275,15273,15326,15270,15260,1310076},
    [12760]={402174,425280,18551,14750,402000,14747,14520,14521,14751,14531,14748,14523,1225132,14524,1309957,1309969},
    [12761]={18551,14750,402000,14747,14520,14521,14751,14531,14748,14523,1225132,14524,1309957,1309969},
    [12762]={14520,14521,14751,14531,14748,14523,1225132,14524,1309957,1309969},
    [12763]={14531,14748,14523,1225132,14524,1309957,1309969},
    [12764]={1225132,14524,1309969},
    [12765]={14901,20711,1317006,401937,14909,14912,27789,14892,27811,15237,18530,27900,14908,14913,14889},
    [12766]={401937,14909,14912,27789,14892,27811,15237,18530,27900,14908,14913,14889},
    [12767]={14892,27811,15237,18530,27900,14908,14913,14889},
    [12768]={18530,27900,14908,14913,14889},
    [12769]={14908,14913,14889},
    [12770]={1309950,15286,15257,1326159,15487,1225139,15407,15392,17322,15275,15273,15326,15270,15260},
    [12771]={15286,15257,1326159,1225139,15407,15392,17322,15275,15273,15326,15270,15260},
    [12772]={1225139,15407,15392,17322,15275,15273,15326,15270,15260},
    [12773]={17322,15275,15273,15326,15270,15260},
    [12774]={15326,15270,15260},
}
graph.edges={
    {15286,15473},
    {15407,1225139},
    {15326,15392},
    {402000,425280},
    {402174,10060},
    {14748,402000},
    {20711,401859},
    {18530,14909},
}
local presets={
    {name="Armor-focused PvP (17/3/31)",source="https://talentsforever.com/priest/60/023310101222-3-45002221201312051-12",note="Community PvP template with two points in Improved Inner Fire. Armor and charge endurance help against physical pressure; it sacrifices some execute potential. Not a tested optimal duel build.",ranks={[14521]=2,[14523]=3,[14524]=2,[14531]=1,[14747]=2,[14748]=2,[14751]=1,[14913]=3,[15257]=3,[15259]=5,[15260]=4,[15275]=2,[15286]=1,[15326]=5,[15392]=2,[15407]=1,[15473]=1,[15487]=1,[17322]=2,[1225132]=3,[1225139]=2,[1309950]=2,[1309957]=1}},
    {name="Shield-focused PvP (17/3/31)",source="https://talentsforever.com/priest/60/00530020133-3-45002221201312051-12",note="Community PvP template with three points each in Shield and Meditation. Favors stronger absorption and sustained mana; no Early Demise or Improved Inner Fire. Not duel verified.",ranks={[14521]=3,[14523]=3,[14531]=2,[14748]=3,[14751]=1,[14913]=3,[15257]=3,[15259]=5,[15260]=4,[15275]=2,[15286]=1,[15326]=5,[15392]=2,[15407]=1,[15473]=1,[15487]=1,[17322]=2,[1225132]=5,[1225139]=2,[1309950]=2}},
    {name="Finisher PvP (18/0/33)",source="https://talentsforever.com/priest/60/00530020133001--45002221201312251-12",note="Community PvP template with Early Demise and Soul Warding. Uses execute pressure and shielding, gives up Twilight Focus and the armor talent. Not duel verified.",ranks={[14521]=3,[14523]=3,[14531]=2,[14748]=3,[14751]=1,[15257]=3,[15259]=5,[15260]=4,[15275]=2,[15286]=1,[15326]=5,[15392]=2,[15407]=1,[15473]=1,[15487]=1,[17322]=2,[402000]=1,[1225132]=5,[1225139]=2,[1309950]=2,[1310076]=2}},
}
local function Readable(v)
    if type(issecretvalue)=="function" then local ok,secret=pcall(issecretvalue,v);if not ok or secret then return nil end end
    return v
end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c=pcall(fn,...)
    if ok then return Readable(a),Readable(b),Readable(c) end
end
local function Integer(v,min,max)
    return type(v)=="number" and v==v and v>=min and v<=max and v%1==0
end
local function CopyRanks(r)
    local out={};for id,n in pairs(r or {}) do if n>0 then out[id]=n end end;return out
end
function P.Graph(client,class)if client=="forever" and class=="PRIEST" then return graph end end
function P.Presets(client,class,spec)
    local out={}
    if client=="forever" and class=="PRIEST" and spec==258 then
        for i,p in ipairs(presets) do out[i]={name=p.name,source=p.source,note=p.note,ranks=CopyRanks(p.ranks)} end
    end
    return out
end
function P.Totals(g,ranks)
    local out={0,0,0};local total=0
    for id,n in pairs(ranks or {}) do local node=g.nodes[id];if node then out[node.column]=out[node.column]+n;total=total+n end end
    return total,out
end
function P.Validate(g,ranks)
    if type(g)~="table" or type(ranks)~="table" then return false,"No talent tree" end
    local count,total=0,0
    for id,rank in pairs(ranks) do
        count=count+1
        local n=g.nodes[id]
        if count>128 or not n or not Integer(rank,1,n.cap) then return false,"Unknown talent or invalid rank" end
        total=total+rank
    end
    if total>g.budget then return false,"No virtual points remaining" end
    for id in pairs(ranks) do
        local n=g.nodes[id]
        if n.gate then
            local points=0
            for _,member in ipairs(g.groups[n.gate]) do points=points+(ranks[member] or 0) end
            if points<n.need then return false,n.name.." needs "..n.need.." qualifying points in its tree" end
        end
        local has,met=false,false
        for _,edge in ipairs(g.edges) do
            if edge[2]==id then has=true;if (ranks[edge[1]] or 0)>=g.nodes[edge[1]].cap then met=true end end
        end
        if has and not met then return false,n.name.." needs its prerequisite at full rank" end
    end
    return true
end
function P.Change(g,ranks,id,delta)
    local n=g and g.nodes[id]
    if not n or (delta~=1 and delta~=-1) then return nil,"Unknown talent" end
    local valid,why=P.Validate(g,ranks);if not valid then return nil,why end
    local nextRank=(ranks[id] or 0)+delta
    if nextRank<0 or nextRank>n.cap then return nil,"Rank limit reached" end
    local out=CopyRanks(ranks);out[id]=nextRank>0 and nextRank or nil
    valid,why=P.Validate(g,out);if not valid then return nil,why end
    return out
end
function P.Compare(g,planned,current)
    if type(current)~="table" then return nil end
    local add,remove=0,0
    for id in pairs(g.nodes) do
        local d=(planned[id] or 0)-(current[id] or 0)
        if d>0 then add=add+d elseif d<0 then remove=remove-d end
    end
    return {add=add,remove=remove}
end
function P.Name(id,fallback)
    local v=Call(C_Spell and C_Spell.GetSpellName,id)
    if type(v)~="string" then v=Call(GetSpellInfo,id) end
    return type(v)=="string" and v~="" and v or fallback or "Unknown talent"
end
function P.Icon(id)
    local v=Call(C_Spell and C_Spell.GetSpellTexture,id)
    if type(v)~="number" and type(v)~="string" then v=Call(GetSpellTexture,id) end
    if type(v)=="number" and v>0 or type(v)=="string" and v~="" then return v end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function Config(client)
    if client=="forever" then
        local api=C_SpecializationInfo
        local group=Call(api and api.GetActiveSpecGroup)
        local cfg=group and Call(api and api.GetCombatConfigIDForSpecGroup,group)
        if Integer(cfg,1,2147483647) then return cfg end
    end
    local id=Call(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    if Integer(id,1,2147483647) then return id end
end
local function Entry(config,entryID)
    local info=Call(C_Traits and C_Traits.GetEntryInfo,config,entryID)
    if type(info)~="table" then return nil end
    local definition=Call(C_Traits.GetDefinitionInfo,info.definitionID)
    if type(definition)~="table" or not Integer(definition.spellID,1,2147483647) then return nil end
    return definition.spellID
end
local function ReadForever(g)
    local cfg=Config("forever")
    if not cfg or not C_Traits then return nil,"Open your talent window, then refresh." end
    local ids=Call(C_Traits.GetTreeNodes,g.treeID)
    if type(ids)~="table" or #ids==0 or #ids>200 then return nil,"Talent tree is not available. Open Talents and refresh." end
    local live={ranks={},nodes={},config=cfg}
    local byNode={}
    for _,id in ipairs(ids) do
        local n=Call(C_Traits.GetNodeInfo,cfg,id)
        if type(n)=="table" and type(n.entryIDs)=="table" then
            local spell=#n.entryIDs==1 and Entry(cfg,n.entryIDs[1]) or nil
            local expected=spell and g.nodes[spell]
            if expected and id==expected.node then
                if n.maxRanks~=expected.cap or live.nodes[spell] then return nil,"Talent ranks or identities changed; tree review required." end
                live.nodes[spell]=n;byNode[id]=spell
                local rank=n.activeRank
                if not Integer(rank,0,expected.cap) then return nil,"Current talent ranks are not readable." end
                if n.currentRank~=nil and n.currentRank~=rank then live.staged=true end
                if rank>0 then live.ranks[spell]=rank end
            elseif n.isVisible~=false then
                return nil,"An unfamiliar visible talent was found; tree review required."
            end
        end
    end
    for spell in pairs(g.nodes) do if not live.nodes[spell] then return nil,"Talent identity changed or unavailable; tree review required." end end
    -- Cross-check all exposed prerequisite edges, excluding purely visual links.
    local actual,wanted={},{}
    for _,e in ipairs(g.edges) do wanted[e[1]..":"..e[2]]=true end
    for spell,n in pairs(live.nodes) do
        if type(n.visibleEdges)~="table" then return nil,"Talent connections are not readable." end
        for _,e in ipairs(n.visibleEdges) do
            if e.type==2 or e.type==3 then
                local target=byNode[e.targetNode]
                if not target then return nil,"A prerequisite target is unfamiliar." end
                actual[spell..":"..target]=true
            elseif e.type~=0 and e.type~=1 then return nil,"Unsupported talent connection." end
        end
    end
    for k in pairs(wanted) do if not actual[k] then return nil,"Talent prerequisites changed; tree review required." end end
    for k in pairs(actual) do if not wanted[k] then return nil,"Talent prerequisites changed; tree review required." end end
    -- Verify the groups counted by tier gates, when exposed, instead of
    -- assuming every point in a column counts. Do not equate rank matching
    -- with server-side allocation or build certification.
    local groupReadable=true
    for _,n in pairs(live.nodes) do if type(n.groupIDs)~="table" then groupReadable=false;break end end
    if groupReadable then
        for group,list in pairs(g.groups) do
            local expected={};for _,id in ipairs(list) do expected[id]=true end
            for spell,n in pairs(live.nodes) do
                local member=false;for _,id in ipairs(n.groupIDs) do if id==group then member=true;break end end
                if member~=not not expected[spell] then return nil,"Talent tier groups changed; tree review required." end
            end
        end
    end
    -- Gate amounts are reference data; do not claim a live proof when
    -- condition APIs omit group membership or requirements.
    live.groupChecked=groupReadable
    if not groupReadable then return nil,"Talent tier membership is not readable; reference preview only." end
    local valid=P.Validate(g,live.ranks)
    if not valid then return nil,"Reported active allocation disagrees with reference rules." end
    return live
end
function P.ReadForever(client,class)
    local g=P.Graph(client,class)
    if not g then return nil,"This class's talent tree has not been reviewed." end
    local ok,result,reason=pcall(ReadForever,g)
    if not ok then return nil,"Talent data is restricted or unavailable." end
    return result,reason
end
-- Retail advice uses read-only active-spec identity and native names/icons.
-- No hidden inspection loadout or call that changes a real configuration.
local function ReadRetail(spec)
    local api=C_SpecializationInfo
    local index=Call(api and api.GetSpecialization or GetSpecialization)
    local active=Call(api and api.GetSpecializationInfo or GetSpecializationInfo,index)
    if active~=spec then return nil,"Select this specialization in Blizzard Talents to compare." end
    local cfg=Config("retail");if not cfg or not C_Traits then return nil,"Talent loadout unavailable." end
    local info=Call(C_Traits.GetConfigInfo,cfg)
    if type(info)~="table" or type(info.treeIDs)~="table" then return nil,"Talent loadout unavailable." end
    local result={bySpell={},byName={},config=cfg}
    for _,tree in ipairs(info.treeIDs) do
        local ids=Call(C_Traits.GetTreeNodes,tree)
        if type(ids)~="table" or #ids>1000 then return nil,"Talent tree unavailable." end
        for _,id in ipairs(ids) do
            local n=Call(C_Traits.GetNodeInfo,cfg,id)
            if type(n)=="table" and type(n.entryIDs)=="table" and n.isVisible~=false then
                local activeEntry=type(n.activeEntry)=="table" and n.activeEntry.entryID
                for _,entry in ipairs(n.entryIDs) do
                    local spell=Entry(cfg,entry)
                    if spell then
                        local rank=0
                        if activeEntry==entry or #n.entryIDs==1 then rank=n.activeRank end
                        if Integer(rank,0,20) then
                            local item={id=spell,rank=rank,name=P.Name(spell),cap=n.maxRanks}
                            result.bySpell[spell]=item
                            if result.byName[item.name]==nil then result.byName[item.name]=item
                            elseif result.byName[item.name].id~=spell then result.byName[item.name]=false end
                        end
                    end
                end
            end
        end
    end
    if not next(result.bySpell) then return nil,"Talent tree unavailable." end
    return result
end
function P.ReadRetail(spec)
    local ok,live,why=pcall(ReadRetail,spec)
    if ok then return live,why end
    return nil,"Talent data is restricted or unavailable."
end
function P.ExportCurrent(spec)
    local current=P.ReadRetail(spec)
    if not current then return nil,"Select the matching specialization and refresh." end
    local code=Call(C_Traits and C_Traits.GenerateImportString,current.config)
    if type(code)=="string" and #code>0 and #code<=2048 then return code end
    return nil,"The client did not provide an export code."
end
function P.OpenTalentUI()
    if type(InCombatLockdown)=="function" and InCombatLockdown() then return false,"Talents cannot be opened here during combat." end
    -- No automatic loadout import, purchase, reset or commit.
    if type(ToggleTalentFrame)=="function" then local ok=pcall(ToggleTalentFrame);if ok then return true end end
    return false,"Open Blizzard Talents with your normal keybind."
end
function P.RunSelfTest()
    local g=graph
    local count=0;for _ in pairs(g.nodes) do count=count+1 end;assert(count==52)
    for _,p in ipairs(presets) do assert(P.Validate(g,p.ranks));assert(P.Totals(g,p.ranks)==51) end
    assert(not P.Change(g,{},15473,1))
    local first=assert(P.Change(g,{},15326,1));assert(first[15326]==1)
    assert(not P.Change(g,first,15392,1))
    local plan=CopyRanks(presets[1].ranks)
    assert(not P.Change(g,plan,15270,1))
    assert(not P.Change(g,plan,15326,-1),"removal invalidates fear prerequisite")
    assert(not P.Validate(g,{[15473]=1}) and not P.Validate(g,{[15326]=6}) and not P.Validate(g,{[15326]=0}))
    local saved=P.Presets("forever","PRIEST",258);saved[1].ranks[15326]=1
    assert(P.Presets("forever","PRIEST",258)[1].ranks[15326]==5)
    assert(P.Compare(g,{[15326]=5},{[15326]=3,[15270]=1}).add==2)
    assert(not P.Graph("retail","PRIEST") and not P.Graph("forever","MAGE"))
    return true
end
if ns.Diagnostics then ns.Diagnostics.Register("Academy / virtual talent rules","health",function()
    local ok,result=pcall(P.RunSelfTest)
    return ok and result and "PASS" or "FAIL",ok and "Reference allocation and prerequisite contracts; live talent data not tested" or tostring(result)
end) end
