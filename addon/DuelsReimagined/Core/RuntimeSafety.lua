local _,ns=...
-- Shared read boundary for client values. Callers still own domain meaning:
-- nil is not false, an unreadable cooldown is not zero, and API presence
-- is not evidence that a gameplay system exists on this client.
-- Explicit environments keep isolated replay APIs separate from live WoW.
local S={};ns.RuntimeSafety=S
function S.Accessible(v,env)
    env=env or _G
    local probe=env.issecretvalue
    if type(probe)=="function" then
        local ok,secret=pcall(probe,v)
        if not ok or secret~=false then return false end
    end
    probe=env.canaccessvalue
    if type(probe)=="function" then
        local ok,allowed=pcall(probe,v)
        if not ok or allowed~=true then return false end
    end
    if type(v)=="table" then
        probe=env.issecrettable
        if type(probe)=="function" then
            local ok,secret=pcall(probe,v)
            if not ok or secret~=false then return false end
        end
    end
    return true
end
function S.Plain(v,env,kind)
    if S.Accessible(v,env) and (not kind or type(v)==kind) then return v end
    return nil
end
-- Explicit success bit preserves a readable nil/false result.
function S.ReadFive(fn,...)
    if type(fn)~="function" then return false end
    local ok,a,b,c,d,e=pcall(fn,...)
    if not ok or not S.Accessible(a) or not S.Accessible(b) or not S.Accessible(c)
        or not S.Accessible(d) or not S.Accessible(e) then return false end
    return true,a,b,c,d,e
end
function S.Field(t,k,env)
    if not S.Accessible(t,env) or type(t)~="table" or not S.Accessible(k,env) then return false end
    local ok,v=pcall(function()return t[k]end)
    if not ok or not S.Accessible(v,env) then return false end
    return true,v
end
function S.Length(t,limit,env)
    if not S.Accessible(t,env) or type(t)~="table" then return nil end
    local ok,n=pcall(function()return #t end)
    if not ok or not S.Accessible(n,env) or type(n)~="number"
        or n~=n or n<0 or n>limit or n%1~=0 then return nil end
    return n
end
