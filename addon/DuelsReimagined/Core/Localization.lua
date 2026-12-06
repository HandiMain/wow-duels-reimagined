local _,ns=...
-- Player-visible text only. Source English remains the fallback and keys;
-- gameplay messages, routing IDs, peer packets and storage never use this.
local T={};ns.Localization=T
local known={enUS=true,enGB=true,deDE=true,frFR=true,esES=true,esMX=true,
    itIT=true,ptBR=true,ruRU=true,koKR=true,zhCN=true,zhTW=true}
local locale="enUS"
if type(GetLocale)=="function" then
    local ok,v=pcall(GetLocale)
    if ok and ns.RuntimeSafety then v=ns.RuntimeSafety.Plain(v,nil,"string") end
    if ok and type(v)=="string" and known[v] then locale=v end
end
if locale=="enGB" then locale="enUS" end
local catalog={}
function T.GetLocale()return locale end
function T.Register(language,entries)
    if language~=locale or locale=="enUS" or type(entries)~="table" then return false end
    local staged,n={},0
    for key,value in pairs(entries)do
        n=n+1
        if n>10000 or type(key)~="string" or #key==0 or #key>8192
            or type(value)~="string" or #value==0 or #value>16384
            or key:find("%z") or value:find("%z") then return false end
        staged[key]=value
    end
    for key,value in pairs(staged)do catalog[key]=value end
    return true
end
function T.Text(english)
    if type(english)~="string" then return "" end
    return catalog[english] or english
end
-- Lua 5.1 formatting does not support positional specifiers. Require exact
-- conversion tokens in the same order, including width/precision and %%.
-- Native Blizzard message parsing is independent of this presentation layer.
local function Signature(s)
    local tokens,i={},1
    while true do
        local p=s:find("%",i,true)
        if not p then return table.concat(tokens,"|") end
        local token=s:sub(p):match("^%%[-+ #0]*%d*%.?%d*[cdiouxXeEfgGqs%%]")
        if not token then return nil end
        tokens[#tokens+1]=token;i=p+#token
    end
end
function T.Format(english,...)
    if type(english)~="string" then return "" end
    local translated=T.Text(english)
    if translated~=english then
        local signature=Signature(english)
        if signature and Signature(translated)==signature then
            local ok,out=pcall(string.format,translated,...)
            if ok then return out end
        end
    end
    local ok,out=pcall(string.format,english,...)
    return ok and out or english
end
