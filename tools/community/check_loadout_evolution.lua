local ns={}
assert(loadfile("addon/DuelsReimagined/Core/LoadoutEvolution.lua"))("DR",ns)
local E=ns.LoadoutEvolution
local function item(id,extra)return {id=id,link="|Hitem:"..id..":"..(extra or 0).."|h[Test]|h",level=10}end
local function record()
    local r={client="forever",scope="LOCAL",loadout={gear={},talents={{id=1,tree=1,rank=1,spell=42}},talentRead=true}}
    for _,s in ipairs(E.slots)do r.loadout.gear[s[1]]=item(s[1])end
    return r
end
local a,b=record(),record()
assert(E.Compare(a,b).same)
b.loadout.gear[11],b.loadout.gear[12]=b.loadout.gear[12],b.loadout.gear[11]
b.loadout.gear[5]=item(5,99);b.loadout.gear[1]=nil;b.loadout.gear[16]=item(99)
b.loadout.talents[1].rank=2
local m=E.Compare(a,b)
assert(m.counts.moved==2 and m.counts.modified==1 and m.counts.unknown==1 and m.counts.replaced==1)
assert(m.talentKnown and #m.talents==1 and not m.same)
assert(m.talents[1].rankFrom==1 and m.talents[1].rankTo==2 and m.talents[1].nameKey=="Talent #%d" and m.talents[1].nameID==1)
assert(m.talents[1].detail=="Rank 1 -> 2" and m.talents[1].name=="Talent #1")
local e,f=record(),record()
e.loadout.gear[5].link="|Hitem:5:0:0:0:0:0:0|h[Test]|h"
f.loadout.gear[5].link="|Hitem:5:21:17:0:0:0:0|h[Test]|h"
local detail=E.Compare(e,f).gear[5].detail
assert(detail:find("Enchant field changed",1,true) and detail:find("Gem field changed",1,true))
b.loadout.talentPartial=true;assert(not E.Compare(a,b).talentKnown)
b.scope="LOCAL_TEST";assert(not E.Compare(a,b));b.scope="LOCAL";b.loadout=nil;assert(not E.Compare(a,b))
local c,d=record(),record();c.client="retail";d.client="retail";c.loadout.pvpRead=true;d.loadout.pvpRead=true;c.loadout.pvp={{id=7}};d.loadout.pvp={{id=8}}
assert(#E.Compare(c,d).pvp==2)
print("Loadout Evolution: PASS (identical, replacement, swap, variant, unknown, talents, PvP, scope isolation)")

-- Native UI contract mock: exercise the real three-tab presentation and
-- the actual empty/populated/explicit-current routes without game records.
do
    local frames={}
    local function New(_,_,parent)
        local f={parent=parent,shown=true,enabled=true,text="",scripts={}}
        frames[#frames+1]=f
        local function nop()end
        for _,k in ipairs({"ClearAllPoints","SetPoint","SetWordWrap","SetJustifyV","SetJustifyH","SetTextColor","EnableMouse","SetTexture","SetDesaturated","SetAlpha"})do f[k]=nop end
        function f:SetSize(w,h)assert(w>0 and h>0);self.w=w;self.h=h end
        function f:SetText(s)self.text=s end
        function f:SetScript(k,fn)self.scripts[k]=fn end
        function f:Show()self.shown=true end
        function f:Hide()self.shown=false end
        function f:SetShown(v)self.shown=not not v end
        function f:SetEnabled(v)self.enabled=not not v end
        function f:CreateTexture()return New("Texture",nil,self)end
        return f
    end
    CreateFrame=New
    local col={1,1,1,1}
    ns.Style={color={body=col,goldDim=col,window=col,pale=col,muted=col,text=col},Skin=function()end,
        Text=function(p,t)local f=New("Text",nil,p);f:SetText(t);return f end,
        Action=function(p,t)local f=New("Button",nil,p);f.label=New("Text",nil,f);f.label:SetText(t);return f end}
    local empty={client="forever",scope="LOCAL",outcome="lost",elapsed=27240,rows={}}
    local old,new=record(),record()
    old.elapsed,new.elapsed=24000,30000;old.rows,new.rows={},{};old.outcome,new.outcome="lost","won"
    new.loadout.gear[16]=item(99)
    local data={[1]=empty};local ids={1}
    ns.Settings={GetAcademyReviewIDs=function(saved)return saved and {} or ids end,
        GetAcademyReviewSummary=function(id)return data[id]end,GetAcademyReviewByID=function(id)return data[id]end}
    ns.CombatRecorder={ReadCurrentLoadout=function()return new.loadout,"forever"end}
    assert(loadfile("addon/DuelsReimagined/UI/LoadoutEvolution.lua"))("DR",ns)
    local panel=New("Frame")
    local V,selected,id,width
    local function Redraw()return V.Draw(selected,id,width)end
    V=ns.LoadoutEvolutionUI.New(panel,function(p)
        local root=New("Frame",nil,p)
        return {root=root,Hide=function()root:Hide()end,Draw=function()root:Show();return 120 end}
    end,Redraw)
    local function Find(t)
        for _,f in ipairs(frames)do if f.label and f.label.text==t then return f end end
        error("Missing button: "..t)
    end
    local function Click(t)local b=Find(t);assert(b.enabled);b.scripts.OnClick(b)end
    local function Seen(t)
        for _,f in ipairs(frames)do
            local p,visible=f,true
            while p do if not p.shown then visible=false;break end;p=p.parent end
            if visible and type(f.text)=="string" and f.text:find(t,1,true) then return true end
        end
    end
    selected,id,width=empty,1,650
    assert(Redraw()==222);Click("Compare Builds")
    assert(Seen("No loadout recorded for this duel.") and not Find("Compare with current gear").enabled)
    data[2],data[3]=old,new;ids={3,2,1};selected,id=new,3;Redraw()
    assert(Seen("Different item") and Find("Compare with current gear").enabled)
    Click("Compare with current gear");assert(Seen("Current equipment - explicit snapshot") and Seen("Current gear has no duel outcome."))
    Click("Recorded duel");Click("Evolution");assert(Seen("Retained recent and saved recordings only."))
    width=430;Redraw();Click("Overview");assert(Redraw()==222)
    V.Hide();assert(not V.root.shown)
    -- Same real UI, isolated translator; no saved records are touched.
    local catalog={["Compare Builds"]="Palyginti",["Different item"]="Kitas daiktas",["Main Hand"]="Pagrindinė ranka"}
    ns.Localization={Text=function(v)return catalog[v] or v end,Format=string.format}
    V=ns.LoadoutEvolutionUI.New(panel,function(p)
        local root=New("Frame",nil,p)
        return {root=root,Hide=function()root:Hide()end,Draw=function()root:Show();return 120 end}
    end,Redraw)
    selected,id,width=new,3,650
    Redraw();Click("Palyginti")
    assert(Seen("Kitas daiktas") and Seen("Pagrindinė ranka"))
    assert(new.loadout.gear[16].id==99 and new.outcome=="won")
    V.Hide()
    print("Loadout Evolution UI mock: PASS (overview, empty, historical, current, retained history, narrow layout)")
end
