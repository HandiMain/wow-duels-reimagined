-- Offline only, Lua 5.1. No gameplay hooks, disk journals or changes to the addon.
-- A candidate is a name match. The study never sends it as a tournament result.
local base=... or "addon/DuelsReimagined/"
local run=assert(loadfile("tools/community/fixtures/TournamentGroupSimulation.lua"))(base,"library")
local ns={Client={IsSupported=function()return false end}}
local env=setmetatable({DUEL_COUNTDOWN="Duel starting: %d",
    DUEL_WINNER_KNOCKOUT="%2$s lost against %1$s.",DUEL_WINNER_RETREAT="%2$s fled from %1$s."},{__index=_G})
for _,name in ipairs({"RuntimeSafety","DuelDetection"}) do
    setfenv(assert(loadfile(base.."Core/"..name..".lua")),env)("DuelsReimagined",ns)
end

-- Inspect the unmodified sandbox's local parser, without exposing test APIs in WoW.
local function Upvalue(fn,key)
    for i=1,100 do
        local name,value=debug.getupvalue(fn,i)
        if name==key then return value end
        if not name then break end
    end
    error("missing detector helper "..key)
end
local function Observer(client,alternate)
    local box=ns.DuelDetection.NewSandbox(client,alternate)
    local event=Upvalue(box.Fire,"frame").scripts.OnEvent
    local system=Upvalue(event,"System")
    local text,name=Upvalue(system,"Text"),Upvalue(event,"Name")
    local match,rules=Upvalue(system,"Match"),Upvalue(system,"rules")
    local function Key(s)
        local n=name(s)
        return n and n.key
    end
    -- Hypothetical strict filter. A live assignment and complete roster are
    -- assumptions provided by the caller. Name links with hidden targets are excluded.
    local function Candidate(assignment,roster,lines)
        local q=assignment
        if not q or not q.ready1 or not q.ready2 or not roster or q.player1==q.player2 then return end
        local ids={}
        for _,p in ipairs(roster) do
            local k=Key(p.fullName)
            if not k or ids[k] or not p.guid then return end
            ids[k]=p.guid
        end
        local winner
        for _,line in ipairs(lines) do
            if line[1]=="CHAT_MSG_SYSTEM" then
                local s=text(line[2])
                if not s or s:find("|H",1,true) then return end
                local ko,flight=match(rules.knockout,s),match(rules.retreat,s)
                local args=ko or flight
                if args then
                    local w,l=ids[Key(args[1])],ids[Key(args[2])]
                    if (w==q.player1 and l==q.player2) or (w==q.player2 and l==q.player1) then
                        if flight or (winner and winner~=w) then return end
                        winner=w
                    end
                end
            end
        end
        return winner
    end
    return box,Candidate
end

local tested,sessions=0,0
local function Cases(client,q,people,win,loss,alpha,bravo)
    local box,read=Observer(client)
    local _,reverse=Observer(client,true)
    local function Check(label,value,expected)
        assert(value==expected,client.." "..label..": "..tostring(value))
        tested=tested+1
    end
    local function System(s) return {"CHAT_MSG_SYSTEM",s} end
    local function Try(label,lines,winner) Check(label,read(q,people,lines),winner) end
    local a,b=people[2].guid,people[3].guid
    local retreat=System(bravo.." has fled from "..alpha.." in a duel")
    Try("full names",{win},a)
    Try("other winner",{loss},b)
    Try("duplicate",{win,win},a)
    Try("opposite lines",{win,loss})
    Try("retreat",{retreat})
    Try("retreat and knockout",{retreat,win})
    Try("no delivery",{})
    Try("finish alone",{{"DUEL_FINISHED"}})
    Try("whisper",{{"CHAT_MSG_WHISPER",win[2]}})
    Try("say",{{"CHAT_MSG_SAY",win[2]}})
    Try("addon",{{"CHAT_MSG_ADDON",win[2]}})
    Try("unreadable",{System(box.hidden)})
    Try("short name",{System("Alpha has defeated "..bravo.." in a duel")})
    Try("other realm or surname",{System("Alpha-Other has defeated "..bravo.." in a duel")})
    Try("other duel",{System(alpha.." has defeated Else-Other in a duel")})
    Try("self",{System(alpha.." has defeated "..alpha.." in a duel")})
    Try("display link",{System("|Hplayer:Other|h["..alpha.."]|h has defeated "..bravo.." in a duel")})
    Try("extra words",{System(win[2].." again")})
    Check("reordered placeholders",reverse(q,people,{System(bravo.." lost against "..alpha..".")}),a)
    Check("closed assignment",read(nil,people,{win}))
    Check("only one ready",read({player1=a,player2=b,ready1=true},people,{win}))
    Check("missing member",read(q,{people[1],people[2]},{win}))
    Check("ambiguous roster",read(q,{people[2],people[3],{fullName=alpha,guid="Other"}},{win}))
    box.people.player=people[1]
    box.Fire(win[1],win[2])
    box.Fire("DUEL_FINISHED")
    box.Advance(5)
    local s=box.detector.GetSnapshot()
    Check("observer gets no personal result",s.state=="idle" and not s.last,true)
end

for _,client in ipairs({"retail","forever"}) do
    local observations={}
    for _,scenario in ipairs({"current","previous","agree","missing","extra-duel"}) do
        run(client,"witness-"..scenario,function(h,a,b,wait,view,people)
            local function Ready()
                for _,x in ipairs({a,b}) do x.cmd("offer");wait(2);x.cmd("ready");wait(24) end
                a.cmd("offer");wait(3)
                assert(a.duel and b.duel and a.mark==b.mark)
                return assert(h.read().privateAssignment)
            end
            local function Display(p)
                return client=="forever" and p.fullName:gsub("-"," ") or p.fullName
            end
            local alpha,bravo=Display(people[2]),Display(people[3])
            local win={"CHAT_MSG_SYSTEM",alpha.." has defeated "..bravo.." in a duel"}
            local loss={"CHAT_MSG_SYSTEM",bravo.." has defeated "..alpha.." in a duel"}
            local q=Ready()
            if scenario=="current" then Cases(client,q,people,win,loss,alpha,bravo) end
            local _,read=Observer(client)
            local A,B=people[2].guid,people[3].guid
            assert(read(q,people,{win})==A)
            local saved=h.read().bracket
            local ad=saved.checkpoint.ad
            local fork=assert(h.bracket.OpenSimulated(ad,people[1].guid,saved))
            local report={event=ad.id,match=q.match,game=q.game,winner=A,evidence="T:"..a.mark}
            assert(not fork.Report(people[1].guid,report))
            assert(fork.Report(A,report)) -- positive control on a disposable journal
            assert(#h.read().bracket.reports==0)
            if scenario=="extra-duel" then
                -- No late system messages needed. The host misses the first duel,
                -- then sees only a second fight while both real reports are in retry.
                local drops=0
                local function DropResult(body)
                    if body:sub(1,2)=="U|" then drops=drops+1;return true end
                end
                a.drop=DropResult;b.drop=DropResult
                a.play("lost");b.play("won");wait(18)
                assert(drops==2 and #h.read().bracket.reports==0)
                local open=assert(h.read().privateAssignment)
                assert(open.serial==q.serial and read(open,people,{win})==A)
                a.drop=nil;b.drop=nil;wait(30)
                assert(#h.read().bracket.reports==2 and view().bracket.champion==B)
                return
            end
            a.play("won");wait(1)
            if scenario=="missing" then
                wait(40)
                assert(view().awaitingResult and #h.read().bracket.reports==1 and not view().bracket.champion)
                return
            end
            b.play("won");wait(35)
            assert(view().bracket.state=="disputed" and not view().bracket.champion)
            a.cmd("consent-replay");wait(20);b.cmd("consent-replay");wait(28)
            h.cmd("assign");wait(28)
            local r=Ready()
            assert(q.match==r.match and q.game==r.game and q.attempt~=r.attempt and q.serial~=r.serial)
            -- One identical line arrives during the replay in each model. The source
            -- game and true winner are hidden from the observer. No delay is measured.
            local candidate=assert(read(r,people,{win}))
            assert(candidate==A)
            a.play(scenario=="agree" and "lost" or "won");wait(1);b.play("won");wait(35)
            if scenario=="agree" then
                assert(view().bracket.champion==B)
            else
                assert(view().bracket.state=="disputed" and not view().bracket.champion)
                local reports=h.read().bracket.reports
                local x,y=reports[#reports-1],reports[#reports]
                assert(x.winner==A and y.winner==B and x.attempt==1 and y.attempt==1)
                observations[scenario]={seen=table.concat({r.match,r.game,r.serial,r.attempt,
                    x.evidence,x.winner,y.evidence,y.winner,win[2]}, "|"),
                    pick=candidate,actual=scenario=="current" and A or B}
            end
        end)
        sessions=sessions+1
    end
    local x,y=observations.current,observations.previous
    assert(x.seen==y.seen and x.pick==x.actual and y.pick~=y.actual)
    print(client,"Same evidence, opposite true winners. A deciding vote fails the prior-line case.")
end
print("PASS",tested,"offline observer checks",sessions,"three-client sessions")
