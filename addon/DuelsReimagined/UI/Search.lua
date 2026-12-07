local _, ns = ...
local L=ns.Localization and ns.Localization.Text or function(s)return s or "" end

-- One searchable registry for every visible page, setting and header action.
-- Owners register their actual controls; search never maintains a second
-- hardcoded feature list or pretends unfinished screens exist.
local Search = { entries = {}, order = {} }
ns.Search = Search

local function Normalize(value)
    if type(value) ~= "string" then return "" end
    return value:lower():gsub("[%p%c]", " "):gsub("%s+", " ")
        :gsub("^%s+", ""):gsub("%s+$", "")
end

function Search.Register(id, title, where, details, activate, available)
    if type(id) ~= "string" or type(title) ~= "string" or
        type(activate) ~= "function" then return end
    if not Search.entries[id] then Search.order[#Search.order + 1] = id end
    local displayTitle,displayWhere,displayDetails=L(title),L(where or ""),L(details or "")
    Search.entries[id] = {
        id = id, sourceTitle=title,sourceWhere=where or "",sourceDetails=details or "",
        title = displayTitle, where = displayWhere,
        details = displayDetails, activate = activate,
        -- An unavailable action should not show up as a dead search result.
        available = type(available) == "function" and available or nil,
        titleKey = Normalize(displayTitle),
        whereKey = Normalize(displayWhere),
        keywords = Normalize((title or "") .. " " ..
            (where or "") .. " " .. (details or "") .. " " ..
            displayTitle .. " " .. displayWhere .. " " .. displayDetails),
    }
end

-- Refresh eager registrations after the settings owner receives the saved
-- language. Routing IDs, availability predicates and actions stay unchanged.
function Search.RefreshLanguage()
    for _,id in ipairs(Search.order) do
        local item=Search.entries[id]
        Search.Register(id,item.sourceTitle,item.sourceWhere,item.sourceDetails,item.activate,item.available)
    end
end

function Search.Query(value)
    local term = Normalize(value)
    if term == "" then return {} end
    local matches = {}
    for _, id in ipairs(Search.order) do
        local item = Search.entries[id]
        local all = true
        for word in term:gmatch("%S+") do
            if not item.keywords:find(word, 1, true) then
                all = false
                break
            end
        end
        local available = true
        if item.available then
            local ok, result = pcall(item.available)
            available = ok and result == true
        end
        if all and available then
            local score = 10
            if item.titleKey == term then score = 100
            elseif item.titleKey:sub(1, #term) == term then score = 80
            elseif item.titleKey:find(term, 1, true) then score = 60
            elseif item.whereKey:find(term, 1, true) then score = 30 end
            matches[#matches + 1] = { item = item, score = score }
        end
    end
    table.sort(matches, function(a, b)
        if a.score == b.score then
            return a.item.title < b.item.title
        end
        return a.score > b.score
    end)
    local results = {}
    -- Keep the complete result list. Header presents six at a time and
    -- allows keyboard/wheel browsing, so no result is silently truncated.
    for i = 1, #matches do
        results[i] = matches[i].item
    end
    return results
end

function Search.Open(item)
    if item and type(item.activate) == "function" then
        item.activate()
        return true
    end
    return false
end
