-- Injected local-shaped records, never real match or character data.
local client="retail"
local ns={Client={Kind=function()return client end}}
local root="addon/DuelsReimagined/"
local oldPrefs=_G.DuelsReimaginedCharacterPreferences
local oldAccount=_G.DuelsReimaginedDB
local oldChar=_G.DuelsReimaginedCharacterDB
local oldCompetitive=_G.DuelsReimaginedCompetitiveDB
local oldCreate=CreateFrame
local loader
local function noop()end
CreateFrame=function()
    local frame={RegisterEvent=noop,UnregisterEvent=noop}
    function frame:SetScript(key,fn) self[key]=fn end
    loader=frame;return frame
end
_G.DuelsReimaginedCharacterPreferences=nil
_G.DuelsReimaginedDB={}
for _,file in ipairs({"Settings","Achievements","DuelistTitles","AchievementShowcase","DuelistCollections"}) do
    assert(loadfile(root.."Core/"..file..".lua"))("DuelsReimagined",ns)
end
local K,A,S,T=ns.DuelistCollections,ns.Achievements,ns.Settings,ns.DuelistTitles
assert(not S.SetCharacterCosmetic("background","bronze"))
loader.OnEvent(loader,"ADDON_LOADED","DuelsReimagined")
local sim=false
local live={scope="LOCAL",matches={},recordingDisabled=true}
ns.CompetitivePreview={IsActive=function()return sim end,Local=function()return live end,Get=function()return live end}
local function Read()
    local a=A.Current(live);return K.Model(a,T.Model(a))
end
local model=Read()
assert(model.total==89 and model.earned==8 and #model.rows==47)
assert(model.counts.background.total==20 and model.counts.border.total==7 and model.counts.title.total==42)
for _,row in ipairs(model.rows) do assert(not row.spec and not row.id:match("^spec%-")) end
assert(model.byKind.background.alliance.earned and model.byKind.background.horde.earned)
local paths,count={},0
for _,row in ipairs(model.rows) do
    if row.kind=="background" then
        if row.id~="faction" then
            assert(row.texture and not row.native and not row.atlas and not row.figure and not row.icon)
            assert(not paths[row.texture]);paths[row.texture]=true;count=count+1
            local file=row.texture:gsub("^Interface\\AddOns\\DuelsReimagined\\",root):gsub("\\","/")
            local handle=assert(io.open(file,"rb"));local header=handle:read(18);handle:close()
            assert(#header==18 and header:byte(3)==2 and header:byte(13)==0 and header:byte(14)==2
                and header:byte(15)==0 and header:byte(16)==1 and header:byte(17)==24)
        end
    end
end
assert(count==19)
local portraitCount,portraitPaths=0,{}
for _,row in ipairs(model.rows) do
    if row.kind=="background" and row.id~="faction" then
        local path,aspect=K.ShowcaseTextureFor(row,"Alliance")
        do
            assert(aspect==.5 and path~=row.texture and path:match("%-showcase%.blp$"))
            assert(not portraitPaths[path]);portraitPaths[path]=true
            local file=path:gsub("^Interface\\AddOns\\DuelsReimagined\\",root):gsub("\\","/")
            local handle=assert(io.open(file,"rb"));local header=handle:read(20);handle:close()
            assert(#header==20 and header:sub(1,4)=="BLP2" and header:byte(9)==2)
            assert(header:byte(13)==0 and header:byte(14)==2 and header:byte(17)==0 and header:byte(18)==4)
            portraitCount=portraitCount+1
        end
    end
end
assert(portraitCount==19)
local auto=model.byKind.background.faction
assert(K.TextureFor(auto,"Alliance")==model.byKind.background.alliance.texture)
assert(K.TextureFor(auto,"Horde")==model.byKind.background.horde.texture)
assert(K.TextureFor(auto,"Neutral")==model.byKind.background.bronze.texture)
for faction,id in pairs({Alliance="alliance",Horde="horde",Neutral="bronze"}) do
    local path,aspect=K.ShowcaseTextureFor(auto,faction)
    assert(aspect==.5 and path==K.ShowcaseTextureFor(model.byKind.background[id],faction))
end
local override,overrideAspect=K.ShowcaseTextureFor({id="blood",texture="scene.png"})
assert(override=="scene.png" and overrideAspect==2)
client="forever"
local classic=Read()
assert(classic.total==89 and classic.earned==8 and classic.counts.background.total==20)
assert(#classic.rows==47)
for _,row in ipairs(classic.rows) do
    if row.kind=="background" then
        local path,aspect=K.ShowcaseTextureFor(row,"Horde")
        assert(aspect==.5 and portraitPaths[path])
    end
end
for _,row in ipairs(classic.rows) do assert(not row.spec and not row.id:match("^spec%-")) end
for _,group in ipairs(K.Groups(classic)) do
    assert(group.key=="All" or group.key=="Default" or group.key=="Faction" or group.key=="Lore" or group.key=="Zones" or group.key=="Competitive" or group.key=="Tournament" or group.key=="Legacy")
end
assert(not K.Equip("background","spec-1480"))
assert(not K.IsKnown("background","spec-1480") and not K.IsSupported("background","spec-1480"))
client="retail"
assert(not K.IsSupported("background","spec-1480"))
assert(model.equipped.background=="faction" and model.equipped.border=="bronze" and model.equipped.effect=="none")
assert(model.counts.effect.total==12 and model.counts.effect.earned==2 and model.effectEditable)
assert(not K.Equip("effect","frostfall"))
assert(model.counts.result.total==8 and model.counts.result.earned==1 and model.resultEditable)
assert(model.equipped.result=="classic" and K.EquippedResult().id=="classic")
assert(not K.Equip("result","frozen"))
for id,row in pairs(model.byKind.result) do
    local path=K.ResultTexture(row)
    assert(row.color and path==row.texture and not row.scene and not row.effectId)
    if id=="classic" then
        assert(not row.motion and path:match("DuelResultBanner%.tga$"))
    else
    assert(row.motion==id)
    local file=path:gsub("^Interface\\AddOns\\DuelsReimagined\\",root):gsub("\\","/")
    local handle=assert(io.open(file,"rb"));local header=handle:read(20);handle:close()
    assert(header:sub(1,4)=="BLP2" and header:byte(9)==2 and header:byte(10)==8 and header:byte(11)==7)
    assert(header:byte(13)==0 and header:byte(14)==8 and header:byte(17)==0 and header:byte(18)==4)
    end
end
-- Both faction result styles share the existing 500-win achievement.
local requirement,target=A.GetRequirement("born")
assert(target==500)
assert(K.Rewards("born"):find("Result style: Horde Glory",1,true))
assert(K.Rewards("born"):find("Result style: Alliance Glory",1,true))
assert(not (K.Rewards("conqueror") or ""):find("Result style: Horde Glory",1,true))
for _,kind in ipairs({"retail","forever"}) do
    client=kind
    for _,wins in ipairs({499,500}) do
        local m=K.Model({scope="LOCAL",rows={{id="born",earned=wins>=500,progress=wins}}})
        for _,id in ipairs({"horde","alliance"}) do
            local row=m.byKind.result[id]
            assert(row.achievement=="born" and row.target==500 and row.progress==wins)
            assert(row.earned==(wins>=500))
        end
    end
    local isolated=K.Model({scope="LOCAL",rows={{id="born",earned=true,progress=500,testOnly=true}}})
    assert(not isolated.byKind.result.horde.earned and not isolated.byKind.result.alliance.earned)
end
client="retail"
assert(K.Rewards("rising")=="Background: Blackrock Depths")
assert(K.Rewards("spree")=="Background: Molten Core; Border: Bloodforged")
assert(K.Rewards("tested")=="Border: Battle Forged")
assert(not K.Equip("background","blood") and not K.Equip("border","faction"))
assert(_G.DuelsReimaginedCharacterPreferences==nil)
assert(K.Equip("background","bronze"))
local saved=_G.DuelsReimaginedCharacterPreferences
assert(K.Equip("effect","golden") and saved.profileEffect=="golden" and Read().equipped.effect=="golden")
assert(K.Equip("effect",nil) and saved.profileEffect==nil and Read().equipped.effect=="none")
assert(saved.profileBackground=="bronze" and Read().equipped.background=="bronze")
assert(K.Equip("background","alliance") and Read().equipped.background=="alliance")
assert(K.Equip("background","horde") and Read().equipped.background=="horde")
-- A retired choice must not disable the gallery or erase other cosmetics.
saved.profileBackground="spec-1480"
saved.profileBorder="bronze"
saved.equippedTitle="first";saved.showcase={"begin"}
for _,kind in ipairs({"retail","forever"}) do
    client=kind
    local old=Read()
    assert(old.editable and old.equipped.background=="faction" and old.equipped.border=="bronze")
    assert(saved.profileBackground=="spec-1480" and not K.Equip("background","spec-1480"))
    assert(not S.SetCharacterCosmetic("background","spec-1480"))
end
client="retail"
S.Set("profileFactionBackdrop",false)
assert(Read().equipped.background=="bronze")
S.Set("profileFactionBackdrop",true)
assert(saved.equippedTitle=="first" and saved.showcase[1]=="begin")
assert(K.Equip("background","bronze"))
S.Set("profileFactionBackdrop",false)
assert(K.Equip("background",nil) and Read().equipped.background=="bronze")
S.Set("profileFactionBackdrop",true)
assert(Read().equipped.background=="faction")
live.recordingDisabled=false
for i=1,25 do live.matches[i]={id="duel-"..i,kind="standard",outcome="won",time=1790000000+i} end
assert(Read().byKind.background.blood.earned)
assert(K.Equip("effect","frostfall") and Read().equipped.effect=="frostfall")
assert(K.Equip("result","frozen") and saved.duelResultStyle=="frozen" and K.EquippedResult().id=="frozen")
assert(K.Equip("background","blood") and Read().equipped.background=="blood")
assert(K.Equip("border","blood") and Read().equipped.border=="blood")
saved.equippedTitle="first";saved.showcase={"begin"}
_G.DuelsReimaginedCharacterPreferences={}
assert(Read().equipped.background=="faction" and Read().equipped.border=="bronze" and K.EquippedResult().id=="classic")
_G.DuelsReimaginedCharacterPreferences=saved
assert(Read().equipped.background=="blood")
sim=true
assert(not K.Equip("background","bronze") and not K.Equip("border",nil) and not K.Equip("effect","golden"))
local test=K.Model(A.Evaluate({scope="SIMULATED",matches=live.matches}))
assert(test.earned==8 and not test.editable and not test.byKind.background.blood.earned)
sim=false
live.matches={}
assert(Read().equipped.effect=="none" and Read().saved.effect=="frostfall")
assert(K.EquippedResult().id=="classic" and saved.duelResultStyle=="frozen")
assert(K.Equip("result",nil) and saved.duelResultStyle==nil and K.EquippedResult().id=="classic")
assert(Read().equipped.background=="faction" and Read().saved.background=="blood")
assert(K.Equip("background",nil) and saved.profileBackground==nil)
assert(saved.equippedTitle=="first" and saved.showcase[1]=="begin")
local private=K.Model({scope="LOCAL",rows={{id="tourwin",earned=true,testOnly=true,progress=1}}})
assert(not private.byKind.border.champion.earned)
local art=K.Art("border","grandmaster");art.color[1]=0
assert(K.Art("border","grandmaster").color[1]>.5)
assert(_G.DuelsReimaginedCharacterDB==oldChar and _G.DuelsReimaginedCompetitiveDB==oldCompetitive)
_G.DuelsReimaginedCharacterPreferences=oldPrefs;_G.DuelsReimaginedDB=oldAccount;CreateFrame=oldCreate
print("Duelist Collections: PASS (20 backgrounds on both clients, retired spec fallback, 16 prestige rewards, defaults, live eligibility, saved choices and simulation isolation)")
