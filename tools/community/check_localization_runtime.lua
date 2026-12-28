-- Offline localization contracts; fixture strings never ship in UI.
local ns={}
GetLocale=function()return "deDE" end
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",ns)
local T=ns.Localization
assert(T.GetLocale()=="deDE" and T.Text("Hall")=="Hall")
assert(T.Register("frFR",{Hall="Salle"}))
assert(T.Text("Hall")=="Hall","inactive catalog changed the main language")
assert(T.Register("deDE",{Hall="Halle",["Match History"]="Verlauf",
    ["Chapter %d/%d"]="Kapitel %d/%d",["Score %d"]="Punkte %s",
    ["Welcome, Duelist"]="Willkommen, Duellant"}))
assert(T.Text("Hall")=="Halle" and T.Text("Untranslated")=="Untranslated")
assert(T.Format("Chapter %d/%d",2,4)=="Kapitel 2/4")
assert(T.Format("Score %d",5)=="Score 5")
assert(not T.Register("deDE",{Hall="changed",Broken=false}) and T.Text("Hall")=="Halle")
assert(loadfile("addon/DuelsReimagined/UI/Search.lua"))("DuelsReimagined",ns)
local activated=0
ns.Search.Register("page:hall:overview","Hall","Match History","English detail",function()activated=activated+1 end)
assert(ns.Search.Query("Halle")[1].id=="page:hall:overview" and ns.Search.Query("Hall")[1].title=="Halle")
assert(ns.Search.Query("Verlauf")[1] and ns.Search.Query("English detail")[1])
assert(ns.Search.Open(ns.Search.Query("Halle")[1]) and activated==1)
local other={RuntimeSafety=ns.RuntimeSafety}
GetLocale=function()return "enGB" end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",other)
assert(other.Localization.GetLocale()=="enUS" and not other.Localization.Register("enUS",{Hall="changed"}))
GetLocale=function()error("unavailable")end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",other)
assert(other.Localization.GetLocale()=="enUS")
-- Account settings and two independently resolved presentation languages.
local preference={}
ns.Settings={Get=function(k)return preference[k]end,
    Set=function(k,v)preference[k]=v;return true end}
assert(T.GetClientLocale()=="deDE" and T.GetPreference("main")=="auto")
assert(T.Register("ltLT",{Hall="Salė",["Chapter %d/%d"]="Skyrius %d/%d"}))
assert(T.Register("zhTW",{Hall="大廳"}))
assert(T.CatalogStatus("ltLT")=="partial" and T.CatalogStatus("koKR")=="missing")
assert(T.CatalogStatus("enUS")=="source")
assert(not T.SetPreference("main","ltLT"),"write before initialization")
local label={SetText=function(self,value)self.text=value end}
local replacement={SetText=label.SetText}
assert(T.Bind(label,"Hall")==label and label.text=="Halle")
T.Bind(replacement,"Hall");T.Bind(replacement,"Chapter %d/%d")
preference.addonLanguage="ltLT"
assert(T.Initialize() and not T.Initialize())
assert(label.text=="Salė" and replacement.text=="Skyrius %d/%d","startup static labels must use saved language")
T.Bind(label,"Unknown label");assert(label.text=="Unknown label")
assert(T.Bind(nil,"Hall")==nil)
assert(T.GetLocale()=="ltLT" and T.GetHandbookLocale()=="ltLT")
assert(T.Text("Hall")=="Salė" and T.HandbookFormat("Chapter %d/%d",2,4)=="Skyrius 2/4")
ns.Search.RefreshLanguage()
assert(ns.Search.Query("Salė")[1].id=="page:hall:overview")
assert(ns.Search.Query("Hall")[1].title=="Salė")
assert(ns.Search.Query("SALĖ")[1].id=="page:hall:overview")
assert(ns.Search.Query("sale")[1].id=="page:hall:overview")
assert(T.Register("ltLT",{["Options"]="Parinktys",["Effects"]="Efektai",
    ["Duel readiness"]="Dvikovos pasirengimas",["Search Russian"]="Сражение",["Search Korean"]="결투",
    ["Search Chinese"]="决斗",["Search German"]="Straße",["Search Lithuanian"]="ĄČĘĖĮŠŲŪŽ"}))
ns.Search.Register("case:route","Duel readiness","Options / Effects","",function()end)
assert(ns.Search.Query("PARINKTYS EFEKTAI")[1].where=="Parinktys / Efektai")
assert(ns.Search.entries["case:route"].sourceWhere=="Options / Effects")
ns.Search.Register("case:ru","Search Russian","","",function()end)
ns.Search.Register("case:ko","Search Korean","","",function()end)
ns.Search.Register("case:zh","Search Chinese","","",function()end)
ns.Search.Register("case:de","Search German","","",function()end)
ns.Search.Register("case:lt","Search Lithuanian","","",function()end)
assert(ns.Search.Query("СРАЖЕНИЕ")[1].id=="case:ru")
assert(ns.Search.Query("결투")[1].id=="case:ko")
assert(ns.Search.Query("决斗")[1].id=="case:zh")
assert(ns.Search.Query("STRASSE")[1].id=="case:de")
assert(ns.Search.Query("aceeisuuz")[1].id=="case:lt")
assert(ns.Search.Query("ĄČĘĖĮŠŲŪŽ")[1].id=="case:lt")
assert(T.SetPreference("handbook","frFR") and T.HandbookText("Hall")=="Salle")
assert(T.Text("Hall")=="Salė" and not T.HasPendingLanguage())
assert(T.SetPreference("main","enUS") and T.HasPendingLanguage() and T.GetLocale()=="ltLT")
assert(T.SetPreference("handbook","auto") and T.GetHandbookLocale()=="ltLT")
assert(not T.SetPreference("invalid","enUS") and not T.SetPreference("main","xxXX"))
assert(T.SetPreference("main","auto") and T.HasPendingLanguage())
local entries=T.GetChoices();assert(#entries==13 and entries[13].key=="auto" and entries[13].cell==12)
local unique={}
for _,c in ipairs(entries) do assert(not unique[c.cell]);unique[c.cell]=true end
entries[1].name="mutated";assert(T.GetChoice("enGB").name=="English")
-- Reload-style fresh initialization uses the persisted choice, not a
-- globally mutated game locale. Handbook override does not need reload.
local fresh={RuntimeSafety=ns.RuntimeSafety,Settings=ns.Settings}
GetLocale=function()return "deDE" end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",fresh)
assert(fresh.Localization.Initialize() and fresh.Localization.GetLocale()=="deDE")
assert(fresh.Localization.GetHandbookLocale()=="deDE")
print("Localization L01: PASS (all flag choices, automatic detection, catalog isolation, independent handbook, reload boundary, fallback, format guard, stable search IDs and aliases)")

-- Real Settings loader with isolated account preferences, including reload
-- marker and invalid saved values. Do not write live account storage.
local actual={RuntimeSafety=ns.RuntimeSafety}
GetLocale=function()return "frFR" end
assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DuelsReimagined",actual)
local loader
CreateFrame=function()
    local f={scripts={}}
    function f:RegisterEvent()end
    function f:UnregisterEvent()end
    function f:SetScript(k,v)self.scripts[k]=v end
    loader=f;return f
end
-- Established character upgrading from legacy account preferences.
_G.DuelsReimaginedCharacterPreferences={legacy=true}
DuelsReimaginedDB={addonLanguage="ltLT",handbookLanguage="enGB",showInCompartment=false}
assert(loadfile("addon/DuelsReimagined/Core/Settings.lua"))("DuelsReimagined",actual)
loader.scripts.OnEvent(loader,"ADDON_LOADED","DuelsReimagined")
local A,S=actual.Localization,actual.Settings
assert(A.GetLocale()=="ltLT" and A.GetClientLocale()=="frFR")
assert(A.GetHandbookLocale()=="enUS" and DuelsReimaginedDB.handbookLanguage=="enUS")
assert(not S.NeedsReload() and S.Get("showInCompartment")==false)
assert(A.SetPreference("handbook","auto") and not S.NeedsReload() and DuelsReimaginedDB.handbookLanguage==nil)
assert(A.GetHandbookLocale()=="ltLT")
assert(A.SetPreference("main","ruRU") and S.NeedsReload() and DuelsReimaginedDB.addonLanguage=="ruRU")
assert(A.GetLocale()=="ltLT" and not A.SetPreference("main","invalid"))
assert(A.SetPreference("main","ltLT") and not S.NeedsReload())
assert(A.SetPreference("main","auto") and S.NeedsReload() and DuelsReimaginedDB.addonLanguage==nil)
print("L01 actual Settings: PASS (ADDON_LOADED, stored overrides, alias, reload marker, independent reader)")

-- Actual shared picker construction and modal lifecycle; only drawing and
-- client frame APIs are mocked. No alternate picker implementation.
local frames={}
local function Frame(kind,name,parent)
    local f={kind=kind,name=name,parent=parent,shown=true,level=1,events={},scripts={},hooks={},alpha=1}
    frames[#frames+1]=f
    if name then _G[name]=f end
    for _,k in ipairs({"SetSize","SetPoint","ClearAllPoints","SetAllPoints","EnableMouse",
        "SetClampedToScreen","RegisterForClicks","SetColorTexture","SetFrameStrata","SetVertexColor"}) do f[k]=function()end end
    function f:SetParent(p)self.parent=p end
    function f:GetFrameLevel()return self.level end
    function f:SetFrameLevel(v)self.level=v end
    function f:SetAlpha(v)self.alpha=v end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetTexture(v)self.texture=v end
    function f:SetTexCoord(...)self.uv={...}end
    function f:CreateTexture()return Frame("Texture",nil,self)end
    function f:HookScript(k,v)self.hooks[k]=self.hooks[k] or {};table.insert(self.hooks[k],v)end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:Fire(k,...)
        if self.scripts[k] then self.scripts[k](self,...)end
        for _,fn in ipairs(self.hooks[k] or {}) do fn(self,...)end
    end
    function f:IsShown()return self.shown end
    function f:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:Show()if not self.shown then self.shown=true;self:Fire("OnShow") end end
    function f:Hide()if self.shown then self.shown=false;self:Fire("OnHide")end end
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterAllEvents()self.events={}end
    return f
end
CreateFrame=Frame;UIParent=Frame("Frame");UISpecialFrames={}
local main,book=Frame("Frame",nil,UIParent),Frame("Frame",nil,UIParent)
local ui={Localization=A,RuntimeSafety=ns.RuntimeSafety,Chrome={Sharp=function()end},
    Style={color={gold={},goldDim={},window={}},Plate=function()end,Skin=function()end,
        FeedbackOverlay=function()
            return {alpha=0,SetAlpha=function(self,v)self.alpha=v end}
        end},
    Motion={Stop=function(r,v)r:SetAlpha(v)end},
    Tooltips={Bind=function(f,fn)f.tooltip=fn end,Hide=function()end}}
ui.Settings=S
-- Load the real shared art provider; only unrelated drawing remains mocked.
local drawing=ui.Style
assert(loadfile("addon/DuelsReimagined/UI/Style.lua"))("DuelsReimagined",ui)
for _,key in ipairs({"Plate","Skin","FeedbackOverlay"})do ui.Style[key]=drawing[key] end
assert(loadfile("addon/DuelsReimagined/UI/Widgets.lua"))("DuelsReimagined",ui)
ui.Widgets.PressFeedback=function()end
local blocked=false
InCombatLockdown=function()return blocked end
local changes=0
local first=assert(ui.Widgets.LanguageSelector(main,main,"main"))
local second=assert(ui.Widgets.LanguageSelector(book,book,"handbook",function()changes=changes+1 end))
assert(first.command and first.commandArrow and first.flag.texture:find("RecordsCommand.png",1,true)
    and first.commandArrow.texture:find("FoldDown.png",1,true),"main compact auto artwork and dropdown cue")
assert(first.flag.uv[1]==3/256 and first.flag.uv[3]==67/128)
first:Fire("OnClick")
local popup=_G[UISpecialFrames[#UISpecialFrames]]
assert(popup:IsShown() and #popup.tiles==13 and popup.tiles[13].button.selected.alpha==.90)
assert(popup.w==284 and popup.h==202)
assert(popup.tiles[1].button.bezel.w==56 and popup.tiles[13].button.flag.w==76)
assert(popup.tiles[1].button.bezel:IsShown() and not popup.tiles[13].button.bezel:IsShown())
assert(first.flag.w==15 and second.flag.w==48)
assert(popup.tiles[1].button.selected.alpha==0 and popup.tiles[13].button.selected.alpha==.90)
assert(popup.tiles[2].button.tooltip().title=="Lietuvių")
popup.tiles[2].button:Fire("OnClick")
assert(not popup:IsShown() and S.Get("addonLanguage")=="ltLT" and not S.NeedsReload())
assert(first.flag.uv[1]==70.5/256 and first.flag.uv[3]==16.5/256)
assert(first.flag.w==20 and first.commandArrow.texture:find("FoldDown.png",1,true)
    and first.flag.texture:find("LanguageFlags.tga",1,true))
second:Fire("OnClick")
assert(popup:IsShown() and popup.parent==book and #UISpecialFrames==1,"shared modal must be reused")
popup.tiles[4].button:Fire("OnClick")
assert(changes==1 and A.GetHandbookLocale()=="frFR" and A.GetLocale()=="ltLT")
second:Fire("OnClick")
popup.tiles[13].button:Fire("OnClick")
assert(changes==2 and A.GetHandbookLocale()=="ltLT" and S.Get("handbookLanguage")=="auto")
second:Fire("OnClick");popup:Hide()
assert(not popup:IsShown() and not next(popup.events),"Escape-style hide releases modal events")
first:Fire("OnClick");blocked=true;popup:Fire("OnEvent","PLAYER_REGEN_DISABLED")
assert(not popup:IsShown() and not next(popup.events))
first:Fire("OnClick");assert(not popup:IsShown(),"blocked picker reopened")
blocked=false;first:Fire("OnClick");main:Hide()
assert(not popup:IsShown(),"owner hide left modal active")
print("L01 shared picker: PASS (all flag cells, auto flag, scope switch, one popup, hover, selection, Escape-style hide, combat and owner cleanup)")

-- Test the actual opt-in settings caption and detached choice helpers.
-- Provider names are deliberately catalog keys: a caller must not pass
-- provider lists to LocalizedChoices. This fixture ships no real catalog.
assert(A.Register("ltLT",{
    ["Widget scale"]="Valdiklio mastelis",["Adjust size."]="Keisti dydį.",
    ["Effects"]="Efektai",["Audio / Effects"]="Garsas / efektai",
    ["My SharedMedia font"]="MUST NOT TRANSLATE PROVIDER"
}))
local function Label(s)
    return {text=s,SetText=function(self,v)self.text=v end}
end
local row={sourceCaption="Widget scale",sourceDetail="Adjust size.",
    name=Label("Widget scale"),description=Label("Adjust size.")}
assert(ui.Widgets.LocalizeRow(row)==row and row.localizedCaptions)
assert(row.name.text=="Valdiklio mastelis" and row.description.text=="Keisti dydį.")
assert(row.sourceCaption=="Widget scale" and row.sourceDetail=="Adjust size.")
local raw={{key="SFX",label="Effects",displayLabel="Audio / Effects",group="sound",heading=false}}
local rendered=ui.Widgets.LocalizedChoices(raw)
assert(rendered~=raw and rendered[1]~=raw[1] and rendered[1].key=="SFX")
assert(rendered[1].label=="Efektai" and rendered[1].displayLabel=="Garsas / efektai")
assert(rendered[1].group=="sound" and rendered[1].heading==false)
assert(raw[1].label=="Effects" and raw[1].displayLabel=="Audio / Effects")
local untouched={label=Label("My SharedMedia font")}
assert(ui.Widgets.LocalizeRow(untouched)==untouched and untouched.label.text=="My SharedMedia font")
print("L02e row localization: PASS (opt-in captions, stable choice keys, detached labels)")

-- Actual Community alternate-art block. Test layout ownership, translation
-- and visibility, not texture pixels or real in-game font fitting.
do
    assert(A.Register("ltLT",{
        ["THE DUELIST’S CIRCLE"]="Dvikovininkų ratas",
        ["REPORT A BUG"]="Pranešti apie klaidą",
        ["COMMUNITY CREDITS"]="Bendruomenės nuopelnai"
    }))
    local allocated={}
    local function Mock(kind,parent)
        local f={kind=kind,parent=parent,shown=true,width=460}
        allocated[#allocated+1]=f
        local methods={
            SetShown=function(self,v)self.shown=v end,
            GetWidth=function(self)return self.width end,
            SetWidth=function(self,v)self.width=v end,
            GetFrameLevel=function()return 1 end,
            CreateTexture=function(self)return Mock("Texture",self)end,
            SetText=function(self,v)self.text=v end,
            HookScript=function(self,k,fn)self[k]=fn end,
        }
        return setmetatable(f,{__index=function(_,k)
            if methods[k] then return methods[k] end
            if type(k)=="string" and k:match("^Set") or k=="EnableMouse" or k=="ClearAllPoints" then return function()end end
        end})
    end
    local hero,back,title=Mock("Frame"),Mock("Texture"),Mock("Texture")
    local bug,idea,credits,help=Mock("Button"),Mock("Button"),Mock("Frame"),Mock("Frame")
    for _,owner in ipairs({bug,idea,credits,help})do owner.englishArt=Mock("Texture",owner)end
    bug.localeHeading,bug.localeOffset="REPORT A BUG",0
    idea.localeHeading,idea.localeOffset="SUGGEST AN IDEA",512
    local env=setmetatable({ns={Localization=A},Tr=A.Text,Community={},hero=hero,
        heroBackdrop=back,heroTitle=title,bugAction=bug,ideaAction=idea,
        creditsPanel=credits,helpPanel=help,heroImage="hero",titleImage="title",
        buttonImages="buttons",mediaRoot="",DESIGN_WIDTH=940,
        C={pale={},text={},gold={}},Chrome={Sharp=function()end},
        Style={Text=function(parent,caption)local f=Mock("FontString",parent);f.text=caption;return f end,
            ConstrainText=function()end},
        CreateFrame=function(kind,_,parent)
            assert(kind~="Button","alternate art must not create another action")
            return Mock(kind,parent)
        end},{__index=_G})
    local file=assert(io.open("addon/DuelsReimagined/UI/Community.lua","r"))
    local source=file:read("*a");file:close()
    local first=assert(source:find("-- Non-English artwork must never show",1,true))
    local last=assert(source:find("-- No Community Tools row:",first,true))
    local code=source:sub(first,last-1)
    if setfenv and loadstring then local chunk=assert(loadstring(code,"community artwork"));setfenv(chunk,env);chunk()
    else assert(load(code,"community artwork","t",env))()end
    local function HasText(value)
        for _,f in ipairs(allocated)do if f.text==value then return true end end
        return false
    end
    env.Community.LocalizeArtwork(false)
    assert(not back.shown and not title.shown and hero.localizedArt.shown)
    assert(not bug.localizedArt and not credits.localizedArt,"detail page must remain lazy")
    env.Community.LocalizeArtwork(true)
    assert(HasText("Dvikovininkų ratas") and HasText("Pranešti apie klaidą") and HasText("Bendruomenės nuopelnai"))
    for _,owner in ipairs({bug,idea,credits,help})do assert(not owner.englishArt.shown and owner.localizedArt.shown)end
    local count=#allocated;env.Community.LocalizeArtwork(true);assert(#allocated==count,"localized art must be reused")
    env.ns.Localization=other.Localization
    env.Community.LocalizeArtwork(true)
    assert(back.shown and title.shown and not hero.localizedArt.shown)
    for _,owner in ipairs({bug,idea,credits,help})do assert(owner.englishArt.shown and not owner.localizedArt.shown)end
    print("Community localization mock: PASS (lazy alternative, authored labels, original art hidden, shared native controls, English restoration)")
end

-- Actual narrative renderer: preserve record identity and evidence; translate
-- authored copy and interpolate the observed values at the presentation edge.
do
    assert(A.Register("ltLT",{
        ["First Blood"]="Pirmasis kraujas",
        ["This is your earliest victory in retained duel history."]="Tai ankstyviausia tavo išsaugota dvikovos pergalė.",
        ["You've won %d of %d eligible retained duels in this view."]="Laimėjai %d iš %d šiame rodinyje pateiktų dvikovų."
    }))
    local n={Localization=A}
    assert(loadfile("addon/DuelsReimagined/UI/Narrative.lua"))("DuelsReimagined",n)
    local row={id="real-fixture",kind="standard",category="Unranked",outcome="won",peer="player-b"}
    local data={scope="LOCAL",me="player-a",matches={row}}
    local story=assert(n.Narrative.Duel(row,data))
    assert(story.title=="Pirmasis kraujas" and story.body=="Tai ankstyviausia tavo išsaugota dvikovos pergalė.")
    assert(row.id=="real-fixture" and row.outcome=="won" and row.category=="Unranked")
    assert(n.Narrative.Progress({scope="LOCAL",count=4,wins=2,period="all"}).body=="Laimėjai 2 iš 4 šiame rodinyje pateiktų dvikovų.")
    assert(n.Narrative.Duel(row,{scope="SIMULATED",matches={row}})==nil)
    print("Narrative localization mock: PASS (localized evidence copy, unchanged source record, simulated evidence excluded)")
end

-- Actual shared competitor presentation; never translate role/class tokens
-- or require live roster reads to render an authored label.
do
    assert(A.Register("ltLT",{["Warrior"]="Karys",["Tank"]="Tankas",["Not reported"]="Nepateikta"}))
    local color={goldDim={1,1,1}}
    local n={Localization=A,Style={color=color}}
    assert(loadfile("addon/DuelsReimagined/UI/CompetitorCards.lua"))("DR",n)
    local cards=n.CompetitorCards
    assert(cards.KnownClass("WARRIOR") and not cards.KnownClass("Karys"))
    assert(cards.ClassLabel("WARRIOR")=="Karys")
    assert(cards.RoleLabel("TANK")=="Tankas" and cards.RoleLabel("NONE")=="Nepateikta")
    local members={{classFile="WARRIOR",assignedRole="TANK",name="Warrior"}}
    assert(cards.Composition(members):find("Karys 1",1,true))
    assert(members[1].classFile=="WARRIOR" and members[1].assignedRole=="TANK" and members[1].name=="Warrior")
    print("Roster localization mock: PASS (localized labels, stable tokens and player name)")
end

-- Calendar/date strings use only the explicit display patterns; the
-- timestamp and time basis are independent of the selected language.
do
    assert(T.Register("ltLT",{["%d %b %y %H:%M"]="%Y-%m-%d %H:%M",["Jan"]="Sau"}))
    local stamp=1767225600
    assert(T.Date("!%d %b %y %H:%M",stamp,os.date)=="2026-01-01 00:00")
    assert(T.Date("!%b %d",stamp,os.date)=="Sau 01")
    assert(T.Register("ltLT",{["%b %d"]="%Q"}))
    assert(T.Date("!%b %d",stamp,os.date)==os.date("!%b %d",stamp))
    assert(T.Date("!%b %d","bad",os.date)==nil)
    assert(other.Localization.Date("!%b %d",stamp,os.date)==os.date("!%b %d",stamp))
    print("Date localization: PASS (UTC, month labels, date order, invalid template fallback)")
end

-- Participant and overview captions: names and user-authored rules remain
-- byte-identical, even if they happen to match an English catalog key.
do
    assert(A.Register("ltLT",{["Round %d"]="%d etapas",["%s exit"]="%s: iškritai",["%d won / %d lost"]="%d laimėta / %d pralaimėta",
        ["Best of %d"]="Iki %d",["Any"]="Bet koks",["No additional rules"]="Papildomų taisyklių nėra",
        ["Champion"]="Čempionas",["Registered"]="Užsiregistruota",["%d min"]="%d min.",
        ["%d / %d Players"]="%d / %d žaidėjų"}))
    local n={Localization=A,Style={color={}},TournamentBrowse={Chrome={}},TournamentState={GetSchedulePreview=function()return {starts="12:00",closes="11:00"}end}}
    assert(loadfile("addon/DuelsReimagined/UI/TournamentPlayer.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/UI/TournamentOverview.lua"))("DR",n)
    local p,o=n.TournamentPlayer,n.TournamentOverview
    assert(p.Caption("Round 2")=="2 etapas" and p.Caption("Round 2 exit")=="2 etapas: iškritai")
    assert(p.Caption("2 won / 1 lost")=="2 laimėta / 1 pralaimėta")
    local event={event={count=2,draft={name="Registered",location="Champion",rules="No additional rules",capacity=8,bestOf=3,minLevel=0,maxLevel=0}}}
    local details=p.Details(event)
    assert(details[1]=="Champion" and details[2]=="2 / 8 žaidėjų" and details[5]=="No additional rules")
    event.event.draft.rules="";assert(p.Details(event)[5]=="Papildomų taisyklių nėra")
    assert(o.CellDisplay({label="Champion",value="Champion"})=="Champion")
    assert(o.CellDisplay({label="Opponent",value="Registered"})=="Registered")
    assert(o.CellDisplay({label="Registration",value="Registered"})=="Užsiregistruota")
    assert(o.CellDisplay({label="Round",value="Round 2"})=="2 etapas")
    assert(o.CellDisplay({label="Starts In",value="5 min"})=="5 min.")
    assert(o.CellDisplay({label="Format",value="Best of 3"})=="Iki 3")
    print("Tournament localization: PASS (caption templates, original names and custom rules)")
end

-- Actual result-art painter, mock only: original atlas geometry stays
-- unchanged in English, and a translated caption owns only the plaque face.
do
    assert(A.Register("ltLT",{["CHAMPION"]="ČEMPIONAS",["ELIMINATED"]="ELIMINUOTAS"}))
    local allocated={}
    local function Region(kind)
        local t={kind=kind,shown=true}
        allocated[#allocated+1]=t
        local methods={
            SetShown=function(self,v)self.shown=v end,
            Hide=function(self)self.shown=false end,Show=function(self)self.shown=true end,
            SetSize=function(self,w,h)self.w=w;self.h=h end,
            SetPoint=function(self,_,parent,_,x,y)self.x=x;self.y=y end,
            SetTexCoord=function(self,...)self.uv={...}end,
            SetTexture=function(self,v)self.texture=v end,
            SetText=function(self,v)self.text=v end,
        }
        return setmetatable(t,{__index=function(_,k)
            if methods[k] then return methods[k] end
            if type(k)=="string" and (k:match("^Set") or k=="ClearAllPoints")then return function()end end
        end})
    end
    local parent={CreateTexture=function()return Region("Texture")end}
    local n={Localization=other.Localization,Style={color={pale={1,1,1}},Text=function()return Region("Label")end,ConstrainText=function()end},Chrome={Sharp=function()end}}
    assert(loadfile("addon/DuelsReimagined/UI/TournamentOverview.lua"))("DR",n)
    local result=n.TournamentOverview.NewResultArt(parent)
    result:Paint("champion",18,216,512,115)
    assert(#allocated==1 and result.art.shown and result.art.w==512 and result.art.h==115 and result.art.x==18 and result.art.y==-216)
    n.Localization=A
    result:Paint("champion",18,216,512,115)
    assert(#allocated==3 and result.cover.shown and result.label.shown and result.label.text=="ČEMPIONAS")
    assert(result.cover.w==181 and result.cover.h==31 and result.cover.x==183)
    result:Paint("eliminated",18,90,512,112)
    assert(#allocated==3 and result.label.text=="ELIMINUOTAS" and result.cover.w==221 and result.cover.h==30)
    result:Paint(nil,18,90,512,112)
    assert(not result.art.shown and not result.cover.shown and not result.label.shown)
    n.Localization=other.Localization
    result:Paint("eliminated",18,90,512,112)
    assert(result.art.shown and not result.cover.shown and not result.label.shown and #allocated==3)
    print("Tournament result artwork mock: PASS (translated plaque, original English geometry, reused regions, hidden empty state)")
end

-- Actual header caption and fit functions, without constructing the full
-- window. Assert English restoration and no new allocation on resize.
do
    assert(A.Register("ltLT",{["YOUR DUELING HUB"]="Tavo dvikovų centras"}))
    local allocated=0
    local function Region()
        local r={shown=true}
        function r:SetShown(v)self.shown=v end
        function r:IsShown()return self.shown end
        function r:ClearAllPoints()end
        function r:SetPoint(_,_,_,x,y)self.x=x;self.y=y end
        function r:SetSize(w,h)self.w=w;self.h=h end
        function r:SetTexCoord(...)self.uv={...}end
        function r:SetText(s)self.text=s end
        function r:SetJustifyH()end
        function r:SetWordWrap()end
        return r
    end
    local area,brand,headerFace=Region(),Region(),Region()
    local areaWidth=390
    function area:GetWidth()return areaWidth end
    function area:SetScript()end
    function headerFace:SetWidth(w)self.w=w end
    local env=setmetatable({Window={},BRAND_SPLIT=80,brandArea=area,exactBrand=brand,headerBrandFace=headerFace,
        brandScale=0,L=other.Localization.Text,C={gold={1,1,1}},
        Style={Text=function()allocated=allocated+1;return Region()end,ConstrainText=function()end},
        DrawBrand=function()end},{__index=_G})
    local file=assert(io.open("addon/DuelsReimagined/UI/Window.lua","r"))
    local src=file:read("*a");file:close()
    local first=assert(src:find("function Window.PaintBrandCaption()",1,true))
    local last=assert(src:find("function Window.PlaceBrandBefore",first,true))
    local chunk=src:sub(first,last-1)
    if setfenv and loadstring then local fn=assert(loadstring(chunk));setfenv(fn,env);fn()
    else assert(load(chunk,"brand","t",env))()end
    env.Window.RefreshBrandLanguage()
    local scale=330/384
    assert(allocated==0 and brand.uv[4]==93/128 and brand.h==68*scale and brand.y==0)
    env.L=A.Text;env.Window.RefreshBrandLanguage()
    assert(allocated==1 and brand.uv[4]==65/128 and brand.h==40*scale and brand.y==14*scale)
    assert(area.localizedTagline.text=="Tavo dvikovų centras" and area.localizedTagline:IsShown())
    env.Window.RefreshBrandLanguage();assert(allocated==1 and headerFace.w==399)
    areaWidth=240;env.Window.RefreshBrandLanguage()
    assert(headerFace.w==249 and allocated==1 and brand.w==(384-80)*235/384,
        "shared branding must shrink within the free header space")
    areaWidth=390
    env.L=other.Localization.Text;env.Window.RefreshBrandLanguage()
    assert(not area.localizedTagline:IsShown() and brand.uv[4]==93/128 and brand.h==68*scale and brand.y==0)
    print("Header slogan localization: PASS (native translated caption, exact original English crop, bounded reuse)")
end

-- Actual shared rank painter: full-size translation covers only the authored
-- nameplate; compact and fallback art remain identical. Detached drawing mock.
do
    assert(A.Register("ltLT",{Unranked="Be rango",Aspirant="Aspirantas",Contender="Varžovas",Veteran="Veteranas",Duelist="Dvikovininkas",Master="Meistras",Grandmaster="Didysis meistras"}))
    local allocated=0
    local function Region()
        local r={shown=true}
        function r:Hide()self.shown=false end
        function r:Show()self.shown=true end
        function r:SetTexture(v)self.texture=v end
        function r:SetTexCoord(...)self.uv={...}end
        function r:SetSize(w,h)self.w=w;self.h=h end
        function r:ClearAllPoints()end
        function r:SetPoint(_,_,_,x,y)self.x=x;self.y=y end
        function r:SetAllPoints(v)self.anchor=v end
        function r:SetText(v)self.text=v end
        function r:SetJustifyH()end
        function r:SetWordWrap()end
        return r
    end
    local n={Localization=other.Localization}
    local file=assert(io.open("addon/DuelsReimagined/UI/Style.lua","r"))
    local src=file:read("*a");file:close()
    local last=assert(src:find("local function Hex(code)",1,true))
    local chunk=src:sub(1,last-1)
    if loadstring then assert(loadstring(chunk))("DR",n)
    else assert(load(chunk,"rank","t",_G))("DR",n)end
    local S=n.Style
    S.color={pale={1,1,1}}
    S.Text=function()allocated=allocated+1;return Region()end
    S.ResizeText=function(label,size)label.fontSize=size end
    S.ConstrainText=function(label,w,h)label.fitW=w;label.fitH=h end
    local host={CreateTexture=function()allocated=allocated+1;return Region()end}
    local art=Region()
    S.PaintRankArt(art,6,false,150);S.PaintRankNameplate(host,art,6,false,150)
    assert(allocated==0 and art.uv[1]==0 and art.uv[2]==1 and art.uv[3]==0 and art.uv[4]==1)
    n.Localization=A
    S.PaintRankNameplate(host,art,6,true,36);assert(allocated==0)
    local names={"Be rango","Aspirantas","Varžovas","Veteranas","Dvikovininkas","Meistras","Didysis meistras"}
    for slot=0,6 do
        S.PaintRankArt(art,slot,false,150);S.PaintRankNameplate(host,art,slot,false,150)
        local p=host.localizedRankNameplate
        assert(allocated==2 and p.cover.shown and p.label.shown and p.label.text==names[slot+1])
        assert(p.cover.texture==art.texture and p.cover.x>=0 and p.cover.x+p.cover.w<=150)
        assert(p.cover.y<0 and -p.cover.y+p.cover.h<=150 and p.label.anchor==p.cover)
        assert(p.cover.uv[3]>0 and p.cover.uv[4]<1 and p.cover.uv[3]<p.cover.uv[4])
    end
    local p=host.localizedRankNameplate
    local w=p.cover.w
    S.PaintRankNameplate(host,art,6,false,300);assert(p.cover.w==w*2 and allocated==2)
    S.PaintRankNameplate(host,art,6,true,36);assert(not p.cover.shown and not p.label.shown)
    n.Localization=other.Localization
    S.PaintRankNameplate(host,art,6,false,150);assert(not p.cover.shown and not p.label.shown)
    print("Rank nameplate localization: PASS (all seven ranks, lazy overlay reuse, resize, compact and English restoration)")
end

-- Production Lithuanian catalog: exercise every Handbook spread and the
-- independent reader, with exact English source keys and isolated state.
do
    local n={}
    local preference={addonLanguage="ltLT",handbookLanguage="ltLT"}
    n.Settings={Get=function(k)return preference[k]end}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
    local T=n.Localization
    assert(T.GetLocale()=="enUS" and T.Text("Hall")=="Hall")
    assert(T.Initialize() and T.GetLocale()=="ltLT" and T.CatalogStatus("ltLT")=="partial")
    assert(T.Text("Hall")=="Dvikovų salė" and T.Text("Match History")=="Dvikovų istorija")
    assert(T.Format("Showing %d-%d of %d • scroll for more",1,10,20)=="Rodoma 1–10 iš 20 • slink toliau")
    local count=0
    local function translated(source)
        assert(type(source)=="string" and T.HandbookText(source)~=source,"Missing Lithuanian Handbook key: "..tostring(source))
        count=count+1
    end
    for _,chapter in ipairs(n.HandbookChapters(true)) do
        translated(chapter.short)
        for _,spread in ipairs(chapter.spreads) do
            for _,key in ipairs({"title","right","intro","note","tip"}) do translated(spread[key]) end
            for _,step in ipairs(spread.steps) do translated(step[1]);translated(step[2]) end
        end
    end
    assert(count==276 and #n.HandbookChapters(false)==11)
    assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)=="Skyrius 1/12  |  1/2")
    preference.handbookLanguage="enUS"
    assert(T.HandbookText("Welcome")=="Welcome" and T.Text("Hall")=="Dvikovų salė")
    preference.handbookLanguage="ltLT"
    assert(T.HandbookText("Welcome")=="Sveiki")
    print("Lithuanian production catalog: PASS (all 24 Handbook spreads, shared navigation, format and independent language fallback)")
end

-- Production reward translation checks against canonical catalogs.
do
    local n={Settings={Get=function(k)return k=="addonLanguage" and "ltLT" or nil end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Core/Achievements.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Core/DuelistTitles.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Core/Challenges.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    for _,id in ipairs({"begin","first","tested","rising","seasoned","born","thousand","double","spree","unstoppable","untouchable","perfection","placement","aspirant","contender","veteran","duelist","master","grandmaster","rated","meet","challenger","fearless","conqueror","giant","dedicated","warveteran","addict","eternal","legend","tourbegin","tourfinal","tourwin","tourreign","toursweep","tourarena","tourhost","tourveteran","tourlegend","rematch","familiar","eternalrival","regular","wayoflife","nemesis","revenge","rankedrivals","tourcontender","tourbacktoback","tourstalwart","tourceremonies","tourgrandhost","tourbigstage","tourpath","collector","challenge-d21","challenge-w9","challenge-d100","challenge-w36","challenge-d400","challenge-w78"}) do
        local d=n.Achievements.Describe(id);assert(d and T.Text(d.title)~=d.title and T.Text(d.description)~=d.description,"Missing achievement: "..id)
    end
    for _,id in ipairs({"begin","first","tested","rising","seasoned","born","thousand","double","spree","unstoppable","untouchable","perfection","aspirant","contender","veteran","duelist","master","grandmaster","rated","meet","challenger","fearless","conqueror","giant","nemesis","revenge","dedicated","warveteran","addict","eternal","wayoflife","legend","tourbegin","tourfinal","tourwin","tourreign","toursweep","tourarena","tourhost","tourlegend","challenge-d21","challenge-w36"}) do
        local source=n.DuelistTitles.Reward(id);assert(source and T.Text(source)~=source,"Missing title: "..id)
    end
    for _,key in ipairs({"duels","wins","unique","defeated","classes","winclasses","best","rematch","long60","long120"}) do
        local source=n.Challenges.DescriptionTemplate(key);assert(source and T.Text(source)~=source and T.Format(source,3)~=string.format(source,3),"Missing challenge: "..key)
    end
    print("Lithuanian rewards: PASS (61 achievements, 42 titles, 10 challenge templates)")
end

-- Lithuanian ability prose is complete for the curated client-specific entries.
do
    local n={Settings={Get=function(k)return k=="addonLanguage" and "ltLT" or nil end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Core/AbilityKnowledge.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    for _,source in ipairs({"Applies periodic Shadow damage.","Review your damage-over-time setup. Cast events alone do not measure uptime.","Direct Shadow damage spell.","Review completed and interrupted casts. Damage dealt is not measured here.","Creates a damage-absorbing shield.","Consider whether shielding preceded incoming pressure; the recording cannot measure absorption.","A direct healing spell.","Review the timing of healing casts. Healing amount and target are not observed here.","A self-preservation ability that restores health.","Review when you used this recovery tool. Your health at that moment is not recorded.","Reduces damage taken during a defensive window.","Consider the enemy pressure you were responding to. Effectiveness is not observed.","Fear-based crowd control around the caster.","Review when you attempted to create space or control an opponent. Fear application is not observed.","Restricts an opponent's spellcasting.","Consider which spellcasting opportunity you intended to deny. A successful interrupt is not established.","An offensive transformation associated with increased spell pressure.","Review the spells observed around this setup. The actual buff window is not recorded.","A barrage of Shadow damage.","Review its timing alongside your other offensive events. The source of each cast is not established.","An area Shadow-damage attack.","Review its place among other offensive events. Hits and resource changes are not observed.","A Shadow damage spell that spends Insanity in the researched version.","Review the sequence of offensive casts; resource availability is not recorded.","A channeled Shadow-damage spell in the referenced spell record.","Review observed channel events. An unpaired stop does not establish a completed channel or its cause.","Summons a creature that pressures the target and can impair healing.","Review the summon timing. Creature attacks and healing reduction are not measured.","Movement utility for floating and slow falling.","Keep utility events distinct from direct offensive casts.","A PvP crowd-control escape ability.","Review the control effect you intended to escape; that effect is not observed by this recorder.","A damage-absorbing barrier effect.","The event does not establish a manual activation, shield amount or absorbed damage.","A spell record with a server-side scripted effect; its duel role is not established.","Retain the observation without interpreting it as an intentional action.","A gap-closing movement ability associated with Rage generation.","Review your engagement timing. Position and resource changes are not recorded.","An offensive attack associated with Fury Warrior talents.","Review offensive sequences without treating separate effects as confirmed inputs.","An area attack associated with restricting enemy movement.","Review the setup timing; enemy movement and tether application are not recorded.","An area damage ability.","Review its timing among other offensive observations. Damage and hits are not measured.","A Charge-related event marked as a candidate secondary effect.","Do not count this as an additional verified player input.","An Odyn's Fury-related event marked as a candidate secondary effect.","Keep this observation separate from confirmed casts and do not infer a button press.","Review the application sequence. Actual damage and uptime are not observed.","Absorbs damage and protects casting from damage-related disruption while the shield holds.","Review the shield's timing; remaining absorption is not measured.","Restores health over time.","Review when you began recovery; actual healing and target are not recorded.","A direct Shadow damage spell.","Review completed casts and interruptions, not inferred damage or enemy actions.","An Arcane damage ability listed as channeled in Forever spell data.","Review observed channel start and end events; actual duration and effects depend on the recording.","A repeatable wand attack.","Repeated attack events are not evidence of repeated button presses.","Fear-based control around the caster.","Review the attempted control; application and duration are not recorded.","Periodic Shadow pressure with a recovery component.","Review when the spell was used; damage and healing are not measured.","Direct Shadow damage with possible backlash.","Consider your health before using it. Damage, kill and backlash are not observed here."}) do
        assert(T.Text(source)~=source,"Missing ability prose: "..source)
    end
    assert(n.AbilityKnowledge.Get("forever",8092).purpose=="A direct Shadow damage spell.")
    assert(n.AbilityKnowledge.Get("retail",47585).key=="dispersion")
    print("Lithuanian ability guidance: PASS (curated authored purpose and focus keys)")
end

-- Production Lithuanian date labels, preserving the original UTC/local choice.
do
    local pref="ltLT"
    local n={Settings={Get=function(k)return k=="addonLanguage" and pref or nil end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    local stamp=1767225600 -- 2026-01-01 00:00 UTC
    assert(T.Date("!%d %b %Y %H:%M",stamp,os.date)=="2026-01-01 00:00")
    assert(T.Date("!%d %b %y %H:%M",stamp,os.date)=="26-01-01 00:00")
    assert(T.Date("!%b %d",stamp,os.date)=="01 saus.")
    assert(T.Date("!%b %d, %Y",stamp,os.date)=="2026-01-01")
    assert(T.Date("%b %d, %Y",stamp,os.date)==os.date("%Y-%m-%d",stamp))
    for i,month in ipairs({"Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"}) do
        assert(T.Text(month)~=month)
    end
    assert(T.Text("Nov 19, 2026")=="2026-11-19")
    print("Lithuanian production dates: PASS (month labels, UTC and local date rendering)")
end

-- Regression for the exact captions reported by the Lithuanian in-game test.
do
    local n={Settings={Get=function(k)return k=="addonLanguage" and "ltLT" or nil end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    for _,key in ipairs({"Ready to challenge","Duels","Wins","Losses","Individual Duels","Encounters","Sessions","Showdowns","Total duels","Win rate","Search opponent or realm...","All duels","All outcomes","Type","Outcome","Elapsed","Rating change","Date (UTC)","Local history unavailable","Local data unavailable"}) do assert(T.Text(key)~=key,"Untranslated live caption: "..key) end
    assert(T.Format("Reset %s","test")=="Atkurti: test")
end

-- Second live Lithuanian screenshot regression. Check every authored caption
-- observed in the header and tournament overview, including exact newlines.
do
    local n={Settings={Get=function(k)return k=="addonLanguage" and "ltLT" or nil end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
    local T=n.Localization
    assert(T.Text("Back")=="Back","before initialization the English fallback is expected")
    assert(T.Initialize())
    assert(T.Text("Back")=="Atgal")
    assert(T.Text("Return to the previous page. History clears when you close Duels.")~="Return to the previous page. History clears when you close Duels.")
    for _,key in ipairs({"Register","Discover available\ntournaments.","Sign up for a\ntournament.","Confirm your\nparticipation.","Fight through the\nbracket and climb!","Create and run a custom tournament\nfor your community or friends.","View past tournament champions\nand their achievements.","No active registration","Your Tournament Status","No upcoming match.","Hold to see what is behind the window.","Collapse to the header without closing.","Collapse to the header without closing. Click again to unfold.","Restore the window as you left it.","Close the Duels Reimagined window","Collapse the window to its header; unfold it again","Hold the eye button; automatic Peek while moving in Interface options","Not finalized","Starts In","Check-in Opens","Final Placement","Tournament Organizer","Watching Tournament","Manage participants and follow the tournament.","Follow the bracket and featured matches.","Tournament in progress","Registration open","Open your tournament to manage the event.","Follow the remaining matches.","Checked In","Awaiting organizer start","Start time unavailable","Next Opponent","Not assigned yet","Tournament Complete","Tournament Result","The tournament has ended. Congratulations on your victory!","Thank you for your participation!","Your Tournament Result","Your Tournament Summary","You are up next","Your match is ready - check with the organizer","Remain nearby and prepare for your call.","Confirm your readiness with the organizer.","View Match Details","Match Status","Up next","Match on hold","Waiting for your turn","Waiting for your match","Follow the bracket while you wait.","The bracket will be available when the tournament starts.","Unavailable while your current tournament is active.","End Local Test"}) do assert(T.Text(key)~=key,"Untranslated live overview/header: "..key) end
end

-- L04 initial production catalogs: automatic locale, saved override, independent book,
-- consistent shared source keys, and real screenshot fixes. English remains source fallback.
do
    local supported={"deDE","frFR","ruRU","esES","esMX","itIT","ptBR","koKR","zhCN","zhTW"}
    local expected={["deDE"]="Duellverlauf",["frFR"]="Historique des duels",["ruRU"]="История дуэлей",["esES"]="Historial de duelos",["esMX"]="Historial de duelos",["itIT"]="Cronologia dei duelli",["ptBR"]="Histórico de duelos",["koKR"]="결투 기록",["zhCN"]="决斗记录",["zhTW"]="決鬥紀錄"}
    for _,language in ipairs(supported) do
        local pref={}
        local n={Settings={Get=function(k)return pref[k]end}}
        GetLocale=function()return language end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        for _,code in ipairs(supported)do assert(loadfile("addon/DuelsReimagined/Locales/"..code..".lua"))("DR",n) end
        assert(loadfile("addon/DuelsReimagined/Locales/ltLT.lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        assert(T.GetLocale()==language and T.CatalogStatus(language)=="partial")
        assert(T.Text("Match History")==expected[language])
        assert(T.Text("Unregistered source fallback example")=="Unregistered source fallback example")
        assert(T.Text("Ready to challenge")~="Ready to challenge")
        assert(T.Text("Hold to see what is behind the window.")~="Hold to see what is behind the window.")
        assert(T.Text("Discover available\ntournaments.")~="Discover available\ntournaments.")
        assert(T.Format("Season %d",7):find("7",1,true))
        pref.handbookLanguage="ltLT";assert(T.HandbookText("Match History")=="Dvikovų istorija")
        assert(T.Text("Match History")==expected[language])
    end
    print("L04 production locale foundations: PASS (10 client catalogs, automatic selection and independent handbook)")
end

-- Complete authored German Handbook coverage against the live source table.
do
    local pref={addonLanguage="enUS",handbookLanguage="deDE"}
    local n={Settings={Get=function(k)return pref[k]end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/deDE.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    local allowedSame={}
    local count=0
    local function covered(source)
        assert(type(source)=="string" and (T.HandbookText(source)~=source or allowedSame[source]),"Missing German Handbook key: "..tostring(source))
        count=count+1
    end
    for _,chapter in ipairs(n.HandbookChapters(true))do
        covered(chapter.short)
        for _,spread in ipairs(chapter.spreads)do
            for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
            for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
        end
    end
    assert(count==276 and #n.HandbookChapters(false)==11)
    assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")=="Duellverlauf")
    assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)=="Kapitel 1/12  |  1/2")
    print("German Handbook: PASS (24 spreads and independent reader)")
end

-- Complete authored French Handbook coverage against the live source table.
do
    local pref={addonLanguage="enUS",handbookLanguage="frFR"}
    local n={Settings={Get=function(k)return pref[k]end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/frFR.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    local allowedSame={}
    local count=0
    local function covered(source)
        assert(type(source)=="string" and (T.HandbookText(source)~=source or allowedSame[source]),"Missing French Handbook key: "..tostring(source))
        count=count+1
    end
    for _,chapter in ipairs(n.HandbookChapters(true))do
        covered(chapter.short)
        for _,spread in ipairs(chapter.spreads)do
            for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
            for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
        end
    end
    assert(count==276 and #n.HandbookChapters(false)==11)
    assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")=="Historique des duels")
    assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)=="Chapitre 1/12  |  1/2")
    print("French Handbook: PASS (24 spreads and independent reader)")
end

-- Complete authored Russian Handbook coverage against the live source table.
do
    local pref={addonLanguage="enUS",handbookLanguage="ruRU"}
    local n={Settings={Get=function(k)return pref[k]end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/ruRU.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    local allowedSame={}
    local count=0
    local function covered(source)
        assert(type(source)=="string" and (T.HandbookText(source)~=source or allowedSame[source]),"Missing Russian Handbook key: "..tostring(source))
        count=count+1
    end
    for _,chapter in ipairs(n.HandbookChapters(true))do
        covered(chapter.short)
        for _,spread in ipairs(chapter.spreads)do
            for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
            for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
        end
    end
    assert(count==276 and #n.HandbookChapters(false)==11)
    assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")=="История дуэлей")
    assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)=="Глава 1/12  |  1/2")
    print("Russian Handbook: PASS (24 spreads and independent reader)")
end

-- Spanish Handbook editions share source keys, not runtime language state.
do
    for _,language in ipairs({"esES","esMX"}) do
        local pref={addonLanguage="enUS",handbookLanguage=language}
        local n={Settings={Get=function(k)return pref[k]end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        local count=0
        local function covered(source)
            assert(type(source)=="string" and T.HandbookText(source)~=source,"Missing Spanish Handbook key: "..tostring(source))
            count=count+1
        end
        for _,chapter in ipairs(n.HandbookChapters(true))do
            covered(chapter.short)
            for _,spread in ipairs(chapter.spreads)do
                for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
                for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
            end
        end
        assert(count==276 and #n.HandbookChapters(false)==11)
        assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")=="Historial de duelos")
        assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)=="Capítulo 1/12  |  1/2")
        assert(T.HandbookText("Ranked & Unranked")== (language=="esES" and "Con rango y Sin rango" or "Clasificatorios y no clasificatorios"))
    end
    print("Spanish Handbooks: PASS (two editions, 24 spreads each)")
end

-- Complete authored Italian Handbook coverage against the live source table.
do
    local pref={addonLanguage="enUS",handbookLanguage="itIT"}
    local n={Settings={Get=function(k)return pref[k]end}}
    GetLocale=function()return "enUS" end
    assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/Locales/itIT.lua"))("DR",n)
    assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
    local T=n.Localization;assert(T.Initialize())
    local allowedSame={}
    local count=0
    local function covered(source)
        assert(type(source)=="string" and (T.HandbookText(source)~=source or allowedSame[source]),"Missing Italian Handbook key: "..tostring(source))
        count=count+1
    end
    for _,chapter in ipairs(n.HandbookChapters(true))do
        covered(chapter.short)
        for _,spread in ipairs(chapter.spreads)do
            for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
            for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
        end
    end
    assert(count==276 and #n.HandbookChapters(false)==11)
    assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")=="Cronologia dei duelli")
    assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)=="Capitolo 1/12  |  1/2")
    print("Italian Handbook: PASS (24 spreads and independent reader)")
end

-- Portuguese and Korean production Handbook coverage.
do
    local expected={ptBR="Histórico de duelos",koKR="결투 기록"}
    local formats={ptBR="Capítulo 1/12  |  1/2",koKR="장 1/12  |  1/2"}
    for _,language in ipairs({"ptBR","koKR"}) do
        local pref={addonLanguage="enUS",handbookLanguage=language}
        local n={Settings={Get=function(k)return pref[k]end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        local count=0
        local function covered(source)
            assert(type(source)=="string" and T.HandbookText(source)~=source,"Missing "..language.." Handbook key: "..tostring(source))
            count=count+1
        end
        for _,chapter in ipairs(n.HandbookChapters(true))do
            covered(chapter.short)
            for _,spread in ipairs(chapter.spreads)do
                for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
                for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
            end
        end
        assert(count==276 and #n.HandbookChapters(false)==11)
        assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")==expected[language])
        assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)==formats[language])
    end
    print("Portuguese and Korean Handbooks: PASS (24 spreads each)")
end

-- Simplified and Traditional Chinese production Handbook coverage.
do
    local expected={zhCN="决斗记录",zhTW="決鬥紀錄"}
    local formats={zhCN="章节 1/12  |  1/2",zhTW="章節 1/12  |  1/2"}
    for _,language in ipairs({"zhCN","zhTW"}) do
        local pref={addonLanguage="enUS",handbookLanguage=language}
        local n={Settings={Get=function(k)return pref[k]end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/UI/HandbookContent.lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        local count=0
        local function covered(source)
            assert(type(source)=="string" and T.HandbookText(source)~=source,"Missing "..language.." Handbook key: "..tostring(source))
            count=count+1
        end
        for _,chapter in ipairs(n.HandbookChapters(true))do
            covered(chapter.short)
            for _,spread in ipairs(chapter.spreads)do
                for _,key in ipairs({"title","right","intro","note","tip"})do covered(spread[key])end
                for _,step in ipairs(spread.steps)do covered(step[1]);covered(step[2])end
            end
        end
        assert(count==276 and #n.HandbookChapters(false)==11)
        assert(T.Text("Match History")=="Match History" and T.HandbookText("Match History")==expected[language])
        assert(T.HandbookFormat("Chapter %d/%d  |  %d/%d",1,12,1,2)==formats[language])
    end
    print("Chinese Handbooks: PASS (24 spreads per edition)")
end

-- L04c multilingual profile and reward presentation, including format tokens.
do
    local expected={
        deDE={["Peak Rating"]="Höchste Wertung",["Achievement Points"]="Erfolgspunkte",["Resets in %dh %02dm"]="Reset in %d Std. %02d Min.",["Duelist Collections"]="Duellantensammlungen",["Complete %d eligible duels."]="Schließe %d anrechenbare Duelle ab."},
        frFR={["Peak Rating"]="Cote maximale",["Achievement Points"]="Points de hauts faits",["Resets in %dh %02dm"]="Réinitialisation dans %d h %02d min",["Duelist Collections"]="Collections du duelliste",["Complete %d eligible duels."]="Terminez %d duels admissibles."},
        ruRU={["Peak Rating"]="Максимальный рейтинг",["Achievement Points"]="Очки достижений",["Resets in %dh %02dm"]="Сброс через %d ч %02d мин",["Duelist Collections"]="Коллекции дуэлянта",["Complete %d eligible duels."]="Завершите %d подходящих дуэлей."},
        esES={["Peak Rating"]="Índice máximo",["Achievement Points"]="Puntos de logro",["Resets in %dh %02dm"]="Se reinicia en %d h %02d min",["Duelist Collections"]="Colecciones de duelista",["Complete %d eligible duels."]="Completa %d duelos válidos."},
        esMX={["Peak Rating"]="Índice máximo",["Achievement Points"]="Puntos de logro",["Resets in %dh %02dm"]="Se reinicia en %d h %02d min",["Duelist Collections"]="Colecciones de duelista",["Complete %d eligible duels."]="Completa %d duelos válidos."},
        itIT={["Peak Rating"]="Indice massimo",["Achievement Points"]="Punti impresa",["Resets in %dh %02dm"]="Ripristino tra %d h %02d min",["Duelist Collections"]="Collezioni del duellante",["Complete %d eligible duels."]="Completa %d duelli idonei."},
        ptBR={["Peak Rating"]="Índice máximo",["Achievement Points"]="Pontos de conquista",["Resets in %dh %02dm"]="Renova em %d h %02d min",["Duelist Collections"]="Coleções de duelista",["Complete %d eligible duels."]="Conclua %d duelos válidos."},
        koKR={["Peak Rating"]="최고 평점",["Achievement Points"]="업적 점수",["Resets in %dh %02dm"]="%d시간 %02d분 후 초기화",["Duelist Collections"]="결투사 수집품",["Complete %d eligible duels."]="인정되는 결투 %d회를 완료하세요."},
        zhCN={["Peak Rating"]="最高等级分",["Achievement Points"]="成就点数",["Resets in %dh %02dm"]="%d 小时 %02d 分钟后重置",["Duelist Collections"]="决斗者收藏",["Complete %d eligible duels."]="完成 %d 场符合条件的决斗。"},
        zhTW={["Peak Rating"]="最高積分",["Achievement Points"]="成就點數",["Resets in %dh %02dm"]="%d 小時 %02d 分鐘後重設",["Duelist Collections"]="決鬥者收藏",["Complete %d eligible duels."]="完成 %d 場符合條件的決鬥。"},
    }
    for language,values in pairs(expected) do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." profile/reward key: "..source)end
        for _,source in ipairs({"Complete %d eligible duels.","Resets in %dh %02dm"})do
            local value=values[source]
            local output=string.format(value,7,3)
            assert(T.Format(source,7,3)==output,language.." format fallback: "..source)
        end
        assert(T.Text("Unregistered player supplied text")=="Unregistered player supplied text")
    end
    print("L04c profile and reward captions: PASS (10 production catalogs)")
end

-- L04c2 production reward names and requirements across all client locales.
do
    local expected={
        deDE={["First Blood"]="Erstes Blut",["Win your first duel."]="Gewinne dein erstes Duell.",["Win 20 consecutive duels."]="Gewinne 20 Duelle in Folge.",["The Grandmaster"]="Der Großmeister",["Win a tournament with at least 32 checked-in players."]="Gewinne ein Turnier mit mindestens 32 eingecheckten Spielern.",["A Worthy Opponent"]="Ein würdiger Gegner"},
        frFR={["First Blood"]="Premier sang",["Win your first duel."]="Remportez votre premier duel.",["Win 20 consecutive duels."]="Remportez 20 duels consécutifs.",["The Grandmaster"]="Le Grand maître",["Win a tournament with at least 32 checked-in players."]="Remportez un tournoi avec au moins 32 joueurs ayant confirmé leur présence.",["A Worthy Opponent"]="Un adversaire digne"},
        ruRU={["First Blood"]="Первая кровь",["Win your first duel."]="Выиграйте свою первую дуэль.",["Win 20 consecutive duels."]="Выиграйте 20 дуэлей подряд.",["The Grandmaster"]="Великий мастер",["Win a tournament with at least 32 checked-in players."]="Выиграйте турнир как минимум с 32 участниками, подтвердившими присутствие.",["A Worthy Opponent"]="Достойный соперник"},
        esES={["First Blood"]="Primera sangre",["Win your first duel."]="Gana tu primer duelo.",["Win 20 consecutive duels."]="Gana 20 duelos seguidos.",["The Grandmaster"]="El gran maestro",["Win a tournament with at least 32 checked-in players."]="Gana un torneo con al menos 32 jugadores que hayan confirmado su asistencia.",["A Worthy Opponent"]="Un rival digno"},
        esMX={["First Blood"]="Primera sangre",["Win your first duel."]="Gana tu primer duelo.",["Win 20 consecutive duels."]="Gana 20 duelos seguidos.",["The Grandmaster"]="El gran maestro",["Win a tournament with at least 32 checked-in players."]="Gana un torneo con al menos 32 jugadores que hayan confirmado su asistencia.",["A Worthy Opponent"]="Un oponente digno"},
        itIT={["First Blood"]="Primo sangue",["Win your first duel."]="Vinci il tuo primo duello.",["Win 20 consecutive duels."]="Vinci 20 duelli di fila.",["The Grandmaster"]="Il Gran Maestro",["Win a tournament with at least 32 checked-in players."]="Vinci un torneo con almeno 32 giocatori che hanno confermato la presenza.",["A Worthy Opponent"]="Un degno avversario"},
        ptBR={["First Blood"]="Primeiro sangue",["Win your first duel."]="Vença seu primeiro duelo.",["Win 20 consecutive duels."]="Vença 20 duelos seguidos.",["The Grandmaster"]="O Grão-mestre",["Win a tournament with at least 32 checked-in players."]="Vença um torneio com pelo menos 32 jogadores com presença confirmada.",["A Worthy Opponent"]="Um oponente digno"},
        koKR={["First Blood"]="첫 승리",["Win your first duel."]="첫 결투에서 승리하세요.",["Win 20 consecutive duels."]="결투에서 20연승을 거두세요.",["The Grandmaster"]="최고 대가",["Win a tournament with at least 32 checked-in players."]="참가 확인을 마친 플레이어가 32명 이상인 토너먼트에서 우승하세요.",["A Worthy Opponent"]="가치 있는 상대"},
        zhCN={["First Blood"]="第一滴血",["Win your first duel."]="赢得你的第一场决斗。",["Win 20 consecutive duels."]="连续赢得20场决斗。",["The Grandmaster"]="宗师",["Win a tournament with at least 32 checked-in players."]="赢得至少32名已签到玩家参加的锦标赛。",["A Worthy Opponent"]="值得一战的对手"},
        zhTW={["First Blood"]="第一滴血",["Win your first duel."]="贏得你的第一場決鬥。",["Win 20 consecutive duels."]="連續贏得20場決鬥。",["The Grandmaster"]="宗師",["Win a tournament with at least 32 checked-in players."]="贏得至少32名已報到玩家參加的錦標賽。",["A Worthy Opponent"]="值得一戰的對手"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." reward key: "..source)end
    end
    print("L04c2 reward names and requirements: PASS (10 production catalogs)")
end

-- L04c3 Combat Review: evidence captions and format preservation.
do
    local expected={
        deDE={["Observed spell events (%d)"]="Beobachtete Zauberereignisse (%d)",["Opponent - PEER REPORTED"]="Gegner - VOM GEGNER GEMELDET",["Recorded item level: %s"]="Erfasste Gegenstandsstufe: %s",["You - LOCAL"]="Du - LOKAL",["Health and resources were restricted or unavailable. No values are inferred."]="Gesundheits- und Ressourcenwerte waren eingeschränkt oder nicht verfügbar. Es werden keine Werte abgeleitet."},
        frFR={["Observed spell events (%d)"]="Événements de sorts observés (%d)",["Opponent - PEER REPORTED"]="Adversaire - FOURNI PAR L'ADVERSAIRE",["Recorded item level: %s"]="Niveau d'objet enregistré : %s",["You - LOCAL"]="Vous - LOCAL",["Health and resources were restricted or unavailable. No values are inferred."]="Les valeurs de santé et de ressources étaient restreintes ou indisponibles. Aucune valeur n'est déduite."},
        ruRU={["Observed spell events (%d)"]="Наблюдавшиеся события заклинаний (%d)",["Opponent - PEER REPORTED"]="Противник — ДАННЫЕ ОТ ПРОТИВНИКА",["Recorded item level: %s"]="Записанный уровень предметов: %s",["You - LOCAL"]="Вы — ЛОКАЛЬНЫЕ ДАННЫЕ",["Health and resources were restricted or unavailable. No values are inferred."]="Данные здоровья и ресурсов были ограничены или недоступны. Значения не вычисляются по догадкам."},
        esES={["Observed spell events (%d)"]="Eventos de hechizos observados (%d)",["Opponent - PEER REPORTED"]="Oponente - DATOS DEL OPONENTE",["Recorded item level: %s"]="Nivel de objeto registrado: %s",["You - LOCAL"]="Tú - LOCAL",["Health and resources were restricted or unavailable. No values are inferred."]="Los datos de salud y recursos estaban restringidos o no disponibles. No se deduce ningún valor."},
        esMX={["Observed spell events (%d)"]="Eventos de hechizos observados (%d)",["Opponent - PEER REPORTED"]="Oponente - DATOS DEL OPONENTE",["Recorded item level: %s"]="Nivel de objeto registrado: %s",["You - LOCAL"]="Tú - LOCAL",["Health and resources were restricted or unavailable. No values are inferred."]="Los datos de salud y recursos estaban restringidos o no disponibles. No se deduce ningún valor."},
        itIT={["Observed spell events (%d)"]="Eventi di incantesimi osservati (%d)",["Opponent - PEER REPORTED"]="Avversario - DATI DELL'AVVERSARIO",["Recorded item level: %s"]="Livello oggetti registrato: %s",["You - LOCAL"]="Tu - LOCALE",["Health and resources were restricted or unavailable. No values are inferred."]="I dati di salute e risorse erano limitati o non disponibili. Nessun valore viene dedotto."},
        ptBR={["Observed spell events (%d)"]="Eventos de feitiços observados (%d)",["Opponent - PEER REPORTED"]="Oponente - DADOS DO OPONENTE",["Recorded item level: %s"]="Nível de item registrado: %s",["You - LOCAL"]="Você - LOCAL",["Health and resources were restricted or unavailable. No values are inferred."]="Os dados de vida e recursos estavam restritos ou indisponíveis. Nenhum valor é inferido."},
        koKR={["Observed spell events (%d)"]="관측된 주문 이벤트 (%d)",["Opponent - PEER REPORTED"]="상대 - 상대가 제공한 기록",["Recorded item level: %s"]="기록된 아이템 레벨: %s",["You - LOCAL"]="나 - 로컬 기록",["Health and resources were restricted or unavailable. No values are inferred."]="생명력 및 자원 정보가 제한되었거나 제공되지 않았습니다. 값을 추정하지 않습니다."},
        zhCN={["Observed spell events (%d)"]="观测到的法术事件（%d）",["Opponent - PEER REPORTED"]="对手 - 对手报告",["Recorded item level: %s"]="已记录的物品等级：%s",["You - LOCAL"]="你 - 本地记录",["Health and resources were restricted or unavailable. No values are inferred."]="生命值和资源数据受限或不可用，不推断任何数值。"},
        zhTW={["Observed spell events (%d)"]="觀測到的法術事件（%d）",["Opponent - PEER REPORTED"]="對手 - 對手回報",["Recorded item level: %s"]="已記錄的物品等級：%s",["You - LOCAL"]="你 - 本機紀錄",["Health and resources were restricted or unavailable. No values are inferred."]="生命力與資源資料受限或無法取得，不推斷任何數值。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." review key: "..source)end
        for _,source in ipairs({"Observed spell events (%d)","Recorded item level: %s"})do
            assert(T.Format(source,17)==string.format(values[source],17),language.." review format: "..source)
        end
    end
    print("L04c3 Combat Review evidence captions: PASS (10 production catalogs)")
end

-- L04c4 Combat Review: timeline wording and evidence-safe formatted observations.
do
    local expected={
        deDE={["%d interrupted cast events; cause unknown."]="%d unterbrochene Zaubervorgänge; Ursache unbekannt.",["%d learned talents"]="%d erlernte Talente",["Observed charges: %d/%d"]="Beobachtete Aufladungen: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Persönliche Beobachtungen • %d fehlgeschlagen (keine Spielfehler), %d Duplikate ausgeschlossen, %d nicht verfügbar. Ereignisse sind keine bestätigten Tastendrücke."},
        frFR={["%d interrupted cast events; cause unknown."]="%d événements d'incantation interrompue ; cause inconnue.",["%d learned talents"]="%d talents appris",["Observed charges: %d/%d"]="Charges observées : %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Observations personnelles • %d échecs (pas des erreurs de jeu), %d doublons exclus, %d indisponibles. Les événements ne sont pas des pressions de touches vérifiées."},
        ruRU={["%d interrupted cast events; cause unknown."]="Прерванных применений: %d; причина неизвестна.",["%d learned talents"]="Изучено талантов: %d",["Observed charges: %d/%d"]="Наблюдавшиеся заряды: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Личные наблюдения • неудачных событий: %d (не ошибки игрока), исключено дублей: %d, недоступно: %d. События не являются подтверждёнными нажатиями кнопок."},
        esES={["%d interrupted cast events; cause unknown."]="%d eventos de lanzamiento interrumpido; causa desconocida.",["%d learned talents"]="%d talentos aprendidos",["Observed charges: %d/%d"]="Cargas observadas: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Observaciones personales • %d fallos (no errores del jugador), %d duplicados excluidos, %d no disponibles. Los eventos no son pulsaciones verificadas."},
        esMX={["%d interrupted cast events; cause unknown."]="%d eventos de lanzamiento interrumpido; causa desconocida.",["%d learned talents"]="%d talentos aprendidos",["Observed charges: %d/%d"]="Cargas observadas: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Observaciones personales • %d fallos (no errores del jugador), %d duplicados excluidos, %d no disponibles. Los eventos no son pulsaciones verificadas."},
        itIT={["%d interrupted cast events; cause unknown."]="%d eventi di lancio interrotto; causa sconosciuta.",["%d learned talents"]="%d talenti appresi",["Observed charges: %d/%d"]="Cariche osservate: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Osservazioni personali • %d falliti (non errori del giocatore), %d duplicati esclusi, %d non disponibili. Gli eventi non sono pressioni di tasti verificate."},
        ptBR={["%d interrupted cast events; cause unknown."]="%d eventos de lançamento interrompido; causa desconhecida.",["%d learned talents"]="%d talentos aprendidos",["Observed charges: %d/%d"]="Cargas observadas: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="Observações pessoais • %d falhas (não erros do jogador), %d duplicatas excluídas, %d indisponíveis. Os eventos não são pressionamentos de botões verificados."},
        koKR={["%d interrupted cast events; cause unknown."]="시전 중단 이벤트 %d건; 원인 불명.",["%d learned talents"]="습득한 특성 %d개",["Observed charges: %d/%d"]="관측된 충전 횟수: %d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="개인 관측값 • 실패 %d건(실수 아님), 중복 제외 %d건, 사용 불가 %d건. 이벤트는 확인된 버튼 입력이 아닙니다."},
        zhCN={["%d interrupted cast events; cause unknown."]="%d 次施法中断事件；原因未知。",["%d learned talents"]="已学习 %d 个天赋",["Observed charges: %d/%d"]="观测到的充能：%d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="个人观测 • %d 次失败（不代表失误），排除 %d 条重复记录，%d 条不可用。事件不代表已验证的按键。"},
        zhTW={["%d interrupted cast events; cause unknown."]="%d 次施法中斷事件；原因未知。",["%d learned talents"]="已學習 %d 個天賦",["Observed charges: %d/%d"]="觀測到的充能：%d/%d",["Personal observations • %d failed (not mistakes), %d duplicates excluded, %d unavailable. Events are not verified button presses."]="個人觀測 • %d 次失敗（不代表失誤），排除 %d 筆重複紀錄，%d 筆無法取得。事件不代表已驗證的按鍵。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do
            assert(T.Text(source)==value,language.." timeline key: "..source)
            assert(T.Format(source,3,7,9)==string.format(value,3,7,9),language.." timeline format: "..source)
        end
    end
    print("L04c4 Combat Review timeline wording: PASS (10 production catalogs)")
end

-- L04c5: all authored purpose/focus strings, both client catalogues.
do
    local sources={"Applies periodic Shadow damage.",
        "Review your damage-over-time setup. Cast events alone do not measure uptime.",
        "Direct Shadow damage spell.",
        "Review completed and interrupted casts. Damage dealt is not measured here.",
        "Creates a damage-absorbing shield.",
        "Consider whether shielding preceded incoming pressure; the recording cannot measure absorption.",
        "A direct healing spell.",
        "Review the timing of healing casts. Healing amount and target are not observed here.",
        "A self-preservation ability that restores health.",
        "Review when you used this recovery tool. Your health at that moment is not recorded.",
        "Reduces damage taken during a defensive window.",
        "Consider the enemy pressure you were responding to. Effectiveness is not observed.",
        "Fear-based crowd control around the caster.",
        "Review when you attempted to create space or control an opponent. Fear application is not observed.",
        "Restricts an opponent's spellcasting.",
        "Consider which spellcasting opportunity you intended to deny. A successful interrupt is not established.",
        "An offensive transformation associated with increased spell pressure.",
        "Review the spells observed around this setup. The actual buff window is not recorded.",
        "A barrage of Shadow damage.",
        "Review its timing alongside your other offensive events. The source of each cast is not established.",
        "An area Shadow-damage attack.",
        "Review its place among other offensive events. Hits and resource changes are not observed.",
        "A Shadow damage spell that spends Insanity in the researched version.",
        "Review the sequence of offensive casts; resource availability is not recorded.",
        "A channeled Shadow-damage spell in the referenced spell record.",
        "Review observed channel events. An unpaired stop does not establish a completed channel or its cause.",
        "Summons a creature that pressures the target and can impair healing.",
        "Review the summon timing. Creature attacks and healing reduction are not measured.",
        "Movement utility for floating and slow falling.",
        "Keep utility events distinct from direct offensive casts.",
        "A PvP crowd-control escape ability.",
        "Review the control effect you intended to escape; that effect is not observed by this recorder.",
        "A damage-absorbing barrier effect.",
        "The event does not establish a manual activation, shield amount or absorbed damage.",
        "A spell record with a server-side scripted effect; its duel role is not established.",
        "Retain the observation without interpreting it as an intentional action.",
        "A gap-closing movement ability associated with Rage generation.",
        "Review your engagement timing. Position and resource changes are not recorded.",
        "An offensive attack associated with Fury Warrior talents.",
        "Review offensive sequences without treating separate effects as confirmed inputs.",
        "An area attack associated with restricting enemy movement.",
        "Review the setup timing; enemy movement and tether application are not recorded.",
        "An area damage ability.",
        "Review its timing among other offensive observations. Damage and hits are not measured.",
        "A Charge-related event marked as a candidate secondary effect.",
        "Do not count this as an additional verified player input.",
        "An Odyn's Fury-related event marked as a candidate secondary effect.",
        "Keep this observation separate from confirmed casts and do not infer a button press.",
        "Review the application sequence. Actual damage and uptime are not observed.",
        "Absorbs damage and protects casting from damage-related disruption while the shield holds.",
        "Review the shield's timing; remaining absorption is not measured.",
        "Restores health over time.",
        "Review when you began recovery; actual healing and target are not recorded.",
        "A direct Shadow damage spell.",
        "Review completed casts and interruptions, not inferred damage or enemy actions.",
        "An Arcane damage ability listed as channeled in Forever spell data.",
        "Review observed channel start and end events; actual duration and effects depend on the recording.",
        "A repeatable wand attack.",
        "Repeated attack events are not evidence of repeated button presses.",
        "Fear-based control around the caster.",
        "Review the attempted control; application and duration are not recorded.",
        "Periodic Shadow pressure with a recovery component.",
        "Review when the spell was used; damage and healing are not measured.",
        "Direct Shadow damage with possible backlash.",
        "Consider your health before using it. Damage, kill and backlash are not observed here."}
    assert(#sources==65)
    for _,language in ipairs({"deDE","frFR","ruRU","esES","esMX","itIT","ptBR","koKR","zhCN","zhTW"})do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Core/AbilityKnowledge.lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for _,source in ipairs(sources)do assert(T.Text(source)~=source,language.." missing ability guidance: "..source)end
        assert(n.AbilityKnowledge.Get("forever",8092).purpose=="A direct Shadow damage spell.")
        assert(n.AbilityKnowledge.Get("retail",47585).key=="dispersion")
        assert(n.AbilityKnowledge.RunSelfTest())
    end
    print("L04c5 ability guidance: PASS (65 source keys, 10 production catalogs)")
end

-- L04d1 Tournament UI: presentation-only status and evidence labels.
do
    local expected={
        deDE={["%d slots remaining (%d / %d)."]="%d Plätze frei (%d / %d).",["Local test only – no online publishing."]="Nur lokaler Test – keine Online-Veröffentlichung.",["Organizer Control Room"]="Turnierleitstelle",["Organizer-reported final result. Waiting for finalization."]="Vom Veranstalter gemeldetes Endergebnis. Abschluss steht aus.",["Registration closes: %s"]="Anmeldeschluss: %s"},
        frFR={["%d slots remaining (%d / %d)."]="%d places restantes (%d / %d).",["Local test only – no online publishing."]="Test local uniquement – aucune publication en ligne.",["Organizer Control Room"]="Espace de gestion du tournoi",["Organizer-reported final result. Waiting for finalization."]="Résultat final communiqué par l'organisateur. En attente de finalisation.",["Registration closes: %s"]="Clôture des inscriptions : %s"},
        ruRU={["%d slots remaining (%d / %d)."]="Свободных мест: %d (%d / %d).",["Local test only – no online publishing."]="Только локальный тест — без публикации в сети.",["Organizer Control Room"]="Панель организатора",["Organizer-reported final result. Waiting for finalization."]="Итоговый результат по данным организатора. Ожидание окончательного подтверждения.",["Registration closes: %s"]="Закрытие регистрации: %s"},
        esES={["%d slots remaining (%d / %d)."]="Quedan %d plazas (%d / %d).",["Local test only – no online publishing."]="Solo prueba local: sin publicación en línea.",["Organizer Control Room"]="Panel del organizador",["Organizer-reported final result. Waiting for finalization."]="Resultado final comunicado por el organizador. Pendiente de finalización.",["Registration closes: %s"]="Cierre de inscripción: %s"},
        esMX={["%d slots remaining (%d / %d)."]="Quedan %d lugares (%d / %d).",["Local test only – no online publishing."]="Solo prueba local: sin publicación en línea.",["Organizer Control Room"]="Panel del organizador",["Organizer-reported final result. Waiting for finalization."]="Resultado final comunicado por el organizador. Pendiente de finalización.",["Registration closes: %s"]="Cierre de inscripción: %s"},
        itIT={["%d slots remaining (%d / %d)."]="%d posti rimasti (%d / %d).",["Local test only – no online publishing."]="Solo test locale: nessuna pubblicazione online.",["Organizer Control Room"]="Pannello organizzatore",["Organizer-reported final result. Waiting for finalization."]="Risultato finale comunicato dall'organizzatore. In attesa di finalizzazione.",["Registration closes: %s"]="Chiusura iscrizioni: %s"},
        ptBR={["%d slots remaining (%d / %d)."]="%d vagas restantes (%d / %d).",["Local test only – no online publishing."]="Apenas teste local: sem publicação online.",["Organizer Control Room"]="Painel do organizador",["Organizer-reported final result. Waiting for finalization."]="Resultado final informado pelo organizador. Aguardando finalização.",["Registration closes: %s"]="Encerramento das inscrições: %s"},
        koKR={["%d slots remaining (%d / %d)."]="남은 자리 %d개 (%d / %d).",["Local test only – no online publishing."]="로컬 테스트 전용 - 온라인 게시 없음.",["Organizer Control Room"]="주최자 관리실",["Organizer-reported final result. Waiting for finalization."]="주최자가 보고한 최종 결과입니다. 확정 대기 중입니다.",["Registration closes: %s"]="등록 마감: %s"},
        zhCN={["%d slots remaining (%d / %d)."]="剩余 %d 个名额（%d / %d）。",["Local test only – no online publishing."]="仅本地测试 - 不在线发布。",["Organizer Control Room"]="主办方控制台",["Organizer-reported final result. Waiting for finalization."]="主办方报告的最终结果。等待最终确认。",["Registration closes: %s"]="报名截止：%s"},
        zhTW={["%d slots remaining (%d / %d)."]="剩餘 %d 個名額（%d / %d）。",["Local test only – no online publishing."]="僅本機測試 - 不在線上發布。",["Organizer Control Room"]="主辦方控制台",["Organizer-reported final result. Waiting for finalization."]="主辦方回報的最終結果。等待最終確認。",["Registration closes: %s"]="報名截止：%s"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." tournament key: "..source)end
        local key="%d slots remaining (%d / %d)."
        assert(T.Format(key,3,5,8)==string.format(values[key],3,5,8))
        key="Registration closes: %s"
        assert(T.Format(key,"18:30")==string.format(values[key],"18:30"))
    end
    print("L04d1 Tournament labels: PASS (10 production catalogs)")
end

-- L04d2 Tournament rules and participation guidance.
do
    local expected={
        deDE={["Matching participant acknowledgements required before resuming."]="Vor der Fortsetzung sind übereinstimmende Teilnehmerbestätigungen erforderlich.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Veröffentliche für deine aktuelle Gruppe oder deinen Schlachtzug. Nur kompatible Gruppenmitglieder können sich anmelden. Der Veranstalter nimmt nicht teil.",["Tournament results do not affect rating."]="Turnierergebnisse beeinflussen die Wertung nicht.",["%s vs %s"]="%s gegen %s"},
        frFR={["Matching participant acknowledgements required before resuming."]="Des confirmations concordantes des participants sont nécessaires avant la reprise.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Publiez pour votre groupe ou raid actuel. Seuls les membres compatibles peuvent s'inscrire. L'organisateur ne participe pas à la compétition.",["Tournament results do not affect rating."]="Les résultats des tournois n'affectent pas la cote.",["%s vs %s"]="%s contre %s"},
        ruRU={["Matching participant acknowledgements required before resuming."]="Для возобновления нужны совпадающие подтверждения участников.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Опубликуйте для текущей группы или рейда. Зарегистрироваться могут только совместимые участники группы. Организатор не соревнуется.",["Tournament results do not affect rating."]="Результаты турниров не влияют на рейтинг.",["%s vs %s"]="%s против %s"},
        esES={["Matching participant acknowledgements required before resuming."]="Se necesitan confirmaciones coincidentes de los participantes antes de reanudar.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Publica para tu grupo o banda actual. Solo pueden inscribirse los miembros compatibles. El organizador no compite.",["Tournament results do not affect rating."]="Los resultados del torneo no afectan al índice.",["%s vs %s"]="%s contra %s"},
        esMX={["Matching participant acknowledgements required before resuming."]="Se necesitan confirmaciones coincidentes de los participantes antes de reanudar.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Publica para tu grupo o banda actual. Solo pueden inscribirse los miembros compatibles. El organizador no compite.",["Tournament results do not affect rating."]="Los resultados del torneo no afectan al índice.",["%s vs %s"]="%s contra %s"},
        itIT={["Matching participant acknowledgements required before resuming."]="Prima di riprendere servono conferme concordanti dei partecipanti.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Pubblica per il gruppo o l'incursione attuale. Solo i membri compatibili possono iscriversi. L'organizzatore non compete.",["Tournament results do not affect rating."]="I risultati del torneo non influenzano l'indice.",["%s vs %s"]="%s contro %s"},
        ptBR={["Matching participant acknowledgements required before resuming."]="São necessárias confirmações correspondentes dos participantes antes de retomar.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="Publique para seu grupo ou raide atual. Somente membros compatíveis podem se inscrever. O organizador não compete.",["Tournament results do not affect rating."]="Os resultados do torneio não afetam o índice.",["%s vs %s"]="%s contra %s"},
        koKR={["Matching participant acknowledgements required before resuming."]="재개하려면 참가자들의 확인 내용이 일치해야 합니다.",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="현재 파티 또는 공격대에 게시하세요. 호환되는 그룹 구성원만 등록할 수 있습니다. 주최자는 경기에 참가하지 않습니다.",["Tournament results do not affect rating."]="토너먼트 결과는 평점에 영향을 주지 않습니다.",["%s vs %s"]="%s 대 %s"},
        zhCN={["Matching participant acknowledgements required before resuming."]="继续前需要参赛者的确认一致。",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="向当前小队或团队发布。只有兼容的队伍成员可以报名。主办方不参赛。",["Tournament results do not affect rating."]="锦标赛结果不影响等级分。",["%s vs %s"]="%s 对 %s"},
        zhTW={["Matching participant acknowledgements required before resuming."]="繼續前需要參賽者的確認一致。",["Publish for your current party or raid. Only compatible group members can register. The organizer does not compete."]="向目前隊伍或團隊發布。只有相容的隊伍成員可以報名。主辦方不參賽。",["Tournament results do not affect rating."]="錦標賽結果不影響積分。",["%s vs %s"]="%s 對 %s"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." tournament guidance: "..source)end
        assert(T.Format("%s vs %s","PlayerOne","PlayerTwo")==string.format(values["%s vs %s"],"PlayerOne","PlayerTwo"))
    end
    print("L04d2 Tournament guidance: PASS (10 production catalogs)")
end

-- L04d3 Tournament overview, HUD and spectator presentation.
do
    local expected={
        deDE={["Organizer-reported bracket"]="Vom Veranstalter gemeldeter Turnierbaum",["Round %d of %d"]="Runde %d von %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Sieh dir das gemeldete Ergebnis im Turnierbaum an. Belohnungen werden erst nach dem Speichern des Endergebnisses freigeschaltet.",["Waiting for organizer finalization"]="Warten auf Abschluss durch Veranstalter"},
        frFR={["Organizer-reported bracket"]="Tableau communiqué par l'organisateur",["Round %d of %d"]="Tour %d sur %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Consultez le tableau pour voir le résultat communiqué. Les récompenses se débloquent uniquement après l'enregistrement du résultat final.",["Waiting for organizer finalization"]="En attente de finalisation par l'organisateur"},
        ruRU={["Organizer-reported bracket"]="Сетка по данным организатора",["Round %d of %d"]="Раунд %d из %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Посмотрите заявленный результат в сетке. Награды открываются только после сохранения итогового результата.",["Waiting for organizer finalization"]="Ожидание завершения организатором"},
        esES={["Organizer-reported bracket"]="Cuadro comunicado por el organizador",["Round %d of %d"]="Ronda %d de %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Consulta el resultado comunicado en el cuadro. Las recompensas solo se desbloquean al guardar el resultado final.",["Waiting for organizer finalization"]="Esperando la finalización del organizador"},
        esMX={["Organizer-reported bracket"]="Cuadro comunicado por el organizador",["Round %d of %d"]="Ronda %d de %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Consulta el resultado comunicado en el cuadro. Las recompensas solo se desbloquean al guardar el resultado final.",["Waiting for organizer finalization"]="Esperando la finalización del organizador"},
        itIT={["Organizer-reported bracket"]="Tabellone comunicato dall'organizzatore",["Round %d of %d"]="Turno %d di %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Consulta il tabellone per il risultato comunicato. Le ricompense si sbloccano solo dopo il salvataggio del risultato finale.",["Waiting for organizer finalization"]="In attesa della finalizzazione dell'organizzatore"},
        ptBR={["Organizer-reported bracket"]="Chave informada pelo organizador",["Round %d of %d"]="Rodada %d de %d",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="Veja o resultado informado na chave. As recompensas só são desbloqueadas após salvar o resultado final.",["Waiting for organizer finalization"]="Aguardando finalização pelo organizador"},
        koKR={["Organizer-reported bracket"]="주최자가 보고한 대진표",["Round %d of %d"]="%d / %d라운드",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="보고된 결과는 대진표에서 확인하세요. 보상은 최종 결과가 저장된 후에만 해제됩니다.",["Waiting for organizer finalization"]="주최자 최종 확정 대기 중"},
        zhCN={["Organizer-reported bracket"]="主办方报告的对阵表",["Round %d of %d"]="第 %d 轮，共 %d 轮",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="在对阵表中查看已报告结果。仅在最终结果保存后解锁奖励。",["Waiting for organizer finalization"]="等待主办方最终确认"},
        zhTW={["Organizer-reported bracket"]="主辦方回報的對戰表",["Round %d of %d"]="第 %d 輪，共 %d 輪",["View the bracket for the reported result. Rewards unlock only after the final result is saved."]="在對戰表中檢視已回報結果。僅在最終結果儲存後解鎖獎勵。",["Waiting for organizer finalization"]="等待主辦方最終確認"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." tournament overview: "..source)end
        local key="Round %d of %d"
        assert(T.Format(key,2,4)==string.format(values[key],2,4))
    end
    print("L04d3 Tournament overview and HUD: PASS (10 production catalogs)")
end

-- L04d4 Tournament lobby, archive and meeting zone presentation.
do
    local expected={
        deDE={["Confirmed tournament result"]="Bestätigtes Turnierergebnis",["No messages yet.\nStart the conversation with your tournament."]="Noch keine Nachrichten.\nBeginne das Gespräch mit deinen Turnierteilnehmern.",["Organizer and confirmed participants only."]="Nur Veranstalter und bestätigte Teilnehmer.",["Organizer — no personal placement"]="Veranstalter — keine eigene Platzierung",["Reply to %s: %s"]="Antwort an %s: %s"},
        frFR={["Confirmed tournament result"]="Résultat de tournoi confirmé",["No messages yet.\nStart the conversation with your tournament."]="Aucun message pour le moment.\nLancez la conversation avec les participants du tournoi.",["Organizer and confirmed participants only."]="Organisateur et participants confirmés uniquement.",["Organizer — no personal placement"]="Organisateur — aucun classement personnel",["Reply to %s: %s"]="Réponse à %s : %s"},
        ruRU={["Confirmed tournament result"]="Подтверждённый результат турнира",["No messages yet.\nStart the conversation with your tournament."]="Пока нет сообщений.\nНачните общение с участниками турнира.",["Organizer and confirmed participants only."]="Только организатор и подтверждённые участники.",["Organizer — no personal placement"]="Организатор — без личного места",["Reply to %s: %s"]="Ответ для %s: %s"},
        esES={["Confirmed tournament result"]="Resultado del torneo confirmado",["No messages yet.\nStart the conversation with your tournament."]="Aún no hay mensajes.\nInicia la conversación con los participantes del torneo.",["Organizer and confirmed participants only."]="Solo el organizador y los participantes confirmados.",["Organizer — no personal placement"]="Organizador — sin puesto personal",["Reply to %s: %s"]="Respuesta a %s: %s"},
        esMX={["Confirmed tournament result"]="Resultado del torneo confirmado",["No messages yet.\nStart the conversation with your tournament."]="Aún no hay mensajes.\nInicia la conversación con los participantes del torneo.",["Organizer and confirmed participants only."]="Solo el organizador y los participantes confirmados.",["Organizer — no personal placement"]="Organizador — sin puesto personal",["Reply to %s: %s"]="Respuesta a %s: %s"},
        itIT={["Confirmed tournament result"]="Risultato del torneo confermato",["No messages yet.\nStart the conversation with your tournament."]="Nessun messaggio per ora.\nInizia la conversazione con i partecipanti al torneo.",["Organizer and confirmed participants only."]="Solo organizzatore e partecipanti confermati.",["Organizer — no personal placement"]="Organizzatore — nessun piazzamento personale",["Reply to %s: %s"]="Risposta a %s: %s"},
        ptBR={["Confirmed tournament result"]="Resultado do torneio confirmado",["No messages yet.\nStart the conversation with your tournament."]="Ainda não há mensagens.\nInicie a conversa com os participantes do torneio.",["Organizer and confirmed participants only."]="Apenas o organizador e participantes confirmados.",["Organizer — no personal placement"]="Organizador — sem colocação pessoal",["Reply to %s: %s"]="Resposta a %s: %s"},
        koKR={["Confirmed tournament result"]="확인된 토너먼트 결과",["No messages yet.\nStart the conversation with your tournament."]="아직 메시지가 없습니다.\n토너먼트 참가자들과 대화를 시작하세요.",["Organizer and confirmed participants only."]="주최자와 참가가 확인된 플레이어 전용입니다.",["Organizer — no personal placement"]="주최자 — 개인 순위 없음",["Reply to %s: %s"]="%s에게 답장: %s"},
        zhCN={["Confirmed tournament result"]="已确认的锦标赛结果",["No messages yet.\nStart the conversation with your tournament."]="暂无消息。\n与锦标赛参赛者开始交流。",["Organizer and confirmed participants only."]="仅限主办方及已确认参赛者。",["Organizer — no personal placement"]="主办方 — 无个人名次",["Reply to %s: %s"]="回复 %s：%s"},
        zhTW={["Confirmed tournament result"]="已確認的錦標賽結果",["No messages yet.\nStart the conversation with your tournament."]="目前無訊息。\n與錦標賽參賽者開始交流。",["Organizer and confirmed participants only."]="僅限主辦方及已確認參賽者。",["Organizer — no personal placement"]="主辦方 — 無個人名次",["Reply to %s: %s"]="回覆 %s：%s"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." tournament archive: "..source)end
        local key="Reply to %s: %s"
        assert(T.Format(key,"PlayerOne","Player supplied message")==string.format(values[key],"PlayerOne","Player supplied message"))
    end
    print("L04d4 Tournament lobby and archive: PASS (10 production catalogs)")
end

-- L04e1 War Games and Showdown: native challenge and evidence labels.
do
    local expected={
        deDE={["Both local duel observations agree · unranked"]="Beide lokalen Duellbeobachtungen stimmen überein · ohne Wertung",["Invitation expires in %d seconds"]="Einladung läuft in %d Sekunden ab",["Private arena challenges and spectating  |  Retail only"]="Private Arenaherausforderungen und Zuschauen  |  Nur Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="SOLO-VORSCHAU - SIMULIERT · keine Duell- oder Gegnerdaten",["Team 1: %s  |  Team 2: %s  |  %s"]="Team 1: %s  |  Team 2: %s  |  %s"},
        frFR={["Both local duel observations agree · unranked"]="Les deux observations locales concordent · non classé",["Invitation expires in %d seconds"]="L'invitation expire dans %d secondes",["Private arena challenges and spectating  |  Retail only"]="Défis d'arène privés et observation  |  Retail uniquement",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="APERÇU SOLO - SIMULÉ · aucune donnée de duel ou de pair",["Team 1: %s  |  Team 2: %s  |  %s"]="Équipe 1 : %s  |  Équipe 2 : %s  |  %s"},
        ruRU={["Both local duel observations agree · unranked"]="Оба локальных наблюдения совпадают · без рейтинга",["Invitation expires in %d seconds"]="Приглашение истекает через %d сек.",["Private arena challenges and spectating  |  Retail only"]="Закрытые вызовы на арене и наблюдение  |  Только Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="ОДИНОЧНЫЙ ПРЕДПРОСМОТР — СИМУЛЯЦИЯ · без данных дуэли или другого игрока",["Team 1: %s  |  Team 2: %s  |  %s"]="Команда 1: %s  |  Команда 2: %s  |  %s"},
        esES={["Both local duel observations agree · unranked"]="Ambas observaciones locales coinciden · sin índice",["Invitation expires in %d seconds"]="La invitación caduca en %d segundos",["Private arena challenges and spectating  |  Retail only"]="Desafíos privados de arena y observación  |  Solo Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="VISTA PREVIA INDIVIDUAL - SIMULADA · sin datos de duelo ni del otro jugador",["Team 1: %s  |  Team 2: %s  |  %s"]="Equipo 1: %s  |  Equipo 2: %s  |  %s"},
        esMX={["Both local duel observations agree · unranked"]="Ambas observaciones locales coinciden · sin índice",["Invitation expires in %d seconds"]="La invitación caduca en %d segundos",["Private arena challenges and spectating  |  Retail only"]="Desafíos privados de arena y observación  |  Solo Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="VISTA PREVIA INDIVIDUAL - SIMULADA · sin datos de duelo ni del otro jugador",["Team 1: %s  |  Team 2: %s  |  %s"]="Equipo 1: %s  |  Equipo 2: %s  |  %s"},
        itIT={["Both local duel observations agree · unranked"]="Le due osservazioni locali coincidono · non classificato",["Invitation expires in %d seconds"]="L'invito scade tra %d secondi",["Private arena challenges and spectating  |  Retail only"]="Sfide private in arena e osservazione  |  Solo Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="ANTEPRIMA IN SOLITARIA - SIMULATA · nessun dato di duello o dell'altro giocatore",["Team 1: %s  |  Team 2: %s  |  %s"]="Squadra 1: %s  |  Squadra 2: %s  |  %s"},
        ptBR={["Both local duel observations agree · unranked"]="As duas observações locais coincidem · sem índice",["Invitation expires in %d seconds"]="O convite expira em %d segundos",["Private arena challenges and spectating  |  Retail only"]="Desafios privados de arena e modo espectador  |  Apenas Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="PRÉVIA SOLO - SIMULADA · sem dados de duelo ou do outro jogador",["Team 1: %s  |  Team 2: %s  |  %s"]="Equipe 1: %s  |  Equipe 2: %s  |  %s"},
        koKR={["Both local duel observations agree · unranked"]="양측 로컬 결투 관측 일치 · 비평점",["Invitation expires in %d seconds"]="초대가 %d초 후 만료됩니다",["Private arena challenges and spectating  |  Retail only"]="비공개 투기장 도전 및 관전  |  Retail 전용",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="솔로 미리보기 - 시뮬레이션 · 결투 또는 상대 데이터 없음",["Team 1: %s  |  Team 2: %s  |  %s"]="1팀: %s  |  2팀: %s  |  %s"},
        zhCN={["Both local duel observations agree · unranked"]="双方本地决斗观测一致 · 非排名",["Invitation expires in %d seconds"]="邀请将在 %d 秒后过期",["Private arena challenges and spectating  |  Retail only"]="私人竞技场挑战与观战  |  仅限 Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="单人预览 - 模拟 · 无决斗或对手数据",["Team 1: %s  |  Team 2: %s  |  %s"]="队伍 1：%s  |  队伍 2：%s  |  %s"},
        zhTW={["Both local duel observations agree · unranked"]="雙方本機決鬥觀測一致 · 非排名",["Invitation expires in %d seconds"]="邀請將於 %d 秒後到期",["Private arena challenges and spectating  |  Retail only"]="私人競技場挑戰與觀戰  |  僅限 Retail",["SOLO PREVIEW - SIMULATED · no duel or peer data"]="單人預覽 - 模擬 · 無決鬥或對手資料",["Team 1: %s  |  Team 2: %s  |  %s"]="隊伍 1：%s  |  隊伍 2：%s  |  %s"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." war games/showdown: "..source)end
        local key="Team 1: %s  |  Team 2: %s  |  %s"
        assert(T.Format(key,"PlayerOne","PlayerTwo","ArenaName")==string.format(values[key],"PlayerOne","PlayerTwo","ArenaName"))
        key="Invitation expires in %d seconds"
        assert(T.Format(key,20)==string.format(values[key],20))
    end
    print("L04e1 War Games and Showdown: PASS (10 production catalogs)")
end

-- L04f1 Options and Studio: presentation labels and sample evidence.
do
    local expected={
        deDE={["%s · Sample only"]="%s · Nur Beispiel",["Countdown · %d"]="Countdown · %d",["Match EllesmereUI font"]="EllesmereUI-Schrift übernehmen",["Sample duel · abbreviated · no duel activity"]="Beispielduell · verkürzt · keine Duellaktivität",["Show in AddOn Compartment"]="Im AddOn Compartment anzeigen"},
        frFR={["%s · Sample only"]="%s · Exemple uniquement",["Countdown · %d"]="Compte à rebours · %d",["Match EllesmereUI font"]="Utiliser la police d'EllesmereUI",["Sample duel · abbreviated · no duel activity"]="Exemple de duel · abrégé · aucune activité de duel",["Show in AddOn Compartment"]="Afficher dans le compartiment des addons"},
        ruRU={["%s · Sample only"]="%s · Только пример",["Countdown · %d"]="Отсчёт · %d",["Match EllesmereUI font"]="Использовать шрифт EllesmereUI",["Sample duel · abbreviated · no duel activity"]="Пример дуэли · сокращённый · без реальной дуэли",["Show in AddOn Compartment"]="Показывать в списке аддонов"},
        esES={["%s · Sample only"]="%s · Solo muestra",["Countdown · %d"]="Cuenta atrás · %d",["Match EllesmereUI font"]="Usar fuente de EllesmereUI",["Sample duel · abbreviated · no duel activity"]="Duelo de muestra · abreviado · sin actividad de duelo",["Show in AddOn Compartment"]="Mostrar en el compartimento de addons"},
        esMX={["%s · Sample only"]="%s · Solo muestra",["Countdown · %d"]="Cuenta regresiva · %d",["Match EllesmereUI font"]="Usar fuente de EllesmereUI",["Sample duel · abbreviated · no duel activity"]="Duelo de muestra · abreviado · sin actividad de duelo",["Show in AddOn Compartment"]="Mostrar en el compartimento de addons"},
        itIT={["%s · Sample only"]="%s · Solo esempio",["Countdown · %d"]="Conto alla rovescia · %d",["Match EllesmereUI font"]="Usa carattere EllesmereUI",["Sample duel · abbreviated · no duel activity"]="Duello di esempio · abbreviato · nessuna attività di duello",["Show in AddOn Compartment"]="Mostra nel compartimento addon"},
        ptBR={["%s · Sample only"]="%s · Apenas exemplo",["Countdown · %d"]="Contagem regressiva · %d",["Match EllesmereUI font"]="Usar fonte do EllesmereUI",["Sample duel · abbreviated · no duel activity"]="Duelo de exemplo · abreviado · sem atividade de duelo",["Show in AddOn Compartment"]="Mostrar no compartimento de addons"},
        koKR={["%s · Sample only"]="%s · 예시 전용",["Countdown · %d"]="카운트다운 · %d",["Match EllesmereUI font"]="EllesmereUI 글꼴 적용",["Sample duel · abbreviated · no duel activity"]="결투 예시 · 축약 · 실제 결투 활동 없음",["Show in AddOn Compartment"]="애드온 목록에 표시"},
        zhCN={["%s · Sample only"]="%s · 仅示例",["Countdown · %d"]="倒计时 · %d",["Match EllesmereUI font"]="匹配 EllesmereUI 字体",["Sample duel · abbreviated · no duel activity"]="示例决斗 · 简略 · 无实际决斗活动",["Show in AddOn Compartment"]="在插件列表中显示"},
        zhTW={["%s · Sample only"]="%s · 僅範例",["Countdown · %d"]="倒數 · %d",["Match EllesmereUI font"]="套用 EllesmereUI 字型",["Sample duel · abbreviated · no duel activity"]="範例決鬥 · 簡略 · 無實際決鬥活動",["Show in AddOn Compartment"]="在插件清單中顯示"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." options label: "..source)end
        local key="Countdown · %d"
        assert(T.Format(key,3)==string.format(values[key],3))
        key="%s · Sample only"
        assert(T.Format(key,"Sample")==string.format(values[key],"Sample"))
    end
    print("L04f1 Options and Studio labels: PASS (10 production catalogs)")
end

-- L04f2 Options and Studio descriptive text, preserving functional limits.
do
    local expected={
        deDE={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Erlaubt ausgewählten Kapitänen, Begegnungseinstellungen und Bereitschaft auszutauschen. Sendet oder akzeptiert keine Herausforderungen.",["Display-only conversion; estimates are unchanged."]="Nur Anzeigeumrechnung; Schätzungen bleiben unverändert.",["Enable the duel countdown first."]="Aktiviere zuerst den Duell-Countdown.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Zeige deinen aufgezeichneten Duellverlauf in spielinternen Spieler-Tooltips. Keine Netzwerkanfragen beim Überfahren.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Nutze den gewählten Blizzard-Lautstärkeregler. Ändert keine Blizzard-Toneinstellungen."},
        frFR={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Permet aux capitaines sélectionnés d'échanger la configuration du match et leur état de préparation. N'envoie ni n'accepte de défis.",["Display-only conversion; estimates are unchanged."]="Conversion d'affichage uniquement ; estimations inchangées.",["Enable the duel countdown first."]="Activez d'abord le compte à rebours du duel.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Affiche votre historique de duels enregistré dans les infobulles natives des joueurs. Aucune requête réseau au survol.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Utilise le curseur audio Blizzard sélectionné. Ne modifie aucun réglage sonore de Blizzard."},
        ruRU={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Позволяет выбранным капитанам обмениваться настройками матча и текущей готовностью. Не отправляет и не принимает вызовы.",["Display-only conversion; estimates are unchanged."]="Преобразование только для отображения; оценки не меняются.",["Enable the duel countdown first."]="Сначала включите отсчёт дуэли.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Показывает записанную историю дуэлей во встроенных подсказках игроков. При наведении нет сетевых запросов.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Использует выбранный ползунок звука Blizzard. Не меняет звуковые настройки Blizzard."},
        esES={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Permite a los capitanes seleccionados intercambiar la configuración del encuentro y su estado de preparación. No envía ni acepta desafíos.",["Display-only conversion; estimates are unchanged."]="Conversión solo visual; las estimaciones no cambian.",["Enable the duel countdown first."]="Activa primero la cuenta atrás del duelo.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Muestra tu historial de duelos registrado en las descripciones nativas de jugadores. No hay solicitudes de red al pasar el cursor.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Usa el control de audio de Blizzard seleccionado. No cambia ningún ajuste de sonido de Blizzard."},
        esMX={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Permite a los capitanes seleccionados intercambiar la configuración del encuentro y su estado de preparación. No envía ni acepta desafíos.",["Display-only conversion; estimates are unchanged."]="Conversión solo visual; las estimaciones no cambian.",["Enable the duel countdown first."]="Activa primero la cuenta regresiva del duelo.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Muestra tu historial de duelos registrado en las descripciones nativas de jugadores. No hay solicitudes de red al pasar el cursor.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Usa el control de audio de Blizzard seleccionado. No cambia ningún ajuste de sonido de Blizzard."},
        itIT={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Consente ai capitani selezionati di scambiarsi la configurazione dell'incontro e lo stato di prontezza. Non invia né accetta sfide.",["Display-only conversion; estimates are unchanged."]="Conversione solo visiva; le stime non cambiano.",["Enable the duel countdown first."]="Attiva prima il conto alla rovescia del duello.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Mostra la cronologia duelli registrata nelle descrizioni native dei giocatori. Nessuna richiesta di rete al passaggio del cursore.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Usa il cursore audio Blizzard selezionato. Non modifica alcuna impostazione audio Blizzard."},
        ptBR={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="Permite aos capitães selecionados trocar a configuração da partida e a prontidão atual. Não envia nem aceita desafios.",["Display-only conversion; estimates are unchanged."]="Conversão apenas visual; estimativas permanecem iguais.",["Enable the duel countdown first."]="Ative primeiro a contagem regressiva do duelo.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="Mostra seu histórico de duelos gravado nas dicas nativas dos jogadores. Sem requisições de rede ao passar o cursor.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="Use o controle de áudio da Blizzard selecionado. Não altera configurações de som da Blizzard."},
        koKR={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="선택한 팀장끼리 경기 설정과 현재 준비 상태를 교환합니다. 도전을 보내거나 수락하지 않습니다.",["Display-only conversion; estimates are unchanged."]="표시 단위만 변환하며 추정값은 변경되지 않습니다.",["Enable the duel countdown first."]="먼저 결투 카운트다운을 활성화하세요.",["Show your recorded duel history in native player tooltips. No network requests on hover."]="게임 기본 플레이어 툴팁에 기록된 결투 내역을 표시합니다. 마우스를 올려도 네트워크 요청을 보내지 않습니다.",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="선택한 블리자드 음량 슬라이더를 사용합니다. 블리자드 소리 설정은 변경하지 않습니다."},
        zhCN={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="允许选定队长交换比赛设置及当前准备状态。不会发送或接受挑战。",["Display-only conversion; estimates are unchanged."]="仅转换显示单位；估算值不变。",["Enable the duel countdown first."]="请先启用决斗倒计时。",["Show your recorded duel history in native player tooltips. No network requests on hover."]="在原生玩家提示中显示已记录决斗历史。悬停时不发送网络请求。",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="使用所选暴雪音量滑块。不更改任何暴雪声音设置。"},
        zhTW={["Allow selected captains to exchange match setup and current readiness. Does not accept or send challenges."]="允許選定隊長交換比賽設定及目前準備狀態。不會傳送或接受挑戰。",["Display-only conversion; estimates are unchanged."]="僅轉換顯示單位；估算值不變。",["Enable the duel countdown first."]="請先啟用決鬥倒數。",["Show your recorded duel history in native player tooltips. No network requests on hover."]="在原生玩家提示中顯示已記錄決鬥歷史。停留時不傳送網路請求。",["Use the selected Blizzard audio slider. Does not change any Blizzard sound settings."]="使用所選暴雪音量滑桿。不變更任何暴雪聲音設定。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." options description: "..source)end
    end
    print("L04f2 Options and Studio descriptions: PASS (10 production catalogs)")
end

-- L04g1 Duel HUD, boundary, countdown and result presentation.
do
    local expected={
        deDE={["Addon not detected (no reply)"]="Addon nicht erkannt (keine Antwort)",["Request sent to Blizzard; awaiting observation."]="Anfrage an Blizzard gesendet; warte auf Beobachtung.",["%+d Rating"]="%+d Wertung",["Duel duration: %02d:%02d"]="Duelldauer: %02d:%02d",["Locally observed result"]="Lokal beobachtetes Ergebnis",["PREVIEW  •  SAMPLE DATA"]="VORSCHAU  •  BEISPIELDATEN"},
        frFR={["Addon not detected (no reply)"]="Addon non détecté (aucune réponse)",["Request sent to Blizzard; awaiting observation."]="Demande envoyée à Blizzard ; en attente d'observation.",["%+d Rating"]="%+d de cote",["Duel duration: %02d:%02d"]="Durée du duel : %02d:%02d",["Locally observed result"]="Résultat observé localement",["PREVIEW  •  SAMPLE DATA"]="APERÇU  •  DONNÉES D'EXEMPLE"},
        ruRU={["Addon not detected (no reply)"]="Аддон не обнаружен (нет ответа)",["Request sent to Blizzard; awaiting observation."]="Запрос отправлен Blizzard; ожидание наблюдаемого события.",["%+d Rating"]="%+d рейтинга",["Duel duration: %02d:%02d"]="Длительность дуэли: %02d:%02d",["Locally observed result"]="Локально наблюдавшийся результат",["PREVIEW  •  SAMPLE DATA"]="ПРЕДПРОСМОТР  •  ПРИМЕР ДАННЫХ"},
        esES={["Addon not detected (no reply)"]="Addon no detectado (sin respuesta)",["Request sent to Blizzard; awaiting observation."]="Solicitud enviada a Blizzard; esperando observación.",["%+d Rating"]="%+d de índice",["Duel duration: %02d:%02d"]="Duración del duelo: %02d:%02d",["Locally observed result"]="Resultado observado localmente",["PREVIEW  •  SAMPLE DATA"]="VISTA PREVIA  •  DATOS DE MUESTRA"},
        esMX={["Addon not detected (no reply)"]="Addon no detectado (sin respuesta)",["Request sent to Blizzard; awaiting observation."]="Solicitud enviada a Blizzard; esperando observación.",["%+d Rating"]="%+d de índice",["Duel duration: %02d:%02d"]="Duración del duelo: %02d:%02d",["Locally observed result"]="Resultado observado localmente",["PREVIEW  •  SAMPLE DATA"]="VISTA PREVIA  •  DATOS DE MUESTRA"},
        itIT={["Addon not detected (no reply)"]="Addon non rilevato (nessuna risposta)",["Request sent to Blizzard; awaiting observation."]="Richiesta inviata a Blizzard; in attesa di osservazione.",["%+d Rating"]="%+d indice",["Duel duration: %02d:%02d"]="Durata duello: %02d:%02d",["Locally observed result"]="Risultato osservato localmente",["PREVIEW  •  SAMPLE DATA"]="ANTEPRIMA  •  DATI DI ESEMPIO"},
        ptBR={["Addon not detected (no reply)"]="Addon não detectado (sem resposta)",["Request sent to Blizzard; awaiting observation."]="Solicitação enviada à Blizzard; aguardando observação.",["%+d Rating"]="%+d de índice",["Duel duration: %02d:%02d"]="Duração do duelo: %02d:%02d",["Locally observed result"]="Resultado observado localmente",["PREVIEW  •  SAMPLE DATA"]="PRÉVIA  •  DADOS DE EXEMPLO"},
        koKR={["Addon not detected (no reply)"]="애드온 감지되지 않음(응답 없음)",["Request sent to Blizzard; awaiting observation."]="블리자드에 요청을 보냈습니다. 이벤트 관측 대기 중.",["%+d Rating"]="평점 %+d",["Duel duration: %02d:%02d"]="결투 시간: %02d:%02d",["Locally observed result"]="로컬에서 관측한 결과",["PREVIEW  •  SAMPLE DATA"]="미리보기  •  예시 데이터"},
        zhCN={["Addon not detected (no reply)"]="未检测到插件（无回复）",["Request sent to Blizzard; awaiting observation."]="已向暴雪发送请求；等待观测事件。",["%+d Rating"]="等级分 %+d",["Duel duration: %02d:%02d"]="决斗时长：%02d:%02d",["Locally observed result"]="本地观测结果",["PREVIEW  •  SAMPLE DATA"]="预览  •  示例数据"},
        zhTW={["Addon not detected (no reply)"]="未偵測到插件（無回覆）",["Request sent to Blizzard; awaiting observation."]="已向暴雪傳送請求；等待觀測事件。",["%+d Rating"]="積分 %+d",["Duel duration: %02d:%02d"]="決鬥時間：%02d:%02d",["Locally observed result"]="本機觀測結果",["PREVIEW  •  SAMPLE DATA"]="預覽  •  範例資料"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." combat UI: "..source)end
        for key,args in pairs({["Duel duration: %02d:%02d"]={2,5},["%+d Rating"]={-15}})do
            assert(T.Format(key,unpack(args))==string.format(values[key],unpack(args)))
        end
    end
    print("L04g1 Duel HUD and result presentation: PASS (10 production catalogs)")
end

-- L04g2 Notification and effect color presentation.
do
    local expected={
        deDE={["+%d rating • %d total"]="+%d Wertung • %d gesamt",["Rating was not changed."]="Wertung wurde nicht geändert.",["Sample notification — not a real release."]="Beispielbenachrichtigung — keine echte Veröffentlichung.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="Du hast %s. Zwei andere Nutzer melden eine neuere Version.\nSieh auf der offiziellen Veröffentlichungsseite nach.",["You've reached a %d-duel winning streak."]="Du hast eine Siegesserie von %d Duellen erreicht."},
        frFR={["+%d rating • %d total"]="+%d de cote • %d au total",["Rating was not changed."]="La cote n'a pas changé.",["Sample notification — not a real release."]="Exemple de notification — aucune véritable publication.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="Vous avez la version %s. Deux autres utilisateurs signalent une version plus récente.\nConsultez la page de publication officielle.",["You've reached a %d-duel winning streak."]="Vous avez atteint une série de %d victoires en duel."},
        ruRU={["+%d rating • %d total"]="+%d рейтинга • всего %d",["Rating was not changed."]="Рейтинг не изменился.",["Sample notification — not a real release."]="Пример уведомления — не настоящий выпуск.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="У вас версия %s. Два других пользователя сообщают о более новой версии.\nПроверьте официальную страницу выпусков.",["You've reached a %d-duel winning streak."]="Вы одержали %d побед подряд в дуэлях."},
        esES={["+%d rating • %d total"]="+%d de índice • %d en total",["Rating was not changed."]="El índice no ha cambiado.",["Sample notification — not a real release."]="Notificación de muestra — no es una versión real.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="Tienes la versión %s. Dos usuarios informan de una versión más reciente.\nConsulta la página oficial de publicaciones.",["You've reached a %d-duel winning streak."]="Has alcanzado una racha de %d victorias en duelos."},
        esMX={["+%d rating • %d total"]="+%d de índice • %d en total",["Rating was not changed."]="El índice no ha cambiado.",["Sample notification — not a real release."]="Notificación de muestra — no es una versión real.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="Tienes la versión %s. Dos usuarios informan de una versión más reciente.\nConsulta la página oficial de publicaciones.",["You've reached a %d-duel winning streak."]="Has alcanzado una racha de %d victorias en duelos."},
        itIT={["+%d rating • %d total"]="+%d indice • %d totali",["Rating was not changed."]="L'indice non è cambiato.",["Sample notification — not a real release."]="Notifica di esempio — non è una pubblicazione reale.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="Hai la versione %s. Due altri utenti segnalano una versione più recente.\nConsulta la pagina ufficiale delle pubblicazioni.",["You've reached a %d-duel winning streak."]="Hai raggiunto una serie di %d vittorie in duello."},
        ptBR={["+%d rating • %d total"]="+%d de índice • %d no total",["Rating was not changed."]="O índice não foi alterado.",["Sample notification — not a real release."]="Notificação de exemplo — não é um lançamento real.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="Você tem a versão %s. Dois outros usuários informam uma versão mais recente.\nConsulte a página oficial de lançamentos.",["You've reached a %d-duel winning streak."]="Você alcançou uma sequência de %d vitórias em duelos."},
        koKR={["+%d rating • %d total"]="평점 +%d • 총 %d",["Rating was not changed."]="평점이 변경되지 않았습니다.",["Sample notification — not a real release."]="알림 예시 — 실제 출시가 아닙니다.",["You have %s. Two peers report a newer version.\nCheck the official release page."]="현재 버전은 %s입니다. 다른 사용자 두 명이 새 버전을 보고했습니다.\n공식 릴리스 페이지를 확인하세요.",["You've reached a %d-duel winning streak."]="결투 %d연승을 달성했습니다."},
        zhCN={["+%d rating • %d total"]="等级分 +%d • 总计 %d",["Rating was not changed."]="等级分未改变。",["Sample notification — not a real release."]="示例通知 — 并非真实发布。",["You have %s. Two peers report a newer version.\nCheck the official release page."]="你的版本为 %s。两名其他用户报告了更新版本。\n请查看官方发布页面。",["You've reached a %d-duel winning streak."]="你已达成 %d 场决斗连胜。"},
        zhTW={["+%d rating • %d total"]="積分 +%d • 總計 %d",["Rating was not changed."]="積分未變更。",["Sample notification — not a real release."]="範例通知 — 並非真實發布。",["You have %s. Two peers report a newer version.\nCheck the official release page."]="你的版本為 %s。兩名其他使用者回報了更新版本。\n請查看官方發布頁面。",["You've reached a %d-duel winning streak."]="你已達成 %d 場決鬥連勝。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." notification: "..source)end
        local key="+%d rating • %d total"
        assert(T.Format(key,12,1012)==string.format(values[key],12,1012))
        key="You have %s. Two peers report a newer version.\nCheck the official release page."
        assert(T.Format(key,"1.0")==string.format(values[key],"1.0"))
    end
    print("L04g2 Notification and effect color presentation: PASS (10 production catalogs)")
end

-- L04h1 Community, diagnostic presentation and support privacy.
do
    local expected={
        deDE={["Checking addon health (%d/%d)..."]="Addon-Zustand wird geprüft (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="Nichts wird automatisch gesendet. Prüfe deinen Bericht vor dem Teilen.",["Technical details may contain private information. Review before copying."]="Technische Details können private Informationen enthalten. Vor dem Kopieren prüfen.",["No response does not mean the addon is missing."]="Keine Antwort bedeutet nicht, dass das Addon fehlt.",["Selected adjustment %d/%d — %s"]="Ausgewählte Anpassung %d/%d — %s"},
        frFR={["Checking addon health (%d/%d)..."]="Vérification de l'état de l'addon (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="Rien n'est envoyé automatiquement. Vérifiez votre rapport avant de le partager.",["Technical details may contain private information. Review before copying."]="Les détails techniques peuvent contenir des informations privées. Vérifiez-les avant de copier.",["No response does not mean the addon is missing."]="L'absence de réponse ne signifie pas que l'addon est absent.",["Selected adjustment %d/%d — %s"]="Ajustement sélectionné %d/%d — %s"},
        ruRU={["Checking addon health (%d/%d)..."]="Проверка состояния аддона (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="Ничего не отправляется автоматически. Проверьте отчёт перед отправкой.",["Technical details may contain private information. Review before copying."]="Технические подробности могут содержать личные сведения. Проверьте перед копированием.",["No response does not mean the addon is missing."]="Отсутствие ответа не означает, что аддон отсутствует.",["Selected adjustment %d/%d — %s"]="Выбранное изменение %d/%d — %s"},
        esES={["Checking addon health (%d/%d)..."]="Comprobando el estado del addon (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="No se envía nada automáticamente. Revisa el informe antes de compartirlo.",["Technical details may contain private information. Review before copying."]="Los detalles técnicos pueden contener información privada. Revisa antes de copiar.",["No response does not mean the addon is missing."]="La falta de respuesta no significa que el addon no esté instalado.",["Selected adjustment %d/%d — %s"]="Ajuste seleccionado %d/%d — %s"},
        esMX={["Checking addon health (%d/%d)..."]="Comprobando el estado del addon (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="No se envía nada automáticamente. Revisa el informe antes de compartirlo.",["Technical details may contain private information. Review before copying."]="Los detalles técnicos pueden contener información privada. Revisa antes de copiar.",["No response does not mean the addon is missing."]="La falta de respuesta no significa que el addon no esté instalado.",["Selected adjustment %d/%d — %s"]="Ajuste seleccionado %d/%d — %s"},
        itIT={["Checking addon health (%d/%d)..."]="Verifica dello stato dell'addon (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="Nulla viene inviato automaticamente. Controlla il rapporto prima di condividerlo.",["Technical details may contain private information. Review before copying."]="I dettagli tecnici possono contenere informazioni private. Controlla prima di copiare.",["No response does not mean the addon is missing."]="L'assenza di risposta non significa che l'addon manchi.",["Selected adjustment %d/%d — %s"]="Modifica selezionata %d/%d — %s"},
        ptBR={["Checking addon health (%d/%d)..."]="Verificando o estado do addon (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="Nada é enviado automaticamente. Revise o relatório antes de compartilhar.",["Technical details may contain private information. Review before copying."]="Os detalhes técnicos podem conter informações privadas. Revise antes de copiar.",["No response does not mean the addon is missing."]="A falta de resposta não significa que o addon esteja ausente.",["Selected adjustment %d/%d — %s"]="Ajuste selecionado %d/%d — %s"},
        koKR={["Checking addon health (%d/%d)..."]="애드온 상태 검사 중 (%d/%d)...",["Nothing is sent automatically. Review your report before sharing."]="자동으로 전송되는 정보는 없습니다. 공유 전에 보고서를 확인하세요.",["Technical details may contain private information. Review before copying."]="기술 세부 정보에 개인정보가 포함될 수 있습니다. 복사 전에 확인하세요.",["No response does not mean the addon is missing."]="응답이 없다고 해서 애드온이 없는 것은 아닙니다.",["Selected adjustment %d/%d — %s"]="선택한 조정 %d/%d — %s"},
        zhCN={["Checking addon health (%d/%d)..."]="正在检查插件状态（%d/%d）...",["Nothing is sent automatically. Review your report before sharing."]="不会自动发送任何内容。分享前请检查报告。",["Technical details may contain private information. Review before copying."]="技术详情可能包含私人信息。复制前请检查。",["No response does not mean the addon is missing."]="没有回复不代表未安装插件。",["Selected adjustment %d/%d — %s"]="已选调整 %d/%d — %s"},
        zhTW={["Checking addon health (%d/%d)..."]="正在檢查插件狀態（%d/%d）...",["Nothing is sent automatically. Review your report before sharing."]="不會自動傳送任何內容。分享前請檢查報告。",["Technical details may contain private information. Review before copying."]="技術詳情可能包含私人資訊。複製前請檢查。",["No response does not mean the addon is missing."]="沒有回覆不代表未安裝插件。",["Selected adjustment %d/%d — %s"]="已選調整 %d/%d — %s"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." support: "..source)end
        local key="Checking addon health (%d/%d)..."
        assert(T.Format(key,2,5)==string.format(values[key],2,5))
        key="Selected adjustment %d/%d — %s"
        assert(T.Format(key,1,3,"Test")==string.format(values[key],1,3,"Test"))
    end
    print("L04h1 Community and support presentation: PASS (10 production catalogs)")
end

-- L04h2 shared residual interface and system feedback.
do
    local expected={
        deDE={["Action no longer available"]="Aktion nicht mehr verfügbar",["Choose up to three favorites"]="Wähle bis zu drei Favoriten",["Duel HUD position and scale reset."]="Position und Größe des Duell-HUD zurückgesetzt.",["Clock unavailable."]="Uhrzeit nicht verfügbar.",["Competitive storage full"]="Wettkampfspeicher voll"},
        frFR={["Action no longer available"]="Action indisponible",["Choose up to three favorites"]="Choisissez jusqu'à trois favoris",["Duel HUD position and scale reset."]="Position et échelle du HUD de duel réinitialisées.",["Clock unavailable."]="Horloge indisponible.",["Competitive storage full"]="Stockage des données compétitives plein"},
        ruRU={["Action no longer available"]="Действие больше недоступно",["Choose up to three favorites"]="Выберите до трёх избранных",["Duel HUD position and scale reset."]="Положение и масштаб интерфейса дуэли сброшены.",["Clock unavailable."]="Время недоступно.",["Competitive storage full"]="Хранилище соревновательных данных заполнено"},
        esES={["Action no longer available"]="La acción ya no está disponible",["Choose up to three favorites"]="Elige hasta tres favoritos",["Duel HUD position and scale reset."]="Posición y escala del HUD de duelo restablecidas.",["Clock unavailable."]="Reloj no disponible.",["Competitive storage full"]="Almacenamiento competitivo lleno"},
        esMX={["Action no longer available"]="La acción ya no está disponible",["Choose up to three favorites"]="Elige hasta tres favoritos",["Duel HUD position and scale reset."]="Posición y escala del HUD de duelo restablecidas.",["Clock unavailable."]="Reloj no disponible.",["Competitive storage full"]="Almacenamiento competitivo lleno"},
        itIT={["Action no longer available"]="Azione non più disponibile",["Choose up to three favorites"]="Scegli fino a tre preferiti",["Duel HUD position and scale reset."]="Posizione e scala dell'HUD del duello ripristinate.",["Clock unavailable."]="Orologio non disponibile.",["Competitive storage full"]="Archivio competitivo pieno"},
        ptBR={["Action no longer available"]="Ação não está mais disponível",["Choose up to three favorites"]="Escolha até três favoritos",["Duel HUD position and scale reset."]="Posição e escala do HUD de duelo redefinidas.",["Clock unavailable."]="Relógio indisponível.",["Competitive storage full"]="Armazenamento competitivo cheio"},
        koKR={["Action no longer available"]="더 이상 사용할 수 없는 행동입니다",["Choose up to three favorites"]="즐겨찾기를 최대 3개 선택하세요",["Duel HUD position and scale reset."]="결투 HUD 위치와 크기가 초기화되었습니다.",["Clock unavailable."]="시간을 확인할 수 없습니다.",["Competitive storage full"]="경쟁전 저장 공간이 가득 찼습니다"},
        zhCN={["Action no longer available"]="操作已不可用",["Choose up to three favorites"]="最多选择三个收藏项",["Duel HUD position and scale reset."]="决斗 HUD 的位置和缩放已重置。",["Clock unavailable."]="时钟不可用。",["Competitive storage full"]="竞技数据存储已满"},
        zhTW={["Action no longer available"]="操作已無法使用",["Choose up to three favorites"]="最多選擇三個最愛項目",["Duel HUD position and scale reset."]="決鬥 HUD 的位置與縮放已重設。",["Clock unavailable."]="時鐘無法使用。",["Competitive storage full"]="競技資料儲存空間已滿"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." residual: "..source)end
    end
    print("L04h2 residual interface presentation: PASS (10 production catalogs)")
end

-- L04h3 achievements, career and recorded review presentation.
do
    local expected={
        deDE={["Reach the final with at least 16 checked-in players."]="Erreiche das Finale eines Turniers mit mindestens 16 eingecheckten Spielern.",["%s - Tournament progress does not award achievement points"]="%s – Turnierfortschritt gewährt keine Erfolgspunkte",["Tournament achievements unavailable until multiplayer verification"]="Turniererfolge bis zur Mehrspieler-Verifizierung nicht verfügbar",["%+.1fs vs previous %s"]="%+.1f Sek. gegenüber vorherigem %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Gesundheit bei der ersten erfassten Defensivfähigkeit\nVorheriges Duell Nr. %d: %.0f%% • Dieses Duell: %.0f%%\nUnterschiedliche Situationen können anderes Timing erfordern."},
        frFR={["Reach the final with at least 16 checked-in players."]="Atteignez la finale d'un tournoi comptant au moins 16 joueurs ayant confirmé leur présence.",["%s - Tournament progress does not award achievement points"]="%s – La progression en tournoi ne rapporte pas de points de hauts faits",["Tournament achievements unavailable until multiplayer verification"]="Hauts faits de tournoi indisponibles avant validation multijoueur",["%+.1fs vs previous %s"]="%+.1f s par rapport au précédent %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Santé lors de la première technique défensive enregistrée\nDuel précédent n°%d : %.0f%% • Ce duel : %.0f%%\nDes situations différentes peuvent nécessiter un timing différent."},
        ruRU={["Reach the final with at least 16 checked-in players."]="Выйдите в финал турнира, в котором не менее 16 игроков подтвердили участие.",["%s - Tournament progress does not award achievement points"]="%s — Турнирный прогресс не приносит очков достижений",["Tournament achievements unavailable until multiplayer verification"]="Турнирные достижения недоступны до проверки в многопользовательской игре",["%+.1fs vs previous %s"]="%+.1f с по сравнению с предыдущим %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Здоровье при первом записанном защитном действии\nПредыдущая дуэль №%d: %.0f%% • Эта дуэль: %.0f%%\nВ разных ситуациях могут требоваться разные моменты применения."},
        esES={["Reach the final with at least 16 checked-in players."]="Llega a la final de un torneo con al menos 16 jugadores que hayan confirmado su asistencia.",["%s - Tournament progress does not award achievement points"]="%s - El progreso en torneos no concede puntos de logro",["Tournament achievements unavailable until multiplayer verification"]="Logros de torneo no disponibles hasta la verificación multijugador",["%+.1fs vs previous %s"]="%+.1f s respecto al anterior %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Salud al usar la primera facultad defensiva registrada\nDuelo anterior n.º %d: %.0f%% • Este duelo: %.0f%%\nCada situación puede requerir un momento de uso diferente."},
        esMX={["Reach the final with at least 16 checked-in players."]="Llega a la final de un torneo con al menos 16 jugadores que hayan confirmado su asistencia.",["%s - Tournament progress does not award achievement points"]="%s - El progreso en torneos no concede puntos de logro",["Tournament achievements unavailable until multiplayer verification"]="Logros de torneo no disponibles hasta la verificación multijugador",["%+.1fs vs previous %s"]="%+.1f s respecto al anterior %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Salud al usar la primera facultad defensiva registrada\nDuelo anterior n.º %d: %.0f%% • Este duelo: %.0f%%\nCada situación puede requerir un momento de uso diferente."},
        itIT={["Reach the final with at least 16 checked-in players."]="Raggiungi la finale di un torneo con almeno 16 giocatori che hanno confermato la presenza.",["%s - Tournament progress does not award achievement points"]="%s - I progressi nei tornei non assegnano punti obiettivo",["Tournament achievements unavailable until multiplayer verification"]="Obiettivi dei tornei non disponibili fino alla verifica multigiocatore",["%+.1fs vs previous %s"]="%+.1f s rispetto al precedente %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Salute alla prima abilità difensiva registrata\nDuello precedente n. %d: %.0f%% • Questo duello: %.0f%%\nSituazioni diverse possono richiedere tempistiche diverse."},
        ptBR={["Reach the final with at least 16 checked-in players."]="Chegue à final de um torneio com pelo menos 16 jogadores que confirmaram presença.",["%s - Tournament progress does not award achievement points"]="%s - O progresso em torneios não concede pontos de conquista",["Tournament achievements unavailable until multiplayer verification"]="Conquistas de torneio indisponíveis até a verificação multijogador",["%+.1fs vs previous %s"]="%+.1f s em relação ao anterior %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="Vida na primeira habilidade defensiva registrada\nDuelo anterior nº %d: %.0f%% • Este duelo: %.0f%%\nSituações diferentes podem exigir momentos de uso diferentes."},
        koKR={["Reach the final with at least 16 checked-in players."]="참가 확인을 마친 플레이어가 16명 이상인 토너먼트에서 결승에 진출하세요.",["%s - Tournament progress does not award achievement points"]="%s - 토너먼트 진행으로는 업적 점수를 얻을 수 없습니다",["Tournament achievements unavailable until multiplayer verification"]="멀티플레이어 검증 전까지 토너먼트 업적을 사용할 수 없습니다",["%+.1fs vs previous %s"]="이전 대비 %+.1f초 (%s)",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="처음 기록된 방어 기술 사용 시 생명력\n이전 #%d: %.0f%% • 이번 결투: %.0f%%\n상황에 따라 적절한 사용 시점이 달라질 수 있습니다."},
        zhCN={["Reach the final with at least 16 checked-in players."]="在至少16名玩家完成签到的赛事中晋级决赛。",["%s - Tournament progress does not award achievement points"]="%s - 赛事进度不提供成就点数",["Tournament achievements unavailable until multiplayer verification"]="完成多人验证前，赛事成就不可用",["%+.1fs vs previous %s"]="%+.1f秒，相比上一次 %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="首次记录到防御技能时的生命值\n上一场 #%d：%.0f%% • 本场决斗：%.0f%%\n不同情况可能需要不同的使用时机。"},
        zhTW={["Reach the final with at least 16 checked-in players."]="在至少16名玩家完成報到的賽事中晉級決賽。",["%s - Tournament progress does not award achievement points"]="%s - 賽事進度不提供成就點數",["Tournament achievements unavailable until multiplayer verification"]="完成多人驗證前，賽事成就無法使用",["%+.1fs vs previous %s"]="%+.1f秒，相較上一次 %s",["Health at first recorded defensive\nPrevious #%d: %.0f%% • This duel: %.0f%%\nDifferent situations may require different timing."]="首次記錄到防禦技能時的生命力\n上一場 #%d：%.0f%% • 本場決鬥：%.0f%%\n不同情況可能需要不同的使用時機。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." achievement/career: "..source)end
        local key="%s - Tournament progress does not award achievement points"
        assert(T.Format(key,"Test")==string.format(values[key],"Test"))
    end
    print("L04h3 achievement and career presentation: PASS (10 production catalogs)")
end

-- L04h4 navigation and layout presentation.
do
    local expected={
        deDE={["Showing %d-%d of %d • scroll for more"]="%d–%d von %d • scrolle für weitere",["Save & Exit"]="Speichern & verlassen",["War Games — Retail only"]="Kriegsspiele – nur Retail",["Scale: %d%%"]="Skalierung: %d%%",["%d-%d of %d • Oldest to newest"]="%d–%d von %d • Älteste zuerst",["Track this objective inside the Duel Widget. Up to three objectives."]="Verfolge dieses Ziel im Duell-Widget. Bis zu drei Ziele."},
        frFR={["Showing %d-%d of %d • scroll for more"]="%d-%d sur %d • faites défiler pour en voir plus",["Save & Exit"]="Enregistrer et quitter",["War Games — Retail only"]="Jeux de guerre – Retail uniquement",["Scale: %d%%"]="Échelle : %d%%",["%d-%d of %d • Oldest to newest"]="%d-%d sur %d • Du plus ancien au plus récent",["Track this objective inside the Duel Widget. Up to three objectives."]="Suivez cet objectif dans le widget de duel. Jusqu'à trois objectifs."},
        ruRU={["Showing %d-%d of %d • scroll for more"]="Показаны %d–%d из %d • прокрутите для просмотра",["Save & Exit"]="Сохранить и выйти",["War Games — Retail only"]="Военные игры — только Retail",["Scale: %d%%"]="Масштаб: %d%%",["%d-%d of %d • Oldest to newest"]="%d–%d из %d • От старых к новым",["Track this objective inside the Duel Widget. Up to three objectives."]="Отслеживайте эту цель в виджете дуэли. До трёх целей."},
        esES={["Showing %d-%d of %d • scroll for more"]="Mostrando %d-%d de %d • desplázate para ver más",["Save & Exit"]="Guardar y salir",["War Games — Retail only"]="Juegos de guerra — solo Retail",["Scale: %d%%"]="Escala: %d%%",["%d-%d of %d • Oldest to newest"]="%d-%d de %d • Del más antiguo al más reciente",["Track this objective inside the Duel Widget. Up to three objectives."]="Sigue este objetivo en el widget de duelo. Hasta tres objetivos."},
        esMX={["Showing %d-%d of %d • scroll for more"]="Mostrando %d-%d de %d • desplázate para ver más",["Save & Exit"]="Guardar y salir",["War Games — Retail only"]="Juegos de guerra — solo Retail",["Scale: %d%%"]="Escala: %d%%",["%d-%d of %d • Oldest to newest"]="%d-%d de %d • Del más antiguo al más reciente",["Track this objective inside the Duel Widget. Up to three objectives."]="Sigue este objetivo en el widget de duelo. Hasta tres objetivos."},
        itIT={["Showing %d-%d of %d • scroll for more"]="Mostrati %d-%d di %d • scorri per altri risultati",["Save & Exit"]="Salva ed esci",["War Games — Retail only"]="Giochi di guerra — solo Retail",["Scale: %d%%"]="Scala: %d%%",["%d-%d of %d • Oldest to newest"]="%d-%d di %d • Dal meno recente al più recente",["Track this objective inside the Duel Widget. Up to three objectives."]="Segui questo obiettivo nel widget del duello. Fino a tre obiettivi."},
        ptBR={["Showing %d-%d of %d • scroll for more"]="Mostrando %d-%d de %d • role para ver mais",["Save & Exit"]="Salvar e sair",["War Games — Retail only"]="Jogos de Guerra — apenas Retail",["Scale: %d%%"]="Escala: %d%%",["%d-%d of %d • Oldest to newest"]="%d-%d de %d • Do mais antigo ao mais recente",["Track this objective inside the Duel Widget. Up to three objectives."]="Acompanhe este objetivo no widget de duelo. Até três objetivos."},
        koKR={["Showing %d-%d of %d • scroll for more"]="%d-%d / %d 표시 중 • 스크롤하여 더 보기",["Save & Exit"]="저장 후 종료",["War Games — Retail only"]="전쟁 게임 — 본 서버 전용",["Scale: %d%%"]="크기: %d%%",["%d-%d of %d • Oldest to newest"]="%d-%d / %d • 오래된 순",["Track this objective inside the Duel Widget. Up to three objectives."]="결투 위젯에서 이 목표를 추적하세요. 최대 3개의 목표를 표시할 수 있습니다."},
        zhCN={["Showing %d-%d of %d • scroll for more"]="显示第%d-%d项，共%d项 • 滚动查看更多",["Save & Exit"]="保存并退出",["War Games — Retail only"]="战争游戏 — 仅正式服",["Scale: %d%%"]="缩放：%d%%",["%d-%d of %d • Oldest to newest"]="第%d-%d项，共%d项 • 从旧到新",["Track this objective inside the Duel Widget. Up to three objectives."]="在决斗组件中追踪此目标。最多三个目标。"},
        zhTW={["Showing %d-%d of %d • scroll for more"]="顯示第%d-%d項，共%d項 • 捲動查看更多",["Save & Exit"]="儲存並離開",["War Games — Retail only"]="戰爭遊戲 — 僅正式服",["Scale: %d%%"]="縮放：%d%%",["%d-%d of %d • Oldest to newest"]="第%d-%d項，共%d項 • 由舊至新",["Track this objective inside the Duel Widget. Up to three objectives."]="在決鬥小工具中追蹤此目標。最多三個目標。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." navigation/layout: "..source)end
        local key="Scale: %d%%"
        assert(T.Format(key,100)==string.format(values[key],100))
        key="Showing %d-%d of %d • scroll for more"
        assert(T.Format(key,1,5,20)==string.format(values[key],1,5,20))
    end
    print("L04h4 navigation and layout presentation: PASS (10 production catalogs)")
end

-- L04h5 core War Games, commands and registration feedback.
do
    local expected={
        deDE={["This client does not provide the War Game challenge API."]="Dieser Client stellt keine API für Kriegsspiel-Herausforderungen bereit.",["Unknown command. Type /duels help for available commands."]="Unbekannter Befehl. Gib /duels help für verfügbare Befehle ein.",["Final result not validated."]="Endergebnis nicht bestätigt.",["Test registration is closed or full."]="Testanmeldung geschlossen oder voll.",["Enter plain text without links or control characters."]="Gib reinen Text ohne Links oder Steuerzeichen ein.",["%d px\n%d%% fade"]="%d px\n%d%% Transparenzverlauf"},
        frFR={["This client does not provide the War Game challenge API."]="Ce client ne fournit pas l'API de défi de jeu de guerre.",["Unknown command. Type /duels help for available commands."]="Commande inconnue. Saisissez /duels help pour les commandes disponibles.",["Final result not validated."]="Résultat final non validé.",["Test registration is closed or full."]="Inscriptions de test closes ou complètes.",["Enter plain text without links or control characters."]="Saisissez du texte brut sans liens ni caractères de contrôle.",["%d px\n%d%% fade"]="%d px\nFondu : %d%%"},
        ruRU={["This client does not provide the War Game challenge API."]="Этот клиент не предоставляет API вызовов на военные игры.",["Unknown command. Type /duels help for available commands."]="Неизвестная команда. Введите /duels help для списка команд.",["Final result not validated."]="Окончательный результат не подтверждён.",["Test registration is closed or full."]="Тестовая регистрация закрыта или заполнена.",["Enter plain text without links or control characters."]="Введите обычный текст без ссылок и управляющих символов.",["%d px\n%d%% fade"]="%d пикс.\nЗатухание: %d%%"},
        esES={["This client does not provide the War Game challenge API."]="Este cliente no ofrece la API de desafíos de juegos de guerra.",["Unknown command. Type /duels help for available commands."]="Comando desconocido. Escribe /duels help para ver los comandos disponibles.",["Final result not validated."]="Resultado final no validado.",["Test registration is closed or full."]="La inscripción de prueba está cerrada o completa.",["Enter plain text without links or control characters."]="Escribe texto sin enlaces ni caracteres de control.",["%d px\n%d%% fade"]="%d px\nDesvanecimiento: %d%%"},
        esMX={["This client does not provide the War Game challenge API."]="Este cliente no ofrece la API de desafíos de juegos de guerra.",["Unknown command. Type /duels help for available commands."]="Comando desconocido. Escribe /duels help para ver los comandos disponibles.",["Final result not validated."]="Resultado final no validado.",["Test registration is closed or full."]="La inscripción de prueba está cerrada o completa.",["Enter plain text without links or control characters."]="Escribe texto sin enlaces ni caracteres de control.",["%d px\n%d%% fade"]="%d px\nDesvanecimiento: %d%%"},
        itIT={["This client does not provide the War Game challenge API."]="Questo client non fornisce l'API delle sfide dei giochi di guerra.",["Unknown command. Type /duels help for available commands."]="Comando sconosciuto. Digita /duels help per i comandi disponibili.",["Final result not validated."]="Risultato finale non convalidato.",["Test registration is closed or full."]="Iscrizioni di prova chiuse o al completo.",["Enter plain text without links or control characters."]="Inserisci testo semplice senza collegamenti o caratteri di controllo.",["%d px\n%d%% fade"]="%d px\nDissolvenza: %d%%"},
        ptBR={["This client does not provide the War Game challenge API."]="Este cliente não fornece a API de desafios de Jogos de Guerra.",["Unknown command. Type /duels help for available commands."]="Comando desconhecido. Digite /duels help para ver os comandos disponíveis.",["Final result not validated."]="Resultado final não validado.",["Test registration is closed or full."]="As inscrições de teste estão encerradas ou lotadas.",["Enter plain text without links or control characters."]="Insira texto simples sem links ou caracteres de controle.",["%d px\n%d%% fade"]="%d px\nDesvanecimento: %d%%"},
        koKR={["This client does not provide the War Game challenge API."]="이 클라이언트는 전쟁 게임 도전 API를 제공하지 않습니다.",["Unknown command. Type /duels help for available commands."]="알 수 없는 명령어입니다. /duels help로 사용 가능한 명령어를 확인하세요.",["Final result not validated."]="최종 결과가 검증되지 않았습니다.",["Test registration is closed or full."]="테스트 등록이 마감되었거나 정원이 찼습니다.",["Enter plain text without links or control characters."]="링크나 제어 문자 없이 일반 텍스트를 입력하세요.",["%d px\n%d%% fade"]="%d픽셀\n페이드 %d%%"},
        zhCN={["This client does not provide the War Game challenge API."]="此客户端不提供战争游戏挑战 API。",["Unknown command. Type /duels help for available commands."]="未知命令。输入 /duels help 查看可用命令。",["Final result not validated."]="最终结果未通过验证。",["Test registration is closed or full."]="测试报名已截止或已满。",["Enter plain text without links or control characters."]="请输入不含链接或控制字符的纯文本。",["%d px\n%d%% fade"]="%d 像素\n%d%% 渐隐"},
        zhTW={["This client does not provide the War Game challenge API."]="此用戶端不提供戰爭遊戲挑戰 API。",["Unknown command. Type /duels help for available commands."]="未知指令。輸入 /duels help 查看可用指令。",["Final result not validated."]="最終結果未經驗證。",["Test registration is closed or full."]="測試報名已截止或已額滿。",["Enter plain text without links or control characters."]="請輸入不含連結或控制字元的純文字。",["%d px\n%d%% fade"]="%d 像素\n%d%% 淡出"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." core feedback: "..source)end
        local key="%d px\n%d%% fade"
        assert(T.Format(key,12,50)==string.format(values[key],12,50))
    end
    print("L04h5 core feedback presentation: PASS (10 production catalogs)")
end

-- L04h6 tournament session feedback.
do
    local expected={
        deDE={["Assignment saved, but detector unavailable. Organizer review required."]="Zuweisung gespeichert, aber Duellerkennung nicht verfügbar. Der Veranstalter muss dies prüfen.",["No observed result to send."]="Kein beobachtetes Ergebnis zum Senden.",["Tournament gate enabled; no network action attempted."]="Turniersperre aktiv; keine Netzwerkaktion versucht.",["Tournament history is full. Existing results are preserved."]="Turnierverlauf voll. Bestehende Ergebnisse bleiben erhalten.",["Saved result pending: group with the organizer and retry."]="Gespeichertes Ergebnis ausstehend: bilde eine Gruppe mit dem Veranstalter und versuche es erneut."},
        frFR={["Assignment saved, but detector unavailable. Organizer review required."]="Attribution enregistrée, mais détecteur indisponible. Vérification par l'organisateur requise.",["No observed result to send."]="Aucun résultat observé à envoyer.",["Tournament gate enabled; no network action attempted."]="Verrou de tournoi actif ; aucune action réseau tentée.",["Tournament history is full. Existing results are preserved."]="Historique des tournois plein. Les résultats existants sont conservés.",["Saved result pending: group with the organizer and retry."]="Résultat enregistré en attente : rejoignez le groupe de l'organisateur et réessayez."},
        ruRU={["Assignment saved, but detector unavailable. Organizer review required."]="Назначение сохранено, но детектор недоступен. Требуется проверка организатором.",["No observed result to send."]="Нет наблюдавшегося результата для отправки.",["Tournament gate enabled; no network action attempted."]="Ограничение турнира включено; сетевые действия не предпринимались.",["Tournament history is full. Existing results are preserved."]="История турниров заполнена. Существующие результаты сохранены.",["Saved result pending: group with the organizer and retry."]="Сохранённый результат ожидает обработки: вступите в группу организатора и повторите попытку."},
        esES={["Assignment saved, but detector unavailable. Organizer review required."]="Asignación guardada, pero el detector no está disponible. Se requiere revisión del organizador.",["No observed result to send."]="No hay resultado observado que enviar.",["Tournament gate enabled; no network action attempted."]="Bloqueo de torneo activado; no se intentó ninguna acción de red.",["Tournament history is full. Existing results are preserved."]="El historial de torneos está lleno. Se conservan los resultados existentes.",["Saved result pending: group with the organizer and retry."]="Resultado guardado pendiente: forma un grupo con el organizador y vuelve a intentarlo."},
        esMX={["Assignment saved, but detector unavailable. Organizer review required."]="Asignación guardada, pero el detector no está disponible. Se requiere revisión del organizador.",["No observed result to send."]="No hay resultado observado que enviar.",["Tournament gate enabled; no network action attempted."]="Bloqueo de torneo activado; no se intentó ninguna acción de red.",["Tournament history is full. Existing results are preserved."]="El historial de torneos está lleno. Se conservan los resultados existentes.",["Saved result pending: group with the organizer and retry."]="Resultado guardado pendiente: forma un grupo con el organizador y vuelve a intentarlo."},
        itIT={["Assignment saved, but detector unavailable. Organizer review required."]="Assegnazione salvata, ma rilevatore non disponibile. È necessaria una verifica dell'organizzatore.",["No observed result to send."]="Nessun risultato osservato da inviare.",["Tournament gate enabled; no network action attempted."]="Blocco del torneo attivo; nessuna azione di rete tentata.",["Tournament history is full. Existing results are preserved."]="La cronologia dei tornei è piena. I risultati esistenti vengono conservati.",["Saved result pending: group with the organizer and retry."]="Risultato salvato in sospeso: entra in gruppo con l'organizzatore e riprova."},
        ptBR={["Assignment saved, but detector unavailable. Organizer review required."]="Atribuição salva, mas detector indisponível. O organizador precisa revisar.",["No observed result to send."]="Nenhum resultado observado para enviar.",["Tournament gate enabled; no network action attempted."]="Bloqueio do torneio ativado; nenhuma ação de rede foi tentada.",["Tournament history is full. Existing results are preserved."]="O histórico de torneios está cheio. Os resultados existentes são preservados.",["Saved result pending: group with the organizer and retry."]="Resultado salvo pendente: forme um grupo com o organizador e tente novamente."},
        koKR={["Assignment saved, but detector unavailable. Organizer review required."]="배정을 저장했지만 감지기를 사용할 수 없습니다. 주최자의 검토가 필요합니다.",["No observed result to send."]="전송할 관찰 결과가 없습니다.",["Tournament gate enabled; no network action attempted."]="토너먼트 제한이 활성화되었습니다. 네트워크 동작을 시도하지 않았습니다.",["Tournament history is full. Existing results are preserved."]="토너먼트 기록이 가득 찼습니다. 기존 결과는 보존됩니다.",["Saved result pending: group with the organizer and retry."]="저장된 결과가 대기 중입니다. 주최자와 파티를 맺고 다시 시도하세요."},
        zhCN={["Assignment saved, but detector unavailable. Organizer review required."]="已保存分配，但检测器不可用。需要组织者核查。",["No observed result to send."]="没有可发送的观察结果。",["Tournament gate enabled; no network action attempted."]="赛事限制已启用；未尝试网络操作。",["Tournament history is full. Existing results are preserved."]="赛事历史已满。现有结果将保留。",["Saved result pending: group with the organizer and retry."]="已保存的结果待处理：请与组织者组队后重试。"},
        zhTW={["Assignment saved, but detector unavailable. Organizer review required."]="已儲存分配，但偵測器無法使用。需要主辦者核查。",["No observed result to send."]="沒有可傳送的觀察結果。",["Tournament gate enabled; no network action attempted."]="賽事限制已啟用；未嘗試網路操作。",["Tournament history is full. Existing results are preserved."]="賽事歷史已滿。現有結果將保留。",["Saved result pending: group with the organizer and retry."]="已儲存的結果待處理：請與主辦者組隊後重試。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." tournament sync feedback: "..source)end
    end
    print("L04h6 tournament sync feedback: PASS (10 production catalogs)")
end

-- L04h7 combat metrics and history presentation.
do
    local expected={
        deDE={["Damage per second: %s • observed combat duration %.1fs"]="Schaden pro Sekunde: %s • beobachtete Kampfdauer %.1f Sek.",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Vergleiche Beobachtungen, keine Bewertungen des Könnens. Unterschiedliche Dauer und Aufzeichnungsabdeckung beeinflussen die Anzahl.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d ersetzt  |  %d geändert  |  %d verschoben  |  %d unverändert  |  %d unbekannt",["Health was not recorded or readable in either duel. No health curve is inferred."]="Gesundheit wurde in keinem der beiden Duelle aufgezeichnet oder war nicht lesbar. Es wird keine Gesundheitskurve abgeleitet.",["Class only; opponent specializations not recorded."]="Nur Klasse; Gegnerspezialisierungen wurden nicht aufgezeichnet.",["%d offensive activations across %s."]="%d offensive Aktivierungen über %s."},
        frFR={["Damage per second: %s • observed combat duration %.1fs"]="Dégâts par seconde : %s • durée de combat observée %.1f s",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Comparez les observations, pas les niveaux de compétence. La durée et la couverture des enregistrements influencent les nombres.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d remplacés  |  %d modifiés  |  %d déplacés  |  %d inchangés  |  %d inconnus",["Health was not recorded or readable in either duel. No health curve is inferred."]="La santé n'a été ni enregistrée ni lisible dans aucun des deux duels. Aucune courbe de santé n'est déduite.",["Class only; opponent specializations not recorded."]="Classe uniquement ; les spécialisations adverses ne sont pas enregistrées.",["%d offensive activations across %s."]="%d activations offensives sur %s."},
        ruRU={["Damage per second: %s • observed combat duration %.1fs"]="Урон в секунду: %s • наблюдаемая длительность боя %.1f с",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Сравнивайте наблюдения, а не оценки мастерства. Разная длительность и полнота записи влияют на количество событий.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d заменено  |  %d изменено  |  %d перемещено  |  %d без изменений  |  %d неизвестно",["Health was not recorded or readable in either duel. No health curve is inferred."]="Ни в одной из двух дуэлей здоровье не было записано или доступно для чтения. Кривая здоровья не восстанавливается.",["Class only; opponent specializations not recorded."]="Только класс; специализации соперников не записаны.",["%d offensive activations across %s."]="Атакующих активаций: %d за %s."},
        esES={["Damage per second: %s • observed combat duration %.1fs"]="Daño por segundo: %s • duración observada del combate %.1f s",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Compara observaciones, no notas de habilidad. La duración y la cobertura del registro afectan los recuentos.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d reemplazados  |  %d modificados  |  %d movidos  |  %d sin cambios  |  %d desconocidos",["Health was not recorded or readable in either duel. No health curve is inferred."]="La salud no se registró o no se pudo leer en ninguno de los dos duelos. No se infiere ninguna curva de salud.",["Class only; opponent specializations not recorded."]="Solo clase; no se registraron las especializaciones del oponente.",["%d offensive activations across %s."]="%d activaciones ofensivas a lo largo de %s."},
        esMX={["Damage per second: %s • observed combat duration %.1fs"]="Daño por segundo: %s • duración observada del combate %.1f s",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Compara observaciones, no notas de habilidad. La duración y la cobertura del registro afectan los recuentos.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d reemplazados  |  %d modificados  |  %d movidos  |  %d sin cambios  |  %d desconocidos",["Health was not recorded or readable in either duel. No health curve is inferred."]="La salud no se registró o no se pudo leer en ninguno de los dos duelos. No se infiere ninguna curva de salud.",["Class only; opponent specializations not recorded."]="Solo clase; no se registraron las especializaciones del oponente.",["%d offensive activations across %s."]="%d activaciones ofensivas a lo largo de %s."},
        itIT={["Damage per second: %s • observed combat duration %.1fs"]="Danni al secondo: %s • durata osservata del combattimento %.1f s",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Confronta le osservazioni, non i giudizi sull'abilità. Durata e copertura delle registrazioni diverse influiscono sui conteggi.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d sostituiti  |  %d modificati  |  %d spostati  |  %d invariati  |  %d sconosciuti",["Health was not recorded or readable in either duel. No health curve is inferred."]="La salute non è stata registrata o leggibile in nessuno dei due duelli. Non viene dedotta alcuna curva della salute.",["Class only; opponent specializations not recorded."]="Solo classe; le specializzazioni avversarie non sono registrate.",["%d offensive activations across %s."]="%d attivazioni offensive nell'arco di %s."},
        ptBR={["Damage per second: %s • observed combat duration %.1fs"]="Dano por segundo: %s • duração observada do combate %.1f s",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="Compare observações, não notas de habilidade. Durações e cobertura diferentes afetam as contagens.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d substituídos  |  %d modificados  |  %d movidos  |  %d inalterados  |  %d desconhecidos",["Health was not recorded or readable in either duel. No health curve is inferred."]="A vida não foi registrada ou legível em nenhum dos dois duelos. Nenhuma curva de vida é inferida.",["Class only; opponent specializations not recorded."]="Apenas classe; especializações dos adversários não foram registradas.",["%d offensive activations across %s."]="%d ativações ofensivas ao longo de %s."},
        koKR={["Damage per second: %s • observed combat duration %.1fs"]="초당 피해량: %s • 관찰된 전투 시간 %.1f초",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="실력 점수가 아니라 관찰 내용을 비교하세요. 결투 시간과 기록 범위 차이가 횟수에 영향을 줍니다.",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="교체 %d  |  변경 %d  |  이동 %d  |  유지 %d  |  미확인 %d",["Health was not recorded or readable in either duel. No health curve is inferred."]="두 결투 모두 생명력 기록이 없거나 읽을 수 없었습니다. 생명력 곡선을 추정하지 않습니다.",["Class only; opponent specializations not recorded."]="직업만 표시합니다. 상대의 전문화는 기록되지 않았습니다.",["%d offensive activations across %s."]="공격 기술 활성화 %d회 (%s 구간)."},
        zhCN={["Damage per second: %s • observed combat duration %.1fs"]="每秒伤害：%s • 观察到的战斗时长 %.1f秒",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="比较观察结果，而非技术评分。时长与记录覆盖范围的差异会影响计数。",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d项替换  |  %d项修改  |  %d项移动  |  %d项不变  |  %d项未知",["Health was not recorded or readable in either duel. No health curve is inferred."]="两场决斗均未记录或无法读取生命值。不推断生命值曲线。",["Class only; opponent specializations not recorded."]="仅职业；未记录对手专精。",["%d offensive activations across %s."]="%d次进攻激活，范围：%s。"},
        zhTW={["Damage per second: %s • observed combat duration %.1fs"]="每秒傷害：%s • 觀察到的戰鬥時間 %.1f秒",["Compare observations, not skill grades. Different lengths and recording coverage affect counts."]="比較觀察結果，而非技巧評分。時間與記錄涵蓋範圍的差異會影響計數。",["%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"]="%d項替換  |  %d項修改  |  %d項移動  |  %d項不變  |  %d項未知",["Health was not recorded or readable in either duel. No health curve is inferred."]="兩場決鬥均未記錄或無法讀取生命力。不推斷生命力曲線。",["Class only; opponent specializations not recorded."]="僅職業；未記錄對手專精。",["%d offensive activations across %s."]="%d次進攻啟用，範圍：%s。"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." combat evidence: "..source)end
        local key="Damage per second: %s • observed combat duration %.1fs"
        assert(T.Format(key,"100",12.5)==string.format(values[key],"100",12.5))
        key="%d replaced  |  %d modified  |  %d moved  |  %d unchanged  |  %d unknown"
        assert(T.Format(key,1,2,3,4,5)==string.format(values[key],1,2,3,4,5))
    end
    print("L04h7 combat evidence and history presentation: PASS (10 production catalogs)")
end

-- L04h8 patch notes and duel narrative presentation.
do
    local expected={
        deDE={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Fiktives Testupdate",["Fictional demo patch notes. Select to read this version."]="Fiktive Demo-Patchnotes. Wähle diese Version zum Lesen aus.",["You recorded %d consecutive victories against this opponent."]="Du hast %d Siege in Folge gegen diesen Gegner aufgezeichnet.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="Dein aufgezeichneter Gesundheitswert erreichte %s und stieg vor dem Sieg auf %.0f%%.",["Local time: %s\nRegistration closes: %s"]="Ortszeit: %s\nAnmeldeschluss: %s",["Cast interrupted near duel end (cause unknown)"]="Zaubervorgang nahe Duellende unterbrochen (Ursache unbekannt)"},
        frFR={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Mise à jour de test fictive",["Fictional demo patch notes. Select to read this version."]="Notes de démonstration fictives. Sélectionnez pour lire cette version.",["You recorded %d consecutive victories against this opponent."]="Vous avez enregistré %d victoires consécutives contre cet adversaire.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="Votre santé enregistrée a atteint %s, puis est remontée à %.0f%% avant la victoire.",["Local time: %s\nRegistration closes: %s"]="Heure locale : %s\nClôture des inscriptions : %s",["Cast interrupted near duel end (cause unknown)"]="Incantation interrompue près de la fin du duel (cause inconnue)"},
        ruRU={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Вымышленное тестовое обновление",["Fictional demo patch notes. Select to read this version."]="Вымышленное демонстрационное описание обновления. Выберите версию для чтения.",["You recorded %d consecutive victories against this opponent."]="Вы записали %d побед подряд над этим соперником.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="Записанное здоровье достигло %s, затем поднялось до %.0f%% перед победой.",["Local time: %s\nRegistration closes: %s"]="Местное время: %s\nОкончание регистрации: %s",["Cast interrupted near duel end (cause unknown)"]="Произнесение прервано ближе к концу дуэли (причина неизвестна)"},
        esES={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Actualización de prueba ficticia",["Fictional demo patch notes. Select to read this version."]="Notas del parche de demostración ficticias. Selecciona para leer esta versión.",["You recorded %d consecutive victories against this opponent."]="Registraste %d victorias consecutivas contra este oponente.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="Tu salud registrada llegó a %s y luego subió a %.0f%% antes de la victoria.",["Local time: %s\nRegistration closes: %s"]="Hora local: %s\nCierre de inscripción: %s",["Cast interrupted near duel end (cause unknown)"]="Lanzamiento interrumpido cerca del final del duelo (causa desconocida)"},
        esMX={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Actualización de prueba ficticia",["Fictional demo patch notes. Select to read this version."]="Notas del parche de demostración ficticias. Selecciona para leer esta versión.",["You recorded %d consecutive victories against this opponent."]="Registraste %d victorias consecutivas contra este oponente.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="Tu salud registrada llegó a %s y luego subió a %.0f%% antes de la victoria.",["Local time: %s\nRegistration closes: %s"]="Hora local: %s\nCierre de inscripción: %s",["Cast interrupted near duel end (cause unknown)"]="Lanzamiento interrumpido cerca del final del duelo (causa desconocida)"},
        itIT={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Aggiornamento di prova fittizio",["Fictional demo patch notes. Select to read this version."]="Note di aggiornamento dimostrative fittizie. Seleziona per leggere questa versione.",["You recorded %d consecutive victories against this opponent."]="Hai registrato %d vittorie consecutive contro questo avversario.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="La tua salute registrata è arrivata a %s, poi è salita a %.0f%% prima della vittoria.",["Local time: %s\nRegistration closes: %s"]="Ora locale: %s\nChiusura iscrizioni: %s",["Cast interrupted near duel end (cause unknown)"]="Lancio interrotto verso la fine del duello (causa sconosciuta)"},
        ptBR={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  Atualização de teste fictícia",["Fictional demo patch notes. Select to read this version."]="Notas de atualização demonstrativas fictícias. Selecione para ler esta versão.",["You recorded %d consecutive victories against this opponent."]="Você registrou %d vitórias consecutivas contra este adversário.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="Sua vida registrada chegou a %s e depois subiu para %.0f%% antes da vitória.",["Local time: %s\nRegistration closes: %s"]="Hora local: %s\nEncerramento das inscrições: %s",["Cast interrupted near duel end (cause unknown)"]="Lançamento interrompido perto do fim do duelo (causa desconhecida)"},
        koKR={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  가상 테스트 업데이트",["Fictional demo patch notes. Select to read this version."]="가상의 데모 패치 노트입니다. 선택하여 이 버전을 읽으세요.",["You recorded %d consecutive victories against this opponent."]="이 상대에게 %d연승을 기록했습니다.",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="기록된 생명력이 %s에 도달한 뒤 승리 전 %.0f%%까지 회복되었습니다.",["Local time: %s\nRegistration closes: %s"]="현지 시간: %s\n등록 마감: %s",["Cast interrupted near duel end (cause unknown)"]="결투 종료 직전 시전 중단 (원인 불명)"},
        zhCN={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  虚构测试更新",["Fictional demo patch notes. Select to read this version."]="虚构演示更新说明。选择以阅读此版本。",["You recorded %d consecutive victories against this opponent."]="你对该对手取得了%d场已记录的连胜。",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="记录的生命值达到%s，随后在获胜前回升至%.0f%%。",["Local time: %s\nRegistration closes: %s"]="当地时间：%s\n报名截止：%s",["Cast interrupted near duel end (cause unknown)"]="决斗临近结束时施法中断（原因未知）"},
        zhTW={["%s  •  %s  •  Fictional test update"]="%s  •  %s  •  虛構測試更新",["Fictional demo patch notes. Select to read this version."]="虛構展示更新說明。選取以閱讀此版本。",["You recorded %d consecutive victories against this opponent."]="你對該對手取得了%d場已記錄的連勝。",["Your recorded health reached %s, then rose to %.0f%% before the victory."]="記錄的生命力達到%s，隨後在獲勝前回升至%.0f%%。",["Local time: %s\nRegistration closes: %s"]="當地時間：%s\n報名截止：%s",["Cast interrupted near duel end (cause unknown)"]="決鬥接近結束時施法中斷（原因未知）"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." narrative: "..source)end
        local key="Your recorded health reached %s, then rose to %.0f%% before the victory."
        assert(T.Format(key,"10%",75)==string.format(values[key],"10%",75))
        key="Local time: %s\nRegistration closes: %s"
        assert(T.Format(key,"10:00","12:00")==string.format(values[key],"10:00","12:00"))
    end
    print("L04h8 patch notes and narrative presentation: PASS (10 production catalogs)")
end

-- L04h9 residual catalog and date pattern coverage.
do
    local expected={
        deDE={["Competitive data unavailable. No rating change."]="Wettkampfdaten nicht verfügbar. Keine Wertungsänderung.",["%d Achievement Points\nRarity: %s"]="%d Erfolgspunkte\nSeltenheit: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Lokaler Testteilnehmer. Wettkampfwertung, Kampfverlauf und Statistiken sind nicht verfügbar. Es werden keine echten Spielerdaten erstellt oder geändert.",["%b %d, %Y"]="%d. %b %Y",["%d %b %Y %H:%M"]="%d. %b %Y %H:%M"},
        frFR={["Competitive data unavailable. No rating change."]="Données compétitives indisponibles. Aucun changement de cote.",["%d Achievement Points\nRarity: %s"]="%d points de hauts faits\nRareté : %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Participant de test local. Cote compétitive, historique des matchs et statistiques indisponibles. Aucune donnée réelle de joueur n'est créée ou modifiée.",["%b %d, %Y"]="%d %b %Y",["%d %b %Y %H:%M"]="%d %b %Y %H:%M"},
        ruRU={["Competitive data unavailable. No rating change."]="Соревновательные данные недоступны. Рейтинг не изменён.",["%d Achievement Points\nRarity: %s"]="Очков достижений: %d\nРедкость: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Локальный тестовый участник. Соревновательный рейтинг, история матчей и статистика недоступны. Реальные данные игроков не создаются и не изменяются.",["%b %d, %Y"]="%d %b %Y",["%d %b %Y %H:%M"]="%d %b %Y %H:%M"},
        esES={["Competitive data unavailable. No rating change."]="Datos competitivos no disponibles. Sin cambio de puntuación.",["%d Achievement Points\nRarity: %s"]="%d puntos de logro\nRareza: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Participante de prueba local. La puntuación competitiva, el historial y las estadísticas no están disponibles. No se crean ni modifican datos reales de jugadores.",["%b %d, %Y"]="%d %b %Y",["%d %b %Y %H:%M"]="%d %b %Y %H:%M"},
        esMX={["Competitive data unavailable. No rating change."]="Datos competitivos no disponibles. Sin cambio de puntuación.",["%d Achievement Points\nRarity: %s"]="%d puntos de logro\nRareza: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Participante de prueba local. La puntuación competitiva, el historial y las estadísticas no están disponibles. No se crean ni modifican datos reales de jugadores.",["%b %d, %Y"]="%d %b %Y",["%d %b %Y %H:%M"]="%d %b %Y %H:%M"},
        itIT={["Competitive data unavailable. No rating change."]="Dati competitivi non disponibili. Nessuna variazione del punteggio.",["%d Achievement Points\nRarity: %s"]="%d punti obiettivo\nRarità: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Partecipante di test locale. Punteggio competitivo, cronologia degli incontri e statistiche non sono disponibili. Nessun dato reale dei giocatori viene creato o modificato.",["%b %d, %Y"]="%d %b %Y",["%d %b %Y %H:%M"]="%d %b %Y %H:%M"},
        ptBR={["Competitive data unavailable. No rating change."]="Dados competitivos indisponíveis. Sem alteração de ranque.",["%d Achievement Points\nRarity: %s"]="%d pontos de conquista\nRaridade: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="Participante de teste local. Ranque competitivo, histórico de partidas e estatísticas não estão disponíveis. Nenhum dado real de jogador é criado ou alterado.",["%b %d, %Y"]="%d %b %Y",["%d %b %Y %H:%M"]="%d %b %Y %H:%M"},
        koKR={["Competitive data unavailable. No rating change."]="경쟁전 데이터를 사용할 수 없습니다. 평점 변동 없음.",["%d Achievement Points\nRarity: %s"]="업적 점수 %d\n희귀도: %s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="로컬 테스트 참가자입니다. 경쟁전 평점, 경기 기록 및 통계는 제공되지 않습니다. 실제 플레이어 데이터는 생성하거나 수정하지 않습니다.",["%b %d, %Y"]="%Y년 %b %d일",["%d %b %Y %H:%M"]="%Y년 %b %d일 %H:%M"},
        zhCN={["Competitive data unavailable. No rating change."]="竞技数据不可用。评级不变。",["%d Achievement Points\nRarity: %s"]="%d成就点数\n稀有度：%s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="本地测试参赛者。竞技评级、比赛历史和统计不可用。不会创建或修改真实玩家数据。",["%b %d, %Y"]="%Y年%b%d日",["%d %b %Y %H:%M"]="%Y年%b%d日 %H:%M"},
        zhTW={["Competitive data unavailable. No rating change."]="競技資料無法取得。積分不變。",["%d Achievement Points\nRarity: %s"]="%d成就點數\n稀有度：%s",["Local test participant. Competitive rating, match history and statistics are not available. No real player data is created or modified."]="本機測試參賽者。競技積分、對局歷史及統計無法使用。不會建立或修改真實玩家資料。",["%b %d, %Y"]="%Y年%b%d日",["%d %b %Y %H:%M"]="%Y年%b%d日 %H:%M"},
    }
    for language,values in pairs(expected)do
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." residual: "..source)end
        local key="%d Achievement Points\nRarity: %s"
        assert(T.Format(key,10,"Test")==string.format(values[key],10,"Test"))
        local observed={}
        local function formatter(pattern,epoch)
            assert(epoch==123); observed[#observed+1]=pattern
            return ({["!%d %b %Y %H:%M"]="08 Dec 2026 17:00",["!%d"]="08",["!%m"]="12",["!%Y"]="2026",["!%H"]="17",["!%M"]="00"})[pattern]
        end
        local actual=T.Date("!%d %b %Y %H:%M",123,formatter)
        local expectedDate=values["%d %b %Y %H:%M"]:gsub("%%([YymdbHM])",function(token)return ({d="08",b=T.Text("Dec"),Y="2026",H="17",M="00"})[token]end)
        assert(actual==expectedDate,language.." date rendering")
        for _,pattern in ipairs(observed)do assert(pattern:sub(1,1)=="!",language.." UTC preserved")end
    end
    print("L04h9 residual catalog and dates: PASS (10 production catalogs)")
end

-- L04h10 final authored catalog inventory parity, separate from runtime coverage.
do
    local expected={
        deDE={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="Gewertete Duelle können deine Wertung beeinflussen. Beide Spieler müssen zustimmen und das Ergebnis muss bestätigt sein.",["Outcome not established. No rating change."]="Ergebnis nicht festgestellt. Keine Wertungsänderung.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Turnier: %s\nStufe: %s\nStatus: %s\nKlasse: Nicht beobachtet",["Your win rate fell by %d percentage points versus the preceding %d."]="Deine Siegquote ist um %d Prozentpunkte gesunken, verglichen mit den vorherigen %d.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="Dein erster aufgezeichneter Defensiv-Einsatz erfolgte im ausgewählten Duell %.1f Sek. früher."},
        frFR={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="Les duels cotés peuvent modifier votre cote. Les deux joueurs doivent donner leur accord et le résultat doit être confirmé.",["Outcome not established. No rating change."]="Issue non établie. Aucun changement de cote.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Tournoi : %s\nNiveau : %s\nStatut : %s\nClasse : non observée",["Your win rate fell by %d percentage points versus the preceding %d."]="Votre taux de victoire a baissé de %d points de pourcentage par rapport aux %d précédents.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="Votre première activation défensive enregistrée a eu lieu %.1f s plus tôt dans le duel sélectionné."},
        ruRU={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="Рейтинговые дуэли могут влиять на рейтинг. Оба игрока должны согласиться, а результат должен быть подтверждён.",["Outcome not established. No rating change."]="Исход не установлен. Рейтинг не изменён.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Турнир: %s\nУровень: %s\nСтатус: %s\nКласс: не наблюдался",["Your win rate fell by %d percentage points versus the preceding %d."]="Доля побед снизилась на %d процентных пунктов по сравнению с предыдущими %d.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="Первое записанное защитное действие в выбранной дуэли произошло на %.1f с раньше."},
        esES={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="Los duelos puntuados pueden afectar a tu puntuación. Ambos jugadores deben estar de acuerdo y el resultado debe confirmarse.",["Outcome not established. No rating change."]="Resultado no establecido. Sin cambio de puntuación.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Torneo: %s\nNivel: %s\nEstado: %s\nClase: no observada",["Your win rate fell by %d percentage points versus the preceding %d."]="Tu porcentaje de victorias bajó %d puntos porcentuales respecto a los %d anteriores.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="Tu primera activación defensiva registrada ocurrió %.1f s antes en el duelo seleccionado."},
        esMX={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="Los duelos puntuados pueden afectar a tu puntuación. Ambos jugadores deben estar de acuerdo y el resultado debe confirmarse.",["Outcome not established. No rating change."]="Resultado no establecido. Sin cambio de puntuación.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Torneo: %s\nNivel: %s\nEstado: %s\nClase: no observada",["Your win rate fell by %d percentage points versus the preceding %d."]="Tu porcentaje de victorias bajó %d puntos porcentuales respecto a los %d anteriores.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="Tu primera activación defensiva registrada ocurrió %.1f s antes en el duelo seleccionado."},
        itIT={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="I duelli classificati possono influire sul punteggio. Entrambi i giocatori devono accettare e il risultato deve essere confermato.",["Outcome not established. No rating change."]="Esito non accertato. Nessuna variazione del punteggio.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Torneo: %s\nLivello: %s\nStato: %s\nClasse: non osservata",["Your win rate fell by %d percentage points versus the preceding %d."]="La tua percentuale di vittorie è diminuita di %d punti percentuali rispetto ai %d precedenti.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="La tua prima attivazione difensiva registrata è avvenuta %.1f s prima nel duello selezionato."},
        ptBR={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="Duelos ranqueados podem afetar seu ranque. Ambos os jogadores precisam concordar e o resultado precisa ser confirmado.",["Outcome not established. No rating change."]="Resultado não estabelecido. Sem alteração de ranque.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="Torneio: %s\nNível: %s\nStatus: %s\nClasse: não observada",["Your win rate fell by %d percentage points versus the preceding %d."]="Sua taxa de vitórias caiu %d pontos percentuais em relação aos %d anteriores.",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="Sua primeira ativação defensiva registrada ocorreu %.1f s antes no duelo selecionado."},
        koKR={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="평점제 결투는 평점에 영향을 줄 수 있습니다. 두 플레이어가 모두 동의해야 하며 결과가 확인되어야 합니다.",["Outcome not established. No rating change."]="결과가 확인되지 않았습니다. 평점 변동 없음.",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="토너먼트: %s\n레벨: %s\n상태: %s\n직업: 관찰되지 않음",["Your win rate fell by %d percentage points versus the preceding %d."]="승률이 이전 구간 대비 %d퍼센트포인트 하락했습니다 (이전 %d경기).",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="선택한 결투에서 처음 기록된 방어 기술 사용 시점이 %.1f초 더 빨랐습니다."},
        zhCN={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="评级决斗可能影响你的评级。双方玩家必须同意，且结果必须得到确认。",["Outcome not established. No rating change."]="结果尚未确定。评级不变。",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="赛事：%s\n等级：%s\n状态：%s\n职业：未观察到",["Your win rate fell by %d percentage points versus the preceding %d."]="胜率下降了%d个百分点，相比此前%d场。",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="在选中的决斗中，首次记录到的防御技能激活早了%.1f秒。"},
        zhTW={["Ranked duels can affect your rating. Both players must agree and the result must be confirmed."]="積分決鬥可能影響你的積分。雙方玩家必須同意，且結果必須得到確認。",["Outcome not established. No rating change."]="結果尚未確定。積分不變。",["Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"]="賽事：%s\n等級：%s\n狀態：%s\n職業：未觀察到",["Your win rate fell by %d percentage points versus the preceding %d."]="勝率下降了%d個百分點，相較此前%d場。",["Your first recorded defensive activation occurred %.1fs earlier in the selected duel."]="在選取的決鬥中，首次記錄到的防禦技能啟用早了%.1f秒。"},
    }
    local function catalog(language)
        local captured
        local n={Localization={Register=function(loc,entries)assert(loc==language);captured=entries;return true end}}
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        assert(type(captured)=="table")
        return captured
    end
    local baseline=catalog("ltLT")
    local baselineCount=0
    for _ in pairs(baseline)do baselineCount=baselineCount+1 end
    -- Preserve the previous authored inventory floor and strict per-key
    -- parity. Report every locale's current gaps before failing so an
    -- intentional catalog expansion cannot hide missing translations.
    assert(baselineCount>=2753,"Lithuanian inventory dropped below audited baseline")
    local gaps={}
    for language in pairs(expected)do
        local actual=catalog(language)
        local missing,extra,empty=0,0,0
        for key in pairs(baseline)do if actual[key]==nil then missing=missing+1 end end
        for key,value in pairs(actual)do
            if baseline[key]==nil then extra=extra+1 end
            if type(value)~="string" or value=="" then empty=empty+1 end
        end
        if missing+extra+empty>0 then
            gaps[#gaps+1]=string.format("%s: missing=%d extra=%d empty=%d",language,missing,extra,empty)
        end
    end
    table.sort(gaps)
    assert(#gaps==0,"Catalog parity failed against "..baselineCount.." Lithuanian keys: "..table.concat(gaps,"; "))
    for _,key in ipairs({"Play optional paper sounds for deliberate menu actions.","Bundled interface sounds are unavailable.","Enable Interface sounds first."}) do
        assert(type(baseline[key])=="string" and baseline[key]~="","missing bundled sound text: "..key)
    end
    for _,key in ipairs({"Play optional paper sounds for deliberate menu actions. Requires the SoundPacks companion and Interface audio files.","Install and enable DuelsReimagined_SoundPacks with the Interface audio files."}) do
        assert(baseline[key]==nil,"obsolete sound companion text")
    end
    for _,key in ipairs({"Development notes. This build has not been released.","DEVELOPMENT NOTES","Player testing build","Combat safety and interface reliability improvements.","Combat safety","Duel range checks now wait until combat ends.","Interface performance","Reduced redundant page refreshes and model loading.","The ranked season opens December 25, 2026 at 00:00 UTC."}) do
        assert(type(baseline[key])=="string" and baseline[key]~="","missing development note: "..key)
    end
    for language,values in pairs(expected)do
        local actual=catalog(language)
        local count=0
        for key,value in pairs(actual)do
            count=count+1
            assert(baseline[key]~=nil and type(value)=="string" and value~="",language.." unexpected/empty key: "..key)
        end
        assert(count==baselineCount,language.." inventory size")
        for key in pairs(baseline)do assert(actual[key]~=nil,language.." missing key: "..key)end
        local n={Settings={Get=function(k)return k=="addonLanguage" and language or nil end}}
        GetLocale=function()return "enUS" end
        assert(loadfile("addon/DuelsReimagined/Core/Localization.lua"))("DR",n)
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        local T=n.Localization;assert(T.Initialize())
        for source,value in pairs(values)do assert(T.Text(source)==value,language.." final residual: "..source)end
        local key="Tournament: %s\nLevel: %s\nStatus: %s\nClass: Not observed"
        assert(T.Format(key,"Test","60","Open")==string.format(values[key],"Test","60","Open"))
        key="Your win rate fell by %d percentage points versus the preceding %d."
        assert(T.Format(key,12,25)==string.format(values[key],12,25))
    end
    print("L04h10 full authored inventory parity: PASS (11 catalogs, "..baselineCount.." keys each)")
end

-- Every recognizable printf template in the current production catalogs.
-- Date display and literal percentages are not printf templates.
do
    local languages={"ltLT","deDE","frFR","ruRU","esES","esMX","itIT","ptBR","koKR","zhCN","zhTW"}
    local function signature(value)
        local tokens,pos={},1
        while true do
            local first=value:find("%",pos,true)
            if not first then return table.concat(tokens,"|") end
            local token=value:sub(first):match("^%%[-+ #0]*%d*%.?%d*[cdiouxXeEfgGqs%%]")
            if not token then return nil end
            tokens[#tokens+1]=token;pos=first+#token
        end
    end
    local count=0
    for _,language in ipairs(languages)do
        local entries
        local n={Localization={Register=function(loc,values)
            assert(loc==language);entries=values;return true
        end}}
        assert(loadfile("addon/DuelsReimagined/Locales/"..language..".lua"))("DR",n)
        assert(type(entries)=="table")
        local checked=0
        for key,value in pairs(entries)do
            local expected=signature(key)
            -- Window tooltip calls Text, not Format; its literal "% s"
            -- in "100% scale" only resembles a conversion token.
            if expected and expected~="" and key~="Restore the window to 100% scale." then
                assert(signature(value)==expected,language.." incompatible format tokens: "..key)
                checked=checked+1
            end
        end
        assert(checked>=319,language.." missing recognizable format inventory")
        count=count+checked
    end
    print("All-catalog recognizable printf contracts: PASS ("..count.." templates across 11 catalogs; not runtime coverage)")
end
