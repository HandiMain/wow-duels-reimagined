local _,ns=...
-- A passive countdown skin. DuelCountdown supplies the exact cycle, clock,
-- selected font, audio and cancellation. Nothing here listens for duels.
local Q={}
ns.QuickDraw=Q
local function L(key)return ns.Localization and ns.Localization.Text(key) or key end
local function F(key,n)return (ns.Localization and ns.Localization.Format or string.format)(key,n)end
local function preferences()
    local db=_G.DuelsReimaginedCharacterPreferences
    local p=type(db)=="table" and db.preferenceV1
    if type(p)=="table" and p.version==1 and type(p.values)=="table" then return db end
end
function Q.Enabled(context)
    if context=="countdown" then return false end
    local db=preferences()
    if not db then return true end
    local key=context=="ranked" and "rankedIntro" or context=="showdown" and "showdownIntro"
    if key and db[key]~=nil then return db[key]==true end
    return db.quickDrawV1~=false
end
function Q.Set(value,context)
    local db=preferences()
    if not db or type(value)~="boolean" then return end
    if context=="ranked" then db.rankedIntro=value
    elseif context=="showdown" then db.showdownIntro=value
    elseif not context then db.quickDrawV1=value end
end
local function score(v)return type(v)=="number" and v>=0 and v<math.huge and v%1==0 end
local function series(d,s)
    if not s or not score(s.score) or not score(s.opponentScore) then return end
    local best=s.bestOf
    if best~=1 and best~=3 and best~=5 then return end
    local limit=(best-1)/2
    if s.score>limit or s.opponentScore>limit or best==1 then return end
    d.left,d.right=s.score,s.opponentScore
    d.caption=F("Best of %d",best)
    if s.score==limit and s.opponentScore==limit then
        d.caption=L("Final round");d.note=L("Next win takes the series.")
    end
end
function Q.Sample(scenario,round)
    local d={{name="Handi",class="MAGE"},{name="Thornblade",class="WARRIOR"},quick=true,title="RANKED DUEL"}
    if scenario=="showdown" then
        d.title="SHOWDOWN"
        if round then d.caption=F("ROUND %d",round)
        else series(d,{bestOf=5,score=2,opponentScore=2}) end
    elseif scenario=="final" or scenario=="tournament" then
        d.title=scenario=="final" and "CHAMPIONSHIP FINAL" or "TOURNAMENT MATCH"
        series(d,{bestOf=3,score=1,opponentScore=1})
    elseif scenario=="unranked" then return nil
    elseif scenario=="placement" then d.title="PLACEMENT MATCH"
    else
        d.caption=L(scenario=="rematch" and "THE REMATCH" or "Rivalry")
        d.left,d.right,d.note=12,8,F("%d wins in a row",3)
    end
    return d
end
function Q.Live(d,snap,read)
    local a=snap.active
    d.quick=true
    if a.duelMode=="showdown" then
        d.title="SHOWDOWN";d.caption=F("ROUND %d",a.showdownRound)
        local s=ns.ShowdownSession and read(ns.ShowdownSession.GetSnapshot)
        if s and s.scope=="SHOWDOWN" and s.id and s.id==a.showdownSession and s.round==a.showdownRound
            and s.peer and s.peer.guid==a.opponent.guid and s.peer.guid and s.score and s.opponentScore
            and score(s.score) and score(s.opponentScore) and s.score+s.opponentScore==s.round-1 then
            series(d,s)
            if not d.note then d.caption=F("ROUND %d",s.round) end
        end
        return d
    end
    if a.duelMode=="tournament" then
        local T=ns.TournamentSession
        local p=T and read(T.IsAssignedDuel,snap)==true and read(T.GetProjection)
        if not p or (p.scope~="TOURNAMENT" and p.scope~="PRIVATE_TEST") or p.role~="player"
            or p.held or p.observedDuel~=true or not p.match then return end
        local m=p.match
        d.title=score(m.round) and m.round>0 and m.round==m.roundCount and "CHAMPIONSHIP FINAL" or "TOURNAMENT MATCH"
        series(d,m)
        return d
    end
    if d[1].rank and d[1].rank.provisional then d.title="PLACEMENT MATCH" end
    local hud=ns.DuelHUD
    local guid=a.opponent.guid
    if not hud or not hud.CachedConfrontationHistory or not guid or ns.Settings.Get("duelHUDFamiliar")==false then return d end
    local ok,row,known=pcall(hud.CachedConfrontationHistory,guid)
    if not ok or not known then return d end
    if not row then d.caption=L("FIRST ENCOUNTER");return d end
    if not score(row.wins) or not score(row.losses) or row.total~=row.wins+row.losses or row.total==0 then return d end
    local now=GetServerTime and read(GetServerTime)
    local rematch=type(now)=="number" and type(row.last)=="number" and now>=row.last and now-row.last<=120
    d.caption=L(rematch and "THE REMATCH" or "Rivalry");d.left,d.right=row.wins,row.losses
    local streak=0
    for _,v in ipairs(row.recent or {}) do
        if v~="won" then break end
        streak=streak+1
    end
    if streak>=2 then d.note=F("%d wins in a row",streak) end
    return d
end

local skin="Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\"
local function place(r,parent,x,y,w,h)
    r:ClearAllPoints();r:SetPoint("CENTER",parent,"CENTER",x,y)
    if w then r:SetSize(w,h) end
end
local function align(t)
    if t.SetSnapToPixelGrid and t.SetTexelSnappingBias then
        t:SetSnapToPixelGrid(false);t:SetTexelSnappingBias(0)
    end
end
local function art(p,layer,x,y,w,h,l,t,r,b,ending)
    local a=p:CreateTexture(nil,layer)
    a:SetTexture(skin..(ending and "DuelEnding.png" or "QuickDraw.png"))
    align(a)
    a:SetTexCoord(l/512,r/512,t/512,b/512)
    place(a,p,x,y,w,h)
    return a
end
local function bloom(p,x,y,w,h)
    local a=p:CreateTexture(nil,"BORDER")
    a:SetTexture(skin.."RankReveal\\Bloom.png");a:SetBlendMode("ADD")
    place(a,p,x,y,w,h)
    return a
end
local function text(p,x,y,w,h,size,color)
    local label=ns.Style.Text(p,"",size,color)
    place(label,p,x,y,w,h)
    label:SetWordWrap(false);label:SetJustifyH("CENTER")
    label:SetShadowColor(.04,.02,.02,1);label:SetShadowOffset(1,-2)
    if ns.Style.ConstrainText then ns.Style.ConstrainText(label,w,h,10) end
    return label
end
local gold={1,.87,.61}
local ivory={1,.95,.83}
local colors={MAGE={.28,.75,1},WARRIOR={1,.46,.19},DEATHKNIGHT={.42,.77,1},DEMONHUNTER={.72,.36,.95}}
local function side(p,sign)
    local f=CreateFrame("Frame",nil,p);f:SetSize(304,112);f:EnableMouse(false)
    local wash=bloom(f,sign*34,0,426,161)
    local light=bloom(f,sign*65,0,177,142)
    local icon=f:CreateTexture(nil,"ARTWORK")
    align(icon)
    place(icon,f,sign*65,0,60,60)
    if f.CreateMaskTexture and icon.AddMaskTexture then
        local mask=f:CreateMaskTexture()
        if mask then mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask");mask:SetAllPoints(icon);icon:AddMaskTexture(mask) end
    end
    art(f,"OVERLAY",sign*65,0,128,94,0,0,512,376)
    local name=text(f,-sign*63,10,148,30,23,ivory)
    local class=text(f,-sign*63,-15,148,20,14,ivory)
    local function fill(v)
        local key=v.class
        local c=key and RAID_CLASS_COLORS and RAID_CLASS_COLORS[key]
        local tone=colors[key] or c and {c.r,c.g,c.b} or gold
        local r,g,b=unpack(tone)
        wash:SetVertexColor(r,g,b);light:SetVertexColor(r,g,b)
        wash:SetAlpha(.44);light:SetAlpha(.82)
        name:SetText(v.name);name:SetTextColor(.43+r*.57,.43+g*.57,.43+b*.57)
        if key and ns.ClassMatchupsUI then
            ns.ClassMatchupsUI.PaintClassIcon(icon,key)
            class:SetText(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[key] or "")
        else
            icon:SetTexture(skin.."DuelResultStatIcons.tga");icon:SetTexCoord(0,.5,0,.5);icon:Show()
            class:SetText("")
        end
        return tone
    end
    return {fill=fill,frame=f,sign=sign}
end
local function clamp(n)return math.max(0,math.min(1,n))end
function Q.New(parent,name)
    local f=CreateFrame("Frame",name,parent)
    f:SetSize(736,300);f:EnableMouse(false);f:SetPoint("CENTER")
    art(f,"BACKGROUND",0,-14,845,330,0,352,512,512,true)
    art(f,"BACKGROUND",0,0,694,3,0,322,512,346,true):SetAlpha(.58)
    art(f,"ARTWORK",-184,65,112,10,144,400,504,432)
    art(f,"ARTWORK",184,65,112,10,504,400,144,432)
    local title=text(f,0,65,246,28,21,gold)
    local left,right=side(f,-1),side(f,1)
    local band=art(f,"ARTWORK",0,-84,460,40,0,256,512,320,true)
    local one=text(f,-108,-84,64,33,26,{.62,.88,1})
    local two=text(f,108,-84,64,33,26,{1,.74,.5})
    local caption=text(f,0,-84,142,24,13,gold)
    local note=text(f,0,-117,388,24,15,ivory)
    local flash=bloom(f,0,0,387,136);flash:SetVertexColor(1,.65,.25)
    local halo=art(f,"ARTWORK",0,0,92,92,0,376,136,512)
    f.numberHalo=halo
    local vs=text(f,0,0,78,59,39,gold)
    local sparks={}
    for i=1,16 do sparks[i]=bloom(f,0,0,7,5) end
    local prior,lastEntry,lastVS
    function f.Bind(d)
        if d~=prior then
            prior=d
            local a,b=left.fill(d[1]),right.fill(d[2])
            for i,t in ipairs(sparks) do t:SetVertexColor(unpack(i%3==0 and gold or i%2==0 and a or b)) end
            title:SetText(L(d.title))
            band:SetShown(d.caption~=nil)
            caption:SetText(d.caption or "");note:SetText(d.note or "")
            one:SetText(d.left and tostring(d.left) or "");two:SetText(d.right and tostring(d.right) or "")
        end
        f:Show()
        return f
    end
    function f.Draw(t,still,standby)
        local p=still and 1 or clamp(t/.38)
        local fade=still and 1 or clamp((3-t)/.26)
        local dx=185*(1-p)^3-11*math.sin(math.pi*p)
        f:SetAlpha(fade)
        if lastEntry~=p then
            lastEntry=p
            place(left.frame,f,-188-dx,0);place(right.frame,f,188+dx,0)
            local enter=clamp(p*2)
            left.frame:SetAlpha(enter);right.frame:SetAlpha(enter)
        end
        local read=still and 1 or clamp((t-.18)/.3)
        one:SetAlpha(read);two:SetAlpha(read);caption:SetAlpha(read);band:SetAlpha(read);note:SetAlpha(read)
        local hit=still and 1 or clamp((t-.18)/.72)
        flash:SetAlpha(math.sin(hit*math.pi)^2*.65)
        for i,s in ipairs(sparks) do
            local k=clamp(hit*1.3-i%4*.09)
            s:SetAlpha(still and 0 or math.sin(k*math.pi))
            if k>0 and k<1 then
                place(s,f,(i%2==0 and -1 or 1)*(1-(1-k)^3)*(55+i*13%148),k*(i*23%85-42))
            end
        end
        if lastVS~=standby then lastVS=standby;vs:SetText(standby and "VS" or "") end
        local pulse=still and 0 or (1-clamp((t%1)/.27))^3
        halo:SetAlpha(.87+.13*pulse)
        return fade
    end
    return f
end
