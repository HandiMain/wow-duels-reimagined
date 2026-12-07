local _,ns=...
-- Formatting only: no persistence, chat sends, discovery or tournament authority.
local S={CHAT_BYTES=240};ns.CommunitySharing=S
local safe=ns.RuntimeSafety
local function Plain(v,kind) return safe.Plain(v,nil,kind) end
local function Clean(v)
    v=Plain(v,"string")
    if not v then return "" end
    return (v:gsub("[%c|%[%]{}]"," "):gsub("@"," at "):gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function Whole(v,lo,hi)
    return Plain(v,"number") and v>=lo and v<=hi and v==math.floor(v)
end
local function Cut(s,n)
    if #s<=n then return s end
    local i=math.max(0,n)
    while i>0 do
        local b=s:byte(i+1)
        if not b or b<128 or b>=192 then break end
        i=i-1
    end
    return s:sub(1,i)
end
local function Trim(s,n)
    if #s<=n then return s end
    return Cut(s,math.max(0,n-3)):gsub("%s+$","").."..."
end
local labels={normal="PvE",pvp="PvP",rp="RP",["rp-pvp"]="RP-PvP",retail="Retail"}
local function Community(ad)
    if not ns.CompetitiveScope.Key(ad) then return nil end
    return (ad.client=="retail" and "Retail" or "Forever "..labels[ad.ruleset]).." "..ad.region.." "..ad.faction
end
local function KnownName(p,id)
    local s=Clean(id and p.names and p.names[id])
    if s~="" and s~="Unknown" and s~="Unknown player" then return s end
end
local function Add(m,key,label,detail) m.options[#m.options+1]={key=key,label=label,detail=detail} end
local function Event(p,reported)
    if type(p)~="table" or p.scope~="TOURNAMENT" or type(p.event)~="table" then return nil end
    local ad=p.event;local d=ad.draft
    if type(d)~="table" then return nil end
    local name,venue,host,community=Clean(d.name),Clean(d.location),Clean(ad.organizer),Community(ad)
    if name=="" or venue=="" or host=="" or not community or type(ad.id)~="string" or ad.id=="" or
        not Whole(d.startAt,1,4102444800) or not Whole(d.registrationClosesAt,1,d.startAt) or
        not Whole(d.capacity,4,64) or not Whole(ad.count,0,d.capacity) or
        not (d.bestOf==1 or d.bestOf==3 or d.bestOf==5) or type(d.startUTC)~="string" or
        not d.startUTC:match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d$") then return nil end
    local m={kind="event",id=ad.id,name=name,venue=venue,host=host,community=community,utc=d.startUTC.." UTC",
        epoch=d.startAt,capacity=d.capacity,count=ad.count,slots=d.capacity-ad.count,best=d.bestOf,options={},
        reported=reported==true,rules=Clean(d.rules),minLevel=d.minLevel,maxLevel=d.maxLevel}
    if ns.TournamentState and ns.TournamentState.GetSchedulePreview then
        local times=ns.TournamentState.GetSchedulePreview(d.startUTC,d.closeBefore)
        m.localStart=times and times.starts
    end
    local b=p.bracket
    if ad.state=="cancelled" then
        if p.role=="host" and not b then Add(m,"cancelled","Cancelled","Tournament cancelled") end
    elseif b and b.state=="completed" then
        local winner=KnownName(p,b.champion)
        if p.finalized==true and winner then Add(m,"champion","Champion","Congratulations to "..winner.."!");m.winner=winner end
    elseif b then
        if b.state=="running" and not p.held and not p.offline and not b.dispute then
            local last=b.rounds and b.rounds[#b.rounds]
            local match=last and last[1]
            local a,c=match and KnownName(p,match.a),match and KnownName(p,match.b)
            if match and match.state=="ready" and a and c then
                Add(m,"final","Grand Final",a.." vs "..c)
            end
        end
        if #m.options==0 and b.state=="running" and not p.held and not p.offline and not b.dispute then
            Add(m,"progress","In Progress","Tournament in progress")
        end
    elseif ad.state=="open" and Whole(p.now,1,4102444800) then
        m.joinable=p.now<d.registrationClosesAt and p.now<d.startAt and m.slots>0
        if m.joinable then
            Add(m,"registration","Registration Open","Registration open")
            if m.slots<=3 then Add(m,"spots","Last Spots",m.slots==1 and "1 spot left" or m.slots.." spots left") end
        end
        if p.now<d.startAt and d.startAt-p.now<=900 then
            Add(m,"soon","Starting Soon","Scheduled start in "..math.ceil((d.startAt-p.now)/60).." min")
        end
        if #m.options==0 then
            if p.now>=d.startAt then Add(m,"scheduled","Start Reached","Scheduled start reached")
            elseif p.now>=d.registrationClosesAt then Add(m,"closed","Registration Closed","Registration closed")
            elseif m.slots==0 then Add(m,"full","Registration Full","Registration full") end
        end
    end
    if #m.options==0 then return nil end
    return m
end
function S.FromProjection(p)
    return Event(p,p and p.role~="host")
end
-- Called only from the actual group discovery model, not the rehearsal catalog.
function S.FromListing(ad,now)
    return Event({scope="TOURNAMENT",role="player",event=ad,now=now},true)
end
function S.FromArchive(r)
    if type(r)~="table" or r.scope~="TOURNAMENT" or type(r.board)~="table" or r.board.scope~="TOURNAMENT" then return nil end
    return Event({scope="TOURNAMENT",event=r.board.event,bracket=r.board.bracket,names=r.board.names,finalized=true},false)
end
function S.Addon() return {kind="addon",name="Duels Reimagined",options={{key="addon",label="Share Addon",detail="Your dueling companion"}}} end
local function Choice(m,key)
    for _,v in ipairs(m.options or {}) do if v.key==key then return v end end
end
function S.HasChoice(m,key) return m and Choice(m,key)~=nil end
local project="https://github.com/HandiMain/wow-duels-reimagined"
local function AddonMessage(format)
    if format=="discord" then
        return "Duels Reimagined - your World of Warcraft dueling companion.\nRanked duels, community tournaments, duelist profiles, achievements and combat review.\nProject: "..project
    elseif format=="short" then
        return "Duels Reimagined: Ranked duels, tournaments, profiles and combat review. Find the project on GitHub!"
    end
    return "Duels Reimagined: Build your dueling career with ranked duels, tournaments, profiles, achievements and combat review. Find Duels Reimagined on GitHub!"
end
function S.Build(m,key,format,intro)
    if type(m)~="table" or (format~="chat" and format~="short" and format~="discord" and format~="addon") then return nil end
    local c=Choice(m,key);if not c then return nil end
    intro=Cut(Clean(intro),80)
    if m.kind=="addon" or format=="addon" then
        local text=AddonMessage(format)
        if intro~="" then text=text..(format=="discord" and "\n" or " ")..intro end
        if format~="discord" and #text>S.CHAT_BYTES then return Trim(text,S.CHAT_BYTES),true end
        return text,false
    end
    local registration=key=="registration" or key=="spots" or key=="soon" and m.joinable
    local schedule=key~="champion" and key~="final" and key~="progress" and key~="cancelled"
    local status=c.detail..(m.reported and (key=="spots" and " (reported)" or "") or "")
    local counts=m.count.."/"..m.capacity.." registered"..(m.reported and " (reported)" or "")
    if format=="discord" then
        local out={"Duels Reimagined - "..m.name,status,m.community,"1v1 - Best of "..m.best}
        if schedule then
            out[#out+1]="Scheduled: <t:"..m.epoch..":F> ("..m.utc..")"
            out[#out+1]="Venue: "..m.venue
            out[#out+1]=counts
        end
        if registration then
            if Whole(m.minLevel,1,255) or Whole(m.maxLevel,1,255) then
                out[#out+1]="Levels: "..(Whole(m.minLevel,1,255) and m.minLevel or "Any").." - "..(Whole(m.maxLevel,1,255) and m.maxLevel or "Any")
            end
            if m.rules~="" then out[#out+1]="Rules: "..m.rules end
            out[#out+1]="Group with "..m.host.."; find the event in Duels Reimagined > Tournaments > Browse."
        else out[#out+1]="Organizer: "..m.host end
        if intro~="" then out[#out+1]=intro end
        out[#out+1]="Project: "..project
        return table.concat(out,"\n"),false
    end
    local function Render(name,venue,extra,compact)
        local out={"Duels Reimagined: "..name.." - "..status..".",m.community..".","1v1 Bo"..m.best.."."}
        if schedule then out[#out+1]=m.utc..".";out[#out+1]=compact and (m.count.."/"..m.capacity..(m.reported and " reported." or ".")) or counts.."." end
        if schedule and venue~="" then out[#out+1]=venue.."." end
        if registration then out[#out+1]="Group with "..m.host.."; Tournaments > Browse." end
        if extra~="" then out[#out+1]=extra end
        return table.concat(out," ")
    end
    local compact=format=="short"
    local text=Render(m.name,compact and "" or m.venue,intro,compact)
    if #text<=S.CHAT_BYTES then return text,false end
    local shorter=Render(m.name,compact and "" or Trim(m.venue,30),"",true)
    if #shorter>S.CHAT_BYTES then shorter=Render(m.name,"","",true) end
    if #shorter>S.CHAT_BYTES then
        local room=math.max(8,#m.name-(#shorter-S.CHAT_BYTES))
        shorter=Render(Trim(m.name,room),"","",true)
    end
    if #shorter>S.CHAT_BYTES then
        -- Do not cut an organizer's actual name or the registration route.
        if registration then return nil end
        shorter=Trim(shorter,S.CHAT_BYTES)
    end
    return shorter,true
end
-- Explicit handoff only. Never send or replace an existing Blizzard draft.
function S.ChatAvailable()
    local ok,combat=safe.ReadFive(InCombatLockdown)
    if not ok or combat~=false then return false,"Leave combat to open chat." end
    local lock=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(lock)=="function" then
        local readable,locked=safe.ReadFive(lock)
        if not readable or locked~=false then return false,"Chat is restricted right now." end
    end
    local active=(ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    local open=(ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if type(active)~="function" or type(open)~="function" then return false,"Use Copy instead; native chat is unavailable." end
    local readable,box=safe.ReadFive(active)
    if not readable or box~=nil then return false,"Finish or close your current chat draft first." end
    return true
end
function S.OpenChat(text)
    if type(text)~="string" or text=="" or #text>S.CHAT_BYTES or text:find("[%c|]") or text:sub(1,1)=="/" then return false,"Use Copy for this message." end
    local allowed,why=S.ChatAvailable()
    if not allowed then return false,why end
    local open=(ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    local ok=pcall(open,text)
    if not ok then return false,"Native chat could not open. Use Copy instead." end
    return true
end
