-- Exercise the exact production marker helper in isolation. No native WoW API calls.
local source=assert(io.open(arg[1] or "addon/DuelsReimagined/UI/TournamentHUD.lua","rb"))
local code=source:read("*a");source:close()
local first=assert(code:find("local worldColors=",1,true))
local last=code:find("local function Paint(m)",first,true) or (#code+1)
code=code:sub(first,last-1)
local checks=0
local function Check(value,why) assert(value,why);checks=checks+1 end
for _,client in ipairs({"forever","retail"}) do
    local function noop()end
    local methods={SetSize=noop,EnableMouse=noop,SetAllPoints=noop,SetColorTexture=noop,SetPoint=noop,SetJustifyH=noop,ClearAllPoints=noop,SetFrameLevel=noop,SetIgnoreParentScale=noop}
    function methods:SetAlpha(v) self.alpha=v end
    function methods:Hide() self.shown=false;if self.onhide then self.onhide(self) end end
    function methods:Show() self.shown=true end
    function methods:IsShown()return self.shown end
    function methods:IsForbidden()return self.forbidden==true end
    function methods:GetFrameLevel()return 4 end
    function methods:SetTexture(v) self.texture=v end
    function methods:SetParent(v) if v.refuseParent then error("restricted anchor")end;self.parent=v end
    function methods:HookScript(event,fn) assert(event=="OnHide");self.onhide=fn end
    local function Frame(parent) return setmetatable({parent=parent,shown=true},{__index=methods}) end
    function methods:CreateTexture()return Frame(self)end
    local root=Frame();local ids,plates,enumeration={},{},{}
    local state={combat=false,inside=false,me="Player-1-VIEW",duel={state="idle"},scans=0,frames=0}
    local function Plate(token,guid,class)
        local p=Frame();p.namePlateUnitToken=token;plates[token]=p
        ids[token]={guid=guid,class=class};enumeration[#enumeration+1]=p
        return p
    end
    local a,b,c,d="Player-1-A","Player-1-B","Player-1-C","Player-1-D"
    local pa=Plate("nameplate1",a,"WARRIOR")
    local pb=Plate("nameplate2",b,"MAGE")
    local pc=Plate("nameplate3",c,"PRIEST")
    local pd=Plate("nameplate4",d,"ROGUE")
    local env=setmetatable({B={},root=root,observedUnits={},editing=false,unpack=table.unpack or unpack,
        ns={Group={ReadPlayerIdentity=function()return {guid=state.me}end},DuelDetection={GetSnapshot=function()return state.duel end}},
        Safety={Plain=function(v,_,kind)if type(v)==kind then return v end end,Length=function(v,n)if type(v)=="table" and #v<=n then return #v end end},
        S={Text=function()return Frame()end},CreateFrame=function(_,_,parent)state.frames=state.frames+1;return Frame(parent)end,
        Identity=function(token,guid,removed)if token~=removed and ids[token] and ids[token].guid==guid then return ids[token] end end,
        Read=function(fn,...)if type(fn)~="function" then return nil end;local ok,v=pcall(fn,...);if ok then return v end end,
        InCombatLockdown=function()return state.combat end,IsInInstance=function()return state.inside end,
        C_NamePlate={GetNamePlateForUnit=function(token,forbidden)assert(forbidden==false);return plates[token]end,GetNamePlates=function()state.scans=state.scans+1;return enumeration end}}, {__index=_G})
    local refresh,markers=assert(load(code.."\nreturn RefreshWorldMarkers,worldMarkers", "@production-world-markers", "t", env))()
    local m={scope="PUBLIC_SPECTATOR",spectating=true,leftGuid=a,rightGuid=b}
    local function Visible(i,plate)return markers[i] and markers[i].shown and markers[i].alpha==1 and markers[i].parent==plate end
    local function Hidden(i)return not markers[i] or (not markers[i].shown and markers[i].alpha==0 and markers[i].boundGuid==nil) end
    refresh(nil);Check(state.frames==0,client.." lazy inactive")
    refresh(m);Check(Visible(1,pa) and Visible(2,pb) and state.frames==2,client.." exact pair")
    Check(markers[1].classIcon.texture=="Interface\\Icons\\ClassIcon_WARRIOR",client.." class")
    env.observedUnits={{unit="nameplate1"},{unit="nameplate2"}};local scans=state.scans
    refresh(m);Check(state.scans==scans and state.frames==2,client.." reuse existing tokens")
    refresh(m,"nameplate1");Check(Hidden(1) and Visible(2,pb),client.." removed token excluded even if still enumerated")
    refresh(m);Check(Visible(1,pa),client.." returns")
    ids.nameplate1={guid="Player-1-X",class="HUNTER"};refresh(m)
    Check(Hidden(1) and Visible(2,pb),client.." recycled token")
    ids.nameplate1={guid=a,class="WARRIOR"};pb.forbidden=true;refresh(m)
    Check(Visible(1,pa) and Hidden(2),client.." forbidden plate")
    pb.forbidden=false;pb.shown=false;refresh(m);Check(Hidden(2),client.." hidden plate")
    pb.shown=true;m.leftGuid=c;m.rightGuid=d;refresh(m)
    Check(Visible(1,pc) and Visible(2,pd) and state.frames==2,client.." switch match reuses two frames")
    m.confirmedWinner="Three";refresh(m);Check(Hidden(1) and Hidden(2),client.." match ended")
    m.confirmedWinner=nil;m.scope="OBSERVED";refresh(m);Check(Hidden(1) and Hidden(2),client.." manual local watch excluded")
    m.scope="TOURNAMENT";state.me=c;refresh(m);Check(Hidden(1) and Hidden(2),client.." fighter excluded")
    state.me="Player-1-VIEW";m.own=true;refresh(m);Check(Hidden(1) and Hidden(2),client.." own match excluded")
    m.own=false;refresh(m);Check(Visible(1,pc) and Visible(2,pd),client.." host broadcast")
    state.combat=true;refresh(m);Check(Hidden(1) and Hidden(2),client.." combat hide")
    state.combat=false;state.inside=true;refresh(m);Check(Hidden(1) and Hidden(2),client.." instance restriction")
    state.inside=false;env.editing=true;refresh(m);Check(Hidden(1) and Hidden(2),client.." edit mode")
    env.editing=false;state.duel={state="challenge",challenge={}};refresh(m);Check(Hidden(1) and Hidden(2),client.." pending duel")
    state.duel={state="idle"};pd.refuseParent=true;refresh(m);Check(Visible(1,pc) and Hidden(2),client.." anchor failure contained")
    pd.refuseParent=false;refresh(m);root:Hide();Check(Hidden(1) and Hidden(2),client.." root hide cleanup")
    root:Show();refresh(m);env.B.ClearWorldMarkers();Check(Hidden(1) and Hidden(2) and markers[1].parent==root and markers[2].parent==root,client.." explicit stop cleanup")
end
print("PASS: "..checks.." isolated world marker checks across both mocked client profiles")
