local _,ns=...
-- Advisory, session-local accounting. The detector and feature owners remain
-- authoritative; this module never subscribes, schedules, saves or replays.
local A={};ns.EventAudit=A
local LIMIT=24
local specs={{"history","CompetitiveLifecycle"},{"review","CombatRecorder"},{"result","DuelResult"}}
local rows,byID={},{}
local function Valid(id)return type(id)=="number" and id>=1 and id<=2147483647 and id%1==0 end
local function Count(n)return math.min(1000000,n+1)end
function A.Begin(r)
    if type(r)~="table" or r.scope~="LOCAL" or not Valid(r.id) then return end
    local old=byID[r.id]
    if old then old.dispatches=Count(old.dispatches);return end
    local row={id=r.id,dispatches=1,closed=false,operations={}}
    for _,spec in ipairs(specs)do
        local owner=ns[spec[2]]
        local expected
        if owner and type(owner.GetEventExpectation)=="function" then
            local ok,value=pcall(owner.GetEventExpectation,r)
            if ok and (value==true or value==false) then expected=value end
        end
        row.operations[spec[1]]={expected=expected,attempted=0,completed=0}
    end
    rows[#rows+1]=row;byID[r.id]=row
    if #rows>LIMIT then local first=table.remove(rows,1);byID[first.id]=nil end
end
function A.Mark(id,key,phase)
    if not Valid(id) then return end
    local row=byID[id]
    local op=row and row.operations[key]
    if not op or row.closed or (phase~="attempted" and phase~="completed") then return end
    op[phase]=Count(op[phase])
end
function A.End(id)
    local row=byID[id]
    if row then row.closed=true end
end
-- The result-card dispatch is synchronous; its actual display may be deferred.
-- Count observed displays separately; a deferred/cancelled card is not missing.
function A.Display(id)
    local row=byID[id]
    if row then row.displays=Count(row.displays or 0) end
end
function A.GetSnapshot()
    local out={}
    for _,row in ipairs(rows)do
        local copy={id=row.id,dispatches=row.dispatches,closed=row.closed,displays=row.displays or 0,operations={}}
        for _,spec in ipairs(specs)do
            local key=spec[1];local op=row.operations[key]
            copy.operations[key]={expected=op.expected,attempted=op.attempted,completed=op.completed}
        end
        out[#out+1]=copy
    end
    return out
end
local names={history="Local history",review="Combat Review",result="Result card dispatch"}
function A.Check(key)
    local lines,checked,issues,unknown={},0,0,0
    for _,row in ipairs(rows)do
        if row.closed then
            if key=="dispatch" then
                checked=checked+1
                if row.dispatches~=1 then issues=issues+1;lines[#lines+1]="Cycle "..row.id..": duplicate final dispatch." end
                if (row.displays or 0)>1 then issues=issues+1;lines[#lines+1]="Cycle "..row.id..": duplicate result display." end
            else
                local op=row.operations[key]
                if op then
                    if op.expected==nil then unknown=unknown+1 else checked=checked+1 end
                    local reason
                    if op.attempted>1 or op.completed>1 then reason="duplicate operation"
                    elseif op.completed>op.attempted then reason="completion without attempt"
                    elseif op.expected==false and (op.attempted>0 or op.completed>0) then reason="unexpected operation"
                    elseif op.expected==true and op.attempted==0 then reason="missing attempt"
                    elseif op.expected==true and op.completed==0 then reason="attempt did not complete" end
                    if reason then
                        issues=issues+1
                        lines[#lines+1]=string.format("Cycle %d: %s (%s; attempts %d, completions %d).",row.id,reason,
                            op.expected==true and "expected" or op.expected==false and "not expected" or "expectation unknown",
                            op.attempted,op.completed)
                    end
                end
            end
        end
    end
    local summary=(names[key] or "Duel final dispatch")..": "..checked.." assessed cycle(s), "..unknown.." unknown expectation(s), "..issues.." inconsistency(s)."
    if #lines>0 then summary=summary.."\n"..table.concat(lines,"\n") end
    return issues>0 and "WARN" or checked>0 and "PASS" or "SKIP",summary..
        "\nLOCAL session evidence only; latest 24 finalized cycles. No gameplay or multiplayer verification."
end
