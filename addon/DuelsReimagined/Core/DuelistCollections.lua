local _,ns=...
-- Cosmetic rewards derive from the same achievement evaluator as titles.
-- Only selected IDs are persisted, never a second unlock ledger.
local K={};ns.DuelistCollections=K
-- Faction, default and achievement scenes use original addon artwork.
-- All selectable background scenes use original addon artwork.
local customFiles={
    ["alliance"]="alliance.tga",
    ["black-temple"]="black-temple.tga",
    ["blood"]="blood.tga",
    ["bronze"]="bronze.tga",
    ["celestial"]="celestial.tga",
    ["coliseum"]="coliseum.tga",
    ["dalaran"]="dalaran.tga",
    ["frost"]="frost.tga",
    ["gladiator"]="gladiator.tga",
    ["glory"]="glory.tga",
    ["grandmaster"]="grandmaster.tga",
    ["horde"]="horde.tga",
    ["inferno"]="inferno.tga",
    ["molten-core"]="molten-core.tga",
    ["naxxramas"]="naxxramas.tga",
    ["nether"]="nether.tga",
    ["shadow"]="shadow.tga",
    ["sunwell"]="sunwell.tga",
    ["ulduar"]="ulduar.tga",
}
-- Each existing custom scene has its own landscape tile and portrait artwork.
local portraits={
    ["alliance"]="alliance-showcase.blp",
    ["black-temple"]="black-temple-showcase.blp",
    ["blood"]="blood-showcase.blp",
    ["bronze"]="bronze-showcase.blp",
    ["celestial"]="celestial-showcase.blp",
    ["coliseum"]="coliseum-showcase.blp",
    ["dalaran"]="dalaran-showcase.blp",
    ["frost"]="frost-showcase.blp",
    ["gladiator"]="gladiator-showcase.blp",
    ["glory"]="glory-showcase.blp",
    ["grandmaster"]="grandmaster-showcase.blp",
    ["horde"]="horde-showcase.blp",
    ["inferno"]="inferno-showcase.blp",
    ["molten-core"]="molten-core-showcase.blp",
    ["naxxramas"]="naxxramas-showcase.blp",
    ["nether"]="nether-showcase.blp",
    ["shadow"]="shadow-showcase.blp",
    ["sunwell"]="sunwell-showcase.blp",
    ["ulduar"]="ulduar-showcase.blp",
}
local function TexturePath(id)
    local file=customFiles[id]
    return file and "Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Backgrounds\\"..file or nil
end
local catalog={}
local function Background(id,name,group,achievement,art)
    art=art or {}
    local path=TexturePath(id)
    if path then art.texture=path end
    catalog[#catalog+1]={"background",id,name,achievement,nil,nil,nil,
        group=group,art=art}
end
Background("bronze","Classic Bronze","Default",nil,{color={.065,.055,.048}})
Background("faction","Faction Pride (Auto)","Faction",nil,{autoFaction=true})
Background("alliance","Alliance Pride","Faction",nil,{faction="Alliance"})
Background("horde","Horde Pride","Faction",nil,{faction="Horde"})
local function Lore(id,name,group,achievement)
    Background(id,name,group,achievement)
end
-- The six original IDs keep their original eligibility and saved selection.
-- Changing their visuals does not re-lock a player's earned reward.
Lore("blood","Blackrock Depths","Lore","rising")
Lore("inferno","Frozen Throne","Lore","seasoned")
Lore("frost","Icecrown Citadel","Lore","unstoppable")
Lore("shadow","Banshee's Fall","Lore","conqueror")
Lore("celestial","Emerald Dream","Lore","born")
Lore("glory","Eternal Glory","Legacy","legend")
Lore("black-temple","Black Temple","Lore","master")
Lore("molten-core","Molten Core","Lore","spree")
Lore("naxxramas","Naxxramas","Lore","dedicated")
Lore("sunwell","Sunwell Radiance","Lore","duelist")
Lore("ulduar","Ulduar Forge","Lore","warveteran")
Lore("coliseum","Champion's Coliseum","Tournament","tourwin")
Lore("grandmaster","Grandmaster's Legacy","Competitive","grandmaster")
Lore("gladiator","Gladiator's Arena","Competitive","rated")
Lore("nether","Twisting Nether","Lore","rankedrivals")
Lore("dalaran","Dalaran Arena","Zones","challenger")
local borders={
    {"border","bronze","Classic Bronze",nil,nil,{.63,.43,.23},{.29,.19,.10}},
    {"border","iron","Battle Forged","tested",nil,{.62,.65,.69},{.25,.28,.31}},
    {"border","blood","Bloodforged","spree",nil,{.88,.27,.15},{.40,.12,.08}},
    {"border","frost","Frostbound","untouchable",nil,{.37,.78,1},{.12,.31,.52}},
    {"border","champion","Golden Champion","tourwin",nil,{1,.76,.27},{.47,.31,.09}},
    {"border","grandmaster","Grandmaster's Legacy","grandmaster",nil,{.82,.48,1},{.34,.15,.55}},
    {"border","challenger-crest","Challenger's Crest","challenge-w9",nil,{.92,.68,.30},{.49,.22,.52}},
}
for _,d in ipairs(borders) do catalog[#catalog+1]=d end
-- Effects use the existing achievement and cosmetic selection owner.
catalog[#catalog+1]={"effect","none","None",nil,nil,nil,nil,art={style="none",color={0,0,0},particles=0}}
catalog[#catalog+1]={"effect","golden","Golden Shimmer",nil,nil,nil,nil,art={style="spark",color={1,0.73,0.24},particles=8}}
catalog[#catalog+1]={"effect","frostfall","Frostfall","first",nil,nil,nil,art={style="snow",color={0.52,0.83,1},particles=10}}
catalog[#catalog+1]={"effect","embers","Embers","double",nil,nil,nil,art={style="ember",color={1,0.38,0.09},particles=10}}
catalog[#catalog+1]={"effect","arcane","Arcane Flow","meet",nil,nil,nil,art={style="flow",color={0.73,0.37,1},particles=6}}
catalog[#catalog+1]={"effect","shadow-mist","Shadow Mist","fearless",nil,nil,nil,art={style="mist",color={0.53,0.28,0.84},particles=6}}
catalog[#catalog+1]={"effect","fel","Fel Corruption","master",nil,nil,nil,art={style="flame",color={0.35,1,0.12},particles=8}}
catalog[#catalog+1]={"effect","celestial-rays","Celestial Rays","dedicated",nil,nil,nil,art={style="rays",color={1,0.85,0.48},particles=5}}
catalog[#catalog+1]={"effect","lightning","Lightning","unstoppable",nil,nil,nil,art={style="arc",color={0.35,0.67,1},particles=4}}
catalog[#catalog+1]={"effect","eternal-wind","Eternal Wind","challenger",nil,nil,nil,art={style="wind",color={0.64,0.86,1},particles=6}}
catalog[#catalog+1]={"effect","bloodlust","Bloodlust","untouchable",nil,nil,nil,art={style="ember",color={1,0.13,0.17},particles=8}}
catalog[#catalog+1]={"effect","void-echo","Void Echo","grandmaster",nil,nil,nil,art={style="void",color={0.48,0.22,0.85},particles=6}}
-- Result styles are appearance-only; they never own outcome or rating data.
catalog[#catalog+1]={"result","classic","Classic Triumph",nil,nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelResultBanner.tga",color={1,0.79,0.37}}}
catalog[#catalog+1]={"result","frozen","Frozen Triumph","first",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultFrozen.blp",motion="frozen",color={0.65,0.88,1}}}
catalog[#catalog+1]={"result","infernal","Infernal Triumph","seasoned",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultInfernal.blp",motion="infernal",color={1,0.64,0.27}}}
catalog[#catalog+1]={"result","arcane","Arcane Triumph","challenger",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultArcane.blp",motion="arcane",color={0.84,0.63,1}}}
catalog[#catalog+1]={"result","fel","Fel Triumph","master",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultFel.blp",motion="fel",color={0.69,1,0.42}}}
catalog[#catalog+1]={"result","celestial","Celestial Triumph","dedicated",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultCelestial.blp",motion="celestial",color={1,0.92,0.62}}}
catalog[#catalog+1]={"result","horde","Horde Glory","born",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultHorde.blp",motion="horde",color={1,0.66,0.36}}}
catalog[#catalog+1]={"result","alliance","Alliance Glory","born",nil,nil,nil,art={texture="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\ResultAlliance.blp",motion="alliance",color={0.67,0.85,1}}}
local function Client()
    return ns.Client and ns.Client.Kind and ns.Client.Kind() or "unsupported"
end
local function Supported(d,client)
    return d~=nil
end
local index={background={},border={},effect={},result={}}
local rewards={}
for _,d in ipairs(catalog) do
    assert(not index[d[1]][d[2]])
    index[d[1]][d[2]]=d
    if d[4] then
        assert(ns.Achievements.GetRequirement(d[4]),"Unknown collection achievement")
        local v=rewards[d[4]] or {};rewards[d[4]]=v
        v[#v+1]=(d[1]=="background" and "Background: " or d[1]=="effect" and "Effect: " or d[1]=="result" and "Result style: " or "Border: ")..d[3]
    end
end
function K.IsKnown(kind,id)
    return type(kind)=="string" and type(id)=="string" and index[kind] and index[kind][id]~=nil or false
end
-- Retired background namespace: read old preferences as unset, never equip them.
function K.IsRetired(kind,id)
    return kind=="background" and type(id)=="string" and id:match("^spec%-%d+$")~=nil
end
function K.Rewards(id)
    local v=rewards[id];return v and table.concat(v,"; ") or nil
end
function K.IsSupported(kind,id,client)
    return K.IsKnown(kind,id) and Supported(index[kind][id],client or Client())
end
local function Copy(d,client)
    if not d then return nil end
    local r={kind=d[1],id=d[2],name=d[3],
        achievement=d[4],group=d.group,color=d[6] and {unpack(d[6])},accent=d[7] and {unpack(d[7])}}
    if d.art then
        for k,v in pairs(d.art) do r[k]=type(v)=="table" and {unpack(v)} or v end
    end
    return r
end
function K.Art(kind,id)
    local client=Client()
    return K.IsSupported(kind,id,client) and Copy(index[kind][id],client) or nil
end
-- Single source of background paths, including automatic faction and raw default IDs.
local function SceneId(art,faction)
    if art.autoFaction or art.id=="faction" then
        return faction=="Alliance" and "alliance" or faction=="Horde" and "horde" or "bronze"
    end
    return art.id
end
function K.TextureFor(art,faction)
    if not art then return nil end
    local id=SceneId(art,faction)
    if art.autoFaction or art.id=="faction" then return TexturePath(id) end
    return art.texture or TexturePath(id)
end
function K.ShowcaseTextureFor(art,faction)
    if not art then return nil end
    local id=SceneId(art,faction)
    local tile=K.TextureFor(art,faction)
    if portraits[id] and tile==TexturePath(id) then
        return "Interface\\AddOns\\DuelsReimagined\\Media\\Artwork\\Backgrounds\\"..portraits[id],.5
    end
    return tile,2
end
function K.Groups(model)
    local available={}
    for _,r in ipairs(model and model.rows or {}) do if r.kind=="background" then available[r.group]=true end end
    local out={{key="All",label="All backgrounds"}}
    for _,key in ipairs({"Default","Faction","Lore","Zones","Competitive","Tournament","Legacy"}) do
        if available[key] then out[#out+1]={key=key,label=key} end
    end
    return out
end
function K.InGroup(row,group)
    return group=="All" or row.group==group
end
function K.Default(kind)
    if kind=="background" then
        return ns.Settings and ns.Settings.Get and ns.Settings.Get("profileFactionBackdrop")==false and "bronze" or "faction"
    end
    return kind=="result" and "classic" or kind=="effect" and "none" or "bronze"
end
function K.Model(data,titleModel)
    local scope=data and data.scope or "LOCAL"
    local client=Client()
    local model={scope=scope,rows={},byKind={background={},border={},effect={},result={}},equipped={},saved={},counts={background={earned=0,total=0},border={earned=0,total=0},effect={earned=0,total=0},result={earned=0,total=0}},editable=false,effectEditable=false,resultEditable=false}
    local real=scope=="LOCAL" and data and not data.storageReason and not data.recordingDisabled
    local observed={}
    if real then for _,r in ipairs(data.rows or {}) do observed[r.id]=r end end
    local prefs=ns.Settings
    if scope=="LOCAL" and prefs and prefs.GetCharacterCosmetic then
        local bg,ok=prefs.GetCharacterCosmetic("background")
        local border,ok2=prefs.GetCharacterCosmetic("border")
        model.saved.background=bg;model.saved.border=border
        model.editable=ok==true and ok2==true
        local effect,ok3=prefs.GetCharacterCosmetic("effect")
        model.saved.effect=effect;model.effectEditable=model.editable and ok3==true
        local result,ok4=prefs.GetCharacterCosmetic("result")
        model.saved.result=result;model.resultEditable=model.editable and ok4==true
    end
    for _,d in ipairs(catalog) do
        if Supported(d,client) then
        local r=Copy(d,client)
        local desc,target
        if d[4] then desc,target=ns.Achievements.GetRequirement(d[4]) end
        local a=observed[d[4]]
        local eligible=a and not a.testOnly and not a.unavailable and not a.hidden
        r.requirement=desc or "Available by default."
        r.target=target or 1
        r.earned=not d[4] or (eligible and a.earned==true) or false
        r.available=not d[4] or not not eligible
        r.progress=not d[4] and 1 or eligible and math.min(r.target,math.max(0,a.progress or 0)) or 0
        model.rows[#model.rows+1]=r;model.byKind[r.kind][r.id]=r
        local c=model.counts[r.kind];c.total=c.total+1;if r.earned then c.earned=c.earned+1 end
        end
    end
    for _,kind in ipairs({"background","border","effect","result"}) do
        local id=model.saved[kind]
        model.equipped[kind]=id and model.byKind[kind][id] and model.byKind[kind][id].earned and id or K.Default(kind)
    end
    model.counts.title={earned=titleModel and titleModel.earned or 0,total=titleModel and titleModel.total or 40}
    model.total=model.counts.background.total+model.counts.border.total+model.counts.title.total+model.counts.effect.total+model.counts.result.total
    model.earned=model.counts.background.earned+model.counts.border.earned+model.counts.title.earned+model.counts.effect.earned+model.counts.result.earned
    return model
end
-- Resolve against fresh genuine local achievement evidence, not the gallery preview.
function K.EquippedResult()
    local fallback=K.Art("result","classic")
    local prefs,source=ns.Settings,ns.CompetitivePreview
    if not prefs or not prefs.GetCharacterCosmetic or not source or not source.Local then return fallback end
    local id,valid=prefs.GetCharacterCosmetic("result")
    if not valid or not id or id=="classic" or not K.IsKnown("result",id) then return fallback end
    local ok,model=pcall(function()
        local data=source.Local()
        if not data or data.scope~="LOCAL" then return nil end
        return K.Model(ns.Achievements.Current(data))
    end)
    if ok and model and model.equipped.result==id then return K.Art("result",id) end
    return fallback
end
-- The gallery and result renderer share the exact same transparent texture.
function K.ResultTexture(style)
    local d=type(style)=="table" and index.result[style.id]
    return d and d.art.texture or nil
end
function K.Equip(kind,id)
    if kind~="background" and kind~="border" and kind~="effect" and kind~="result" then return false,"Unknown collection category." end
    if id~=nil and not K.IsSupported(kind,id) then return false,"This collectible is unavailable on your client." end
    local source=ns.CompetitivePreview
    if not source or source.IsActive() then return false,"Collection changes are unavailable in a test." end
    local prefs=ns.Settings
    if not prefs or not prefs.SetCharacterCosmetic then return false,"Collection preferences unavailable." end
    if id~=nil and index[kind][id][4] then
        local ok,model=pcall(function()
            local d=source.Local()
            if not d or d.scope~="LOCAL" then return nil end
            return K.Model(ns.Achievements.Current(d))
        end)
        if not ok or not model or not model.byKind[kind][id].earned then return false,"Earn this collectible first." end
    end
    if (kind=="effect" and id=="none") or (kind=="result" and id=="classic") then id=nil end
    if not prefs.SetCharacterCosmetic(kind,id) then return false,"Collection preferences unavailable." end
    return true
end
