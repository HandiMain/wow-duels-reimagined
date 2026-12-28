-- Simulated clocks and whispers, real host, participant, journal and bracket.
local base=... or "addon/DuelsReimagined/"
local run=assert(loadfile("tools/community/fixtures/TournamentGroupSimulation.lua"))(base,"library")
local function Test(case)
    return function(h,a,b,wait,view,people)
        local function Ready()
            for _,x in ipairs({a,b}) do x.cmd("offer");wait(2);x.cmd("ready");wait(24) end
            a.cmd("offer");wait(3)
            assert(a.duel and b.duel and a.mark==b.mark)
        end
        local function Vote()
            a.cmd("consent-replay");wait(24)
            assert(not a.session.Command("consent-replay"))
            b.cmd("consent-replay");wait(40)
            assert(view().bracket.state=="running")
            h.cmd("assign");wait(35);Ready()
        end
        local function Play(first,second)
            a.play(first);wait(1);b.play(second);wait(50)
        end
        local function Close()
            local r=assert(view().review)
            assert(r.remaining==0 and not a.session.Command("resolve "..r.token))
            assert(not h.session.Command("resolve "..r.token.."0"))
            b.cmd("stop")
            h.cmd("resolve "..r.token);wait(25)
            assert(not h.read().commitment and not a.read().commitment)
            assert(not next(h.read().completed or {}))
            local _,record=next(h.read().cancelled)
            local saved=assert(record.unresolved)
            local ad=saved.checkpoint.ad
            local reopened=assert(h.bracket.OpenSimulated(ad,people[1].guid,saved)).Snapshot()
            assert(reopened.state=="unresolved" and not reopened.champion)
            assert(not h.session.Command("resolve "..r.token))
            h.cmd("stop");h.cmd("host");wait(4)
            assert(h.cmd("history"):find("No champion",1,true))
            b.cmd("player");wait(55)
            assert(not b.read().commitment and not b.read().privateSeat)
            for _,x in ipairs({a,b}) do assert(not next(x.read().participantCompleted or {})) end
        end
        Ready()
        assert(not view().review and not h.session.Command("resolve bogus"))
        if case=="missing-owner" then
            h.cmd("stop");people[1].online=false
            a.play("won");wait(5);a.cmd("stop")
            local function Escape()
                local m=assert(a.session.GetControlModel())
                return m.actions[2] and m.actions[2].command
            end
            local command=assert(Escape())
            a.cmd(command);wait(1799)
            assert(not Escape() and a.read().commitment)
            wait(1)
            local leave=assert(Escape())
            people[1].online=true
            assert(not a.session.Command(leave) and a.read().commitment)
            people[1].online=false
            a.cmd(assert(Escape()));wait(1801)
            local id=a.read().commitment.id
            a.cmd(assert(Escape()))
            local j=a.read()
            assert(not j.commitment and j.detached[id].seat.winner==people[2].guid)
            assert(not h.read().completed and h.read().commitment and b.read().commitment)
            a.cmd("player");wait(10);assert(not a.read().commitment)
            return
        elseif case=="missing-finalist" or case=="late-finalist" then
            Play("won","lost");a.cmd("ack");wait(35)
            assert(not view().review and not h.session.Command("finalize"))
            wait(1800)
            local r=assert(view().review)
            assert(r.unconfirmed)
            if case=="late-finalist" then
                b.cmd("ack");wait(30)
                assert(not h.session.Command("resolve "..r.token))
                h.cmd("finalize")
            else
                h.cmd("resolve "..r.token)
                local _,record=next(h.read().cancelled)
                assert(record.unconfirmed and #record.unresolved.reports==2 and not h.read().completed)
                h.cmd("stop");h.cmd("host")
                assert(h.cmd("history"):find("No champion",1,true))
                a.cmd("refresh");b.cmd("refresh")
            end
            wait(50)
            for _,x in ipairs({h,a,b}) do assert(not x.read().commitment) end
            return
        elseif case=="lost-log" then
            local lostPage,lostEcho,lostReceipt=false,false,false
            h.drop=function(body,dest)
                if dest==a and body:sub(1,2)=="Z|" and body:find("|!",1,true) and not lostPage then
                    lostPage=true;return true
                end
                if dest==b and body:sub(1,2)=="H|" and not lostReceipt then lostReceipt=true;return true end
            end
            Play("won","lost");wait(55)
            assert(lostPage and a.session.GetProjection().bracket.champion==people[2].guid)
            a.drop=function(body)
                if body:sub(1,2)=="Z|" and body:find("|!",1,true) and not lostEcho then
                    lostEcho=true;return true
                end
            end
            a.cmd("ack");b.cmd("ack");wait(15)
            assert(lostEcho and lostReceipt and not h.session.Command("finalize"))
            wait(65)
            assert(not a.session.GetProjection().acknowledging and not b.session.GetProjection().acknowledging)
            h.cmd("finalize");wait(70)
            for _,x in ipairs({h,a,b}) do assert(not x.read().commitment) end
            return
        end
        if case=="missing-close" then
            a.play("won");wait(30)
            local r=assert(view().review)
            assert(r.remaining>0 and not h.session.Command("resolve "..r.token))
            wait(280);Close();return
        end
        Play("won","won")
        local r=assert(view().review)
        assert(r.remaining>0 and not h.session.Command("resolve "..r.token))
        if case=="consent-expired" then
            a.cmd("consent-replay");wait(255)
            assert(not h.session.Command("resolve "..r.token))
            Close();return
        end
        Vote()
        assert(h.read().privateAssignment.attempt==1)
        if case=="later-game" then
            Play("won","lost");h.cmd("assign");wait(40);Ready()
            assert(h.read().privateAssignment.attempt==0)
        end
        Play("lost","lost")
        assert(view().replayAvailable and not h.session.Command("resolve "..r.token))
        Vote()
        assert(h.read().privateAssignment.attempt==(case=="later-game" and 1 or 2))
        if case=="last-replay" then
            Play("lost","won")
            assert(view().bracket.champion==people[3].guid and not view().review)
            a.cmd("ack");wait(35);b.cmd("ack");wait(35);h.cmd("finalize");wait(70)
            for _,x in ipairs({h,a,b}) do assert(not x.read().commitment) end
            for _,x in ipairs({a,b}) do
                local _,rec=next(x.read().participantCompleted)
                assert(rec.champion==people[3].guid)
            end
        else
            Play("won","won")
            assert(not view().replayAvailable and not a.session.Command("consent-replay"))
            h.cmd("stop");h.cmd("host");wait(10)
            assert(not h.session.Command("finalize"))
            Close()
        end
    end
end
for _,client in ipairs({"retail","forever"}) do
    for _,case in ipairs({"missing-owner","missing-finalist","late-finalist","lost-log","missing-close","consent-expired","last-replay","replay-exhausted","later-game"}) do
        run(client,case,Test(case),case=="later-game" and 3 or 1)
    end
end
