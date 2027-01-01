local _, ns = ...

-- One small font-discovery adapter; not a second settings owner.
-- LibSharedMedia-3.0 was provided as a reference API and supplies registered
-- font names, not an actual font pack. It is entirely optional at runtime.
local Fonts = {}
ns.Fonts = Fonts

local builtins = {
    { key = "default", label = "Blizzard Default", path = nil },
    { key = "builtin:Arial Narrow", label = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
    { key = "builtin:Friz Quadrata", label = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
    { key = "builtin:Morpheus", label = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
    { key = "builtin:Skurri", label = "Skurri", path = "Fonts\\SKURRI.TTF" },
}

local function Library()
    if type(LibStub) ~= "function" and type(LibStub) ~= "table" then return nil end
    local ok,lib=pcall(function()return LibStub("LibSharedMedia-3.0",true)end)
    if ok and type(lib)=="table" then return lib end
end

local function SharedPath(lib,name)
    if not lib or type(lib.Fetch)~="function" or type(name)~="string" or #name==0 or #name>124 or name:find("%c") then return nil end
    local ok,path=pcall(lib.Fetch,lib,"font",name,true)
    if ok and type(path)=="string" and path~="" then return path end
end

function Fonts.Resolve(key)
    if key == nil or key == "default" then return nil end
    for _, entry in ipairs(builtins) do
        if entry.key == key then return entry.path end
    end
    if type(key) == "string" and key:sub(1, 4) == "lsm:" then
        local lib = Library()
        return SharedPath(lib,key:sub(5))
    end
    return nil
end

-- Some font objects apply the face without returning a success flag.
-- Verify the actual face in that case, including on recycled sample rows.
function Fonts.ApplyFace(region,path,size,flags)
    if (issecretvalue and issecretvalue(path)) or type(path)~="string" or path=="" then return false end
    local ok,result=pcall(region.SetFont,region,path,size,flags)
    if not ok or (issecretvalue and issecretvalue(result)) or result==false then return false end
    if result==true or result==1 then return true end
    if type(region.GetFont)~="function" then return false end
    local read,actual=pcall(region.GetFont,region)
    if not read or (issecretvalue and issecretvalue(actual)) or type(actual)~="string" then return false end
    return actual==path or actual:lower():gsub("\\","/")==path:lower():gsub("\\","/")
end

-- Validate actual font availability without touching Blizzard font objects.
local probe
function Fonts.IsUsable(path)
    if (issecretvalue and issecretvalue(path)) or type(path)~="string" or path=="" then return false end
    if not probe and type(CreateFont)=="function" then
        local ok,value=pcall(CreateFont,"DuelsReimaginedFontProbe")
        if ok then probe=value end
    end
    if not probe then return true end -- clients without the private probe API
    return Fonts.ApplyFace(probe,path,14,"")
end
function Fonts.DefaultPath()
    local path=STANDARD_TEXT_FONT
    return Fonts.IsUsable(path) and path or "Fonts\\FRIZQT__.TTF"
end
function Fonts.ResolveInterface(matched)
    if Fonts.IsUsable(matched) then return matched end
    local path=Fonts.Resolve(ns.Settings and ns.Settings.Get("fontChoice"))
    return Fonts.IsUsable(path) and path or Fonts.DefaultPath()
end
function Fonts.GetInterfacePath()
    if ns.Theme and ns.Theme.GetInterfaceFont then return ns.Theme.GetInterfaceFont() end
    return Fonts.ResolveInterface(ns.Theme and ns.Theme.GetMatchedFont and ns.Theme.GetMatchedFont())
end
function Fonts.GetCountdownPath(key,compact)
    -- Test an explicit choice on the countdown's own text, just as the picker
    -- does. A separate probe must not veto an otherwise working selection.
    local path=Fonts.Resolve(key)
    if path then return path end
    local matched=compact and key=="default" and ns.Theme and ns.Theme.GetMatchedFont and ns.Theme.GetMatchedFont()
    if Fonts.IsUsable(matched) then return matched end
    return Fonts.GetInterfacePath()
end
-- EditBoxes may share ChatFontNormal or a template font object. Never
-- mutate a shared Blizzard object while styling addon-owned input.
local privateFonts=setmetatable({},{__mode="k"})
local privateCount=0
function Fonts.OwnEditBox(region)
    if privateFonts[region] then return true end
    if type(CreateFont)~="function" or type(region.GetObjectType)~="function" or region:GetObjectType()~="EditBox" then return true end
    privateCount=privateCount+1
    local ok,private=pcall(CreateFont,"DuelsReimaginedInputFont"..privateCount)
    if not ok or not private then return false end
    local copied=pcall(function()
        local shared=region:GetFontObject()
        if shared and private.CopyFontObject then private:CopyFontObject(shared)
        else private:SetFont(Fonts.GetInterfacePath(),13,"") end
        region:SetFontObject(private)
    end)
    if copied then privateFonts[region]=private end
    return copied
end
-- Register once per actual library; late font registration is event-driven.
local observedLibrary
function Fonts.ObserveLibrary(onChanged)
    local lib=Library()
    if not lib or lib==observedLibrary or type(lib.RegisterCallback)~="function" then return false end
    local ok=pcall(lib.RegisterCallback,Fonts,"LibSharedMedia_Registered",function(_,kind)
        if kind=="font" then onChanged() end
    end)
    if ok then observedLibrary=lib end
    return ok
end

function Fonts.GetChoices(selected, omitDefault)
    local list, seen = {}, {}
    for _, entry in ipairs(builtins) do
        if not omitDefault or entry.key~="default" then
            list[#list + 1] = { key = entry.key, label = entry.label }
            seen[entry.key] = true
        end
    end
    local lib = Library()
    if lib and type(lib.List) == "function" then
        local ok,names=pcall(lib.List,lib,"font")
        if ok and type(names)=="table" then
            for _,name in ipairs(names) do
                if type(name)=="string" and #name<=124 then
                    local key="lsm:"..name
                    if not seen[key] and SharedPath(lib,name) then
                        list[#list+1]={key=key,label=name}
                        seen[key]=true
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.key == "default" then return true end
        if b.key == "default" then return false end
        return a.label:lower() < b.label:lower()
    end)
    -- Keep stored third-party selections visible when their addon is absent.
    selected = selected or (ns.Settings and ns.Settings.Get("fontChoice")) or "default"
    if not seen[selected] then
        list[#list + 1] = { key = selected, label = selected:gsub("^lsm:", "") ..
            " (unavailable)" }
    end
    return list
end

function Fonts.GetCountdownChoices(selected)
    local choices=Fonts.GetChoices(selected,false)
    for _,choice in ipairs(choices) do
        if choice.key=="default" then
            choice.label=ns.Localization and ns.Localization.Text("Follow interface font") or "Follow interface font"
        end
    end
    return choices
end

-- A font sample is independent of Style's themed font registry. Resolve each
-- visible choice afresh, including recycled rows and missing media.
function Fonts.PaintSample(region,key,label,size,width)
    local fallback="Fonts\\FRIZQT__.TTF"
    local follow=ns.Localization and ns.Localization.Text("Follow interface font") or "Follow interface font"
    local path=key=="default" and (label==follow and Fonts.GetInterfacePath() or (STANDARD_TEXT_FONT or fallback)) or Fonts.Resolve(key) or fallback
    local function Apply(face,pt)
        return Fonts.ApplyFace(region,face,pt,"")
    end
    if not Apply(path,size) then
        path=fallback
        Apply(path,size)
    end
    region:SetText(label or "")
    -- Unbounded measurement avoids treating already-clipped text as fitting.
    local measure=region.GetUnboundedStringWidth or region.GetStringWidth
    if type(measure)=="function" then
        local ok,v=pcall(measure,region)
        if ok and type(issecretvalue)=="function" then
            local safe,secret=pcall(issecretvalue,v)
            if not safe or secret then ok=false end
        end
        if ok and type(v)=="number" and v>width and v<math.huge then
            Apply(path,math.max(10,math.floor(size*width/v)))
        end
    end
end
