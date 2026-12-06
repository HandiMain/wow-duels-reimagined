local ns={}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
assert(loadfile("addon/DuelsReimagined/Core/BurstReview.lua"))("DuelsReimagined",ns)
local B=ns.BurstReview
local api={C_Secrets={ShouldAurasBeSecret=function()return false end},C_UnitAuras={}}
local auras={}
api.C_UnitAuras.GetAuraDataByIndex=function(unit,i,filter)assert(unit=="player" and filter=="HELPFUL");return auras[i]end
assert(next(B.Snapshot(api,"retail"))==nil)
auras={{spellId=194249},{spellId=10060}}
assert(B.Snapshot(api,"retail")[194249])
api.C_Secrets.ShouldAurasBeSecret=function()return true end
assert(B.Snapshot(api,"retail")==nil)
api.C_Secrets.ShouldAurasBeSecret=function()return false end
local secret={};api.issecretvalue=function(v)return v==secret end
auras={{spellId=secret}};assert(B.Snapshot(api,"retail")==nil)
auras={};for i=1,65 do auras[i]={spellId=1}end
assert(B.Snapshot(api,"retail")==nil)
local T=B.New("retail")
T.Observe(0,{})
T.Observe(1000,{[194249]=true})
T.Observe(2000,{[194249]=true,[10060]=true})
T.Observe(4000,{[194249]=true})
T.Observe(5000,nil)
T.Observe(6000,{[194249]=true})
local data=T.Finish(8000,{[194249]=true})
assert(#data.windows==3 and data.windows[1].status=="gap" and data.windows[1].finish==4000)
assert(data.windows[2].status=="ended" and data.windows[2].finish==4000)
assert(data.windows[3].started==false and data.windows[3].status=="boundary")
local copy=B.Validate(data,"retail",8000);assert(copy and copy.windows[1]~=data.windows[1])
assert(not B.Validate(data,"forever",8000))
local rows={{ms=1000,id=228260,event="success"},{ms=2500,id=8092,event="success"},{ms=3000,id=263165,event="interrupted"},{ms=7500,id=190319,event="success"}}
local projected=B.Project({client="retail",rows=rows,evidence={burst=copy}},{activations={{row=rows[1],role=1},{row=rows[2],role=1}},samples={{ms=2600,health=42,power=20}}})
assert(#projected.windows==4 and projected.windows[1].offense==1 and projected.windows[1].first==1500)
assert(projected.windows[1].interrupts==1 and projected.windows[1].lowHealth==42)
assert(#projected.windows[1].overlaps==1 and projected.windows[1].overlaps[1].finish==4000)
assert(projected.windows[4].status=="activation" and projected.windows[4].start==projected.windows[4].finish)
print("Burst Review: PASS (bounded readable aura evidence, restricted gaps, observed edges, overlap, activation fallback, detached storage)")

-- Exercise the shipped visual renderer against a detached native-region mock.
-- This verifies layout/selection/reuse contracts, not actual in-game pixels.
local function Node(parent,layer,level)
    local n={parent=parent,layer=layer,level=level,children={},shown=true}
    if parent then parent.children[#parent.children+1]=n end
    function n:CreateTexture(_,drawLayer,_,sublevel)return Node(self,drawLayer,sublevel)end
    function n:SetSize(w,h)assert(w>=1 and h>=1);self.width,self.height=w,h end
    function n:SetWidth(w)self.width=w end
    function n:SetHeight(h)self.height=h end
    function n:ClearAllPoints()self.points={}end
    function n:SetPoint(...)self.points=self.points or {};self.points[#self.points+1]={...}end
    function n:SetColorTexture(...)self.color={...}end
    function n:SetTexture(id)self.texture=id end
    function n:SetText(t)self.text=t end
    function n:SetTextColor(...)self.textColor={...}end
    function n:SetShown(v)self.shown=not not v end
    function n:Show()self.shown=true end
    function n:Hide()self.shown=false end
    function n:SetEnabled(v)self.enabled=not not v end
    function n:SetScript(k,fn)self[k]=fn end
    function n:HookScript(k,fn)self[k]=fn end
    for _,k in ipairs({"SetVertexColor","SetTexCoord","SetWordWrap","SetJustifyH","SetJustifyV","RegisterForClicks","EnableMouseWheel"})do
        n[k]=function()end
    end
    return n
end
CreateFrame=function(_,_,parent)return Node(parent)end
local c={1,.8,.5,1}
ns.Style={color={text=c,pale=c,muted=c,body=c,nav=c,window=c,goldDim=c},
    Text=function(parent,t)local n=Node(parent);n:SetText(t);return n end,
    Skin=function()end,ConstrainText=function()end,
    Action=function(parent,title)local n=Node(parent);n:SetText(title);return n end}
assert(loadfile("addon/DuelsReimagined/UI/BurstReviewUI.lua"))("DuelsReimagined",ns)
local U=ns.BurstReviewUI
for _,w in ipairs({620,760,969,970,1180,1500})do
    local g=U.DetailGeometry(w)
    assert(g.dw+g.cx*0<=w and g.ox+g.ow<=w and g.cx+g.cw<=g.ox)
    if g.yy==0 then assert(g.dw<=g.cx and g.total==g.h)
    else assert(g.dw==w and g.yy>=g.h and g.total==g.yy+g.h)end
end
local overlaps,start,span=U.OverlapRows(projected,projected.windows[1])
assert(#overlaps==2 and overlaps[1].primary and overlaps[2].id==10060 and start==1000 and span==3000)
assert(overlaps[2].overlapStart==2000 and overlaps[2].overlapEnd==4000)
local observations=U.Observations(projected.windows[1])
assert(#observations==4 and observations[1].title=="Incomplete evidence" and observations[3].kind=="warn")
assert(#U.Observations(projected.windows[4])==1)
local timeline=Node()
local selected
local view=U.NewTimeline(timeline,function(i)selected=i end,function()end)
view.Paint(projected,1,0,8000,100,800,53,222)
local shade
local button
for _,child in ipairs(timeline.children)do
    if child.layer=="BACKGROUND" and child.level==5 then shade=child end
    if child.window and child.window.index==1 then button=child end
end
assert(shade and shade.shown and shade.width==300 and shade.color[4]>=.18)
assert(button and button.shown and button.selected);button.OnClick(button);assert(selected==1)
local count=#timeline.children
view.Paint(projected,4,0,8000,100,800,53,222)
assert(not shade.shown and #timeline.children==count and not button.selected)
view.Hide();assert(not button.shown and button.window==nil)
local details=U.NewDetails(Node(),function()end,function()end)
local h=details.Draw(projected,1,20,1180)
assert(h>250 and details.frame.shown)
assert(details.Paint(projected,4,1180)==h-28)
assert(details.Draw(projected,2,20,620)>h)
details.Hide();assert(not details.frame.shown and details.model==nil)
print("Burst Review UI mock: PASS (responsive geometry, overlap rows, observations, visible selection layer, click, pool reuse, activation-only and cleanup)")
-- Keep the approved visual QA data offline; never ship its temporary route.
local root="addon/DuelsReimagined/"
assert(not io.open(root.."UI/BurstReviewSample.lua","r"),"Retired B08 sample file")
for _,path in ipairs({"DuelsReimagined.toc","Core/Commands.lua","UI/CombatReviewPage.lua","UI/CombatReviewDashboard.lua","UI/CombatReviewUI.lua"})do
    local f=assert(io.open(root..path,"r"));local src=f:read("*a");f:close()
    for _,marker in ipairs({"BurstReviewSample","ToggleBurstSample","SetBurstSample","library.sample","burstSample","burst preview","VISUAL SAMPLE","Visual sample","TEMPORARY B08"})do
        assert(not src:find(marker,1,true),path.." still includes "..marker)
    end
end
print("Burst Review production cleanup: PASS (sample and temporary route removed; offline QA retained)")

-- B09 is a projection inside the existing Comparison page, not another
-- recorder. Compare only compatible evidence and never sum double overlap.
local function Recorded(spec,windows)
    return {client="retail",scope="LOCAL",elapsed=12000,rows={},
        evidence={class="PRIEST",spec=spec,build="71263",burst={version=1,reads=8,gaps=0,omitted=0,windows=windows}}}
end
local function Win(id,start,finish,status,started)
    return {id=id,start=start,finish=finish,status=status or "ended",started=started~=false}
end
local a=Recorded(258,{Win(194249,1000,9000),Win(10060,2000,6000),Win(190319,3000,7000)})
local b=Recorded(258,{Win(194249,2000,8000,"boundary"),Win(10060,3000,4000)})
local analysis={activations={},samples={}}
local m=B.Compare(a,b,analysis,analysis)
local map={};for _,v in ipairs(m.rows)do map[v.id]=v end
assert(#m.rows==3 and map[194249].left.span==8000 and map[194249].left.overlap==5000)
assert(map[194249].right.span==6000 and not map[194249].right.complete and map[194249].right.overlap==1000)
assert(map[190319].right==nil and map[194249].left.ms==1000)
b.evidence.spec=257;assert(#B.Compare(a,b,analysis,analysis).rows==0);b.evidence.spec=258
b.evidence.build="1";assert(#B.Compare(a,b,analysis,analysis).rows==0);b.evidence.build="71263"
local backup=b.evidence.burst;b.evidence.burst=nil;assert(#B.Compare(a,b,analysis,analysis).rows==0);b.evidence.burst=backup
b.evidence.burst.windows={};b.rows={{id=228260,ms=2000,event="success"}}
m=B.Compare(a,b,analysis,analysis)
for _,v in ipairs(m.rows)do if v.id==194249 then assert(v.right.activation and v.right.span==nil and v.right.overlap==nil)end end
assert(a.evidence.burst.windows[1].span==nil)
print("Burst Comparison: PASS (scope/build/spec, first observed windows, partial data, overlap union, missing values, read-only projection)")
