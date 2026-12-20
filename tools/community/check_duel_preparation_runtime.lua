-- Exercise shipped model and secure overlay wiring with isolated mock APIs.
-- No actual WoW spell cast, secure execution or in-game behavior is asserted.
local frames,clock,timers={},0,{}
local noop=function()end
local function Frame(parent,template)
    local f={parent=parent,template=template,shown=true,events={},scripts={},attrs={},w=336,h=310,scale=1}
    setmetatable(f,{__index=function(_,k)return type(k)=="string" and k:match("^[A-Z]") and noop or nil end})
    function f:RegisterEvent(e)self.events[e]=true end
    function f:UnregisterAllEvents()self.events={}end
    function f:SetScript(k,v)self.scripts[k]=v end
    function f:GetScript(k)return self.scripts[k]end
    function f:SetSize(w,h)self.w,self.h=w,h end
    function f:SetWidth(w)self.w=w end
    function f:SetHeight(h)self.h=h end
    function f:GetWidth()return self.w end
    function f:GetHeight()return self.h end
    function f:GetCenter()return 340,300 end
    function f:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1)end
    function f:SetScale(s)self.scale=s end
    function f:GetFrameLevel()return 4 end
    function f:GetParent()return self.parent end
    function f:SetPoint(...)self.point={...}end
    function f:SetText(s)self.text=s end
    function f:SetTexture(v)self.texture=v end
    function f:SetVertexColor(...)self.vertex={...}end
    function f:SetAlpha(v)self.alpha=v end
    function f:SetAttribute(k,v)assert(not combat,"insecure attribute mutation in combat");self.attrs[k]=v end
    function f:Show()self.shown=true end
    function f:Hide()self.shown=false end
    function f:IsShown()return self.shown end
    function f:SetShown(v)self.shown=v==true end
    function f:CreateTexture()return Frame(self)end
    frames[#frames+1]=f;return f
end
UIParent=Frame()
GetTime=function()return clock end
CreateFrame=function(_,_,parent,template)return Frame(parent,template)end
RegisterStateDriver=function(f,state,condition)
    assert(f.parent==UIParent and state=="prepcombat" and condition=="[combat] combat; clear")
    f.stateDriver=true
end
C_Timer={NewTimer=function(delay,fn)
    local t={at=clock+delay,fn=fn}
    function t:Cancel()self.cancelled=true end
    timers[#timers+1]=t;return t
end}
local function Advance(to)
    while true do
        local first
        for _,t in ipairs(timers) do if not t.cancelled and t.at<=to and (not first or t.at<first.at) then first=t end end
        if not first then break end
        clock=first.at;first.cancelled=true;first.fn()
    end
    clock=to
end
local client,class,spec="forever","PRIEST",258
combat=false
local secret={}
issecretvalue=function(v)return v==secret end
InCombatLockdown=function()return combat end
UnitAffectingCombat=function()return combat end
UnitIsDeadOrGhost=function()return false end
IsInInstance=function()return false end
UnitClass=function()return class,class end
GetSpecialization=function()return 1 end
GetSpecializationInfo=function()return spec end
local hp,mana,dur=100,100,100
local reads=0
UnitHealth=function()reads=reads+1;return hp end
UnitHealthMax=function()return 100 end
UnitPowerType=function()return 0 end
UnitPower=function()return mana end
UnitPowerMax=function()return 100 end
GetInventoryItemDurability=function(slot)if slot==1 then return dur,100 end end
local names={[588]="Inner Fire",[10952]="Inner Fire",[1243]="Power Word: Fortitude",[10938]="Power Word: Fortitude",[21562]="Power Word: Fortitude",[232698]="Shadowform",[15473]="Shadowform"}
local known={[10952]=true,[10938]=true,[15473]=true}
IsPlayerSpell=function(id)return known[id]==true end
C_Spell={GetSpellInfo=function(id)if names[id] then return {name=names[id],iconID=135987} end end}
local auraList={}
local restricted=false
C_Secrets={ShouldAurasBeSecret=function()return restricted end}
C_UnitAuras={GetAuraDataByIndex=function(_,i)return auraList[i] end}
local prefs={}
local accentTweens=0
local snap={scope="LOCAL",state="idle"}
local hud=Frame(UIParent);local content=Frame(hud)
local ns={Client={Kind=function()return client end,IsSupported=function()return true end},
    Settings={Get=function(k)if prefs[k]~=nil then return prefs[k] end;return k:match("^prep")~=nil end},
    DuelDetection={GetSnapshot=function()return snap end},
    DuelHUD={GetRegularNotificationAnchor=function()return hud end,IsFolded=function()return false end},
    Motion={Stop=noop,Fade=noop,Value=function(key,_,_,_,apply)accentTweens=accentTweens+1;apply(key,.5);apply(key,1)end},
    Style={color={pale={1,1,1},muted={.8,.8,.8}},Text=function(parent,text)local f=Frame(parent);f:SetText(text);return f end,Plate=noop}}
local function Load(path)assert(loadfile("addon/DuelsReimagined/"..path))("DuelsReimagined",ns)end
Load("Core/RuntimeSafety.lua");Load("Core/PreparationRules.lua");Load("Core/DuelReadiness.lua");Load("Core/DuelPreparation.lua")
local P=ns.DuelPreparation
local driver=frames[#frames]
local function ByKey(rows,key)for _,r in ipairs(rows)do if r.key==key then return r end end end
local rows,states=P.Evaluate()
assert(ByKey(rows,"prepInnerFire").spell==10952 and ByKey(rows,"prepFortitude").spell==10938)
assert(ByKey(rows,"prepShadowform").spell==15473)
auraList={{name="Inner Fire",spellId=588}}
rows,states=P.Evaluate();assert(not ByKey(rows,"prepInnerFire") and states.prepInnerFire=="ready")
restricted=true;local unknownReasons
rows,states,_,unknownReasons=P.Evaluate();assert(not ByKey(rows,"prepInnerFire") and states.prepInnerFire=="unknown" and unknownReasons.prepInnerFire=="aura_restricted")
restricted=false;auraList={{name=secret,spellId=588}}
rows,states=P.Evaluate();assert(states.prepInnerFire=="unknown")
auraList={};hp,mana,dur=65,50,18
rows=P.Evaluate();assert(ByKey(rows,"prepHealth") and ByKey(rows,"prepMana") and ByKey(rows,"prepDurability"))
hp=secret;rows,states=P.Evaluate();assert(not ByKey(rows,"prepHealth") and states.prepHealth=="unknown")
hp,mana,dur=100,100,100
client="retail";known={[21562]=true,[232698]=true,[10952]=true};spec=257
rows=P.Evaluate();assert(ByKey(rows,"prepFortitude") and not ByKey(rows,"prepInnerFire") and not ByKey(rows,"prepShadowform"))
spec=258;rows=P.Evaluate();assert(ByKey(rows,"prepShadowform"))
prefs.prepShadowform=false;rows=P.Evaluate();assert(not ByKey(rows,"prepShadowform"));prefs.prepShadowform=true
P.SetContext(true);assert(driver.events.UNIT_AURA and P.GetDiagnosticResources().sessions==1)
restricted=true;P.Refresh();local evidence=P.GetCapabilityEvidence();assert(evidence.active and evidence.unknown>0 and #evidence.checks>0)
evidence.checks[1].reason="private";assert(P.GetCapabilityEvidence().checks[1].reason=="aura_restricted")
restricted=false;P.Refresh()
auraList={{name="Power Word: Fortitude",spellId=21562}}
driver.scripts.OnEvent(driver,"UNIT_AURA","player");Advance(.1)
rows=P.GetRows();assert(ByKey(rows,"prepFortitude").resolved)
Advance(1.6);rows=P.GetRows();assert(ByKey(rows,"prepFortitude").resolved)
Advance(2.2);rows=P.GetRows();assert(not ByKey(rows,"prepFortitude"))
P.Stop();assert(not next(driver.events) and P.GetDiagnosticResources().timers==0)
Load("UI/PreparationUI.lua");local U=ns.PreparationUI
auraList={};dur=18
assert(U.Layout(hud,content,"selected",204,true)>0)
U.Align(true)
local buttons={}
for _,f in ipairs(frames)do if f.template and f.template:find("SecureActionButtonTemplate",1,true) then buttons[#buttons+1]=f end end
assert(#buttons==2 and U.GetDiagnosticResources().armed==2)
for _,b in ipairs(buttons)do
    assert(b.parent==UIParent and b.point[2]==UIParent and b.attrs.type1=="spell" and b.attrs.unit=="player" and b.stateDriver)
end
local function GlowFor(key)
    for _,f in ipairs(frames) do
        if f.key==key and f.glow and f:IsShown() then return f.glow,f end
    end
end
local warning=assert(GlowFor("prepFortitude"))
-- sin(pi) is not exactly zero; tolerate only floating-point rounding.
assert(math.abs(warning.alpha-.24)<1e-9 and warning.vertex[1]==1 and warning.vertex[2]==.72)
local _,warningRow=GlowFor("prepFortitude")
assert(warningRow.mark:IsShown() and warningRow.mark.text=="!" and not warningRow.check:IsShown())
local previousTweens=accentTweens
U.Layout(hud,content,"selected",204,true)
assert(accentTweens==previousTweens,"repaint must not replay warning pulses")
U.Align(false);assert(U.GetDiagnosticResources().armed==0)
U.Align(true);assert(U.GetDiagnosticResources().armed==2)
prefs.prepClickCast=false;U.Align(true);assert(U.GetDiagnosticResources().armed==0)
prefs.prepClickCast=true;U.Align(true)
auraList={{name="Power Word: Fortitude",spellId=21562}}
driver.scripts.OnEvent(driver,"UNIT_AURA","player");Advance(clock+.10)
U.Layout(hud,content,"selected",204,true);U.Align(true)
local confirmed,row=GlowFor("prepFortitude")
assert(confirmed and row.resolved and confirmed.vertex[1]==.47 and row.alpha==1)
assert(row.check:IsShown() and not row.mark:IsShown())
assert(row.check.texture=="Interface\\Buttons\\UI-CheckBox-Check" and row.check.vertex[1]==.47)
assert(U.GetDiagnosticResources().armed==1,"resolved row has no spell action")
prefs.reduceMotion=true;U.RefreshMotion();assert(row.alpha==1 and confirmed.alpha==.32)
-- Another confirmed warning must not erase the first or restart its expiry.
local expiry=ByKey(P.GetRows(),"prepFortitude").expiresAt
Advance(clock+.7)
auraList={{name="Power Word: Fortitude",spellId=21562},{name="Shadowform",spellId=232698}}
driver.scripts.OnEvent(driver,"UNIT_AURA","player");Advance(clock+.1)
U.Layout(hud,content,"selected",204,true);U.Align(true)
assert(ByKey(P.GetRows(),"prepFortitude").expiresAt==expiry and GlowFor("prepFortitude"))
assert(GlowFor("prepShadowform") and U.GetDiagnosticResources().armed==0)
Advance(expiry+.02);U.Layout(hud,content,"selected",204,true);U.Align(true)
assert(not GlowFor("prepFortitude") and GlowFor("prepShadowform"))
Advance(clock+1);U.Layout(hud,content,"selected",204,true);U.Align(true)
assert(not GlowFor("prepShadowform"))
local reducedCount=accentTweens
auraList={};driver.scripts.OnEvent(driver,"UNIT_AURA","player");Advance(clock+.1)
U.Layout(hud,content,"selected",204,true);U.Align(true)
assert(GlowFor("prepFortitude") and U.GetDiagnosticResources().armed==2 and accentTweens==reducedCount)
prefs.reduceMotion=false
-- Model the native state handler independently; the test does not assert
-- actual protected execution, only the configured combat transition.
for _,b in ipairs(buttons)do
    local snippet=assert(loadstring(b.attrs["_onstate-prepcombat"]))
    setfenv(snippet,{self=b,newstate="combat"});snippet()
    assert(not b.shown and not b.attrs.type1)
end
combat=true;U.Stop();assert(not next(driver.events) and P.GetDiagnosticResources().sessions==0)
assert(not GlowFor("prepFortitude") and confirmed.alpha==0)
combat=false
assert(P.Request(true));local before=reads
assert(U.Layout(hud,content,"idle",66,true)>0);U.Align(true)
assert(reads==before and U.GetDiagnosticResources().armed==0 and P.Mode()=="preview")
assert(driver.events.PLAYER_REGEN_DISABLED)
driver.scripts.OnEvent(driver,"PLAYER_REGEN_DISABLED");assert(P.Mode()==nil and P.GetDiagnosticResources().timers==0)
U.Stop();assert(U.GetDiagnosticResources().armed==0)
snap.state="accepted";assert(not P.Request(false));assert(U.Layout(hud,content,"active",66,false)==0)
print("Duel preparation model and UI mock: PASS (client rules, learned ranks, unknown data, resolution, secure attributes, preview, cleanup)")
-- New readiness paths, isolated from the earlier secure-button fixtures.
snap={scope="LOCAL",state="idle"}
local R=ns.DuelReadiness
local cd,charge
C_Spell.GetSpellCooldown=function()return cd end
C_Spell.GetSpellCharges=function()return charge end
cd={isActive=true,isOnGCD=true,startTime=clock,duration=1.5,modRate=1,isEnabled=true}
assert(R.SpellState(228260,clock)=="ready")
cd.isOnGCD=false;cd.duration=30
local state,deadline=R.SpellState(228260,clock);assert(state=="recovering" and deadline==clock+30)
charge={currentCharges=1,maxCharges=2};assert(R.SpellState(228260,clock)=="ready")
charge={currentCharges=0,maxCharges=2,cooldownStartTime=clock,cooldownDuration=20,chargeModRate=1}
state,deadline=R.SpellState(228260,clock);assert(state=="recovering" and deadline==clock+20)
charge.currentCharges=secret;local why
state,deadline,why=R.SpellState(228260,clock);assert(state=="unknown" and deadline==nil and why=="charge_count_unreadable")
charge=nil;cd.isOnGCD=secret
state,deadline,why=R.SpellState(228260,clock);assert(state=="unknown" and why=="cooldown_flags_unreadable")
cd={isActive=false,isOnGCD=false,startTime=0,duration=0,modRate=1,isEnabled=true}
C_Spell.IsSpellUsable=function()return false,true end
local allowed,why=R.Action(21562,clock);assert(not allowed and why=="Not enough resources")
C_Spell.IsSpellUsable=function()return true,false end
known={[21562]=true,[228260]=true};names[228260]="Voidform"
auraList={{name="Power Word: Fortitude",spellId=21562,expirationTime=clock+30}}
local list,_,at=P.Evaluate()
assert(ByKey(list,"prepFortitude").title:find("expiring",1,true) and at==clock+30)
C_Spell.GetSpellCooldown=function(id)
    if id==228260 then return {isActive=true,isOnGCD=false,startTime=clock,duration=30,modRate=1,isEnabled=true}end
    return cd
end
P.Stop();P.SetContext(true);assert(ByKey(P.GetRows(),"readiness:228260"))
assert(driver.events.SPELL_UPDATE_COOLDOWN and P.GetDiagnosticResources().timers>=1)
P.Stop();assert(P.GetDiagnosticResources().timers==0 and not next(driver.events))
snap.last={id=99,finishObserved=true,endedAt=clock}
assert(P.RecoveryWanted());P.BeginRecovery();assert(P.Mode()=="recovery")
P.SetContext(true);assert(P.Mode()=="recovery")
P.Stop();snap.last=nil
print("Duel readiness: PASS (GCD, charges, secret values, usability, aura expiry, timer cleanup, recovery scope)")

-- CDM identity lookup is optional and never grants a spell by itself.
Enum={CooldownViewerCategory={Essential=0,Utility=1},WeaponSlot={MainHand=0},ItemEnchantType={Imbue=1,Temporary=2}}
C_CooldownViewer={GetCooldownViewerCategorySet=function(cat,includeUnknown)
    assert(not includeUnknown);return cat==0 and {17,18} or {}
end,GetCooldownViewerCooldownInfo=function(id)
    return id==17 and {spellID=228260,overrideSpellID=12345} or {spellID=secret,overrideSpellID=999}
end}
local families=R.Families("retail","PRIEST")
local overrides=R.Overrides(families);assert(overrides[228260]==12345)
local candidates=R.Candidates(families,overrides,function(ids)if ids[1]==12345 then return 12345,"Override",1 end end)
assert(#candidates==1 and candidates[1].id==12345)
C_CooldownViewer=nil
-- Equipped item identity, not generic on-use trinkets.
C_Item={GetItemSpell=function(id)return "Use",id==777 and 336126 or 123 end}
GetInventoryItemID=function(_,slot)return slot==13 and 777 or slot==14 and 888 or nil end
GetInventoryItemCooldown=function()return clock,40,1 end
GetInventoryItemTexture=function()return 1 end
local items=R.Trinkets(clock);assert(#items==1 and items[1].slot==13 and items[1].deadline==clock+40)
GetInventoryItemCooldown=function()return 0,0,1 end
items=R.Trinkets(clock);assert(#items==1 and items[1].ready)
C_Item.GetWeaponEnchantInfo=function()return {{hasEnchant=true,enchantType=1,timeLeft=30000}}end
local has,left=R.WeaponEnchant();assert(has and left==30)
C_Item.GetWeaponEnchantInfo=function()return {{hasEnchant=secret,enchantType=1,timeLeft=30000}}end
assert(R.WeaponEnchant()==nil)
C_Item=nil;GetWeaponEnchantInfo=function()return true,45000 end
has,left=R.WeaponEnchant();assert(has and left==45)
-- Legacy GCD match, unsupported and unreadable values.
C_Spell.GetSpellCooldown=nil;C_Spell.GetSpellCharges=nil
GetSpellCooldown=function(id)return clock,id==61304 and 1.5 or 30,1,1 end
state,deadline=R.SpellState(228260,clock);assert(state=="recovering" and deadline==clock+30)
GetSpellCooldown=function()return clock,1.5,1,1 end
assert(R.SpellState(228260,clock)=="ready")
GetSpellCooldown=function()return secret,1.5,1,1 end
assert(R.SpellState(228260,clock)=="unknown")
print("Readiness API mock: PASS (bounded identity, equipped trinket, modern and legacy enchants, legacy GCD)")

-- Coverage regression: one class can have several independent cooldowns in
-- the same role. Every class's curated entries must be reachable.
local function LearnedAll(ids)return ids[1],"Spell "..ids[1],1 end
for _,entry in ipairs({
    {"retail",{"PRIEST","WARRIOR","MAGE","ROGUE","PALADIN","SHAMAN","DRUID","HUNTER","WARLOCK","DEATHKNIGHT","MONK","DEMONHUNTER","EVOKER"}},
    {"forever",{"PRIEST","WARRIOR","MAGE","ROGUE","PALADIN","SHAMAN","DRUID","HUNTER","WARLOCK"}}
})do
    for _,className in ipairs(entry[2])do
        local fs=R.Families(entry[1],className);assert(#fs>=3)
        local found=R.Candidates(fs,{},LearnedAll)
        local expected={}
        for _,family in ipairs(fs)do
            local id=family[2][#family[2]]
            assert(not expected[id],className.." duplicate family")
            expected[id]=true
        end
        assert(#found==#fs,className.." lost independent ability")
        for _,v in ipairs(found)do assert(expected[v.id],className.." unexpected identity")end
    end
end
-- Priest's reported bug: all three real cooldowns at once, with missing
-- Shadowform still shown by the original preparation owner.
client,class,spec="retail","PRIEST",258
known={[232698]=true,[10060]=true,[15286]=true,[47585]=true}
names[10060]="Power Infusion";names[15286]="Vampiric Embrace";names[47585]="Dispersion"
auraList={}
C_Spell.GetSpellCooldown=function(id)
    local recovering=id==10060 or id==15286 or id==47585
    return {isActive=recovering,isOnGCD=false,startTime=recovering and clock or 0,duration=recovering and 60 or 0,modRate=1,isEnabled=true}
end
P.Stop()
local list=P.Evaluate()
for _,key in ipairs({"prepShadowform","readiness:10060","readiness:15286","readiness:47585"})do
    assert(ByKey(list,key),key.." missing from simultaneous warnings")
end
-- Independent spells vs actual rank groups; only highest learned rank.
local classic=R.Candidates(R.Families("forever","PRIEST"),{},function(ids)
    if ids[1]==8122 or ids[1]==10890 then return ids[1],"Fear",1 end
end)
assert(#classic==1 and classic[1].id==10890)
-- Optional learned long cooldowns from the CDM catalogue, no rotation spam
-- and no unlearned abilities. Direct active override deduplication.
local savedOverride=C_Spell.GetOverrideSpell
C_Spell.GetOverrideSpell=function(id)return id==10060 and 22222 or id end
GetSpellBaseCooldown=function(id)return id==33333 and 60000 or id==44444 and 8000 or 90000 end
local extra=R.Candidates(R.Families("retail","PRIEST"),{},function(ids)
    local id=ids[1]
    if id==22222 or id==33333 or id==44444 then return id,"Spell "..id,1 end
end,{{id=22222,base=10060,role="Cooldown"},{id=33333,base=33333,role="Cooldown"},
    {id=44444,base=44444,role="Cooldown"},{id=55555,base=55555,role="Cooldown"}})
assert(#extra==2 and extra[1].id==22222 and extra[2].id==33333)
C_Spell.GetOverrideSpell=savedOverride
P.Stop()
local localizedRows=P.Evaluate()
local spell=assert(ByKey(localizedRows,"readiness:47585"))
assert(spell.title=="Dispersion" and spell.presentation.titleNative==true)
assert(spell.presentation.detailKey=="%s • Recovering" and spell.presentation.detailArg=="Defense")
local missing=assert(ByKey(localizedRows,"prepShadowform"))
assert(missing.presentation.titleKey=="%s missing" and missing.presentation.titleArg=="Shadowform")
print("Readiness coverage: PASS (all class families, simultaneous Priest warnings, ranks, active override deduplication, learned CDM supplement, authored templates and native names)")


-- Choice groups: one warning, highest learned rank per spell, secure rows
-- only while expanded. A click alone does not resolve a warning.
P.Stop();U.Stop()
client,class,spec="forever","MAGE",nil
names[168]="Frost Armor";names[7300]="Frost Armor";names[7301]="Frost Armor"
names[7302]="Ice Armor";names[7320]="Ice Armor";names[6117]="Mage Armor";names[22782]="Mage Armor"
known={[168]=true,[7300]=true,[7302]=true,[6117]=true,[22782]=true}
auraList={};dur=100
C_Spell.GetSpellCooldown=function()return {isActive=false,isOnGCD=false,startTime=0,duration=0,modRate=1,isEnabled=true} end
C_Spell.IsSpellUsable=function()return true,false end
GetSpellCooldown=nil
local armor=assert(ByKey(P.Evaluate(),"prepArmor"))
assert(not armor.spell and #armor.choices==3)
assert(armor.choices[1].spell==7300 and armor.choices[2].spell==7302 and armor.choices[3].spell==22782)
assert(armor.choices[1].presentation.titleNative)
known={[7300]=true};armor=assert(ByKey(P.Evaluate(),"prepArmor"));assert(armor.spell==7300 and not armor.choices)
known={[7300]=true,[7302]=true,[22782]=true}
local height
ns.DuelHUD.PreparationChanged=function()height=U.Layout(hud,content,"selected",204,true);U.Align(true) end
ns.DuelHUD.PreparationChanged()
local closedHeight=height
local _,armorRow=GlowFor("prepArmor")
assert(armorRow.toggle:IsShown() and armorRow.detail.text=="Choose a spell")
assert(U.GetDiagnosticResources().armed==0)
armorRow.toggle.scripts.OnClick()
assert(height==closedHeight+105 and U.GetDiagnosticResources().armed==3 and U.GetDiagnosticResources().expandedChoice)
local _,choiceRow=GlowFor("prepArmor:7300")
assert(choiceRow and choiceRow.detail.text=="Click to cast" and not choiceRow.toggle:IsShown())
U.Align(false);assert(U.GetDiagnosticResources().armed==0 and not armorRow.toggle:IsShown())
U.Align(true);assert(U.GetDiagnosticResources().armed==3)
armorRow.toggle.scripts.OnClick()
assert(height==closedHeight and U.GetDiagnosticResources().armed==0 and not U.GetDiagnosticResources().expandedChoice)
armorRow.toggle.scripts.OnClick()
assert(U.GetDiagnosticResources().armed==3)
ns.DuelHUD.PreparationChanged();assert(U.GetDiagnosticResources().armed==3)
-- Availability changes must repaint even though the parent warning is unchanged.
C_Spell.IsSpellUsable=function(id)return id~=7302,id==7302 end
driver.scripts.OnEvent(driver,"SPELL_UPDATE_USABLE");Advance(clock+.1)
assert(U.GetDiagnosticResources().armed==2 and U.GetDiagnosticResources().expandedChoice)
local _,disabledChoice=GlowFor("prepArmor:7302")
assert(disabledChoice.detail.text=="Not enough resources")
-- Only a real aura observation resolves the whole parent group.
auraList={{name="Frost Armor",spellId=7300}}
driver.scripts.OnEvent(driver,"UNIT_AURA","player");Advance(clock+.1)
assert(not U.GetDiagnosticResources().expandedChoice and U.GetDiagnosticResources().armed==0)
assert(ByKey(P.GetRows(),"prepArmor").resolved and not GlowFor("prepArmor:7300"))
auraList={};driver.scripts.OnEvent(driver,"UNIT_AURA","player");Advance(clock+.1)
local _,again=GlowFor("prepArmor");assert(again.toggle:IsShown());again.toggle.scripts.OnClick()
assert(U.GetDiagnosticResources().expandedChoice)
prefs.prepClickCast=false;ns.DuelHUD.PreparationChanged()
assert(not U.GetDiagnosticResources().expandedChoice and U.GetDiagnosticResources().armed==0)
prefs.prepClickCast=true;ns.DuelHUD.PreparationChanged();again.toggle.scripts.OnClick()
for _,b in ipairs(frames) do
    if b.template and b.template:find("SecureActionButtonTemplate",1,true) and b:IsShown() then
        local snippet=assert(loadstring(b.attrs["_onstate-prepcombat"]))
        setfenv(snippet,{self=b,newstate="combat"});snippet()
    end
end
combat=true;U.Stop()
assert(not U.GetDiagnosticResources().expandedChoice and U.GetDiagnosticResources().armed==0)
combat=false
print("Preparation choices mock: PASS (learned ranks, expansion, secure hitboxes, availability, observed resolution, settings and combat cleanup)")

-- One expandable reminder, with separate observed slots per category or hand.
do
    U.Stop()
    client,class,spec="retail","ROGUE",260
    known={[315584]=true,[8679]=true,[3408]=true,[5761]=true}
    names[315584]="Instant Poison";names[8679]="Wound Poison"
    names[3408]="Crippling Poison";names[5761]="Numbing Poison"
    names[2823]="Deadly Poison";names[381664]="Amplifying Poison"
    auraList={}
    local function Warning()
        local list=P.Evaluate()
        assert(not ByKey(list,"prepLethalPoison") and not ByKey(list,"prepUtilityPoison"))
        return ByKey(list,"prepPoisons")
    end
    local function Aura(id)return {spellId=id,name=names[id],expirationTime=clock+3600} end
    local function Event(e)driver.scripts.OnEvent(driver,e,"player");Advance(clock+.1) end
    local function OpenPicker()
        ns.DuelHUD.PreparationChanged()
        local _,row=GlowFor("prepPoisons")
        assert(row and row.toggle:IsShown() and U.GetDiagnosticResources().armed==0)
        row.toggle.scripts.OnClick()
    end
    local warning=assert(Warning())
    assert(warning.missing==2 and #warning.choices==4)
    OpenPicker()
    assert(U.GetDiagnosticResources().armed==4)
    auraList={Aura(315584)};Event("UNIT_AURA")
    warning=assert(Warning())
    assert(warning.missing==1 and #warning.choices==2 and U.GetDiagnosticResources().armed==2)
    assert(not ByKey(warning.choices,"prepLethalPoison:8679"))
    prefs.prepUtilityPoison=false;assert(not Warning());prefs.prepUtilityPoison=true
    auraList[2]=Aura(3408);Event("UNIT_AURA")
    assert(not Warning() and U.GetDiagnosticResources().armed==0 and not U.GetDiagnosticResources().expandedChoice)
    U.Stop()
    spec=259;known[315584]=nil;known[2823]=true;known[381664]=true
    auraList={Aura(2823),Aura(3408)}
    assert(not Warning(),"spec alone must not grant extra slots")
    known[315584]=true
    C_Spell.GetOverrideSpell=function(id)return id==315584 and 2823 or id end
    known[381801]=true
    warning=assert(Warning())
    assert(warning.missing==2 and #warning.choices==3)
    assert(not ByKey(warning.choices,"prepLethalPoison:2823"))
    auraList={};assert(Warning().missing==4)
    known[5761]=nil;assert(Warning().missing==3)
    known[5761]=true;OpenPicker()
    assert(not ByKey(Warning().choices,"prepLethalPoison:315584"))
    C_Spell.GetOverrideSpell=nil
    known[381801]=nil;Event("PLAYER_TALENT_UPDATE")
    assert(ByKey(P.GetRows(),"prepPoisons").missing==2)
    restricted=true;Event("UNIT_AURA")
    assert(not Warning() and U.GetDiagnosticResources().armed==0)
    restricted=false;U.Stop()
    client,spec="forever",nil
    known={[8681]=true};names[8681]="Instant Poison"
    local main,off=false,false
    GetWeaponEnchantInfo=function()return main,900000,1,1,off,900000,1,2 end
    local gear={[16]=801,[17]=802}
    GetInventoryItemID=function(_,slot)return gear[slot] end
    local bags={[6947]=2,[6949]=1,[3775]=1}
    C_Item={GetItemInfoInstant=function(id)return id,"","",id==803 and "INVTYPE_HOLDABLE" or "INVTYPE_WEAPON",1 end,
        GetItemCount=function(id,bank)assert(not bank);return bags[id] or 0 end,
        GetItemInfo=function(id)return "Bag poison "..id end,GetItemIconByID=function()return 123 end,
        IsUsableItem=function()return true end}
    warning=assert(Warning())
    assert(warning.missing==2 and #warning.choices==4 and warning.choices[1].item==6949)
    OpenPicker()
    local function CheckActions(expected)
        local count=0
        for _,button in ipairs(frames) do
            if button.stateDriver and button:IsShown() then
                local a=button.attrs
                assert(a.type1=="item" and not a.spell and not a.unit)
                assert(a.item=="item:6949" or a.item=="item:3775")
                assert(a["target-slot"]==17 or (not main and a["target-slot"]==16))
                count=count+1
            end
        end
        assert(count==expected)
    end
    CheckActions(4)
    main=true;Event("UNIT_INVENTORY_CHANGED");CheckActions(2)
    bags[6949]=nil;bags[6947]=nil;Event("BAG_UPDATE_DELAYED");CheckActions(1)
    bags[3775]=nil;Event("BAG_UPDATE_DELAYED");CheckActions(0)
    assert(Warning().detail=="No usable poison in bags" and not Warning().choices)
    bags[6949]=1;driver.scripts.OnEvent(driver,"GET_ITEM_INFO_RECEIVED",6949);Advance(clock+.1)
    assert(ByKey(P.GetRows(),"prepPoisons").choices[1].item==6949)
    off=true;assert(not Warning())
    off=false;gear[17]=803;assert(not Warning())
    gear[17]=nil;assert(not Warning())
    gear[17]=802;off=secret;assert(not Warning())
    U.Stop()
    for _,button in ipairs(frames)do
        if button.stateDriver then assert(not button.attrs.item and not button.attrs["target-slot"]) end
    end
end
print("Rogue preparation: PASS (Retail talent slots, filtering, grouped clicks, Forever inventory and weapon slots)")
