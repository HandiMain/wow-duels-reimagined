local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end

-- One searchable registry for every visible page, setting and header action.
-- Owners register their actual controls; search never maintains a second
-- hardcoded feature list or pretends unfinished screens exist.
local Search = { entries = {}, order = {} }
ns.Search = Search
local diagnostic={matches=0,route="unknown"}
function Search.GetDiagnosticSnapshot()return {matches=diagnostic.matches,route=diagnostic.route}end

-- Search-only folding. Never normalize a displayed name, route key or saved value.
-- Lua's byte-oriented lower() does not handle accented Latin or Cyrillic.
-- Fold Latin accents (including Lithuanian), Cyrillic case, and common separators;
-- leave CJK and Korean text byte-identical.
local fold={}
local latin={
    a="ÀÁÂÃÄÅĀĂĄàáâãäåāăą",c="ÇĆČçćč",d="ĎĐďđ",e="ÈÉÊËĒĖĘĚèéêëēėęě",
    i="ÌÍÎÏĪĮİìíîïīįı",l="Łł",n="ÑŃŇñńň",o="ÒÓÔÕÖØŌŐòóôõöøōő",
    r="Řř",s="ŚŠŞśšş",t="ŤŢťţ",u="ÙÚÛÜŪŮŰŲùúûüūůűų",y="ÝŸýÿ",z="ŹŻŽźżž",
    ae="Ææ",oe="Œœ",ss="ß",
}
for replacement,chars in pairs(latin) do
    for ch in chars:gmatch("[\194-\223][\128-\191]") do fold[ch]=replacement end
end
for n=0,31 do
    fold[string.char(208,144+n)]=n<16 and string.char(208,176+n) or string.char(209,128+n-16)
end
fold["Ё"],fold["ё"]="е","е"
local function Normalize(value)
    if type(value) ~= "string" then return "" end
    return (value:lower():gsub("[\194-\223][\128-\191]",fold)
        :gsub("ẞ","ss"):gsub("\204[\128-\191]",""):gsub("\205[\128-\175]","")
        :gsub("　"," "):gsub("—"," "):gsub("–"," "):gsub("·"," "):gsub("•"," ")
        :gsub("[%p%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Presentation only: keep the registry's accent/case folding, but map the
-- normalized bytes back to whole source characters before adding color codes.
-- A match in a description does not fabricate a match in the displayed title.
function Search.HighlightTitle(title, query)
    title=type(title)=="string" and title or ""
    local term=Normalize(query)
    local function Plain(text) return (text:gsub("|","||")) end
    if term=="" or title=="" then return Plain(title) end
    local parts,starts,ends,marked={}, {}, {}, {}
    local n=0
    for pos,ch in title:gmatch("()([%z\1-\127\194-\244][\128-\191]*)") do
        local key=Normalize(ch)
        local last=pos+#ch-1
        if key~="" then
            parts[#parts+1]=key
            for i=1,#key do
                n=n+1; starts[n],ends[n]=pos,last
            end
        elseif ch:match("^[\204][\128-\191]$") or ch:match("^[\205][\128-\175]$") then
            -- Include combining accents in the preceding highlighted glyph.
            if n>0 then
                local start=starts[n]
                local j=n
                while j>0 and starts[j]==start do ends[j]=last; j=j-1 end
            end
        elseif n>0 and parts[#parts]~=" " then
            parts[#parts+1]=" "; n=n+1; starts[n],ends[n]=pos,last
        end
    end
    local normalized=table.concat(parts)
    for word in term:gmatch("%S+") do
        local offset=1
        while offset<=#normalized do
            local first,last=normalized:find(word,offset,true)
            if not first then break end
            for i=starts[first],ends[last] do marked[i]=true end
            offset=first+1
        end
    end
    local output,active={},false
    for i=1,#title do
        local lit=marked[i]==true
        if lit~=active then
            output[#output+1]=lit and "|cffffc857" or "|r"
            active=lit
        end
        output[#output+1]=Plain(title:sub(i,i))
    end
    if active then output[#output+1]="|r" end
    return table.concat(output)
end

-- Search vocabulary is deliberately local and attached to existing destinations.
-- References: Polestar Core/Search.lua (match tiers), EllesmereUI_GlobalSearch.lua
-- (field relevance), Cinematic UI/Find.lua (typo tolerance). Independent implementation.
local aliases={
    ["setting:duelHUDHideCombat"]="hide widget during pve combat widget disappeared slėpti valdiklį kovoje",
    ["setting:duelHUDEnabled"]="show hide widget missing disappeared valdiklis dingo",
    ["setting:duelHUDAutoExpand"]="unfold expand widget challenge request",
    ["setting:duelHUDHideSpectator"]="hide widget watching spectator",
    ["setting:duelHUDScale"]="resize widget bigger smaller size",
    ["setting:duelHUDOpacity"]="widget transparent transparency",
    ["setting:fontScale"]="text font size too small bigger šriftas tekstas",
    ["setting:duelCountdownSoundPack"]="countdown audio voice no sound",
    ["setting:duelFightSoundPack"]="fight start audio",
    ["studio:action-wheel"]="radial menu hotkeys shortcuts wheel",
    ["setting:previewResultwon"]="win victory animation",
    ["setting:previewResultlost"]="lose loss defeat animation",
    ["setting:previewBoundary"]="outside duel zone range circle",
    ["diagnostics:open"]="lag performance error bug addon not working support troubleshooting ranked not working",
    ["setting:reduceMotion"]="animations too much motion animation less",
    ["setting:notificationEnabled"]="notification notifications popup alerts pranešimai",
}
local synonyms={
    audio="sound", sounds="sound", hp="health", hotkey="keybind", hotkeys="keybind",
    keybindings="keybind", radial="wheel", replay="review", replays="review",
    elo="rating", mmr="rating", opacity="transparency", win="victory", lose="defeat",
    lost="defeat", pve="combat", lag="performance", ["1v1"]="duel",
    garsas="sound", garsai="sound", dvikova="duel", reitingas="rating",
}
local stop={how=true,to=true,the=true,a=true,an=true,my=true,can=true,i=true,["do"]=true,
    is=true,of=true,["for"]=true,["in"]=true,on=true,during=true,please=true,kaip=true}
local function Words(s)
    local list,seen={},{}
    for w in s:gmatch("%S+") do
        if not seen[w] then list[#list+1]=w;seen[w]=true end
    end
    return list
end
-- A single insertion, deletion, substitution or adjacent transposition.
-- ASCII only: normalized Lithuanian is supported; other scripts use literal matches.
local function NearOne(a,b)
    local n,m=#a,#b
    if n<4 or n>24 or math.abs(n-m)>1 or not a:match("^[a-z0-9]+$") or not b:match("^[a-z0-9]+$") then return false end
    if n>m then a,b=b,a;n,m=m,n end
    local i=1
    while i<=n and a:byte(i)==b:byte(i) do i=i+1 end
    if n==m then
        if a:sub(i+1)==b:sub(i+1) then return true end
        return i<n and a:byte(i)==b:byte(i+1) and a:byte(i+1)==b:byte(i) and a:sub(i+2)==b:sub(i+2)
    end
    return a:sub(i)==b:sub(i+1)
end
local function Near(a,b)
    return NearOne(a,b) or (#a>=5 and #b>5 and b:sub(-1)=="s" and NearOne(a,b:sub(1,-2))) or false
end
local function Field(words,w,alternate,cache,allowFuzzy)
    local best=0
    for _,v in ipairs(words) do
        if v==w then return 100 end
        if (alternate and v==alternate) or synonyms[v]==w or (alternate and synonyms[v]==alternate) then best=math.max(best,75)
        elseif #w>=2 and v:sub(1,#w)==w then best=math.max(best,70)
        elseif #w>=3 and v:find(w,1,true) then best=math.max(best,45)
        elseif alternate and v:find(alternate,1,true) then best=math.max(best,40)
        elseif allowFuzzy and best<30 then
            local key=w.."\0"..v
            local hit=cache[key]
            if hit==nil then hit=Near(w,v);cache[key]=hit end
            if hit then best=30 end
        end
    end
    return best
end
local function Available(item)
    if not item.available then return true end
    local ok,result=pcall(item.available)
    return ok and result==true
end

local function LocalizedRoute(where)
    local translated=L(where)
    if translated~=where then return translated end
    -- Routes are authored by the registry callers, not player input. A
    -- full route translation takes precedence over separate category labels.
    if not where:find(" / ",1,true) then return translated end
    local pieces,first={},1
    while true do
        local a,b=where:find(" / ",first,true)
        pieces[#pieces+1]=L(where:sub(first,a and a-1 or #where))
        if not b then break end
        first=b+1
    end
    return table.concat(pieces," / ")
end

-- Presentation only: keep full indexed content, but never render a lesson
-- or a long description as a tooltip. Cut at whole UTF-8 characters.
local function TooltipSnippet(value)
    if type(value)~="string" then return "" end
    local text=value:gsub("%s+"," "):gsub("^ ",""):gsub(" $","")
    local count,last,space=0,0,0
    for pos,ch in text:gmatch("()([%z\1-\127\194-\244][\128-\191]*)") do
        count=count+1
        if count>150 then
            local finish=space>0 and space or last
            return text:sub(1,finish):gsub(" $","").."…"
        end
        last=pos+#ch-1
        if ch==" " and count>=100 then space=pos-1 end
    end
    return text
end

function Search.Register(id, title, where, details, activate, available, presentation)
    if type(id) ~= "string" or type(title) ~= "string" or
        type(activate) ~= "function" then return end
    if not Search.entries[id] then Search.order[#Search.order + 1] = id end
    local displayTitle,displayWhere,displayDetails=L(title),LocalizedRoute(where or ""),L(details or "")
    local preview
    if presentation then displayTitle,displayWhere,displayDetails,preview=presentation() end
    Search.entries[id] = {
        id = id, sourceTitle=title,sourceWhere=where or "",sourceDetails=details or "",
        title = displayTitle, where = displayWhere, presentation=presentation,
        valueReader=Search.entries[id] and Search.entries[id].valueReader,
        details = displayDetails, tooltip=TooltipSnippet(preview or (displayDetails~="" and displayDetails or displayWhere)), activate = activate,
        -- An unavailable action should not show up as a dead search result.
        available = type(available) == "function" and available or nil,
        titleKey = Normalize(displayTitle),
        whereKey = Normalize(displayWhere),
        nameWords=Words(Normalize(title.." "..displayTitle)),
        routeWords=Words(Normalize((where or "").." "..displayWhere)),
        detailWords=Words(Normalize((details or "").." "..displayDetails)),
        aliasWords=Words(Normalize(aliases[id] or "")),
        keywords = Normalize((title or "") .. " " ..
            (where or "") .. " " .. (details or "") .. " " ..
            displayTitle .. " " .. displayWhere .. " " .. displayDetails),
    }
end

-- Refresh eager registrations after the settings owner receives the saved
-- language. Routing IDs, availability predicates and actions stay unchanged.
function Search.RefreshLanguage()
    Search.handbookLocale=ns.Localization and ns.Localization.GetHandbookLocale and ns.Localization.GetHandbookLocale()
    for _,id in ipairs(Search.order) do
        local item=Search.entries[id]
        Search.Register(id,item.sourceTitle,item.sourceWhere,item.sourceDetails,item.activate,item.available,item.presentation)
    end
end

-- Only destination identifiers and bounded counts, never typed queries.
-- History is a session projection; no writes to competitive/player records.
local history={}
local function Remember(item)
    local id=item.id
    if not (id:match("^page:") or id:match("^studio:") or id:match("^handbook:") or id:match("^achievement:") or
        (id:match("^setting:") and ns.Settings and ns.Settings.GetDefault and ns.Settings.GetDefault(id:sub(9))~=nil)) then return end
    for i,entry in ipairs(history) do
        if entry.id==id then
            table.remove(history,i);table.insert(history,1,{id=id,count=math.min(99,entry.count+1)});return
        end
    end
    table.insert(history,1,{id=id,count=1})
    if #history>24 then table.remove(history) end
end
function Search.ClearHistory()
    history={}
end
function Search.HasHistory() return #history>0 end
local function CheckLanguage()
    local locale=ns.Localization and ns.Localization.GetHandbookLocale and ns.Localization.GetHandbookLocale()
    if locale~=Search.handbookLocale then Search.RefreshLanguage() end
end
function Search.Suggestions()
    CheckLanguage()
    local results,labels,seen={}, {}, {}
    local function Add(entry,label)
        local item=Search.entries[entry.id]
        if item and not seen[entry.id] and Available(item) then
            results[#results+1]=item;labels[entry.id]=label;seen[entry.id]=true
        end
    end
    for _,entry in ipairs(history) do
        if #results>=3 then break end
        Add(entry,"Recent")
    end
    local ranked={}
    for i,entry in ipairs(history) do ranked[#ranked+1]={entry=entry,index=i} end
    table.sort(ranked,function(a,b)
        if a.entry.count~=b.entry.count then return a.entry.count>b.entry.count end
        return a.index<b.index
    end)
    for _,v in ipairs(ranked) do
        if #results>=6 then break end
        if v.entry.count>1 then Add(v.entry,"Frequently used") end
    end
    return results,labels
end
function Search.BindValue(id,reader)
    if Search.entries[id] and type(reader)=="function" then Search.entries[id].valueReader=reader end
end
function Search.CurrentValue(item)
    if item and item.valueReader then
        local ok,value=pcall(item.valueReader)
        if ok and type(value)=="string" and value~="" then return value:gsub("|","||") end
    end
    local settings=ns.Settings
    if not item or not settings or not settings.GetDefault or not settings.Get then return nil end
    local key=item.id:match("^setting:(.+)$")
    if not key then return nil end
    local default=settings.GetDefault(key)
    if type(default)~="boolean" and type(default)~="number" then return nil end
    local value=settings.Get(key)
    if type(value)~=type(default) then return nil end
    if type(value)=="boolean" then return L(value and "ON" or "OFF") end
    if value~=value or math.abs(value)>100000 then return nil end
    if key=="fontScale" or key=="menuScale" or key=="duelHUDScale" or key=="duelHUDOpacity" or
        key=="spectatorCardScale" or key=="spectatorCardSpacing" or key=="spectatorScoreScale" then
        return string.format("%d%%",math.floor(value*100+.5))
    end
    -- Other numeric settings may use a unit in the control itself; never guess.
    return nil
end

function Search.Query(value)
    diagnostic.matches=0
    CheckLanguage()
    local term=Normalize(value)
    if term=="" or #term>160 then return {} end
    local words=Words(term)
    if #words>12 then return {} end
    local useful={}
    for _,w in ipairs(words) do if not stop[w] then useful[#useful+1]=w end end
    if #useful==0 then useful=words end
    local matches,cache={},{}
    for _,id in ipairs(Search.order) do
        local item=Search.entries[id]
        local score,all,typos=0,true,0
        for _,w in ipairs(useful) do
            local alt=synonyms[w]
            local name=Field(item.nameWords,w,alt,cache,true)
            local route=Field(item.routeWords,w,alt,cache,true)
            local detail=Field(item.detailWords,w,alt,cache,false)
            local alias=Field(item.aliasWords,w,alt,cache,false)
            local exact=item.keywords:find(w,1,true)~=nil
            local best=math.max(name*3,route*2,detail,alias*2)
            if exact then best=math.max(best,40) end
            if best==0 then all=false;break end
            if not exact and name<=30 and route<=30 and detail==0 and alias==0 then typos=typos+1 end
            if typos>2 then all=false;break end
            score=score+best
        end
        if all and Available(item) then
            local tier=0
            local source=Normalize(item.sourceTitle)
            if item.titleKey==term or source==term then tier=4
            elseif item.titleKey:sub(1,#term)==term or source:sub(1,#term)==term then tier=3
            elseif item.titleKey:find(term,1,true) or source:find(term,1,true) then tier=2
            elseif item.whereKey:find(term,1,true) then tier=1 end
            local boost=0
            for _,entry in ipairs(history) do if entry.id==id then boost=math.min(9,entry.count);break end end
            matches[#matches+1]={item=item,score=tier*10000+score+boost}
        end
    end
    table.sort(matches,function(a,b)
        if a.score~=b.score then return a.score>b.score end
        if a.item.title~=b.item.title then return a.item.title<b.item.title end
        return a.item.id<b.item.id
    end)
    local results={}
    for i=1,#matches do results[i]=matches[i].item end
    diagnostic.matches=#results
    return results
end

local function ObserveRoute(key)
    local E=ns.DeveloperEvidence
    if E and E.Observe then pcall(E.Observe,key) end
end
function Search.Open(item)
    if item and Search.entries[item.id] == item and Available(item) and type(item.activate) == "function" then
        diagnostic.route="rejected"
        if item.activate()==false then ObserveRoute("search_rejected");return false end
        Remember(item)
        diagnostic.route="opened"
        ObserveRoute("search_opened")
        return true
    end
    diagnostic.route="unavailable"
    ObserveRoute("search_unavailable")
    return false
end

-- The Handbook content is loaded before this registry. Register its actual
-- spreads without constructing the book or duplicating translated prose.
if ns.HandbookChapters and ns.Handbook and ns.Client then
    local book=ns.Handbook
    local T=ns.Localization and ns.Localization.HandbookText or L
    local function IndexSpread(chapter,spread,index)
        local fields={spread.title,spread.right,spread.intro,spread.note,spread.tip}
        for _,step in ipairs(spread.steps or {}) do
            fields[#fields+1]=step[1];fields[#fields+1]=step[2]
        end
        local function Details(translate)
            local result={}
            for _,field in ipairs(fields) do if type(field)=="string" then result[#result+1]=translate(field) end end
            return table.concat(result," ")
        end
        local function Identity(v)return v end
        Search.Register("handbook:"..chapter.key..":"..index,spread.title,"Handbook / "..chapter.short,Details(Identity),
            function()return book.Open(chapter.key,index)end,book.CanOpen,
            function()return T(spread.title),L("Handbook").." / "..T(chapter.short),Details(T),T(spread.intro or spread.right or chapter.short)end)
    end
    for _,chapter in ipairs(ns.HandbookChapters(ns.Client.IsRetail())) do
        for index,spread in ipairs(chapter.spreads) do IndexSpread(chapter,spread,index) end
    end
end
