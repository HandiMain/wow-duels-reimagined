-- Test the actual B1 codec block with the production ceremony projection.
local source=arg[1] or "addon/DuelsReimagined/Core/TournamentSpectator.lua"
local data=arg[2] or "addon/DuelsReimagined/Core/TournamentCeremonyData.lua"
local f=assert(io.open(source,"rb"));local code=f:read("*a");f:close()
local first=assert(code:find("local function Text(",1,true))
local last=code:find("local function Refresh()",first,true) or (#code+1)
code=code:sub(first,last-1)
local ns={};assert(loadfile(data))("DuelsReimagined",ns)
local env=setmetatable({ns=ns,P={}}, {__index=_G})
local Encode,Fields,Decode=assert(load(code.."\nreturn Encode,Fields,Decode","@production-spectator-codec","t",env))()
local count=0
local function Check(ok,why)assert(ok,why);count=count+1 end
local function Copy(v)if type(v)~="table" then return v end;local o={};for k,x in pairs(v)do o[k]=Copy(x)end;return o end
local h,a,b,c,d="Player-1-HOST","Player-1-A","Player-1-B","Player-1-C","Player-1-D"
local event=h..":1796000000:1";local stamp=1796001000
local function Fixture()
    local semi={id="R1M1",round=1,state="done",a=a,b=b,winner=a,wins={2,0}}
    local other={id="R1M2",round=1,state="done",a=c,b=d,winner=c,wins={2,0}}
    local final={id="R2M1",round=2,state="done",a=c,b=a,winner=a,wins={1,2}}
    return {role="host",event={id=event,owner=h,draft={name="Test Cup",bestOf=3,rules="No consumables"}},
        names={[a]="Alpha",[b]="Beta",[c]="Gamma",[d]="Delta"},bracket={event=event,state="completed",bestOf=3,champion=a,slots={a,b,c,d},rounds={{semi,other},{final}}}}
end
local function Parts(packets)
    local o={};for _,body in ipairs(assert(packets))do assert(#body<=237);local f=assert(Fields(body));o[f[1]]=f end;return o
end
for _,client in ipairs({"forever","retail"})do
    local scope=client..":EU:"..(client=="forever" and "normal" or "retail")..":Alliance"
    local view="Player-1-VIEW";local p=Fixture()
    local ordinary=Parts(Encode(p,"1-1",event,"R2M1"));local m=assert(Decode(ordinary,h,view,scope))
    Check(m.confirmedWinner=="Alpha" and not m.ceremony and not ordinary.F,client.." reported match winner is not champion ceremony")
    Check(Encode(p,"1-2")[1]=="N|1-2",client.." no ready match unchanged")
    p.finalized=true;p.finishedAt=stamp
    local packets=Encode(p,"1-3");Check(#packets==4,client.." finalized four-part snapshot")
    local parts=Parts(packets);m=assert(Decode(parts,h,view,scope))
    Check(m.ceremony.championGuid==a and m.ceremony.runnerGuid==c and m.ceremony.scoreA==2 and m.ceremony.scoreB==1,client.." correct second-side champion")
    Check(m.ceremony.count==4 and m.ceremony.gameWins==4 and m.ceremony.gameLosses==1 and m.ceremony.rules=="No consumables",client.." canonical summary")
    local bad=Copy(parts);bad.F=nil;Check(not Decode(bad,h,view,scope),client.." missing final fragment blocked")
    Check(not Decode(parts,"Player-1-OTHER",view,scope),client.." wrong owner blocked")
    Check(not Decode(parts,h,a,scope),client.." own match not public viewing")
    bad=Copy(parts);bad.H[6]="1";Check(not Decode(bad,h,view,scope),client.." nonfinal round cannot claim champion")
    bad=Copy(parts);bad.F[7]="99";Check(not Decode(bad,h,view,scope),client.." fabricated scores blocked")
    bad=Copy(parts);bad.F[3]="0";Check(not Decode(bad,h,view,scope),client.." invalid time blocked")
    p.bracket.rounds[2][1].forfeit={reason="offline"};p.bracket.rounds[2][1].wins={1,1}
    m=assert(Decode(Parts(Encode(p,"1-4")),h,view,scope));Check(m.ceremony.finalForfeit and m.ceremony.scoreA==1 and m.ceremony.gameWins==3 and m.ceremony.forfeitWins==1,client.." forfeit keeps played scores")
    p.event.draft.rules="";m=assert(Decode(Parts(Encode(p,"1-5")),h,view,scope));Check(m.ceremony.rules=="",client.." blank rules survive packet framing")
    p.event.draft.rules=string.rep("x",160);p.event.draft.name=string.rep("y",60)
    m=assert(Decode(Parts(Encode(p,string.rep("9",16).."-"..string.rep("9",15))),h,view,scope));Check(#m.ceremony.rules==160,client.." maximum rules and nonce fit budget")
    p.finishedAt=nil;Check(not Encode(p,"1-6"),client.." finalized flag alone insufficient")
    p=Fixture();p.bracket.state="running";p.bracket.champion=nil;local final=p.bracket.rounds[2][1];final.state="ready";final.winner=nil;final.wins={0,0};p.selected=final.id
    m=assert(Decode(Parts(Encode(p,"1-7")),h,view,scope));Check(m.score==0 and not m.ceremony,client.." regular featured-match path unchanged")
end
print("PASS: "..count.." ceremony/normal spectator codec checks")
