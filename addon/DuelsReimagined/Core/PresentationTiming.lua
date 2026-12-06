local _,ns=...
-- Cosmetic timing policy only. The existing renderers, motion driver, cue
-- owner and duel deadlines remain authoritative.
local T={};ns.PresentationTiming=T
local scopes={"victory","defeat","ranked","achievement","promotion","notification","fight"}
local valid={}
for _,key in ipairs(scopes)do valid[key]=true end
local presets={
    original={entry=100,hold=100,exit=100,enterStyle="original",exitStyle="original"},
    competitive={entry=65,hold=75,exit=65,enterStyle="impact",exitStyle="fade"},
    cinematic={entry=135,hold=125,exit=140,enterStyle="fade",exitStyle="retract"},
}
local entryStyles={original=true,fade=true,impact=true}
local exitStyles={original=true,fade=true,retract=true}
local function Clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
local function Rate(v)
    return type(v)=="number" and v==v and v>=50 and v<=150 and v%1==0
end
local function Copy(p)
    return {preset=p.preset,entry=p.entry,hold=p.hold,exit=p.exit,enterStyle=p.enterStyle,exitStyle=p.exitStyle}
end
function T.Preset(key)
    local p=presets[key]
    if not p then return nil end
    local out=Copy(p);out.preset=key;return out
end
function T.Default()
    return {version=1,global=T.Preset("original"),effects={}}
end
local function Clean(p)
    if type(p)~="table" then return nil end
    if presets[p.preset] then return T.Preset(p.preset) end
    if p.preset~="custom" or not Rate(p.entry) or not Rate(p.hold) or not Rate(p.exit) or
        not entryStyles[p.enterStyle] or not exitStyles[p.exitStyle] then return nil end
    return Copy(p)
end
function T.Validate(config)
    if type(config)~="table" or config.version~=1 or type(config.effects)~="table" then return nil end
    local global=Clean(config.global)
    if not global then return nil end
    local out={version=1,global=global,effects={}}
    for key,p in pairs(config.effects)do
        if not valid[key] then return nil end
        local v=Clean(p);if not v then return nil end
        out.effects[key]=v
    end
    return out
end
function T.Profile(scope,config)
    if not valid[scope] and scope~="all" then return T.Preset("original") end
    if not config then
        local S=ns.Settings
        config=S and S.GetPresentationTiming and S.GetPresentationTiming() or T.Default()
    end
    return Clean((config.effects and config.effects[scope]) or config.global) or T.Preset("original")
end
function T.IsNotification(scope)
    return scope=="notification" or scope=="achievement" or scope=="promotion"
end
function T.NotificationScope(kind)
    if kind=="warning" or kind=="tournament" then return "protected" end
    if kind=="achievement" or kind=="promotion" then return kind end
    return "notification"
end
-- Base times belong to the existing renderer. Fixed stages normalize the
-- three phases inside their original deadline, never changing the clock.
function T.Plan(scope,entry,hold,exit,config,minimumHold)
    local p=T.Profile(scope,config)
    local a,b,c=entry*p.entry/100,hold*p.hold/100,exit*p.exit/100
    if scope=="ranked" then
        a=math.min(entry+hold,math.max(.06,a));b=entry+hold-a;c=0
    elseif scope=="fight" then
        local factor=(entry+hold+exit)/(a+b+c)
        a,b,c=a*factor,b*factor,c*factor
    elseif T.IsNotification(scope) then
        b=math.max(hold,b,entry+hold-a)
    elseif minimumHold then
        b=math.max(math.min(hold,minimumHold),b)
    end
    return {entry=a,hold=b,exit=c,total=a+b+c,enterStyle=p.enterStyle,exitStyle=p.exitStyle,
        original=p.preset=="original"}
end
function T.Shape(p,style,exiting)
    p=Clamp(p,0,1)
    if exiting then
        if style=="retract" then return p*p end
    elseif style=="impact" then return 1-(1-p)^2
    elseif style=="fade" then return p^1.25 end
    return p
end
local function Smooth(p)return p*p*(3-2*p)end
function T.Envelope(plan,elapsed,reduced)
    if reduced then return 1,false end
    if elapsed<plan.entry and plan.entry>0 then
        return T.Shape(Smooth(Clamp(elapsed/plan.entry,0,1)),plan.enterStyle,false),false
    end
    local remaining=plan.total-elapsed
    if remaining<plan.exit and plan.exit>0 then
        return T.Shape(Smooth(Clamp(remaining/plan.exit,0,1)),plan.exitStyle,true),true
    end
    return 1,false
end
-- Map FIGHT's decorative choreography to the chosen phase proportions.
-- The endpoints and stage duration remain fixed; countdown numbers are untouched.
function T.FightProgress(p,plan)
    if not plan or plan.original then return p end
    local elapsed=Clamp(p,0,1)*plan.total
    if elapsed<plan.entry then
        return .25*T.Shape(elapsed/plan.entry,plan.enterStyle,false)
    elseif elapsed<plan.entry+plan.hold then
        return .25+.50*(elapsed-plan.entry)/plan.hold
    end
    return 1-.25*T.Shape(Clamp((plan.total-elapsed)/plan.exit,0,1),plan.exitStyle,true)
end
function T.ResultScale(p,style,exiting,reduced)
    return not reduced and exiting and style=="retract" and .96+.04*Clamp(p,0,1) or 1
end
function T.ResultLayers(p,style)
    if style=="fade" then return 1,1,1,1 end
    return math.min(1,p*1.8),math.min(1,p*1.6),Clamp((p-.12)*1.7,0,1),Clamp((p-.34)*1.6,0,1)
end
-- Studio sample bases mirror the original presentation, not duel evidence.
function T.PreviewPlan(scope,config)
    if scope=="ranked" then return T.Plan(scope,.68,.27,0,config) end
    if scope=="fight" then return T.Plan(scope,.225,.45,.225,config) end
    if scope=="achievement" then return T.Plan(scope,.32,8.426094-.32,.19,config) end
    if scope=="promotion" then return T.Plan(scope,.32,10.04-.32,.19,config) end
    if scope=="notification" then return T.Plan(scope,.32,7-.32,.19,config) end
    if scope=="protected" then return T.Plan(scope,.32,3.227750-.32,.19,config) end
    return T.Plan(scope,.68,4.62,.55,config,2.5)
end
