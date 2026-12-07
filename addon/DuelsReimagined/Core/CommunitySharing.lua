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
local function Event(p,reported,rehearsal)
    if type(p)~="table" or (p.scope~="TOURNAMENT" and not (rehearsal==true and p.scope=="SIMULATED")) or type(p.event)~="table" then return nil end
    local ad=p.event;local d=ad.draft
    if type(d)~="table" then return nil end
    local name,venue,host,community=Clean(d.name),Clean(d.location),Clean(ad.organizer),Community(ad)
    if name=="" or venue=="" or host=="" or not community or type(ad.id)~="string" or ad.id=="" or
        not Whole(d.startAt,1,4102444800) or not Whole(d.registrationClosesAt,1,d.startAt) or
        not Whole(d.capacity,4,64) or not Whole(ad.count,0,d.capacity) or
        not (d.bestOf==1 or d.bestOf==3 or d.bestOf==5) or type(d.startUTC)~="string" or
        not d.startUTC:match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d$") then return nil end
    local m={kind="event",id=ad.id,name=name,venue=venue,host=host,community=community,utc=d.startUTC.." UTC",
        epoch=d.startAt,closes=d.registrationClosesAt,capacity=d.capacity,count=ad.count,slots=d.capacity-ad.count,best=d.bestOf,options={},
        reported=reported==true,rules=Clean(d.rules),rulesKnown=Plain(d.rules,"string")~=nil,minLevel=d.minLevel,maxLevel=d.maxLevel}
    if ns.TournamentState and ns.TournamentState.GetSchedulePreview then
        local times=ns.TournamentState.GetSchedulePreview(d.startUTC,d.closeBefore)
        m.localStart=times and times.starts
    end
    if ns.TournamentState and ns.TournamentState.MeetingText then
        m.meeting=ns.TournamentState.MeetingText(d.meeting)
        m.meetingShort=ns.TournamentState.MeetingText(d.meeting,true)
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
function S.FromRehearsal(p)
    if type(p)~="table" or p.scope~="SIMULATED" then return nil end
    local m=Event(p,p.role~="host",true)
    if m then
        m.rehearsal=true
        if not m.name:find("SIMULATED",1,true) then m.name="SIMULATED - "..m.name end
    end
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
-- Only our template supplies formatting. Peer and user text is literal.
local function Markdown(s)
    return (s:gsub("[\\*_~<>#"..string.char(96).."]",function(c)return "\\"..c end))
end
local function AddonMessage(format)
    if format=="discord" then
        return table.concat({
            "⚔️ **DUELS REIMAGINED**",
            "*Every duel. A legacy.*",
            "",
            "Love dueling in World of Warcraft? Build your own duelist career, challenge friends and learn from every fight with Duels Reimagined.",
            "",
            "🏆 **Competitive duels**",
            "• Ranked and unranked duels, placement matches and rating progression.",
            "• Challenge other duelists, build rivalries and track your match history.",
            "",
            "🛡️ **Community tournaments**",
            "• Organize or enter 1v1 tournaments, follow brackets and celebrate champions.",
            "• Duel for glory without affecting your ranked rating.",
            "",
            "📊 **Learn from every fight**",
            "• Combat Review, spell timelines, personal records and duel statistics.",
            "• Explore your duelist profile, achievements, titles and daily or weekly challenges.",
            "",
            "🎨 **Make it your own**",
            "• Customizable duel HUD, countdowns, victory effects and notifications.",
            "• A built-in Studio and New Player Handbook to help you get started.",
            "",
            "🌍 **World of Warcraft Retail & Forever**",
            "Some features depend on your client and other players having the addon. Ranked duels require mutual acceptance.",
            "",
            "📥 **Discover the project**",
            "Project: "..project,
            "Check the project for availability. Once installed, type /duels to begin.",
            "",
            "🔥 Challenge your friends. Improve your game. Build your legacy."
        },"\n")
    elseif format=="short" then
        return "Duels Reimagined - Ranked duels, tournaments, duelist profiles and Combat Review. Challenge friends and build your legacy! Find us on GitHub."
    end
    return "Love WoW duels? Duels Reimagined brings ranked & unranked duels, tournaments, ratings, Combat Review, duelist profiles, achievements and challenges together. Challenge friends, improve your skills and find us on GitHub!"
end
local function AppendFit(base,part,budget)
    if part and part~="" and #base+1+#part<=budget then return base.." "..part,true end
    return base,false
end
-- Zero is the published draft's explicit "no restriction" sentinel.
-- A missing field must never be advertised as unrestricted.
local function LevelRequirement(m)
    local lo,hi=m.minLevel,m.maxLevel
    if not Whole(lo,0,255) or not Whole(hi,0,255) or lo>0 and hi>0 and lo>hi then return nil end
    if lo==0 and hi==0 then return "Any level" end
    if lo==0 then return "Level "..hi.." or below" end
    if hi==0 then return "Level "..lo.." or above" end
    if lo==hi then return "Level "..lo.." only" end
    return "Levels "..lo.." - "..hi
end
local function DiscordEvent(m,key,c,registration,schedule,intro)
    local titles={registration="⚔️ **TOURNAMENT REGISTRATION OPEN**",spots="🔥 **LAST REMAINING SPOTS**",
        soon="⏳ **TOURNAMENT STARTING SOON**",final="⚔️ **THE GRAND FINAL**",champion="🏆 **TOURNAMENT CHAMPION**",
        cancelled="🚫 **TOURNAMENT CANCELLED**",progress="⚔️ **TOURNAMENT IN PROGRESS**",
        scheduled="⏰ **SCHEDULED START REACHED**",closed="🔒 **REGISTRATION CLOSED**",full="🛡️ **TOURNAMENT FULL**"}
    local descriptions={
        registration="Ready to put your dueling skills to the test? Join our community tournament and challenge fellow duelists in a single-elimination competition.",
        spots="The roster is filling up! If you are eligible, contact the organizer before registration closes.",
        soon="The scheduled start is approaching. Registered duelists, get ready and check your tournament in the addon.",
        final="The final matchup is ready. Two duelists remain in contention for the championship.",
        champion="Celebrate the winner and everyone who took part in the tournament!",
        cancelled="This event will not take place as scheduled. Please disregard earlier invitations.",
        progress="The bracket is underway. Registered participants should follow the organizer's instructions.",
        scheduled="The scheduled start time has arrived. Follow the organizer's instructions; this does not confirm the bracket has started.",
        closed="Registration has closed. Registered participants should follow the organizer's instructions.",
        full="All advertised places are filled. Follow the organizer for any updates."
    }
    local function E(s)return Markdown(s)end
    local out={titles[key] or "⚔️ **TOURNAMENT UPDATE**","**"..E(m.name).."**","",descriptions[key] or "",
        "", "📋 **Event details**",
        "🌍 Community: "..E(m.community),
        "📍 Venue: "..E(m.venue),
        "⚔️ Format: 1v1 single elimination • Best of "..m.best,
        "🏅 Rating: Tournament matches do not affect ranked rating.",
        "👤 Organizer: "..E(m.host)}
    if m.meeting then out[#out+1]="📍 Meeting zone: "..E(m.meeting) end
    if schedule then
        out[#out+1]="📅 Scheduled start: <t:"..m.epoch..":F> (<t:"..m.epoch..":R>)"
        out[#out+1]="🕒 UTC: "..m.utc
        out[#out+1]="👥 Registered: "..m.count.." / "..m.capacity..(m.reported and " (organizer-reported)" or "")
        if registration then
            out[#out+1]="🎟️ Available spots: "..m.slots..(m.reported and " (organizer-reported)" or "")
            out[#out+1]="⏳ Registration closes: <t:"..m.closes..":F>"
        end
    end
    if key=="final" or key=="champion" or key=="cancelled" then
        out[#out+1]=""
        out[#out+1]=key=="champion" and "🏅 **Champion**" or key=="final" and "⚔️ **Final matchup**" or "📢 **Event update**"
        out[#out+1]=E(c.detail)
    elseif key=="soon" then
        out[#out+1]="⏰ "..E(c.detail)
    end
    if registration then
        out[#out+1]=""
        out[#out+1]="📜 **Eligibility & rules**"
        out[#out+1]="• Character eligibility: "..(LevelRequirement(m) or "Level requirements unavailable; check the tournament details.")
        if m.rulesKnown then
            out[#out+1]="• Organizer rules: "..(m.rules~="" and E(m.rules) or "No additional rules set by the organizer.")
        else
            out[#out+1]="• Organizer rules unavailable; check the tournament details."
        end
        out[#out+1]=""
        out[#out+1]="✅ **How to register**"
        out[#out+1]="1. Use Duels Reimagined on the matching game client, region, ruleset and faction."
        out[#out+1]="2. Group with the organizer: "..E(m.host).."."
        out[#out+1]="3. Open /duels → Tournaments → Browse, target the organizer, then find their tournament."
        out[#out+1]="4. Register and follow the check-in instructions in the addon."
    end
    if intro~="" then
        out[#out+1]="";out[#out+1]="💬 **Additional message**";out[#out+1]=E(intro)
    end
    out[#out+1]=""
    out[#out+1]="🔥 **Hosted through Duels Reimagined**"
    out[#out+1]="Discover ranked duels, tournaments, combat review, achievements and your own duelist career."
    out[#out+1]="Project: "..project
    return table.concat(out,"\n")
end
function S.Build(m,key,format,intro)
    if type(m)~="table" or (format~="chat" and format~="short" and format~="discord" and format~="addon") then return nil end
    local c=Choice(m,key);if not c then return nil end
    intro=Cut(Clean(intro),80)
    if m.kind=="addon" or format=="addon" then
        local text=AddonMessage(format)
        if format=="discord" then
            if intro~="" then text=text.."\n\n💬 **Additional message**\n"..Markdown(intro) end
            return text,false
        end
        local budget=format=="short" and 175 or S.CHAT_BYTES
        if intro~="" then
            local joined,added=AppendFit(text,intro,budget)
            if added then return joined,false end
            local room=budget-#text-1
            if room>=12 then return text.." "..Trim(intro,room),true end
            return text,true
        end
        return text,false
    end
    local registration=key=="registration" or key=="spots" or key=="soon" and m.joinable
    local schedule=key~="champion" and key~="final" and key~="progress" and key~="cancelled"
    local status=c.detail..(m.reported and key=="spots" and " (reported)" or "")
    local counts=m.count.."/"..m.capacity.." registered"..(m.reported and " (reported)" or "")
    if format=="discord" then return DiscordEvent(m,key,c,registration,schedule,intro),false end
    local compact=format=="short"
    local budget=compact and 180 or S.CHAT_BYTES
    -- Preserve status, community, schedule and the real organizer's name.
    -- Optional details are included as whole phrases, never chopped mid-name.
    local function Render(name,venue,countText,route)
        local out={"Duels Reimagined: "..name.." - "..status..".",m.community..", 1v1 Bo"..m.best.."."}
        if schedule then
            out[#out+1]=m.utc.."."
            if m.meetingShort then out[#out+1]="Meet: "..(venue~="" and m.meeting or m.meetingShort).."."
            elseif venue~="" then out[#out+1]=venue.."." end
            if countText~="" then out[#out+1]=countText.."." end
        end
        if registration then out[#out+1]=route end
        return table.concat(out," ")
    end
    local route="Group with "..m.host.."; Tournaments > Browse."
    local countText=compact and (m.count.."/"..m.capacity..(m.reported and " reported" or "")) or counts
    local venue=compact and "" or m.venue
    local text=Render(m.name,venue,countText,route)
    local shortened=false
    if #text>budget then
        text=Render(m.name,venue,m.count.."/"..m.capacity..(m.reported and " reported" or ""),route);shortened=true
    end
    if #text>budget and venue~="" then text=Render(m.name,"",countText,route);shortened=true end
    if #text>budget then text=Render(m.name,"","",route);shortened=true end
    -- The short format may use the normal ceiling to preserve required facts.
    if #text>budget and compact then budget=S.CHAT_BYTES end
    if #text>budget then
        local room=#m.name-(#text-budget)
        if room<8 then return nil end
        text=Render(Trim(m.name,room),"","",route);shortened=true
    end
    if #text>budget then return nil end
    if intro~="" then
        local joined,added=AppendFit(text,intro,budget)
        if added then text=joined
        else
            local room=budget-#text-1
            if room>=12 then text=text.." "..Trim(intro,room) end
            shortened=true
        end
    end
    if not compact then
        local extra=registration and "Join the competition!" or key=="champion" and "Well played, duelists!" or key=="final" and "Good luck to both finalists!" or nil
        local joined=AppendFit(text,extra,budget)
        text=joined
    end
    return text,shortened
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
