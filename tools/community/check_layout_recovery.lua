-- Offline layout adjustment/undo contract, not live appearance proof.
local ns={}
assert(loadfile("addon/DuelsReimagined/Core/RuntimeSafety.lua"))("DuelsReimagined",ns)
local W,H=1000,800
UIParent={GetWidth=function()return W end,GetHeight=function()return H end}
local combat,editor,busy,duel=false,false,false,false
InCombatLockdown=function()return combat end
ns.DuelDetection={GetSnapshot=function()return {scope="LOCAL",state=duel and "accepted" or "idle"}end}
ns.EditMode={IsActive=function()return editor end}
ns.Diagnostics={IsRunning=function()return busy end}
local x,y,scale=.99,.5,1
local writes=0
ns.Settings={
 Get=function(k)if k=="iconMode" then return "minimap" elseif k=="boundaryCompass" then return true end end,
 GetVisualLayout=function(k)if k=="countdown" then return x,y,scale,true end end,
 SetVisualLayout=function(k,a,b,c)assert(k=="countdown");x,y,scale=a,b,c;writes=writes+1;return true end,
 ClampVisualLayout=function(a,b,c,w,h,bw,bh)
     return math.max(bw*c/(2*w),math.min(1-bw*c/(2*w),a)),math.max(bh*c/(2*h),math.min(1-bh*c/(2*h),b)),c
 end,
 GetDuelHUDPosition=function()return .3,.5 end,
 GetWindowSize=function()return nil end}
ns.DuelCountdown={LayoutSize=function()return 200,100 end}
assert(loadfile("addon/DuelsReimagined/UI/LayoutRecovery.lua"))("DuelsReimagined",ns)
local L=ns.LayoutRecovery
local p=L.Preview()
assert(#p.items==1 and p.items[1].key=="countdown" and p.items[1].after[1]==.9)
assert(writes==0 and L.Health()=="WARN")
assert(L.Report(p,1):find("Before:",1,true))
local translated=L.Report(p,1,function(v)return v=="Duel countdown" and "Dvikovos atskaita" or v end,
    function(v,...)return string.format(v=="Before: %s" and "Prieš: %s" or v,...)end)
assert(translated:find("Prieš:",1,true) and translated:find("Dvikovos atskaita",1,true))
assert(p.items[1].label=="Duel countdown" and writes==0 and L.Health()=="WARN")
for _,k in ipairs({"combat","duel","editor","busy"})do
 if k=="combat" then combat=true elseif k=="duel" then duel=true elseif k=="editor" then editor=true else busy=true end
 assert(not L.Apply(p.items[1]) and writes==0)
 combat,duel,editor,busy=false,false,false,false
end
W=900;assert(not L.Apply(p.items[1]) and writes==0);W=1000
x=.98;assert(not L.Apply(p.items[1]) and writes==0);x=.99
local forged=L.Preview().items[1];forged.after[1]=.1
assert(not L.Apply(forged) and writes==0)
assert(L.Apply(L.Preview().items[1]) and writes==1 and x==.9 and L.CanUndo())
assert(L.Health()=="PASS")
combat=true;assert(not L.Undo() and writes==1);combat=false
assert(L.Undo() and writes==2 and x==.99 and not L.CanUndo())
assert(L.Apply(L.Preview().items[1]))
x=.8;assert(not L.Undo() and x==.8 and writes==3)
assert(not L.CanUndo() and #L.Preview().items==0)
W=0;assert(L.Health()=="SKIP" and not L.Preview().available)
print("Layout recovery: PASS (preview, narrow write, stale/forged plan, combat/duel/editor/scan gates, undo, newer edit preserved)")
