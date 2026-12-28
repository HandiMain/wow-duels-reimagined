local _,ns=...
-- Player-visible text only. Source English remains the fallback and keys;
-- gameplay messages, routing IDs, peer packets and storage never use this.
local T={};ns.Localization=T
-- Shared flag atlas order. English client aliases use one English catalog.
-- The last cell is our own automatic-language flag, not a country.
local choices={
    {"enUS","English",0},{"ltLT","Lietuvių",1},{"deDE","Deutsch",2},{"frFR","Français",3},
    {"ruRU","Русский",4},{"esES","Español (España)",5},{"esMX","Español (Latinoamérica)",6},{"itIT","Italiano",7},
    {"ptBR","Português (Brasil)",8},{"koKR","한국어",9},{"zhCN","简体中文",10},{"zhTW","繁體中文",11},
    {"auto","Automatic",12},
}
local known={}
for _,choice in ipairs(choices) do known[choice[1]]=choice end
function T.NormalizeChoice(value)
    if type(value)~="string" then return nil end
    if value=="enGB" then return "enUS" end
    return known[value] and value or nil
end
local clientLocale="enUS"
if type(GetLocale)=="function" then
    local ok,v=pcall(GetLocale)
    if ok and ns.RuntimeSafety then v=ns.RuntimeSafety.Plain(v,nil,"string") end
    local detected=ok and T.NormalizeChoice(v)
    -- Lithuanian is an addon preference, not a Blizzard client locale.
    if detected and detected~="auto" and detected~="ltLT" then clientLocale=detected end
end
local locale,appliedChoice=clientLocale,"auto"
local initialized=false
local catalogs={}
-- Only explicitly authored static labels are registered, never arbitrary
-- SetText hooks. Release the startup bindings after the saved locale resolves.
local pendingLabels=setmetatable({},{__mode="k"})
local pendingBindingNames={}
local function Resolve(choice,fallback)
    return choice~="auto" and choice or fallback
end
local function PreferenceKey(scope)
    return scope=="main" and "addonLanguage" or scope=="handbook" and "handbookLanguage" or nil
end
function T.GetPreference(scope)
    local key=PreferenceKey(scope)
    return key and ns.Settings and ns.Settings.Get and T.NormalizeChoice(ns.Settings.Get(key)) or "auto"
end
function T.SetPreference(scope,choice)
    local key=PreferenceKey(scope)
    choice=T.NormalizeChoice(choice)
    if not initialized or not key or not choice or not ns.Settings or not ns.Settings.Set then return false end
    return ns.Settings.Set(key,choice)==true
end
function T.Initialize()
    if initialized then return false end
    appliedChoice=T.GetPreference("main")
    locale=Resolve(appliedChoice,clientLocale)
    initialized=true
    for region,source in pairs(pendingLabels) do region:SetText(T.Text(source)) end
    pendingLabels=nil
    for globalName,source in pairs(pendingBindingNames) do _G[globalName]=T.Text(source) end
    pendingBindingNames=nil
    return true
end
function T.GetLocale()return locale end
function T.GetClientLocale()return clientLocale end
function T.GetHandbookLocale()return Resolve(T.GetPreference("handbook"),locale) end
function T.HasPendingLanguage()return T.GetPreference("main")~=appliedChoice end
function T.GetChoices()
    local out={}
    for i,c in ipairs(choices) do out[i]={key=c[1],name=c[2],cell=c[3]} end
    return out
end
function T.GetChoice(key)
    local c=known[T.NormalizeChoice(key) or "auto"]
    return {key=c[1],name=c[2],cell=c[3]}
end
function T.CatalogStatus(language)
    language=T.NormalizeChoice(language)
    if language=="enUS" then return "source" end
    return catalogs[language] and next(catalogs[language]) and "partial" or "missing"
end
-- Catalogs may serve either reader. Registering a language never selects it.
function T.Register(language,entries)
    language=T.NormalizeChoice(language)
    if not language or language=="auto" or language=="enUS" or type(entries)~="table" then return false end
    local staged,n={},0
    for key,value in pairs(entries)do
        n=n+1
        if n>10000 or type(key)~="string" or #key==0 or #key>8192
            or type(value)~="string" or #value==0 or #value>16384
            or key:find("%z") or value:find("%z") then return false end
        staged[key]=value
    end
    local catalog=catalogs[language] or {}
    for key,value in pairs(staged)do catalog[key]=value end
    catalogs[language]=catalog
    return true
end
local function Text(language,english)
    if type(english)~="string" then return "" end
    local catalog=catalogs[language]
    return catalog and catalog[english] or english
end
function T.Text(english)return Text(locale,english) end
function T.HandbookText(english)return Text(T.GetHandbookLocale(),english) end
-- Bind an authored label built before ADDON_LOADED. Calling again before
-- initialization replaces its source (e.g. responsive footer captions).
-- Dynamic content uses Text/Format directly; the book retains its own reader.
function T.Bind(region,english)
    if not region or type(region.SetText)~="function" or type(english)~="string" then return region end
    if pendingLabels then pendingLabels[region]=english end
    region:SetText(T.Text(english))
    return region
end
-- Native keybinding captions are global strings, not FontStrings. The
-- binding IDs are fixed and registered by the command owner; only these
-- captions follow the saved main language after ADDON_LOADED.
function T.BindBindingName(globalName,english)
    if type(globalName)~="string" or not globalName:match("^BINDING_NAME_DR_[A-Z]+$") or type(english)~="string" then return false end
    if pendingBindingNames then pendingBindingNames[globalName]=english end
    _G[globalName]=T.Text(english)
    return true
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
local formatFallbacks=0
local function Format(language,english,...)
    if type(english)~="string" then return "" end
    local translated=Text(language,english)
    if translated~=english then
        local signature=Signature(english)
        if signature and Signature(translated)==signature then
            local ok,out=pcall(string.format,translated,...)
            if ok then return out end
        end
        formatFallbacks=math.min(1000000,formatFallbacks+1)
    end
    local ok,out=pcall(string.format,english,...)
    return ok and out or english
end
function T.Format(english,...)return Format(locale,english,...) end
function T.HandbookFormat(english,...)return Format(T.GetHandbookLocale(),english,...) end
function T.GetDiagnosticSummary()
    local n,bad=0,0
    for key,value in pairs(catalogs[locale] or {})do
        n=n+1
        if key:find("%",1,true) then
            local signature=Signature(key)
            if signature and Signature(value)~=signature then bad=bad+1 end
        end
    end
    return {locale=locale,handbook=T.GetHandbookLocale(),pending=T.HasPendingLanguage(),
        catalog=n,formatMismatch=bad,formatFallbacks=formatFallbacks}
end

-- Date display only. The caller retains the original epoch and UTC/local
-- choice. Catalogs may rearrange calendar fields, not change that choice.
-- Preserve the existing client-formatted output when no date key is supplied.
local monthShort={"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"}
local datePatterns={
    ["!%d %b %y %H:%M"]=true,["!%d %b %Y %H:%M"]=true,["!%d %b %Y"]=true,
    ["!%b %d"]=true,["!%b %d, %Y"]=true,["%b %d, %Y"]=true,["%b %d - %H:%M"]=true,
}
function T.Date(pattern,epoch,formatter)
    if not datePatterns[pattern] or type(epoch)~="number" or epoch~=epoch then return nil end
    formatter=formatter or date
    if type(formatter)~="function" then return nil end
    local ok,original=pcall(formatter,pattern,epoch)
    if not ok or type(original)~="string" then return nil end
    local utc=pattern:sub(1,1)=="!"
    local source=utc and pattern:sub(2) or pattern
    local chosen=T.Text(source)
    if not catalogs[locale] then return original end
    -- Only supported calendar fields; reject a malformed translation.
    if chosen:gsub("%%[YymdbHM]",""):find("%%") or chosen:find("!",1,true) then return original end
    local failed=false
    local rendered=chosen:gsub("%%([YymdbHM])",function(token)
        local good,value=pcall(formatter,(utc and "!" or "").."%"..(token=="b" and "m" or token),epoch)
        if not good or type(value)~="string" then failed=true;return "" end
        if token=="b" then
            local key=monthShort[tonumber(value)]
            if not key then failed=true;return "" end
            return T.Text(key)
        end
        return value
    end)
    if failed then return original end
    return rendered
end
